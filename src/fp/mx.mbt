// OCP Microscaling Formats (`MX` v1.0): `Ue8m0`, 32-element `MxBlock`, quantizer/dequantizer & dot kernel.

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
  @moonnum.ldexp_f64(1.0, b - 127)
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
/// OCP Microscaling (`MX` v1.0) concrete 32-element block format.
#derive(Eq, @debug.Debug)
pub(all) enum MxFormat {
  MxFp8E4M3
  MxFp8E5M2
  MxFp6E3M2
  MxFp6E2M3
  MxFp4E2M1
  MxInt8
}

///|
/// 32-element OCP MX microscaled block sharing one `Ue8m0` scale exponent.
#derive(Eq, @debug.Debug)
pub(all) struct MxBlock {
  format : MxFormat
  scale : Ue8m0
  data : Bytes
}

///|
fn mx_elem_emax(fmt : MxFormat) -> Int32 {
  match fmt {
    MxFp8E4M3 => 8
    MxFp8E5M2 => 15
    MxFp6E3M2 => 4
    MxFp6E2M3 => 2
    MxFp4E2M1 => 2
    MxInt8 => 0
  }
}

///|
fn mx_data_bytes(fmt : MxFormat) -> Int32 {
  match fmt {
    MxFp8E4M3 | MxFp8E5M2 | MxInt8 => 32
    MxFp6E3M2 | MxFp6E2M3 => 24
    MxFp4E2M1 => 16
  }
}

///|
fn fp6_e3m2_decode(code : Int32) -> Double {
  let sign = (code >> 5) & 1
  let exp = (code >> 2) & 0x7
  let frac = code & 0x3
  let mag = if exp == 0 {
    frac.to_double() * 0.0625
  } else {
    @moonnum.ldexp_f64(1.0 + frac.to_double() * 0.25, exp - 3)
  }
  if sign == 1 {
    -mag
  } else {
    mag
  }
}

///|
fn fp6_e2m3_decode(code : Int32) -> Double {
  let sign = (code >> 5) & 1
  let exp = (code >> 3) & 0x3
  let frac = code & 0x7
  let mag = if exp == 0 {
    frac.to_double() * 0.125
  } else {
    @moonnum.ldexp_f64(1.0 + frac.to_double() * 0.125, exp - 1)
  }
  if sign == 1 {
    -mag
  } else {
    mag
  }
}

///|
fn fp6_encode(x : Double, e3m2 : Bool) -> Int32 {
  if x.is_nan() {
    return 0
  }
  let sign = if x < 0.0 || (x == 0.0 && x.reinterpret_as_uint64() >> 63 == 1UL) {
    32
  } else {
    0
  }
  let ax = x.abs()
  let max_val = if e3m2 { 28.0 } else { 7.5 }
  if ax >= max_val || x.is_inf() {
    return sign | 31
  }
  let mut best = 0
  let mut best_err = ax
  for c in 1..<32 {
    let val = if e3m2 { fp6_e3m2_decode(c) } else { fp6_e2m3_decode(c) }
    let err = (ax - val).abs()
    if err < best_err || (err == best_err && (c & 1) == 0) {
      best_err = err
      best = c
    }
  }
  sign | best
}

///|
fn pack_fp6_32(codes : Array[Int32]) -> Bytes {
  let out = Array::make(24, b'\x00')
  for g in 0..<8 {
    let c0 = codes[g * 4] & 0x3F
    let c1 = codes[g * 4 + 1] & 0x3F
    let c2 = codes[g * 4 + 2] & 0x3F
    let c3 = codes[g * 4 + 3] & 0x3F
    let w = c0 | (c1 << 6) | (c2 << 12) | (c3 << 18)
    out[g * 3] = (w & 0xFF).to_byte()
    out[g * 3 + 1] = ((w >> 8) & 0xFF).to_byte()
    out[g * 3 + 2] = ((w >> 16) & 0xFF).to_byte()
  }
  Bytes::from_array(out)
}

///|
fn unpack_fp6_32(data : Bytes) -> Array[Int32] {
  let codes = Array::make(32, 0)
  for g in 0..<8 {
    let w = data[g * 3].to_int() |
      (data[g * 3 + 1].to_int() << 8) |
      (data[g * 3 + 2].to_int() << 16)
    codes[g * 4] = w & 0x3F
    codes[g * 4 + 1] = (w >> 6) & 0x3F
    codes[g * 4 + 2] = (w >> 12) & 0x3F
    codes[g * 4 + 3] = (w >> 18) & 0x3F
  }
  codes
}

///|
fn mx_int8_encode(x : Double) -> Byte {
  if x.is_nan() {
    return b'\x00'
  }
  let s = x * 64.0
  let c = if s < -128.0 { -128.0 } else if s > 127.0 { 127.0 } else { s }
  let q = if c >= 0.0 {
    (c + 0.5).floor().to_int()
  } else {
    -(-c + 0.5).floor().to_int()
  }
  (q & 0xFF).to_byte()
}

///|
fn mx_int8_decode(b : Byte) -> Double {
  let u = b.to_int()
  let s = if u >= 128 { u - 256 } else { u }
  s.to_double() / 64.0
}

