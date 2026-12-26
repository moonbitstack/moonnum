// Unified literal parser for the `Number` tower.

///|
/// `parse(text)`: read a Python number literal and keep the kind it spelled.
///
/// A `/` makes a fraction, a trailing `j` or `i` makes a complex number, a
/// point or an exponent or `inf`/`nan` makes a float, and anything else is an
/// integer in whatever base its prefix names.
pub fn parse(text : StringView) -> Number raise Refused {
  let s = text.to_owned()
  let n = s.length()
  let mut start = 0
  while start < n && is_space(s.get_char(start).unwrap()) {
    start += 1
  }
  let mut end = n
  while end > start && is_space(s.get_char(end - 1).unwrap()) {
    end -= 1
  }
  if start == end {
    malformed(start, "expected a number")
  }
  let body = slice(s, start, end)
  let word = lowercase_ascii(body)
  let kind = if word == "inf" ||
    word == "infinity" ||
    word == "nan" ||
    word == "+inf" ||
    word == "-inf" ||
    word == "+infinity" ||
    word == "-infinity" ||
    word == "+nan" ||
    word == "-nan" {
    'f'
  } else if is_prefixed_int(body) {
    'i'
  } else if ends_with_imaginary(body) || body.get_char(0) == Some('(') {
    'c'
  } else if body.contains_char('/') {
    'r'
  } else if body.contains_char('.') || has_exponent(body) {
    'f'
  } else {
    'i'
  }
  match kind {
    'c' =>
      Number::Complex(
        parse_complex(text) catch {
          (err : Refused) => raise err
        },
      )
    'r' =>
      Number::Fraction(
        parse_fraction(text) catch {
          (err : Refused) => raise err
        },
      )
    'f' =>
      Number::Float(parse_float(text) catch { (err : Refused) => raise err })
    _ =>
      Number::Int(
        parse_int(text, base=0) catch {
          (err : Refused) => raise err
        },
      )
  }
}

///|
fn is_prefixed_int(body : String) -> Bool {
  let mut i = 0
  if body.get_char(0) == Some('+') || body.get_char(0) == Some('-') {
    i = 1
  }
  if i + 1 >= body.length() || body.get_char(i) != Some('0') {
    return false
  }
  match body.get_char(i + 1).unwrap().to_ascii_lowercase() {
    'x' | 'o' | 'b' => true
    _ => false
  }
}

///|
fn ends_with_imaginary(body : String) -> Bool {
  if body.length() == 0 {
    return false
  }
  match body.get_char(body.length() - 1).unwrap().to_ascii_lowercase() {
    'j' | 'i' => true
    _ => false
  }
}

///|
fn has_exponent(body : String) -> Bool {
  let mut i = 0
  while i < body.length() {
    match body.get_char(i).unwrap().to_ascii_lowercase() {
      'e' => {
        let before = i > 0 && is_digit(body.get_char(i - 1).unwrap())
        let mut after = i + 1 < body.length() &&
          (
            is_digit(body.get_char(i + 1).unwrap()) ||
            body.get_char(i + 1) == Some('+') ||
            body.get_char(i + 1) == Some('-')
          )
        if after {
          let mut j = i + 1
          if body.get_char(j) == Some('+') || body.get_char(j) == Some('-') {
            j += 1
          }
          after = j < body.length() && is_digit(body.get_char(j).unwrap())
        }
        if before && after {
          return true
        }
      }
      _ => ()
    }
    i += 1
  }
  false
}

///|
fn as_complex(n : Number) -> Complex {
  match n {
    Int(v) => { re: big_to_double(v), im: 0.0, }
    Float(f) => { re: f, im: 0.0, }
    Fraction(f) => { re: fraction_to_double_or_inf(f), im: 0.0, }
    Complex(z) => z
  }
}

///|
fn big_to_double(v : @bigint.BigInt) -> Double {
  let neg = v < 0N
  let magnitude = if neg { -v } else { v }
  ratio_to_double(neg, magnitude, 1N)
}

///|
fn as_fraction(n : Number) -> Fraction? {
  match n {
    Int(v) => Some(Fraction::of_int(v))
    Float(f) =>
      if f.is_nan() || f.is_inf() {
        None
      } else {
        let (neg, num, den) = double_ratio(f)
        Some(make(if neg { -num } else { num }, den))
      }
    Fraction(f) => Some(f)
    Complex(_) => None
  }
}

