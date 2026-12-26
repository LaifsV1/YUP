/-
  YUP formalisation: the standard model exists, so `checked_extends` is about something.

  Types are nonempty sets with a size on their elements: a function type holds every function, and a
  datatype the trees its constructors build. nat, bool, lists and pairs are declarations like any other.
-/
import YUP.Extends
namespace YUP.Ext

/-- a nonempty set, with a size for each element -/
structure STy where
  T : Type
  size : T → Nat
  inh : Nonempty T

def STy.unit : STy := ⟨PUnit, fun _ => 0, ⟨⟨⟩⟩⟩
def STy.fn (a b : STy) : STy := ⟨a.T → b.T, fun _ => 0, b.inh.elim fun y => ⟨fun _ => y⟩⟩

inductive Arg where
  | self
  | ty (τ : Ty)       -- tv i is the i-th parameter of the declaration

/-- a declaration, with a constructor that has no recursive argument -/
structure Decl where
  params : Nat
  ctors : List (List Arg)
  base : ∃ i, i < ctors.length ∧ ∀ j, j < (ctors.getD i []).length → (ctors.getD i [])[j]? ≠ some .self

def Decl.args (dc : Decl) (i : Nat) : List Arg := dc.ctors.getD i []

def isSelf : Arg → Bool
  | .self => true
  | .ty _ => false

/-- the trees built by the constructors: S gives the sets of the non-recursive arguments -/
inductive W (as : Nat → List Arg) (m : Nat) (S : Arg → STy) : Type where
  | mk (i : Nat) (h : i < m) (a : ∀ j : Fin (as i).length, (S (as i)[j]).T)
       (k : ∀ j : Fin (as i).length, isSelf (as i)[j] = true → W as m S) : W as m S

def sumFin : (n : Nat) → (Fin n → Nat) → Nat
  | 0, _ => 0
  | n + 1, f => f 0 + sumFin n (fun j => f j.succ)

theorem le_sumFin : ∀ (n : Nat) (f : Fin n → Nat) (j : Fin n), f j ≤ sumFin n f
  | n + 1, f, ⟨0, _⟩ => Nat.le_add_right _ _
  | n + 1, f, ⟨j + 1, h⟩ => Nat.le_trans (le_sumFin n (fun j => f j.succ) ⟨j, by omega⟩) (Nat.le_add_left _ _)

def W.size {as m S} : W as m S → Nat
  | .mk i _ a k => 1 + sumFin (as i).length
      (fun j => if h : isSelf (as i)[j] = true then (k j h).size else (S (as i)[j]).size (a j))

def Wty (dc : Decl) (S : Arg → STy) : STy where
  T := W dc.args dc.ctors.length S
  size := W.size
  inh := by
    obtain ⟨i, hi, h⟩ := dc.base
    refine ⟨.mk i hi (fun j => Classical.choice (S _).inh) (fun j hj => absurd ?_ (h j j.isLt))⟩
    have : (dc.args i)[j]? = some (dc.args i)[j] := List.getElem?_eq_getElem j.isLt
    show (dc.args i)[j]? = _
    rw [this]; generalize (dc.args i)[j] = x at hj; cases x with
    | self => rfl
    | ty _ => simp [isSelf] at hj

/-- the set of a type (first part), and the parameters of a parameter list (second part) -/
def sem (A : Nat → STy) (DS : Nat → (Nat → STy) → STy) (ρ : Nat → STy) : Ty → STy × (Nat → STy)
  | .tv i => (ρ i, fun _ => .unit)
  | .abs i => (A i, fun _ => .unit)
  | .arrow a b => (.fn (sem A DS ρ a).1 (sem A DS ρ b).1, fun _ => .unit)
  | .data d p => (DS d (sem A DS ρ p).2, fun _ => .unit)
  | .tnil => (.unit, fun _ => .unit)
  | .tcons p q => (.unit, fun | 0 => (sem A DS ρ p).1 | i + 1 => (sem A DS ρ q).2 i)

