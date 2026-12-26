// Tests for NM11: full 19-function Kahan `-0.0` branch-cut `cmath` suite on `Complex`.

///|
fn near_c(a : Complex, b : Complex, tol : Double) -> Bool {
  (a.re - b.re).abs() <= tol && (a.im - b.im).abs() <= tol
}

///|
test "NM11 Complex cmath identities across all 19 functions" {
  let z = Complex::new(0.4, 0.7)
  let (r, phi) = z.polar()
  assert_true(near_c(Complex::rect(r, phi), z, 1.0e-12))
  assert_true((z.phase() - phi).abs() <= 1.0e-12)
  assert_true(near_c(z.ln().exp(), z, 1.0e-12))
  assert_true(
    near_c(
      z.log10(),
      Complex::new(z.ln().re / 2.302585092994046, z.ln().im / 2.302585092994046),
      1.0e-12,
    ),
  )
  let sq = z.sqrt()
  assert_true(near_c(sq * sq, z, 1.0e-12))
  assert_true(near_c(z.asin().sin(), z, 1.0e-12))
  assert_true(near_c(z.acos().cos(), z, 1.0e-12))
  assert_true(near_c(z.atan().tan(), z, 1.0e-12))
  assert_true(near_c(z.asinh().sinh(), z, 1.0e-12))
  assert_true(near_c(z.acosh().cosh(), z, 1.0e-12))
  assert_true(near_c(z.atanh().tanh(), z, 1.0e-12))
}

///|
test "NM11 Complex Kahan signed-zero branch cuts" {
  let neg_p = Complex::new(-1.0, 0.0)
  let neg_m = Complex::new(-1.0, -0.0)
  assert_true(neg_p.phase() > 3.14)
  assert_true(neg_m.phase() < -3.14)
  assert_true(neg_p.sqrt().im > 0.0)
  assert_true(neg_m.sqrt().im < 0.0)
  assert_true(neg_p.ln().im > 3.14)
  assert_true(neg_m.ln().im < -3.14)
  assert_true(Complex::new(-2.0, 0.0).acosh().im > 3.14)
  assert_true(Complex::new(-2.0, -0.0).acosh().im < -3.14)
  assert_true(Complex::new(2.0, 0.0).asin().im > 0.0)
  assert_true(Complex::new(2.0, -0.0).asin().im < 0.0)
  assert_true(Complex::new(2.0, 0.0).acos().im < 0.0)
  assert_true(Complex::new(2.0, -0.0).acos().im > 0.0)
  assert_true(Complex::new(2.0, 0.0).atanh().im > 0.0)
  assert_true(Complex::new(2.0, -0.0).atanh().im < 0.0)
  assert_true(Complex::new(0.0, 2.0).asinh().re > 0.0)
  assert_true(Complex::new(-0.0, 2.0).asinh().re < 0.0)
  assert_true(Complex::new(0.0, 2.0).atan().re > 0.0)
  assert_true(Complex::new(-0.0, 2.0).atan().re < 0.0)
}
