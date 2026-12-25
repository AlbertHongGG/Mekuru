import 'package:flutter/material.dart';

/// 集中管理各漫畫來源在 Presentation 層的視覺圖示與識別色。
///
/// 保持 Domain 層 [ProviderDescriptor] 純粹不依賴 Flutter UI，
/// 並消滅散落各頁面的 `switch (providerId)` 硬編碼。
class ProviderUiMeta {
  final IconData icon;
  final Color accentColor;

  const ProviderUiMeta({
    required this.icon,
    required this.accentColor,
  });

  static const ProviderUiMeta _fallback = ProviderUiMeta(
    icon: Icons.extension_rounded,
    accentColor: Color(0xFF607D8B),
  );

  static const Map<String, ProviderUiMeta> _byProviderId = {
    'comicwf': ProviderUiMeta(
      icon: Icons.wifi_rounded,
      accentColor: Color(0xFF42A5F5),
    ),
    'webtoon': ProviderUiMeta(
      icon: Icons.web_rounded,
      accentColor: Color(0xFF00D564),
    ),
    'copymg': ProviderUiMeta(
      icon: Icons.library_books_rounded,
      accentColor: Color(0xFFAB47BC),
    ),
    'manwa': ProviderUiMeta(
      icon: Icons.auto_stories_rounded,
      accentColor: Color(0xFFFF7043),
    ),
    'guazi': ProviderUiMeta(
      icon: Icons.eco_rounded,
      accentColor: Color(0xFF66BB6A),
    ),
    'local': ProviderUiMeta(
      icon: Icons.download_done_rounded,
      accentColor: Color(0xFF78909C),
    ),
  };

  static ProviderUiMeta of(String providerId) =>
      _byProviderId[providerId] ?? _fallback;

  static IconData iconOf(String providerId) => of(providerId).icon;

  static Color accentColorOf(String providerId) => of(providerId).accentColor;
}
