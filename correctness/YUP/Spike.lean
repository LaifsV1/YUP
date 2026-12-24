/-
Spike: HOL's standard semantics for YUP (types are nonempty sets, function types hold every
function, extensionally). Not imported by YUP.lean. Build: lake env lean YUP/Spike.lean
-/
namespace Spike

/-! ## A fragment of the types -/

inductive Ty where
  | nat
  | bool
  | arrow (a b : Ty)
  | pair (a b : Ty)
  | tv (i : Nat)              -- abstract type, or rigid 'a in a proof
  | data (d : Nat) (p : Ty)   -- declared datatype d with one parameter
  | par                       -- the parameter 'a, only inside declarations
  deriving DecidableEq

inductive Arg where
  | self
  | ty (τ : Ty)

/-- a declaration: its constructors, each a list of arguments -/
abbrev Decl := List (List Arg)
abbrev Sig := List Decl

def Sig.args (sg : Sig) (d c : Nat) : List Arg := (sg.getD d []).getD c []

/-! ## Datatype values: W-types. A constructor c has non-recursive arguments a : A c and
    r c recursive ones (the kids). -/

inductive W (A : Nat → Type) (r : Nat → Nat) : Type where
  | mk (c : Nat) (a : A c) (kids : Fin (r c) → W A r)

/-- the meaning of a type, given the abstract types T, the datatypes DS and the parameter P -/
@[reducible] def SemB (T : Nat → Type) (DS : Nat → Type → Type) (P : Type) : Ty → Type
  | .nat       => Nat
  | .bool      => Bool
  | .arrow a b => SemB T DS P a → SemB T DS P b
  | .pair a b  => SemB T DS P a × SemB T DS P b
  | .tv i      => T i
  | .data d p  => DS d (SemB T DS P p)
  | .par       => P

def ArgsT (S : Ty → Type) : List Arg → Type
  | []            => PUnit
  | .self :: as   => ArgsT S as
  | .ty τ :: as   => S τ × ArgsT S as

def nself : List Arg → Nat
  | []          => 0
  | .self :: as => nself as + 1
  | _ :: as     => nself as

/-- the datatypes 0 .. n-1: datatype n's arguments only use the earlier ones -/
def DSn (T : Nat → Type) (sg : Sig) : Nat → Nat → Type → Type
  | 0     => fun _ _ => PUnit
  | n + 1 => fun d P =>
      if d = n then W (fun c => ArgsT (SemB T (DSn T sg n) P) (sg.args n c)) (fun c => nself (sg.args n c))
      else DSn T sg n d P

/-- a standard model: the declarations, and a nonempty set for each abstract type -/
structure Model where
  sg  : Sig
  T   : Nat → Type
  inh : ∀ i, Nonempty (T i)

abbrev Model.DS (M : Model) : Nat → Type → Type := DSn M.T M.sg M.sg.length
abbrev Sem (M : Model) : Ty → Type := SemB M.T M.DS PUnit

/-- values: a type and an element of it. Terms stay untyped, as in Semantics.lean -/
abbrev U (M : Model) : Type := (τ : Ty) × Sem M τ

def Model.has (M : Model) (τ : Ty) (v : U M) : Prop := v.1 = τ

/-! ## Full and extensional -/

def junk (M : Model) : U M := ⟨.nat, (0 : Nat)⟩

def app {M : Model} : U M → U M → U M
  | ⟨.arrow a b, f⟩, ⟨a', x⟩ => if h : a' = a then ⟨b, f (h ▸ x)⟩ else junk M
  | _, _ => junk M

theorem app_val {M : Model} {a b : Ty} (f : Sem M (.arrow a b)) (x : Sem M a) :
    app ⟨.arrow a b, f⟩ ⟨a, x⟩ = ⟨b, f x⟩ := by
  simp only [app, dite_true]

/-- full: every Lean function between the values of a and b is a value of a -> b -/
theorem full {M : Model} {a b : Ty} (f : Sem M a → Sem M b) :
    ∃ v : U M, M.has (.arrow a b) v ∧ ∀ x : Sem M a, app v ⟨a, x⟩ = ⟨b, f x⟩ :=
  ⟨⟨.arrow a b, f⟩, rfl, fun x => app_val f x⟩

theorem sigma_eq {M : Model} {τ : Ty} {x y : Sem M τ} (h : (⟨τ, x⟩ : U M) = ⟨τ, y⟩) : x = y := by
  injection h

