/-
  YUP formalisation: checked polymorphic definitions in standard models (notes, Sections 15 and 17).

  `checked_extends`: take any model of the types and of the names. Then the names with checked
  definitions can be given new values, at every type at once, so that every definition is true at
  every choice of types for its type parameters; the other names keep their values.

  The model is described by what the proof needs of it (`Dom`): every value has a type, a function
  type has every function (`lam`), constructors are injective and distinct (`con_inj`), and the
  arguments of a constructor are smaller than the value it builds (`con_size`).
-/
namespace YUP.Ext

inductive Ty where
  | tv (i : Nat)                 -- a type parameter
  | abs (i : Nat)                -- an abstract type
  | arrow (a b : Ty)
  | data (d : Nat) (p : Ty)      -- nat, bool, lists, pairs and declared types; p is a list of parameters
  | tnil
  | tcons (p ps : Ty)
  deriving DecidableEq

def Ty.subst (θ : Nat → Ty) : Ty → Ty
  | .tv i      => θ i
  | .abs i     => .abs i
  | .arrow a b => .arrow (a.subst θ) (b.subst θ)
  | .data d p  => .data d (p.subst θ)
  | .tnil      => .tnil
  | .tcons p q => .tcons (p.subst θ) (q.subst θ)

/-- type parameter i occurs in the type -/
def Ty.has (i : Nat) : Ty → Prop
  | .tv j      => j = i
  | .abs _     => False
  | .arrow a b => a.has i ∨ b.has i
  | .data _ p  => p.has i
  | .tnil      => False
  | .tcons p q => p.has i ∨ q.has i

def arrows : List Ty → Ty → Ty
  | [],      r => r
  | t :: ts, r => .arrow t (arrows ts r)

theorem subst_arrows (θ : Nat → Ty) : ∀ ts r, (arrows ts r).subst θ = arrows (ts.map (Ty.subst θ)) (r.subst θ)
  | [], _ => rfl
  | t :: ts, r => by simp [arrows, Ty.subst, subst_arrows θ ts r]

theorem subst_congr {θ θ' : Nat → Ty} : ∀ τ : Ty, (∀ i, τ.has i → θ i = θ' i) → τ.subst θ = τ.subst θ'
  | .tv i, h => h i rfl
  | .abs _, _ => rfl
  | .arrow a b, h => by
    simp only [Ty.subst]; rw [subst_congr a fun i hi => h i (.inl hi), subst_congr b fun i hi => h i (.inr hi)]
  | .data d p, h => by simp only [Ty.subst]; rw [subst_congr p h]
  | .tnil, _ => rfl
  | .tcons a b, h => by
    simp only [Ty.subst]; rw [subst_congr a fun i hi => h i (.inl hi), subst_congr b fun i hi => h i (.inr hi)]

