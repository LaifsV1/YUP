/-
  YUP formalisation: abstract congruence closure (notes: Section 8.1).

  The checker decides the side condition of (eq),  t₁ = t₁', ..., tₙ = tₙ' ⊨ t = t',
  by running the state transitions of the notes from (∅, E, ∅) and rewriting t and t'
  with the resulting rules. `acc_sound` shows that whenever this says yes, the
  equation really is entailed (`Entails`, used by the rule `D.byEq`).

  New constants c are fresh term variables: they must not occur in the goal (the set G),
  in E or in R. In the checker they are named `_c_N_`, which no user variable can be.
-/
import YUP.Rules

namespace YUP

/-- s[t ↦ c]: replace every occurrence of l in t with r -/
def Tm.repl : Tm → Tm → Tm → Tm
  | .app f a,  l, r => if Tm.app f a = l then r else .app (f.repl l r) (a.repl l r)
  | .suc t,    l, r => if Tm.suc t = l then r else .suc (t.repl l r)
  | .cons a b, l, r => if Tm.cons a b = l then r else .cons (a.repl l r) (b.repl l r)
  | .pair a b, l, r => if Tm.pair a b = l then r else .pair (a.repl l r) (b.repl l r)
  | t,         l, r => if t = l then r else t

theorem Tm.eval_repl (M : Model) (ρ e : Nat → V) (l r : Tm) (h : l.eval M ρ e = r.eval M ρ e) :
    ∀ t : Tm, (t.repl l r).eval M ρ e = t.eval M ρ e := by
  intro t
  induction t with
  | app f a ihf iha =>
    simp only [Tm.repl]; split
    · next hl => rw [← hl] at h; exact h.symm
    · simp only [Tm.eval, ihf, iha]
  | suc t ih =>
    simp only [Tm.repl]; split
    · next hl => rw [← hl] at h; exact h.symm
    · simp only [Tm.eval, ih]
  | cons a b iha ihb =>
    simp only [Tm.repl]; split
    · next hl => rw [← hl] at h; exact h.symm
    · simp only [Tm.eval, iha, ihb]
  | pair a b iha ihb =>
    simp only [Tm.repl]; split
    · next hl => rw [← hl] at h; exact h.symm
    · simp only [Tm.eval, iha, ihb]
  | _ =>
    simp only [Tm.repl]; split
    · next hl => rw [← hl] at h; exact h.symm
    · rfl

