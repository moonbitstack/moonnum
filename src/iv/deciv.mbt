// IEEE 1788.1 decorated intervals (`DecIv`, `Deco`) and ICP reverse contractors.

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
fn is_bounded(iv : Iv) -> Bool {
  !iv.is_empty() && !iv.lo.is_inf() && !iv.hi.is_inf()
}

///|
fn cap_deco(iv : Iv, d : Deco) -> Deco {
  if iv.is_empty() {
    Trv
  } else if !is_bounded(iv) && d == Com {
    Dac
  } else {
    d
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
    { iv, deco: cap_deco(iv, deco), }
  }
}

///|
pub fn DecIv::point(x : Double) -> DecIv {
  DecIv::new(Iv::point(x))
}

///|
pub fn DecIv::is_empty(self : DecIv) -> Bool {
  self.iv.is_empty()
}

///|
pub fn DecIv::contains(self : DecIv, x : Double) -> Bool {
  self.iv.contains(x)
}

///|
pub fn DecIv::hull(self : DecIv, other : DecIv) -> DecIv {
  let iv = self.iv.hull(other.iv)
  DecIv::new(iv, deco=min_deco(self.deco, other.deco))
}

///|
pub fn DecIv::meet(self : DecIv, other : DecIv) -> DecIv {
  // Set intersection is not continuous at boundaries -> decoration drops to Trv.
  { iv: self.iv.meet(other.iv), deco: Trv, }
}

///|
pub fn DecIv::add(self : DecIv, other : DecIv) -> DecIv {
  DecIv::new(self.iv + other.iv, deco=min_deco(self.deco, other.deco))
}

///|
pub fn DecIv::sub(self : DecIv, other : DecIv) -> DecIv {
  DecIv::new(self.iv - other.iv, deco=min_deco(self.deco, other.deco))
}

///|
pub fn DecIv::neg(self : DecIv) -> DecIv {
  DecIv::new(-self.iv, deco=self.deco)
}

///|
pub fn DecIv::mul(self : DecIv, other : DecIv) -> DecIv {
  DecIv::new(self.iv * other.iv, deco=min_deco(self.deco, other.deco))
}

///|
pub fn DecIv::sqr(self : DecIv) -> DecIv {
  DecIv::new(self.iv.sqr(), deco=self.deco)
}

///|
pub fn DecIv::div(self : DecIv, other : DecIv) -> DecIv {
  if other.iv.contains(0.0) {
    return { iv: self.iv / other.iv, deco: Trv, }
  }
  DecIv::new(self.iv / other.iv, deco=min_deco(self.deco, other.deco))
}

///|
pub fn DecIv::abs(self : DecIv) -> DecIv {
  DecIv::new(self.iv.abs(), deco=self.deco)
}

///|
pub fn DecIv::sqrt(self : DecIv) -> DecIv {
  if self.iv.lo < 0.0 {
    return { iv: self.iv.sqrt(), deco: Trv, }
  }
  DecIv::new(self.iv.sqrt(), deco=self.deco)
}

///|
pub fn DecIv::exp(self : DecIv) -> DecIv {
  DecIv::new(self.iv.exp(), deco=self.deco)
}

///|
pub fn DecIv::expm1(self : DecIv) -> DecIv {
  DecIv::new(self.iv.expm1(), deco=self.deco)
}

///|
pub fn DecIv::ln(self : DecIv) -> DecIv {
  if self.iv.lo <= 0.0 {
    return { iv: self.iv.ln(), deco: Trv, }
  }
  DecIv::new(self.iv.ln(), deco=self.deco)
}

///|
pub fn DecIv::log1p(self : DecIv) -> DecIv {
  if self.iv.lo <= -1.0 {
    return { iv: self.iv.log1p(), deco: Trv, }
  }
  DecIv::new(self.iv.log1p(), deco=self.deco)
}

///|
pub fn DecIv::sin(self : DecIv) -> DecIv {
  DecIv::new(self.iv.sin(), deco=self.deco)
}

///|
pub fn DecIv::cos(self : DecIv) -> DecIv {
  DecIv::new(self.iv.cos(), deco=self.deco)
}

///|
pub impl Add for DecIv with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for DecIv with fn sub(self, other) {
  self.sub(other)
}

///|
pub impl Mul for DecIv with fn mul(self, other) {
  self.mul(other)
}

///|
pub impl Div for DecIv with fn div(self, other) {
  self.div(other)
}

///|
pub impl Neg for DecIv with fn neg(self) {
  self.neg()
}

