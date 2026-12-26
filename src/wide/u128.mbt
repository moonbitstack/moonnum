// Zero-heap fixed-width 128-bit unsigned integer (`U128`).

///|
/// 128-bit unsigned integer.
#derive(Eq, Hash)
pub struct U128 {
  hi : UInt64
  lo : UInt64
}

///|
pub let u128_max : U128 = {
  hi: 0xFFFF_FFFF_FFFF_FFFFUL,
  lo: 0xFFFF_FFFF_FFFF_FFFFUL,
}

///|
pub fn U128::zero() -> U128 {
  { hi: 0UL, lo: 0UL, }
}

///|
pub fn U128::one() -> U128 {
  { hi: 0UL, lo: 1UL, }
}

///|
pub fn U128::from_parts(hi : UInt64, lo : UInt64) -> U128 {
  { hi, lo, }
}

///|
pub fn U128::of_int(x : Int32) -> U128 {
  let v = x.to_int64().reinterpret_as_uint64()
  { hi: if x < 0 { 0xFFFF_FFFF_FFFF_FFFFUL } else { 0UL }, lo: v, }
}

///|
pub fn U128::of_bigint_out(x : @bigint.BigInt) -> @flag.Out[U128] {
  let m = 1N << 128
  let v = (x % m + m) % m
  let res : U128 = { hi: u64_of_bigint_low(v >> 64), lo: u64_of_bigint_low(v), }
  @flag.Out::with_flags(res, if x != v { @flag.overflow } else { @flag.none })
}

///|
pub fn U128::of_bigint(x : @bigint.BigInt) -> U128 {
  U128::of_bigint_out(x).val
}

///|
pub fn U128::to_bigint(self : U128) -> @bigint.BigInt {
  (@bigint.BigInt::from_uint64(self.hi) << 64) |
  @bigint.BigInt::from_uint64(self.lo)
}

///|
pub fn U128::parse(s : StringView) -> U128 raise @moonnum.Refused {
  let out = U128::of_bigint_out(@moonnum.parse_int(s, base=0))
  if out.flags.has(@flag.overflow) {
    raise @moonnum.Refused::Overflow(reason="U128 out of range")
  }
  out.val
}

///|
pub fn U128::to_string(self : U128) -> String {
  self.to_bigint().to_string()
}

///|
pub fn U128::add_out(self : U128, other : U128) -> @flag.Out[U128] {
  let (lo, c1) = add_u64_c(self.lo, other.lo, 0UL)
  let (hi, c2) = add_u64_c(self.hi, other.hi, c1)
  @flag.Out::with_flags(
    { hi, lo, },
    if c2 != 0UL {
      @flag.overflow
    } else {
      @flag.none
    },
  )
}

///|
pub fn U128::sub_out(self : U128, other : U128) -> @flag.Out[U128] {
  let (lo, b1) = sub_u64_b(self.lo, other.lo, 0UL)
  let (hi, b2) = sub_u64_b(self.hi, other.hi, b1)
  @flag.Out::with_flags(
    { hi, lo, },
    if b2 != 0UL {
      @flag.overflow
    } else {
      @flag.none
    },
  )
}

///|
pub fn U128::mul_out(self : U128, other : U128) -> @flag.Out[U128] {
  let (p0h, p0l) = mul_u64_wide(self.lo, other.lo)
  let (p1h, p1l) = mul_u64_wide(self.lo, other.hi)
  let (p2h, p2l) = mul_u64_wide(self.hi, other.lo)
  let (hi1, c1) = add_u64_c(p0h, p1l, 0UL)
  let (hi2, c2) = add_u64_c(hi1, p2l, 0UL)
  let ov = p1h != 0UL ||
    p2h != 0UL ||
    c1 != 0UL ||
    c2 != 0UL ||
    (self.hi != 0UL && other.hi != 0UL)
  @flag.Out::with_flags(
    { hi: hi2, lo: p0l, },
    if ov {
      @flag.overflow
    } else {
      @flag.none
    },
  )
}

///|
pub fn U128::wrapping_add(self : U128, other : U128) -> U128 {
  self.add_out(other).val
}

///|
pub fn U128::wrapping_sub(self : U128, other : U128) -> U128 {
  self.sub_out(other).val
}

///|
pub fn U128::wrapping_mul(self : U128, other : U128) -> U128 {
  self.mul_out(other).val
}

