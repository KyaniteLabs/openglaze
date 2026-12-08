import OpenGlaze.Spec

/-!
# The theorems

Lean proves the spec (`OpenGlaze.Spec`), not the chemistry. The cone limits and the fallback limits
are inputs to every theorem here: a theorem says what follows *from* those numbers, never that the
numbers are right. The Python is tied to the spec only by the differential test in `tests/lean/`,
which runs both on a seeded grid and reports the seed.

The Python computes in binary64, rounds the unity formula to 4 decimals and compares floats.
Everything here is exact. Where a recipe sits exactly on a limit the two readings can differ; the
differential test counts those cases, and the report says so.
-/

namespace OpenGlaze

/-! ## Helpers over `Q` -/

theorem add_le_add_both {a b c d : Q} (h1 : a ≤ b) (h2 : c ≤ d) : a + c ≤ b + d := by
  have s1 : a + c ≤ b + c := Q.add_le_add h1 c
  have s2 : b + c ≤ b + d := by
    rw [Q.add_comm b c, Q.add_comm b d]
    exact Q.add_le_add h2 b
  exact Q.le_trans s1 s2

theorem div_eq_zero_iff {a c : Q} (hc : Q.Pos c) : a / c = 0 ↔ a = 0 := by
  constructor
  · intro h
    have hm := Q.div_mul_cancel (q := c) hc (p := a)
    rw [h, Q.zero_mul] at hm
    exact hm.symm
  · intro h
    rw [h]
    exact Q.zero_div hc

/-- Dividing by zero gives zero here (the quotient truncates); the Python returns `None` instead. -/
theorem divByZero (p : Q) : p / 0 = 0 := rfl

/-- `q - p` is positive when `p < q`. -/
theorem sub_pos_of_lt {p q : Q} (h : p < q) : 0 < q - p := by
  have hle := Q.le_of_lt h
  have hc : q - p + p = q := Q.sub_add_cancel hle
  rcases Classical.em (0 < q - p) with hp | hcon
  · exact hp
  · have h0 : q - p = 0 := Q.le_antisymm (Q.not_lt.mp hcon) (Q.zero_le _)
    rw [h0, Q.zero_add] at hc
    rw [hc] at h
    exact absurd h (Q.lt_irrefl q)

/-! ## 1. The unity formula is scale-invariant -/

/-- Scaling every part by `k` scales the flux total by `k`. -/
theorem fluxTotal_scale (k : Q) (m : Moles) :
    fluxTotal (m.map fun e => (e.1, k * e.2)) = k * fluxTotal m := by
  induction m with
  | nil => simp [fluxTotal, Q.mul_zero]
  | cons e t ih =>
    unfold fluxTotal at ih ⊢
    simp only [List.map_cons, List.filter_cons]
    by_cases h : isFlux e.1 = true
    · rw [ite_eq_left h, ite_eq_left h, List.foldr_cons, List.foldr_cons, ih, Q.mul_add]
    · rw [ite_eq_right h, ite_eq_right h, ih]

/-- **Theorem 1.** Multiplying every part of a recipe by the same positive number leaves the unity
formula unchanged. (A factor of 0 is excluded: it would divide 0 by 0.) -/
theorem unity_scale_invariant (k : Q) (hk : Q.Pos k) (m : Moles) :
    unity (m.map fun e => (e.1, k * e.2)) = unity m := by
  unfold unity
  rw [fluxTotal_scale]
  by_cases hF : Q.Pos (fluxTotal m)
  · rw [List.map_map]
    show List.map (fun a => (a.1, k * a.2 / (k * fluxTotal m))) m
        = List.map (fun a => (a.1, a.2 / fluxTotal m)) m
    exact List.map_congr_left fun a _ => congrArg (Prod.mk a.1) (Q.mul_div_mul_cancel hk hF)
  · have h0 : fluxTotal m = 0 := Q.zero_iff.mpr hF
    rw [h0, Q.mul_zero, List.map_map]
    show List.map (fun a => (a.1, k * a.2 / 0)) m = List.map (fun a => (a.1, a.2 / 0)) m
    exact List.map_congr_left fun a _ => congrArg (Prod.mk a.1) (by rw [divByZero, divByZero])

/-- Filtering and dividing commute. -/
theorem filter_map_div (F : Q) (m : Moles) :
    ((m.map fun e => (e.1, e.2 / F)).filter fun e => isFlux e.1).foldr (fun e acc => e.2 + acc) 0
      = (m.filter fun e => isFlux e.1).foldr (fun e acc => e.2 / F + acc) 0 := by
  induction m with
  | nil => rfl
  | cons e t ih =>
    simp only [List.map_cons, List.filter_cons]
    by_cases h : isFlux e.1 = true
    · rw [ite_eq_left h, ite_eq_left h, List.foldr_cons, List.foldr_cons, ih]
    · rw [ite_eq_right h, ite_eq_right h, ih]

/-- Division passes out of the flux sum. -/
theorem foldr_div (c : Q) (hc : Q.Pos c) (l : Moles) :
    l.foldr (fun e acc => e.2 / c + acc) 0 = l.foldr (fun e acc => e.2 + acc) 0 / c := by
  induction l with
  | nil => exact (Q.zero_div hc).symm
  | cons e t ih => simp only [List.foldr_cons, ih, Q.div_add hc]

/-- The formula is "unity": the flux oxides' values add up to exactly 1 whenever there is flux. -/
theorem unity_flux_sums_to_one (m : Moles) (hF : Q.Pos (fluxTotal m)) :
    ((unity m).filter fun e => isFlux e.1).foldr (fun e acc => e.2 + acc) 0 = 1 := by
  unfold unity
  rw [filter_map_div (fluxTotal m) m, foldr_div (fluxTotal m) hF]
  exact Q.div_self hF

/-! ## 2. The limit check -/

/-- **Zero is never flagged.** Line 466's `value > 0` makes exactly 0 `ok` whatever the limits
say. The spec keeps that as the rule the code applies; whether it is the rule the potter needs is
Product's call (the card's open question), not something the ceramics data settle. -/
theorem judge_zero (lo hi : Q) : judge 0 lo hi = Verdict.ok := by
  have h1 : ¬ (0 < (0:Q) ∧ 0 < lo) := fun h => Q.lt_irrefl 0 h.1
  have h2 : ¬ hi < (0:Q) := Q.not_lt.mpr (Q.zero_le hi)
  simp [judge, h1, h2]

