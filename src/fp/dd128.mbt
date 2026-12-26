// Hardware double-double (unevaluated sum `hi + lo` with ~106-bit significand)
// using Knuth two_sum and Veltkamp/Dekker error-free multiplication.

///|
/// Quad-precision-class hardware float backed by an unevaluated pair `hi + lo`
/// (`|lo| <= 0.5 * ulp(hi)`).
///
/// Gives ~106 bits of significand precision with zero heap or `BigInt`
/// allocations for inner products, KKT residual refinement, and compensated sums.
#derive(Eq, Compare, @debug.Debug)
pub(all) struct DD128 {
  hi : Double
  lo : Double
}

///|
fn two_sum(a : Double, b : Double) -> (Double, Double) {
  let s = a + b
  let v = s - a
  let e = a - (s - v) + (b - v)
  (s, e)
}

///|
fn quick_two_sum(a : Double, b : Double) -> (Double, Double) {
  let s = a + b
  let e = b - (s - a)
  (s, e)
}

///|
fn split_double(a : Double) -> (Double, Double) {
  let splitter = 134217729.0 // 2^27 + 1
  if a.abs() > 1.0e298 {
    let scaled = a * 3.725290298461914e-9 // 2^-28
    let t = splitter * scaled
    let hi = t - (t - scaled)
    let lo = scaled - hi
    return (hi * 268435456.0, lo * 268435456.0)
  }
  let t = splitter * a
  let hi = t - (t - a)
  let lo = a - hi
  (hi, lo)
}

///|
fn two_prod(a : Double, b : Double) -> (Double, Double) {
  let p = a * b
  if !p.is_finite() {
    return (p, 0.0)
  }
  let (ah, al) = split_double(a)
  let (bh, bl) = split_double(b)
  let err = ah * bh - p + ah * bl + al * bh + al * bl
  (p, err)
}

///|
fn renorm(hi : Double, lo : Double) -> DD128 {
  if hi.is_nan() || lo.is_nan() {
    return { hi: 0.0 / 0.0, lo: 0.0, }
  }
  if hi.is_inf() {
    return { hi, lo: 0.0, }
  }
  let (s, e) = two_sum(hi, lo)
  { hi: s, lo: e, }
}

///|
/// Additive identity `0.0`.
pub fn DD128::zero() -> DD128 {
  { hi: 0.0, lo: 0.0, }
}

///|
/// Multiplicative identity `1.0`.
pub fn DD128::one() -> DD128 {
  { hi: 1.0, lo: 0.0, }
}

///|
/// Lift a `Double` losslessly into `DD128`.
pub fn DD128::of_f64(x : Double) -> DD128 {
  { hi: x, lo: 0.0, }
}

///|
/// Construct from `(hi, lo)` normalized into non-overlapping form.
pub fn DD128::new(hi : Double, lo : Double) -> DD128 {
  renorm(hi, lo)
}

///|
/// Round back to nearest IEEE `Double`.
pub fn DD128::to_f64(self : DD128) -> Double {
  self.hi + self.lo
}

///|
/// Lift to software 113-bit [`F128`].
pub fn DD128::to_f128(self : DD128) -> F128 {
  F128::of_f64(self.hi) + F128::of_f64(self.lo)
}

///|
/// Unary negation `-self`.
pub fn DD128::neg(self : DD128) -> DD128 {
  { hi: -self.hi, lo: -self.lo, }
}

///|
/// Absolute value `|self|`.
pub fn DD128::abs(self : DD128) -> DD128 {
  if self.hi < 0.0 || (self.hi == 0.0 && self.lo < 0.0) {
    self.neg()
  } else {
    self
  }
}

///|
/// Accurate double-double addition (`sloppy` / Priest-style normalized IEEE dd add).
pub fn DD128::add(self : DD128, other : DD128) -> DD128 {
  let (s1, s2) = two_sum(self.hi, other.hi)
  let (t1, t2) = two_sum(self.lo, other.lo)
  let s2b = s2 + t1
  let (sh, sl) = quick_two_sum(s1, s2b)
  let (th, tl) = quick_two_sum(sh, sl + t2)
  { hi: th, lo: tl, }
}

