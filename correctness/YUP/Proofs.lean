/-
  YUP formalisation: the rules of the notes, for polymorphic terms in standard models
  (notes, Sections 15 to 17).

  Names, [] and constructors carry the type they are used at (`Tm`, Extends.lean). `equality on` and
  evaluation compare names with their types and constructors without (`Tm.erase`), as the checker does. A local variable y : τ of a proof is a name `cn y τ` that
  occurs nowhere else, so there is no separate context: every name has a value at every type. A rigid
  type parameter 'a is `tv i`.

  `Dv sg Γ A` is  Γ ⊢ A . The declared types sg include nat, bool, lists and pairs, so there is one
  induction rule, one distinctness rule and one injectivity rule for all of them.
-/
import YUP.Standard
import YUP.Semantics
namespace YUP.Ext

/-- propositions -/
inductive F where
  | top
  | bot
  | and (a b : F)
  | or (a b : F)
  | imp (a b : F)
  | eq (t u : Tm) (τ : Ty)
  | all (τ : Ty) (a : F)
  | ex (τ : Ty) (a : F)
  | pv (P : Nat)            -- proposition variable of the signature, or fixed by a proof
  | pb (i : Nat)            -- proposition variable bound by ∀P : prop
  | allP (a : F)
  | tp (t : Tm)             -- { t }  with  t : prop

/-! ## Opening a binder, types in place of type parameters, names that occur -/

def Tm.openT : Tm → Nat → Tm → Tm
  | .bv i, k, u => if i = k then u else if i < k then .bv i else .bv (i - 1)
  | .app f a, k, u => .app (f.openT k u) (a.openT k u)
  | t, _, _ => t

/-- [x ↦ u] where x is the term variable bound at depth k -/
def F.openT : F → Nat → Tm → F
  | .and a b, k, u => .and (a.openT k u) (b.openT k u)
  | .or a b, k, u => .or (a.openT k u) (b.openT k u)
  | .imp a b, k, u => .imp (a.openT k u) (b.openT k u)
  | .eq t s τ, k, u => .eq (t.openT k u) (s.openT k u) τ
  | .all τ a, k, u => .all τ (a.openT (k + 1) u)
  | .ex τ a, k, u => .ex τ (a.openT (k + 1) u)
  | .allP a, k, u => .allP (a.openT k u)
  | .tp t, k, u => .tp (t.openT k u)
  | a, _, _ => a

/-- [P ↦ B] where P is the proposition variable bound at depth k -/
def F.openP : F → Nat → F → F
  | .and a b, k, B => .and (a.openP k B) (b.openP k B)
  | .or a b, k, B => .or (a.openP k B) (b.openP k B)
  | .imp a b, k, B => .imp (a.openP k B) (b.openP k B)
  | .all τ a, k, B => .all τ (a.openP k B)
  | .ex τ a, k, B => .ex τ (a.openP k B)
  | .pb i, k, B => if i = k then B else if i < k then .pb i else .pb (i - 1)
  | .allP a, k, B => .allP (a.openP (k + 1) B)
  | a, _, _ => a

/-- types σ in place of the type parameters, all at once, also in the instances of names -/
def Tm.inst (σ : Nat → Ty) : Tm → Tm
  | .bv i => .bv i
  | .cn x τ => .cn x (τ.subst σ)
  | .con c τ => .con c (τ.subst σ)
  | .app a b => .app (a.inst σ) (b.inst σ)

def F.inst (σ : Nat → Ty) : F → F
  | .and a b => .and (a.inst σ) (b.inst σ)
  | .or a b => .or (a.inst σ) (b.inst σ)
  | .imp a b => .imp (a.inst σ) (b.inst σ)
  | .eq t u τ => .eq (t.inst σ) (u.inst σ) (τ.subst σ)
  | .all τ a => .all (τ.subst σ) (a.inst σ)
  | .ex τ a => .ex (τ.subst σ) (a.inst σ)
  | .allP a => .allP (a.inst σ)
  | .tp t => .tp (t.inst σ)
  | a => a

