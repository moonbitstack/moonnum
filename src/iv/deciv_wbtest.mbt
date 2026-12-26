// Tests for NM17: DecIv full ops, IEEE 1788.1 ICP reverse contractors, and Ball elementary ops.

///|
test "NM17 DecIv arithmetic elementary ops and decoration degradation" {
  let a = DecIv::new(Iv::new(1.0, 2.0))
  let b = DecIv::new(Iv::new(3.0, 4.0))
  let sum = a.add(b)
  assert_true(sum.deco == Deco::Com)
  assert_true(sum.iv.contains(5.0))
  let q = a.div(DecIv::new(Iv::new(-1.0, 1.0)))
  assert_true(q.deco == Deco::Trv)
  let sq = DecIv::new(Iv::new(-1.0, 4.0)).sqrt()
  assert_true(sq.deco == Deco::Trv)
  assert_true(sq.iv.contains(0.0) && sq.iv.contains(2.0))
  let l = DecIv::new(Iv::new(1.0, 3.0)).ln()
  assert_true(l.deco == Deco::Com)
  assert_true(l.iv.contains(@math.ln(2.0)))
  let s = DecIv::new(Iv::new(0.0, 1.0)).sin()
  let c = DecIv::new(Iv::new(0.0, 1.0)).cos()
  assert_true(s.iv.contains(@math.sin(0.5)))
  assert_true(c.iv.contains(@math.cos(0.5)))
  let ab = DecIv::new(Iv::new(-3.0, 2.0)).abs()
  assert_eq(ab.iv.lo, 0.0)
  assert_eq(ab.iv.hi, 3.0)
  let p = DecIv::new(Iv::new(-2.0, 3.0)).sqr()
  assert_eq(p.iv.lo, 0.0)
  assert_true(p.iv.contains(9.0) && p.iv.hi <= 9.00000000000001)
}

///|
test "NM17 IEEE 1788.1 ICP reverse contractors" {
  // rev_add: x + y = z with z=[5,6], x=[0,10], y=[1,2] -> x in [3,5].
  let (ax, ay) = rev_add(
    Iv::new(5.0, 6.0),
    Iv::new(0.0, 10.0),
    Iv::new(1.0, 2.0),
  )
  assert_true(
    ax.contains(3.0) && ax.contains(5.0) && ax.lo >= 2.99 && ax.hi <= 5.01,
  )
  assert_true(ay.contains(1.0) && ay.contains(2.0))
  // rev_sub: x - y = z with z=[3,4], x=[0,10], y=[1,2] -> x in [4,6].
  let (sx, _) = rev_sub(
    Iv::new(3.0, 4.0),
    Iv::new(0.0, 10.0),
    Iv::new(1.0, 2.0),
  )
  assert_true(
    sx.contains(4.0) && sx.contains(6.0) && sx.lo >= 3.99 && sx.hi <= 6.01,
  )
  // rev_mul: x * y = z with z=[8,12], x=[0,10], y=[2,4] -> x in [2,6].
  let (mx, _) = rev_mul(
    Iv::new(8.0, 12.0),
    Iv::new(0.0, 10.0),
    Iv::new(2.0, 4.0),
  )
  assert_true(
    mx.contains(2.0) && mx.contains(6.0) && mx.lo >= 1.99 && mx.hi <= 6.01,
  )
  // rev_mul with 0 in y and 0 in z preserves x.
  let (mx0, _) = rev_mul(
    Iv::new(-1.0, 1.0),
    Iv::new(2.0, 5.0),
    Iv::new(-1.0, 1.0),
  )
  assert_true(mx0 == Iv::new(2.0, 5.0))
  // rev_sqr: x^2 in [4, 9] with x in [-10, -1] -> x in [-3, -2].
  let rsq = rev_sqr(Iv::new(4.0, 9.0), Iv::new(-10.0, -1.0))
  assert_true(rsq.contains(-2.0) && rsq.contains(-3.0) && rsq.hi <= -1.99)
  assert_true(rev_sqr(Iv::new(-4.0, -1.0), Iv::new(-10.0, 10.0)).is_empty())
  // rev_exp: exp(x) in [1, e^2] with x in [-5, 5] -> contains [0, 2].
  let re = rev_exp(Iv::new(1.0, @math.exp(2.0)), Iv::new(-5.0, 5.0))
  assert_true(
    re.contains(0.0) && re.contains(2.0) && re.lo >= -0.01 && re.hi <= 2.01,
  )
  // rev_abs: |x| in [2, 3] with x in [-5, 1] -> [-3, -2].
  let rab = rev_abs(Iv::new(2.0, 3.0), Iv::new(-5.0, 1.0))
  assert_true(rab == Iv::new(-3.0, -2.0))
  // DecIv::rev_sqr degrades decoration to Trv.
  let dsq = DecIv::new(Iv::new(4.0, 9.0)).rev_sqr(
    DecIv::new(Iv::new(1.0, 10.0)),
  )
  assert_true(dsq.deco == Deco::Trv)
  assert_true(dsq.iv.contains(2.0) && dsq.iv.contains(3.0))
}

