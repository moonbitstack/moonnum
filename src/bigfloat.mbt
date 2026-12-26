// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Arbitrary-precision binary floating-point core type, rounding modes, and @moonknob context.

///|
/// What a `BigFloat` is.
///
/// A caller who matches on this has seen every value the type can hold, which is
/// the reason it is one enum and not three predicates.
#derive(Eq)
pub(all) enum Kind {
  Finite
  PositiveInfinity
  NegativeInfinity
  NotANumber
}

///|
pub extend Kind with Eq::{not_equal, equal}

///|
/// How a result that does not fit the width it is rounded to is rounded.
///
/// The five are the reference's `n`, `f`, `c`, `d` and `u`. `Nearest` breaks a
/// tie toward the even digit, so a sequence of roundings does not drift upward
/// the way ties-away-from-zero does.
#derive(Eq)
pub(all) enum Rounding {
  /// Nearest, ties to even (`ROUND_HALF_EVEN`).
  Nearest
  /// Toward minus infinity (`ROUND_FLOOR`).
  Floor
  /// Toward plus infinity (`ROUND_CEILING`).
  Ceiling
  /// Toward zero (`ROUND_DOWN`).
  Down
  /// Away from zero (`ROUND_UP`).
  Up
  /// Nearest, ties away from zero (`ROUND_HALF_UP` / IEEE `roundTiesToAway`).
  TiesToAway
  /// Nearest, ties toward zero (`ROUND_HALF_DOWN`).
  TiesToZero
  /// Away from zero when the retained last digit is 0 or 5 (binary: round-to-odd when inexact).
  Round05Up
}

///|
pub extend Rounding with Eq::{not_equal, equal}

///|
/// The direction by the name the reference gives it, so a printed context reads
/// the way the documentation writes it.
pub impl Show for Rounding with fn to_string(self) {
  match self {
    Nearest => "nearest"
    Floor => "floor"
    Ceiling => "ceiling"
    Down => "down"
    Up => "up"
    TiesToAway => "ties_to_away"
    TiesToZero => "ties_to_zero"
    Round05Up => "round_05_up"
  }
}

///|
pub impl Show for Rounding with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub extend Rounding with Show::{to_string, output}

///|
/// A width in bits and the direction a result that does not fit is rounded in.
///
/// The two travel together because a rounding mode without a width has nothing
/// to round, and a width without a mode leaves the last bit to chance.
#derive(Eq)
pub struct Context {
  precision : Int32
  rounding : Rounding
}

///|
pub extend Context with Eq::{equal, not_equal}

///|
/// A context of `precision` bits, rounding to nearest even unless told otherwise.
///
/// A width below one is raised to one: a significand of no bits holds nothing but
/// zero, and silently answering zero for every operation is worse than answering
/// the one bit that was asked for.
pub fn Context::new(
  precision : Int32,
  rounding~ : Rounding = Rounding::Nearest,
) -> Context {
  { precision: if precision < 1 { 1 } else { precision }, rounding, }
}

///|
/// What an operation uses when the caller names no context: 53 bits to nearest
/// even, which is the width and the mode of a double. A `BigFloat` computed with
/// it and a `Double` computed by the host agree to the bit, so the two can be
/// compared without a tolerance.
pub let context_default : Context = {
  precision: 53,
  rounding: Rounding::Nearest,
}

///|
/// Resolve a `Context` from a base config and flat overrides using `@moonknob.Merge`
/// (`context_default < context < precision/rounding`, flipped by `wins=Base`).
#callsite(autofill(loc))
pub fn Context::resolve(
  context~ : Context = context_default,
  precision? : Int32,
  rounding? : Rounding,
  wins~ : @moonknob.Wins = Extra,
  clash~ : @moonknob.OnClash[Context] = Ignore,
  loc~ : SourceLoc,
) -> Context {
  let merge = @moonknob.Merge::new(wins)
  let raw_prec = merge.pick("precision", context.precision, precision)
  let merged : Context = {
    precision: if raw_prec < 1 {
      1
    } else {
      raw_prec
    },
    rounding: merge.pick("rounding", context.rounding, rounding),
  }
  merge.settle(
    clash,
    context,
    merged,
    "Context::resolve: context and arguments",
    loc~,
  )
}

///|
/// A real number carried to a precision of its own.
///
/// The value is `mantissa * 2^exponent` while it is finite, with the significand
/// an integer of no more bits than `precision` says. The exponent is binary
/// because the arithmetic underneath is binary: multiplying by ten would round
/// where multiplying by two does not.
///
/// Every operation rounds its result to a width — the wider of its operands, or
/// the one a `Context` names — and keeps that width on the answer, so the next
/// operation inherits it without the caller having to repeat it.
pub struct BigFloat {
  kind : Kind
  mantissa : @bigint.BigInt
  exponent : Int32
  precision : Int32
}

///|
fn magnitude(value : @bigint.BigInt) -> @bigint.BigInt {
  if value < 0N {
    -value
  } else {
    value
  }
}

///|
fn finite_at(
  mantissa : @bigint.BigInt,
  exponent : Int32,
  precision : Int32,
) -> BigFloat {
  { kind: Finite, mantissa, exponent, precision, }
}

///|
fn nan_at(precision : Int32) -> BigFloat {
  { kind: NotANumber, mantissa: 0N, exponent: 0, precision, }
}

