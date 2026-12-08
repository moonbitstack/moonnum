// Polynomial differentiation, GCD, Yun square-free factorization, Collins/Brown
// subresultant PRS, resultant, Sturm real root isolation, and AlgReal exact reals.

///|
fn[T : Ring] scalar_of_int(n : Int32) -> T {
  if n == 0 {
    return Ring::zero()
  }
  let neg = n < 0
  let mut k = if neg { -n } else { n }
  let mut acc : T = Ring::zero()
  let mut base : T = Ring::one()
  while k > 0 {
    if (k & 1) == 1 {
      acc = Ring::r_add(acc, base)
    }
    k = k >> 1
    if k > 0 {
      base = Ring::r_add(base, base)
    }
  }
  if neg {
    Ring::r_neg(acc)
  } else {
    acc
  }
}

///|
fn[T : Ring] pow_ring(base : T, exp : Int32) -> T {
  let mut res : T = Ring::one()
  let mut b = base
  let mut e = exp
  while e > 0 {
    if (e & 1) == 1 {
      res = Ring::r_mul(res, b)
    }
    e = e >> 1
    if e > 0 {
      b = Ring::r_mul(b, b)
    }
  }
  res
}

///|
/// Formal first derivative `p'(x)` over any [`Ring`].
pub fn[T : Ring + Eq] Poly::deriv(self : Poly[T]) -> Poly[T] {
  if self.coeffs.length() <= 1 {
    return { coeffs: [], }
  }
  let out : Array[T] = Array::makei(self.coeffs.length() - 1, fn(i) {
    Ring::r_mul(self.coeffs[i + 1], scalar_of_int(i + 1))
  })
  Poly::new(out)
}

///|
/// Scale a non-zero polynomial over a [`Field`] so its leading coefficient is `1`.
pub fn[T : Field + Eq] Poly::monic(
  self : Poly[T],
) -> Poly[T] raise @moonnum.Refused {
  if self.coeffs.length() == 0 {
    return { coeffs: [], }
  }
  let lc = self.coeffs[self.coeffs.length() - 1]
  let out : Array[T] = []
  for c in self.coeffs {
    out.push(Field::f_div(c, lc))
  }
  Poly::new(out)
}

///|
/// Monic Euclidean greatest common divisor over a [`Field`].
pub fn[T : Field + Eq] Poly::gcd(
  self : Poly[T],
  other : Poly[T],
) -> Poly[T] raise @moonnum.Refused {
  let mut a = self
  let mut b = other
  while b.coeffs.length() > 0 {
    let (_, r) = a.div_rem(b)
    a = b
    b = r
  }
  if a.coeffs.length() == 0 {
    a
  } else {
    a.monic()
  }
}

///|
/// Yun's algorithm for characteristic-0 square-free factorization over `Fraction`.
///
/// Returns pairs `(f_i, multiplicity)` where each `f_i` is non-constant, monic,
/// pairwise coprime, and square-free, and `prod f_i^multiplicity == self.monic()`.
pub fn Poly::square_free(
  self : Poly[@moonnum.Fraction],
) -> Array[(Poly[@moonnum.Fraction], Int32)] raise @moonnum.Refused {
  if self.degree() <= 0 {
    return []
  }
  let f = self.monic()
  let df = f.deriv()
  let g = f.gcd(df)
  if g.degree() == 0 {
    return [(f, 1)]
  }
  let (w0, _) = f.div_rem(g)
  let mut w = w0
  let (y0, _) = df.div_rem(g)
  let mut y = y0
  let mut z = y.sub(w.deriv())
  let mut i = 1
  let out : Array[(Poly[@moonnum.Fraction], Int32)] = []
  while w.degree() > 0 {
    let a = w.gcd(z)
    if a.degree() > 0 {
      out.push((a.monic(), i))
    }
    let (wq, _) = w.div_rem(a)
    w = wq.monic()
    let (yq, _) = z.div_rem(a)
    y = yq
    z = y.sub(w.deriv())
    i += 1
  }
  out
}

