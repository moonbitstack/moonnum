// Fixed-width 128-bit and 256-bit integers with checked, wrapping, and
// saturating arithmetic.

///|
fn mask_bits(bits : Int32) -> @bigint.BigInt {
  (@bigint.BigInt::from_int(1) << bits) - @bigint.BigInt::from_int(1)
}

///|
fn wrap_u(x : @bigint.BigInt, bits : Int32) -> (@bigint.BigInt, Bool) {
  let m = @bigint.BigInt::from_int(1) << bits
  let v = (x % m + m) % m
  (v, x != v)
}

///|
fn wrap_i(x : @bigint.BigInt, bits : Int32) -> (@bigint.BigInt, Bool) {
  let half = @bigint.BigInt::from_int(1) << (bits - 1)
  let m = half << 1
  let u = (x % m + m) % m
  let v = if u >= half { u - m } else { u }
  (v, x != v)
}

///|
/// 128-bit unsigned integer.
#derive(Eq, Compare)
pub struct U128 {
  inner : @bigint.BigInt
}

///|
pub let u128_max : U128 = { inner: mask_bits(128), }

///|
pub fn U128::of_int(x : Int32) -> U128 {
  let (v, _) = wrap_u(@bigint.BigInt::from_int(x), 128)
  { inner: v, }
}

///|
pub fn U128::of_bigint_out(x : @bigint.BigInt) -> @flag.Out[U128] {
  let (v, ov) = wrap_u(x, 128)
  @flag.Out::with_flags(
    { inner: v, },
    if ov {
      @flag.overflow
    } else {
      @flag.none
    },
  )
}

///|
pub fn U128::of_bigint(x : @bigint.BigInt) -> U128 {
  U128::of_bigint_out(x).val
}

///|
pub fn U128::to_bigint(self : U128) -> @bigint.BigInt {
  self.inner
}

///|
pub fn U128::parse(s : StringView) -> U128 raise @moonnum.Refused {
  let b = @moonnum.parse_int(s, base=0)
  let (v, ov) = wrap_u(b, 128)
  if ov {
    raise @moonnum.Refused::Overflow(reason="U128 out of range")
  }
  { inner: v, }
}

///|
pub fn U128::to_string(self : U128) -> String {
  self.inner.to_string()
}

///|
pub fn U128::wrapping_add(self : U128, other : U128) -> U128 {
  U128::of_bigint(self.inner + other.inner)
}

///|
pub fn U128::wrapping_sub(self : U128, other : U128) -> U128 {
  U128::of_bigint(self.inner - other.inner)
}

///|
pub fn U128::wrapping_mul(self : U128, other : U128) -> U128 {
  U128::of_bigint(self.inner * other.inner)
}

///|
pub fn U128::add_out(self : U128, other : U128) -> @flag.Out[U128] {
  U128::of_bigint_out(self.inner + other.inner)
}

///|
pub fn U128::sub_out(self : U128, other : U128) -> @flag.Out[U128] {
  U128::of_bigint_out(self.inner - other.inner)
}

///|
pub fn U128::mul_out(self : U128, other : U128) -> @flag.Out[U128] {
  U128::of_bigint_out(self.inner * other.inner)
}

///|
pub fn U128::saturating_add(self : U128, other : U128) -> U128 {
  let s = self.inner + other.inner
  if s > u128_max.inner {
    u128_max
  } else {
    { inner: s, }
  }
}

///|
pub fn U128::saturating_sub(self : U128, other : U128) -> U128 {
  if self.inner < other.inner {
    { inner: @bigint.BigInt::from_int(0), }
  } else {
    { inner: self.inner - other.inner, }
  }
}

///|
pub fn U128::div_rem(
  self : U128,
  other : U128,
) -> (U128, U128) raise @moonnum.Refused {
  if other.inner.is_zero() {
    raise @moonnum.Refused::ZeroDivision
  }
  ({ inner: self.inner / other.inner, }, { inner: self.inner % other.inner, })
}

