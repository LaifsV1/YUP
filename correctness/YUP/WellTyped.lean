/-
  YUP formalisation: some premises of Notes.lean that the notes do not write always hold.

  - `entails_iff`: E ⊨ t = t' by the rules (hyp), (refl), (sym), (trans) and (cong) of Section 8.2 is `Entails`.
  - `Prp.openT`, `Prp.openP`, `Prp.inst`: substitution and instances keep propositions well formed. With them,
    `Pf.dv` (Written.lean) shows that all propositions in a proof are well formed, so that cited equations are typed.
  - `E_typed`: the patterns and the right side of a definition in a well-formed file are typed (`File.E`).
  - `Dv.same`: only which hypotheses there are matters in `Dv`, not their order.
-/
import YUP.Infer
namespace YUP.Ext

/-! ## Section 8.2 -/

/-- E ⊨ t = t' -/
inductive Eqv (E : List (UTm × UTm)) : UTm → UTm → Prop where
  | hyp {t t'} : (t, t') ∈ E → Eqv E t t'
  | refl {t} : Eqv E t t
  | sym {t t'} : Eqv E t t' → Eqv E t' t
  | trans {t t' t''} : Eqv E t t' → Eqv E t' t'' → Eqv E t t''
  | cong {t t' e e'} : Eqv E t t' → Eqv E e e' → Eqv E (.app t e) (.app t' e')

/-- terms up to Eqv -/
def quoAlg (E : List (UTm × UTm)) : Alg where
  T := Quot (Eqv E)
  app := Quot.lift (fun t => Quot.lift (fun u => Quot.mk _ (.app t u)) fun _ _ h => Quot.sound (.cong .refl h))
    fun _ _ h => funext fun x => by induction x using Quot.ind; exact Quot.sound (.cong h .refl)
  bv i := Quot.mk _ (.bv i)
  cn x τ := Quot.mk _ (.cn x τ)
  con c := Quot.mk _ (.con c)

theorem quo_eval (E) : ∀ t : UTm, t.eval (quoAlg E) = Quot.mk (Eqv E) t
  | .bv _ | .cn _ _ | .con _ => rfl
  | .app a b => by simp only [UTm.eval, quo_eval E a, quo_eval E b]; rfl

theorem quo_eqv {E t u} (h : (Quot.mk (Eqv E) t) = Quot.mk _ u) : Eqv E t u := by
  have H : ∀ x : Quot (Eqv E), Quot.mk _ t = x → Quot.lift (fun u => Eqv E t u)
      (fun _ _ h => propext ⟨(·.trans h), (·.trans h.sym)⟩) x := by
    rintro _ rfl; exact .refl
  exact H _ h

/-- **the rules of Section 8.2 are `Entails`** -/
theorem entails_iff {E t u} : Eqv E t u ↔ Entails E t u := by
  constructor
  · intro h A hE
    induction h with
    | hyp h => exact hE _ h
    | refl => rfl
    | sym _ ih => exact ih.symm
    | trans _ _ ih ih' => exact ih.trans ih'
    | cong _ _ ih ih' => simp only [UTm.eval, ih, ih']
  · intro h
    have := h (quoAlg E) fun p hp => by rw [quo_eval, quo_eval]; exact Quot.sound (.hyp hp)
    rw [quo_eval, quo_eval] at this; exact quo_eqv this

/-! ## Well-formed terms, types and propositions -/

variable {S : File} {ψ ψ' : List (Nat × Ty)} {φ φ' : List Nat}

theorem Tp.weak {Δ Δ' t τ} (hψ : ∀ q ∈ ψ, q ∈ ψ') (h : Tp S ψ Δ t τ) : Tp S ψ' (Δ ++ Δ') t τ := by
  induction h with
  | @bv i _ h => exact .bv (by rw [List.getElem?_append_left (List.getElem?_eq_some_iff.mp h).1]; exact h)
  | var h => exact .var (hψ _ h)
  | inst σ h hσ => exact .inst σ h hσ
  | con h => exact .con h
  | app _ _ iha ihb => exact .app iha ihb

