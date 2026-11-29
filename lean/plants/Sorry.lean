/-
Planted counterexample (lab standard §9): a statement that is false, left to `sorry`.
`lake build` only warns about it; the audit must report it.
-/
import OpenGlaze.Spec

open OpenGlaze

theorem planted_sorry : judge (Q.mkQ 1 1) (Q.mkQ 0 1) (Q.mkQ 1 1) = Verdict.above := by
  sorry