/-- the name y occurs, at any type -/
def Tm.occ (y : Nat) : Tm → Prop
  | .cn x _ => x = y
  | .app a b => a.occ y ∨ b.occ y
  | _ => False

def F.occ (y : Nat) : F → Prop
  | .and a b | .or a b | .imp a b => a.occ y ∨ b.occ y
  | .eq t u _ => t.occ y ∨ u.occ y
  | .all _ a | .ex _ a | .allP a => a.occ y
  | .tp t => t.occ y
  | _ => False

/-- the free proposition variable P occurs -/
def F.occP (P : Nat) : F → Prop
  | .and a b | .or a b | .imp a b => a.occP P ∨ b.occP P
  | .all _ a | .ex _ a | .allP a => a.occP P
  | .pv Q => Q = P
  | _ => False

/-! no dangling bound variables -/

def Tm.lc (d : Nat) : Tm → Prop
  | .bv i => i < d
  | .app f a => f.lc d ∧ a.lc d
  | _ => True

def F.lcT (d : Nat) : F → Prop
  | .and a b | .or a b | .imp a b => a.lcT d ∧ b.lcT d
  | .eq t u _ => t.lc d ∧ u.lc d
  | .all _ a | .ex _ a => a.lcT (d + 1)
  | .allP a => a.lcT d
  | .tp t => t.lc d
  | _ => True

def F.lcP (d : Nat) : F → Prop
  | .and a b | .or a b | .imp a b => a.lcP d ∧ b.lcP d
  | .all _ a | .ex _ a => a.lcP d
  | .pb i => i < d
  | .allP a => a.lcP (d + 1)
  | _ => True

/-! ## The rules -/

/-- term typing  ⊢ t : τ, for terms without bound variables -/
abbrev Has (sg : Nat → Decl) (t : Tm) (τ : Ty) : Prop := Typ (ConOK sg) [] t τ

/-! Equality and evaluation work on terms where names carry their type, but [] and constructors do not,
    as in the checker (`canon` in Checker.ml). -/

/-- terms without the types of constructors -/
inductive UTm where
  | bv (i : Nat)
  | cn (x : Nat) (τ : Ty)
  | con (c : Ctor)
  | app (a b : UTm)

def Tm.erase : Tm → UTm
  | .bv i => .bv i
  | .cn x τ => .cn x τ
  | .con c _ => .con c
  | .app a b => .app a.erase b.erase

/-- any set with an application and values for the symbols -/
structure Alg where
  T : Type
  app : T → T → T
  bv : Nat → T
  cn : Nat → Ty → T
  con : Ctor → T

def UTm.eval (A : Alg) : UTm → A.T
  | .bv i => A.bv i
  | .cn x τ => A.cn x τ
  | .con c => A.con c
  | .app a b => A.app (a.eval A) (b.eval A)

/-- equality through congruence: t = u holds whenever the equations E do, whatever the symbols mean -/
def Entails (E : List (UTm × UTm)) (t u : UTm) : Prop :=
  ∀ A : Alg, (∀ p ∈ E, p.1.eval A = p.2.eval A) → t.eval A = u.eval A

/-- evaluation: rewriting subterms with the instances I, left to right -/
inductive Ev (I : List (UTm × UTm)) : UTm → UTm → Prop where
  | refl (t : UTm) : Ev I t t
  | step {l r : UTm} : (l, r) ∈ I → Ev I l r
  | trans {t u w : UTm} : Ev I t u → Ev I u w → Ev I t w
  | app {f f' a a' : UTm} : Ev I f f' → Ev I a a' → Ev I (.app f a) (.app f' a')

/-- spine application -/
inductive Spine (sg : Nat → Decl) (Γ : List F) : F → F → Prop where
  | id {a : F} : Spine sg Γ a a
  | imp {b c d : F} : b ∈ Γ → Spine sg Γ c d → Spine sg Γ (.imp b c) d
  | all {t : Tm} {τ : Ty} {a d : F} : Has sg t τ → Spine sg Γ (a.openT 0 t) d → Spine sg Γ (.all τ a) d

