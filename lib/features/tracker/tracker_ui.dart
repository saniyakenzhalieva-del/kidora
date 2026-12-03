import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'data/models/tracker_models.dart';

/// Визуальные атрибуты доменных сущностей (иконки/цвета) в одном месте.
extension ZoneKindUi on ZoneKind {
  IconData get icon => switch (this) {
    ZoneKind.home => Icons.home_rounded,
    ZoneKind.school => Icons.school_rounded,
    ZoneKind.park => Icons.park_rounded,
    ZoneKind.family => Icons.favorite_rounded,
    ZoneKind.other => Icons.place_rounded,
  };

  Color get color => switch (this) {
    ZoneKind.home => AppColors.primary,
    ZoneKind.school => AppColors.violet,
    ZoneKind.park => AppColors.accent,
    ZoneKind.family => const Color(0xFFDB2777),
    ZoneKind.other => AppColors.warning,
  };
}

extension ZoneKindLabel on ZoneKind {
  String get label => switch (this) {
    ZoneKind.home => 'Дом',
    ZoneKind.school => 'Садик / школа',
    ZoneKind.park => 'Парк',
    ZoneKind.family => 'Родные',
    ZoneKind.other => 'Другое',
  };
}

extension AlertTypeUi on AlertType {
  IconData get icon => switch (this) {
    AlertType.sos => Icons.sos_rounded,
    AlertType.fever => Icons.thermostat_rounded,
    AlertType.zoneExit => Icons.logout_rounded,
    AlertType.zoneEnter => Icons.login_rounded,
    AlertType.lowBattery => Icons.battery_alert_rounded,
    AlertType.removed => Icons.link_off_rounded,
    AlertType.paired => Icons.link_rounded,
    AlertType.checkin => Icons.chat_bubble_outline_rounded,
    AlertType.pickup => Icons.directions_car_rounded,
  };
}

extension AlertSeverityUi on AlertSeverity {
  Color get color => switch (this) {
    AlertSeverity.critical => AppColors.danger,
    AlertSeverity.warning => AppColors.warning,
    AlertSeverity.info => AppColors.accent,
  };

  Color get background => switch (this) {
    AlertSeverity.critical => AppColors.dangerSoft,
    AlertSeverity.warning => AppColors.warningSoft,
    AlertSeverity.info => AppColors.accentSoft,
  };
}

/// Цвет и подпись для температуры кожи.
({Color color, Color background, String label}) temperatureStatus(Vitals v) {
  if (v.hasFever) {
    return (
      color: AppColors.danger,
      background: AppColors.dangerSoft,
      label: 'Повышена',
    );
  }
  if (v.isElevated) {
    return (
      color: AppColors.warning,
      background: AppColors.warningSoft,
      label: 'Чуть выше',
    );
  }
  return (
    color: AppColors.accent,
    background: AppColors.accentSoft,
    label: 'Норма',
  );
}

IconData batteryIcon(int level) {
  if (level < 15) return Icons.battery_alert_rounded;
  if (level < 40) return Icons.battery_3_bar_rounded;
  if (level < 75) return Icons.battery_5_bar_rounded;
  return Icons.battery_full_rounded;
}
