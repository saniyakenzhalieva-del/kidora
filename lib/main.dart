import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app/di.dart';
import 'core/network/api_client.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/cubit/session_cubit.dart';
import 'features/auth/pages/welcome_page.dart';
import 'features/child_device/pages/child_device_page.dart';
import 'features/children/pages/children_page.dart';
import 'features/tracker/pages/tracking_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  setupDependencies();
  runApp(const KidoraApp());
}

class KidoraApp extends StatelessWidget {
  const KidoraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SessionCubit(sl(), sl<ApiClient>())..restore(),
      child: MaterialApp(
        title: 'Kidora',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const _Root(),
      ),
    );
  }
}

/// Корневой экран по типу сессии. Смена сессии сбрасывает стек навигации.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SessionCubit, SessionState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, _) =>
          Navigator.of(context).popUntil((r) => r.isFirst),
      builder: (context, s) => switch (s.status) {
        SessionStatus.unknown => const _Splash(),
        SessionStatus.unauthenticated => WelcomePage(sessionExpired: s.expired),
        SessionStatus.parent => const ChildrenPage(),
        SessionStatus.child => ChildDevicePage(child: s.child!),
        SessionStatus.demo => DemoTrackingPage(
          onExit: () => context.read<SessionCubit>().logout(),
        ),
        SessionStatus.failure => _Splash(
          error: s.message,
          onRetry: () => context.read<SessionCubit>().restore(),
          onLogout: () => context.read<SessionCubit>().logout(),
        ),
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash({this.error, this.onRetry, this.onLogout});

  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.shield_moon_rounded,
                size: 64,
                color: AppColors.primary,
              ),
              const SizedBox(height: 16),
              if (error == null)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              else ...[
                Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onRetry,
                  child: const Text('Повторить'),
                ),
                TextButton(onPressed: onLogout, child: const Text('Выйти')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
