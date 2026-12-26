// Complex numbers with C11 Annex G / CPython signed-zero & Kahan branch-cut `cmath`.

///|
/// A complex number: `z.re + z.im * j`.
///
/// Adds, subtracts, multiplies, negates and compares with `==`; division is
/// `Complex::divide` because it can refuse a zero divisor.
pub(all) struct Complex {
  re : Double
  im : Double
}

///|
/// `Complex(re, im)`.
pub fn Complex::new(re : Double, im : Double) -> Complex {
  { re, im, }
}

///|
/// The imaginary unit.
pub fn Complex::j() -> Complex {
  { re: 0.0, im: 1.0, }
}

///|
fn sign_of(x : Double) -> Double {
  if x.reinterpret_as_uint64() >> 63 == 1UL {
    -1.0
  } else {
    1.0
  }
}

///|
fn copysign_f64(mag : Double, sgn : Double) -> Double {
  let m = mag.reinterpret_as_uint64() & 0x7FFF_FFFF_FFFF_FFFFUL
  let s = sgn.reinterpret_as_uint64() & 0x8000_0000_0000_0000UL
  (m | s).reinterpret_as_double()
}

///|
fn box(x : Double) -> Double {
  if x.is_inf() {
    sign_of(x)
  } else if x.is_nan() {
    sign_of(x) * 0.0
  } else {
    x
  }
}

///|
fn is_finite_num(x : Double) -> Bool {
  !x.is_nan() && !x.is_inf()
}

///|
fn mul_complex(z : Complex, w : Complex) -> Complex {
  let a = z.re
  let b = z.im
  let mut c = w.re
  let mut d = w.im
  let ac = a * c
  let bd = b * d
  let ad = a * d
  let bc = b * c
  let mut re = ac - bd
  let mut im = ad + bc
  if re.is_nan() && im.is_nan() {
    let mut recalc = false
    let mut a2 = a
    let mut b2 = b
    if a.is_inf() || b.is_inf() {
      a2 = box(a)
      b2 = box(b)
      c = box(c)
      d = box(d)
      recalc = true
    }
    if c.is_inf() || d.is_inf() {
      c = box(c)
      d = box(d)
      a2 = box(a2)
      b2 = box(b2)
      recalc = true
    }
    if !recalc && (ac.is_inf() || bd.is_inf() || ad.is_inf() || bc.is_inf()) {
      a2 = box(a2)
      b2 = box(b2)
      c = box(c)
      d = box(d)
      recalc = true
    }
    if recalc {
      re = @double.infinity * (a2 * c - b2 * d)
      im = @double.infinity * (a2 * d + b2 * c)
    }
  }
  { re, im, }
}

///|
fn divide_complex(z : Complex, w : Complex) -> Complex raise Refused {
  if w.re == 0.0 && w.im == 0.0 {
    raise ZeroDivision
  }
  let a = z.re
  let b = z.im
  let c = w.re
  let d = w.im
  let abs_c = c.abs()
  let abs_d = d.abs()
  let mut re = 0.0
  let mut im = 0.0
  if abs_c >= abs_d {
    let ratio = d / c
    let denom = c + d * ratio
    re = (a + b * ratio) / denom
    im = (b - a * ratio) / denom
  } else {
    let ratio = c / d
    let denom = c * ratio + d
    re = (a * ratio + b) / denom
    im = (b * ratio - a) / denom
  }
  if re.is_nan() && im.is_nan() {
    if (a.is_inf() || b.is_inf()) && is_finite_num(c) && is_finite_num(d) {
      let x = box(a)
      let y = box(b)
      re = @double.infinity * (x * c + y * d)
      im = @double.infinity * (y * c - x * d)
    } else if (abs_c.is_inf() || abs_d.is_inf()) &&
      is_finite_num(a) &&
      is_finite_num(b) {
      let x = box(c)
      let y = box(d)
      re = 0.0 * (a * x + b * y)
      im = 0.0 * (a * y - b * x)
    }
  }
  { re, im, }
}

///|
/// `self / other`.
///
/// A function rather than an operator, for the same reason as
/// `Fraction::divide`: division by zero has to be reported, and `Div` cannot.
pub fn Complex::divide(
  self : Complex,
  other : Complex,
) -> Complex raise Refused {
  divide_complex(self, other)
}
