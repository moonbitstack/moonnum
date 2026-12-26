// Montgomery modular arithmetic (`Mont64`, `MontBig`), primitive roots, and O(N log N) NTT convolution.

///|
/// Standard NTT-friendly prime `998244353 = 119 * 2^23 + 1` (primitive root `3`).
pub let ntt_prime_998244353 : UInt64 = 998244353UL

///|
/// Goldilocks 64-bit NTT prime `2^64 - 2^32 + 1` (primitive root `7`).
pub let ntt_prime_goldilocks : UInt64 = 18446744069414584321UL

///|
/// BabyBear 31-bit NTT prime `15 * 2^27 + 1 = 2013265921` (primitive root `31`).
pub let ntt_prime_babybear : UInt64 = 2013265921UL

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
/// 64-bit Montgomery domain for any odd modulus `M >= 3` with `R = 2^64`.
#derive(Eq)
pub struct Mont64 {
  modulus : UInt64
  n_inv : UInt64
  r2 : UInt64
  one_mont : UInt64
}

///|
pub fn Mont64::new(modulus : UInt64) -> Mont64 raise @moonnum.Refused {
  if modulus < 3UL || (modulus & 1UL) == 0UL {
    raise @moonnum.Refused::Domain(reason="Mont64 requires an odd modulus >= 3")
  }
  // Newton iteration for inv = M^{-1} mod 2^64, then n_inv = -inv mod 2^64.
  let mut inv = 1UL
  for _ in 0..<6 {
    inv = inv * (2UL - modulus * inv)
  }
  let n_inv = 0UL - inv
  let one_mont = (0UL - modulus) % modulus
  let mut r2 = one_mont
  for _ in 0..<64 {
    r2 = if r2 >= modulus - r2 { r2 - (modulus - r2) } else { r2 + r2 }
  }
  { modulus, n_inv, r2, one_mont, }
}

///|
/// Constant-branch Montgomery REDC: `(t_hi * 2^64 + t_lo) * R^{-1} mod M` in `[0, M)`.
pub fn Mont64::redc(self : Mont64, t_hi : UInt64, t_lo : UInt64) -> UInt64 {
  let m = t_lo * self.n_inv
  let (mh, ml) = mul_u64_wide(m, self.modulus)
  let lo = t_lo + ml
  let c1 = if lo < t_lo { 1UL } else { 0UL }
  let hi1 = t_hi + mh
  let c2a = if hi1 < t_hi { 1UL } else { 0UL }
  let hi2 = hi1 + c1
  let c2b = if hi2 < hi1 { 1UL } else { 0UL }
  let ov = c2a + c2b
  if ov != 0UL || hi2 >= self.modulus {
    hi2 - self.modulus
  } else {
    hi2
  }
}

///|
pub fn Mont64::to_mont(self : Mont64, a : UInt64) -> UInt64 {
  let (hi, lo) = mul_u64_wide(a % self.modulus, self.r2)
  self.redc(hi, lo)
}

///|
pub fn Mont64::from_mont(self : Mont64, a : UInt64) -> UInt64 {
  self.redc(0UL, a)
}

///|
pub fn Mont64::add(self : Mont64, a : UInt64, b : UInt64) -> UInt64 {
  let d = self.modulus - b
  if a >= d {
    a - d
  } else {
    a + b
  }
}

///|
pub fn Mont64::sub(self : Mont64, a : UInt64, b : UInt64) -> UInt64 {
  if a >= b {
    a - b
  } else {
    a + (self.modulus - b)
  }
}

///|
pub fn Mont64::mul(self : Mont64, a : UInt64, b : UInt64) -> UInt64 {
  let (hi, lo) = mul_u64_wide(a, b)
  self.redc(hi, lo)
}

///|
pub fn Mont64::pow(self : Mont64, base_mont : UInt64, exp : UInt64) -> UInt64 {
  let mut acc = self.one_mont
  let mut b = base_mont
  let mut e = exp
  while e > 0UL {
    if (e & 1UL) == 1UL {
      acc = self.mul(acc, b)
    }
    b = self.mul(b, b)
    e = e >> 1
  }
  acc
}

///|
pub fn Mont64::inv(
  self : Mont64,
  a_mont : UInt64,
) -> UInt64 raise @moonnum.Refused {
  let std = self.from_mont(a_mont)
  let z = Zp64::new(std, self.modulus).inv()
  self.to_mont(z.val())
}

