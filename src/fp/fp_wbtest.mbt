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

///|
test "Fp4E2M1, Ue8m0, UNorm8/16, SNorm16, and f32 bridges" {
  // Fp4E2M1 exact table values and tie-to-even rounding
  assert_eq(Fp4E2M1::of_f64(1.5).to_f64(), 1.5)
  assert_eq(Fp4E2M1::of_f64(-6.0).to_f64(), -6.0)
  assert_eq(Fp4E2M1::of_f64(100.0).to_f64(), 6.0)
  assert_eq(Fp4E2M1::of_f32(1.25).to_f32(), (1.0 : Float)) // tie 1.25 -> even code 2 (1.0)
  assert_eq(Fp4E2M1::of_f32(1.75).to_f32(), (2.0 : Float)) // tie 1.75 -> even code 4 (2.0)
  let packed = Fp4E2M1::pack_pair(Fp4E2M1::of_f64(3.0), Fp4E2M1::of_f64(-1.5))
  let (lo, hi) = Fp4E2M1::unpack_pair(packed)
  assert_eq(lo.to_f64(), 3.0)
  assert_eq(hi.to_f64(), -1.5)

  // Ue8m0 scale factors
  assert_eq(Ue8m0::of_f64(1.0).to_bits(), 127U)
  assert_eq(Ue8m0::of_f64(1.0).to_f64(), 1.0)
  assert_eq(Ue8m0::of_f32(0.25).to_f64(), 0.25)
  assert_eq(Ue8m0::of_f64(8.0).to_f32(), (8.0 : Float))
  assert_true(Ue8m0::from_bits(255U).to_f64().is_nan())

  // Normalized integer fixed-point
  assert_eq(UNorm8::of_f64(1.0).to_bits(), 255U)
  assert_eq(UNorm8::of_f64(0.0).to_f64(), 0.0)
  assert_eq(UNorm16::of_f64(1.0).to_bits(), 65535U)
  assert_eq(SNorm16::from_bits(0x8000U).to_f64(), -1.0)
  assert_eq(SNorm16::of_f64(1.0).to_bits(), 0x7FFFU)
  assert_eq(SNorm16::of_f64(-1.0).to_bits(), 0x8001U)

  // Float32 F16/FP8 bridges
  assert_eq(F16::of_f32(2.5).to_f32(), (2.5 : Float))
  assert_true(F16::of_f32_out(1.0).flags.is_exact())
  assert_eq(F8E4M3::of_f32(1.5).to_f32(), (1.5 : Float))
  assert_eq(F8E5M2::of_f32(-1.5).to_f32(), (-1.5 : Float))
}

///|
test "DD128 quad precision compensated dot product and batch codecs" {
  // Catastrophic cancellation: (1e16 + 1.0 - 1e16) in Float64 loses 1.0,
  // while DD128 preserves the exact residual 1.0.
  let xs : Array[Double] = [1.0e16, 1.0, -1.0e16, 1.0e-12]
  let ys : Array[Double] = [1.0, 1.0, 1.0, 1.0]
  let dot = DD128::dot_f64(xs[:], ys[:])
  assert_true((dot.to_f64() - 1.0).abs() < 1.0e-11)
  assert_eq(dot.to_f128().to_f64(), dot.to_f64())

  // Exact product rounding tail: (1 + 2^-30)(1 - 2^-30) - 1 = -2^-60
  let eps = 1.0 / (1L << 30).to_double()
  let prod_dot = DD128::dot_f64([1.0 + eps, 1.0][:], [1.0 - eps, -1.0][:])
  let expected_tail = -1.0 / (1L << 60).to_double()
  assert_true((prod_dot.to_f64() - expected_tail).abs() < 1.0e-30)

  let root2 = DD128::of_f64(2.0).sqrt()
  let err2 = (root2 * root2 - DD128::of_f64(2.0)).abs()
  assert_true(err2 < DD128::of_f64(1.0e-30))

  // Batch encode/decode round trips and invalid length check
  let f16s = [F16::of_f64(1.5), F16::of_f64(-2.25)]
  assert_true(decode_f16_le(encode_f16_le(f16s[:])[:]) == f16s)
  let bf16s = [Bf16::of_f32(3.5), Bf16::of_f32(-0.5)]
  assert_true(decode_bf16_le(encode_bf16_le(bf16s[:])[:]) == bf16s)
  let fp8a = [F8E4M3::of_f64(1.5), F8E4M3::of_f64(-2.0)]
  assert_true(decode_f8e4m3(encode_f8e4m3(fp8a[:])[:]) == fp8a)
  let fp8b = [F8E5M2::of_f64(1.5), F8E5M2::of_f64(-2.0)]
  assert_true(decode_f8e5m2(encode_f8e5m2(fp8b[:])[:]) == fp8b)
  let fp4s = [Fp4E2M1::of_f64(0.5), Fp4E2M1::of_f64(-3.0), Fp4E2M1::of_f64(6.0)]
  assert_eq(decode_fp4_packed(encode_fp4_packed(fp4s[:])[:], count=3), fp4s)
  let u8s = [UNorm8::of_f64(0.0), UNorm8::of_f64(1.0)]
  assert_eq(decode_unorm8(encode_unorm8(u8s[:])[:]), u8s)
  let u16s = [UNorm16::of_f64(0.25), UNorm16::of_f64(1.0)]
  assert_eq(decode_unorm16_le(encode_unorm16_le(u16s[:])[:]), u16s)
  let s16s = [SNorm16::of_f64(-1.0), SNorm16::of_f64(0.5)]
  assert_eq(decode_snorm16_le(encode_snorm16_le(s16s[:])[:]), s16s)
  let bad = try {
    ignore(decode_f16_le(b"\x00"[:]))
    false
  } catch {
    @moonnum.Domain(..) => true
    _ => false
  }
  assert_true(bad)
}
