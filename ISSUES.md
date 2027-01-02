# Known issues

Problems found in released or pushed versions of YUP. Entries are not deleted. Each has a status:

- **Open**: not fixed.
- **Fixed (version)**: the version that fixes it, and how.

---

## A checked polymorphic definition can lead to Falsity

**Status: Fixed (0.12.0.1).** Found in 0.12.0.

**Since:** 0.12.0 (polymorphism).

**The problem.** In a definition such as `[c def] : c = p [] : nat`, the `[]` has a type that the type of `c` (`nat`) does not fix. The entry then holds at every type: `c = p []` with `[]` a `nat list`, and also with `[]` a `bool list`. If `p` behaves differently at those types, `c` gets two different values. 0.12.0 accepts such an entry as a checked definition, also under `--strict-definitions`, so together with assumptions that are consistent on their own it proves Falsity:

```
Signatures:
    p : 'a list -> nat ;
    c : nat ;
Definitions:
    [p nat] : forall xs : nat list . p xs = zero : nat ;
    [p bool] : forall xs : bool list . p xs = suc zero : nat ;
    [c def] : c = p [] : nat ;
```

From these, `zero = suc zero : nat` is proven (`tests/valid/def_open_type.proof`). `[p nat]` and `[p bool]` are assumptions about two different instances of `p`, and are consistent together; the definition of `c` is what breaks them.

**Cause.** The Lean proof of checked polymorphic definitions was not finished before 0.12.0 was released. It needs every type parameter on the right side of an entry to be in the type of the function it defines (as in HOL), and the checker did not check this.

**Fix (0.12.0.1).** Such an entry is not a checked definition: it gets a warning, and is rejected under `--strict-definitions`:

```
in [c def], p is used at a type that the type of c does not fix,
so c could have a different value at each type;
the equations for c are rejected.
```

---

## A rigid type and a type parameter with the same name were mixed up

**Status: Fixed (0.12.0.2).** Found in 0.12.0.1.

**Since:** 0.12.0 (polymorphism).

**The problem.** `'a` is a type parameter (any type) in a stored entry, and one fixed type inside a proof. `equality on` and evaluation name each instance of a polymorphic name by its type as printed, and the two are printed alike, so `g` at the parameter `'a` and `g` at the fixed `'a` got the same name. Whichever came first in the file was used for both. This had two effects:
- A definition could be used at the wrong type. With `g` at `nat list` equal to `zero` and at `bool list` equal to `suc zero` (consistent assumptions), and the checked `[f def] : forall xs : 'a list . f xs = g xs`, evaluation proved `f ns = g xs` for `ns : nat list` and `xs : 'a list`, and so `Falsity`, also with `--strict-definitions` (`tests/checker/poly_rigid_and_parameter.proof`).
- Valid proofs were rejected: an earlier theorem that evaluates a term with `h` at `'a` stopped a later definition of `h` from evaluating at `nat`, unless its type parameter was renamed (`tests/valid/poly_same_parameter_name.proof`).

**Cause.** The rules (notes, Section 17) say that two occurrences of a name are the same only at the same type, and the checker did not follow them. The proof in Lean is about the rules, so it did not show this; it was found by trying to break the checker with the cases the proof depends on (`merge_unsound`).

**Fix (0.12.0.2).** A type parameter is marked in the name of an instance (`instance_name` in `Checker.ml`).

---

## A hidden variable passed the definition checks

**Status: Fixed (0.12.0.2).** Found in 0.12.0.1.

**Since:** 0.11.3 (checked definitions).

**The problem.** In `forall x : 'b . forall x : 'a . f x = zero : nat`, the second `x` hides the first, which is then not in the arguments of `f`. The entry should not be checked (notes, Section 15, condition 1), but was accepted, also with `--strict-definitions`. No false proof is known to follow from this: the first `forall` says nothing, and every type has values.

**Cause.** The checker looked for each variable by name, and found the other `x`.

**Fix (0.12.0.2).** Two `forall`s with the same name in an entry give a warning, and an error with `--strict-definitions` (`tests/valid/def_shadowed_binder.proof`).

---

## An equation at one type could contradict a definition without a warning

**Status: Fixed (0.12.0.2).** Found in 0.12.0.1.

**Since:** 0.12.0 (polymorphism).

**The problem.** An equation about one instance of a polymorphic function is an assumption, and was accepted without a warning, also with `--strict-definitions`, when the function also has a definition at every type:

```
Signatures:
    f : 'a -> nat ;
Definitions:
    [f def] : forall x : 'a . f x = zero : nat ;
    [f nat] : forall x : nat . f x = suc zero : nat ;
```

From these, `zero = suc zero : nat` is proven. Two such equations for a function without type parameters have been reported since 0.11.3.

**Fix (0.12.0.2).** An equation at one type gives a warning, and an error with `--strict-definitions`, when its arguments overlap those of a definition of the function (`tests/valid/def_instance_overlap.proof`). The definition stays checked. Equations at one type that overlap no definition are accepted as before: they can never apply to the same arguments (Lean: `apart`).

**Correction.** This fix is not complete. Two equations that never apply to the same arguments can still contradict each other, when a right side calls the function: see the next entry. The warning was removed in 0.12.0.3.

---

## Equations that are not checked definitions are accepted without a warning

**Status: Fixed (0.12.0.3).** Found in 0.12.0.2.

**Since:** 0.11.3 (checked definitions) for swapped sides and fewer arguments; 0.12.0 (polymorphism) for equations at one type.

**The problem.** `--strict-definitions` should reject equations about a function that could make `Falsity` provable. These are accepted without a warning, with or without it:

