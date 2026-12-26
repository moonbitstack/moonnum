// Formatting engines for Int, Double, Complex, Fraction, Number, BigFloat, and Dec parts.

///|
/// Format an integer, including the float types Python allows on integers by
/// converting them.
pub fn format_int(
  n : @bigint.BigInt,
  spec_text : StringView,
) -> String raise Refused {
  let spec = parse_spec(spec_text)
  let ty = if spec.ty == '\u{0}' { 'd' } else { spec.ty }
  match ty {
    'e' | 'E' | 'f' | 'F' | 'g' | 'G' | '%' => {
      let value = big_to_double(n)
      if value.is_inf() {
        raise Overflow(reason="int too large to convert to float")
      }
      format_float_with(value, spec, false)
    }
    'c' => {
      if spec.sign != '\u{0}' {
        malformed(spec.ty_at, "sign is not allowed with 'c'")
      }
      if spec.alt {
        malformed(spec.ty_at, "alternate form is not allowed with 'c'")
      }
      if spec.precision >= 0 {
        malformed(spec.ty_at, "precision is not allowed with 'c'")
      }
      if n < 0N || n > 0x10FFFFN {
        raise Overflow(reason="character argument not in range(0x110000)")
      }
      let body = match n.to_int().to_char() {
        Some(c) => c.to_string()
        None =>
          raise Overflow(reason="character argument not in range(0x110000)")
      }
      let padding = spec.width - 1
      if padding <= 0 {
        body
      } else {
        match spec.align {
          '<' => body + repeat_char(spec.fill, padding)
          '^' => {
            let left = padding / 2
            repeat_char(spec.fill, left) +
            body +
            repeat_char(spec.fill, padding - left)
          }
          _ => repeat_char(spec.fill, padding) + body
        }
      }
    }
    _ => {
      if spec.precision >= 0 {
        malformed(spec.ty_at, "precision is not allowed for integers")
      }
      if spec.group == ',' && (ty == 'b' || ty == 'o' || ty == 'x' || ty == 'X') {
        malformed(spec.ty_at, "cannot specify ',' with this presentation type")
      }
      if spec.group != '\u{0}' && ty == 'n' {
        malformed(spec.ty_at, "cannot specify a grouping separator with 'n'")
      }
      if spec.neg0 {
        malformed(
          spec.ty_at,
          "negative-zero coercion is not allowed for integers",
        )
      }
      let negative = n < 0N
      let magnitude = if negative { -n } else { n }
      let (prefix, body) = match ty {
        'b' =>
          (
            if spec.alt {
              "0b"
            } else {
              ""
            },
            digits_in_base(magnitude, 2, false),
          )
        'o' =>
          (
            if spec.alt {
              "0o"
            } else {
              ""
            },
            digits_in_base(magnitude, 8, false),
          )
        'x' =>
          (
            if spec.alt {
              "0x"
            } else {
              ""
            },
            digits_in_base(magnitude, 16, false),
          )
        'X' =>
          (
            if spec.alt {
              "0X"
            } else {
              ""
            },
            digits_in_base(magnitude, 16, true),
          )
        _ => ("", magnitude.to_string())
      }
      let (sep, size) = grouping_for(spec, ty)
      layout_number(
        sign_char_for(negative, spec),
        prefix,
        body,
        "",
        spec,
        sep,
        size,
      )
    }
  }
}

///|
fn float_component(
  d : Double,
  ty : Char,
  precision : Int32,
  alt : Bool,
  neg0 : Bool,
  always_sign : Bool,
) -> String {
  let mut code = 'r'
  let mut digits = 0
  let mut add_dot0 = false
  let mut upper = false
  let mut value = d
  let mut percent = false
  let given = if precision < 0 { 6 } else { precision }
  match ty {
    'r' => ()
    '\u{0}' =>
      if precision < 0 {
        add_dot0 = true
      } else {
        code = 'g'
        digits = if given < 1 { 1 } else { given }
        add_dot0 = true
      }
    'e' => {
      code = 'e'
      digits = given + 1
    }
    'E' => {
      code = 'e'
      digits = given + 1
      upper = true
    }
    'f' => {
      code = 'f'
      digits = given
    }
    'F' => {
      code = 'f'
      digits = given
      upper = true
    }
    'g' | 'n' => {
      code = 'g'
      digits = if given < 1 { 1 } else { given }
    }
    'G' => {
      code = 'g'
      digits = if given < 1 { 1 } else { given }
      upper = true
    }
    _ => {
      code = 'f'
      digits = given
      value = d * 100.0
      percent = true
    }
  }
  let text = float_short(
    value, code, digits, always_sign, add_dot0, alt, neg0, upper,
  )
  if percent {
    text + "%"
  } else {
    text
  }
}

