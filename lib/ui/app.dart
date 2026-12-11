/// Оболочка приложения: нижняя навигация между пятью модулями.
library;

import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/engine_select_screen.dart';
import 'screens/assistant_screen.dart';
import 'screens/notes_screen.dart';
import 'screens/diagnostics_screen.dart';

/// Вкладки нижней навигации.
class _Tab {
  const _Tab(this.label, this.icon, this.builder);

  final String label;
  final IconData icon;
  final WidgetBuilder builder;
}

const List<_Tab> _tabs = [
  _Tab('Главная', Icons.home_outlined, HomeScreen.new),
  _Tab('Двигатели', Icons.settings_outlined, EngineSelectScreen.new),
  _Tab('Ассистент', Icons.mic_none, AssistantScreen.new),
  _Tab('Заметки', Icons.sticky_note_2_outlined, NotesScreen.new),
  _Tab('Диагностика', Icons.account_tree_outlined, DiagnosticsScreen.new),
];

/// Scaffold с NavigationBar — каркас навигации.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [for (final tab in _tabs) tab.builder(context)],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final tab in _tabs)
            NavigationDestination(icon: Icon(tab.icon), label: tab.label),
        ],
      ),
    );
  }
}
