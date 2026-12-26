// Exact rationals, kept in lowest terms with a positive denominator.

///|
/// A rational number. `den` is always positive and `gcd(num, den)` is always 1,
/// so `num` and `den` can be read directly.
///
/// Adds, subtracts, multiplies, negates, compares with `==` and an ordering;
/// division is `Fraction::divide` because it can refuse a zero divisor.
pub(all) struct Fraction {
  num : @bigint.BigInt
  den : @bigint.BigInt
}

///|
/// Build from a known non-zero denominator, reducing via Binary GCD and fixing the sign.
fn make(num : @bigint.BigInt, den : @bigint.BigInt) -> Fraction {
  let mut n = num
  let mut d = den
  if d < 0N {
    n = -n
    d = -d
  }
  if n == 0N {
    return { num: 0N, den: 1N, }
  }
  let common = gcd(n, d)
  if common > 1N {
    n = n / common
    d = d / common
  }
  { num: n, den: d, }
}

///|
/// `Fraction(num, den)`.
pub fn Fraction::new(
  num : @bigint.BigInt,
  den : @bigint.BigInt,
) -> Fraction raise Refused {
  if den == 0N {
    raise ZeroDivision
  }
  make(num, den)
}

///|
/// The integer `n` as a fraction.
pub fn Fraction::of_int(n : @bigint.BigInt) -> Fraction {
  { num: n, den: 1N, }
}

///|
/// The exact value of a float, as a fraction. `0.1` is not `1/10` here; it is
/// `3602879701896397/36028797018963968`, which is what the double holds.
pub fn Fraction::of_float(d : Double) -> Fraction raise Refused {
  if d.is_nan() {
    raise Domain(reason="cannot convert NaN to a fraction")
  }
  if d.is_inf() {
    raise Overflow(reason="cannot convert an infinity to a fraction")
  }
  let (neg, num, den) = double_ratio(d)
  make(if neg { -num } else { num }, den)
}

///|
/// The numerator, with the sign.
pub fn Fraction::numerator(self : Fraction) -> @bigint.BigInt {
  self.num
}

///|
/// The denominator, always positive.
pub fn Fraction::denominator(self : Fraction) -> @bigint.BigInt {
  self.den
}

///|
/// `Fraction.as_integer_ratio`: the pair `(numerator, denominator)`, the same
/// two values the fields hold, in the order Python hands them out.
pub fn Fraction::as_integer_ratio(
  self : Fraction,
) -> (@bigint.BigInt, @bigint.BigInt) {
  (self.num, self.den)
}

///|
/// The value with its fractional part dropped, towards zero: `math.trunc`.
///
/// Core's integer division truncates, so the whole part is one division; the
/// sign falls out of it because the denominator is always positive.
pub fn Fraction::trunc_big(self : Fraction) -> @bigint.BigInt {
  self.num / self.den
}

///|
/// The same value without its sign.
pub fn Fraction::abs(self : Fraction) -> Fraction {
  if self.num < 0N {
    { num: -self.num, den: self.den, }
  } else {
    self
  }
}

///|
/// `self ** exp` for an integer exponent.
///
/// The exponent is applied to the numerator and the denominator separately, so
/// `(2/3) ** 100` is one exact ratio and not a double that nearly is. A negative
/// exponent reciprocates, which is why `0 ** -1` is `ZeroDivision` and
/// `0 ** 0` is `1`, as in Python.
pub fn Fraction::pow(
  self : Fraction,
  exp : @bigint.BigInt,
) -> Fraction raise Refused {
  let magnitude = if exp < 0N { -exp } else { exp }
  let powered = make(self.num.pow(magnitude), self.den.pow(magnitude))
  if exp < 0N {
    powered.reciprocal()
  } else {
    powered
  }
}

///|
/// `1/self`.
pub fn Fraction::reciprocal(self : Fraction) -> Fraction raise Refused {
  if self.num == 0N {
    raise ZeroDivision
  }
  make(self.den, self.num)
}

///|
/// Whether the value is a whole number.
pub fn Fraction::is_integer(self : Fraction) -> Bool {
  self.den == 1N
}

///|
/// The nearest double, or `Overflow` when the value does not fit.
pub fn Fraction::to_double(self : Fraction) -> Double raise Refused {
  let neg = self.num < 0N
  let magnitude = if neg { -self.num } else { self.num }
  let value = ratio_to_double(neg, magnitude, self.den)
  if value.is_inf() {
    raise Overflow(reason="fraction too large to convert to float")
  }
  value
}

