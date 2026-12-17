/-
  YUP formalisation: the rules of notes.tex.

  Each constructor is one rule; the comment gives its name in the notes.
  `Typ sg ψ true t τ` is type inference  ψ ⊢ t ⇒ τ, `Typ sg ψ false t τ` is type checking  ψ ⊢ t ⇐ τ.
-/
import YUP.Semantics

namespace YUP

/-- term type inference and checking (notes: Section 2, implementation rules, Section 12) -/
inductive Typ (sg : Sig) (ψ : Ctx) : Bool → Tm → Ty → Prop where
  | var  {x : Nat} {τ : Ty} : lookup ψ x = some τ → Typ sg ψ true (.fv x) τ                  -- (var)
  | app  {f t : Tm} {a b : Ty} :
      Typ sg ψ true f (.arrow a b) → Typ sg ψ false t a → Typ sg ψ true (.app f t) b                -- (app)
  | zero : Typ sg ψ true .zero .nat                                                         -- (nat-zero)
  | suc  {t : Tm} : Typ sg ψ false t .nat → Typ sg ψ true (.suc t) .nat                         -- (nat-suc-n)
  | tt   : Typ sg ψ true .tt .bool                                                          -- (bool-true)
  | ff   : Typ sg ψ true .ff .bool                                                          -- (bool-false)
  | nil  {τ : Ty} : Typ sg ψ false .nil (.list τ)                                           -- (list-nil)
  | cons {a b : Tm} {τ : Ty} :
      Typ sg ψ false a τ → Typ sg ψ false b (.list τ) → Typ sg ψ false (.cons a b) (.list τ)        -- (list-cons)
  | pair {a b : Tm} {τ₁ τ₂ : Ty} :
      Typ sg ψ false a τ₁ → Typ sg ψ false b τ₂ → Typ sg ψ false (.pair a b) (.pair τ₁ τ₂)          -- (pairs)
  | infer {t : Tm} {τ : Ty} : Typ sg ψ true t τ → Typ sg ψ false t τ                           -- (inference case)
  | con  {d c : Nat} {ps : Ty} :
      c < (sg.decl d).ctors.length → Typ sg ψ true (.con d c) (ctorTy sg d c ps)          -- (constructor)

/-- equality through congruence (notes: Section 8.2): t = u holds in every model of the equations E -/
def Entails (E : List (Tm × Tm)) (t u : Tm) : Prop :=
  ∀ (M : Model) (ρ e : Nat → V), (∀ p ∈ E, p.1.eval M ρ e = p.2.eval M ρ e) →
    t.eval M ρ e = u.eval M ρ e

