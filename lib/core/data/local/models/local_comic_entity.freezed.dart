// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'local_comic_entity.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$LocalComicEntity {

 String get archiveId; String get originProviderId; String get originComicId; String get title; String get coverPath; List<String> get tags; String get author; String get description; List<LocalChapterEntity> get chapters; DateTime get archivedAt;
/// Create a copy of LocalComicEntity
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalComicEntityCopyWith<LocalComicEntity> get copyWith => _$LocalComicEntityCopyWithImpl<LocalComicEntity>(this as LocalComicEntity, _$identity);

  /// Serializes this LocalComicEntity to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as LocalComicEntity;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalComicEntity&&(identical(other.archiveId, _this.archiveId) || other.archiveId == _this.archiveId)&&(identical(other.originProviderId, _this.originProviderId) || other.originProviderId == _this.originProviderId)&&(identical(other.originComicId, _this.originComicId) || other.originComicId == _this.originComicId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.coverPath, _this.coverPath) || other.coverPath == _this.coverPath)&&const DeepCollectionEquality().equals(other.tags, _this.tags)&&(identical(other.author, _this.author) || other.author == _this.author)&&(identical(other.description, _this.description) || other.description == _this.description)&&const DeepCollectionEquality().equals(other.chapters, _this.chapters)&&(identical(other.archivedAt, _this.archivedAt) || other.archivedAt == _this.archivedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalComicEntity;
  return Object.hash(runtimeType,_this.archiveId,_this.originProviderId,_this.originComicId,_this.title,_this.coverPath,const DeepCollectionEquality().hash(_this.tags),_this.author,_this.description,const DeepCollectionEquality().hash(_this.chapters),_this.archivedAt);
}

@override
String toString() {
  final _this = this as LocalComicEntity;
  return 'LocalComicEntity(archiveId: ${_this.archiveId}, originProviderId: ${_this.originProviderId}, originComicId: ${_this.originComicId}, title: ${_this.title}, coverPath: ${_this.coverPath}, tags: ${_this.tags}, author: ${_this.author}, description: ${_this.description}, chapters: ${_this.chapters}, archivedAt: ${_this.archivedAt})';
}


}

