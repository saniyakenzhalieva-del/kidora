import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/network/api_client.dart';
import '../../tracker/data/models/tracker_models.dart' show ZoneKind;

enum LocationAccess { unknown, granted, serviceDisabled, denied, deniedForever }

/// Отправляет реальные координаты телефона ребёнка на бэкенд.
///
/// Точки копятся в буфере (на случай пропадания сети) и уходят пачкой
/// раз в [flushEvery]. Даже без движения раз в [heartbeatEvery] берётся
/// свежая точка, чтобы родитель видел, что устройство на связи.
///
/// MVP: работает, пока приложение открыто. Фоновая отправка — следующий шаг.
class LocationReporter {
  LocationReporter(
    this._api, {
    this.flushEvery = const Duration(seconds: 15),
    this.heartbeatEvery = const Duration(seconds: 60),
  });

  final ApiClient _api;
  final Duration flushEvery;
  final Duration heartbeatEvery;
  final _battery = Battery();
  final _buffer = <Map<String, dynamic>>[];
  final _status = StreamController<ReporterStatus>.broadcast();

  StreamSubscription<Position>? _positions;
  Timer? _flushTimer;
  Timer? _heartbeat;
  Position? _last;
  ReporterStatus _current = const ReporterStatus();

  static const _maxBuffer = 500;

  Stream<ReporterStatus> get status => _status.stream;
  ReporterStatus get current => _current;

  /// Проверяет/запрашивает доступ к геолокации.
  Future<LocationAccess> ensureAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    return switch (p) {
      LocationPermission.always ||
      LocationPermission.whileInUse => LocationAccess.granted,
      LocationPermission.deniedForever => LocationAccess.deniedForever,
      _ => LocationAccess.denied,
    };
  }

  Future<LocationAccess> start() async {
    final access = await ensureAccess();
    _emit(_current.copyWith(access: access));
    if (access != LocationAccess.granted) return access;

    await _positions?.cancel();
    _positions = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
      ),
    ).listen(_onPosition, onError: (Object e) => debugPrint('Kidora GPS: $e'));

    _flushTimer ??= Timer.periodic(flushEvery, (_) => flush());
    _heartbeat ??= Timer.periodic(heartbeatEvery, (_) => _ping());
    await _ping();
    return access;
  }

  Future<void> _ping() async {
    try {
      _onPosition(
        await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        ),
      );
      await flush();
    } on Exception catch (e) {
      debugPrint('Kidora GPS ping: $e');
    }
  }

  void _onPosition(Position p) {
    _last = p;
    _buffer.add({
      'lat': p.latitude,
      'lng': p.longitude,
      'accuracy_m': p.accuracy,
      'recorded_at': p.timestamp.toUtc().toIso8601String(),
    });
    if (_buffer.length > _maxBuffer) {
      _buffer.removeRange(0, _buffer.length - _maxBuffer);
    }
    _emit(_current.copyWith(pending: _buffer.length));
  }

  Future<void> flush() async {
    if (_buffer.isEmpty) return;
    final batch = List<Map<String, dynamic>>.of(_buffer);
    try {
      final level = await _battery.batteryLevel;
      batch.last['battery'] = level.clamp(0, 100);
    } on Exception {
      // Уровень заряда недоступен (симулятор, веб) — отправим без него.
    }
    try {
      await _api.post('/v1/device/locations', body: {'points': batch});
      _buffer.removeRange(0, batch.length.clamp(0, _buffer.length));
      _emit(
        _current.copyWith(
          lastSentAt: DateTime.now(),
          pending: _buffer.length,
          clearError: true,
        ),
      );
    } on ApiException catch (e) {
      _emit(_current.copyWith(error: e.message, pending: _buffer.length));
    }
  }

  /// Быстрое сообщение родителям: ok | arrived | late | pickup.
  Future<void> checkin(String kind) async {
    final p = _last;
    await _api.post(
      '/v1/device/checkin',
      body: {
        'kind': kind,
        if (p != null) ...{'lat': p.latitude, 'lng': p.longitude},
      },
    );
  }

  /// Места ребёнка, текущая зона и номер родителя для звонка.
  Future<ChildHome> home() async =>
      ChildHome.fromJson(await _api.get('/v1/device/home'));

  /// SOS с последней известной точкой.
  Future<void> sos() async {
    final p = _last ?? await Geolocator.getLastKnownPosition();
    await _api.post(
      '/v1/device/sos',
      body: {
        if (p != null) ...{'lat': p.latitude, 'lng': p.longitude},
      },
    );
  }

  void _emit(ReporterStatus s) {
    _current = s;
    if (!_status.isClosed) _status.add(s);
  }

  Future<void> stop() async {
    await _positions?.cancel();
    _positions = null;
    _flushTimer?.cancel();
    _heartbeat?.cancel();
    _flushTimer = _heartbeat = null;
  }

  Future<void> dispose() async {
    await stop();
    await _status.close();
  }
}

class ReporterStatus {
  const ReporterStatus({
    this.access = LocationAccess.unknown,
    this.lastSentAt,
    this.pending = 0,
    this.error,
  });

  final LocationAccess access;
  final DateTime? lastSentAt;
  final int pending;
  final String? error;

  ReporterStatus copyWith({
    LocationAccess? access,
    DateTime? lastSentAt,
    int? pending,
    String? error,
    bool clearError = false,
  }) => ReporterStatus(
    access: access ?? this.access,
    lastSentAt: lastSentAt ?? this.lastSentAt,
    pending: pending ?? this.pending,
    error: clearError ? null : (error ?? this.error),
  );
}

class ChildPlace {
  const ChildPlace({required this.id, required this.name, required this.kind});

  final String id;
  final String name;
  final ZoneKind kind;
}

class ChildHome {
  const ChildHome({
    this.zones = const [],
    this.currentZoneId,
    this.parentName = '',
    this.parentPhone,
  });

  factory ChildHome.fromJson(Map<String, dynamic> j) => ChildHome(
    zones: [
      for (final z in (j['zones'] as List? ?? const []).cast<Map>())
        ChildPlace(
          id: z['id'] as String,
          name: z['name'] as String,
          kind:
              ZoneKind.values.where((k) => k.name == z['kind']).firstOrNull ??
              ZoneKind.other,
        ),
    ],
    currentZoneId: j['current_zone_id'] as String?,
    parentName: (j['parent'] as Map?)?['name'] as String? ?? '',
    parentPhone: (j['parent'] as Map?)?['phone'] as String?,
  );

  final List<ChildPlace> zones;
  final String? currentZoneId;
  final String parentName;
  final String? parentPhone;
}
