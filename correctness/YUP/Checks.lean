/-
  YUP formalisation: the checked definitions of the notes satisfy what `checked_extends` needs (`ranked`).

  Conditions 1 to 5 are about the entries of a file (`File.Checked`, Notes.lean). `Ranked` (Extends.lean) is about
  a list of definitions, with an order of the functions. The order comes from condition 4: f is above every
  function it calls, directly or not, and without cycles f is not above itself.
-/
import YUP.Typing
namespace YUP.Ext
open Classical

variable {S : File} {D : Dom}

/-! ## The function an entry defines is determined by the proposition -/

def Tm.head : Tm → Option Nat
  | .cn x _ => some x
  | .app a _ => a.head
  | _ => none

def F.head : F → Option Nat
  | .all _ a => a.head
  | .eq t _ _ => t.head
  | _ => none

theorem head_apps : ∀ (as : List Tm) (h : Tm), (apps h as).head = h.head
  | [], _ => rfl
  | a :: as, h => head_apps as (.app h a)

theorem head_alls : ∀ (Δ : List Ty) (a : F), (alls Δ a).head = a.head
  | [], _ => rfl
  | t :: Δ, a => head_alls Δ (.all t a)

theorem Tm.head_inst (σ) : ∀ t : Tm, (t.inst σ).head = t.head
  | .bv _ | .cn _ _ | .con _ _ => rfl
  | .app a _ => Tm.head_inst σ a

theorem F.head_inst (σ) : ∀ a : F, (a.inst σ).head = a.head
  | .all _ a => F.head_inst σ a
  | .eq t _ _ => Tm.head_inst σ t
  | .and _ _ | .or _ _ | .imp _ _ | .top | .bot | .ex _ _ | .pv _ | .pb _ | .allP _ | .tp _ => rfl

theorem head_prop (en : Entry) : (en.prop S).head = some en.f := by
  rw [Entry.prop, head_alls]; simp only [F.head, Entry.lhs, head_apps, Tm.head]

