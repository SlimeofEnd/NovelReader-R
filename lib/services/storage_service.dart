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

class StorageService {
  StorageService({StorageBackend? backend})
      : _backend = backend ?? SharedPrefsStorageBackend();

  static const String stateKey = 'novelreader_r_state_v1';
  final StorageBackend _backend;

  Future<Map<String, dynamic>?> loadState() async {
    final raw = await _backend.readString(stateKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> saveState(Map<String, dynamic> state) async {
    await _backend.writeString(stateKey, jsonEncode(state));
  }

  Future<void> clearAll() => _backend.remove(stateKey);
}
