import 'dart:convert';
import 'package:certifications/dal/local/local_source_adapter.dart';
import 'package:certifications/domain/services/draft_progress_store.dart';

/// Widget fixtures exercise persistence semantics without filesystem work in
/// Flutter's fake async clock. Native disk integration remains separately tested.
final memoryDraftProgressStore = DraftProgressStore(
  storage: MemoryLocalSourceAdapter(),
);

class MemoryLocalSourceAdapter extends LocalSourceAdapter {
  MemoryLocalSourceAdapter({super.namespace = 'widget-draft-fixture'});
  final _values = <String, dynamic>{};
  dynamic _copy(dynamic value) => jsonDecode(jsonEncode(value));
  @override
  Future<T?> read<T>(String key) async => _copy(_values[key]) as T?;
  @override
  Future<void> upsert(String key, dynamic value) async {
    _values[key] = _copy(value);
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<List<String>> keys() async => _values.keys.toList();
  @override
  Future<Map<String, dynamic>> readAll() async =>
      Map<String, dynamic>.from(_copy(_values));
  @override
  Future<void> upsertAll(Map<String, dynamic> entries) async {
    _values.addAll(Map<String, dynamic>.from(_copy(entries)));
  }

  @override
  Future<void> clearNamespace() async {
    _values.clear();
  }

  @override
  Future<bool> exists(String key) async => _values.containsKey(key);
}
