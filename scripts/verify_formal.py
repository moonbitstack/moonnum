#!/usr/bin/env python3
"""Formal Z3 verification of moonnum 0.4.1 algebraic & numerical invariants."""

from z3 import And, If, Int, Or, Real, Solver, Tactic, unsat


def prove_delta_rational_order():
    s = Solver()
    rx, dx, b = Real("rx"), Real("dx"), Real("b")
    eps = Real("eps")
    # Lexicographic strict inequality: (rx, dx) <= (b, -1) implies rx + dx*eps < b
    # for small enough positive eps, and preserves exact rational strict bounds.
    s.push()
    s.add(Or(rx < b, And(rx == b, dx <= -1)))
    # Choose concrete bound witness: if rx < b, take eps < (b - rx)/(|dx|+1); if rx == b, dx <= -1 < 0.
    s.add(eps > 0)
    s.add(If(rx == b, True, eps * If(dx > 0, dx, -dx) < (b - rx) / 2))
    s.add(rx + dx * eps >= b)
    assert s.check() == unsat, "DeltaRational strict upper bound violated"
    s.pop()
    print("[PROVED] moonnum DeltaRational lexicographic strict inequality preservation")


def prove_zp64_add_mod_no_overflow():
    s = Solver()
    W = 1 << 64
    a, b, m = Int("a"), Int("b"), Int("m")
    s.add(m >= 1, m < W, a >= 0, a < m, b >= 0, b < m)
    diff = m - b
    res = If(a >= diff, a - diff, a + b)
    math_mod = If(a + b >= m, a + b - m, a + b)
    s.push()
    s.add(
        Or(
            diff < 0,
            diff > m,
            res < 0,
            res >= W,
            res != math_mod,
        )
    )
    assert s.check() == unsat, "64-bit modular addition overflowed or disagreed"
    s.pop()
    print("[PROVED] moonnum Zp64 add_mod_u64 exactness over full 64-bit unsigned range")


def prove_hnf_2x2_unimodular():
    s = Solver()
    # Arbitrary 2x2 upper triangular unimodular reduction step & det(U) in {1, -1}
    a11, a12, a21, a22 = Int("a11"), Int("a12"), Int("a21"), Int("a22")
    u11, u12, u21, u22 = Int("u11"), Int("u12"), Int("u21"), Int("u22")
    det = u11 * u22 - u12 * u21
    q = Int("q")
    # Applying row_0 <- row_0 - q * row_1 preserves det(U)
    nu11 = u11 - q * u21
    nu12 = u12 - q * u22
    new_det = nu11 * u22 - nu12 * u21
    s.push()
    s.add(Or(det == 1, det == -1))
    s.add(new_det != det)
    assert s.check() == unsat, "HNF elementary row op changed determinant"
    s.pop()
    # Floor division residue satisfies 0 <= r < pv for pv > 0
    pv, val = Int("pv"), Int("val")
    s.push()
    s.add(pv > 0)
    r = val - (val / pv) * pv
    # Note Z3 Int division `val / pv` is Euclidean (remainder already in [0, pv))
    s.add(Or(r < 0, r >= pv))
    assert s.check() == unsat, "HNF Euclidean pivot reduction left out-of-range entry"
    s.pop()
    print("[PROVED] moonnum HNF unimodular determinant & above-pivot residue bounds")


def prove_quadratic_resultant():
    s = Tactic("qfnra-nlsat").solver()
    # Monic quadratics f(x) = x^2 + p1*x + p0, g(x) = x^2 + q1*x + q0
    # Sylvester resultant: (p0 - q0)^2 + (p1 - q1)*(p1*q0 - p0*q1) -> exact 4x4 Sylvester det
    p1, p0, q1, q0 = Real("p1"), Real("p0"), Real("q1"), Real("q0")
    x = Real("x")
    syl_det = (p0 - q0) * (p0 - q0) + (p1 - q1) * (p1 * q0 - q1 * p0)
    f = x * x + p1 * x + p0
    g = x * x + q1 * x + q0
    s.add(f == 0, g == 0, syl_det != 0)
    assert s.check() == unsat, "Common real root exists but Sylvester resultant != 0"
    print("[PROVED] moonnum Sylvester resultant vanishes whenever quadratics share a root")


if __name__ == "__main__":
    prove_delta_rational_order()
    prove_zp64_add_mod_no_overflow()
    prove_hnf_2x2_unimodular()
    prove_quadratic_resultant()