///|
/// Accurate double-double subtraction `self - other`.
pub fn DD128::sub(self : DD128, other : DD128) -> DD128 {
  self.add(other.neg())
}

///|
/// Accurate double-double multiplication `self * other`.
pub fn DD128::mul(self : DD128, other : DD128) -> DD128 {
  let (p1, p2) = two_prod(self.hi, other.hi)
  let p2b = p2 + (self.hi * other.lo + self.lo * other.hi)
  renorm(p1, p2b)
}

///|
/// Double-double division `self / other` (IEEE semantics on zero divisor).
pub fn DD128::div(self : DD128, other : DD128) -> DD128 {
  let q1 = self.hi / other.hi
  if !q1.is_finite() {
    return DD128::of_f64(q1)
  }
  let r = self.sub(other.mul(DD128::of_f64(q1)))
  let q2 = r.hi / other.hi
  let r2 = r.sub(other.mul(DD128::of_f64(q2)))
  let q3 = r2.hi / other.hi
  let (s1, s2) = quick_two_sum(q1, q2)
  DD128::new(s1, s2).add(DD128::of_f64(q3))
}

///|
/// Checked division raising `ZeroDivision` on `0`.
pub fn DD128::divide(
  self : DD128,
  other : DD128,
) -> DD128 raise @moonnum.Refused {
  if other.hi == 0.0 && other.lo == 0.0 {
    raise @moonnum.Refused::ZeroDivision
  }
  self.div(other)
}

///|
/// Square root with Heron refinement to ~106 bits (`NaN` for negatives).
pub fn DD128::sqrt(self : DD128) -> DD128 {
  if self.hi == 0.0 && self.lo == 0.0 {
    return DD128::zero()
  }
  if self.hi < 0.0 {
    return { hi: 0.0 / 0.0, lo: 0.0, }
  }
  let mut x = DD128::of_f64(self.hi.sqrt())
  let half = DD128::of_f64(0.5)
  x = x.add(self.div(x)).mul(half)
  x = x.add(self.div(x)).mul(half)
  x
}

///|
/// Quad-precision compensated inner product of two `Double` slices without
/// intermediate rounding or heap allocation.
pub fn DD128::dot_f64(
  xs : ArrayView[Double],
  ys : ArrayView[Double],
) -> DD128 raise @moonnum.Refused {
  if xs.length() != ys.length() {
    raise @moonnum.Refused::Domain(
      reason="vector length mismatch in DD128::dot_f64",
    )
  }
  let mut acc = DD128::zero()
  for i in 0..<xs.length() {
    let (p, err) = two_prod(xs[i], ys[i])
    acc = acc.add({ hi: p, lo: err, })
  }
  acc
}

///|
pub impl Default for DD128 with fn default() {
  DD128::zero()
}

///|
pub impl Show for DD128 with fn output(self, logger) {
  logger.write_string(self.to_f128().to_string())
}

///|
/// Accurate double-double addition (`sloppy` / Priest-style normalized IEEE dd add).
pub impl Add for DD128 with fn add(self, other) {
  self.add(other)
}

///|
/// Accurate double-double subtraction `self - other`.
pub impl Sub for DD128 with fn sub(self, other) {
  self.sub(other)
}

///|
/// Accurate double-double multiplication `self * other`.
pub impl Mul for DD128 with fn mul(self, other) {
  self.mul(other)
}

///|
/// Double-double division `self / other` (IEEE semantics on zero divisor).
pub impl Div for DD128 with fn div(self, other) {
  self.div(other)
}

///|
/// Unary negation `-self`.
pub impl Neg for DD128 with fn neg(self) {
  self.neg()
}

///|
pub extend DD128 with Default::{default}

///|
pub extend DD128 with Eq::{equal, not_equal}

///|
pub extend DD128 with Compare::{compare, lt, le, gt, ge}

///|
pub extend DD128 with Show::{output, to_string}
