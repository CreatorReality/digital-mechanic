/// Сервис настроек: выбранный двигатель, автопроговаривание ответов,
/// путь к модели. Простые key-value в shared_preferences; если хранилище
/// недоступно (юнит-тесты), значения держим в памяти процесса.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// Ключи настроек.
abstract final class SettingsKeys {
  /// Id последнего выбранного двигателя.
  static const lastEngineId = 'settings.lastEngineId';

  /// Переопределённый путь к чат-модели (.gguf), если пользователь указал.
  static const chatModelPath = 'settings.chatModelPath';

  /// Озвучивать ли ответы ассистента (TTS).
  static const ttsEnabled = 'settings.ttsEnabled';

  /// Язык голоса: 'ru'.
  static const voiceLocale = 'settings.voiceLocale';
}

/// Синглтон-сервис настроек.
class SettingsService {
  SettingsService._();
  static final SettingsService instance = SettingsService._();

  SharedPreferences? _prefs;
  final Map<String, Object> _memory = {};

  /// Признак, что постоянное хранилище доступно.
  bool get isPersistent => _prefs != null;

  /// Инициализация (вызывается один раз в main()).
  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null; // тесты/ограниченная среда — работаем в памяти
    }
  }

  /// Прочитать строку.
  String? getString(String key) {
    final fromPrefs = _prefs?.getString(key);
    if (fromPrefs != null) {
      return fromPrefs;
    }
    return _memory[key] as String?;
  }

  /// Сохранить строку.
  Future<void> setString(String key, String value) async {
    _memory[key] = value;
    await _prefs?.setString(key, value);
  }

  /// Прочитать флаг.
  bool getBool(String key, {bool fallback = false}) {
    final fromPrefs = _prefs?.getBool(key);
    if (fromPrefs != null) {
      return fromPrefs;
    }
    return (_memory[key] as bool?) ?? fallback;
  }

  /// Сохранить флаг.
  Future<void> setBool(String key, bool value) async {
    _memory[key] = value;
    await _prefs?.setBool(key, value);
  }

  /// Прочитать число.
  int? getInt(String key) {
    final fromPrefs = _prefs?.getInt(key);
    if (fromPrefs != null) {
      return fromPrefs;
    }
    return _memory[key] as int?;
  }

  /// Сохранить число.
  Future<void> setInt(String key, int value) async {
    _memory[key] = value;
    await _prefs?.setInt(key, value);
  }
}
