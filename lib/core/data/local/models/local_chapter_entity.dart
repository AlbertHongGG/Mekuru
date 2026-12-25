import 'package:freezed_annotation/freezed_annotation.dart';

part 'local_chapter_entity.freezed.dart';
part 'local_chapter_entity.g.dart';

@freezed
abstract class LocalChapterEntity with _$LocalChapterEntity {
  const LocalChapterEntity._();

  const factory LocalChapterEntity({
    required String chapterId,
    required String title,
    required int order,
    @Default(0) int pageCount,
    DateTime? archivedAt,
  }) = _LocalChapterEntity;

  bool get isArchived => archivedAt != null;

  factory LocalChapterEntity.fromJson(Map<String, dynamic> json) =>
      _$LocalChapterEntityFromJson(json);
}
