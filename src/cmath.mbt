// Full Kahan `-0.0` branch-cut `cmath` suite on `Complex`.

///|
/// `cmath.phase(z)`: argument in `[-pi, pi]` honoring `-0.0` branch cuts.
pub fn Complex::phase(self : Complex) -> Double {
  if self.re.is_nan() || self.im.is_nan() {
    return @double.not_a_number
  }
  if self.im == 0.0 {
    if sign_of(self.re) < 0.0 {
      return copysign_f64(@math.PI, self.im)
    }
    return copysign_f64(0.0, self.im)
  }
  @math.atan2(self.im, self.re)
}

///|
/// `cmath.polar(z)`: `(abs(z), phase(z))`.
pub fn Complex::polar(self : Complex) -> (Double, Double) {
  (self.abs(), self.phase())
}

///|
/// `cmath.rect(r, phi)`: polar coordinates `(r, phi)` to rectangular `Complex`.
pub fn Complex::rect(r : Double, phi : Double) -> Complex {
  if r == 0.0 && (phi.is_nan() || phi.is_inf()) {
    return { re: r, im: 0.0, }
  }
  if r.is_inf() && phi == 0.0 {
    return { re: r, im: phi, }
  }
  if r.is_inf() && (phi.is_nan() || phi.is_inf()) {
    return { re: @double.infinity, im: @double.not_a_number, }
  }
  { re: r * @math.cos(phi), im: r * @math.sin(phi), }
}

///|
/// `cmath.exp(z)`: complex exponential honoring signed zeros and infinities.
pub fn Complex::exp(self : Complex) -> Complex {
  if !is_finite_num(self.re) || !is_finite_num(self.im) {
    if self.re == -@double.infinity && is_finite_num(self.im) {
      return {
        re: copysign_f64(0.0, @math.cos(self.im)),
        im: copysign_f64(0.0, @math.sin(self.im)),
      }
    }
    if self.re == @double.infinity && self.im == 0.0 {
      return { re: @double.infinity, im: self.im, }
    }
    if self.re == @double.infinity && is_finite_num(self.im) {
      return {
        re: @double.infinity * @math.cos(self.im),
        im: @double.infinity * @math.sin(self.im),
      }
    }
    return { re: @double.not_a_number, im: @double.not_a_number, }
  }
  if self.im == 0.0 {
    return { re: @math.exp(self.re), im: self.im, }
  }
  let l = @math.exp(self.re)
  { re: l * @math.cos(self.im), im: l * @math.sin(self.im), }
}

///|
/// `cmath.log(z)`: principal natural logarithm honoring `-0.0` along the negative real axis.
pub fn Complex::ln(self : Complex) -> Complex {
  if self.re.is_nan() || self.im.is_nan() {
    if self.re.is_inf() || self.im.is_inf() {
      return { re: @double.infinity, im: @double.not_a_number, }
    }
    return { re: @double.not_a_number, im: @double.not_a_number, }
  }
  let ax = self.re.abs()
  let ay = self.im.abs()
  if ax.is_inf() || ay.is_inf() {
    return { re: @double.infinity, im: self.phase(), }
  }
  let (hi, lo) = if ax >= ay { (ax, ay) } else { (ay, ax) }
  if hi == 0.0 {
    return { re: -@double.infinity, im: self.phase(), }
  }
  let re = if hi > 0.5 && hi < 2.0 {
    0.5 * log1p_f64((hi - 1.0) * (hi + 1.0) + lo * lo)
  } else {
    let r = lo / hi
    @math.ln(hi) + 0.5 * log1p_f64(r * r)
  }
  { re, im: self.phase(), }
}

///|
/// `cmath.log10(z)`: base-10 complex logarithm.
pub fn Complex::log10(self : Complex) -> Complex {
  let l = self.ln()
  let inv = 1.0 / 2.302585092994046
  { re: l.re * inv, im: l.im * inv, }
}