| Declared | Equations | |
|---|---|---|
| `f : 'a -> nat` | `forall n : nat . f n = suc (f n) : nat` | for `f : nat -> nat` it is rejected: the call is not on a smaller argument |
| `f : 'a -> nat` | `forall n : nat . f n = zero : nat` and `forall n : nat . f n = suc zero : nat` | for `f : nat -> nat` they are rejected: they overlap |
| `f , g : 'a -> nat` | `forall x : 'a . f x = g x : nat` and `forall x : nat . g x = suc (f x) : nat` | a cycle through an equation at one type |
| `f : 'a list -> 'a -> nat` | `f (x :: l) y = suc (f l y)` at every type, and `f [] y = f (zero :: []) y` at `nat` | no overlap, but `f [] zero` is `suc (f [] zero)` |
| `f : 'a -> nat` or `nat -> nat` | `f x = zero` and `suc zero = f x` | sides swapped |
| `f : 'a -> nat` or `nat -> nat` , `k : nat -> nat` | `f x = zero` , `k x = suc zero` and `f = k : nat -> nat` | fewer arguments than the type of `f` |

`zero = suc zero` or `Falsity` follows from each of them.

This is not a gap in the Lean proof: such equations are assumptions, and an assumption can be false. The problem is that YUP does not say that it treats them as assumptions.

**Cause.** The checks only look at entries of the shape `f p1 ... pn = r` at the function's own type. For equations at one type, 0.12.0.2 only compares their arguments with those of the definitions of `f`.

**Also wrong in the text.** The comment at the top of `correctness/YUP/ChecksPoly.lean` says that equations that do not overlap cannot contradict each other. The theorem there (`apart`) is right, and only says that no arguments match both. The manual says that YUP warns if a definition of `f` applies to the arguments of an equation at one type, which is not so with swapped sides or fewer arguments.

**Proposed fix.** Warn about every equation about a declared function that is not a checked definition, and reject it with `--strict-definitions`. Harmless equations, such as `f zero = zero` at one type, would be warned about too.

**Fix (0.12.0.3).** Not as proposed. Whether assumptions contradict each other cannot be decided, and a rule for the ones that look wrong always misses some: two versions of the proposed one did. So an entry that does not define a function is an assumption, and YUP does not judge it. The examples above are accepted without a warning, and this is intended. The comment in Lean and the manual are corrected (Lean: `apart_false`, `one_type_assumed`).

---

## Checked polymorphic definitions are not fully proven

**Status: Fixed (0.12.0.2).** Found in 0.12.0.

**Fix (0.12.0.2).** Proven in Lean, following the plan below (`correctness/README.md` describes the theorems):
- The rules are sound in every standard model, at every choice of types (`YUP.Ext.sound`), and so are whole files (`file_sound`).
- Checked definitions can be made true in every standard model, at every type at once, without changing any other name (`checked_extends`).
- So if a file proves `Falsity`, one of its assumptions is false (`falsity_from_assumptions`). A file without assumptions does not prove `Falsity` (`checked_file_consistent`), nor does one whose assumptions are true in some standard model and do not mention the defined names (`conservative`). The assumptions of `classical` and `extensionality` are true in every standard model.

One choice in the table below changed: `equality on` and evaluation compare `[]` and constructors without their types, as the checker already did, since this is proven to be sound for typed equations (`erase_eq`).

What is still not proven is that the OCaml code follows these rules: it is matched by reading and by tests, as for the rest of YUP. The rest of this entry is as it was written while it was open.

**Since:** 0.12.0 (polymorphism); the part about assumptions since 0.11.3.

What is proven in Lean: using a theorem at an instance is sound (`sound_inst`, `sound_instL`), and in a whole file no theorem is Falsity provided the definitions can be true at all their instances (`file_sound`, `file_consistent`). That checked polymorphic definitions can be true at all their instances is not proven, which is how the issue above went unnoticed.

Also not covered, since 0.11.3 and for definitions without type parameters too: files that have both checked definitions and assumptions (entries that are not checked definitions), including files that import `classical` or `extensionality`. The theorem of checked definitions (`checked_consistent`) is for files whose entries are all checked definitions.

The checker and the Lean model are matched by reading the code, as for the rest of YUP.

**Plan.** Redo polymorphism bottom up: write its rules in the notes, prove them in Lean, then make the checker match them. The rules are written (notes, Sections 15 and 17); the Lean proof and the checker changes are not done.

The Lean model so far is Henkin's: a function type need not contain every function. In such models some assumptions that are false in ordinary maths are true, such as `forall g : nat -> nat . g zero = zero`, and with them a checked definition can be false. So the proof moves to HOL's standard models: every type is a non-empty set, a function type contains every function, and functions that agree on every argument are equal. `correctness/YUP/Spike.lean` (not part of the build) checks that this model can be written in Lean.

The theorem to prove (`checked_extends`): take any model of the types and of the names without a checked definition. Give each checked function the function its equations describe, and any value where no equation applies. Then every checked definition is true at every type, and nothing else in the model changes. So if a file proves `Falsity`, its assumptions are false in ordinary maths: either about the names they constrain, or because they contradict the checked definitions.

Where Lean and HOL differ, the choice taken:

| Question | Choice | Why |
|---|---|---|
| What types mean | HOL: sets, with every function | Lean reads definitions as abbreviations, which YUP's cannot be (no `fun`, no recursor) |
| Polymorphic names | HOL: one value per type; an instance is a name with a type | |
| `[]` and constructors of types with `'a` | HOL: tagged with their type, like polymorphic names | The checker will compare `[]` with its type in `equality on` and in evaluation |
| Open types in definitions | HOL: every type parameter on the right side is in the type of the function (0.12.0.1) | |
| Polymorphic recursion | Lean and OCaml: allowed | YUP signatures are annotations, which is how OCaml allows it |
| Termination | Lean: structural recursion on one argument | What the checker already does |
| What `'a` ranges over | The types of the language | An entry with `'a` is true when it holds at every type |

Order: the Lean proof first, then the checker is compared with the notes, with a rejecting test for every check, and changed to match.

---

## The warning about overlapping equations can be wrong

**Status: Fixed (0.12.0.3).** Found in 0.12.0.2 (by Codex).

