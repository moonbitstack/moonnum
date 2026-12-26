// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "numeric formal Z3 laws runtime smoke" {
  assert_true(@laws.law_clamp_in_bounds(-10, 0, 100))
  assert_true(@laws.law_clamp_in_bounds(200, 0, 100))
  assert_true(@laws.law_clamp_idempotent(50, 0, 100))
  assert_true(@laws.law_flags_merge_idempotent(1))
  assert_true(@laws.law_flags_merge_commutative(0, 1))
  assert_true(@laws.law_flags_merge_associative(1, 0, 1))
  assert_true(@laws.law_flags_has_monotone(1, 0, 1))
  assert_true(@laws.law_delta_order_antisymmetric(3, 4, 3, 4))
  assert_true(@laws.law_delta_order_transitive(1, 5, 2, -1, 2, 3))
  assert_true(@laws.law_iv_add_monotone(-10, 10, -5, 5, 3, -2))
  assert_true(@laws.law_iv_mul_nonneg_monotone(2, 5, 3, 7, 4, 6))
  assert_true(@laws.law_ue8m0_bias_bijection(127))
  assert_true(@laws.law_mont_redc_range(15, 11))
  assert_true(@laws.law_fraction_pos_den_canonical(6, -9))
  assert_true(@laws.law_crt_remainder_bound(-17, 5))
}
