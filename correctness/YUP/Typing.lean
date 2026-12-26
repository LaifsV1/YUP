/-
  YUP formalisation: typing in the rules of the notes (Notes.lean), and evaluation.

  `Tp.has`: a typed term has its type in every model. `EvSteps.keeps`: evaluation keeps the type of a term, and
  `EvSteps.val`: its value, in every model of the entries.
-/
import YUP.Erase
import YUP.Notes
namespace YUP.Ext

variable {S : File} {D : Dom}

/-! ## Well-formed declarations -/

mutual
theorem TyOK.ok {dt A d} : ∀ {τ : Ty}, TyOK dt (· < d) A τ → τ.ok d
  | _, .abs => trivial
  | _, .tv _ => trivial
  | _, .arrow h h' => ⟨h.ok, h'.ok⟩
  | _, .data h hs => ⟨h, hs.ok⟩
theorem TysOK.ok {dt A d} : ∀ {τ : Ty} {n}, TysOK dt (· < d) A τ n → τ.okL d
  | _, _, .nil => trivial
  | _, _, .cons h hs => ⟨h.ok, hs.ok⟩
end

theorem wf_of {dt : Nat → Decl} (h : ∀ d, DeclOK dt d) : WF dt := fun d i τ hm => (h d i τ hm).ok

theorem Ty.len.isL : ∀ {p : Ty} {n}, p.len n → p.isL
  | .tnil, 0, _ => trivial
  | .tcons _ q, _ + 1, h => Ty.len.isL (p := q) h

theorem Ty.len.subst (θ : Nat → Ty) : ∀ {p : Ty} {n}, p.len n → (p.subst θ).len n
  | .tnil, 0, _ => trivial
  | .tcons _ q, _ + 1, h => Ty.len.subst θ (p := q) h

theorem ConAt.subst {dt c τ} (θ : Nat → Ty) (h : ConAt dt c τ) : ConAt dt c (τ.subst θ) := by
  obtain ⟨hi, p, hp, rfl⟩ := h
  exact ⟨hi, p.subst θ, hp.subst θ, by rw [subst_arrows, cargs_subst θ _ _ hp.isL]; rfl⟩

theorem ConAt.conOK {dt c τ} (hwf : WF dt) (h : ConAt dt c τ) : ConOK dt c τ := by
  obtain ⟨hi, p, _, rfl⟩ := h; exact ⟨hi, hwf c.1 c.2, p, rfl⟩

/-! ## Typed terms -/

theorem Tp.typ (hwf : WF S.dt) {ψ Δ t τ} (h : Tp S ψ Δ t τ) : Typ (ConOK S.dt) Δ t τ := by
  induction h with
  | bv h => exact .bv h
  | var _ => exact .cn
  | inst _ _ => exact .cn
  | con h => exact .con fun θ => (h.subst θ).conOK hwf
  | app _ _ iha ihb => exact .app iha ihb

theorem Tp.has (hwf : WF S.dt) {ψ t τ} (h : Tp S ψ [] t τ) : Has S.dt t τ := h.typ hwf

theorem Tp.lc {ψ Δ t τ} (h : Tp S ψ Δ t τ) : t.lc Δ.length := by
  induction h with
  | bv h => exact (List.getElem?_eq_some_iff.mp h).1
  | app _ _ iha ihb => exact ⟨iha, ihb⟩
  | _ => trivial

theorem Prp.lc {ψ φ Δ m a} (h : Prp S ψ φ Δ m a) : a.lcT Δ.length ∧ a.lcP m := by
  induction h with
  | top | bot | pv _ => exact ⟨trivial, trivial⟩
  | and _ _ iha ihb | or _ _ iha ihb | imp _ _ iha ihb => exact ⟨⟨iha.1, ihb.1⟩, ⟨iha.2, ihb.2⟩⟩
  | eq _ h h' => exact ⟨⟨h.lc, h'.lc⟩, trivial⟩
  | all _ _ ih | ex _ _ ih => exact ih
  | pb h => exact ⟨trivial, h⟩
  | allP _ ih => exact ih
  | tp h => exact ⟨h.lc, trivial⟩

