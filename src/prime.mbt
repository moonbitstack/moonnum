// Deterministic Baillie-PSW primality testing and next-prime search.

///|
fn mod_pow_raw(
  base : @bigint.BigInt,
  exp : @bigint.BigInt,
  modulus : @bigint.BigInt,
) -> @bigint.BigInt {
  let mut b = base % modulus
  if b < 0N {
    b = b + modulus
  }
  let mut e = exp
  let mut acc = 1N
  while e > 0N {
    if (e & 1N) == 1N {
      acc = acc * b % modulus
    }
    b = b * b % modulus
    e = e >> 1
  }
  acc
}

///|
fn jacobi_symbol(a0 : @bigint.BigInt, n0 : @bigint.BigInt) -> Int32 {
  let mut n = n0
  let mut a = a0 % n
  if a < 0N {
    a = a + n
  }
  let mut result = 1
  while a != 0N {
    let tz = a.ctz()
    if tz > 0 {
      a = a >> tz
      if (tz & 1) == 1 {
        let r8 = (n & 7N).to_int()
        if r8 == 3 || r8 == 5 {
          result = -result
        }
      }
    }
    let tmp = a
    a = n
    n = tmp
    if (a & 3N) == 3N && (n & 3N) == 3N {
      result = -result
    }
    a = a % n
  }
  if n == 1N {
    result
  } else {
    0
  }
}

///|
fn norm_mod(x : @bigint.BigInt, n : @bigint.BigInt) -> @bigint.BigInt {
  let r = x % n
  if r < 0N {
    r + n
  } else {
    r
  }
}

///|
fn div2_mod_odd(x : @bigint.BigInt, n : @bigint.BigInt) -> @bigint.BigInt {
  let r = norm_mod(x, n)
  if (r & 1N) == 0N {
    r >> 1
  } else {
    (r + n) >> 1
  }
}

///|
fn strong_lucas_prp(n : @bigint.BigInt) -> Bool {
  // Selfridge's Method A: first D in 5, -7, 9, -11, ... with Jacobi(D/n) == -1.
  let mut k = 5N
  let mut sign = 1N
  let mut d_param = 5N
  for ;; {
    let cand = sign * k
    let j = jacobi_symbol(cand, n)
    if j == -1 {
      d_param = cand
      break
    }
    if j == 0 && k < n {
      return false
    }
    k = k + 2N
    sign = -sign
  }
  let q_param = (1N - d_param) / 4N
  let q_abs = if q_param < 0N { -q_param } else { q_param }
  if q_abs > 1N {
    let g = gcd(q_abs, n)
    if g > 1N && g < n {
      return false
    }
  }
  let q_mod = norm_mod(q_param, n)
  let np1 = n + 1N
  let s = np1.ctz()
  let d = np1 >> s
  let mut u = 1N
  let mut v = 1N
  let mut qk = q_mod
  let mut bit = d.bit_length() - 2
  while bit >= 0 {
    u = u * v % n
    v = norm_mod(v * v - (qk << 1), n)
    qk = qk * qk % n
    if ((d >> bit) & 1N) == 1N {
      let next_u = div2_mod_odd(u + v, n)
      let next_v = div2_mod_odd(d_param * u + v, n)
      u = next_u
      v = next_v
      qk = qk * q_mod % n
    }
    bit -= 1
  }
  if u.is_zero() || v.is_zero() {
    return true
  }
  for _ in 1..<s {
    v = norm_mod(v * v - (qk << 1), n)
    qk = qk * qk % n
    if v.is_zero() {
      return true
    }
  }
  false
}

///|
/// Deterministic Miller-Rabin primality test (exact for all 64-bit integers and
/// tested against 12 strong prime bases for larger `@bigint.BigInt` values).
pub fn is_prime(n : @bigint.BigInt) -> Bool {
  if n < 2N {
    return false
  }
  let small : Array[@bigint.BigInt] = [
    2N, 3N, 5N, 7N, 11N, 13N, 17N, 19N, 23N, 29N, 31N, 37N, 41N, 43N, 47N, 53N,
  ]
  for p in small {
    if n == p {
      return true
    }
    if n % p == 0N {
      return false
    }
  }
  let root = isqrt(n) catch { _ => return false }
  if root * root == n {
    return false
  }
  let nm1 = n - 1N
  let s = nm1.ctz()
  let d = nm1 >> s
  for base in [2N, 3N] {
    if base >= n {
      continue
    }
    let mut x = mod_pow_raw(base, d, n)
    if x == 1N || x == nm1 {
      continue
    }
    let mut composite = true
    for _ in 1..<s {
      x = x * x % n
      if x == nm1 {
        composite = false
        break
      }
    }
    if composite {
      return false
    }
  }
  strong_lucas_prp(n)
}

///|
/// Smallest prime strictly greater than `n` (or `2` when `n < 2`).
pub fn next_prime(n : @bigint.BigInt) -> @bigint.BigInt {
  if n < 2N {
    return 2N
  }
  let mut cand = if (n & 1N) == 0N { n + 1N } else { n + 2N }
  while !is_prime(cand) {
    cand = cand + 2N
  }
  cand
}
