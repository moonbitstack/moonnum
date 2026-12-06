// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// The engine behind `docs/playground.html`: four functions, each one a call into
// the library and a string back. The page formats nothing of its own — a number
// on that page is a number this package computed.
//
// It is built for the browser only, from the docs workflow, into `docs/engine/`.

///|
/// The digits of `numerator / denominator` after the point, exactly rounded.
#export_name("expand")
pub fn expand(numerator : Int32, denominator : Int32, places : Int32) -> String {
  if denominator == 0 {
    return "a fraction needs a denominator that is not zero"
  }
  let count = if places < 0 { 0 } else if places > 2000 { 2000 } else { places }
  let value = @moonnum.Fraction::new(
    @bigint.BigInt::from_int(numerator),
    @bigint.BigInt::from_int(denominator),
  ) catch {
    (err : @moonnum.Refused) => return err.to_string()
  }
  let spec = "." + count.to_string() + "f"
  @moonnum.format(@moonnum.Number::Fraction(value), spec) catch {
    (err : @moonnum.Refused) => err.to_string()
  }
}

///|
/// Pi, to the number of places asked for, computed at a width that holds them.
#export_name("pi")
pub fn pi(places : Int32) -> String {
  let count = if places < 1 { 1 } else if places > 2000 { 2000 } else { places }
  let bits = count * 3322 / 1000 + 64
  @moonnum.BigFloat::pi(context=@moonnum.Context::new(bits)).to_decimal(count)
}

///|
/// `text` under the format specification `spec`, or the reason it was refused.
#export_name("format")
pub fn format(text : String, spec : String) -> String {
  let value = @moonnum.parse(text) catch {
    (err : @moonnum.Refused) => return err.to_string()
  }
  @moonnum.format(value, spec) catch {
    (err : @moonnum.Refused) => err.to_string()
  }
}

///|
/// What a double is: the shortest text that reads back, its exact value, and its
/// bits written as a hexadecimal float.
#export_name("dissect")
pub fn dissect(text : String) -> String {
  let value = @moonnum.parse_float(text) catch {
    (err : @moonnum.Refused) => return err.to_string()
  }
  let (numerator, denominator) = @moonnum.as_integer_ratio(value) catch {
    (err : @moonnum.Refused) => return err.to_string()
  }
  let whole = if @moonnum.is_integer(value) { "yes" } else { "no" }
  let out = StringBuilder()
  out.write_string("shortest text   " + @moonnum.repr_float(value) + "\n")
  out.write_string(
    "exact value     " +
    numerator.to_string() +
    " / " +
    denominator.to_string() +
    "\n",
  )
  out.write_string("hexadecimal     " + @moonnum.float_hex(value) + "\n")
  out.write_string("whole number    " + whole)
  out.to_string()
}

///|
/// Convert a decimal/float string into F16, Bf16, F8E4M3, F128 and wide 128-bit integers.
#export_name("inspect_subtypes")
pub fn inspect_subtypes(text : String) -> String {
  let d = @moonnum.parse_float(text) catch {
    (err : @moonnum.Refused) => return err.to_string()
  }
  let f16 = @fp.F16::of_f64(d)
  let bf16 = @fp.Bf16::of_f32(Float::from_double(d))
  let f8 = @fp.F8E4M3::of_f64(d)
  let f128 = @fp.F128::of_f64(d)
  let n = @moonnum.round_big(d) catch {
    (err : @moonnum.Refused) => return err.to_string()
  }
  let u128 = @wide.U128::of_bigint_out(n)
  let out = StringBuilder()
  out.write_string("F16             " + f16.to_f64().to_string() + "\n")
  out.write_string("Bf16            " + bf16.to_f64().to_string() + "\n")
  out.write_string("F8E4M3          " + f8.to_f64().to_string() + "\n")
  out.write_string("F128            " + f128.to_string() + "\n")
  out.write_string(
    "U128(round)     " +
    u128.val.to_string() +
    " (exact=" +
    u128.flags.is_exact().to_string() +
    ")",
  )
  out.to_string()
}

///|
/// Evaluate Dec addition, interval product, and modular inverse from string inputs.
#export_name("eval_subpackages")
pub fn eval_subpackages(
  a_text : String,
  b_text : String,
  mod_p : Int32,
) -> String {
  let da = @dec.Dec::parse(a_text) catch {
    (err : @moonnum.Refused) => return err.to_string()
  }
  let db = @dec.Dec::parse(b_text) catch {
    (err : @moonnum.Refused) => return err.to_string()
  }
  let fa = @moonnum.parse_float(a_text) catch { _ => 0.0 }
  let fb = @moonnum.parse_float(b_text) catch { _ => 0.0 }
  let lo = if fa < fb { fa } else { fb }
  let hi = if fa > fb { fa } else { fb }
  let iv = @iv.Iv::new(lo, hi)
  let sq = iv.mul(iv)
  let p = @bigint.BigInt::from_int(if mod_p <= 1 { 7 } else { mod_p })
  let m = @alg.Mod::new(@bigint.BigInt::from_int(3), p) catch {
    (err : @moonnum.Refused) => return err.to_string()
  }
  let inv = m.inv() catch {
    (err : @moonnum.Refused) => return "mod inv refused: " + err.to_string()
  }
  let out = StringBuilder()
  out.write_string("Dec(a + b)      " + (da + db).to_string() + "\n")
  out.write_string(
    "Iv([a,b]^2)     [" + sq.lo.to_string() + ", " + sq.hi.to_string() + "]\n",
  )
  out.write_string("Mod(3, " + p.to_string() + ")^-1   " + inv.val.to_string())
  out.to_string()
}
