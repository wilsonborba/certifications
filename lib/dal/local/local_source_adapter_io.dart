import 'dart:convert';
import 'dart:io';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:path_provider/path_provider.dart';

// Native sessions use the installed-session protocol, not browser cookies.
void deleteCookie(String name, {String path = '/', String? domain}) {
  NativeAuthService.instance.clear();
}

void deleteCookies(Iterable<String> names) {
  NativeAuthService.instance.clear();
}

Future<void> clearSessionCredentials() => NativeAuthService.instance.clear();

String? readCookie(String name) => NativeAuthService.instance.cookie(name);

/// Device-local draft storage. Never stores authentication credentials.
class LocalSourceAdapter {
  LocalSourceAdapter({required this.namespace, this.directory});
  final Directory? directory;
  static final Map<String, Future<void>> _writes = {};
  static final Map<String, Map<String, dynamic>> _fallbackMemory = {};
  Future<void> _mutate(Future<void> Function() action) {
    final key = '${directory?.path ?? "default"}:$namespace';
    final result = (_writes[key] ?? Future<void>.value()).then((_) => action());
    _writes[key] = result.catchError((Object _) {});
    return result;
  }

  final String namespace;

  String get _memoryKey => '${directory?.path ?? "default"}:$namespace';

  Future<File> get _file async {
    final root = directory ?? await getApplicationSupportDirectory();
    return File('${root.path}/${Uri.encodeComponent(namespace)}.json');
  }

  Future<Map<String, dynamic>> _load() async {
    try {
      final file = await _file;
      if (!await file.exists()) return {};
      return Map<String, dynamic>.from(
        jsonDecode(await file.readAsString()) as Map,
      );
    } on MissingPluginException {
      return Map<String, dynamic>.from(_fallbackMemory[_memoryKey] ?? const {});
    }
  }

  Future<void> _save(Map<String, dynamic> data) async {
    try {
      final file = await _file;
      await file.parent.create(recursive: true);
      final staged = File('${file.path}.pending');
      await staged.writeAsString(jsonEncode(data), flush: true);
      if (Platform.isLinux) await Process.run('chmod', ['600', staged.path]);
      await staged.rename(file.path);
    } on MissingPluginException {
      _fallbackMemory[_memoryKey] = Map<String, dynamic>.from(data);
    }
  }

  Future<void> create(String key, dynamic value) => _mutate(() async {
    final data = await _load();
    if (data.containsKey(key)) throw StateError('Key already exists: $key');
    data[key] = value;
    await _save(data);
  });

  Future<void> upsert(String key, dynamic value) => _mutate(() async {
    final data = await _load();
    data[key] = value;
    await _save(data);
  });

  Future<T?> read<T>(String key) async => (await _load())[key] as T?;
  Future<void> update<T>(String key, T Function(T current) transform) =>
      _mutate(() async {
        final data = await _load();
        if (!data.containsKey(key)) throw StateError('Key not found: $key');
        data[key] = transform(data[key] as T);
        await _save(data);
      });

  Future<void> delete(String key) => _mutate(() async {
    final data = await _load();
    data.remove(key);
    await _save(data);
  });

  Future<List<String>> keys() async => (await _load()).keys.toList();
  Future<Map<String, dynamic>> readAll() => _load();
  Future<void> upsertAll(Map<String, dynamic> entries) => _mutate(() async {
    final data = await _load();
    data.addAll(entries);
    await _save(data);
  });

  Future<void> clearNamespace() => _mutate(() async => _save({}));
  Future<bool> exists(String key) async => (await _load()).containsKey(key);
}
