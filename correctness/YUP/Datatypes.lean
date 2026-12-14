/-
  YUP formalisation: lemmas about declared datatypes.

  - instantiating parameters is the same as interpreting them (`hasWith_subst`);
  - argument types only use earlier datatypes, so the restricted meaning used inside
    `dataSem` agrees with the full one (`hasWith_agree`);
  - constructors build values of their datatype (`has_con`), and those are all of them
    (`has_data_elim`, used for induction).
-/
import YUP.Rules

namespace YUP

/-! ## Parameters -/

theorem hasWith_nth (M : Model) (DS : Nat → List (V → Prop) → V → Prop) (penv : List (V → Prop)) :
    ∀ (ps : Ty) (i : Nat),
      hasWith M DS penv (ps.nth i) = (hasWithL M DS penv ps).getD i (fun _ => False) := by
  intro ps
  induction ps with
  | tcons p qs _ ihq =>
    intro i
    cases i with
    | zero => simp [Ty.nth, hasWithL]
    | succ j => simp [Ty.nth, hasWithL, ihq j]
  | _ => intro i; cases i <;> (funext v; simp [Ty.nth, hasWith, hasWithL])

theorem hasWith_subst (M : Model) (DS : Nat → List (V → Prop) → V → Prop) (penv : List (V → Prop))
    (ps : Ty) : ∀ τ : Ty,
      hasWith M DS penv (τ.subst ps) = hasWith M DS (hasWithL M DS penv ps) τ ∧
      hasWithL M DS penv (τ.substL ps) = hasWithL M DS (hasWithL M DS penv ps) τ := by
  intro τ
  induction τ with
  | list t ih =>
    refine ⟨?_, by simp [Ty.substL, hasWithL]⟩
    funext v; simp only [Ty.subst, hasWith, ih.1]
  | arrow a b iha ihb =>
    refine ⟨?_, by simp [Ty.substL, hasWithL]⟩
    funext v; simp only [Ty.subst, hasWith, iha.1, ihb.1]
  | pair a b iha ihb =>
    refine ⟨?_, by simp [Ty.substL, hasWithL]⟩
    funext v; simp only [Ty.subst, hasWith, iha.1, ihb.1]
  | data d qs ihq =>
    refine ⟨?_, by simp [Ty.substL, hasWithL]⟩
    funext v; simp only [Ty.subst, hasWith, ihq.2]
  | param i =>
    refine ⟨?_, by simp [Ty.substL, hasWithL]⟩
    rw [Ty.subst, hasWith_nth]; funext v; simp [hasWith]
  | tcons p qs ihp ihq =>
    refine ⟨?_, ?_⟩
    · funext v; simp [Ty.subst, hasWith]
    · simp only [Ty.substL, hasWithL, ihp.1, ihq.2]
  | _ => exact ⟨by funext v; simp [Ty.subst, hasWith], by simp [Ty.substL, hasWithL]⟩

/-! ## Meanings that agree on the earlier datatypes give the same values -/

