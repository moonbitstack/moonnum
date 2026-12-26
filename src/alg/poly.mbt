// Univariate polynomials `Poly[T]`, GCD, Yun square-free factorization, and subresultant PRS.

///|
/// Univariate polynomial over a `Ring` in ascending-degree order `coeffs[0] + coeffs[1]*x + ...`.
#derive(Eq)
pub struct Poly[T] {
  coeffs : Array[T]
}

///|
fn[T : Ring + Eq] trim_poly(cs : Array[T]) -> Array[T] {
  let out = cs.copy()
  let z = Ring::zero()
  while out.length() > 0 && out[out.length() - 1] == z {
    let _ = out.pop()
  }
  out
}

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
pub fn[T : Ring + Eq] Poly::new(coeffs : Array[T]) -> Poly[T] {
  { coeffs: trim_poly(coeffs), }
}

///|
pub fn[T] Poly::degree(self : Poly[T]) -> Int32 {
  self.coeffs.length() - 1
}

///|
pub fn[T : Ring] Poly::eval(self : Poly[T], x : T) -> T {
  let mut acc = Ring::zero()
  let mut i = self.coeffs.length() - 1
  while i >= 0 {
    acc = Ring::r_add(Ring::r_mul(acc, x), self.coeffs[i])
    i -= 1
  }
  acc
}

///|
pub fn[T : Ring + Eq] Poly::add(self : Poly[T], other : Poly[T]) -> Poly[T] {
  let len = if self.coeffs.length() > other.coeffs.length() {
    self.coeffs.length()
  } else {
    other.coeffs.length()
  }
  Poly::new(
    Array::makei(len, fn(i) {
      let a = if i < self.coeffs.length() {
        self.coeffs[i]
      } else {
        Ring::zero()
      }
      let b = if i < other.coeffs.length() {
        other.coeffs[i]
      } else {
        Ring::zero()
      }
      Ring::r_add(a, b)
    }),
  )
}

///|
pub fn[T : Ring + Eq] Poly::sub(self : Poly[T], other : Poly[T]) -> Poly[T] {
  let len = if self.coeffs.length() > other.coeffs.length() {
    self.coeffs.length()
  } else {
    other.coeffs.length()
  }
  Poly::new(
    Array::makei(len, fn(i) {
      let a = if i < self.coeffs.length() {
        self.coeffs[i]
      } else {
        Ring::zero()
      }
      let b = if i < other.coeffs.length() {
        other.coeffs[i]
      } else {
        Ring::zero()
      }
      Ring::r_sub(a, b)
    }),
  )
}

///|
pub fn[T : Ring + Eq] Poly::mul(self : Poly[T], other : Poly[T]) -> Poly[T] {
  if self.coeffs.length() == 0 || other.coeffs.length() == 0 {
    return { coeffs: [], }
  }
  let out : Array[T] = Array::make(
    self.coeffs.length() + other.coeffs.length() - 1,
    Ring::zero(),
  )
  for i = 0; i < self.coeffs.length(); i = i + 1 {
    for j = 0; j < other.coeffs.length(); j = j + 1 {
      out[i + j] = Ring::r_add(
        out[i + j],
        Ring::r_mul(self.coeffs[i], other.coeffs[j]),
      )
    }
  }
  Poly::new(out)
}

///|
pub fn[T : Field + Eq] Poly::div_rem(
  self : Poly[T],
  other : Poly[T],
) -> (Poly[T], Poly[T]) raise @moonnum.Refused {
  if other.coeffs.length() == 0 {
    raise @moonnum.Refused::ZeroDivision
  }
  if self.coeffs.length() < other.coeffs.length() {
    return ({ coeffs: [], }, self)
  }
  let rem = self.coeffs.copy()
  let d = other.coeffs.length() - 1
  let lead = other.coeffs[d]
  let q = Array::make(self.coeffs.length() - d, Ring::zero())
  let mut k = self.coeffs.length() - 1
  while k >= d {
    let coeff = Field::f_div(rem[k], lead)
    let shift = k - d
    q[shift] = coeff
    for j = 0; j <= d; j = j + 1 {
      rem[shift + j] = Ring::r_sub(
        rem[shift + j],
        Ring::r_mul(coeff, other.coeffs[j]),
      )
    }
    k -= 1
  }
  (Poly::new(q), Poly::new(rem))
}

///|
/// Formal first derivative `p'(x)` over any [`Ring`].
pub fn[T : Ring + Eq] Poly::deriv(self : Poly[T]) -> Poly[T] {
  if self.coeffs.length() <= 1 {
    return { coeffs: [], }
  }
  Poly::new(
    Array::makei(self.coeffs.length() - 1, fn(i) {
      Ring::r_mul(self.coeffs[i + 1], scalar_of_int(i + 1))
    }),
  )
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
pub impl[T : Ring + Eq] Semiring for Poly[T] with fn zero() {
  { coeffs: [], }
}

///|
pub impl[T : Ring + Eq] Semiring for Poly[T] with fn one() {
  Poly::new([Ring::one()])
}

///|
pub impl[T : Ring + Eq] Semiring for Poly[T] with fn sr_add(self, other) {
  self.add(other)
}

///|
pub impl[T : Ring + Eq] Semiring for Poly[T] with fn sr_mul(self, other) {
  self.mul(other)
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn zero() {
  { coeffs: [], }
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn one() {
  Poly::new([Ring::one()])
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn r_add(self, other) {
  self.add(other)
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn r_sub(self, other) {
  self.sub(other)
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn r_mul(self, other) {
  self.mul(other)
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn r_neg(self) {
  {
    coeffs: Array::makei(self.coeffs.length(), fn(i) {
      Ring::r_neg(self.coeffs[i])
    }),
  }
}

///|
pub impl[T : Field + Eq] EuclideanDomain for Poly[T] with fn ed_is_zero(self) {
  self.coeffs.length() == 0
}

///|
pub impl[T : Field + Eq] EuclideanDomain for Poly[T] with fn ed_div_rem(
  self,
  other,
) {
  self.div_rem(other)
}

///|
pub impl[T : Field + Eq] EuclideanDomain for Poly[T] with fn ed_gcd(self, other) {
  self.gcd(other) catch {
    _ => Poly::new([])
  }
}
