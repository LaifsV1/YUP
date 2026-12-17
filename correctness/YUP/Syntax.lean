/-
  YUP formalisation: syntax.

  Variables are locally nameless: a bound variable is a de Bruijn index (`bv`, `pb`),
  a free variable is a name (`fv`, `pv`). This is the notes' named syntax up to
  α-equivalence, so substitution never captures and α-equivalence is equality.
-/
namespace YUP

/-- types (notes: Section 1, 11, 12) -/
inductive Ty where
  | bool
  | nat
  | list (t : Ty)
  | arrow (a b : Ty)
  | prop
  | tvar (i : Nat)          -- abstract types (Types: hash ;), and rigid type parameters inside a proof
  | pair (a b : Ty)
  | data (d : Nat) (ps : Ty)  -- declared datatype d applied to the parameters ps (a tcons chain)
  | param (i : Nat)         -- the i-th parameter 'a of a declaration; only inside Types declarations
  | tnil                    -- parameter lists: tnil, tcons p ps (not types themselves)
  | tcons (p ps : Ty)
  deriving DecidableEq

/-- the i-th parameter of a parameter list (tnil when there is none) -/
def Ty.nth : Ty → Nat → Ty
  | .tcons p _,  0     => p
  | .tcons _ ps, i + 1 => ps.nth i
  | _,           _     => .tnil

/-! τ[params := ps]: instantiating the parameters of a declared type (substL for parameter lists) -/
mutual
def Ty.subst : Ty → Ty → Ty
  | .list t,     ps => .list (Ty.subst t ps)
  | .arrow a b,  ps => .arrow (Ty.subst a ps) (Ty.subst b ps)
  | .pair a b,   ps => .pair (Ty.subst a ps) (Ty.subst b ps)
  | .data d qs,  ps => .data d (Ty.substL qs ps)
  | .param i,    ps => ps.nth i
  | .tcons _ _,  _  => .tnil
  | t,           _  => t
def Ty.substL : Ty → Ty → Ty
  | .tcons p qs, ps => .tcons (Ty.subst p ps) (Ty.substL qs ps)
  | _,           _  => .tnil
end

/-- every datatype mentioned in τ was declared before d -/
def Ty.earlier (d : Nat) : Ty → Prop
  | .list t     => t.earlier d
  | .arrow a b  => a.earlier d ∧ b.earlier d
  | .pair a b   => a.earlier d ∧ b.earlier d
  | .data d' qs => d' < d ∧ qs.earlier d
  | .tcons p qs => p.earlier d ∧ qs.earlier d
  | _           => True

/-! ## Datatype declarations (Types:)

  A declaration lists its constructors; a constructor is the list of its arguments.
  `self` is a direct recursive argument, with the same parameters (e.g. 'a tree in
  'a tree = leaf | node of 'a tree * 'a * 'a tree). Any other argument is `ty τ`, where τ may
  use the parameters and datatypes declared earlier, but not the one being declared: so there
  is no nested, mutual or non-uniform recursion, and no recursion under an arrow. -/

inductive Arg where
  | self
  | ty (τ : Ty)
  deriving DecidableEq

structure Decl where
  nparams : Nat
  ctors : List (List Arg)

/-- datatype d is the d-th declaration -/
abbrev Sig := List Decl

def Sig.decl (sg : Sig) (d : Nat) : Decl := sg.getD d ⟨0, []⟩

/-- the arguments of constructor c of datatype d -/
def Sig.args (sg : Sig) (d c : Nat) : List Arg := (sg.decl d).ctors.getD c []

/-- the well-formedness conditions checked on declarations -/
def Sig.WF (sg : Sig) : Prop :=
  ∀ d, ∀ as ∈ (sg.decl d).ctors, ∀ τ, Arg.ty τ ∈ as → τ.earlier d

/-- the type of an argument of a constructor of `data d ps` -/
def Arg.type (d : Nat) (ps : Ty) : Arg → Ty
  | .self => .data d ps
  | .ty τ => τ.subst ps

/-- the curried type  τ₁ -> ... -> τₙ -> r -/
def arrows : List Ty → Ty → Ty
  | [],      r => r
  | t :: ts, r => .arrow t (arrows ts r)

