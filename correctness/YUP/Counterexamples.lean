/-
  YUP formalisation: why the side conditions are needed.

  Each example removes one condition from a rule and derives something false from
  hypotheses that are true in some model. The other steps used are ordinary YUP rules.
-/
import YUP.Soundness

namespace YUP

/-! ## The new rules still do what `we get` is for -/

def P : F := .pv 0
def Q : F := .pv 1
def neg (a : F) : F := .imp a .bot
/-- [DNE] : ∀P : prop . ((P ⇒ ⊥) ⇒ ⊥) ⇒ P -/
def DNE : F := .allP (.imp (neg (neg (.pb 0))) (.pb 0))

/-- natural_deduction_2: [DNE] at P or (P ⇒ ⊥) -/
example : D [] [] [DNE] (.imp (neg (neg (.or P (neg P)))) (.or P (neg P))) :=
  D.weGet (List.Mem.head _)
    (Inst.step (.or P (neg P)) (by simp [P, neg, F.lcT]) (by simp [P, neg, F.lcP]) Inst.id)
    (D.byH (List.Mem.head _))

/-- [P to Q] : P ⇒ Q together with [DNE] cannot prove Falsity under the new rules -/
example : ¬ D [] [] [.imp P Q, DNE] .bot := by
  apply consistent (by intro d as h; simp [Sig.decl] at h)
  let M0 : Model := { app := fun _ _ => .nil, tv := fun _ _ => True }
  let ρ0 : Nat → V := fun _ => .nil
  let v0 : Nat → Prop := fun _ => False
  refine ⟨M0, ρ0, ρ0, v0, v0, rfl, ?_, ?_⟩
  · intro x τ h; simp [lookup] at h
  · intro g hg
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hg
    rcases hg with h | h
    · subst h; simp [P, Q, F.eval, v0]
    · subst h
      intro q
      simp only [F.eval, neg, scons]
      exact fun h => Classical.byContradiction h

/-! ## The old `we get`: instantiating a hypothesis without ∀P : prop -/

/-- [P ↦ B] on a free (signature) proposition variable -/
def F.substP : F → Nat → F → F
  | .pv R,     n, B => if R = n then B else .pv R
  | .and a b,  n, B => .and (a.substP n B) (b.substP n B)
  | .or a b,   n, B => .or (a.substP n B) (b.substP n B)
  | .imp a b,  n, B => .imp (a.substP n B) (b.substP n B)
  | .all τ a,  n, B => .all τ (a.substP n B)
  | .ex τ a,   n, B => .ex τ (a.substP n B)
  | .allP a,   n, B => .allP (a.substP n B)
  | a,         _, _ => a

/-- hypotheses, ⊤R and ⊃L, plus the old rule (on any hypothesis, substituting everywhere) -/
inductive DOld : List F → F → Prop where
  | byH  {Γ : List F} {a : F} : a ∈ Γ → DOld Γ a
  | topR {Γ : List F} : DOld Γ .top
  | impE {Γ : List F} {a b : F} : DOld Γ (.imp a b) → DOld Γ a → DOld Γ b
  | weGet {Γ : List F} {a : F} (n : Nat) (B : F) : DOld Γ a → DOld Γ (a.substP n B)

/-- from [P to Q] : P ⇒ Q alone, the old rule proves Falsity ... -/
example : DOld [.imp P Q] .bot := by
  have h1 : DOld [.imp P Q] (.imp .top Q) := DOld.weGet 0 .top (DOld.byH (List.Mem.head _))
  have h2 : DOld [.imp P Q] (.imp .top .bot) := DOld.weGet 1 .bot h1
  exact DOld.impE h2 DOld.topR

/-- ... although [P to Q] is true when P is false -/
example (M : Model) (ρ e : Nat → V) : Holds M ρ e (fun _ => False) (fun _ => False) [.imp P Q] := by
  intro g hg
  simp only [List.mem_cons, List.not_mem_nil, or_false] at hg
  subst hg; simp [P, Q, F.eval]

/-! ## (∀prop R) without the freshness condition -/

inductive DNoFreshP : List F → F → Prop where
  | byH  {Γ : List F} {a : F} : a ∈ Γ → DNoFreshP Γ a
  | allPR {Γ : List F} {a : F} (R : Nat) : DNoFreshP Γ (a.openP 0 (.pv R)) → DNoFreshP Γ (.allP a)
  | weGet {Γ : List F} {a : F} (B : F) : DNoFreshP Γ (.allP a) → DNoFreshP Γ (a.openP 0 B)

/-- with [q] : Q in scope (true when Q is true), ∀Q : prop . Q, instantiated to Falsity -/
example : DNoFreshP [Q] .bot :=
  DNoFreshP.weGet (a := .pb 0) .bot (DNoFreshP.allPR 1 (DNoFreshP.byH (List.Mem.head _)))

/-! ## (∀R) without the freshness condition (the capture bug) -/

