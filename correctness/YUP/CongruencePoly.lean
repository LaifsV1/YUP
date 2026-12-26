/-
  YUP formalisation: abstract congruence closure (notes, Section 8.1) on terms whose names carry
  their types and whose constructors do not (`UTm`), as in the checker.

  `acc_sound`: when the closure of E rewrites t and u to the same term, E entails t = u: the side
  condition of (eq) and (evaluation) in Proofs.lean.
-/
import YUP.Erase
namespace YUP.Ext

abbrev EqSet := List (UTm × UTm)

open Classical in
/-- replace every occurrence of l in t with r -/
noncomputable def UTm.repl : UTm → UTm → UTm → UTm
  | .app f a, l, r => if UTm.app f a = l then r else .app (f.repl l r) (a.repl l r)
  | t, l, r => if t = l then r else t

theorem UTm.eval_repl {A : Alg} {l r : UTm} (h : l.eval A = r.eval A) :
    ∀ t : UTm, (t.repl l r).eval A = t.eval A := by
  intro t
  induction t with
  | app f a ihf iha =>
    simp only [UTm.repl]; split
    · next hl => rw [hl]; exact h.symm
    · simp only [UTm.eval, ihf, iha]
  | _ =>
    simp only [UTm.repl]; split
    · next hl => rw [hl]; exact h.symm
    · rfl

/-- the name x occurs, at any type -/
def UTm.occ (y : Nat) : UTm → Prop
  | .cn x _ => x = y
  | .app a b => a.occ y ∨ b.occ y
  | _ => False

noncomputable def replAll (E : EqSet) (l r : UTm) : EqSet := E.map fun p => (p.1.repl l r, p.2.repl l r)

def Holds (A : Alg) (E : EqSet) : Prop :=
  ∀ p ∈ E, p.1.eval A = p.2.eval A

def NotIn (c : Nat) (E : EqSet) : Prop := ∀ p ∈ E, ¬ p.1.occ c ∧ ¬ p.2.occ c

