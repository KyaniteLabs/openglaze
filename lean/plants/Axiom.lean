/-
Planted counterexample (lab standard §9): a planted axiom that makes anything provable.
`lake build` does not complain; the audit must report it.
-/
import OpenGlaze.Spec

open OpenGlaze

axiom planted_axiom : judge (Q.mkQ 1 1) (Q.mkQ 0 1) (Q.mkQ 1 1) = Verdict.above

theorem planted_from_axiom : judge (Q.mkQ 1 1) (Q.mkQ 0 1) (Q.mkQ 1 1) = Verdict.above :=
  planted_axiom
