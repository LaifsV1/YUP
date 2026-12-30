/-
  YUP formalisation: the rules of the notes (notes.tex), Sections 13 to 17, and the rules of Sections 2, 4, 5,
  7, 9 and 11 for polymorphic terms. Each definition says which rule it is; the names are those of the notes.

  Written.lean has the rules for proofs exactly as they are written in the notes, with names and proof terms, and
  `Pf.dv` there shows that what they prove is proven by the rules `Dv` here, which are easier to reason about.

  Where the two differ only in how they are written:
  - variables bound by quantifiers are indices, so x_i ≠ x_j and f ∉ x̄ hold by themselves. Names.lean has names, and
    α-equivalence, FV and substitution as in the notes, and shows that they are this;
  - declared types and constructors are numbers, d and (d , i), so different ones have different names;
  - prop is an abstract type, and proposition variables are kept apart from term variables;
  - there are no proof terms, so (therefore) and (=α), which prove the same proposition again, have no rule;
  - in (call), t_k ∈ S compares terms where constructors have their types, as c_τ in Section 17.1;
  - nat, bool, lists and pairs are declared types, so the rules of Section 7 are (induction-T): `indNat`, `indList`,
    `indBool` and `indPair` (ChecksPoly.lean).
  Where `Dv` has more premises than the notes, which always hold for well-formed files, hypotheses and goals:
  - in (eq) and (evaluation), that the equations are well typed (`Pf.dv`), and in (induction-T), that T has all its parameters;
  - in `File.E`, that the patterns and the right side are (`E_typed`, WellTyped.lean). This gives V(p̄) ⊆ x̄ (`E_vars`, Checks.lean).
  Where `Dv` has fewer, so that it can prove more than the notes (which is still sound):
  - hypotheses have no names, so H ≠ _ in (entry) and (hypothesis) is left out, and any hypothesis can be used, not only
    the newest with its name. The same for x : τ ∈ ψ, where names carry their type.
-/
import YUP.Proofs
namespace YUP.Ext

/-- an entry of a file: a `Definitions` entry or a theorem -/
structure Item where
  a : F
  thm : Bool

/-- the declarations Δ, the signature Σ (its proposition variables apart), and the entries Γ₀ -/
structure File where
  dt   : Nat → Decl
  sig  : Nat → Option Ty
  sigP : Nat → Prop
  ents : List Item

/-! ## Section 13: declared types -/

mutual
/-- Δ ; ā ⊢ τ type, where `old` are the declared types that can be used and A the type parameters ā -/
inductive TyOK (dt : Nat → Decl) (old A : Nat → Prop) : Ty → Prop where
  | abs {i} : TyOK dt old A (.abs i)
  | tv {i} : A i → TyOK dt old A (.tv i)
  | arrow {a b} : TyOK dt old A a → TyOK dt old A b → TyOK dt old A (.arrow a b)
  | data {d p} : old d → TysOK dt old A p (dt d).params → TyOK dt old A (.data d p)
/-- a list of n types -/
inductive TysOK (dt : Nat → Decl) (old A : Nat → Prop) : Ty → Nat → Prop where
  | nil : TysOK dt old A .tnil 0
  | cons {p q n} : TyOK dt old A p → TysOK dt old A q n → TysOK dt old A (.tcons p q) (n + 1)
end

/-- (datatype): the other arguments use earlier types and the parameters of the declaration.
    That some constructor has no recursive argument is `Decl.base` -/
def DeclOK (dt : Nat → Decl) (d : Nat) : Prop :=
  ∀ i τ, Arg.ty τ ∈ (dt d).args i → TyOK dt (· < d) (· < (dt d).params) τ

/-- a list of n types σ̄ -/
def Ty.len : Ty → Nat → Prop
  | .tnil, 0 => True
  | .tcons _ q, n + 1 => q.len n
  | _, _ => False

/-- (constructor): c : [ā ↦ σ̄] (τ₁ → ... → τₙ → ā T), where σ̄ are types -/
def ConAt (dt : Nat → Decl) (c : Ctor) (τ : Ty) : Prop :=
  c.2 < (dt c.1).ctors.length ∧ ∃ p : Ty, TysOK dt (fun _ => True) (fun _ => True) p (dt c.1).params ∧ τ = arrows (cargs dt c.1 c.2 p) (.data c.1 p)

/-- ar(c) -/
def ar (dt : Nat → Decl) (c : Ctor) : Nat := ((dt c.1).args c.2).length