///|
/// Exact resultant `Res(self, other)` over any [`Field`] via the Euclidean
/// resultant identity; vanishes iff `gcd(self, other)` has positive degree.
pub fn[T : Field + Eq] Poly::resultant(
  self : Poly[T],
  other : Poly[T],
) -> T raise @moonnum.Refused {
  if self.coeffs.length() == 0 || other.coeffs.length() == 0 {
    return Ring::zero()
  }
  let df = self.degree()
  let dg = other.degree()
  if df == 0 && dg == 0 {
    return Ring::one()
  }
  if df == 0 {
    return pow_ring(self.coeffs[0], dg)
  }
  if dg == 0 {
    return pow_ring(other.coeffs[0], df)
  }
  let (_, r) = self.div_rem(other)
  if r.coeffs.length() == 0 {
    return Ring::zero()
  }
  let dr = r.degree()
  let sign : T = if ((df * dg) & 1) == 1 {
    Ring::r_neg(Ring::one())
  } else {
    Ring::one()
  }
  let factor = pow_ring(other.coeffs[dg], df - dr)
  Ring::r_mul(Ring::r_mul(sign, factor), other.resultant(r))
}

///|
fn trim_int_poly(cs : Array[@bigint.BigInt]) -> Array[@bigint.BigInt] {
  let out = cs.copy()
  while out.length() > 0 && out[out.length() - 1] == 0N {
    let _ = out.pop()
  }
  out
}

///|
fn pow_bigint(base : @bigint.BigInt, exp : Int32) -> @bigint.BigInt {
  let mut res = 1N
  let mut b = base
  let mut e = exp
  while e > 0 {
    if (e & 1) == 1 {
      res = res * b
    }
    e = e >> 1
    if e > 0 {
      b = b * b
    }
  }
  res
}

///|
fn pseudo_rem_int(
  a : Array[@bigint.BigInt],
  b : Array[@bigint.BigInt],
) -> Array[@bigint.BigInt] {
  if a.length() < b.length() {
    return a.copy()
  }
  let rem = a.copy()
  let db = b.length() - 1
  let lcb = b[db]
  let mut k = rem.length() - 1
  while k >= db {
    let c = rem[k]
    for i in 0..<=k {
      rem[i] = rem[i] * lcb
    }
    let shift = k - db
    for j in 0..<=db {
      rem[shift + j] = rem[shift + j] - c * b[j]
    }
    k -= 1
  }
  trim_int_poly(rem)
}

///|
fn poly_to_common_int(
  p : Poly[@moonnum.Fraction],
) -> (Array[@bigint.BigInt], @bigint.BigInt) {
  let mut denom = 1N
  for c in p.coeffs {
    denom = @moonnum.lcm(denom, c.den)
  }
  let ints = Array::makei(p.coeffs.length(), fn(i) {
    let c = p.coeffs[i]
    c.num * (denom / c.den)
  })
  (trim_int_poly(ints), denom)
}

///|
fn int_poly_to_frac(cs : Array[@bigint.BigInt]) -> Poly[@moonnum.Fraction] {
  Poly::new(
    Array::makei(cs.length(), fn(i) { @moonnum.Fraction::of_int(cs[i]) }),
  )
}

///|
/// Collins/Brown subresultant polynomial remainder sequence over `Fraction`
/// (with denominators cleared per input polynomial so exact integer inputs yield
/// unscaled integer subresultants ending at `Res(self, other)` when coprime).
pub fn Poly::subresultant_prs(
  self : Poly[@moonnum.Fraction],
  other : Poly[@moonnum.Fraction],
) -> Array[Poly[@moonnum.Fraction]] {
  if self.coeffs.length() == 0 || other.coeffs.length() == 0 {
    return []
  }
  let (a0, _) = poly_to_common_int(self)
  let (b0, _) = poly_to_common_int(other)
  let prs : Array[Poly[@moonnum.Fraction]] = [
    int_poly_to_frac(a0),
    int_poly_to_frac(b0),
  ]
  let mut a = if a0.length() >= b0.length() { a0 } else { b0 }
  let mut b = if a0.length() >= b0.length() { b0 } else { a0 }
  let mut g = 1N
  let mut h = 1N
  while b.length() > 1 {
    let delta = a.length() - b.length()
    let r = pseudo_rem_int(a, b)
    if r.length() == 0 {
      break
    }
    let scale = g * pow_bigint(h, delta)
    let c = Array::makei(r.length(), fn(i) { r[i] / scale })
    prs.push(int_poly_to_frac(c))
    let lcb = b[b.length() - 1]
    g = lcb
    if delta > 0 {
      h = pow_bigint(g, delta) / pow_bigint(h, delta - 1)
    }
    a = b
    b = c
  }
  prs
}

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
/// An exact real algebraic number represented as an isolating rational interval
/// `(lo, hi)` (or exact rational `lo == hi`) of a monic square-free polynomial.
pub struct AlgReal {
  poly : Poly[@moonnum.Fraction]
  lo : @moonnum.Fraction
  hi : @moonnum.Fraction
}

