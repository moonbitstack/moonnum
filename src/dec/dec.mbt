// Arbitrary-precision decimal floating point (`Dec`) core operations, formatting, Compare, and Hash.

///|
/// Arbitrary-precision decimal floating point: `(-1)^sign * coeff * 10^exp`.
#derive(Eq)
pub struct Dec {
  sign : Int32
  coeff : @bigint.BigInt
  exp : Int32
  kind : @moonnum.Kind
}

///|
pub fn Dec::zero() -> Dec {
  { sign: 1, coeff: 0N, exp: 0, kind: @moonnum.Kind::Finite, }
}

///|
pub fn Dec::of_int(x : Int32) -> Dec {
  if x < 0 {
    {
      sign: -1,
      coeff: @bigint.BigInt::from_int(-x),
      exp: 0,
      kind: @moonnum.Kind::Finite,
    }
  } else {
    {
      sign: 1,
      coeff: @bigint.BigInt::from_int(x),
      exp: 0,
      kind: @moonnum.Kind::Finite,
    }
  }
}

///|
pub fn Dec::of_bigint(x : @bigint.BigInt, exp~ : Int32 = 0) -> Dec {
  if x < 0N {
    { sign: -1, coeff: -x, exp, kind: @moonnum.Kind::Finite, }
  } else {
    { sign: 1, coeff: x, exp, kind: @moonnum.Kind::Finite, }
  }
}

///|
pub fn Dec::neg(self : Dec) -> Dec {
  let k = match self.kind {
    @moonnum.Kind::PositiveInfinity => @moonnum.Kind::NegativeInfinity
    @moonnum.Kind::NegativeInfinity => @moonnum.Kind::PositiveInfinity
    other => other
  }
  { sign: -self.sign, coeff: self.coeff, exp: self.exp, kind: k, }
}

///|
pub fn Dec::abs(self : Dec) -> Dec {
  if self.sign < 0 {
    self.neg()
  } else {
    self
  }
}

///|
/// Strip insignificant trailing zeros after rounding under `ctx`.
pub fn Dec::normalize(
  self : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite {
    return @flag.Out::exact(self)
  }
  let rounded = finalize(self.sign, self.coeff, self.exp, ctx)
  if rounded.val.kind != @moonnum.Kind::Finite {
    return rounded
  }
  if rounded.val.coeff.is_zero() {
    return @flag.Out::with_flags(
      {
        sign: rounded.val.sign,
        coeff: 0N,
        exp: 0,
        kind: @moonnum.Kind::Finite,
      },
      rounded.flags,
    )
  }
  let mut c = rounded.val.coeff
  let mut e = rounded.val.exp
  while c % 10N == 0N && e < ctx.emax {
    c = c / 10N
    e += 1
  }
  @flag.Out::with_flags(
    { sign: rounded.val.sign, coeff: c, exp: e, kind: @moonnum.Kind::Finite, },
    rounded.flags,
  )
}

///|
/// Rescale `self` to exact exponent `exp` using `ctx` rounding mode.
pub fn Dec::rescale(
  self : Dec,
  exp : Int32,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  self.quantize_out(
    { sign: 1, coeff: 1N, exp, kind: @moonnum.Kind::Finite, },
    ctx~,
  )
}

///|
pub fn Dec::add_out(
  self : Dec,
  other : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite || other.kind != @moonnum.Kind::Finite {
    if self.kind == @moonnum.Kind::NotANumber ||
      other.kind == @moonnum.Kind::NotANumber {
      return dec_nan(@flag.invalid)
    }
    if self.kind != @moonnum.Kind::Finite &&
      other.kind != @moonnum.Kind::Finite &&
      self.kind != other.kind {
      return dec_nan(@flag.invalid)
    }
    return @flag.Out::exact(
      if self.kind != @moonnum.Kind::Finite {
        self
      } else {
        other
      },
    )
  }
  let min_exp = if self.exp < other.exp { self.exp } else { other.exp }
  let a = self.coeff * pow10(self.exp - min_exp)
  let b = other.coeff * pow10(other.exp - min_exp)
  let sum = (if self.sign < 0 { -a } else { a }) +
    (if other.sign < 0 { -b } else { b })
  let sgn = if sum < 0N {
    -1
  } else if sum.is_zero() && self.sign < 0 && other.sign < 0 {
    -1
  } else {
    1
  }
  finalize(sgn, if sum < 0N { -sum } else { sum }, min_exp, ctx)
}

///|
pub fn Dec::add(self : Dec, other : Dec) -> Dec {
  self.add_out(other).val
}

///|
pub fn Dec::sub_out(
  self : Dec,
  other : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  self.add_out(other.neg(), ctx~)
}

///|
pub fn Dec::sub(self : Dec, other : Dec) -> Dec {
  self.sub_out(other).val
}

///|
pub fn Dec::mul_out(
  self : Dec,
  other : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite || other.kind != @moonnum.Kind::Finite {
    if self.kind == @moonnum.Kind::NotANumber ||
      other.kind == @moonnum.Kind::NotANumber {
      return dec_nan(@flag.invalid)
    }
    if (self.kind == @moonnum.Kind::Finite && self.coeff.is_zero()) ||
      (other.kind == @moonnum.Kind::Finite && other.coeff.is_zero()) {
      return dec_nan(@flag.invalid)
    }
    return @flag.Out::exact(dec_inf(self.sign * other.sign))
  }
  finalize(
    self.sign * other.sign,
    self.coeff * other.coeff,
    self.exp + other.exp,
    ctx,
  )
}

