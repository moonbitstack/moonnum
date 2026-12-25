// Outward-rounded interval arithmetic (IEEE 1788 style), decorated intervals,
// and arbitrary-precision midpoint-radius balls.

///|
fn next_down(x : Double) -> Double {
  if x.is_nan() || x == -1.0 / 0.0 {
    return x
  }
  if x == 0.0 {
    return -5.0e-324
  }
  let u = x.reinterpret_as_uint64()
  let nu = if x > 0.0 { u - 1UL } else { u + 1UL }
  nu.reinterpret_as_double()
}

///|
fn next_up(x : Double) -> Double {
  if x.is_nan() || x == 1.0 / 0.0 {
    return x
  }
  if x == 0.0 {
    return 5.0e-324
  }
  let u = x.reinterpret_as_uint64()
  let nu = if x > 0.0 { u + 1UL } else { u - 1UL }
  nu.reinterpret_as_double()
}

///|
/// Closed real interval `[lo, hi]` with outward-rounded operations (`empty`
/// represented by `lo > hi`).
#derive(Eq)
pub(all) struct Iv {
  lo : Double
  hi : Double
}

///|
pub let empty : Iv = { lo: 1.0 / 0.0, hi: -1.0 / 0.0, }

///|
pub let entire : Iv = { lo: -1.0 / 0.0, hi: 1.0 / 0.0, }

///|
pub fn Iv::new(lo : Double, hi : Double) -> Iv {
  if lo.is_nan() || hi.is_nan() || lo > hi {
    empty
  } else {
    { lo, hi, }
  }
}

///|
pub fn Iv::point(x : Double) -> Iv {
  Iv::new(x, x)
}

///|
pub fn Iv::is_empty(self : Iv) -> Bool {
  self.lo > self.hi
}

///|
pub fn Iv::contains(self : Iv, x : Double) -> Bool {
  !self.is_empty() && x >= self.lo && x <= self.hi
}

///|
pub fn Iv::mid(self : Iv) -> Double {
  if self.is_empty() {
    0.0 / 0.0
  } else {
    0.5 * (self.lo + self.hi)
  }
}

///|
pub fn Iv::wid(self : Iv) -> Double {
  if self.is_empty() {
    0.0
  } else {
    next_up(self.hi - self.lo)
  }
}

///|
pub fn Iv::rad(self : Iv) -> Double {
  0.5 * self.wid()
}

///|
pub fn Iv::hull(self : Iv, other : Iv) -> Iv {
  if self.is_empty() {
    return other
  }
  if other.is_empty() {
    return self
  }
  {
    lo: if self.lo < other.lo {
      self.lo
    } else {
      other.lo
    },
    hi: if self.hi > other.hi {
      self.hi
    } else {
      other.hi
    },
  }
}

///|
pub fn Iv::meet(self : Iv, other : Iv) -> Iv {
  if self.is_empty() || other.is_empty() {
    return empty
  }
  let lo = if self.lo > other.lo { self.lo } else { other.lo }
  let hi = if self.hi < other.hi { self.hi } else { other.hi }
  Iv::new(lo, hi)
}

///|
pub fn Iv::add(self : Iv, other : Iv) -> Iv {
  if self.is_empty() || other.is_empty() {
    return empty
  }
  { lo: next_down(self.lo + other.lo), hi: next_up(self.hi + other.hi), }
}

///|
pub fn Iv::sub(self : Iv, other : Iv) -> Iv {
  if self.is_empty() || other.is_empty() {
    return empty
  }
  { lo: next_down(self.lo - other.hi), hi: next_up(self.hi - other.lo), }
}

///|
pub fn Iv::neg(self : Iv) -> Iv {
  if self.is_empty() {
    empty
  } else {
    { lo: -self.hi, hi: -self.lo, }
  }
}

///|
pub fn Iv::mul(self : Iv, other : Iv) -> Iv {
  if self.is_empty() || other.is_empty() {
    return empty
  }
  let p1 = self.lo * other.lo
  let p2 = self.lo * other.hi
  let p3 = self.hi * other.lo
  let p4 = self.hi * other.hi
  let mut mn = p1
  let mut mx = p1
  for p in [p2, p3, p4] {
    if p < mn {
      mn = p
    }
    if p > mx {
      mx = p
    }
  }
  { lo: next_down(mn), hi: next_up(mx), }
}

///|
pub fn Iv::div(self : Iv, other : Iv) -> Iv {
  if self.is_empty() || other.is_empty() {
    return empty
  }
  if other.lo <= 0.0 && other.hi >= 0.0 {
    if other.lo == 0.0 && other.hi == 0.0 {
      return empty
    }
    return entire
  }
  self.mul({ lo: next_down(1.0 / other.hi), hi: next_up(1.0 / other.lo), })
}

///|
pub fn Iv::abs(self : Iv) -> Iv {
  if self.is_empty() {
    return empty
  }
  if self.lo >= 0.0 {
    return self
  }
  if self.hi <= 0.0 {
    return self.neg()
  }
  let a = -self.lo
  { lo: 0.0, hi: if a > self.hi { a } else { self.hi }, }
}

///|
pub fn Iv::sqrt(self : Iv) -> Iv {
  let valid = self.meet({ lo: 0.0, hi: 1.0 / 0.0, })
  if valid.is_empty() {
    return empty
  }
  {
    lo: if valid.lo == 0.0 {
      0.0
    } else {
      next_down(valid.lo.sqrt())
    },
    hi: next_up(valid.hi.sqrt()),
  }
}

///|
pub fn Iv::exp(self : Iv) -> Iv {
  if self.is_empty() {
    return empty
  }
  { lo: next_down(@math.exp(self.lo)), hi: next_up(@math.exp(self.hi)), }
}

