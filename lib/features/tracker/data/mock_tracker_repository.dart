import 'dart:async';
import 'dart:math';

import 'package:latlong2/latlong.dart';

import 'models/tracker_models.dart';
import 'tracker_repository.dart';

/// Симулятор GPS-кулона: генерирует историю дня относительно текущего времени
/// и каждые [tick] присылает новые координаты, температуру и пульс.
class MockTrackerRepository implements TrackerRepository {
  MockTrackerRepository({this.tick = const Duration(seconds: 3), int seed = 7})
    : _rnd = Random(seed) {
    _snapshot = _buildInitial(DateTime.now());
    _timer = Timer.periodic(tick, (_) => _onTick());
  }

  final Duration tick;
  final Random _rnd;
  final _controller = StreamController<TrackerSnapshot>.broadcast();
  final _distance = const Distance();
  late TrackerSnapshot _snapshot;
  Timer? _timer;

  int _tickCount = 0;
  int _alertSeq = 100;
  bool _feverMode = false;
  bool _leavingZone = false;
  bool _feverAlerted = false;

  static const _child = ChildProfile(
    name: 'Айлин',
    age: 5,
    group: 'Детский сад «Балапан», группа «Күншуақ»',
    deviceName: 'Кулон BalaTag',
    deviceId: 'BT-2048-KZ',
  );

  static final _home = SafeZone(
    id: 'home',
    name: 'Дом',
    kind: ZoneKind.home,
    center: const LatLng(43.2330, 76.8860),
    radius: 70,
  );
  static final _school = SafeZone(
    id: 'school',
    name: 'Детский сад «Балапан»',
    kind: ZoneKind.school,
    center: const LatLng(43.2381, 76.8968),
    radius: 90,
  );
  static final _park = SafeZone(
    id: 'park',
    name: 'Парк «Арай»',
    kind: ZoneKind.park,
    center: const LatLng(43.2415, 76.9062),
    radius: 140,
  );
  static final _grandma = SafeZone(
    id: 'grandma',
    name: 'У бабушки',
    kind: ZoneKind.family,
    center: const LatLng(43.2288, 76.9012),
    radius: 60,
  );

  static final _zones = [_home, _school, _park, _grandma];

  @override
  TrackerSnapshot get current => _snapshot;

  @override
  bool get isDemo => true;

  @override
  Future<void> addZone({
    required String name,
    required ZoneKind kind,
    required LatLng center,
    required double radius,
  }) async {
    final s = _snapshot;
    final zone = SafeZone(
      id: 'z${_alertSeq++}',
      name: name,
      kind: kind,
      center: center,
      radius: radius,
    );
    _emit(
      TrackerSnapshot(
        child: s.child,
        device: s.device,
        vitals: s.vitals,
        position: s.position,
        accuracy: s.accuracy,
        currentZone: s.currentZone,
        zones: [...s.zones, zone],
        route: s.route,
        visits: s.visits,
        vitalsHistory: s.vitalsHistory,
        alerts: s.alerts,
        updatedAt: DateTime.now(),
        sosActive: s.sosActive,
      ),
    );
  }

  @override
  Stream<TrackerSnapshot> watch() => _controller.stream;

