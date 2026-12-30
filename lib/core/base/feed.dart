import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../result.dart';

enum Phase { initial, loading, success, failure }

class BaseState<T> extends Equatable {
  final Phase phase;
  final T? data;
  final String? error;
  const BaseState(this.phase, {this.data, this.error});
  @override
  List<Object?> get props => [phase, data, error];
}

class PaginatedState<T> extends BaseState<List<T>> {
  final bool more;
  const PaginatedState(
    super.phase, {
    super.data,
    super.error,
    this.more = false,
  });
  @override
  List<Object?> get props => [...super.props, more];
}

abstract class BasePaginationCubit<T> extends Cubit<PaginatedState<T>> {
  BasePaginationCubit() : super(PaginatedState<T>(Phase.initial));
  int limit = 20;
  StreamSubscription<Result<List<T>>>? subscription;
  Stream<Result<List<T>>> watch(int count);
  void load({bool next = false}) {
    if (next && !state.more) return;
    limit = next ? limit + 20 : 20;
    subscription?.cancel();
    emit(PaginatedState(Phase.loading, data: next ? state.data : null));
    subscription = watch(limit + 1).listen(
      (r) {
        switch (r) {
          case Success<List<T>>(:final value):
            emit(
              PaginatedState(
                Phase.success,
                data: List.unmodifiable(value.take(limit)),
                more: value.length > limit,
              ),
            );
          case Err<List<T>>(:final failure):
            emit(PaginatedState(Phase.failure, error: failure.message));
        }
      },
      onError: (Object e) => emit(
        PaginatedState(Phase.failure, error: 'Нет связи. Повторите попытку.'),
      ),
    );
  }

  @override
  Future<void> close() async {
    await subscription?.cancel();
    await super.close();
  }
}
