/// Платформенное окружение: выбор SQLite-фабрики, каталоги для моделей
/// и данных. Никакой сети — только локальные пути.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Имя подкаталога с моделями рядом с exe / во внешнем каталоге приложения.
const String kModelsSubdir = 'models';

// ИСПРАВЛЕНИЕ: Объявляем константы, которых не хватало
const String kChatModelFileName = 'qwen2.5-1.5b-instruct-q4_k_m.gguf';
const String kChatModelFallbackFileName = 'tinyllama-1.1b-chat-v1.0-q4_k_m.gguf';
const String kWhisperModelDirName = 'whisper';

/// Помощник по платформенному окружению.
abstract final class AppEnv {
  /// Признак десктоп-платформы (Windows/Linux), где нужен FFI-драйвер SQLite.
  static bool get needsFfiDb =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux);

  /// Инициализация SQLite-фабрики. Вызывается один раз до работы с БД.
  ///
  /// Windows: sqflite_common_ffi (SQLite бандлится через build hooks).
  /// Android: платформенный sqflite (ничего делать не нужно).
  static void initDatabaseFactory() {
    if (needsFfiDb) {
      sqfliteFfiInit();
      sqflite.databaseFactory = databaseFactoryFfi;
    }
  }

  /// Каталог данных приложения (для БД и заметок).
  static Future<String> appSupportDir() async {
    final dir = await getApplicationSupportDirectory();
    return dir.path;
  }

  /// Каталог, где приложение ищет модели (.gguf и ONNX-whisper).
  ///
  /// Порядок приоритета:
  ///  1. Windows: `<папка_с_exe>/models/` — удобно класть модели рядом с exe;
  ///  2. Android: внешний каталог приложения `.../files/models/`
  ///     (виден пользователю в файловом менеджере, доступен adb push);
  ///  3. fallback: `<app support>/models/`.
  static Future<String> modelsDir() async {
    final candidates = <String>[];

    if (!kIsWeb && Platform.isWindows) {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      candidates.add('$exeDir${Platform.pathSeparator}$kModelsSubdir');
    }
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final ext = await getExternalStorageDirectory();
        if (ext != null) {
          candidates.add(
              '${ext.path}${Platform.pathSeparator}$kModelsSubdir');
        }
      } catch (_) {
        // На некоторых устройствах внешний каталог недоступен — идём дальше.
      }
    }
    try {
      final support = await getApplicationSupportDirectory();
      candidates.add(
          '${support.path}${Platform.pathSeparator}$kModelsSubdir');
    } catch (_) {
      // path_provider недоступен (тесты) — вернём последний кандидат.
    }

    for (final path in candidates) {
      if (Directory(path).existsSync()) {
        Directory(path).createSync(recursive: true);
        return path;
      }
    }
    // Ни один каталог не существует — создаём первый доступный.
    if (candidates.isNotEmpty) {
      final path = candidates.last;
      try {
        Directory(path).createSync(recursive: true);
      } catch (_) {
        // Папку создать не удалось (права) — вернём путь как есть,
        // сервис LLM сообщит пользователю, что модель не найдена.
      }
      return path;
    }
    return kModelsSubdir;
  }

  /// Каталог пользовательских документов для базы знаний (PDF/DOCX/TXT),
  /// добавляемых без пересборки приложения.
  static Future<String> knowledgeDir() async {
    final support = await appSupportDir();
    final path =
        '$support${Platform.pathSeparator}knowledge';
    Directory(path).createSync(recursive: true);
    return path;
  }

  /// Полный путь к чат-модели: ищем основную, затем запасную.
  /// Возвращает null, если ни одной модели нет.
  static Future<String?> findChatModel() async {
    final dir = await modelsDir();
    for (final name in [
      kChatModelFileName,
      kChatModelFallbackFileName,
    ]) {
      final f = File('$dir${Platform.pathSeparator}$name');
      if (f.existsSync()) {
        return f.path;
      }
    }
    return null;
  }

  /// Путь к каталогу ONNX-whisper модели (STT) или null, если его нет.
  static Future<String?> findWhisperModel() async {
    final dir = await modelsDir();
    final d = Directory(
        '$dir${Platform.pathSeparator}$kWhisperModelDirName');
    if (d.existsSync()) {
      return d.path;
    }
    return null;
  }
}
