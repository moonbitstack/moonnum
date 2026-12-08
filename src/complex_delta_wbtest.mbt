///|
test "Complex32 arithmetic, promotion, abs, and zero division" {
  let a = Complex32::new(3.0, 4.0)
  let b = Complex32::new(1.0, -2.0)
  assert_eq(a.abs(), (5.0 : Float))
  assert_eq(a.norm_sq(), (25.0 : Float))
  assert_eq(a + b, Complex32::new(4.0, 2.0))
  assert_eq(a - b, Complex32::new(2.0, 6.0))
  assert_eq(a * b, Complex32::new(11.0, -2.0))
  assert_eq(a.conjugate(), Complex32::new(3.0, -4.0))
  assert_eq(Complex32::j() * Complex32::j(), Complex32::new(-1.0, 0.0))
  let q = a.divide(b)
  assert_eq(q, Complex32::new(-1.0, 2.0))
  assert_true(
    Complex32::of_complex(Complex::new(1.5, -2.5)).to_complex() ==
    Complex::new(1.5, -2.5),
  )
  let zerr = try {
    ignore(a.divide(Complex32::default()))
    false
  } catch {
    ZeroDivision => true
    _ => false
  }
  assert_true(zerr)
}

///|
test "DeltaRational ordering, strict bounds, arithmetic, and approx" {
  let half = Fraction::new(1N, 2N)
  let lt = DeltaRational::strict_lt_bound(half)
  let exact = DeltaRational::of_fraction(half)
  let gt = DeltaRational::strict_gt_bound(half)
  assert_true(lt < exact)
  assert_true(exact < gt)
  assert_true(lt < gt)
  assert_true(lt + DeltaRational::infinitesimal() == exact)
  assert_true(gt - DeltaRational::infinitesimal(k=Fraction::of_int(2N)) == lt)
  assert_true(exact.scale(Fraction::of_int(2N)) == DeltaRational::one())
  assert_true((-lt).real == Fraction::new(-1N, 2N))
  assert_true((-lt).delta == Fraction::of_int(1N))
  assert_true(lt.approx_double(eps=1.0e-6) < 0.5)
  assert_true(gt.approx_double(eps=1.0e-6) > 0.5)
}
