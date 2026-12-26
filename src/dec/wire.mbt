// IEEE 754-2019 Clause 3.5 Decimal64 (8B) & Decimal128 (16B) DPD (Chen-Ho) and BID wire codecs.

///|
fn dpd_pack(d0 : Int32, d1 : Int32, d2 : Int32) -> UInt32 {
  let (a, b, c, d) = ((d0 >> 3) & 1, (d0 >> 2) & 1, (d0 >> 1) & 1, d0 & 1)
  let (e, f, g, h) = ((d1 >> 3) & 1, (d1 >> 2) & 1, (d1 >> 1) & 1, d1 & 1)
  let (i, j, k, m) = ((d2 >> 3) & 1, (d2 >> 2) & 1, (d2 >> 1) & 1, d2 & 1)
  let (p, q, r, s, t, u, v, w, x, y) = match (a << 2) | (e << 1) | i {
    0 => (b, c, d, f, g, h, 0, j, k, m)
    1 => (b, c, d, f, g, h, 1, 0, 0, m)
    2 => (b, c, d, j, k, h, 1, 0, 1, m)
    4 => (j, k, d, f, g, h, 1, 1, 0, m)
    6 => (j, k, d, 0, 0, h, 1, 1, 1, m)
    5 => (f, g, d, 0, 1, h, 1, 1, 1, m)
    3 => (b, c, d, 1, 0, h, 1, 1, 1, m)
    _ => (0, 0, d, 1, 1, h, 1, 1, 1, m)
  }
  ((p << 9) |
  (q << 8) |
  (r << 7) |
  (s << 6) |
  (t << 5) |
  (u << 4) |
  (v << 3) |
  (w << 2) |
  (x << 1) |
  y).reinterpret_as_uint()
}

///|
fn dpd_unpack(b10 : UInt32) -> (Int32, Int32, Int32) {
  let z = (b10 & 0x3FFU).reinterpret_as_int()
  let (p, q, r, s, t) = (
    (z >> 9) & 1,
    (z >> 8) & 1,
    (z >> 7) & 1,
    (z >> 6) & 1,
    (z >> 5) & 1,
  )
  let (u, v, w, x, y) = (
    (z >> 4) & 1,
    (z >> 3) & 1,
    (z >> 2) & 1,
    (z >> 1) & 1,
    z & 1,
  )
  let pqr = (p << 2) | (q << 1) | r
  let stu = (s << 2) | (t << 1) | u
  let wxy = (w << 2) | (x << 1) | y
  if v == 0 {
    return (pqr, stu, wxy)
  }
  match (w << 1) | x {
    0 => (pqr, stu, 8 | y)
    1 => (pqr, 8 | u, (s << 2) | (t << 1) | y)
    2 => (8 | r, stu, (p << 2) | (q << 1) | y)
    _ =>
      match (s << 1) | t {
        0 => (8 | r, 8 | u, (p << 2) | (q << 1) | y)
        1 => (8 | r, (p << 2) | (q << 1) | u, 8 | y)
        2 => (pqr, 8 | u, 8 | y)
        _ => (8 | r, 8 | u, 8 | y)
      }
  }
}

///|
fn u64_to_be_bytes(v : UInt64) -> Bytes {
  Bytes::from_array(
    Array::makei(8, fn(i) { ((v >> ((7 - i) * 8)) & 0xFFUL).to_int().to_byte() }),
  )
}

///|
fn be_bytes_to_u64(bytes : BytesView, off : Int32) -> UInt64 {
  let mut v = 0UL
  for i in 0..<8 {
    v = (v << 8) | bytes[off + i].to_int().to_uint64()
  }
  v
}

///|
fn u128_to_be_bytes(hi : UInt64, lo : UInt64) -> Bytes {
  let out = Array::make(16, b'\x00')
  for i in 0..<8 {
    out[i] = ((hi >> ((7 - i) * 8)) & 0xFFUL).to_int().to_byte()
    out[8 + i] = ((lo >> ((7 - i) * 8)) & 0xFFUL).to_int().to_byte()
  }
  Bytes::from_array(out)
}

