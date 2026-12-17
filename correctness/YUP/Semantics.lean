/-
  YUP formalisation: semantics.

  A model gives values to terms and truth to propositions:
  - values are booleans, natural numbers, lists, pairs and atoms;
  - function application is any function `app` the model chooses (Henkin style),
    and abstract types (Types: hash ;) are any sets of values the model chooses;
  - `∀ x : τ` ranges over the values of type τ, `∀P : prop` over all propositions,
    and a term of type prop is true when its value is `true`.
-/
import YUP.Syntax

namespace YUP

inductive V where
  | b (x : Bool)
  | n (k : Nat)
  | nil
  | cons (x xs : V)
  | pair (x y : V)
  | atom (i : Nat)
  | con (d c : Nat) (args : List V)   -- constructor c of datatype d applied to args

def ofList : List V → V
  | []      => .nil
  | x :: xs => .cons x (ofList xs)

/-- A model: function application, the fixed types, and the declared datatypes.
    Applying a constructor to one more argument adds it to its arguments. -/
structure Model where
  app : V → V → V
  tv  : Nat → V → Prop
  sig : Sig := []
  app_con : ∀ d c args x, args.length < (sig.args d c).length →
    app (.con d c args) x = .con d c (args ++ [x]) := by intros; simp_all [Sig.args, Sig.decl]

/-! the values of a type, given the meaning DS of datatypes and penv of parameters -/

/-- R holds between the elements of two lists, pairwise -/
inductive Forall2 {α β : Type} (R : α → β → Prop) : List α → List β → Prop where
  | nil : Forall2 R [] []
  | cons {a : α} {b : β} {as : List α} {bs : List β} :
      R a b → Forall2 R as bs → Forall2 R (a :: as) (b :: bs)

mutual
def hasWith (M : Model) (DS : Nat → List (V → Prop) → V → Prop) (penv : List (V → Prop)) :
    Ty → V → Prop
  | .bool,      v => ∃ x, v = .b x
  | .nat,       v => ∃ k, v = .n k
  | .list τ,    v => ∃ xs : List V, v = ofList xs ∧ ∀ x ∈ xs, hasWith M DS penv τ x
  | .arrow a c, v => ∀ x, hasWith M DS penv a x → hasWith M DS penv c (M.app v x)
  | .prop,      v => ∃ x, v = .b x
  | .tvar i,    v => M.tv i v
  | .pair a c,  v => ∃ x y, v = .pair x y ∧ hasWith M DS penv a x ∧ hasWith M DS penv c y
  | .data d ps, v => DS d (hasWithL M DS penv ps) v
  | .param i,   v => (penv.getD i (fun _ => False)) v
  | .tnil,      _ => False
  | .tcons _ _, _ => False
/-- the meanings of a list of parameters -/
def hasWithL (M : Model) (DS : Nat → List (V → Prop) → V → Prop) (penv : List (V → Prop)) :
    Ty → List (V → Prop)
  | .tcons p ps => hasWith M DS penv p :: hasWithL M DS penv ps
  | _           => []
end

/-- an argument of a constructor: recursive ones in S, the others of their type -/
def ArgOK (M : Model) (DS : Nat → List (V → Prop) → V → Prop) (P : List (V → Prop))
    (S : V → Prop) : Arg → V → Prop
  | .self, w => S w
  | .ty τ, w => hasWith M DS P τ w

/-- S is closed under the constructors of datatype d (with parameters P) -/
def Closed (M : Model) (d : Nat) (P : List (V → Prop)) (DS : Nat → List (V → Prop) → V → Prop)
    (S : V → Prop) : Prop :=
  ∀ c args, c < (M.sig.decl d).ctors.length →
    Forall2 (ArgOK M DS P S) (M.sig.args d c) args → S (.con d c args)

/-- the values of datatype d with parameters P: the least set closed under its constructors.
    Argument types only mention datatypes declared earlier, so this recursion is on d. -/
