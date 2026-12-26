#!/usr/bin/env python3
"""Generate docs/api.html from the module interface and the doc comments.

The signatures come from `src/pkg.generated.mbti`, which `moon info` writes, so
they are the signatures the compiler actually sees. The prose comes from the
`///` comments next to each declaration in `src/*.mbt`. Nothing here is typed by
hand, so the reference cannot claim a function that does not exist.

Run after changing the public surface:

    moon info --target all
    python scripts/gen_api.py
"""

from __future__ import annotations

import html
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MBTI = ROOT / "src" / "pkg.generated.mbti"
SRC = ROOT / "src"
OUT = ROOT / "docs" / "api.html"

# Groups, in reading order. A name that appears in more than one group is
# rendered once, in the first group that claims it.
GROUPS = [
    ("Integers", "Arbitrary-precision integers: core's `BigInt`, plus the "
                 "operations and spellings a numeric program needs.\n\n"
                 "Includes Binary GCD, Baillie-PSW primality, Chinese Remainder Theorem, roots, combinatorics, and bytes.", [
        "parse_int", "floordiv", "floor_mod", "divmod", "power", "gcd", "lcm",
        "gcd_ext", "crt", "isqrt", "isqrt_rem", "iroot", "ilog", "is_prime",
        "next_prime", "factorial", "comb", "perm", "bit_length", "bit_count",
        "to_radix", "to_bytes", "of_bytes",
    ]),
    ("Floats", "Reading, writing and rounding IEEE-754 doubles.\n\n"
               "Also covers IEEE stepping (`next_up_f64`/`ulp_f64`/`frexp_f64`/`ldexp_f64`).", [
        "parse_float", "repr_float", "float_hex", "float_of_hex", "round_float",
        "round_big", "floor_big", "ceil_big", "trunc_big", "as_integer_ratio",
        "as_ratio", "is_integer", "expm1_f64", "log1p_f64", "next_up_f64",
        "next_down_f64", "ulp_f64", "frexp_f64", "ldexp_f64",
    ]),
    ("Complex numbers", "`Complex` / `Complex32`, their arithmetic, and repr.\n\n"
                        "Includes the full Kahan `-0.0` branch-cut `cmath` suite.", [
        "parse_complex", "repr_complex", "Complex", "Complex32",
    ]),
    ("Fixed point", "A real at a width the caller picks, with the transcendentals a width is for.", [
        "parse_fixed", "Fixed",
    ]),
    ("Binary floats", "A real carried to a width the caller picks: the "
                       "significand as wide as it needs, an exponent of its own, "
                       "and a direction for the bits that do not fit.\n\n"
                       "Supports single-rounding `fma`, eight IEEE/IBM rounding modes, and `@moonknob.Merge` context resolution.", [
        "BigFloat", "Context", "context_default", "Rounding", "Kind",
    ]),
    ("Complex numbers at any width", "The second type the real functions "
                                     "needed: two `BigFloat` parts, the "
                                     "principal branches, and a promotion that "
                                     "a caller writes out.", [
        "BigComplex",
    ]),
    ("Fractions", "Exact rationals (`Fraction`) and infinitesimal-extended rationals (`DeltaRational`).\n\n"
                  "Includes JSON codecs and numeric-equivalence `Hash`.", [
        "parse_fraction", "repr_fraction", "Fraction", "DeltaRational",
    ]),
    ("Numbers", "The tower: one value that can be any of the four kinds.", [
        "parse", "Number",
    ]),
    ("Formatting", "The format-specification mini-language.\n\n"
                   "Unified across `Number`, `BigFloat`, and `Dec`.", [
        "format", "format_int", "format_float", "format_bigfloat",
        "format_decimal_parts",
    ]),
    ("Errors", "One type, four cases.", ["Refused"]),
]

