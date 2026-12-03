import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../child_device/pages/pair_device_page.dart';
import '../cubit/session_cubit.dart';
import 'parent_auth_page.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, this.sessionExpired = false});

  final bool sessionExpired;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              shrinkWrap: true,
              children: [
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      'assets/branding/kidora-logo.png',
                      width: 76,
                      height: 76,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Kidora',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Где ребёнок и как он себя чувствует — в одном приложении',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                if (sessionExpired) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Сессия истекла. Войдите снова.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                _RoleCard(
                  icon: Icons.family_restroom_rounded,
                  color: AppColors.primary,
                  title: 'Я родитель',
                  subtitle: 'Вход или регистрация по номеру телефона',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ParentAuthPage(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _RoleCard(
                  icon: Icons.child_care_rounded,
                  color: AppColors.accent,
                  title: 'Это телефон ребёнка',
                  subtitle: 'Подключить по коду из приложения родителя',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PairDevicePage(),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: TextButton.icon(
                    onPressed: () => context.read<SessionCubit>().startDemo(),
                    icon: const Icon(Icons.play_circle_outline_rounded),
                    label: const Text('Демо без регистрации'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          IconBadge(
            icon: icon,
            color: color,
            background: color.withValues(alpha: 0.12),
            size: 48,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textTertiary,
          ),
        ],
      ),
    );
  }
}
