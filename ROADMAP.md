# Potential additions

Ideas for YUP, with the options considered for each. Nothing here is decided until its status says so.

**How this file is kept.** Entries are not deleted. Each has a status:

- **Open**: not decided; the options are listed with their pros and cons.
- **Done (version)**: implemented. The entry says which option was taken and why, and the options not taken stay listed with why they were dropped. Details are in `CHANGELOG.md`.
- **Dropped**: decided against, with the reason.

Each open entry also has an **assessment**: what makes it hard, whether it could fail (and the fallback if so), and the expected version under the version scheme (0.0.0.1 fixes and small adjustments, 0.0.1 a new construct or rule, 0.1.0 a large change). These are estimates, made before the rules are written and proven.

**Priorities** (as of 0.11.2.1), by how poor the workaround is (each open entry has a **Workaround today** line):
1. **Polymorphism** (0.12.0, implicit `'a`): the only workaround is duplicating libraries per type, and generic theorems cannot be reused.
2. **Checking function definitions**: the workaround is trusting hand-written equations, where a mistake silently makes a file inconsistent. Smaller than polymorphism (no new syntax), and mostly independent of it.
3. **Inductive predicates**: the workaround covers only properties that can be computed by a `bool` function.

The other open entries have workable substitutes, or are not visible to students.

Towards general-purpose use (see that entry), after these: evaluation, then anonymous functions, then types from properties.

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

**Status: Open. Direction agreed:** check the function definitions already written in `Definitions`, with no new syntax.

Today every entry in `Definitions` is an axiom, so a wrong or contradictory equation silently makes the file inconsistent. For example, `[f] : forall n : nat . f n = suc (f n) : nat` lets you prove `Falsity` (with `[no number is its own successor]`), and so does `f zero = zero` next to `f zero = suc zero`.

**Workaround today**: write the equations as axioms, and trust them.

**Chosen direction**: `Definitions` keeps holding both definitions and assumptions, and the checker checks only the entries that are function definitions. `Signatures` already declares which names are functions (`half : nat -> nat`), so the checker knows which equations are about a function; the shape of the entry then says whether it defines that function or states a property of it. No keyword is needed:
- **A defining equation** is, after its `forall`s, an equation `f p1 ... pn = t : τ` where `f` is declared in `Signatures` (not a constructor) and each `pi` is a pattern: a constructor applied to patterns, or a variable bound by the `forall`s. Examples: `[lt suc suc]`, `[half suc suc]`, `[zeroes suc]`. The exact conditions are below.
- **A declared name with no arguments**, e.g. `two : nat` with `[two] : two = suc (suc zero) : nat`, is a definition with no patterns.
- **An equation about a declared function that is not of this shape** states a property, not a definition, e.g. `forall n : nat . f (g n) = n : nat` (the argument `g n` is not a pattern). It is an assumption.
- **Anything else is an assumption** and is accepted as now, unchecked: `[DNE]`, extensionality, `forall x . forall y . hash x = hash y : nat => x = y : nat`, and functions with no equations (e.g. `hash`).
- **The equations for one function are checked together** (conditions 1 to 4 below).
- **Exhaustiveness is checked too, but separately**: missing cases leave the function unspecified there, which cannot cause a contradiction, so they do not make a definition fail. They are still worth reporting, as OCaml does, with an example of an argument no equation covers, e.g. "the equations for `half` do not cover `suc zero`". A function with a missing case cannot be reasoned about there, which a student would otherwise find out only when a proof gets stuck. The check is the standard one for ML patterns (decidable for constructor patterns; arguments of types without constructors, such as abstract types, `'a`, functions and `prop`, can only be covered by a variable). It is not part of the consistency theorem; with it, a checked definition also determines the function completely, which the notes can state as a remark (an optional second theorem in Lean).
- **A failed check gives a warning**, not an error, e.g. "the equations for `zeroes` are not a structural definition: `zeroes (half (suc n))` is not on a smaller argument, so they are treated as an assumption". Existing files keep checking; the warning says what is trusted. `zeroes` in `strong_induction.proof` gets this warning, which is accurate: it terminates, but not structurally.

