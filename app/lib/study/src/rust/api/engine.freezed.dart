// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'engine.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$EngineError {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EngineError);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'EngineError()';
}


}

/// @nodoc
class $EngineErrorCopyWith<$Res>  {
$EngineErrorCopyWith(EngineError _, $Res Function(EngineError) __);
}


/// Adds pattern-matching-related methods to [EngineError].
extension EngineErrorPatterns on EngineError {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( EngineError_ReviewBeforeLastReview value)?  reviewBeforeLastReview,TResult Function( EngineError_UnknownRating value)?  unknownRating,TResult Function( EngineError_NonFinite value)?  nonFinite,TResult Function( EngineError_OutOfRange value)?  outOfRange,required TResult orElse(),}){
final _that = this;
switch (_that) {
case EngineError_ReviewBeforeLastReview() when reviewBeforeLastReview != null:
return reviewBeforeLastReview(_that);case EngineError_UnknownRating() when unknownRating != null:
return unknownRating(_that);case EngineError_NonFinite() when nonFinite != null:
return nonFinite(_that);case EngineError_OutOfRange() when outOfRange != null:
return outOfRange(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( EngineError_ReviewBeforeLastReview value)  reviewBeforeLastReview,required TResult Function( EngineError_UnknownRating value)  unknownRating,required TResult Function( EngineError_NonFinite value)  nonFinite,required TResult Function( EngineError_OutOfRange value)  outOfRange,}){
final _that = this;
switch (_that) {
case EngineError_ReviewBeforeLastReview():
return reviewBeforeLastReview(_that);case EngineError_UnknownRating():
return unknownRating(_that);case EngineError_NonFinite():
return nonFinite(_that);case EngineError_OutOfRange():
return outOfRange(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( EngineError_ReviewBeforeLastReview value)?  reviewBeforeLastReview,TResult? Function( EngineError_UnknownRating value)?  unknownRating,TResult? Function( EngineError_NonFinite value)?  nonFinite,TResult? Function( EngineError_OutOfRange value)?  outOfRange,}){
final _that = this;
switch (_that) {
case EngineError_ReviewBeforeLastReview() when reviewBeforeLastReview != null:
return reviewBeforeLastReview(_that);case EngineError_UnknownRating() when unknownRating != null:
return unknownRating(_that);case EngineError_NonFinite() when nonFinite != null:
return nonFinite(_that);case EngineError_OutOfRange() when outOfRange != null:
return outOfRange(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( PlatformInt64 lastReview,  PlatformInt64 review)?  reviewBeforeLastReview,TResult Function( int value)?  unknownRating,TResult Function( Quantity quantity)?  nonFinite,TResult Function( Quantity quantity,  double value)?  outOfRange,required TResult orElse(),}) {final _that = this;
switch (_that) {
case EngineError_ReviewBeforeLastReview() when reviewBeforeLastReview != null:
return reviewBeforeLastReview(_that.lastReview,_that.review);case EngineError_UnknownRating() when unknownRating != null:
return unknownRating(_that.value);case EngineError_NonFinite() when nonFinite != null:
return nonFinite(_that.quantity);case EngineError_OutOfRange() when outOfRange != null:
return outOfRange(_that.quantity,_that.value);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( PlatformInt64 lastReview,  PlatformInt64 review)  reviewBeforeLastReview,required TResult Function( int value)  unknownRating,required TResult Function( Quantity quantity)  nonFinite,required TResult Function( Quantity quantity,  double value)  outOfRange,}) {final _that = this;
switch (_that) {
case EngineError_ReviewBeforeLastReview():
return reviewBeforeLastReview(_that.lastReview,_that.review);case EngineError_UnknownRating():
return unknownRating(_that.value);case EngineError_NonFinite():
return nonFinite(_that.quantity);case EngineError_OutOfRange():
return outOfRange(_that.quantity,_that.value);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( PlatformInt64 lastReview,  PlatformInt64 review)?  reviewBeforeLastReview,TResult? Function( int value)?  unknownRating,TResult? Function( Quantity quantity)?  nonFinite,TResult? Function( Quantity quantity,  double value)?  outOfRange,}) {final _that = this;
switch (_that) {
case EngineError_ReviewBeforeLastReview() when reviewBeforeLastReview != null:
return reviewBeforeLastReview(_that.lastReview,_that.review);case EngineError_UnknownRating() when unknownRating != null:
return unknownRating(_that.value);case EngineError_NonFinite() when nonFinite != null:
return nonFinite(_that.quantity);case EngineError_OutOfRange() when outOfRange != null:
return outOfRange(_that.quantity,_that.value);case _:
  return null;

}
}

}

/// @nodoc


class EngineError_ReviewBeforeLastReview extends EngineError {
  const EngineError_ReviewBeforeLastReview({required this.lastReview, required this.review}): super._();
  

/// The card's last review.
 final  PlatformInt64 lastReview;
/// The refused review time.
 final  PlatformInt64 review;

/// Create a copy of EngineError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EngineError_ReviewBeforeLastReviewCopyWith<EngineError_ReviewBeforeLastReview> get copyWith => _$EngineError_ReviewBeforeLastReviewCopyWithImpl<EngineError_ReviewBeforeLastReview>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EngineError_ReviewBeforeLastReview&&(identical(other.lastReview, lastReview) || other.lastReview == lastReview)&&(identical(other.review, review) || other.review == review));
}


@override
int get hashCode {
    return Object.hash(runtimeType,lastReview,review);
}

@override
String toString() {
    return 'EngineError.reviewBeforeLastReview(lastReview: $lastReview, review: $review)';
}


}

/// @nodoc
abstract mixin class $EngineError_ReviewBeforeLastReviewCopyWith<$Res> implements $EngineErrorCopyWith<$Res> {
  factory $EngineError_ReviewBeforeLastReviewCopyWith(EngineError_ReviewBeforeLastReview value, $Res Function(EngineError_ReviewBeforeLastReview) _then) = _$EngineError_ReviewBeforeLastReviewCopyWithImpl;
@useResult
$Res call({
 PlatformInt64 lastReview, PlatformInt64 review
});




}
/// @nodoc
class _$EngineError_ReviewBeforeLastReviewCopyWithImpl<$Res>
    implements $EngineError_ReviewBeforeLastReviewCopyWith<$Res> {
  _$EngineError_ReviewBeforeLastReviewCopyWithImpl(this._self, this._then);

  final EngineError_ReviewBeforeLastReview _self;
  final $Res Function(EngineError_ReviewBeforeLastReview) _then;

/// Create a copy of EngineError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? lastReview = null,Object? review = null,}) {
  return _then(EngineError_ReviewBeforeLastReview(
lastReview: null == lastReview ? _self.lastReview : lastReview // ignore: cast_nullable_to_non_nullable
as PlatformInt64,review: null == review ? _self.review : review // ignore: cast_nullable_to_non_nullable
as PlatformInt64,
  ));
}


}

