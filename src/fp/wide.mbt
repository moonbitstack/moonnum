// IEEE 754 binary128 (`F128`) quad-precision arithmetic and 16-byte wire codecs.

///|
/// IEEE 754 binary128 quad-precision float backed by `BigFloat` (113-bit
/// precision).
#derive(Eq)
pub struct F128 {
  inner : @moonnum.BigFloat
}

///|
let ctx_128 : @moonnum.Context = @moonnum.Context::new(113)

///|
pub fn F128::of_f64(x : Double) -> F128 {
  { inner: @moonnum.BigFloat::of_double(x), }
}

///|
pub fn F128::to_f64(self : F128) -> Double {
  self.inner.to_double()
}

///|
pub fn F128::of_bigint(x : @bigint.BigInt) -> F128 {
  { inner: @moonnum.BigFloat::of_bigint(x, context=ctx_128), }
}

///|
pub fn F128::parse(s : StringView) -> F128 raise @moonnum.Refused {
  { inner: @moonnum.BigFloat::parse(s, context=ctx_128), }
}

///|
pub fn F128::to_string(self : F128) -> String {
  self.inner.to_significant(34)
}

///|
pub fn F128::neg(self : F128) -> F128 {
  { inner: -self.inner, }
}

///|
pub fn F128::abs(self : F128) -> F128 {
  { inner: self.inner.abs(), }
}

///|
pub fn F128::add(self : F128, other : F128) -> F128 {
  { inner: ctx_128.add(self.inner, other.inner), }
}

///|
pub fn F128::sub(self : F128, other : F128) -> F128 {
  { inner: ctx_128.sub(self.inner, other.inner), }
}

///|
pub fn F128::mul(self : F128, other : F128) -> F128 {
  { inner: ctx_128.mul(self.inner, other.inner), }
}

///|
pub fn F128::div_out(self : F128, other : F128) -> @flag.Out[F128] {
  if other.inner.is_zero() {
    if self.inner.is_zero() {
      return @flag.Out::with_flags(
        { inner: @moonnum.BigFloat::nan(), },
        @flag.invalid,
      )
    }
    return @flag.Out::with_flags(
      {
        inner: if self.inner.sign() < 0 {
          @moonnum.BigFloat::negative_infinity()
        } else {
          @moonnum.BigFloat::infinity()
        },
      },
      @flag.div_zero,
    )
  }
  @flag.Out::exact({ inner: ctx_128.div(self.inner, other.inner), })
}

///|
pub fn F128::div(self : F128, other : F128) -> F128 {
  self.div_out(other).val
}

///|
pub fn F128::sqrt(self : F128) -> F128 {
  { inner: self.inner.sqrt(context=ctx_128), }
}

///|
/// Single-rounding fused multiply-add `(self * b) + c` at 113-bit binary128 precision.
pub fn F128::fma(self : F128, b : F128, c : F128) -> F128 {
  { inner: self.inner.fma(b.inner, c.inner, context=ctx_128), }
}

///|
/// Quad-precision `exp(self)`.
pub fn F128::exp(self : F128) -> F128 {
  { inner: self.inner.exp(context=ctx_128), }
}

///|
/// Quad-precision natural logarithm `ln(self)`.
pub fn F128::ln(self : F128) -> F128 {
  { inner: self.inner.ln(context=ctx_128), }
}

///|
fn u64_low_bi(x : @bigint.BigInt) -> UInt64 {
  let lo = (x & 0xFFFF_FFFFN).to_int().reinterpret_as_uint().to_uint64()
  let hi = ((x >> 32) & 0xFFFF_FFFFN).to_int().reinterpret_as_uint().to_uint64()
  (hi << 32) | lo
}

///|
fn f128_to_words(v : F128) -> (UInt64, UInt64) {
  let bf = v.inner.round(context=ctx_128)
  match bf.kind() {
    @moonnum.Kind::NotANumber => return (0x7FFF_8000_0000_0000UL, 0UL)
    @moonnum.Kind::PositiveInfinity => return (0x7FFF_0000_0000_0000UL, 0UL)
    @moonnum.Kind::NegativeInfinity => return (0xFFFF_0000_0000_0000UL, 0UL)
    @moonnum.Kind::Finite => ()
  }
  if bf.mantissa.is_zero() {
    return (0UL, 0UL)
  }
  let neg = bf.mantissa < 0N
  let sign_bit = if neg { 1UL << 63 } else { 0UL }
  let mag = if neg { -bf.mantissa } else { bf.mantissa }
  let bl = mag.bit_length()
  let e_unbiased = bf.exponent + bl - 1
  if e_unbiased > 16383 {
    return (sign_bit | 0x7FFF_0000_0000_0000UL, 0UL)
  }
  if e_unbiased >= -16382 {
    let aligned = if bl < 113 { mag << (113 - bl) } else { mag >> (bl - 113) }
    let frac = aligned & ((1N << 112) - 1N)
    let biased = (e_unbiased + 16383).to_uint64()
    let hi = sign_bit | (biased << 48) | u64_low_bi(frac >> 64)
    return (hi, u64_low_bi(frac))
  }
  // Subnormal: value = sub_frac * 2^-16494.
  let shift = bf.exponent + 16494
  let sub = if shift >= 0 {
    mag << shift
  } else {
    let r = -shift
    if r > bl + 2 {
      0N
    } else {
      let q = mag >> r
      let rem = mag - (q << r)
      let half = 1N << (r - 1)
      let cmp = rem.compare(half)
      if cmp > 0 || (cmp == 0 && (q & 1N) == 1N) {
        q + 1N
      } else {
        q
      }
    }
  }
  if sub >= 1N << 112 {
    return (sign_bit | (1UL << 48), 0UL)
  }
  (sign_bit | u64_low_bi(sub >> 64), u64_low_bi(sub))
}

