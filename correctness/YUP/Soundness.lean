/-
  YUP formalisation: soundness of the rules.

  Main theorem `sound`: if  ψ;Γ ⊢ A  is derivable, then A is true in every model and every
  assignment of values to the variables of ψ (of the right types) that makes Γ true.
  Corollary `consistent`: if the definitions can all be true, Falsity cannot be proven.
-/
import YUP.Rules

namespace YUP

/-- the variables of ψ have values of their types -/
def Respects (M : Model) (ψ : Ctx) (ρ : Nat → V) : Prop :=
  ∀ x τ, lookup ψ x = some τ → M.has τ (ρ x)

/-- every hypothesis is true -/
def Holds (M : Model) (ρ e : Nat → V) (v ep : Nat → Prop) (Γ : List F) : Prop :=
  ∀ g ∈ Γ, g.eval M ρ e v ep

theorem respects_upd {M : Model} {ψ : Ctx} {ρ : Nat → V} {τ : Ty} {x : V} (y : Nat)
    (h : Respects M ψ ρ) (hx : M.has τ x) : Respects M ((y, τ) :: ψ) (upd ρ y x) := by
  intro z σ hz
  simp only [lookup] at hz
  by_cases hzy : z = y
  · subst hzy; simp at hz; subst hz; simp [upd]; exact hx
  · simp [hzy] at hz; simp [upd, hzy]; exact h z σ hz

theorem holds_cons {M : Model} {ρ e : Nat → V} {v ep : Nat → Prop} {Γ : List F} {a : F}
    (ha : a.eval M ρ e v ep) (hG : Holds M ρ e v ep Γ) : Holds M ρ e v ep (a :: Γ) := by
  intro g hg
  rcases List.mem_cons.mp hg with h | h
  · subst h; exact ha
  · exact hG g h

theorem holds_updT {M : Model} {ρ e : Nat → V} {v ep : Nat → Prop} {Γ : List F} {y : Nat} (x : V)
    (hy : y ∉ fvsTL Γ) (hG : Holds M ρ e v ep Γ) : Holds M (upd ρ y x) e v ep Γ := by
  intro g hg
  rw [F.eval_updT M ρ v y x g e ep (not_mem_fvsTL hy hg)]
  exact hG g hg

theorem holds_updP {M : Model} {ρ e : Nat → V} {v ep : Nat → Prop} {Γ : List F} {P : Nat} (q : Prop)
    (hP : P ∉ fvsPL Γ) (hG : Holds M ρ e v ep Γ) : Holds M ρ e (upd v P q) ep Γ := by
  intro g hg
  rw [F.eval_updP M ρ v P q g e ep (not_mem_fvsPL hP hg)]
  exact hG g hg

/-- [x ↦ t] A is A with x set to the value of t -/
theorem open_tm (M : Model) (ρ e : Nat → V) (v ep : Nat → Prop) (a : F) (t : Tm) (ht : t.lc 0) :
    (a.openT 0 t).eval M ρ e v ep = a.eval M ρ (scons (t.eval M ρ e) e) v ep := by
  rw [F.eval_openT M ρ v t ht a 0 e ep, ins_zero]

/-- [x ↦ y] A with y fresh: A with x set to the value given to y -/
theorem open_fv (M : Model) (ρ e : Nat → V) (v ep : Nat → Prop) (a : F) (y : Nat) (x : V)
    (hy : y ∉ a.fvsT) :
    (a.openT 0 (.fv y)).eval M (upd ρ y x) e v ep = a.eval M ρ (scons x e) v ep := by
  rw [open_tm M _ e v ep a (.fv y) (by simp [Tm.lc])]
  simp only [Tm.eval, upd, ite_true]
  exact F.eval_updT M ρ v y x a _ ep hy

/-! ## Typed terms have values of their type -/