/-- `we get` -/
inductive Inst : F → F → Prop where
  | id {a : F} : Inst a a
  | step {a d : F} (B : F) : B.lcT 0 → B.lcP 0 → Inst (a.openP 0 B) d → Inst (.allP a) d

/-- a list of type parameters -/
def Ty.isL : Ty → Prop
  | .tnil => True
  | .tcons _ q => q.isL
  | _ => False

/-- the types of the arguments of constructor i of datatype d, at the parameters p -/
def cargs (sg : Nat → Decl) (d i : Nat) (p : Ty) : List Ty := ((sg d).args i).map (argTy d p)

/-- the constructor, at the parameters p -/
def ctor (sg : Nat → Decl) (d i : Nat) (p : Ty) : Tm := .con (d, i) (arrows (cargs sg d i p) (.data d p))

/-- the induction hypotheses, one for each recursive argument -/
def ihs (a : F) (τ : Ty) (xs : List Nat) (as : List Arg) : List F :=
  ((xs.zip as).filter fun q => isSelf q.2).map fun q => a.openT 0 (.cn q.1 τ)

/-- a conjunction of equations between arguments in the same position -/
inductive EqConj (ts us : List Tm) : F → Prop where
  | leaf {a b : Tm} {τ : Ty} : (a, b) ∈ ts.zip us → EqConj ts us (.eq a b τ)
  | and {A B : F} : EqConj ts us A → EqConj ts us B → EqConj ts us (.and A B)

def Fresh (y : Nat) (Γ : List F) : Prop := ∀ g ∈ Γ, ¬ g.occ y