///|
/// Lower and upper rational enclosure bounds `(lo, hi)` (`lo == hi` when rational).
pub fn AlgReal::bounds(
  self : AlgReal,
) -> (@moonnum.Fraction, @moonnum.Fraction) {
  (self.lo, self.hi)
}

///|
/// Whether this algebraic number is already an exact rational point (`lo == hi`).
pub fn AlgReal::is_exact(self : AlgReal) -> Bool {
  self.lo == self.hi
}

///|
/// Construct an exact rational algebraic number `q`.
pub fn AlgReal::of_fraction(q : @moonnum.Fraction) -> AlgReal {
  { poly: Poly::new([-q, @moonnum.Fraction::of_int(1N)]), lo: q, hi: q, }
}

///|
/// Narrow the isolating interval until `hi - lo <= width` (or exact rational root found).
pub fn AlgReal::refine(
  self : AlgReal,
  width : @moonnum.Fraction,
) -> AlgReal raise @moonnum.Refused {
  let zero = @moonnum.Fraction::default()
  if width <= zero {
    raise @moonnum.Refused::Domain(
      reason="width must be positive in AlgReal::refine",
    )
  }
  if self.lo == self.hi {
    return self
  }
  let two = @moonnum.Fraction::of_int(2N)
  let mut lo = self.lo
  let mut hi = self.hi
  let mut vlo = self.poly.eval(lo)
  while hi - lo > width {
    let mid = (lo + hi).divide(two)
    let vm = self.poly.eval(mid)
    if vm == zero {
      return AlgReal::of_fraction(mid)
    }
    if vlo * vm < zero {
      hi = mid
    } else {
      lo = mid
      vlo = vm
    }
  }
  { poly: self.poly, lo, hi, }
}

///|
fn halve_once(a : AlgReal) -> AlgReal raise @moonnum.Refused {
  if a.lo == a.hi {
    return a
  }
  let two = @moonnum.Fraction::of_int(2N)
  let zero = @moonnum.Fraction::default()
  let mid = (a.lo + a.hi).divide(two)
  let vm = a.poly.eval(mid)
  if vm == zero {
    return AlgReal::of_fraction(mid)
  }
  let vlo = a.poly.eval(a.lo)
  if vlo * vm < zero {
    { poly: a.poly, lo: a.lo, hi: mid, }
  } else {
    { poly: a.poly, lo: mid, hi: a.hi, }
  }
}

///|
/// Double-precision approximation within `< 1e-16` relative width.
pub fn AlgReal::to_double(self : AlgReal) -> Double raise @moonnum.Refused {
  let eps = @moonnum.Fraction::new(1N, 1N << 54)
  let r = self.refine(eps)
  let mid = (r.lo + r.hi).divide(@moonnum.Fraction::of_int(2N))
  mid.to_double()
}

