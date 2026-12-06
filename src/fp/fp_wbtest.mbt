///|
test "F16, Bf16, F8E4M3, F8E5M2 bit-exact conversions and flags" {
  // IEEE binary16: 1.0 = 0x3C00, -2.0 = 0xC000, +Inf = 0x7C00
  let one = F16::of_f64_out(1.0)
  assert_eq(one.val.to_bits(), 0x3C00U)
  assert_true(one.flags.is_exact())
  assert_eq(F16::of_f64(-2.0).to_bits(), 0xC000U)
  assert_eq(F16::from_bits(0x3C00U).to_f64(), 1.0)
  assert_eq(F16::from_bits(0x3C00U).add(F16::from_bits(0x4000U)).to_f64(), 3.0)

  let ov = F16::of_f64_out(100000.0)
  assert_true(ov.flags.has(@flag.overflow))
  assert_eq(ov.val.to_bits(), 0x7C00U)

  // BF16: 1.0f = 0x3F80
  let b1 = Bf16::of_f32_out(1.0)
  assert_eq(b1.val.to_bits(), 0x3F80U)
  assert_true(b1.flags.is_exact())
  assert_eq(b1.val.mul(Bf16::of_f32(3.5)).to_f64(), 3.5)

  // FP8 E4M3 / E5M2
  assert_eq(F8E4M3::of_f64(1.0).to_f64(), 1.0)
  assert_eq(F8E4M3::of_f64(1000.0).to_f64(), 448.0)
  assert_eq(F8E5M2::of_f64(1.5).to_f64(), 1.5)
}

///|
test "F128 quad precision arithmetic and sqrt" {
  let two = F128::of_f64(2.0)
  let s = two.sqrt()
  let diff = (s * s - two).to_f64().abs()
  assert_true(diff < 1.0e-30)
  let dz = two.div_out(F128::of_f64(0.0))
  assert_true(dz.flags.has(@flag.div_zero))
}
