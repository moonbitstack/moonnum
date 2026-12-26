// Prime Galois extension fields `GF(p^k)` (`Gfpk`) and Berlekamp-Massey over any `@alg.Field`.

///|
/// Prime Galois extension field element in `GF(p^k) = F_p[t] / (mod_poly)`.
///
/// `mod_poly` is a monic irreducible polynomial over `F_p` in ascending degree.
pub struct Gfpk {
  coeffs : Array[UInt64]
  mod_poly : Array[UInt64]
  p : UInt64
}

///|
fn fp_add(a : UInt64, b : UInt64, p : UInt64) -> UInt64 {
  let d = p - b
  if a >= d {
    a - d
  } else {
    a + b
  }
}

///|
fn fp_sub(a : UInt64, b : UInt64, p : UInt64) -> UInt64 {
  if a >= b {
    a - b
  } else {
    a + (p - b)
  }
}

///|
fn fp_mul(a : UInt64, b : UInt64, p : UInt64) -> UInt64 {
  let z1 = Zp64::new(a, p) catch { _ => return 0UL }
  let z2 = Zp64::new(b, p) catch { _ => return 0UL }
  (z1.mul(z2) catch { _ => return 0UL }).val()
}

///|
fn fp_inv(a : UInt64, p : UInt64) -> UInt64 raise @moonnum.Refused {
  Zp64::new(a, p).inv().val()
}

///|
fn fp_poly_trim(cs : Array[UInt64]) -> Array[UInt64] {
  let out = cs.copy()
  while out.length() > 0 && out[out.length() - 1] == 0UL {
    let _ = out.pop()
  }
  out
}

///|
fn fp_poly_rem(
  a : Array[UInt64],
  b : Array[UInt64],
  p : UInt64,
) -> Array[UInt64] {
  let rem = a.copy()
  let db = b.length() - 1
  if db < 0 || rem.length() < b.length() {
    return fp_poly_trim(rem)
  }
  let lc_inv = fp_inv(b[db], p) catch { _ => 1UL }
  let mut k = rem.length() - 1
  while k >= db {
    if rem[k] != 0UL {
      let factor = fp_mul(rem[k], lc_inv, p)
      let shift = k - db
      for j in 0..<=db {
        rem[shift + j] = fp_sub(rem[shift + j], fp_mul(factor, b[j], p), p)
      }
    }
    k -= 1
  }
  fp_poly_trim(rem)
}

///|
pub fn Gfpk::new(
  coeffs : Array[UInt64],
  p~ : UInt64,
  mod_poly~ : Array[UInt64],
) -> Gfpk raise @moonnum.Refused {
  if p < 2UL || mod_poly.length() < 2 {
    raise @moonnum.Refused::Domain(
      reason="Gfpk requires prime p >= 2 and deg(mod_poly) >= 1",
    )
  }
  let norm_mod = Array::makei(mod_poly.length(), fn(i) { mod_poly[i] % p })
  let norm_c = Array::makei(coeffs.length(), fn(i) { coeffs[i] % p })
  { coeffs: fp_poly_rem(norm_c, norm_mod, p), mod_poly: norm_mod, p, }
}

///|
fn Gfpk::adopt(self : Gfpk, other : Gfpk) -> (Gfpk, Gfpk) {
  if self.p == 0UL && other.p > 0UL {
    ({ ..other, coeffs: self.coeffs.copy(), }, other)
  } else if other.p == 0UL && self.p > 0UL {
    (self, { ..self, coeffs: other.coeffs.copy(), })
  } else {
    (self, other)
  }
}

///|
pub fn Gfpk::add(self : Gfpk, other : Gfpk) -> Gfpk {
  let (a, b) = self.adopt(other)
  if a.p == 0UL {
    return a
  }
  let len = if a.coeffs.length() > b.coeffs.length() {
    a.coeffs.length()
  } else {
    b.coeffs.length()
  }
  let out = Array::makei(len, fn(i) {
    let x = if i < a.coeffs.length() { a.coeffs[i] } else { 0UL }
    let y = if i < b.coeffs.length() { b.coeffs[i] } else { 0UL }
    fp_add(x, y, a.p)
  })
  { ..a, coeffs: fp_poly_trim(out), }
}

///|
pub fn Gfpk::neg(self : Gfpk) -> Gfpk {
  if self.p == 0UL {
    return self
  }
  {
    ..self,
    coeffs: Array::makei(self.coeffs.length(), fn(i) {
      fp_sub(0UL, self.coeffs[i], self.p)
    }),
  }
}

///|
pub fn Gfpk::sub(self : Gfpk, other : Gfpk) -> Gfpk {
  self.add(other.neg())
}

