import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

abstract class StorageBackend {
  Future<String?> readString(String key);
  Future<void> writeString(String key, String value);
  Future<void> remove(String key);
}

class InMemoryStorageBackend implements StorageBackend {
  final Map<String, String> _store = {};

  @override
  Future<String?> readString(String key) async => _store[key];

  @override
  Future<void> writeString(String key, String value) async {
    _store[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _store.remove(key);
  }
}

/// Cross-platform key-value persistence backed by SharedPreferences.
/// Keeps downloaded chapters persisted locally with no automatic eviction cap.
class SharedPrefsStorageBackend implements StorageBackend {
  Future<SharedPreferences>? _prefsFuture;

  Future<SharedPreferences> _prefs() =>
      _prefsFuture ??= SharedPreferences.getInstance();

  @override
  Future<String?> readString(String key) async {
    final prefs = await _prefs();
    return prefs.getString(key);
  }

  @override
  Future<void> writeString(String key, String value) async {
    final prefs = await _prefs();
    await prefs.setString(key, value);
  }

  @override
  Future<void> remove(String key) async {
    final prefs = await _prefs();
    await prefs.remove(key);
  }
}

/// Sharded offline storage service: stores library metadata separately from
/// individual novel payloads (`novelreader_r_meta_v2` + `novelreader_r_novel_<id>`)
/// so updating one chapter or reading position never re-serializes every book.
/// Automatically migrates legacy single-key `novelreader_r_state_v1` backups.
class StorageService {
  StorageService({StorageBackend? backend})
      : _backend = backend ?? SharedPrefsStorageBackend();

  static const String legacyStateKey = 'novelreader_r_state_v1';
  static const String stateKey = legacyStateKey;
  static const String metaKey = 'novelreader_r_meta_v2';
  static const String _novelKeyPrefix = 'novelreader_r_novel_';

  final StorageBackend _backend;

  String _novelKey(String id) => '$_novelKeyPrefix$id';

  Future<Map<String, dynamic>?> loadState() async {
    final metaRaw = await _backend.readString(metaKey);
    if (metaRaw != null && metaRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(metaRaw);
        if (decoded is Map) {
          final meta = Map<String, dynamic>.from(decoded);
          final ids = (meta['novelIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList();
          final novels = <Map<String, dynamic>>[];
          for (final id in ids) {
            final nRaw = await _backend.readString(_novelKey(id));
            if (nRaw == null || nRaw.isEmpty) continue;
            final nDecoded = jsonDecode(nRaw);
            if (nDecoded is Map) {
              novels.add(Map<String, dynamic>.from(nDecoded));
            }
          }
          meta.remove('novelIds');
          meta['novels'] = novels;
          return meta;
        }
      } catch (_) {
        // Fall through to legacy key check below.
      }
    }

    // Legacy single-blob migration from v1.0.0–v1.4.0.
    final raw = await _backend.readString(legacyStateKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        await saveState(map);
        await _backend.remove(legacyStateKey);
        return map;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> saveState(Map<String, dynamic> state) async {
    final novelsRaw = state['novels'];
    final novels = novelsRaw is List ? novelsRaw : const [];
    final novelIds = <String>[];

    final prevMetaRaw = await _backend.readString(metaKey);
    final prevIds = <String>{};
    if (prevMetaRaw != null && prevMetaRaw.isNotEmpty) {
      try {
        final pm = jsonDecode(prevMetaRaw);
        if (pm is Map && pm['novelIds'] is List) {
          prevIds.addAll((pm['novelIds'] as List).map((e) => e.toString()));
        }
      } catch (_) {}
    }

    for (final item in novels) {
      if (item is Map) {
        final id = item['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        novelIds.add(id);
        await _backend.writeString(_novelKey(id), jsonEncode(item));
      }
    }

    // Garbage-collect removed novel shards.
    for (final oldId in prevIds) {
      if (!novelIds.contains(oldId)) {
        await _backend.remove(_novelKey(oldId));
      }
    }

    final meta = Map<String, dynamic>.from(state)
      ..remove('novels')
      ..['novelIds'] = novelIds;
    await _backend.writeString(metaKey, jsonEncode(meta));
  }

  Future<void> clearAll() async {
    final metaRaw = await _backend.readString(metaKey);
    if (metaRaw != null && metaRaw.isNotEmpty) {
      try {
        final pm = jsonDecode(metaRaw);
        if (pm is Map && pm['novelIds'] is List) {
          for (final id in (pm['novelIds'] as List)) {
            await _backend.remove(_novelKey(id.toString()));
          }
        }
      } catch (_) {}
    }
    await _backend.remove(metaKey);
    await _backend.remove(legacyStateKey);
  }
}
