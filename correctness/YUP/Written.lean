/-
  YUP formalisation: the rules for proofs as they are written in the notes (Sections 2, 4 to 9, 10.3, 11, 13.5, 14, 16.3
  and 17), with names for variables and hypotheses, proof terms, and only the premises that the notes have.

  `Pf S ψ φ Γ p A` is ψ ; Γ ⊢ p : A. Here ψ and Γ have the newest entry first, a name can be used again, and the newest
  entry with a name is the one that is meant (`Newest`).
  - `Pf.dv`: what these rules prove from well-formed hypotheses, in a well-formed file, is proven by the rules `Dv` of
    Notes.lean. So the premises that only `Dv` has always hold, and `Dv` does not have fewer proofs. It can have more:
    it can use an entry that has the name _ or that is hidden by a newer one.
  - `NFile.OK.tr`: a file that is well formed by these rules is one by those of Notes.lean, so that the theorems of
    Files.lean are about it; `written_sound`, `written_falsity`: two of them.

  What is still written differently from the notes:
  - names, constructors, types and declared types are numbers, and _ is 0; prop is an abstract type;
  - ψ is in two parts, for x : τ and for P : prop; x_τ with x ∈ Σ is `inst x τ`, and is not hidden by a variable x;
  - a list, a number or a pair is a constructor with arguments, so the rules of Section 2 for them are `NTp.con` and
    `NTp.app`, and those of Section 7 are `ind`;
  - terms have no quantifiers, so (eq), (evaluation) and (injectivity) are about their translation, which only adds
    the types of the variables;
  - (entry), (instance) and (constructor) ask that the types σ̄ are well formed, and (∀prop L) has the instantiations of Section 11.5.
-/
import YUP.Names
import YUP.WellTyped
import YUP.Files
namespace YUP.Ext

/-! ## Contexts and files -/

/-- Section 4.1: x : a ∈ Γ, where the newest entry with a name is the one that is meant -/
inductive Newest {α : Type} (x : Nat) (a : α) : List (Nat × α) → Prop where
  | head {Γ} : Newest x a ((x, a) :: Γ)
  | tail {Γ y b} : Newest x a Γ → x ≠ y → Newest x a ((y, b) :: Γ)

/-- the type of x in ψ -/
def tyOf : List (Nat × Ty) → Nat → Ty
  | [], _ => .tnil
  | (y, τ) :: ψ, x => if x = y then τ else tyOf ψ x

/-- an entry [H] : A of a file -/
structure NItem where
  name : Nat
  a : NF
  thm : Bool

structure NFile where
  dt   : Nat → Decl
  sig  : Nat → Option Ty
  sigP : Nat → Prop
  ents : List NItem

def NItem.tr (it : NItem) : Item := ⟨it.a.tr (tyOf []), it.thm⟩
/-- the file with indices -/
def NFile.tr (S : NFile) : File := ⟨S.dt, S.sig, S.sigP, S.ents.map NItem.tr⟩
/-- Γ₀, the newest first -/
def NFile.hyps (S : NFile) : List (Nat × NF) := S.ents.reverse.map fun it => (it.name, it.a)

/-! ## Sections 2, 11.2 and 17.2: terms and propositions -/

