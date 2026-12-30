# Potential additions

Ideas for YUP, with the options considered for each. Nothing here is decided until its status says so.

**How this file is kept.** Entries are not deleted. Each has a status:

- **Open**: not decided; the options are listed with their pros and cons.
- **Done (version)**: implemented. The entry says which option was taken and why, and the options not taken stay listed with why they were dropped. Details are in `CHANGELOG.md`.
- **Dropped**: decided against, with the reason.

Each open entry also has an **assessment**: what makes it hard, whether it could fail (and the fallback if so), and the expected version under the version scheme (0.0.0.1 fixes and small adjustments, 0.0.1 a new construct or rule, 0.1.0 a large change). These are estimates, made before the rules are written and proven.

**Priorities** (as of 0.11.2.1), by how poor the workaround is (each open entry has a **Workaround today** line):
1. **Polymorphism**: done in 0.12.0.
2. **Checking function definitions**: done in 0.11.3.
3. **Inductive predicates**: the workaround covers only properties that can be computed by a `bool` function.

The other open entries have workable substitutes, or are not visible to students.

Towards general-purpose use (see that entry), after these: anonymous functions, then types from properties (evaluation is done, 0.11.4).

An addition that is taken up follows the same process as the declared datatypes: write the rules in the notes, prove them sound in Lean (`correctness/`), implement them in the checker, add a failing test for every check (mutation-checked), and update the manual.

---

## Declared datatypes

**Status: Done (0.11.0).** See `CHANGELOG.md`.

Taken: `Types` sections in ML syntax (`'a tree = leaf | node of 'a tree * 'a * 'a tree ;`), type parameters used at concrete instances (`nat tree`), abstract types (`hash ;`), and structural induction (`by induction on tree`). Declarations are restricted to direct, uniform recursion, and need a constructor without recursive arguments.

Not taken (for now):
- **Nested and mutual datatypes** (`rose = node of nat * rose list`): they make the semantics and the induction rule harder. Listed below as a later addition.
- **GADTs** (constructors returning specific instances, e.g. `int expr`): induction needs quantification over types inside propositions and type refinement in the checker, beyond HOL-style provers. Inductive predicates (below) cover most uses in teaching.
- **Rejecting a variable and a type with the same name**: not needed, since types and terms never appear in the same place.

---

## Facts about constructors

**Status: Done (0.11.1).** See `CHANGELOG.md`.

Taken: option 2, two proof rules where the student writes the fact, named `by distinctness` and `by injectivity`. `by injectivity` concludes either one argument equation or all of them joined by `and`, in order. They work for declared types and for the built-in constructors (`zero`/`suc`, `[]`/`::`, `true`/`false`, pairs), only on full applications. Reasons: every fact used is visible in the proof, nothing is generated, so there are no names to learn or clash, and only two shapes are trusted, proven sound in Lean.

Not taken:
- **Option 1 (generated hypotheses)**: with several constructors, a student cannot tell what a generated name states, and own hypotheses with the same name shadow it.
- **Option 3 (generator)**: not needed yet; it can be added on top of the rules if writing the facts out proves tedious.
- **Option 4 (derive from function definitions)**: remains possible as an exercise once function definitions exist.
- **Option 5 (automation in `equality on`)**: equality would prove `Falsity` and hide the reasoning, against YUP's explicit propositional reasoning.
- **Option 6 (extend `by absurdity of`)**: overloads an existing rule, and injectivity would still need its own form.
- **Option 7 (show generated hypotheses)**: only needed with option 1.
- **Other names** (see below): `by distinctness` and `by injectivity` name the principle, like `by absurdity of` and `by induction on`.
- **Partial applications**: at a function type, two different constructors can be equal as functions (e.g. on an empty type), so the rules only apply at the type the constructors build.

The options as they were considered:

Every declared type has two facts that hold by construction, and that YUP cannot prove today:
- **distinctness**: different constructors give different values, e.g. `leaf = node l x r : tree => Falsity` (and `zero = suc n : nat => Falsity`, `true = false : bool => Falsity`);
- **injectivity**: a constructor's arguments are determined by its value, e.g. `node l x r = node l' x' r' : tree => x = x' : nat`.

Both hold in the Lean model already. The question is how students get them.

1. **Generated hypotheses with a naming scheme**, e.g. `[tree distinct]`, `[node injective]`, added to the context after the declaration.
   - Pro: quickest to use; closest to what Lean and Isabelle generate.
   - Con: the statement is hidden. With several constructors, a student cannot tell what `[tree distinct]` states (one big conjunction? one name per pair?) without learning the naming scheme. A student's own hypothesis with the same name silently shadows it (duplicate names are allowed today).
2. **Proof rules where the student writes the fact**: `we know [h] : leaf = node l x r : tree => Falsity because distinct constructors .`, and `because injective constructors` for injectivity. The checker only accepts the exact shapes.
   - Pro: every fact used is written in the proof, like `equality on`; no names to learn or clash; works for nat, list and bool too.
   - Con: the student writes the statement each time.
3. **A generator that writes the facts as checked theorems**: `yup.exe --constructor-facts file.proof` prints, for every declared type, `Theorem`s whose proofs use the rules of option 2, ready to paste into the file.
   - Pro: saves typing, and the facts are visible and named in the file. They are theorems, so they are checked on every run, and an edited or outdated one is rejected.
   - Con: needs option 2 as well; a command-line feature; the pasted text must be regenerated if the type changes.
   - Variant: write them to a separate file, or append them to the file (`--write`), rather than printing them. Editing the student's file risks overwriting their work.
4. **Derive them from function definitions and one primitive**: with function definitions (below), injectivity follows from selectors and congruence (`left (node l x r) = l`), and distinctness from a discriminator (`is_leaf`) plus one built-in fact, `true = false : bool => Falsity`.
   - Pro: the least trusted machinery; shows students why constructors are free.
   - Con: needs function definitions first; tedious per type, unless a library provides them.
