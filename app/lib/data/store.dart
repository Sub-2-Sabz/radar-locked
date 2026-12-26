import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferences, plus the OS keystore for secrets.
class Store {
  Store(this._prefs);
  final SharedPreferences _prefs;
  static const _secure = FlutterSecureStorage();

  /// True when no system keyring was available and secrets sit in preferences.
  bool plainSecrets = false;

  static Future<Store> open() async => Store(await SharedPreferences.getInstance());

  Future<String> secret(String key) async {
    try {
      final value = await _secure.read(key: key);
      if (value != null) return value;
    } catch (_) {
      plainSecrets = true;
    }
    return _prefs.getString('plain.$key') ?? '';
  }

  Future<void> setSecret(String key, String value) async {
    try {
      await _secure.write(key: key, value: value);
      await _prefs.remove('plain.$key');
    } catch (_) {
      plainSecrets = true;
      await _prefs.setString('plain.$key', value);
    }
  }

  String text(String key) => _prefs.getString(key) ?? '';
  Future<void> setText(String key, String value) => _prefs.setString(key, value);

  Object? json(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  Future<void> setJson(String key, Object value) => _prefs.setString(key, jsonEncode(value));
}
