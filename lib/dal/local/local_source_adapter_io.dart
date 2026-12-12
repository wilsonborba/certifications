import 'dart:convert';
import 'dart:io';

// Native sessions use the installed-session protocol, not browser cookies.
void deleteCookie(String name, {String path = '/', String? domain}) {}
void deleteCookies(Iterable<String> names) {}
String? readCookie(String name) => null;

/// Device-local draft storage. Never stores authentication credentials.
class LocalSourceAdapter {
  LocalSourceAdapter({required this.namespace});
  final String namespace;

  File get _file {
    final root = Platform.environment['XDG_DATA_HOME'] ??
        '${Platform.environment['HOME'] ?? Directory.systemTemp.path}/.local/share';
    return File('$root/certifications/${Uri.encodeComponent(namespace)}.json');
  }

  Future<Map<String, dynamic>> _load() async {
    final file = _file;
    if (!await file.exists()) return {};
    return Map<String, dynamic>.from(jsonDecode(await file.readAsString()) as Map);
  }

  Future<void> _save(Map<String, dynamic> data) async {
    final file = _file;
    await file.parent.create(recursive: true);
    final staged = File('${file.path}.pending');
    await staged.writeAsString(jsonEncode(data), flush: true);
    if (!Platform.isWindows) await Process.run('chmod', ['600', staged.path]);
    await staged.rename(file.path);
  }

  Future<void> create(String key, dynamic value) async {
    final data = await _load();
    if (data.containsKey(key)) throw StateError('Key already exists: $key');
    data[key] = value;
    await _save(data);
  }
  Future<void> upsert(String key, dynamic value) async {
    final data = await _load();
    data[key] = value;
    await _save(data);
  }
  Future<T?> read<T>(String key) async => (await _load())[key] as T?;
  Future<void> update<T>(String key, T Function(T current) transform) async {
    final data = await _load();
    if (!data.containsKey(key)) throw StateError('Key not found: $key');
    data[key] = transform(data[key] as T);
    await _save(data);
  }
  Future<void> delete(String key) async {
    final data = await _load();
    data.remove(key);
    await _save(data);
  }
  Future<List<String>> keys() async => (await _load()).keys.toList();
  Future<Map<String, dynamic>> readAll() => _load();
  Future<void> upsertAll(Map<String, dynamic> entries) async {
    final data = await _load();
    data.addAll(entries);
    await _save(data);
  }
  Future<void> clearNamespace() async => _save({});
  Future<bool> exists(String key) async => (await _load()).containsKey(key);
}