variable (sg : Nat → Decl) (A : Nat → STy)

def argS (A : Nat → STy) (DS : Nat → (Nat → STy) → STy) (P : Nat → STy) : Arg → STy
  | .self => .unit
  | .ty τ => (sem A DS P τ).1

/-- the datatypes, in the order of their declarations -/
def DS (d : Nat) (P : Nat → STy) : STy :=
  Wty (sg d) (argS A (fun d' P' => if _h : d' < d then DS d' P' else .unit) P)
termination_by d

abbrev Sem (τ : Ty) : STy := (sem A (DS sg A) (fun _ => .unit) τ).1

/-! ## Instantiating the parameters of a declaration -/

def Ty.nth : Ty → Nat → Ty
  | .tcons p _, 0 => p
  | .tcons _ q, i + 1 => q.nth i
  | _, _ => .tnil

theorem sem_nth (DS) : ∀ (p : Ty) (i : Nat), (sem A DS (fun _ => .unit) p).2 i = (sem A DS (fun _ => .unit) (p.nth i)).1
  | .tcons _ _, 0 => rfl
  | .tcons _ q, i + 1 => sem_nth DS q i
  | .tnil, 0 | .tnil, _ + 1 => rfl
  | .tv _, 0 | .tv _, _ + 1 => rfl
  | .abs _, 0 | .abs _, _ + 1 => rfl
  | .arrow _ _, 0 | .arrow _ _, _ + 1 => rfl
  | .data _ _, 0 | .data _ _, _ + 1 => rfl

mutual
/-- a type a declaration can use: it only mentions datatypes before d, with lists of parameters -/
def Ty.ok (d : Nat) : Ty → Prop
  | .tv _ => True
  | .abs _ => True
  | .arrow a b => a.ok d ∧ b.ok d
  | .data d' p => d' < d ∧ p.okL d
  | .tnil => False
  | .tcons _ _ => False
def Ty.okL (d : Nat) : Ty → Prop
  | .tnil => True
  | .tcons p q => p.ok d ∧ q.okL d
  | _ => False
end

mutual
theorem sem_subst {d} (DS) (ρ : Nat → STy) (θ : Nat → Ty) : ∀ τ : Ty, τ.ok d →
    (sem A DS ρ (τ.subst θ)).1 = (sem A DS (fun i => (sem A DS ρ (θ i)).1) τ).1
  | .tv i, _ => rfl
  | .abs i, _ => rfl
  | .arrow a b, h => by
    simp only [Ty.ok] at h
    simp only [sem, Ty.subst]; rw [sem_subst DS ρ θ a h.1, sem_subst DS ρ θ b h.2]
  | .data d' p, h => by
    simp only [Ty.ok] at h
    simp only [sem, Ty.subst]; rw [sem_substL DS ρ θ p h.2]
  | .tnil, h => by simp [Ty.ok] at h
  | .tcons _ _, h => by simp [Ty.ok] at h
theorem sem_substL {d} (DS) (ρ : Nat → STy) (θ : Nat → Ty) : ∀ τ : Ty, τ.okL d →
    (sem A DS ρ (τ.subst θ)).2 = (sem A DS (fun i => (sem A DS ρ (θ i)).1) τ).2
  | .tnil, _ => rfl
  | .tcons p q, h => by
    simp only [Ty.okL] at h
    simp only [sem, Ty.subst]; rw [sem_subst DS ρ θ p h.1, sem_substL DS ρ θ q h.2]
  | .tv _, h | .abs _, h | .arrow _ _, h | .data _ _, h => by simp [Ty.okL] at h
end

mutual
theorem sem_cut {d} (F G : Nat → (Nat → STy) → STy) (hFG : ∀ d', d' < d → F d' = G d') (ρ : Nat → STy) :
    ∀ τ : Ty, τ.ok d → (sem A F ρ τ).1 = (sem A G ρ τ).1
  | .tv i, _ => rfl
  | .abs i, _ => rfl
  | .arrow a b, h => by
    simp only [Ty.ok] at h
    simp only [sem]; rw [sem_cut F G hFG ρ a h.1, sem_cut F G hFG ρ b h.2]
  | .data d' p, h => by
    simp only [Ty.ok] at h
    simp only [sem]; rw [sem_cutL F G hFG ρ p h.2, hFG d' h.1]
  | .tnil, h => by simp [Ty.ok] at h
  | .tcons _ _, h => by simp [Ty.ok] at h
theorem sem_cutL {d} (F G : Nat → (Nat → STy) → STy) (hFG : ∀ d', d' < d → F d' = G d') (ρ : Nat → STy) :
    ∀ τ : Ty, τ.okL d → (sem A F ρ τ).2 = (sem A G ρ τ).2
  | .tnil, _ => rfl
  | .tcons p q, h => by
    simp only [Ty.okL] at h
    simp only [sem]; rw [sem_cut F G hFG ρ p h.1, sem_cutL F G hFG ρ q h.2]
  | .tv _, h | .abs _, h | .arrow _ _, h | .data _ _, h => by simp [Ty.okL] at h
end

/-- the type of an argument of a constructor of datatype d, at the parameters p -/
def argTy (d : Nat) (p : Ty) : Arg → Ty
  | .self => .data d p
  | .ty τ => τ.subst p.nth

/-- the sets used by the trees of datatype d at p -/
abbrev Sarg (d : Nat) (p : Ty) : Arg → STy :=
  argS A (fun d' P' => if _h : d' < d then DS sg A d' P' else .unit) (sem A (DS sg A) (fun _ => .unit) p).2

theorem sem_data (d : Nat) (p : Ty) : Sem sg A (.data d p) = Wty (sg d) (Sarg sg A d p) := by
  show DS sg A d _ = _
  rw [DS]

/-- a non-recursive argument has the values its type says -/
theorem sem_arg {d : Nat} (p : Ty) {τ : Ty} (h : τ.ok d) : Sem sg A (argTy d p (.ty τ)) = Sarg sg A d p (.ty τ) := by
  show (sem A (DS sg A) _ (τ.subst p.nth)).1 = (sem A _ _ τ).1
  rw [sem_subst A (DS sg A) _ p.nth τ h, ← funext (sem_nth A (DS sg A) p)]
  exact (sem_cut A _ (DS sg A) (fun d' h' => by funext P'; exact dite_eq_left h') _ τ h).symm

/-! ## Values -/

abbrev Val : Type := (τ : Ty) × (Sem sg A τ).T
variable {sg A}
abbrev Val.ty (v : Val sg A) : Ty := v.1
def Val.size (v : Val sg A) : Nat := (Sem sg A v.1).size v.2

open Classical in
/-- the value as an element of S, when its type means S -/
noncomputable def Val.to (S : STy) (v : Val sg A) : S.T :=
  if h : Sem sg A v.1 = S then cast (congrArg STy.T h) v.2 else Classical.choice S.inh

theorem size_cast {S S' : STy} (h : S = S') (x : S.T) : S'.size (cast (congrArg STy.T h) x) = S.size x := by
  subst h; rfl

theorem to_size {S : STy} {v : Val sg A} (h : Sem sg A v.1 = S) : S.size (v.to S) = v.size := by
  unfold Val.to; rw [dite_eq_left h]; exact size_cast h _

theorem cast_inj' {α β : Type} (h : α = β) {x y : α} (hc : cast h x = cast h y) : x = y := by subst h; exact hc

theorem to_inj {S : STy} {v w : Val sg A} (hv : Sem sg A v.1 = S) (ht : v.1 = w.1) (h : v.to S = w.to S) : v = w := by
  obtain ⟨τ, x⟩ := v; obtain ⟨τ', y⟩ := w
  simp only at ht; subst ht
  unfold Val.to at h; rw [dite_eq_left hv, dite_eq_left hv] at h
  have e : x = y := cast_inj' _ h
  rw [e]

open Classical in
noncomputable def Val.app (f x : Val sg A) : Val sg A :=
  match f with
  | ⟨.arrow a b, f⟩ => if h : x.1 = a then ⟨b, f (h ▸ x.2)⟩ else ⟨b, Classical.choice (Sem sg A b).inh⟩
  | v => v

theorem cast_val {b : Ty} : ∀ (w : Val sg A) (_ : w.1 = b) (hc : (Sem sg A w.1).T = (Sem sg A b).T),
    (⟨b, cast hc w.2⟩ : Val sg A) = w
  | ⟨_, _⟩, rfl, _ => rfl

theorem val_lam (a b : Ty) (g : Val sg A → Val sg A) (hg : ∀ x, x.1 = a → (g x).1 = b) :
    ∃ v : Val sg A, v.1 = .arrow a b ∧ ∀ x, x.1 = a → v.app x = g x := by
  let f : (Sem sg A a).T → (Sem sg A b).T := fun x => cast (by rw [hg ⟨a, x⟩ rfl]) (g ⟨a, x⟩).2
  refine ⟨⟨.arrow a b, f⟩, rfl, ?_⟩
  rintro ⟨a', x⟩ hx; simp only at hx; subst hx
  simp only [Val.app, dite_true]
  have h1 := hg ⟨a', x⟩ rfl
  exact cast_val _ h1 _

/-- the tree constructor i of d builds at p, from the values vs, and its value -/
noncomputable def tree (d i : Nat) (hi : i < (sg d).ctors.length) (p : Ty) (vs : List (Val sg A)) :
    (Wty (sg d) (Sarg sg A d p)).T :=
  W.mk i hi (fun j => ((vs[j.val]?).getD ⟨.tnil, PUnit.unit⟩).to _)
    (fun j _ => ((vs[j.val]?).getD ⟨.tnil, PUnit.unit⟩).to (Wty (sg d) (Sarg sg A d p)))

noncomputable def mk (d i : Nat) (hi : i < (sg d).ctors.length) (p : Ty) (vs : List (Val sg A)) : Val sg A :=
  ⟨.data d p, cast (congrArg STy.T (sem_data sg A d p).symm) (tree d i hi p vs)⟩

theorem typed_get {vs : List (Val sg A)} {ts} (h : Typed Val.ty vs ts) : ∀ (j : Nat) (v : Val sg A), vs[j]? = some v →
    ts[j]? = some v.1 := by
  induction h with
  | nil => intro j v h; simp at h
  | cons h1 _ ih =>
    intro j v h
    cases j with
    | zero => simp at h ⊢; rw [← h]; exact h1.symm
    | succ j => simp at h ⊢; exact ih j v h

/-- argument j has the set the tree expects -/
theorem arg_ok {d i : Nat} (hok : ∀ τ, Arg.ty τ ∈ (sg d).args i → τ.ok d) (p : Ty) {vs : List (Val sg A)}
    (h : Typed Val.ty vs (((sg d).args i).map (argTy d p))) (j : Fin ((sg d).args i).length) :
    ∃ v, vs[j.val]? = some v ∧ v.1 = argTy d p ((sg d).args i)[j] ∧
      Sem sg A v.1 = if isSelf ((sg d).args i)[j] = true then Wty (sg d) (Sarg sg A d p) else Sarg sg A d p ((sg d).args i)[j] := by
  have hl : j.val < vs.length := by rw [h.length]; simp
  have hv := typed_get h j.val vs[j.val] (List.getElem?_eq_getElem hl)
  have ht : (vs[j.val]).1 = argTy d p ((sg d).args i)[j] := by
    rw [List.getElem?_map, List.getElem?_eq_getElem j.isLt] at hv; simpa using hv.symm
  refine ⟨_, List.getElem?_eq_getElem hl, ht, ?_⟩
  rw [ht]
  have hm : ((sg d).args i)[j] ∈ (sg d).args i := List.getElem_mem _
  revert hm; generalize ((sg d).args i)[j] = x; intro hm
  cases x with
  | self => simpa [isSelf, argTy] using sem_data sg A d p
  | ty τ => simpa [isSelf] using sem_arg sg A p (hok τ hm)

theorem mk_size {d i : Nat} (hi : i < (sg d).ctors.length) (hok : ∀ τ, Arg.ty τ ∈ (sg d).args i → τ.ok d) (p : Ty)
    {vs : List (Val sg A)} (h : Typed Val.ty vs (((sg d).args i).map (argTy d p))) {v} (hv : v ∈ vs) :
    v.size < (mk d i hi p vs).size := by
  obtain ⟨j, hj, rfl⟩ := List.getElem_of_mem hv
  have hj' : j < ((sg d).args i).length := by have := h.length; simp at this; omega
  obtain ⟨w, hw, _, hS⟩ := arg_ok hok p h ⟨j, hj'⟩
  simp only [List.getElem?_eq_getElem hj, Option.some.injEq] at hw; subst hw
  have hm : (mk d i hi p vs).size = W.size (tree d i hi p vs) := size_cast (sem_data sg A d p).symm _
  rw [hm]; unfold tree
  simp only [W.size]
  refine Nat.lt_of_le_of_lt ?_ (Nat.lt_add_of_pos_left (Nat.one_pos))
  refine Nat.le_trans ?_ (le_sumFin _ _ ⟨j, hj'⟩)
  simp only [List.getElem?_eq_getElem hj, Option.getD_some]
  split
  · rename_i hs; rw [ite_eq_left hs] at hS
    exact Nat.le_of_eq (to_size hS).symm
  · rename_i hs; rw [ite_eq_right hs] at hS
    exact Nat.le_of_eq (to_size hS).symm

theorem mk_inj {d i i' : Nat} {hi : i < (sg d).ctors.length} {hi' : i' < (sg d).ctors.length}
    (hok : ∀ τ, Arg.ty τ ∈ (sg d).args i → τ.ok d) {p : Ty} {vs vs' : List (Val sg A)}
    (h : Typed Val.ty vs (((sg d).args i).map (argTy d p))) (h' : Typed Val.ty vs' (((sg d).args i').map (argTy d p)))
    (he : mk d i hi p vs = mk d i' hi' p vs') : i = i' ∧ vs = vs' := by
  unfold mk at he
  injection he with _ he
  have he : tree d i hi p vs = tree d i' hi' p vs' := cast_inj' _ he
  unfold tree at he
  injection he with h1 h2 h3
  subst h1
  refine ⟨rfl, List.ext_getElem? fun j => ?_⟩
  have h2 := eq_of_heq h2; have h3 := eq_of_heq h3
  have l := h.length; have l' := h'.length
  simp only [List.length_map] at l l'
  by_cases hj : j < ((sg d).args i).length
  · obtain ⟨v, hv, ht, hS⟩ := arg_ok hok p h ⟨j, hj⟩
    obtain ⟨w, hw, ht', _⟩ := arg_ok hok p h' ⟨j, hj⟩
    simp only at hv hw
    rw [hv, hw]
    by_cases hs : isSelf ((sg d).args i)[(⟨j, hj⟩ : Fin _)] = true
    · rw [ite_eq_left hs] at hS
      have := congrFun (congrFun h3 ⟨j, hj⟩) hs
      simp only [hv, hw, Option.getD_some] at this
      rw [to_inj hS (ht.trans ht'.symm) this]
    · rw [ite_eq_right hs] at hS
      have := congrFun h2 ⟨j, hj⟩
      simp only [hv, hw, Option.getD_some] at this
      rw [to_inj hS (ht.trans ht'.symm) this]
  · rw [List.getElem?_eq_none (by omega), List.getElem?_eq_none (by omega)]

/-! ## The standard model -/

/-- constructor c exists at type τ -/
def ConOK (sg : Nat → Decl) (c : Ctor) (τ : Ty) : Prop :=
  c.2 < (sg c.1).ctors.length ∧ (∀ σ, Arg.ty σ ∈ (sg c.1).args c.2 → σ.ok c.1) ∧
    ∃ p, τ = arrows (((sg c.1).args c.2).map (argTy c.1 p)) (.data c.1 p)

theorem con_exists (c : Ctor) (τ : Ty) : ∃ v : Val sg A, v.1 = τ ∧ ∀ (hi : c.2 < (sg c.1).ctors.length) p,
    τ = arrows (((sg c.1).args c.2).map (argTy c.1 p)) (.data c.1 p) →
    ∀ vs, Typed Val.ty vs (((sg c.1).args c.2).map (argTy c.1 p)) → vs.foldl Val.app v = mk c.1 c.2 hi p vs := by
  by_cases h : ∃ (_ : c.2 < (sg c.1).ctors.length) (p : Ty), τ = arrows (((sg c.1).args c.2).map (argTy c.1 p)) (.data c.1 p)
  · obtain ⟨hi, p, rfl⟩ := h
    obtain ⟨v, hv, ha⟩ := lamN' (ty := Val.ty) val_lam _ (.data c.1 p) (mk c.1 c.2 hi p) (fun _ _ => rfl)
    refine ⟨v, hv, fun _ p' hp vs hvs => ?_⟩
    have := (arrows_inj hp (by simp)).2
    injection this with _ hp; subst hp
    exact ha vs hvs
  · exact ⟨⟨τ, Classical.choice (Sem sg A τ).inh⟩, rfl, fun hi p hp => absurd ⟨hi, p, hp⟩ h⟩

/-- the standard model of any declarations, with any nonempty sets for the abstract types -/
noncomputable def std (sg : Nat → Decl) (A : Nat → STy) : Dom where
  U := Val sg A
  ty := Val.ty
  app := Val.app
  inh τ := ⟨⟨τ, Classical.choice (Sem sg A τ).inh⟩, rfl⟩
  app_ty := by
    rintro ⟨τ, f⟩ x a b h hx
    simp only [Val.ty] at h; subst h
    simp only [Val.app]; split <;> rfl
  lam := val_lam
  size := Val.size
  arity c := ((sg c.1).args c.2).length
  con c τ := (con_exists c τ).choose
  con_ty c τ := (con_exists c τ).choose_spec.1
  conOK := ConOK sg
  con_inj := by
    rintro ⟨d, i⟩ ⟨d', i'⟩ ts ts' ρ vs vs' ⟨hi, hok, p, hp⟩ ⟨hi', hok', p', hp'⟩ hl hl' h h' he
    rw [(con_exists (d, i) _).choose_spec.2 hi p hp vs (by rw [← (arrows_inj hp (by simpa using hl)).1]; exact h),
        (con_exists (d', i') _).choose_spec.2 hi' p' hp' vs' (by rw [← (arrows_inj hp' (by simpa using hl')).1]; exact h')] at he
    obtain ⟨e1, e2⟩ := arrows_inj hp (by simpa using hl)
    obtain ⟨e1', e2'⟩ := arrows_inj hp' (by simpa using hl')
    rw [e2] at e2'; injection e2' with a b
    simp only at a b; subst a; subst b
    rw [e1] at h; rw [e1'] at h'
    obtain ⟨r1, r2⟩ := mk_inj hok h h' he
    simp only at r1; subst r1; exact ⟨rfl, r2⟩
  con_size := by
    rintro ⟨d, i⟩ ts ρ vs v ⟨hi, hok, p, hp⟩ hl h hv
    have e1 := (arrows_inj hp (by simpa using hl)).1
    rw [e1] at h
    rw [(con_exists (d, i) _).choose_spec.2 hi p hp vs h]
    exact mk_size hi hok p h hv

/-- extensionality: functions that agree on every argument are equal -/
theorem std_ext {v w : Val sg A} {a b : Ty} (hv : v.1 = .arrow a b) (hw : w.1 = .arrow a b)
    (h : ∀ x : Val sg A, x.1 = a → v.app x = w.app x) : v = w := by
  obtain ⟨_, f⟩ := v; obtain ⟨_, g⟩ := w
  simp only at hv hw; subst hv; subst hw
  congr 1; funext x
  have := h ⟨a, x⟩ rfl
  simp only [Val.app, dite_true] at this
  injection this

/-! ## nat, bool, lists and pairs; a polymorphic definition with polymorphic recursion -/

/-- 0 nat, 1 bool, 2 lists, 3 pairs, then anything -/
def exSig (rest : Nat → Decl) : Nat → Decl
  | 0 => ⟨0, [[], [.self]], 0, by simp, by simp⟩
  | 1 => ⟨0, [[], []], 0, by simp, by simp⟩
  | 2 => ⟨1, [[], [.ty (.tv 0), .self]], 0, by simp, by simp⟩
  | 3 => ⟨2, [[.ty (.tv 0), .ty (.tv 1)]], 0, by simp, by intro j hj; match j, hj with | 0, _ => simp | 1, _ => simp⟩
  | n + 4 => rest n

def nat : Ty := .data 0 .tnil
def list (a : Ty) : Ty := .data 2 (.tcons a .tnil)
def pair (a b : Ty) : Ty := .data 3 (.tcons a (.tcons b .tnil))

/-- pr : 'a list -> 'b -> nat ; pr [] y = zero ; pr (x :: xs) y = suc (pr xs (y , y)),
    which calls pr at 'b * 'b -/
def prArgs : Nat → List Ty := fun _ => [list (.tv 0), .tv 1]
def prRes : Nat → Ty := fun _ => nat
def prDefs : List Entry :=
  [⟨0, [.tv 1], [.con (2, 0) [] (list (.tv 0)) [], .var 0], .con (0, 0) nat⟩,
   ⟨0, [.tv 0, list (.tv 0), .tv 1],
      [.con (2, 1) [.tv 0, list (.tv 0)] (list (.tv 0)) [.var 0, .var 1], .var 2],
      .app (.con (0, 1) (.arrow nat nat))
        (.app (.app (.cn 0 (.arrow (list (.tv 0)) (.arrow (pair (.tv 1) (.tv 1)) nat))) (.bv 1))
          (.app (.app (.con (3, 0) (.arrow (.tv 1) (.arrow (.tv 1) (pair (.tv 1) (.tv 1))))) (.bv 2)) (.bv 2)))⟩]

theorem pr_checked (rest A) : Ranked (std (exSig rest) A) prArgs prRes prDefs (fun _ => 0) (fun _ => 0) := by
  have c20 : ∀ θ, ConOK (exSig rest) (2, 0) ((list (.tv 0)).subst θ) := fun θ =>
    ⟨by simp [exSig], by simp [exSig, Decl.args], .tcons (θ 0) .tnil, by simp [exSig, Decl.args, arrows, list, Ty.subst]⟩
  have c21 : ∀ θ, ConOK (exSig rest) (2, 1) ((arrows [.tv 0, list (.tv 0)] (list (.tv 0))).subst θ) := fun θ =>
    ⟨by simp [exSig], by simp [exSig, Decl.args, Ty.ok], .tcons (θ 0) .tnil,
      by simp [exSig, Decl.args, arrows, list, Ty.subst, argTy, Ty.nth]⟩
  have c00 : ∀ θ, ConOK (exSig rest) (0, 0) (nat.subst θ) := fun θ =>
    ⟨by simp [exSig], by simp [exSig, Decl.args], .tnil, by simp [exSig, Decl.args, arrows, nat, Ty.subst]⟩
  have c01 : ∀ θ, ConOK (exSig rest) (0, 1) ((Ty.arrow nat nat).subst θ) := fun θ =>
    ⟨by simp [exSig], by simp [exSig, Decl.args], .tnil, by simp [exSig, Decl.args, arrows, nat, Ty.subst, argTy]⟩
  have c30 : ∀ θ, ConOK (exSig rest) (3, 0) ((Ty.arrow (.tv 1) (.arrow (.tv 1) (pair (.tv 1) (.tv 1)))).subst θ) := fun θ =>
    ⟨by simp [exSig], by simp [exSig, Decl.args, Ty.ok], .tcons (θ 1) (.tcons (θ 1) .tnil),
      by simp [exSig, Decl.args, arrows, pair, Ty.subst, argTy, Ty.nth]⟩
  constructor
  · intro en h
    rcases List.mem_cons.mp h with rfl | h
    · exact .cons (.con (ts := []) c20 rfl .nil) (.cons (.var rfl) .nil)
    · cases List.mem_singleton.mp h
      exact .cons (.con c21 rfl (.cons (.var rfl) (.cons (.var rfl) .nil))) (.cons (.var rfl) .nil)
  · intro en h
    rcases List.mem_cons.mp h with rfl | h
    · exact .con c00
    · cases List.mem_singleton.mp h
      exact .app (.con c01) (.app (.app .cn (.bv rfl)) (.app (.app (.con c30) (.bv rfl)) (.bv rfl)))
  · intro en h
    rcases List.mem_cons.mp h with rfl | h
    · simp [Pat.varsL, Pat.vars]
    · cases List.mem_singleton.mp h
      simp [Pat.varsL, Pat.vars]; omega
  · intro en h en' h' _ hov
    rcases List.mem_cons.mp h with rfl | h <;> rcases List.mem_cons.mp h' with rfl | h'
    · rfl
    · cases List.mem_singleton.mp h'; simp [Pat.overlapL, Pat.overlap] at hov
    · cases List.mem_singleton.mp h; simp [Pat.overlapL, Pat.overlap] at hov
    · cases List.mem_singleton.mp h; cases List.mem_singleton.mp h'; rfl
  · intro en h
    rcases List.mem_cons.mp h with rfl | h
    · exact .con
    · cases List.mem_singleton.mp h
      refine .app .con (.call (as := [.bv 1, _]) (i := 1) rfl ?_ rfl ⟨_, _, _, _, rfl, by simp [Pat.varsL, Pat.vars]⟩)
      intro a ha
      rcases List.mem_cons.mp ha with rfl | ha
      · exact .bv
      · cases List.mem_singleton.mp ha; exact .app (.app .con .bv) .bv
  · intro en h i hi
    rcases List.mem_cons.mp h with rfl | h
    · simp [Tm.hasTV, Pat.hasTVL, Pat.hasTV, nat, list, Ty.has, arrows, prArgs, prRes] at hi ⊢; exact .inl hi
    · cases List.mem_singleton.mp h
      simp [Tm.hasTV, Pat.hasTVL, Pat.hasTV, nat, list, pair, Ty.has, arrows, prArgs, prRes] at hi ⊢
      omega

/-- so pr has a value at every type, in every standard model, whatever the other names are -/
example (rest A) (π₀ : Names (std (exSig rest) A)) (h₀ : ∀ x τ, (std (exSig rest) A).ty (π₀ x τ) = τ) :
    ∃ π : Names (std (exSig rest) A), (∀ x, x ≠ 0 → π x = π₀ x) ∧ ∀ en ∈ prDefs, en.Holds prArgs prRes π := by
  obtain ⟨π, _, h2, h3⟩ := checked_extends (pr_checked rest A) π₀ h₀
  exact ⟨π, fun x hx => h2 x (by rintro ⟨en, hm, hf⟩; simp [prDefs] at hm; rcases hm with rfl | rfl <;> exact hx hf.symm), h3⟩

end YUP.Ext
