import 'package:flutter/foundation.dart';

/// 漫畫來源的本質類型。
enum ProviderOrigin {
  /// 遠端網路漫畫來源
  remote,

  /// 本地封存漫畫來源
  local,
}

/// 漫畫來源的唯讀元資料描述元（純領域物件，不含 UI 相依）。
@immutable
class ProviderDescriptor {
  final String id;
  final String name;
  final List<String> aliases;
  final ProviderOrigin origin;
  final bool defaultEnabledInGlobalSearch;
  final bool supportsExplore;

  const ProviderDescriptor({
    required this.id,
    required this.name,
    this.aliases = const [],
    this.origin = ProviderOrigin.remote,
    this.defaultEnabledInGlobalSearch = true,
    this.supportsExplore = true,
  });

  bool get isLocal => origin == ProviderOrigin.local;
  bool get isRemote => origin == ProviderOrigin.remote;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProviderDescriptor &&
        other.id == id &&
        other.name == name &&
        listEquals(other.aliases, aliases) &&
        other.origin == origin &&
        other.defaultEnabledInGlobalSearch == defaultEnabledInGlobalSearch &&
        other.supportsExplore == supportsExplore;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        Object.hashAll(aliases),
        origin,
        defaultEnabledInGlobalSearch,
        supportsExplore,
      );
}