**Since:** 0.12.0.2, which added the warning for equations at one type.

**The problem.** An equation at one type with the same variable twice in its arguments can be said to overlap a definition when it does not. For `f : bool -> bool -> 'a -> nat`:

```
[def] : forall x : 'a . f true false x = zero : nat ;
[diag] : forall b : bool . f b b zero = suc zero : nat ;
```

YUP warns that `[diag]` is also about `f true false zero`, and rejects it with `--strict-definitions`. But `b` cannot be both `true` and `false`, so the two never apply to the same arguments.

**Cause.** `overlap` in `Definitions.ml` treats each variable as any value, on its own. That is right for checked definitions, where a variable occurs once in the arguments (notes, Section 15, condition 1), but equations at one type are not checked for this.

**Proposed fix.** The rule proposed in the entry above replaces this warning: `[diag]` would still be reported, because it is not a checked definition, and not because of an overlap.

**Fix (0.12.0.3).** The warning is removed.

---

## The test can pass when something is broken

**Status: Fixed (0.12.0.4).** Found in 0.12.0.2, in `make test` as one test.

**The problem.** `make test` ends with `ALL TESTS PASSED` in these cases:
- **An added `axiom` in the Lean proof**, e.g. `axiom cheat : False`. It only checks that the proof builds and has no `sorry`. A file that no other file imports is not checked at all.
- **A deleted test**: an `.expected` file without its proof is not noticed.

Also:
- **`tests/run_tests.sh` run directly** tests the last build, so it passes when the source no longer compiles. `make test` compiles first.
- **`run_tests.sh --update`** saves the output of a proof that was stopped for taking too long as the expected one.
- **The random tests have no time limit**, so a checker that does not stop makes the test hang.
- **`tests/random/soundness.ml` misses some mistakes.** If evaluation ignores the type of an instance (a mistake in `match_term`), it finds nothing; the test proofs do. (Fixed in 0.12.0.3.)

**Proposed fix.** Compare the axioms of the main theorems (`#print axioms`) with an expected output; fail on an `.expected` file without a proof; let the script compile first; do not save a stopped proof; a time limit for the random tests; and more kinds of definitions and goals in `soundness.ml`.

**Fix (0.12.0.4).** As proposed. The main theorems are also compared, and every Lean file must be imported in `YUP.lean`. Each case above was tried, and `make test` fails.

---

## Annotations in exists elimination use the wrong variable name

**Status: Fixed (0.12.0.3).** Found in 0.12.0.2.

**Since:** 0.9.4 or earlier; accepting wrong ones since 0.10.0.

**The problem.** In `we know [h] : A with y because [e]`, where `[e]` is `exists x : nat . x = zero : nat`, the hypothesis `[h]` is `y = zero`, but the annotation `A` is compared with `x = zero`. So:
- the right annotation is rejected: `'(x = zero : nat)' is not an equivalent proposition to '(y = zero : nat)'`;
- `x = zero : nat` is accepted, also when `x` is another variable in the proof. The hypothesis added is still `y = zero`, so nothing false is known to follow;
- since 0.12.0, an annotation with a polymorphic name is rejected even when both variables are called `x`.

**Cause.** `ExistsL` in `Checker.ml` compares the annotation with the proposition before `x` is replaced by `y`, and checks it without `y` in the context.

**Proposed fix.** Compare with the proposition after the replacement, as in the notes (rule ∃L). `tests/valid/constructs.proof` uses the wrong name, and has to change.

**Fix (0.12.0.3).** As proposed (`tests/valid/annotation_exists.proof`, `annotation_exists_poly.proof`, `tests/checker/annotation_exists_other.proof`).

---

## Evaluation can hang on a large result

**Status: Fixed (0.12.0.4).** Found in 0.12.0.2.

**Since:** 0.11.4 (evaluation).

**The problem.** `by evaluation` should stop with an error for terms that take too long, but the limit counts steps and not the size of the term. With these checked definitions, `full` of 40 takes about 80 steps, gives a tree with 2^40 leaves, and does not stop in practice:

```
Types: t = l | nd of t * t ;
Signatures: dup : t -> t ; full : nat -> t ;
Definitions:
    [d] : forall x : t . dup x = nd x x : t ;
    [f0] : full zero = l : t ;
    [fs] : forall n : nat . full (suc n) = dup (full n) : t ;
```

**Proposed fix.** Also limit the size of the result.

**Fix (0.12.0.4).** As proposed: at most 100000 symbols (`tests/checker/eval_large_result.proof`).

---

## Checking is slow with many definitions

**Status: Fixed (0.12.0.4).** Found in 0.12.0.2.

**Since:** 0.11.4 (evaluation); slower for polymorphic functions, since 0.12.0.

**The problem.** With two equations for each function, 80 functions on `nat list` take about 3 seconds. Polymorphic ones, on `'a list`, take 0.2 seconds for 20 functions, 3 for 40, and about 40 for 80.

**Cause.** The rules for evaluation are computed again from all the definitions after every entry (`check_file` in `TopLevel.ml`).

**Proposed fix.** Compute them when a proof first needs them.

**Fix (0.12.0.4).** As proposed, and the types of instances are kept in a hash table. The 80 polymorphic functions take 0.1 seconds.

---

## A polymorphic theorem as an argument of `with` is rejected

**Status: Fixed (0.12.0.3).** Found in 0.12.0.2.

**Since:** 0.12.0 (polymorphism).

**The problem.** If `[use]` is `(forall xs : nat list . len xs = len xs : nat) => {q}` and `[refl]` is the theorem `forall xs : 'a list . len xs = len xs : nat`, then `[use] with ([refl])` is rejected. The manual says that the type a use needs is worked out. The error message also points at `[refl]` instead of the `with`. Writing the annotation on `[refl]` works.

**Cause.** The types of the argument are fixed before it is compared with the premise (`lookup_closed` in `Checker.ml`).

