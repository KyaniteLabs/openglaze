# Lean spec of the chemistry rules

A Lean 4 model of four rules in `core/chemistry` that decide what a potter is told, with proofs of
the properties the decision relies on. It follows section 11 of the science lab's experiment-design
standard: math that decides gets a Lean proof, a differential test against the code, a planted
counterexample shown failing, and a CI job on the exact commit.

| File | Role |
| --- | --- |
| `OpenGlaze/Q.lean` | Non-negative rationals as a pair of naturals, with the lemmas used below |
| `OpenGlaze/Tables.lean` | The cone table (from `umf-target-ranges.json`) and the fallback table |
| `OpenGlaze/Spec.lean` | The rules as definitions: unity formula, limit check, deviation, overall risk, cone lookup |
| `OpenGlaze/Theorems.lean` | What is proven about them |
| `Main.lean` | `openglaze-spec`: the executable the Python test talks to |
| `Audit.lean` | `openglaze-audit`: reads what Lean built and reports `sorry`, foreign axioms, swapped code |
| `plants/` | Planted counterexamples the audit must report |

## Build and run

```sh
cd lean
lake build --wfail OpenGlaze openglaze-spec openglaze-audit
lake env .lake/build/bin/openglaze-audit OpenGlaze.Q OpenGlaze.Tables OpenGlaze.Spec OpenGlaze.Theorems
cd .. && OPENGLAZE_LEAN_REQUIRED=1 python -m pytest tests/lean -v -s
```

`openglaze-spec` reads one case per line from stdin and answers one line each. Values are exact
rationals written `num/den`; a cone text is ASCII with `~` for a space and `-` for an empty text.

- `<cone> <OXIDE>=<num/den> ...` → `n=<cone number> t=<table> flags=<OXIDE>:<verdict>;...`
- `U <OXIDE>=<num/den> ...` → `f=<flux total> u=<OXIDE>:<unity value>;...`
- `R lvl=<word> ...` → `r=<overall risk>`

## What is proven, what is tested, what is neither

**Proven** (over exact rationals, in `Theorems.lean`): the unity formula does not change when every
part of a recipe is multiplied by the same positive number, and its flux oxides sum to exactly 1; a
limit check is `above` exactly when the value is above the upper limit and `below` exactly when it is
strictly between 0 and the lower limit, and raising an oxide never turns `above` into something else;
`KNaO` rounds `K2O + Na2O` monotonically to 4 decimals within `1/20000` (half-to-even); the deviation
is never negative, is 0 on the safe side and strictly positive past the limit; the overall risk never
falls when a defect is added, equals the highest level present, and counts an unknown level as low;
an invalid cone text gives `default:cone_10`, a whole cone with its own row gets that row, and every
resolved table (including midpoints and clamps) satisfies `lo ≤ hi`.

**Inputs, not asserted:** the numbers of the cone table and the fallback limits. Every theorem takes
them as parameters, so it holds for the cone-dependent table as well as the flat one.

**Tested, not proven:** that the Python does the same. `tests/lean/test_lean_differential.py` runs the
unchanged Python against `openglaze-spec` on 24 cone spellings, 17 cone/half-cone edge spellings,
1,016 KNaO rounding/split cases, 2160 boundary points, 12 800 seeded recipe runs (seed 20261128),
1040 exact unity runs and 2259 risk lists, giving Lean each binary64 value the Python compared. It
expects zero unexplained disagreements.

**Neither:** the Python computes in binary64 and rounds the unity formula (and `KNaO` sum) to 4
decimals before comparing. A value that lies between the float reading of a limit and the data file's
decimal can be judged differently by the two; the test counts those (72 of 2160 boundary points on
the current table) and fails on anything else. Whether "an oxide at exactly 0 is never flagged" is the
intended rule is also outside the proof: the spec states that the code does it and that the data
does not settle whether it should.

## The audit and the plants

Lean's kernel checks every proof, but a proof can be hollow: `sorry` accepts anything, `native_decide`
trusts the compiler, a planted `axiom` is unchecked, and `@[implemented_by]` or `@[extern]` can swap
the code that runs for the code that was proved. `openglaze-audit` reads the environment Lean built
and reports those; the CI job requires zero findings on the spec and at least one on each plant in
`plants/`. The audit itself is not a proof: it trusts Lean's kernel checker and nothing else.