/-! ## Sections 2, 11 and 17.2: terms and propositions. Δ are the types of the bound variables -/

/-- the types written in a proposition are well formed, with any type parameters -/
abbrev File.type (S : File) (τ : Ty) : Prop := TyOK S.dt (fun _ => True) (fun _ => True) τ

inductive Tp (S : File) (ψ : List (Nat × Ty)) (Δ : List Ty) : Tm → Ty → Prop where
  | bv {i τ} : Δ[i]? = some τ → Tp S ψ Δ (.bv i) τ
  | var {x τ} : (x, τ) ∈ ψ → Tp S ψ Δ (.cn x τ) τ
  /-- (instance) -/
  | inst {x τ} (σ : Nat → Ty) : S.sig x = some τ → (∀ i, S.type (σ i)) → Tp S ψ Δ (.cn x (τ.subst σ)) (τ.subst σ)
  | con {c τ} : ConAt S.dt c τ → Tp S ψ Δ (.con c τ) τ
  | app {a b s t} : Tp S ψ Δ a (.arrow s t) → Tp S ψ Δ b s → Tp S ψ Δ (.app a b) t

/-- the type prop -/
abbrev Ty.prop : Ty := .abs 0

/-- ψ ⊢ A prop, under m quantifiers ∀P : prop; φ are the proposition variables of ψ -/
inductive Prp (S : File) (ψ : List (Nat × Ty)) (φ : List Nat) : List Ty → Nat → F → Prop where
  | top {Δ m} : Prp S ψ φ Δ m .top
  | bot {Δ m} : Prp S ψ φ Δ m .bot
  | and {Δ m a b} : Prp S ψ φ Δ m a → Prp S ψ φ Δ m b → Prp S ψ φ Δ m (.and a b)
  | or {Δ m a b} : Prp S ψ φ Δ m a → Prp S ψ φ Δ m b → Prp S ψ φ Δ m (.or a b)
  | imp {Δ m a b} : Prp S ψ φ Δ m a → Prp S ψ φ Δ m b → Prp S ψ φ Δ m (.imp a b)
  | eq {Δ m t u τ} : S.type τ → Tp S ψ Δ t τ → Tp S ψ Δ u τ → Prp S ψ φ Δ m (.eq t u τ)
  | all {Δ m τ a} : S.type τ → Prp S ψ φ (τ :: Δ) m a → Prp S ψ φ Δ m (.all τ a)
  | ex {Δ m τ a} : S.type τ → Prp S ψ φ (τ :: Δ) m a → Prp S ψ φ Δ m (.ex τ a)
  | pv {Δ m P} : P ∈ φ ∨ S.sigP P → Prp S ψ φ Δ m (.pv P)
  | pb {Δ m i} : i < m → Prp S ψ φ Δ m (.pb i)
  | allP {Δ m a} : Prp S ψ φ Δ (m + 1) a → Prp S ψ φ Δ m (.allP a)
  | tp {Δ m t} : Tp S ψ Δ t .prop → Prp S ψ φ Δ m (.tp t)

/-! ## Section 14: facts about constructors -/

/-- t₁ = u₁ : τ₁ , ... , tₙ = uₙ : τₙ -/
def eqL (ts us : List Tm) (tys : List Ty) : List F := List.zipWith (fun p τ => .eq p.1 p.2 τ) (ts.zip us) tys

def conj : F → List F
  | .and a b => conj a ++ conj b
  | a => [a]

/-- C ∈ Eqs(t̄ , ū) -/
def Eqs (ts us : List Tm) (tys : List Ty) (C : F) : Prop := C ∈ eqL ts us tys ∨ conj C = eqL ts us tys

/-! ## Section 15.2: patterns. V(p) is `Pat.vars`, sub(p) is `Pat.sub`, p ⋈ q is `Pat.overlap`, and p as a term, with
    the types of its constructors, is `Pat.tm` (Extends.lean) -/

mutual
/-- #ᵢ(p) -/
def Pat.count (i : Nat) : Pat → Nat
  | .var j => if j = i then 1 else 0
  | .con _ _ _ ps => Pat.countL i ps
def Pat.countL (i : Nat) : List Pat → Nat
  | [] => 0
  | p :: ps => p.count i + Pat.countL i ps
end

mutual
/-- p is a pattern of type τ: its constructors have all their arguments -/
inductive PTy (S : File) (Δ : List Ty) : Pat → Ty → Prop where
  | var {i τ} : Δ[i]? = some τ → PTy S Δ (.var i) τ
  | con {c ts ρ ps} : ConAt S.dt c (arrows ts ρ) → ts.length = ar S.dt c → PTyL S Δ ps ts → PTy S Δ (.con c ts ρ ps) ρ