///|
/// IEEE 1788.1 ICP reverse contractor for `x + y = z`.
pub fn rev_add(z : Iv, x : Iv, y : Iv) -> (Iv, Iv) {
  if z.is_empty() || x.is_empty() || y.is_empty() {
    return (empty, empty)
  }
  let nx = x.meet(z - y)
  let ny = y.meet(z - nx)
  if nx.is_empty() || ny.is_empty() {
    (empty, empty)
  } else {
    (nx, ny)
  }
}

///|
/// IEEE 1788.1 ICP reverse contractor for `x - y = z`.
pub fn rev_sub(z : Iv, x : Iv, y : Iv) -> (Iv, Iv) {
  if z.is_empty() || x.is_empty() || y.is_empty() {
    return (empty, empty)
  }
  let nx = x.meet(z + y)
  let ny = y.meet(nx - z)
  if nx.is_empty() || ny.is_empty() {
    (empty, empty)
  } else {
    (nx, ny)
  }
}

///|
/// Extended interval quotient contractor: tight hull of `{ x in x0 : exists y in y0, x*y in z }`.
fn mul_rev_one(z : Iv, x0 : Iv, y0 : Iv) -> Iv {
  if z.is_empty() || x0.is_empty() || y0.is_empty() {
    return empty
  }
  if y0.contains(0.0) {
    if z.contains(0.0) {
      return x0
    }
    let y_neg = y0.meet({ lo: -1.0 / 0.0, hi: next_down(0.0), })
    let y_pos = y0.meet({ lo: next_up(0.0), hi: 1.0 / 0.0, })
    let left = if y_neg.is_empty() { empty } else { x0.meet(z / y_neg) }
    let right = if y_pos.is_empty() { empty } else { x0.meet(z / y_pos) }
    return left.hull(right)
  }
  x0.meet(z / y0)
}

///|
/// IEEE 1788.1 ICP reverse contractor for `x * y = z`.
pub fn rev_mul(z : Iv, x : Iv, y : Iv) -> (Iv, Iv) {
  let nx = mul_rev_one(z, x, y)
  let ny = mul_rev_one(z, y, nx)
  if nx.is_empty() || ny.is_empty() {
    (empty, empty)
  } else {
    (nx, ny)
  }
}

///|
/// IEEE 1788.1 ICP reverse contractor for `x^2 = z`.
pub fn rev_sqr(z : Iv, x : Iv) -> Iv {
  if z.is_empty() || x.is_empty() {
    return empty
  }
  let pos = z.meet({ lo: 0.0, hi: 1.0 / 0.0, })
  if pos.is_empty() {
    return empty
  }
  let r = pos.sqrt()
  x.meet(-r).hull(x.meet(r))
}

///|
/// IEEE 1788.1 ICP reverse contractor for `exp(x) = z`.
pub fn rev_exp(z : Iv, x : Iv) -> Iv {
  if z.is_empty() || x.is_empty() {
    return empty
  }
  let lz = z.ln()
  if lz.is_empty() {
    empty
  } else {
    x.meet(lz)
  }
}

///|
/// IEEE 1788.1 ICP reverse contractor for `|x| = z`.
pub fn rev_abs(z : Iv, x : Iv) -> Iv {
  if z.is_empty() || x.is_empty() {
    return empty
  }
  let pos = z.meet({ lo: 0.0, hi: 1.0 / 0.0, })
  if pos.is_empty() {
    return empty
  }
  x.meet(-pos).hull(x.meet(pos))
}

///|
pub fn DecIv::rev_add(z : DecIv, x : DecIv, y : DecIv) -> (DecIv, DecIv) {
  let (nx, ny) = rev_add(z.iv, x.iv, y.iv)
  ({ iv: nx, deco: Trv, }, { iv: ny, deco: Trv, })
}

///|
pub fn DecIv::rev_sub(z : DecIv, x : DecIv, y : DecIv) -> (DecIv, DecIv) {
  let (nx, ny) = rev_sub(z.iv, x.iv, y.iv)
  ({ iv: nx, deco: Trv, }, { iv: ny, deco: Trv, })
}

///|
pub fn DecIv::rev_mul(z : DecIv, x : DecIv, y : DecIv) -> (DecIv, DecIv) {
  let (nx, ny) = rev_mul(z.iv, x.iv, y.iv)
  ({ iv: nx, deco: Trv, }, { iv: ny, deco: Trv, })
}

///|
pub fn DecIv::rev_sqr(z : DecIv, x : DecIv) -> DecIv {
  { iv: rev_sqr(z.iv, x.iv), deco: Trv, }
}

///|
pub fn DecIv::rev_exp(z : DecIv, x : DecIv) -> DecIv {
  { iv: rev_exp(z.iv, x.iv), deco: Trv, }
}

///|
pub fn DecIv::rev_abs(z : DecIv, x : DecIv) -> DecIv {
  { iv: rev_abs(z.iv, x.iv), deco: Trv, }
}
