# YUP correctness

A Lean 4 formalisation of the rules in `notes.tex`, with a proof that they are sound.

## Building

Needs [Lean 4](https://lean-lang.org/) (`elan`); the version is in `lean-toolchain`. No other libraries are needed.

    cd correctness
    lake build

If the build succeeds, every proof has been checked by Lean. There is no `sorry`. The main theorems use only Lean's standard axioms (`propext`, `Classical.choice`, `Quot.sound`).

## What is proved

**The rules are sound.** `YUP.sound` (`YUP/Soundness.lean`): if `ψ;Γ ⊢ A` can be derived with the rules of the notes, then `A` is true in every model where the hypotheses `Γ` are true.
- A model gives values to terms and truth to propositions.
- Fixed types (`_a`) and function application are whatever the model chooses.
- `∀ x : τ` ranges over the values of `τ`, and `∀P : prop` over all propositions.

**Consistency.** `YUP.consistent`: if the definitions can all be true together, `Falsity` cannot be proven from them.

**The congruence closure is sound.** `YUP.acc_sound` (`YUP/Congruence.lean`): the state transitions of the abstract congruence closure (notes, Section 8.1), followed by rewriting both sides, only accept `t = t'` when it holds in every model of the equations. This is the side condition of `equality on`.

**The side conditions are needed.** `YUP/Counterexamples.lean` removes one condition at a time and derives something false from hypotheses that are true in some model:
- the old `we get`, which instantiated any hypothesis;
- `(∀prop R)` without freshness;
- `(∀ R)` without freshness, which was the capture bug.

It also checks that the samples' use of `[DNE]` still works.

## What is not proved

This is a proof about the **rules**, not about the program. Lean's own trust works the same way: a small trusted kernel, plus a soundness argument for the logic.

- **The OCaml checker.** That `src/Checker.ml` implements these rules was checked by reading it rule by rule (see the table below), and is tested by `make test`. Each side condition has a test that must fail, and each guard was mutation-checked.
- **Names and α-equivalence.** The formalisation uses locally nameless syntax: bound variables are de Bruijn indices, so substitution cannot capture and α-equivalent propositions are equal. The checker uses names, with renaming (`subs_prop`, `subs_propvar`) and `alpha_equiv_prop`. That the two agree is standard, but here it is tested, not proved: by `make test`, and by comparing substitution, free variables and α-equivalence with a de Bruijn version on random propositions.
- **The congruence closure implementation.** The transitions are proved sound, but not that `CongruenceClosure.ml` performs only those transitions. It is also not proved that the closure terminates: a non-terminating run hangs, it never accepts. On random equations, it agrees with a naive congruence closure, and has always terminated.
- **The lexer and parser.** Not covered.
- **`TODO`.** It accepts anything by design, and the tool reports such proofs as incomplete.
- **Typing.** Well-typed statements are not needed for soundness: the semantics evaluates every term. Type checking is used only where it is needed (instantiating `∀ x : τ`), and is proved sound there (`typ_sound`).

## Rules, formalisation and checker

| Rule (notes) | Lean (`D`, `Spine`, `Inst`, `Typ`) | `src/Checker.ml` |
|---|---|---|
| ⊤R, ⊥L | `topR`, `botL` | `TruthR`, `FalsityL` |
| ∧R, ∧L | `andR`, `andL` | `AndR`, `AndL` |
| ∨R₁, ∨R₂, ∨L | `orR1`, `orR2`, `orL` | `OrR1`, `OrR2`, `OrL` |
| ⊃R, ⊃L | `impR`, `impL` | `ImpliesR`, `ImpliesL` |
| by, therefore | `byH` (therefore needs no rule) | `By`, `Therefore` |
| ∃R, ∃L (fresh `y`) | `exR`, `exL` | `ExistsR`, `ExistsL` |
| ∀R (fresh `y`, same type), ∀L | `allR`, `allL` | `ForallR`, `ForallL` |
| induction on nat, list, bool (fresh variables) | `indNat`, `indList`, `indBool` | `ByIndNat`, `ByIndList`, `ByIndBool` |
| eq (congruence closure) | `byEq` + `acc_sound` | `ByEq`, `CongruenceClosure.ml` |
| hyp-label (`we know`) | `label` | `HypLabel` |
| spine-app (`with`) | `spine`, `Spine` | `SpineApp`, `apply_spine` |
| ∀prop R (fresh `P`) | `allPR` | `ForallPropR` |
| ∀prop L (`we get`) | `weGet`, `Inst` | `Instantiate`, `instantiate` |
| term typing | `Typ` | `infer_term`, `check_term` |

## Problems this found

Writing the formalisation and checking the checker against it found the following. All are fixed; see `CHANGELOG.md`.
- **`we get` was not universal elimination.** It instantiated any hypothesis, and skipped occurrences under quantifiers. This proved `Falsity`.
- **`assume x : τ` did not check `τ`** against the quantifier's type. This proved `Falsity`.
- **Fresh variables were not checked** in exists elimination, forall introduction and induction. This was the capture bug, fixed before this formalisation.
- **The congruence closure turned pairs into list cells** when rewriting inside a pair. It rewrote both sides the same way, so no false proof and no test failure was found, but it was not the rule.
- **The congruence closure never turned a pair into a constant**, so `equality on` ignored equations with a pair on both sides. This only rejected valid proofs. Found by comparing with a naive congruence closure.
- **The notes** gave the induction hypothesis of nat induction as `[m ↦ zero] C` instead of `[m ↦ n] C`, and the freshness side conditions were missing.
