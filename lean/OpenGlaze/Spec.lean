import OpenGlaze.Tables

/-!
# The rules, as definitions

Every definition here is one rule of `core/chemistry`, written the way the Python writes it, over
exact non-negative rationals (`OpenGlaze.Q`). Nothing here is a theorem; `OpenGlaze.Theorems` holds
those. Where the Python and this model can read differently, the doc comment says so, and the
differential test (`tests/lean/`) measures the gap.

What is *input* and not asserted: the numbers of the cone table (`OpenGlaze.Tables`) and the two
ratios (20% for "near the edge", the fallback upper limits). They decide; this file does not say
they are right.
-/

namespace OpenGlaze

/-! ## The limit rule (`umf.py`, `_check_limits`) -/

/-- What the limit check says about one oxide. -/
inductive Verdict where
  | below
  | ok
  | above
  deriving DecidableEq, Repr

/-- One comparison, `umf.py` lines 466 and 473. Strictly between 0 and the lower limit is `below`;
strictly above the upper limit is `above`; everything else is `ok`, including exactly 0, exactly the
lower limit and exactly the upper limit. `lo` and `hi` are inputs: which numbers they are comes from
the table, not from here. -/
def judge (value lo hi : Q) : Verdict :=
  if 0 < value ∧ value < lo then Verdict.below
  else if hi < value then Verdict.above
  else Verdict.ok

/-- The numbers the check compares. A missing oxide reads as 0 (`umf.get(oxide, 0.0)`). -/
def valueOf (vals : String → Q) : String → Q
  | "KNaO" => vals "K2O" + vals "Na2O"
  | oxide => vals oxide

/-- The loop over the table's rows (`umf.py` lines 466-486), in table order. -/
def flagRows (table : RangeTable) (vals : String → Q) : List (String × Verdict) :=
  table.map fun row => (row.1, judge (valueOf vals row.1) row.2.lo row.2.hi)

/-- `table.get(oxide, {}).get("max", fallback)`: the row's upper limit, or the code's fallback. -/
def maxOf (table : RangeTable) (fallback : Q) (oxide : String) : Q :=
  match table.find? (fun row => decide (row.1 = oxide)) with
  | some (_, r) => r.hi
  | none => fallback

/-- The three checks after the loop (`umf.py` lines 525-544), in the order the code makes them.
The first keeps the code's `> 0` guard; for the other two the code has no guard, and none is
needed: an upper limit is never negative. -/
def extraChecks (table : RangeTable) (vals : String → Q) : List (String × Bool) :=
  [ ("SiO₂", 0 < vals "SiO2" ∧ maxOf table 6 "SiO2" < vals "SiO2"),
    ("MgO", maxOf table (3 / 5) "MgO" < vals "MgO"),
    ("Al₂O₃", maxOf table (3 / 10) "Al2O3" < vals "Al2O3") ]

/-- Every warning `_check_limits` can raise, in the order it raises them: the loop's, then the extra
checks'. This is what the potter is shown. -/
def limitVerdicts (table : RangeTable) (vals : String → Q) : List (String × Verdict) :=
  flagRows table vals ++
    (extraChecks table vals).filterMap fun c => if c.2 then some (c.1, Verdict.above) else none

/-! ## The unity formula (`UMFAnalyzer.calculate`, `_normalize_to_fluxes`) -/

/-- `materials.FLUX_OXIDES`: the oxides whose moles make the denominator. -/
def fluxOxides : List String :=
  ["K2O", "Na2O", "CaO", "MgO", "ZnO", "BaO", "SrO", "Li2O", "FeO"]

/-- Is this oxide a flux? -/
def isFlux (oxide : String) : Bool := fluxOxides.contains oxide

/-- Oxide moles, one entry per oxide. -/
abbrev Moles := List (String × Q)

/-- The flux total: the sum of the moles of every flux oxide. -/
def fluxTotal (m : Moles) : Q :=
  (m.filter fun e => isFlux e.1).foldr (fun e acc => e.2 + acc) 0

/-- The unity formula: each oxide's moles as a fraction of the flux total. Exact, no rounding.
When there is no flux the Python stops with an error instead; here every entry is 0, which is what
the truncated quotient gives. -/
def unity (m : Moles) : List (String × Q) :=
  m.map fun e => (e.1, e.2 / fluxTotal m)

/-! ## The deviation (`umf.py`, `_build_confidence`, lines 544-547) -/

/-- Line 544: how far below the lower limit, as a share of it. 0 when the lower limit is 0. -/
def devBelow (value lo : Q) : Q := if 0 < lo then (lo - value) / lo else 0

