/// Заметка пользователя к двигателю (CRUD в SQLite).
///
/// Пример из ТЗ: «у Lifan 190F часто откручивается маховик».
library;

/// Пользовательская заметка, привязанная к конкретному двигателю.
class Note {
  const Note({
    required this.id,
    required this.engineId,
    required this.text,
    required this.createdAt,
    this.updatedAt,
    this.tag = '',
  });

  /// PK в SQLite (autoincrement).
  final int id;

  /// FK на Engine.id — заметка всегда принадлежит двигателю.
  final int engineId;

  /// Текст заметки (свободная форма, многострочный).
  final String text;

  /// Дата создания (локальное время, ISO-строка в БД).
  final DateTime createdAt;

  /// Дата последнего редактирования (null — не редактировалась).
  final DateTime? updatedAt;

  /// Необязательная метка: «болезни модели», «мой опыт», «расходники»…
  final String tag;

  /// Отформатированная дата для списка заметок.
  String get createdLabel =>
      '${createdAt.day.toString().padLeft(2, '0')}.'
      '${createdAt.month.toString().padLeft(2, '0')}.'
      '${createdAt.year}';

  /// Сборка из строки SQLite.
  factory Note.fromRow(Map<String, Object?> row) => Note(
        id: row['id'] as int,
        engineId: row['engine_id'] as int,
        text: (row['text'] as String?) ?? '',
        createdAt: DateTime.tryParse((row['created_at'] as String?) ?? '') ??
            DateTime.now(),
        updatedAt: DateTime.tryParse((row['updated_at'] as String?) ?? ''),
        tag: (row['tag'] as String?) ?? '',
      );

  /// В SQL-строку для INSERT/UPDATE.
  Map<String, Object?> toRow() => {
        'engine_id': engineId,
        'text': text,
        'tag': tag.isEmpty ? null : tag,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };
}
