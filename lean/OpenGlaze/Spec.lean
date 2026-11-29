import OpenGlaze.Tables

/-!
# The rules, as definitions

Every definition here is one rule of `core/chemistry`, written the way the Python writes it, over
exact non-negative rationals (`OpenGlaze.Q`). Nothing here is a theorem; `OpenGlaze.Theorems` holds
those. Where the Python and this model can read differently, the doc comment says so, and the
differential test (`tests/lean/`) measures the gap.

What is *input* and not asserted: the numbers of the cone table (`OpenGlaze.Tables`) and the three
fallback upper limits of the extra checks. They decide; this file does not say they are right.

What the model leaves out, on purpose, and says so: the Python computes in binary64 and, after the
unity division, rounds to 4 decimals (`umf.py` line 358). It then compares the rounded floats. Here
everything is exact. A recipe that sits on a limit can therefore read differently in the two; the
differential test counts those cases instead of assuming there are none.

Whether "an oxide at exactly 0 is never flagged" is the *intended* rule is a question this file does not
answer. The code does it (line 466 guards the lower check with `value > 0`, and 0 is never above an upper
limit). The data in this repository does not settle whether it should: the data file gives ranges, several
with a lower limit of 0.0, and says nothing about an oxide that is absent. The spec models the code as
written. If absence should be flagged, that is Product's ruling; the change goes to the code on its own card
and this spec follows it.

Texts are `Str` (`List Char`), because the kernel can evaluate a list and cannot evaluate a
`String`. `lowerAscii` and `isDigitAscii` cover ASCII only; Python's `str.lower()`, `str.isdigit()`
and `int()` are Unicode-wide, so a cone written in other scripts is outside the model.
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
lower limit and exactly the upper limit. Zero is never flagged: that is what the code does, not a
claim that it is right (the module header says who rules on it). `lo` and `hi` are inputs: which numbers
they are comes from the table, not from here. -/
def judge (value lo hi : Q) : Verdict :=
  if 0 < value ∧ value < lo then Verdict.below
  else if hi < value then Verdict.above
  else Verdict.ok

/-- The number an oxide is judged on (lines 460-464): KNaO is the sum of the two alkalis; a missing
oxide reads as 0. -/
def valueOf (vals : String → Q) : String → Q
  | "KNaO" => vals "K2O" + vals "Na2O"
  | oxide => vals oxide

/-- The loop over the table's rows (lines 459-479), in table order. -/
def flagRows (table : RangeTable) (vals : String → Q) : List (String × Verdict) :=
  table.map fun row => (row.1, judge (valueOf vals row.1) row.2.lo row.2.hi)

/-- `limit_formulas.get(oxide, (0, fallback))[1]`: the row's upper limit, or the code's fallback. -/
def maxOf (table : RangeTable) (fallback : Q) (oxide : String) : Q :=
  match table.find? (fun row => decide (row.1 = oxide)) with
  | some (_, r) => r.hi
  | none => fallback

/-- One extra check (lines 484, 494, 504): strictly above its upper limit. No `> 0` guard. -/
def extraFlag (limit value : Q) : Bool := limit < value

/-- The three checks after the loop, in the order the code makes them (SiO₂, Al₂O₃, B₂O₃), with the
code's fallback limits 6.0, 0.6 and 0.3. -/
def extraChecks (table : RangeTable) (vals : String → Q) : List (String × Bool) :=
  [ ("SiO₂", extraFlag (maxOf table 6 "SiO2") (vals "SiO2")),
    ("Al₂O₃", extraFlag (maxOf table (3 / 5) "Al2O3") (vals "Al2O3")),
    ("B₂O₃", extraFlag (maxOf table (3 / 10) "B2O3") (vals "B2O3")) ]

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

/-- The flux total (lines 349-351): the sum of the moles of every flux oxide. -/
def fluxTotal (m : Moles) : Q :=
  (m.filter fun e => isFlux e.1).foldr (fun e acc => e.2 + acc) 0

/-- The unity formula (line 358, before its `round(…, 4)`): each oxide's moles as a fraction of the
flux total, exact. When there is no flux the Python returns `None` (line 353) instead; here every
entry is 0, which is what the truncated quotient gives. -/
def unity (m : Moles) : List (String × Q) :=
  m.map fun e => (e.1, e.2 / fluxTotal m)

/-! ## The deviation (`umf.py`, `_build_confidence`, lines 543-547) -/

/-- Line 544: how far below the lower limit, as a share of it. 0 when the lower limit is 0. -/
def devBelow (value lo : Q) : Q := if 0 < lo then (lo - value) / lo else 0

/-- Line 546: how far above the upper limit, as a share of it. 0 when the upper limit is 0. -/
def devAbove (value hi : Q) : Q := if 0 < hi then (value - hi) / hi else 0

/-- Line 547: 20% out or less counts as near the edge. -/
def nearEdge (deviation : Q) : Bool := deviation ≤ 1 / 5

/-! ## The overall risk (`defects.py`, `_overall_risk`, lines 365-372) -/

/-- `risk_scores` and `.get(d.risk, 1)`: any level but the three names counts 1, which is "low". -/
def riskScore : String → Nat
  | "low" => 1
  | "medium" => 2
  | "high" => 3
  | _ => 1

