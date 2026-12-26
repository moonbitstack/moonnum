// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Arbitrary-precision complex exponential, logarithm, square root, and power.

///|
fn has_special(value : BigComplex) -> Bool {
  !value.real.is_finite() || !value.imag.is_finite()
}

///|
fn nan_pair(precision : Int32) -> BigComplex {
  { real: nan_at(precision), imag: nan_at(precision), }
}

///|
fn zero_pair(precision : Int32) -> BigComplex {
  let c = Context::new(precision)
  { real: BigFloat::zero(context=c), imag: BigFloat::zero(context=c), }
}

///|
fn unit_pair(precision : Int32) -> BigComplex {
  let c = Context::new(precision)
  { real: BigFloat::one(context=c), imag: BigFloat::zero(context=c), }
}

///|
fn directed_pair(compute : (Int32) -> BigComplex, c : Context) -> BigComplex {
  match c.rounding {
    Nearest => compute(c.precision)
    _ => both_rounded(compute(c.precision + 16), c.precision, c.rounding)
  }
}

///|
fn exp_of(value : BigComplex, precision : Int32) -> BigComplex {
  if value.real.kind() == NegativeInfinity && value.imag.is_finite() {
    return zero_pair(precision)
  }
  if has_special(value) {
    return nan_pair(precision)
  }
  let width = complex_width(precision)
  let w = Context::new(width)
  let scale = value.real.exp(context=w)
  let (sine, cosine) = sin_cos_at(value.imag, width)
  both_rounded(
    { real: w.mul(scale, cosine), imag: w.mul(scale, sine), },
    precision,
    Nearest,
  )
}

///|
/// `e^z` at the context's width and direction.
pub fn BigComplex::exp(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => exp_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn ln_of(value : BigComplex, precision : Int32) -> BigComplex {
  if has_special(value) {
    return nan_pair(precision)
  }
  if value.real.is_zero() && value.imag.is_zero() {
    let c = Context::new(precision)
    return {
      real: infinity_at(true, precision),
      imag: BigFloat::zero(context=c),
    }
  }
  let width = complex_width(precision)
  let w = Context::new(width)
  let square = w.add(
    w.mul(value.real, value.real),
    w.mul(value.imag, value.imag),
  )
  let modulus = square.sqrt(context=w)
  both_rounded(
    {
      real: modulus.ln(context=w),
      imag: atan2_at(value.imag, value.real, width),
    },
    precision,
    Nearest,
  )
}

///|
/// `ln z` at the context's width and direction.
pub fn BigComplex::ln(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => ln_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn sqrt_of(value : BigComplex, precision : Int32) -> BigComplex {
  if has_special(value) {
    return nan_pair(precision)
  }
  let c = Context::new(precision)
  let zero = BigFloat::zero(context=c)
  if value.imag.is_zero() {
    if value.real.is_zero() {
      return { real: zero, imag: zero, }
    }
    if value.real.sign() >= 0 {
      return { real: value.real.sqrt(context=c), imag: zero, }
    }
    return { real: zero, imag: value.real.neg().sqrt(context=c), }
  }
  let width = complex_width(precision)
  let w = Context::new(width)
  let square = w.add(
    w.mul(value.real, value.real),
    w.mul(value.imag, value.imag),
  )
  let radius = square.sqrt(context=w)
  let two = BigFloat::of_int(2, context=w)
  if value.real.sign() >= 0 {
    let real = w.div(w.add(radius, value.real), two).sqrt(context=w)
    both_rounded(
      { real, imag: w.div(value.imag, w.mul(two, real)), },
      precision,
      Nearest,
    )
  } else {
    let size = w.div(w.sub(radius, value.real), two).sqrt(context=w)
    let signed = if value.imag.sign() < 0 { size.neg() } else { size }
    both_rounded(
      { real: w.div(value.imag, w.mul(two, signed)), imag: signed, },
      precision,
      Nearest,
    )
  }
}

///|
/// `sqrt z` at the context's width and direction.
pub fn BigComplex::sqrt(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => sqrt_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn whole_of(value : BigFloat) -> @bigint.BigInt? {
  if !is_whole(value) {
    return None
  }
  let whole = value.to_bigint() catch { _ => return None }
  if whole.bit_length() > 31 {
    return None
  }
  Some(whole)
}

///|
fn integer_power(
  base : BigComplex,
  exponent : @bigint.BigInt,
  precision : Int32,
) -> BigComplex raise Refused {
  let width = complex_width(precision)
  let c = Context::new(width)
  let negative = exponent < 0N
  let mut left = if negative { -exponent } else { exponent }
  let mut answer = unit_pair(width)
  let mut square = base
  while left > 0N {
    if (left & 1N) == 1N {
      answer = product_of(answer, square, c)
    }
    left = left >> 1
    if left > 0N {
      square = product_of(square, square, c)
    }
  }
  let raised = both_rounded(answer, precision, Nearest)
  if !negative {
    return raised
  }
  let denominator = c.add(
    c.mul(raised.real, raised.real),
    c.mul(raised.imag, raised.imag),
  )
  if denominator.is_zero() {
    raise ZeroDivision
  }
  both_rounded(
    {
      real: c.div(raised.real, denominator),
      imag: c.div(raised.imag.neg(), denominator),
    },
    precision,
    Nearest,
  )
}

///|
/// `z^w`, on the principal branch: `exp(w ln z)`, with a whole real exponent
/// taken by squaring instead.
///
/// Refuses `0` raised to a negative or a non-real power, the one place a complex
/// power has no answer at all rather than an infinity: `ln 0` is not a number on
/// the branch this type follows.
pub fn BigComplex::pow(
  self : BigComplex,
  exponent : BigComplex,
  context? : Context,
) -> BigComplex raise Refused {
  let c = context_of(
    context,
    Context::new(wider(self.precision(), exponent.precision())),
  )
  if has_special(self) || has_special(exponent) {
    return nan_pair(c.precision)
  }
  if self.real.is_zero() && self.imag.is_zero() {
    if exponent.real.is_zero() && exponent.imag.is_zero() {
      return unit_pair(c.precision)
    }
    if exponent.imag.is_zero() && exponent.real.sign() > 0 {
      return zero_pair(c.precision)
    }
    raise ZeroDivision
  }
  if exponent.imag.is_zero() {
    match whole_of(exponent.real) {
      Some(whole) => return integer_power(self, whole, c.precision)
      None => ()
    }
  }
  directed_pair(
    precision => {
      let width = complex_width(precision)
      let log = ln_of(self, width)
      let scaled = product_of(exponent, log, Context::new(width))
      exp_of(scaled, precision)
    },
    c,
  )
}
