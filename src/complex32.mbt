// Single-precision complex numbers paired with Double Complex promotion.

///|
/// A single-precision complex number: `z.re + z.im * j`.
///
/// Mirrors [`Complex`] for 32-bit GPU/DSP/tensor workloads while sharing the same
/// `+`, `-`, `*`, `-z` operators and explicit [`Complex32::divide`] zero check.
#derive(@debug.Debug)
pub(all) struct Complex32 {
  re : Float
  im : Float
}

///|
/// Construct `re + im * j`.
pub fn Complex32::new(re : Float, im : Float) -> Complex32 {
  { re, im, }
}

///|
/// The single-precision imaginary unit `1j`.
pub fn Complex32::j() -> Complex32 {
  { re: (0.0 : Float), im: (1.0 : Float), }
}

///|
/// Narrow a double-precision [`Complex`] to [`Complex32`].
pub fn Complex32::of_complex(z : Complex) -> Complex32 {
  { re: Float::from_double(z.re), im: Float::from_double(z.im), }
}

///|
/// Widen this value losslessly to a double-precision [`Complex`].
pub fn Complex32::to_complex(self : Complex32) -> Complex {
  { re: self.re.to_double(), im: self.im.to_double(), }
}

///|
/// Complex addition `self + other`.
pub fn Complex32::add(self : Complex32, other : Complex32) -> Complex32 {
  { re: self.re + other.re, im: self.im + other.im, }
}

///|
/// Complex subtraction `self - other`.
pub fn Complex32::sub(self : Complex32, other : Complex32) -> Complex32 {
  { re: self.re - other.re, im: self.im - other.im, }
}

///|
/// Complex multiplication `self * other`.
pub fn Complex32::mul(self : Complex32, other : Complex32) -> Complex32 {
  {
    re: self.re * other.re - self.im * other.im,
    im: self.re * other.im + self.im * other.re,
  }
}

///|
/// Unary negation `-self`.
pub fn Complex32::neg(self : Complex32) -> Complex32 {
  { re: -self.re, im: -self.im, }
}

///|
/// Complex conjugate `self.re - self.im * j`.
pub fn Complex32::conjugate(self : Complex32) -> Complex32 {
  { re: self.re, im: -self.im, }
}

///|
/// Squared Euclidean modulus `self.re^2 + self.im^2`.
pub fn Complex32::norm_sq(self : Complex32) -> Float {
  self.re * self.re + self.im * self.im
}

///|
/// Euclidean norm `|self|`, using double-precision `hypot` recovery to avoid
/// spurious intermediate overflow.
pub fn Complex32::abs(self : Complex32) -> Float {
  Float::from_double(self.to_complex().abs())
}

///|
/// Smith's overflow-safe complex division `self / other`, raising
/// `ZeroDivision` on `0 + 0j`.
pub fn Complex32::divide(
  self : Complex32,
  other : Complex32,
) -> Complex32 raise Refused {
  let zero : Float = 0.0
  if other.re == zero && other.im == zero {
    raise ZeroDivision
  }
  Complex32::of_complex(self.to_complex().divide(other.to_complex()))
}

///|
pub impl Default for Complex32 with fn default() {
  { re: (0.0 : Float), im: (0.0 : Float), }
}

///|
pub impl Eq for Complex32 with fn equal(self, other) {
  self.re == other.re && self.im == other.im
}

///|
pub impl Show for Complex32 with fn to_string(self) {
  repr_complex(self.to_complex())
}

///|
/// Complex addition `self + other`.
pub impl Add for Complex32 with fn add(self, other) {
  self.add(other)
}

///|
/// Complex subtraction `self - other`.
pub impl Sub for Complex32 with fn sub(self, other) {
  self.sub(other)
}

///|
/// Complex multiplication `self * other`.
pub impl Mul for Complex32 with fn mul(self, other) {
  self.mul(other)
}

///|
/// Unary negation `-self`.
pub impl Neg for Complex32 with fn neg(self) {
  self.neg()
}

///|
pub extend Complex32 with Show::{to_string, output}

///|
pub extend Complex32 with Default::{default}

///|
pub extend Complex32 with Eq::{equal, not_equal}

///|
pub extend Complex32 with @debug.Debug::{to_repr}
