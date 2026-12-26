// Sturm root counting and Descartes/VCA (Vincent-Collins-Akritas) real-root isolation.

///|
fn sturm_chain(
  sf : Poly[@moonnum.Fraction],
) -> Array[Poly[@moonnum.Fraction]] raise @moonnum.Refused {
  let chain : Array[Poly[@moonnum.Fraction]] = [sf]
  if sf.degree() <= 0 {
    return chain
  }
  chain.push(sf.deriv())
  while chain[chain.length() - 1].degree() > 0 {
    let n = chain.length()
    let (_, rem) = chain[n - 2].div_rem(chain[n - 1])
    if rem.coeffs.length() == 0 {
      break
    }
    chain.push(Ring::r_neg(rem))
  }
  chain
}

///|
fn sign_variations(
  chain : Array[Poly[@moonnum.Fraction]],
  x : @moonnum.Fraction,
) -> Int32 {
  let zero = @moonnum.Fraction::default()
  let mut prev = 0
  let mut count = 0
  for p in chain {
    let v = p.eval(x)
    if v == zero {
      continue
    }
    let s = if v > zero { 1 } else { -1 }
    if prev != 0 && s != prev {
      count += 1
    }
    prev = s
  }
  count
}

///|
fn square_free_part(
  p : Poly[@moonnum.Fraction],
) -> Poly[@moonnum.Fraction] raise @moonnum.Refused {
  if p.degree() <= 0 {
    return p
  }
  let g = p.gcd(p.deriv())
  let (q, _) = p.div_rem(g)
  q.monic()
}

///|
fn deflate_linear(
  p : Poly[@moonnum.Fraction],
  root : @moonnum.Fraction,
) -> Poly[@moonnum.Fraction] raise @moonnum.Refused {
  let lin = Poly::new([-root, @moonnum.Fraction::of_int(1N)])
  let (q, _) = p.div_rem(lin)
  q.monic()
}

///|
/// Count the distinct real roots of `p` in the half-open interval `(lo, hi]`
/// using Sturm's theorem (raising `Domain` if `lo > hi` or `p == 0`).
pub fn sturm_count(
  p : Poly[@moonnum.Fraction],
  lo : @moonnum.Fraction,
  hi : @moonnum.Fraction,
) -> Int32 raise @moonnum.Refused {
  if lo > hi {
    raise @moonnum.Refused::Domain(reason="sturm_count requires lo <= hi")
  }
  if p.coeffs.length() == 0 {
    raise @moonnum.Refused::Domain(
      reason="zero polynomial has infinitely many roots",
    )
  }
  if p.degree() == 0 || lo == hi {
    return 0
  }
  let mut q = square_free_part(p)
  let zero = @moonnum.Fraction::default()
  let mut exact_hi = 0
  if q.eval(lo) == zero {
    q = deflate_linear(q, lo)
  }
  if q.degree() > 0 && q.eval(hi) == zero {
    exact_hi = 1
    q = deflate_linear(q, hi)
  }
  if q.degree() <= 0 {
    return exact_hi
  }
  let chain = sturm_chain(q)
  exact_hi + sign_variations(chain, lo) - sign_variations(chain, hi)
}

///|
fn poly_sign_vars(cs : Array[@moonnum.Fraction]) -> Int32 {
  let zero = @moonnum.Fraction::default()
  let mut prev = 0
  let mut v = 0
  for c in cs {
    if c == zero {
      continue
    }
    let s = if c > zero { 1 } else { -1 }
    if prev != 0 && s != prev {
      v += 1
    }
    prev = s
  }
  v
}

///|
fn poly_shift1(cs : Array[@moonnum.Fraction]) -> Array[@moonnum.Fraction] {
  let out = cs.copy()
  let n = out.length()
  for i in 0..<n {
    let mut j = n - 2
    while j >= i {
      out[j] = out[j] + out[j + 1]
      j -= 1
    }
  }
  out
}

///|
fn poly_mobius_01(cs : Array[@moonnum.Fraction]) -> Array[@moonnum.Fraction] {
  let n = cs.length()
  let rev = Array::makei(n, fn(i) { cs[n - 1 - i] })
  poly_shift1(rev)
}

///|
fn div_by_x_minus_1(cs : Array[@moonnum.Fraction]) -> Array[@moonnum.Fraction] {
  let d = cs.length() - 1
  if d <= 0 {
    return []
  }
  let q = Array::make(d, @moonnum.Fraction::default())
  q[d - 1] = cs[d]
  let mut k = d - 2
  while k >= 0 {
    q[k] = cs[k + 1] + q[k + 1]
    k -= 1
  }
  q
}

///|
fn vca_rec(
  sf : Poly[@moonnum.Fraction],
  cs : Array[@moonnum.Fraction],
  lo : @moonnum.Fraction,
  hi : @moonnum.Fraction,
  out : Array[AlgReal],
) -> Unit raise @moonnum.Refused {
  let v = poly_sign_vars(poly_mobius_01(cs))
  if v == 0 {
    return
  }
  if v == 1 {
    if sf.degree() == 1 {
      out.push(AlgReal::of_fraction(-sf.coeffs[0]))
    } else {
      out.push({ poly: sf, lo, hi, })
    }
    return
  }
  let mid = (lo + hi).divide(@moonnum.Fraction::of_int(2N))
  let d = cs.length() - 1
  let mut pl = Array::makei(cs.length(), fn(i) {
    cs[i] * @moonnum.Fraction::of_int(1N << (d - i))
  })
  let mut pr = poly_shift1(pl)
  let mut cur_sf = sf
  if pr[0] == @moonnum.Fraction::default() {
    out.push(AlgReal::of_fraction(mid))
    cur_sf = deflate_linear(cur_sf, mid)
    pl = div_by_x_minus_1(pl)
    pr = Array::makei(pr.length() - 1, fn(i) { pr[i + 1] })
  }
  if cur_sf.degree() > 0 && pl.length() > 1 {
    vca_rec(cur_sf, pl, lo, mid, out)
  }
  if cur_sf.degree() > 0 && pr.length() > 1 {
    vca_rec(cur_sf, pr, mid, hi, out)
  }
}

