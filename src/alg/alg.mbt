// Algebraic hierarchy traits and modular/Gaussian/polynomial rings.

///|
/// Associative binary operation `combine`.
pub(open) trait Semigroup {
  fn op_combine(Self, Self) -> Self
}

///|
/// Semigroup with an identity element `empty()`.
pub(open) trait Monoid: Semigroup {
  fn empty() -> Self
}

///|
/// Monoid where every element has an inverse `invert`.
pub(open) trait Group: Monoid {
  fn invert(Self) -> Self
}

///|
/// Commutative ring with additive and multiplicative identities.
pub(open) trait Ring {
  fn zero() -> Self
  fn one() -> Self
  fn r_add(Self, Self) -> Self
  fn r_sub(Self, Self) -> Self
  fn r_mul(Self, Self) -> Self
  fn r_neg(Self) -> Self
}

///|
/// Field extending `Ring` with multiplicative inverse/division.
pub(open) trait Field: Ring {
  fn f_div(Self, Self) -> Self raise @moonnum.Refused
}

///|
/// Totally ordered field.
pub(open) trait OrderedField: Field + Compare {}

///|
/// Normed space element.
pub(open) trait Normed {
  fn norm_val(Self) -> Double
}

///|
/// Modular integer `val mod m` in `Z / mZ`.
#derive(Eq)
pub struct Mod {
  val : @bigint.BigInt
  modulus : @bigint.BigInt
}

///|
pub fn Mod::new(
  val : @bigint.BigInt,
  modulus : @bigint.BigInt,
) -> Mod raise @moonnum.Refused {
  if modulus <= @bigint.BigInt::from_int(0) {
    raise @moonnum.Refused::Domain(reason="modulus must be positive")
  }
  { val: (val % modulus + modulus) % modulus, modulus, }
}

///|
pub fn Mod::add(self : Mod, other : Mod) -> Mod raise @moonnum.Refused {
  if self.modulus != other.modulus {
    raise @moonnum.Refused::Domain(reason="modulus mismatch")
  }
  Mod::new(self.val + other.val, self.modulus)
}

///|
pub fn Mod::sub(self : Mod, other : Mod) -> Mod raise @moonnum.Refused {
  if self.modulus != other.modulus {
    raise @moonnum.Refused::Domain(reason="modulus mismatch")
  }
  Mod::new(self.val - other.val, self.modulus)
}

///|
pub fn Mod::mul(self : Mod, other : Mod) -> Mod raise @moonnum.Refused {
  if self.modulus != other.modulus {
    raise @moonnum.Refused::Domain(reason="modulus mismatch")
  }
  Mod::new(self.val * other.val, self.modulus)
}

///|
pub fn Mod::inv(self : Mod) -> Mod raise @moonnum.Refused {
  let (g, x, _) = @moonnum.gcd_ext(self.val, self.modulus)
  if g != @bigint.BigInt::from_int(1) {
    raise @moonnum.Refused::ZeroDivision
  }
  Mod::new(x, self.modulus)
}

///|
pub fn Mod::pow(self : Mod, exp : @bigint.BigInt) -> Mod raise @moonnum.Refused {
  Mod::new(@moonnum.power(self.val, exp, modulus=self.modulus), self.modulus)
}

///|
/// Gaussian integer `re + im * i` in `Z[i]`.
#derive(Eq)
pub(all) struct Gauss {
  re : @bigint.BigInt
  im : @bigint.BigInt
}

///|
pub fn Gauss::new(re : @bigint.BigInt, im : @bigint.BigInt) -> Gauss {
  { re, im, }
}

///|
pub fn Gauss::norm(self : Gauss) -> @bigint.BigInt {
  self.re * self.re + self.im * self.im
}

///|
pub fn Gauss::conj(self : Gauss) -> Gauss {
  { re: self.re, im: -self.im, }
}

///|
pub fn Gauss::add(self : Gauss, other : Gauss) -> Gauss {
  { re: self.re + other.re, im: self.im + other.im, }
}

