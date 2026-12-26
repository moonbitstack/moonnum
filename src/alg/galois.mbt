// Binary Galois extension field `GF(2^k)` (`Gf2k`) with `GF(2^8)` lookup acceleration.

///|
/// Precomputed log/antilog lookup tables for `GF(2^8)` (AES `0x11B` and primitive `0x11D`).
priv struct Gf256Table {
  exp : FixedArray[Int32]
  log : FixedArray[Int32]
}

///|
fn build_gf256_table(poly : Int32, gen : Int32) -> Gf256Table {
  let exp = FixedArray::make(512, 0)
  let log = FixedArray::make(256, 0)
  let mut x = 1
  for i in 0..<255 {
    exp[i] = x
    exp[i + 255] = x
    log[x] = i
    // Multiply x by gen (2 or 3) modulo poly in GF(2^8).
    let mut prod = 0
    let mut a = x
    let mut b = gen
    while b > 0 {
      if (b & 1) != 0 {
        prod = prod ^ a
      }
      a = a << 1
      if (a & 0x100) != 0 {
        a = a ^ poly
      }
      b = b >> 1
    }
    x = prod
  }
  { exp, log, }
}

///|
let gf256_aes : Gf256Table = build_gf256_table(0x11B, 3)

///|
let gf256_prim : Gf256Table = build_gf256_table(0x11D, 2)

///|
/// Binary Galois extension field element in `GF(2^k)` (`1 <= k <= 128`) in polynomial basis.
///
/// `poly_hi, poly_lo` store the reduction polynomial with the implicit `x^k` term omitted.
/// `deg == 0` encodes polymorphic neutral `0`/`1` elements for `@alg.Ring`/`@alg.Field`.
pub struct Gf2k {
  val_hi : UInt64
  val_lo : UInt64
  poly_hi : UInt64
  poly_lo : UInt64
  deg : Int32
}

///|
fn gf2k_mask(deg : Int32) -> (UInt64, UInt64) {
  if deg >= 128 {
    (0xFFFF_FFFF_FFFF_FFFFUL, 0xFFFF_FFFF_FFFF_FFFFUL)
  } else if deg >= 64 {
    ((1UL << (deg - 64)) - 1UL, 0xFFFF_FFFF_FFFF_FFFFUL)
  } else {
    (0UL, (1UL << deg) - 1UL)
  }
}

///|
/// Standard irreducible reduction polynomial (low bits without `x^k`) for common degrees.
pub fn gf2k_default_poly(deg : Int32) -> UInt64 raise @moonnum.Refused {
  match deg {
    1 => 1UL
    2 | 3 | 4 | 6 | 7 => 3UL
    5 => 5UL
    8 | 64 => 0x1BUL
    16 => 0x100BUL
    32 => 0x8DUL
    128 => 0x87UL
    _ =>
      raise @moonnum.Refused::Domain(
        reason="specify explicit irreducible polynomial for this GF(2^k) degree",
      )
  }
}

///|
pub fn Gf2k::new(
  val_lo : UInt64,
  deg~ : Int32 = 8,
  val_hi~ : UInt64 = 0UL,
  poly_lo? : UInt64,
  poly_hi~ : UInt64 = 0UL,
) -> Gf2k raise @moonnum.Refused {
  if deg < 1 || deg > 128 {
    raise @moonnum.Refused::Domain(reason="Gf2k degree must be in 1..128")
  }
  let p_lo = match poly_lo {
    Some(p) => p
    None => gf2k_default_poly(deg)
  }
  let (mh, ml) = gf2k_mask(deg)
  {
    val_hi: val_hi & mh,
    val_lo: val_lo & ml,
    poly_hi: poly_hi & mh,
    poly_lo: p_lo & ml,
    deg,
  }
}

///|
pub fn Gf2k::gf256(val : Int32, poly~ : Int32 = 0x11B) -> Gf2k {
  {
    val_hi: 0UL,
    val_lo: (val & 0xFF).to_uint64(),
    poly_hi: 0UL,
    poly_lo: (poly & 0xFF).to_uint64(),
    deg: 8,
  }
}

///|
pub fn Gf2k::gf2_64(val : UInt64) -> Gf2k {
  { val_hi: 0UL, val_lo: val, poly_hi: 0UL, poly_lo: 0x1BUL, deg: 64, }
}

///|
pub fn Gf2k::gf2_128(hi : UInt64, lo : UInt64) -> Gf2k {
  { val_hi: hi, val_lo: lo, poly_hi: 0UL, poly_lo: 0x87UL, deg: 128, }
}

///|
fn Gf2k::adopt(self : Gf2k, other : Gf2k) -> (Gf2k, Gf2k) {
  if self.deg == 0 && other.deg > 0 {
    let a = { ..other, val_hi: self.val_hi, val_lo: self.val_lo, }
    (a, other)
  } else if other.deg == 0 && self.deg > 0 {
    let b = { ..self, val_hi: other.val_hi, val_lo: other.val_lo, }
    (self, b)
  } else {
    (self, other)
  }
}

///|
pub fn Gf2k::is_zero(self : Gf2k) -> Bool {
  self.val_hi == 0UL && self.val_lo == 0UL
}

///|
pub fn Gf2k::add(self : Gf2k, other : Gf2k) -> Gf2k {
  let (a, b) = self.adopt(other)
  { ..a, val_hi: a.val_hi ^ b.val_hi, val_lo: a.val_lo ^ b.val_lo, }
}

///|
pub fn Gf2k::sub(self : Gf2k, other : Gf2k) -> Gf2k {
  self.add(other)
}