/-- Exactly the lower limit is not flagged, on a well-formed row (`lo ≤ hi`). -/
theorem judge_at_lo (lo hi : Q) (h : lo ≤ hi) : judge lo lo hi = Verdict.ok := by
  have h1 : ¬ (0 < lo ∧ lo < lo) := fun hh => Q.lt_irrefl lo hh.2
  have h2 : ¬ hi < lo := Q.not_lt.mpr h
  simp [judge, h1, h2]

/-- Exactly the upper limit is not flagged. -/
theorem judge_at_hi (lo hi : Q) (h : lo ≤ hi) : judge hi lo hi = Verdict.ok := by
  have h1 : ¬ (0 < hi ∧ hi < lo) := fun hh => Q.lt_irrefl lo (Q.lt_of_le_of_lt h hh.2)
  have h2 : ¬ hi < hi := Q.lt_irrefl hi
  simp [judge, h1, h2]

/-- Strictly above the upper limit, and only that, is flagged `above`. -/
theorem judge_above_iff {value lo hi : Q} (h : lo ≤ hi) :
    judge value lo hi = Verdict.above ↔ hi < value := by
  unfold judge
  by_cases h1 : 0 < value ∧ value < lo
  · rw [ite_eq_left h1]
    have hle : value ≤ hi := Q.le_trans (Q.le_of_lt h1.2) h
    simp [Q.not_lt.mpr hle]
  · rw [ite_eq_right h1]
    by_cases h2 : hi < value
    · rw [ite_eq_left h2]; simp [h2]
    · rw [ite_eq_right h2]; simp [h2]

/-- Strictly between 0 and the lower limit, and only that, is flagged `below`. -/
theorem judge_below_iff {value lo hi : Q} :
    judge value lo hi = Verdict.below ↔ 0 < value ∧ value < lo := by
  unfold judge
  by_cases h1 : 0 < value ∧ value < lo
  · rw [ite_eq_left h1]; simp [h1]
  · rw [ite_eq_right h1]
    by_cases h2 : hi < value
    · rw [ite_eq_left h2]; simp [h1]
    · rw [ite_eq_right h2]; simp [h1]

/-- Everything else is `ok`: at or below the upper limit, and not strictly inside (0, lo). -/
theorem judge_ok_iff {value lo hi : Q} (h : lo ≤ hi) :
    judge value lo hi = Verdict.ok ↔ value ≤ hi ∧ ¬ (0 < value ∧ value < lo) := by
  constructor
  · intro hv
    have hna : judge value lo hi ≠ Verdict.above := by rw [hv]; simp
    have hnb : judge value lo hi ≠ Verdict.below := by rw [hv]; simp
    exact ⟨Q.not_lt.mp fun hc => hna ((judge_above_iff h).mpr hc),
      fun hb => hnb (judge_below_iff.mpr hb)⟩
  · intro hnb_hle
    have hle := hnb_hle.1
    have hnb := hnb_hle.2
    have hna : ¬ hi < value := Q.not_lt.mpr hle
    unfold judge
    rw [ite_eq_right hnb, ite_eq_right hna]

/-- Raising an oxide never loses an `above` flag. -/
theorem judge_above_mono {v v' lo hi : Q} (h : lo ≤ hi) (hle : v ≤ v')
    (hv : judge v lo hi = Verdict.above) : judge v' lo hi = Verdict.above :=
  (judge_above_iff h).mpr (Q.lt_of_lt_of_le ((judge_above_iff h).mp hv) hle)

