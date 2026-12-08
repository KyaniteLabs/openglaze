/-
Audit of the Lean spec: what the lab's standard calls the proof's own receipts.

  openglaze-audit OpenGlaze.Theorems OpenGlaze.Spec   import these modules and audit every
                                                      constant under `OpenGlaze`
  openglaze-audit --file plants/Sorry.lean            elaborate the file and audit every
                                                      constant it declares

A finding is any of:
  sorry       a declaration that rests on `sorryAx` (the `sorry` placeholder)
  axiom       a declaration that rests on an axiom other than Lean's three standard ones
              (`propext`, `Classical.choice`, `Quot.sound`). `native_decide` shows up here
              as the axiom it creates for the declaration; a planted `axiom` shows up by
              its own name.
  attribute   a declaration carrying `@[implemented_by]` or `@[extern]`, which replace a
              definition by other code when it runs.

Lean's own generated `<type>.ctorIdx` helper is not audited for attributes: the compiler
marks it `implemented_by` by design, and it holds no proof.

Exit status is 0 when there is no finding and 1 otherwise. The audit itself is not a proof:
it reads the environment Lean built, so it trusts Lean's kernel checker and nothing else.
-/
import Lean

open Lean

/-- The axioms every Lean proof may rest on. -/
def allowedAxioms : List Name := [``propext, ``Classical.choice, ``Quot.sound]

inductive Finding where
  | sorry (decl : Name)
  | axiom (decl ax : Name)
  | attribute (decl : Name) (attr : String)
  deriving Repr

/-- `collectAxioms` only reads the environment, so a reader over it is enough. -/
instance : MonadEnv (ReaderT Environment IO) where
  getEnv := fun env => pure env
  modifyEnv := fun _ _ => pure ()

/-- The constants declared by the requested modules (regardless of namespace). -/
def moduleConstants (env : Environment) (modules : List Name) : List Name :=
  (env.header.moduleNames.toList.zip env.header.moduleData.toList).flatMap fun (m, d) =>
    if modules.contains m then d.constNames.toList else []

/-- The constants the file being elaborated declares itself. -/
def freshConstants (env : Environment) : List Name :=
  (env.constants.foldStage2 (fun acc n _ => acc.push n) #[]).toList

/-- Audit a list of constants against the environment they live in. -/
def auditGo (env : Environment) : List Name → ReaderT Environment IO (Array Finding)
  | [] => pure #[]
  | n :: rest => do
    let mut found : Array Finding := #[]
    -- Lean marks its own generated `<Type>.ctorIdx` helper `implemented_by` by design;
    -- that is the compiler's, not the spec's, code.
    let generated := n.toString.endsWith ".ctorIdx"
    if !generated && (Compiler.implementedByAttr.getParam? env n).isSome then
      found := found.push (.attribute n "implemented_by")
    if !generated && (externAttr.getParam? env n).isSome then
      found := found.push (.attribute n "extern")
    match env.find? n with
    | none => found := found.push (.axiom n (Name.mkSimple "unknown"))
    | some info =>
      -- theorems, definitions, opaque constants and axioms can rest on axioms
      let canRestOnAxioms := match info with
        | .thmInfo _ | .defnInfo _ | .opaqueInfo _ | .axiomInfo _ => true
        | _ => false
      if canRestOnAxioms then
        let axs ← collectAxioms n
        for ax in axs do
          if ax == ``sorryAx then found := found.push (.sorry n)
          else if !allowedAxioms.contains ax then found := found.push (.axiom n ax)
    return found ++ (← auditGo env rest)

/-- Audit the given constants (internal names excluded). -/
def audit (names : List Name) (env : Environment) : IO (Array Finding) :=
  (auditGo env (names.filter fun n => !n.isInternal)).run env

def report (label : String) (names : List Name) (env : Environment) : IO UInt8 := do
  let findings ← audit names env
  for f in findings do
    match f with
    | Finding.sorry d => IO.println s!"FINDING sorry {d}"
    | Finding.axiom d a => IO.println s!"FINDING axiom {d} rests on axiom {a}"
    | Finding.attribute d a => IO.println s!"FINDING attribute {d} carries @{a}"
  let checked := names.filter fun n => !n.isInternal
  IO.println s!"audit scope={label} checked={checked.length} findings={findings.size}"
  return if findings.isEmpty then 0 else 1

unsafe def main (args : List String) : IO Unit := do
  -- Same two steps the `lean` binary takes before it elaborates a file.
  enableInitializersExecution
  -- Read `LEAN_PATH` the way the `lean` binary does, so modules of this package are found.
  initSearchPath (← findSysroot)
  main.aux args
where
  aux : List String → IO Unit
  | [] => do
    IO.println "usage: openglaze-audit <module>...  |  openglaze-audit --file <file.lean>"
    IO.Process.exit 2
  | ["--file", file] => do
    let input ← IO.FS.readFile file
    let env? ← Elab.runFrontend input {} file `_plant
    match env? with
    | none =>
      IO.println s!"elaboration failed: {file}"
      IO.Process.exit 1
    | some env =>
      IO.Process.exit (← report (s!"file:{file}") (freshConstants env) env)
  | modules => do
    let modNames := modules.map String.toName
    let imports : Array Import := modNames.toArray.map fun m => { module := m }
    let env ← importModules imports {}
    IO.Process.exit (← report "OpenGlaze.*" (moduleConstants env modNames) env)
