// Single-precision bridges, OCP MXFP4 (E2M1) + UE8M0 block scale, and
// normalized integer fixed-point formats (UNorm8, UNorm16, SNorm16).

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
/// Convert a 32-bit `Float` to OCP FP8 E5M2.
pub fn F8E5M2::of_f32(x : Float) -> F8E5M2 {
  F8E5M2::of_f64(x.to_double())
}

///|
/// Widen this OCP FP8 E5M2 value to a 32-bit `Float`.
pub fn F8E5M2::to_f32(self : F8E5M2) -> Float {
  Float::from_double(self.to_f64())
}

///|
let fp4_magnitudes : Array[Double] = [0.0, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0]

///|
/// OCP MXFP4 (4-bit floating-point E2M1: 1 sign bit, 2 exponent bits, 1 mantissa bit).
///
/// Encodes signed finite magnitudes `{0, 0.5, 1, 1.5, 2, 3, 4, 6}` (no Inf/NaN).
#derive(Eq, @debug.Debug)
pub(all) struct Fp4E2M1 {
  bits : UInt32
}

///|
/// Construct from the low 4 bits.
pub fn Fp4E2M1::from_bits(bits : UInt32) -> Fp4E2M1 {
  { bits: bits & 0xFU, }
}

///|
/// Return the low 4-bit encoding.
pub fn Fp4E2M1::to_bits(self : Fp4E2M1) -> UInt32 {
  self.bits
}

///|
/// Decode to `Double`.
pub fn Fp4E2M1::to_f64(self : Fp4E2M1) -> Double {
  let sign = (self.bits >> 3) & 1U
  let mag = fp4_magnitudes[(self.bits & 0x7U).reinterpret_as_int()]
  if sign == 1U {
    -mag
  } else {
    mag
  }
}

///|
/// Decode to `Float`.
pub fn Fp4E2M1::to_f32(self : Fp4E2M1) -> Float {
  Float::from_double(self.to_f64())
}

///|
/// Round `x` to the nearest representable E2M1 value (ties to even, saturating at `±6.0`).
pub fn Fp4E2M1::of_f64(x : Double) -> Fp4E2M1 {
  if x.is_nan() {
    return { bits: 0U, }
  }
  let sign = if x < 0.0 || (x == 0.0 && x.reinterpret_as_uint64() >> 63 == 1UL) {
    0x8U
  } else {
    0U
  }
  let ax = x.abs()
  if ax >= 6.0 || x.is_inf() {
    return { bits: sign | 7U, }
  }
  let mut best = 0
  let mut best_err = ax
  for code in 1..<8 {
    let err = (ax - fp4_magnitudes[code]).abs()
    if err < best_err || (err == best_err && (code & 1) == 0) {
      best_err = err
      best = code
    }
  }
  { bits: sign | best.reinterpret_as_uint(), }
}

///|
/// Round a 32-bit `Float` to the nearest representable E2M1 value.
pub fn Fp4E2M1::of_f32(x : Float) -> Fp4E2M1 {
  Fp4E2M1::of_f64(x.to_double())
}

///|
/// Pack two FP4 E2M1 values into one byte (`lo` in bits `0..3`, `hi` in bits `4..7`).
pub fn Fp4E2M1::pack_pair(lo : Fp4E2M1, hi : Fp4E2M1) -> Byte {
  ((lo.bits & 0xFU) | ((hi.bits & 0xFU) << 4)).reinterpret_as_int().to_byte()
}

///|
/// Unpack one byte into `(lo, hi)` FP4 E2M1 values.
pub fn Fp4E2M1::unpack_pair(byte : Byte) -> (Fp4E2M1, Fp4E2M1) {
  let b = byte.to_uint()
  (Fp4E2M1::from_bits(b & 0xFU), Fp4E2M1::from_bits((b >> 4) & 0xFU))
}

