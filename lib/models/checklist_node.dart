/// Узел дерева диагностики (шаг 5): «Двигатель не заводится» →
/// «Проверь искру» → «Проверь подачу топлива» → …
///
/// Дерево хранится в SQLite одним способом: parent_id (adjacency list) —
/// простые вставки и обходы вглубь для чек-листа.
library;

/// Один шаг диагностического чек-листа.
class ChecklistNode {
  const ChecklistNode({
    required this.id,
    required this.title,
    required this.detail,
    this.parentId,
    this.orderIndex = 0,
  });

  /// PK в SQLite.
  final int id;

  /// FK на родительский узел; null — это корневая проблема («не заводится»).
  final int? parentId;

  /// Короткий заголовок узла: «Проверь искру».
  final String title;

  /// Развёрнутое пояснение «как проверять»: снять колпак, вставить запасную
  /// свечу, прокрутить стартером, смотреть на искру между электродами…
  final String detail;

  /// Порядок показа среди узлов одного родителя.
  final int orderIndex;

  /// Корневой ли это узел (верхний уровень чек-листа).
  bool get isRoot => parentId == null;
}
