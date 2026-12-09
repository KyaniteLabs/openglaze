"""Differential test: the Python rules in ``core/chemistry`` against the Lean spec.

What is compared, and on which numbers
--------------------------------------
The Python computes the unity formula in binary64, rounds each value to 4 decimals and
compares floats (``umf.py``). This test takes each binary64 value the Python compared,
converts it exactly to a rational (``Fraction(value)``, no rounding) and hands it to the
Lean executable ``openglaze-spec``, which runs the spec (``lean/OpenGlaze/Spec.lean``)
over exact numbers.

The limits are a different matter. The Python compares against the binary64 nearest to
the decimal in the data file; the Lean table holds that decimal exactly. A value that
falls between those two readings of one limit can be judged differently by the two
sides, and only there. Every disagreement is classified; one that is not of that kind
fails the test.

Grids (seed 20261128 for the seeded ones)
-----------------------------------------
cone texts   every text in ``CONE_TEXTS`` against a probing vector (table choice and
             row order)
boundaries   every oxide row of every table, at 0, at both limits, half a range either
             side, and one binary64 step either side of each limit (exhaustive)
recipes     400 seeded recipes over the whole material database, 8 cone texts, 12 scale
            factors; plus the unity formula of 80 of them in exact arithmetic
risk levels every list of up to 3 words taken from 6 (exhaustive) and 2000 seeded lists

The Python side of the limit check is ``UMFAnalyzer._check_limits``; of the overall risk,
``DefectPredictor._overall_risk``. Nothing in ``core/`` is changed by this test.

Set ``OPENGLAZE_LEAN_REQUIRED=1`` (CI does) to fail instead of skipping when the
executable is not built. Set ``OPENGLAZE_LEAN_REPORT=<path>`` to get the counts as JSON.
``OPENGLAZE_LEAN_PLANT=zero_rule`` makes the Python expectation flag an oxide at exactly
zero: the comparison must then fail (the planted counterexample of the lab's standard).
"""

import json
import math
import os
import random
import subprocess
from fractions import Fraction
from pathlib import Path

import pytest

from core.chemistry import umf as U
from core.chemistry.cones import parse_cone, resolve_limits
from core.chemistry.defects import DefectPredictor, DefectRisk
from core.chemistry.materials import FLUX_OXIDES, get_all_materials
from core.chemistry.umf import (
    _cone_threshold_number,
    get_limit_formulas,
)

ROOT = Path(__file__).resolve().parents[2]
EXE = ROOT / "lean" / ".lake" / "build" / "bin" / "openglaze-spec"
DATA = ROOT / "ceramics-foundation" / "data" / "umf-target-ranges.json"
SEED = 20261128
REQUIRED = os.environ.get("OPENGLAZE_LEAN_REQUIRED") == "1"
PLANT = os.environ.get("OPENGLAZE_LEAN_PLANT", "")

CONE_TEXTS = [  # every table, the default, and the spellings a potter may type
    "6", "04", "4", "", "Cone 6", "cone 0", "06", "+6", "abc", "cone 12", "010", "-6",
    "6.0", "CONE 04", "cone_10", "1", "2", "3", "5", "7", "8", "9", "11", "02",
]  # fmt: skip
RECIPE_CONES = ["6", "04", 4, "", "Cone 6", "06", 10, "abc"]
SCALES = [2, 3, 5, 7, 10, 0.5, 1 / 3, 0.1, 0.01, 100, 1234.5678, 0.037]
EXACT_SCALES = [Fraction(1)] + [Fraction(s) for s in SCALES]  # the same scales, exactly
LEVELS = ["low", "medium", "high", "LOW", "", "Critical"]
EXTRA_CHECKS = {"SiO₂": ("SiO2", 6.0), "Al₂O₃": ("Al2O3", 0.6), "B₂O₃": ("B2O3", 0.3)}

COUNTS = {
    "cone_texts": 0,
    "boundary_points": 0,
    "recipe_runs": 0,
    "unity_runs": 0,
    "risk_lists": 0,
    "boundary_disagreements": 0,
    "other_disagreements": 0,
}


def lean(lines):
    """Run the Lean executable on a list of input lines; return its output lines."""
    out = subprocess.run(
        [
            str(EXE),
        ],
        input="\n".join(lines) + "\n",
        text=True,
        capture_output=True,
        check=True,
    ).stdout.splitlines()
    assert len(out) == len(lines), (len(lines), len(out))
    return out


