/-
  YUP formalisation: the rules of the notes on examples.

  `E_unique`: a `Definitions` entry defines at most one function in one way, up to renaming its type parameters.
  `pr_checked_file`, `pr_no_unchecked`: a file with a polymorphic recursive function is checked.
  `clash`: an equation about one instance of f that contradicts a definition of f proves Falsity (`clash_file`).
  `apart`: when their patterns do not overlap, no arguments match both. They can still contradict each
  other, when a right side calls f: `apart_false`. `one_type_assumed`: an equation at one type is an assumption.
  `indPair`: induction on pairs, as in Section 7.2, is the rule `ind`.
  `shadow_unchecked`: a hidden variable breaks condition 1.
  `merge_unsound`: using one name for f at 'a (one type) and at nat proves something false.
-/
import YUP.Files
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
theorem PTy.inst {S : File} {Δ} (σ) : ∀ {p τ}, PTy S Δ p τ → PTy S (Δ.map (Ty.subst σ)) (p.inst σ) (τ.subst σ)
  | _, _, .var h => .var (by simp [h])
  | _, _, .con h hl hs => .con (by rw [← subst_arrows]; exact h.subst σ) (by simpa using hl) (hs.inst σ)
theorem PTyL.inst {S : File} {Δ} (σ) : ∀ {ps ts}, PTyL S Δ ps ts →
    PTyL S (Δ.map (Ty.subst σ)) (Pat.instL σ ps) (ts.map (Ty.subst σ))
  | _, _, .nil => .nil
  | _, _, .cons h hs => .cons (h.inst σ) (hs.inst σ)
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
  have h3 := (hps.inst (renTy r)).inj hp h2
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

mutual
theorem Pat.vars_inst (σ) : ∀ p : Pat, (p.inst σ).vars = p.vars
  | .var _ => rfl
  | .con _ _ _ ps => by simp only [Pat.inst, Pat.vars, Pat.varsL_inst σ ps]
theorem Pat.varsL_inst (σ) : ∀ ps : List Pat, Pat.varsL (Pat.instL σ ps) = Pat.varsL ps
  | [] => rfl
  | p :: ps => by simp only [Pat.instL, Pat.varsL, Pat.vars_inst σ p, Pat.varsL_inst σ ps]
end

theorem instL_get (σ) : ∀ (ps : List Pat) (k : Nat), (Pat.instL σ ps)[k]? = ps[k]?.map (Pat.inst σ)
  | [], _ => by simp [Pat.instL]
  | _ :: _, 0 => by simp [Pat.instL]
  | _ :: ps, k + 1 => by simpa [Pat.instL] using instL_get σ ps k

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
  ⟨by simp [exSig], .tnil, by simp [exSig, Ty.len], by simp [exSig, cargs, Decl.args, arrows, nat]⟩
theorem suc_at (rest) : ConAt (exSig rest) (0, 1) (.arrow nat nat) :=
  ⟨by simp [exSig], .tnil, by simp [exSig, Ty.len], by simp [exSig, cargs, Decl.args, arrows, nat, argTy]⟩

/-- the files with nat, bool, lists, pairs and the declarations `rest`, the signature f : τ and the entries as -/
def exFile (rest : Nat → Decl) (τ : Ty) (as : List F) : File :=
  ⟨exSig rest, fun x => if x = 0 then some τ else none, fun _ => False, as.map fun a => ⟨a, false⟩⟩

/-- the two entries prove Falsity -/
theorem clash (rest) : Dv (exFile rest (.arrow (.tv 0) nat) [fDef, fNat]) [] [] [] .bot := by
  generalize hS : exFile rest (.arrow (.tv 0) nat) [fDef, fNat] = S
  have hdt : S.dt = exSig rest := by rw [← hS]; rfl
  have hz : Tp S [] [] zero nat := .con (hdt ▸ zero_at rest)
  have hs : Tp S [] [] (suc zero) nat := .app (.con (hdt ▸ suc_at rest)) hz
  have hf : Tp S [] [] (fAt nat zero) nat :=
    .app (.inst (x := 0) (τ := .arrow (.tv 0) nat) (fun _ => nat) (by rw [← hS]; rfl)) hz
  have h1 : Hyp S [] (fDef.inst fun _ => nat) := .entry (it := ⟨fDef, false⟩) _ (by rw [← hS]; simp [exFile])
  have h2 : Hyp S (.eq (fAt nat zero) zero nat :: []) (fNat.inst fun _ => nat) :=
    .entry (it := ⟨fNat, false⟩) _ (by rw [← hS]; simp [exFile])
  refine .allL (t := zero) (a := .eq (fAt nat (.bv 0)) zero nat) (τ := nat) h1 hz ?_
  refine .allL (t := zero) (a := .eq (fAt nat (.bv 0)) (suc zero) nat) (τ := nat) h2 hz ?_
  refine .label (a := .eq zero (suc zero) nat) (.byEq [(fAt nat zero, zero), (fAt nat zero, suc zero)] ?_ hz hs ?_) ?_
  · intro p hp
    rcases List.mem_cons.mp hp with rfl | hp
    · exact ⟨nat, .hypothesis (.tail _ (.head _)), hf, hz⟩
    · cases List.mem_singleton.mp hp; exact ⟨nat, .hypothesis (.head _), hf, hs⟩
  · intro A h
    exact (h _ (.head _)).symm.trans (h _ (.tail _ (.head _)))
  · exact .label (.distinct (c := (0, 0)) (d := (0, 1)) (ts := []) (us := [zero]) (by simp) (by rw [hdt]; rfl) (by rw [hdt]; rfl) hz hs)
      (.impL (.hypothesis (.head _)) (.byH (.hypothesis (.tail _ (.head _)))) (.botL (.hypothesis (.head _))))

