/-
Planted counterexample (lab standard §9): definitions whose compiled code is swapped by
`@[implemented_by]` and `@[extern]`, so what runs is not what the kernel checked.
The audit must report both attributes.
-/
import OpenGlaze.Spec

open OpenGlaze

def planted_impl (_value _lo _hi : Q) : Verdict := Verdict.above

@[implemented_by planted_impl]
def planted_judge (value lo hi : Q) : Verdict := judge value lo hi

@[extern "planted_extern"]
def planted_extern (value : Q) : Q := value
