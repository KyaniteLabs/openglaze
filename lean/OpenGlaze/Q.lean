/-
Exact nonnegative rationals (`Q`) — the number type of the OpenGlaze spec.

Why not `Rat`: core `Rat` normalises with `Int` division, which the Lean kernel cannot
reduce, so no `decide` can check a `Rat` computation (there is no Mathlib here, and
`native_decide` is forbidden by the axiom audit). `Q` is the same reduced-pair construction
over `Nat`: numerator, positive denominator, coprime, reduced with `Nat.gcd` and `Nat.div`,
both of which the kernel evaluates. Every value is a nonnegative rational; the modelled
chemistry needs nothing else (a recipe has no negative parts).
-/

namespace OpenGlaze

/-- A nonnegative rational `num / den` in lowest terms. -/
structure Q where
  num : Nat
  den : Nat
  den_pos : 0 < den
  reduced : num.Coprime den

instance : Repr Q := ⟨fun q _ => toString q.num ++ "/" ++ toString q.den⟩

namespace Q

theorem ext_num_den : ∀ {p q : Q}, p.num = q.num → p.den = q.den → p = q
  | ⟨_, _, _, _⟩, ⟨_, _, _, _⟩, rfl, rfl => rfl

instance : DecidableEq Q := fun p q =>
  if h : p.num = q.num ∧ p.den = q.den then isTrue (ext_num_den h.1 h.2)
  else isFalse fun e => h ⟨by rw [e], by rw [e]⟩

/-- `ofNat n` is `n / 1`. -/
def ofNat (n : Nat) : Q := ⟨n, 1, Nat.zero_lt_one, Nat.coprime_one_right n⟩

instance : NatCast Q := ⟨ofNat⟩

instance {n : Nat} : OfNat Q n := ⟨ofNat n⟩

theorem ne_of_pos {n : Nat} (h : 0 < n) : n ≠ 0 := by omega

theorem den_ne (q : Q) : q.den ≠ 0 := by
  have := q.den_pos; omega

theorem mul_pos' {a b : Nat} (ha : 0 < a) (hb : 0 < b) : 0 < a * b :=
  (Nat.mul_pos_iff_of_pos_left ha).mpr hb

theorem num_ofNat (n : Nat) : (ofNat n).num = n := rfl

theorem den_ofNat (n : Nat) : (ofNat n).den = 1 := rfl

/-- The rational `n / d`; a zero denominator gives `0`. -/
def mkQ (n d : Nat) : Q :=
  if hd : d = 0 then ofNat 0
  else
    ⟨n / n.gcd d, d / n.gcd d,
      Nat.div_pos (Nat.le_of_dvd (Nat.pos_of_ne_zero hd) (Nat.gcd_dvd_right n d))
        (Nat.gcd_pos_of_pos_right n (Nat.pos_of_ne_zero hd)),
      Nat.coprime_div_gcd_div_gcd (Nat.gcd_pos_of_pos_right n (Nat.pos_of_ne_zero hd))⟩

theorem num_mkQ {n d : Nat} (hd : d ≠ 0) : (mkQ n d).num = n / n.gcd d := by
  rw [mkQ]
  split
  case isTrue h => exact absurd h hd
  case isFalse _ => rfl

theorem den_mkQ {n d : Nat} (hd : d ≠ 0) : (mkQ n d).den = d / n.gcd d := by
  rw [mkQ]
  split
  case isTrue h => exact absurd h hd
  case isFalse _ => rfl

theorem den_pos_mkQ {_n d : Nat} (_hd : d ≠ 0) : 0 < (mkQ _n d).den := (mkQ _n d).den_pos

theorem reduced_mkQ {n d : Nat} (_hd : d ≠ 0) : ((mkQ n d).num).Coprime (mkQ n d).den :=
  (mkQ n d).reduced