/-- ψ ⊢ t : τ -/
inductive NTp (S : NFile) (ψ : List (Nat × Ty)) : NTm → Ty → Prop where
  | var {x τ} : Newest x τ ψ → NTp S ψ (.var x) τ
  /-- (instance) -/
  | inst {x τ} (σ : Nat → Ty) : S.sig x = some τ → (∀ i, S.tr.type (σ i)) → NTp S ψ (.inst x (τ.subst σ)) (τ.subst σ)
  /-- (constructor) -/
  | con {c τ} : ConAt S.dt c τ → NTp S ψ (.con c τ) τ
  | app {t t' τ τ'} : NTp S ψ t (.arrow τ τ') → NTp S ψ t' τ → NTp S ψ (.app t t') τ'

/-- ψ ⊢ A prop -/
inductive NPrp (S : NFile) : List (Nat × Ty) → List Nat → NF → Prop where
  | top {ψ φ} : NPrp S ψ φ .top
  | bot {ψ φ} : NPrp S ψ φ .bot
  | and {ψ φ a b} : NPrp S ψ φ a → NPrp S ψ φ b → NPrp S ψ φ (.and a b)
  | or {ψ φ a b} : NPrp S ψ φ a → NPrp S ψ φ b → NPrp S ψ φ (.or a b)
  | imp {ψ φ a b} : NPrp S ψ φ a → NPrp S ψ φ b → NPrp S ψ φ (.imp a b)
  | eq {ψ φ t t' τ} : S.tr.type τ → NTp S ψ t τ → NTp S ψ t' τ → NPrp S ψ φ (.eq t t' τ)
  | all {ψ φ x τ a} : S.tr.type τ → NPrp S ((x, τ) :: ψ) φ a → NPrp S ψ φ (.all x τ a)
  | ex {ψ φ x τ a} : S.tr.type τ → NPrp S ((x, τ) :: ψ) φ a → NPrp S ψ φ (.ex x τ a)
  /-- (prop-var) -/
  | pv {ψ φ P} : P ∈ φ ∨ S.sigP P → NPrp S ψ φ (.pv P)
  /-- (∀prop-prop) -/
  | allP {ψ φ P a} : NPrp S ψ (P :: φ) a → NPrp S ψ φ (.allP P a)
  /-- (term-prop) -/
  | tp {ψ φ t} : NTp S ψ t .prop → NPrp S ψ φ (.tp t)

/-- [ā ↦ σ̄] t -/
def NTm.instT (σ : Nat → Ty) : NTm → NTm
  | .var x => .var x
  | .inst x τ => .inst x (τ.subst σ)
  | .con c τ => .con c (τ.subst σ)
  | .app t u => .app (t.instT σ) (u.instT σ)
/-- [ā ↦ σ̄] A -/
def NF.instT (σ : Nat → Ty) : NF → NF
  | .and a b => .and (a.instT σ) (b.instT σ)
  | .or a b => .or (a.instT σ) (b.instT σ)
  | .imp a b => .imp (a.instT σ) (b.instT σ)
  | .eq t u τ => .eq (t.instT σ) (u.instT σ) (τ.subst σ)
  | .all x τ a => .all x (τ.subst σ) (a.instT σ)
  | .ex x τ a => .ex x (τ.subst σ) (a.instT σ)
  | .allP P a => .allP P (a.instT σ)
  | .tp t => .tp (t.instT σ)
  | a => a

/-! ## Proofs -/

/-- [H], or [H] : A with an annotation (Section 10.3) -/
abbrev HRef := Nat × Option NF

/-- s ::= . | [H] , s | t , s -/
inductive SArg where
  | h (H : HRef)
  | t (t : NTm)

inductive Pr where
  | tt | absurd (H : HRef) | pair (p q : Pr) | letPair (H' H'' : Nat) (H : HRef) (p : Pr)
  | left (p : Pr) | right (p : Pr) | cases (H : HRef) (H' : Nat) (p : Pr) (H'' : Nat) (q : Pr)
  | assume (a : NF) (H : Nat) (p : Pr) | via (p : Pr) (b : NF) (H' : Nat) (H : HRef) (q : Pr)
  | by (H : HRef) | therefore (p : Pr) (a : NF)
  | choose (t : NTm) (p : Pr) | letEx (y H' : Nat) (H : HRef) (p : Pr)
  | assumeVar (y : Nat) (τ : Ty) (p : Pr) | letAll (H' : Nat) (H : HRef) (t : NTm) (p : Pr)
  | ind (xs Hs : Nat → List Nat) (ps : Nat → Pr)
  | eq (Hs : List HRef) | eval (Hs : List HRef)
  | label (H : Nat) (a : NF) (spf p : Pr) | withS (H : HRef) (s : List SArg)
  | assumeProp (P : Nat) (p : Pr) | get (H' : Nat) (H : HRef) (ins : List (Nat × NF)) (p : Pr)
  | distinct | inject

/-- Section 9.1: the simple proofs spf, with Choose t ; spf of Section 17.7 -/
def Pr.simple : Pr → Prop
  | .tt | .by _ | .withS _ _ | .eq _ | .eval _ | .distinct | .inject => True
  | .pair p q => p.simple ∧ q.simple
  | .left p | .right p | .therefore p _ | .choose _ p => p.simple
  | _ => False

/-- Γ₀ ; Γ ⊢ [H] : A -/
inductive NHyp (S : NFile) (ψ : List (Nat × Ty)) (φ : List Nat) (Γ : List (Nat × NF)) : HRef → NF → Prop where
  /-- (entry): no newer hypothesis has the name H -/
  | entry {H a} (σ : Nat → Ty) : Newest H a S.hyps → (∀ g ∈ Γ, g.1 ≠ H) → H ≠ 0 → (∀ i, S.tr.type (σ i)) →
      NHyp S ψ φ Γ (H, none) (a.instT σ)
  /-- (hypothesis) -/
  | hypothesis {H a} : Newest H a Γ → H ≠ 0 → NHyp S ψ φ Γ (H, none) a
  /-- (annotation) -/
  | annotation {H a b} : NHyp S ψ φ Γ (H, none) a → NPrp S ψ φ b → Aeq a b → NHyp S ψ φ Γ (H, some b) b

/-- y ∉ FV(Γ₀ , Γ , A , ...) -/
def NFresh (S : NFile) (Γ : List (Nat × NF)) (as : List NF) (y : Nat) : Prop :=
  (∀ it ∈ S.ents, ¬ it.a.FV y) ∧ (∀ g ∈ Γ, ¬ g.2.FV y) ∧ ∀ a ∈ as, ¬ a.FV y
def NFreshP (S : NFile) (Γ : List (Nat × NF)) (as : List NF) (P : Nat) : Prop :=
  (∀ it ∈ S.ents, ¬ it.a.FVP P) ∧ (∀ g ∈ Γ, ¬ g.2.FVP P) ∧ ∀ a ∈ as, ¬ a.FVP P

/-- Section 9.2: ψ ; Γ ⊢ s : A ≫ C -/
inductive NSpine (S : NFile) (ψ : List (Nat × Ty)) (φ : List Nat) (Γ : List (Nat × NF)) : List SArg → NF → NF → Prop where
  /-- (id-spine-app) -/
  | id {a} : NSpine S ψ φ Γ [] a a
  /-- (⊃-spine-app) -/
  | imp {H s a a' b c} : NHyp S ψ φ Γ H a' → NSpine S ψ φ Γ s b c → Aeq a a' → NSpine S ψ φ Γ (.h H :: s) (.imp a b) c
  /-- (∀-spine-app) -/
  | all {t s x τ a a' c} : NTp S ψ t τ → Sub x t a a' → NSpine S ψ φ Γ s a' c → NSpine S ψ φ Γ (.t t :: s) (.all x τ a) c

/-- Section 11.5: ψ ; Γ ⊢ ins : A ≫ C -/
inductive NIns (S : NFile) (ψ : List (Nat × Ty)) (φ : List Nat) : List (Nat × NF) → NF → NF → Prop where
  /-- (id-ins) -/
  | id {a} : NIns S ψ φ [] a a
  /-- (∀prop-spine-app) -/
  | step {P b ins a a' c} : NPrp S ψ φ b → SubP P b a a' → NIns S ψ φ ins a' c → NIns S ψ φ ((P, b) :: ins) (.allP P a) c

/-- c t₁ ... tₙ -/
def napps (h : NTm) (ts : List NTm) : NTm := ts.foldl .app h

/-- the x_{i,j} with τ_{i,j} = ā T -/
def recs (xs : List Nat) (as : List Arg) : List Nat := ((xs.zip as).filter fun q => isSelf q.2).map (·.1)

/-- | t |, for t with variables from ψ -/
abbrev NTm.er (ψ : List (Nat × Ty)) (t : NTm) : UTm := (t.tr (tyOf ψ)).erase

/-- ψ ; Γ ⊢ p : A -/
inductive Pf (S : NFile) : List (Nat × Ty) → List Nat → List (Nat × NF) → Pr → NF → Prop where
  /-- (⊤R) -/
  | topR {ψ φ Γ} : Pf S ψ φ Γ .tt .top
  /-- (⊥L) -/
  | botL {ψ φ Γ H c} : NHyp S ψ φ Γ H .bot → Pf S ψ φ Γ (.absurd H) c
  /-- (∧L) -/
  | andL {ψ φ Γ H H' H'' a b p c} : NHyp S ψ φ Γ H (.and a b) → Pf S ψ φ ((H'', b) :: (H', a) :: Γ) p c →
      Pf S ψ φ Γ (.letPair H' H'' H p) c
  /-- (∧R) -/
  | andR {ψ φ Γ a b p q} : Pf S ψ φ Γ p a → Pf S ψ φ Γ q b → Pf S ψ φ Γ (.pair p q) (.and a b)
  /-- (∨L) -/
  | orL {ψ φ Γ H H' H'' a b p q c} : NHyp S ψ φ Γ H (.or a b) → Pf S ψ φ ((H', a) :: Γ) p c → Pf S ψ φ ((H'', b) :: Γ) q c →
      Pf S ψ φ Γ (.cases H H' p H'' q) c
  /-- (∨R₁) -/
  | orR1 {ψ φ Γ a b p} : Pf S ψ φ Γ p a → Pf S ψ φ Γ (.left p) (.or a b)
  /-- (∨R₂) -/
  | orR2 {ψ φ Γ a b q} : Pf S ψ φ Γ q b → Pf S ψ φ Γ (.right q) (.or a b)
  /-- (⊃L), not used: YUP has no syntax for it -/
  | impL {ψ φ Γ H H' a b p q c} : NHyp S ψ φ Γ H (.imp a b) → Pf S ψ φ Γ p a → Pf S ψ φ ((H', b) :: Γ) q c →
      Pf S ψ φ Γ (.via p b H' H q) c
  /-- (⊃R) -/
  | impR {ψ φ Γ H a b p} : Pf S ψ φ ((H, a) :: Γ) p b → Pf S ψ φ Γ (.assume a H p) (.imp a b)
  /-- (by) -/
  | by {ψ φ Γ H a} : NHyp S ψ φ Γ H a → Pf S ψ φ Γ (.by H) a
  /-- (therefore) -/
  | therefore {ψ φ Γ a p} : Pf S ψ φ Γ p a → Pf S ψ φ Γ (.therefore p a) a
  /-- (∃R) -/
  | exR {ψ φ Γ x τ a a' t p} : NTp S ψ t τ → Sub x t a a' → Pf S ψ φ Γ p a' → Pf S ψ φ Γ (.choose t p) (.ex x τ a)
  /-- (∃L) -/
  | exL {ψ φ Γ H H' x y τ a a' p c} : NHyp S ψ φ Γ H (.ex x τ a) → Sub x (.var y) a a' →
      Pf S ((y, τ) :: ψ) φ ((H', a') :: Γ) p c → NFresh S Γ [.ex x τ a, c] y → Pf S ψ φ Γ (.letEx y H' H p) c
  /-- (∀R) -/
  | allR {ψ φ Γ x y τ a a' p} : Sub x (.var y) a a' → Pf S ((y, τ) :: ψ) φ Γ p a' → NFresh S Γ [.all x τ a] y →
      Pf S ψ φ Γ (.assumeVar y τ p) (.all x τ a)
  /-- (∀L), not used: YUP has no syntax for it -/
  | allL {ψ φ Γ H H' x τ a a' t p c} : NHyp S ψ φ Γ H (.all x τ a) → NTp S ψ t τ → Sub x t a a' →
      Pf S ψ φ ((H', a') :: Γ) p c → Pf S ψ φ Γ (.letAll H' H t p) c
  /-- Section 6.4, (=α) -/
  | alpha {ψ φ Γ p a b} : Pf S ψ φ Γ p a → Aeq a b → Pf S ψ φ Γ p b
  /-- Section 10.3, (annotation-new): the hypothesis A of a rule is annotated with B -/
  | annotationNew {ψ φ Γ H a b p c} : Pf S ψ φ ((H, b) :: Γ) p c → NPrp S ψ φ b → Aeq a b → Pf S ψ φ ((H, a) :: Γ) p c
  /-- Sections 7 and 13.5, (induction-T): x̄ᵢ = xs i, H̄ᵢ = Hs i, and ih i x = [y ↦ x] C -/
  | ind {ψ φ Γ y d q c xs Hs ps} (cs : Nat → NF) (ih : Nat → Nat → NF) :
      (∀ i, i < (S.dt d).ctors.length →
        (xs i).length = ar S.dt (d, i) ∧ (Hs i).length = (recs (xs i) ((S.dt d).args i)).length ∧
        Sub y (napps (.con (d, i) (arrows (cargs S.dt d i q) (.data d q))) ((xs i).map .var)) c (cs i) ∧
        (∀ x ∈ recs (xs i) ((S.dt d).args i), Sub y (.var x) c (ih i x)) ∧
        (xs i).Nodup ∧ ∀ x ∈ xs i, NFresh S Γ [.all y (.data d q) c] x) →
      (∀ i, i < (S.dt d).ctors.length →
        Pf S ((xs i).zip (cargs S.dt d i q) ++ ψ) φ
          (((Hs i).zip ((recs (xs i) ((S.dt d).args i)).map (ih i))).reverse ++ Γ) (ps i) (cs i)) →
      Pf S ψ φ Γ (.ind xs Hs ps) (.all y (.data d q) c)
  /-- Sections 8.2 and 17.4, (eq) -/
  | byEq {ψ φ Γ Hs t u τ} (E : List (NTm × NTm)) : (∀ H ∈ Hs, ∃ p ∈ E, ∃ τ', NHyp S ψ φ Γ H (.eq p.1 p.2 τ')) →
      (∀ p ∈ E, ∃ H ∈ Hs, ∃ τ', NHyp S ψ φ Γ H (.eq p.1 p.2 τ')) →
      Eqv (E.map fun p => (p.1.er ψ, p.2.er ψ)) (t.er ψ) (u.er ψ) → Pf S ψ φ Γ (.eq Hs) (.eq t u τ)
  /-- Sections 16.3 and 17.4, (evaluation): E has aᵢ , bᵢ and aᵢ⇓ , bᵢ⇓ -/
  | byEval {ψ φ Γ Hs t u τ t' u'} (E : List ((NTm × NTm) × (Tm × Tm))) :
      (∀ H ∈ Hs, ∃ p ∈ E, ∃ τ', NHyp S ψ φ Γ H (.eq p.1.1 p.1.2 τ')) →
      (∀ p ∈ E, (∃ H ∈ Hs, ∃ τ', NHyp S ψ φ Γ H (.eq p.1.1 p.1.2 τ')) ∧
        Nf S.tr ψ (p.1.1.tr (tyOf ψ)) p.2.1 ∧ Nf S.tr ψ (p.1.2.tr (tyOf ψ)) p.2.2) →
      Nf S.tr ψ (t.tr (tyOf ψ)) t' → Nf S.tr ψ (u.tr (tyOf ψ)) u' →
      Eqv (E.map fun p => (p.2.1.erase, p.2.2.erase)) t'.erase u'.erase → Pf S ψ φ Γ (.eval Hs) (.eq t u τ)
  /-- Section 9.1, (hyp-label) -/
  | label {ψ φ Γ H a spf p c} : NPrp S ψ φ a → spf.simple → Pf S ψ φ Γ spf a → Pf S ψ φ ((H, a) :: Γ) p c →
      Pf S ψ φ Γ (.label H a spf p) c
  /-- Section 9.1, (spine-app) -/
  | spine {ψ φ Γ H s a b c} : NHyp S ψ φ Γ H a → NSpine S ψ φ Γ s a b → Aeq b c → Pf S ψ φ Γ (.withS H s) c
  /-- Section 11.4, (∀prop R) -/
  | allPR {ψ φ Γ P p a} : Pf S ψ (P :: φ) Γ p a → NFreshP S Γ [.allP P a] P → Pf S ψ φ Γ (.assumeProp P p) (.allP P a)
  /-- Section 11.4, (∀prop L), for one or more (P , B) with the rules of Section 11.5 -/
  | allPL {ψ φ Γ H H' ins a a' p c} : NHyp S ψ φ Γ H a → NIns S ψ φ ins a a' → Pf S ψ φ ((H', a') :: Γ) p c →
      Pf S ψ φ Γ (.get H' H ins p) c
  /-- Section 14.1, (distinctness) -/
  | distinct {ψ φ Γ c d τc τd τ ts us} : c ≠ d → ts.length = ar S.dt c → us.length = ar S.dt d →
      NTp S ψ (napps (.con c τc) ts) τ → NTp S ψ (napps (.con d τd) us) τ →
      Pf S ψ φ Γ .distinct (.imp (.eq (napps (.con c τc) ts) (napps (.con d τd) us) τ) .bot)
  /-- Section 14.1, (injectivity) -/
  | inject {ψ φ Γ c tys τ ts us b} : tys.length = ar S.dt c → ts.length = ar S.dt c → us.length = ar S.dt c →
      NTp S ψ (napps (.con c (arrows tys τ)) ts) τ → NTp S ψ (napps (.con c (arrows tys τ)) us) τ →
      Eqs (ts.map (NTm.tr (tyOf ψ))) (us.map (NTm.tr (tyOf ψ))) tys (b.tr (tyOf ψ)) →
      Pf S ψ φ Γ .inject (.imp (.eq (napps (.con c (arrows tys τ)) ts) (napps (.con c (arrows tys τ)) us) τ) b)

/-- Section 17.3: ⊢ Γ₀ -/
inductive NOk (S : NFile) : List NItem → Prop where
  | nil : NOk S []
  /-- (definition) -/
  | definition {l H a} : NOk S l → NPrp { S with ents := l } [] [] a → NOk S (l ++ [⟨H, a, false⟩])
  /-- (theorem) -/
  | theorem {l H a p} : NOk S l → NPrp { S with ents := l } [] [] a → Pf { S with ents := l } [] [] [] p a →
      NOk S (l ++ [⟨H, a, true⟩])

structure NFile.OK (S : NFile) : Prop where
  decls : ∀ d, DeclOK S.dt d
  sig   : ∀ x τ, S.sig x = some τ → S.tr.type τ
  ents  : NOk S S.ents

/-! ## Names and types of variables -/

theorem Newest.mem {α : Type} {x : Nat} {a : α} {Γ} (h : Newest x a Γ) : (x, a) ∈ Γ := by
  induction h with
  | head => exact .head _
  | tail _ _ ih => exact .tail _ ih
theorem Newest.ty {x τ ψ} (h : Newest x τ ψ) : tyOf ψ x = τ := by
  induction h with
  | head => simp [tyOf]
  | tail _ h ih => simp [tyOf, h, ih]

theorem tyOf_zip {ψ} : ∀ {xs : List Nat} {ts : List Ty}, xs.Nodup → ∀ q ∈ xs.zip ts, tyOf (xs.zip ts ++ ψ) q.1 = q.2
  | [], _, _, q, h => by simp at h
  | _ :: _, [], _, q, h => by simp at h
  | x :: xs, t :: ts, hn, q, h => by
    simp only [List.nodup_cons] at hn
    simp only [List.zip_cons_cons, List.mem_cons] at h
    rcases h with rfl | h
    · simp [tyOf]
    · have : q.1 ≠ x := by rintro e; exact hn.1 (e ▸ (List.of_mem_zip h).1)
      simp only [List.zip_cons_cons, List.cons_append, tyOf, this, ite_false]; exact tyOf_zip hn.2 q h
theorem tyOf_skip {ψ w} : ∀ {xs : List Nat} {ts : List Ty}, w ∉ xs → tyOf (xs.zip ts ++ ψ) w = tyOf ψ w
  | [], _, _ => by simp
  | _ :: _, [], _ => by simp
  | x :: xs, t :: ts, h => by
    simp only [List.mem_cons, not_or] at h
    simp only [List.zip_cons_cons, List.cons_append, tyOf, h.1, ite_false]; exact tyOf_skip h.2

/-- only the types of the free variables matter -/
theorem tr_agree {ρ ρ' : Nat → Ty} (a : NF) (h : ∀ w, a.FV w → ρ w = ρ' w) : a.tr ρ = a.tr ρ' :=
  a.trE_congr (fun w hw => by simp only [free, h w (.inl hw)]) fun _ _ => rfl
theorem body_agree {ρ ρ' : Nat → Ty} {x τ} (a : NF) (h : ∀ w, (NF.all x τ a).FV w → ρ w = ρ' w) : a.body ρ x = a.body ρ' x := by
  have := tr_agree _ h; simp only [NF.tr, NF.trE, F.all.injEq, true_and] at this; exact this

/-! ## Typing -/

variable {S : NFile}

theorem Tp.up {S : File} {ψ Δ t τ τ'} (h : Tp S ψ Δ t τ) : Tp S ψ (τ' :: Δ) t.up τ := by
  induction h with
  | bv h => exact .bv (by simpa using h)
  | var h => exact .var h
  | inst σ h hσ => exact .inst σ h hσ
  | con h => exact .con h
  | app _ _ iha ihb => exact .app iha ihb

theorem NTp.trE {ψ ψ' Δ t τ} {e : Nat → Tm} (h : NTp S ψ t τ) (he : ∀ x τ, Newest x τ ψ → Tp S.tr ψ' Δ (e x) τ) :
    Tp S.tr ψ' Δ (t.trE e) τ := by
  induction h with
  | var h => exact he _ _ h
  | inst σ h hσ => exact .inst σ h hσ
  | con h => exact .con h
  | app _ _ iha ihb => exact .app iha ihb

theorem free_ok {ψ : List (Nat × Ty)} : ∀ x τ, Newest x τ ψ → Tp S.tr ψ [] (free (tyOf ψ) x) τ :=
  fun x τ h => by simp only [free, h.ty]; exact .var h.mem

/-- ψ ⊢ t : τ in the notes gives `Tp` -/
theorem NTp.tr {ψ t τ} (h : NTp S ψ t τ) : Tp S.tr ψ [] (t.tr (tyOf ψ)) τ := h.trE free_ok

theorem NPrp.trE {ψ φ a} (h : NPrp S ψ φ a) : ∀ {ψ' φ' Δ m} {e : Nat → Tm} {p : Nat → F},
    (∀ x τ, Newest x τ ψ → Tp S.tr ψ' Δ (e x) τ) →
    (∀ P, P ∈ φ ∨ S.sigP P → (∃ j, j < m ∧ p P = .pb j) ∨ ∃ Q, p P = .pv Q ∧ (Q ∈ φ' ∨ S.sigP Q)) →
    Prp S.tr ψ' φ' Δ m (a.trE e p) := by
  have hb : ∀ {ψ ψ' Δ x τ} {e : Nat → Tm}, (∀ x τ, Newest x τ ψ → Tp S.tr ψ' Δ (e x) τ) →
      ∀ y σ, Newest y σ ((x, τ) :: ψ) → Tp S.tr ψ' (τ :: Δ) (bind x e y) σ := by
    intro ψ ψ' Δ x τ e he y σ h
    cases h with
    | head => simp only [bind, ite_true]; exact .bv rfl
    | tail h hne => simp only [bind, hne, ite_false]; exact (he _ _ h).up
  induction h with
  | top => intros; exact .top
  | bot => intros; exact .bot
  | and _ _ iha ihb => intro ψ' φ' Δ m e p h h'; exact .and (iha h h') (ihb h h')
  | or _ _ iha ihb => intro ψ' φ' Δ m e p h h'; exact .or (iha h h') (ihb h h')
  | imp _ _ iha ihb => intro ψ' φ' Δ m e p h h'; exact .imp (iha h h') (ihb h h')
  | eq hτ h1 h2 => intro ψ' φ' Δ m e p h h'; exact .eq hτ (h1.trE h) (h2.trE h)
  | all hτ _ ih => intro ψ' φ' Δ m e p h h'; exact .all hτ (ih (hb h) h')
  | ex hτ _ ih => intro ψ' φ' Δ m e p h h'; exact .ex hτ (ih (hb h) h')
  | @pv _ _ P hP =>
    intro ψ' φ' Δ m e p h h'; simp only [NF.trE]
    rcases h' P hP with ⟨j, hj, e⟩ | ⟨Q, e, hQ⟩ <;> rw [e]
    · exact .pb hj
    · exact .pv hQ
  | @allP _ _ P _ _ ih =>
    intro ψ' φ' Δ m e p h h'
    refine .allP (ih h fun Q hQ => ?_)
    by_cases hQP : Q = P
    · exact .inl ⟨0, by omega, by simp [bindP, hQP]⟩
    · rcases h' Q (hQ.imp (fun h => (List.mem_cons.mp h).resolve_left hQP) id) with ⟨j, hj, e⟩ | ⟨R, e, hR⟩
      · exact .inl ⟨j + 1, by omega, by simp [bindP, hQP, e, F.upP]⟩
      · exact .inr ⟨R, by simp [bindP, hQP, e, F.upP], hR⟩
  | tp h1 => intro ψ' φ' Δ m e p h h'; exact .tp (h1.trE h)

/-- ψ ⊢ A prop in the notes gives `Prp` -/
theorem NPrp.tr {ψ φ a} (h : NPrp S ψ φ a) : Prp S.tr ψ φ [] 0 (a.tr (tyOf ψ)) :=
  h.trE free_ok fun P hP => .inr ⟨P, rfl, hP⟩

theorem NTp.closed {ψ t τ} (h : NTp S ψ t τ) : ∀ x, t.fvar x → ∃ τ, Newest x τ ψ := by
  induction h with
  | var h => rintro x rfl; exact ⟨_, h⟩
  | app _ _ iha ihb => exact fun x h => h.elim (iha x) (ihb x)
  | _ => exact fun _ h => h.elim
theorem NPrp.closed {ψ φ a} (h : NPrp S ψ φ a) : ∀ x, a.fvar x → ∃ τ, Newest x τ ψ := by
  induction h with
  | and _ _ iha ihb | or _ _ iha ihb | imp _ _ iha ihb => exact fun x h => h.elim (iha x) (ihb x)
  | eq _ h1 h2 => exact fun x h => h.elim (h1.closed x) (h2.closed x)
  | all _ _ ih | ex _ _ ih =>
    rintro x ⟨h, hne⟩; obtain ⟨τ, h⟩ := ih x h
    cases h with
    | head => exact absurd rfl hne
    | tail h _ => exact ⟨τ, h⟩
  | allP _ ih => exact ih
  | tp h => exact h.closed
  | _ => exact fun _ h => h.elim

/-! ## Instances of entries -/

theorem NTm.instT_trE {σ : Nat → Ty} {e e' : Nat → Tm} : ∀ t : NTm, (∀ w, t.fvar w → (e w).inst σ = e' w) →
    (t.instT σ).trE e' = (t.trE e).inst σ
  | .var _, h => (h _ rfl).symm
  | .inst _ _, _ | .con _ _, _ => rfl
  | .app t u, h => by
    simp only [NTm.instT, NTm.trE, Tm.inst, instT_trE t fun w hw => h w (.inl hw), instT_trE u fun w hw => h w (.inr hw)]

theorem Tm.up_inst (σ) : ∀ t : Tm, t.up.inst σ = (t.inst σ).up
  | .bv _ | .cn _ _ | .con _ _ => rfl
  | .app a b => by simp only [Tm.up, Tm.inst, up_inst σ a, up_inst σ b]

theorem NF.instT_trE {σ : Nat → Ty} : ∀ (a : NF) {e e' : Nat → Tm} {p : Nat → F}, (∀ w, a.fvar w → (e w).inst σ = e' w) →
    (∀ w, (∃ j, p w = .pb j) ∨ ∃ Q, p w = .pv Q) → (a.instT σ).trE e' p = (a.trE e p).inst σ := by
  intro a
  have hb : ∀ {φ : Nat → Prop} {x} {e e' : Nat → Tm}, (∀ w, φ w ∧ w ≠ x → (e w).inst σ = e' w) →
      ∀ w, φ w → (bind x e w).inst σ = bind x e' w := by
    intro φ x e e' h w hw; simp only [bind]; split
    · rfl
    · rw [Tm.up_inst, h w ⟨hw, by assumption⟩]
  induction a with
  | and a b iha ihb | or a b iha ihb | imp a b iha ihb =>
    intro e e' p h h'
    simp only [NF.instT, NF.trE, F.inst, iha (fun w hw => h w (.inl hw)) h', ihb (fun w hw => h w (.inr hw)) h']
  | eq t u =>
    intro e e' p h _
    simp only [NF.instT, NF.trE, F.inst, NTm.instT_trE t fun w hw => h w (.inl hw), NTm.instT_trE u fun w hw => h w (.inr hw)]
  | tp t => intro e e' p h _; simp only [NF.instT, NF.trE, F.inst, NTm.instT_trE t h]
  | all x τ a ih | ex x τ a ih => intro e e' p h h'; simp only [NF.instT, NF.trE, F.inst, ih (hb h) h']
  | pv P => intro e e' p _ h'; rcases h' P with ⟨_, e⟩ | ⟨_, e⟩ <;> simp only [NF.instT, NF.trE, e, F.inst]
  | allP P a ih =>
    intro e e' p h h'
    simp only [NF.instT, NF.trE, F.inst]
    rw [ih h fun w => ?_]
    simp only [bindP]; split
    · exact .inl ⟨0, rfl⟩
    · rcases h' w with ⟨j, hj⟩ | ⟨Q, hj⟩ <;> rw [hj]
      · exact .inl ⟨_, rfl⟩
      · exact .inr ⟨_, rfl⟩
  | _ => intros; rfl

/-- an instance of an entry, which has no free variables, is the instance of its translation -/
theorem inst_tr {φ σ a} (ρ : Nat → Ty) (h : NPrp S [] φ a) : (a.instT σ).tr ρ = (a.tr (tyOf [])).inst σ :=
  a.instT_trE (fun w hw => by obtain ⟨_, h⟩ := h.closed w hw; cases h) env_pv.var

/-! ## From these rules to those of Notes.lean -/

/-- Γ with indices -/
def ctxF (ψ : List (Nat × Ty)) (Γ : List (Nat × NF)) : List F := Γ.map fun g => g.2.tr (tyOf ψ)

/-- ψ ⊢ Γ -/
def WfC (S : NFile) (ψ : List (Nat × Ty)) (φ : List Nat) (Γ : List (Nat × NF)) : Prop :=
  ∀ g ∈ Γ, Prp S.tr ψ φ [] 0 (g.2.tr (tyOf ψ))

/-- the entries are well formed -/
def WfE (S : NFile) : Prop := ∀ it ∈ S.ents, NPrp S [] [] it.a

theorem WfC.cons {ψ φ Γ H a} (h : WfC S ψ φ Γ) (ha : Prp S.tr ψ φ [] 0 (a.tr (tyOf ψ))) : WfC S ψ φ ((H, a) :: Γ) := by
  intro g hg
  rcases List.mem_cons.mp hg with rfl | hg
  · exact ha
  · exact h g hg

theorem mem_ctxF {ψ Γ H a} (h : (H, a) ∈ Γ) : a.tr (tyOf ψ) ∈ ctxF ψ Γ := List.mem_map.mpr ⟨_, h, rfl⟩

/-- a cited hypothesis is one, and is well formed -/
theorem NHyp.dv {ψ φ Γ H a} (h0 : WfE S) (hΓ : WfC S ψ φ Γ) (h : NHyp S ψ φ Γ H a) :
    Hyp S.tr (ctxF ψ Γ) (a.tr (tyOf ψ)) ∧ Prp S.tr ψ φ [] 0 (a.tr (tyOf ψ)) := by
  induction h with
  | @entry H a σ hn _ _ hσ =>
    have := hn.mem
    simp only [NFile.hyps, List.mem_map, List.mem_reverse, Prod.mk.injEq] at this
    obtain ⟨it, hm, _, rfl⟩ := this
    rw [inst_tr _ (h0 it hm)]
    exact ⟨.entry (it := it.tr) σ (List.mem_map.mpr ⟨it, hm, rfl⟩) hσ, (h0 it hm).tr.inst hσ⟩
  | hypothesis hn _ => exact ⟨.hypothesis (mem_ctxF hn.mem), hΓ _ hn.mem⟩
  | annotation _ hb he ih => exact ⟨alpha_hyp ih.1 he, hb.tr⟩

theorem NSpine.dv {ψ φ Γ s a c} (h0 : WfE S) (hΓ : WfC S ψ φ Γ) (h : NSpine S ψ φ Γ s a c) :
    Spine S.tr ψ (ctxF ψ Γ) (a.tr (tyOf ψ)) (c.tr (tyOf ψ)) := by
  induction h with
  | id => exact .id
  | imp hh _ he ih => exact .imp (by have := (hh.dv h0 hΓ).1; rwa [← aeq_iff_all.mp he] at this) ih
  | all ht hs _ ih => exact .all ht.tr (sub_tr _ hs ▸ ih)

theorem NIns.dv {ψ φ ins a c} (h : NIns S ψ φ ins a c) (ha : Prp S.tr ψ φ [] 0 (a.tr (tyOf ψ))) :
    Ins S.tr ψ φ (a.tr (tyOf ψ)) (c.tr (tyOf ψ)) ∧ Prp S.tr ψ φ [] 0 (c.tr (tyOf ψ)) := by
  induction h with
  | id => exact ⟨.id, ha⟩
  | step hb hs _ ih =>
    cases ha with | allP ha =>
    have h := ih (subP_tr _ hs ▸ ha.openP hb.tr)
    exact ⟨.step _ hb.tr (subP_tr _ hs ▸ h.1), h.2⟩

theorem fresh_dv {ψ Γ as y} (h : NFresh S Γ as y) : Fresh S.tr (as.map (NF.tr (tyOf ψ)) ++ ctxF ψ Γ) y := by
  refine ⟨fun it hit => ?_, fun g hg => ?_⟩
  · obtain ⟨it', h1, rfl⟩ := List.mem_map.mp hit; exact fun h' => h.1 it' h1 ((fv_tr _).mp h')
  · rcases List.mem_append.mp hg with hg | hg
    · obtain ⟨a, ha, rfl⟩ := List.mem_map.mp hg; exact fun h' => h.2.2 a ha ((fv_tr _).mp h')
    · obtain ⟨g', h1, rfl⟩ := List.mem_map.mp hg; exact fun h' => h.2.1 g' h1 ((fv_tr _).mp h')

theorem napps_tr (ρ) : ∀ (ts : List NTm) (h : NTm), (napps h ts).tr ρ = apps (h.tr ρ) (ts.map (NTm.tr ρ))
  | [], _ => rfl
  | t :: ts, h => napps_tr ρ ts (.app h t)

theorem eq_tr (ρ t u τ b) : (NF.imp (.eq t u τ) b).tr ρ = .imp (.eq (t.tr ρ) (u.tr ρ) τ) (b.tr ρ) := rfl

theorem snd_map {α β γ : Type} (f : β → γ) (h : γ → α) : ∀ {xs : List Nat} {ys : List β}, xs.length = ys.length →
    (xs.zip (ys.map f)).map (fun g => h g.2) = ys.map fun y => h (f y)
  | [], [], _ => rfl
  | [], _ :: _, e | _ :: _, [], e => by simp at e
  | _ :: xs, _ :: ys, e => by simp only [List.map_cons, List.zip_cons_cons, snd_map f h (xs := xs) (ys := ys) (by simpa using e)]

theorem vars_tr {ρ : Nat → Ty} : ∀ {xs : List Nat} {ts : List Ty}, xs.length = ts.length → (∀ q ∈ xs.zip ts, ρ q.1 = q.2) →
    (xs.map .var).map (NTm.tr ρ) = List.zipWith .cn xs ts
  | [], _, _, _ => by simp
  | _ :: _, [], h, _ => by simp at h
  | x :: xs, t :: ts, h, hq => by
    simp only [List.map_cons, List.zipWith_cons_cons, vars_tr (ρ := ρ) (xs := xs) (ts := ts) (by simpa using h)
      fun q hm => hq q (.tail _ hm)]
    rw [show NTm.tr ρ (.var x) = .cn x t by simp only [NTm.tr, NTm.trE, free, hq (x, t) (.head _)]]

theorem vars_typed {S : File} {ψ : List (Nat × Ty)} : ∀ {xs : List Nat} {ts : List Ty}, xs.length = ts.length →
    (∀ q ∈ xs.zip ts, q ∈ ψ) → TpL S ψ [] (List.zipWith .cn xs ts) ts
  | [], [], _, _ => .nil
  | [], _ :: _, h, _ | _ :: _, [], h, _ => by simp at h
  | x :: xs, t :: ts, h, hq => .cons (.var (hq _ (.head _))) (vars_typed (by simpa using h) fun q hm => hq q (.tail _ hm))

/-- **Every proof by the rules of the notes is one by the rules of Notes.lean.** All propositions in a proof are well formed
    when the file, the hypotheses and the goal are, so the premises that only `Dv` has always hold. -/
theorem Pf.dv {ψ φ Γ p a} (h0 : WfE S) (h : Pf S ψ φ Γ p a) : WfC S ψ φ Γ → Prp S.tr ψ φ [] 0 (a.tr (tyOf ψ)) →
    Dv S.tr ψ φ (ctxF ψ Γ) (a.tr (tyOf ψ)) := by
  -- a new variable y : τ, which is not free in Γ or in the propositions as
  have up : ∀ {ψ Γ as y τ}, NFresh S Γ as y → (∀ a ∈ as, a.tr (tyOf ((y, τ) :: ψ)) = a.tr (tyOf ψ)) ∧
      ctxF ((y, τ) :: ψ) Γ = ctxF ψ Γ := by
    intro ψ Γ as y τ hy
    have : ∀ a : NF, ¬ a.FV y → a.tr (tyOf ((y, τ) :: ψ)) = a.tr (tyOf ψ) := fun a ha =>
      tr_agree a fun w hw => by have : w ≠ y := by rintro rfl; exact ha hw
                                simp [tyOf, this]
    exact ⟨fun a ha => this a (hy.2.2 a ha), List.map_congr_left fun g hg => this _ (hy.2.1 g hg)⟩
  have wfup : ∀ {ψ φ Γ y τ}, ctxF ((y, τ) :: ψ) Γ = ctxF ψ Γ → WfC S ψ φ Γ → WfC S ((y, τ) :: ψ) φ Γ := by
    intro ψ φ Γ y τ he h g hg
    have : g.2.tr (tyOf ((y, τ) :: ψ)) ∈ ctxF ψ Γ := he ▸ mem_ctxF (H := g.1) hg
    obtain ⟨g', hg', e⟩ := List.mem_map.mp this
    exact e ▸ (h g' hg').mono (fun q => .tail _) fun _ => id
  have opn : ∀ {ψ x y τ a a'}, Sub x (.var y) a a' → (NF.all x τ a).tr (tyOf ((y, τ) :: ψ)) = (NF.all x τ a).tr (tyOf ψ) →
      a'.tr (tyOf ((y, τ) :: ψ)) = (a.body (tyOf ψ) x).openT 0 (.cn y τ) := by
    intro ψ x y τ a a' hs he
    simp only [NF.tr, NF.trE, F.all.injEq, true_and] at he
    rw [sub_tr _ hs, NF.body, he]; simp [NTm.tr, NTm.trE, free, tyOf]
  have eqh : ∀ {ψ φ Γ H t u τ}, WfC S ψ φ Γ → NHyp S ψ φ Γ H (.eq t u τ) →
      EqHyp S.tr ψ (ctxF ψ Γ) (t.tr (tyOf ψ)) (u.tr (tyOf ψ)) := by
    intro ψ φ Γ H t u τ hΓ h
    obtain ⟨h1, h2⟩ := h.dv h0 hΓ
    cases h2 with | eq _ ht hu => exact ⟨τ, h1, ht, hu⟩
  induction h with
  | topR => exact fun _ _ => .topR
  | botL h => exact fun hΓ _ => .botL (h.dv h0 hΓ).1
  | andL h _ ih =>
    intro hΓ hc
    obtain ⟨h1, h2⟩ := h.dv h0 hΓ
    cases h2 with | and ha hb =>
    exact .andL h1 ((ih ((hΓ.cons ha).cons hb) hc).same fun g => by simp only [ctxF, List.map_cons, List.mem_cons, or_left_comm])
  | andR _ _ iha ihb => intro hΓ hc; cases hc with | and ha hb => exact .andR (iha hΓ ha) (ihb hΓ hb)
  | orL h _ _ ih1 ih2 =>
    intro hΓ hc
    obtain ⟨h1, h2⟩ := h.dv h0 hΓ
    cases h2 with | or ha hb => exact .orL h1 (ih1 (hΓ.cons ha) hc) (ih2 (hΓ.cons hb) hc)
  | orR1 _ ih => intro hΓ hc; cases hc with | or ha _ => exact .orR1 (ih hΓ ha)
  | orR2 _ ih => intro hΓ hc; cases hc with | or _ hb => exact .orR2 (ih hΓ hb)
  | impL h _ _ iha ihc =>
    intro hΓ hc
    obtain ⟨h1, h2⟩ := h.dv h0 hΓ
    cases h2 with | imp ha hb => exact .impL h1 (iha hΓ ha) (ihc (hΓ.cons hb) hc)
  | impR _ ih => intro hΓ hc; cases hc with | imp ha hb => exact .impR (ih (hΓ.cons ha) hb)
  | «by» h => exact fun hΓ _ => .byH (h.dv h0 hΓ).1
  | therefore _ ih => exact ih
  | @exR ψ _ _ _ _ _ _ _ _ ht hs _ ih =>
    intro hΓ hc
    cases hc with | ex _ ha =>
    have e := sub_tr (tyOf ψ) hs
    exact .exR ht.tr (e ▸ ih hΓ (e ▸ ha.openT (Δ := []) ht.tr))
  | @exL ψ φ Γ H H' x y τ a a' p c h hs _ hy ih =>
    intro hΓ hc
    obtain ⟨h1, h2⟩ := h.dv h0 hΓ
    obtain ⟨e1, e2⟩ := up (ψ := ψ) (τ := τ) hy
    have hx : (NF.all x τ a).tr (tyOf ((y, τ) :: ψ)) = (NF.all x τ a).tr (tyOf ψ) := by
      have := e1 _ (.head _); simp only [NF.tr, NF.trE, F.ex.injEq, true_and] at this ⊢; rw [this]
    have e := opn hs hx
    have ec := e1 c (.tail _ (.head _))
    cases h2 with | ex _ ha =>
    have ha' := (ha.weak (ψ' := (y, τ) :: ψ) (Δ' := []) (fun q => .tail _) (fun _ => id) (Nat.le_refl _)).openT (Δ := []) (.var (.head _))
    have hw := (wfup e2 hΓ).cons (H := H') (a := a') (e ▸ ha')
    have hd := ih hw (ec ▸ hc.mono (fun q => .tail _) fun _ => id)
    rw [ec, ctxF, List.map_cons, e] at hd
    refine .exL y h1 (fresh_dv hy) ?_
    rw [← e2]; exact hd
  | @allR ψ φ Γ x y τ a a' p hs _ hy ih =>
    intro hΓ hc
    obtain ⟨e1, e2⟩ := up (ψ := ψ) (τ := τ) hy
    have e := opn hs (e1 _ (.head _))
    cases hc with | all _ ha =>
    have ha' := (ha.weak (ψ' := (y, τ) :: ψ) (Δ' := []) (fun q => .tail _) (fun _ => id) (Nat.le_refl _)).openT (Δ := []) (.var (.head _))
    have hd := ih (wfup e2 hΓ) (e ▸ ha')
    rw [e, e2] at hd
    exact .allR y (fresh_dv hy) hd
  | @allL ψ _ _ _ _ _ _ _ _ _ _ _ h ht hs _ ih =>
    intro hΓ hc
    obtain ⟨h1, h2⟩ := h.dv h0 hΓ
    cases h2 with | all _ ha =>
    have e := sub_tr (tyOf ψ) hs
    have hd := ih (hΓ.cons (e ▸ ha.openT (Δ := []) ht.tr)) hc
    rw [ctxF, List.map_cons, e] at hd
    exact .allL h1 ht.tr hd
  | @alpha ψ _ _ _ _ _ _ he ih => intro hΓ hc; have e := aeq_iff_all.mp he (tyOf ψ); exact e ▸ ih hΓ (e ▸ hc)
  | @ind ψ φ Γ y d q c xs Hs ps cs is hx _ ih =>
    intro hΓ hc
    cases hc with | all hτ ha =>
    cases hτ with | data _ hq =>
    have hq' := hq
    have hq := hq.len
    refine .ind xs hq (fun i hi => ⟨(hx i hi).1, (hx i hi).2.2.2.2.1, fun x hm => fresh_dv ((hx i hi).2.2.2.2.2 x hm)⟩) fun i hi => ?_
    obtain ⟨hl, hH, hs, hr, hn, hf⟩ := hx i hi
    have hlc : (xs i).length = (cargs S.dt d i q).length := by rw [hl]; simp [cargs, ar]
    generalize hψ : (xs i).zip (cargs S.dt d i q) ++ ψ = ψ'
    have hz : ∀ p ∈ (xs i).zip (cargs S.dt d i q), tyOf ψ' p.1 = p.2 := hψ ▸ tyOf_zip hn
    have hsub : ∀ p ∈ ψ, p ∈ ψ' := fun p hp => hψ ▸ List.mem_append.mpr (.inr hp)
    have agree : ∀ a : NF, (∀ x ∈ xs i, ¬ a.FV x) → a.tr (tyOf ψ') = a.tr (tyOf ψ) := fun a ha =>
      tr_agree a fun w hw => by rw [← hψ]; exact tyOf_skip fun hm => ha w hm hw
    have eΓ : ctxF ψ' Γ = ctxF ψ Γ := List.map_congr_left fun g hg => agree _ fun x hm => (hf x hm).2.1 g hg
    have eb : c.body (tyOf ψ') y = c.body (tyOf ψ) y := by
      have := agree _ fun x hm => (hf x hm).2.2 _ (.head _)
      simp only [NF.tr, NF.trE, F.all.injEq, true_and] at this; exact this
    have hb := ha.weak (ψ' := ψ') (Δ' := []) hsub (fun _ => id) (Nat.le_refl _)
    -- the goal of the case
    have e1 : (cs i).tr (tyOf ψ') = (c.body (tyOf ψ) y).openT 0
        (apps (ctor S.dt d i q) (List.zipWith .cn (xs i) (cargs S.dt d i q))) := by
      rw [sub_tr _ hs, eb, napps_tr, vars_tr hlc hz]; rfl
    have ht : Tp S.tr ψ' [] (apps (ctor S.dt d i q) (List.zipWith .cn (xs i) (cargs S.dt d i q))) (.data d q) :=
      tp_apps (.con ⟨hi, q, hq', rfl⟩) (vars_typed hlc fun p hp => hψ ▸ List.mem_append.mpr (.inl hp))
    -- the induction hypotheses
    have hrec : ∀ x ∈ recs (xs i) ((S.dt d).args i), (is i x).tr (tyOf ψ') = (c.body (tyOf ψ) y).openT 0 (.cn x (.data d q)) ∧
        (x, .data d q) ∈ ψ' := by
      intro x hm
      have hm' := hm
      simp only [recs, List.mem_map, List.mem_filter] at hm'
      obtain ⟨⟨x', r⟩, ⟨h1, h2⟩, rfl⟩ := hm'
      cases r with
      | ty => simp [isSelf] at h2
      | self =>
      have h3 : (x', Ty.data d q) ∈ (xs i).zip (cargs S.dt d i q) := by
        rw [cargs, List.zip_map_right]; exact List.mem_map.mpr ⟨_, h1, rfl⟩
      refine ⟨?_, hψ ▸ List.mem_append.mpr (.inl h3)⟩
      rw [sub_tr _ (hr _ hm), eb]
      simp only [NTm.tr, NTm.trE, free, hz _ h3]
    have hw : WfC S ψ' φ (((Hs i).zip ((recs (xs i) ((S.dt d).args i)).map (is i))).reverse ++ Γ) := by
      intro g hg
      rcases List.mem_append.mp hg with hg | hg
      · obtain ⟨x, hm, e⟩ := List.mem_map.mp (List.of_mem_zip (List.mem_reverse.mp hg)).2
        rw [← e, (hrec x hm).1]; exact hb.openT (Δ := []) (.var (hrec x hm).2)
      · rw [agree _ fun x hm => (hf x hm).2.1 g hg]; exact (hΓ g hg).mono hsub fun _ => id
    have hd := ih i hi
    rw [hψ] at hd
    have hd := hd hw (e1 ▸ hb.openT (Δ := []) ht)
    rw [e1] at hd
    subst hψ
    refine hd.same fun g => ?_
    simp only [ctxF, List.map_append, List.mem_append, List.map_reverse, List.mem_reverse]
    refine or_congr ?_ (by show g ∈ ctxF _ Γ ↔ _; rw [eΓ]; rfl)
    have : ((Hs i).zip ((recs (xs i) ((S.dt d).args i)).map (is i))).map (fun g => g.2.tr (tyOf ((xs i).zip (cargs S.dt d i q) ++ ψ))) =
        (recs (xs i) ((S.dt d).args i)).map fun x => (is i x).tr (tyOf ((xs i).zip (cargs S.dt d i q) ++ ψ)) := by
      exact snd_map _ _ hH
    rw [this, ihs, List.map_congr_left fun x hm => (hrec x hm).1, recs, List.map_map]; rfl
  | annotationNew _ hb he ih =>
    intro hΓ hc
    have := ih (WfC.cons (fun g hg => hΓ g (.tail _ hg)) hb.tr) hc
    simp only [ctxF, List.map_cons] at this ⊢; rw [aeq_iff_all.mp he]; exact this
  | @byEq ψ φ Γ Hs t u τ E _ hE hent =>
    intro hΓ hc
    cases hc with | eq _ ht hu =>
    refine .byEq (E.map fun p => (p.1.tr (tyOf ψ), p.2.tr (tyOf ψ))) (fun p hp => ?_) ht hu ?_
    · obtain ⟨p', h3, rfl⟩ := List.mem_map.mp hp
      obtain ⟨_, _, _, h⟩ := hE p' h3; exact eqh hΓ h
    · rw [List.map_map]; exact entails_iff.mp hent
  | @byEval ψ φ Γ Hs t u τ t' u' E _ hE h1 h2 hent =>
    intro hΓ hc
    cases hc with | eq _ ht hu =>
    refine .byEval (E.map fun p => ((p.1.1.tr (tyOf ψ), p.1.2.tr (tyOf ψ)), p.2)) (fun p hp => ?_) ht hu h1 h2 ?_
    · obtain ⟨p', h3, rfl⟩ := List.mem_map.mp hp
      obtain ⟨⟨_, _, _, h⟩, h'⟩ := hE p' h3; exact ⟨eqh hΓ h, h'⟩
    · rw [List.map_map]; exact entails_iff.mp hent
  | label ha _ _ _ iha ihc => intro hΓ hc; exact .label ha.tr (iha hΓ ha.tr) (ihc (hΓ.cons ha.tr) hc)
  | spine h s he => intro hΓ _; exact aeq_iff_all.mp he _ ▸ .spine (h.dv h0 hΓ).1 (s.dv h0 hΓ)
  | @allPR ψ φ Γ P p a _ hP ih =>
    intro hΓ hc
    cases hc with | allP ha =>
    have e : (a.bodyP (tyOf ψ) P).openP 0 (.pv P) = a.tr (tyOf ψ) := by
      rw [NF.bodyP, NF.trE_openP _ rfl _ _ _ _ (env_pv.bind P).var]
      congr 1; funext w; simp only [bindP]; split
      · rename_i h; simp [F.openP, h]
      · rfl
    have ha' := (ha.weak (φ' := P :: φ) (Δ' := []) (fun _ => id) (fun _ => .tail _) (Nat.le_refl _)).openP
      (B := .pv P) (.pv (.inl (.head _)))
    refine .allPR P ⟨fun it hit => ?_, fun g hg => ?_⟩ (e.symm ▸ ih (fun g hg => (hΓ g hg).mono (fun _ => id) fun _ => .tail _) (e ▸ ha'))
    · obtain ⟨it', h1, rfl⟩ := List.mem_map.mp hit; exact fun h' => hP.1 it' h1 ((fvP_tr _).mp h')
    · rcases List.mem_cons.mp hg with rfl | hg
      · exact fun h' => hP.2.2 _ (.head _) ((fvP_tr (ρ := tyOf ψ) (.allP P a)).mp h')
      · obtain ⟨g', h1, rfl⟩ := List.mem_map.mp hg; exact fun h' => hP.2.1 g' h1 ((fvP_tr _).mp h')
  | allPL h hi _ ih =>
    intro hΓ hc
    obtain ⟨h1, h2⟩ := h.dv h0 hΓ
    obtain ⟨h3, h4⟩ := hi.dv h2
    exact .allPL h1 h3 (ih (hΓ.cons h4) hc)
  | distinct h1 h2 h3 h4 h5 =>
    intro _ _
    have h4 := h4.tr; have h5 := h5.tr
    rw [napps_tr] at h4 h5
    rw [eq_tr, napps_tr, napps_tr]
    exact .distinct h1 ((List.length_map _).trans h2) ((List.length_map _).trans h3) h4 h5
  | inject h1 h2 h3 h4 h5 h6 =>
    intro _ _
    have h4 := h4.tr; have h5 := h5.tr
    rw [napps_tr] at h4 h5
    rw [eq_tr, napps_tr, napps_tr]
    exact .inject h1 ((List.length_map _).trans h2) ((List.length_map _).trans h3) h4 h5 h6

/-! ## Files -/

/-- the entries of the file do not matter -/
theorem NPrp.ents {S S' : NFile} (h1 : S'.dt = S.dt) (h2 : S'.sig = S.sig) (h3 : S'.sigP = S.sigP) {ψ φ a} (h : NPrp S ψ φ a) :
    NPrp S' ψ φ a := by
  have hy : ∀ {τ}, S.tr.type τ → S'.tr.type τ := fun h => by simp only [File.type, NFile.tr] at h ⊢; rw [h1]; exact h
  have ht : ∀ {ψ t τ}, NTp S ψ t τ → NTp S' ψ t τ := by
    intro ψ t τ h; induction h with
    | var h => exact .var h
    | inst σ h hσ => exact .inst σ (h2 ▸ h) fun i => hy (hσ i)
    | con h => exact .con (h1 ▸ h)
    | app _ _ iha ihb => exact .app iha ihb
  induction h with
  | top => exact .top
  | bot => exact .bot
  | and _ _ iha ihb => exact .and iha ihb
  | or _ _ iha ihb => exact .or iha ihb
  | imp _ _ iha ihb => exact .imp iha ihb
  | eq hτ h h' => exact .eq (hy hτ) (ht h) (ht h')
  | all hτ _ ih => exact .all (hy hτ) ih
  | ex hτ _ ih => exact .ex (hy hτ) ih
  | pv h => exact .pv (h.imp id fun h => h3 ▸ h)
  | allP _ ih => exact .allP ih
  | tp h => exact .tp (ht h)

theorem NOk.wf {l} (h : NOk S l) (l') : ∀ it ∈ l, NPrp { S with ents := l' } [] [] it.a := by
  induction h with
  | nil => intro it h; simp at h
  | definition _ ha ih | «theorem» _ ha _ ih =>
    intro it h
    rcases List.mem_append.mp h with h | h
    · exact ih it h
    · cases List.mem_singleton.mp h; exact ha.ents (S' := { S with ents := l' }) (by rfl) (by rfl) (by rfl)

/-- **A file that is well formed by the rules of the notes is well formed by those of Notes.lean** -/
theorem NFile.OK.tr (ok : S.OK) : S.tr.OK := by
  refine ⟨ok.decls, ok.sig, ?_⟩
  have key : ∀ l, NOk S l → Ok S.tr (l.map NItem.tr) := by
    intro l h
    induction h with
    | nil => exact .nil
    | @definition l H a hl ha ih => rw [List.map_append]; exact .definition ih ha.tr
    | @«theorem» l H a p hl ha hp ih =>
      rw [List.map_append]
      exact .theorem ih ha.tr (Pf.dv (S := { S with ents := l }) (hl.wf l) hp (fun g hg => by simp at hg) ha.tr)
  exact key _ ok.ents

/-- **The rules of the notes are sound**: what they prove is true in every standard model of the entries, wherever Γ is -/
theorem written_sound {D : Dom} {tr : D.U → Prop} (ok : S.OK) (hD : Std S.dt D) {ψ φ Γ p a} (h : Pf S ψ φ Γ p a)
    (hΓ : WfC S ψ φ Γ) (ha : Prp S.tr ψ φ [] 0 (a.tr (tyOf ψ))) (π : Names D) (hπ : Good' π) (θ)
    (hθ : Closed S.dt θ) (v e ep) (h0 : EntsOK S.tr tr π v) (hG : Hyps tr π θ v e ep (ctxF ψ Γ)) : (a.tr (tyOf ψ)).eval D π θ tr v e ep :=
  sound (S := S.tr) (wf_of ok.decls) hD (h.dv (ok.ents.wf S.ents) hΓ ha) π hπ θ hθ v e ep h0 hG

/-- **A file whose definitions are all checked has no theorem Falsity** -/
theorem written_falsity (ok : S.OK) (h : ∀ j, j < S.tr.defs.length → S.tr.InD j) (H) : (⟨H, .bot, true⟩ : NItem) ∉ S.ents :=
  fun hm => checked_file_consistent ok.tr h (List.mem_map.mpr ⟨_, hm, rfl⟩)

/-! ## Examples -/

/-- the newest hypothesis with a name hides the others -/
example (a b : NF) (hab : a ≠ b) : ¬ Newest 1 a [(1, b), (1, a)] := by
  intro h; cases h with
  | head => exact hab rfl
  | tail _ h => exact h rfl

/-- `Dv` has more proofs than the notes when an entry cannot be named: with only [_] : ⊥ , it proves ⊥ from the entry,
    and here no hypothesis can be used. This is why the rules of the notes are these ones and not `Dv`. -/
example (S : NFile) (hS : S.ents = [⟨0, .bot, false⟩]) :
    Dv S.tr [] [] [] .bot ∧ ∀ H a, ¬ NHyp S [] [] [] H a := by
  refine ⟨.botL (.entry (it := ⟨.bot, false⟩) .tv (by simp [NFile.tr, hS, NItem.tr, NF.tr, NF.trE]) fun _ => .tv trivial), fun H a h => ?_⟩
  induction h with
  | entry _ hn _ h0 _ => have := hn.mem; simp [NFile.hyps, hS] at this; exact h0 this.1
  | hypothesis hn _ => cases hn
  | annotation _ _ _ ih => exact ih

/-- Assume ⊤ [1] , by [1] : ⊤ ⊃ ⊤ -/
example : Pf S [] [] [] (.assume .top 1 (.by (1, none))) (.imp .top .top) := .impR (.by (.hypothesis .head (by decide)))


/-- [1 ↦ 2] (∀2 : τ . 1 = 2) is ∀3 : τ . 2 = 3, and not ∀2 : τ . 2 = 2 -/
example (τ : Ty) : Sub 1 (.var 2) (.all 2 τ (.eq (.var 1) (.var 2) τ)) (.all 3 τ (.eq (.var 2) (.var 3) τ)) ∧
    ¬ Sub 1 (.var 2) (.all 2 τ (.eq (.var 1) (.var 2) τ)) (.all 2 τ (.eq (.var 2) (.var 2) τ)) := by
  constructor
  · exact .all 3 (by decide) (by decide) (by simp [NTm.FV, NTm.fvar, NTm.ins]) (by simp [NF.FV, NF.fvar, NF.ins, NTm.fvar, NTm.ins]) .eq
  · intro h; cases h with | all _ _ _ h => exact h (.inl rfl)
end YUP.Ext
