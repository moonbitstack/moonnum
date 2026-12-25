///|
test "Dec exact decimal arithmetic, quantize, sqrt, fma, and flags" {
  let a = Dec::parse("0.1")
  let b = Dec::parse("0.2")
  let c = Dec::parse("0.3")
  assert_eq((a + b).to_string(), c.to_string())

  let q = Dec::parse("1.2345").quantize_out(Dec::parse("0.01"))
  assert_eq(q.val.to_string(), "1.23")
  assert_true(q.flags.has(@flag.inexact))

  let s = Dec::parse("2").sqrt_out(ctx=DecCtx::new(prec=10))
  assert_true(s.val.to_string().has_prefix("1.41421356"))
  assert_true(s.flags.has(@flag.inexact))

  let dz = Dec::of_int(1).div_out(Dec::zero())
  assert_true(dz.flags.has(@flag.div_zero))

  let f = Dec::parse("0.1").fma_out(Dec::parse("0.2"), Dec::parse("0.08"))
  assert_eq(f.val.to_string(), "0.10")

  // Cancellation-free expm1 / log1p near zero (mpmath reference: 1e-20 + 0.5e-40)
  let tiny = Dec::parse("1e-20")
  let e_tiny = tiny.expm1_out(ctx=DecCtx::new(prec=25))
  assert_true(e_tiny.val.coeff.to_string().has_prefix("1000000000000000000005"))
  assert_eq(e_tiny.val.exp + e_tiny.val.coeff.to_string().length() - 1, -20)
  let l_tiny = tiny.log1p_out(ctx=DecCtx::new(prec=25))
  assert_true(l_tiny.val.coeff.to_string().has_prefix("999999999999999999995"))
  assert_eq(l_tiny.val.exp + l_tiny.val.coeff.to_string().length() - 1, -21)

  let e1 = Dec::of_int(1).exp_out(ctx=DecCtx::new(prec=15))
  assert_true(e1.val.to_string().has_prefix("2.7182818284590"))
  let ln2 = Dec::of_int(2).ln_out(ctx=DecCtx::new(prec=15))
  assert_true(ln2.val.to_string().has_prefix("0.6931471805599"))
  assert_true(Dec::of_int(-2).log1p_out().flags.has(@flag.invalid))
}