/-- extensional: values of a -> b that agree on every value of a are equal -/
theorem ext {M : Model} {a b : Ty} {v w : U M} (hv : M.has (.arrow a b) v) (hw : M.has (.arrow a b) w)
    (h : ∀ x, M.has a x → app v x = app w x) : v = w := by
  obtain ⟨τ, f⟩ := v; obtain ⟨τ', g⟩ := w
  simp only [Model.has] at hv hw; subst hv; subst hw
  have : f = g := funext fun x => sigma_eq (by rw [← app_val, ← app_val]; exact h ⟨a, x⟩ rfl)
  subst this; rfl

/-! ## Every type has a value (abstract types are nonempty; datatypes need a base case) -/

theorem nat_nonempty (M : Model) : Nonempty (Sem M .nat) := ⟨(0 : Nat)⟩

/-! ## [A] : forall f : nat -> nat . f zero = zero is false in every standard model -/

def zeroU (M : Model) : U M := ⟨.nat, (0 : Nat)⟩
def sucU {M : Model} : U M → U M
  | ⟨.nat, k⟩ => ⟨.nat, Nat.succ k⟩
  | v         => v

theorem A_false (M : Model) : ¬ ∀ f : U M, M.has (.arrow .nat .nat) f → app f (zeroU M) = zeroU M := by
  intro h
  have := h ⟨.arrow .nat .nat, fun (_ : Nat) => (1 : Nat)⟩ rfl
  simp only [zeroU] at this
  rw [app_val] at this
  exact Nat.succ_ne_zero 0 (sigma_eq this)

/-! ## A recursive checked definition: half, by recursion on the argument -/

def half : Nat → Nat
  | 0 => 0
  | 1 => 0
  | n + 2 => half n + 1

def halfU (M : Model) : U M := ⟨.arrow .nat .nat, half⟩

theorem half_eqs (M : Model) (n : Nat) :
    app (halfU M) (zeroU M) = zeroU M ∧
    app (halfU M) (sucU (sucU ⟨.nat, n⟩)) = sucU (app (halfU M) ⟨.nat, n⟩) := by
  refine ⟨?_, ?_⟩
  · simp only [halfU, zeroU]; rw [app_val]; rfl
  · simp only [halfU, sucU]; rw [app_val, app_val]; rfl

/-! ## A declared datatype with a function argument: box = mk of (nat -> nat) | stop,
    and 'a tree = leaf | node of 'a tree * 'a * 'a tree, with a recursive function on it -/

def boxSig : Sig := [[[.ty (.arrow .nat .nat)], []]]
def treeSig : Sig := [[[], [.self, .ty .par, .self]]]

def stdModel (sg : Sig) : Model := ⟨sg, fun _ => Nat, fun _ => ⟨0⟩⟩

/-- the datatype's values unfold to the W-type (one declaration, so no cast is left) -/
example : Sem (stdModel boxSig) (.data 0 .nat) =
    W (fun c => ArgsT (SemB (fun _ => Nat) (DSn (fun _ => Nat) boxSig 0) Nat) (boxSig.args 0 c))
      (fun c => nself (boxSig.args 0 c)) := rfl

def mkBox (f : Nat → Nat) : Sem (stdModel boxSig) (.data 0 .nat) := W.mk 0 (f, ⟨⟩) Fin.elim0
def stopBox : Sem (stdModel boxSig) (.data 0 .nat) := W.mk 1 ⟨⟩ Fin.elim0

/-- distinctness and injectivity, from the W-type -/
example : mkBox id ≠ stopBox := by intro h; injection h with h; exact absurd h (by decide)
example (f g : Nat → Nat) (h : mkBox f = mkBox g) : f = g := by
  unfold mkBox at h; injection h with _ h; exact (Prod.mk.inj h).1

/-- size of a tree at any parameter: recursion on the W-type -/
def W.size {A : Nat → Type} {r : Nat → Nat} : W A r → Nat
  | .mk _ _ kids => 1 + (List.finRange _).foldl (fun s i => s + (kids i).size) 0

/-! ## Polymorphism: a polymorphic name is a function of its type.
    Polymorphic recursion: pr : nat -> 'b -> nat, pr zero y = zero, pr (suc n) y = suc (pr n (y , y)),
    which calls pr at 'b * 'b. Its value at every type, by recursion on the number. -/

def prF (M : Model) : (n : Nat) → (σ : Ty) → Sem M σ → Nat
  | 0,     _, _ => 0
  | n + 1, σ, y => prF M n (.pair σ σ) (y, y) + 1