/// @nodoc


class EngineError_UnknownRating extends EngineError {
  const EngineError_UnknownRating({required this.value}): super._();
  

/// The refused number.
 final  int value;

/// Create a copy of EngineError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EngineError_UnknownRatingCopyWith<EngineError_UnknownRating> get copyWith => _$EngineError_UnknownRatingCopyWithImpl<EngineError_UnknownRating>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EngineError_UnknownRating&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,value);
}

@override
String toString() {
    return 'EngineError.unknownRating(value: $value)';
}


}

/// @nodoc
abstract mixin class $EngineError_UnknownRatingCopyWith<$Res> implements $EngineErrorCopyWith<$Res> {
  factory $EngineError_UnknownRatingCopyWith(EngineError_UnknownRating value, $Res Function(EngineError_UnknownRating) _then) = _$EngineError_UnknownRatingCopyWithImpl;
@useResult
$Res call({
 int value
});




}
/// @nodoc
class _$EngineError_UnknownRatingCopyWithImpl<$Res>
    implements $EngineError_UnknownRatingCopyWith<$Res> {
  _$EngineError_UnknownRatingCopyWithImpl(this._self, this._then);

  final EngineError_UnknownRating _self;
  final $Res Function(EngineError_UnknownRating) _then;

/// Create a copy of EngineError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? value = null,}) {
  return _then(EngineError_UnknownRating(
value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc


class EngineError_NonFinite extends EngineError {
  const EngineError_NonFinite({required this.quantity}): super._();
  

/// The quantity given.
 final  Quantity quantity;

/// Create a copy of EngineError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EngineError_NonFiniteCopyWith<EngineError_NonFinite> get copyWith => _$EngineError_NonFiniteCopyWithImpl<EngineError_NonFinite>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EngineError_NonFinite&&(identical(other.quantity, quantity) || other.quantity == quantity));
}


@override
int get hashCode {
    return Object.hash(runtimeType,quantity);
}

@override
String toString() {
    return 'EngineError.nonFinite(quantity: $quantity)';
}


}

/// @nodoc
abstract mixin class $EngineError_NonFiniteCopyWith<$Res> implements $EngineErrorCopyWith<$Res> {
  factory $EngineError_NonFiniteCopyWith(EngineError_NonFinite value, $Res Function(EngineError_NonFinite) _then) = _$EngineError_NonFiniteCopyWithImpl;
@useResult
$Res call({
 Quantity quantity
});




}
/// @nodoc
class _$EngineError_NonFiniteCopyWithImpl<$Res>
    implements $EngineError_NonFiniteCopyWith<$Res> {
  _$EngineError_NonFiniteCopyWithImpl(this._self, this._then);

  final EngineError_NonFinite _self;
  final $Res Function(EngineError_NonFinite) _then;

/// Create a copy of EngineError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? quantity = null,}) {
  return _then(EngineError_NonFinite(
quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as Quantity,
  ));
}


}

/// @nodoc


class EngineError_OutOfRange extends EngineError {
  const EngineError_OutOfRange({required this.quantity, required this.value}): super._();
  

/// The quantity given.
 final  Quantity quantity;
/// The refused value.
 final  double value;

/// Create a copy of EngineError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$EngineError_OutOfRangeCopyWith<EngineError_OutOfRange> get copyWith => _$EngineError_OutOfRangeCopyWithImpl<EngineError_OutOfRange>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is EngineError_OutOfRange&&(identical(other.quantity, quantity) || other.quantity == quantity)&&(identical(other.value, value) || other.value == value));
}


@override
int get hashCode {
    return Object.hash(runtimeType,quantity,value);
}

@override
String toString() {
    return 'EngineError.outOfRange(quantity: $quantity, value: $value)';
}


}

