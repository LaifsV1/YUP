/-
  YUP formalisation: the rules of notes.tex.

  Each constructor is one rule; the comment gives its name in the notes.
  `Typ ψ true t τ` is type inference  ψ ⊢ t ⇒ τ, `Typ ψ false t τ` is type checking  ψ ⊢ t ⇐ τ.
-/
import YUP.Semantics

namespace YUP

/-- term type inference and checking (notes: Section 2, implementation rules, Section 12) -/
inductive Typ (ψ : Ctx) : Bool → Tm → Ty → Prop where
  | var  {x : Nat} {τ : Ty} : lookup ψ x = some τ → Typ ψ true (.fv x) τ                  -- (var)
  | app  {f t : Tm} {a b : Ty} :
      Typ ψ true f (.arrow a b) → Typ ψ false t a → Typ ψ true (.app f t) b                -- (app)
  | zero : Typ ψ true .zero .nat                                                         -- (nat-zero)
  | suc  {t : Tm} : Typ ψ false t .nat → Typ ψ true (.suc t) .nat                         -- (nat-suc-n)
  | tt   : Typ ψ true .tt .bool                                                          -- (bool-true)
  | ff   : Typ ψ true .ff .bool                                                          -- (bool-false)
  | nil  {τ : Ty} : Typ ψ false .nil (.list τ)                                           -- (list-nil)
  | cons {a b : Tm} {τ : Ty} :
      Typ ψ false a τ → Typ ψ false b (.list τ) → Typ ψ false (.cons a b) (.list τ)        -- (list-cons)
  | pair {a b : Tm} {τ₁ τ₂ : Ty} :
      Typ ψ false a τ₁ → Typ ψ false b τ₂ → Typ ψ false (.pair a b) (.pair τ₁ τ₂)          -- (pairs)
  | infer {t : Tm} {τ : Ty} : Typ ψ true t τ → Typ ψ false t τ                           -- (inference case)

/-- equality through congruence (notes: Section 8.2): t = u holds in every model of the equations E -/
def Entails (E : List (Tm × Tm)) (t u : Tm) : Prop :=
  ∀ (M : Model) (ρ e : Nat → V), (∀ p ∈ E, p.1.eval M ρ e = p.2.eval M ρ e) →
    t.eval M ρ e = u.eval M ρ e

/-- spine application  ψ;Γ ⊢ s : A ≫ C  (notes: Section 9.2) -/
inductive Spine (ψ : Ctx) (Γ : List F) : F → F → Prop where
  | id  {a : F} : Spine ψ Γ a a                                                          -- (id-spine-app)
  | imp {b c d : F} : b ∈ Γ → Spine ψ Γ c d → Spine ψ Γ (.imp b c) d                     -- (⊃-spine-app)
  | all {t : Tm} {τ : Ty} {a d : F} :
      Typ ψ false t τ → Spine ψ Γ (a.openT 0 t) d → Spine ψ Γ (.all τ a) d               -- (∀-spine-app)

/-- instantiations  ψ;Γ ⊢ ins : A ≫ C  (notes: Section 11.5); B.lcT 0 ∧ B.lcP 0 is what  ψ ⊢ B prop
    needs here: B has no dangling bound variables -/
inductive Inst : F → F → Prop where
  | id {a : F} : Inst a a                                                                -- (id-ins)
  | step {a d : F} (B : F) : B.lcT 0 → B.lcP 0 → Inst (a.openP 0 B) d → Inst (.allP a) d -- (∀prop-spine-app)