///|
fn coeff_digits_padded(
  coeff : @bigint.BigInt,
  width : Int32,
) -> Array[Int32] raise @moonnum.Refused {
  let s = coeff.to_string()
  if s.length() > width {
    raise @moonnum.Refused::Overflow(
      reason="decimal coefficient exceeds interchange precision",
    )
  }
  let pad = width - s.length()
  Array::makei(width, fn(i) {
    if i < pad {
      0
    } else {
      s[i - pad].to_int() - '0'.to_int()
    }
  })
}

///|
fn digits_to_bigint(digits : Array[Int32]) -> @bigint.BigInt {
  let mut acc = 0N
  for d in digits {
    acc = acc * 10N + @bigint.BigInt::from_int(d)
  }
  acc
}

///|
fn encode_comb_dpd(lead : Int32, biased : Int32, cont_bits : Int32) -> UInt64 {
  let top2 = (biased >> cont_bits) & 3
  let comb = if lead >= 8 {
    0x18 | (top2 << 1) | (lead & 1)
  } else {
    (top2 << 3) | (lead & 7)
  }
  comb.to_uint64()
}

///|
fn special_word(d : Dec) -> UInt64? {
  let sign_bit = if d.sign < 0 { 1UL << 63 } else { 0UL }
  match d.kind {
    @moonnum.Kind::NotANumber => Some(sign_bit | (0x1FUL << 58))
    @moonnum.Kind::PositiveInfinity => Some(0x1EUL << 58)
    @moonnum.Kind::NegativeInfinity => Some((1UL << 63) | (0x1EUL << 58))
    @moonnum.Kind::Finite => None
  }
}

///|
fn decode_special(comb : Int32, sign : Int32) -> Dec? {
  if comb == 0x1E {
    return Some(dec_inf(sign))
  }
  if comb == 0x1F {
    return Some({ sign, coeff: 0N, exp: 0, kind: @moonnum.Kind::NotANumber, })
  }
  None
}

///|
/// Encode `Dec` into IEEE 754-2019 `Decimal64` DPD (8-byte big-endian).
pub fn encode_dpd64(d : Dec) -> Bytes raise @moonnum.Refused {
  match special_word(d) {
    Some(w) => return u64_to_be_bytes(w)
    None => ()
  }
  let biased = d.exp + 398
  if biased < 0 || biased > 767 {
    raise @moonnum.Refused::Overflow(reason="Decimal64 exponent out of range")
  }
  let digs = coeff_digits_padded(d.coeff, 16)
  let sign_bit = if d.sign < 0 { 1UL << 63 } else { 0UL }
  let comb = encode_comb_dpd(digs[0], biased, 8)
  let mut trail = 0UL
  for k in 0..<5 {
    trail = (trail << 10) |
      dpd_pack(digs[1 + k * 3], digs[2 + k * 3], digs[3 + k * 3]).to_uint64()
  }
  u64_to_be_bytes(
    sign_bit | (comb << 58) | ((biased & 0xFF).to_uint64() << 50) | trail,
  )
}

///|
/// Decode IEEE 754-2019 `Decimal64` DPD (8-byte big-endian) into `Dec`.
pub fn decode_dpd64(bytes : BytesView) -> Dec raise @moonnum.Refused {
  if bytes.length() != 8 {
    raise @moonnum.Refused::Domain(reason="Decimal64 requires exactly 8 bytes")
  }
  let w = be_bytes_to_u64(bytes, 0)
  let sign = if w >> 63 == 1UL { -1 } else { 1 }
  let comb = ((w >> 58) & 0x1FUL).to_int()
  match decode_special(comb, sign) {
    Some(sp) => return sp
    None => ()
  }
  let (top2, lead) = if (comb & 0x18) == 0x18 {
    ((comb >> 1) & 3, 8 | (comb & 1))
  } else {
    ((comb >> 3) & 3, comb & 7)
  }
  let biased = (top2 << 8) | ((w >> 50) & 0xFFUL).to_int()
  let digs : Array[Int32] = [lead]
  for k in 0..<5 {
    let (a, b, c) = dpd_unpack(((w >> ((4 - k) * 10)) & 0x3FFUL).to_uint())
    digs.push(a)
    digs.push(b)
    digs.push(c)
  }
  {
    sign,
    coeff: digits_to_bigint(digs),
    exp: biased - 398,
    kind: @moonnum.Kind::Finite,
  }
}

