// Zero-heap fixed-width 128-bit signed two's-complement integer (`I128`).

///|
/// 128-bit signed two's-complement integer.
#derive(Eq, Hash)
pub struct I128 {
  hi : UInt64
  lo : UInt64
}

///|
pub let i128_min : I128 = { hi: 0x8000_0000_0000_0000UL, lo: 0UL, }

///|
pub let i128_max : I128 = {
  hi: 0x7FFF_FFFF_FFFF_FFFFUL,
  lo: 0xFFFF_FFFF_FFFF_FFFFUL,
}

///|
fn I128::as_u128(self : I128) -> U128 {
  { hi: self.hi, lo: self.lo, }
}

///|
fn U128::as_i128(self : U128) -> I128 {
  { hi: self.hi, lo: self.lo, }
}

///|
fn I128::is_neg(self : I128) -> Bool {
  self.hi >> 63 == 1UL
}

///|
fn I128::abs_u128(self : I128) -> U128 {
  if self.is_neg() {
    U128::zero().wrapping_sub(self.as_u128())
  } else {
    self.as_u128()
  }
}

///|
pub fn I128::zero() -> I128 {
  { hi: 0UL, lo: 0UL, }
}

///|
pub fn I128::one() -> I128 {
  { hi: 0UL, lo: 1UL, }
}

///|
pub fn I128::of_int(x : Int32) -> I128 {
  U128::of_int(x).as_i128()
}