theorem Tp.uniq {ψ Δ t τ τ'} (h : Tp S ψ Δ t τ) (h' : Tp S ψ Δ t τ') : τ = τ' := by
  induction h generalizing τ' with
  | bv h => cases h' with | bv h' => exact Option.some.inj (h.symm.trans h')
  | var _ => cases h' <;> rfl
  | inst σ _ =>
    generalize hu : Tm.cn _ _ = u at h'
    cases h' <;> simp at hu <;> simp [hu]
  | con _ => cases h'; rfl
  | app _ _ iha _ => cases h' with | app ha' _ => have := iha ha'; injection this

theorem Tp.cn_ty {ψ Δ x τ τ'} (h : Tp S ψ Δ (.cn x τ) τ') : τ' = τ := by
  cases h <;> rfl

theorem Tp.inst_ty {ψ Δ t τ} (θ : Nat → Ty) (h : Tp S [] Δ t τ) : Tp S ψ (Δ.map (Ty.subst θ)) (t.inst θ) (τ.subst θ) := by
  induction h with
  | bv h => exact .bv (by simp [h])
  | var h => simp at h
  | inst σ h => simp only [Tm.inst, subst_subst]; exact .inst _ h
  | con h => exact .con (h.subst θ)
  | app _ _ iha ihb => exact .app iha ihb

theorem Tp.sub {ψ Δ t τ} {s : Nat → Tm} (hs : ∀ i τ, Δ[i]? = some τ → Tp S ψ [] (s i) τ) (h : Tp S ψ Δ t τ) :
    Tp S ψ [] (t.sub s) τ := by
  induction h with
  | bv h => exact hs _ _ h
  | var h => exact .var h
  | inst σ h => exact .inst σ h
  | con h => exact .con h
  | app _ _ iha ihb => exact .app iha ihb

theorem inst_apps (θ : Nat → Ty) : ∀ (as : List Tm) (h : Tm), (apps h as).inst θ = apps (h.inst θ) (as.map (Tm.inst θ))
  | [], _ => rfl
  | a :: as, h => inst_apps θ as (.app h a)

theorem sub_apps (s : Nat → Tm) : ∀ (as : List Tm) (h : Tm), (apps h as).sub s = apps (h.sub s) (as.map (Tm.sub s))
  | [], _ => rfl
  | a :: as, h => sub_apps s as (.app h a)

theorem Tp.apps_ty {ψ Δ} : ∀ {as : List Tm} {h : Tm} {τ}, Tp S ψ Δ (apps h as) τ →
    ∃ ts, ts.length = as.length ∧ Tp S ψ Δ h (arrows ts τ)
  | [], _, _, h => ⟨[], rfl, h⟩
  | _ :: as, _, _, h => by
    obtain ⟨ts, hl, h1⟩ := Tp.apps_ty (as := as) h
    cases h1 with | app hf _ => exact ⟨_ :: ts, by simp [hl], hf⟩

theorem PTyL.length {Δ} : ∀ {ps : List Pat} {ts}, PTyL S Δ ps ts → ps.length = ts.length
  | _, _, .nil => rfl
  | _, _, .cons _ h => by simp [h.length]

theorem tmL_map : ∀ ps : List Pat, Pat.tmL ps = ps.map Pat.tm
  | [] => rfl
  | p :: ps => by simp [Pat.tmL, tmL_map ps]

/-! ## Evaluation keeps types -/

theorem EvStep.keeps {ψ t t'} (s : EvStep S ψ t t') : ∀ {τ}, Tp S ψ [] t τ → Tp S ψ [] t' τ := by
  induction s with
  | @rule j en θ s hE _ hs =>
    intro τ h
    obtain ⟨_, _, hp, hr⟩ := hE
    have hr' := (hr.inst_ty (ψ := ψ) θ).sub (s := s) (by
      intro i τ h; simp only [List.getElem?_map, Option.map_eq_some_iff] at h
      obtain ⟨σ, h1, rfl⟩ := h; exact hs i σ h1)
    simp only [Entry.lhs, inst_apps, sub_apps, Tm.inst, Tm.sub] at h
    obtain ⟨ts, hl, h1⟩ := h.apps_ty
    have e : (arrows (S.args en.f) (S.res en.f)).subst θ = arrows ts τ := (h1.cn_ty).symm
    rw [subst_arrows] at e
    have hn := hp.length
    have := (arrows_inj e (by simp [hl, tmL_map, hn])).2
    rw [← this]; exact hr'
  | appL _ ih => intro τ h; cases h with | app ha hb => exact .app (ih ha) hb
  | appR _ ih => intro τ h; cases h with | app ha hb => exact .app ha (ih hb)

theorem EvSteps.keeps {ψ t t' τ} (s : EvSteps S ψ t t') (h : Tp S ψ [] t τ) : Tp S ψ [] t' τ := by
  induction s with
  | refl => exact h
  | step h1 _ ih => exact ih (h1.keeps h)

/-! ## Entries as propositions -/

mutual
theorem Pat.tm_eval (π : Names D) (θ e) : ∀ p : Pat, p.tm.eval D π θ e = p.val D θ e
  | .var _ => rfl
  | .con c ts ρ ps => by simp only [Pat.tm, Pat.val, eval_apps, Pat.tmL_eval π θ e ps]; rfl
theorem Pat.tmL_eval (π : Names D) (θ e) : ∀ ps : List Pat, (Pat.tmL ps).map (Tm.eval D π θ e) = Pat.valL D θ e ps
  | [] => rfl
  | p :: ps => by simp only [Pat.tmL, Pat.valL, List.map_cons, Pat.tm_eval π θ e p, Pat.tmL_eval π θ e ps]
end

theorem alls_eval {π : Names D} {θ tr v} {ep : Nat → Prop} : ∀ (Δ : List Ty) (a : F) (e : Nat → D.U),
    (∀ e', EnvOK θ Δ e' → a.eval D π θ tr v e' ep) →
    (alls Δ a).eval D π θ tr v e ep
  | [], a, e, h => h e (by intro i τ hi; simp at hi)
  | t :: Δ, a, e, h => by
    refine alls_eval Δ (.all t a) e (fun e' he' x hx => h _ ?_)
    intro i τ hi
    cases i with
    | zero => simp at hi; subst hi; exact hx
    | succ i => exact he' i τ (by simpa using hi)

theorem alls_inv {π : Names D} {θ tr v} {ep : Nat → Prop} : ∀ (Δ : List Ty) (a : F) (e' : Nat → D.U),
    (∀ e, (alls Δ a).eval D π θ tr v e ep) → EnvOK θ Δ e' → a.eval D π θ tr v e' ep
  | [], _, e', h, _ => h e'
  | t :: Δ, a, e', h, he => by
    have := alls_inv Δ (.all t a) (fun i => e' (i + 1)) h (fun i τ hi => he (i + 1) τ (by simpa using hi)) (e' 0)
      (he 0 t (by simp))
    have hs : scons (e' 0) (fun i => e' (i + 1)) = e' := by funext i; cases i <;> rfl
    rwa [hs] at this

/-- true at every choice of types for its type parameters -/
def Valid (D : Dom) (π : Names D) (tr : D.U → Prop) (v : Nat → Prop) (a : F) : Prop :=
  ∀ θ e ep, a.eval D π θ tr v e ep

theorem Valid.inst {π : Names D} {tr v a} (h : Valid D π tr v a) (σ : Nat → Ty) : Valid D π tr v (a.inst σ) :=
  fun _ e ep => (F.eval_inst σ a e ep).mpr (h _ e ep)

theorem Valid.unrename {π : Names D} {tr v a} {r : Nat → Nat} (hr : ∀ i i', r i = r i' → i = i')
    (h : Valid D π tr v (a.inst (renTy r))) : Valid D π tr v a := by
  intro θ e ep
  classical
  have := (F.eval_inst (renTy r) a e ep).mp (h (fun i => if hi : ∃ j, r j = i then θ hi.choose else .tnil) e ep)
  have hs : (fun i => (renTy r i).subst (fun i => if hi : ∃ j, r j = i then θ hi.choose else .tnil)) = θ := by
    funext i
    have hi : ∃ j, r j = r i := ⟨i, rfl⟩
    simp only [renTy, Ty.subst, hi, dite_true]
    rw [hr _ _ hi.choose_spec]
  rwa [hs] at this

/-- the entry is true at every choice of types and values -/
theorem holds_of_valid {π : Names D} {tr v} {en : Entry} (h : Valid D π tr v (en.prop S)) : en.Holds S.args S.res π := by
  intro θ e he
  have := alls_inv en.Δ _ e (fun e' => h θ e' (fun _ => True)) he
  simp only [F.eval, Entry.lhs, eval_apps, Pat.tmL_eval] at this
  exact this

theorem Entry.Holds.valid {π : Names D} {en : Entry} (h : en.Holds S.args S.res π) (tr v) :
    Valid D π tr v (en.prop S) := by
  intro θ e ep
  refine alls_eval _ _ _ (fun e' he' => ?_)
  show _ = _
  rw [Entry.lhs, eval_apps, Pat.tmL_eval]; exact h θ e' he'

theorem mem_defs {a : F} : a ∈ S.defs ↔ ⟨a, false⟩ ∈ S.ents := by
  simp only [File.defs, List.mem_map, List.mem_filter]
  constructor
  · rintro ⟨⟨b, t⟩, ⟨h, ht⟩, rfl⟩; cases t <;> simp_all
  · intro h; exact ⟨_, ⟨h, rfl⟩, rfl⟩

/-! ## Evaluation keeps values -/

theorem Tm.eval_sub {π : Names D} {θ} (s : Nat → Tm) (e) : ∀ t : Tm,
    (t.sub s).eval D π θ e = t.eval D π θ (fun i => (s i).eval D π θ e)
  | .bv _ | .cn _ _ | .con _ _ => rfl
  | .app a b => by simp only [Tm.sub, Tm.eval, Tm.eval_sub s e a, Tm.eval_sub s e b]

theorem EvStep.val (hwf : WF S.dt) (hD : Std S.dt D) {π : Names D} (hπ : Good' π) {tr v}
    (hv : ∀ it ∈ S.ents, Valid D π tr v it.a) {ψ t t'} (s : EvStep S ψ t t') (θ e) :
    t.eval D π θ e = t'.eval D π θ e := by
  induction s with
  | @rule j en θ₀ s hE _ hs =>
    obtain ⟨⟨r, hr, hj⟩, _⟩ := hE
    have h := holds_of_valid (Valid.unrename hr (hv _ (mem_defs.mp (List.mem_of_getElem? hj))))
      (fun i => (θ₀ i).subst θ) (fun i => (s i).eval D π θ e) (by
        intro i τ hi
        have h1 : Typ D.conOK [] (s i) (τ.subst θ₀) := by rw [hD.conOK]; exact (hs i τ hi).has hwf
        rw [← subst_subst]; exact eval_ty hπ (by intro i τ hi; simp at hi) h1)
    rw [Tm.eval_sub, Tm.eval_sub, Tm.eval_inst, Tm.eval_inst, Entry.lhs, eval_apps, Pat.tmL_eval]
    exact h
  | appL _ ih => simp only [Tm.eval, ih]
  | appR _ ih => simp only [Tm.eval, ih]

theorem EvSteps.val (hwf : WF S.dt) (hD : Std S.dt D) {π : Names D} (hπ : Good' π) {tr v}
    (hv : ∀ it ∈ S.ents, Valid D π tr v it.a) {ψ t t'} (s : EvSteps S ψ t t') (θ e) :
    t.eval D π θ e = t'.eval D π θ e := by
  induction s with
  | refl => rfl
  | step h _ ih => exact (h.val hwf hD hπ hv θ e).trans ih
end YUP.Ext
