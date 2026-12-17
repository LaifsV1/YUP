/-
  YUP formalisation: soundness of the rules.

  Main theorem `sound`: if  ψ;Γ ⊢ A  is derivable, then A is true in every model and every
  assignment of values to the variables of ψ (of the right types) that makes Γ true.
  Corollary `consistent`: if the definitions can all be true, Falsity cannot be proven.
-/
import YUP.Datatypes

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

/-! ## Setting several variables at once (the arguments of a constructor) -/

def updL (ρ : Nat → V) : List Nat → List V → Nat → V
  | x :: xs, w :: ws => upd (updL ρ xs ws) x w
  | _,       _       => ρ

theorem F.eval_updL (M : Model) (ρ : Nat → V) (v : Nat → Prop) (A : F) :
    ∀ (xs : List Nat) (ws : List V) e ep, (∀ x ∈ xs, x ∉ A.fvsT) →
      A.eval M (updL ρ xs ws) e v ep = A.eval M ρ e v ep := by
  intro xs
  induction xs with
  | nil => intro ws e ep _; cases ws <;> rfl
  | cons x xs ih =>
    intro ws e ep h
    cases ws with
    | nil => rfl
    | cons w ws =>
      simp only [updL]
      rw [F.eval_updT M _ v x w A e ep (h x (List.mem_cons_self ..))]
      exact ih ws e ep (fun y hy => h y (List.mem_cons_of_mem _ hy))

theorem holds_updL {M : Model} {ρ e : Nat → V} {v ep : Nat → Prop} {Γ : List F}
    (xs : List Nat) (ws : List V) (hx : ∀ x ∈ xs, x ∉ fvsTL Γ) (hG : Holds M ρ e v ep Γ) :
    Holds M (updL ρ xs ws) e v ep Γ := by
  intro g hg
  rw [F.eval_updL M ρ v g xs ws e ep (fun x h => not_mem_fvsTL (hx x h) hg)]
  exact hG g hg

