// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Arbitrary-precision complex circular, hyperbolic, and inverse functions.

///|
fn sin_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let (sine, cosine) = sin_cos_at(value.real, width)
  let (hyperbolic, cosh_y) = hyperbolic_at(value.imag, width)
  both_rounded(
    { real: w.mul(sine, cosh_y), imag: w.mul(cosine, hyperbolic), },
    precision,
    Nearest,
  )
}

///|
/// `sin z` at the context's width and direction.
pub fn BigComplex::sin(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => sin_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn cos_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let (sine, cosine) = sin_cos_at(value.real, width)
  let (hyperbolic, cosh_y) = hyperbolic_at(value.imag, width)
  both_rounded(
    { real: w.mul(cosine, cosh_y), imag: w.mul(sine, hyperbolic).neg(), },
    precision,
    Nearest,
  )
}

///|
/// `cos z` at the context's width and direction.
pub fn BigComplex::cos(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => cos_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
/// `tan z = (sin 2x + j sinh 2y) / (cos 2x + cosh 2y)`.
///
/// The quotient form is used rather than `sin z / cos z` because it divides once
/// by a real number that is never small unless both parts are: `cosh 2y >= 1`
/// keeps the divisor away from zero for any imaginary part at all.
pub fn BigComplex::tan(self : BigComplex, context? : Context) -> BigComplex {
  let c = context_of(context, inherited_of(self))
  if has_special(self) {
    return nan_pair(c.precision)
  }
  directed_pair(
    precision => {
      let width = complex_width(precision)
      let w = Context::new(width)
      let two = BigFloat::of_int(2, context=w)
      let (twice_sine, twice_cosine) = sin_cos_at(w.mul(two, self.real), width)
      let (twice_hyperbolic, twice_cosh) = hyperbolic_at(
        w.mul(two, self.imag),
        width,
      )
      let denominator = w.add(twice_cosine, twice_cosh)
      both_rounded(
        {
          real: w.div(twice_sine, denominator),
          imag: w.div(twice_hyperbolic, denominator),
        },
        precision,
        Nearest,
      )
    },
    c,
  )
}

///|
fn sinh_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let (hyperbolic, cosh_x) = hyperbolic_at(value.real, width)
  let (sine, cosine) = sin_cos_at(value.imag, width)
  both_rounded(
    { real: w.mul(hyperbolic, cosine), imag: w.mul(cosh_x, sine), },
    precision,
    Nearest,
  )
}

///|
/// `sinh z` at the context's width and direction.
pub fn BigComplex::sinh(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => sinh_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn cosh_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let (hyperbolic, cosh_x) = hyperbolic_at(value.real, width)
  let (sine, cosine) = sin_cos_at(value.imag, width)
  both_rounded(
    { real: w.mul(cosh_x, cosine), imag: w.mul(hyperbolic, sine), },
    precision,
    Nearest,
  )
}

///|
/// `cosh z` at the context's width and direction.
pub fn BigComplex::cosh(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => cosh_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
/// `tanh z = (sinh 2x + j sin 2y) / (cosh 2x + cos 2y)`, the hyperbolic twin of
/// the tangent's quotient form: `cosh 2x >= 1` keeps the divisor away from zero.
pub fn BigComplex::tanh(self : BigComplex, context? : Context) -> BigComplex {
  let c = context_of(context, inherited_of(self))
  if has_special(self) {
    return nan_pair(c.precision)
  }
  directed_pair(
    precision => {
      let width = complex_width(precision)
      let w = Context::new(width)
      let two = BigFloat::of_int(2, context=w)
      let (twice_hyperbolic, twice_cosh) = hyperbolic_at(
        w.mul(two, self.real),
        width,
      )
      let (twice_sine, twice_cosine) = sin_cos_at(w.mul(two, self.imag), width)
      let denominator = w.add(twice_cosh, twice_cosine)
      both_rounded(
        {
          real: w.div(twice_hyperbolic, denominator),
          imag: w.div(twice_sine, denominator),
        },
        precision,
        Nearest,
      )
    },
    c,
  )
}

///|
fn asin_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let one = unit_pair(width)
  let swept : BigComplex = { real: value.imag.neg(), imag: value.real, }
  let inside = difference_of(one, product_of(value, value, w), w)
  let log = ln_of(sum_of(swept, sqrt_of(inside, width), w), width)
  both_rounded({ real: log.imag, imag: log.real.neg(), }, precision, Nearest)
}

///|
/// `asin z` at the context's width and direction.
pub fn BigComplex::asin(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => asin_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn acos_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let one = unit_pair(width)
  let inside = difference_of(one, product_of(value, value, w), w)
  let root = sqrt_of(inside, width)
  let turned : BigComplex = { real: root.imag.neg(), imag: root.real, }
  let log = ln_of(sum_of(value, turned, w), width)
  both_rounded({ real: log.imag, imag: log.real.neg(), }, precision, Nearest)
}

///|
/// `acos z` at the context's width and direction.
pub fn BigComplex::acos(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => acos_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn atan_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let one = unit_pair(width)
  let swept : BigComplex = { real: value.imag.neg(), imag: value.real, }
  let below = ln_of(difference_of(one, swept, w), width)
  let above = ln_of(sum_of(one, swept, w), width)
  let difference = difference_of(below, above, w)
  let two = BigFloat::of_int(2, context=w)
  both_rounded(
    {
      real: w.div(difference.imag.neg(), two),
      imag: w.div(difference.real, two),
    },
    precision,
    Nearest,
  )
}

///|
/// `atan z` at the context's width and direction.
pub fn BigComplex::atan(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => atan_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn asinh_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let one = unit_pair(width)
  let inside = sum_of(product_of(value, value, w), one, w)
  let sum = sum_of(value, sqrt_of(inside, width), w)
  both_rounded(ln_of(sum, width), precision, Nearest)
}

///|
/// `asinh z` at the context's width and direction.
pub fn BigComplex::asinh(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => asinh_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn acosh_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let one = unit_pair(width)
  let left = sqrt_of(difference_of(value, one, w), width)
  let right = sqrt_of(sum_of(value, one, w), width)
  let sum = sum_of(value, product_of(left, right, w), w)
  both_rounded(ln_of(sum, width), precision, Nearest)
}

///|
/// `acosh z` at the context's width and direction.
pub fn BigComplex::acosh(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => acosh_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}

///|
fn atanh_of(value : BigComplex, precision : Int32) -> BigComplex {
  let width = complex_width(precision)
  let w = Context::new(width)
  let one = unit_pair(width)
  let above = ln_of(sum_of(one, value, w), width)
  let below = ln_of(difference_of(one, value, w), width)
  let difference = difference_of(above, below, w)
  let two = BigFloat::of_int(2, context=w)
  both_rounded(
    { real: w.div(difference.real, two), imag: w.div(difference.imag, two), },
    precision,
    Nearest,
  )
}

///|
/// `atanh z` at the context's width and direction.
pub fn BigComplex::atanh(self : BigComplex, context? : Context) -> BigComplex {
  directed_pair(
    precision => atanh_of(self, precision),
    context_of(context, inherited_of(self)),
  )
}
