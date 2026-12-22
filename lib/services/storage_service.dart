import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _secureTokenKey = 'osja_session_token';
  static const _fallbackTokenKey = 'osja_session_token_fallback';

  final FlutterSecureStorage _secure;

  StorageService({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  static const String keyLanguage = 'pref_language';
  static const String keyDarkTheme = 'pref_dark_theme';
  static const String keySound = 'pref_sound_enabled';
  static const String keyAutoBest = 'pref_auto_best';
  static const String keyApiBaseUrl = 'pref_api_base_url';
  static const String keyGroupUrl = 'pref_group_url';
  static const String keyServersUrl = 'pref_servers_url';
  static const String keyCustomServers = 'pref_custom_servers';
  static const String keyServerOverrides = 'pref_server_overrides';
  static const String keySelectedServer = 'pref_selected_server';

  Future<String?> readToken() async {
    try {
      final value = await _secure.read(key: _secureTokenKey);
      if (value != null && value.isNotEmpty) return value;
    } on PlatformException {
      // Fallback for platforms/simulators without secure enclave support.
    } on MissingPluginException {
      // Unit/widget test environment.
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_fallbackTokenKey);
  }

  Future<void> writeToken(String? token) async {
    final prefs = await SharedPreferences.getInstance();
    try {
      if (token == null || token.isEmpty) {
        await _secure.delete(key: _secureTokenKey);
      } else {
        await _secure.write(key: _secureTokenKey, value: token);
      }
    } on PlatformException {
      // ignore: use fallback
    } on MissingPluginException {
      // ignore: test environment
    }
    if (token == null || token.isEmpty) {
      await prefs.remove(_fallbackTokenKey);
    } else {
      await prefs.setString(_fallbackTokenKey, token);
    }
  }
}
