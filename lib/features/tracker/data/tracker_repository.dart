import 'package:latlong2/latlong.dart';

import 'models/tracker_models.dart';

/// Демо-сценарии, которые можно запустить с мок-кулона.
enum DemoScenario { sos, fever, leaveZone, lowBattery, reset }

/// Контракт источника данных кулона. Сейчас — [MockTrackerRepository];
/// позже его заменит реализация поверх API/WebSocket бэкенда.
abstract interface class TrackerRepository {
  TrackerSnapshot get current;

  /// true — симулятор: доступны демо-сценарии и звуковой сигнал.
  bool get isDemo;

  Stream<TrackerSnapshot> watch();

  /// Запросить у кулона внеочередную точку (точнее, чем фоновая).
  Future<void> requestLocation();

  /// Подать звуковой сигнал на кулоне, чтобы его найти.
  Future<void> ringDevice();

  void resolveSos();

  void markAlertsRead();

  void runScenario(DemoScenario scenario);

  Future<void> addZone({
    required String name,
    required ZoneKind kind,
    required LatLng center,
    required double radius,
  });

  void dispose();
}