/// @nodoc
abstract mixin class $EngineError_OutOfRangeCopyWith<$Res> implements $EngineErrorCopyWith<$Res> {
  factory $EngineError_OutOfRangeCopyWith(EngineError_OutOfRange value, $Res Function(EngineError_OutOfRange) _then) = _$EngineError_OutOfRangeCopyWithImpl;
@useResult
$Res call({
 Quantity quantity, double value
});




}
/// @nodoc
class _$EngineError_OutOfRangeCopyWithImpl<$Res>
    implements $EngineError_OutOfRangeCopyWith<$Res> {
  _$EngineError_OutOfRangeCopyWithImpl(this._self, this._then);

  final EngineError_OutOfRange _self;
  final $Res Function(EngineError_OutOfRange) _then;

/// Create a copy of EngineError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? quantity = null,Object? value = null,}) {
  return _then(EngineError_OutOfRange(
quantity: null == quantity ? _self.quantity : quantity // ignore: cast_nullable_to_non_nullable
as Quantity,value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}

/// @nodoc
mixin _$MemoryParts {

/// Days until retrievability falls to 0.9.
 double get stability;/// Difficulty, from 1 to 10.
 double get difficulty;/// Time of the card's last review.
 PlatformInt64 get lastReview;
/// Create a copy of MemoryParts
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MemoryPartsCopyWith<MemoryParts> get copyWith => _$MemoryPartsCopyWithImpl<MemoryParts>(this as MemoryParts, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MemoryParts;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MemoryParts&&(identical(other.stability, _this.stability) || other.stability == _this.stability)&&(identical(other.difficulty, _this.difficulty) || other.difficulty == _this.difficulty)&&(identical(other.lastReview, _this.lastReview) || other.lastReview == _this.lastReview));
}


@override
int get hashCode {
  final _this = this as MemoryParts;
  return Object.hash(runtimeType,_this.stability,_this.difficulty,_this.lastReview);
}

@override
String toString() {
  final _this = this as MemoryParts;
  return 'MemoryParts(stability: ${_this.stability}, difficulty: ${_this.difficulty}, lastReview: ${_this.lastReview})';
}


}

/// @nodoc
abstract mixin class $MemoryPartsCopyWith<$Res>  {
  factory $MemoryPartsCopyWith(MemoryParts value, $Res Function(MemoryParts) _then) = _$MemoryPartsCopyWithImpl;
@useResult
$Res call({
 double stability, double difficulty, PlatformInt64 lastReview
});




}
/// @nodoc
class _$MemoryPartsCopyWithImpl<$Res>
    implements $MemoryPartsCopyWith<$Res> {
  _$MemoryPartsCopyWithImpl(this._self, this._then);

  final MemoryParts _self;
  final $Res Function(MemoryParts) _then;

/// Create a copy of MemoryParts
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? stability = null,Object? difficulty = null,Object? lastReview = null,}) {
  return _then(_self.copyWith(
stability: null == stability ? _self.stability : stability // ignore: cast_nullable_to_non_nullable
as double,difficulty: null == difficulty ? _self.difficulty : difficulty // ignore: cast_nullable_to_non_nullable
as double,lastReview: null == lastReview ? _self.lastReview : lastReview // ignore: cast_nullable_to_non_nullable
as PlatformInt64,
  ));
}

}


