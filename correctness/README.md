# YUP correctness

A Lean 4 formalisation of the rules in `notes.tex`, with a proof that they are sound.

## Building

Needs [Lean 4](https://lean-lang.org/) (`elan`); the version is in `lean-toolchain`. No other libraries are needed.

    cd correctness
    lake build

If the build succeeds, every proof has been checked by Lean. There is no `sorry`. Only Lean's standard axioms are used (`propext`, `Classical.choice`, `Quot.sound`).

## What is proved

There are two developments. The files listed first cover polymorphism and checked definitions in the models of the notes (Section 15), and are the ones that match the checker. The older one, below them, uses models where a function type need not have every function.

### Standard models (namespace `YUP.Ext`)

A model gives every type a non-empty set: a function type has every function, a datatype exactly the values its constructors build, and an abstract type any non-empty set. `nat`, `bool`, lists and pairs are declared types here (`exSig`), so one induction rule covers them all. Each name has one value at each type.

The rules of the notes are in `Written.lean` (proofs), `Names.lean` (names of variables) and `Notes.lean` (declarations, definitions, evaluation), with the same names, so that they can be compared rule by rule. The theorems use the rules `Dv` of `Notes.lean`, where bound variables are indices, and hold for those of the notes:

- **The rules as they are written**: `Pf` (`Written.lean`) has names for variables and hypotheses, proof terms, and the premises of the notes. `Pf.dv`: from well-formed hypotheses, what it proves is proven by `Dv`. `NFile.OK.tr`: the same for files. `written_sound`, `written_falsity`: so the rules of the notes are sound, and a file whose definitions are all checked does not prove `Falsity`.
- **Names and α-equivalence** (`Names.lean`). `aeq_iff`: two propositions are α-equivalent by the rules of the notes exactly when they are the same with indices. `new_iff`: `И z` can be read as "for some new z" or "for every new z". `sub_tr`, `subP_tr`: `[x ↦ t] A` and `[P ↦ B] A`, with any allowed new names, are the substitution of `Dv`. `fv_tr`: so is `FV`. `old_rule`: a rule that the notes had before, which was wrong.
- **Premises that the notes do not write** (`WellTyped.lean`). `E_typed`: the definitions of a well-formed file are typed. `entails_iff`: equality by the rules of Section 8.2 is what `Dv` uses.
- **The rules are sound**: `sound` (`SoundPoly.lean`). What is proven in a file is true in every standard model of its entries. `std_ok` (`Built.lean`): the standard model of any declarations the checker accepts, with any non-empty abstract types, is such a model, so the theorem is about something.
- **What true means**: M ⊨ A of notes 17.6 is `Valid` (`Typing.lean`): A is true at every choice of types without type parameters for its type parameters. `two_true`, `two_false` (`ChecksPoly.lean`): `∃x : 'a . ∃y : 'a . x ≠ y` is true in a model without one-element types, but would be false if `'a` could also be what is not a type.
- **Checked definitions add nothing false**: `checked_extends` (`Extends.lean`). In any standard model, the names in dom(D) can be given values at every type so that every checked definition is true at every type, and no other name changes. `ranked` (`Checks.lean`): conditions (1) to (5) of the notes give what this needs; the order of the functions comes from condition (4).
- **Whole files** (`Files.lean`). `falsity_from_assumptions`: if a file proves `Falsity`, one of its assumptions is false. `conservative`: a file whose assumptions are true in some standard model and do not mention the names in dom(D) does not prove `Falsity`. `checked_file_consistent`: nor does one without assumptions. `classical_true`, `ext_true`: the assumptions of the libraries are true in every standard model.
- **The types that are found are right** (`Infer.lean`, notes 17.7).
  - `found_types`, `found_prop`: a term or proposition that is accepted is typed by the rules (instance) etc., whatever types are given to the unknowns that are left, also when the types of its variables have unknowns. `found_same`: and it is the one that was written.
  - `Uni.sound`: unification makes the types equal; `solve_sat`: its result always has a solution. `aeq_sound`: so propositions that are compared as equal are equal.
  - `entry_fill`, `cites_hyp`, `annotated_hyp`: the instances of an entry that are used, or written in an annotation, are ones that (entry) allows. `open_entry`, `open_annotated`: also when an entry `∃x . A` is opened, with an annotation.
- **Types are found whenever there are some** (`Complete.lean`, notes 17.7), for terms and propositions.
  - `types_found_iff`: a proposition as it is written is accepted exactly when there are types that make it well formed. `types_instances`, `types_most_general`: the types that are found are most general. `Inf.complete`, `Chk.complete`, `ChkP.complete`: the same when some types are unknown at the start.
  - `unify_iff`, `unify_none_iff`, `Uni.solutions`: unification finds types that make two types equal whenever there are some, and its result is most general.
  - Finding types stops: `unify`, `check` and `checkP` are the rules as functions, which Lean accepts only because they stop. `check_decides`, `checkP_decides`: they accept exactly what the rules accept.
- **Proofs with unknown types are proofs by the rules** (`Found.lean`), for every solution of the unknowns. `UHyp.sound`: (annotation) gives `Hyp`. `USpine.sound`: the arguments of `with` give `Spine`. `UPf.sound`: a simple proof, also with `choose`, gives `Dv`. `we_know`, `found_proof`: so `we know`, whose unknowns are closed after its proof, and a statement without unknowns, are proven by the rules. `choose_example`: `choose (len []) . by [k]`, where `[k]` decides the type of `[]`.
- **`equality on` and `evaluation on` can leave types unknown** (`Fixed.lean`, (fixed)). `fixed_eq`, `fixed_eval`: if (eq) or (evaluation) proves the goal with new types for its unknowns, from the equations `E` of the notes (`CitedE`), it is proven for every solution of the unknowns. `Nf.inst`: a term that is evaluated to the end is so at any types.
- **Evaluation keeps types and values**: `EvSteps.keeps`, `EvSteps.val` (`Typing.lean`).
- **Constructors can be compared without their types**: `erase_eq` (`Erase.lean`).
- **The congruence closure is sound**: `acc_sound` (`CongruencePoly.lean`), on these terms.
- **Examples** (`ChecksPoly.lean`). `pr_checked_file`, `pr_no_unchecked`: a file with polymorphic recursion is checked. `fib_checked`, `sorted_checked`, `last_checked`: definitions that call themselves on a smaller part that is not a variable, such as `suc n` in `suc (suc n)`, are checked; `same_unchecked`, `larger_unchecked`: calls on the pattern itself, or on more, are not. `nil_unchecked`: nor is a call on a constructor at another type. `File.Defines.checked`, `smaller_iff`: the conditions can be checked on the entries as they are written, and condition (3) can be computed (`callsB`). `part_iff`: how to compare an argument with a part of a pattern. `one_type_assumed`: an equation at one type is an assumption. `clash`, `clash_file`: one that overlaps a definition proves `Falsity`. `apart`, `apart_false`: two equations that do not overlap can still contradict each other. `indPair`: induction on pairs is the general induction rule. `shadow_unchecked`: a hidden variable breaks condition (1). `merge_unsound`: a name at the type parameter `'a` and at `nat` cannot be treated as the same.

The top of `Notes.lean` lists where it is written differently from the notes.

### Henkin models (namespace `YUP`)

**The rules are sound.** `YUP.sound` (`YUP/Soundness.lean`): if `ψ;Γ ⊢ A` can be derived with the rules of the notes, then `A` is true in every model where the hypotheses `Γ` are true.
- A model gives values to terms and truth to propositions.
- Abstract types (`Types: hash ;`) and function application are whatever the model chooses.
- `∀ x : τ` ranges over the values of `τ`, and `∀P : prop` over all propositions.
- The values of a declared datatype are exactly the values built by its constructors: the least set closed under them (`dataSem`, `YUP/Semantics.lean`). Different constructors, and different arguments, give different values.

The theorem assumes the datatype declarations are well formed (`Sig.WF`): an argument of a constructor is either the type being declared, with the same parameters, or a type that only uses the parameters and datatypes declared earlier. So there are no nested (`tree list`), mutual or non-uniform datatypes, and no recursion under `->`. The checker rejects every other declaration.

**Consistency.** `YUP.consistent`: if the definitions can all be true together, `Falsity` cannot be proven from them.

**Evaluation** (`byEval`, the `byEval` case of `sound`): `evaluation on` rewrites the goal and the cited equations with instances of hypotheses (`Ev`: replacing subterms `l` by `r`, where each `l = r` is obtained from a hypothesis by `Spine`, i.e. instantiating its `forall`s with typed terms), then uses the congruence closure as `equality on` does. It is sound for any hypotheses, since each instance holds and replacing a subterm by an equal one keeps the value (`ev_sound`); using only checked definitions is what makes the checker's rewriting stop, which soundness does not need.

**Checked function definitions** (`YUP/Definitions.lean`, notes Section 15): `checked_consistent`: if every definition is a checked definition of a function (`Checked`), `Falsity` cannot be proven from them. `checked_satisfiable` builds the model: each function is a value whose application runs the equation whose patterns match (`Run`), giving any value of the result type where none matches. `Checked` assumes the conditions the checker checks: full arity, typed linear patterns that use every variable, no two entries of a function matching the same values, every call of the function fully applied with a smaller part of the pattern (`Pat.sub`) at one fixed position, and no cycles (`rank`). Right sides may apply variables of function type (e.g. `map`). Assumptions mixed with checked definitions are not covered.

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

- **The OCaml checker.** That `src/Checker.ml` implements these rules was checked by reading it rule by rule (see the table below), and is tested by `make test`. How well the tests notice mistakes was tested by planting 1276 of them in `src`; those that no test noticed are described in `tests/README.md`.
- **The definition checks.** That `Definitions.ml` computes the conditions of the notes (`File.Checked`) is not proved. The checks are tested (`tests/valid/def_*`, `tests/strict`). On random patterns, overlaps and missing cases agree with trying values, and on random definitions, accepted equations are true in a model and evaluating them stops (`tests/random`).
- **Finding types.** That `Types.ml` and `Checker.ml` follow the rules of section 17.7 was checked by reading and is tested (`tests/*/find_types*`, `cite_*`, `choose_*`), not proved. The rules find types for a term or proposition whenever there are some, but not for a whole proof: (fixed) and (close) make a type that is still unknown a fixed one, so some proofs that are right at another type are rejected, on purpose (examples at the top of `Complete.lean`). On random files with polymorphic definitions, every accepted theorem was true in a model (`tests/random/soundness.ml`).
- **`YUP/Spike.lean`** was a first try at standard models. It is not part of the build, and `Standard.lean` replaces it.
- **Imports.** A file with `Imports:` is checked as one file: the libraries' items are spliced in front, each file at most once, and redeclaring a signature name is an error, so libraries cannot merge two different symbols into one. The rules are the same as for a single file, so there is nothing new to prove, but the splicing itself is tested (`tests/imports`), not proved.
- **Names in the checker.** `Names.lean` proves that the rules of the notes for α-equivalence, substitution and free variables agree with de Bruijn indices. That `AlphaEquivalence.ml` follows those rules was checked by reading and is tested, not proved: by `make test`, and by comparing it with a de Bruijn version on random propositions.
- **The other direction of `Pf.dv`.** `Dv` can use hypotheses that cannot be named in a file, so it can prove more. That this is the only difference is not proved, and nothing depends on it.
- **The congruence closure implementation.** The transitions are proved sound, but not that `CongruenceClosure.ml` performs only those transitions. It is also not proved that the closure terminates: a non-terminating run hangs, it never accepts. On random equations, it agrees with a naive congruence closure, and has always terminated.
- **The lexer and parser.** Not covered.
- **`TODO`.** It accepts anything by design, and the tool reports such proofs as incomplete.
- **Typing.** Well-typed statements are not needed for soundness: the semantics evaluates every term. Type checking is used only where it is needed (instantiating `∀ x : τ`, and the variables of induction cases), and is proved sound there (`typ_sound`).
- **Declarations and constructor names.** The formalisation takes the declarations as given (`Sig`, numbered in order) and constructors as their own kind of term (`Tm.con`), so they cannot be confused with variables. The checker uses names: it checks the conditions of `Sig.WF` on each declaration, and rejects any variable named like a constructor declared before it, in signatures, quantifiers, `assume`, exists elimination and induction cases. (A quantifier written before the declaration may use the name; it stays bound, and substitution renames it.) Abstract types (`Types: hash ;`) are modelled as fixed types (`Ty.tvar`). Type parameters (`'a`) only appear in declarations (`Ty.param`), and parameter lists are written `tcons`/`tnil`.

## Rules, formalisation and checker

The rules `Pf` (`Written.lean`) and `Dv` (`Notes.lean`) of `YUP.Ext` have the same names as those of `D`, except that `ind` is the rule for every induction and `allPL` is `weGet`. `Pf` also has `by`, `therefore` and `alpha`.

| Rule (notes) | Lean (`D`, `Spine`, `Inst`, `Typ`) | `src/Checker.ml` |
|---|---|---|
| ⊤R, ⊥L | `topR`, `botL` | `TruthR`, `FalsityL` |
| ∧R, ∧L | `andR`, `andL` | `AndR`, `AndL` |
| ∨R₁, ∨R₂, ∨L | `orR1`, `orR2`, `orL` | `OrR1`, `OrR2`, `OrL` |
| ⊃R, ⊃L | `impR`, `impL` | `ImpliesR`, `ImpliesL` (not used, there is no syntax for it) |
| by, therefore | `byH` (`Dv` needs no rule for therefore) | `By`, `Therefore` |
| ∃R, ∃L (fresh `y`) | `exR`, `exL` | `ExistsR`, `ExistsL` |
| ∀R (fresh `y`, same type), ∀L | `allR`, `allL` | `ForallR`, `ForallL` (not used, there is no syntax for it) |
| induction on nat, list, bool (fresh variables) | `indNat`, `indList`, `indBool` | `ByIndNat`, `ByIndList`, `ByIndBool` |
| induction on pairs (fresh, distinct variables) | `Ext.indPair`, from `Ext.Dv.ind` | `ByIndData` with `pair_type` |
| eq (congruence closure) | `byEq` + `acc_sound` | `ByEq`, `CongruenceClosure.ml` |
| hyp-label (`we know`) | `label` | `HypLabel` |
| spine-app (`with`) | `spine`, `Spine` | `SpineApp`, `apply_spine` |
| ∀prop R (fresh `P`) | `allPR` | `ForallPropR` |
| ∀prop L (`we get`) | `weGet`, `Inst` | `Instantiate`, `instantiate` |
| induction on a declared datatype (fresh, distinct variables; one IH per recursive argument) | `indData` | `ByIndData` |
| α-equivalence, swapping | `Ext.TAeq`, `Ext.Aeq`, `NF.swap`, `NF.swapP` | `alpha_equiv_term`, `alpha_equiv_prop`, `swap_prop`, `swap_propvar` |
| substitution, free variables | `Ext.Sub`, `Ext.SubP`, `NF.FV`, `NF.FVP` | `subs_prop`, `subs_propvar`, `freevars`, `freevars_propvar` |
| term typing | `Typ`; `Ext.Tp` | `infer_term`, `check_term` |
| finding types (17.7): unification | `Ext.Uni`; as a function `Ext.unify` | `unify`, `occurs`, `resolve` in `Types.ml` |
| finding types: inference and checking | `Ext.Inf`, `Ext.Chk`, `Ext.ChkP`; as functions `Ext.infer`, `Ext.check`, `Ext.checkP` | `infer_term`, `check_term`, `check_constructor`, `check_prop` |
| finding types: (close) | `Ext.solve` | `close` in `Types.ml` |
| finding types: comparing propositions | `Ext.TEq`, `Ext.AEq` | `alpha_equiv_term`, `alpha_equiv_prop` |
| finding types: (cite), (cite-none), `E` | `Ext.Cites`, `Ext.CitedE` | `cited_equations` |
| finding types: (fixed) | `Ext.UPf.byEq`, `Ext.UPf.byEval` | `cited_equations`, `canon_name` |
| finding types: (annotation), spines, simple proofs with (∃R), (hyp-label) | `Ext.UHyp`, `Ext.USpine`, `Ext.UPf`, `Ext.we_know` | `lookup_hyp`, `apply_spine`, `ExistsR`, `HypLabel` |
| constructor typing | `Typ.con`, `ctorTy` | `check_term`, `check_constructor` |
| datatype declarations | `Sig`, `Sig.WF` | `declare_type`, `check_type` |
| distinctness (`by distinctness`) | `distinct`, `CtorApp` | `Distinctness` |
| evaluation (`by evaluation`, `evaluation on`) | `byEval`, `EvStep`, `Nf` | `ByEval` |
| checked definitions (warnings, `--strict-definitions`) | `File.Checked`, `ranked`, `checked_extends`; `Checked`, `checked_consistent` | `Definitions.ml` |
| injectivity (`by injectivity`) | `inject`, `Eqs` | `Injectivity` |
| type instantiation (`'a` in top-level entries) | `sound_inst`, `sound_instL`, `file_sound` | `Types.instance`, `lookup_hyp` |
| instances of polymorphic names | names with their type (`Ext.Tm.cn`); one free variable per instance (`F.ren`) | tags in `Types.ml`, `canon_name` and `instance_name` in `Checker.ml` |

## Problems this found

Writing the formalisation and checking the checker against it found the following. All are fixed; see `CHANGELOG.md`.
- **Evaluation mixed up the type parameter `'a` and the fixed `'a` of a proof** (0.12.0.2). This proved `Falsity`; see `ISSUES.md`.
- **`we get` was not universal elimination.** It instantiated any hypothesis, and skipped occurrences under quantifiers. This proved `Falsity`.
- **`assume x : τ` did not check `τ`** against the quantifier's type. This proved `Falsity`.
- **Fresh variables were not checked** in exists elimination, forall introduction and induction. This was the capture bug, fixed before this formalisation.
- **The congruence closure turned pairs into list cells** when rewriting inside a pair. It rewrote both sides the same way, so no false proof and no test failure was found, but it was not the rule.
- **The congruence closure never turned a pair into a constant**, so `equality on` ignored equations with a pair on both sides. This only rejected valid proofs. Found by comparing with a naive congruence closure.
- **The notes** gave the induction hypothesis of nat induction as `[m ↦ zero] C` instead of `[m ↦ n] C`, and the freshness side conditions were missing.
- **The rule for α-equivalence of quantifiers in the notes** had `(x z) B'` instead of `(y z) B'`, which makes `∀x . x = zero` and `∀y . x = zero` equivalent. Lean used indices, so it was not noticed; the rule is now in `Names.lean`.
