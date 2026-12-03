import 'package:get_it/get_it.dart';

import '../core/network/api_client.dart';
import '../core/storage/token_storage.dart';
import '../features/assistant/data/ai_assistant.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/children/data/children_repository.dart';

final sl = GetIt.instance;

/// Composition root. Репозиторий трекера создаётся на экран ребёнка
/// (демо — MockTrackerRepository, реальный — ApiTrackerRepository).
void setupDependencies({TokenStorage? tokenStorage, ApiClient? apiClient}) {
  final storage = tokenStorage ?? TokenStorage();
  sl
    ..registerSingleton<TokenStorage>(storage)
    ..registerSingleton<ApiClient>(apiClient ?? ApiClient(storage: storage))
    ..registerLazySingleton<AuthRepository>(() => AuthRepository(sl(), sl()))
    ..registerLazySingleton<ChildrenRepository>(() => ChildrenRepository(sl()))
    ..registerLazySingleton<AiAssistant>(MockAiAssistant.new);
}
