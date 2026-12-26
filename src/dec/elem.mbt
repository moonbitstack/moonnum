// Decimal FMA, elementary, and trigonometric functions.

///|
/// Fused multiply-add `(self * a) + b` with a single rounding.
pub fn Dec::fma_out(
  self : Dec,
  a : Dec,
  b : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite ||
    a.kind != @moonnum.Kind::Finite ||
    b.kind != @moonnum.Kind::Finite {
    let p = self.mul_out(a, ctx~)
    return p.val.add_out(b, ctx~)
  }
  let psgn = self.sign * a.sign
  let pcoeff = self.coeff * a.coeff
  let pexp = self.exp + a.exp
  let min_exp = if pexp < b.exp { pexp } else { b.exp }
  let sa = (if psgn < 0 { -pcoeff } else { pcoeff }) * pow10(pexp - min_exp)
  let sb = (if b.sign < 0 { -b.coeff } else { b.coeff }) *
    pow10(b.exp - min_exp)
  let sum = sa + sb
  let sgn = if sum < 0N { -1 } else { 1 }
  finalize(sgn, if sum < 0N { -sum } else { sum }, min_exp, ctx)
}

///|
/// Square root using exact integer root on scaled significand.
pub fn Dec::sqrt_out(self : Dec, ctx~ : DecCtx = default_ctx) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite {
    match self.kind {
      @moonnum.Kind::PositiveInfinity => return @flag.Out::exact(self)
      _ => return dec_nan(@flag.invalid)
    }
  }
  if self.sign < 0 && !self.coeff.is_zero() {
    return dec_nan(@flag.invalid)
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact(Dec::zero())
  }
  let mut scale_exp = self.exp - 2 * (ctx.prec + 2)
  if (scale_exp & 1) != 0 {
    scale_exp -= 1
  }
  let shift = self.exp - scale_exp
  let scaled = self.coeff * pow10(shift)
  let root = try! @moonnum.isqrt(scaled)
  let inx = root * root != scaled
  let out = finalize(1, root, scale_exp / 2, ctx)
  if inx {
    { val: out.val, flags: out.flags.merge(@flag.inexact), }
  } else {
    out
  }
}

///|
fn dec_from_bigfloat(bf : @moonnum.BigFloat, ctx : DecCtx) -> @flag.Out[Dec] {
  match bf.kind() {
    @moonnum.Kind::NotANumber => dec_nan(@flag.invalid)
    @moonnum.Kind::PositiveInfinity =>
      @flag.Out::with_flags(dec_inf(1), @flag.overflow.merge(@flag.inexact))
    @moonnum.Kind::NegativeInfinity =>
      @flag.Out::with_flags(dec_inf(-1), @flag.overflow.merge(@flag.inexact))
    @moonnum.Kind::Finite => {
      let digits = ctx.prec + 12
      let s = bf.to_significant(digits)
      let parsed = try! Dec::parse(s)
      let out = finalize(parsed.sign, parsed.coeff, parsed.exp, ctx)
      { val: out.val, flags: out.flags.merge(@flag.inexact), }
    }
  }
}

///|
/// Decimal `exp(self)` rounded under `ctx`.
pub fn Dec::exp_out(self : Dec, ctx~ : DecCtx = default_ctx) -> @flag.Out[Dec] {
  match self.kind {
    @moonnum.Kind::NotANumber => return dec_nan(@flag.invalid)
    @moonnum.Kind::PositiveInfinity => return @flag.Out::exact(dec_inf(1))
    @moonnum.Kind::NegativeInfinity => return @flag.Out::exact(Dec::zero())
    @moonnum.Kind::Finite => ()
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact(Dec::of_int(1))
  }
  let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
  let bf = try! @moonnum.BigFloat::parse(self.to_string(), context=bf_ctx)
  dec_from_bigfloat(bf.exp(context=bf_ctx), ctx)
}

///|
/// Decimal `exp(self) - 1` avoiding catastrophic cancellation near `0`.
pub fn Dec::expm1_out(
  self : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  match self.kind {
    @moonnum.Kind::NotANumber => return dec_nan(@flag.invalid)
    @moonnum.Kind::PositiveInfinity => return @flag.Out::exact(dec_inf(1))
    @moonnum.Kind::NegativeInfinity => return @flag.Out::exact(Dec::of_int(-1))
    @moonnum.Kind::Finite => ()
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact(Dec::zero())
  }
  let adj_exp = self.exp + count_digits(self.coeff) - 1
  if adj_exp <= -3 {
    let work = DecCtx::new(
      prec=ctx.prec + 12,
      round=@moonnum.Rounding::Nearest,
      emin=ctx.emin - 64,
      emax=ctx.emax + 64,
    )
    let mut term = self
    let mut sum = self
    let mut k = 2
    while k <= ctx.prec + 16 {
      term = term.mul_out(self, ctx=work).val.div_out(Dec::of_int(k), ctx=work).val
      if term.coeff.is_zero() {
        break
      }
      let next = sum.add_out(term, ctx=work).val
      if next == sum {
        break
      }
      sum = next
      k += 1
    }
    let out = finalize(sum.sign, sum.coeff, sum.exp, ctx)
    return { val: out.val, flags: out.flags.merge(@flag.inexact), }
  }
  let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
  let bf = try! @moonnum.BigFloat::parse(self.to_string(), context=bf_ctx)
  dec_from_bigfloat(bf.expm1(context=bf_ctx), ctx)
}

