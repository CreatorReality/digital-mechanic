# Локальные модели (assets/models/)

Здесь лежат GGUF-модели для llama.cpp. **В git и в APK они НЕ бандлятся**
(модель ~1 ГБ раздувает пакет) — приложение загружает их с файловой системы.

## Какие модели нужны

| Назначение | Модель | Файл (рекомендуемое имя) | Размер |
|---|---|---|---|
| Чат-модель (основная) | Qwen2.5 1.5B Instruct, квант Q4_K_M | `qwen2.5-1.5b-instruct-q4_k_m.gguf` | ~1.0–1.1 ГБ |
| Чат-модель (резерв) | TinyLlama 1.1B Chat, Q4_K_M | `tinyllama-1.1b-chat-q4_k_m.gguf` | ~0.7 ГБ |
| Эмбеддинги для RAG | фиксируем в шаге 4 вместе с mobile_rag_engine | `embedding-model.gguf` | ~0.1 ГБ |

Имена файлов должны совпадать с константами в `lib/core/constants.dart`
(`kChatModelFileName`, `kChatModelFallbackFileName`) — либо путь к модели
можно будет переопределить в настройках приложения (шаг 3).

## Куда класть файлы

### Windows
Положите `.gguf` рядом с собранным `.exe`:

```
<папка_с_exe>\
├── digital_mechanic.exe
└── models\
    ├── qwen2.5-1.5b-instruct-q4_k_m.gguf
    └── embedding-model.gguf
```

### Android
Скопируйте файлы на устройство в каталог приложения:

```
/Android/data/<package>/files/models/*.gguf
```

* через USB / `adb push qwen2.5-1.5b-instruct-q4_k_m.gguf /sdcard/Download/`
  и далее из настроек приложения выбрать файл (реализуем в шаге 3);
* точный путь подскажет экран ассистента после шага 3.

## Где скачать

GGUF-версии моделей лежат на Hugging Face (например, bartowski/Qwen2.5-1.5B-Instruct-GGUF,
TheBloke/TinyLlama-1.1B-Chat-v1.0-GGUF). Скачивание делается ЗАРАНЕЕ,
при наличии интернета — само приложение никуда не ходит.

## Требования к железу

* Qwen2.5-1.5B Q4_K_M: ~1.2 ГБ ОЗУ в процессе; на Android — любой телефон
  с 4+ ГБ ОЗУ; GPU (Vulkan) ускоряет, но CPU тоже потянет.
* Windows: достаточно встроенной графики/любого ПК 2018+.
