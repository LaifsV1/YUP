/-
  YUP formalisation: the rules of the notes on examples.

  `E_unique`: a `Definitions` entry defines at most one function in one way, up to renaming its type parameters.
  `pr_checked_file`, `pr_no_unchecked`: a file with a polymorphic recursive function is checked.
  `clash`: an equation about one instance of f that contradicts a definition of f proves Falsity (`clash_file`).
  `apart`: when their patterns do not overlap, no arguments match both. They can still contradict each
  other, when a right side calls f: `apart_false`. `one_type_assumed`: an equation at one type is an assumption.
  `indPair`: induction on pairs, as in Section 7, is the rule `ind`.
  `File.Defines.checked`: the conditions can be checked on the entries as they are written, and `smaller_iff`: condition
  (3) is computed by `callsB`. `fib_checked`, `sorted_checked`, `last_checked`: recursive calls on suc n and y :: ys.
  `same_unchecked`, `larger_unchecked`, `nil_unchecked`: calls that are not on a smaller part. `part_iff`: an argument
  is a part when they have the same type and are equal without the types of their constructors.
  `shadow_unchecked`: a hidden variable breaks condition 1.
  `merge_unsound`: using one name for f at 'a (one type) and at nat proves something false.
-/
import YUP.Files
import YUP.WellTyped
import YUP.CongruencePoly
namespace YUP.Ext

/-! ## An entry defines one function -/

mutual
def Pat.inst (σ : Nat → Ty) : Pat → Pat
  | .var i => .var i
  | .con c ts ρ ps => .con c (ts.map (Ty.subst σ)) (ρ.subst σ) (Pat.instL σ ps)
def Pat.instL (σ : Nat → Ty) : List Pat → List Pat
  | [] => []
  | p :: ps => p.inst σ :: Pat.instL σ ps
end

def Entry.inst (σ : Nat → Ty) (en : Entry) : Entry := ⟨en.f, en.Δ.map (Ty.subst σ), Pat.instL σ en.ps, en.rhs.inst σ⟩

mutual
theorem Pat.tm_inst (σ) : ∀ p : Pat, p.tm.inst σ = (p.inst σ).tm
  | .var _ => rfl
  | .con c ts ρ ps => by simp only [Pat.tm, Pat.inst, inst_apps, Pat.tmL_inst σ ps, Tm.inst, subst_arrows]
theorem Pat.tmL_inst (σ) : ∀ ps : List Pat, (Pat.tmL ps).map (Tm.inst σ) = Pat.tmL (Pat.instL σ ps)
  | [] => rfl
  | p :: ps => by simp only [Pat.tmL, Pat.instL, List.map_cons, Pat.tm_inst σ p, Pat.tmL_inst σ ps]
end

mutual
theorem PTy.inst {S : File} {Δ} {σ : Nat → Ty} (hσ : ∀ i, S.type (σ i)) : ∀ {p τ}, PTy S Δ p τ → PTy S (Δ.map (Ty.subst σ)) (p.inst σ) (τ.subst σ)
  | _, _, .var h => .var (by simp [h])
  | _, _, .con h hl hs => .con (by rw [← subst_arrows]; exact h.subst hσ) (by simpa using hl) (hs.inst hσ)
theorem PTyL.inst {S : File} {Δ} {σ : Nat → Ty} (hσ : ∀ i, S.type (σ i)) : ∀ {ps ts}, PTyL S Δ ps ts →
    PTyL S (Δ.map (Ty.subst σ)) (Pat.instL σ ps) (ts.map (Ty.subst σ))
  | _, _, .nil => .nil
  | _, _, .cons h hs => .cons (h.inst hσ) (hs.inst hσ)
end

/-- the first symbol of a term, and its arguments -/
def Tm.hd : Tm → Tm
  | .app a _ => a.hd
  | t => t
def Tm.as : Tm → List Tm
  | .app a b => a.as ++ [b]
  | _ => []

theorem hd_apps : ∀ (as : List Tm) (h : Tm), (apps h as).hd = h.hd
  | [], _ => rfl
  | a :: as, h => hd_apps as (.app h a)
theorem as_apps : ∀ (as : List Tm) (h : Tm), (apps h as).as = h.as ++ as
  | [], h => by simp [apps]
  | a :: as, h => by simpa [Tm.as, apps] using as_apps as (.app h a)