///|
/// Decimal natural logarithm `ln(self)` rounded under `ctx`.
pub fn Dec::ln_out(self : Dec, ctx~ : DecCtx = default_ctx) -> @flag.Out[Dec] {
  match self.kind {
    @moonnum.Kind::NotANumber | @moonnum.Kind::NegativeInfinity =>
      return dec_nan(@flag.invalid)
    @moonnum.Kind::PositiveInfinity => return @flag.Out::exact(dec_inf(1))
    @moonnum.Kind::Finite => ()
  }
  if self.coeff.is_zero() {
    return @flag.Out::with_flags(dec_inf(-1), @flag.div_zero)
  }
  if self.sign < 0 {
    return dec_nan(@flag.invalid)
  }
  if self.sign > 0 &&
    self.coeff == pow10(if self.exp < 0 { -self.exp } else { 0 }) &&
    self.exp <= 0 {
    return @flag.Out::exact(Dec::zero())
  }
  let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
  let bf = try! @moonnum.BigFloat::parse(self.to_string(), context=bf_ctx)
  dec_from_bigfloat(bf.ln(context=bf_ctx), ctx)
}

///|
/// Decimal `ln(1 + self)` avoiding catastrophic cancellation near `0`.
pub fn Dec::log1p_out(
  self : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  match self.kind {
    @moonnum.Kind::NotANumber | @moonnum.Kind::NegativeInfinity =>
      return dec_nan(@flag.invalid)
    @moonnum.Kind::PositiveInfinity => return @flag.Out::exact(dec_inf(1))
    @moonnum.Kind::Finite => ()
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact(Dec::zero())
  }
  let adj_exp = self.exp + count_digits(self.coeff) - 1
  if adj_exp <= -3 {
    let work = DecCtx::new(
      prec=ctx.prec + 12,
      round=@moonnum.Rounding::Nearest,
      emin=ctx.emin - 64,
      emax=ctx.emax + 64,
    )
    let mut pow_x = self
    let mut sum = self
    let mut k = 2
    while k <= ctx.prec + 16 {
      pow_x = pow_x.mul_out(self, ctx=work).val.neg()
      if pow_x.coeff.is_zero() {
        break
      }
      let term = pow_x.div_out(Dec::of_int(k), ctx=work).val
      let next = sum.add_out(term, ctx=work).val
      if next == sum {
        break
      }
      sum = next
      k += 1
    }
    let out = finalize(sum.sign, sum.coeff, sum.exp, ctx)
    return { val: out.val, flags: out.flags.merge(@flag.inexact), }
  }
  let one_plus = Dec::of_int(1).add_out(
      self,
      ctx=DecCtx::new(prec=ctx.prec + 18),
    ).val
  if one_plus.coeff.is_zero() {
    return @flag.Out::with_flags(dec_inf(-1), @flag.div_zero)
  }
  if one_plus.sign < 0 {
    return dec_nan(@flag.invalid)
  }
  let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
  let bf = try! @moonnum.BigFloat::parse(self.to_string(), context=bf_ctx)
  dec_from_bigfloat(bf.log1p(context=bf_ctx), ctx)
}

///|
/// Decimal `sin(self)` rounded under `ctx`.
pub fn Dec::sin_out(self : Dec, ctx~ : DecCtx = default_ctx) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite {
    return dec_nan(@flag.invalid)
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact({ ..self, coeff: 0N, exp: 0, })
  }
  let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
  let bf = try! @moonnum.BigFloat::parse(self.to_string(), context=bf_ctx)
  dec_from_bigfloat(bf.sin(context=bf_ctx), ctx)
}

///|
/// Decimal `cos(self)` rounded under `ctx`.
pub fn Dec::cos_out(self : Dec, ctx~ : DecCtx = default_ctx) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite {
    return dec_nan(@flag.invalid)
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact(Dec::of_int(1))
  }
  let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
  let bf = try! @moonnum.BigFloat::parse(self.to_string(), context=bf_ctx)
  dec_from_bigfloat(bf.cos(context=bf_ctx), ctx)
}

///|
/// Decimal `tan(self)` rounded under `ctx`.
pub fn Dec::tan_out(self : Dec, ctx~ : DecCtx = default_ctx) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite {
    return dec_nan(@flag.invalid)
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact({ ..self, coeff: 0N, exp: 0, })
  }
  let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
  let bf = try! @moonnum.BigFloat::parse(self.to_string(), context=bf_ctx)
  dec_from_bigfloat(bf.tan(context=bf_ctx), ctx)
}

///|
/// Decimal `atan(self)` rounded under `ctx`.
pub fn Dec::atan_out(self : Dec, ctx~ : DecCtx = default_ctx) -> @flag.Out[Dec] {
  match self.kind {
    @moonnum.Kind::NotANumber => return dec_nan(@flag.invalid)
    @moonnum.Kind::PositiveInfinity => {
      let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
      let half_pi = bf_ctx.div(
        @moonnum.BigFloat::pi(context=bf_ctx),
        @moonnum.BigFloat::of_int(2, context=bf_ctx),
      )
      return dec_from_bigfloat(half_pi, ctx)
    }
    @moonnum.Kind::NegativeInfinity => {
      let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
      let half_pi = bf_ctx.div(
        @moonnum.BigFloat::pi(context=bf_ctx),
        @moonnum.BigFloat::of_int(2, context=bf_ctx),
      )
      return dec_from_bigfloat(-half_pi, ctx)
    }
    @moonnum.Kind::Finite => ()
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact({ ..self, coeff: 0N, exp: 0, })
  }
  let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
  let bf = try! @moonnum.BigFloat::parse(self.to_string(), context=bf_ctx)
  dec_from_bigfloat(bf.atan(context=bf_ctx), ctx)
}
