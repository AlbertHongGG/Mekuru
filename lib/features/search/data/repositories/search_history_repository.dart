import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/search/search_query.dart';

/// 輕量全域搜尋歷史紀錄儲存庫（複用現有 `settingsBox`）。
class SearchHistoryRepository {
  static const String storageKey = 'globalSearchHistory';
  final ILocalStorage<dynamic> _settingsBox;
  final int maxEntries;

  SearchHistoryRepository(
    this._settingsBox, {
    this.maxEntries = 20,
  });

  List<String> getAll() {
    final raw = _settingsBox.get(storageKey);
    if (raw is List) {
      return List<String>.unmodifiable(raw.whereType<String>());
    }
    return const [];
  }

  /// 新增搜尋詞（正規化、去重、置頂並維持上限）。
  Future<List<String>> record(String rawKeyword) async {
    final normalized = SearchQuery.normalize(rawKeyword);
    if (normalized.isEmpty) return getAll();

    final current = List<String>.from(getAll());
    current.removeWhere((item) => item == normalized);
    current.insert(0, normalized);

    if (current.length > maxEntries) {
      current.removeRange(maxEntries, current.length);
    }

    await _settingsBox.put(storageKey, current);
    return List<String>.unmodifiable(current);
  }

  Future<List<String>> remove(String keyword) async {
    final current = List<String>.from(getAll())..remove(keyword);
    await _settingsBox.put(storageKey, current);
    return List<String>.unmodifiable(current);
  }

  Future<List<String>> clear() async {
    await _settingsBox.put(storageKey, <String>[]);
    return const [];
  }
}

final searchHistoryRepositoryProvider = Provider<SearchHistoryRepository>((ref) {
  return SearchHistoryRepository(ref.watch(settingsBoxProvider));
});