///|
pub fn U128::checked_add(self : U128, other : U128) -> U128? {
  let o = self.add_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn U128::checked_sub(self : U128, other : U128) -> U128? {
  let o = self.sub_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn U128::checked_mul(self : U128, other : U128) -> U128? {
  let o = self.mul_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn U128::checked_div(self : U128, other : U128) -> U128? {
  Some((self.div_rem(other) catch { _ => return None }).0)
}

///|
pub fn U128::saturating_add(self : U128, other : U128) -> U128 {
  let o = self.add_out(other)
  if o.flags.has(@flag.overflow) {
    u128_max
  } else {
    o.val
  }
}

///|
pub fn U128::saturating_sub(self : U128, other : U128) -> U128 {
  let o = self.sub_out(other)
  if o.flags.has(@flag.overflow) {
    U128::zero()
  } else {
    o.val
  }
}

///|
pub fn U128::saturating_mul(self : U128, other : U128) -> U128 {
  let o = self.mul_out(other)
  if o.flags.has(@flag.overflow) {
    u128_max
  } else {
    o.val
  }
}

///|
pub fn U128::div_rem(
  self : U128,
  other : U128,
) -> (U128, U128) raise @moonnum.Refused {
  if other.hi == 0UL && other.lo == 0UL {
    raise @moonnum.Refused::ZeroDivision
  }
  if self < other {
    return (U128::zero(), self)
  }
  if self.hi == 0UL && other.hi == 0UL {
    return (
      { hi: 0UL, lo: self.lo / other.lo, },
      { hi: 0UL, lo: self.lo % other.lo, },
    )
  }
  let mut q = U128::zero()
  let mut r = U128::zero()
  let mut bit = 127 - self.clz()
  while bit >= 0 {
    r = r.shl(1)
    let b = if bit >= 64 {
      (self.hi >> (bit - 64)) & 1UL
    } else {
      (self.lo >> bit) & 1UL
    }
    r = { hi: r.hi, lo: r.lo | b, }
    if r >= other {
      r = r.wrapping_sub(other)
      if bit >= 64 {
        q = { hi: q.hi | (1UL << (bit - 64)), lo: q.lo, }
      } else {
        q = { hi: q.hi, lo: q.lo | (1UL << bit), }
      }
    }
    bit -= 1
  }
  (q, r)
}

///|
pub fn U128::bit_and(self : U128, other : U128) -> U128 {
  { hi: self.hi & other.hi, lo: self.lo & other.lo, }
}

///|
pub fn U128::bit_or(self : U128, other : U128) -> U128 {
  { hi: self.hi | other.hi, lo: self.lo | other.lo, }
}

///|
pub fn U128::bit_xor(self : U128, other : U128) -> U128 {
  { hi: self.hi ^ other.hi, lo: self.lo ^ other.lo, }
}

///|
pub fn U128::bit_not(self : U128) -> U128 {
  {
    hi: self.hi ^ 0xFFFF_FFFF_FFFF_FFFFUL,
    lo: self.lo ^ 0xFFFF_FFFF_FFFF_FFFFUL,
  }
}

///|
pub fn U128::shl(self : U128, n : Int32) -> U128 {
  if n <= 0 {
    return self
  }
  if n >= 128 {
    return U128::zero()
  }
  if n >= 64 {
    return { hi: self.lo << (n - 64), lo: 0UL, }
  }
  { hi: (self.hi << n) | (self.lo >> (64 - n)), lo: self.lo << n, }
}

///|
pub fn U128::shr(self : U128, n : Int32) -> U128 {
  if n <= 0 {
    return self
  }
  if n >= 128 {
    return U128::zero()
  }
  if n >= 64 {
    return { hi: 0UL, lo: self.hi >> (n - 64), }
  }
  { hi: self.hi >> n, lo: (self.lo >> n) | (self.hi << (64 - n)), }
}

///|
pub fn U128::clz(self : U128) -> Int32 {
  if self.hi != 0UL {
    self.hi.clz()
  } else {
    64 + self.lo.clz()
  }
}

///|
pub fn U128::ctz(self : U128) -> Int32 {
  if self.lo != 0UL {
    self.lo.ctz()
  } else {
    64 + self.hi.ctz()
  }
}

///|
pub fn U128::popcnt(self : U128) -> Int32 {
  self.hi.popcnt() + self.lo.popcnt()
}

///|
pub fn U128::to_le_bytes(self : U128) -> Bytes {
  let out = Array::make(16, b'\x00')
  write_u64_le(out, 0, self.lo)
  write_u64_le(out, 8, self.hi)
  Bytes::from_array(out)
}

///|
pub fn U128::from_le_bytes(bytes : BytesView) -> U128 raise @moonnum.Refused {
  if bytes.length() != 16 {
    raise @moonnum.Refused::Domain(reason="U128 requires 16 bytes")
  }
  { hi: read_u64_le(bytes, 8), lo: read_u64_le(bytes, 0), }
}

///|
pub fn U128::to_be_bytes(self : U128) -> Bytes {
  let out = Array::make(16, b'\x00')
  write_u64_be(out, 0, self.hi)
  write_u64_be(out, 8, self.lo)
  Bytes::from_array(out)
}

///|
pub fn U128::from_be_bytes(bytes : BytesView) -> U128 raise @moonnum.Refused {
  if bytes.length() != 16 {
    raise @moonnum.Refused::Domain(reason="U128 requires 16 bytes")
  }
  { hi: read_u64_be(bytes, 0), lo: read_u64_be(bytes, 8), }
}
