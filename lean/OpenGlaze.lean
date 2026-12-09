/-
OpenGlaze Lean spec (§11 of the lab's experiment-design standard).

Root module. Everything here is core Lean 4 (no Mathlib, no `native_decide`,
no `@[implemented_by]`/`@[extern]`); `OpenGlaze.Audit` checks that.
-/
import OpenGlaze.Q
import OpenGlaze.Tables
import OpenGlaze.Spec
import OpenGlaze.Theorems
