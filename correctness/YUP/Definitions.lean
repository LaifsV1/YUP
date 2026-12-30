/-
  YUP formalisation: checked function definitions.

  Main theorem `checked_satisfiable`: definitions that pass the checks (patterns on the left,
  no overlap, recursion on a smaller argument, no cycles) can all be true, so by `consistent`
  they cannot prove Falsity (`checked_consistent`).

  The model: each function name is a value `tag f vs` (its arguments so far); applying it to its
  last argument runs the first equation whose patterns match, or gives a value of its result type
  when none does. Running is a relation `Run`; it is deterministic because equations do not
  overlap, and it terminates on values of the right types by induction on the rank of the
  function and the size of its decreasing argument.
-/
import YUP.Soundness

namespace YUP

/-! ## Patterns -/

inductive Pat where
  | var (i : Nat)
  | zero
  | suc (p : Pat)
  | nil
  | cons (p q : Pat)
  | tt
  | ff
  | pair (p q : Pat)
  | con (d c : Nat) (ps : List Pat)

mutual
def Pat.toTm : Pat → Tm
  | .var i      => .bv i
  | .zero       => .zero
  | .suc p      => .suc p.toTm
  | .nil        => .nil
  | .cons p q   => .cons p.toTm q.toTm
  | .tt         => .tt
  | .ff         => .ff
  | .pair p q   => .pair p.toTm q.toTm
  | .con d c ps => apps (.con d c) (Pat.toTmL ps)
def Pat.toTmL : List Pat → List Tm
  | []      => []
  | p :: ps => p.toTm :: Pat.toTmL ps
end

mutual
def Pat.vars : Pat → List Nat
  | .var i      => [i]
  | .suc p      => p.vars
  | .cons p q   => p.vars ++ q.vars
  | .pair p q   => p.vars ++ q.vars
  | .con _ _ ps => Pat.varsL ps
  | _           => []
def Pat.varsL : List Pat → List Nat
  | []      => []
  | p :: ps => p.vars ++ Pat.varsL ps
end

mutual
/-- sub(p): the smaller parts of a pattern -/
def Pat.sub : Pat → List Pat
  | .suc p      => p :: p.sub
  | .cons p q   => p :: q :: (p.sub ++ q.sub)
  | .pair p q   => p :: q :: (p.sub ++ q.sub)
  | .con _ _ ps => ps ++ Pat.subL ps
  | _           => []
def Pat.subL : List Pat → List Pat
  | []      => []
  | p :: ps => p.sub ++ Pat.subL ps
end

abbrev Binds := List (Nat × V)

mutual
def Pat.match : Pat → V → Option Binds
  | .var i,      v          => some [(i, v)]
  | .zero,       .n 0       => some []
  | .suc p,      .n (k + 1) => p.match (.n k)
  | .nil,        .nil       => some []
  | .cons p q,   .cons a b  =>
    match p.match a, q.match b with
    | some x, some y => some (x ++ y)
    | _,      _      => none
  | .tt,         .b true    => some []
  | .ff,         .b false   => some []
  | .pair p q,   .pair a b  =>
    match p.match a, q.match b with
    | some x, some y => some (x ++ y)
    | _,      _      => none
  | .con d c ps, .con d' c' ws => if d = d' ∧ c = c' then Pat.matchL ps ws else none
  | _,           _          => none
def Pat.matchL : List Pat → List V → Option Binds
  | [],      []      => some []
  | p :: ps, w :: ws =>
    match p.match w, Pat.matchL ps ws with
    | some x, some y => some (x ++ y)
    | _,      _      => none
  | _,       _       => none
end

/-- a value outside every type -/
def J : V := .atom 0

def envOf (bs : Binds) (i : Nat) : V := (bs.lookup i).getD J

/-! ## Types -/

def Ty.args : Ty → List Ty
  | .arrow a b => a :: b.args
  | _          => []

def Ty.res : Ty → Ty
  | .arrow _ b => b.res
  | t          => t

theorem arrows_args_res : ∀ τ : Ty, arrows τ.args τ.res = τ
  | .arrow a b => by simp [Ty.args, Ty.res, arrows, arrows_args_res b]
  | .bool | .nat | .list _ | .prop | .tvar _ | .pair _ _ | .data _ _ | .param _ | .tnil
  | .tcons _ _ => rfl

theorem arrows_full : ∀ (ts : List Ty) (τ σ : Ty), arrows ts τ = σ → ts.length = σ.args.length →
    ts = σ.args ∧ τ = σ.res
  | [], τ, σ, h, hl => by
    subst h
    cases τ <;> simp_all [Ty.args, Ty.res, arrows]
  | t :: ts, τ, σ, h, hl => by
    subst h
    simp only [arrows, Ty.args, Ty.res, List.length_cons, Nat.add_right_cancel_iff] at hl ⊢
    have := arrows_full ts τ _ rfl hl
    exact ⟨by rw [← this.1], this.2⟩

/-- the constant function with value w -/
abbrev K (w : V) : V := .pair (.atom 2) w

/-- `RT sg τ v`: v is a value of τ built from constructors, in every model below -/
inductive RT (sg : Sig) : Ty → V → Prop where
  | bool : RT sg .bool (.b true)
  | nat : RT sg .nat (.n 0)
  | list {τ : Ty} : RT sg (.list τ) .nil
  | prop : RT sg .prop (.b true)
  | tvar {i : Nat} : RT sg (.tvar i) (.b true)
  | pair {a b : Ty} {x y : V} : RT sg a x → RT sg b y → RT sg (.pair a b) (.pair x y)
  | arrow {a b : Ty} {w : V} : RT sg b w → RT sg (.arrow a b) (K w)
  | data {d c : Nat} {ps : Ty} {ws : List V} : c < (sg.decl d).ctors.length →
      ws.length = (sg.args d c).length →
      (∀ i (h1 : i < ws.length) (h2 : i < (sg.args d c).length),
        RT sg (Arg.type d ps (sg.args d c)[i]) ws[i]) →
      RT sg (.data d ps) (.con d c ws)

def Inh (sg : Sig) (τ : Ty) : Prop := ∃ v, RT sg τ v

/-- the argument types of functions are inhabited, so a value outside every type stays outside -/
def Solid (sg : Sig) : Ty → Prop
  | .arrow a b => Inh sg a ∧ Solid sg b
  | _          => True

/-! ## Equations -/

/-- ∀ x̄ : vars . f pats = rhs : τ, where bv i has type vars[i] -/
structure Entry where
  f    : Nat
  vars : List Ty
  pats : List Pat
  rhs  : Tm
  τ    : Ty

def allsF : List Ty → F → F
  | [],      a => a
  | t :: ts, a => allsF ts (.all t a)

def Entry.toF (en : Entry) : F :=
  allsF en.vars (.eq (apps (.fv en.f) (Pat.toTmL en.pats)) en.rhs en.τ)

/-- typing of right sides, with bv i : Δ[i] -/
inductive TT (sg : Sig) (ψ : Ctx) (Δ : List Ty) : Tm → Ty → Prop where
  | fv {x : Nat} {τ : Ty} : lookup ψ x = some τ → TT sg ψ Δ (.fv x) τ
  | bv {i : Nat} {τ : Ty} : Δ[i]? = some τ → TT sg ψ Δ (.bv i) τ
  | app {t u : Tm} {a b : Ty} : TT sg ψ Δ t (.arrow a b) → TT sg ψ Δ u a → Solid sg b →
      TT sg ψ Δ (.app t u) b
  | tt : TT sg ψ Δ .tt .bool
  | ff : TT sg ψ Δ .ff .bool
  | zero : TT sg ψ Δ .zero .nat
  | suc {t : Tm} : TT sg ψ Δ t .nat → TT sg ψ Δ (.suc t) .nat
  | nil {τ : Ty} : TT sg ψ Δ .nil (.list τ)
  | cons {a b : Tm} {τ : Ty} : TT sg ψ Δ a τ → TT sg ψ Δ b (.list τ) → TT sg ψ Δ (.cons a b) (.list τ)
  | pair {a b : Tm} {τ₁ τ₂ : Ty} : TT sg ψ Δ a τ₁ → TT sg ψ Δ b τ₂ →
      TT sg ψ Δ (.pair a b) (.pair τ₁ τ₂)
  | con {d c : Nat} {ps : Ty} : c < (sg.decl d).ctors.length → TT sg ψ Δ (.con d c) (ctorTy sg d c ps)

/-- typing of patterns -/
inductive PT (sg : Sig) (Δ : List Ty) : Pat → Ty → Prop where
  | var {i : Nat} {τ : Ty} : Δ[i]? = some τ → PT sg Δ (.var i) τ
  | zero : PT sg Δ .zero .nat
  | suc {p : Pat} : PT sg Δ p .nat → PT sg Δ (.suc p) .nat
  | nil {τ : Ty} : PT sg Δ .nil (.list τ)
  | cons {p q : Pat} {τ : Ty} : PT sg Δ p τ → PT sg Δ q (.list τ) → PT sg Δ (.cons p q) (.list τ)
  | tt : PT sg Δ .tt .bool
  | ff : PT sg Δ .ff .bool
  | pair {p q : Pat} {τ₁ τ₂ : Ty} : PT sg Δ p τ₁ → PT sg Δ q τ₂ → PT sg Δ (.pair p q) (.pair τ₁ τ₂)
  | con {d c : Nat} {ps : Ty} {qs : List Pat} : c < (sg.decl d).ctors.length →
      qs.length = (sg.args d c).length →
      (∀ i (h1 : i < qs.length) (h2 : i < (sg.args d c).length),
        PT sg Δ qs[i] (Arg.type d ps (sg.args d c)[i])) →
      PT sg Δ (.con d c qs) (.data d ps)

def Tm.head : Tm → Tm
  | .app t _ => t.head
  | t        => t

/-- every call of f is applied to n arguments, the k-th in S -/
inductive Good (f n k : Nat) (S : Tm → Prop) : Tm → Prop where
  | fv {x : Nat} : x ≠ f → Good f n k S (.fv x)
  | bv {i : Nat} : Good f n k S (.bv i)
  | tt : Good f n k S .tt
  | ff : Good f n k S .ff
  | zero : Good f n k S .zero
  | nil : Good f n k S .nil
  | con {d c : Nat} : Good f n k S (.con d c)
  | suc {t : Tm} : Good f n k S t → Good f n k S (.suc t)
  | cons {a b : Tm} : Good f n k S a → Good f n k S b → Good f n k S (.cons a b)
  | pair {a b : Tm} : Good f n k S a → Good f n k S b → Good f n k S (.pair a b)
  | app {t u : Tm} : (Tm.app t u).head ≠ .fv f → Good f n k S t → Good f n k S u →
      Good f n k S (.app t u)
  | call {as : List Tm} : as.length = n → (∀ a ∈ as, Good f n k S a) →
      (∃ t, as[k]? = some t ∧ S t) → Good f n k S (apps (.fv f) as)

