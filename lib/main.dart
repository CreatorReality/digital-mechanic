import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nobodywho/nobodywho.dart' as nobodywho;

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
///  2. NobodyWho.init() — ровно один раз за жизнь приложения (требование
///     пакета). При недоступной нативной библиотеке приложение всё равно
///     стартует: справочник/диагностика/заметки работают без LLM;
///  3. настройки и база данных;
///  4. голос (TTS/STT) и RAG инициализируются в фоне, не блокируя UI.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppEnv.initDatabaseFactory();

  try {
    await nobodywho.NobodyWho.init();
  } catch (_) {
    // LLM/STT будут недоступны — интерфейс деградирует до текстовых
    // ответов из встроенной базы.
  }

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