theorem Tm.eval_agree (M : Model) (ρ ρ' e : Nat → V) (t : Tm) :
    (∀ x ∈ t.fvs, ρ x = ρ' x) → t.eval M ρ e = t.eval M ρ' e := by
  induction t with
  | fv x => intro h; exact h x (by simp [Tm.fvs])
  | app f a ihf iha =>
    intro h; simp only [Tm.fvs, List.mem_append] at h
    simp only [Tm.eval, ihf (fun x hx => h x (Or.inl hx)), iha (fun x hx => h x (Or.inr hx))]
  | suc t ih => intro h; simp only [Tm.fvs] at h; simp only [Tm.eval, ih h]
  | cons a b iha ihb =>
    intro h; simp only [Tm.fvs, List.mem_append] at h
    simp only [Tm.eval, iha (fun x hx => h x (Or.inl hx)), ihb (fun x hx => h x (Or.inr hx))]
  | pair a b iha ihb =>
    intro h; simp only [Tm.fvs, List.mem_append] at h
    simp only [Tm.eval, iha (fun x hx => h x (Or.inl hx)), ihb (fun x hx => h x (Or.inr hx))]
  | _ => intros; rfl

abbrev Eqs := List (Tm × Tm)

def fvsE : Eqs → List Nat
  | []          => []
  | (a, b) :: E => a.fvs ++ b.fvs ++ fvsE E

theorem not_mem_fvsE {c : Nat} {a b : Tm} : ∀ {E : Eqs}, c ∉ fvsE E → (a, b) ∈ E →
    c ∉ a.fvs ∧ c ∉ b.fvs
  | [], _, h => nomatch h
  | (a', b') :: E, hc, h => by
    simp only [fvsE, List.mem_append, not_or] at hc
    rcases List.mem_cons.mp h with h | h
    · cases h; exact ⟨hc.1.1, hc.1.2⟩
    · exact not_mem_fvsE hc.2 h

def replAll (E : Eqs) (l r : Tm) : Eqs := E.map (fun p => (p.1.repl l r, p.2.repl l r))

/-- every equation and rule holds -/
def ValidL (M : Model) (ρ e : Nat → V) (E : Eqs) : Prop :=
  ∀ p ∈ E, p.1.eval M ρ e = p.2.eval M ρ e

/-- the transitions of the notes, state (E, R); K only guides the order, so it is left out -/
inductive Step (G : List Nat) : Eqs × Eqs → Eqs × Eqs → Prop where
  /-- (Ext): name a subterm l of E by a new constant c -/
  | ext (E R : Eqs) (l : Tm) (c : Nat) :
      c ∉ G → c ∉ fvsE E → c ∉ fvsE R → c ∉ l.fvs →
      Step G (E, R) (replAll E l (.fv c), (l, .fv c) :: R)
  /-- (Sim): rewrite E with a rule -/
  | sim (E R : Eqs) (l r : Tm) : (l, r) ∈ R → Step G (E, R) (replAll E l r, R)
  /-- (Ori1), (Ori2), (Ori3): turn an equation into a rule, either way round -/
  | ori (E R : Eqs) (a b : Tm) : (a, b) ∈ E → Step G (E, R) (E.erase (a, b), (a, b) :: R)
  | ori' (E R : Eqs) (a b : Tm) : (a, b) ∈ E → Step G (E, R) (E.erase (a, b), (b, a) :: R)
  /-- (Del) -/
  | del (E R : Eqs) (a : Tm) : Step G (E, R) (E.erase (a, a), R)
  /-- (Ded1), (Ded2): two rules for the same left side give an equation -/
  | ded (E R : Eqs) (l c d : Tm) :
      (l, c) ∈ R → (l, d) ∈ R → Step G (E, R) ((c, d) :: E, R.erase (l, c))
  /-- (Col): rewrite the left side of a rule with a C-rule -/
  | col (E R : Eqs) (c d s c' : Tm) :
      (c, d) ∈ R → (s, c') ∈ R → Step G (E, R) (E, (s.repl c d, c') :: R.erase (s, c'))
  /-- (Com): rewrite the right side of a rule with a C-rule -/
  | com (E R : Eqs) (l c d : Tm) :
      (l, c) ∈ R → (c, d) ∈ R → Step G (E, R) (E, (l, d) :: R.erase (l, c))

inductive Steps (G : List Nat) : Eqs × Eqs → Eqs × Eqs → Prop where
  | refl (s : Eqs × Eqs) : Steps G s s
  | step {s s' s'' : Eqs × Eqs} : Step G s s' → Steps G s' s'' → Steps G s s''

/-- rewriting with the rules R (rewrite_reduce in the checker) -/
inductive Rw (R : Eqs) : Tm → Tm → Prop where
  | refl (t : Tm) : Rw R t t
  | step {t u : Tm} (l r : Tm) : (l, r) ∈ R → Rw R (t.repl l r) u → Rw R t u

theorem validL_erase {M : Model} {ρ e : Nat → V} {E : Eqs} (p : Tm × Tm) (h : ValidL M ρ e E) :
    ValidL M ρ e (E.erase p) := fun q hq => h q (List.mem_of_mem_erase hq)

theorem validL_replAll {M : Model} {ρ e : Nat → V} {E : Eqs} {l r : Tm}
    (hlr : l.eval M ρ e = r.eval M ρ e) (h : ValidL M ρ e E) : ValidL M ρ e (replAll E l r) := by
  intro q hq
  simp only [replAll, List.mem_map] at hq
  obtain ⟨p, hp, rfl⟩ := hq
  simp only [Tm.eval_repl M ρ e l r hlr]
  exact h p hp

/-- each transition keeps every equation and rule true, once the new constant is given its value -/
theorem step_valid {G : List Nat} {s s' : Eqs × Eqs} (st : Step G s s') (M : Model) (e : Nat → V) :
    ∀ ρ, ValidL M ρ e s.1 → ValidL M ρ e s.2 →
      ∃ ρ', ValidL M ρ' e s'.1 ∧ ValidL M ρ' e s'.2 ∧ ∀ x ∈ G, ρ' x = ρ x := by
  intro ρ hE hR
  cases st with
  | ext E R l c hG hcE hcR hcl =>
    refine ⟨upd ρ c (l.eval M ρ e), ?_, ?_, ?_⟩
    · -- E with l named c: c is new, so E keeps its value
      have hlc : l.eval M (upd ρ c (l.eval M ρ e)) e = (Tm.fv c).eval M (upd ρ c (l.eval M ρ e)) e := by
        rw [Tm.eval_upd M ρ c _ l e hcl]; simp [Tm.eval, upd]
      apply validL_replAll hlc
      intro p hp
      have := not_mem_fvsE hcE (show (p.1, p.2) ∈ E from hp)
      rw [Tm.eval_upd M ρ c _ p.1 e this.1, Tm.eval_upd M ρ c _ p.2 e this.2]
      exact hE p hp
    · intro p hp
      rcases List.mem_cons.mp hp with h | h
      · subst h; simp only [Tm.eval, upd, ite_true]; exact Tm.eval_upd M ρ c _ l e hcl
      · have := not_mem_fvsE hcR (show (p.1, p.2) ∈ R from h)
        rw [Tm.eval_upd M ρ c _ p.1 e this.1, Tm.eval_upd M ρ c _ p.2 e this.2]
        exact hR p h
    · intro x hx
      have : x ≠ c := fun h => hG (h ▸ hx)
      simp [upd, this]
  | sim E R l r h => exact ⟨ρ, validL_replAll (hR _ h) hE, hR, fun _ _ => rfl⟩
  | ori E R a b h =>
    refine ⟨ρ, validL_erase _ hE, ?_, fun _ _ => rfl⟩
    intro p hp
    rcases List.mem_cons.mp hp with h' | h'
    · subst h'; exact hE _ h
    · exact hR p h'
  | ori' E R a b h =>
    refine ⟨ρ, validL_erase _ hE, ?_, fun _ _ => rfl⟩
    intro p hp
    rcases List.mem_cons.mp hp with h' | h'
    · subst h'; exact (hE _ h).symm
    · exact hR p h'
  | del E R a => exact ⟨ρ, validL_erase _ hE, hR, fun _ _ => rfl⟩
  | ded E R l c d h1 h2 =>
    refine ⟨ρ, ?_, validL_erase _ hR, fun _ _ => rfl⟩
    intro p hp
    rcases List.mem_cons.mp hp with h' | h'
    · subst h'; exact (hR _ h1).symm.trans (hR _ h2)
    · exact hE p h'
  | col E R c d s c' h1 h2 =>
    refine ⟨ρ, hE, ?_, fun _ _ => rfl⟩
    intro p hp
    rcases List.mem_cons.mp hp with h' | h'
    · subst h'; simp only [Tm.eval_repl M ρ e c d (hR _ h1)]; exact hR _ h2
    · exact validL_erase _ hR p h'
  | com E R l c d h1 h2 =>
    refine ⟨ρ, hE, ?_, fun _ _ => rfl⟩
    intro p hp
    rcases List.mem_cons.mp hp with h' | h'
    · subst h'; exact (hR _ h1).trans (hR _ h2)
    · exact validL_erase _ hR p h'

theorem steps_valid {G : List Nat} {s s' : Eqs × Eqs} (st : Steps G s s') (M : Model) (e : Nat → V) :
    ∀ ρ, ValidL M ρ e s.1 → ValidL M ρ e s.2 →
      ∃ ρ', ValidL M ρ' e s'.1 ∧ ValidL M ρ' e s'.2 ∧ ∀ x ∈ G, ρ' x = ρ x := by
  induction st with
  | refl => intro ρ hE hR; exact ⟨ρ, hE, hR, fun _ _ => rfl⟩
  | step st _ ih =>
    intro ρ hE hR
    obtain ⟨ρ1, hE1, hR1, hG1⟩ := step_valid st M e ρ hE hR
    obtain ⟨ρ2, hE2, hR2, hG2⟩ := ih ρ1 hE1 hR1
    exact ⟨ρ2, hE2, hR2, fun x hx => (hG2 x hx).trans (hG1 x hx)⟩

theorem rw_sound {M : Model} {ρ e : Nat → V} {R : Eqs} (hR : ValidL M ρ e R) {t u : Tm}
    (r : Rw R t u) : u.eval M ρ e = t.eval M ρ e := by
  induction r with
  | refl => rfl
  | step l r h _ ih => rw [ih, Tm.eval_repl M ρ e l r (hR _ h)]

/-- The checker's answer is sound: if the closure of E rewrites t and u to the same term,
    then t = u holds in every model of E. -/
theorem acc_sound {G : List Nat} {E0 E R : Eqs} {t u n : Tm}
    (run : Steps G (E0, []) (E, R)) (rt : Rw R t n) (ru : Rw R u n)
    (htG : ∀ x ∈ t.fvs, x ∈ G) (huG : ∀ x ∈ u.fvs, x ∈ G) : Entails E0 t u := by
  intro M ρ e hE0
  obtain ⟨ρ', _, hR, hG⟩ :=
    steps_valid run M e ρ (fun p hp => hE0 p hp) (fun p hp => nomatch hp)
  have h1 := rw_sound hR rt
  have h2 := rw_sound hR ru
  rw [Tm.eval_agree M ρ ρ' e t (fun x hx => (hG x (htG x hx)).symm),
      Tm.eval_agree M ρ ρ' e u (fun x hx => (hG x (huG x hx)).symm), ← h1, ← h2]

end YUP
