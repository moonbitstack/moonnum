// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Conversions between BigFloat and Double, Fixed, and BigInt, plus parity helpers.

///|
/// A double as a value, exactly.
///
/// Every finite double is a binary fraction, so this is not a round trip through
/// text and loses nothing: the significand and the exponent of the double are the
/// significand and the exponent of the `BigFloat`, at 53 bits.
pub fn BigFloat::of_double(value : Double) -> BigFloat {
  if value.is_nan() {
    return nan_at(53)
  }
  if value.is_inf() {
    return infinity_at(value < 0.0, 53)
  }
  let bits = value.reinterpret_as_uint64()
  let negative = bits >> 63 == 1UL
  let biased = ((bits >> 52) & 0x7FFUL).to_int()
  let fraction = bits & 0xF_FFFF_FFFF_FFFFUL
  let (mantissa, exponent) = if biased == 0 {
    (fraction, -1074)
  } else {
    (fraction | 0x10_0000_0000_0000UL, biased - 1075)
  }
  let significand = @bigint.BigInt::from_uint64(mantissa)
  if significand.is_zero() {
    return finite_at(0N, 0, 53)
  }
  finite_at(if negative { -significand } else { significand }, exponent, 53)
}

///|
/// A fixed-point value as a value, exactly when the width allows and rounded
/// half to even when it does not.
pub fn BigFloat::of_fixed(value : Fixed, context? : Context) -> BigFloat {
  let c = context_of(context, context_default)
  rounded_at(value.mantissa, 0 - value.bits, c.precision, c.rounding, false)
}

///|
/// The value as a fixed-point number with `bits` fractional bits, rounded half
/// to even on the exact value.
///
/// The width is the caller's because a `Fixed` has no precision of its own: the
/// count of fractional bits decides how finely it can sit, and a value far from
/// one needs more of them for the same count of digits.
pub fn BigFloat::to_fixed(self : BigFloat, bits : Int32) -> Fixed raise Refused {
  match self.kind {
    NotANumber => raise Domain(reason="a NaN is not a fixed-point number")
    PositiveInfinity | NegativeInfinity =>
      raise Overflow(reason="an infinity is not a fixed-point number")
    Finite => ()
  }
  let place = self.exponent + bits
  if place >= 0 {
    return { mantissa: self.mantissa << place, bits, }
  }
  let q = div_round(magnitude(self.mantissa), 1N << (0 - place))
  { mantissa: if self.mantissa < 0N { -q } else { q }, bits, }
}

///|
/// The value rounded to an integer, `Nearest` being ties to even.
///
/// An infinity and a NaN have no integer, and saying so is the point: a caller
/// handed zero instead would not know it had not been given one.
pub fn BigFloat::to_bigint(
  self : BigFloat,
  rounding~ : Rounding = Rounding::Nearest,
) -> @bigint.BigInt raise Refused {
  match self.kind {
    NotANumber => raise Domain(reason="a NaN has no integer")
    PositiveInfinity | NegativeInfinity =>
      raise Overflow(reason="an infinity has no integer")
    Finite => ()
  }
  if self.exponent >= 0 {
    self.mantissa << self.exponent
  } else {
    round_to_integer(self.mantissa, 0 - self.exponent, rounding)
  }
}

///|
fn round_to_integer(
  mantissa : @bigint.BigInt,
  places : Int32,
  rounding : Rounding,
) -> @bigint.BigInt {
  if places <= 0 {
    return mantissa << (0 - places)
  }
  let negative = mantissa < 0N
  let top = magnitude(mantissa)
  let q = top >> places
  let dropped = top - (q << places)
  if dropped.is_zero() {
    return mantissa
  }
  let half = 1N << (places - 1)
  let order = dropped.compare(half)
  let bump = match rounding {
    Nearest => order > 0 || (order == 0 && q.ctz() == 0)
    TiesToAway => order >= 0
    TiesToZero => order > 0
    Round05Up => q.is_zero() || q.ctz() > 0
    Floor => negative
    Ceiling => !negative
    Down => false
    Up => true
  }
  let kept = if bump { q + 1N } else { q }
  if negative {
    -kept
  } else {
    kept
  }
}

///|
/// The nearest double, ties to even.
///
/// A value above the largest double is an infinity and one below the smallest is
/// a zero, which is what the host does with the same value; inside that range the
/// answer is the correctly rounded double of the exact value.
pub fn BigFloat::to_double(self : BigFloat) -> Double {
  match self.kind {
    NotANumber => return @double.not_a_number
    PositiveInfinity => return @double.infinity
    NegativeInfinity => return -@double.infinity
    Finite => ()
  }
  if self.mantissa.is_zero() {
    return 0.0
  }
  let lead = self.exponent.to_int64() +
    magnitude(self.mantissa).bit_length().to_int64()
  if lead > 1025 {
    return if self.mantissa < 0N { -@double.infinity } else { @double.infinity }
  }
  if lead < -1080 {
    return 0.0
  }
  let (negative, top, bottom) = ratio_of(self)
  ratio_to_double(negative, top, bottom)
}

///|
/// Whether the value is an exact whole number.
fn is_whole(value : BigFloat) -> Bool {
  if !value.is_finite() {
    return false
  }
  if value.mantissa.is_zero() || value.exponent >= 0 {
    return true
  }
  let drop = 0 - value.exponent
  let top = magnitude(value.mantissa)
  if drop >= top.bit_length() {
    return false
  }
  top >> drop << drop == top
}

