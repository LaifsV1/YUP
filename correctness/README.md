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
- Abstract types (`Types: hash ;`) and function application are whatever the model chooses.
- `∀ x : τ` ranges over the values of `τ`, and `∀P : prop` over all propositions.
- The values of a declared datatype are exactly the values built by its constructors: the least set closed under them (`dataSem`, `YUP/Semantics.lean`). Different constructors, and different arguments, give different values.

The theorem assumes the datatype declarations are well formed (`Sig.WF`): an argument of a constructor is either the type being declared, with the same parameters, or a type that only uses the parameters and datatypes declared earlier. So there are no nested (`tree list`), mutual or non-uniform datatypes, and no recursion under `->`. The checker rejects every other declaration.

**Consistency.** `YUP.consistent`: if the definitions can all be true together, `Falsity` cannot be proven from them.

**Evaluation** (`byEval`, the `byEval` case of `sound`): `evaluation on` rewrites the goal and the cited equations with instances of hypotheses (`Ev`: replacing subterms `l` by `r`, where each `l = r` is obtained from a hypothesis by `Spine`, i.e. instantiating its `forall`s with typed terms), then uses the congruence closure as `equality on` does. It is sound for any hypotheses, since each instance holds and replacing a subterm by an equal one keeps the value (`ev_sound`); using only checked definitions is what makes the checker's rewriting stop, which soundness does not need.

**Checked function definitions** (`YUP/Definitions.lean`, notes Section 15): `checked_consistent`: if every definition is a checked definition of a function (`Checked`), `Falsity` cannot be proven from them. `checked_satisfiable` builds the model: each function is a value whose application runs the equation whose patterns match (`Run`), giving any value of the result type where none matches. `Checked` assumes the conditions the checker checks: full arity, typed linear patterns that use every variable, no two entries of a function matching the same values, every call of the function fully applied with a variable strictly inside the pattern at one fixed position, and no cycles (`rank`). Right sides may apply variables of function type (e.g. `map`). Assumptions mixed with checked definitions are not covered.

**Polymorphism** (`YUP/Polymorphism.lean`): a polymorphic file is read as the family of its instances. A top-level `'a` is a type variable (`tvar i`), and each instance of a polymorphic name is its own free variable: `rev` at `'a list` and `rev` at `nat list` are different variables. Proving with `'a` is proving with a fixed type, as for an abstract type.
- `sound_inst`: if `ψ;Γ ⊢ A`, then every instance of `A` (`'a := σ`, with the names renamed to their instances by any function `r`, `F.inst`) holds wherever the same instance of `Γ` holds. `r` may merge names: `rev` at `'a` and `rev` at `nat` both become `rev` at `nat` when `'a := nat`. `sound_instL` is the same for several type variables, instantiated one at a time (`F.instL`); the checker instantiates through fresh unification variables, so doing it one at a time gives the same result.
- `file_sound`: in a file read in order (`FileOK`), where every theorem is derived from instances of earlier definitions and theorems, every instance of every theorem holds wherever every instance of the definitions holds. `file_consistent`: so if the definitions can all be true at every instance, no theorem of the file is `Falsity`.
- One value for all instances would not work: no value is both a `nat` and a `bool` (`no_value_in_every_type`), so `c : 'a` (`no_constant_of_every_type`) or `hd : 'a list -> 'a` (`no_hd_of_every_type`) would have no model, and consistency would say nothing.

What the checker must guarantee for this reading: each occurrence of a polymorphic name of `Signatures` is tagged with its instance (`Types.ml`), and `equality on`, evaluation and the rules of checked definitions compare names with their instances (`canon_name` in `Checker.ml`), so `rev []` at two types are never merged; only stored top-level entries (definitions, and theorems after `QED`) are instantiated, never a hypothesis inside a proof; inside a proof `'a` is rigid; and types an entry leaves unknown become type variables of their own, never merged with others.

