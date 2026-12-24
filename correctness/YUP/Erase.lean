/-
  YUP formalisation: leaving out the types of [] and constructors in `equality on` and evaluation is sound.

  The checker compares names with their types but [] and constructors without, so [] at nat list and [] at
  bool list are the same symbol there, while they are different values. `Sim` relates values that only
  differ in the types of their constructors. Two related values of the same type are equal (`sim_eq`), and
  applying related functions gives related values (`sim_app`). So the classes of `Sim` are an `Alg` where
  every true typed equation holds (`eq_erase`), and a typed equation that holds there is true (`erase_eq`).
-/
import YUP.Proofs
namespace YUP.Ext

variable {sg : Nat → Decl} {D : Dom}

/-! ## Constructors at parameters p -/

theorem nth_subst (θ : Nat → Ty) : ∀ (p : Ty) (j : Nat), p.isL → (p.nth j).subst θ = (p.subst θ).nth j
  | .tnil, _, _ => rfl
  | .tcons _ _, 0, _ => rfl
  | .tcons _ q, j + 1, h => nth_subst θ q j h

theorem cargs_subst (θ : Nat → Ty) (d i : Nat) {p : Ty} (h : p.isL) :
    (cargs sg d i p).map (Ty.subst θ) = cargs sg d i (p.subst θ) := by
  unfold cargs; rw [List.map_map]; apply List.map_congr_left
  intro r _
  cases r with
  | self => rfl
  | ty τ => simp only [Function.comp, argTy, subst_subst, nth_subst θ p _ h]

theorem conOK_at (hD : Std sg D) (hwf : WF sg) {d i : Nat} (hi : i < (sg d).ctors.length) (p : Ty) :
    D.conOK (d, i) (arrows (cargs sg d i p) (.data d p)) := by
  rw [hD.conOK]; exact ⟨hi, hwf d i, p, rfl⟩

/-- constructor i of d at p, applied to the first arguments vs -/
def cv (sg : Nat → Decl) (D : Dom) (d i : Nat) (p : Ty) (vs : List D.U) : D.U :=
  D.apps (D.con (d, i) (arrows (cargs sg d i p) (.data d p))) vs

/-- vs has the types ts₁ of the first arguments, and ts₂ are the types of the others -/
structure Part (sg : Nat → Decl) (D : Dom) (d i : Nat) (p : Ty) (vs : List D.U) (ts₁ ts₂ : List Ty) : Prop where
  lt : i < (sg d).ctors.length
  split : cargs sg d i p = ts₁ ++ ts₂
  typed : Typed D.ty vs ts₁

theorem arrows_append (ts₂ : List Ty) (ρ : Ty) : ∀ ts₁, arrows (ts₁ ++ ts₂) ρ = arrows ts₁ (arrows ts₂ ρ)
  | [] => rfl
  | t :: ts => by simp only [List.cons_append, arrows, arrows_append ts₂ ρ ts]

theorem Part.ty {d i p vs ts₁ ts₂} (h : Part sg D d i p vs ts₁ ts₂) : D.ty (cv sg D d i p vs) = arrows ts₂ (.data d p) :=
  apps_ty (ts := ts₁) (by rw [D.con_ty, h.split, arrows_append]) h.typed

