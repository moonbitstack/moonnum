// Core operator, ordering, default, and formatting trait impls for `U128`/`I128`/`U256`/`I256`.

///|
pub impl Compare for U128 with fn compare(self, other) {
  let c = self.hi.compare(other.hi)
  if c != 0 {
    c
  } else {
    self.lo.compare(other.lo)
  }
}

///|
pub impl Default for U128 with fn default() {
  U128::zero()
}

///|
pub impl Add for U128 with fn add(self, other) {
  self.wrapping_add(other)
}

///|
pub impl Sub for U128 with fn sub(self, other) {
  self.wrapping_sub(other)
}

///|
pub impl Mul for U128 with fn mul(self, other) {
  self.wrapping_mul(other)
}

///|
pub impl BitAnd for U128 with fn land(self, other) {
  self.bit_and(other)
}

///|
pub impl BitOr for U128 with fn lor(self, other) {
  self.bit_or(other)
}

///|
pub impl BitXOr for U128 with fn lxor(self, other) {
  self.bit_xor(other)
}

///|
pub impl Shl for U128 with fn shl(self, n) {
  self.shl(n)
}

///|
pub impl Shr for U128 with fn shr(self, n) {
  self.shr(n)
}

///|
pub impl Show for U128 with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub impl Compare for I128 with fn compare(self, other) {
  let c = self.hi
    .reinterpret_as_int64()
    .compare(other.hi.reinterpret_as_int64())
  if c != 0 {
    c
  } else {
    self.lo.compare(other.lo)
  }
}

///|
pub impl Default for I128 with fn default() {
  I128::zero()
}

///|
pub impl Add for I128 with fn add(self, other) {
  self.wrapping_add(other)
}

///|
pub impl Sub for I128 with fn sub(self, other) {
  self.wrapping_sub(other)
}

///|
pub impl Mul for I128 with fn mul(self, other) {
  self.wrapping_mul(other)
}

///|
pub impl Neg for I128 with fn neg(self) {
  self.wrapping_neg()
}

///|
pub impl BitAnd for I128 with fn land(self, other) {
  self.bit_and(other)
}

///|
pub impl BitOr for I128 with fn lor(self, other) {
  self.bit_or(other)
}

///|
pub impl BitXOr for I128 with fn lxor(self, other) {
  self.bit_xor(other)
}

///|
pub impl Shl for I128 with fn shl(self, n) {
  self.shl(n)
}

///|
pub impl Shr for I128 with fn shr(self, n) {
  self.shr(n)
}

///|
pub impl Show for I128 with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub impl Compare for U256 with fn compare(self, other) {
  let c3 = self.w3.compare(other.w3)
  if c3 != 0 {
    return c3
  }
  let c2 = self.w2.compare(other.w2)
  if c2 != 0 {
    return c2
  }
  let c1 = self.w1.compare(other.w1)
  if c1 != 0 {
    c1
  } else {
    self.w0.compare(other.w0)
  }
}

///|
pub impl Default for U256 with fn default() {
  U256::zero()
}

///|
pub impl Add for U256 with fn add(self, other) {
  self.wrapping_add(other)
}

///|
pub impl Sub for U256 with fn sub(self, other) {
  self.wrapping_sub(other)
}

///|
pub impl Mul for U256 with fn mul(self, other) {
  self.wrapping_mul(other)
}

///|
pub impl BitAnd for U256 with fn land(self, other) {
  self.bit_and(other)
}

///|
pub impl BitOr for U256 with fn lor(self, other) {
  self.bit_or(other)
}

///|
pub impl BitXOr for U256 with fn lxor(self, other) {
  self.bit_xor(other)
}

///|
pub impl Shl for U256 with fn shl(self, n) {
  self.shl(n)
}

///|
pub impl Shr for U256 with fn shr(self, n) {
  self.shr(n)
}

///|
pub impl Show for U256 with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub impl Compare for I256 with fn compare(self, other) {
  let c3 = self.w3
    .reinterpret_as_int64()
    .compare(other.w3.reinterpret_as_int64())
  if c3 != 0 {
    return c3
  }
  let c2 = self.w2.compare(other.w2)
  if c2 != 0 {
    return c2
  }
  let c1 = self.w1.compare(other.w1)
  if c1 != 0 {
    c1
  } else {
    self.w0.compare(other.w0)
  }
}

///|
pub impl Default for I256 with fn default() {
  I256::zero()
}

///|
pub impl Add for I256 with fn add(self, other) {
  self.wrapping_add(other)
}

///|
pub impl Sub for I256 with fn sub(self, other) {
  self.wrapping_sub(other)
}

///|
pub impl Mul for I256 with fn mul(self, other) {
  self.wrapping_mul(other)
}

///|
pub impl Neg for I256 with fn neg(self) {
  self.wrapping_neg()
}

///|
pub impl BitAnd for I256 with fn land(self, other) {
  self.bit_and(other)
}

///|
pub impl BitOr for I256 with fn lor(self, other) {
  self.bit_or(other)
}

///|
pub impl BitXOr for I256 with fn lxor(self, other) {
  self.bit_xor(other)
}

///|
pub impl Shl for I256 with fn shl(self, n) {
  self.shl(n)
}

///|
pub impl Shr for I256 with fn shr(self, n) {
  self.shr(n)
}

///|
pub impl Show for I256 with fn output(self, logger) {
  logger.write_string(self.to_string())
}
