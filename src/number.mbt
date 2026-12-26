// The numeric tower: one value that can be any of the four kinds.

///|
/// A number of any kind, as the tower arranges them.
///
/// Promotion goes `Int` → `Fraction` → `Float` → `Complex`. Comparison is
/// exact across the tower: an integer is never rounded to a float to be
/// compared with one.
pub(all) enum Number {
  Int(@bigint.BigInt)
  Float(Double)
  Fraction(Fraction)
  Complex(Complex)
}

///|
fn rank(n : Number) -> Int32 {
  match n {
    Int(_) => 0
    Fraction(_) => 1
    Float(_) => 2
    Complex(_) => 3
  }
}

///|
fn number_to_double(n : Number) -> Double {
  match n {
    Int(v) => big_to_double(v)
    Float(f) => f
    Fraction(f) => fraction_to_double_or_inf(f)
    Complex(z) => z.re
  }
}

///|
/// `a / b`, with Python's result kinds: two integers divide to a float, a
/// fraction stays exact, and a complex number is complex.
pub fn Number::divide(self : Number, other : Number) -> Number raise Refused {
  let level = if rank(self) > rank(other) { rank(self) } else { rank(other) }
  match level {
    0 =>
      match (self, other) {
        (Int(a), Int(b)) => {
          if b == 0N {
            raise ZeroDivision
          }
          let neg = (a < 0N) != (b < 0N)
          let an = if a < 0N { -a } else { a }
          let bn = if b < 0N { -b } else { b }
          Number::Float(ratio_to_double(neg, an, bn))
        }
        _ => Number::Int(0N)
      }
    1 =>
      match (as_fraction(self), as_fraction(other)) {
        (Some(a), Some(b)) =>
          Number::Fraction(a.divide(b) catch { (err : Refused) => raise err })
        _ => Number::Int(0N)
      }
    2 => {
      if number_to_double(other) == 0.0 {
        raise ZeroDivision
      }
      Number::Float(number_to_double(self) / number_to_double(other))
    }
    _ =>
      Number::Complex(
        as_complex(self).divide(as_complex(other)) catch {
          (err : Refused) => raise err
        },
      )
  }
}

///|
/// `a // b`.
pub fn Number::floordiv(self : Number, other : Number) -> Number raise Refused {
  match (self, other) {
    (Int(a), Int(b)) =>
      Number::Int(floordiv(a, b) catch { (err : Refused) => raise err })
    (Complex(_), _) | (_, Complex(_)) =>
      raise Domain(reason="complex numbers have no floor division")
    _ => {
      let divisor = number_to_double(other)
      if divisor == 0.0 {
        raise ZeroDivision
      }
      match (as_fraction(self), as_fraction(other)) {
        (Some(a), Some(b)) => Number::Int(a.floor_divide_big(b))
        _ => Number::Float(@math.floor(number_to_double(self) / divisor))
      }
    }
  }
}

///|
/// `a % b`: the remainder that takes the sign of the divisor.
pub fn Number::floor_mod(self : Number, other : Number) -> Number raise Refused {
  match (self, other) {
    (Int(a), Int(b)) =>
      Number::Int(floor_mod(a, b) catch { (err : Refused) => raise err })
    (Complex(_), _) | (_, Complex(_)) =>
      raise Domain(reason="complex numbers have no modulo")
    _ => {
      let divisor = number_to_double(other)
      if divisor == 0.0 {
        raise ZeroDivision
      }
      match (as_fraction(self), as_fraction(other)) {
        (Some(a), Some(b)) => Number::Fraction(a.modulo(b))
        _ => {
          let dividend = number_to_double(self)
          let mut r = dividend % divisor
          if r != 0.0 && (r < 0.0) != (divisor < 0.0) {
            r += divisor
          }
          Number::Float(r)
        }
      }
    }
  }
}