theorem arrows_data {d d' p p'} : ∀ {ts ts' : List Ty}, arrows ts (.data d p) = arrows ts' (.data d' p') →
    ts = ts' ∧ d = d' ∧ p = p'
  | [], [], h => by simp only [arrows, Ty.data.injEq] at h; exact ⟨rfl, h⟩
  | [], _ :: _, h | _ :: _, [], h => by simp [arrows] at h
  | t :: ts, t' :: ts', h => by
    simp only [arrows, Ty.arrow.injEq] at h
    obtain ⟨h1, h2⟩ := arrows_data h.2; exact ⟨by rw [h.1, h1], h2⟩

theorem fill (D : Dom) : ∀ ts : List Ty, ∃ ws : List D.U, Typed D.ty ws ts
  | [] => ⟨[], .nil⟩
  | t :: ts => by
    obtain ⟨ws, h⟩ := fill D ts; obtain ⟨w, hw⟩ := D.inh t; exact ⟨w :: ws, .cons hw h⟩

theorem Typed.append {U : Type} {ty : U → Ty} {vs ws ts us} (h : Typed ty vs ts) (h' : Typed ty ws us) :
    Typed ty (vs ++ ws) (ts ++ us) := by
  induction h with
  | nil => exact h'
  | cons h1 _ ih => exact .cons h1 ih

/-- a value is a constructor applied to some arguments in at most one way -/
theorem cv_inj (hwf : WF sg) (hD : Std sg D) {d i p vs ts₁ ts₂ d' i' p' vs' ts₁' ts₂'}
    (h : Part sg D d i p vs ts₁ ts₂) (h' : Part sg D d' i' p' vs' ts₁' ts₂')
    (he : cv sg D d i p vs = cv sg D d' i' p' vs') : d = d' ∧ i = i' ∧ p = p' ∧ vs = vs' := by
  obtain ⟨rfl, rfl, rfl⟩ := arrows_data (h.ty.symm.trans ((congrArg D.ty he).trans h'.ty))
  obtain ⟨ws, hw⟩ := fill D ts₂
  have he' := congrArg (fun x => D.apps x ws) he
  simp only [cv, Dom.apps, ← List.foldl_append] at he'
  have r := D.con_inj (conOK_at hD hwf h.lt p) (conOK_at hD hwf h'.lt p) (by rw [hD.arity]; simp [cargs])
    (by rw [hD.arity]; simp [cargs]) (by rw [h.split]; exact h.typed.append hw)
    (by rw [h'.split]; exact h'.typed.append hw) he'
  exact ⟨rfl, (Prod.mk.inj r.1).2, rfl, List.append_cancel_right r.2⟩

/-! ## Values that differ only in the types of their constructors -/

mutual
inductive Sim (sg : Nat → Decl) (D : Dom) : D.U → D.U → Prop where
  | refl (x) : Sim sg D x x
  | con {d i p p' vs vs' ts₁ ts₂ ts₁' ts₂'} : Part sg D d i p vs ts₁ ts₂ → Part sg D d i p' vs' ts₁' ts₂' →
      Sims sg D vs vs' → Sim sg D (cv sg D d i p vs) (cv sg D d i p' vs')
inductive Sims (sg : Nat → Decl) (D : Dom) : List D.U → List D.U → Prop where
  | nil : Sims sg D [] []
  | cons {x y xs ys} : Sim sg D x y → Sims sg D xs ys → Sims sg D (x :: xs) (y :: ys)
end

mutual
theorem sim_eq : ∀ {x y : D.U}, Sim sg D x y → D.ty x = D.ty y → x = y
  | _, _, .refl _, _ => rfl
  | _, _, .con h h' hs, ht => by
    rw [h.ty, h'.ty] at ht
    obtain ⟨rfl, _, rfl⟩ := arrows_data ht
    have e := List.append_cancel_right (h.split.symm.trans h'.split)
    subst e
    rw [sims_eq hs h.typed h'.typed]
theorem sims_eq : ∀ {xs ys : List D.U} {ts}, Sims sg D xs ys → Typed D.ty xs ts → Typed D.ty ys ts → xs = ys
  | _, _, _, .nil, _, _ => rfl
  | _, _, _, .cons h hs, .cons t ts, .cons t' ts' => by rw [sim_eq h (t.trans t'.symm), sims_eq hs ts ts']
end

mutual
theorem sim_symm : ∀ {x y : D.U}, Sim sg D x y → Sim sg D y x
  | _, _, .refl _ => .refl _
  | _, _, .con h h' hs => .con h' h (sims_symm hs)
theorem sims_symm : ∀ {xs ys : List D.U}, Sims sg D xs ys → Sims sg D ys xs
  | _, _, .nil => .nil
  | _, _, .cons h hs => .cons (sim_symm h) (sims_symm hs)
end

mutual
theorem sim_trans (hwf : WF sg) (hD : Std sg D) : ∀ {x y y' z : D.U}, Sim sg D x y → y = y' → Sim sg D y' z → Sim sg D x z
  | _, _, _, _, .refl _, e, h => e ▸ h
  | _, _, _, _, .con h h' hs, e, .refl _ => e ▸ .con h h' hs
  | _, _, _, _, .con h h' hs, e, .con k k' ks => by
    obtain ⟨rfl, rfl, rfl, e₁⟩ := cv_inj hwf hD h' k e
    exact .con h k' (sims_trans hwf hD hs e₁ ks)
theorem sims_trans (hwf : WF sg) (hD : Std sg D) : ∀ {xs ys ys' zs : List D.U}, Sims sg D xs ys → ys = ys' →
    Sims sg D ys' zs → Sims sg D xs zs
  | _, _, _, _, .nil, _, .nil => .nil
  | _, _, _, _, .nil, e, .cons _ _ => by simp at e
  | _, _, _, _, .cons _ _, e, .nil => by simp at e
  | _, _, _, _, .cons h hs, e, .cons k ks => by
    simp only [List.cons.injEq] at e
    exact .cons (sim_trans hwf hD h e.1 k) (sims_trans hwf hD hs e.2 ks)
end

theorem sims_snoc {x y : D.U} (h : Sim sg D x y) : ∀ {xs ys : List D.U}, Sims sg D xs ys → Sims sg D (xs ++ [x]) (ys ++ [y])
  | _, _, .nil => .cons h .nil
  | _, _, .cons h' hs => .cons h' (sims_snoc h hs)

/-- one more argument -/
theorem Part.app {d i p vs ts₁ ts₂ x a b} (h : Part sg D d i p vs ts₁ ts₂) (hf : D.ty (cv sg D d i p vs) = .arrow a b)
    (hx : D.ty x = a) : ∃ ts₂', Part sg D d i p (vs ++ [x]) (ts₁ ++ [a]) ts₂' ∧
      D.app (cv sg D d i p vs) x = cv sg D d i p (vs ++ [x]) := by
  rw [h.ty] at hf
  cases ts₂ with
  | nil => simp [arrows] at hf
  | cons t ts =>
    simp only [arrows, Ty.arrow.injEq] at hf
    exact ⟨ts, ⟨h.lt, by rw [h.split, hf.1]; simp, h.typed.append (.cons hx .nil)⟩, by simp [cv, Dom.apps, List.foldl_append]⟩

theorem sim_app {f g x y : D.U} (hf : Sim sg D f g) (hx : Sim sg D x y) {a b a' b'} (tf : D.ty f = .arrow a b)
    (tg : D.ty g = .arrow a' b') (tx : D.ty x = a) (ty : D.ty y = a') : Sim sg D (D.app f x) (D.app g y) := by
  cases hf with
  | refl =>
    have e := tf.symm.trans tg
    simp only [Ty.arrow.injEq] at e
    rw [sim_eq hx (tx.trans (e.1.trans ty.symm))]; exact .refl _
  | con h h' hs =>
    obtain ⟨_, k, e⟩ := h.app tf tx
    obtain ⟨_, k', e'⟩ := h'.app tg ty
    rw [e, e']; exact .con k k' (sims_snoc hx hs)

/-! ## The classes -/

def simS (hwf : WF sg) (hD : Std sg D) : Setoid D.U := ⟨Sim sg D, .refl, sim_symm, fun h h' => sim_trans hwf hD h rfl h'⟩

section Classes
variable (hwf : WF sg) (hD : Std sg D) (π : Names D) (θ : Nat → Ty)

def cls (x : D.U) : Quotient (simS hwf hD) := Quotient.mk (simS hwf hD) x

theorem cls_eq {x y : D.U} : cls hwf hD x = cls hwf hD y ↔ Sim sg D x y :=
  ⟨fun h => Quotient.exact (s := simS hwf hD) h, fun h => Quotient.sound (s := simS hwf hD) h⟩

open Classical in
/-- names have the class of their value at their type; a constructor, of its value at any type -/
noncomputable def alg : Alg where
  T := Quotient (simS hwf hD)
  app F X := if h : ∃ q : D.U × D.U, F = cls hwf hD q.1 ∧ X = cls hwf hD q.2 ∧ ∃ a b, D.ty q.1 = .arrow a b ∧ D.ty q.2 = a
    then cls hwf hD (D.app h.choose.1 h.choose.2) else F
  bv _ := cls hwf hD (π 0 .tnil)
  cn x τ := cls hwf hD (π x (τ.subst θ))
  con c := if h : ∃ τ, ConOK sg c τ then cls hwf hD (D.con c h.choose) else cls hwf hD (π 0 .tnil)
end Classes

theorem con_sim {c τ τ'} (h : ConOK sg c τ) (h' : ConOK sg c τ') : Sim sg D (D.con c τ) (D.con c τ') := by
  obtain ⟨h1, _, p, rfl⟩ := h; obtain ⟨h2, _, p', rfl⟩ := h'
  exact .con (vs := []) (vs' := []) (ts₁ := []) (ts₁' := []) ⟨h1, rfl, .nil⟩ ⟨h2, rfl, .nil⟩ .nil

theorem erase_eval (hwf : WF sg) (hD : Std sg D) {π : Names D} (hπ : Good' π) {θ} (e : Nat → D.U) {t τ} (h : Has sg t τ) :
    t.erase.eval (alg hwf hD π θ) = cls hwf hD (t.eval D π θ e) ∧ D.ty (t.eval D π θ e) = τ.subst θ := by
  generalize hΔ : ([] : List Ty) = Δ at h
  induction h with
  | bv h => subst hΔ; simp at h
  | cn => exact ⟨rfl, hπ _ _⟩
  | @con c τ h =>
    have H : ∃ τ, ConOK sg c τ := ⟨_, h θ⟩
    refine ⟨?_, D.con_ty _ _⟩
    simp only [Tm.erase, UTm.eval, alg]; rw [dite_eq_left H]
    exact (cls_eq hwf hD).mpr (con_sim H.choose_spec (h θ))
  | @app a b s t _ _ iha ihb =>
    obtain ⟨ea, ta⟩ := iha; obtain ⟨eb, tb⟩ := ihb
    refine ⟨?_, D.app_ty ta tb⟩
    have H : ∃ q : D.U × D.U, cls hwf hD (a.eval D π θ e) = cls hwf hD q.1 ∧ cls hwf hD (b.eval D π θ e) = cls hwf hD q.2 ∧
        ∃ a b, D.ty q.1 = .arrow a b ∧ D.ty q.2 = a := ⟨(_, _), rfl, rfl, _, _, ta, tb⟩
    simp only [Tm.erase, UTm.eval]; rw [ea, eb]
    simp only [alg]; rw [dite_eq_left H]
    obtain ⟨h1, h2, _, _, t1, t2⟩ := H.choose_spec
    exact (cls_eq hwf hD).mpr (sim_symm (sim_app ((cls_eq hwf hD).mp h1) ((cls_eq hwf hD).mp h2) ta t1 tb t2))

/-- a true typed equation holds between the classes -/
theorem eq_erase (hwf : WF sg) (hD : Std sg D) {π : Names D} (hπ : Good' π) {θ} (e : Nat → D.U) {t u τ}
    (ht : Has sg t τ) (hu : Has sg u τ) (h : t.eval D π θ e = u.eval D π θ e) :
    t.erase.eval (alg hwf hD π θ) = u.erase.eval (alg hwf hD π θ) := by
  rw [(erase_eval hwf hD hπ e ht).1, (erase_eval hwf hD hπ e hu).1, h]

/-- an equation between terms of one type that holds between the classes is true -/
theorem erase_eq (hwf : WF sg) (hD : Std sg D) {π : Names D} (hπ : Good' π) {θ} (e : Nat → D.U) {t u τ}
    (ht : Has sg t τ) (hu : Has sg u τ) (h : t.erase.eval (alg hwf hD π θ) = u.erase.eval (alg hwf hD π θ)) :
    t.eval D π θ e = u.eval D π θ e := by
  obtain ⟨e1, t1⟩ := erase_eval hwf hD hπ (θ := θ) e ht
  obtain ⟨e2, t2⟩ := erase_eval hwf hD hπ (θ := θ) e hu
  rw [e1, e2] at h
  exact sim_eq ((cls_eq hwf hD).mp h) (t1.trans t2.symm)

theorem ev_sound {A : Alg} {I : List (UTm × UTm)} (hI : ∀ p ∈ I, p.1.eval A = p.2.eval A)
    {t u : UTm} (h : Ev I t u) : t.eval A = u.eval A := by
  induction h with
  | refl => rfl
  | step hp => exact hI _ hp
  | trans _ _ ih1 ih2 => exact ih1.trans ih2
  | app _ _ ih1 ih2 => simp only [UTm.eval, ih1, ih2]
end YUP.Ext
