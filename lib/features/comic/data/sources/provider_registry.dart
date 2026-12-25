import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/network/api_client.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/data/sources/comicwf/comicwf_provider.dart';
import 'package:mekuru/features/comic/data/sources/webtoon/webtoon_provider.dart';
import 'package:mekuru/features/comic/data/sources/copymg/copymg_provider.dart';
import 'package:mekuru/features/comic/data/sources/manwa/manwa_provider.dart';
import 'package:mekuru/features/comic/data/sources/guazi/guazi_provider.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';
import 'package:mekuru/features/archive/data/repositories/local_archive_repository.dart';

class ProviderRegistry {
  final Map<String, IComicProvider> _providers = {};

  void register(IComicProvider provider) {
    _providers[provider.providerId] = provider;
    for (final alias in provider.aliases) {
      _providers[alias] = provider;
    }
  }

  IComicProvider? findProvider(String providerId) {
    return _providers[providerId];
  }

  IComicProvider getProvider(String providerId) {
    final provider = _providers[providerId];
    if (provider == null) {
      throw Exception('Provider with id $providerId not found in registry');
    }
    return provider;
  }

  List<IComicProvider> getAllProviders() {
    return _providers.values.toSet().toList(growable: false);
  }

  /// 取得支援探索瀏覽的來源清單（維持註冊順序）。
  List<IComicProvider> getExplorableProviders() {
    return getAllProviders()
        .where((p) => p.descriptor.supportsExplore)
        .toList(growable: false);
  }

  /// 取得參與全域搜尋的來源清單（排除使用者停用的黑名單，維持註冊順序）。
  List<IComicProvider> getSearchableProviders({
    Set<String> disabledIds = const {},
  }) {
    return getAllProviders()
        .where(
          (p) =>
              p.descriptor.defaultEnabledInGlobalSearch &&
              !disabledIds.contains(p.providerId),
        )
        .toList(growable: false);
  }
}

// Riverpod provider for the registry
final providerRegistryProvider = Provider<ProviderRegistry>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final archiveRepo = ref.watch(localArchiveRepositoryProvider);
  final mediaStorage = ref.watch(archiveMediaStorageProvider);

  return ProviderRegistry()
    ..register(ComicWFProvider(apiClient))
    ..register(WebtoonProvider(apiClient))
    ..register(CopyMGProvider(apiClient))
    ..register(ManwaProvider(apiClient))
    ..register(GuaziProvider(apiClient))
    ..register(LocalProvider(archiveRepo, mediaStorage));
});
