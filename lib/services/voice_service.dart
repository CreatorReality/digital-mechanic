/// Голосовой сервис: офлайн-STT (whisper из nobodywho) и офлайн-TTS
/// (системный движок через flutter_tts).
///
/// Поток голосового вопроса:
///   1. startListening()  — record пишет WAV (16 кГц, mono) с микрофона;
///   2. stopAndTranscribe() — whisper ONNX распознаёт текст локально
///      (SpeechToText.transcribeFile(...).completed());
///   3. текст идёт в ассистента, ответ озвучивается speak().
///
/// Модель Whisper: каталог models/whisper-base-onnx/ (см. constants.dart),
/// скачивается заранее с Hugging Face (onnx-community/whisper-base).
library;

import 'dart:io';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:nobodywho/nobodywho.dart' as nobodywho;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../core/app_env.dart';
import '../core/constants.dart';
import '../core/nobodywho_runtime.dart';

/// Состояние голосовой сессии (для индикатора «Нажми и говори»).
enum VoiceState { idle, listening, recognizing, speaking, error }

/// Синглтон-сервис голоса.
class VoiceService {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  final FlutterTts _tts = FlutterTts();
  bool _ttsReady = false;
  nobodywho.SpeechToText? _stt;
  String? _sttReason;
  String? _whisperDir;
  AudioRecorder? _recorder;

  /// Текущее состояние.
  VoiceState state = VoiceState.idle;

  /// TTS готов к работе.
  bool get isTtsReady => _ttsReady;

  /// STT готов (модель загружена).
  bool get isSttReady => _stt != null;

  /// Модель Whisper найдена и будет загружена при первом нажатии на микрофон.
  bool get hasWhisperModel => _whisperDir != null || _stt != null;

  /// Почему STT недоступен (null — доступен).
  String? get sttReason => _sttReason;

  /// Инициализация TTS и поиск Whisper-модели. Сам STT загружается при
  /// первом нажатии на микрофон, чтобы нативная библиотека не мешала запуску.
  Future<void> init() async {
    // --- TTS: системный синтезатор, русский ---
    try {
      await _tts.setLanguage(kTtsLocaleRu);
      await _tts.setSpeechRate(0.5); // средняя скорость речи
      await _tts.awaitSpeakCompletion(true);
      _ttsReady = true;
    } catch (_) {
      _ttsReady = false;
    }

    // --- STT: whisper ONNX из каталога моделей ---
    try {
      final whisperDir = await AppEnv.findWhisperModel();
      if (whisperDir == null) {
        _sttReason = 'Модель распознавания не найдена: положите папку '
            '"$kWhisperModelDirName" (ONNX whisper) в каталог models. '
            'Инструкция — в assets/models/README.md.';
        return;
      }
      _whisperDir = whisperDir;
    } catch (e) {
      _sttReason = 'Ошибка поиска модели Whisper: $e';
    }
  }

  // ------------------------------------------------------------------
  // Голосовой ввод
  // ------------------------------------------------------------------

  /// Начать запись с микрофона (WAV 16 кГц, mono).
  Future<void> startListening() async {
    if (_stt == null) {
      final whisperDir = _whisperDir;
      if (whisperDir == null) {
        throw StateError(_sttReason ?? 'Модель распознавания не найдена');
      }
      state = VoiceState.recognizing;
      try {
        await NobodyWhoRuntime.ensureInitialized();
        _stt = await nobodywho.SpeechToText.load(
          source: whisperDir,
          language: kVoiceLocaleRu,
          quantization: kWhisperQuantization,
        );
        _sttReason = null;
      } catch (e) {
        state = VoiceState.error;
        _sttReason = 'Ошибка загрузки Whisper: $e';
        rethrow;
      }
      state = VoiceState.idle;
    }
    final recorder = AudioRecorder();
    final ok = await recorder.hasPermission();
    if (!ok) {
      throw StateError('Нет разрешения на микрофон');
    }
    final tmp = await getTemporaryDirectory();
    final path = '${tmp.path}${Platform.pathSeparator}voice_query.wav';
    await recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: path,
    );
    _recorder = recorder;
    state = VoiceState.listening;
  }

  /// Остановить запись и распознать текст офлайн-whisper'ом.
  Future<String> stopAndTranscribe() async {
    final recorder = _recorder;
    if (recorder == null) {
      state = VoiceState.idle;
      return '';
    }
    state = VoiceState.recognizing;
    final path = await recorder.stop();
    _recorder = null;
    if (path == null || path.isEmpty) {
      state = VoiceState.idle;
      return '';
    }
    try {
      final text = await _stt!.transcribeFile(path).completed();
      state = VoiceState.idle;
      return text.trim();
    } catch (e) {
      state = VoiceState.error;
      throw StateError('Ошибка распознавания: $e');
    }
  }

  /// Отменить запись (без распознавания).
  Future<void> cancelListening() async {
    final recorder = _recorder;
    _recorder = null;
    try {
      await recorder?.stop();
    } catch (_) {
      // Кнопка записи отпущена рано — просто тихо завершаем.
    }
    state = VoiceState.idle;
  }

  // ------------------------------------------------------------------
  // Озвучивание ответов
  // ------------------------------------------------------------------

  /// Озвучить текст (офлайн-синтезатор системы).
  Future<void> speak(String text) async {
    if (!_ttsReady) {
      return;
    }
    state = VoiceState.speaking;
    try {
      // Убираем markdown-разметку, чтобы синтезатор не читал символы.
      final clean =
          text.replaceAll(RegExp(r'[*_#`]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (clean.isNotEmpty) {
        await _tts.speak(clean);
      }
    } finally {
      state = VoiceState.idle;
    }
  }

  /// Прервать озвучивание.
  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {
      // Некоторые платформы кидают ошибку, если нечего останавливать.
    }
    state = VoiceState.idle;
  }
}
