// Complex text parsing (`j` / `i` suffixes), repr formatting, and core trait impls.

///|
/// `repr(z)`: `(1+2j)`, `2j`, `(-0-1j)`, `(nan+infj)`.
pub fn repr_complex(z : Complex) -> String {
  if z.re == 0.0 && sign_of(z.re) > 0.0 {
    return repr_bare(z.im) + "j"
  }
  "(" +
  repr_bare(z.re) +
  float_short(z.im, 'r', 0, true, false, false, false, false) +
  "j)"
}

///|
fn repr_bare(d : Double) -> String {
  float_short(d, 'r', 0, false, false, false, false, false)
}

///|
fn scan_float_prefix(s : String, i : Int32) -> (Double, Int32)? {
  let n = s.length()
  let mut j = i
  let mut seen = false
  if j < n {
    match s.get_char(j).unwrap() {
      '-' => j += 1
      '+' => j += 1
      _ => ()
    }
  }
  let word = lowercase_ascii(slice(s, j, n))
  if word.has_prefix("infinity") {
    return Some(
      (
        if s.get_char(i) == Some('-') {
          -@double.infinity
        } else {
          @double.infinity
        },
        j + 8,
      ),
    )
  }
  if word.has_prefix("inf") {
    return Some(
      (
        if s.get_char(i) == Some('-') {
          -@double.infinity
        } else {
          @double.infinity
        },
        j + 3,
      ),
    )
  }
  if word.has_prefix("nan") {
    return Some((@double.not_a_number, j + 3))
  }
  while j < n {
    let c = s.get_char(j).unwrap()
    if is_digit(c) || c == '_' {
      if is_digit(c) {
        seen = true
      }
      j += 1
    } else {
      break
    }
  }
  if j < n && s.get_char(j) == Some('.') {
    j += 1
    while j < n {
      let c = s.get_char(j).unwrap()
      if is_digit(c) || c == '_' {
        if is_digit(c) {
          seen = true
        }
        j += 1
      } else {
        break
      }
    }
  }
  if !seen {
    return None
  }
  if j < n && (s.get_char(j) == Some('e') || s.get_char(j) == Some('E')) {
    let mut k = j + 1
    if k < n {
      match s.get_char(k).unwrap() {
        '-' => k += 1
        '+' => k += 1
        _ => ()
      }
    }
    let mut exp_digits = false
    while k < n && is_digit(s.get_char(k).unwrap()) {
      exp_digits = true
      k += 1
    }
    if exp_digits {
      j = k
    }
  }
  match try_parse_float(slice(s, i, j)) {
    Some(value) => Some((value, j))
    None => None
  }
}

///|
fn try_parse_float(text : String) -> Double? {
  Some(parse_float(text)) catch {
    _ => None
  }
}

///|
fn is_imag_unit(c : Char?) -> Bool {
  c == Some('j') || c == Some('J') || c == Some('i') || c == Some('I')
}

///|
/// `complex(text)`: `1+2j`, `(1+2j)`, `j`, `-j`, `1e3j`, and `3+5i`.
///
/// The `i` suffix is this library's addition; Python only reads `j`.
pub fn parse_complex(text : StringView) -> Complex raise Refused {
  let s = text.to_owned()
  let n = s.length()
  let mut i = 0
  while i < n && is_space(s.get_char(i).unwrap()) {
    i += 1
  }
  let mut bracketed = false
  if i < n && s.get_char(i) == Some('(') {
    bracketed = true
    i += 1
    while i < n && is_space(s.get_char(i).unwrap()) {
      i += 1
    }
  }
  let mut re = 0.0
  let mut im = 0.0
  match scan_float_prefix(s, i) {
    Some((value, next)) => {
      i = next
      if i < n && (s.get_char(i) == Some('+') || s.get_char(i) == Some('-')) {
        match scan_float_prefix(s, i) {
          Some((second, next2)) => {
            re = value
            im = second
            i = next2
          }
          None => {
            re = 0.0
            im = if s.get_char(i) == Some('-') { -value } else { value }
            i += 1
          }
        }
        if !(i < n && is_imag_unit(s.get_char(i))) {
          malformed(i, "expected j after the imaginary part")
        }
        i += 1
      } else if i < n && is_imag_unit(s.get_char(i)) {
        im = value
        i += 1
      } else {
        re = value
      }
    }
    None => {
      if i < n && (s.get_char(i) == Some('+') || s.get_char(i) == Some('-')) {
        im = if s.get_char(i) == Some('-') { -1.0 } else { 1.0 }
        i += 1
      } else {
        im = 1.0
      }
      if !(i < n && is_imag_unit(s.get_char(i))) {
        malformed(i, "expected j")
      }
      i += 1
    }
  }
  while i < n && is_space(s.get_char(i).unwrap()) {
    i += 1
  }
  if bracketed {
    if !(i < n && s.get_char(i) == Some(')')) {
      malformed(i, "expected ')'")
    }
    i += 1
    while i < n && is_space(s.get_char(i).unwrap()) {
      i += 1
    }
  }
  if i < n {
    malformed(i, "unexpected trailing character")
  }
  { re, im, }
}

