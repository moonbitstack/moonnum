// Little-endian batch encoding/decoding over `BytesView` and zero-alloc `@slice.MutByteSlice`.

///|
fn encode_u16_le(count : Int32, get_bits : (Int32) -> UInt32) -> Bytes {
  let buf = Buffer(capacity=count * 2)
  for i in 0..<count {
    @fixed.write_u16(buf, get_bits(i).reinterpret_as_int(), order=@fixed.Little)
  }
  buf.to_bytes()
}

///|
fn encode_u16_le_into(
  count : Int32,
  dst : @slice.MutByteSlice,
  label : String,
  get_bits : (Int32) -> UInt32,
) -> Int32 raise @moonnum.Refused {
  let need = count * 2
  if dst.length() < need {
    raise @moonnum.Refused::Domain(
      reason="destination MutByteSlice too small for " + label,
    )
  }
  for i in 0..<count {
    dst.put_u16(i * 2, get_bits(i).reinterpret_as_int(), order=@fixed.Little) catch {
      _ =>
        raise @moonnum.Refused::Domain(
          reason="failed writing u16 lane for " + label,
        )
    }
  }
  need
}

///|
fn[T] decode_u16_le(
  bytes : BytesView,
  label : String,
  from_bits : (UInt32) -> T,
) -> Array[T] raise @moonnum.Refused {
  if bytes.length() % 2 != 0 {
    raise @moonnum.Refused::Domain(
      reason="byte length must be a multiple of 2 for " + label,
    )
  }
  let n = bytes.length() / 2
  Array::makei(n, fn(i) {
    let bits = @fixed.read_u16(bytes, at=i * 2, order=@fixed.Little)
      .unwrap()
      .reinterpret_as_uint()
    from_bits(bits)
  })
}

///|
fn[T] decode_u16_le_into(
  bytes : BytesView,
  dst : FixedArray[T],
  label : String,
  from_bits : (UInt32) -> T,
) -> Int32 raise @moonnum.Refused {
  if bytes.length() % 2 != 0 {
    raise @moonnum.Refused::Domain(
      reason="byte length must be a multiple of 2 for " + label,
    )
  }
  let n = bytes.length() / 2
  if dst.length() < n {
    raise @moonnum.Refused::Domain(
      reason="destination array too small for " + label,
    )
  }
  for i in 0..<n {
    let bits = @fixed.read_u16(bytes, at=i * 2, order=@fixed.Little)
      .unwrap()
      .reinterpret_as_uint()
    dst[i] = from_bits(bits)
  }
  n
}

///|
fn encode_u8_into(
  count : Int32,
  dst : @slice.MutByteSlice,
  label : String,
  get_bits : (Int32) -> UInt32,
) -> Int32 raise @moonnum.Refused {
  if dst.length() < count {
    raise @moonnum.Refused::Domain(
      reason="destination MutByteSlice too small for " + label,
    )
  }
  for i in 0..<count {
    dst.set_at(i, (get_bits(i) & 0xFFU).reinterpret_as_int().to_byte())
  }
  count
}

///|
fn[T] decode_u8_into(
  bytes : BytesView,
  dst : FixedArray[T],
  label : String,
  from_bits : (UInt32) -> T,
) -> Int32 raise @moonnum.Refused {
  let n = bytes.length()
  if dst.length() < n {
    raise @moonnum.Refused::Domain(
      reason="destination array too small for " + label,
    )
  }
  for i in 0..<n {
    dst[i] = from_bits(bytes[i].to_uint())
  }
  n
}

///|
/// Encode a slice of IEEE binary16 values as little-endian 2-byte lanes.
pub fn encode_f16_le(xs : ArrayView[F16]) -> Bytes {
  encode_u16_le(xs.length(), fn(i) { xs[i].to_bits() })
}

///|
/// Decode little-endian 2-byte lanes into IEEE binary16 values.
pub fn decode_f16_le(bytes : BytesView) -> Array[F16] raise @moonnum.Refused {
  decode_u16_le(bytes, "F16", F16::from_bits)
}

///|
/// Zero-alloc encode of `F16` lanes into `dst`, returning byte count written.
pub fn encode_f16_le_into(
  xs : ArrayView[F16],
  dst : @slice.MutByteSlice,
) -> Int32 raise @moonnum.Refused {
  encode_u16_le_into(xs.length(), dst, "F16", fn(i) { xs[i].to_bits() })
}

///|
/// Zero-alloc decode of little-endian `F16` lanes into `dst`, returning lane count.
pub fn decode_f16_le_into(
  bytes : BytesView,
  dst : FixedArray[F16],
) -> Int32 raise @moonnum.Refused {
  decode_u16_le_into(bytes, dst, "F16", F16::from_bits)
}

///|
/// Encode a slice of `Bf16` values as little-endian 2-byte lanes.
pub fn encode_bf16_le(xs : ArrayView[Bf16]) -> Bytes {
  encode_u16_le(xs.length(), fn(i) { xs[i].to_bits() })
}

