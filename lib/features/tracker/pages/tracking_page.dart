import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../app/shell_page.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../assistant/cubit/assistant_cubit.dart';
import '../../assistant/data/ai_assistant.dart';
import '../cubit/tracker_cubit.dart';
import '../data/api_tracker_repository.dart';
import '../data/mock_tracker_repository.dart';
import '../data/tracker_repository.dart';

/// Вкладки трекинга поверх конкретного репозитория (демо или API).
class TrackingScope extends StatefulWidget {
  const TrackingScope({
    super.key,
    required this.repository,
    this.leading,
    this.assistant,
  });

  final TrackerRepository repository;

  /// По умолчанию — локальный мок (демо).
  final AiAssistant? assistant;

  /// Кнопка в шапке главной: «назад» к списку детей или «выйти из демо».
  final Widget? leading;

  @override
  State<TrackingScope> createState() => _TrackingScopeState();
}

class _TrackingScopeState extends State<TrackingScope> {
  @override
  void dispose() {
    widget.repository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => TrackerCubit(widget.repository)),
        BlocProvider(
          create: (_) => AssistantCubit(
            widget.assistant ?? sl<AiAssistant>(),
            widget.repository,
          ),
        ),
      ],
      child: ShellPage(leading: widget.leading),
    );
  }
}

/// Демо на симуляторе кулона.
class DemoTrackingPage extends StatefulWidget {
  const DemoTrackingPage({super.key, required this.onExit});

  final VoidCallback onExit;

  @override
  State<DemoTrackingPage> createState() => _DemoTrackingPageState();
}

class _DemoTrackingPageState extends State<DemoTrackingPage> {
  final _repo = MockTrackerRepository();

  @override
  Widget build(BuildContext context) {
    return TrackingScope(
      repository: _repo,
      leading: IconButton(
        tooltip: 'Выйти из демо',
        onPressed: widget.onExit,
        icon: const Icon(Icons.logout_rounded),
        style: IconButton.styleFrom(
          backgroundColor: AppColors.surface,
          minimumSize: const Size(44, 44),
        ),
      ),
    );
  }
}

/// Реальный ребёнок с сервера.
class ChildTrackingPage extends StatefulWidget {
  const ChildTrackingPage({
    super.key,
    required this.childId,
    required this.childName,
  });

  final String childId;
  final String childName;

  @override
  State<ChildTrackingPage> createState() => _ChildTrackingPageState();
}

class _ChildTrackingPageState extends State<ChildTrackingPage> {
  late final ApiTrackerRepository _repo = ApiTrackerRepository(
    sl<ApiClient>(),
    widget.childId,
  );
  Timer? _waitTimer;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final hasLocation = await _repo.load();
      if (!mounted) return;
      if (hasLocation) {
        _waitTimer?.cancel();
        _repo.startPolling();
        setState(() {
          _ready = true;
          _error = null;
        });
      } else {
        setState(() => _error = null);
        _waitTimer ??= Timer.periodic(
          const Duration(seconds: 5),
          (_) => _load(),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    if (!_ready) _repo.dispose(); // иначе освобождает TrackingScope
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) {
      return TrackingScope(
        repository: _repo,
        assistant: ApiAiAssistant(sl<ApiClient>(), widget.childId),
        leading: IconButton(
          tooltip: 'К списку детей',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surface,
            minimumSize: const Size(44, 44),
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.childName)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error == null)
                const SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(strokeWidth: 3),
                )
              else
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 48,
                  color: AppColors.textTertiary,
                ),
              const SizedBox(height: 20),
              Text(
                _error == null ? 'Ждём первую точку' : 'Не удалось загрузить',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                _error ??
                    'Откройте Kidora на телефоне ребёнка и разрешите доступ к геолокации. '
                        'Карта появится автоматически.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: _load, child: const Text('Повторить')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
