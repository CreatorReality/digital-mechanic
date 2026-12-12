/// Главный экран: живой статус всех офлайн-модулей и подсказки,
/// куда класть модели (.gguf) и базу знаний (PDF).
library;

import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../llm/llm_service.dart';
import '../../rag/rag_service.dart';
import '../../services/database_service.dart';
import '../../services/voice_service.dart';

/// Статус-карточка модуля.
class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.ready,
    this.detail,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool ready;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, size: 34,
            color: Theme.of(context).colorScheme.primary),
        title: Text(title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(subtitle),
            if (detail != null && detail!.isNotEmpty)
              Text(detail!,
                  style: const TextStyle(
                      fontSize: 12, color: Colors.white54)),
          ],
        ),
        trailing: ready
            ? const Icon(Icons.check_circle, color: Colors.green)
            : const Icon(Icons.hourglass_top, color: Colors.amber),
      ),
    );
  }
}

/// Главная: сводка состояния офлайн-модулей.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<int>? _engineCountFuture;

  @override
  void initState() {
    super.initState();
    _engineCountFuture = _engineCount();
  }

  Future<int> _engineCount() async {
    final engines = await DatabaseService.instance.getEngines();
    return engines.length;
  }

  void _refresh() {
    setState(() {
      _engineCountFuture = _engineCount();
    });
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;
    final llm = LlmService.instance;
    final rag = RagService.instance;
    final voice = VoiceService.instance;

    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(kAppName,
                    style: Theme.of(context).textTheme.headlineSmall),
              ),
              IconButton(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                tooltip: 'Обновить статус',
              ),
            ],
          ),
          const Text(
            'Полностью офлайн: без интернета и облачных API.',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 12),

          // --- База данных ---
          FutureBuilder<int>(
            future: _engineCountFuture,
            builder: (context, snap) => _ModuleCard(
              icon: Icons.settings_suggest_outlined,
              title: 'Справочник и база знаний (SQLite)',
              subtitle: db.isReady
                  ? 'Готова: ${snap.data ?? 0} двигателей, характеристики, '
                      'диагностика, заметки'
                  : 'База не инициализирована',
              ready: db.isReady,
            ),
          ),

          // --- LLM ---
          _ModuleCard(
            icon: Icons.psychology_alt,
            title: 'Локальная LLM (GGUF, llama.cpp)',
            subtitle: switch (llm.status) {
              LlmStatus.ready => 'Модель загружена — ассистент отвечает',
              LlmStatus.loading => 'Загрузка модели…',
              LlmStatus.modelMissing =>
                'Файл .gguf не найден — точные цифры работают и без модели',
              LlmStatus.error => 'Ошибка загрузки модели',
              _ => 'Модель ещё не загружена (кнопка на вкладке «Ассистент»)',
            },
            detail: llm.errorDetail,
            ready: llm.isReady,
          ),

          // --- RAG ---
          _ModuleCard(
            icon: Icons.manage_search,
            title: 'RAG по мануалам (PDF/DOCX)',
            subtitle: rag.isReady
                ? 'Индекс готов — документация учитывается в ответах'
                : 'RAG-слой отключён',
            detail: rag.isReady ? null : rag.unavailableReason,
            ready: rag.isReady,
          ),

          // --- Голос ---
          _ModuleCard(
            icon: Icons.mic_none,
            title: 'Голос: распознавание и озвучивание',
            subtitle: [
              voice.isSttReady
                  ? 'STT (whisper, офлайн): готов'
                  : voice.hasWhisperModel
                      ? 'STT: загрузится при нажатии на микрофон'
                      : 'STT: недоступен',
              voice.isTtsReady
                  ? 'TTS (синтез речи): готов'
                  : 'TTS: недоступен',
            ].join(' · '),
            detail: voice.isSttReady || voice.hasWhisperModel
                ? null
                : voice.sttReason,
            ready: voice.isSttReady ||
                voice.hasWhisperModel ||
                voice.isTtsReady,
          ),

          // --- Как добавить модели ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Как включить полный ассистент',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text(
                    '1. Заранее (при интернете) скачайте GGUF-модель '
                    'Qwen2.5-1.5B-Instruct Q4_K_M с Hugging Face.\n'
                    '2. Положите файл в каталог моделей:\n'
                    '    • Windows — рядом с .exe, папка models\\;\n'
                    '    • Android — Android/data/<пакет>/files/models/.\n'
                    '3. Для голосового ввода добавьте туда же папку '
                    'whisper-base-onnx (ONNX whisper).\n'
                    '4. Вкладка «Ассистент» → «Загрузить модель».\n\n'
                    'Подробности — в файле assets/models/README.md проекта.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
