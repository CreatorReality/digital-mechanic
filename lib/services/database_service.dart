/// Сервис базы данных SQLite: схема, сид из assets/db/engines_seed.json,
/// запросы двигателей/характеристик/заметок/чек-листов и детерминированный
/// поиск для ассистента.
///
/// * Android: платформенный sqflite;
/// * Windows: sqflite_common_ffi (фабрику переключает AppEnv.initDatabaseFactory).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:sqflite/sqflite.dart';

import '../core/app_env.dart';
import '../core/constants.dart';
import '../models/checklist_node.dart';
import '../models/engine_model.dart';
import '../models/note.dart';

/// Синглтон-сервис БД.
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Database? _db;
  bool _ready = false;

  /// База инициализирована и засеяна.
  bool get isReady => _ready;

  /// Открыть/создать базу и засеять данными (один раз в main()).
  Future<void> init() async {
    if (_ready) {
      return;
    }
    final dir = await AppEnv.appSupportDir();
    final path = '$dir${Platform.pathSeparator}$kDbFileName';
    final db = await openDatabase(path, version: 1, onCreate: _createSchema);
    _db = db;
    await _seedIfNeeded(db);
    _ready = true;
  }

  // ------------------------------------------------------------------
  // Схема
  // ------------------------------------------------------------------

  Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE engines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        brand TEXT NOT NULL,
        model TEXT NOT NULL,
        class_ref TEXT,
        displacement_cc INTEGER,
        bore_stroke TEXT,
        power TEXT,
        search_key TEXT
      )''');
    await db.execute('''
      CREATE TABLE engine_specs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        engine_id INTEGER NOT NULL,
        category TEXT NOT NULL,
        parameter TEXT NOT NULL,
        value TEXT NOT NULL,
        unit TEXT,
        source TEXT,
        verified INTEGER NOT NULL DEFAULT 1,
        note TEXT
      )''');
    await db.execute('''
      CREATE TABLE notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        engine_id INTEGER NOT NULL,
        text TEXT NOT NULL,
        tag TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )''');
    await db.execute('''
      CREATE TABLE checklist_nodes (
        id INTEGER PRIMARY KEY,
        parent_id INTEGER,
        order_index INTEGER NOT NULL DEFAULT 0,
        title TEXT NOT NULL,
        detail TEXT NOT NULL
      )''');
    await db.execute(
        'CREATE INDEX idx_specs_engine ON engine_specs(engine_id)');
    await db.execute(
        'CREATE INDEX idx_notes_engine ON notes(engine_id)');
    await db.execute(
        'CREATE INDEX idx_checklist_parent ON checklist_nodes(parent_id)');
  }

  // ------------------------------------------------------------------
  // Сид: assets/db/engines_seed.json -> SQLite (если таблицы пусты)
  // ------------------------------------------------------------------

  Future<void> _seedIfNeeded(Database db) async {
    final countRows = await db.rawQuery('SELECT COUNT(*) AS c FROM engines');
    final count = (countRows.first['c'] as int?) ?? 0;
    if (count > 0) {
      return;
    }
    final raw = await rootBundle.loadString(kSeedDbAssetPath);
    final data = jsonDecode(raw) as Map<String, dynamic>;

    // Ключи источников -> человекочитаемые ссылки.
    final meta = (data['meta'] as Map<String, dynamic>?);
    final sources = (meta?['sources'] as Map<String, dynamic>?);

    for (final e in (data['engines'] as List)) {
      final map = e as Map<String, dynamic>;
      final engineId = await db.insert('engines', {
        'brand': map['brand'] ?? '',
        'model': map['model'] ?? '',
        'class_ref': map['class_ref'] ?? '',
        'displacement_cc': map['displacement_cc'],
        'bore_stroke': map['bore_stroke_mm'] ?? '',
        'power': map['power'] ?? '',
        'search_key':
            '${map['brand'] ?? ''} ${map['model'] ?? ''}'.toLowerCase(),
      });
      for (final s in (map['specs'] as List? ?? const [])) {
        final sm = s as Map<String, dynamic>;
        final srcKey = (sm['source'] as String?) ?? '';
        await db.insert('engine_specs', {
          'engine_id': engineId,
          'category': sm['category'] ?? kCatMisc,
          'parameter': sm['parameter'] ?? '',
          'value': sm['value'] ?? '',
          'unit': sm['unit'] ?? '',
          // Подставляем человекочитаемый источник по ключу из meta.sources.
          'source': (sources != null && sources[srcKey] is String)
              ? sources[srcKey] as String
              : srcKey,
          'verified': (sm['verified'] == false) ? 0 : 1,
          'note': sm['note'] ?? '',
        });
      }
    }

    for (final c in (data['checklists'] as List? ?? const [])) {
      final cm = c as Map<String, dynamic>;
      await db.insert('checklist_nodes', {
        'id': cm['id'],
        'parent_id': cm['parent_id'],
        'order_index': cm['order'] ?? 0,
        'title': cm['title'] ?? '',
        'detail': cm['detail'] ?? '',
      });
    }
  }

  // ------------------------------------------------------------------
  // Двигатели и характеристики
  // ------------------------------------------------------------------

  /// Все двигатели справочника.
  Future<List<Engine>> getEngines() async {
    if (!_ready) {
      return const [];
    }
    final rows = await _db!.query('engines', orderBy: 'brand, model');
    return [for (final r in rows) Engine.fromRow(r)];
  }

  /// Двигатель по id.
  Future<Engine?> getEngine(int id) async {
    if (!_ready) {
      return null;
    }
    final rows =
        await _db!.query('engines', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Engine.fromRow(rows.first);
  }

  /// Все характеристики двигателя, сгруппированные по категориям в порядке
  /// [kCategoryOrder].
  Future<Map<String, List<EngineSpec>>> getSpecsGrouped(int engineId) async {
    if (!_ready) {
      return {};
    }
    final rows = await _db!.query(
      'engine_specs',
      where: 'engine_id = ?',
      whereArgs: [engineId],
      orderBy: 'category, id',
    );
    final specs = [for (final r in rows) EngineSpec.fromRow(r)];
    final grouped = <String, List<EngineSpec>>{};
    for (final cat in kCategoryOrder) {
      final list = specs.where((s) => s.category == cat).toList();
      if (list.isNotEmpty) {
        grouped[cat] = list;
      }
    }
    // Неизвестные категории — в конец.
    for (final s in specs) {
      if (!kCategoryOrder.contains(s.category)) {
        grouped.putIfAbsent(s.category, () => []).add(s);
      }
    }
    return grouped;
  }

  /// Найти двигатель по тексту вопроса («какие зазоры у gx200»).
  /// Ищет вхождение модели и бренда в текст вопроса.
  Future<Engine?> findEngine(String query) async {
    if (!_ready) {
      return null;
    }
    final q = query.toLowerCase();
    if (q.isEmpty) {
      return null;
    }
    final rows = await _db!.query('engines');
    Engine? best;
    var bestScore = 0;
    for (final r in rows) {
      final e = Engine.fromRow(r);
      var score = 0;
      final modelLc = e.model.toLowerCase();
      // Ядро модели без разделителей: '168f-1' -> '168f1', 'gx200' -> 'gx200'.
      final modelCore = modelLc.replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (q.contains(modelLc)) {
        score += 5;
      } else if (modelCore.length >= 3 && q.contains(modelCore)) {
        score += 4;
      }
      if (q.contains(e.brand.toLowerCase())) {
        score += 2;
      }
      if (score > bestScore) {
        bestScore = score;
        best = e;
      }
    }
    // Порог: модель должна быть упомянута (5/4) или бренд+класс.
    return bestScore >= 4 ? best : null;
  }

  /// Категории характеристик, о которых спрашивают в тексте вопроса.
  Set<String> categoriesFromQuery(String query) {
    final q = query.toLowerCase();
    final cats = <String>{};
    if (q.contains('клапан') || q.contains('зазор')) {
      cats.add(kCatValve);
    }
    if (q.contains('свеч')) {
      cats.add(kCatPlug);
    }
    if (q.contains('масл') || q.contains('залива')) {
      cats.add(kCatOil);
    }
    if (q.contains('момент') || q.contains('затяж') || q.contains('крутить')) {
      cats.add(kCatTorque);
    }
    return cats;
  }

  /// Характеристики двигателя по списку категорий (пусто — все).
  Future<List<EngineSpec>> getSpecs(
      int engineId, {Set<String> categories = const {}}) async {
    if (!_ready) {
      return const [];
    }
    // Плейсхолдеры для IN (...) собираем отдельно — строка чище.
    final placeholders = categories.map((_) => '?').join(',');
    final rows = await _db!.query(
      'engine_specs',
      where: categories.isEmpty
          ? 'engine_id = ?'
          : 'engine_id = ? AND category IN ($placeholders)',
      whereArgs: categories.isEmpty
          ? [engineId]
          : [engineId, ...categories],
      orderBy: 'category, id',
    );
    return [for (final r in rows) EngineSpec.fromRow(r)];
  }

  /// Компактный текст спецификаций (для контекста LLM).
  String specsToContext(List<EngineSpec> specs, String engineName) {
    final buf = StringBuffer('Двигатель: $engineName.\n');
    for (final s in specs) {
      buf.write('- ${s.parameter}: ${s.valueWithUnit}');
      if (!s.verified) {
        buf.write(' (аналог по классу, сверьте с паспортом)');
      }
      buf.writeln('.');
    }
    return buf.toString();
  }

  // ------------------------------------------------------------------
  // Заметки (CRUD)
  // ------------------------------------------------------------------

  /// Заметки (все или по двигателю), свежие сверху.
  Future<List<Note>> getNotes({int? engineId}) async {
    if (!_ready) {
      return const [];
    }
    final rows = await _db!.query(
      'notes',
      where: engineId == null ? null : 'engine_id = ?',
      whereArgs: engineId == null ? null : [engineId],
      orderBy: 'created_at DESC, id DESC',
    );
    return [for (final r in rows) Note.fromRow(r)];
  }

  /// Добавить заметку, вернуть её id.
  Future<int> addNote(int engineId, String text, {String tag = ''}) async {
    final note = Note(
      id: 0,
      engineId: engineId,
      text: text,
      createdAt: DateTime.now(),
      tag: tag,
    );
    return _db!.insert('notes', note.toRow());
  }

  /// Обновить текст/метку заметки.
  Future<void> updateNote(int id, String text, {String? tag}) async {
    await _db!.update(
      'notes',
      {
        'text': text,
        if (tag != null) 'tag': tag.isEmpty ? null : tag,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Удалить заметку.
  Future<void> deleteNote(int id) async {
    await _db!.delete('notes', where: 'id = ?', whereArgs: [id]);
  }

  // ------------------------------------------------------------------
  // Диагностика (дерево чек-листов)
  // ------------------------------------------------------------------

  /// Все узлы дерева (для построения UI).
  Future<List<ChecklistNode>> getChecklistNodes() async {
    if (!_ready) {
      return const [];
    }
    final rows = await _db!.query(
      'checklist_nodes',
      orderBy: 'order_index, id',
    );
    return [
      for (final r in rows)
        ChecklistNode(
          id: r['id'] as int,
          parentId: r['parent_id'] as int?,
          orderIndex: (r['order_index'] as int?) ?? 0,
          title: (r['title'] as String?) ?? '',
          detail: (r['detail'] as String?) ?? '',
        ),
    ];
  }
}