mutual
theorem PTy.inj {S : File} {Δ Δ'} : ∀ {p q τ τ'}, PTy S Δ p τ → PTy S Δ' q τ' → p.tm = q.tm → p = q
  | _, _, _, _, .var _, .var _, h => by simp only [Pat.tm, Tm.bv.injEq] at h; rw [h]
  | _, _, _, _, .var _, .con _ _ _, h => by have := congrArg Tm.hd h; simp [Pat.tm, hd_apps, Tm.hd] at this
  | _, _, _, _, .con _ _ _, .var _, h => by have := congrArg Tm.hd h; simp [Pat.tm, hd_apps, Tm.hd] at this
  | _, _, _, _, .con _ hl hs, .con _ hl' hs', h => by
    have h1 := congrArg Tm.hd h
    have h2 := congrArg Tm.as h
    simp only [Pat.tm, hd_apps, Tm.hd, Tm.con.injEq] at h1
    simp only [Pat.tm, as_apps, Tm.as, List.nil_append] at h2
    obtain ⟨rfl, h1⟩ := h1
    obtain ⟨rfl, rfl⟩ := arrows_inj h1 (hl.trans hl'.symm)
    rw [hs.inj hs' h2]
theorem PTyL.inj {S : File} {Δ Δ'} : ∀ {ps qs ts ts'}, PTyL S Δ ps ts → PTyL S Δ' qs ts' → Pat.tmL ps = Pat.tmL qs → ps = qs
  | _, _, _, _, .nil, .nil, _ => rfl
  | _, _, _, _, .nil, .cons _ _, h => by simp [Pat.tmL] at h
  | _, _, _, _, .cons _ _, .nil, h => by simp [Pat.tmL] at h
  | _, _, _, _, .cons h hs, .cons h' hs', e => by
    simp only [Pat.tmL, List.cons.injEq] at e; rw [h.inj h' e.1, hs.inj hs' e.2]
end

/-- the quantifiers of a proposition, and what is under them -/
def F.strip : F → List Ty × F
  | .all t a => (a.strip.1 ++ [t], a.strip.2)
  | a => ([], a)

theorem strip_alls : ∀ (Δ : List Ty) (a : F), (alls Δ a).strip = (a.strip.1 ++ Δ, a.strip.2)
  | [], _ => by simp [alls]
  | t :: Δ, a => by rw [alls, strip_alls Δ]; simp [F.strip]

theorem alls_inst (σ) : ∀ (Δ : List Ty) (a : F), (alls Δ a).inst σ = alls (Δ.map (Ty.subst σ)) (a.inst σ)
  | [], _ => rfl
  | t :: Δ, a => by rw [alls, alls_inst σ Δ]; rfl

/-- what the j-th entry defines is determined, up to renaming type parameters -/
theorem E_unique {S : File} {j en en₀} (h : S.E j en) (h₀ : S.defs[j]? = some (en₀.prop S))
    (hp : PTyL S en₀.Δ en₀.ps (S.args en₀.f)) :
    ∃ r : Nat → Nat, (∀ i i', r i = r i' → i = i') ∧ en.inst (renTy r) = en₀ ∧
      (en.prop S).inst (renTy r) = en₀.prop S ∧ (arrows (S.args en.f) (S.res en.f)).subst (renTy r) = arrows (S.args en.f) (S.res en.f) := by
  obtain ⟨⟨r, hr, hj⟩, _, hps, _⟩ := h
  have e₀ := Option.some.inj (hj.symm.trans h₀)
  have e := congrArg F.strip (Option.some.inj (hj.symm.trans h₀))
  simp only [Entry.prop, alls_inst, strip_alls, F.inst, F.strip, List.nil_append, Prod.mk.injEq, F.eq.injEq,
    Entry.lhs, inst_apps, Tm.inst, Pat.tmL_inst] at e
  obtain ⟨e1, e2, e3, _⟩ := e
  have h1 := congrArg Tm.hd e2
  have h2 := congrArg Tm.as e2
  simp only [hd_apps, Tm.hd, Tm.cn.injEq] at h1
  simp only [as_apps, Tm.as, List.nil_append] at h2
  have h3 := (hps.inst fun _ => .tv trivial).inj hp h2
  refine ⟨r, hr, ?_, e₀, by rw [h1.2, h1.1]⟩
  cases en; cases en₀
  simp only [Entry.inst, Entry.mk.injEq] at *
  exact ⟨h1.1, e1, h3, e3⟩

/-! Renaming type parameters does not matter to the conditions -/

mutual
theorem Pat.count_inst (σ i) : ∀ p : Pat, (p.inst σ).count i = p.count i
  | .var _ => rfl
  | .con _ _ _ ps => by simp only [Pat.inst, Pat.count, Pat.countL_inst σ i ps]
theorem Pat.countL_inst (σ i) : ∀ ps : List Pat, Pat.countL i (Pat.instL σ ps) = Pat.countL i ps
  | [] => rfl
  | p :: ps => by simp only [Pat.instL, Pat.countL, Pat.count_inst σ i p, Pat.countL_inst σ i ps]
end

mutual
theorem Pat.overlap_inst (σ σ') : ∀ p q : Pat, (p.inst σ).overlap (q.inst σ') ↔ p.overlap q
  | .var _, .var _ | .var _, .con _ _ _ _ | .con _ _ _ _, .var _ => by simp [Pat.inst, Pat.overlap]
  | .con _ _ _ ps, .con _ _ _ qs => by simp only [Pat.inst, Pat.overlap, Pat.overlapL_inst σ σ' ps qs]
theorem Pat.overlapL_inst (σ σ') : ∀ ps qs : List Pat, Pat.overlapL (Pat.instL σ ps) (Pat.instL σ' qs) ↔ Pat.overlapL ps qs
  | [], [] | [], _ :: _ | _ :: _, [] => by simp [Pat.instL, Pat.overlapL]
  | p :: ps, q :: qs => by simp only [Pat.instL, Pat.overlapL, Pat.overlap_inst σ σ' p q, Pat.overlapL_inst σ σ' ps qs]
end

theorem instL_get (σ) : ∀ (ps : List Pat) (k : Nat), (Pat.instL σ ps)[k]? = ps[k]?.map (Pat.inst σ)
  | [], _ => by simp [Pat.instL]
  | _ :: _, 0 => by simp [Pat.instL]
  | _ :: ps, k + 1 => by simpa [Pat.instL] using instL_get σ ps k

theorem instL_map (σ) : ∀ ps : List Pat, Pat.instL σ ps = ps.map (Pat.inst σ)
  | [] => rfl
  | p :: ps => by simp only [Pat.instL, List.map_cons, instL_map σ ps]

theorem Tm.occ_inst (σ g) : ∀ t : Tm, (t.inst σ).occ g ↔ t.occ g
  | .bv _ | .cn _ _ | .con _ _ => Iff.rfl
  | .app a b => by simp only [Tm.inst, Tm.occ, Tm.occ_inst σ g a, Tm.occ_inst σ g b]

/-! ## f : 'a -> nat ;  [f def] : ∀ x : 'a . f x = zero ;  [f nat] : ∀ x : nat . f x = suc zero -/

theorem apart {D : Dom} {en i : Entry} {ts ts' : List Ty} (h : PTL D en.Δ en.ps ts) (h' : PTL D i.Δ i.ps ts')
    (hno : ¬ Pat.overlapL en.ps i.ps) {θ θ' : Nat → Ty} {e e' : Nat → D.U} (he : EnvOK θ en.Δ e) (he' : EnvOK θ' i.Δ e') :
    Pat.valL D θ e en.ps ≠ Pat.valL D θ' e' i.ps :=
  fun hv => hno (matchL_overlap he he' _ _ h h' hv)

def zero : Tm := .con (0, 0) nat
def suc (t : Tm) : Tm := .app (.con (0, 1) (.arrow nat nat)) t
def fAt (τ : Ty) (t : Tm) : Tm := .app (.cn 0 (.arrow τ nat)) t
def fDef : F := .all (.tv 0) (.eq (fAt (.tv 0) (.bv 0)) zero nat)
def fNat : F := .all nat (.eq (fAt nat (.bv 0)) (suc zero) nat)

theorem zero_at (rest) : ConAt (exSig rest) (0, 0) nat :=
  ⟨by simp [exSig], .tnil, .nil, by simp [exSig, cargs, Decl.args, arrows, nat]⟩
theorem suc_at (rest) : ConAt (exSig rest) (0, 1) (.arrow nat nat) :=
  ⟨by simp [exSig], .tnil, .nil, by simp [exSig, cargs, Decl.args, arrows, nat, argTy]⟩

/-- the files with nat, bool, lists, pairs and the declarations `rest`, the signature f : τ and the entries as -/
def exFile (rest : Nat → Decl) (τ : Ty) (as : List F) : File :=
  ⟨exSig rest, fun x => if x = 0 then some τ else none, fun _ => False, as.map fun a => ⟨a, false⟩⟩

/-- the two entries prove Falsity -/
theorem clash (rest) : Dv (exFile rest (.arrow (.tv 0) nat) [fDef, fNat]) [] [] [] .bot := by
  generalize hS : exFile rest (.arrow (.tv 0) nat) [fDef, fNat] = S
  have hdt : S.dt = exSig rest := by rw [← hS]; rfl
  have hn : S.type nat := by rw [File.type, hdt]; exact .data trivial (by exact .nil)
  have hz : Tp S [] [] zero nat := .con (hdt ▸ zero_at rest)
  have hs : Tp S [] [] (suc zero) nat := .app (.con (hdt ▸ suc_at rest)) hz
  have tn : ∀ _ : Nat, S.type nat := fun _ => .data trivial (by rw [hdt]; exact .nil)
  have hf : Tp S [] [] (fAt nat zero) nat :=
    .app (.inst (x := 0) (τ := .arrow (.tv 0) nat) (fun _ => nat) (by rw [← hS]; rfl) tn) hz
  have h1 : Hyp S [] (fDef.inst fun _ => nat) := .entry (it := ⟨fDef, false⟩) _ (by rw [← hS]; simp [exFile]) tn
  have h2 : Hyp S (.eq (fAt nat zero) zero nat :: []) (fNat.inst fun _ => nat) :=
    .entry (it := ⟨fNat, false⟩) _ (by rw [← hS]; simp [exFile]) tn
  refine .allL (t := zero) (a := .eq (fAt nat (.bv 0)) zero nat) (τ := nat) h1 hz ?_
  refine .allL (t := zero) (a := .eq (fAt nat (.bv 0)) (suc zero) nat) (τ := nat) h2 hz ?_
  refine .label (a := .eq zero (suc zero) nat) (.eq hn hz hs) (.byEq [(fAt nat zero, zero), (fAt nat zero, suc zero)] ?_ hz hs ?_) ?_
  · intro p hp
    rcases List.mem_cons.mp hp with rfl | hp
    · exact ⟨nat, .hypothesis (.tail _ (.head _)), hf, hz⟩
    · cases List.mem_singleton.mp hp; exact ⟨nat, .hypothesis (.head _), hf, hs⟩
  · intro A h
    exact (h _ (.head _)).symm.trans (h _ (.tail _ (.head _)))
  · exact .label (.imp (.eq hn hz hs) .bot) (.distinct (c := (0, 0)) (d := (0, 1)) (ts := []) (us := [zero]) (by simp) (by rw [hdt]; rfl) (by rw [hdt]; rfl) hz hs)
      (.impL (.hypothesis (.head _)) (.byH (.hypothesis (.tail _ (.head _)))) (.botL (.hypothesis (.head _))))

/-- a file that proves Falsity: ⊢ Γ₀ and `ProvesFalsity` can hold together, when the assumptions are false -/
def clashFile (rest : Nat → Decl) : File := { exFile rest (.arrow (.tv 0) nat) [] with ents := [⟨fDef, false⟩, ⟨fNat, false⟩, ⟨.bot, true⟩] }

theorem clash_file (rest) : Ok (clashFile rest) (clashFile rest).ents ∧ (clashFile rest).ProvesFalsity := by
  refine ⟨?_, by simp [File.ProvesFalsity, clashFile]⟩
  have hz : ∀ l Δ, Tp { clashFile rest with ents := l } [] Δ zero nat := fun _ _ => .con (zero_at rest)
  have ty : ∀ l, File.type { clashFile rest with ents := l } nat := fun _ => .data trivial (by exact .nil)
  have h1 : Ok (clashFile rest) ([] ++ [⟨fDef, false⟩]) := .definition .nil
    (.all (.tv trivial) (.eq (ty _) (.app (.inst (x := 0) (τ := .arrow (.tv 0) nat) (fun i => .tv i) rfl fun _ => .tv trivial) (.bv rfl)) (hz _ _)))
  have h2 : Ok (clashFile rest) ([⟨fDef, false⟩] ++ [⟨fNat, false⟩]) := .definition h1
    (.all (ty _) (.eq (ty _) (.app (.inst (x := 0) (τ := .arrow (.tv 0) nat) (fun _ => nat) rfl fun _ => ty _) (.bv rfl))
      (.app (.con (suc_at rest)) (hz _ _))))
  exact .theorem h2 .bot (clash rest)

/-- an equation about f at nat is an assumption, such as ∀ n : nat . f n = suc (f n) for f : 'a -> nat -/
theorem one_type_assumed (rest) (r : Tm) :
    (exFile rest (.arrow (.tv 0) nat) [.all nat (.eq (fAt nat (.bv 0)) r nat)]).Assm 0 (.all nat (.eq (fAt nat (.bv 0)) r nat)) := by
  refine ⟨rfl, ?_⟩
  rintro ⟨en, ⟨⟨s, _, hj⟩, hsig, _⟩, _⟩
  have hf : en.f = 0 := by
    apply Classical.byContradiction; intro h; exact hsig (by simp [exFile, h])
  have e := congrArg F.strip (Option.some.inj hj)
  simp only [Entry.prop, alls_inst, strip_alls, F.inst, F.strip, Prod.mk.injEq, F.eq.injEq, Entry.lhs, inst_apps] at e
  have h1 := congrArg Tm.hd e.2.1
  rw [hd_apps] at h1
  simp [fAt, Tm.hd, Tm.inst, hf, File.args, File.res, exFile, Ty.args, Ty.res, arrows, Ty.subst, renTy, nat] at h1

/-- forall x : 'b . forall x : 'a . f x = zero : the first x is hidden, and is not in the arguments of f -/
def shadow : Entry := ⟨0, [.tv 0, .tv 1], [.var 0], zero⟩

theorem shadow_unchecked {S : File} {j} (h : S.E j shadow) : ¬ S.Checked 0 := by
  intro hc
  have := hc.c1 j shadow h rfl 1 (by simp [shadow])
  simp [shadow, Pat.countL, Pat.count] at this

/-! ## Two equations that do not overlap and contradict each other -/

/-- f (x :: l) y = suc (f l y) at every type and f [] y = f (zero :: []) y at nat, for f : 'a list -> 'a -> nat,
    as values: with F for f at nat, this gives F [] y = suc (F [] y) -/
theorem apart_false (rest A) (F : (std (exSig rest) A).U) (hF : (std (exSig rest) A).ty F = .arrow (list nat) (.arrow nat nat)) :
    let D := std (exSig rest) A
    let sc := fun n => D.app (D.con (0, 1) (.arrow nat nat)) n
    let ap := fun l y => D.app (D.app F l) y
    ∀ (cons : D.U → D.U → D.U) (nil z : D.U), D.ty nil = list nat → D.ty z = nat →
      (∀ x l y, D.ty x = nat → D.ty l = list nat → D.ty y = nat → ap (cons x l) y = sc (ap l y)) →
      ¬ ∀ y, D.ty y = nat → ap nil y = ap (cons z nil) y := by
  intro D sc ap cons nil z hn hz h1 h2
  have e : ap nil z = sc (ap nil z) := (h2 z hz).trans (h1 z nil z hz hn hz)
  have ht : D.ty (ap nil z) = nat := D.app_ty (D.app_ty hF hn) hz
  have ok : D.conOK (0, 1) (arrows [nat] nat) :=
    ⟨by simp [exSig], by simp [exSig, Decl.args], .tnil, by simp [exSig, Decl.args, arrows, nat, argTy]⟩
  have hl := D.con_size (c := (0, 1)) (vs := [ap nil z]) ok (by simp [D, std, exSig, Decl.args]) (.cons ht .nil) (.head _)
  have e' := congrArg D.size e
  simp only [List.foldl, arrows] at hl
  exact Nat.lt_irrefl _ (e' ▸ hl)

/-! ## Why f at 'a and f at nat need different names -/

/-- in some standard model f at 'a and f at nat are different: merging them proves something false -/
theorem merge_unsound (rest A) : ∃ π : Names (std (exSig rest) A), Good' π ∧
    ¬ ∀ θ e, (Tm.cn 0 (.arrow (.tv 0) nat)).eval _ π θ e = (Tm.cn 0 (.arrow nat nat)).eval _ π θ e := by
  obtain ⟨π, h⟩ := names_exist (std (exSig rest) A)
  refine ⟨π, h, fun hall => ?_⟩
  have e := hall (fun _ => .arrow nat nat) (fun _ => π 0 nat)
  have := (h 0 _).symm.trans ((congrArg (std (exSig rest) A).ty e).trans (h 0 _))
  simp [Ty.subst, nat] at this

/-! ## Why M ⊨ A is about types without type parameters

  [two] : ∃ x : 'a . ∃ y : 'a . (x = y : 'a) ⊃ Falsity is true where no type has only one element. Lean also gives values
  to type parameters and to lists of types, which are not types, and has one value for them: at these, [two] is false. -/

def two : F := .ex (.tv 0) (.ex (.tv 0) (.imp (.eq (.bv 1) (.bv 0) (.tv 0)) .bot))

/-- a file whose types all have two elements: nat, bool, lists and pairs, other declared types like nat, and abstract
    types with the elements of bool -/
def twoSig : Nat → Decl := exSig fun _ => ⟨0, [[], [.self]], 0, by simp, by simp⟩
noncomputable abbrev twoDom : Dom := std twoSig fun _ => ⟨Bool, fun _ => 0, ⟨true⟩⟩

theorem twoSig_ok : ∀ d, DeclOK twoSig d := by
  intro d i τ h
  match d, i with
  | 0, 0 | 0, 1 | 0, _ + 2 | 1, 0 | 1, 1 | 1, _ + 2 | 2, 0 | 2, _ + 2 | 3, _ + 1 | _ + 4, 0 | _ + 4, 1 | _ + 4, _ + 2 =>
    simp [twoSig, exSig, Decl.args] at h
  | 2, 1 => simp [twoSig, exSig, Decl.args] at h; subst h; exact .tv (by simp [twoSig, exSig])
  | 3, 0 => simp [twoSig, exSig, Decl.args] at h; rcases h with rfl | rfl <;> exact .tv (by simp [twoSig, exSig])

/-- two constructors give two values -/
theorem two_ctors (d : Nat) (p : Ty) (h : 1 < (twoSig d).ctors.length) :
    ∃ x y : twoDom.U, twoDom.ty x = .data d p ∧ twoDom.ty y = .data d p ∧ x ≠ y := by
  have hwf := wf_of twoSig_ok
  have hD := std_ok hwf fun _ => ⟨Bool, fun _ => 0, ⟨true⟩⟩
  obtain ⟨vs, hv⟩ := fill twoDom (cargs twoSig d 0 p)
  obtain ⟨ws, hw⟩ := fill twoDom (cargs twoSig d 1 p)
  refine ⟨_, _, apps_ty (twoDom.con_ty (d, 0) _) hv, apps_ty (twoDom.con_ty (d, 1) _) hw, fun e => ?_⟩
  have := (twoDom.con_inj (conOK_at hD hwf (by omega) p) (conOK_at hD hwf h p) (by rw [hD.arity]; simp [cargs])
    (by rw [hD.arity]; simp [cargs]) hv hw e).1
  simp at this

theorem two_values : ∀ {τ : Ty}, TyOK twoSig (fun _ => True) (fun _ => False) τ →
    ∃ x y : twoDom.U, twoDom.ty x = τ ∧ twoDom.ty y = τ ∧ x ≠ y
  | _, .abs (i := i) => ⟨⟨.abs i, true⟩, ⟨.abs i, false⟩, rfl, rfl, fun e => by injection e with _ e; exact absurd e Bool.noConfusion⟩
  | _, .arrow (a := a) (b := b) _ hb => by
    obtain ⟨x, y, hx, hy, hne⟩ := two_values hb
    obtain ⟨f, hf, h1⟩ := twoDom.lam a b (fun _ => x) fun _ _ => hx
    obtain ⟨g, hg, h2⟩ := twoDom.lam a b (fun _ => y) fun _ _ => hy
    obtain ⟨z, hz⟩ := twoDom.inh a
    exact ⟨f, g, hf, hg, fun e => hne (by rw [← h1 z hz, ← h2 z hz, e])⟩
  | _, .data (d := 0) (p := p) _ _ => two_ctors 0 p (by simp [twoSig, exSig])
  | _, .data (d := 1) (p := p) _ _ => two_ctors 1 p (by simp [twoSig, exSig])
  | _, .data (d := 2) (p := p) _ _ => two_ctors 2 p (by simp [twoSig, exSig])
  | _, .data (d := 3) _ (.cons (p := a) ha (.cons (p := b) hb .nil)) => by
    have hwf := wf_of twoSig_ok
    have hD := std_ok hwf fun _ => ⟨Bool, fun _ => 0, ⟨true⟩⟩
    obtain ⟨x, y, hx, hy, hne⟩ := two_values ha
    obtain ⟨z, hz⟩ := twoDom.inh b
    have ok := conOK_at (d := 3) (i := 0) hD hwf (by simp [twoSig, exSig]) (.tcons a (.tcons b .tnil))
    have e : cargs twoSig 3 0 (.tcons a (.tcons b .tnil)) = [a, b] := by simp [cargs, twoSig, exSig, Decl.args, argTy, Ty.subst, Ty.nth]
    rw [e] at ok
    have hv : Typed twoDom.ty [x, z] [a, b] := .cons hx (.cons hz .nil)
    have hw : Typed twoDom.ty [y, z] [a, b] := .cons hy (.cons hz .nil)
    refine ⟨_, _, apps_ty (twoDom.con_ty (3, 0) _) hv, apps_ty (twoDom.con_ty (3, 0) _) hw, fun e => hne ?_⟩
    have := (twoDom.con_inj ok ok rfl rfl hv hw e).2
    exact (List.cons.inj this).1
  | _, .data (d := n + 4) (p := p) _ _ => two_ctors (n + 4) p (by simp [twoSig, exSig])

theorem two_true (π : Names twoDom) (tr v) : Valid twoSig twoDom π tr v two := by
  intro θ hθ e ep
  obtain ⟨x, y, hx, hy, hne⟩ := two_values (hθ 0)
  exact ⟨x, hx, y, hy, hne⟩

/-- at a type parameter it is false, in every standard model -/
theorem two_false (sg A) (π : Names (std sg A)) (tr v e ep) : ¬ two.eval (std sg A) π .tv tr v e ep := by
  rintro ⟨⟨t, x⟩, hx, ⟨t', y⟩, hy, hn⟩
  change t = .tv 0 at hx; change t' = .tv 0 at hy
  subst hx; subst hy
  exact hn rfl

/-! ## A whole file, with polymorphic recursion -/

/-- pr : 'a list -> 'b -> nat ; pr [] y = zero ; pr (x :: xs) y = suc (pr xs (y , y)) (Standard.lean) -/
def prFile (rest : Nat → Decl) : File :=
  let S := exFile rest (.arrow (list (.tv 0)) (.arrow (.tv 1) nat)) []
  exFile rest (.arrow (list (.tv 0)) (.arrow (.tv 1) nat)) (prDefs.map (Entry.prop S))

def pr0 : Entry := prDefs[0]
def pr1 : Entry := prDefs[1]

theorem nil_at (rest) : ConAt (exSig rest) (2, 0) (list (.tv 0)) :=
  ⟨by simp [exSig], .tcons (.tv 0) .tnil, .cons (.tv trivial) .nil, by simp [exSig, cargs, Decl.args, arrows, list]⟩
theorem cons_at (rest) : ConAt (exSig rest) (2, 1) (arrows [.tv 0, list (.tv 0)] (list (.tv 0))) :=
  ⟨by simp [exSig], .tcons (.tv 0) .tnil, .cons (.tv trivial) .nil,
    by simp [exSig, cargs, Decl.args, arrows, list, argTy, Ty.subst, Ty.nth]⟩
theorem pair_at (rest) : ConAt (exSig rest) (3, 0) (.arrow (.tv 1) (.arrow (.tv 1) (pair (.tv 1) (.tv 1)))) :=
  ⟨by simp [exSig], .tcons (.tv 1) (.tcons (.tv 1) .tnil), .cons (.tv trivial) (.cons (.tv trivial) .nil),
    by simp [exSig, cargs, Decl.args, arrows, pair, argTy, Ty.subst, Ty.nth]⟩

theorem pr0_ps (rest) : PTyL (prFile rest) pr0.Δ pr0.ps ((prFile rest).args 0) :=
  .cons (.con (ts := []) (nil_at rest) rfl .nil) (.cons (.var rfl) .nil)
theorem pr1_ps (rest) : PTyL (prFile rest) pr1.Δ pr1.ps ((prFile rest).args 0) :=
  .cons (.con (cons_at rest) rfl (.cons (.var rfl) (.cons (.var rfl) .nil))) (.cons (.var rfl) .nil)

theorem pr_E0 (rest) : (prFile rest).E 0 pr0 := by
  refine ⟨⟨id, fun _ _ h => h, ?_⟩, by simp [prFile, exFile, pr0, prDefs], pr0_ps rest, .con (zero_at rest)⟩
  rfl
theorem pr_E1 (rest) : (prFile rest).E 1 pr1 := by
  refine ⟨⟨id, fun _ _ h => h, rfl⟩, by simp [prFile, exFile, pr1, prDefs], pr1_ps rest, ?_⟩
  refine .app (.con (suc_at rest)) (.app (.app ?_ (.bv rfl)) (.app (.app (.con (pair_at rest)) (.bv rfl)) (.bv rfl)))
  exact .inst (x := 0) (τ := .arrow (list (.tv 0)) (.arrow (.tv 1) nat)) (fun i => if i = 0 then .tv 0 else pair (.tv 1) (.tv 1)) rfl
    fun i => by split <;> first | exact .tv trivial | exact .data trivial (.cons (.tv trivial) (.cons (.tv trivial) .nil))

/-! A definition in the file is one of the two, up to renaming -/

theorem Tm.apps_hd_as : ∀ t : Tm, apps t.hd t.as = t
  | .bv _ | .cn _ _ | .con _ _ => rfl
  | .app a b => by
    have := Tm.apps_hd_as a
    simp only [Tm.hd, Tm.as, apps, List.foldl_append, List.foldl] at this ⊢; rw [this]

theorem Tm.hd_inst (σ) : ∀ t : Tm, (t.inst σ).hd = t.hd.inst σ
  | .bv _ | .cn _ _ | .con _ _ => rfl
  | .app a _ => Tm.hd_inst σ a
theorem Tm.as_inst (σ) : ∀ t : Tm, (t.inst σ).as = t.as.map (Tm.inst σ)
  | .bv _ | .cn _ _ | .con _ _ => rfl
  | .app a b => by simp only [Tm.inst, Tm.as, Tm.as_inst σ a, List.map_append, List.map]

/-! ### Condition 3 can be computed, and does not depend on the names of the type parameters -/

/-- V ⊢_{f,k} h as, where `args` are the arguments of t so far: this is how the checker can look for calls -/
def callsB (S : File) (f n k : Nat) (V : List Tm) : Tm → List Tm → Bool
  | .bv _, _ => true
  | .con _ _, _ => true
  | .cn g _, as => if g = f then decide (n ≤ as.length ∧ ∃ t ∈ (as.take n)[k]?, t ∈ V) else (S.sig g).isSome
  | .app t u, as => callsB S f n k V u [] && callsB S f n k V t (u :: as)

theorem Calls.apps {S : File} {f n k V} : ∀ (as : List Tm) {h : Tm}, Calls S f n k V h → (∀ a ∈ as, Calls S f n k V a) →
    Calls S f n k V (apps h as)
  | [], _, hh, _ => hh
  | a :: as, _, hh, ha => Calls.apps as (.app hh (ha a (.head _))) fun b hb => ha b (.tail _ hb)

theorem callsB_calls {S : File} {f n k V} : ∀ (t : Tm) (as : List Tm), callsB S f n k V t as = true →
    (∀ a ∈ as, Calls S f n k (· ∈ V) a) → Calls S f n k (· ∈ V) (apps t as)
  | .bv _, as, _, ha => .apps as .var ha
  | .con _ _, as, _, ha => .apps as .con ha
  | .cn g τ, as, h, ha => by
    by_cases e : g = f
    · subst e
      simp only [callsB, ite_true, decide_eq_true_eq] at h
      obtain ⟨hl, t, h1, h2⟩ := h
      rw [show YUP.Ext.apps (.cn g τ) as = YUP.Ext.apps (YUP.Ext.apps (.cn g τ) (as.take n)) (as.drop n) by
        simp only [YUP.Ext.apps, ← List.foldl_append, List.take_append_drop]]
      exact .apps _ (.call (by simp [hl]) h1 h2 fun a h => ha a (List.mem_of_mem_take h)) fun a h => ha a (List.mem_of_mem_drop h)
    · simp only [callsB, e, ite_false, Option.isSome_iff_ne_none] at h
      exact .apps as (.name h e) ha
  | .app t u, as, h, ha => by
    simp only [callsB, Bool.and_eq_true] at h
    have hu := callsB_calls u [] h.1 (by simp)
    exact callsB_calls t (u :: as) h.2 fun a hm => (List.mem_cons.mp hm).elim (fun e => e ▸ hu) (ha a)

theorem calls_callsB {S : File} {f n k V} {t : Tm} (h : Calls S f n k (· ∈ V) t) : ∀ as, callsB S f n k V t as = true := by
  induction h with
  | var | con => intro _; rfl
  | name h1 h2 => intro _; simp only [callsB, h2, ite_false]; exact Option.isSome_iff_ne_none.mpr h1
  | app _ _ iht ihu => intro as; simp only [callsB, ihu, iht, Bool.and_self]
  | @call τ ts t hl hk ht _ ih =>
    intro as
    have go : ∀ (us : List Tm) (h : Tm), (∀ u ∈ us, callsB S f n k V u [] = true) →
        callsB S f n k V h (us ++ as) = true → callsB S f n k V (YUP.Ext.apps h us) as = true := by
      intro us
      induction us with
      | nil => exact fun _ _ h => h
      | cons u us ih' =>
        intro h hu hh
        exact ih' (.app h u) (fun v hv => hu v (.tail _ hv)) (by
          simp only [callsB, hu u (.head _), Bool.true_and]; exact hh)
    refine go ts _ (fun u hu => ih u hu []) ?_
    simp only [callsB, ite_true, decide_eq_true_eq]
    subst hl
    exact ⟨by simp, t, by simpa using hk, ht⟩

theorem calls_iff {S : File} {f n k V t} : Calls S f n k (· ∈ V) t ↔ callsB S f n k V t [] = true :=
  ⟨fun h => calls_callsB h [], fun h => callsB_calls t [] h (by simp)⟩

/-- sub(p_k) as terms; none when there is no p_k -/
def parts (ps : List Pat) (k : Nat) : List Tm := match ps[k]? with | some p => p.sub.map Pat.tm | none => []

theorem mem_parts {ps : List Pat} {k t} : t ∈ parts ps k ↔ Smaller ps k t := by
  unfold parts Smaller; cases ps[k]? <;> simp [eq_comm]

/-- condition 3 for one entry, as a computation -/
theorem smaller_iff {S : File} {f n k ps t} : Calls S f n k (Smaller ps k) t ↔ callsB S f n k (parts ps k) t [] = true := by
  rw [← calls_iff, show (· ∈ parts ps k) = Smaller ps k from funext fun _ => propext mem_parts]

theorem ren_inj {r : Nat → Nat} (hr : ∀ i i', r i = r i' → i = i') : ∀ a b : Ty, a.subst (renTy r) = b.subst (renTy r) → a = b := by
  intro a
  induction a with
  | tv i => intro b h; cases b <;> simp only [Ty.subst, renTy, Ty.tv.injEq, reduceCtorEq] at h; rw [hr _ _ h]
  | abs | tnil => intro b h; cases b <;> simp_all [Ty.subst, renTy]
  | arrow a b iha ihb | tcons a b iha ihb =>
    intro c h; cases c <;> simp only [Ty.subst, renTy, Ty.arrow.injEq, Ty.tcons.injEq, reduceCtorEq] at h
    rw [iha _ h.1, ihb _ h.2]
  | data d p ih =>
    intro c h; cases c <;> simp only [Ty.subst, renTy, Ty.data.injEq, reduceCtorEq] at h
    rw [h.1, ih _ h.2]

theorem Tm.inst_inj {r : Nat → Nat} (hr : ∀ i i', r i = r i' → i = i') : ∀ t u : Tm, t.inst (renTy r) = u.inst (renTy r) → t = u := by
  intro t
  induction t with
  | bv i => intro u h; cases u <;> simp_all [Tm.inst]
  | cn x τ | con x τ =>
    intro u h; cases u <;> simp only [Tm.inst, Tm.cn.injEq, Tm.con.injEq, reduceCtorEq] at h
    rw [h.1, ren_inj hr _ _ h.2]
  | app a b iha ihb =>
    intro u h; cases u <;> simp only [Tm.inst, Tm.app.injEq, reduceCtorEq] at h
    rw [iha _ h.1, ihb _ h.2]

mutual
theorem Pat.sub_inst (σ) : ∀ p : Pat, (p.inst σ).sub = p.sub.map (Pat.inst σ)
  | .var _ => rfl
  | .con _ _ _ ps => by simp only [Pat.inst, Pat.sub, List.map_append, Pat.subL_inst σ ps, ← instL_map σ ps]
theorem Pat.subL_inst (σ) : ∀ ps : List Pat, Pat.subL (Pat.instL σ ps) = (Pat.subL ps).map (Pat.inst σ)
  | [] => rfl
  | p :: ps => by simp only [Pat.instL, Pat.subL, List.map_append, Pat.sub_inst σ p, Pat.subL_inst σ ps]
end

theorem smaller_inst {r : Nat → Nat} (hr : ∀ i i', r i = r i' → i = i') {ps k} {t : Tm}
    (h : Smaller (Pat.instL (renTy r) ps) k (t.inst (renTy r))) : Smaller ps k t := by
  obtain ⟨p', hp, q', hq, ht⟩ := h
  rw [instL_get, Option.map_eq_some_iff] at hp
  obtain ⟨p, hp, rfl⟩ := hp
  rw [Pat.sub_inst, List.mem_map] at hq
  obtain ⟨q, hq, rfl⟩ := hq
  exact ⟨p, hp, q, hq, Tm.inst_inj hr _ _ (ht.trans (Pat.tm_inst _ q).symm)⟩

theorem Calls.of_inst {S : File} {f n k σ} {V V' : Tm → Prop} (hV : ∀ t : Tm, V (t.inst σ) → V' t) {u : Tm}
    (h : Calls S f n k V u) : ∀ t : Tm, t.inst σ = u → Calls S f n k V' t := by
  induction h with
  | var => intro t e; cases t <;> simp [Tm.inst] at e; exact .var
  | con => intro t e; cases t <;> simp [Tm.inst] at e; exact .con
  | name h1 h2 =>
    intro t e; cases t <;> simp only [Tm.inst, Tm.cn.injEq, reduceCtorEq] at e
    obtain ⟨rfl, _⟩ := e; exact .name h1 h2
  | app _ _ iha ihb =>
    intro t e; cases t <;> simp only [Tm.inst, Tm.app.injEq, reduceCtorEq] at e
    exact .app (iha _ e.1) (ihb _ e.2)
  | @call τ ts u hl hk hu _ ih =>
    intro t e
    have h1 := congrArg Tm.hd e; have h2 := congrArg Tm.as e
    rw [Tm.hd_inst, hd_apps] at h1; rw [Tm.as_inst, as_apps] at h2
    simp only [Tm.as, List.nil_append] at h2
    subst h2
    rw [← Tm.apps_hd_as t]
    generalize ht : t.hd = g at h1
    cases g <;> simp only [Tm.hd, Tm.inst, Tm.cn.injEq, reduceCtorEq] at h1
    obtain ⟨rfl, _⟩ := h1
    simp only [List.getElem?_map, Option.map_eq_some_iff] at hk
    obtain ⟨b, h1, rfl⟩ := hk
    exact .call (by simpa using hl) h1 (hV b hu) (fun a ha => ih _ (List.mem_map_of_mem ha) a rfl)

theorem Ty.has_ren (r : Nat → Nat) (i) : ∀ τ : Ty, τ.has i → (τ.subst (renTy r)).has (r i)
  | .tv j, h => by simp only [Ty.has] at h; subst h; rfl
  | .abs _, h => h.elim
  | .arrow a b, h => h.imp (Ty.has_ren r i a) (Ty.has_ren r i b)
  | .data _ p, h => Ty.has_ren r i p h
  | .tnil, h => h.elim
  | .tcons a b, h => h.imp (Ty.has_ren r i a) (Ty.has_ren r i b)

theorem Ty.has_of_ren (r : Nat → Nat) (i) : ∀ τ : Ty, (τ.subst (renTy r)).has i → ∃ i', τ.has i' ∧ r i' = i
  | .tv j, h => ⟨j, rfl, h⟩
  | .abs _, h | .tnil, h => h.elim
  | .arrow a b, h | .tcons a b, h => by
    rcases h with h | h
    · obtain ⟨i', h1, h2⟩ := Ty.has_of_ren r i a h; exact ⟨i', .inl h1, h2⟩
    · obtain ⟨i', h1, h2⟩ := Ty.has_of_ren r i b h; exact ⟨i', .inr h1, h2⟩
  | .data _ p, h => Ty.has_of_ren r i p h

theorem Tm.hasTV_ren (r : Nat → Nat) (i) : ∀ t : Tm, t.hasTV i → (t.inst (renTy r)).hasTV (r i)
  | .bv _, h => h.elim
  | .cn _ τ, h | .con _ τ, h => Ty.has_ren r i τ h
  | .app a b, h => h.imp (Tm.hasTV_ren r i a) (Tm.hasTV_ren r i b)

theorem F.hasTV_ren (r : Nat → Nat) (i) (a : F) : a.hasTV i → (a.inst (renTy r)).hasTV (r i) := by
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb => exact fun h => h.imp iha ihb
  | eq t u τ => exact fun h => h.imp (Tm.hasTV_ren r i t) (Or.imp (Tm.hasTV_ren r i u) (Ty.has_ren r i τ))
  | all τ a ih | ex τ a ih => exact fun h => h.imp (Ty.has_ren r i τ) ih
  | allP a ih => exact ih
  | tp t => exact Tm.hasTV_ren r i t
  | _ => exact id

mutual
theorem Pat.overlap_symm : ∀ p q : Pat, p.overlap q → q.overlap p
  | .var _, .var _, _ | .var _, .con _ _ _ _, _ | .con _ _ _ _, .var _, _ => by simp [Pat.overlap]
  | .con _ _ _ ps, .con _ _ _ qs, h => by simp only [Pat.overlap] at h ⊢; exact ⟨h.1.symm, Pat.overlapL_symm ps qs h.2⟩
theorem Pat.overlapL_symm : ∀ ps qs : List Pat, Pat.overlapL ps qs → Pat.overlapL qs ps
  | [], [], _ | [], _ :: _, _ | _ :: _, [], _ => by simp [Pat.overlapL]
  | p :: ps, q :: qs, h => by simp only [Pat.overlapL] at h ⊢; exact ⟨Pat.overlap_symm p q h.1, Pat.overlapL_symm ps qs h.2⟩
end

theorem F.inst_tv (a : F) : a.inst Ty.tv = a := by
  induction a <;> simp_all [F.inst, Tm.inst_tv, subst_tv]

/-- the entries es of Γ all define functions -/
structure File.Defines (S : File) (es : List Entry) : Prop where
  defs : S.defs = es.map (Entry.prop S)
  ok   : ∀ en ∈ es, S.sig en.f ≠ none ∧ PTyL S en.Δ en.ps (S.args en.f) ∧ Tp S [] en.Δ en.rhs (S.res en.f)

theorem File.Defines.E {S : File} {es} (h : S.Defines es) {j en} (hj : es[j]? = some en) : S.E j en :=
  ⟨⟨id, fun _ _ h => h, by rw [h.defs, List.getElem?_map, hj]; simp only [Option.map]; rw [show renTy id = Ty.tv from rfl, F.inst_tv]⟩,
    h.ok en (List.mem_of_getElem? hj)⟩

/-- what is in E_f is one of the entries es, up to renaming type parameters -/
theorem File.Defines.cases {S : File} {es} (h : S.Defines es) {j en} (hE : S.E j en) :
    ∃ en₀, es[j]? = some en₀ ∧ en₀.f = en.f ∧ ∃ r : Nat → Nat, (∀ i i', r i = r i' → i = i') ∧ en.inst (renTy r) = en₀ ∧
      (en.prop S).inst (renTy r) = en₀.prop S ∧
      (arrows (S.args en.f) (S.res en.f)).subst (renTy r) = arrows (S.args en.f) (S.res en.f) := by
  have hj := E_lt hE
  rw [h.defs, List.length_map] at hj
  have h1 : es[j]? = some es[j] := List.getElem?_eq_getElem hj
  obtain ⟨r, a, b, c, d⟩ := E_unique hE (en₀ := es[j]) (by rw [h.defs, List.getElem?_map, h1]; rfl)
    (h.ok _ (List.getElem_mem hj)).2.1
  exact ⟨es[j], h1, (congrArg Entry.f b).symm, r, a, b, c, d⟩

/-- **The conditions of (checked) can be checked on the entries as they are written**; rk is an order of the functions, for (4) -/
theorem File.Defines.checked {S : File} {es f} (h : S.Defines es) (k : Nat) (rk : Nat → Nat) (ne : ∃ en ∈ es, en.f = f)
    (c1 : ∀ en ∈ es, en.f = f → ∀ i, i < en.Δ.length → Pat.countL i en.ps = 1)
    (c2 : es.Pairwise fun en en' => en.f = f → en'.f = f → ¬ Pat.overlapL en.ps en'.ps)
    (c3 : ∀ en ∈ es, en.f = f → callsB S f (S.args f).length k (parts en.ps k) en.rhs [] = true)
    (c4 : ∀ en ∈ es, ∀ en' ∈ es, en.rhs.occ en'.f → en'.f ≠ en.f → rk en'.f < rk en.f)
    (c5 : ∀ en ∈ es, en.f = f → ∀ i, (en.prop S).hasTV i → (arrows (S.args f) (S.res f)).has i) : S.Checked f where
  ne := by
    obtain ⟨en, hm, hf⟩ := ne
    obtain ⟨j, hj⟩ := List.getElem?_of_mem hm
    exact ⟨j, en, h.E hj, hf⟩
  c1 j en hE hf i hi := by
    obtain ⟨en₀, hj, hf', r, _, rfl, _⟩ := h.cases hE
    have := c1 _ (List.mem_of_getElem? hj) hf i (by simpa [Entry.inst] using hi)
    rwa [Entry.inst, Pat.countL_inst] at this
  c2 j en j' en' hE hf hE' hf' hne ho := by
    obtain ⟨en₀, hj, _, r, _, rfl, _⟩ := h.cases hE
    obtain ⟨en₁, hj', _, r', _, rfl, _⟩ := h.cases hE'
    rw [List.pairwise_iff_getElem] at c2
    obtain ⟨l, e⟩ := List.getElem?_eq_some_iff.mp hj
    obtain ⟨l', e'⟩ := List.getElem?_eq_some_iff.mp hj'
    rcases Nat.lt_or_gt_of_ne hne with lt | lt
    · have := c2 j j' l l' lt; rw [e, e'] at this
      exact this hf hf' ((Pat.overlapL_inst _ _ _ _).mpr ho)
    · have := c2 j' j l' l lt; rw [e, e'] at this
      exact this hf' hf ((Pat.overlapL_inst _ _ _ _).mpr (Pat.overlapL_symm _ _ ho))
  c3 := ⟨k, fun j en hE hf => by
    obtain ⟨en₀, hj, _, r, hr, rfl, _⟩ := h.cases hE
    exact Calls.of_inst (fun t ht => smaller_inst hr ht) (smaller_iff.mpr (c3 _ (List.mem_of_getElem? hj) hf)) _ rfl⟩
  c4 := by
    have lt : ∀ {f g}, S.Rhd f g → rk g < rk f := by
      rintro _ _ ⟨j, en, hE, rfl, hg, hne, j', en', hE', rfl⟩
      obtain ⟨en₀, hj, _, r, _, rfl, _⟩ := h.cases hE
      obtain ⟨en₁, hj', _, r', _, rfl, _⟩ := h.cases hE'
      exact c4 (en.inst _) (List.mem_of_getElem? hj) (en'.inst _) (List.mem_of_getElem? hj') ((Tm.occ_inst _ _ _).mpr hg) hne
    intro hc
    have : ∀ {f g}, Relation.TransGen S.Rhd f g → rk g < rk f := by
      intro f g hc
      induction hc with
      | single h => exact lt h
      | tail _ h ih => exact Nat.lt_trans (lt h) ih
    exact Nat.lt_irrefl _ (this hc)
  c5 j en hE hf i hi := by
    obtain ⟨en₀, hj, _, r, hr, _, e, et⟩ := h.cases hE
    subst hf
    obtain rfl := ‹en.inst (renTy r) = en₀›
    have h1 := c5 _ (List.mem_of_getElem? hj) rfl (r i) (e ▸ F.hasTV_ren r i _ hi)
    rw [← et] at h1
    obtain ⟨i', h2, h3⟩ := Ty.has_of_ren r (r i) _ h1
    exact hr _ _ h3 ▸ h2

/-- pr is checked, so the rule (checked) is not empty: also with a recursive call at another type -/
theorem pr_defines (rest) : (prFile rest).Defines prDefs where
  defs := rfl
  ok en h := by
    rcases List.mem_cons.mp h with rfl | h
    · exact (pr_E0 rest).2
    · cases List.mem_singleton.mp h; exact (pr_E1 rest).2

theorem pr_f {rest j en} (h : (prFile rest).E j en) : en.f = 0 := by
  apply Classical.byContradiction; intro h0; exact h.2.1 (by simp [prFile, exFile, h0])

theorem pr_checked_file (rest) : (prFile rest).Checked 0 := by
  refine (pr_defines rest).checked 0 (fun _ => 0) ⟨pr0, .head _, rfl⟩ ?_ ?_ ?_ ?_ ?_ <;>
    simp only [prDefs, List.forall_mem_cons, List.not_mem_nil, false_implies, implies_true, and_true]
  · decide
  · simp [Pat.overlapL, Pat.overlap]
  · exact ⟨fun _ => rfl, fun _ => rfl⟩
  · simp
  · simp [Entry.prop, Entry.lhs, alls, F.hasTV, Tm.hasTV, Ty.has, apps, Pat.tmL, Pat.tm, arrows,
      prFile, exFile, File.args, File.res, Ty.args, Ty.res, list, nat, pair]
    exact ⟨fun i h => by omega, fun i h => by omega⟩

/-- and no definition in the file is unchecked -/
theorem pr_no_unchecked (rest) (f) : ¬ (prFile rest).Unchecked f := by
  rintro ⟨⟨j, en, h, rfl⟩, hn⟩
  exact hn (pr_f h ▸ pr_checked_file rest)

/-! ## Recursive calls on any smaller part: fib, sorted and last -/

theorem File.Defines.not_checked {S : File} {es en} (h : S.Defines es) (hm : en ∈ es)
    (hc : ∀ k, callsB S en.f (S.args en.f).length k (parts en.ps k) en.rhs [] = false) : ¬ S.Checked en.f := by
  intro hd
  obtain ⟨j, hj⟩ := List.getElem?_of_mem hm
  obtain ⟨k, hk⟩ := hd.c3
  have := smaller_iff.mp (hk j en (h.E hj) rfl)
  rw [hc k] at this; cases this

/-- the file with nat, bool, lists, pairs and the declarations `rest`, the signature sig, and the definitions es -/
def defFile (rest : Nat → Decl) (sig : Nat → Option Ty) (es : List Entry) : File :=
  ⟨exSig rest, sig, fun _ => False, es.map fun en => ⟨en.prop ⟨exSig rest, sig, fun _ => False, []⟩, false⟩⟩

theorem defFile_defs (rest sig es) : (defFile rest sig es).defs = es.map (Entry.prop (defFile rest sig es)) := by
  simp only [File.defs, defFile, List.filter_map, List.map_map]
  rw [List.filter_eq_self.mpr (by simp)]; rfl

/-! Patterns and terms of the examples -/

def bool : Ty := .data 1 .tnil
def zeroP : Pat := .con (0, 0) [] nat []
def sucP (p : Pat) : Pat := .con (0, 1) [nat] nat [p]
def nilP (τ : Ty) : Pat := .con (2, 0) [] (list τ) []
def consP (τ : Ty) (p q : Pat) : Pat := .con (2, 1) [τ, list τ] (list τ) [p, q]
def nil (τ : Ty) : Tm := .con (2, 0) (list τ)
def cons (τ : Ty) (a b : Tm) : Tm := .app (.app (.con (2, 1) (.arrow τ (.arrow (list τ) (list τ)))) a) b
def tt : Tm := .con (1, 0) bool
def call1 (f : Nat) (a τ : Ty) (t : Tm) : Tm := .app (.cn f (.arrow a τ)) t
def call2 (f : Nat) (a b τ : Ty) (t u : Tm) : Tm := .app (.app (.cn f (.arrow a (.arrow b τ))) t) u

section Typing
variable {rest : Nat → Decl} {sig : Nat → Option Ty} {es : List Entry} {Δ : List Ty} {a b τ : Ty} {t u : Tm} {p q : Pat}

theorem tp_zero : Tp (defFile rest sig es) [] Δ zero nat := .con (zero_at rest)
theorem tp_suc (h : Tp (defFile rest sig es) [] Δ t nat) : Tp (defFile rest sig es) [] Δ (suc t) nat := .app (.con (suc_at rest)) h
theorem tp_tt : Tp (defFile rest sig es) [] Δ tt bool :=
  .con ⟨by simp [defFile, exSig], .tnil, .nil, by simp [defFile, exSig, cargs, Decl.args, arrows, bool]⟩
/-- τ is a type, for the declarations of the examples -/
abbrev exTy (rest : Nat → Decl) (τ : Ty) : Prop := TyOK (exSig rest) (fun _ => True) (fun _ => True) τ
theorem ty_nat : exTy rest nat := .data trivial .nil
theorem ty_tv {i} : exTy rest (.tv i) := .tv trivial
theorem ty_list (h : exTy rest τ) : exTy rest (list τ) := .data trivial (.cons h .nil)
theorem nil_con (hτ : exTy rest τ) : ConAt (exSig rest) (2, 0) (arrows [] (list τ)) :=
  ⟨by simp [exSig], .tcons τ .tnil, .cons hτ .nil, by simp [exSig, cargs, Decl.args, arrows, list]⟩
theorem cons_con (hτ : exTy rest τ) : ConAt (exSig rest) (2, 1) (arrows [τ, list τ] (list τ)) :=
  ⟨by simp [exSig], .tcons τ .tnil, .cons hτ .nil,
    by simp [exSig, cargs, Decl.args, arrows, list, argTy, Ty.subst, Ty.nth]⟩
theorem tp_nil (hτ : exTy rest τ) : Tp (defFile rest sig es) [] Δ (nil τ) (list τ) := .con (nil_con hτ)
theorem tp_cons (hτ : exTy rest τ) (h : Tp (defFile rest sig es) [] Δ t τ) (h' : Tp (defFile rest sig es) [] Δ u (list τ)) :
    Tp (defFile rest sig es) [] Δ (cons τ t u) (list τ) := .app (.app (.con (cons_con hτ)) h) h'
theorem tp_name {x} (h : sig x = some τ) : Tp (defFile rest sig es) [] Δ (.cn x τ) τ := by
  have := Tp.inst (S := defFile rest sig es) (ψ := []) (Δ := Δ) Ty.tv h fun _ => .tv trivial; rwa [subst_tv] at this
theorem tp_call1 {f} (h : sig f = some (.arrow a τ)) (ht : Tp (defFile rest sig es) [] Δ t a) :
    Tp (defFile rest sig es) [] Δ (call1 f a τ t) τ := .app (tp_name h) ht
theorem tp_call2 {f} (h : sig f = some (.arrow a (.arrow b τ))) (ht : Tp (defFile rest sig es) [] Δ t a)
    (hu : Tp (defFile rest sig es) [] Δ u b) : Tp (defFile rest sig es) [] Δ (call2 f a b τ t u) τ := .app (.app (tp_name h) ht) hu
theorem pty_zero : PTy (defFile rest sig es) Δ zeroP nat := .con (ts := []) (zero_at rest) rfl .nil
theorem pty_suc (h : PTy (defFile rest sig es) Δ p nat) : PTy (defFile rest sig es) Δ (sucP p) nat :=
  .con (ts := [nat]) (suc_at rest) rfl (.cons h .nil)
theorem pty_nil (hτ : exTy rest τ) : PTy (defFile rest sig es) Δ (nilP τ) (list τ) := .con (nil_con hτ) rfl .nil
theorem pty_cons (hτ : exTy rest τ) (h : PTy (defFile rest sig es) Δ p τ) (h' : PTy (defFile rest sig es) Δ q (list τ)) :
    PTy (defFile rest sig es) Δ (consP τ p q) (list τ) := .con (cons_con hτ) rfl (.cons h (.cons h' .nil))
end Typing

/-- fib = 0 and plus = 1. fib zero = zero ; fib (suc zero) = suc zero ; fib (suc (suc n)) = plus (fib (suc n)) (fib n) ;
    plus zero m = m ; plus (suc n) m = suc (plus n m) -/
def fibSig : Nat → Option Ty
  | 0 => some (.arrow nat nat)
  | 1 => some (.arrow nat (.arrow nat nat))
  | _ => none
def fibDefs : List Entry :=
  [⟨0, [], [zeroP], zero⟩,
   ⟨0, [], [sucP zeroP], suc zero⟩,
   ⟨0, [nat], [sucP (sucP (.var 0))], call2 1 nat nat nat (call1 0 nat nat (suc (.bv 0))) (call1 0 nat nat (.bv 0))⟩,
   ⟨1, [nat], [zeroP, .var 0], .bv 0⟩,
   ⟨1, [nat, nat], [sucP (.var 0), .var 1], suc (call2 1 nat nat nat (.bv 0) (.bv 1))⟩]

theorem fib_defines (rest) : (defFile rest fibSig fibDefs).Defines fibDefs := by
  refine ⟨defFile_defs .., ?_⟩
  simp only [fibDefs, List.forall_mem_cons, List.not_mem_nil, false_implies, implies_true, and_true]
  exact ⟨⟨by simp [defFile, fibSig], .cons pty_zero .nil, tp_zero⟩,
    ⟨by simp [defFile, fibSig], .cons (pty_suc pty_zero) .nil, tp_suc tp_zero⟩,
    ⟨by simp [defFile, fibSig], .cons (pty_suc (pty_suc (.var rfl))) .nil,
      tp_call2 rfl (tp_call1 rfl (tp_suc (.bv rfl))) (tp_call1 rfl (.bv rfl))⟩,
    ⟨by simp [defFile, fibSig], .cons pty_zero (.cons (.var rfl) .nil), .bv rfl⟩,
    ⟨by simp [defFile, fibSig], .cons (pty_suc (.var rfl)) (.cons (.var rfl) .nil), tp_suc (tp_call2 rfl (.bv rfl) (.bv rfl))⟩⟩

/-- fib and plus are checked: fib is above plus -/
theorem fib_checked (rest) : (defFile rest fibSig fibDefs).Checked 0 ∧ (defFile rest fibSig fibDefs).Checked 1 := by
  constructor <;> refine (fib_defines rest).checked 0 (fun f => 1 - f) (by simp [fibDefs]) ?_ ?_ ?_ ?_ ?_ <;>
    simp only [fibDefs, List.forall_mem_cons, List.not_mem_nil, false_implies, implies_true, and_true]
  all_goals first
    | decide
    | (simp [Pat.overlapL, Pat.overlap, zeroP, sucP]; done)
    | (refine ⟨?_, ?_, ?_, ?_, ?_⟩ <;> intro _ <;> first | rfl | contradiction)
    | (simp [Tm.occ, zero, suc, call1, call2]; done)
    | simp [Entry.prop, Entry.lhs, alls, F.hasTV, Tm.hasTV, Ty.has, apps, Pat.tmL, Pat.tm, arrows, zeroP, sucP, zero, suc,
        call1, call2, defFile, fibSig, File.args, File.res, Ty.args, Ty.res, nat]

/-- sorted = 0, andb = 1 and le = 2, which have no definitions here. sorted [] = true ; sorted (x :: []) = true ;
    sorted (x :: y :: ys) = andb (le x y) (sorted (y :: ys)) -/
def sortedSig : Nat → Option Ty
  | 0 => some (.arrow (list nat) bool)
  | 1 => some (.arrow bool (.arrow bool bool))
  | 2 => some (.arrow nat (.arrow nat bool))
  | _ => none
def sortedDefs : List Entry :=
  [⟨0, [], [nilP nat], tt⟩,
   ⟨0, [nat], [consP nat (.var 0) (nilP nat)], tt⟩,
   ⟨0, [nat, nat, list nat], [consP nat (.var 0) (consP nat (.var 1) (.var 2))],
      call2 1 bool bool bool (call2 2 nat nat bool (.bv 0) (.bv 1)) (call1 0 (list nat) bool (cons nat (.bv 1) (.bv 2)))⟩]

theorem sorted_defines (rest) : (defFile rest sortedSig sortedDefs).Defines sortedDefs := by
  refine ⟨defFile_defs .., ?_⟩
  simp only [sortedDefs, List.forall_mem_cons, List.not_mem_nil, false_implies, implies_true, and_true]
  exact ⟨⟨by simp [defFile, sortedSig], .cons (pty_nil ty_nat) .nil, tp_tt⟩,
    ⟨by simp [defFile, sortedSig], .cons (pty_cons ty_nat (.var rfl) (pty_nil ty_nat)) .nil, tp_tt⟩,
    ⟨by simp [defFile, sortedSig], .cons (pty_cons ty_nat (.var rfl) (pty_cons ty_nat (.var rfl) (.var rfl))) .nil,
      tp_call2 rfl (tp_call2 rfl (.bv rfl) (.bv rfl)) (tp_call1 rfl (tp_cons ty_nat (.bv rfl) (.bv rfl)))⟩⟩

theorem sorted_checked (rest) : (defFile rest sortedSig sortedDefs).Checked 0 := by
  refine (sorted_defines rest).checked 0 (fun _ => 0) (by simp [sortedDefs]) ?_ ?_ ?_ ?_ ?_ <;>
    simp only [sortedDefs, List.forall_mem_cons, List.not_mem_nil, false_implies, implies_true, and_true]
  · decide
  · simp [Pat.overlapL, Pat.overlap, nilP, consP]
  · exact ⟨fun _ => rfl, fun _ => rfl, fun _ => rfl⟩
  · simp
  · simp [Entry.prop, Entry.lhs, alls, F.hasTV, Tm.hasTV, Ty.has, apps, Pat.tmL, Pat.tm, arrows, nilP, consP, tt, cons,
      call1, call2, defFile, sortedSig, File.args, File.res, Ty.args, Ty.res, nat, list, bool]

/-- last = 0 : 'a -> 'a list -> 'a. last d [] = d ; last d (x :: []) = x ; last d (x :: y :: xs) = last d (y :: xs) -/
def lastSig : Nat → Option Ty
  | 0 => some (.arrow (.tv 0) (.arrow (list (.tv 0)) (.tv 0)))
  | _ => none
def lastDefs : List Entry :=
  [⟨0, [.tv 0], [.var 0, nilP (.tv 0)], .bv 0⟩,
   ⟨0, [.tv 0, .tv 0], [.var 0, consP (.tv 0) (.var 1) (nilP (.tv 0))], .bv 1⟩,
   ⟨0, [.tv 0, .tv 0, .tv 0, list (.tv 0)], [.var 0, consP (.tv 0) (.var 1) (consP (.tv 0) (.var 2) (.var 3))],
      call2 0 (.tv 0) (list (.tv 0)) (.tv 0) (.bv 0) (cons (.tv 0) (.bv 2) (.bv 3))⟩]

theorem last_defines (rest) : (defFile rest lastSig lastDefs).Defines lastDefs := by
  refine ⟨defFile_defs .., ?_⟩
  simp only [lastDefs, List.forall_mem_cons, List.not_mem_nil, false_implies, implies_true, and_true]
  exact ⟨⟨by simp [defFile, lastSig], .cons (.var rfl) (.cons (pty_nil ty_tv) .nil), .bv rfl⟩,
    ⟨by simp [defFile, lastSig], .cons (.var rfl) (.cons (pty_cons ty_tv (.var rfl) (pty_nil ty_tv)) .nil), .bv rfl⟩,
    ⟨by simp [defFile, lastSig], .cons (.var rfl) (.cons (pty_cons ty_tv (.var rfl) (pty_cons ty_tv (.var rfl) (.var rfl))) .nil),
      tp_call2 rfl (.bv rfl) (tp_cons ty_tv (.bv rfl) (.bv rfl))⟩⟩

/-- the second argument gets smaller -/
theorem last_checked (rest) : (defFile rest lastSig lastDefs).Checked 0 := by
  refine (last_defines rest).checked 1 (fun _ => 0) (by simp [lastDefs]) ?_ ?_ ?_ ?_ ?_ <;>
    simp only [lastDefs, List.forall_mem_cons, List.not_mem_nil, false_implies, implies_true, and_true]
  · decide
  · simp [Pat.overlapL, Pat.overlap, nilP, consP]
  · exact ⟨fun _ => rfl, fun _ => rfl, fun _ => rfl⟩
  · simp
  · simp [Entry.prop, Entry.lhs, alls, F.hasTV, Tm.hasTV, Ty.has, apps, Pat.tmL, Pat.tm, arrows, nilP, consP, cons,
      call2, defFile, lastSig, File.args, File.res, Ty.args, Ty.res, list]

/-! ### Calls that are not on a smaller part -/

/-- one entry f p = r, for f : a -> nat -/
def oneSig (a : Ty) : Nat → Option Ty := fun x => if x = 0 then some (.arrow a nat) else none

theorem one_defines {rest a Δ p r} (hp : ∀ es, PTy (defFile rest (oneSig a) es) Δ p a)
    (hr : ∀ es, Tp (defFile rest (oneSig a) es) [] Δ r nat) :
    (defFile rest (oneSig a) [⟨0, Δ, [p], r⟩]).Defines [⟨0, Δ, [p], r⟩] := by
  refine ⟨defFile_defs .., fun en h => ?_⟩
  cases List.mem_singleton.mp h
  exact ⟨by simp [defFile, oneSig], .cons (hp _) .nil, hr _⟩

/-- f (suc n) = f (suc n) is not checked: a part is not the whole pattern -/
theorem same_unchecked (rest) :
    ¬ (defFile rest (oneSig nat) [⟨0, [nat], [sucP (.var 0)], call1 0 nat nat (suc (.bv 0))⟩]).Checked 0 := by
  refine (one_defines (fun _ => pty_suc (.var rfl)) (fun _ => tp_call1 rfl (tp_suc (.bv rfl)))).not_checked (.head _) fun k => ?_
  cases k <;> rfl

/-- f (suc n) = f (suc (suc n)) is not checked -/
theorem larger_unchecked (rest) :
    ¬ (defFile rest (oneSig nat) [⟨0, [nat], [sucP (.var 0)], call1 0 nat nat (suc (suc (.bv 0)))⟩]).Checked 0 := by
  refine (one_defines (fun _ => pty_suc (.var rfl)) (fun _ => tp_call1 rfl (tp_suc (tp_suc (.bv rfl))))).not_checked (.head _) fun k => ?_
  cases k <;> rfl

/-- f ([] :: xs) = f [] is not checked, for f : nat list list -> nat: the part [] is a nat list, and the argument [] a
    nat list list. Without the types of the constructors they would be the same -/
theorem nil_unchecked (rest) :
    ¬ (defFile rest (oneSig (list (list nat))) [⟨0, [list (list nat)], [consP (list nat) (nilP nat) (.var 0)],
      call1 0 (list (list nat)) nat (nil (list nat))⟩]).Checked 0 := by
  refine (one_defines (fun _ => pty_cons (ty_list ty_nat) (pty_nil ty_nat) (.var rfl)) (fun _ => tp_call1 rfl (tp_nil (ty_list ty_nat)))).not_checked (.head _) fun k => ?_
  cases k <;> rfl

/-! ### How to compare an argument with a part: the types of the two, and then the terms without the types in them -/

mutual
theorem PTy.tp {S : File} {ψ Δ} : ∀ {p τ}, PTy S Δ p τ → Tp S ψ Δ p.tm τ
  | _, _, .var h => .bv h
  | _, _, .con h _ hs => hs.tp_apps (.con h)
theorem PTyL.tp_apps {S : File} {ψ Δ} : ∀ {ps ts ρ} {h : Tm}, PTyL S Δ ps ts → Tp S ψ Δ h (arrows ts ρ) →
    Tp S ψ Δ (apps h (Pat.tmL ps)) ρ
  | _, _, _, _, .nil, hh => hh
  | _, _, _, _, .cons hp hs, hh => hs.tp_apps (.app hh hp.tp)
end

theorem erase_apps : ∀ (bs : List Tm) (h t : Tm), t.erase = (apps h bs).erase →
    ∃ h' as, t = apps h' as ∧ h'.erase = h.erase ∧ as.map Tm.erase = bs.map Tm.erase
  | [], _, t, e => ⟨t, [], rfl, e, rfl⟩
  | b :: bs, h, t, e => by
    obtain ⟨h', as, rfl, h1, h2⟩ := erase_apps bs (.app h b) t e
    cases h' <;> simp only [Tm.erase, UTm.app.injEq, reduceCtorEq] at h1
    rename_i x y
    exact ⟨x, y :: as, rfl, h1.1, by simp [h1.2, h2]⟩

theorem ConAt.args {dt : Nat → Decl} {c ts ts' ρ} (h : ConAt dt c (arrows ts ρ)) (h' : ConAt dt c (arrows ts' ρ))
    (hl : ts.length = ar dt c) (hl' : ts'.length = ar dt c) : ts = ts' := by
  obtain ⟨_, p, _, e⟩ := h; obtain ⟨_, p', _, e'⟩ := h'
  obtain ⟨rfl, rfl⟩ := arrows_inj e (by simp [hl, ar, cargs])
  obtain ⟨rfl, h2⟩ := arrows_inj e' (by simp [hl', ar, cargs])
  cases h2; rfl

mutual
theorem PTy.of_erase {S : File} {ψ Δ} : ∀ {p τ}, PTy S Δ p τ → ∀ {t}, Tp S ψ Δ t τ → t.erase = p.tm.erase → t = p.tm
  | _, _, .var _, t, _, e => by cases t <;> simp_all [Pat.tm, Tm.erase]
  | _, _, .con (ts := ts) (ps := ps) hc hl hs, t, ht, e => by
    obtain ⟨h, as, rfl, h1, h2⟩ := erase_apps _ _ _ e
    obtain ⟨ts', h4, h3⟩ := ht.unapps (as := as)
    cases h <;> simp only [Tm.erase, UTm.con.injEq, reduceCtorEq] at h1
    subst h1
    have hlen : as.length = ps.length := by simpa [tmL_map] using congrArg List.length h2
    have hl3 : ∀ {as ts}, TpL S ψ Δ as ts → as.length = ts.length := fun h => by induction h <;> simp_all
    cases h4 with
    | con hc' =>
      obtain rfl := hc.args hc' hl (by rw [← hl3 h3, hlen, hs.length, hl])
      simp only [Pat.tm]; rw [hs.of_erase h3 h2]
theorem PTyL.of_erase {S : File} {ψ Δ} : ∀ {ps ts}, PTyL S Δ ps ts → ∀ {as}, TpL S ψ Δ as ts →
    as.map Tm.erase = (Pat.tmL ps).map Tm.erase → as = Pat.tmL ps
  | _, _, .nil, _, .nil, _ => rfl
  | _, _, .cons h hs, _, .cons ht hts, e => by
    simp only [Pat.tmL, List.map_cons, List.cons.injEq] at e ⊢
    exact ⟨h.of_erase ht e.1, hs.of_erase hts e.2⟩
end

/-- **An argument is the part q when they have the same type and are the same without the types of constructors** -/
theorem part_iff {S : File} {ψ Δ q τ τ' t} (hq : PTy S Δ q τ) (ht : Tp S ψ Δ t τ') :
    t = q.tm ↔ τ' = τ ∧ t.erase = q.tm.erase :=
  ⟨fun e => by subst e; exact ⟨ht.uniq hq.tp, rfl⟩, fun ⟨h, e⟩ => by subst h; exact hq.of_erase ht e⟩

theorem pair_con_at (rest) {a b : Ty} (ha : exTy rest a) (hb : exTy rest b) : ConAt (exSig rest) (3, 0) (.arrow a (.arrow b (pair a b))) :=
  ⟨by simp [exSig], .tcons a (.tcons b .tnil), .cons ha (.cons hb .nil),
    by simp [exSig, cargs, Decl.args, arrows, pair, argTy, Ty.subst, Ty.nth]⟩

/-- (induction-pair): the rule `ind` for pairs has one case, with two variables and no hypothesis -/
theorem indPair (rest) (τ as) {ψ φ Γ C} {a b : Ty} (x y : Nat) (hne : x ≠ y)
    (hx : Fresh (exFile rest τ as) (.all (pair a b) C :: Γ) x) (hy : Fresh (exFile rest τ as) (.all (pair a b) C :: Γ) y)
    (h : Dv (exFile rest τ as) ((x, a) :: (y, b) :: ψ) φ Γ
      (C.openT 0 (.app (.app (.con (3, 0) (.arrow a (.arrow b (pair a b)))) (.cn x a)) (.cn y b)))) :
    Dv (exFile rest τ as) ψ φ Γ (.all (pair a b) C) := by
  refine .ind (fun _ => [x, y]) (by simp [exFile, exSig, Ty.len]) ?_ ?_
  · intro i hi
    match i, hi with
    | 0, _ =>
      refine ⟨rfl, by simp [hne], fun z hz => ?_⟩
      rcases List.mem_cons.mp hz with rfl | hz
      · exact hx
      · cases List.mem_singleton.mp hz; exact hy
  · intro i hi
    match i, hi with
    | 0, _ => exact h

/-- (induction-nat) -/
theorem indNat (rest) (τ as) {ψ φ Γ C} (n : Nat) (hn : Fresh (exFile rest τ as) (.all nat C :: Γ) n)
    (h0 : Dv (exFile rest τ as) ψ φ Γ (C.openT 0 zero))
    (h1 : Dv (exFile rest τ as) ((n, nat) :: ψ) φ (C.openT 0 (.cn n nat) :: Γ) (C.openT 0 (suc (.cn n nat)))) :
    Dv (exFile rest τ as) ψ φ Γ (.all nat C) := by
  refine .ind (fun i => if i = 1 then [n] else []) (by simp [exFile, exSig, Ty.len]) ?_ ?_
  · intro i hi
    match i, hi with
    | 0, _ => exact ⟨rfl, by simp, by simp⟩
    | 1, _ => exact ⟨rfl, by simp, fun x hx => by cases List.mem_singleton.mp hx; exact hn⟩
  · intro i hi
    match i, hi with
    | 0, _ => exact h0
    | 1, _ => exact h1

/-- (induction-list) -/
theorem indList (rest) (τ as) {ψ φ Γ C} {a : Ty} (x xs : Nat) (hne : x ≠ xs)
    (hx : Fresh (exFile rest τ as) (.all (list a) C :: Γ) x) (hxs : Fresh (exFile rest τ as) (.all (list a) C :: Γ) xs)
    (h0 : Dv (exFile rest τ as) ψ φ Γ (C.openT 0 (.con (2, 0) (list a))))
    (h1 : Dv (exFile rest τ as) ((x, a) :: (xs, list a) :: ψ) φ (C.openT 0 (.cn xs (list a)) :: Γ)
      (C.openT 0 (.app (.app (.con (2, 1) (.arrow a (.arrow (list a) (list a)))) (.cn x a)) (.cn xs (list a))))) :
    Dv (exFile rest τ as) ψ φ Γ (.all (list a) C) := by
  refine .ind (fun i => if i = 1 then [x, xs] else []) (by simp [exFile, exSig, Ty.len]) ?_ ?_
  · intro i hi
    match i, hi with
    | 0, _ => exact ⟨rfl, by simp, by simp⟩
    | 1, _ =>
      refine ⟨rfl, by simp [hne], fun z hz => ?_⟩
      rcases List.mem_cons.mp hz with rfl | hz
      · exact hx
      · cases List.mem_singleton.mp hz; exact hxs
  · intro i hi
    match i, hi with
    | 0, _ => exact h0
    | 1, _ => exact h1

/-- (induction-bool) -/
theorem indBool (rest) (τ as) {ψ φ Γ C} (h0 : Dv (exFile rest τ as) ψ φ Γ (C.openT 0 (.con (1, 0) (.data 1 .tnil))))
    (h1 : Dv (exFile rest τ as) ψ φ Γ (C.openT 0 (.con (1, 1) (.data 1 .tnil)))) :
    Dv (exFile rest τ as) ψ φ Γ (.all (.data 1 .tnil) C) := by
  refine .ind (fun _ => []) (by simp [exFile, exSig, Ty.len]) ?_ ?_
  · intro i hi
    match i, hi with
    | 0, _ | 1, _ => exact ⟨rfl, by simp, by simp⟩
  · intro i hi
    match i, hi with
    | 0, _ => exact h0
    | 1, _ => exact h1

/-- the rules do prove things: ∀ n : nat . n = n, by induction -/
example (rest) (τ as) : Dv (exFile rest τ []) [] [] as (.all nat (.eq (.bv 0) (.bv 0) nat)) := by
  have hz : ∀ ψ, Tp (exFile rest τ []) ψ [] zero nat := fun _ => .con (zero_at rest)
  have hs : ∀ ψ t, Tp (exFile rest τ []) ψ [] t nat → Tp (exFile rest τ []) ψ [] (suc t) nat :=
    fun _ _ h => .app (.con (suc_at rest)) h
  obtain ⟨y, hy⟩ : ∃ y, ∀ g ∈ as, ¬ g.occ y := by
    have bT : ∀ t : Tm, ∃ n, ∀ y, n ≤ y → ¬ t.occ y := by
      intro t; induction t with
      | cn x _ => exact ⟨x + 1, fun y h e => by simp only [Tm.occ] at e; omega⟩
      | app a b iha ihb =>
        obtain ⟨n, hn⟩ := iha; obtain ⟨m, hm⟩ := ihb
        exact ⟨n + m, fun y h e => e.elim (hn y (by omega)) (hm y (by omega))⟩
      | _ => exact ⟨0, fun _ _ e => e⟩
    have bF : ∀ a : F, ∃ n, ∀ y, n ≤ y → ¬ a.occ y := by
      intro a; induction a with
      | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
        obtain ⟨n, hn⟩ := iha; obtain ⟨m, hm⟩ := ihb
        exact ⟨n + m, fun y h e => e.elim (hn y (by omega)) (hm y (by omega))⟩
      | eq t u =>
        obtain ⟨n, hn⟩ := bT t; obtain ⟨m, hm⟩ := bT u
        exact ⟨n + m, fun y h e => e.elim (hn y (by omega)) (hm y (by omega))⟩
      | all _ _ ih | ex _ _ ih | allP _ ih => exact ih
      | tp t => exact bT t
      | _ => exact ⟨0, fun _ _ e => e⟩
    suffices ∃ n, ∀ g ∈ as, ∀ y, n ≤ y → ¬ g.occ y by
      obtain ⟨n, h⟩ := this; exact ⟨n, fun g hg => h g hg n (Nat.le_refl _)⟩
    induction as with
    | nil => exact ⟨0, by simp⟩
    | cons a as ih =>
      obtain ⟨n, hn⟩ := ih; obtain ⟨m, hm⟩ := bF a
      refine ⟨n + m, fun g hg y hy => ?_⟩
      rcases List.mem_cons.mp hg with rfl | hg
      · exact hm y (by omega)
      · exact hn g hg y (by omega)
  refine .ind (fun i => if i = 1 then [y] else []) (by simp [exFile, exSig, Ty.len]) ?_ ?_
  · intro i hi
    match i, hi with
    | 0, _ => exact ⟨rfl, by simp, by simp⟩
    | 1, _ =>
      refine ⟨rfl, by simp, fun x hx => ?_⟩
      cases List.mem_singleton.mp hx
      refine ⟨by simp [exFile], fun g hg => ?_⟩
      rcases List.mem_cons.mp hg with rfl | hg
      · simp [F.occ, Tm.occ]
      · exact hy g hg
  · intro i hi
    match i, hi with
    | 0, _ => exact .byEq [] (by simp) (hz _) (hz _) (fun _ _ => rfl)
    | 1, _ => exact .byEq [] (by simp) (hs _ _ (.var (.head _))) (hs _ _ (.var (.head _))) (fun _ _ => rfl)
end YUP.Ext
