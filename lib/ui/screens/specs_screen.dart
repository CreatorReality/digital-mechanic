/// Экран таблиц характеристик двигателя: зазоры клапанов, свеча,
/// масло, моменты затяжки, прочее. Каждая строка показывает источник;
/// неподтверждённые (аналог по классу) помечены янтарным значком.
library;

import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../models/engine_model.dart';
import '../../services/database_service.dart';

/// Экран характеристик одного двигателя.
class SpecsScreen extends StatelessWidget {
  const SpecsScreen({required this.engine, super.key});

  /// Двигатель, чьи характеристики показываем.
  final Engine engine;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(engine.displayName)),
      body: FutureBuilder<Map<String, List<EngineSpec>>>(
        future: DatabaseService.instance.getSpecsGrouped(engine.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final grouped = snapshot.data ?? const <String, List<EngineSpec>>{};
          if (grouped.isEmpty) {
            return const Center(child: Text('Нет данных в базе.'));
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (engine.displacementCc != null ||
                  engine.boreStroke.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      [
                        if (engine.displacementCc != null)
                          'Объём: ${engine.displacementCc} см³',
                        if (engine.boreStroke.isNotEmpty)
                          'Диаметр×ход: ${engine.boreStroke} мм',
                        if (engine.power.isNotEmpty) engine.power,
                        if (engine.classRef.isNotEmpty) engine.classRef,
                      ].join(' · '),
                    ),
                  ),
                ),
              for (final entry in grouped.entries)
                _CategoryCard(
                  title: kCategoryTitles[entry.key] ?? entry.key,
                  specs: entry.value,
                ),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Значок «~» — значение дано по аналогии с классом-прототипом '
                  'и требует сверки с паспортом вашего двигателя.',
                  style: TextStyle(fontSize: 12, color: Colors.white54),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Карточка одной категории характеристик с таблицей.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.title, required this.specs});

  final String title;
  final List<EngineSpec> specs;

  @override
  Widget build(BuildContext context) {
    // Источники строк категории (уникальные, краткие).
    final sources = specs.map((s) => s.source).toSet().toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            // Широкие таблицы обёрнуты в горизонтальный скролл, чтобы
            // не ломать вёрстку на узких экранах.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: const {
                  0: IntrinsicColumnWidth(),
                  1: IntrinsicColumnWidth(),
                },
                children: [
                  for (final s in specs)
                    TableRow(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!s.verified) ...[
                                const Text('~',
                                    style: TextStyle(
                                        color: Colors.amberAccent,
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(width: 4),
                              ],
                              Flexible(child: Text(s.parameter)),
                            ],
                          ),
                        ),
                        // ИСПРАВЛЕНИЕ: Заменили vertical: 6 на top: 6, bottom: 6
                        Padding(
                          padding:
                              const EdgeInsets.only(left: 24, top: 6, bottom: 6),
                          child: Text(
                            s.valueWithUnit,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            if (sources.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Источник: ${sources.join('; ')}',
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