**Fix (0.12.0.3).** The types are left open until the argument is compared with the premise (`tests/valid/poly_with_argument.proof`).

---

## An undeclared type is accepted in an annotation

**Status: Fixed (0.12.0.3).** Found in 0.12.0.2.

**Since:** 0.12.0 (polymorphism).

**The problem.** An annotation on a use of a polymorphic theorem can name a type that is not declared, e.g. `[r] : (forall x : foo . x = x : foo) and Truth` for a theorem about `'a`. Nothing false is known to follow from this.

**Cause.** An annotation that is not well formed is used as it is written, without its error (`elab_or_raw` in `Checker.ml`).

**Fix (0.12.0.3).** An annotation must be well formed (`tests/checker/poly_annotation_undeclared_type.proof`).

---

## Errors without a position, or with the wrong one

**Status: Fixed (0.12.0.4).** Found in 0.12.0.2.

**Since:** 0.10.0 or earlier, except where noted.

- **A comment that is not closed** gives `[UNEXPECTED EXCEPTION] : Failure("lexing: empty token")`, without a position. The manual does not say that comments cannot be nested.
- **A wrong `by [H]`** is reported at the goal, which can be in the statement of the theorem, and not at the `by [H]`. It can also be said to be in a `we know ... because` that is before it and is correct.
- **Terms that only differ in the type of an instance** (0.12.0): `Evaluation gives '(f nil)' and '(f nil)', which are not equal`, without saying that the types differ.
- **A term with about 100000 nested `suc`s** gives `[UNEXPECTED EXCEPTION] : Stack overflow`.

**Fix (0.12.0.4).** All four (`tests/parse_errors/comment_not_closed.proof`, `tests/checker/with_wrong_argument.proof`, `by_not_equivalent.proof`, `poly_eval_same_text.proof`). Terms that are nested too deeply give an error without a position. The manual says that comments cannot be nested.

---

## The manual has the wrong precedence for `suc`

**Status: Fixed (0.12.0.3).** Found in 0.12.0.2.

**Since:** 0.12.0, which changed the precedence.

**The problem.** The list of precedences in the manual puts `suc` below `::`, and says that `suc a :: []` is `suc (a :: [])` and invalid. It is `(suc a) :: []`, as the changelog and the rest of the manual say.

**Fix (0.12.0.3).** The list is corrected.

---

## The Lean proof does not state the rules of the notes

**Status: Fixed (0.12.0.3).** Found in 0.12.0.2.

**Since:** 0.10.0 (the first Lean proof), for what was in it then.

**The problem.** The Lean proof is meant to be about the rules in `notes.tex`, and the checker is meant to follow them too. But some conditions in the notes were written in English, so the two could not be compared directly, and they differ:

| Rule | Notes and checker | Lean (`YUP.Ext`) |
|---|---|---|
| injectivity | one equation between arguments, or all of them in order | any conjunction of them, in any order, at any type |
| checked definitions, 1 | each variable occurs exactly once in the arguments | at least once |
| checked definitions, 4 | no cycle of definitions | an order of the functions (`rank`) is given |
| instances of names | only at instances of the declared type | at any type |
| well-formed types | a declared type gets its number of parameters | not stated |
| evaluation | the checked definitions, until no step applies | any equations in the context, any number of steps |
| entries and hypotheses | entries can be used at every type, hypotheses of the proof cannot | the instances are chosen before the proof |
| missing cases | a warning | not stated |

Where both state a rule, Lean allows more than the notes, so this is not known to make anything unsound. But that what the notes accept is covered by the Lean theorems is not proven, and has to be believed.

**Proposed fix.** Write the rules in the notes as inference rules and equations, without conditions in English; state the same rules in Lean; and prove the theorems for those.

**Fix (0.12.0.3).** As proposed, for sections 13 to 17 of the notes (`correctness/YUP/Notes.lean`). The differences that are left are listed at the top of that file.

---

## Warnings about definitions are not shown when a proof fails

**Status: Fixed (0.12.0.4).** Found in 0.12.0.3.

**Since:** 0.11.3 (checked definitions).

**The problem.** The definitions are checked after all the proofs. If a proof fails, YUP stops at that error, and says nothing about the definitions. So a student who is working on a proof does not see that a definition is wrong until the whole file is correct. It can also be why the proof fails: evaluation does not use unchecked definitions.

```
Signatures: f : nat -> nat ;
Definitions: [f loop] : forall n : nat . f n = suc (f n) : nat ;
Theorem [t] : Statement: Falsity Proof: tt QED.
```

Only the error in `[t]` is shown. With a correct proof, YUP warns about `[f loop]`.

**Proposed fix.** Show the warnings also when a proof fails, before the error.

**Fix (0.12.0.4).** As proposed (`tests/checker/definition_warning_before_error.proof`). Missing cases are only reported if all the definitions were read, since a case may come after the proof that fails (`definition_warning_later_case.proof`).

---

## A missing hypothesis in `with` is reported at the wrong place

**Status: Fixed (0.12.1).** Found in 0.12.0.4.

**Since:** 0.10.0 or earlier.

**The problem.** In `[f] with ([q])`, if there is no hypothesis `[q]`, the error `Hypothesis '[q]' is not in scope` points at the premise of `[f]`, where `[f]` is assumed or stated, and not at the `with`. It was missed when the positions of other errors were corrected in 0.12.0.4.

**Cause.** `apply_spine` in `Checker.ml` looks up the hypothesis with the position of the proposition.

**Proposed fix.** Use the position of the `with`.

**Fix (0.12.1).** As proposed (`tests/checker/with_missing_hypothesis.proof`).

---

## The notes do not give the rules for finding types

**Status: Fixed (0.12.1.1).** Found in 0.12.0.4.

**Since:** 0.12.0 (polymorphism).

