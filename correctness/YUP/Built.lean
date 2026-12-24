/-
  YUP formalisation: the standard model of declarations the checker accepts has only the values its
  constructors build (`std_built`), so it is a model of the rules (`std_ok`).
-/
import YUP.Proofs
namespace YUP.Ext

variable {sg : Nat → Decl} {A : Nat → STy}

theorem to_cast {S : STy} {τ : Ty} (h : Sem sg A τ = S) (y : S.T) :
    Val.to S (⟨τ, cast (congrArg STy.T h.symm) y⟩ : Val sg A) = y := by
  subst h; simp [Val.to]

theorem typed_ofFn {U : Type} {ty : U → Ty} : ∀ (ts : List Ty) (f : Fin ts.length → U),
    (∀ j, ty (f j) = ts[j]) → Typed ty (List.ofFn f) ts
  | [], _, _ => by simpa using Typed.nil
  | t :: ts, f, h => by
    rw [List.ofFn_succ]
    exact .cons (h ⟨0, by simp⟩) (typed_ofFn ts (fun j => f j.succ) fun j => h j.succ)

theorem ofFn_cast {α : Type} {m n : Nat} (e : m = n) (f : Fin n → α) :
    List.ofFn (fun j : Fin m => f ⟨j.val, e ▸ j.isLt⟩) = List.ofFn f := by
  subst e; rfl

theorem std_built (hwf : WF sg) (d : Nat) (p : Ty) (x : Val sg A) (hx : x.1 = .data d p) :
    ∃ i, ∃ hi : i < (sg d).ctors.length, ∃ vs, Typed Val.ty vs (cargs sg d i p) ∧ x = mk d i hi p vs := by
  obtain ⟨τ, y⟩ := x
  simp only at hx; subst hx
  have hS := sem_data sg A d p
  obtain ⟨w, rfl⟩ : ∃ w : (Wty (sg d) (Sarg sg A d p)).T, y = cast (congrArg STy.T hS.symm) w :=
    ⟨cast (congrArg STy.T hS) y, by simp⟩
  cases w with
  | mk i hi a k =>
  have arg : ∀ j : Fin ((sg d).args i).length, ∃ u : Val sg A, u.1 = argTy d p ((sg d).args i)[j] ∧
      u.to _ = a j ∧ ∀ h : isSelf ((sg d).args i)[j] = true, u.to (Wty (sg d) (Sarg sg A d p)) = k j h := by
    intro j
    have hm : ((sg d).args i)[j] ∈ (sg d).args i := List.getElem_mem _
    have ha := a j; have hk := k j
    generalize a j = aj, k j = kj at *
    revert hm aj kj
    generalize ((sg d).args i)[j] = r
    intro hm aj kj
    cases r with
    | self => exact ⟨⟨.data d p, cast (congrArg STy.T hS.symm) (kj rfl)⟩, rfl, rfl, fun _ => to_cast hS _⟩
    | ty τ =>
      exact ⟨⟨_, cast (congrArg STy.T (sem_arg sg A p (hwf d i τ hm)).symm) aj⟩, rfl,
        to_cast (sem_arg sg A p (hwf d i τ hm)) _, fun h => by simp [isSelf] at h⟩
  let f : Fin ((sg d).args i).length → Val sg A := fun j => (arg j).choose
  have hf := fun j => (arg j).choose_spec
  refine ⟨i, hi, List.ofFn f, ?_, ?_⟩
  · have := typed_ofFn (ty := Val.ty) (cargs sg d i p) (fun j => f ⟨j.val, by simpa [cargs] using j.isLt⟩)
      (fun j => (hf ⟨j.val, by simpa [cargs] using j.isLt⟩).1.trans
        (List.getElem_map (argTy d p) (l := (sg d).args i) (i := j.val) (h := j.isLt)).symm)
    have e : (cargs sg d i p).length = ((sg d).args i).length := by simp [cargs]
    rwa [ofFn_cast e f] at this
  · unfold mk tree
    congr 2
    congr 1
    · funext j; simpa using (hf j).2.1.symm
    · funext j h
      simpa using (show k j h = (f j).to (Wty (sg d) (Sarg sg A d p)) from ((hf j).2.2 h).symm)

/-- the standard model of declarations the checker accepts is a model of the rules -/
theorem std_ok (hwf : WF sg) (A : Nat → STy) : Std sg (std sg A) where
  conOK := rfl
  arity _ := rfl
  built d p x hx := by
    obtain ⟨i, hi, vs, hv, rfl⟩ := std_built hwf d p x hx
    exact ⟨i, hi, vs, hv, ((con_exists (d, i) _).choose_spec.2 hi p rfl vs hv).symm⟩
end YUP.Ext
