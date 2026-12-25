import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';

/// 獨立管理全域搜尋停用來源黑名單，徹底與 `features/settings` 解耦。
///
/// 採黑名單設計：狀態為「已停用的 providerId 集合」，空集合代表全部預設來源皆啟用，
/// 未來新增漫畫來源時不需資料遷移即自動納入全域搜尋。
class SearchSourcePreferenceNotifier extends Notifier<Set<String>> {
  static const String storageKey = 'disabledGlobalSearchProviderIds';

  late ILocalStorage<dynamic> _settingsBox;

  @override
  Set<String> build() {
    _settingsBox = ref.watch(settingsBoxProvider);
    final raw = _settingsBox.get(storageKey);
    if (raw is List) {
      return Set<String>.unmodifiable(raw.whereType<String>());
    }
    return const {};
  }

  Future<void> toggle(String providerId) async {
    final next = Set<String>.from(state);
    if (!next.remove(providerId)) {
      next.add(providerId);
    }
    await setDisabled(next);
  }

  Future<void> setDisabled(Set<String> disabledIds) async {
    final immutable = Set<String>.unmodifiable(disabledIds);
    await _settingsBox.put(storageKey, immutable.toList(growable: false));
    state = immutable;
  }

  Future<void> reset() async {
    if (state.isEmpty) return;
    await setDisabled(const {});
  }
}

final searchSourcePreferenceProvider =
    NotifierProvider<SearchSourcePreferenceNotifier, Set<String>>(
  SearchSourcePreferenceNotifier.new,
);
