// Arbitrary-precision decimal floating point (`Dec`) and `DecCtx`.

///|
/// Execution context for decimal arithmetic: precision (digits), rounding mode,
/// and exponent bounds.
#derive(Eq)
pub(all) struct DecCtx {
  prec : Int32
  round : @moonnum.Rounding
  emin : Int32
  emax : Int32
}

///|
pub let default_ctx : DecCtx = {
  prec: 28,
  round: @moonnum.Rounding::Nearest,
  emin: -999999,
  emax: 999999,
}

///|
pub fn DecCtx::new(
  prec~ : Int32 = 28,
  round~ : @moonnum.Rounding = @moonnum.Rounding::Nearest,
  emin~ : Int32 = -999999,
  emax~ : Int32 = 999999,
) -> DecCtx {
  { prec, round, emin, emax, }
}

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
fn pow10(n : Int32) -> @bigint.BigInt {
  let ten = @bigint.BigInt::from_int(10)
  let mut res = @bigint.BigInt::from_int(1)
  let mut base = ten
  let mut k = n
  while k > 0 {
    if (k & 1) == 1 {
      res = res * base
    }
    base = base * base
    k = k >> 1
  }
  res
}

///|
fn count_digits(x : @bigint.BigInt) -> Int32 {
  if x.is_zero() {
    return 1
  }
  x.to_string().length()
}

///|
fn round_coeff(
  sign : Int32,
  q : @bigint.BigInt,
  rem : @bigint.BigInt,
  den : @bigint.BigInt,
  mode : @moonnum.Rounding,
) -> (@bigint.BigInt, Bool) {
  if rem.is_zero() {
    return (q, false)
  }
  let cmp = (rem << 1).compare(den)
  let inc = match mode {
    @moonnum.Rounding::Down => false
    @moonnum.Rounding::Up => true
    @moonnum.Rounding::Ceiling => sign == 1
    @moonnum.Rounding::Floor => sign == -1
    @moonnum.Rounding::Nearest =>
      if cmp > 0 {
        true
      } else if cmp < 0 {
        false
      } else {
        q % @bigint.BigInt::from_int(2) != @bigint.BigInt::from_int(0)
      }
  }
  (if inc { q + @bigint.BigInt::from_int(1) } else { q }, true)
}

///|
fn finalize(
  sign : Int32,
  coeff0 : @bigint.BigInt,
  exp0 : Int32,
  ctx : DecCtx,
) -> @flag.Out[Dec] {
  if coeff0.is_zero() {
    return @flag.Out::exact({
      sign,
      coeff: @bigint.BigInt::from_int(0),
      exp: exp0,
      kind: @moonnum.Kind::Finite,
    })
  }
  let mut coeff = coeff0
  let mut exp = exp0
  let mut fl = @flag.none
  let digits = count_digits(coeff)
  if digits > ctx.prec {
    let shift = digits - ctx.prec
    let d = pow10(shift)
    let q = coeff / d
    let rem = coeff % d
    let (rq, inx) = round_coeff(sign, q, rem, d, ctx.round)
    coeff = rq
    exp += shift
    if inx {
      fl = fl.merge(@flag.inexact)
    }
    if count_digits(coeff) > ctx.prec {
      coeff = coeff / @bigint.BigInt::from_int(10)
      exp += 1
    }
  }
  let adj_exp = exp + count_digits(coeff) - 1
  if adj_exp > ctx.emax {
    let inf_kind = if sign < 0 {
      @moonnum.Kind::NegativeInfinity
    } else {
      @moonnum.Kind::PositiveInfinity
    }
    return @flag.Out::with_flags(
      { sign, coeff: @bigint.BigInt::from_int(0), exp: 0, kind: inf_kind, },
      fl.merge(@flag.overflow).merge(@flag.inexact),
    )
  }
  if adj_exp < ctx.emin {
    fl = fl.merge(@flag.subnormal)
    let etiny = ctx.emin - ctx.prec + 1
    if exp < etiny {
      let shift = etiny - exp
      let d = pow10(shift)
      let q = coeff / d
      let rem = coeff % d
      let (rq, inx) = round_coeff(sign, q, rem, d, ctx.round)
      coeff = rq
      exp = etiny
      if inx {
        fl = fl.merge(@flag.underflow).merge(@flag.inexact)
      }
    }
  }
  @flag.Out::with_flags({ sign, coeff, exp, kind: @moonnum.Kind::Finite, }, fl)
}

