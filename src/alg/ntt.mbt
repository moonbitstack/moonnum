// Primitive root discovery and O(N log N) Montgomery Number Theoretic Transform (NTT).

///|
fn prime_factors_u64(n0 : UInt64) -> Array[UInt64] {
  let factors : Array[UInt64] = []
  let mut n = n0
  if (n & 1UL) == 0UL {
    factors.push(2UL)
    while (n & 1UL) == 0UL {
      n = n >> 1
    }
  }
  let mut d = 3UL
  while d <= 1000000UL && d * d <= n {
    if n % d == 0UL {
      factors.push(d)
      while n % d == 0UL {
        n = n / d
      }
    }
    d += 2UL
  }
  if n > 1UL {
    let n_bi = @bigint.BigInt::from_uint64(n)
    if @moonnum.is_prime(n_bi) {
      factors.push(n)
    } else {
      let stack : Array[UInt64] = [n]
      while stack.length() > 0 {
        let cur = stack.pop().unwrap()
        if cur <= 1UL {
          continue
        }
        if @moonnum.is_prime(@bigint.BigInt::from_uint64(cur)) {
          if !factors.contains(cur) {
            factors.push(cur)
          }
          continue
        }
        let mont = Mont64::new(cur) catch { _ => continue }
        let mut c = 1UL
        let mut found = 0UL
        while found == 0UL {
          let mut x = mont.to_mont(2UL)
          let mut y = x
          let cm = mont.to_mont(c)
          let mut g = 1UL
          while g == 1UL {
            x = mont.add(mont.mul(x, x), cm)
            y = mont.add(mont.mul(y, y), cm)
            y = mont.add(mont.mul(y, y), cm)
            let dx = mont.from_mont(mont.sub(x, y))
            let g_bi = @moonnum.gcd(
              @bigint.BigInt::from_uint64(dx),
              @bigint.BigInt::from_uint64(cur),
            )
            g = g_bi.to_int64().reinterpret_as_uint64()
          }
          if g != cur {
            found = g
          } else {
            c += 1UL
          }
        }
        stack.push(found)
        stack.push(cur / found)
      }
    }
  }
  factors
}

///|
/// Smallest primitive root modulo prime `p` (`p >= 2`).
pub fn primitive_root(p : UInt64) -> UInt64 raise @moonnum.Refused {
  if p == 2UL {
    return 1UL
  }
  if p == ntt_prime_998244353 {
    return 3UL
  }
  if p == ntt_prime_goldilocks {
    return 7UL
  }
  if p == ntt_prime_babybear {
    return 31UL
  }
  if p < 2UL || !@moonnum.is_prime(@bigint.BigInt::from_uint64(p)) {
    raise @moonnum.Refused::Domain(
      reason="primitive_root requires a prime modulus",
    )
  }
  let phi = p - 1UL
  let factors = prime_factors_u64(phi)
  let mont = Mont64::new(p)
  let mut g = 2UL
  while g < p {
    let gm = mont.to_mont(g)
    let mut ok = true
    for q in factors {
      if mont.pow(gm, phi / q) == mont.one_mont {
        ok = false
        break
      }
    }
    if ok {
      return g
    }
    g += 1UL
  }
  raise @moonnum.Refused::Domain(reason="no primitive root found")
}

///|
fn ntt_inplace(
  a : Array[UInt64],
  mont : Mont64,
  root_mont : UInt64,
  invert : Bool,
) -> Unit raise @moonnum.Refused {
  let n = a.length()
  let mut j = 0
  for i in 1..<n {
    let mut bit = n >> 1
    while (j & bit) != 0 {
      j = j ^ bit
      bit = bit >> 1
    }
    j = j ^ bit
    if i < j {
      let tmp = a[i]
      a[i] = a[j]
      a[j] = tmp
    }
  }
  let mut len = 2
  while len <= n {
    let step_exp = (mont.modulus - 1UL) / len.to_uint64()
    let mut wlen = mont.pow(root_mont, step_exp)
    if invert {
      wlen = mont.inv(wlen)
    }
    let half = len >> 1
    let mut i = 0
    while i < n {
      let mut w = mont.one_mont
      for k in 0..<half {
        let u = a[i + k]
        let v = mont.mul(a[i + k + half], w)
        a[i + k] = mont.add(u, v)
        a[i + k + half] = mont.sub(u, v)
        w = mont.mul(w, wlen)
      }
      i += len
    }
    len = len << 1
  }
  if invert {
    let n_inv = mont.inv(mont.to_mont(n.to_uint64()))
    for i in 0..<n {
      a[i] = mont.mul(a[i], n_inv)
    }
  }
}

///|
/// Exact `O(N log N)` modular polynomial convolution via radix-2 Montgomery NTT.
pub fn ntt_convolve(
  a : ArrayView[UInt64],
  b : ArrayView[UInt64],
  modulus~ : UInt64 = ntt_prime_998244353,
) -> Array[UInt64] raise @moonnum.Refused {
  if a.is_empty() || b.is_empty() {
    return []
  }
  let out_len = a.length() + b.length() - 1
  let mut n = 1
  while n < out_len {
    n = n << 1
  }
  if (modulus - 1UL) % n.to_uint64() != 0UL {
    raise @moonnum.Refused::Domain(
      reason="NTT modulus does not support required power-of-two root of unity",
    )
  }
  let mont = Mont64::new(modulus)
  let root = mont.to_mont(primitive_root(modulus))
  let fa = Array::make(n, 0UL)
  let fb = Array::make(n, 0UL)
  for i in 0..<a.length() {
    fa[i] = mont.to_mont(a[i])
  }
  for i in 0..<b.length() {
    fb[i] = mont.to_mont(b[i])
  }
  ntt_inplace(fa, mont, root, false)
  ntt_inplace(fb, mont, root, false)
  for i in 0..<n {
    fa[i] = mont.mul(fa[i], fb[i])
  }
  ntt_inplace(fa, mont, root, true)
  Array::makei(out_len, fn(i) { mont.from_mont(fa[i]) })
}

///|
/// Fast `O(N log N)` NTT multiplication for `Poly[Zp64]` over an NTT-friendly prime.
pub fn Poly::mul_ntt(
  self : Poly[Zp64],
  other : Poly[Zp64],
) -> Poly[Zp64] raise @moonnum.Refused {
  if self.coeffs.is_empty() || other.coeffs.is_empty() {
    return { coeffs: [], }
  }
  let modulus = self.coeffs[0].modulus()
  for c in self.coeffs {
    if c.modulus() != modulus {
      raise @moonnum.Refused::Domain(reason="Poly::mul_ntt modulus mismatch")
    }
  }
  for c in other.coeffs {
    if c.modulus() != modulus {
      raise @moonnum.Refused::Domain(reason="Poly::mul_ntt modulus mismatch")
    }
  }
  let a = Array::makei(self.coeffs.length(), fn(i) { self.coeffs[i].val() })
  let b = Array::makei(other.coeffs.length(), fn(i) { other.coeffs[i].val() })
  let conv = ntt_convolve(a[:], b[:], modulus~)
  let mut end = conv.length()
  while end > 0 && conv[end - 1] == 0UL {
    end -= 1
  }
  let out : Array[Zp64] = []
  for i in 0..<end {
    out.push(Zp64::new(conv[i], modulus))
  }
  { coeffs: out, }
}
