# Цифровой Механик — офлайн-справочник с локальной LLM

Полностью автономное приложение (без интернета и облачных API) по двигателям
**Honda GX160/GX200/GX390** и их китайским клонам **Lifan 168F/170F/190F,
Loncin G200F/G390F, Zongshen XP168F/ZS177F** для **Windows** и **Android**.

Локальная LLM (GGUF) + локальный RAG по PDF/DOCX + голосовое управление
(офлайн-STT и TTS) + SQLite-справочник + заметки + древовидная диагностика.

> Не программист? Откройте **[СБОРКА.md](СБОРКА.md)** — там пошаговая
> инструкция «получить готовые .exe и .apk, не устанавливая ничего»
> (через GitHub Actions в браузере).

## Технологический стек (версии сверены с pub.dev)

| Слой | Пакет | Версия | Примечание |
|---|---|---|---|
| LLM + STT | `nobodywho` | ^6.0.0 | GGUF через llama.cpp (Vulkan); Whisper-ONNX для распознавания; нативные библиотеки arm64-v8a/x86_64 |
| RAG | `mobile_rag_engine` | ^0.24.0 | chunking + HNSW+BM25 гибрид; сам парсит PDF (текстовый слой), DOCX, MD, TXT; требует ONNX model-pack |
| TTS | `flutter_tts` | ^4.2.5 | офлайн-синтез речи, Android/Windows |
| Микрофон | `record` | ^7.2.0 | запись WAV 16 кГц для подачи в Whisper |
| SQLite | `sqflite` + `sqflite_common_ffi` | ^2.4.6 / ^2.4.7 | Android + Windows; SQLite бандлится build hooks |
| Состояние | `flutter_riverpod` | ^2.6.1 | стабильная ветка API (StateProvider/StateNotifierProvider гарантированы) |
| Файлы/настройки | `path_provider`, `shared_preferences` | ^2.1.6 / ^2.5.6 | |
| Markdown | `flutter_markdown_plus` | ^1.0.12 | замена discontinued flutter_markdown |

**Не используется:** `syncfusion_flutter_pdf` (коммерческая лицензия),
облачные API, сетевые вызовы в рантайме.

## Архитектура и деградация

Приложение построено по принципу «мягкой деградации»: каждый слой опционален.

```
Вопрос пользователя (голос -> STT, либо текст)
        |
        v
[1] SQLite: точные цифры из сервисных таблиц  <- работает ВСЕГДА
        |
        v
[2] RAG (mobile_rag_engine): фрагменты PDF/DOCX мануалов  <- если есть model-pack
        |
        v
[3] LLM (NobodyWho + GGUF): связный ответ на русском  <- если пользователь загрузил модель
        |
        v
TTS озвучивает ответ  <- если системный синтезатор есть
```

* Нет модели LLM — ассистент отвечает точными цифрами из встроенной базы
  и показывает, куда положить `.gguf`.
* Нет model-pack RAG — поиск идёт только по встроенному справочнику.
* Нет Whisper-ONNX — ввод текстом с клавиатуры.
* Нет системного TTS — только текст на экране.

## Структура проекта

```
digital_mechanic/
├── pubspec.yaml                 # зависимости (актуальные версии)
├── analysis_options.yaml        # линтер
├── СБОРКА.md                    # пошаговая сборка без установки SDK
├── .github/workflows/build.yml  # автосборка .exe и .apk в GitHub Actions
├── scripts/
│   └── ci_prepare_android.py    # CI: minSdk 24 + разрешение микрофона
├── assets/
│   ├── knowledge/               # ← PDF/DOCX-мануалы (база знаний RAG) + kb_engines.txt
│   ├── models/README.md         # ← куда класть .gguf и ONNX whisper (инструкция)
│   ├── db/engines_seed.json     # сид сервисных таблиц (зазоры, моменты, чек-листы)
│   └── mobile_rag/              # model-pack эмбеддера (ставится через CLI)
├── lib/
│   ├── main.dart                # init: SQLite-фабрика, настройки, сервисы
│   ├── core/
│   │   ├── constants.dart       # имена моделей, пути, категории, промпт
│   │   ├── app_env.dart         # платформенные каталоги, поиск моделей
│   │   └── theme.dart           # тёмная «гаражная» тема
│   ├── models/                  # Engine, EngineSpec, Note, ChecklistNode, ChatMessage
│   ├── services/
│   │   ├── database_service.dart   # SQLite: схема, сид, запросы, CRUD заметок
│   │   ├── settings_service.dart   # настройки (shared_preferences)
│   │   ├── voice_service.dart      # STT (whisper) + TTS (flutter_tts) + запись (record)
│   │   └── assistant_service.dart  # оркестратор: БД -> RAG -> LLM -> ответ
│   ├── llm/llm_service.dart     # NobodyWho: Chat.fromPath, поток токенов
│   ├── rag/rag_service.dart     # mobile_rag_engine: индексация, гибридный поиск
│   └── ui/
│       ├── app.dart             # оболочка с нижней навигацией
│       ├── screens/             # главная, двигатели, характеристики, ассистент,
│       │                        #   заметки, диагностика
│       └── widgets/             # переиспользуемые виджеты
└── test/widget_test.dart        # smoke-тест запуска
```

