/// Сообщение чата ассистента.
library;

/// Одна реплика диалога.
class ChatMessage {
  const ChatMessage({
    required this.text,
    required this.isUser,
    this.sourceLabel = '',
  });

  /// Текст реплики.
  final String text;

  /// true — пользователь, false — ассистент.
  final bool isUser;

  /// Подпись источника ответа («Встроенная база», «LLM + база знаний»).
  final String sourceLabel;

  /// Реплика пользователя.
  factory ChatMessage.user(String text) =>
      ChatMessage(text: text, isUser: true);

  /// Ответ ассистента с подписью источника.
  factory ChatMessage.assistant(String text, {String sourceLabel = ''}) =>
      ChatMessage(text: text, isUser: false, sourceLabel: sourceLabel);

  /// Копия с новым текстом (для подстановки ответа вместо «Думаю…»).
  ChatMessage withText(String newText) => ChatMessage(
        text: newText,
        isUser: isUser,
        sourceLabel: sourceLabel,
      );
}