**The problem.** The notes say that a polymorphic name, theorem or definition can be used at any types (rules (instance) and (entry), section 17), and that the checker finds the types "by unification". How it does this is not given as rules, so `src/Types.ml` cannot be compared with the notes. Section 3 gives such implementation rules for types without parameters. Missing are:
- unification: when two types with unknowns are made equal, and when this fails (`unify`, `occurs`);
- type inference and checking with unknowns: where new ones are made, for names, `[]`, `::`, pairs, applications and constructors (`infer_term`, `check_term`, `check_constructor`);
- what happens to unknowns that are left: a type parameter in an entry, a fixed type in a proof (`close`);
- which instances of a cited equation `equality on` and `evaluation on` use (`cited_equations`).

This is not known to make anything unsound: Lean proves that the rules are sound for every choice of types, so it does not matter for soundness how they are found, if the result has the types the rules need. That it has them is not proven, only tested.

**Proposed fix.** Give the implementation rules in the notes, next to (instance) and (entry), and prove in Lean that what they accept has a type by the rules that are there. Compare the checker with them.

**Fix (0.12.1.1).** As proposed: notes, section 17.7, and `correctness/YUP/Infer.lean` (`found_types`, `found_prop`, `aeq_sound`, `cites_hyp`). Comparing the checker with them found the problem below with `exists`. That the rules find types whenever there are some, and that they stop, is not proven.

---

## Opening a polymorphic `exists` ignores the types of the annotation

**Status: Fixed (0.12.1.1).** Found in 0.12.1, by comparing the checker with the rules for finding types (see the entry above).

**Since:** 0.12.0 (polymorphism).

**The problem.** An entry can be used at any types, and an annotation can say which. In exists elimination the types are fixed before the annotation is compared, so this valid proof is rejected:

```
Definitions: [e] : exists x : 'a . x = x : 'a ;
Theorem [t] : Statement: exists x : nat . x = x : nat
    Proof: we know [h] : y = y : nat with y because [e] . choose y . by [h]
QED.
```

The error is `Expected term of type 'nat' but got term 'y' of type ''_1'`. Writing the annotation on `[e]` instead works.

**Cause.** `ExistsL` in `Checker.ml` uses `lookup_closed`. It is the same mistake as with the arguments of `with` (fixed in 0.12.0.3).

**Proposed fix.** Leave the types open until the annotation is compared, and close them then.

**Fix (0.12.1.1).** As proposed (`tests/valid/annotation_exists_types.proof`). The rules allowed this proof: Lean derives it (`open_entry`, `open_entry_example`).

---

## The expected output for the Lean theorems contains an error

**Status: Fixed (0.12.1.1).** Found in 0.12.1.

**Since:** 0.12.0.4, which added it.

**The problem.** `tests/lean/theorems.expected` starts with `error: Unknown option pp.width`. The option in `tests/lean/theorems.lean` does not exist, and the error was saved with the output. `make test` compares the output with this file, so it passes. The theorems and their axioms are listed and compared as intended.

**Proposed fix.** Remove the option, and save the output again.

**Fix (0.12.1.1).** As proposed.

---

## Type errors show the internal names of unknown types

**Status: Fixed (0.12.1.1).** Found in 0.12.1.

**Since:** 0.12.0 (polymorphism).

**The problem.** While YUP finds the types of a term, a type that is not known yet has a name such as `?3`. Errors can show it, e.g. `Expected term of type '(?3 -> ?3)' but got term 'g' of type '(?3 -> (?3 list))'`. The error is right, but the manual does not say what `?3` is, and the number means nothing to the reader.

**Proposed fix.** Number the unknown types from the start in each error, and explain them in the manual.

**Fix (0.12.1.1).** As proposed (`tests/checker/find_types_occurs.proof`, `unknown_types_numbered.proof`).

---

## The order of the cited equations changes the result

**Status: Fixed (0.12.2).** Found in 0.12.1.1, by comparing the notes with the checker rule by rule.

**Since:** 0.12.0 (polymorphism).

**The problem.** In `equality on` and `evaluation on`, a cited polymorphic equation is used at every type at which its names occur (notes, section 17.7), so the order should not matter. This proof is rejected, and accepted with `([n] ; [g])`:

```
Signatures: d : 'a ; k : 'a -> nat ; q : 'a -> 'b list -> 'a ;
Definitions: [g] : q d [] = true : bool ; [n] : q d [] = zero : nat ;
Theorem [t] : Statement: Truth
    Proof: we know [h] : k (q d []) = k true : nat because equality on ([g] ; [n]) . tt
QED.
```

What is accepted is still right: only valid proofs are lost.

**Cause.** The types in the goal after `because` are not known yet. In `cited_equations` in `Checker.ml`, the first equation that fits also decides them, since `Types.attempt` keeps what it found. The rule (cite) starts from nothing for each equation.

**Proposed fix.** Forget what was found after each equation, as in the notes.

**Also.** `we know [k] : f [] = q : nat because equality on ([m])` is accepted for `[m] : f [] = q : nat` with `f : 'a list -> nat`, since citing `[m]` decides the type of `[]` in the goal. The rules do not allow it: they do not say what happens to unknown types of the goal in (eq) and (evaluation). It is a valid proof, so the notes have to say it.

**Fix (0.12.2).** The unknown types of the goal are fixed types while equations are cited, and stay unknown afterwards: rule (fixed) in section 17.7 of the notes, `Fixed.lean`. The order does not matter; the example is rejected in both orders, and `[m]` is accepted.

---

## `choose` decides unknown types too early

**Status: Fixed (0.12.2).** Found in 0.12.1.1, by comparing the notes with the checker rule by rule.

**Since:** 0.12.0 (polymorphism).

**The problem.** The rules allow this proof, with `len` at `nat list`, but it is rejected:

```
Signatures: len : 'a list -> nat ;
Theorem [t] : Statement: (forall xs : nat list . len xs = zero : nat) => exists n : nat . n = zero : nat
    Proof: assume [h] . we know [k] : len [] = zero : nat because [h] with ([]) . choose (len []) . by [k]
QED.
```

