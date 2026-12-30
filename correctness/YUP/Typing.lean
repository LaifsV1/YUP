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

mutual
/-- a type with well-formed types for its type parameters is well formed -/
theorem TyOK.subst' {dt : Nat → Decl} {old old' A B : Nat → Prop} {θ : Nat → Ty} (ho : ∀ d, old d → old' d)
    (h : ∀ i, A i → TyOK dt old' B (θ i)) : ∀ {τ : Ty}, TyOK dt old A τ → TyOK dt old' B (τ.subst θ)
  | _, .abs => .abs
  | _, .tv hi => h _ hi
  | _, .arrow ha hb => .arrow (ha.subst' ho h) (hb.subst' ho h)
  | _, .data hd hs => .data (ho _ hd) (hs.subst' ho h)
theorem TysOK.subst' {dt : Nat → Decl} {old old' A B : Nat → Prop} {θ : Nat → Ty} (ho : ∀ d, old d → old' d)
    (h : ∀ i, A i → TyOK dt old' B (θ i)) : ∀ {τ : Ty} {n}, TysOK dt old A τ n → TysOK dt old' B (τ.subst θ) n
  | _, _, .nil => .nil
  | _, _, .cons ha hs => .cons (ha.subst' ho h) (hs.subst' ho h)
end

theorem TyOK.subst {dt : Nat → Decl} {old A B : Nat → Prop} {θ : Nat → Ty} (h : ∀ i, A i → TyOK dt old B (θ i)) {τ : Ty}
    (ht : TyOK dt old A τ) : TyOK dt old B (τ.subst θ) := ht.subst' (fun _ h => h) h

/-- σ̄ are types with TP(σ̄) = ∅, for the declarations dt -/
def Closed (dt : Nat → Decl) (θ : Nat → Ty) : Prop := ∀ i, TyOK dt (fun _ => True) (fun _ => False) (θ i)

/-- there are such types: an abstract type is one -/
theorem closed_abs (dt : Nat → Decl) : Closed dt fun _ => .abs 0 := fun _ => .abs

theorem Closed.comp {dt : Nat → Decl} {θ σ : Nat → Ty} (hθ : Closed dt θ)
    (hσ : ∀ i, TyOK dt (fun _ => True) (fun _ => True) (σ i)) : Closed dt fun i => (σ i).subst θ :=
  fun i => (hσ i).subst fun i _ => hθ i

theorem wf_of {dt : Nat → Decl} (h : ∀ d, DeclOK dt d) : WF dt := fun d i τ hm => (h d i τ hm).ok

theorem Ty.len.isL : ∀ {p : Ty} {n}, p.len n → p.isL
  | .tnil, 0, _ => trivial
  | .tcons _ q, _ + 1, h => Ty.len.isL (p := q) h

theorem Ty.len.subst (θ : Nat → Ty) : ∀ {p : Ty} {n}, p.len n → (p.subst θ).len n
  | .tnil, 0, _ => trivial
  | .tcons _ q, _ + 1, h => Ty.len.subst θ (p := q) h

theorem TysOK.len {dt old A} : ∀ {p : Ty} {n}, TysOK dt old A p n → p.len n
  | _, _, .nil => trivial
  | _, _, .cons _ h => h.len

theorem ConAt.subst {dt c τ} {θ : Nat → Ty} (hθ : ∀ i, TyOK dt (fun _ => True) (fun _ => True) (θ i)) (h : ConAt dt c τ) :
    ConAt dt c (τ.subst θ) := by
  obtain ⟨hi, p, hp, rfl⟩ := h
  exact ⟨hi, p.subst θ, hp.subst' (fun _ h => h) fun i _ => hθ i, by rw [subst_arrows, cargs_subst θ _ _ hp.len.isL]; rfl⟩

/-- in the model, c has a value at any types θ, also at those that are not well formed -/
theorem ConAt.conOK {dt c τ} (hwf : WF dt) (h : ConAt dt c τ) (θ : Nat → Ty) : ConOK dt c (τ.subst θ) := by
  obtain ⟨hi, p, hp, rfl⟩ := h
  exact ⟨hi, hwf c.1 c.2, p.subst θ, by rw [subst_arrows, cargs_subst θ _ _ hp.len.isL]; rfl⟩

theorem TysOK.nth {dt old A} : ∀ {p : Ty} {n}, TysOK dt old A p n → ∀ i, i < n → TyOK dt old A (p.nth i)
  | _, _, .nil, _, h => absurd h (Nat.not_lt_zero _)
  | _, _, .cons h _, 0, _ => h
  | _, _, .cons _ hs, i + 1, h => hs.nth i (Nat.lt_of_succ_lt_succ h)

/-- the type of a constructor is well formed -/
theorem ConAt.type {dt c τ} (hd : ∀ d, DeclOK dt d) (h : ConAt dt c τ) : TyOK dt (fun _ => True) (fun _ => True) τ := by
  obtain ⟨_, p, hp, rfl⟩ := h
  have : ∀ ts : List Ty, (∀ t ∈ ts, TyOK dt (fun _ => True) (fun _ => True) t) →
      TyOK dt (fun _ => True) (fun _ => True) (arrows ts (.data c.1 p)) := by
    intro ts; induction ts with
    | nil => exact fun _ => .data trivial hp
    | cons t ts ih => exact fun h => .arrow (h t (.head _)) (ih fun u hu => h u (.tail _ hu))
  refine this _ fun t ht => ?_
  obtain ⟨a, ha, rfl⟩ := List.mem_map.mp ht
  cases a with
  | self => exact .data trivial hp
  | ty σ => exact (hd c.1 c.2 σ ha).subst' (fun _ _ => trivial) fun i hi => hp.nth i hi

/-! ## Typed terms -/

theorem Tp.typ (hwf : WF S.dt) {ψ Δ t τ} (h : Tp S ψ Δ t τ) : Typ (ConOK S.dt) Δ t τ := by
  induction h with
  | bv h => exact .bv h
  | var _ => exact .cn
  | inst _ _ _ => exact .cn
  | con h => exact .con (h.conOK hwf)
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
  | inst σ _ _ =>
    generalize hu : Tm.cn _ _ = u at h'
    cases h' <;> simp at hu <;> simp [hu]
  | con _ => cases h'; rfl
  | app _ _ iha _ => cases h' with | app ha' _ => have := iha ha'; injection this

theorem Tp.cn_ty {ψ Δ x τ τ'} (h : Tp S ψ Δ (.cn x τ) τ') : τ' = τ := by
  cases h <;> rfl

theorem Tp.inst_ty {ψ Δ t τ} (θ : Nat → Ty) (hθ : ∀ i, S.type (θ i)) (h : Tp S [] Δ t τ) : Tp S ψ (Δ.map (Ty.subst θ)) (t.inst θ) (τ.subst θ) := by
  induction h with
  | bv h => exact .bv (by simp [h])
  | var h => simp at h
  | inst σ h hσ => simp only [Tm.inst, subst_subst]; exact .inst _ h fun i => (hσ i).subst fun i _ => hθ i
  | con h => exact .con (h.subst hθ)
  | app _ _ iha ihb => exact .app iha ihb

theorem Tp.sub {ψ Δ t τ} {s : Nat → Tm} (hs : ∀ i τ, Δ[i]? = some τ → Tp S ψ [] (s i) τ) (h : Tp S ψ Δ t τ) :
    Tp S ψ [] (t.sub s) τ := by
  induction h with
  | bv h => exact hs _ _ h
  | var h => exact .var h
  | inst σ h hσ => exact .inst σ h hσ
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
  | @rule j en θ s hE _ hθ hs =>
    intro τ h
    obtain ⟨_, _, hp, hr⟩ := hE
    have hr' := (hr.inst_ty (ψ := ψ) θ hθ).sub (s := s) (by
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

/-- M ⊨ A (Section 17.6): A is true at all types σ̄ with TP(σ̄) = ∅ for its type parameters -/
def Valid (dt : Nat → Decl) (D : Dom) (π : Names D) (tr : D.U → Prop) (v : Nat → Prop) (a : F) : Prop :=
  ∀ θ, Closed dt θ → ∀ e ep, a.eval D π θ tr v e ep

theorem Valid.inst {dt} {π : Names D} {tr v a} (h : Valid dt D π tr v a) (σ : Nat → Ty)
    (hσ : ∀ i, TyOK dt (fun _ => True) (fun _ => True) (σ i)) : Valid dt D π tr v (a.inst σ) :=
  fun _ hθ e ep => (F.eval_inst σ a e ep).mpr (h _ (hθ.comp hσ) e ep)

theorem Valid.unrename {dt} {π : Names D} {tr v a} {r : Nat → Nat} (hr : ∀ i i', r i = r i' → i = i')
    (h : Valid dt D π tr v (a.inst (renTy r))) : Valid dt D π tr v a := by
  intro θ hθ e ep
  classical
  have := (F.eval_inst (renTy r) a e ep).mp (h (fun i => if hi : ∃ j, r j = i then θ hi.choose else .abs 0)
    (fun i => by dsimp only; split <;> first | exact hθ _ | exact .abs) e ep)
  have hs : (fun i => (renTy r i).subst (fun i => if hi : ∃ j, r j = i then θ hi.choose else .abs 0)) = θ := by
    funext i
    have hi : ∃ j, r j = r i := ⟨i, rfl⟩
    simp only [renTy, Ty.subst, hi, dite_true]
    rw [hr _ _ hi.choose_spec]
  rwa [hs] at this

/-- the entry is true at every choice of closed types and values -/
theorem holds_of_valid {dt} {π : Names D} {tr v} {en : Entry} (h : Valid dt D π tr v (en.prop S)) {θ : Nat → Ty}
    (hθ : Closed dt θ) {e : Nat → D.U} (he : EnvOK θ en.Δ e) :
    D.apps (π en.f ((arrows (S.args en.f) (S.res en.f)).subst θ)) (Pat.valL D θ e en.ps) = en.rhs.eval D π θ e := by
  have := alls_inv en.Δ _ e (fun e' => h θ hθ e' (fun _ => True)) he
  simp only [F.eval, Entry.lhs, eval_apps, Pat.tmL_eval] at this
  exact this

theorem Entry.Holds.valid {dt} {π : Names D} {en : Entry} (h : en.Holds S.args S.res π) (tr v) :
    Valid dt D π tr v (en.prop S) := by
  intro θ _ e ep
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
    (hv : ∀ it ∈ S.ents, Valid S.dt D π tr v it.a) {ψ t t'} (s : EvStep S ψ t t') {θ} (hθ : Closed S.dt θ) (e) :
    t.eval D π θ e = t'.eval D π θ e := by
  induction s with
  | @rule j en θ₀ s hE _ hθ₀ hs =>
    obtain ⟨⟨r, hr, hj⟩, _⟩ := hE
    have h := holds_of_valid (Valid.unrename hr (hv _ (mem_defs.mp (List.mem_of_getElem? hj))))
      (hθ.comp hθ₀) (e := fun i => (s i).eval D π θ e) (by
        intro i τ hi
        have h1 : Typ D.conOK [] (s i) (τ.subst θ₀) := by rw [hD.conOK]; exact (hs i τ hi).has hwf
        rw [← subst_subst]; exact eval_ty hπ (by intro i τ hi; simp at hi) h1)
    rw [Tm.eval_sub, Tm.eval_sub, Tm.eval_inst, Tm.eval_inst, Entry.lhs, eval_apps, Pat.tmL_eval]
    exact h
  | appL _ ih => simp only [Tm.eval, ih]
  | appR _ ih => simp only [Tm.eval, ih]

theorem EvSteps.val (hwf : WF S.dt) (hD : Std S.dt D) {π : Names D} (hπ : Good' π) {tr v}
    (hv : ∀ it ∈ S.ents, Valid S.dt D π tr v it.a) {ψ t t'} (s : EvSteps S ψ t t') {θ} (hθ : Closed S.dt θ) (e) :
    t.eval D π θ e = t'.eval D π θ e := by
  induction s with
  | refl => rfl
  | step h _ ih => exact (h.val hwf hD hπ hv hθ e).trans ih
end YUP.Ext
