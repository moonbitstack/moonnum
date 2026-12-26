// Zero-heap fixed-width 256-bit signed two's-complement integer (`I256`).

///|
/// 256-bit signed two's-complement integer.
#derive(Eq, Hash)
pub struct I256 {
  w3 : UInt64
  w2 : UInt64
  w1 : UInt64
  w0 : UInt64
}

///|
pub let i256_min : I256 = {
  w3: 0x8000_0000_0000_0000UL,
  w2: 0UL,
  w1: 0UL,
  w0: 0UL,
}

///|
pub let i256_max : I256 = {
  w3: 0x7FFF_FFFF_FFFF_FFFFUL,
  w2: 0xFFFF_FFFF_FFFF_FFFFUL,
  w1: 0xFFFF_FFFF_FFFF_FFFFUL,
  w0: 0xFFFF_FFFF_FFFF_FFFFUL,
}

///|
fn I256::as_u256(self : I256) -> U256 {
  { w3: self.w3, w2: self.w2, w1: self.w1, w0: self.w0, }
}

///|
fn U256::as_i256(self : U256) -> I256 {
  { w3: self.w3, w2: self.w2, w1: self.w1, w0: self.w0, }
}

///|
fn I256::is_neg(self : I256) -> Bool {
  self.w3 >> 63 == 1UL
}

///|
fn I256::abs_u256(self : I256) -> U256 {
  if self.is_neg() {
    U256::zero().wrapping_sub(self.as_u256())
  } else {
    self.as_u256()
  }
}

///|
pub fn I256::zero() -> I256 {
  { w3: 0UL, w2: 0UL, w1: 0UL, w0: 0UL, }
}

///|
pub fn I256::one() -> I256 {
  { w3: 0UL, w2: 0UL, w1: 0UL, w0: 1UL, }
}

///|
pub fn I256::of_int(x : Int32) -> I256 {
  U256::of_int(x).as_i256()
}

///|
pub fn I256::of_bigint_out(x : @bigint.BigInt) -> @flag.Out[I256] {
  let half = 1N << 255
  let m = 1N << 256
  let u = (x % m + m) % m
  let signed = if u >= half { u - m } else { u }
  let res = U256::of_bigint(u).as_i256()
  @flag.Out::with_flags(
    res,
    if x != signed {
      @flag.overflow
    } else {
      @flag.none
    },
  )
}

///|
pub fn I256::of_bigint(x : @bigint.BigInt) -> I256 {
  I256::of_bigint_out(x).val
}

///|
pub fn I256::to_bigint(self : I256) -> @bigint.BigInt {
  let u = self.as_u256().to_bigint()
  if self.is_neg() {
    u - (1N << 256)
  } else {
    u
  }
}

///|
pub fn I256::parse(s : StringView) -> I256 raise @moonnum.Refused {
  let out = I256::of_bigint_out(@moonnum.parse_int(s, base=0))
  if out.flags.has(@flag.overflow) {
    raise @moonnum.Refused::Overflow(reason="I256 out of range")
  }
  out.val
}

///|
pub fn I256::to_string(self : I256) -> String {
  self.to_bigint().to_string()
}

///|
pub fn I256::add_out(self : I256, other : I256) -> @flag.Out[I256] {
  let res = self.as_u256().wrapping_add(other.as_u256()).as_i256()
  let ov = self.is_neg() == other.is_neg() && res.is_neg() != self.is_neg()
  @flag.Out::with_flags(res, if ov { @flag.overflow } else { @flag.none })
}

///|
pub fn I256::sub_out(self : I256, other : I256) -> @flag.Out[I256] {
  let res = self.as_u256().wrapping_sub(other.as_u256()).as_i256()
  let ov = self.is_neg() != other.is_neg() && res.is_neg() != self.is_neg()
  @flag.Out::with_flags(res, if ov { @flag.overflow } else { @flag.none })
}

///|
pub fn I256::mul_out(self : I256, other : I256) -> @flag.Out[I256] {
  let neg = self.is_neg() != other.is_neg()
  let prod = self.abs_u256().mul_out(other.abs_u256())
  let ov = if prod.flags.has(@flag.overflow) {
    true
  } else if neg {
    prod.val.w3 > 0x8000_0000_0000_0000UL ||
    (
      prod.val.w3 == 0x8000_0000_0000_0000UL &&
      (prod.val.w2 != 0UL || prod.val.w1 != 0UL || prod.val.w0 != 0UL)
    )
  } else {
    prod.val.w3 >= 0x8000_0000_0000_0000UL
  }
  let res = (if neg { U256::zero().wrapping_sub(prod.val) } else { prod.val }).as_i256()
  @flag.Out::with_flags(res, if ov { @flag.overflow } else { @flag.none })
}

///|
pub fn I256::wrapping_add(self : I256, other : I256) -> I256 {
  self.add_out(other).val
}

///|
pub fn I256::wrapping_sub(self : I256, other : I256) -> I256 {
  self.sub_out(other).val
}