///|
/// `a ** b`.
pub fn Number::pow(self : Number, exponent : Number) -> Number raise Refused {
  match (self, exponent) {
    (Int(base), Int(e)) =>
      if e >= 0N {
        Number::Int(power(base, e) catch { (err : Refused) => raise err })
      } else {
        let den = base.pow(-e)
        if den == 0N {
          raise ZeroDivision
        }
        let neg = den < 0N
        Number::Float(ratio_to_double(neg, if neg { -den } else { den }, 1N))
      }
    (Fraction(base), Int(e)) =>
      Number::Fraction(base.pow(e) catch { (err : Refused) => raise err })
    (Complex(base), _) =>
      Number::Complex(
        base.pow(as_complex(exponent)) catch {
          (err : Refused) => raise err
        },
      )
    (_, Complex(exp)) =>
      Number::Complex(
        as_complex(self).pow(exp) catch {
          (err : Refused) => raise err
        },
      )
    _ =>
      Number::Float(
        @math.pow(number_to_double(self), number_to_double(exponent)),
      )
  }
}

///|
/// Compare two real numbers, exactly.
///
/// Raises `Domain` for a NaN operand and for a complex number with a non-zero
/// imaginary part, which Python refuses to order.
pub fn Number::compare_numeric(
  self : Number,
  other : Number,
) -> Int32 raise Refused {
  match (self, other) {
    (Complex(_), _) | (_, Complex(_)) =>
      raise Domain(reason="complex numbers are not ordered")
    (Int(a), Int(b)) => a.compare(b)
    (Float(a), Float(b)) => compare_floats(a, b)
    (Fraction(a), Fraction(b)) => a.compare(b)
    (Int(a), Float(b)) => compare_int_float(a, b)
    (Float(a), Int(b)) => -compare_int_float(b, a)
    (Fraction(a), Float(b)) => compare_fraction_float(a, b)
    (Float(a), Fraction(b)) => -compare_fraction_float(b, a)
    _ =>
      match (as_exact_real(self), as_exact_real(other)) {
        (Some(a), Some(b)) => a.compare(b)
        _ => raise Domain(reason="these numbers are not ordered")
      }
  }
}

///|
fn as_exact_real(n : Number) -> Fraction? {
  match n {
    Complex(z) =>
      if z.im == 0.0 && !z.re.is_nan() {
        as_fraction(Number::Float(z.re))
      } else {
        None
      }
    _ => as_fraction(n)
  }
}

///|
fn compare_floats(a : Double, b : Double) -> Int32 raise Refused {
  if a.is_nan() || b.is_nan() {
    raise Domain(reason="NaN is not ordered")
  }
  if a < b {
    -1
  } else if a > b {
    1
  } else {
    0
  }
}

///|
fn compare_int_float(a : @bigint.BigInt, b : Double) -> Int32 raise Refused {
  if b.is_nan() {
    raise Domain(reason="NaN is not ordered")
  }
  if b.is_inf() {
    return if b > 0.0 { -1 } else { 1 }
  }
  let (neg, num, den) = double_ratio(b)
  let scaled = if neg { -(a * den) } else { a * den }
  scaled.compare(num)
}

///|
fn compare_fraction_float(a : Fraction, b : Double) -> Int32 raise Refused {
  if b.is_nan() {
    raise Domain(reason="NaN is not ordered")
  }
  if b.is_inf() {
    return if b > 0.0 { -1 } else { 1 }
  }
  let (neg, num, den) = double_ratio(b)
  let other = if neg { -(num * a.den) } else { num * a.den }
  (a.num * den).compare(other)
}

///|
/// `a == b`, across the tower: `1 == 1.0 == Fraction(1) == 1 + 0j`.
pub fn Number::equal_numeric(self : Number, other : Number) -> Bool {
  match (self, other) {
    (Int(a), Int(b)) => a == b
    (Float(a), Float(b)) => a == b
    (Fraction(a), Fraction(b)) => a == b
    (Complex(a), Complex(b)) => a == b
    (Complex(z), _) =>
      z.im == 0.0 && Number::equal_numeric(Number::Float(z.re), other)
    (_, Complex(z)) =>
      z.im == 0.0 && Number::equal_numeric(self, Number::Float(z.re))
    _ =>
      match (as_exact_real(self), as_exact_real(other)) {
        (Some(a), Some(b)) => a == b
        _ => false
      }
  }
}