## Данные двигателей (проверенные)

Все цифры в `assets/db/engines_seed.json` и в встроенном справочнике
`assets/knowledge/kb_engines.txt` сверены с источниками:

* **Honda GX120/160/200** — официальная «Engine Adjustment Information» Honda
  и Owner's Manual: зазоры клапанов (холодный) **IN 0.15±0.02 мм,
  EX 0.20±0.02 мм**; свеча NGK BPR6ES / DENSO W20EPR-U, зазор 0.7–0.8 мм;
  масло SAE 10W-30, 0.6 л; моменты: головка 24 Н·м, шатун 12 Н·м,
  маховик 75 Н·м.
* **Honda GX390** — Owner's Manual GX240–390: те же зазоры; масло 1.1 л,
  бак 6.1 л; головка M10 — 35 Н·м, шатун 14 Н·м, маховик 115 Н·м.
* **Клоны (Lifan/Loncin/Zongshen)** — паспорт Lifan 168F-2 подтверждает
  те же зазоры 0.15/0.20; часть старых мануалов клонов даёт 0.10–0.15/0.15–0.20.
  Значения без официального источника помечены `verified: false`
  (в UI — янтарный «~» и подпись «аналог по классу»).

## Как собрать локально (если установлен Flutter SDK 3.35+)

```bash
cd digital_mechanic
flutter create . --platforms=windows,android --project-name digital_mechanic
python scripts/ci_prepare_android.py     # minSdk 24 + RECORD_AUDIO (или вручную)
flutter pub get
flutter run -d windows
flutter build windows --release
flutter build apk --release --target-platform android-arm64
```

Android: minSdk 24 (реальные устройства arm64 работают с 24; для x86_64
эмулятора nobodywho требует minSdk 31).

## Модели и база знаний

* **Модели `.gguf` и Whisper-ONNX — в git НЕ входят** (размер).
  Windows: `<папка_с_exe>\models\`; Android: `Android/data/<пакет>/files/models/`.
  Инструкция: [assets/models/README.md](assets/models/README.md).
* **База знаний**: встроенный справочник `kb_engines.txt` индексируется
  автоматически; свои PDF/DOCX кладите в каталог приложения `knowledge/`
  (без пересборки) или в `assets/knowledge/` (при пересборке).
  RAG требует model-pack: [assets/mobile_rag/README.md](assets/mobile_rag/README.md).

## Офлайн-гарантии

В рантайме приложение не делает сетевых вызовов: чат-модель, Whisper,
эмбеддер RAG, TTS, SQLite — всё локально. Скачивание моделей и мануалов
выполняется заранее, при наличии интернета.

## Что вошло в текущую версию (v0.2.0)

1. ✅ Каркас, pubspec, структура.
2. ✅ SQLite (4 таблицы) + парсер сида + 10 двигателей с проверенными цифрами
   и деревом диагностики из 22 узлов.
3. ✅ LLM-сервис на NobodyWho (верифицированный API: ленивая
   `NobodyWho.init()`, `Chat.fromPath(modelPath:, systemPrompt:)`,
   `ask()` → поток токенов).
4. ✅ RAG-сервис на mobile_rag_engine (верифицированный API: `initialize`,
   `addDocumentFromFile`, `searchHybridWithContext`) + встроенный справочник.
5. ✅ UI: выбор двигателя (10 моделей из БД), таблицы характеристик
   с источниками, чат-ассистент с голосом, заметки CRUD, дерево диагностики.
6. ✅ Голос: STT (`SpeechToText.load(source:, language: 'ru', quantization:)`
   + `transcribeFile().completed()`, запись через `record`) и TTS (`flutter_tts`).
7. ✅ Автосборка в GitHub Actions: .exe (zip) и .apk (arm64) артефактами.
