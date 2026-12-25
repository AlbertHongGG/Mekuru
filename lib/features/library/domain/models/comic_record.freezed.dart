// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'comic_record.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ComicRecord {

 String get id; String get providerId; String get comicId; String get title; String get coverUrl; bool get isFavorite; String? get lastReadChapterId; String? get lastReadChapterTitle; ReadingPosition? get lastReadPosition; int? get lastReadChapterIndex; DateTime get updatedAt; DateTime? get sourceUpdatedAt; int? get totalChapters; String? get latestChapterTitle; DateTime? get favoriteAt; DateTime? get readAt; List<String> get readChapterIds;
/// Create a copy of ComicRecord
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ComicRecordCopyWith<ComicRecord> get copyWith => _$ComicRecordCopyWithImpl<ComicRecord>(this as ComicRecord, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ComicRecord;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ComicRecord&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.providerId, _this.providerId) || other.providerId == _this.providerId)&&(identical(other.comicId, _this.comicId) || other.comicId == _this.comicId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.coverUrl, _this.coverUrl) || other.coverUrl == _this.coverUrl)&&(identical(other.isFavorite, _this.isFavorite) || other.isFavorite == _this.isFavorite)&&(identical(other.lastReadChapterId, _this.lastReadChapterId) || other.lastReadChapterId == _this.lastReadChapterId)&&(identical(other.lastReadChapterTitle, _this.lastReadChapterTitle) || other.lastReadChapterTitle == _this.lastReadChapterTitle)&&(identical(other.lastReadPosition, _this.lastReadPosition) || other.lastReadPosition == _this.lastReadPosition)&&(identical(other.lastReadChapterIndex, _this.lastReadChapterIndex) || other.lastReadChapterIndex == _this.lastReadChapterIndex)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&(identical(other.sourceUpdatedAt, _this.sourceUpdatedAt) || other.sourceUpdatedAt == _this.sourceUpdatedAt)&&(identical(other.totalChapters, _this.totalChapters) || other.totalChapters == _this.totalChapters)&&(identical(other.latestChapterTitle, _this.latestChapterTitle) || other.latestChapterTitle == _this.latestChapterTitle)&&(identical(other.favoriteAt, _this.favoriteAt) || other.favoriteAt == _this.favoriteAt)&&(identical(other.readAt, _this.readAt) || other.readAt == _this.readAt)&&const DeepCollectionEquality().equals(other.readChapterIds, _this.readChapterIds));
}


@override
int get hashCode {
  final _this = this as ComicRecord;
  return Object.hash(runtimeType,_this.id,_this.providerId,_this.comicId,_this.title,_this.coverUrl,_this.isFavorite,_this.lastReadChapterId,_this.lastReadChapterTitle,_this.lastReadPosition,_this.lastReadChapterIndex,_this.updatedAt,_this.sourceUpdatedAt,_this.totalChapters,_this.latestChapterTitle,_this.favoriteAt,_this.readAt,const DeepCollectionEquality().hash(_this.readChapterIds));
}

@override
String toString() {
  final _this = this as ComicRecord;
  return 'ComicRecord(id: ${_this.id}, providerId: ${_this.providerId}, comicId: ${_this.comicId}, title: ${_this.title}, coverUrl: ${_this.coverUrl}, isFavorite: ${_this.isFavorite}, lastReadChapterId: ${_this.lastReadChapterId}, lastReadChapterTitle: ${_this.lastReadChapterTitle}, lastReadPosition: ${_this.lastReadPosition}, lastReadChapterIndex: ${_this.lastReadChapterIndex}, updatedAt: ${_this.updatedAt}, sourceUpdatedAt: ${_this.sourceUpdatedAt}, totalChapters: ${_this.totalChapters}, latestChapterTitle: ${_this.latestChapterTitle}, favoriteAt: ${_this.favoriteAt}, readAt: ${_this.readAt}, readChapterIds: ${_this.readChapterIds})';
}


}

