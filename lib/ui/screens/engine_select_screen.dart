/// Экран выбора двигателя: Honda GX и китайские клоны (список из SQLite).
/// Выбор сохраняется в настройках; тап открывает таблицу характеристик.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/engine_model.dart';
import '../../services/database_service.dart';
import '../../services/settings_service.dart';
import 'specs_screen.dart';

/// Выбранный двигатель (id из БД; null — ничего не выбрано).
final selectedEngineIdProvider = StateProvider<int?>((ref) => null);

/// Экран выбора двигателя.
class EngineSelectScreen extends ConsumerStatefulWidget {
  const EngineSelectScreen({super.key});

  @override
  ConsumerState<EngineSelectScreen> createState() => _EngineSelectScreenState();
}

class _EngineSelectScreenState extends ConsumerState<EngineSelectScreen> {
  late Future<List<Engine>> _enginesFuture;

  @override
  void initState() {
    super.initState();
    _enginesFuture = DatabaseService.instance.getEngines();
    // Восстанавливаем последний выбор.
    final saved = SettingsService.instance.getInt(SettingsKeys.lastEngineId);
    if (saved != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(selectedEngineIdProvider.notifier).state = saved;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = ref.watch(selectedEngineIdProvider);

    return FutureBuilder<List<Engine>>(
      future: _enginesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final engines = snapshot.data ?? const <Engine>[];
        if (engines.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Справочник пуст.\nБаза данных не инициализирована — '
                'запустите приложение штатно (main()), оно создаст '
                'и заполнит SQLite автоматически.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Text('Выберите двигатель',
                style: Theme.of(context).textTheme.titleLarge),
            const Text('Тап — открыть таблицу характеристик.'),
            const SizedBox(height: 8),
            for (final engine in engines)
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.settings_outlined,
                    size: 30,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(engine.displayName),
                  subtitle: Text(
                    '${engine.classRef.isEmpty ? '—' : engine.classRef}'
                    '${engine.displacementCc != null ? ' · ${engine.displacementCc} см³' : ''}',
                  ),
                  trailing: selectedId == engine.id
                      ? Icon(Icons.check_circle,
                          color: Theme.of(context).colorScheme.primary)
                      : const Icon(Icons.chevron_right),
                  onTap: () {
                    ref.read(selectedEngineIdProvider.notifier).state =
                        engine.id;
                    SettingsService.instance
                        .setInt(SettingsKeys.lastEngineId, engine.id);
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => SpecsScreen(engine: engine),
                    ));
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