**What a checked definition is.** This is what the notes must define and the Lean proof must justify. Take a function declared as `f : τ1 -> ... -> τn -> τ` (n = 0 for a constant such as `two`). An entry defines `f` when, after its `forall`s, its left side is `f` applied to n patterns (constructors and variables). The entries defining `f` form a checked definition when:
1. **Typing**: each pattern has the type of its argument, the right side has type `τ`, and each `forall` variable occurs exactly once in the patterns. In particular, every variable on the right comes from the patterns: `forall m : nat . two = m : nat` says `two` equals every number, which is contradictory.
2. **No overlap**: no arguments match the patterns of two different entries, so each argument has at most one result.
3. **Smaller arguments**: there is one argument position k, of a datatype, such that every occurrence of `f` on a right side is applied to at least k arguments, and its k-th argument is a variable strictly inside the k-th pattern of that entry (not the pattern itself). So `f` is never used unapplied, e.g. passed to `map`, where the check could not follow it.
4. **Order**: the right sides use only `f`, constructors, variables, and functions whose definitions come earlier in the file (or that have no defining entries). Without this, two definitions that each pass alone can contradict each other: `f n = g n` and `g n = suc (f n)` give `f n = suc (f n)`. Mutual recursion would need its own check (a smaller argument across the whole cycle).

**The theorem behind it**: if every entry of `Definitions` is part of a checked definition, then the definitions can all be true, so by `consistent` the file cannot prove `Falsity`. Proof idea: build a model in which each function is a value whose application is defined by recursion on the k-th argument (well founded by 3), in the order of 4, with arbitrary results where no pattern matches; 1 and 2 make each entry true.

**What it does not guarantee**: assumptions can still contradict a checked definition, and the check cannot catch it. For example, the assumption `forall g : nat -> nat . g zero = zero : nat` contradicts the checked definition `f zero = suc zero : nat` (take `g` to be `f`). So with assumptions present, the guarantee is that the definitions do not cause a contradiction on their own; that the assumptions agree with them is trusted, as in Isabelle, where an axiom can contradict a definition too.

Proofs cite the equations exactly as now (`[half suc suc] with (n)`), since nothing about them changes. What the student trusts moves from "these equations are consistent" to "this is the function I meant". The guarantee covers the equations alone: an assumption elsewhere that also constrains `f` is trusted like any assumption.

Options considered:
1. **Detect definitions by shape inside `Definitions`, warn on failure** (chosen): no new syntax, and the existing section name becomes accurate for the entries that pass. An entry that is not shaped like a definition is not a definition, so it is not checked.
2. **Make `Definitions` always checked, plus a new `Assumptions:` section** for trusted entries: clearer intent, and a failed check can be an error, but every existing file with an assumption in `Definitions` (the `classical` and `extensionality` libraries, `zeroes`, course material) must move entries. Not taken: the shape already tells definitions and assumptions apart.
3. **A new `Functions:` section**, a signature followed by its named equations:

        Functions:
            half : nat -> nat ;
            [half zero]    : half zero = zero : nat ;
            [half suc suc] : forall n : nat . half (suc (suc n)) = suc (half n) : nat ;

   Not taken: it is `Signatures` and `Definitions` merged, so it duplicates their structure. Its only addition, stating the intent to be checked, is given by the shape.
4. **ML-style matching**, `half : nat -> nat = | zero -> zero | suc (suc n) -> suc (half n) ;`: familiar and shows coverage clearly, but the equations students cite would be generated rather than written (the same problem as generated `[tree distinct]` facts), and it needs tuples of patterns for several arguments. Not taken.
5. **Equations with implicit variables**, `[half suc suc] : half (suc (suc n)) = suc (half n) ;`: shorter and close to textbooks, but YUP has no implicit variables elsewhere, and the order of arguments in `with (...)` would be hidden. Not taken.