inductive PTyL (S : File) (Δ : List Ty) : List Pat → List Ty → Prop where
  | nil : PTyL S Δ [] []
  | cons {p t ps ts} : PTy S Δ p t → PTyL S Δ ps ts → PTyL S Δ (p :: ps) (t :: ts)
end

/-! ## Section 15.3: definitions -/

/-- τ₁ , ... , τₙ and τ, for the type τ₁ → ... → τₙ → τ, where τ is not a function type -/
def Ty.args : Ty → List Ty
  | .arrow a b => a :: b.args
  | _ => []
def Ty.res : Ty → Ty
  | .arrow _ b => b.res
  | τ => τ

def File.args (S : File) (f : Nat) : List Ty := match S.sig f with | some τ => τ.args | none => []
def File.res (S : File) (f : Nat) : Ty := match S.sig f with | some τ => τ.res | none => .tnil

/-- ∀ over the variables Δ; variable 0 is the innermost -/
def alls : List Ty → F → F
  | [], a => a
  | t :: Δ, a => alls Δ (.all t a)

/-- f p₁ ... pₙ -/
def Entry.lhs (S : File) (en : Entry) : Tm := apps (.cn en.f (arrows (S.args en.f) (S.res en.f))) (Pat.tmL en.ps)

/-- ∀ x̄ : σ̄ . f p₁ ... pₙ = r : τ -/
def Entry.prop (S : File) (en : Entry) : F := alls en.Δ (.eq (en.lhs S) en.rhs (S.res en.f))

/-- Γ, the `Definitions` entries -/
def File.defs (S : File) : List F := (S.ents.filter fun it => !it.thm).map (·.a)

/-- renaming type parameters -/
def renTy (r : Nat → Nat) : Nat → Ty := fun i => .tv (r i)