///|
pub fn U128::bit_and(self : U128, other : U128) -> U128 {
  { inner: self.inner & other.inner, }
}

///|
pub fn U128::bit_or(self : U128, other : U128) -> U128 {
  { inner: self.inner | other.inner, }
}

///|
pub fn U128::bit_xor(self : U128, other : U128) -> U128 {
  { inner: self.inner ^ other.inner, }
}

///|
pub impl Add for U128 with fn add(self, other) {
  self.wrapping_add(other)
}

///|
pub impl Sub for U128 with fn sub(self, other) {
  self.wrapping_sub(other)
}

///|
pub impl Mul for U128 with fn mul(self, other) {
  self.wrapping_mul(other)
}

///|
pub impl Show for U128 with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
/// 128-bit signed two's-complement integer.
#derive(Eq, Compare)
pub struct I128 {
  inner : @bigint.BigInt
}

///|
pub fn I128::of_int(x : Int32) -> I128 {
  { inner: @bigint.BigInt::from_int(x), }
}

///|
pub fn I128::of_bigint_out(x : @bigint.BigInt) -> @flag.Out[I128] {
  let (v, ov) = wrap_i(x, 128)
  @flag.Out::with_flags(
    { inner: v, },
    if ov {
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
  self.inner
}

///|
pub fn I128::parse(s : StringView) -> I128 raise @moonnum.Refused {
  let b = @moonnum.parse_int(s, base=0)
  let (v, ov) = wrap_i(b, 128)
  if ov {
    raise @moonnum.Refused::Overflow(reason="I128 out of range")
  }
  { inner: v, }
}

///|
pub fn I128::to_string(self : I128) -> String {
  self.inner.to_string()
}

///|
pub fn I128::add_out(self : I128, other : I128) -> @flag.Out[I128] {
  I128::of_bigint_out(self.inner + other.inner)
}

///|
pub fn I128::sub_out(self : I128, other : I128) -> @flag.Out[I128] {
  I128::of_bigint_out(self.inner - other.inner)
}

///|
pub fn I128::mul_out(self : I128, other : I128) -> @flag.Out[I128] {
  I128::of_bigint_out(self.inner * other.inner)
}

///|
pub fn I128::div_rem(
  self : I128,
  other : I128,
) -> (I128, I128) raise @moonnum.Refused {
  if other.inner.is_zero() {
    raise @moonnum.Refused::ZeroDivision
  }
  let (q, ov) = wrap_i(self.inner / other.inner, 128)
  if ov {
    raise @moonnum.Refused::Overflow(reason="I128 division overflow")
  }
  ({ inner: q, }, { inner: self.inner % other.inner, })
}

///|
pub impl Add for I128 with fn add(self, other) {
  self.add_out(other).val
}

///|
pub impl Sub for I128 with fn sub(self, other) {
  self.sub_out(other).val
}

///|
pub impl Mul for I128 with fn mul(self, other) {
  self.mul_out(other).val
}

///|
pub impl Neg for I128 with fn neg(self) {
  I128::of_bigint(-self.inner)
}

///|
pub impl Show for I128 with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
/// 256-bit unsigned integer.
#derive(Eq, Compare)
pub struct U256 {
  inner : @bigint.BigInt
}

///|
pub fn U256::of_int(x : Int32) -> U256 {
  let (v, _) = wrap_u(@bigint.BigInt::from_int(x), 256)
  { inner: v, }
}

///|
pub fn U256::of_bigint_out(x : @bigint.BigInt) -> @flag.Out[U256] {
  let (v, ov) = wrap_u(x, 256)
  @flag.Out::with_flags(
    { inner: v, },
    if ov {
      @flag.overflow
    } else {
      @flag.none
    },
  )
}

///|
pub fn U256::of_bigint(x : @bigint.BigInt) -> U256 {
  U256::of_bigint_out(x).val
}

///|
pub fn U256::to_bigint(self : U256) -> @bigint.BigInt {
  self.inner
}

///|
pub fn U256::parse(s : StringView) -> U256 raise @moonnum.Refused {
  let b = @moonnum.parse_int(s, base=0)
  let (v, ov) = wrap_u(b, 256)
  if ov {
    raise @moonnum.Refused::Overflow(reason="U256 out of range")
  }
  { inner: v, }
}

///|
pub fn U256::to_string(self : U256) -> String {
  self.inner.to_string()
}

///|
pub fn U256::add_out(self : U256, other : U256) -> @flag.Out[U256] {
  U256::of_bigint_out(self.inner + other.inner)
}

///|
pub fn U256::sub_out(self : U256, other : U256) -> @flag.Out[U256] {
  U256::of_bigint_out(self.inner - other.inner)
}

///|
pub fn U256::mul_out(self : U256, other : U256) -> @flag.Out[U256] {
  U256::of_bigint_out(self.inner * other.inner)
}

///|
pub fn U256::div_rem(
  self : U256,
  other : U256,
) -> (U256, U256) raise @moonnum.Refused {
  if other.inner.is_zero() {
    raise @moonnum.Refused::ZeroDivision
  }
  ({ inner: self.inner / other.inner, }, { inner: self.inner % other.inner, })
}

///|
pub impl Add for U256 with fn add(self, other) {
  self.add_out(other).val
}

///|
pub impl Sub for U256 with fn sub(self, other) {
  self.sub_out(other).val
}

///|
pub impl Mul for U256 with fn mul(self, other) {
  self.mul_out(other).val
}

///|
pub impl Show for U256 with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
/// 256-bit signed two's-complement integer.
#derive(Eq, Compare)
pub struct I256 {
  inner : @bigint.BigInt
}

///|
pub fn I256::of_int(x : Int32) -> I256 {
  { inner: @bigint.BigInt::from_int(x), }
}

///|
pub fn I256::of_bigint_out(x : @bigint.BigInt) -> @flag.Out[I256] {
  let (v, ov) = wrap_i(x, 256)
  @flag.Out::with_flags(
    { inner: v, },
    if ov {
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
  self.inner
}

///|
pub fn I256::parse(s : StringView) -> I256 raise @moonnum.Refused {
  let b = @moonnum.parse_int(s, base=0)
  let (v, ov) = wrap_i(b, 256)
  if ov {
    raise @moonnum.Refused::Overflow(reason="I256 out of range")
  }
  { inner: v, }
}

///|
pub fn I256::to_string(self : I256) -> String {
  self.inner.to_string()
}

///|
pub fn I256::add_out(self : I256, other : I256) -> @flag.Out[I256] {
  I256::of_bigint_out(self.inner + other.inner)
}

///|
pub fn I256::sub_out(self : I256, other : I256) -> @flag.Out[I256] {
  I256::of_bigint_out(self.inner - other.inner)
}

///|
pub fn I256::mul_out(self : I256, other : I256) -> @flag.Out[I256] {
  I256::of_bigint_out(self.inner * other.inner)
}

///|
pub fn I256::div_rem(
  self : I256,
  other : I256,
) -> (I256, I256) raise @moonnum.Refused {
  if other.inner.is_zero() {
    raise @moonnum.Refused::ZeroDivision
  }
  let (q, ov) = wrap_i(self.inner / other.inner, 256)
  if ov {
    raise @moonnum.Refused::Overflow(reason="I256 division overflow")
  }
  ({ inner: q, }, { inner: self.inner % other.inner, })
}

///|
pub impl Add for I256 with fn add(self, other) {
  self.add_out(other).val
}

///|
pub impl Sub for I256 with fn sub(self, other) {
  self.sub_out(other).val
}

///|
pub impl Mul for I256 with fn mul(self, other) {
  self.mul_out(other).val
}

///|
pub impl Neg for I256 with fn neg(self) {
  I256::of_bigint(-self.inner)
}

///|
pub impl Show for I256 with fn output(self, logger) {
  logger.write_string(self.to_string())
}