///|
pub fn Gauss::sub(self : Gauss, other : Gauss) -> Gauss {
  { re: self.re - other.re, im: self.im - other.im, }
}

///|
pub fn Gauss::mul(self : Gauss, other : Gauss) -> Gauss {
  {
    re: self.re * other.re - self.im * other.im,
    im: self.re * other.im + self.im * other.re,
  }
}

///|
pub fn Gauss::neg(self : Gauss) -> Gauss {
  { re: -self.re, im: -self.im, }
}

///|
fn round_div_bi(num : @bigint.BigInt, den : @bigint.BigInt) -> @bigint.BigInt {
  let half = den >> 1
  if num >= @bigint.BigInt::from_int(0) {
    (num + half) / den
  } else {
    -((-num + half) / den)
  }
}

///|
pub fn Gauss::div_rem(
  self : Gauss,
  other : Gauss,
) -> (Gauss, Gauss) raise @moonnum.Refused {
  let d = other.norm()
  if d.is_zero() {
    raise @moonnum.Refused::ZeroDivision
  }
  let p = self.mul(other.conj())
  let q = Gauss::new(round_div_bi(p.re, d), round_div_bi(p.im, d))
  let r = self.sub(q.mul(other))
  (q, r)
}

///|
pub fn Gauss::gcd(self : Gauss, other : Gauss) -> Gauss {
  let mut a = self
  let mut b = other
  while !b.norm().is_zero() {
    let (_, r) = a.div_rem(b) catch { _ => break }
    a = b
    b = r
  }
  a
}

///|
pub impl Add for Gauss with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for Gauss with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl Mul for Gauss with fn mul(self, other) {
  self.mul(other)
}

///|
pub impl Neg for Gauss with fn neg(self) {
  self.neg()
}

///|
pub impl Ring for Gauss with fn zero() {
  { re: @bigint.BigInt::from_int(0), im: @bigint.BigInt::from_int(0), }
}

///|
pub impl Ring for Gauss with fn one() {
  { re: @bigint.BigInt::from_int(1), im: @bigint.BigInt::from_int(0), }
}

///|
pub impl Ring for Gauss with fn r_add(self, other) {
  self.add(other)
}

///|
pub impl Ring for Gauss with fn r_sub(self, other) {
  self.sub(other)
}

///|
pub impl Ring for Gauss with fn r_mul(self, other) {
  self.mul(other)
}

///|
pub impl Ring for Gauss with fn r_neg(self) {
  self.neg()
}

///|
/// Univariate polynomial over a `Ring` in ascending-degree order `coeffs[0] + coeffs[1]*x + ...`.
#derive(Eq)
pub struct Poly[T] {
  coeffs : Array[T]
}

///|
fn[T : Ring + Eq] trim_poly(cs : Array[T]) -> Array[T] {
  let out = cs.copy()
  let z = Ring::zero()
  while out.length() > 0 && out[out.length() - 1] == z {
    let _ = out.pop()
  }
  out
}

///|
pub fn[T : Ring + Eq] Poly::new(coeffs : Array[T]) -> Poly[T] {
  { coeffs: trim_poly(coeffs), }
}

///|
pub fn[T] Poly::degree(self : Poly[T]) -> Int32 {
  self.coeffs.length() - 1
}

///|
pub fn[T : Ring] Poly::eval(self : Poly[T], x : T) -> T {
  let mut acc = Ring::zero()
  let mut i = self.coeffs.length() - 1
  while i >= 0 {
    acc = Ring::r_add(Ring::r_mul(acc, x), self.coeffs[i])
    i -= 1
  }
  acc
}

///|
pub fn[T : Ring + Eq] Poly::add(self : Poly[T], other : Poly[T]) -> Poly[T] {
  let len = if self.coeffs.length() > other.coeffs.length() {
    self.coeffs.length()
  } else {
    other.coeffs.length()
  }
  let out : Array[T] = Array::makei(len, fn(i) {
    let a = if i < self.coeffs.length() { self.coeffs[i] } else { Ring::zero() }
    let b = if i < other.coeffs.length() {
      other.coeffs[i]
    } else {
      Ring::zero()
    }
    Ring::r_add(a, b)
  })
  Poly::new(out)
}