///|
fn cmp_alg_real(a0 : AlgReal, b0 : AlgReal) -> Int32 raise @moonnum.Refused {
  let mut a = a0
  let mut b = b0
  let zero = @moonnum.Fraction::default()
  if a.hi < b.lo {
    return -1
  }
  if a.lo > b.hi {
    return 1
  }
  if a.lo == a.hi && b.lo == b.hi {
    return a.lo.compare(b.lo)
  }
  if a.lo == a.hi {
    if b.poly.eval(a.lo) == zero {
      return 0
    }
    while true {
      if a.lo < b.lo {
        return -1
      }
      if a.lo > b.hi {
        return 1
      }
      b = halve_once(b)
    }
  }
  if b.lo == b.hi {
    if a.poly.eval(b.lo) == zero {
      return 0
    }
    while true {
      if a.hi < b.lo {
        return -1
      }
      if a.lo > b.lo {
        return 1
      }
      a = halve_once(a)
    }
  }
  let g = a.poly.gcd(b.poly)
  if g.degree() > 0 {
    let olo = if a.lo > b.lo { a.lo } else { b.lo }
    let ohi = if a.hi < b.hi { a.hi } else { b.hi }
    if olo < ohi && sturm_count(g, olo, ohi) > 0 {
      return 0
    }
  }
  while true {
    if a.hi < b.lo {
      return -1
    }
    if a.lo > b.hi {
      return 1
    }
    a = halve_once(a)
    b = halve_once(b)
  }
  0
}

///|
/// Exact real comparison `-1 | 0 | 1` using interval separation and polynomial GCD.
pub fn AlgReal::compare(self : AlgReal, other : AlgReal) -> Int32 {
  cmp_alg_real(self, other) catch {
    _ => 0
  }
}

///|
fn isolate_interval(
  sf : Poly[@moonnum.Fraction],
  lo : @moonnum.Fraction,
  hi : @moonnum.Fraction,
  out : Array[AlgReal],
) -> Unit raise @moonnum.Refused {
  let cnt = sturm_count(sf, lo, hi)
  if cnt == 0 {
    return
  }
  if cnt == 1 {
    if sf.degree() == 1 {
      out.push(AlgReal::of_fraction(-sf.coeffs[0]))
    } else if sf.eval(hi) == @moonnum.Fraction::default() {
      out.push(AlgReal::of_fraction(hi))
    } else {
      out.push({ poly: sf, lo, hi, })
    }
    return
  }
  let mid = (lo + hi).divide(@moonnum.Fraction::of_int(2N))
  let zero = @moonnum.Fraction::default()
  let mut rem = sf
  if rem.eval(mid) == zero {
    out.push(AlgReal::of_fraction(mid))
    rem = deflate_linear(rem, mid)
  }
  if rem.degree() > 0 {
    isolate_interval(rem, lo, mid, out)
    isolate_interval(rem, mid, hi, out)
  }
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
        let cand_pos = @moonnum.Fraction::new(
          @bigint.BigInt::from_int(p_div),
          @bigint.BigInt::from_int(q_div),
        )
        if cur.eval(cand_pos) == zero {
          raw.push(AlgReal::of_fraction(cand_pos))
          cur = deflate_linear(cur, cand_pos)
          found = true
          break
        }
        let cand_neg = -cand_pos
        if cur.eval(cand_neg) == zero {
          raw.push(AlgReal::of_fraction(cand_neg))
          cur = deflate_linear(cur, cand_neg)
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
    // Cauchy root bound: B = 1 + max |c_i / lc|, and cur is already monic.
    let mut max_c = @moonnum.Fraction::default()
    for i in 0..<(cur.coeffs.length() - 1) {
      let ac = cur.coeffs[i].abs()
      if ac > max_c {
        max_c = ac
      }
    }
    let bound = @moonnum.Fraction::of_int(1N) + max_c
    isolate_interval(cur, -bound, bound, raw)
  }
  // Insertion sort via exact AlgReal::compare.
  let n = raw.length()
  for i in 1..<n {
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

///|
pub impl Eq for AlgReal with fn equal(self, other) {
  self.compare(other) == 0
}

///|
pub impl Compare for AlgReal with fn compare(self, other) {
  self.compare(other)
}

///|
pub impl Show for AlgReal with fn output(self, logger) {
  if self.lo == self.hi {
    logger.write_string(self.lo.to_string())
  } else {
    logger.write_string(
      "AlgReal(" + self.lo.to_string() + ", " + self.hi.to_string() + ")",
    )
  }
}

///|
pub extend AlgReal with Eq::{equal, not_equal}

///|
pub extend AlgReal with Compare::{op_lt, op_le, op_gt, op_ge}

///|
pub extend AlgReal with Show::{output, to_string}