///|
fn complex_hash_u64(z : Complex) -> UInt64 {
  if z.im == 0.0 {
    return double_hash_u64(z.re)
  }
  double_hash_u64(z.re) ^ (double_hash_u64(z.im) * 1000003UL)
}

///|
pub impl Show for Complex with fn to_string(self) {
  repr_complex(self)
}

///|
pub impl Default for Complex with fn default() {
  { re: 0.0, im: 0.0, }
}

///|
pub impl Eq for Complex with fn equal(self, other) {
  self.re == other.re && self.im == other.im
}

///|
pub impl Hash for Complex with fn hash_combine(self, hasher) {
  hasher.combine_uint64(complex_hash_u64(self))
}

///|
pub impl Add for Complex with fn add(self, other) {
  { re: self.re + other.re, im: self.im + other.im, }
}

///|
pub impl Sub for Complex with fn sub(self, other) {
  { re: self.re - other.re, im: self.im - other.im, }
}

///|
pub impl Mul for Complex with fn mul(self, other) {
  mul_complex(self, other)
}

///|
pub impl Neg for Complex with fn neg(self) {
  { re: -self.re, im: -self.im, }
}

///|
pub extend Complex with Show::{to_string, output}

///|
pub extend Complex with Default::{default}

///|
pub extend Complex with Eq::{equal, not_equal}

///|
pub extend Complex with Hash::{hash_combine, hash}

///|
pub extend Complex with Add::{add}

///|
pub extend Complex with Sub::{sub}

///|
pub extend Complex with Mul::{mul}

///|
pub extend Complex with Neg::{neg}

///|
/// `abs(z)`: the Euclidean norm, infinity when either part is infinite.
pub fn Complex::abs(self : Complex) -> Double {
  if !is_finite_num(self.re) || !is_finite_num(self.im) {
    if self.re.is_inf() {
      return self.re.abs()
    }
    if self.im.is_inf() {
      return self.im.abs()
    }
    return @double.not_a_number
  }
  @math.hypot(self.re, self.im)
}

///|
/// `z.conjugate()`.
pub fn Complex::conjugate(self : Complex) -> Complex {
  { re: self.re, im: -self.im, }
}

///|
fn pow_unsigned(x : Complex, n : Int32) -> Complex {
  let mut result : Complex = { re: 1.0, im: 0.0, }
  let mut base = x
  let mut mask = 1
  while mask <= n {
    if n.land(mask) != 0 {
      result = mul_complex(result, base)
    }
    base = mul_complex(base, base)
    mask = mask << 1
  }
  result
}

///|
fn pow_int(x : Complex, n : Int32) -> Complex raise Refused {
  if n > 0 {
    pow_unsigned(x, n)
  } else {
    divide_complex({ re: 1.0, im: 0.0, }, pow_unsigned(x, -n))
  }
}

///|
/// `z ** w`, including Python's special cases.
///
/// An exponent that is a small integer is applied by repeated squaring, as
/// CPython does; anything else goes through the polar form, which is why
/// `(1+1j) ** 2` is exactly `2j` and `(1+1j) ** 2.0` is not.
pub fn Complex::pow(self : Complex, w : Complex) -> Complex raise Refused {
  if w.im == 0.0 && w.re == @double.floor(w.re) && w.re.abs() <= 100.0 {
    return pow_int(self, w.re.to_int())
  }
  if w.re == 0.0 && w.im == 0.0 {
    return { re: 1.0, im: 0.0, }
  }
  if self.re == 0.0 && self.im == 0.0 {
    if w.im != 0.0 || w.re < 0.0 {
      raise ZeroDivision
    }
    return { re: 0.0, im: 0.0, }
  }
  let magnitude = @math.hypot(self.re, self.im)
  let mut length = @math.pow(magnitude, w.re)
  let angle = self.phase()
  let mut phase = angle * w.re
  if w.im != 0.0 {
    length *= @math.exp(-angle * w.im)
    phase += w.im * @math.ln(magnitude)
  }
  { re: length * @math.cos(phase), im: length * @math.sin(phase), }
}
