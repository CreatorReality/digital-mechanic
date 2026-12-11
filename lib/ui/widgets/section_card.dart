/// Переиспользуемые UI-виджеты проекта.
///
/// Наполнится в шаге 5 (таблицы характеристик, карточки двигателей,
/// индикатор записи голоса).
library;

import 'package:flutter/material.dart';

/// Секционная карточка с заголовком — базовый строительный блок экранов.
class SectionCard extends StatelessWidget {
  const SectionCard({required this.title, required this.child, super.key});

  /// Заголовок секции («Зазоры клапанов», «Моменты затяжки»…).
  final String title;

  /// Содержимое секции.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}