/-- the transitions of the notes, on the equations E and the rules R; G: names of the goal, not to be reused -/
inductive Step (G : Nat → Prop) : EqSet × EqSet → EqSet × EqSet → Prop where
  | ext {E R E' : EqSet} (l : UTm) (c : Nat) (τ : Ty) : ¬ G c → NotIn c E → NotIn c R → ¬ l.occ c →
      E' = replAll E l (.cn c τ) → Step G (E, R) (E', (l, .cn c τ) :: R)
  | sim {E R E' : EqSet} (l r : UTm) : (l, r) ∈ R → E' = replAll E l r → Step G (E, R) (E', R)
  | ori {E R E' : EqSet} (a b : UTm) : (a, b) ∈ E → (∀ p ∈ E', p ∈ E) → Step G (E, R) (E', (a, b) :: R)
  | ori' {E R E' : EqSet} (a b : UTm) : (a, b) ∈ E → (∀ p ∈ E', p ∈ E) → Step G (E, R) (E', (b, a) :: R)
  | del {E R E' : EqSet} : (∀ p ∈ E', p ∈ E) → Step G (E, R) (E', R)
  | ded {E R R' : EqSet} (l c d : UTm) : (l, c) ∈ R → (l, d) ∈ R → (∀ p ∈ R', p ∈ R) → Step G (E, R) ((c, d) :: E, R')
  | col {E R R' : EqSet} (c d s c' : UTm) : (c, d) ∈ R → (s, c') ∈ R → (∀ p ∈ R', p ∈ R) →
      Step G (E, R) (E, (s.repl c d, c') :: R')
  | com {E R R' : EqSet} (l c d : UTm) : (l, c) ∈ R → (c, d) ∈ R → (∀ p ∈ R', p ∈ R) →
      Step G (E, R) (E, (l, d) :: R')

inductive Steps (G : Nat → Prop) : EqSet × EqSet → EqSet × EqSet → Prop where
  | refl (s) : Steps G s s
  | step {s s' s''} : Step G s s' → Steps G s' s'' → Steps G s s''

/-- rewriting with the rules R -/
inductive Rw (R : EqSet) : UTm → UTm → Prop where
  | refl (t : UTm) : Rw R t t
  | step {t u : UTm} (l r : UTm) : (l, r) ∈ R → Rw R (t.repl l r) u → Rw R t u

theorem Holds.replAll {A : Alg} {E : EqSet} {l r : UTm} (hlr : l.eval A = r.eval A)
    (h : Holds A E) : Holds A (replAll E l r) := by
  intro q hq
  obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hq
  simp only [UTm.eval_repl hlr]; exact h p hp

theorem Holds.cons {A : Alg} {E : EqSet} {a b : UTm} (hab : a.eval A = b.eval A)
    (h : Holds A E) : Holds A ((a, b) :: E) := by
  intro q hq
  rcases List.mem_cons.mp hq with rfl | hq
  · exact hab
  · exact h q hq

open Classical in
/-- the name c, at the type τ, has the value x -/
noncomputable def Alg.setN (A : Alg) (c : Nat) (τ : Ty) (x : A.T) : Alg :=
  { A with cn := fun z σ => if z = c ∧ σ = τ then x else A.cn z σ }

theorem setN_eval {A : Alg} {c τ x} : ∀ t : UTm, ¬ t.occ c → t.eval (A.setN c τ x) = t.eval A
  | .bv _, _ | .con _, _ => rfl
  | .cn z σ, h => by have : z ≠ c := h; simp [UTm.eval, Alg.setN, this]
  | .app a b, h => by
    simp only [UTm.occ, not_or] at h
    have ha := setN_eval (A := A) (τ := τ) (x := x) a h.1
    have hb := setN_eval (A := A) (τ := τ) (x := x) b h.2
    show A.app _ _ = A.app _ _
    rw [ha, hb]

/-- the goal t keeps its value -/
def Keeps (G : Nat → Prop) (A A' : Alg) : Prop :=
  ∃ h : A'.T = A.T, ∀ t : UTm, (∀ x, t.occ x → G x) → cast h (t.eval A') = t.eval A

theorem step_valid {G : Nat → Prop} {s s' : EqSet × EqSet} (st : Step G s s') (A : Alg)
    (hE : Holds A s.1) (hR : Holds A s.2) : ∃ A' : Alg, Holds A' s'.1 ∧ Holds A' s'.2 ∧ Keeps G A A' := by
  have sub : ∀ {R R' : EqSet}, Holds A R → (∀ p ∈ R', p ∈ R) → Holds A R' := fun h hs p hp => h p (hs p hp)
  have same : Keeps G A A := ⟨rfl, fun _ _ => rfl⟩
  cases st with
  | @ext E R _ l c τ hG hcE hcR hcl he =>
    subst he
    have keepE : ∀ {E : EqSet}, NotIn c E → Holds A E → Holds (A.setN c τ (l.eval A)) E := by
      intro E hc h p hp
      rw [setN_eval _ (hc p hp).1, setN_eval _ (hc p hp).2]; exact h p hp
    have hl : l.eval (A.setN c τ (l.eval A)) = (UTm.cn c τ).eval (A.setN c τ (l.eval A)) := by
      rw [setN_eval l hcl]; simp [UTm.eval, Alg.setN]
    exact ⟨_, (keepE hcE hE).replAll hl, .cons hl (keepE hcR hR), rfl,
      fun t ht => setN_eval t fun h => hG (ht c h)⟩
  | sim l r h he => subst he; exact ⟨A, hE.replAll (hR _ h), hR, same⟩
  | ori a b h hs => exact ⟨A, sub hE hs, .cons (hE _ h) hR, same⟩
  | ori' a b h hs => exact ⟨A, sub hE hs, .cons (hE _ h).symm hR, same⟩
  | del hs => exact ⟨A, sub hE hs, hR, same⟩
  | ded l c d h1 h2 hs => exact ⟨A, .cons ((hR _ h1).symm.trans (hR _ h2)) hE, sub hR hs, same⟩
  | col c d s c' h1 h2 hs => exact ⟨A, hE, .cons ((UTm.eval_repl (hR _ h1) s).trans (hR _ h2)) (sub hR hs), same⟩
  | com l c d h1 h2 hs => exact ⟨A, hE, .cons ((hR _ h1).trans (hR _ h2)) (sub hR hs), same⟩

theorem steps_valid {G : Nat → Prop} {s s' : EqSet × EqSet} (st : Steps G s s') : ∀ (A : Alg),
    Holds A s.1 → Holds A s.2 → ∃ A' : Alg, Holds A' s'.1 ∧ Holds A' s'.2 ∧ Keeps G A A' := by
  induction st with
  | refl => intro A hE hR; exact ⟨A, hE, hR, rfl, fun _ _ => rfl⟩
  | step st _ ih =>
    intro A hE hR
    obtain ⟨A1, hE1, hR1, h1, k1⟩ := step_valid st A hE hR
    obtain ⟨A2, hE2, hR2, h2, k2⟩ := ih A1 hE1 hR1
    refine ⟨A2, hE2, hR2, h2.trans h1, fun t ht => ?_⟩
    rw [← k1 t ht, ← k2 t ht, cast_cast]

theorem rw_sound {A : Alg} {R : EqSet} (hR : Holds A R) {t u : UTm} (r : Rw R t u) : u.eval A = t.eval A := by
  induction r with
  | refl => rfl
  | step l r h _ ih => rw [ih, UTm.eval_repl (hR _ h)]

/-- the closure only accepts equations that E entails -/
theorem acc_sound {G : Nat → Prop} {E₀ E R : EqSet} {t u n : UTm} (run : Steps G (E₀, []) (E, R))
    (rt : Rw R t n) (ru : Rw R u n) (ht : ∀ x, t.occ x → G x) (hu : ∀ x, u.occ x → G x) : Entails E₀ t u := by
  intro A h
  obtain ⟨A', _, hR, _, k⟩ := steps_valid run A h (fun _ hp => nomatch hp)
  rw [← k t ht, ← k u hu, ← rw_sound hR rt, ← rw_sound hR ru]
end YUP.Ext