///|
pub fn Dec::zero() -> Dec {
  {
    sign: 1,
    coeff: @bigint.BigInt::from_int(0),
    exp: 0,
    kind: @moonnum.Kind::Finite,
  }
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
  if x < @bigint.BigInt::from_int(0) {
    { sign: -1, coeff: -x, exp, kind: @moonnum.Kind::Finite, }
  } else {
    { sign: 1, coeff: x, exp, kind: @moonnum.Kind::Finite, }
  }
}

///|
pub fn Dec::parse(s : StringView) -> Dec raise @moonnum.Refused {
  let raw = s.to_owned().trim().to_owned()
  if raw.length() == 0 {
    raise @moonnum.Refused::Malformed(at=0, reason="empty decimal")
  }
  let low = raw.to_lower()
  if low == "nan" || low == "+nan" || low == "-nan" {
    return {
      sign: 1,
      coeff: @bigint.BigInt::from_int(0),
      exp: 0,
      kind: @moonnum.Kind::NotANumber,
    }
  }
  if low == "inf" || low == "+inf" || low == "infinity" || low == "+infinity" {
    return {
      sign: 1,
      coeff: @bigint.BigInt::from_int(0),
      exp: 0,
      kind: @moonnum.Kind::PositiveInfinity,
    }
  }
  if low == "-inf" || low == "-infinity" {
    return {
      sign: -1,
      coeff: @bigint.BigInt::from_int(0),
      exp: 0,
      kind: @moonnum.Kind::NegativeInfinity,
    }
  }
  let mut idx = 0
  let mut sign = 1
  if raw[0] == '-' {
    sign = -1
    idx = 1
  } else if raw[0] == '+' {
    idx = 1
  }
  let mut exp_part = 0
  let mut exp_pos = raw.length()
  for i = idx; i < raw.length(); i = i + 1 {
    if raw[i] == 'e' || raw[i] == 'E' {
      exp_pos = i
      break
    }
  }
  if exp_pos < raw.length() {
    let e_str = raw.clamped_view(start=exp_pos + 1).to_owned()
    exp_part = @moonnum.parse_int(e_str, base=10).to_int()
  }
  let mant = raw.clamped_view(start=idx, end=exp_pos).to_owned()
  let digits = StringBuilder()
  let mut frac_digits = 0
  let mut seen_dot = false
  for i = 0; i < mant.length(); i = i + 1 {
    let ch = mant[i]
    if ch == '.' {
      if seen_dot {
        raise @moonnum.Refused::Malformed(
          at=i,
          reason="duplicate decimal point",
        )
      }
      seen_dot = true
    } else if ch == '_' {
      continue
    } else if ch >= '0' && ch <= '9' {
      digits.write_char(ch.unsafe_to_char())
      if seen_dot {
        frac_digits += 1
      }
    } else {
      raise @moonnum.Refused::Malformed(at=i, reason="invalid decimal digit")
    }
  }
  let d_str = digits.to_string()
  if d_str.length() == 0 {
    raise @moonnum.Refused::Malformed(at=0, reason="no digits in decimal")
  }
  let coeff = @moonnum.parse_int(d_str, base=10)
  { sign, coeff, exp: exp_part - frac_digits, kind: @moonnum.Kind::Finite, }
}