///|
pub fn Iv::ln(self : Iv) -> Iv {
  let valid = self.meet({ lo: 5.0e-324, hi: 1.0 / 0.0, })
  if valid.is_empty() {
    return empty
  }
  { lo: next_down(@math.ln(valid.lo)), hi: next_up(@math.ln(valid.hi)), }
}

///|
/// Outward-rounded interval enclosure of `exp(x) - 1`.
pub fn Iv::expm1(self : Iv) -> Iv {
  if self.is_empty() {
    return empty
  }
  {
    lo: next_down(@moonnum.expm1_f64(self.lo)),
    hi: next_up(@moonnum.expm1_f64(self.hi)),
  }
}

///|
/// Outward-rounded interval enclosure of `ln(1 + x)` over `x > -1`.
pub fn Iv::log1p(self : Iv) -> Iv {
  let valid = self.meet({ lo: next_up(-1.0), hi: 1.0 / 0.0, })
  if valid.is_empty() {
    return empty
  }
  {
    lo: next_down(@moonnum.log1p_f64(valid.lo)),
    hi: next_up(@moonnum.log1p_f64(valid.hi)),
  }
}

///|
pub fn Iv::sin(self : Iv) -> Iv {
  if self.is_empty() {
    return empty
  }
  if self.hi - self.lo >= 6.283185307179586 {
    return { lo: -1.0, hi: 1.0, }
  }
  let s1 = @math.sin(self.lo)
  let s2 = @math.sin(self.hi)
  let mut lo = if s1 < s2 { s1 } else { s2 }
  let mut hi = if s1 > s2 { s1 } else { s2 }
  // Check interior extrema at pi/2 + 2kpi and 3pi/2 + 2kpi
  let two_pi = 6.283185307179586
  let half_pi = 1.5707963267948966
  let k_max = ((self.hi - half_pi) / two_pi).floor()
  if half_pi + k_max * two_pi >= self.lo {
    hi = 1.0
  }
  let k_min = ((self.hi + half_pi) / two_pi).floor()
  if -half_pi + k_min * two_pi >= self.lo {
    lo = -1.0
  }
  {
    lo: if lo <= -1.0 {
      -1.0
    } else {
      next_down(lo)
    },
    hi: if hi >= 1.0 {
      1.0
    } else {
      next_up(hi)
    },
  }
}

///|
pub fn Iv::cos(self : Iv) -> Iv {
  self.add(Iv::point(1.5707963267948966)).sin()
}

///|
pub impl Add for Iv with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for Iv with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl Mul for Iv with fn mul(self, other) {
  self.mul(other)
}

///|
pub impl Div for Iv with fn div(self, other) {
  self.div(other)
}

///|
pub impl Neg for Iv with fn neg(self) {
  self.neg()
}

///|
/// IEEE 1788 decoration tag.
#derive(Eq, Compare)
pub(all) enum Deco {
  Ill
  Trv
  Def
  Dac
  Com
}

///|
fn min_deco(a : Deco, b : Deco) -> Deco {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// Decorated interval tracking continuity and domain validity.
#derive(Eq)
pub(all) struct DecIv {
  iv : Iv
  deco : Deco
}

///|
pub fn DecIv::new(iv : Iv, deco~ : Deco = Com) -> DecIv {
  if iv.is_empty() {
    { iv: empty, deco: Trv, }
  } else {
    { iv, deco, }
  }
}

///|
pub fn DecIv::add(self : DecIv, other : DecIv) -> DecIv {
  DecIv::new(self.iv + other.iv, deco=min_deco(self.deco, other.deco))
}

///|
pub fn DecIv::div(self : DecIv, other : DecIv) -> DecIv {
  if other.iv.contains(0.0) {
    return { iv: self.iv / other.iv, deco: Trv, }
  }
  DecIv::new(self.iv / other.iv, deco=min_deco(self.deco, other.deco))
}

///|
pub fn DecIv::sqrt(self : DecIv) -> DecIv {
  if self.iv.lo < 0.0 {
    return { iv: self.iv.sqrt(), deco: Trv, }
  }
  DecIv::new(self.iv.sqrt(), deco=self.deco)
}

///|
/// Arbitrary-precision midpoint-radius ball `mid +/- rad`.
#derive(Eq)
pub(all) struct Ball {
  mid : @moonnum.BigFloat
  rad : @moonnum.BigFloat
}

///|
pub fn Ball::new(
  mid : @moonnum.BigFloat,
  rad~ : @moonnum.BigFloat = @moonnum.BigFloat::zero(),
) -> Ball {
  { mid, rad: rad.abs(), }
}

///|
pub fn Ball::add(
  self : Ball,
  other : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  let mid = ctx.add(self.mid, other.mid)
  let ulp = @moonnum.BigFloat::of_double(1.0e-15)
  let rad = ctx.add(ctx.add(self.rad, other.rad), ctx.mul(mid.abs(), ulp))
  { mid, rad, }
}

///|
pub fn Ball::mul(
  self : Ball,
  other : Ball,
  ctx~ : @moonnum.Context = @moonnum.context_default,
) -> Ball {
  let mid = ctx.mul(self.mid, other.mid)
  let r1 = ctx.mul(self.mid.abs(), other.rad)
  let r2 = ctx.mul(other.mid.abs(), self.rad)
  let r3 = ctx.mul(self.rad, other.rad)
  let rad = ctx.add(ctx.add(r1, r2), r3)
  { mid, rad, }
}

///|
pub fn Ball::contains(self : Ball, x : @moonnum.BigFloat) -> Bool {
  (x - self.mid).abs() <= self.rad
}