///|
/// `cmath.sqrt(z)`: principal square root honoring Kahan `-0.0` branch cuts.
pub fn Complex::sqrt(self : Complex) -> Complex {
  if self.im.is_inf() {
    return { re: @double.infinity, im: self.im, }
  }
  if self.re.is_nan() || self.im.is_nan() {
    return { re: @double.not_a_number, im: @double.not_a_number, }
  }
  if self.re.is_inf() {
    if self.re < 0.0 {
      return { re: 0.0, im: copysign_f64(@double.infinity, self.im), }
    }
    return { re: @double.infinity, im: copysign_f64(0.0, self.im), }
  }
  if self.re == 0.0 && self.im == 0.0 {
    return { re: 0.0, im: self.im, }
  }
  let mut ax = self.re.abs()
  let mut ay = self.im.abs()
  let mut unscale = 0
  if ax > 1.0e150 || ay > 1.0e150 {
    ax = ldexp_f64(ax, -200)
    ay = ldexp_f64(ay, -200)
    unscale = 100
  } else if ax < 1.0e-150 && ay < 1.0e-150 {
    ax = ldexp_f64(ax, 200)
    ay = ldexp_f64(ay, 200)
    unscale = -100
  }
  let t = (0.5 * (@math.hypot(ax, ay) + ax)).sqrt()
  let (re0, im0) = if self.re >= 0.0 {
    (
      t,
      if self.im == 0.0 {
        self.im
      } else {
        ay / (2.0 * t) * sign_of(self.im)
      },
    )
  } else {
    (
      if self.im == 0.0 {
        0.0
      } else {
        ay / (2.0 * t)
      },
      copysign_f64(t, self.im),
    )
  }
  if unscale == 0 {
    { re: re0, im: im0, }
  } else {
    { re: ldexp_f64(re0, unscale), im: ldexp_f64(im0, unscale), }
  }
}

///|
/// `cmath.sinh(z)`.
pub fn Complex::sinh(self : Complex) -> Complex {
  if self.re == 0.0 && self.im == 0.0 {
    return self
  }
  if self.im == 0.0 {
    return { re: @math.sinh(self.re), im: self.im, }
  }
  {
    re: @math.sinh(self.re) * @math.cos(self.im),
    im: @math.cosh(self.re) * @math.sin(self.im),
  }
}

///|
/// `cmath.cosh(z)`.
pub fn Complex::cosh(self : Complex) -> Complex {
  if self.im == 0.0 {
    return {
      re: @math.cosh(self.re),
      im: copysign_f64(0.0, self.re) * self.im,
    }
  }
  {
    re: @math.cosh(self.re) * @math.cos(self.im),
    im: @math.sinh(self.re) * @math.sin(self.im),
  }
}

///|
/// `cmath.tanh(z)`.
pub fn Complex::tanh(self : Complex) -> Complex {
  if self.re.abs() > 22.0 {
    let im = if self.im == 0.0 {
      self.im
    } else {
      copysign_f64(0.0, @math.sin(2.0 * self.im))
    }
    return { re: copysign_f64(1.0, self.re), im, }
  }
  let d = @math.cosh(2.0 * self.re) + @math.cos(2.0 * self.im)
  let im = if self.im == 0.0 { self.im } else { @math.sin(2.0 * self.im) / d }
  { re: @math.sinh(2.0 * self.re) / d, im, }
}

///|
/// `cmath.sin(z)` via `-j * sinh(j * z)`.
pub fn Complex::sin(self : Complex) -> Complex {
  let s = Complex::new(-self.im, self.re).sinh()
  { re: s.im, im: -s.re, }
}

///|
/// `cmath.cos(z)` via `cosh(j * z)`.
pub fn Complex::cos(self : Complex) -> Complex {
  Complex::new(-self.im, self.re).cosh()
}

///|
/// `cmath.tan(z)` via `-j * tanh(j * z)`.
pub fn Complex::tan(self : Complex) -> Complex {
  let s = Complex::new(-self.im, self.re).tanh()
  { re: s.im, im: -s.re, }
}