/-- the instance of pr at nat -> σ -> nat -/
def prU (M : Model) (σ : Ty) : U M := ⟨.arrow .nat (.arrow σ .nat), fun n y => prF M n σ y⟩

def pairU {M : Model} : U M → U M → U M
  | ⟨a, x⟩, ⟨b, y⟩ => ⟨.pair a b, (x, y)⟩

/-- the equation holds at every instance σ, using the instance at σ * σ -/
theorem pr_eq (M : Model) (σ : Ty) (n : Nat) (y : Sem M σ) :
    app (app (prU M σ) (sucU ⟨.nat, n⟩)) ⟨σ, y⟩ =
      sucU (app (app (prU M (.pair σ σ)) ⟨.nat, n⟩) (pairU ⟨σ, y⟩ ⟨σ, y⟩)) := by
  simp only [prU, sucU, pairU]
  rw [app_val, app_val, app_val, app_val]
  rfl

/-! ## leak.proof without the type-parameter rule: p : ('a -> 'a) -> nat with assumptions
    p f = 0 at nat and p f = 1 at bool (true in a standard model), and the open-typed
    c = p id, which would be c = p@nat id@nat and c = p@bool id@bool. No extension exists. -/

def pU (M : Model) (σ : Ty) : U M :=
  ⟨.arrow (.arrow σ σ) .nat, fun _ => if σ = .bool then (1 : Nat) else 0⟩
def idU (M : Model) (σ : Ty) : U M := ⟨.arrow σ σ, fun x => x⟩

theorem leak_assumptions (M : Model) :
    (∀ f, M.has (.arrow .nat .nat) f → app (pU M .nat) f = ⟨.nat, (0 : Nat)⟩) ∧
    (∀ f, M.has (.arrow .bool .bool) f → app (pU M .bool) f = ⟨.nat, (1 : Nat)⟩) := by
  refine ⟨fun f hf => ?_, fun f hf => ?_⟩ <;> obtain ⟨τ, g⟩ := f <;> simp only [Model.has] at hf <;>
    subst hf <;> simp only [pU] <;> rw [app_val] <;> rfl

theorem leak_no_extension (M : Model) :
    ¬ ∃ c : U M, c = app (pU M .nat) (idU M .nat) ∧ c = app (pU M .bool) (idU M .bool) := by
  rintro ⟨c, h1, h2⟩
  have h := leak_assumptions M
  rw [h.1 _ (rfl : (idU M .nat).1 = _)] at h1; rw [h.2 _ (rfl : (idU M .bool).1 = _)] at h2
  rw [h1] at h2; exact Nat.succ_ne_zero 0 (sigma_eq h2).symm

/-! ## Generic datatypes: the n-th declaration unfolds to its W-type by a propositional equality
    of types, so constructor values go through one cast, defined once -/

theorem DSn_self (T : Nat → Type) (sg : Sig) (n : Nat) (P : Type) :
    DSn T sg (n + 1) n P =
      W (fun c => ArgsT (SemB T (DSn T sg n) P) (sg.args n c)) (fun c => nself (sg.args n c)) := by
  simp [DSn]

theorem DSn_lt (T : Nat → Type) (sg : Sig) (n d : Nat) (h : d < n) (P : Type) :
    DSn T sg (n + 1) d P = DSn T sg n d P := by
  simp [DSn, Nat.ne_of_lt h]

/-- a later datatype using an earlier one: wrap = w of box; still unfolds by rfl on numerals -/
def wrapSig : Sig := [[[.ty (.arrow .nat .nat)], []], [[.ty (.data 0 .nat)]]]
def wrapOf (b : Sem (stdModel boxSig) (.data 0 .nat)) : Sem (stdModel wrapSig) (.data 1 .nat) :=
  W.mk 0 (b, ⟨⟩) Fin.elim0

/-- a recursive function on 'a tree at nat, by recursion on the W-type: the number of nodes -/
def leaf : Sem (stdModel treeSig) (.data 0 .nat) := W.mk 0 ⟨⟩ Fin.elim0
def node (l : Sem (stdModel treeSig) (.data 0 .nat)) (x : Nat) (r : Sem (stdModel treeSig) (.data 0 .nat)) :
    Sem (stdModel treeSig) (.data 0 .nat) :=
  W.mk 1 (x, ⟨⟩) (fun i => if i.val = 0 then l else r)

