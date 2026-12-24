/-
  YUP formalisation: the checks of Definitions.ml and the instances of names, on examples.

  `apart`: an equation about one instance of f and a definition of f whose patterns do not overlap never
  apply to the same arguments, so they cannot contradict each other. `clash` is an example that overlaps
  and proves Falsity. `shadow_unchecked`: a hidden variable breaks condition 1.
  `merge_unsound`: using one name for f at 'a (one type) and at nat proves something false.
-/
import YUP.Files
import YUP.CongruencePoly
namespace YUP.Ext

/-- en is a definition of f at every type; i an equation about f at one instance, with the arguments i.ps
    (when f has more arguments there, its first ones). Without overlap no arguments match both. -/
theorem apart {D : Dom} {en i : Entry} {ts ts' : List Ty} (h : PTL D en.Δ en.ps ts) (h' : PTL D i.Δ i.ps ts')
    (hno : ¬ Pat.overlapL en.ps i.ps) {θ θ' : Nat → Ty} {e e' : Nat → D.U} (he : EnvOK θ en.Δ e) (he' : EnvOK θ' i.Δ e') :
    Pat.valL D θ e en.ps ≠ Pat.valL D θ' e' i.ps :=
  fun hv => hno (matchL_overlap he he' _ _ h h' hv)

/-! f : 'a -> nat ;  [f def] : ∀ x : 'a . f x = zero ;  [f nat] : ∀ x : nat . f x = suc zero -/

def zero : Tm := .con (0, 0) nat
def suc (t : Tm) : Tm := .app (.con (0, 1) (.arrow nat nat)) t
def fAt (τ : Ty) (t : Tm) : Tm := .app (.cn 0 (.arrow τ nat)) t
def fDef : F := .all (.tv 0) (.eq (fAt (.tv 0) (.bv 0)) zero nat)
def fNat : F := .all nat (.eq (fAt nat (.bv 0)) (suc zero) nat)

theorem zero_ok (rest) : ∀ θ, ConOK (exSig rest) (0, 0) (nat.subst θ) := fun _ =>
  ⟨by simp [exSig], by simp [exSig, Decl.args], .tnil, by simp [exSig, Decl.args, arrows, nat, Ty.subst]⟩
theorem suc_ok (rest) : ∀ θ, ConOK (exSig rest) (0, 1) ((Ty.arrow nat nat).subst θ) := fun _ =>
  ⟨by simp [exSig], by simp [exSig, Decl.args], .tnil, by simp [exSig, Decl.args, arrows, nat, Ty.subst, argTy]⟩

/-- together they prove Falsity: from [f def] at nat and [f nat] -/
theorem clash (rest) : Dv (exSig rest) [fDef.inst (fun _ => nat), fNat] .bot := by
  have hz : Has (exSig rest) zero nat := .con (zero_ok rest)
  have hs : Has (exSig rest) (suc zero) nat := .app (.con (suc_ok rest)) hz
  refine .allL (t := zero) (a := .eq (fAt nat (.bv 0)) zero nat) (τ := nat) (.head _) hz ?_
  refine .allL (t := zero) (a := .eq (fAt nat (.bv 0)) (suc zero) nat) (τ := nat) (.tail _ (.tail _ (.head _))) hz ?_
  have hf : Has (exSig rest) (fAt nat zero) nat := .app .cn hz
  refine .label (a := .eq zero (suc zero) nat) (.byEq [(fAt nat zero, zero), (fAt nat zero, suc zero)] ?_ hz hs ?_) ?_
  · intro p hp
    rcases List.mem_cons.mp hp with rfl | hp
    · exact ⟨nat, .tail _ (.head _), hf, hz⟩
    · cases List.mem_singleton.mp hp; exact ⟨nat, .head _, hf, hs⟩
  · intro A h
    exact (h _ (.head _)).symm.trans (h _ (.tail _ (.head _)))
  · exact .label (.distinct (c := (0, 0)) (c' := (0, 1)) (ts := []) (us := [zero]) (by simp) rfl rfl hz hs)
      (.impL (.head _) (.byH (.tail _ (.head _))) (.botL (.head _)))

/-- forall x : 'b . forall x : 'a . f x = zero : the first x is hidden, and is not in the arguments of f -/
def shadow : Entry := ⟨0, [.tv 0, .tv 1], [.var 0], zero⟩

theorem shadow_unchecked {D args res rank kf} : ¬ Checked D args res [shadow] rank kf := by
  intro h
  have := h.used shadow (.head _) 1 (by simp [shadow])
  simp [shadow, Pat.varsL, Pat.vars] at this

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

theorem exSig_wf {rest} (h : ∀ d i τ, Arg.ty τ ∈ (rest d).args i → τ.ok (d + 4)) : WF (exSig rest) := by
  intro d i τ hm
  match d with
  | 0 => match i with
    | 0 | 1 | _ + 2 => simp [exSig, Decl.args] at hm
  | 1 => match i with
    | 0 | 1 | _ + 2 => simp [exSig, Decl.args] at hm
  | 2 => match i with
    | 0 | 1 | _ + 2 => simp [exSig, Decl.args] at hm <;> (subst hm; trivial)
  | 3 => match i with
    | 0 | _ + 1 => simp [exSig, Decl.args] at hm <;> (rcases hm with rfl | rfl <;> trivial)
  | d + 4 => exact h d i τ hm

/-- a file whose definitions are those of pr (Standard.lean) proves no Falsity, whatever its theorems -/
example (rest) (h : ∀ d i τ, Arg.ty τ ∈ (rest d).args i → τ.ok (d + 4)) (items : List Item)
    (hf : FileOK (exSig rest) items) (hd : ∀ it ∈ items, it.thm = false → it.isDef prArgs prRes prDefs) :
    ∀ it ∈ items, it.thm = true → it.a ≠ .bot :=
  checked_file_consistent (exSig_wf h) (fun _ => .unit) (pr_checked rest _) hf hd

/-- the rules do prove things: ∀ n : nat . n = n, by induction -/
example (rest) :
    Dv (exSig rest) [] (.all nat (.eq (.bv 0) (.bv 0) nat)) := by
  refine .ind (fun i => if i = 1 then [7] else []) trivial ?_ ?_
  · intro i hi
    match i, hi with
    | 0, _ => simp [exSig, Decl.args]
    | 1, _ => simp [exSig, Decl.args, Fresh, F.occ, Tm.occ]
  · intro i hi
    match i, hi with
    | 0, _ => exact .byEq [] (by simp) (.con (zero_ok rest)) (.con (zero_ok rest)) (fun _ _ => rfl)
    | 1, _ => exact .byEq [] (by simp) (.app (.con (suc_ok rest)) .cn) (.app (.con (suc_ok rest)) .cn) (fun _ _ => rfl)
end YUP.Ext
