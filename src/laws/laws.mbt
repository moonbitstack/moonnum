// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
