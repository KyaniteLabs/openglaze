import OpenGlaze.Q

/-!
# The cone table, as exact numbers

`ceramics-foundation/data/umf-target-ranges.json` (version 1.1, last_updated 2026-04-24) and the
hard-coded fallback `_LIMIT_FORMULAS_DEFAULT` in `core/chemistry/umf.py`, both transcribed value for
value into exact rationals. Nothing here is computed: every row is a literal, so a wrong number is a
wrong literal, visible in review and caught by the differential test (`tests/lean/`).

Source note carried by the data file: "Stull 1912 (via Glazy.org), Digitalfire, Ceramic Arts Network
(Dick White, Feb 2025). Low-fire and interpolated ranges are estimates." `_check_limits` says the same
in its docstring: these are guidelines, not absolute limits.
-/

namespace OpenGlaze

/-- A target range `[lo, hi]` for one oxide. -/
structure Range where
  lo : Q
  hi : Q
  deriving Repr, DecidableEq

/-- One cone row: oxide → range, in the order the Python dict iterates it. -/
abbrev RangeTable := List (String × Range)

/-- The 12 cone rows, in file order. -/
def coneTables : List (String × RangeTable) :=
  [  ("cone_04",
  [
    ("Al2O3", ⟨Q.mkQ 3 20, Q.mkQ 2 5⟩),
    ("SiO2", ⟨Q.mkQ 2 1, Q.mkQ 4 1⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩)]),
  ("cone_02",
  [
    ("Al2O3", ⟨Q.mkQ 9 50, Q.mkQ 9 20⟩),
    ("SiO2", ⟨Q.mkQ 2 1, Q.mkQ 9 2⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 9 20⟩)]),
  ("cone_1",
  [
    ("Al2O3", ⟨Q.mkQ 1 5, Q.mkQ 9 20⟩),
    ("SiO2", ⟨Q.mkQ 2 1, Q.mkQ 9 2⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 9 20⟩)]),
  ("cone_2",
  [
    ("Al2O3", ⟨Q.mkQ 1 5, Q.mkQ 47 100⟩),
    ("SiO2", ⟨Q.mkQ 11 5, Q.mkQ 23 5⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 21 50⟩)]),
  ("cone_3",
  [
    ("Al2O3", ⟨Q.mkQ 11 50, Q.mkQ 12 25⟩),
    ("SiO2", ⟨Q.mkQ 23 10, Q.mkQ 47 10⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 21 50⟩)]),
  ("cone_5",
  [
    ("Al2O3", ⟨Q.mkQ 6 25, Q.mkQ 49 100⟩),
    ("SiO2", ⟨Q.mkQ 12 5, Q.mkQ 24 5⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩)]),
  ("cone_6",
  [
    ("Al2O3", ⟨Q.mkQ 1 4, Q.mkQ 1 2⟩),
    ("SiO2", ⟨Q.mkQ 5 2, Q.mkQ 5 1⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩)]),
  ("cone_7",
  [
    ("Al2O3", ⟨Q.mkQ 1 4, Q.mkQ 13 25⟩),
    ("SiO2", ⟨Q.mkQ 5 2, Q.mkQ 26 5⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 7 20⟩)]),
  ("cone_8",
  [
    ("Al2O3", ⟨Q.mkQ 1 4, Q.mkQ 11 20⟩),
    ("SiO2", ⟨Q.mkQ 5 2, Q.mkQ 11 2⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩)]),
  ("cone_9",
  [
    ("Al2O3", ⟨Q.mkQ 11 50, Q.mkQ 57 100⟩),
    ("SiO2", ⟨Q.mkQ 5 2, Q.mkQ 57 10⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩)]),
  ("cone_10",
  [
    ("Al2O3", ⟨Q.mkQ 1 5, Q.mkQ 3 5⟩),
    ("SiO2", ⟨Q.mkQ 5 2, Q.mkQ 6 1⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩)]),
  ("cone_11",
  [
    ("Al2O3", ⟨Q.mkQ 1 5, Q.mkQ 3 5⟩),
    ("SiO2", ⟨Q.mkQ 5 2, Q.mkQ 6 1⟩),
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩)])]

/-- `_LIMIT_FORMULAS_DEFAULT`: what `get_limit_formulas` returns when no cone row is usable.
It is also, value for value, the `cone_10` row. -/
def defaultTable : RangeTable :=
[
    ("K2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("Na2O", ⟨Q.mkQ 0 1, Q.mkQ 1 2⟩),
    ("KNaO", ⟨Q.mkQ 1 10, Q.mkQ 1 2⟩),
    ("CaO", ⟨Q.mkQ 1 5, Q.mkQ 4 5⟩),
    ("MgO", ⟨Q.mkQ 0 1, Q.mkQ 2 5⟩),
    ("BaO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("ZnO", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩),
    ("Al2O3", ⟨Q.mkQ 1 5, Q.mkQ 3 5⟩),
    ("SiO2", ⟨Q.mkQ 5 2, Q.mkQ 6 1⟩),
    ("B2O3", ⟨Q.mkQ 0 1, Q.mkQ 3 10⟩)]

def tableKeys : List String := coneTables.map (·.1)

/-- `get_limit_formulas` for ONE candidate key: its row if present and usable (non-empty after the
`min`/`max` filter; every literal row is already filtered), otherwise none. -/
def findTable (cone : String) : Option RangeTable :=
  match coneTables.find? (fun e => decide (e.1 = cone)) with
  | some (_, t) => if t.isEmpty then none else some t
  | none => none

/-- The row the limits are checked against. -/
def lookupKey (cone : String) : RangeTable :=
  match findTable cone with
  | some t => t
  | none => defaultTable

/-- sha256 of the data file these literals were transcribed from. -/
def dataSourceSha256 : String :=
  "2eff4a97373f11d2f3014c543513e0afc5fea984da204bc8ca988ec3f43c33a6"

end OpenGlaze