def dataSem (M : Model) (d : Nat) (P : List (V → Prop)) (v : V) : Prop :=
  ∀ S : V → Prop,
    Closed M d P (fun d' P' w => if _h : d' < d then dataSem M d' P' w else False) S → S v
termination_by d
decreasing_by assumption

/-- the values of a type -/
def Model.has (M : Model) : Ty → V → Prop := hasWith M (dataSem M) []

def sucV : V → V
  | .n k => .n (k + 1)
  | v    => v

/-! ## Environments -/

def scons {α : Type} (x : α) (e : Nat → α) : Nat → α
  | 0     => x
  | i + 1 => e i

def ins {α : Type} (e : Nat → α) (k : Nat) (x : α) : Nat → α :=
  fun i => if i < k then e i else if i = k then x else e (i - 1)

def upd {α : Type} (ρ : Nat → α) (y : Nat) (x : α) : Nat → α :=
  fun n => if n = y then x else ρ n

theorem ins_zero {α : Type} (e : Nat → α) (x : α) : ins e 0 x = scons x e := by
  funext i; cases i <;> simp [ins, scons]

theorem ins_scons {α : Type} (e : Nat → α) (k : Nat) (x c : α) :
    ins (scons c e) (k + 1) x = scons c (ins e k x) := by
  funext i
  cases i with
  | zero => simp [ins, scons]
  | succ j =>
    simp only [ins, scons]
    by_cases h1 : j < k
    · simp [h1]
    · by_cases h2 : j = k
      · simp [h2]
      · cases j with
        | zero => omega
        | succ m => simp [h1, h2]

/-! ## Evaluation -/

/-- ρ: free term variables, e: bound term variables -/
def Tm.eval (M : Model) (ρ e : Nat → V) : Tm → V
  | .fv x     => ρ x
  | .bv i     => e i
  | .app f a  => M.app (f.eval M ρ e) (a.eval M ρ e)
  | .tt       => .b true
  | .ff       => .b false
  | .zero     => .n 0
  | .suc t    => sucV (t.eval M ρ e)
  | .nil      => .nil
  | .cons a b => .cons (a.eval M ρ e) (b.eval M ρ e)
  | .pair a b => .pair (a.eval M ρ e) (b.eval M ρ e)
  | .con d c  => .con d c []

/-- v: free proposition variables, ep: bound proposition variables -/
def F.eval (M : Model) (ρ e : Nat → V) (v ep : Nat → Prop) : F → Prop
  | .top      => True
  | .bot      => False
  | .and a b  => a.eval M ρ e v ep ∧ b.eval M ρ e v ep
  | .or a b   => a.eval M ρ e v ep ∨ b.eval M ρ e v ep
  | .imp a b  => a.eval M ρ e v ep → b.eval M ρ e v ep
  | .eq t u _ => t.eval M ρ e = u.eval M ρ e
  | .all τ a  => ∀ x, M.has τ x → a.eval M ρ (scons x e) v ep
  | .ex τ a   => ∃ x, M.has τ x ∧ a.eval M ρ (scons x e) v ep
  | .pv P     => v P
  | .pb i     => ep i
  | .allP a   => ∀ q : Prop, a.eval M ρ e v (scons q ep)
  | .tp t     => t.eval M ρ e = .b true

/-! ## Bound variables beyond the depth do not matter -/

theorem Tm.eval_lc (M : Model) (ρ : Nat → V) (t : Tm) :
    ∀ d e e', t.lc d → (∀ i, i < d → e i = e' i) → t.eval M ρ e = t.eval M ρ e' := by
  induction t with
  | bv i => intro d e e' h he; exact he i h
  | app f a ihf iha =>
    intro d e e' h he; simp only [Tm.lc] at h; simp only [Tm.eval, ihf d e e' h.1 he, iha d e e' h.2 he]
  | suc t ih => intro d e e' h he; simp only [Tm.lc] at h; simp only [Tm.eval, ih d e e' h he]
  | cons a b iha ihb =>
    intro d e e' h he; simp only [Tm.lc] at h; simp only [Tm.eval, iha d e e' h.1 he, ihb d e e' h.2 he]
  | pair a b iha ihb =>
    intro d e e' h he; simp only [Tm.lc] at h; simp only [Tm.eval, iha d e e' h.1 he, ihb d e e' h.2 he]
  | _ => intros; rfl

