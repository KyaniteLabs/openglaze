/-
Executable that runs the spec, for the differential test in `tests/lean/`.

stdin, one case per line:
  <cone> <OXIDE>=<numerator>/<denominator> ...
  <cone>  is `-` for the empty text; `~` stands for a space. Only ASCII.
  Values are the unity formula as exact numbers (the Python side sends the
  exact value of each binary64 it compared).

stdout, one line per case:
  n=<cone number> t=<table> flags=<OXIDE>:<below|above>;...
  `flags=-` when nothing is flagged. `ERR` when the line does not parse.

`R lvl=<word> ...` (the overall-risk rule) answers `r=<overall risk>`.
`U <OXIDE>=<num/den> ...` (the unity formula on a molar list, in input order) answers
`f=<flux total as num/den> u=<OXIDE>:<num/den>;...`.
-/
import OpenGlaze.Spec

open OpenGlaze

/-- `-` is the empty text; `~` stands for a space. -/
def coneOfField (s : String) : Str :=
  if s == "-" then [] else s.toList.map fun c => if c == '~' then ' ' else c

def qOfField (s : String) : Option Q := do
  match s.splitOn "/" with
  | [n, d] =>
    let n ← n.toNat?
    let d ← d.toNat?
    guard (d ≠ 0)
    pure (Q.mkQ n d)
  | _ => failure

/-- Every field must be `OXIDE=num/den`; a malformed field makes the whole case fail. -/
def pairOf (f : String) : Option (String × Q) :=
  match f.splitOn "=" with
  | [o, v] =>
    match qOfField v with
    | some q => some (o, q)
    | none => none
  | _ => none

def pairsOf (fields : List String) : Option (List (String × Q)) := fields.mapM pairOf

def vname : Verdict → String
  | Verdict.below => "below"
  | Verdict.ok => "ok"
  | Verdict.above => "above"

/-- Name of the table a resolved table equals; `default` for the default ranges. -/
def tableName (t : RangeTable) : String :=
  let named : List (Str × String) :=
    [(cone04, "cone_04"), (cone02, "cone_02"), (cone1, "cone_1"), (cone2, "cone_2"),
     (cone3, "cone_3"), (cone5, "cone_5"), (cone6, "cone_6"), (cone7, "cone_7"),
     (cone8, "cone_8"), (cone9, "cone_9"), (cone10, "cone_10"), (cone11, "cone_11")]
  match named.find? (fun e => t == lookupKey e.1) with
  | some (_, n) => n
  | none => if t == defaultTable then "default" else "other"

def handleRisk (rest : List String) : Option String :=
  let levels := (rest.filterMap fun f =>
    match f.splitOn "=" with
    | ["lvl", w] => some w
    | _ => none)
  pure s!"r={overallRisk levels}"

def showQ (q : Q) : String := s!"{q.num}/{q.den}"

def handleUnity (rest : List String) : Option String := do
  let moles ← pairsOf rest
  let total := fluxTotal moles
  let shown := (unity moles).map fun (o, q) => s!"{o}:{showQ q}"
  pure s!"f={showQ total} u={String.intercalate ";" shown}"

def handle (line : String) : Option String := do
  match line.splitOn " " with
  | "R" :: rest => handleRisk rest
  | "U" :: rest => handleUnity rest
  | coneField :: rest =>
    let cone := coneOfField coneField
    let kvs ← pairsOf rest
    let vals : String → Q := fun o => (kvs.lookup o).getD 0
    let table := resolveTable cone
    let flags := limitVerdicts table vals
    let shown := (flags.map fun (o, v) => s!"{o}:{vname v}").foldr
      (fun a acc => if acc.isEmpty then a else a ++ ";" ++ acc) ""
    pure s!"n={coneNumber cone} t={tableName table} flags={if shown.isEmpty then "-" else shown}"
  | [] => failure

/-- `R <level> ...` reports the overall risk of a list of level words. -/
partial def loop (h : IO.FS.Stream) : IO Unit := do
  let line ← h.getLine
  if line.isEmpty then return
  -- `getLine` keeps the line break; drop it and a carriage return.
  let line := String.ofList (line.toList.filter fun c => c != '\n' && c != '\r')
  IO.println ((handle line).getD "ERR")
  loop h

def main : IO Unit := do loop (← IO.getStdin)
