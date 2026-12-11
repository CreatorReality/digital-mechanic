/// Глобальные константы приложения «Цифровой Механик».
///
/// Здесь собраны:
///  * имена файлов моделей (.gguf / ONNX whisper) — куда класть, см.
///    assets/models/README.md;
///  * пути к базе знаний и сиду БД;
///  * системный промпт ассистента.
library;

// ---------------------------------------------------------------------------
// ФАЙЛЫ МОДЕЛЕЙ
//
// На Windows:  <папка_с_exe>\models\qwen2.5-1.5b-instruct-q4_k_m.gguf
//              <папка_с_exe>\models\whisper-base-onnx\   (папка с ONNX)
// На Android:  <внешний каталог приложения>/files/models/...
//              (например /storage/emulated/0/Android/data/<pkg>/files/models)
// Имена файлов должны совпадать с константами ниже. Приложение ищет модели
// в нескольких каталогах (см. lib/core/app_env.dart) и подсказывает путь
// на экране ассистента, если модель не найдена.
// ---------------------------------------------------------------------------

/// Основная чат-модель (Qwen2.5 1.5B Instruct, квант Q4_K_M, ~1.1 ГБ).
const String kChatModelFileName = 'qwen2.5-1.5b-instruct-q4_k_m.gguf';

/// Запасная чат-модель (TinyLlama 1.1B Chat Q4_K_M, ~0.7 ГБ).
const String kChatModelFallbackFileName = 'tinyllama-1.1b-chat-q4_k_m.gguf';

/// Имя каталога с Whisper-моделью в формате ONNX (для офлайн-STT).
/// Скачивается с Hugging Face: onnx-community/whisper-base (или whisper-small
/// для лучшего русского). Содержимое папки: config.json, tokenizer.json и
/// *.onnx — кладём папку целиком в models/.
const String kWhisperModelDirName = 'whisper-base-onnx';

/// Квант ONNX-варианта whisper (меньше вес — быстрее на телефоне).
const String kWhisperQuantization = 'q4';

/// Язык распознавания/синтеза речи.
const String kVoiceLocaleRu = 'ru';
const String kTtsLocaleRu = 'ru-RU';

// ---------------------------------------------------------------------------
// ПУТИ К ДАННЫМ
// ---------------------------------------------------------------------------

/// Встроенный текстовый справочник (база знаний для RAG из коробки).
const String kBundledKnowledgeAsset = 'assets/knowledge/kb_engines.txt';

/// Каталог assets с мануалами PDF/DOCX (добавляйте свои файлы — они попадут
/// в RAG-индекс при первой инициализации).
const String kKnowledgeAssetDir = 'assets/knowledge';

/// Сид-файл сервисных таблиц для SQLite.
const String kSeedDbAssetPath = 'assets/db/engines_seed.json';

/// Model-pack эмбеддера для RAG (создаётся командой
/// `dart run mobile_rag_engine:setup --preset <имя>` — см. README).
const String kRagModelPackAsset = 'assets/mobile_rag/model-pack.json';

/// Имя файла базы SQLite.
const String kDbFileName = 'digital_mechanic.db';

// ---------------------------------------------------------------------------
// АССИСТЕНТ
// ---------------------------------------------------------------------------

/// Системный промпт ассистента: механик по малым 4-тактным двигателям.
const String kSystemPrompt = 'Ты — опытный механик по малым 4-тактным '
    'бензиновым двигателям (Honda GX160, GX200, GX390 и их китайские клоны '
    'Lifan 168F/170F/190F, Loncin G200/G390, Zongshen). '
    'Отвечай кратко, по-русски, конкретными цифрами: зазоры клапанов, '
    'моменты затяжки, свечи, объём масла. Используй приведённый контекст из '
    'сервисной документации и таблиц характеристик. Если данных нет — прямо '
    'скажи об этом и посоветуй проверить мануал. Не выдумывай цифры.';

/// Максимальный размер контекста, передаваемого в LLM (символы).
const int kMaxRagContextChars = 3500;

/// Категории характеристик (для экрана таблиц и парсера сида).
const String kCatValve = 'valve';
const String kCatPlug = 'plug';
const String kCatOil = 'oil';
const String kCatTorque = 'torque';
const String kCatMisc = 'misc';

/// Названия категорий в UI.
const Map<String, String> kCategoryTitles = {
  kCatValve: 'Зазоры клапанов',
  kCatPlug: 'Свеча зажигания',
  kCatOil: 'Масло и топливо',
  kCatTorque: 'Моменты затяжки',
  kCatMisc: 'Прочее',
};

/// Порядок категорий на экране характеристик.
const List<String> kCategoryOrder = [
  kCatValve, kCatPlug, kCatOil, kCatTorque, kCatMisc,
];

/// Название приложения.
const String kAppName = 'Цифровой Механик';