def cone_field(cone):
    text = str(cone)
    assert text.isascii() and "\t" not in text, repr(cone)
    return "-" if text == "" else text.replace(" ", "~")


def q_field(value):
    value = Fraction(value)
    assert value >= 0, value
    return f"{value.numerator}/{value.denominator}"


def case_line(cone, umf):
    return " ".join([cone_field(cone)] + [f"{o}={q_field(v)}" for o, v in umf.items()])


def parse_case(out):
    assert out.startswith("n=") and " t=" in out and " flags=" in out, out
    head, flags = out.split(" flags=")
    number, table = head[2:].split(" t=")
    rows = [] if flags == "-" else [f.rsplit(":", 1) for f in flags.split(";")]
    return int(number), table, [(o, k) for o, k in rows if k != "ok"]


def py_flags(umf, cone):
    """Ordered (oxide, kind) list the Python raises, read off its warning strings."""
    out = []
    for warning in U.UMFAnalyzer()._check_limits(umf, cone):
        out.append(
            (warning.split()[0], "below" if " is below " in warning else "above")
        )
    if PLANT == "zero_rule":  # planted counterexample: flag an oxide at exactly zero
        out += [
            (o, "below")
            for o, (lo, _hi) in get_limit_formulas(cone).items()
            if lo > 0 and o != "KNaO" and umf.get(o, 0.0) == 0.0
        ]
    return out


def python_limit(table, oxide, kind):
    """The limit the Python compares against, for a row or an extra check."""
    name, fallback = EXTRA_CHECKS.get(oxide, (oxide, None))
    lo, hi = table.get(name, (0.0, fallback))
    return lo if kind == "below" else hi


def _exact_rows():
    raw_ranges = json.loads(DATA.read_text(), parse_float=Fraction)["ranges"]
    exact_rows = {}
    for key, cone_ranges in raw_ranges.items():
        formulas = {
            ox: (Fraction(bounds["min"]), Fraction(bounds["max"]))
            for ox, bounds in cone_ranges.items()
            if isinstance(bounds, dict) and "min" in bounds and "max" in bounds
        }
        if formulas:
            exact_rows[key] = formulas
    return exact_rows


def exact_limit(cone, oxide, kind):
    """The same limit as the exact decimal the Lean table holds."""
    name = EXTRA_CHECKS.get(oxide, (oxide, None))[0]
    parsed = parse_cone(cone)
    resolved = resolve_limits(parsed, _exact_rows()).formulas
    if name in resolved:
        lo, hi = resolved[name]
        if parsed is None:  # DEFAULT_LIMITS stores floats; convert via decimal text
            lo, hi = Fraction(repr(lo)), Fraction(repr(hi))
    else:
        lo, hi = Fraction(0), Fraction(repr(EXTRA_CHECKS[oxide][1]))
    return lo if kind == "below" else hi


def in_gap(value, limit_float, limit_exact, kind):
    """True when ``value`` lies between the two readings of one limit."""
    lo, hi = sorted((Fraction(limit_float), limit_exact))
    return lo < value <= hi if kind == "above" else lo <= value < hi


def judge(queue, outputs):
    """Compare queued Python expectations with Lean's answers; classify disagreements."""
    for (cone, umf), out in zip(queue, outputs):
        expected, actual = py_flags(umf, cone), parse_case(out)[2]
        if expected == actual:
            continue
        table = get_limit_formulas(cone)
        changed = set(expected) ^ set(actual)
        explained = all(
            in_gap(
                Fraction(umf.get(EXTRA_CHECKS.get(o, (o,))[0], 0.0)),
                python_limit(table, o, k),
                exact_limit(cone, o, k),
                k,
            )
            for o, k in changed
        )
        key = "boundary_disagreements" if explained else "other_disagreements"
        COUNTS[key] += 1
        if not explained:
            pytest.fail(f"cone {cone!r} umf {umf}: Python {expected}, Lean {out}")


@pytest.fixture(scope="session", autouse=True)
def executable():
    if not EXE.exists():
        if REQUIRED:
            pytest.fail(
                f"Lean executable missing: {EXE} (run `lake build openglaze-spec`)"
            )
        pytest.skip("Lean executable not built; set OPENGLAZE_LEAN_REQUIRED=1 to fail")


