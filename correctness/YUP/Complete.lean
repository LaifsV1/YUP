/-
  YUP formalisation: the rules for finding types (notes, Section 17.7) find types whenever there are some, and stop.

  Infer.lean has the rules, and proves that the types they find are right. Here is the other direction, for the same rules.
  - `unify`, `infer`, `check`, `checkL`, `checkP`: the rules as functions. Lean accepts them only because they stop: each step
    of unification leaves fewer unknowns, or the same with smaller types (`left`), and the others go to smaller terms.
  - `unify_iff`, `unify_none_iff`: `unify` finds a θ' exactly when the rules have one. `Uni.general`, `Uni.solutions`: θ' is most
    general, i.e. its solutions are the solutions of θ that make the types equal. `unify_types`: the case without θ.
  - `Inf.complete`, `Chk.complete`, `ChkL.complete`, `ChkP.complete`: if types s for the unknowns make a term or proposition well
    typed, the rules accept it as it is written, and s, with types for the new unknowns, turns what is found into the given one.
  - `types_found_iff`: a proposition as it is written is accepted exactly when there are types that make it well formed.
    `types_instances`, `types_most_general`: these are the instances of what is found; it is one result if no name is declared
    twice. `check_iff`, `infer_iff`, `checkP_iff`: the same for terms, and when some types are unknown at the start.
  - `check_decides`, `checkP_decides`, `decTypes`: so it can be decided if there are types.

  Constructors: Inf has no rule for [] , x :: xs , pairs, and constructors of types with parameters (`Inf.no_params`), so
  `Inf.complete` is for terms whose first symbol is not a constructor. No typed term needs more: only the function t of t u is
  inferred, and c t₁ ... tₘ is checked as a whole, by (constructor). That rule has at most ar(c) arguments, and so has every
  typed term (`con_typed_args`): `leaf zero` has no types.

  Unification is not one function in the notes: for ?α ≐ ?β the rules allow ?α ↦ ?β and ?β ↦ ?α. `unify` takes the first, and
  the two have the same solutions. `infer` gives a list, since x can be in ψ twice, or in ψ and Σ; else it has one element at most
  (`checkP_one`).

  What is not proven:
  - That `Types.ml` and `Checker.ml` do what these functions do.
  - The same for whole proofs (Found.lean, Fixed.lean), because it does not hold. (fixed) and (close) make an unknown type a fixed
    one, and so reject some proofs that are right at other types, on purpose. With
      f : 'a list -> nat , e : nat list , [n] : e = [] : nat list , [p] : f e = zero : nat ,
    the proof `we know [k] : f [] = zero : nat because equality on ([n] ; [p])` is right for [] : nat list, but it is rejected: the
    type of [] in the goal is unknown, so it is a new fixed type in `equality on` (fixed), and cited equations do not decide it.
    With len : 'a list -> nat and [u] : forall xs : nat list . len xs = zero : nat => P , the proof
    `choose (len []) . assume [h] . [u] with ([] ; [h])` of exists n : nat . (n = zero : nat => P) is rejected: `assume` starts a
    proof that is not simple, so the type of [] is closed before it (close) (tests/checker/choose_closed.proof).
-/
import YUP.Infer
namespace YUP.Ext

/-! ## The unknowns in a type, and how many there are -/

/-- U(τ), as a list -/
def UT.uks : UT → List Nat
  | .uk n => [n]
  | .arrow a b | .tcons a b => a.uks ++ b.uks
  | .data _ p => p.uks
  | _ => []

theorem mem_uks {α} : ∀ {τ : UT}, α ∈ τ.uks ↔ τ.U α
  | .uk n => by simp [UT.uks, UT.U, eq_comm]
  | .arrow a b | .tcons a b => by simp [UT.uks, UT.U, mem_uks (τ := a), mem_uks (τ := b)]
  | .data _ p => by simp [UT.uks, UT.U, mem_uks (τ := p)]
  | .tv _ | .abs _ | .tnil => by simp [UT.uks, UT.U]

instance (α : Nat) (τ : UT) : Decidable (τ.U α) := decidable_of_iff (α ∈ τ.uks) mem_uks

def Sol.doms (θ : Sol) : List Nat := θ.map (·.1)

theorem mem_doms {θ : Sol} {α} : α ∈ θ.doms ↔ θ.dom α := by simp [Sol.doms, Sol.dom]

instance (α : Nat) (θ : Sol) : Decidable (θ.dom α) := decidable_of_iff (α ∈ θ.doms) mem_doms

theorem solOK_cons {θ : Sol} {α σ} :
    SolOK ((α, σ) :: θ) ↔ SolOK θ ∧ ¬ θ.dom α ∧ ¬ σ.U α ∧ ∀ β ∈ σ.uks, ¬ θ.dom β :=
  ⟨fun h => by cases h with | cons a b c d => exact ⟨a, b, c, fun β hb => d β (mem_uks.mp hb)⟩,
   fun ⟨a, b, c, d⟩ => .cons a b c fun β hb => d β (mem_uks.mpr hb)⟩

instance decSolOK : (θ : Sol) → Decidable (SolOK θ)
  | [] => isTrue .nil
  | (_, _) :: θ => have := decSolOK θ; decidable_of_iff _ solOK_cons.symm

def UT.size : UT → Nat
  | .arrow a b | .tcons a b => a.size + b.size + 1
  | .data _ p => p.size + 1
  | _ => 1

/-- how many different numbers are in the list -/
def distinct : List Nat → Nat
  | [] => 0
  | n :: l => if n ∈ l then distinct l else distinct l + 1

theorem distinct_remove (α : Nat) : ∀ l : List Nat, α ∈ l → distinct l = distinct (l.filter (· ≠ α)) + 1
  | [], h => by simp at h
  | n :: l, h => by
    by_cases e : n = α
    · subst e
      by_cases hn : n ∈ l
      · simp [distinct, hn, distinct_remove n l hn]
      · have : l.filter (· ≠ n) = l := List.filter_eq_self.mpr fun a ha => by
          simp only [ne_eq, decide_not, Bool.not_eq_eq_eq_not, Bool.not_true, decide_eq_false_iff_not]; exact fun e => hn (e ▸ ha)
        simp only [ne_eq, decide_not] at this
        simp [distinct, hn, this]
    · have hl : α ∈ l := by
        rcases List.mem_cons.mp h with h | h
        · exact absurd h.symm e
        · exact h
      by_cases hn : n ∈ l <;> simp [distinct, hn, e, distinct_remove α l hl]