def nodes : W (fun c => ArgsT (SemB (fun _ => Nat) (DSn (fun _ => Nat) treeSig 0) Nat) (treeSig.args 0 c))
    (fun c => nself (treeSig.args 0 c)) → Nat
  | .mk 0 _ _ => 0
  | .mk 1 _ kids => nodes (kids ⟨0, by decide⟩) + 1 + nodes (kids ⟨1, by decide⟩)
  | .mk (_ + 2) _ _ => 0

example (l r : Sem (stdModel treeSig) (.data 0 .nat)) (x : Nat) :
    nodes (node l x r) = nodes l + 1 + nodes r := by
  simp [node, nodes]

end Spike

/-! # Part 2: terms, [] at every list type, type instantiation, generic datatypes -/
namespace Spike2

inductive Ty where
  | nat
  | list (a : Ty)
  | arrow (a b : Ty)
  | tv (i : Nat)              -- abstract types and rigid 'a; a model maps each to a type
  | data (d : Nat) (p : Ty)
  | par
  deriving DecidableEq

def Ty.subst (θ : Nat → Ty) : Ty → Ty
  | .nat       => .nat
  | .list a    => .list (a.subst θ)
  | .arrow a b => .arrow (a.subst θ) (b.subst θ)
  | .tv i      => θ i
  | .data d p  => .data d (p.subst θ)
  | .par       => .par