  @override
  Future<void> requestLocation() async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    _onTick(precise: true);
  }

  @override
  Future<void> ringDevice() =>
      Future<void>.delayed(const Duration(milliseconds: 900));

  @override
  void resolveSos() {
    _emit(_copy(sosActive: false));
  }

  @override
  void markAlertsRead() {
    _emit(
      _copy(
        alerts: [for (final a in _snapshot.alerts) a.isRead ? a : a.read()],
      ),
    );
  }

  @override
  void runScenario(DemoScenario scenario) {
    final now = DateTime.now();
    switch (scenario) {
      case DemoScenario.sos:
        _emit(
          _copy(
            sosActive: true,
            alerts: [
              _alert(
                AlertType.sos,
                'SOS от ${_child.name}',
                'Нажата тревожная кнопка на кулоне. Место: ${_snapshot.placeLabel}.',
                now,
              ),
              ..._snapshot.alerts,
            ],
          ),
        );
      case DemoScenario.fever:
        _feverMode = true;
      case DemoScenario.leaveZone:
        _leavingZone = true;
      case DemoScenario.lowBattery:
        _emit(
          _copy(
            device: _snapshot.device.copyWith(battery: 12),
            alerts: [
              _alert(
                AlertType.lowBattery,
                'Низкий заряд кулона',
                'Осталось 12%. Хватит примерно на 3 часа работы.',
                now,
              ),
              ..._snapshot.alerts,
            ],
          ),
        );
      case DemoScenario.reset:
        _feverMode = false;
        _leavingZone = false;
        _feverAlerted = false;
        _snapshot = _buildInitial(now);
        _emit(_snapshot);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.close();
  }

  // ---------------------------------------------------------------------------
  // Live-симуляция

  void _onTick({bool precise = false}) {
    _tickCount++;
    final now = DateTime.now();
    final s = _snapshot;

    // Позиция
    final LatLng next;
    if (_leavingZone) {
      // Уходит на северо-восток, ~12 м за тик.
      next = LatLng(
        s.position.latitude + 0.00008,
        s.position.longitude + 0.00011,
      );
    } else {
      final anchor = s.currentZone?.center ?? s.position;
      final jitter = LatLng(
        s.position.latitude + (_rnd.nextDouble() - 0.5) * 0.00012,
        s.position.longitude + (_rnd.nextDouble() - 0.5) * 0.00016,
      );
      final r = s.currentZone?.radius ?? 1e9;
      next = _distance.as(LengthUnit.Meter, anchor, jitter) < r * 0.6
          ? jitter
          : s.position;
    }

    final zone = _zoneAt(next);
    final alerts = [...s.alerts];
    var visits = s.visits;
    if (zone?.id != s.currentZone?.id) {
      visits = _switchVisit(visits, zone, now);
      if (zone == null && s.currentZone != null) {
        alerts.insert(
          0,
          _alert(
            AlertType.zoneExit,
            '${_child.name} покинула зону',
            'Вышла из зоны «${s.currentZone!.name}» и движется на северо-восток.',
            now,
          ),
        );
      } else if (zone != null) {
        alerts.insert(
          0,
          _alert(
            AlertType.zoneEnter,
            'Пришла: ${zone.name}',
            'Кулон в безопасной зоне.',
            now,
          ),
        );
      }
    }

    // Показатели
    final target = _feverMode ? 38.4 : 36.6;
    var temp =
        s.vitals.temperature +
        (target - s.vitals.temperature) * (_feverMode ? 0.18 : 0.1);
    temp += (_rnd.nextDouble() - 0.5) * 0.06;
    final moving = _leavingZone || _rnd.nextDouble() > 0.35;
    final activity = _leavingZone
        ? ActivityLevel.run
        : (moving ? ActivityLevel.walk : ActivityLevel.rest);
    final baseHr = switch (activity) {
      ActivityLevel.rest => 84,
      ActivityLevel.walk => 102,
      ActivityLevel.run => 124,
    };
    final hr = baseHr + (_feverMode ? 14 : 0) + _rnd.nextInt(8) - 4;
    final steps = s.vitals.steps + (moving ? 6 + _rnd.nextInt(12) : 0);

    if (temp >= 37.5 && !_feverAlerted) {
      _feverAlerted = true;
      alerts.insert(
        0,
        _alert(
          AlertType.fever,
          'Повышенная температура',
          'У ${_child.name} ${temp.toStringAsFixed(1).replaceAll('.', ',')}°. Рекомендуем связаться с воспитателем.',
          now,
        ),
      );
    }

    var history = s.vitalsHistory;
    if (now.difference(history.last.time) >= const Duration(minutes: 15)) {
      history = [
        ...history,
        VitalsSample(time: now, temperature: temp, heartRate: hr),
      ];
    }

    var battery = s.device.battery;
    if (_tickCount % 25 == 0 && battery > 5) battery--;

    _emit(
      TrackerSnapshot(
        child: s.child,
        device: s.device.copyWith(
          battery: battery,
          lastSync: now,
          signal: 3 + _rnd.nextInt(2),
        ),
        vitals: Vitals(
          temperature: temp,
          heartRate: hr,
          steps: steps,
          activity: activity,
        ),
        position: next,
        accuracy: precise ? 4 : 8 + _rnd.nextInt(10).toDouble(),
        currentZone: zone,
        zones: s.zones,
        route: [...s.route, TrackPoint(now, next)],
        visits: visits,
        vitalsHistory: history,
        alerts: alerts,
        updatedAt: now,
        sosActive: s.sosActive,
      ),
    );
  }

  List<Visit> _switchVisit(List<Visit> visits, SafeZone? zone, DateTime now) {
    final last = visits.last;
    final closed = Visit(
      title: last.title,
      start: last.start,
      end: now,
      zone: last.zone,
      isMoving: last.isMoving,
      distance: last.distance,
    );
    return [
      ...visits.sublist(0, visits.length - 1),
      closed,
      Visit(title: zone?.name ?? 'Вне безопасных зон', start: now, zone: zone),
    ];
  }

  SafeZone? _zoneAt(LatLng p) {
    for (final z in _snapshot.zones) {
      if (_distance.as(LengthUnit.Meter, z.center, p) <= z.radius) return z;
    }
    return null;
  }

  AlertEvent _alert(
    AlertType type,
    String title,
    String message,
    DateTime time, {
    bool read = false,
  }) => AlertEvent(
    id: 'a${_alertSeq++}',
    type: type,
    title: title,
    message: message,
    time: time,
    isRead: read,
  );

  void _emit(TrackerSnapshot s) {
    _snapshot = s;
    if (!_controller.isClosed) _controller.add(s);
  }

  TrackerSnapshot _copy({
    DeviceStatus? device,
    List<AlertEvent>? alerts,
    bool? sosActive,
  }) {
    final s = _snapshot;
    return TrackerSnapshot(
      child: s.child,
      device: device ?? s.device,
      vitals: s.vitals,
      position: s.position,
      accuracy: s.accuracy,
      currentZone: s.currentZone,
      zones: s.zones,
      route: s.route,
      visits: s.visits,
      vitalsHistory: s.vitalsHistory,
      alerts: alerts ?? s.alerts,
      updatedAt: DateTime.now(),
      sosActive: sosActive ?? s.sosActive,
    );
  }

  // ---------------------------------------------------------------------------
  // История дня

  TrackerSnapshot _buildInitial(DateTime now) {
    DateTime ago(int minutes) => now.subtract(Duration(minutes: minutes));

    final leaveHome = ago(560);
    final atSchool = ago(545);
    final leaveSchool = ago(70);
    final atPark = ago(50);

    final toSchoolPath = [
      _home.center,
      const LatLng(43.2345, 76.8862),
      const LatLng(43.2352, 76.8930),
      const LatLng(43.2374, 76.8935),
      _school.center,
    ];
    final toParkPath = [
      _school.center,
      const LatLng(43.2392, 76.8990),
      const LatLng(43.2396, 76.9040),
      const LatLng(43.2410, 76.9046),
      _park.center,
    ];

    final route = <TrackPoint>[
      ..._cluster(_home.center, ago(600), leaveHome, 15),
      ..._path(toSchoolPath, leaveHome, atSchool, 14),
      ..._cluster(_school.center, atSchool, leaveSchool, 35, spread: 0.0003),
      ..._path(toParkPath, leaveSchool, atPark, 14),
      ..._cluster(_park.center, atPark, now, 16, spread: 0.0007),
    ];

    final visits = [
      Visit(title: _home.name, zone: _home, start: ago(600), end: leaveHome),
      Visit(
        title: 'Дорога в детский сад',
        start: leaveHome,
        end: atSchool,
        isMoving: true,
        distance: _pathLength(toSchoolPath),
      ),
      Visit(
        title: _school.name,
        zone: _school,
        start: atSchool,
        end: leaveSchool,
      ),
      Visit(
        title: 'Прогулка с мамой',
        start: leaveSchool,
        end: atPark,
        isMoving: true,
        distance: _pathLength(toParkPath),
      ),
      Visit(title: _park.name, zone: _park, start: atPark),
    ];

    final history = <VitalsSample>[];
    for (var m = 600; m >= 0; m -= 15) {
      final t = ago(m);
      final napping = m <= 330 && m >= 210; // тихий час в саду
      final walking = (m <= 560 && m >= 545) || m <= 70;
      final temp =
          36.45 +
          0.15 * sin(m / 90) +
          (walking ? 0.12 : 0) -
          (napping ? 0.1 : 0) +
          (_rnd.nextDouble() - 0.5) * 0.08;
      final hr = (napping ? 74 : (walking ? 106 : 92)) + _rnd.nextInt(8) - 4;
      history.add(VitalsSample(time: t, temperature: temp, heartRate: hr));
    }

    final position = route.last.position;
    return TrackerSnapshot(
      child: _child,
      device: DeviceStatus(battery: 68, signal: 4, isWorn: true, lastSync: now),
      vitals: const Vitals(
        temperature: 36.6,
        heartRate: 98,
        steps: 7840,
        activity: ActivityLevel.walk,
      ),
      position: position,
      accuracy: 9,
      currentZone: _park,
      zones: _zones,
      route: route,
      visits: visits,
      vitalsHistory: history,
      alerts: [
        _alert(
          AlertType.zoneEnter,
          'Пришла: ${_park.name}',
          'Кулон в безопасной зоне.',
          atPark,
        ),
        _alert(
          AlertType.zoneExit,
          'Ушла из детского сада',
          'Покинула зону «${_school.name}» вместе с мамой.',
          leaveSchool,
          read: true,
        ),
        _alert(
          AlertType.zoneEnter,
          'Пришла: ${_school.name}',
          'Кулон в безопасной зоне.',
          atSchool,
          read: true,
        ),
      ],
      updatedAt: now,
    );
  }

  List<TrackPoint> _cluster(
    LatLng c,
    DateTime from,
    DateTime to,
    int n, {
    double spread = 0.00015,
  }) {
    final step = to.difference(from) ~/ max(n, 1);
    return [
      for (var i = 0; i < n; i++)
        TrackPoint(
          from.add(step * i),
          LatLng(
            c.latitude + (_rnd.nextDouble() - 0.5) * spread,
            c.longitude + (_rnd.nextDouble() - 0.5) * spread * 1.3,
          ),
        ),
    ];
  }

  List<TrackPoint> _path(
    List<LatLng> wps,
    DateTime from,
    DateTime to,
    int perSegment,
  ) {
    final total = (wps.length - 1) * perSegment;
    final step = to.difference(from) ~/ total;
    final pts = <TrackPoint>[];
    var k = 0;
    for (var s = 0; s < wps.length - 1; s++) {
      final a = wps[s];
      final b = wps[s + 1];
      for (var i = 0; i < perSegment; i++) {
        final f = i / perSegment;
        pts.add(
          TrackPoint(
            from.add(step * k++),
            LatLng(
              a.latitude +
                  (b.latitude - a.latitude) * f +
                  (_rnd.nextDouble() - 0.5) * 0.00003,
              a.longitude +
                  (b.longitude - a.longitude) * f +
                  (_rnd.nextDouble() - 0.5) * 0.00003,
            ),
          ),
        );
      }
    }
    return pts;
  }

  double _pathLength(List<LatLng> wps) {
    var d = 0.0;
    for (var i = 1; i < wps.length; i++) {
      d += _distance.as(LengthUnit.Meter, wps[i - 1], wps[i]);
    }
    return d;
  }
}
