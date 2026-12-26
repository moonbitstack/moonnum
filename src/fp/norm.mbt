// Normalized fixed-point formats (`UNorm8`, `UNorm16`, `SNorm16`) and OCP MXFP4 (`Fp4E2M1`).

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

///|
/// Encode a slice of `SNorm16` values as little-endian 2-byte lanes.
pub fn encode_snorm16_le(xs : ArrayView[SNorm16]) -> Bytes {
  encode_u16_le(xs.length(), fn(i) { xs[i].to_bits() })
}

///|
/// Decode little-endian 2-byte lanes into `SNorm16` values.
pub fn decode_snorm16_le(
  bytes : BytesView,
) -> Array[SNorm16] raise @moonnum.Refused {
  decode_u16_le(bytes, "SNorm16", SNorm16::from_bits)
}

///|
/// Encode a slice of `SNorm16` values into a caller-provided mutable byte slice.
pub fn encode_snorm16_le_into(
  xs : ArrayView[SNorm16],
  dst : @slice.MutByteSlice,
) -> Int32 raise @moonnum.Refused {
  encode_u16_le_into(xs.length(), dst, "SNorm16", fn(i) { xs[i].to_bits() })
}

///|
/// Decode little-endian 2-byte `SNorm16` lanes into a caller-provided array.
pub fn decode_snorm16_le_into(
  bytes : BytesView,
  dst : FixedArray[SNorm16],
) -> Int32 raise @moonnum.Refused {
  decode_u16_le_into(bytes, dst, "SNorm16", SNorm16::from_bits)
}
