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
    this.places,
    this.checkinSending,
    this.lastCheckin,
    this.lastCheckinAt,
    this.checkinError,
  });

  final LocationAccess access;
  final DateTime? lastSentAt;
  final String? error;
  final bool sosSending;
  final DateTime? sosSentAt;
  final String? sosError;

  /// Места, текущая зона и контакт родителя; null — ещё не загружены.
  final ChildHome? places;

  /// Какое быстрое сообщение сейчас отправляется (ok/arrived/late/pickup).
  final String? checkinSending;
  final String? lastCheckin;
  final DateTime? lastCheckinAt;
  final String? checkinError;

  ChildDeviceState copyWith({
    LocationAccess? access,
    DateTime? lastSentAt,
    String? error,
    bool clearError = false,
    bool? sosSending,
    DateTime? sosSentAt,
    String? sosError,
    bool clearSosError = false,
    ChildHome? places,
    String? checkinSending,
    bool clearCheckinSending = false,
    String? lastCheckin,
    DateTime? lastCheckinAt,
    String? checkinError,
    bool clearCheckinError = false,
  }) => ChildDeviceState(
    access: access ?? this.access,
    lastSentAt: lastSentAt ?? this.lastSentAt,
    error: clearError ? null : (error ?? this.error),
    sosSending: sosSending ?? this.sosSending,
    sosSentAt: sosSentAt ?? this.sosSentAt,
    sosError: clearSosError ? null : (sosError ?? this.sosError),
    places: places ?? this.places,
    checkinSending: clearCheckinSending
        ? null
        : (checkinSending ?? this.checkinSending),
    lastCheckin: lastCheckin ?? this.lastCheckin,
    lastCheckinAt: lastCheckinAt ?? this.lastCheckinAt,
    checkinError: clearCheckinError
        ? null
        : (checkinError ?? this.checkinError),
  );

  @override
  List<Object?> get props => [
    access,
    lastSentAt,
    error,
    sosSending,
    sosSentAt,
    sosError,
    places,
    checkinSending,
    lastCheckin,
    lastCheckinAt,
    checkinError,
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
  Timer? _placesTimer;

  Future<void> start() async {
    final access = await _reporter.start();
    if (isClosed) return;
    emit(state.copyWith(access: access));
    unawaited(loadPlaces());
    // Текущая зона меняется вместе с точками — обновляем раз в 30 сек.
    _placesTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => loadPlaces(),
    );
  }

  Future<void> loadPlaces() async {
    try {
      final p = await _reporter.home();
      if (!isClosed) emit(state.copyWith(places: p));
    } on ApiException {
      // Не критично: покажем при следующем обновлении.
    }
  }

  Future<void> sendCheckin(String kind) async {
    if (state.checkinSending != null) return;
    emit(state.copyWith(checkinSending: kind, clearCheckinError: true));
    try {
      await _reporter.checkin(kind);
      if (isClosed) return;
      emit(
        state.copyWith(
          clearCheckinSending: true,
          lastCheckin: kind,
          lastCheckinAt: DateTime.now(),
        ),
      );
    } on ApiException catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(clearCheckinSending: true, checkinError: e.message),
        );
      }
    }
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
    _placesTimer?.cancel();
    await _sub.cancel();
    await _reporter.dispose();
    return super.close();
  }
}