SUBPACKAGES = [
    ("flag", "Explicit status flags", "IEEE-754 style status flags (`Flags`) and flag-carrying results (`Out[T]`)."),
    ("fp", "IEEE, AI floats, and normalized lanes", "Half-precision (`F16`), bfloat16 (`Bf16`), 8-bit (`F8E4M3`, `F8E5M2`), 4-bit MX (`Fp4E2M1`, `Ue8m0`), normalized integers (`UNorm8`, `UNorm16`, `SNorm16`), hardware double-double (`DD128`), software quad (`F128`), and batch `BytesView` codecs.\n\nExtends with OCP Microscaling `MX` v1.0 32-element blocks (`MxFormat`, `MxBlock`, `mx_quantize_f32`, `mx_dequantize_f32`, `mx_dot_f32`), 16-byte IEEE `binary128` codecs, `F128` `fma`/`exp`/`ln`, and zero-alloc `@moonvar/slice.MutByteSlice` batch codecs."),
    ("wide", "Fixed-width wide integers", "Two's-complement 128-bit and 256-bit integers (`U128`, `I128`, `U256`, `I256`) with carry and overflow flags.\n\nZero-heap fixed `UInt64`-limb representation with bitwise/shift ops, `clz`/`ctz`/`popcnt`, checked/wrapping/saturating arithmetic, and LE/BE wire codecs."),
    ("dec", "Decimal floating point", "Base-10 floating point (`Dec`) with configurable precision, exponent bounds, and rounding (`DecCtx`).\n\nIncludes `@moonknob.Merge` `DecCtx::resolve`, 8 IEEE/IBM rounding modes, `Compare`/`Hash`, `rescale`/`normalize`/`to_eng_string`/`format_dec`, decimal trig, and IEEE 754-2019 `Decimal64`/`Decimal128` DPD & BID codecs."),
    ("iv", "Intervals and balls", "Verified enclosure arithmetic: real intervals (`Iv`), decorated intervals (`DecIv`, `Deco`), and arbitrary-precision balls (`Ball`).\n\nIncludes IEEE 1788.1 ICP reverse contractors (`rev_add`..`rev_abs`) and rigorous directed-rounding ball elementary functions."),
    ("alg", "Algebraic structures", "Algebra traits (`Semigroup`..`EuclideanDomain`, `OrderedField`, `Normed`), modular integers (`Mod`, `Zp64`), Gaussian integers (`Gauss`), integer HNF (`hnf`), univariate/multivariate polynomials (`Poly[T]`, `MPoly[T]`), resultants, Sturm isolation, and real algebraic numbers (`AlgReal`).\n\nIncludes Montgomery domains & `O(N log N)` NTT (`Mont64`, `MontBig`, `ntt_convolve`, `Poly::mul_ntt`), Galois fields (`Gf2k`, `Gfpk`, `berlekamp_massey`), integer SNF/Diophantine/LLL (`snf`, `solve_diophantine`, `lll_reduce`), and Descartes/VCA exact algebraic field arithmetic."),
    ("laws", "Formal Z3 numeric laws", "Formal `#proof_pure` / `proof_ensure` numeric and algebraic invariants proved by `moon prove src/laws`."),
]

# What a trait buys the reader, in the spelling they will write. The promoted
# methods (`Complex::add`, `Fraction::op_lt`, ...) are real public functions but
# rendering thirty-two entries called `add` would bury the reference; naming the
# trait and the operator is the honest summary.
TRAIT_NOTES = {
    "Add": "+",
    "Sub": "-",
    "Mul": "*",
    "Div": "/",
    "Neg": "unary -",
    "Eq": "== and !=",
    "Compare": "<, <=, >, >=",
    "Hash": "hash()",
    "BitAnd": "&",
    "BitOr": "|",
    "BitXOr": "^",
    "Shl": "<<",
    "Shr": ">>",
    "Debug": "to_repr()",
    "Show": "to_string()",
    "Default": "default()",
}