theorem typ_sound {M : Model} {ψ : Ctx} {ρ e : Nat → V} {m : Bool} {t : Tm} {τ : Ty}
    (d : Typ ψ m t τ) (hρ : Respects M ψ ρ) : M.has τ (t.eval M ρ e) := by
  induction d with
  | var h => exact hρ _ _ h
  | app _ _ ihf iht => exact ihf _ iht
  | zero => exact ⟨0, rfl⟩
  | suc _ ih =>
    obtain ⟨k, hk⟩ := ih
    simp only [Tm.eval, hk, sucV]
    exact ⟨k + 1, rfl⟩
  | tt => exact ⟨true, rfl⟩
  | ff => exact ⟨false, rfl⟩
  | nil => exact ⟨[], rfl, by simp⟩
  | @cons a b σ _ _ iha ihb =>
    obtain ⟨xs, hxs, hall⟩ := ihb
    refine ⟨a.eval M ρ e :: xs, ?_, ?_⟩
    · simp only [Tm.eval, hxs, ofList]
    · intro w hw
      rcases List.mem_cons.mp hw with h | h
      · subst h; exact iha
      · exact hall w h
  | pair _ _ iha ihb => exact ⟨_, _, rfl, iha, ihb⟩
  | infer _ ih => exact ih

theorem typ_lc {ψ : Ctx} {m : Bool} {t : Tm} {τ : Ty} (d : Typ ψ m t τ) : t.lc 0 := by
  induction d with
  | app _ _ ihf iht => exact ⟨ihf, iht⟩
  | suc _ ih => exact ih
  | cons _ _ iha ihb => exact ⟨iha, ihb⟩
  | pair _ _ iha ihb => exact ⟨iha, ihb⟩
  | infer _ ih => exact ih
  | _ => simp [Tm.lc]

/-! ## Spines and instantiations -/

theorem spine_sound {M : Model} {ψ : Ctx} {Γ : List F} {ρ e : Nat → V} {v ep : Nat → Prop}
    {a c : F} (s : Spine ψ Γ a c) (hρ : Respects M ψ ρ) (hG : Holds M ρ e v ep Γ) :
    a.eval M ρ e v ep → c.eval M ρ e v ep := by
  induction s with
  | id => exact id
  | imp hb _ ih => intro h; exact ih (h (hG _ hb))
  | all ht _ ih =>
    intro h
    apply ih
    rw [open_tm M ρ e v ep _ _ (typ_lc ht)]
    exact h _ (typ_sound (e := e) ht hρ)

theorem inst_sound {M : Model} {ρ e : Nat → V} {v ep : Nat → Prop} {a c : F}
    (i : Inst a c) : a.eval M ρ e v ep → c.eval M ρ e v ep := by
  induction i generalizing ep with
  | id => exact id
  | step B hT hP _ ih =>
    intro h
    apply ih
    rw [F.eval_openP M ρ v B hT hP _ 0 e ep, ins_zero]
    exact h _

/-! ## Soundness -/

