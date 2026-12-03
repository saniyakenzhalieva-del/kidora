import 'package:get_it/get_it.dart';

import '../features/assistant/data/ai_assistant.dart';
import '../features/tracker/data/mock_tracker_repository.dart';
import '../features/tracker/data/tracker_repository.dart';

final sl = GetIt.instance;

/// Composition root. Чтобы подключить настоящий бэкенд — замените моки здесь.
void setupDependencies() {
  sl
    ..registerLazySingleton<TrackerRepository>(
      MockTrackerRepository.new,
      dispose: (r) => r.dispose(),
    )
    ..registerLazySingleton<AiAssistant>(MockAiAssistant.new);
}