///|
/// Quantize a 32-element `Float` slice into an OCP MX v1.0 `MxBlock`.
pub fn mx_quantize_f32(
  xs : ArrayView[Float],
  format~ : MxFormat = MxFp8E4M3,
) -> MxBlock raise @moonnum.Refused {
  if xs.length() != 32 {
    raise @moonnum.Refused::Domain(
      reason="OCP MX v1.0 block requires exactly 32 elements",
    )
  }
  let mut max_abs = 0.0
  let mut has_nan = false
  for x in xs {
    let d = x.to_double()
    if d.is_nan() {
      has_nan = true
    }
    let a = d.abs()
    if a > max_abs {
      max_abs = a
    }
  }
  let (scale, inv_scale) = if has_nan || max_abs.is_inf() {
    (Ue8m0::from_bits(0xFFU), 0.0)
  } else if max_abs == 0.0 {
    (Ue8m0::from_bits(0U), 1.0)
  } else {
    let (_, exp_frexp) = @moonnum.frexp_f64(max_abs)
    let raw_e = exp_frexp - 1 - mx_elem_emax(format)
    let se = if raw_e < -127 { -127 } else if raw_e > 127 { 127 } else { raw_e }
    (
      Ue8m0::from_bits((se + 127).reinterpret_as_uint()),
      @moonnum.ldexp_f64(1.0, -se),
    )
  }
  let data = match format {
    MxFp8E4M3 =>
      Bytes::from_array(
        Array::makei(32, fn(i) {
          (F8E4M3::of_f64(xs[i].to_double() * inv_scale).to_bits() & 0xFFU)
          .reinterpret_as_int()
          .to_byte()
        }),
      )
    MxFp8E5M2 =>
      Bytes::from_array(
        Array::makei(32, fn(i) {
          (F8E5M2::of_f64(xs[i].to_double() * inv_scale).to_bits() & 0xFFU)
          .reinterpret_as_int()
          .to_byte()
        }),
      )
    MxFp6E3M2 =>
      pack_fp6_32(
        Array::makei(32, fn(i) {
          fp6_encode(xs[i].to_double() * inv_scale, true)
        }),
      )
    MxFp6E2M3 =>
      pack_fp6_32(
        Array::makei(32, fn(i) {
          fp6_encode(xs[i].to_double() * inv_scale, false)
        }),
      )
    MxFp4E2M1 => {
      let elems = Array::makei(32, fn(i) {
        Fp4E2M1::of_f64(xs[i].to_double() * inv_scale)
      })
      encode_fp4_packed(elems[:])
    }
    MxInt8 =>
      Bytes::from_array(
        Array::makei(32, fn(i) { mx_int8_encode(xs[i].to_double() * inv_scale) }),
      )
  }
  { format, scale, data, }
}

///|
fn mx_decode_unscaled(block : MxBlock) -> Array[Double] raise @moonnum.Refused {
  let expected = mx_data_bytes(block.format)
  if block.data.length() != expected {
    raise @moonnum.Refused::Domain(
      reason="MxBlock data length does not match format payload width",
    )
  }
  match block.format {
    MxFp8E4M3 =>
      Array::makei(32, fn(i) {
        F8E4M3::from_bits(block.data[i].to_uint()).to_f64()
      })
    MxFp8E5M2 =>
      Array::makei(32, fn(i) {
        F8E5M2::from_bits(block.data[i].to_uint()).to_f64()
      })
    MxFp6E3M2 => {
      let cs = unpack_fp6_32(block.data)
      Array::makei(32, fn(i) { fp6_e3m2_decode(cs[i]) })
    }
    MxFp6E2M3 => {
      let cs = unpack_fp6_32(block.data)
      Array::makei(32, fn(i) { fp6_e2m3_decode(cs[i]) })
    }
    MxFp4E2M1 => {
      let elems = decode_fp4_packed(block.data[:], count=32)
      Array::makei(32, fn(i) { elems[i].to_f64() })
    }
    MxInt8 => Array::makei(32, fn(i) { mx_int8_decode(block.data[i]) })
  }
}

///|
/// Dequantize an OCP MX v1.0 `MxBlock` into 32 `Float` values.
pub fn mx_dequantize_f32(
  block : MxBlock,
) -> Array[Float] raise @moonnum.Refused {
  let s = block.scale.to_f64()
  let raw = mx_decode_unscaled(block)
  Array::makei(32, fn(i) { Float::from_double(raw[i] * s) })
}

///|
/// Compute the OCP MX v1.0 block dot product `X_a * X_b * sum(P_a[i] * P_b[i])`.
pub fn mx_dot_f32(a : MxBlock, b : MxBlock) -> Float raise @moonnum.Refused {
  let pa = mx_decode_unscaled(a)
  let pb = mx_decode_unscaled(b)
  let mut acc = 0.0
  for i in 0..<32 {
    acc += pa[i] * pb[i]
  }
  Float::from_double(acc * a.scale.to_f64() * b.scale.to_f64())
}

///|
/// Write `scale` byte followed by payload bytes directly into `dst`, returning bytes written.
pub fn MxBlock::write_into(
  self : MxBlock,
  dst : @slice.MutByteSlice,
) -> Int32 raise @moonnum.Refused {
  let total = 1 + self.data.length()
  if dst.length() < total {
    raise @moonnum.Refused::Domain(
      reason="destination MutByteSlice too small for MxBlock",
    )
  }
  dst.set_at(0, (self.scale.to_bits() & 0xFFU).reinterpret_as_int().to_byte())
  for i in 0..<self.data.length() {
    dst.set_at(1 + i, self.data[i])
  }
  total
}

///|
/// Decode a wire `MxBlock` (`[scale_byte, payload...]`) from `bytes`.
pub fn MxBlock::decode(
  format : MxFormat,
  bytes : BytesView,
) -> MxBlock raise @moonnum.Refused {
  let need = 1 + mx_data_bytes(format)
  if bytes.length() != need {
    raise @moonnum.Refused::Domain(
      reason="MxBlock wire length mismatch for format",
    )
  }
  let scale = Ue8m0::from_bits(bytes[0].to_uint())
  let data = Bytes::from_array(Array::makei(need - 1, fn(i) { bytes[1 + i] }))
  { format, scale, data, }
}
