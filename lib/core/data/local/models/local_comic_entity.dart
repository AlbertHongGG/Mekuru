import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:mekuru/core/data/local/models/local_chapter_entity.dart';

part 'local_comic_entity.freezed.dart';
part 'local_comic_entity.g.dart';

@freezed
abstract class LocalComicEntity with _$LocalComicEntity {
  const LocalComicEntity._();

  static String buildArchiveId(String originProviderId, String originComicId) =>
      '${originProviderId}_$originComicId';

  const factory LocalComicEntity({
    required String archiveId,
    required String originProviderId,
    required String originComicId,
    required String title,
    @Default('') String coverPath,
    @Default([]) List<String> tags,
    @Default('') String author,
    @Default('') String description,
    @Default([]) List<LocalChapterEntity> chapters,
    required DateTime archivedAt,
  }) = _LocalComicEntity;

  factory LocalComicEntity.fromJson(Map<String, dynamic> json) =>
      _$LocalComicEntityFromJson(json);
}
