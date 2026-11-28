// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'reading_position.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ReadingPosition _$ReadingPositionFromJson(Map<String, dynamic> json) =>
    _ReadingPosition(
      pageIndex: (json['pageIndex'] as num).toInt(),
      pageOffsetRatio: (json['pageOffsetRatio'] as num?)?.toDouble() ?? 0.0,
      anchorEdge:
          $enumDecodeNullable(_$ReadingAnchorEdgeEnumMap, json['anchorEdge']) ??
          ReadingAnchorEdge.top,
    );

Map<String, dynamic> _$ReadingPositionToJson(_ReadingPosition instance) =>
    <String, dynamic>{
      'pageIndex': instance.pageIndex,
      'pageOffsetRatio': instance.pageOffsetRatio,
      'anchorEdge': _$ReadingAnchorEdgeEnumMap[instance.anchorEdge]!,
    };

const _$ReadingAnchorEdgeEnumMap = {
  ReadingAnchorEdge.top: 'top',
  ReadingAnchorEdge.bottom: 'bottom',
};
