import 'package:material_ui/material_ui.dart';

/// API 日誌來源分類（對應 Mekuru 各漫畫來源）。
enum ApiLogCategory {
  manwa(key: 'manwa', label: 'Manwa', icon: Icons.auto_stories_rounded),
  guazi(key: 'guazi', label: 'Guazi', icon: Icons.menu_book_rounded),
  comicwf(key: 'comicwf', label: 'ComicWF', icon: Icons.wifi_rounded),
  copymg(key: 'copymg', label: 'CopyMG', icon: Icons.library_books_rounded),
  webtoon(key: 'webtoon', label: 'Webtoon', icon: Icons.view_day_rounded),
  other(key: 'other', label: 'Other', icon: Icons.http_rounded);

  final String key;
  final String label;
  final IconData icon;

  const ApiLogCategory({
    required this.key,
    required this.label,
    required this.icon,
  });

  static ApiLogCategory fromProviderId(String? providerId) {
    if (providerId == null || providerId.isEmpty) return ApiLogCategory.other;
    final normalized = providerId.trim().toLowerCase();
    for (final value in ApiLogCategory.values) {
      if (value.key == normalized) return value;
    }
    return ApiLogCategory.other;
  }

  static ApiLogCategory? fromKey(String? key) {
    if (key == null || key.isEmpty) return null;
    final normalized = key.trim().toLowerCase();
    for (final value in ApiLogCategory.values) {
      if (value.key == normalized) return value;
    }
    return null;
  }
}

/// 決定論固定分頁設定（供 `LensWisePillTabBar` 與 `ApiLogListPage` 使用）。
@immutable
class ApiLogTabConfig {
  final ApiLogCategory? category;
  final String tabName;
  final IconData tabIcon;
  final String emptyStateTitle;
  final String emptyStateDescription;
  final IconData emptyStateIcon;

  const ApiLogTabConfig({
    required this.category,
    required this.tabName,
    required this.tabIcon,
    required this.emptyStateTitle,
    required this.emptyStateDescription,
    required this.emptyStateIcon,
  });

  static const List<ApiLogTabConfig> defaultTabs = [
    ApiLogTabConfig(
      category: null,
      tabName: '全部',
      tabIcon: Icons.all_inclusive_rounded,
      emptyStateTitle: '尚無 API 日誌',
      emptyStateDescription: '當您於設定啟用 API 日誌並瀏覽漫畫時，所有已解析的互動紀錄將會顯示在此。',
      emptyStateIcon: Icons.receipt_long_rounded,
    ),
    ApiLogTabConfig(
      category: ApiLogCategory.manwa,
      tabName: 'Manwa',
      tabIcon: Icons.auto_stories_rounded,
      emptyStateTitle: '尚無 Manwa 日誌',
      emptyStateDescription: '目前沒有 Manwa 來源的 API 互動紀錄。',
      emptyStateIcon: Icons.auto_stories_rounded,
    ),
    ApiLogTabConfig(
      category: ApiLogCategory.guazi,
      tabName: 'Guazi',
      tabIcon: Icons.menu_book_rounded,
      emptyStateTitle: '尚無 Guazi 日誌',
      emptyStateDescription: '目前沒有 Guazi 來源的 API 互動紀錄。',
      emptyStateIcon: Icons.menu_book_rounded,
    ),
    ApiLogTabConfig(
      category: ApiLogCategory.comicwf,
      tabName: 'ComicWF',
      tabIcon: Icons.wifi_rounded,
      emptyStateTitle: '尚無 ComicWF 日誌',
      emptyStateDescription: '目前沒有 ComicWF 來源的 API 互動紀錄。',
      emptyStateIcon: Icons.wifi_rounded,
    ),
    ApiLogTabConfig(
      category: ApiLogCategory.copymg,
      tabName: 'CopyMG',
      tabIcon: Icons.library_books_rounded,
      emptyStateTitle: '尚無 CopyMG 日誌',
      emptyStateDescription: '目前沒有 CopyMG 來源的 API 互動紀錄。',
      emptyStateIcon: Icons.library_books_rounded,
    ),
    ApiLogTabConfig(
      category: ApiLogCategory.webtoon,
      tabName: 'Webtoon',
      tabIcon: Icons.view_day_rounded,
      emptyStateTitle: '尚無 Webtoon 日誌',
      emptyStateDescription: '目前沒有 Webtoon 來源的 API 互動紀錄。',
      emptyStateIcon: Icons.view_day_rounded,
    ),
  ];
}