**Datatypes** (`YUP/Datatypes.lean`): constructors have their declared types (`has_ctorTy`), and every value of a datatype is built by its constructors (`has_data_elim`), which is what makes `by induction on <type>` sound (the `indData` case of `sound`).

**Constructors are distinct and injective** (`YUP/Soundness.lean`): the rules `distinct` and `inject` of `D` are the cases of `sound` that make `by distinctness` and `by injectivity` sound. `CtorApp sg τ t k ts` says that `t` is constructor `k` of `τ` applied to all its arguments `ts`, for declared types and for `zero`/`suc`, `[]`/`::`, `true`/`false` and pairs. Different constructors give different values (`valOf_distinct`), and the same constructor gives the same value only from the same arguments (`valOf_inj`). The conclusion of `inject` is any conjunction of equations between arguments in the same position (`EqConj`); the checker accepts the two cases of it that students write, one equation or all of them in order. `YUP/Counterexamples.lean` has an example of each.

**The congruence closure is sound.** `YUP.acc_sound` (`YUP/Congruence.lean`): the state transitions of the abstract congruence closure (notes, Section 8.1), followed by rewriting both sides, only accept `t = t'` when it holds in every model of the equations. This is the side condition of `equality on`.

**The side conditions are needed.** `YUP/Counterexamples.lean` removes one condition at a time and derives something false from hypotheses that are true in some model:
- the old `we get`, which instantiated any hypothesis;
- `(∀prop R)` without freshness;
- `(∀ R)` without freshness, which was the capture bug.

It also checks that the samples' use of `[DNE]` still works.

**Why a datatype needs a constructor without recursive arguments.** The checker rejects a declaration such as `stream = cons of nat * stream`, where every constructor has a recursive argument. Such a type has no values, so induction proves anything about it: with a signature `s : stream`, `Falsity` can be proven (`YUP/Counterexamples.lean`). This does not contradict soundness, since no model gives `s` a value, so the definitions cannot all be true. But it would let a harmless-looking signature prove `Falsity`, so the checker rejects it. Conversely, `data_inhabited`: a constructor without recursive arguments, whose other arguments' types have values, gives the datatype a value.

`tree_consistent` applies `consistent` with a datatype: for `tree = leaf | node of tree * nat * tree`, it builds a model (`treeModel`) where `leaf` is a tree, so a variable `t : tree` and the hypothesis `∀ t : tree . t = t` cannot prove `Falsity`.

## What is not proved

This is a proof about the **rules**, not about the program. Lean's own trust works the same way: a small trusted kernel, plus a soundness argument for the logic.

