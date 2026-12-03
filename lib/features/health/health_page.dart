import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../tracker/cubit/tracker_cubit.dart';
import '../tracker/data/models/tracker_models.dart';
import '../tracker/tracker_ui.dart';
import 'widgets/line_chart.dart';

class HealthPage extends StatelessWidget {
  const HealthPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TrackerCubit>().state;
    final theme = Theme.of(context);

    // История + текущее значение как последняя точка.
    final times = [...s.vitalsHistory.map((e) => e.time), s.updatedAt];
    final temps = [
      ...s.vitalsHistory.map((e) => e.temperature),
      s.vitals.temperature,
    ];
    final hrs = [
      ...s.vitalsHistory.map((e) => e.heartRate.toDouble()),
      s.vitals.heartRate.toDouble(),
    ];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('Здоровье', style: theme.textTheme.headlineSmall),
          Text(
            'Данные с датчиков кулона за сегодня',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          _TemperatureCard(snapshot: s, times: times, temps: temps),
          const SizedBox(height: 12),
          _HeartCard(snapshot: s, times: times, hrs: hrs),
          const SizedBox(height: 12),
          _ActivityCard(snapshot: s),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: AppColors.textTertiary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Кулон измеряет температуру кожи, она обычно на 0,3–0,5° ниже, чем под мышкой. '
                  'Значения ориентировочные и не заменяют врача.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.pill,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final Widget pill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
            children: [
              Text(title, style: theme.textTheme.labelMedium),
              Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        pill,
      ],
    );
  }
}

class _TemperatureCard extends StatelessWidget {
  const _TemperatureCard({
    required this.snapshot,
    required this.times,
    required this.temps,
  });

  final TrackerSnapshot snapshot;
  final List<DateTime> times;
  final List<double> temps;

  @override
  Widget build(BuildContext context) {
    final st = temperatureStatus(snapshot.vitals);
    final maxT = temps.reduce(max);
    final minT = temps.reduce(min);
    return AppCard(
      child: Column(
        children: [
          _CardHeader(
            icon: Icons.thermostat_rounded,
            color: st.color,
            title: 'Температура',
            value: formatTemp(snapshot.vitals.temperature),
            pill: StatusPill(
              label: st.label,
              icon: snapshot.vitals.hasFever
                  ? Icons.warning_rounded
                  : Icons.check_circle_rounded,
              color: st.color,
              background: st.background,
            ),
          ),
          const SizedBox(height: 16),
          TimeLineChart(
            times: times,
            values: temps,
            color: snapshot.vitals.hasFever
                ? AppColors.danger
                : AppColors.primary,
            minY: 35.8,
            maxY: max(38.6, maxT + 0.2),
            threshold: 37.5,
            thresholdLabel: 'порог 37,5°',
            yLabel: (v) => v.toStringAsFixed(1).replaceAll('.', ','),
            semanticSummary:
                'График температуры за день: от ${formatTemp(minT)} до ${formatTemp(maxT)}, сейчас ${formatTemp(snapshot.vitals.temperature)}',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _MiniStat(label: 'Мин', value: formatTemp(minT)),
              _MiniStat(label: 'Макс', value: formatTemp(maxT)),
              _MiniStat(
                label: 'Средняя',
                value: formatTemp(temps.reduce((a, b) => a + b) / temps.length),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeartCard extends StatelessWidget {
  const _HeartCard({
    required this.snapshot,
    required this.times,
    required this.hrs,
  });

  final TrackerSnapshot snapshot;
  final List<DateTime> times;
  final List<double> hrs;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFDB2777);
    final avg = hrs.reduce((a, b) => a + b) / hrs.length;
    return AppCard(
      child: Column(
        children: [
          _CardHeader(
            icon: Icons.favorite_rounded,
            color: color,
            title: 'Пульс, уд/мин',
            value: '${snapshot.vitals.heartRate}',
            pill: StatusPill(
              label: snapshot.vitals.activity.label,
              icon: Icons.directions_run_rounded,
              color: color,
              background: const Color(0xFFFCE7F3),
            ),
          ),
          const SizedBox(height: 16),
          TimeLineChart(
            times: times,
            values: hrs,
            color: color,
            minY: 60,
            maxY: 140,
            height: 130,
            semanticSummary:
                'График пульса за день: в среднем ${avg.round()}, сейчас ${snapshot.vitals.heartRate} ударов в минуту',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _MiniStat(label: 'Мин', value: '${hrs.reduce(min).round()}'),
              _MiniStat(label: 'Макс', value: '${hrs.reduce(max).round()}'),
              _MiniStat(label: 'Средний', value: '${avg.round()}'),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.snapshot});

  final TrackerSnapshot snapshot;
  static const _goal = 10000;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = snapshot.vitals.steps;
    final progress = (steps / _goal).clamp(0.0, 1.0);
    return AppCard(
      semanticLabel: 'Активность: $steps шагов из $_goal',
      child: ExcludeSemantics(
        child: Row(
          children: [
            SizedBox(
              width: 84,
              height: 84,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 9,
                      strokeCap: StrokeCap.round,
                      backgroundColor: AppColors.accentSoft,
                      color: AppColors.accent,
                    ),
                  ),
                  Text(
                    '${(progress * 100).round()}%',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Активность', style: theme.textTheme.labelMedium),
                  Text(
                    '${formatSteps(steps)} шагов',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Цель ${formatSteps(_goal)} · ${formatDistance(snapshot.distanceToday)} пройдено',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(label, style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}
