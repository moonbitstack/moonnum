// Shared zero-heap `UInt64` limb primitives and byte codecs for `U128`/`I128`/`U256`/`I256`.

///|
fn mul_u64_wide(a : UInt64, b : UInt64) -> (UInt64, UInt64) {
  let mask = 0xFFFF_FFFFUL
  let a0 = a & mask
  let a1 = a >> 32
  let b0 = b & mask
  let b1 = b >> 32
  let p00 = a0 * b0
  let p01 = a0 * b1
  let p10 = a1 * b0
  let p11 = a1 * b1
  let mid = (p00 >> 32) + (p01 & mask) + (p10 & mask)
  let lo = (p00 & mask) | (mid << 32)
  let hi = p11 + (p01 >> 32) + (p10 >> 32) + (mid >> 32)
  (hi, lo)
}

///|
fn add_u64_c(a : UInt64, b : UInt64, c : UInt64) -> (UInt64, UInt64) {
  let s1 = a + b
  let c1 = if s1 < a { 1UL } else { 0UL }
  let s2 = s1 + c
  let c2 = if s2 < s1 { 1UL } else { 0UL }
  (s2, c1 + c2)
}

///|
fn sub_u64_b(a : UInt64, b : UInt64, borrow : UInt64) -> (UInt64, UInt64) {
  let d1 = a - b
  let b1 = if a < b { 1UL } else { 0UL }
  let d2 = d1 - borrow
  let b2 = if d1 < borrow { 1UL } else { 0UL }
  (d2, b1 + b2)
}

///|
fn read_u64_le(bytes : BytesView, off : Int32) -> UInt64 {
  let mut v = 0UL
  for i in 0..<8 {
    v = v | (bytes[off + i].to_int().to_uint64() << (i * 8))
  }
  v
}

///|
fn read_u64_be(bytes : BytesView, off : Int32) -> UInt64 {
  let mut v = 0UL
  for i in 0..<8 {
    v = (v << 8) | bytes[off + i].to_int().to_uint64()
  }
  v
}

///|
fn write_u64_le(out : Array[Byte], off : Int32, v : UInt64) -> Unit {
  for i in 0..<8 {
    out[off + i] = ((v >> (i * 8)) & 0xFFUL).to_int().to_byte()
  }
}

///|
fn write_u64_be(out : Array[Byte], off : Int32, v : UInt64) -> Unit {
  for i in 0..<8 {
    out[off + i] = ((v >> ((7 - i) * 8)) & 0xFFUL).to_int().to_byte()
  }
}

///|
fn u64_of_bigint_low(x : @bigint.BigInt) -> UInt64 {
  let lo = (x & 0xFFFF_FFFFN).to_int().reinterpret_as_uint().to_uint64()
  let hi = ((x >> 32) & 0xFFFF_FFFFN).to_int().reinterpret_as_uint().to_uint64()
  (hi << 32) | lo
}

///|
pub fn U256::to_le_bytes(self : U256) -> Bytes {
  let out = Array::make(32, b'\x00')
  write_u64_le(out, 0, self.w0)
  write_u64_le(out, 8, self.w1)
  write_u64_le(out, 16, self.w2)
  write_u64_le(out, 24, self.w3)
  Bytes::from_array(out)
}

///|
pub fn U256::from_le_bytes(bytes : BytesView) -> U256 raise @moonnum.Refused {
  if bytes.length() != 32 {
    raise @moonnum.Refused::Domain(reason="U256 requires 32 bytes")
  }
  {
    w3: read_u64_le(bytes, 24),
    w2: read_u64_le(bytes, 16),
    w1: read_u64_le(bytes, 8),
    w0: read_u64_le(bytes, 0),
  }
}

///|
pub fn U256::to_be_bytes(self : U256) -> Bytes {
  let out = Array::make(32, b'\x00')
  write_u64_be(out, 0, self.w3)
  write_u64_be(out, 8, self.w2)
  write_u64_be(out, 16, self.w1)
  write_u64_be(out, 24, self.w0)
  Bytes::from_array(out)
}

///|
pub fn U256::from_be_bytes(bytes : BytesView) -> U256 raise @moonnum.Refused {
  if bytes.length() != 32 {
    raise @moonnum.Refused::Domain(reason="U256 requires 32 bytes")
  }
  {
    w3: read_u64_be(bytes, 0),
    w2: read_u64_be(bytes, 8),
    w1: read_u64_be(bytes, 16),
    w0: read_u64_be(bytes, 24),
  }
}