///|
pub fn Dec::to_string(self : Dec) -> String {
  match self.kind {
    @moonnum.Kind::NotANumber => return "NaN"
    @moonnum.Kind::PositiveInfinity => return "Infinity"
    @moonnum.Kind::NegativeInfinity => return "-Infinity"
    @moonnum.Kind::Finite => ()
  }
  let prefix = if self.sign < 0 { "-" } else { "" }
  let s = self.coeff.to_string()
  if self.exp == 0 {
    return prefix + s
  }
  if self.exp < 0 {
    let k = -self.exp
    if k < s.length() {
      let split = s.length() - k
      return prefix +
        s.clamped_view(end=split).to_owned() +
        "." +
        s.clamped_view(start=split).to_owned()
    }
    let zeros = String::make(k - s.length(), '0')
    return prefix + "0." + zeros + s
  }
  prefix + s + "E+" + self.exp.to_string()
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
pub fn Dec::add_out(
  self : Dec,
  other : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  if self.kind != @moonnum.Kind::Finite || other.kind != @moonnum.Kind::Finite {
    if self.kind == @moonnum.Kind::NotANumber ||
      other.kind == @moonnum.Kind::NotANumber {
      return @flag.Out::with_flags(
        {
          sign: 1,
          coeff: @bigint.BigInt::from_int(0),
          exp: 0,
          kind: @moonnum.Kind::NotANumber,
        },
        @flag.invalid,
      )
    }
    if self.kind != @moonnum.Kind::Finite &&
      other.kind != @moonnum.Kind::Finite &&
      self.kind != other.kind {
      return @flag.Out::with_flags(
        {
          sign: 1,
          coeff: @bigint.BigInt::from_int(0),
          exp: 0,
          kind: @moonnum.Kind::NotANumber,
        },
        @flag.invalid,
      )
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
  let sa = if self.sign < 0 { -a } else { a }
  let sb = if other.sign < 0 { -b } else { b }
  let sum = sa + sb
  let sgn = if sum < @bigint.BigInt::from_int(0) { -1 } else { 1 }
  finalize(
    sgn,
    if sum < @bigint.BigInt::from_int(0) {
      -sum
    } else {
      sum
    },
    min_exp,
    ctx,
  )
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
    return @flag.Out::with_flags(
      {
        sign: 1,
        coeff: @bigint.BigInt::from_int(0),
        exp: 0,
        kind: @moonnum.Kind::NotANumber,
      },
      @flag.invalid,
    )
  }
  let sgn = self.sign * other.sign
  finalize(sgn, self.coeff * other.coeff, self.exp + other.exp, ctx)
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
    return @flag.Out::with_flags(
      {
        sign: 1,
        coeff: @bigint.BigInt::from_int(0),
        exp: 0,
        kind: @moonnum.Kind::NotANumber,
      },
      @flag.invalid,
    )
  }
  let sgn = self.sign * other.sign
  if other.coeff.is_zero() {
    if self.coeff.is_zero() {
      return @flag.Out::with_flags(
        {
          sign: 1,
          coeff: @bigint.BigInt::from_int(0),
          exp: 0,
          kind: @moonnum.Kind::NotANumber,
        },
        @flag.invalid,
      )
    }
    let inf_kind = if sgn < 0 {
      @moonnum.Kind::NegativeInfinity
    } else {
      @moonnum.Kind::PositiveInfinity
    }
    return @flag.Out::with_flags(
      { sign: sgn, coeff: @bigint.BigInt::from_int(0), exp: 0, kind: inf_kind, },
      @flag.div_zero,
    )
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact({
      sign: sgn,
      coeff: @bigint.BigInt::from_int(0),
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
/// Square root using exact integer root on scaled significand.
pub fn Dec::sqrt_out(self : Dec, ctx~ : DecCtx = default_ctx) -> @flag.Out[Dec] {
  if self.sign < 0 && !self.coeff.is_zero() {
    return @flag.Out::with_flags(
      {
        sign: 1,
        coeff: @bigint.BigInt::from_int(0),
        exp: 0,
        kind: @moonnum.Kind::NotANumber,
      },
      @flag.invalid,
    )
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
/// Fused multiply-add `(self * a) + b` with a single rounding.
pub fn Dec::fma_out(
  self : Dec,
  a : Dec,
  b : Dec,
  ctx~ : DecCtx = default_ctx,
) -> @flag.Out[Dec] {
  let wide_ctx = DecCtx::new(
    prec=ctx.prec * 2 + 16,
    round=ctx.round,
    emin=ctx.emin,
    emax=ctx.emax,
  )
  let prod = self.mul_out(a, ctx=wide_ctx)
  let sum = prod.val.add_out(b, ctx~)
  { val: sum.val, flags: prod.flags.merge(sum.flags), }
}

///|
fn dec_nan(flags : @flag.Flags) -> @flag.Out[Dec] {
  @flag.Out::with_flags(
    {
      sign: 1,
      coeff: @bigint.BigInt::from_int(0),
      exp: 0,
      kind: @moonnum.Kind::NotANumber,
    },
    flags,
  )
}

///|
fn dec_from_bigfloat(bf : @moonnum.BigFloat, ctx : DecCtx) -> @flag.Out[Dec] {
  match bf.kind() {
    @moonnum.Kind::NotANumber => dec_nan(@flag.invalid)
    @moonnum.Kind::PositiveInfinity =>
      @flag.Out::with_flags(
        {
          sign: 1,
          coeff: @bigint.BigInt::from_int(0),
          exp: 0,
          kind: @moonnum.Kind::PositiveInfinity,
        },
        @flag.overflow.merge(@flag.inexact),
      )
    @moonnum.Kind::NegativeInfinity =>
      @flag.Out::with_flags(
        {
          sign: -1,
          coeff: @bigint.BigInt::from_int(0),
          exp: 0,
          kind: @moonnum.Kind::NegativeInfinity,
        },
        @flag.overflow.merge(@flag.inexact),
      )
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
    @moonnum.Kind::PositiveInfinity =>
      return @flag.Out::exact({
        sign: 1,
        coeff: @bigint.BigInt::from_int(0),
        exp: 0,
        kind: @moonnum.Kind::PositiveInfinity,
      })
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
    @moonnum.Kind::PositiveInfinity =>
      return @flag.Out::exact({
        sign: 1,
        coeff: @bigint.BigInt::from_int(0),
        exp: 0,
        kind: @moonnum.Kind::PositiveInfinity,
      })
    @moonnum.Kind::NegativeInfinity => return @flag.Out::exact(Dec::of_int(-1))
    @moonnum.Kind::Finite => ()
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact(Dec::zero())
  }
  let adj_exp = self.exp + count_digits(self.coeff) - 1
  if adj_exp <= -3 {
    // Pure decimal Taylor series x + x^2/2! + x^3/3! + ... avoids any base-2 drift.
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
    @moonnum.Kind::PositiveInfinity =>
      return @flag.Out::exact({
        sign: 1,
        coeff: @bigint.BigInt::from_int(0),
        exp: 0,
        kind: @moonnum.Kind::PositiveInfinity,
      })
    @moonnum.Kind::Finite => ()
  }
  if self.coeff.is_zero() {
    return @flag.Out::with_flags(
      {
        sign: -1,
        coeff: @bigint.BigInt::from_int(0),
        exp: 0,
        kind: @moonnum.Kind::NegativeInfinity,
      },
      @flag.div_zero,
    )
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
    @moonnum.Kind::PositiveInfinity =>
      return @flag.Out::exact({
        sign: 1,
        coeff: @bigint.BigInt::from_int(0),
        exp: 0,
        kind: @moonnum.Kind::PositiveInfinity,
      })
    @moonnum.Kind::Finite => ()
  }
  if self.coeff.is_zero() {
    return @flag.Out::exact(Dec::zero())
  }
  let adj_exp = self.exp + count_digits(self.coeff) - 1
  if adj_exp <= -3 {
    // Pure decimal alternating series x - x^2/2 + x^3/3 - ...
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
    return @flag.Out::with_flags(
      {
        sign: -1,
        coeff: @bigint.BigInt::from_int(0),
        exp: 0,
        kind: @moonnum.Kind::NegativeInfinity,
      },
      @flag.div_zero,
    )
  }
  if one_plus.sign < 0 {
    return dec_nan(@flag.invalid)
  }
  let bf_ctx = @moonnum.Context::new((ctx.prec + 18) * 4)
  let bf = try! @moonnum.BigFloat::parse(self.to_string(), context=bf_ctx)
  dec_from_bigfloat(bf.log1p(context=bf_ctx), ctx)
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