theorem Ty.subst_subst (θ θ' : Nat → Ty) : ∀ τ : Ty,
    (τ.subst θ').subst θ = τ.subst (fun i => (θ' i).subst θ)
  | .nat => rfl
  | .list a => by simp [Ty.subst, Ty.subst_subst θ θ' a]
  | .arrow a b => by simp [Ty.subst, Ty.subst_subst θ θ' a, Ty.subst_subst θ θ' b]
  | .tv _ => rfl
  | .data _ p => by simp [Ty.subst, Ty.subst_subst θ θ' p]
  | .par => rfl

inductive Arg where
  | self
  | ty (τ : Ty)

abbrev Sig := List (List (List Arg))
def Sig.args (sg : Sig) (d c : Nat) : List Arg := (sg.getD d []).getD c []
def Sig.nctors (sg : Sig) (d : Nat) : Nat := (sg.getD d []).length

inductive W (A : Nat → Type) (r : Nat → Nat) : Type where
  | mk (c : Nat) (a : A c) (kids : Fin (r c) → W A r)

/-- types over the atoms: tv j is the atom j (a nonempty set A j) -/
@[reducible] def SemB (A : Nat → Type) (DS : Nat → Type → Type) (P : Type) : Ty → Type
  | .nat       => Nat
  | .list a    => List (SemB A DS P a)
  | .arrow a b => SemB A DS P a → SemB A DS P b
  | .tv j      => A j
  | .data d p  => DS d (SemB A DS P p)
  | .par       => P

def ArgsT (S : Ty → Type) : List Arg → Type
  | []            => PUnit
  | .self :: as   => ArgsT S as
  | .ty τ :: as   => S τ × ArgsT S as

def nself : List Arg → Nat
  | []          => 0
  | .self :: as => nself as + 1
  | _ :: as     => nself as

def DSn (A : Nat → Type) (sg : Sig) : Nat → Nat → Type → Type
  | 0     => fun _ _ => PUnit
  | n + 1 => fun d P =>
      if d = n then W (fun c => ArgsT (SemB A (DSn A sg n) P) (sg.args n c)) (fun c => nself (sg.args n c))
      else DSn A sg n d P

/-- the atoms, and what each type variable stands for. Values only depend on the atoms, so
    instantiating a type variable changes θ, not the values. -/
structure Model where
  sg : Sig
  A  : Nat → Type
  θ  : Nat → Ty
  π  : Nat → Ty → (τ : Ty) × SemB A (DSn A sg sg.length) PUnit τ   -- polymorphic names: a value at each type

abbrev SemA (sg : Sig) (A : Nat → Type) : Ty → Type := SemB A (DSn A sg sg.length) PUnit
abbrev U (sg : Sig) (A : Nat → Type) : Type := (τ : Ty) × SemA sg A τ

def Model.has (M : Model) (τ : Ty) (v : U M.sg M.A) : Prop := v.1 = τ.subst M.θ

/-- terms: [] carries its type, as polymorphic names do -/
inductive Tm where
  | fv (x : Nat)
  | cn (x : Nat) (τ : Ty)    -- a polymorphic name at the instance τ
  | bv (i : Nat)
  | app (f a : Tm)
  | zero
  | suc (t : Tm)
  | nil (τ : Ty)
  | cons (a b : Tm)

variable {sg : Sig} {A : Nat → Type}

def junk : U sg A := ⟨.nat, (0 : Nat)⟩

def appU : U sg A → U sg A → U sg A
  | ⟨.arrow a b, f⟩, ⟨a', x⟩ => if h : a' = a then ⟨b, f (h ▸ x)⟩ else junk
  | _, _ => junk

def sucU : U sg A → U sg A
  | ⟨.nat, k⟩ => ⟨.nat, Nat.succ k⟩
  | _         => junk

def consU : U sg A → U sg A → U sg A
  | ⟨a, x⟩, ⟨.list a', xs⟩ => if h : a = a' then ⟨.list a', (h ▸ x) :: xs⟩ else junk
  | _, _ => junk

def Tm.eval (M : Model) (ρ e : Nat → U M.sg M.A) : Tm → U M.sg M.A
  | .fv x     => ρ x
  | .cn x τ   => M.π x (τ.subst M.θ)
  | .bv i     => e i
  | .app f a  => appU (f.eval M ρ e) (a.eval M ρ e)
  | .zero     => ⟨.nat, (0 : Nat)⟩
  | .suc t    => sucU (t.eval M ρ e)
  | .nil τ    => ⟨.list (τ.subst M.θ), ([] : List _)⟩
  | .cons a b => consU (a.eval M ρ e) (b.eval M ρ e)

/-- typing, as in Rules.lean, with ψ giving free variables their types -/
inductive Typ (ψ : Nat → Ty) : Tm → Ty → Prop where
  | var {x : Nat} : Typ ψ (.fv x) (ψ x)
  | cn {x : Nat} {τ : Ty} : Typ ψ (.cn x τ) τ
  | app {f t : Tm} {a b : Ty} : Typ ψ f (.arrow a b) → Typ ψ t a → Typ ψ (.app f t) b
  | zero : Typ ψ .zero .nat
  | suc {t : Tm} : Typ ψ t .nat → Typ ψ (.suc t) .nat
  | nil {τ : Ty} : Typ ψ (.nil τ) (.list τ)
  | cons {a b : Tm} {τ : Ty} : Typ ψ a τ → Typ ψ b (.list τ) → Typ ψ (.cons a b) (.list τ)

theorem appU_ty {v x : U sg A} {a b : Ty} (hv : v.1 = .arrow a b) (hx : x.1 = a) : (appU v x).1 = b := by
  obtain ⟨τv, fv⟩ := v; obtain ⟨τx, vx⟩ := x
  simp only at hv hx; subst hv; subst hx; simp [appU]

theorem sucU_ty {v : U sg A} (hv : v.1 = .nat) : (sucU v).1 = .nat := by
  obtain ⟨τv, k⟩ := v; simp only at hv; subst hv; rfl

theorem consU_ty {v x : U sg A} {a : Ty} (hv : v.1 = a) (hx : x.1 = .list a) : (consU v x).1 = .list a := by
  obtain ⟨τv, fv⟩ := v; obtain ⟨τx, vx⟩ := x
  simp only at hv hx; subst hv; subst hx; simp [consU]

theorem typ_sound {M : Model} {ψ : Nat → Ty} {ρ e : Nat → U M.sg M.A} (hρ : ∀ x, M.has (ψ x) (ρ x))
    (hπ : ∀ x τ, (M.π x τ).1 = τ)
    {t : Tm} {τ : Ty} (d : Typ ψ t τ) : M.has τ (t.eval M ρ e) := by
  induction d with
  | var => exact hρ _
  | @cn x τ => exact hπ x (τ.subst M.θ)
  | app _ _ ihf iht => exact appU_ty ihf iht
  | zero => rfl
  | suc _ ih => exact sucU_ty ih
  | nil => rfl
  | cons _ _ iha ihb => exact consU_ty iha ihb

/-! ## Instantiating a type variable: 'a := σ is the model with θ i := σ, and the values are the same -/

def Tm.inst (i : Nat) (σ : Ty) : Tm → Tm
  | .app f a  => .app (f.inst i σ) (a.inst i σ)
  | .suc t    => .suc (t.inst i σ)
  | .nil τ    => .nil (τ.subst (fun j => if j = i then σ else .tv j))
  | .cn x τ   => .cn x (τ.subst (fun j => if j = i then σ else .tv j))
  | .cons a b => .cons (a.inst i σ) (b.inst i σ)
  | t         => t

def Model.inst (M : Model) (i : Nat) (σ : Ty) : Model :=
  { M with θ := fun j => if j = i then σ.subst M.θ else M.θ j }

theorem subst_inst (M : Model) (i : Nat) (σ : Ty) (τ : Ty) :
    τ.subst (M.inst i σ).θ = (τ.subst (fun j => if j = i then σ else .tv j)).subst M.θ := by
  rw [Ty.subst_subst]; congr 1; funext j; by_cases h : j = i <;> simp [Model.inst, h, Ty.subst]

/-- the same values, so evaluation commutes with instantiation, also for ill-typed terms -/
theorem eval_inst (M : Model) (i : Nat) (σ : Ty) (ρ e : Nat → U M.sg M.A) :
    ∀ t : Tm, t.eval (M.inst i σ) ρ e = (t.inst i σ).eval M ρ e
  | .fv _ => rfl
  | .cn x τ => by simp only [Tm.eval, Tm.inst]; rw [subst_inst]; rfl
  | .bv _ => rfl
  | .app f a => by simp only [Tm.eval, Tm.inst]; rw [eval_inst M i σ ρ e f, eval_inst M i σ ρ e a]; rfl
  | .zero => rfl
  | .suc t => by simp only [Tm.eval, Tm.inst]; rw [eval_inst M i σ ρ e t]; rfl
  | .nil τ => by simp only [Tm.eval, Tm.inst]; rw [subst_inst]; rfl
  | .cons a b => by simp only [Tm.eval, Tm.inst]; rw [eval_inst M i σ ρ e a, eval_inst M i σ ρ e b]; rfl

/-- formulas with a quantifier and an equation -/
inductive F where
  | eq (t u : Tm)
  | all (τ : Ty) (a : F)
  | imp (a b : F)

def F.inst (i : Nat) (σ : Ty) : F → F
  | .eq t u  => .eq (t.inst i σ) (u.inst i σ)
  | .all τ a => .all (τ.subst (fun j => if j = i then σ else .tv j)) (a.inst i σ)
  | .imp a b => .imp (a.inst i σ) (b.inst i σ)

def scons {α : Type} (x : α) (e : Nat → α) : Nat → α
  | 0 => x
  | n + 1 => e n

def F.eval (M : Model) (ρ e : Nat → U M.sg M.A) : F → Prop
  | .eq t u  => t.eval M ρ e = u.eval M ρ e
  | .all τ a => ∀ x, M.has τ x → a.eval M ρ (scons x e)
  | .imp a b => a.eval M ρ e → b.eval M ρ e

/-- a formula holds in the instantiated model iff its instance holds: for every formula,
    well-typed or not, so soundness of instantiation needs no typing hypothesis -/
theorem F.eval_inst (M : Model) (i : Nat) (σ : Ty) (ρ : Nat → U M.sg M.A) :
    ∀ (a : F) (e : Nat → U M.sg M.A), a.eval (M.inst i σ) ρ e ↔ (a.inst i σ).eval M ρ e
  | .eq t u, e => by
    simp only [F.eval, F.inst]
    have h1 := Spike2.eval_inst M i σ ρ e t; have h2 := Spike2.eval_inst M i σ ρ e u
    exact ⟨fun h => h1 ▸ h2 ▸ h, fun h => h1 ▸ h2 ▸ h⟩
  | .all τ a, e => by
    simp only [F.eval, F.inst, Model.has]
    rw [subst_inst]
    exact ⟨fun h x hx => (F.eval_inst M i σ ρ a _).mp (h x hx), fun h x hx => (F.eval_inst M i σ ρ a _).mpr (h x hx)⟩
  | .imp a b, e => by simp only [F.eval, F.inst]; rw [F.eval_inst M i σ ρ a e, F.eval_inst M i σ ρ b e]

/-! ## Generic datatypes, through the one cast -/

theorem cast_inj' {α β : Type} (h : α = β) {x y : α} (hc : cast h x = cast h y) : x = y := by
  subst h; exact hc

theorem DSn_lt (n d : Nat) (h : d < n) (P : Type) : DSn A sg (n + 1) d P = DSn A sg n d P := by
  simp [DSn, Nat.ne_of_lt h]

theorem DSn_stable (d : Nat) (P : Type) : ∀ n, d < n → DSn A sg n d P = DSn A sg (d + 1) d P
  | 0, h => absurd h (Nat.not_lt_zero _)
  | n + 1, h => by
    by_cases hd : d = n
    · subst hd; rfl
    · rw [DSn_lt n d (by omega)]; exact DSn_stable d P n (by omega)

/-- the values of datatype d at parameter P are its W-type -/
theorem dataSem_eq (d : Nat) (hd : d < sg.length) (P : Type) :
    DSn A sg sg.length d P =
      W (fun c => ArgsT (SemB A (DSn A sg d) P) (sg.args d c)) (fun c => nself (sg.args d c)) := by
  rw [DSn_stable d P _ hd]; simp [DSn]

/-- a constructor of any datatype, any signature -/
def mkD (d : Nat) (hd : d < sg.length) (P : Type) (c : Nat)
    (a : ArgsT (SemB A (DSn A sg d) P) (sg.args d c)) (kids : Fin (nself (sg.args d c)) → DSn A sg sg.length d P) :
    DSn A sg sg.length d P :=
  cast (dataSem_eq d hd P).symm (W.mk c a (fun i => cast (dataSem_eq d hd P) (kids i)))

theorem mkD_inj (d : Nat) (hd : d < sg.length) (P : Type) (c : Nat) (a a' : ArgsT (SemB A (DSn A sg d) P) (sg.args d c))
    (k k' : Fin (nself (sg.args d c)) → DSn A sg sg.length d P) (h : mkD d hd P c a k = mkD d hd P c a' k') :
    a = a' ∧ k = k' := by
  unfold mkD at h
  have h' := cast_inj' _ h
  injection h' with _ ha hk
  refine ⟨ha, funext fun i => ?_⟩
  exact cast_inj' _ (congrFun hk i)

theorem mkD_distinct (d : Nat) (hd : d < sg.length) (P : Type) (c c' : Nat) (hc : c ≠ c')
    (a : ArgsT (SemB A (DSn A sg d) P) (sg.args d c)) (a' : ArgsT (SemB A (DSn A sg d) P) (sg.args d c'))
    (k : Fin (nself (sg.args d c)) → DSn A sg sg.length d P) (k' : Fin (nself (sg.args d c')) → DSn A sg sg.length d P) :
    mkD d hd P c a k ≠ mkD d hd P c' a' k' := by
  intro h; unfold mkD at h
  have h' := cast_inj' _ h
  injection h' with h''; exact hc h''

/-! ## Every type has a value, when each datatype has a constructor without recursive arguments
    whose other arguments are types with values -/

/-- τ only uses datatypes before n, and the parameter only if allowed -/
def Ty.earlier (n : Nat) : Ty → Prop
  | .nat       => True
  | .list a    => a.earlier n
  | .arrow a b => a.earlier n ∧ b.earlier n
  | .tv _      => True
  | .data d p  => d < n ∧ p.earlier n
  | .par       => True

def ArgsOK (n : Nat) : List Arg → Prop
  | []          => True
  | .self :: as => ArgsOK n as
  | .ty τ :: as => τ.earlier n ∧ ArgsOK n as

/-- the base-case rule: some constructor has no recursive argument, and the argument types are
    earlier -/
def Sig.Good (sg : Sig) : Prop :=
  ∀ d, d < sg.length → ∃ c, c < sg.nctors d ∧ nself (sg.args d c) = 0 ∧ ArgsOK d (sg.args d c)

theorem argsT_nonempty {S : Ty → Type} : ∀ (as : List Arg), (∀ τ, Arg.ty τ ∈ as → Nonempty (S τ)) →
    Nonempty (ArgsT S as)
  | [], _ => ⟨⟨⟩⟩
  | .self :: as, h => argsT_nonempty (S := S) as (fun τ hτ => h τ (List.mem_cons_of_mem _ hτ))
  | .ty τ :: as, h => by
    obtain ⟨x⟩ := h τ (List.mem_cons_self ..)
    obtain ⟨y⟩ := argsT_nonempty (S := S) as (fun τ' hτ => h τ' (List.mem_cons_of_mem _ hτ))
    exact ⟨(x, y)⟩

theorem mem_argsOK {n : Nat} : ∀ {as : List Arg} {τ : Ty}, ArgsOK n as → Arg.ty τ ∈ as → τ.earlier n
  | [], _, _, h => absurd h (List.not_mem_nil)
  | .self :: as, τ, h, hm => by
    rcases List.mem_cons.mp hm with h' | h'
    · cases h'
    · exact mem_argsOK (as := as) h h'
  | .ty τ' :: as, τ, h, hm => by
    rcases List.mem_cons.mp hm with h' | h'
    · cases h'; exact h.1
    · exact mem_argsOK h.2 h'

/-- datatypes before n have values at any parameter with values, by induction on n -/
theorem nonempty_upto (hA : ∀ j, Nonempty (A j)) (hg : sg.Good) :
    ∀ n, n ≤ sg.length → ∀ (P : Type), Nonempty P → ∀ τ : Ty, τ.earlier n → Nonempty (SemB A (DSn A sg n) P τ)
  | n, hn, P, hP, τ, hτ => by
    induction τ with
    | nat => exact ⟨(0 : Nat)⟩
    | list a _ => exact ⟨([] : List _)⟩
    | arrow a b _ ihb => obtain ⟨y⟩ := ihb hτ.2; exact ⟨fun _ => y⟩
    | tv j => exact hA j
    | par => exact hP
    | data d p ihp =>
      obtain ⟨hd, hp⟩ := hτ
      obtain ⟨x⟩ := ihp hp
      show Nonempty (DSn A sg n d _)
      have heq : DSn A sg n d (SemB A (DSn A sg n) P p) = DSn A sg (d + 1) d (SemB A (DSn A sg n) P p) :=
        DSn_stable d _ n hd
      rw [heq]; simp only [DSn, ite_true]
      obtain ⟨c, _, h0, hok⟩ := hg d (by omega)
      have ha := argsT_nonempty (S := SemB A (DSn A sg d) (SemB A (DSn A sg n) P p)) (sg.args d c)
        (fun τ' hτ' => nonempty_upto hA hg d (by omega) _ ⟨x⟩ τ' (mem_argsOK hok hτ'))
      obtain ⟨a⟩ := ha
      exact ⟨W.mk c a (fun i => by have := i.isLt; omega)⟩
