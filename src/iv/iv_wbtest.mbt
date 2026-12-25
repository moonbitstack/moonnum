///|
test "Iv enclosure, DecIv decorations, and Ball containment" {
  let a = Iv::new(1.0, 2.0)
  let b = Iv::new(-3.0, 4.0)
  let sum = a + b
  assert_true(sum.contains(1.5 + -1.2))
  let prod = a * b
  assert_true(prod.contains(1.8 * -2.5))
  assert_true(prod.contains(2.0 * 4.0))

  let s = Iv::new(4.0, 9.0).sqrt()
  assert_true(s.contains(2.0) && s.contains(3.0))

  let trig = Iv::new(0.0, 3.141592653589793).sin()
  assert_true(trig.contains(0.0) && trig.contains(1.0))

  let d1 = DecIv::new(a)
  let d2 = DecIv::new(Iv::new(-1.0, 1.0))
  assert_true(d1.div(d2).deco == Trv)
  assert_true(DecIv::new(Iv::new(-1.0, 4.0)).sqrt().deco == Trv)

  let b1 = Ball::new(
    @moonnum.BigFloat::of_int(2),
    rad=@moonnum.BigFloat::of_double(0.1),
  )
  let b2 = Ball::new(
    @moonnum.BigFloat::of_int(3),
    rad=@moonnum.BigFloat::of_double(0.1),
  )
  let bp = b1.mul(b2)
  assert_true(bp.contains(@moonnum.BigFloat::of_double(2.05 * 3.05)))

  let tiny = Iv::point(1.0e-15)
  let em = tiny.expm1()
  assert_true(em.contains(1.0e-15 + 5.0e-31) && em.lo > 1.0e-15)
  let lp = tiny.log1p()
  assert_true(lp.contains(1.0e-15 - 5.0e-31) && lp.hi < 1.0e-15)
  assert_true(Iv::new(-5.0, -2.0).log1p().is_empty())
}
