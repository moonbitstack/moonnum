// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Fixed-point real `mantissa / 2^bits`: core type, conversions, formatting, and arithmetic.

///|
/// A real number carried as `mantissa / 2^bits`.
///
/// `bits` is the number of fractional bits, so the value has about
/// `bits * 0.301` decimal digits after the point. An operation keeps the left
/// operand's width and brings the right one to it, so two widths give the answer
/// the left width can hold rather than a wrong one.
///
/// A value outside an operation's domain, such as the square root of a negative
/// number, stops the program with the reason, as a division of integers by zero
/// does: these operations are written with `+` and `*` and cannot raise. Text from
/// outside goes through `parse_fixed`, which does.
pub struct Fixed {
  mantissa : @bigint.BigInt
  bits : Int32
}

///|
/// The fractional bits for a requested count of decimal digits, with guard bits
/// left for the truncation each operation drops.
pub fn Fixed::bits_for_digits(digits : Int32) -> Int32 {
  digits * 10 / 3 + 48
}

///|
/// The decimal digits a width can represent, guard bits included.
pub fn Fixed::digits_for_bits(bits : Int32) -> Int32 {
  bits * 3 / 10
}

///|
/// The same value at another width: exact when it widens, truncated when it narrows.
pub fn Fixed::at(self : Fixed, bits : Int32) -> Fixed {
  let shift = bits - self.bits
  {
    mantissa: if shift >= 0 {
      self.mantissa << shift
    } else {
      self.mantissa >> (0 - shift)
    },
    bits,
  }
}

///|
/// Zero at the given width.
pub fn Fixed::zero(bits : Int32) -> Fixed {
  { mantissa: @bigint.BigInt::from_int(0), bits, }
}

///|
/// One at the given width.
pub fn Fixed::one(bits : Int32) -> Fixed {
  { mantissa: @bigint.BigInt::from_int(1) << bits, bits, }
}

///|
/// An integer at the given width.
pub fn Fixed::of_int(value : Int32, bits : Int32) -> Fixed {
  { mantissa: @bigint.BigInt::from_int(value) << bits, bits, }
}

///|
/// `integer / 10^places` at the given width: how a decimal constant such as pi
/// is seeded without a parser.
pub fn Fixed::of_scaled(
  integer : String,
  places : Int32,
  bits : Int32,
) -> Fixed {
  let numerator = scanned(integer) << bits
  { mantissa: numerator / pow10(places), bits, }
}

///|
/// The absolute value.
pub fn Fixed::abs(self : Fixed) -> Fixed {
  if self.mantissa < 0N {
    -self
  } else {
    self
  }
}

///|
/// Whether the value is exactly zero.
pub fn Fixed::is_zero(self : Fixed) -> Bool {
  self.mantissa.is_zero()
}

///|
/// Whether the two are within `tolerance` of each other.
pub fn Fixed::approx(self : Fixed, other : Fixed, tolerance : Fixed) -> Bool {
  (self - other).abs() <= tolerance
}

///|
fn Fixed::floor_to_int(self : Fixed) -> Int32 {
  (self.mantissa >> self.bits).to_int()
}

///|
/// A decimal literal at the given width: `"0.5772156649"`, `"-3.14"`, `"1e-40"`.
///
/// This is how a constant that is known to more digits than a double holds gets
/// into a computation without a caller having to hand-count the places. The
/// digits are read as an integer and divided by the matching power of ten once,
/// so the only rounding is that single division. It is for constants a program
/// carries; text from outside goes through `parse_fixed`.
pub fn Fixed::of_decimal(text : String, bits : Int32) -> Fixed {
  let length = text.length()
  let mut index = 0
  let mut negative = false
  if length > 0 && text.get_char(0) == Some('-') {
    negative = true
    index = 1
  }
  let mut exponent = 0
  let mut exponent_negative = false
  let mut mantissa_end = length
  let mut probe = index
  while probe < length {
    let c = text.get_char(probe).unwrap()
    if c == 'e' || c == 'E' {
      mantissa_end = probe
      let mut e = probe + 1
      if e < length &&
        (text.get_char(e) == Some('-') || text.get_char(e) == Some('+')) {
        exponent_negative = text.get_char(e) == Some('-')
        e = e + 1
      }
      while e < length {
        exponent = exponent * 10 + (text.get_char(e).unwrap().to_int() - 48)
        e = e + 1
      }
      break
    }
    probe = probe + 1
  }
  let mut point = mantissa_end
  let mut probe = index
  while probe < mantissa_end {
    if text.get_char(probe).unwrap() == '.' {
      point = probe
      break
    }
    probe = probe + 1
  }
  let whole = if point > index { text[index:point].to_owned() } else { "" }
  let fraction = if point < mantissa_end {
    text[point + 1:mantissa_end].to_owned()
  } else {
    ""
  }
  let digits = whole + fraction
  let places = fraction.length() -
    (if exponent_negative { 0 - exponent } else { exponent })
  if digits == "" {
    abort("Fixed::of_decimal: no digits in `\{text}`")
  }
  let numerator = { mantissa: scanned(digits) << bits, bits, }
  let magnitude = if places >= 0 { places } else { 0 - places }
  let scale = { mantissa: pow10(magnitude) << bits, bits, }
  let value = if places >= 0 { numerator / scale } else { numerator * scale }
  if negative {
    -value
  } else {
    value
  }
}

