import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/network/api_client.dart';
import 'models/tracker_models.dart';
import 'tracker_repository.dart';

/// Данные ребёнка с бэкенда. Геопозиция и события — реальные (с телефона ребёнка),
/// температура/пульс/шаги — мок сервера (`vitals.mocked = true`).
///
/// Обновление — polling: overview каждые 5 сек, трек и события каждые 20 сек,
/// история показателей раз в минуту.
class ApiTrackerRepository implements TrackerRepository {
  ApiTrackerRepository(this._api, this.childId);

  final ApiClient _api;
  final String childId;
  final _controller = StreamController<TrackerSnapshot>.broadcast();
  final _timers = <Timer>[];

  Map<String, dynamic>? _overview;
  List<TrackPoint> _track = const [];
  List<VitalsSample> _history = const [];
  List<AlertEvent> _alerts = const [];
  TrackerSnapshot? _snapshot;
  bool _disposed = false;

  @override
  bool get isDemo => false;

  @override
  TrackerSnapshot get current => _snapshot!;

  /// Есть ли хотя бы одна точка от устройства (без неё карту не показать).
  bool get hasLocation => _snapshot != null;

  @override
  Stream<TrackerSnapshot> watch() => _controller.stream;

  /// Первая загрузка. Возвращает false, если устройство ещё не присылало координаты.
  Future<bool> load() async {
    await Future.wait([_loadOverview(), _loadTrackAndAlerts(), _loadVitals()]);
    _compose();
    return hasLocation;
  }

  /// Запускает периодическое обновление (после успешного [load]).
  void startPolling() {
    if (_timers.isNotEmpty) return;
    _timers.addAll([
      Timer.periodic(
        const Duration(seconds: 5),
        (_) => _refresh(_loadOverview),
      ),
      Timer.periodic(
        const Duration(seconds: 20),
        (_) => _refresh(_loadTrackAndAlerts),
      ),
      Timer.periodic(const Duration(minutes: 1), (_) => _refresh(_loadVitals)),
    ]);
  }

  Future<void> _refresh(Future<void> Function() loader) async {
    try {
      await loader();
      _compose();
    } on ApiException catch (e) {
      // Временная ошибка сети — оставляем последние данные.
      debugPrint('Kidora polling: ${e.message}');
    }
  }

  Future<void> _loadOverview() async {
    _overview = await _api.get('/v1/children/$childId/overview');
  }