///|
fn f128_from_words(hi : UInt64, lo : UInt64) -> F128 {
  let neg = hi >> 63 == 1UL
  let biased = ((hi >> 48) & 0x7FFFUL).to_int()
  let frac = (@bigint.BigInt::from_uint64(hi & 0xFFFF_FFFF_FFFFUL) << 64) |
    @bigint.BigInt::from_uint64(lo)
  if biased == 0x7FFF {
    if frac.is_zero() {
      return {
        inner: if neg {
          @moonnum.BigFloat::negative_infinity()
        } else {
          @moonnum.BigFloat::infinity()
        },
      }
    }
    return { inner: @moonnum.BigFloat::nan(), }
  }
  if biased == 0 {
    if frac.is_zero() {
      return { inner: @moonnum.BigFloat::zero(context=ctx_128), }
    }
    let m = if neg { -frac } else { frac }
    return { inner: @moonnum.BigFloat::from_parts(m, -16494, context=ctx_128), }
  }
  let full = (1N << 112) | frac
  let m = if neg { -full } else { full }
  {
    inner: @moonnum.BigFloat::from_parts(
      m,
      biased - 16383 - 112,
      context=ctx_128,
    ),
  }
}

///|
/// Encode `self` as 16-byte IEEE 754 `binary128` big-endian bytes.
pub fn F128::to_be_bytes(self : F128) -> Bytes {
  let (hi, lo) = f128_to_words(self)
  let out = Array::make(16, b'\x00')
  for i in 0..<8 {
    out[i] = ((hi >> ((7 - i) * 8)) & 0xFFUL).to_int().to_byte()
    out[8 + i] = ((lo >> ((7 - i) * 8)) & 0xFFUL).to_int().to_byte()
  }
  Bytes::from_array(out)
}

///|
/// Decode 16-byte IEEE 754 `binary128` big-endian bytes into `F128`.
pub fn F128::from_be_bytes(bytes : BytesView) -> F128 raise @moonnum.Refused {
  if bytes.length() != 16 {
    raise @moonnum.Refused::Domain(reason="F128 binary128 requires 16 bytes")
  }
  let mut hi = 0UL
  let mut lo = 0UL
  for i in 0..<8 {
    hi = (hi << 8) | bytes[i].to_int().to_uint64()
    lo = (lo << 8) | bytes[8 + i].to_int().to_uint64()
  }
  f128_from_words(hi, lo)
}

///|
/// Encode `self` as 16-byte IEEE 754 `binary128` little-endian bytes.
pub fn F128::to_le_bytes(self : F128) -> Bytes {
  let (hi, lo) = f128_to_words(self)
  let out = Array::make(16, b'\x00')
  for i in 0..<8 {
    out[i] = ((lo >> (i * 8)) & 0xFFUL).to_int().to_byte()
    out[8 + i] = ((hi >> (i * 8)) & 0xFFUL).to_int().to_byte()
  }
  Bytes::from_array(out)
}

///|
/// Decode 16-byte IEEE 754 `binary128` little-endian bytes into `F128`.
pub fn F128::from_le_bytes(bytes : BytesView) -> F128 raise @moonnum.Refused {
  if bytes.length() != 16 {
    raise @moonnum.Refused::Domain(reason="F128 binary128 requires 16 bytes")
  }
  let mut lo = 0UL
  let mut hi = 0UL
  for i in 0..<8 {
    lo = lo | (bytes[i].to_int().to_uint64() << (i * 8))
    hi = hi | (bytes[8 + i].to_int().to_uint64() << (i * 8))
  }
  f128_from_words(hi, lo)
}

///|
pub impl Compare for F128 with fn compare(self, other) {
  self.inner.compare(other.inner)
}

///|
pub impl Add for F128 with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for F128 with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl Mul for F128 with fn mul(self, other) {
  self.mul(other)
}

///|
pub impl Div for F128 with fn div(self, other) {
  self.div(other)
}

///|
pub impl Neg for F128 with fn neg(self) {
  self.neg()
}

///|
pub impl Show for F128 with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub extend F128 with Compare::{compare, lt, le, gt, ge}
