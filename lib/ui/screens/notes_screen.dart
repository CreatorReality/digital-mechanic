/// Экран заметок пользователя: CRUD к каждой модели двигателя.
/// Пример из ТЗ: «у Lifan 190F часто откручивается маховик».
library;

import 'package:flutter/material.dart';

import '../../models/engine_model.dart';
import '../../models/note.dart';
import '../../services/database_service.dart';
import '../../services/settings_service.dart';

/// Экран заметок.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  List<Engine> _engines = const [];
  int? _engineId;
  List<Note> _notes = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  /// Перечитать двигатели и заметки выбранного двигателя.
  Future<void> _reload() async {
    setState(() => _loading = true);
    final engines = await DatabaseService.instance.getEngines();
    _engineId ??=
        SettingsService.instance.getInt(SettingsKeys.lastEngineId);
    if (_engineId != null &&
        !engines.any((e) => e.id == _engineId)) {
      _engineId = null;
    }
    _engineId ??= engines.isNotEmpty ? engines.first.id : null;
    final notes = _engineId == null
        ? const <Note>[]
        : await DatabaseService.instance.getNotes(engineId: _engineId);
    if (!mounted) {
      return;
    }
    setState(() {
      _engines = engines;
      _notes = notes;
      _loading = false;
    });
  }

  /// Диалог добавления/редактирования заметки.
  Future<void> _addOrEdit({Note? existing}) async {
    if (_engineId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Сначала выберите двигатель на вкладке «Двигатели».')));
      return;
    }
    final textCtrl = TextEditingController(text: existing?.text ?? '');
    final tagCtrl = TextEditingController(text: existing?.tag ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existing == null ? 'Новая заметка' : 'Редактировать'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: textCtrl,
              maxLines: 5,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Наблюдение',
                hintText: 'Например: у Lifan 190F часто откручивается маховик',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: tagCtrl,
              decoration: const InputDecoration(
                labelText: 'Метка (необязательно)',
                hintText: 'болезни модели / мой опыт / расходники',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
    if (saved != true) {
      return;
    }
    final text = textCtrl.text.trim();
    if (text.isEmpty) {
      return;
    }
    if (existing == null) {
      await DatabaseService.instance
          .addNote(_engineId!, text, tag: tagCtrl.text.trim());
    } else {
      await DatabaseService.instance
          .updateNote(existing.id, text, tag: tagCtrl.text.trim());
    }
    await _reload();
  }

  /// Диалог удаления.
  Future<void> _delete(Note note) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить заметку?'),
        content: Text(note.text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await DatabaseService.instance.deleteNote(note.id);
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Выбор двигателя, к которому привязаны заметки.
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: DropdownButtonFormField<int>(
                    value: _engineId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Двигатель'),
                    items: [
                      for (final e in _engines)
                        DropdownMenuItem<int>(
                          value: e.id,
                          child: Text(e.displayName),
                        ),
                    ],
                    onChanged: (id) {
                      if (id != null) {
                        setState(() => _engineId = id);
                        _reload();
                      }
                    },
                  ),
                ),
                Expanded(
                  child: _notes.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Заметок пока нет.\n'
                              'Добавьте свои наблюдения по этой модели — '
                              'например: «часто откручивается маховик».',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(12),
                          children: [
                            for (final note in _notes)
                              Card(
                                child: ListTile(
                                  title: Text(note.text),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (note.tag.isNotEmpty)
                                        Text('Метка: ${note.tag}'),
                                      Text(note.createdLabel),
                                    ],
                                  ),
                                  onLongPress: () => _delete(note),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => _addOrEdit(
                                        existing: note),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            const Text(
                              'Удаление — долгое нажатие на заметку.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 12, color: Colors.white54),
                            ),
                          ],
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addOrEdit,
        icon: const Icon(Icons.add),
        label: const Text('Добавить заметку'),
      ),
    );
  }
}
