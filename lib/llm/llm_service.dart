/// Сервис локальной LLM на базе NobodyWho.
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

  bool get isReady => status == LlmStatus.ready;
  static Future<String> modelsDirHint() => AppEnv.modelsDir();

  /// Загрузить GGUF-модель с диска.
  Future<void> load() async {
    if (_chat != null) return;
    
    final modelPath = await AppEnv.findChatModel();
    if (modelPath == null) {
      status = LlmStatus.modelMissing;
      return;
    }
    
    status = LlmStatus.loading;
    try {
      await NobodyWhoRuntime.ensureInitialized();
      
      // Возвращаем стандартные параметры, которые точно поддерживаются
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

  Future<String> askCompleted(String question, {String context = ''}) async {
    final chat = _chat;
    if (chat == null) throw StateError('LLM не загружена');
    final response = chat.ask(_buildPrompt(question, context));
    return response.completed();
  }

  Stream<String> ask(String question, {String context = ''}) async* {
    final chat = _chat;
    if (chat == null) throw StateError('LLM не загружена');
    await for (final token in chat.ask(_buildPrompt(question, context))) {
      yield token;
    }
  }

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