///|
/// OCP MX block scale factor E8M0 (`2^(bits - 127)` for `0..254`, `NaN` for `255`).
#derive(Eq, @debug.Debug)
pub(all) struct Ue8m0 {
  bits : UInt32
}

///|
/// Construct from an 8-bit unsigned exponent code.
pub fn Ue8m0::from_bits(bits : UInt32) -> Ue8m0 {
  { bits: bits & 0xFFU, }
}

///|
/// Return the 8-bit encoding.
pub fn Ue8m0::to_bits(self : Ue8m0) -> UInt32 {
  self.bits
}

///|
/// Decode E8M0 scale to `Double`.
pub fn Ue8m0::to_f64(self : Ue8m0) -> Double {
  let b = (self.bits & 0xFFU).reinterpret_as_int()
  if b == 0xFF {
    return 0.0 / 0.0
  }
  let mut p = b - 127
  let mut out = 1.0
  while p > 0 {
    out *= 2.0
    p -= 1
  }
  while p < 0 {
    out *= 0.5
    p += 1
  }
  out
}

///|
/// Decode E8M0 scale to `Float`.
pub fn Ue8m0::to_f32(self : Ue8m0) -> Float {
  Float::from_double(self.to_f64())
}

///|
/// Encode a positive finite magnitude as the nearest E8M0 power-of-two scale
/// (clamped to `[2^-127, 2^127]`; `NaN` / `±Inf` map to `0xFF`).
pub fn Ue8m0::of_f64(x : Double) -> Ue8m0 {
  if x.is_nan() || x.is_inf() {
    return { bits: 0xFFU, }
  }
  let ax = x.abs()
  if ax == 0.0 {
    return { bits: 0U, }
  }
  let raw = ax.reinterpret_as_uint64()
  let mut biased = ((raw >> 52) & 0x7FFUL).to_int() - 1023 + 127
  let frac = raw & 0xF_FFFF_FFFF_FFFFUL
  // Compare against 2^(e + 0.5): significand >= sqrt(2) * 2^52 (~0x1_6A09_E667_F3BCD - 2^52)
  if frac >= 0x0_6A09_E667_F3BCDUL {
    biased += 1
  }
  if biased < 0 {
    { bits: 0U, }
  } else if biased > 254 {
    { bits: 254U, }
  } else {
    { bits: biased.reinterpret_as_uint(), }
  }
}

///|
/// Encode a 32-bit `Float` magnitude as an E8M0 block scale.
pub fn Ue8m0::of_f32(x : Float) -> Ue8m0 {
  Ue8m0::of_f64(x.to_double())
}

///|
fn clamp01(x : Double) -> Double {
  if x.is_nan() || x <= 0.0 {
    0.0
  } else if x >= 1.0 {
    1.0
  } else {
    x
  }
}

///|
/// Unsigned 8-bit normalized fixed point (`0..255` mapped to `[0.0, 1.0]`).
#derive(Eq, @debug.Debug)
pub(all) struct UNorm8 {
  bits : UInt32
}

///|
/// Construct from low 8 bits.
pub fn UNorm8::from_bits(bits : UInt32) -> UNorm8 {
  { bits: bits & 0xFFU, }
}

///|
/// Return the low 8-bit representation.
pub fn UNorm8::to_bits(self : UNorm8) -> UInt32 {
  self.bits
}

///|
/// Convert to `Double` in `[0.0, 1.0]`.
pub fn UNorm8::to_f64(self : UNorm8) -> Double {
  (self.bits & 0xFFU).reinterpret_as_int().to_double() / 255.0
}

///|
/// Convert to `Float` in `[0.0, 1.0]`.
pub fn UNorm8::to_f32(self : UNorm8) -> Float {
  Float::from_double(self.to_f64())
}

///|
/// Quantize `x` clamped to `[0.0, 1.0]` into `UNorm8`.
pub fn UNorm8::of_f64(x : Double) -> UNorm8 {
  let q = (clamp01(x) * 255.0 + 0.5).floor().to_int()
  { bits: q.reinterpret_as_uint() & 0xFFU, }
}

