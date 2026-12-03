import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app/di.dart';
import 'app/shell_page.dart';
import 'core/theme/app_theme.dart';
import 'features/assistant/cubit/assistant_cubit.dart';
import 'features/assistant/data/ai_assistant.dart';
import 'features/tracker/cubit/tracker_cubit.dart';
import 'features/tracker/data/tracker_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  setupDependencies();
  runApp(const KidoraApp());
}

class KidoraApp extends StatelessWidget {
  const KidoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => TrackerCubit(sl<TrackerRepository>())),
        BlocProvider(create: (_) => AssistantCubit(sl<AiAssistant>(), sl<TrackerRepository>())),
      ],
      child: MaterialApp(
        title: 'Kidora',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const ShellPage(),
      ),
    );
  }
}