/-- proofs  ψ;Γ ⊢ p : A  (notes: Sections 4, 5, 7, 8, 9, 11) -/
inductive D : Ctx → List F → F → Prop where
  | topR {ψ : Ctx} {Γ : List F} : D ψ Γ .top                                             -- (⊤R)
  | botL {ψ : Ctx} {Γ : List F} {c : F} : .bot ∈ Γ → D ψ Γ c                             -- (⊥L)
  | andR {ψ : Ctx} {Γ : List F} {a b : F} :
      D ψ Γ a → D ψ Γ b → D ψ Γ (.and a b)                                               -- (∧R)
  | andL {ψ : Ctx} {Γ : List F} {a b c : F} :
      .and a b ∈ Γ → D ψ (a :: b :: Γ) c → D ψ Γ c                                       -- (∧L)
  | orR1 {ψ : Ctx} {Γ : List F} {a b : F} : D ψ Γ a → D ψ Γ (.or a b)                     -- (∨R₁)
  | orR2 {ψ : Ctx} {Γ : List F} {a b : F} : D ψ Γ b → D ψ Γ (.or a b)                     -- (∨R₂)
  | orL  {ψ : Ctx} {Γ : List F} {a b c : F} :
      .or a b ∈ Γ → D ψ (a :: Γ) c → D ψ (b :: Γ) c → D ψ Γ c                             -- (∨L)
  | impR {ψ : Ctx} {Γ : List F} {a b : F} : D ψ (a :: Γ) b → D ψ Γ (.imp a b)             -- (⊃R)
  | impL {ψ : Ctx} {Γ : List F} {a b c : F} :
      .imp a b ∈ Γ → D ψ Γ a → D ψ (b :: Γ) c → D ψ Γ c                                   -- (⊃L)
  | byH  {ψ : Ctx} {Γ : List F} {a : F} : a ∈ Γ → D ψ Γ a                                 -- (by)
  | exR  {ψ : Ctx} {Γ : List F} {a : F} {τ : Ty} {t : Tm} :
      Typ ψ false t τ → D ψ Γ (a.openT 0 t) → D ψ Γ (.ex τ a)                             -- (∃R)
  | exL  {ψ : Ctx} {Γ : List F} {a c : F} {τ : Ty} (y : Nat) :
      .ex τ a ∈ Γ → y ∉ fvsTL Γ → y ∉ c.fvsT →
      D ((y, τ) :: ψ) (a.openT 0 (.fv y) :: Γ) c → D ψ Γ c                                -- (∃L)
  | allR {ψ : Ctx} {Γ : List F} {a : F} {τ : Ty} (y : Nat) :
      y ∉ fvsTL Γ → y ∉ (F.all τ a).fvsT →
      D ((y, τ) :: ψ) Γ (a.openT 0 (.fv y)) → D ψ Γ (.all τ a)                            -- (∀R)
  | allL {ψ : Ctx} {Γ : List F} {a c : F} {τ : Ty} {t : Tm} :
      .all τ a ∈ Γ → Typ ψ false t τ → D ψ (a.openT 0 t :: Γ) c → D ψ Γ c                -- (∀L)
  | indNat {ψ : Ctx} {Γ : List F} {a : F} (n : Nat) :
      n ∉ fvsTL Γ → n ∉ (F.all .nat a).fvsT →
      D ψ Γ (a.openT 0 .zero) →
      D ((n, .nat) :: ψ) (a.openT 0 (.fv n) :: Γ) (a.openT 0 (.suc (.fv n))) →
      D ψ Γ (.all .nat a)                                                                -- (induction-nat)
  | indList {ψ : Ctx} {Γ : List F} {a : F} {τ : Ty} (x xs : Nat) :
      x ∉ fvsTL Γ → x ∉ (F.all (.list τ) a).fvsT →
      xs ∉ fvsTL Γ → xs ∉ (F.all (.list τ) a).fvsT → x ≠ xs →
      D ψ Γ (a.openT 0 .nil) →
      D ((x, τ) :: (xs, .list τ) :: ψ) (a.openT 0 (.fv xs) :: Γ)
        (a.openT 0 (.cons (.fv x) (.fv xs))) →
      D ψ Γ (.all (.list τ) a)                                                           -- (induction-list)
  | indBool {ψ : Ctx} {Γ : List F} {a : F} :
      D ψ Γ (a.openT 0 .tt) → D ψ Γ (a.openT 0 .ff) → D ψ Γ (.all .bool a)               -- (induction-bool)
  | byEq {ψ : Ctx} {Γ : List F} {t u : Tm} {τ : Ty} (E : List (Tm × Tm)) :
      (∀ p ∈ E, ∃ τ', F.eq p.1 p.2 τ' ∈ Γ) → Entails E t u → D ψ Γ (.eq t u τ)           -- (eq)
  | label {ψ : Ctx} {Γ : List F} {a c : F} :
      D ψ Γ a → D ψ (a :: Γ) c → D ψ Γ c                                                 -- (hyp-label)
  | spine {ψ : Ctx} {Γ : List F} {a c : F} :
      a ∈ Γ → Spine ψ Γ a c → D ψ Γ c                                                    -- (spine-app)
  | allPR {ψ : Ctx} {Γ : List F} {a : F} (P : Nat) :
      P ∉ fvsPL Γ → P ∉ (F.allP a).fvsP →
      D ψ Γ (a.openP 0 (.pv P)) → D ψ Γ (.allP a)                                        -- (∀prop R)
  | weGet {ψ : Ctx} {Γ : List F} {a a' c : F} :
      a ∈ Γ → Inst a a' → D ψ (a' :: Γ) c → D ψ Γ c                                      -- (∀prop L), we get

end YUP
