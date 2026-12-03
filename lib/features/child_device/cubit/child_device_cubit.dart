import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/network/api_client.dart';
import '../data/location_reporter.dart';

class ChildDeviceState extends Equatable {
  const ChildDeviceState({
    this.access = LocationAccess.unknown,
    this.lastSentAt,
    this.error,
    this.sosSending = false,
    this.sosSentAt,
    this.sosError,
  });

  final LocationAccess access;
  final DateTime? lastSentAt;
  final String? error;
  final bool sosSending;
  final DateTime? sosSentAt;
  final String? sosError;

  ChildDeviceState copyWith({
    LocationAccess? access,
    DateTime? lastSentAt,
    String? error,
    bool clearError = false,
    bool? sosSending,
    DateTime? sosSentAt,
    String? sosError,
    bool clearSosError = false,
  }) => ChildDeviceState(
    access: access ?? this.access,
    lastSentAt: lastSentAt ?? this.lastSentAt,
    error: clearError ? null : (error ?? this.error),
    sosSending: sosSending ?? this.sosSending,
    sosSentAt: sosSentAt ?? this.sosSentAt,
    sosError: clearSosError ? null : (sosError ?? this.sosError),
  );

  @override
  List<Object?> get props => [
    access,
    lastSentAt,
    error,
    sosSending,
    sosSentAt,
    sosError,
  ];
}

class ChildDeviceCubit extends Cubit<ChildDeviceState> {
  ChildDeviceCubit(this._reporter) : super(const ChildDeviceState()) {
    _sub = _reporter.status.listen(
      (s) => emit(
        state.copyWith(
          access: s.access,
          lastSentAt: s.lastSentAt,
          error: s.error,
          clearError: s.error == null,
        ),
      ),
    );
  }

  final LocationReporter _reporter;
  late final StreamSubscription<ReporterStatus> _sub;

  Future<void> start() async {
    final access = await _reporter.start();
    emit(state.copyWith(access: access));
  }

  Future<void> openSettings() async {
    if (state.access == LocationAccess.serviceDisabled) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }

  Future<void> sendSos() async {
    emit(state.copyWith(sosSending: true, clearSosError: true));
    try {
      await _reporter.sos();
      emit(state.copyWith(sosSending: false, sosSentAt: DateTime.now()));
    } on ApiException catch (e) {
      emit(state.copyWith(sosSending: false, sosError: e.message));
    }
  }

  @override
  Future<void> close() async {
    await _sub.cancel();
    await _reporter.dispose();
    return super.close();
  }
}
