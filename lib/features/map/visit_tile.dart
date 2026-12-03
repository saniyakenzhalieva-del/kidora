import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../tracker/data/models/tracker_models.dart';
import '../tracker/tracker_ui.dart';

/// Строка таймлайна дня: время, точка на линии, место и длительность.
class VisitTile extends StatelessWidget {
  const VisitTile({
    super.key,
    required this.visit,
    required this.now,
    this.isFirst = false,
    this.isLast = false,
  });

  final Visit visit;
  final DateTime now;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = visit.isMoving
        ? AppColors.textTertiary
        : (visit.zone?.kind.color ?? AppColors.danger);
    final icon = visit.isMoving
        ? Icons.directions_walk_rounded
        : (visit.zone?.kind.icon ?? Icons.warning_amber_rounded);
    final meta = [
      formatDuration(visit.durationAt(now)),
      if (visit.distance != null) formatDistance(visit.distance!),
      if (visit.isOngoing) 'сейчас',
    ].join(' · ');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 44,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                formatTime(visit.start),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: 2,
                    color: isFirst ? Colors.transparent : AppColors.divider,
                  ),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: visit.isMoving
                        ? AppColors.background
                        : color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: visit.isOngoing
                        ? Border.all(color: color, width: 2)
                        : null,
                  ),
                  child: Icon(icon, size: 16, color: color),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: isLast ? Colors.transparent : AppColors.divider,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    visit.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: visit.isMoving
                          ? FontWeight.w500
                          : FontWeight.w600,
                      color: visit.isMoving
                          ? AppColors.textSecondary
                          : AppColors.foreground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(meta, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
