///|
test "U128, I128, U256, I256 wrapping, saturating, overflow flags, and div_rem" {
  let ov = u128_max.add_out(U128::of_int(1))
  assert_true(ov.flags.has(@flag.overflow))
  assert_true(ov.val == U128::of_int(0))
  assert_true(u128_max.saturating_add(U128::of_int(5)) == u128_max)

  let a = U256::parse("0x100000000000000000000000000000000")
  let b = U256::of_int(3)
  let (q, r) = (a * b + U256::of_int(2)).div_rem(b)
  assert_true(q == a)
  assert_true(r == U256::of_int(2))

  let s = I128::of_int(-7) * I128::of_int(6)
  assert_eq(s.to_string(), "-42")
  let i2 = I256::of_int(-9)
  assert_eq((-i2).to_string(), "9")
}