/-- Building a value does not change the fraction it denotes. -/
theorem mkQ_sound {n d : Nat} (hd : d ≠ 0) : (mkQ n d).num * d = n * (mkQ n d).den := by
  rw [num_mkQ hd, den_mkQ hd]
  calc (n / n.gcd d) * d
      = (n / n.gcd d) * (n.gcd d * (d / n.gcd d)) := by
        rw [Nat.mul_div_cancel' (Nat.gcd_dvd_right n d)]
    _ = ((n / n.gcd d) * n.gcd d) * (d / n.gcd d) := by ac_rfl
    _ = n * (d / n.gcd d) := by rw [Nat.div_mul_cancel (Nat.gcd_dvd_left n d)]

/-- Lowest terms are unique. -/
theorem unique {n n' d d' : Nat} (hc : n.Coprime d) (hc' : n'.Coprime d')
    (_hd : 0 < d) (hd' : 0 < d') (h : n * d' = n' * d) : n = n' ∧ d = d' := by
  have e1 : d * n' = d' * n := calc
    d * n' = n' * d := Nat.mul_comm _ _
    _ = n * d' := h.symm
    _ = d' * n := Nat.mul_comm _ _
  have e2 : d' * n = d * n' := e1.symm
  have hdd' : d ∣ d' := hc.symm.dvd_of_dvd_mul_right ⟨n', e1.symm⟩
  have hd'd : d' ∣ d := hc'.symm.dvd_of_dvd_mul_right ⟨n, e1⟩
  have hdeq : d = d' := Nat.dvd_antisymm hdd' hd'd
  subst hdeq
  exact ⟨Nat.eq_of_mul_eq_mul_right hd' h, rfl⟩

theorem mkQ_eq_mkQ {n₁ d₁ n₂ d₂ : Nat} (h₁ : 0 < d₁) (h₂ : 0 < d₂) (h : n₁ * d₂ = n₂ * d₁) :
    mkQ n₁ d₁ = mkQ n₂ d₂ := by
  have hd₁ := ne_of_pos h₁
  have hd₂ := ne_of_pos h₂
  have s₁ := mkQ_sound (n := n₁) (d := d₁) hd₁
  have s₂ := mkQ_sound (n := n₂) (d := d₂) hd₂
  have key : (mkQ n₁ d₁).num * (mkQ n₂ d₂).den * (d₁ * d₂)
      = (mkQ n₂ d₂).num * (mkQ n₁ d₁).den * (d₁ * d₂) := by
    calc (mkQ n₁ d₁).num * (mkQ n₂ d₂).den * (d₁ * d₂)
        = ((mkQ n₁ d₁).num * d₁) * ((mkQ n₂ d₂).den * d₂) := by ac_rfl
      _ = (n₁ * (mkQ n₁ d₁).den) * ((mkQ n₂ d₂).den * d₂) := by rw [s₁]
      _ = n₁ * d₂ * ((mkQ n₁ d₁).den * (mkQ n₂ d₂).den) := by ac_rfl
      _ = n₂ * d₁ * ((mkQ n₁ d₁).den * (mkQ n₂ d₂).den) := by rw [h]
      _ = (n₂ * (mkQ n₂ d₂).den) * ((mkQ n₁ d₁).den * d₁) := by ac_rfl
      _ = ((mkQ n₂ d₂).num * d₂) * ((mkQ n₁ d₁).den * d₁) := by rw [s₂]
      _ = (mkQ n₂ d₂).num * (mkQ n₁ d₁).den * (d₁ * d₂) := by ac_rfl
  have cross := Nat.eq_of_mul_eq_mul_right (mul_pos' h₁ h₂) key
  obtain ⟨hn, hdd⟩ :=
    unique (reduced_mkQ hd₁) (reduced_mkQ hd₂) (den_pos_mkQ hd₁) (den_pos_mkQ hd₂) cross
  exact ext_num_den hn hdd

theorem mkQ_eq_iff {n d : Nat} {q : Q} (hd : d ≠ 0) : mkQ n d = q ↔ n * q.den = q.num * d := by
  constructor
  · intro e
    subst e
    exact (mkQ_sound hd).symm
  · intro h
    have s := mkQ_sound (n := n) hd
    have h4 : (mkQ n d).num * q.den * d = q.num * (mkQ n d).den * d := by
      calc (mkQ n d).num * q.den * d = (mkQ n d).num * d * q.den := by ac_rfl
        _ = n * (mkQ n d).den * q.den := by rw [← s]
        _ = n * q.den * (mkQ n d).den := by ac_rfl
        _ = q.num * d * (mkQ n d).den := by rw [h]
        _ = q.num * (mkQ n d).den * d := by ac_rfl
    have cross := Nat.eq_of_mul_eq_mul_right (Nat.pos_of_ne_zero hd) h4
    obtain ⟨hn, hdd⟩ := unique (reduced_mkQ hd) q.reduced (den_pos_mkQ hd) q.den_pos cross
    exact ext_num_den hn hdd

theorem mkQ_self (q : Q) : mkQ q.num q.den = q := (mkQ_eq_iff q.den_ne).mpr rfl

theorem mkQ_zero {d : Nat} (hd : d ≠ 0) : mkQ 0 d = 0 := by
  refine (mkQ_eq_iff hd).2 ?_
  show 0 * 1 = 0 * d
  simp

theorem mkQ_one : mkQ 1 1 = 1 := by
  refine (mkQ_eq_iff (by decide)).2 ?_
  show 1 * 1 = 1 * 1
  rfl

/-! ### Nat identities behind the arithmetic lemmas -/

theorem natKey {a b c e g₁ g₂ n₁ n₂ d₁ d₂ : Nat}
    (hA : a * g₁ = n₁) (hB : b * g₂ = n₂) (hC : c * g₁ = d₁) (hD : e * g₂ = d₂)
    (hg₁ : 0 < g₁) (hg₂ : 0 < g₂) : a * b * (d₁ * d₂) = n₁ * n₂ * (c * e) := by
  refine Nat.eq_of_mul_eq_mul_right (mul_pos' hg₁ hg₂) ?_
  calc a * b * (d₁ * d₂) * (g₁ * g₂)
      = (a * g₁) * (b * g₂) * (d₁ * d₂) := by ac_rfl
    _ = n₁ * n₂ * (d₁ * d₂) := by rw [hA, hB]
    _ = n₁ * n₂ * ((c * g₁) * (e * g₂)) := by rw [hC, hD]
    _ = n₁ * n₂ * (c * e) * (g₁ * g₂) := by ac_rfl

theorem natKeyAdd {a b c e g₁ g₂ n₁ n₂ d₁ d₂ : Nat}
    (hA : a * g₁ = n₁) (hB : b * g₂ = n₂) (hC : c * g₁ = d₁) (hD : e * g₂ = d₂)
    (hg₁ : 0 < g₁) (hg₂ : 0 < g₂) :
    (a * e + b * c) * (d₁ * d₂) = (n₁ * d₂ + n₂ * d₁) * (c * e) := by
  refine Nat.eq_of_mul_eq_mul_right (mul_pos' hg₁ hg₂) ?_
  calc (a * e + b * c) * (d₁ * d₂) * (g₁ * g₂)
      = ((a * g₁) * (e * g₂) + (b * g₂) * (c * g₁)) * (d₁ * d₂) := by
        simp only [Nat.add_mul]; ac_rfl
    _ = (n₁ * d₂ + n₂ * d₁) * (d₁ * d₂) := by rw [hA, hB, hC, hD]
    _ = (n₁ * d₂ + n₂ * d₁) * ((c * g₁) * (e * g₂)) := by rw [hC, hD]
    _ = (n₁ * d₂ + n₂ * d₁) * (c * e) * (g₁ * g₂) := by ac_rfl

theorem natKeySub {a b c e g₁ g₂ n₁ n₂ d₁ d₂ : Nat}
    (hA : a * g₁ = n₁) (hB : b * g₂ = n₂) (hC : c * g₁ = d₁) (hD : e * g₂ = d₂)
    (hg₁ : 0 < g₁) (hg₂ : 0 < g₂) :
    (a * e - b * c) * (d₁ * d₂) = (n₁ * d₂ - n₂ * d₁) * (c * e) := by
  refine Nat.eq_of_mul_eq_mul_right (mul_pos' hg₁ hg₂) ?_
  calc (a * e - b * c) * (d₁ * d₂) * (g₁ * g₂)
      = ((a * e - b * c) * (g₁ * g₂)) * (d₁ * d₂) := by ac_rfl
    _ = (a * e * (g₁ * g₂) - b * c * (g₁ * g₂)) * (d₁ * d₂) := by rw [Nat.sub_mul]
    _ = (a * g₁ * (e * g₂) - b * g₂ * (c * g₁)) * (d₁ * d₂) := by ac_rfl
    _ = (n₁ * d₂ - n₂ * d₁) * (d₁ * d₂) := by rw [hA, hB, hC, hD]
    _ = (n₁ * d₂ - n₂ * d₁) * ((c * g₁) * (e * g₂)) := by rw [hC, hD]
    _ = (n₁ * d₂ - n₂ * d₁) * (c * e) * (g₁ * g₂) := by ac_rfl

theorem natSubAdd {a b c : Nat} (h : b ≤ a) : (a - b) * c + b * c = a * c := by
  rw [Nat.sub_mul]
  have := Nat.mul_le_mul_right c h
  omega

theorem natAddSub (a b c : Nat) : (a + b) * c - b * c = a * c := by
  rw [Nat.add_mul]
  omega

theorem natLtIff {a b : Nat} : a < b ↔ a ≤ b ∧ a ≠ b := by
  constructor
  · intro h
    exact ⟨by omega, fun e => by subst e; omega⟩
  · rintro ⟨h1, h2⟩
    omega

/-! ### Arithmetic -/

instance : Add Q := ⟨fun p q => mkQ (p.num * q.den + q.num * p.den) (p.den * q.den)⟩

instance : Mul Q := ⟨fun p q => mkQ (p.num * q.num) (p.den * q.den)⟩

instance : Sub Q := ⟨fun p q => mkQ (p.num * q.den - q.num * p.den) (p.den * q.den)⟩

/-- Division by a value with zero numerator gives `0`. -/
instance : Div Q := ⟨fun p q => mkQ (p.num * q.den) (p.den * q.num)⟩

theorem add_def (p q : Q) : p + q = mkQ (p.num * q.den + q.num * p.den) (p.den * q.den) := rfl

theorem mul_def (p q : Q) : p * q = mkQ (p.num * q.num) (p.den * q.den) := rfl

theorem sub_def (p q : Q) : p - q = mkQ (p.num * q.den - q.num * p.den) (p.den * q.den) := rfl

theorem div_def (p q : Q) : p / q = mkQ (p.num * q.den) (p.den * q.num) := rfl

theorem den_pos_mul (p q : Q) : 0 < p.den * q.den := mul_pos' p.den_pos q.den_pos

theorem mkQ_add_mkQ {n₁ d₁ n₂ d₂ : Nat} (h₁ : 0 < d₁) (h₂ : 0 < d₂) :
    mkQ n₁ d₁ + mkQ n₂ d₂ = mkQ (n₁ * d₂ + n₂ * d₁) (d₁ * d₂) := by
  rw [add_def]
  refine mkQ_eq_mkQ (den_pos_mul _ _) (mul_pos' h₁ h₂) ?_
  rw [num_mkQ (ne_of_pos h₁), num_mkQ (ne_of_pos h₂), den_mkQ (ne_of_pos h₁),
    den_mkQ (ne_of_pos h₂)]
  exact natKeyAdd (Nat.div_mul_cancel (Nat.gcd_dvd_left n₁ d₁))
    (Nat.div_mul_cancel (Nat.gcd_dvd_left n₂ d₂))
    (Nat.div_mul_cancel (Nat.gcd_dvd_right n₁ d₁))
    (Nat.div_mul_cancel (Nat.gcd_dvd_right n₂ d₂))
    (Nat.gcd_pos_of_pos_right n₁ h₁) (Nat.gcd_pos_of_pos_right n₂ h₂)

theorem mkQ_mul_mkQ {n₁ d₁ n₂ d₂ : Nat} (h₁ : 0 < d₁) (h₂ : 0 < d₂) :
    mkQ n₁ d₁ * mkQ n₂ d₂ = mkQ (n₁ * n₂) (d₁ * d₂) := by
  rw [mul_def]
  refine mkQ_eq_mkQ (den_pos_mul _ _) (mul_pos' h₁ h₂) ?_
  rw [num_mkQ (ne_of_pos h₁), num_mkQ (ne_of_pos h₂), den_mkQ (ne_of_pos h₁),
    den_mkQ (ne_of_pos h₂)]
  exact natKey (Nat.div_mul_cancel (Nat.gcd_dvd_left n₁ d₁))
    (Nat.div_mul_cancel (Nat.gcd_dvd_left n₂ d₂))
    (Nat.div_mul_cancel (Nat.gcd_dvd_right n₁ d₁))
    (Nat.div_mul_cancel (Nat.gcd_dvd_right n₂ d₂))
    (Nat.gcd_pos_of_pos_right n₁ h₁) (Nat.gcd_pos_of_pos_right n₂ h₂)

theorem mkQ_sub_mkQ {n₁ d₁ n₂ d₂ : Nat} (h₁ : 0 < d₁) (h₂ : 0 < d₂) :
    mkQ n₁ d₁ - mkQ n₂ d₂ = mkQ (n₁ * d₂ - n₂ * d₁) (d₁ * d₂) := by
  rw [sub_def]
  refine mkQ_eq_mkQ (den_pos_mul _ _) (mul_pos' h₁ h₂) ?_
  rw [num_mkQ (ne_of_pos h₁), num_mkQ (ne_of_pos h₂), den_mkQ (ne_of_pos h₁),
    den_mkQ (ne_of_pos h₂)]
  exact natKeySub (Nat.div_mul_cancel (Nat.gcd_dvd_left n₁ d₁))
    (Nat.div_mul_cancel (Nat.gcd_dvd_left n₂ d₂))
    (Nat.div_mul_cancel (Nat.gcd_dvd_right n₁ d₁))
    (Nat.div_mul_cancel (Nat.gcd_dvd_right n₂ d₂))
    (Nat.gcd_pos_of_pos_right n₁ h₁) (Nat.gcd_pos_of_pos_right n₂ h₂)

theorem mkQ_div_mkQ {n₁ d₁ n₂ d₂ : Nat} (h₁ : 0 < d₁) (h₂ : 0 < d₂) (hn : 0 < n₂) :
    mkQ n₁ d₁ / mkQ n₂ d₂ = mkQ (n₁ * d₂) (d₁ * n₂) := by
  rw [div_def]
  have hn' : 0 < (mkQ n₂ d₂).num := by
    rw [num_mkQ (ne_of_pos h₂)]
    exact Nat.div_pos (Nat.le_of_dvd hn (Nat.gcd_dvd_left n₂ d₂))
      (Nat.gcd_pos_of_pos_right n₂ h₂)
  refine mkQ_eq_mkQ (mul_pos' (den_pos_mkQ (ne_of_pos h₁)) hn') (mul_pos' h₁ hn) ?_
  rw [num_mkQ (ne_of_pos h₁), num_mkQ (ne_of_pos h₂), den_mkQ (ne_of_pos h₁),
    den_mkQ (ne_of_pos h₂)]
  exact natKey (Nat.div_mul_cancel (Nat.gcd_dvd_left n₁ d₁))
    (Nat.div_mul_cancel (Nat.gcd_dvd_right n₂ d₂))
    (Nat.div_mul_cancel (Nat.gcd_dvd_right n₁ d₁))
    (Nat.div_mul_cancel (Nat.gcd_dvd_left n₂ d₂))
    (Nat.gcd_pos_of_pos_right n₁ h₁) (Nat.gcd_pos_of_pos_right n₂ h₂)

/-! ### Order -/

instance : LE Q := ⟨fun p q => p.num * q.den ≤ q.num * p.den⟩

instance : LT Q := ⟨fun p q => p.num * q.den < q.num * p.den⟩

theorem le_def (p q : Q) : p ≤ q ↔ p.num * q.den ≤ q.num * p.den := Iff.rfl

theorem lt_def (p q : Q) : p < q ↔ p.num * q.den < q.num * p.den := Iff.rfl

instance (p q : Q) : Decidable (p ≤ q) :=
  decidable_of_iff (p.num * q.den ≤ q.num * p.den) (le_def p q)

instance (p q : Q) : Decidable (p < q) :=
  decidable_of_iff (p.num * q.den < q.num * p.den) (lt_def p q)

theorem mkQ_le_mkQ {n₁ d₁ n₂ d₂ : Nat} (h₁ : 0 < d₁) (h₂ : 0 < d₂) :
    mkQ n₁ d₁ ≤ mkQ n₂ d₂ ↔ n₁ * d₂ ≤ n₂ * d₁ := by
  have hd₁ := ne_of_pos h₁
  have hd₂ := ne_of_pos h₂
  have s₁ := mkQ_sound (n := n₁) (d := d₁) hd₁
  have s₂ := mkQ_sound (n := n₂) (d := d₂) hd₂
  constructor
  · intro h
    refine Nat.le_of_mul_le_mul_right ?_ (den_pos_mul (mkQ n₁ d₁) (mkQ n₂ d₂))
    calc n₁ * d₂ * ((mkQ n₁ d₁).den * (mkQ n₂ d₂).den)
        = (n₁ * (mkQ n₁ d₁).den) * (d₂ * (mkQ n₂ d₂).den) := by ac_rfl
      _ = ((mkQ n₁ d₁).num * d₁) * (d₂ * (mkQ n₂ d₂).den) := by rw [s₁]
      _ = ((mkQ n₁ d₁).num * (mkQ n₂ d₂).den) * (d₁ * d₂) := by ac_rfl
      _ ≤ ((mkQ n₂ d₂).num * (mkQ n₁ d₁).den) * (d₁ * d₂) := Nat.mul_le_mul_right _ h
      _ = ((mkQ n₂ d₂).num * d₂) * ((mkQ n₁ d₁).den * d₁) := by ac_rfl
      _ = (n₂ * (mkQ n₂ d₂).den) * ((mkQ n₁ d₁).den * d₁) := by rw [s₂]
      _ = n₂ * d₁ * ((mkQ n₁ d₁).den * (mkQ n₂ d₂).den) := by ac_rfl
  · intro h
    refine (le_def _ _).2 ?_
    refine Nat.le_of_mul_le_mul_right ?_ (mul_pos' h₁ h₂)
    calc (mkQ n₁ d₁).num * (mkQ n₂ d₂).den * (d₁ * d₂)
        = ((mkQ n₁ d₁).num * d₁) * ((mkQ n₂ d₂).den * d₂) := by ac_rfl
      _ = (n₁ * (mkQ n₁ d₁).den) * ((mkQ n₂ d₂).den * d₂) := by rw [s₁]
      _ = n₁ * d₂ * ((mkQ n₁ d₁).den * (mkQ n₂ d₂).den) := by ac_rfl
      _ ≤ n₂ * d₁ * ((mkQ n₁ d₁).den * (mkQ n₂ d₂).den) := Nat.mul_le_mul_right _ h
      _ = (n₂ * (mkQ n₂ d₂).den) * ((mkQ n₁ d₁).den * d₁) := by ac_rfl
      _ = ((mkQ n₂ d₂).num * d₂) * ((mkQ n₁ d₁).den * d₁) := by rw [s₂]
      _ = (mkQ n₂ d₂).num * (mkQ n₁ d₁).den * (d₁ * d₂) := by ac_rfl

theorem mkQ_eq_mk_iff {n₁ d₁ n₂ d₂ : Nat} (h₁ : 0 < d₁) (h₂ : 0 < d₂) :
    mkQ n₁ d₁ = mkQ n₂ d₂ ↔ n₁ * d₂ = n₂ * d₁ := by
  constructor
  · intro e
    have ha : mkQ n₁ d₁ ≤ mkQ n₂ d₂ := by rw [e]; exact Nat.le_refl _
    have hb : mkQ n₂ d₂ ≤ mkQ n₁ d₁ := by rw [e]; exact Nat.le_refl _
    have h3 : n₁ * d₂ ≤ n₂ * d₁ := (mkQ_le_mkQ h₁ h₂).1 ha
    have h4 : n₂ * d₁ ≤ n₁ * d₂ := (mkQ_le_mkQ h₂ h₁).1 hb
    omega
  · exact mkQ_eq_mkQ h₁ h₂

theorem ext {p q : Q} (h : p.num * q.den = q.num * p.den) : p = q :=
  ext_num_den (unique p.reduced q.reduced p.den_pos q.den_pos h).1
    (unique p.reduced q.reduced p.den_pos q.den_pos h).2

theorem le_antisymm {p q : Q} (h₁ : p ≤ q) (h₂ : q ≤ p) : p = q := by
  have a : p.num * q.den ≤ q.num * p.den := h₁
  have b : q.num * p.den ≤ p.num * q.den := h₂
  exact ext (by omega)

theorem le_of_lt {p q : Q} (h : p < q) : p ≤ q := (le_def p q).2 (by
  have h' := (lt_def p q).1 h; omega)

theorem lt_irrefl (p : Q) : ¬ p < p := by
  rw [lt_def]; omega

theorem lt_iff_le_and_ne {p q : Q} : p < q ↔ p ≤ q ∧ p ≠ q := by
  rw [lt_def, le_def]
  constructor
  · intro h
    exact ⟨by omega, fun e => by subst e; omega⟩
  · rintro ⟨h1, h2⟩
    exact (natLtIff).2 ⟨h1, fun he => h2 (ext he)⟩

theorem mkQ_lt_mkQ {n₁ d₁ n₂ d₂ : Nat} (h₁ : 0 < d₁) (h₂ : 0 < d₂) :
    mkQ n₁ d₁ < mkQ n₂ d₂ ↔ n₁ * d₂ < n₂ * d₁ := by
  rw [lt_iff_le_and_ne, mkQ_le_mkQ h₁ h₂, ne_eq, mkQ_eq_mk_iff h₁ h₂, natLtIff]

theorem le_refl (p : Q) : p ≤ p := Nat.le_refl _

theorem le_trans {p q r : Q} (h₁ : p ≤ q) (h₂ : q ≤ r) : p ≤ r :=
  Nat.le_of_mul_le_mul_right
    (calc p.num * r.den * q.den = p.num * q.den * r.den := by ac_rfl
      _ ≤ q.num * p.den * r.den := Nat.mul_le_mul_right _ h₁
      _ = q.num * r.den * p.den := by ac_rfl
      _ ≤ r.num * q.den * p.den := Nat.mul_le_mul_right _ h₂
      _ = r.num * p.den * q.den := by ac_rfl)
    q.den_pos

theorem lt_of_le_of_lt {p q r : Q} (h₁ : p ≤ q) (h₂ : q < r) : p < r :=
  Nat.lt_of_mul_lt_mul_right
    (calc p.num * r.den * q.den = p.num * q.den * r.den := by ac_rfl
      _ ≤ q.num * p.den * r.den := Nat.mul_le_mul_right _ h₁
      _ = q.num * r.den * p.den := by ac_rfl
      _ < r.num * q.den * p.den := (Nat.mul_lt_mul_right p.den_pos).mpr h₂
      _ = r.num * p.den * q.den := by ac_rfl)

theorem lt_of_lt_of_le {p q r : Q} (h₁ : p < q) (h₂ : q ≤ r) : p < r :=
  Nat.lt_of_mul_lt_mul_right
    (calc p.num * r.den * q.den = p.num * q.den * r.den := by ac_rfl
      _ < q.num * p.den * r.den := (Nat.mul_lt_mul_right r.den_pos).mpr h₁
      _ = q.num * r.den * p.den := by ac_rfl
      _ ≤ r.num * q.den * p.den := Nat.mul_le_mul_right _ h₂
      _ = r.num * p.den * q.den := by ac_rfl)

theorem not_lt {p q : Q} : ¬ p < q ↔ q ≤ p := Nat.not_lt

theorem le_total (p q : Q) : p ≤ q ∨ q ≤ p := Nat.le_total _ _

/-! ### Positivity -/

/-- `q > 0` as a statement about the numerator. -/
def Pos (q : Q) : Prop := 0 < q.num

theorem zero_lt {q : Q} : 0 < q ↔ 0 < q.num := by
  rw [lt_def]
  show (0:Nat) * q.den < q.num * 1 ↔ 0 < q.num
  simp

theorem pos_iff {q : Q} : Pos q ↔ 0 < q := (zero_lt).symm

theorem pos_num {q : Q} (h : Pos q) : 0 < q.num := h

theorem zero_le (q : Q) : 0 ≤ q := (le_def 0 q).2 (by
  show (0:Nat) * q.den ≤ q.num * 1
  simp)

theorem pos_mkQ_iff {n d : Nat} (hd : d ≠ 0) : Pos (mkQ n d) ↔ 0 < n := by
  rw [Pos, num_mkQ hd]
  constructor
  · intro h
    rw [← Nat.mul_div_cancel' (Nat.gcd_dvd_left n d)]
    exact (Nat.mul_pos_iff_of_pos_left (Nat.gcd_pos_of_pos_right n (Nat.pos_of_ne_zero hd))).mpr h
  · intro h
    exact Nat.div_pos (Nat.le_of_dvd h (Nat.gcd_dvd_left n d))
      (Nat.gcd_pos_of_pos_right n (Nat.pos_of_ne_zero hd))

theorem pos_ofNat {n : Nat} : Pos (ofNat n) ↔ 0 < n := Iff.rfl

theorem zero_iff {q : Q} : q = 0 ↔ ¬ Pos q := by
  constructor
  · rintro rfl
    intro h
    have h0 : 0 < (0 : Q).num := pos_num h
    have e : (0 : Q).num = 0 := rfl
    omega
  · intro h
    have h0 : ¬ 0 < q.num := h
    have hn : q.num = 0 := by omega
    rw [← mkQ_zero q.den_ne]
    refine Eq.symm ((mkQ_eq_iff q.den_ne).mpr ?_)
    show 0 * q.den = q.num * q.den
    rw [hn]

/-! ### Mixed `mkQ`/`Q` characterisations (no rewriting of the `Q` side needed) -/

theorem mkQ_le {n d : Nat} {q : Q} (hd : 0 < d) : mkQ n d ≤ q ↔ n * q.den ≤ q.num * d := by
  constructor
  · intro h
    exact (mkQ_le_mkQ hd q.den_pos).1 (by rw [mkQ_self q]; exact h)
  · intro h
    rw [← mkQ_self q]
    exact (mkQ_le_mkQ hd q.den_pos).2 h

theorem mkQ_lt {n d : Nat} {q : Q} (hd : 0 < d) : mkQ n d < q ↔ n * q.den < q.num * d := by
  constructor
  · intro h
    exact (mkQ_lt_mkQ hd q.den_pos).1 (by rw [mkQ_self q]; exact h)
  · intro h
    rw [← mkQ_self q]
    exact (mkQ_lt_mkQ hd q.den_pos).2 h

theorem le_mkQ {n d : Nat} {q : Q} (hd : 0 < d) : q ≤ mkQ n d ↔ q.num * d ≤ n * q.den := by
  constructor
  · intro h
    have h' : mkQ q.num q.den ≤ mkQ n d := by rw [mkQ_self q]; exact h
    exact (mkQ_le_mkQ q.den_pos hd).1 h'
  · intro h
    have h' : mkQ q.num q.den ≤ mkQ n d := (mkQ_le_mkQ q.den_pos hd).2 h
    rw [mkQ_self q] at h'
    exact h'

/-! ### Algebra -/

theorem add_comm (p q : Q) : p + q = q + p := by
  rw [← mkQ_self p, ← mkQ_self q, mkQ_add_mkQ p.den_pos q.den_pos,
    mkQ_add_mkQ q.den_pos p.den_pos]
  exact mkQ_eq_mkQ (den_pos_mul p q) (den_pos_mul q p) (by ac_rfl)

theorem add_assoc (p q r : Q) : p + q + r = p + (q + r) := by
  rw [← mkQ_self p, ← mkQ_self q, ← mkQ_self r, mkQ_add_mkQ p.den_pos q.den_pos,
    mkQ_add_mkQ q.den_pos r.den_pos, mkQ_add_mkQ (den_pos_mul p q) r.den_pos,
    mkQ_add_mkQ p.den_pos (den_pos_mul q r)]
  refine mkQ_eq_mkQ (mul_pos' (den_pos_mul p q) r.den_pos)
    (mul_pos' p.den_pos (den_pos_mul q r)) ?_
  simp only [Nat.add_mul]
  ac_rfl

theorem zero_add (p : Q) : 0 + p = p := by
  rw [← mkQ_zero (d := 1) (by decide), ← mkQ_self p, mkQ_add_mkQ (by decide) p.den_pos]
  exact mkQ_eq_mkQ (mul_pos' (by decide) p.den_pos) p.den_pos (by simp)

theorem add_zero (p : Q) : p + 0 = p := by rw [add_comm, zero_add]

theorem mul_comm (p q : Q) : p * q = q * p := by
  rw [← mkQ_self p, ← mkQ_self q, mkQ_mul_mkQ p.den_pos q.den_pos,
    mkQ_mul_mkQ q.den_pos p.den_pos]
  exact mkQ_eq_mkQ (den_pos_mul p q) (den_pos_mul q p) (by ac_rfl)

theorem mul_assoc (p q r : Q) : p * q * r = p * (q * r) := by
  rw [← mkQ_self p, ← mkQ_self q, ← mkQ_self r, mkQ_mul_mkQ p.den_pos q.den_pos,
    mkQ_mul_mkQ q.den_pos r.den_pos, mkQ_mul_mkQ (den_pos_mul p q) r.den_pos,
    mkQ_mul_mkQ p.den_pos (den_pos_mul q r)]
  exact mkQ_eq_mkQ (mul_pos' (den_pos_mul p q) r.den_pos)
    (mul_pos' p.den_pos (den_pos_mul q r)) (by ac_rfl)

theorem one_mul (p : Q) : 1 * p = p := by
  rw [← mkQ_one, ← mkQ_self p, mkQ_mul_mkQ (by decide) p.den_pos]
  exact mkQ_eq_mkQ (mul_pos' (by decide) p.den_pos) p.den_pos (by simp)

theorem mul_one (p : Q) : p * 1 = p := by rw [mul_comm, one_mul]

theorem zero_mul (p : Q) : 0 * p = 0 := by
  rw [← mkQ_zero (d := 1) (by decide), ← mkQ_self p, mkQ_mul_mkQ (by decide) p.den_pos,
    Nat.zero_mul, mkQ_zero (ne_of_pos (mul_pos' (by decide) p.den_pos)), mkQ_zero (by decide)]

theorem mul_zero (p : Q) : p * 0 = 0 := by rw [mul_comm, zero_mul]

theorem mul_add (p q r : Q) : p * (q + r) = p * q + p * r := by
  rw [← mkQ_self p, ← mkQ_self q, ← mkQ_self r, mkQ_add_mkQ q.den_pos r.den_pos,
    mkQ_mul_mkQ p.den_pos (den_pos_mul q r), mkQ_mul_mkQ p.den_pos q.den_pos,
    mkQ_mul_mkQ p.den_pos r.den_pos, mkQ_add_mkQ (den_pos_mul p q) (den_pos_mul p r)]
  refine mkQ_eq_mkQ (mul_pos' p.den_pos (den_pos_mul q r))
    (mul_pos' (den_pos_mul p q) (den_pos_mul p r)) ?_
  rw [Nat.mul_add, Nat.add_mul, Nat.add_mul]
  ac_rfl

theorem add_mul (p q r : Q) : (p + q) * r = p * r + q * r := by
  rw [mul_comm, mul_add, mul_comm r p, mul_comm r q]

theorem sub_self (p : Q) : p - p = 0 := by
  rw [sub_def, Nat.sub_self, mkQ_zero (ne_of_pos (mul_pos' p.den_pos p.den_pos))]

theorem sub_eq_zero_of_le {p q : Q} (h : p ≤ q) : p - q = 0 := by
  have h0 : p.num * q.den ≤ q.num * p.den := h
  rw [sub_def, Nat.sub_eq_zero_of_le h0, mkQ_zero (ne_of_pos (den_pos_mul p q))]

theorem sub_le (p q : Q) : p - q ≤ p := by
  rw [sub_def]
  refine (mkQ_le (den_pos_mul p q)).2 ?_
  calc (p.num * q.den - q.num * p.den) * p.den ≤ p.num * q.den * p.den :=
        Nat.mul_le_mul_right _ (Nat.sub_le _ _)
    _ = p.num * (p.den * q.den) := by ac_rfl

theorem sub_add_cancel {p q : Q} (h : q ≤ p) : p - q + q = p := by
  have h0 : q.num * p.den ≤ p.num * q.den := h
  rw [← mkQ_self p, ← mkQ_self q, mkQ_sub_mkQ p.den_pos q.den_pos,
    mkQ_add_mkQ (den_pos_mul p q) q.den_pos]
  refine mkQ_eq_mkQ (mul_pos' (den_pos_mul p q) q.den_pos) p.den_pos ?_
  calc ((p.num * q.den - q.num * p.den) * q.den + q.num * (p.den * q.den)) * p.den
      = ((p.num * q.den - q.num * p.den) * q.den + (q.num * p.den) * q.den) * p.den := by ac_rfl
    _ = ((p.num * q.den) * q.den) * p.den := by
        rw [natSubAdd (a := p.num * q.den) (b := q.num * p.den) (c := q.den) h0]
    _ = p.num * ((p.den * q.den) * q.den) := by ac_rfl

theorem add_sub_cancel_left (p q : Q) : p + q - q = p := by
  rw [← mkQ_self p, ← mkQ_self q, mkQ_add_mkQ p.den_pos q.den_pos,
    mkQ_sub_mkQ (den_pos_mul p q) q.den_pos]
  refine mkQ_eq_mkQ (mul_pos' (den_pos_mul p q) q.den_pos) p.den_pos ?_
  calc ((p.num * q.den + q.num * p.den) * q.den - q.num * (p.den * q.den)) * p.den
      = ((p.num * q.den + q.num * p.den) * q.den - (q.num * p.den) * q.den) * p.den := by ac_rfl
    _ = ((p.num * q.den) * q.den) * p.den := by rw [natAddSub]
    _ = p.num * ((p.den * q.den) * q.den) := by ac_rfl

/-! ### Division -/

theorem div_self {p : Q} (hp : Pos p) : p / p = 1 := by
  rw [← mkQ_self p, mkQ_div_mkQ p.den_pos p.den_pos (pos_num hp), ← mkQ_one]
  exact mkQ_eq_mkQ (mul_pos' p.den_pos (pos_num hp)) (by decide) (by ac_rfl)

theorem mul_div_cancel {p q : Q} (hq : Pos q) : p * q / q = p := by
  rw [← mkQ_self p, ← mkQ_self q, mkQ_mul_mkQ p.den_pos q.den_pos,
    mkQ_div_mkQ (den_pos_mul p q) q.den_pos (pos_num hq)]
  exact mkQ_eq_mkQ (mul_pos' (den_pos_mul p q) (pos_num hq)) p.den_pos (by ac_rfl)

theorem div_mul_cancel {p q : Q} (hq : Pos q) : p / q * q = p := by
  rw [← mkQ_self p, ← mkQ_self q, mkQ_div_mkQ p.den_pos q.den_pos (pos_num hq),
    mkQ_mul_mkQ (mul_pos' p.den_pos (pos_num hq)) q.den_pos]
  exact mkQ_eq_mkQ (mul_pos' (mul_pos' p.den_pos (pos_num hq)) q.den_pos) p.den_pos (by ac_rfl)

theorem zero_div {q : Q} (hq : Pos q) : 0 / q = 0 := by
  rw [← mkQ_zero (d := 1) (by decide), ← mkQ_self q, mkQ_div_mkQ (by decide) q.den_pos (pos_num hq),
    Nat.zero_mul, mkQ_zero (ne_of_pos (mul_pos' (by decide) (pos_num hq))), mkQ_zero (by decide)]

theorem mul_div_mul_cancel {k p q : Q} (hk : Pos k) (hq : Pos q) : k * p / (k * q) = p / q := by
  rw [← mkQ_self k, ← mkQ_self p, ← mkQ_self q, mkQ_mul_mkQ k.den_pos p.den_pos,
    mkQ_mul_mkQ k.den_pos q.den_pos,
    mkQ_div_mkQ (den_pos_mul k p) (den_pos_mul k q) (mul_pos' (pos_num hk) (pos_num hq)),
    mkQ_div_mkQ p.den_pos q.den_pos (pos_num hq)]
  exact mkQ_eq_mkQ (mul_pos' (den_pos_mul k p) (mul_pos' (pos_num hk) (pos_num hq)))
    (mul_pos' p.den_pos (pos_num hq)) (by ac_rfl)

theorem div_add {p q c : Q} (hc : Pos c) : (p + q) / c = p / c + q / c := by
  rw [← mkQ_self p, ← mkQ_self q, ← mkQ_self c, mkQ_add_mkQ p.den_pos q.den_pos,
    mkQ_div_mkQ (den_pos_mul p q) c.den_pos (pos_num hc), mkQ_div_mkQ p.den_pos c.den_pos (pos_num hc),
    mkQ_div_mkQ q.den_pos c.den_pos (pos_num hc),
    mkQ_add_mkQ (mul_pos' p.den_pos (pos_num hc)) (mul_pos' q.den_pos (pos_num hc))]
  refine mkQ_eq_mkQ (mul_pos' (den_pos_mul p q) (pos_num hc))
    (mul_pos' (mul_pos' p.den_pos (pos_num hc)) (mul_pos' q.den_pos (pos_num hc))) ?_
  simp only [Nat.add_mul]
  ac_rfl

theorem mul_div_assoc {p q c : Q} (hc : Pos c) : p * q / c = p * (q / c) := by
  rw [← mkQ_self p, ← mkQ_self q, ← mkQ_self c, mkQ_mul_mkQ p.den_pos q.den_pos,
    mkQ_div_mkQ (den_pos_mul p q) c.den_pos (pos_num hc), mkQ_div_mkQ q.den_pos c.den_pos (pos_num hc),
    mkQ_mul_mkQ p.den_pos (mul_pos' q.den_pos (pos_num hc))]
  exact mkQ_eq_mkQ (mul_pos' (den_pos_mul p q) (pos_num hc))
    (mul_pos' p.den_pos (mul_pos' q.den_pos (pos_num hc))) (by ac_rfl)

theorem div_mul_assoc {p c r : Q} (hc : Pos c) : p / c * r = p * r / c := by
  rw [← mkQ_self p, ← mkQ_self c, ← mkQ_self r, mkQ_mul_mkQ p.den_pos r.den_pos,
    mkQ_div_mkQ (den_pos_mul p r) c.den_pos (pos_num hc), mkQ_div_mkQ p.den_pos c.den_pos (pos_num hc),
    mkQ_mul_mkQ (mul_pos' p.den_pos (pos_num hc)) r.den_pos]
  exact mkQ_eq_mkQ (mul_pos' (mul_pos' p.den_pos (pos_num hc)) r.den_pos)
    (mul_pos' (den_pos_mul p r) (pos_num hc)) (by ac_rfl)

theorem div_pos {p q : Q} (hp : Pos p) (hq : Pos q) : Pos (p / q) := by
  rw [div_def, pos_mkQ_iff (ne_of_pos (mul_pos' p.den_pos (pos_num hq)))]
  exact mul_pos' (pos_num hp) q.den_pos

theorem mul_pos {p q : Q} (hp : Pos p) (hq : Pos q) : Pos (p * q) := by
  rw [mul_def, pos_mkQ_iff (ne_of_pos (den_pos_mul p q))]
  exact mul_pos' (pos_num hp) (pos_num hq)

theorem add_pos {p q : Q} (hp : Pos p) : Pos (p + q) := by
  rw [add_def, pos_mkQ_iff (ne_of_pos (den_pos_mul p q))]
  have h := mul_pos' (pos_num hp) q.den_pos
  omega

/-! ### Monotonicity -/

theorem add_le_add {p q : Q} (h : p ≤ q) (r : Q) : p + r ≤ q + r := by
  have h0 : p.num * q.den ≤ q.num * p.den := h
  rw [← mkQ_self p, ← mkQ_self q, ← mkQ_self r, mkQ_add_mkQ p.den_pos r.den_pos,
    mkQ_add_mkQ q.den_pos r.den_pos]
  refine (mkQ_le_mkQ (den_pos_mul p r) (den_pos_mul q r)).2 ?_
  have h' := Nat.mul_le_mul_right (r.den * r.den) h0
  rw [Nat.add_mul, Nat.add_mul]
  refine Nat.add_le_add ?_ (by
    have e : r.num * p.den * (q.den * r.den) = r.num * q.den * (p.den * r.den) := by ac_rfl
    omega)
  calc p.num * r.den * (q.den * r.den) = p.num * q.den * (r.den * r.den) := by ac_rfl
    _ ≤ q.num * p.den * (r.den * r.den) := h'
    _ = q.num * r.den * (p.den * r.den) := by ac_rfl

theorem le_of_add_le_add_left {p q r : Q} (h : p + r ≤ q + r) : p ≤ q := by
  rw [← mkQ_self p, ← mkQ_self q, ← mkQ_self r, mkQ_add_mkQ p.den_pos r.den_pos,
    mkQ_add_mkQ q.den_pos r.den_pos] at h
  have h' := (mkQ_le_mkQ (den_pos_mul p r) (den_pos_mul q r)).1 h
  rw [Nat.add_mul, Nat.add_mul] at h'
  have e : r.num * q.den * (p.den * r.den) = r.num * p.den * (q.den * r.den) := by ac_rfl
  rw [e] at h'
  have h'' : p.num * r.den * (q.den * r.den) ≤ q.num * r.den * (p.den * r.den) := by omega
  refine (le_def p q).2 ?_
  refine Nat.le_of_mul_le_mul_right ?_ (mul_pos' r.den_pos r.den_pos)
  calc p.num * q.den * (r.den * r.den) = p.num * r.den * (q.den * r.den) := by ac_rfl
    _ ≤ q.num * r.den * (p.den * r.den) := h''
    _ = q.num * p.den * (r.den * r.den) := by ac_rfl

theorem add_lt_add_left {p q : Q} (h : p < q) (r : Q) : p + r < q + r := by
  rw [lt_iff_le_and_ne]
  refine ⟨add_le_add (le_of_lt h) r, fun he => ?_⟩
  have hq : q + r ≤ p + r := by rw [he]; exact le_refl _
  exact (not_lt).2 (le_of_add_le_add_left hq) h

theorem mul_le_mul_left {k p q : Q} (h : p ≤ q) : k * p ≤ k * q := by
  have h0 : p.num * q.den ≤ q.num * p.den := h
  rw [mul_def, mul_def]
  refine (mkQ_le_mkQ (den_pos_mul k p) (den_pos_mul k q)).2 ?_
  have h' := Nat.mul_le_mul_right (k.num * k.den) h0
  calc (k.num * p.num) * (k.den * q.den) = p.num * q.den * (k.num * k.den) := by ac_rfl
    _ ≤ q.num * p.den * (k.num * k.den) := h'
    _ = (k.num * q.num) * (k.den * p.den) := by ac_rfl

theorem mul_lt_mul_left {k p q : Q} (hk : Pos k) (h : p < q) : k * p < k * q := by
  have h0 : p.num * q.den < q.num * p.den := h
  rw [mul_def, mul_def]
  refine (mkQ_lt_mkQ (den_pos_mul k p) (den_pos_mul k q)).2 ?_
  have h' := (Nat.mul_lt_mul_right (mul_pos' (pos_num hk) k.den_pos)).mpr h0
  calc (k.num * p.num) * (k.den * q.den) = p.num * q.den * (k.num * k.den) := by ac_rfl
    _ < q.num * p.den * (k.num * k.den) := h'
    _ = (k.num * q.num) * (k.den * p.den) := by ac_rfl

theorem le_of_mul_le_mul_left {k p q : Q} (hk : Pos k) (h : k * p ≤ k * q) : p ≤ q := by
  rw [mul_def, mul_def] at h
  have h' := (mkQ_le_mkQ (den_pos_mul k p) (den_pos_mul k q)).1 h
  refine (le_def p q).2 ?_
  refine Nat.le_of_mul_le_mul_right ?_ (mul_pos' (pos_num hk) k.den_pos)
  calc p.num * q.den * (k.num * k.den) = (k.num * p.num) * (k.den * q.den) := by ac_rfl
    _ ≤ (k.num * q.num) * (k.den * p.den) := h'
    _ = q.num * p.den * (k.num * k.den) := by ac_rfl

theorem lt_of_mul_lt_mul_left {k p q : Q} (hk : Pos k) (h : k * p < k * q) : p < q := by
  rw [lt_iff_le_and_ne] at h ⊢
  exact ⟨le_of_mul_le_mul_left hk h.1, fun he => h.2 (by rw [he])⟩

theorem mul_le_mul_right (k : Q) {p q : Q} (h : p ≤ q) : p * k ≤ q * k := by
  rw [mul_comm p k, mul_comm q k]; exact mul_le_mul_left h

theorem mul_lt_mul_right {k p q : Q} (hk : Pos k) (h : p < q) : p * k < q * k := by
  rw [mul_comm p k, mul_comm q k]; exact mul_lt_mul_left hk h

/-! ### Rounding to 4 decimals (`round(x, 4)`, half-to-even) -/

/-- Numerator on the `1/10000` grid for round-half-to-even of `num / den`. -/
def roundHalfEvenNat (num den : Nat) : Nat :=
  let base := num / den
  let rem := num % den
  if 2 * rem < den then base
  else if den < 2 * rem then base + 1
  else if base % 2 = 0 then base else base + 1

/-- Round a nonnegative rational to 4 decimal places (`1/10000` grid), ties to even. -/
def round4 (q : Q) : Q :=
  mkQ (roundHalfEvenNat (10000 * q.num) q.den) 10000

theorem roundHalfEvenNat_zero {den : Nat} (hd : 0 < den) : roundHalfEvenNat 0 den = 0 := by
  unfold roundHalfEvenNat
  simp [Nat.zero_div, Nat.zero_mod, hd]

theorem round4_zero : round4 0 = 0 := by
  unfold round4
  have h0 : (0 : Q).num = 0 := rfl
  have hd : (0 : Q).den = 1 := rfl
  rw [h0, hd, Nat.mul_zero, roundHalfEvenNat_zero Nat.zero_lt_one, mkQ_zero (by decide)]

theorem roundHalfEvenNat_bounds {num den : Nat} (hd : 0 < den) :
    (2 * num < (2 * roundHalfEvenNat num den + 1) * den ∨
      (2 * num = (2 * roundHalfEvenNat num den + 1) * den ∧ roundHalfEvenNat num den % 2 = 0)) ∧
    (2 * roundHalfEvenNat num den * den < 2 * num + den ∨
      (2 * roundHalfEvenNat num den * den = 2 * num + den ∧ roundHalfEvenNat num den % 2 = 0)) := by
  have hdiv : num = den * (num / den) + num % den := (Nat.div_add_mod num den).symm
  have hrem : num % den < den := Nat.mod_lt num hd
  have h2num : 2 * num = 2 * ((num / den) * den) + 2 * (num % den) := by
    calc 2 * num = 2 * (den * (num / den) + num % den) := congrArg (2 * ·) hdiv
      _ = 2 * ((num / den) * den) + 2 * (num % den) := by rw [Nat.mul_add, Nat.mul_comm den (num / den)]
  have hlo0 : 2 * (num / den) * den = 2 * ((num / den) * den) := by ac_rfl
  have hhi0 : (2 * (num / den) + 1) * den = 2 * ((num / den) * den) + den := by
    rw [Nat.add_mul, Nat.one_mul]; ac_rfl
  have hlo1 : 2 * ((num / den) + 1) * den = 2 * ((num / den) * den) + 2 * den := by
    calc 2 * ((num / den) + 1) * den = (2 * (num / den) + 2) * den := by rw [Nat.mul_add]
      _ = 2 * ((num / den) * den) + 2 * den := by rw [Nat.add_mul]; ac_rfl
  have hhi1 : (2 * ((num / den) + 1) + 1) * den = 2 * ((num / den) * den) + 3 * den := by
    calc (2 * ((num / den) + 1) + 1) * den = (2 * (num / den) + 2 + 1) * den := by rfl
      _ = (2 * (num / den) + 2) * den + 1 * den := by rw [Nat.add_mul]
      _ = 2 * ((num / den) * den) + 2 * den + den := by rw [Nat.add_mul, Nat.one_mul]; ac_rfl
      _ = 2 * ((num / den) * den) + 3 * den := by omega
  unfold roundHalfEvenNat
  dsimp only
  by_cases hlt : 2 * (num % den) < den
  · rw [ite_eq_left hlt, h2num, hhi0, hlo0]
    exact ⟨Or.inl (by omega), Or.inl (by omega)⟩
  · rw [ite_eq_right hlt]
    by_cases hgt : den < 2 * (num % den)
    · rw [ite_eq_left hgt, h2num, hhi1, hlo1]
      exact ⟨Or.inl (by omega), Or.inl (by omega)⟩
    · rw [ite_eq_right hgt]
      have htie : 2 * (num % den) = den := by omega
      by_cases heven : (num / den) % 2 = 0
      · rw [ite_eq_left heven, h2num, hhi0, hlo0]
        exact ⟨Or.inr ⟨by omega, heven⟩, Or.inl (by omega)⟩
      · rw [ite_eq_right heven, h2num, hhi1, hlo1]
        have heven1 : (num / den + 1) % 2 = 0 := by omega
        exact ⟨Or.inl (by omega), Or.inr ⟨by omega, heven1⟩⟩

theorem roundHalfEvenNat_mono {n₁ d₁ n₂ d₂ : Nat} (hd₁ : 0 < d₁) (hd₂ : 0 < d₂)
    (h : n₁ * d₂ ≤ n₂ * d₁) : roundHalfEvenNat n₁ d₁ ≤ roundHalfEvenNat n₂ d₂ := by
  by_cases hle : roundHalfEvenNat n₁ d₁ ≤ roundHalfEvenNat n₂ d₂
  · exact hle
  · exfalso
    have hgt : roundHalfEvenNat n₂ d₂ < roundHalfEvenNat n₁ d₁ := Nat.lt_of_not_le hle
    obtain ⟨h2_up, _⟩ := roundHalfEvenNat_bounds (num := n₂) (den := d₂) hd₂
    obtain ⟨_, h1_lo⟩ := roundHalfEvenNat_bounds (num := n₁) (den := d₁) hd₁
    have hmul : 2 * n₁ * d₂ ≤ 2 * n₂ * d₁ := by
      calc 2 * n₁ * d₂ = 2 * (n₁ * d₂) := by ac_rfl
        _ ≤ 2 * (n₂ * d₁) := Nat.mul_le_mul_left 2 h
        _ = 2 * n₂ * d₁ := by ac_rfl
    have hu_raw : 2 * n₂ ≤ (2 * roundHalfEvenNat n₂ d₂ + 1) * d₂ := by
      rcases h2_up with h2a | ⟨h2b, _⟩ <;> omega
    have hl_raw : 2 * roundHalfEvenNat n₁ d₁ * d₁ ≤ 2 * n₁ + d₁ := by
      rcases h1_lo with h1a | ⟨h1b, _⟩ <;> omega
    have hu : 2 * n₂ * d₁ ≤ (2 * roundHalfEvenNat n₂ d₂ + 1) * (d₁ * d₂) := by
      calc 2 * n₂ * d₁ ≤ (2 * roundHalfEvenNat n₂ d₂ + 1) * d₂ * d₁ := Nat.mul_le_mul_right d₁ hu_raw
        _ = (2 * roundHalfEvenNat n₂ d₂ + 1) * (d₁ * d₂) := by ac_rfl
    have hl : (2 * roundHalfEvenNat n₁ d₁ - 1) * (d₁ * d₂) ≤ 2 * n₁ * d₂ := by
      have h1' : (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ ≤ 2 * n₁ := by
        have hsub : (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ + d₁ = 2 * roundHalfEvenNat n₁ d₁ * d₁ := by
          have : 1 ≤ 2 * roundHalfEvenNat n₁ d₁ := by omega
          calc (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ + d₁
              = (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ + 1 * d₁ := by rw [Nat.one_mul]
            _ = (2 * roundHalfEvenNat n₁ d₁ - 1 + 1) * d₁ := (Nat.add_mul _ _ _).symm
            _ = 2 * roundHalfEvenNat n₁ d₁ * d₁ := by rw [Nat.sub_add_cancel this]
        omega
      calc (2 * roundHalfEvenNat n₁ d₁ - 1) * (d₁ * d₂)
          = (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ * d₂ := by ac_rfl
        _ ≤ 2 * n₁ * d₂ := Nat.mul_le_mul_right d₂ h1'
    by_cases hstep : roundHalfEvenNat n₂ d₂ + 1 = roundHalfEvenNat n₁ d₁
    · have heq_coeff : 2 * roundHalfEvenNat n₁ d₁ - 1 = 2 * roundHalfEvenNat n₂ d₂ + 1 := by omega
      rw [heq_coeff] at hl
      have hforce1 : 2 * n₁ * d₂ = (2 * roundHalfEvenNat n₂ d₂ + 1) * (d₁ * d₂) := by omega
      have hforce2 : 2 * n₂ * d₁ = (2 * roundHalfEvenNat n₂ d₂ + 1) * (d₁ * d₂) := by omega
      have hm₁_even : roundHalfEvenNat n₁ d₁ % 2 = 0 := by
        rcases h1_lo with h1a | ⟨_, he1⟩
        · exfalso
          have h1lt : (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ < 2 * n₁ := by
            have hsub : (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ + d₁ = 2 * roundHalfEvenNat n₁ d₁ * d₁ := by
              have : 1 ≤ 2 * roundHalfEvenNat n₁ d₁ := by omega
              calc (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ + d₁
                  = (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ + 1 * d₁ := by rw [Nat.one_mul]
                _ = (2 * roundHalfEvenNat n₁ d₁ - 1 + 1) * d₁ := (Nat.add_mul _ _ _).symm
                _ = 2 * roundHalfEvenNat n₁ d₁ * d₁ := by rw [Nat.sub_add_cancel this]
            omega
          have hlt' : (2 * roundHalfEvenNat n₁ d₁ - 1) * (d₁ * d₂) < 2 * n₁ * d₂ := by
            calc (2 * roundHalfEvenNat n₁ d₁ - 1) * (d₁ * d₂)
                = (2 * roundHalfEvenNat n₁ d₁ - 1) * d₁ * d₂ := by ac_rfl
              _ < 2 * n₁ * d₂ := (Nat.mul_lt_mul_right hd₂).mpr h1lt
          rw [heq_coeff] at hlt'
          omega
        · exact he1
      have hm₂_even : roundHalfEvenNat n₂ d₂ % 2 = 0 := by
        rcases h2_up with h2a | ⟨_, he2⟩
        · exfalso
          have hlt' : 2 * n₂ * d₁ < (2 * roundHalfEvenNat n₂ d₂ + 1) * (d₁ * d₂) := by
            calc 2 * n₂ * d₁ < (2 * roundHalfEvenNat n₂ d₂ + 1) * d₂ * d₁ := (Nat.mul_lt_mul_right hd₁).mpr h2a
              _ = (2 * roundHalfEvenNat n₂ d₂ + 1) * (d₁ * d₂) := by ac_rfl
          omega
        · exact he2
      omega
    · have hm : 2 * roundHalfEvenNat n₂ d₂ + 1 < 2 * roundHalfEvenNat n₁ d₁ - 1 := by omega
      have hlt_mid : (2 * roundHalfEvenNat n₂ d₂ + 1) * (d₁ * d₂) < (2 * roundHalfEvenNat n₁ d₁ - 1) * (d₁ * d₂) :=
        (Nat.mul_lt_mul_right (mul_pos' hd₁ hd₂)).mpr hm
      omega

theorem round4_mono {p q : Q} (h : p ≤ q) : round4 p ≤ round4 q := by
  unfold round4
  refine (mkQ_le_mkQ (by decide) (by decide)).2 ?_
  refine Nat.mul_le_mul_right 10000 ?_
  refine roundHalfEvenNat_mono p.den_pos q.den_pos ?_
  have hpq : p.num * q.den ≤ q.num * p.den := h
  calc (10000 * p.num) * q.den = 10000 * (p.num * q.den) := by ac_rfl
    _ ≤ 10000 * (q.num * p.den) := Nat.mul_le_mul_left 10000 hpq
    _ = (10000 * q.num) * p.den := by ac_rfl

theorem round4_step_bound (q : Q) :
    round4 q ≤ q + mkQ 1 20000 ∧ q ≤ round4 q + mkQ 1 20000 := by
  obtain ⟨hup, hlo⟩ := roundHalfEvenNat_bounds (num := 10000 * q.num) (den := q.den) q.den_pos
  have h2 : 2 * (10000 * q.num) ≤ (2 * roundHalfEvenNat (10000 * q.num) q.den + 1) * q.den := by
    rcases hup with ha | ⟨hb, _⟩ <;> omega
  have hlo' : 2 * roundHalfEvenNat (10000 * q.num) q.den * q.den ≤ 2 * (10000 * q.num) + q.den := by
    rcases hlo with ha | ⟨hb, _⟩ <;> omega
  constructor
  · show mkQ (roundHalfEvenNat (10000 * q.num) q.den) 10000 ≤ q + mkQ 1 20000
    have hq := mkQ_self q
    calc mkQ (roundHalfEvenNat (10000 * q.num) q.den) 10000
        ≤ mkQ (q.num * 20000 + 1 * q.den) (q.den * 20000) := by
          refine (mkQ_le_mkQ (by decide) (mul_pos' q.den_pos (by decide))).2 ?_
          have hmul := Nat.mul_le_mul_right 10000 hlo'
          have hL : roundHalfEvenNat (10000 * q.num) q.den * (q.den * 20000) =
              2 * roundHalfEvenNat (10000 * q.num) q.den * q.den * 10000 := by
            have : 20000 = 2 * 10000 := by decide
            rw [this]; ac_rfl
          have hR : (q.num * 20000 + 1 * q.den) * 10000 = (2 * (10000 * q.num) + q.den) * 10000 := by
            have : 20000 = 2 * 10000 := by decide
            rw [this, Nat.one_mul, Nat.add_mul, Nat.add_mul]; ac_rfl
          rw [hL, hR]; exact hmul
      _ = mkQ q.num q.den + mkQ 1 20000 := (mkQ_add_mkQ q.den_pos (by decide)).symm
      _ = q + mkQ 1 20000 := by rw [hq]
  · show q ≤ mkQ (roundHalfEvenNat (10000 * q.num) q.den) 10000 + mkQ 1 20000
    have hq := mkQ_self q
    calc q = mkQ q.num q.den := hq.symm
      _ ≤ mkQ (roundHalfEvenNat (10000 * q.num) q.den * 20000 + 1 * 10000) (10000 * 20000) := by
          refine (mkQ_le_mkQ q.den_pos (by decide)).2 ?_
          have hmul := Nat.mul_le_mul_right 10000 h2
          have hL : q.num * (10000 * 20000) = 2 * (10000 * q.num) * 10000 := by
            have : 20000 = 2 * 10000 := by decide
            rw [this]; ac_rfl
          have hR : (roundHalfEvenNat (10000 * q.num) q.den * 20000 + 1 * 10000) * q.den =
              (2 * roundHalfEvenNat (10000 * q.num) q.den + 1) * q.den * 10000 := by
            have : 20000 = 2 * 10000 := by decide
            rw [this, Nat.one_mul, Nat.add_mul, Nat.add_mul, Nat.add_mul]; ac_rfl
          rw [hL, hR]; exact hmul
      _ = mkQ (roundHalfEvenNat (10000 * q.num) q.den) 10000 + mkQ 1 20000 :=
          (mkQ_add_mkQ (by decide) (by decide)).symm

theorem round4_grid (m : Nat) : round4 (mkQ m 10000) = mkQ m 10000 := by
  unfold round4
  let q := mkQ m 10000
  have hs : q.num * 10000 = m * q.den := mkQ_sound (by decide)
  have hdiv : 10000 * q.num = m * q.den := by calc 10000 * q.num = q.num * 10000 := Nat.mul_comm _ _
    _ = m * q.den := hs
  have hbase : (10000 * q.num) / q.den = m := by rw [hdiv, Nat.mul_div_left m q.den_pos]
  have hrem : (10000 * q.num) % q.den = 0 := by rw [hdiv, Nat.mul_mod_left]
  have hrh : roundHalfEvenNat (10000 * q.num) q.den = m := by
    unfold roundHalfEvenNat
    dsimp only
    rw [hbase, hrem, Nat.mul_zero, ite_eq_left q.den_pos]
  exact congrArg (fun x => mkQ x 10000) hrh

end Q