///|
fn infinity_at(negative : Bool, precision : Int32) -> BigFloat {
  {
    kind: if negative {
      NegativeInfinity
    } else {
      PositiveInfinity
    },
    mantissa: 0N,
    exponent: 0,
    precision,
  }
}

///|
/// Round `mantissa * 2^exponent` to `precision` bits with explicit sticky flag.
fn rounded(
  mantissa : @bigint.BigInt,
  exponent : Int32,
  precision : Int32,
  rounding : Rounding,
  sticky : Bool,
) -> (@bigint.BigInt, Int32) {
  if mantissa.is_zero() {
    return (mantissa, 0)
  }
  let negative = mantissa < 0N
  let mag = magnitude(mantissa)
  let length = mag.bit_length()
  let shift = length - precision
  if shift < 0 && !sticky {
    return (mantissa, exponent)
  }
  let mut kept = mag
  let mut place = exponent
  let mut dropped = 0N
  let mut inexact = sticky
  let mut half = 1N
  if shift > 0 {
    kept = mag >> shift
    dropped = mag - (kept << shift)
    place = exponent + shift
    half = 1N << (shift - 1)
    inexact = inexact || !dropped.is_zero()
  } else if shift < 0 {
    kept = mag << -shift
    place = exponent + shift
  }
  let order = dropped.compare(half)
  let bump = match rounding {
    Nearest => {
      let above = order > 0 || (order == 0 && sticky)
      let tie = order == 0 && !sticky && kept.ctz() == 0
      above || tie
    }
    TiesToAway => order > 0 || order == 0
    TiesToZero => order > 0 || (order == 0 && sticky)
    Round05Up => inexact && (kept.is_zero() || kept.ctz() > 0)
    Floor => negative && inexact
    Ceiling => !negative && inexact
    Down => false
    Up => inexact
  }
  let mut kept = if bump { kept + 1N } else { kept }
  let mut place = place
  if kept.bit_length() > precision {
    kept = kept >> 1
    place = place + 1
  }
  (if negative { -kept } else { kept }, place)
}

///|
fn rounded_at(
  mantissa : @bigint.BigInt,
  exponent : Int32,
  precision : Int32,
  rounding : Rounding,
  sticky : Bool,
) -> BigFloat {
  let (m, e) = rounded(mantissa, exponent, precision, rounding, sticky)
  finite_at(m, e, precision)
}

///|
fn inherited(a : BigFloat, b : BigFloat) -> Context {
  {
    precision: if a.precision >= b.precision {
      a.precision
    } else {
      b.precision
    },
    rounding: Rounding::Nearest,
  }
}

///|
fn inherited_unary(a : BigFloat) -> Context {
  { precision: a.precision, rounding: Rounding::Nearest, }
}

///|
fn context_of(context : Context?, implied : Context) -> Context {
  match context {
    Some(given) => given
    None => implied
  }
}

///|
/// The number zero.
pub fn BigFloat::zero(context? : Context) -> BigFloat {
  finite_at(0N, 0, context_of(context, context_default).precision)
}

///|
/// The number one.
pub fn BigFloat::one(context? : Context) -> BigFloat {
  finite_at(1N, 0, context_of(context, context_default).precision)
}

///|
/// Not a number.
pub fn BigFloat::nan() -> BigFloat {
  nan_at(context_default.precision)
}

///|
/// Past every number the exponent can name, above zero.
pub fn BigFloat::infinity() -> BigFloat {
  infinity_at(false, context_default.precision)
}

///|
/// The same, below zero.
pub fn BigFloat::negative_infinity() -> BigFloat {
  infinity_at(true, context_default.precision)
}

///|
/// An integer as a value, rounded when the context is narrower than the integer.
pub fn BigFloat::of_int(value : Int32, context? : Context) -> BigFloat {
  let c = context_of(context, context_default)
  rounded_at(@bigint.BigInt::from_int(value), 0, c.precision, c.rounding, false)
}

///|
/// An arbitrary-precision integer as a value, rounded when the context is
/// narrower than the integer.
pub fn BigFloat::of_bigint(
  value : @bigint.BigInt,
  context? : Context,
) -> BigFloat {
  let c = context_of(context, context_default)
  rounded_at(value, 0, c.precision, c.rounding, false)
}

///|
/// The kind of value this is.
pub fn BigFloat::kind(self : BigFloat) -> Kind {
  self.kind
}

///|
/// The width the value was rounded to, in bits.
pub fn BigFloat::precision(self : BigFloat) -> Int32 {
  self.precision
}

///|
/// Whether the value is the answer to a question with none.
pub fn BigFloat::is_nan(self : BigFloat) -> Bool {
  self.kind == NotANumber
}

///|
/// Whether the value is past every number the exponent can name.
pub fn BigFloat::is_infinite(self : BigFloat) -> Bool {
  self.kind == PositiveInfinity || self.kind == NegativeInfinity
}

///|
/// Whether the value is a number.
pub fn BigFloat::is_finite(self : BigFloat) -> Bool {
  self.kind == Finite
}

///|
/// Whether the value is zero. A zero is a number; an infinity is not one.
pub fn BigFloat::is_zero(self : BigFloat) -> Bool {
  self.kind == Finite && self.mantissa.is_zero()
}