///|
pub fn I128::of_bigint_out(x : @bigint.BigInt) -> @flag.Out[I128] {
  let half = 1N << 127
  let m = 1N << 128
  let u = (x % m + m) % m
  let signed = if u >= half { u - m } else { u }
  let res : I128 = { hi: u64_of_bigint_low(u >> 64), lo: u64_of_bigint_low(u), }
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
pub fn I128::of_bigint(x : @bigint.BigInt) -> I128 {
  I128::of_bigint_out(x).val
}

///|
pub fn I128::to_bigint(self : I128) -> @bigint.BigInt {
  let u = self.as_u128().to_bigint()
  if self.is_neg() {
    u - (1N << 128)
  } else {
    u
  }
}

///|
pub fn I128::parse(s : StringView) -> I128 raise @moonnum.Refused {
  let out = I128::of_bigint_out(@moonnum.parse_int(s, base=0))
  if out.flags.has(@flag.overflow) {
    raise @moonnum.Refused::Overflow(reason="I128 out of range")
  }
  out.val
}

///|
pub fn I128::to_string(self : I128) -> String {
  self.to_bigint().to_string()
}

///|
pub fn I128::add_out(self : I128, other : I128) -> @flag.Out[I128] {
  let res = self.as_u128().wrapping_add(other.as_u128()).as_i128()
  let ov = self.is_neg() == other.is_neg() && res.is_neg() != self.is_neg()
  @flag.Out::with_flags(res, if ov { @flag.overflow } else { @flag.none })
}

///|
pub fn I128::sub_out(self : I128, other : I128) -> @flag.Out[I128] {
  let res = self.as_u128().wrapping_sub(other.as_u128()).as_i128()
  let ov = self.is_neg() != other.is_neg() && res.is_neg() != self.is_neg()
  @flag.Out::with_flags(res, if ov { @flag.overflow } else { @flag.none })
}

///|
pub fn I128::mul_out(self : I128, other : I128) -> @flag.Out[I128] {
  let neg = self.is_neg() != other.is_neg()
  let prod = self.abs_u128().mul_out(other.abs_u128())
  let ov = if prod.flags.has(@flag.overflow) {
    true
  } else if neg {
    prod.val.hi > 0x8000_0000_0000_0000UL ||
    (prod.val.hi == 0x8000_0000_0000_0000UL && prod.val.lo != 0UL)
  } else {
    prod.val.hi >= 0x8000_0000_0000_0000UL
  }
  let res = (if neg { U128::zero().wrapping_sub(prod.val) } else { prod.val }).as_i128()
  @flag.Out::with_flags(res, if ov { @flag.overflow } else { @flag.none })
}

///|
pub fn I128::wrapping_add(self : I128, other : I128) -> I128 {
  self.add_out(other).val
}

///|
pub fn I128::wrapping_sub(self : I128, other : I128) -> I128 {
  self.sub_out(other).val
}

///|
pub fn I128::wrapping_mul(self : I128, other : I128) -> I128 {
  self.mul_out(other).val
}

///|
pub fn I128::wrapping_neg(self : I128) -> I128 {
  U128::zero().wrapping_sub(self.as_u128()).as_i128()
}

///|
pub fn I128::checked_add(self : I128, other : I128) -> I128? {
  let o = self.add_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn I128::checked_sub(self : I128, other : I128) -> I128? {
  let o = self.sub_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn I128::checked_mul(self : I128, other : I128) -> I128? {
  let o = self.mul_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn I128::checked_div(self : I128, other : I128) -> I128? {
  Some((self.div_rem(other) catch { _ => return None }).0)
}

///|
pub fn I128::checked_neg(self : I128) -> I128? {
  if self == i128_min {
    None
  } else {
    Some(self.wrapping_neg())
  }
}

///|
pub fn I128::saturating_add(self : I128, other : I128) -> I128 {
  let o = self.add_out(other)
  if o.flags.has(@flag.overflow) {
    if self.is_neg() {
      i128_min
    } else {
      i128_max
    }
  } else {
    o.val
  }
}

///|
pub fn I128::saturating_sub(self : I128, other : I128) -> I128 {
  let o = self.sub_out(other)
  if o.flags.has(@flag.overflow) {
    if self.is_neg() {
      i128_min
    } else {
      i128_max
    }
  } else {
    o.val
  }
}

///|
pub fn I128::saturating_mul(self : I128, other : I128) -> I128 {
  let o = self.mul_out(other)
  if o.flags.has(@flag.overflow) {
    if self.is_neg() != other.is_neg() {
      i128_min
    } else {
      i128_max
    }
  } else {
    o.val
  }
}

///|
pub fn I128::saturating_neg(self : I128) -> I128 {
  if self == i128_min {
    i128_max
  } else {
    self.wrapping_neg()
  }
}

///|
pub fn I128::div_rem(
  self : I128,
  other : I128,
) -> (I128, I128) raise @moonnum.Refused {
  if other.hi == 0UL && other.lo == 0UL {
    raise @moonnum.Refused::ZeroDivision
  }
  if self == i128_min && other == I128::of_int(-1) {
    raise @moonnum.Refused::Overflow(reason="I128 division overflow")
  }
  let (uq, ur) = self.abs_u128().div_rem(other.abs_u128())
  let q = (if self.is_neg() != other.is_neg() {
    U128::zero().wrapping_sub(uq)
  } else {
    uq
  }).as_i128()
  let r = (if self.is_neg() { U128::zero().wrapping_sub(ur) } else { ur }).as_i128()
  (q, r)
}

///|
pub fn I128::bit_and(self : I128, other : I128) -> I128 {
  self.as_u128().bit_and(other.as_u128()).as_i128()
}

///|
pub fn I128::bit_or(self : I128, other : I128) -> I128 {
  self.as_u128().bit_or(other.as_u128()).as_i128()
}

///|
pub fn I128::bit_xor(self : I128, other : I128) -> I128 {
  self.as_u128().bit_xor(other.as_u128()).as_i128()
}

///|
pub fn I128::bit_not(self : I128) -> I128 {
  self.as_u128().bit_not().as_i128()
}

///|
pub fn I128::shl(self : I128, n : Int32) -> I128 {
  self.as_u128().shl(n).as_i128()
}

///|
/// Arithmetic right shift preserving the sign bit.
pub fn I128::shr(self : I128, n : Int32) -> I128 {
  if n <= 0 {
    return self
  }
  let fill = if self.is_neg() { 0xFFFF_FFFF_FFFF_FFFFUL } else { 0UL }
  if n >= 128 {
    return { hi: fill, lo: fill, }
  }
  if n == 64 {
    return { hi: fill, lo: self.hi, }
  }
  if n > 64 {
    let s = n - 64
    return { hi: fill, lo: (self.hi >> s) | (fill << (64 - s)), }
  }
  {
    hi: (self.hi >> n) | (fill << (64 - n)),
    lo: (self.lo >> n) | (self.hi << (64 - n)),
  }
}

///|
pub fn I128::clz(self : I128) -> Int32 {
  self.as_u128().clz()
}

///|
pub fn I128::ctz(self : I128) -> Int32 {
  self.as_u128().ctz()
}

///|
pub fn I128::popcnt(self : I128) -> Int32 {
  self.as_u128().popcnt()
}

///|
pub fn I128::to_le_bytes(self : I128) -> Bytes {
  self.as_u128().to_le_bytes()
}

///|
pub fn I128::from_le_bytes(bytes : BytesView) -> I128 raise @moonnum.Refused {
  U128::from_le_bytes(bytes).as_i128()
}

///|
pub fn I128::to_be_bytes(self : I128) -> Bytes {
  self.as_u128().to_be_bytes()
}

///|
pub fn I128::from_be_bytes(bytes : BytesView) -> I128 raise @moonnum.Refused {
  U128::from_be_bytes(bytes).as_i128()
}
