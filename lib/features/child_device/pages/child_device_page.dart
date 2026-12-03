import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_card.dart';
import '../../auth/cubit/session_cubit.dart';
import '../../auth/data/auth_repository.dart';
import '../cubit/child_device_cubit.dart';
import '../data/location_reporter.dart';

/// Главный экран на телефоне ребёнка: статус отправки и кнопка SOS.
class ChildDevicePage extends StatelessWidget {
  const ChildDevicePage({super.key, required this.child});

  final DeviceChild child;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ChildDeviceCubit(LocationReporter(sl<ApiClient>()))..start(),
      child: _ChildDeviceView(child: child),
    );
  }
}

class _ChildDeviceView extends StatefulWidget {
  const _ChildDeviceView({required this.child});

  final DeviceChild child;

  @override
  State<_ChildDeviceView> createState() => _ChildDeviceViewState();
}

class _ChildDeviceViewState extends State<_ChildDeviceView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Вернулись из настроек — перепроверяем доступ к геолокации.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<ChildDeviceCubit>().start();
    }
  }

  Future<void> _unpair() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Отключить телефон?'),
        content: const Text(
          'Родители перестанут видеть местоположение. Подключить снова можно только по новому коду.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Отключить'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await context.read<SessionCubit>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<ChildDeviceCubit, ChildDeviceState>(
          builder: (context, s) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                Row(
                  children: [
                    ChildAvatar(
                      initial: widget.child.name.isEmpty
                          ? '?'
                          : widget.child.name[0],
                      size: 52,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Привет, ${widget.child.name}!',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _StatusCard(state: s),
                const SizedBox(height: 40),
                Center(child: _SosButton(state: s)),
                const SizedBox(height: 16),
                Text(
                  s.sosSentAt != null
                      ? 'Родители получили сигнал в ${formatTime(s.sosSentAt!)}'
                      : 'Если тебе страшно или ты потерялся — удерживай кнопку',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: s.sosSentAt != null
                        ? AppColors.accent
                        : AppColors.textSecondary,
                    fontWeight: s.sosSentAt != null ? FontWeight.w600 : null,
                  ),
                ),
                if (s.sosError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    s.sosError!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.danger,
                    ),
                  ),
                ],
                const SizedBox(height: 40),
                Center(
                  child: TextButton(
                    onPressed: _unpair,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                    ),
                    child: const Text('Отключить этот телефон'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});

  final ChildDeviceState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = state;
    final granted = s.access == LocationAccess.granted;
    final (
      String title,
      String text,
      Color color,
      IconData icon,
    ) = switch (s.access) {
      LocationAccess.unknown => (
        'Проверяем геолокацию…',
        '',
        AppColors.textSecondary,
        Icons.gps_not_fixed_rounded,
      ),
      LocationAccess.serviceDisabled => (
        'Геолокация выключена',
        'Включите её в настройках телефона',
        AppColors.danger,
        Icons.location_disabled_rounded,
      ),
      LocationAccess.denied || LocationAccess.deniedForever => (
        'Нет доступа к геолокации',
        'Разрешите Kidora видеть местоположение',
        AppColors.danger,
        Icons.location_off_rounded,
      ),
      LocationAccess.granted when s.error != null => (
        'Нет связи с сервером',
        'Точки сохраняются и отправятся позже',
        AppColors.warning,
        Icons.cloud_off_rounded,
      ),
      LocationAccess.granted => (
        'Родители видят, где ты',
        s.lastSentAt == null
            ? 'Определяем местоположение…'
            : 'Отправлено ${formatAgo(s.lastSentAt!)}',
        AppColors.accent,
        Icons.my_location_rounded,
      ),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(
                icon: icon,
                color: color,
                background: color.withValues(alpha: 0.12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    if (text.isNotEmpty)
                      Text(text, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          if (!granted && s.access != LocationAccess.unknown) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: s.access == LocationAccess.denied
                    ? () => context.read<ChildDeviceCubit>().start()
                    : () => context.read<ChildDeviceCubit>().openSettings(),
                child: Text(
                  s.access == LocationAccess.denied
                      ? 'Разрешить'
                      : 'Открыть настройки',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Кнопка SOS срабатывает после удержания 2 секунды — защита от случайного нажатия.
class _SosButton extends StatefulWidget {
  const _SosButton({required this.state});

  final ChildDeviceState state;

  @override
  State<_SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<_SosButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            HapticFeedback.heavyImpact();
            context.read<ChildDeviceCubit>().sendSos();
            _hold.reset();
          }
        });

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sending = widget.state.sosSending;
    return Semantics(
      button: true,
      label: 'Кнопка SOS. Удерживайте две секунды, чтобы позвать родителей',
      onLongPress: sending
          ? null
          : () => context.read<ChildDeviceCubit>().sendSos(),
      child: GestureDetector(
        onTapDown: sending
            ? null
            : (_) {
                HapticFeedback.selectionClick();
                _hold.forward();
              },
        onTapUp: (_) => _hold.reverse(),
        onTapCancel: () => _hold.reverse(),
        child: AnimatedBuilder(
          animation: _hold,
          builder: (_, _) => SizedBox(
            width: 200,
            height: 200,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: _hold.value,
                    strokeWidth: 8,
                    color: AppColors.danger,
                    backgroundColor: AppColors.dangerSoft,
                  ),
                ),
                Transform.scale(
                  scale: 1 - _hold.value * 0.06,
                  child: Container(
                    width: 170,
                    height: 170,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.danger,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x55DC2626),
                          blurRadius: 24,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: sending
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'SOS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 44,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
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