/-- Lowering an oxide keeps a `below` flag, unless it lowers the oxide to exactly 0: zero is
never flagged (line 466). That is the one way the limit check is not monotone. -/
theorem judge_below_mono {v v' lo hi : Q} (hle : v ≤ v') (hpos : 0 < v)
    (hv : judge v' lo hi = Verdict.below) : judge v lo hi = Verdict.below :=
  have hp := judge_below_iff.mp hv
  (judge_below_iff).mpr ⟨hpos, Q.lt_of_le_of_lt hle hp.2⟩

/-- The number an oxide is judged on never falls when every raw value rises (KNaO sums the two
alkalis and rounds monotonically to 4 decimals). -/
theorem valueOf_mono {vals vals' : String → Q} (h : ∀ o, vals o ≤ vals' o) (o : String) :
    valueOf vals o ≤ valueOf vals' o := by
  unfold valueOf
  split
  · exact Q.round4_mono (add_le_add_both (h "K2O") (h "Na2O"))
  · exact h o

/-- `KNaO` is evaluated within `1/20000` (half a 4-decimal unit) of the unrounded sum `K2O + Na2O`. -/
theorem valueOf_knao_step_bound (vals : String → Q) :
    valueOf vals "KNaO" ≤ vals "K2O" + vals "Na2O" + Q.mkQ 1 20000 ∧
    vals "K2O" + vals "Na2O" ≤ valueOf vals "KNaO" + Q.mkQ 1 20000 :=
  Q.round4_step_bound (vals "K2O" + vals "Na2O")

/-- Product's combined-alkali split (`0.01 + 0.09`): rounding to 4 decimals yields exact `0.1`,
so the lower-limit check at `0.1` is `ok`. -/
theorem knao_split_01 (vals : String → Q)
    (hk : vals "K2O" = Q.mkQ 1 100) (hna : vals "Na2O" = Q.mkQ 9 100) :
    valueOf vals "KNaO" = Q.mkQ 1 10 ∧
    judge (valueOf vals "KNaO") (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok := by
  unfold valueOf
  rw [hk, hna]
  show Q.round4 (Q.mkQ 1 100 + Q.mkQ 9 100) = Q.mkQ 1 10 ∧
    judge (Q.round4 (Q.mkQ 1 100 + Q.mkQ 9 100)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok
  decide

/-- Rounding-step edge behaviour around `0`, `0.1`, and `0.5` (`1/20000` half-steps, ties to even). -/
theorem knao_rounding_edges :
    judge (Q.round4 (Q.mkQ 1 40000)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok ∧
    judge (Q.round4 (Q.mkQ 1 20000)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok ∧
    judge (Q.round4 (Q.mkQ 1 10000)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.below ∧
    judge (Q.round4 (Q.mkQ 1998 20000)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.below ∧
    judge (Q.round4 (Q.mkQ 1999 20000)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok ∧
    judge (Q.round4 (Q.mkQ 1 10)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok ∧
    judge (Q.round4 (Q.mkQ 1 2)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok ∧
    judge (Q.round4 (Q.mkQ 10001 20000)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok ∧
    judge (Q.round4 (Q.mkQ 10002 20000)) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.above := by
  decide

/-- The loop flags `above` exactly when some row's upper limit is strictly exceeded. -/
theorem flagRows_above_iff (table : RangeTable) (vals : String → Q)
    (hwf : ∀ r ∈ table, r.2.lo ≤ r.2.hi) (o : String) :
    (o, Verdict.above) ∈ flagRows table vals ↔
      ∃ r : Range, (o, r) ∈ table ∧ r.hi < valueOf vals o := by
  unfold flagRows
  constructor
  · intro hmem
    obtain ⟨a, hm, heq⟩ := List.mem_map.mp hmem
    obtain ⟨o', r⟩ := a
    have ho : o' = o := congrArg Prod.fst heq
    have hv : judge (valueOf vals o') r.lo r.hi = Verdict.above := congrArg Prod.snd heq
    rw [ho] at hv
    exact ⟨r, (by rw [← ho]; exact hm), (judge_above_iff (hwf (o', r) hm)).mp hv⟩
  · intro h
    obtain ⟨r, hm, hlt⟩ := h
    refine List.mem_map.mpr ⟨(o, r), hm, ?_⟩
    show (o, judge (valueOf vals o) r.lo r.hi) = (o, Verdict.above)
    rw [(judge_above_iff (hwf (o, r) hm)).mpr hlt]

/-- One extra check never loses its flag when the value rises. -/
theorem extraFlag_mono {lim v v' : Q} (h : v ≤ v') (h1 : extraFlag lim v = true) :
    extraFlag lim v' = true := by
  unfold extraFlag at h1 ⊢
  exact decide_eq_true (Q.lt_of_lt_of_le (of_decide_eq_true h1) h)

/-- The three extra checks never lose a flag when every value rises. -/
theorem extraChecks_mono {table : RangeTable} {vals vals' : String → Q} (h : ∀ o, vals o ≤ vals' o)
    {o : String} (hmem : (o, true) ∈ extraChecks table vals) : (o, true) ∈ extraChecks table vals' := by
  unfold extraChecks at hmem ⊢
  simp only [List.mem_cons, List.not_mem_nil, Prod.mk.injEq] at hmem ⊢
  rcases hmem with ⟨ho, h1⟩ | ⟨ho, h1⟩ | ⟨ho, h1⟩ | hf
  · exact Or.inl ⟨ho, (extraFlag_mono (h "SiO2") h1.symm).symm⟩
  · exact Or.inr (Or.inl ⟨ho, (extraFlag_mono (h "Al2O3") h1.symm).symm⟩)
  · exact Or.inr (Or.inr (Or.inl ⟨ho, (extraFlag_mono (h "B2O3") h1.symm).symm⟩))
  · exact hf.elim

/-- **Theorem 2 (monotonicity, what the potter sees).** When every oxide's value rises, no `above`
warning is lost from the list shown to the potter. -/
theorem limitVerdicts_above_mono {table : RangeTable} {vals vals' : String → Q}
    (hwf : ∀ r ∈ table, r.2.lo ≤ r.2.hi) (h : ∀ o, vals o ≤ vals' o) (o : String)
    (hmem : (o, Verdict.above) ∈ limitVerdicts table vals) :
    (o, Verdict.above) ∈ limitVerdicts table vals' := by
  unfold limitVerdicts at hmem ⊢
  rcases List.mem_append.mp hmem with hl | hr
  · obtain ⟨r, hm, hlt⟩ := (flagRows_above_iff table vals hwf o).mp hl
    exact List.mem_append.mpr (Or.inl ((flagRows_above_iff table vals' hwf o).mpr
      ⟨r, hm, Q.lt_of_lt_of_le hlt (valueOf_mono h o)⟩))
  · obtain ⟨⟨o', b⟩, hmem', heq⟩ := List.mem_filterMap.mp hr
    have hb : b = true := by
      cases hb : b with
      | true => rfl
      | false => rw [hb] at heq; simp at heq
    rw [hb] at heq
    rw [ite_eq_left rfl] at heq
    have ho : o' = o := congrArg Prod.fst (Option.some.inj heq)
    rw [hb, ho] at hmem'
    exact List.mem_append.mpr (Or.inr (List.mem_filterMap.mpr
      ⟨(o, true), extraChecks_mono h hmem', by simp⟩))

/-! ## 3. The deviation -/

/-- **Theorem 3a.** The deviation is never negative. -/
theorem devBelow_nonneg (value lo : Q) : 0 ≤ devBelow value lo := Q.zero_le _
theorem devAbove_nonneg (value hi : Q) : 0 ≤ devAbove value hi := Q.zero_le _

/-- **Theorem 3b.** The deviation is 0 on the limit, and 0 for anything on the safe side of it. -/
theorem devBelow_eq_zero_of_le {value lo : Q} (h : lo ≤ value) : devBelow value lo = 0 := by
  unfold devBelow
  by_cases hlo : 0 < lo
  · rw [ite_eq_left hlo, Q.sub_eq_zero_of_le h, Q.zero_div (Q.pos_iff.mpr hlo)]
  · rw [ite_eq_right hlo]

theorem devAbove_eq_zero_of_le {value hi : Q} (h : value ≤ hi) : devAbove value hi = 0 := by
  unfold devAbove
  by_cases hhi : 0 < hi
  · rw [ite_eq_left hhi, Q.sub_eq_zero_of_le h, Q.zero_div (Q.pos_iff.mpr hhi)]
  · rw [ite_eq_right hhi]

/-- A value strictly past its limit has a strictly positive deviation. -/
theorem devBelow_pos {value lo : Q} (h : value < lo) (hlo : Q.Pos lo) : Q.Pos (devBelow value lo) := by
  unfold devBelow
  rw [ite_eq_left (Q.pos_iff.mp hlo)]
  exact Q.div_pos (Q.pos_iff.mpr (sub_pos_of_lt h)) hlo

theorem devAbove_pos {value hi : Q} (h : hi < value) (hhi : Q.Pos hi) : Q.Pos (devAbove value hi) := by
  unfold devAbove
  rw [ite_eq_left (Q.pos_iff.mp hhi)]
  exact Q.div_pos (Q.pos_iff.mpr (sub_pos_of_lt h)) hhi

/-! ## 4. The overall risk -/

theorem riskScore_pos (l : String) : 1 ≤ riskScore l := by
  unfold riskScore; split <;> omega

theorem riskScore_le_three (l : String) : riskScore l ≤ 3 := by
  unfold riskScore; split <;> omega

theorem maxScore_cons (l : String) (ls : List String) :
    maxScore (l :: ls) = max (riskScore l) (maxScore ls) := rfl

theorem maxScore_le (levels : List String) (s : Nat) (h : ∀ l ∈ levels, riskScore l ≤ s) :
    maxScore levels ≤ s := by
  induction levels with
  | nil => simp [maxScore]
  | cons l ls ih =>
    rw [maxScore_cons]
    have h1 := h l List.mem_cons_self
    have h2 := ih fun x hx => h x (List.mem_cons_of_mem _ hx)
    omega

theorem maxScore_ge_mem {levels : List String} {l : String} (h : l ∈ levels) :
    riskScore l ≤ maxScore levels := by
  induction levels with
  | nil => cases h
  | cons a as ih =>
    rcases List.mem_cons.mp h with he | hm
    · rw [he, maxScore_cons]; exact Nat.le_max_left _ _
    · exact Nat.le_trans (ih hm) (Nat.le_max_right _ _)

theorem maxScore_attained {levels : List String} (hne : levels ≠ []) :
    ∃ l ∈ levels, riskScore l = maxScore levels := by
  induction levels with
  | nil => exact absurd rfl hne
  | cons a as ih =>
    cases as with
    | nil =>
      refine ⟨a, List.mem_cons_self, ?_⟩
      rw [maxScore_cons]
      show riskScore a = max (riskScore a) 0
      omega
    | cons b bs =>
      have h := ih (by simp)
      cases Nat.lt_or_ge (riskScore a) (maxScore (b :: bs)) with
      | inl hlt =>
        obtain ⟨l, hm, heq⟩ := h
        refine ⟨l, List.mem_cons_of_mem _ hm, ?_⟩
        rw [maxScore_cons, heq]
        omega
      | inr hge =>
        refine ⟨a, List.mem_cons_self, ?_⟩
        rw [maxScore_cons]
        omega

theorem maxScore_pos {levels : List String} (h : levels ≠ []) : 1 ≤ maxScore levels := by
  cases levels with
  | nil => exact absurd rfl h
  | cons l ls =>
    rw [maxScore_cons]
    exact Nat.le_trans (riskScore_pos l) (Nat.le_max_left _ _)

theorem levelOfScore_score {n : Nat} (h1 : 1 ≤ n) (h3 : n ≤ 3) : riskScore (levelOfScore n) = n := by
  have hn : n = 1 ∨ n = 2 ∨ n = 3 := by omega
  rcases hn with h | h
  · rw [h]; rfl
  · rcases h with h | h
    · rw [h]; rfl
    · rw [h]; rfl

/-- On a non-empty list the overall risk's score is the highest score present. -/
theorem overallRisk_score {levels : List String} (h : levels ≠ []) :
    riskScore (overallRisk levels) = maxScore levels := by
  cases levels with
  | nil => exact absurd rfl h
  | cons l ls =>
    show riskScore (levelOfScore (maxScore (l :: ls))) = maxScore (l :: ls)
    exact levelOfScore_score (maxScore_pos (List.cons_ne_nil l ls))
      (maxScore_le _ _ fun x _ => riskScore_le_three x)

theorem overallRisk_back {levels : List String} (h : levels ≠ []) :
    levelOfScore (riskScore (overallRisk levels)) = overallRisk levels := by
  cases levels with
  | nil => exact absurd rfl h
  | cons l ls =>
    show levelOfScore (riskScore (levelOfScore (maxScore (l :: ls)))) = levelOfScore (maxScore (l :: ls))
    rw [levelOfScore_score (maxScore_pos (List.cons_ne_nil l ls))
      (maxScore_le _ _ fun x _ => riskScore_le_three x)]

/-- **Theorem 4a.** The overall risk never falls when a defect is added. -/
theorem overallRisk_mono (d : String) (levels : List String) :
    riskScore (overallRisk levels) ≤ riskScore (overallRisk (d :: levels)) := by
  cases levels with
  | nil =>
    have h := overallRisk_score (levels := [d]) (List.cons_ne_nil d [])
    have hp := riskScore_pos d
    rw [h, maxScore_cons]
    show (1 : Nat) ≤ max (riskScore d) 0
    omega
  | cons l ls =>
    rw [overallRisk_score (List.cons_ne_nil l ls), overallRisk_score (List.cons_ne_nil d (l :: ls))]
    simp only [maxScore_cons]
    omega

/-- **Theorem 4b.** The overall risk is the highest level present, whenever the top level is one
of the three names. -/
theorem overallRisk_top {levels : List String} {top : String} (hmem : top ∈ levels)
    (hcan : top = "low" ∨ top = "medium" ∨ top = "high")
    (h : ∀ l ∈ levels, riskScore l ≤ riskScore top) : overallRisk levels = top := by
  have hne : levels ≠ [] := fun hc => absurd (hc ▸ hmem) List.not_mem_nil
  have hmax : maxScore levels = riskScore top :=
    Nat.le_antisymm (maxScore_le levels _ h) (maxScore_ge_mem hmem)
  have hscore := overallRisk_score hne
  rw [hmax] at hscore
  rw [← overallRisk_back hne, hscore]
  rcases hcan with h1 | h2
  · rw [h1]; rfl
  · rcases h2 with h2 | h3
    · rw [h2]; rfl
    · rw [h3]; rfl

/-- The empty list is "low". -/
theorem overallRisk_nil : overallRisk [] = "low" := rfl

/-- An unknown level counts as "low". -/
theorem overallRisk_unknown_is_low (l : String) (h : l ≠ "low" ∧ l ≠ "medium" ∧ l ≠ "high") :
    overallRisk [l] = "low" := by
  have hr : riskScore l = 1 := by
    unfold riskScore
    split
    all_goals first | rfl | simp_all
  show levelOfScore (maxScore [l]) = "low"
  rw [maxScore_cons, hr]
  rfl

/-- Case matters: "LOW" is not a level, so it counts as "low" by the unknown rule. -/
theorem overallRisk_uppercase : overallRisk ["LOW"] = "low" := by decide

/-- The highest present wins. -/
theorem overallRisk_examples :
    overallRisk ["high", "low", "medium"] = "high" ∧
    overallRisk ["low", "medium"] = "medium" ∧
    overallRisk ["unknown", "medium"] = "medium" ∧
    overallRisk ["medium", "unknown"] = "medium" := by
  decide

/-! ## 5. The cone table -/

/-- `Q.mkQ a b ≤ Q.mkQ c d` without evaluating a gcd: a natural-number inequality whenever both
denominators are non-zero, and the zero cases spelled out. -/
theorem mkQ_le_mkQ_iff0 (a b c d : Nat) :
    Q.mkQ a b ≤ Q.mkQ c d ↔ (b = 0 ∨ (d ≠ 0 ∧ a * d ≤ c * b) ∨ (d = 0 ∧ a = 0)) := by
  by_cases hb : b = 0
  · subst hb
    have h0 : Q.mkQ a 0 = 0 := rfl
    rw [h0]
    exact ⟨fun _ => Or.inl rfl, fun _ => Q.zero_le _⟩
  · have hb' : 0 < b := Nat.pos_of_ne_zero hb
    by_cases hd : d = 0
    · subst hd
      have hz : Q.mkQ c 0 = 0 := rfl
      rw [hz]
      constructor
      · intro hle
        have hzero : Q.mkQ a b = 0 := Q.le_antisymm hle (Q.zero_le _)
        have hnpos : ¬ Q.Pos (Q.mkQ a b) := Q.zero_iff.mp hzero
        have hna : ¬ 0 < a := fun hp => hnpos ((Q.pos_mkQ_iff hb).mpr hp)
        exact Or.inr (Or.inr ⟨rfl, Nat.eq_zero_of_not_pos hna⟩)
      · rintro (hb0 | ⟨hne, _⟩ | ⟨_, ha⟩)
        · exact absurd hb0 hb
        · exact absurd rfl hne
        · subst ha
          rw [Q.mkQ_zero hb]
          exact Q.le_refl 0
    · have hd' : 0 < d := Nat.pos_of_ne_zero hd
      rw [Q.mkQ_le_mkQ hb' hd']
      simp [hb, hd]

/-- Every row of every cone table, and of the default, is well-formed: lower limit ≤ upper limit.
This is the inequality the theorems above assume, checked for the declared numbers. -/
theorem tables_wellformed :
    (∀ e ∈ coneTables, ∀ r ∈ e.2, r.2.lo ≤ r.2.hi) ∧ (∀ r ∈ defaultTable, r.2.lo ≤ r.2.hi) := by
  set_option maxHeartbeats 2000000 in
  decide

/-- Every table has at least one row, so `findTable` never answers an empty table. -/
theorem tables_nonempty : ∀ e ∈ coneTables, ¬ e.2.isEmpty := by decide

/-- A key that is not one of the table's keys finds no row. -/
theorem findTable_eq_none_of_not_mem {key : Str} (h : key ∉ tableKeys) : findTable key = none := by
  have hf : List.find? (fun e => decide (e.fst = key)) coneTables = none :=
    List.find?_eq_none.mpr fun e he hp => h (List.mem_map.mpr ⟨e, he, of_decide_eq_true hp⟩)
  unfold findTable
  rw [hf]

/-- Any table returned by `findTable` is well-formed (`lo ≤ hi`). -/
theorem findTable_wellformed {key : Str} {t : RangeTable} (h : findTable key = some t) :
    ∀ r ∈ t, r.2.lo ≤ r.2.hi := by
  unfold findTable at h
  cases hf : List.find? (fun e => decide (e.1 = key)) coneTables with
  | none => rw [hf] at h; cases h
  | some e =>
    rw [hf] at h
    dsimp only at h
    split at h
    · cases h
    · have ht := Option.some.inj h
      subst ht
      have hmem := List.mem_of_find?_eq_some hf
      exact tables_wellformed.1 e hmem

/-- Helper: `bracketCooler` only returns a well-formed table from `coneTables`. -/
theorem bracketCooler_wellformed : ∀ (fuel : Nat) (c : Cone) (cl : Cone) (t : RangeTable),
    bracketCooler fuel c = some (cl, t) → ∀ r ∈ t, r.2.lo ≤ r.2.hi
  | 0, _, _, _, h => by cases h
  | fuel + 1, c, cl, t, h => by
    unfold bracketCooler at h
    cases hc : coolerNeighbour c with
    | none => rw [hc] at h; cases h
    | some c' =>
      rw [hc] at h; dsimp only at h
      cases hf : findTable (coneKey c') with
      | some t' =>
        rw [hf] at h; dsimp only at h
        have heq := Prod.mk.inj (Option.some.inj h)
        rw [← heq.2]
        exact findTable_wellformed hf
      | none =>
        rw [hf] at h; dsimp only at h
        exact bracketCooler_wellformed fuel c' cl t h

/-- Helper: `bracketHotter` only returns a well-formed table from `coneTables`. -/
theorem bracketHotter_wellformed : ∀ (fuel : Nat) (c : Cone) (ht : Cone) (t : RangeTable),
    bracketHotter fuel c = some (ht, t) → ∀ r ∈ t, r.2.lo ≤ r.2.hi
  | 0, _, _, _, h => by cases h
  | fuel + 1, c, ht, t, h => by
    unfold bracketHotter at h
    cases hh : hotterNeighbour c with
    | none => rw [hh] at h; cases h
    | some c' =>
      rw [hh] at h; dsimp only at h
      cases hf : findTable (coneKey c') with
      | some t' =>
        rw [hf] at h; dsimp only at h
        have heq := Prod.mk.inj (Option.some.inj h)
        rw [← heq.2]
        exact findTable_wellformed hf
      | none =>
        rw [hf] at h; dsimp only at h
        exact bracketHotter_wellformed fuel c' ht t h

private theorem div_two_le_div_two {a b : Q} (h : a ≤ b) : a / 2 ≤ b / 2 := by
  rw [Q.div_def, Q.div_def]
  have h2n : (2 : Q).num = 2 := rfl
  have h2d : (2 : Q).den = 1 := rfl
  rw [h2n, h2d]
  refine (Q.mkQ_le_mkQ (Q.mul_pos' a.den_pos (by decide)) (Q.mul_pos' b.den_pos (by decide))).2 ?_
  have hab : a.num * b.den ≤ b.num * a.den := h
  calc (a.num * 1) * (b.den * 2) = (a.num * b.den) * 2 := by ac_rfl
    _ ≤ (b.num * a.den) * 2 := Nat.mul_le_mul_right 2 hab
    _ = (b.num * 1) * (a.den * 2) := by ac_rfl

private theorem lookupRow_wellformed {row : RangeTable} (hwf : ∀ r ∈ row, r.2.lo ≤ r.2.hi)
    {ox : String} {rng : Range} (h : lookupRow row ox = some rng) : rng.lo ≤ rng.hi := by
  unfold lookupRow at h
  cases hf : List.find? (fun e => decide (e.1 = ox)) row with
  | none => rw [hf] at h; cases h
  | some e =>
    rw [hf] at h
    have heq := Option.some.inj h
    rw [← heq]
    exact hwf e (List.mem_of_find?_eq_some hf)

/-- The rounded midpoint of two well-formed rows is well-formed (`lo ≤ hi` for every oxide). -/
theorem midpoint_wellformed {t1 t2 : RangeTable}
    (h1 : ∀ r ∈ t1, r.2.lo ≤ r.2.hi) (h2 : ∀ r ∈ t2, r.2.lo ≤ r.2.hi) :
    ∀ r ∈ midpoint t1 t2, r.2.lo ≤ r.2.hi := by
  intro r hr
  unfold midpoint at hr
  rcases List.mem_append.mp hr with hl | hrt
  · obtain ⟨⟨ox, r1⟩, hm1, heq⟩ := List.mem_map.mp hl
    have hwf1 := h1 (ox, r1) hm1
    dsimp only at heq
    cases hlu : lookupRow t2 ox with
    | none =>
      rw [hlu] at heq; subst heq; exact hwf1
    | some r2 =>
      rw [hlu] at heq; subst heq
      have hwf2 := lookupRow_wellformed h2 hlu
      exact Q.round4_mono (div_two_le_div_two (add_le_add_both hwf1 hwf2))
  · exact h2 r (List.mem_filter.mp hrt).1

/-- Every table resolved by `resolveWhole` is well-formed (`lo ≤ hi`). -/
theorem resolveWhole_wellformed (c : Cone) : ∀ r ∈ (resolveWhole c).table, r.2.lo ≤ r.2.hi := by
  unfold resolveWhole
  cases hf : findTable (coneKey c) with
  | some t =>
    dsimp only
    exact findTable_wellformed hf
  | none =>
    dsimp only
    cases hbc : bracketCooler 65 c with
    | some p1 =>
      cases hbh : bracketHotter 65 c with
      | some p2 =>
        dsimp only
        exact midpoint_wellformed
          (bracketCooler_wellformed 65 c p1.1 p1.2 hbc)
          (bracketHotter_wellformed 65 c p2.1 p2.2 hbh)
      | none =>
        dsimp only
        exact bracketCooler_wellformed 65 c p1.1 p1.2 hbc
    | none =>
      cases hbh : bracketHotter 65 c with
      | some p2 =>
        dsimp only
        exact bracketHotter_wellformed 65 c p2.1 p2.2 hbh
      | none =>
        dsimp only
        exact tables_wellformed.2

/-- Every table resolved by `resolveLimits` / `resolveTable` is well-formed (`lo ≤ hi`), for any
cone text. -/
theorem resolveTable_wellformed (cone : Str) : ∀ r ∈ resolveTable cone, r.2.lo ≤ r.2.hi := by
  unfold resolveTable resolveLimits
  cases hp : parseCone cone with
  | none => exact tables_wellformed.2
  | some c =>
    dsimp only
    cases hh : c.half with
    | false => exact resolveWhole_wellformed c
    | true =>
      cases hc : coolerNeighbour c with
      | none => exact tables_wellformed.2
      | some cl =>
        cases hht : hotterNeighbour c with
        | none => exact tables_wellformed.2
        | some ht =>
          dsimp only [Bool.not_true, ite_false]
          by_cases hsrc : (resolveWhole cl).source = (resolveWhole ht).source
          · rw [ite_eq_left hsrc]; exact resolveWhole_wellformed cl
          · rw [ite_eq_right hsrc]
            exact midpoint_wellformed (resolveWhole_wellformed cl) (resolveWhole_wellformed ht)

/-- **Theorem 5a.** An unparsed / invalid cone text gives `defaultTable` and source `"default:cone_10"`. -/
theorem resolveTable_default_of_none {cone : Str} (h : parseCone cone = none) :
    resolveTable cone = defaultTable ∧ (resolveLimits cone).source = "default:cone_10" := by
  unfold resolveTable resolveLimits
  rw [h]
  exact ⟨rfl, rfl⟩

/-- **Theorem 5b.** A whole cone whose own key is in the table gets its own row. -/
theorem resolveTable_own {cone : Str} {c : Cone} {t : RangeTable}
    (hp : parseCone cone = some c) (hh : c.half = false) (hf : findTable (coneKey c) = some t) :
    resolveTable cone = t ∧ (resolveLimits cone).source = String.ofList (coneKey c) := by
  unfold resolveTable resolveLimits
  rw [hp]
  simp only [hh, Bool.not_false, ite_true]
  unfold resolveWhole
  rw [hf]
  exact ⟨rfl, rfl⟩

/-- Closed-interval edge behaviour for the combined-alkali bounds `[0.1, 0.5]`: both endpoints are
`ok`, strictly inside `(0, 0.1)` is `below`, strictly above `0.5` is `above`, and `0` is `ok`. -/
theorem judge_knao_edges :
    judge 0 (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok ∧
    judge (Q.mkQ 1 10) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok ∧
    judge (Q.mkQ 1 2) (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.ok ∧
    (∀ v : Q, 0 < v → v < Q.mkQ 1 10 → judge v (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.below) ∧
    (∀ v : Q, Q.mkQ 1 2 < v → judge v (Q.mkQ 1 10) (Q.mkQ 1 2) = Verdict.above) := by
  have hle : Q.mkQ 1 10 ≤ Q.mkQ 1 2 := by decide
  refine ⟨judge_zero _ _, judge_at_lo _ _ hle, judge_at_hi _ _ hle, ?_, ?_⟩
  · intro v hp hlt
    exact judge_below_iff.mpr ⟨hp, hlt⟩
  · intro v hgt
    exact (judge_above_iff hle).mpr hgt

theorem mkCone_bounds {series : ConeSeries} {n : Nat} {half : Bool} {c : Cone}
    (h : mkCone series n half = some c) :
    (c.series = ConeSeries.zero → 1 ≤ c.number ∧ c.number ≤ zeroMax ∧ (c.half = true → c.number < zeroMax)) ∧
    (c.series = ConeSeries.regular → 1 ≤ c.number ∧ c.number ≤ regularMax ∧ (c.half = true → c.number < regularMax)) := by
  unfold mkCone at h
  unfold zeroMax regularMax at *
  dsimp only at h
  cases series with
  | zero =>
    dsimp only at h
    by_cases hbad : n < 1 ∨ 22 < n ∨ (half = true ∧ n = 22)
    · rw [ite_eq_left hbad] at h; cases h
    · rw [ite_eq_right hbad] at h
      have hc := Option.some.inj h; subst hc; dsimp only
      exact ⟨fun _ => ⟨by omega, by omega, fun hh => by simp only [hh, true_and] at hbad; omega⟩,
        fun hs => ConeSeries.noConfusion hs⟩
  | regular =>
    dsimp only at h
    by_cases hbad : n < 1 ∨ 42 < n ∨ (half = true ∧ n = 42)
    · rw [ite_eq_left hbad] at h; cases h
    · rw [ite_eq_right hbad] at h
      have hc := Option.some.inj h; subst hc; dsimp only
      exact ⟨fun hs => ConeSeries.noConfusion hs,
        fun _ => ⟨by omega, by omega, fun hh => by simp only [hh, true_and] at hbad; omega⟩⟩

/-- Every parsed cone lies in its series' Orton bounds (`1..22` for zero series, `1..42` for regular). -/
theorem parseCone_bounds {s : Str} {c : Cone} (h : parseCone s = some c) :
    (c.series = ConeSeries.zero → 1 ≤ c.number ∧ c.number ≤ zeroMax ∧ (c.half = true → c.number < zeroMax)) ∧
    (c.series = ConeSeries.regular → 1 ≤ c.number ∧ c.number ≤ regularMax ∧ (c.half = true → c.number < regularMax)) := by
  unfold parseCone at h
  dsimp only at h
  by_cases hneg : (trimAscii (lowerAll s)).take 4 ≠ ['c', 'o', 'n', 'e'] ∧ (trimAscii (lowerAll s)).head? = some '-'
  · rw [ite_eq_left hneg] at h; cases h
  · rw [ite_eq_right hneg] at h
    cases hsp : splitHalfSuffix (if (trimAscii (lowerAll s)).take 4 = ['c', 'o', 'n', 'e'] then stripChars [' ', '-', '_', '#'] ((trimAscii (lowerAll s)).drop 4) else if (trimAscii (lowerAll s)).head? = some '-' then [] else stripChars [' ', '_', '#'] (trimAscii (lowerAll s))) with
    | mk stem half =>
      rw [hsp] at h
      dsimp only at h
      split at h
      · cases h
      · split at h
        · cases h
        · exact mkCone_bounds h
      · split at h
        · cases h
        · exact mkCone_bounds h

/-- Any input that `parseCone` rejects reads as cone 10. -/
theorem coneNumber_of_none {s : Str} (h : parseCone s = none) : coneNumber s = 10 := by
  unfold coneNumber; rw [h]

/-- Every zero-series cone reads as 0 in `_cone_threshold_number`. -/
theorem coneNumber_of_zero {s : Str} {c : Cone} (h : parseCone s = some c)
    (hz : c.series = ConeSeries.zero) : coneNumber s = 0 := by
  unfold coneNumber; rw [h]; dsimp only; rw [hz]

/-- Every regular-series cone (including half cones) reads as its whole number. -/
theorem coneNumber_of_regular {s : Str} {c : Cone} (h : parseCone s = some c)
    (hr : c.series = ConeSeries.regular) : coneNumber s = c.number := by
  unfold coneNumber; rw [h]; dsimp only; rw [hr]

/-- Every cone number returned by `coneNumber` is either `0` (zero series) or in `1..42`. -/
theorem coneNumber_bounds (s : Str) :
    coneNumber s = 0 ∨ (1 ≤ coneNumber s ∧ coneNumber s ≤ regularMax) := by
  cases hp : parseCone s with
  | none =>
    rw [coneNumber_of_none hp]
    right
    decide
  | some c =>
    have hb := parseCone_bounds hp
    cases hs : c.series with
    | zero =>
      left
      exact coneNumber_of_zero hp hs
    | regular =>
      right
      rw [coneNumber_of_regular hp hs]
      have hr := hb.2 hs
      exact ⟨hr.1, hr.2.1⟩

private theorem char_48_add_ne_zero : ∀ m : Nat, 0 < m → m < 10 → Char.ofNat (48 + m) ≠ '0'
  | 1, _, _ => by decide
  | 2, _, _ => by decide
  | 3, _, _ => by decide
  | 4, _, _ => by decide
  | 5, _, _ => by decide
  | 6, _, _ => by decide
  | 7, _, _ => by decide
  | 8, _, _ => by decide
  | 9, _, _ => by decide
  | 0, hm, _ => by omega
  | _ + 10, _, hlt => by omega

theorem natDigitsAux_head_ne_zero :
    ∀ (fuel m : Nat) (acc : Str), 0 < m → m ≤ fuel →
      ∃ d ds, natDigitsAux fuel m acc = d :: ds ∧ d ≠ '0'
  | 0, m, _, hm, hle => by omega
  | fuel + 1, m, acc, hm, hle => by
    unfold natDigitsAux
    split
    · rename_i hlt
      exact ⟨Char.ofNat (48 + m), acc, rfl, char_48_add_ne_zero m hm hlt⟩
    · rename_i hge
      exact natDigitsAux_head_ne_zero fuel (m / 10) (Char.ofNat (48 + m % 10) :: acc)
        (by omega) (by omega)

theorem natDigits_head_ne_zero {n : Nat} (hn : 1 ≤ n) :
    ∃ d ds, natDigits n = d :: ds ∧ d ≠ '0' := by
  cases n with
  | zero => omega
  | succ m =>
    unfold natDigits
    exact natDigitsAux_head_ne_zero (m + 1) (m + 1) [] (by omega) (Nat.le_refl _)

/-- Canonical keys of a zero-series cone (`cone_0...`) and a regular cone never collide. -/
theorem coneKey_zero_ne_regular {c1 c2 : Cone} (h1 : c1.series = ConeSeries.zero)
    (h2 : c2.series = ConeSeries.regular) (hp : 1 ≤ c2.number) :
    coneKey c1 ≠ coneKey c2 := by
  unfold coneKey coneText
  rw [h1, h2]
  obtain ⟨d, ds, hnat, hd⟩ := natDigits_head_ne_zero hp
  rw [hnat]
  intro heq
  cases hc1 : c1.half <;> cases hc2 : c2.half
  · simp only [hc1, hc2, Bool.false_eq_true, ite_false, List.cons_append, List.nil_append] at heq
    exact hd (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj heq).2).2).2).2).2).1.symm
  · simp only [hc1, hc2, Bool.false_eq_true, ite_false, ite_true, List.cons_append] at heq
    exact hd (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj heq).2).2).2).2).2).1.symm
  · simp only [hc1, hc2, Bool.false_eq_true, ite_false, ite_true, List.cons_append] at heq
    exact hd (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj heq).2).2).2).2).2).1.symm
  · simp only [hc1, hc2, ite_true, List.cons_append] at heq
    exact hd (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj (List.cons.inj heq).2).2).2).2).2).1.symm

/-- For a valid cone, `coneCandidates` holds the single canonical key `[coneKey c]`. -/
theorem coneCandidates_of_some {s : Str} {c : Cone} (h : parseCone s = some c) :
    coneCandidates s = [coneKey c] := by
  unfold coneCandidates; rw [h]

/-- For an invalid cone text, `coneCandidates` is empty. -/
theorem coneCandidates_of_none {s : Str} (h : parseCone s = none) :
    coneCandidates s = [] := by
  unfold coneCandidates; rw [h]

/-- Key edge cases for `coneNumber` (including Security #15789 divergences `"cone 0"`, `"+6"`, `"-6"`,
zero series, half cones, and out-of-range inputs). -/
theorem coneNumber_examples :
    coneNumber [] = 10 ∧
    coneNumber ['c', 'o', 'n', 'e'] = 10 ∧
    coneNumber ['c', 'o', 'n', 'e', ' ', '0'] = 10 ∧
    coneNumber ['0'] = 10 ∧
    coneNumber ['0', '0'] = 10 ∧
    coneNumber ['6'] = 6 ∧
    coneNumber ['+', '6'] = 10 ∧
    coneNumber ['-', '6'] = 10 ∧
    coneNumber ['c', 'o', 'n', 'e', ' ', '-', '6'] = 6 ∧
    coneNumber ['c', 'o', 'n', 'e', ' ', '1', '2'] = 12 ∧
    coneNumber ['C', 'O', 'N', 'E', ' ', '6'] = 6 ∧
    coneNumber ['#', '4'] = 4 ∧
    coneNumber ['0', '4'] = 0 ∧
    coneNumber ['0', '6'] = 0 ∧
    coneNumber ['0', '1', '0'] = 0 ∧
    coneNumber ['0', '2', '2'] = 0 ∧
    coneNumber ['0', '2', '3'] = 10 ∧
    coneNumber ['4', '2'] = 42 ∧
    coneNumber ['4', '3'] = 10 ∧
    coneNumber ['5', '.', '5'] = 5 ∧
    coneNumber ['5', Char.ofNat 189] = 5 ∧
    coneNumber ['5', ' ', '1', '/', '2'] = 5 ∧
    coneNumber ['0', '5', '.', '5'] = 0 ∧
    coneNumber ['6', '.', '0'] = 10 ∧
    coneNumber ['a', 'b', 'c'] = 10 := by
  decide

/-- The declared table, resolved as `core.chemistry.cones.resolve_limits` resolves it on master
(own row, midpoint of bracketing Orton rows, clamp to end row, or `default:cone_10`). -/
theorem resolveTable_examples :
    (resolveLimits ['6']).source = "cone_6" ∧
    (resolveLimits ['C', 'O', 'N', 'E', ' ', '6']).source = "cone_6" ∧
    (resolveLimits ['0', '4']).source = "cone_04" ∧
    (resolveLimits ['0', '6']).source = "clamp:cone_04" ∧
    (resolveLimits ['0', '1', '0']).source = "clamp:cone_04" ∧
    (resolveLimits ['0', '5', '.', '5']).source = "clamp:cone_04" ∧
    (resolveLimits ['4']).source = "midpoint:cone_3+cone_5" ∧
    (resolveLimits ['5', '.', '5']).source = "midpoint:cone_5+cone_6" ∧
    (resolveLimits ['c', 'o', 'n', 'e', ' ', '1', '2']).source = "clamp:cone_11" ∧
    (resolveLimits []).source = "default:cone_10" ∧
    (resolveLimits ['-', '6']).source = "default:cone_10" ∧
    (resolveLimits ['+', '6']).source = "default:cone_10" ∧
    (resolveLimits ['6', '.', '0']).source = "default:cone_10" ∧
    (resolveLimits ['a', 'b', 'c']).source = "default:cone_10" ∧
    resolveTable ['0', '6'] = lookupKey cone04 ∧
    resolveTable ['c', 'o', 'n', 'e', ' ', '1', '2'] = lookupKey cone11 ∧
    resolveTable [] = defaultTable := by
  decide

/-- The cone-10 row and the default table hold the same entries (in a different order), so the
blank-text path and the fallback give the potter the same verdicts. -/
theorem cone10_entries_eq_default :
    (∀ r ∈ lookupKey cone10, r ∈ defaultTable) ∧ (∀ r ∈ defaultTable, r ∈ lookupKey cone10) := by
  decide

end OpenGlaze
