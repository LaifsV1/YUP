/-
  YUP formalisation: from the rules for finding types (notes, Section 17.7) to proofs.

  The arguments of `with`, the annotations of hypotheses and the statement of `we know` are checked while some types are
  still unknown, and the unknowns are solved later. The relations here are those rules, with θ passed from left to right:
  `Look` and `UHyp` for [H] (with an annotation), `USpine` for a spine, `UPf` for a simple proof of a statement with
  unknowns. The theorems are about every solution s of the last θ:
  - `UHyp.sound`: [H] : A gives `Hyp`; `USpine.sound`: a spine gives `Spine`; `UPf.sound`: a proof gives `Dv`.
  - `we_know`: (hyp-label), where the unknowns that are left are closed. `found_proof`: a statement without unknowns.
    `forall_left`, `exists_right`: (∀L), and (∃R) before a proof that is not simple, with a term that is closed.
  - `UHyp.keeps`, `USpine.keeps`, `UPf.sound`: there is a solution, for any types b of the unknowns that are left (`StOK.solve`).

  Where this is written differently from the notes: =α with θ is `AEq`, and in `we_know` the b̄ of (close) are any types, so also new ones.
-/
import YUP.Fixed
namespace YUP.Ext

variable {S : File}

/-! ## The types in a term or proposition are types -/

def ETm.ok (S : File) : ETm → Prop
  | .cn _ τ | .con _ τ => τ.ok S
  | .app a b => a.ok S ∧ b.ok S
  | _ => True

def EF.ok (S : File) : EF → Prop
  | .and a b | .or a b | .imp a b => a.ok S ∧ b.ok S
  | .eq t u τ => t.ok S ∧ u.ok S ∧ τ.ok S
  | .all τ a | .ex τ a => τ.ok S ∧ a.ok S
  | .allP a => a.ok S
  | .tp t => t.ok S
  | _ => True

/-- the solutions have no cycles, and are types -/
structure StOK (S : File) (θ : Sol) : Prop where
  acyc : SolOK θ
  tys  : SolTy S θ

theorem StOK.nil : StOK S [] := ⟨.nil, fun p hp => by simp at hp⟩

/-- (close) gives a solution, for any types b of the unknowns that are left -/
theorem StOK.solve {θ b} (h : StOK S θ) (hb : Tys S b) : Tys S (solve θ b) ∧ Sat (solve θ b) θ :=
  ⟨solve_ty h.tys hb, solve_sat h.acyc b⟩

theorem Tp.at_ok (hS : S.SigOK) {ψ : List (Nat × Ty)} {Δ : List Ty} (hψ : ∀ p ∈ ψ, S.type p.2) {f : Nat → UT} (hf : ∀ i, (f i).ok S)
    {t τ} (h : Tp S ψ Δ t τ) : (t.at f).ok S := by
  induction h with
  | bv => trivial
  | con h => exact ok_at hf (h.type hS.decls)
  | var h => exact ok_at hf (hψ _ h)
  | inst σ h hσ => exact ok_at hf ((hS.sig _ _ h).subst fun i _ => hσ i)
  | app _ _ iha ihb => exact ⟨iha, ihb⟩

theorem Prp.at_ok (hS : S.SigOK) {ψ : List (Nat × Ty)} (hψ : ∀ p ∈ ψ, S.type p.2) {f : Nat → UT} (hf : ∀ i, (f i).ok S)
    {φ Δ m a} (h : Prp S ψ φ Δ m a) : (a.at f).ok S := by
  induction h with
  | and _ _ iha ihb | or _ _ iha ihb | imp _ _ iha ihb => exact ⟨iha, ihb⟩
  | eq h ht hu => exact ⟨ht.at_ok hS hψ hf, hu.at_ok hS hψ hf, ok_at hf h⟩
  | all h _ ih | ex h _ ih => exact ⟨ok_at hf h, ih⟩
  | allP _ ih => exact ih
  | tp h => exact h.at_ok hS hψ hf
  | _ => trivial

theorem eapps_ok : ∀ {es : List ETm} {h : ETm}, h.ok S → (∀ e ∈ es, e.ok S) → (eapps h es).ok S
  | [], _, h, _ => h
  | e :: _, h, hh, he => eapps_ok (h := .app h e) ⟨hh, he _ (.head _)⟩ fun e h => he e (.tail _ h)

section
variable {ψ : List (Nat × UT)} {Δ : List UT}

