// Floats: reading them, writing them, and rounding them the way Python does.

///|
/// `float(text)`: Python's float literal syntax.
///
/// Accepts `inf`, `infinity` and `nan` in any case with an optional sign,
/// decimal forms with or without a fractional part or an exponent, single
/// underscores between digits, and surrounding whitespace. Hexadecimal literals
/// are not float syntax; `float_of_hex` reads those.
pub fn parse_float(text : StringView) -> Double raise Refused {
  let s = text.to_owned()
  let n = s.length()
  let mut i = 0
  while i < n && is_space(s.get_char(i).unwrap()) {
    i += 1
  }
  let mut neg = false
  if i < n {
    match s.get_char(i).unwrap() {
      '-' => {
        neg = true
        i += 1
      }
      '+' => i += 1
      _ => ()
    }
  }
  let rest = slice(s, i, n)
  let word = lowercase_ascii(rest)
  if word.has_prefix("infinity") && i + 8 <= n {
    if only_space_after(s, i + 8) {
      return if neg { -@double.infinity } else { @double.infinity }
    }
  }
  if word.has_prefix("inf") && i + 3 <= n {
    if only_space_after(s, i + 3) {
      return if neg { -@double.infinity } else { @double.infinity }
    }
  }
  if word.has_prefix("nan") && i + 3 <= n {
    if only_space_after(s, i + 3) {
      return @double.not_a_number
    }
  }
  let int_part = StringBuilder()
  let frac_part = StringBuilder()
  let mut seen_digit = false
  let mut underscore_ok = false
  while i < n {
    let c = s.get_char(i).unwrap()
    if is_digit(c) {
      int_part.write_char(c)
      seen_digit = true
      underscore_ok = true
    } else if c == '_' {
      if !underscore_ok {
        malformed(i, "underscore must sit between two digits")
      }
      underscore_ok = false
    } else {
      break
    }
    i += 1
  }
  if seen_digit && !underscore_ok {
    malformed(i - 1, "underscore must sit between two digits")
  }
  if i < n && s.get_char(i) == Some('.') {
    i += 1
    underscore_ok = false
    let mut frac_seen = false
    while i < n {
      let c = s.get_char(i).unwrap()
      if is_digit(c) {
        frac_part.write_char(c)
        seen_digit = true
        frac_seen = true
        underscore_ok = true
      } else if c == '_' {
        if !underscore_ok {
          malformed(i, "underscore must sit between two digits")
        }
        underscore_ok = false
      } else {
        break
      }
      i += 1
    }
    if frac_seen && !underscore_ok {
      malformed(i - 1, "underscore must sit between two digits")
    }
  }
  if !seen_digit {
    malformed(i, "expected a digit")
  }
  let mut exp = 0
  if i < n && (s.get_char(i) == Some('e') || s.get_char(i) == Some('E')) {
    i += 1
    let mut exp_neg = false
    if i < n {
      match s.get_char(i).unwrap() {
        '-' => {
          exp_neg = true
          i += 1
        }
        '+' => i += 1
        _ => ()
      }
    }
    let exp_digits = StringBuilder()
    let mut exp_count = 0
    let mut exp_seen = false
    let mut exp_underscore_ok = false
    while i < n {
      let c = s.get_char(i).unwrap()
      if is_digit(c) {
        if exp_count < 6 {
          exp_digits.write_char(c)
          exp_count += 1
        }
        exp_seen = true
        exp_underscore_ok = true
      } else if c == '_' {
        if !exp_underscore_ok {
          malformed(i, "underscore must sit between two digits")
        }
        exp_underscore_ok = false
      } else {
        break
      }
      i += 1
    }
    if !exp_seen {
      malformed(i, "expected an exponent digit")
    }
    if !exp_underscore_ok {
      malformed(i - 1, "underscore must sit between two digits")
    }
    let magnitude = parse_exp(exp_digits.to_string())
    exp = if exp_neg { -magnitude } else { magnitude }
  }
  let mut tail = i
  while tail < n && is_space(s.get_char(tail).unwrap()) {
    tail += 1
  }
  if tail < n {
    malformed(tail, "unexpected trailing character")
  }
  let digits = int_part.to_string() + frac_part.to_string()
  let decpt = int_part.to_string().length() + exp
  signed_decimal_to_double(neg, digits, decpt)
}

///|
fn only_space_after(s : String, start : Int32) -> Bool {
  let mut i = start
  while i < s.length() {
    if !is_space(s.get_char(i).unwrap()) {
      return false
    }
    i += 1
  }
  true
}

///|
fn lowercase_ascii(s : String) -> String {
  let sb = StringBuilder()
  for i in 0..<s.length() {
    sb.write_char(s.get_char(i).unwrap().to_ascii_lowercase())
  }
  sb.to_string()
}

