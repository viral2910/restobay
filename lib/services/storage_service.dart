// Simple in-memory + SharedPreferences storage.
// Falls back to memory-only if SharedPreferences fails.
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static SharedPreferences? _prefs;
  static final Map<String, String> _memory = {};

  static Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      // Sync any memory values that were set before init
      _memory.forEach((k, v) => _prefs?.setString(k, v));
    } catch (_) {
      // SharedPreferences unavailable — memory-only mode
      _prefs = null;
    }
  }

  static String? getString(String key) {
    try {
      return _prefs?.getString(key) ?? _memory[key];
    } catch (_) {
      return _memory[key];
    }
  }

  static Future<void> setString(String key, String value) async {
    _memory[key] = value; // always write to memory first
    try {
      await _prefs?.setString(key, value);
    } catch (_) {}
  }

  static Future<void> remove(String key) async {
    _memory.remove(key);
    try {
      await _prefs?.remove(key);
    } catch (_) {}
  }
}
