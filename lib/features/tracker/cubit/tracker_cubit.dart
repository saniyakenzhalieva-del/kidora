import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/tracker_models.dart';
import '../data/tracker_repository.dart';

class TrackerCubit extends Cubit<TrackerSnapshot> {
  TrackerCubit(this._repository) : super(_repository.current) {
    _sub = _repository.watch().listen(emit);
  }

  final TrackerRepository _repository;
  late final StreamSubscription<TrackerSnapshot> _sub;

  Future<void> requestLocation() => _repository.requestLocation();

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
