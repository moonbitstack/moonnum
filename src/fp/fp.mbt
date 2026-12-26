// Compact IEEE & ML floating-point formats (`F16`, `Bf16`, `F8E4M3`, `F8E5M2`) with explicit flags.

///|
/// IEEE 754 binary16 half-precision float.
#derive(Eq)
pub(all) struct F16 {
  bits : UInt32
}

///|
pub fn F16::from_bits(bits : UInt32) -> F16 {
  { bits: bits & 0xFFFFU, }
}

///|
pub fn F16::to_bits(self : F16) -> UInt32 {
  self.bits
}

///|
pub fn F16::to_f64(self : F16) -> Double {
  let b = self.bits.reinterpret_as_int()
  let sign = (b >> 15) & 1
  let exp = (b >> 10) & 0x1F
  let frac = b & 0x3FF
  let s = if sign == 1 { -1.0 } else { 1.0 }
  if exp == 0 {
    if frac == 0 {
      return if sign == 1 { -0.0 } else { 0.0 }
    }
    return s * frac.to_double() * (1.0 / 16777216.0)
  }
  if exp == 0x1F {
    if frac == 0 {
      return if sign == 1 { -1.0 / 0.0 } else { 1.0 / 0.0 }
    }
    return 0.0 / 0.0
  }
  let mut scale = 1.0
  let p = exp - 15
  if p >= 0 {
    for _i = 0; _i < p; _i = _i + 1 {
      scale *= 2.0
    }
  } else {
    for _i = 0; _i < -p; _i = _i + 1 {
      scale *= 0.5
    }
  }
  s * (1.0 + frac.to_double() / 1024.0) * scale
}

///|
pub fn F16::of_f64_out(x : Double) -> @flag.Out[F16] {
  let f32bits = Float::from_double(x).reinterpret_as_uint()
  let sign = (f32bits >> 16) & 0x8000U
  let exp = ((f32bits >> 23) & 0xFFU).reinterpret_as_int() - 127 + 15
  let frac = f32bits & 0x7FFFFFU
  if (f32bits & 0x7FFFFFFFU) > 0x7F800000U {
    return @flag.Out::with_flags(F16::from_bits(sign | 0x7E00U), @flag.invalid)
  }
  if x.is_inf() {
    return @flag.Out::exact(F16::from_bits(sign | 0x7C00U))
  }
  if exp >= 31 {
    return @flag.Out::with_flags(
      F16::from_bits(sign | 0x7C00U),
      @flag.overflow.merge(@flag.inexact),
    )
  }
  if exp <= 0 {
    if exp < -10 {
      let fl = if x == 0.0 {
        @flag.none
      } else {
        @flag.underflow.merge(@flag.inexact)
      }
      return @flag.Out::with_flags(F16::from_bits(sign), fl)
    }
    let m = (frac | 0x800000U) >> (14 - exp)
    let rem = (frac | 0x800000U) & ((1U << (14 - exp)) - 1U)
    let fl = if rem == 0U {
      @flag.subnormal
    } else {
      @flag.subnormal.merge(@flag.inexact)
    }
    return @flag.Out::with_flags(F16::from_bits(sign | m), fl)
  }
  let half_frac = frac >> 13
  let rem = frac & 0x1FFFU
  let mut bits = sign | (exp.reinterpret_as_uint() << 10) | half_frac
  let mut fl = if rem == 0U && Float::from_double(x).to_double() == x {
    @flag.none
  } else {
    @flag.inexact
  }
  if rem > 0x1000U || (rem == 0x1000U && (half_frac & 1U) == 1U) {
    bits += 1U
    if (bits & 0x7FFFU) >= 0x7C00U {
      bits = sign | 0x7C00U
      fl = fl.merge(@flag.overflow)
    }
  }
  @flag.Out::with_flags(F16::from_bits(bits), fl)
}

///|
pub fn F16::of_f64(x : Double) -> F16 {
  F16::of_f64_out(x).val
}

