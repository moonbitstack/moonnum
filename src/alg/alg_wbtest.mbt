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