The error is that the two propositions `are written alike, but use a polymorphic name at different types`. The same term is accepted as an argument of `with`.

**Cause.** `ExistsR` in `Checker.ml` uses `elab_term`, which closes the types, where `with` uses `elab_term_open`. It is the same mistake as in `with` (fixed in 0.12.0.3) and in exists elimination (fixed in 0.12.1.1).

**Proposed fix.** Leave the types of the term open until the rest of the proof is checked.

**Fix (0.12.2).** As proposed, until a simple proof is checked: (∃R) in section 17.7, `UPf.exR` and `choose_example` in Lean, `tests/valid/choose_open_types.proof`.

---

## The notes: three rules allow more than they should

**Status: Fixed (0.12.2).** Found in 0.12.1.1, by comparing the notes with the checker rule by rule. The checker is right in all three.

**The problem.**

- Section 6.2, alpha-equivalence of `forall` and `exists`: the second premise swaps the wrong variable, `(x z) B'` for `(y z) B'`. As written, `exists y : nat . suc x = y : nat` is equal to `exists x : nat . suc x = y : nat`, from which `Falsity` can be proven, and `forall x : nat . x = x : nat` is not equal to `forall y : nat . y = y : nat`. Lean uses indices instead of names, so it does not have this rule.
- Section 7.1, induction through P( ): nothing says that the variables of a case are new, as section 7.2 does. With `[s] : {r (suc n)}` as a hypothesis, `case suc n` could use it to prove the false `forall m : nat . {r m}`.
- Section 15.3, E_f: the variables of the patterns do not have to be among those of the `forall`s, as they do in the checker, in the manual and in Lean. As written, `f y = zero : nat` with `y : nat` from `Signatures` is part of the definition of `f`.

**Proposed fix.** Swap `(y z)` in B'; remove section 7.1, since 7.2 has the same rules in full; add the condition to E_f.

**Fix (0.12.2).** As proposed. Lean now has these rules with names, and `old_rule` shows that the old rule for `forall` was wrong.

---

## The notes: rules that are missing or not complete

**Status: Fixed (0.12.2).** Found in 0.12.1.1, by comparing the notes with the checker rule by rule. Each is implemented.

**The problem.**

- `{ t }` has no rule: grammar, well-formedness, alpha-equivalence, swapping and substitution.
- `TODO` is not mentioned.
- Section 9.1 only has some of the simple proofs: `equality on`, `evaluation on`, `by evaluation`, `by distinctness`, `by injectivity` and `therefore` are missing.
- FV, `[x -> t]`, `(x z)` and the entailment of section 8 are used, but not defined.
- (hyp-label) does not say that A is a well-formed proposition.
- An annotation `[H] : A` has no rule, and (by) does not say that propositions are compared up to alpha-equivalence.
- Alpha-equivalence has no rule for pairs.
- When a name is used twice in a context, the newest is meant, which is not written.
- Section 15.3, condition (3) does not say what it means for a constant.
- The implications and `forall`s on the left (⊃L, ∀L) are in the notes and in `Checker.ml`, but cannot be written in a proof.

**Proposed fix.** Add the rules, and remove what cannot be written.

**Fix (0.12.2).** As proposed, each with its counterpart in Lean. (⊃L) and (∀L) are kept, and marked as not used.

---

## The manual: statements that are not true

**Status: Fixed (0.12.2).** Found in 0.12.1.1, by testing the statements of the manual.

**The problem.**

- A file with `TODO` returns `1`, which is only written in the README.
- Names of hypotheses can also have spaces and underscores.
- `forall a : 'a . exists b : 'b . a or b and a => a` is a parse error, since propositions start with an upper case letter.
- `forall n : nat . suc n` is given as something that is checked for being well formed, but it is always a parse error.
- `we know [H] because p` is a parse error, since the proposition is required: `we know [H] : A because p`.
- In the grammar at the end, `forall` and `exists` have a term where a variable is required.

**Proposed fix.** Correct them.

**Fix (0.12.2).** As proposed.

---

## Fibonacci, `sorted` and `last` are not accepted as definitions

**Status: Fixed (0.12.2).** Found in 0.12.1.1, by writing an exercise sheet.

**Since:** 0.12.0, which added the checks of definitions.

**The problem.** In a recursive call, the smaller argument has to be a variable of the pattern. `suc n` is smaller than `suc (suc n)`, but it is not a variable, so the equations are not used by evaluation, and rejected with `--strict-definitions`:

```
[fib two] : forall n : nat . fib (suc (suc n)) = plus (fib (suc n)) (fib n) : nat ;
```

The warning says that `the call (fib (suc n)) is not on a smaller argument`, which is not true. `sorted (x :: y :: ys)` and `last d (x :: y :: xs)`, which call themselves on `y :: ys` and `y :: xs`, have the same problem.

**Cause.** The rules of section 15.3 of the notes, and `smaller` in `Definitions.ml`, which follows them.

**Proposed fix.** Allow any proper part of the pattern: notes, then Lean, then the checker.

**Fix (0.12.2).** As proposed: sub(p) in section 15.2, `fib_checked`, `sorted_checked` and `last_checked` in Lean, `tests/strict/def_smaller_parts.proof`. On 7500 random definitions, every accepted one stopped on the values that were tried.

---

## `equality on` is slow with many equations

**Status: Fixed (0.12.2).** Found in 0.12.1.1. A chain `a0 = a1`, `a1 = a2`, ... of 40 equations takes 0.3 s, of 80 takes 2.7 s, and of 120 takes 10 s. Exercises are not affected.

**Cause.** `CongruenceClosure.ml` searches its lists again at every step.

**Proposed fix.** A faster data structure for the same rules (section 8 of the notes).

**Fix (0.12.2).** Hash tables, with the same rules: 0.007 s, 0.045 s for 40 and 120 equations. The same answers and messages on 36000 random problems.

---

## Errors that are wrong or do not help