///|
/// The value as a double, or `Overflow` when it is infinite or not real.
pub fn Number::to_double(self : Number) -> Double raise Refused {
  match self {
    Complex(z) =>
      if z.im != 0.0 {
        raise Domain(
          reason="cannot convert a non-real complex number to a float",
        )
      } else {
        z.re
      }
    _ => {
      let value = number_to_double(self)
      if value.is_inf() {
        raise Overflow(reason="number too large to convert to float")
      }
      value
    }
  }
}

///|
pub impl Show for Number with fn to_string(self) {
  match self {
    Int(v) => v.to_string()
    Float(f) => repr_float(f)
    Fraction(f) => f.to_string()
    Complex(z) => repr_complex(z)
  }
}

///|
pub impl Eq for Number with fn equal(self, other) {
  self.equal_numeric(other)
}

///|
pub impl Hash for Number with fn hash_combine(self, hasher) {
  let tag = match self {
    Int(v) => rational_hash_u64(v, 1N)
    Float(f) => double_hash_u64(f)
    Fraction(f) => rational_hash_u64(f.num, f.den)
    Complex(z) => complex_hash_u64(z)
  }
  hasher.combine_uint64(tag)
}

///|
/// Addition stays inside the higher of the two kinds, which is what Python's
/// tower does: an integer plus a fraction is a fraction, never a float.
pub fn Number::add(self : Number, other : Number) -> Number {
  self + other
}

///|
/// Subtraction, spelled out instead of adding a negation: `-0.0 - 0` is
/// `-0.0` and `-0.0 + 0.0` is not.
pub fn Number::sub(self : Number, other : Number) -> Number {
  self - other
}

///|
pub fn Number::mul(self : Number, other : Number) -> Number {
  self * other
}

///|
pub fn Number::neg(self : Number) -> Number {
  -self
}

///|
/// Addition stays inside the higher of the two kinds, which is what Python's
/// tower does: an integer plus a fraction is a fraction, never a float.
pub impl Add for Number with fn add(self, other) {
  let level = if rank(self) > rank(other) { rank(self) } else { rank(other) }
  match level {
    0 =>
      match (self, other) {
        (Int(a), Int(b)) => Number::Int(a + b)
        _ => Number::Int(0N)
      }
    1 =>
      match (as_fraction(self), as_fraction(other)) {
        (Some(a), Some(b)) => Number::Fraction(a + b)
        _ => Number::Int(0N)
      }
    2 => Number::Float(number_to_double(self) + number_to_double(other))
    _ => Number::Complex(as_complex(self) + as_complex(other))
  }
}

///|
/// Subtraction, spelled out instead of adding a negation: `-0.0 - 0` is
/// `-0.0` and `-0.0 + 0.0` is not.
pub impl Sub for Number with fn sub(self, other) {
  let level = if rank(self) > rank(other) { rank(self) } else { rank(other) }
  match level {
    0 =>
      match (self, other) {
        (Int(a), Int(b)) => Number::Int(a - b)
        _ => Number::Int(0N)
      }
    1 =>
      match (as_fraction(self), as_fraction(other)) {
        (Some(a), Some(b)) => Number::Fraction(a - b)
        _ => Number::Int(0N)
      }
    2 => Number::Float(number_to_double(self) - number_to_double(other))
    _ => Number::Complex(as_complex(self) - as_complex(other))
  }
}

///|
pub impl Mul for Number with fn mul(self, other) {
  let level = if rank(self) > rank(other) { rank(self) } else { rank(other) }
  match level {
    0 =>
      match (self, other) {
        (Int(a), Int(b)) => Number::Int(a * b)
        _ => Number::Int(0N)
      }
    1 =>
      match (as_fraction(self), as_fraction(other)) {
        (Some(a), Some(b)) => Number::Fraction(a * b)
        _ => Number::Int(0N)
      }
    2 => Number::Float(number_to_double(self) * number_to_double(other))
    _ => Number::Complex(as_complex(self) * as_complex(other))
  }
}
