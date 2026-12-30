/-
  YUP formalisation: `equality on` and `evaluation on` for an equation whose types are not all known
  (notes, Section 17.7, (fixed)).

  The unknowns of the goal t = u are fixed types b̄ in the proof, and stay unknown after it. `fixed_eq`, `fixed_eval`:
  if (eq) or (evaluation) proves t = u at b̄, with the equations E of the notes (`CitedE`), then t = u is proven for
  every solution of the unknowns. A proof at b̄ is one at any types σ̄, since the entries can be used at any types, and
  nothing else mentions b̄ (`eqHyp_inst`, `Nf.inst`).

  That a term is evaluated to the end at σ̄ when it is at b̄ (`EvStep.of_inst`) needs that the types of the
  constructors of a pattern are those of the function's type.
-/
import YUP.ChecksPoly
namespace YUP.Ext

variable {S : File}

/-! ## Types ρ in place of type parameters -/

theorem F.inst_inst (σ ρ : Nat → Ty) (a : F) : (a.inst σ).inst ρ = a.inst fun i => (σ i).subst ρ := by
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb => simp only [F.inst, iha, ihb]
  | eq | tp => simp only [F.inst, Tm.inst_inst, subst_subst]
  | all τ a ih | ex τ a ih => simp only [F.inst, ih, subst_subst]
  | allP a ih => simp only [F.inst, ih]
  | _ => rfl

theorem Tm.inst_sub (ρ : Nat → Ty) (s : Nat → Tm) : ∀ t : Tm, (t.sub s).inst ρ = (t.inst ρ).sub fun i => (s i).inst ρ
  | .bv _ | .cn _ _ | .con _ _ => rfl
  | .app a b => by simp only [Tm.sub, Tm.inst, Tm.inst_sub ρ s a, Tm.inst_sub ρ s b]

/-- ρ does not change the types of ψ -/
def FixC (ρ : Nat → Ty) (ψ : List (Nat × Ty)) : Prop := ∀ p ∈ ψ, p.2.subst ρ = p.2

theorem Tp.at_types {ρ : Nat → Ty} (hρ : Tys S ρ) {ψ Δ t τ} (hψ : FixC ρ ψ) (h : Tp S ψ Δ t τ) :
    Tp S ψ (Δ.map (Ty.subst ρ)) (t.inst ρ) (τ.subst ρ) := by
  induction h with
  | bv h => exact .bv (by simp [h])
  | var h => simp only [Tm.inst, hψ _ h]; exact .var h
  | inst σ h hσ => simp only [Tm.inst, subst_subst]; exact .inst _ h fun i => (hσ i).subst fun i _ => hρ i
  | con h => exact .con (h.subst hρ)
  | app _ _ iha ihb => exact .app iha ihb

theorem Hyp.at_types {ρ : Nat → Ty} (hρ : Tys S ρ) {Γ a} (hΓ : ∀ g ∈ Γ, F.inst ρ g = g) (h : Hyp S Γ a) : Hyp S Γ (a.inst ρ) := by
  cases h with
  | entry σ hm hσ => rw [F.inst_inst]; exact .entry _ hm fun i => (hσ i).subst fun i _ => hρ i
  | hypothesis h => rw [hΓ _ h]; exact .hypothesis h

theorem eqHyp_inst {ρ : Nat → Ty} (hρ : Tys S ρ) {ψ Γ a b} (hψ : FixC ρ ψ) (hΓ : ∀ g ∈ Γ, F.inst ρ g = g)
    (h : EqHyp S ψ Γ a b) : EqHyp S ψ Γ (a.inst ρ) (b.inst ρ) := by
  obtain ⟨τ, h, ha, hb⟩ := h
  exact ⟨τ.subst ρ, h.at_types hρ hΓ, ha.at_types hρ hψ, hb.at_types hρ hψ⟩

/-! ## Equality -/

def UTm.inst (ρ : Nat → Ty) : UTm → UTm
  | .bv i => .bv i
  | .cn x τ => .cn x (τ.subst ρ)
  | .con c => .con c
  | .app a b => .app (a.inst ρ) (b.inst ρ)

theorem Tm.erase_inst (ρ) : ∀ t : Tm, (t.inst ρ).erase = t.erase.inst ρ
  | .bv _ | .cn _ _ | .con _ _ => rfl
  | .app a b => by simp only [Tm.inst, Tm.erase, UTm.inst, Tm.erase_inst ρ a, Tm.erase_inst ρ b]