**Status: Fixed (0.12.2).** Found in 0.12.1.1, by making the mistakes that students make.

**The problem.**

- A missing argument of `with` shows internal names: `(forall _var_1_ : nat . {((r n) _var_1_)})`. It does not say that an argument is missing.
- `P : nat -> prop` is accepted in `Signatures`, but `P` can never be used, since a predicate starts with a lower case letter. The error for `{P x}` is `expected a term after '{'`.
- `[a` without `]`, and a character that a name of a hypothesis cannot have, give `unknown symbol '['`.
- Errors about `since` have doubled quotes, `''or' elimination'`, and are not said to be in `since`.
- Proofs in errors are not printed as they are written: `by absurdity of [f]` as `absurd [f]`, `we get [new]` with the name of the other hypothesis and an extra `;`, and `equality on` as `by equality`.
- Overlapping equations with the same name, one from a library: `[plus zero] and [plus zero] both apply to`.
- Importing a folder gives `Is a directory`, without the name of the library or the line.
- When YUP is started through a symbolic link, the library in `extra/library` is not found, and the error does not show the folder that was searched.
- A file that starts with a byte order mark, as some Windows editors write, is rejected.

**Proposed fix.** Correct each of them, and say `[all] still needs an argument for 'forall n : nat'` in the first.

**Fix (0.12.2).** As proposed, except that the error for two equations with the same name does not say which one is from the library.

---

## Warnings about `TODO` are in the wrong order

**Status: Fixed (0.12.2).** Found in 0.12.1.1.

**The problem.** In an induction, a pair or a `since`, the warning for the last `TODO` is printed first. When a file has a `TODO` and then an error, the line `***[error]***` is printed as `.....[error]***`.

**Cause.** `>>` in `AbstractSyntax.ml` is a function, and OCaml evaluates its second argument first, so the second case is also checked when the first has failed. `TopLevel.ml` does not count `TODO` as a warning when it prints the error.

**Proposed fix.** Check the cases in the order in which they are written.

**Fix (0.12.2).** As proposed.

---

## The manual: more that is wrong or missing

**Status: Fixed (0.12.2).** Found in 0.12.1.1, by using the manual to write an exercise sheet.

**The problem.**

- The cases of an induction can be in any order for declared types and must be in order for `nat`, `list` and `bool`. The manual says that it is the same rule.
- The example of a predicate is explained with other names than it has (`raven` and `black` for `r` and `b`).
- `[H] with (a;b;c;[A];[B];C])` misses a `[`.
- From `{q xs}` and `append xs [] = xs`, `{q (append xs [])}` cannot be proven without an assumption. This is only in the roadmap.
- The quick reference has no grammar for proofs, and it is not said that columns are counted from 0.

**Proposed fix.** Correct them, and allow any order of cases for the built-in types too.

**Fix (0.12.2).** As proposed. That `{q (append xs [])}` needs an assumption is in the manual now; it is still a limitation.

---

## The tests do not notice that basic rules are broken

**Status: Fixed (0.12.2).** Found in 0.12.1.1, by planting 1276 mistakes in the checker: 250 pass all proof tests. The checker itself is right: it rejects every proof below.

**The problem.** Each of these mistakes passes all proof tests, and the checker with it accepts a proof of `Falsity`:

- `[H] : A` is not compared with H; the result of `with` is not compared with the goal;
- `by absurdity of [H]` accepts any H;
- the right side of `(p , q)`, the left case of `since`, or a case of an induction on `bool` is not checked;
- `true` is equal to `false`, or names with the same type are equal.

`correctness/README.md` says that each side condition has a test that must fail, and that each guard was tested this way, which is not true.

**Proposed fix.** Add a proof for each mistake that is not noticed (the review wrote 220 proofs, which catch 137 of the 250), look at those that are left, and correct the README.

**Fix (0.12.2).** As proposed. Of the 250 mistakes, 129 are noticed now, 40 are in code that was replaced, and 81 are left; by reading, those do not change what is accepted (`tests/README.md`).

---

## `make test` does not notice a changed rule or a new axiom in Lean

**Status: Fixed (0.12.2).** Found in 0.12.1.1. The Lean proof itself is complete, and uses only the axioms of Lean.

**The problem.** `tests/lean/theorems.expected` has the statements of the main theorems, but not the definitions that they are about. After changing `Nf` in `Notes.lean` so that the rule (evaluation) can never be used, and adding `axiom cheat : False` with a false theorem, `make test` still passes. Deleting tests is not noticed either. The changelog of 0.12.0.4 and an entry above say that an added axiom and a deleted test are noticed, which is only true for the theorems in the list, and not for tests.

**Proposed fix.** Print the rules as well, check the axioms of all theorems, and keep the number of tests.

**Fix (0.12.2).** As proposed: `tests/lean/theorems.lean` writes out the rules and a number for every definition that the theorems are about, and checks the axioms of everything. Each of the three changes above now fails.

---

## Lean: where it does not cover the notes or the checker

**Status: Fixed (0.12.2).** Found in 0.12.1.1.

**The problem.**

- Finding types (section 17.7): a variable cannot have an unknown type in Lean, but it can in the notes and the checker, when an `exists` is opened with an annotation.
- There is no theorem that goes from the arguments of `with`, or an annotated hypothesis, whose types are not known yet, to a proof by the rules.
- That cited equations are well typed is assumed where it should follow from the file being well formed.
- `M |= A` is for all closed types in the notes. In Lean, it is also for lists of types and type parameters, which have one element in the model that is constructed. So `exists x : 'a . exists y : 'a . (x = y : 'a) => Falsity` is false in Lean's model, and the theorem about assumptions (`conservative`) says less than the notes for a file with such an assumption.
- Alpha-equivalence, substitution and free variables have no rules in Lean, which uses indices for bound variables.

**Proposed fix.** Extend the Lean proof to each of them.

