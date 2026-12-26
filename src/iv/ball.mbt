// Arbitrary-precision midpoint-radius ball arithmetic (`Ball`, Arb-style rigorous radius propagation).

///|
/// Arbitrary-precision midpoint-radius ball `mid +/- rad`.
#derive(Eq)
pub(all) struct Ball {
  mid : @moonnum.BigFloat
  rad : @moonnum.BigFloat
}

///|
pub fn Ball::new(
  mid : @moonnum.BigFloat,
  rad~ : @moonnum.BigFloat = @moonnum.BigFloat::zero(),
) -> Ball {
  { mid, rad: rad.abs(), }
}

///|
fn ctx_floor(ctx : @moonnum.Context) -> @moonnum.Context {
  @moonnum.Context::new(ctx.precision, rounding=@moonnum.Rounding::Floor)
}

///|
fn ctx_ceil(ctx : @moonnum.Context) -> @moonnum.Context {
  @moonnum.Context::new(ctx.precision, rounding=@moonnum.Rounding::Ceiling)
}

///|
fn ctx_near(ctx : @moonnum.Context) -> @moonnum.Context {
  @moonnum.Context::new(ctx.precision, rounding=@moonnum.Rounding::Nearest)
}

///|
fn max_bf(a : @moonnum.BigFloat, b : @moonnum.BigFloat) -> @moonnum.BigFloat {
  if a >= b {
    a
  } else {
    b
  }
}

///|
fn ball_invalid(ctx : @moonnum.Context) -> Ball {
  let _ = ctx
  { mid: @moonnum.BigFloat::nan(), rad: @moonnum.BigFloat::infinity(), }
}

///|
/// Build a rigorous ball from lower/upper bounds `(lo, hi)` and midpoint `mid`.
fn from_bounds(
  mid : @moonnum.BigFloat,
  lo : @moonnum.BigFloat,
  hi : @moonnum.BigFloat,
  ctx : @moonnum.Context,
) -> Ball {
  let cu = ctx_ceil(ctx)
  let up = cu.sub(hi, mid).abs()
  let dn = cu.sub(mid, lo).abs()
  let rad = max_bf(up, dn).next_up(context=cu)
  { mid, rad, }
}

///|
pub fn Ball::contains(self : Ball, x : @moonnum.BigFloat) -> Bool {
  if self.mid.is_nan() || self.rad.is_nan() {
    return false
  }
  if self.rad.is_infinite() {
    return true
  }
  (x - self.mid).abs() <= self.rad
}

///|
pub fn Ball::neg(self : Ball) -> Ball {
  { mid: -self.mid, rad: self.rad, }
}

///|
/// Rigorous ball addition with outward-rounded radius propagation.
pub fn Ball::add(
  self : Ball,
  other : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  if self.mid.is_nan() || other.mid.is_nan() {
    return ball_invalid(ctx)
  }
  let cn = ctx_near(ctx)
  let cf = ctx_floor(ctx)
  let cu = ctx_ceil(ctx)
  let mid = cn.add(self.mid, other.mid)
  let m_lo = cf.add(self.mid, other.mid)
  let m_hi = cu.add(self.mid, other.mid)
  let err = max_bf(cu.sub(m_hi, mid), cu.sub(mid, m_lo))
  let rad = cu.add(cu.add(self.rad, other.rad), err)
  { mid, rad, }
}

///|
/// Rigorous ball subtraction `self - other`.
pub fn Ball::sub(
  self : Ball,
  other : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  self.add(other.neg(), ctx~)
}

///|
/// Rigorous ball multiplication `self * other`.
pub fn Ball::mul(
  self : Ball,
  other : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  if self.mid.is_nan() || other.mid.is_nan() {
    return ball_invalid(ctx)
  }
  let cn = ctx_near(ctx)
  let cf = ctx_floor(ctx)
  let cu = ctx_ceil(ctx)
  let mid = cn.mul(self.mid, other.mid)
  let m_lo = cf.mul(self.mid, other.mid)
  let m_hi = cu.mul(self.mid, other.mid)
  let err = max_bf(cu.sub(m_hi, mid), cu.sub(mid, m_lo))
  let r1 = cu.mul(self.mid.abs(), other.rad)
  let r2 = cu.mul(other.mid.abs(), self.rad)
  let r3 = cu.mul(self.rad, other.rad)
  let rad = cu.add(cu.add(cu.add(r1, r2), r3), err)
  { mid, rad, }
}

