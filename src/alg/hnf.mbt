// Integer Matrix Row Hermite Normal Form with unimodular multiplier U (U * A = H).

///|
fn floor_div_bigint(a : @bigint.BigInt, b : @bigint.BigInt) -> @bigint.BigInt {
  // b is strictly positive at pivot reduction sites
  let q = a / b
  let r = a - q * b
  if r < 0N {
    q - 1N
  } else {
    q
  }
}

///|
fn swap_rows(mat : Array[Array[@bigint.BigInt]], i : Int32, j : Int32) -> Unit {
  if i == j {
    return
  }
  let tmp = mat[i]
  mat[i] = mat[j]
  mat[j] = tmp
}

///|
fn negate_row(row : Array[@bigint.BigInt]) -> Unit {
  for j in 0..<row.length() {
    row[j] = -row[j]
  }
}

///|
fn sub_mul_row(
  dst : Array[@bigint.BigInt],
  src : Array[@bigint.BigInt],
  q : @bigint.BigInt,
) -> Unit {
  for j in 0..<dst.length() {
    dst[j] = dst[j] - q * src[j]
  }
}

///|
/// Compute the row Hermite Normal Form `(H, U)` of an integer matrix `mat` such
/// that `U` is unimodular (`det(U) = ±1`), `U * mat = H`, pivots `H[r][c_r] > 0`
/// appear in strictly increasing columns, entries below pivots are `0`, and
/// entries above each pivot satisfy `0 <= H[i][c_r] < H[r][c_r]`.
pub fn hnf(
  mat : Array[Array[@bigint.BigInt]],
) -> (Array[Array[@bigint.BigInt]], Array[Array[@bigint.BigInt]]) raise @moonnum.Refused {
  let m = mat.length()
  if m == 0 {
    return ([], [])
  }
  let n = mat[0].length()
  for i in 1..<m {
    if mat[i].length() != n {
      raise @moonnum.Refused::Domain(reason="ragged row lengths in hnf")
    }
  }
  let h : Array[Array[@bigint.BigInt]] = Array::makei(m, fn(i) { mat[i].copy() })
  let u : Array[Array[@bigint.BigInt]] = Array::makei(m, fn(i) {
    Array::makei(m, fn(j) { if i == j { 1N } else { 0N } })
  })
  let mut piv = 0
  for col in 0..<n {
    if piv >= m {
      break
    }
    let mut has_nz = false
    for r in piv..<m {
      if h[r][col] != 0N {
        has_nz = true
        break
      }
    }
    if !has_nz {
      continue
    }
    while true {
      for r in piv..<m {
        if h[r][col] < 0N {
          negate_row(h[r])
          negate_row(u[r])
        }
      }
      let mut best = -1
      for r in piv..<m {
        if h[r][col] > 0N && (best == -1 || h[r][col] < h[best][col]) {
          best = r
        }
      }
      if best == -1 {
        break
      }
      swap_rows(h, piv, best)
      swap_rows(u, piv, best)
      let mut changed = false
      for r in (piv + 1)..<m {
        if h[r][col] != 0N {
          let q = h[r][col] / h[piv][col]
          sub_mul_row(h[r], h[piv], q)
          sub_mul_row(u[r], u[piv], q)
          if h[r][col] != 0N {
            changed = true
          }
        }
      }
      if !changed {
        break
      }
    }
    let pv = h[piv][col]
    for i in 0..<piv {
      if h[i][col] != 0N {
        let q = floor_div_bigint(h[i][col], pv)
        if q != 0N {
          sub_mul_row(h[i], h[piv], q)
          sub_mul_row(u[i], u[piv], q)
        }
      }
    }
    piv += 1
  }
  (h, u)
}