@pytest.fixture(scope="session", autouse=True)
def report():
    yield
    counts = " ".join(f"{k}={v}" for k, v in sorted(COUNTS.items()))
    print(f"\nlean differential test: seed={SEED} {counts}")
    path = os.environ.get("OPENGLAZE_LEAN_REPORT")
    if path:
        Path(path).write_text(json.dumps({"seed": SEED, **COUNTS}, indent=1) + "\n")


def test_cone_texts_pick_the_same_table_and_order():
    probe = {o: 9.0 for o in get_limit_formulas(6) if o != "KNaO"}  # above every limit
    exact_rows = _exact_rows()
    outs = lean([case_line(c, probe) for c in CONE_TEXTS])
    for cone, out in zip(CONE_TEXTS, outs):
        number, table, flags = parse_case(out)
        rows = list(get_limit_formulas(cone))  # the Python's row order for this table
        expected_source = resolve_limits(parse_cone(cone), exact_rows).source
        assert number == _cone_threshold_number(cone), (cone, out)
        assert table == expected_source, (cone, table, expected_source)
        assert flags == [(o, "above") for o in rows] + [
            (o, "above") for o in EXTRA_CHECKS
        ], out
        assert table != "other", out
        COUNTS["cone_texts"] += 1


def test_cone_edge_spellings_and_half_cones():
    edge_cones = [
        "0",
        "00",
        "004",
        "022",
        "023",
        "42",
        "43",
        "#4",
        "cone",
        "cone -6",
        "5.5",
        "05.5",
        "5 1/2",
        "05 1/2",
        "07",
        "11.5",
        "12.5",
    ]
    probe = {o: 9.0 for o in get_limit_formulas(6) if o != "KNaO"}
    exact_rows = _exact_rows()
    outs = lean([case_line(c, probe) for c in edge_cones])
    for cone, out in zip(edge_cones, outs):
        number, table, flags = parse_case(out)
        rows = list(get_limit_formulas(cone))
        expected_source = resolve_limits(parse_cone(cone), exact_rows).source
        assert number == _cone_threshold_number(cone), (cone, out)
        assert table == expected_source, (cone, table, expected_source)
        assert flags == [(o, "above") for o in rows] + [
            (o, "above") for o in EXTRA_CHECKS
        ], out


def test_knao_rounding_and_alkali_edges():
    base = {
        o: (lo + hi) / 2
        for o, (lo, hi) in get_limit_formulas("6").items()
        if o != "KNaO"
    }
    cases = [
        # Rounding step edges around 0, 0.1, and 0.5 (binary64 values)
        (0.0, 0.0),
        (5e-324, 0.0),
        (4e-5, 0.0),
        (5e-5, 0.0),
        (6e-5, 0.0),
        (0.09994, 0.0),
        (0.09995, 0.0),
        (0.09996, 0.0),
        (0.1, 0.0),
        (0.5, 0.0),
        (0.50004, 0.0),
        (0.50005, 0.0),
        (0.50006, 0.0),
        (0.25, 0.25),
        (0.25, 0.25006),
    ]
    # All 1,001 four-decimal splits of 0.1 (Product #15597)
    cases.extend((i / 10000, (1000 - i) / 10000) for i in range(1001))
    queue = [("6", {**base, "K2O": k, "Na2O": na}) for k, na in cases]
    lines = [case_line(c, umf) for c, umf in queue]
    judge(queue, lean(lines))


def test_every_limit_row_at_its_boundaries():
    lines, queue = [], []
    for cone in CONE_TEXTS:
        table = get_limit_formulas(cone)
        base = {o: (lo + hi) / 2 for o, (lo, hi) in table.items() if o != "KNaO"}
        base.update({"K2O": 0.0, "Na2O": 0.0})
        for oxide, (lo, hi) in table.items():
            varied = "Na2O" if oxide == "KNaO" else oxide
            for value in [
                0.0,
                lo / 2,
                lo,
                math.nextafter(lo, 0.0),
                math.nextafter(lo, math.inf),
                hi,
                math.nextafter(hi, 0.0),
                math.nextafter(hi, math.inf),
                hi * 2,
            ]:
                lines.append(case_line(cone, {**base, varied: value}))
                queue.append((cone, {**base, varied: value}))
                COUNTS["boundary_points"] += 1
    judge(queue, lean(lines))


