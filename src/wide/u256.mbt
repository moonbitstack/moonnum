// Zero-heap fixed-width 256-bit unsigned integer (`U256`).

///|
/// 256-bit unsigned integer.
#derive(Eq, Hash)
pub struct U256 {
  w3 : UInt64
  w2 : UInt64
  w1 : UInt64
  w0 : UInt64
}

///|
pub let u256_max : U256 = {
  w3: 0xFFFF_FFFF_FFFF_FFFFUL,
  w2: 0xFFFF_FFFF_FFFF_FFFFUL,
  w1: 0xFFFF_FFFF_FFFF_FFFFUL,
  w0: 0xFFFF_FFFF_FFFF_FFFFUL,
}

///|
pub fn U256::zero() -> U256 {
  { w3: 0UL, w2: 0UL, w1: 0UL, w0: 0UL, }
}

///|
pub fn U256::one() -> U256 {
  { w3: 0UL, w2: 0UL, w1: 0UL, w0: 1UL, }
}

///|
pub fn U256::from_parts(
  w3 : UInt64,
  w2 : UInt64,
  w1 : UInt64,
  w0 : UInt64,
) -> U256 {
  { w3, w2, w1, w0, }
}

///|
pub fn U256::of_int(x : Int32) -> U256 {
  let fill = if x < 0 { 0xFFFF_FFFF_FFFF_FFFFUL } else { 0UL }
  { w3: fill, w2: fill, w1: fill, w0: x.to_int64().reinterpret_as_uint64(), }
}

///|
pub fn U256::of_bigint_out(x : @bigint.BigInt) -> @flag.Out[U256] {
  let m = 1N << 256
  let v = (x % m + m) % m
  let res : U256 = {
    w3: u64_of_bigint_low(v >> 192),
    w2: u64_of_bigint_low(v >> 128),
    w1: u64_of_bigint_low(v >> 64),
    w0: u64_of_bigint_low(v),
  }
  @flag.Out::with_flags(res, if x != v { @flag.overflow } else { @flag.none })
}

///|
pub fn U256::of_bigint(x : @bigint.BigInt) -> U256 {
  U256::of_bigint_out(x).val
}

///|
pub fn U256::to_bigint(self : U256) -> @bigint.BigInt {
  (@bigint.BigInt::from_uint64(self.w3) << 192) |
  (@bigint.BigInt::from_uint64(self.w2) << 128) |
  (@bigint.BigInt::from_uint64(self.w1) << 64) |
  @bigint.BigInt::from_uint64(self.w0)
}

///|
pub fn U256::parse(s : StringView) -> U256 raise @moonnum.Refused {
  let out = U256::of_bigint_out(@moonnum.parse_int(s, base=0))
  if out.flags.has(@flag.overflow) {
    raise @moonnum.Refused::Overflow(reason="U256 out of range")
  }
  out.val
}

///|
pub fn U256::to_string(self : U256) -> String {
  self.to_bigint().to_string()
}

///|
pub fn U256::add_out(self : U256, other : U256) -> @flag.Out[U256] {
  let (w0, c0) = add_u64_c(self.w0, other.w0, 0UL)
  let (w1, c1) = add_u64_c(self.w1, other.w1, c0)
  let (w2, c2) = add_u64_c(self.w2, other.w2, c1)
  let (w3, c3) = add_u64_c(self.w3, other.w3, c2)
  @flag.Out::with_flags(
    { w3, w2, w1, w0, },
    if c3 != 0UL {
      @flag.overflow
    } else {
      @flag.none
    },
  )
}

///|
pub fn U256::sub_out(self : U256, other : U256) -> @flag.Out[U256] {
  let (w0, b0) = sub_u64_b(self.w0, other.w0, 0UL)
  let (w1, b1) = sub_u64_b(self.w1, other.w1, b0)
  let (w2, b2) = sub_u64_b(self.w2, other.w2, b1)
  let (w3, b3) = sub_u64_b(self.w3, other.w3, b2)
  @flag.Out::with_flags(
    { w3, w2, w1, w0, },
    if b3 != 0UL {
      @flag.overflow
    } else {
      @flag.none
    },
  )
}

