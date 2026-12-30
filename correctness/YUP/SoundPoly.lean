/-
  YUP formalisation: the rules of the notes (Notes.lean) are sound in every standard model.

  `sound`: if Σ ; Γ₀ ; ψ ; Γ ⊢ A, then A is true in every standard model where the entries Γ₀ are true at every
  type without type parameters, at every choice of such types for the type parameters of the proof, wherever Γ is.
-/
import YUP.Typing
namespace YUP.Ext

/-! ## Soundness -/

variable {S : File} {sg : Nat → Decl} {D : Dom} {tr : D.U → Prop}

def Hyps (tr : D.U → Prop) (π : Names D) (θ : Nat → Ty) (v : Nat → Prop) (e : Nat → D.U) (ep : Nat → Prop) (Γ : List F) : Prop :=
  ∀ g ∈ Γ, g.eval D π θ tr v e ep

theorem Hyps.cons {π : Names D} {θ v e ep Γ a} (ha : a.eval D π θ tr v e ep) (h : Hyps tr π θ v e ep Γ) :
    Hyps tr π θ v e ep (a :: Γ) := by
  intro g hg
  rcases List.mem_cons.mp hg with rfl | hg
  · exact ha
  · exact h g hg

theorem has_ty (hD : Std sg D) {π : Names D} (hπ : Good' π) {θ e t τ} (h : Has sg t τ) :
    D.ty (t.eval D π θ e) = τ.subst θ := by
  have h' : Typ D.conOK [] t τ := by rw [hD.conOK]; exact h
  exact eval_ty hπ (Δ := []) (by intro i τ hi; simp at hi) h'

/-- M ⊨ Γ₀ -/
def EntsOK (S : File) (tr : D.U → Prop) (π : Names D) (v : Nat → Prop) : Prop := ∀ it ∈ S.ents, Valid S.dt D π tr v it.a

theorem Hyp.sound {π : Names D} {θ v e ep Γ a} (h : Hyp S Γ a) (h0 : EntsOK S tr π v)
    (hθ : Closed S.dt θ) (hG : Hyps tr π θ v e ep Γ) : a.eval D π θ tr v e ep := by
  cases h with
  | entry σ h hσ => exact (h0 _ h).inst σ hσ θ hθ e ep
  | hypothesis h => exact hG _ h

theorem spine_sound (hwf : WF S.dt) (hD : Std S.dt D) {π : Names D} (hπ : Good' π) {ψ Γ θ v e ep a c} (s : Spine S ψ Γ a c)
    (h0 : EntsOK S tr π v) (hθ : Closed S.dt θ) (hG : Hyps tr π θ v e ep Γ) : a.eval D π θ tr v e ep → c.eval D π θ tr v e ep := by
  induction s with
  | id => exact id
  | imp hb _ ih => exact fun h => ih (h (hb.sound h0 hθ hG))
  | all ht _ ih => exact fun h => ih ((open_tm (ht.has hwf) hD.conOK _ _ _).mpr (h _ (has_ty hD hπ (ht.has hwf))))

theorem ins_sound {π : Names D} {ψ φ θ v e a c} (i : Ins S ψ φ a c) :
    ∀ {ep}, a.eval D π θ tr v e ep → c.eval D π θ tr v e ep := by
  induction i with
  | id => exact id
  | step B hB _ ih =>
    intro ep h; apply ih
    rw [F.eval_openP B hB.lc.1 hB.lc.2, ins_zero]; exact h _

theorem EqHyp.sound (hwf : WF S.dt) (hD : Std S.dt D) {π : Names D} (hπ : Good' π) {ψ Γ θ v e ep a b}
    (h : EqHyp S ψ Γ a b) (h0 : EntsOK S tr π v) (hθ : Closed S.dt θ) (hG : Hyps tr π θ v e ep Γ) :
    a.eval D π θ e = b.eval D π θ e ∧ a.erase.eval (alg hwf hD π θ) = b.erase.eval (alg hwf hD π θ) := by
  obtain ⟨_, h, h1, h2⟩ := h
  have := h.sound h0 hθ hG
  exact ⟨this, eq_erase hwf hD hπ e (h1.has hwf) (h2.has hwf) this⟩

/-- a constructor applied to all its arguments, at a type: what the model needs to compare two -/
theorem capp (hD : Std sg D) {π : Names D} (hπ : Good' π) {c τ₁ ts τ θ} (e : Nat → D.U)
    (h : Has sg (apps (.con c τ₁) ts) τ) : ∃ tys, tys.length = ts.length ∧
      D.conOK c (arrows tys (τ.subst θ)) ∧ Typed D.ty (ts.map (Tm.eval D π θ e)) tys ∧
      (apps (.con c τ₁) ts).eval D π θ e = D.apps (D.con c (arrows tys (τ.subst θ))) (ts.map (Tm.eval D π θ e)) := by
  have h' : Typ D.conOK [] (apps (.con c τ₁) ts) τ := by rw [hD.conOK]; exact h
  obtain ⟨tys, h1, hl, h2⟩ := typ_apps ts _ _ h'
  cases h1 with | con ok =>
  refine ⟨tys.map (Ty.subst θ), by simp [hl], ?_, h2 π θ e hπ (by intro i τ hi; simp at hi), ?_⟩
  · have := ok θ; rwa [subst_arrows] at this
  · rw [eval_apps]; simp only [Tm.eval, subst_arrows]

theorem mem_zip_map {f : Tm → D.U} : ∀ {ts us : List Tm} {a b : Tm},
    (a, b) ∈ ts.zip us → ts.map f = us.map f → f a = f b
  | t :: ts, u :: us, a, b, hm, he => by
    simp only [List.map_cons, List.cons.injEq] at he
    simp only [List.zip_cons_cons, List.mem_cons, Prod.mk.injEq] at hm
    rcases hm with ⟨rfl, rfl⟩ | hm
    · exact he.1
    · exact mem_zip_map hm he.2
  | [], _, _, _, hm, _ => by simp at hm
  | _ :: _, [], _, _, hm, _ => by simp at hm

theorem eqL_sound {π : Names D} {θ v e ep} : ∀ {ts us : List Tm} {tys : List Ty},
    ts.map (Tm.eval D π θ e) = us.map (Tm.eval D π θ e) → ∀ C ∈ eqL ts us tys, C.eval D π θ tr v e ep
  | t :: ts, u :: us, τ :: tys, h, C, hC => by
    simp only [List.map_cons, List.cons.injEq] at h
    simp only [eqL, List.zip_cons_cons, List.zipWith_cons_cons, List.mem_cons] at hC
    rcases hC with rfl | hC
    · exact h.1
    · exact eqL_sound h.2 C hC
  | [], _, _, _, _, hC => by simp [eqL] at hC
  | _ :: _, [], _, _, _, hC => by simp [eqL] at hC
  | _ :: _, _ :: _, [], _, _, hC => by simp [eqL] at hC

theorem conj_sound {π : Names D} {θ v e ep} (C : F) (h : ∀ B ∈ conj C, B.eval D π θ tr v e ep) : C.eval D π θ tr v e ep := by
  induction C with
  | and a b iha ihb =>
    simp only [conj, List.mem_append] at h
    exact ⟨iha fun B hB => h B (.inl hB), ihb fun B hB => h B (.inr hB)⟩
  | _ => exact h _ (by simp [conj])

theorem eqs_sound {π : Names D} {θ v e ep ts us tys C} (hC : Eqs ts us tys C)
    (he : ts.map (Tm.eval D π θ e) = us.map (Tm.eval D π θ e)) : C.eval D π θ tr v e ep := by
  rcases hC with hC | hC
  · exact eqL_sound he C hC
  · exact conj_sound C (hC ▸ eqL_sound he)

theorem EntsOK.upd {π : Names D} {v y τ x} (h : EntsOK S tr π v) (hy : ∀ it ∈ S.ents, ¬ it.a.occ y) :
    EntsOK S tr (updN π y τ x) v := fun it hit θ hθ e ep => (updN_eval it.a (hy it hit) e ep).mpr (h it hit θ hθ e ep)

theorem EntsOK.updL {π : Names D} {v xs ts ws} (h : EntsOK S tr π v) (hy : ∀ x ∈ xs, ∀ it ∈ S.ents, ¬ it.a.occ x) :
    EntsOK S tr (updL π xs ts ws) v :=
  fun it hit θ hθ e ep => (updL_eval it.a xs ts ws (fun x hx => hy x hx it hit) e ep).mpr (h it hit θ hθ e ep)

theorem updL_hyps {π : Names D} {θ v e ep Γ} (xs ts ws) (h : ∀ x ∈ xs, ∀ g ∈ Γ, ¬ g.occ x) (hG : Hyps tr π θ v e ep Γ) :
    Hyps tr (updL π xs ts ws) θ v e ep Γ :=
  fun g hg => (updL_eval g xs ts ws (fun x hx => h x hx g hg) e ep).mpr (hG g hg)

/-- the value of the j-th name -/
theorem updL_get (e : Nat → D.U) {xs : List Nat} {ts : List Ty} {ws : List D.U} {π : Names D} {θ : Nat → Ty} (hn : xs.Nodup)
    (h : xs.length = ts.length) (h' : ws.length = ts.length) {j : Nat} (hj : j < xs.length) :
    updL π xs (ts.map (Ty.subst θ)) ws xs[j] ((ts[j]'(h ▸ hj)).subst θ) = ws[j]'(by omega) := by
  have := updL_vals (π := π) (θ := θ) e xs ts ws hn h h'
  have hh := congrArg (fun l => l[j]?) this
  simp only [List.getElem?_map] at hh
  rw [List.getElem?_eq_getElem (by simp; omega), List.getElem?_eq_getElem (by omega)] at hh
  simpa [Tm.eval] using hh

theorem closed_ctor (d i : Nat) (p : Ty) (xs : List Nat) (ts : List Ty) (π : Names D) (θ) (e e' : Nat → D.U) :
    (apps (ctor sg d i p) (List.zipWith .cn xs ts)).eval D π θ e =
      (apps (ctor sg d i p) (List.zipWith .cn xs ts)).eval D π θ e' := by
  rw [eval_apps, eval_apps]
  congr 1
  apply List.map_congr_left
  intro u hu
  obtain ⟨j, hj, rfl⟩ := List.getElem_of_mem hu
  simp [Tm.eval]

/-- **The rules are sound in every standard model.** If ψ ; Γ ⊢ A in a file, then A is true wherever Γ is, in every
    model of the entries, at every choice of types θ without type parameters for the type parameters, and for all
    values of the names. -/
theorem sound (hwf : WF S.dt) (hD : Std S.dt D) {ψ φ} {Γ : List F} {a : F} (d : Dv S ψ φ Γ a) :
    ∀ (π : Names D), Good' π → ∀ (θ : Nat → Ty), Closed S.dt θ → ∀ (v : Nat → Prop) (e : Nat → D.U) (ep : Nat → Prop),
      EntsOK S tr π v → Hyps tr π θ v e ep Γ → a.eval D π θ tr v e ep := by
  induction d with
  | topR => intros; trivial
  | botL h => intro π _ θ hθ v e ep h0 hG; exact (h.sound h0 hθ hG).elim
  | andR _ _ iha ihb => intro π hπ θ hθ v e ep h0 hG; exact ⟨iha π hπ θ hθ v e ep h0 hG, ihb π hπ θ hθ v e ep h0 hG⟩
  | andL h _ ih =>
    intro π hπ θ hθ v e ep h0 hG; obtain ⟨ha, hb⟩ := h.sound h0 hθ hG
    exact ih π hπ θ hθ v e ep h0 (.cons ha (.cons hb hG))
  | orR1 _ ih => intro π hπ θ hθ v e ep h0 hG; exact .inl (ih π hπ θ hθ v e ep h0 hG)
  | orR2 _ ih => intro π hπ θ hθ v e ep h0 hG; exact .inr (ih π hπ θ hθ v e ep h0 hG)
  | orL h _ _ ih1 ih2 =>
    intro π hπ θ hθ v e ep h0 hG
    exact (h.sound h0 hθ hG).elim (fun h => ih1 π hπ θ hθ v e ep h0 (.cons h hG)) (fun h => ih2 π hπ θ hθ v e ep h0 (.cons h hG))
  | impR _ ih => intro π hπ θ hθ v e ep h0 hG ha; exact ih π hπ θ hθ v e ep h0 (.cons ha hG)
  | impL h _ _ iha ihc =>
    intro π hπ θ hθ v e ep h0 hG
    exact ihc π hπ θ hθ v e ep h0 (.cons (h.sound h0 hθ hG (iha π hπ θ hθ v e ep h0 hG)) hG)
  | byH h => intro π _ θ hθ v e ep h0 hG; exact h.sound h0 hθ hG
  | exR ht _ ih =>
    intro π hπ θ hθ v e ep h0 hG
    exact ⟨_, has_ty hD hπ (ht.has hwf), (open_tm (ht.has hwf) hD.conOK _ _ _).mp (ih π hπ θ hθ v e ep h0 hG)⟩
  | @exL ψ φ Γ a c τ y h hy _ ih =>
    intro π hπ θ hθ v e ep h0 hG
    obtain ⟨x, hx, ha⟩ := h.sound h0 hθ hG
    have hya : ¬ a.occ y := hy.2 (.ex τ a) (.head _)
    have hyc : ¬ c.occ y := hy.2 _ (.tail _ (.head _))
    refine (updN_eval c hyc e ep).mp (ih (updN π y (τ.subst θ) x) (updN_ok hπ hx) θ hθ v e ep (h0.upd hy.1) (.cons ?_ ?_))
    · exact (open_var a hya e ep).mpr ha
    · exact fun g hg => (updN_eval g (hy.2 g (.tail _ (.tail _ hg))) e ep).mpr (hG g hg)
  | @allR ψ φ Γ a τ y hy _ ih =>
    intro π hπ θ hθ v e ep h0 hG x hx
    have hya : ¬ a.occ y := hy.2 (.all τ a) (.head _)
    exact (open_var a hya e ep).mp (ih (updN π y (τ.subst θ) x) (updN_ok hπ hx) θ hθ v e ep (h0.upd hy.1)
      fun g hg => (updN_eval g (hy.2 g (.tail _ hg)) e ep).mpr (hG g hg))
  | allL h ht _ ih =>
    intro π hπ θ hθ v e ep h0 hG
    exact ih π hπ θ hθ v e ep h0
      (.cons ((open_tm (ht.has hwf) hD.conOK _ _ _).mpr (h.sound h0 hθ hG _ (has_ty hD hπ (ht.has hwf)))) hG)
  | @ind ψ φ Γ a d p xs hp hxs _ ih =>
    replace hp := hp.isL
    intro π hπ θ hθ v e ep h0 hG x hx
    -- by induction on the size of x
    obtain ⟨n, hn⟩ : ∃ n, D.size x < n := ⟨_, Nat.lt_succ_self _⟩
    induction n generalizing x with
    | zero => omega
    | succ n ihn =>
      simp only [Ty.subst] at hx ihn
      obtain ⟨i, hi, vs, hvs, rfl⟩ := hD.built d _ x hx
      obtain ⟨hl, hnd, hfr⟩ := hxs i hi
      have ok := conOK_at hD hwf hi (p.subst θ)
      replace hl : (xs i).length = ((S.dt d).args i).length := hl
      have hlc : (cargs S.dt d i p).length = ((S.dt d).args i).length := by simp [cargs]
      have hlv : vs.length = (cargs S.dt d i p).length := by rw [hvs.length]; simp [cargs]
      have hvs' : Typed D.ty vs ((cargs S.dt d i p).map (Ty.subst θ)) := by rw [cargs_subst θ d i hp]; exact hvs
      have hr := ih i hi (updL π (xs i) ((cargs S.dt d i p).map (Ty.subst θ)) vs) (updL_ok hπ _ hvs') θ hθ v e ep
        (h0.updL fun x hx => (hfr x hx).1) ?_
      · rw [F.eval_openT _ (fun e e' => closed_ctor d i p _ _ _ θ e e'), ins_zero,
          updL_eval a _ _ _ (fun x hx => ((hfr x hx).2 (.all (.data d p) a) (.head _) : ¬ a.occ x))] at hr
        rw [eval_apps, updL_vals e _ _ _ hnd (hl.trans hlc.symm) hlv] at hr
        simpa [ctor, Tm.eval, subst_arrows, cargs_subst θ d i hp, Ty.subst] using hr
      · intro g hg
        rcases List.mem_append.mp hg with hg | hg
        · -- an induction hypothesis: a recursive argument is a smaller value
          simp only [ihs, List.mem_map, List.mem_filter] at hg
          obtain ⟨⟨y, r⟩, ⟨hm, hs⟩, rfl⟩ := hg
          obtain ⟨j, hj, hjj⟩ := List.getElem_of_mem hm
          simp only [List.length_zip] at hj
          simp only [List.getElem_zip, Prod.mk.injEq] at hjj
          obtain ⟨rfl, rfl⟩ := hjj
          have hself : ((S.dt d).args i)[j]'(by omega) = .self := by
            revert hs; cases ((S.dt d).args i)[j]'(by omega) <;> simp [isSelf]
          have hty : (cargs S.dt d i p)[j]'(by omega) = .data d p := by simp [cargs, hself, argTy]
          have hval := updL_get (π := π) (θ := θ) (ws := vs) e hnd (hl.trans hlc.symm) hlv (j := j) (by omega)
          rw [hty] at hval
          have hmem : vs[j]'(by omega) ∈ vs := List.getElem_mem _
          rw [F.eval_openT _ (fun _ _ => rfl), ins_zero, updL_eval a _ _ _ (fun x hx => ((hfr x hx).2 (.all (.data d p) a) (.head _) : ¬ a.occ x))]
          simp only [Tm.eval]; rw [hval]
          refine ihn _ ?_ ?_
          · have := typed_ty hvs' j (by omega); rw [this]; simp [hty, Ty.subst]
          · have := D.con_size ok (by rw [hD.arity]; simp [cargs]) hvs hmem
            exact Nat.lt_of_lt_of_le this (Nat.le_of_lt_succ hn)
        · exact updL_hyps _ _ _ (fun x hx g hg => (hfr x hx).2 g (.tail _ hg)) hG g hg
  | byEq E hE ht hu hent =>
    intro π hπ θ hθ v e ep h0 hG
    refine erase_eq hwf hD hπ e (ht.has hwf) (hu.has hwf) (hent _ fun q hq => ?_)
    obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hq
    exact ((hE p hp).sound hwf hD hπ h0 hθ hG).2
  | @byEval ψ φ Γ t u τ t' u' E hE ht hu et eu hent =>
    intro π hπ θ hθ v e ep h0 hG
    show t.eval D π θ e = u.eval D π θ e
    rw [et.1.val hwf hD hπ h0 hθ, eu.1.val hwf hD hπ h0 hθ]
    refine erase_eq hwf hD hπ e ((et.1.keeps ht).has hwf) ((eu.1.keeps hu).has hwf) (hent _ fun q hq => ?_)
    obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hq
    obtain ⟨h, h1, h2⟩ := hE p hp
    have hv := (h.sound hwf hD hπ h0 hθ hG).1
    rw [h1.1.val hwf hD hπ h0 hθ, h2.1.val hwf hD hπ h0 hθ] at hv
    obtain ⟨_, _, t1, t2⟩ := h
    exact eq_erase hwf hD hπ e ((h1.1.keeps t1).has hwf) ((h2.1.keeps t2).has hwf) hv
  | label _ _ _ iha ihc => intro π hπ θ hθ v e ep h0 hG; exact ihc π hπ θ hθ v e ep h0 (.cons (iha π hπ θ hθ v e ep h0 hG) hG)
  | spine h s => intro π hπ θ hθ v e ep h0 hG; exact spine_sound hwf hD hπ s h0 hθ hG (h.sound h0 hθ hG)
  | @allPR ψ φ Γ a P hP _ ih =>
    intro π hπ θ hθ v e ep h0 hG q
    have ha : ¬ a.occP P := hP.2 (.allP a) (.head _)
    have := ih π hπ θ hθ (upd v P q) e ep (fun it hit θ hθ e ep => (F.eval_updP P q it.a e ep (hP.1 it hit)).mpr (h0 it hit θ hθ e ep))
      fun g hg => (F.eval_updP P q g e ep (hP.2 g (.tail _ hg))).mpr (hG g hg)
    rw [F.eval_openP (.pv P) trivial trivial, ins_zero, F.eval_updP P q a _ _ ha] at this
    simpa [F.eval, YUP.upd] using this
  | allPL h i _ ih => intro π hπ θ hθ v e ep h0 hG; exact ih π hπ θ hθ v e ep h0 (.cons (ins_sound i (h.sound h0 hθ hG)) hG)
  | @distinct ψ φ Γ c c' τ₁ τ₂ τ ts us hc hl hl' ht hu =>
    intro π hπ θ hθ v e ep _ _ heq
    obtain ⟨tys, l1, ok1, ty1, e1⟩ := capp hD hπ (θ := θ) e (ht.has hwf)
    obtain ⟨tys', l2, ok2, ty2, e2⟩ := capp hD hπ (θ := θ) e (hu.has hwf)
    simp only [F.eval] at heq; rw [e1, e2] at heq
    exact hc (D.con_inj ok1 ok2 (by rw [hD.arity, l1, hl]; rfl) (by rw [hD.arity, l2, hl']; rfl) ty1 ty2 heq).1
  | @inject ψ φ Γ c tys₀ τ ts us C _ hl hl' ht hu hC =>
    intro π hπ θ hθ v e ep _ _ heq
    obtain ⟨tys, l1, ok1, ty1, e1⟩ := capp hD hπ (θ := θ) e (ht.has hwf)
    obtain ⟨tys', l2, ok2, ty2, e2⟩ := capp hD hπ (θ := θ) e (hu.has hwf)
    simp only [F.eval] at heq; rw [e1, e2] at heq
    exact eqs_sound hC (D.con_inj ok1 ok2 (by rw [hD.arity, l1, hl]; rfl) (by rw [hD.arity, l2, hl']; rfl) ty1 ty2 heq).2
where
  typed_ty {vs : List D.U} {ts : List Ty} (h : Typed D.ty vs ts) : ∀ (j : Nat) (hj : j < vs.length),
      D.ty vs[j] = ts[j]'(h.length ▸ hj) := by
    induction h with
    | nil => intro j hj; simp at hj
    | cons h1 _ ih => intro j hj; cases j with
      | zero => exact h1
      | succ j => exact ih j (by simpa using hj)
end YUP.Ext