///|
/// `cmath.asinh(z)` honoring Kahan `-0.0` branch cuts.
pub fn Complex::asinh(self : Complex) -> Complex {
  if self.re.abs() > 1.0e150 || self.im.abs() > 1.0e150 {
    let ax = self.re.abs()
    let ay = self.im.abs()
    let (hi, lo) = if ax >= ay { (ax, ay) } else { (ay, ax) }
    let r = lo / hi
    let mag = 0.6931471805599453 + @math.ln(hi) + 0.5 * log1p_f64(r * r)
    return { re: copysign_f64(mag, self.re), im: @math.atan2(self.im, ax), }
  }
  let s1 = Complex::new(1.0 + self.im, -self.re).sqrt()
  let s2 = Complex::new(1.0 - self.im, self.re).sqrt()
  let re = @math.asinh(s1.re * s2.im - s2.re * s1.im)
  let im = @math.atan2(self.im, s1.re * s2.re - s1.im * s2.im)
  { re, im, }
}

///|
/// `cmath.acosh(z)` honoring Kahan `-0.0` branch cuts.
pub fn Complex::acosh(self : Complex) -> Complex {
  if self.re.abs() > 1.0e150 || self.im.abs() > 1.0e150 {
    let ax = self.re.abs()
    let ay = self.im.abs()
    let (hi, lo) = if ax >= ay { (ax, ay) } else { (ay, ax) }
    let r = lo / hi
    return {
      re: 0.6931471805599453 + @math.ln(hi) + 0.5 * log1p_f64(r * r),
      im: self.phase(),
    }
  }
  let s1 = Complex::new(self.re - 1.0, self.im).sqrt()
  let s2 = Complex::new(self.re + 1.0, self.im).sqrt()
  let re = @math.asinh(s1.re * s2.re + s1.im * s2.im)
  let im = 2.0 * @math.atan2(s1.im, s2.re)
  { re, im, }
}

///|
/// `cmath.atanh(z)` honoring Kahan `-0.0` branch cuts.
pub fn Complex::atanh(self : Complex) -> Complex {
  let ax = self.re.abs()
  let ay = self.im.abs()
  if ax == 1.0 && ay == 0.0 {
    return { re: copysign_f64(@double.infinity, self.re), im: self.im, }
  }
  if ax > 1.0e150 || ay > 1.0e150 {
    let im = copysign_f64(@math.PI * 0.5, self.im)
    return { re: copysign_f64(0.0, self.re), im, }
  }
  let denom = (1.0 - ax) * (1.0 - ax) + ay * ay
  let re_mag = 0.25 * log1p_f64(4.0 * ax / denom)
  let im_mag = 0.5 * @math.atan2(2.0 * ay, (1.0 - ax) * (1.0 + ax) - ay * ay)
  { re: copysign_f64(re_mag, self.re), im: copysign_f64(im_mag, self.im), }
}

///|
/// `cmath.asin(z)` via `-j * asinh(j * z)` honoring Kahan `-0.0` branch cuts.
pub fn Complex::asin(self : Complex) -> Complex {
  let s = Complex::new(-self.im, self.re).asinh()
  { re: s.im, im: -s.re, }
}

///|
/// `cmath.acos(z)` honoring Kahan `-0.0` branch cuts.
pub fn Complex::acos(self : Complex) -> Complex {
  let s1 = Complex::new(1.0 - self.re, -self.im).sqrt()
  let s2 = Complex::new(1.0 + self.re, self.im).sqrt()
  let re = 2.0 * @math.atan2(s1.re, s2.re)
  let im = @math.asinh(s2.re * s1.im - s2.im * s1.re)
  { re, im, }
}

///|
/// `cmath.atan(z)` via `-j * atanh(j * z)` honoring Kahan `-0.0` branch cuts.
pub fn Complex::atan(self : Complex) -> Complex {
  let s = Complex::new(-self.im, self.re).atanh()
  { re: s.im, im: -s.re, }
}