///|
fn signed_decimal_to_double(
  neg : Bool,
  digits : String,
  decpt : Int32,
) -> Double {
  let mut first = 0
  while first < digits.length() - 1 && digits.get_char(first) == Some('0') {
    first += 1
  }
  let body = strip_zeros(slice(digits, first, digits.length()))
  if body == "0" {
    return if neg { -0.0 } else { 0.0 }
  }
  let point = decpt - first
  if point > 320 {
    return if neg { -@double.infinity } else { @double.infinity }
  }
  if point < -400 {
    return if neg { -0.0 } else { 0.0 }
  }
  let mantissa = scanned(body)
  let shift = point - body.length()
  if shift >= 0 {
    ratio_to_double(neg, mantissa * pow10(shift), 1N)
  } else {
    ratio_to_double(neg, mantissa, pow10(-shift))
  }
}

///|
/// `repr(float)`: the shortest string that reads back as the same double.
pub fn repr_float(d : Double) -> String {
  float_short(d, 'r', 0, false, true, false, false, false)
}

///|
/// `round(d, ndigits)`: round to `ndigits` decimal places, ties to even, on the
/// exact value of `d`.
pub fn round_float(d : Double, ndigits~ : Int32) -> Double {
  if d.is_nan() || d.is_inf() {
    return d
  }
  let (neg, num, den) = double_ratio(d)
  let (scaled, scale) = if ndigits >= 0 {
    (div_round(num * pow10(ndigits), den), pow10(ndigits))
  } else {
    (div_round(num, den * pow10(-ndigits)), 1N)
  }
  if ndigits >= 0 {
    ratio_to_double(neg, scaled, scale)
  } else {
    ratio_to_double(neg, scaled * pow10(-ndigits), 1N)
  }
}

///|
/// `round(d)`: the nearest integer, ties to even.
pub fn round_big(d : Double) -> @bigint.BigInt raise Refused {
  if d.is_nan() {
    raise Domain(reason="cannot round NaN to an integer")
  }
  if d.is_inf() {
    raise Overflow(reason="cannot round an infinity to an integer")
  }
  let (neg, num, den) = double_ratio(d)
  let q = div_round(num, den)
  if neg {
    -q
  } else {
    q
  }
}

///|
/// `math.floor(d)`, as an integer.
pub fn floor_big(d : Double) -> @bigint.BigInt raise Refused {
  if d.is_nan() {
    raise Domain(reason="cannot floor NaN")
  }
  if d.is_inf() {
    raise Overflow(reason="cannot floor an infinity")
  }
  let (neg, num, den) = double_ratio(d)
  let q = num / den
  if neg && num % den != 0N {
    -q - 1N
  } else if neg {
    -q
  } else {
    q
  }
}

///|
/// `math.ceil(d)`, as an integer.
pub fn ceil_big(d : Double) -> @bigint.BigInt raise Refused {
  if d.is_nan() {
    raise Domain(reason="cannot ceil NaN")
  }
  if d.is_inf() {
    raise Overflow(reason="cannot ceil an infinity")
  }
  let (neg, num, den) = double_ratio(d)
  let q = num / den
  if !neg && num % den != 0N {
    q + 1N
  } else if neg {
    -q
  } else {
    q
  }
}

///|
/// `math.trunc(d)`, as an integer.
pub fn trunc_big(d : Double) -> @bigint.BigInt raise Refused {
  if d.is_nan() {
    raise Domain(reason="cannot truncate NaN")
  }
  if d.is_inf() {
    raise Overflow(reason="cannot truncate an infinity")
  }
  let (neg, num, den) = double_ratio(d)
  let q = num / den
  if neg {
    -q
  } else {
    q
  }
}

///|
/// `float.as_integer_ratio`: the exact numerator and denominator of `d`.
pub fn as_integer_ratio(
  d : Double,
) -> (@bigint.BigInt, @bigint.BigInt) raise Refused {
  if d.is_nan() {
    raise Domain(reason="cannot convert NaN to a ratio")
  }
  if d.is_inf() {
    raise Overflow(reason="cannot convert an infinity to a ratio")
  }
  let (neg, num, den) = double_ratio(d)
  let common = gcd(num, den)
  let numerator = num / common
  if neg {
    (-numerator, den / common)
  } else {
    (numerator, den / common)
  }
}

///|
/// `float.is_integer`: whether `d` has no fractional part.
///
/// An infinity and a NaN are not integers and answer `false` rather than
/// raising, which is what the reference does: the question is about the value's
/// shape, and both are shapes that are not whole numbers.
pub fn is_integer(d : Double) -> Bool {
  if d.is_nan() || d.is_inf() {
    return false
  }
  d == @double.trunc(d)
}

///|
/// `d` as an exact fraction.
pub fn as_ratio(d : Double) -> Fraction raise Refused {
  if d.is_nan() {
    raise Domain(reason="cannot convert NaN to a fraction")
  }
  if d.is_inf() {
    raise Overflow(reason="cannot convert an infinity to a fraction")
  }
  let (neg, num, den) = double_ratio(d)
  make(if neg { -num } else { num }, den)
}
