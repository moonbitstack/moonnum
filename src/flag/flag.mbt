// Explicit status flags for checked numeric and interval operations.

///|
/// IEEE 754/1788 status bitmask.
#derive(Eq)
pub(all) struct Flags {
  bits : Int32
}

///|
pub let none : Flags = { bits: 0, }

///|
pub let inexact : Flags = { bits: 1, }

///|
pub let overflow : Flags = { bits: 2, }

///|
pub let underflow : Flags = { bits: 4, }

///|
pub let div_zero : Flags = { bits: 8, }

///|
pub let invalid : Flags = { bits: 16, }

///|
pub let subnormal : Flags = { bits: 32, }

///|
/// True when no flag bit is set.
pub fn Flags::is_exact(self : Flags) -> Bool {
  self.bits == 0
}

///|
/// True when every bit in `flag` is present in `self`.
pub fn Flags::has(self : Flags, flag : Flags) -> Bool {
  (self.bits & flag.bits) == flag.bits
}

///|
/// Combine two status flag sets.
pub fn Flags::merge(self : Flags, other : Flags) -> Flags {
  { bits: self.bits | other.bits, }
}

///|
pub impl Show for Flags with fn output(self, logger) {
  if self.bits == 0 {
    logger.write_string("Flags(exact)")
    return
  }
  let parts : Array[String] = []
  if self.has(inexact) {
    parts.push("inexact")
  }
  if self.has(overflow) {
    parts.push("overflow")
  }
  if self.has(underflow) {
    parts.push("underflow")
  }
  if self.has(div_zero) {
    parts.push("div_zero")
  }
  if self.has(invalid) {
    parts.push("invalid")
  }
  if self.has(subnormal) {
    parts.push("subnormal")
  }
  logger.write_string("Flags(")
  for i = 0; i < parts.length(); i = i + 1 {
    if i > 0 {
      logger.write_string("|")
    }
    logger.write_string(parts[i])
  }
  logger.write_string(")")
}

///|
/// Result value paired with accumulated status flags.
#derive(Eq)
pub(all) struct Out[T] {
  val : T
  flags : Flags
}

///|
/// Wrap an exact value with no flags raised.
pub fn[T] Out::exact(val : T) -> Out[T] {
  { val, flags: none, }
}

///|
/// Wrap a value with explicit status flags.
pub fn[T] Out::with_flags(val : T, flags : Flags) -> Out[T] {
  { val, flags, }
}

///|
/// Map the inner value while preserving flags.
pub fn[T, U] Out::map(self : Out[T], f : (T) -> U) -> Out[U] {
  { val: f(self.val), flags: self.flags, }
}

///|
/// Chain a flagged computation, merging raised flags.
pub fn[T, U] Out::and_then(self : Out[T], f : (T) -> Out[U]) -> Out[U] {
  let next = f(self.val)
  { val: next.val, flags: self.flags.merge(next.flags), }
}
