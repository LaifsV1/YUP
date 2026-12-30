/-
  YUP formalisation: names of bound variables and α-equivalence (notes, Sections 5.2, 5.3, 6, 11.1 and 11.3).

  In Proofs.lean and Notes.lean a variable bound by a quantifier is an index. Here propositions have names, as in
  the notes and in the checker, and FV, (x z), [x ↦ t], [P ↦ B] and α-equivalence are the rules of the notes.
  `NF.tr` translates names to indices, and the two agree:
  - `aeq_iff`: A =α B by the rules exactly when A and B are the same proposition with indices.
  - `new_iff`, `newP_iff`: in И z, "for some z" is the same as "for every z".
  - `sub_tr`, `subP_tr`: [x ↦ t] A and [P ↦ B] A are the `openT` and `openP` of the rules, whichever new names are used.
  - `fv_tr`, `fvP_tr`: FV(A) are the names that occur in the translation.
  - `alpha_hyp`, `alpha_rule`: α-equivalent propositions can replace each other in proofs.
  - `old_rule`: with (x z) B' in place of (y z) B', the rule for ∀ equates propositions that differ.

  Term variables and proposition variables are kept apart, so FV has two parts, `FV` and `FVP`. A variable x is
  `var x`, and x_τ, a name of Σ at the type τ, is `inst x τ`: a quantifier over x does not bind it. As in Extends.lean,
  zero, suc, [], ::, true, false and pairs are constructors, applied with `app`.
-/
import YUP.Notes
namespace YUP.Ext

inductive NTm where
  | var (x : Nat)
  | inst (x : Nat) (τ : Ty)
  | con (c : Ctor) (τ : Ty)
  | app (t u : NTm)

inductive NF where
  | top
  | bot
  | and (a b : NF)
  | or (a b : NF)
  | imp (a b : NF)
  | eq (t u : NTm) (τ : Ty)
  | all (x : Nat) (τ : Ty) (a : NF)
  | ex (x : Nat) (τ : Ty) (a : NF)
  | pv (P : Nat)
  | allP (P : Nat) (a : NF)
  | tp (t : NTm)

/-! ## Section 5.2: free variables, as the sets { y | y ∈ FV(A) } -/

def NTm.fvar (y : Nat) : NTm → Prop
  | .var x => y = x
  | .app t u => t.fvar y ∨ u.fvar y
  | _ => False

/-- x_τ is in the term -/
def NTm.ins (y : Nat) (τ : Ty) : NTm → Prop
  | .inst x σ => y = x ∧ τ = σ
  | .app t u => t.ins y τ ∨ u.ins y τ
  | _ => False

def NF.fvar (y : Nat) : NF → Prop
  | .and a b | .or a b | .imp a b => a.fvar y ∨ b.fvar y
  | .eq t u _ => t.fvar y ∨ u.fvar y
  | .all x _ a | .ex x _ a => a.fvar y ∧ y ≠ x
  | .allP _ a => a.fvar y
  | .tp t => t.fvar y
  | _ => False

def NF.ins (y : Nat) (τ : Ty) : NF → Prop
  | .and a b | .or a b | .imp a b => a.ins y τ ∨ b.ins y τ
  | .eq t u _ => t.ins y τ ∨ u.ins y τ
  | .all _ _ a | .ex _ _ a | .allP _ a => a.ins y τ
  | .tp t => t.ins y τ
  | _ => False

/-- y ∈ FV(t): a variable, or a name of Σ -/
def NTm.FV (y : Nat) (t : NTm) : Prop := t.fvar y ∨ ∃ τ, t.ins y τ
/-- y ∈ FV(A) -/
def NF.FV (y : Nat) (a : NF) : Prop := a.fvar y ∨ ∃ τ, a.ins y τ

/-- P ∈ FV(A), for proposition variables -/
def NF.FVP (P : Nat) : NF → Prop
  | .and a b | .or a b | .imp a b => a.FVP P ∨ b.FVP P
  | .all _ _ a | .ex _ _ a => a.FVP P
  | .pv Q => P = Q
  | .allP Q a => a.FVP P ∧ P ≠ Q
  | _ => False

/-- FV(∀x : τ . A) = FV(A) \ {x}, when x in A is the variable and not a name of Σ -/
theorem FV_all {x y τ a} (h : ∀ σ, ¬ NF.ins x σ a) : (NF.all x τ a).FV y ↔ a.FV y ∧ y ≠ x := by
  simp only [NF.FV, NF.fvar, NF.ins]
  exact ⟨fun h' => h'.elim (fun h => ⟨.inl h.1, h.2⟩) fun ⟨σ, hs⟩ => ⟨.inr ⟨σ, hs⟩, by rintro rfl; exact h σ hs⟩,
    fun ⟨h1, h2⟩ => h1.imp (⟨·, h2⟩) id⟩

/-! ## Sections 6.3 and 11.1: swapping -/

/-- (x z) y -/
def sw (x z y : Nat) : Nat := if y = x then z else if y = z then x else y

def NTm.swap (x z : Nat) : NTm → NTm
  | .var y => .var (sw x z y)
  | .app t u => .app (t.swap x z) (u.swap x z)
  | t => t

/-- (x z) A -/
def NF.swap (x z : Nat) : NF → NF
  | .and a b => .and (a.swap x z) (b.swap x z)
  | .or a b => .or (a.swap x z) (b.swap x z)
  | .imp a b => .imp (a.swap x z) (b.swap x z)
  | .eq t u τ => .eq (t.swap x z) (u.swap x z) τ
  | .all y τ a => .all (sw x z y) τ (a.swap x z)
  | .ex y τ a => .ex (sw x z y) τ (a.swap x z)
  | .allP P a => .allP P (a.swap x z)
  | .tp t => .tp (t.swap x z)
  | a => a

/-- (P R) A -/
def NF.swapP (P R : Nat) : NF → NF
  | .and a b => .and (a.swapP P R) (b.swapP P R)
  | .or a b => .or (a.swapP P R) (b.swapP P R)
  | .imp a b => .imp (a.swapP P R) (b.swapP P R)
  | .all y τ a => .all y τ (a.swapP P R)
  | .ex y τ a => .ex y τ (a.swapP P R)
  | .pv Q => .pv (sw P R Q)
  | .allP Q a => .allP (sw P R Q) (a.swapP P R)
  | a => a

/-! ## Sections 5.3 and 11.3: substitution -/

/-- [x ↦ s] t -/
def NTm.sub (x : Nat) (s : NTm) : NTm → NTm
  | .var y => if y = x then s else .var y
  | .app t u => .app (NTm.sub x s t) (NTm.sub x s u)
  | t => t

