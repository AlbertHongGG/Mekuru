import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/local/models/comic_metadata_entity.dart';
import 'package:mekuru/core/data/local/models/favorite_entity.dart';
import 'package:mekuru/core/data/local/models/history_entity.dart';
import 'package:mekuru/core/search/chinese_conversion_service.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/library/presentation/providers/library_provider.dart';

class _InMemoryBox<T> implements ILocalStorage<T> {
  final Map<String, T> _store = {};

  @override
  T? get(String id) => _store[id];

  @override
  List<T> getAll() => _store.values.toList();

  @override
  List<String> get keys => _store.keys.toList();

  @override
  Future<void> put(String id, T item) async => _store[id] = item;

  @override
  Future<void> delete(String id) async => _store.remove(id);

  @override
  Future<void> deleteAll(List<String> ids) async {
    for (final id in ids) {
      _store.remove(id);
    }
  }

  @override
  Future<void> clear() async => _store.clear();

  @override
  Stream<T?> watch(String id) => const Stream.empty();

  @override
  Stream<void> watchAll() => const Stream.empty();
}

class _ControllableChineseService implements IChineseConversionService {
  final Map<String, String> tradMap;
  final Map<String, String> simpMap;
  Future<String> Function(String text)? customSimp;

  _ControllableChineseService({
    this.tradMap = const {},
    this.simpMap = const {},
    this.customSimp,
  });

  @override
  bool containsChinese(String text) =>
      RegExp(r'[\u3400-\u4DBF\u4E00-\u9FFF]').hasMatch(text);

  @override
  Future<String> toTraditional(String text) async => tradMap[text] ?? text;

  @override
  Future<String> toSimplified(String text) {
    if (customSimp != null) return customSimp!(text);
    return Future.value(simpMap[text] ?? text);
  }
}

void main() {
  Future<ProviderContainer> buildContainer({
    required IChineseConversionService conversionService,
  }) async {
    final metadataBox = _InMemoryBox<ComicMetadataEntity>();
    final favoritesBox = _InMemoryBox<FavoriteEntity>();
    final historyBox = _InMemoryBox<HistoryEntity>();
    final settingsBox = _InMemoryBox<dynamic>();

    final now = DateTime(2025, 5, 1);

    await metadataBox.put(
      'copymg_1',
      ComicMetadataEntity(
        id: 'copymg_1',
        providerId: 'copymg',
        comicId: '1',
        title: '进击的巨人',
        coverUrl: '',
        updatedAt: now,
      ),
    );
    await favoritesBox.put(
      'copymg_1',
      FavoriteEntity(
        comicId: 'copymg_1',
        favoriteAt: now,
      ),
    );

    await metadataBox.put(
      'webtoon_2',
      ComicMetadataEntity(
        id: 'webtoon_2',
        providerId: 'webtoon',
        comicId: '2',
        title: '進擊的番外',
        coverUrl: '',
        updatedAt: now,
      ),
    );
    await favoritesBox.put(
      'webtoon_2',
      FavoriteEntity(
        comicId: 'webtoon_2',
        favoriteAt: now,
      ),
    );

    await metadataBox.put(
      'manwa_3',
      ComicMetadataEntity(
        id: 'manwa_3',
        providerId: 'manwa',
        comicId: '3',
        title: '火影忍者',
        coverUrl: '',
        updatedAt: now,
      ),
    );
    await favoritesBox.put(
      'manwa_3',
      FavoriteEntity(
        comicId: 'manwa_3',
        favoriteAt: now,
      ),
    );

    return ProviderContainer(
      overrides: [
        settingsBoxProvider.overrideWithValue(settingsBox),
        comicMetadataBoxProvider.overrideWithValue(metadataBox),
        userFavoritesBoxProvider.overrideWithValue(favoritesBox),
        readingHistoryBoxProvider.overrideWithValue(historyBox),
        providerRegistryProvider.overrideWithValue(ProviderRegistry()),
        chineseConversionServiceProvider.overrideWithValue(conversionService),
      ],
    );
  }

  group('LibraryNotifier Unified Search', () {
    test('Traditional input matches both Simplified and Traditional library titles',
        () async {
      final service = _ControllableChineseService(
        tradMap: {'進擊': '進擊', '进击': '進擊'},
        simpMap: {'進擊': '进击', '进击': '进击'},
      );
      final container = await buildContainer(conversionService: service);
      addTearDown(container.dispose);

      container.read(libraryProvider);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(libraryProvider.notifier);

      // Search with Traditional -> finds both Simplified ('1') and Traditional ('2')
      await notifier.setSearchQuery('  進擊  ');
      var state = container.read(libraryProvider);
      expect(state.searchQuery.raw, '進擊');
      expect(state.displayItems.map((c) => c.comicId).toSet(), {'1', '2'});

      // Search with Simplified -> finds both Traditional ('2') and Simplified ('1')
      await notifier.setSearchQuery('进击');
      state = container.read(libraryProvider);
      expect(state.searchQuery.raw, '进击');
      expect(state.displayItems.map((c) => c.comicId).toSet(), {'1', '2'});

      // Blank query clears search cleanly
      await notifier.setSearchQuery('   ');
      state = container.read(libraryProvider);
      expect(state.searchQuery.isEmpty, isTrue);
      expect(state.displayItems.length, 3);
    });

    test('newer search preempts slow older search via generation guard',
        () async {
      final slowCompleter = Completer<String>();
      final service = _ControllableChineseService(
        tradMap: {'進擊': '進擊', '火影': '火影'},
        customSimp: (text) {
          if (text == '進擊') return slowCompleter.future;
          return Future.value(text);
        },
      );
      final container = await buildContainer(conversionService: service);
      addTearDown(container.dispose);

      container.read(libraryProvider);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final notifier = container.read(libraryProvider.notifier);

      final olderFuture = notifier.setSearchQuery('進擊');
      await notifier.setSearchQuery('火影');

      expect(container.read(libraryProvider).searchQuery.raw, '火影');
      expect(container.read(libraryProvider).displayItems.map((c) => c.comicId), ['3']);

      // Older slow search completes late -> must be discarded
      slowCompleter.complete('进击');
      await olderFuture;

      expect(container.read(libraryProvider).searchQuery.raw, '火影');
      expect(container.read(libraryProvider).displayItems.map((c) => c.comicId), ['3']);
    });
  });
}