**Fix (0.12.2).** As proposed: `Infer.lean`, `Found.lean`, `Fixed.lean`, `Names.lean`, `Written.lean`, and `Valid` in `Typing.lean`.

---

## Two libraries with the same name can be taken for one file

**Status: Fixed (0.12.2.1).** Found in 0.12.2, by a review of the planted mistakes that no test notices.

**The problem.** When YUP is started through a symbolic link to its folder, and a file is checked in a folder `extra/library` of one's own, a library there and the standard library with the same name count as the same file, and the second one is not read. A valid file is then rejected, e.g. with `Variable 'plus' is not in scope`, or a name that is declared in both is not reported.

**Cause.** `canonical` in `TopLevel.ml` removes `x/..` from the path. If `x` is a symbolic link, `x/..` is not the folder that `x` is in.

**Proposed fix.** Compare the files, and not their paths.

**Fix (0.12.2.1).** As proposed: the number of the file on its disk (`tests/own_library`).

---

## Some mistakes that no test notices do matter

**Status: Fixed (0.12.2.1).** Found in 0.12.2, by a review of the 81 planted mistakes that are left (see "The tests do not notice that basic rules are broken").

**The problem.** `tests/README.md` says that those that are left do not change what is accepted, which was only checked by reading. It is not true for 13 of them: two crash, three mistake two libraries for one file, for some folders, four are about the exact limits of evaluation, and four accept or reject a proof against the rules, e.g. an unknown type that is not equal to itself. None was found that lets something false be proven. Of the others, 15 only change a message, its lines, or the time, 52 make no difference, and one is noticed only with the problem above.

**Proposed fix.** Add tests for them, and give the reason for each that is left.

**Fix (0.12.2.1).** As proposed: `tests/planted_mistakes.md`. All 13 are noticed, or in code that was replaced.

---

## Cited equations that share a name only with each other

**Status: Fixed (0.12.2.2).** Found in 0.12.2, by a review of the planted mistakes that no test notices.

**Since:** 0.12.0 (polymorphism).

**The problem.** This proof is right, but it is rejected, as the rule (cite-none) in section 17.7 of the notes says:

```
Signatures: e : 'a list ; l : 'a list -> nat ; a : nat ; b : nat ;
Definitions: [H1] : l e = a : nat ; [H2] : l e = b : nat ;
Theorem [t] : Statement: a = b : nat Proof: equality on ([H1] ; [H2]) QED.
```

Neither `l` nor `e` is in the goal, so each equation is used at a new type of its own, and `l e` is not the same in both.

**Proposed fix.** To be decided, starting with the rule in the notes: use such equations at the same types.

**Fix (0.12.2.2).** The rule stays. An equation about `e` at one type chooses the type, and the proof is accepted:

```
we know [type] : e = e : nat list because by evaluation . equality on ([type] ; [H1] ; [H2])
```

The error says this, and the manual explains it (`tests/valid/cite_chain_type_chosen.proof`). Lean also asks for the type, `(H1 (α := Nat)).symm.trans H2`. Trying types automatically, as Isabelle's Sledgehammer does, needs a limit on the number of rounds, which would make it hard to say what is accepted.

---

## `equality on` does not say when the type in the goal is unknown

**Status: Fixed (0.12.2.1).** Found in 0.12.2.

**The problem.** With `[n] : e = [] : nat list` and `[p] : f e = zero : nat`, `we know [k] : f [] = zero : nat because equality on ([n] ; [p])` is rejected, since the type of `[]` is not known, and `[p]` is only about `nat list`. The error only says that `f []` and `zero` could not be proven equal.

**Proposed fix.** Say it, and what can be written instead.

**Fix (0.12.2.1).** As proposed (`tests/checker/goal_type_unknown.proof`).

---

## The lines of an error depend on what was checked before

**Status: Fixed (0.12.2.2).** Found in 0.12.2. The text of an error is broken into lines with the internal numbers of unknown types (`?37`), and these are replaced after that (`?1`). So a longer file can break the same error at another place. The text is right.

**Fix (0.12.2.2).** A message marks where a line can end, and is split into lines when it is printed (`layout` in `StringFormats.ml`, `tests/checker/message_lines_longer.proof`).

---

## The error for a proof that is not simple does not mention `choose`

**Status: Fixed (0.12.2.3).** Found in 0.12.2.2.

**Since:** 0.12.2, where `choose t . p` became a simple proof.

**The problem.** When a proof after `because` is not simple, the error lists the simple proofs, but not `choose t . p`. The manual has it.

**Proposed fix.** Add it to the list.

**Fix (0.12.2.3).** As proposed.

---

## The manual: two constructors that are equal as functions

**Status: Fixed (0.12.2.3).** Found in 0.12.2.2.

**Since:** 0.11.1.

**The problem.** The manual says that `by distinctness` and `by injectivity` are not for `rect w` and `circle`, since two different constructors can be equal as functions. They cannot: `circle = rect w` gives `circle zero = rect w zero`, which `by distinctness` rules out. The checker is right.

**Proposed fix.** Say that both sides have to be applied to an argument first.

**Fix (0.12.2.3).** As proposed.

---

## Messages that do not help, or give a wrong reason

**Status: Open.** Found in 0.12.2.3, by the review of the manual.

**The problem.**

- `equality on` with a hypothesis that starts with `forall` says `Expected hypothesis for 't=t:nat' but '[plus zero]' points to proposition '(forall n : nat . ...)'`. It does not say that `with` is needed first.
- When the type of a name in the goal is not known, the error suggests a goal with one more variable, `forall xs : nat list . xs = [] : nat list => ...`. That is hard to follow. The manual now says what shows the type: the type of the equality, or a term such as `zero :: []`.
- For `empty_length = length [] : nat` with `empty_length : nat`, the warning says that `empty_length could have a different value at each type`. It has one value: the equation says that it is the length of `[]` at every type, and YUP does not check that these are the same.

**Proposed fix.** Better texts. What is accepted does not change.