///|
fn fraction_to_double_or_inf(f : Fraction) -> Double {
  let neg = f.num < 0N
  ratio_to_double(neg, if neg { -f.num } else { f.num }, f.den)
}

///|
fn skip_spaces(s : String, i : Int32) -> Int32 {
  let mut j = i
  while j < s.length() && is_space(s.get_char(j).unwrap()) {
    j += 1
  }
  j
}

///|
/// `Fraction(text)`: `"3/4"`, `"-1.25"`, `"1e-3"`, `"7"`.
///
/// Whitespace is allowed around the sign, the slash and the ends; digits may be
/// separated by single underscores. The decimal and exponent forms are read as
/// exact powers of ten, never through a float.
pub fn parse_fraction(text : StringView) -> Fraction raise Refused {
  let s = text.to_owned()
  let n = s.length()
  let mut i = skip_spaces(s, 0)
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
  let int_digits = StringBuilder()
  let mut digits_count = 0
  let mut underscore_ok = false
  while i < n {
    let c = s.get_char(i).unwrap()
    if is_digit(c) {
      int_digits.write_char(c)
      digits_count += 1
      underscore_ok = true
      i += 1
    } else if c == '_' {
      if !underscore_ok {
        malformed(i, "underscore must sit between two digits")
      }
      underscore_ok = false
      i += 1
    } else {
      break
    }
  }
  let int_text = int_digits.to_string()
  let slash_at = skip_spaces(s, i)
  if slash_at < n && s.get_char(slash_at) == Some('/') {
    if digits_count == 0 {
      malformed(slash_at, "expected a numerator")
    }
    let mut j = skip_spaces(s, slash_at + 1)
    let den_digits = StringBuilder()
    let mut den_count = 0
    let mut den_underscore_ok = false
    while j < n {
      let c = s.get_char(j).unwrap()
      if is_digit(c) {
        den_digits.write_char(c)
        den_count += 1
        den_underscore_ok = true
        j += 1
      } else if c == '_' {
        if !den_underscore_ok {
          malformed(j, "underscore must sit between two digits")
        }
        den_underscore_ok = false
        j += 1
      } else {
        break
      }
    }
    if den_count == 0 {
      malformed(j, "expected a denominator")
    }
    let tail = skip_spaces(s, j)
    if tail < n {
      malformed(tail, "unexpected trailing character")
    }
    let denominator = scanned(den_digits.to_string())
    if denominator == 0N {
      raise ZeroDivision
    }
    let numerator = scanned(int_text)
    make(if neg { -numerator } else { numerator }, denominator)
  } else {
    let frac_digits = StringBuilder()
    if i < n && s.get_char(i) == Some('.') {
      i += 1
      let mut point_underscore_ok = false
      while i < n {
        let c = s.get_char(i).unwrap()
        if is_digit(c) {
          frac_digits.write_char(c)
          digits_count += 1
          point_underscore_ok = true
          i += 1
        } else if c == '_' {
          if !point_underscore_ok {
            malformed(i, "underscore must sit between two digits")
          }
          point_underscore_ok = false
          i += 1
        } else {
          break
        }
      }
    }
    if digits_count == 0 {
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
      while i < n && is_digit(s.get_char(i).unwrap()) {
        if exp_count < 6 {
          exp_digits.write_char(s.get_char(i).unwrap())
          exp_count += 1
        }
        i += 1
      }
      if exp_count == 0 {
        malformed(i, "expected an exponent digit")
      }
      let magnitude = parse_exp(exp_digits.to_string())
      exp = if exp_neg { -magnitude } else { magnitude }
    }
    let tail = skip_spaces(s, i)
    if tail < n {
      malformed(tail, "unexpected trailing character")
    }
    let fraction_text = frac_digits.to_string()
    let numerator = scanned(int_text + fraction_text)
    let signed = if neg { -numerator } else { numerator }
    let scale = exp - fraction_text.length()
    if scale >= 0 {
      make(signed * pow10(scale), 1N)
    } else {
      make(signed, pow10(-scale))
    }
  }
}

///|
pub impl Neg for Number with fn neg(self) {
  match self {
    Int(v) => Number::Int(-v)
    Float(f) => Number::Float(-f)
    Fraction(f) => Number::Fraction(-f)
    Complex(z) => Number::Complex(-z)
  }
}

///|
pub extend Number with Show::{to_string, output}

///|
pub extend Number with Eq::{equal, not_equal}

///|
pub extend Number with Hash::{hash_combine, hash}