///|
/// Convert a 32-bit `Float` to IEEE binary16 with explicit status flags.
pub fn F16::of_f32_out(x : Float) -> @flag.Out[F16] {
  F16::of_f64_out(x.to_double())
}

///|
/// Convert a 32-bit `Float` to IEEE binary16, discarding flags.
pub fn F16::of_f32(x : Float) -> F16 {
  F16::of_f64_out(x.to_double()).val
}

///|
/// Widen this IEEE binary16 value to a 32-bit `Float`.
pub fn F16::to_f32(self : F16) -> Float {
  Float::from_double(self.to_f64())
}

///|
pub fn F16::add(self : F16, other : F16) -> F16 {
  F16::of_f64(self.to_f64() + other.to_f64())
}

///|
pub fn F16::sub(self : F16, other : F16) -> F16 {
  F16::of_f64(self.to_f64() - other.to_f64())
}

///|
pub fn F16::mul(self : F16, other : F16) -> F16 {
  F16::of_f64(self.to_f64() * other.to_f64())
}

///|
pub fn F16::div(self : F16, other : F16) -> F16 {
  F16::of_f64(self.to_f64() / other.to_f64())
}

///|
/// Brain floating-point 16-bit (`bfloat16`).
#derive(Eq)
pub(all) struct Bf16 {
  bits : UInt32
}

///|
pub fn Bf16::from_bits(bits : UInt32) -> Bf16 {
  { bits: bits & 0xFFFFU, }
}

///|
pub fn Bf16::to_bits(self : Bf16) -> UInt32 {
  self.bits
}

///|
pub fn Bf16::of_f32_out(x : Float) -> @flag.Out[Bf16] {
  let u = x.reinterpret_as_uint()
  if (u & 0x7FFFFFFFU) > 0x7F800000U {
    return @flag.Out::with_flags(
      Bf16::from_bits((u >> 16) | 0x0040U),
      @flag.invalid,
    )
  }
  let lsb = (u >> 16) & 1U
  let rounded = u + 0x7FFFU + lsb
  let fl = if (u & 0xFFFFU) == 0U { @flag.none } else { @flag.inexact }
  @flag.Out::with_flags(Bf16::from_bits(rounded >> 16), fl)
}

///|
pub fn Bf16::of_f32(x : Float) -> Bf16 {
  Bf16::of_f32_out(x).val
}

///|
pub fn Bf16::to_f32(self : Bf16) -> Float {
  Float::reinterpret_from_uint(self.bits << 16)
}

///|
pub fn Bf16::of_f64(x : Double) -> Bf16 {
  Bf16::of_f32(Float::from_double(x))
}

///|
pub fn Bf16::to_f64(self : Bf16) -> Double {
  self.to_f32().to_double()
}

///|
pub fn Bf16::add(self : Bf16, other : Bf16) -> Bf16 {
  Bf16::of_f32(self.to_f32() + other.to_f32())
}

///|
pub fn Bf16::sub(self : Bf16, other : Bf16) -> Bf16 {
  Bf16::of_f32(self.to_f32() - other.to_f32())
}

///|
pub fn Bf16::mul(self : Bf16, other : Bf16) -> Bf16 {
  Bf16::of_f32(self.to_f32() * other.to_f32())
}

///|
pub fn Bf16::div(self : Bf16, other : Bf16) -> Bf16 {
  Bf16::of_f32(self.to_f32() / other.to_f32())
}

///|
/// OCP FP8 E4M3 (finite max 448, no Inf, NaN = 0x7F/0xFF).
#derive(Eq)
pub(all) struct F8E4M3 {
  bits : UInt32
}

///|
pub fn F8E4M3::from_bits(bits : UInt32) -> F8E4M3 {
  { bits: bits & 0xFFU, }
}

///|
pub fn F8E4M3::to_bits(self : F8E4M3) -> UInt32 {
  self.bits
}

