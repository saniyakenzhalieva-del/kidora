import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/phone.dart';
import '../../../core/widgets/app_card.dart';
import '../../auth/cubit/session_cubit.dart';
import '../../auth/data/auth_repository.dart';
import '../../tracker/tracker_ui.dart';
import '../cubit/child_device_cubit.dart';
import '../data/location_reporter.dart';

/// Главный экран на телефоне ребёнка: статус, SOS, быстрые сообщения
/// родителям и «мои места».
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
                const SizedBox(height: 12),
                _CallParentCard(home: s.places),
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
                const SizedBox(height: 32),
                const _SectionTitle('Написать родителям'),
                const SizedBox(height: 10),
                QuickMessages(state: s),
                const SizedBox(height: 28),
                const _SectionTitle('Мои места'),
                const SizedBox(height: 10),
                _Places(places: s.places),
                const SizedBox(height: 24),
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

// ---------------------------------------------------------------------------
// Быстрые сообщения

typedef _Msg = ({String kind, String label, IconData icon, Color color});

const List<_Msg> _messages = [
  (
    kind: 'ok',
    label: 'Всё хорошо',
    icon: Icons.thumb_up_alt_rounded,
    color: AppColors.accent,
  ),
  (
    kind: 'arrived',
    label: 'Я на месте',
    icon: Icons.where_to_vote_rounded,
    color: AppColors.primary,
  ),
  (
    kind: 'late',
    label: 'Задерживаюсь',
    icon: Icons.schedule_rounded,
    color: AppColors.violet,
  ),
  (
    kind: 'pickup',
    label: 'Забери меня',
    icon: Icons.directions_car_rounded,
    color: AppColors.warning,
  ),
];

/// Плитки быстрых сообщений родителям (публичный — для тестов вёрстки).
class QuickMessages extends StatelessWidget {
  const QuickMessages({super.key, required this.state});

  final ChildDeviceState state;

  @override
  Widget build(BuildContext context) {
    Widget tile(_Msg m) => Expanded(
      child: _MessageTile(msg: m, state: state),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // IntrinsicHeight + stretch: плитки в ряду одной высоты, даже если
        // у одной появилась строка «Отправлено в …» или крупный шрифт.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile(_messages[0]),
              const SizedBox(width: 12),
              tile(_messages[1]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile(_messages[2]),
              const SizedBox(width: 12),
              tile(_messages[3]),
            ],
          ),
        ),
        if (state.checkinError != null) ...[
          const SizedBox(height: 8),
          Text(
            state.checkinError!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({required this.msg, required this.state});

  final _Msg msg;
  final ChildDeviceState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sending = state.checkinSending == msg.kind;
    final sent = state.lastCheckin == msg.kind && state.lastCheckinAt != null;
    final busy = state.checkinSending != null;
    return Semantics(
      button: true,
      label: 'Отправить родителям: ${msg.label}',
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: busy
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  context.read<ChildDeviceCubit>().sendCheckin(msg.kind);
                },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 104),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: sent
                    ? msg.color.withValues(alpha: 0.5)
                    : AppColors.divider,
                width: sent ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: msg.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: sending
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: msg.color,
                          ),
                        )
                      : Icon(
                          sent ? Icons.check_rounded : msg.icon,
                          color: msg.color,
                          size: 22,
                        ),
                ),
                const SizedBox(height: 12),
                const Spacer(),
                Text(
                  msg.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (sent)
                  Text(
                    'Отправлено в ${formatTime(state.lastCheckinAt!)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: msg.color,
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

// ---------------------------------------------------------------------------
// Мои места

class _Places extends StatelessWidget {
  const _Places({required this.places});

  final ChildHome? places;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = places;
    if (p == null) {
      return const AppCard(
        child: SizedBox(
          height: 48,
          child: Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ),
        ),
      );
    }
    if (p.zones.isEmpty) {
      return AppCard(
        child: Row(
          children: [
            const IconBadge(
              icon: Icons.add_location_alt_outlined,
              color: AppColors.textSecondary,
              background: AppColors.background,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Родители ещё не добавили места — дом, школу или секцию.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          for (final (i, z) in p.zones.indexed) ...[
            if (i > 0)
              const Divider(height: 1, indent: 68, color: AppColors.divider),
            _PlaceRow(place: z, here: z.id == p.currentZoneId),
          ],
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.place, required this.here});

  final ChildPlace place;
  final bool here;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          IconBadge(
            icon: place.kind.icon,
            color: place.kind.color,
            background: place.kind.color.withValues(alpha: 0.12),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              place.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
          ),
          if (here)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Ты здесь',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Звонок родителю

class _CallParentCard extends StatelessWidget {
  const _CallParentCard({required this.home});

  final ChildHome? home;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = home;
    if (h == null) return const SizedBox.shrink();
    final phone = h.parentPhone;
    final who = h.parentName.isEmpty ? 'родителю' : h.parentName;
    if (phone == null) {
      return AppCard(
        child: Row(
          children: [
            const IconBadge(
              icon: Icons.phone_disabled_rounded,
              color: AppColors.textSecondary,
              background: AppColors.background,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Попроси родителей добавить свой номер в Kidora — '
                'тогда здесь появится кнопка звонка.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      );
    }
    return Semantics(
      button: true,
      label: 'Позвонить: $who, ${formatPhone(phone)}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            HapticFeedback.mediumImpact();
            callPhone(context, phone);
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.call_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Позвонить: $who',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        formatPhone(phone),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
