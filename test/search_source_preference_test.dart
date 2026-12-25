import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/features/search/presentation/providers/search_source_preference_provider.dart';

class _MemBox implements ILocalStorage<dynamic> {
  final Map<String, dynamic> _data = {};
  @override
  dynamic get(String id) => _data[id];
  @override
  List<dynamic> getAll() => _data.values.toList();
  @override
  List<String> get keys => _data.keys.toList();
  @override
  Future<void> put(String id, dynamic item) async => _data[id] = item;
  @override
  Future<void> delete(String id) async => _data.remove(id);
  @override
  Future<void> deleteAll(List<String> ids) async {
    for (final id in ids) {
      _data.remove(id);
    }
  }

  @override
  Future<void> clear() async => _data.clear();
  @override
  Stream<dynamic> watch(String id) => const Stream.empty();
  @override
  Stream<void> watchAll() => const Stream.empty();
}

void main() {
  group('SearchSourcePreferenceNotifier', () {
    test('persists disabled blacklist, toggles providers, and resets to empty',
        () async {
      final box = _MemBox();
      final container = ProviderContainer(
        overrides: [settingsBoxProvider.overrideWithValue(box)],
      );
      addTearDown(container.dispose);

      expect(container.read(searchSourcePreferenceProvider), isEmpty);

      final notifier = container.read(searchSourcePreferenceProvider.notifier);
      await notifier.toggle('guazi');
      expect(container.read(searchSourcePreferenceProvider), {'guazi'});
      expect(
        box.get(SearchSourcePreferenceNotifier.storageKey),
        ['guazi'],
      );

      await notifier.toggle('webtoon');
      expect(
        container.read(searchSourcePreferenceProvider),
        {'guazi', 'webtoon'},
      );

      // Toggling again re-enables provider
      await notifier.toggle('guazi');
      expect(container.read(searchSourcePreferenceProvider), {'webtoon'});

      await notifier.reset();
      expect(container.read(searchSourcePreferenceProvider), isEmpty);
      expect(box.get(SearchSourcePreferenceNotifier.storageKey), isEmpty);
    });

    test('hydrates previously saved disabled providers on startup', () async {
      final box = _MemBox();
      await box.put(
        SearchSourcePreferenceNotifier.storageKey,
        ['local', 'guazi'],
      );

      final container = ProviderContainer(
        overrides: [settingsBoxProvider.overrideWithValue(box)],
      );
      addTearDown(container.dispose);

      expect(
        container.read(searchSourcePreferenceProvider),
        {'local', 'guazi'},
      );
    });
  });
}
