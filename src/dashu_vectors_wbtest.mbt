// Differential vectors for mpmath expm1/log1p and Rust dashu (int/float/ratio) parity.

///|
test "expm1_f64 and log1p_f64 preserve full precision near zero" {
  let x = 1.0e-16
  let e = expm1_f64(x)
  let l = log1p_f64(x)
  assert_true((e - x).abs() <= 1.0e-31)
  assert_true((l - x).abs() <= 1.0e-31)
  let x2 = 1.0e-8
  // mpmath: expm1(1e-8) = 1.000000005000000016666667e-8
  assert_true((expm1_f64(x2) - 1.000000005e-8).abs() < 1.0e-16)
  // mpmath: log1p(1e-8) = 9.999999950000000333333333e-9
  assert_true((log1p_f64(x2) - 9.99999995e-9).abs() < 1.0e-16)
  assert_true(log1p_f64(-2.0).is_nan())
  assert_eq(expm1_f64(0.0), 0.0)
  assert_eq(log1p_f64(0.0), 0.0)
}

///|
test "dashu-int parity: isqrt_rem, iroot, is_prime, next_prime" {
  assert_eq(isqrt_rem(0N), (0N, 0N))
  assert_eq(isqrt_rem(10N), (3N, 1N))
  assert_eq(
    isqrt_rem(1000000000000000000000000000001N),
    (1000000000000000N, 1N),
  )
  assert_eq(iroot(27N, 3), 3N)
  assert_eq(iroot(26N, 3), 2N)
  assert_eq(iroot(-27N, 3), -3N)
  assert_eq(iroot(1024N, 10), 2N)

  assert_false(is_prime(1N))
  assert_true(is_prime(2N))
  assert_true(is_prime(3N))
  assert_false(is_prime(4N))
  assert_false(is_prime(561N))
  assert_false(is_prime(341550071728321N))
  assert_true(is_prime(2147483647N))
  assert_true(is_prime(2305843009213693951N))
  assert_eq(next_prime(1N), 2N)
  assert_eq(next_prime(2N), 3N)
  assert_eq(next_prime(100N), 101N)
  assert_eq(next_prime(1000000N), 1000003N)
}

///|
test "dashu-float parity: exact single-rounding BigFloat::fma and ULP stepping" {
  let ctx = Context::new(53)
  let eps = BigFloat::of_int(1, context=ctx).divide(
    BigFloat::of_bigint(1N << 40, context=ctx),
    context=ctx,
  )
  let one = BigFloat::one(context=ctx)
  let a = ctx.add(one, eps)
  let b = ctx.sub(one, eps)
  let exact = a.fma(b, -one, context=ctx)
  let expected = BigFloat::of_int(-1, context=ctx).divide(
    BigFloat::of_bigint(1N << 80, context=ctx),
    context=ctx,
  )
  assert_true(exact == expected)

  let up = one.next_up(context=ctx)
  let down = one.next_down(context=ctx)
  assert_true(up > one)
  assert_true(down < one)
  assert_true(up.next_down(context=ctx) == one)
  assert_true(down.next_up(context=ctx) == one)
}

///|
test "dashu-ratio parity: continued fractions and simplest_in interval" {
  let f = Fraction::new(355N, 113N)
  let cf = f.continued_fraction()
  assert_eq(cf, [3N, 7N, 16N])
  assert_true(Fraction::of_continued_fraction(cf[:]) == f)

  let pi_lo = Fraction::new(314N, 100N)
  let pi_hi = Fraction::new(315N, 100N)
  assert_true(Fraction::simplest_in(pi_lo, pi_hi) == Fraction::new(22N, 7N))

  assert_true(
    Fraction::simplest_in(Fraction::new(-1N, 3N), Fraction::new(1N, 5N)) ==
    Fraction::of_int(0N),
  )
  assert_true(Fraction::simplest_in(-pi_hi, -pi_lo) == Fraction::new(-22N, 7N))
}