///|
/// Decode little-endian 2-byte lanes into `Bf16` values.
pub fn decode_bf16_le(bytes : BytesView) -> Array[Bf16] raise @moonnum.Refused {
  decode_u16_le(bytes, "Bf16", Bf16::from_bits)
}

///|
/// Zero-alloc encode of `Bf16` lanes into `dst`, returning byte count written.
pub fn encode_bf16_le_into(
  xs : ArrayView[Bf16],
  dst : @slice.MutByteSlice,
) -> Int32 raise @moonnum.Refused {
  encode_u16_le_into(xs.length(), dst, "Bf16", fn(i) { xs[i].to_bits() })
}

///|
/// Zero-alloc decode of little-endian `Bf16` lanes into `dst`, returning lane count.
pub fn decode_bf16_le_into(
  bytes : BytesView,
  dst : FixedArray[Bf16],
) -> Int32 raise @moonnum.Refused {
  decode_u16_le_into(bytes, dst, "Bf16", Bf16::from_bits)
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
pub fn encode_f8e4m3_into(
  xs : ArrayView[F8E4M3],
  dst : @slice.MutByteSlice,
) -> Int32 raise @moonnum.Refused {
  encode_u8_into(xs.length(), dst, "F8E4M3", fn(i) { xs[i].to_bits() })
}

///|
pub fn decode_f8e4m3_into(
  bytes : BytesView,
  dst : FixedArray[F8E4M3],
) -> Int32 raise @moonnum.Refused {
  decode_u8_into(bytes, dst, "F8E4M3", F8E4M3::from_bits)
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
pub fn encode_f8e5m2_into(
  xs : ArrayView[F8E5M2],
  dst : @slice.MutByteSlice,
) -> Int32 raise @moonnum.Refused {
  encode_u8_into(xs.length(), dst, "F8E5M2", fn(i) { xs[i].to_bits() })
}

///|
pub fn decode_f8e5m2_into(
  bytes : BytesView,
  dst : FixedArray[F8E5M2],
) -> Int32 raise @moonnum.Refused {
  decode_u8_into(bytes, dst, "F8E5M2", F8E5M2::from_bits)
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
pub fn encode_fp4_packed_into(
  xs : ArrayView[Fp4E2M1],
  dst : @slice.MutByteSlice,
) -> Int32 raise @moonnum.Refused {
  let byte_len = (xs.length() + 1) / 2
  if dst.length() < byte_len {
    raise @moonnum.Refused::Domain(
      reason="destination MutByteSlice too small for Fp4E2M1",
    )
  }
  for i in 0..<byte_len {
    let lo = xs[i * 2]
    let hi = if i * 2 + 1 < xs.length() {
      xs[i * 2 + 1]
    } else {
      Fp4E2M1::from_bits(0U)
    }
    dst.set_at(i, Fp4E2M1::pack_pair(lo, hi))
  }
  byte_len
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
pub fn decode_fp4_packed_into(
  bytes : BytesView,
  count~ : Int32,
  dst : FixedArray[Fp4E2M1],
) -> Int32 raise @moonnum.Refused {
  if count < 0 || bytes.length() < (count + 1) / 2 || dst.length() < count {
    raise @moonnum.Refused::Domain(
      reason="invalid buffer size for Fp4E2M1 decode_into",
    )
  }
  for i in 0..<count {
    let (lo, hi) = Fp4E2M1::unpack_pair(bytes[i / 2])
    dst[i] = if i % 2 == 0 { lo } else { hi }
  }
  count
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
pub fn encode_unorm8_into(
  xs : ArrayView[UNorm8],
  dst : @slice.MutByteSlice,
) -> Int32 raise @moonnum.Refused {
  encode_u8_into(xs.length(), dst, "UNorm8", fn(i) { xs[i].to_bits() })
}

///|
pub fn decode_unorm8_into(
  bytes : BytesView,
  dst : FixedArray[UNorm8],
) -> Int32 raise @moonnum.Refused {
  decode_u8_into(bytes, dst, "UNorm8", UNorm8::from_bits)
}

///|
/// Encode a slice of `UNorm16` values as little-endian 2-byte lanes.
pub fn encode_unorm16_le(xs : ArrayView[UNorm16]) -> Bytes {
  encode_u16_le(xs.length(), fn(i) { xs[i].to_bits() })
}

///|
/// Decode little-endian 2-byte lanes into `UNorm16` values.
pub fn decode_unorm16_le(
  bytes : BytesView,
) -> Array[UNorm16] raise @moonnum.Refused {
  decode_u16_le(bytes, "UNorm16", UNorm16::from_bits)
}

///|
pub fn encode_unorm16_le_into(
  xs : ArrayView[UNorm16],
  dst : @slice.MutByteSlice,
) -> Int32 raise @moonnum.Refused {
  encode_u16_le_into(xs.length(), dst, "UNorm16", fn(i) { xs[i].to_bits() })
}

///|
pub fn decode_unorm16_le_into(
  bytes : BytesView,
  dst : FixedArray[UNorm16],
) -> Int32 raise @moonnum.Refused {
  decode_u16_le_into(bytes, dst, "UNorm16", UNorm16::from_bits)
}
