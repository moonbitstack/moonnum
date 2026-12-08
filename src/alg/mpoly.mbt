// Sparse multivariate polynomials MPoly[T] over a commutative Ring, plus exact
// variable elimination resultant via division-free Samuelson-Berkowitz determinant.

///|
/// Sparse monomial term `coeff * prod_i x_i^{exp[i]}` (`exp` omits trailing zeros).
#derive(Eq)
pub(all) struct MTerm[T] {
  exp : Array[Int32]
  coeff : T
}

///|
/// Canonical sparse multivariate polynomial over a [`Ring`].
///
/// Terms are normalized so exponent vectors have no trailing zeros, appear in
/// strictly ascending graded/lexicographic exponent order, and no term has `0`
/// coefficient.
#derive(Eq)
pub struct MPoly[T] {
  terms : Array[MTerm[T]]
}

///|
fn trim_exp(exp : Array[Int32]) -> Array[Int32] {
  let out = exp.copy()
  while out.length() > 0 && out[out.length() - 1] == 0 {
    let _ = out.pop()
  }
  out
}

///|
fn cmp_exp(a : Array[Int32], b : Array[Int32]) -> Int32 {
  let len = if a.length() > b.length() { a.length() } else { b.length() }
  for i in 0..<len {
    let av = if i < a.length() { a[i] } else { 0 }
    let bv = if i < b.length() { b[i] } else { 0 }
    if av < bv {
      return -1
    }
    if av > bv {
      return 1
    }
  }
  0
}

///|
fn add_exp(a : Array[Int32], b : Array[Int32]) -> Array[Int32] {
  let len = if a.length() > b.length() { a.length() } else { b.length() }
  let out : Array[Int32] = Array::makei(len, fn(i) {
    let av = if i < a.length() { a[i] } else { 0 }
    let bv = if i < b.length() { b[i] } else { 0 }
    av + bv
  })
  trim_exp(out)
}

///|
/// Zero polynomial `0`.
pub fn[T] MPoly::zero() -> MPoly[T] {
  { terms: [], }
}

///|
/// Constant polynomial `c`.
pub fn[T : Ring + Eq] MPoly::const_of(c : T) -> MPoly[T] {
  if c == Ring::zero() {
    { terms: [], }
  } else {
    { terms: [{ exp: [], coeff: c, }], }
  }
}

///|
/// Generator indeterminate `x_{var_idx}` (`var_idx >= 0`).
pub fn[T : Ring] MPoly::var_of(var_idx : Int32) -> MPoly[T] {
  if var_idx < 0 {
    abort("MPoly::var_of requires non-negative variable index")
  }
  let exp = Array::make(var_idx + 1, 0)
  exp[var_idx] = 1
  { terms: [{ exp, coeff: Ring::one(), }], }
}

///|
/// Canonicalize an array of `(exp, coeff)` terms into an [`MPoly`].
pub fn[T : Ring + Eq] MPoly::from_terms(terms : Array[MTerm[T]]) -> MPoly[T] {
  let zero : T = Ring::zero()
  let norm : Array[MTerm[T]] = []
  for t in terms {
    if t.coeff != zero {
      norm.push({ exp: trim_exp(t.exp), coeff: t.coeff, })
    }
  }
  norm.sort_by(fn(a, b) { cmp_exp(a.exp, b.exp) })
  let merged : Array[MTerm[T]] = []
  for t in norm {
    let n = merged.length()
    if n > 0 && cmp_exp(merged[n - 1].exp, t.exp) == 0 {
      let sum = Ring::r_add(merged[n - 1].coeff, t.coeff)
      if sum == zero {
        let _ = merged.pop()
      } else {
        merged[n - 1] = { exp: merged[n - 1].exp, coeff: sum, }
      }
    } else {
      merged.push(t)
    }
  }
  { terms: merged, }
}

///|
/// Whether `self == 0`.
pub fn[T] MPoly::is_zero(self : MPoly[T]) -> Bool {
  self.terms.length() == 0
}

///|
/// Canonical sorted terms.
pub fn[T] MPoly::terms(self : MPoly[T]) -> ArrayView[MTerm[T]] {
  self.terms[:]
}

///|
/// Polynomial addition `self + other`.
pub fn[T : Ring + Eq] MPoly::add(self : MPoly[T], other : MPoly[T]) -> MPoly[T] {
  let out : Array[MTerm[T]] = []
  let zero : T = Ring::zero()
  let mut i = 0
  let mut j = 0
  while i < self.terms.length() && j < other.terms.length() {
    let a = self.terms[i]
    let b = other.terms[j]
    let c = cmp_exp(a.exp, b.exp)
    if c < 0 {
      out.push(a)
      i += 1
    } else if c > 0 {
      out.push(b)
      j += 1
    } else {
      let sum = Ring::r_add(a.coeff, b.coeff)
      if sum != zero {
        out.push({ exp: a.exp, coeff: sum, })
      }
      i += 1
      j += 1
    }
  }
  while i < self.terms.length() {
    out.push(self.terms[i])
    i += 1
  }
  while j < other.terms.length() {
    out.push(other.terms[j])
    j += 1
  }
  { terms: out, }
}

