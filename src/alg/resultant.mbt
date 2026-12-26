// Exact multivariate resultant via division-free Samuelson-Berkowitz determinant.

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
/// Division-free Samuelson-Berkowitz determinant over any commutative `Ring`.
fn[T : Ring] berkowitz_det(mat : Array[Array[T]]) -> T {
  let n = mat.length()
  if n == 0 {
    return Ring::one()
  }
  if n == 1 {
    return mat[0][0]
  }
  let mut charpoly : Array[T] = [Ring::one(), Ring::r_neg(mat[n - 1][n - 1])]
  let mut start = n - 2
  while start >= 0 {
    let k = n - start
    let m = k - 1
    let a = mat[start][start]
    let q : Array[T] = Array::make(k + 1, Ring::zero())
    q[0] = Ring::one()
    q[1] = Ring::r_neg(a)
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
    g = b[b.length() - 1]
    if delta > 0 {
      h = pow_bigint(g, delta) / pow_bigint(h, delta - 1)
    }
    a = b
    b = c
  }
  prs
}

///|
fn mpoly_to_univar(m : MPoly[@moonnum.Fraction]) -> Poly[@moonnum.Fraction] {
  let d = m.degree_in(0)
  if d < 0 {
    return Poly::new([])
  }
  let cs = Array::make(d + 1, @moonnum.Fraction::default())
  for t in m.terms {
    let deg = if t.exp.length() > 0 { t.exp[0] } else { 0 }
    cs[deg] = cs[deg] + t.coeff
  }
  Poly::new(cs)
}

///|
fn composed_sum_poly(
  p : Poly[@moonnum.Fraction],
  q : Poly[@moonnum.Fraction],
) -> Poly[@moonnum.Fraction] {
  let x0 : MPoly[@moonnum.Fraction] = MPoly::var_of(0)
  let x1 : MPoly[@moonnum.Fraction] = MPoly::var_of(1)
  let diff = x0 - x1
  let mut mp = MPoly::zero()
  let mut i = p.coeffs.length() - 1
  while i >= 0 {
    mp = mp * diff + MPoly::const_of(p.coeffs[i])
    i -= 1
  }
  let mut mq = MPoly::zero()
  let mut j = q.coeffs.length() - 1
  while j >= 0 {
    mq = mq * x1 + MPoly::const_of(q.coeffs[j])
    j -= 1
  }
  mpoly_to_univar(resultant_var(mp, mq, 1))
}

///|
fn composed_mul_poly(
  p : Poly[@moonnum.Fraction],
  q : Poly[@moonnum.Fraction],
) -> Poly[@moonnum.Fraction] {
  let x1 : MPoly[@moonnum.Fraction] = MPoly::var_of(1)
  let d = p.degree()
  let terms : Array[MTerm[@moonnum.Fraction]] = []
  for i in 0..<=d {
    if p.coeffs[i] != @moonnum.Fraction::default() {
      terms.push({ exp: [i, d - i], coeff: p.coeffs[i], })
    }
  }
  let mp = MPoly::from_terms(terms)
  let mut mq = MPoly::zero()
  let mut j = q.coeffs.length() - 1
  while j >= 0 {
    mq = mq * x1 + MPoly::const_of(q.coeffs[j])
    j -= 1
  }
  mpoly_to_univar(resultant_var(mp, mq, 1))
}

///|
fn square_poly(p : Poly[@moonnum.Fraction]) -> Poly[@moonnum.Fraction] {
  let even : Array[@moonnum.Fraction] = []
  let odd : Array[@moonnum.Fraction] = []
  for i in 0..<p.coeffs.length() {
    if (i & 1) == 0 {
      even.push(p.coeffs[i])
    } else {
      odd.push(p.coeffs[i])
    }
  }
  let pe = Poly::new(even)
  let po = Poly::new(odd)
  let x_poly = Poly::new([
    @moonnum.Fraction::default(),
    @moonnum.Fraction::of_int(1N),
  ])
  pe.mul(pe).sub(x_poly.mul(po.mul(po)))
}