/-- evaluation (notes: Section 16): rewriting subterms with the instances I, l to r -/
inductive Ev (I : List (Tm × Tm)) : Tm → Tm → Prop where
  | refl (t : Tm) : Ev I t t
  | step {l r : Tm} : (l, r) ∈ I → Ev I l r
  | trans {t u w : Tm} : Ev I t u → Ev I u w → Ev I t w
  | app {f f' a a' : Tm} : Ev I f f' → Ev I a a' → Ev I (.app f a) (.app f' a')
  | suc {a a' : Tm} : Ev I a a' → Ev I (.suc a) (.suc a')
  | cons {a a' b b' : Tm} : Ev I a a' → Ev I b b' → Ev I (.cons a b) (.cons a' b')
  | pair {a a' b b' : Tm} : Ev I a a' → Ev I b b' → Ev I (.pair a b) (.pair a' b')

/-- spine application  ψ;Γ ⊢ s : A ≫ C  (notes: Section 9.2) -/
inductive Spine (sg : Sig) (ψ : Ctx) (Γ : List F) : F → F → Prop where
  | id  {a : F} : Spine sg ψ Γ a a                                                          -- (id-spine-app)
  | imp {b c d : F} : b ∈ Γ → Spine sg ψ Γ c d → Spine sg ψ Γ (.imp b c) d                     -- (⊃-spine-app)
  | all {t : Tm} {τ : Ty} {a d : F} :
      Typ sg ψ false t τ → Spine sg ψ Γ (a.openT 0 t) d → Spine sg ψ Γ (.all τ a) d               -- (∀-spine-app)

/-- instantiations  ψ;Γ ⊢ ins : A ≫ C  (notes: Section 11.5); B.lcT 0 ∧ B.lcP 0 is what  ψ ⊢ B prop
    needs here: B has no dangling bound variables -/
inductive Inst : F → F → Prop where
  | id {a : F} : Inst a a                                                                -- (id-ins)
  | step {a d : F} (B : F) : B.lcT 0 → B.lcP 0 → Inst (a.openP 0 B) d → Inst (.allP a) d -- (∀prop-spine-app)

/-- the context x₁ : τ₁, ..., xₙ : τₙ -/
def ctxOf : List Nat → List Ty → Ctx
  | x :: xs, t :: ts => (x, t) :: ctxOf xs ts
  | _,       _       => []

/-- the induction hypotheses A[x ↦ xᵢ], one for each recursive argument xᵢ, in order -/
def ihs (a : F) : List Nat → List Arg → List F
  | x :: xs, .self :: as => a.openT 0 (.fv x) :: ihs a xs as
  | _ :: xs, .ty _ :: as => ihs a xs as
  | _,       _           => []

/-- the constructors: the built-in ones, and constructor c of datatype d -/
inductive Key where
  | zero | suc | nil | cons | tt | ff | pair
  | con (d c : Nat)
  deriving DecidableEq

/-- `CtorApp sg τ t k ts`: t is constructor k of type τ applied to all its arguments ts -/
inductive CtorApp (sg : Sig) : Ty → Tm → Key → List Tm → Prop where
  | zero : CtorApp sg .nat .zero .zero []
  | suc  {s : Tm} : CtorApp sg .nat (.suc s) .suc [s]
  | nil  {σ : Ty} : CtorApp sg (.list σ) .nil .nil []
  | cons {σ : Ty} {a b : Tm} : CtorApp sg (.list σ) (.cons a b) .cons [a, b]
  | tt   : CtorApp sg .bool .tt .tt []
  | ff   : CtorApp sg .bool .ff .ff []
  | pair {σ₁ σ₂ : Ty} {a b : Tm} : CtorApp sg (.pair σ₁ σ₂) (.pair a b) .pair [a, b]
  | con  {d c : Nat} {ps : Ty} {ts : List Tm} :
      ts.length = (sg.args d c).length → CtorApp sg (.data d ps) (apps (.con d c) ts) (.con d c) ts

/-- `EqConj ts us C`: C is a conjunction (any bracketing) of equations tᵢ = uᵢ between arguments
    in the same position (any of them, in any order, at any type annotation) -/
inductive EqConj (ts us : List Tm) : F → Prop where
  | leaf {a b : Tm} {τ : Ty} : (a, b) ∈ ts.zip us → EqConj ts us (.eq a b τ)
  | and  {A B : F} : EqConj ts us A → EqConj ts us B → EqConj ts us (.and A B)

/-- proofs  ψ;Γ ⊢ p : A  (notes: Sections 4, 5, 7, 8, 9, 11) -/
inductive D (sg : Sig) : Ctx → List F → F → Prop where
  | topR {ψ : Ctx} {Γ : List F} : D sg ψ Γ .top                                             -- (⊤R)
  | botL {ψ : Ctx} {Γ : List F} {c : F} : .bot ∈ Γ → D sg ψ Γ c                             -- (⊥L)
  | andR {ψ : Ctx} {Γ : List F} {a b : F} :
      D sg ψ Γ a → D sg ψ Γ b → D sg ψ Γ (.and a b)                                               -- (∧R)
  | andL {ψ : Ctx} {Γ : List F} {a b c : F} :
      .and a b ∈ Γ → D sg ψ (a :: b :: Γ) c → D sg ψ Γ c                                       -- (∧L)
  | orR1 {ψ : Ctx} {Γ : List F} {a b : F} : D sg ψ Γ a → D sg ψ Γ (.or a b)                     -- (∨R₁)
  | orR2 {ψ : Ctx} {Γ : List F} {a b : F} : D sg ψ Γ b → D sg ψ Γ (.or a b)                     -- (∨R₂)
  | orL  {ψ : Ctx} {Γ : List F} {a b c : F} :
      .or a b ∈ Γ → D sg ψ (a :: Γ) c → D sg ψ (b :: Γ) c → D sg ψ Γ c                             -- (∨L)
  | impR {ψ : Ctx} {Γ : List F} {a b : F} : D sg ψ (a :: Γ) b → D sg ψ Γ (.imp a b)             -- (⊃R)
  | impL {ψ : Ctx} {Γ : List F} {a b c : F} :
      .imp a b ∈ Γ → D sg ψ Γ a → D sg ψ (b :: Γ) c → D sg ψ Γ c                                   -- (⊃L)
  | byH  {ψ : Ctx} {Γ : List F} {a : F} : a ∈ Γ → D sg ψ Γ a                                 -- (by)
  | exR  {ψ : Ctx} {Γ : List F} {a : F} {τ : Ty} {t : Tm} :
      Typ sg ψ false t τ → D sg ψ Γ (a.openT 0 t) → D sg ψ Γ (.ex τ a)                             -- (∃R)
  | exL  {ψ : Ctx} {Γ : List F} {a c : F} {τ : Ty} (y : Nat) :
      .ex τ a ∈ Γ → y ∉ fvsTL Γ → y ∉ c.fvsT →
      D sg ((y, τ) :: ψ) (a.openT 0 (.fv y) :: Γ) c → D sg ψ Γ c                                -- (∃L)
  | allR {ψ : Ctx} {Γ : List F} {a : F} {τ : Ty} (y : Nat) :
      y ∉ fvsTL Γ → y ∉ (F.all τ a).fvsT →
      D sg ((y, τ) :: ψ) Γ (a.openT 0 (.fv y)) → D sg ψ Γ (.all τ a)                            -- (∀R)
  | allL {ψ : Ctx} {Γ : List F} {a c : F} {τ : Ty} {t : Tm} :
      .all τ a ∈ Γ → Typ sg ψ false t τ → D sg ψ (a.openT 0 t :: Γ) c → D sg ψ Γ c                -- (∀L)
  | indNat {ψ : Ctx} {Γ : List F} {a : F} (n : Nat) :
      n ∉ fvsTL Γ → n ∉ (F.all .nat a).fvsT →
      D sg ψ Γ (a.openT 0 .zero) →
      D sg ((n, .nat) :: ψ) (a.openT 0 (.fv n) :: Γ) (a.openT 0 (.suc (.fv n))) →
      D sg ψ Γ (.all .nat a)                                                                -- (induction-nat)
  | indList {ψ : Ctx} {Γ : List F} {a : F} {τ : Ty} (x xs : Nat) :
      x ∉ fvsTL Γ → x ∉ (F.all (.list τ) a).fvsT →
      xs ∉ fvsTL Γ → xs ∉ (F.all (.list τ) a).fvsT → x ≠ xs →
      D sg ψ Γ (a.openT 0 .nil) →
      D sg ((x, τ) :: (xs, .list τ) :: ψ) (a.openT 0 (.fv xs) :: Γ)
        (a.openT 0 (.cons (.fv x) (.fv xs))) →
      D sg ψ Γ (.all (.list τ) a)                                                           -- (induction-list)
  | indBool {ψ : Ctx} {Γ : List F} {a : F} :
      D sg ψ Γ (a.openT 0 .tt) → D sg ψ Γ (a.openT 0 .ff) → D sg ψ Γ (.all .bool a)               -- (induction-bool)
  | indData {ψ : Ctx} {Γ : List F} {a : F} {d : Nat} {ps : Ty} (xs : Nat → List Nat) :
      (∀ c, c < (sg.decl d).ctors.length → (xs c).length = (sg.args d c).length) →
      (∀ c, c < (sg.decl d).ctors.length → (xs c).Nodup) →
      (∀ c, c < (sg.decl d).ctors.length → ∀ x ∈ xs c,
        x ∉ fvsTL Γ ∧ x ∉ (F.all (.data d ps) a).fvsT) →
      (∀ c, c < (sg.decl d).ctors.length →
        D sg (ctxOf (xs c) ((sg.args d c).map (Arg.type d ps)) ++ ψ)
          (ihs a (xs c) (sg.args d c) ++ Γ)
          (a.openT 0 (apps (.con d c) ((xs c).map .fv)))) →
      D sg ψ Γ (.all (.data d ps) a)                                                     -- (induction on a datatype)
  | byEq {ψ : Ctx} {Γ : List F} {t u : Tm} {τ : Ty} (E : List (Tm × Tm)) :
      (∀ p ∈ E, ∃ τ', F.eq p.1 p.2 τ' ∈ Γ) → Entails E t u → D sg ψ Γ (.eq t u τ)           -- (eq)
  | byEval {ψ : Ctx} {Γ : List F} {t u t' u' : Tm} {τ : Ty} (I E E' : List (Tm × Tm)) :
      (∀ p ∈ I, ∃ a ∈ Γ, ∃ τ', Spine sg ψ Γ a (.eq p.1 p.2 τ')) →
      (∀ p ∈ E, ∃ τ', F.eq p.1 p.2 τ' ∈ Γ) →
      Forall2 (fun p q => Ev I p.1 q.1 ∧ Ev I p.2 q.2) E E' →
      Ev I t t' → Ev I u u' → Entails E' t' u' → D sg ψ Γ (.eq t u τ)                         -- (evaluation)
  | label {ψ : Ctx} {Γ : List F} {a c : F} :
      D sg ψ Γ a → D sg ψ (a :: Γ) c → D sg ψ Γ c                                                 -- (hyp-label)
  | spine {ψ : Ctx} {Γ : List F} {a c : F} :
      a ∈ Γ → Spine sg ψ Γ a c → D sg ψ Γ c                                                    -- (spine-app)
  | allPR {ψ : Ctx} {Γ : List F} {a : F} (P : Nat) :
      P ∉ fvsPL Γ → P ∉ (F.allP a).fvsP →
      D sg ψ Γ (a.openP 0 (.pv P)) → D sg ψ Γ (.allP a)                                        -- (∀prop R)
  | weGet {ψ : Ctx} {Γ : List F} {a a' c : F} :
      a ∈ Γ → Inst a a' → D sg ψ (a' :: Γ) c → D sg ψ Γ c                                      -- (∀prop L), we get
  | distinct {ψ : Ctx} {Γ : List F} {t u : Tm} {τ : Ty} {k k' : Key} {ts us : List Tm} :
      CtorApp sg τ t k ts → CtorApp sg τ u k' us → k ≠ k' →
      Typ sg ψ false t τ → Typ sg ψ false u τ →
      D sg ψ Γ (.imp (.eq t u τ) .bot)                                                     -- (distinctness)
  | inject {ψ : Ctx} {Γ : List F} {t u : Tm} {τ : Ty} {k : Key} {ts us : List Tm} {C : F} :
      CtorApp sg τ t k ts → CtorApp sg τ u k us →
      Typ sg ψ false t τ → Typ sg ψ false u τ → EqConj ts us C →
      D sg ψ Γ (.imp (.eq t u τ) C)                                                        -- (injectivity)

end YUP
