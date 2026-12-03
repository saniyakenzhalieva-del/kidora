import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../data/auth_repository.dart';

enum SessionStatus { unknown, unauthenticated, parent, child, demo, failure }

class SessionState extends Equatable {
  const SessionState._(
    this.status, {
    this.parent,
    this.child,
    this.message,
    this.expired = false,
  });

  const SessionState.unknown() : this._(SessionStatus.unknown);
  const SessionState.unauthenticated({bool expired = false})
    : this._(SessionStatus.unauthenticated, expired: expired);
  const SessionState.parent(ParentUser user)
    : this._(SessionStatus.parent, parent: user);
  const SessionState.child(DeviceChild child)
    : this._(SessionStatus.child, child: child);
  const SessionState.demo() : this._(SessionStatus.demo);
  const SessionState.failure(String message)
    : this._(SessionStatus.failure, message: message);

  final SessionStatus status;
  final ParentUser? parent;
  final DeviceChild? child;
  final String? message;

  /// Сессия истекла сама (а не пользователь вышел) — показать подсказку.
  final bool expired;

  @override
  List<Object?> get props => [status, parent, child, message, expired];
}

/// Кто сейчас пользуется приложением: родитель, устройство ребёнка или демо.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit(this._auth, ApiClient api)
    : super(const SessionState.unknown()) {
    api.onSessionExpired = () {
      if (!isClosed && state.status != SessionStatus.unauthenticated) {
        emit(const SessionState.unauthenticated(expired: true));
      }
    };
  }

  final AuthRepository _auth;

  Future<void> restore() async {
    emit(const SessionState.unknown());
    final tokens = await _auth.currentTokens();
    if (tokens == null) return emit(const SessionState.unauthenticated());
    try {
      switch (tokens.role) {
        case SessionRole.parent:
          emit(SessionState.parent(await _auth.me()));
        case SessionRole.child:
          emit(SessionState.child(await _auth.deviceMe()));
      }
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _auth.logout();
        return emit(const SessionState.unauthenticated(expired: true));
      }
      emit(SessionState.failure(e.message));
    }
  }

  void signedInAsParent(ParentUser user) => emit(SessionState.parent(user));

  void pairedAsChild(DeviceChild child) => emit(SessionState.child(child));

  void startDemo() => emit(const SessionState.demo());

  Future<void> logout() async {
    if (state.status != SessionStatus.demo) await _auth.logout();
    emit(const SessionState.unauthenticated());
  }
}