///|
/// The value as a double, to the precision a double holds.
pub fn Fixed::to_double(self : Fixed) -> Double {
  let zero = @bigint.BigInt::from_int(0)
  let negative = self.mantissa.compare(zero) < 0
  let magnitude = if negative { -self.mantissa } else { self.mantissa }
  let length = magnitude.bit_length()
  if length == 0 {
    return 0.0
  }
  let keep = 62
  let shift = if length > keep { length - keep } else { 0 }
  let top = (magnitude >> shift).to_int64().to_double()
  let exponent : Int32 = shift - self.bits
  let scaled = top * @math.pow(2.0, exponent.to_double())
  if negative {
    -scaled
  } else {
    scaled
  }
}

///|
/// The value in decimal with `places` digits after the point, rounded half away from zero.
pub fn Fixed::to_decimal(self : Fixed, places : Int32) -> String {
  let negative = self.mantissa < 0N
  let magnitude = if negative { -self.mantissa } else { self.mantissa }
  let half = if self.bits > 0 { 1N << (self.bits - 1) } else { 0N }
  let scaled = (magnitude * pow10(places) + half) >> self.bits
  let digits = scaled.to_string()
  let padded = if digits.length() <= places {
    "0".repeat(places + 1 - digits.length()) + digits
  } else {
    digits
  }
  let point = padded.length() - places
  let whole = padded[:point].to_owned()
  let fraction = padded[point:].to_owned()
  let sign = if negative && !scaled.is_zero() { "-" } else { "" }
  if places == 0 {
    sign + whole
  } else {
    sign + whole + "." + fraction
  }
}

///|
/// A decimal literal from outside: an optional sign, digits with an optional point,
/// and an optional exponent. Anything else is refused with where it stopped.
pub fn parse_fixed(text : StringView, bits : Int32) -> Fixed raise Refused {
  let n = text.length()
  let mut i = 0
  let digit = (at : Int32) => at < n && text[at] >= '0' && text[at] <= '9'
  if i < n && (text[i] == '+' || text[i] == '-') {
    i = i + 1
  }
  let start = i
  while digit(i) {
    i = i + 1
  }
  let mut seen = i - start
  if i < n && text[i] == '.' {
    i = i + 1
    let fraction = i
    while digit(i) {
      i = i + 1
    }
    seen = seen + i - fraction
  }
  if seen == 0 {
    raise Malformed(at=i, reason="a number needs a digit")
  }
  if i < n && (text[i] == 'e' || text[i] == 'E') {
    i = i + 1
    if i < n && (text[i] == '+' || text[i] == '-') {
      i = i + 1
    }
    if !digit(i) {
      raise Malformed(at=i, reason="an exponent needs a digit")
    }
    while digit(i) {
      i = i + 1
    }
  }
  if i != n {
    raise Malformed(at=i, reason="this is not part of a number")
  }
  let owned = text.to_owned()
  let literal = if owned.has_prefix("+") { owned[1:].to_owned() } else { owned }
  Fixed::of_decimal(literal, bits)
}

///|
/// The value at the digits its width was asked for, without trailing zeros: the
/// guard bits `bits_for_digits` adds are rounding margin, not digits to print.
pub impl Show for Fixed with fn to_string(self) {
  let digits = if self.bits > 48 { ((self.bits - 48) * 3 + 9) / 10 } else { 0 }
  let text = self.to_decimal(digits)
  if digits == 0 {
    return text
  }
  let mut end = text.length()
  while end > 0 && text[end - 1] == '0' {
    end = end - 1
  }
  if text[end - 1] == '.' {
    text[:end + 1].to_owned()
  } else {
    text[:end].to_owned()
  }
}

///|
pub impl Show for Fixed with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub impl Eq for Fixed with fn equal(self, other) {
  self.compare(other) == 0
}

///|
/// Compared at the wider of the two widths, so neither side loses a digit first.
pub impl Compare for Fixed with fn compare(self, other) {
  let bits = if self.bits >= other.bits { self.bits } else { other.bits }
  self.at(bits).mantissa.compare(other.at(bits).mantissa)
}

///|
pub impl Add for Fixed with fn add(self, other) {
  { mantissa: self.mantissa + other.at(self.bits).mantissa, bits: self.bits, }
}

///|
pub impl Sub for Fixed with fn sub(self, other) {
  { mantissa: self.mantissa - other.at(self.bits).mantissa, bits: self.bits, }
}

///|
/// Truncated back to the left width.
pub impl Mul for Fixed with fn mul(self, other) {
  {
    mantissa: (self.mantissa * other.at(self.bits).mantissa) >> self.bits,
    bits: self.bits,
  }
}

///|
/// Truncated to the left width. A zero divisor stops the program, as it does for
/// the integers underneath.
pub impl Div for Fixed with fn div(self, other) {
  let divisor = other.at(self.bits).mantissa
  if divisor.is_zero() {
    abort("Fixed::div: division by zero")
  }
  { mantissa: (self.mantissa << self.bits) / divisor, bits: self.bits, }
}

///|
pub impl Neg for Fixed with fn neg(self) {
  { mantissa: -self.mantissa, bits: self.bits, }
}

///|
pub extend Fixed with Show::{to_string, output}

///|
pub extend Fixed with Eq::{equal, not_equal}

///|
pub extend Fixed with Compare::{compare, lt, le, gt, ge}

///|
pub extend Fixed with Add::{add}

///|
pub extend Fixed with Sub::{sub}

///|
pub extend Fixed with Mul::{mul}

///|
pub extend Fixed with Div::{div}

///|
pub extend Fixed with Neg::{neg}
