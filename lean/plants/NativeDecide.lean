/-
Planted counterexample (lab standard §9): a true statement "proved" by `native_decide`,
which believes the compiler instead of the kernel. `lake build` does not complain; the audit
must report the axiom the tactic creates.
-/
import OpenGlaze.Spec

open OpenGlaze

theorem planted_native_decide : judge (Q.mkQ 1 1) (Q.mkQ 0 1) (Q.mkQ 1 1) = Verdict.ok := by
  native_decide