///|
pub fn Dec::mul(self : Dec, other : Dec) -> Dec {
  self.mul_out(other).val
}

///|
pub fn Dec::div_out(
  self : Dec,
  other : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite || other.kind != @moonnum.Kind::Finite {
    return dec_nan(@flag.invalid)
  }
  let sgn = self.sign * other.sign
  if other.coeff.is_zero() {
    if self.coeff.is_zero() {
      return dec_nan(@flag.invalid)
    }
    return @flag.Out::with_flags(dec_inf(sgn), @flag.div_zero)
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact({
      sign: sgn,
      coeff: 0N,
      exp: self.exp - other.exp,
      kind: @moonnum.Kind::Finite,
    })
  }
  let extra = ctx.prec + count_digits(other.coeff) + 2
  let num = self.coeff * pow10(extra)
  let q = num / other.coeff
  let rem = num % other.coeff
  let (rq, inx) = round_coeff(sgn, q, rem, other.coeff, ctx.round)
  let out = finalize(sgn, rq, self.exp - other.exp - extra, ctx)
  if inx {
    { val: out.val, flags: out.flags.merge(@flag.inexact), }
  } else {
    out
  }
}

///|
pub fn Dec::div(self : Dec, other : Dec) -> Dec {
  self.div_out(other).val
}

///|
/// Quantize `self` to match the exponent of `target`.
pub fn Dec::quantize_out(
  self : Dec,
  target : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite || target.kind != @moonnum.Kind::Finite {
    return dec_nan(@flag.invalid)
  }
  if self.exp == target.exp {
    return @flag.Out::exact(self)
  }
  if self.exp > target.exp {
    let shift = self.exp - target.exp
    return finalize(self.sign, self.coeff * pow10(shift), target.exp, ctx)
  }
  let shift = target.exp - self.exp
  let d = pow10(shift)
  let q = self.coeff / d
  let rem = self.coeff % d
  let (rq, inx) = round_coeff(self.sign, q, rem, d, ctx.round)
  @flag.Out::with_flags(
    {
      sign: self.sign,
      coeff: rq,
      exp: target.exp,
      kind: @moonnum.Kind::Finite,
    },
    if inx {
      @flag.inexact
    } else {
      @flag.none
    },
  )
}

///|
pub impl Compare for Dec with fn compare(self, other) {
  match (self.kind, other.kind) {
    (@moonnum.Kind::NotANumber, @moonnum.Kind::NotANumber) => 0
    (@moonnum.Kind::NotANumber, _) => 1
    (_, @moonnum.Kind::NotANumber) => -1
    (@moonnum.Kind::PositiveInfinity, @moonnum.Kind::PositiveInfinity) => 0
    (@moonnum.Kind::NegativeInfinity, @moonnum.Kind::NegativeInfinity) => 0
    (@moonnum.Kind::PositiveInfinity, _) => 1
    (_, @moonnum.Kind::PositiveInfinity) => -1
    (@moonnum.Kind::NegativeInfinity, _) => -1
    (_, @moonnum.Kind::NegativeInfinity) => 1
    (@moonnum.Kind::Finite, @moonnum.Kind::Finite) => {
      if self.coeff.is_zero() && other.coeff.is_zero() {
        return 0
      }
      if self.coeff.is_zero() {
        return if other.sign < 0 { 1 } else { -1 }
      }
      if other.coeff.is_zero() {
        return if self.sign < 0 { -1 } else { 1 }
      }
      if self.sign != other.sign {
        return if self.sign < 0 { -1 } else { 1 }
      }
      let min_exp = if self.exp < other.exp { self.exp } else { other.exp }
      let a = self.coeff * pow10(self.exp - min_exp)
      let b = other.coeff * pow10(other.exp - min_exp)
      let ord = a.compare(b)
      if self.sign < 0 {
        -ord
      } else {
        ord
      }
    }
  }
}

///|
pub impl Hash for Dec with fn hash_combine(self, hasher) {
  match self.kind {
    @moonnum.Kind::NotANumber => hasher.combine_int(0x7F00_0001)
    @moonnum.Kind::PositiveInfinity => hasher.combine_int(0x7F00_0002)
    @moonnum.Kind::NegativeInfinity => hasher.combine_int(0x7F00_0003)
    @moonnum.Kind::Finite =>
      if self.coeff.is_zero() {
        hasher.combine_int(0)
      } else {
        let mut c = self.coeff
        let mut e = self.exp
        while c % 10N == 0N {
          c = c / 10N
          e += 1
        }
        hasher.combine_int(self.sign)
        hasher.combine(c)
        hasher.combine_int(e)
      }
  }
}

///|
pub impl Add for Dec with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for Dec with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl Mul for Dec with fn mul(self, other) {
  self.mul(other)
}

///|
pub impl Div for Dec with fn div(self, other) {
  self.div(other)
}

///|
pub impl Neg for Dec with fn neg(self) {
  self.neg()
}

///|
pub impl Show for Dec with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub extend Dec with Compare::{compare, lt, le, gt, ge}

///|
pub extend Dec with Hash::{hash_combine, hash}