///|
/// Rigorous ball division `self / other` (returns unbounded NaN ball if `0 in other`).
pub fn Ball::div(
  self : Ball,
  other : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  if self.mid.is_nan() || other.mid.is_nan() {
    return ball_invalid(ctx)
  }
  let cf = ctx_floor(ctx)
  let cu = ctx_ceil(ctx)
  let cn = ctx_near(ctx)
  let b_abs = other.mid.abs()
  let min_b = cf.sub(b_abs, other.rad)
  if min_b.sign() <= 0 {
    return ball_invalid(ctx)
  }
  let mid = cn.div(self.mid, other.mid)
  let m_lo = cf.div(self.mid, other.mid)
  let m_hi = cu.div(self.mid, other.mid)
  let err = max_bf(cu.sub(m_hi, mid), cu.sub(mid, m_lo))
  // |x/y - a/b| <= (ra*|b| + |a|*rb) / (min_b * |b|)
  let num = cu.add(cu.mul(self.rad, b_abs), cu.mul(self.mid.abs(), other.rad))
  let den = cf.mul(min_b, b_abs)
  let prop = cu.div(num, den)
  let rad = cu.add(prop, err)
  { mid, rad, }
}

///|
/// Rigorous ball square root `sqrt(self)`.
pub fn Ball::sqrt(
  self : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  if self.mid.is_nan() {
    return ball_invalid(ctx)
  }
  let cf = ctx_floor(ctx)
  let cu = ctx_ceil(ctx)
  let cn = ctx_near(ctx)
  let a_lo = cf.sub(self.mid, self.rad)
  if a_lo.sign() < 0 {
    return ball_invalid(ctx)
  }
  let a_hi = cu.add(self.mid, self.rad)
  let lo = a_lo.sqrt(context=cf)
  let hi = a_hi.sqrt(context=cu)
  let mid = self.mid.sqrt(context=cn)
  from_bounds(mid, lo, hi, ctx)
}

///|
/// Rigorous ball exponential `exp(self)`.
pub fn Ball::exp(
  self : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  if self.mid.is_nan() {
    return ball_invalid(ctx)
  }
  let cf = ctx_floor(ctx)
  let cu = ctx_ceil(ctx)
  let cn = ctx_near(ctx)
  let a_lo = cf.sub(self.mid, self.rad)
  let a_hi = cu.add(self.mid, self.rad)
  let lo = a_lo.exp(context=cf).next_down(context=cf)
  let hi = a_hi.exp(context=cu).next_up(context=cu)
  let mid = self.mid.exp(context=cn)
  from_bounds(mid, lo, hi, ctx)
}

///|
/// Rigorous ball natural logarithm `ln(self)`.
pub fn Ball::ln(
  self : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  if self.mid.is_nan() {
    return ball_invalid(ctx)
  }
  let cf = ctx_floor(ctx)
  let cu = ctx_ceil(ctx)
  let cn = ctx_near(ctx)
  let a_lo = cf.sub(self.mid, self.rad)
  if a_lo.sign() <= 0 {
    return ball_invalid(ctx)
  }
  let a_hi = cu.add(self.mid, self.rad)
  let lo = a_lo.ln(context=cf).next_down(context=cf)
  let hi = a_hi.ln(context=cu).next_up(context=cu)
  let mid = self.mid.ln(context=cn)
  from_bounds(mid, lo, hi, ctx)
}

///|
/// Rigorous ball sine `sin(self)` using 1-Lipschitz derivative bound `|sin'| <= 1`.
pub fn Ball::sin(
  self : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  if self.mid.is_nan() {
    return ball_invalid(ctx)
  }
  let cf = ctx_floor(ctx)
  let cu = ctx_ceil(ctx)
  let cn = ctx_near(ctx)
  let mid = self.mid.sin(context=cn)
  let m_lo = self.mid.sin(context=cf).next_down(context=cf)
  let m_hi = self.mid.sin(context=cu).next_up(context=cu)
  let err = max_bf(cu.sub(m_hi, mid), cu.sub(mid, m_lo))
  let rad = cu.add(self.rad, err)
  { mid, rad, }
}

///|
/// Rigorous ball cosine `cos(self)` using 1-Lipschitz derivative bound `|cos'| <= 1`.
pub fn Ball::cos(
  self : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  if self.mid.is_nan() {
    return ball_invalid(ctx)
  }
  let cf = ctx_floor(ctx)
  let cu = ctx_ceil(ctx)
  let cn = ctx_near(ctx)
  let mid = self.mid.cos(context=cn)
  let m_lo = self.mid.cos(context=cf).next_down(context=cf)
  let m_hi = self.mid.cos(context=cu).next_up(context=cu)
  let err = max_bf(cu.sub(m_hi, mid), cu.sub(mid, m_lo))
  let rad = cu.add(self.rad, err)
  { mid, rad, }
}
