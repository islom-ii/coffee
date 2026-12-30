import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/base/feed.dart';
import '../../../core/result.dart';
import '../domain/cafe.dart';

class FeedCubit extends BasePaginationCubit<RowData> {
  final WatchFeed useCase;
  final String source, branch, role;
  FeedCubit(this.useCase, this.source, this.branch, this.role);
  @override
  Stream<Result<List<RowData>>> watch(int count) =>
      useCase(source, branch, role, count);
}

class BasketCubit extends Cubit<List<BasketLine>> {
  BasketCubit() : super(const []);
  void change(RowData dish, List<RowData> options, int delta) {
    final line = BasketLine(dish, List.unmodifiable(options), delta);
    final list = state.toList();
    final i = list.indexWhere((l) => l.key == line.key);
    final n = ((i < 0 ? 0 : list[i].quantity) + delta).clamp(0, 99);
    if (i >= 0) list.removeAt(i);
    if (n > 0) {
      list.insert(i < 0 ? list.length : i, BasketLine(dish, line.options, n));
    }
    emit(List.unmodifiable(list));
  }

  void clear() => emit(const []); 
}