import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../alerts/alerts_page.dart';
import '../assistant/data/ai_assistant.dart';
import '../device/device_sheet.dart';
import '../map/visit_tile.dart';
import '../tracker/cubit/tracker_cubit.dart';
import '../tracker/data/models/tracker_models.dart';
import '../tracker/tracker_ui.dart';
import 'widgets/live_location_card.dart';
import 'widgets/sos_banner.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onOpenTab, this.leading});

  final Widget? leading;

  /// 1 — карта, 2 — здоровье, 3 — AI-помощник.
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TrackerCubit>().state;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _Header(snapshot: s, leading: leading),
          if (s.sosActive) ...[
            const SizedBox(height: 16),
            SosBanner(snapshot: s, onOpenMap: () => onOpenTab(1)),
          ],
          const SizedBox(height: 16),
          LiveLocationCard(snapshot: s, onOpenMap: () => onOpenTab(1)),
          const SectionHeader('Показатели'),
          _MetricsGrid(snapshot: s, onOpenHealth: () => onOpenTab(2)),
          const SectionHeader('AI-сводка'),
          _AiSummaryCard(snapshot: s, onAsk: () => onOpenTab(3)),
          SectionHeader(
            'Сегодня',
            trailing: TextButton(
              onPressed: () => onOpenTab(1),
              child: const Text('Весь маршрут'),
            ),
          ),
          _TimelinePreview(snapshot: s),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.snapshot, this.leading});

  final TrackerSnapshot snapshot;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unread = snapshot.unreadAlerts;
    return Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 8)],
        ChildAvatar(initial: snapshot.child.initial, size: 52),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(snapshot.child.name, style: theme.textTheme.headlineSmall),
              Text(
                [
                  if (snapshot.child.age != null) '${snapshot.child.age} лет',
                  snapshot.child.deviceName,
                ].join(' · '),
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Кулон',
          onPressed: () => showDeviceSheet(context),
          icon: Icon(batteryIcon(snapshot.device.battery)),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surface,
            minimumSize: const Size(44, 44),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: unread > 0 ? 'Уведомления: $unread новых' : 'Уведомления',
          onPressed: () {
            final cubit = context.read<TrackerCubit>();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    BlocProvider.value(value: cubit, child: const AlertsPage()),
              ),
            );
          },
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text('$unread'),
            child: const Icon(Icons.notifications_rounded),
          ),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surface,
            minimumSize: const Size(44, 44),
          ),
        ),
      ],
    );
  }
}

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.snapshot, required this.onOpenHealth});

  final TrackerSnapshot snapshot;
  final VoidCallback onOpenHealth;

  @override
  Widget build(BuildContext context) {
    final v = snapshot.vitals;
    final t = temperatureStatus(v);
    final battery = snapshot.device.battery;
    final tiles = [
      _MetricTile(
        icon: Icons.thermostat_rounded,
        color: t.color,
        background: t.background,
        label: 'Температура',
        value: formatTemp(v.temperature),
        note: t.label,
        onTap: onOpenHealth,
      ),
      _MetricTile(
        icon: Icons.favorite_rounded,
        color: const Color(0xFFDB2777),
        background: const Color(0xFFFCE7F3),
        label: 'Пульс',
        value: '${v.heartRate}',
        unit: 'уд/мин',
        note: v.activity.label,
        onTap: onOpenHealth,
      ),
      _MetricTile(
        icon: Icons.directions_walk_rounded,
        color: AppColors.accent,
        background: AppColors.accentSoft,
        label: 'Шаги',
        value: formatSteps(v.steps),
        note: formatDistance(snapshot.distanceToday),
        onTap: onOpenHealth,
      ),
      _MetricTile(
        icon: batteryIcon(battery),
        color: battery < 20 ? AppColors.danger : AppColors.primary,
        background: battery < 20 ? AppColors.dangerSoft : AppColors.primarySoft,
        label: 'Кулон',
        value: '$battery',
        unit: '%',
        note: snapshot.device.isWorn ? 'Надет' : 'Снят',
        onTap: () => showDeviceSheet(context),
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth >= 640 ? 4 : 2;
        final w = (c.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.color,
    required this.background,
    required this.label,
    required this.value,
    required this.note,
    required this.onTap,
    this.unit,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String label;
  final String value;
  final String? unit;
  final String note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      semanticLabel: '$label: $value ${unit ?? ''}, $note',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(
                  icon: icon,
                  color: color,
                  background: background,
                  size: 32,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.labelMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                text: value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: 24,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                children: [
                  if (unit != null)
                    TextSpan(text: ' $unit', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              note,
              style: theme.textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AiSummaryCard extends StatelessWidget {
  const _AiSummaryCard({required this.snapshot, required this.onAsk});

  final TrackerSnapshot snapshot;
  final VoidCallback onAsk;

  @override
  Widget build(BuildContext context) {
    final summary = GetIt.I<AiAssistant>().dailySummary(snapshot);
    final theme = Theme.of(context);
    return AppCard(
      onTap: onAsk,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.auto_awesome_rounded,
                color: AppColors.violet,
                background: AppColors.violetSoft,
                size: 32,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Как прошёл день',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                formatAgo(snapshot.device.lastSync),
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(summary, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          Row(
            children: [
              Flexible(
                child: Text(
                  'Спросить AI-помощника',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.violet,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 18,
                color: AppColors.violet,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelinePreview extends StatelessWidget {
  const _TimelinePreview({required this.snapshot});

  final TrackerSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final visits = snapshot.visits.reversed.take(3).toList();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
      child: Column(
        children: [
          for (var i = 0; i < visits.length; i++)
            VisitTile(
              visit: visits[i],
              now: snapshot.updatedAt,
              isFirst: i == 0,
              isLast: i == visits.length - 1,
            ),
        ],
      ),
    );
  }
}
