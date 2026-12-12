import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/app_env.dart';
import 'core/theme.dart';
import 'rag/rag_service.dart';
import 'services/database_service.dart';
import 'services/settings_service.dart';
import 'services/voice_service.dart';
import 'ui/app.dart';

/// Точка входа «Цифрового Механика».
///
/// Порядок инициализации важен:
///  1. binding + фабрика SQLite (Windows -> sqflite_common_ffi);
///  2. настройки и база данных;
///  3. TTS и RAG инициализируются в фоне, не блокируя UI;
///  4. NobodyWho инициализируется только при явном использовании LLM или STT.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppEnv.initDatabaseFactory();

  await SettingsService.instance.init();
  try {
    await DatabaseService.instance.init();
  } catch (_) {
    // База не открылась (нет прав и т.п.) — экраны покажут подсказки.
  }

  unawaited(VoiceService.instance.init());
  unawaited(RagService.instance.init());

  runApp(const ProviderScope(child: DigitalMechanicApp()));
}

/// Корневой виджет: MaterialApp с тёмной «гаражной» темой.
class DigitalMechanicApp extends StatelessWidget {
  const DigitalMechanicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Цифровой Механик',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const AppShell(),
    );
  }
}