///|
/// Quantize a 32-bit `Float` into `UNorm8`.
pub fn UNorm8::of_f32(x : Float) -> UNorm8 {
  UNorm8::of_f64(x.to_double())
}

///|
/// Unsigned 16-bit normalized fixed point (`0..65535` mapped to `[0.0, 1.0]`).
#derive(Eq, @debug.Debug)
pub(all) struct UNorm16 {
  bits : UInt32
}

///|
/// Construct from low 16 bits.
pub fn UNorm16::from_bits(bits : UInt32) -> UNorm16 {
  { bits: bits & 0xFFFFU, }
}

///|
/// Return the low 16-bit representation.
pub fn UNorm16::to_bits(self : UNorm16) -> UInt32 {
  self.bits
}

///|
/// Convert to `Double` in `[0.0, 1.0]`.
pub fn UNorm16::to_f64(self : UNorm16) -> Double {
  (self.bits & 0xFFFFU).reinterpret_as_int().to_double() / 65535.0
}

///|
/// Convert to `Float` in `[0.0, 1.0]`.
pub fn UNorm16::to_f32(self : UNorm16) -> Float {
  Float::from_double(self.to_f64())
}

///|
/// Quantize `x` clamped to `[0.0, 1.0]` into `UNorm16`.
pub fn UNorm16::of_f64(x : Double) -> UNorm16 {
  let q = (clamp01(x) * 65535.0 + 0.5).floor().to_int()
  { bits: q.reinterpret_as_uint() & 0xFFFFU, }
}

///|
/// Quantize a 32-bit `Float` into `UNorm16`.
pub fn UNorm16::of_f32(x : Float) -> UNorm16 {
  UNorm16::of_f64(x.to_double())
}

///|
/// Signed 16-bit normalized fixed point (`[-32767, 32767]` mapped to `[-1.0, 1.0]`,
/// `-32768` clamped to `-1.0` per Vulkan/WebGPU rules).
#derive(Eq, @debug.Debug)
pub(all) struct SNorm16 {
  bits : UInt32
}

///|
/// Construct from low 16-bit two's complement representation.
pub fn SNorm16::from_bits(bits : UInt32) -> SNorm16 {
  { bits: bits & 0xFFFFU, }
}

///|
/// Return the low 16-bit two's complement pattern.
pub fn SNorm16::to_bits(self : SNorm16) -> UInt32 {
  self.bits
}

///|
/// Convert to `Double` in `[-1.0, 1.0]`.
pub fn SNorm16::to_f64(self : SNorm16) -> Double {
  let raw = (self.bits & 0xFFFFU).reinterpret_as_int()
  let s = if raw >= 0x8000 { raw - 0x10000 } else { raw }
  if s <= -32767 {
    -1.0
  } else {
    s.to_double() / 32767.0
  }
}

///|
/// Convert to `Float` in `[-1.0, 1.0]`.
pub fn SNorm16::to_f32(self : SNorm16) -> Float {
  Float::from_double(self.to_f64())
}

///|
/// Quantize `x` clamped to `[-1.0, 1.0]` into `SNorm16`.
pub fn SNorm16::of_f64(x : Double) -> SNorm16 {
  if x.is_nan() {
    return { bits: 0U, }
  }
  let c = if x < -1.0 { -1.0 } else if x > 1.0 { 1.0 } else { x }
  let q = if c >= 0.0 {
    (c * 32767.0 + 0.5).floor().to_int()
  } else {
    -(-c * 32767.0 + 0.5).floor().to_int()
  }
  { bits: q.reinterpret_as_uint() & 0xFFFFU, }
}

///|
/// Quantize a 32-bit `Float` into `SNorm16`.
pub fn SNorm16::of_f32(x : Float) -> SNorm16 {
  SNorm16::of_f64(x.to_double())
}