///|
/// Encode `Dec` into IEEE 754-2019 `Decimal128` DPD (16-byte big-endian).
pub fn encode_dpd128(d : Dec) -> Bytes raise @moonnum.Refused {
  match special_word(d) {
    Some(w) => return u128_to_be_bytes(w, 0UL)
    None => ()
  }
  let biased = d.exp + 6176
  if biased < 0 || biased > 12287 {
    raise @moonnum.Refused::Overflow(reason="Decimal128 exponent out of range")
  }
  let digs = coeff_digits_padded(d.coeff, 34)
  let sign_bit = if d.sign < 0 { 1UL << 63 } else { 0UL }
  let comb = encode_comb_dpd(digs[0], biased, 12)
  let mut t_hi = 0UL
  let mut t_lo = 0UL
  for k in 0..<11 {
    let dec = dpd_pack(digs[1 + k * 3], digs[2 + k * 3], digs[3 + k * 3]).to_uint64()
    t_hi = (t_hi << 10) | (t_lo >> 54)
    t_lo = (t_lo << 10) | dec
  }
  let hi = sign_bit |
    (comb << 58) |
    ((biased & 0xFFF).to_uint64() << 46) |
    (t_hi & 0x3FFF_FFFF_FFFFUL)
  u128_to_be_bytes(hi, t_lo)
}

///|
/// Decode IEEE 754-2019 `Decimal128` DPD (16-byte big-endian) into `Dec`.
pub fn decode_dpd128(bytes : BytesView) -> Dec raise @moonnum.Refused {
  if bytes.length() != 16 {
    raise @moonnum.Refused::Domain(
      reason="Decimal128 requires exactly 16 bytes",
    )
  }
  let hi = be_bytes_to_u64(bytes, 0)
  let lo = be_bytes_to_u64(bytes, 8)
  let sign = if hi >> 63 == 1UL { -1 } else { 1 }
  let comb = ((hi >> 58) & 0x1FUL).to_int()
  match decode_special(comb, sign) {
    Some(sp) => return sp
    None => ()
  }
  let (top2, lead) = if (comb & 0x18) == 0x18 {
    ((comb >> 1) & 3, 8 | (comb & 1))
  } else {
    ((comb >> 3) & 3, comb & 7)
  }
  let biased = (top2 << 12) | ((hi >> 46) & 0xFFFUL).to_int()
  let trail = (@bigint.BigInt::from_uint64(hi & 0x3FFF_FFFF_FFFFUL) << 64) |
    @bigint.BigInt::from_uint64(lo)
  let digs : Array[Int32] = [lead]
  for k in 0..<11 {
    let dec = ((trail >> ((10 - k) * 10)) & 0x3FFN)
      .to_int()
      .reinterpret_as_uint()
    let (a, b, c) = dpd_unpack(dec)
    digs.push(a)
    digs.push(b)
    digs.push(c)
  }
  {
    sign,
    coeff: digits_to_bigint(digs),
    exp: biased - 6176,
    kind: @moonnum.Kind::Finite,
  }
}

///|
/// Encode `Dec` into IEEE 754-2019 `Decimal64` BID (8-byte big-endian).
pub fn encode_bid64(d : Dec) -> Bytes raise @moonnum.Refused {
  match special_word(d) {
    Some(w) => return u64_to_be_bytes(w)
    None => ()
  }
  let biased = d.exp + 398
  if biased < 0 || biased > 767 {
    raise @moonnum.Refused::Overflow(reason="Decimal64 exponent out of range")
  }
  if d.coeff > 9999999999999999N {
    raise @moonnum.Refused::Overflow(
      reason="Decimal64 coefficient exceeds 16 digits",
    )
  }
  let sign_bit = if d.sign < 0 { 1UL << 63 } else { 0UL }
  let c = d.coeff.to_int64().reinterpret_as_uint64()
  let e = biased.to_uint64()
  let w = if c <= 0x1F_FFFF_FFFF_FFFFUL {
    sign_bit | (e << 53) | c
  } else {
    sign_bit | (3UL << 61) | (e << 51) | (c & 0x07_FFFF_FFFF_FFFFUL)
  }
  u64_to_be_bytes(w)
}