///|
/// `math.floor`, as an integer.
pub fn Fraction::floor_big(self : Fraction) -> @bigint.BigInt {
  floor_div_raw(self.num, self.den)
}

///|
/// `math.ceil`, as an integer.
pub fn Fraction::ceil_big(self : Fraction) -> @bigint.BigInt {
  let floor = self.floor_big()
  if floor * self.den == self.num {
    floor
  } else {
    floor + 1N
  }
}

///|
/// `self // other` as an integer: Python's floor division of two fractions.
pub fn Fraction::floor_divide_big(
  self : Fraction,
  other : Fraction,
) -> @bigint.BigInt raise Refused {
  if other.num == 0N {
    raise ZeroDivision
  }
  floor_div_signed(self.num * other.den, self.den * other.num)
}

///|
/// `self % other`: the remainder that takes the sign of the divisor.
pub fn Fraction::modulo(
  self : Fraction,
  other : Fraction,
) -> Fraction raise Refused {
  if other.num == 0N {
    raise ZeroDivision
  }
  let q = floor_div_signed(self.num * other.den, self.den * other.num)
  make(self.num * other.den - q * other.num * self.den, self.den * other.den)
}

///|
/// `round(self)`: the nearest integer, ties to even.
pub fn Fraction::round_big(self : Fraction) -> @bigint.BigInt {
  let floor = self.floor_big()
  let remainder = self.num - floor * self.den
  let twice = remainder * 2N
  let order = twice.compare(self.den)
  if order > 0 || (order == 0 && floor % 2N != 0N) {
    floor + 1N
  } else {
    floor
  }
}

///|
/// `round(self, ndigits)`: round to `ndigits` decimal places, ties to even.
pub fn Fraction::round(self : Fraction, ndigits~ : Int32) -> Fraction {
  let q = if ndigits >= 0 {
    div_round_signed(self.num * pow10(ndigits), self.den)
  } else {
    div_round_signed(self.num, self.den * pow10(-ndigits))
  }
  if ndigits >= 0 {
    make(q, pow10(ndigits))
  } else {
    make(q * pow10(-ndigits), 1N)
  }
}

///|
/// `repr(Fraction(3, 4))`.
pub fn repr_fraction(f : Fraction) -> String {
  "Fraction(" + f.num.to_string() + ", " + f.den.to_string() + ")"
}

///|
/// `str(Fraction(3, 4))`: `3/4`, and `2` when the denominator is one.
pub impl Show for Fraction with fn to_string(self) {
  if self.den == 1N {
    self.num.to_string()
  } else {
    self.num.to_string() + "/" + self.den.to_string()
  }
}

///|
pub impl Default for Fraction with fn default() {
  { num: 0N, den: 1N, }
}

///|
pub impl Eq for Fraction with fn equal(self, other) {
  self.num == other.num && self.den == other.den
}

///|
pub impl Compare for Fraction with fn compare(self, other) {
  (self.num * other.den).compare(other.num * self.den)
}

///|
pub impl Add for Fraction with fn add(self, other) {
  make(self.num * other.den + other.num * self.den, self.den * other.den)
}

///|
pub impl Sub for Fraction with fn sub(self, other) {
  make(self.num * other.den - other.num * self.den, self.den * other.den)
}

///|
pub impl Mul for Fraction with fn mul(self, other) {
  make(self.num * other.num, self.den * other.den)
}

///|
/// `self / other`.
///
/// Division is a function and not an operator here: MoonBit's `Div` trait
/// cannot raise, and a fraction that silently divides by zero or panics would
/// be worse than one that says `ZeroDivision`.
pub fn Fraction::divide(
  self : Fraction,
  other : Fraction,
) -> Fraction raise Refused {
  if other.num == 0N {
    raise ZeroDivision
  }
  make(self.num * other.den, self.den * other.num)
}

///|
pub impl Neg for Fraction with fn neg(self) {
  { num: -self.num, den: self.den, }
}

///|
pub extend Fraction with Show::{to_string, output}

///|
pub extend Fraction with Default::{default}

///|
pub extend Fraction with Eq::{equal, not_equal}

///|
pub extend Fraction with Compare::{compare, lt, le, gt, ge}

///|
pub extend Fraction with Add::{add}

///|
pub extend Fraction with Sub::{sub}

///|
pub extend Fraction with Mul::{mul}

///|
pub extend Fraction with Neg::{neg}