/-- a file that proves Falsity: ⊢ Γ₀ and `ProvesFalsity` can hold together, when the assumptions are false -/
def clashFile (rest : Nat → Decl) : File := { exFile rest (.arrow (.tv 0) nat) [] with ents := [⟨fDef, false⟩, ⟨fNat, false⟩, ⟨.bot, true⟩] }

theorem clash_file (rest) : Ok (clashFile rest) (clashFile rest).ents ∧ (clashFile rest).ProvesFalsity := by
  refine ⟨?_, by simp [File.ProvesFalsity, clashFile]⟩
  have hz : ∀ l Δ, Tp { clashFile rest with ents := l } [] Δ zero nat := fun _ _ => .con (zero_at rest)
  have ty : ∀ l, File.type { clashFile rest with ents := l } nat := fun _ => .data trivial (by exact .nil)
  have h1 : Ok (clashFile rest) ([] ++ [⟨fDef, false⟩]) := .definition .nil
    (.all (.tv trivial) (.eq (ty _) (.app (.inst (x := 0) (τ := .arrow (.tv 0) nat) (fun i => .tv i) rfl) (.bv rfl)) (hz _ _)))
  have h2 : Ok (clashFile rest) ([⟨fDef, false⟩] ++ [⟨fNat, false⟩]) := .definition h1
    (.all (ty _) (.eq (ty _) (.app (.inst (x := 0) (τ := .arrow (.tv 0) nat) (fun _ => nat) rfl) (.bv rfl))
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

/-! ## A whole file, with polymorphic recursion -/

/-- pr : 'a list -> 'b -> nat ; pr [] y = zero ; pr (x :: xs) y = suc (pr xs (y , y)) (Standard.lean) -/
def prFile (rest : Nat → Decl) : File :=
  let S := exFile rest (.arrow (list (.tv 0)) (.arrow (.tv 1) nat)) []
  exFile rest (.arrow (list (.tv 0)) (.arrow (.tv 1) nat)) (prDefs.map (Entry.prop S))

def pr0 : Entry := prDefs[0]
def pr1 : Entry := prDefs[1]

theorem nil_at (rest) : ConAt (exSig rest) (2, 0) (list (.tv 0)) :=
  ⟨by simp [exSig], .tcons (.tv 0) .tnil, by simp [exSig, Ty.len], by simp [exSig, cargs, Decl.args, arrows, list]⟩
theorem cons_at (rest) : ConAt (exSig rest) (2, 1) (arrows [.tv 0, list (.tv 0)] (list (.tv 0))) :=
  ⟨by simp [exSig], .tcons (.tv 0) .tnil, by simp [exSig, Ty.len],
    by simp [exSig, cargs, Decl.args, arrows, list, argTy, Ty.subst, Ty.nth]⟩
theorem pair_at (rest) : ConAt (exSig rest) (3, 0) (.arrow (.tv 1) (.arrow (.tv 1) (pair (.tv 1) (.tv 1)))) :=
  ⟨by simp [exSig], .tcons (.tv 1) (.tcons (.tv 1) .tnil), by simp [exSig, Ty.len],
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

theorem Calls.of_inst {S : File} {f n k V σ} {u : Tm} (h : Calls S f n k V u) : ∀ t : Tm, t.inst σ = u → Calls S f n k V t := by
  induction h with
  | var => intro t e; cases t <;> simp [Tm.inst] at e; exact .var
  | con => intro t e; cases t <;> simp [Tm.inst] at e; exact .con
  | name h1 h2 =>
    intro t e; cases t <;> simp only [Tm.inst, Tm.cn.injEq, reduceCtorEq] at e
    obtain ⟨rfl, _⟩ := e; exact .name h1 h2
  | app _ _ iha ihb =>
    intro t e; cases t <;> simp only [Tm.inst, Tm.app.injEq, reduceCtorEq] at e
    exact .app (iha _ e.1) (ihb _ e.2)
  | @call τ ts x hl hk hx _ ih =>
    intro t e
    have h1 := congrArg Tm.hd e; have h2 := congrArg Tm.as e
    rw [Tm.hd_inst, hd_apps] at h1; rw [Tm.as_inst, as_apps] at h2
    simp only [Tm.as, List.nil_append] at h2
    subst h2
    rw [← Tm.apps_hd_as t]
    generalize ht : t.hd = g at h1
    cases g <;> simp only [Tm.hd, Tm.inst, Tm.cn.injEq, reduceCtorEq] at h1
    obtain ⟨rfl, _⟩ := h1
    refine .call (x := x) (by simpa using hl) ?_ hx (fun a ha => ih _ (List.mem_map_of_mem ha) a rfl)
    simp only [List.getElem?_map, Option.map_eq_some_iff] at hk
    obtain ⟨b, h1, h2⟩ := hk
    cases b <;> simp only [Tm.inst, Tm.bv.injEq, reduceCtorEq] at h2
    rw [h1, h2]

theorem Ty.has_ren (r : Nat → Nat) (i) : ∀ τ : Ty, τ.has i → (τ.subst (renTy r)).has (r i)
  | .tv j, h => by simp only [Ty.has] at h; subst h; rfl
  | .abs _, h => h.elim
  | .arrow a b, h => h.imp (Ty.has_ren r i a) (Ty.has_ren r i b)
  | .data _ p, h => Ty.has_ren r i p h
  | .tnil, h => h.elim
  | .tcons a b, h => h.imp (Ty.has_ren r i a) (Ty.has_ren r i b)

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

theorem pr_f {rest j en} (h : (prFile rest).E j en) : en.f = 0 := by
  apply Classical.byContradiction; intro h0; exact h.2.1 (by simp [prFile, exFile, h0])

theorem pr_cases {rest j en} (h : (prFile rest).E j en) : ∃ r : Nat → Nat, r 0 = 0 ∧ r 1 = 1 ∧ (∀ i i', r i = r i' → i = i') ∧
    ((j = 0 ∧ en.inst (renTy r) = pr0 ∧ (en.prop (prFile rest)).inst (renTy r) = pr0.prop (prFile rest)) ∨
     (j = 1 ∧ en.inst (renTy r) = pr1 ∧ (en.prop (prFile rest)).inst (renTy r) = pr1.prop (prFile rest))) := by
  have hj : j < 2 := E_lt h
  have key : ∀ en₀, (prFile rest).defs[j]? = some (en₀.prop (prFile rest)) →
      PTyL (prFile rest) en₀.Δ en₀.ps ((prFile rest).args en₀.f) → ∃ r : Nat → Nat, r 0 = 0 ∧ r 1 = 1 ∧
        (∀ i i', r i = r i' → i = i') ∧ en.inst (renTy r) = en₀ ∧ (en.prop (prFile rest)).inst (renTy r) = en₀.prop (prFile rest) := by
    intro en₀ h1 h2
    obtain ⟨r, hr, e1, e2, e3⟩ := E_unique h h1 h2
    rw [pr_f h] at e3
    simp [prFile, exFile, File.args, File.res, Ty.args, Ty.res, arrows, Ty.subst, renTy, list, nat] at e3
    exact ⟨r, e3.1, e3.2, hr, e1, e2⟩
  rcases (by omega : j = 0 ∨ j = 1) with rfl | rfl
  · obtain ⟨r, a, b, c, d, e⟩ := key pr0 rfl (pr0_ps rest); exact ⟨r, a, b, c, .inl ⟨rfl, d, e⟩⟩
  · obtain ⟨r, a, b, c, d, e⟩ := key pr1 rfl (pr1_ps rest); exact ⟨r, a, b, c, .inr ⟨rfl, d, e⟩⟩

/-- pr is checked, so the rule (checked) is not empty: also with a recursive call at another type -/
theorem pr_checked_file (rest) : (prFile rest).Checked 0 where
  ne := ⟨0, pr0, pr_E0 rest, rfl⟩
  c1 j en h _ i hi := by
    obtain ⟨r, _, _, _, ⟨_, e, _⟩ | ⟨_, e, _⟩⟩ := pr_cases h
    all_goals
      have h1 : en.Δ.length = _ := (List.length_map ..).symm.trans (congrArg (fun q => q.Δ.length) e)
      have h2 : Pat.countL i en.ps = _ := (Pat.countL_inst (renTy r) i en.ps).symm.trans (congrArg (fun q => Pat.countL i q.ps) e)
      rw [h1] at hi; rw [h2]
    · match i, hi with | 0, _ => rfl
    · match i, hi with
      | 0, _ => rfl
      | 1, _ => rfl
      | 2, _ => rfl
  c2 j en j' en' h _ h' _ hne ho := by
    obtain ⟨r, _, _, _, H⟩ := pr_cases h
    obtain ⟨r', _, _, _, H'⟩ := pr_cases h'
    have ho := (Pat.overlapL_inst (renTy r) (renTy r') _ _).mpr ho
    rcases H with ⟨rfl, e, _⟩ | ⟨rfl, e, _⟩ <;> rcases H' with ⟨rfl, e', _⟩ | ⟨rfl, e', _⟩
    · exact hne rfl
    · rw [show Pat.instL (renTy r) en.ps = pr0.ps from congrArg Entry.ps e,
        show Pat.instL (renTy r') en'.ps = pr1.ps from congrArg Entry.ps e'] at ho
      simp [pr0, pr1, prDefs, Pat.overlapL, Pat.overlap] at ho
    · rw [show Pat.instL (renTy r) en.ps = pr1.ps from congrArg Entry.ps e,
        show Pat.instL (renTy r') en'.ps = pr0.ps from congrArg Entry.ps e'] at ho
      simp [pr0, pr1, prDefs, Pat.overlapL, Pat.overlap] at ho
    · exact hne rfl
  c3 := by
    refine ⟨0, fun j en h _ => ?_⟩
    obtain ⟨r, _, _, _, ⟨_, e, _⟩ | ⟨_, e, _⟩⟩ := pr_cases h
    · exact Calls.of_inst (u := pr0.rhs) .con _ (congrArg Entry.rhs e)
    · have hk : (Pat.instL (renTy r) en.ps)[0]? = pr1.ps[0]? := congrArg (fun q => q.ps[0]?) e
      rw [instL_get] at hk
      obtain ⟨p, hp, hp'⟩ := Option.map_eq_some_iff.mp hk
      refine Calls.of_inst (u := pr1.rhs) (σ := renTy r) ?_ _ (congrArg Entry.rhs e)
      refine .app .con (.call (ts := [.bv 1, _]) (x := 1) rfl rfl ⟨p, hp, ?_, ?_⟩ ?_)
      · rw [← Pat.vars_inst (renTy r) p, hp']; simp [Pat.vars, Pat.varsL]
      · rintro rfl; simp [Pat.inst] at hp'
      · intro a ha
        rcases List.mem_cons.mp ha with rfl | ha
        · exact .var
        · cases List.mem_singleton.mp ha; exact .app (.app .con .var) .var
  c4 h := by
    have no : ∀ f g, ¬ (prFile rest).Rhd f g := by
      rintro f g ⟨_, _, h1, rfl, _, hne, _, _, h2, rfl⟩; exact hne ((pr_f h2).trans (pr_f h1).symm)
    cases h with
    | single h => exact no _ _ h
    | tail _ h => exact no _ _ h
  c5 j en h _ i hi := by
    have ht : ∀ i, (arrows ((prFile rest).args 0) ((prFile rest).res 0)).has i ↔ i = 0 ∨ i = 1 := by
      intro i
      simp [prFile, exFile, File.args, File.res, Ty.args, Ty.res, arrows, Ty.has, list, nat, eq_comm]
    rw [ht]
    obtain ⟨r, h0, h1, hr, ⟨_, _, e⟩ | ⟨_, _, e⟩⟩ := pr_cases h
    all_goals
      have h2 := F.hasTV_ren r i _ hi
      rw [e] at h2
      have h3 : r i = 0 ∨ r i = 1 := by
        simp [pr0, pr1, prDefs, Entry.prop, Entry.lhs, alls, F.hasTV, Tm.hasTV, Ty.has, apps, Pat.tmL, Pat.tm, arrows,
          prFile, exFile, File.args, File.res, Ty.args, Ty.res, list, nat, pair] at h2
        omega
      exact h3.imp (fun h => hr _ _ (h.trans h0.symm)) (fun h => hr _ _ (h.trans h1.symm))

/-- and no definition in the file is unchecked -/
theorem pr_no_unchecked (rest) (f) : ¬ (prFile rest).Unchecked f := by
  rintro ⟨⟨j, en, h, rfl⟩, hn⟩
  exact hn (pr_f h ▸ pr_checked_file rest)

theorem pair_con_at (rest) (a b : Ty) : ConAt (exSig rest) (3, 0) (.arrow a (.arrow b (pair a b))) :=
  ⟨by simp [exSig], .tcons a (.tcons b .tnil), by simp [exSig, Ty.len],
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
