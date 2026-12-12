import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../models/linux_update.dart';
import 'linux_app_updater.dart';

LinuxUpdateBackend createLinuxUpdateBackend() => IoLinuxUpdateBackend();

/// Public, cookie-free transfer; ordinary installed-user mutation only.
class IoLinuxUpdateBackend implements LinuxUpdateBackend {
  IoLinuxUpdateBackend({
    http.Client? client,
    this.onExit,
    this.transferTimeout = const Duration(minutes: 15),
    this.requestTimeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client();
  final http.Client _client;
  final void Function()? onExit;
  final Duration transferTimeout;
  final Duration requestTimeout;
  final String _executable = Platform.resolvedExecutable;
  @override
  bool get supported => Platform.isLinux;

  String get _installedRoot {
    final home = Platform.environment['HOME'];
    if (home == null || home.isEmpty) throw const LinuxUpdateFailure('path');
    final data = Platform.environment['XDG_DATA_HOME'] ?? '$home/.local/share';
    return '$data/certifications/app';
  }

  Future<void> _validateInstallation() async {
    if (!supported ||
        File(_executable).parent.path != _installedRoot ||
        await FileSystemEntity.isLink(_installedRoot)) {
      throw const LinuxUpdateFailure('path');
    }
  }

  Future<_Transfer> _get(Uri uri, Duration total) =>
      _Transfer.open(_client, uri, total, requestTimeout);

  @override
  Future<LinuxRelease> fetchRelease() async {
    final transfer = await _get(LinuxRelease.metadataUri, requestTimeout);
    try {
      final bytes = <int>[];
      while (await transfer.next()) {
        final chunk = transfer.current;
        if (bytes.length + chunk.length > 65536) {
          throw const LinuxUpdateFailure('metadata');
        }
        bytes.addAll(chunk);
      }
      return LinuxRelease.fromJson(
        jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
      );
    } on LinuxUpdateFailure {
      rethrow;
    } on TimeoutException {
      throw const LinuxUpdateFailure('timeout');
    } catch (_) {
      throw const LinuxUpdateFailure('metadata');
    } finally {
      await transfer.close();
    }
  }

  @override
  Future<LinuxBuild?> installedBuild() async {
    await _validateInstallation();
    final file = File('$_installedRoot/data/flutter_assets/version.json');
    if (await file.length() > 65536) throw const LinuxUpdateFailure('version');
    try {
      return LinuxBuild.fromJson(
        jsonDecode(await file.readAsString()) as Map<String, dynamic>,
      );
    } catch (_) {
      throw const LinuxUpdateFailure('version');
    }
  }

  /// Visible bytes come directly from received HTTP chunks, never a timer.
  Future<void> download(
    LinuxRelease release,
    File target,
    void Function(LinuxUpdateProgress) progress,
  ) async {
    final transfer = await _get(LinuxRelease.bytesUri, transferTimeout);
    IOSink? sink;
    var complete = false;
    try {
      final declared = transfer.response.contentLength;
      if (declared != null && declared != release.bytes) {
        throw const LinuxUpdateFailure('size');
      }
      var received = 0;
      sink = target.openWrite();
      final digest = _DigestSink();
      final hasher = sha256.startChunkedConversion(digest);
      progress(LinuxUpdateProgress('downloading', total: release.bytes));
      while (await transfer.next()) {
        final chunk = transfer.current;
        received += chunk.length;
        if (received > release.bytes) throw const LinuxUpdateFailure('size');
        sink.add(chunk);
        hasher.add(chunk);
        await sink.flush();
        progress(
          LinuxUpdateProgress(
            'downloading',
            received: received,
            total: release.bytes,
          ),
        );
      }
      hasher.close();
      if (received != release.bytes) throw const LinuxUpdateFailure('size');
      progress(const LinuxUpdateProgress('verifying'));
      if (digest.value.toString() != release.sha256) {
        throw const LinuxUpdateFailure('checksum');
      }
      complete = true;
    } on TimeoutException {
      throw const LinuxUpdateFailure('timeout');
    } finally {
      await transfer.close();
      await sink?.close();
      if (!complete && await target.exists()) await target.delete();
    }
  }

  @override
  Future<void> install(
    LinuxRelease? release,
    void Function(LinuxUpdateProgress) progress,
  ) async {
    await _validateInstallation();
    final home = Platform.environment['HOME']!;
    final cache = Platform.environment['XDG_CACHE_HOME'] ?? '$home/.cache';
    final parent = Directory('$cache/certifications');
    await parent.create(recursive: true);
    final scratch = await parent.createTemp('updater-');
    await Process.run('chmod', ['0700', scratch.path]);
    Process? worker;
    StreamIterator<String>? messages;
    var committed = false;
    try {
      // Execute our installed, trusted worker, not any downloaded script.
      final script = await File(
        '$_installedRoot/linux_installer.py',
      ).copy('${scratch.path}/installer.py');
      worker = await Process.start('python3', ['-u', script.path, 'worker']);
      unawaited(worker.stderr.drain<void>());
      messages = StreamIterator(
        worker.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      );
      Future<Map<String, dynamic>> next() async {
        if (!await messages!.moveNext().timeout(const Duration(seconds: 90))) {
          throw const LinuxUpdateFailure('install');
        }
        final line = messages.current;
        if (line.length > 65536) throw const LinuxUpdateFailure('install');
        final value = jsonDecode(line) as Map<String, dynamic>;
        if (value['phase'] == 'error') {
          throw LinuxUpdateFailure(
            value['code'] as String? ?? 'install',
            value['message'] as String?,
          );
        }
        return value;
      }

      final locked = await next();
      if (locked['phase'] != 'locked') {
        throw const LinuxUpdateFailure('install');
      }
      final directory = locked['work_directory'];
      final root = Directory(_installedRoot).parent.path;
      if (directory is! String ||
          !directory.startsWith('$root/.update-') ||
          Directory(directory).parent.path != root) {
        throw const LinuxUpdateFailure('path');
      }
      final installed = LinuxBuild.fromJson(
        locked['installed'] as Map<String, dynamic>,
      );
      if (release != null) {
        if (!release.build.newerThan(installed)) {
          throw const LinuxUpdateFailure('downgrade');
        }
        await download(release, File('$directory/release.tar.gz'), progress);
      }
      worker.stdin.writeln(
        jsonEncode(
          release == null
              ? {'operation': 'restart'}
              : {'operation': 'install', 'release': release.toJson()},
        ),
      );
      await worker.stdin.close();
      while (true) {
        final event = await next();
        final phase = event['phase'] as String;
        if (phase == 'complete') {
          committed = true;
          break;
        }
        if (!const [
          'verifying',
          'extracting',
          'installing',
          'restarting',
        ].contains(phase)) {
          throw const LinuxUpdateFailure('install');
        }
        progress(LinuxUpdateProgress(phase));
      }
      if (await worker.exitCode.timeout(const Duration(seconds: 10)) != 0) {
        throw const LinuxUpdateFailure('install');
      }
    } on LinuxUpdateFailure {
      rethrow;
    } on TimeoutException {
      throw const LinuxUpdateFailure('timeout');
    } catch (_) {
      throw const LinuxUpdateFailure('install');
    } finally {
      if (!committed && worker != null) {
        // EOF before command means no mutation; SIGTERM during replacement rolls back.
        try {
          await worker.stdin.close();
        } catch (_) {}
        worker.kill(ProcessSignal.sigterm);
        try {
          await worker.exitCode.timeout(const Duration(seconds: 10));
        } catch (_) {}
      }
      await messages?.cancel();
      await scratch.delete(recursive: true);
    }
    // Native credentials remain in the existing OS keyring/XDG data.
    if (onExit != null) {
      onExit!();
    } else {
      exit(0);
    }
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

/// Each transfer owns both its abort signal and stream subscription. An absolute
/// deadline is checked for every chunk; failure cancels rather than drains it.
class _Transfer {
  _Transfer(this.response, this.abort, this.watch, this.total, this.idle)
    : iterator = StreamIterator(response.stream);
  final http.StreamedResponse response;
  final Completer<void> abort;
  final Stopwatch watch;
  final Duration total;
  final Duration idle;
  final StreamIterator<List<int>> iterator;
  bool started = false;
  List<int> get current => iterator.current;
  static Future<_Transfer> open(
    http.Client client,
    Uri uri,
    Duration total,
    Duration idle,
  ) async {
    final abort = Completer<void>();
    final watch = Stopwatch()..start();
    final request = http.AbortableRequest(
      'GET',
      uri,
      abortTrigger: abort.future,
    )..followRedirects = false;
    try {
      final response = await client.send(request).timeout(idle);
      final transfer = _Transfer(response, abort, watch, total, idle);
      if (response.statusCode != 200) {
        await transfer.close();
        throw LinuxUpdateFailure('network', 'HTTP ${response.statusCode}');
      }
      return transfer;
    } catch (_) {
      if (!abort.isCompleted) abort.complete();
      rethrow;
    }
  }

  Future<bool> next() async {
    final remaining = total - watch.elapsed;
    if (remaining <= Duration.zero) throw TimeoutException('Transfer deadline');
    started = true;
    return iterator.moveNext().timeout(remaining < idle ? remaining : idle);
  }

  Future<void> close() async {
    if (!abort.isCompleted) abort.complete();
    if (started) {
      await iterator.cancel();
    } else {
      await response.stream.listen(null, onError: (Object _) {}).cancel();
    }
    watch.stop();
  }
}