termination_by n => n
decreasing_by omega

theorem nonempty (hA : ∀ j, Nonempty (A j)) (hg : sg.Good) (τ : Ty) (hτ : τ.earlier sg.length) :
    Nonempty (SemA sg A τ) :=
  nonempty_upto hA hg sg.length (Nat.le_refl _) PUnit ⟨⟨⟩⟩ τ hτ

/-! ## Declared constructors as terms: the meaning of an argument type with par := p is the
    meaning of the argument type at the parameter's meaning, by two equalities of types -/

def Ty.substPar : Ty → Ty → Ty
  | .nat,       _ => .nat
  | .list a,    p => .list (a.substPar p)
  | .arrow a b, p => .arrow (a.substPar p) (b.substPar p)
  | .tv j,      _ => .tv j
  | .data d q,  p => .data d (q.substPar p)
  | .par,       p => p

theorem semB_substPar (DS : Nat → Type → Type) (Q : Type) (p : Ty) : ∀ τ : Ty,
    SemB A DS Q (τ.substPar p) = SemB A DS (SemB A DS Q p) τ
  | .nat => rfl
  | .list a => by simp only [Ty.substPar, SemB]; rw [semB_substPar DS Q p a]
  | .arrow a b => by simp only [Ty.substPar, SemB]; rw [semB_substPar DS Q p a, semB_substPar DS Q p b]
  | .tv _ => rfl
  | .data d q => by simp only [Ty.substPar, SemB]; rw [semB_substPar DS Q p q]
  | .par => rfl

