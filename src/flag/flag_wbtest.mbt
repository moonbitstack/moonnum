///|
test "flags merge and Out chaining" {
  assert_true(none.is_exact())
  let a = Out::with_flags(2, inexact)
  let b = a.and_then(fn(x) { Out::with_flags(x + 3, overflow) })
  assert_eq(b.val, 5)
  assert_true(b.flags.has(inexact))
  assert_true(b.flags.has(overflow))
  assert_true(!b.flags.has(invalid))
  assert_eq(Show::to_string(b.flags), "Flags(inexact|overflow)")
}