/-- proofs  Γ ⊢ A -/
inductive Dv (sg : Nat → Decl) : List F → F → Prop where
  | topR {Γ} : Dv sg Γ .top
  | botL {Γ c} : .bot ∈ Γ → Dv sg Γ c
  | andR {Γ a b} : Dv sg Γ a → Dv sg Γ b → Dv sg Γ (.and a b)
  | andL {Γ a b c} : .and a b ∈ Γ → Dv sg (a :: b :: Γ) c → Dv sg Γ c
  | orR1 {Γ a b} : Dv sg Γ a → Dv sg Γ (.or a b)
  | orR2 {Γ a b} : Dv sg Γ b → Dv sg Γ (.or a b)
  | orL {Γ a b c} : .or a b ∈ Γ → Dv sg (a :: Γ) c → Dv sg (b :: Γ) c → Dv sg Γ c
  | impR {Γ a b} : Dv sg (a :: Γ) b → Dv sg Γ (.imp a b)
  | impL {Γ a b c} : .imp a b ∈ Γ → Dv sg Γ a → Dv sg (b :: Γ) c → Dv sg Γ c
  | byH {Γ a} : a ∈ Γ → Dv sg Γ a
  | exR {Γ a τ t} : Has sg t τ → Dv sg Γ (a.openT 0 t) → Dv sg Γ (.ex τ a)
  | exL {Γ a c τ} (y : Nat) : .ex τ a ∈ Γ → Fresh y Γ → ¬ c.occ y →
      Dv sg (a.openT 0 (.cn y τ) :: Γ) c → Dv sg Γ c
  | allR {Γ a τ} (y : Nat) : Fresh y Γ → ¬ a.occ y → Dv sg Γ (a.openT 0 (.cn y τ)) → Dv sg Γ (.all τ a)
  | allL {Γ a c τ t} : .all τ a ∈ Γ → Has sg t τ → Dv sg (a.openT 0 t :: Γ) c → Dv sg Γ c
  /-- induction on nat, bool, lists, pairs or a declared type -/
  | ind {Γ a d p} (xs : Nat → List Nat) : p.isL →
      (∀ i, i < (sg d).ctors.length → (xs i).length = ((sg d).args i).length ∧ (xs i).Nodup ∧
        ∀ x ∈ xs i, Fresh x Γ ∧ ¬ a.occ x) →
      (∀ i, i < (sg d).ctors.length →
        Dv sg (ihs a (.data d p) (xs i) ((sg d).args i) ++ Γ)
          (a.openT 0 (apps (ctor sg d i p) (List.zipWith .cn (xs i) (cargs sg d i p))))) →
      Dv sg Γ (.all (.data d p) a)
  /-- the cited equations E, and the goal, are typed: the types of their constructors are left out after that -/
  | byEq {Γ t u τ} (E : List (Tm × Tm)) :
      (∀ p ∈ E, ∃ τ', F.eq p.1 p.2 τ' ∈ Γ ∧ Has sg p.1 τ' ∧ Has sg p.2 τ') → Has sg t τ → Has sg u τ →
      Entails (E.map fun p => (p.1.erase, p.2.erase)) t.erase u.erase → Dv sg Γ (.eq t u τ)
  | byEval {Γ t u τ} {t' u' : UTm} (I E : List (Tm × Tm)) (E' : List (UTm × UTm)) :
      (∀ p ∈ I, ∃ a ∈ Γ, ∃ τ', Spine sg Γ a (.eq p.1 p.2 τ') ∧ Has sg p.1 τ' ∧ Has sg p.2 τ') →
      (∀ p ∈ E, ∃ τ', F.eq p.1 p.2 τ' ∈ Γ ∧ Has sg p.1 τ' ∧ Has sg p.2 τ') → Has sg t τ → Has sg u τ →
      (∀ q ∈ E', ∃ p ∈ E, Ev (I.map fun p => (p.1.erase, p.2.erase)) p.1.erase q.1 ∧
        Ev (I.map fun p => (p.1.erase, p.2.erase)) p.2.erase q.2) →
      Ev (I.map fun p => (p.1.erase, p.2.erase)) t.erase t' →
      Ev (I.map fun p => (p.1.erase, p.2.erase)) u.erase u' → Entails E' t' u' → Dv sg Γ (.eq t u τ)
  | label {Γ a c} : Dv sg Γ a → Dv sg (a :: Γ) c → Dv sg Γ c
  | spine {Γ a c} : a ∈ Γ → Spine sg Γ a c → Dv sg Γ c
  | allPR {Γ a} (P : Nat) : (∀ g ∈ Γ, ¬ g.occP P) → ¬ a.occP P → Dv sg Γ (a.openP 0 (.pv P)) → Dv sg Γ (.allP a)
  | weGet {Γ a a' c} : a ∈ Γ → Inst a a' → Dv sg (a' :: Γ) c → Dv sg Γ c
  | distinct {Γ c c' τ₁ τ₂ τ ts us} : c ≠ c' →
      ts.length = ((sg c.1).args c.2).length → us.length = ((sg c'.1).args c'.2).length →
      Has sg (apps (.con c τ₁) ts) τ → Has sg (apps (.con c' τ₂) us) τ →
      Dv sg Γ (.imp (.eq (apps (.con c τ₁) ts) (apps (.con c' τ₂) us) τ) .bot)
  | inject {Γ c τ₁ τ₂ τ ts us C} :
      ts.length = ((sg c.1).args c.2).length → us.length = ((sg c.1).args c.2).length →
      Has sg (apps (.con c τ₁) ts) τ → Has sg (apps (.con c τ₂) us) τ → EqConj ts us C →
      Dv sg Γ (.imp (.eq (apps (.con c τ₁) ts) (apps (.con c τ₂) us) τ) C)

/-! ## Truth in a standard model -/

section
variable (D : Dom)

/-- π: names, θ: type parameters, tr: which values of type prop are true, v: proposition variables -/
def F.eval (π : Names D) (θ : Nat → Ty) (tr : D.U → Prop) (v : Nat → Prop) : (Nat → D.U) → (Nat → Prop) → F → Prop
  | _, _, .top => True
  | _, _, .bot => False
  | e, ep, .and a b => a.eval π θ tr v e ep ∧ b.eval π θ tr v e ep
  | e, ep, .or a b => a.eval π θ tr v e ep ∨ b.eval π θ tr v e ep
  | e, ep, .imp a b => a.eval π θ tr v e ep → b.eval π θ tr v e ep
  | e, _, .eq t u _ => t.eval D π θ e = u.eval D π θ e
  | e, ep, .all τ a => ∀ x, D.ty x = τ.subst θ → a.eval π θ tr v (scons x e) ep
  | e, ep, .ex τ a => ∃ x, D.ty x = τ.subst θ ∧ a.eval π θ tr v (scons x e) ep
  | _, _, .pv P => v P
  | _, ep, .pb i => ep i
  | e, ep, .allP a => ∀ q : Prop, a.eval π θ tr v e (scons q ep)
  | e, _, .tp t => tr (t.eval D π θ e)
end

variable {D : Dom} {π : Names D} {θ : Nat → Ty} {tr : D.U → Prop} {v : Nat → Prop}

theorem subst_subst (σ θ : Nat → Ty) : ∀ τ : Ty, (τ.subst σ).subst θ = τ.subst (fun i => (σ i).subst θ)
  | .tv _ | .abs _ | .tnil => rfl
  | .arrow a b | .tcons a b => by simp only [Ty.subst, subst_subst σ θ a, subst_subst σ θ b]
  | .data _ p => by simp only [Ty.subst, subst_subst σ θ p]

theorem Tm.eval_inst (σ : Nat → Ty) (e) : ∀ t : Tm,
    (t.inst σ).eval D π θ e = t.eval D π (fun i => (σ i).subst θ) e
  | .bv _ => rfl
  | .cn _ _ | .con _ _ => by simp only [Tm.inst, Tm.eval, subst_subst]
  | .app a b => by simp only [Tm.inst, Tm.eval, Tm.eval_inst σ e a, Tm.eval_inst σ e b]

/-- an instance is true when the proposition is true at those types -/
theorem F.eval_inst (σ : Nat → Ty) : ∀ (a : F) (e ep),
    (a.inst σ).eval D π θ tr v e ep ↔ a.eval D π (fun i => (σ i).subst θ) tr v e ep := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb => intro e ep; simp only [F.inst, F.eval, iha, ihb]
  | eq | tp => intro e ep; simp only [F.inst, F.eval, Tm.eval_inst]
  | all τ a ih | ex τ a ih => intro e ep; simp only [F.inst, F.eval, ih, subst_subst]
  | allP a ih => intro e ep; simp only [F.inst, F.eval, ih]
  | _ => intros; rfl

/-! ## Bound variables beyond the depth do not matter -/

theorem Tm.eval_lc : ∀ (t : Tm) {d e e'}, t.lc d → (∀ i, i < d → e i = e' i) → t.eval D π θ e = t.eval D π θ e'
  | .bv i, _, _, _, h, he => he i h
  | .cn _ _, _, _, _, _, _ | .con _ _, _, _, _, _, _ => rfl
  | .app a b, _, _, _, h, he => by
    simp only [Tm.lc] at h; simp only [Tm.eval, Tm.eval_lc a h.1 he, Tm.eval_lc b h.2 he]

theorem sc_agree {α : Type} {d : Nat} {e e' : Nat → α} (x : α) (he : ∀ i, i < d → e i = e' i) :
    ∀ i, i < d + 1 → scons x e i = scons x e' i
  | 0, _ => rfl
  | j + 1, h => he j (by omega)

theorem F.eval_lcT : ∀ (a : F) {d e e' ep}, a.lcT d → (∀ i, i < d → e i = e' i) →
    (a.eval D π θ tr v e ep ↔ a.eval D π θ tr v e' ep) := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro d e e' ep h he; simp only [F.lcT] at h; simp only [F.eval, iha h.1 he, ihb h.2 he]
  | eq t u => intro d e e' ep h he; simp only [F.lcT] at h; simp only [F.eval, Tm.eval_lc t h.1 he, Tm.eval_lc u h.2 he]
  | all τ a ih | ex τ a ih =>
    intro d e e' ep h he; simp only [F.lcT] at h
    simp only [F.eval, fun x => ih (ep := ep) h (sc_agree x he)]
  | allP a ih => intro d e e' ep h he; simp only [F.lcT] at h; simp only [F.eval, fun q => ih (ep := scons q ep) h he]
  | tp t => intro d e e' ep h he; simp only [F.lcT] at h; simp only [F.eval, Tm.eval_lc t h he]
  | _ => intros; exact Iff.rfl

theorem F.eval_lcP : ∀ (a : F) {d e ep ep'}, a.lcP d → (∀ i, i < d → ep i = ep' i) →
    (a.eval D π θ tr v e ep ↔ a.eval D π θ tr v e ep') := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro d e ep ep' h he; simp only [F.lcP] at h; simp only [F.eval, iha h.1 he, ihb h.2 he]
  | all τ a ih | ex τ a ih =>
    intro d e ep ep' h he; simp only [F.lcP] at h; simp only [F.eval, fun x => ih (e := scons x e) h he]
  | pb i => intro d e ep ep' h he; simp only [F.eval, he i h]
  | allP a ih =>
    intro d e ep ep' h he; simp only [F.lcP] at h
    simp only [F.eval, fun q => ih (e := e) h (sc_agree q he)]
  | _ => intros; exact Iff.rfl

/-! ## Substituting is evaluating with the variable set to the value -/

theorem Tm.eval_openT (u : Tm) : ∀ (t : Tm) (k e), (t.openT k u).eval D π θ e = t.eval D π θ (ins e k (u.eval D π θ e))
  | .bv i, k, e => by
    by_cases h1 : i = k
    · subst h1; simp [Tm.openT, Tm.eval, ins]
    · by_cases h2 : i < k <;> simp [Tm.openT, Tm.eval, ins, h1, h2]
  | .cn _ _, _, _ | .con _ _, _, _ => rfl
  | .app a b, k, e => by simp only [Tm.openT, Tm.eval, Tm.eval_openT u a, Tm.eval_openT u b]

theorem F.eval_openT (u : Tm) (hu : ∀ e e', u.eval D π θ e = u.eval D π θ e') : ∀ (a : F) (k e ep),
    (a.openT k u).eval D π θ tr v e ep ↔ a.eval D π θ tr v (ins e k (u.eval D π θ e)) ep := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb => intro k e ep; simp only [F.openT, F.eval, iha, ihb]
  | eq | tp => intro k e ep; simp only [F.openT, F.eval, Tm.eval_openT]
  | all τ a ih | ex τ a ih =>
    intro k e ep; simp only [F.openT, F.eval, ih, ins_scons, fun x => hu (scons x e) e]
  | allP a ih => intro k e ep; simp only [F.openT, F.eval, ih]
  | _ => intros; exact Iff.rfl

theorem F.eval_openP (B : F) (hT : B.lcT 0) (hP : B.lcP 0) : ∀ (a : F) (k e ep),
    (a.openP k B).eval D π θ tr v e ep ↔ a.eval D π θ tr v e (ins ep k (B.eval D π θ tr v e ep)) := by
  have hT' : ∀ x e ep, B.eval D π θ tr v (scons x e) ep = B.eval D π θ tr v e ep :=
    fun x e ep => propext (F.eval_lcT B hT (by intro i hi; omega))
  have hP' : ∀ q e ep, B.eval D π θ tr v e (scons q ep) = B.eval D π θ tr v e ep :=
    fun q e ep => propext (F.eval_lcP B hP (by intro i hi; omega))
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb => intro k e ep; simp only [F.openP, F.eval, iha, ihb]
  | all τ a ih | ex τ a ih => intro k e ep; simp only [F.openP, F.eval, ih, hT']
  | pb i =>
    intro k e ep
    by_cases h1 : i = k
    · subst h1; simp [F.openP, F.eval, ins]
    · by_cases h2 : i < k <;> simp [F.openP, F.eval, ins, h1, h2]
  | allP a ih => intro k e ep; simp only [F.openP, F.eval, ih, hP', ins_scons]
  | _ => intros; exact Iff.rfl

/-! ## Only the values of the names that occur matter -/

theorem Tm.eval_names {π π' : Names D} : ∀ (t : Tm) (e), (∀ y, t.occ y → π y = π' y) → t.eval D π θ e = t.eval D π' θ e
  | .bv _, _, _ | .con _ _, _, _ => rfl
  | .cn x τ, _, h => by simp only [Tm.eval, h x rfl]
  | .app a b, e, h => by
    simp only [Tm.eval, Tm.eval_names a e fun y hy => h y (.inl hy), Tm.eval_names b e fun y hy => h y (.inr hy)]

theorem F.eval_names {π π' : Names D} : ∀ (a : F) (e ep), (∀ y, a.occ y → π y = π' y) →
    (a.eval D π θ tr v e ep ↔ a.eval D π' θ tr v e ep) := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e ep h
    simp only [F.eval, iha e ep fun y hy => h y (.inl hy), ihb e ep fun y hy => h y (.inr hy)]
  | eq t u =>
    intro e ep h
    simp only [F.eval, Tm.eval_names t e fun y hy => h y (.inl hy), Tm.eval_names u e fun y hy => h y (.inr hy)]
  | tp t => intro e ep h; simp only [F.eval, Tm.eval_names t e h]
  | all τ a ih | ex τ a ih => intro e ep h; simp only [F.eval, fun x => ih (scons x e) ep h]
  | allP a ih => intro e ep h; simp only [F.eval, fun q => ih e (scons q ep) h]
  | _ => intros; exact Iff.rfl

theorem F.eval_updP (P : Nat) (q : Prop) : ∀ (a : F) (e ep), ¬ a.occP P →
    (a.eval D π θ tr (upd v P q) e ep ↔ a.eval D π θ tr v e ep) := by
  intro a
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e ep h; simp only [F.occP, not_or] at h; simp only [F.eval, iha e ep h.1, ihb e ep h.2]
  | all τ a ih | ex τ a ih => intro e ep h; simp only [F.eval, fun x => ih (scons x e) ep h]
  | pv Q => intro e ep h; have : Q ≠ P := h; simp [F.eval, upd, this]
  | allP a ih => intro e ep h; simp only [F.eval, fun q => ih e (scons q ep) h]
  | _ => intros; exact Iff.rfl

/-! ## Local variables: giving names new values -/

open Classical in
/-- the name y has the value x at the type τ -/
noncomputable def updN (π : Names D) (y : Nat) (τ : Ty) (x : D.U) : Names D :=
  fun z σ => if z = y ∧ σ = τ then x else π z σ

/-- every name has a value of its type, at every type -/
def Good' (π : Names D) : Prop := ∀ x τ, D.ty (π x τ) = τ

theorem updN_ok (hπ : Good' π) {y τ x} (hx : D.ty x = τ) : Good' (updN π y τ x) := by
  intro z σ; unfold updN; split
  · rename_i h; rw [hx, h.2]
  · exact hπ z σ

theorem updN_at {y τ x} : updN π y τ x y τ = x := by simp [updN]
theorem updN_ne {y τ x z} (h : z ≠ y) : updN π y τ x z = π z := by funext σ; simp [updN, h]

theorem updN_eval {y τ x} (a : F) (h : ¬ a.occ y) (e ep) :
    a.eval D (updN π y τ x) θ tr v e ep ↔ a.eval D π θ tr v e ep :=
  F.eval_names a e ep fun z hz => updN_ne (by rintro rfl; exact h hz)

theorem open_tm {sg : Nat → Decl} {t τ} (ht : Has sg t τ) (hc : D.conOK = ConOK sg) (a : F) (e ep) :
    (a.openT 0 t).eval D π θ tr v e ep ↔ a.eval D π θ tr v (scons (t.eval D π θ e) e) ep := by
  have ht' : Typ D.conOK [] t τ := by rw [hc]; exact ht
  rw [F.eval_openT t (fun e e' => eval_congr ht' (fun _ _ => rfl) (by intro i hi; simp at hi)), ins_zero]

/-- the local variable y : τ with the value x -/
theorem open_var {y τ x} (a : F) (h : ¬ a.occ y) (e ep) :
    (a.openT 0 (.cn y τ)).eval D (updN π y (τ.subst θ) x) θ tr v e ep ↔ a.eval D π θ tr v (scons x e) ep := by
  rw [F.eval_openT _ (fun _ _ => rfl), ins_zero]
  simp only [Tm.eval, updN_at]
  exact updN_eval a h _ _

/-- several names at once -/
noncomputable def updL (π : Names D) : List Nat → List Ty → List D.U → Names D
  | x :: xs, t :: ts, w :: ws => updN (updL π xs ts ws) x t w
  | _, _, _ => π

theorem updL_ok (hπ : Good' π) : ∀ (xs : List Nat) {ws ts}, Typed D.ty ws ts → Good' (updL π xs ts ws)
  | [], _, _, _ => by simpa [updL] using hπ
  | _ :: _, _, _, .nil => by simpa [updL] using hπ
  | _ :: xs, _, _, .cons h hs => updN_ok (updL_ok hπ xs hs) h

theorem updL_ne : ∀ (xs : List Nat) (ts : List Ty) (ws : List D.U) {z}, z ∉ xs → updL π xs ts ws z = π z
  | [], _, _, _, _ => by simp [updL]
  | _ :: _, [], _, _, _ => by simp [updL]
  | _ :: _, _ :: _, [], _, _ => by simp [updL]
  | x :: xs, t :: ts, w :: ws, z, h => by
    simp only [List.mem_cons, not_or] at h
    rw [updL, updN_ne h.1, updL_ne xs ts ws h.2]

theorem updL_eval (a : F) (xs ts ws) (h : ∀ x ∈ xs, ¬ a.occ x) (e ep) :
    a.eval D (updL π xs ts ws) θ tr v e ep ↔ a.eval D π θ tr v e ep :=
  F.eval_names a e ep fun _ hz => updL_ne xs ts ws fun hm => h _ hm hz

theorem updL_vals (e) : ∀ (xs : List Nat) (ts : List Ty) (ws : List D.U), xs.Nodup → xs.length = ts.length →
    ws.length = ts.length →
    (List.zipWith Tm.cn xs ts).map (Tm.eval D (updL π xs (ts.map (Ty.subst θ)) ws) θ e) = ws
  | [], ts, ws, _, h, h' => by simp at h; simp [← h] at h'; simp [h']
  | _ :: _, [], _, _, h, _ => by simp at h
  | _ :: _, _ :: _, [], _, _, h => by simp at h
  | x :: xs, t :: ts, w :: ws, hn, h, h' => by
    simp only [List.nodup_cons] at hn
    simp only [List.zipWith_cons_cons, List.map_cons, updL, Tm.eval, updN_at, List.cons.injEq, true_and]
    conv => rhs; rw [← updL_vals e xs ts ws hn.2 (by simpa using h) (by simpa using h')]
    apply List.map_congr_left
    intro u hu
    obtain ⟨j, hj, rfl⟩ := List.getElem_of_mem hu
    simp only [List.getElem_zipWith, Tm.eval]
    rw [updN_ne]
    rintro heq; exact hn.1 (heq ▸ List.getElem_mem _)
/-! ## Every value of a datatype is built by its constructors -/

/-- the declarations use only earlier datatypes, as the checker requires -/
def WF (sg : Nat → Decl) : Prop := ∀ d i τ, Arg.ty τ ∈ (sg d).args i → τ.ok d

/-- how the rules see a model: its constructors are those of the declarations, and build every value -/
structure Std (sg : Nat → Decl) (D : Dom) : Prop where
  conOK : D.conOK = ConOK sg
  arity : ∀ c, D.arity c = ((sg c.1).args c.2).length
  built : ∀ d p x, D.ty x = .data d p → ∃ i, i < (sg d).ctors.length ∧ ∃ vs,
    Typed D.ty vs (cargs sg d i p) ∧ x = D.apps (D.con (d, i) (arrows (cargs sg d i p) (.data d p))) vs

end YUP.Ext