/-- t ∈ sub(p_k) -/
def Smaller (ps : List Pat) (k : Nat) (t : Tm) : Prop := ∃ p, ps[k]? = some p ∧ ∃ q ∈ p.sub, t = q.toTm

/-! ## Running definitions -/

/-- function f applied to vs so far -/
abbrev tag (f : Nat) (vs : List V) : V := .pair (.atom 1) (.con 0 f vs)

section Run

variable (sg : Sig) (ψ : Ctx) (defs : List Entry)

def tyOf (x : Nat) : Ty := (lookup ψ x).getD .bool
def ar (x : Nat) : Nat := (tyOf ψ x).args.length


open Classical in
noncomputable def dv (τ : Ty) : V := if h : Inh sg τ then Classical.choose h else J

def Applicable (v : V) : Prop :=
  (∃ f vs, v = tag f vs ∧ vs.length < ar ψ f) ∨ (∃ w, v = K w) ∨
  (∃ d c args, v = .con d c args ∧ d < sg.length ∧ args.length < (sg.args d c).length)

inductive Job where
  | ev (e : Nat → V) (t : Tm)
  | call (f : Nat) (vs : List V)
  | ap (v x : V)

inductive Run : Job → V → Prop where
  | fvTag {e : Nat → V} {x : Nat} : 0 < ar ψ x → Run (.ev e (.fv x)) (tag x [])
  | fvCall {e : Nat → V} {x : Nat} {w : V} : ar ψ x = 0 → Run (.call x []) w → Run (.ev e (.fv x)) w
  | bv {e : Nat → V} {i : Nat} : Run (.ev e (.bv i)) (e i)
  | app {e : Nat → V} {t u : Tm} {vt vu w : V} :
      Run (.ev e t) vt → Run (.ev e u) vu → Run (.ap vt vu) w → Run (.ev e (.app t u)) w
  | tt {e : Nat → V} : Run (.ev e .tt) (.b true)
  | ff {e : Nat → V} : Run (.ev e .ff) (.b false)
  | zero {e : Nat → V} : Run (.ev e .zero) (.n 0)
  | suc {e : Nat → V} {t : Tm} {v : V} : Run (.ev e t) v → Run (.ev e (.suc t)) (sucV v)
  | nil {e : Nat → V} : Run (.ev e .nil) .nil
  | cons {e : Nat → V} {a b : Tm} {x y : V} :
      Run (.ev e a) x → Run (.ev e b) y → Run (.ev e (.cons a b)) (.cons x y)
  | pair {e : Nat → V} {a b : Tm} {x y : V} :
      Run (.ev e a) x → Run (.ev e b) y → Run (.ev e (.pair a b)) (.pair x y)
  | con {e : Nat → V} {d c : Nat} : Run (.ev e (.con d c)) (.con d c [])
  | hit {f : Nat} {vs : List V} {en : Entry} {bs : Binds} {w : V} :
      en ∈ defs → en.f = f → Pat.matchL en.pats vs = some bs → Run (.ev (envOf bs) en.rhs) w →
      Run (.call f vs) w
  | miss {f : Nat} {vs : List V} :
      (∀ en ∈ defs, en.f = f → Pat.matchL en.pats vs = none) →
      Run (.call f vs) (dv sg (tyOf ψ f).res)
  | part {f : Nat} {vs : List V} {x : V} :
      vs.length + 1 < ar ψ f → Run (.ap (tag f vs) x) (tag f (vs ++ [x]))
  | full {f : Nat} {vs : List V} {x w : V} :
      vs.length + 1 = ar ψ f → Run (.call f (vs ++ [x])) w → Run (.ap (tag f vs) x) w
  | const {w x : V} : Run (.ap (K w) x) w
  | ctor {d c : Nat} {args : List V} {x : V} : d < sg.length → args.length < (sg.args d c).length →
      Run (.ap (.con d c args) x) (.con d c (args ++ [x]))
  | other {v x : V} : ¬ Applicable sg ψ v → Run (.ap v x) J

def NoOverlap : Prop :=
  ∀ e₁ ∈ defs, ∀ e₂ ∈ defs, e₁.f = e₂.f → e₁ ≠ e₂ →
    ∀ vs, Pat.matchL e₁.pats vs = none ∨ Pat.matchL e₂.pats vs = none

variable {sg ψ defs}