mutual
theorem Inf.term_ok (hS : S.SigOK) (hψ : ∀ p ∈ ψ, p.2.ok S) : ∀ {st r e τ st'}, Inf S ψ Δ st r e τ st' → e.ok S
  | _, _, _, _, _, .bv _ => trivial
  | _, _, _, _, _, .var h => hψ _ h
  | _, _, _, _, _, .instance h => ok_at (fun _ => ok_uk _) (hS.sig _ _ h)
  | _, _, _, _, _, .app h1 _ h2 => ⟨h1.term_ok hS hψ, h2.term_ok hS hψ⟩
  | st, _, _, _, _, .con (c := c) _ hp hl => by
    have := argU_ty hS c st.next
    rw [hp] at this
    exact eapps_ok (uarrows_ty this fun s hs => .data trivial (by rw [hp]; exact .nil)) (hl.term_ok hS hψ)
theorem Chk.term_ok (hS : S.SigOK) (hψ : ∀ p ∈ ψ, p.2.ok S) : ∀ {st r e τ st'}, Chk S ψ Δ st r e τ st' → e.ok S
  | _, _, _, _, _, .infer h _ => h.term_ok hS hψ
  | st, _, _, _, _, .constructor (c := c) _ _ _ _ hl =>
    eapps_ok (uarrows_ty (argU_ty hS c st.next) fun s hs => .data trivial (news_ty _ _ s hs)) (hl.term_ok hS hψ)
theorem ChkL.term_ok (hS : S.SigOK) (hψ : ∀ p ∈ ψ, p.2.ok S) : ∀ {st rs τs es st'}, ChkL S ψ Δ st rs τs es st' → ∀ e ∈ es, e.ok S
  | _, _, _, _, _, .nil => fun _ h => by simp at h
  | _, _, _, _, _, .cons h hl => fun e he =>
    (List.mem_cons.mp he).elim (fun e' => e' ▸ h.term_ok hS hψ) (hl.term_ok hS hψ e)
end

theorem ChkP.prop_ok (hS : S.SigOK) (hψ : ∀ p ∈ ψ, p.2.ok S) {φ m st a a' st'} (h : ChkP S ψ φ Δ m st a a' st') : a'.ok S := by
  induction h with
  | and _ _ ih1 ih2 | or _ _ ih1 ih2 | imp _ _ ih1 ih2 => exact ⟨ih1, ih2⟩
  | eq h h1 h2 => exact ⟨h1.term_ok hS hψ, h2.term_ok hS hψ, ok_up h⟩
  | all h _ ih | ex h _ ih => exact ⟨ok_up h, ih⟩
  | allP _ ih => exact ih
  | tp h => exact h.term_ok hS hψ
  | _ => trivial
end

theorem ETm.openT_ok {u : ETm} (hu : u.ok S) : ∀ {t : ETm} {k}, t.ok S → (t.openT k u).ok S
  | .bv i, k, _ => by
    simp only [ETm.openT]; split
    · exact hu
    · split <;> trivial
  | .cn _ _, _, h | .con _ _, _, h => h
  | .app _ _, _, h => ⟨ETm.openT_ok hu h.1, ETm.openT_ok hu h.2⟩

theorem EF.openT_ok {u : ETm} (hu : u.ok S) {a : EF} : ∀ {k}, a.ok S → (a.openT k u).ok S := by
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb => exact fun h => ⟨iha h.1, ihb h.2⟩
  | eq t v τ => exact fun h => ⟨ETm.openT_ok hu h.1, ETm.openT_ok hu h.2.1, h.2.2⟩
  | all τ a ih | ex τ a ih => exact fun h => ⟨h.1, ih h.2⟩
  | allP a ih => exact ih
  | tp t => exact ETm.openT_ok hu
  | _ => exact fun _ => trivial

theorem StOK.uni {θ τ τ' θ'} (h : StOK S θ) (hu : Uni θ τ τ' θ') (ht : τ.ok S) (ht' : τ'.ok S) : StOK S θ' :=
  ⟨hu.wf h.acyc, hu.ty h.tys (.inl ⟨ht, ht'⟩)⟩

theorem TEq.ok {θ t t' θ'} (h : TEq θ t t' θ') : StOK S θ → t.ok S → t'.ok S → StOK S θ' := by
  induction h with
  | bv | con => exact fun h _ _ => h
  | cn hu => exact fun h ht ht' => h.uni hu ht ht'
  | app _ _ ih1 ih2 => exact fun h ht ht' => ih2 (ih1 h ht.1 ht'.1) ht.2 ht'.2

theorem AEq.ok {θ a b θ'} (h : AEq θ a b θ') : StOK S θ → a.ok S → b.ok S → StOK S θ' := by
  induction h with
  | and _ _ ih1 ih2 | or _ _ ih1 ih2 | imp _ _ ih1 ih2 => exact fun h ha hb => ih2 (ih1 h ha.1 hb.1) ha.2 hb.2
  | eq hu h1 h2 => exact fun h ha hb => h2.ok (h1.ok (h.uni hu ha.2.2 hb.2.2) ha.1 hb.1) ha.2.1 hb.2.1
  | all hu _ ih | ex hu _ ih => exact fun h ha hb => ih (h.uni hu ha.1 hb.1) ha.2 hb.2
  | allP _ ih => exact ih
  | tp h => exact h.ok
  | _ => exact fun h _ _ => h

/-! ## The rules -/

/-- more than any type parameter in a term or proposition -/
def Tm.sup : Tm → Nat
  | .cn _ τ | .con _ τ => τ.top
  | .app a b => a.sup + b.sup
  | _ => 0
def F.sup : F → Nat
  | .and a b | .or a b | .imp a b => a.sup + b.sup
  | .eq t u τ => t.sup + u.sup + τ.top
  | .all τ a | .ex τ a => τ.top + a.sup
  | .allP a => a.sup
  | .tp t => t.sup
  | _ => 0

/-- ψ, which has no unknowns in a proof -/
abbrev upC (ψ : List (Nat × Ty)) : List (Nat × UT) := ψ.map fun p => (p.1, up p.2)

section
variable (S : File) (ψ : List (Nat × Ty)) (φ : List Nat) (Γ : List F)

/-- [H] without an annotation: (entry), with new unknowns for the types σ̄, and (hypothesis) -/
inductive Look : St → EF → St → Prop where
  | entry {st it} : it ∈ S.ents → Look st (it.a.at fun i => .uk (st.next + i)) ⟨st.θ, st.next + it.a.sup⟩
  | hypothesis {st a} : a ∈ Γ → Look st (a.at .tv) st

/-- [H], or [H] : B, where B is checked, and compared with what H says -/
inductive UHyp : St → EF → St → Prop where
  | plain {st st₁ a} : Look S Γ st a st₁ → UHyp st a st₁
  /-- Section 17.7, (annotation) -/
  | annotated {st st₁ st₂ r a b θ'} : Look S Γ st b st₁ → ChkP S (upC ψ) φ [] 0 st₁ r a st₂ → AEq st₂.θ a b θ' →
      UHyp st a ⟨θ', st₂.next⟩

/-- Sections 9.2 and 17.7: ψ ; θ ; Γ ⊢ s : A ≫ C ⊣ θ' -/
inductive USpine : St → EF → EF → St → Prop where
  | id {st a} : USpine st a a st
  /-- (⊃-spine-app) -/
  | imp {st st₁ st' b b' c d θ₂} : UHyp S ψ φ Γ st b' st₁ → AEq st₁.θ b b' θ₂ → USpine ⟨θ₂, st₁.next⟩ c d st' →
      USpine st (.imp b c) d st'
  /-- (∀-spine-app) -/
  | all {st st₁ st' r e τ a d} : Chk S (upC ψ) [] st r e τ st₁ → USpine st₁ (a.openT 0 e) d st' → USpine st (.all τ a) d st'
end

/-! ## What they give -/

section
variable {ψ : List (Nat × Ty)} {φ : List Nat} {Γ : List F}

theorem CtxOK.up (hC : CtxOK S ψ φ Γ) : ∀ p ∈ upC ψ, p.2.ok S := by
  intro p hp; obtain ⟨q, hq, rfl⟩ := List.mem_map.mp hp; exact ok_up (hC.ctx q hq)

theorem ok_tv (i) : (UT.tv i).ok S := fun _ _ => .tv trivial

theorem fill_at_tv (s) (a : F) : (a.at .tv).fill s = a := by
  rw [entry_fill]; exact F.inst_tv a

theorem Look.sound (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {st a st'} (h : Look S Γ st a st') :
    st'.θ = st.θ ∧ a.ok S ∧ ∀ {s}, Tys S s → Hyp S Γ (a.fill s) := by
  cases h with
  | entry h =>
    exact ⟨rfl, (hS.ents _ h).at_ok hS.sig (by simp) fun _ => ok_uk _,
      fun hs => by rw [entry_fill]; exact .entry _ h fun _ => hs _⟩
  | hypothesis h => exact ⟨rfl, (hC.hyps _ h).at_ok hS.sig hC.ctx ok_tv, fun _ => by rw [fill_at_tv]; exact .hypothesis h⟩

theorem UHyp.keeps (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {st a st'} (h : UHyp S ψ φ Γ st a st') (h0 : StOK S st.θ) :
    StOK S st'.θ ∧ a.ok S := by
  cases h with
  | plain h => obtain ⟨e, h1, _⟩ := h.sound hS hC; exact ⟨e ▸ h0, h1⟩
  | annotated h hb he =>
    obtain ⟨e, h1, _⟩ := h.sound hS hC
    have h2 := hb.prop_ok hS.sig hC.up
    exact ⟨he.ok ⟨hb.wf (e ▸ h0.acyc), hb.ty hS.sig hC.up (by simp) (e ▸ h0.tys)⟩ h2 h1, h2⟩

/-- **[H] : A is one that (entry) or (hypothesis) allows**, also with an annotation, for every solution of the unknowns -/
theorem UHyp.sound (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {st a st'} (h : UHyp S ψ φ Γ st a st') {s} (hw : Tys S s)
    (hs : Sat s st'.θ) : Sat s st.θ ∧ Hyp S Γ (a.fill s) := by
  cases h with
  | plain h => obtain ⟨e, _, h1⟩ := h.sound hS hC; exact ⟨e ▸ hs, h1 hw⟩
  | annotated h hb he =>
    obtain ⟨e, _, h1⟩ := h.sound hS hC
    obtain ⟨a1, e1⟩ := aeq_sound (S := S) (ψ := ψ) (φ := φ) (Δ := []) (m := 0) he hs
    obtain ⟨a0, p⟩ := hb.sound hw a1
    rw [fillC_up] at p
    exact ⟨e ▸ a0, e1 p ((h1 hw).prp hS hC) ▸ h1 hw⟩

theorem USpine.keeps (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {st a d st'} (h : USpine S ψ φ Γ st a d st') :
    StOK S st.θ → a.ok S → StOK S st'.θ ∧ d.ok S := by
  induction h with
  | id => exact fun h ha => ⟨h, ha⟩
  | imp hb he _ ih =>
    intro h ha
    obtain ⟨h1, h2⟩ := hb.keeps hS hC h
    exact ih (he.ok h1 ha.1 h2) ha.2
  | all ht _ ih =>
    intro h ha
    exact ih ⟨ht.wf h.acyc, ht.ty hS.sig hC.up (by simp) h.tys ha.1⟩ (EF.openT_ok (ht.term_ok hS.sig hC.up) ha.2)

/-- **A spine whose terms were checked against types with unknowns is one of the rules** of Section 9.2, for every
    solution of the unknowns -/
theorem USpine.sound (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {st a d st'} (h : USpine S ψ φ Γ st a d st') : ∀ {s}, Tys S s →
    Sat s st'.θ → Sat s st.θ ∧ (Prp S ψ φ [] 0 (a.fill s) → Spine S ψ Γ (a.fill s) (d.fill s) ∧ Prp S ψ φ [] 0 (d.fill s)) := by
  induction h with
  | id => exact fun _ hs => ⟨hs, fun h => ⟨.id, h⟩⟩
  | imp hb he _ ih =>
    intro s hw hs
    obtain ⟨a2, h2⟩ := ih hw hs
    obtain ⟨a1, e⟩ := aeq_sound (S := S) (ψ := ψ) (φ := φ) (Δ := []) (m := 0) he a2
    obtain ⟨a0, hb⟩ := hb.sound hS hC hw a1
    refine ⟨a0, fun h => ?_⟩
    cases h with | imp p q =>
    obtain ⟨h3, h4⟩ := h2 q
    exact ⟨.imp (e p (hb.prp hS hC) ▸ hb) h3, h4⟩
  | all ht _ ih =>
    intro s hw hs
    obtain ⟨a1, h1⟩ := ih hw hs
    obtain ⟨a0, t⟩ := ht.sound hw a1
    rw [fillC_up] at t
    refine ⟨a0, fun h => ?_⟩
    cases h with | all _ p =>
    rw [EF.fill_openT] at h1
    obtain ⟨h3, h4⟩ := h1 (Prp.openT (Δ := []) t p)
    exact ⟨.all t h3, h4⟩
end

/-! ## Simple proofs of a statement with unknowns -/

/-- t₁ = u₁ : τ₁ , ... , tₙ = uₙ : τₙ , and the conjuncts of a proposition -/
def ueqL (ts us : List ETm) (tys : List UT) : List EF := List.zipWith (fun p τ => .eq p.1 p.2 τ) (ts.zip us) tys
def uconj : EF → List EF
  | .and a b => uconj a ++ uconj b
  | a => [a]

section
variable (S : File) (ψ : List (Nat × Ty)) (φ : List Nat) (Γ : List F)

/-- Section 17.7: ψ ; θ ; Γ ⊢ spf : A ⊣ θ' -/
inductive UPf : St → EF → St → Prop where
  | topR {st} : UPf st .top st
  | andR {st st₁ st₂ a b} : UPf st a st₁ → UPf st₁ b st₂ → UPf st (.and a b) st₂
  | orR1 {st st₁ a b} : UPf st a st₁ → UPf st (.or a b) st₁
  | orR2 {st st₁ a b} : UPf st b st₁ → UPf st (.or a b) st₁
  /-- Section 17.7, (∃R) -/
  | exR {st st₁ st' r e τ a} : Chk S (upC ψ) [] st r e τ st₁ → UPf st₁ (a.openT 0 e) st' → UPf st (.ex τ a) st'
  | byH {st st₁ a b θ'} : UHyp S ψ φ Γ st b st₁ → AEq st₁.θ b a θ' → UPf st a ⟨θ', st₁.next⟩
  | therefore {st st₁ st' r a a' θ₂} : ChkP S (upC ψ) φ [] 0 st r a' st₁ → AEq st₁.θ a' a θ₂ → UPf ⟨θ₂, st₁.next⟩ a st' →
      UPf st a st'
  /-- (spine-app) -/
  | spine {st st₁ st₂ a b d θ'} : UHyp S ψ φ Γ st b st₁ → USpine S ψ φ Γ st₁ b d st₂ → AEq st₂.θ d a θ' →
      UPf st a ⟨θ', st₂.next⟩
  /-- (fixed), with (eq) -/
  | byEq {st t u τ b hs used} (L : List (Tm × Tm)) : NewTys (Used st.θ ψ Γ t u τ) b → (∀ c ∈ hs, c.In S Γ) →
      (∀ p ∈ L, ∃ σ, CitedE S used hs (.eq (t.fill (solve st.θ b)) (u.fill (solve st.θ b)) (τ.fill (solve st.θ b))) (.eq p.1 p.2 σ)) →
      Entails (L.map fun p => (p.1.erase, p.2.erase)) (t.fill (solve st.θ b)).erase (u.fill (solve st.θ b)).erase →
      UPf st (.eq t u τ) st
  /-- (fixed), with (evaluation) -/
  | byEval {st t u τ b hs used t' u'} (L : List ((Tm × Tm) × (Tm × Tm))) : NewTys (Used st.θ ψ Γ t u τ) b → (∀ c ∈ hs, c.In S Γ) →
      (∀ p ∈ L, (∃ σ, CitedE S used hs (.eq (t.fill (solve st.θ b)) (u.fill (solve st.θ b)) (τ.fill (solve st.θ b))) (.eq p.1.1 p.1.2 σ)) ∧
        Nf S ψ p.1.1 p.2.1 ∧ Nf S ψ p.1.2 p.2.2) →
      Nf S ψ (t.fill (solve st.θ b)) t' → Nf S ψ (u.fill (solve st.θ b)) u' →
      Entails (L.map fun p => (p.2.1.erase, p.2.2.erase)) t'.erase u'.erase → UPf st (.eq t u τ) st
  | distinct {st c d τc τd τ ts us} : c ≠ d → ts.length = ar S.dt c → us.length = ar S.dt d →
      UPf st (.imp (.eq (eapps (.con c τc) ts) (eapps (.con d τd) us) τ) .bot) st
  | inject {st c tys τ ts us C E θ'} : tys.length = ar S.dt c → ts.length = ar S.dt c → us.length = ar S.dt c →
      (E ∈ ueqL ts us tys ∨ uconj E = ueqL ts us tys) → AEq st.θ E C θ' →
      UPf st (.imp (.eq (eapps (.con c (uarrows tys τ)) ts) (eapps (.con c (uarrows tys τ)) us) τ) C) ⟨θ', st.next⟩
end

section
variable {ψ : List (Nat × Ty)} {φ : List Nat} {Γ : List F}

theorem eapps_head : ∀ {es : List ETm} {h : ETm}, (eapps h es).ok S → h.ok S
  | [], _, h => h
  | e :: es, h, H => (eapps_head (es := es) (h := .app h e) H).1

theorem uarrows_args : ∀ {ts : List UT} {r : UT}, (uarrows ts r).ok S → ∀ t ∈ ts, t.ok S
  | _ :: _, _, h, t, ht => by
    rcases List.mem_cons.mp ht with rfl | ht
    · intro s hs; cases h s hs; assumption
    · exact uarrows_args (fun s hs => by cases h s hs; assumption) t ht

theorem eapps_args : ∀ {es : List ETm} {h : ETm}, (eapps h es).ok S → ∀ e ∈ es, e.ok S
  | [], _, _ => fun _ h => by simp at h
  | e :: es, h, H => fun e' he => by
    rcases List.mem_cons.mp he with rfl | he
    · exact (eapps_head (es := es) (h := .app h e') H).2
    · exact eapps_args (h := .app h e) H e' he

theorem ueqL_ok : ∀ {ts us : List ETm} {tys : List UT}, (∀ t ∈ ts, t.ok S) → (∀ u ∈ us, u.ok S) → (∀ τ ∈ tys, τ.ok S) →
    ∀ E ∈ ueqL ts us tys, E.ok S
  | t :: ts, u :: us, τ :: tys, h1, h2, h3, E, hE => by
    simp only [ueqL, List.zip_cons_cons, List.zipWith_cons_cons, List.mem_cons] at hE
    rcases hE with rfl | hE
    · exact ⟨h1 _ (.head _), h2 _ (.head _), h3 _ (.head _)⟩
    · exact ueqL_ok (fun t h => h1 t (.tail _ h)) (fun t h => h2 t (.tail _ h)) (fun t h => h3 t (.tail _ h)) E hE
  | [], _, _, _, _, _, _, hE => by simp [ueqL] at hE
  | _ :: _, [], _, _, _, _, _, hE => by simp [ueqL] at hE
  | _ :: _, _ :: _, [], _, _, _, _, hE => by simp [ueqL] at hE

theorem uconj_ok {E : EF} (h : ∀ B ∈ uconj E, B.ok S) : E.ok S := by
  induction E with
  | and a b iha ihb =>
    simp only [uconj, List.mem_append] at h
    exact ⟨iha fun B hB => h B (.inl hB), ihb fun B hB => h B (.inr hB)⟩
  | _ => exact h _ (by simp [uconj])

theorem fill_ueqL (s) : ∀ (ts us : List ETm) (tys : List UT),
    (ueqL ts us tys).map (EF.fill s) = eqL (ts.map (ETm.fill s)) (us.map (ETm.fill s)) (tys.map (UT.fill s))
  | t :: ts, u :: us, τ :: tys => by
    have := fill_ueqL s ts us tys
    simp only [ueqL, eqL, List.zip_cons_cons, List.zipWith_cons_cons, List.map_cons, EF.fill] at this ⊢; rw [this]
  | [], _, _ => by simp [ueqL, eqL]
  | _ :: _, [], _ => by simp [ueqL, eqL]
  | _ :: _, _ :: _, [] => by simp [ueqL, eqL]

theorem fill_uconj (s) : ∀ E : EF, (uconj E).map (EF.fill s) = conj (E.fill s)
  | .and a b => by simp only [uconj, List.map_append, EF.fill, conj, fill_uconj s a, fill_uconj s b]
  | .top | .bot | .or _ _ | .imp _ _ | .eq _ _ _ | .all _ _ | .ex _ _ | .pv _ | .pb _ | .allP _ | .tp _ => rfl

theorem eqL_prp : ∀ {ts us : List Tm} {tys : List Ty}, TpL S ψ [] ts tys → TpL S ψ [] us tys → (∀ τ ∈ tys, S.type τ) →
    ∀ B ∈ eqL ts us tys, Prp S ψ φ [] 0 B
  | _, _, _, .nil, .nil, _, B, hB => by simp [eqL] at hB
  | _, _, _, .cons h hs, .cons h' hs', ht, B, hB => by
    simp only [eqL, List.zip_cons_cons, List.zipWith_cons_cons, List.mem_cons] at hB
    rcases hB with rfl | hB
    · exact .eq (ht _ (.head _)) h h'
    · exact eqL_prp hs hs' (fun τ h => ht τ (.tail _ h)) B hB

theorem conj_prp {C : F} (h : ∀ B ∈ conj C, Prp S ψ φ [] 0 B) : Prp S ψ φ [] 0 C := by
  induction C with
  | and a b iha ihb =>
    simp only [conj, List.mem_append] at h
    exact .and (iha fun B hB => h B (.inl hB)) (ihb fun B hB => h B (.inr hB))
  | _ => exact h _ (by simp [conj])

/-- the arguments of a constructor have the types it is written with -/
theorem con_args {c tys τ} {ts : List Tm} (hl : tys.length = ts.length) (h : Tp S ψ [] (apps (.con c (arrows tys τ)) ts) τ) :
    TpL S ψ [] ts tys := by
  obtain ⟨tys', h2, h1⟩ := h.unapps
  generalize e : arrows tys' τ = σ at h2
  cases h2 with | con _ =>
  obtain ⟨rfl, _⟩ := arrows_inj e (by rw [hl, h1.len])
  exact h1

/-- **A simple proof of a statement with unknowns is a proof by the rules**, for every solution of the unknowns; and
    there is a solution (`StOK.solve`) -/
theorem UPf.sound (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {st a st'} (h : UPf S ψ φ Γ st a st') : StOK S st.θ → a.ok S →
    (∀ s, Tys S s → Sat s st.θ → Prp S ψ φ [] 0 (a.fill s)) →
    StOK S st'.θ ∧ ∀ s, Tys S s → Sat s st'.θ → Sat s st.θ ∧ Dv S ψ φ Γ (a.fill s) := by
  induction h with
  | topR => exact fun h _ _ => ⟨h, fun _ _ hs => ⟨hs, .topR⟩⟩
  | andR _ _ ih1 ih2 =>
    intro h ha hp
    obtain ⟨h1, d1⟩ := ih1 h ha.1 fun s hw hs => by cases hp s hw hs; assumption
    obtain ⟨h2, d2⟩ := ih2 h1 ha.2 fun s hw hs => by cases hp s hw (d1 s hw hs).1; assumption
    refine ⟨h2, fun s hw hs => ?_⟩
    obtain ⟨a1, d2⟩ := d2 s hw hs; obtain ⟨a0, d1⟩ := d1 s hw a1
    exact ⟨a0, .andR d1 d2⟩
  | orR1 _ ih =>
    intro h ha hp
    obtain ⟨h1, d1⟩ := ih h ha.1 fun s hw hs => by cases hp s hw hs; assumption
    exact ⟨h1, fun s hw hs => ⟨(d1 s hw hs).1, .orR1 (d1 s hw hs).2⟩⟩
  | orR2 _ ih =>
    intro h ha hp
    obtain ⟨h1, d1⟩ := ih h ha.2 fun s hw hs => by cases hp s hw hs; assumption
    exact ⟨h1, fun s hw hs => ⟨(d1 s hw hs).1, .orR2 (d1 s hw hs).2⟩⟩
  | exR ht _ ih =>
    intro h ha hp
    have ty : ∀ s, Tys S s → Sat s _ → Sat s _ ∧ Tp S ψ [] _ _ := fun s hw hs => by
      have := ht.sound hw hs; rw [fillC_up] at this; exact this
    obtain ⟨h1, d⟩ := ih ⟨ht.wf h.acyc, ht.ty hS.sig hC.up (by simp) h.tys ha.1⟩ (EF.openT_ok (ht.term_ok hS.sig hC.up) ha.2)
      fun s hw hs => by
        obtain ⟨a0, t⟩ := ty s hw hs
        rw [EF.fill_openT]
        cases hp s hw a0 with | ex _ p => exact Prp.openT (Δ := []) t p
    refine ⟨h1, fun s hw hs => ?_⟩
    obtain ⟨a1, d⟩ := d s hw hs
    obtain ⟨a0, t⟩ := ty s hw a1
    rw [EF.fill_openT] at d
    exact ⟨a0, .exR t d⟩
  | byH hb he =>
    intro h ha hp
    obtain ⟨h1, h2⟩ := hb.keeps hS hC h
    refine ⟨he.ok h1 h2 ha, fun s hw hs => ?_⟩
    obtain ⟨a1, e⟩ := aeq_sound (S := S) (ψ := ψ) (φ := φ) (Δ := []) (m := 0) he hs
    obtain ⟨a0, hb⟩ := hb.sound hS hC hw a1
    exact ⟨a0, .byH (e (hb.prp hS hC) (hp s hw a0) ▸ hb)⟩
  | therefore hb he _ ih =>
    intro h ha hp
    have h1 : StOK S _ := ⟨hb.wf h.acyc, hb.ty hS.sig hC.up (by simp) h.tys⟩
    have up : ∀ s, Tys S s → Sat s _ → Sat s _ := fun s hw hs =>
      (hb.sound hw (aeq_sound (S := S) (ψ := ψ) (φ := φ) (Δ := []) (m := 0) he hs).1).1
    obtain ⟨h2, d⟩ := ih (he.ok h1 (hb.prop_ok hS.sig hC.up) ha) ha fun s hw hs => hp s hw (up s hw hs)
    exact ⟨h2, fun s hw hs => ⟨up s hw (d s hw hs).1, (d s hw hs).2⟩⟩
  | spine hb hp' he =>
    intro h ha hp
    obtain ⟨h1, h2⟩ := hb.keeps hS hC h
    obtain ⟨h3, h4⟩ := hp'.keeps hS hC h1 h2
    refine ⟨he.ok h3 h4 ha, fun s hw hs => ?_⟩
    obtain ⟨a2, e⟩ := aeq_sound (S := S) (ψ := ψ) (φ := φ) (Δ := []) (m := 0) he hs
    obtain ⟨a1, sp⟩ := hp'.sound hS hC hw a2
    obtain ⟨a0, hb⟩ := hb.sound hS hC hw a1
    obtain ⟨sp, p⟩ := sp (hb.prp hS hC)
    exact ⟨a0, .spine hb (e p (hp s hw a0) ▸ sp)⟩
  | byEq L hb hi hL hent =>
    intro h _ hp
    obtain ⟨hw', hs'⟩ := h.solve hb.ty
    exact ⟨h, fun s hw hs => ⟨hs, fixed_eq hS hC hb (hp _ hw' hs') hi L hL hent hw hs⟩⟩
  | byEval L hb hi hL nt nu hent =>
    intro h _ hp
    obtain ⟨hw', hs'⟩ := h.solve hb.ty
    exact ⟨h, fun s hw hs => ⟨hs, fixed_eval hS hC hb (hp _ hw' hs') hi L hL nt nu hent hw hs⟩⟩
  | distinct hne hl hl' =>
    intro h _ hp
    refine ⟨h, fun s hw hs => ⟨hs, ?_⟩⟩
    have p := hp s hw hs
    simp only [EF.fill, fill_eapps, ETm.fill] at p ⊢
    cases p with | imp p _ => cases p with | eq _ ht hu =>
    exact .distinct hne (by simpa using hl) (by simpa using hl') ht hu
  | @inject st c tys τ ts us C E θ' h1 h2 h3 hE he =>
    intro h ha hp
    -- the types of the arguments are types, since that of the constructor is
    have hty : ∀ τ ∈ tys, τ.ok S := uarrows_args (eapps_head ha.1.1)
    have hE' : E.ok S := by
      have := ueqL_ok (eapps_args ha.1.1) (eapps_args ha.1.2.1) hty
      rcases hE with hE | hE
      · exact this E hE
      · exact uconj_ok (hE ▸ this)
    refine ⟨he.ok h hE' ha.2, fun s hw hs => ?_⟩
    obtain ⟨a0, e⟩ := aeq_sound (S := S) (ψ := ψ) (φ := φ) (Δ := []) (m := 0) he hs
    refine ⟨a0, ?_⟩
    have p := hp s hw a0
    simp only [EF.fill, fill_eapps, ETm.fill, fill_uarrows] at p ⊢
    cases p with | imp p q => cases p with | eq _ ht hu =>
    have hEs : Eqs (ts.map (ETm.fill s)) (us.map (ETm.fill s)) (tys.map (UT.fill s)) (E.fill s) := by
      rcases hE with hE | hE
      · exact .inl (fill_ueqL s ts us tys ▸ List.mem_map.mpr ⟨E, hE, rfl⟩)
      · exact .inr (by rw [← fill_uconj, hE, fill_ueqL])
    have hpE : Prp S ψ φ [] 0 (E.fill s) := by
      have := eqL_prp (φ := φ) (con_args (by simp [h1, h2]) ht) (con_args (by simp [h1, h3]) hu) (fun τ hτ => by
        obtain ⟨σ, hσ, rfl⟩ := List.mem_map.mp hτ; exact hty σ hσ s hw)
      rcases hEs with h | h
      · exact this _ h
      · exact conj_prp (h ▸ this)
    rw [← e hpE q]
    exact .inject (by simpa using h1) (by simpa using h2) (by simpa using h3) ht hu hEs

/-! ## Statements without unknowns, `we know`, and terms given to a hypothesis -/

/-- **A statement of the file or a goal, without unknowns**: whatever is left unknown inside the proof, it is a proof -/
theorem found_proof (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {c : F} (hc : Prp S ψ φ [] 0 c) {n st'}
    (h : UPf S ψ φ Γ ⟨[], n⟩ (c.at .tv) st') : Dv S ψ φ Γ c := by
  obtain ⟨h1, d⟩ := h.sound hS hC .nil (hc.at_ok hS.sig hC.ctx ok_tv) fun s _ _ => by rw [fill_at_tv]; exact hc
  obtain ⟨hw, hs⟩ := h1.solve (b := fun _ => .abs 0) fun _ => .abs
  have := (d _ hw hs).2; rwa [fill_at_tv] at this

/-- **(hyp-label): `we know` [H] : A because spf , p.** A is checked, and can have unknowns that spf solves. Those that are left are
    closed with types b, and p uses A at these types; this is (hyp-label) for the A that was found -/
theorem we_know (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {n r a st₁ st₂ c} (ha : ChkP S (upC ψ) φ [] 0 ⟨[], n⟩ r a st₁)
    (hp : UPf S ψ φ Γ st₁ a st₂) {b : Nat → Ty} (hb : Tys S b) :
    Prp S ψ φ [] 0 (a.fill (solve st₂.θ b)) ∧ Dv S ψ φ Γ (a.fill (solve st₂.θ b)) ∧
      (Dv S ψ φ (a.fill (solve st₂.θ b) :: Γ) c → Dv S ψ φ Γ c) := by
  have h0 : ∀ s, Tys S s → Sat s st₁.θ → Prp S ψ φ [] 0 (a.fill s) := fun s hw hs => by
    have := (ha.sound hw hs).2; rwa [fillC_up] at this
  obtain ⟨h1, d⟩ := hp.sound hS hC ⟨ha.wf .nil, ha.ty hS.sig hC.up (by simp) StOK.nil.tys⟩ (ha.prop_ok hS.sig hC.up) h0
  obtain ⟨hw, hs⟩ := h1.solve hb
  obtain ⟨a1, d⟩ := d _ hw hs
  exact ⟨h0 _ hw a1, d, fun h => .label (h0 _ hw a1) d h⟩

/-- [H] : A, closed: what is added to Γ, or used, by the rules that take a hypothesis apart -/
theorem closed_hyp (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {n a st'} (h : UHyp S ψ φ Γ ⟨[], n⟩ a st') {b : Nat → Ty} (hb : Tys S b) :
    Hyp S Γ (a.fill (solve st'.θ b)) := by
  obtain ⟨hw, hs⟩ := ((h.keeps hS hC .nil).1).solve hb
  exact (h.sound hS hC hw hs).2

/-- (∀L): t is checked against a type that can have unknowns, and what is added to Γ is closed -/
theorem forall_left (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {n τ a r e st₁ st₂ c} (h : UHyp S ψ φ Γ ⟨[], n⟩ (.all τ a) st₁)
    (ht : Chk S (upC ψ) [] st₁ r e τ st₂) {b : Nat → Ty} (hb : Tys S b)
    (hp : Dv S ψ φ ((a.openT 0 e).fill (solve st₂.θ b) :: Γ) c) : Dv S ψ φ Γ c := by
  obtain ⟨h1, h2⟩ := h.keeps hS hC .nil
  obtain ⟨hw, hs⟩ := StOK.solve (S := S) ⟨ht.wf h1.acyc, ht.ty hS.sig hC.up (by simp) h1.tys h2.1⟩ hb
  obtain ⟨a1, t⟩ := ht.sound hw hs
  rw [fillC_up] at t
  exact .allL (h.sound hS hC hw a1).2 t (EF.fill_openT _ e a 0 ▸ hp)
/-- (∃R) for a proof that is not simple: the types that t leaves unknown are closed before it -/
theorem exists_right (hS : S.Typed) (hC : CtxOK S ψ φ Γ) {n τ a r e st₁} (hτ : S.type τ) (ht : Chk S (upC ψ) [] ⟨[], n⟩ r e (up τ) st₁)
    {b : Nat → Ty} (hb : Tys S b) (hp : Dv S ψ φ Γ (a.openT 0 (e.fill (solve st₁.θ b)))) : Dv S ψ φ Γ (.ex τ a) := by
  have t := found_types hS.sig hC.up (by simp) (ok_up hτ) .nil StOK.nil.tys ht hb
  simp only [fillC_up, fill_up, List.map_nil] at t
  exact .exR t hp
end

/-! ## Examples: from [refl] : ∀x : 'a . x = x : 'a and u : 'a -/

/-- [refl] with zero : zero = zero : nat . zero is checked against ?α, and gives it the type nat -/
example (rest) : let S := exFile rest (.tv 0) [.all (.tv 0) (.eq (.bv 0) (.bv 0) (.tv 0))]
    ∃ st', UPf S [] [] [] ⟨[], 0⟩ ((F.eq zero zero nat).at .tv) st' :=
  ⟨_, .spine (.plain (.entry (it := ⟨.all (.tv 0) (.eq (.bv 0) (.bv 0) (.tv 0)), false⟩) (.head _)))
    (.all (.constructor (S := exFile rest _ _) (c := (0, 0)) (ts := []) (es := []) 0 (by simp [exFile, exSig]) (by simp)
      (.solveR rfl (by simp [Sol.app, UT.U, uarrows, news, exFile, exSig, Decl.args])) .nil) .id)
    (.eq (.data rfl rfl (.same rfl trivial)) .con .con)⟩

/-- the file with len : 'a list → nat -/
abbrev lenFile (rest : Nat → Decl) : File := exFile rest (.arrow (list (.tv 0)) nat) []
/-- [k] : len [] = zero , at nat list -/
def lenNat : F := .eq (.app (.cn 0 (.arrow (list nat) nat)) (.con (2, 0) (list nat))) zero nat

/-- choose (len []) . by [k] proves ∃n : nat . n = zero : [k] decides the type of [] -/
theorem choose_found (rest) (Γ : List F) (hk : lenNat ∈ Γ) :
    ∃ st', UPf (lenFile rest) [] [] Γ ⟨[], 0⟩ ((F.ex nat (.eq (.bv 0) zero nat)).at .tv) st' := by
  refine ⟨_, .exR (r := .app (.nm 0) (.con (2, 0))) (.infer (.app (.instance (x := 0) rfl)
    (.arrow rfl rfl (.solveR rfl ?_) (.solveR rfl ?_))
    (.constructor (S := lenFile rest) (c := (2, 0)) (ts := []) (es := []) 0 (by simp [exFile, exSig]) (by simp)
      (.data rfl rfl (.cons rfl rfl (.solveL rfl ?_) (.same rfl trivial))) .nil)) (.data rfl rfl (.same rfl trivial)))
    (.byH (.plain (.hypothesis hk)) (.eq (.data rfl rfl (.same rfl trivial))
      (.app (.cn (.arrow rfl rfl (.data rfl rfl (.cons rfl rfl (.solveR rfl ?_) (.same rfl trivial))) (.data rfl rfl (.same rfl trivial)))) .con) .con))⟩ <;>
    simp [Sol.app, UT.U, nat, list, UT.set, Ty.at, Ty.top]

theorem choose_example (rest) (hd : ∀ d, DeclOK (exSig rest) d) :
    Dv (lenFile rest) [] [] [.all (list nat) (.eq (.app (.cn 0 (.arrow (list nat) nat)) (.bv 0)) zero nat), lenNat]
      (.ex nat (.eq (.bv 0) zero nat)) := by
  have tn : (lenFile rest).type nat := .data trivial .nil
  have tl : (lenFile rest).type (list nat) := .data trivial (.cons tn .nil)
  have hf : ∀ Δ, Tp (lenFile rest) [] Δ (.cn 0 (.arrow (list nat) nat)) (.arrow (list nat) nat) :=
    fun Δ => .inst (x := 0) (τ := .arrow (list (.tv 0)) nat) (fun _ => nat) rfl fun _ => tn
  have hz : ∀ Δ, Tp (lenFile rest) [] Δ zero nat := fun _ => .con (zero_at rest)
  have hS : (lenFile rest).Typed := ⟨⟨hd, fun x τ h => by
    simp only [exFile] at h; split at h <;> cases h
    exact .arrow (.data trivial (.cons (.tv trivial) .nil)) (.data trivial .nil)⟩, by simp [exFile]⟩
  obtain ⟨_, h⟩ := choose_found rest [.all (list nat) (.eq (.app (.cn 0 (.arrow (list nat) nat)) (.bv 0)) zero nat), lenNat]
    (.tail _ (.head _))
  refine found_proof hS ⟨by simp, fun g hg => ?_⟩ (.ex tn (.eq tn (.bv rfl) (hz _))) h
  simp only [List.mem_cons, List.not_mem_nil, or_false] at hg
  rcases hg with rfl | rfl
  · exact .all tl (.eq tn (.app (hf _) (.bv rfl)) (hz _))
  · exact .eq tn (.app (hf _) (.con (nil_con tn))) (hz _)

/-- (fixed): u = u at ?α is proven at a new type, and so at every type -/
example (rest) (hd : ∀ d, DeclOK (exSig rest) d) {s : Nat → Ty} (hw : Tys (exFile rest (.tv 0) []) s) :
    Dv (exFile rest (.tv 0) []) [] [] [] (.eq (.cn 0 (s 0)) (.cn 0 (s 0)) (s 0)) := by
  have hS : (exFile rest (.tv 0) []).Typed := ⟨⟨hd, fun x τ h => by
    simp only [exFile] at h; split at h <;> cases h; exact .tv trivial⟩, by simp [exFile]⟩
  have hb : NewTys (Used [] [] [] (.cn 0 (.uk 0)) (.cn 0 (.uk 0)) (.uk 0)) .tv :=
    ⟨id, fun _ _ h => h, fun i h => by simp [Used, ETm.hasTV, UT.has] at h, rfl⟩
  have h := UPf.byEq (S := exFile rest (.tv 0) []) (φ := []) (st := ⟨[], 1⟩) (hs := []) (used := fun _ => False) [] hb
    (by simp) (by simp) fun _ _ => rfl
  refine ((h.sound hS ⟨by simp, by simp⟩ .nil ⟨ok_uk 0, ok_uk 0, ok_uk 0⟩ fun s hw _ => ?_).2 s hw fun p hp => by simp at hp).2
  have hu : Tp (exFile rest (.tv 0) []) [] [] (.cn 0 (s 0)) (s 0) := .inst (τ := .tv 0) s rfl hw
  exact .eq (hw 0) hu hu
end YUP.Ext