///|
/// Unary negation `-self`.
pub fn[T : Ring] MPoly::neg(self : MPoly[T]) -> MPoly[T] {
  {
    terms: Array::makei(self.terms.length(), fn(i) {
      let t = self.terms[i]
      { exp: t.exp, coeff: Ring::r_neg(t.coeff), }
    }),
  }
}

///|
/// Polynomial subtraction `self - other`.
pub fn[T : Ring + Eq] MPoly::sub(self : MPoly[T], other : MPoly[T]) -> MPoly[T] {
  self.add(other.neg())
}

///|
/// Polynomial multiplication `self * other`.
pub fn[T : Ring + Eq] MPoly::mul(self : MPoly[T], other : MPoly[T]) -> MPoly[T] {
  if self.is_zero() || other.is_zero() {
    return MPoly::zero()
  }
  let raw : Array[MTerm[T]] = Array(
    capacity=self.terms.length() * other.terms.length(),
  )
  for a in self.terms {
    for b in other.terms {
      raw.push({
        exp: add_exp(a.exp, b.exp),
        coeff: Ring::r_mul(a.coeff, b.coeff),
      })
    }
  }
  MPoly::from_terms(raw)
}

///|
/// Evaluate `self` at coordinate vector `vals` (omitted trailing coordinates default to `0`).
pub fn[T : Ring] MPoly::eval(self : MPoly[T], vals : ArrayView[T]) -> T {
  let mut acc : T = Ring::zero()
  for t in self.terms {
    let mut mono = t.coeff
    for k in 0..<t.exp.length() {
      let e = t.exp[k]
      if e > 0 {
        let v : T = if k < vals.length() { vals[k] } else { Ring::zero() }
        mono = Ring::r_mul(mono, pow_ring(v, e))
      }
    }
    acc = Ring::r_add(acc, mono)
  }
  acc
}

///|
/// Maximum degree of `self` in variable `var_idx` (`-1` when `self == 0`).
pub fn[T] MPoly::degree_in(self : MPoly[T], var_idx : Int32) -> Int32 {
  if self.is_zero() {
    return -1
  }
  let mut deg = 0
  for t in self.terms {
    let e = if var_idx >= 0 && var_idx < t.exp.length() {
      t.exp[var_idx]
    } else {
      0
    }
    if e > deg {
      deg = e
    }
  }
  deg
}

///|
/// Partial derivative `∂self / ∂x_{var_idx}`.
pub fn MPoly::partial_deriv(
  self : MPoly[@moonnum.Fraction],
  var_idx : Int32,
) -> MPoly[@moonnum.Fraction] {
  if var_idx < 0 {
    return MPoly::zero()
  }
  let out : Array[MTerm[@moonnum.Fraction]] = []
  for t in self.terms {
    if var_idx < t.exp.length() && t.exp[var_idx] > 0 {
      let e = t.exp[var_idx]
      let next_exp = t.exp.copy()
      next_exp[var_idx] = e - 1
      let coeff = t.coeff *
        @moonnum.Fraction::of_int(@bigint.BigInt::from_int(e))
      out.push({ exp: trim_exp(next_exp), coeff, })
    }
  }
  MPoly::from_terms(out)
}

///|
fn[T : Ring + Eq] split_univar(
  p : MPoly[T],
  var_idx : Int32,
) -> Array[MPoly[T]] {
  let d = p.degree_in(var_idx)
  if d < 0 {
    return []
  }
  let buckets : Array[Array[MTerm[T]]] = Array::makei(d + 1, fn(_) { [] })
  for t in p.terms {
    let deg = if var_idx >= 0 && var_idx < t.exp.length() {
      t.exp[var_idx]
    } else {
      0
    }
    let next_exp = t.exp.copy()
    if var_idx >= 0 && var_idx < next_exp.length() {
      next_exp[var_idx] = 0
    }
    buckets[deg].push({ exp: trim_exp(next_exp), coeff: t.coeff, })
  }
  Array::makei(d + 1, fn(i) { MPoly::from_terms(buckets[i]) })
}

