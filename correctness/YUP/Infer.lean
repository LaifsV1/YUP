/-
  YUP formalisation: finding types (notes, Section 17.7).

  Terms are written without types. The rules here find them: ?α is an unknown (`UT.uk`), θ the solutions found so
  far (`Sol`), and each rule passes θ on. The rules have the names of the notes.
  - `Uni.sound`: a solution of θ' solves θ, and makes the two types equal.
  - `Uni.wf`, `solve_sat`: there is a solution, whatever types are given to the unknowns that are left.
  - `found_types`, `found_prop`: what the rules accept is typed by the rules of Section 17.2 (`Tp`, `Prp`), and
    `found_same`: it is the term that was written.
  - `aeq_sound`: propositions that are equal when their types are compared with ≐ are equal.
  - `entry_fill`, `cites_hyp`, `annotated_hyp`: every instance that is found, or written in an annotation, is one
    that (entry) allows. `open_entry`: also when an entry ∃x . A is opened.
  That the rules find types whenever there are some, and that they stop, is not proven.

  Where this is written differently from the notes: "?α new" is a counter (`St.next`); zero, suc, true and false are
  constructors of types without parameters, so (zero), (suc) and (bool) are `Inf.con`, and (nil), (cons) and (pair)
  are (constructor); θ has the newest solution first.
-/
import YUP.Typing
namespace YUP.Ext

/-! ## Types with unknowns, and solutions -/

inductive UT where
  | uk (n : Nat)                 -- ?α
  | tv (i : Nat)
  | abs (i : Nat)
  | arrow (a b : UT)
  | data (d : Nat) (p : UT)
  | tnil
  | tcons (p ps : UT)
  deriving DecidableEq

/-- the type with the types s for its unknowns -/
def UT.fill (s : Nat → Ty) : UT → Ty
  | .uk n => s n
  | .tv i => .tv i
  | .abs i => .abs i
  | .arrow a b => .arrow (a.fill s) (b.fill s)
  | .data d p => .data d (p.fill s)
  | .tnil => .tnil
  | .tcons p q => .tcons (p.fill s) (q.fill s)

/-- α ∈ U(τ) -/
def UT.U (α : Nat) : UT → Prop
  | .uk n => n = α
  | .arrow a b | .tcons a b => a.U α ∨ b.U α
  | .data _ p => p.U α
  | _ => False

/-- [?α ↦ σ] τ -/
def UT.set : UT → Nat → UT → UT
  | .uk n, α, σ => if n = α then σ else .uk n
  | .arrow a b, α, σ => .arrow (a.set α σ) (b.set α σ)
  | .data d p, α, σ => .data d (p.set α σ)
  | .tcons a b, α, σ => .tcons (a.set α σ) (b.set α σ)
  | τ, _, _ => τ

/-- a type without unknowns -/
def up : Ty → UT
  | .tv i => .tv i
  | .abs i => .abs i
  | .arrow a b => .arrow (up a) (up b)
  | .data d p => .data d (up p)
  | .tnil => .tnil
  | .tcons p q => .tcons (up p) (up q)

/-- [ā ↦ f] τ -/
def Ty.at (f : Nat → UT) : Ty → UT
  | .tv i => f i
  | .abs i => .abs i
  | .arrow a b => .arrow (a.at f) (b.at f)
  | .data d p => .data d (p.at f)
  | .tnil => .tnil
  | .tcons p q => .tcons (p.at f) (q.at f)

/-- θ, the newest solution first -/
abbrev Sol := List (Nat × UT)

/-- θ(τ) -/
def Sol.app : Sol → UT → UT
  | [], τ => τ
  | (α, σ) :: θ, τ => (Sol.app θ τ).set α σ

/-- s is a solution of θ -/
def Sat (s : Nat → Ty) (θ : Sol) : Prop := ∀ p ∈ θ, s p.1 = p.2.fill s

def Sol.dom (θ : Sol) (α : Nat) : Prop := ∃ σ, (α, σ) ∈ θ

theorem fill_up (s) : ∀ τ : Ty, (up τ).fill s = τ
  | .tv _ | .abs _ | .tnil => rfl
  | .arrow a b | .tcons a b => by simp only [up, UT.fill, fill_up s a, fill_up s b]
  | .data d p => by simp only [up, UT.fill, fill_up s p]

theorem fill_at (s f) : ∀ τ : Ty, (τ.at f).fill s = τ.subst (fun i => (f i).fill s)
  | .tv _ | .abs _ | .tnil => rfl
  | .arrow a b | .tcons a b => by simp only [Ty.at, UT.fill, Ty.subst, fill_at s f a, fill_at s f b]
  | .data d p => by simp only [Ty.at, UT.fill, Ty.subst, fill_at s f p]

theorem fill_set {s : Nat → Ty} {α σ} (h : s α = σ.fill s) : ∀ τ : UT, (τ.set α σ).fill s = τ.fill s
  | .uk n => by by_cases e : n = α <;> simp [UT.set, e, UT.fill, h]
  | .tv _ | .abs _ | .tnil => rfl
  | .arrow a b | .tcons a b => by simp only [UT.set, UT.fill, fill_set h a, fill_set h b]
  | .data d p => by simp only [UT.set, UT.fill, fill_set h p]

/-- a solution of θ does not see whether θ has been applied -/
theorem fill_app {s : Nat → Ty} : ∀ {θ : Sol}, Sat s θ → ∀ τ, (θ.app τ).fill s = τ.fill s
  | [], _, _ => rfl
  | (α, σ) :: θ, h, τ => by
    rw [Sol.app, fill_set (h (α, σ) (.head _)), fill_app (fun p hp => h p (.tail _ hp))]

theorem U_set {α β σ} : ∀ {τ : UT}, (τ.set α σ).U β → (τ.U β ∧ β ≠ α) ∨ σ.U β
  | .uk n, h => by
    by_cases e : n = α
    · simp [UT.set, e] at h; exact .inr h
    · simp [UT.set, e, UT.U] at h; subst h; exact .inl ⟨rfl, e⟩
  | .arrow a b, h | .tcons a b, h => by
    rcases h with h | h
    · exact (U_set h).imp (fun h => ⟨.inl h.1, h.2⟩) id
    · exact (U_set h).imp (fun h => ⟨.inr h.1, h.2⟩) id
  | .data _ p, h => U_set (τ := p) h
  | .tv _, h | .abs _, h | .tnil, h => h.elim

/-! ## Unification -/

/-- the types of (same) -/
def UT.atom : UT → Prop
  | .uk _ | .tv _ | .abs _ | .tnil => True
  | _ => False