/// Adds pattern-matching-related methods to [MemoryParts].
extension MemoryPartsPatterns on MemoryParts {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( MemoryParts_Fsrs6 value)?  fsrs6,TResult Function( MemoryParts_Fsrs7 value)?  fsrs7,required TResult orElse(),}){
final _that = this;
switch (_that) {
case MemoryParts_Fsrs6() when fsrs6 != null:
return fsrs6(_that);case MemoryParts_Fsrs7() when fsrs7 != null:
return fsrs7(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( MemoryParts_Fsrs6 value)  fsrs6,required TResult Function( MemoryParts_Fsrs7 value)  fsrs7,}){
final _that = this;
switch (_that) {
case MemoryParts_Fsrs6():
return fsrs6(_that);case MemoryParts_Fsrs7():
return fsrs7(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( MemoryParts_Fsrs6 value)?  fsrs6,TResult? Function( MemoryParts_Fsrs7 value)?  fsrs7,}){
final _that = this;
switch (_that) {
case MemoryParts_Fsrs6() when fsrs6 != null:
return fsrs6(_that);case MemoryParts_Fsrs7() when fsrs7 != null:
return fsrs7(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( double stability,  double difficulty,  PlatformInt64 lastReview)?  fsrs6,TResult Function( double stability,  double stabilityFast,  double difficulty,  PlatformInt64 lastReview)?  fsrs7,required TResult orElse(),}) {final _that = this;
switch (_that) {
case MemoryParts_Fsrs6() when fsrs6 != null:
return fsrs6(_that.stability,_that.difficulty,_that.lastReview);case MemoryParts_Fsrs7() when fsrs7 != null:
return fsrs7(_that.stability,_that.stabilityFast,_that.difficulty,_that.lastReview);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( double stability,  double difficulty,  PlatformInt64 lastReview)  fsrs6,required TResult Function( double stability,  double stabilityFast,  double difficulty,  PlatformInt64 lastReview)  fsrs7,}) {final _that = this;
switch (_that) {
case MemoryParts_Fsrs6():
return fsrs6(_that.stability,_that.difficulty,_that.lastReview);case MemoryParts_Fsrs7():
return fsrs7(_that.stability,_that.stabilityFast,_that.difficulty,_that.lastReview);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( double stability,  double difficulty,  PlatformInt64 lastReview)?  fsrs6,TResult? Function( double stability,  double stabilityFast,  double difficulty,  PlatformInt64 lastReview)?  fsrs7,}) {final _that = this;
switch (_that) {
case MemoryParts_Fsrs6() when fsrs6 != null:
return fsrs6(_that.stability,_that.difficulty,_that.lastReview);case MemoryParts_Fsrs7() when fsrs7 != null:
return fsrs7(_that.stability,_that.stabilityFast,_that.difficulty,_that.lastReview);case _:
  return null;

}
}

}

/// @nodoc


class MemoryParts_Fsrs6 extends MemoryParts {
  const MemoryParts_Fsrs6({required this.stability, required this.difficulty, required this.lastReview}): super._();
  

/// Days until retrievability falls to 0.9.
@override final  double stability;
/// Difficulty, from 1 to 10.
@override final  double difficulty;
/// Time of the card's last review.
@override final  PlatformInt64 lastReview;

/// Create a copy of MemoryParts
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MemoryParts_Fsrs6CopyWith<MemoryParts_Fsrs6> get copyWith => _$MemoryParts_Fsrs6CopyWithImpl<MemoryParts_Fsrs6>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MemoryParts_Fsrs6&&(identical(other.stability, stability) || other.stability == stability)&&(identical(other.difficulty, difficulty) || other.difficulty == difficulty)&&(identical(other.lastReview, lastReview) || other.lastReview == lastReview));
}


@override
int get hashCode {
    return Object.hash(runtimeType,stability,difficulty,lastReview);
}

@override
String toString() {
    return 'MemoryParts.fsrs6(stability: $stability, difficulty: $difficulty, lastReview: $lastReview)';
}


}

