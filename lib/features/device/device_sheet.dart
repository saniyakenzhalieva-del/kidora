import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../tracker/cubit/tracker_cubit.dart';
import '../tracker/data/tracker_repository.dart';
import '../tracker/tracker_ui.dart';

Future<void> showDeviceSheet(BuildContext context) {
  final cubit = context.read<TrackerCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        BlocProvider.value(value: cubit, child: const _DeviceSheet()),
  );
}

class _DeviceSheet extends StatefulWidget {
  const _DeviceSheet();

  @override
  State<_DeviceSheet> createState() => _DeviceSheetState();
}

class _DeviceSheetState extends State<_DeviceSheet> {
  bool _ringing = false;

  Future<void> _ring() async {
    setState(() => _ringing = true);
    await context.read<TrackerCubit>().ringDevice();
    if (!mounted) return;
    setState(() => _ringing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Кулон подал звуковой сигнал')),
    );
  }

  void _run(DemoScenario scenario, String message) {
    final messenger = ScaffoldMessenger.of(context);
    context.read<TrackerCubit>().runScenario(scenario);
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TrackerCubit>().state;
    final theme = Theme.of(context);
    final d = s.device;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.radio_button_checked_rounded,
                color: AppColors.primary,
                background: AppColors.primarySoft,
                size: 52,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.child.deviceName, style: theme.textTheme.titleLarge),
                    Text(
                      'ID ${s.child.deviceId}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                _Row(
                  icon: batteryIcon(d.battery),
                  label: 'Заряд',
                  value: '${d.battery}%',
                  valueColor: d.battery < 20 ? AppColors.danger : null,
                ),
                const Divider(),
                _Row(
                  icon: Icons.signal_cellular_alt_rounded,
                  label: 'Сигнал',
                  value: '${d.signal} из 4',
                ),
                const Divider(),
                _Row(
                  icon: Icons.accessibility_new_rounded,
                  label: 'На ребёнке',
                  value: d.isWorn ? 'Да' : 'Снят',
                ),
                const Divider(),
                _Row(
                  icon: Icons.sync_rounded,
                  label: 'Синхронизация',
                  value: formatAgo(d.lastSync),
                ),
                const Divider(),
                _Row(
                  icon: Icons.sensors_rounded,
                  label: 'Датчики',
                  value: context.read<TrackerCubit>().isDemo
                      ? 'GPS · t° · пульс · шаги'
                      : 'GPS реальный · t°, пульс — тест',
                ),
              ],
            ),
          ),
          if (context.read<TrackerCubit>().isDemo) ..._demoSection(theme),
        ],
      ),
    );
  }

  List<Widget> _demoSection(ThemeData theme) {
    return [
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _ringing ? null : _ring,
        icon: _ringing
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.volume_up_rounded),
        label: Text(_ringing ? 'Подаём сигнал…' : 'Найти кулон (звук)'),
      ),
      const SectionHeader('Демо-сценарии'),
      Text(
        'Данные сейчас моковые. Запустите событие, чтобы увидеть реакцию приложения.',
        style: theme.textTheme.bodySmall,
      ),
      const SizedBox(height: 10),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _ScenarioTile(
              icon: Icons.sos_rounded,
              color: AppColors.danger,
              title: 'Нажата кнопка SOS',
              onTap: () => _run(DemoScenario.sos, 'Сымитирован сигнал SOS'),
            ),
            const Divider(indent: 64),
            _ScenarioTile(
              icon: Icons.thermostat_rounded,
              color: AppColors.warning,
              title: 'Температура растёт',
              onTap: () => _run(
                DemoScenario.fever,
                'Температура начнёт расти в течение ~15 сек',
              ),
            ),
            const Divider(indent: 64),
            _ScenarioTile(
              icon: Icons.logout_rounded,
              color: AppColors.violet,
              title: 'Ребёнок уходит из зоны',
              onTap: () => _run(
                DemoScenario.leaveZone,
                'Ребёнок движется к границе парка',
              ),
            ),
            const Divider(indent: 64),
            _ScenarioTile(
              icon: Icons.battery_alert_rounded,
              color: AppColors.primary,
              title: 'Разряжается кулон',
              onTap: () => _run(DemoScenario.lowBattery, 'Заряд кулона: 12%'),
            ),
            const Divider(indent: 64),
            _ScenarioTile(
              icon: Icons.restart_alt_rounded,
              color: AppColors.textSecondary,
              title: 'Сбросить к обычному дню',
              onTap: () => _run(DemoScenario.reset, 'Данные сброшены'),
            ),
          ],
        ),
      ),
    ];
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Text(label, style: theme.textTheme.bodyMedium),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: valueColor ?? AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScenarioTile extends StatelessWidget {
  const _ScenarioTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: 56,
      leading: IconBadge(
        icon: icon,
        color: color,
        background: color.withValues(alpha: 0.12),
        size: 36,
      ),
      title: Text(
        title,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(fontWeight: FontWeight.w500),
      ),
      trailing: const Icon(
        Icons.play_arrow_rounded,
        color: AppColors.textTertiary,
      ),
      onTap: onTap,
    );
  }
}