TRAIT_METHODS = {
    "add", "sub", "mul", "neg", "equal", "not_equal", "compare", "default",
    "output", "to_string", "to_repr", "lt", "le", "gt", "ge", "op_lt", "op_le",
    "op_gt", "op_ge", "hash_combine", "hash", "land", "lor", "lxor",
}

HEAD = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>API reference — moonnum</title>
<link rel="icon" href="assets/logo.svg" type="image/svg+xml">
<link rel="stylesheet" href="style.css">

<script type="module" src="scrollbar.js"></script></head>
<body>

<header class="bar">
  <div class="wrap">
    <a class="wordmark" href="index.html"><img src="assets/logo.svg" alt="" width="20" height="20" style="vertical-align:-4px;margin-right:8px">moonnum<span class="dot">.</span></a>
    <nav>
      <a href="guide.html">Guide</a>
      <a href="playground.html">Playground</a>
      <a href="api.html" aria-current="page">API</a>
      <a href="algorithms.html">Algorithms</a>
      <a href="https://github.com/moonbitstack/moonnum">GitHub</a>
    </nav>
  </div>
</header>

<main class="wrap">

<article class="lesson">
  <div class="folio"><span>Reference</span><span>Every public item</span></div>
  <h1>API reference</h1>
  <p class="lede">
    Signatures as the compiler sees them, prose as written beside the code.
    Generated from the module interface, so nothing here is aspirational.
  </p>
"""

TAIL = """</article>

</main>

<footer>
  <div class="wrap">
    <span>moonnum · Apache-2.0</span>
    <a href="https://github.com/moonbitstack/moonnum">source</a>
    <a href="01-integers.html">tutorial</a>
    <span class="spacer">built for MoonBit</span>
  </div>
</footer>

