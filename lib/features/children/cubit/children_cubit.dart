import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_client.dart';
import '../data/children_repository.dart';

class ChildrenState extends Equatable {
  const ChildrenState({
    this.children = const [],
    this.loading = true,
    this.error,
  });

  final List<ChildSummary> children;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [children, loading, error];
}

/// Список детей родителя. Пока экран открыт — тихо обновляется раз в 15 сек.
class ChildrenCubit extends Cubit<ChildrenState> {
  ChildrenCubit(this._repo) : super(const ChildrenState()) {
    _timer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => load(silent: true),
    );
  }

  final ChildrenRepository _repo;
  Timer? _timer;

  Future<void> load({bool silent = false}) async {
    if (!silent) emit(ChildrenState(children: state.children, loading: true));
    try {
      final list = await _repo.list();
      if (!isClosed) emit(ChildrenState(children: list, loading: false));
    } on ApiException catch (e) {
      if (!isClosed && !silent) {
        emit(
          ChildrenState(
            children: state.children,
            loading: false,
            error: e.message,
          ),
        );
      }
    }
  }

  /// Создаёт ребёнка; бросает ApiException, чтобы форма показала ошибку.
  Future<ChildSummary> add({
    required String name,
    DateTime? birthDate,
    String phone = '',
  }) async {
    final child = await _repo.create(
      name: name,
      birthDate: birthDate,
      phone: phone,
    );
    emit(ChildrenState(children: [...state.children, child], loading: false));
    return child;
  }

  Future<void> remove(String id) async {
    await _repo.delete(id);
    emit(
      ChildrenState(
        children: state.children.where((c) => c.id != id).toList(),
        loading: false,
      ),
    );
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