///|
/// Decode IEEE 754-2019 `Decimal64` BID (8-byte big-endian) into `Dec`.
pub fn decode_bid64(bytes : BytesView) -> Dec raise @moonnum.Refused {
  if bytes.length() != 8 {
    raise @moonnum.Refused::Domain(reason="Decimal64 requires exactly 8 bytes")
  }
  let w = be_bytes_to_u64(bytes, 0)
  let sign = if w >> 63 == 1UL { -1 } else { 1 }
  let comb = ((w >> 58) & 0x1FUL).to_int()
  match decode_special(comb, sign) {
    Some(sp) => return sp
    None => ()
  }
  let (biased, raw_c) = if (comb & 0x18) == 0x18 {
    (
      ((w >> 51) & 0x3FFUL).to_int(),
      0x20_0000_0000_0000UL | (w & 0x07_FFFF_FFFF_FFFFUL),
    )
  } else {
    (((w >> 53) & 0x3FFUL).to_int(), w & 0x1F_FFFF_FFFF_FFFFUL)
  }
  let c_bi = @bigint.BigInt::from_uint64(raw_c)
  let coeff = if c_bi > 9999999999999999N { 0N } else { c_bi }
  { sign, coeff, exp: biased - 398, kind: @moonnum.Kind::Finite, }
}

///|
let bid128_max_coeff : @bigint.BigInt = pow10(34) - 1N

///|
/// Encode `Dec` into IEEE 754-2019 `Decimal128` BID (16-byte big-endian).
pub fn encode_bid128(d : Dec) -> Bytes raise @moonnum.Refused {
  match special_word(d) {
    Some(w) => return u128_to_be_bytes(w, 0UL)
    None => ()
  }
  let biased = d.exp + 6176
  if biased < 0 || biased > 12287 {
    raise @moonnum.Refused::Overflow(reason="Decimal128 exponent out of range")
  }
  if d.coeff > bid128_max_coeff {
    raise @moonnum.Refused::Overflow(
      reason="Decimal128 coefficient exceeds 34 digits",
    )
  }
  let sign_bit = if d.sign < 0 { 1UL << 63 } else { 0UL }
  let lo = (d.coeff & 0xFFFF_FFFF_FFFF_FFFFN).to_int64().reinterpret_as_uint64()
  let c_hi = (d.coeff >> 64).to_int64().reinterpret_as_uint64()
  let e = biased.to_uint64()
  let hi = if c_hi < 1UL << 49 {
    sign_bit | (e << 49) | c_hi
  } else {
    sign_bit | (3UL << 61) | (e << 47) | (c_hi & 0x7FFF_FFFF_FFFFUL)
  }
  u128_to_be_bytes(hi, lo)
}

///|
/// Decode IEEE 754-2019 `Decimal128` BID (16-byte big-endian) into `Dec`.
pub fn decode_bid128(bytes : BytesView) -> Dec raise @moonnum.Refused {
  if bytes.length() != 16 {
    raise @moonnum.Refused::Domain(
      reason="Decimal128 requires exactly 16 bytes",
    )
  }
  let hi = be_bytes_to_u64(bytes, 0)
  let lo = be_bytes_to_u64(bytes, 8)
  let sign = if hi >> 63 == 1UL { -1 } else { 1 }
  let comb = ((hi >> 58) & 0x1FUL).to_int()
  match decode_special(comb, sign) {
    Some(sp) => return sp
    None => ()
  }
  let (biased, c_hi) = if (comb & 0x18) == 0x18 {
    (((hi >> 47) & 0x3FFFUL).to_int(), (1UL << 49) | (hi & 0x7FFF_FFFF_FFFFUL))
  } else {
    (((hi >> 49) & 0x3FFFUL).to_int(), hi & 0x1_FFFF_FFFF_FFFFUL)
  }
  let raw_c = (@bigint.BigInt::from_uint64(c_hi) << 64) |
    @bigint.BigInt::from_uint64(lo)
  let coeff = if raw_c > bid128_max_coeff { 0N } else { raw_c }
  { sign, coeff, exp: biased - 6176, kind: @moonnum.Kind::Finite, }
}