///|
pub fn U256::mul_out(self : U256, other : U256) -> @flag.Out[U256] {
  let a = [self.w0, self.w1, self.w2, self.w3]
  let b = [other.w0, other.w1, other.w2, other.w3]
  let acc = Array::make(8, 0UL)
  for i in 0..<4 {
    let mut carry = 0UL
    for j in 0..<4 {
      let (ph, pl) = mul_u64_wide(a[i], b[j])
      let (s1, c1) = add_u64_c(acc[i + j], pl, carry)
      acc[i + j] = s1
      carry = ph + c1
    }
    acc[i + 4] = acc[i + 4] + carry
  }
  let ov = acc[4] != 0UL || acc[5] != 0UL || acc[6] != 0UL || acc[7] != 0UL
  @flag.Out::with_flags(
    { w3: acc[3], w2: acc[2], w1: acc[1], w0: acc[0], },
    if ov {
      @flag.overflow
    } else {
      @flag.none
    },
  )
}

///|
pub fn U256::wrapping_add(self : U256, other : U256) -> U256 {
  self.add_out(other).val
}

///|
pub fn U256::wrapping_sub(self : U256, other : U256) -> U256 {
  self.sub_out(other).val
}

///|
pub fn U256::wrapping_mul(self : U256, other : U256) -> U256 {
  self.mul_out(other).val
}

