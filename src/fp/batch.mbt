// Little-endian batch encoding and decoding over BytesView for low-bit float
// and normalized fixed-point buffers.

///|
fn write_u16_le_into(buf : Array[Byte], off : Int32, bits : UInt32) -> Unit {
  buf[off] = (bits & 0xFFU).reinterpret_as_int().to_byte()
  buf[off + 1] = ((bits >> 8) & 0xFFU).reinterpret_as_int().to_byte()
}

///|
fn read_u16_le_at(bytes : BytesView, off : Int32) -> UInt32 {
  bytes[off].to_uint() | (bytes[off + 1].to_uint() << 8)
}

///|
/// Encode a slice of IEEE binary16 values as little-endian 2-byte lanes.
pub fn encode_f16_le(xs : ArrayView[F16]) -> Bytes {
  let out = Array::make(xs.length() * 2, b'\x00')
  for i in 0..<xs.length() {
    write_u16_le_into(out, i * 2, xs[i].to_bits())
  }
  Bytes::from_array(out)
}

///|
/// Decode little-endian 2-byte lanes into IEEE binary16 values.
pub fn decode_f16_le(bytes : BytesView) -> Array[F16] raise @moonnum.Refused {
  if bytes.length() % 2 != 0 {
    raise @moonnum.Refused::Domain(
      reason="byte length must be a multiple of 2 for F16",
    )
  }
  let n = bytes.length() / 2
  Array::makei(n, fn(i) { F16::from_bits(read_u16_le_at(bytes, i * 2)) })
}

///|
/// Encode a slice of `Bf16` values as little-endian 2-byte lanes.
pub fn encode_bf16_le(xs : ArrayView[Bf16]) -> Bytes {
  let out = Array::make(xs.length() * 2, b'\x00')
  for i in 0..<xs.length() {
    write_u16_le_into(out, i * 2, xs[i].to_bits())
  }
  Bytes::from_array(out)
}

///|
/// Decode little-endian 2-byte lanes into `Bf16` values.
pub fn decode_bf16_le(bytes : BytesView) -> Array[Bf16] raise @moonnum.Refused {
  if bytes.length() % 2 != 0 {
    raise @moonnum.Refused::Domain(
      reason="byte length must be a multiple of 2 for Bf16",
    )
  }
  let n = bytes.length() / 2
  Array::makei(n, fn(i) { Bf16::from_bits(read_u16_le_at(bytes, i * 2)) })
}

///|
/// Encode a slice of OCP FP8 E4M3 values as 1-byte lanes.
pub fn encode_f8e4m3(xs : ArrayView[F8E4M3]) -> Bytes {
  Bytes::from_array(
    Array::makei(xs.length(), fn(i) {
      (xs[i].to_bits() & 0xFFU).reinterpret_as_int().to_byte()
    }),
  )
}

///|
/// Decode 1-byte lanes into OCP FP8 E4M3 values.
pub fn decode_f8e4m3(bytes : BytesView) -> Array[F8E4M3] {
  Array::makei(bytes.length(), fn(i) { F8E4M3::from_bits(bytes[i].to_uint()) })
}

///|
/// Encode a slice of OCP FP8 E5M2 values as 1-byte lanes.
pub fn encode_f8e5m2(xs : ArrayView[F8E5M2]) -> Bytes {
  Bytes::from_array(
    Array::makei(xs.length(), fn(i) {
      (xs[i].to_bits() & 0xFFU).reinterpret_as_int().to_byte()
    }),
  )
}

///|
/// Decode 1-byte lanes into OCP FP8 E5M2 values.
pub fn decode_f8e5m2(bytes : BytesView) -> Array[F8E5M2] {
  Array::makei(bytes.length(), fn(i) { F8E5M2::from_bits(bytes[i].to_uint()) })
}

///|
/// Pack FP4 E2M1 nibbles two per byte (even index in low nibble, odd in high).
pub fn encode_fp4_packed(xs : ArrayView[Fp4E2M1]) -> Bytes {
  let byte_len = (xs.length() + 1) / 2
  let out = Array::make(byte_len, b'\x00')
  for i in 0..<byte_len {
    let lo = xs[i * 2]
    let hi = if i * 2 + 1 < xs.length() {
      xs[i * 2 + 1]
    } else {
      Fp4E2M1::from_bits(0U)
    }
    out[i] = Fp4E2M1::pack_pair(lo, hi)
  }
  Bytes::from_array(out)
}

///|
/// Unpack `count` FP4 E2M1 elements from packed nibble bytes.
pub fn decode_fp4_packed(
  bytes : BytesView,
  count~ : Int32,
) -> Array[Fp4E2M1] raise @moonnum.Refused {
  if count < 0 || bytes.length() < (count + 1) / 2 {
    raise @moonnum.Refused::Domain(
      reason="insufficient packed bytes for Fp4E2M1 count",
    )
  }
  let out : Array[Fp4E2M1] = Array(capacity=count)
  for i in 0..<count {
    let (lo, hi) = Fp4E2M1::unpack_pair(bytes[i / 2])
    out.push(if i % 2 == 0 { lo } else { hi })
  }
  out
}

///|
/// Encode a slice of `UNorm8` values as raw bytes.
pub fn encode_unorm8(xs : ArrayView[UNorm8]) -> Bytes {
  Bytes::from_array(
    Array::makei(xs.length(), fn(i) {
      (xs[i].to_bits() & 0xFFU).reinterpret_as_int().to_byte()
    }),
  )
}

///|
/// Decode raw bytes into `UNorm8` values.
pub fn decode_unorm8(bytes : BytesView) -> Array[UNorm8] {
  Array::makei(bytes.length(), fn(i) { UNorm8::from_bits(bytes[i].to_uint()) })
}

///|
/// Encode a slice of `UNorm16` values as little-endian 2-byte lanes.
pub fn encode_unorm16_le(xs : ArrayView[UNorm16]) -> Bytes {
  let out = Array::make(xs.length() * 2, b'\x00')
  for i in 0..<xs.length() {
    write_u16_le_into(out, i * 2, xs[i].to_bits())
  }
  Bytes::from_array(out)
}

///|
/// Decode little-endian 2-byte lanes into `UNorm16` values.
pub fn decode_unorm16_le(
  bytes : BytesView,
) -> Array[UNorm16] raise @moonnum.Refused {
  if bytes.length() % 2 != 0 {
    raise @moonnum.Refused::Domain(
      reason="byte length must be a multiple of 2 for UNorm16",
    )
  }
  let n = bytes.length() / 2
  Array::makei(n, fn(i) { UNorm16::from_bits(read_u16_le_at(bytes, i * 2)) })
}

///|
/// Encode a slice of `SNorm16` values as little-endian 2-byte lanes.
pub fn encode_snorm16_le(xs : ArrayView[SNorm16]) -> Bytes {
  let out = Array::make(xs.length() * 2, b'\x00')
  for i in 0..<xs.length() {
    write_u16_le_into(out, i * 2, xs[i].to_bits())
  }
  Bytes::from_array(out)
}

///|
/// Decode little-endian 2-byte lanes into `SNorm16` values.
pub fn decode_snorm16_le(
  bytes : BytesView,
) -> Array[SNorm16] raise @moonnum.Refused {
  if bytes.length() % 2 != 0 {
    raise @moonnum.Refused::Domain(
      reason="byte length must be a multiple of 2 for SNorm16",
    )
  }
  let n = bytes.length() / 2
  Array::makei(n, fn(i) { SNorm16::from_bits(read_u16_le_at(bytes, i * 2)) })
}
