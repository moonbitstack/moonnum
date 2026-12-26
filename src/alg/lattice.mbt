// Integer Smith Normal Form (`snf`), linear Diophantine solver, and exact LLL lattice reduction.

///|
fn mat_clone(a : Array[Array[@bigint.BigInt]]) -> Array[Array[@bigint.BigInt]] {
  Array::makei(a.length(), fn(i) { a[i].copy() })
}

///|
fn mat_eye(n : Int32) -> Array[Array[@bigint.BigInt]] {
  Array::makei(n, fn(i) {
    Array::makei(n, fn(j) { if i == j { 1N } else { 0N } })
  })
}

///|
fn swap_cols(m : Array[Array[@bigint.BigInt]], c1 : Int32, c2 : Int32) -> Unit {
  if c1 != c2 {
    for row in m {
      let tmp = row[c1]
      row[c1] = row[c2]
      row[c2] = tmp
    }
  }
}

///|
fn add_row_mul(
  m : Array[Array[@bigint.BigInt]],
  dst : Int32,
  src : Int32,
  q : @bigint.BigInt,
) -> Unit {
  for j in 0..<m[dst].length() {
    m[dst][j] = m[dst][j] + q * m[src][j]
  }
}

///|
fn add_col_mul(
  m : Array[Array[@bigint.BigInt]],
  dst : Int32,
  src : Int32,
  q : @bigint.BigInt,
) -> Unit {
  for i in 0..<m.length() {
    m[i][dst] = m[i][dst] + q * m[i][src]
  }
}

///|
fn neg_row(m : Array[Array[@bigint.BigInt]], r : Int32) -> Unit {
  for j in 0..<m[r].length() {
    m[r][j] = -m[r][j]
  }
}

///|
fn abs_bi(x : @bigint.BigInt) -> @bigint.BigInt {
  if x < 0N {
    -x
  } else {
    x
  }
}

///|
fn find_min_pivot(
  s : Array[Array[@bigint.BigInt]],
  k : Int32,
  rows : Int32,
  cols : Int32,
) -> (Int32, Int32)? {
  let mut best : (Int32, Int32)? = None
  let mut best_val = 0N
  for i in k..<rows {
    for j in k..<cols {
      let v = abs_bi(s[i][j])
      if v > 0N && (best is None || v < best_val) {
        best = Some((i, j))
        best_val = v
      }
    }
  }
  best
}

///|
/// Exact integer Smith Normal Form `snf(A) -> (S, U, V)` with unimodular witnesses
/// `U * A * V == S`, `det(U), det(V) in {+1, -1}`, and diagonal divisibility chain
/// `s_0 | s_1 | ... | s_{r-1}` (`s_i > 0`).
pub fn snf(
  a : Array[Array[@bigint.BigInt]],
) -> (
  Array[Array[@bigint.BigInt]],
  Array[Array[@bigint.BigInt]],
  Array[Array[@bigint.BigInt]],
) raise @moonnum.Refused {
  let rows = a.length()
  if rows == 0 {
    return ([], [], [])
  }
  let cols = a[0].length()
  for row in a {
    if row.length() != cols {
      raise @moonnum.Refused::Domain(reason="snf requires a rectangular matrix")
    }
  }
  let s = mat_clone(a)
  let u = mat_eye(rows)
  let v = mat_eye(cols)
  let limit = if rows < cols { rows } else { cols }
  for k in 0..<limit {
    match find_min_pivot(s, k, rows, cols) {
      None => break
      Some((pr, pc)) => {
        swap_rows(s, k, pr)
        swap_rows(u, k, pr)
        swap_cols(s, k, pc)
        swap_cols(v, k, pc)
      }
    }
    while true {
      // Eliminate column k and row k using Euclidean operations until both vanish.
      let mut changed = true
      while changed {
        changed = false
        for i in (k + 1)..<rows {
          if s[i][k] != 0N {
            let q = s[i][k] / s[k][k]
            add_row_mul(s, i, k, -q)
            add_row_mul(u, i, k, -q)
            if s[i][k] != 0N {
              swap_rows(s, k, i)
              swap_rows(u, k, i)
              changed = true
            }
          }
        }
        for j in (k + 1)..<cols {
          if s[k][j] != 0N {
            let q = s[k][j] / s[k][k]
            add_col_mul(s, j, k, -q)
            add_col_mul(v, j, k, -q)
            if s[k][j] != 0N {
              swap_cols(s, k, j)
              swap_cols(v, k, j)
              changed = true
            }
          }
        }
      }
      if s[k][k] < 0N {
        neg_row(s, k)
        neg_row(u, k)
      }
      // Enforce divisibility s[k][k] | s[i][j] for all i > k, j > k.
      let mut bad_row = -1
      for i in (k + 1)..<rows {
        for j in (k + 1)..<cols {
          if s[i][j] % s[k][k] != 0N {
            bad_row = i
            break
          }
        }
        if bad_row >= 0 {
          break
        }
      }
      if bad_row >= 0 {
        add_row_mul(s, k, bad_row, 1N)
        add_row_mul(u, k, bad_row, 1N)
      } else {
        break
      }
    }
  }
  (s, u, v)
}

