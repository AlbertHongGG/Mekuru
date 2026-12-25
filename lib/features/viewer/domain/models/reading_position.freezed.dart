// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'reading_position.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ReadingPosition {

 int get pageIndex; double get pageOffsetRatio; ReadingAnchorEdge get anchorEdge;
/// Create a copy of ReadingPosition
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReadingPositionCopyWith<ReadingPosition> get copyWith => _$ReadingPositionCopyWithImpl<ReadingPosition>(this as ReadingPosition, _$identity);

  /// Serializes this ReadingPosition to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ReadingPosition;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReadingPosition&&(identical(other.pageIndex, _this.pageIndex) || other.pageIndex == _this.pageIndex)&&(identical(other.pageOffsetRatio, _this.pageOffsetRatio) || other.pageOffsetRatio == _this.pageOffsetRatio)&&(identical(other.anchorEdge, _this.anchorEdge) || other.anchorEdge == _this.anchorEdge));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ReadingPosition;
  return Object.hash(runtimeType,_this.pageIndex,_this.pageOffsetRatio,_this.anchorEdge);
}

@override
String toString() {
  final _this = this as ReadingPosition;
  return 'ReadingPosition(pageIndex: ${_this.pageIndex}, pageOffsetRatio: ${_this.pageOffsetRatio}, anchorEdge: ${_this.anchorEdge})';
}


}

/// @nodoc
abstract mixin class $ReadingPositionCopyWith<$Res>  {
  factory $ReadingPositionCopyWith(ReadingPosition value, $Res Function(ReadingPosition) _then) = _$ReadingPositionCopyWithImpl;
@useResult
$Res call({
 int pageIndex, double pageOffsetRatio, ReadingAnchorEdge anchorEdge
});




}
/// @nodoc
class _$ReadingPositionCopyWithImpl<$Res>
    implements $ReadingPositionCopyWith<$Res> {
  _$ReadingPositionCopyWithImpl(this._self, this._then);

  final ReadingPosition _self;
  final $Res Function(ReadingPosition) _then;

/// Create a copy of ReadingPosition
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? pageIndex = null,Object? pageOffsetRatio = null,Object? anchorEdge = null,}) {
  return _then(ReadingPosition(
pageIndex: null == pageIndex ? _self.pageIndex : pageIndex // ignore: cast_nullable_to_non_nullable
as int,pageOffsetRatio: null == pageOffsetRatio ? _self.pageOffsetRatio : pageOffsetRatio // ignore: cast_nullable_to_non_nullable
as double,anchorEdge: null == anchorEdge ? _self.anchorEdge : anchorEdge // ignore: cast_nullable_to_non_nullable
as ReadingAnchorEdge,
  ));
}

}


/// Adds pattern-matching-related methods to [ReadingPosition].
extension ReadingPositionPatterns on ReadingPosition {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReadingPosition value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReadingPosition() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReadingPosition value)  $default,){
final _that = this;
switch (_that) {
case _ReadingPosition():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReadingPosition value)?  $default,){
final _that = this;
switch (_that) {
case _ReadingPosition() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int pageIndex,  double pageOffsetRatio,  ReadingAnchorEdge anchorEdge)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReadingPosition() when $default != null:
return $default(_that.pageIndex,_that.pageOffsetRatio,_that.anchorEdge);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int pageIndex,  double pageOffsetRatio,  ReadingAnchorEdge anchorEdge)  $default,) {final _that = this;
switch (_that) {
case _ReadingPosition():
return $default(_that.pageIndex,_that.pageOffsetRatio,_that.anchorEdge);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int pageIndex,  double pageOffsetRatio,  ReadingAnchorEdge anchorEdge)?  $default,) {final _that = this;
switch (_that) {
case _ReadingPosition() when $default != null:
return $default(_that.pageIndex,_that.pageOffsetRatio,_that.anchorEdge);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReadingPosition extends ReadingPosition {
  const _ReadingPosition({required this.pageIndex, this.pageOffsetRatio = 0.0, this.anchorEdge = ReadingAnchorEdge.top}): super._();
  factory _ReadingPosition.fromJson(Map<String, dynamic> json) => _$ReadingPositionFromJson(json);

@override final  int pageIndex;
@override@JsonKey() final  double pageOffsetRatio;
@override@JsonKey() final  ReadingAnchorEdge anchorEdge;

/// Create a copy of ReadingPosition
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReadingPositionCopyWith<_ReadingPosition> get copyWith => __$ReadingPositionCopyWithImpl<_ReadingPosition>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReadingPositionToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReadingPosition&&(identical(other.pageIndex, pageIndex) || other.pageIndex == pageIndex)&&(identical(other.pageOffsetRatio, pageOffsetRatio) || other.pageOffsetRatio == pageOffsetRatio)&&(identical(other.anchorEdge, anchorEdge) || other.anchorEdge == anchorEdge));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,pageIndex,pageOffsetRatio,anchorEdge);
}

@override
String toString() {
    return 'ReadingPosition(pageIndex: $pageIndex, pageOffsetRatio: $pageOffsetRatio, anchorEdge: $anchorEdge)';
}


}

/// @nodoc
abstract mixin class _$ReadingPositionCopyWith<$Res> implements $ReadingPositionCopyWith<$Res> {
  factory _$ReadingPositionCopyWith(_ReadingPosition value, $Res Function(_ReadingPosition) _then) = __$ReadingPositionCopyWithImpl;
@override @useResult
$Res call({
 int pageIndex, double pageOffsetRatio, ReadingAnchorEdge anchorEdge
});




}
/// @nodoc
class __$ReadingPositionCopyWithImpl<$Res>
    implements _$ReadingPositionCopyWith<$Res> {
  __$ReadingPositionCopyWithImpl(this._self, this._then);

  final _ReadingPosition _self;
  final $Res Function(_ReadingPosition) _then;

/// Create a copy of ReadingPosition
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? pageIndex = null,Object? pageOffsetRatio = null,Object? anchorEdge = null,}) {
  return _then(_ReadingPosition(
pageIndex: null == pageIndex ? _self.pageIndex : pageIndex // ignore: cast_nullable_to_non_nullable
as int,pageOffsetRatio: null == pageOffsetRatio ? _self.pageOffsetRatio : pageOffsetRatio // ignore: cast_nullable_to_non_nullable
as double,anchorEdge: null == anchorEdge ? _self.anchorEdge : anchorEdge // ignore: cast_nullable_to_non_nullable
as ReadingAnchorEdge,
  ));
}


}

// dart format on