/-- Line 546: how far above the upper limit, as a share of it. 0 when the upper limit is 0. -/
def devAbove (value hi : Q) : Q := if 0 < hi then (value - hi) / hi else 0

/-- Line 547: 20% out or less counts as near the edge. -/
def nearEdge (deviation : Q) : Bool := deviation ≤ 1 / 5

/-! ## The overall risk (`defects.py`, `_overall_risk`) -/

/-- `risk_scores` (lines 366-368). Any level but the three names counts 1, which is "low". -/
def riskScore : String → Nat
  | "low" => 1
  | "medium" => 2
  | "high" => 3
  | _ => 1

/-- The name for a score (lines 371-372). -/
def levelOfScore : Nat → String
  | 3 => "high"
  | 2 => "medium"
  | _ => "low"

/-- The highest score in a list of levels; 0 for none. -/
def maxScore (levels : List String) : Nat := (levels.map riskScore).foldr max 0

/-- Lines 365-372: no defect is "low"; otherwise the name of the highest score present. -/
def overallRisk (levels : List String) : String :=
  match levels with
  | [] => "low"
  | _ :: _ => levelOfScore (maxScore levels)

/-! ## Reading a cone (`umf.py`, `get_limit_formulas`, `_cone_key_candidates`,
`_cone_threshold_number`) -/

/-- Lower-case an ASCII letter; every other character is left alone. Python's `str.lower()` is
Unicode-wide; the model is ASCII. -/
def lowerAscii (c : Char) : Char := if c.isUpper then Char.ofNat (c.toNat + 32) else c

/-- The whitespace this model strips: space, tab, line feed, carriage return, form feed, vertical
tab. Python's `str.strip()` also strips other Unicode spaces; those are outside the model. -/
def isSpaceAscii (c : Char) : Bool :=
  c = ' ' ∨ c = '\t' ∨ c = '\n' ∨ c = '\r' ∨ c = '\x0c' ∨ c = '\x0b'

/-- Python's `str.strip()`: drop the whitespace at both ends. -/
def trimAscii (s : String) : String :=
  let lead := s.toList.dropWhile isSpaceAscii
  String.ofList ((lead.reverse.dropWhile isSpaceAscii).reverse)

/-- Python's `str.strip(chars)` for the characters of `chars`. -/
def stripChars (chars : List Char) (s : String) : String :=
  let lead := s.toList.dropWhile (fun c => chars.contains c)
  String.ofList ((lead.reverse.dropWhile (fun c => chars.contains c)).reverse)

/-- Python's `removeprefix(pre)`: drop one leading copy, when there is one. -/
def dropPrefix (pre s : String) : String :=
  let pcs := pre.toList
  let scs := s.toList
  if scs.take pcs.length = pcs then String.ofList (scs.drop pcs.length) else s

/-- `_cone_key_candidates`, first step: lower-case, trim, drop a leading "cone", trim `_- `, and
read an empty text as "10". -/
def coneRaw (cone : String) : String :=
  let raw := stripChars ['_', '-', ' '] (dropPrefix "cone" (trimAscii (String.ofList (cone.toList.map lowerAscii))))
  if raw.isEmpty then "10" else raw

/-- Python's `str.isdigit()` for ASCII digits. Other Unicode digits are outside the model. -/
def isDigits (s : String) : Bool :=
  match s.toList with
  | [] => false
  | c :: cs => (c :: cs).all Char.isDigit

/-- The part of Python's `int()` this model reads: an optional plus sign, then ASCII digits. -/
def readNat (s : String) : Option Nat :=
  let digits := match s.toList with
    | '+' :: rest => String.ofList rest
    | _ => s
  if isDigits digits then some digits.toNat! else none

/-- The table keys a cone text can be read as, best first: as written, and for digits also without
leading zeros. -/
def coneCandidates (cone : String) : List String :=
  let raw := coneRaw cone
  if isDigits raw then ["cone_" ++ raw, "cone_" ++ toString (raw.toNat!)]
  else ["cone_" ++ raw]

/-- `_cone_threshold_number`: the cone number out of the text, or 10 when it cannot be read. A
leading zero reads as cone 0, because the code looks for it before calling `int`. -/
def coneNumber (cone : String) : Nat :=
  match coneRaw cone |>.toList with
  | '0' :: _ :: _ => 0
  | _ => (readNat (coneRaw cone)).getD 10

/-- `get_limit_formulas(cone)`: the first candidate key with a usable row; the default table when
none has one. -/
def resolveTable (cone : String) : RangeTable :=
  match (coneCandidates cone).findSome? findTable with
  | some table => table
  | none => defaultTable

end OpenGlaze
