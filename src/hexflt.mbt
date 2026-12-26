// Hexadecimal floats, accurate small-argument exponentials, and IEEE 754 ULP/stepping primitives.

///|
/// `float.fromhex`: the double a hexadecimal literal denotes.
///
/// The `0x` prefix is optional, the exponent is decimal and introduced by `p`,
/// and the rounding is the same half-to-even as every other conversion here.
pub fn float_of_hex(text : StringView) -> Double raise Refused {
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
  let rest = lowercase_ascii(slice(s, i, n))
  if rest.has_prefix("infinity") && only_space_after(s, i + 8) {
    return if neg { -@double.infinity } else { @double.infinity }
  }
  if rest.has_prefix("inf") && only_space_after(s, i + 3) {
    return if neg { -@double.infinity } else { @double.infinity }
  }
  if rest.has_prefix("nan") && only_space_after(s, i + 3) {
    return @double.not_a_number
  }
  if i + 1 < n &&
    s.get_char(i) == Some('0') &&
    (s.get_char(i + 1) == Some('x') || s.get_char(i + 1) == Some('X')) {
    i += 2
  }
  let hex_digits = StringBuilder()
  let mut frac_len = 0
  let mut seen_digit = false
  let mut in_fraction = false
  while i < n {
    let c = s.get_char(i).unwrap()
    if c == '.' && !in_fraction {
      in_fraction = true
      i += 1
      continue
    }
    if c == '_' {
      i += 1
      continue
    }
    let v = if is_digit(c) {
      c.to_int() - '0'.to_int()
    } else if c >= 'a' && c <= 'f' {
      c.to_int() - 'a'.to_int() + 10
    } else if c >= 'A' && c <= 'F' {
      c.to_int() - 'A'.to_int() + 10
    } else {
      -1
    }
    if v < 0 {
      break
    }
    hex_digits.write_char(c.to_ascii_lowercase())
    seen_digit = true
    if in_fraction {
      frac_len += 1
    }
    i += 1
  }
  if !seen_digit {
    malformed(i, "expected a hexadecimal digit")
  }
  let mut exp = 0
  if i < n && (s.get_char(i) == Some('p') || s.get_char(i) == Some('P')) {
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
  while i < n && is_space(s.get_char(i).unwrap()) {
    i += 1
  }
  if i < n {
    malformed(i, "unexpected trailing character")
  }
  let mantissa = scanned(hex_digits.to_string(), radix=16)
  let scale = exp - 4 * frac_len
  if scale > 2000 {
    return if neg { -@double.infinity } else { @double.infinity }
  }
  if scale < -2000 {
    return if neg { -0.0 } else { 0.0 }
  }
  let value = if scale >= 0 {
    ratio_to_double(neg, mantissa << scale, 1N)
  } else {
    ratio_to_double(neg, mantissa, 1N << -scale)
  }
  if value.is_inf() {
    raise Overflow(reason="hexadecimal value too large to represent as a float")
  }
  value
}

///|
/// Accurate `exp(x) - 1` avoiding catastrophic cancellation near `0.0`.
pub fn expm1_f64(x : Double) -> Double {
  if x.is_nan() || x == 0.0 {
    return x
  }
  if x == @double.infinity {
    return @double.infinity
  }
  if x == -@double.infinity {
    return -1.0
  }
  let ax = if x < 0.0 { -x } else { x }
  if ax < 1.0e-5 {
    let x2 = x * x
    x + x2 * (0.5 + x * (1.0 / 6.0 + x * (1.0 / 24.0 + x / 120.0)))
  } else if ax < 0.5 {
    let u = @math.exp(x)
    if u == 1.0 {
      x
    } else if u - 1.0 == -1.0 {
      -1.0
    } else {
      (u - 1.0) * x / @math.ln(u)
    }
  } else {
    @math.exp(x) - 1.0
  }
}

///|
/// Accurate `ln(1 + x)` avoiding catastrophic cancellation near `0.0`.
pub fn log1p_f64(x : Double) -> Double {
  if x.is_nan() || x < -1.0 {
    return @double.not_a_number
  }
  if x == -1.0 {
    return -@double.infinity
  }
  if x == @double.infinity || x == 0.0 {
    return x
  }
  let ax = if x < 0.0 { -x } else { x }
  if ax < 1.0e-5 {
    let x2 = x * x
    x - x2 * (0.5 - x * (1.0 / 3.0 - x * (0.25 - x * 0.2)))
  } else {
    let u = 1.0 + x
    if u == 1.0 {
      x
    } else {
      @math.ln(u) * (x / (u - 1.0))
    }
  }
}

///|
/// IEEE 754-2019 `nextUp(x)`: least representable `Double` strictly greater than `x`.
pub fn next_up_f64(x : Double) -> Double {
  if x.is_nan() || x == @double.infinity {
    return x
  }
  if x == 0.0 {
    return 1UL.reinterpret_as_double()
  }
  let u = x.reinterpret_as_uint64()
  let nu = if x > 0.0 { u + 1UL } else { u - 1UL }
  nu.reinterpret_as_double()
}

///|
/// IEEE 754-2019 `nextDown(x)`: greatest representable `Double` strictly less than `x`.
pub fn next_down_f64(x : Double) -> Double {
  if x.is_nan() || x == -@double.infinity {
    return x
  }
  if x == 0.0 {
    return 0x8000_0000_0000_0001UL.reinterpret_as_double()
  }
  let u = x.reinterpret_as_uint64()
  let nu = if x > 0.0 { u - 1UL } else { u + 1UL }
  nu.reinterpret_as_double()
}

///|
/// Unit in the last place `math.ulp(x)` (Python 3.9+ / IEEE 754 spacing).
pub fn ulp_f64(x : Double) -> Double {
  if x.is_nan() {
    return x
  }
  if x.is_inf() {
    return @double.infinity
  }
  let ax = x.abs()
  if ax == 0.0 {
    return 1UL.reinterpret_as_double()
  }
  let dbl_max = 0x7FEF_FFFF_FFFF_FFFFUL.reinterpret_as_double()
  if ax == dbl_max {
    return ax - next_down_f64(ax)
  }
  next_up_f64(ax) - ax
}

///|
/// Decompose `x` as `(m, exp)` such that `x == m * 2^exp` and `0.5 <= |m| < 1.0`
/// (or `(x, 0)` for `±0.0`, `±Inf`, and `NaN`).
pub fn frexp_f64(x : Double) -> (Double, Int32) {
  if x == 0.0 || x.is_nan() || x.is_inf() {
    return (x, 0)
  }
  let mut v = x
  let mut bias_shift = 0
  let mut bits = v.reinterpret_as_uint64()
  let mut biased = ((bits >> 52) & 0x7FFUL).to_int()
  if biased == 0 {
    // Normalize subnormal by multiplying by 2^54.
    v = v * 18014398509481984.0
    bias_shift = -54
    bits = v.reinterpret_as_uint64()
    biased = ((bits >> 52) & 0x7FFUL).to_int()
  }
  let exp = biased - 1022 + bias_shift
  let mant_bits = (bits & 0x800F_FFFF_FFFF_FFFFUL) | 0x3FE0_0000_0000_0000UL
  (mant_bits.reinterpret_as_double(), exp)
}

///|
/// Return `x * 2^exp` without rounding intermediate powers of two (`math.ldexp`).
pub fn ldexp_f64(x : Double, exp : Int32) -> Double {
  @math.scalbn(x, exp)
}
