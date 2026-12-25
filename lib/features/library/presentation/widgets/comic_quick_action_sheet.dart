import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/core/widgets/app_sheet_action_tile.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';
import 'package:mekuru/core/widgets/comic_image.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';

/// 書庫長按作品後的快速操作面板，頂部以迷你作品識別條取代孤立文字標題。
class ComicQuickActionSheet extends StatelessWidget {
  final ComicCardData comic;
  final VoidCallback onViewDetails;
  final VoidCallback onRemoveFavorite;

  const ComicQuickActionSheet({
    super.key,
    required this.comic,
    required this.onViewDetails,
    required this.onRemoveFavorite,
  });

  static Future<void> show({
    required BuildContext context,
    required ComicCardData comic,
    required VoidCallback onViewDetails,
    required VoidCallback onRemoveFavorite,
  }) {
    return AppSheetContainer.show(
      context: context,
      builder: (ctx) => ComicQuickActionSheet(
        comic: comic,
        onViewDetails: () {
          Navigator.pop(ctx);
          onViewDetails();
        },
        onRemoveFavorite: () {
          Navigator.pop(ctx);
          onRemoveFavorite();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppSheetContainer(
      customHeader: _ComicContextHeader(comic: comic),
      headerBottomSpacing: 12,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Divider(
            height: 1,
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
          ),
          const SizedBox(height: 8),
          AppSheetActionTile(
            icon: Icons.info_outline_rounded,
            title: '查看詳情',
            onTap: onViewDetails,
          ),
          AppSheetActionTile(
            icon: Icons.heart_broken_rounded,
            title: '從書庫移除',
            isDestructive: true,
            onTap: onRemoveFavorite,
          ),
        ],
      ),
    );
  }
}

class _ComicContextHeader extends StatelessWidget {
  final ComicCardData comic;

  const _ComicContextHeader({required this.comic});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryTextColor = isDark ? Colors.white54 : Colors.black54;

    final metaParts = <String>[
      ...comic.tags.where((t) => t.trim().isNotEmpty),
      if (comic.progressLabel != null && comic.progressLabel!.isNotEmpty)
        comic.progressLabel!,
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              color: Colors.grey.withValues(alpha: 0.2),
            ),
            clipBehavior: Clip.antiAlias,
            child: (comic.coverUrl != null && comic.coverUrl!.isNotEmpty)
                ? ComicImage(
                    imageUrl: comic.coverUrl!,
                    providerId: comic.providerId,
                    fit: BoxFit.cover,
                    category: CacheCategory.cover,
                  )
                : const Center(
                    child: Icon(Icons.image_not_supported, size: 18),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  comic.title?.isNotEmpty == true ? comic.title! : '未知標題',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                if (metaParts.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    metaParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: secondaryTextColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
