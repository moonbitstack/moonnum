// Open algebraic hierarchy traits (Semigroup..OrderedField, Normed) and core scalar impls.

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
/// Algebraic semiring with additive/multiplicative identities and binary ops.
pub(open) trait Semiring {
  fn zero() -> Self
  fn one() -> Self
  fn sr_add(Self, Self) -> Self
  fn sr_mul(Self, Self) -> Self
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
/// Euclidean domain extending [`Ring`] with Euclidean division and GCD.
pub(open) trait EuclideanDomain: Ring {
  fn ed_is_zero(Self) -> Bool
  fn ed_div_rem(Self, Self) -> (Self, Self) raise @moonnum.Refused
  fn ed_gcd(Self, Self) -> Self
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
pub impl Ring for @moonnum.Fraction with fn zero() {
  @moonnum.Fraction::of_int(0N)
}

///|
pub impl Ring for @moonnum.Fraction with fn one() {
  @moonnum.Fraction::of_int(1N)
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
pub impl Eq for AlgReal with fn equal(self, other) {
  self.compare(other) == 0
}

///|
/// Exact real comparison `-1 | 0 | 1` using interval separation and polynomial GCD.
pub impl Compare for AlgReal with fn compare(self, other) {
  self.compare(other)
}

///|
pub impl Add for AlgReal with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for AlgReal with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl Mul for AlgReal with fn mul(self, other) {
  self.mul(other)
}

///|
pub impl Neg for AlgReal with fn neg(self) {
  self.neg()
}

///|
pub impl Semiring for AlgReal with fn zero() {
  AlgReal::of_fraction(@moonnum.Fraction::default())
}

///|
pub impl Semiring for AlgReal with fn one() {
  AlgReal::of_fraction(@moonnum.Fraction::of_int(1N))
}

///|
pub impl Semiring for AlgReal with fn sr_add(self, other) {
  self.add(other)
}

///|
pub impl Semiring for AlgReal with fn sr_mul(self, other) {
  self.mul(other)
}

///|
pub impl Ring for AlgReal with fn zero() {
  AlgReal::of_fraction(@moonnum.Fraction::default())
}

///|
pub impl Ring for AlgReal with fn one() {
  AlgReal::of_fraction(@moonnum.Fraction::of_int(1N))
}

///|
pub impl Ring for AlgReal with fn r_add(self, other) {
  self.add(other)
}

///|
pub impl Ring for AlgReal with fn r_sub(self, other) {
  self.sub(other)
}

///|
pub impl Ring for AlgReal with fn r_mul(self, other) {
  self.mul(other)
}

///|
pub impl Ring for AlgReal with fn r_neg(self) {
  self.neg()
}

///|
pub impl Field for AlgReal with fn f_div(self, other) {
  self.divide(other)
}

///|
pub impl OrderedField for AlgReal

///|
pub impl Show for AlgReal with fn output(self, logger) {
  if self.lo == self.hi {
    logger.write_string(self.lo.to_string())
  } else {
    logger.write_string(
      "AlgReal(" + self.lo.to_string() + ", " + self.hi.to_string() + ")",
    )
  }
}

///|
pub extend AlgReal with Eq::{equal, not_equal}

///|
pub extend AlgReal with Compare::{lt, le, gt, ge}

///|
pub extend AlgReal with Show::{output, to_string}

///|
pub impl Eq for Gf2k with fn equal(self, other) {
  let (a, b) = self.adopt(other)
  a.val_hi == b.val_hi &&
  a.val_lo == b.val_lo &&
  a.deg == b.deg &&
  a.poly_hi == b.poly_hi &&
  a.poly_lo == b.poly_lo
}

///|
pub impl Add for Gf2k with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for Gf2k with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl Mul for Gf2k with fn mul(self, other) {
  self.mul(other)
}

///|
pub impl Neg for Gf2k with fn neg(self) {
  self.neg()
}

///|
pub impl Semiring for Gf2k with fn zero() {
  { val_hi: 0UL, val_lo: 0UL, poly_hi: 0UL, poly_lo: 0UL, deg: 0, }
}

///|
pub impl Semiring for Gf2k with fn one() {
  { val_hi: 0UL, val_lo: 1UL, poly_hi: 0UL, poly_lo: 0UL, deg: 0, }
}

///|
pub impl Semiring for Gf2k with fn sr_add(self, other) {
  self.add(other)
}

///|
pub impl Semiring for Gf2k with fn sr_mul(self, other) {
  self.mul(other)
}

///|
pub impl Ring for Gf2k with fn zero() {
  { val_hi: 0UL, val_lo: 0UL, poly_hi: 0UL, poly_lo: 0UL, deg: 0, }
}

///|
pub impl Ring for Gf2k with fn one() {
  { val_hi: 0UL, val_lo: 1UL, poly_hi: 0UL, poly_lo: 0UL, deg: 0, }
}

///|
pub impl Ring for Gf2k with fn r_add(self, other) {
  self.add(other)
}

///|
pub impl Ring for Gf2k with fn r_sub(self, other) {
  self.sub(other)
}

///|
pub impl Ring for Gf2k with fn r_mul(self, other) {
  self.mul(other)
}

///|
pub impl Ring for Gf2k with fn r_neg(self) {
  self.neg()
}

///|
pub impl Field for Gf2k with fn f_div(self, other) {
  self.div(other)
}

///|
pub impl Show for Gf2k with fn output(self, logger) {
  logger.write_string(
    "GF(2^" + self.deg.to_string() + ")(" + self.val_lo.to_string() + ")",
  )
}