///|
/// Division-free Samuelson-Berkowitz determinant over any commutative [`Ring`].
fn[T : Ring] berkowitz_det(mat : Array[Array[T]]) -> T {
  let n = mat.length()
  if n == 0 {
    return Ring::one()
  }
  if n == 1 {
    return mat[0][0]
  }
  // `charpoly` holds descending coefficients of det(λ I - submatrix[start..n]).
  let mut charpoly : Array[T] = [Ring::one(), Ring::r_neg(mat[n - 1][n - 1])]
  let mut start = n - 2
  while start >= 0 {
    let k = n - start // current submatrix dimension (>= 2)
    let m = k - 1 // M size (>= 1)
    let a = mat[start][start]
    let q : Array[T] = Array::make(k + 1, Ring::zero())
    q[0] = Ring::one()
    q[1] = Ring::r_neg(a)
    // v represents (M^p * C), initialized to C = mat[start+1..n, start].
    let mut col_vec : Array[T] = Array::makei(m, fn(i) {
      mat[start + 1 + i][start]
    })
    for step in 1..<k {
      let mut dot : T = Ring::zero()
      for j in 0..<m {
        dot = Ring::r_add(
          dot,
          Ring::r_mul(mat[start][start + 1 + j], col_vec[j]),
        )
      }
      q[step + 1] = Ring::r_neg(dot)
      if step + 1 < k {
        let next_vec : Array[T] = Array::make(m, Ring::zero())
        for r in 0..<m {
          let mut sum : T = Ring::zero()
          for c in 0..<m {
            sum = Ring::r_add(
              sum,
              Ring::r_mul(mat[start + 1 + r][start + 1 + c], col_vec[c]),
            )
          }
          next_vec[r] = sum
        }
        col_vec = next_vec
      }
    }
    // Toeplitz product w[i] = sum_{j=0..min(i, m)} q[i - j] * charpoly[j]
    let next_poly : Array[T] = Array::make(k + 1, Ring::zero())
    for i in 0..<=k {
      let mut sum : T = Ring::zero()
      let limit = if i < m { i } else { m }
      for j in 0..<=limit {
        sum = Ring::r_add(sum, Ring::r_mul(q[i - j], charpoly[j]))
      }
      next_poly[i] = sum
    }
    charpoly = next_poly
    start -= 1
  }
  let c0 = charpoly[n]
  if (n & 1) == 1 {
    Ring::r_neg(c0)
  } else {
    c0
  }
}

///|
/// Exact multivariate resultant `Res_{x_{var_idx}}(f, g)` eliminating variable
/// `var_idx` via the division-free Sylvester Samuelson-Berkowitz determinant.
pub fn resultant_var(
  f : MPoly[@moonnum.Fraction],
  g : MPoly[@moonnum.Fraction],
  var_idx : Int32,
) -> MPoly[@moonnum.Fraction] {
  if f.is_zero() || g.is_zero() {
    return MPoly::zero()
  }
  let a = split_univar(f, var_idx)
  let b = split_univar(g, var_idx)
  let m = a.length() - 1
  let n = b.length() - 1
  if m == 0 && n == 0 {
    return MPoly::const_of(@moonnum.Fraction::of_int(1N))
  }
  if m == 0 {
    return pow_ring(a[0], n)
  }
  if n == 0 {
    return pow_ring(b[0], m)
  }
  let dim = m + n
  let sylvester : Array[Array[MPoly[@moonnum.Fraction]]] = Array::makei(dim, fn(
    _,
  ) {
    Array::make(dim, MPoly::zero())
  })
  for r in 0..<n {
    for j in 0..<=m {
      sylvester[r][r + j] = a[m - j]
    }
  }
  for r in 0..<m {
    for j in 0..<=n {
      sylvester[n + r][r + j] = b[n - j]
    }
  }
  berkowitz_det(sylvester)
}

///|
pub impl[T : Ring + Eq] Semiring for MPoly[T] with fn zero() {
  MPoly::zero()
}

///|
pub impl[T : Ring + Eq] Semiring for MPoly[T] with fn one() {
  MPoly::const_of(Ring::one())
}

///|
pub impl[T : Ring + Eq] Semiring for MPoly[T] with fn sr_add(self, other) {
  self.add(other)
}

///|
pub impl[T : Ring + Eq] Semiring for MPoly[T] with fn sr_mul(self, other) {
  self.mul(other)
}

///|
pub impl[T : Ring + Eq] Ring for MPoly[T] with fn zero() {
  MPoly::zero()
}

///|
pub impl[T : Ring + Eq] Ring for MPoly[T] with fn one() {
  MPoly::const_of(Ring::one())
}

///|
pub impl[T : Ring + Eq] Ring for MPoly[T] with fn r_add(self, other) {
  self.add(other)
}

///|
pub impl[T : Ring + Eq] Ring for MPoly[T] with fn r_sub(self, other) {
  self.sub(other)
}

///|
pub impl[T : Ring + Eq] Ring for MPoly[T] with fn r_mul(self, other) {
  self.mul(other)
}

///|
pub impl[T : Ring + Eq] Ring for MPoly[T] with fn r_neg(self) {
  self.neg()
}

///|
pub impl[T : Ring + Eq] Add for MPoly[T] with fn add(self, other) {
  self.add(other)
}

///|
pub impl[T : Ring + Eq] Sub for MPoly[T] with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl[T : Ring + Eq] Mul for MPoly[T] with fn mul(self, other) {
  self.mul(other)
}

///|
pub impl[T : Ring] Neg for MPoly[T] with fn neg(self) {
  self.neg()
}

///|
pub extend MPoly with Eq::{equal, not_equal}
