/-
  YUP formalisation: polymorphism, read as the family of its instances.

  A top-level 'a is a type variable `tvar i`; a polymorphic name is one free variable per
  instance (rev at 'a list and rev at nat list are different variables). Proving with 'a is
  proving with a fixed type, as for an abstract type. `sound_inst`: what a derivation proves holds at every
  instance, with the type 'a := σ and the instances of names renamed by any function r, even
  one that merges two of them (rev at 'a and rev at nat, at 'a := nat). `sound_instL`: the same for
  several type variables. `file_sound`: in a file in order, every instance of every theorem holds
  wherever every instance of the definitions holds; `file_consistent`: so no theorem is Falsity.

  `no_value_in_every_type`: one value for all instances would be impossible, e.g. for
  `c : 'a` or `hd : 'a list -> 'a` there is no model.
-/
import YUP.Soundness

namespace YUP

/-! ## Instantiating a type variable -/

/-- τ with tvar i replaced by σ (parameter lists included) -/
def Ty.substTV : Ty → Nat → Ty → Ty
  | .list t,     i, σ => .list (t.substTV i σ)
  | .arrow a b,  i, σ => .arrow (a.substTV i σ) (b.substTV i σ)
  | .pair a b,   i, σ => .pair (a.substTV i σ) (b.substTV i σ)
  | .data d ps,  i, σ => .data d (ps.substTV i σ)
  | .tcons p ps, i, σ => .tcons (p.substTV i σ) (ps.substTV i σ)
  | .tvar j,     i, σ => if j = i then σ else .tvar j
  | t,           _, _ => t

/-- τ does not mention tvar i -/
def Ty.noTV (i : Nat) : Ty → Prop
  | .list t     => t.noTV i
  | .arrow a b  => a.noTV i ∧ b.noTV i
  | .pair a b   => a.noTV i ∧ b.noTV i
  | .data _ ps  => ps.noTV i
  | .tcons p ps => p.noTV i ∧ ps.noTV i
  | .tvar j     => j ≠ i
  | _           => True

/-- no declaration mentions tvar i: 'a is not an abstract type of the declarations -/
def Sig.noTV (sg : Sig) (i : Nat) : Prop :=
  ∀ d, ∀ as ∈ (sg.decl d).ctors, ∀ τ, Arg.ty τ ∈ as → τ.noTV i

def F.instT (i : Nat) (σ : Ty) : F → F
  | .and a b  => .and (a.instT i σ) (b.instT i σ)
  | .or a b   => .or (a.instT i σ) (b.instT i σ)
  | .imp a b  => .imp (a.instT i σ) (b.instT i σ)
  | .eq t u τ => .eq t u (τ.substTV i σ)
  | .all τ a  => .all (τ.substTV i σ) (a.instT i σ)
  | .ex τ a   => .ex (τ.substTV i σ) (a.instT i σ)
  | .allP a   => .allP (a.instT i σ)
  | a         => a

/-! ## Renaming term variables: the instances of names -/

def Tm.ren (r : Nat → Nat) : Tm → Tm
  | .fv x     => .fv (r x)
  | .app f a  => .app (f.ren r) (a.ren r)
  | .suc t    => .suc (t.ren r)
  | .cons a b => .cons (a.ren r) (b.ren r)
  | .pair a b => .pair (a.ren r) (b.ren r)
  | t         => t

def F.ren (r : Nat → Nat) : F → F
  | .and a b  => .and (a.ren r) (b.ren r)
  | .or a b   => .or (a.ren r) (b.ren r)
  | .imp a b  => .imp (a.ren r) (b.ren r)
  | .eq t u τ => .eq (t.ren r) (u.ren r) τ
  | .all τ a  => .all τ (a.ren r)
  | .ex τ a   => .ex τ (a.ren r)
  | .allP a   => .allP (a.ren r)
  | .tp t     => .tp (t.ren r)
  | a         => a

/-- the instance of a top-level formula: 'a := σ, and the names renamed to their instances -/
def F.inst (i : Nat) (σ : Ty) (r : Nat → Nat) (a : F) : F := (a.instT i σ).ren r

theorem Tm.eval_ren (M : Model) (ρ e : Nat → V) (r : Nat → Nat) (t : Tm) :
    (t.ren r).eval M ρ e = t.eval M (ρ ∘ r) e := by
  induction t with
  | app f a ihf iha => simp [Tm.ren, Tm.eval, ihf, iha]
  | suc t ih => simp [Tm.ren, Tm.eval, ih]
  | cons a b iha ihb => simp [Tm.ren, Tm.eval, iha, ihb]
  | pair a b iha ihb => simp [Tm.ren, Tm.eval, iha, ihb]
  | _ => simp [Tm.ren, Tm.eval]

theorem F.eval_ren (M : Model) (ρ : Nat → V) (v : Nat → Prop) (r : Nat → Nat) (a : F) :
    ∀ e ep, (a.ren r).eval M ρ e v ep ↔ a.eval M (ρ ∘ r) e v ep := by
  induction a with
  | and a b iha ihb => intro e ep; simp [F.ren, F.eval, iha, ihb]
  | or a b iha ihb => intro e ep; simp [F.ren, F.eval, iha, ihb]
  | imp a b iha ihb => intro e ep; simp [F.ren, F.eval, iha, ihb]
  | eq t u τ => intro e ep; simp [F.ren, F.eval, Tm.eval_ren]
  | all τ a ih => intro e ep; simp [F.ren, F.eval, ih]
  | ex τ a ih => intro e ep; simp [F.ren, F.eval, ih]
  | allP a ih => intro e ep; simp [F.ren, F.eval, ih]
  | tp t => intro e ep; simp [F.ren, F.eval, Tm.eval_ren]
  | _ => intro e ep; simp [F.ren, F.eval]

/-! ## The model at an instance: tvar i means σ -/

def Model.inst (M : Model) (i : Nat) (σ : Ty) : Model where
  app := M.app
  tv j w := if j = i then M.has σ w else M.tv j w
  sig := M.sig
  app_con := M.app_con

theorem hasWith_noTV (M : Model) (i : Nat) (σ : Ty) (DS : Nat → List (V → Prop) → V → Prop)
    (P : List (V → Prop)) : ∀ τ : Ty, τ.noTV i →
      hasWith (M.inst i σ) DS P τ = hasWith M DS P τ ∧
      hasWithL (M.inst i σ) DS P τ = hasWithL M DS P τ := by
  intro τ
  induction τ with
  | list t ih =>
    intro h; refine ⟨?_, by simp [hasWithL]⟩
    funext v; simp only [hasWith, (ih h).1]
  | arrow a b iha ihb =>
    intro h; simp only [Ty.noTV] at h; refine ⟨?_, by simp [hasWithL]⟩
    funext v; simp only [hasWith, (iha h.1).1, (ihb h.2).1]; rfl
  | pair a b iha ihb =>
    intro h; simp only [Ty.noTV] at h; refine ⟨?_, by simp [hasWithL]⟩
    funext v; simp only [hasWith, (iha h.1).1, (ihb h.2).1]
  | data d qs ihq =>
    intro h; simp only [Ty.noTV] at h; refine ⟨?_, by simp [hasWithL]⟩
    funext v; simp only [hasWith, (ihq h).2]
  | tcons p qs ihp ihq =>
    intro h; simp only [Ty.noTV] at h
    refine ⟨by funext v; simp [hasWith], ?_⟩
    simp only [hasWithL, (ihp h.1).1, (ihq h.2).2]
  | tvar j =>
    intro h; simp only [Ty.noTV] at h
    refine ⟨?_, by simp [hasWithL]⟩
    funext v; simp [hasWith, Model.inst, h]
  | _ => intro _; exact ⟨by funext v; simp [hasWith], by simp [hasWithL]⟩

theorem dataSem_inst (M : Model) (i : Nat) (σ : Ty) (hi : M.sig.noTV i) :
    ∀ d, dataSem (M.inst i σ) d = dataSem M d := by
  intro d
  induction d using Nat.strongRecOn with
  | ind d ih =>
    have hr : restrict (M.inst i σ) d = restrict M d := by
      funext d' P' w; by_cases hd : d' < d
      · simp [restrict, hd, ih d' hd]
      · simp [restrict, hd]
    funext P v
    rw [dataSem_unfold, dataSem_unfold, hr]
    apply propext
    have hc : ∀ S, Closed (M.inst i σ) d P (restrict M d) S ↔ Closed M d P (restrict M d) S := by
      intro S
      have hs : (M.inst i σ).sig = M.sig := rfl
      have ha : ∀ c, c < (M.sig.decl d).ctors.length → ∀ args,
          Forall2 (ArgOK (M.inst i σ) (restrict M d) P S) (M.sig.args d c) args ↔
          Forall2 (ArgOK M (restrict M d) P S) (M.sig.args d c) args := by
        intro c hc args
        have hmem := args_mem hc
        constructor
        · intro h; apply forall2_imp _ h
          intro a w ha hw
          cases a with
          | self => exact hw
          | ty τ =>
            simp only [ArgOK] at hw ⊢
            rwa [(hasWith_noTV M i σ _ P τ (hi d _ hmem τ ha)).1] at hw
        · intro h; apply forall2_imp _ h
          intro a w ha hw
          cases a with
          | self => exact hw
          | ty τ =>
            simp only [ArgOK] at hw ⊢
            rwa [(hasWith_noTV M i σ _ P τ (hi d _ hmem τ ha)).1]
      simp only [Closed, hs]
      constructor
      · intro h c args hc hargs; exact h c args hc ((ha c hc args).mpr hargs)
      · intro h c args hc hargs; exact h c args hc ((ha c hc args).mp hargs)
    exact ⟨fun h S hS => h S ((hc S).mpr hS), fun h S hS => h S ((hc S).mp hS)⟩

/-- σ is a type, not a list of parameters -/
def Ty.notList : Ty → Prop
  | .tcons _ _ => False
  | _          => True

theorem hasWith_inst (M : Model) (i : Nat) (σ : Ty) (hi : M.sig.noTV i) (hσ : σ.notList) : ∀ τ : Ty,
    hasWith (M.inst i σ) (dataSem (M.inst i σ)) [] τ = hasWith M (dataSem M) [] (τ.substTV i σ) ∧
    hasWithL (M.inst i σ) (dataSem (M.inst i σ)) [] τ = hasWithL M (dataSem M) [] (τ.substTV i σ) := by
  have hd : dataSem (M.inst i σ) = dataSem M := funext (dataSem_inst M i σ hi)
  intro τ
  rw [hd]
  induction τ with
  | list t ih =>
    refine ⟨?_, by simp [Ty.substTV, hasWithL]⟩
    funext v; simp only [Ty.substTV, hasWith, ih.1]
  | arrow a b iha ihb =>
    refine ⟨?_, by simp [Ty.substTV, hasWithL]⟩
    funext v; simp only [Ty.substTV, hasWith, iha.1, ihb.1]; rfl
  | pair a b iha ihb =>
    refine ⟨?_, by simp [Ty.substTV, hasWithL]⟩
    funext v; simp only [Ty.substTV, hasWith, iha.1, ihb.1]
  | data d qs ihq =>
    refine ⟨?_, by simp [Ty.substTV, hasWithL]⟩
    funext v; simp only [Ty.substTV, hasWith, ihq.2]
  | tcons p qs ihp ihq =>
    refine ⟨by funext v; simp [Ty.substTV, hasWith], ?_⟩
    simp only [Ty.substTV, hasWithL, ihp.1, ihq.2]
  | tvar j =>
    refine ⟨?_, ?_⟩
    rotate_left
    · by_cases h : j = i
      · simp only [Ty.substTV, h, ite_true, hasWithL]
        cases σ <;> simp_all [Ty.notList, hasWithL]
      · simp [Ty.substTV, hasWithL, h]
    funext v
    by_cases h : j = i
    · simp [Ty.substTV, hasWith, Model.inst, h, Model.has]
    · simp [Ty.substTV, hasWith, Model.inst, h]
  | _ => exact ⟨by funext v; simp [Ty.substTV, hasWith], by simp [Ty.substTV, hasWithL]⟩

theorem Model.has_inst (M : Model) (i : Nat) (σ : Ty) (hi : M.sig.noTV i) (hσ : σ.notList) (τ : Ty) :
    (M.inst i σ).has τ = M.has (τ.substTV i σ) :=
  (hasWith_inst M i σ hi hσ τ).1

theorem Tm.eval_inst (M : Model) (i : Nat) (σ : Ty) (ρ e : Nat → V) (t : Tm) :
    t.eval (M.inst i σ) ρ e = t.eval M ρ e := by
  induction t with
  | app f a ihf iha => simp only [Tm.eval, ihf, iha]; rfl
  | suc t ih => simp [Tm.eval, ih]
  | cons a b iha ihb => simp [Tm.eval, iha, ihb]
  | pair a b iha ihb => simp [Tm.eval, iha, ihb]
  | _ => simp [Tm.eval]

theorem F.eval_inst (M : Model) (i : Nat) (σ : Ty) (hi : M.sig.noTV i) (hσ : σ.notList) (ρ : Nat → V)
    (v : Nat → Prop) (a : F) :
    ∀ e ep, a.eval (M.inst i σ) ρ e v ep ↔ (a.instT i σ).eval M ρ e v ep := by
  induction a with
  | and a b iha ihb => intro e ep; simp [F.instT, F.eval, iha, ihb]
  | or a b iha ihb => intro e ep; simp [F.instT, F.eval, iha, ihb]
  | imp a b iha ihb => intro e ep; simp [F.instT, F.eval, iha, ihb]
  | eq t u τ => intro e ep; simp [F.instT, F.eval, Tm.eval_inst]
  | all τ a ih => intro e ep; simp [F.instT, F.eval, ih, Model.has_inst M i σ hi hσ]
  | ex τ a ih => intro e ep; simp [F.instT, F.eval, ih, Model.has_inst M i σ hi hσ]
  | allP a ih => intro e ep; simp [F.instT, F.eval, ih]
  | tp t => intro e ep; simp [F.instT, F.eval, Tm.eval_inst]
  | _ => intro e ep; simp [F.instT, F.eval]

/-! ## Instances of what a derivation proves -/

/-- If ψ;Γ ⊢ a, then every instance of a holds wherever the same instance of Γ holds: 'a := σ,
    and each name x of ψ renamed to r x, a name of ψ' of the instantiated type. r may merge
    names, e.g. rev at 'a and rev at nat both become rev at nat when 'a := nat. -/
theorem sound_inst {sg : Sig} (hwf : sg.WF) {ψ : Ctx} {Γ : List F} {a : F} (d : D sg ψ Γ a)
    (i : Nat) (σ : Ty) (hi : sg.noTV i) (hσ : σ.notList) (r : Nat → Nat) (ψ' : Ctx)
    (hψ : ∀ x τ, lookup ψ x = some τ → lookup ψ' (r x) = some (τ.substTV i σ)) :
    ∀ (M : Model), M.sig = sg → ∀ (ρ e : Nat → V) (v ep : Nat → Prop),
      Respects M ψ' ρ → Holds M ρ e v ep (Γ.map (F.inst i σ r)) →
      (a.inst i σ r).eval M ρ e v ep := by
  intro M hM ρ e v ep hρ hG
  have hiM : M.sig.noTV i := hM ▸ hi
  have key : ∀ g : F, (g.inst i σ r).eval M ρ e v ep ↔ g.eval (M.inst i σ) (ρ ∘ r) e v ep := by
    intro g
    rw [F.inst, F.eval_ren, F.eval_inst M i σ hiM hσ]
  rw [key]
  refine sound hwf d (M.inst i σ) hM (ρ ∘ r) e v ep ?_ ?_
  · intro x τ hx
    rw [Model.has_inst M i σ hiM hσ]
    exact hρ (r x) _ (hψ x τ hx)
  · intro g hg
    exact (key g).mp (hG _ (List.mem_map.mpr ⟨g, hg, rfl⟩))

/-- so a derivation from no hypotheses proves every instance -/
theorem sound_inst_nil {sg : Sig} (hwf : sg.WF) {ψ : Ctx} {a : F} (d : D sg ψ [] a)
    (i : Nat) (σ : Ty) (hi : sg.noTV i) (hσ : σ.notList) (r : Nat → Nat) (ψ' : Ctx)
    (hψ : ∀ x τ, lookup ψ x = some τ → lookup ψ' (r x) = some (τ.substTV i σ))
    (M : Model) (hM : M.sig = sg) (ρ e : Nat → V) (v ep : Nat → Prop) (hρ : Respects M ψ' ρ) :
    (a.inst i σ r).eval M ρ e v ep :=
  sound_inst hwf d i σ hi hσ r ψ' hψ M hM ρ e v ep hρ (by intro g hg; simp at hg)

/-- merging instances: rev at 'a (variable 0) and rev at nat (variable 1) both become rev at
    nat (variable 1) when 'a := nat, and the types agree as sound_inst needs -/
example : let τ := fun t => Ty.arrow (.list t) (.list t)
    ∀ x τ', lookup [(0, τ (.tvar 0)), (1, τ .nat)] x = some τ' →
      lookup [(1, τ .nat)] ((fun _ => 1) x) = some (τ'.substTV 0 .nat) := by
  intro τ x τ' h
  simp only [lookup] at h
  by_cases h0 : x = 0
  · simp [h0] at h; subst h; simp [τ, lookup, Ty.substTV]
  · by_cases h1 : x = 1
    · simp [h1] at h; subst h; simp [τ, lookup, Ty.substTV]
    · simp [h0, h1] at h


/-! ## Several instantiations, and a file in order -/

/-- one instantiation: 'a := σ, with the names renamed by r -/
structure TStep where
  i : Nat
  σ : Ty
  r : Nat → Nat

/-- r maps the names of ψ to names of ψ of the instantiated type: ψ has every instance used -/
def TStep.ok (sg : Sig) (ψ : Ctx) (s : TStep) : Prop :=
  sg.noTV s.i ∧ s.σ.notList ∧ ∀ x τ, lookup ψ x = some τ → lookup ψ (s.r x) = some (τ.substTV s.i s.σ)

/-- the instance of a after the steps L, in order (several type variables, one at a time) -/
def F.instL (L : List TStep) (a : F) : F := L.foldl (fun b s => b.inst s.i s.σ s.r) a

theorem F.instL_append (L L' : List TStep) (a : F) : a.instL (L ++ L') = (a.instL L).instL L' := by
  simp [F.instL, List.foldl_append]

/-- the steps read in a model: some model of the same declarations gives the same truth -/
theorem instL_key {sg : Sig} {ψ : Ctx} : ∀ (L : List TStep), (∀ s ∈ L, s.ok sg ψ) →
    ∀ (M : Model), M.sig = sg → ∀ (ρ : Nat → V), Respects M ψ ρ →
      ∃ (M' : Model) (ρ' : Nat → V), M'.sig = sg ∧ Respects M' ψ ρ' ∧
        ∀ (g : F) (v : Nat → Prop) (e : Nat → V) (ep : Nat → Prop),
          (g.instL L).eval M ρ e v ep ↔ g.eval M' ρ' e v ep
  | [], _, M, hM, ρ, hρ => ⟨M, ρ, hM, hρ, fun _ _ _ _ => by simp [F.instL]⟩
  | s :: L, hL, M, hM, ρ, hρ => by
    obtain ⟨hi, hσ, hψ⟩ := hL s (by simp)
    obtain ⟨M1, ρ1, hM1, hρ1, hk⟩ := instL_key L (fun t ht => hL t (by simp [ht])) M hM ρ hρ
    have hiM : M1.sig.noTV s.i := hM1 ▸ hi
    refine ⟨M1.inst s.i s.σ, ρ1 ∘ s.r, hM1, ?_, ?_⟩
    · intro x τ hx
      rw [Model.has_inst M1 s.i s.σ hiM hσ]
      exact hρ1 (s.r x) _ (hψ x τ hx)
    · intro g v e ep
      have : g.instL (s :: L) = (g.inst s.i s.σ s.r).instL L := by simp [F.instL]
      rw [this, hk, F.inst, F.eval_ren, F.eval_inst M1 s.i s.σ hiM hσ]

/-- sound_inst for any number of type variables: every instance of what a derivation proves
    holds wherever the same instance of its hypotheses holds -/
theorem sound_instL {sg : Sig} (hwf : sg.WF) {ψ : Ctx} {Γ : List F} {a : F} (d : D sg ψ Γ a)
    (L : List TStep) (hL : ∀ s ∈ L, s.ok sg ψ) :
    ∀ (M : Model), M.sig = sg → ∀ (ρ e : Nat → V) (v ep : Nat → Prop),
      Respects M ψ ρ → Holds M ρ e v ep (Γ.map (F.instL L)) → (a.instL L).eval M ρ e v ep := by
  intro M hM ρ e v ep hρ hG
  obtain ⟨M', ρ', hM', hρ', hk⟩ := instL_key L hL M hM ρ hρ
  rw [hk]
  refine sound hwf d M' hM' ρ' e v ep hρ' ?_
  intro g hg
  exact (hk g v e ep).mp (hG _ (List.mem_map.mpr ⟨g, hg, rfl⟩))

/-- an entry of a file: a definition (assumed) or a theorem -/
structure Item where
  a   : F
  thm : Bool

/-- a file in order: each theorem is derived from instances of earlier entries (definitions and
    theorems), as the checker uses them: each stored entry at the types each use fixes -/
def FileOK (sg : Sig) (ψ : Ctx) (items : List Item) : Prop :=
  ∀ k (hk : k < items.length), items[k].thm = true →
    ∃ Γ, D sg ψ Γ items[k].a ∧
      ∀ g ∈ Γ, ∃ j, ∃ hj : j < k, ∃ L : List TStep, (∀ s ∈ L, s.ok sg ψ) ∧
        g = (items[j]'(Nat.lt_trans hj hk)).a.instL L

/-- if every instance of the definitions holds, so does every instance of every theorem -/
theorem file_sound {sg : Sig} (hwf : sg.WF) {ψ : Ctx} {items : List Item} (hf : FileOK sg ψ items)
    (M : Model) (hM : M.sig = sg) (ρ e : Nat → V) (v ep : Nat → Prop) (hρ : Respects M ψ ρ)
    (hdefs : ∀ j (hj : j < items.length), items[j].thm = false →
      ∀ L : List TStep, (∀ s ∈ L, s.ok sg ψ) → (items[j].a.instL L).eval M ρ e v ep) :
    ∀ k (hk : k < items.length) (L : List TStep), (∀ s ∈ L, s.ok sg ψ) →
      (items[k].a.instL L).eval M ρ e v ep := by
  intro k
  induction k using Nat.strongRecOn with
  | _ k ih =>
    intro hk L hL
    cases hthm : items[k].thm with
    | false => exact hdefs k hk hthm L hL
    | true =>
      obtain ⟨Γ, d, hΓ⟩ := hf k hk hthm
      refine sound_instL hwf d L hL M hM ρ e v ep hρ ?_
      intro g hg
      obtain ⟨h, hh, rfl⟩ := List.mem_map.mp hg
      obtain ⟨j, hj, L', hL', rfl⟩ := hΓ h hh
      rw [← F.instL_append]
      exact ih j hj (Nat.lt_trans hj hk) (L' ++ L) (by
        intro s hs
        rcases List.mem_append.mp hs with h1 | h1
        · exact hL' s h1
        · exact hL s h1)

/-- so if the definitions can all be true at every instance, no theorem of the file is Falsity -/
theorem file_consistent {sg : Sig} (hwf : sg.WF) {ψ : Ctx} {items : List Item} (hf : FileOK sg ψ items)
    (hsat : ∃ (M : Model) (ρ e : Nat → V) (v ep : Nat → Prop), M.sig = sg ∧ Respects M ψ ρ ∧
      ∀ j (hj : j < items.length), items[j].thm = false →
        ∀ L : List TStep, (∀ s ∈ L, s.ok sg ψ) → (items[j].a.instL L).eval M ρ e v ep) :
    ∀ k (hk : k < items.length), items[k].a = .bot → items[k].thm = false := by
  intro k hk hbot
  obtain ⟨M, ρ, e, v, ep, hM, hρ, hdefs⟩ := hsat
  have h := file_sound hwf hf M hM ρ e v ep hρ hdefs k hk [] (by simp)
  rw [hbot] at h
  simp [F.instL, F.eval] at h

/-! ## One value for every instance is impossible -/

theorem no_value_in_every_type (M : Model) (v : V) : ¬ (M.has .nat v ∧ M.has .bool v) := by
  rintro ⟨⟨k, hk⟩, ⟨b, hb⟩⟩
  rw [hk] at hb; cases hb

/-- `c : 'a` as one value: none -/
theorem no_constant_of_every_type (M : Model) : ¬ ∃ c, ∀ τ, M.has τ c :=
  fun ⟨c, h⟩ => no_value_in_every_type M c ⟨h .nat, h .bool⟩

/-- `hd : 'a list -> 'a` as one value: none, since hd [] would have to be in every type -/
theorem no_hd_of_every_type (M : Model) : ¬ ∃ h, ∀ τ, M.has (.arrow (.list τ) τ) h := by
  rintro ⟨h, hh⟩
  have hnil : ∀ τ, M.has (.list τ) .nil := fun τ => ⟨[], rfl, by simp⟩
  exact no_value_in_every_type M (M.app h .nil) ⟨hh .nat _ (hnil .nat), hh .bool _ (hnil .bool)⟩

end YUP