/-- the type of constructor c of datatype d at parameters ps -/
def ctorTy (sg : Sig) (d c : Nat) (ps : Ty) : Ty :=
  arrows ((sg.args d c).map (Arg.type d ps)) (.data d ps)

/-- terms (notes: Section 1, 12); terms have no binders -/
inductive Tm where
  | fv (x : Nat)            -- term variable (signatures, assume, induction, ...)
  | bv (i : Nat)            -- variable bound by ∀ x : τ / ∃ x : τ
  | app (f a : Tm)
  | tt
  | ff
  | zero
  | suc (t : Tm)
  | nil
  | cons (a b : Tm)
  | pair (a b : Tm)
  | con (d c : Nat)         -- constructor c of datatype d; applied with app, e.g. node l x r
  deriving DecidableEq

/-- t u₁ ... uₙ -/
def apps : Tm → List Tm → Tm
  | t, []      => t
  | t, u :: us => apps (.app t u) us

/-- propositions (notes: Section 1, 11) -/
inductive F where
  | top
  | bot
  | and (a b : F)
  | or (a b : F)
  | imp (a b : F)
  | eq (t u : Tm) (τ : Ty)
  | all (τ : Ty) (a : F)    -- ∀ x : τ . a      (x is bv 0 in a)
  | ex (τ : Ty) (a : F)     -- ∃ x : τ . a
  | pv (P : Nat)            -- proposition variable from the signatures (fixed)
  | pb (i : Nat)            -- proposition variable bound by ∀P : prop
  | allP (a : F)            -- ∀P : prop . a    (P is pb 0 in a)
  | tp (t : Tm)             -- { t }  with  t : prop
  deriving DecidableEq

/-! ## Opening a binder: [x ↦ t] and [P ↦ B] -/

def Tm.openT : Tm → Nat → Tm → Tm
  | .fv x,     _, _ => .fv x
  | .bv i,     k, u => if i = k then u else if i < k then .bv i else .bv (i - 1)
  | .app f a,  k, u => .app (f.openT k u) (a.openT k u)
  | .tt,       _, _ => .tt
  | .ff,       _, _ => .ff
  | .zero,     _, _ => .zero
  | .suc t,    k, u => .suc (t.openT k u)
  | .nil,      _, _ => .nil
  | .cons a b, k, u => .cons (a.openT k u) (b.openT k u)
  | .pair a b, k, u => .pair (a.openT k u) (b.openT k u)
  | .con d c,  _, _ => .con d c

/-- [x ↦ u] where x is the term variable bound at depth k -/
def F.openT : F → Nat → Tm → F
  | .top,      _, _ => .top
  | .bot,      _, _ => .bot
  | .and a b,  k, u => .and (a.openT k u) (b.openT k u)
  | .or a b,   k, u => .or (a.openT k u) (b.openT k u)
  | .imp a b,  k, u => .imp (a.openT k u) (b.openT k u)
  | .eq t s τ, k, u => .eq (t.openT k u) (s.openT k u) τ
  | .all τ a,  k, u => .all τ (a.openT (k + 1) u)
  | .ex τ a,   k, u => .ex τ (a.openT (k + 1) u)
  | .pv P,     _, _ => .pv P
  | .pb i,     _, _ => .pb i
  | .allP a,   k, u => .allP (a.openT k u)
  | .tp t,     k, u => .tp (t.openT k u)

/-- [P ↦ B] where P is the proposition variable bound at depth k: every occurrence, under any binder -/
def F.openP : F → Nat → F → F
  | .top,      _, _ => .top
  | .bot,      _, _ => .bot
  | .and a b,  k, B => .and (a.openP k B) (b.openP k B)
  | .or a b,   k, B => .or (a.openP k B) (b.openP k B)
  | .imp a b,  k, B => .imp (a.openP k B) (b.openP k B)
  | .eq t s τ, _, _ => .eq t s τ
  | .all τ a,  k, B => .all τ (a.openP k B)
  | .ex τ a,   k, B => .ex τ (a.openP k B)
  | .pv P,     _, _ => .pv P
  | .pb i,     k, B => if i = k then B else if i < k then .pb i else .pb (i - 1)
  | .allP a,   k, B => .allP (a.openP (k + 1) B)
  | .tp t,     _, _ => .tp t