/-- The name for a score (line 372). -/
def levelOfScore : Nat → String
  | 3 => "high"
  | 2 => "medium"
  | _ => "low"

/-- The highest score among the levels; 0 for none. -/
def maxScore (levels : List String) : Nat := (levels.map riskScore).foldr max 0

/-- Lines 366-372: no defect is "low"; otherwise the name of the highest score present. -/
def overallRisk (levels : List String) : String :=
  match levels with
  | [] => "low"
  | _ :: _ => levelOfScore (maxScore levels)

/-! ## Reading a cone (`umf.py`, `get_limit_formulas`, `_cone_key_candidates`,
`_cone_threshold_number`) -/

/-- Python's `str.lower()` for ASCII: `A`-`Z` become `a`-`z`; every other character is left alone. -/
def lowerAscii (c : Char) : Char :=
  if 65 ≤ c.toNat ∧ c.toNat ≤ 90 then Char.ofNat (c.toNat + 32) else c

/-- `str.lower()` over a text. -/
def lowerAll : Str → Str
  | [] => []
  | c :: cs => lowerAscii c :: lowerAll cs

/-- Python's `c.isdigit()` for ASCII: `0`-`9`. -/
def isDigitAscii (c : Char) : Bool := 48 ≤ c.toNat ∧ c.toNat ≤ 57

/-- `str.strip(chars)`: drop the characters of `chars` from both ends. -/
def stripChars (chars : List Char) (s : Str) : Str :=
  let lead := s.dropWhile (fun c => chars.contains c)
  (lead.reverse.dropWhile (fun c => chars.contains c)).reverse

/-- `str.strip()` with no argument: the six ASCII whitespace characters. Other Unicode whitespace
(`\x1c`-`\x1f`, `\x85`, `\xa0`, …) is also stripped by Python and is outside the model. -/
def trimAscii (s : Str) : Str := stripChars [' ', '\t', '\n', '\r', '\x0c', '\x0b'] s

/-- `str.removeprefix(pre)`: drop one leading copy, when there is one. -/
def dropPrefix (pre s : Str) : Str :=
  if s.take pre.length = pre then s.drop pre.length else s

/-- `str.strip("_- ")` -/
def stripConeChars (s : Str) : Str := stripChars ['_', '-', ' '] s

/-- `_cone_key_candidates`, first step (line 42-44): lower-case, trim, drop a leading "cone",
strip `_- `, and read an empty text as "10". -/
def coneRaw (cone : Str) : Str :=
  let raw := stripConeChars (dropPrefix ['c', 'o', 'n', 'e'] (trimAscii (lowerAll cone)))
  if raw.isEmpty then ['1', '0'] else raw

/-- `str.isdigit()` over a text. -/
def isDigits (s : Str) : Bool := s.all isDigitAscii

/-- `int(raw)` for a text of ASCII digits: the number, leading zeros allowed. -/
def digitsNat (s : Str) : Nat := s.foldl (fun acc c => acc * 10 + (c.toNat - 48)) 0

/-- The decimal digits of a natural number. `natDigitsAux fuel m acc` prepends the digits of `m` to
`acc`; `fuel` only makes the recursion structural and is the number itself. -/
def natDigitsAux : Nat → Nat → Str → Str
  | 0, _, acc => acc
  | fuel + 1, m, acc =>
    if m < 10 then Char.ofNat (48 + m) :: acc
    else natDigitsAux fuel (m / 10) (Char.ofNat (48 + m % 10) :: acc)

/-- The decimal digits of a natural number, most significant first. -/
def natDigits : Nat → Str
  | 0 => ['0']
  | n + 1 => natDigitsAux (n + 1) (n + 1) []

/-- `f"cone_{raw}"`. -/
def coneKeyRaw (raw : Str) : Str := ['c', 'o', 'n', 'e', '_'] ++ raw

/-- `f"cone_{n}"` for a natural number. -/
def coneKeyNat (n : Nat) : Str := ['c', 'o', 'n', 'e', '_'] ++ natDigits n

/-- Python's `int()` for what can reach it here: an optional `+`, then ASCII digits. (`int` also
accepts Unicode digits, inner underscores and surrounding blanks; those are outside the model.) -/
def readNat : Str → Option Nat
  | '+' :: rest => if isDigits rest then some (digitsNat rest) else none
  | raw => if isDigits raw then some (digitsNat raw) else none

/-- `_cone_key_candidates`: the key as written, and for digits also the key of the number without
leading zeros (added only when it differs). -/
def coneCandidates (cone : Str) : List Str :=
  let raw := coneRaw cone
  let key := coneKeyRaw raw
  if isDigits raw then
    let unpadded := coneKeyNat (digitsNat raw)
    if key = unpadded then [key] else [key, unpadded]
  else [key]

/-- `_cone_threshold_number`: 0 for a leading zero followed by more; otherwise `int(raw)`, or 10
when that cannot be read. -/
def coneNumber (cone : Str) : Nat :=
  match coneRaw cone with
  | '0' :: _ :: _ => 0
  | raw => (readNat raw).getD 10

/-- `get_limit_formulas(cone)`: the first candidate key with a usable row; the default table when
none has one. -/
def resolveTable (cone : Str) : RangeTable :=
  match (coneCandidates cone).findSome? findTable with
  | some table => table
  | none => defaultTable

end OpenGlaze