/-- an instance of a type fixes the types of its parameters -/
theorem subst_inj {θ θ' : Nat → Ty} : ∀ τ : Ty, τ.subst θ = τ.subst θ' → ∀ i, τ.has i → θ i = θ' i
  | .tv i, h, j, hj => by cases hj; exact h
  | .abs _, _, _, hi => hi.elim
  | .arrow a b, h, i, hi => by
    simp only [Ty.subst, Ty.arrow.injEq] at h
    exact hi.elim (subst_inj a h.1 i) (subst_inj b h.2 i)
  | .data d p, h, i, hi => by simp only [Ty.subst, Ty.data.injEq] at h; exact subst_inj p h.2 i hi
  | .tnil, _, _, hi => hi.elim
  | .tcons a b, h, i, hi => by
    simp only [Ty.subst, Ty.tcons.injEq] at h
    exact hi.elim (subst_inj a h.1 i) (subst_inj b h.2 i)

/-- the values vs have the types ts -/
inductive Typed {U : Type} (ty : U → Ty) : List U → List Ty → Prop where
  | nil : Typed ty [] []
  | cons {v : U} {t : Ty} {vs ts} : ty v = t → Typed ty vs ts → Typed ty (v :: vs) (t :: ts)

theorem Typed.length {U : Type} {ty : U → Ty} {vs ts} (h : Typed ty vs ts) : vs.length = ts.length := by
  induction h with
  | nil => rfl
  | cons _ _ ih => simp [ih]

/-- functions of several arguments, from functions of one -/
theorem lamN' {U : Type} {ty : U → Ty} {app : U → U → U}
    (lam : ∀ (a b : Ty) (g : U → U), (∀ x, ty x = a → ty (g x) = b) →
           ∃ v, ty v = .arrow a b ∧ ∀ x, ty x = a → app v x = g x) :
    ∀ (ts : List Ty) (ρ : Ty) (g : List U → U), (∀ vs, Typed ty vs ts → ty (g vs) = ρ) →
    ∃ v, ty v = arrows ts ρ ∧ ∀ vs, Typed ty vs ts → vs.foldl app v = g vs
  | [], ρ, g, h => ⟨g [], h [] .nil, fun vs hv => by cases hv; rfl⟩
  | t :: ts, ρ, g, h => by
    have H : ∀ x, ∃ v, ty x = t → ty v = arrows ts ρ ∧ ∀ vs, Typed ty vs ts → vs.foldl app v = g (x :: vs) := by
      intro x
      by_cases hx : ty x = t
      · obtain ⟨v, hv⟩ := lamN' lam ts ρ (fun vs => g (x :: vs)) (fun vs hvs => h _ (.cons hx hvs))
        exact ⟨v, fun _ => hv⟩
      · exact ⟨x, fun h => absurd h hx⟩
    obtain ⟨v, hv, ha⟩ := lam t (arrows ts ρ) (fun x => (H x).choose) (fun x hx => ((H x).choose_spec hx).1)
    refine ⟨v, hv, fun vs hvs => ?_⟩
    cases hvs with
    | cons hx hvs' =>
      show List.foldl app (app v _) _ = _
      rw [ha _ hx]; exact ((H _).choose_spec hx).2 _ hvs'

/-- constructor i of datatype d -/
abbrev Ctor := Nat × Nat

/-- a standard model of the types -/
structure Dom where
  U    : Type
  ty   : U → Ty
  app  : U → U → U
  inh  : ∀ τ, ∃ v, ty v = τ
  app_ty : ∀ {v x a b}, ty v = .arrow a b → ty x = a → ty (app v x) = b
  lam  : ∀ (a b : Ty) (g : U → U), (∀ x, ty x = a → ty (g x) = b) →
           ∃ v, ty v = .arrow a b ∧ ∀ x, ty x = a → app v x = g x
  size : U → Nat
  arity  : Ctor → Nat
  con    : Ctor → Ty → U                      -- constructor c at its (instantiated) type
  con_ty : ∀ c τ, ty (con c τ) = τ
  /-- the types at which constructor c exists -/
  conOK  : Ctor → Ty → Prop
  con_inj : ∀ {c c' ts ts' ρ vs vs'}, conOK c (arrows ts ρ) → conOK c' (arrows ts' ρ) →
      ts.length = arity c → ts'.length = arity c' → Typed ty vs ts → Typed ty vs' ts' →
      vs.foldl app (con c (arrows ts ρ)) = vs'.foldl app (con c' (arrows ts' ρ)) → c = c' ∧ vs = vs'
  con_size : ∀ {c ts ρ vs v}, conOK c (arrows ts ρ) → ts.length = arity c → Typed ty vs ts → v ∈ vs →
      size v < size (vs.foldl app (con c (arrows ts ρ)))

/-! ## Terms, patterns, definitions -/

/-- terms: bv i is the i-th variable of the entry; names and constructors carry their instance -/
inductive Tm where
  | bv (i : Nat)
  | cn (x : Nat) (τ : Ty)
  | con (c : Ctor) (τ : Ty)
  | app (a b : Tm)
  deriving DecidableEq

inductive Pat where
  | var (i : Nat)
  | con (c : Ctor) (ts : List Ty) (ρ : Ty) (ps : List Pat)

variable (D : Dom)

abbrev Dom.apps (v : D.U) (vs : List D.U) : D.U := vs.foldl D.app v

/-- the values of the names, one at each type -/
abbrev Names := Nat → Ty → D.U

def Tm.eval (π : Names D) (θ : Nat → Ty) (e : Nat → D.U) : Tm → D.U
  | .bv i    => e i
  | .cn x τ  => π x (τ.subst θ)
  | .con c τ => D.con c (τ.subst θ)
  | .app a b => D.app (a.eval π θ e) (b.eval π θ e)

inductive Typ (con : Ctor → Ty → Prop) (Δ : List Ty) : Tm → Ty → Prop where
  | bv {i τ} : Δ[i]? = some τ → Typ con Δ (.bv i) τ
  | cn {x τ} : Typ con Δ (.cn x τ) τ
  | con {c τ} : (∀ θ, con c (τ.subst θ)) → Typ con Δ (.con c τ) τ
  | app {a b s t} : Typ con Δ a (.arrow s t) → Typ con Δ b s → Typ con Δ (.app a b) t

mutual
def Pat.val (θ : Nat → Ty) (e : Nat → D.U) : Pat → D.U
  | .var i => e i
  | .con c ts ρ ps => (Pat.valL θ e ps).foldl D.app (D.con c ((arrows ts ρ).subst θ))
def Pat.valL (θ : Nat → Ty) (e : Nat → D.U) : List Pat → List D.U
  | [] => []
  | p :: ps => p.val θ e :: Pat.valL θ e ps
end

mutual
def Pat.vars : Pat → List Nat
  | .var i => [i]
  | .con _ _ _ ps => Pat.varsL ps
def Pat.varsL : List Pat → List Nat
  | [] => []
  | p :: ps => p.vars ++ Pat.varsL ps
end

mutual
/-- sub(p): the smaller parts of a pattern -/
def Pat.sub : Pat → List Pat
  | .var _ => []
  | .con _ _ _ ps => ps ++ Pat.subL ps
def Pat.subL : List Pat → List Pat
  | [] => []
  | p :: ps => p.sub ++ Pat.subL ps
end

mutual
/-- the checker's syntactic test (`overlap` in Definitions.ml) -/
def Pat.overlap : Pat → Pat → Prop
  | .var _, _ => True
  | .con _ _ _ _, .var _ => True
  | .con c _ _ ps, .con d _ _ qs => c = d ∧ Pat.overlapL ps qs
def Pat.overlapL : List Pat → List Pat → Prop
  | p :: ps, q :: qs => p.overlap q ∧ Pat.overlapL ps qs
  | _, _ => True
end

mutual
/-- pattern typing: constructors are applied to all their arguments, at an instance that exists -/
inductive PT (Δ : List Ty) : Pat → Ty → Prop where
  | var {i τ} : Δ[i]? = some τ → PT Δ (.var i) τ
  | con {c ts ρ ps} : (∀ θ, D.conOK c ((arrows ts ρ).subst θ)) → ts.length = D.arity c → PTL Δ ps ts →
      PT Δ (.con c ts ρ ps) ρ
inductive PTL (Δ : List Ty) : List Pat → List Ty → Prop where
  | nil : PTL Δ [] []
  | cons {p t ps ts} : PT Δ p t → PTL Δ ps ts → PTL Δ (p :: ps) (t :: ts)
end

/-- an entry forall Δ . f ps = rhs, with f : ts -> ρ at its own type -/
structure Entry where
  f   : Nat
  Δ   : List Ty
  ps  : List Pat
  rhs : Tm

/-- type parameter i occurs in an instance written in the term -/
def Tm.hasTV (i : Nat) : Tm → Prop
  | .bv _ => False
  | .cn _ τ => τ.has i
  | .con _ τ => τ.has i
  | .app a b => a.hasTV i ∨ b.hasTV i

mutual
def Pat.hasTV (i : Nat) : Pat → Prop
  | .var _ => False
  | .con _ ts ρ ps => (arrows ts ρ).has i ∨ Pat.hasTVL i ps
def Pat.hasTVL (i : Nat) : List Pat → Prop
  | [] => False
  | p :: ps => p.hasTV i ∨ Pat.hasTVL i ps
end

def apps (h : Tm) (as : List Tm) : Tm := as.foldl .app h

mutual
/-- a pattern is a term; its constructors keep their types -/
def Pat.tm : Pat → Tm
  | .var i => .bv i
  | .con c ts ρ ps => apps (.con c (arrows ts ρ)) (Pat.tmL ps)
def Pat.tmL : List Pat → List Tm
  | [] => []
  | p :: ps => p.tm :: Pat.tmL ps
end

/-- names other than f are allowed when `ok`; every call of f has at least n arguments, and its
    k-th argument is in S. The call can be at any instance, and have more arguments. -/
inductive Good (f n k : Nat) (ok : Nat → Prop) (S : Tm → Prop) : Tm → Prop where
  | bv {i} : Good f n k ok S (.bv i)
  | con {c τ} : Good f n k ok S (.con c τ)
  | cn {x τ} : x ≠ f → ok x → Good f n k ok S (.cn x τ)
  | app {a b} : Good f n k ok S a → Good f n k ok S b → Good f n k ok S (.app a b)
  | call {τ as t} : as.length = n → (∀ a ∈ as, Good f n k ok S a) → as[k]? = some t → S t →
      Good f n k ok S (apps (.cn f τ) as)

/-- t ∈ sub(p_k); there is no such t when there is no p_k -/
def Smaller (ps : List Pat) (k : Nat) (t : Tm) : Prop := ∃ p, ps[k]? = some p ∧ ∃ q ∈ p.sub, t = q.tm

/-- what the proof needs of definitions: conditions 1 to 5 of the notes (Notes.lean) give it (Checks.lean).
    args and res give the type of each name, kf the decreasing position of each function, and rank an
    order of the functions -/
structure Ranked (args : Nat → List Ty) (res : Nat → Ty) (defs : List Entry) (rank kf : Nat → Nat) : Prop where
  pats  : ∀ en ∈ defs, PTL D en.Δ en.ps (args en.f)
  rhs   : ∀ en ∈ defs, Typ D.conOK en.Δ en.rhs (res en.f)
  used  : ∀ en ∈ defs, ∀ i, i < en.Δ.length → i ∈ Pat.varsL en.ps              -- condition 1
  noov  : ∀ en ∈ defs, ∀ en' ∈ defs, en.f = en'.f → Pat.overlapL en.ps en'.ps → en = en'   -- 2
  calls : ∀ en ∈ defs, Good en.f (args en.f).length (kf en.f)                  -- 3 and 4
            (fun x => (∃ en' ∈ defs, en'.f = x) → rank x < rank en.f) (Smaller en.ps (kf en.f)) en.rhs
  tvs   : ∀ en ∈ defs, ∀ i, en.rhs.hasTV i ∨ Pat.hasTVL i en.ps →              -- 5
            (arrows (args en.f) (res en.f)).has i

variable {D}

/-! ## Values and types -/

theorem apps_ty : ∀ {vs : List D.U} {ts : List Ty} {v : D.U} {ρ : Ty}, D.ty v = arrows ts ρ → Typed D.ty vs ts →
    D.ty (D.apps v vs) = ρ := by
  intro vs ts v ρ hv h
  induction h generalizing v with
  | nil => exact hv
  | cons h1 _ ih => exact ih (D.app_ty hv h1)

theorem lamN (ts : List Ty) (ρ : Ty) (g : List D.U → D.U) (h : ∀ vs, Typed D.ty vs ts → D.ty (g vs) = ρ) :
    ∃ v, D.ty v = arrows ts ρ ∧ ∀ vs, Typed D.ty vs ts → D.apps v vs = g vs := lamN' D.lam ts ρ g h

/-- the environment gives the variables Δ values of their types, at θ -/
def EnvOK (θ : Nat → Ty) (Δ : List Ty) (e : Nat → D.U) : Prop := ∀ i τ, Δ[i]? = some τ → D.ty (e i) = τ.subst θ

theorem eval_ty {π : Names D} (hπ : ∀ x τ, D.ty (π x τ) = τ) {θ Δ e} (he : EnvOK θ Δ e) {t τ}
    (h : Typ D.conOK Δ t τ) : D.ty (t.eval D π θ e) = τ.subst θ := by
  induction h with
  | bv h => exact he _ _ h
  | cn => exact hπ _ _
  | con _ => exact D.con_ty _ _
  | app _ _ iha ihb => exact D.app_ty iha ihb

mutual
theorem pat_ty {θ Δ} {e : Nat → D.U} (he : EnvOK θ Δ e) : ∀ {p τ}, PT D Δ p τ → D.ty (p.val D θ e) = τ.subst θ
  | _, _, .var h => he _ _ h
  | _, _, .con (ts := ts) (ρ := ρ) _ _ hps => by
    simp only [Pat.val]
    exact apps_ty (ts := ts.map (Ty.subst θ)) (by rw [D.con_ty, subst_arrows]) (patL_ty he hps)
theorem patL_ty {θ Δ} {e : Nat → D.U} (he : EnvOK θ Δ e) : ∀ {ps ts}, PTL D Δ ps ts →
    Typed D.ty (Pat.valL D θ e ps) (ts.map (Ty.subst θ))
  | _, _, .nil => .nil
  | _, _, .cons hp hps => .cons (pat_ty he hp) (patL_ty he hps)
end

/-! ## Matching: equal values overlap, and fix the variables -/

/-- the step both lemmas use: equal constructor patterns have the same constructor and arguments -/
theorem con_vals {θ θ' : Nat → Ty} {Δ Δ'} {e e' : Nat → D.U} (he : EnvOK θ Δ e) (he' : EnvOK θ' Δ' e')
    {c ts ρ ps c' ts' ρ' ps'} (h : PT D Δ (.con c ts ρ ps) ρ) (h' : PT D Δ' (.con c' ts' ρ' ps') ρ')
    (hv : (Pat.con c ts ρ ps).val D θ e = (Pat.con c' ts' ρ' ps').val D θ' e') :
    c = c' ∧ Pat.valL D θ e ps = Pat.valL D θ' e' ps' := by
  have ht : ρ.subst θ = ρ'.subst θ' := by rw [← pat_ty he h, ← pat_ty he' h', hv]
  cases h with | con hok hl hps =>
  cases h' with | con hok' hl' hps' =>
  have o1 := hok θ; have o2 := hok' θ'
  simp only [Pat.val] at hv
  rw [subst_arrows] at o1 o2; rw [subst_arrows, subst_arrows] at hv
  rw [← ht] at hv o2
  exact D.con_inj o1 o2 (by simpa using hl) (by simpa using hl') (patL_ty he hps) (patL_ty he' hps') hv

mutual
/-- two patterns that match the same value overlap: the checker's test implies no overlap on values -/
theorem match_overlap {θ θ' : Nat → Ty} {Δ Δ'} {e e' : Nat → D.U} (he : EnvOK θ Δ e) (he' : EnvOK θ' Δ' e') :
    ∀ (p q : Pat) {τ τ'}, PT D Δ p τ → PT D Δ' q τ' → p.val D θ e = q.val D θ' e' → p.overlap q
  | .var _, _, _, _, _, _, _ => by simp [Pat.overlap]
  | .con _ _ _ _, .var _, _, _, _, _, _ => by simp [Pat.overlap]
  | .con c ts ρ ps, .con c' ts' ρ' ps', _, _, h, h', hv => by
    have r := con_vals he he' (by cases h; constructor <;> assumption) (by cases h'; constructor <;> assumption) hv
    cases h with | con _ _ hps =>
    cases h' with | con _ _ hps' =>
    simp only [Pat.overlap]; exact ⟨r.1, matchL_overlap he he' ps ps' hps hps' r.2⟩
theorem matchL_overlap {θ θ' : Nat → Ty} {Δ Δ'} {e e' : Nat → D.U} (he : EnvOK θ Δ e) (he' : EnvOK θ' Δ' e') :
    ∀ (ps qs : List Pat) {ts ts'}, PTL D Δ ps ts → PTL D Δ' qs ts' → Pat.valL D θ e ps = Pat.valL D θ' e' qs →
      Pat.overlapL ps qs
  | [], _, _, _, _, _, _ => by simp [Pat.overlapL]
  | _ :: _, [], _, _, _, _, _ => by simp [Pat.overlapL]
  | p :: ps, q :: qs, _, _, .cons h hs, .cons h' hs', hv => by
    simp only [Pat.valL, List.cons.injEq] at hv
    simp only [Pat.overlapL]
    exact ⟨match_overlap he he' p q h h' hv.1, matchL_overlap he he' ps qs hs hs' hv.2⟩
end

mutual
/-- a value matched by a pattern fixes the values of its variables -/
theorem match_uniq {θ θ' : Nat → Ty} {Δ} {e e' : Nat → D.U} (he : EnvOK θ Δ e) (he' : EnvOK θ' Δ e') :
    ∀ (p : Pat) {τ}, PT D Δ p τ → p.val D θ e = p.val D θ' e' → ∀ i ∈ p.vars, e i = e' i
  | .var j, _, _, hv, i, hi => by simp only [Pat.vars, List.mem_singleton] at hi; subst hi; exact hv
  | .con c ts ρ ps, _, h, hv, i, hi => by
    have r := con_vals he he' (by cases h; constructor <;> assumption) (by cases h; constructor <;> assumption) hv
    cases h with | con _ _ hps =>
    simp only [Pat.vars] at hi; exact matchL_uniq he he' ps hps r.2 i hi
theorem matchL_uniq {θ θ' : Nat → Ty} {Δ} {e e' : Nat → D.U} (he : EnvOK θ Δ e) (he' : EnvOK θ' Δ e') :
    ∀ (ps : List Pat) {ts}, PTL D Δ ps ts → Pat.valL D θ e ps = Pat.valL D θ' e' ps → ∀ i ∈ Pat.varsL ps, e i = e' i
  | [], _, _, _, i, hi => by simp [Pat.varsL] at hi
  | p :: ps, _, .cons h hs, hv, i, hi => by
    simp only [Pat.valL, List.cons.injEq] at hv
    simp only [Pat.varsL, List.mem_append] at hi
    exact hi.elim (match_uniq he he' p h hv.1 i) (matchL_uniq he he' ps hs hv.2 i)
end

theorem mem_valL (θ : Nat → Ty) (e : Nat → D.U) : ∀ (ps : List Pat) {q}, q ∈ ps → q.val D θ e ∈ Pat.valL D θ e ps
  | p :: ps, q, h => by
    simp only [Pat.valL, List.mem_cons] at h ⊢
    exact h.imp (fun h => by rw [h]) (mem_valL θ e ps)

mutual
/-- the value of a smaller part is smaller: it is an argument of a constructor, or inside one (`con_size`) -/
theorem sub_lt {θ : Nat → Ty} {Δ} {e : Nat → D.U} (he : EnvOK θ Δ e) :
    ∀ (p : Pat) {τ}, PT D Δ p τ → ∀ q ∈ p.sub, D.size (q.val D θ e) < D.size (p.val D θ e)
  | .var _, _, _, q, hq => by simp [Pat.sub] at hq
  | .con c ts ρ ps, _, h, q, hq => by
    cases h with | con hok hl hps =>
    have o := hok θ
    have lt : ∀ v ∈ Pat.valL D θ e ps, D.size v < D.size ((Pat.con c ts ρ ps).val D θ e) := fun v hv => by
      simp only [Pat.val]; rw [subst_arrows] at o ⊢
      exact D.con_size o (by simpa using hl) (patL_ty he hps) hv
    rcases List.mem_append.mp hq with hq | hq
    · exact lt _ (mem_valL θ e ps hq)
    · obtain ⟨v, hv, hl⟩ := subL_lt he ps hps q hq; exact Nat.lt_trans hl (lt v hv)
theorem subL_lt {θ : Nat → Ty} {Δ} {e : Nat → D.U} (he : EnvOK θ Δ e) :
    ∀ (ps : List Pat) {ts}, PTL D Δ ps ts → ∀ q ∈ Pat.subL ps, ∃ v ∈ Pat.valL D θ e ps, D.size (q.val D θ e) < D.size v
  | [], _, _, q, hq => by simp [Pat.subL] at hq
  | p :: ps, _, .cons h hs, q, hq => by
    simp only [Pat.valL, List.mem_cons]
    rcases List.mem_append.mp hq with hq | hq
    · exact ⟨_, .inl rfl, sub_lt he p h q hq⟩
    · obtain ⟨v, hv, hl⟩ := subL_lt he ps hs q hq; exact ⟨v, .inr hv, hl⟩
end

/-! ## Evaluation -/

theorem eval_apps (π : Names D) (θ e) : ∀ (as : List Tm) (h : Tm),
    (apps h as).eval D π θ e = D.apps (h.eval D π θ e) (as.map (Tm.eval D π θ e))
  | [], _ => rfl
  | a :: as, h => eval_apps π θ e as (.app h a)

mutual
theorem Pat.tm_eval (π : Names D) (θ e) : ∀ p : Pat, p.tm.eval D π θ e = p.val D θ e
  | .var _ => rfl
  | .con c ts ρ ps => by simp only [Pat.tm, Pat.val, eval_apps, Pat.tmL_eval π θ e ps]; rfl
theorem Pat.tmL_eval (π : Names D) (θ e) : ∀ ps : List Pat, (Pat.tmL ps).map (Tm.eval D π θ e) = Pat.valL D θ e ps
  | [] => rfl
  | p :: ps => by simp only [Pat.tmL, Pat.valL, List.map_cons, Pat.tm_eval π θ e p, Pat.tmL_eval π θ e ps]
end

theorem typ_apps {Δ} : ∀ (as : List Tm) (h : Tm) (σ : Ty), Typ D.conOK Δ (apps h as) σ →
    ∃ ts, Typ D.conOK Δ h (arrows ts σ) ∧ ts.length = as.length ∧
      ∀ (π : Names D) θ e, (∀ x τ, D.ty (π x τ) = τ) → EnvOK θ Δ e →
        Typed D.ty (as.map (Tm.eval D π θ e)) (ts.map (Ty.subst θ))
  | [], _, _, h => ⟨[], h, rfl, fun _ _ _ _ _ => .nil⟩
  | a :: as, h, σ, H => by
    obtain ⟨ts, h1, hl, h2⟩ := typ_apps as (.app h a) σ H
    cases h1 with | app hf ha =>
    exact ⟨_ :: ts, hf, by simp [hl], fun π θ e hπ he => .cons (eval_ty hπ he ha) (h2 π θ e hπ he)⟩

/-- the value of a term only depends on the types of its type parameters and on its variables -/
theorem eval_congr {π : Names D} {Δ} {θ θ' : Nat → Ty} {e e' : Nat → D.U} {t τ} (h : Typ D.conOK Δ t τ)
    (ht : ∀ i, t.hasTV i → θ i = θ' i) (he : ∀ i, i < Δ.length → e i = e' i) :
    t.eval D π θ e = t.eval D π θ' e' := by
  induction h with
  | bv h => exact he _ (List.getElem?_eq_some_iff.mp h).1
  | cn => simp only [Tm.eval]; rw [subst_congr _ ht]
  | con _ => simp only [Tm.eval]; rw [subst_congr _ ht]
  | app _ _ iha ihb =>
    simp only [Tm.eval]; rw [iha fun i hi => ht i (.inl hi), ihb fun i hi => ht i (.inr hi)]

/-- two choices of values that agree on the calls a right side makes give it the same value -/
theorem eval_agree {f n k ok S} {Δ θ} {e : Nat → D.U} {π π' : Names D} (hπ : ∀ x τ, D.ty (π x τ) = τ)
    (he : EnvOK θ Δ e) (P : D.U → Prop) (hS : ∀ t, S t → P (t.eval D π θ e))
    (hx : ∀ x, x ≠ f → ok x → ∀ τ, π x τ = π' x τ)
    (hf : ∀ ts ρ vs v, ts.length = n → Typed D.ty vs ts → vs[k]? = some v → P v →
      D.apps (π f (arrows ts ρ)) vs = D.apps (π' f (arrows ts ρ)) vs) :
    ∀ {t τ}, Good f n k ok S t → Typ D.conOK Δ t τ → t.eval D π θ e = t.eval D π' θ e := by
  intro hg
  rename_i τ₀
  induction hg generalizing τ₀ with
  | bv => intro _; rfl
  | con => intro _; rfl
  | cn h1 h2 => intro _; exact hx _ h1 h2 _
  | app _ _ iha ihb =>
    intro h; cases h with | app ha hb => simp only [Tm.eval]; rw [iha ha, ihb hb]
  | @call σ as t hl _ hk ht ih =>
    intro h
    obtain ⟨ts, h1, hl', h2⟩ := typ_apps as _ _ h
    have hargs : as.map (Tm.eval D π θ e) = as.map (Tm.eval D π' θ e) := by
      apply List.map_congr_left; intro a ha
      obtain ⟨σ', hσ'⟩ := typ_arg as _ _ h a ha
      exact ih a ha hσ'
    cases h1
    rw [eval_apps, eval_apps, ← hargs]
    simp only [Tm.eval, subst_arrows]
    exact hf _ _ _ (t.eval D π θ e) (by simp [hl', hl]) (h2 π θ e hπ he) (by simp [hk]) (hS t ht)
where
  typ_arg {Δ} : ∀ (as : List Tm) (h : Tm) (σ : Ty), Typ D.conOK Δ (apps h as) σ → ∀ a ∈ as, ∃ σ', Typ D.conOK Δ a σ'
    | [], _, _, _, a, ha => by simp at ha
    | b :: as, h, σ, H, a, ha => by
      rcases List.mem_cons.mp ha with rfl | ha
      · obtain ⟨ts, h1, _, _⟩ := typ_apps as (.app h a) σ H
        cases h1 with | app _ h => exact ⟨_, h⟩
      · exact typ_arg as (.app h b) σ H a ha

/-! ## One step: the functions of one rank, given values for their recursive calls -/

section Step
variable (D) (args : Nat → List Ty) (res : Nat → Ty) (defs : List Entry)

/-- the entry en, at the types θ and the values e of its variables, applies to f at τ on vs -/
def Fires (f : Nat) (τ : Ty) (vs : List D.U) (en : Entry) (θ : Nat → Ty) (e : Nat → D.U) : Prop :=
  en ∈ defs ∧ en.f = f ∧ EnvOK θ en.Δ e ∧ (arrows (args f) (res f)).subst θ = τ ∧ Pat.valL D θ e en.ps = vs

def resN : Nat → Ty → Ty
  | n + 1, .arrow _ b => resN n b
  | _, τ => τ

theorem resN_arrows : ∀ (ts : List Ty) (ρ : Ty), resN ts.length (arrows ts ρ) = ρ
  | [], ρ => by simp [arrows, resN]
  | _ :: ts, ρ => by simp [arrows, resN, resN_arrows ts ρ]

open Classical in
/-- the right side of the entry that applies, and any value where none does -/
noncomputable def out (π : Names D) (f : Nat) (τ : Ty) (vs : List D.U) : D.U :=
  if h : ∃ q : Entry × (Nat → Ty) × (Nat → D.U), Fires D args res defs f τ vs q.1 q.2.1 q.2.2
  then h.choose.1.rhs.eval D π h.choose.2.1 h.choose.2.2
  else (D.inh (resN (args f).length τ)).choose

open Classical in
/-- new values for the defined names of rank r, whose recursive calls are given by π -/
noncomputable def step (rank : Nat → Nat) (r : Nat) (base π : Names D) : Names D := fun f τ =>
  if h : ((∃ en ∈ defs, en.f = f) ∧ rank f = r) ∧ ∃ v, D.ty v = τ ∧
      ∀ ts ρ vs, τ = arrows ts ρ → ts.length = (args f).length → Typed D.ty vs ts →
        D.apps v vs = out D args res defs π f τ vs
  then h.2.choose else base f τ
end Step

variable {args : Nat → List Ty} {res : Nat → Ty} {defs : List Entry} {rank kf : Nat → Nat}

/-- at most one entry applies, with one choice of types and of values. This is where the type
    parameters of an entry must be those of f (condition 5): the instance τ of f fixes them -/
theorem out_eq (hc : Ranked D args res defs rank kf) (π : Names D) {f τ vs en θ e}
    (h : Fires D args res defs f τ vs en θ e) : out D args res defs π f τ vs = en.rhs.eval D π θ e := by
  have H : ∃ q : Entry × (Nat → Ty) × (Nat → D.U), Fires D args res defs f τ vs q.1 q.2.1 q.2.2 := ⟨(en, θ, e), h⟩
  unfold out; rw [dite_eq_left H]
  have h' := H.choose_spec
  revert h'; generalize H.choose = q; obtain ⟨en', θ', e'⟩ := q
  intro h'
  obtain ⟨m, hf, he, ht, hv⟩ := h
  obtain ⟨m', hf', he', ht', hv'⟩ := h'
  have hvv : Pat.valL D θ' e' en'.ps = Pat.valL D θ e en.ps := hv'.trans hv.symm
  have hen : en' = en := hc.noov _ m' _ m (hf'.trans hf.symm)
    (matchL_overlap he' he _ _ (hc.pats _ m') (hc.pats _ m) hvv)
  simp only at he' hvv ⊢
  subst hen
  have hθ : ∀ i, (arrows (args f) (res f)).has i → θ' i = θ i := subst_inj _ (ht'.trans ht.symm)
  exact eval_congr (hc.rhs _ m) (fun i hi => hθ i (hf ▸ hc.tvs _ m i (.inl hi)))
    (fun i hi => matchL_uniq he' he _ (hc.pats _ m) hvv i (hc.used _ m i hi))

theorem out_ty (hc : Ranked D args res defs rank kf) {π : Names D} (hπ : ∀ x τ, D.ty (π x τ) = τ) (f τ vs) :
    D.ty (out D args res defs π f τ vs) = resN (args f).length τ := by
  by_cases H : ∃ q : Entry × (Nat → Ty) × (Nat → D.U), Fires D args res defs f τ vs q.1 q.2.1 q.2.2
  · obtain ⟨⟨en, θ, e⟩, h⟩ := H
    rw [out_eq hc π h]
    obtain ⟨m, hf, he, ht, _⟩ := h
    subst hf
    rw [eval_ty hπ he (hc.rhs _ m), ← ht, subst_arrows]
    have := resN_arrows ((args en.f).map (Ty.subst θ)) ((res en.f).subst θ)
    simpa using this.symm
  · unfold out; rw [dite_eq_right H]; exact (D.inh _).choose_spec

theorem arrows_inj : ∀ {ts ts' : List Ty} {ρ ρ'}, arrows ts ρ = arrows ts' ρ' → ts.length = ts'.length → ts = ts' ∧ ρ = ρ'
  | [], [], _, _, h, _ => ⟨rfl, h⟩
  | t :: ts, t' :: ts', _, _, h, hl => by
    simp only [arrows, Ty.arrow.injEq] at h
    have := arrows_inj h.2 (by simpa using hl)
    exact ⟨by rw [h.1, this.1], this.2⟩

theorem step_exists (hc : Ranked D args res defs rank kf) {π : Names D} (hπ : ∀ x τ, D.ty (π x τ) = τ) (f τ) :
    ∃ v, D.ty v = τ ∧ ∀ ts ρ vs, τ = arrows ts ρ → ts.length = (args f).length → Typed D.ty vs ts →
        D.apps v vs = out D args res defs π f τ vs := by
  by_cases h : ∃ ts ρ, τ = arrows ts ρ ∧ ts.length = (args f).length
  · obtain ⟨ts, ρ, rfl, hl⟩ := h
    obtain ⟨v, hv, ha⟩ := lamN ts ρ (out D args res defs π f (arrows ts ρ))
      (fun vs _ => by rw [out_ty hc hπ, ← hl, resN_arrows])
    refine ⟨v, hv, fun ts' ρ' vs h hl' hvs => ha vs ?_⟩
    rw [(arrows_inj h (hl.trans hl'.symm)).1]; exact hvs
  · obtain ⟨v, hv⟩ := D.inh τ
    exact ⟨v, hv, fun ts ρ _ h1 h2 _ => absurd ⟨ts, ρ, h1, h2⟩ h⟩

theorem step_ty {r : Nat} {base π : Names D} (hb : ∀ x τ, D.ty (base x τ) = τ) (f τ) :
    D.ty (step D args res defs rank r base π f τ) = τ := by
  unfold step; split
  · rename_i h; exact h.2.choose_spec.1
  · exact hb f τ

theorem step_apps (hc : Ranked D args res defs rank kf) {base π : Names D} (hπ : ∀ x τ, D.ty (π x τ) = τ)
    {f ts ρ vs} (hf : ∃ en ∈ defs, en.f = f) (hl : ts.length = (args f).length) (hvs : Typed D.ty vs ts) :
    D.apps (step D args res defs rank (rank f) base π f (arrows ts ρ)) vs = out D args res defs π f (arrows ts ρ) vs := by
  unfold step; rw [dite_eq_left ⟨⟨hf, rfl⟩, step_exists hc hπ f _⟩]
  exact (Exists.choose_spec (step_exists hc hπ f (arrows ts ρ))).2 ts ρ vs rfl hl hvs

theorem step_other {r : Nat} {base π : Names D} {f} (h : (∃ en ∈ defs, en.f = f) → rank f ≠ r) (τ) :
    step D args res defs rank r base π f τ = base f τ := by
  unfold step; rw [dite_eq_right]; rintro ⟨⟨h1, h2⟩, _⟩; exact h h1 h2

/-! ## Repeating the step: s steps are enough for a k-th argument of size less than s -/

variable (D args res defs rank) in
noncomputable def stage (r : Nat) (base : Names D) : Nat → Names D
  | 0 => base
  | s + 1 => step D args res defs rank r base (stage r base s)

theorem stage_ty {r : Nat} {base : Names D} (hb : ∀ x τ, D.ty (base x τ) = τ) :
    ∀ s x τ, D.ty (stage D args res defs rank r base s x τ) = τ
  | 0 => hb
  | _ + 1 => step_ty hb

theorem stage_other {r : Nat} {base : Names D} {f} (h : (∃ en ∈ defs, en.f = f) → rank f ≠ r) :
    ∀ s τ, stage D args res defs rank r base s f τ = base f τ
  | 0, _ => rfl
  | _ + 1, τ => step_other h τ

/-- the size of the k-th argument, 0 when there is none (a constant) -/
def szk (vs : List D.U) (k : Nat) : Nat := (vs[k]?.map D.size).getD 0

theorem valL_get {θ : Nat → Ty} {e : Nat → D.U} : ∀ (ps : List Pat) (k : Nat) (p : Pat), ps[k]? = some p →
    (Pat.valL D θ e ps)[k]? = some (p.val D θ e)
  | [], _, _, h => by simp at h
  | q :: ps, 0, p, h => by simp at h; subst h; simp [Pat.valL]
  | q :: ps, k + 1, p, h => by simp [Pat.valL] at h ⊢; exact valL_get ps k p h

theorem ptl_get {Δ} : ∀ {ps : List Pat} {ts : List Ty}, PTL D Δ ps ts → ∀ (k : Nat) (p : Pat), ps[k]? = some p →
    ∃ τ, PT D Δ p τ
  | _, _, .nil, _, _, h => by simp at h
  | _, _, .cons hp _, 0, _, h => by simp at h; subst h; exact ⟨_, hp⟩
  | _, _, .cons _ hs, k + 1, p, h => ptl_get hs k p (by simpa using h)

/-- condition 3: the k-th argument of a recursive call is smaller than the k-th argument it came from,
    whatever instance the call is at -/
theorem smaller_lt {θ Δ} {e : Nat → D.U} (he : EnvOK θ Δ e) (π : Names D) {ps ts k t} (h : PTL D Δ ps ts)
    (hs : Smaller ps k t) : D.size (t.eval D π θ e) < szk (Pat.valL D θ e ps) k := by
  obtain ⟨p, hk, q, hq, rfl⟩ := hs
  obtain ⟨τ, hp⟩ := ptl_get h k _ hk
  have : szk (Pat.valL D θ e ps) k = D.size (p.val D θ e) := by simp [szk, valL_get ps k _ hk]
  rw [this, Pat.tm_eval]
  exact sub_lt he p hp q hq

theorem names_ok {r f : Nat} (hr : rank f = r) {x} (h : (∃ en' ∈ defs, en'.f = x) → rank x < rank f) :
    (∃ en ∈ defs, en.f = x) → rank x ≠ r := fun hx => by have := h hx; omega

theorem stage_stable (hc : Ranked D args res defs rank kf) {base : Names D} (hb : ∀ x τ, D.ty (base x τ) = τ)
    {f : Nat} (hf : ∃ en ∈ defs, en.f = f) : ∀ s s' ts ρ vs, ts.length = (args f).length → Typed D.ty vs ts →
      szk vs (kf f) < s → szk vs (kf f) < s' →
      D.apps (stage D args res defs rank (rank f) base s f (arrows ts ρ)) vs =
        D.apps (stage D args res defs rank (rank f) base s' f (arrows ts ρ)) vs
  | 0, _, _, _, _, _, _, h, _ => absurd h (Nat.not_lt_zero _)
  | _ + 1, 0, _, _, _, _, _, _, h => absurd h (Nat.not_lt_zero _)
  | s + 1, s' + 1, ts, ρ, vs, hl, hvs, h, h' => by
    simp only [stage]
    rw [step_apps hc (stage_ty hb s) hf hl hvs, step_apps hc (stage_ty hb s') hf hl hvs]
    by_cases H : ∃ q : Entry × (Nat → Ty) × (Nat → D.U), Fires D args res defs f (arrows ts ρ) vs q.1 q.2.1 q.2.2
    · obtain ⟨⟨en, θ, e⟩, hq⟩ := H
      rw [out_eq hc _ hq, out_eq hc _ hq]
      obtain ⟨m, hff, he, _, hv⟩ := hq
      simp only at m hff he hv ⊢
      subst hff
      refine eval_agree (stage_ty hb s) he (fun v => D.size v < szk vs (kf en.f)) ?_ ?_ ?_
        (hc.calls _ m) (hc.rhs _ m)
      · intro t ht; rw [← hv]; exact smaller_lt he _ (hc.pats _ m) ht
      · intro x _ hx τ; rw [stage_other (names_ok rfl hx), stage_other (names_ok rfl hx)]
      · intro ts' ρ' vs' v hl' hvs' hk hlt
        have : szk vs' (kf en.f) = D.size v := by simp [szk, hk]
        exact stage_stable hc hb ⟨en, m, rfl⟩ s s' ts' ρ' vs' hl' hvs' (by omega) (by omega)
    · unfold out; rw [dite_eq_right H, dite_eq_right H]

/-! ## The theorem -/

theorem valL_typed {θ Δ} {e : Nat → D.U} (he : EnvOK θ Δ e) {ps ts} (h : PTL D Δ ps ts) :
    Typed D.ty (Pat.valL D θ e ps) (ts.map (Ty.subst θ)) := patL_ty he h

/-- the entry is true when the names have the values π: at every choice of types θ, for all values e -/
def Entry.Holds (args : Nat → List Ty) (res : Nat → Ty) (π : Names D) (en : Entry) : Prop :=
  ∀ θ e, EnvOK θ en.Δ e →
    D.apps (π en.f ((arrows (args en.f) (res en.f)).subst θ)) (Pat.valL D θ e en.ps) = en.rhs.eval D π θ e

theorem extend_rank (hc : Ranked D args res defs rank kf) (π₀ : Names D) (h₀ : ∀ x τ, D.ty (π₀ x τ) = τ) :
    ∀ r, ∃ π : Names D, (∀ x τ, D.ty (π x τ) = τ) ∧ (∀ x, (¬ ∃ en ∈ defs, en.f = x) → π x = π₀ x) ∧
      ∀ en ∈ defs, rank en.f < r → en.Holds args res π
  | 0 => ⟨π₀, h₀, fun _ _ => rfl, fun _ _ h => absurd h (Nat.not_lt_zero _)⟩
  | r + 1 => by
    obtain ⟨base, hb, hu, hh⟩ := extend_rank hc π₀ h₀ r
    -- the values after enough steps for each list of arguments
    have H : ∀ f τ, ∃ v, D.ty v = τ ∧ (((∃ en ∈ defs, en.f = f) → rank f ≠ r) → v = base f τ) ∧
        ((∃ en ∈ defs, en.f = f) → rank f = r → ∀ ts ρ vs, τ = arrows ts ρ → ts.length = (args f).length →
          Typed D.ty vs ts → D.apps v vs = D.apps (stage D args res defs rank r base (szk vs (kf f) + 1) f τ) vs) := by
      intro f τ
      by_cases hf : (∃ en ∈ defs, en.f = f) ∧ rank f = r
      · by_cases h : ∃ ts ρ, τ = arrows ts ρ ∧ ts.length = (args f).length
        · obtain ⟨ts, ρ, rfl, hl⟩ := h
          obtain ⟨v, hv, ha⟩ := lamN ts ρ
            (fun vs => D.apps (stage D args res defs rank r base (szk vs (kf f) + 1) f (arrows ts ρ)) vs)
            (fun vs hvs => apps_ty (stage_ty hb _ _ _) hvs)
          refine ⟨v, hv, fun h => absurd hf.2 (h hf.1), fun _ _ ts' ρ' vs h hl' hvs => ha vs ?_⟩
          rw [(arrows_inj h (hl.trans hl'.symm)).1]; exact hvs
        · obtain ⟨v, hv⟩ := D.inh τ
          exact ⟨v, hv, fun h => absurd hf.2 (h hf.1), fun _ _ ts ρ _ h1 h2 _ => absurd ⟨ts, ρ, h1, h2⟩ h⟩
      · exact ⟨base f τ, hb f τ, fun _ => rfl, fun h1 h2 => absurd ⟨h1, h2⟩ hf⟩
    let π : Names D := fun f τ => (H f τ).choose
    have hπ : ∀ x τ, D.ty (π x τ) = τ := fun x τ => (H x τ).choose_spec.1
    have hsame : ∀ x, ((∃ en ∈ defs, en.f = x) → rank x ≠ r) → ∀ τ, π x τ = base x τ :=
      fun x h τ => (H x τ).choose_spec.2.1 h
    have hnew : ∀ f, (∃ en ∈ defs, en.f = f) → rank f = r → ∀ ts ρ vs, ts.length = (args f).length →
        Typed D.ty vs ts → D.apps (π f (arrows ts ρ)) vs =
          D.apps (stage D args res defs rank r base (szk vs (kf f) + 1) f (arrows ts ρ)) vs :=
      fun f h1 h2 ts ρ vs => (H f (arrows ts ρ)).choose_spec.2.2 h1 h2 ts ρ vs rfl
    refine ⟨π, hπ, fun x hx => ?_, fun en m hr => ?_⟩
    · rw [← hu x hx]; funext τ; exact hsame x (fun h => absurd h hx) τ
    · intro θ e he
      by_cases hlt : rank en.f < r
      · -- an earlier function: nothing in its entry changed
        rw [hsame en.f (fun _ => by omega), hh en m hlt θ e he]
        refine eval_agree hb he (fun _ => True) (fun _ _ => trivial) ?_ ?_ (hc.calls _ m) (hc.rhs _ m)
        · intro x _ hx τ; exact (hsame x (fun h => by have := hx h; omega) τ).symm
        · intro ts ρ vs _ _ _ _ _; rw [hsame en.f (fun _ => by omega)]
      · have hreq : rank en.f = r := by omega
        subst hreq
        have hf : ∃ en' ∈ defs, en'.f = en.f := ⟨en, m, rfl⟩
        have hvs := valL_typed he (hc.pats _ m)
        have hfire : Fires D args res defs en.f ((arrows (args en.f) (res en.f)).subst θ) (Pat.valL D θ e en.ps) en θ e :=
          ⟨m, rfl, he, rfl, rfl⟩
        rw [subst_arrows] at hfire ⊢
        rw [hnew _ hf rfl _ _ _ (by simp) hvs]
        simp only [stage]
        rw [step_apps hc (stage_ty hb _) hf (by simp) hvs, out_eq hc _ hfire]
        refine eval_agree (stage_ty hb _) he (fun v => D.size v < szk (Pat.valL D θ e en.ps) (kf en.f)) ?_ ?_ ?_
          (hc.calls _ m) (hc.rhs _ m)
        · intro t ht; exact smaller_lt he _ (hc.pats _ m) ht
        · intro x _ hx τ; rw [stage_other (names_ok rfl hx), hsame x (names_ok rfl hx)]
        · intro ts ρ vs v hl hv hk hlt
          have : szk vs (kf en.f) = D.size v := by simp [szk, hk]
          rw [hnew _ hf rfl _ _ _ hl hv]
          exact stage_stable hc hb hf _ _ _ _ _ hl hv (by omega) (by omega)

/-- **Ranked polymorphic definitions extend every standard model.** Whatever values π₀ the names have,
    the names with checked definitions can be given values at every type so that all their entries are
    true at every choice of types, and every other name keeps its values. -/
theorem checked_extends (hc : Ranked D args res defs rank kf) (π₀ : Names D) (h₀ : ∀ x τ, D.ty (π₀ x τ) = τ) :
    ∃ π : Names D, (∀ x τ, D.ty (π x τ) = τ) ∧ (∀ x, (¬ ∃ en ∈ defs, en.f = x) → π x = π₀ x) ∧
      ∀ en ∈ defs, en.Holds args res π := by
  obtain ⟨π, h1, h2, h3⟩ := extend_rank hc π₀ h₀ ((defs.map fun en => rank en.f).foldr Nat.max 0 + 1)
  exact ⟨π, h1, h2, fun en m => h3 en m (Nat.lt_succ_of_le (le_max defs en m))⟩
where
  le_max : ∀ (l : List Entry) (en : Entry), en ∈ l → rank en.f ≤ (l.map fun en => rank en.f).foldr Nat.max 0
    | b :: l, en, m => by
      rcases List.mem_cons.mp m with rfl | m
      · exact Nat.le_max_left _ _
      · exact Nat.le_trans (le_max l en m) (Nat.le_max_right _ _)
end YUP.Ext
