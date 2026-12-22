import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_config.dart';
import '../core/strings.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';

class SettingsController extends ChangeNotifier {
  final SoundService sound;
  final String apiBaseUrlOverride;
  final String groupUrlOverride;
  final String serversUrlOverride;

  String _language = 'km';
  bool _darkMode = true;
  bool _soundEnabled = true;
  bool _autoBest = true;
  String _apiBaseUrl = '';
  String _groupUrl = '';
  String _serversUrl = '';

  SettingsController({
    required this.sound,
    this.apiBaseUrlOverride = '',
    this.groupUrlOverride = '',
    this.serversUrlOverride = '',
  }) {
    sound.enabled = _soundEnabled;
  }

  String get language => _language;
  bool get darkMode => _darkMode;
  bool get soundEnabled => _soundEnabled;
  bool get autoBest => _autoBest;
  String get apiBaseUrl {
    if (_apiBaseUrl.trim().isNotEmpty) return _apiBaseUrl.trim();
    if (apiBaseUrlOverride.isNotEmpty) return apiBaseUrlOverride;
    return AppConfig.apiBaseUrlDefault;
  }

  String get groupUrl {
    if (_groupUrl.trim().isNotEmpty) return _groupUrl.trim();
    if (groupUrlOverride.isNotEmpty) return groupUrlOverride;
    return AppConfig.telegramGroupUrlDefault;
  }

  String get serversUrl {
    if (_serversUrl.trim().isNotEmpty) return _serversUrl.trim();
    if (serversUrlOverride.isNotEmpty) return serversUrlOverride;
    return AppConfig.serversUrlDefault;
  }

  S get s => S(_language == 'km');

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _language = prefs.getString(StorageService.keyLanguage) ?? 'km';
    _darkMode = prefs.getBool(StorageService.keyDarkTheme) ?? true;
    _soundEnabled = prefs.getBool(StorageService.keySound) ?? true;
    _autoBest = prefs.getBool(StorageService.keyAutoBest) ?? true;
    _apiBaseUrl = prefs.getString(StorageService.keyApiBaseUrl) ?? '';
    _groupUrl = prefs.getString(StorageService.keyGroupUrl) ?? '';
    _serversUrl = prefs.getString(StorageService.keyServersUrl) ?? '';
    sound.enabled = _soundEnabled;
    notifyListeners();
  }

  Future<void> setLanguage(String lang) async {
    if (lang != 'km' && lang != 'en') return;
    _language = lang;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(StorageService.keyLanguage, lang);
  }

  Future<void> setDarkMode(bool value) async {
    _darkMode = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(StorageService.keyDarkTheme, value);
  }

  Future<void> setSoundEnabled(bool value) async {
    _soundEnabled = value;
    sound.enabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(StorageService.keySound, value);
  }

  Future<void> setAutoBest(bool value) async {
    _autoBest = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(StorageService.keyAutoBest, value);
  }

  Future<void> updateConnectionSettings({
    String? apiBaseUrl,
    String? groupUrl,
    String? serversUrl,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (apiBaseUrl != null) {
      _apiBaseUrl = apiBaseUrl.trim();
      await prefs.setString(StorageService.keyApiBaseUrl, _apiBaseUrl);
    }
    if (groupUrl != null) {
      _groupUrl = groupUrl.trim();
      await prefs.setString(StorageService.keyGroupUrl, _groupUrl);
    }
    if (serversUrl != null) {
      _serversUrl = serversUrl.trim();
      await prefs.setString(StorageService.keyServersUrl, _serversUrl);
    }
    notifyListeners();
  }
}