- **The OCaml checker.** That `src/Checker.ml` implements these rules was checked by reading it rule by rule (see the table below), and is tested by `make test`. Each side condition has a test that must fail, and each guard was mutation-checked.
- **The definition checks.** `Checked` states non-overlap for values (no two entries match the same values); the checker tests it on the patterns (linear patterns that do not unify), which implies it, but that step is not formalised. The checks themselves are tested (`tests/valid/def_*`), each mutation-checked.
- **Polymorphism.** The type checking of the checker (unification, instances of names, matching stored entries against their uses) is tested, not proved; the statements of `FileOK` take the instances as given. The consistency of polymorphic definitions is not proved: `file_consistent` needs a model where every instance of the definitions holds, while `checked_consistent` covers one finite list of monomorphic checked definitions. What is missing is that a finite set of instances of checked polymorphic definitions, each with its names renamed to per-instance names, is again `Checked` (types substituted in `TT`, `PT`, `Solid` and `Inh`, names renamed injectively in `Good`, ranks taken from the polymorphic names), and that the instances a file can use are finitely many (the names of `ψ` fix them).
- **The move to standard models.** See `ISSUES.md` ("Checked polymorphic definitions are not fully proven"). `YUP/Spike.lean` is a first try at HOL's standard models for YUP, not part of the build (`lake env lean YUP/Spike.lean`).
- **Imports.** A file with `Imports:` is checked as one file: the libraries' items are spliced in front, each file at most once, and redeclaring a signature name is an error, so libraries cannot merge two different symbols into one. The rules are the same as for a single file, so there is nothing new to prove, but the splicing itself is tested (`tests/imports`), not proved.
- **Names and α-equivalence.** The formalisation uses locally nameless syntax: bound variables are de Bruijn indices, so substitution cannot capture and α-equivalent propositions are equal. The checker uses names, with renaming (`subs_prop`, `subs_propvar`) and `alpha_equiv_prop`. That the two agree is standard, but here it is tested, not proved: by `make test`, and by comparing substitution, free variables and α-equivalence with a de Bruijn version on random propositions.
- **The congruence closure implementation.** The transitions are proved sound, but not that `CongruenceClosure.ml` performs only those transitions. It is also not proved that the closure terminates: a non-terminating run hangs, it never accepts. On random equations, it agrees with a naive congruence closure, and has always terminated.
- **The lexer and parser.** Not covered.
- **`TODO`.** It accepts anything by design, and the tool reports such proofs as incomplete.
- **Typing.** Well-typed statements are not needed for soundness: the semantics evaluates every term. Type checking is used only where it is needed (instantiating `∀ x : τ`, and the variables of induction cases), and is proved sound there (`typ_sound`).
- **Declarations and constructor names.** The formalisation takes the declarations as given (`Sig`, numbered in order) and constructors as their own kind of term (`Tm.con`), so they cannot be confused with variables. The checker uses names: it checks the conditions of `Sig.WF` on each declaration, and rejects any variable named like a constructor declared before it, in signatures, quantifiers, `assume`, exists elimination and induction cases. (A quantifier written before the declaration may use the name; it stays bound, and substitution renames it.) Abstract types (`Types: hash ;`) are modelled as fixed types (`Ty.tvar`). Type parameters (`'a`) only appear in declarations (`Ty.param`), and parameter lists are written `tcons`/`tnil`.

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
| induction on a declared datatype (fresh, distinct variables; one IH per recursive argument) | `indData` | `ByIndData` |
| term typing | `Typ` | `infer_term`, `check_term` |
| constructor typing | `Typ.con`, `ctorTy` | `check_term`, `check_constructor` |
| datatype declarations | `Sig`, `Sig.WF` | `declare_type`, `check_type` |
| distinctness (`by distinctness`) | `distinct`, `CtorApp` | `Distinctness` |
| evaluation (`by evaluation`, `evaluation on`) | `byEval`, `Ev` | `ByEval` |
| checked definitions (warnings, `--strict-definitions`) | `Checked`, `checked_consistent` | `Definitions.ml` |
| injectivity (`by injectivity`) | `inject`, `CtorApp`, `EqConj` | `Injectivity` |
| type instantiation (`'a` in top-level entries) | `sound_inst`, `sound_instL`, `file_sound` | `Types.instance`, `lookup_hyp` |
| instances of polymorphic names | one free variable per instance (`F.ren`) | tags in `Types.ml`, `canon_name` in `Checker.ml` |

## Problems this found

Writing the formalisation and checking the checker against it found the following. All are fixed; see `CHANGELOG.md`.
- **`we get` was not universal elimination.** It instantiated any hypothesis, and skipped occurrences under quantifiers. This proved `Falsity`.
- **`assume x : τ` did not check `τ`** against the quantifier's type. This proved `Falsity`.
- **Fresh variables were not checked** in exists elimination, forall introduction and induction. This was the capture bug, fixed before this formalisation.
- **The congruence closure turned pairs into list cells** when rewriting inside a pair. It rewrote both sides the same way, so no false proof and no test failure was found, but it was not the rule.
- **The congruence closure never turned a pair into a constant**, so `equality on` ignored equations with a pair on both sides. This only rejected valid proofs. Found by comparing with a naive congruence closure.
- **The notes** gave the induction hypothesis of nat induction as `[m ↦ zero] C` instead of `[m ↦ n] C`, and the freshness side conditions were missing.