/// @nodoc
abstract mixin class $ComicRecordCopyWith<$Res>  {
  factory $ComicRecordCopyWith(ComicRecord value, $Res Function(ComicRecord) _then) = _$ComicRecordCopyWithImpl;
@useResult
$Res call({
 String id, String providerId, String comicId, String title, String coverUrl, bool isFavorite, String? lastReadChapterId, String? lastReadChapterTitle, ReadingPosition? lastReadPosition, int? lastReadChapterIndex, DateTime updatedAt, DateTime? sourceUpdatedAt, int? totalChapters, String? latestChapterTitle, DateTime? favoriteAt, DateTime? readAt, List<String> readChapterIds
});


$ReadingPositionCopyWith<$Res>? get lastReadPosition;

}
/// @nodoc
class _$ComicRecordCopyWithImpl<$Res>
    implements $ComicRecordCopyWith<$Res> {
  _$ComicRecordCopyWithImpl(this._self, this._then);

  final ComicRecord _self;
  final $Res Function(ComicRecord) _then;

/// Create a copy of ComicRecord
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? providerId = null,Object? comicId = null,Object? title = null,Object? coverUrl = null,Object? isFavorite = null,Object? lastReadChapterId = freezed,Object? lastReadChapterTitle = freezed,Object? lastReadPosition = freezed,Object? lastReadChapterIndex = freezed,Object? updatedAt = null,Object? sourceUpdatedAt = freezed,Object? totalChapters = freezed,Object? latestChapterTitle = freezed,Object? favoriteAt = freezed,Object? readAt = freezed,Object? readChapterIds = null,}) {
  return _then(ComicRecord(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,providerId: null == providerId ? _self.providerId : providerId // ignore: cast_nullable_to_non_nullable
as String,comicId: null == comicId ? _self.comicId : comicId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,isFavorite: null == isFavorite ? _self.isFavorite : isFavorite // ignore: cast_nullable_to_non_nullable
as bool,lastReadChapterId: freezed == lastReadChapterId ? _self.lastReadChapterId : lastReadChapterId // ignore: cast_nullable_to_non_nullable
as String?,lastReadChapterTitle: freezed == lastReadChapterTitle ? _self.lastReadChapterTitle : lastReadChapterTitle // ignore: cast_nullable_to_non_nullable
as String?,lastReadPosition: freezed == lastReadPosition ? _self.lastReadPosition : lastReadPosition // ignore: cast_nullable_to_non_nullable
as ReadingPosition?,lastReadChapterIndex: freezed == lastReadChapterIndex ? _self.lastReadChapterIndex : lastReadChapterIndex // ignore: cast_nullable_to_non_nullable
as int?,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,sourceUpdatedAt: freezed == sourceUpdatedAt ? _self.sourceUpdatedAt : sourceUpdatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,totalChapters: freezed == totalChapters ? _self.totalChapters : totalChapters // ignore: cast_nullable_to_non_nullable
as int?,latestChapterTitle: freezed == latestChapterTitle ? _self.latestChapterTitle : latestChapterTitle // ignore: cast_nullable_to_non_nullable
as String?,favoriteAt: freezed == favoriteAt ? _self.favoriteAt : favoriteAt // ignore: cast_nullable_to_non_nullable
as DateTime?,readAt: freezed == readAt ? _self.readAt : readAt // ignore: cast_nullable_to_non_nullable
as DateTime?,readChapterIds: null == readChapterIds ? _self.readChapterIds : readChapterIds // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}
/// Create a copy of ComicRecord
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReadingPositionCopyWith<$Res>? get lastReadPosition {
    if (_self.lastReadPosition == null) {
    return null;
  }

  return $ReadingPositionCopyWith<$Res>(_self.lastReadPosition!, (value) {
    return _then(_self.copyWith(lastReadPosition: value));
  });
}
}


/// Adds pattern-matching-related methods to [ComicRecord].
extension ComicRecordPatterns on ComicRecord {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ComicRecord value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ComicRecord() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ComicRecord value)  $default,){
final _that = this;
switch (_that) {
case _ComicRecord():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ComicRecord value)?  $default,){
final _that = this;
switch (_that) {
case _ComicRecord() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String providerId,  String comicId,  String title,  String coverUrl,  bool isFavorite,  String? lastReadChapterId,  String? lastReadChapterTitle,  ReadingPosition? lastReadPosition,  int? lastReadChapterIndex,  DateTime updatedAt,  DateTime? sourceUpdatedAt,  int? totalChapters,  String? latestChapterTitle,  DateTime? favoriteAt,  DateTime? readAt,  List<String> readChapterIds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ComicRecord() when $default != null:
return $default(_that.id,_that.providerId,_that.comicId,_that.title,_that.coverUrl,_that.isFavorite,_that.lastReadChapterId,_that.lastReadChapterTitle,_that.lastReadPosition,_that.lastReadChapterIndex,_that.updatedAt,_that.sourceUpdatedAt,_that.totalChapters,_that.latestChapterTitle,_that.favoriteAt,_that.readAt,_that.readChapterIds);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String providerId,  String comicId,  String title,  String coverUrl,  bool isFavorite,  String? lastReadChapterId,  String? lastReadChapterTitle,  ReadingPosition? lastReadPosition,  int? lastReadChapterIndex,  DateTime updatedAt,  DateTime? sourceUpdatedAt,  int? totalChapters,  String? latestChapterTitle,  DateTime? favoriteAt,  DateTime? readAt,  List<String> readChapterIds)  $default,) {final _that = this;
switch (_that) {
case _ComicRecord():
return $default(_that.id,_that.providerId,_that.comicId,_that.title,_that.coverUrl,_that.isFavorite,_that.lastReadChapterId,_that.lastReadChapterTitle,_that.lastReadPosition,_that.lastReadChapterIndex,_that.updatedAt,_that.sourceUpdatedAt,_that.totalChapters,_that.latestChapterTitle,_that.favoriteAt,_that.readAt,_that.readChapterIds);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String providerId,  String comicId,  String title,  String coverUrl,  bool isFavorite,  String? lastReadChapterId,  String? lastReadChapterTitle,  ReadingPosition? lastReadPosition,  int? lastReadChapterIndex,  DateTime updatedAt,  DateTime? sourceUpdatedAt,  int? totalChapters,  String? latestChapterTitle,  DateTime? favoriteAt,  DateTime? readAt,  List<String> readChapterIds)?  $default,) {final _that = this;
switch (_that) {
case _ComicRecord() when $default != null:
return $default(_that.id,_that.providerId,_that.comicId,_that.title,_that.coverUrl,_that.isFavorite,_that.lastReadChapterId,_that.lastReadChapterTitle,_that.lastReadPosition,_that.lastReadChapterIndex,_that.updatedAt,_that.sourceUpdatedAt,_that.totalChapters,_that.latestChapterTitle,_that.favoriteAt,_that.readAt,_that.readChapterIds);case _:
  return null;

}
}

}

