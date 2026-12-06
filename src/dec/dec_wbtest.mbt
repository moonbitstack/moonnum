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
}
