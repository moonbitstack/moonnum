// Infinitesimal-extended rationals `real + delta * ε` (ε > 0) for strict
// linear inequalities in simplex and DPLL(T) solvers.

///|
/// An exact rational extended by an infinitesimal `δ > 0`: `self.real + self.delta * δ`.
///
/// Ordered lexicographically on `(real, delta)` so strict inequalities `x < b`
/// reduce identically to `x <= b - δ`.
#derive(Eq, Compare)
pub(all) struct DeltaRational {
  real : Fraction
  delta : Fraction
}

///|
/// Construct `real + delta * δ`.
pub fn DeltaRational::new(real : Fraction, delta : Fraction) -> DeltaRational {
  { real, delta, }
}

///|
/// Additive identity `0`.
pub fn DeltaRational::zero() -> DeltaRational {
  { real: Fraction::default(), delta: Fraction::default(), }
}

///|
/// Multiplicative identity `1` (zero infinitesimal part).
pub fn DeltaRational::one() -> DeltaRational {
  { real: Fraction::of_int(1N), delta: Fraction::default(), }
}

///|
/// Exact rational `q` with zero infinitesimal part.
pub fn DeltaRational::of_fraction(q : Fraction) -> DeltaRational {
  { real: q, delta: Fraction::default(), }
}

///|
/// Machine integer `n` as an exact `DeltaRational`.
pub fn DeltaRational::of_int(n : Int32) -> DeltaRational {
  {
    real: Fraction::of_int(@bigint.BigInt::from_int(n)),
    delta: Fraction::default(),
  }
}

///|
/// Infinitesimal value `k * δ` (default `k = 1`).
pub fn DeltaRational::infinitesimal(
  k~ : Fraction = Fraction::of_int(1N),
) -> DeltaRational {
  { real: Fraction::default(), delta: k, }
}

///|
/// Convert strict upper bound `< bound` into non-strict `<= bound - δ`.
pub fn DeltaRational::strict_lt_bound(bound : Fraction) -> DeltaRational {
  { real: bound, delta: Fraction::of_int(-1N), }
}

///|
/// Convert strict lower bound `> bound` into non-strict `>= bound + δ`.
pub fn DeltaRational::strict_gt_bound(bound : Fraction) -> DeltaRational {
  { real: bound, delta: Fraction::of_int(1N), }
}

///|
/// Add two extended rationals component-wise.
pub fn DeltaRational::add(
  self : DeltaRational,
  other : DeltaRational,
) -> DeltaRational {
  { real: self.real + other.real, delta: self.delta + other.delta, }
}

///|
/// Subtract two extended rationals component-wise.
pub fn DeltaRational::sub(
  self : DeltaRational,
  other : DeltaRational,
) -> DeltaRational {
  { real: self.real - other.real, delta: self.delta - other.delta, }
}

///|
/// Negate both components `-self`.
pub fn DeltaRational::neg(self : DeltaRational) -> DeltaRational {
  { real: -self.real, delta: -self.delta, }
}

///|
/// Multiply by exact rational scalar `k`.
pub fn DeltaRational::scale(
  self : DeltaRational,
  k : Fraction,
) -> DeltaRational {
  { real: self.real * k, delta: self.delta * k, }
}

///|
/// Materialize as a concrete `Double` by instantiating the positive
/// infinitesimal `δ` with `eps`.
pub fn DeltaRational::approx_double(
  self : DeltaRational,
  eps~ : Double = 1.0e-9,
) -> Double raise Refused {
  self.real.to_double() + self.delta.to_double() * eps
}

///|
pub impl Default for DeltaRational with fn default() {
  DeltaRational::zero()
}

///|
pub impl Show for DeltaRational with fn to_string(self) {
  let zero = Fraction::default()
  let one = Fraction::of_int(1N)
  let minus_one = Fraction::of_int(-1N)
  if self.delta == zero {
    return self.real.to_string()
  }
  let d_str = if self.delta == one {
    "delta"
  } else if self.delta == minus_one {
    "-delta"
  } else {
    self.delta.to_string() + "*delta"
  }
  if self.real == zero {
    d_str
  } else if self.delta > zero {
    self.real.to_string() + " + " + d_str
  } else if self.delta == minus_one {
    self.real.to_string() + " - delta"
  } else {
    self.real.to_string() + " - " + (-self.delta).to_string() + "*delta"
  }
}

///|
/// Add two extended rationals component-wise.
pub impl Add for DeltaRational with fn add(self, other) {
  self.add(other)
}

///|
/// Subtract two extended rationals component-wise.
pub impl Sub for DeltaRational with fn sub(self, other) {
  self.sub(other)
}

///|
/// Negate both components `-self`.
pub impl Neg for DeltaRational with fn neg(self) {
  self.neg()
}

///|
pub extend DeltaRational with Show::{to_string, output}

///|
pub extend DeltaRational with Default::{default}

///|
pub extend DeltaRational with Eq::{equal, not_equal}

///|
pub extend DeltaRational with Compare::{compare, lt, le, gt, ge}