///|
test "NM17 Ball rigorous arithmetic and elementary ops" {
  let ctx = @moonnum.Context::new(80)
  let x = Ball::new(@moonnum.BigFloat::parse("2.0", context=ctx))
  let y = Ball::new(@moonnum.BigFloat::parse("0.5", context=ctx))
  let sub_b = x.sub(y, ctx~)
  let ref_sub = @moonnum.BigFloat::parse("1.5", context=ctx)
  assert_true(
    ctx.sub(sub_b.mid, sub_b.rad) <= ref_sub &&
    ref_sub <= ctx.add(sub_b.mid, sub_b.rad),
  )
  let div_b = x.div(y, ctx~)
  let ref_div = @moonnum.BigFloat::parse("4.0", context=ctx)
  assert_true(
    ctx.sub(div_b.mid, div_b.rad) <= ref_div &&
    ref_div <= ctx.add(div_b.mid, div_b.rad),
  )
  let hi_ctx = @moonnum.Context::new(160)
  let sq_b = x.sqrt(ctx~)
  let ref_sq = @moonnum.BigFloat::parse("2.0", context=hi_ctx).sqrt(
    context=hi_ctx,
  )
  assert_true(
    hi_ctx.sub(sq_b.mid, sq_b.rad) <= ref_sq &&
    ref_sq <= hi_ctx.add(sq_b.mid, sq_b.rad),
  )
  let exp_b = y.exp(ctx~)
  let ref_exp = @moonnum.BigFloat::parse("0.5", context=hi_ctx).exp(
    context=hi_ctx,
  )
  assert_true(
    hi_ctx.sub(exp_b.mid, exp_b.rad) <= ref_exp &&
    ref_exp <= hi_ctx.add(exp_b.mid, exp_b.rad),
  )
  let ln_b = x.ln(ctx~)
  let ref_ln = @moonnum.BigFloat::parse("2.0", context=hi_ctx).ln(
    context=hi_ctx,
  )
  assert_true(
    hi_ctx.sub(ln_b.mid, ln_b.rad) <= ref_ln &&
    ref_ln <= hi_ctx.add(ln_b.mid, ln_b.rad),
  )
  let sin_b = y.sin(ctx~)
  let ref_sin = @moonnum.BigFloat::parse("0.5", context=hi_ctx).sin(
    context=hi_ctx,
  )
  assert_true(
    hi_ctx.sub(sin_b.mid, sin_b.rad) <= ref_sin &&
    ref_sin <= hi_ctx.add(sin_b.mid, sin_b.rad),
  )
  let cos_b = y.cos(ctx~)
  let ref_cos = @moonnum.BigFloat::parse("0.5", context=hi_ctx).cos(
    context=hi_ctx,
  )
  assert_true(
    hi_ctx.sub(cos_b.mid, cos_b.rad) <= ref_cos &&
    ref_cos <= hi_ctx.add(cos_b.mid, cos_b.rad),
  )
}
