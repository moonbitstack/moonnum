// Continued fractions, rational approximation, numeric-equivalence Hash, and JSON codecs.

///|
/// Mersenne prime `2^61 - 1` used for Python-style cross-type numeric-equivalence hashing.
let hash_prime_bi : @bigint.BigInt = (1N << 61) - 1N

///|
/// Canonical 64-bit hash tag for exact rational `num / den` (`den > 0`), invariant
/// across unreduced pairs, `Int`, finite `Float`, and real `Complex`.
fn rational_hash_u64(num : @bigint.BigInt, den : @bigint.BigInt) -> UInt64 {
  if num.is_zero() {
    return 0UL
  }
  let neg = num < 0N
  let abs_n = if neg { -num } else { num }
  let d_mod = den % hash_prime_bi
  let mag = if d_mod.is_zero() {
    0x1FFF_FFFF_FFFF_FFFEUL
  } else {
    let inv_d = mod_pow_raw(d_mod, hash_prime_bi - 2N, hash_prime_bi)
    (abs_n % hash_prime_bi * inv_d % hash_prime_bi)
    .to_int64()
    .reinterpret_as_uint64()
  }
  if neg {
    mag | 0x8000_0000_0000_0000UL
  } else {
    mag
  }
}

///|
/// Numeric-equivalence hash tag for a `Double` matching `Int` and `Fraction`.
fn double_hash_u64(d : Double) -> UInt64 {
  if d.is_nan() {
    return 0x7FFF_FFFF_FFFF_FFFFUL
  }
  if d.is_inf() {
    return if d < 0.0 {
      0x9FFF_FFFF_FFFF_FFFEUL
    } else {
      0x1FFF_FFFF_FFFF_FFFEUL
    }
  }
  if d == 0.0 {
    return 0UL
  }
  let (neg, num, den) = double_ratio(d)
  rational_hash_u64(if neg { -num } else { num }, den)
}

///|
pub impl Hash for Fraction with fn hash_combine(self, hasher) {
  hasher.combine_uint64(rational_hash_u64(self.num, self.den))
}

///|
pub extend Fraction with Hash::{hash_combine, hash}

///|
/// Encode as a JSON object `{"num": ..., "den": ...}` preserving arbitrary precision.
pub impl ToJson for Fraction with fn to_json(self) {
  Json::object({
    "num": Json::string(self.num.to_string()),
    "den": Json::string(self.den.to_string()),
  })
}

///|
/// Decode a `Fraction` from a JSON string, number, or `{"num", "den"}` object.
pub impl @json.FromJson for Fraction with fn from_json(json, path) {
  match json {
    String(text) =>
      parse_fraction(text) catch {
        err => raise @json.JsonDecodeError((path, err.to_string()))
      }
    Number(d, ..) =>
      Fraction::of_float(d) catch {
        err => raise @json.JsonDecodeError((path, err.to_string()))
      }
    Object(map) => {
      let num = match map.get("num") {
        Some(String(s)) =>
          parse_int(s) catch {
            err => raise @json.JsonDecodeError((path, err.to_string()))
          }
        Some(Number(d, ..)) =>
          trunc_big(d) catch {
            err => raise @json.JsonDecodeError((path, err.to_string()))
          }
        _ => raise @json.JsonDecodeError((path, "Fraction JSON requires 'num'"))
      }
      let den = match map.get("den") {
        Some(String(s)) =>
          parse_int(s) catch {
            err => raise @json.JsonDecodeError((path, err.to_string()))
          }
        Some(Number(d, ..)) =>
          trunc_big(d) catch {
            err => raise @json.JsonDecodeError((path, err.to_string()))
          }
        _ => raise @json.JsonDecodeError((path, "Fraction JSON requires 'den'"))
      }
      Fraction::new(num, den) catch {
        err => raise @json.JsonDecodeError((path, err.to_string()))
      }
    }
    _ =>
      raise @json.JsonDecodeError(
        (path, "expected Fraction JSON object, string, or number"),
      )
  }
}

///|
pub extend Fraction with ToJson::{to_json}

///|
pub extend Fraction with @json.FromJson::{from_json}

///|
/// The closest fraction whose denominator is at most `max`.
pub fn Fraction::limit_denominator(
  self : Fraction,
  max~ : @bigint.BigInt,
) -> Fraction raise Refused {
  if max < 1N {
    raise Domain(reason="max_denominator should be at least 1")
  }
  if self.den <= max {
    return self
  }
  let mut p0 = 0N
  let mut q0 = 1N
  let mut p1 = 1N
  let mut q1 = 0N
  let mut n = self.num
  let mut d = self.den
  while true {
    let a = floor_div_signed(n, d)
    let q2 = q0 + a * q1
    if q2 > max {
      break
    }
    let next_p = p0 + a * p1
    p0 = p1
    q0 = q1
    p1 = next_p
    q1 = q2
    let next = n - a * d
    n = d
    d = next
    if d == 0N {
      break
    }
  }
  let k = (max - q0) / q1
  if 2N * d * (q0 + k * q1) <= self.den {
    make(p1, q1)
  } else {
    make(p0 + k * p1, q0 + k * q1)
  }
}

///|
/// Finite simple continued fraction expansion `[a_0, a_1, ..., a_k]` of `self`.
pub fn Fraction::continued_fraction(self : Fraction) -> Array[@bigint.BigInt] {
  let terms : Array[@bigint.BigInt] = []
  let mut a = self.num
  let mut b = self.den
  while b != 0N {
    let q = floor_div_raw(a, b)
    let r = a - q * b
    terms.push(q)
    a = b
    b = r
  }
  terms
}