///|
pub fn Gfpk::mul(self : Gfpk, other : Gfpk) -> Gfpk {
  let (a, b) = self.adopt(other)
  if a.coeffs.is_empty() || b.coeffs.is_empty() {
    return { ..a, coeffs: [], }
  }
  if a.p == 0UL {
    return a
  }
  let out = Array::make(a.coeffs.length() + b.coeffs.length() - 1, 0UL)
  for i in 0..<a.coeffs.length() {
    for j in 0..<b.coeffs.length() {
      out[i + j] = fp_add(
        out[i + j],
        fp_mul(a.coeffs[i], b.coeffs[j], a.p),
        a.p,
      )
    }
  }
  { ..a, coeffs: fp_poly_rem(out, a.mod_poly, a.p), }
}

///|
pub fn Gfpk::pow_bigint(self : Gfpk, exp : @bigint.BigInt) -> Gfpk {
  let mut acc = { ..self, coeffs: [1UL], }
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
/// Multiplicative inverse in `GF(p^k)` via `x^(p^k - 2)` (Fermat in extension field).
pub fn Gfpk::inv(self : Gfpk) -> Gfpk raise @moonnum.Refused {
  if self.coeffs.is_empty() {
    raise @moonnum.Refused::ZeroDivision
  }
  if self.p == 0UL {
    return self
  }
  let deg = self.mod_poly.length() - 1
  let order = @bigint.BigInt::from_uint64(self.p).pow(
    @bigint.BigInt::from_int(deg),
  )
  self.pow_bigint(order - 2N)
}

///|
pub fn Gfpk::div(self : Gfpk, other : Gfpk) -> Gfpk raise @moonnum.Refused {
  let (a, b) = self.adopt(other)
  a.mul(b.inv())
}

///|
pub impl Eq for Gfpk with fn equal(self, other) {
  let (a, b) = self.adopt(other)
  a.p == b.p && a.coeffs == b.coeffs && a.mod_poly == b.mod_poly
}

///|
pub impl Add for Gfpk with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for Gfpk with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl Mul for Gfpk with fn mul(self, other) {
  self.mul(other)
}

///|
pub impl Neg for Gfpk with fn neg(self) {
  self.neg()
}

///|
pub impl Semiring for Gfpk with fn zero() {
  { coeffs: [], mod_poly: [], p: 0UL, }
}

///|
pub impl Semiring for Gfpk with fn one() {
  { coeffs: [1UL], mod_poly: [], p: 0UL, }
}

///|
pub impl Semiring for Gfpk with fn sr_add(self, other) {
  self.add(other)
}

///|
pub impl Semiring for Gfpk with fn sr_mul(self, other) {
  self.mul(other)
}

///|
pub impl Ring for Gfpk with fn zero() {
  { coeffs: [], mod_poly: [], p: 0UL, }
}

///|
pub impl Ring for Gfpk with fn one() {
  { coeffs: [1UL], mod_poly: [], p: 0UL, }
}

///|
pub impl Ring for Gfpk with fn r_add(self, other) {
  self.add(other)
}

///|
pub impl Ring for Gfpk with fn r_sub(self, other) {
  self.sub(other)
}

///|
pub impl Ring for Gfpk with fn r_mul(self, other) {
  self.mul(other)
}

///|
pub impl Ring for Gfpk with fn r_neg(self) {
  self.neg()
}

///|
pub impl Field for Gfpk with fn f_div(self, other) {
  self.div(other)
}

///|
/// Berlekamp-Massey algorithm over any `@alg.Field`: shortest LFSR connection
/// polynomial `[1, c_1, ..., c_L]` annihilating `seq`.
pub fn[T : Field + Eq] berlekamp_massey(
  seq : ArrayView[T],
) -> Array[T] raise @moonnum.Refused {
  let zero : T = Ring::zero()
  let one : T = Ring::one()
  let c : Array[T] = [one]
  let mut b : Array[T] = [one]
  let mut l = 0
  let mut m = 1
  let mut b_disc = one
  for n in 0..<seq.length() {
    let mut d = seq[n]
    for i in 1..<=l {
      d = Ring::r_add(d, Ring::r_mul(c[i], seq[n - i]))
    }
    if d == zero {
      m += 1
    } else {
      let t = c.copy()
      let coef = Field::f_div(d, b_disc)
      while c.length() < b.length() + m {
        c.push(zero)
      }
      for i in 0..<b.length() {
        c[i + m] = Ring::r_sub(c[i + m], Ring::r_mul(coef, b[i]))
      }
      if 2 * l <= n {
        l = n + 1 - l
        b = t
        b_disc = d
        m = 1
      } else {
        m += 1
      }
    }
  }
  c
}