///|
/// Descartes / Vincent-Collins-Akritas (VCA) positive real-root isolator for square-free `p`.
pub fn vca_isolate_positive(
  p : Poly[@moonnum.Fraction],
) -> Array[AlgReal] raise @moonnum.Refused {
  if p.degree() <= 0 {
    return []
  }
  let mut sf = square_free_part(p)
  let zero = @moonnum.Fraction::default()
  if sf.eval(zero) == zero {
    sf = deflate_linear(sf, zero)
  }
  if sf.degree() <= 0 {
    return []
  }
  let mut max_c = zero
  for i in 0..<(sf.coeffs.length() - 1) {
    let ac = sf.coeffs[i].abs()
    if ac > max_c {
      max_c = ac
    }
  }
  let bound_raw = @moonnum.Fraction::of_int(1N) + max_c
  let mut k = 0
  let mut b_int = 1N
  while @moonnum.Fraction::of_int(b_int) <= bound_raw {
    b_int = b_int << 1
    k += 1
  }
  let scaled = Array::makei(sf.coeffs.length(), fn(i) {
    sf.coeffs[i] * @moonnum.Fraction::of_int(1N << (k * i))
  })
  let out : Array[AlgReal] = []
  vca_rec(sf, scaled, zero, @moonnum.Fraction::of_int(b_int), out)
  out
}

///|
fn poly_neg_x(p : Poly[@moonnum.Fraction]) -> Poly[@moonnum.Fraction] {
  Poly::new(
    Array::makei(p.coeffs.length(), fn(i) {
      if (i & 1) == 1 {
        -p.coeffs[i]
      } else {
        p.coeffs[i]
      }
    }),
  )
}

///|
fn pos_divisors_bounded(n : @bigint.BigInt, limit : Int32) -> Array[Int32] {
  let abs_n = if n < 0N { -n } else { n }
  if abs_n == 0N || abs_n > @bigint.BigInt::from_int(limit) {
    return []
  }
  let v = abs_n.to_int()
  let out : Array[Int32] = []
  let mut d = 1
  while d * d <= v {
    if v % d == 0 {
      out.push(d)
      if d * d != v {
        out.push(v / d)
      }
    }
    d += 1
  }
  out
}

///|
fn deflate_small_rational_roots(
  p : Poly[@moonnum.Fraction],
  raw : Array[AlgReal],
) -> Poly[@moonnum.Fraction] raise @moonnum.Refused {
  let mut cur = p
  let zero = @moonnum.Fraction::default()
  if cur.eval(zero) == zero {
    raw.push(AlgReal::of_fraction(zero))
    cur = deflate_linear(cur, zero)
  }
  while cur.degree() > 0 {
    let (ics, _) = poly_to_common_int(cur)
    if ics.length() < 2 {
      break
    }
    let ps = pos_divisors_bounded(ics[0], 4096)
    let qs = pos_divisors_bounded(ics[ics.length() - 1], 4096)
    if ps.length() == 0 || qs.length() == 0 || ps.length() * qs.length() > 256 {
      break
    }
    let mut found = false
    for p_div in ps {
      for q_div in qs {
        let cand = @moonnum.Fraction::new(
          @bigint.BigInt::from_int(p_div),
          @bigint.BigInt::from_int(q_div),
        )
        if cur.eval(cand) == zero {
          raw.push(AlgReal::of_fraction(cand))
          cur = deflate_linear(cur, cand)
          found = true
          break
        }
        if cur.eval(-cand) == zero {
          raw.push(AlgReal::of_fraction(-cand))
          cur = deflate_linear(cur, -cand)
          found = true
          break
        }
      }
      if found {
        break
      }
    }
    if !found {
      break
    }
  }
  cur
}

///|
/// Isolate all distinct real roots of `p` in strictly ascending order.
pub fn isolate_real_roots(
  p : Poly[@moonnum.Fraction],
) -> Array[AlgReal] raise @moonnum.Refused {
  if p.degree() <= 0 {
    return []
  }
  let sf = square_free_part(p)
  if sf.degree() <= 0 {
    return []
  }
  let raw : Array[AlgReal] = []
  let cur = deflate_small_rational_roots(sf, raw)
  if cur.degree() > 0 {
    for r in vca_isolate_positive(cur) {
      raw.push(r)
    }
    for r in vca_isolate_positive(poly_neg_x(cur)) {
      raw.push(r.neg())
    }
  }
  for i in 1..<raw.length() {
    let key = raw[i]
    let mut j = i - 1
    while j >= 0 && raw[j].compare(key) > 0 {
      raw[j + 1] = raw[j]
      j -= 1
    }
    raw[j + 1] = key
  }
  raw
}