/-! ## Well-formedness: no dangling bound variables -/

def Tm.lc (d : Nat) : Tm → Prop
  | .bv i     => i < d
  | .app f a  => f.lc d ∧ a.lc d
  | .suc t    => t.lc d
  | .cons a b => a.lc d ∧ b.lc d
  | .pair a b => a.lc d ∧ b.lc d
  | _         => True

/-- no dangling term variables -/
def F.lcT (d : Nat) : F → Prop
  | .and a b  => a.lcT d ∧ b.lcT d
  | .or a b   => a.lcT d ∧ b.lcT d
  | .imp a b  => a.lcT d ∧ b.lcT d
  | .eq t u _ => t.lc d ∧ u.lc d
  | .all _ a  => a.lcT (d + 1)
  | .ex _ a   => a.lcT (d + 1)
  | .allP a   => a.lcT d
  | .tp t     => t.lc d
  | _         => True

/-- no dangling proposition variables -/
def F.lcP (d : Nat) : F → Prop
  | .and a b  => a.lcP d ∧ b.lcP d
  | .or a b   => a.lcP d ∧ b.lcP d
  | .imp a b  => a.lcP d ∧ b.lcP d
  | .all _ a  => a.lcP d
  | .ex _ a   => a.lcP d
  | .pb i     => i < d
  | .allP a   => a.lcP (d + 1)
  | _         => True

/-! ## Free variables -/

def Tm.fvs : Tm → List Nat
  | .fv x     => [x]
  | .app f a  => f.fvs ++ a.fvs
  | .suc t    => t.fvs
  | .cons a b => a.fvs ++ b.fvs
  | .pair a b => a.fvs ++ b.fvs
  | _         => []

/-- free term variables -/
def F.fvsT : F → List Nat
  | .and a b  => a.fvsT ++ b.fvsT
  | .or a b   => a.fvsT ++ b.fvsT
  | .imp a b  => a.fvsT ++ b.fvsT
  | .eq t u _ => t.fvs ++ u.fvs
  | .all _ a  => a.fvsT
  | .ex _ a   => a.fvsT
  | .allP a   => a.fvsT
  | .tp t     => t.fvs
  | _         => []

/-- free proposition variables -/
def F.fvsP : F → List Nat
  | .and a b  => a.fvsP ++ b.fvsP
  | .or a b   => a.fvsP ++ b.fvsP
  | .imp a b  => a.fvsP ++ b.fvsP
  | .all _ a  => a.fvsP
  | .ex _ a   => a.fvsP
  | .pv P     => [P]
  | .allP a   => a.fvsP
  | _         => []

def fvsTL : List F → List Nat
  | []     => []
  | a :: Γ => a.fvsT ++ fvsTL Γ

def fvsPL : List F → List Nat
  | []     => []
  | a :: Γ => a.fvsP ++ fvsPL Γ

theorem not_mem_fvsTL {y : Nat} {g : F} : ∀ {Γ : List F}, y ∉ fvsTL Γ → g ∈ Γ → y ∉ g.fvsT
  | [], _, h => nomatch h
  | a :: Γ, hy, hg => by
    simp only [fvsTL, List.mem_append, not_or] at hy
    rcases List.mem_cons.mp hg with h | h
    · subst h; exact hy.1
    · exact not_mem_fvsTL hy.2 h

theorem not_mem_fvsPL {P : Nat} {g : F} : ∀ {Γ : List F}, P ∉ fvsPL Γ → g ∈ Γ → P ∉ g.fvsP
  | [], _, h => nomatch h
  | a :: Γ, hy, hg => by
    simp only [fvsPL, List.mem_append, not_or] at hy
    rcases List.mem_cons.mp hg with h | h
    · subst h; exact hy.1
    · exact not_mem_fvsPL hy.2 h

/-- the term context ψ -/
abbrev Ctx := List (Nat × Ty)

def lookup : Ctx → Nat → Option Ty
  | [], _            => none
  | (y, τ) :: ψ, x   => if x = y then some τ else lookup ψ x

end YUP