5. **Automate them in `equality on`**: make the congruence closure use injectivity (from `node l x r = node l' x' r'` derive `x = x'`) and detect clashes (`leaf = node ...` proves anything).
   - Pro: no extra work for students; equality is already automated.
   - Con: a bigger change to the congruence closure and its soundness proof; proving `Falsity` by equality is a new kind of rule; the reasoning becomes less visible.
6. **Extend existing rules**: `by absurdity of [h]` also accepts a hypothesis `[h]` that equates different constructors, and injectivity is a `we know ... because [h]` variant.
   - Pro: no new keywords for distinctness; reads naturally ("leaf = node is absurd").
   - Con: overloads existing rules; injectivity still needs its own form.
7. **Show generated hypotheses on demand** (to fix the main con of option 1): a command-line option or error message that prints what a generated name states.
   - Pro: keeps option 1's convenience.
   - Con: the statement is still not in the proof file.

Options 2 and 3 can be combined (the rules, plus a generator for convenience), as can 2 and 4 (the rules now, derivations as exercises).

Example, for `shape = point | circle of nat | rect of nat * nat`. With option 1 (one hypothesis per pair), a type with n constructors gets n(n-1)/2 hypotheses, e.g. `[circle rect distinct] : forall r : nat . forall w : nat . forall h : nat . circle r = rect w h : shape => Falsity`, and the student must know the name, the order of the variables and which side of `=` each constructor is on. With option 2, the student writes the fact they use, in either order, and the checker checks its shape:

    we know [no] : circle r = rect w h : shape => Falsity because by distinctness .
    we know [radius] : circle r = circle s : shape => r = s : nat because by injectivity .

As rules: `c t1...tn = d u1...um : T => Falsity` for different constructors `c` and `d` of `T`, and `c t1...tn = c u1...un : T => ti = ui : τi`, with the terms well typed.

**Naming the rules of option 2.** These are justifications (they close a goal, like `by [H]` and `by absurdity of`), not proof structure (like `we know` and `assume`), so they follow the `by <principle>` pattern. The terms are standard: Isabelle generates `distinct` and `inject` lemmas for every datatype, Lean `noConfusion` and `inj`, Coq has the tactics `discriminate` and `injection`, and mathematically the constructors of a free datatype are injective and disjoint.
- **`by distinctness` / `by injectivity`** (suggested): name the principle; match `by absurdity of` and `by induction on`; read well as a whole proof (`Proof: by distinctness`); nouns students are unlikely to use as names, and only reserved as part of the phrase.
- **`distinct constructors` / `injective constructors`**: say what is distinct, but read as a description rather than a rule.
- **`because distinct` / `because injective`** as two-word keywords: short, and leave the words free, but say nothing about constructors and only work after `because`.
- **`distinct` / `injective` / `disjoint` / `inject`** alone: reserve words students do use as names (e.g. `distinct : nat list -> bool`, `injective : (nat -> nat) -> prop`), and have no subject.
- **`discrimination` / `injection`**: Coq's tactic names; YUP is not tactic-based, and "discrimination" has an unfortunate everyday meaning.

---

## Function definitions

**Status: Done (0.11.3)**, as checks on the equations already written in `Definitions`, with no new syntax.

Before, every entry in `Definitions` was an axiom, so a wrong or contradictory equation silently made the file inconsistent: `[f] : forall n : nat . f n = suc (f n) : nat` proves `Falsity` (with `[no number is its own successor]`), and so does `f zero = zero` next to `f zero = suc zero`. Proving `Falsity` is still fine where it is meant (from a hypothesis, or from a deliberate assumption); the checks only report definitions that are not guaranteed to have a solution.

Taken:
- **Definitions are recognised by their shape.** `Signatures` says which names are functions; an entry defines `f` when, after its `forall`s, it is `f p1 ... pn = r` with `n` the full number of arguments of `f` and patterns as arguments (variables of the `forall`s, and constructors applied to patterns). Other entries, such as `[DNE]`, conditional equations (`lt n x = true => insert n (x :: xs) = ...`) or properties (`forall n . f (g n) = n`), are assumptions and are not checked. A deliberate assumption is never warned about.
- **The checks** (notes, section 15), on all the entries for `f` together, wherever they are in the file and its libraries:
  1. each variable of the `forall`s occurs exactly once in the arguments;
  2. no two entries apply to the same arguments;
  3. one argument position gets smaller in every recursive call: every call of `f` has all its arguments, and at that position a smaller part of that argument's pattern (so `f` is never used without its arguments);
  4. no cycles: no functions defined in terms of each other (in any order in the file).
- **Missing cases** are a separate warning, with an example (`the equations for half do not cover (half (suc zero))`); they leave the function unknown there and cannot make a file inconsistent. Not reported for a function that an assumption mentions (0.12.0.3; before, that has conditional entries).
- **Warnings, not errors**: a failed check prints a warning ending "the equations for f are accepted unchecked", and the final line is unchanged, since every entry of `Definitions` may be an assumption. `--strict-definitions` rejects the file instead (missing cases stay warnings).
- **Lean** (`correctness/YUP/Definitions.lean`): `checked_consistent`, if every entry is a checked definition, `Falsity` cannot be proven. It covers higher-order definitions such as `map`. Files mixing checked definitions with assumptions are covered since 0.12.0.2 (`falsity_from_assumptions`, `conservative`); before, not covered were these (an assumption such as `forall g : nat -> nat . g zero = zero` can contradict a checked `f zero = suc zero`), and the step from the syntactic overlap test to non-overlap on values (tested, not proven).
- The conditions are sufficient, not necessary: `zeroes` in `strong_induction.proof` terminates but is warned about, since it recurses on half its argument.

