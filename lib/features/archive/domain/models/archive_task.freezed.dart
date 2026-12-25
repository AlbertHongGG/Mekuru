// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'archive_task.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ChapterTask {

 String get chapterId; String get title; ArchiveTaskStatus get status; int get totalPages; int get downloadedPages; String? get errorMessage; DateTime? get archivedAt;
/// Create a copy of ChapterTask
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ChapterTaskCopyWith<ChapterTask> get copyWith => _$ChapterTaskCopyWithImpl<ChapterTask>(this as ChapterTask, _$identity);

  /// Serializes this ChapterTask to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ChapterTask;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ChapterTask&&(identical(other.chapterId, _this.chapterId) || other.chapterId == _this.chapterId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.totalPages, _this.totalPages) || other.totalPages == _this.totalPages)&&(identical(other.downloadedPages, _this.downloadedPages) || other.downloadedPages == _this.downloadedPages)&&(identical(other.errorMessage, _this.errorMessage) || other.errorMessage == _this.errorMessage)&&(identical(other.archivedAt, _this.archivedAt) || other.archivedAt == _this.archivedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ChapterTask;
  return Object.hash(runtimeType,_this.chapterId,_this.title,_this.status,_this.totalPages,_this.downloadedPages,_this.errorMessage,_this.archivedAt);
}

@override
String toString() {
  final _this = this as ChapterTask;
  return 'ChapterTask(chapterId: ${_this.chapterId}, title: ${_this.title}, status: ${_this.status}, totalPages: ${_this.totalPages}, downloadedPages: ${_this.downloadedPages}, errorMessage: ${_this.errorMessage}, archivedAt: ${_this.archivedAt})';
}


}