/-- [x ↦ t] A = A' , where a bound variable gets any new name z that the notes allow -/
inductive Sub (x : Nat) (t : NTm) : NF → NF → Prop where
  | top : Sub x t .top .top
  | bot : Sub x t .bot .bot
  | and {a b a' b'} : Sub x t a a' → Sub x t b b' → Sub x t (.and a b) (.and a' b')
  | or {a b a' b'} : Sub x t a a' → Sub x t b b' → Sub x t (.or a b) (.or a' b')
  | imp {a b a' b'} : Sub x t a a' → Sub x t b b' → Sub x t (.imp a b) (.imp a' b')
  | eq {e e' τ} : Sub x t (.eq e e' τ) (.eq (NTm.sub x t e) (NTm.sub x t e') τ)
  | allx {τ a} : Sub x t (.all x τ a) (.all x τ a)
  | exx {τ a} : Sub x t (.ex x τ a) (.ex x τ a)
  | all {y τ a a'} (z : Nat) : y ≠ x → z ≠ x → ¬ t.FV z → ¬ (NF.all y τ a).FV z → Sub x t (a.swap y z) a' →
      Sub x t (.all y τ a) (.all z τ a')
  | ex {y τ a a'} (z : Nat) : y ≠ x → z ≠ x → ¬ t.FV z → ¬ (NF.ex y τ a).FV z → Sub x t (a.swap y z) a' →
      Sub x t (.ex y τ a) (.ex z τ a')
  | pv {P} : Sub x t (.pv P) (.pv P)
  | allP {P a a'} : Sub x t a a' → Sub x t (.allP P a) (.allP P a')
  | tp {e} : Sub x t (.tp e) (.tp (NTm.sub x t e))

/-- [P ↦ B] A = A' -/
inductive SubP (P : Nat) (B : NF) : NF → NF → Prop where
  | pvP : SubP P B (.pv P) B
  | pv {Q} : Q ≠ P → SubP P B (.pv Q) (.pv Q)
  | top : SubP P B .top .top
  | bot : SubP P B .bot .bot
  | and {a b a' b'} : SubP P B a a' → SubP P B b b' → SubP P B (.and a b) (.and a' b')
  | or {a b a' b'} : SubP P B a a' → SubP P B b b' → SubP P B (.or a b) (.or a' b')
  | imp {a b a' b'} : SubP P B a a' → SubP P B b b' → SubP P B (.imp a b) (.imp a' b')
  | eq {t t' τ} : SubP P B (.eq t t' τ) (.eq t t' τ)
  | tp {t} : SubP P B (.tp t) (.tp t)
  | all {x τ a a'} (z : Nat) : ¬ B.FV z → ¬ (NF.all x τ a).FV z → SubP P B (a.swap x z) a' →
      SubP P B (.all x τ a) (.all z τ a')
  | ex {x τ a a'} (z : Nat) : ¬ B.FV z → ¬ (NF.ex x τ a).FV z → SubP P B (a.swap x z) a' →
      SubP P B (.ex x τ a) (.ex z τ a')
  | allPP {a} : SubP P B (.allP P a) (.allP P a)
  | allP {Q a a'} (R : Nat) : Q ≠ P → R ≠ P → ¬ B.FVP R → ¬ (NF.allP Q a).FVP R → SubP P B (a.swapP Q R) a' →
      SubP P B (.allP Q a) (.allP R a')

/-! ## Sections 6.1, 6.2 and 11.1: α-equivalence -/

/-- t =α t'. (bool-true), (bool-false), (nat-zero) and (list-nil) are (con); (nat-suc-n), (list-cons) and (pairs)
    are (con) and (app) -/
inductive TAeq : NTm → NTm → Prop where
  /-- (var =α) -/
  | var {x} : TAeq (.var x) (.var x)
  | inst {x τ} : TAeq (.inst x τ) (.inst x τ)
  | con {c τ} : TAeq (.con c τ) (.con c τ)
  /-- (app =α) -/
  | app {e v e' v'} : TAeq e e' → TAeq v v' → TAeq (.app e v) (.app e' v')

/-- z ∉ {x , y} ∪ FV(B , B') -/
def New (x y : Nat) (b b' : NF) (z : Nat) : Prop := z ≠ x ∧ z ≠ y ∧ ¬ b.FV z ∧ ¬ b'.FV z
/-- R ∉ {P , Q} ∪ FV(A , B), for proposition variables -/
def NewP (P Q : Nat) (a b : NF) (R : Nat) : Prop := R ≠ P ∧ R ≠ Q ∧ ¬ a.FVP R ∧ ¬ b.FVP R

/-- A =α B. И z . Φ is "Φ for some new z" -/
inductive Aeq : NF → NF → Prop where
  /-- (⊤ =α) -/
  | top : Aeq .top .top
  /-- (⊥ =α) -/
  | bot : Aeq .bot .bot
  /-- (∧ =α) -/
  | and {a b a' b'} : Aeq a a' → Aeq b b' → Aeq (.and a b) (.and a' b')
  /-- (∨ =α) -/
  | or {a b a' b'} : Aeq a a' → Aeq b b' → Aeq (.or a b) (.or a' b')
  /-- (⊃ =α) -/
  | imp {a b a' b'} : Aeq a a' → Aeq b b' → Aeq (.imp a b) (.imp a' b')
  /-- (= =α) -/
  | eq {t₁ t₂ t₁' t₂' τ τ'} : TAeq t₁ t₁' → TAeq t₂ t₂' → τ = τ' → Aeq (.eq t₁ t₂ τ) (.eq t₁' t₂' τ')
  /-- (∃ =α) -/
  | ex {x y τ τ' b b'} (z : Nat) : New x y b b' z → Aeq (b.swap x z) (b'.swap y z) → τ = τ' → Aeq (.ex x τ b) (.ex y τ' b')
  /-- (∀ =α) -/
  | all {x y τ τ' b b'} (z : Nat) : New x y b b' z → Aeq (b.swap x z) (b'.swap y z) → τ = τ' → Aeq (.all x τ b) (.all y τ' b')
  /-- (prop-var =α) -/
  | pv {P} : Aeq (.pv P) (.pv P)
  /-- (∀prop =α) -/
  | allP {P Q a b} (R : Nat) : NewP P Q a b R → Aeq (a.swapP P R) (b.swapP Q R) → Aeq (.allP P a) (.allP Q b)
  /-- (term-prop =α) -/
  | tp {t t'} : TAeq t t' → Aeq (.tp t) (.tp t')

/-! ## The translation -/

/-- the same variable below one more quantifier -/
def Tm.up : Tm → Tm
  | .bv i => .bv (i + 1)
  | .app a b => .app a.up b.up
  | t => t
/-- for a proposition variable -/
def F.upP : F → F
  | .pb i => .pb (i + 1)
  | a => a

/-- below a quantifier over x, x is index 0. `e` gives what each variable stands for -/
def bind (x : Nat) (e : Nat → Tm) : Nat → Tm := fun y => if y = x then .bv 0 else (e y).up
def bindP (P : Nat) (e : Nat → F) : Nat → F := fun Q => if Q = P then .pb 0 else (e Q).upP

def NTm.trE (e : Nat → Tm) : NTm → Tm
  | .var x => e x
  | .inst x τ => .cn x τ
  | .con c τ => .con c τ
  | .app t u => .app (t.trE e) (u.trE e)

def NF.trE : (Nat → Tm) → (Nat → F) → NF → F
  | _, _, .top => .top
  | _, _, .bot => .bot
  | e, p, .and a b => .and (a.trE e p) (b.trE e p)
  | e, p, .or a b => .or (a.trE e p) (b.trE e p)
  | e, p, .imp a b => .imp (a.trE e p) (b.trE e p)
  | e, _, .eq t u τ => .eq (t.trE e) (u.trE e) τ
  | e, p, .all x τ a => .all τ (a.trE (bind x e) p)
  | e, p, .ex x τ a => .ex τ (a.trE (bind x e) p)
  | _, p, .pv P => p P
  | e, p, .allP P a => .allP (a.trE e (bindP P p))
  | e, _, .tp t => .tp (t.trE e)

/-- the free variables, with their types ρ -/
def free (ρ : Nat → Ty) : Nat → Tm := fun x => .cn x (ρ x)

abbrev NTm.tr (ρ : Nat → Ty) (t : NTm) : Tm := t.trE (free ρ)
/-- the proposition with indices, where ρ are the types of the free variables -/
abbrev NF.tr (ρ : Nat → Ty) (a : NF) : F := a.trE (free ρ) .pv
/-- the A of ∀x : τ . A, where x is index 0 -/
abbrev NF.body (ρ : Nat → Ty) (x : Nat) (a : NF) : F := a.trE (bind x (free ρ)) .pv
/-- the A of ∀P : prop . A, where P is index 0 -/
abbrev NF.bodyP (ρ : Nat → Ty) (P : Nat) (a : NF) : F := a.trE (free ρ) (bindP P .pv)

example (ρ x τ a) : (NF.all x τ a).tr ρ = .all τ (a.body ρ x) := rfl
example (ρ P a) : (NF.allP P a).tr ρ = .allP (a.bodyP ρ P) := rfl

/-! ## Only the free variables matter, and swapping -/

theorem NTm.trE_congr {e e' : Nat → Tm} : ∀ t : NTm, (∀ w, t.fvar w → e w = e' w) → t.trE e = t.trE e'
  | .var _, h => h _ rfl
  | .inst _ _, _ | .con _ _, _ => rfl
  | .app t u, h => by simp only [trE, trE_congr t fun w hw => h w (.inl hw), trE_congr u fun w hw => h w (.inr hw)]

theorem bind_congr {x} {e e' : Nat → Tm} {φ : Nat → Prop} (h : ∀ w, φ w ∧ w ≠ x → e w = e' w) :
    ∀ w, φ w → bind x e w = bind x e' w := by
  intro w hw; unfold bind; split
  · rfl
  · rw [h w ⟨hw, by assumption⟩]
theorem bindP_congr {x} {e e' : Nat → F} {φ : Nat → Prop} (h : ∀ w, φ w ∧ w ≠ x → e w = e' w) :
    ∀ w, φ w → bindP x e w = bindP x e' w := by
  intro w hw; unfold bindP; split
  · rfl
  · rw [h w ⟨hw, by assumption⟩]

theorem NF.trE_congr : ∀ (a : NF) {e e' p p'}, (∀ w, a.fvar w → e w = e' w) → (∀ P, a.FVP P → p P = p' P) →
    a.trE e p = a.trE e' p' := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e e' p p' h h'
    simp only [trE, iha (fun w hw => h w (.inl hw)) (fun w hw => h' w (.inl hw)),
      ihb (fun w hw => h w (.inr hw)) (fun w hw => h' w (.inr hw))]
  | eq t u =>
    intro e e' p p' h _
    simp only [trE, NTm.trE_congr t fun w hw => h w (.inl hw), NTm.trE_congr u fun w hw => h w (.inr hw)]
  | tp t => intro e e' p p' h _; simp only [trE, NTm.trE_congr t h]
  | all x τ a ih | ex x τ a ih => intro e e' p p' h h'; simp only [trE, ih (bind_congr h) h']
  | pv P => intro e e' p p' _ h'; exact h' P rfl
  | allP P a ih => intro e e' p p' h h'; simp only [trE, ih h (bindP_congr h')]
  | _ => intros; rfl

theorem sw_inj {x z w y : Nat} : sw x z w = sw x z y ↔ w = y := by
  unfold sw; constructor
  · intro h; repeat' split at h
    all_goals omega
  · rintro rfl; rfl

theorem bind_sw {x z y} {e e' : Nat → Tm} {φ : Nat → Prop} (h : ∀ w, φ w ∧ w ≠ y → e (sw x z w) = e' w) :
    ∀ w, φ w → bind (sw x z y) e (sw x z w) = bind y e' w := by
  intro w hw; simp only [bind, sw_inj]; split
  · rfl
  · rw [h w ⟨hw, by assumption⟩]
theorem bindP_sw {x z y} {e e' : Nat → F} {φ : Nat → Prop} (h : ∀ w, φ w ∧ w ≠ y → e (sw x z w) = e' w) :
    ∀ w, φ w → bindP (sw x z y) e (sw x z w) = bindP y e' w := by
  intro w hw; simp only [bindP, sw_inj]; split
  · rfl
  · rw [h w ⟨hw, by assumption⟩]

theorem NTm.trE_swap {x z} {e e' : Nat → Tm} : ∀ t : NTm, (∀ w, t.fvar w → e (sw x z w) = e' w) →
    (t.swap x z).trE e = t.trE e'
  | .var _, h => h _ rfl
  | .inst _ _, _ | .con _ _, _ => rfl
  | .app t u, h => by
    simp only [swap, trE, trE_swap t fun w hw => h w (.inl hw), trE_swap u fun w hw => h w (.inr hw)]

theorem NF.trE_swap {x z} : ∀ (a : NF) {e e' : Nat → Tm} {p}, (∀ w, a.fvar w → e (sw x z w) = e' w) →
    (a.swap x z).trE e p = a.trE e' p := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e e' p h; simp only [swap, trE, iha fun w hw => h w (.inl hw), ihb fun w hw => h w (.inr hw)]
  | eq t u =>
    intro e e' p h
    simp only [swap, trE, NTm.trE_swap t fun w hw => h w (.inl hw), NTm.trE_swap u fun w hw => h w (.inr hw)]
  | tp t => intro e e' p h; simp only [swap, trE, NTm.trE_swap t h]
  | all y τ a ih | ex y τ a ih => intro e e' p h; simp only [swap, trE, ih (bind_sw h)]
  | allP P a ih => intro e e' p h; simp only [swap, trE, ih h]
  | _ => intros; rfl

theorem NF.trE_swapP {P R} : ∀ (a : NF) {e} {p p' : Nat → F}, (∀ w, a.FVP w → p (sw P R w) = p' w) →
    (a.swapP P R).trE e p = a.trE e p' := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e p p' h; simp only [swapP, trE, iha fun w hw => h w (.inl hw), ihb fun w hw => h w (.inr hw)]
  | all y τ a ih | ex y τ a ih => intro e p p' h; simp only [swapP, trE, ih h]
  | pv Q => intro e p p' h; exact h Q rfl
  | allP Q a ih => intro e p p' h; simp only [swapP, trE, ih (bindP_sw h)]
  | _ => intros; rfl

/-- renaming the variable of a quantifier to a new z does not change the translation -/
theorem swap_new {x z} {e : Nat → Tm} {p} (a : NF) (h : ∀ w, a.fvar w → w ≠ x → w ≠ z) :
    (a.swap x z).trE (bind z e) p = a.trE (bind x e) p := by
  refine a.trE_swap fun w hw => ?_
  by_cases h1 : w = x
  · simp [sw, bind, h1]
  · simp [sw, bind, h1, h w hw h1]
theorem swapP_new {P R e} {p : Nat → F} (a : NF) (h : ∀ w, a.FVP w → w ≠ P → w ≠ R) :
    (a.swapP P R).trE e (bindP R p) = a.trE e (bindP P p) := by
  refine a.trE_swapP fun w hw => ?_
  by_cases h1 : w = P
  · simp [sw, bindP, h1]
  · simp [sw, bindP, h1, h w hw h1]

theorem NTm.new {t : NTm} {z} (h : ¬ t.FV z) : ∀ w, t.fvar w → w ≠ z := by rintro w hw rfl; exact h (.inl hw)
theorem NF.new {a : NF} {z} (h : ¬ a.FV z) : ∀ w, a.fvar w → w ≠ z := by rintro w hw rfl; exact h (.inl hw)
theorem new_all {x τ a z} (h : ¬ (NF.all x τ a).FV z) : ∀ w, a.fvar w → w ≠ x → w ≠ z := by
  rintro w hw hx rfl; exact h (.inl ⟨hw, hx⟩)
theorem newP_all {P a R} (h : ¬ (NF.allP P a).FVP R) : ∀ w, a.FVP w → w ≠ P → w ≠ R := by
  rintro w hw hx rfl; exact h ⟨hw, hx⟩

/-! ## α-equivalent propositions have the same translation -/

theorem taeq_iff {t t' : NTm} : TAeq t t' ↔ t = t' := by
  constructor
  · intro h; induction h with
    | app _ _ iha ihb => rw [iha, ihb]
    | _ => rfl
  · rintro rfl; induction t with
    | app _ _ iha ihb => exact .app iha ihb
    | var => exact .var
    | inst => exact .inst
    | con => exact .con

theorem Aeq.trE {a b} (h : Aeq a b) : ∀ e p, a.trE e p = b.trE e p := by
  induction h with
  | and _ _ iha ihb | or _ _ iha ihb | imp _ _ iha ihb => intro e p; simp only [NF.trE, iha, ihb]
  | eq h h' hτ => intro e p; rw [taeq_iff.mp h, taeq_iff.mp h', hτ]
  | tp h => intro e p; rw [taeq_iff.mp h]
  | @all x y τ τ' b b' z hz _ hτ ih | @ex x y τ τ' b b' z hz _ hτ ih =>
    intro e p; subst hτ
    have := ih (bind z e) p
    rw [swap_new b fun w hw _ => NF.new hz.2.2.1 w hw, swap_new b' fun w hw _ => NF.new hz.2.2.2 w hw] at this
    simp only [NF.trE, this]
  | @allP P Q a b R hR _ ih =>
    intro e p
    have := ih e (bindP R p)
    rw [swapP_new a (by rintro w hw _ rfl; exact hR.2.2.1 hw), swapP_new b (by rintro w hw _ rfl; exact hR.2.2.2 hw)] at this
    simp only [NF.trE, this]
  | _ => intros; rfl

/-! ## There is always a new name -/

theorem NTm.fv_bound : ∀ t : NTm, ∃ n, ∀ y, n ≤ y → ¬ t.FV y
  | .var x | .inst x _ => ⟨x + 1, fun y hy h => by simp [FV, fvar, ins] at h; omega⟩
  | .con _ _ => ⟨0, fun y _ h => by simp [FV, fvar, ins] at h⟩
  | .app t u => by
    obtain ⟨n, hn⟩ := fv_bound t; obtain ⟨m, hm⟩ := fv_bound u
    refine ⟨n + m, fun y hy h => ?_⟩
    simp only [FV, fvar, ins, exists_or] at h
    rcases h with (h | h) | (h | h)
    · exact hn y (by omega) (.inl h)
    · exact hm y (by omega) (.inl h)
    · exact hn y (by omega) (.inr h)
    · exact hm y (by omega) (.inr h)

theorem NF.fv_bound (a : NF) : ∃ n, ∀ y, n ≤ y → ¬ a.FV y ∧ ¬ a.FVP y := by
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    obtain ⟨n, hn⟩ := iha; obtain ⟨m, hm⟩ := ihb
    refine ⟨n + m, fun y hy => ?_⟩
    have h1 := hn y (by omega); have h2 := hm y (by omega)
    simp only [FV, fvar, ins, FVP, exists_or, not_or] at h1 h2 ⊢
    exact ⟨⟨⟨h1.1.1, h2.1.1⟩, h1.1.2, h2.1.2⟩, h1.2, h2.2⟩
  | eq t u =>
    obtain ⟨n, hn⟩ := (NTm.app t u).fv_bound; exact ⟨n, fun y hy => ⟨hn y hy, id⟩⟩
  | tp t => obtain ⟨n, hn⟩ := t.fv_bound; exact ⟨n, fun y hy => ⟨hn y hy, id⟩⟩
  | all x τ a ih | ex x τ a ih =>
    obtain ⟨n, hn⟩ := ih; exact ⟨n, fun y hy => ⟨fun h => (hn y hy).1 (h.imp And.left id), (hn y hy).2⟩⟩
  | allP P a ih => obtain ⟨n, hn⟩ := ih; exact ⟨n, fun y hy => ⟨(hn y hy).1, fun h => (hn y hy).2 h.1⟩⟩
  | pv P => exact ⟨P + 1, fun y hy => ⟨by simp [FV, fvar, ins], fun h => by simp [FVP] at h; omega⟩⟩
  | _ => exact ⟨0, fun y _ => ⟨by simp [FV, fvar, ins], id⟩⟩

theorem new_ex (x y b b') : ∃ z, New x y b b' z := by
  obtain ⟨n, hn⟩ := b.fv_bound; obtain ⟨m, hm⟩ := b'.fv_bound
  exact ⟨n + m + x + y + 1, by omega, by omega, (hn _ (by omega)).1, (hm _ (by omega)).1⟩
theorem newP_ex (P Q a b) : ∃ R, NewP P Q a b R := by
  obtain ⟨n, hn⟩ := a.fv_bound; obtain ⟨m, hm⟩ := b.fv_bound
  exact ⟨n + m + P + Q + 1, by omega, by omega, (hn _ (by omega)).2, (hm _ (by omega)).2⟩

/-! ## Propositions with the same translation are α-equivalent -/

def NF.size : NF → Nat
  | .and a b | .or a b | .imp a b => a.size + b.size + 1
  | .all _ _ a | .ex _ _ a | .allP _ a => a.size + 1
  | _ => 0
theorem size_swap (x z) (a : NF) : (a.swap x z).size = a.size := by induction a <;> simp_all [NF.swap, NF.size]
theorem size_swapP (x z) (a : NF) : (a.swapP x z).size = a.size := by induction a <;> simp_all [NF.swapP, NF.size]

theorem NTm.ins_swap (x z y τ) : ∀ t : NTm, (t.swap x z).ins y τ ↔ t.ins y τ
  | .var _ | .inst _ _ | .con _ _ => Iff.rfl
  | .app t u => by simp only [swap, ins, ins_swap x z y τ t, ins_swap x z y τ u]
theorem NF.ins_swap (x z y τ) (a : NF) : (a.swap x z).ins y τ ↔ a.ins y τ := by
  induction a <;> simp_all [NF.swap, NF.ins, NTm.ins_swap]
theorem NF.ins_swapP (x z y τ) (a : NF) : (a.swapP x z).ins y τ ↔ a.ins y τ := by
  induction a <;> simp_all [NF.swapP, NF.ins]

/-- different variables stand for different things, which are not the names x_τ in A -/
structure EnvT (e : Nat → Tm) (i : Nat → Ty → Prop) : Prop where
  inj : ∀ w w', e w = e w' → w = w'
  var : ∀ w, (∃ j, e w = .bv j) ∨ ∃ y τ, e w = .cn y τ
  ins : ∀ w y τ, i y τ → e w ≠ .cn y τ
structure EnvP (p : Nat → F) : Prop where
  inj : ∀ w w', p w = p w' → w = w'
  var : ∀ w, (∃ j, p w = .pb j) ∨ ∃ Q, p w = .pv Q

theorem EnvT.bind {e i} (h : EnvT e i) (x) : EnvT (bind x e) i := by
  have hv : ∀ w, w ≠ x → (∃ j, e w = .bv j ∧ Ext.bind x e w = .bv (j + 1)) ∨
      ∃ y τ, e w = .cn y τ ∧ Ext.bind x e w = .cn y τ := by
    intro w hw
    rcases h.var w with ⟨j, hj⟩ | ⟨y, τ, hj⟩
    · exact .inl ⟨j, hj, by simp [Ext.bind, hw, hj, Tm.up]⟩
    · exact .inr ⟨y, τ, hj, by simp [Ext.bind, hw, hj, Tm.up]⟩
  have h0 : Ext.bind x e x = .bv 0 := by simp [Ext.bind]
  refine ⟨fun w w' hw => ?_, fun w => ?_, fun w y τ hi => ?_⟩
  · by_cases h1 : w = x <;> by_cases h2 : w' = x
    · rw [h1, h2]
    · subst h1; rw [h0] at hw; rcases hv w' h2 with ⟨j, _, e2⟩ | ⟨y, τ, _, e2⟩ <;> rw [e2] at hw <;> simp at hw
    · subst h2; rw [h0] at hw; rcases hv w h1 with ⟨j, _, e2⟩ | ⟨y, τ, _, e2⟩ <;> rw [e2] at hw <;> simp at hw
    · apply h.inj
      rcases hv w h1 with ⟨j, e1, e2⟩ | ⟨y, τ, e1, e2⟩ <;> rcases hv w' h2 with ⟨j', e1', e2'⟩ | ⟨y', τ', e1', e2'⟩ <;>
        rw [e2, e2'] at hw <;> simp at hw <;> rw [e1, e1'] <;> simp [hw]
  · by_cases h1 : w = x
    · exact .inl ⟨0, by rw [h1, h0]⟩
    · rcases hv w h1 with ⟨j, _, e2⟩ | ⟨y, τ, _, e2⟩
      · exact .inl ⟨_, e2⟩
      · exact .inr ⟨_, _, e2⟩
  · by_cases h1 : w = x
    · rw [h1, h0]; simp
    · rcases hv w h1 with ⟨j, _, e2⟩ | ⟨y', τ', e1, e2⟩
      · rw [e2]; simp
      · rw [e2, ← e1]; exact h.ins w y τ hi

theorem EnvP.bind {p} (h : EnvP p) (P) : EnvP (bindP P p) := by
  have hv : ∀ w, w ≠ P → (∃ j, p w = .pb j ∧ bindP P p w = .pb (j + 1)) ∨ ∃ Q, p w = .pv Q ∧ bindP P p w = .pv Q := by
    intro w hw
    rcases h.var w with ⟨j, hj⟩ | ⟨y, hj⟩
    · exact .inl ⟨j, hj, by simp [bindP, hw, hj, F.upP]⟩
    · exact .inr ⟨y, hj, by simp [bindP, hw, hj, F.upP]⟩
  have h0 : bindP P p P = .pb 0 := by simp [bindP]
  refine ⟨fun w w' hw => ?_, fun w => ?_⟩
  · by_cases h1 : w = P <;> by_cases h2 : w' = P
    · rw [h1, h2]
    · subst h1; rw [h0] at hw; rcases hv w' h2 with ⟨j, _, e2⟩ | ⟨y, _, e2⟩ <;> rw [e2] at hw <;> simp at hw
    · subst h2; rw [h0] at hw; rcases hv w h1 with ⟨j, _, e2⟩ | ⟨y, _, e2⟩ <;> rw [e2] at hw <;> simp at hw
    · apply h.inj
      rcases hv w h1 with ⟨j, e1, e2⟩ | ⟨y, e1, e2⟩ <;> rcases hv w' h2 with ⟨j', e1', e2'⟩ | ⟨y', e1', e2'⟩ <;>
        rw [e2, e2'] at hw <;> simp at hw <;> rw [e1, e1'] <;> simp [hw]
  · by_cases h1 : w = P
    · exact .inl ⟨0, by rw [h1, h0]⟩
    · rcases hv w h1 with ⟨j, _, e2⟩ | ⟨y, _, e2⟩
      · exact .inl ⟨_, e2⟩
      · exact .inr ⟨_, e2⟩

theorem NTm.trE_inj {e i} (h : EnvT e i) : ∀ {t u : NTm}, (∀ y τ, t.ins y τ → i y τ) → (∀ y τ, u.ins y τ → i y τ) →
    t.trE e = u.trE e → t = u
  | .var x, .var y, _, _, he => by rw [h.inj _ _ he]
  | .inst _ _, .inst _ _, _, _, he => by simp only [trE, Tm.cn.injEq] at he; rw [he.1, he.2]
  | .con _ _, .con _ _, _, _, he => by simp only [trE, Tm.con.injEq] at he; rw [he.1, he.2]
  | .app t u, .app t' u', h1, h2, he => by
    simp only [trE, Tm.app.injEq] at he
    rw [trE_inj h (fun y τ hi => h1 y τ (.inl hi)) (fun y τ hi => h2 y τ (.inl hi)) he.1,
      trE_inj h (fun y τ hi => h1 y τ (.inr hi)) (fun y τ hi => h2 y τ (.inr hi)) he.2]
  | .var x, .inst y τ, _, h2, he => absurd he (h.ins x y τ (h2 y τ ⟨rfl, rfl⟩))
  | .inst y τ, .var x, h1, _, he => absurd he.symm (h.ins x y τ (h1 y τ ⟨rfl, rfl⟩))
  | .var x, .con _ _, _, _, he | .var x, .app _ _, _, _, he => by
    rcases h.var x with ⟨j, hj⟩ | ⟨y, τ, hj⟩ <;> simp [trE, hj] at he
  | .con _ _, .var x, _, _, he | .app _ _, .var x, _, _, he => by
    rcases h.var x with ⟨j, hj⟩ | ⟨y, τ, hj⟩ <;> simp [trE, hj] at he
  | .inst _ _, .con _ _, _, _, he | .inst _ _, .app _ _, _, _, he | .con _ _, .inst _ _, _, _, he
  | .con _ _, .app _ _, _, _, he | .app _ _, .inst _ _, _, _, he | .app _ _, .con _ _, _, _, he => by simp [trE] at he

theorem aeq_of_trE {i : Nat → Ty → Prop} : ∀ (n : Nat) (a b : NF) (e : Nat → Tm) (p : Nat → F), a.size ≤ n → EnvT e i → EnvP p →
    (∀ y τ, a.ins y τ → i y τ) → (∀ y τ, b.ins y τ → i y τ) → a.trE e p = b.trE e p → Aeq a b := by
  intro n a b e p hn he hp ha hb h
  have hP : ∀ {P : Nat} {c : F}, p P = c → (∃ j, c = .pb j) ∨ ∃ Q, c = .pv Q := by
    rintro P c rfl; exact hp.var P
  cases a with
  | pv P =>
    cases b with
    | pv Q => rw [hp.inj _ _ h]; exact .pv
    | _ => rcases hP h with ⟨_, hj⟩ | ⟨_, hj⟩ <;> simp [NF.trE] at hj
  | _ =>
    cases b with
    | pv Q => rcases hP h.symm with ⟨_, hj⟩ | ⟨_, hj⟩ <;> simp [NF.trE] at hj
    | _ =>
      first
      | (simp only [NF.trE, reduceCtorEq] at h; done)
      | exact .top
      | exact .bot
      | (simp only [NF.trE, F.eq.injEq] at h
         exact .eq (taeq_iff.mpr (NTm.trE_inj he (fun y τ hi => ha y τ (.inl hi)) (fun y τ hi => hb y τ (.inl hi)) h.1))
           (taeq_iff.mpr (NTm.trE_inj he (fun y τ hi => ha y τ (.inr hi)) (fun y τ hi => hb y τ (.inr hi)) h.2.1)) h.2.2)
      | (simp only [NF.trE, F.tp.injEq] at h
         exact .tp (taeq_iff.mpr (NTm.trE_inj he ha hb h)))
      | skip
      all_goals
        cases n with
        | zero => simp [NF.size] at hn
        | succ n =>
        simp only [NF.size] at hn
        first
        | (simp only [NF.trE, F.and.injEq, F.or.injEq, F.imp.injEq] at h
           have h1 := aeq_of_trE n _ _ e p (by omega) he hp (fun y τ hi => ha y τ (.inl hi)) (fun y τ hi => hb y τ (.inl hi)) h.1
           have h2 := aeq_of_trE n _ _ e p (by omega) he hp (fun y τ hi => ha y τ (.inr hi)) (fun y τ hi => hb y τ (.inr hi)) h.2
           first
           | exact .and h1 h2
           | exact .or h1 h2
           | exact .imp h1 h2)
        | (rename_i x τ a y τ' b
           simp only [NF.trE, F.all.injEq, F.ex.injEq] at h
           obtain ⟨z, hz⟩ := new_ex x y a b
           have := aeq_of_trE n (a.swap x z) (b.swap y z) (bind z e) p (by rw [size_swap]; omega) (he.bind z) hp
             (fun y τ hi => ha y τ ((NF.ins_swap ..).mp hi)) (fun y τ hi => hb y τ ((NF.ins_swap ..).mp hi))
             (by rw [swap_new a fun w hw _ => NF.new hz.2.2.1 w hw, swap_new b fun w hw _ => NF.new hz.2.2.2 w hw]; exact h.2)
           first
           | exact .all z hz this h.1
           | exact .ex z hz this h.1)
        | (rename_i P a Q b
           simp only [NF.trE, F.allP.injEq] at h
           obtain ⟨R, hR⟩ := newP_ex P Q a b
           refine .allP R hR (aeq_of_trE n (a.swapP P R) (b.swapP Q R) e (bindP R p) (by rw [size_swapP]; omega) he (hp.bind R)
             (fun y τ hi => ha y τ ((NF.ins_swapP ..).mp hi)) (fun y τ hi => hb y τ ((NF.ins_swapP ..).mp hi)) ?_)
           rw [swapP_new a (by rintro w hw _ rfl; exact hR.2.2.1 hw), swapP_new b (by rintro w hw _ rfl; exact hR.2.2.2 hw)]
           exact h)

/-- x_τ is not written with the type τ that the variable x has: then it is x -/
def Apart (ρ : Nat → Ty) (a : NF) : Prop := ∀ y, ¬ a.ins y (ρ y)

theorem env_free {ρ : Nat → Ty} {i : Nat → Ty → Prop} (h : ∀ y, ¬ i y (ρ y)) : EnvT (free ρ) i :=
  ⟨fun _ _ h => by simp only [free, Tm.cn.injEq] at h; exact h.1, fun w => .inr ⟨w, _, rfl⟩,
    fun w y τ hi he => by simp only [free, Tm.cn.injEq] at he; obtain ⟨rfl, rfl⟩ := he; exact h _ hi⟩
theorem env_pv : EnvP .pv := ⟨fun _ _ h => F.pv.inj h, fun w => .inr ⟨w, rfl⟩⟩

theorem NTm.ins_bound : ∀ t : NTm, ∃ n, ∀ m, n ≤ m → ∀ y, ¬ t.ins y (.tv m)
  | .var _ | .con _ _ => ⟨0, fun _ _ _ h => h⟩
  | .inst x τ => by
    cases τ with
    | tv i => exact ⟨i + 1, fun m hm y h => by have := h.2; simp at this; omega⟩
    | _ => exact ⟨0, fun m _ y h => by have := h.2; simp at this⟩
  | .app t u => by
    obtain ⟨n, hn⟩ := ins_bound t; obtain ⟨m, hm⟩ := ins_bound u
    exact ⟨n + m, fun k hk y h => h.elim (hn k (by omega) y) (hm k (by omega) y)⟩
theorem NF.ins_bound (a : NF) : ∃ n, ∀ m, n ≤ m → ∀ y, ¬ a.ins y (.tv m) := by
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    obtain ⟨n, hn⟩ := iha; obtain ⟨m, hm⟩ := ihb
    exact ⟨n + m, fun k hk y h => h.elim (hn k (by omega) y) (hm k (by omega) y)⟩
  | eq t u => exact (NTm.app t u).ins_bound
  | tp t => exact t.ins_bound
  | all _ _ _ ih | ex _ _ _ ih | allP _ _ ih => exact ih
  | _ => exact ⟨0, fun _ _ _ h => h⟩

theorem aeq_of_all {a b : NF} (e : (Nat → Ty) → Nat → Tm)
    (he : ∀ ρ i, (∀ y, ¬ i y (ρ y)) → EnvT (e ρ) i) (h : ∀ ρ, a.trE (e ρ) .pv = b.trE (e ρ) .pv) : Aeq a b := by
  obtain ⟨n, hn⟩ := a.ins_bound; obtain ⟨m, hm⟩ := b.ins_bound
  refine aeq_of_trE (i := fun y τ => a.ins y τ ∨ b.ins y τ) a.size a b (e fun _ => .tv (n + m)) .pv (Nat.le_refl _) (he _ _ ?_) env_pv
    (fun _ _ => .inl) (fun _ _ => .inr) (h _)
  exact fun y h => h.elim (hn _ (by omega) y) (hm _ (by omega) y)

/-- **α-equivalence by the rules is equality of the propositions with indices**, for the types ρ of the variables -/
theorem aeq_iff {ρ : Nat → Ty} {a b : NF} (ha : Apart ρ a) (hb : Apart ρ b) : Aeq a b ↔ a.tr ρ = b.tr ρ :=
  ⟨fun h => h.trE _ _, fun h => aeq_of_trE (i := fun y τ => a.ins y τ ∨ b.ins y τ) a.size a b _ _ (Nat.le_refl _)
    (env_free fun y h => h.elim (ha y) (hb y)) env_pv (fun _ _ => .inl) (fun _ _ => .inr) h⟩

/-- the same without conditions, for all ρ -/
theorem aeq_iff_all {a b : NF} : Aeq a b ↔ ∀ ρ, a.tr ρ = b.tr ρ :=
  ⟨fun h _ => h.trE _ _, aeq_of_all free fun _ _ => env_free⟩

theorem Aeq.refl (a) : Aeq a a := aeq_iff_all.mpr fun _ => rfl
theorem Aeq.symm {a b} (h : Aeq a b) : Aeq b a := aeq_iff_all.mpr fun ρ => (aeq_iff_all.mp h ρ).symm
theorem Aeq.trans {a b c} (h : Aeq a b) (h' : Aeq b c) : Aeq a c :=
  aeq_iff_all.mpr fun ρ => (aeq_iff_all.mp h ρ).trans (aeq_iff_all.mp h' ρ)

/-- **И z : for some new z is for every new z** -/
theorem new_iff {x y b b'} : (∃ z, New x y b b' z ∧ Aeq (b.swap x z) (b'.swap y z)) ↔
    ∀ z, New x y b b' z → Aeq (b.swap x z) (b'.swap y z) := by
  constructor
  · rintro ⟨z, hz, h⟩ z' hz'
    refine aeq_of_all (fun ρ => bind z' (free ρ)) (fun _ _ hi => (env_free hi).bind z') fun ρ => ?_
    have := h.trE (bind z (free ρ)) .pv
    rw [swap_new b fun w hw _ => NF.new hz.2.2.1 w hw, swap_new b' fun w hw _ => NF.new hz.2.2.2 w hw] at this
    rw [swap_new b fun w hw _ => NF.new hz'.2.2.1 w hw, swap_new b' fun w hw _ => NF.new hz'.2.2.2 w hw, this]
  · intro h; obtain ⟨z, hz⟩ := new_ex x y b b'; exact ⟨z, hz, h z hz⟩

/-- the same for proposition variables -/
theorem newP_iff {P Q a b} : (∃ R, NewP P Q a b R ∧ Aeq (a.swapP P R) (b.swapP Q R)) ↔
    ∀ R, NewP P Q a b R → Aeq (a.swapP P R) (b.swapP Q R) := by
  constructor
  · rintro ⟨R, hR, h⟩ R' hR'
    have key : ∀ e, (a.swapP P R').trE e (bindP R' .pv) = (b.swapP Q R').trE e (bindP R' .pv) := by
      intro e
      have := h.trE e (bindP R .pv)
      rw [swapP_new a (by rintro w hw _ rfl; exact hR.2.2.1 hw), swapP_new b (by rintro w hw _ rfl; exact hR.2.2.2 hw)] at this
      rw [swapP_new a (by rintro w hw _ rfl; exact hR'.2.2.1 hw), swapP_new b (by rintro w hw _ rfl; exact hR'.2.2.2 hw), this]
    obtain ⟨n, hn⟩ := (a.swapP P R').ins_bound; obtain ⟨m, hm⟩ := (b.swapP Q R').ins_bound
    exact aeq_of_trE (i := fun y τ => (a.swapP P R').ins y τ ∨ (b.swapP Q R').ins y τ) _ _ _
      (free fun _ => .tv (n + m)) (bindP R' .pv) (Nat.le_refl _)
      (env_free fun y h => h.elim (hn _ (by omega) y) (hm _ (by omega) y)) (env_pv.bind R') (fun _ _ => .inl) (fun _ _ => .inr) (key _)
  · intro h; obtain ⟨R, hR⟩ := newP_ex P Q a b; exact ⟨R, hR, h R hR⟩

/-! ## Substitution -/

theorem Tm.up_open (u : Tm) (hu : u.up = u) : ∀ (t : Tm) (k), t.up.openT (k + 1) u = (t.openT k u).up
  | .bv i, k => by
    simp only [up, openT]
    by_cases h : i = k
    · simp [h, hu]
    · by_cases h' : i < k
      · simp [h, h', up]
      · simp only [Nat.add_right_cancel_iff, h, ite_false, Nat.add_lt_add_iff_right, h', up, Tm.bv.injEq]; omega
  | .cn _ _, _ | .con _ _, _ => rfl
  | .app a b, k => by simp only [up, openT, up_open u hu a, up_open u hu b]

theorem NTm.trE_open {e : Nat → Tm} {k u} : ∀ t : NTm, (t.trE e).openT k u = t.trE fun w => (e w).openT k u
  | .var _ | .inst _ _ | .con _ _ => rfl
  | .app t u => by simp only [trE, Tm.openT, trE_open t, trE_open u]

/-- opening the quantifier at depth k gives u to the variable that stands for it -/
theorem NF.trE_open (u : Tm) (hu : u.up = u) : ∀ (a : NF) (e : Nat → Tm) (p : Nat → F) (k), (∀ w k B, (p w).openT k B = p w) → (a.trE e p).openT k u = a.trE (fun w => (e w).openT k u) p := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e p k h; simp only [trE, F.openT, iha e p k h, ihb e p k h]
  | eq | tp => intros; simp only [trE, F.openT, NTm.trE_open]
  | all x τ a ih | ex x τ a ih =>
    intro e p k h
    simp only [trE, F.openT, ih _ p (k + 1) h]
    congr 2; funext w; simp only [bind]; split
    · simp [Tm.openT]
    · exact Tm.up_open u hu _ k
  | pv P => intro e p k h; exact h P k u
  | allP P a ih =>
    intro e p k h
    have : ∀ w k B, (bindP P p w).openT k B = bindP P p w := by
      intro w k B; simp only [bindP]; split
      · rfl
      · have := h w k B
        cases hp : p w <;> rw [hp] at this <;> simp only [F.upP] <;> first | rfl | exact this
    simp only [trE, F.openT, ih e _ k this]
  | _ => intros; rfl

theorem NF.trE_openP (B : F) (hB : B.upP = B) : ∀ (a : NF) (e : Nat → Tm) (p : Nat → F) (k),
    (∀ w, (∃ j, p w = .pb j) ∨ ∃ Q, p w = .pv Q) → (a.trE e p).openP k B = a.trE e fun w => (p w).openP k B := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e p k h; simp only [trE, F.openP, iha e p k h, ihb e p k h]
  | all x τ a ih | ex x τ a ih => intro e p k h; simp only [trE, F.openP, ih _ p k h]
  | allP P a ih =>
    intro e p k h
    have h1 : ∀ w, (∃ j, bindP P p w = .pb j) ∨ ∃ Q, bindP P p w = .pv Q := by
      intro w; simp only [bindP]; split
      · exact .inl ⟨0, rfl⟩
      · rcases h w with ⟨j, hj⟩ | ⟨Q, hj⟩ <;> rw [hj]
        · exact .inl ⟨_, rfl⟩
        · exact .inr ⟨_, rfl⟩
    simp only [trE, F.openP, ih e _ (k + 1) h1]
    congr 2; funext w; simp only [bindP]; split
    · simp [F.openP]
    · rcases h w with ⟨i, hj⟩ | ⟨Q, hj⟩ <;> rw [hj]
      · show F.openP (.pb (i + 1)) (k + 1) B = (F.openP (.pb i) k B).upP
        simp only [F.openP]
        by_cases h : i = k
        · simp [h, hB]
        · by_cases h' : i < k
          · simp [h, h', F.upP]
          · simp only [Nat.add_right_cancel_iff, h, ite_false, Nat.add_lt_add_iff_right, h', F.upP, F.pb.injEq]; omega
      · rfl
  | _ => intros; rfl

theorem NTm.up_tr (ρ) : ∀ t : NTm, (t.tr ρ).up = t.tr ρ
  | .var _ | .inst _ _ | .con _ _ => rfl
  | .app t u => by simp only [tr, trE, Tm.up]; exact congr (congrArg _ (up_tr ρ t)) (up_tr ρ u)
theorem NF.upP_tr (ρ) (a : NF) : (a.tr ρ).upP = a.tr ρ := by cases a <;> rfl

theorem NTm.sub_trE {x s u} {e : Nat → Tm} (h : s.trE e = u) : ∀ t : NTm,
    (NTm.sub x s t).trE e = t.trE fun w => if w = x then u else e w
  | .var y => by simp only [NTm.sub, trE]; split <;> simp_all [trE]
  | .inst _ _ | .con _ _ => rfl
  | .app t t' => by simp only [NTm.sub, trE, sub_trE h t, sub_trE h t']

theorem bind_free {ρ : Nat → Ty} {e : Nat → Tm} {z} {φ : Nat → Prop} (h : ∀ w, φ w → e w = free ρ w) (hz : ¬ φ z) :
    ∀ w, φ w → bind z e w = free ρ w := by
  intro w hw
  have : w ≠ z := by rintro rfl; exact hz hw
  simp only [bind, this, ite_false, h w hw]; rfl

theorem Sub.trE {ρ x t a a'} (h : Sub x t a a') : ∀ (e : Nat → Tm) p, (∀ w, t.fvar w → e w = free ρ w) →
    a'.trE e p = a.trE (fun w => if w = x then t.tr ρ else e w) p := by
  induction h with
  | top | bot | pv => intros; rfl
  | and _ _ iha ihb | or _ _ iha ihb | imp _ _ iha ihb => intro e p h; simp only [NF.trE, iha e p h, ihb e p h]
  | eq | tp => intro e p h; simp only [NF.trE, NTm.sub_trE (NTm.trE_congr t h)]
  | @allx τ a | @exx τ a =>
    intro e p h; simp only [NF.trE]; congr 2; funext w; simp only [bind]; split <;> simp_all
  | @all y τ a a' z hy hz h1 h2 _ ih | @ex y τ a a' z hy hz h1 h2 _ ih =>
    intro e p h
    simp only [NF.trE, ih (bind z e) p (bind_free h fun hw => h1 (.inl hw))]
    congr 1
    refine a.trE_swap fun w hw => ?_
    by_cases e1 : w = y
    · simp [sw, bind, e1, hz]
    · have e2 : w ≠ z := by rintro rfl; exact h2 (.inl ⟨hw, e1⟩)
      by_cases e3 : w = x
      · simp [sw, bind, e3, Ne.symm hy, Ne.symm hz, NTm.up_tr]
      · simp [sw, bind, e1, e2, e3]
  | allP _ ih => intro e p h; simp only [NF.trE, ih e _ h]

/-- **[x ↦ t] A is opening the quantifier**: `openT` in the rules of Notes.lean, whichever names were chosen -/
theorem sub_tr {x t a a'} (ρ : Nat → Ty) (h : Sub x t a a') : a'.tr ρ = (a.body ρ x).openT 0 (t.tr ρ) := by
  rw [NF.body, NF.trE_open _ (NTm.up_tr ρ t) _ _ _ _ fun _ _ _ => rfl, NF.tr, h.trE (ρ := ρ) (free ρ) .pv fun _ _ => rfl]
  congr 1; funext w; simp only [bind]; split
  · simp [Tm.openT]
  · rfl

theorem SubP.trE {ρ P B a a'} (h : SubP P B a a') : ∀ (e : Nat → Tm) (p : Nat → F), (∀ w, B.fvar w → e w = free ρ w) →
    (∀ Q, B.FVP Q → p Q = .pv Q) → a'.trE e p = a.trE e fun Q => if Q = P then B.tr ρ else p Q := by
  induction h with
  | pvP => intro e p h h'; simp only [NF.trE, ite_true]; exact B.trE_congr h h'
  | pv hQ => intros; simp [NF.trE, hQ]
  | top | bot | eq | tp => intros; rfl
  | and _ _ iha ihb | or _ _ iha ihb | imp _ _ iha ihb => intro e p h h'; simp only [NF.trE, iha e p h h', ihb e p h h']
  | @all x τ a a' z h1 h2 _ ih | @ex x τ a a' z h1 h2 _ ih =>
    intro e p h h'
    simp only [NF.trE, ih (bind z e) p (bind_free h fun hw => h1 (.inl hw)) h', swap_new a (new_all (x := x) (τ := τ) (a := a) h2)]
  | allPP =>
    intro e p h h'; simp only [NF.trE]; congr 2; funext w; simp only [bindP]; split <;> simp_all
  | @allP Q a a' R hQ hR h1 h2 _ ih =>
    intro e p h h'
    have hp : ∀ w, B.FVP w → bindP R p w = .pv w := by
      intro w hw
      have : w ≠ R := by rintro rfl; exact h1 hw
      simp only [bindP, this, ite_false, h' w hw]; rfl
    simp only [NF.trE, ih e (bindP R p) h hp]
    congr 1
    refine a.trE_swapP fun w hw => ?_
    by_cases e1 : w = Q
    · simp [sw, bindP, e1, hR]
    · have e2 : w ≠ R := by rintro rfl; exact h2 ⟨hw, e1⟩
      by_cases e3 : w = P
      · simp [sw, bindP, e3, Ne.symm hQ, Ne.symm hR, NF.upP_tr]
      · simp [sw, bindP, e1, e2, e3]

/-- **[P ↦ B] A is opening the quantifier**, `openP` in the rules -/
theorem subP_tr {P B a a'} (ρ : Nat → Ty) (h : SubP P B a a') : a'.tr ρ = (a.bodyP ρ P).openP 0 (B.tr ρ) := by
  rw [NF.bodyP, NF.trE_openP _ (NF.upP_tr ρ B) _ _ _ _ (env_pv.bind P).var, NF.tr,
    h.trE (ρ := ρ) (free ρ) .pv (fun _ _ => rfl) fun _ _ => rfl]
  congr 1; funext w; simp only [bindP]; split
  · simp [F.openP]
  · rfl

/-- there is always a result -/
theorem sub_ex (x t) : ∀ (n : Nat) (a : NF), a.size ≤ n → ∃ a', Sub x t a a' := by
  intro n a hn
  have new : ∀ b : NF, ∃ z, z ≠ x ∧ ¬ t.FV z ∧ ¬ b.FV z := by
    intro b; obtain ⟨n, hn⟩ := t.fv_bound; obtain ⟨m, hm⟩ := b.fv_bound
    exact ⟨n + m + x + 1, by omega, hn _ (by omega), (hm _ (by omega)).1⟩
  cases a with
  | top => exact ⟨_, .top⟩
  | bot => exact ⟨_, .bot⟩
  | pv => exact ⟨_, .pv⟩
  | eq => exact ⟨_, .eq⟩
  | tp => exact ⟨_, .tp⟩
  | _ =>
    cases n with
    | zero => simp [NF.size] at hn
    | succ n =>
    simp only [NF.size] at hn
    first
    | (rename_i a b
       obtain ⟨a', ha⟩ := sub_ex x t n a (by omega); obtain ⟨b', hb⟩ := sub_ex x t n b (by omega)
       first
       | exact ⟨_, .and ha hb⟩
       | exact ⟨_, .or ha hb⟩
       | exact ⟨_, .imp ha hb⟩)
    | (rename_i P a; obtain ⟨a', ha⟩ := sub_ex x t n a (by omega); exact ⟨_, .allP ha⟩)
    | (rename_i y τ a
       by_cases hy : y = x
       · subst hy; first | exact ⟨_, .allx⟩ | exact ⟨_, .exx⟩
       · first
         | (obtain ⟨z, h1, h2, h3⟩ := new (.all y τ a)
            obtain ⟨a', ha⟩ := sub_ex x t n (a.swap y z) (by rw [size_swap]; omega); exact ⟨_, .all z hy h1 h2 h3 ha⟩)
         | (obtain ⟨z, h1, h2, h3⟩ := new (.ex y τ a)
            obtain ⟨a', ha⟩ := sub_ex x t n (a.swap y z) (by rw [size_swap]; omega); exact ⟨_, .ex z hy h1 h2 h3 ha⟩))

theorem subP_ex (P B) : ∀ (n : Nat) (a : NF), a.size ≤ n → ∃ a', SubP P B a a' := by
  intro n a hn
  have new : ∀ b : NF, ∃ z, z ≠ P ∧ (¬ B.FV z ∧ ¬ B.FVP z) ∧ ¬ b.FV z ∧ ¬ b.FVP z := by
    intro b; obtain ⟨n, hn⟩ := B.fv_bound; obtain ⟨m, hm⟩ := b.fv_bound
    exact ⟨n + m + P + 1, by omega, hn _ (by omega), hm _ (by omega)⟩
  cases a with
  | top => exact ⟨_, .top⟩
  | bot => exact ⟨_, .bot⟩
  | pv Q => by_cases h : Q = P
            · subst h; exact ⟨_, .pvP⟩
            · exact ⟨_, .pv h⟩
  | eq => exact ⟨_, .eq⟩
  | tp => exact ⟨_, .tp⟩
  | _ =>
    cases n with
    | zero => simp [NF.size] at hn
    | succ n =>
    simp only [NF.size] at hn
    first
    | (rename_i a b
       obtain ⟨a', ha⟩ := subP_ex P B n a (by omega); obtain ⟨b', hb⟩ := subP_ex P B n b (by omega)
       first
       | exact ⟨_, .and ha hb⟩
       | exact ⟨_, .or ha hb⟩
       | exact ⟨_, .imp ha hb⟩)
    | (rename_i Q a
       by_cases hQ : Q = P
       · subst hQ; exact ⟨_, .allPP⟩
       · obtain ⟨z, h1, h2, h3⟩ := new (.allP Q a)
         obtain ⟨a', ha⟩ := subP_ex P B n (a.swapP Q z) (by rw [size_swapP]; omega); exact ⟨_, .allP z hQ h1 h2.2 h3.2 ha⟩)
    | (rename_i y τ a
       obtain ⟨z, _, h2, h3⟩ := new (.all y τ a)
       obtain ⟨a', ha⟩ := subP_ex P B n (a.swap y z) (by rw [size_swap]; omega)
       first
       | exact ⟨_, .all z h2.1 h3.1 ha⟩
       | exact ⟨_, .ex z h2.1 h3.1 ha⟩)

/-- the results for different new names are α-equivalent -/
theorem sub_unique {x t a a' a''} (h : Sub x t a a') (h' : Sub x t a a'') : Aeq a' a'' :=
  aeq_iff_all.mpr fun ρ => (sub_tr ρ h).trans (sub_tr ρ h').symm
theorem subP_unique {P B a a' a''} (h : SubP P B a a') (h' : SubP P B a a'') : Aeq a' a'' :=
  aeq_iff_all.mpr fun ρ => (subP_tr ρ h).trans (subP_tr ρ h').symm

/-! ## Free variables -/

theorem Tm.occ_up (y) : ∀ t : Tm, t.up.occ y ↔ t.occ y
  | .bv _ | .cn _ _ | .con _ _ => Iff.rfl
  | .app a b => by simp only [up, occ, occ_up y a, occ_up y b]

theorem NTm.occ_trE {y} {e : Nat → Tm} : ∀ t : NTm, (t.trE e).occ y ↔ (∃ w, t.fvar w ∧ (e w).occ y) ∨ ∃ τ, t.ins y τ
  | .var x => by simp [trE, fvar, ins]
  | .inst x τ => by simp [trE, fvar, ins, Tm.occ, eq_comm]
  | .con _ _ => by simp [trE, fvar, ins, Tm.occ]
  | .app t u => by
    simp only [trE, Tm.occ, occ_trE t, occ_trE u, fvar, ins, or_and_right, exists_or]
    exact or_or_or_comm

theorem NF.occ_trE {y} : ∀ (a : NF) {e : Nat → Tm} {p : Nat → F}, (∀ Q, ¬ (p Q).occ y) →
    ((a.trE e p).occ y ↔ (∃ w, a.fvar w ∧ (e w).occ y) ∨ ∃ τ, a.ins y τ) := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e p h
    simp only [trE, F.occ, iha h, ihb h, fvar, ins, or_and_right, exists_or]; exact or_or_or_comm
  | eq t u => intro e p _; exact (NTm.app t u).occ_trE
  | tp t => intro e p _; exact t.occ_trE
  | all x τ a ih | ex x τ a ih =>
    intro e p h
    simp only [trE, F.occ, ih h, fvar, ins]
    refine or_congr ⟨?_, ?_⟩ Iff.rfl
    · rintro ⟨w, h1, h2⟩; simp only [bind] at h2; split at h2
      · exact h2.elim
      · exact ⟨w, ⟨h1, by assumption⟩, (Tm.occ_up ..).mp h2⟩
    · rintro ⟨w, ⟨h1, h2⟩, h3⟩; exact ⟨w, h1, by simp only [bind, h2, ite_false]; exact (Tm.occ_up ..).mpr h3⟩
  | pv P => intro e p h; simp [trE, fvar, ins, h P]
  | allP P a ih =>
    intro e p h
    refine ih (p := bindP P p) fun Q => ?_
    simp only [bindP]; split
    · exact id
    · have := h Q; cases hp : p Q <;> rw [hp] at this <;> exact this
  | _ => intros; simp [trE, F.occ, fvar, ins]

/-- **y ∈ FV(A) when the name y occurs in the translation** -/
theorem fv_tr {ρ y} (a : NF) : (a.tr ρ).occ y ↔ a.FV y := by
  rw [NF.tr, NF.occ_trE a fun _ => id]; simp [free, Tm.occ, NF.FV]

theorem NF.occP_trE {P} : ∀ (a : NF) {e : Nat → Tm} {p : Nat → F}, (∀ w, (∃ j, p w = .pb j) ∨ ∃ Q, p w = .pv Q) →
    ((a.trE e p).occP P ↔ ∃ w, a.FVP w ∧ p w = .pv P) := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e p h; simp only [trE, F.occP, iha h, ihb h, FVP, or_and_right, exists_or]
  | all x τ a ih | ex x τ a ih => intro e p h; exact ih h
  | pv Q => intro e p h; rcases h Q with ⟨j, hj⟩ | ⟨R, hj⟩ <;> simp [trE, FVP, hj, F.occP]
  | allP Q a ih =>
    intro e p h
    have hb : ∀ w, w ≠ Q → (bindP Q p w = .pv P ↔ p w = .pv P) := by
      intro w hw; rcases h w with ⟨j, hj⟩ | ⟨R, hj⟩ <;> simp [bindP, hw, hj, F.upP]
    have h1 : ∀ w, (∃ j, bindP Q p w = .pb j) ∨ ∃ R, bindP Q p w = .pv R := by
      intro w; by_cases hw : w = Q
      · exact .inl ⟨0, by simp [bindP, hw]⟩
      · rcases h w with ⟨j, hj⟩ | ⟨R, hj⟩ <;> simp [bindP, hw, hj, F.upP]
    simp only [trE, F.occP, ih h1, FVP]
    constructor
    · rintro ⟨w, h2, h3⟩
      have hw : w ≠ Q := by rintro rfl; simp [bindP] at h3
      exact ⟨w, ⟨h2, hw⟩, (hb w hw).mp h3⟩
    · rintro ⟨w, ⟨h2, hw⟩, h3⟩; exact ⟨w, h2, (hb w hw).mpr h3⟩
  | _ => intros; simp [trE, F.occP, FVP]

theorem fvP_tr {ρ P} (a : NF) : (a.tr ρ).occP P ↔ a.FVP P := by
  rw [NF.tr, NF.occP_trE a env_pv.var]; simp

/-! ## α-equivalence in proofs -/

/-- Section 10.3, (annotation): a hypothesis can be used as it is annotated -/
theorem alpha_hyp {S : File} {Γ ρ A B} (h : Hyp S Γ (A.tr ρ)) (e : Aeq A B) : Hyp S Γ (B.tr ρ) := aeq_iff_all.mp e ρ ▸ h
/-- Section 6.4, (=α) -/
theorem alpha_rule {S : File} {ψ φ Γ ρ A B} (h : Dv S ψ φ Γ (A.tr ρ)) (e : Aeq A B) : Dv S ψ φ Γ (B.tr ρ) :=
  aeq_iff_all.mp e ρ ▸ h

/-! ## The rule that was wrong -/

/-- With (x z) B' in place of (y z) B', the rule (∀ =α) relates ∀x : τ . x = t and ∀y : τ . x = t: for B = B' and any
    new z the premise holds, but the two are not α-equivalent and have different translations. -/
theorem old_rule (τ : Ty) (c : Ctor) (σ : Ty) {x y : Nat} (hxy : x ≠ y) :
    let B : NF := .eq (.var x) (.con c σ) τ
    (∀ z, New x y B B z → Aeq (B.swap x z) (B.swap x z)) ∧ ¬ Aeq (.all x τ B) (.all y τ B) ∧
      ∀ ρ, (NF.all x τ B).tr ρ ≠ (NF.all y τ B).tr ρ := by
  have h : ∀ ρ, (NF.all x τ (.eq (.var x) (.con c σ) τ)).tr ρ ≠ (NF.all y τ (.eq (.var x) (.con c σ) τ)).tr ρ := by
    intro ρ h; simp [NF.tr, NF.trE, NTm.trE, bind, hxy, free, Tm.up] at h
  exact ⟨fun _ _ => .refl _, fun h' => h (fun _ => .tnil) (aeq_iff_all.mp h' _), h⟩
