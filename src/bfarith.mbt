// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// BigFloat arithmetic, exact single-rounding FMA, stepping, comparisons, and traits.

///|
fn add_rounded(a : BigFloat, b : BigFloat, context : Context) -> BigFloat {
  let precision = context.precision
  let rounding = context.rounding
  match (a.kind, b.kind) {
    (NotANumber, _) | (_, NotANumber) => nan_at(precision)
    (PositiveInfinity, NegativeInfinity)
    | (NegativeInfinity, PositiveInfinity) => nan_at(precision)
    (PositiveInfinity, _) | (_, PositiveInfinity) =>
      infinity_at(false, precision)
    (NegativeInfinity, _) | (_, NegativeInfinity) =>
      infinity_at(true, precision)
    (Finite, Finite) => add_finite(a, b, precision, rounding)
  }
}

///|
fn add_finite(
  a : BigFloat,
  b : BigFloat,
  precision : Int32,
  rounding : Rounding,
) -> BigFloat {
  if a.mantissa.is_zero() {
    return rounded_at(b.mantissa, b.exponent, precision, rounding, false)
  }
  if b.mantissa.is_zero() {
    return rounded_at(a.mantissa, a.exponent, precision, rounding, false)
  }
  let la = magnitude(a.mantissa).bit_length()
  let lb = magnitude(b.mantissa).bit_length()
  let lead_a = a.exponent.to_int64() + la.to_int64()
  let lead_b = b.exponent.to_int64() + lb.to_int64()
  let gap_a = (if la > precision { la } else { precision }).to_int64() + 3L
  if lead_a - lead_b >= gap_a {
    return nudged(
      a,
      (a.mantissa < 0N) == (b.mantissa < 0N),
      precision,
      rounding,
    )
  }
  let gap_b = (if lb > precision { lb } else { precision }).to_int64() + 3L
  if lead_b - lead_a >= gap_b {
    return nudged(
      b,
      (a.mantissa < 0N) == (b.mantissa < 0N),
      precision,
      rounding,
    )
  }
  let common = if a.exponent <= b.exponent { a.exponent } else { b.exponent }
  let left = a.mantissa << (a.exponent - common)
  let right = b.mantissa << (b.exponent - common)
  rounded_at(left + right, common, precision, rounding, false)
}

///|
fn nudged(
  a : BigFloat,
  same_sign : Bool,
  precision : Int32,
  rounding : Rounding,
) -> BigFloat {
  let length = magnitude(a.mantissa).bit_length()
  let raw_shift = precision + 2 - length
  let shift = if raw_shift > 2 { raw_shift } else { 2 }
  let wide = magnitude(a.mantissa) << shift
  let value = if same_sign { wide + 1N } else { wide - 1N }
  let signed = if a.mantissa < 0N { -value } else { value }
  rounded_at(signed, a.exponent - shift, precision, rounding, false)
}

///|
fn sub_rounded(a : BigFloat, b : BigFloat, context : Context) -> BigFloat {
  add_rounded(a, neg_special(b), context)
}

///|
fn neg_special(value : BigFloat) -> BigFloat {
  match value.kind {
    Finite => { ..value, mantissa: -value.mantissa, }
    PositiveInfinity => infinity_at(true, value.precision)
    NegativeInfinity => infinity_at(false, value.precision)
    NotANumber => value
  }
}

///|
fn mul_rounded(a : BigFloat, b : BigFloat, context : Context) -> BigFloat {
  let precision = context.precision
  match (a.kind, b.kind) {
    (NotANumber, _) | (_, NotANumber) => nan_at(precision)
    (Finite, Finite) =>
      if a.mantissa.is_zero() || b.mantissa.is_zero() {
        finite_at(0N, 0, precision)
      } else {
        rounded_at(
          a.mantissa * b.mantissa,
          a.exponent + b.exponent,
          precision,
          context.rounding,
          false,
        )
      }
    (Finite, _) =>
      if a.mantissa.is_zero() {
        nan_at(precision)
      } else {
        infinity_at(is_negative(a) != is_negative(b), precision)
      }
    (_, Finite) =>
      if b.mantissa.is_zero() {
        nan_at(precision)
      } else {
        infinity_at(is_negative(a) != is_negative(b), precision)
      }
    _ => infinity_at(is_negative(a) != is_negative(b), precision)
  }
}