///|
pub fn I256::wrapping_mul(self : I256, other : I256) -> I256 {
  self.mul_out(other).val
}

///|
pub fn I256::wrapping_neg(self : I256) -> I256 {
  U256::zero().wrapping_sub(self.as_u256()).as_i256()
}

///|
pub fn I256::checked_add(self : I256, other : I256) -> I256? {
  let o = self.add_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn I256::checked_sub(self : I256, other : I256) -> I256? {
  let o = self.sub_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn I256::checked_mul(self : I256, other : I256) -> I256? {
  let o = self.mul_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn I256::checked_div(self : I256, other : I256) -> I256? {
  Some((self.div_rem(other) catch { _ => return None }).0)
}

///|
pub fn I256::checked_neg(self : I256) -> I256? {
  if self == i256_min {
    None
  } else {
    Some(self.wrapping_neg())
  }
}

///|
pub fn I256::saturating_add(self : I256, other : I256) -> I256 {
  let o = self.add_out(other)
  if o.flags.has(@flag.overflow) {
    if self.is_neg() {
      i256_min
    } else {
      i256_max
    }
  } else {
    o.val
  }
}

///|
pub fn I256::saturating_sub(self : I256, other : I256) -> I256 {
  let o = self.sub_out(other)
  if o.flags.has(@flag.overflow) {
    if self.is_neg() {
      i256_min
    } else {
      i256_max
    }
  } else {
    o.val
  }
}

///|
pub fn I256::saturating_mul(self : I256, other : I256) -> I256 {
  let o = self.mul_out(other)
  if o.flags.has(@flag.overflow) {
    if self.is_neg() != other.is_neg() {
      i256_min
    } else {
      i256_max
    }
  } else {
    o.val
  }
}

///|
pub fn I256::saturating_neg(self : I256) -> I256 {
  if self == i256_min {
    i256_max
  } else {
    self.wrapping_neg()
  }
}

///|
pub fn I256::div_rem(
  self : I256,
  other : I256,
) -> (I256, I256) raise @moonnum.Refused {
  if other.w0 == 0UL && other.w1 == 0UL && other.w2 == 0UL && other.w3 == 0UL {
    raise @moonnum.Refused::ZeroDivision
  }
  if self == i256_min && other == I256::of_int(-1) {
    raise @moonnum.Refused::Overflow(reason="I256 division overflow")
  }
  let (uq, ur) = self.abs_u256().div_rem(other.abs_u256())
  let q = (if self.is_neg() != other.is_neg() {
    U256::zero().wrapping_sub(uq)
  } else {
    uq
  }).as_i256()
  let r = (if self.is_neg() { U256::zero().wrapping_sub(ur) } else { ur }).as_i256()
  (q, r)
}

///|
pub fn I256::bit_and(self : I256, other : I256) -> I256 {
  self.as_u256().bit_and(other.as_u256()).as_i256()
}

///|
pub fn I256::bit_or(self : I256, other : I256) -> I256 {
  self.as_u256().bit_or(other.as_u256()).as_i256()
}

///|
pub fn I256::bit_xor(self : I256, other : I256) -> I256 {
  self.as_u256().bit_xor(other.as_u256()).as_i256()
}

///|
pub fn I256::bit_not(self : I256) -> I256 {
  self.as_u256().bit_not().as_i256()
}

///|
pub fn I256::shl(self : I256, n : Int32) -> I256 {
  self.as_u256().shl(n).as_i256()
}

///|
/// Arithmetic right shift preserving the sign bit.
pub fn I256::shr(self : I256, n : Int32) -> I256 {
  if n <= 0 {
    return self
  }
  let fill = if self.is_neg() { 0xFFFF_FFFF_FFFF_FFFFUL } else { 0UL }
  if n >= 256 {
    return { w3: fill, w2: fill, w1: fill, w0: fill, }
  }
  let logical = self.as_u256().shr(n)
  if !self.is_neg() {
    return logical.as_i256()
  }
  let mask = u256_max.shl(256 - n)
  logical.bit_or(mask).as_i256()
}

///|
pub fn I256::clz(self : I256) -> Int32 {
  self.as_u256().clz()
}

///|
pub fn I256::ctz(self : I256) -> Int32 {
  self.as_u256().ctz()
}

///|
pub fn I256::popcnt(self : I256) -> Int32 {
  self.as_u256().popcnt()
}

///|
pub fn I256::to_le_bytes(self : I256) -> Bytes {
  self.as_u256().to_le_bytes()
}

///|
pub fn I256::from_le_bytes(bytes : BytesView) -> I256 raise @moonnum.Refused {
  U256::from_le_bytes(bytes).as_i256()
}

///|
pub fn I256::to_be_bytes(self : I256) -> Bytes {
  self.as_u256().to_be_bytes()
}

///|
pub fn I256::from_be_bytes(bytes : BytesView) -> I256 raise @moonnum.Refused {
  U256::from_be_bytes(bytes).as_i256()
}