/// @nodoc
abstract mixin class $ChapterTaskCopyWith<$Res>  {
  factory $ChapterTaskCopyWith(ChapterTask value, $Res Function(ChapterTask) _then) = _$ChapterTaskCopyWithImpl;
@useResult
$Res call({
 String chapterId, String title, ArchiveTaskStatus status, int totalPages, int downloadedPages, String? errorMessage, DateTime? archivedAt
});




}
/// @nodoc
class _$ChapterTaskCopyWithImpl<$Res>
    implements $ChapterTaskCopyWith<$Res> {
  _$ChapterTaskCopyWithImpl(this._self, this._then);

  final ChapterTask _self;
  final $Res Function(ChapterTask) _then;

/// Create a copy of ChapterTask
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? chapterId = null,Object? title = null,Object? status = null,Object? totalPages = null,Object? downloadedPages = null,Object? errorMessage = freezed,Object? archivedAt = freezed,}) {
  return _then(ChapterTask(
chapterId: null == chapterId ? _self.chapterId : chapterId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ArchiveTaskStatus,totalPages: null == totalPages ? _self.totalPages : totalPages // ignore: cast_nullable_to_non_nullable
as int,downloadedPages: null == downloadedPages ? _self.downloadedPages : downloadedPages // ignore: cast_nullable_to_non_nullable
as int,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,archivedAt: freezed == archivedAt ? _self.archivedAt : archivedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [ChapterTask].
extension ChapterTaskPatterns on ChapterTask {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ChapterTask value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ChapterTask() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ChapterTask value)  $default,){
final _that = this;
switch (_that) {
case _ChapterTask():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ChapterTask value)?  $default,){
final _that = this;
switch (_that) {
case _ChapterTask() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String chapterId,  String title,  ArchiveTaskStatus status,  int totalPages,  int downloadedPages,  String? errorMessage,  DateTime? archivedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ChapterTask() when $default != null:
return $default(_that.chapterId,_that.title,_that.status,_that.totalPages,_that.downloadedPages,_that.errorMessage,_that.archivedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String chapterId,  String title,  ArchiveTaskStatus status,  int totalPages,  int downloadedPages,  String? errorMessage,  DateTime? archivedAt)  $default,) {final _that = this;
switch (_that) {
case _ChapterTask():
return $default(_that.chapterId,_that.title,_that.status,_that.totalPages,_that.downloadedPages,_that.errorMessage,_that.archivedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String chapterId,  String title,  ArchiveTaskStatus status,  int totalPages,  int downloadedPages,  String? errorMessage,  DateTime? archivedAt)?  $default,) {final _that = this;
switch (_that) {
case _ChapterTask() when $default != null:
return $default(_that.chapterId,_that.title,_that.status,_that.totalPages,_that.downloadedPages,_that.errorMessage,_that.archivedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ChapterTask implements ChapterTask {
  const _ChapterTask({required this.chapterId, required this.title, this.status = ArchiveTaskStatus.queued, this.totalPages = 0, this.downloadedPages = 0, this.errorMessage, this.archivedAt});
  factory _ChapterTask.fromJson(Map<String, dynamic> json) => _$ChapterTaskFromJson(json);

@override final  String chapterId;
@override final  String title;
@override@JsonKey() final  ArchiveTaskStatus status;
@override@JsonKey() final  int totalPages;
@override@JsonKey() final  int downloadedPages;
@override final  String? errorMessage;
@override final  DateTime? archivedAt;

/// Create a copy of ChapterTask
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ChapterTaskCopyWith<_ChapterTask> get copyWith => __$ChapterTaskCopyWithImpl<_ChapterTask>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ChapterTaskToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ChapterTask&&(identical(other.chapterId, chapterId) || other.chapterId == chapterId)&&(identical(other.title, title) || other.title == title)&&(identical(other.status, status) || other.status == status)&&(identical(other.totalPages, totalPages) || other.totalPages == totalPages)&&(identical(other.downloadedPages, downloadedPages) || other.downloadedPages == downloadedPages)&&(identical(other.errorMessage, errorMessage) || other.errorMessage == errorMessage)&&(identical(other.archivedAt, archivedAt) || other.archivedAt == archivedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,chapterId,title,status,totalPages,downloadedPages,errorMessage,archivedAt);
}

@override
String toString() {
    return 'ChapterTask(chapterId: $chapterId, title: $title, status: $status, totalPages: $totalPages, downloadedPages: $downloadedPages, errorMessage: $errorMessage, archivedAt: $archivedAt)';
}


}

/// @nodoc
abstract mixin class _$ChapterTaskCopyWith<$Res> implements $ChapterTaskCopyWith<$Res> {
  factory _$ChapterTaskCopyWith(_ChapterTask value, $Res Function(_ChapterTask) _then) = __$ChapterTaskCopyWithImpl;
@override @useResult
$Res call({
 String chapterId, String title, ArchiveTaskStatus status, int totalPages, int downloadedPages, String? errorMessage, DateTime? archivedAt
});




}
/// @nodoc
class __$ChapterTaskCopyWithImpl<$Res>
    implements _$ChapterTaskCopyWith<$Res> {
  __$ChapterTaskCopyWithImpl(this._self, this._then);

  final _ChapterTask _self;
  final $Res Function(_ChapterTask) _then;

/// Create a copy of ChapterTask
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? chapterId = null,Object? title = null,Object? status = null,Object? totalPages = null,Object? downloadedPages = null,Object? errorMessage = freezed,Object? archivedAt = freezed,}) {
  return _then(_ChapterTask(
chapterId: null == chapterId ? _self.chapterId : chapterId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ArchiveTaskStatus,totalPages: null == totalPages ? _self.totalPages : totalPages // ignore: cast_nullable_to_non_nullable
as int,downloadedPages: null == downloadedPages ? _self.downloadedPages : downloadedPages // ignore: cast_nullable_to_non_nullable
as int,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,archivedAt: freezed == archivedAt ? _self.archivedAt : archivedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}


/// @nodoc
mixin _$ArchiveTask {

 String get providerId; String get comicId; String get comicTitle; String get coverUrl; ArchiveTaskStatus get status; Map<String, ChapterTask> get chapters; String? get errorMessage; DateTime? get createdAt; DateTime? get updatedAt;
/// Create a copy of ArchiveTask
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ArchiveTaskCopyWith<ArchiveTask> get copyWith => _$ArchiveTaskCopyWithImpl<ArchiveTask>(this as ArchiveTask, _$identity);

  /// Serializes this ArchiveTask to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ArchiveTask;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ArchiveTask&&(identical(other.providerId, _this.providerId) || other.providerId == _this.providerId)&&(identical(other.comicId, _this.comicId) || other.comicId == _this.comicId)&&(identical(other.comicTitle, _this.comicTitle) || other.comicTitle == _this.comicTitle)&&(identical(other.coverUrl, _this.coverUrl) || other.coverUrl == _this.coverUrl)&&(identical(other.status, _this.status) || other.status == _this.status)&&const DeepCollectionEquality().equals(other.chapters, _this.chapters)&&(identical(other.errorMessage, _this.errorMessage) || other.errorMessage == _this.errorMessage)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ArchiveTask;
  return Object.hash(runtimeType,_this.providerId,_this.comicId,_this.comicTitle,_this.coverUrl,_this.status,const DeepCollectionEquality().hash(_this.chapters),_this.errorMessage,_this.createdAt,_this.updatedAt);
}

@override
String toString() {
  final _this = this as ArchiveTask;
  return 'ArchiveTask(providerId: ${_this.providerId}, comicId: ${_this.comicId}, comicTitle: ${_this.comicTitle}, coverUrl: ${_this.coverUrl}, status: ${_this.status}, chapters: ${_this.chapters}, errorMessage: ${_this.errorMessage}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt})';
}


}

/// @nodoc
abstract mixin class $ArchiveTaskCopyWith<$Res>  {
  factory $ArchiveTaskCopyWith(ArchiveTask value, $Res Function(ArchiveTask) _then) = _$ArchiveTaskCopyWithImpl;
@useResult
$Res call({
 String providerId, String comicId, String comicTitle, String coverUrl, ArchiveTaskStatus status, Map<String, ChapterTask> chapters, String? errorMessage, DateTime? createdAt, DateTime? updatedAt
});




}
/// @nodoc
class _$ArchiveTaskCopyWithImpl<$Res>
    implements $ArchiveTaskCopyWith<$Res> {
  _$ArchiveTaskCopyWithImpl(this._self, this._then);

  final ArchiveTask _self;
  final $Res Function(ArchiveTask) _then;

/// Create a copy of ArchiveTask
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? providerId = null,Object? comicId = null,Object? comicTitle = null,Object? coverUrl = null,Object? status = null,Object? chapters = null,Object? errorMessage = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,}) {
  return _then(ArchiveTask(
providerId: null == providerId ? _self.providerId : providerId // ignore: cast_nullable_to_non_nullable
as String,comicId: null == comicId ? _self.comicId : comicId // ignore: cast_nullable_to_non_nullable
as String,comicTitle: null == comicTitle ? _self.comicTitle : comicTitle // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ArchiveTaskStatus,chapters: null == chapters ? _self.chapters : chapters // ignore: cast_nullable_to_non_nullable
as Map<String, ChapterTask>,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [ArchiveTask].
extension ArchiveTaskPatterns on ArchiveTask {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ArchiveTask value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ArchiveTask() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ArchiveTask value)  $default,){
final _that = this;
switch (_that) {
case _ArchiveTask():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ArchiveTask value)?  $default,){
final _that = this;
switch (_that) {
case _ArchiveTask() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String providerId,  String comicId,  String comicTitle,  String coverUrl,  ArchiveTaskStatus status,  Map<String, ChapterTask> chapters,  String? errorMessage,  DateTime? createdAt,  DateTime? updatedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ArchiveTask() when $default != null:
return $default(_that.providerId,_that.comicId,_that.comicTitle,_that.coverUrl,_that.status,_that.chapters,_that.errorMessage,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String providerId,  String comicId,  String comicTitle,  String coverUrl,  ArchiveTaskStatus status,  Map<String, ChapterTask> chapters,  String? errorMessage,  DateTime? createdAt,  DateTime? updatedAt)  $default,) {final _that = this;
switch (_that) {
case _ArchiveTask():
return $default(_that.providerId,_that.comicId,_that.comicTitle,_that.coverUrl,_that.status,_that.chapters,_that.errorMessage,_that.createdAt,_that.updatedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String providerId,  String comicId,  String comicTitle,  String coverUrl,  ArchiveTaskStatus status,  Map<String, ChapterTask> chapters,  String? errorMessage,  DateTime? createdAt,  DateTime? updatedAt)?  $default,) {final _that = this;
switch (_that) {
case _ArchiveTask() when $default != null:
return $default(_that.providerId,_that.comicId,_that.comicTitle,_that.coverUrl,_that.status,_that.chapters,_that.errorMessage,_that.createdAt,_that.updatedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ArchiveTask extends ArchiveTask {
  const _ArchiveTask({required this.providerId, required this.comicId, this.comicTitle = '', this.coverUrl = '', this.status = ArchiveTaskStatus.queued,  Map<String, ChapterTask> chapters = const {}, this.errorMessage, this.createdAt, this.updatedAt}): _chapters = chapters,super._();
  factory _ArchiveTask.fromJson(Map<String, dynamic> json) => _$ArchiveTaskFromJson(json);

@override final  String providerId;
@override final  String comicId;
@override@JsonKey() final  String comicTitle;
@override@JsonKey() final  String coverUrl;
@override@JsonKey() final  ArchiveTaskStatus status;
 final  Map<String, ChapterTask> _chapters;
@override@JsonKey() Map<String, ChapterTask> get chapters {
  if (_chapters is EqualUnmodifiableMapView) return _chapters;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_chapters);
}

@override final  String? errorMessage;
@override final  DateTime? createdAt;
@override final  DateTime? updatedAt;

/// Create a copy of ArchiveTask
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ArchiveTaskCopyWith<_ArchiveTask> get copyWith => __$ArchiveTaskCopyWithImpl<_ArchiveTask>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ArchiveTaskToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ArchiveTask&&(identical(other.providerId, providerId) || other.providerId == providerId)&&(identical(other.comicId, comicId) || other.comicId == comicId)&&(identical(other.comicTitle, comicTitle) || other.comicTitle == comicTitle)&&(identical(other.coverUrl, coverUrl) || other.coverUrl == coverUrl)&&(identical(other.status, status) || other.status == status)&&const DeepCollectionEquality().equals(other.chapters, _chapters)&&(identical(other.errorMessage, errorMessage) || other.errorMessage == errorMessage)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,providerId,comicId,comicTitle,coverUrl,status,const DeepCollectionEquality().hash(_chapters),errorMessage,createdAt,updatedAt);
}

@override
String toString() {
    return 'ArchiveTask(providerId: $providerId, comicId: $comicId, comicTitle: $comicTitle, coverUrl: $coverUrl, status: $status, chapters: $chapters, errorMessage: $errorMessage, createdAt: $createdAt, updatedAt: $updatedAt)';
}


}

/// @nodoc
abstract mixin class _$ArchiveTaskCopyWith<$Res> implements $ArchiveTaskCopyWith<$Res> {
  factory _$ArchiveTaskCopyWith(_ArchiveTask value, $Res Function(_ArchiveTask) _then) = __$ArchiveTaskCopyWithImpl;
@override @useResult
$Res call({
 String providerId, String comicId, String comicTitle, String coverUrl, ArchiveTaskStatus status, Map<String, ChapterTask> chapters, String? errorMessage, DateTime? createdAt, DateTime? updatedAt
});




}
/// @nodoc
class __$ArchiveTaskCopyWithImpl<$Res>
    implements _$ArchiveTaskCopyWith<$Res> {
  __$ArchiveTaskCopyWithImpl(this._self, this._then);

  final _ArchiveTask _self;
  final $Res Function(_ArchiveTask) _then;

/// Create a copy of ArchiveTask
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? providerId = null,Object? comicId = null,Object? comicTitle = null,Object? coverUrl = null,Object? status = null,Object? chapters = null,Object? errorMessage = freezed,Object? createdAt = freezed,Object? updatedAt = freezed,}) {
  return _then(_ArchiveTask(
providerId: null == providerId ? _self.providerId : providerId // ignore: cast_nullable_to_non_nullable
as String,comicId: null == comicId ? _self.comicId : comicId // ignore: cast_nullable_to_non_nullable
as String,comicTitle: null == comicTitle ? _self.comicTitle : comicTitle // ignore: cast_nullable_to_non_nullable
as String,coverUrl: null == coverUrl ? _self.coverUrl : coverUrl // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ArchiveTaskStatus,chapters: null == chapters ? _self._chapters : chapters // ignore: cast_nullable_to_non_nullable
as Map<String, ChapterTask>,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime?,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
