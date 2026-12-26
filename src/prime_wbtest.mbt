// Tests for NM08 (Baillie-PSW primality, Binary GCD, CRT), NM09 (f64 stepping/frexp/ldexp),
// NM10 (Fraction JSON & cross-type numeric-equivalence Hash), NM12 (BigFloat PEP 3101 format),
// and NM13 (TiesToAway/TiesToZero/Round05Up, Context::resolve, single-rounding BigFloat::fma).

///|
test "NM08 Baillie-PSW rejects Carmichael numbers and pseudoprimes" {
  let composites : Array[@bigint.BigInt] = [
    0N,
    1N,
    4N,
    9N,
    25N,
    49N,
    121N,
    561N,
    1105N,
    1729N,
    2047N,
    2465N,
    2821N,
    3277N,
    4033N,
    4681N,
    6601N,
    8321N,
    8911N,
    41041N,
    341550071728321N,
    998244353N * 998244353N,
  ]
  for n in composites {
    assert_false(is_prime(n))
  }
  let primes : Array[@bigint.BigInt] = [
    2N,
    3N,
    5N,
    17N,
    101N,
    65537N,
    998244353N,
    (1N << 61) - 1N,
    18446744069414584321N,
    (1N << 89) - 1N,
  ]
  for p in primes {
    assert_true(is_prime(p))
  }
  assert_eq(next_prime(1N), 2N)
  assert_eq(next_prime(560N), 563N)
  assert_eq(next_prime(1728N), 1733N)
}

///|
test "NM08 Binary GCD and Chinese Remainder Theorem" {
  let a = (1N << 200) * 15N
  let b = (1N << 3) * 35N
  assert_eq(gcd(a, b), 40N)
  assert_eq(gcd(-a, b), 40N)
  assert_eq(gcd(0N, -42N), 42N)
  let (x, m) = crt([2N, 3N, 2N][:], [3N, 5N, 7N][:])
  assert_eq(x, 23N)
  assert_eq(m, 105N)
  let (x2, m2) = crt([1N, 5N][:], [4N, 6N][:])
  assert_eq(x2, 5N)
  assert_eq(m2, 12N)
  let bad = try {
    let _ = crt([1N, 2N][:], [4N, 6N][:])
    false
  } catch {
    Domain(_) => true
    _ => false
  }
  assert_true(bad)
}

///|
test "NM09 IEEE f64 next_up next_down ulp frexp ldexp" {
  assert_eq(ulp_f64(1.0), ldexp_f64(1.0, -52))
  assert_eq(next_up_f64(1.0) - 1.0, ulp_f64(1.0))
  assert_eq(next_down_f64(next_up_f64(1.0)), 1.0)
  assert_eq(next_up_f64(0.0), 5.0e-324)
  assert_eq(next_up_f64(-0.0), 5.0e-324)
  assert_eq(next_down_f64(0.0), -5.0e-324)
  assert_eq(next_up_f64(-5.0e-324), -0.0)
  assert_true(next_up_f64(@double.infinity).is_inf())
  assert_true(next_up_f64(@double.not_a_number).is_nan())
  let (m, e) = frexp_f64(6.0)
  assert_eq(m, 0.75)
  assert_eq(e, 3)
  assert_eq(ldexp_f64(m, e), 6.0)
  let (ms, es) = frexp_f64(5.0e-324)
  assert_eq(ldexp_f64(ms, es), 5.0e-324)
  let (m0, e0) = frexp_f64(0.0)
  assert_eq(m0, 0.0)
  assert_eq(e0, 0)
}

///|
test "NM10 Fraction ToJson FromJson and numeric-equivalence Hash" {
  let f = Fraction::new(6N, 8N)
  let j = f.to_json()
  let back : Fraction = @json.from_json(j)
  assert_true(back == f)
  let half_a = Fraction::new(2N, 4N)
  let half_b = Fraction::of_float(0.5)
  assert_eq(half_a.hash(), half_b.hash())
  let n_int = Number::Int(5N)
  let n_flt = Number::Float(5.0)
  let n_frc = Number::Fraction(Fraction::new(10N, 2N))
  let n_cpl = Number::Complex(Complex::new(5.0, 0.0))
  assert_eq(n_int.hash(), n_flt.hash())
  assert_eq(n_int.hash(), n_frc.hash())
  assert_eq(n_int.hash(), n_cpl.hash())
  assert_eq(Number::Fraction(half_a).hash(), Number::Float(0.5).hash())
}

///|
test "NM12 BigFloat PEP 3101 formatting" {
  let bf = BigFloat::parse("1234.5678", context=Context::new(128))
  assert_eq(format_bigfloat(bf, ".2f"), "1234.57")
  assert_eq(bf.format(",.2f"), "1,234.57")
  assert_eq(bf.format(".3e"), "1.235e+03")
  assert_eq(bf.format(".5g"), "1234.6")
  assert_eq(BigFloat::parse("0.25").format(".1%"), "25.0%")
  assert_eq(BigFloat::nan().format(".2f"), "nan")
  assert_eq(BigFloat::infinity().format("+.2f"), "+inf")
}

///|
test "NM13 Rounding modes Context::resolve and single-rounding BigFloat::fma" {
  // TiesToAway vs Nearest vs TiesToZero on 2.5 and 3.5.
  let two_half = BigFloat::of_double(2.5)
  let three_half = BigFloat::of_double(3.5)
  assert_eq(two_half.to_bigint(rounding=Rounding::Nearest), 2N)
  assert_eq(two_half.to_bigint(rounding=Rounding::TiesToAway), 3N)
  assert_eq(three_half.to_bigint(rounding=Rounding::TiesToZero), 3N)
  assert_eq(three_half.to_bigint(rounding=Rounding::TiesToAway), 4N)
  // Context::resolve via @moonknob.Merge.
  let base = Context::new(80, rounding=Rounding::Floor)
  let c1 = Context::resolve(context=base, precision=128)
  assert_eq(c1.precision, 128)
  assert_true(c1.rounding == Rounding::Floor)
  let c2 = Context::resolve(context=base, precision=128, wins=Base)
  assert_eq(c2.precision, 80)
  // True single-rounding FMA: (1 + 2^-52)*(1 - 2^-52) - 1 == -2^-104 != 0.
  let ctx = Context::new(53, rounding=Rounding::Nearest)
  let eps = BigFloat::from_parts(1N, -52, context=ctx)
  let one = BigFloat::one(context=ctx)
  let a = ctx.add(one, eps)
  let b = ctx.sub(one, eps)
  let double_rounded = ctx.sub(ctx.mul(a, b), one)
  assert_true(double_rounded.is_zero())
  let fused = a.fma(b, -one, context=ctx)
  assert_true(fused == BigFloat::from_parts(-1N, -104, context=ctx))
}
