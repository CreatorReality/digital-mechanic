/// Локальный RAG-движок на базе mobile_rag_engine.
///
/// Что делает пакет сам (по официальному README):
///   * MobileRag.initialize(modelPack:, deferIndexWarmup:) — инициализация;
///   * addDocument(text) / addDocumentFromFile(path) — индексация текста,
///     PDF (текстовый слой), DOCX, MD, TXT; chunking и векторизация
///     выполняются автоматически;
///   * searchHybridWithContext(query, tokenBudget:) — гибридный поиск
///     HNSW (вектора) + BM25 (слова).
///
/// Эмбеддер — model-pack в assets/mobile_rag/ (ставится командой
/// `dart run mobile_rag_engine:setup --preset <имя>`; для русского корпуса
/// нужен мультиязычный пресет BGE-m3). Если model-pack не установлен —
/// сервис честно сообщает об этом, приложение работает без RAG-слоя.
library;

import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:mobile_rag_engine/mobile_rag_engine.dart';

import '../core/app_env.dart';
import '../core/constants.dart';

/// Синглтон-сервис RAG.
class RagService {
  RagService._();
  static final RagService instance = RagService._();

  bool _ready = false;
  String? _reason;

  /// RAG готов (model-pack найден, движок инициализирован).
  bool get isReady => _ready;

  /// Почему RAG недоступен (null — доступен).
  String? get unavailableReason => _reason;

  /// Инициализация. Безопасна: при отсутствии model-pack не падает,
  /// а выставляет [_reason] — интерфейс показывает подсказку.
  Future<void> init() async {
    // 1. Проверяем наличие model-pack в assets.
    try {
      await rootBundle.load(kRagModelPackAsset);
    } catch (_) {
      _reason = 'Model-pack эмбеддера не установлен '
          '(assets/mobile_rag/model-pack.json). RAG-слой отключён — '
          'справочник и ассистент работают без него. Как установить: '
          'см. README, раздел «RAG».';
      return;
    }
    // 2. Инициализируем движок и прогреваем индекс.
    try {
      await MobileRag.initialize(
        modelPack: const RagModelPack.asset(kRagModelPackAsset),
        deferIndexWarmup: true,
      );
      if (!MobileRag.instance.isIndexReady) {
        await MobileRag.instance.warmupFuture;
      }
      _ready = true;
    } catch (e) {
      _ready = false;
      _reason = 'Ошибка инициализации RAG: $e';
    }
  }

  /// Индексация базы знаний: встроенный справочник (assets/knowledge) +
  /// пользовательские файлы из каталога knowledge (PDF/DOCX/MD/TXT).
  /// Возвращает число проиндексированных документов.
  Future<int> indexKnowledgeBase() async {
    if (!_ready) {
      return 0;
    }
    var count = 0;
    // 1. Встроенный текстовый справочник.
    try {
      final txt = await rootBundle.loadString(kBundledKnowledgeAsset);
      await MobileRag.instance.addDocument(txt);
      count++;
    } catch (_) {
      // Нет файла — пропускаем (не критично).
    }
    // 2. Пользовательские мануалы (кладутся в каталог knowledge без пересборки).
    try {
      final dir = Directory(await AppEnv.knowledgeDir());
      if (dir.existsSync()) {
        for (final f in dir.listSync()) {
          if (f is! File) {
            continue;
          }
          final ext = f.path.toLowerCase().split('.').last;
          const supported = ['pdf', 'docx', 'md', 'txt'];
          if (supported.contains(ext)) {
            await MobileRag.instance.addDocumentFromFile(f.path);
            count++;
          }
        }
      }
    } catch (_) {
      // Каталог недоступен — пропускаем.
    }
    return count;
  }

  /// Гибридный поиск: собранный контекст для промпта LLM.
  /// Пустая строка — ничего не найдено или RAG отключён.
  Future<String> retrieveContext(String query, {int tokenBudget = 1500}) async {
    if (!_ready) {
      return '';
    }
    try {
      final result = await MobileRag.instance
          .searchHybridWithContext(query, tokenBudget: tokenBudget);
      // Объект результата — ответоподобный; поле текста берём динамически,
      // чтобы не зависеть от имени поля в конкретной версии пакета.
      final dyn = result as dynamic;
      try {
        return dyn.text as String;
      } catch (_) {
        try {
          return dyn.context as String;
        } catch (_) {
          return '';
        }
      }
    } catch (_) {
      // Ошибка поиска не должна ломать ассистента — отвечаем без контекста.
      return '';
    }
  }
}
