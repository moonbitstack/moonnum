// Tests for NM18 (AlgReal VCA isolation & OrderedField closure)
// and NM24 (Smith Normal Form, Diophantine solver, LLL lattice basis reduction).

///|
fn[T : OrderedField] ordered_field_square_minus(a : T, b : T) -> T {
  let s = Ring::r_add(a, b)
  Ring::r_sub(
    Ring::r_mul(s, s),
    Ring::r_add(Ring::r_mul(a, a), Ring::r_mul(b, b)),
  )
}

///|
test "NM18 AlgReal exact field closure (sqrt(2)+sqrt(3))^2 - 5 - 2*sqrt(6) == 0" {
  let s2 = AlgReal::of_fraction(@moonnum.Fraction::of_int(2N)).nth_root(2)
  let s3 = AlgReal::of_fraction(@moonnum.Fraction::of_int(3N)).nth_root(2)
  let s6 = AlgReal::of_fraction(@moonnum.Fraction::of_int(6N)).nth_root(2)
  let five = AlgReal::of_fraction(@moonnum.Fraction::of_int(5N))
  let two = AlgReal::of_fraction(@moonnum.Fraction::of_int(2N))
  let zero = AlgReal::of_fraction(@moonnum.Fraction::of_int(0N))
  let lhs = (s2 + s3) * (s2 + s3)
  let rhs = five + two * s6
  assert_true(lhs == rhs)
  let diff = lhs - rhs
  assert_true(diff == zero)
  assert_true(diff.is_exact())
  // OrderedField generic test: (s2 + s3)^2 - (2 + 3) == 2*sqrt(6).
  assert_true(ordered_field_square_minus(s2, s3) == two * s6)
  // Inverse & nth_root checks.
  assert_true(
    s2.divide(s2) == AlgReal::of_fraction(@moonnum.Fraction::of_int(1N)),
  )
  let cbrt2 = AlgReal::of_fraction(@moonnum.Fraction::of_int(2N)).nth_root(3)
  assert_true(
    cbrt2 * cbrt2 * cbrt2 == AlgReal::of_fraction(@moonnum.Fraction::of_int(2N)),
  )
  assert_true(
    AlgReal::of_fraction(@moonnum.Fraction::of_int(-8N)).nth_root(3) ==
    AlgReal::of_fraction(@moonnum.Fraction::of_int(-2N)),
  )
  // VCA positive root isolation on (x - 1)(x - 3)(x^2 - 2).
  let p = Poly::new([
      @moonnum.Fraction::of_int(-1N),
      @moonnum.Fraction::of_int(1N),
    ])
    .mul(
      Poly::new([@moonnum.Fraction::of_int(-3N), @moonnum.Fraction::of_int(1N)]),
    )
    .mul(
      Poly::new([
        @moonnum.Fraction::of_int(-2N),
        @moonnum.Fraction::of_int(0N),
        @moonnum.Fraction::of_int(1N),
      ]),
    )
  let pos = vca_isolate_positive(p)
  assert_eq(pos.length(), 3)
}

///|
fn mat_mul_bi(
  a : Array[Array[@bigint.BigInt]],
  b : Array[Array[@bigint.BigInt]],
) -> Array[Array[@bigint.BigInt]] {
  let m = a.length()
  let k = b.length()
  let n = b[0].length()
  Array::makei(m, fn(i) {
    Array::makei(n, fn(j) {
      let mut s = 0N
      for t in 0..<k {
        s = s + a[i][t] * b[t][j]
      }
      s
    })
  })
}

///|
test "NM24 Smith Normal Form Diophantine solver and LLL reduction" {
  let a : Array[Array[@bigint.BigInt]] = [
    [2N, 4N, 4N],
    [-6N, 6N, 12N],
    [10N, -4N, -16N],
  ]
  let (s, u, v) = snf(a)
  assert_eq(mat_mul_bi(mat_mul_bi(u, a), v), s)
  // Classic SNF invariant factors for this matrix are (2, 6, 12).
  assert_eq(s[0][0], 2N)
  assert_eq(s[1][1], 6N)
  assert_eq(s[2][2], 12N)
  assert_eq(s[1][1] % s[0][0], 0N)
  assert_eq(s[2][2] % s[1][1], 0N)
  for i in 0..<3 {
    for j in 0..<3 {
      if i != j {
        assert_eq(s[i][j], 0N)
      }
    }
  }
  // Linear Diophantine system: 2x + 4y + 6z = 10, 3x + 6y + 9z = 15 (consistent, rank 1).
  let sys : Array[Array[@bigint.BigInt]] = [[2N, 4N, 6N], [3N, 6N, 9N]]
  match solve_diophantine(sys, [10N, 15N]) {
    Some((x0, kern)) => {
      assert_eq(2N * x0[0] + 4N * x0[1] + 6N * x0[2], 10N)
      assert_eq(3N * x0[0] + 6N * x0[1] + 9N * x0[2], 15N)
      assert_eq(kern.length(), 2)
      for kv in kern {
        assert_eq(2N * kv[0] + 4N * kv[1] + 6N * kv[2], 0N)
      }
    }
    None => fail("expected consistent Diophantine solution")
  }
  // Inconsistent system: 2x + 4y = 3.
  assert_eq(solve_diophantine([[2N, 4N]], [3N]), None)
  // LLL basis reduction on classic skewed 3D basis.
  let basis : Array[Array[@bigint.BigInt]] = [
    [1N, 1N, 1N],
    [-1N, 0N, 2N],
    [3N, 5N, 6N],
  ]
  let red = lll_reduce(basis)
  // Check shortest reduced vector norm <= sqrt(3) (norm^2 <= 3) and volume preserved.
  let mut norm0 = 0N
  for v in red[0] {
    norm0 = norm0 + v * v
  }
  assert_true(norm0 <= 2N)
  let det_orig = basis[0][0] *
    (basis[1][1] * basis[2][2] - basis[1][2] * basis[2][1]) -
    basis[0][1] * (basis[1][0] * basis[2][2] - basis[1][2] * basis[2][0]) +
    basis[0][2] * (basis[1][0] * basis[2][1] - basis[1][1] * basis[2][0])
  let det_red = red[0][0] * (red[1][1] * red[2][2] - red[1][2] * red[2][1]) -
    red[0][1] * (red[1][0] * red[2][2] - red[1][2] * red[2][0]) +
    red[0][2] * (red[1][0] * red[2][1] - red[1][1] * red[2][0])
  let abs_orig = if det_orig < 0N { -det_orig } else { det_orig }
  let abs_red = if det_red < 0N { -det_red } else { det_red }
  assert_eq(abs_red, abs_orig)
}