inductive DNoFreshT : List F → F → Prop where
  | byH  {Γ : List F} {a : F} : a ∈ Γ → DNoFreshT Γ a
  | allR {Γ : List F} {τ : Ty} {a : F} (y : Nat) :
      DNoFreshT Γ (a.openT 0 (.fv y)) → DNoFreshT Γ (.all τ a)

/-- with [h] : y = zero in scope, the rule without freshness proves ∀ x : nat . x = zero ... -/
example : DNoFreshT [.eq (.fv 0) .zero .nat] (.all .nat (.eq (.bv 0) .zero .nat)) :=
  DNoFreshT.allR 0 (DNoFreshT.byH (List.Mem.head _))

/-- ... which is false where y = zero is true -/
example (M : Model) (e : Nat → V) :
    Holds M (fun _ => .n 0) e (fun _ => False) (fun _ => False) [.eq (.fv 0) .zero .nat] ∧
    ¬ (F.all .nat (.eq (.bv 0) .zero .nat)).eval M (fun _ => .n 0) e (fun _ => False) (fun _ => False) := by
  constructor
  · intro g hg
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hg
    subst hg; rfl
  · intro h
    have := h (.n 1) ⟨1, rfl⟩
    simp [F.eval, Tm.eval, scons] at this

/-! ## Datatypes need a constructor without recursive arguments

  `stream = cons of stream` has no values, so induction proves anything about streams.
  This is not unsound (no model gives a value to a variable s : stream), but a harmless-looking
  signature s : stream would let Falsity be proven, so the checker rejects such declarations. -/

/-- stream = cons of stream -/
def streamSig : Sig := [⟨0, [[.self]]⟩]
def stream : Ty := .data 0 .tnil

theorem streamSig_wf : streamSig.WF := by
  intro d as h τ hτ
  cases d with
  | zero => simp [streamSig, Sig.decl] at h; subst h; simp at hτ
  | succ => simp [streamSig, Sig.decl] at h

/-- with s : stream, Falsity: by induction ∀ x : stream . Falsity, then at s -/
example : D streamSig [(0, stream)] [] .bot := by
  have hlen : ∀ c, c < (streamSig.decl 0).ctors.length → c = 0 := by
    intro c hc; simp [streamSig, Sig.decl] at hc; omega
  have hind : D streamSig [(0, stream)] [] (.all stream .bot) := by
    refine D.indData (fun _ => [1]) ?_ ?_ ?_ ?_
    · intro c hc; rw [hlen c hc]; rfl
    · intro c _; simp
    · intro c _ x hx; simp at hx; subst hx; simp [fvsTL, F.fvsT]
    · intro c hc; rw [hlen c hc]
      exact D.botL (by simp [ihs, streamSig, Sig.args, Sig.decl, F.openT])
  refine D.label hind (D.allL (t := .fv 0) (List.Mem.head _) (Typ.infer (Typ.var rfl)) ?_)
  exact D.botL (by simp [F.openT])

/-- ... and no model gives s a value -/
example (M : Model) (hM : M.sig = streamSig) (ρ : Nat → V) : ¬ Respects M [(0, stream)] ρ := by
  intro hρ
  have hs := hρ 0 stream rfl
  refine has_data_elim M hs (fun _ => False) ?_
  intro c args hc hargs
  have : c = 0 := by rw [hM] at hc; simp [streamSig, Sig.decl] at hc; omega
  subst this
  rw [hM] at hargs
  simp only [streamSig, Sig.args, Sig.decl] at hargs
  cases hargs with
  | cons r _ => exact r

/-! ## A constructor without recursive arguments gives the datatype a value -/

theorem exists_args (M : Model) (d : Nat) (ps : Ty) : ∀ as : List Arg,
    (∀ a ∈ as, ∃ w, M.has (Arg.type d ps a) w) →
    ∃ ws, Forall2 (fun a w => M.has (Arg.type d ps a) w) as ws := by
  intro as
  induction as with
  | nil => intro _; exact ⟨[], .nil⟩
  | cons a as ih =>
    intro h
    obtain ⟨w, hw⟩ := h a (List.mem_cons_self ..)
    obtain ⟨ws, hws⟩ := ih (fun b hb => h b (List.mem_cons_of_mem _ hb))
    exact ⟨w :: ws, .cons hw hws⟩

/-- if constructor c has no recursive argument and its other arguments' types have values,
    the datatype has a value -/
theorem data_inhabited (M : Model) (hwf : M.sig.WF) {d c : Nat} (ps : Ty)
    (hc : c < (M.sig.decl d).ctors.length) (hself : Arg.self ∉ M.sig.args d c)
    (hty : ∀ τ, Arg.ty τ ∈ M.sig.args d c → ∃ w, M.has (τ.subst ps) w) :
    ∃ v, M.has (.data d ps) v := by
  obtain ⟨ws, hws⟩ := exists_args M d ps _ (fun a ha => by
    cases a with
    | self => exact absurd ha hself
    | ty τ => exact hty τ ha)
  exact ⟨_, has_con M hwf ps ws hc hws⟩