/-- what follows from equations follows at any types from the equations at these types, also when names become the same -/
theorem Entails.inst (ρ : Nat → Ty) {E : List (UTm × UTm)} {t u : UTm} (h : Entails E t u) :
    Entails (E.map fun p => (p.1.inst ρ, p.2.inst ρ)) (t.inst ρ) (u.inst ρ) := by
  intro A hA
  have ev : ∀ t : UTm, (t.inst ρ).eval A = t.eval { A with cn := fun x τ => A.cn x (τ.subst ρ) } := by
    intro t; induction t with
    | app a b iha ihb => simp only [UTm.inst, UTm.eval, iha, ihb]
    | _ => rfl
  rw [ev, ev]
  exact h _ fun p hp => by rw [← ev, ← ev]; exact hA _ (List.mem_map.mpr ⟨p, hp, rfl⟩)

/-! ## Evaluation -/

theorem EvStep.inst {ρ : Nat → Ty} (hρ : Tys S ρ) {ψ t t'} (hψ : FixC ρ ψ) (h : EvStep S ψ t t') :
    EvStep S ψ (t.inst ρ) (t'.inst ρ) := by
  induction h with
  | rule θ s hE hc hθ hs =>
    rw [Tm.inst_sub, Tm.inst_sub, Tm.inst_inst, Tm.inst_inst]
    refine .rule _ _ hE hc (fun i => (hθ i).subst fun i _ => hρ i) fun i τ hi => ?_
    have := (hs i τ hi).at_types hρ hψ
    rwa [subst_subst] at this
  | appL _ ih => exact .appL ih
  | appR _ ih => exact .appR ih

theorem EvSteps.inst {ρ : Nat → Ty} (hρ : Tys S ρ) {ψ t t'} (hψ : FixC ρ ψ) (h : EvSteps S ψ t t') :
    EvSteps S ψ (t.inst ρ) (t'.inst ρ) := by
  induction h with
  | refl => exact .refl
  | step h _ ih => exact .step (h.inst hρ hψ) ih

/-! A step at the types ρ is one before: a pattern that matches t at ρ matches t -/

mutual
theorem Pat.sub_congr {s s' : Nat → Tm} (θ : Nat → Ty) : ∀ p : Pat, (∀ i, p.count i ≠ 0 → s i = s' i) →
    (p.tm.inst θ).sub s = (p.tm.inst θ).sub s'
  | .var j, h => h j (by simp [Pat.count])
  | .con _ _ _ ps, h => by
    simp only [Pat.tm, inst_apps, sub_apps]
    rw [Pat.subL_congr θ ps fun i hi => h i (by simpa only [Pat.count] using hi)]; rfl
theorem Pat.subL_congr {s s' : Nat → Tm} (θ : Nat → Ty) : ∀ ps : List Pat, (∀ i, Pat.countL i ps ≠ 0 → s i = s' i) →
    ((Pat.tmL ps).map (Tm.inst θ)).map (Tm.sub s) = ((Pat.tmL ps).map (Tm.inst θ)).map (Tm.sub s')
  | [], _ => rfl
  | p :: ps, h => by
    simp only [Pat.tmL, List.map_cons]
    rw [Pat.sub_congr θ p fun i hi => h i (by simp only [Pat.countL]; omega),
      Pat.subL_congr θ ps fun i hi => h i (by simp only [Pat.countL]; omega)]
end

theorem Tm.as_nil {t : Tm} : t.hd.as = [] := by
  induction t with
  | app a b iha _ => exact iha
  | _ => rfl

/-- the head and the arguments of a term that is h as at the types ρ -/
theorem apps_of_inst {ρ : Nat → Ty} {t h : Tm} {as : List Tm} (hh : h.hd = h) (e : t.inst ρ = apps h as) :
    t.hd.inst ρ = h ∧ t.as.map (Tm.inst ρ) = as := by
  refine ⟨by rw [← Tm.hd_inst, e, hd_apps, hh], ?_⟩
  rw [← Tm.as_inst, e, as_apps, show h.as = [] by rw [← hh]; exact Tm.as_nil]; rfl

mutual
theorem PTy.of_inst {ρ θ₀ θ : Nat → Ty} (hθ : Tys S θ) {ψ Δ} {s₀ : Nat → Tm} : ∀ {p τ}, PTy S Δ p τ → (∀ i, p.count i ≤ 1) → ∀ {t : Tm},
    Tp S ψ [] t (τ.subst θ) → t.inst ρ = (p.tm.inst θ₀).sub s₀ →
    ∃ s : Nat → Tm, t = (p.tm.inst θ).sub s ∧ ∀ i τ, p.count i ≠ 0 → Δ[i]? = some τ → Tp S ψ [] (s i) (τ.subst θ)
  | _, _, .var (i := j) h, _, t, ht, _ => by
    refine ⟨fun _ => t, rfl, fun i τ hi hτ => ?_⟩
    have : j = i := by simp only [Pat.count] at hi; split at hi <;> simp_all
    subst this; rw [h] at hτ; cases hτ; exact ht
  | _, _, .con (c := c) (ts := ts) (ρ := ρ') (ps := ps) hc hl hs, hn, t, ht, e => by
    simp only [Pat.tm, inst_apps, sub_apps, Tm.inst, Tm.sub] at e
    obtain ⟨e1, e2⟩ := apps_of_inst rfl e
    rw [← Tm.apps_hd_as t] at ht
    obtain ⟨ts', h2, h1⟩ := ht.unapps
    have hlen : ts'.length = ps.length := by
      rw [← h1.len]; simpa [tmL_map] using congrArg List.length e2
    generalize hh : t.hd = h at e1 h2
    cases h <;> simp only [Tm.inst, Tm.con.injEq, reduceCtorEq] at e1
    obtain ⟨rfl, _⟩ := e1
    cases h2 with | con hc' =>
    have hc := hc.subst hθ
    rw [subst_arrows] at hc
    obtain rfl := hc.args hc' (by simpa using hl) (by rw [hlen, hs.length, hl])
    obtain ⟨s, e3, h3⟩ := hs.of_inst hθ (fun i => by simpa only [Pat.count] using hn i) h1 e2
    refine ⟨s, ?_, fun i τ hi => h3 i τ (by simpa only [Pat.count] using hi)⟩
    simp only [Pat.tm, inst_apps, sub_apps, Tm.inst, Tm.sub, subst_arrows]
    rw [← e3, ← hh, Tm.apps_hd_as]
theorem PTyL.of_inst {ρ θ₀ θ : Nat → Ty} (hθ : Tys S θ) {ψ Δ} {s₀ : Nat → Tm} : ∀ {ps ts}, PTyL S Δ ps ts → (∀ i, Pat.countL i ps ≤ 1) →
    ∀ {as : List Tm}, TpL S ψ [] as (ts.map (Ty.subst θ)) →
    as.map (Tm.inst ρ) = ((Pat.tmL ps).map (Tm.inst θ₀)).map (Tm.sub s₀) →
    ∃ s : Nat → Tm, as = ((Pat.tmL ps).map (Tm.inst θ)).map (Tm.sub s) ∧
      ∀ i τ, Pat.countL i ps ≠ 0 → Δ[i]? = some τ → Tp S ψ [] (s i) (τ.subst θ)
  | _, _, .nil, _, _, .nil, _ => ⟨.bv, rfl, fun i τ hi => by simp [Pat.countL] at hi⟩
  | _, _, .cons (p := p) (ps := ps) hp hs, hn, _, .cons ht hts, e => by
    simp only [Pat.tmL, List.map_cons, List.cons.injEq] at e
    simp only [Pat.countL] at hn
    obtain ⟨s, e1, h1⟩ := hp.of_inst hθ (fun i => by have := hn i; omega) ht e.1
    obtain ⟨s', e2, h2⟩ := hs.of_inst hθ (fun i => by have := hn i; omega) hts e.2
    refine ⟨fun i => if p.count i ≠ 0 then s i else s' i, ?_, fun i τ hi hτ => ?_⟩
    · simp only [Pat.tmL, List.map_cons, List.cons.injEq]
      refine ⟨e1.trans (Pat.sub_congr θ p fun i hi => by simp [hi]), e2.trans (Pat.subL_congr θ ps fun i hi => ?_)⟩
      have := hn i; simp [show p.count i = 0 by omega]
    · dsimp only; split
      · rename_i h; exact h1 i τ h hτ
      · rename_i h; simp only [Pat.countL] at hi; exact h2 i τ (by omega) hτ
end

theorem arrows_args : ∀ τ : Ty, arrows τ.args τ.res = τ
  | .arrow a b => by simp only [Ty.args, Ty.res, arrows, arrows_args b]
  | .tv _ | .abs _ | .data _ _ | .tnil | .tcons _ _ => rfl

/-- the type of a name is the one in ψ, or an instance of the one in Σ -/
theorem Tp.name_ty {ψ : List (Nat × Ty)} {Δ : List Ty} {x σ τ} (h : Tp S ψ Δ (.cn x σ) τ) :
    (x, σ) ∈ ψ ∨ ∃ τ₀ θ, S.sig x = some τ₀ ∧ Tys S θ ∧ σ = τ₀.subst θ := by
  cases h with
  | var h => exact .inl h
  | inst θ h hθ => exact .inr ⟨_, θ, h, hθ, rfl⟩

theorem EvStep.of_inst {ρ : Nat → Ty} {ψ} (hψ : FixC ρ ψ) {w u} (h : EvStep S ψ w u) :
    ∀ {t τ}, Tp S ψ [] t τ → t.inst ρ = w → ∃ u', EvStep S ψ t u' := by
  induction h with
  | @rule j en θ₀ s₀ hE hc hθ₀ _ =>
    intro t τ ht e
    obtain ⟨_, hsig, hp, _⟩ := id hE
    simp only [Entry.lhs, inst_apps, sub_apps, Tm.inst, Tm.sub] at e
    obtain ⟨e1, e2⟩ := apps_of_inst rfl e
    have ht' := ht; rw [← Tm.apps_hd_as t] at ht'
    obtain ⟨ts', h2, h1⟩ := ht'.unapps
    generalize hh : t.hd = h at e1 h2
    cases h <;> simp only [Tm.inst, Tm.cn.injEq, reduceCtorEq] at e1
    rename_i x σ₀
    obtain ⟨rfl, e1⟩ := e1
    -- the types θ of the entry, from the type of the name
    obtain ⟨θ, hθ, eθ⟩ : ∃ θ, Tys S θ ∧ σ₀ = (arrows (S.args en.f) (S.res en.f)).subst θ := by
      rcases h2.name_ty with h | ⟨τ₀, σ, h, hσ, rfl⟩
      · exact ⟨θ₀, hθ₀, by rw [← e1]; exact (hψ _ h).symm⟩
      · exact ⟨σ, hσ, by simp only [File.args, File.res, h, arrows_args]⟩
    have eτ := h2.cn_ty
    rw [eθ, subst_arrows] at eτ
    have hl : ts'.length = (S.args en.f).length := by
      rw [← h1.len, ← hp.length]; simpa [tmL_map] using congrArg List.length e2
    obtain ⟨rfl, _⟩ := arrows_inj eτ (by simpa using hl)
    have hn : ∀ i, Pat.countL i en.ps ≤ 1 := fun i => by
      by_cases h : Pat.countL i en.ps = 0
      · omega
      · rw [hc.c1 j en hE rfl i (E_vars hE i (Pat.countL_vars i _ h))]; exact Nat.le_refl _
    obtain ⟨s, e3, h3⟩ := hp.of_inst hθ hn h1 e2
    refine ⟨((en.rhs.inst θ).sub s), ?_⟩
    have : t = ((en.lhs S).inst θ).sub s := by
      simp only [Entry.lhs, inst_apps, sub_apps, Tm.inst, Tm.sub]; rw [← e3, ← eθ, ← hh, Tm.apps_hd_as]
    rw [this]
    refine .rule θ s hE hc hθ fun i τ hi => h3 i τ ?_ hi
    rw [hc.c1 j en hE rfl i (List.getElem?_eq_some_iff.mp hi).1]; exact Nat.one_ne_zero
  | appL _ ih =>
    intro t τ ht e
    cases t <;> simp only [Tm.inst, Tm.app.injEq, reduceCtorEq] at e
    cases ht with | app hf _ => obtain ⟨u', h⟩ := ih hf e.1; exact ⟨_, .appL h⟩
  | appR _ ih =>
    intro t τ ht e
    cases t <;> simp only [Tm.inst, Tm.app.injEq, reduceCtorEq] at e
    cases ht with | app _ ha => obtain ⟨u', h⟩ := ih ha e.2; exact ⟨_, .appR h⟩

/-- **t ⇓ = t' also holds at other types**: no more rules can be used, as those of a function are at its type in Σ -/
theorem Nf.inst {ρ : Nat → Ty} (hρ : Tys S ρ) {ψ t t' τ} (hψ : FixC ρ ψ) (ht : Tp S ψ [] t τ) (h : Nf S ψ t t') :
    Nf S ψ (t.inst ρ) (t'.inst ρ) :=
  ⟨h.1.inst hρ hψ, fun ⟨_, hu⟩ => h.2 (hu.of_inst hψ (h.1.keeps ht) rfl)⟩

/-! ## Entries and hypotheses are well formed -/

theorem Prp.at_types {ρ : Nat → Ty} (hρ : Tys S ρ) {ψ φ Δ m a} (hψ : FixC ρ ψ) (h : Prp S ψ φ Δ m a) :
    Prp S ψ φ (Δ.map (Ty.subst ρ)) m (a.inst ρ) := by
  have ty : ∀ {τ : Ty}, S.type τ → S.type (τ.subst ρ) := fun h => h.subst fun i _ => hρ i
  induction h with
  | top => exact .top
  | bot => exact .bot
  | and _ _ iha ihb => exact .and iha ihb
  | or _ _ iha ihb => exact .or iha ihb
  | imp _ _ iha ihb => exact .imp iha ihb
  | eq h ht hu => exact .eq (ty h) (ht.at_types hρ hψ) (hu.at_types hρ hψ)
  | all h _ ih => exact .all (ty h) ih
  | ex h _ ih => exact .ex (ty h) ih
  | pv h => exact .pv h
  | pb h => exact .pb h
  | allP _ ih => exact .allP ih
  | tp h => exact .tp (h.at_types hρ hψ)

/-- Δ, Σ and the entries are well formed -/
structure File.Typed (S : File) : Prop where
  sig  : S.SigOK
  ents : ∀ it ∈ S.ents, Prp S [] [] [] 0 it.a

/-- ⊢ Γ₀ gives this, also for the entries before a theorem -/
theorem Ok.typed (h : S.SigOK) {l} (hl : Ok S l) : File.Typed { S with ents := l } :=
  ⟨⟨h.decls, h.sig⟩, fun it hit => (hl.prp it hit).ents (by rfl) (by rfl) (by rfl)⟩

theorem File.OK.typed (h : S.OK) : S.Typed := Ok.typed h.sigOK h.ents

/-- the types of ψ and the hypotheses Γ are well formed -/
structure CtxOK (S : File) (ψ : List (Nat × Ty)) (φ : List Nat) (Γ : List F) : Prop where
  ctx  : ∀ p ∈ ψ, S.type p.2
  hyps : ∀ g ∈ Γ, Prp S ψ φ [] 0 g

/-- so what (entry) and (hypothesis) give is well formed -/
theorem Hyp.prp (hS : S.Typed) {ψ φ Γ a} (hC : CtxOK S ψ φ Γ) (h : Hyp S Γ a) : Prp S ψ φ [] 0 a := by
  cases h with
  | entry σ hm hσ => exact (hS.ents _ hm).inst hσ
  | hypothesis h => exact hC.hyps _ h

/-! ## The equations of `equality on` and `evaluation on` -/

/-- a cited [Hᵢ]: an entry or a hypothesis, or one with an annotation B, which is used as it is written -/
inductive Cited where
  | entry (a : F)
  | hyp (a : F)
  | ann (b : F)

/-- [Hᵢ] is in Γ₀ , Γ ; for an annotation this is `annotated_hyp` -/
def Cited.In (S : File) (Γ : List F) : Cited → Prop
  | .entry a => ∃ it ∈ S.ents, it.a = a
  | .hyp a => a ∈ Γ
  | .ann b => Hyp S Γ b

/-- E₀ . The type parameters in a proof are fixed types, so every hypothesis is in E₀ -/
def E₀ (hs : List Cited) (b : F) : Prop := .hyp b ∈ hs ∨ .ann b ∈ hs ∨ (.entry b ∈ hs ∧ ∀ i, ¬ b.hasTV i)

/-- N , for the goal g -/
def Ns (S : File) (hs : List Cited) (g : F) (x : Nat) (τ : Ty) : Prop := g.N S x τ ∨ ∃ a, E₀ hs a ∧ a.N S x τ

/-- E , for the goal g -/
def CitedE (S : File) (used : Nat → Prop) (hs : List Cited) (g b : F) : Prop :=
  E₀ hs b ∨ ∃ a, .entry a ∈ hs ∧ (∃ i, a.hasTV i) ∧ Cites S used (Ns S hs g) a b

theorem ok_at_tv {τ : Ty} (h : (up τ).ok S) : S.type τ := by
  have := h (fun _ => .abs 0) fun _ => .abs; rwa [fill_up] at this

/-- E only has what (entry) and (hypothesis) give -/
theorem CitedE.hyp (hS : S.Typed) {ψ φ Γ used hs g b} (hC : CtxOK S ψ φ Γ) (hg : Prp S ψ φ [] 0 g) (hi : ∀ c ∈ hs, c.In S Γ)
    (h : CitedE S used hs g b) : Hyp S Γ b := by
  have h0 : ∀ {b}, E₀ hs b → Hyp S Γ b := by
    rintro b (h | h | ⟨h, hn⟩)
    · exact .hypothesis (hi _ h)
    · exact hi _ h
    · obtain ⟨it, hm, rfl⟩ := hi _ h
      have := Hyp.entry (Γ := Γ) .tv hm fun _ => .tv trivial
      rwa [F.inst_tv] at this
  rcases h with h | ⟨a, h, _, hc⟩
  · exact h0 h
  · obtain ⟨it, hm, rfl⟩ := hi _ h
    refine cites_hyp hS.sig hm (hS.ents _ hm) (fun x τ hx => ?_) hc
    have tv : ∀ i, (UT.tv i).ok S := fun _ _ _ => .tv trivial
    rcases hx with hx | ⟨a, ha, hx⟩
    · exact ok_at_tv (hg.N_ty hS.sig hC.ctx tv hx)
    · exact ok_at_tv (((h0 ha).prp hS hC).N_ty hS.sig hC.ctx tv hx)

/-- and its equations are well typed, as (eq) and (evaluation) ask -/
theorem CitedE.eqHyp (hS : S.Typed) {ψ φ Γ used hs g a b τ} (hC : CtxOK S ψ φ Γ) (hg : Prp S ψ φ [] 0 g) (hi : ∀ c ∈ hs, c.In S Γ)
    (h : CitedE S used hs g (.eq a b τ)) : EqHyp S ψ Γ a b := by
  have h := h.hyp hS hC hg hi
  cases h.prp hS hC with | eq _ ha hb => exact ⟨τ, h, ha, hb⟩

/-! ## The types b̄, and any solution in their place -/

/-- type parameter i occurs in a type or term with unknowns -/
def UT.has (i : Nat) : UT → Prop
  | .tv j => j = i
  | .arrow a b | .tcons a b => a.has i ∨ b.has i
  | .data _ p => p.has i
  | _ => False
def ETm.hasTV (i : Nat) : ETm → Prop
  | .cn _ τ | .con _ τ => τ.has i
  | .app a b => a.hasTV i ∨ b.hasTV i
  | _ => False

/-- the type parameters in use: b̄ are others -/
def Used (θ : Sol) (ψ : List (Nat × Ty)) (Γ : List F) (t u : ETm) (τ : UT) (i : Nat) : Prop :=
  (∃ p ∈ θ, p.2.has i) ∨ (∃ p ∈ ψ, p.2.has i) ∨ (∃ g ∈ Γ, g.hasTV i) ∨ t.hasTV i ∨ u.hasTV i ∨ τ.has i

theorem Ty.fix {ρ : Nat → Ty} {τ : Ty} (h : ∀ i, τ.has i → ρ i = .tv i) : τ.subst ρ = τ :=
  (subst_congr τ h).trans (subst_tv τ)

theorem Tm.fix {ρ : Nat → Ty} : ∀ {t : Tm}, (∀ i, t.hasTV i → ρ i = .tv i) → t.inst ρ = t
  | .bv _, _ => rfl
  | .cn _ _, h | .con _ _, h => by simp only [Tm.inst]; rw [Ty.fix h]
  | .app a b, h => by simp only [Tm.inst]; rw [Tm.fix fun i hi => h i (.inl hi), Tm.fix fun i hi => h i (.inr hi)]

theorem F.fix {ρ : Nat → Ty} {a : F} (h : ∀ i, a.hasTV i → ρ i = .tv i) : a.inst ρ = a := by
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    simp only [F.inst]; rw [iha fun i hi => h i (.inl hi), ihb fun i hi => h i (.inr hi)]
  | eq t u τ =>
    simp only [F.inst]
    rw [Tm.fix fun i hi => h i (.inl hi), Tm.fix fun i hi => h i (.inr (.inl hi)), Ty.fix fun i hi => h i (.inr (.inr hi))]
  | all τ a ih | ex τ a ih => simp only [F.inst]; rw [Ty.fix fun i hi => h i (.inl hi), ih fun i hi => h i (.inr hi)]
  | allP a ih => simp only [F.inst]; rw [ih h]
  | tp t => simp only [F.inst]; rw [Tm.fix h]
  | _ => rfl

theorem UT.fill_subst {ρ b : Nat → Ty} : ∀ {τ : UT}, (∀ i, τ.has i → ρ i = .tv i) →
    (τ.fill b).subst ρ = τ.fill fun n => (b n).subst ρ
  | .uk _, _ | .abs _, _ | .tnil, _ => rfl
  | .tv i, h => h i rfl
  | .arrow a c, h | .tcons a c, h => by
    simp only [UT.fill, Ty.subst]; rw [UT.fill_subst fun i hi => h i (.inl hi), UT.fill_subst fun i hi => h i (.inr hi)]
  | .data _ p, h => by simp only [UT.fill, Ty.subst]; rw [UT.fill_subst (τ := p) h]

theorem ETm.fill_inst {ρ b : Nat → Ty} : ∀ {t : ETm}, (∀ i, t.hasTV i → ρ i = .tv i) →
    (t.fill b).inst ρ = t.fill fun n => (b n).subst ρ
  | .bv _, _ => rfl
  | .cn _ _, h | .con _ _, h => by simp only [ETm.fill, Tm.inst]; rw [UT.fill_subst h]
  | .app a c, h => by
    simp only [ETm.fill, Tm.inst]; rw [ETm.fill_inst fun i hi => h i (.inl hi), ETm.fill_inst fun i hi => h i (.inr hi)]

/-- a solution s of θ is the one that gives b̄ to the unknowns that are left, with ρ in place of b̄ -/
theorem solve_subst {ρ s : Nat → Ty} : ∀ {θ : Sol} {b}, (∀ p ∈ θ, ∀ i, p.2.has i → ρ i = .tv i) →
    (∀ n, (b n).subst ρ = s n) → Sat s θ → ∀ n, (solve θ b n).subst ρ = s n
  | [], _, _, hb, _ => hb
  | (α, σ) :: θ, b, h, hb, hs => by
    refine solve_subst (θ := θ) (fun p hp => h p (.tail _ hp)) (fun n => ?_) fun p hp => hs p (.tail _ hp)
    split
    · rename_i e; subst e
      rw [UT.fill_subst (h _ (.head _)), hs _ (.head _)]; exact congrArg (UT.fill · σ) (funext hb)
    · exact hb n

/-- the types ρ that give every unknown its solution, in place of b̄, and change nothing else -/
theorem NewTys.solution {used b} (h : NewTys used b) {s : Nat → Ty} (hs : Tys S s) :
    ∃ ρ : Nat → Ty, Tys S ρ ∧ (∀ i, used i → ρ i = .tv i) ∧ ∀ n, (b n).subst ρ = s n := by
  classical
  obtain ⟨r, hr, hn, rfl⟩ := h
  refine ⟨fun j => if h : ∃ i, r i = j then s h.choose else .tv j, fun j => ?_, fun j hj => ?_, fun n => ?_⟩
  · dsimp only; split
    · exact hs _
    · exact .tv trivial
  · have : ¬ ∃ i, r i = j := fun ⟨i, e⟩ => hn i (e ▸ hj)
    simp only [this, dite_false]
  · have hi : ∃ i, r i = r n := ⟨n, rfl⟩
    simp only [Ty.subst, hi, dite_true]
    rw [hr _ _ hi.choose_spec]

/-! ## (fixed) -/

section
variable {ψ : List (Nat × Ty)} {φ : List Nat} {Γ : List F} {θ : Sol} {t u : ETm} {τ : UT} {b s : Nat → Ty}

/-- the goal at b̄, and at a solution s -/
theorem fixed_types (hb : NewTys (Used θ ψ Γ t u τ) b) (hw : Tys S s) (hs : Sat s θ) :
    ∃ ρ, Tys S ρ ∧ FixC ρ ψ ∧ (∀ g ∈ Γ, F.inst ρ g = g) ∧ (t.fill (solve θ b)).inst ρ = t.fill s ∧
      (u.fill (solve θ b)).inst ρ = u.fill s ∧ (τ.fill (solve θ b)).subst ρ = τ.fill s := by
  obtain ⟨ρ, h1, h2, h3⟩ := hb.solution hw
  have e : (fun n => (solve θ b n).subst ρ) = s :=
    funext (solve_subst (fun p hp i hi => h2 i (.inl ⟨p, hp, hi⟩)) h3 hs)
  refine ⟨ρ, h1, fun p hp => Ty.fix fun i hi => h2 i (.inr (.inl ⟨p, hp, hi⟩)),
    fun g hg => F.fix fun i hi => h2 i (.inr (.inr (.inl ⟨g, hg, hi⟩))), ?_, ?_, ?_⟩
  · rw [ETm.fill_inst fun i hi => h2 i (.inr (.inr (.inr (.inl hi)))), e]
  · rw [ETm.fill_inst fun i hi => h2 i (.inr (.inr (.inr (.inr (.inl hi))))), e]
  · rw [UT.fill_subst fun i hi => h2 i (.inr (.inr (.inr (.inr (.inr hi))))), e]

/-- **(fixed) for `equality on`.** Let b̄ be new types for the unknowns of the goal t = u that are left in θ. If t = u
    follows at b̄ from equations L ⊆ E, then t = u is proven for every solution s of θ, so the unknowns can stay unknown. -/
theorem fixed_eq (hS : S.Typed) (hC : CtxOK S ψ φ Γ) (hb : NewTys (Used θ ψ Γ t u τ) b)
    (hg : Prp S ψ φ [] 0 (.eq (t.fill (solve θ b)) (u.fill (solve θ b)) (τ.fill (solve θ b))))
    {hs : List Cited} (hi : ∀ c ∈ hs, c.In S Γ) {used} (L : List (Tm × Tm))
    (hL : ∀ p ∈ L, ∃ σ, CitedE S used hs (.eq (t.fill (solve θ b)) (u.fill (solve θ b)) (τ.fill (solve θ b))) (.eq p.1 p.2 σ))
    (hent : Entails (L.map fun p => (p.1.erase, p.2.erase)) (t.fill (solve θ b)).erase (u.fill (solve θ b)).erase)
    (hw : Tys S s) (hsat : Sat s θ) : Dv S ψ φ Γ (.eq (t.fill s) (u.fill s) (τ.fill s)) := by
  obtain ⟨ρ, hρ, hψ, hΓ, et, eu, eτ⟩ := fixed_types hb hw hsat
  cases id hg with | eq _ ht hu =>
  have ht := ht.at_types hρ hψ; have hu := hu.at_types hρ hψ
  rw [et, eτ] at ht; rw [eu, eτ] at hu
  refine .byEq (L.map fun p => (p.1.inst ρ, p.2.inst ρ)) (fun q hq => ?_) ht hu ?_
  · obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hq
    obtain ⟨σ, h⟩ := hL p hp
    exact eqHyp_inst hρ hψ hΓ (h.eqHyp hS hC hg hi)
  · have := hent.inst ρ
    rw [← Tm.erase_inst, ← Tm.erase_inst, et, eu] at this
    simpa [Function.comp_def, Tm.erase_inst] using this

/-- **(fixed) for `evaluation on`**: the same, where each equation of L has the results of evaluating its two sides -/
theorem fixed_eval (hS : S.Typed) (hC : CtxOK S ψ φ Γ) (hb : NewTys (Used θ ψ Γ t u τ) b)
    (hg : Prp S ψ φ [] 0 (.eq (t.fill (solve θ b)) (u.fill (solve θ b)) (τ.fill (solve θ b))))
    {hs : List Cited} (hi : ∀ c ∈ hs, c.In S Γ) {used} (L : List ((Tm × Tm) × (Tm × Tm))) {t' u' : Tm}
    (hL : ∀ p ∈ L, (∃ σ, CitedE S used hs (.eq (t.fill (solve θ b)) (u.fill (solve θ b)) (τ.fill (solve θ b))) (.eq p.1.1 p.1.2 σ)) ∧
      Nf S ψ p.1.1 p.2.1 ∧ Nf S ψ p.1.2 p.2.2)
    (nt : Nf S ψ (t.fill (solve θ b)) t') (nu : Nf S ψ (u.fill (solve θ b)) u')
    (hent : Entails (L.map fun p => (p.2.1.erase, p.2.2.erase)) t'.erase u'.erase)
    (hw : Tys S s) (hsat : Sat s θ) : Dv S ψ φ Γ (.eq (t.fill s) (u.fill s) (τ.fill s)) := by
  obtain ⟨ρ, hρ, hψ, hΓ, et, eu, eτ⟩ := fixed_types hb hw hsat
  cases id hg with | eq _ ht hu =>
  have nt := nt.inst hρ hψ ht; have nu := nu.inst hρ hψ hu
  have ht := ht.at_types hρ hψ; have hu := hu.at_types hρ hψ
  rw [et, eτ] at ht; rw [eu, eτ] at hu; rw [et] at nt; rw [eu] at nu
  refine .byEval (L.map fun p => ((p.1.1.inst ρ, p.1.2.inst ρ), (p.2.1.inst ρ, p.2.2.inst ρ))) (fun q hq => ?_) ht hu nt nu ?_
  · obtain ⟨p, hp, rfl⟩ := List.mem_map.mp hq
    obtain ⟨⟨σ, h⟩, h1, h2⟩ := hL p hp
    have h := h.eqHyp hS hC hg hi
    obtain ⟨_, _, ha, hb⟩ := id h
    exact ⟨eqHyp_inst hρ hψ hΓ h, h1.inst hρ hψ ha, h2.inst hρ hψ hb⟩
  · have := hent.inst ρ
    rw [← Tm.erase_inst, ← Tm.erase_inst] at this
    simpa [Function.comp_def, Tm.erase_inst] using this
end
end YUP.Ext
