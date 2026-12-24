/-
  YUP formalisation: the rules of Proofs.lean are sound in every standard model.

  `sound`: if Γ ⊢ A, then A is true in every standard model, at every choice of types for the type
  parameters, wherever Γ is.
-/
import YUP.Erase
namespace YUP.Ext

/-! ## Soundness -/

variable {sg : Nat → Decl} {D : Dom} {tr : D.U → Prop}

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

theorem spine_sound (hD : Std sg D) {π : Names D} (hπ : Good' π) {Γ θ v e ep a c} (s : Spine sg Γ a c)
    (hG : Hyps tr π θ v e ep Γ) : a.eval D π θ tr v e ep → c.eval D π θ tr v e ep := by
  induction s with
  | id => exact id
  | imp hb _ ih => exact fun h => ih (h (hG _ hb))
  | all ht _ ih => exact fun h => ih ((open_tm ht hD.conOK _ _ _).mpr (h _ (has_ty hD hπ ht)))

theorem inst_sound {π : Names D} {θ v e a c} (i : Inst a c) :
    ∀ {ep}, a.eval D π θ tr v e ep → c.eval D π θ tr v e ep := by
  induction i with
  | id => exact id
  | step B hT hP _ ih =>
    intro ep h; apply ih
    rw [F.eval_openP B hT hP, ins_zero]; exact h _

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

theorem eqConj_sound {π : Names D} {θ v e ep ts us C} (hC : EqConj ts us C)
    (he : ts.map (Tm.eval D π θ e) = us.map (Tm.eval D π θ e)) : C.eval D π θ tr v e ep := by
  induction hC with
  | leaf hm => exact mem_zip_map hm he
  | and _ _ iha ihb => exact ⟨iha, ihb⟩

theorem updL_hyps {π : Names D} {θ v e ep Γ} (xs ts ws) (h : ∀ x ∈ xs, Fresh x Γ) (hG : Hyps tr π θ v e ep Γ) :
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

/-- **The rules are sound in every standard model.** If Γ ⊢ A, then A is true wherever Γ is, at every
    choice of types θ for the type parameters and for all values of the names. -/
theorem sound (hwf : WF sg) (hD : Std sg D) {Γ : List F} {a : F} (d : Dv sg Γ a) :
    ∀ (π : Names D), Good' π → ∀ (θ : Nat → Ty) (v : Nat → Prop) (e : Nat → D.U) (ep : Nat → Prop),
      Hyps tr π θ v e ep Γ → a.eval D π θ tr v e ep := by
  induction d with
  | topR => intros; trivial
  | botL h => intro π _ θ v e ep hG; exact (hG _ h).elim
  | andR _ _ iha ihb => intro π hπ θ v e ep hG; exact ⟨iha π hπ θ v e ep hG, ihb π hπ θ v e ep hG⟩
  | andL h _ ih =>
    intro π hπ θ v e ep hG; obtain ⟨ha, hb⟩ := hG _ h
    exact ih π hπ θ v e ep (.cons ha (.cons hb hG))
  | orR1 _ ih => intro π hπ θ v e ep hG; exact .inl (ih π hπ θ v e ep hG)
  | orR2 _ ih => intro π hπ θ v e ep hG; exact .inr (ih π hπ θ v e ep hG)
  | orL h _ _ ih1 ih2 =>
    intro π hπ θ v e ep hG
    exact (hG _ h).elim (fun h => ih1 π hπ θ v e ep (.cons h hG)) (fun h => ih2 π hπ θ v e ep (.cons h hG))
  | impR _ ih => intro π hπ θ v e ep hG ha; exact ih π hπ θ v e ep (.cons ha hG)
  | impL h _ _ iha ihc =>
    intro π hπ θ v e ep hG; exact ihc π hπ θ v e ep (.cons (hG _ h (iha π hπ θ v e ep hG)) hG)
  | byH h => intro π _ θ v e ep hG; exact hG _ h
  | exR ht _ ih =>
    intro π hπ θ v e ep hG
    exact ⟨_, has_ty hD hπ ht, (open_tm ht hD.conOK _ _ _).mp (ih π hπ θ v e ep hG)⟩
  | @exL Γ a c τ y h hy hc _ ih =>
    intro π hπ θ v e ep hG
    obtain ⟨x, hx, ha⟩ := hG _ h
    refine (updN_eval c hc e ep).mp (ih (updN π y (τ.subst θ) x) (updN_ok hπ hx) θ v e ep (.cons ?_ ?_))
    · exact (open_var a (hy _ h : ¬ (F.ex τ a).occ y) e ep).mpr ha
    · exact fun g hg => (updN_eval g (hy g hg) e ep).mpr (hG g hg)
  | @allR Γ a τ y hy ha _ ih =>
    intro π hπ θ v e ep hG x hx
    exact (open_var a ha e ep).mp (ih (updN π y (τ.subst θ) x) (updN_ok hπ hx) θ v e ep
      fun g hg => (updN_eval g (hy g hg) e ep).mpr (hG g hg))
  | allL h ht _ ih =>
    intro π hπ θ v e ep hG
    exact ih π hπ θ v e ep (.cons ((open_tm ht hD.conOK _ _ _).mpr (hG _ h _ (has_ty hD hπ ht))) hG)
  | @ind Γ a d p xs hp hxs _ ih =>
    intro π hπ θ v e ep hG x hx
    -- by induction on the size of x
    obtain ⟨n, hn⟩ : ∃ n, D.size x < n := ⟨_, Nat.lt_succ_self _⟩
    induction n generalizing x with
    | zero => omega
    | succ n ihn =>
      simp only [Ty.subst] at hx ihn
      obtain ⟨i, hi, vs, hvs, rfl⟩ := hD.built d _ x hx
      obtain ⟨hl, hnd, hfr⟩ := hxs i hi
      have ok := conOK_at hD hwf hi (p.subst θ)
      have hlc : (cargs sg d i p).length = ((sg d).args i).length := by simp [cargs]
      have hlv : vs.length = (cargs sg d i p).length := by rw [hvs.length]; simp [cargs]
      have hvs' : Typed D.ty vs ((cargs sg d i p).map (Ty.subst θ)) := by rw [cargs_subst θ d i hp]; exact hvs
      have hr := ih i hi (updL π (xs i) ((cargs sg d i p).map (Ty.subst θ)) vs) (updL_ok hπ _ hvs') θ v e ep ?_
      · rw [F.eval_openT _ (fun e e' => closed_ctor d i p _ _ _ θ e e'), ins_zero,
          updL_eval a _ _ _ (fun x hx => (hfr x hx).2)] at hr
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
          have hself : ((sg d).args i)[j]'(by omega) = .self := by
            revert hs; cases ((sg d).args i)[j]'(by omega) <;> simp [isSelf]
          have hty : (cargs sg d i p)[j]'(by omega) = .data d p := by simp [cargs, hself, argTy]
          have hval := updL_get (π := π) (θ := θ) (ws := vs) e hnd (hl.trans hlc.symm) hlv (j := j) (by omega)
          rw [hty] at hval
          have hmem : vs[j]'(by omega) ∈ vs := List.getElem_mem _
          rw [F.eval_openT _ (fun _ _ => rfl), ins_zero, updL_eval a _ _ _ (fun x hx => (hfr x hx).2)]
          simp only [Tm.eval]; rw [hval]
          refine ihn _ ?_ ?_
          · have := typed_ty hvs' j (by omega); rw [this]; simp [hty, Ty.subst]
          · have := D.con_size ok (by rw [hD.arity]; simp [cargs]) hvs hmem
            exact Nat.lt_of_lt_of_le this (Nat.le_of_lt_succ hn)
        · exact updL_hyps _ _ _ (fun x hx => (hfr x hx).1) hG g hg
  | byEq E hE ht hu hent =>
    intro π hπ θ v e ep hG
    refine erase_eq hwf hD hπ e ht hu (hent _ fun q hq => ?_)
    obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hq
    obtain ⟨_, h, h1, h2⟩ := hE p hp
    exact eq_erase hwf hD hπ e h1 h2 (hG _ h)
  | byEval I E E' hI hE ht hu hE' et eu hent =>
    intro π hπ θ v e ep hG
    have hIv : ∀ q ∈ I.map (fun p => (p.1.erase, p.2.erase)),
        q.1.eval (alg hwf hD π θ) = q.2.eval (alg hwf hD π θ) := by
      intro q hq
      obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hq
      obtain ⟨a, ha, _, s, h1, h2⟩ := hI p hp
      exact eq_erase hwf hD hπ e h1 h2 (spine_sound hD hπ s hG (hG _ ha))
    refine erase_eq hwf hD hπ e ht hu ?_
    rw [ev_sound hIv et, ev_sound hIv eu]
    refine hent _ fun q hq => ?_
    obtain ⟨p, hp, e1, e2⟩ := hE' q hq
    obtain ⟨_, h, h1, h2⟩ := hE p hp
    rw [← ev_sound hIv e1, ← ev_sound hIv e2]
    exact eq_erase hwf hD hπ e h1 h2 (hG _ h)
  | label _ _ iha ihc => intro π hπ θ v e ep hG; exact ihc π hπ θ v e ep (.cons (iha π hπ θ v e ep hG) hG)
  | spine h s => intro π hπ θ v e ep hG; exact spine_sound hD hπ s hG (hG _ h)
  | @allPR Γ a P hP ha _ ih =>
    intro π hπ θ v e ep hG q
    have := ih π hπ θ (upd v P q) e ep fun g hg => (F.eval_updP P q g e ep (hP g hg)).mpr (hG g hg)
    rw [F.eval_openP (.pv P) trivial trivial, ins_zero, F.eval_updP P q a _ _ ha] at this
    simpa [F.eval, upd] using this
  | weGet h i _ ih => intro π hπ θ v e ep hG; exact ih π hπ θ v e ep (.cons (inst_sound i (hG _ h)) hG)
  | @distinct Γ c c' τ₁ τ₂ τ ts us hc hl hl' ht hu =>
    intro π hπ θ v e ep _ heq
    obtain ⟨tys, l1, ok1, ty1, e1⟩ := capp hD hπ (θ := θ) e ht
    obtain ⟨tys', l2, ok2, ty2, e2⟩ := capp hD hπ (θ := θ) e hu
    simp only [F.eval] at heq; rw [e1, e2] at heq
    exact hc (D.con_inj ok1 ok2 (by rw [hD.arity, l1, hl]) (by rw [hD.arity, l2, hl']) ty1 ty2 heq).1
  | @inject Γ c τ₁ τ₂ τ ts us C hl hl' ht hu hC =>
    intro π hπ θ v e ep _ heq
    obtain ⟨tys, l1, ok1, ty1, e1⟩ := capp hD hπ (θ := θ) e ht
    obtain ⟨tys', l2, ok2, ty2, e2⟩ := capp hD hπ (θ := θ) e hu
    simp only [F.eval] at heq; rw [e1, e2] at heq
    exact eqConj_sound hC (D.con_inj ok1 ok2 (by rw [hD.arity, l1, hl]) (by rw [hD.arity, l2, hl']) ty1 ty2 heq).2
where
  typed_ty {vs : List D.U} {ts : List Ty} (h : Typed D.ty vs ts) : ∀ (j : Nat) (hj : j < vs.length),
      D.ty vs[j] = ts[j]'(h.length ▸ hj) := by
    induction h with
    | nil => intro j hj; simp at hj
    | cons h1 _ ih => intro j hj; cases j with
      | zero => exact h1
      | succ j => exact ih j (by simpa using hj)
end YUP.Ext
