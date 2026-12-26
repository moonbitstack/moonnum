// Machine-word 64-bit modular arithmetic ring/prime field Z / pZ.

///|
/// Element of `Z / mZ` backed by unsigned 64-bit limbs with overflow-free
/// modular addition and multiplication up to full `UInt64` range.
#derive(Compare)
pub struct Zp64 {
  val : UInt64
  modulus : UInt64
}

///|
fn zp64_adopt(a : Zp64, b : Zp64) -> (Zp64, Zp64) {
  if a.modulus == 0UL && b.modulus != 0UL {
    ({ val: a.val % b.modulus, modulus: b.modulus, }, b)
  } else if b.modulus == 0UL && a.modulus != 0UL {
    (a, { val: b.val % a.modulus, modulus: a.modulus, })
  } else {
    (a, b)
  }
}

///|
fn add_mod_u64(a : UInt64, b : UInt64, m : UInt64) -> UInt64 {
  let x = a % m
  let y = b % m
  if x >= m - y {
    x - (m - y)
  } else {
    x + y
  }
}

///|
fn mul_mod_u64(a : UInt64, b : UInt64, m : UInt64) -> UInt64 {
  let mut res = 0UL
  let mut x = a % m
  let mut y = b % m
  while y > 0UL {
    if (y & 1UL) == 1UL {
      res = add_mod_u64(res, x, m)
    }
    y = y >> 1
    if y > 0UL {
      x = add_mod_u64(x, x, m)
    }
  }
  res
}

///|
/// Construct `val mod modulus`, refusing `modulus == 0UL`.
pub fn Zp64::new(val : UInt64, modulus : UInt64) -> Zp64 raise @moonnum.Refused {
  if modulus == 0UL {
    raise @moonnum.Refused::ZeroDivision
  }
  { val: val % modulus, modulus, }
}

///|
/// Canonical residue in `0 ..< modulus`.
pub fn Zp64::val(self : Zp64) -> UInt64 {
  self.val
}

///|
/// Modulus `m` of this ring element.
pub fn Zp64::modulus(self : Zp64) -> UInt64 {
  self.modulus
}

///|
fn check_same_mod(a : Zp64, b : Zp64) -> Unit raise @moonnum.Refused {
  if a.modulus != b.modulus {
    raise @moonnum.Refused::Domain(reason="modulus mismatch in Zp64")
  }
}

///|
/// Modular sum `self + other`.
pub fn Zp64::add(self : Zp64, other : Zp64) -> Zp64 raise @moonnum.Refused {
  check_same_mod(self, other)
  {
    val: add_mod_u64(self.val, other.val, self.modulus),
    modulus: self.modulus,
  }
}

///|
/// Modular difference `self - other`.
pub fn Zp64::sub(self : Zp64, other : Zp64) -> Zp64 raise @moonnum.Refused {
  check_same_mod(self, other)
  let v = if self.val >= other.val {
    self.val - other.val
  } else {
    self.modulus - (other.val - self.val)
  }
  { val: v, modulus: self.modulus, }
}

///|
/// Modular product `self * other`.
pub fn Zp64::mul(self : Zp64, other : Zp64) -> Zp64 raise @moonnum.Refused {
  check_same_mod(self, other)
  {
    val: mul_mod_u64(self.val, other.val, self.modulus),
    modulus: self.modulus,
  }
}

///|
/// Additive inverse `-self mod modulus`.
pub fn Zp64::neg(self : Zp64) -> Zp64 {
  {
    val: if self.val == 0UL {
      0UL
    } else {
      self.modulus - self.val
    },
    modulus: self.modulus,
  }
}

///|
/// Multiplicative inverse `self^(-1) mod modulus`, raising
/// `ZeroDivision` when `gcd(val, modulus) != 1`.
pub fn Zp64::inv(self : Zp64) -> Zp64 raise @moonnum.Refused {
  let m = @bigint.BigInt::from_uint64(self.modulus)
  let (g, x, _) = @moonnum.gcd_ext(@bigint.BigInt::from_uint64(self.val), m)
  if g != 1N {
    raise @moonnum.Refused::ZeroDivision
  }
  let inv_bi = (x % m + m) % m
  { val: inv_bi.to_uint64(), modulus: self.modulus, }
}

///|
/// Modular exponentiation `self^exp mod modulus` via binary squaring.
pub fn Zp64::pow(self : Zp64, exp : UInt64) -> Zp64 {
  if self.modulus == 1UL {
    return { val: 0UL, modulus: 1UL, }
  }
  let mut res = 1UL
  let mut base = self.val % self.modulus
  let mut e = exp
  while e > 0UL {
    if (e & 1UL) == 1UL {
      res = mul_mod_u64(res, base, self.modulus)
    }
    e = e >> 1
    if e > 0UL {
      base = mul_mod_u64(base, base, self.modulus)
    }
  }
  { val: res, modulus: self.modulus, }
}

///|
pub impl Eq for Zp64 with fn equal(self, other) {
  let (a, b) = zp64_adopt(self, other)
  a.val == b.val && a.modulus == b.modulus
}

///|
pub impl Semiring for Zp64 with fn zero() {
  { val: 0UL, modulus: 0UL, }
}

///|
pub impl Semiring for Zp64 with fn one() {
  { val: 1UL, modulus: 0UL, }
}

///|
pub impl Semiring for Zp64 with fn sr_add(self, other) {
  let (a, b) = zp64_adopt(self, other)
  if a.modulus == 0UL {
    return { val: a.val + b.val, modulus: 0UL, }
  }
  a.add(b) catch {
    _ => { val: 0UL, modulus: a.modulus, }
  }
}

///|
pub impl Semiring for Zp64 with fn sr_mul(self, other) {
  let (a, b) = zp64_adopt(self, other)
  if a.modulus == 0UL {
    return { val: a.val * b.val, modulus: 0UL, }
  }
  a.mul(b) catch {
    _ => { val: 0UL, modulus: a.modulus, }
  }
}

///|
pub impl Ring for Zp64 with fn zero() {
  { val: 0UL, modulus: 0UL, }
}

///|
pub impl Ring for Zp64 with fn one() {
  { val: 1UL, modulus: 0UL, }
}

///|
pub impl Ring for Zp64 with fn r_add(self, other) {
  Semiring::sr_add(self, other)
}

///|
pub impl Ring for Zp64 with fn r_sub(self, other) {
  let (a, b) = zp64_adopt(self, other)
  if a.modulus == 0UL {
    return { val: a.val - b.val, modulus: 0UL, }
  }
  a.sub(b) catch {
    _ => { val: 0UL, modulus: a.modulus, }
  }
}

///|
pub impl Ring for Zp64 with fn r_mul(self, other) {
  Semiring::sr_mul(self, other)
}

///|
pub impl Ring for Zp64 with fn r_neg(self) {
  if self.modulus == 0UL {
    { val: 0UL - self.val, modulus: 0UL, }
  } else {
    self.neg()
  }
}

///|
pub impl Field for Zp64 with fn f_div(self, other) {
  let (a, b) = zp64_adopt(self, other)
  if a.modulus == 0UL {
    if b.val == 0UL {
      raise @moonnum.Refused::ZeroDivision
    }
    return a
  }
  a.mul(b.inv())
}

///|
pub impl Show for Zp64 with fn output(self, logger) {
  logger.write_string(
    self.val.to_string() + " (mod " + self.modulus.to_string() + ")",
  )
}

///|
pub extend Zp64 with Eq::{equal, not_equal}

///|
pub extend Zp64 with Compare::{compare, lt, le, gt, ge}

///|
pub extend Zp64 with Show::{output, to_string}