/// @nodoc


class _ComicRecord extends ComicRecord {
  const _ComicRecord({required this.id, required this.providerId, required this.comicId, required this.title, required this.coverUrl, this.isFavorite = false, this.lastReadChapterId, this.lastReadChapterTitle, this.lastReadPosition, this.lastReadChapterIndex, required this.updatedAt, this.sourceUpdatedAt, this.totalChapters, this.latestChapterTitle, this.favoriteAt, this.readAt,  List<String> readChapterIds = const []}): _readChapterIds = readChapterIds,super._();
  

@override final  String id;
@override final  String providerId;
@override final  String comicId;
@override final  String title;
@override final  String coverUrl;
@override@JsonKey() final  bool isFavorite;
@override final  String? lastReadChapterId;
@override final  String? lastReadChapterTitle;
@override final  ReadingPosition? lastReadPosition;
@override final  int? lastReadChapterIndex;
@override final  DateTime updatedAt;
@override final  DateTime? sourceUpdatedAt;
@override final  int? totalChapters;
@override final  String? latestChapterTitle;
@override final  DateTime? favoriteAt;
@override final  DateTime? readAt;
 final  List<String> _readChapterIds;
@override@JsonKey() List<String> get readChapterIds {
  if (_readChapterIds is EqualUnmodifiableListView) return _readChapterIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_readChapterIds);
}


/// Create a copy of ComicRecord
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ComicRecordCopyWith<_ComicRecord> get copyWith => __$ComicRecordCopyWithImpl<_ComicRecord>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ComicRecord&&(identical(other.id, id) || other.id == id)&&(identical(other.providerId, providerId) || other.providerId == providerId)&&(identical(other.comicId, comicId) || other.comicId == comicId)&&(identical(other.title, title) || other.title == title)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.isFavorite, isFavorite) || other.isFavorite == isFavorite)&&(identical(other.lastReadChapterId, lastReadChapterId) || other.lastReadChapterId == lastReadChapterId)&&(identical(other.lastReadChapterTitle, lastReadChapterTitle) || other.lastReadChapterTitle == lastReadChapterTitle)&&(identical(other.lastReadPosition, lastReadPosition) || other.lastReadPosition == lastReadPosition)&&(identical(other.lastReadChapterIndex, lastReadChapterIndex) || other.lastReadChapterIndex == lastReadChapterIndex)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.sourceUpdatedAt, sourceUpdatedAt) || other.sourceUpdatedAt == sourceUpdatedAt)&&(identical(other.totalChapters, totalChapters) || other.totalChapters == totalChapters)&&(identical(other.latestChapterTitle, latestChapterTitle) || other.latestChapterTitle == latestChapterTitle)&&(identical(other.favoriteAt, favoriteAt) || other.favoriteAt == favoriteAt)&&(identical(other.readAt, readAt) || other.readAt == readAt)&&const DeepCollectionEquality().equals(other.readChapterIds, _readChapterIds));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,providerId,comicId,title,coverUrl,isFavorite,lastReadChapterId,lastReadChapterTitle,lastReadPosition,lastReadChapterIndex,updatedAt,sourceUpdatedAt,totalChapters,latestChapterTitle,favoriteAt,readAt,const DeepCollectionEquality().hash(_readChapterIds));
}