theorem semB_earlier (d : Nat) (hd : d ≤ sg.length) (P : Type) : ∀ τ : Ty, τ.earlier d →
    SemB A (DSn A sg d) P τ = SemB A (DSn A sg sg.length) P τ
  | .nat, _ => rfl
  | .list a, h => by simp only [SemB]; rw [semB_earlier d hd P a h]
  | .arrow a b, h => by simp only [SemB]; rw [semB_earlier d hd P a h.1, semB_earlier d hd P b h.2]
  | .tv _, _ => rfl
  | .data d' q, h => by
    have h1 : d' < d := h.1
    simp only [SemB]; rw [semB_earlier d hd P q h.2, DSn_stable d' _ d h1, DSn_stable d' _ sg.length (by omega)]
  | .par, _ => rfl

/-- so an argument of constructor c of d, at parameter p, has the meaning its W-type expects -/
theorem arg_sem (d : Nat) (hd : d < sg.length) (p τ : Ty) (hτ : τ.earlier d) :
    SemA sg A (τ.substPar p) = SemB A (DSn A sg d) (SemA sg A p) τ := by
  show SemB A (DSn A sg sg.length) PUnit (τ.substPar p) = _
  rw [semB_substPar, semB_earlier d (by omega) _ τ hτ]

end Spike2
