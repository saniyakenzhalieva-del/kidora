import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';

import '../data/models/tracker_models.dart';
import '../data/tracker_repository.dart';

class TrackerCubit extends Cubit<TrackerSnapshot> {
  TrackerCubit(this._repository) : super(_repository.current) {
    _sub = _repository.watch().listen(emit);
  }

  final TrackerRepository _repository;
  late final StreamSubscription<TrackerSnapshot> _sub;

  bool get isDemo => _repository.isDemo;

  Future<void> requestLocation() => _repository.requestLocation();

  Future<void> addZone({
    required String name,
    required ZoneKind kind,
    required LatLng center,
    required double radius,
  }) => _repository.addZone(
    name: name,
    kind: kind,
    center: center,
    radius: radius,
  );

  Future<void> ringDevice() => _repository.ringDevice();

  void resolveSos() => _repository.resolveSos();

  void markAlertsRead() => _repository.markAlertsRead();

  void runScenario(DemoScenario scenario) => _repository.runScenario(scenario);

  @override
  Future<void> close() async {
    await _sub.cancel();
    return super.close();
  }
}
