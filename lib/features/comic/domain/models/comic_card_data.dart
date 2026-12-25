import 'package:mekuru/features/comic/domain/models/comic_base.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';

class ComicCardData {
  final String comicId;
  final String providerId;
  final String? title;
  final String? coverUrl;
  final List<String> tags;
  final String? progressLabel;
  final String? sourceLabel;

  const ComicCardData({
    required this.comicId,
    required this.providerId,
    this.title,
    this.coverUrl,
    this.tags = const [],
    this.progressLabel,
    this.sourceLabel,
  });

  factory ComicCardData.fromComic(
    IComicItem comic, {
    List<String>? overrideTags,
    String? progressLabel,
    String? sourceLabel,
  }) {
    List<String> tags = overrideTags ?? [];
    
    if (overrideTags == null) {
      if (comic is ComicDetail) {
        tags = comic.tags;
      } else if (comic is ComicExploreResult) {
        tags = comic.tags;
      } else if (comic is ComicSearchResult) {
        tags = comic.tags;
      }
    }

    return ComicCardData(
      comicId: comic.comicId,
      providerId: comic.providerId,
      title: comic.title,
      coverUrl: comic.coverUrl,
      tags: tags,
      progressLabel: progressLabel,
      sourceLabel: sourceLabel,
    );
  }
}
