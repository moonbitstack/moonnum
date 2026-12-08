///|
test "Mod, Gauss, and Poly ring/field arithmetic" {
  // Modular arithmetic Z/7Z
  let m = @bigint.BigInt::from_int(7)
  let a = Mod::new(@bigint.BigInt::from_int(3), m)
  let inv = a.inv()
  assert_eq(a.mul(inv).val, @bigint.BigInt::from_int(1))
  assert_eq(a.pow(@bigint.BigInt::from_int(6)).val, @bigint.BigInt::from_int(1))

  // Gaussian integers Z[i]
  let g1 = Gauss::new(@bigint.BigInt::from_int(11), @bigint.BigInt::from_int(3))
  let g2 = Gauss::new(@bigint.BigInt::from_int(1), @bigint.BigInt::from_int(2))
  let (gq, gr) = g1.div_rem(g2)
  assert_true(gq * g2 + gr == g1)
  assert_true(gr.norm() < g2.norm())

  // Polynomial over Fraction: (x^2 - 1) / (x - 1) == (x + 1, 0)
  let f = fn(n : Int32) {
    @moonnum.Fraction::of_int(@bigint.BigInt::from_int(n))
  }
  let p = Poly::new([f(-1), f(0), f(1)])
  let d = Poly::new([f(-1), f(1)])
  let (pq, pr) = p.div_rem(d)
  assert_true(pq == Poly::new([f(1), f(1)]))
  assert_eq(pr.degree(), -1)
  assert_true(p.eval(f(3)) == f(8))
}

///|
test "Zp64 large 64-bit modular arithmetic, inv, pow and EuclideanDomain" {
  // Largest 64-bit prime: 2^64 - 59
  let p = 0xffffffffffffffc5UL
  let a = Zp64::new(0xffffffffffffffc0UL, p)
  let b = Zp64::new(123456789012345UL, p)
  let sum = a.add(b)
  let diff = sum.sub(a)
  assert_true(diff == b)
  let inv_b = b.inv()
  assert_eq(b.mul(inv_b).val(), 1UL)
  assert_eq(Zp64::new(2UL, 17UL).pow(16UL).val(), 1UL)
  assert_eq(EuclideanDomain::ed_gcd(48N, 18N), 6N)
  assert_eq(Semiring::sr_mul(3N, 7N), 21N)
}

///|
test "Integer matrix row Hermite Normal Form U * A = H" {
  let mat = [[2N, 4N, 4N], [-6N, 6N, 12N], [10N, -4N, -16N]]
  let (h, u) = hnf(mat)
  // Check upper-triangular HNF shape & pivot bounds
  assert_eq(h[0][0], 2N)
  assert_true(h[0][1] >= 0N && h[0][1] < h[1][1])
  assert_eq(h[1][0], 0N)
  assert_true(h[1][1] > 0N)
  assert_eq(h[2][0], 0N)
  assert_eq(h[2][1], 0N)
  // Verify exact U * mat == H
  for i in 0..<3 {
    for j in 0..<3 {
      let mut s = 0N
      for k in 0..<3 {
        s = s + u[i][k] * mat[k][j]
      }
      assert_eq(s, h[i][j])
    }
  }
}

///|
test "Poly square_free, subresultant_prs, resultant, Sturm and AlgReal" {
  let f = fn(n : Int32) {
    @moonnum.Fraction::of_int(@bigint.BigInt::from_int(n))
  }
  // (x - 1)(x - 2)^2 = x^3 - 5x^2 + 8x - 4
  let p = Poly::new([f(-4), f(8), f(-5), f(1)])
  let sf = p.square_free()
  assert_eq(sf.length(), 2)
  assert_true(sf[0].0 == Poly::new([f(-1), f(1)]))
  assert_eq(sf[0].1, 1)
  assert_true(sf[1].0 == Poly::new([f(-2), f(1)]))
  assert_eq(sf[1].1, 2)

  // Resultant and subresultant PRS
  let a = Poly::new([f(2), f(-3), f(1)]) // (x - 1)(x - 2)
  let b = Poly::new([f(5), f(-8), f(2)]) // 2x^2 - 8x + 5 -> q(1)q(2) = 3
  assert_true(a.resultant(b) == f(3))
  let prs = a.subresultant_prs(b)
  assert_true(prs[prs.length() - 1] == Poly::new([f(3)]))
  assert_true(a.resultant(Poly::new([f(-2), f(1)])) == f(0))

  // Real root isolation for (x^2 - 2)(2x - 1) -> {-sqrt(2), 1/2, sqrt(2)}
  let p2 = Poly::new([f(-2), f(0), f(1)]) // x^2 - 2
  let p_mix = p2.mul(Poly::new([f(-1), f(2)]))
  let roots = isolate_real_roots(p_mix)
  assert_eq(roots.length(), 3)
  assert_eq(sturm_count(p_mix, f(-2), f(2)), 3)
  assert_true(roots[1] == AlgReal::of_fraction(@moonnum.Fraction::new(1N, 2N)))
  assert_true(roots[1].is_exact())
  // sqrt(2) from x^2 - 2 equals 2*sqrt(2)/2 from 2x^2 - 4, and differs from 1.414
  let sqrt8_over_2 = isolate_real_roots(Poly::new([f(-8), f(0), f(4)]))[1]
  // Wait: roots of 4x^2 - 8 are +-sqrt(2), so index 1 is +sqrt(2)
  assert_true(roots[2] == sqrt8_over_2)
  assert_true(
    roots[2] > AlgReal::of_fraction(@moonnum.Fraction::new(1414N, 1000N)),
  )
  assert_true((roots[2].to_double() - 1.4142135623730951).abs() < 1.0e-12)
}

///|
test "MPoly arithmetic, partial_deriv, and resultant_var elimination" {
  let f = fn(n : Int32) {
    @moonnum.Fraction::of_int(@bigint.BigInt::from_int(n))
  }
  let x : MPoly[@moonnum.Fraction] = MPoly::var_of(0)
  let y : MPoly[@moonnum.Fraction] = MPoly::var_of(1)
  // Circle x^2 + y^2 - 5 and line x - 2y
  let circle = x * x + y * y - MPoly::const_of(f(5))
  let line = x - MPoly::const_of(f(2)) * y
  assert_true(circle.partial_deriv(0) == MPoly::const_of(f(2)) * x)
  // Eliminating x yields 5 y^2 - 5 (up to sign/constant: at y=±1 it is 0)
  let res = resultant_var(circle, line, 0)
  assert_eq(res.degree_in(0), 0)
  assert_eq(res.degree_in(1), 2)
  assert_true(res.eval([f(0), f(1)]) == f(0))
  assert_true(res.eval([f(0), f(-1)]) == f(0))
  assert_true(res.eval([f(0), f(2)]) != f(0))
}