theorem Run.det (hno : NoOverlap defs) {j : Job} {w w' : V}
    (h : Run sg ψ defs j w) (h' : Run sg ψ defs j w') : w = w' := by
  induction h generalizing w' with
  | fvTag hx => cases h' with
    | fvTag _ => rfl
    | fvCall h0 _ => omega
  | fvCall h0 _ ih => cases h' with
    | fvTag hx => omega
    | fvCall _ hc => exact ih hc
  | bv => cases h'; rfl
  | app _ _ _ iht ihu iha => cases h' with
    | app ht hu ha => cases iht ht; cases ihu hu; exact iha ha
  | tt => cases h'; rfl
  | ff => cases h'; rfl
  | zero => cases h'; rfl
  | suc _ ih => cases h' with
    | suc h => rw [ih h]
  | nil => cases h'; rfl
  | cons _ _ iha ihb => cases h' with
    | cons ha hb => rw [iha ha, ihb hb]
  | pair _ _ iha ihb => cases h' with
    | pair ha hb => rw [iha ha, ihb hb]
  | con => cases h'; rfl
  | @hit f vs en bs w hen hf hm _ ih => cases h' with
    | @hit _ _ en' bs' _ hen' hf' hm' hr' =>
      by_cases he : en = en'
      · subst he; rw [hm] at hm'; cases hm'; exact ih hr'
      · rcases hno en hen en' hen' (by rw [hf, hf']) he vs with h | h
        · rw [hm] at h; cases h
        · rw [hm'] at h; cases h
    | miss hn => rw [hn en hen hf] at hm; cases hm
  | miss hn => cases h' with
    | hit hen hf hm _ => rw [hn _ hen hf] at hm; cases hm
    | miss _ => rfl
  | part hl => cases h' with
    | part _ => rfl
    | full hl' _ => omega
    | other hn => exact absurd (Or.inl ⟨_, _, rfl, by omega⟩) hn
  | full hl _ ih => cases h' with
    | part hl' => omega
    | full _ hc => exact ih hc
    | other hn => exact absurd (Or.inl ⟨_, _, rfl, by omega⟩) hn
  | const => cases h' with
    | const => rfl
    | other hn => exact absurd (Or.inr (Or.inl ⟨_, rfl⟩)) hn
  | ctor hd hl => cases h' with
    | ctor _ _ => rfl
    | other hn => exact absurd (Or.inr (Or.inr ⟨_, _, _, rfl, hd, hl⟩)) hn
  | other hn => cases h' with
    | part hl => exact absurd (Or.inl ⟨_, _, rfl, by omega⟩) hn
    | full hl _ => exact absurd (Or.inl ⟨_, _, rfl, by omega⟩) hn
    | const => exact absurd (Or.inr (Or.inl ⟨_, rfl⟩)) hn
    | ctor hd hl => exact absurd (Or.inr (Or.inr ⟨_, _, _, rfl, hd, hl⟩)) hn
    | other _ => rfl

/-! ## The model -/

variable (sg ψ defs) in
open Classical in
noncomputable def appR (v x : V) : V := if h : ∃ w, Run sg ψ defs (.ap v x) w then Classical.choose h else J

variable (sg ψ defs) in
open Classical in
noncomputable def callV (f : Nat) (vs : List V) : V :=
  if h : ∃ w, Run sg ψ defs (.call f vs) w then Classical.choose h else J

theorem appR_eq (hno : NoOverlap defs) {v x w : V} (h : Run sg ψ defs (.ap v x) w) :
    appR sg ψ defs v x = w := by
  unfold appR
  split
  · exact Run.det hno (Classical.choose_spec ‹_›) h
  · rename_i hn; exact absurd ⟨w, h⟩ hn

theorem callV_eq (hno : NoOverlap defs) {f : Nat} {vs : List V} {w : V}
    (h : Run sg ψ defs (.call f vs) w) : callV sg ψ defs f vs = w := by
  unfold callV
  split
  · exact Run.det hno (Classical.choose_spec ‹_›) h
  · rename_i hn; exact absurd ⟨w, h⟩ hn

theorem args_declared {sg : Sig} {d c : Nat} (h : 0 < (sg.args d c).length) : d < sg.length := by
  apply Classical.byContradiction
  intro hd
  simp [Sig.args, Sig.decl, List.getElem?_eq_none (Nat.le_of_not_lt hd)] at h

variable (sg ψ defs) in
noncomputable def Mdl (hno : NoOverlap defs) : Model where
  app := appR sg ψ defs
  tv := fun _ v => v ≠ J
  sig := sg
  app_con := by
    intro d c args x h
    exact appR_eq hno (.ctor (args_declared (sg := sg) (c := c) (by omega)) h)

variable (sg ψ defs) in
noncomputable def ρ0 (x : Nat) : V :=
  if 0 < ar ψ x then tag x [] else callV sg ψ defs x []

theorem run_eval (hno : NoOverlap defs) :
    ∀ (t : Tm) {e : Nat → V} {w : V}, Run sg ψ defs (.ev e t) w → t.eval (Mdl sg ψ defs hno) (ρ0 sg ψ defs) e = w
  | .fv x, e, w, h => by
    cases h with
    | fvTag hx => simp [Tm.eval, ρ0, hx]
    | fvCall h0 hc => simp only [Tm.eval, ρ0, h0, Nat.lt_irrefl, ite_false]; exact callV_eq hno hc
  | .bv i, e, w, h => by cases h; rfl
  | .app t u, e, w, h => by
    cases h with
    | app ht hu ha =>
      simp only [Tm.eval, run_eval hno t ht, run_eval hno u hu]
      exact appR_eq hno ha
  | .tt, e, w, h => by cases h; rfl
  | .ff, e, w, h => by cases h; rfl
  | .zero, e, w, h => by cases h; rfl
  | .suc t, e, w, h => by cases h with | suc ht => simp only [Tm.eval, run_eval hno t ht]
  | .nil, e, w, h => by cases h; rfl
  | .cons a b, e, w, h => by cases h with | cons ha hb => simp only [Tm.eval, run_eval hno a ha, run_eval hno b hb]
  | .pair a b, e, w, h => by cases h with | pair ha hb => simp only [Tm.eval, run_eval hno a ha, run_eval hno b hb]
  | .con d c, e, w, h => by cases h; rfl

theorem appR_J (hno : NoOverlap defs) (x : V) : appR sg ψ defs J x = J := by
  apply appR_eq hno
  apply Run.other
  rintro (⟨f, vs, h, _⟩ | ⟨w, h⟩ | ⟨d, c, args, h, _⟩) <;> cases h

theorem forall2_of_idx {α β : Type} {R : α → β → Prop} :
    ∀ (as : List α) (bs : List β), as.length = bs.length →
      (∀ i (h1 : i < as.length) (h2 : i < bs.length), R as[i] bs[i]) → Forall2 R as bs
  | [], [], _, _ => .nil
  | a :: as, b :: bs, hl, h => .cons (h 0 (by simp) (by simp))
      (forall2_of_idx as bs (by simpa using hl) (fun i h1 h2 => h (i + 1) (by simpa using h1) (by simpa using h2)))
  | [], _ :: _, hl, _ => by simp at hl
  | _ :: _, [], hl, _ => by simp at hl

theorem idx_of_forall2 {α β : Type} {R : α → β → Prop} {as : List α} {bs : List β} (h : Forall2 R as bs) :
    ∀ i (h1 : i < as.length) (h2 : i < bs.length), R as[i] bs[i] := by
  induction h with
  | nil => intro i h1; simp at h1
  | cons r _ ih =>
    intro i h1 h2
    cases i with
    | zero => exact r
    | succ j => exact ih j (by simpa using h1) (by simpa using h2)

theorem rt_has (hno : NoOverlap defs) (hwf : sg.WF) {τ : Ty} {v : V} (h : RT sg τ v) :
    (Mdl sg ψ defs hno).has τ v := by
  induction h with
  | bool => exact ⟨true, rfl⟩
  | nat => exact ⟨0, rfl⟩
  | list => exact ⟨[], rfl, by simp⟩
  | prop => exact ⟨true, rfl⟩
  | tvar => show V.b true ≠ J; simp [J]
  | pair _ _ iha ihb => exact ⟨_, _, rfl, iha, ihb⟩
  | arrow _ ih =>
    intro x _
    show (Mdl sg ψ defs hno).has _ (appR sg ψ defs _ x)
    rw [appR_eq hno .const]; exact ih
  | @data d c ps ws hc hl _ ih =>
    apply has_con (Mdl sg ψ defs hno) hwf ps ws hc
    exact forall2_of_idx _ _ hl.symm (fun i h1 h2 => ih i h2 h1)

theorem J_not_has (hno : NoOverlap defs) (hwf : sg.WF) :
    ∀ τ : Ty, Solid sg τ → ¬ (Mdl sg ψ defs hno).has τ J := by
  intro τ hs h
  induction τ with
  | bool => obtain ⟨x, hx⟩ := h; simp [J] at hx
  | nat => obtain ⟨x, hx⟩ := h; simp [J] at hx
  | prop => obtain ⟨x, hx⟩ := h; simp [J] at hx
  | list t _ => obtain ⟨xs, hx, _⟩ := h; cases xs <;> simp [J, ofList] at hx
  | pair a b _ _ => obtain ⟨x, y, hx, _⟩ := h; simp [J] at hx
  | tvar i => exact h rfl
  | arrow a b _ ihb =>
    obtain ⟨⟨v, hv⟩, hb⟩ := hs
    have := h v (rt_has hno hwf hv)
    exact ihb hb (by rwa [show (Mdl sg ψ defs hno).app J v = J from appR_J hno v] at this)
  | data d ps _ =>
    exact has_data_elim _ h (fun v => v ≠ J) (fun c args _ _ => by simp [J]) rfl
  | param i => simp [Model.has, hasWith] at h
  | tnil => simp [Model.has, hasWith] at h
  | tcons _ _ _ _ => simp [Model.has, hasWith] at h

theorem has_con_inv (M : Model) (hwf : M.sig.WF) {d : Nat} {ps : Ty} {v : V}
    (h : M.has (.data d ps) v) :
    ∃ c ws, v = .con d c ws ∧ c < (M.sig.decl d).ctors.length ∧
      Forall2 (fun a w => M.has (Arg.type d ps a) w) (M.sig.args d c) ws := by
  refine (has_data_elim M h (fun v => M.has (.data d ps) v ∧ ∃ c ws, v = .con d c ws ∧
    c < (M.sig.decl d).ctors.length ∧ Forall2 (fun a w => M.has (Arg.type d ps a) w) (M.sig.args d c) ws)
    ?_).2
  intro c args hc hargs
  have hF : Forall2 (fun a w => M.has (Arg.type d ps a) w) (M.sig.args d c) args := by
    refine forall2_imp (fun a w ha hw => ?_) hargs
    cases a with
    | self => exact hw.1
    | ty τ => rw [has_argType M d ps τ (hwf d _ (args_mem hc) τ ha)]; exact hw
  exact ⟨has_con M hwf ps args hc hF, c, args, rfl, hc, hF⟩

theorem forall2_snoc {α β : Type} {R : α → β → Prop} {as : List α} {bs : List β} {a : α} {b : β}
    (h : Forall2 R as bs) (r : R a b) : Forall2 R (as ++ [a]) (bs ++ [b]) :=
  forall2_append h (.cons r .nil)

/-- the value of a function name has its type, once its calls on values of the right types give
    values of the result type -/
theorem tag_has (hno : NoOverlap defs) (f : Nat)
    (hf : ∀ vs, Forall2 (fun t v => (Mdl sg ψ defs hno).has t v) (tyOf ψ f).args vs →
      ∃ w, Run sg ψ defs (.call f vs) w ∧ (Mdl sg ψ defs hno).has (tyOf ψ f).res w) :
    ∀ (rest pre : List Ty) (vs : List V), pre ++ rest = (tyOf ψ f).args →
      Forall2 (fun t v => (Mdl sg ψ defs hno).has t v) pre vs → 0 < rest.length →
      (Mdl sg ψ defs hno).has (arrows rest (tyOf ψ f).res) (tag f vs) := by
  intro rest
  induction rest with
  | nil => intro _ _ _ _ h; simp at h
  | cons a rest ih =>
    intro pre vs hpre hvs _ x hx
    have hl : vs.length + 1 + rest.length = ar ψ f := by
      rw [ar, ← hpre, ← forall2_length hvs]; simp; omega
    show (Mdl sg ψ defs hno).has _ (appR sg ψ defs _ x)
    cases rest with
    | nil =>
      obtain ⟨w, hr, hw⟩ := hf (vs ++ [x]) (by rw [← hpre]; exact forall2_snoc hvs hx)
      rw [appR_eq hno (.full (by simpa using hl) hr)]
      exact hw
    | cons b rest =>
      rw [appR_eq hno (.part (by simp at hl; omega))]
      exact ih (pre ++ [a]) (vs ++ [x]) (by simp [← hpre]) (forall2_snoc hvs hx) (by simp)

theorem has_tyOf_tag (hno : NoOverlap defs) (f : Nat) (hpos : 0 < ar ψ f)
    (hf : ∀ vs, Forall2 (fun t v => (Mdl sg ψ defs hno).has t v) (tyOf ψ f).args vs →
      ∃ w, Run sg ψ defs (.call f vs) w ∧ (Mdl sg ψ defs hno).has (tyOf ψ f).res w) :
    (Mdl sg ψ defs hno).has (tyOf ψ f) (tag f []) := by
  have := tag_has hno f hf (tyOf ψ f).args [] [] rfl .nil hpos
  rwa [arrows_args_res] at this

/-! ## Running spines -/

theorem run_spine_part {e : Nat → V} {f : Nat} :
    ∀ {as : List Tm} {vs : List V}, Forall2 (fun a v => Run sg ψ defs (.ev e a) v) as vs →
      ∀ (pre : List V) (h : Tm), Run sg ψ defs (.ev e h) (tag f pre) → pre.length + as.length < ar ψ f →
      Run sg ψ defs (.ev e (apps h as)) (tag f (pre ++ vs)) := by
  intro as vs hr
  induction hr with
  | nil => intro pre h hh _; simpa [apps] using hh
  | @cons a v as vs ra _ ih =>
    intro pre h hh hl
    have := ih (pre ++ [v]) (.app h a) (.app hh ra (.part (by simp at hl; omega))) (by simp at hl ⊢; omega)
    simpa [apps] using this

theorem run_spine_full {e : Nat → V} {f : Nat} {w : V} :
    ∀ {as : List Tm} {vs : List V}, Forall2 (fun a v => Run sg ψ defs (.ev e a) v) as vs →
      ∀ (pre : List V) (h : Tm), Run sg ψ defs (.ev e h) (tag f pre) → as ≠ [] →
      pre.length + as.length = ar ψ f → Run sg ψ defs (.call f (pre ++ vs)) w →
      Run sg ψ defs (.ev e (apps h as)) w := by
  intro as vs hr
  induction hr with
  | nil => intro _ _ _ h; exact absurd rfl h
  | @cons a v as vs ra rest ih =>
    intro pre h hh _ hl hc
    cases rest with
    | nil =>
      simp only [apps]
      exact .app hh ra (.full (by simpa using hl) (by simpa using hc))
    | cons ra' rest' =>
      simp only [apps]
      exact ih (pre ++ [v]) (.app h a) (.app hh ra (.part (by simp at hl ⊢; omega))) (by simp)
        (by simp at hl ⊢; omega) (by simpa using hc)

theorem run_con_spine {e : Nat → V} {d c : Nat} :
    ∀ {as : List Tm} {vs : List V}, Forall2 (fun a v => Run sg ψ defs (.ev e a) v) as vs →
      ∀ (pre : List V) (h : Tm), Run sg ψ defs (.ev e h) (.con d c pre) →
      pre.length + as.length ≤ (sg.args d c).length →
      Run sg ψ defs (.ev e (apps h as)) (.con d c (pre ++ vs)) := by
  intro as vs hr
  induction hr with
  | nil => intro pre h hh _; simpa [apps] using hh
  | @cons a v as vs ra _ ih =>
    intro pre h hh hl
    have hl' : pre.length < (sg.args d c).length := by simp at hl; omega
    have := ih (pre ++ [v]) (.app h a) (.app hh ra (.ctor (args_declared (sg := sg) (c := c) (by omega)) hl'))
      (by simp at hl ⊢; omega)
    simpa [apps] using this

/-! ## Matching -/

mutual
theorem Pat.match_keys : ∀ (p : Pat) (v : V) (bs : Binds), p.match v = some bs → bs.map Prod.fst = p.vars
  | .var i, v, bs, h => by simp [Pat.match] at h; subst h; simp [Pat.vars]
  | .zero, v, bs, h => by
    cases v <;> (try simp [Pat.match] at h)
    rename_i k; cases k <;> (try simp [Pat.match] at h); subst h; simp [Pat.vars]
  | .suc p, v, bs, h => by
    cases v <;> (try simp [Pat.match] at h)
    rename_i k; cases k <;> simp [Pat.match] at h
    simpa [Pat.vars] using Pat.match_keys p _ bs h
  | .nil, v, bs, h => by cases v <;> (try simp [Pat.match] at h); subst h; simp [Pat.vars]
  | .tt, v, bs, h => by
    cases v <;> (try simp [Pat.match] at h)
    rename_i x; cases x <;> (try simp [Pat.match] at h); subst h; simp [Pat.vars]
  | .ff, v, bs, h => by
    cases v <;> (try simp [Pat.match] at h)
    rename_i x; cases x <;> (try simp [Pat.match] at h); subst h; simp [Pat.vars]
  | .cons p q, v, bs, h => by
    cases v <;> (try simp [Pat.match] at h)
    rename_i a b
    cases hp : p.match a <;> cases hq : q.match b <;> simp [hp, hq] at h
    subst h; simp [Pat.vars, Pat.match_keys p a _ hp, Pat.match_keys q b _ hq]
  | .pair p q, v, bs, h => by
    cases v <;> (try simp [Pat.match] at h)
    rename_i a b
    cases hp : p.match a <;> cases hq : q.match b <;> simp [hp, hq] at h
    subst h; simp [Pat.vars, Pat.match_keys p a _ hp, Pat.match_keys q b _ hq]
  | .con d c ps, v, bs, h => by
    cases v <;> (try simp [Pat.match] at h)
    rename_i d' c' ws
    simp only [Pat.vars]
    exact Pat.matchL_keys ps ws bs h.2
theorem Pat.matchL_keys : ∀ (ps : List Pat) (vs : List V) (bs : Binds),
    Pat.matchL ps vs = some bs → bs.map Prod.fst = Pat.varsL ps
  | [], [], bs, h => by simp [Pat.matchL] at h; subst h; simp [Pat.varsL]
  | p :: ps, w :: ws, bs, h => by
    simp only [Pat.matchL] at h
    cases hp : p.match w <;> cases hq : Pat.matchL ps ws <;> simp [hp, hq] at h
    subst h; simp [Pat.varsL, Pat.match_keys p w _ hp, Pat.matchL_keys ps ws _ hq]
  | [], _ :: _, bs, h => by simp [Pat.matchL] at h
  | _ :: _, [], bs, h => by simp [Pat.matchL] at h
end

/-- the k-th pattern matches the k-th value, and what it binds is bound -/
theorem Pat.matchL_get : ∀ (ps : List Pat) (vs : List V) (bs : Binds), Pat.matchL ps vs = some bs →
    ∀ (k : Nat) (p : Pat), ps[k]? = some p → ∃ v b, vs[k]? = some v ∧ p.match v = some b ∧ ∀ iu ∈ b, iu ∈ bs
  | [], _, _, _, k, p, hk => by simp at hk
  | _ :: _, [], bs, h, _, _, _ => by simp [Pat.matchL] at h
  | p :: ps, w :: ws, bs, h, k, q, hk => by
    simp only [Pat.matchL] at h
    cases hp : p.match w <;> cases hq : Pat.matchL ps ws <;> simp [hp, hq] at h
    subst h
    cases k with
    | zero => simp at hk; subst hk; exact ⟨w, _, rfl, hp, fun iu h => List.mem_append_left _ h⟩
    | succ k =>
      obtain ⟨v, b, h1, h2, h3⟩ := Pat.matchL_get ps ws _ hq k q (by simpa using hk)
      exact ⟨v, b, by simpa using h1, h2, fun iu h => List.mem_append_right _ (h3 iu h)⟩

theorem Pat.toTmL_eq : ∀ ps : List Pat, Pat.toTmL ps = ps.map Pat.toTm
  | [] => rfl
  | p :: ps => by simp [Pat.toTmL, Pat.toTmL_eq ps]

theorem nil_of_keys {bs : Binds} (h : bs.map Prod.fst = []) : bs = [] := by
  cases bs <;> simp_all

/-! ## Typed patterns: their values match them, and what they bind has the variables' types -/

theorem pat_run (hno : NoOverlap defs) (hwf : sg.WF) {Δ : List Ty} {e : Nat → V}
    (he : ∀ i t, Δ[i]? = some t → (Mdl sg ψ defs hno).has t (e i)) {p : Pat} {τ : Ty}
    (hp : PT sg Δ p τ) :
    ∃ v, Run sg ψ defs (.ev e p.toTm) v ∧ (Mdl sg ψ defs hno).has τ v ∧
      ∃ bs, p.match v = some bs ∧ bs.map Prod.fst = p.vars ∧ ∀ iu ∈ bs, iu.2 = e iu.1 := by
  induction hp with
  | var h => exact ⟨_, .bv, he _ _ h, _, rfl, rfl, by simp⟩
  | zero => exact ⟨_, .zero, ⟨0, rfl⟩, [], rfl, rfl, by simp⟩
  | suc _ ih =>
    obtain ⟨v, hr, ⟨k, hk⟩, bs, hm, hkeys, hval⟩ := ih
    subst hk
    exact ⟨_, .suc hr, ⟨k + 1, rfl⟩, bs, hm, hkeys, hval⟩
  | nil => exact ⟨_, .nil, ⟨[], rfl, by simp⟩, [], rfl, rfl, by simp⟩
  | cons _ _ ihp ihq =>
    obtain ⟨x, hx, htx, bx, hmx, hkx, hvx⟩ := ihp
    obtain ⟨y, hy, ⟨ys, hys, hall⟩, by', hmy, hky, hvy⟩ := ihq
    refine ⟨_, .cons hx hy, ⟨x :: ys, by simp [ofList, hys], ?_⟩, bx ++ by', ?_, ?_, ?_⟩
    · intro w hw; rcases List.mem_cons.mp hw with h | h
      · subst h; exact htx
      · exact hall w h
    · simp [Pat.match, hmx, hmy]
    · simp [Pat.vars, hkx, hky]
    · intro iu hiu; rcases List.mem_append.mp hiu with h | h
      · exact hvx iu h
      · exact hvy iu h
  | tt => exact ⟨_, .tt, ⟨true, rfl⟩, [], rfl, rfl, by simp⟩
  | ff => exact ⟨_, .ff, ⟨false, rfl⟩, [], rfl, rfl, by simp⟩
  | pair _ _ ihp ihq =>
    obtain ⟨x, hx, htx, bx, hmx, hkx, hvx⟩ := ihp
    obtain ⟨y, hy, hty, by', hmy, hky, hvy⟩ := ihq
    refine ⟨_, .pair hx hy, ⟨x, y, rfl, htx, hty⟩, bx ++ by', ?_, ?_, ?_⟩
    · simp [Pat.match, hmx, hmy]
    · simp [Pat.vars, hkx, hky]
    · intro iu hiu; rcases List.mem_append.mp hiu with h | h
      · exact hvx iu h
      · exact hvy iu h
  | @con d c ps qs hc hl _ ih =>
    have hF : Forall2 (fun q a => ∃ v, Run sg ψ defs (.ev e q.toTm) v ∧
        (Mdl sg ψ defs hno).has (Arg.type d ps a) v ∧
        ∃ bs, q.match v = some bs ∧ bs.map Prod.fst = q.vars ∧ ∀ iu ∈ bs, iu.2 = e iu.1)
        qs (sg.args d c) :=
      forall2_of_idx _ _ hl (fun i h1 h2 => ih i h1 h2)
    have collect : ∀ {qs : List Pat} {as : List Arg}, Forall2 (fun q a => ∃ v, Run sg ψ defs (.ev e q.toTm) v ∧
        (Mdl sg ψ defs hno).has (Arg.type d ps a) v ∧
        ∃ bs, q.match v = some bs ∧ bs.map Prod.fst = q.vars ∧ ∀ iu ∈ bs, iu.2 = e iu.1) qs as →
        ∃ vs, Forall2 (fun q v => Run sg ψ defs (.ev e q) v) (qs.map Pat.toTm) vs ∧
          Forall2 (fun a v => (Mdl sg ψ defs hno).has (Arg.type d ps a) v) as vs ∧
          ∃ bs, Pat.matchL qs vs = some bs ∧ bs.map Prod.fst = Pat.varsL qs ∧ ∀ iu ∈ bs, iu.2 = e iu.1 := by
      intro qs as h
      induction h with
      | nil => exact ⟨[], .nil, .nil, [], rfl, rfl, by simp⟩
      | cons r _ ih =>
        obtain ⟨v, hr, ht, b, hm, hk, hv⟩ := r
        obtain ⟨vs, hrs, hts, bs, hms, hks, hvs⟩ := ih
        refine ⟨v :: vs, .cons hr hrs, .cons ht hts, b ++ bs, ?_, ?_, ?_⟩
        · simp [Pat.matchL, hm, hms]
        · simp [Pat.varsL, hk, hks]
        · intro iu hiu; rcases List.mem_append.mp hiu with h | h
          · exact hv iu h
          · exact hvs iu h
    obtain ⟨vs, hrs, hts, bs, hms, hks, hvs⟩ := collect hF
    refine ⟨.con d c vs, ?_, has_con (Mdl sg ψ defs hno) hwf ps vs hc hts, bs, ?_, by simpa [Pat.vars] using hks, hvs⟩
    · have := run_con_spine hrs [] (.con d c) .con (by simp [hl])
      simpa [Pat.toTm, Pat.toTmL_eq] using this
    · simp [Pat.match, hms]

/-- a pattern that matches v has the value v, where its variables have the values they are bound to; and
    the values of its smaller parts are smaller than v -/
theorem match_run {Δ : List Ty} {e : Nat → V} {p : Pat} {τ : Ty} (hp : PT sg Δ p τ) :
    ∀ {v : V} {bs : Binds}, p.match v = some bs → (∀ iu ∈ bs, iu.2 = e iu.1) →
      Run sg ψ defs (.ev e p.toTm) v ∧ ∀ q ∈ p.sub, ∃ w, Run sg ψ defs (.ev e q.toTm) w ∧ sizeOf w < sizeOf v := by
  induction hp with
  | @var i _ h =>
    intro v bs hm he
    simp [Pat.match] at hm; subst hm
    have : v = e i := he (i, v) (by simp)
    subst this; exact ⟨.bv, by simp [Pat.sub]⟩
  | zero | nil | tt | ff =>
    intro v bs hm _
    refine ⟨?_, by simp [Pat.sub]⟩
    unfold Pat.match at hm; split at hm <;> simp_all <;> constructor
  | suc _ ih =>
    intro v bs hm he
    cases v <;> (try simp [Pat.match] at hm)
    rename_i k; cases k <;> simp [Pat.match] at hm
    obtain ⟨hr, hs⟩ := ih hm he
    refine ⟨.suc hr, fun q hq => ?_⟩
    simp only [Pat.sub, List.mem_cons] at hq
    rcases hq with rfl | hq
    · exact ⟨_, hr, by simp⟩
    · obtain ⟨w, h1, h2⟩ := hs q hq; exact ⟨w, h1, by simp at h2 ⊢; omega⟩
  | @cons p q _ _ _ ihp ihq | @pair p q _ _ _ _ ihp ihq =>
    intro v bs hm he
    cases v <;> (try simp [Pat.match] at hm)
    rename_i a b
    cases hp : p.match a <;> cases hq : q.match b <;> simp [hp, hq] at hm
    subst hm
    obtain ⟨hr, hs⟩ := ihp hp (fun iu h => he iu (List.mem_append_left _ h))
    obtain ⟨hr', hs'⟩ := ihq hq (fun iu h => he iu (List.mem_append_right _ h))
    refine ⟨by constructor <;> assumption, fun q hq => ?_⟩
    simp only [Pat.sub, List.mem_cons, List.mem_append] at hq
    rcases hq with rfl | rfl | hq | hq
    · exact ⟨_, hr, by simp; omega⟩
    · exact ⟨_, hr', by simp; omega⟩
    · obtain ⟨w, h1, h2⟩ := hs q hq; exact ⟨w, h1, by simp; omega⟩
    · obtain ⟨w, h1, h2⟩ := hs' q hq; exact ⟨w, h1, by simp; omega⟩
  | @con d c ps qs hc hl _ ih =>
    intro v bs hm he
    cases v <;> (try simp [Pat.match] at hm)
    rename_i d' c' ws
    obtain ⟨⟨rfl, rfl⟩, hm⟩ := hm
    have go : ∀ {qs : List Pat} {ws : List V} {bs : Binds},
        (∀ q ∈ qs, ∀ {v : V} {bs : Binds}, q.match v = some bs → (∀ iu ∈ bs, iu.2 = e iu.1) →
          Run sg ψ defs (.ev e q.toTm) v ∧ ∀ q' ∈ q.sub, ∃ w, Run sg ψ defs (.ev e q'.toTm) w ∧ sizeOf w < sizeOf v) →
        Pat.matchL qs ws = some bs → (∀ iu ∈ bs, iu.2 = e iu.1) →
        Forall2 (fun a v => Run sg ψ defs (.ev e a) v) (qs.map Pat.toTm) ws ∧
          ∀ q' ∈ qs ++ Pat.subL qs, ∃ w, Run sg ψ defs (.ev e q'.toTm) w ∧ ∃ v ∈ ws, sizeOf w ≤ sizeOf v := by
      intro qs
      induction qs with
      | nil => intro ws bs _ hm _; cases ws <;> simp [Pat.matchL] at hm; exact ⟨.nil, by simp [Pat.subL]⟩
      | cons q qs ih =>
        intro ws bs hq hm he
        cases ws with
        | nil => simp [Pat.matchL] at hm
        | cons w ws =>
          simp only [Pat.matchL] at hm
          cases h1 : q.match w <;> cases h2 : Pat.matchL qs ws <;> simp [h1, h2] at hm
          subst hm
          obtain ⟨hr, hs⟩ := hq q (List.mem_cons_self ..) h1 (fun iu h => he iu (List.mem_append_left _ h))
          obtain ⟨hr', hs'⟩ := ih (fun q h => hq q (List.mem_cons_of_mem _ h)) h2 (fun iu h => he iu (List.mem_append_right _ h))
          refine ⟨.cons hr hr', fun q' h => ?_⟩
          simp only [Pat.subL, List.cons_append, List.mem_cons, List.mem_append] at h
          have tl : q' ∈ qs ++ Pat.subL qs → ∃ w', Run sg ψ defs (.ev e q'.toTm) w' ∧ ∃ v ∈ w :: ws, sizeOf w' ≤ sizeOf v :=
            fun h => by obtain ⟨x, h1, v, h2, h3⟩ := hs' q' h; exact ⟨x, h1, v, List.mem_cons_of_mem _ h2, h3⟩
          rcases h with rfl | h | h | h
          · exact ⟨w, hr, w, List.mem_cons_self .., Nat.le_refl _⟩
          · exact tl (List.mem_append_left _ h)
          · obtain ⟨x, h1, h2⟩ := hs q' h; exact ⟨x, h1, w, List.mem_cons_self .., Nat.le_of_lt h2⟩
          · exact tl (List.mem_append_right _ h)
    obtain ⟨hr, hs⟩ := go (fun q hq => by
      obtain ⟨i, hi, rfl⟩ := List.getElem_of_mem hq; exact ih i hi (by omega)) hm he
    constructor
    · have := run_con_spine hr [] (.con d c) .con (by simp [hl])
      simpa [Pat.toTm, Pat.toTmL_eq] using this
    · intro q hq
      obtain ⟨w, h1, v, h2, h3⟩ := hs q (by simpa [Pat.sub] using hq)
      have := List.sizeOf_lt_of_mem h2
      exact ⟨w, h1, by simp; omega⟩

theorem match_typed (hno : NoOverlap defs) (hwf : sg.WF) {Δ : List Ty} {p : Pat} {τ : Ty}
    (hp : PT sg Δ p τ) : ∀ {v : V} {bs : Binds}, (Mdl sg ψ defs hno).has τ v → p.match v = some bs →
      ∀ iu ∈ bs, ∃ t, Δ[iu.1]? = some t ∧ (Mdl sg ψ defs hno).has t iu.2 := by
  induction hp with
  | var h =>
    intro v bs hv hm iu hiu
    simp [Pat.match] at hm; subst hm; simp at hiu; subst hiu; exact ⟨_, h, hv⟩
  | zero => intro v bs _ hm; rw [nil_of_keys (Pat.match_keys _ _ _ hm)]; simp
  | nil => intro v bs _ hm; rw [nil_of_keys (Pat.match_keys _ _ _ hm)]; simp
  | tt => intro v bs _ hm; rw [nil_of_keys (Pat.match_keys _ _ _ hm)]; simp
  | ff => intro v bs _ hm; rw [nil_of_keys (Pat.match_keys _ _ _ hm)]; simp
  | suc _ ih =>
    intro v bs hv hm
    obtain ⟨k, hk⟩ := hv; subst hk
    cases k with
    | zero => simp [Pat.match] at hm
    | succ k => exact ih ⟨k, rfl⟩ (by simpa [Pat.match] using hm)
  | @cons p q τ _ _ ihp ihq =>
    intro v bs hv hm
    obtain ⟨xs, hxs, hall⟩ := hv; subst hxs
    cases xs with
    | nil => simp [ofList, Pat.match] at hm
    | cons x xs =>
      simp only [ofList, Pat.match] at hm
      cases hp : p.match x <;> cases hq : q.match (ofList xs) <;> simp [hp, hq] at hm
      subst hm
      intro iu hiu; rcases List.mem_append.mp hiu with h | h
      · exact ihp (hall x (List.mem_cons_self ..)) hp iu h
      · exact ihq ⟨xs, rfl, fun w hw => hall w (List.mem_cons_of_mem _ hw)⟩ hq iu h
  | @pair p q _ _ _ _ ihp ihq =>
    intro v bs hv hm
    obtain ⟨x, y, hxy, hx, hy⟩ := hv; subst hxy
    simp only [Pat.match] at hm
    cases hp : p.match x <;> cases hq : q.match y <;> simp [hp, hq] at hm
    subst hm
    intro iu hiu; rcases List.mem_append.mp hiu with h | h
    · exact ihp hx hp iu h
    · exact ihq hy hq iu h
  | @con d c ps qs hc hl _ ih =>
    intro v bs hv hm
    obtain ⟨c', ws, hv', _, hws⟩ := has_con_inv (Mdl sg ψ defs hno) hwf hv
    subst hv'
    simp [Pat.match] at hm
    obtain ⟨hcc, hm⟩ := hm
    subst hcc
    have hF : Forall2 (fun q a => ∀ {v : V} {bs : Binds}, (Mdl sg ψ defs hno).has (Arg.type d ps a) v →
        q.match v = some bs → ∀ iu ∈ bs, ∃ t, Δ[iu.1]? = some t ∧ (Mdl sg ψ defs hno).has t iu.2)
        qs (sg.args d c) :=
      forall2_of_idx _ _ hl (fun i h1 h2 => ih i h1 h2)
    have go : ∀ {qs : List Pat} {as : List Arg} {ws : List V} {bs : Binds},
        Forall2 (fun q a => ∀ {v : V} {bs : Binds}, (Mdl sg ψ defs hno).has (Arg.type d ps a) v →
          q.match v = some bs → ∀ iu ∈ bs, ∃ t, Δ[iu.1]? = some t ∧ (Mdl sg ψ defs hno).has t iu.2) qs as →
        Forall2 (fun a w => (Mdl sg ψ defs hno).has (Arg.type d ps a) w) as ws →
        Pat.matchL qs ws = some bs → ∀ iu ∈ bs, ∃ t, Δ[iu.1]? = some t ∧ (Mdl sg ψ defs hno).has t iu.2 := by
      intro qs as ws bs h
      induction h generalizing ws bs with
      | nil => intro hw hm; cases hw; simp [Pat.matchL] at hm; subst hm; simp
      | @cons q a qs as r _ ih =>
        intro hw hm
        cases hw with
        | @cons _ w _ ws hw hws =>
          simp only [Pat.matchL] at hm
          cases hq : q.match w <;> cases hqs : Pat.matchL qs ws <;> simp [hq, hqs] at hm
          subst hm
          intro iu hiu; rcases List.mem_append.mp hiu with h | h
          · exact r hw hq iu h
          · exact ih hws hqs iu h
    exact go hF hws hm

/-! ## Typing of right sides -/

theorem tt_apps {Δ : List Ty} : ∀ (as : List Tm) (h : Tm) (τ : Ty), TT sg ψ Δ (apps h as) τ →
    ∃ ts, TT sg ψ Δ h (arrows ts τ) ∧ Forall2 (fun a t => TT sg ψ Δ a t) as ts
  | [], h, τ, ht => ⟨[], ht, .nil⟩
  | u :: us, h, τ, ht => by
    obtain ⟨ts, hu, hus⟩ := tt_apps us (.app h u) τ ht
    cases hu with
    | app hh hu' _ => exact ⟨_ :: ts, hh, .cons hu' hus⟩

theorem tt_lc {Δ : List Ty} {t : Tm} {τ : Ty} (h : TT sg ψ Δ t τ) : t.lc Δ.length := by
  induction h with
  | bv h => exact (List.getElem?_eq_some_iff.mp h).1
  | app _ _ _ iht ihu => exact ⟨iht, ihu⟩
  | suc _ ih => exact ih
  | cons _ _ iha ihb => exact ⟨iha, ihb⟩
  | pair _ _ iha ihb => exact ⟨iha, ihb⟩
  | _ => simp [Tm.lc]

theorem fvs_apps : ∀ (as : List Tm) (h : Tm) (g : Nat), (g ∈ h.fvs ∨ ∃ a ∈ as, g ∈ a.fvs) →
    g ∈ (apps h as).fvs
  | [], h, g, hg => by simpa [apps] using hg
  | u :: us, h, g, hg => by
    apply fvs_apps us (.app h u) g
    rcases hg with hg | ⟨a, ha, hg⟩
    · exact Or.inl (by simp [Tm.fvs, hg])
    · rcases List.mem_cons.mp ha with ha | ha
      · subst ha; exact Or.inl (by simp [Tm.fvs, hg])
      · exact Or.inr ⟨a, ha, hg⟩

theorem res_of_args_nil {τ : Ty} (h : τ.args = []) : τ.res = τ := by
  cases τ <;> simp_all [Ty.args, Ty.res]

theorem tyOf_some {x : Nat} {τ : Ty} (h : lookup ψ x = some τ) : tyOf ψ x = τ := by
  simp [tyOf, h]

/-! ## Calls terminate on values of the right types -/

variable (sg ψ defs) in
def CallOK (hno : NoOverlap defs) (f : Nat) : Prop :=
  ∀ vs, Forall2 (fun t v => (Mdl sg ψ defs hno).has t v) (tyOf ψ f).args vs →
    ∃ w, Run sg ψ defs (.call f vs) w ∧ (Mdl sg ψ defs hno).has (tyOf ψ f).res w

theorem evT (hno : NoOverlap defs) (hwf : sg.WF) (rank : Nat → Nat) {f k : Nat} {S : Tm → Prop}
    {Δ : List Ty} {e : Nat → V}
    (he : ∀ i t, Δ[i]? = some t → (Mdl sg ψ defs hno).has t (e i))
    (hlow : ∀ g, g ≠ f → rank g < rank f → CallOK sg ψ defs hno g)
    (hself : ∀ vs, Forall2 (fun t v => (Mdl sg ψ defs hno).has t v) (tyOf ψ f).args vs →
      (∃ t, S t ∧ Run sg ψ defs (.ev e t) (vs.getD k J)) →
      ∃ w, Run sg ψ defs (.call f vs) w ∧ (Mdl sg ψ defs hno).has (tyOf ψ f).res w) :
    ∀ {t : Tm}, Good f (ar ψ f) k S t → ∀ {τ : Ty}, TT sg ψ Δ t τ →
      (∀ g ∈ t.fvs, g ≠ f → rank g < rank f) →
      ∃ w, Run sg ψ defs (.ev e t) w ∧ (Mdl sg ψ defs hno).has τ w := by
  intro t hg
  induction hg with
  | @fv x hx =>
    intro τ ht hr
    cases ht with
    | fv hl =>
      have hok := hlow x hx (hr x (by simp [Tm.fvs]) hx)
      by_cases h0 : 0 < ar ψ x
      · refine ⟨_, .fvTag h0, ?_⟩
        have := has_tyOf_tag hno x h0 hok
        rwa [tyOf_some hl] at this
      · have hnil : (tyOf ψ x).args = [] := by
          simp only [ar] at h0; exact List.eq_nil_of_length_eq_zero (by omega)
        obtain ⟨w, hrun, hw⟩ := hok [] (by rw [hnil]; exact .nil)
        refine ⟨w, .fvCall (by omega) hrun, ?_⟩
        rwa [res_of_args_nil hnil, tyOf_some hl] at hw
  | bv => intro τ ht _; cases ht with | bv h => exact ⟨_, .bv, he _ _ h⟩
  | tt => intro τ ht _; cases ht; exact ⟨_, .tt, ⟨true, rfl⟩⟩
  | ff => intro τ ht _; cases ht; exact ⟨_, .ff, ⟨false, rfl⟩⟩
  | zero => intro τ ht _; cases ht; exact ⟨_, .zero, ⟨0, rfl⟩⟩
  | nil => intro τ ht _; cases ht; exact ⟨_, .nil, ⟨[], rfl, by simp⟩⟩
  | con => intro τ ht _; cases ht with | con hc => exact ⟨_, .con, has_ctorTy (Mdl sg ψ defs hno) hwf _ hc⟩
  | suc _ ih =>
    intro τ ht hr
    cases ht with
    | suc ht =>
      obtain ⟨v, hv, ⟨k, hk⟩⟩ := ih ht (fun g hg => hr g (by simpa [Tm.fvs] using hg))
      subst hk
      exact ⟨_, .suc hv, ⟨k + 1, rfl⟩⟩
  | cons _ _ iha ihb =>
    intro τ ht hr
    cases ht with
    | cons ha hb =>
      obtain ⟨x, hx, htx⟩ := iha ha (fun g hg => hr g (by simp [Tm.fvs, hg]))
      obtain ⟨y, hy, ⟨ys, hys, hall⟩⟩ := ihb hb (fun g hg => hr g (by simp [Tm.fvs, hg]))
      refine ⟨_, .cons hx hy, x :: ys, by simp [ofList, hys], ?_⟩
      intro w hw; rcases List.mem_cons.mp hw with h | h
      · subst h; exact htx
      · exact hall w h
  | pair _ _ iha ihb =>
    intro τ ht hr
    cases ht with
    | pair ha hb =>
      obtain ⟨x, hx, htx⟩ := iha ha (fun g hg => hr g (by simp [Tm.fvs, hg]))
      obtain ⟨y, hy, hty⟩ := ihb hb (fun g hg => hr g (by simp [Tm.fvs, hg]))
      exact ⟨_, .pair hx hy, _, _, rfl, htx, hty⟩
  | app _ _ _ iht ihu =>
    intro τ ht hr
    cases ht with
    | app htt htu hs =>
      obtain ⟨vt, hvt, htv⟩ := iht htt (fun g hg => hr g (by simp [Tm.fvs, hg]))
      obtain ⟨vu, hvu, huv⟩ := ihu htu (fun g hg => hr g (by simp [Tm.fvs, hg]))
      have hres : (Mdl sg ψ defs hno).has τ (appR sg ψ defs vt vu) := htv vu huv
      by_cases hex : ∃ w, Run sg ψ defs (.ap vt vu) w
      · obtain ⟨w, hw⟩ := hex
        rw [appR_eq hno hw] at hres
        exact ⟨w, .app hvt hvu hw, hres⟩
      · have : appR sg ψ defs vt vu = J := by unfold appR; simp [hex]
        rw [this] at hres
        exact absurd hres (J_not_has hno hwf τ hs)
  | @call as hlen _ hk ih =>
    intro τ ht hr
    obtain ⟨ts, hf, hts⟩ := tt_apps as (.fv f) τ ht
    cases hf with
    | fv hl =>
      have hlen' : ts.length = (tyOf ψ f).args.length := by
        rw [← forall2_length hts, hlen, ar]
      rw [tyOf_some hl] at hlen'
      obtain ⟨hts', hτ⟩ := arrows_full ts τ _ rfl hlen'
      have collect : ∀ {as : List Tm} {ts : List Ty}, Forall2 (fun a t => TT sg ψ Δ a t) as ts →
          (∀ a ∈ as, ∀ {τ : Ty}, TT sg ψ Δ a τ → (∀ g ∈ a.fvs, g ≠ f → rank g < rank f) →
            ∃ w, Run sg ψ defs (.ev e a) w ∧ (Mdl sg ψ defs hno).has τ w) →
          (∀ a ∈ as, ∀ g ∈ a.fvs, g ≠ f → rank g < rank f) →
          ∃ vs, Forall2 (fun a v => Run sg ψ defs (.ev e a) v) as vs ∧
            Forall2 (fun t v => (Mdl sg ψ defs hno).has t v) ts vs := by
        intro as ts h
        induction h with
        | nil => intro _ _; exact ⟨[], .nil, .nil⟩
        | @cons a t as ts r _ ih' =>
          intro hih hra
          obtain ⟨v, hv, htv⟩ := hih a (List.mem_cons_self ..) r (hra a (List.mem_cons_self ..))
          obtain ⟨vs, hvs, htvs⟩ := ih' (fun b hb => hih b (List.mem_cons_of_mem _ hb))
            (fun b hb => hra b (List.mem_cons_of_mem _ hb))
          exact ⟨v :: vs, .cons hv hvs, .cons htv htvs⟩
      obtain ⟨vs, hvs, htvs⟩ := collect hts (fun a ha => ih a ha)
        (fun a ha g hg => hr g (fvs_apps as (.fv f) g (Or.inr ⟨a, ha, hg⟩)))
      obtain ⟨t, hkx, hSt⟩ := hk
      have hkl : k < as.length := (List.getElem?_eq_some_iff.mp hkx).1
      have hvk : Run sg ψ defs (.ev e t) (vs.getD k J) := by
        have hl' := forall2_length hvs
        have hr' := idx_of_forall2 hvs k hkl (by omega)
        rw [(List.getElem?_eq_some_iff.mp hkx).2] at hr'
        simpa [List.getD, List.getElem?_eq_getElem (show k < vs.length by omega)] using hr'
      obtain ⟨w, hw, htw⟩ := hself vs (by rw [tyOf_some hl, ← hts']; exact htvs)
        ⟨t, hSt, hvk⟩
      have hpos : 0 < ar ψ f := by rw [← hlen]; omega
      refine ⟨w, run_spine_full hvs [] (.fv f) (.fvTag hpos) (by intro h; simp [h] at hkl)
        (by simp [hlen]) (by simpa using hw), ?_⟩
      rwa [hτ, ← tyOf_some hl]

/-! ## The conditions the checker enforces -/

variable (sg ψ) in
/-- an equation  ∀ x̄ . f p₁ ... pₙ = r  that passes the checks: f is declared with n arguments, the
    patterns and r are typed, the patterns are linear and bind every variable, every call of f in r
    has all n arguments with the (kf f)-th a smaller part of the (kf f)-th pattern, and
    every other name in r has a smaller rank -/
def EntryOK (rank kf : Nat → Nat) (en : Entry) : Prop :=
  ∃ τ, lookup ψ en.f = some τ ∧ en.pats.length = τ.args.length ∧
    (∀ i (h1 : i < en.pats.length) (h2 : i < τ.args.length), PT sg en.vars en.pats[i] τ.args[i]) ∧
    TT sg ψ en.vars en.rhs τ.res ∧
    (Pat.varsL en.pats).Nodup ∧ (∀ i, i < en.vars.length → i ∈ Pat.varsL en.pats) ∧
    Good en.f τ.args.length (kf en.f) (Smaller en.pats (kf en.f)) en.rhs ∧
    (∀ g ∈ en.rhs.fvs, g ≠ en.f → rank g < rank en.f)

variable (sg ψ defs) in
structure Checked (rank kf : Nat → Nat) : Prop where
  wf : sg.WF
  inh : ∀ x τ, lookup ψ x = some τ → Inh sg τ.res
  noOverlap : NoOverlap defs
  entries : ∀ en ∈ defs, EntryOK sg ψ rank kf en

theorem lookup_of_key : ∀ (bs : Binds) (i : Nat), i ∈ bs.map Prod.fst → ∃ u, bs.lookup i = some u ∧ (i, u) ∈ bs
  | [], i, h => by simp at h
  | (j, u) :: bs, i, h => by
    by_cases hij : i = j
    · subst hij; exact ⟨u, by simp [List.lookup], by simp⟩
    · have hi : i ∈ bs.map Prod.fst := by
        simp at h ⊢
        rcases h with h | ⟨b, h⟩
        · exact absurd h hij
        · exact ⟨b, h⟩
      obtain ⟨w, h1, h2⟩ := lookup_of_key bs i hi
      have hb : (i == j) = false := by simp [hij]
      exact ⟨w, by simp only [List.lookup, hb, h1], List.mem_cons_of_mem _ h2⟩

theorem envOf_key {bs : Binds} {i : Nat} (h : i ∈ bs.map Prod.fst) : ∃ u, envOf bs i = u ∧ (i, u) ∈ bs := by
  obtain ⟨u, h1, h2⟩ := lookup_of_key bs i h
  exact ⟨u, by simp [envOf, h1], h2⟩

theorem envOf_mem : ∀ {bs : Binds}, (bs.map Prod.fst).Nodup → ∀ {iu}, iu ∈ bs → envOf bs iu.1 = iu.2
  | (j, u) :: bs, hnd, iu, h => by
    simp only [List.map_cons, List.nodup_cons] at hnd
    rcases List.mem_cons.mp h with rfl | hm
    · simp [envOf, List.lookup]
    · have hne : (iu.1 == j) = false := by
        simp only [beq_eq_false_iff_ne]; rintro rfl; exact hnd.1 (List.mem_map_of_mem hm)
      have := envOf_mem hnd.2 hm
      simpa [envOf, List.lookup, hne] using this

theorem dv_rt {τ : Ty} (h : Inh sg τ) : RT sg τ (dv sg τ) := by
  unfold dv; simp only [h, dite_true]; exact Classical.choose_spec h

theorem matchL_typed (hno : NoOverlap defs) (hwf : sg.WF) {Δ : List Ty} :
    ∀ {ps : List Pat} {ts : List Ty} {vs : List V} {bs : Binds},
    Forall2 (fun p t => PT sg Δ p t) ps ts → Forall2 (fun t v => (Mdl sg ψ defs hno).has t v) ts vs →
    Pat.matchL ps vs = some bs → ∀ iu ∈ bs, ∃ t, Δ[iu.1]? = some t ∧ (Mdl sg ψ defs hno).has t iu.2 := by
  intro ps ts vs bs h
  induction h generalizing vs bs with
  | nil => intro hv hm; cases hv; simp [Pat.matchL] at hm; subst hm; simp
  | @cons p t ps ts r _ ih =>
    intro hv hm
    cases hv with
    | @cons _ v _ vs hv hvs =>
      simp only [Pat.matchL] at hm
      cases hp : p.match v <;> cases hq : Pat.matchL ps vs <;> simp [hp, hq] at hm
      subst hm
      intro iu hiu; rcases List.mem_append.mp hiu with h | h
      · exact match_typed hno hwf r hv hp iu h
      · exact ih hvs hq iu h

theorem callOK_all {rank kf : Nat → Nat} (hc : Checked sg ψ defs rank kf) :
    ∀ f, CallOK sg ψ defs hc.noOverlap f := by
  have hno := hc.noOverlap
  have hwf := hc.wf
  have main : ∀ r f, rank f = r → CallOK sg ψ defs hno f := by
    intro r
    induction r using Nat.strongRecOn with
    | ind r ihr =>
      intro f hf
      have hlow : ∀ g, g ≠ f → rank g < rank f → CallOK sg ψ defs hno g :=
        fun g _ hg => ihr (rank g) (by omega) g rfl
      have hB : ∀ B vs, Forall2 (fun t v => (Mdl sg ψ defs hno).has t v) (tyOf ψ f).args vs →
          sizeOf (vs.getD (kf f) J) < B →
          ∃ w, Run sg ψ defs (.call f vs) w ∧ (Mdl sg ψ defs hno).has (tyOf ψ f).res w := by
        intro B
        induction B with
        | zero => intro _ _ h; omega
        | succ B ihB =>
          intro vs hvs hsize
          by_cases hm : ∃ en ∈ defs, en.f = f ∧ ∃ bs, Pat.matchL en.pats vs = some bs
          · obtain ⟨en, hen, hef, bs, hmb⟩ := hm
            obtain ⟨τ, hl, hlen, hpt, htt, hnd, hall, hgood, hrank⟩ := hc.entries en hen
            subst hef
            have hty := tyOf_some hl
            have hpts : Forall2 (fun p t => PT sg en.vars p t) en.pats τ.args :=
              forall2_of_idx _ _ hlen hpt
            have hbt := matchL_typed hno hwf hpts (by rw [← hty]; exact hvs) hmb
            have hkeys := Pat.matchL_keys _ _ _ hmb
            have he : ∀ i t, en.vars[i]? = some t → (Mdl sg ψ defs hno).has t (envOf bs i) := by
              intro i t hi
              have hk : i ∈ bs.map Prod.fst := by
                rw [hkeys]; exact hall i (List.getElem?_eq_some_iff.mp hi).1
              obtain ⟨u, hu, hmem⟩ := envOf_key hk
              obtain ⟨t', ht', hu'⟩ := hbt _ hmem
              rw [hi] at ht'; cases ht'; rw [hu]; exact hu'
            have hS : ∀ t, Smaller en.pats (kf en.f) t → ∀ w, Run sg ψ defs (.ev (envOf bs) t) w → sizeOf w < B := by
              intro t ⟨p, hp, q, hq, ht⟩ w hw
              subst ht
              have hkl := (List.getElem?_eq_some_iff.mp hp).1
              obtain ⟨v, b, hv, hpm, hb⟩ := Pat.matchL_get _ _ _ hmb _ _ hp
              have hpt' : PT sg en.vars p (τ.args[kf en.f]'(by omega)) := by
                have := hpt (kf en.f) hkl (by omega)
                rwa [(List.getElem?_eq_some_iff.mp hp).2] at this
              obtain ⟨w', hw', hlt⟩ := (match_run hpt' hpm
                (fun iu hiu => (envOf_mem (hkeys ▸ hnd) (hb iu hiu)).symm)).2 q hq
              have hgd : vs.getD (kf en.f) J = v := by simp [List.getD, hv]
              rw [Run.det hno hw hw']; rw [hgd] at hsize; omega
            have hgood' : Good en.f (ar ψ en.f) (kf en.f) (Smaller en.pats (kf en.f)) en.rhs := by
              rw [ar, hty]; exact hgood
            obtain ⟨w, hw, htw⟩ := evT hno hwf rank he hlow
              (fun vs h ⟨t, ht, hr⟩ => ihB vs h (hS t ht _ hr)) hgood' htt hrank
            exact ⟨w, .hit hen rfl hmb hw, by rw [hty]; exact htw⟩
          · have hmiss : ∀ en ∈ defs, en.f = f → Pat.matchL en.pats vs = none := by
              intro en hen hef
              cases h : Pat.matchL en.pats vs with
              | none => rfl
              | some bs => exact absurd ⟨en, hen, hef, bs, h⟩ hm
            refine ⟨_, .miss hmiss, rt_has hno hwf (dv_rt ?_)⟩
            cases h : lookup ψ f with
            | none => simp [tyOf, h, Ty.res]; exact ⟨_, .bool⟩
            | some τ => rw [tyOf_some h]; exact hc.inh f τ h
      exact fun vs hvs => hB _ vs hvs (Nat.lt_succ_self _)
  exact fun f => main _ f rfl

/-! ## The model makes the definitions true -/

theorem allsF_intro (M : Model) (ρ : Nat → V) (v ep : Nat → Prop) :
    ∀ (ts : List Ty) (a : F) (e : Nat → V),
      (∀ xs, Forall2 (fun t x => M.has t x) ts xs → a.eval M ρ (xs.foldr scons e) v ep) →
      (allsF ts a).eval M ρ e v ep
  | [], a, e, h => h [] .nil
  | t :: ts, a, e, h => by
    apply allsF_intro M ρ v ep ts (.all t a) e
    intro xs hxs x hx
    exact h (x :: xs) (.cons hx hxs)

theorem foldr_scons_get (e : Nat → V) : ∀ (xs : List V) (i : Nat) (h : i < xs.length),
    xs.foldr scons e i = xs[i]
  | x :: xs, 0, _ => rfl
  | x :: xs, i + 1, h => by simp [List.foldr, scons, foldr_scons_get e xs i (by simpa using h)]

theorem patL_run (hno : NoOverlap defs) (hwf : sg.WF) {Δ : List Ty} {e : Nat → V}
    (he : ∀ i t, Δ[i]? = some t → (Mdl sg ψ defs hno).has t (e i)) :
    ∀ {ps : List Pat} {ts : List Ty}, Forall2 (fun p t => PT sg Δ p t) ps ts →
      ∃ vs, Forall2 (fun a v => Run sg ψ defs (.ev e a) v) (Pat.toTmL ps) vs ∧
        Forall2 (fun t v => (Mdl sg ψ defs hno).has t v) ts vs ∧
        ∃ bs, Pat.matchL ps vs = some bs ∧ bs.map Prod.fst = Pat.varsL ps ∧ ∀ iu ∈ bs, iu.2 = e iu.1 := by
  intro ps ts h
  induction h with
  | nil => exact ⟨[], .nil, .nil, [], rfl, rfl, by simp⟩
  | cons r _ ih =>
    obtain ⟨v, hr, ht, b, hm, hk, hv⟩ := pat_run hno hwf he r
    obtain ⟨vs, hrs, hts, bs, hms, hks, hvs⟩ := ih
    refine ⟨v :: vs, .cons hr hrs, .cons ht hts, b ++ bs, ?_, ?_, ?_⟩
    · simp [Pat.matchL, hm, hms]
    · simp [Pat.varsL, hk, hks]
    · intro iu hiu; rcases List.mem_append.mp hiu with h | h
      · exact hv iu h
      · exact hvs iu h

theorem entry_holds {rank kf : Nat → Nat} (hc : Checked sg ψ defs rank kf) (e0 : Nat → V)
    (v ep : Nat → Prop) {en : Entry} (hen : en ∈ defs) :
    en.toF.eval (Mdl sg ψ defs hc.noOverlap) (ρ0 sg ψ defs) e0 v ep := by
  have hno := hc.noOverlap
  have hwf := hc.wf
  obtain ⟨τ, hl, hlen, hpt, htt, _, hall, hgood0, hrank⟩ := hc.entries en hen
  have hty := tyOf_some hl
  apply allsF_intro _ _ _ _ en.vars _ e0
  intro xs hxs
  have he : ∀ i t, en.vars[i]? = some t → (Mdl sg ψ defs hno).has t (xs.foldr scons e0 i) := by
    intro i t hi
    obtain ⟨hi1, hi2⟩ := List.getElem?_eq_some_iff.mp hi
    have hl' := forall2_length hxs
    rw [foldr_scons_get e0 xs i (by omega)]
    have := idx_of_forall2 hxs i hi1 (by omega)
    rwa [hi2] at this
  obtain ⟨vs, hrs, hts, bs, hms, hks, hvs⟩ := patL_run hno hwf he (forall2_of_idx _ _ hlen hpt)
  have hagree : ∀ i, i < en.vars.length → envOf bs i = xs.foldr scons e0 i := by
    intro i hi
    obtain ⟨u, hu, hmem⟩ := envOf_key (by rw [hks]; exact hall i hi : i ∈ bs.map Prod.fst)
    rw [hu]; exact hvs _ hmem
  have he' : ∀ i t, en.vars[i]? = some t → (Mdl sg ψ defs hno).has t (envOf bs i) := by
    intro i t hi
    rw [hagree i (List.getElem?_eq_some_iff.mp hi).1]; exact he i t hi
  have hok := callOK_all hc
  have hgood : Good en.f (ar ψ en.f) (kf en.f) (Smaller en.pats (kf en.f)) en.rhs := by
    rw [ar, hty]; exact hgood0
  obtain ⟨w, hw, _⟩ := evT hno hwf rank he' (fun g _ _ => hok g) (fun vs h _ => hok en.f vs h)
    hgood htt hrank
  · have hcall : Run sg ψ defs (.call en.f vs) w := .hit hen rfl hms hw
    have hlhs : Run sg ψ defs (.ev (xs.foldr scons e0) (apps (.fv en.f) (Pat.toTmL en.pats))) w := by
      have hlv := forall2_length hrs
      have hlt := forall2_length hts
      by_cases h0 : 0 < ar ψ en.f
      · refine run_spine_full hrs [] (.fv en.f) (.fvTag h0) ?_ ?_ (by simpa using hcall)
        · intro h; rw [h] at hlv; simp at hlv; simp [ar, hty] at h0; omega
        · simp [ar, hty, Pat.toTmL_eq, hlen]
      · have hn : τ.args = [] := by
          simpa [ar, hty] using h0
        rw [hn] at hts; cases hts
        have : Pat.toTmL en.pats = [] := by
          rw [Pat.toTmL_eq]; simp; rw [hn] at hlen; exact List.eq_nil_of_length_eq_zero hlen
        rw [this]
        exact .fvCall (by omega) hcall
    show Tm.eval _ _ _ _ = Tm.eval _ _ _ _
    rw [run_eval hno _ hlhs, ← run_eval hno _ hw]
    exact Tm.eval_lc _ _ _ en.vars.length _ _ (tt_lc htt) hagree

theorem respects_ρ0 {rank kf : Nat → Nat} (hc : Checked sg ψ defs rank kf) :
    Respects (Mdl sg ψ defs hc.noOverlap) ψ (ρ0 sg ψ defs) := by
  intro x τ hl
  have hty := tyOf_some hl
  have hok := callOK_all hc x
  by_cases h0 : 0 < ar ψ x
  · simp only [ρ0, h0, ite_true]
    rw [← hty]; exact has_tyOf_tag hc.noOverlap x h0 hok
  · have hnil : (tyOf ψ x).args = [] := by simpa [ar] using h0
    obtain ⟨w, hw, htw⟩ := hok [] (by rw [hnil]; exact .nil)
    simp only [ρ0, h0, ite_false, callV_eq hc.noOverlap hw]
    rwa [res_of_args_nil hnil, hty] at htw

/-- definitions that pass the checks can all be true -/
theorem checked_satisfiable {rank kf : Nat → Nat} (hc : Checked sg ψ defs rank kf) :
    ∃ (M : Model) (ρ e : Nat → V) (v ep : Nat → Prop),
      M.sig = sg ∧ Respects M ψ ρ ∧ Holds M ρ e v ep (defs.map Entry.toF) := by
  refine ⟨Mdl sg ψ defs hc.noOverlap, ρ0 sg ψ defs, fun _ => J, fun _ => True, fun _ => True, rfl,
    respects_ρ0 hc, ?_⟩
  intro g hg
  obtain ⟨en, hen, rfl⟩ := List.mem_map.mp hg
  exact entry_holds hc _ _ _ hen

/-- so they cannot prove Falsity -/
theorem checked_consistent {rank kf : Nat → Nat} (hc : Checked sg ψ defs rank kf) :
    ¬ D sg ψ (defs.map Entry.toF) .bot :=
  consistent hc.wf (checked_satisfiable hc)

end Run

/-! ## Example: f zero = zero, f (suc n) = f n passes the checks -/

def exDefs : List Entry :=
  [⟨0, [], [.zero], .zero, .nat⟩, ⟨0, [.nat], [.suc (.var 0)], .app (.fv 0) (.bv 0), .nat⟩]

example : ¬ D [] [(0, .arrow .nat .nat)] (exDefs.map Entry.toF) .bot := by
  apply checked_consistent (rank := fun _ => 0) (kf := fun _ => 0)
  refine ⟨fun _ _ h => by simp [Sig.decl] at h, ?_, ?_, ?_⟩
  · intro x τ h
    simp [lookup] at h
    obtain ⟨_, rfl⟩ := h
    exact ⟨_, .nat⟩
  · have key : ∀ vs, Pat.matchL [.zero] vs = none ∨ Pat.matchL [.suc (.var 0)] vs = none := by
      intro vs
      rcases vs with _ | ⟨v, _ | ⟨w, ws⟩⟩
      · simp [Pat.matchL]
      · cases v with
        | n k => cases k <;> simp [Pat.matchL, Pat.match]
        | _ => simp [Pat.matchL, Pat.match]
      · simp [Pat.matchL]
    intro e₁ h₁ e₂ h₂ _ hne vs
    simp [exDefs] at h₁ h₂
    rcases h₁ with rfl | rfl <;> rcases h₂ with rfl | rfl
    · exact absurd rfl hne
    · exact key vs
    · exact (key vs).symm
    · exact absurd rfl hne
  · intro en hen
    simp [exDefs] at hen
    rcases hen with rfl | rfl
    · refine ⟨.arrow .nat .nat, rfl, rfl, ?_, .zero, by simp [Pat.varsL, Pat.vars], by simp, .zero, by simp [Tm.fvs]⟩
      intro i h1 _
      simp at h1; subst h1; exact .zero
    · refine ⟨.arrow .nat .nat, rfl, rfl, ?_, .app (.fv rfl) (.bv rfl) trivial,
        by simp [Pat.varsL, Pat.vars], ?_, ?_, by simp [Tm.fvs]⟩
      · intro i h1 _
        simp at h1; subst h1; exact .suc (.var rfl)
      · intro i hi; simp at hi; subst hi; simp [Pat.varsL, Pat.vars]
      · show Good 0 1 0 _ (apps (.fv 0) [.bv 0])
        exact .call rfl (by simp; exact .bv) ⟨.bv 0, rfl, .suc (.var 0), rfl, .var 0, by simp [Pat.sub], rfl⟩

/-! ## Example: map g [] = [], map g (x :: xs) = g x :: map g xs passes the checks -/

def mapTy : Ty := .arrow (.arrow .nat .nat) (.arrow (.list .nat) (.list .nat))

def mapDefs : List Entry :=
  [⟨0, [.arrow .nat .nat], [.var 0, .nil], .nil, .list .nat⟩,
   ⟨0, [.list .nat, .nat, .arrow .nat .nat], [.var 2, .cons (.var 1) (.var 0)],
    .cons (.app (.bv 2) (.bv 1)) (apps (.fv 0) [.bv 2, .bv 0]), .list .nat⟩]

example : ¬ D [] [(0, mapTy)] (mapDefs.map Entry.toF) .bot := by
  apply checked_consistent (rank := fun _ => 0) (kf := fun _ => 1)
  refine ⟨fun _ _ h => by simp [Sig.decl] at h, ?_, ?_, ?_⟩
  · intro x τ h
    simp [lookup] at h
    obtain ⟨_, rfl⟩ := h
    exact ⟨_, .list⟩
  · have key : ∀ vs, Pat.matchL [.var 0, .nil] vs = none ∨
        Pat.matchL [.var 2, .cons (.var 1) (.var 0)] vs = none := by
      intro vs
      rcases vs with _ | ⟨a, _ | ⟨b, _ | ⟨c, cs⟩⟩⟩
      · simp [Pat.matchL]
      · simp [Pat.matchL]
      · cases b <;> simp [Pat.matchL, Pat.match]
      · simp [Pat.matchL, Pat.match]
    intro e₁ h₁ e₂ h₂ _ hne vs
    simp [mapDefs] at h₁ h₂
    rcases h₁ with rfl | rfl <;> rcases h₂ with rfl | rfl
    · exact absurd rfl hne
    · exact key vs
    · exact (key vs).symm
    · exact absurd rfl hne
  · intro en hen
    simp [mapDefs] at hen
    rcases hen with rfl | rfl
    · refine ⟨mapTy, rfl, rfl, ?_, .nil, by simp [Pat.varsL, Pat.vars], ?_, .nil, by simp [Tm.fvs]⟩
      · intro i h1 _
        simp at h1
        rcases i with _ | _ | i
        · exact .var rfl
        · exact .nil
        · omega
      · intro i hi; simp at hi; subst hi; simp [Pat.varsL, Pat.vars]
    · refine ⟨mapTy, rfl, rfl, ?_,
        .cons (.app (.bv rfl) (.bv rfl) trivial)
          (.app (.app (.fv rfl) (.bv rfl) ⟨⟨_, .list⟩, trivial⟩) (.bv rfl) trivial),
        by simp [Pat.varsL, Pat.vars], ?_, ?_, by simp [Tm.fvs, apps]⟩
      · intro i h1 _
        simp at h1
        rcases i with _ | _ | i
        · exact .var rfl
        · exact .cons (.var rfl) (.var rfl)
        · omega
      · intro i hi; simp at hi; simp [Pat.varsL, Pat.vars]; omega
      · exact .cons (.app (by simp [Tm.head]) .bv .bv)
          (.call rfl (by simp; exact ⟨.bv, .bv⟩) ⟨.bv 0, rfl, .cons (.var 1) (.var 0), rfl, .var 0, by simp [Pat.sub], rfl⟩)

end YUP