///|
fn quotient(a : BigFloat, b : BigFloat, context : Context) -> BigFloat {
  let precision = context.precision
  match (a.kind, b.kind) {
    (NotANumber, _) | (_, NotANumber) => nan_at(precision)
    (_, Finite) =>
      if b.mantissa.is_zero() {
        if a.kind == Finite && a.mantissa.is_zero() {
          nan_at(precision)
        } else {
          infinity_at(is_negative(a) != is_negative(b), precision)
        }
      } else if a.kind == Finite {
        if a.mantissa.is_zero() {
          finite_at(0N, 0, precision)
        } else {
          quotient_finite(a, b, precision, context.rounding)
        }
      } else {
        infinity_at(a.kind == NegativeInfinity, precision)
      }
    (_, _) =>
      if a.kind == Finite {
        finite_at(0N, 0, precision)
      } else {
        nan_at(precision)
      }
  }
}

///|
fn ratio_at(
  top : @bigint.BigInt,
  bottom : @bigint.BigInt,
  exponent : Int32,
  precision : Int32,
  rounding : Rounding,
) -> BigFloat {
  let room = precision + 2 + bottom.bit_length() - top.bit_length()
  let shift = if room > 0 { room } else { 0 }
  let scaled = top << shift
  let q = scaled / bottom
  let remainder = scaled - q * bottom
  rounded_at(q, exponent - shift, precision, rounding, !remainder.is_zero())
}

///|
fn quotient_finite(
  a : BigFloat,
  b : BigFloat,
  precision : Int32,
  rounding : Rounding,
) -> BigFloat {
  let q = ratio_at(
    magnitude(a.mantissa),
    magnitude(b.mantissa),
    a.exponent - b.exponent,
    precision,
    rounding,
  )
  if (a.mantissa < 0N) == (b.mantissa < 0N) {
    q
  } else {
    neg_special(q)
  }
}

///|
/// The quotient, raising `ZeroDivision` instead of answering an infinity.
///
/// The operator cannot raise, so it answers `±inf` and `nan` the way IEEE 754
/// does; a caller who would rather be told calls this.
pub fn BigFloat::divide(
  self : BigFloat,
  other : BigFloat,
  context? : Context,
) -> BigFloat raise Refused {
  if other.is_zero() {
    raise ZeroDivision
  }
  quotient(self, other, context_of(context, inherited(self, other)))
}

///|
/// Exact fused multiply-add `(self * b) + c` with a single final rounding to
/// `context` (avoiding intermediate cancellation on `self * b`).
pub fn BigFloat::fma(
  self : BigFloat,
  b : BigFloat,
  c : BigFloat,
  context? : Context,
) -> BigFloat {
  let p1 = if self.precision >= b.precision {
    self.precision
  } else {
    b.precision
  }
  let implied_prec = if p1 >= c.precision { p1 } else { c.precision }
  let ctx = context_of(context, {
    precision: implied_prec,
    rounding: Rounding::Nearest,
  })
  let prec = ctx.precision
  match (self.kind, b.kind) {
    (NotANumber, _) | (_, NotANumber) => nan_at(prec)
    (Finite, Finite) => {
      if c.kind != Finite {
        return add_rounded(finite_at(0N, 0, prec), c, ctx)
      }
      let prod_m = self.mantissa * b.mantissa
      let prod_e = self.exponent + b.exponent
      if prod_m.is_zero() {
        return rounded_at(c.mantissa, c.exponent, prec, ctx.rounding, false)
      }
      if c.mantissa.is_zero() {
        return rounded_at(prod_m, prod_e, prec, ctx.rounding, false)
      }
      let prod_exact : BigFloat = {
        kind: Finite,
        mantissa: prod_m,
        exponent: prod_e,
        precision: magnitude(prod_m).bit_length() + 1,
      }
      add_finite(prod_exact, c, prec, ctx.rounding)
    }
    _ => add_rounded(mul_rounded(self, b, ctx), c, ctx)
  }
}

