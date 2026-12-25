import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/local/i_local_storage.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/features/library/domain/models/library_sort_mode.dart';

class SettingsState {
  final ThemeMode themeMode;
  final String exploreSourceId;
  final Set<String> disabledGlobalSearchProviderIds;
  final LibrarySortMode librarySortMode;
  final bool enableApiLogging;
  final bool enableSystemLogging;

  const SettingsState({
    required this.themeMode,
    required this.exploreSourceId,
    this.disabledGlobalSearchProviderIds = const {},
    required this.librarySortMode,
    required this.enableApiLogging,
    required this.enableSystemLogging,
  });

  SettingsState copyWith({
    ThemeMode? themeMode,
    String? exploreSourceId,
    Set<String>? disabledGlobalSearchProviderIds,
    LibrarySortMode? librarySortMode,
    bool? enableApiLogging,
    bool? enableSystemLogging,
  }) {
    return SettingsState(
      themeMode: themeMode ?? this.themeMode,
      exploreSourceId: exploreSourceId ?? this.exploreSourceId,
      disabledGlobalSearchProviderIds: disabledGlobalSearchProviderIds != null
          ? Set<String>.unmodifiable(disabledGlobalSearchProviderIds)
          : this.disabledGlobalSearchProviderIds,
      librarySortMode: librarySortMode ?? this.librarySortMode,
      enableApiLogging: enableApiLogging ?? this.enableApiLogging,
      enableSystemLogging: enableSystemLogging ?? this.enableSystemLogging,
    );
  }
}

class SettingsNotifier extends Notifier<SettingsState> {
  static const String _exploreSourceKey = 'exploreSourceId';
  static const String _disabledSearchProvidersKey =
      'disabledGlobalSearchProviderIds';

  late ILocalStorage<dynamic> _settingsBox;

  @override
  SettingsState build() {
    _settingsBox = ref.watch(settingsBoxProvider);

    final themeIndex =
        _settingsBox.get('themeMode') as int? ?? ThemeMode.light.index;
    final theme = ThemeMode.values.firstWhere(
      (e) => e.index == themeIndex,
      orElse: () => ThemeMode.light,
    );

    const defaultProviderId = 'comicwf';
    final exploreSourceId =
        _settingsBox.get(_exploreSourceKey) as String? ?? defaultProviderId;

    final rawDisabled = _settingsBox.get(_disabledSearchProvidersKey);
    final disabledSearchProviders = rawDisabled is List
        ? Set<String>.unmodifiable(rawDisabled.whereType<String>())
        : const <String>{};

    final sortModeStr =
        _settingsBox.get('librarySortMode') as String? ?? 'added';
    final sortMode = LibrarySortMode.values.firstWhere(
      (e) => e.name == sortModeStr,
      orElse: () => LibrarySortMode.added,
    );

    final apiLogging = _settingsBox.get('enableApiLogging') as bool? ?? false;
    final systemLogging =
        _settingsBox.get('enableSystemLogging') as bool? ?? true;

    return SettingsState(
      themeMode: theme,
      exploreSourceId: exploreSourceId,
      disabledGlobalSearchProviderIds: disabledSearchProviders,
      librarySortMode: sortMode,
      enableApiLogging: apiLogging,
      enableSystemLogging: systemLogging,
    );
  }

  Future<void> updateTheme(ThemeMode mode) async {
    await _settingsBox.put('themeMode', mode.index);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> updateExploreSourceId(String sourceId) async {
    await _settingsBox.put(_exploreSourceKey, sourceId);
    state = state.copyWith(exploreSourceId: sourceId);
  }

  Future<void> toggleGlobalSearchProvider(String providerId) async {
    final next = Set<String>.from(state.disabledGlobalSearchProviderIds);
    if (!next.remove(providerId)) {
      next.add(providerId);
    }
    await setDisabledGlobalSearchProviders(next);
  }

  Future<void> setDisabledGlobalSearchProviders(Set<String> disabledIds) async {
    final immutable = Set<String>.unmodifiable(disabledIds);
    await _settingsBox.put(_disabledSearchProvidersKey, immutable.toList());
    state = state.copyWith(disabledGlobalSearchProviderIds: immutable);
  }

  Future<void> resetGlobalSearchProviders() async {
    await setDisabledGlobalSearchProviders(const {});
  }

  Future<void> updateLibrarySortMode(LibrarySortMode mode) async {
    await _settingsBox.put('librarySortMode', mode.name);
    state = state.copyWith(librarySortMode: mode);
  }

  Future<void> toggleApiLogging(bool value) async {
    await _settingsBox.put('enableApiLogging', value);
    state = state.copyWith(enableApiLogging: value);
  }

  Future<void> toggleSystemLogging(bool value) async {
    await _settingsBox.put('enableSystemLogging', value);
    state = state.copyWith(enableSystemLogging: value);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(() {
  return SettingsNotifier();
});
