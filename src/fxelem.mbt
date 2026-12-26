// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Fixed-point constants and elementary transcendental functions.

///|
/// The square root, rounded down to the width.
pub fn Fixed::sqrt(self : Fixed) -> Fixed {
  if self.mantissa < 0N {
    abort("Fixed::sqrt: the argument is negative")
  }
  { mantissa: floor_sqrt(self.mantissa << self.bits), bits: self.bits, }
}

///|
/// Integer square root by Newton's method: largest `r` with `r * r <= n`.
fn floor_sqrt(n : @bigint.BigInt) -> @bigint.BigInt {
  let zero = @bigint.BigInt::from_int(0)
  if n.compare(zero) <= 0 {
    return zero
  }
  let length = n.bit_length()
  let mut guess = @bigint.BigInt::from_int(1) << (length / 2 + 1)
  while true {
    let next = (guess + n / guess) >> 1
    if next.compare(guess) >= 0 {
      break
    }
    guess = next
  }
  guess
}

///|
const CONSTANT_BITS : Int32 = 390

///|
fn inverse_series(
  n : Int32,
  scale : Int32,
  hyperbolic~ : Bool,
) -> @bigint.BigInt {
  let divisor = @bigint.BigInt::from_int(n * n)
  let mut power = (1N << scale) / @bigint.BigInt::from_int(n)
  let mut sum = power
  let mut k : Int32 = 1
  while !power.is_zero() {
    power = power / divisor
    let term = power / @bigint.BigInt::from_int(2 * k + 1)
    sum = if hyperbolic || k % 2 == 0 { sum + term } else { sum - term }
    k = k + 1
  }
  sum
}

///|
/// `ln(2)` at the given width, `2 atanh(1/3)` past the width of the constant.
pub fn Fixed::ln2(bits : Int32) -> Fixed {
  if bits <= CONSTANT_BITS {
    return Fixed::of_scaled(
      "0693147180559945309417232121458176568075500134360255254120680009493393621969694715605863326996418687542001481020570685733",
      120, bits,
    )
  }
  let scale = bits + 32
  { mantissa: inverse_series(3, scale, hyperbolic=true) << 1 >> 32, bits, }
}

///|
/// Pi at the given width, Machin's formula past the width of the constant.
pub fn Fixed::pi(bits : Int32) -> Fixed {
  if bits <= CONSTANT_BITS {
    return Fixed::of_scaled(
      "3141592653589793238462643383279502884197169399375105820974944592307816406286208998628034825342117067982148086513282306647",
      120, bits,
    )
  }
  let scale = bits + 32
  let fifth = inverse_series(5, scale, hyperbolic=false)
  let far = inverse_series(239, scale, hyperbolic=false)
  { mantissa: ((fifth << 4) - (far << 2)) >> 32, bits, }
}

///|
/// `e^x`, by range reduction to `-ln(2)/2 .. ln(2)/2` and a Taylor series.
pub fn Fixed::exp(self : Fixed) -> Fixed {
  let bits = self.bits
  if self.is_zero() {
    return Fixed::one(bits)
  }
  let base = Fixed::ln2(bits)
  let steps = (self / base).floor_to_int()
  if steps > 100000 || steps < -100000 {
    abort("Fixed::exp: the exponent is beyond the fixed-point range")
  }
  let rest = self - Fixed::of_int(steps, bits) * base
  let mut term = Fixed::one(bits)
  let mut sum = Fixed::one(bits)
  let mut n : Int32 = 0
  while !term.is_zero() {
    n = n + 1
    term = term * rest / Fixed::of_int(n, bits)
    sum = sum + term
  }
  if steps >= 0 {
    { mantissa: sum.mantissa << steps, bits, }
  } else {
    { mantissa: sum.mantissa >> (0 - steps), bits, }
  }
}

///|
/// The natural logarithm, by `ln(m) + k ln(2)` with `m` in `1..2` and the
/// `atanh` series for `ln(m)`.
pub fn Fixed::ln(self : Fixed) -> Fixed {
  let bits = self.bits
  if self.mantissa <= 0N {
    abort("Fixed::ln: the argument is not positive")
  }
  let length = self.mantissa.bit_length()
  let exponent : Int32 = length - 1 - bits
  let scaled = if exponent >= 0 {
    self.mantissa >> exponent
  } else {
    self.mantissa << (0 - exponent)
  }
  let mantissa = { mantissa: scaled, bits, }
  let one = Fixed::one(bits)
  let z = (mantissa - one) / (mantissa + one)
  let squared = z * z
  let mut term = z
  let mut sum = z
  let mut i : Int32 = 0
  while !term.is_zero() {
    i = i + 1
    term = term * squared
    sum = sum + term / Fixed::of_int(2 * i + 1, bits)
  }
  sum * Fixed::of_int(2, bits) +
  Fixed::ln2(bits) * Fixed::of_int(exponent, bits)
}