theorem Prp.weak {Δ m m' a Δ'} (hψ : ∀ q ∈ ψ, q ∈ ψ') (hφ : ∀ P ∈ φ, P ∈ φ') (hm : m ≤ m') (h : Prp S ψ φ Δ m a) :
    Prp S ψ' φ' (Δ ++ Δ') m' a := by
  induction h generalizing m' with
  | top => exact .top
  | bot => exact .bot
  | and _ _ iha ihb => exact .and (iha hm) (ihb hm)
  | or _ _ iha ihb => exact .or (iha hm) (ihb hm)
  | imp _ _ iha ihb => exact .imp (iha hm) (ihb hm)
  | eq hτ h h' => exact .eq hτ (h.weak hψ) (h'.weak hψ)
  | all hτ _ ih => exact .all hτ (ih hm)
  | ex hτ _ ih => exact .ex hτ (ih hm)
  | pv h => exact .pv (h.imp (hφ _) id)
  | pb h => exact .pb (Nat.lt_of_lt_of_le h hm)
  | allP _ ih => exact .allP (ih (Nat.succ_le_succ hm))
  | tp h => exact .tp (h.weak hψ)

theorem Prp.mono {a} (hψ : ∀ q ∈ ψ, q ∈ ψ') (hφ : ∀ P ∈ φ, P ∈ φ') (h : Prp S ψ φ [] 0 a) : Prp S ψ' φ' [] 0 a :=
  h.weak (Δ' := []) hψ hφ (Nat.le_refl _)

theorem Tp.openT {Δ t τ u σ} (h : Tp S ψ (Δ ++ [σ]) t τ) (hu : Tp S ψ [] u σ) : Tp S ψ Δ (t.openT Δ.length u) τ := by
  induction h with
  | @bv i τ h =>
    simp only [Tm.openT]
    by_cases h1 : i = Δ.length
    · subst h1; simp at h; subst h
      simpa using hu.weak (Δ' := Δ) fun _ => id
    · have h2 : i < Δ.length := by have := (List.getElem?_eq_some_iff.mp h).1; simp at this; omega
      rw [List.getElem?_append_left h2] at h
      simp only [h1, h2, ite_false, ite_true]; exact .bv h
  | var h => exact .var h
  | inst σ h hσ => exact .inst σ h hσ
  | con h => exact .con h
  | app _ _ iha ihb => exact .app iha ihb

/-- ψ ⊢ [x ↦ t] A prop -/
theorem Prp.openT {Δ m a u σ} (hu : Tp S ψ [] u σ) (h : Prp S ψ φ (Δ ++ [σ]) m a) : Prp S ψ φ Δ m (a.openT Δ.length u) := by
  generalize hΔ : Δ ++ [σ] = Δ₀ at h
  induction h generalizing Δ with
  | top => exact .top
  | bot => exact .bot
  | and _ _ iha ihb => exact .and (iha hΔ) (ihb hΔ)
  | or _ _ iha ihb => exact .or (iha hΔ) (ihb hΔ)
  | imp _ _ iha ihb => exact .imp (iha hΔ) (ihb hΔ)
  | eq hτ h h' => subst hΔ; exact .eq hτ (h.openT hu) (h'.openT hu)
  | @all _ _ τ _ hτ _ ih => exact .all hτ (ih (Δ := τ :: Δ) (by rw [← hΔ]; rfl))
  | @ex _ _ τ _ hτ _ ih => exact .ex hτ (ih (Δ := τ :: Δ) (by rw [← hΔ]; rfl))
  | pv h => exact .pv h
  | pb h => exact .pb h
  | allP _ ih => exact .allP (ih hΔ)
  | tp h => subst hΔ; exact .tp (h.openT hu)

/-- ψ ⊢ [P ↦ B] A prop -/
theorem Prp.openP {Δ m a B} (h : Prp S ψ φ Δ (m + 1) a) (hB : Prp S ψ φ [] 0 B) : Prp S ψ φ Δ m (a.openP m B) := by
  generalize hm : m + 1 = m₀ at h
  induction h generalizing m with
  | top => exact .top
  | bot => exact .bot
  | and _ _ iha ihb => exact .and (iha hm) (ihb hm)
  | or _ _ iha ihb => exact .or (iha hm) (ihb hm)
  | imp _ _ iha ihb => exact .imp (iha hm) (ihb hm)
  | eq hτ h h' => exact .eq hτ h h'
  | all hτ _ ih => exact .all hτ (ih hm)
  | ex hτ _ ih => exact .ex hτ (ih hm)
  | pv h => exact .pv h
  | @pb Δ _ i h =>
    simp only [F.openP]
    by_cases h1 : i = m
    · subst h1; simpa using hB.weak (Δ' := Δ) (fun _ => id) (fun _ => id) (Nat.zero_le _)
    · have h2 : i < m := by omega
      simp only [h1, h2, ite_false, ite_true]; exact .pb h2
  | allP _ ih => exact .allP (ih (by rw [hm]))
  | tp h => exact .tp h

/-- an instance of an entry, at types that are well formed, is well formed -/
theorem Prp.inst {Δ m a} {σ : Nat → Ty} (hσ : ∀ i, S.type (σ i)) (h : Prp S [] [] Δ m a) :
    Prp S ψ φ (Δ.map (Ty.subst σ)) m (a.inst σ) := by
  induction h with
  | top => exact .top
  | bot => exact .bot
  | and _ _ iha ihb => exact .and iha ihb
  | or _ _ iha ihb => exact .or iha ihb
  | imp _ _ iha ihb => exact .imp iha ihb
  | eq hτ h h' => exact .eq (hτ.subst fun i _ => hσ i) (h.inst_ty σ hσ) (h'.inst_ty σ hσ)
  | all hτ _ ih => exact .all (hτ.subst fun i _ => hσ i) ih
  | ex hτ _ ih => exact .ex (hτ.subst fun i _ => hσ i) ih
  | pv h => exact .pv (h.imp (fun h => by simp at h) id)
  | pb h => exact .pb h
  | allP _ ih => exact .allP ih
  | tp h => exact .tp (h.inst_ty σ hσ)

/-- the entries of the file do not matter -/
theorem Prp.ents {S' : File} (h1 : S'.dt = S.dt) (h2 : S'.sig = S.sig) (h3 : S'.sigP = S.sigP) {Δ m a} (h : Prp S ψ φ Δ m a) :
    Prp S' ψ φ Δ m a := by
  have hy : ∀ {τ}, S.type τ → S'.type τ := fun h => by unfold File.type; rw [h1]; exact h
  have ht : ∀ {Δ t τ}, Tp S ψ Δ t τ → Tp S' ψ Δ t τ := by
    intro Δ t τ h; induction h with
    | bv h => exact .bv h
    | var h => exact .var h
    | inst σ h hσ => exact .inst σ (h2 ▸ h) fun i => hy (hσ i)
    | con h => exact .con (h1 ▸ h)
    | app _ _ iha ihb => exact .app iha ihb
  induction h with
  | top => exact .top
  | bot => exact .bot
  | and _ _ iha ihb => exact .and iha ihb
  | or _ _ iha ihb => exact .or iha ihb
  | imp _ _ iha ihb => exact .imp iha ihb
  | eq hτ h h' => exact .eq (hy hτ) (ht h) (ht h')
  | all hτ _ ih => exact .all (hy hτ) ih
  | ex hτ _ ih => exact .ex (hy hτ) ih
  | pv h => exact .pv (h.imp id fun h => h3 ▸ h)
  | pb h => exact .pb h
  | allP _ ih => exact .allP ih
  | tp h => exact .tp (ht h)

/-- what ⊢ Γ₀ says of the entries -/
theorem Ok.prp {l} (h : Ok S l) : ∀ it ∈ l, Prp S [] [] [] 0 it.a := by
  induction h with
  | nil => intro it h; simp at h
  | definition _ ha ih | «theorem» _ ha _ ih =>
    intro it h
    rcases List.mem_append.mp h with h | h
    · exact ih it h
    · cases List.mem_singleton.mp h; exact ha.ents (S' := S) (by rfl) (by rfl) (by rfl)

/-- the entries of a well-formed file are well formed -/
theorem File.OK.prp (ok : S.OK) : ∀ it ∈ S.ents, Prp S [] [] [] 0 it.a := ok.ents.prp

/-! ## Section 15: E_f. The typing premises of `File.E` hold in every well-formed file -/

theorem Tm.inst_inst (σ θ) : ∀ t : Tm, (t.inst σ).inst θ = t.inst fun i => (σ i).subst θ
  | .bv _ => rfl
  | .cn _ _ | .con _ _ => by simp only [Tm.inst, subst_subst]
  | .app a b => by simp only [Tm.inst, inst_inst σ θ a, inst_inst σ θ b]

theorem subst_tv : ∀ τ : Ty, τ.subst .tv = τ
  | .tv _ | .abs _ | .tnil => rfl
  | .arrow a b | .tcons a b => by simp only [Ty.subst, subst_tv a, subst_tv b]
  | .data _ p => by simp only [Ty.subst, subst_tv p]
theorem Tm.inst_tv : ∀ t : Tm, t.inst .tv = t
  | .bv _ => rfl
  | .cn _ _ | .con _ _ => by simp only [Tm.inst, subst_tv]
  | .app a b => by simp only [Tm.inst, inst_tv a, inst_tv b]

theorem F.inst_back {σ θ : Nat → Ty} (h : (fun i => (σ i).subst θ) = .tv) (a : F) : (a.inst σ).inst θ = a := by
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb => simp only [F.inst, iha, ihb]
  | eq t u τ => simp only [F.inst, Tm.inst_inst, subst_subst, h, Tm.inst_tv, subst_tv]
  | tp t => simp only [F.inst, Tm.inst_inst, h, Tm.inst_tv]
  | all τ a ih | ex τ a ih => simp only [F.inst, ih, subst_subst, h, subst_tv]
  | allP a ih => simp only [F.inst, ih]
  | _ => rfl

theorem Prp.unalls {Δ₀ m a} : ∀ {Δ : List Ty}, Prp S ψ φ Δ₀ m (alls Δ a) → Prp S ψ φ (Δ ++ Δ₀) m a
  | [], h => h
  | t :: Δ, h => by
    have := Prp.unalls (a := .all t a) (Δ := Δ) h
    cases this with | all _ h => exact h

theorem Tp.unapps {Δ} : ∀ {as : List Tm} {h : Tm} {τ}, Tp S ψ Δ (apps h as) τ →
    ∃ ts, Tp S ψ Δ h (arrows ts τ) ∧ TpL S ψ Δ as ts
  | [], _, _, h => ⟨[], h, .nil⟩
  | _ :: as, _, _, h => by
    obtain ⟨ts, h1, h2⟩ := Tp.unapps (as := as) h
    cases h1 with | app hf ha => exact ⟨_ :: ts, hf, .cons ha h2⟩

theorem TpL.len {Δ ts τs} (h : TpL S ψ Δ ts τs) : ts.length = τs.length := by
  induction h with
  | nil => rfl
  | cons _ _ ih => simp [ih]

mutual
/-- n = ar(c) in every c p₁ ... pₙ -/
def Pat.full (S : File) : Pat → Prop
  | .var _ => True
  | .con c ts _ ps => ts.length = ps.length ∧ ps.length = ar S.dt c ∧ Pat.fullL S ps
def Pat.fullL (S : File) : List Pat → Prop
  | [] => True
  | p :: ps => p.full S ∧ Pat.fullL S ps
end

mutual
theorem Pat.typed {Δ} : ∀ {p : Pat} {τ}, p.full S → Tp S ψ Δ p.tm τ → PTy S Δ p τ
  | .var _, _, _, .bv h => .var h
  | .con c ts ρ ps, τ, hp, h => by
    simp only [Pat.full] at hp
    simp only [Pat.tm] at h
    obtain ⟨ts', h1, h2⟩ := h.unapps
    have hl := h2.len; rw [tmL_map, List.length_map] at hl
    generalize hu : arrows ts' τ = u at h1
    cases h1 with | con hc =>
    obtain ⟨rfl, rfl⟩ := arrows_inj hu (by omega)
    exact .con hc (hp.1.trans hp.2.1) (Pat.typedL hp.2.2 h2)
theorem Pat.typedL {Δ} : ∀ {ps : List Pat} {τs}, Pat.fullL S ps → TpL S ψ Δ (Pat.tmL ps) τs → PTyL S Δ ps τs
  | [], _, _, .nil => .nil
  | _ :: _, _, hp, .cons h hs => .cons (Pat.typed hp.1 h) (Pat.typedL hp.2 hs)
end

/-- **an entry f p₁ ... pₙ = r of a well-formed file, with n the number of arguments of f and constructors with all their
    arguments, is in E_f**: that the patterns and r are typed follows -/
theorem E_typed (ok : S.OK) {j en} {r : Nat → Nat} (hr : ∀ i i', r i = r i' → i = i')
    (hj : S.defs[j]? = some ((en.prop S).inst (renTy r))) (hs : S.sig en.f ≠ none)
    (hn : en.ps.length = (S.args en.f).length) (hf : Pat.fullL S en.ps) : S.E j en := by
  classical
  have h := ok.prp _ (mem_defs.mp (List.mem_of_getElem? hj))
  have hb : ∃ θ : Nat → Ty, (fun i => (renTy r i).subst θ) = .tv ∧ ∀ i, S.type (θ i) := by
    refine ⟨fun i => if hi : ∃ j, r j = i then .tv hi.choose else .tv 0, funext fun i => ?_, fun i => ?_⟩
    · have hi : ∃ j, r j = r i := ⟨i, rfl⟩
      simp only [renTy, Ty.subst, hi, dite_true]; rw [hr _ _ hi.choose_spec]
    · show S.type (dite _ _ _); split <;> exact .tv trivial
  obtain ⟨θ, h1, h2⟩ := hb
  have h' := h.inst (ψ := []) (φ := []) h2
  simp only [F.inst_back h1] at h'
  have h3 := Prp.unalls h'
  simp only [List.map_nil, List.append_nil] at h3
  cases h3 with | eq _ hl hrhs =>
  refine ⟨⟨r, hr, hj⟩, hs, ?_, hrhs⟩
  obtain ⟨ts, h4, h5⟩ := hl.unapps
  have hl := h5.len; rw [tmL_map, List.length_map] at hl
  have := (arrows_inj h4.cn_ty (by omega)).1
  exact Pat.typedL hf (this ▸ h5)

/-! ## The order of hypotheses -/

theorem Hyp.sub {Γ Γ' a} (h : ∀ g ∈ Γ, g ∈ Γ') (H : Hyp S Γ a) : Hyp S Γ' a := by
  cases H with
  | entry σ hm hσ => exact .entry σ hm hσ
  | hypothesis hm => exact .hypothesis (h _ hm)

theorem Dv.same {Γ Γ' a} (h : ∀ g, g ∈ Γ ↔ g ∈ Γ') (d : Dv S ψ φ Γ a) : Dv S ψ φ Γ' a := by
  have hc : ∀ {Γ Γ' : List F} (b : List F), (∀ g, g ∈ Γ ↔ g ∈ Γ') → ∀ g, g ∈ b ++ Γ ↔ g ∈ b ++ Γ' := by
    intro Γ Γ' b h g; simp only [List.mem_append, h]
  have hf : ∀ {Γ Γ' : List F} (b : List F) {y}, (∀ g, g ∈ Γ ↔ g ∈ Γ') → Fresh S (b ++ Γ) y → Fresh S (b ++ Γ') y :=
    fun b _ h hy => ⟨hy.1, fun g hg => hy.2 g ((hc b h g).mpr hg)⟩
  have he : ∀ {ψ a b} {Γ Γ' : List F}, (∀ g, g ∈ Γ ↔ g ∈ Γ') → EqHyp S ψ Γ a b → EqHyp S ψ Γ' a b :=
    fun h ⟨τ, h1, h2⟩ => ⟨τ, h1.sub fun g => (h g).mp, h2⟩
  have hs : ∀ {ψ a c} {Γ Γ' : List F}, (∀ g, g ∈ Γ ↔ g ∈ Γ') → Spine S ψ Γ a c → Spine S ψ Γ' a c := by
    intro ψ a c Γ Γ' h s; induction s with
    | id => exact .id
    | imp hb _ ih => exact .imp (hb.sub fun g => (h g).mp) ih
    | all ht _ ih => exact .all ht ih
  induction d generalizing Γ' with
  | topR => exact .topR
  | botL H => exact .botL (H.sub fun g => (h g).mp)
  | andR _ _ iha ihb => exact .andR (iha h) (ihb h)
  | @andL _ _ _ a b _ H _ ih => exact .andL (H.sub fun g => (h g).mp) (ih (hc [a, b] h))
  | orR1 _ ih => exact .orR1 (ih h)
  | orR2 _ ih => exact .orR2 (ih h)
  | @orL _ _ _ a b _ H _ _ ih1 ih2 => exact .orL (H.sub fun g => (h g).mp) (ih1 (hc [a] h)) (ih2 (hc [b] h))
  | @impR _ _ _ a _ _ ih => exact .impR (ih (hc [a] h))
  | @impL _ _ _ _ b _ H _ _ iha ihc => exact .impL (H.sub fun g => (h g).mp) (iha h) (ihc (hc [b] h))
  | byH H => exact .byH (H.sub fun g => (h g).mp)
  | exR ht _ ih => exact .exR ht (ih h)
  | @exL _ _ _ a c τ y H hy _ ih => exact .exL y (H.sub fun g => (h g).mp) (hf [_, _] h hy) (ih (hc [_] h))
  | allR y hy _ ih => exact .allR y (hf [_] h hy) (ih h)
  | allL H ht _ ih => exact .allL (H.sub fun g => (h g).mp) ht (ih (hc [_] h))
  | ind xs hp hx _ ih =>
    exact .ind xs hp (fun i hi => ⟨(hx i hi).1, (hx i hi).2.1, fun x hm => hf [_] h ((hx i hi).2.2 x hm)⟩)
      fun i hi => ih i hi (hc _ h)
  | byEq E hE ht hu H => exact .byEq E (fun p hp => he h (hE p hp)) ht hu H
  | byEval E hE ht hu h1 h2 H => exact .byEval E (fun p hp => ⟨he h (hE p hp).1, (hE p hp).2⟩) ht hu h1 h2 H
  | label ha _ _ iha ihc => exact .label ha (iha h) (ihc (hc [_] h))
  | spine H s => exact .spine (H.sub fun g => (h g).mp) (hs h s)
  | allPR P hP _ ih => exact .allPR P ⟨hP.1, fun g hg => hP.2 g ((hc [_] h g).mpr hg)⟩ (ih h)
  | allPL H i _ ih => exact .allPL (H.sub fun g => (h g).mp) i (ih (hc [_] h))
  | distinct h1 h2 h3 h4 h5 => exact .distinct h1 h2 h3 h4 h5
  | inject h1 h2 h3 h4 h5 h6 => exact .inject h1 h2 h3 h4 h5 h6
end YUP.Ext