///|
/// Reconstruct an exact `Fraction` from a non-empty continued fraction
/// expansion `[a_0, a_1, ..., a_k]`.
pub fn Fraction::of_continued_fraction(
  terms : ArrayView[@bigint.BigInt],
) -> Fraction raise Refused {
  if terms.is_empty() {
    raise Domain(reason="continued fraction cannot be empty")
  }
  let mut num = terms[terms.length() - 1]
  let mut den = 1N
  let mut i = terms.length() - 2
  while i >= 0 {
    if num == 0N {
      raise ZeroDivision
    }
    let next_num = terms[i] * num + den
    den = num
    num = next_num
    i -= 1
  }
  make(num, den)
}

///|
/// Simplest rational (minimum positive denominator, then minimum `|num|`) in
/// the closed interval `[lo, hi]`, matching `dashu-ratio`'s Stern-Brocot /
/// continued-fraction interval simplification.
pub fn Fraction::simplest_in(
  lo : Fraction,
  hi : Fraction,
) -> Fraction raise Refused {
  if lo > hi {
    raise Domain(reason="simplest_in requires lo <= hi")
  }
  if lo == hi {
    return lo
  }
  if lo.num <= 0N && hi.num >= 0N {
    return { num: 0N, den: 1N, }
  }
  if hi.num < 0N {
    return -Fraction::simplest_in(-hi, -lo)
  }
  let cf_lo = lo.continued_fraction()
  let cf_hi = hi.continued_fraction()
  fn alt_cf(cf : Array[@bigint.BigInt]) -> Array[@bigint.BigInt] {
    let n = cf.length()
    if n > 0 && cf[n - 1] > 1N {
      let out = cf.copy()
      out[n - 1] = out[n - 1] - 1N
      out.push(1N)
      out
    } else {
      cf
    }
  }
  fn pick_cf(
    a : Array[@bigint.BigInt],
    b : Array[@bigint.BigInt],
  ) -> Fraction raise Refused {
    let out : Array[@bigint.BigInt] = []
    let mut i = 0
    while i < a.length() && i < b.length() {
      if a[i] == b[i] {
        out.push(a[i])
        i += 1
      } else {
        out.push((if a[i] < b[i] { a[i] } else { b[i] }) + 1N)
        return Fraction::of_continued_fraction(out[:])
      }
    }
    if i < a.length() {
      out.push(a[i] + 1N)
    } else if i < b.length() {
      out.push(b[i] + 1N)
    }
    Fraction::of_continued_fraction(out[:])
  }
  let mut best : Fraction? = None
  let candidates : Array[Fraction] = [
    lo,
    hi,
    pick_cf(cf_lo, cf_hi),
    pick_cf(alt_cf(cf_lo), cf_hi),
    pick_cf(cf_lo, alt_cf(cf_hi)),
    pick_cf(alt_cf(cf_lo), alt_cf(cf_hi)),
  ]
  for cand in candidates {
    if cand >= lo && cand <= hi {
      match best {
        None => best = Some(cand)
        Some(prev) =>
          if cand.den < prev.den ||
            (cand.den == prev.den && cand.abs().num < prev.abs().num) {
            best = Some(cand)
          }
      }
    }
  }
  best.unwrap_or(lo)
}

///|
/// Format a fraction. Without a presentation type it is a ratio, with a digit
/// grouping separator allowed in both halves; with a float type it is the exact
/// rational rounded to the requested digits.
pub fn Fraction::format(
  self : Fraction,
  spec_text : StringView,
) -> String raise Refused {
  let spec = parse_spec(spec_text)
  match spec.ty {
    '\u{0}' => fraction_as_ratio(self, spec)
    'e' | 'E' | 'f' | 'F' | 'g' | 'G' | '%' | 'n' =>
      format_rational_float(
        self.num < 0N,
        if self.num < 0N {
          -self.num
        } else {
          self.num
        },
        self.den,
        spec,
      )
    _ => malformed(spec.ty_at, "unknown format code for a fraction")
  }
}

///|
fn fraction_as_ratio(f : Fraction, spec : Spec) -> String raise Refused {
  if spec.zero {
    malformed(spec.ty_at, "zero padding is not supported for fractions")
  }
  if spec.neg0 {
    malformed(
      spec.ty_at,
      "negative-zero coercion is not supported for fractions",
    )
  }
  if spec.precision >= 0 {
    malformed(
      spec.ty_at,
      "precision is not supported without a presentation type",
    )
  }
  let negative = f.num < 0N
  let magnitude = if negative { -f.num } else { f.num }
  let sep = match spec.group {
    ',' => ","
    '_' => "_"
    _ => ""
  }
  let top = if sep == "" {
    magnitude.to_string()
  } else {
    group_digits(magnitude.to_string(), sep.get_char(0).unwrap(), 3)
  }
  let body = if f.den > 1N || spec.alt {
    let bottom = if sep == "" {
      f.den.to_string()
    } else {
      group_digits(f.den.to_string(), sep.get_char(0).unwrap(), 3)
    }
    top + "/" + bottom
  } else {
    top
  }
  let sign = sign_char_for(negative, spec)
  let sign_text = if sign == '\u{0}' { "" } else { sign.to_string() }
  let padding = spec.width - sign_text.length() - body.length()
  if padding <= 0 {
    return sign_text + body
  }
  match spec.align {
    '<' => sign_text + body + repeat_char(spec.fill, padding)
    '^' => {
      let left = padding / 2
      repeat_char(spec.fill, left) +
      sign_text +
      body +
      repeat_char(spec.fill, padding - left)
    }
    '=' => sign_text + repeat_char(spec.fill, padding) + body
    _ => repeat_char(spec.fill, padding) + sign_text + body
  }
}