@override
String toString() {
    return 'ComicRecord(id: $id, providerId: $providerId, comicId: $comicId, title: $title, coverUrl: $coverUrl, isFavorite: $isFavorite, lastReadChapterId: $lastReadChapterId, lastReadChapterTitle: $lastReadChapterTitle, lastReadPosition: $lastReadPosition, lastReadChapterIndex: $lastReadChapterIndex, updatedAt: $updatedAt, sourceUpdatedAt: $sourceUpdatedAt, totalChapters: $totalChapters, latestChapterTitle: $latestChapterTitle, favoriteAt: $favoriteAt, readAt: $readAt, readChapterIds: $readChapterIds)';
}


}

/// @nodoc
abstract mixin class _$ComicRecordCopyWith<$Res> implements $ComicRecordCopyWith<$Res> {
  factory _$ComicRecordCopyWith(_ComicRecord value, $Res Function(_ComicRecord) _then) = __$ComicRecordCopyWithImpl;
@override @useResult
$Res call({
 String id, String providerId, String comicId, String title, String coverUrl, bool isFavorite, String? lastReadChapterId, String? lastReadChapterTitle, ReadingPosition? lastReadPosition, int? lastReadChapterIndex, DateTime updatedAt, DateTime? sourceUpdatedAt, int? totalChapters, String? latestChapterTitle, DateTime? favoriteAt, DateTime? readAt, List<String> readChapterIds
});


@override $ReadingPositionCopyWith<$Res>? get lastReadPosition;

}
/// @nodoc
class __$ComicRecordCopyWithImpl<$Res>
    implements _$ComicRecordCopyWith<$Res> {
  __$ComicRecordCopyWithImpl(this._self, this._then);

  final _ComicRecord _self;
  final $Res Function(_ComicRecord) _then;

/// Create a copy of ComicRecord
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? providerId = null,Object? comicId = null,Object? title = null,Object? coverUrl = null,Object? isFavorite = null,Object? lastReadChapterId = freezed,Object? lastReadChapterTitle = freezed,Object? lastReadPosition = freezed,Object? lastReadChapterIndex = freezed,Object? updatedAt = null,Object? sourceUpdatedAt = freezed,Object? totalChapters = freezed,Object? latestChapterTitle = freezed,Object? favoriteAt = freezed,Object? readAt = freezed,Object? readChapterIds = null,}) {
  return _then(_ComicRecord(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,providerId: null == providerId ? _self.providerId : providerId // ignore: cast_nullable_to_non_nullable
as String,comicId: null == comicId ? _self.comicId : comicId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,isFavorite: null == isFavorite ? _self.isFavorite : isFavorite // ignore: cast_nullable_to_non_nullable
as bool,lastReadChapterId: freezed == lastReadChapterId ? _self.lastReadChapterId : lastReadChapterId // ignore: cast_nullable_to_non_nullable
as String?,lastReadChapterTitle: freezed == lastReadChapterTitle ? _self.lastReadChapterTitle : lastReadChapterTitle // ignore: cast_nullable_to_non_nullable
as String?,lastReadPosition: freezed == lastReadPosition ? _self.lastReadPosition : lastReadPosition // ignore: cast_nullable_to_non_nullable
as ReadingPosition?,lastReadChapterIndex: freezed == lastReadChapterIndex ? _self.lastReadChapterIndex : lastReadChapterIndex // ignore: cast_nullable_to_non_nullable
as int?,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,sourceUpdatedAt: freezed == sourceUpdatedAt ? _self.sourceUpdatedAt : sourceUpdatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,totalChapters: freezed == totalChapters ? _self.totalChapters : totalChapters // ignore: cast_nullable_to_non_nullable
as int?,latestChapterTitle: freezed == latestChapterTitle ? _self.latestChapterTitle : latestChapterTitle // ignore: cast_nullable_to_non_nullable
as String?,favoriteAt: freezed == favoriteAt ? _self.favoriteAt : favoriteAt // ignore: cast_nullable_to_non_nullable
as DateTime?,readAt: freezed == readAt ? _self.readAt : readAt // ignore: cast_nullable_to_non_nullable
as DateTime?,readChapterIds: null == readChapterIds ? _self._readChapterIds : readChapterIds // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

/// Create a copy of ComicRecord
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ReadingPositionCopyWith<$Res>? get lastReadPosition {
    if (_self.lastReadPosition == null) {
    return null;
  }

  return $ReadingPositionCopyWith<$Res>(_self.lastReadPosition!, (value) {
    return _then(_self.copyWith(lastReadPosition: value));
  });
}
}

// dart format on