theorem respects_updL {M : Model} {ψ : Ctx} {ρ : Nat → V} (hρ : Respects M ψ ρ) :
    ∀ (xs : List Nat) (ts : List Ty) (ws : List V), xs.length = ts.length →
      Forall2 (fun t w => M.has t w) ts ws → Respects M (ctxOf xs ts ++ ψ) (updL ρ xs ws) := by
  intro xs
  induction xs with
  | nil => intro ts ws hl hw; cases ts with
    | nil => cases hw; exact hρ
    | cons => simp at hl
  | cons x xs ih =>
    intro ts ws hl hw
    cases hw with
    | nil => simp at hl
    | @cons t w ts ws ht hw' =>
      simp only [List.length_cons, Nat.add_right_cancel_iff] at hl
      exact respects_upd x (ih ts ws hl hw') ht

theorem map_updL (ρ : Nat → V) : ∀ (xs : List Nat) (ws : List V), xs.Nodup → xs.length = ws.length →
    xs.map (updL ρ xs ws) = ws := by
  intro xs
  induction xs with
  | nil => intro ws _ hl; cases ws <;> simp_all
  | cons x xs ih =>
    intro ws hnd hl
    cases ws with
    | nil => simp at hl
    | cons w ws =>
      simp only [List.length_cons, Nat.add_right_cancel_iff] at hl
      have hx : x ∉ xs := (List.nodup_cons.mp hnd).1
      simp only [List.map_cons, updL, upd, ite_true, List.cons.injEq, true_and]
      conv => rhs; rw [← ih ws (List.nodup_cons.mp hnd).2 hl]
      apply List.map_congr_left
      intro y hy
      have : y ≠ x := fun h => hx (h ▸ hy)
      simp [upd, this]

/-- a constructor applied to terms is the constructor value of their values -/
theorem eval_apps (M : Model) (ρ e : Nat → V) (d c : Nat) :
    ∀ (us : List Tm) (t : Tm) (pre : List V), t.eval M ρ e = .con d c pre →
      pre.length + us.length ≤ (M.sig.args d c).length →
      (apps t us).eval M ρ e = .con d c (pre ++ us.map (fun u => u.eval M ρ e)) := by
  intro us
  induction us with
  | nil => intro t pre ht _; simpa [apps] using ht
  | cons u us ih =>
    intro t pre ht hl
    simp only [apps]
    have h1 : (Tm.app t u).eval M ρ e = .con d c (pre ++ [u.eval M ρ e]) := by
      simp only [Tm.eval, ht]
      exact M.app_con d c pre _ (by simp at hl; omega)
    rw [ih _ _ h1 (by simp at hl ⊢; omega)]
    simp

/-- the induction hypotheses hold when the recursive arguments are in S -/
theorem ihs_holds {M : Model} {DS : Nat → List (V → Prop) → V → Prop} {P : List (V → Prop)}
    {S : V → Prop} {a : F} {σ : Nat → V} {e : Nat → V} {v ep : Nat → Prop}
    (hS : ∀ x, S (σ x) → (a.openT 0 (.fv x)).eval M σ e v ep) :
    ∀ {as : List Arg} {ws : List V}, Forall2 (ArgOK M DS P S) as ws →
      ∀ xs : List Nat, xs.map σ = ws → ∀ g ∈ ihs a xs as, g.eval M σ e v ep := by
  intro as ws f
  induction f with
  | nil => intro xs _ g hg; cases xs <;> simp [ihs] at hg
  | @cons arg w as ws r _ ih =>
    intro xs hxs g hg
    cases xs with
    | nil => simp at hxs
    | cons x xs =>
      simp only [List.map_cons, List.cons.injEq] at hxs
      cases arg with
      | self =>
        simp only [ihs, List.mem_cons] at hg
        rcases hg with h | h
        · subst h; apply hS; simp only [ArgOK] at r; rw [hxs.1]; exact r
        · exact ih xs hxs.2 g h
      | ty τ =>
        simp only [ihs] at hg
        exact ih xs hxs.2 g hg

/-! ## Typed terms have values of their type -/

theorem typ_sound {sg : Sig} {M : Model} {ψ : Ctx} {ρ e : Nat → V} {m : Bool} {t : Tm} {τ : Ty}
    (d : Typ sg ψ m t τ) (hM : M.sig = sg) (hwf : sg.WF) (hρ : Respects M ψ ρ) :
    M.has τ (t.eval M ρ e) := by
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
  | con hc => subst hM; exact has_ctorTy M hwf _ hc

theorem typ_lc {sg : Sig} {ψ : Ctx} {m : Bool} {t : Tm} {τ : Ty} (d : Typ sg ψ m t τ) : t.lc 0 := by
  induction d with
  | app _ _ ihf iht => exact ⟨ihf, iht⟩
  | suc _ ih => exact ih
  | cons _ _ iha ihb => exact ⟨iha, ihb⟩
  | pair _ _ iha ihb => exact ⟨iha, ihb⟩
  | infer _ ih => exact ih
  | _ => simp [Tm.lc]

/-! ## Spines and instantiations -/

theorem spine_sound {sg : Sig} {M : Model} {ψ : Ctx} {Γ : List F} {ρ e : Nat → V} {v ep : Nat → Prop}
    {a c : F} (s : Spine sg ψ Γ a c) (hM : M.sig = sg) (hwf : sg.WF) (hρ : Respects M ψ ρ) (hG : Holds M ρ e v ep Γ) :
    a.eval M ρ e v ep → c.eval M ρ e v ep := by
  induction s with
  | id => exact id
  | imp hb _ ih => intro h; exact ih (h (hG _ hb))
  | all ht _ ih =>
    intro h
    apply ih
    rw [open_tm M ρ e v ep _ _ (typ_lc ht)]
    exact h _ (typ_sound (e := e) ht hM hwf hρ)

theorem ev_sound {M : Model} {ρ e : Nat → V} {I : List (Tm × Tm)}
    (hI : ∀ p ∈ I, p.1.eval M ρ e = p.2.eval M ρ e) {t u : Tm} (h : Ev I t u) :
    t.eval M ρ e = u.eval M ρ e := by
  induction h with
  | refl => rfl
  | step hp => exact hI _ hp
  | trans _ _ ih1 ih2 => exact ih1.trans ih2
  | app _ _ ih1 ih2 | cons _ _ ih1 ih2 | pair _ _ ih1 ih2 => simp only [Tm.eval, ih1, ih2]
  | suc _ ih => simp only [Tm.eval, ih]

theorem forall2_mem_right {α β : Type} {R : α → β → Prop} {as : List α} {bs : List β}
    (h : Forall2 R as bs) : ∀ b ∈ bs, ∃ a ∈ as, R a b := by
  induction h with
  | nil => intro b hb; nomatch hb
  | cons hr _ ih =>
    intro b hb
    rcases List.mem_cons.mp hb with rfl | hb
    · exact ⟨_, List.mem_cons_self .., hr⟩
    · obtain ⟨a, ha, hab⟩ := ih b hb
      exact ⟨a, List.mem_cons_of_mem _ ha, hab⟩

theorem inst_sound {M : Model} {ρ e : Nat → V} {v ep : Nat → Prop} {a c : F}
    (i : Inst a c) : a.eval M ρ e v ep → c.eval M ρ e v ep := by
  induction i generalizing ep with
  | id => exact id
  | step B hT hP _ ih =>
    intro h
    apply ih
    rw [F.eval_openP M ρ v B hT hP _ 0 e ep, ins_zero]
    exact h _

/-! ## Constructors are distinct and injective -/

/-- the value of constructor k applied to the values vs -/
def valOf : Key → List V → V
  | .zero,    _      => .n 0
  | .suc,     [v]    => sucV v
  | .nil,     _      => .nil
  | .cons,    [a, b] => .cons a b
  | .tt,      _      => .b true
  | .ff,      _      => .b false
  | .pair,    [a, b] => .pair a b
  | .con d c, vs     => .con d c vs
  | _,        _      => .nil

theorem ctorApp_eval {sg : Sig} {M : Model} (hM : M.sig = sg) (ρ e : Nat → V)
    {τ : Ty} {t : Tm} {k : Key} {ts : List Tm} (h : CtorApp sg τ t k ts) :
    t.eval M ρ e = valOf k (ts.map (fun u => u.eval M ρ e)) := by
  cases h with
  | @con d c _ _ hl =>
    subst hM
    have := eval_apps M ρ e d c ts (.con d c) [] rfl (by rw [List.length_nil, Nat.zero_add, hl]; exact Nat.le_refl _)
    simpa [valOf] using this
  | _ => rfl

theorem sucV_ne_zero (v : V) : sucV v ≠ .n 0 := by
  cases v <;> simp [sucV]

theorem sucV_inj {a b : V} (h : sucV a = sucV b) : a = b := by
  cases a <;> cases b <;> simp_all [sucV]

/-- different constructors of the same type give different values -/
theorem valOf_distinct {sg : Sig} {τ : Ty} {t u : Tm} {k k' : Key} {ts us : List Tm}
    (ht : CtorApp sg τ t k ts) (hu : CtorApp sg τ u k' us) (hk : k ≠ k') (f : Tm → V) :
    valOf k (ts.map f) ≠ valOf k' (us.map f) := by
  cases ht <;> cases hu <;> simp only [List.map_cons, List.map_nil, valOf]
  all_goals first
    | exact (sucV_ne_zero _).symm
    | exact sucV_ne_zero _
    | exact absurd rfl hk
    | (intro h; cases h)
    | (intro h; injection h with h1 h2; exact hk (by rw [h2]))

/-- the same constructor gives the same value only from the same arguments -/
theorem valOf_inj {sg : Sig} {τ : Ty} {t u : Tm} {k : Key} {ts us : List Tm}
    (ht : CtorApp sg τ t k ts) (hu : CtorApp sg τ u k us) (f : Tm → V)
    (h : valOf k (ts.map f) = valOf k (us.map f)) : ts.map f = us.map f := by
  cases ht <;> cases hu <;> simp only [List.map_cons, List.map_nil, valOf] at h ⊢
  all_goals first
    | rfl
    | rw [sucV_inj h]
    | (injection h with h1 h2; rw [h1, h2])
    | exact (V.con.inj h).2.2

theorem mem_zip_map {f : Tm → V} : ∀ {ts us : List Tm} {a b : Tm},
    (a, b) ∈ ts.zip us → ts.map f = us.map f → f a = f b
  | t :: ts, u :: us, a, b, hm, he => by
    simp only [List.map_cons, List.cons.injEq] at he
    simp only [List.zip_cons_cons, List.mem_cons, Prod.mk.injEq] at hm
    rcases hm with ⟨h1, h2⟩ | hm
    · subst h1; subst h2; exact he.1
    · exact mem_zip_map hm he.2
  | [], _, _, _, hm, _ => by simp at hm
  | _ :: _, [], _, _, hm, _ => by simp at hm

theorem eqConj_sound {M : Model} {ρ e : Nat → V} {v ep : Nat → Prop} {ts us : List Tm} {C : F}
    (hC : EqConj ts us C) (he : ts.map (fun u => u.eval M ρ e) = us.map (fun u => u.eval M ρ e)) :
    C.eval M ρ e v ep := by
  induction hC with
  | leaf hm => exact mem_zip_map hm he
  | and _ _ iha ihb => exact ⟨iha, ihb⟩

/-! ## Soundness -/

theorem sound {sg : Sig} (hwf : sg.WF) {ψ : Ctx} {Γ : List F} {a : F} (d : D sg ψ Γ a) :
    ∀ (M : Model), M.sig = sg → ∀ (ρ e : Nat → V) (v ep : Nat → Prop),
      Respects M ψ ρ → Holds M ρ e v ep Γ → a.eval M ρ e v ep := by
  induction d with
  | topR => intros; trivial
  | botL h => intro M hM ρ e v ep _ hG; exact absurd (hG _ h) id
  | andR _ _ iha ihb => intro M hM ρ e v ep hρ hG; exact ⟨iha M hM ρ e v ep hρ hG, ihb M hM ρ e v ep hρ hG⟩
  | andL h _ ih =>
    intro M hM ρ e v ep hρ hG
    obtain ⟨ha, hb⟩ := hG _ h
    exact ih M hM ρ e v ep hρ (holds_cons ha (holds_cons hb hG))
  | orR1 _ ih => intro M hM ρ e v ep hρ hG; exact Or.inl (ih M hM ρ e v ep hρ hG)
  | orR2 _ ih => intro M hM ρ e v ep hρ hG; exact Or.inr (ih M hM ρ e v ep hρ hG)
  | orL h _ _ ih1 ih2 =>
    intro M hM ρ e v ep hρ hG
    rcases hG _ h with ha | hb
    · exact ih1 M hM ρ e v ep hρ (holds_cons ha hG)
    · exact ih2 M hM ρ e v ep hρ (holds_cons hb hG)
  | impR _ ih => intro M hM ρ e v ep hρ hG ha; exact ih M hM ρ e v ep hρ (holds_cons ha hG)
  | impL h _ _ iha ihc =>
    intro M hM ρ e v ep hρ hG
    have hb := (hG _ h) (iha M hM ρ e v ep hρ hG)
    exact ihc M hM ρ e v ep hρ (holds_cons hb hG)
  | byH h => intro M hM ρ e v ep _ hG; exact hG _ h
  | @exR ψ Γ a τ t ht _ ih =>
    intro M hM ρ e v ep hρ hG
    refine ⟨t.eval M ρ e, typ_sound (e := e) ht hM hwf hρ, ?_⟩
    rw [← open_tm M ρ e v ep _ _ (typ_lc ht)]
    exact ih M hM ρ e v ep hρ hG
  | @exL ψ Γ a c τ y h hyΓ hyc _ ih =>
    intro M hM ρ e v ep hρ hG
    obtain ⟨x, hx, ha⟩ := hG _ h
    have hya : y ∉ a.fvsT := by
      have := not_mem_fvsTL hyΓ h; simpa [F.fvsT] using this
    have hc := ih M hM (upd ρ y x) e v ep (respects_upd y hρ hx)
      (holds_cons (by rw [open_fv M ρ e v ep a y x hya]; exact ha) (holds_updT x hyΓ hG))
    rwa [F.eval_updT M ρ v y x c e ep hyc] at hc
  | @allR ψ Γ a τ y hyΓ hya _ ih =>
    intro M hM ρ e v ep hρ hG x hx
    have := ih M hM (upd ρ y x) e v ep (respects_upd y hρ hx) (holds_updT x hyΓ hG)
    rwa [open_fv M ρ e v ep a y x (by simpa [F.fvsT] using hya)] at this
  | allL h ht _ ih =>
    intro M hM ρ e v ep hρ hG
    have ha := (hG _ h) _ (typ_sound (e := e) ht hM hwf hρ)
    rw [← open_tm M ρ e v ep _ _ (typ_lc ht)] at ha
    exact ih M hM ρ e v ep hρ (holds_cons ha hG)
  | @indNat ψ Γ a n hnΓ hna _ _ ih0 ihs =>
    intro M hM ρ e v ep hρ hG x hx
    have hna' : n ∉ a.fvsT := by simpa [F.fvsT] using hna
    obtain ⟨k, rfl⟩ := hx
    induction k with
    | zero =>
      have := ih0 M hM ρ e v ep hρ hG
      rwa [open_tm M ρ e v ep a .zero (by simp [Tm.lc])] at this
    | succ k ihk =>
      have hρ' := respects_upd (τ := .nat) n hρ ⟨k, rfl⟩
      have hih : (a.openT 0 (.fv n)).eval M (upd ρ n (.n k)) e v ep := by
        rw [open_fv M ρ e v ep a n _ hna']; exact ihk
      have := ihs M hM _ e v ep hρ' (holds_cons hih (holds_updT _ hnΓ hG))
      rw [open_tm M _ e v ep a _ (by simp [Tm.lc])] at this
      simp only [Tm.eval, upd, ite_true, sucV] at this
      rwa [F.eval_updT M ρ v n _ a _ ep hna'] at this
  | @indList ψ Γ a τ x xs hxΓ hxa hxsΓ hxsa hne _ _ ihnil ihcons =>
    intro M hM ρ e v ep hρ hG w hw
    have hxa' : x ∉ a.fvsT := by simpa [F.fvsT] using hxa
    have hxsa' : xs ∉ a.fvsT := by simpa [F.fvsT] using hxsa
    obtain ⟨l, rfl, hl⟩ := hw
    induction l with
    | nil =>
      have := ihnil M hM ρ e v ep hρ hG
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
      have := ihcons M hM ρ2 e v ep hρ2 (holds_cons hih hG2)
      rw [open_tm M ρ2 e v ep a _ (by simp [Tm.lc])] at this
      simp only [Tm.eval, hxs2, hx2] at this
      rw [strip] at this
      exact this
  | indBool _ _ iht ihf =>
    intro M hM ρ e v ep hρ hG x hx
    obtain ⟨b, rfl⟩ := hx
    cases b
    · have := ihf M hM ρ e v ep hρ hG
      rwa [open_tm M ρ e v ep _ .ff (by simp [Tm.lc])] at this
    · have := iht M hM ρ e v ep hρ hG
      rwa [open_tm M ρ e v ep _ .tt (by simp [Tm.lc])] at this
  | @indData ψ Γ a d ps xs hlen hnd hfresh _ ih =>
    intro M hM ρ e v ep hρ hG w hw
    subst hM
    let S : V → Prop := fun u => M.has (.data d ps) u ∧ a.eval M ρ (scons u e) v ep
    refine (has_data_elim M hw S ?_).2
    intro c args hc hargs
    -- the arguments have the types of the constructor's arguments
    have hT : Forall2 (fun t w => M.has t w) ((M.sig.args d c).map (Arg.type d ps)) args := by
      have h' : Forall2 (fun a w => M.has (Arg.type d ps a) w) (M.sig.args d c) args := by
        refine forall2_imp (fun arg u ha hu => ?_) hargs
        cases arg with
        | self => exact hu.1
        | ty τ =>
          rw [has_argType M d ps τ (hwf d _ (args_mem hc) τ ha)]; exact hu
      clear hargs
      generalize M.sig.args d c = as at h'
      induction h' with
      | nil => exact .nil
      | cons r _ ihr => exact .cons r ihr
    refine ⟨has_con M hwf ps args hc (by
      refine forall2_imp (fun arg u ha hu => ?_) hargs
      cases arg with
      | self => exact hu.1
      | ty τ => rw [has_argType M d ps τ (hwf d _ (args_mem hc) τ ha)]; exact hu), ?_⟩
    have hlenA : (xs c).length = args.length := by
      rw [hlen c hc]; exact forall2_length hargs
    have hfa : ∀ x ∈ xs c, x ∉ a.fvsT := fun x hx => by
      have := (hfresh c hc x hx).2; simpa [F.fvsT] using this
    let ρ' := updL ρ (xs c) args
    have hmap : (xs c).map ρ' = args := map_updL ρ (xs c) args (hnd c hc) hlenA
    have strip : ∀ u, a.eval M ρ' (scons u e) v ep = a.eval M ρ (scons u e) v ep :=
      fun u => F.eval_updL M ρ v a (xs c) args _ ep hfa
    have hρ' : Respects M (ctxOf (xs c) ((M.sig.args d c).map (Arg.type d ps)) ++ ψ) ρ' :=
      respects_updL hρ (xs c) _ args (by simp [hlen c hc]) hT
    have hG' : Holds M ρ' e v ep (ihs a (xs c) (M.sig.args d c) ++ Γ) := by
      intro g hg
      rcases List.mem_append.mp hg with hg | hg
      · refine ihs_holds (S := S) (fun x hx => ?_) hargs (xs c) hmap g hg
        rw [open_tm M ρ' e v ep a _ (by simp [Tm.lc]), strip]
        exact hx.2
      · exact holds_updL (xs c) args (fun x hx => (hfresh c hc x hx).1) hG g hg
    have := ih c hc M rfl ρ' e v ep hρ' hG'
    rw [open_tm M ρ' e v ep a _ (by
      have : ∀ (us : List Tm) (t : Tm), t.lc 0 → (∀ u ∈ us, u.lc 0) → (apps t us).lc 0 := by
        intro us; induction us with
        | nil => intro t ht _; exact ht
        | cons u us ihu => intro t ht hu; exact ihu _ ⟨ht, hu u (List.mem_cons_self ..)⟩
                             (fun u' h => hu u' (List.mem_cons_of_mem _ h))
      exact this _ _ (by simp [Tm.lc]) (by simp [Tm.lc])), strip] at this
    rw [eval_apps M ρ' e d c _ (.con d c) [] rfl (by simp [hlenA, forall2_length hargs])] at this
    simpa [List.map_map, Function.comp_def, Tm.eval, hmap] using this
  | byEq E hE hent =>
    intro M hM ρ e v ep _ hG
    apply hent M ρ e
    intro p hp
    obtain ⟨τ', h⟩ := hE p hp
    exact hG _ h
  | byEval I E E' hI hE hE' ht hu hent =>
    intro M hM ρ e v ep hρ hG
    have hIv : ∀ p ∈ I, p.1.eval M ρ e = p.2.eval M ρ e := by
      intro p hp
      obtain ⟨a, ha, τ', s⟩ := hI p hp
      exact spine_sound s hM hwf hρ hG (hG _ ha)
    show _ = _
    rw [ev_sound hIv ht, ev_sound hIv hu]
    apply hent M ρ e
    intro q hq
    obtain ⟨p, hp, h1, h2⟩ := forall2_mem_right hE' q hq
    obtain ⟨τ', h⟩ := hE p hp
    rw [← ev_sound hIv h1, ← ev_sound hIv h2]
    exact hG _ h
  | label _ _ iha ihc =>
    intro M hM ρ e v ep hρ hG
    exact ihc M hM ρ e v ep hρ (holds_cons (iha M hM ρ e v ep hρ hG) hG)
  | spine h s =>
    intro M hM ρ e v ep hρ hG
    exact spine_sound s hM hwf hρ hG (hG _ h)
  | @allPR ψ Γ a P hPΓ hPa _ ih =>
    intro M hM ρ e v ep hρ hG q
    have := ih M hM ρ e (upd v P q) ep hρ (holds_updP q hPΓ hG)
    rw [F.eval_openP M ρ _ (.pv P) (by simp [F.lcT]) (by simp [F.lcP]) a 0 e ep, ins_zero] at this
    simp only [F.eval, upd, ite_true] at this
    rwa [F.eval_updP M ρ v P q a e _ (by simpa [F.fvsP] using hPa)] at this
  | weGet h i _ ih =>
    intro M hM ρ e v ep hρ hG
    exact ih M hM ρ e v ep hρ (holds_cons (inst_sound i (hG _ h)) hG)
  | distinct ht hu hk _ _ =>
    intro M hM ρ e v ep _ _ heq
    simp only [F.eval] at heq
    rw [ctorApp_eval hM ρ e ht, ctorApp_eval hM ρ e hu] at heq
    exact valOf_distinct ht hu hk _ heq
  | inject ht hu _ _ hC =>
    intro M hM ρ e v ep _ _ heq
    simp only [F.eval] at heq
    rw [ctorApp_eval hM ρ e ht, ctorApp_eval hM ρ e hu] at heq
    exact eqConj_sound hC (valOf_inj ht hu _ heq)

/-- If the definitions Γ can all be true, Falsity cannot be proven from them. -/
theorem consistent {sg : Sig} (hwf : sg.WF) {ψ : Ctx} {Γ : List F}
    (hsat : ∃ (M : Model) (ρ e : Nat → V) (v ep : Nat → Prop),
      M.sig = sg ∧ Respects M ψ ρ ∧ Holds M ρ e v ep Γ) :
    ¬ D sg ψ Γ .bot := by
  intro d
  obtain ⟨M, ρ, e, v, ep, hM, hρ, hG⟩ := hsat
  exact sound hwf d M hM ρ e v ep hρ hG

end YUP