/-- θ ⊢ τ ≐ τ' ⊣ θ' . The rules look at θ(τ) and θ(τ') -/
inductive Uni : Sol → UT → UT → Sol → Prop where
  | same {θ τ τ'} : θ.app τ = θ.app τ' → (θ.app τ).atom → Uni θ τ τ' θ
  | solveL {θ : Sol} {τ τ' α} : θ.app τ = .uk α → ¬ (θ.app τ').U α → Uni θ τ τ' ((α, θ.app τ') :: θ)
  | solveR {θ : Sol} {τ τ' α} : θ.app τ' = .uk α → ¬ (θ.app τ).U α → Uni θ τ τ' ((α, θ.app τ) :: θ)
  | arrow {θ θ₁ θ₂ : Sol} {τ τ' a b a' b'} : θ.app τ = .arrow a b → θ.app τ' = .arrow a' b' →
      Uni θ a a' θ₁ → Uni θ₁ b b' θ₂ → Uni θ τ τ' θ₂
  /-- (T , list), and × ; p and p' are the lists of parameters -/
  | data {θ θ' : Sol} {τ τ' d p p'} : θ.app τ = .data d p → θ.app τ' = .data d p' → Uni θ p p' θ' → Uni θ τ τ' θ'
  | cons {θ θ₁ θ₂ : Sol} {τ τ' a b a' b'} : θ.app τ = .tcons a b → θ.app τ' = .tcons a' b' →
      Uni θ a a' θ₁ → Uni θ₁ b b' θ₂ → Uni θ τ τ' θ₂

/-- **Unification makes the types equal**, and keeps the solutions found before -/
theorem Uni.sound {θ τ τ' θ'} (h : Uni θ τ τ' θ') : ∀ {s}, Sat s θ' → Sat s θ ∧ τ.fill s = τ'.fill s := by
  induction h with
  | same e _ =>
    intro s hs; have e := congrArg (UT.fill s) e; rw [fill_app hs, fill_app hs] at e; exact ⟨hs, e⟩
  | @solveL θ τ τ' α e _ =>
    intro s hs
    have h0 : Sat s θ := fun p hp => hs p (.tail _ hp)
    refine ⟨h0, ?_⟩
    rw [← fill_app h0 τ, ← fill_app h0 τ', e]; exact hs _ (.head _)
  | @solveR θ τ τ' α e _ =>
    intro s hs
    have h0 : Sat s θ := fun p hp => hs p (.tail _ hp)
    refine ⟨h0, ?_⟩
    rw [← fill_app h0 τ, ← fill_app h0 τ', e]; exact (hs _ (.head _)).symm
  | arrow e e' _ _ ih1 ih2 | cons e e' _ _ ih1 ih2 =>
    intro s hs
    obtain ⟨h1, e2⟩ := ih2 hs; obtain ⟨h0, e1⟩ := ih1 h1
    have e := congrArg (UT.fill s) e; have e' := congrArg (UT.fill s) e'
    rw [fill_app h0] at e e'
    exact ⟨h0, by rw [e, e']; simp only [UT.fill, e1, e2]⟩
  | data e e' _ ih =>
    intro s hs
    obtain ⟨h0, e1⟩ := ih hs
    have e := congrArg (UT.fill s) e; have e' := congrArg (UT.fill s) e'
    rw [fill_app h0] at e e'
    exact ⟨h0, by rw [e, e']; simp only [UT.fill, e1]⟩

/-- no solution mentions an unknown solved before it, or itself -/
inductive SolOK : Sol → Prop where
  | nil : SolOK []
  | cons {θ : Sol} {α σ} : SolOK θ → ¬ θ.dom α → ¬ σ.U α → (∀ β, σ.U β → ¬ θ.dom β) → SolOK ((α, σ) :: θ)

/-- θ(τ) has no unknown that is solved -/
theorem app_clean {θ : Sol} (h : SolOK θ) : ∀ τ β, (θ.app τ).U β → ¬ θ.dom β := by
  induction h with
  | nil => rintro _ _ _ ⟨_, h⟩; simp at h
  | @cons θ α σ _ _ h1 h2 ih =>
    rintro τ β hb ⟨ρ, hm⟩
    have hm : β = α ∨ θ.dom β := by
      rcases List.mem_cons.mp hm with e | hm
      · exact .inl (by cases e; rfl)
      · exact .inr ⟨ρ, hm⟩
    rcases U_set hb with ⟨h, hne⟩ | h
    · exact hm.elim hne (ih τ β h)
    · exact hm.elim (fun e => h1 (e ▸ h)) (h2 β h)

theorem Uni.wf {θ τ τ' θ'} (h : Uni θ τ τ' θ') : SolOK θ → SolOK θ' := by
  induction h with
  | same => exact id
  | @solveL θ τ τ' α e h =>
    intro H; exact .cons H (app_clean H τ α (by rw [e]; rfl)) h (app_clean H τ')
  | @solveR θ τ τ' α e h =>
    intro H; exact .cons H (app_clean H τ' α (by rw [e]; rfl)) h (app_clean H τ)
  | arrow _ _ _ _ ih1 ih2 | cons _ _ _ _ ih1 ih2 => exact fun H => ih2 (ih1 H)
  | data _ _ _ ih => exact ih

/-- the solution of θ that gives the types b to the unknowns that are left -/
def solve : Sol → (Nat → Ty) → Nat → Ty
  | [], b => b
  | (α, σ) :: θ, b => solve θ (fun n => if n = α then σ.fill b else b n)

theorem solve_other : ∀ {θ : Sol} {b β}, ¬ θ.dom β → solve θ b β = b β
  | [], _, _, _ => rfl
  | (α, σ) :: θ, b, β, h => by
    have h1 : β ≠ α := fun e => h ⟨σ, by rw [e]; exact .head _⟩
    rw [solve, solve_other (fun ⟨ρ, hm⟩ => h ⟨ρ, .tail _ hm⟩)]; simp [h1]

theorem fill_congr {s s' : Nat → Ty} : ∀ {τ : UT}, (∀ β, τ.U β → s β = s' β) → τ.fill s = τ.fill s'
  | .uk n, h => h n rfl
  | .tv _, _ | .abs _, _ | .tnil, _ => rfl
  | .arrow a b, h | .tcons a b, h => by
    simp only [UT.fill]; rw [fill_congr fun β hb => h β (.inl hb), fill_congr fun β hb => h β (.inr hb)]
  | .data _ p, h => by simp only [UT.fill]; rw [fill_congr (τ := p) h]

/-- **There is a solution**, for any types b of the unknowns that are left (close) -/
theorem solve_sat {θ : Sol} (h : SolOK θ) : ∀ b, Sat (solve θ b) θ := by
  induction h with
  | nil => intro _ _ h; simp at h
  | @cons θ α σ _ h0 h1 h2 ih =>
    intro b p hp
    rcases List.mem_cons.mp hp with rfl | hp
    · simp only [solve]
      rw [solve_other h0]; simp only [ite_true]
      refine fill_congr fun β hb => ?_
      rw [solve_other (h2 β hb)]
      have : β ≠ α := fun e => h1 (e ▸ hb)
      simp [this]
    · exact ih _ p hp

/-! ## Terms -/

/-- a term as it is written -/
inductive Raw where
  | bv (i : Nat)
  | nm (x : Nat)
  | con (c : Ctor)
  | app (a b : Raw)

/-- a term with the types that were found -/
inductive ETm where
  | bv (i : Nat)
  | cn (x : Nat) (τ : UT)
  | con (c : Ctor) (τ : UT)
  | app (a b : ETm)

def ETm.fill (s : Nat → Ty) : ETm → Tm
  | .bv i => .bv i
  | .cn x τ => .cn x (τ.fill s)
  | .con c τ => .con c (τ.fill s)
  | .app a b => .app (a.fill s) (b.fill s)

/-- a term without its types -/
def Tm.raw : Tm → Raw
  | .bv i => .bv i
  | .cn x _ => .nm x
  | .con c _ => .con c
  | .app a b => .app a.raw b.raw

def rapps (h : Raw) (as : List Raw) : Raw := as.foldl .app h
def eapps (h : ETm) (as : List ETm) : ETm := as.foldl .app h
def uarrows : List UT → UT → UT
  | [], r => r
  | t :: ts, r => .arrow t (uarrows ts r)

/-- k new unknowns, from n -/
def news (n : Nat) : Nat → UT
  | 0 => .tnil
  | k + 1 => .tcons (.uk n) (news (n + 1) k)

/-- the type of an argument, [ā ↦ ?ᾱ] τᵢ, for the unknowns from n -/
def argU (d n k : Nat) : Arg → UT
  | .self => .data d (news n k)
  | .ty τ => τ.at fun i => if i < k then .uk (n + i) else .tnil

/-- more than any type parameter in the type -/
def Ty.top : Ty → Nat
  | .tv i => i + 1
  | .arrow a b | .tcons a b => a.top + b.top
  | .data _ p => p.top
  | _ => 0

/-- θ, and the next new unknown -/
structure St where
  θ : Sol
  next : Nat

section
variable (S : File) (ψ : List (Nat × Ty)) (Δ : List Ty)

mutual
/-- ψ ; θ ⊢ t ⇒ τ ⊣ θ' , where e is t with the types that are found -/
inductive Inf : St → Raw → ETm → UT → St → Prop where
  | bv {st i τ} : Δ[i]? = some τ → Inf st (.bv i) (.bv i) (up τ) st
  | var {st x τ} : (x, τ) ∈ ψ → Inf st (.nm x) (.cn x (up τ)) (up τ) st
  | instance {st x τ} : S.sig x = some τ →
      Inf st (.nm x) (.cn x (τ.at fun i => .uk (st.next + i))) (τ.at fun i => .uk (st.next + i)) ⟨st.θ, st.next + τ.top⟩
  | app {st st₁ st₃ t u e f τ θ₂} : Inf st t e τ st₁ →
      Uni st₁.θ τ (.arrow (.uk st₁.next) (.uk (st₁.next + 1))) θ₂ →
      Chk ⟨θ₂, st₁.next + 2⟩ u f (.uk st₁.next) st₃ → Inf st (.app t u) (.app e f) (.uk (st₁.next + 1)) st₃
  /-- (zero), (suc), (bool) -/
  | con {st st' c ts es} : c.2 < (S.dt c.1).ctors.length → (S.dt c.1).params = 0 →
      ChkL st ts (((S.dt c.1).args c.2).map (argU c.1 st.next 0)) es st' →
      Inf st (rapps (.con c) ts)
        (eapps (.con c (uarrows (((S.dt c.1).args c.2).map (argU c.1 st.next 0)) (.data c.1 .tnil))) es) (.data c.1 .tnil) st'
/-- ψ ; θ ⊢ t ⇐ τ ⊣ θ' -/
inductive Chk : St → Raw → ETm → UT → St → Prop where
  | infer {st st₁ t e τ τ' θ₂} : Inf st t e τ' st₁ → Uni st₁.θ τ' τ θ₂ → Chk st t e τ ⟨θ₂, st₁.next⟩
  /-- (constructor), (nil), (cons), (pair): the first m arguments are given -/
  | constructor {st st' c ts es τ θ₀} (m : Nat) : c.2 < (S.dt c.1).ctors.length → m ≤ ar S.dt c →
      Uni st.θ (uarrows ((((S.dt c.1).args c.2).map (argU c.1 st.next (S.dt c.1).params)).drop m)
        (.data c.1 (news st.next (S.dt c.1).params))) τ θ₀ →
      ChkL ⟨θ₀, st.next + (S.dt c.1).params⟩ ts
        ((((S.dt c.1).args c.2).map (argU c.1 st.next (S.dt c.1).params)).take m) es st' →
      Chk st (rapps (.con c) ts)
        (eapps (.con c (uarrows (((S.dt c.1).args c.2).map (argU c.1 st.next (S.dt c.1).params))
          (.data c.1 (news st.next (S.dt c.1).params)))) es) τ st'
/-- ψ ; θᵢ₋₁ ⊢ tᵢ ⇐ τᵢ ⊣ θᵢ -/
inductive ChkL : St → List Raw → List UT → List ETm → St → Prop where
  | nil {st} : ChkL st [] [] [] st
  | cons {st st₁ st₂ t ts τ τs e es} : Chk st t e τ st₁ → ChkL st₁ ts τs es st₂ → ChkL st (t :: ts) (τ :: τs) (e :: es) st₂
end
end

/-! ## What is accepted is typed -/

variable {S : File} {ψ : List (Nat × Ty)} {Δ : List Ty}

inductive TpL (S : File) (ψ : List (Nat × Ty)) (Δ : List Ty) : List Tm → List Ty → Prop where
  | nil : TpL S ψ Δ [] []
  | cons {t τ ts τs} : Tp S ψ Δ t τ → TpL S ψ Δ ts τs → TpL S ψ Δ (t :: ts) (τ :: τs)

theorem tp_apps : ∀ {ts τs ρ} {h : Tm}, Tp S ψ Δ h (arrows τs ρ) → TpL S ψ Δ ts τs → Tp S ψ Δ (apps h ts) ρ
  | [], _, _, _, h, .nil => h
  | t :: _, _ :: _, _, f, h, .cons ht hs => tp_apps (h := .app f t) (.app (by simpa only [arrows] using h) ht) hs

theorem fill_eapps (s) : ∀ (es : List ETm) (h : ETm), (eapps h es).fill s = apps (h.fill s) (es.map (ETm.fill s))
  | [], _ => rfl
  | e :: es, h => fill_eapps s es (.app h e)

theorem fill_uarrows (s) : ∀ ts r, (uarrows ts r).fill s = arrows (ts.map (UT.fill s)) (r.fill s)
  | [], _ => rfl
  | t :: ts, r => by simp only [uarrows, UT.fill, arrows, List.map, fill_uarrows s ts r]

theorem news_len (s) : ∀ k n, ((news n k).fill s).len k
  | 0, _ => trivial
  | k + 1, n => news_len s k (n + 1)

theorem news_nth (s) : ∀ k n i, ((news n k).fill s).nth i = if i < k then s (n + i) else .tnil
  | 0, _, i => by cases i <;> rfl
  | k + 1, n, 0 => by simp [news, UT.fill, Ty.nth]
  | k + 1, n, i + 1 => by
    simp only [news, UT.fill, Ty.nth, news_nth s k (n + 1) i, Nat.add_lt_add_iff_right]
    rw [show n + 1 + i = n + (i + 1) by omega]

theorem fill_argU (s d n k) (a : Arg) : (argU d n k a).fill s = argTy d ((news n k).fill s) a := by
  cases a with
  | self => rfl
  | ty τ =>
    simp only [argU, argTy, fill_at]
    congr 1; funext i; rw [news_nth]; split <;> rfl

theorem fill_args (s) (c : Ctor) (n k) :
    (((S.dt c.1).args c.2).map (argU c.1 n k)).map (UT.fill s) = cargs S.dt c.1 c.2 ((news n k).fill s) := by
  rw [List.map_map]; exact List.map_congr_left fun a _ => fill_argU s c.1 n k a

theorem arrows_split (ts : List Ty) (m : Nat) (ρ : Ty) : arrows ts ρ = arrows (ts.take m) (arrows (ts.drop m) ρ) := by
  rw [← arrows_append, List.take_append_drop]

mutual
theorem Inf.sound : ∀ {st r e τ st'}, Inf S ψ Δ st r e τ st' → ∀ {s}, Sat s st'.θ →
    Sat s st.θ ∧ Tp S ψ Δ (e.fill s) (τ.fill s)
  | _, _, _, _, _, .bv h, s, hs => ⟨hs, by rw [fill_up]; exact .bv h⟩
  | _, _, _, _, _, .var h, s, hs => ⟨hs, by simp only [ETm.fill, fill_up]; exact .var h⟩
  | _, _, _, _, _, .instance h, s, hs => ⟨hs, by simp only [ETm.fill, fill_at]; exact .inst _ h⟩
  | _, _, _, _, _, .app h1 hu h2, s, hs => by
    obtain ⟨a2, t2⟩ := h2.sound hs
    obtain ⟨a1, e⟩ := hu.sound a2
    obtain ⟨a0, t1⟩ := h1.sound a1
    rw [e] at t1
    exact ⟨a0, .app t1 t2⟩
  | st, _, _, _, _, .con (c := c) hc hp hl, s, hs => by
    obtain ⟨a0, hl⟩ := hl.sound hs
    refine ⟨a0, ?_⟩
    rw [fill_eapps]
    refine tp_apps (τs := (((S.dt c.1).args c.2).map (argU c.1 st.next 0)).map (UT.fill s)) ?_ hl
    simp only [ETm.fill]; rw [fill_uarrows, fill_args]; refine .con ?_
    exact ⟨hc, _, by rw [hp]; exact news_len s 0 st.next, rfl⟩
theorem Chk.sound : ∀ {st r e τ st'}, Chk S ψ Δ st r e τ st' → ∀ {s}, Sat s st'.θ →
    Sat s st.θ ∧ Tp S ψ Δ (e.fill s) (τ.fill s)
  | _, _, _, _, _, .infer h hu, s, hs => by
    obtain ⟨a1, e⟩ := hu.sound hs
    obtain ⟨a0, t⟩ := h.sound a1
    exact ⟨a0, e ▸ t⟩
  | st, _, _, _, _, .constructor (c := c) (τ := τ) m hc _ hu hl, s, hs => by
    obtain ⟨a1, hl⟩ := hl.sound hs
    obtain ⟨a0, e⟩ := hu.sound a1
    refine ⟨a0, ?_⟩
    rw [fill_eapps, ← e, fill_uarrows, List.map_drop]
    refine tp_apps (τs := ((((S.dt c.1).args c.2).map (argU c.1 st.next (S.dt c.1).params)).map (UT.fill s)).take m) ?_
      (by rw [← List.map_take]; exact hl)
    rw [← arrows_split]
    simp only [ETm.fill]; rw [fill_uarrows, fill_args]; refine .con ?_
    exact ⟨hc, _, news_len s _ _, rfl⟩
theorem ChkL.sound : ∀ {st rs τs es st'}, ChkL S ψ Δ st rs τs es st' → ∀ {s}, Sat s st'.θ →
    Sat s st.θ ∧ TpL S ψ Δ (es.map (ETm.fill s)) (τs.map (UT.fill s))
  | _, _, _, _, _, .nil, s, hs => ⟨hs, .nil⟩
  | _, _, _, _, _, .cons h hl, s, hs => by
    obtain ⟨a1, l⟩ := hl.sound hs
    obtain ⟨a0, t⟩ := h.sound a1
    exact ⟨a0, .cons t l⟩
end

mutual
theorem Inf.wf : ∀ {st r e τ st'}, Inf S ψ Δ st r e τ st' → SolOK st.θ → SolOK st'.θ
  | _, _, _, _, _, .bv _, H | _, _, _, _, _, .var _, H | _, _, _, _, _, .instance _, H => H
  | _, _, _, _, _, .app h1 hu h2, H => h2.wf (hu.wf (h1.wf H))
  | _, _, _, _, _, .con _ _ hl, H => hl.wf H
theorem Chk.wf : ∀ {st r e τ st'}, Chk S ψ Δ st r e τ st' → SolOK st.θ → SolOK st'.θ
  | _, _, _, _, _, .infer h hu, H => hu.wf (h.wf H)
  | _, _, _, _, _, .constructor _ _ _ hu hl, H => hl.wf (hu.wf H)
theorem ChkL.wf : ∀ {st rs τs es st'}, ChkL S ψ Δ st rs τs es st' → SolOK st.θ → SolOK st'.θ
  | _, _, _, _, _, .nil, H => H
  | _, _, _, _, _, .cons h hl, H => hl.wf (h.wf H)
end

theorem raw_apps : ∀ (as : List Tm) (h : Tm), (apps h as).raw = rapps h.raw (as.map Tm.raw)
  | [], _ => rfl
  | a :: as, h => raw_apps as (.app h a)

mutual
theorem Inf.same (s) : ∀ {st r e τ st'}, Inf S ψ Δ st r e τ st' → (e.fill s).raw = r
  | _, _, _, _, _, .bv _ | _, _, _, _, _, .var _ | _, _, _, _, _, .instance _ => rfl
  | _, _, _, _, _, .app h1 _ h2 => by simp only [ETm.fill, Tm.raw, h1.same s, h2.same s]
  | _, _, _, _, _, .con _ _ hl => by rw [fill_eapps, raw_apps, List.map_map]; exact congrArg _ (hl.same s)
theorem Chk.same (s) : ∀ {st r e τ st'}, Chk S ψ Δ st r e τ st' → (e.fill s).raw = r
  | _, _, _, _, _, .infer h _ => h.same s
  | _, _, _, _, _, .constructor _ _ _ _ hl => by rw [fill_eapps, raw_apps, List.map_map]; exact congrArg _ (hl.same s)
theorem ChkL.same (s) : ∀ {st rs τs es st'}, ChkL S ψ Δ st rs τs es st' → es.map (Tm.raw ∘ ETm.fill s) = rs
  | _, _, _, _, _, .nil => rfl
  | _, _, _, _, _, .cons h hl => by simp only [List.map, Function.comp, h.same s]; exact congrArg _ (hl.same s)
end

/-- **The types that are found are right.** If t ⇐ τ is accepted, then with any types b for the unknowns that are
    left, t with the types that were found has the type τ. -/
theorem found_types {r e τ st'} (h : Chk S ψ Δ ⟨[], 0⟩ r e (up τ) st') (b : Nat → Ty) :
    Tp S ψ Δ (e.fill (solve st'.θ b)) τ := by
  have := (h.sound (solve_sat (h.wf .nil) b)).2
  rwa [fill_up] at this

/-- and it is the term that was written -/
theorem found_same {st r e τ st'} (h : Chk S ψ Δ st r e τ st') (s : Nat → Ty) : (e.fill s).raw = r := h.same s

/-! ## Propositions -/

/-- a proposition as it is written -/
inductive RF where
  | top | bot
  | and (a b : RF) | or (a b : RF) | imp (a b : RF)
  | eq (t u : Raw) (τ : Ty)
  | all (τ : Ty) (a : RF) | ex (τ : Ty) (a : RF)
  | pv (P : Nat) | pb (i : Nat) | allP (a : RF)
  | tp (t : Raw)

/-- a proposition with the types that were found -/
inductive EF where
  | top | bot
  | and (a b : EF) | or (a b : EF) | imp (a b : EF)
  | eq (t u : ETm) (τ : UT)
  | all (τ : UT) (a : EF) | ex (τ : UT) (a : EF)
  | pv (P : Nat) | pb (i : Nat) | allP (a : EF)
  | tp (t : ETm)

def EF.fill (s : Nat → Ty) : EF → F
  | .top => .top
  | .bot => .bot
  | .and a b => .and (a.fill s) (b.fill s)
  | .or a b => .or (a.fill s) (b.fill s)
  | .imp a b => .imp (a.fill s) (b.fill s)
  | .eq t u τ => .eq (t.fill s) (u.fill s) (τ.fill s)
  | .all τ a => .all (τ.fill s) (a.fill s)
  | .ex τ a => .ex (τ.fill s) (a.fill s)
  | .pv P => .pv P
  | .pb i => .pb i
  | .allP a => .allP (a.fill s)
  | .tp t => .tp (t.fill s)

/-- ψ ; θ ⊢ A prop ⊣ θ' : the rules of Section 3.4, with θ passed from left to right -/
inductive ChkP (S : File) (ψ : List (Nat × Ty)) (φ : List Nat) : List Ty → Nat → St → RF → EF → St → Prop where
  | top {Δ m st} : ChkP S ψ φ Δ m st .top .top st
  | bot {Δ m st} : ChkP S ψ φ Δ m st .bot .bot st
  | and {Δ m st st₁ st₂ a b a' b'} : ChkP S ψ φ Δ m st a a' st₁ → ChkP S ψ φ Δ m st₁ b b' st₂ → ChkP S ψ φ Δ m st (.and a b) (.and a' b') st₂
  | or {Δ m st st₁ st₂ a b a' b'} : ChkP S ψ φ Δ m st a a' st₁ → ChkP S ψ φ Δ m st₁ b b' st₂ → ChkP S ψ φ Δ m st (.or a b) (.or a' b') st₂
  | imp {Δ m st st₁ st₂ a b a' b'} : ChkP S ψ φ Δ m st a a' st₁ → ChkP S ψ φ Δ m st₁ b b' st₂ → ChkP S ψ φ Δ m st (.imp a b) (.imp a' b') st₂
  | eq {Δ m st st₁ st₂ t u e f τ} : S.type τ → Chk S ψ Δ st t e (up τ) st₁ → Chk S ψ Δ st₁ u f (up τ) st₂ →
      ChkP S ψ φ Δ m st (.eq t u τ) (.eq e f (up τ)) st₂
  | all {Δ m st st₁ τ a a'} : S.type τ → ChkP S ψ φ (τ :: Δ) m st a a' st₁ → ChkP S ψ φ Δ m st (.all τ a) (.all (up τ) a') st₁
  | ex {Δ m st st₁ τ a a'} : S.type τ → ChkP S ψ φ (τ :: Δ) m st a a' st₁ → ChkP S ψ φ Δ m st (.ex τ a) (.ex (up τ) a') st₁
  | pv {Δ m st P} : P ∈ φ ∨ S.sigP P → ChkP S ψ φ Δ m st (.pv P) (.pv P) st
  | pb {Δ m st i} : i < m → ChkP S ψ φ Δ m st (.pb i) (.pb i) st
  | allP {Δ m st st₁ a a'} : ChkP S ψ φ Δ (m + 1) st a a' st₁ → ChkP S ψ φ Δ m st (.allP a) (.allP a') st₁
  | tp {Δ m st st₁ t e} : Chk S ψ Δ st t e (up .prop) st₁ → ChkP S ψ φ Δ m st (.tp t) (.tp e) st₁

theorem ChkP.sound {φ m st a a' st'} (h : ChkP S ψ φ Δ m st a a' st') :
    ∀ {s}, Sat s st'.θ → Sat s st.θ ∧ Prp S ψ φ Δ m (a'.fill s) := by
  induction h with
  | top => exact fun hs => ⟨hs, .top⟩
  | bot => exact fun hs => ⟨hs, .bot⟩
  | and _ _ ih1 ih2 => intro s hs; obtain ⟨a1, p2⟩ := ih2 hs; obtain ⟨a0, p1⟩ := ih1 a1; exact ⟨a0, .and p1 p2⟩
  | or _ _ ih1 ih2 => intro s hs; obtain ⟨a1, p2⟩ := ih2 hs; obtain ⟨a0, p1⟩ := ih1 a1; exact ⟨a0, .or p1 p2⟩
  | imp _ _ ih1 ih2 => intro s hs; obtain ⟨a1, p2⟩ := ih2 hs; obtain ⟨a0, p1⟩ := ih1 a1; exact ⟨a0, .imp p1 p2⟩
  | eq ht h1 h2 =>
    intro s hs; obtain ⟨a1, t2⟩ := h2.sound hs; obtain ⟨a0, t1⟩ := h1.sound a1
    rw [fill_up] at t1 t2
    exact ⟨a0, by simp only [EF.fill, fill_up]; exact .eq ht t1 t2⟩
  | all ht _ ih => intro s hs; obtain ⟨a0, p⟩ := ih hs; exact ⟨a0, by simp only [EF.fill, fill_up]; exact .all ht p⟩
  | ex ht _ ih => intro s hs; obtain ⟨a0, p⟩ := ih hs; exact ⟨a0, by simp only [EF.fill, fill_up]; exact .ex ht p⟩
  | pv h => exact fun hs => ⟨hs, .pv h⟩
  | pb h => exact fun hs => ⟨hs, .pb h⟩
  | allP _ ih => intro s hs; obtain ⟨a0, p⟩ := ih hs; exact ⟨a0, .allP p⟩
  | tp h => intro s hs; obtain ⟨a0, t⟩ := h.sound hs; rw [fill_up] at t; exact ⟨a0, .tp t⟩

theorem ChkP.wf {φ m st a a' st'} (h : ChkP S ψ φ Δ m st a a' st') : SolOK st.θ → SolOK st'.θ := by
  induction h with
  | and _ _ ih1 ih2 | or _ _ ih1 ih2 | imp _ _ ih1 ih2 => exact fun H => ih2 (ih1 H)
  | eq _ h1 h2 => exact fun H => h2.wf (h1.wf H)
  | all _ _ ih | ex _ _ ih | allP _ ih => exact ih
  | tp h => exact h.wf
  | _ => exact id

/-- **A proposition that is accepted is well formed**, with the types that were found and any types b for the
    unknowns that are left: (close) -/
theorem found_prop {φ a a' st'} (h : ChkP S ψ φ [] 0 ⟨[], 0⟩ a a' st') (b : Nat → Ty) :
    Prp S ψ φ [] 0 (a'.fill (solve st'.θ b)) := (h.sound (solve_sat (h.wf .nil) b)).2

/-! ## Comparing propositions: the types of names with ≐, constructors without their types -/

inductive TEq : Sol → ETm → ETm → Sol → Prop where
  | bv {θ i} : TEq θ (.bv i) (.bv i) θ
  | cn {θ x τ τ' θ'} : Uni θ τ τ' θ' → TEq θ (.cn x τ) (.cn x τ') θ'
  | con {θ c τ τ'} : TEq θ (.con c τ) (.con c τ') θ
  | app {θ θ₁ θ₂ a b a' b'} : TEq θ a a' θ₁ → TEq θ₁ b b' θ₂ → TEq θ (.app a b) (.app a' b') θ₂

inductive AEq : Sol → EF → EF → Sol → Prop where
  | top {θ} : AEq θ .top .top θ
  | bot {θ} : AEq θ .bot .bot θ
  | and {θ θ₁ θ₂ a b a' b'} : AEq θ a a' θ₁ → AEq θ₁ b b' θ₂ → AEq θ (.and a b) (.and a' b') θ₂
  | or {θ θ₁ θ₂ a b a' b'} : AEq θ a a' θ₁ → AEq θ₁ b b' θ₂ → AEq θ (.or a b) (.or a' b') θ₂
  | imp {θ θ₁ θ₂ a b a' b'} : AEq θ a a' θ₁ → AEq θ₁ b b' θ₂ → AEq θ (.imp a b) (.imp a' b') θ₂
  | eq {θ θ₁ θ₂ θ₃ t u τ t' u' τ'} : Uni θ τ τ' θ₁ → TEq θ₁ t t' θ₂ → TEq θ₂ u u' θ₃ → AEq θ (.eq t u τ) (.eq t' u' τ') θ₃
  | all {θ θ₁ θ₂ τ τ' a a'} : Uni θ τ τ' θ₁ → AEq θ₁ a a' θ₂ → AEq θ (.all τ a) (.all τ' a') θ₂
  | ex {θ θ₁ θ₂ τ τ' a a'} : Uni θ τ τ' θ₁ → AEq θ₁ a a' θ₂ → AEq θ (.ex τ a) (.ex τ' a') θ₂
  | pv {θ P} : AEq θ (.pv P) (.pv P) θ
  | pb {θ i} : AEq θ (.pb i) (.pb i) θ
  | allP {θ θ₁ a a'} : AEq θ a a' θ₁ → AEq θ (.allP a) (.allP a') θ₁
  | tp {θ θ₁ t t'} : TEq θ t t' θ₁ → AEq θ (.tp t) (.tp t') θ₁

theorem TEq.sound {θ t t' θ'} (h : TEq θ t t' θ') : ∀ {s}, Sat s θ' → Sat s θ ∧ (t.fill s).erase = (t'.fill s).erase := by
  induction h with
  | bv | con => exact fun hs => ⟨hs, rfl⟩
  | cn h => intro s hs; obtain ⟨a, e⟩ := h.sound hs; exact ⟨a, by simp only [ETm.fill, Tm.erase, e]⟩
  | app _ _ ih1 ih2 =>
    intro s hs; obtain ⟨a1, e2⟩ := ih2 hs; obtain ⟨a0, e1⟩ := ih1 a1
    exact ⟨a0, by simp only [ETm.fill, Tm.erase, e1, e2]⟩

/-- the first symbol is a constructor -/
def Tm.isCon : Tm → Prop
  | .con _ _ => True
  | .app a _ => a.isCon
  | _ => False

theorem res_arrows : ∀ (ts : List Ty) (ρ : Ty), (arrows ts ρ).res = ρ.res
  | [], _ => rfl
  | _ :: ts, ρ => res_arrows ts ρ

/-- a typed term is determined by its type and the types of its names: those of its constructors follow -/
theorem erase_uniq : ∀ {t t' : Tm} {τ τ'}, Tp S ψ Δ t τ → Tp S ψ Δ t' τ' → t.erase = t'.erase →
    (t.isCon → τ.res = τ'.res) → t = t' ∧ τ = τ'
  | .bv _, .bv _, _, _, h, h', e, _ => by
    simp only [Tm.erase, UTm.bv.injEq] at e; subst e; exact ⟨rfl, h.uniq h'⟩
  | .cn _ _, .cn _ _, _, _, h, h', e, _ => by
    simp only [Tm.erase, UTm.cn.injEq] at e; obtain ⟨rfl, rfl⟩ := e; exact ⟨rfl, h.uniq h'⟩
  | .con _ _, .con _ _, _, _, h, h', e, hr => by
    simp only [Tm.erase, UTm.con.injEq] at e; subst e
    cases h with | con h => cases h' with | con h' =>
    obtain ⟨_, p, _, rfl⟩ := h; obtain ⟨_, p', _, rfl⟩ := h'
    have := hr trivial
    simp only [res_arrows, Ty.res, Ty.data.injEq, true_and] at this
    subst this; exact ⟨rfl, rfl⟩
  | .app _ _, .app _ _, _, _, .app hf ha, .app hf' ha', e, hr => by
    simp only [Tm.erase, UTm.app.injEq] at e
    obtain ⟨rfl, e1⟩ := erase_uniq hf hf' e.1 (fun h => hr h)
    simp only [Ty.arrow.injEq] at e1; obtain ⟨rfl, rfl⟩ := e1
    obtain ⟨rfl, _⟩ := erase_uniq ha ha' e.2 (fun _ => rfl)
    exact ⟨rfl, rfl⟩
  | .bv _, .cn _ _, _, _, _, _, e, _ | .bv _, .con _ _, _, _, _, _, e, _ | .bv _, .app _ _, _, _, _, _, e, _
  | .cn _ _, .bv _, _, _, _, _, e, _ | .cn _ _, .con _ _, _, _, _, _, e, _ | .cn _ _, .app _ _, _, _, _, _, e, _
  | .con _ _, .bv _, _, _, _, _, e, _ | .con _ _, .cn _ _, _, _, _, _, e, _ | .con _ _, .app _ _, _, _, _, _, e, _
  | .app _ _, .bv _, _, _, _, _, e, _ | .app _ _, .cn _ _, _, _, _, _, e, _ | .app _ _, .con _ _, _, _, _, _, e, _ => by
    simp [Tm.erase] at e

/-- **Propositions that are compared as equal are equal**, once the unknowns are filled in -/
theorem aeq_sound {φ θ a b θ'} (h : AEq θ a b θ') : ∀ {s Δ m}, Sat s θ' →
    Sat s θ ∧ (Prp S ψ φ Δ m (a.fill s) → Prp S ψ φ Δ m (b.fill s) → a.fill s = b.fill s) := by
  induction h with
  | top | bot | pv | pb => exact fun hs => ⟨hs, fun _ _ => rfl⟩
  | and _ _ ih1 ih2 =>
    intro s Δ m hs; obtain ⟨a1, e2⟩ := ih2 (Δ := Δ) (m := m) hs; obtain ⟨a0, e1⟩ := ih1 (Δ := Δ) (m := m) a1
    refine ⟨a0, fun h h' => ?_⟩
    cases h with | and p q => cases h' with | and p' q' => simp only [EF.fill, e1 p p', e2 q q']
  | or _ _ ih1 ih2 =>
    intro s Δ m hs; obtain ⟨a1, e2⟩ := ih2 (Δ := Δ) (m := m) hs; obtain ⟨a0, e1⟩ := ih1 (Δ := Δ) (m := m) a1
    refine ⟨a0, fun h h' => ?_⟩
    cases h with | or p q => cases h' with | or p' q' => simp only [EF.fill, e1 p p', e2 q q']
  | imp _ _ ih1 ih2 =>
    intro s Δ m hs; obtain ⟨a1, e2⟩ := ih2 (Δ := Δ) (m := m) hs; obtain ⟨a0, e1⟩ := ih1 (Δ := Δ) (m := m) a1
    refine ⟨a0, fun h h' => ?_⟩
    cases h with | imp p q => cases h' with | imp p' q' => simp only [EF.fill, e1 p p', e2 q q']
  | eq hu ht hv =>
    intro s Δ m hs; obtain ⟨a2, e3⟩ := hv.sound hs; obtain ⟨a1, e2⟩ := ht.sound a2; obtain ⟨a0, e1⟩ := hu.sound a1
    refine ⟨a0, fun h h' => ?_⟩
    cases h with | eq _ p q => cases h' with | eq _ p' q' =>
    simp only [EF.fill, (erase_uniq p p' e2 fun _ => by rw [e1]).1, (erase_uniq q q' e3 fun _ => by rw [e1]).1, e1]
  | all hu _ ih =>
    intro s Δ m hs
    obtain ⟨a1, _⟩ := ih (Δ := Δ) (m := m) hs; obtain ⟨a0, e1⟩ := hu.sound a1
    refine ⟨a0, fun h h' => ?_⟩
    cases h with | all _ p => cases h' with | all _ p' =>
    simp only [EF.fill, e1, (ih hs).2 (e1 ▸ p) p']
  | ex hu _ ih =>
    intro s Δ m hs
    obtain ⟨a1, _⟩ := ih (Δ := Δ) (m := m) hs; obtain ⟨a0, e1⟩ := hu.sound a1
    refine ⟨a0, fun h h' => ?_⟩
    cases h with | ex _ p => cases h' with | ex _ p' =>
    simp only [EF.fill, e1, (ih hs).2 (e1 ▸ p) p']
  | allP _ ih =>
    intro s Δ m hs; obtain ⟨a0, e⟩ := ih (Δ := Δ) (m := m + 1) hs
    refine ⟨a0, fun h h' => ?_⟩
    cases h with | allP p => cases h' with | allP p' => simp only [EF.fill, e p p']
  | tp ht =>
    intro s Δ m hs; obtain ⟨a0, e⟩ := ht.sound hs
    refine ⟨a0, fun h h' => ?_⟩
    cases h with | tp p => cases h' with | tp p' => simp only [EF.fill, (erase_uniq p p' e fun _ => rfl).1]

/-! ## Entries at new unknowns, and the instances of (cite) -/

def Tm.at (f : Nat → UT) : Tm → ETm
  | .bv i => .bv i
  | .cn x τ => .cn x (τ.at f)
  | .con c τ => .con c (τ.at f)
  | .app a b => .app (a.at f) (b.at f)

/-- [ā ↦ f] A -/
def F.at (f : Nat → UT) : F → EF
  | .top => .top
  | .bot => .bot
  | .and a b => .and (a.at f) (b.at f)
  | .or a b => .or (a.at f) (b.at f)
  | .imp a b => .imp (a.at f) (b.at f)
  | .eq t u τ => .eq (t.at f) (u.at f) (τ.at f)
  | .all τ a => .all (τ.at f) (a.at f)
  | .ex τ a => .ex (τ.at f) (a.at f)
  | .pv P => .pv P
  | .pb i => .pb i
  | .allP a => .allP (a.at f)
  | .tp t => .tp (t.at f)

theorem Tm.fill_at (s f) : ∀ t : Tm, (t.at f).fill s = t.inst fun i => (f i).fill s
  | .bv _ => rfl
  | .cn _ _ | .con _ _ => by simp only [Tm.at, ETm.fill, Tm.inst, YUP.Ext.fill_at]
  | .app a b => by simp only [Tm.at, ETm.fill, Tm.inst, Tm.fill_at s f a, Tm.fill_at s f b]

/-- **An entry at new unknowns is an instance of the entry**, whatever the unknowns turn out to be -/
theorem entry_fill (s f) (a : F) : (a.at f).fill s = a.inst fun i => (f i).fill s := by
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb => simp only [F.at, EF.fill, F.inst, iha, ihb]
  | eq t u τ => simp only [F.at, EF.fill, F.inst, Tm.fill_at, fill_at]
  | all τ a ih | ex τ a ih => simp only [F.at, EF.fill, F.inst, ih, fill_at]
  | allP a ih => simp only [F.at, EF.fill, F.inst, ih]
  | tp t => simp only [F.at, EF.fill, F.inst, Tm.fill_at]
  | _ => rfl

/-- x_τ ∈ N(t), for a polymorphic name x -/
def ETm.N (S : File) (x : Nat) (τ : UT) : ETm → Prop
  | .cn y σ => y = x ∧ σ = τ ∧ ∃ τ₀ i, S.sig x = some τ₀ ∧ τ₀.has i
  | .app a b => a.N S x τ ∨ b.N S x τ
  | _ => False

/-- x_τ ∈ N(A) -/
def EF.N (S : File) (x : Nat) (τ : UT) : EF → Prop
  | .and a b | .or a b | .imp a b => a.N S x τ ∨ b.N S x τ
  | .eq t u _ => t.N S x τ ∨ u.N S x τ
  | .all _ a | .ex _ a | .allP a => a.N S x τ
  | .tp t => t.N S x τ
  | _ => False

/-- B ∈ Cᵢ , for the entry A and the instances N; β are the types given to the unknowns that are left -/
def InC (S : File) (N : Nat → Ty → Prop) (a b : F) : Prop :=
  ∃ x τ τ' θ β, (a.at .uk).N S x τ ∧ N x τ' ∧ Uni [] τ (up τ') θ ∧ b = (a.at .uk).fill (solve θ β)

/-- [Hᵢ] cites B, for the entry A -/
inductive Cites (S : File) (N : Nat → Ty → Prop) (a : F) : F → Prop where
  | cite {b} : InC S N a b → Cites S N a b
  | none {β} : (¬ ∃ b, InC S N a b) → Cites S N a ((a.at .uk).fill β)

/-- the propositions that `equality on` and `evaluation on` use are ones that (entry) allows -/
theorem cites_hyp {N : Nat → Ty → Prop} {it : Item} {b Γ} (hm : it ∈ S.ents) (h : Cites S N it.a b) : Hyp S Γ b := by
  cases h with
  | cite h => obtain ⟨_, _, _, _, _, _, _, _, rfl⟩ := h; rw [entry_fill]; exact .entry _ hm
  | none _ => rw [entry_fill]; exact .entry _ hm

/-- an annotated [Hᵢ] : B gives B ∈ E₀: if B is accepted as an instance of the entry A, comparing the two with ≐,
    it is one that (entry) allows, once the unknowns are filled in -/
theorem annotated_hyp {φ θ θ' f s} {it : Item} {b : EF} {Γ} (hm : it ∈ S.ents) (h : AEq θ b (it.a.at f) θ') (hs : Sat s θ')
    (hb : Prp S ψ φ [] 0 (b.fill s)) (ha : Prp S ψ φ [] 0 (it.a.inst fun i => (f i).fill s)) : Hyp S Γ (b.fill s) := by
  rw [(aeq_sound h hs).2 hb (by rw [entry_fill]; exact ha), entry_fill]
  exact .entry _ hm

/-- (∃L) with an entry ∃x : τ . A: whatever the unknowns turn out to be, also after an annotation is compared with it,
    opening it gives y : τ and [x ↦ y] A at the same types, as the rule asks -/
theorem open_entry {it : Item} {φ Γ C τ a} (hm : it ∈ S.ents) (he : it.a = .ex τ a) (f : Nat → UT) (s : Nat → Ty) (y : Nat)
    (hy : Fresh S (.ex ((τ.at f).fill s) ((a.at f).fill s) :: C :: Γ) y)
    (h : Dv S ((y, (τ.at f).fill s) :: ψ) φ (((a.at f).fill s).openT 0 (.cn y ((τ.at f).fill s)) :: Γ) C) : Dv S ψ φ Γ C := by
  refine .exL y ?_ hy h
  have := entry_fill s f it.a
  rw [he] at this
  exact (show (F.ex ((τ.at f).fill s) ((a.at f).fill s)) = it.a.inst _ by rw [he]; exact this) ▸ .entry _ hm

/-- the proof that was rejected: from [e] : ∃x : 'a . x = x : 'a , with  [h] : y = y : nat with y because [e] -/
theorem open_entry_example (S : File) (hm : (⟨.ex (.tv 0) (.eq (.bv 0) (.bv 0) (.tv 0)), false⟩ : Item) ∈ S.ents) (y : Nat)
    (hy : ∀ it ∈ S.ents, ¬ it.a.occ y) : Dv S [] [] [] (.ex nat (.eq (.bv 0) (.bv 0) nat)) :=
  open_entry (it := ⟨.ex (.tv 0) (.eq (.bv 0) (.bv 0) (.tv 0)), false⟩) hm rfl .uk (fun _ => nat) y
    ⟨hy, by intro g hg; simp only [List.mem_cons, List.not_mem_nil, or_false] at hg; rcases hg with rfl | rfl <;> simp [F.occ, Tm.occ, Tm.at, ETm.fill, F.at, EF.fill]⟩
    (.exR (t := .cn y nat) (.var (.head _)) (.byH (.hypothesis (.head _))))

/-! ## Examples: with f : 'a list → nat, the term f (true :: []) is at bool list → nat, and ?α ≐ ?α list fails -/

example : Uni [] (.data 2 (.tcons (.uk 0) .tnil)) (.data 2 (.tcons (.data 1 .tnil) .tnil)) [(0, .data 1 .tnil)] :=
  .data rfl rfl (.cons rfl rfl (.solveL rfl (by simp [Sol.app, UT.U])) (.same rfl trivial))

theorem occurs_fails (θ') : ¬ Uni [] (.uk 0) (.data 2 (.tcons (.uk 0) .tnil)) θ' := by
  intro h
  have hs := (h.sound (solve_sat (h.wf .nil) fun _ => .tnil)).2
  have : ∀ τ : Ty, τ ≠ .data 2 (.tcons τ .tnil) := by
    intro τ e
    have := congrArg sizeOf e; simp at this; omega
  exact this _ hs

theorem rigid_fails (θ') : ¬ Uni [] (.tv 0) (.data 0 .tnil) θ' := by
  intro h
  have := (h.sound (solve_sat (h.wf .nil) fun _ => .tnil)).2
  simp [UT.fill] at this
end YUP.Ext
