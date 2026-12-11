/// Экран чата с голосовым ассистентом.
///
/// Полный поток из ТЗ: «Нажми и говори» -> офлайн-STT (whisper) -> поиск
/// контекста (SQLite + RAG) -> LLM формирует ответ -> TTS озвучивает.
/// Всё деградирует мягко: нет STT — ввод текстом; нет LLM — точные цифры
/// из встроенной базы; нет TTS — только текст на экране.
library;

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../llm/llm_service.dart';
import '../../models/chat_message.dart';
import '../../services/assistant_service.dart';
import '../../services/database_service.dart';
import '../../services/settings_service.dart';
import '../../services/voice_service.dart';
import 'engine_select_screen.dart';

/// Лог диалога.
final chatLogProvider =
    StateNotifierProvider<ChatLog, List<ChatMessage>>((ref) => ChatLog());

/// Хранилище сообщений чата.
class ChatLog extends StateNotifier<List<ChatMessage>> {
  ChatLog() : super(const []);

  /// Добавить сообщение, вернуть его индекс.
  int append(ChatMessage msg) {
    state = [...state, msg];
    return state.length - 1;
  }

  /// Заменить последнее сообщение (например, «Думаю…» на готовый ответ).
  void replaceLast(ChatMessage msg) {
    if (state.isEmpty) {
      state = [msg];
      return;
    }
    state = [...state.sublist(0, state.length - 1), msg];
  }

  /// Очистить диалог.
  void clear() => state = const [];
}

/// Экран ассистента.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _inputCtrl = TextEditingController();
  bool _busy = false;
  bool _llmBusy = false;

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Отправка вопроса
  // ------------------------------------------------------------------

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _busy) {
      return;
    }
    _inputCtrl.clear();
    final log = ref.read(chatLogProvider.notifier);
    log.append(ChatMessage.user(q));
    log.append(const ChatMessage(
        text: 'Ищу в документации и формирую ответ…', isUser: false));
    setState(() => _busy = true);
    try {
      final engineId = ref.read(selectedEngineIdProvider);
      final engine = engineId == null
          ? null
          : await DatabaseService.instance.getEngine(engineId);
      final answer = await AssistantService.instance.ask(q, engine: engine);
      log.replaceLast(ChatMessage.assistant(
        answer.text,
        sourceLabel: answer.sourceLabel,
      ));
      // Озвучивание ответа, если включено в настройках.
      if (SettingsService.instance
          .getBool(SettingsKeys.ttsEnabled, fallback: true)) {
        await VoiceService.instance.speak(answer.text);
        if (mounted) {
          setState(() {});
        }
      }
    } catch (e) {
      log.replaceLast(
          ChatMessage.assistant('Ошибка: $e', sourceLabel: ''));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ------------------------------------------------------------------
  // Голосовой ввод
  // ------------------------------------------------------------------

  Future<void> _onMic() async {
    final voice = VoiceService.instance;
    if (!voice.isSttReady) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(voice.sttReason ?? 'Распознавание речи недоступно — '
            'введите вопрос текстом.'),
      ));
      return;
    }
    if (voice.state == VoiceState.listening) {
      // Стоп: распознаём и отправляем.
      setState(() {});
      try {
        final text = await voice.stopAndTranscribe();
        if (text.isNotEmpty) {
          await _send(text);
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString())));
      }
      if (mounted) {
        setState(() {});
      }
      return;
    }
    // Старт записи.
    try {
      await voice.startListening();
      setState(() {});
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  // ------------------------------------------------------------------
  // Загрузка LLM
  // ------------------------------------------------------------------

  Future<void> _loadLlm() async {
    setState(() => _llmBusy = true);
    await LlmService.instance.load();
    if (mounted) {
      setState(() => _llmBusy = false);
    }
  }

  // ------------------------------------------------------------------
  // UI
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatLogProvider);
    final voice = VoiceService.instance;
    final ttsEnabled = SettingsService.instance
        .getBool(SettingsKeys.ttsEnabled, fallback: true);

    return Scaffold(
      body: Column(
        children: [
          _buildLlmBanner(context),
          Expanded(
            child: messages.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Спросите голосом или текстом:\n'
                        '«Какие зазоры клапанов у GX200?»\n'
                        '«Сколько масла заливать в Lifan 168F?»\n\n'
                        'Вопросы по цифрам работают даже без LLM-модели — '
                        'из встроенной базы.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: messages.length,
                    itemBuilder: (context, i) {
                      final m = messages[i];
                      return _bubble(context, m);
                    },
                  ),
          ),
          // Строка ввода: микрофон + текст + отправка.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: _busy ? null : _onMic,
                    icon: Icon(
                      voice.state == VoiceState.listening
                          ? Icons.stop
                          : Icons.mic,
                      size: 28,
                    ),
                    tooltip: voice.state == VoiceState.listening
                        ? 'Остановить и распознать'
                        : 'Нажми и говори',
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _busy ? null : _send,
                      decoration: const InputDecoration(
                          hintText: 'Введите вопрос…'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _busy ? null : () => _send(_inputCtrl.text),
                    icon: const Icon(Icons.send, size: 26),
                    tooltip: 'Отправить',
                  ),
                  IconButton(
                    onPressed: () async {
                      final next = !SettingsService.instance
                          .getBool(SettingsKeys.ttsEnabled, fallback: true);
                      await SettingsService.instance
                          .setBool(SettingsKeys.ttsEnabled, next);
                      if (!next) {
                        await VoiceService.instance.stopSpeaking();
                      }
                      setState(() {});
                    },
                    icon: Icon(
                      ttsEnabled ? Icons.volume_up : Icons.volume_off,
                      size: 24,
                    ),
                    tooltip: ttsEnabled
                        ? 'Озвучивание включено'
                        : 'Озвучивание выключено',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Баннер состояния LLM: подсказка или кнопка загрузки модели.
  Widget _buildLlmBanner(BuildContext context) {
    final llm = LlmService.instance;
    if (llm.isReady) {
      return const SizedBox.shrink();
    }
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: _llmBusy
            ? const Row(
                children: [
                  SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 12),
                  Text('Загружаю модель (это может занять минуту)…'),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: Text(
                      switch (llm.status) {
                        LlmStatus.modelMissing =>
                          'Файл модели .gguf не найден. Ассистент отвечает '
                              'по встроенной базе; полный чат — после загрузки '
                              'модели (см. «Главная»).',
                        LlmStatus.error =>
                          'Ошибка LLM: ${llm.errorDetail ?? '—'}',
                        _ => 'Модель не загружена. Точные цифры по двигателям '
                              'работают и без неё.',
                      },
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadLlm,
                    child: const Text('Загрузить модель'),
                  ),
                ],
              ),
      ),
    );
  }

  /// Пузырь сообщения.
  Widget _bubble(BuildContext context, ChatMessage m) {
    final isUser = m.isUser;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 560),
        decoration: BoxDecoration(
          color: isUser
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            MarkdownBody(data: m.text),
            if (!isUser && m.sourceLabel.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                m.sourceLabel,
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