///|
pub fn[T : Ring + Eq] Poly::sub(self : Poly[T], other : Poly[T]) -> Poly[T] {
  let len = if self.coeffs.length() > other.coeffs.length() {
    self.coeffs.length()
  } else {
    other.coeffs.length()
  }
  let out : Array[T] = Array::makei(len, fn(i) {
    let a = if i < self.coeffs.length() { self.coeffs[i] } else { Ring::zero() }
    let b = if i < other.coeffs.length() {
      other.coeffs[i]
    } else {
      Ring::zero()
    }
    Ring::r_sub(a, b)
  })
  Poly::new(out)
}

///|
pub fn[T : Ring + Eq] Poly::mul(self : Poly[T], other : Poly[T]) -> Poly[T] {
  if self.coeffs.length() == 0 || other.coeffs.length() == 0 {
    return { coeffs: [], }
  }
  let out : Array[T] = Array::make(
    self.coeffs.length() + other.coeffs.length() - 1,
    Ring::zero(),
  )
  for i = 0; i < self.coeffs.length(); i = i + 1 {
    for j = 0; j < other.coeffs.length(); j = j + 1 {
      out[i + j] = Ring::r_add(
        out[i + j],
        Ring::r_mul(self.coeffs[i], other.coeffs[j]),
      )
    }
  }
  Poly::new(out)
}

///|
pub fn[T : Field + Eq] Poly::div_rem(
  self : Poly[T],
  other : Poly[T],
) -> (Poly[T], Poly[T]) raise @moonnum.Refused {
  if other.coeffs.length() == 0 {
    raise @moonnum.Refused::ZeroDivision
  }
  if self.coeffs.length() < other.coeffs.length() {
    return ({ coeffs: [], }, self)
  }
  let rem = self.coeffs.copy()
  let d = other.coeffs.length() - 1
  let lead = other.coeffs[d]
  let q = Array::make(self.coeffs.length() - d, Ring::zero())
  let mut k = self.coeffs.length() - 1
  while k >= d {
    let coeff = Field::f_div(rem[k], lead)
    let shift = k - d
    q[shift] = coeff
    for j = 0; j <= d; j = j + 1 {
      rem[shift + j] = Ring::r_sub(
        rem[shift + j],
        Ring::r_mul(coeff, other.coeffs[j]),
      )
    }
    k -= 1
  }
  (Poly::new(q), Poly::new(rem))
}

///|
pub impl Ring for @moonnum.Fraction with fn zero() {
  @moonnum.Fraction::of_int(@bigint.BigInt::from_int(0))
}

///|
pub impl Ring for @moonnum.Fraction with fn one() {
  @moonnum.Fraction::of_int(@bigint.BigInt::from_int(1))
}

///|
pub impl Ring for @moonnum.Fraction with fn r_add(self, other) {
  self + other
}

///|
pub impl Ring for @moonnum.Fraction with fn r_sub(self, other) {
  self - other
}

///|
pub impl Ring for @moonnum.Fraction with fn r_mul(self, other) {
  self * other
}

///|
pub impl Ring for @moonnum.Fraction with fn r_neg(self) {
  -self
}

///|
pub impl Field for @moonnum.Fraction with fn f_div(self, other) {
  self.divide(other)
}

///|
pub impl OrderedField for @moonnum.Fraction

///|
/// Algebraic semiring with additive/multiplicative identities and binary ops.
pub(open) trait Semiring {
  fn zero() -> Self
  fn one() -> Self
  fn sr_add(Self, Self) -> Self
  fn sr_mul(Self, Self) -> Self
}