def seeded_recipes(count):
    rng = random.Random(SEED)
    names = sorted(get_all_materials())
    analyzer, recipes = U.UMFAnalyzer(), []
    while len(recipes) < count:
        parts = {
            n: round(rng.uniform(0, 100), rng.choice([0, 1, 2]))
            for n in rng.sample(names, rng.randint(2, 6))
        }
        umf = analyzer._normalize_to_fluxes(analyzer._calculate_moles(parts))
        if umf:
            recipes.append((parts, umf))
    return recipes


def test_seeded_recipes_agree_for_every_cone_and_scale():
    analyzer = U.UMFAnalyzer()
    lines, queue = [], []
    for parts, umf in seeded_recipes(400):
        for cone in RECIPE_CONES:
            lines.append(case_line(cone, umf))
            queue.append((cone, umf))
        for scale in SCALES:
            scaled = {n: v * scale for n, v in parts.items()}
            scaled_umf = analyzer._normalize_to_fluxes(
                analyzer._calculate_moles(scaled)
            )
            for cone in ("6", "04"):
                lines.append(case_line(cone, scaled_umf))
                queue.append((cone, scaled_umf))
        COUNTS["recipe_runs"] += len(RECIPE_CONES) + 2 * len(SCALES)
    judge(queue, lean(lines))


def exact_moles(parts):
    """``UMFAnalyzer._calculate_moles`` with the same numbers, in exact arithmetic."""
    moles: dict = {}
    for name, amount in parts.items():
        material = get_all_materials()[name]
        effective = Fraction(amount) * (1 - Fraction(material.loi) / 100)
        for oxide, percentage in material.oxides.items():
            if oxide in U.OXIDE_MOLECULAR_WEIGHTS:
                mass = effective * Fraction(percentage) / 100
                moles[oxide] = moles.get(oxide, Fraction(0)) + mass / Fraction(
                    U.OXIDE_MOLECULAR_WEIGHTS[oxide]
                )
    return moles


def parse_unity(out):
    assert out.startswith("f=") and " u=" in out, out
    head, unity = out[2:].split(" u=")
    ratio = lambda q: Fraction(*map(int, q.split("/")))  # noqa: E731
    return ratio(head), [
        (o, ratio(q)) for o, q in (p.rsplit(":", 1) for p in unity.split(";"))
    ]


def test_unity_formula_is_scale_invariant_in_exact_arithmetic():
    recipes, lines = seeded_recipes(80), []
    for parts, _umf in recipes:
        moles = exact_moles(parts)
        for scale in EXACT_SCALES:
            lines.append(
                "U " + " ".join(f"{o}={q_field(v * scale)}" for o, v in moles.items())
            )
            COUNTS["unity_runs"] += 1
    per = len(SCALES) + 1
    for (parts, _umf), group in zip(recipes, zip(*[iter(lean(lines))] * per)):
        moles = exact_moles(parts)
        flux = sum(moles.get(o, 0) for o in FLUX_OXIDES)
        unity = [(o, v / flux if flux else Fraction(0)) for o, v in moles.items()]
        for scale, out in zip(
            EXACT_SCALES, group
        ):  # the flux total scales, the unity does not
            total, actual = parse_unity(out)
            assert total == flux * scale and actual == unity, (parts, scale, out[:80])


def test_overall_risk_agrees_exhaustively_and_seeded():
    lists = [[]] + [[a] for a in LEVELS] + [[a, b] for a in LEVELS for b in LEVELS]
    lists += [[a, b, c] for a in LEVELS for b in LEVELS for c in LEVELS]
    rng = random.Random(SEED)
    lists += [
        [rng.choice(LEVELS) for _ in range(rng.randint(0, 12))] for _ in range(2000)
    ]
    outputs = lean(["R " + " ".join(f"lvl={w}" for w in ws) for ws in lists])
    for ws, out in zip(lists, outputs):
        defects = [
            DefectRisk(defect=f"d{i}", risk=w, cause="", mitigation="")
            for i, w in enumerate(ws)
        ]
        assert out == f"r={DefectPredictor._overall_risk(defects)}", (ws, out)
        COUNTS["risk_lists"] += 1