///|
pub fn Gf2k::neg(self : Gf2k) -> Gf2k {
  self
}

///|
fn gf2k_shl1_mod(
  hi : UInt64,
  lo : UInt64,
  ph : UInt64,
  pl : UInt64,
  deg : Int32,
) -> (UInt64, UInt64) {
  let top = if deg > 64 {
    (hi >> (deg - 65)) & 1UL
  } else {
    (lo >> (deg - 1)) & 1UL
  }
  let (mh, ml) = gf2k_mask(deg)
  let mut nhi = ((hi << 1) | (lo >> 63)) & mh
  let mut nlo = (lo << 1) & ml
  if top == 1UL {
    nhi = nhi ^ ph
    nlo = nlo ^ pl
  }
  (nhi, nlo)
}

///|
pub fn Gf2k::mul(self : Gf2k, other : Gf2k) -> Gf2k {
  let (a, b) = self.adopt(other)
  if a.is_zero() || b.is_zero() {
    return { ..a, val_hi: 0UL, val_lo: 0UL, }
  }
  if a.deg == 8 && a.poly_hi == 0UL {
    if a.poly_lo == 0x1BUL {
      let s = gf256_aes.log[a.val_lo.to_int()] +
        gf256_aes.log[b.val_lo.to_int()]
      return { ..a, val_lo: gf256_aes.exp[s].to_uint64(), }
    }
    if a.poly_lo == 0x1DUL {
      let s = gf256_prim.log[a.val_lo.to_int()] +
        gf256_prim.log[b.val_lo.to_int()]
      return { ..a, val_lo: gf256_prim.exp[s].to_uint64(), }
    }
  }
  if a.deg == 0 {
    return { ..a, val_lo: a.val_lo & b.val_lo, }
  }
  let mut rhi = 0UL
  let mut rlo = 0UL
  let mut xhi = a.val_hi
  let mut xlo = a.val_lo
  for bit in 0..<a.deg {
    let set = if bit < 64 {
      ((b.val_lo >> bit) & 1UL) == 1UL
    } else {
      ((b.val_hi >> (bit - 64)) & 1UL) == 1UL
    }
    if set {
      rhi = rhi ^ xhi
      rlo = rlo ^ xlo
    }
    let (nh, nl) = gf2k_shl1_mod(xhi, xlo, a.poly_hi, a.poly_lo, a.deg)
    xhi = nh
    xlo = nl
  }
  { ..a, val_hi: rhi, val_lo: rlo, }
}

///|
/// Frobenius endomorphism `x -> x^(2^k)` in `GF(2^deg)`.
pub fn Gf2k::frobenius(self : Gf2k, k~ : Int32 = 1) -> Gf2k {
  let mut acc = self
  for _ in 0..<k {
    acc = acc.mul(acc)
  }
  acc
}

///|
pub fn Gf2k::pow_bigint(self : Gf2k, exp : @bigint.BigInt) -> Gf2k {
  let mut acc = { ..self, val_hi: 0UL, val_lo: 1UL, }
  let mut b = self
  let mut e = exp
  while e > 0N {
    if (e & 1N) == 1N {
      acc = acc.mul(b)
    }
    b = b.mul(b)
    e = e >> 1
  }
  acc
}

///|
/// Multiplicative inverse in `GF(2^k)` via lookup table (`GF(2^8)`) or Fermat `x^(2^k - 2)`.
pub fn Gf2k::inv(self : Gf2k) -> Gf2k raise @moonnum.Refused {
  if self.is_zero() {
    raise @moonnum.Refused::ZeroDivision
  }
  if self.deg == 0 {
    return self
  }
  if self.deg == 8 && self.poly_hi == 0UL {
    if self.poly_lo == 0x1BUL {
      return {
        ..self,
        val_lo: gf256_aes.exp[255 - gf256_aes.log[self.val_lo.to_int()]].to_uint64(),
      }
    }
    if self.poly_lo == 0x1DUL {
      return {
        ..self,
        val_lo: gf256_prim.exp[255 - gf256_prim.log[self.val_lo.to_int()]].to_uint64(),
      }
    }
  }
  // x^(2^k - 2) = prod_{i=1}^{k-1} x^(2^i)
  let mut sq = self.mul(self)
  let mut acc = sq
  for _ in 2..<self.deg {
    sq = sq.mul(sq)
    acc = acc.mul(sq)
  }
  acc
}

///|
pub fn Gf2k::div(self : Gf2k, other : Gf2k) -> Gf2k raise @moonnum.Refused {
  let (a, b) = self.adopt(other)
  a.mul(b.inv())
}

///|
/// Minimal polynomial of `self` over `GF(2)` as ascending `0`/`1` coefficients.
pub fn Gf2k::minimal_poly(self : Gf2k) -> Array[Int32] {
  let zero_e = { ..self, val_hi: 0UL, val_lo: 0UL, }
  let one_e = { ..self, val_hi: 0UL, val_lo: 1UL, }
  let mut poly : Array[Gf2k] = [one_e]
  let mut cur = self
  for _ in 0..<self.deg {
    let next = Array::make(poly.length() + 1, zero_e)
    for i in 0..<poly.length() {
      next[i] = next[i].add(poly[i].mul(cur))
      next[i + 1] = next[i + 1].add(poly[i])
    }
    poly = next
    cur = cur.mul(cur)
    if cur == self {
      break
    }
  }
  Array::makei(poly.length(), fn(i) { if poly[i].is_zero() { 0 } else { 1 } })
}
