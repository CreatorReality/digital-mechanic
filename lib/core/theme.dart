/// Тема приложения: тёмная «гаражная» палитра, крупные элементы управления —
/// приложение рассчитано на использование одной рукой в мастерской.
library;

import 'package:flutter/material.dart';

/// Светло-оранжевый акцент (цвет инструмента/безопасности).
const Color _accent = Color(0xFFF59E0B);

/// Основная тёмная тема приложения.
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: _accent,
    brightness: Brightness.dark,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    appBarTheme: const AppBarTheme(centerTitle: true),
    // Крупная типографика: в цеху смотрят на экран издалека.
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(fontSize: 17),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52), // крупные кнопки под палец
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
    ),
    cardTheme: const CardThemeData(
      elevation: 1,
      margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),
  );
}
