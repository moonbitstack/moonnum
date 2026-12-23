// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "numeric clamp laws" {
  assert_true(@laws.law_clamp_in_bounds(-10, 0, 100))
  assert_true(@laws.law_clamp_in_bounds(200, 0, 100))
  assert_true(@laws.law_clamp_idempotent(50, 0, 100))
}
