/// Сервис локальной LLM на базе NobodyWho.
///
/// Модель: Qwen2.5-1.5B-Instruct Q4_K_M (резерв — TinyLlama), файл .gguf
/// кладёт пользователь:
///   * Windows:  <папка_с_exe>\models\
///   * Android:  <внешний каталог приложения>/files/models/
/// (подробная инструкция — assets/models/README.md).
///
/// API NobodyWho (официальная документация):
///   NobodyWho.init() — один раз перед первым использованием native API;
///   Chat.fromPath(modelPath:, systemPrompt:) — загрузка модели;
///   chat.ask(text) — поток токенов (await for) с .completed() для полного
///   ответа. GPU (Vulkan) включён по умолчанию.
library;

import 'package:nobodywho/nobodywho.dart' as nobodywho;

import '../core/app_env.dart';
import '../core/constants.dart';
import '../core/nobodywho_runtime.dart';

/// Состояние загрузки модели.
enum LlmStatus { notLoaded, loading, ready, modelMissing, error }

/// Синглтон-сервис LLM.
class LlmService {
  LlmService._();
  static final LlmService instance = LlmService._();

  nobodywho.Chat? _chat;
  LlmStatus status = LlmStatus.notLoaded;
  String? errorDetail;

  /// Модель загружена и готова отвечать.
  bool get isReady => status == LlmStatus.ready;

  /// Путь каталога моделей (подсказка в UI, если модель не найдена).
  static Future<String> modelsDirHint() => AppEnv.modelsDir();

  /// Загрузить GGUF-модель с диска. Тяжёлая операция (~1 ГБ в ОЗУ) —
  /// вызывается по кнопке «Загрузить модель» на экране ассистента.
  Future<void> load() async {
    if (_chat != null) {
      return;
    }
    final modelPath = await AppEnv.findChatModel();
    if (modelPath == null) {
      status = LlmStatus.modelMissing;
      return;
    }
    status = LlmStatus.loading;
    try {
      await NobodyWhoRuntime.ensureInitialized();
      _chat = await nobodywho.Chat.fromPath(
        modelPath: modelPath,
        systemPrompt: kSystemPrompt,
      );
      status = LlmStatus.ready;
      errorDetail = null;
    } catch (e) {
      _chat = null;
      errorDetail = e.toString();
      status = LlmStatus.error;
    }
  }

  /// Задать вопрос: полный ответ (внутри ждём завершения генерации).
  Future<String> askCompleted(String question, {String context = ''}) async {
    final chat = _chat;
    if (chat == null) {
      throw StateError('LLM не загружена');
    }
    final response = chat.ask(_buildPrompt(question, context));
    return response.completed();
  }

  /// Задать вопрос: поток токенов (для живой печати в чате).
  Stream<String> ask(String question, {String context = ''}) async* {
    final chat = _chat;
    if (chat == null) {
      throw StateError('LLM не загружена');
    }
    await for (final token in chat.ask(_buildPrompt(question, context))) {
      yield token;
    }
  }

  /// Сборка промпта: контекст документации + вопрос.
  /// (Историю диалога Chat хранит сам; системный промпт задан при загрузке.)
  String _buildPrompt(String question, String context) {
    final buf = StringBuffer();
    final ctx = context.trim();
    if (ctx.isNotEmpty) {
      buf
        ..writeln('КОНТЕКСТ ИЗ ДОКУМЕНТАЦИИ (используй только эти цифры):')
        ..writeln(ctx)
        ..writeln();
    }
    buf.writeln('ВОПРОС: $question');
    return buf.toString();
  }
}