theorem E_f {j en en'} (h : S.E j en) (h' : S.E j en') : en.f = en'.f := by
  obtain ⟨⟨r, _, h1⟩, _⟩ := h; obtain ⟨⟨r', _, h2⟩, _⟩ := h'
  have := congrArg F.head (Option.some.inj (h1.symm.trans h2))
  rw [F.head_inst, F.head_inst, head_prop, head_prop] at this
  exact Option.some.inj this

/-! ## Patterns and types -/

mutual
theorem PTy.pt (hwf : WF S.dt) (hD : Std S.dt D) {Δ} : ∀ {p τ}, PTy S Δ p τ → PT D Δ p τ
  | _, _, .var h => .var h
  | _, _, .con h hl hs => .con (fun θ => by rw [hD.conOK]; exact h.conOK hwf θ) (by rw [hD.arity]; exact hl)
      (hs.pt hwf hD)
theorem PTyL.pt (hwf : WF S.dt) (hD : Std S.dt D) {Δ} : ∀ {ps ts}, PTyL S Δ ps ts → PTL D Δ ps ts
  | _, _, .nil => .nil
  | _, _, .cons h hs => .cons (h.pt hwf hD) (hs.pt hwf hD)
end

mutual
theorem Pat.count_vars (i : Nat) : ∀ p : Pat, p.count i ≠ 0 → i ∈ p.vars
  | .var j, h => by by_cases e : j = i <;> simp [Pat.count, Pat.vars, e] at h ⊢
  | .con _ _ _ ps, h => by simp only [Pat.count, Pat.vars] at h ⊢; exact Pat.countL_vars i ps h
theorem Pat.countL_vars (i : Nat) : ∀ ps : List Pat, Pat.countL i ps ≠ 0 → i ∈ Pat.varsL ps
  | [], h => by simp [Pat.countL] at h
  | p :: ps, h => by
    simp only [Pat.countL, Pat.varsL, List.mem_append] at h ⊢
    by_cases h1 : p.count i = 0
    · exact .inr (Pat.countL_vars i ps (by omega))
    · exact .inl (Pat.count_vars i p h1)
end

mutual
theorem PTy.vars_lt {Δ} : ∀ {p τ}, PTy S Δ p τ → ∀ i ∈ p.vars, i < Δ.length
  | _, _, .var h, i, hi => by
    simp only [Pat.vars, List.mem_singleton] at hi; subst hi; exact (List.getElem?_eq_some_iff.mp h).1
  | _, _, .con _ _ hs, i, hi => by simp only [Pat.vars] at hi; exact hs.vars_lt i hi
theorem PTyL.vars_lt {Δ} : ∀ {ps ts}, PTyL S Δ ps ts → ∀ i ∈ Pat.varsL ps, i < Δ.length
  | _, _, .nil, i, hi => by simp [Pat.varsL] at hi
  | _, _, .cons h hs, i, hi => by
    simp only [Pat.varsL, List.mem_append] at hi; exact hi.elim (h.vars_lt i) (hs.vars_lt i)
end

/-- V(p̄) ⊆ x̄ in E_f -/
theorem E_vars {j en} (h : S.E j en) : ∀ i ∈ Pat.varsL en.ps, i < en.Δ.length := h.2.2.1.vars_lt

theorem hasTV_apps (i : Nat) : ∀ (as : List Tm) (h : Tm), (h.hasTV i ∨ ∃ a ∈ as, a.hasTV i) → (apps h as).hasTV i
  | [], h, H => by simpa [apps] using H
  | a :: as, h, H => by
    refine hasTV_apps i as (.app h a) ?_
    rcases H with H | ⟨b, hb, H⟩
    · exact .inl (.inl H)
    · rcases List.mem_cons.mp hb with rfl | hb
      · exact .inl (.inr H)
      · exact .inr ⟨b, hb, H⟩

mutual
theorem Pat.hasTV_tm (i : Nat) : ∀ p : Pat, p.hasTV i → p.tm.hasTV i
  | .var _, h => h
  | .con c ts ρ ps, h => by
    simp only [Pat.hasTV] at h; simp only [Pat.tm]
    exact hasTV_apps i _ _ (h.imp id (Pat.hasTVL_tm i ps))
theorem Pat.hasTVL_tm (i : Nat) : ∀ ps : List Pat, Pat.hasTVL i ps → ∃ a ∈ Pat.tmL ps, a.hasTV i
  | [], h => h.elim
  | p :: ps, h => by
    simp only [Pat.hasTVL] at h
    rcases h with h | h
    · exact ⟨_, .head _, Pat.hasTV_tm i p h⟩
    · obtain ⟨a, ha, h⟩ := Pat.hasTVL_tm i ps h; exact ⟨a, .tail _ ha, h⟩
end

theorem hasTV_alls (i : Nat) : ∀ (Δ : List Ty) (a : F), a.hasTV i → (alls Δ a).hasTV i
  | [], _, h => h
  | t :: Δ, a, h => hasTV_alls i Δ (.all t a) (.inr h)

/-! ## An order of the functions -/

theorem countP_lt {α : Type} {p q : α → Bool} : ∀ {l : List α}, (∀ a ∈ l, p a = true → q a = true) →
    (∃ a ∈ l, q a = true ∧ p a = false) → l.countP p < l.countP q
  | [], _, h => by obtain ⟨a, ha, _⟩ := h; simp at ha
  | b :: l, h, ⟨a, ha, h1, h2⟩ => by
    have hm : l.countP p ≤ l.countP q := List.countP_mono_left fun a ha => h a (.tail _ ha)
    simp only [List.countP_cons]
    rcases List.mem_cons.mp ha with rfl | ha
    · simp [h1, h2]; omega
    · have := countP_lt (fun a ha => h a (.tail _ ha)) ⟨a, ha, h1, h2⟩
      have hb := h b (.head _)
      by_cases e : p b = true
      · simp [e, hb e]; omega
      · simp [e]; split <;> omega

/-- the number of entries for functions that f calls, directly or not -/
noncomputable def File.rank (S : File) (f : Nat) : Nat :=
  (List.range S.defs.length).countP fun j => decide (∃ en, S.E j en ∧ Relation.TransGen S.Rhd f en.f)

theorem E_lt {j en} (h : S.E j en) : j < S.defs.length := by
  obtain ⟨⟨_, _, h⟩, _⟩ := h; exact (List.getElem?_eq_some_iff.mp h).1

theorem rank_lt {f g} (h : S.Rhd f g) (hg : S.Checked g) : S.rank g < S.rank f := by
  obtain ⟨j, en, hE, hf⟩ := hg.ne
  refine countP_lt ?_ ⟨j, by simpa using E_lt hE, ?_, ?_⟩
  · intro j _ hj
    simp only [decide_eq_true_eq] at hj ⊢
    obtain ⟨en, h1, h2⟩ := hj
    exact ⟨en, h1, Relation.TransGen.trans (.single h) h2⟩
  · simp only [decide_eq_true_eq]; exact ⟨en, hE, hf ▸ .single h⟩
  · simp only [decide_eq_false_iff_not]
    rintro ⟨en', h1, h2⟩
    exact hg.c4 (by rw [← hf]; rw [← hf, ← E_f hE h1] at h2; exact h2)

/-! ## The definitions as a list -/

/-- the definition in the j-th entry, if it is in D -/
noncomputable def File.pick (S : File) (j : Nat) : Option Entry :=
  if h : ∃ en, S.E j en ∧ S.Checked en.f then some h.choose else none

noncomputable def File.dlist (S : File) : List Entry := (List.range S.defs.length).filterMap S.pick

theorem pick_spec {j en} (h : S.pick j = some en) : S.E j en ∧ S.Checked en.f := by
  unfold File.pick at h; split at h
  · rename_i H; cases h; exact H.choose_spec
  · cases h

theorem mem_dlist {en} : en ∈ S.dlist ↔ ∃ j, S.pick j = some en := by
  simp only [File.dlist, List.mem_filterMap, List.mem_range]
  exact ⟨fun ⟨j, _, h⟩ => ⟨j, h⟩, fun ⟨j, h⟩ => ⟨j, E_lt (pick_spec h).1, h⟩⟩

theorem inD_pick {j} (h : S.InD j) : ∃ en, S.pick j = some en := by
  obtain ⟨en, h⟩ := h; exact ⟨_, dite_eq_left ⟨en, h⟩⟩

theorem dom_D {f} : (∃ en ∈ S.dlist, en.f = f) ↔ S.Checked f := by
  constructor
  · rintro ⟨en, h, rfl⟩; obtain ⟨j, h⟩ := mem_dlist.mp h; exact (pick_spec h).2
  · intro h
    obtain ⟨j, en, hE, rfl⟩ := h.ne
    obtain ⟨en', h'⟩ := inD_pick ⟨en, hE, h⟩
    exact ⟨en', mem_dlist.mpr ⟨j, h'⟩, E_f (pick_spec h').1 hE⟩

theorem Calls.good {f n k V} {ok : Nat → Prop} {t} (h : Calls S f n k V t) :
    (∀ g, t.occ g → g ≠ f → ok g) → Good f n k ok V t := by
  induction h with
  | var => intro _; exact .bv
  | con => intro _; exact .con
  | name _ hg => intro H; exact .cn hg (H _ rfl hg)
  | app _ _ iha ihb => intro H; exact .app (iha fun g hg => H g (.inl hg)) (ihb fun g hg => H g (.inr hg))
  | @call τ ts t hl hk ht _ ih =>
    intro H
    exact .call hl (fun a ha => ih a ha fun g hg => H g (occ_apps ts _ (.inr ⟨a, ha, hg⟩))) hk ht
where
  occ_apps {g : Nat} : ∀ (as : List Tm) (h : Tm), (h.occ g ∨ ∃ a ∈ as, a.occ g) → (apps h as).occ g
    | [], h, H => by simpa [apps] using H
    | a :: as, h, H => by
      refine occ_apps as (.app h a) ?_
      rcases H with H | ⟨b, hb, H⟩
      · exact .inl (.inl H)
      · rcases List.mem_cons.mp hb with rfl | hb
        · exact .inl (.inr H)
        · exact .inr ⟨b, hb, H⟩

/-- the k of condition 3 -/
noncomputable def File.kf (S : File) (f : Nat) : Nat := if h : S.Checked f then h.c3.choose else 0

/-- **The checked definitions of a file can be defined one after the other.** -/
theorem ranked (hwf : WF S.dt) (hD : Std S.dt D) : Ranked D S.args S.res S.dlist S.rank S.kf where
  pats en h := by
    obtain ⟨j, h⟩ := mem_dlist.mp h; exact (pick_spec h).1.2.2.1.pt hwf hD
  rhs en h := by
    obtain ⟨j, h⟩ := mem_dlist.mp h; rw [hD.conOK]; exact (pick_spec h).1.2.2.2.typ hwf
  used en h i hi := by
    obtain ⟨j, h⟩ := mem_dlist.mp h
    obtain ⟨h1, h2⟩ := pick_spec h
    exact Pat.countL_vars i _ (by rw [h2.c1 j en h1 rfl i hi]; simp)
  noov en h en' h' hf ho := by
    obtain ⟨j, h⟩ := mem_dlist.mp h; obtain ⟨j', h'⟩ := mem_dlist.mp h'
    by_cases e : j = j'
    · subst e; exact Option.some.inj (h.symm.trans h')
    · obtain ⟨h1, h2⟩ := pick_spec h
      exact (h2.c2 j en j' en' h1 rfl (pick_spec h').1 hf.symm e ho).elim
  calls en h := by
    obtain ⟨j, h⟩ := mem_dlist.mp h
    obtain ⟨h1, h2⟩ := pick_spec h
    have hk : S.kf en.f = h2.c3.choose := dite_eq_left h2
    rw [hk]
    refine (h2.c3.choose_spec j en h1 rfl).good fun g hg hne hd => ?_
    have hc := dom_D.mp hd
    exact rank_lt ⟨j, en, h1, rfl, hg, hne, hc.ne⟩ hc
  tvs en h i hi := by
    obtain ⟨j, h⟩ := mem_dlist.mp h
    obtain ⟨h1, h2⟩ := pick_spec h
    refine h2.c5 j en h1 rfl i (hasTV_alls i _ _ ?_)
    rcases hi with hi | hi
    · exact .inr (.inl hi)
    · exact .inl (hasTV_apps i _ _ (.inr (Pat.hasTVL_tm i _ hi)))
end YUP.Ext
