// Tests for NM22 (Mont64, MontBig, batch_inv, primitive_root, NTT convolution)
// and NM23 (Gf2k, Gfpk, Frobenius, minimal_poly, Berlekamp-Massey).

///|
test "NM22 Mont64 MontBig batch_inv primitive_root and NTT convolution" {
  let primes : Array[(UInt64, UInt64)] = [
    (ntt_prime_998244353, 3UL),
    (ntt_prime_goldilocks, 7UL),
    (ntt_prime_babybear, 31UL),
  ]
  for pair in primes {
    let (p, expected_g) = pair
    assert_eq(primitive_root(p), expected_g)
    let m = Mont64::new(p)
    let a = p - 12345UL
    let b = p - 67890UL
    let prod_mont = m.from_mont(m.mul(m.to_mont(a), m.to_mont(b)))
    let prod_ref = (@bigint.BigInt::from_uint64(a) *
      @bigint.BigInt::from_uint64(b) %
      @bigint.BigInt::from_uint64(p))
      .to_int64()
      .reinterpret_as_uint64()
    assert_eq(prod_mont, prod_ref)
    // Batch inversion check.
    let xs : Array[UInt64] = [2UL, 5UL, 17UL, p - 1UL, 1234567UL]
    let invs = m.batch_inv(xs[:])
    for i in 0..<xs.length() {
      let check = m.from_mont(m.mul(m.to_mont(xs[i]), m.to_mont(invs[i])))
      assert_eq(check, 1UL)
    }
    // NTT convolution vs naive O(N^2) Poly[Zp64] multiplication.
    let pa : Array[Zp64] = []
    let pb : Array[Zp64] = []
    for i in 0..<19 {
      pa.push(Zp64::new((i * 7 + 3).to_uint64(), p))
    }
    for i in 0..<13 {
      pb.push(Zp64::new((i * 11 + 5).to_uint64(), p))
    }
    let poly_a = Poly::new(pa)
    let poly_b = Poly::new(pb)
    assert_true(poly_a.mul_ntt(poly_b) == poly_a.mul(poly_b))
  }
  // Primitive root discovery for non-hardcoded prime.
  assert_eq(primitive_root(17UL), 3UL)
  assert_eq(primitive_root(257UL), 3UL)
  // MontBig 128-bit odd prime check + batch_inv.
  let big_p = (1N << 127) - 1N
  let mb = MontBig::new(big_p)
  let x = (1N << 90) + 1234567N
  let y = (1N << 80) + 7654321N
  assert_eq(mb.from_mont(mb.mul(mb.to_mont(x), mb.to_mont(y))), x * y % big_p)
  let binvs = mb.batch_inv([x, y, 17N][:])
  assert_eq(x * binvs[0] % big_p, 1N)
  assert_eq(y * binvs[1] % big_p, 1N)
  assert_eq(17N * binvs[2] % big_p, 1N)
}

///|
fn[T : Field + Eq] field_inv_check(a : T) -> Bool raise @moonnum.Refused {
  let one : T = Ring::one()
  let inv = Field::f_div(one, a)
  Ring::r_mul(a, inv) == one
}

///|
test "NM23 Gf2k Gfpk Field laws minimal_poly and Berlekamp-Massey" {
  // GF(2^8) AES (0x11B) and primitive (0x11D).
  for poly in [0x11B, 0x11D] {
    let x = Gf2k::gf256(0x57, poly~)
    let y = Gf2k::gf256(0x83, poly~)
    assert_true(x.mul(x.inv()) == Gf2k::gf256(1, poly~))
    assert_true(x.pow_bigint(255N) == Gf2k::gf256(1, poly~))
    assert_true(x.frobenius(k=8) == x)
    assert_true(field_inv_check(y))
  }
  // Minimal polynomial of generator x = 2 in GF(2^8) (0x11B) is x^8+x^4+x^3+x+1.
  let mp = Gf2k::gf256(2, poly=0x11B).minimal_poly()
  assert_eq(mp, [1, 1, 0, 1, 1, 0, 0, 0, 1])
  // GF(2^64) & GF(2^128) field inverse.
  let g64 = Gf2k::gf2_64(0x1234_5678_9ABC_DEF1UL)
  assert_true(g64.mul(g64.inv()) == Gf2k::gf2_64(1UL))
  let g128 = Gf2k::gf2_128(0xDEAD_BEEF_CAFE_BABEUL, 0x0123_4567_89AB_CDEFUL)
  assert_true(g128.mul(g128.inv()) == Gf2k::gf2_128(0UL, 1UL))
  // GF(3^2) = F_3[t] / (t^2 + 1).
  let elem = Gfpk::new([1UL, 2UL], p=3UL, mod_poly=[1UL, 0UL, 1UL])
  assert_true(
    elem.pow_bigint(8N) == Gfpk::new([1UL], p=3UL, mod_poly=[1UL, 0UL, 1UL]),
  )
  assert_true(field_inv_check(elem))
  // Berlekamp-Massey on Fibonacci over Fraction: c(x) = 1 - x - x^2.
  let fib : Array[@moonnum.Fraction] = [1N, 1N, 2N, 3N, 5N, 8N, 13N, 21N].map(fn(
    n,
  ) {
    @moonnum.Fraction::of_int(n)
  })
  let bm = berlekamp_massey(fib[:])
  assert_eq(bm.length(), 3)
  assert_true(bm[0] == @moonnum.Fraction::of_int(1N))
  assert_true(bm[1] == @moonnum.Fraction::of_int(-1N))
  assert_true(bm[2] == @moonnum.Fraction::of_int(-1N))
  // Berlekamp-Massey over GF(2^8): recurrence s_n = a*s_{n-1} + b*s_{n-2}.
  let a = Gf2k::gf256(0x03)
  let b = Gf2k::gf256(0x15)
  let seq : Array[Gf2k] = [Gf2k::gf256(1), Gf2k::gf256(2)]
  for i in 2..<8 {
    seq.push(a.mul(seq[i - 1]).add(b.mul(seq[i - 2])))
  }
  let lfsr = berlekamp_massey(seq[:])
  assert_eq(lfsr.length(), 3)
  assert_true(lfsr[1] == a)
  assert_true(lfsr[2] == b)
}
