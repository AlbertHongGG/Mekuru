// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'local_chapter_entity.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$LocalChapterEntity {

 String get chapterId; String get title; int get order; int get pageCount; DateTime? get archivedAt;
/// Create a copy of LocalChapterEntity
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalChapterEntityCopyWith<LocalChapterEntity> get copyWith => _$LocalChapterEntityCopyWithImpl<LocalChapterEntity>(this as LocalChapterEntity, _$identity);

  /// Serializes this LocalChapterEntity to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as LocalChapterEntity;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalChapterEntity&&(identical(other.chapterId, _this.chapterId) || other.chapterId == _this.chapterId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.order, _this.order) || other.order == _this.order)&&(identical(other.pageCount, _this.pageCount) || other.pageCount == _this.pageCount)&&(identical(other.archivedAt, _this.archivedAt) || other.archivedAt == _this.archivedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as LocalChapterEntity;
  return Object.hash(runtimeType,_this.chapterId,_this.title,_this.order,_this.pageCount,_this.archivedAt);
}

@override
String toString() {
  final _this = this as LocalChapterEntity;
  return 'LocalChapterEntity(chapterId: ${_this.chapterId}, title: ${_this.title}, order: ${_this.order}, pageCount: ${_this.pageCount}, archivedAt: ${_this.archivedAt})';
}


}

/// @nodoc
abstract mixin class $LocalChapterEntityCopyWith<$Res>  {
  factory $LocalChapterEntityCopyWith(LocalChapterEntity value, $Res Function(LocalChapterEntity) _then) = _$LocalChapterEntityCopyWithImpl;
@useResult
$Res call({
 String chapterId, String title, int order, int pageCount, DateTime? archivedAt
});




}
/// @nodoc
class _$LocalChapterEntityCopyWithImpl<$Res>
    implements $LocalChapterEntityCopyWith<$Res> {
  _$LocalChapterEntityCopyWithImpl(this._self, this._then);

  final LocalChapterEntity _self;
  final $Res Function(LocalChapterEntity) _then;

/// Create a copy of LocalChapterEntity
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? chapterId = null,Object? title = null,Object? order = null,Object? pageCount = null,Object? archivedAt = freezed,}) {
  return _then(LocalChapterEntity(
chapterId: null == chapterId ? _self.chapterId : chapterId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,order: null == order ? _self.order : order // ignore: cast_nullable_to_non_nullable
as int,pageCount: null == pageCount ? _self.pageCount : pageCount // ignore: cast_nullable_to_non_nullable
as int,archivedAt: freezed == archivedAt ? _self.archivedAt : archivedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalChapterEntity].
extension LocalChapterEntityPatterns on LocalChapterEntity {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalChapterEntity value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalChapterEntity() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalChapterEntity value)  $default,){
final _that = this;
switch (_that) {
case _LocalChapterEntity():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalChapterEntity value)?  $default,){
final _that = this;
switch (_that) {
case _LocalChapterEntity() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String chapterId,  String title,  int order,  int pageCount,  DateTime? archivedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalChapterEntity() when $default != null:
return $default(_that.chapterId,_that.title,_that.order,_that.pageCount,_that.archivedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String chapterId,  String title,  int order,  int pageCount,  DateTime? archivedAt)  $default,) {final _that = this;
switch (_that) {
case _LocalChapterEntity():
return $default(_that.chapterId,_that.title,_that.order,_that.pageCount,_that.archivedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String chapterId,  String title,  int order,  int pageCount,  DateTime? archivedAt)?  $default,) {final _that = this;
switch (_that) {
case _LocalChapterEntity() when $default != null:
return $default(_that.chapterId,_that.title,_that.order,_that.pageCount,_that.archivedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _LocalChapterEntity extends LocalChapterEntity {
  const _LocalChapterEntity({required this.chapterId, required this.title, required this.order, this.pageCount = 0, this.archivedAt}): super._();
  factory _LocalChapterEntity.fromJson(Map<String, dynamic> json) => _$LocalChapterEntityFromJson(json);

@override final  String chapterId;
@override final  String title;
@override final  int order;
@override@JsonKey() final  int pageCount;
@override final  DateTime? archivedAt;

/// Create a copy of LocalChapterEntity
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalChapterEntityCopyWith<_LocalChapterEntity> get copyWith => __$LocalChapterEntityCopyWithImpl<_LocalChapterEntity>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$LocalChapterEntityToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalChapterEntity&&(identical(other.chapterId, chapterId) || other.chapterId == chapterId)&&(identical(other.title, title) || other.title == title)&&(identical(other.order, order) || other.order == order)&&(identical(other.pageCount, pageCount) || other.pageCount == pageCount)&&(identical(other.archivedAt, archivedAt) || other.archivedAt == archivedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,chapterId,title,order,pageCount,archivedAt);
}

@override
String toString() {
    return 'LocalChapterEntity(chapterId: $chapterId, title: $title, order: $order, pageCount: $pageCount, archivedAt: $archivedAt)';
}


}

/// @nodoc
abstract mixin class _$LocalChapterEntityCopyWith<$Res> implements $LocalChapterEntityCopyWith<$Res> {
  factory _$LocalChapterEntityCopyWith(_LocalChapterEntity value, $Res Function(_LocalChapterEntity) _then) = __$LocalChapterEntityCopyWithImpl;
@override @useResult
$Res call({
 String chapterId, String title, int order, int pageCount, DateTime? archivedAt
});




}
/// @nodoc
class __$LocalChapterEntityCopyWithImpl<$Res>
    implements _$LocalChapterEntityCopyWith<$Res> {
  __$LocalChapterEntityCopyWithImpl(this._self, this._then);

  final _LocalChapterEntity _self;
  final $Res Function(_LocalChapterEntity) _then;

/// Create a copy of LocalChapterEntity
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? chapterId = null,Object? title = null,Object? order = null,Object? pageCount = null,Object? archivedAt = freezed,}) {
  return _then(_LocalChapterEntity(
chapterId: null == chapterId ? _self.chapterId : chapterId // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,order: null == order ? _self.order : order // ignore: cast_nullable_to_non_nullable
as int,pageCount: null == pageCount ? _self.pageCount : pageCount // ignore: cast_nullable_to_non_nullable
as int,archivedAt: freezed == archivedAt ? _self.archivedAt : archivedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
