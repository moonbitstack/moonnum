// Arbitrary-precision modular integers (`Mod`) and Gaussian integers (`Gauss`).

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
  if modulus <= 0N {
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
  if g != 1N {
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
  if num >= 0N {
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
  (q, self.sub(q.mul(other)))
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
pub impl Semiring for Gauss with fn zero() {
  { re: 0N, im: 0N, }
}

///|
pub impl Semiring for Gauss with fn one() {
  { re: 1N, im: 0N, }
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
pub impl Ring for Gauss with fn zero() {
  { re: 0N, im: 0N, }
}

///|
pub impl Ring for Gauss with fn one() {
  { re: 1N, im: 0N, }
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