theorem scons_agree {α : Type} {d : Nat} {e e' : Nat → α} (x : α)
    (he : ∀ i, i < d → e i = e' i) : ∀ i, i < d + 1 → scons x e i = scons x e' i := by
  intro i hi
  cases i with
  | zero => rfl
  | succ j => exact he j (by omega)

theorem F.eval_lcT (M : Model) (ρ : Nat → V) (v : Nat → Prop) (A : F) :
    ∀ d e e' ep, A.lcT d → (∀ i, i < d → e i = e' i) →
      A.eval M ρ e v ep = A.eval M ρ e' v ep := by
  induction A with
  | and a b iha ihb =>
    intro d e e' ep h he; simp only [F.lcT] at h
    simp only [F.eval, iha d e e' ep h.1 he, ihb d e e' ep h.2 he]
  | or a b iha ihb =>
    intro d e e' ep h he; simp only [F.lcT] at h
    simp only [F.eval, iha d e e' ep h.1 he, ihb d e e' ep h.2 he]
  | imp a b iha ihb =>
    intro d e e' ep h he; simp only [F.lcT] at h
    simp only [F.eval, iha d e e' ep h.1 he, ihb d e e' ep h.2 he]
  | eq t u τ =>
    intro d e e' ep h he; simp only [F.lcT] at h
    simp only [F.eval, Tm.eval_lc M ρ t d e e' h.1 he, Tm.eval_lc M ρ u d e e' h.2 he]
  | all τ a ih =>
    intro d e e' ep h he; simp only [F.lcT] at h
    have hx := fun x => ih (d + 1) (scons x e) (scons x e') ep h (scons_agree x he)
    simp only [F.eval, hx]
  | ex τ a ih =>
    intro d e e' ep h he; simp only [F.lcT] at h
    have hx := fun x => ih (d + 1) (scons x e) (scons x e') ep h (scons_agree x he)
    simp only [F.eval, hx]
  | allP a ih =>
    intro d e e' ep h he; simp only [F.lcT] at h
    have hq := fun q => ih d e e' (scons q ep) h he
    simp only [F.eval, hq]
  | tp t =>
    intro d e e' ep h he; simp only [F.lcT] at h
    simp only [F.eval, Tm.eval_lc M ρ t d e e' h he]
  | _ => intros; rfl

theorem F.eval_lcP (M : Model) (ρ : Nat → V) (v : Nat → Prop) (A : F) :
    ∀ d ep ep' e, A.lcP d → (∀ i, i < d → ep i = ep' i) →
      A.eval M ρ e v ep = A.eval M ρ e v ep' := by
  induction A with
  | and a b iha ihb =>
    intro d ep ep' e h he; simp only [F.lcP] at h
    simp only [F.eval, iha d ep ep' e h.1 he, ihb d ep ep' e h.2 he]
  | or a b iha ihb =>
    intro d ep ep' e h he; simp only [F.lcP] at h
    simp only [F.eval, iha d ep ep' e h.1 he, ihb d ep ep' e h.2 he]
  | imp a b iha ihb =>
    intro d ep ep' e h he; simp only [F.lcP] at h
    simp only [F.eval, iha d ep ep' e h.1 he, ihb d ep ep' e h.2 he]
  | all τ a ih =>
    intro d ep ep' e h he; simp only [F.lcP] at h
    have hx := fun x => ih d ep ep' (scons x e) h he
    simp only [F.eval, hx]
  | ex τ a ih =>
    intro d ep ep' e h he; simp only [F.lcP] at h
    have hx := fun x => ih d ep ep' (scons x e) h he
    simp only [F.eval, hx]
  | pb i => intro d ep ep' e h he; exact he i h
  | allP a ih =>
    intro d ep ep' e h he; simp only [F.lcP] at h
    have hq := fun q => ih (d + 1) (scons q ep) (scons q ep') e h (scons_agree q he)
    simp only [F.eval, hq]
  | _ => intros; rfl

/-! ## Substitution lemmas: substituting = evaluating with the variable set to the value -/

theorem Tm.eval_openT (M : Model) (ρ : Nat → V) (u t : Tm) :
    ∀ k e, (t.openT k u).eval M ρ e = t.eval M ρ (ins e k (u.eval M ρ e)) := by
  induction t with
  | bv i =>
    intro k e
    by_cases h1 : i = k
    · subst h1; simp [Tm.openT, Tm.eval, ins]
    · by_cases h2 : i < k
      · simp [Tm.openT, Tm.eval, ins, h1, h2]
      · simp [Tm.openT, Tm.eval, ins, h1, h2]
  | app f a ihf iha => intro k e; simp only [Tm.openT, Tm.eval, ihf, iha]
  | suc t ih => intro k e; simp only [Tm.openT, Tm.eval, ih]
  | cons a b iha ihb => intro k e; simp only [Tm.openT, Tm.eval, iha, ihb]
  | pair a b iha ihb => intro k e; simp only [Tm.openT, Tm.eval, iha, ihb]
  | _ => intros; rfl

theorem F.eval_openT (M : Model) (ρ : Nat → V) (v : Nat → Prop) (u : Tm) (hu : u.lc 0) (A : F) :
    ∀ k e ep, (A.openT k u).eval M ρ e v ep = A.eval M ρ (ins e k (u.eval M ρ e)) v ep := by
  have hu' : ∀ x e, u.eval M ρ (scons x e) = u.eval M ρ e :=
    fun x e => Tm.eval_lc M ρ u 0 _ _ hu (by intro i hi; omega)
  induction A with
  | and a b iha ihb => intro k e ep; simp only [F.openT, F.eval, iha, ihb]
  | or a b iha ihb => intro k e ep; simp only [F.openT, F.eval, iha, ihb]
  | imp a b iha ihb => intro k e ep; simp only [F.openT, F.eval, iha, ihb]
  | eq t s τ => intro k e ep; simp only [F.openT, F.eval, Tm.eval_openT]
  | all τ a ih => intro k e ep; simp only [F.openT, F.eval, ih, hu', ins_scons]
  | ex τ a ih => intro k e ep; simp only [F.openT, F.eval, ih, hu', ins_scons]
  | allP a ih => intro k e ep; simp only [F.openT, F.eval, ih]
  | tp t => intro k e ep; simp only [F.openT, F.eval, Tm.eval_openT]
  | _ => intros; rfl

theorem F.eval_openP (M : Model) (ρ : Nat → V) (v : Nat → Prop) (B : F)
    (hT : B.lcT 0) (hP : B.lcP 0) (A : F) :
    ∀ k e ep, (A.openP k B).eval M ρ e v ep = A.eval M ρ e v (ins ep k (B.eval M ρ e v ep)) := by
  have hT' : ∀ x e ep, B.eval M ρ (scons x e) v ep = B.eval M ρ e v ep :=
    fun x e ep => F.eval_lcT M ρ v B 0 _ _ ep hT (by intro i hi; omega)
  have hP' : ∀ q e ep, B.eval M ρ e v (scons q ep) = B.eval M ρ e v ep :=
    fun q e ep => F.eval_lcP M ρ v B 0 _ _ e hP (by intro i hi; omega)
  induction A with
  | and a b iha ihb => intro k e ep; simp only [F.openP, F.eval, iha, ihb]
  | or a b iha ihb => intro k e ep; simp only [F.openP, F.eval, iha, ihb]
  | imp a b iha ihb => intro k e ep; simp only [F.openP, F.eval, iha, ihb]
  | all τ a ih => intro k e ep; simp only [F.openP, F.eval, ih, hT']
  | ex τ a ih => intro k e ep; simp only [F.openP, F.eval, ih, hT']
  | pb i =>
    intro k e ep
    by_cases h1 : i = k
    · subst h1; simp [F.openP, F.eval, ins]
    · by_cases h2 : i < k
      · simp [F.openP, F.eval, ins, h1, h2]
      · simp [F.openP, F.eval, ins, h1, h2]
  | allP a ih => intro k e ep; simp only [F.openP, F.eval, ih, hP', ins_scons]
  | _ => intros; rfl

/-! ## A proposition does not depend on variables it does not mention -/

theorem Tm.eval_upd (M : Model) (ρ : Nat → V) (y : Nat) (x : V) (t : Tm) :
    ∀ e, y ∉ t.fvs → t.eval M (upd ρ y x) e = t.eval M ρ e := by
  induction t with
  | fv z =>
    intro e h
    have : z ≠ y := by intro hz; apply h; simp [Tm.fvs, hz]
    simp [Tm.eval, upd, this]
  | app f a ihf iha =>
    intro e h; simp only [Tm.fvs, List.mem_append, not_or] at h
    simp only [Tm.eval, ihf e h.1, iha e h.2]
  | suc t ih => intro e h; simp only [Tm.fvs] at h; simp only [Tm.eval, ih e h]
  | cons a b iha ihb =>
    intro e h; simp only [Tm.fvs, List.mem_append, not_or] at h
    simp only [Tm.eval, iha e h.1, ihb e h.2]
  | pair a b iha ihb =>
    intro e h; simp only [Tm.fvs, List.mem_append, not_or] at h
    simp only [Tm.eval, iha e h.1, ihb e h.2]
  | _ => intros; rfl

theorem F.eval_updT (M : Model) (ρ : Nat → V) (v : Nat → Prop) (y : Nat) (x : V) (A : F) :
    ∀ e ep, y ∉ A.fvsT → A.eval M (upd ρ y x) e v ep = A.eval M ρ e v ep := by
  induction A with
  | and a b iha ihb =>
    intro e ep h; simp only [F.fvsT, List.mem_append, not_or] at h
    simp only [F.eval, iha e ep h.1, ihb e ep h.2]
  | or a b iha ihb =>
    intro e ep h; simp only [F.fvsT, List.mem_append, not_or] at h
    simp only [F.eval, iha e ep h.1, ihb e ep h.2]
  | imp a b iha ihb =>
    intro e ep h; simp only [F.fvsT, List.mem_append, not_or] at h
    simp only [F.eval, iha e ep h.1, ihb e ep h.2]
  | eq t u τ =>
    intro e ep h; simp only [F.fvsT, List.mem_append, not_or] at h
    simp only [F.eval, Tm.eval_upd M ρ y x t e h.1, Tm.eval_upd M ρ y x u e h.2]
  | all τ a ih =>
    intro e ep h; simp only [F.fvsT] at h
    have hx := fun z => ih (scons z e) ep h
    simp only [F.eval, hx]
  | ex τ a ih =>
    intro e ep h; simp only [F.fvsT] at h
    have hx := fun z => ih (scons z e) ep h
    simp only [F.eval, hx]
  | allP a ih =>
    intro e ep h; simp only [F.fvsT] at h
    have hq := fun q => ih e (scons q ep) h
    simp only [F.eval, hq]
  | tp t =>
    intro e ep h; simp only [F.fvsT] at h
    simp only [F.eval, Tm.eval_upd M ρ y x t e h]
  | _ => intros; rfl

theorem F.eval_updP (M : Model) (ρ : Nat → V) (v : Nat → Prop) (P : Nat) (q : Prop) (A : F) :
    ∀ e ep, P ∉ A.fvsP → A.eval M ρ e (upd v P q) ep = A.eval M ρ e v ep := by
  induction A with
  | and a b iha ihb =>
    intro e ep h; simp only [F.fvsP, List.mem_append, not_or] at h
    simp only [F.eval, iha e ep h.1, ihb e ep h.2]
  | or a b iha ihb =>
    intro e ep h; simp only [F.fvsP, List.mem_append, not_or] at h
    simp only [F.eval, iha e ep h.1, ihb e ep h.2]
  | imp a b iha ihb =>
    intro e ep h; simp only [F.fvsP, List.mem_append, not_or] at h
    simp only [F.eval, iha e ep h.1, ihb e ep h.2]
  | all τ a ih =>
    intro e ep h; simp only [F.fvsP] at h
    have hx := fun z => ih (scons z e) ep h
    simp only [F.eval, hx]
  | ex τ a ih =>
    intro e ep h; simp only [F.fvsP] at h
    have hx := fun z => ih (scons z e) ep h
    simp only [F.eval, hx]
  | pv Q =>
    intro e ep h
    have : Q ≠ P := by intro hq; apply h; simp [F.fvsP, hq]
    simp [F.eval, upd, this]
  | allP a ih =>
    intro e ep h; simp only [F.fvsP] at h
    have hq := fun r => ih e (scons r ep) h
    simp only [F.eval, hq]
  | _ => intros; rfl

end YUP