///|
pub fn U256::checked_add(self : U256, other : U256) -> U256? {
  let o = self.add_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn U256::checked_sub(self : U256, other : U256) -> U256? {
  let o = self.sub_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn U256::checked_mul(self : U256, other : U256) -> U256? {
  let o = self.mul_out(other)
  if o.flags.is_exact() {
    Some(o.val)
  } else {
    None
  }
}

///|
pub fn U256::checked_div(self : U256, other : U256) -> U256? {
  Some((self.div_rem(other) catch { _ => return None }).0)
}

///|
pub fn U256::saturating_add(self : U256, other : U256) -> U256 {
  let o = self.add_out(other)
  if o.flags.has(@flag.overflow) {
    u256_max
  } else {
    o.val
  }
}

///|
pub fn U256::saturating_sub(self : U256, other : U256) -> U256 {
  let o = self.sub_out(other)
  if o.flags.has(@flag.overflow) {
    U256::zero()
  } else {
    o.val
  }
}

///|
pub fn U256::saturating_mul(self : U256, other : U256) -> U256 {
  let o = self.mul_out(other)
  if o.flags.has(@flag.overflow) {
    u256_max
  } else {
    o.val
  }
}

///|
fn U256::bit_at(self : U256, idx : Int32) -> UInt64 {
  if idx < 64 {
    (self.w0 >> idx) & 1UL
  } else if idx < 128 {
    (self.w1 >> (idx - 64)) & 1UL
  } else if idx < 192 {
    (self.w2 >> (idx - 128)) & 1UL
  } else {
    (self.w3 >> (idx - 192)) & 1UL
  }
}

///|
fn U256::with_bit(self : U256, idx : Int32) -> U256 {
  if idx < 64 {
    { ..self, w0: self.w0 | (1UL << idx), }
  } else if idx < 128 {
    { ..self, w1: self.w1 | (1UL << (idx - 64)), }
  } else if idx < 192 {
    { ..self, w2: self.w2 | (1UL << (idx - 128)), }
  } else {
    { ..self, w3: self.w3 | (1UL << (idx - 192)), }
  }
}

///|
pub fn U256::div_rem(
  self : U256,
  other : U256,
) -> (U256, U256) raise @moonnum.Refused {
  if other.w0 == 0UL && other.w1 == 0UL && other.w2 == 0UL && other.w3 == 0UL {
    raise @moonnum.Refused::ZeroDivision
  }
  if self < other {
    return (U256::zero(), self)
  }
  let mut q = U256::zero()
  let mut r = U256::zero()
  let mut bit = 255 - self.clz()
  while bit >= 0 {
    r = r.shl(1)
    r = { ..r, w0: r.w0 | self.bit_at(bit), }
    if r >= other {
      r = r.wrapping_sub(other)
      q = q.with_bit(bit)
    }
    bit -= 1
  }
  (q, r)
}

///|
pub fn U256::bit_and(self : U256, other : U256) -> U256 {
  {
    w3: self.w3 & other.w3,
    w2: self.w2 & other.w2,
    w1: self.w1 & other.w1,
    w0: self.w0 & other.w0,
  }
}

///|
pub fn U256::bit_or(self : U256, other : U256) -> U256 {
  {
    w3: self.w3 | other.w3,
    w2: self.w2 | other.w2,
    w1: self.w1 | other.w1,
    w0: self.w0 | other.w0,
  }
}

///|
pub fn U256::bit_xor(self : U256, other : U256) -> U256 {
  {
    w3: self.w3 ^ other.w3,
    w2: self.w2 ^ other.w2,
    w1: self.w1 ^ other.w1,
    w0: self.w0 ^ other.w0,
  }
}

///|
pub fn U256::bit_not(self : U256) -> U256 {
  let m = 0xFFFF_FFFF_FFFF_FFFFUL
  { w3: self.w3 ^ m, w2: self.w2 ^ m, w1: self.w1 ^ m, w0: self.w0 ^ m, }
}

///|
pub fn U256::shl(self : U256, n : Int32) -> U256 {
  if n <= 0 {
    return self
  }
  if n >= 256 {
    return U256::zero()
  }
  let ws = [self.w0, self.w1, self.w2, self.w3]
  let out = Array::make(4, 0UL)
  let word_s = n / 64
  let bit_s = n % 64
  for i in 0..<4 {
    if i >= word_s {
      let mut v = ws[i - word_s] << bit_s
      if bit_s != 0 && i - word_s > 0 {
        v = v | (ws[i - word_s - 1] >> (64 - bit_s))
      }
      out[i] = v
    }
  }
  { w3: out[3], w2: out[2], w1: out[1], w0: out[0], }
}

///|
pub fn U256::shr(self : U256, n : Int32) -> U256 {
  if n <= 0 {
    return self
  }
  if n >= 256 {
    return U256::zero()
  }
  let ws = [self.w0, self.w1, self.w2, self.w3]
  let out = Array::make(4, 0UL)
  let word_s = n / 64
  let bit_s = n % 64
  for i in 0..<4 {
    if i + word_s < 4 {
      let mut v = ws[i + word_s] >> bit_s
      if bit_s != 0 && i + word_s + 1 < 4 {
        v = v | (ws[i + word_s + 1] << (64 - bit_s))
      }
      out[i] = v
    }
  }
  { w3: out[3], w2: out[2], w1: out[1], w0: out[0], }
}

///|
pub fn U256::clz(self : U256) -> Int32 {
  if self.w3 != 0UL {
    self.w3.clz()
  } else if self.w2 != 0UL {
    64 + self.w2.clz()
  } else if self.w1 != 0UL {
    128 + self.w1.clz()
  } else {
    192 + self.w0.clz()
  }
}

///|
pub fn U256::ctz(self : U256) -> Int32 {
  if self.w0 != 0UL {
    self.w0.ctz()
  } else if self.w1 != 0UL {
    64 + self.w1.ctz()
  } else if self.w2 != 0UL {
    128 + self.w2.ctz()
  } else {
    192 + self.w3.ctz()
  }
}

///|
pub fn U256::popcnt(self : U256) -> Int32 {
  self.w3.popcnt() + self.w2.popcnt() + self.w1.popcnt() + self.w0.popcnt()
}
