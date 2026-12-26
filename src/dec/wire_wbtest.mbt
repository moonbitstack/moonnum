// Tests for NM14 (DecCtx::resolve, 8 rounding modes, Compare/Hash, rescale/normalize/eng/format,
// decimal trig) and NM21 (IEEE 754-2019 Decimal64 & Decimal128 DPD and BID codecs).

///|
test "NM14 DecCtx::resolve and all 8 rounding modes" {
  let base = DecCtx::new(prec=10, round=@moonnum.Rounding::Floor)
  let c1 = DecCtx::resolve(ctx=base, prec=16)
  assert_eq(c1.prec, 16)
  assert_true(c1.round == @moonnum.Rounding::Floor)
  let c2 = DecCtx::resolve(ctx=base, prec=16, wins=Base)
  assert_eq(c2.prec, 10)
  let d25 = Dec::parse("2.5")
  let d35 = Dec::parse("3.5")
  let d_neg25 = Dec::parse("-2.5")
  let d101 = Dec::parse("1.01")
  let d151 = Dec::parse("1.51")
  let d121 = Dec::parse("1.21")
  assert_eq(d25.rescale(0, ctx=DecCtx::new(round=Nearest)).val.to_string(), "2")
  assert_eq(
    d25.rescale(0, ctx=DecCtx::new(round=TiesToAway)).val.to_string(),
    "3",
  )
  assert_eq(
    d35.rescale(0, ctx=DecCtx::new(round=TiesToZero)).val.to_string(),
    "3",
  )
  assert_eq(
    d_neg25.rescale(0, ctx=DecCtx::new(round=Floor)).val.to_string(),
    "-3",
  )
  assert_eq(
    d_neg25.rescale(0, ctx=DecCtx::new(round=Ceiling)).val.to_string(),
    "-2",
  )
  assert_eq(d25.rescale(0, ctx=DecCtx::new(round=Down)).val.to_string(), "2")
  assert_eq(d101.rescale(0, ctx=DecCtx::new(round=Up)).val.to_string(), "2")
  assert_eq(
    d101.rescale(-1, ctx=DecCtx::new(round=Round05Up)).val.to_string(),
    "1.1",
  )
  assert_eq(
    d151.rescale(-1, ctx=DecCtx::new(round=Round05Up)).val.to_string(),
    "1.6",
  )
  assert_eq(
    d121.rescale(-1, ctx=DecCtx::new(round=Round05Up)).val.to_string(),
    "1.2",
  )
}

///|
test "NM14 Dec Compare Hash normalize to_eng_string format and trig" {
  let a = Dec::parse("1.0")
  let b = Dec::parse("1.00")
  assert_eq(a.compare(b), 0)
  assert_eq(a.hash(), b.hash())
  assert_eq(b.normalize().val.to_string(), "1")
  assert_eq(Dec::parse("12345").to_eng_string(), "12345")
  assert_eq(Dec::parse("12345E+1").to_eng_string(), "123.45E+3")
  assert_eq(Dec::parse("1.2E-8").to_eng_string(), "12E-9")
  assert_eq(format_dec(Dec::parse("1234.567"), ",.2f"), "1,234.57")
  assert_eq(Dec::parse("0.125").format(".1%"), "12.5%")
  let ctx = DecCtx::new(prec=20)
  let x = Dec::parse("0.5")
  let s = x.sin_out(ctx~).val
  let c = x.cos_out(ctx~).val
  let t = x.tan_out(ctx~).val
  let one_approx = s.mul_out(s, ctx~).val.add_out(c.mul_out(c, ctx~).val, ctx~).val
  let diff = one_approx.sub_out(Dec::of_int(1), ctx~).val.abs()
  assert_true(diff < Dec::parse("1E-17"))
  let t_diff = t.sub_out(s.div_out(c, ctx~).val, ctx~).val.abs()
  assert_true(t_diff < Dec::parse("1E-17"))
  let at1 = Dec::of_int(1).atan_out(ctx~).val
  assert_true(at1.to_string().has_prefix("0.7853981633974483"))
}

///|
test "NM21 IEEE 754-2019 Decimal64 and Decimal128 DPD & BID codecs" {
  // Exhaustive DPD declet round-trip over all 1000 3-digit triples 000..999.
  for n in 0..<1000 {
    let d = Dec::of_bigint(@bigint.BigInt::from_int(n), exp=-2)
    let enc = encode_dpd64(d)
    assert_eq(enc.length(), 8)
    let dec = decode_dpd64(enc[:])
    assert_true(dec == d)
  }
  let samples : Array[Dec] = [
    Dec::parse("0.00"),
    Dec::parse("-0.0"),
    Dec::parse("1234567890123456E-10"),
    Dec::parse("-9876543210987654E+50"),
    Dec::parse("9.999999999999999E-383"),
    Dec::parse("Inf"),
    Dec::parse("-Inf"),
    Dec::parse("NaN"),
  ]
  for s in samples {
    let b_dpd64 = encode_dpd64(s)
    let b_bid64 = encode_bid64(s)
    assert_eq(b_dpd64.length(), 8)
    assert_eq(b_bid64.length(), 8)
    assert_true(decode_dpd64(b_dpd64[:]) == s)
    assert_true(decode_bid64(b_bid64[:]) == s)
  }
  let big128 : Array[Dec] = [
    Dec::parse("1234567890123456789012345678901234E-20"),
    Dec::parse("-9999999999999999999999999999999999E+1000"),
    Dec::parse("8080808080808080808080808080808080E-500"),
    Dec::parse("Inf"),
    Dec::parse("-Inf"),
    Dec::parse("NaN"),
  ]
  for s in big128 {
    let b_dpd128 = encode_dpd128(s)
    let b_bid128 = encode_bid128(s)
    assert_eq(b_dpd128.length(), 16)
    assert_eq(b_bid128.length(), 16)
    assert_true(decode_dpd128(b_dpd128[:]) == s)
    assert_true(decode_bid128(b_bid128[:]) == s)
  }
}
