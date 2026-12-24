/-
  YUP formalisation: whole files, with checked definitions, assumptions and theorems (notes, Section 15).

  `falsity_from_assumptions`: take any standard model of the names without a checked definition. The
  defined names can be given values that make every checked definition true, at every type, and then, if a
  theorem of the file is Falsity, one of the file's assumptions is false.
  `checked_file_consistent`: with no assumptions, no theorem is Falsity.
  `conservative`: the same with assumptions that hold in some standard model and do not mention defined names.
  `classical_true`, `ext_true`: the assumptions of the libraries hold in every standard model.
-/
import YUP.SoundPoly
import YUP.Built
namespace YUP.Ext

variable {sg : Nat → Decl} {D : Dom} {args : Nat → List Ty} {res : Nat → Ty} {defs : List Entry}
  {rank kf : Nat → Nat}

/-! ## A definition as a proposition of the file -/

mutual
def Pat.tm : Pat → Tm
  | .var i => .bv i
  | .con c ts ρ ps => apps (.con c (arrows ts ρ)) (Pat.tmL ps)
def Pat.tmL : List Pat → List Tm
  | [] => []
  | p :: ps => p.tm :: Pat.tmL ps
end

mutual
theorem Pat.tm_eval (π : Names D) (θ e) : ∀ p : Pat, p.tm.eval D π θ e = p.val D θ e
  | .var _ => rfl
  | .con c ts ρ ps => by simp only [Pat.tm, Pat.val, eval_apps, Pat.tmL_eval π θ e ps]; rfl
theorem Pat.tmL_eval (π : Names D) (θ e) : ∀ ps : List Pat, (Pat.tmL ps).map (Tm.eval D π θ e) = Pat.valL D θ e ps
  | [] => rfl
  | p :: ps => by simp only [Pat.tmL, Pat.valL, List.map_cons, Pat.tm_eval π θ e p, Pat.tmL_eval π θ e ps]
end

/-- ∀ over the variables Δ; variable 0 is the innermost -/
def alls : List Ty → F → F
  | [], a => a
  | t :: Δ, a => alls Δ (.all t a)

/-- the entry  ∀ Δ . f ps = rhs  as written in the file -/
def Entry.prop (args : Nat → List Ty) (res : Nat → Ty) (en : Entry) : F :=
  alls en.Δ (.eq (apps (.cn en.f (arrows (args en.f) (res en.f))) (Pat.tmL en.ps)) en.rhs (res en.f))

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

/-- true at every choice of types for its type parameters -/
def Valid (D : Dom) (π : Names D) (tr : D.U → Prop) (v : Nat → Prop) (a : F) : Prop :=
  ∀ θ e ep, a.eval D π θ tr v e ep

theorem Entry.Holds.valid {π : Names D} {en : Entry} (h : en.Holds args res π) (tr v) :
    Valid D π tr v (en.prop args res) := by
  intro θ e ep
  refine alls_eval _ _ _ (fun e' he' => ?_)
  show _ = _
  rw [eval_apps, Pat.tmL_eval]; exact h θ e' he'

/-! ## Files -/

/-- an entry of a file: a `Definitions` entry (a checked definition or an assumption) or a theorem -/
structure Item where
  a : F
  thm : Bool