/// @nodoc
abstract mixin class $MemoryParts_Fsrs6CopyWith<$Res> implements $MemoryPartsCopyWith<$Res> {
  factory $MemoryParts_Fsrs6CopyWith(MemoryParts_Fsrs6 value, $Res Function(MemoryParts_Fsrs6) _then) = _$MemoryParts_Fsrs6CopyWithImpl;
@override @useResult
$Res call({
 double stability, double difficulty, PlatformInt64 lastReview
});




}
/// @nodoc
class _$MemoryParts_Fsrs6CopyWithImpl<$Res>
    implements $MemoryParts_Fsrs6CopyWith<$Res> {
  _$MemoryParts_Fsrs6CopyWithImpl(this._self, this._then);

  final MemoryParts_Fsrs6 _self;
  final $Res Function(MemoryParts_Fsrs6) _then;

/// Create a copy of MemoryParts
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? stability = null,Object? difficulty = null,Object? lastReview = null,}) {
  return _then(MemoryParts_Fsrs6(
stability: null == stability ? _self.stability : stability // ignore: cast_nullable_to_non_nullable
as double,difficulty: null == difficulty ? _self.difficulty : difficulty // ignore: cast_nullable_to_non_nullable
as double,lastReview: null == lastReview ? _self.lastReview : lastReview // ignore: cast_nullable_to_non_nullable
as PlatformInt64,
  ));
}


}

/// @nodoc


class MemoryParts_Fsrs7 extends MemoryParts {
  const MemoryParts_Fsrs7({required this.stability, required this.stabilityFast, required this.difficulty, required this.lastReview}): super._();
  

/// The slow stability, in days.
@override final  double stability;
/// The fast stability, in days.
 final  double stabilityFast;
/// Difficulty, from 1 to 10.
@override final  double difficulty;
/// Time of the card's last review.
@override final  PlatformInt64 lastReview;

/// Create a copy of MemoryParts
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MemoryParts_Fsrs7CopyWith<MemoryParts_Fsrs7> get copyWith => _$MemoryParts_Fsrs7CopyWithImpl<MemoryParts_Fsrs7>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is MemoryParts_Fsrs7&&(identical(other.stability, stability) || other.stability == stability)&&(identical(other.stabilityFast, stabilityFast) || other.stabilityFast == stabilityFast)&&(identical(other.difficulty, difficulty) || other.difficulty == difficulty)&&(identical(other.lastReview, lastReview) || other.lastReview == lastReview));
}


@override
int get hashCode {
    return Object.hash(runtimeType,stability,stabilityFast,difficulty,lastReview);
}

@override
String toString() {
    return 'MemoryParts.fsrs7(stability: $stability, stabilityFast: $stabilityFast, difficulty: $difficulty, lastReview: $lastReview)';
}


}

/// @nodoc
abstract mixin class $MemoryParts_Fsrs7CopyWith<$Res> implements $MemoryPartsCopyWith<$Res> {
  factory $MemoryParts_Fsrs7CopyWith(MemoryParts_Fsrs7 value, $Res Function(MemoryParts_Fsrs7) _then) = _$MemoryParts_Fsrs7CopyWithImpl;
@override @useResult
$Res call({
 double stability, double stabilityFast, double difficulty, PlatformInt64 lastReview
});




}
/// @nodoc
class _$MemoryParts_Fsrs7CopyWithImpl<$Res>
    implements $MemoryParts_Fsrs7CopyWith<$Res> {
  _$MemoryParts_Fsrs7CopyWithImpl(this._self, this._then);

  final MemoryParts_Fsrs7 _self;
  final $Res Function(MemoryParts_Fsrs7) _then;

/// Create a copy of MemoryParts
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? stability = null,Object? stabilityFast = null,Object? difficulty = null,Object? lastReview = null,}) {
  return _then(MemoryParts_Fsrs7(
stability: null == stability ? _self.stability : stability // ignore: cast_nullable_to_non_nullable
as double,stabilityFast: null == stabilityFast ? _self.stabilityFast : stabilityFast // ignore: cast_nullable_to_non_nullable
as double,difficulty: null == difficulty ? _self.difficulty : difficulty // ignore: cast_nullable_to_non_nullable
as double,lastReview: null == lastReview ? _self.lastReview : lastReview // ignore: cast_nullable_to_non_nullable
as PlatformInt64,
  ));
}


}

// dart format on