///|
fn same_side(a : BigFloat, b : BigFloat) -> Bool {
  (a.mantissa < 0N) == (b.mantissa < 0N)
}

///|
fn is_negative(value : BigFloat) -> Bool {
  match value.kind {
    Finite => value.mantissa < 0N
    NegativeInfinity => true
    _ => false
  }
}

///|
fn compare_magnitude(a : BigFloat, b : BigFloat) -> Int32 {
  let common = if a.exponent <= b.exponent { a.exponent } else { b.exponent }
  let left = magnitude(a.mantissa) << (a.exponent - common)
  let right = magnitude(b.mantissa) << (b.exponent - common)
  left.compare(right)
}

///|
fn compare_values(a : BigFloat, b : BigFloat) -> Int32 {
  match (a.kind, b.kind) {
    (NotANumber, NotANumber) => 0
    (NotANumber, _) => 1
    (_, NotANumber) => -1
    (PositiveInfinity, PositiveInfinity) => 0
    (NegativeInfinity, NegativeInfinity) => 0
    (PositiveInfinity, _) => 1
    (_, PositiveInfinity) => -1
    (NegativeInfinity, _) => -1
    (_, NegativeInfinity) => 1
    (Finite, Finite) =>
      if a.mantissa.is_zero() && b.mantissa.is_zero() {
        0
      } else if a.mantissa.is_zero() {
        if b.mantissa < 0N {
          1
        } else {
          -1
        }
      } else if b.mantissa.is_zero() {
        if a.mantissa < 0N {
          -1
        } else {
          1
        }
      } else if same_side(a, b) {
        let order = compare_magnitude(a, b)
        if a.mantissa < 0N {
          -order
        } else {
          order
        }
      } else if a.mantissa < 0N {
        -1
      } else {
        1
      }
  }
}

///|
pub impl Add for BigFloat with fn add(self, other) {
  add_rounded(self, other, inherited(self, other))
}

///|
pub impl Sub for BigFloat with fn sub(self, other) {
  sub_rounded(self, other, inherited(self, other))
}

///|
pub impl Mul for BigFloat with fn mul(self, other) {
  mul_rounded(self, other, inherited(self, other))
}

///|
/// The quotient, answering `±inf` and `nan` where the divisor is zero: the
/// operator cannot raise, so it says what the standard says.
pub impl Div for BigFloat with fn div(self, other) {
  quotient(self, other, inherited(self, other))
}

///|
pub impl Neg for BigFloat with fn neg(self) {
  neg_special(self)
}

///|
pub impl Eq for BigFloat with fn equal(self, other) {
  self.kind != NotANumber &&
  other.kind != NotANumber &&
  compare_values(self, other) == 0
}

///|
pub impl Compare for BigFloat with fn compare(self, other) {
  compare_values(self, other)
}

///|
pub impl Default for BigFloat with fn default() {
  BigFloat::zero()
}

///|
pub extend BigFloat with Show::{to_string, output}

///|
pub extend BigFloat with Eq::{equal, not_equal}

///|
pub extend BigFloat with Compare::{compare, lt, le, gt, ge}

///|
pub extend BigFloat with Add::{add}

///|
pub extend BigFloat with Sub::{sub}

///|
pub extend BigFloat with Mul::{mul}

///|
pub extend BigFloat with Div::{div}

///|
pub extend BigFloat with Neg::{neg}

///|
pub extend BigFloat with Default::{default}
