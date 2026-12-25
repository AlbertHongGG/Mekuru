// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_comic_entity.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_LocalComicEntity _$LocalComicEntityFromJson(Map<String, dynamic> json) =>
    _LocalComicEntity(
      archiveId: json['archiveId'] as String,
      originProviderId: json['originProviderId'] as String,
      originComicId: json['originComicId'] as String,
      title: json['title'] as String,
      coverPath: json['coverPath'] as String? ?? '',
      tags:
          (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList() ??
          const [],
      author: json['author'] as String? ?? '',
      description: json['description'] as String? ?? '',
      chapters:
          (json['chapters'] as List<dynamic>?)
              ?.map(
                (e) => LocalChapterEntity.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          const [],
      archivedAt: DateTime.parse(json['archivedAt'] as String),
    );

Map<String, dynamic> _$LocalComicEntityToJson(_LocalComicEntity instance) =>
    <String, dynamic>{
      'archiveId': instance.archiveId,
      'originProviderId': instance.originProviderId,
      'originComicId': instance.originComicId,
      'title': instance.title,
      'coverPath': instance.coverPath,
      'tags': instance.tags,
      'author': instance.author,
      'description': instance.description,
      'chapters': instance.chapters,
      'archivedAt': instance.archivedAt.toIso8601String(),
    };