///|
/// Montgomery's trick: invert `n` standard residues modulo `self.modulus` using
/// a single inversion and `3(n - 1)` Montgomery multiplications.
pub fn Mont64::batch_inv(
  self : Mont64,
  xs : ArrayView[UInt64],
) -> Array[UInt64] raise @moonnum.Refused {
  let n = xs.length()
  if n == 0 {
    return []
  }
  let ms = Array::makei(n, fn(i) { self.to_mont(xs[i]) })
  let pref = Array::make(n, self.one_mont)
  pref[0] = ms[0]
  for i in 1..<n {
    pref[i] = self.mul(pref[i - 1], ms[i])
  }
  let mut acc_inv = self.inv(pref[n - 1])
  let out = Array::make(n, 0UL)
  let mut i = n - 1
  while i > 0 {
    out[i] = self.from_mont(self.mul(acc_inv, pref[i - 1]))
    acc_inv = self.mul(acc_inv, ms[i])
    i -= 1
  }
  out[0] = self.from_mont(acc_inv)
  out
}

///|
/// Arbitrary-precision Montgomery domain for odd `modulus >= 3` with `R = 2^bits`.
#derive(Eq)
pub struct MontBig {
  modulus : @bigint.BigInt
  bits : Int32
  mask : @bigint.BigInt
  n_inv : @bigint.BigInt
  r2 : @bigint.BigInt
  one_mont : @bigint.BigInt
}

///|
pub fn MontBig::new(modulus : @bigint.BigInt) -> MontBig raise @moonnum.Refused {
  if modulus < 3N || (modulus & 1N) == 0N {
    raise @moonnum.Refused::Domain(
      reason="MontBig requires an odd modulus >= 3",
    )
  }
  let bits = modulus.bit_length()
  let r = 1N << bits
  let mask = r - 1N
  let (_, inv_raw, _) = @moonnum.gcd_ext(modulus, r)
  let n_inv = (-inv_raw % r + r) % r
  let one_mont = r % modulus
  let r2 = one_mont * one_mont % modulus
  { modulus, bits, mask, n_inv, r2, one_mont, }
}

///|
pub fn MontBig::redc(self : MontBig, t : @bigint.BigInt) -> @bigint.BigInt {
  let m = ((t & self.mask) * self.n_inv) & self.mask
  let u = (t + m * self.modulus) >> self.bits
  if u >= self.modulus {
    u - self.modulus
  } else {
    u
  }
}

///|
pub fn MontBig::to_mont(self : MontBig, a : @bigint.BigInt) -> @bigint.BigInt {
  let norm = (a % self.modulus + self.modulus) % self.modulus
  self.redc(norm * self.r2)
}

///|
pub fn MontBig::from_mont(self : MontBig, a : @bigint.BigInt) -> @bigint.BigInt {
  self.redc(a)
}

///|
pub fn MontBig::mul(
  self : MontBig,
  a : @bigint.BigInt,
  b : @bigint.BigInt,
) -> @bigint.BigInt {
  self.redc(a * b)
}

///|
pub fn MontBig::pow(
  self : MontBig,
  base_mont : @bigint.BigInt,
  exp : @bigint.BigInt,
) -> @bigint.BigInt {
  let mut acc = self.one_mont
  let mut b = base_mont
  let mut e = exp
  while e > 0N {
    if (e & 1N) == 1N {
      acc = self.mul(acc, b)
    }
    b = self.mul(b, b)
    e = e >> 1
  }
  acc
}

///|
pub fn MontBig::batch_inv(
  self : MontBig,
  xs : ArrayView[@bigint.BigInt],
) -> Array[@bigint.BigInt] raise @moonnum.Refused {
  let n = xs.length()
  if n == 0 {
    return []
  }
  let ms = Array::makei(n, fn(i) { self.to_mont(xs[i]) })
  let pref = Array::make(n, self.one_mont)
  pref[0] = ms[0]
  for i in 1..<n {
    pref[i] = self.mul(pref[i - 1], ms[i])
  }
  let prod_std = self.from_mont(pref[n - 1])
  let (g, inv_raw, _) = @moonnum.gcd_ext(prod_std, self.modulus)
  if g != 1N {
    raise @moonnum.Refused::ZeroDivision
  }
  let mut acc_inv = self.to_mont(inv_raw)
  let out = Array::make(n, 0N)
  let mut i = n - 1
  while i > 0 {
    out[i] = self.from_mont(self.mul(acc_inv, pref[i - 1]))
    acc_inv = self.mul(acc_inv, ms[i])
    i -= 1
  }
  out[0] = self.from_mont(acc_inv)
  out
}
