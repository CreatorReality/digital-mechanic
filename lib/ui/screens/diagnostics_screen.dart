/// Экран древовидной диагностики: чек-листы из SQLite
/// («Двигатель не заводится» -> «Проверь искру» -> «Проверь подачу топлива»).
/// Пройденные шаги отмечаются галочкой (состояние локальное, в рамках сессии).
library;

import 'package:flutter/material.dart';

import '../../models/checklist_node.dart';
import '../../services/database_service.dart';

/// Экран диагностики.
class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  List<ChecklistNode>? _nodes;
  final Set<int> _checked = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final nodes = await DatabaseService.instance.getChecklistNodes();
    if (!mounted) {
      return;
    }
    setState(() => _nodes = nodes);
  }

  @override
  Widget build(BuildContext context) {
    final nodes = _nodes;
    if (nodes == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (nodes.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Дерево диагностики пусто: база данных не инициализирована.\n'
            'Запустите приложение штатно (main()) — сид загрузится сам.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    // Группируем детей по родителям.
    final children = <int, List<ChecklistNode>>{};
    final roots = <ChecklistNode>[];
    for (final n in nodes) {
      if (n.parentId == null) {
        roots.add(n);
      } else {
        children.putIfAbsent(n.parentId!, () => []).add(n);
      }
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text('Диагностика', style: Theme.of(context).textTheme.titleLarge),
        const Text(
            'Раскрывайте ветки и отмечайте выполненные шаги галочкой.'),
        const SizedBox(height: 8),
        for (final root in roots)
          Card(child: _NodeTile(node: root, children: children)),
      ],
    );
  }
}

/// Рекурсивный виджет узла дерева.
class _NodeTile extends StatelessWidget {
  const _NodeTile({required this.node, required this.children});

  final ChecklistNode node;
  final Map<int, List<ChecklistNode>> children;

  @override
  Widget build(BuildContext context) {
    final kids = children[node.id] ?? const <ChecklistNode>[];
    if (kids.isEmpty) {
      // Лист дерева: шаг проверки с описанием и галочкой.
      return CheckboxListTile(
        value: _checkedOf(context),
        onChanged: (v) => _toggle(context, v == true),
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(node.title),
        subtitle: node.detail.isEmpty ? null : Text(node.detail),
      );
    }
    return ExpansionTile(
      initiallyExpanded: true,
      title: Text(node.title),
      subtitle: node.detail.isEmpty ? null : Text(node.detail),
      childrenPadding: const EdgeInsets.only(left: 8),
      children: [
        for (final kid in kids)
          _NodeTile(node: kid, children: children),
      ],
    );
  }

  bool _checkedOf(BuildContext context) {
    final state = context.findAncestorStateOfType<_DiagnosticsScreenState>();
    return state?._checked.contains(node.id) ?? false;
  }

  void _toggle(BuildContext context, bool value) {
    final state = context.findAncestorStateOfType<_DiagnosticsScreenState>();
    if (state == null) {
      return;
    }
    state.setState(() {
      if (value) {
        state._checked.add(node.id);
      } else {
        state._checked.remove(node.id);
      }
    });
  }
}