  Future<void> _loadTrackAndAlerts() async {
    final results = await Future.wait([
      _api.get('/v1/children/$childId/track'),
      _api.get('/v1/children/$childId/alerts', query: {'limit': 100}),
    ]);
    _track = [
      for (final p in results[0]['points'] as List<dynamic>)
        TrackPoint(
          DateTime.parse((p as Map)['recorded_at'] as String).toLocal(),
          LatLng((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()),
        ),
    ];
    _alerts = [
      for (final a in results[1]['alerts'] as List<dynamic>)
        _alert(a as Map<String, dynamic>),
    ];
  }

  Future<void> _loadVitals() async {
    final v = await _api.get('/v1/children/$childId/vitals');
    _history = [
      for (final s in (v['history'] as List<dynamic>? ?? const []))
        VitalsSample(
          time: DateTime.parse((s as Map)['time'] as String).toLocal(),
          temperature: (s['temperature'] as num).toDouble(),
          heartRate: (s['heart_rate'] as num).toInt(),
        ),
    ];
  }

  @override
  Future<void> requestLocation() => _refresh(_loadOverview);

  @override
  Future<void> ringDevice() async {}

  @override
  void resolveSos() => markAlertsRead();

  @override
  void markAlertsRead() {
    unawaited(() async {
      try {
        await _api.post('/v1/children/$childId/alerts/read');
        _alerts = [for (final a in _alerts) a.isRead ? a : a.read()];
        await _refresh(_loadOverview);
      } on ApiException catch (e) {
        debugPrint('Kidora alerts/read: ${e.message}');
      }
    }());
  }

  @override
  void runScenario(DemoScenario scenario) {}

  @override
  Future<void> addZone({
    required String name,
    required ZoneKind kind,
    required LatLng center,
    required double radius,
  }) async {
    await _api.post(
      '/v1/children/$childId/zones',
      body: {
        'name': name,
        'kind': kind.name,
        'lat': center.latitude,
        'lng': center.longitude,
        'radius_m': radius,
      },
    );
    await _refresh(_loadOverview);
  }

  @override
  void dispose() {
    _disposed = true;
    for (final t in _timers) {
      t.cancel();
    }
    _controller.close();
  }

  // ---------------------------------------------------------------------------
  // Сборка снимка

  void _compose() {
    final o = _overview;
    if (o == null || _disposed) return;
    final child = o['child'] as Map<String, dynamic>;
    final last = child['last_location'] as Map<String, dynamic>?;
    if (last == null) return;

    final now = DateTime.now();
    final zones = [
      for (final z in o['zones'] as List<dynamic>)
        _zone(z as Map<String, dynamic>),
    ];
    final zoneJson = child['current_zone'] as Map<String, dynamic>?;
    final currentZone = zoneJson == null
        ? null
        : zones.where((z) => z.id == zoneJson['id']).firstOrNull;
    final position = LatLng(
      (last['lat'] as num).toDouble(),
      (last['lng'] as num).toDouble(),
    );
    final lastAt = DateTime.parse(last['recorded_at'] as String).toLocal();

    final device = o['device'] as Map<String, dynamic>;
    final v = o['vitals'] as Map<String, dynamic>;
    final vitals = Vitals(
      temperature: (v['temperature'] as num).toDouble(),
      heartRate: (v['heart_rate'] as num).toInt(),
      steps: (v['steps'] as num).toInt(),
      activity: switch (v['activity']) {
        'run' => ActivityLevel.run,
        'walk' => ActivityLevel.walk,
        _ => ActivityLevel.rest,
      },
    );

    var route = _track;
    if (route.isEmpty || route.last.time.isBefore(lastAt)) {
      route = [...route, TrackPoint(lastAt, position)];
    }

    final history = _history.isEmpty
        ? [
            VitalsSample(
              time: now,
              temperature: vitals.temperature,
              heartRate: vitals.heartRate,
            ),
          ]
        : _history;

    // Свежие события из overview подмешиваем к полному списку.
    final alerts = <String, AlertEvent>{for (final a in _alerts) a.id: a};
    for (final a in o['recent_alerts'] as List<dynamic>) {
      final e = _alert(a as Map<String, dynamic>);
      alerts[e.id] = e;
    }
    final sortedAlerts = alerts.values.toList()
      ..sort((a, b) => b.time.compareTo(a.time));

    final birth = child['birth_date'] as String?;
    final snapshot = TrackerSnapshot(
      child: ChildProfile(
        name: child['name'] as String,
        age: birth == null ? null : _age(DateTime.parse(birth), now),
        deviceName: device['name'] as String? ?? 'Устройство',
        deviceId: (childId.length > 8 ? childId.substring(0, 8) : childId)
            .toUpperCase(),
      ),
      device: DeviceStatus(
        battery: (device['battery'] as num).toInt(),
        signal: device['online'] == true ? 4 : 0,
        isWorn: v['is_worn'] as bool? ?? true,
        lastSync: device['last_seen_at'] == null
            ? lastAt
            : DateTime.parse(device['last_seen_at'] as String).toLocal(),
      ),
      vitals: vitals,
      position: position,
      accuracy: (last['accuracy_m'] as num?)?.toDouble() ?? 0,
      currentZone: currentZone,
      zones: zones,
      route: route,
      visits: buildVisits(route, zones, currentZone),
      vitalsHistory: history,
      alerts: sortedAlerts,
      updatedAt: now,
      sosActive: child['sos_active'] as bool? ?? false,
    );
    _snapshot = snapshot;
    if (!_controller.isClosed) _controller.add(snapshot);
  }

  static SafeZone _zone(Map<String, dynamic> z) => SafeZone(
    id: z['id'] as String,
    name: z['name'] as String,
    kind:
        ZoneKind.values.where((k) => k.name == z['kind']).firstOrNull ??
        ZoneKind.other,
    center: LatLng((z['lat'] as num).toDouble(), (z['lng'] as num).toDouble()),
    radius: (z['radius_m'] as num).toDouble(),
  );

  static AlertEvent _alert(Map<String, dynamic> a) => AlertEvent(
    id: a['id'] as String,
    type: switch (a['type']) {
      'sos' => AlertType.sos,
      'zone_exit' => AlertType.zoneExit,
      'zone_enter' => AlertType.zoneEnter,
      'low_battery' => AlertType.lowBattery,
      'checkin' => AlertType.checkin,
      'pickup' => AlertType.pickup,
      'unpaired' => AlertType.removed,
      _ => AlertType.paired,
    },
    title: a['title'] as String,
    message: a['message'] as String,
    time: DateTime.parse(a['created_at'] as String).toLocal(),
    isRead: a['read'] as bool? ?? false,
  );

  static int _age(DateTime birth, DateTime now) {
    var a = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      a--;
    }
    return a;
  }
}

/// Разбивает трек на отрезки «в зоне» / «в пути». Последний отрезок продолжается сейчас.
@visibleForTesting
List<Visit> buildVisits(
  List<TrackPoint> route,
  List<SafeZone> zones,
  SafeZone? currentZone,
) {
  const d = Distance();
  SafeZone? zoneAt(LatLng p) {
    for (final z in zones) {
      if (d.as(LengthUnit.Meter, z.center, p) <= z.radius) return z;
    }
    return null;
  }

  if (route.isEmpty) return const [];
  final groups = <({SafeZone? zone, List<TrackPoint> points})>[];
  for (final p in route) {
    final z = zoneAt(p.position);
    if (groups.isNotEmpty && groups.last.zone?.id == z?.id) {
      groups.last.points.add(p);
    } else {
      groups.add((zone: z, points: [p]));
    }
  }

  final visits = <Visit>[];
  for (var i = 0; i < groups.length; i++) {
    final g = groups[i];
    final isLast = i == groups.length - 1;
    final end = isLast ? null : groups[i + 1].points.first.time;
    if (g.zone != null) {
      visits.add(
        Visit(
          title: g.zone!.name,
          zone: g.zone,
          start: g.points.first.time,
          end: end,
        ),
      );
    } else {
      var dist = 0.0;
      for (var k = 1; k < g.points.length; k++) {
        dist += d.as(
          LengthUnit.Meter,
          g.points[k - 1].position,
          g.points[k].position,
        );
      }
      visits.add(
        Visit(
          title: isLast ? 'Вне безопасных зон' : 'В пути',
          start: g.points.first.time,
          end: end,
          isMoving: !isLast,
          distance: isLast ? null : dist,
        ),
      );
    }
  }
  return visits;
}