theorem hasWith_agree (M : Model) (DS1 DS2 : Nat → List (V → Prop) → V → Prop) (d : Nat)
    (h : ∀ d', d' < d → DS1 d' = DS2 d') (penv : List (V → Prop)) : ∀ τ : Ty, τ.earlier d →
      hasWith M DS1 penv τ = hasWith M DS2 penv τ ∧ hasWithL M DS1 penv τ = hasWithL M DS2 penv τ := by
  intro τ
  induction τ with
  | list t ih =>
    intro he; refine ⟨?_, by simp [hasWithL]⟩
    funext v; simp only [hasWith, (ih he).1]
  | arrow a b iha ihb =>
    intro he; simp only [Ty.earlier] at he; refine ⟨?_, by simp [hasWithL]⟩
    funext v; simp only [hasWith, (iha he.1).1, (ihb he.2).1]
  | pair a b iha ihb =>
    intro he; simp only [Ty.earlier] at he; refine ⟨?_, by simp [hasWithL]⟩
    funext v; simp only [hasWith, (iha he.1).1, (ihb he.2).1]
  | data d' qs ihq =>
    intro he; simp only [Ty.earlier] at he; refine ⟨?_, by simp [hasWithL]⟩
    funext v; simp only [hasWith, (ihq he.2).2, h d' he.1]
  | tcons p qs ihp ihq =>
    intro he; simp only [Ty.earlier] at he
    refine ⟨by funext v; simp [hasWith], ?_⟩
    simp only [hasWithL, (ihp he.1).1, (ihq he.2).2]
  | _ => intro _; exact ⟨by funext v; simp [hasWith], by simp [hasWithL]⟩

/-! ## Datatype values -/

/-- the meaning of the datatypes declared before d, as used inside `dataSem` -/
def restrict (M : Model) (d : Nat) : Nat → List (V → Prop) → V → Prop :=
  fun d' P' w => if _h : d' < d then dataSem M d' P' w else False

theorem dataSem_unfold (M : Model) (d : Nat) (P : List (V → Prop)) (v : V) :
    dataSem M d P v = ∀ S : V → Prop, Closed M d P (restrict M d) S → S v := by
  rw [dataSem]; rfl

theorem restrict_agree (M : Model) (d : Nat) (P : List (V → Prop)) (τ : Ty) (he : τ.earlier d) :
    hasWith M (restrict M d) P τ = hasWith M (dataSem M) P τ :=
  (hasWith_agree M _ _ d (fun d' hd => by funext P' w; simp [restrict, hd]) P τ he).1

/-- the parameters of `data d ps`, as meanings -/
def Model.params (M : Model) (ps : Ty) : List (V → Prop) := hasWithL M (dataSem M) [] ps

theorem has_data (M : Model) (d : Nat) (ps : Ty) (v : V) :
    M.has (.data d ps) v = dataSem M d (M.params ps) v := rfl

/-- an argument of type `Arg.type d ps a` -/
theorem has_argType (M : Model) (d : Nat) (ps : Ty) (τ : Ty) (he : τ.earlier d) :
    M.has (Arg.type d ps (.ty τ)) = hasWith M (restrict M d) (M.params ps) τ := by
  rw [restrict_agree M d _ τ he]
  exact (hasWith_subst M (dataSem M) [] ps τ).1

theorem args_mem {sg : Sig} {d c : Nat} (hc : c < (sg.decl d).ctors.length) :
    sg.args d c ∈ (sg.decl d).ctors := by
  simp only [Sig.args, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hc, Option.getD_some]
  exact List.getElem_mem hc

theorem forall2_imp {α β : Type} {R R' : α → β → Prop} {as : List α} {bs : List β}
    (h : ∀ a b, a ∈ as → R a b → R' a b) (f : Forall2 R as bs) : Forall2 R' as bs := by
  induction f with
  | nil => exact .nil
  | cons r _ ih =>
    exact .cons (h _ _ (List.mem_cons_self ..) r)
      (ih (fun a b ha => h a b (List.mem_cons_of_mem _ ha)))

theorem forall2_length {α β : Type} {R : α → β → Prop} {as : List α} {bs : List β}
    (f : Forall2 R as bs) : as.length = bs.length := by
  induction f with
  | nil => rfl
  | cons _ _ ih => simp [ih]

theorem forall2_append {α β : Type} {R : α → β → Prop} {as as' : List α} {bs bs' : List β}
    (f : Forall2 R as bs) (f' : Forall2 R as' bs') : Forall2 R (as ++ as') (bs ++ bs') := by
  induction f with
  | nil => exact f'
  | cons r _ ih => exact .cons r ih

/-- constructors build values of their datatype -/
theorem has_con (M : Model) (hwf : M.sig.WF) {d c : Nat} (ps : Ty) (args : List V)
    (hc : c < (M.sig.decl d).ctors.length)
    (hargs : Forall2 (fun a w => M.has (Arg.type d ps a) w) (M.sig.args d c) args) :
    M.has (.data d ps) (.con d c args) := by
  rw [has_data, dataSem_unfold]
  intro S hS
  apply hS c args hc
  refine forall2_imp (fun a w ha hw => ?_) hargs
  cases a with
  | self =>
    simp only [ArgOK]
    rw [Arg.type, has_data, dataSem_unfold] at hw
    exact hw S hS
  | ty τ =>
    simp only [ArgOK]
    have he := hwf d _ (args_mem hc) τ ha
    rwa [has_argType M d ps τ he] at hw

/-- every value of a datatype is in every set closed under its constructors -/
theorem has_data_elim (M : Model) {d : Nat} {ps : Ty} {v : V} (h : M.has (.data d ps) v)
    (S : V → Prop) (hS : Closed M d (M.params ps) (restrict M d) S) : S v := by
  rw [has_data, dataSem_unfold] at h
  exact h S hS

/-- a constructor, applied one argument at a time, has the curried constructor type -/
theorem has_con_partial (M : Model) (hwf : M.sig.WF) {d c : Nat} (ps : Ty)
    (hc : c < (M.sig.decl d).ctors.length) :
    ∀ (rest pre : List Arg) (args : List V), pre ++ rest = M.sig.args d c →
      Forall2 (fun a w => M.has (Arg.type d ps a) w) pre args →
      M.has (arrows (rest.map (Arg.type d ps)) (.data d ps)) (.con d c args) := by
  intro rest
  induction rest with
  | nil =>
    intro pre args hpre hargs
    simp only [List.append_nil] at hpre; subst hpre
    exact has_con M hwf ps args hc hargs
  | cons a rest ih =>
    intro pre args hpre hargs x hx
    have hlen : args.length < (M.sig.args d c).length := by
      rw [← hpre, ← forall2_length hargs]; simp
    rw [M.app_con d c args x hlen]
    exact ih (pre ++ [a]) (args ++ [x]) (by simp [← hpre])
      (forall2_append hargs (.cons hx .nil))

theorem has_ctorTy (M : Model) (hwf : M.sig.WF) {d c : Nat} (ps : Ty)
    (hc : c < (M.sig.decl d).ctors.length) :
    M.has (ctorTy M.sig d c ps) (.con d c []) :=
  has_con_partial M hwf ps hc _ [] [] (by simp) .nil

end YUP