Still open:
- **Patterns**: one constructor deep only (`node l x r`), or nested (`suc (suc n)`, as `half` needs), which needs a slightly more complex overlap and smaller-argument check. Nested is preferred, since `half` and `lt` use it.
- **Recursion**: which arguments may decrease (any argument, as long as each call has one that does, or the same argument in every call); mutual recursion between functions.
- **Competing equations**: overlapping equations make the group fail the check, so they are reported and treated as assumptions. Open: whether overlaps whose results agree (`f zero = zero` next to `forall n : nat . f n = zero : nat`) are accepted, as Isabelle's `function` does after a compatibility proof (YUP could compare the results syntactically); and whether overlap should be an error rather than a warning, since it is almost always a mistake. First-match order (as in ML, Lean and Isabelle's `fun`) is not possible: each equation is a fact cited on its own, so an equation that only holds where earlier ones do not apply would be false as stated.
- **Equations in several files**: a function declared in a library and given more equations in the importing file. The group is checked as a whole either way; open whether to allow it (non-overlapping additions are consistent) or require all equations of a function to come from the file that declares it.
- **Termination beyond structural**: a measure (for `zeroes`, merge sort, `gcd`), probably later, with strong induction.
- **Later, optionally**: turning the warning into an error when asked for.

What it needs:
- **Checker**: group the entries of `Definitions` by the function they define (using `Signatures`), then the shape, overlap and smaller-argument checks, and the warning messages. A few hundred lines, all outside the proof rules: no rule changes, so everything derivable today stays derivable and nothing new becomes derivable.
- **Notes**: no new proof rule, but a new section with the definition of a checked definition (conditions 1 to 4) and the theorem above, extending the existing statement that a file whose definitions can all be true cannot prove `Falsity`.
- **Lean**: the soundness theorem does not change. The new theorem is the one above, proven by building the model; `consistent` in `Soundness.lean` then gives that `Falsity` cannot be proven. In the model, application is any function the model chooses, so each function can be a fresh value whose application is defined by recursion. As the example above shows, this cannot be done on top of an arbitrary model of the assumptions, which is why the theorem is about files whose definitions are all checked.

Assessment:
- **Difficulties**: recognising the shape (straightforward); the overlap check for nested patterns (a standard pattern-matching check); the smaller-argument check (calls only on variables strictly inside a constructor pattern); in Lean, showing the checked equations have a model, by defining the function by recursion on the values of the datatype (they are built from smaller values, so this is well founded) and showing missing cases can be filled arbitrarily. Polymorphic functions need polymorphism first.
- **Could it fail?** Unlikely: structural recursion over free datatypes is standard (Isabelle's `primrec`, Coq's `Fixpoint`). Fallback: one-level patterns and one decreasing argument.
- **Size**: 0.0.1, since it only adds warnings and no syntax.

---

## Built-in types on the same mechanism

**Status: Open.**

Declare `bool`, `nat`, `list` and pairs as datatypes, keeping their syntax (`[]`, `x :: xs`, `(a , b)`, `suc`) as shorthand for their constructors. This removes the special induction rules and special cases from the checker and the Lean proof. Existing proofs and error messages must not change.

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

**Status: Open. Direction agreed:** implicit `'a`. Planned next, as 0.12.0.

Allow type parameters in signatures and statements, so one theorem about `'a tree` can be used at `nat tree` and `bool tree`, e.g. `mirror : 'a tree -> 'a tree`. This is the fixed-or-instantiable question of `we get`, for types: `'a` is instantiable and `_a` is fixed, so the two are spelled differently.

**Workaround today**: copy definitions and theorems for each type under different names (`append_nat`, `append_bool`), or prove them about a fixed type `_a`, which cannot then be used at `nat`. This is the poorest workaround on this list: libraries are duplicated, and generic theorems cannot be reused.

Options:
- **Implicit** quantification over `'a`, as in HOL and Isabelle: reads naturally, and the spelling already shows what is instantiable. **Chosen.**
- **Explicit** `forall 'a : type .`, to match `forall P : prop`: easier to explain, and consistent with the fix for `we get`. Kept as the fallback if implicit instantiation proves hard to make sound.

