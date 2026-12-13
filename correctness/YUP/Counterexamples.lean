/-
  YUP formalisation: why the side conditions are needed.

  Each example removes one condition from a rule and derives something false from
  hypotheses that are true in some model. The other steps used are ordinary YUP rules.
-/
import YUP.Soundness

namespace YUP

/-! ## The new rules still do what `we get` is for -/

def P : F := .pv 0
def Q : F := .pv 1
def neg (a : F) : F := .imp a .bot
/-- [DNE] : ∀P : prop . ((P ⇒ ⊥) ⇒ ⊥) ⇒ P -/
def DNE : F := .allP (.imp (neg (neg (.pb 0))) (.pb 0))

/-- natural_deduction_2: [DNE] at P or (P ⇒ ⊥) -/
example : D [] [DNE] (.imp (neg (neg (.or P (neg P)))) (.or P (neg P))) :=
  D.weGet (List.Mem.head _)
    (Inst.step (.or P (neg P)) (by simp [P, neg, F.lcT]) (by simp [P, neg, F.lcP]) Inst.id)
    (D.byH (List.Mem.head _))

/-- [P to Q] : P ⇒ Q together with [DNE] cannot prove Falsity under the new rules -/
example : ¬ D [] [.imp P Q, DNE] .bot := by
  apply consistent
  let M0 : Model := ⟨fun _ _ => .nil, fun _ _ => True⟩
  let ρ0 : Nat → V := fun _ => .nil
  let v0 : Nat → Prop := fun _ => False
  refine ⟨M0, ρ0, ρ0, v0, v0, ?_, ?_⟩
  · intro x τ h; simp [lookup] at h
  · intro g hg
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hg
    rcases hg with h | h
    · subst h; simp [P, Q, F.eval, v0]
    · subst h
      intro q
      simp only [F.eval, DNE, neg, scons]
      exact fun h => Classical.byContradiction h

/-! ## The old `we get`: instantiating a hypothesis without ∀P : prop -/

/-- [P ↦ B] on a free (signature) proposition variable -/
def F.substP : F → Nat → F → F
  | .pv R,     n, B => if R = n then B else .pv R
  | .and a b,  n, B => .and (a.substP n B) (b.substP n B)
  | .or a b,   n, B => .or (a.substP n B) (b.substP n B)
  | .imp a b,  n, B => .imp (a.substP n B) (b.substP n B)
  | .all τ a,  n, B => .all τ (a.substP n B)
  | .ex τ a,   n, B => .ex τ (a.substP n B)
  | .allP a,   n, B => .allP (a.substP n B)
  | a,         _, _ => a

/-- hypotheses, ⊤R and ⊃L, plus the old rule (on any hypothesis, substituting everywhere) -/
inductive DOld : List F → F → Prop where
  | byH  {Γ : List F} {a : F} : a ∈ Γ → DOld Γ a
  | topR {Γ : List F} : DOld Γ .top
  | impE {Γ : List F} {a b : F} : DOld Γ (.imp a b) → DOld Γ a → DOld Γ b
  | weGet {Γ : List F} {a : F} (n : Nat) (B : F) : DOld Γ a → DOld Γ (a.substP n B)

/-- from [P to Q] : P ⇒ Q alone, the old rule proves Falsity ... -/
example : DOld [.imp P Q] .bot := by
  have h1 : DOld [.imp P Q] (.imp .top Q) := DOld.weGet 0 .top (DOld.byH (List.Mem.head _))
  have h2 : DOld [.imp P Q] (.imp .top .bot) := DOld.weGet 1 .bot h1
  exact DOld.impE h2 DOld.topR

/-- ... although [P to Q] is true when P is false -/
example (M : Model) (ρ e : Nat → V) : Holds M ρ e (fun _ => False) (fun _ => False) [.imp P Q] := by
  intro g hg
  simp only [List.mem_cons, List.not_mem_nil, or_false] at hg
  subst hg; simp [P, Q, F.eval]

/-! ## (∀prop R) without the freshness condition -/

inductive DNoFreshP : List F → F → Prop where
  | byH  {Γ : List F} {a : F} : a ∈ Γ → DNoFreshP Γ a
  | allPR {Γ : List F} {a : F} (R : Nat) : DNoFreshP Γ (a.openP 0 (.pv R)) → DNoFreshP Γ (.allP a)
  | weGet {Γ : List F} {a : F} (B : F) : DNoFreshP Γ (.allP a) → DNoFreshP Γ (a.openP 0 B)

/-- with [q] : Q in scope (true when Q is true), ∀Q : prop . Q, instantiated to Falsity -/
example : DNoFreshP [Q] .bot :=
  DNoFreshP.weGet (a := .pb 0) .bot (DNoFreshP.allPR 1 (DNoFreshP.byH (List.Mem.head _)))

/-! ## (∀R) without the freshness condition (the capture bug) -/

inductive DNoFreshT : List F → F → Prop where
  | byH  {Γ : List F} {a : F} : a ∈ Γ → DNoFreshT Γ a
  | allR {Γ : List F} {τ : Ty} {a : F} (y : Nat) :
      DNoFreshT Γ (a.openT 0 (.fv y)) → DNoFreshT Γ (.all τ a)

/-- with [h] : y = zero in scope, the rule without freshness proves ∀ x : nat . x = zero ... -/
example : DNoFreshT [.eq (.fv 0) .zero .nat] (.all .nat (.eq (.bv 0) .zero .nat)) :=
  DNoFreshT.allR 0 (DNoFreshT.byH (List.Mem.head _))

/-- ... which is false where y = zero is true -/
example (M : Model) (e : Nat → V) :
    Holds M (fun _ => .n 0) e (fun _ => False) (fun _ => False) [.eq (.fv 0) .zero .nat] ∧
    ¬ (F.all .nat (.eq (.bv 0) .zero .nat)).eval M (fun _ => .n 0) e (fun _ => False) (fun _ => False) := by
  constructor
  · intro g hg
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hg
    subst hg; rfl
  · intro h
    have := h (.n 1) ⟨1, rfl⟩
    simp [F.eval, Tm.eval, scons] at this

end YUP