theorem sound {ψ : Ctx} {Γ : List F} {a : F} (d : D ψ Γ a) :
    ∀ (M : Model) (ρ e : Nat → V) (v ep : Nat → Prop),
      Respects M ψ ρ → Holds M ρ e v ep Γ → a.eval M ρ e v ep := by
  induction d with
  | topR => intros; trivial
  | botL h => intro M ρ e v ep _ hG; exact absurd (hG _ h) id
  | andR _ _ iha ihb => intro M ρ e v ep hρ hG; exact ⟨iha M ρ e v ep hρ hG, ihb M ρ e v ep hρ hG⟩
  | andL h _ ih =>
    intro M ρ e v ep hρ hG
    obtain ⟨ha, hb⟩ := hG _ h
    exact ih M ρ e v ep hρ (holds_cons ha (holds_cons hb hG))
  | orR1 _ ih => intro M ρ e v ep hρ hG; exact Or.inl (ih M ρ e v ep hρ hG)
  | orR2 _ ih => intro M ρ e v ep hρ hG; exact Or.inr (ih M ρ e v ep hρ hG)
  | orL h _ _ ih1 ih2 =>
    intro M ρ e v ep hρ hG
    rcases hG _ h with ha | hb
    · exact ih1 M ρ e v ep hρ (holds_cons ha hG)
    · exact ih2 M ρ e v ep hρ (holds_cons hb hG)
  | impR _ ih => intro M ρ e v ep hρ hG ha; exact ih M ρ e v ep hρ (holds_cons ha hG)
  | impL h _ _ iha ihc =>
    intro M ρ e v ep hρ hG
    have hb := (hG _ h) (iha M ρ e v ep hρ hG)
    exact ihc M ρ e v ep hρ (holds_cons hb hG)
  | byH h => intro M ρ e v ep _ hG; exact hG _ h
  | @exR ψ Γ a τ t ht _ ih =>
    intro M ρ e v ep hρ hG
    refine ⟨t.eval M ρ e, typ_sound (e := e) ht hρ, ?_⟩
    rw [← open_tm M ρ e v ep _ _ (typ_lc ht)]
    exact ih M ρ e v ep hρ hG
  | @exL ψ Γ a c τ y h hyΓ hyc _ ih =>
    intro M ρ e v ep hρ hG
    obtain ⟨x, hx, ha⟩ := hG _ h
    have hya : y ∉ a.fvsT := by
      have := not_mem_fvsTL hyΓ h; simpa [F.fvsT] using this
    have hc := ih M (upd ρ y x) e v ep (respects_upd y hρ hx)
      (holds_cons (by rw [open_fv M ρ e v ep a y x hya]; exact ha) (holds_updT x hyΓ hG))
    rwa [F.eval_updT M ρ v y x c e ep hyc] at hc
  | @allR ψ Γ a τ y hyΓ hya _ ih =>
    intro M ρ e v ep hρ hG x hx
    have := ih M (upd ρ y x) e v ep (respects_upd y hρ hx) (holds_updT x hyΓ hG)
    rwa [open_fv M ρ e v ep a y x (by simpa [F.fvsT] using hya)] at this
  | allL h ht _ ih =>
    intro M ρ e v ep hρ hG
    have ha := (hG _ h) _ (typ_sound (e := e) ht hρ)
    rw [← open_tm M ρ e v ep _ _ (typ_lc ht)] at ha
    exact ih M ρ e v ep hρ (holds_cons ha hG)
  | @indNat ψ Γ a n hnΓ hna _ _ ih0 ihs =>
    intro M ρ e v ep hρ hG x hx
    have hna' : n ∉ a.fvsT := by simpa [F.fvsT] using hna
    obtain ⟨k, rfl⟩ := hx
    induction k with
    | zero =>
      have := ih0 M ρ e v ep hρ hG
      rwa [open_tm M ρ e v ep a .zero (by simp [Tm.lc])] at this
    | succ k ihk =>
      have hρ' := respects_upd (τ := .nat) n hρ ⟨k, rfl⟩
      have hih : (a.openT 0 (.fv n)).eval M (upd ρ n (.n k)) e v ep := by
        rw [open_fv M ρ e v ep a n _ hna']; exact ihk
      have := ihs M _ e v ep hρ' (holds_cons hih (holds_updT _ hnΓ hG))
      rw [open_tm M _ e v ep a _ (by simp [Tm.lc])] at this
      simp only [Tm.eval, upd, ite_true, sucV] at this
      rwa [F.eval_updT M ρ v n _ a _ ep hna'] at this
  | @indList ψ Γ a τ x xs hxΓ hxa hxsΓ hxsa hne _ _ ihnil ihcons =>
    intro M ρ e v ep hρ hG w hw
    have hxa' : x ∉ a.fvsT := by simpa [F.fvsT] using hxa
    have hxsa' : xs ∉ a.fvsT := by simpa [F.fvsT] using hxsa
    obtain ⟨l, rfl, hl⟩ := hw
    induction l with
    | nil =>
      have := ihnil M ρ e v ep hρ hG
      rwa [open_tm M ρ e v ep a .nil (by simp [Tm.lc])] at this
    | cons z l ihl =>
      have hz : M.has τ z := hl z (List.mem_cons_self ..)
      have hl' : ∀ w ∈ l, M.has τ w := fun w hw => hl w (List.mem_cons_of_mem _ hw)
      let ρ1 := upd ρ xs (ofList l)
      let ρ2 := upd ρ1 x z
      have hρ1 : Respects M ((xs, .list τ) :: ψ) ρ1 := respects_upd xs hρ ⟨l, rfl, hl'⟩
      have hρ2 : Respects M ((x, τ) :: (xs, .list τ) :: ψ) ρ2 := respects_upd x hρ1 hz
      have hxs2 : ρ2 xs = ofList l := by simp [ρ2, ρ1, upd, Ne.symm hne]
      have hx2 : ρ2 x = z := by simp [ρ2, upd]
      -- the value of A under ρ2 is its value under ρ: A mentions neither x nor xs
      have strip : ∀ w', a.eval M ρ2 (scons w' e) v ep = a.eval M ρ (scons w' e) v ep := by
        intro w'
        simp only [ρ2, ρ1]
        rw [F.eval_updT M _ v x z a _ ep hxa', F.eval_updT M ρ v xs _ a _ ep hxsa']
      have hih : (a.openT 0 (.fv xs)).eval M ρ2 e v ep := by
        rw [open_tm M ρ2 e v ep a _ (by simp [Tm.lc])]
        simp only [Tm.eval, hxs2]
        rw [strip]; exact ihl hl'
      have hG2 : Holds M ρ2 e v ep Γ := holds_updT z hxΓ (holds_updT _ hxsΓ hG)
      have := ihcons M ρ2 e v ep hρ2 (holds_cons hih hG2)
      rw [open_tm M ρ2 e v ep a _ (by simp [Tm.lc])] at this
      simp only [Tm.eval, hxs2, hx2] at this
      rw [strip] at this
      exact this
  | indBool _ _ iht ihf =>
    intro M ρ e v ep hρ hG x hx
    obtain ⟨b, rfl⟩ := hx
    cases b
    · have := ihf M ρ e v ep hρ hG
      rwa [open_tm M ρ e v ep _ .ff (by simp [Tm.lc])] at this
    · have := iht M ρ e v ep hρ hG
      rwa [open_tm M ρ e v ep _ .tt (by simp [Tm.lc])] at this
  | byEq E hE hent =>
    intro M ρ e v ep _ hG
    apply hent M ρ e
    intro p hp
    obtain ⟨τ', h⟩ := hE p hp
    exact hG _ h
  | label _ _ iha ihc =>
    intro M ρ e v ep hρ hG
    exact ihc M ρ e v ep hρ (holds_cons (iha M ρ e v ep hρ hG) hG)
  | spine h s =>
    intro M ρ e v ep hρ hG
    exact spine_sound s hρ hG (hG _ h)
  | @allPR ψ Γ a P hPΓ hPa _ ih =>
    intro M ρ e v ep hρ hG q
    have := ih M ρ e (upd v P q) ep hρ (holds_updP q hPΓ hG)
    rw [F.eval_openP M ρ _ (.pv P) (by simp [F.lcT]) (by simp [F.lcP]) a 0 e ep, ins_zero] at this
    simp only [F.eval, upd, ite_true] at this
    rwa [F.eval_updP M ρ v P q a e _ (by simpa [F.fvsP] using hPa)] at this
  | weGet h i _ ih =>
    intro M ρ e v ep hρ hG
    exact ih M ρ e v ep hρ (holds_cons (inst_sound i (hG _ h)) hG)

/-- If the definitions Γ can all be true, Falsity cannot be proven from them. -/
theorem consistent {ψ : Ctx} {Γ : List F}
    (hsat : ∃ (M : Model) (ρ e : Nat → V) (v ep : Nat → Prop),
      Respects M ψ ρ ∧ Holds M ρ e v ep Γ) :
    ¬ D ψ Γ .bot := by
  intro d
  obtain ⟨M, ρ, e, v, ep, hρ, hG⟩ := hsat
  exact sound d M ρ e v ep hρ hG

end YUP