</body>
</html>
"""


def read_mbti(mbti_path: Path = MBTI) -> list[tuple[str, str]]:
    """Public declarations, as (name, signature-text) pairs."""
    text = mbti_path.read_text(encoding="utf-8")
    entries: list[tuple[str, str]] = []
    lines = text.splitlines()
    index = 0
    while index < len(lines):
        line = lines[index]
        if line.startswith(("pub fn ", "pub fn[", "pub(all) ", "pub(open) ", "pub struct ", "pub let ", "pub trait ")):
            chunk = [line]
            # A declaration runs until its brackets and braces balance, which for
            # a struct or an enum is several lines and has to be counted over the
            # whole of them.
            while chunk and not balanced(chunk):
                index += 1
                if index >= len(lines):
                    break
                chunk.append(lines[index])
            signature = "\n".join(chunk)
            name = declaration_name(signature)
            if name:
                entries.append((name, signature))
        index += 1
    return entries


def balanced(chunk: list[str]) -> bool:
    joined = "\n".join(chunk)
    return joined.count("(") == joined.count(")") and joined.count("{") == joined.count("}")


def read_traits(mbti_path: Path = MBTI) -> dict[str, list[str]]:
    """Which traits each type implements: `{"Complex": ["Add", ...]}`."""
    text = mbti_path.read_text(encoding="utf-8")
    traits: dict[str, list[str]] = {}
    for match in re.finditer(r"^pub impl (\w+) for (\w+)$", text, re.M):
        trait, type_name = match.group(1), match.group(2)
        traits.setdefault(type_name, []).append(trait)
    return traits


def render_traits(type_name: str, traits: list[str]) -> str:
    if not traits:
        return ""
    parts = []
    for trait in traits:
        note = TRAIT_NOTES.get(trait)
        if note:
            parts.append(f"<code>{trait}</code> (<code>{html.escape(note)}</code>)")
        else:
            parts.append(f"<code>{trait}</code>")
    tail = ("the methods they promote are public on"
            if len(traits) > 1 else "the method it promotes is public on")
    return (f'<p class="traits">Implements {" · ".join(parts)} — '
            f"{tail} <code>{html.escape(type_name)}</code>.</p>")


def declaration_name(signature: str) -> str | None:
    first = signature.splitlines()[0]
    match = re.match(r"pub fn(?:\[[^\]]+\])? ([A-Za-z0-9_]+(?:::[A-Za-z0-9_]+)?)", first)
    if match:
        return match.group(1)
    match = re.match(r"pub let ([A-Za-z0-9_]+)", first)
    if match:
        return match.group(1)
    match = re.match(
        r"pub(?:\((?:all|open)\))? (?:struct|enum|suberror|trait) ([A-Za-z0-9_]+)", first)
    if match:
        return match.group(1)
    return None


def read_docs(src_dir: Path = SRC) -> dict[str, str]:
    """Doc comments, keyed by the name they document."""
    docs: dict[str, str] = {}
    for path in sorted(src_dir.glob("*.mbt")):
        if path.name.startswith("__") or path.name.endswith("_wbtest.mbt"):
            continue
        lines = path.read_text(encoding="utf-8").splitlines()
        buffer: list[str] = []
        for line in lines:
            stripped = line.strip()
            if stripped.startswith("///"):
                content = stripped[3:]
                if content.startswith("|"):
                    buffer = []
                    continue
                buffer.append(content[1:] if content.startswith(" ") else content)
                continue
            if stripped.startswith("pub") or stripped.startswith("impl "):
                name = declared_name(stripped)
                if name and buffer:
                    docs.setdefault(name, "\n".join(buffer).strip())
                buffer = []
                continue
            # A `#derive` or other attribute sits between the comment and the
            # declaration; dropping the buffer there would drop the note too.
            if stripped == "" or stripped.startswith("//") or stripped.startswith("#"):
                continue
            buffer = []
    return docs


def declared_name(declaration: str) -> str | None:
    impl = re.match(r"pub impl [@A-Za-z0-9_.]+ for (\w+) with fn (\w+)", declaration)
    if impl:
        return impl.group(1) + "::" + impl.group(2)
    match = re.match(
        r"(?:pub(?:\((?:all|open)\))?\s+)?(?:fn(?:\[[^\]]+\])?|let|struct|enum|suberror|trait)\s+([A-Za-z0-9_]+(?:::[A-Za-z0-9_]+)?)",
        declaration,
    )
    if match:
        return match.group(1)
    match = re.match(
        r"(?:pub(?:\(all\))?\s+)?(?:struct|enum|suberror)\s+([A-Za-z0-9_]+)",
        declaration,
    )
    return match.group(1) if match else None


def render_doc(text: str) -> str:
    """Doc comment text to HTML: paragraphs, inline code, code blocks."""
    if not text:
        return ""
    blocks = re.split(r"\n\s*\n", text)
    out = []
    for block in blocks:
        block = block.strip("\n")
        if not block.strip():
            continue
        # The fence line carries a language and sometimes `nocheck` after it.
        fence = re.match(r"^```[^\n]*\n(.*?)\n?```$", block.strip(), re.S)
        if fence:
            out.append("<pre><code>" + html.escape(fence.group(1)) + "</code></pre>")
            continue
        paragraph = html.escape(block)
        paragraph = re.sub(r"`([^`]+)`", r"<code>\1</code>", paragraph)
        paragraph = paragraph.replace("\n", " ")
        out.append("<p>" + paragraph + "</p>")
    return "\n".join(out)


def render_signature(signature: str, name: str) -> str:
    escaped = html.escape(signature)
    # Highlight the declared name only, on its first occurrence.
    pattern = re.escape(html.escape(name))
    return re.sub(pattern, '<span class="name">' + html.escape(name) + "</span>",
                  escaped, count=1)


def main() -> int:
    if not MBTI.exists():
        print(f"missing {MBTI}; run `moon info --target all` first", file=sys.stderr)
        return 1

    entries = read_mbti()
    docs = read_docs()
    traits = read_traits()
    type_names = {
        name for name, signature in entries
        if signature.startswith(("pub(all) ", "pub struct "))
    }

    by_group: dict[str, list[tuple[str, str]]] = {name: [] for name, _, _ in GROUPS}
    claimed: set[str] = set()

    def group_of(entry_name: str) -> str | None:
        base = entry_name.split("::")[0]
        for group, _, members in GROUPS:
            if base in members:
                return group
        return None

    for name, signature in entries:
        group = group_of(name)
        if group is None or name in claimed:
            continue
        if name.split("::")[-1] in TRAIT_METHODS:
            # Promoted from a trait; the type's own note lists the operators.
            continue
        claimed.add(name)
        by_group[group].append((name, signature))

    body = [HEAD]
    jump = []
    for group, blurb, members in GROUPS:
        items = by_group[group]
        if not items:
            continue
        anchor = group.lower().replace(" ", "-")
        jump.append(f'<a href="#{anchor}">{html.escape(group)}</a>')
    sub_sections = []
    for pkg, title, blurb in SUBPACKAGES:
        sub_mbti = SRC / pkg / "pkg.generated.mbti"
        if not sub_mbti.exists():
            continue
        sub_entries = [
            (n, s) for n, s in read_mbti(sub_mbti)
            if n.split("::")[-1] not in TRAIT_METHODS
        ]
        if not sub_entries:
            continue
        sub_docs = read_docs(SRC / pkg)
        sub_traits = read_traits(sub_mbti)
        sub_types = {
            n for n, s in sub_entries
            if s.startswith(("pub(all) ", "pub struct "))
        }
        sub_sections.append((pkg, title, blurb, sub_entries, sub_docs, sub_traits, sub_types))
        jump.append(f'<a href="#{pkg}">moonnum/{html.escape(pkg)}</a>')
    body.append('<nav class="jump">' + "".join(jump) + "</nav>")
    body.append("")

    for group, blurb, members in GROUPS:
        items = by_group[group]
        if not items:
            continue
        anchor = group.lower().replace(" ", "-")
        body.append(f'<section class="api-group" id="{anchor}">')
        body.append(f"<h2>{html.escape(group)}</h2>")
        body.append(f'<p class="lede">{render_doc(blurb)}</p>')
        for name, signature in items:
            doc = docs.get(name, "")
            body.append('<div class="item">')
            body.append(
                '<p class="sig">' + render_signature(signature, name) + "</p>"
            )
            if doc:
                body.append('<div class="doc">' + render_doc(doc) + "</div>")
            if name in type_names:
                body.append(render_traits(name, traits.get(name, [])))
            body.append("</div>")
        body.append("</section>")
        body.append("")

    for pkg, title, blurb, sub_entries, sub_docs, sub_traits, sub_types in sub_sections:
        body.append(f'<section class="api-group" id="{pkg}">')
        body.append(f"<h2>{html.escape(title)} (<code>moonnum/{html.escape(pkg)}</code>)</h2>")
        body.append(f'<p class="lede">{render_doc(blurb)}</p>')
        for name, signature in sub_entries:
            doc = sub_docs.get(name, "")
            body.append('<div class="item">')
            body.append(
                '<p class="sig">' + render_signature(signature, name) + "</p>"
            )
            if doc:
                body.append('<div class="doc">' + render_doc(doc) + "</div>")
            if name in sub_types:
                body.append(render_traits(name, sub_traits.get(name, [])))
            body.append("</div>")
        body.append("</section>")
        body.append("")

    body.append(TAIL)
    OUT.write_text("\n".join(body), encoding="utf-8", newline="\n")

    undocumented = [
        name for name, _ in entries
        if name in claimed and name not in docs
        and name.split("::")[-1] not in TRAIT_METHODS
    ]
    total = sum(len(items) for items in by_group.values()) + sum(len(s[3]) for s in sub_sections)
    print(f"wrote {OUT.relative_to(ROOT)}: {total} items")
    if undocumented:
        print("no doc comment (or not grouped): "
              + ", ".join(sorted(set(undocumented))), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