///|
/// Solve the integer linear Diophantine system `A * x = b` via Smith Normal Form.
///
/// Returns `None` if no integer solution exists, or `Some((x0, null_basis))` where
/// `A * x0 == b` and every `z` in `null_basis` satisfies `A * z == 0`.
pub fn solve_diophantine(
  a : Array[Array[@bigint.BigInt]],
  b : Array[@bigint.BigInt],
) -> (Array[@bigint.BigInt], Array[Array[@bigint.BigInt]])? raise @moonnum.Refused {
  let rows = a.length()
  if rows != b.length() {
    raise @moonnum.Refused::Domain(
      reason="solve_diophantine row count must match b length",
    )
  }
  if rows == 0 {
    return Some(([], []))
  }
  let cols = a[0].length()
  let (s, u, v) = snf(a)
  // Compute c = U * b.
  let c = Array::makei(rows, fn(i) {
    let mut sum = 0N
    for j in 0..<rows {
      sum = sum + u[i][j] * b[j]
    }
    sum
  })
  let y = Array::make(cols, 0N)
  let limit = if rows < cols { rows } else { cols }
  let mut rank = 0
  for i in 0..<rows {
    if i < limit && s[i][i] != 0N {
      if c[i] % s[i][i] != 0N {
        return None
      }
      y[i] = c[i] / s[i][i]
      rank = i + 1
    } else if c[i] != 0N {
      return None
    }
  }
  // Particular solution x0 = V * y.
  let x0 = Array::makei(cols, fn(i) {
    let mut sum = 0N
    for j in 0..<cols {
      sum = sum + v[i][j] * y[j]
    }
    sum
  })
  // Kernel basis = columns rank..cols of V.
  let null_basis : Array[Array[@bigint.BigInt]] = []
  for j in rank..<cols {
    null_basis.push(Array::makei(cols, fn(i) { v[i][j] }))
  }
  Some((x0, null_basis))
}

///|
fn dot_frac(
  u : Array[@moonnum.Fraction],
  v : Array[@moonnum.Fraction],
) -> @moonnum.Fraction {
  let mut acc = @moonnum.Fraction::default()
  for i in 0..<u.length() {
    acc = acc + u[i] * v[i]
  }
  acc
}

///|
fn compute_gso(
  basis : Array[Array[@bigint.BigInt]],
) -> (
  Array[Array[@moonnum.Fraction]],
  Array[Array[@moonnum.Fraction]],
  Array[@moonnum.Fraction],
) raise @moonnum.Refused {
  let n = basis.length()
  let dim = basis[0].length()
  let zero = @moonnum.Fraction::default()
  let bf = Array::makei(n, fn(i) {
    Array::makei(dim, fn(d) { @moonnum.Fraction::of_int(basis[i][d]) })
  })
  let bstar : Array[Array[@moonnum.Fraction]] = Array::makei(n, fn(_) {
    Array::make(dim, zero)
  })
  let mu : Array[Array[@moonnum.Fraction]] = Array::makei(n, fn(_) {
    Array::make(n, zero)
  })
  let norm_sq : Array[@moonnum.Fraction] = Array::make(n, zero)
  for i in 0..<n {
    let cur = bf[i].copy()
    for j in 0..<i {
      if norm_sq[j] != zero {
        let m_ij = dot_frac(bf[i], bstar[j]).divide(norm_sq[j])
        mu[i][j] = m_ij
        for d in 0..<dim {
          cur[d] = cur[d] - m_ij * bstar[j][d]
        }
      }
    }
    bstar[i] = cur
    norm_sq[i] = dot_frac(cur, cur)
  }
  (bstar, mu, norm_sq)
}

///|
/// Exact rational Lenstra-Lenstra-Lovász (LLL) lattice basis reduction.
///
/// Reduces linearly independent integer row vectors `basis` under Lovász parameter
/// `delta in (1/4, 1)` (default `3/4`), guaranteeing size reduction (`|mu_{i,j}| <= 1/2`)
/// and the Lovász condition `B_k >= (delta - mu_{k,k-1}^2) B_{k-1}`.
pub fn lll_reduce(
  basis : Array[Array[@bigint.BigInt]],
  delta? : @moonnum.Fraction,
) -> Array[Array[@bigint.BigInt]] raise @moonnum.Refused {
  let d_val = match delta {
    Some(v) => v
    None => @moonnum.Fraction::new(3N, 4N)
  }
  let quarter = @moonnum.Fraction::new(1N, 4N)
  let one = @moonnum.Fraction::of_int(1N)
  if d_val <= quarter || d_val >= one {
    raise @moonnum.Refused::Domain(reason="lll_reduce requires 1/4 < delta < 1")
  }
  let n = basis.length()
  if n == 0 {
    return []
  }
  let dim = basis[0].length()
  for row in basis {
    if row.length() != dim {
      raise @moonnum.Refused::Domain(
        reason="lll_reduce requires equal-length basis vectors",
      )
    }
  }
  let b = mat_clone(basis)
  if n == 1 {
    return b
  }
  let half = @moonnum.Fraction::new(1N, 2N)
  let (_, mu0, ns0) = compute_gso(b)
  let mut mu = mu0
  let mut norm_sq = ns0
  let mut k = 1
  while k < n {
    let mut j = k - 1
    while j >= 0 {
      if mu[k][j].abs() > half {
        let q = mu[k][j].round_big()
        if q != 0N {
          for d in 0..<dim {
            b[k][d] = b[k][d] - q * b[j][d]
          }
          let (_, new_mu, new_ns) = compute_gso(b)
          mu = new_mu
          norm_sq = new_ns
        }
      }
      j -= 1
    }
    let lhs = norm_sq[k]
    let rhs = (d_val - mu[k][k - 1] * mu[k][k - 1]) * norm_sq[k - 1]
    if lhs >= rhs {
      k += 1
    } else {
      swap_rows(b, k, k - 1)
      let (_, new_mu, new_ns) = compute_gso(b)
      mu = new_mu
      norm_sq = new_ns
      k = if k - 1 > 1 { k - 1 } else { 1 }
    }
  }
  b
}