theorem distinct_le : ∀ {l l' : List Nat}, (∀ n ∈ l, n ∈ l') → distinct l ≤ distinct l'
  | [], _, _ => Nat.zero_le _
  | n :: l, l', h => by
    by_cases hn : n ∈ l
    · simp only [distinct, hn, ite_true]; exact distinct_le fun m hm => h m (.tail _ hm)
    · simp only [distinct, hn, ite_false]
      rw [distinct_remove n l' (h n (.head _))]
      refine Nat.succ_le_succ (distinct_le fun m hm => ?_)
      have : m ≠ n := fun e => hn (e ▸ hm)
      simp [this, h m (.tail _ hm)]

theorem distinct_lt {l l' : List Nat} {α} (h : ∀ n ∈ l, n ∈ l') (h1 : α ∈ l') (h2 : α ∉ l) : distinct l < distinct l' := by
  rw [distinct_remove α l' h1]
  refine Nat.lt_succ_of_le (distinct_le fun m hm => ?_)
  have : m ≠ α := fun e => h2 (e ▸ hm)
  simp [this, h m hm]

/-! ## Unification stops: every step solves an unknown, or goes to smaller types -/

theorem set_none {α σ} : ∀ {τ : UT}, ¬ τ.U α → τ.set α σ = τ
  | .uk n, h => by simp [UT.set, show n ≠ α from h]
  | .arrow a b, h | .tcons a b, h => by
    simp only [UT.set]; rw [set_none (τ := a) fun x => h (.inl x), set_none (τ := b) fun x => h (.inr x)]
  | .data _ p, h => by simp only [UT.set]; rw [set_none (τ := p) h]
  | .tv _, _ | .abs _, _ | .tnil, _ => rfl

/-- θ does not change a type without solved unknowns -/
theorem app_none : ∀ {θ : Sol} {τ : UT}, (∀ β, τ.U β → ¬ Sol.dom θ β) → θ.app τ = τ
  | [], _, _ => rfl
  | (α, σ) :: θ, τ, h => by
    have h1 : ∀ β, τ.U β → ¬ Sol.dom θ β := fun β hb ⟨ρ, hm⟩ => h β hb ⟨ρ, .tail _ hm⟩
    rw [Sol.app, app_none h1, set_none fun hα => h α hα ⟨σ, .head _⟩]

/-- what is solved is in the two types, and solutions only have unknowns of the two types -/
theorem Uni.uses {θ τ τ' θ'} (h : Uni θ τ τ' θ') : SolOK θ →
    (θ' = θ ∨ ∃ α, ((θ.app τ).U α ∨ (θ.app τ').U α) ∧ θ'.dom α) ∧
    ∀ σ β, (θ'.app σ).U β → (θ.app σ).U β ∨ (θ.app τ).U β ∨ (θ.app τ').U β := by
  have two : ∀ {θ θ₁ θ₂ : Sol} {τ τ' a b a' b' : UT}, SolOK θ → Uni θ a a' θ₁ → Uni θ₁ b b' θ₂ →
      (∀ β, a.U β ∨ b.U β → (θ.app τ).U β) → (∀ β, a'.U β ∨ b'.U β → (θ.app τ').U β) →
      ((θ₁ = θ ∨ ∃ α, ((θ.app a).U α ∨ (θ.app a').U α) ∧ θ₁.dom α) ∧
        ∀ σ β, (θ₁.app σ).U β → (θ.app σ).U β ∨ (θ.app a).U β ∨ (θ.app a').U β) →
      ((θ₂ = θ₁ ∨ ∃ α, ((θ₁.app b).U α ∨ (θ₁.app b').U α) ∧ θ₂.dom α) ∧
        ∀ σ β, (θ₂.app σ).U β → (θ₁.app σ).U β ∨ (θ₁.app b).U β ∨ (θ₁.app b').U β) →
      (θ₂ = θ ∨ ∃ α, ((θ.app τ).U α ∨ (θ.app τ').U α) ∧ θ₂.dom α) ∧
        ∀ σ β, (θ₂.app σ).U β → (θ.app σ).U β ∨ (θ.app τ).U β ∨ (θ.app τ').U β := by
    intro θ θ₁ θ₂ τ τ' a b a' b' H h1 h2 e e' ih1 ih2
    have c : ∀ β, (a.U β ∨ b.U β) → ¬ θ.dom β := fun β hb => app_clean H τ β (e β hb)
    have c' : ∀ β, (a'.U β ∨ b'.U β) → ¬ θ.dom β := fun β hb => app_clean H τ' β (e' β hb)
    have ea := app_none (τ := a) fun β hb => c β (.inl hb)
    have eb := app_none (τ := b) fun β hb => c β (.inr hb)
    have ea' := app_none (τ := a') fun β hb => c' β (.inl hb)
    have eb' := app_none (τ := b') fun β hb => c' β (.inr hb)
    have k1 : ∀ σ β, (θ₁.app σ).U β → (θ.app σ).U β ∨ (θ.app τ).U β ∨ (θ.app τ').U β := by
      intro σ β hb
      rcases ih1.2 σ β hb with h | h | h
      · exact .inl h
      · exact .inr (.inl (e β (.inl (ea ▸ h))))
      · exact .inr (.inr (e' β (.inl (ea' ▸ h))))
    have kb : ∀ β, (θ₁.app b).U β ∨ (θ₁.app b').U β → (θ.app τ).U β ∨ (θ.app τ').U β := by
      rintro β (hb | hb)
      · exact (k1 _ _ hb).elim (fun h => .inl (e β (.inr (eb ▸ h)))) id
      · exact (k1 _ _ hb).elim (fun h => .inr (e' β (.inr (eb' ▸ h)))) id
    refine ⟨?_, fun σ β hb => (ih2.2 σ β hb).elim (k1 σ β) fun h => .inr (kb β h)⟩
    rcases ih2.1 with rfl | ⟨α, hα, hd⟩
    · rcases ih1.1 with rfl | ⟨α, hα, hd⟩
      · exact .inl rfl
      · exact .inr ⟨α, hα.imp (fun h => e α (.inl (ea ▸ h))) (fun h => e' α (.inl (ea' ▸ h))), hd⟩
    · exact .inr ⟨α, kb α hα, hd⟩
  induction h with
  | same => exact fun _ => ⟨.inl rfl, fun _ _ h => .inl h⟩
  | @solveL θ τ τ' α e _ =>
    exact fun _ => ⟨.inr ⟨α, .inl (by rw [e]; rfl), _, .head _⟩, fun σ β h => (U_set h).imp (·.1) .inr⟩
  | @solveR θ τ τ' α e _ =>
    exact fun _ => ⟨.inr ⟨α, .inr (by rw [e]; rfl), _, .head _⟩, fun σ β h => (U_set h).imp (·.1) .inl⟩
  | arrow e e' h1 h2 ih1 ih2 | cons e e' h1 h2 ih1 ih2 =>
    exact fun H => two H h1 h2 (fun β h => by rw [e]; exact h) (fun β h => by rw [e']; exact h) (ih1 H) (ih2 (h1.wf H))
  | @data θ θ' τ τ' d p p' e e' _ ih =>
    intro H
    have ea : θ.app p = p := app_none fun β hb => app_clean H τ β (by rw [e]; exact hb)
    have ea' : θ.app p' = p' := app_none fun β hb => app_clean H τ' β (by rw [e']; exact hb)
    have := ih H
    rw [ea, ea'] at this; rw [e, e']; exact this

/-- what gets smaller: the unknowns that are not solved, then the first type -/
def left (θ : Sol) (a b : UT) : Nat := distinct ((θ.app a).uks ++ (θ.app b).uks)

theorem lex_of {a a' b b' : Nat} (h : a ≤ a') (h' : b < b') : Prod.Lex (· < ·) (· < ·) (a, b) (a', b') := by
  rcases Nat.lt_or_eq_of_le h with h | rfl
  · exact .left _ _ h
  · exact .right _ h'

theorem left_sub {θ : Sol} {τ τ' a a'} (H : SolOK θ) (e : ∀ β, a.U β → (θ.app τ).U β) (e' : ∀ β, a'.U β → (θ.app τ').U β) :
    left θ a a' ≤ left θ τ τ' := by
  refine distinct_le fun n hn => ?_
  rw [app_none fun β hb => app_clean H τ β (e β hb), app_none fun β hb => app_clean H τ' β (e' β hb)] at hn
  simp only [List.mem_append, mem_uks] at hn ⊢
  exact hn.imp (e n) (e' n)

theorem left_next {θ θ₁ : Sol} {τ τ' a b a' b'} (H : SolOK θ) (h : Uni θ a a' θ₁) (hs : b.size < (θ.app τ).size)
    (e : ∀ β, a.U β ∨ b.U β → (θ.app τ).U β) (e' : ∀ β, a'.U β ∨ b'.U β → (θ.app τ').U β) :
    Prod.Lex (· < ·) (· < ·) (left θ₁ b b', (θ₁.app b).size) (left θ τ τ', (θ.app τ).size) := by
  have cl {c} (h : ∀ β, c.U β → (θ.app τ).U β) : θ.app c = c := app_none fun β hb => app_clean H τ β (h β hb)
  have cl' {c} (h : ∀ β, c.U β → (θ.app τ').U β) : θ.app c = c := app_none fun β hb => app_clean H τ' β (h β hb)
  have ea := cl fun β hb => e β (.inl hb)
  have eb := cl fun β hb => e β (.inr hb)
  have ea' := cl' fun β hb => e' β (.inl hb)
  have eb' := cl' fun β hb => e' β (.inr hb)
  obtain ⟨u1, u2⟩ := h.uses H
  rcases u1 with rfl | ⟨α, hα, hd⟩
  · rw [eb]; exact lex_of (left_sub H (fun β hb => e β (.inr hb)) fun β hb => e' β (.inr hb)) hs
  · rw [ea, ea'] at hα u2
    refine .left _ _ (distinct_lt (α := α) (fun n hn => ?_) ?_ ?_)
    · simp only [List.mem_append, mem_uks] at hn ⊢
      rcases hn with hn | hn <;> rcases u2 _ _ hn with h | h | h
      · exact .inl (e n (.inr (eb ▸ h)))
      · exact .inl (e n (.inl h))
      · exact .inr (e' n (.inl h))
      · exact .inr (e' n (.inr (eb' ▸ h)))
      · exact .inl (e n (.inl h))
      · exact .inr (e' n (.inl h))
    · simp only [List.mem_append, mem_uks]; exact hα.imp (fun h => e α (.inl h)) (fun h => e' α (.inl h))
    · simp only [List.mem_append, mem_uks]
      rintro (h | h) <;> exact app_clean (Uni.wf ‹_› H) _ α h hd

/-- `unify`, with the rules that were used -/
def unifyU (θ : Sol) (H : SolOK θ) (τ τ' : UT) : Option { θ' // Uni θ τ τ' θ' } :=
  match e : θ.app τ, e' : θ.app τ' with
  | .uk α, σ =>
    if h : σ = .uk α then some ⟨θ, .same (by rw [e, e', h]) (by rw [e]; trivial)⟩
    else if h : σ.U α then none
    else some ⟨(α, θ.app τ') :: θ, .solveL e (by rw [e']; exact h)⟩
  | σ, .uk α => if h : σ.U α then none else some ⟨(α, θ.app τ) :: θ, .solveR e' (by rw [e]; exact h)⟩
  | .tv i, .tv j => if h : i = j then some ⟨θ, .same (by rw [e, e', h]) (by rw [e]; trivial)⟩ else none
  | .abs i, .abs j => if h : i = j then some ⟨θ, .same (by rw [e, e', h]) (by rw [e]; trivial)⟩ else none
  | .tnil, .tnil => some ⟨θ, .same (by rw [e, e']) (by rw [e]; trivial)⟩
  | .arrow a b, .arrow a' b' =>
    match unifyU θ H a a' with
    | none => none
    | some ⟨θ₁, h₁⟩ => match unifyU θ₁ (h₁.wf H) b b' with
      | none => none
      | some ⟨θ₂, h₂⟩ => some ⟨θ₂, .arrow e e' h₁ h₂⟩
  | .data d p, .data d' p' =>
    if h : d = d' then match unifyU θ H p p' with
      | none => none
      | some ⟨θ₁, h₁⟩ => some ⟨θ₁, .data e (h ▸ e') h₁⟩
    else none
  | .tcons a b, .tcons a' b' =>
    match unifyU θ H a a' with
    | none => none
    | some ⟨θ₁, h₁⟩ => match unifyU θ₁ (h₁.wf H) b b' with
      | none => none
      | some ⟨θ₂, h₂⟩ => some ⟨θ₂, .cons e e' h₁ h₂⟩
  | _, _ => none
termination_by (left θ τ τ', (θ.app τ).size)
decreasing_by
  all_goals first
    | (refine left_next H h₁ ?_ ?_ ?_
       · rw [e]; simp only [UT.size]; omega
       · intro β h; rw [e]; exact h
       · intro β h; rw [e']; exact h)
    | (refine lex_of (left_sub H ?_ ?_) ?_
       · intro β h; rw [e]; first | exact h | exact .inl h
       · intro β h; rw [e']; first | exact h | exact .inl h
       · rw [app_none fun β hb => app_clean H τ β (by rw [e]; first | exact hb | exact .inl hb), e]; simp only [UT.size]; omega)

theorem size_fill {s : Nat → Ty} {α} : ∀ {τ : UT}, τ.U α → τ ≠ .uk α → sizeOf (s α) < sizeOf (τ.fill s)
  | .uk n, h, hn => absurd (congrArg UT.uk h) hn
  | .arrow a b, h, _ | .tcons a b, h, _ => by
    have k : ∀ {τ : UT}, τ.U α → (τ ≠ .uk α → sizeOf (s α) < sizeOf (τ.fill s)) → sizeOf (s α) ≤ sizeOf (τ.fill s) := by
      intro τ _ h
      by_cases e : τ = .uk α
      · subst e; exact Nat.le_refl _
      · exact Nat.le_of_lt (h e)
    simp only [UT.fill, Ty.arrow.sizeOf_spec, Ty.tcons.sizeOf_spec]
    rcases h with h | h
    · have := k h (size_fill h); omega
    · have := k h (size_fill h); omega
  | .data _ p, h, _ => by
    simp only [UT.fill, Ty.data.sizeOf_spec]
    by_cases e : p = .uk α
    · subst e; simp only [UT.fill]; omega
    · have := size_fill (s := s) (τ := p) h e; omega

theorem fill_both {s : Nat → Ty} {θ : Sol} (hs : Sat s θ) {τ τ' : UT} (h : τ.fill s = τ'.fill s) : (θ.app τ).fill s = (θ.app τ').fill s := by
  rw [fill_app hs, fill_app hs]; exact h

/-- **The result of unification is most general**: every solution of θ that makes the types equal is a solution of θ' -/
theorem Uni.general {θ τ τ' θ'} (h : Uni θ τ τ' θ') : ∀ {s}, Sat s θ → τ.fill s = τ'.fill s → Sat s θ' := by
  induction h with
  | same => exact fun h _ => h
  | solveL e _ =>
    intro s hs he p hp
    rcases List.mem_cons.mp hp with rfl | hp
    · have he := fill_both hs he; rw [e] at he; exact he
    · exact hs p hp
  | solveR e _ =>
    intro s hs he p hp
    rcases List.mem_cons.mp hp with rfl | hp
    · have he := fill_both hs he; rw [e] at he; exact he.symm
    · exact hs p hp
  | arrow e e' _ _ ih1 ih2 | cons e e' _ _ ih1 ih2 =>
    intro s hs he
    have he := fill_both hs he
    rw [e, e'] at he
    simp only [UT.fill, Ty.arrow.injEq, Ty.tcons.injEq] at he
    exact ih2 (ih1 hs he.1) he.2
  | data e e' _ ih =>
    intro s hs he
    have he := fill_both hs he
    rw [e, e'] at he
    simp only [UT.fill, Ty.data.injEq, true_and] at he
    exact ih hs he

/-- if unification fails, nothing makes the types equal -/
theorem unifyU_none (θ : Sol) (H : SolOK θ) (τ τ' : UT) : unifyU θ H τ τ' = none → ∀ s, Sat s θ → τ.fill s ≠ τ'.fill s := by
  fun_induction unifyU θ H τ τ' <;> intro hn s hs he0 <;> try (simp at hn; done)
  all_goals have he := fill_both hs he0; clear he0
  · rename_i e hn' h; rw [e] at he; have := size_fill (s := s) h hn'; rw [← he] at this; simp [UT.fill] at this
  · rename_i e hn' h; rw [e] at he
    have := size_fill (s := s) h (hn' _); rw [he] at this; simp [UT.fill] at this
  · rename_i e e' h; rw [e, e'] at he; exact h (by simpa [UT.fill] using he)
  · rename_i e e' h; rw [e, e'] at he; exact h (by simpa [UT.fill] using he)
  · rename_i e e' hx ih; rw [e, e'] at he
    simp only [UT.fill, Ty.arrow.injEq] at he; exact ih hx s hs he.1
  · rename_i e e' θ₁ h₁ _ hx _ ih; rw [e, e'] at he
    simp only [UT.fill, Ty.arrow.injEq] at he; exact ih hx s (h₁.general hs he.1) he.2
  · rename_i e' hx e ih; rw [e, e'] at he
    simp only [UT.fill, Ty.data.injEq, true_and] at he; exact ih hx s hs he
  · rename_i e e' h; rw [e, e'] at he
    simp only [UT.fill, Ty.data.injEq] at he; exact h he.1
  · rename_i e e' hx ih; rw [e, e'] at he
    simp only [UT.fill, Ty.tcons.injEq] at he; exact ih hx s hs he.1
  · rename_i e e' θ₁ h₁ _ hx _ ih; rw [e, e'] at he
    simp only [UT.fill, Ty.tcons.injEq] at he; exact ih hx s (h₁.general hs he.1) he.2
  · rename_i θ _ τ τ' h0 h1 h2 h3 h4 h5 h6 h7
    cases e : θ.app τ <;> cases e' : θ.app τ' <;>
      first
      | exact h0 _ e | exact h1 _ e' | exact h2 _ _ e e' | exact h3 _ _ e e' | exact h4 e e'
      | exact h5 _ _ _ _ e e' | exact h6 _ _ _ _ e e' | exact h7 _ _ _ _ e e'
      | (rw [e, e'] at he; simp [UT.fill] at he)

/-- θ ⊢ τ ≐ τ' ⊣ θ' , as a function: θ', or none if there is none. θ has to have no cycles, as every θ that the rules give -/
def unify (θ : Sol) (τ τ' : UT) : Option Sol :=
  if H : SolOK θ then (unifyU θ H τ τ').map (·.1) else none

theorem unify_uni {θ τ τ' θ'} (h : unify θ τ τ' = some θ') : Uni θ τ τ' θ' := by
  unfold unify at h; split at h
  · obtain ⟨⟨_, u⟩, _, rfl⟩ := Option.map_eq_some_iff.mp h; exact u
  · simp at h

/-- **Unification is complete**: if s is a solution of θ that makes the types equal, unification finds a θ' that s is a solution of -/
theorem unify_complete {θ τ τ' s} (H : SolOK θ) (hs : Sat s θ) (he : τ.fill s = τ'.fill s) :
    ∃ θ', unify θ τ τ' = some θ' ∧ Sat s θ' := by
  cases h : unify θ τ τ' with
  | some θ' => exact ⟨θ', rfl, (unify_uni h).general hs he⟩
  | none =>
    simp only [unify, H, dite_true, Option.map_eq_none_iff] at h
    exact absurd he (unifyU_none θ H τ τ' h s hs)

theorem Uni.complete {θ τ τ' s} (H : SolOK θ) (hs : Sat s θ) (he : τ.fill s = τ'.fill s) : ∃ θ', Uni θ τ τ' θ' ∧ Sat s θ' :=
  let ⟨θ', h, h'⟩ := unify_complete H hs he; ⟨θ', unify_uni h, h'⟩

/-- **The solutions of θ'** are the solutions of θ that make the types equal -/
theorem Uni.solutions {θ τ τ' θ'} (h : Uni θ τ τ' θ') (s) : Sat s θ' ↔ Sat s θ ∧ τ.fill s = τ'.fill s :=
  ⟨fun hs => h.sound hs, fun ⟨h1, h2⟩ => h.general h1 h2⟩

/-- **`unify` decides if there is a θ'** -/
theorem unify_none_iff {θ τ τ'} (H : SolOK θ) : unify θ τ τ' = none ↔ ¬ ∃ θ', Uni θ τ τ' θ' := by
  constructor
  · rintro h ⟨θ', u⟩
    have hs := solve_sat (u.wf H) fun _ => .tnil
    obtain ⟨_, h', _⟩ := unify_complete H (u.sound hs).1 (u.sound hs).2
    rw [h] at h'; simp at h'
  · intro h; cases h' : unify θ τ τ' with
    | none => rfl
    | some θ' => exact absurd ⟨θ', unify_uni h'⟩ h

/-- **`unify` and the rules agree**: they accept the same types, with the same solutions. θ' itself can be different: for ?α ≐ ?β,
    the rules allow ?α ↦ ?β and ?β ↦ ?α -/
theorem unify_iff {θ τ τ'} (H : SolOK θ) :
    (∀ θ', unify θ τ τ' = some θ' → Uni θ τ τ' θ') ∧
    (∀ θ', Uni θ τ τ' θ' → ∃ θ₁, unify θ τ τ' = some θ₁ ∧ ∀ s, Sat s θ₁ ↔ Sat s θ') := by
  refine ⟨fun _ => unify_uni, fun θ' u => ?_⟩
  cases h : unify θ τ τ' with
  | none => exact absurd ⟨θ', u⟩ ((unify_none_iff H).mp h)
  | some θ₁ => exact ⟨θ₁, rfl, fun s => by rw [(unify_uni h).solutions, u.solutions]⟩

/-- there are types that make two types equal exactly when unification accepts them -/
theorem unify_types {τ τ'} : (∃ θ', unify [] τ τ' = some θ') ↔ ∃ s, τ.fill s = τ'.fill s := by
  constructor
  · rintro ⟨θ', h⟩
    have u := unify_uni h
    exact ⟨_, (u.sound (solve_sat (u.wf .nil) fun _ => .tnil)).2⟩
  · rintro ⟨s, h⟩
    obtain ⟨θ', h, _⟩ := unify_complete .nil (fun p hp => by simp at hp) h
    exact ⟨θ', h⟩

/-! ## Inference and checking as functions. The results are a list, since a name can be in ψ more than once -/

/-- c and t₁ ... tₘ, for a term c t₁ ... tₘ -/
def Raw.conArgs : Raw → Option (Ctor × List Raw)
  | .con c => some (c, [])
  | .app a b => a.conArgs.map fun p => (p.1, p.2 ++ [b])
  | _ => none

def Raw.size : Raw → Nat
  | .app a b => a.size + b.size + 1
  | _ => 1

def sizes : List Raw → Nat
  | [] => 0
  | t :: ts => t.size + sizes ts + 1

theorem rapps_snoc (h : Raw) (ts b) : rapps h (ts ++ [b]) = .app (rapps h ts) b := by simp [rapps]

theorem conArgs_eq : ∀ {t : Raw} {c ts}, t.conArgs = some (c, ts) → t = rapps (.con c) ts
  | .con _, _, _, h => by simp only [Raw.conArgs, Option.some.injEq, Prod.mk.injEq] at h; obtain ⟨rfl, rfl⟩ := h; rfl
  | .app a b, c, ts, h => by
    simp only [Raw.conArgs, Option.map_eq_some_iff, Prod.mk.injEq] at h
    obtain ⟨⟨c', ts'⟩, h, rfl, rfl⟩ := h
    rw [rapps_snoc, ← conArgs_eq h]
  | .bv _, _, _, h | .nm _, _, _, h => by simp [Raw.conArgs] at h

theorem conArgs_app {c} : ∀ (ts : List Raw) {h : Raw} {ts'}, h.conArgs = some (c, ts') → (rapps h ts).conArgs = some (c, ts' ++ ts)
  | [], _, _, h => by simpa [rapps] using h
  | t :: ts, h, ts', e => by
    have := conArgs_app (c := c) ts (h := .app h t) (ts' := ts' ++ [t]) (by simp [Raw.conArgs, e])
    simpa [rapps] using this

theorem conArgs_rapps (c ts) : (rapps (.con c) ts).conArgs = some (c, ts) := conArgs_app ts (ts' := []) rfl

theorem size_rapps : ∀ (ts : List Raw) (h : Raw), (rapps h ts).size = h.size + sizes ts
  | [], _ => rfl
  | t :: ts, h => by
    have := size_rapps ts (.app h t)
    simp only [Raw.size] at this; simp only [sizes]
    show (rapps (.app h t) ts).size = _
    omega

section
variable (S : File) (ψ : List (Nat × UT)) (Δ : List UT)

mutual
/-- ψ ; θ ⊢ t ⇒ τ ⊣ θ' -/
def infer (st : St) (t : Raw) : List (ETm × UT × St) :=
  match t with
  | .bv i => match Δ[i]? with
    | some τ => [(.bv i, τ, st)]
    | none => []
  | .nm x =>
    (ψ.filter fun p => p.1 = x).map (fun p => (.cn x p.2, p.2, st)) ++
    match S.sig x with
    | some τ => let τ' := τ.at fun i => .uk (st.next + i); [(.cn x τ', τ', ⟨st.θ, st.next + τ.top⟩)]
    | none => []
  | .con _ => []
  | .app t u => (infer st t).flatMap fun (e, τ, st₁) =>
    match unify st₁.θ τ (.arrow (.uk st₁.next) (.uk (st₁.next + 1))) with
    | some θ₂ => (check ⟨θ₂, st₁.next + 2⟩ u (.uk st₁.next)).map fun (f, st₃) => (.app e f, .uk (st₁.next + 1), st₃)
    | none => []
termination_by 2 * t.size
decreasing_by all_goals (simp only [Raw.size]; omega)
/-- ψ ; θ ⊢ t ⇐ τ ⊣ θ' : (constructor) for c t₁ ... tₘ, (infer) for the other terms -/
def check (st : St) (t : Raw) (τ : UT) : List (ETm × St) :=
  match _h : t.conArgs with
  | some (c, ts) =>
    let σs := ((S.dt c.1).args c.2).map (argU c.1 st.next (S.dt c.1).params)
    let r := UT.data c.1 (news st.next (S.dt c.1).params)
    if c.2 < (S.dt c.1).ctors.length ∧ ts.length ≤ ar S.dt c then
      match unify st.θ (uarrows (σs.drop ts.length) r) τ with
      | some θ₀ => (checkL ⟨θ₀, st.next + (S.dt c.1).params⟩ ts (σs.take ts.length)).map fun (es, st') =>
          (eapps (.con c (uarrows σs r)) es, st')
      | none => []
    else []
  | none => (infer st t).flatMap fun (e, τ', st₁) => match unify st₁.θ τ' τ with
    | some θ₂ => [(e, ⟨θ₂, st₁.next⟩)]
    | none => []
termination_by 2 * t.size + 1
decreasing_by
  · rw [conArgs_eq _h, size_rapps]; simp only [Raw.size]; omega
  · omega
/-- ψ ; θᵢ₋₁ ⊢ tᵢ ⇐ τᵢ ⊣ θᵢ -/
def checkL (st : St) (ts : List Raw) (τs : List UT) : List (List ETm × St) :=
  match ts, τs with
  | [], [] => [([], st)]
  | t :: ts, τ :: τs => (check st t τ).flatMap fun (e, st₁) => (checkL st₁ ts τs).map fun (es, st₂) => (e :: es, st₂)
  | _, _ => []
termination_by 2 * sizes ts + 1
decreasing_by all_goals (simp only [sizes]; omega)
end
end

variable {S : File} {ψ : List (Nat × UT)} {Δ : List UT}

mutual
/-- what the functions accept, the rules accept -/
theorem infer_rules : ∀ (t : Raw) {st e τ st'}, (e, τ, st') ∈ infer S ψ Δ st t → Inf S ψ Δ st t e τ st'
  | .bv i, st, e, τ, st', h => by
    rw [infer] at h; split at h
    · rename_i h'; simp only [List.mem_singleton, Prod.mk.injEq] at h; obtain ⟨rfl, rfl, rfl⟩ := h; exact .bv h'
    · simp at h
  | .nm x, st, e, τ, st', h => by
    rw [infer] at h
    rcases List.mem_append.mp h with h | h
    · simp only [List.mem_map, List.mem_filter, decide_eq_true_eq, Prod.mk.injEq] at h
      obtain ⟨p, ⟨hp, rfl⟩, rfl, rfl, rfl⟩ := h; exact .var hp
    · split at h
      · rename_i h'; simp only [List.mem_singleton, Prod.mk.injEq] at h; obtain ⟨rfl, rfl, rfl⟩ := h; exact .instance h'
      · simp at h
  | .con _, st, e, τ, st', h => by rw [infer] at h; simp at h
  | .app t u, st, e, τ, st', h => by
    rw [infer] at h
    obtain ⟨⟨e₁, τ₁, st₁⟩, h1, h⟩ := List.mem_flatMap.mp h
    dsimp only at h; split at h
    · rename_i h2
      obtain ⟨⟨f, st₃⟩, h3, h⟩ := List.mem_map.mp h
      simp only [Prod.mk.injEq] at h; obtain ⟨rfl, rfl, rfl⟩ := h
      exact .app (infer_rules t h1) (unify_uni h2) (check_rules u h3)
    · simp at h
termination_by t => 2 * t.size
decreasing_by all_goals (simp only [Raw.size]; omega)
theorem check_rules (t : Raw) {st τ e st'} (h : (e, st') ∈ check S ψ Δ st t τ) : Chk S ψ Δ st t e τ st' := by
  rw [check] at h; split at h
  · rename_i c ts hc
    dsimp only at h; split at h
    · rename_i hc'; split at h
      · rename_i h1
        obtain ⟨⟨es, st₁⟩, h2, h⟩ := List.mem_map.mp h
        simp only [Prod.mk.injEq] at h; obtain ⟨rfl, rfl⟩ := h
        have := Chk.constructor ts.length hc'.1 hc'.2 (unify_uni h1) (checkL_rules ts h2)
        rw [conArgs_eq hc]; exact this
      · simp at h
    · simp at h
  · obtain ⟨⟨e₁, τ₁, st₁⟩, h1, h⟩ := List.mem_flatMap.mp h
    dsimp only at h; split at h
    · rename_i h2
      simp only [List.mem_singleton, Prod.mk.injEq] at h; obtain ⟨rfl, rfl⟩ := h
      exact .infer (infer_rules t h1) (unify_uni h2)
    · simp at h
termination_by 2 * t.size + 1
decreasing_by
  · have hc := ‹Raw.conArgs _ = some _›; rw [conArgs_eq hc, size_rapps]; simp only [Raw.size]; omega
  · omega
theorem checkL_rules : ∀ (ts : List Raw) {τs st es st'}, (es, st') ∈ checkL S ψ Δ st ts τs → ChkL S ψ Δ st ts τs es st'
  | [], [], _, _, _, h => by
    rw [checkL] at h; simp only [List.mem_singleton, Prod.mk.injEq] at h; obtain ⟨rfl, rfl⟩ := h; exact .nil
  | t :: ts, τ :: τs, _, _, _, h => by
    rw [checkL] at h
    obtain ⟨⟨e, st₁⟩, h1, h⟩ := List.mem_flatMap.mp h
    obtain ⟨⟨es, st₂⟩, h2, h⟩ := List.mem_map.mp h
    simp only [Prod.mk.injEq] at h; obtain ⟨rfl, rfl⟩ := h
    exact .cons (check_rules t h1) (checkL_rules ts h2)
  | [], _ :: _, _, _, _, h => by simp [checkL] at h
  | _ :: _, [], _, _, _, h => by simp [checkL] at h
termination_by ts => 2 * sizes ts + 1
decreasing_by all_goals (simp only [sizes]; omega)
end

/-! ## New unknowns are new: everything that is found is about the unknowns before `next` -/

/-- the unknowns of τ are before n -/
def UT.lt (n : Nat) (τ : UT) : Prop := ∀ β, τ.U β → β < n

def ETm.lt (n : Nat) : ETm → Prop
  | .cn _ τ | .con _ τ => τ.lt n
  | .app a b => a.lt n ∧ b.lt n
  | _ => True

/-- the solutions have no cycles, and are about unknowns before `next` -/
structure St.OK (st : St) : Prop where
  acyc : SolOK st.θ
  old  : ∀ p ∈ st.θ, p.1 < st.next ∧ p.2.lt st.next

/-- so are the types of the variables -/
structure CtxLt (ψ : List (Nat × UT)) (Δ : List UT) (n : Nat) : Prop where
  names : ∀ p ∈ ψ, p.2.lt n
  bound : ∀ τ ∈ Δ, τ.lt n

theorem UT.lt.mono {n m τ} (h : UT.lt n τ) (hm : n ≤ m) : UT.lt m τ := fun β hb => Nat.lt_of_lt_of_le (h β hb) hm

theorem ETm.lt.mono {n m} (hm : n ≤ m) : ∀ {e : ETm}, e.lt n → e.lt m
  | .bv _, _ => trivial
  | .cn _ _, h | .con _ _, h => UT.lt.mono h hm
  | .app _ _, h => ⟨ETm.lt.mono hm h.1, ETm.lt.mono hm h.2⟩

theorem CtxLt.mono {n m} (h : CtxLt ψ Δ n) (hm : n ≤ m) : CtxLt ψ Δ m := ⟨fun p hp => (h.names p hp).mono hm, fun τ hτ => (h.bound τ hτ).mono hm⟩

theorem lt_uk {n α} (h : α < n) : UT.lt n (.uk α) := fun β (hb : α = β) => hb ▸ h
theorem lt_arrow {n a b} (h : UT.lt n a) (h' : UT.lt n b) : UT.lt n (.arrow a b) := fun β hb => hb.elim (h β) (h' β)

theorem up_none {β} : ∀ {τ : Ty}, ¬ (up τ).U β
  | .arrow _ _ | .tcons _ _ => fun h => h.elim up_none up_none
  | .data _ p => up_none (τ := p)
  | .tv _ | .abs _ | .tnil => id

theorem lt_up (n τ) : UT.lt n (up τ) := fun _ h => (up_none h).elim

theorem at_U {f : Nat → UT} {β} : ∀ {τ : Ty}, (τ.at f).U β → ∃ i, τ.has i ∧ (f i).U β
  | .tv i, h => ⟨i, rfl, h⟩
  | .arrow a b, h | .tcons a b, h => by
    rcases h with h | h
    · obtain ⟨i, h, h'⟩ := at_U h; exact ⟨i, .inl h, h'⟩
    · obtain ⟨i, h, h'⟩ := at_U h; exact ⟨i, .inr h, h'⟩
  | .data _ p, h => at_U (τ := p) h
  | .abs _, h | .tnil, h => h.elim

theorem has_top {i} : ∀ {τ : Ty}, τ.has i → i < τ.top
  | .tv j, h => by have : j = i := h; simp only [Ty.top]; omega
  | .arrow a b, h | .tcons a b, h => by
    simp only [Ty.top]
    rcases h with h | h
    · have := has_top h; omega
    · have := has_top h; omega
  | .data _ p, h => has_top (τ := p) h
  | .abs _, h | .tnil, h => h.elim

theorem news_lt : ∀ k n, UT.lt (n + k) (news n k)
  | 0, _ => fun _ h => h.elim
  | k + 1, n => fun β h => by
    rcases h with h | h
    · have : n = β := h; omega
    · have := news_lt k (n + 1) β h; omega

theorem argU_lt (d n k) (a : Arg) : UT.lt (n + k) (argU d n k a) := by
  cases a with
  | self => exact news_lt k n
  | ty τ =>
    intro β h; obtain ⟨i, _, h⟩ := at_U h
    split at h
    · have : n + i = β := h; omega
    · exact h.elim

theorem uarrows_lt {n} : ∀ {ts : List UT} {r}, (∀ t ∈ ts, UT.lt n t) → UT.lt n r → UT.lt n (uarrows ts r)
  | [], _, _, h => h
  | _ :: _, _, h, hr => lt_arrow (h _ (.head _)) (uarrows_lt (fun u hu => h u (.tail _ hu)) hr)

theorem eapps_lt {n} : ∀ {es : List ETm} {h : ETm}, h.lt n → (∀ e ∈ es, e.lt n) → (eapps h es).lt n
  | [], _, h, _ => h
  | e :: es, h, hh, he => eapps_lt (es := es) (h := .app h e) ⟨hh, he e (.head _)⟩ fun u hu => he u (.tail _ hu)

theorem app_lt {n} : ∀ {θ : Sol}, (∀ p ∈ θ, p.1 < n ∧ p.2.lt n) → ∀ {τ}, UT.lt n τ → UT.lt n (θ.app τ)
  | [], _, _, h => h
  | (α, σ) :: θ, h, τ, hτ => fun β hb => by
    rcases U_set hb with ⟨hb, _⟩ | hb
    · exact app_lt (fun p hp => h p (.tail _ hp)) hτ β hb
    · exact (h (α, σ) (.head _)).2 β hb

theorem Uni.old {θ τ τ' θ' n} (h : Uni θ τ τ' θ') : (∀ p ∈ θ, p.1 < n ∧ p.2.lt n) → UT.lt n τ → UT.lt n τ' → ∀ p ∈ θ', p.1 < n ∧ p.2.lt n := by
  have cons : ∀ {θ : Sol} {α σ}, (∀ p ∈ θ, p.1 < n ∧ p.2.lt n) → α < n → UT.lt n σ → ∀ p ∈ (α, σ) :: θ, p.1 < n ∧ p.2.lt n := by
    intro θ α σ h h1 h2 p hp
    rcases List.mem_cons.mp hp with rfl | hp
    · exact ⟨h1, h2⟩
    · exact h p hp
  induction h with
  | same => exact fun h _ _ => h
  | solveL e _ => exact fun h h1 h2 => cons h (app_lt h h1 _ (by rw [e]; rfl)) (app_lt h h2)
  | solveR e _ => exact fun h h1 h2 => cons h (app_lt h h2 _ (by rw [e]; rfl)) (app_lt h h1)
  | arrow e e' _ _ ih1 ih2 | cons e e' _ _ ih1 ih2 =>
    intro h h1 h2
    have h1 := app_lt h h1; have h2 := app_lt h h2
    rw [e] at h1; rw [e'] at h2
    exact ih2 (ih1 h (fun β hb => h1 β (.inl hb)) fun β hb => h2 β (.inl hb)) (fun β hb => h1 β (.inr hb)) fun β hb => h2 β (.inr hb)
  | data e e' _ ih =>
    intro h h1 h2
    have h1 := app_lt h h1; have h2 := app_lt h h2
    rw [e] at h1; rw [e'] at h2
    exact ih h h1 h2

theorem St.OK.uni {st : St} {τ τ' θ'} (h : st.OK) (hu : Uni st.θ τ τ' θ') {n} (hn : st.next ≤ n) (h1 : τ.lt n) (h2 : τ'.lt n) :
    St.OK ⟨θ', n⟩ :=
  ⟨hu.wf h.acyc, hu.old (fun p hp => ⟨Nat.lt_of_lt_of_le (h.old p hp).1 hn, (h.old p hp).2.mono hn⟩) h1 h2⟩

mutual
theorem Inf.old : ∀ {st r e τ st'}, Inf S ψ Δ st r e τ st' → st.OK → CtxLt ψ Δ st.next →
    st.next ≤ st'.next ∧ st'.OK ∧ e.lt st'.next ∧ τ.lt st'.next
  | _, _, _, _, _, .bv h, H, hc => ⟨Nat.le_refl _, H, trivial, hc.bound _ (List.mem_of_getElem? h)⟩
  | _, _, _, _, _, .var h, H, hc => ⟨Nat.le_refl _, H, hc.names _ h, hc.names _ h⟩
  | st, _, _, _, _, .instance (τ := τ) h, H, _ => by
    have k : UT.lt (st.next + τ.top) (τ.at fun i => .uk (st.next + i)) := fun β hb => by
      obtain ⟨i, hi, hb⟩ := at_U hb
      have : st.next + i = β := hb
      have := has_top hi; omega
    exact ⟨Nat.le_add_right _ _, ⟨H.acyc, fun p hp =>
      ⟨Nat.lt_of_lt_of_le (H.old p hp).1 (Nat.le_add_right _ _), (H.old p hp).2.mono (Nat.le_add_right _ _)⟩⟩, k, k⟩
  | _, _, _, _, _, .app (st₁ := st₁) h1 hu h2, H, hc => by
    obtain ⟨l1, H1, e1, t1⟩ := h1.old H hc
    have ku : UT.lt (st₁.next + 2) (.uk st₁.next) := lt_uk (by omega)
    have kv : UT.lt (st₁.next + 2) (.uk (st₁.next + 1)) := lt_uk (by omega)
    have H2 := H1.uni hu (n := st₁.next + 2) (by omega) (t1.mono (by omega)) (lt_arrow ku kv)
    obtain ⟨l3, H3, e3⟩ := h2.old H2 (hc.mono (Nat.le_trans l1 (Nat.le_add_right _ 2))) ku
    have l3 : st₁.next + 2 ≤ _ := l3
    exact ⟨by omega, H3, ⟨e1.mono (by omega), e3⟩, kv.mono l3⟩
  | st, _, _, _, _, .con (c := c) _ _ hl, H, hc => by
    have ha : ∀ τ ∈ ((S.dt c.1).args c.2).map (argU c.1 st.next 0), τ.lt st.next := fun τ hτ => by
      obtain ⟨a, _, rfl⟩ := List.mem_map.mp hτ; exact argU_lt _ _ 0 a
    obtain ⟨l, H', he⟩ := hl.old H hc ha
    have hr : ∀ n, UT.lt n (.data c.1 .tnil) := fun _ _ h => False.elim h
    exact ⟨l, H', eapps_lt ((uarrows_lt ha (hr _)).mono l) he, hr _⟩
theorem Chk.old : ∀ {st r e τ st'}, Chk S ψ Δ st r e τ st' → st.OK → CtxLt ψ Δ st.next → τ.lt st.next →
    st.next ≤ st'.next ∧ st'.OK ∧ e.lt st'.next
  | _, _, _, _, _, .infer h hu, H, hc, ht => by
    obtain ⟨l1, H1, e1, t1⟩ := h.old H hc
    exact ⟨l1, H1.uni hu (Nat.le_refl _) t1 (ht.mono l1), e1⟩
  | st, _, _, _, _, .constructor (c := c) m _ _ hu hl, H, hc, ht => by
    have ha : ∀ τ ∈ ((S.dt c.1).args c.2).map (argU c.1 st.next (S.dt c.1).params), τ.lt (st.next + (S.dt c.1).params) := fun τ hτ => by
      obtain ⟨a, _, rfl⟩ := List.mem_map.mp hτ; exact argU_lt _ _ _ a
    have hn : UT.lt (st.next + (S.dt c.1).params) (.data c.1 (news st.next (S.dt c.1).params)) := news_lt _ _
    have H0 := H.uni hu (Nat.le_add_right _ (S.dt c.1).params) (uarrows_lt (fun t h => ha t (List.mem_of_mem_drop h)) hn)
      (ht.mono (Nat.le_add_right _ _))
    obtain ⟨l, H', he⟩ := hl.old H0 (hc.mono (Nat.le_add_right _ _)) fun t h => ha t (List.mem_of_mem_take h)
    exact ⟨Nat.le_trans (Nat.le_add_right _ _) l, H', eapps_lt ((uarrows_lt ha hn).mono l) he⟩
theorem ChkL.old : ∀ {st rs τs es st'}, ChkL S ψ Δ st rs τs es st' → st.OK → CtxLt ψ Δ st.next → (∀ τ ∈ τs, τ.lt st.next) →
    st.next ≤ st'.next ∧ st'.OK ∧ ∀ e ∈ es, e.lt st'.next
  | _, _, _, _, _, .nil, H, _, _ => ⟨Nat.le_refl _, H, fun _ h => by simp at h⟩
  | _, _, _, _, _, .cons h hl, H, hc, ht => by
    obtain ⟨l1, H1, e1⟩ := h.old H hc (ht _ (.head _))
    obtain ⟨l2, H2, e2⟩ := hl.old H1 (hc.mono l1) fun t h => (ht t (.tail _ h)).mono l1
    refine ⟨Nat.le_trans l1 l2, H2, fun e he => ?_⟩
    rcases List.mem_cons.mp he with rfl | he
    · exact e1.mono l2
    · exact e2 e he
end

/-! ## Inference and checking are complete -/

theorem ETm.fill_congr {s s' : Nat → Ty} {n} (h : ∀ i, i < n → s' i = s i) : ∀ {e : ETm}, e.lt n → e.fill s' = e.fill s
  | .bv _, _ => rfl
  | .cn _ _, he | .con _ _, he => by simp only [ETm.fill]; rw [YUP.Ext.fill_congr fun β hb => h β (he β hb)]
  | .app a b, he => by simp only [ETm.fill, ETm.fill_congr h he.1, ETm.fill_congr h he.2]

theorem fill_lt {s s' : Nat → Ty} {n τ} (h : ∀ i, i < n → s' i = s i) (ht : UT.lt n τ) : τ.fill s' = τ.fill s := fill_congr fun β hb => h β (ht β hb)

theorem CtxLt.fillC {s s' : Nat → Ty} {n} (hc : CtxLt ψ Δ n) (h : ∀ i, i < n → s' i = s i) : fillC s' ψ = fillC s ψ :=
  List.map_congr_left fun p hp => by rw [fill_lt h (hc.names p hp)]

theorem CtxLt.fillD {s s' : Nat → Ty} {n} (hc : CtxLt ψ Δ n) (h : ∀ i, i < n → s' i = s i) : Δ.map (UT.fill s') = Δ.map (UT.fill s) :=
  List.map_congr_left fun p hp => fill_lt h (hc.bound p hp)

theorem Sat.old {st : St} {s s' : Nat → Ty} (H : st.OK) (hs : Sat s st.θ) (h : ∀ i, i < st.next → s' i = s i) : Sat s' st.θ :=
  fun p hp => by rw [h _ (H.old p hp).1, fill_lt h (H.old p hp).2]; exact hs p hp

/-- Δ, Σ and the types of the variables are well formed -/
structure CtxTy (S : File) (ψ : List (Nat × Ty)) (Δ : List Ty) : Prop where
  sig   : S.SigOK
  names : ∀ p ∈ ψ, S.type p.2
  bound : ∀ τ ∈ Δ, S.type τ

/-- the type of a term is a type -/
theorem Tp.type {ψ : List (Nat × Ty)} {Δ : List Ty} {t τ} (hc : CtxTy S ψ Δ) (h : Tp S ψ Δ t τ) : S.type τ := by
  induction h with
  | bv h => exact hc.bound _ (List.mem_of_getElem? h)
  | var h => exact hc.names _ h
  | inst σ h hσ => exact (hc.sig.sig _ _ h).subst fun i _ => hσ i
  | con h => exact h.type hc.sig.decls
  | app _ _ iha _ => cases iha; assumption

/-- s' gives the same types as s to the unknowns before `next`, and is a solution of the new θ.
    If the types of s are well formed, so are those of s' -/
structure Goes (S : File) (ψ : List (Nat × UT)) (Δ : List UT) (st : St) (s : Nat → Ty) (st' : St) (s' : Nat → Ty) : Prop where
  keeps : ∀ i, i < st.next → s' i = s i
  sat   : Sat s' st'.θ
  tys   : CtxTy S (fillC s ψ) (Δ.map (UT.fill s)) → Tys S s → Tys S s'

theorem raw_not_con : ∀ {t : Tm}, ¬ t.isCon → t.raw.conArgs = none
  | .bv _, _ | .cn _ _, _ => rfl
  | .con _ _, h => absurd trivial h
  | .app a _, h => by simp only [Tm.raw, Raw.conArgs, raw_not_con (t := a) h, Option.map_none]

theorem apps_snoc (h : Tm) (ts b) : apps h (ts ++ [b]) = .app (apps h ts) b := by simp [apps]

theorem isCon_apps : ∀ {t : Tm}, t.isCon → ∃ c τ ts, t = apps (.con c τ) ts
  | .con c τ, _ => ⟨c, τ, [], rfl⟩
  | .app a b, h => by
    obtain ⟨c, τ, ts, rfl⟩ := isCon_apps (t := a) h; exact ⟨c, τ, ts ++ [b], (apps_snoc _ _ _).symm⟩
  | .bv _, h | .cn _ _, h => h.elim

theorem tp_apps_inv {ψ : List (Nat × Ty)} {Δ : List Ty} {ρ} : ∀ {ts : List Tm} {h : Tm}, Tp S ψ Δ (apps h ts) ρ →
    ∃ τs, Tp S ψ Δ h (arrows τs ρ) ∧ TpL S ψ Δ ts τs
  | [], _, h => ⟨[], h, .nil⟩
  | t :: ts, h, H => by
    obtain ⟨τs, h1, h2⟩ := tp_apps_inv (ts := ts) (h := .app h t) H
    cases h1 with | app ha hb => exact ⟨_ :: τs, ha, .cons hb h2⟩

theorem TpL.length {ψ : List (Nat × Ty)} {Δ : List Ty} {ts τs} (h : TpL S ψ Δ ts τs) : ts.length = τs.length := by
  induction h with
  | nil => rfl
  | cons _ _ ih => simp [ih]

theorem arrows_prefix {d p ρ} : ∀ {as τs : List Ty}, arrows as (.data d p) = arrows τs ρ →
    τs.length ≤ as.length ∧ τs = as.take τs.length ∧ ρ = arrows (as.drop τs.length) (.data d p)
  | _, [], h => ⟨Nat.zero_le _, by simp, by simpa [arrows] using h.symm⟩
  | [], _ :: _, h => by simp [arrows] at h
  | a :: as, τ :: τs, h => by
    simp only [arrows, Ty.arrow.injEq] at h
    obtain ⟨h1, h2, h3⟩ := arrows_prefix h.2
    refine ⟨Nat.succ_le_succ h1, ?_, by simpa using h3⟩
    simp only [List.length_cons, List.take_succ_cons]; rw [← h2, h.1]

/-- **A constructor has at most ar(c) arguments** in a typed term, so (constructor) is the only rule that these terms need -/
theorem con_typed_args {ψ : List (Nat × Ty)} {Δ : List Ty} {c τ ts ρ} (h : Tp S ψ Δ (apps (.con c τ) ts) ρ) :
    c.2 < (S.dt c.1).ctors.length ∧ ts.length ≤ ar S.dt c ∧ ∃ p : Ty, TysOK S.dt (fun _ => True) (fun _ => True) p (S.dt c.1).params ∧
      τ = arrows (cargs S.dt c.1 c.2 p) (.data c.1 p) ∧ ρ = arrows ((cargs S.dt c.1 c.2 p).drop ts.length) (.data c.1 p) ∧
      TpL S ψ Δ ts ((cargs S.dt c.1 c.2 p).take ts.length) := by
  obtain ⟨τs, h1, h2⟩ := tp_apps_inv h
  generalize e : arrows τs ρ = σ at h1
  cases h1 with | con h1 =>
  obtain ⟨hc, p, hp, e'⟩ := h1
  obtain ⟨l1, l2, l3⟩ := arrows_prefix (e.trans e').symm
  rw [← h2.length] at l1 l2 l3
  exact ⟨hc, by simpa [cargs, ar] using l1, p, hp, e', l3, l2 ▸ h2⟩

theorem fill_news {s : Nat → Ty} : ∀ {p : Ty} {k n}, p.len k → (∀ i, i < k → s (n + i) = p.nth i) → (news n k).fill s = p
  | .tnil, 0, _, _, _ => rfl
  | .tcons p q, k + 1, n, hl, h => by
    simp only [news, UT.fill]
    rw [show s n = p from h 0 (Nat.succ_pos k), fill_news (p := q) (k := k) (n := n + 1) hl fun i hi => by
      rw [show n + 1 + i = n + (i + 1) by omega]; exact h (i + 1) (Nat.succ_lt_succ hi)]

mutual
/-- a typed term whose first symbol is not a constructor is inferred, with a type that has the given one as an instance -/
theorem infer_complete : ∀ (t : Tm) {st s ρ}, ¬ t.isCon → st.OK → CtxLt ψ Δ st.next → Sat s st.θ →
    Tp S (fillC s ψ) (Δ.map (UT.fill s)) t ρ →
    ∃ e τ st' s', (e, τ, st') ∈ infer S ψ Δ st t.raw ∧ Goes S ψ Δ st s st' s' ∧ e.fill s' = t ∧ τ.fill s' = ρ
  | .bv i, st, s, ρ, _, H, hc, hs, h => by
    cases h with | bv h =>
    rw [List.getElem?_map, Option.map_eq_some_iff] at h
    obtain ⟨τ, h, rfl⟩ := h
    exact ⟨.bv i, τ, st, s, by simp [Tm.raw, infer, h], ⟨fun _ _ => rfl, hs, fun _ h => h⟩, rfl, rfl⟩
  | .cn x τ, st, s, ρ, _, H, hc, hs, h => by
    obtain rfl := h.cn_ty
    generalize e : Tm.cn x ρ = t at h
    cases h with
    | var h =>
      simp only [Tm.cn.injEq] at e; obtain ⟨rfl, _⟩ := e
      obtain ⟨p, hp, h⟩ := List.mem_map.mp h
      simp only [Prod.mk.injEq] at h; obtain ⟨rfl, rfl⟩ := h
      refine ⟨.cn p.1 p.2, p.2, st, s, ?_, ⟨fun _ _ => rfl, hs, fun _ h => h⟩, rfl, rfl⟩
      rw [Tm.raw, infer]; exact List.mem_append_left _ (List.mem_map.mpr ⟨p, by simp [hp], rfl⟩)
    | inst σ h hσ =>
      rename_i τ _
      simp only [Tm.cn.injEq] at e; obtain ⟨rfl, _⟩ := e
      let s' : Nat → Ty := fun i => if i < st.next then s i else σ (i - st.next)
      have k : ∀ i, i < st.next → s' i = s i := fun i hi => by simp [s', hi]
      have e : (τ.at fun i => .uk (st.next + i)).fill s' = τ.subst σ := by
        rw [fill_at]; exact subst_congr _ fun i _ => by simp [s', UT.fill, show ¬ st.next + i < st.next by omega]
      refine ⟨.cn x (τ.at fun i => .uk (st.next + i)), _, ⟨st.θ, st.next + τ.top⟩, s', ?_, ⟨k, fun p hp => Sat.old H hs k p hp, fun _ hw i => ?_⟩, ?_, e⟩
      · rw [Tm.raw, infer, h]; exact List.mem_append_right _ (.head _)
      · by_cases hi : i < st.next
        · simp only [s', hi, ite_true]; exact hw i
        · simp only [s', hi, ite_false]; exact hσ _
      · simp only [ETm.fill, e]
    | _ => simp at e
  | .con _ _, _, _, _, h, _, _, _, _ => absurd trivial h
  | .app a b, st, s, ρ, hn, H, hc, hs, h => by
    cases h with | @app _ _ σ _ ha hb =>
    obtain ⟨e₁, τ₁, st₁, s₁, m1, g1, f1, t1⟩ := infer_complete a hn H hc hs ha
    obtain ⟨l1, H1, le1, lt1⟩ := (infer_rules _ m1).old H hc
    let s₂ : Nat → Ty := fun i => if i = st₁.next then σ else if i = st₁.next + 1 then ρ else s₁ i
    have k : ∀ i, i < st₁.next → s₂ i = s₁ i := fun i hi => by
      simp [s₂, show i ≠ st₁.next by omega, show i ≠ st₁.next + 1 by omega]
    have eσ : s₂ st₁.next = σ := by simp [s₂]
    have eρ : s₂ (st₁.next + 1) = ρ := by simp [s₂]
    obtain ⟨θ₂, u, hs2⟩ := unify_complete H1.acyc (Sat.old H1 g1.sat k) (τ := τ₁) (τ' := .arrow (.uk st₁.next) (.uk (st₁.next + 1)))
      (by rw [fill_lt k lt1, t1]; simp only [UT.fill, eσ, eρ])
    have ku : UT.lt (st₁.next + 2) (.uk st₁.next) := lt_uk (by omega)
    have H2 := H1.uni (unify_uni u) (n := st₁.next + 2) (by omega) (lt1.mono (by omega)) (lt_arrow ku (lt_uk (by omega)))
    have k2 : ∀ i, i < st.next → s₂ i = s i := fun i hi => (k i (by omega)).trans (g1.keeps i hi)
    have hc2 : CtxLt ψ Δ (st₁.next + 2) := hc.mono (by omega)
    obtain ⟨f, st₃, s₃, m3, g3, f3⟩ := check_complete b (τ := .uk st₁.next) (st := ⟨θ₂, st₁.next + 2⟩) (s := s₂) H2 hc2 hs2 ku
      (by rw [hc.fillC k2, hc.fillD k2]; simp only [UT.fill, eσ]; exact hb)
    have k3 : ∀ i, i < st₁.next + 2 → s₃ i = s₂ i := g3.keeps
    refine ⟨.app e₁ f, .uk (st₁.next + 1), st₃, s₃, ?_, ⟨fun i hi => (k3 i (by omega)).trans (k2 i hi), g3.sat, fun hy hw => ?_⟩, ?_, ?_⟩
    · rw [Tm.raw, infer]
      refine List.mem_flatMap.mpr ⟨_, m1, ?_⟩
      dsimp only; rw [u]; exact List.mem_map.mpr ⟨_, m3, rfl⟩
    · refine g3.tys (by rw [hc.fillC k2, hc.fillD k2]; exact hy) fun i => ?_
      have hw1 := g1.tys hy hw
      simp only [s₂]; split
      · exact hb.type hy
      · split
        · exact (Tp.app ha hb).type hy
        · exact hw1 i
    · simp only [ETm.fill, f3]
      rw [ETm.fill_congr (fun i hi => (k3 i (by omega)).trans (k i hi)) le1, f1]
    · simp only [UT.fill]; rw [k3 _ (by omega), eρ]
termination_by t => 2 * t.raw.size
decreasing_by all_goals (simp only [Tm.raw, Raw.size]; omega)
/-- **Checking is complete.** If types s for the unknowns make t of type τ, then t ⇐ τ is accepted, and what is found has the given
    typing as an instance: some s' agrees with s on the unknowns that were there, solves θ', and gives t -/
theorem check_complete (t : Tm) {st s τ} (H : st.OK) (hc : CtxLt ψ Δ st.next) (hs : Sat s st.θ) (ht : τ.lt st.next)
    (h : Tp S (fillC s ψ) (Δ.map (UT.fill s)) t (τ.fill s)) :
    ∃ e st' s', (e, st') ∈ check S ψ Δ st t.raw τ ∧ Goes S ψ Δ st s st' s' ∧ e.fill s' = t := by
  by_cases hn : t.isCon
  · obtain ⟨c, σ, ts, et⟩ := isCon_apps hn
    have hsz : sizes (ts.map Tm.raw) < t.raw.size := by rw [et, raw_apps, size_rapps]; simp only [Tm.raw, Raw.size]; omega
    rw [et] at h ⊢
    obtain ⟨hi, hl, p, hp, rfl, e, hts⟩ := con_typed_args h
    let k := (S.dt c.1).params
    let s₁ : Nat → Ty := fun i => if st.next ≤ i ∧ i < st.next + k then p.nth (i - st.next) else s i
    have k1 : ∀ i, i < st.next → s₁ i = s i := fun i hi => by simp [s₁, show ¬ st.next ≤ i by omega]
    have en : (news st.next k).fill s₁ = p := fill_news hp.len fun i hi => by simp [s₁, hi]
    have ea : (((S.dt c.1).args c.2).map (argU c.1 st.next k)).map (UT.fill s₁) = cargs S.dt c.1 c.2 p := by rw [fill_args, en]
    obtain ⟨θ₀, u, hs1⟩ := unify_complete H.acyc (Sat.old H hs k1) (τ := uarrows ((((S.dt c.1).args c.2).map (argU c.1 st.next k)).drop ts.length)
      (.data c.1 (news st.next k))) (τ' := τ) (by
        rw [fill_uarrows, List.map_drop, ea, fill_lt k1 ht, e]; simp only [UT.fill, en])
    have ha : ∀ τ ∈ ((S.dt c.1).args c.2).map (argU c.1 st.next k), τ.lt (st.next + k) := fun τ hτ => by
      obtain ⟨a, _, rfl⟩ := List.mem_map.mp hτ; exact argU_lt _ _ _ a
    have hr : UT.lt (st.next + k) (.data c.1 (news st.next k)) := news_lt _ _
    have H0 := H.uni (unify_uni u) (Nat.le_add_right _ k) (uarrows_lt (fun t h => ha t (List.mem_of_mem_drop h)) hr)
      (ht.mono (Nat.le_add_right _ _))
    obtain ⟨es, st', s', m, g, f⟩ := checkL_complete ts (st := ⟨θ₀, st.next + k⟩) (s := s₁)
      (τs := (((S.dt c.1).args c.2).map (argU c.1 st.next k)).take ts.length) H0 (hc.mono (Nat.le_add_right _ _)) hs1
      (fun t h => ha t (List.mem_of_mem_take h)) (by rw [hc.fillC k1, hc.fillD k1, List.map_take, ea]; exact hts)
    have k' : ∀ i, i < st.next + k → s' i = s₁ i := g.keeps
    refine ⟨eapps (.con c (uarrows (((S.dt c.1).args c.2).map (argU c.1 st.next k)) (.data c.1 (news st.next k)))) es, st', s', ?_,
      ⟨fun i hi => (k' i (by omega)).trans (k1 i hi), g.sat, fun hy hw => ?_⟩, ?_⟩
    · rw [raw_apps, check]; split
      · rename_i h'
        rw [Tm.raw, conArgs_rapps] at h'
        simp only [Option.some.injEq, Prod.mk.injEq] at h'; obtain ⟨rfl, rfl⟩ := h'
        simp only [List.length_map, hi, hl, true_and, ite_true]
        rw [show unify st.θ _ τ = some θ₀ from u]
        exact List.mem_map.mpr ⟨_, m, rfl⟩
      · rename_i h'; rw [Tm.raw, conArgs_rapps] at h'; simp at h'
    · refine g.tys (by rw [hc.fillC k1, hc.fillD k1]; exact hy) fun i => ?_
      simp only [s₁]; split
      · exact hp.nth _ (by omega)
      · exact hw i
    · rw [fill_eapps, f]; simp only [ETm.fill]
      rw [fill_lt k' (uarrows_lt ha hr), fill_uarrows, ea]; simp only [UT.fill, en]
  · obtain ⟨e, τ₁, st₁, s₁, m, g, f, t1⟩ := infer_complete t hn H hc hs h
    obtain ⟨l1, H1, le1, lt1⟩ := (infer_rules _ m).old H hc
    obtain ⟨θ₂, u, hs2⟩ := unify_complete H1.acyc g.sat (τ := τ₁) (τ' := τ) (by rw [t1, fill_lt g.keeps ht])
    refine ⟨e, ⟨θ₂, st₁.next⟩, s₁, ?_, ⟨g.keeps, hs2, g.tys⟩, f⟩
    rw [check]; split
    · rename_i h'; rw [raw_not_con hn] at h'; simp at h'
    · refine List.mem_flatMap.mpr ⟨_, m, ?_⟩
      dsimp only; rw [u]; exact .head _
termination_by 2 * t.raw.size + 1
decreasing_by all_goals omega
theorem checkL_complete : ∀ (ts : List Tm) {τs st s}, st.OK → CtxLt ψ Δ st.next → Sat s st.θ → (∀ τ ∈ τs, τ.lt st.next) →
    TpL S (fillC s ψ) (Δ.map (UT.fill s)) ts (τs.map (UT.fill s)) →
    ∃ es st' s', (es, st') ∈ checkL S ψ Δ st (ts.map Tm.raw) τs ∧ Goes S ψ Δ st s st' s' ∧ es.map (ETm.fill s') = ts
  | [], [], st, s, _, _, hs, _, _ => ⟨[], st, s, by simp [checkL], ⟨fun _ _ => rfl, hs, fun _ h => h⟩, rfl⟩
  | t :: ts, τ :: τs, st, s, H, hc, hs, hl, h => by
    cases h with | cons h1 h2 =>
    obtain ⟨e, st₁, s₁, m1, g1, f1⟩ := check_complete t H hc hs (hl _ (.head _)) h1
    obtain ⟨l1, H1, le1⟩ := (check_rules _ m1).old H hc (hl _ (.head _))
    have hl2 : ∀ τ ∈ τs, τ.lt st₁.next := fun t h => (hl t (.tail _ h)).mono l1
    obtain ⟨es, st₂, s₂, m2, g2, f2⟩ := checkL_complete ts (s := s₁) H1 (hc.mono l1) g1.sat hl2
      (by rw [hc.fillC g1.keeps, hc.fillD g1.keeps, List.map_congr_left fun t h => fill_lt g1.keeps (hl t (.tail _ h))]; exact h2)
    refine ⟨e :: es, st₂, s₂, ?_, ⟨fun i hi => (g2.keeps i (by omega)).trans (g1.keeps i hi), g2.sat, fun hy hw => ?_⟩, ?_⟩
    · rw [List.map_cons, checkL]
      exact List.mem_flatMap.mpr ⟨_, m1, List.mem_map.mpr ⟨_, m2, rfl⟩⟩
    · exact g2.tys (by rw [hc.fillC g1.keeps, hc.fillD g1.keeps]; exact hy) (g1.tys hy hw)
    · rw [List.map_cons, f2, ETm.fill_congr g2.keeps le1, f1]
  | [], _ :: _, _, _, _, _, _, _, h | _ :: _, [], _, _, _, _, _, _, h => by cases h
termination_by ts => 2 * sizes (ts.map Tm.raw) + 1
decreasing_by all_goals (simp only [List.map_cons, sizes]; omega)
end

/-! ## Propositions -/

/-- a proposition without the types of its names and constructors; the types of =, ∀ and ∃ are written -/
def F.raw : F → RF
  | .top => .top
  | .bot => .bot
  | .and a b => .and a.raw b.raw
  | .or a b => .or a.raw b.raw
  | .imp a b => .imp a.raw b.raw
  | .eq t u τ => .eq t.raw u.raw τ
  | .all τ a => .all τ a.raw
  | .ex τ a => .ex τ a.raw
  | .pv P => .pv P
  | .pb i => .pb i
  | .allP a => .allP a.raw
  | .tp t => .tp t.raw

/-- Δ ; ā ⊢ τ type, and the same for a list of n types, are decidable -/
def decTy (dt : Nat → Decl) : (τ : Ty) → Decidable (TyOK dt (fun _ => True) (fun _ => True) τ) ×
    ((n : Nat) → Decidable (TysOK dt (fun _ => True) (fun _ => True) τ n))
  | .tv _ => (isTrue (.tv trivial), fun _ => isFalse (by rintro ⟨⟩))
  | .abs _ => (isTrue .abs, fun _ => isFalse (by rintro ⟨⟩))
  | .arrow a b =>
    (match (decTy dt a).1, (decTy dt b).1 with
      | isTrue h, isTrue h' => isTrue (.arrow h h')
      | isFalse h, _ => isFalse (by rintro ⟨⟩; exact h ‹_›)
      | _, isFalse h => isFalse (by rintro ⟨⟩; exact h ‹_›), fun _ => isFalse (by rintro ⟨⟩))
  | .data d p =>
    (match (decTy dt p).2 (dt d).params with
      | isTrue h => isTrue (.data trivial h)
      | isFalse h => isFalse (by rintro ⟨⟩; exact h ‹_›), fun _ => isFalse (by rintro ⟨⟩))
  | .tnil => (isFalse (by rintro ⟨⟩), fun | 0 => isTrue .nil | _ + 1 => isFalse (by rintro ⟨⟩))
  | .tcons a b => (isFalse (by rintro ⟨⟩), fun
    | 0 => isFalse (by rintro ⟨⟩)
    | n + 1 => match (decTy dt a).1, (decTy dt b).2 n with
      | isTrue h, isTrue h' => isTrue (.cons h h')
      | isFalse h, _ => isFalse (by rintro ⟨⟩; exact h ‹_›)
      | _, isFalse h => isFalse (by rintro ⟨⟩; exact h ‹_›))

instance (τ : Ty) : Decidable (S.type τ) := (decTy S.dt τ).1

section
variable (S) (ψ) [DecidablePred S.sigP] (φ : List Nat)

/-- ψ ; θ ⊢ A prop ⊣ θ' -/
def checkP (Δ : List UT) (m : Nat) (st : St) : RF → List (EF × St)
  | .top => [(.top, st)]
  | .bot => [(.bot, st)]
  | .and a b => (checkP Δ m st a).flatMap fun (a', st₁) => (checkP Δ m st₁ b).map fun (b', st₂) => (.and a' b', st₂)
  | .or a b => (checkP Δ m st a).flatMap fun (a', st₁) => (checkP Δ m st₁ b).map fun (b', st₂) => (.or a' b', st₂)
  | .imp a b => (checkP Δ m st a).flatMap fun (a', st₁) => (checkP Δ m st₁ b).map fun (b', st₂) => (.imp a' b', st₂)
  | .eq t u τ =>
    if S.type τ then (check S ψ Δ st t (up τ)).flatMap fun (e, st₁) =>
      (check S ψ Δ st₁ u (up τ)).map fun (f, st₂) => (.eq e f (up τ), st₂)
    else []
  | .all τ a => if S.type τ then (checkP (up τ :: Δ) m st a).map fun (a', st₁) => (.all (up τ) a', st₁) else []
  | .ex τ a => if S.type τ then (checkP (up τ :: Δ) m st a).map fun (a', st₁) => (.ex (up τ) a', st₁) else []
  | .pv P => if P ∈ φ ∨ S.sigP P then [(.pv P, st)] else []
  | .pb i => if i < m then [(.pb i, st)] else []
  | .allP a => (checkP Δ (m + 1) st a).map fun (a', st₁) => (.allP a', st₁)
  | .tp t => (check S ψ Δ st t (up .prop)).map fun (e, st₁) => (.tp e, st₁)
end

theorem checkP_rules [DecidablePred S.sigP] {φ} : ∀ (r : RF) {Δ m st a st'}, (a, st') ∈ checkP S ψ φ Δ m st r → ChkP S ψ φ Δ m st r a st' := by
  intro r
  induction r with
  | top | bot => intro Δ m st a st' h; simp only [checkP, List.mem_singleton, Prod.mk.injEq] at h; obtain ⟨rfl, rfl⟩ := h; constructor
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro Δ m st a st' h
    simp only [checkP, List.mem_flatMap, List.mem_map, Prod.mk.injEq] at h
    obtain ⟨p, h1, q, h2, rfl, rfl⟩ := h
    constructor
    · exact iha h1
    · exact ihb h2
  | eq t u τ =>
    intro Δ m st a st' h
    simp only [checkP] at h; split at h
    · rename_i ht
      simp only [List.mem_flatMap, List.mem_map, Prod.mk.injEq] at h
      obtain ⟨p, h1, q, h2, rfl, rfl⟩ := h
      exact .eq ht (check_rules _ h1) (check_rules _ h2)
    · simp at h
  | all τ a ih | ex τ a ih =>
    intro Δ m st a st' h
    simp only [checkP] at h; split at h
    · rename_i ht
      simp only [List.mem_map, Prod.mk.injEq] at h
      obtain ⟨p, h1, rfl, rfl⟩ := h
      constructor
      · exact ht
      · exact ih h1
    · simp at h
  | pv | pb =>
    intro Δ m st a st' h
    simp only [checkP] at h; split at h
    · simp only [List.mem_singleton, Prod.mk.injEq] at h; obtain ⟨rfl, rfl⟩ := h; constructor; assumption
    · simp at h
  | allP a ih =>
    intro Δ m st a st' h
    simp only [checkP, List.mem_map, Prod.mk.injEq] at h
    obtain ⟨p, h1, rfl, rfl⟩ := h; exact .allP (ih h1)
  | tp t =>
    intro Δ m st a st' h
    simp only [checkP, List.mem_map, Prod.mk.injEq] at h
    obtain ⟨p, h1, rfl, rfl⟩ := h; exact .tp (check_rules _ h1)

def EF.lt (n : Nat) : EF → Prop
  | .and a b | .or a b | .imp a b => a.lt n ∧ b.lt n
  | .eq t u τ => t.lt n ∧ u.lt n ∧ τ.lt n
  | .all τ a | .ex τ a => τ.lt n ∧ a.lt n
  | .allP a => a.lt n
  | .tp t => t.lt n
  | _ => True

theorem EF.lt.mono {n m} (hm : n ≤ m) : ∀ {a : EF}, a.lt n → a.lt m
  | .and _ _, h | .or _ _, h | .imp _ _, h => ⟨EF.lt.mono hm h.1, EF.lt.mono hm h.2⟩
  | .eq _ _ _, h => ⟨h.1.mono hm, h.2.1.mono hm, UT.lt.mono h.2.2 hm⟩
  | .all _ _, h | .ex _ _, h => ⟨UT.lt.mono h.1 hm, EF.lt.mono hm h.2⟩
  | .allP a, h => EF.lt.mono (a := a) hm h
  | .tp _, h => ETm.lt.mono hm h
  | .top, _ | .bot, _ | .pv _, _ | .pb _, _ => trivial

theorem EF.fill_congr {s s' : Nat → Ty} {n} (h : ∀ i, i < n → s' i = s i) : ∀ {a : EF}, a.lt n → a.fill s' = a.fill s
  | .and _ _, ha | .or _ _, ha | .imp _ _, ha => by simp only [EF.fill, EF.fill_congr h ha.1, EF.fill_congr h ha.2]
  | .eq _ _ _, ha => by simp only [EF.fill, ETm.fill_congr h ha.1, ETm.fill_congr h ha.2.1, fill_lt h ha.2.2]
  | .all _ _, ha | .ex _ _, ha => by simp only [EF.fill, fill_lt h ha.1, EF.fill_congr h ha.2]
  | .allP a, ha => by simp only [EF.fill, EF.fill_congr (a := a) h ha]
  | .tp _, ha => by simp only [EF.fill, ETm.fill_congr h ha]
  | .top, _ | .bot, _ | .pv _, _ | .pb _, _ => rfl

theorem CtxLt.cons {n τ} (h : CtxLt ψ Δ n) : CtxLt ψ (up τ :: Δ) n :=
  ⟨h.names, fun σ hσ => by
    rcases List.mem_cons.mp hσ with rfl | hσ
    · exact lt_up n τ
    · exact h.bound σ hσ⟩

theorem ChkP.old {φ m st r a st'} (h : ChkP S ψ φ Δ m st r a st') : st.OK → CtxLt ψ Δ st.next →
    st.next ≤ st'.next ∧ st'.OK ∧ a.lt st'.next := by
  induction h with
  | and _ _ ih1 ih2 | or _ _ ih1 ih2 | imp _ _ ih1 ih2 =>
    intro H hc
    obtain ⟨l1, H1, k1⟩ := ih1 H hc
    obtain ⟨l2, H2, k2⟩ := ih2 H1 (hc.mono l1)
    exact ⟨Nat.le_trans l1 l2, H2, k1.mono l2, k2⟩
  | eq _ h1 h2 =>
    intro H hc
    obtain ⟨l1, H1, k1⟩ := h1.old H hc (lt_up _ _)
    obtain ⟨l2, H2, k2⟩ := h2.old H1 (hc.mono l1) (lt_up _ _)
    exact ⟨Nat.le_trans l1 l2, H2, k1.mono l2, k2, lt_up _ _⟩
  | all _ _ ih | ex _ _ ih =>
    intro H hc; obtain ⟨l, H', k⟩ := ih H hc.cons; exact ⟨l, H', lt_up _ _, k⟩
  | allP _ ih => exact ih
  | tp h => exact fun H hc => h.old H hc (lt_up _ _)
  | _ => exact fun H _ => ⟨Nat.le_refl _, H, trivial⟩

/-- **Checking propositions is complete** -/
theorem checkP_complete [DecidablePred S.sigP] {φ} : ∀ (b : F) {Δ m st s}, st.OK → CtxLt ψ Δ st.next → Sat s st.θ →
    Prp S (fillC s ψ) φ (Δ.map (UT.fill s)) m b →
    ∃ a st' s', (a, st') ∈ checkP S ψ φ Δ m st b.raw ∧ Goes S ψ Δ st s st' s' ∧ a.fill s' = b := by
  have two : ∀ {a b : F} {Δ m st s} {c : EF → EF → EF} {d : F → F → F}, (∀ s x y, (c x y).fill s = d (x.fill s) (y.fill s)) →
      st.OK → CtxLt ψ Δ st.next →
      (∃ a' st' s', (a', st') ∈ checkP S ψ φ Δ m st a.raw ∧ Goes S ψ Δ st s st' s' ∧ a'.fill s' = a) →
      (∀ {st s}, st.OK → CtxLt ψ Δ st.next → Sat s st.θ → Prp S (fillC s ψ) φ (Δ.map (UT.fill s)) m b →
        ∃ a' st' s', (a', st') ∈ checkP S ψ φ Δ m st b.raw ∧ Goes S ψ Δ st s st' s' ∧ a'.fill s' = b) →
      Prp S (fillC s ψ) φ (Δ.map (UT.fill s)) m b →
      ∃ a' st' s', (a', st') ∈ ((checkP S ψ φ Δ m st a.raw).flatMap fun (a', st₁) =>
        (checkP S ψ φ Δ m st₁ b.raw).map fun (b', st₂) => (c a' b', st₂)) ∧ Goes S ψ Δ st s st' s' ∧ a'.fill s' = d a b := by
    intro a b Δ m st s c d hf H hc h1 h2 hb
    obtain ⟨a', st₁, s₁, m1, g1, f1⟩ := h1
    obtain ⟨l1, H1, k1⟩ := (checkP_rules _ m1).old H hc
    obtain ⟨b', st₂, s₂, m2, g2, f2⟩ := h2 (s := s₁) H1 (hc.mono l1) g1.sat (by rw [hc.fillC g1.keeps, hc.fillD g1.keeps]; exact hb)
    refine ⟨c a' b', st₂, s₂, List.mem_flatMap.mpr ⟨_, m1, List.mem_map.mpr ⟨_, m2, rfl⟩⟩,
      ⟨fun i hi => (g2.keeps i (by omega)).trans (g1.keeps i hi), g2.sat, fun hy hw => ?_⟩, ?_⟩
    · exact g2.tys (by rw [hc.fillC g1.keeps, hc.fillD g1.keeps]; exact hy) (g1.tys hy hw)
    · rw [hf, f2, EF.fill_congr g2.keeps k1, f1]
  intro b
  induction b with
  | top => exact fun _ _ hs _ => ⟨.top, _, _, .head _, ⟨fun _ _ => rfl, hs, fun _ h => h⟩, rfl⟩
  | bot => exact fun _ _ hs _ => ⟨.bot, _, _, .head _, ⟨fun _ _ => rfl, hs, fun _ h => h⟩, rfl⟩
  | and a b iha ihb =>
    intro Δ m st s H hc hs h; cases h with | and p q =>
    exact two (c := .and) (d := .and) (fun _ _ _ => rfl) H hc (iha H hc hs p) ihb q
  | or a b iha ihb =>
    intro Δ m st s H hc hs h; cases h with | or p q =>
    exact two (c := .or) (d := .or) (fun _ _ _ => rfl) H hc (iha H hc hs p) ihb q
  | imp a b iha ihb =>
    intro Δ m st s H hc hs h; cases h with | imp p q =>
    exact two (c := .imp) (d := .imp) (fun _ _ _ => rfl) H hc (iha H hc hs p) ihb q
  | eq t u τ =>
    intro Δ m st s H hc hs h; cases h with | eq ht p q =>
    obtain ⟨e, st₁, s₁, m1, g1, f1⟩ := check_complete t (τ := up τ) H hc hs (lt_up _ _) (by rw [fill_up]; exact p)
    obtain ⟨l1, H1, k1⟩ := (check_rules _ m1).old H hc (lt_up _ _)
    obtain ⟨f, st₂, s₂, m2, g2, f2⟩ := check_complete u (τ := up τ) (s := s₁) H1 (hc.mono l1) g1.sat (lt_up _ _)
      (by rw [fill_up, hc.fillC g1.keeps, hc.fillD g1.keeps]; exact q)
    refine ⟨.eq e f (up τ), st₂, s₂, ?_, ⟨fun i hi => (g2.keeps i (by omega)).trans (g1.keeps i hi), g2.sat, fun hy hw => ?_⟩, ?_⟩
    · simp only [F.raw, checkP, ht, ite_true]
      exact List.mem_flatMap.mpr ⟨_, m1, List.mem_map.mpr ⟨_, m2, rfl⟩⟩
    · exact g2.tys (by rw [hc.fillC g1.keeps, hc.fillD g1.keeps]; exact hy) (g1.tys hy hw)
    · simp only [EF.fill, fill_up, f2]; rw [ETm.fill_congr g2.keeps k1, f1]
  | all τ a ih =>
    intro Δ m st s H hc hs h; cases h with | all ht p =>
    obtain ⟨a', st₁, s₁, m1, g1, f1⟩ := ih (Δ := up τ :: Δ) H hc.cons hs (by rw [List.map_cons, fill_up]; exact p)
    refine ⟨.all (up τ) a', st₁, s₁, ?_, ⟨g1.keeps, g1.sat, fun hy hw => ?_⟩, ?_⟩
    · simp only [F.raw, checkP, ht, ite_true]; exact List.mem_map.mpr ⟨_, m1, rfl⟩
    · refine g1.tys ⟨hy.sig, hy.names, fun σ hσ => ?_⟩ hw
      rw [List.map_cons, fill_up] at hσ
      rcases List.mem_cons.mp hσ with rfl | hσ
      · exact ht
      · exact hy.bound σ hσ
    · simp only [EF.fill, fill_up, f1]
  | ex τ a ih =>
    intro Δ m st s H hc hs h; cases h with | ex ht p =>
    obtain ⟨a', st₁, s₁, m1, g1, f1⟩ := ih (Δ := up τ :: Δ) H hc.cons hs (by rw [List.map_cons, fill_up]; exact p)
    refine ⟨.ex (up τ) a', st₁, s₁, ?_, ⟨g1.keeps, g1.sat, fun hy hw => ?_⟩, ?_⟩
    · simp only [F.raw, checkP, ht, ite_true]; exact List.mem_map.mpr ⟨_, m1, rfl⟩
    · refine g1.tys ⟨hy.sig, hy.names, fun σ hσ => ?_⟩ hw
      rw [List.map_cons, fill_up] at hσ
      rcases List.mem_cons.mp hσ with rfl | hσ
      · exact ht
      · exact hy.bound σ hσ
    · simp only [EF.fill, fill_up, f1]
  | pv P =>
    intro Δ m st s H hc hs h; cases h with | pv h =>
    exact ⟨.pv P, st, s, by simp [F.raw, checkP, h], ⟨fun _ _ => rfl, hs, fun _ h => h⟩, rfl⟩
  | pb i =>
    intro Δ m st s H hc hs h; cases h with | pb h =>
    exact ⟨.pb i, st, s, by simp [F.raw, checkP, h], ⟨fun _ _ => rfl, hs, fun _ h => h⟩, rfl⟩
  | allP a ih =>
    intro Δ m st s H hc hs h; cases h with | allP p =>
    obtain ⟨a', st₁, s₁, m1, g1, f1⟩ := ih H hc hs p
    exact ⟨.allP a', st₁, s₁, List.mem_map.mpr ⟨_, m1, rfl⟩, g1, by simp only [EF.fill, f1]⟩
  | tp t =>
    intro Δ m st s H hc hs h; cases h with | tp p =>
    obtain ⟨e, st₁, s₁, m1, g1, f1⟩ := check_complete t (τ := up .prop) H hc hs (lt_up _ _) (by rw [fill_up]; exact p)
    exact ⟨.tp e, st₁, s₁, List.mem_map.mpr ⟨_, m1, rfl⟩, g1, by simp only [EF.fill, f1]⟩

theorem ChkP.same (s) {φ m st r a st'} (h : ChkP S ψ φ Δ m st r a st') : (a.fill s).raw = r := by
  induction h with
  | and _ _ ih1 ih2 | or _ _ ih1 ih2 | imp _ _ ih1 ih2 => simp only [EF.fill, F.raw, ih1, ih2]
  | eq _ h1 h2 => simp only [EF.fill, F.raw, h1.same s, h2.same s, fill_up]
  | all _ _ ih | ex _ _ ih => simp only [EF.fill, F.raw, ih, fill_up]
  | allP _ ih => simp only [EF.fill, F.raw, ih]
  | tp h => simp only [EF.fill, F.raw, h.same s]
  | _ => rfl

/-! ## There are types exactly when the rules find them, and this can be decided -/

/-- what the rules start from: well-formed types, and unknowns before `next` -/
structure Ready (S : File) (ψ : List (Nat × UT)) (Δ : List UT) (st : St) : Prop where
  sig   : S.SigOK
  names : ∀ p ∈ ψ, p.2.ok S
  bound : ∀ τ ∈ Δ, τ.ok S
  tys   : SolTy S st.θ
  ok    : st.OK
  old   : CtxLt ψ Δ st.next

/-- **The types of a term**: t ⇐ τ is accepted exactly when types for the unknowns and for the names and constructors of t
    make it of type τ -/
theorem check_iff {st r τ} (H : Ready S ψ Δ st) (ht : τ.ok S) (hl : τ.lt st.next) :
    (∃ e st', Chk S ψ Δ st r e τ st') ↔
    ∃ s t, Tys S s ∧ Sat s st.θ ∧ t.raw = r ∧ Tp S (fillC s ψ) (Δ.map (UT.fill s)) t (τ.fill s) := by
  constructor
  · rintro ⟨e, st', h⟩
    have hw := solve_ty (h.ty H.sig H.names H.bound H.tys ht) (b := fun _ => .abs 0) fun _ => .abs
    obtain ⟨hs, t⟩ := h.sound hw (solve_sat (h.wf H.ok.acyc) _)
    exact ⟨_, _, hw, hs, h.same _, t⟩
  · rintro ⟨s, t, _, hs, rfl, h⟩
    obtain ⟨e, st', _, m, _⟩ := check_complete t H.ok H.old hs hl h
    exact ⟨e, st', check_rules _ m⟩

/-- the same for t ⇒ τ, if the first symbol of t is not a constructor -/
theorem infer_iff {st r} (H : Ready S ψ Δ st) (hr : r.conArgs = none) :
    (∃ e τ st', Inf S ψ Δ st r e τ st') ↔
    ∃ s t ρ, Tys S s ∧ Sat s st.θ ∧ t.raw = r ∧ Tp S (fillC s ψ) (Δ.map (UT.fill s)) t ρ := by
  constructor
  · rintro ⟨e, τ, st', h⟩
    have hw := solve_ty (h.ty H.sig H.names H.bound H.tys).1 (b := fun _ => .abs 0) fun _ => .abs
    obtain ⟨hs, t⟩ := h.sound hw (solve_sat (h.wf H.ok.acyc) _)
    exact ⟨_, _, _, hw, hs, h.same _, t⟩
  · rintro ⟨s, t, ρ, _, hs, rfl, h⟩
    have hn : ¬ t.isCon := fun hn => by
      obtain ⟨c, σ, ts, rfl⟩ := isCon_apps hn
      rw [raw_apps, Tm.raw, conArgs_rapps] at hr; simp at hr
    obtain ⟨e, τ, st', _, m, _⟩ := infer_complete t hn H.ok H.old hs h
    exact ⟨e, τ, st', infer_rules _ m⟩

/-- `check` decides if the rules accept t ⇐ τ -/
theorem check_decides {st r τ} (H : Ready S ψ Δ st) (ht : τ.ok S) (hl : τ.lt st.next) :
    check S ψ Δ st r τ ≠ [] ↔ ∃ e st', Chk S ψ Δ st r e τ st' := by
  constructor
  · intro h; obtain ⟨p, hp⟩ := List.exists_mem_of_ne_nil _ h; exact ⟨p.1, p.2, check_rules _ hp⟩
  · intro h
    obtain ⟨s, t, _, hs, rfl, k⟩ := (check_iff H ht hl).mp h
    obtain ⟨e, st', _, m, _⟩ := check_complete t H.ok H.old hs hl k
    exact List.ne_nil_of_mem m

theorem checkP_iff {φ m st r} (H : Ready S ψ Δ st) :
    (∃ a st', ChkP S ψ φ Δ m st r a st') ↔
    ∃ s b, Tys S s ∧ Sat s st.θ ∧ b.raw = r ∧ Prp S (fillC s ψ) φ (Δ.map (UT.fill s)) m b := by
  constructor
  · rintro ⟨a, st', h⟩
    have hw := solve_ty (h.ty H.sig H.names H.bound H.tys) (b := fun _ => .abs 0) fun _ => .abs
    obtain ⟨hs, t⟩ := h.sound hw (solve_sat (h.wf H.ok.acyc) _)
    exact ⟨_, _, hw, hs, h.same _, t⟩
  · rintro ⟨s, b, _, hs, rfl, h⟩
    have : DecidablePred S.sigP := fun _ => Classical.propDecidable _
    obtain ⟨a, st', _, m, _⟩ := checkP_complete b H.ok H.old hs h
    exact ⟨a, st', checkP_rules _ m⟩

/-- `checkP` decides if the rules accept A prop -/
theorem checkP_decides [DecidablePred S.sigP] {φ m st r} (H : Ready S ψ Δ st) :
    checkP S ψ φ Δ m st r ≠ [] ↔ ∃ a st', ChkP S ψ φ Δ m st r a st' := by
  constructor
  · intro h; obtain ⟨p, hp⟩ := List.exists_mem_of_ne_nil _ h; exact ⟨p.1, p.2, checkP_rules _ hp⟩
  · intro h
    obtain ⟨s, b, _, hs, rfl, k⟩ := (checkP_iff H).mp h
    obtain ⟨a, st', _, m, _⟩ := checkP_complete b H.ok H.old hs k
    exact List.ne_nil_of_mem m

/-! ### Propositions as they are written, in a context without unknowns -/

/-- ψ, without unknowns -/
abbrev upCtx (ψ : List (Nat × Ty)) : List (Nat × UT) := ψ.map fun p => (p.1, up p.2)

theorem ready_up {ψ : List (Nat × Ty)} (hS : S.SigOK) (hψ : ∀ p ∈ ψ, S.type p.2) : Ready S (upCtx ψ) [] ⟨[], 0⟩ where
  sig := hS
  names p hp := by obtain ⟨q, hq, rfl⟩ := List.mem_map.mp hp; exact ok_up (hψ q hq)
  bound _ h := by simp at h
  tys _ h := by simp at h
  ok := ⟨.nil, fun _ h => by simp at h⟩
  old := ⟨fun p hp => by obtain ⟨q, _, rfl⟩ := List.mem_map.mp hp; exact lt_up _ _, fun _ h => by simp at h⟩

/-- **The rules find types whenever there are some.** A proposition as it is written is accepted exactly when there are types
    for its names and constructors that make it well formed -/
theorem types_found_iff {ψ : List (Nat × Ty)} (hS : S.SigOK) (hψ : ∀ p ∈ ψ, S.type p.2) {φ} (r : RF) :
    (∃ a st', ChkP S (upCtx ψ) φ [] 0 ⟨[], 0⟩ r a st') ↔ ∃ b : F, b.raw = r ∧ Prp S ψ φ [] 0 b := by
  rw [checkP_iff (ready_up hS hψ)]
  constructor
  · rintro ⟨s, b, _, _, h, h'⟩; rw [fillC_up] at h'; exact ⟨b, h, h'⟩
  · rintro ⟨b, h, h'⟩
    exact ⟨fun _ => .abs 0, b, fun _ => .abs, fun _ h => by simp at h, h, by rw [fillC_up]; exact h'⟩

/-- **The types that are found are most general**: the ways to give types to A are the instances of what is found, at any
    types that solve θ' -/
theorem types_instances {ψ : List (Nat × Ty)} (hS : S.SigOK) (hψ : ∀ p ∈ ψ, S.type p.2) {φ} (b : F) :
    Prp S ψ φ [] 0 b ↔
    ∃ a st' s, ChkP S (upCtx ψ) φ [] 0 ⟨[], 0⟩ b.raw a st' ∧ Tys S s ∧ Sat s st'.θ ∧ b = a.fill s := by
  constructor
  · intro h
    have : DecidablePred S.sigP := fun _ => Classical.propDecidable _
    have H := ready_up hS hψ
    obtain ⟨a, st', s, m, g, f⟩ := checkP_complete (ψ := upCtx ψ) (Δ := []) (s := fun _ => .abs 0) b H.ok H.old (fun _ h => by simp at h)
      (by rw [fillC_up]; exact h)
    exact ⟨a, st', s, checkP_rules _ m, g.tys (by rw [fillC_up]; exact ⟨hS, hψ, fun _ h => by simp at h⟩) fun _ => .abs, g.sat, f.symm⟩
  · rintro ⟨a, st', s, h, hw, hs, rfl⟩
    have := (h.sound hw hs).2
    rwa [fillC_up] at this

/-- **It can be decided if a proposition as it is written has types** -/
def decTypes [DecidablePred S.sigP] {ψ : List (Nat × Ty)} (hS : S.SigOK) (hψ : ∀ p ∈ ψ, S.type p.2) (φ) (r : RF) :
    Decidable (∃ b : F, b.raw = r ∧ Prp S ψ φ [] 0 b) :=
  decidable_of_iff (checkP S (upCtx ψ) φ [] 0 ⟨[], 0⟩ r ≠ []) ((checkP_decides (ready_up hS hψ)).trans (types_found_iff hS hψ r))

/-! ## One result: no name is in ψ twice, or in both ψ and Σ -/

/-- the names of ψ are different, and not in Σ -/
structure Once (S : File) (ψ : List (Nat × UT)) : Prop where
  ctx : (ψ.map (·.1)).Nodup
  sig : ∀ p ∈ ψ, S.sig p.1 = none

theorem one_flatMap {α β : Type} {f : α → List β} (hf : ∀ a, (f a).length ≤ 1) : ∀ {l : List α}, l.length ≤ 1 → (l.flatMap f).length ≤ 1
  | [], _ => Nat.zero_le _
  | [a], _ => by simpa using hf a
  | _ :: _ :: _, h => by simp at h

theorem one_name (x : Nat) : ∀ {ψ : List (Nat × UT)}, (ψ.map (·.1)).Nodup →
    (ψ.filter fun p => p.1 = x).length ≤ 1 ∧ ((ψ.filter fun p => p.1 = x) ≠ [] → ∃ p ∈ ψ, p.1 = x)
  | [], _ => ⟨Nat.zero_le _, fun h => absurd rfl h⟩
  | p :: ψ, h => by
    simp only [List.map_cons, List.nodup_cons] at h
    obtain ⟨h1, h2⟩ := one_name x h.2
    by_cases e : p.1 = x
    · have : ψ.filter (fun p => p.1 = x) = [] := by
        refine Classical.byContradiction fun hn => ?_
        obtain ⟨q, hq, hx⟩ := h2 hn
        exact h.1 (List.mem_map.mpr ⟨q, hq, hx.trans e.symm⟩)
      simp only [List.filter_cons, e, decide_true, ite_true, this]
      exact ⟨Nat.le_refl _, fun _ => ⟨p, .head _, e⟩⟩
    · simp only [List.filter_cons, e, decide_false, Bool.false_eq_true, ite_false]
      exact ⟨h1, fun hn => let ⟨q, hq, hx⟩ := h2 hn; ⟨q, .tail _ hq, hx⟩⟩

mutual
theorem infer_one (h1 : Once S ψ) : ∀ (t : Raw) (st), (infer S ψ Δ st t).length ≤ 1
  | .bv i, st => by rw [infer]; split <;> simp
  | .nm x, st => by
    obtain ⟨k1, k2⟩ := one_name x h1.ctx
    rw [infer]
    cases hf : ψ.filter (fun p => p.1 = x) with
    | nil => simp only [List.map_nil, List.nil_append]; split <;> simp
    | cons q l =>
      obtain ⟨p, hp, rfl⟩ := k2 (by simp [hf])
      rw [hf] at k1
      rw [h1.sig p hp]; simpa using k1
  | .con _, st => by simp [infer]
  | .app t u, st => by
    rw [infer]
    refine one_flatMap (fun ⟨e, τ, st₁⟩ => ?_) (infer_one h1 t st)
    dsimp only; split
    · rw [List.length_map]; exact check_one h1 u _ _
    · simp
termination_by t => 2 * t.size
decreasing_by all_goals (simp only [Raw.size]; omega)
theorem check_one (h1 : Once S ψ) (t : Raw) (st τ) : (check S ψ Δ st t τ).length ≤ 1 := by
  rw [check]; split
  · dsimp only; split
    · split
      · rw [List.length_map]; exact checkL_one h1 _ _ _
      · simp
    · simp
  · refine one_flatMap (fun ⟨e, τ', st₁⟩ => ?_) (infer_one h1 t st)
    dsimp only; split <;> simp
termination_by 2 * t.size + 1
decreasing_by
  · have hc := ‹Raw.conArgs _ = some _›; rw [conArgs_eq hc, size_rapps]; simp only [Raw.size]; omega
  · omega
theorem checkL_one (h1 : Once S ψ) : ∀ (ts : List Raw) (τs st), (checkL S ψ Δ st ts τs).length ≤ 1
  | [], [], _ => by simp [checkL]
  | t :: ts, τ :: τs, st => by
    rw [checkL]
    exact one_flatMap (fun ⟨e, st₁⟩ => by dsimp only; rw [List.length_map]; exact checkL_one h1 ts τs st₁) (check_one h1 t st τ)
  | [], _ :: _, _ | _ :: _, [], _ => by simp [checkL]
termination_by ts => 2 * sizes ts + 1
decreasing_by all_goals (simp only [sizes]; omega)
end

theorem checkP_one [DecidablePred S.sigP] (h1 : Once S ψ) {φ} : ∀ (r : RF) (Δ m st), (checkP S ψ φ Δ m st r).length ≤ 1 := by
  intro r
  induction r with
  | top | bot => intros; simp [checkP]
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro Δ m st; rw [checkP]
    exact one_flatMap (fun ⟨a, st₁⟩ => by dsimp only; rw [List.length_map]; exact ihb _ _ _) (iha _ _ _)
  | eq t u τ =>
    intro Δ m st; rw [checkP]; split
    · exact one_flatMap (fun ⟨a, st₁⟩ => by dsimp only; rw [List.length_map]; exact check_one h1 _ _ _) (check_one h1 _ _ _)
    · simp
  | all τ a ih | ex τ a ih =>
    intro Δ m st; rw [checkP]; split
    · rw [List.length_map]; exact ih _ _ _
    · simp
  | pv | pb => intro Δ m st; rw [checkP]; split <;> simp
  | allP a ih => intro Δ m st; rw [checkP, List.length_map]; exact ih _ _ _
  | tp t => intro Δ m st; rw [checkP, List.length_map]; exact check_one h1 _ _ _

/-- **One most general result.** If A has types, and no name is declared twice, there is one result of the rules that has every way
    to give types to A as an instance -/
theorem types_most_general {ψ : List (Nat × Ty)} (hS : S.SigOK) (hψ : ∀ p ∈ ψ, S.type p.2) (h1 : Once S (upCtx ψ)) {φ} (r : RF)
    (h : ∃ b : F, b.raw = r ∧ Prp S ψ φ [] 0 b) :
    ∃ a st', ChkP S (upCtx ψ) φ [] 0 ⟨[], 0⟩ r a st' ∧
      ∀ b : F, b.raw = r → (Prp S ψ φ [] 0 b ↔ ∃ s, Tys S s ∧ Sat s st'.θ ∧ b = a.fill s) := by
  have : DecidablePred S.sigP := fun _ => Classical.propDecidable _
  have H := ready_up hS hψ
  have all : ∀ b : F, Prp S ψ φ [] 0 b → ∃ a st' s, (a, st') ∈ checkP S (upCtx ψ) φ [] 0 ⟨[], 0⟩ b.raw ∧ Tys S s ∧ Sat s st'.θ ∧ b = a.fill s := by
    intro b h
    obtain ⟨a, st', s, m, g, f⟩ := checkP_complete (ψ := upCtx ψ) (Δ := []) (s := fun _ => .abs 0) b H.ok H.old (fun _ h => by simp at h)
      (by rw [fillC_up]; exact h)
    exact ⟨a, st', s, m, g.tys (by rw [fillC_up]; exact ⟨hS, hψ, fun _ h => by simp at h⟩) fun _ => .abs, g.sat, f.symm⟩
  obtain ⟨b, rfl, h⟩ := h
  obtain ⟨a, st', _, m, _⟩ := all b h
  refine ⟨a, st', checkP_rules _ m, fun b' hr => ⟨fun h' => ?_, ?_⟩⟩
  · obtain ⟨a', st₁, s, m', hw, hs, f⟩ := all b' h'
    rw [hr] at m'
    have one := checkP_one h1 (φ := φ) b.raw [] 0 ⟨[], 0⟩
    generalize checkP S (upCtx ψ) φ [] 0 ⟨[], 0⟩ b.raw = l at m m' one
    match l, one with
    | [p], _ =>
      cases List.mem_singleton.mp m; cases List.mem_singleton.mp m'
      exact ⟨s, hw, hs, f⟩
    | _ :: _ :: _, h => simp at h
    | [], _ => simp at m
  · rintro ⟨s, hw, hs, rfl⟩
    have := ((checkP_rules _ m).sound hw hs).2
    rwa [fillC_up] at this

/-! ## Constructors in inferring position -/

/-- c t₁ ... tₘ is only inferred if the type of c has no parameters: [] , x :: xs and pairs are not -/
theorem Inf.no_params : ∀ {st r e τ st'}, Inf S ψ Δ st r e τ st' → ∀ {c ts}, r.conArgs = some (c, ts) → (S.dt c.1).params = 0
  | _, _, _, _, _, .bv _, _, _, hr | _, _, _, _, _, .var _, _, _, hr | _, _, _, _, _, .instance _, _, _, hr => by simp [Raw.conArgs] at hr
  | _, _, _, _, _, .app h _ _, _, _, hr => by
    simp only [Raw.conArgs, Option.map_eq_some_iff, Prod.mk.injEq] at hr
    obtain ⟨⟨c', ts'⟩, hr, rfl, _⟩ := hr; exact h.no_params hr
  | _, _, _, _, _, .con _ hp _, _, _, hr => by
    rw [conArgs_rapps] at hr; simp only [Option.some.injEq, Prod.mk.injEq] at hr; rw [← hr.1]; exact hp

/-- so [] has types, but is not inferred: `Chk.complete` holds for it, and `Inf.complete` is for the other terms only -/
example {c : Ctor} (hp : (S.dt c.1).params ≠ 0) {st} : ¬ ∃ e τ st', Inf S ψ Δ st (.con c) e τ st' :=
  fun ⟨_, _, _, h⟩ => hp (h.no_params (ts := []) rfl)

/-! ## The theorems for the rules -/

/-- **Inference is complete**, for a term whose first symbol is not a constructor -/
theorem Inf.complete {t : Tm} {st s ρ} (hn : ¬ t.isCon) (H : st.OK) (hc : CtxLt ψ Δ st.next) (hs : Sat s st.θ)
    (h : Tp S (fillC s ψ) (Δ.map (UT.fill s)) t ρ) :
    ∃ e τ st' s', Inf S ψ Δ st t.raw e τ st' ∧ Goes S ψ Δ st s st' s' ∧ e.fill s' = t ∧ τ.fill s' = ρ :=
  let ⟨e, τ, st', s', m, h⟩ := infer_complete t hn H hc hs h; ⟨e, τ, st', s', infer_rules _ m, h⟩

/-- **Checking is complete**, for all terms -/
theorem Chk.complete {t : Tm} {st s τ} (H : st.OK) (hc : CtxLt ψ Δ st.next) (hs : Sat s st.θ) (ht : τ.lt st.next)
    (h : Tp S (fillC s ψ) (Δ.map (UT.fill s)) t (τ.fill s)) :
    ∃ e st' s', Chk S ψ Δ st t.raw e τ st' ∧ Goes S ψ Δ st s st' s' ∧ e.fill s' = t :=
  let ⟨e, st', s', m, h⟩ := check_complete t H hc hs ht h; ⟨e, st', s', check_rules _ m, h⟩

theorem ChkL.complete {ts : List Tm} {st s τs} (H : st.OK) (hc : CtxLt ψ Δ st.next) (hs : Sat s st.θ) (ht : ∀ τ ∈ τs, τ.lt st.next)
    (h : TpL S (fillC s ψ) (Δ.map (UT.fill s)) ts (τs.map (UT.fill s))) :
    ∃ es st' s', ChkL S ψ Δ st (ts.map Tm.raw) τs es st' ∧ Goes S ψ Δ st s st' s' ∧ es.map (ETm.fill s') = ts :=
  let ⟨e, st', s', m, h⟩ := checkL_complete ts H hc hs ht h; ⟨e, st', s', checkL_rules _ m, h⟩

/-- **Checking propositions is complete** -/
theorem ChkP.complete {b : F} {φ m st s} (H : st.OK) (hc : CtxLt ψ Δ st.next) (hs : Sat s st.θ)
    (h : Prp S (fillC s ψ) φ (Δ.map (UT.fill s)) m b) :
    ∃ a st' s', ChkP S ψ φ Δ m st b.raw a st' ∧ Goes S ψ Δ st s st' s' ∧ a.fill s' = b :=
  have : DecidablePred S.sigP := fun _ => Classical.propDecidable _
  let ⟨a, st', s', m, h⟩ := checkP_complete b H hc hs h; ⟨a, st', s', checkP_rules _ m, h⟩

/-! ## Examples: ?α ≐ ?α list has no solution, and neither has 'a ≐ nat -/

example : unify [] (.uk 0) (.data 2 (.tcons (.uk 0) .tnil)) = none := (unify_none_iff .nil).mpr fun ⟨θ', h⟩ => occurs_fails θ' h
example : unify [] (.tv 0) (.data 0 .tnil) = none := (unify_none_iff .nil).mpr fun ⟨θ', h⟩ => rigid_fails θ' h
end YUP.Ext