///|
/// Whether a whole value is odd.
fn is_odd_whole(value : BigFloat) -> Bool {
  if !is_whole(value) || value.mantissa.is_zero() {
    return false
  }
  if value.exponent > 0 {
    return false
  }
  let top = magnitude(value.mantissa)
  if value.exponent == 0 {
    return top.ctz() == 0
  }
  let drop = 0 - value.exponent
  if drop >= top.bit_length() {
    return false
  }
  ((top >> drop) & 1N) == 1N
}

///|
/// Construct `mantissa * 2^exponent` rounded to `context`.
pub fn BigFloat::from_parts(
  mantissa : @bigint.BigInt,
  exponent : Int32,
  context? : Context,
) -> BigFloat {
  let c = context_of(context, context_default)
  rounded_at(mantissa, exponent, c.precision, c.rounding, false)
}

///|
/// Scale a finite `BigFloat` by `2^shift` without rounding.
pub fn BigFloat::ldexp(self : BigFloat, shift : Int32) -> BigFloat {
  match self.kind {
    Finite =>
      if self.mantissa.is_zero() {
        self
      } else {
        { ..self, exponent: self.exponent + shift, }
      }
    _ => self
  }
}

///|
/// The sum of `a` and `b` at this width and rounding.
pub fn Context::add(self : Context, a : BigFloat, b : BigFloat) -> BigFloat {
  add_rounded(a, b, self)
}

///|
/// The difference of `a` and `b` at this width and rounding.
pub fn Context::sub(self : Context, a : BigFloat, b : BigFloat) -> BigFloat {
  sub_rounded(a, b, self)
}

///|
/// The product of `a` and `b` at this width and rounding.
pub fn Context::mul(self : Context, a : BigFloat, b : BigFloat) -> BigFloat {
  mul_rounded(a, b, self)
}

///|
/// The quotient of `a` and `b` at this width and rounding, answering `±inf` and
/// `nan` where that is the answer.
pub fn Context::div(self : Context, a : BigFloat, b : BigFloat) -> BigFloat {
  quotient(a, b, self)
}

///|
/// The quotient of `a` and `b`, raising `ZeroDivision` for a zero divisor.
pub fn Context::divide(
  self : Context,
  a : BigFloat,
  b : BigFloat,
) -> BigFloat raise Refused {
  if b.is_zero() {
    raise ZeroDivision
  }
  quotient(a, b, self)
}

///|
/// Least representable `BigFloat` strictly greater than `self` at `context`
/// precision (stepping by 1 ULP in the significand grid).
pub fn BigFloat::next_up(self : BigFloat, context? : Context) -> BigFloat {
  let ctx = context_of(context, inherited_unary(self))
  let prec = ctx.precision
  match self.kind {
    NotANumber => nan_at(prec)
    PositiveInfinity => infinity_at(false, prec)
    NegativeInfinity => finite_at(-((1N << prec) - 1N), 0, prec)
    Finite => {
      if self.mantissa.is_zero() {
        return finite_at(1N, -prec, prec)
      }
      let cur = rounded_at(
        self.mantissa,
        self.exponent,
        prec,
        Rounding::Nearest,
        false,
      )
      let mag = magnitude(cur.mantissa)
      let shift = prec - mag.bit_length()
      let aligned = if shift > 0 { mag << shift } else { mag }
      let exp = if shift > 0 { cur.exponent - shift } else { cur.exponent }
      if cur.mantissa > 0N {
        rounded_at(aligned + 1N, exp, prec, Rounding::Ceiling, false)
      } else if aligned == 1N << (prec - 1) {
        rounded_at(
          -((aligned << 1) - 1N),
          exp - 1,
          prec,
          Rounding::Ceiling,
          false,
        )
      } else {
        rounded_at(-(aligned - 1N), exp, prec, Rounding::Ceiling, false)
      }
    }
  }
}

///|
/// Greatest representable `BigFloat` strictly less than `self` at `context` precision.
pub fn BigFloat::next_down(self : BigFloat, context? : Context) -> BigFloat {
  neg_special(neg_special(self).next_up(context?))
}

///|
/// `-1`, `0` or `1`: the sign of the value, and `0` where there is no sign to
/// give, as for a NaN.
pub fn BigFloat::sign(self : BigFloat) -> Int32 {
  match self.kind {
    Finite =>
      if self.mantissa.is_zero() {
        0
      } else if self.mantissa < 0N {
        -1
      } else {
        1
      }
    NegativeInfinity => -1
    PositiveInfinity => 1
    NotANumber => 0
  }
}

///|
/// The absolute value, at the same width.
pub fn BigFloat::abs(self : BigFloat) -> BigFloat {
  match self.kind {
    Finite => finite_at(magnitude(self.mantissa), self.exponent, self.precision)
    PositiveInfinity => self
    NegativeInfinity => infinity_at(false, self.precision)
    NotANumber => self
  }
}

///|
/// The value at another width and rounding, which is what `Context` is for at
/// the point where a caller wants to fix a width once and pass values through it.
pub fn BigFloat::round(self : BigFloat, context? : Context) -> BigFloat {
  let c = context_of(context, inherited_unary(self))
  match self.kind {
    Finite =>
      rounded_at(self.mantissa, self.exponent, c.precision, c.rounding, false)
    _ => { ..self, precision: c.precision, }
  }
}
