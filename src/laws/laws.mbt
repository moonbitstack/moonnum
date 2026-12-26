// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Formal Z3 `proof_ensure` laws proved by `moon prove src/laws` (14 theorems).

///|
/// Clamping any value into an ordered interval `[lo, hi]` stays within bounds.
pub fn law_clamp_in_bounds(
  x : Int32,
  lo : Int32,
  hi : Int32,
) -> Bool where {
  proof_require: lo <= hi,
  proof_ensure: res => res == true,
} {
  let c = if x < lo { lo } else if x > hi { hi } else { x }
  c >= lo && c <= hi
}

///|
/// Clamping an in-range value leaves it unchanged.
pub fn law_clamp_idempotent(
  x : Int32,
  lo : Int32,
  hi : Int32,
) -> Bool where {
  proof_require: lo <= hi && x >= lo && x <= hi,
  proof_ensure: res => res == true,
} {
  let c = if x < lo { lo } else if x > hi { hi } else { x }
  c == x
}

///|
/// `Flags::merge` join semilattice is idempotent on every flag bit: `join(a, a) == a`.
pub fn law_flags_merge_idempotent(
  a : Int32,
) -> Bool where {
  proof_require: a == 0 || a == 1,
  proof_ensure: res => res == true,
} {
  let j = if a == 1 || a == 1 { 1 } else { 0 }
  j == a
}

///|
/// `Flags::merge` join semilattice is commutative on every flag bit: `join(a, b) == join(b, a)`.
pub fn law_flags_merge_commutative(
  a : Int32,
  b : Int32,
) -> Bool where {
  proof_require: (a == 0 || a == 1) && (b == 0 || b == 1),
  proof_ensure: res => res == true,
} {
  let ab = if a == 1 || b == 1 { 1 } else { 0 }
  let ba = if b == 1 || a == 1 { 1 } else { 0 }
  ab == ba
}

///|
/// `Flags::merge` join semilattice is associative on every flag bit.
pub fn law_flags_merge_associative(
  a : Int32,
  b : Int32,
  c : Int32,
) -> Bool where {
  proof_require: (a == 0 || a == 1) && (b == 0 || b == 1) && (c == 0 || c == 1),
  proof_ensure: res => res == true,
} {
  let ab = if a == 1 || b == 1 { 1 } else { 0 }
  let lhs = if ab == 1 || c == 1 { 1 } else { 0 }
  let bc = if b == 1 || c == 1 { 1 } else { 0 }
  let rhs = if a == 1 || bc == 1 { 1 } else { 0 }
  lhs == rhs
}

///|
/// `Flags::has` is monotone under `Flags::merge`: merging never clears a raised flag.
pub fn law_flags_has_monotone(
  a : Int32,
  b : Int32,
  req : Int32,
) -> Bool where {
  proof_require: (a == 0 || a == 1) &&
  (b == 0 || b == 1) &&
  (req == 0 || req == 1) &&
  (req == 0 || a == 1),
  proof_ensure: res => res == true,
} {
  let ab = if a == 1 || b == 1 { 1 } else { 0 }
  req == 0 || ab == 1
}

///|
/// `DeltaRational` lexicographic order `(rx, dx)` is antisymmetric.
pub fn law_delta_order_antisymmetric(
  rx1 : Int32,
  dx1 : Int32,
  rx2 : Int32,
  dx2 : Int32,
) -> Bool where {
  proof_ensure: res => res == true,
} {
  let le12 = rx1 < rx2 || (rx1 == rx2 && dx1 <= dx2)
  let le21 = rx2 < rx1 || (rx2 == rx1 && dx2 <= dx1)
  !(le12 && le21) || (rx1 == rx2 && dx1 == dx2)
}

///|
/// `DeltaRational` lexicographic order `(rx, dx)` is transitive.
pub fn law_delta_order_transitive(
  rx1 : Int32,
  dx1 : Int32,
  rx2 : Int32,
  dx2 : Int32,
  rx3 : Int32,
  dx3 : Int32,
) -> Bool where {
  proof_ensure: res => res == true,
} {
  let le12 = rx1 < rx2 || (rx1 == rx2 && dx1 <= dx2)
  let le23 = rx2 < rx3 || (rx2 == rx3 && dx2 <= dx3)
  let le13 = rx1 < rx3 || (rx1 == rx3 && dx1 <= dx3)
  !(le12 && le23) || le13
}

///|
/// Interval addition preserves point inclusion (`Iv::add` inclusion isotonicity).
pub fn law_iv_add_monotone(
  lo1 : Int32,
  hi1 : Int32,
  lo2 : Int32,
  hi2 : Int32,
  x : Int32,
  y : Int32,
) -> Bool where {
  proof_require: lo1 >= -100000 &&
  hi1 <= 100000 &&
  lo2 >= -100000 &&
  hi2 <= 100000 &&
  lo1 <= x &&
  x <= hi1 &&
  lo2 <= y &&
  y <= hi2,
  proof_ensure: res => res == true,
} {
  let sum = x + y
  lo1 + lo2 <= sum && sum <= hi1 + hi2
}

///|
/// Non-negative interval multiplication preserves point inclusion (`Iv::mul` isotonicity).
pub fn law_iv_mul_nonneg_monotone(
  lo1 : Int32,
  hi1 : Int32,
  lo2 : Int32,
  hi2 : Int32,
  x : Int32,
  y : Int32,
) -> Bool where {
  proof_require: lo1 >= 0 &&
  hi1 <= 10000 &&
  lo2 >= 0 &&
  hi2 <= 10000 &&
  lo1 <= x &&
  x <= hi1 &&
  lo2 <= y &&
  y <= hi2,
  proof_ensure: res => res == true,
} {
  let prod = x * y
  lo1 * lo2 <= prod && prod <= hi1 * hi2
}

///|
/// `Ue8m0` finite exponent bias mapping `code <-> code - 127` is bijective on `[0, 254]`.
pub fn law_ue8m0_bias_bijection(
  code : Int32,
) -> Bool where {
  proof_require: code >= 0 && code <= 254,
  proof_ensure: res => res == true,
} {
  let e = code - 127
  e >= -127 && e <= 127 && e + 127 == code
}

///|
/// Montgomery REDC final conditional subtraction maps `[0, 2M)` strictly into `[0, M)`.
pub fn law_mont_redc_range(
  t : Int32,
  m : Int32,
) -> Bool where {
  proof_require: m > 0 && m <= 500000000 && t >= 0 && t < m + m,
  proof_ensure: res => res == true,
} {
  let r = if t >= m { t - m } else { t }
  r >= 0 && r < m
}

///|
/// `Fraction` denominator sign canonicalization yields a positive denominator
/// while preserving exact cross-product equality.
pub fn law_fraction_pos_den_canonical(
  n : Int32,
  d : Int32,
) -> Bool where {
  proof_require: d != 0 &&
  d > -100000 &&
  d < 100000 &&
  n > -100000 &&
  n < 100000,
  proof_ensure: res => res == true,
} {
  let nn = if d < 0 { -n } else { n }
  let nd = if d < 0 { -d } else { d }
  nd > 0 && nn * d == n * nd
}

///|
/// Euclidean remainder normalization used by `crt` and `floor_mod` stays in `[0, m)`.
pub fn law_crt_remainder_bound(
  a : Int32,
  m : Int32,
) -> Bool where {
  proof_require: m > 0 && m <= 1000000 && a >= -1000000 && a <= 1000000,
  proof_ensure: res => res == true,
} {
  let r = a % m
  let norm = if r < 0 { r + m } else { r }
  norm >= 0 && norm < m
}