Options not taken:
- **Making `Definitions` always checked, plus an `Assumptions:` section**: clearer intent, but every existing file with an assumption in `Definitions` would have to change; the shape already tells definitions and assumptions apart.
- **A `Functions:` section** with a signature and named equations: it is `Signatures` and `Definitions` merged, so it duplicates their structure.
- **ML-style matching** (`half : nat -> nat = | zero -> zero | ...`): the equations students cite would be generated rather than written, the same problem as generated `[tree distinct]` facts.
- **Equations with implicit variables**: YUP has no implicit variables elsewhere, and the argument order of `with (...)` would be hidden.
- **Errors instead of warnings**: every failed condition has cases that are fine as assumptions (`eq n n = true`, overlaps that agree, `zeroes`), so errors would reject correct files.
- **First-match order** (as in ML): each equation is a fact cited on its own, so one that only holds where earlier ones do not apply would be false as stated.

Still open, if needed later:
- **Mutual recursion** (`even`/`odd`) with a smaller argument across the cycle; today it is warned about.
- **Recursion that is not structural** (`zeroes`, merge sort, `gcd`), with a measure, after strong induction.
- **Several decreasing arguments in turn** (lexicographic, e.g. Ackermann).
- **Accepting overlaps whose results agree** (`f zero = zero` next to `forall n . f n = zero`).
- **Evaluation** (see that entry) now has what it needs: rewriting with checked definitions always stops.

---


## Built-in types on the same mechanism

**Status: Open.**

Declare `bool`, `nat`, `list` and pairs as datatypes (induction on pairs already is, since 0.12.1), keeping their syntax (`[]`, `x :: xs`, `(a , b)`, `suc`) as shorthand for their constructors. This removes the special induction rules and special cases from the checker and the Lean proof. Existing proofs and error messages must not change.

**Workaround today**: none needed; students see no difference.

Options:
- **Where they are declared**: a prelude file students can read, or built into the checker.
- **Pairs**: a declared type `('a , 'b) pair` with `(a , b)` as shorthand, or kept primitive.

Assessment:
- **Difficulties**: keeping the shorthand syntax and every error message unchanged; the Lean model represents numbers as `.n k` and lists as `.cons`, so either the model changes to constructor values (re-proving the lemmas that use them) or the two representations are proven to agree; numbers would otherwise be checked as long `suc` chains.
- **Could it fail?** Not in principle, but it is a large refactor of the checker and the Lean proof for little visible change. Fallback: unify the checker only, and keep the built-in rules in Lean as instances of the general one.
- **Size**: 0.0.1 if nothing visible changes; 0.1.0 if the prelude becomes a file students read.

---

## Polymorphic theorems

**Status: Done (0.12.0)**, with implicit `'a`, following OCaml. Taken:
- **Syntax**: `'a` in `Signatures`, `Definitions` and theorem statements means "for every type"; no explicit quantifier over types. `_a` was removed (see the next entry).
- **Meaning**: one value per type instance, as in HOL: `rev` at `nat list` and at `bool list` are different functions. One value for every type has no model (a constant `c : 'a` would be both a number and a boolean; Lean: `no_constant_of_every_type`).
- **Typing**: each use of a polymorphic name gets its own type, by unification (ML-style inference). A type nothing fixes (e.g. `[]` in `length [] = zero : nat`) stays a type, as in OCaml: a type parameter in a top-level entry, one unknown type inside a proof.
- **Proofs**: inside a proof, `'a` is rigid. Top-level entries (definitions, and theorems after QED) are instantiated at each use: from `with` arguments, from the goal for `by`, from written annotations, and for `equality on` / `evaluation on` from the instances of the same names in the goal and the other cited equations (one round, not repeated). Local hypotheses are never instantiated.
- **Equality and evaluation** work on instances: each use of a polymorphic name is tagged with its type, and two uses are the same term only at the same type. Evaluation applies a polymorphic definition at every instance.
- **Checked definitions** (0.11.3) of polymorphic functions: only entries at the function's own type (up to renaming type parameters); an equation at one instance is an assumption.
- **Lean**: `sound_inst` (substituting a type for a rigid type parameter in a derivation, with instances renamed, also when two instances merge).

Options not taken:
- **Explicit `forall 'a : type .`**: more to write and to teach; implicit `'a` reads as in ML and HOL, and the spelling already shows what is instantiable.
- **One value for every instance**: no model for ordinary signatures, see above.
- **An error for types nothing fixes**: OCaml leaves them as type variables; so does YUP.
- **Type annotations on terms** (`([] : nat list)`): not needed so far, since statements can fix types with quantifiers and equation types.
- **Requiring `we know ... with (...)` before any use of a polymorphic hypothesis**: the instance is worked out from the context instead.

Still open:
- ~~Consistency of checked polymorphic definitions in Lean~~: done in 0.12.0.2, in standard models rather than by renaming instances: see `correctness/README.md`.
- **Repeated instantiation** in `equality on` (instances found from instances): would not stop in general; one round is used.

---

## The unknown types `_a`

**Status: Done (0.12.0)**: `_a` removed, replaced by declared types and `'a`. Since `_a` adds nothing, it was removed with polymorphism; writing `_person` gives an error that says to declare `Types: person ;` or use `'a`. The samples were moved over.

`_a`, `_b`, ... were built-in types that nothing is known about, usable without a declaration. They were a cheap way to get proofs that work for any type before polymorphism. Since 0.12.0 they add no expressive power:
- **One fixed unknown type**: a declared abstract type, `Types: a ;`, is the same thing.
- **A proof for any type**: a theorem about `'a` is proven the same way (inside the proof `'a` is one fixed type, like `_a`), and can then be used at every type; a theorem about `_a` stayed about `_a`.

So `_a` was more syntax to learn for nothing new, and two spellings (`_a`, `'a`) that look alike and mean different things.

Elsewhere:
- **OCaml**: no undeclared unknown types. An unknown type is declared abstract (`type t`, or `type t` in a module signature); `'_weak1` appears in inferred types but cannot be written.
- **Isabelle/HOL**: `typedecl a` declares a type with no properties, the same as `Types: a ;`. Type variables `'a` are for polymorphism.
- **Coq**: `Parameter A : Type.`, or `Variable A : Type.` in a section, which becomes a parameter of everything in the section when it closes (polymorphism).
- **Lean**: `axiom α : Type` or `opaque` for a fixed unknown type; `variable {α : Type}`, which becomes an implicit parameter (polymorphism).
- **HOL4**: `new_type ("a", 0)`.

