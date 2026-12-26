// Number theory, primality (Baillie-PSW), Binary GCD, CRT, roots, and combinatorics.

///|
/// The greatest common divisor, always non-negative.
pub fn gcd(a : @bigint.BigInt, b : @bigint.BigInt) -> @bigint.BigInt {
  let mut u = if a < 0N { -a } else { a }
  let mut v = if b < 0N { -b } else { b }
  if u.is_zero() {
    return v
  }
  if v.is_zero() {
    return u
  }
  let zu = u.ctz()
  let zv = v.ctz()
  let shift = if zu < zv { zu } else { zv }
  u = u >> zu
  v = v >> zv
  while true {
    if u > v {
      let t = u
      u = v
      v = t
    }
    if v.bit_length() - u.bit_length() > 32 {
      v = v % u
    } else {
      v = v - u
    }
    if v.is_zero() {
      return u << shift
    }
    v = v >> v.ctz()
  }
  u << shift
}

///|
/// The least common multiple, always non-negative; zero when either side is.
pub fn lcm(a : @bigint.BigInt, b : @bigint.BigInt) -> @bigint.BigInt {
  if a == 0N || b == 0N {
    return 0N
  }
  let aa = if a < 0N { -a } else { a }
  let bb = if b < 0N { -b } else { b }
  aa / gcd(aa, bb) * bb
}

///|
/// The gcd and the two coefficients that spell it: `(g, x, y)` with
/// `a * x + b * y == g` and `g` non-negative.
///
/// This is the extended Euclidean algorithm, the same walk `inverse_mod` makes
/// with only one column kept. Both zero gives `(0, 1, 0)`, the coefficient pair
/// that satisfies the identity for the only case with no gcd to speak of.
pub fn gcd_ext(
  a : @bigint.BigInt,
  b : @bigint.BigInt,
) -> (@bigint.BigInt, @bigint.BigInt, @bigint.BigInt) {
  let mut old_r = if a < 0N { -a } else { a }
  let mut r = if b < 0N { -b } else { b }
  let mut old_s = 1N
  let mut s = 0N
  let mut old_t = 0N
  let mut t = 1N
  while r != 0N {
    let q = old_r / r
    let next_r = old_r - q * r
    old_r = r
    r = next_r
    let next_s = old_s - q * s
    old_s = s
    s = next_s
    let next_t = old_t - q * t
    old_t = t
    t = next_t
  }
  let x = if a < 0N { -old_s } else { old_s }
  let y = if b < 0N { -old_t } else { old_t }
  (old_r, x, y)
}

///|
/// Chinese Remainder Theorem: solve `x ≡ remainders[i] (mod moduli[i])` for all `i`.
///
/// Supports both pairwise coprime and compatible non-coprime moduli, returning
/// `(x, M)` where `M = lcm(moduli)` and `0 <= x < M`. Raises `Domain` on empty
/// inputs, length mismatch, non-positive moduli, or inconsistent congruences.
pub fn crt(
  remainders : ArrayView[@bigint.BigInt],
  moduli : ArrayView[@bigint.BigInt],
) -> (@bigint.BigInt, @bigint.BigInt) raise Refused {
  if remainders.length() != moduli.length() || remainders.is_empty() {
    raise Domain(
      reason="crt() requires non-empty remainder and modulus slices of equal length",
    )
  }
  let mut r = 0N
  let mut m = 1N
  for i in 0..<remainders.length() {
    let mi = moduli[i]
    if mi <= 0N {
      raise Domain(reason="crt() moduli must be positive")
    }
    let ri = floor_mod(remainders[i], mi)
    let (g, s, _) = gcd_ext(m, mi)
    let diff = ri - r
    if diff % g != 0N {
      raise Domain(reason="crt() congruences are inconsistent")
    }
    let mi_g = mi / g
    let k = floor_mod(diff / g * s, mi_g)
    let next_m = m * mi_g
    r = floor_mod(r + m * k, next_m)
    m = next_m
  }
  (r, m)
}

///|
/// `math.isqrt(n)`: the floor of the square root.
pub fn isqrt(n : @bigint.BigInt) -> @bigint.BigInt raise Refused {
  if n < 0N {
    raise Domain(reason="isqrt() of a negative number")
  }
  if n < 2N {
    return n
  }
  let mut x = 1N << ((n.bit_length() + 1) / 2)
  while true {
    let y = (x + n / x) >> 1
    if y >= x {
      break
    }
    x = y
  }
  x
}

///|
/// Exact integer square root and remainder `(r, rem)` such that
/// `r^2 + rem == n` and `0 <= rem < 2r + 1`.
pub fn isqrt_rem(
  n : @bigint.BigInt,
) -> (@bigint.BigInt, @bigint.BigInt) raise Refused {
  let r = isqrt(n)
  (r, n - r * r)
}

///|
/// Exact integer `k`-th root truncated toward zero (`r^k <= n < (r+1)^k` for
/// `n >= 0`; odd roots of negative integers return `-iroot(-n, k)`).
pub fn iroot(n : @bigint.BigInt, k : Int32) -> @bigint.BigInt raise Refused {
  if k <= 0 {
    raise Domain(reason="root degree must be positive")
  }
  if n < 0N {
    if k % 2 == 0 {
      raise Domain(reason="even root of negative integer is undefined")
    }
    return -iroot(-n, k)
  }
  if n == 0N || n == 1N || k == 1 {
    return n
  }
  if k == 2 {
    return isqrt(n)
  }
  let kb = @bigint.BigInt::from_int(k)
  let km1 = @bigint.BigInt::from_int(k - 1)
  let shift = (n.bit_length() + k - 1) / k
  let mut x = 1N << shift
  for ;; {
    let xp = x.pow(km1)
    let next = (km1 * x + n / xp) / kb
    if next >= x {
      return x
    }
    x = next
  }
}

///|
/// `math.factorial(n)`.
pub fn factorial(n : @bigint.BigInt) -> @bigint.BigInt raise Refused {
  if n < 0N {
    raise Domain(reason="factorial() of a negative number")
  }
  product_range(2N, n)
}

///|
fn product_range(lo : @bigint.BigInt, hi : @bigint.BigInt) -> @bigint.BigInt {
  if lo > hi {
    return 1N
  }
  if hi - lo <= 8N {
    let mut product = 1N
    let mut i = lo
    while i <= hi {
      product = product * i
      i += 1N
    }
    return product
  }
  let middle = (lo + hi) >> 1
  product_range(lo, middle) * product_range(middle + 1N, hi)
}

///|
/// `math.comb(n, k)`: the number of ways to choose `k` from `n` without
/// repetition.
pub fn comb(
  n : @bigint.BigInt,
  k : @bigint.BigInt,
) -> @bigint.BigInt raise Refused {
  if n < 0N || k < 0N {
    raise Domain(reason="comb() requires non-negative arguments")
  }
  if k > n {
    return 0N
  }
  let smaller = if k > n - k { n - k } else { k }
  let mut result = 1N
  let mut i = 1N
  while i <= smaller {
    result = result * (n - smaller + i) / i
    i += 1N
  }
  result
}

///|
/// `math.perm(n, k)`: the number of ways to choose `k` from `n` in order.
pub fn perm(
  n : @bigint.BigInt,
  k : @bigint.BigInt,
) -> @bigint.BigInt raise Refused {
  if n < 0N || k < 0N {
    raise Domain(reason="perm() requires non-negative arguments")
  }
  if k > n {
    return 0N
  }
  let mut result = 1N
  let mut i = n - k + 1N
  while i <= n {
    result = result * i
    i += 1N
  }
  result
}
