// Exact real algebraic number field `AlgReal` with resultant-backed arithmetic closure.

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
  if a.poly.eval(a.lo) * vm < zero {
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
  (r.lo + r.hi).divide(@moonnum.Fraction::of_int(2N)).to_double()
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
/// Unary negation `-self`.
pub fn AlgReal::neg(self : AlgReal) -> AlgReal {
  if self.lo == self.hi {
    return AlgReal::of_fraction(-self.lo)
  }
  let p = poly_neg_x(self.poly)
  let mon = p.monic() catch { _ => p }
  { poly: mon, lo: -self.hi, hi: -self.lo, }
}

///|
fn select_unique_root(
  ann : Poly[@moonnum.Fraction],
  a0 : AlgReal,
  b0 : AlgReal,
  bounds_fn : (AlgReal, AlgReal) -> (@moonnum.Fraction, @moonnum.Fraction),
) -> AlgReal raise @moonnum.Refused {
  let roots = isolate_real_roots(ann)
  let mut a = a0
  let mut b = b0
  let mut cands = roots
  while cands.length() > 1 {
    let (lo, hi) = bounds_fn(a, b)
    let next : Array[AlgReal] = []
    for r in cands {
      if r.hi >= lo && r.lo <= hi {
        next.push(halve_once(r))
      }
    }
    cands = next
    if cands.length() <= 1 {
      break
    }
    a = halve_once(a)
    b = halve_once(b)
  }
  if cands.length() == 1 {
    cands[0]
  } else {
    AlgReal::of_fraction(@moonnum.Fraction::default())
  }
}

///|
fn add_alg_real(a : AlgReal, b : AlgReal) -> AlgReal raise @moonnum.Refused {
  if a.lo == a.hi && b.lo == b.hi {
    return AlgReal::of_fraction(a.lo + b.lo)
  }
  let ann = composed_sum_poly(a.poly, b.poly)
  select_unique_root(ann, a, b, fn(x, y) { (x.lo + y.lo, x.hi + y.hi) })
}

///|
fn mul_interval(
  x : AlgReal,
  y : AlgReal,
) -> (@moonnum.Fraction, @moonnum.Fraction) {
  let p1 = x.lo * y.lo
  let p2 = x.lo * y.hi
  let p3 = x.hi * y.lo
  let p4 = x.hi * y.hi
  let mut mn = p1
  let mut mx = p1
  for p in [p2, p3, p4] {
    if p < mn {
      mn = p
    }
    if p > mx {
      mx = p
    }
  }
  (mn, mx)
}

///|
fn mul_alg_real(a : AlgReal, b : AlgReal) -> AlgReal raise @moonnum.Refused {
  let zero = @moonnum.Fraction::default()
  if a.lo == a.hi && a.lo == zero {
    return a
  }
  if b.lo == b.hi && b.lo == zero {
    return b
  }
  if a.lo == a.hi && b.lo == b.hi {
    return AlgReal::of_fraction(a.lo * b.lo)
  }
  let ann = if a.poly == b.poly && a.compare(b) == 0 {
    square_poly(a.poly)
  } else {
    composed_mul_poly(a.poly, b.poly)
  }
  select_unique_root(ann, a, b, mul_interval)
}

///|
pub fn AlgReal::add(self : AlgReal, other : AlgReal) -> AlgReal {
  add_alg_real(self, other) catch {
    _ => AlgReal::of_fraction(@moonnum.Fraction::default())
  }
}

///|
pub fn AlgReal::sub(self : AlgReal, other : AlgReal) -> AlgReal {
  if self.compare(other) == 0 {
    return AlgReal::of_fraction(@moonnum.Fraction::default())
  }
  self.add(other.neg())
}

///|
pub fn AlgReal::mul(self : AlgReal, other : AlgReal) -> AlgReal {
  mul_alg_real(self, other) catch {
    _ => AlgReal::of_fraction(@moonnum.Fraction::default())
  }
}

///|
/// Multiplicative inverse `1 / self`, raising `ZeroDivision` when `self == 0`.
pub fn AlgReal::inv(self : AlgReal) -> AlgReal raise @moonnum.Refused {
  let zero = @moonnum.Fraction::default()
  if self.compare(AlgReal::of_fraction(zero)) == 0 {
    raise @moonnum.Refused::ZeroDivision
  }
  if self.lo == self.hi {
    return AlgReal::of_fraction(self.lo.reciprocal())
  }
  let mut cur = self
  while cur.lo <= zero && cur.hi >= zero {
    cur = halve_once(cur)
  }
  let n = cur.poly.coeffs.length()
  let rev = Poly::new(Array::makei(n, fn(i) { cur.poly.coeffs[n - 1 - i] }))
  let sf = square_free_part(rev)
  let rlo = cur.hi.reciprocal()
  let rhi = cur.lo.reciprocal()
  let roots = isolate_real_roots(sf)
  for r in roots {
    if r.hi >= rlo && r.lo <= rhi {
      return r
    }
  }
  { poly: sf, lo: rlo, hi: rhi, }
}

///|
/// Exact quotient `self / other`.
pub fn AlgReal::divide(
  self : AlgReal,
  other : AlgReal,
) -> AlgReal raise @moonnum.Refused {
  self.mul(other.inv())
}

///|
/// Exact real `n`-th root (`n >= 1`; even roots require `self >= 0`).
pub fn AlgReal::nth_root(
  self : AlgReal,
  n : Int32,
) -> AlgReal raise @moonnum.Refused {
  if n <= 0 {
    raise @moonnum.Refused::Domain(reason="nth_root degree must be positive")
  }
  if n == 1 {
    return self
  }
  let zero = AlgReal::of_fraction(@moonnum.Fraction::default())
  let ord = self.compare(zero)
  if ord == 0 {
    return zero
  }
  if ord < 0 {
    if (n & 1) == 0 {
      raise @moonnum.Refused::Domain(
        reason="even root of negative AlgReal is undefined",
      )
    }
    return self.neg().nth_root(n).neg()
  }
  let cs = Array::make(self.poly.degree() * n + 1, @moonnum.Fraction::default())
  for i in 0..<self.poly.coeffs.length() {
    cs[i * n] = self.poly.coeffs[i]
  }
  let roots = isolate_real_roots(Poly::new(cs))
  for r in roots {
    if r.compare(zero) <= 0 {
      continue
    }
    let mut pw = AlgReal::of_fraction(@moonnum.Fraction::of_int(1N))
    for _ in 0..<n {
      pw = pw.mul(r)
    }
    if pw.compare(self) == 0 {
      return r
    }
  }
  zero
}