///|
pub fn F8E4M3::to_f64(self : F8E4M3) -> Double {
  let b = self.bits.reinterpret_as_int()
  let sign = (b >> 7) & 1
  let exp = (b >> 3) & 0xF
  let frac = b & 0x7
  let s = if sign == 1 { -1.0 } else { 1.0 }
  if exp == 0xF && frac == 0x7 {
    return 0.0 / 0.0
  }
  if exp == 0 {
    if frac == 0 {
      return if sign == 1 { -0.0 } else { 0.0 }
    }
    return s * frac.to_double() / 512.0
  }
  let mut scale = 1.0
  let p = exp - 7
  if p >= 0 {
    for _i = 0; _i < p; _i = _i + 1 {
      scale *= 2.0
    }
  } else {
    for _i = 0; _i < -p; _i = _i + 1 {
      scale *= 0.5
    }
  }
  s * (1.0 + frac.to_double() / 8.0) * scale
}

///|
pub fn F8E4M3::of_f64(x : Double) -> F8E4M3 {
  if x.is_nan() {
    return F8E4M3::from_bits(0x7FU)
  }
  let sign = if x < 0.0 || (x == 0.0 && x.reinterpret_as_uint64() >> 63 == 1UL) {
    0x80U
  } else {
    0U
  }
  let ax = x.abs()
  if ax > 448.0 || x.is_inf() {
    return F8E4M3::from_bits(sign | 0x7EU)
  }
  let mut best_bits = sign
  let mut best_err = 1.0e300
  for code = 0; code < 127; code = code + 1 {
    let cand = F8E4M3::from_bits(sign | code.reinterpret_as_uint())
    let err = (cand.to_f64().abs() - ax).abs()
    if err < best_err || (err == best_err && (code & 1) == 0) {
      best_err = err
      best_bits = cand.bits
    }
  }
  F8E4M3::from_bits(best_bits)
}

///|
/// Convert a 32-bit `Float` to OCP FP8 E4M3.
pub fn F8E4M3::of_f32(x : Float) -> F8E4M3 {
  F8E4M3::of_f64(x.to_double())
}

///|
/// Widen this OCP FP8 E4M3 value to a 32-bit `Float`.
pub fn F8E4M3::to_f32(self : F8E4M3) -> Float {
  Float::from_double(self.to_f64())
}

///|
/// OCP FP8 E5M2 (IEEE-like 5-bit exponent, 2-bit mantissa, Inf/NaN).
#derive(Eq)
pub(all) struct F8E5M2 {
  bits : UInt32
}

///|
pub fn F8E5M2::from_bits(bits : UInt32) -> F8E5M2 {
  { bits: bits & 0xFFU, }
}

///|
pub fn F8E5M2::to_bits(self : F8E5M2) -> UInt32 {
  self.bits
}

///|
pub fn F8E5M2::to_f64(self : F8E5M2) -> Double {
  let b = self.bits.reinterpret_as_int()
  F16::from_bits((b << 8).reinterpret_as_uint()).to_f64()
}

///|
pub fn F8E5M2::of_f64(x : Double) -> F8E5M2 {
  let h = F16::of_f64(x).bits
  let sign = (h >> 8) & 0x80U
  if (h & 0x7FFFU) > 0x7C00U {
    return F8E5M2::from_bits(sign | 0x7DU)
  }
  if (h & 0x7FFFU) == 0x7C00U {
    return F8E5M2::from_bits(sign | 0x7CU)
  }
  let lsb = (h >> 8) & 1U
  let r = h + 0x7FU + lsb
  let byte = (r >> 8) & 0xFFU
  F8E5M2::from_bits(byte)
}

///|
/// Convert a 32-bit `Float` to OCP FP8 E5M2.
pub fn F8E5M2::of_f32(x : Float) -> F8E5M2 {
  F8E5M2::of_f64(x.to_double())
}

///|
/// Widen this OCP FP8 E5M2 value to a 32-bit `Float`.
pub fn F8E5M2::to_f32(self : F8E5M2) -> Float {
  Float::from_double(self.to_f64())
}
