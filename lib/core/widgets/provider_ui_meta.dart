import 'package:material_ui/material_ui.dart';

/// 集中管理各漫畫來源在 Presentation 層的圖示對應。
///
/// 保持 Domain 層 [ProviderDescriptor] 純粹不依賴 Flutter UI，
/// 並消滅散落各頁面的 `switch (providerId)` 硬編碼；色彩一律沿用主題與 [AppColors.primary]。
class ProviderUiMeta {
  const ProviderUiMeta._();

  static const IconData _fallbackIcon = Icons.extension_rounded;

  static const Map<String, IconData> _iconsByProviderId = {
    'comicwf': Icons.wifi_rounded,
    'webtoon': Icons.web_rounded,
    'copymg': Icons.library_books_rounded,
    'manwa': Icons.auto_stories_rounded,
    'guazi': Icons.eco_rounded,
    'local': Icons.download_done_rounded,
  };

  static IconData iconOf(String providerId) =>
      _iconsByProviderId[providerId] ?? _fallbackIcon;
}
