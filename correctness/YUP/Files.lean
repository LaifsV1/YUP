/-
  YUP formalisation: whole files, with checked definitions, assumptions and theorems (notes, Sections 15.4 and 17.6).

  `falsity_from_assumptions`: take any standard model M. The names in dom(D) can be given values that make every
  checked definition true, and then, if a theorem of the file is Falsity, an assumption is false.
  `conservative`: a file with assumptions that hold in some standard model and do not mention the names in dom(D)
  does not prove Falsity.
  `checked_file_consistent`: nor does a file without assumptions.
  `classical_true`, `ext_true`: the assumptions of the libraries hold in every standard model.
  True is M ⊨ A of Section 17.6 (`Valid`): at all types without type parameters.
-/
import YUP.Checks
import YUP.SoundPoly
import YUP.Built
namespace YUP.Ext

variable {S : File} {D : Dom}

/-- where the `Definitions` entries are true, so are the theorems, all at every type without type parameters -/
theorem file_sound (ok : S.OK) (hD : Std S.dt D) {π : Names D} (hπ : Good' π) {tr v}
    (h : ∀ a ∈ S.defs, Valid S.dt D π tr v a) : ∀ it ∈ S.ents, Valid S.dt D π tr v it.a := by
  have key : ∀ l, Ok S l → (∀ it ∈ l, it.thm = false → Valid S.dt D π tr v it.a) → ∀ it ∈ l, Valid S.dt D π tr v it.a := by
    intro l hl
    induction hl with
    | nil => intro _ it hit; simp at hit
    | @definition l a _ _ ih =>
      intro H it hit
      rcases List.mem_append.mp hit with h1 | h1
      · exact ih (fun it hit => H it (List.mem_append.mpr (.inl hit))) it h1
      · cases List.mem_singleton.mp h1; exact H _ hit rfl
    | @«theorem» l a _ _ d ih =>
      intro H it hit
      have hl := ih (fun it hit => H it (List.mem_append.mpr (.inl hit)))
      rcases List.mem_append.mp hit with h1 | h1
      · exact hl it h1
      · cases List.mem_singleton.mp h1
        intro θ hθ e ep
        exact sound (S := { S with ents := l }) (wf_of ok.decls) hD d π hπ θ hθ v e ep hl (fun g hg => by simp at hg)
  refine key S.ents ok.ents (fun it hit ht => h _ (mem_defs.mpr ?_))
  obtain ⟨a, t⟩ := it; cases ht; exact hit

/-- the file proves Falsity -/
def File.ProvesFalsity (S : File) : Prop := (⟨.bot, true⟩ : Item) ∈ S.ents

/-- **Falsity only comes from the assumptions.** In any standard model, with any values π₀ for the names, the
    names in dom(D) can be given values that make D true, changing no other name; and if the file
    proves Falsity, an assumption A ∈ Γ \ D is false there. -/
theorem falsity_from_assumptions (ok : S.OK) (hD : Std S.dt D) (π₀ : Names D) (h₀ : Good' π₀) (tr v) :
    ∃ π : Names D, Good' π ∧ (∀ x, ¬ S.Checked x → π x = π₀ x) ∧
      (∀ j a, S.InD j → S.defs[j]? = some a → Valid S.dt D π tr v a) ∧
      (S.ProvesFalsity → ∃ j a, S.Assm j a ∧ ¬ Valid S.dt D π tr v a) := by
  obtain ⟨π, h1, h2, h3⟩ := checked_extends (ranked (wf_of ok.decls) hD) π₀ h₀
  have hd : ∀ j a, S.InD j → S.defs[j]? = some a → Valid S.dt D π tr v a := by
    intro j a hj ha
    obtain ⟨en, h⟩ := inD_pick hj
    obtain ⟨⟨r, _, hr⟩, _⟩ := (pick_spec h).1
    cases Option.some.inj (ha.symm.trans hr)
    exact ((h3 en (mem_dlist.mpr ⟨j, h⟩)).valid tr v).inst _ fun _ => .tv trivial
  refine ⟨π, h1, fun x hx => h2 x fun h => hx (dom_D.mp h), hd, fun hbot => ?_⟩
  apply Classical.byContradiction
  intro hno
  have := file_sound ok hD h1 (tr := tr) (v := v) (fun a ha => by
    obtain ⟨j, hj⟩ := List.getElem?_of_mem ha
    by_cases h : S.InD j
    · exact hd j a h hj
    · exact Classical.byContradiction fun hv => hno ⟨j, a, ⟨hj, h⟩, hv⟩) _ hbot
  exact this _ (closed_abs _) (fun _ => (D.inh .tnil).choose) (fun _ => True)

/-- an assumption that does not mention the names in dom(D) is as true as before they were defined -/
theorem valid_same {π π₀ : Names D} {tr v a} (h : ∀ x, ¬ S.Checked x → π x = π₀ x) (ha : ∀ x, a.occ x → ¬ S.Checked x)
    (hv : Valid S.dt D π₀ tr v a) : Valid S.dt D π tr v a :=
  fun θ hθ e ep => (F.eval_names a e ep fun x hx => h x (ha x hx)).mpr (hv θ hθ e ep)

/-- a value of its type for every name -/
theorem names_exist (D : Dom) : ∃ π : Names D, Good' π :=
  ⟨fun _ τ => (D.inh τ).choose, fun _ τ => (D.inh τ).choose_spec⟩

/-- **Checked definitions add nothing false.** If the assumptions of a file hold in some standard model,
    and do not mention the names in dom(D), the file does not prove Falsity. -/
theorem conservative (ok : S.OK) (hD : Std S.dt D) (π₀ : Names D) (h₀ : Good' π₀) (tr v)
    (hass : ∀ j a, S.Assm j a → Valid S.dt D π₀ tr v a ∧ ∀ x, a.occ x → ¬ S.Checked x) : ¬ S.ProvesFalsity := by
  intro hbot
  obtain ⟨π, _, h2, _, h⟩ := falsity_from_assumptions ok hD π₀ h₀ tr v
  obtain ⟨j, a, ha, hv⟩ := h hbot
  exact hv (valid_same h2 (hass j a ha).2 (hass j a ha).1)

/-- **A file whose definitions are all checked does not prove Falsity.** -/
theorem checked_file_consistent (ok : S.OK) (h : ∀ j, j < S.defs.length → S.InD j) : ¬ S.ProvesFalsity := by
  obtain ⟨π₀, h₀⟩ := names_exist (std S.dt fun _ => .unit)
  refine conservative ok (std_ok (wf_of ok.decls) _) π₀ h₀ (fun _ => True) (fun _ => True) fun j a ha => ?_
  exact (ha.2 (h j (List.getElem?_eq_some_iff.mp ha.1).1)).elim

/-! ## The assumptions of the libraries -/

/-- [DNE] : ∀P : prop . ((P ⊃ Falsity) ⊃ Falsity) ⊃ P -/
theorem classical_true {dt : Nat → Decl} (π : Names D) (tr v) :
    Valid dt D π tr v (.allP (.imp (.imp (.imp (.pb 0) .bot) .bot) (.pb 0))) :=
  fun _ _ _ _ _ h => Classical.byContradiction h

/-- [ext] : ∀ f : 'a -> 'b . ∀ g : 'a -> 'b . (∀ x : 'a . f x = g x) ⊃ f = g -/
theorem ext_true {A : Nat → STy} (π : Names (std sg A)) (tr v) :
    Valid sg (std sg A) π tr v (.all (.arrow (.tv 0) (.tv 1)) (.all (.arrow (.tv 0) (.tv 1))
      (.imp (.all (.tv 0) (.eq (.app (.bv 2) (.bv 0)) (.app (.bv 1) (.bv 0)) (.tv 1)))
        (.eq (.bv 1) (.bv 0) (.arrow (.tv 0) (.tv 1)))))) :=
  fun _ _ _ _ _ hf _ hg h => std_ext hf hg h
end YUP.Ext