All of them either declare the type or use polymorphism; none has a special spelling for an undeclared unknown type.

Options not taken:
- **Keep `_a`**: nothing would break, but students learn two spellings that look alike and mean different things.
- **Deprecate first** (a warning, removal at 1.0): no reason to wait before 1.0; the error for `_person` tells old files what to write.

Still open: an abstract type with parameters, `'a handle ;` (OCaml's `type 'a handle`), is a parse error; only `hash ;` without parameters is accepted.

---

## Nested and mutual datatypes

**Status: Open.**

Allow the declared type inside another type in its own constructors, e.g. a rose tree `tree = leaf of nat | node of tree list * nat`, or a syntax tree with a list of children. Today this is rejected: the type can only appear as a whole argument. Workaround today: the first-child, next-sibling encoding `rtree = empty | node of nat * rtree * rtree`. Mutual datatypes (`tree` and `forest` defined in terms of each other) are also rejected, since a type must be declared before it is used.

The hard part is the induction hypothesis for `node ts n`: "the property holds for every tree in `ts`". YUP cannot say "every element of a list" today. Options:
1. **A hypothesis about list members**: `forall t : tree . t in ts => P t`. Needs a built-in membership relation for lists.
2. **Translate to mutual types**: treat `tree list` as a companion type `forest = nil | cons of tree * forest`, with two induction rules proven together. This is how Coq and Lean handle nested types internally, but it means adding mutual types too.
3. **A generated predicate**, e.g. `all P ts`, with its own rules.

Assessment:
- **Difficulties**:
  - **Lifting the hypothesis through other types**: through `tree list` it is "every element"; through `(tree * nat) list`, "every first component of every element"; through a declared `'a box`, whatever "inside a box" means, so it must be generated for declared types too.
  - **Positivity**: the rule "only as a whole argument" becomes a real check: `tree list`, `tree * nat` and `nat -> tree` are allowed, `tree -> bool` is not.
  - **The Lean model**: values of `tree` are the least set closed under its constructors, using only earlier types. With nesting, `tree` refers to itself through `list`, so the definition needs a proof that the list predicate is monotone (more trees give more lists of trees). Standard, but new work.
  - **Students**: a usable induction hypothesis. Coq's generated principle for nested types is notoriously too weak, so the theory being known does not make the student-facing rule easy.
- **Could it fail?** Unlikely: Isabelle, Coq and Lean all support nested types. Fallback: nesting through the built-in `list` and pairs only.
- **Size**: 0.1.0 (option 2 would make it "nested and mutual types").

---

## Inductive predicates

**Status: Open.**

Relations defined by rules, e.g. "sorted", "valid chain" or "well typed", with rule induction: the `prop` counterpart of declared datatypes. For example, `even` given by the rules `even zero` and `even n => even (suc (suc n))` holds exactly when the rules derive it, which gives:
- **rule induction**: to prove `even n => P n`, prove `P zero` and `P n => P (suc (suc n))` (structural induction over derivations, with the rules as constructors);
- **inversion**: `even (suc zero)` is false, since no rule concludes it (like distinctness).

Most useful for relations that are not naturally `bool` functions: `<=`, permutation, reachability, typing judgements, evaluation of a language that can loop, derivability (see YUP in YUP).

**Workaround today**: a `bool` function defined by equations, when the property can be computed by recursion (good); otherwise the rules as axioms on a declared predicate (consistent, but nothing negative can be proven and there is no induction), plus a hand-written induction axiom, which is trusted and easy to get wrong in a way that proves `Falsity`.

Assessment:
- **Difficulties**: syntax for rules (premises and conclusion); a positivity check (the relation may not appear negatively in its own premises); generating the rule induction principle and a way for students to write its cases; in Lean, the relation is the least fixed point of its rules, which is straightforward since propositions are impredicative.
- **Could it fail?** Unlikely: inductive predicates are standard in Isabelle (`inductive`), Coq and Lean. Fallback: no mutual predicates, and premises only of simple shapes.
- **Size**: 0.1.0.

---

## Libraries and imports

**Status: Done (0.11.2).** Taken:
- **Syntax**: an `Imports:` section with library names, `Imports: nat_arith ; lists ;`, which must come first in a file. This matches the other sections (`Types:`, `Signatures:`), and refers to libraries by name, as Lean, Isabelle, Agda and Haskell do. A name `lists` is the file `lists.proof`, looked for next to the importing file, then in `extra/library/`.
- **Meaning**: the imported files are checked and spliced in before the file, as if their contents came first. So checking with imports is checking one concatenated file, and the soundness proof covers it as it is; nothing new is trusted.
- **Each file at most once**, so a library imported by two others is not declared twice; a cycle is an error naming the chain of files.
- **Redeclaring a signature name is an error**, in a file or across libraries: names are global symbols, so two libraries each declaring `plus` would merge into one `plus` with both sets of equations, which can be inconsistent though each library is consistent alone. Shared functions go in a library that both import (see Namespaces).
- Positions in imported files name the file; parse errors in them are reported with the file's last token.

Not taken:
- **Paths in strings** (`Import "trees.proof"`, as HOL Light's `needs`): YUP has no strings, and names keep proof files the same on every system.
- **Folders in names** (`library.lists`, as Lean): `.` already ends proof steps and quantifiers; the library folder covers the main use.
- **Imports anywhere in a file**: dependencies at the top are visible at a glance, as in Lean and Isabelle.
- **Namespaces**, as OCaml's modules: see Namespaces.
- **A warning, or nothing, for a redeclared signature name with the same type**: redeclaring is never needed, so an error is simplest and safe.

As considered:

Every proof file stands alone today. Reusing declarations, functions and proven theorems across files (e.g. a library of facts about trees, or the prelude) needs a way to load another file. Name clashes then matter (see below).

Assessment:
- **Difficulties**: finding files (relative paths), import cycles, what an imported file provides (types, signatures, definitions and checked theorems), name clashes between files, and whether imported files are checked again each time.
- **Could it fail?** No: it is engineering, with no new rules (imported files are rechecked together with the importing file, so the result is one checked file). Fallback: one import at the top of a file, no cycles.
- **Size**: 0.0.1.

---

## Duplicate hypothesis names

**Status: Done (0.11.1.2).** Taken: a warning, only for top-level definitions and theorems, and only when the name is reused for a different proposition (reusing it for the same proposition is harmless, and some samples do). Nothing is rejected, so no existing file breaks. Not taken: rejecting (breaks files that were accepted); warning inside proofs (names like `[IH]` are normally reused in each case).

As considered:

A hypothesis with the same name as an earlier one silently replaces it: after `[A] : Truth ; [A] : Falsity ;`, `by [A]` refers to the second. This is not unsound (both are axioms), but it is confusing, and it matters for generated facts and libraries.

Options: reject a definition or theorem that reuses a name; or warn; or keep the current behaviour.

Assessment:
- **Difficulties**: deciding the scope. Inside proofs, reusing a name in different branches is normal (`[IH]` in each case), so the check is probably for top-level definitions and theorems only, or for names in scope at the same time. Rejecting would break existing files that reuse names.
- **Could it fail?** No.
- **Size**: 0.0.0.1 as a warning; 0.0.1 if it rejects files that were accepted before.

---

## Namespaces

**Status: Open.**

Names in `Signatures` are global symbols, and statements refer to them by name, so two libraries cannot both declare `plus`: imported together, they would be one `plus` with both sets of equations, which can be inconsistent though each library is consistent alone. With imports (0.11.2), redeclaring a signature name is an error; the fix is a shared library that both import.

OCaml avoids the clash with namespaces: each file is a module, `Lists.plus` and `Trees.plus` are different functions, `open Lists` allows writing `plus` (a later `open` hides an earlier one), and redefining a value makes a new one that hides the old, without changing what earlier code meant.

**Workaround today**: prefix names (`lists_plus`), and put functions used by several libraries in a shared library.

Assessment:
- **Difficulties**: qualified names (`lists.plus`, which gives `.` yet another meaning, or another separator); a rule for which unqualified name wins (`open`); and the checker and the Lean model keeping symbols apart internally rather than by name, so a hidden name never changes what earlier statements mean.
- **Could it fail?** No: modules are well understood. The work is in the design and in keeping proofs readable.
- **Size**: 0.1.0.

---

## Highlighting structure and justifications differently

**Status: Done (0.11.1).** Justifications use a second colour in Emacs (`font-lock-preprocessor-face`), Vim (`PreProc`) and Notepad++ (keyword group 3, freed by moving `Statement`, `Proof` and `QED` into group 1). In Notepad++, `by` in `by induction on` may take the justification colour, since its keyword groups cannot be ordered; the README already warns that the Notepad++ mode is less accurate.

As proposed:

The highlighters (Emacs, Vim, Notepad++) colour all proof keywords alike. Two colours would show the shape of a proof: structure builds it, and each branch ends in a justification (or in `TODO`).
- **Justifications** (close a goal): `tt`, `by [H]`, `by absurdity of`, `equality on`, and later `by distinctness` and `by injectivity`.
- **Structure** (build the proof): `assume`, `we know`, `because`, `we get`, `instantiating`, `is`, `since`, `then either`, `case`, `choose`, `on the left`, `on the right`, `therefore`, and `by induction on` (it opens cases, though it starts with `by`).
- `with` stays structure: it closes a goal in `[H] with (x)` but introduces a variable in `we know [P x] with x because [E]`, and a highlighter cannot tell them apart. `TODO` keeps its warning colour.

Use each editor's standard faces so the colours follow the user's theme: in Emacs a face not already used (e.g. preprocessor), in Vim `PreProc` or `Special` (`Statement` looks like `Keyword` in many themes), in Notepad++ a new keyword group. In Vim, `by induction on` must be matched before `by` alone.

---

## Whitespace in multi-word keywords

**Status: Done (0.11.1.2).** Taken: any spaces, tabs or line breaks between the words, with line numbers kept right when a keyword spans lines. The Emacs and Vim modes match any spaces or tabs on one line (they highlight line by line); Notepad++ already matched any whitespace.

As considered:

Multi-word keywords (`we know`, `equality on`, `by absurdity of`, ...) are matched by the lexer with exactly one space between the words, so with two spaces or a line break between them (`equality  on`), the words are read as names and the proof fails to parse. They could allow any whitespace.

Assessment:
- **Difficulties**: only the lexer patterns, plus line numbers in error messages when a keyword spans lines. Comments between the words would still not be allowed.
- **Could it fail?** No.
- **Size**: 0.0.0.1.

---

## Function extensionality

**Status: Dropped.** The library `extensionality` is enough: `[ext]` is stated once for all function types, and Lean proves it true in every standard model (`ext_true`). A built-in rule would prove nothing more, and extensionality would no longer be a choice of the student. To reconsider with anonymous functions.

A rule `by extensionality` proving `(forall x : a . f x = g x : c) => f = g : a -> c`: functions that agree on every argument are equal. YUP has no way to prove two functions equal today, except from axioms.

Extensionality is standard: in set theory a function is its set of input/output pairs; HOL is extensional by design; Lean 4 proves it (`funext`, from quotients); Coq/Rocq and Agda cannot prove it but commonly assume it as an axiom, known to be consistent with them. So the question is not whether it is reasonable, but narrowing YUP's models so that the Lean proof covers it.

**Compared with DNE**: both are assumptions in YUP today (written in `Definitions`, or imported from a library: see below), and both hold in YUP's intended meaning. But only DNE is non-constructive: it is the classical principle, which YUP's intuitionistic rules leave as a choice for the student. Extensionality is about what equality of functions means (behaviour rather than definition), and constructive mathematics generally accepts it. So DNE should stay a choice, while extensionality could become a built-in rule once the model allows it.

**Today**: assume it per function type, e.g. `[ext] : forall f : nat -> nat . forall g : nat -> nat . (forall x : nat . f x = g x : nat) => f = g : nat -> nat`, which is consistent (it holds in the standard model) but trusted, like every definition. Since 0.12.0 it is stated once for all function types, as `[ext]` in the `extensionality` library.

Assessment:
- **Update (0.12.0.2)**: the models of the new Lean proof are standard, so a function type has every function and functions that agree on every argument are equal (`std_ext`, `ext_true`). The change to the model described below is done, so what is left is the rule itself: notes, soundness of one more rule, syntax and checker.
- **Difficulties**, as written before that:
  - **It is false in the current model**, which is more general than needed. In the Lean model a function value is any value `v`, applied with the model's `app v x`, and two different values can give the same results on every argument. So the rule cannot simply be added: the model must change.
  - **Requiring models to be extensional does not work as is**, because values are not typed: the same value can be a function of type `nat -> nat` and of `bool -> nat`, so two values could agree on every `nat` but differ on `bool`s, and "agree on the domain, so equal" would force them equal.
  - **What works**: equality that depends on the type, `f = g : a -> c` meaning "they agree on every argument of type `a`", defined type by type (a logical relation); or values with types (a domain per type). Either way, every result about equality is redone: the soundness of the congruence closure (which assumed plain equality of values), the typing and substitution lemmas, and distinctness and injectivity (already restricted to full applications, which becomes essential: two different constructors can be equal as functions).
  - **Usefulness**: without anonymous functions it only relates named functions (`f = g` for declared `f` and `g`). Its real use is with them, e.g. `map (fun x -> x) = id`.
- **Could it fail?** Not in theory: extensional models are standard (HOL's standard model interprets function types as actual functions). The risk is the size of the change to the Lean model.
- **Size**: 0.0.1 as a rule (before 0.12.0.2, the change to the model made it 0.1.0 in effort).

---

## Anonymous functions

**Status: Open.**

Terms of the form `fun x -> t`, with the rule `(fun x -> t) u = [x ↦ u] t`. Today every function must be declared in `Signatures` and described by equations, e.g. strong induction must be used with a named function `q` (see `strong_induction.proof`).

**Workaround today**: declare a named function with one defining equation (`[q] : forall n : nat . q n = ... : bool`). This is always consistent, just clumsy.

Assessment:
- **Difficulties**: terms have no binders today, so substitution, α-equivalence and freshness for terms are new (they exist for propositions); `equality on` would need β-reduction and congruence under `fun`, so the congruence closure changes; type inference for `fun x -> t` needs the type of `x` (an annotation, `fun x : nat -> t`, or inference); the Lean model needs function values built from terms.
- **Could it fail?** Not in theory (HOL and every functional language have them). The congruence closure with binders is the hardest part; a fallback is β-reduction only, with no reasoning under `fun`.
- **Size**: 0.1.0.

---

## YUP in YUP

**Status: Open.** A long-term idea, not a plan.

Proving the notes in YUP: YUP's own syntax as declared types, the truth of its propositions, its derivations, and the theorem that every derivation proves something true. The Lean formalisation (`correctness/`) does this in Lean.

What it needs, beyond YUP today:
- **Syntax**: possible today, as declared types (`form = top | bot | conj of form * form | ...`, de Bruijn indices as `nat`, contexts as lists).
- **Evaluation of terms**: environments (`scons`, `ins`) and index arithmetic. With function definitions, checked; today only as trusted axioms. Building environments needs anonymous functions.
- **Truth of propositions**: the truth of `forall x . A` is itself a `forall`, so it cannot be a function returning `bool`. It would be a predicate given by axioms ("`holds (all a)` if and only if `forall x . holds a`"), or an inductive predicate.
- **Derivations and induction over them**: inductive predicates, or derivation trees as a declared type with a function checking each step.
- **Function extensionality**: the Lean proof uses it (e.g. two environments that agree everywhere are equal).
- **Probably polymorphism**, for lists of different element types, and **nested types**, if derivations contain lists of subderivations.
- **Size of the proof**: the Lean proof relies on automation (`simp`, `omega`); YUP proofs are explicit, so it would be many times longer.

Limits:
- **Gödel's second incompleteness theorem**: a consistent system strong enough for arithmetic cannot prove its own consistency. YUP could prove its rules sound for a model it describes, but concluding "YUP cannot prove `Falsity`" needs more than YUP: e.g. axioms for the truth of its own propositions, which make it stronger. Lean proves YUP sound because Lean is the stronger system.
- **No added trust**: if YUP were unsound, a proof of its soundness checked by YUP would show nothing. The Lean proof is the meaningful one, since a different, more trusted system checks it.

Feasible now, as a sample: soundness of the **propositional fragment**, with formulas as a declared type, truth as `bool` functions (`andb`, `orb`, `impb`; `bool` avoids the problem with quantifiers), derivation trees as a declared type, and induction over them. Its equations would be trusted axioms until function definitions exist.

---

## Libraries of assumptions

**Status: Done (0.11.2.1).**

Common assumptions as libraries in `extra/library/`, imported when wanted, instead of copied into each file:
- `classical`: `[DNE]` for every proposition, and excluded middle proven from it. Importing it is the visible choice to reason classically; leaving it out keeps a proof intuitionistic.
- `extensionality`: extensionality for a few common function types (`nat -> nat`, `nat -> bool`, `bool -> bool`, `bool -> nat`), since without polymorphism it could not be stated once for all types. Since 0.12.0, one polymorphic `[ext]`.

Both are trusted, not checked, and their headers say so.

---

## General-purpose use

**Status: Open.** A summary, not a plan; the items below have their own entries.

YUP is already close to higher-order logic: quantifiers over values, functions and propositions, declared datatypes with induction, equality with congruence closure, and constructor facts. That is enough for results that look advanced, e.g. Cantor's theorem (no `f : nat -> (nat -> bool)` hits every function; the diagonal is a declared `d : (nat -> nat -> bool) -> nat -> bool` with the one-equation definition `[d] : forall f . forall n . d f n = not (f n n)`), strong induction, correctness of small algorithms, and soundness of propositional logic.

What stands in the way of larger proofs:
1. **What can be said**: polymorphism, checked function definitions, inductive predicates and anonymous functions (their own entries above); types defined from a property, and quotients (so no integers, rationals or reals); choice or definite description (defining something by a property rather than by equations); recursion that is not structural (`gcd`, merge sort; see Function definitions).
2. **Effort**, the larger obstacle: every step is explicit, so complex proofs become long. YUP's own Lean proof relies on `simp` and `omega`; in YUP it would be many times longer. Helped by evaluation, rewriting inside predicates, arithmetic, and libraries.
3. **Scale**: imports are checked again on every run; namespaces are needed once there are many libraries; the checker's speed on large files is untested.

**The tension with teaching**: YUP's purpose is that every step is visible. So anything automatic should be opted into, and limited to what students already understand: applying definitions (evaluation) and deciding arithmetic fit; a general simplifier would hide too much.

Suggested order, after the priorities at the top: evaluation, then anonymous functions, then types from properties; integers, rationals and reals then become libraries.

---

## Evaluation

**Status: Done (0.11.4).** Taken:
- **Syntax**: `by evaluation` and `evaluation on ([H] ; ...)`, simple proofs like `equality on`; `evaluation` alone is not reserved.
- **What it applies**: only checked definitions (0.11.3), left to right, innermost first, so evaluation stops (argued for well-typed terms, not proven in Lean) and its result is unique; equations accepted unchecked (e.g. `zeroes`) are never used.
- **Hypotheses**: `evaluation on` evaluates both sides of the cited equations, then uses them as `equality on` does. They are not used to replace variables first (from `n = suc zero`, `half n` is not evaluated); students prove the instance by evaluation and combine with `equality on`.
- **Partial evaluation** needs nothing extra: `t = u` holds by evaluation when `u` is `t` after some steps, since both evaluate to the same term.
- **A fixed limit** of 100000 steps per term, with an error, for terms that would take too long (e.g. `pow2` of 18), and of 100000 symbols for the result (0.12.0.4), and as the backstop for termination. Not needed for soundness.
- **Lean**: rule `byEval`; sound since each step is an instance of a hypothesis, so using only checked definitions is only for termination. Since 0.12.0.3 it is stated with the checked definitions, as in the notes (`EvStep`, `Nf`).

Options not taken:
- **Replacing variables using hypotheses first** (`n = suc zero` then evaluating `half n`): possible later, with an occurs check and one pass in order so it cannot loop.
- **Repeating evaluation and congruence closure until nothing changes**: most powerful, hardest to explain and to bound.
- **Unchecked equations with a step limit**: would loop on `zeroes`-like equations until the limit.
- **A step count** (`by 5 evaluation steps`): partial evaluation already works without one.
- **Printing the chain of equations used**: possible later, if students need to see the steps.

---

## Arithmetic

**Status: Open.**

Numerals (`3` for `suc (suc (suc zero))`), and a decision procedure for linear arithmetic on `nat` (equalities and inequalities with `+` and multiplication by constants, like Lean's `omega`), e.g. `by arithmetic`.

**Workaround today**: `suc` chains, and `plus`, `times` and `lt` from libraries, with every step by hand (`nat_arith`, `nat_order`).

Options:
- **Numerals only** (shorthand for `suc` chains, printed back as numbers): small, and a large gain in readability.
- **A decision procedure**: needs `plus` and `lt` built in (or fixed library names); either trusted code, a procedure proven correct in Lean, or a certificate the checker verifies.

Assessment:
- **Difficulties**: numerals are simple, but large ones must not become long `suc` chains internally; a decision procedure is a lot of trusted code unless it is proven or produces checkable certificates, and it hides steps, against YUP's purpose (see General-purpose use).
- **Could it fail?** Numerals, no. The decision procedure could be too large to prove in Lean; fallback: certificates, or leaving it out.
- **Size**: numerals 0.0.1; a decision procedure 0.1.0.

---

## Types from properties, and quotients

**Status: Open.**

Defining a new type as the values of an existing type with a property, e.g. `even_nat = { n : nat | even n }` (HOL's `typedef`), and as an existing type up to an equivalence, e.g. integers as pairs of `nat` with `(a , b)` equivalent to `(c , d)` when `a + d = c + b`, and rationals similarly. This is how HOL and Lean build integers, rationals and reals.

**Workaround today**: none that keeps the type: work in the larger type and carry the property as a hypothesis everywhere.

Assessment:
- **Difficulties**:
  - **Types from properties**: the property must be shown to hold for some value (HOL requires a proof that the type is not empty), and the new type comes with functions to and from the old one and their equations. In the Lean model the values of a type are given by a predicate, so the new type's values are the old type's values with the property: a natural fit.
  - **Quotients**: functions on the new type must respect the equivalence, which needs a proof per function; in the model, values must be classes or chosen representatives, and equality on the type becomes the equivalence, which is harder with untyped values (the same issue as extensionality).
- **Could it fail?** Types from properties, unlikely. Quotients are harder in the current model; fallback: types from properties only, with integers defined by a datatype instead (`pos of nat | negsuc of nat`), as Lean does.
- **Size**: 0.1.0.

---

## Choice and definite description

**Status: Open.**

A term for "the `x` such that `P x`" (definite description, when there is exactly one) or "some `x` such that `P x`" (Hilbert's choice, when there is at least one), to define things by a property rather than by equations, e.g. the inverse of a bijection, or the limit of a sequence.

**Workaround today**: declare the function and assume its property, e.g. `[inv] : forall y : nat . f (inv y) = y : nat`, which is trusted.

Assessment:
- **Difficulties**: terms that bind a variable inside a proposition (as anonymous functions do for terms), so it needs the same binder machinery; choice with extensionality implies excluded middle (Diaconescu's theorem), so choice belongs with `classical`, while definite description does not.
- **Could it fail?** No: both are standard in HOL. The work is in the binders and the model (the model chooses a value, so every type must have one: `data_inhabited` in `Counterexamples.lean` shows this for declared types).
- **Size**: 0.1.0, after anonymous functions.

---

## Caching libraries and checker speed

**Status: Open.**

Imports are spliced in and checked again on every run. Checked libraries could be cached (keyed by the contents of the file and of the checker version), so only the student's file is checked. Speed (0.12.0.4): 80 polymorphic functions with two equations each take 0.1 seconds; large proofs have not been measured.

**Workaround today**: none needed while libraries are small.

Assessment:
- **Difficulties**: the cache must be invalidated whenever a library, one of its imports, or the checker changes; a stale cache would accept a library that no longer checks, so the key must cover all of them. Measuring the speed of proofs needs a large generated file.
- **Could it fail?** No.
- **Size**: 0.0.1 for the cache.

---

## Growing the standard library

**Status: Open.** Ongoing work rather than a feature.

The standard library (`extra/library/`, 0.11.2) is small: `nat_arith` (`plus`), `nat_order` (`lt`, strong induction), `lists` (`append` and `length` on `nat list`), and the assumption libraries `classical` and `extensionality`, 13 theorems in all. Larger proofs need much more, e.g. multiplication, associativity, divisibility and primes, `reverse`, `map`, membership and sorting.

**Order**: after polymorphism (done in 0.12.0; `lists` is now polymorphic). Checked function definitions (0.11.3) already cover the libraries' definitions.

Assessment:
- **Difficulties**: none new; it is proof writing. Without namespaces, names must be chosen so that libraries do not clash (a redeclared signature or type is an error).
- **Could it fail?** No.
- **Size**: 0.0.0.1 per addition.

---

## Other possible additions

- **Strong or well-founded induction.** Strong (complete) induction on `nat` proves `P n` assuming `P m` for every `m < n`, not only for `n`'s predecessor. It is needed for functions that do not go down one step at a time: halving (`bits n = bits (n / 2) + 1`, merge sort), Euclid's `gcd`. YUP has no `<` (or arithmetic) on `nat`, so it cannot be stated today.
  - **It need not be a new rule.** Once `<` exists, strong induction can be proven from ordinary induction (prove "for every `m < n`, `P m`" by induction on `n`), so it can be a theorem in a library rather than a trusted rule. `<` can be a function `lt` (with function definitions) or an inductive predicate (`m < suc m`, and `m < n => m < suc n`).
  - **Other types have no built-in `<` either, and do not need one.** Two usual orders, both derivable:
    1. **A measure**: compare by a number, e.g. `size : tree -> nat`, with `t` smaller than `u` when `size t < size u`. Induction on the measure follows from strong induction on `nat`, so only `<` on `nat` and a measure function per type are needed. This is how merge sort's termination is usually argued.
    2. **The subtree order**: `t` is smaller than `u` when it is a proper subtree (a child, a child's child, ...). It can be an inductive predicate, or generated for each declared type like its induction rule; "induction on all subtrees" follows from ordinary structural induction.
  - Order: `<` on `nat` first, then measure functions as needed (function definitions make them easy), then strong and measure induction as library theorems; the subtree order is optional.
  - Done as a sample, without new features: `strong_induction.proof` defines `lt` by its equations, proves strong induction from ordinary induction, and uses it on a function that halves. The property must be a `bool` function (`p n = true`), since YUP cannot rewrite inside a predicate `{p m}`.
  - Could it fail? No: the theory is standard. Size: 0.0.1 if added as rules; nothing if provided as library theorems.
- **A Lean counterexample for recursion under `->`** (`bad = mk of (bad -> bool)`). Today the restriction is only needed to define the model; it is not shown to derive `Falsity`. With `by injectivity` (0.11.1), a Cantor-style argument might now go through, but it also needs a function on `bad` defined by cases, which YUP cannot define without function definitions. Could it fail? Yes: it may not be derivable with YUP's rules, in which case the README should keep saying so. Size: none (it changes no behaviour), or 0.0.0.1 with the README.
- **Rewriting inside predicates.** From `[h] : {q xs}` and `[e] : append xs [] = xs`, `{q (append xs [])}` cannot be proven: `equality on` only proves equalities.
  - **Workaround today**: `bool` functions, `q xs = true : bool` (as in `strong_induction.proof`), or one assumption for all predicates: `[subst] : forall p : 'a -> prop . forall x : 'a . forall y : 'a . x = y : 'a => {p x} => {p y}`, used as `[subst] with (q ; xs ; append xs [] ; [e'] ; [h])` with `[e'] : xs = append xs []`.
  - **Proposed**: `equality on ([h] ; [e])` also proves `{u}` when `[h] : {t}` is cited and the cited equations entail `t = u`. No new syntax, and the same congruence closure.
  - **Assessment**: could hardly fail: `{t}` is true exactly when the value of `t` is, so equal terms give equally true propositions. The rule goes to section 8.2 of the notes and to Lean first. Not for propositions with quantifiers: only `{t}`. Size: 0.0.1.
- **Library names with subfolders.** A library name is a single word (`Imports: lists ;`), so libraries cannot be grouped in folders (`Imports: trees/binary ;` is a parse error). Allowing a path, relative to the importing file or to `extra/library/`, would let the standard library be organised as it grows. Related: a library next to the importing file hides a standard library of the same name, which may surprise; a note in the manual, or a warning when it happens. Workaround today: one folder, and distinct names. Size: 0.0.0.1.
- **A library folder option.** Libraries are found next to the importing file or in `extra/library/` next to the executable. A command-line option (or environment variable) for another folder would let students keep their own libraries elsewhere. Workaround today: copy the library files next to the proof, or run `yup.exe` from the repository. Size: 0.0.0.1.
- **Cantor's theorem as a sample.** No `f : nat -> (nat -> bool)` hits every function, using a declared diagonal `d` with the one-equation definition `forall f . forall n . d f n = not (f n n)`. Possible today; it would show that YUP can already prove results that look advanced. Size: 0.0.0.1.
