// Tests for NM16 (F128 binary128 wire codecs, fma/exp/ln, zero-alloc MutByteSlice batch codecs)
// and NM20 (OCP Microscaling MX v1.0 32-element blocks & dot kernel).

///|
fn bytes_to_hex(b : Bytes) -> String {
  let digits = "0123456789ABCDEF"
  let sb = StringBuilder()
  for i in 0..<b.length() {
    let v = b[i].to_int()
    sb.write_char(digits.get_char((v >> 4) & 0xF).unwrap())
    sb.write_char(digits.get_char(v & 0xF).unwrap())
  }
  sb.to_string()
}

///|
test "NM16 F128 binary128 wire vectors fma exp ln and Compare" {
  let one = F128::of_f64(1.0)
  assert_eq(bytes_to_hex(one.to_be_bytes()), "3FFF0000000000000000000000000000")
  assert_true(F128::from_be_bytes(one.to_be_bytes()[:]) == one)
  assert_true(F128::from_le_bytes(one.to_le_bytes()[:]) == one)
  let neg2 = F128::of_f64(-2.0)
  assert_eq(
    bytes_to_hex(neg2.to_be_bytes()),
    "C0000000000000000000000000000000",
  )
  let tenth = F128::parse("0.1")
  assert_eq(
    bytes_to_hex(tenth.to_be_bytes()),
    "3FFB999999999999999999999999999A",
  )
  assert_true(F128::from_be_bytes(tenth.to_be_bytes()[:]) == tenth)
  let sub_be = Bytes::from_array(
    Array::makei(16, fn(i) { if i == 15 { b'\x01' } else { b'\x00' } }),
  )
  let sub = F128::from_be_bytes(sub_be[:])
  assert_eq(sub.to_be_bytes(), sub_be)
  let inf = F128::of_f64(1.0 / 0.0)
  assert_eq(bytes_to_hex(inf.to_be_bytes()), "7FFF0000000000000000000000000000")
  assert_true(neg2 < one && one < inf)
  let three = F128::of_f64(3.0)
  let back = three.ln().exp()
  assert_true((back - three).abs().to_f64() < 1.0e-30)
  let fma_val = F128::parse("1.5").fma(F128::parse("2.5"), F128::parse("0.25"))
  assert_true(fma_val == F128::of_f64(4.0))
}

///|
test "NM16 zero-alloc MutByteSlice batch codecs" {
  let f16s : Array[F16] = [
    F16::of_f64(1.0),
    F16::of_f64(-2.5),
    F16::of_f64(0.0),
  ]
  let buf_arr = FixedArray::make(16, b'\x00')
  let dst = @slice.MutByteSlice::of(buf_arr)
  let n = encode_f16_le_into(f16s[:], dst)
  assert_eq(n, 6)
  let out : FixedArray[F16] = FixedArray::make(3, F16::from_bits(0U))
  let read = decode_f16_le_into(
    Bytes::from_array(Array::makei(6, fn(i) { buf_arr[i] }))[:],
    out,
  )
  assert_eq(read, 3)
  for i in 0..<3 {
    assert_true(out[i] == f16s[i])
  }
  let fp4s : Array[Fp4E2M1] = [
    Fp4E2M1::of_f64(0.5),
    Fp4E2M1::of_f64(-1.5),
    Fp4E2M1::of_f64(6.0),
    Fp4E2M1::of_f64(-4.0),
  ]
  let n4 = encode_fp4_packed_into(fp4s[:], dst)
  assert_eq(n4, 2)
  let out4 : FixedArray[Fp4E2M1] = FixedArray::make(4, Fp4E2M1::from_bits(0U))
  let r4 = decode_fp4_packed_into(
    Bytes::from_array(Array::makei(2, fn(i) { buf_arr[i] }))[:],
    out4,
    count=4,
  )
  assert_eq(r4, 4)
  for i in 0..<4 {
    assert_true(out4[i] == fp4s[i])
  }
}

///|
test "NM20 OCP Microscaling MX v1.0 all 6 formats and dot kernel" {
  let xs : Array[Float] = Array::makei(32, fn(i) {
    Float::from_double((i.to_double() - 16.0) * 0.25)
  })
  let ys : Array[Float] = Array::makei(32, fn(i) {
    Float::from_double((i % 5).to_double() - 2.0)
  })
  let mut ref_dot = 0.0
  for i in 0..<32 {
    ref_dot += xs[i].to_double() * ys[i].to_double()
  }
  let fmts : Array[(MxFormat, Int32, Double)] = [
    (MxFp8E4M3, 32, 0.5),
    (MxFp8E5M2, 32, 1.5),
    (MxFp6E3M2, 24, 1.5),
    (MxFp6E2M3, 24, 1.0),
    (MxFp4E2M1, 16, 4.0),
    (MxInt8, 32, 0.5),
  ]
  for entry in fmts {
    let (fmt, payload_len, tol) = entry
    let bx = mx_quantize_f32(xs[:], format=fmt)
    let by = mx_quantize_f32(ys[:], format=fmt)
    assert_eq(bx.data.length(), payload_len)
    let dx = mx_dequantize_f32(bx)
    assert_eq(dx.length(), 32)
    let dot = mx_dot_f32(bx, by).to_double()
    assert_true((dot - ref_dot).abs() <= tol)
    let raw = FixedArray::make(1 + payload_len, b'\x00')
    let wrote = bx.write_into(@slice.MutByteSlice::of(raw))
    assert_eq(wrote, 1 + payload_len)
    let wire = Bytes::from_array(Array::makei(wrote, fn(i) { raw[i] }))
    assert_eq(MxBlock::decode(fmt, wire[:]), bx)
  }
}
