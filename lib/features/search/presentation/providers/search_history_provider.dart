import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/features/search/data/repositories/search_history_repository.dart';

class SearchHistoryNotifier extends Notifier<List<String>> {
  @override
  List<String> build() {
    return ref.watch(searchHistoryRepositoryProvider).getAll();
  }

  Future<void> record(String keyword) async {
    state = await ref.read(searchHistoryRepositoryProvider).record(keyword);
  }

  Future<void> remove(String keyword) async {
    state = await ref.read(searchHistoryRepositoryProvider).remove(keyword);
  }

  Future<void> clear() async {
    state = await ref.read(searchHistoryRepositoryProvider).clear();
  }
}

final searchHistoryProvider =
    NotifierProvider<SearchHistoryNotifier, List<String>>(
  SearchHistoryNotifier.new,
);
