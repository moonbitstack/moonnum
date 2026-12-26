// Decimal execution context (`DecCtx`), @moonknob resolution, and 8-mode rounding engine.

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
  { prec: if prec < 1 { 1 } else { prec }, round, emin, emax, }
}

///|
/// Resolve a `DecCtx` from a base context and flat overrides via `@moonknob.Merge`
/// (`default_ctx < ctx < prec/round/emin/emax`, flipped by `wins=Base`).
#callsite(autofill(loc))
pub fn DecCtx::resolve(
  ctx~ : DecCtx = default_ctx,
  prec? : Int32,
  round? : @moonnum.Rounding,
  emin? : Int32,
  emax? : Int32,
  wins~ : @moonknob.Wins = Extra,
  clash~ : @moonknob.OnClash[DecCtx] = Ignore,
  loc~ : SourceLoc,
) -> DecCtx {
  let merge = @moonknob.Merge::new(wins)
  let raw_prec = merge.pick("prec", ctx.prec, prec)
  let merged : DecCtx = {
    prec: if raw_prec < 1 {
      1
    } else {
      raw_prec
    },
    round: merge.pick("round", ctx.round, round),
    emin: merge.pick("emin", ctx.emin, emin),
    emax: merge.pick("emax", ctx.emax, emax),
  }
  merge.settle(clash, ctx, merged, "DecCtx::resolve: ctx and arguments", loc~)
}

///|
fn pow10(n : Int32) -> @bigint.BigInt {
  if n <= 0 {
    return 1N
  }
  let mut res = 1N
  let mut base = 10N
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
/// Round `q + rem / den` (`0 <= rem < den`) under all 8 IEEE 754 / IBM General Decimal modes.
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
    @moonnum.Rounding::Nearest => cmp > 0 || (cmp == 0 && q % 2N != 0N)
    @moonnum.Rounding::TiesToAway => cmp >= 0
    @moonnum.Rounding::TiesToZero => cmp > 0
    @moonnum.Rounding::Round05Up => {
      let last = (q % 10N).to_int()
      last == 0 || last == 5
    }
  }
  (if inc { q + 1N } else { q }, true)
}

///|
fn dec_nan(flags : @flag.Flags) -> @flag.Out[Dec] {
  @flag.Out::with_flags(
    { sign: 1, coeff: 0N, exp: 0, kind: @moonnum.Kind::NotANumber, },
    flags,
  )
}

///|
fn dec_inf(sign : Int32) -> Dec {
  {
    sign,
    coeff: 0N,
    exp: 0,
    kind: if sign < 0 {
      @moonnum.Kind::NegativeInfinity
    } else {
      @moonnum.Kind::PositiveInfinity
    },
  }
}

///|
fn finalize(
  sign : Int32,
  coeff0 : @bigint.BigInt,
  exp0 : Int32,
  ctx : DecCtx,
) -> @flag.Out[Dec] {
  if coeff0.is_zero() {
    let etiny = ctx.emin - ctx.prec + 1
    let clamped_exp = if exp0 < etiny {
      etiny
    } else if exp0 > ctx.emax {
      ctx.emax
    } else {
      exp0
    }
    return @flag.Out::exact({
      sign,
      coeff: 0N,
      exp: clamped_exp,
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
      coeff = coeff / 10N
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
      { sign, coeff: 0N, exp: 0, kind: inf_kind, },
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
pub fn Dec::parse(s : StringView) -> Dec raise @moonnum.Refused {
  let raw = s.to_owned().trim().to_owned()
  if raw.length() == 0 {
    raise @moonnum.Refused::Malformed(at=0, reason="empty decimal")
  }
  let low = raw.to_lower()
  if low == "nan" || low == "+nan" || low == "-nan" {
    return { sign: 1, coeff: 0N, exp: 0, kind: @moonnum.Kind::NotANumber, }
  }
  if low == "inf" || low == "+inf" || low == "infinity" || low == "+infinity" {
    return dec_inf(1)
  }
  if low == "-inf" || low == "-infinity" {
    return dec_inf(-1)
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
    return prefix + "0." + String::make(k - s.length(), '0') + s
  }
  prefix + s + "E+" + self.exp.to_string()
}

///|
/// Engineering notation string (exponent always a multiple of 3 when scientific).
pub fn Dec::to_eng_string(self : Dec) -> String {
  match self.kind {
    @moonnum.Kind::NotANumber => return "NaN"
    @moonnum.Kind::PositiveInfinity => return "Infinity"
    @moonnum.Kind::NegativeInfinity => return "-Infinity"
    @moonnum.Kind::Finite => ()
  }
  let prefix = if self.sign < 0 { "-" } else { "" }
  let s = self.coeff.to_string()
  let d_len = s.length()
  let adj = self.exp + d_len - 1
  if self.exp <= 0 && adj >= -6 {
    return self.to_string()
  }
  if self.coeff.is_zero() {
    let rem = (self.exp % 3 + 3) % 3
    let eng_exp = if rem == 0 { self.exp } else { self.exp + (3 - rem) }
    let frac = if rem == 0 { "" } else { "." + String::make(3 - rem, '0') }
    let es = if eng_exp >= 0 {
      "+" + eng_exp.to_string()
    } else {
      eng_exp.to_string()
    }
    return prefix + "0" + frac + "E" + es
  }
  let rem = (adj % 3 + 3) % 3
  let eng_exp = adj - rem
  let int_digits = rem + 1
  let mant = if d_len > int_digits {
    s.clamped_view(end=int_digits).to_owned() +
    "." +
    s.clamped_view(start=int_digits).to_owned()
  } else if d_len < int_digits {
    s + String::make(int_digits - d_len, '0')
  } else {
    s
  }
  let es = if eng_exp >= 0 {
    "+" + eng_exp.to_string()
  } else {
    eng_exp.to_string()
  }
  prefix + mant + "E" + es
}

///|
/// Format a `Dec` under PEP 3101 format specifications.
pub fn format_dec(
  d : Dec,
  spec_text : StringView,
) -> String raise @moonnum.Refused {
  @moonnum.format_decimal_parts(d.sign < 0, d.coeff, d.exp, d.kind, spec_text)
}

///|
/// Format this `Dec` under PEP 3101 format specifications.
pub fn Dec::format(
  self : Dec,
  spec_text : StringView,
) -> String raise @moonnum.Refused {
  format_dec(self, spec_text)
}