/-- (x̄ , p̄ , r) ∈ E_f, for f = en.f: the j-th entry of Γ defines f, at the type of f up to renaming its parameters -/
def File.E (S : File) (j : Nat) (en : Entry) : Prop :=
  (∃ r : Nat → Nat, (∀ i i', r i = r i' → i = i') ∧ S.defs[j]? = some ((en.prop S).inst (renTy r))) ∧
  S.sig en.f ≠ none ∧ PTyL S en.Δ en.ps (S.args en.f) ∧ Tp S [] en.Δ en.rhs (S.res en.f)

/-- V ⊢_{f,k} t, where V is a set of terms and n is the number of arguments of f -/
inductive Calls (S : File) (f n k : Nat) (V : Tm → Prop) : Tm → Prop where
  | var {i} : Calls S f n k V (.bv i)
  | con {c τ} : Calls S f n k V (.con c τ)
  | name {g τ} : S.sig g ≠ none → g ≠ f → Calls S f n k V (.cn g τ)
  | app {t u} : Calls S f n k V t → Calls S f n k V u → Calls S f n k V (.app t u)
  | call {τ ts t} : ts.length = n → ts[k]? = some t → V t → (∀ t ∈ ts, Calls S f n k V t) →
      Calls S f n k V (apps (.cn f τ) ts)

/-- (calls): f ▷ g -/
def File.Rhd (S : File) (f g : Nat) : Prop :=
  ∃ j en, S.E j en ∧ en.f = f ∧ en.rhs.occ g ∧ g ≠ f ∧ ∃ j' en', S.E j' en' ∧ en'.f = g

/-- type parameter i is in TP(A) -/
def F.hasTV (i : Nat) : F → Prop
  | .and a b | .or a b | .imp a b => a.hasTV i ∨ b.hasTV i
  | .eq t u τ => t.hasTV i ∨ u.hasTV i ∨ τ.has i
  | .all τ a | .ex τ a => τ.has i ∨ a.hasTV i
  | .allP a => a.hasTV i
  | .tp t => t.hasTV i
  | _ => False

/-- (checked): Γ ⊢ f checked. Condition 5 is that of Section 17.5 -/
structure File.Checked (S : File) (f : Nat) : Prop where
  ne : ∃ j en, S.E j en ∧ en.f = f
  c1 : ∀ j en, S.E j en → en.f = f → ∀ i, i < en.Δ.length → Pat.countL i en.ps = 1
  c2 : ∀ j en j' en', S.E j en → en.f = f → S.E j' en' → en'.f = f → j ≠ j' → ¬ Pat.overlapL en.ps en'.ps
  c3 : ∃ k, ∀ j en, S.E j en → en.f = f →
    Calls S f (S.args f).length k (Smaller en.ps k) en.rhs   -- sub(p_k), which is empty when there is no p_k
  c4 : ¬ Relation.TransGen S.Rhd f f
  c5 : ∀ j en, S.E j en → en.f = f → ∀ i, (en.prop S).hasTV i → (arrows (S.args f) (S.res f)).has i

/-- the j-th entry of Γ is in D -/
def File.InD (S : File) (j : Nat) : Prop := ∃ en, S.E j en ∧ S.Checked en.f

/-- A is the j-th entry of Γ, and A ∈ Γ \ D: an assumption -/
def File.Assm (S : File) (j : Nat) (a : F) : Prop := S.defs[j]? = some a ∧ ¬ S.InD j

/-- (unchecked): Γ ⊢ f unchecked -/
def File.Unchecked (S : File) (f : Nat) : Prop := (∃ j en, S.E j en ∧ en.f = f) ∧ ¬ S.Checked f

/-- (missing): no entry of f applies to the values v̄ -/
structure File.Missing (S : File) (D : Dom) (f : Nat) (vs : List D.U) : Prop where
  dom : S.Checked f
  typed : ∃ θ, Typed D.ty vs ((S.args f).map (Ty.subst θ))
  none : ∀ j en, S.E j en → en.f = f → ∀ θ e, EnvOK θ en.Δ e → Pat.valL D θ e en.ps ≠ vs
  noAssm : ∀ j a, S.Assm j a → ¬ a.occ f

/-! ## Section 16: evaluation -/

/-- σ(t): the terms s for the bound variables -/
def Tm.sub (s : Nat → Tm) : Tm → Tm
  | .bv i => s i
  | .app a b => .app (a.sub s) (b.sub s)
  | t => t

/-- t →_D t' . An entry is used at any types θ for its type parameters -/
inductive EvStep (S : File) (ψ : List (Nat × Ty)) : Tm → Tm → Prop where
  | rule {j en} (θ : Nat → Ty) (s : Nat → Tm) : S.E j en → S.Checked en.f → (∀ i, S.type (θ i)) →
      (∀ i τ, en.Δ[i]? = some τ → Tp S ψ [] (s i) (τ.subst θ)) →
      EvStep S ψ (((en.lhs S).inst θ).sub s) ((en.rhs.inst θ).sub s)
  | appL {t t' u} : EvStep S ψ t t' → EvStep S ψ (.app t u) (.app t' u)
  | appR {t u u'} : EvStep S ψ u u' → EvStep S ψ (.app t u) (.app t u')

/-- t →_D* t' -/
inductive EvSteps (S : File) (ψ : List (Nat × Ty)) : Tm → Tm → Prop where
  | refl {t} : EvSteps S ψ t t
  | step {t t' u} : EvStep S ψ t t' → EvSteps S ψ t' u → EvSteps S ψ t u

/-- t ⇓ = t' -/
def Nf (S : File) (ψ : List (Nat × Ty)) (t t' : Tm) : Prop := EvSteps S ψ t t' ∧ ¬ ∃ u, EvStep S ψ t' u

/-! ## Section 17.3: hypotheses -/

/-- Γ₀ ; Γ ⊢ [H] : A -/
inductive Hyp (S : File) (Γ : List F) : F → Prop where
  | entry {it} (σ : Nat → Ty) : it ∈ S.ents → (∀ i, S.type (σ i)) → Hyp S Γ (it.a.inst σ)
  | hypothesis {a} : a ∈ Γ → Hyp S Γ a

/-- y ∉ FV(Γ₀ , Γ) -/
def Fresh (S : File) (Γ : List F) (y : Nat) : Prop := (∀ it ∈ S.ents, ¬ it.a.occ y) ∧ ∀ g ∈ Γ, ¬ g.occ y

/-- P ∉ FV(Γ₀ , Γ) -/
def FreshP (S : File) (Γ : List F) (P : Nat) : Prop := (∀ it ∈ S.ents, ¬ it.a.occP P) ∧ ∀ g ∈ Γ, ¬ g.occP P

/-! ## Proofs -/

/-- Section 9.2: ψ ; Γ ⊢ s : A ≫ C -/
inductive Spine (S : File) (ψ : List (Nat × Ty)) (Γ : List F) : F → F → Prop where
  | id {a} : Spine S ψ Γ a a
  | imp {b c d} : Hyp S Γ b → Spine S ψ Γ c d → Spine S ψ Γ (.imp b c) d
  | all {t τ a d} : Tp S ψ [] t τ → Spine S ψ Γ (a.openT 0 t) d → Spine S ψ Γ (.all τ a) d

/-- Section 11.5: ψ ; Γ ⊢ ins : A ≫ C -/
inductive Ins (S : File) (ψ : List (Nat × Ty)) (φ : List Nat) : F → F → Prop where
  | id {a} : Ins S ψ φ a a
  | step {a d} (B : F) : Prp S ψ φ [] 0 B → Ins S ψ φ (a.openP 0 B) d → Ins S ψ φ (.allP a) d

/-- the equation [H] : a = b : τ is well typed and holds in the context -/
def EqHyp (S : File) (ψ : List (Nat × Ty)) (Γ : List F) (a b : Tm) : Prop :=
  ∃ τ, Hyp S Γ (.eq a b τ) ∧ Tp S ψ [] a τ ∧ Tp S ψ [] b τ

/-- H̄ᵢ = { [y ↦ x_{i,j}] C | τ_{i,j} = ā T } -/
def ihs (a : F) (τ : Ty) (xs : List Nat) (as : List Arg) : List F :=
  ((xs.zip as).filter fun q => isSelf q.2).map fun q => a.openT 0 (.cn q.1 τ)

/-- Σ ; Γ₀ ; ψ ; Γ ⊢ A . The proof terms are left out: a derivation is the proof -/
inductive Dv (S : File) : List (Nat × Ty) → List Nat → List F → F → Prop where
  -- Section 4
  | topR {ψ φ Γ} : Dv S ψ φ Γ .top
  | botL {ψ φ Γ c} : Hyp S Γ .bot → Dv S ψ φ Γ c
  | andR {ψ φ Γ a b} : Dv S ψ φ Γ a → Dv S ψ φ Γ b → Dv S ψ φ Γ (.and a b)
  | andL {ψ φ Γ a b c} : Hyp S Γ (.and a b) → Dv S ψ φ (a :: b :: Γ) c → Dv S ψ φ Γ c
  | orR1 {ψ φ Γ a b} : Dv S ψ φ Γ a → Dv S ψ φ Γ (.or a b)
  | orR2 {ψ φ Γ a b} : Dv S ψ φ Γ b → Dv S ψ φ Γ (.or a b)
  | orL {ψ φ Γ a b c} : Hyp S Γ (.or a b) → Dv S ψ φ (a :: Γ) c → Dv S ψ φ (b :: Γ) c → Dv S ψ φ Γ c
  | impR {ψ φ Γ a b} : Dv S ψ φ (a :: Γ) b → Dv S ψ φ Γ (.imp a b)
  /-- (⊃L), not used: YUP has no syntax for it -/
  | impL {ψ φ Γ a b c} : Hyp S Γ (.imp a b) → Dv S ψ φ Γ a → Dv S ψ φ (b :: Γ) c → Dv S ψ φ Γ c
  | byH {ψ φ Γ a} : Hyp S Γ a → Dv S ψ φ Γ a
  -- Section 5
  | exR {ψ φ Γ a τ t} : Tp S ψ [] t τ → Dv S ψ φ Γ (a.openT 0 t) → Dv S ψ φ Γ (.ex τ a)
  | exL {ψ φ Γ a c τ} (y : Nat) : Hyp S Γ (.ex τ a) → Fresh S (.ex τ a :: c :: Γ) y →
      Dv S ((y, τ) :: ψ) φ (a.openT 0 (.cn y τ) :: Γ) c → Dv S ψ φ Γ c
  | allR {ψ φ Γ a τ} (y : Nat) : Fresh S (.all τ a :: Γ) y →
      Dv S ((y, τ) :: ψ) φ Γ (a.openT 0 (.cn y τ)) → Dv S ψ φ Γ (.all τ a)
  /-- (∀L), not used: YUP has no syntax for it -/
  | allL {ψ φ Γ a c τ t} : Hyp S Γ (.all τ a) → Tp S ψ [] t τ → Dv S ψ φ (a.openT 0 t :: Γ) c → Dv S ψ φ Γ c
  /-- Sections 7 and 13.5: (induction-T), also for nat, lists, bool and pairs; xs i are the variables x̄ᵢ of case i -/
  | ind {ψ φ Γ a d p} (xs : Nat → List Nat) : p.len (S.dt d).params →
      (∀ i, i < (S.dt d).ctors.length → (xs i).length = ar S.dt (d, i) ∧ (xs i).Nodup ∧
        ∀ x ∈ xs i, Fresh S (.all (.data d p) a :: Γ) x) →
      (∀ i, i < (S.dt d).ctors.length →
        Dv S ((xs i).zip (cargs S.dt d i p) ++ ψ) φ (ihs a (.data d p) (xs i) ((S.dt d).args i) ++ Γ)
          (a.openT 0 (apps (ctor S.dt d i p) (List.zipWith .cn (xs i) (cargs S.dt d i p))))) →
      Dv S ψ φ Γ (.all (.data d p) a)
  /-- Section 8 and 17.4: (eq) -/
  | byEq {ψ φ Γ t u τ} (E : List (Tm × Tm)) : (∀ p ∈ E, EqHyp S ψ Γ p.1 p.2) → Tp S ψ [] t τ → Tp S ψ [] u τ →
      Entails (E.map fun p => (p.1.erase, p.2.erase)) t.erase u.erase → Dv S ψ φ Γ (.eq t u τ)
  /-- Section 16.3 and 17.4: (evaluation); E has aᵢ , bᵢ and the results of evaluating them -/
  | byEval {ψ φ Γ t u τ t' u'} (E : List ((Tm × Tm) × (Tm × Tm))) :
      (∀ p ∈ E, EqHyp S ψ Γ p.1.1 p.1.2 ∧ Nf S ψ p.1.1 p.2.1 ∧ Nf S ψ p.1.2 p.2.2) → Tp S ψ [] t τ → Tp S ψ [] u τ →
      Nf S ψ t t' → Nf S ψ u u' →
      Entails (E.map fun p => (p.2.1.erase, p.2.2.erase)) t'.erase u'.erase → Dv S ψ φ Γ (.eq t u τ)
  -- Section 9
  | label {ψ φ Γ a c} : Prp S ψ φ [] 0 a → Dv S ψ φ Γ a → Dv S ψ φ (a :: Γ) c → Dv S ψ φ Γ c
  | spine {ψ φ Γ a c} : Hyp S Γ a → Spine S ψ Γ a c → Dv S ψ φ Γ c
  -- Section 11
  | allPR {ψ φ Γ a} (P : Nat) : FreshP S (.allP a :: Γ) P → Dv S ψ (P :: φ) Γ (a.openP 0 (.pv P)) → Dv S ψ φ Γ (.allP a)
  | allPL {ψ φ Γ a a' c} : Hyp S Γ a → Ins S ψ φ a a' → Dv S ψ φ (a' :: Γ) c → Dv S ψ φ Γ c
  -- Section 14
  | distinct {ψ φ Γ c d τc τd τ ts us} : c ≠ d → ts.length = ar S.dt c → us.length = ar S.dt d →
      Tp S ψ [] (apps (.con c τc) ts) τ → Tp S ψ [] (apps (.con d τd) us) τ →
      Dv S ψ φ Γ (.imp (.eq (apps (.con c τc) ts) (apps (.con d τd) us) τ) .bot)
  | inject {ψ φ Γ c tys τ ts us C} : tys.length = ar S.dt c → ts.length = ar S.dt c → us.length = ar S.dt c →
      Tp S ψ [] (apps (.con c (arrows tys τ)) ts) τ → Tp S ψ [] (apps (.con c (arrows tys τ)) us) τ → Eqs ts us tys C →
      Dv S ψ φ Γ (.imp (.eq (apps (.con c (arrows tys τ)) ts) (apps (.con c (arrows tys τ)) us) τ) C)

/-! ## Section 17.3: files -/

/-- ⊢ Γ₀, for the declarations and the signature of S (whose own entries are not used) -/
inductive Ok (S : File) : List Item → Prop where
  | nil : Ok S []
  | definition {l a} : Ok S l → Prp { S with ents := l } [] [] [] 0 a → Ok S (l ++ [⟨a, false⟩])
  | theorem {l a} : Ok S l → Prp { S with ents := l } [] [] [] 0 a → Dv { S with ents := l } [] [] [] a →
      Ok S (l ++ [⟨a, true⟩])

/-- Δ and Σ are well formed, and ⊢ Γ₀ -/
structure File.OK (S : File) : Prop where
  decls : ∀ d, DeclOK S.dt d
  sig   : ∀ x τ, S.sig x = some τ → S.type τ
  ents  : Ok S S.ents
end YUP.Ext