///|
/// Euclidean domain extending [`Ring`] with Euclidean division and GCD.
pub(open) trait EuclideanDomain: Ring {
  fn ed_is_zero(Self) -> Bool
  fn ed_div_rem(Self, Self) -> (Self, Self) raise @moonnum.Refused
  fn ed_gcd(Self, Self) -> Self
}

///|
pub impl Semiring for @bigint.BigInt with fn zero() {
  0N
}

///|
pub impl Semiring for @bigint.BigInt with fn one() {
  1N
}

///|
pub impl Semiring for @bigint.BigInt with fn sr_add(self, other) {
  self + other
}

///|
pub impl Semiring for @bigint.BigInt with fn sr_mul(self, other) {
  self * other
}

///|
pub impl Ring for @bigint.BigInt with fn zero() {
  0N
}

///|
pub impl Ring for @bigint.BigInt with fn one() {
  1N
}

///|
pub impl Ring for @bigint.BigInt with fn r_add(self, other) {
  self + other
}

///|
pub impl Ring for @bigint.BigInt with fn r_sub(self, other) {
  self - other
}

///|
pub impl Ring for @bigint.BigInt with fn r_mul(self, other) {
  self * other
}

///|
pub impl Ring for @bigint.BigInt with fn r_neg(self) {
  -self
}

///|
pub impl EuclideanDomain for @bigint.BigInt with fn ed_is_zero(self) {
  self == 0N
}

///|
pub impl EuclideanDomain for @bigint.BigInt with fn ed_div_rem(self, other) {
  @moonnum.divmod(self, other)
}

///|
pub impl EuclideanDomain for @bigint.BigInt with fn ed_gcd(self, other) {
  @moonnum.gcd(self, other)
}

///|
pub impl Semiring for Gauss with fn zero() {
  Ring::zero()
}

///|
pub impl Semiring for Gauss with fn one() {
  Ring::one()
}

///|
pub impl Semiring for Gauss with fn sr_add(self, other) {
  self.add(other)
}

///|
pub impl Semiring for Gauss with fn sr_mul(self, other) {
  self.mul(other)
}

///|
pub impl EuclideanDomain for Gauss with fn ed_is_zero(self) {
  self.re == 0N && self.im == 0N
}

///|
pub impl EuclideanDomain for Gauss with fn ed_div_rem(self, other) {
  self.div_rem(other)
}

///|
pub impl EuclideanDomain for Gauss with fn ed_gcd(self, other) {
  self.gcd(other)
}

///|
pub impl[T : Ring + Eq] Semiring for Poly[T] with fn zero() {
  { coeffs: [], }
}

///|
pub impl[T : Ring + Eq] Semiring for Poly[T] with fn one() {
  Poly::new([Ring::one()])
}

///|
pub impl[T : Ring + Eq] Semiring for Poly[T] with fn sr_add(self, other) {
  self.add(other)
}

///|
pub impl[T : Ring + Eq] Semiring for Poly[T] with fn sr_mul(self, other) {
  self.mul(other)
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn zero() {
  { coeffs: [], }
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn one() {
  Poly::new([Ring::one()])
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn r_add(self, other) {
  self.add(other)
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn r_sub(self, other) {
  self.sub(other)
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn r_mul(self, other) {
  self.mul(other)
}

///|
pub impl[T : Ring + Eq] Ring for Poly[T] with fn r_neg(self) {
  {
    coeffs: Array::makei(self.coeffs.length(), fn(i) {
      Ring::r_neg(self.coeffs[i])
    }),
  }
}

///|
pub impl[T : Field + Eq] EuclideanDomain for Poly[T] with fn ed_is_zero(self) {
  self.coeffs.length() == 0
}

///|
pub impl[T : Field + Eq] EuclideanDomain for Poly[T] with fn ed_div_rem(
  self,
  other,
) {
  self.div_rem(other)
}

///|
pub impl[T : Field + Eq] EuclideanDomain for Poly[T] with fn ed_gcd(self, other) {
  self.gcd(other) catch {
    _ => Poly::new([])
  }
}