///|
/// `e^x - 1`.
///
/// For a small argument the exponential's series, with the constant one left
/// out of the sum, is the answer: the terms fall from `x` and it is a handful
/// of them, and nothing is built that the answer does not carry. For a larger
/// argument the exponential has grown far from one, and taking one off is a
/// single truncation, so the ordinary exponential is called.
pub fn Fixed::expm1(self : Fixed) -> Fixed {
  let bits = self.bits
  if self.is_zero() {
    return Fixed::zero(bits)
  }
  if self.abs().to_double() <= 0.5 {
    let mut term = self
    let mut sum = self
    let mut n : Int32 = 1
    while !term.is_zero() {
      n = n + 1
      term = term * self / Fixed::of_int(n, bits)
      sum = sum + term
    }
    sum
  } else {
    self.exp() - Fixed::one(bits)
  }
}

///|
/// `ln(1 + x)`.
///
/// The two-argument form `ln(1 + x) = 2 atanh(x / (2 + x))` is summed from `x`
/// directly: for `x` a half or less in magnitude the argument of the series is
/// a third of `x` or less, so a few terms reach the width, and the value is
/// built from `x` rather than from `1 + x`. Past a half the ordinary logarithm
/// of `1 + x` is called instead.
///
/// An argument at or below minus one has `1 + x` at or below zero, and the
/// logarithm of that stops the program as the logarithm of a non-positive number
/// does.
pub fn Fixed::log1p(self : Fixed) -> Fixed {
  let bits = self.bits
  if self <= Fixed::of_int(-1, bits) {
    abort("Fixed::log1p: the argument is at or below minus one")
  }
  if self.is_zero() {
    return Fixed::zero(bits)
  }
  let one = Fixed::one(bits)
  if self.abs().to_double() <= 0.5 {
    let z = self / (one + one + self)
    let negative = z.mantissa < 0N
    let magnitude = z.abs()
    let squared = magnitude * magnitude
    let mut term = magnitude
    let mut sum = magnitude
    let mut i : Int32 = 0
    while !term.is_zero() {
      i = i + 1
      term = term * squared
      sum = sum + term / Fixed::of_int(2 * i + 1, bits)
    }
    let answer = sum * Fixed::of_int(2, bits)
    if negative {
      -answer
    } else {
      answer
    }
  } else {
    (one + self).ln()
  }
}

///|
/// `x^y`, through `exp(y ln x)`. The base must be positive: a fixed-point value
/// has no branch for a negative base and a fractional exponent.
pub fn Fixed::pow(self : Fixed, exponent : Fixed) -> Fixed {
  let bits = self.bits
  if self.is_zero() {
    return Fixed::zero(bits)
  }
  if self.mantissa < 0N {
    abort("Fixed::pow: the base must be positive")
  }
  (exponent * self.ln()).exp()
}

///|
fn reduce_turn(x : Fixed) -> Fixed {
  let bits = x.bits
  let pi = Fixed::pi(bits)
  let turn = pi * Fixed::of_int(2, bits)
  let r = x - turn * Fixed::of_int((x / turn).floor_to_int(), bits)
  if r > pi {
    r - turn
  } else if r < -pi {
    r + turn
  } else {
    r
  }
}

///|
/// The sine, by range reduction to `-pi .. pi` and the Taylor series.
pub fn Fixed::sin(self : Fixed) -> Fixed {
  let bits = self.bits
  if self.abs().to_double() > 1.0e6 {
    abort("Fixed::sin: the argument is beyond the range a fixed point reduces")
  }
  let r = reduce_turn(self)
  let squared = r * r
  let mut term = r
  let mut sum = r
  let mut n : Int32 = 0
  while !term.is_zero() {
    n = n + 1
    term = -(term * squared / Fixed::of_int(2 * n * (2 * n + 1), bits))
    sum = sum + term
  }
  sum
}

///|
/// The cosine, by the same reduction and the Taylor series that starts at one.
pub fn Fixed::cos(self : Fixed) -> Fixed {
  let bits = self.bits
  if self.abs().to_double() > 1.0e6 {
    abort("Fixed::cos: the argument is beyond the range a fixed point reduces")
  }
  let r = reduce_turn(self)
  let squared = r * r
  let mut term = Fixed::one(bits)
  let mut sum = Fixed::one(bits)
  let mut n : Int32 = 0
  while !term.is_zero() {
    n = n + 1
    term = -(term * squared / Fixed::of_int((2 * n - 1) * (2 * n), bits))
    sum = sum + term
  }
  sum
}

///|
/// The arctangent, by halving the angle until the series converges and doubling
/// the result back. `atan x = 2 atan (x / (1 + sqrt(1 + x^2)))` holds for every
/// `x`, and each halving quarters the argument, so the Taylor series is reached
/// after a handful of steps from anywhere.
pub fn Fixed::atan(self : Fixed) -> Fixed {
  let bits = self.bits
  let one = Fixed::one(bits)
  let negative = self.mantissa.compare(@bigint.BigInt::from_int(0)) < 0
  let mut x = self.abs()
  let mut halvings : Int32 = 0
  while 0.1 < x.to_double() && halvings < 40 {
    x = x / (one + (one + x * x).sqrt())
    halvings = halvings + 1
  }
  let squared = x * x
  let mut term = x
  let mut sum = x
  let mut n : Int32 = 0
  while !term.is_zero() {
    n = n + 1
    term = -(term * squared)
    sum = sum + term / Fixed::of_int(2 * n + 1, bits)
  }
  let scaled = { mantissa: sum.mantissa << halvings, bits, }
  if negative {
    -scaled
  } else {
    scaled
  }
}