/// @nodoc
abstract mixin class $LocalComicEntityCopyWith<$Res>  {
  factory $LocalComicEntityCopyWith(LocalComicEntity value, $Res Function(LocalComicEntity) _then) = _$LocalComicEntityCopyWithImpl;
@useResult
$Res call({
 String archiveId, String originProviderId, String originComicId, String title, String coverPath, List<String> tags, String author, String description, List<LocalChapterEntity> chapters, DateTime archivedAt
});




}
/// @nodoc
class _$LocalComicEntityCopyWithImpl<$Res>
    implements $LocalComicEntityCopyWith<$Res> {
  _$LocalComicEntityCopyWithImpl(this._self, this._then);

  final LocalComicEntity _self;
  final $Res Function(LocalComicEntity) _then;

/// Create a copy of LocalComicEntity
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? archiveId = null,Object? originProviderId = null,Object? originComicId = null,Object? title = null,Object? coverPath = null,Object? tags = null,Object? author = null,Object? description = null,Object? chapters = null,Object? archivedAt = null,}) {
  return _then(LocalComicEntity(
archiveId: null == archiveId ? _self.archiveId : archiveId // ignore: cast_nullable_to_non_nullable
as String,originProviderId: null == originProviderId ? _self.originProviderId : originProviderId // ignore: cast_nullable_to_non_nullable
as String,originComicId: null == originComicId ? _self.originComicId : originComicId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,coverPath: null == coverPath ? _self.coverPath : coverPath // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self.tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,author: null == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,chapters: null == chapters ? _self.chapters : chapters // ignore: cast_nullable_to_non_nullable
as List<LocalChapterEntity>,archivedAt: null == archivedAt ? _self.archivedAt : archivedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalComicEntity].
extension LocalComicEntityPatterns on LocalComicEntity {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalComicEntity value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalComicEntity() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalComicEntity value)  $default,){
final _that = this;
switch (_that) {
case _LocalComicEntity():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalComicEntity value)?  $default,){
final _that = this;
switch (_that) {
case _LocalComicEntity() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String archiveId,  String originProviderId,  String originComicId,  String title,  String coverPath,  List<String> tags,  String author,  String description,  List<LocalChapterEntity> chapters,  DateTime archivedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalComicEntity() when $default != null:
return $default(_that.archiveId,_that.originProviderId,_that.originComicId,_that.title,_that.coverPath,_that.tags,_that.author,_that.description,_that.chapters,_that.archivedAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String archiveId,  String originProviderId,  String originComicId,  String title,  String coverPath,  List<String> tags,  String author,  String description,  List<LocalChapterEntity> chapters,  DateTime archivedAt)  $default,) {final _that = this;
switch (_that) {
case _LocalComicEntity():
return $default(_that.archiveId,_that.originProviderId,_that.originComicId,_that.title,_that.coverPath,_that.tags,_that.author,_that.description,_that.chapters,_that.archivedAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String archiveId,  String originProviderId,  String originComicId,  String title,  String coverPath,  List<String> tags,  String author,  String description,  List<LocalChapterEntity> chapters,  DateTime archivedAt)?  $default,) {final _that = this;
switch (_that) {
case _LocalComicEntity() when $default != null:
return $default(_that.archiveId,_that.originProviderId,_that.originComicId,_that.title,_that.coverPath,_that.tags,_that.author,_that.description,_that.chapters,_that.archivedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalComicEntity extends LocalComicEntity {
  const _LocalComicEntity({required this.archiveId, required this.originProviderId, required this.originComicId, required this.title, this.coverPath = '',  List<String> tags = const [], this.author = '', this.description = '',  List<LocalChapterEntity> chapters = const [], required this.archivedAt}): _tags = tags,_chapters = chapters,super._();
  factory _LocalComicEntity.fromJson(Map<String, dynamic> json) => _$LocalComicEntityFromJson(json);

@override final  String archiveId;
@override final  String originProviderId;
@override final  String originComicId;
@override final  String title;
@override@JsonKey() final  String coverPath;
 final  List<String> _tags;
@override@JsonKey() List<String> get tags {
  if (_tags is EqualUnmodifiableListView) return _tags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tags);
}

@override@JsonKey() final  String author;
@override@JsonKey() final  String description;
 final  List<LocalChapterEntity> _chapters;
@override@JsonKey() List<LocalChapterEntity> get chapters {
  if (_chapters is EqualUnmodifiableListView) return _chapters;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_chapters);
}

@override final  DateTime archivedAt;

/// Create a copy of LocalComicEntity
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalComicEntityCopyWith<_LocalComicEntity> get copyWith => __$LocalComicEntityCopyWithImpl<_LocalComicEntity>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalComicEntityToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalComicEntity&&(identical(other.archiveId, archiveId) || other.archiveId == archiveId)&&(identical(other.originProviderId, originProviderId) || other.originProviderId == originProviderId)&&(identical(other.originComicId, originComicId) || other.originComicId == originComicId)&&(identical(other.title, title) || other.title == title)&&(identical(other.coverPath, coverPath) || other.coverPath == coverPath)&&const DeepCollectionEquality().equals(other.tags, _tags)&&(identical(other.author, author) || other.author == author)&&(identical(other.description, description) || other.description == description)&&const DeepCollectionEquality().equals(other.chapters, _chapters)&&(identical(other.archivedAt, archivedAt) || other.archivedAt == archivedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,archiveId,originProviderId,originComicId,title,coverPath,const DeepCollectionEquality().hash(_tags),author,description,const DeepCollectionEquality().hash(_chapters),archivedAt);
}

@override
String toString() {
    return 'LocalComicEntity(archiveId: $archiveId, originProviderId: $originProviderId, originComicId: $originComicId, title: $title, coverPath: $coverPath, tags: $tags, author: $author, description: $description, chapters: $chapters, archivedAt: $archivedAt)';
}


}

/// @nodoc
abstract mixin class _$LocalComicEntityCopyWith<$Res> implements $LocalComicEntityCopyWith<$Res> {
  factory _$LocalComicEntityCopyWith(_LocalComicEntity value, $Res Function(_LocalComicEntity) _then) = __$LocalComicEntityCopyWithImpl;
@override @useResult
$Res call({
 String archiveId, String originProviderId, String originComicId, String title, String coverPath, List<String> tags, String author, String description, List<LocalChapterEntity> chapters, DateTime archivedAt
});




}
/// @nodoc
class __$LocalComicEntityCopyWithImpl<$Res>
    implements _$LocalComicEntityCopyWith<$Res> {
  __$LocalComicEntityCopyWithImpl(this._self, this._then);

  final _LocalComicEntity _self;
  final $Res Function(_LocalComicEntity) _then;

/// Create a copy of LocalComicEntity
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? archiveId = null,Object? originProviderId = null,Object? originComicId = null,Object? title = null,Object? coverPath = null,Object? tags = null,Object? author = null,Object? description = null,Object? chapters = null,Object? archivedAt = null,}) {
  return _then(_LocalComicEntity(
archiveId: null == archiveId ? _self.archiveId : archiveId // ignore: cast_nullable_to_non_nullable
as String,originProviderId: null == originProviderId ? _self.originProviderId : originProviderId // ignore: cast_nullable_to_non_nullable
as String,originComicId: null == originComicId ? _self.originComicId : originComicId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,coverPath: null == coverPath ? _self.coverPath : coverPath // ignore: cast_nullable_to_non_nullable
as String,tags: null == tags ? _self._tags : tags // ignore: cast_nullable_to_non_nullable
as List<String>,author: null == author ? _self.author : author // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,chapters: null == chapters ? _self._chapters : chapters // ignore: cast_nullable_to_non_nullable
as List<LocalChapterEntity>,archivedAt: null == archivedAt ? _self.archivedAt : archivedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