///|
fn format_float_with(
  d : Double,
  spec : Spec,
  always_sign : Bool,
) -> String raise Refused {
  let ty = spec.ty
  if ty == 'b' || ty == 'c' || ty == 'd' || ty == 'o' || ty == 'x' || ty == 'X' {
    malformed(spec.ty_at, "unknown format code for a float")
  }
  if ty == 'n' && spec.group != '\u{0}' {
    malformed(spec.ty_at, "cannot specify a grouping separator with 'n'")
  }
  let text = float_component(
    d,
    ty,
    spec.precision,
    spec.alt,
    spec.neg0,
    always_sign,
  )
  let (sign_char, body) = split_sign(text)
  let mut sign = sign_char
  if sign == '\u{0}' && !always_sign {
    match spec.sign {
      '+' => sign = '+'
      ' ' => sign = ' '
      _ => ()
    }
  }
  let (sep, size) = grouping_for(spec, if ty == '\u{0}' { 'g' } else { ty })
  let mut int_len = 0
  while int_len < body.length() && is_digit(body.get_char(int_len).unwrap()) {
    int_len += 1
  }
  layout_number(
    sign,
    "",
    slice(body, 0, int_len),
    slice(body, int_len, body.length()),
    spec,
    sep,
    size,
  )
}

///|
/// Format a double the way Python's `format()` does.
pub fn format_float(d : Double, spec_text : StringView) -> String raise Refused {
  format_float_with(d, parse_spec(spec_text), false)
}

///|
/// `format(value, spec)`, for any number.
pub fn format(value : Number, spec_text : StringView) -> String raise Refused {
  match value {
    Int(n) => format_int(n, spec_text)
    Float(d) => format_float(d, spec_text)
    Fraction(f) => f.format(spec_text)
    Complex(z) => z.format(spec_text)
  }
}

///|
fn format_rational_float(
  negative : Bool,
  magnitude : @bigint.BigInt,
  den : @bigint.BigInt,
  spec : Spec,
) -> String {
  let ty = if spec.ty == 'n' || spec.ty == '\u{0}' { 'g' } else { spec.ty }
  let precision = if spec.precision < 0 { 6 } else { spec.precision }
  let mut digits = "0"
  let mut point_pos = precision
  let mut exponent = 0
  let mut scientific = false
  if ty == 'f' || ty == 'F' || ty == '%' {
    let place = if ty == '%' { precision + 2 } else { precision }
    let q = if magnitude == 0N {
      0N
    } else {
      div_round(magnitude * pow10(place), den)
    }
    digits = q.to_string()
    point_pos = precision
  } else {
    let figures = if ty == 'g' || ty == 'G' {
      if precision < 1 {
        1
      } else {
        precision
      }
    } else {
      precision + 1
    }
    let (sig, decpt) = if magnitude == 0N {
      ("0", 1)
    } else {
      sig_digits(magnitude, den, figures)
    }
    digits = sig
    exponent = decpt - figures
    scientific = ty == 'e' || ty == 'E' || exponent > 0 || decpt <= -4
    point_pos = if scientific { figures - 1 } else { figures - decpt }
  }
  if point_pos + 1 > digits.length() {
    digits = repeat_char('0', point_pos + 1 - digits.length()) + digits
  }
  let split_at = digits.length() - point_pos
  let leading = slice(digits, 0, split_at)
  let mut frac = slice(digits, split_at, digits.length())
  if (ty == 'g' || ty == 'G') && !spec.alt {
    frac = strip_zeros_or_empty(frac)
  }
  let suffix = if ty == '%' {
    "%"
  } else if scientific {
    let letter = if ty == 'E' || ty == 'F' || ty == 'G' { "E" } else { "e" }
    letter + signed_exponent(exponent + point_pos)
  } else {
    ""
  }
  let sep_dot = if !spec.alt && frac == "" { "" } else { "." }
  let trailing = sep_dot + frac + suffix
  let is_zero_out = leading.trim_start(chars="0") == "" &&
    frac.trim_start(chars="0") == ""
  let eff_neg = negative && !(spec.neg0 && is_zero_out)
  let (sep, size) = grouping_for(spec, 'g')
  layout_number(
    sign_char_for(eff_neg, spec),
    "",
    leading,
    trailing,
    spec,
    sep,
    size,
  )
}

///|
/// Shared PEP 3101 decimal formatting engine for `(-1)^negative * coeff * 10^exp` (used by `@dec.format_dec`).
pub fn format_decimal_parts(
  negative : Bool,
  coeff : @bigint.BigInt,
  exp : Int32,
  kind : Kind,
  spec_text : StringView,
) -> String raise Refused {
  let spec = parse_spec(spec_text)
  if spec.ty != '\u{0}' &&
    spec.ty != 'e' &&
    spec.ty != 'E' &&
    spec.ty != 'f' &&
    spec.ty != 'F' &&
    spec.ty != 'g' &&
    spec.ty != 'G' &&
    spec.ty != '%' &&
    spec.ty != 'n' {
    malformed(spec.ty_at, "unknown format code for a decimal")
  }
  if kind != Finite {
    return format_special_kind(kind, spec)
  }
  if exp >= 0 {
    format_rational_float(negative, coeff * pow10(exp), 1N, spec)
  } else {
    format_rational_float(negative, coeff, pow10(-exp), spec)
  }
}