/-! ## Consistency with a datatype: a model where trees have values -/

/-- tree = leaf | node of tree * nat * tree -/
def treeSig : Sig := [⟨0, [[], [.self, .ty .nat, .self]]⟩]
def tree : Ty := .data 0 .tnil

theorem treeSig_wf : treeSig.WF := by
  intro d as h τ hτ
  cases d with
  | zero =>
    simp [treeSig, Sig.decl] at h
    rcases h with h | h <;> subst h <;> simp at hτ
    subst hτ; trivial
  | succ => simp [treeSig, Sig.decl] at h

/-- applying a constructor adds the argument, up to its arity; anything else gives nil -/
def treeApp : V → V → V
  | .con d c args, x => if args.length < (treeSig.args d c).length then .con d c (args ++ [x]) else .nil
  | _,             _ => .nil

def treeModel : Model where
  app := treeApp
  tv := fun _ _ => True
  sig := treeSig
  app_con := by intro d c args x h; simp [treeApp, h]

/-- leaf is a tree -/
theorem leaf_has : treeModel.has tree (.con 0 0 []) :=
  has_con treeModel treeSig_wf .tnil [] (by simp [treeModel, treeSig, Sig.decl])
    (by simp [treeModel, treeSig, Sig.args, Sig.decl]; exact .nil)

/-- with a variable t : tree and the true hypothesis ∀ t : tree . t = t, Falsity cannot be proven -/
theorem tree_consistent :
    ¬ D treeSig [(0, tree)] [.all tree (.eq (.bv 0) (.bv 0) tree)] .bot := by
  apply consistent treeSig_wf
  let ρ0 : Nat → V := fun _ => .con 0 0 []
  let v0 : Nat → Prop := fun _ => False
  refine ⟨treeModel, ρ0, ρ0, v0, v0, rfl, ?_, ?_⟩
  · intro x τ h
    simp only [lookup] at h
    split at h
    · cases h; exact leaf_has
    · simp at h
  · intro g hg
    simp only [List.mem_cons, List.not_mem_nil, or_false] at hg
    subst hg
    intro x _
    rfl

/-! ## Distinctness and injectivity -/

/-- zero = suc n => Falsity, for a variable n : nat -/
example : D [] [(0, .nat)] [] (.imp (.eq .zero (.suc (.fv 0)) .nat) .bot) :=
  .distinct .zero .suc (by decide) (.infer .zero) (.infer (.suc (.infer (.var rfl))))

/-- the variables l x r l' x' r' of a tree example: l, r, l', r' : tree and x, x' : nat -/
def treeCtx : Ctx := [(0, tree), (1, .nat), (2, tree), (3, tree), (4, .nat), (5, tree)]

theorem node_typ (l x r : Nat) (hl : lookup treeCtx l = some tree) (hx : lookup treeCtx x = some .nat)
    (hr : lookup treeCtx r = some tree) :
    Typ treeSig treeCtx false (apps (.con 0 1) [.fv l, .fv x, .fv r]) tree :=
  .infer (.app (.app (.app (.con (ps := .tnil) (by decide))
    (.infer (.var hl))) (.infer (.var hx))) (.infer (.var hr)))

/-- leaf = node l x r => Falsity -/
example : D treeSig treeCtx []
    (.imp (.eq (apps (.con 0 0) []) (apps (.con 0 1) [.fv 0, .fv 1, .fv 2]) tree) .bot) :=
  .distinct (.con rfl) (.con rfl) (by decide)
    (.infer (.con (ps := .tnil) (by decide))) (node_typ 0 1 2 rfl rfl rfl)

/-- node l x r = node l' x' r' => x = x' -/
example : D treeSig treeCtx []
    (.imp (.eq (apps (.con 0 1) [.fv 0, .fv 1, .fv 2]) (apps (.con 0 1) [.fv 3, .fv 4, .fv 5]) tree)
      (.eq (.fv 1) (.fv 4) .nat)) :=
  .inject (.con rfl) (.con rfl) (node_typ 0 1 2 rfl rfl rfl) (node_typ 3 4 5 rfl rfl rfl)
    (.leaf (by simp))

/-- node l x r = node l' x' r' => l = l' and x = x' and r = r' -/
example : D treeSig treeCtx []
    (.imp (.eq (apps (.con 0 1) [.fv 0, .fv 1, .fv 2]) (apps (.con 0 1) [.fv 3, .fv 4, .fv 5]) tree)
      (.and (.and (.eq (.fv 0) (.fv 3) tree) (.eq (.fv 1) (.fv 4) .nat)) (.eq (.fv 2) (.fv 5) tree))) :=
  .inject (.con rfl) (.con rfl) (node_typ 0 1 2 rfl rfl rfl) (node_typ 3 4 5 rfl rfl rfl)
    (.and (.and (.leaf (by simp)) (.leaf (by simp))) (.leaf (by simp)))

end YUP