/-- each theorem is derived from instances of earlier entries -/
def FileOK (sg : Nat → Decl) (items : List Item) : Prop :=
  ∀ k (hk : k < items.length), items[k].thm = true → ∃ Γ, Dv sg Γ items[k].a ∧
    ∀ g ∈ Γ, ∃ j, ∃ hj : j < k, ∃ σ : Nat → Ty, g = (items[j]'(Nat.lt_trans hj hk)).a.inst σ

/-- where the definitions and assumptions of a file are true, so are its theorems, all at every type -/
theorem file_sound (hwf : WF sg) (hD : Std sg D) {items : List Item} (hf : FileOK sg items) {π : Names D}
    (hπ : Good' π) {tr v} (h : ∀ it ∈ items, it.thm = false → Valid D π tr v it.a) :
    ∀ it ∈ items, Valid D π tr v it.a := by
  have key : ∀ k (hk : k < items.length), Valid D π tr v items[k].a := by
    intro k
    induction k using Nat.strongRecOn with
    | _ k ih =>
      intro hk
      cases ht : items[k].thm with
      | false => exact h _ (List.getElem_mem _) ht
      | true =>
        obtain ⟨Γ, d, hΓ⟩ := hf k hk ht
        intro θ e ep
        refine sound hwf hD d π hπ θ v e ep fun g hg => ?_
        obtain ⟨j, hj, σ, rfl⟩ := hΓ g hg
        exact (F.eval_inst σ _ e ep).mpr (ih j hj _ _ e ep)
  intro it hit
  obtain ⟨k, hk, rfl⟩ := List.getElem_of_mem hit
  exact key k hk

/-- the entry is a checked definition -/
def Item.isDef (args : Nat → List Ty) (res : Nat → Ty) (defs : List Entry) (it : Item) : Prop :=
  ∃ en ∈ defs, it.a = en.prop args res

/-- **Falsity only comes from the assumptions.** In any standard model, with any values π₀ for the names,
    the defined names can be given values that make every checked definition true at every type, changing
    no other name; and if a theorem of the file is Falsity, an assumption of the file is false there. -/
theorem falsity_from_assumptions (hwf : WF sg) (hD : Std sg D) (hc : Checked D args res defs rank kf)
    {items : List Item} (hf : FileOK sg items) (π₀ : Names D) (h₀ : Good' π₀) (tr v) :
    ∃ π : Names D, Good' π ∧ (∀ x, (¬ ∃ en ∈ defs, en.f = x) → π x = π₀ x) ∧
      (∀ en ∈ defs, Valid D π tr v (en.prop args res)) ∧
      ((∃ it ∈ items, it.thm = true ∧ it.a = .bot) →
        ∃ it ∈ items, it.thm = false ∧ ¬ it.isDef args res defs ∧ ¬ Valid D π tr v it.a) := by
  obtain ⟨π, h1, h2, h3⟩ := checked_extends hc π₀ h₀
  have hd : ∀ en ∈ defs, Valid D π tr v (en.prop args res) := fun en m => (h3 en m).valid tr v
  refine ⟨π, h1, h2, hd, ?_⟩
  rintro ⟨it, hit, _, hbot⟩
  apply Classical.byContradiction
  intro hno
  have := file_sound hwf hD hf h1 (tr := tr) (v := v) (fun it' hit' ht => by
    apply Classical.byContradiction
    intro hv
    refine hno ⟨it', hit', ht, ?_, hv⟩
    rintro ⟨en, m, he⟩
    exact hv (he ▸ hd en m)) it hit (fun _ => .tnil) (fun _ => (D.inh .tnil).choose) (fun _ => True)
  rw [hbot] at this; exact this

/-- a value of its type for every name -/
theorem names_exist (D : Dom) : ∃ π : Names D, Good' π :=
  ⟨fun _ τ => (D.inh τ).choose, fun _ τ => (D.inh τ).choose_spec⟩

/-- **A file whose definitions are all checked does not prove Falsity.** -/
theorem checked_file_consistent (hwf : WF sg) (A : Nat → STy)
    (hc : Checked (std sg A) args res defs rank kf) {items : List Item} (hf : FileOK sg items)
    (hall : ∀ it ∈ items, it.thm = false → it.isDef args res defs) :
    ∀ it ∈ items, it.thm = true → it.a ≠ .bot := by
  intro it hit ht hb
  obtain ⟨π₀, h₀⟩ := names_exist (std sg A)
  obtain ⟨_, _, _, _, h⟩ := falsity_from_assumptions hwf (std_ok hwf A) hc hf π₀ h₀ (fun _ => True) (fun _ => True)
  obtain ⟨it', h1, h2, h3, _⟩ := h ⟨it, hit, ht, hb⟩
  exact h3 (hall it' h1 h2)

/-- **Checked definitions add nothing false.** If the assumptions of a file hold in some standard model,
    and do not mention the defined names, the file does not prove Falsity. -/
theorem conservative (hwf : WF sg) (hD : Std sg D) (hc : Checked D args res defs rank kf)
    {items : List Item} (hf : FileOK sg items) (π₀ : Names D) (h₀ : Good' π₀) (tr v)
    (hass : ∀ it ∈ items, it.thm = false → ¬ it.isDef args res defs →
      Valid D π₀ tr v it.a ∧ ∀ en ∈ defs, ¬ it.a.occ en.f) :
    ∀ it ∈ items, it.thm = true → it.a ≠ .bot := by
  intro it hit ht hb
  obtain ⟨π, _, h2, _, h⟩ := falsity_from_assumptions hwf hD hc hf π₀ h₀ tr v
  obtain ⟨it', h1, h3, h4, h5⟩ := h ⟨it, hit, ht, hb⟩
  obtain ⟨ha, hn⟩ := hass it' h1 h3 h4
  refine h5 fun θ e ep => (F.eval_names it'.a e ep fun y hy => h2 y ?_).mpr (ha θ e ep)
  rintro ⟨en, m, rfl⟩; exact hn en m hy

/-! ## The assumptions of the libraries -/

/-- [DNE] : ∀P : prop . ((P ⊃ Falsity) ⊃ Falsity) ⊃ P -/
theorem classical_true (π : Names D) (tr v) :
    Valid D π tr v (.allP (.imp (.imp (.imp (.pb 0) .bot) .bot) (.pb 0))) :=
  fun _ _ _ _ h => Classical.byContradiction h

/-- [ext] : ∀ f : 'a -> 'b . ∀ g : 'a -> 'b . (∀ x : 'a . f x = g x) ⊃ f = g -/
theorem ext_true {A : Nat → STy} (π : Names (std sg A)) (tr v) :
    Valid (std sg A) π tr v (.all (.arrow (.tv 0) (.tv 1)) (.all (.arrow (.tv 0) (.tv 1))
      (.imp (.all (.tv 0) (.eq (.app (.bv 2) (.bv 0)) (.app (.bv 1) (.bv 0)) (.tv 1)))
        (.eq (.bv 1) (.bv 0) (.arrow (.tv 0) (.tv 1)))))) :=
  fun _ _ _ _ hf _ hg h => std_ext hf hg h
end YUP.Ext
