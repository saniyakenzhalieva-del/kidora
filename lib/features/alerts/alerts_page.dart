import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../tracker/cubit/tracker_cubit.dart';
import '../tracker/data/models/tracker_models.dart';
import '../tracker/tracker_ui.dart';

class AlertsPage extends StatefulWidget {
  const AlertsPage({super.key});

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  late final TrackerCubit _cubit = context.read<TrackerCubit>();

  /// Новые на момент открытия — подсвечиваем, пока экран открыт.
  late final Set<String> _freshIds = {
    for (final a in _cubit.state.alerts)
      if (!a.isRead) a.id,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _cubit.markAlertsRead(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final alerts = context.watch<TrackerCubit>().state.alerts;
    return Scaffold(
      appBar: AppBar(title: const Text('Уведомления')),
      body: alerts.isEmpty
          ? const _Empty()
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              itemCount: alerts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _AlertCard(
                alert: alerts[i],
                isFresh: _freshIds.contains(alerts[i].id) || !alerts[i].isRead,
              ),
            ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.isFresh});

  final AlertEvent alert;
  final bool isFresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sev = alert.severity;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(
            icon: alert.type.icon,
            color: sev.color,
            background: sev.background,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        alert.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Text(
                      formatTime(alert.time),
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(alert.message, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (isFresh) ...[
            const SizedBox(width: 8),
            Semantics(
              label: 'Новое',
              child: Container(
                margin: const EdgeInsets.only(top: 6),
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.notifications_none_rounded,
              size: 48,
              color: AppColors.textTertiary,
            ),
            const SizedBox(height: 12),
            Text('Пока тихо', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Здесь появятся SOS, выход из зоны и изменения температуры.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
