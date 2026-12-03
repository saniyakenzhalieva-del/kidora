import 'package:equatable/equatable.dart';
import 'package:latlong2/latlong.dart';

class ChildProfile extends Equatable {
  const ChildProfile({
    required this.name,
    required this.deviceName,
    required this.deviceId,
    this.age,
    this.group,
  });

  final String name;

  /// null — дата рождения не указана.
  final int? age;
  final String? group;
  final String deviceName;
  final String deviceId;

  String get initial => name.isEmpty ? '?' : name[0];

  @override
  List<Object?> get props => [name, age, group, deviceName, deviceId];
}

class DeviceStatus extends Equatable {
  const DeviceStatus({
    required this.battery,
    required this.signal,
    required this.isWorn,
    required this.lastSync,
  });

  /// 0..100
  final int battery;

  /// 0..4
  final int signal;

  /// Кулон на ребёнке (датчик контакта с кожей).
  final bool isWorn;
  final DateTime lastSync;

  DeviceStatus copyWith({
    int? battery,
    int? signal,
    bool? isWorn,
    DateTime? lastSync,
  }) => DeviceStatus(
    battery: battery ?? this.battery,
    signal: signal ?? this.signal,
    isWorn: isWorn ?? this.isWorn,
    lastSync: lastSync ?? this.lastSync,
  );

  @override
  List<Object?> get props => [battery, signal, isWorn, lastSync];
}

enum ActivityLevel { rest, walk, run }

extension ActivityLevelX on ActivityLevel {
  String get label => switch (this) {
    ActivityLevel.rest => 'Спокоен',
    ActivityLevel.walk => 'Гуляет',
    ActivityLevel.run => 'Бегает',
  };
}

class VitalsSample extends Equatable {
  const VitalsSample({
    required this.time,
    required this.temperature,
    required this.heartRate,
  });

  final DateTime time;
  final double temperature;
  final int heartRate;

  @override
  List<Object?> get props => [time, temperature, heartRate];
}

class Vitals extends Equatable {
  const Vitals({
    required this.temperature,
    required this.heartRate,
    required this.steps,
    required this.activity,
  });

  final double temperature;
  final int heartRate;
  final int steps;
  final ActivityLevel activity;

  bool get hasFever => temperature >= 37.5;
  bool get isElevated => temperature >= 37.1 && !hasFever;

  @override
  List<Object?> get props => [temperature, heartRate, steps, activity];
}

class TrackPoint extends Equatable {
  const TrackPoint(this.time, this.position);

  final DateTime time;
  final LatLng position;

  @override
  List<Object?> get props => [time, position];
}

enum ZoneKind { home, school, park, family, other }

class SafeZone extends Equatable {
  const SafeZone({
    required this.id,
    required this.name,
    required this.kind,
    required this.center,
    required this.radius,
  });

  final String id;
  final String name;
  final ZoneKind kind;
  final LatLng center;

  /// Метры.
  final double radius;

  @override
  List<Object?> get props => [id, name, kind, center, radius];
}

/// Отрезок дня: ребёнок был в месте или двигался между местами.
class Visit extends Equatable {
  const Visit({
    required this.title,
    required this.start,
    this.end,
    this.zone,
    this.isMoving = false,
    this.distance,
  });

  final String title;
  final DateTime start;

  /// null — продолжается сейчас.
  final DateTime? end;
  final SafeZone? zone;
  final bool isMoving;

  /// Метры, только для перемещений.
  final double? distance;

  bool get isOngoing => end == null;

  Duration durationAt(DateTime now) => (end ?? now).difference(start);

  @override
  List<Object?> get props => [title, start, end, zone, isMoving, distance];
}

enum AlertType {
  sos,
  fever,
  zoneExit,
  zoneEnter,
  lowBattery,
  removed,
  paired,

  /// Быстрое сообщение ребёнка: «всё хорошо», «я на месте», «задерживаюсь».
  checkin,

  /// Ребёнок просит его забрать.
  pickup,
}

enum AlertSeverity { info, warning, critical }

class AlertEvent extends Equatable {
  const AlertEvent({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.time,
    this.isRead = false,
  });

  final String id;
  final AlertType type;
  final String title;
  final String message;
  final DateTime time;
  final bool isRead;

  AlertSeverity get severity => switch (type) {
    AlertType.sos || AlertType.fever => AlertSeverity.critical,
    AlertType.zoneExit ||
    AlertType.lowBattery ||
    AlertType.removed ||
    AlertType.pickup => AlertSeverity.warning,
    AlertType.zoneEnter ||
    AlertType.paired ||
    AlertType.checkin => AlertSeverity.info,
  };

  AlertEvent read() => AlertEvent(
    id: id,
    type: type,
    title: title,
    message: message,
    time: time,
    isRead: true,
  );

  @override
  List<Object?> get props => [id, type, title, message, time, isRead];
}

/// Всё, что известно о ребёнке в данный момент.
class TrackerSnapshot extends Equatable {
  const TrackerSnapshot({
    required this.child,
    required this.device,
    required this.vitals,
    required this.position,
    required this.accuracy,
    required this.currentZone,
    required this.zones,
    required this.route,
    required this.visits,
    required this.vitalsHistory,
    required this.alerts,
    required this.updatedAt,
    this.sosActive = false,
  });

  final ChildProfile child;
  final DeviceStatus device;
  final Vitals vitals;
  final LatLng position;

  /// Точность GPS, метры.
  final double accuracy;

  /// null — вне безопасных зон.
  final SafeZone? currentZone;
  final List<SafeZone> zones;
  final List<TrackPoint> route;
  final List<Visit> visits;
  final List<VitalsSample> vitalsHistory;
  final List<AlertEvent> alerts;
  final DateTime updatedAt;
  final bool sosActive;

  int get unreadAlerts => alerts.where((a) => !a.isRead).length;

  String get placeLabel => currentZone?.name ?? 'Вне безопасных зон';

  double get distanceToday {
    const d = Distance();
    var total = 0.0;
    for (var i = 1; i < route.length; i++) {
      total += d.as(LengthUnit.Meter, route[i - 1].position, route[i].position);
    }
    return total;
  }

  @override
  List<Object?> get props => [
    child,
    device,
    vitals,
    position,
    accuracy,
    currentZone,
    zones,
    route,
    visits,
    vitalsHistory,
    alerts,
    updatedAt,
    sosActive,
  ];
}