Assessment:
- **Difficulties**, as it touches nearly everything:
  1. **Typing terms**: with polymorphic functions (`mirror : 'a tree -> 'a tree`), the checker must work out `'a` in `mirror t`: type inference with unification (a small version of OCaml's), or type annotations everywhere.
  2. **Proving for all `'a`**: the proof must not assume anything about `'a`, a freshness condition for types, which must also account for hypotheses that mention `'a` (a local assumption about `'a` fixes it).
  3. **Using a theorem at a type**: the `we get` question for types. Only statements that hold for every `'a` may be instantiated, and `_a` never.
  4. **Equality**: `equality on` ignores types. `mirror leaf` at `nat tree` and at `bool tree` are written alike but are different functions applied to different values, so if the congruence closure treats them as one term, an equation about one could be used for the other, which is unsound. (Constructors do not have this problem: `leaf` is the same value at every type.) Terms in `equality on` would need to carry their types.
  5. **The Lean model**: statements are quantified over all types, and each polymorphic function is a family of values, one per type (standard HOL semantics), which changes every typing and substitution lemma.
- **Could it fail?** Not in theory: HOL's polymorphism is well understood and has a small, well-studied kernel. The risks are design (implicit or explicit `'a`, how much inference, error messages for students) and surprises like point 4, which the Lean proof would expose. Fallbacks: type annotations instead of inference; explicit `forall 'a : type` if implicit instantiation proves hard to make sound.
- **Size**: 0.1.0, and the largest change on this list. Keep it separate from nested types: they are independent, and each is hard enough alone.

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

**Status: Open.**

A rule `by extensionality` proving `(forall x : a . f x = g x : c) => f = g : a -> c`: functions that agree on every argument are equal. YUP has no way to prove two functions equal today, except from axioms.

Extensionality is standard: in set theory a function is its set of input/output pairs; HOL is extensional by design; Lean 4 proves it (`funext`, from quotients); Coq/Rocq and Agda cannot prove it but commonly assume it as an axiom, known to be consistent with them. So the question is not whether it is reasonable, but narrowing YUP's models so that the Lean proof covers it.

**Compared with DNE**: both are assumptions in YUP today (written in `Definitions`, or imported from a library: see below), and both hold in YUP's intended meaning. But only DNE is non-constructive: it is the classical principle, which YUP's intuitionistic rules leave as a choice for the student. Extensionality is about what equality of functions means (behaviour rather than definition), and constructive mathematics generally accepts it. So DNE should stay a choice, while extensionality could become a built-in rule once the model allows it.

**Today**: assume it per function type, e.g. `[ext] : forall f : nat -> nat . forall g : nat -> nat . (forall x : nat . f x = g x : nat) => f = g : nat -> nat`, which is consistent (it holds in the standard model) but trusted, like every definition. Without polymorphism it cannot be stated once for all function types.

Assessment:
- **Difficulties**:
  - **It is false in the current model**, which is more general than needed. In the Lean model a function value is any value `v`, applied with the model's `app v x`, and two different values can give the same results on every argument. So the rule cannot simply be added: the model must change.
  - **Requiring models to be extensional does not work as is**, because values are not typed: the same value can be a function of type `nat -> nat` and of `bool -> nat`, so two values could agree on every `nat` but differ on `bool`s, and "agree on the domain, so equal" would force them equal.
  - **What works**: equality that depends on the type, `f = g : a -> c` meaning "they agree on every argument of type `a`", defined type by type (a logical relation); or values with types (a domain per type). Either way, every result about equality is redone: the soundness of the congruence closure (which assumed plain equality of values), the typing and substitution lemmas, and distinctness and injectivity (already restricted to full applications, which becomes essential: two different constructors can be equal as functions).
  - **Usefulness**: without anonymous functions it only relates named functions (`f = g` for declared `f` and `g`). Its real use is with them, e.g. `map (fun x -> x) = id`.
- **Could it fail?** Not in theory: extensional models are standard (HOL's standard model interprets function types as actual functions). The risk is the size of the change to the Lean model.
- **Size**: 0.0.1 as a rule, but the change to the model makes it 0.1.0 in effort.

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
- `extensionality`: extensionality for a few common function types (`nat -> nat`, `nat -> bool`, `bool -> bool`, `bool -> nat`), since without polymorphism it cannot be stated once for all types.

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

**Status: Open.** Depends on checking function definitions.

A justification `by evaluation` proving `t = u : τ` when applying the checked definitions (left to right) turns `t` and `u` into the same term. Today `half (suc (suc zero)) = suc zero : nat` takes a chain of `we know` steps, each citing one equation.

**Workaround today**: cite the equations one by one, joined by `equality on`.

Options:
- **What it applies**: only checked definitions (rewriting then always stops, since each step goes down structurally), or also unchecked equations with a step limit (`zeroes` would loop otherwise).
- **Where**: whole goals only, or also `evaluation on ([h])`, combining it with hypotheses like `equality on`.
- **Showing the steps**: optionally print the chain of equations used, so the student can see what was applied.

Assessment:
- **Difficulties**: rewriting terms with variables stops when no equation applies (e.g. `half n`), which students must understand; keeping it predictable (innermost-first order, and the same result as citing the equations by hand).
- **Could it fail?** No: each step is an instance of a hypothesis, so soundness follows from the soundness of `equality on`; in Lean, a short lemma.
- **Size**: 0.0.1.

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

Imports are spliced in and checked again on every run. Checked libraries could be cached (keyed by the contents of the file and of the checker version), so only the student's file is checked. The checker's speed on large files has not been measured.

**Workaround today**: none needed while libraries are small.

Assessment:
- **Difficulties**: the cache must be invalidated whenever a library, one of its imports, or the checker changes; a stale cache would accept a library that no longer checks, so the key must cover all of them. Measuring speed needs a large generated file.
- **Could it fail?** No.
- **Size**: 0.0.0.1 for measuring; 0.0.1 for the cache.

---

## Growing the standard library

**Status: Open.** Ongoing work rather than a feature.

The standard library (`extra/library/`, 0.11.2) is small: `nat_arith` (`plus`), `nat_order` (`lt`, strong induction), `lists` (`append` and `length` on `nat list`), and the assumption libraries `classical` and `extensionality`, 13 theorems in all. Larger proofs need much more, e.g. multiplication, associativity, divisibility and primes, `reverse`, `map`, membership and sorting.

**Order**: after polymorphism. Without it, every list theorem must be copied for each element type, and the copies would later be replaced. Checking function definitions would also cover the libraries' `Definitions`, which are assumptions today.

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
- **Rewriting inside predicates.** `equality on` can rewrite `p m = true : bool` but not a predicate application `{p m}`, so properties used with equations must be `bool` functions (as in `strong_induction.proof`). Workaround today: use `bool` functions. Size: 0.0.1, after checking the congruence closure and its Lean proof extend to predicate arguments.
- **Library names with subfolders.** A library name is a single word (`Imports: lists ;`), so libraries cannot be grouped in folders (`Imports: trees/binary ;` is a parse error). Allowing a path, relative to the importing file or to `extra/library/`, would let the standard library be organised as it grows. Related: a library next to the importing file hides a standard library of the same name, which may surprise; a note in the manual, or a warning when it happens. Workaround today: one folder, and distinct names. Size: 0.0.0.1.
- **A library folder option.** Libraries are found next to the importing file or in `extra/library/` next to the executable. A command-line option (or environment variable) for another folder would let students keep their own libraries elsewhere. Workaround today: copy the library files next to the proof, or run `yup.exe` from the repository. Size: 0.0.0.1.
- **Cantor's theorem as a sample.** No `f : nat -> (nat -> bool)` hits every function, using a declared diagonal `d` with the one-equation definition `forall f . forall n . d f n = not (f n n)`. Possible today; it would show that YUP can already prove results that look advanced. Size: 0.0.0.1.
