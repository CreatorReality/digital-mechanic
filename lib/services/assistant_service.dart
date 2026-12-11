/// Оркестратор ассистента: вопрос -> ответ, максимально честный по данным.
///
/// Приоритет источников ответа:
///   1. точные цифры из SQLite — детерминированно, без «галлюцинаций» LLM;
///   2. LLM + контекст (спецификации из БД + RAG-фрагменты мануалов);
///   3. LLM без контекста (модель предупредит, если данных нет);
///   4. без LLM — детерминированный ответ из встроенной базы + подсказка
///      как включить модель.
library;

import '../core/constants.dart';
import '../llm/llm_service.dart';
import '../models/engine_model.dart';
import '../rag/rag_service.dart';
import '../services/database_service.dart';

/// Ответ ассистента.
class AssistantAnswer {
  const AssistantAnswer({required this.text, required this.sourceLabel});

  /// Текст ответа (Markdown).
  final String text;

  /// Подпись источника для UI: «Встроенная база», «LLM + база знаний»…
  final String sourceLabel;
}

/// Синглтон-оркестратор.
class AssistantService {
  AssistantService._();
  static final AssistantService instance = AssistantService._();

  /// Задать вопрос и получить ответ.
  Future<AssistantAnswer> ask(String question, {Engine? engine}) async {
    final q = question.trim();
    if (q.isEmpty) {
      return const AssistantAnswer(
          text: 'Задайте вопрос — например: «Какие зазоры клапанов у GX200?»',
          sourceLabel: '');
    }

    final db = DatabaseService.instance;

    // 1. Двигатель из вопроса (или выбранный в UI).
    final found = await db.findEngine(q) ?? engine;
    final cats = db.categoriesFromQuery(q);

    // 2. Точные спецификации из встроенной базы.
    var specs = const <EngineSpec>[];
    if (found != null) {
      specs = await db.getSpecs(found.id, categories: cats);
    }
    final specContext =
        (found != null && specs.isNotEmpty)
            ? db.specsToContext(specs, found.displayName)
            : '';

    // 3. RAG-контекст из документации (пусто, если RAG не установлен).
    final ragContext = await RagService.instance.retrieveContext(q);

    // 4. LLM готова — формируем ответ с контекстом.
    final llm = LlmService.instance;
    if (llm.isReady) {
      final combined = [
        if (specContext.isNotEmpty) specContext,
        if (ragContext.isNotEmpty) 'Фрагменты документации:\n$ragContext',
      ].join('\n\n');
      try {
        final answer = await llm.askCompleted(q, context: combined);
        return AssistantAnswer(
          text: answer.trim(),
          sourceLabel:
              combined.isEmpty ? 'LLM (без контекста)' : 'LLM + база знаний',
        );
      } catch (e) {
        // Модель упала — отдаём детерминированные данные из базы, если есть.
        if (specContext.isNotEmpty) {
          return AssistantAnswer(
            text: '${_directAnswer(specs)}\n\n'
                '_(Модель не ответила: $e — показаны данные встроенной базы.)_',
            sourceLabel: 'Встроенная база',
          );
        }
        return AssistantAnswer(
          text: 'Ошибка генерации ответа: $e',
          sourceLabel: '',
        );
      }
    }

    // 5. Без LLM: честный ответ из базы или инструкция.
    if (specContext.isNotEmpty) {
      return AssistantAnswer(
        text: _directAnswer(specs),
        sourceLabel: 'Встроенная база (модель LLM не загружена)',
      );
    }
    final hint = await LlmService.modelsDirHint();
    return AssistantAnswer(
      text: 'Модель LLM не загружена, а во встроенной базе нет ответа '
          'на этот вопрос.\n\n'
          '**Как включить полный ассистент:** скачайте заранее '
          '`${kChatModelFileName}` (Qwen2.5 1.5B Instruct Q4_K_M) и положите '
          'в каталог моделей:\n`$hint`\n'
          'Затем откройте вкладку «Ассистент» и нажмите «Загрузить модель».\n\n'
          'Вопросы по зазорам, свечам, маслу и моментам затяжки работают '
          'и без модели — просто назовите двигатель.',
      sourceLabel: '',
    );
  }

  /// Детерминированный ответ из спецификаций (без участия LLM).
  String _directAnswer(List<EngineSpec> specs) {
    final buf = StringBuffer('Данные из встроенной базы:\n');
    for (final s in specs) {
      buf.write('- ${s.parameter}: **${s.valueWithUnit}**');
      if (!s.verified) {
        buf.write(' _(аналог по классу — сверьте с паспортом)_');
      }
      buf.writeln();
    }
    return buf.toString().trim();
  }
}
