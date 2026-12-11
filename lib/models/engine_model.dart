/// Модели данных: двигатель и строка сервисной таблицы.
/// Данные приходят из SQLite (см. services/database_service.dart).
library;

// ИСПРАВЛЕНИЕ: Объявляем константы категорий, которых не хватало
const String kCatValve = 'Клапаны';
const String kCatPlug = 'Свечи зажигания';
const String kCatOil = 'Масло и жидкости';
const String kCatTorque = 'Моменты затяжки';
const String kCatMisc = 'Прочее';

/// Двигатель (Honda GX200, Lifan 168F-1 и т.п.).
class Engine {
  const Engine({
    required this.id,
    required this.brand,
    required this.model,
    this.classRef = '',
    this.displacementCc,
    this.boreStroke = '',
    this.power = '',
  });

  /// Идентификатор в БД (суррогатный ключ SQLite).
  final int id;

  /// Бренд: Honda, Lifan, Loncin, Zongshen.
  final String brand;

  /// Модель: GX200, 168F-1, G390F…
  final String model;

  /// Класс-прототип: «клон Honda GX200».
  final String classRef;

  /// Рабочий объём, см³ (163 / 196 / 389 …).
  final int? displacementCc;

  /// Диаметр x ход поршня, мм.
  final String boreStroke;

  /// Мощность (строкой — вместе с оборотами).
  final String power;

  /// Полное имя для UI: «Lifan 168F-1».
  String get displayName => '$brand $model';

  /// Строка для поиска.
  String get searchKey => displayName.toLowerCase();

  /// Сборка из строки SQLite.
  factory Engine.fromRow(Map<String, Object?> row) => Engine(
        id: row['id'] as int,
        brand: (row['brand'] as String?) ?? '',
        model: (row['model'] as String?) ?? '',
        classRef: (row['class_ref'] as String?) ?? '',
        displacementCc: row['displacement_cc'] as int?,
        boreStroke: (row['bore_stroke'] as String?) ?? '',
        power: (row['power'] as String?) ?? '',
      );

  @override
  String toString() => displayName;
}

/// Одна строка сервисной таблицы для конкретного двигателя.
class EngineSpec {
  const EngineSpec({
    required this.id,
    required this.engineId,
    required this.category,
    required this.parameter,
    required this.value,
    this.unit = '',
    this.source = '',
    this.verified = true,
    this.note = '',
  });

  /// PK в SQLite.
  final int id;

  /// FK на Engine.id.
  final int engineId;

  /// Категория (константы kCatValve/kCatPlug/kCatOil/kCatTorque/kCatMisc).
  final String category;

  /// Параметр: «Зазор впускного клапана (холодный двигатель)».
  final String parameter;

  /// Значение: «0.15 ± 0.02» / «18» / «BP6ES / BPR6ES».
  final String value;

  /// Единица измерения: мм, Н·м, л, об/мин…
  final String unit;

  /// Источник цифры (какой мануал) — важно для доверия.
  final String source;

  /// true — подтверждено официальным мануалом; false — аналог по классу.
  final bool verified;

  /// Уточнение/предупреждение к строке.
  final String note;

  /// Значение с единицей: «0.15 ± 0.02 мм».
  String get valueWithUnit => unit.isEmpty ? value : '$value $unit';

  /// Сборка из строки SQLite.
  factory EngineSpec.fromRow(Map<String, Object?> row) => EngineSpec(
        id: row['id'] as int,
        engineId: row['engine_id'] as int,
        category: (row['category'] as String?) ?? kCatMisc,
        parameter: (row['parameter'] as String?) ?? '',
        value: (row['value'] as String?) ?? '',
        unit: (row['unit'] as String?) ?? '',
        source: (row['source'] as String?) ?? '',
        verified: ((row['verified'] as int?) ?? 1) == 1,
        note: (row['note'] as String?) ?? '',
      );
}
