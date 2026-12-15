# Potential additions

Ideas for YUP, with the options considered for each. Nothing here is decided until its status says so.

**How this file is kept.** Entries are not deleted. Each has a status:

- **Open**: not decided; the options are listed with their pros and cons.
- **Done (version)**: implemented. The entry says which option was taken and why, and the options not taken stay listed with why they were dropped. Details are in `CHANGELOG.md`.
- **Dropped**: decided against, with the reason.

Each open entry also has an **assessment**: what makes it hard, whether it could fail (and the fallback if so), and the expected version under the version scheme (0.0.0.1 fixes and small adjustments, 0.0.1 a new construct or rule, 0.1.0 a large change). These are estimates, made before the rules are written and proven.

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

**Status: Open.**

Define functions by cases on constructors, instead of stating their equations as axioms in `Definitions`. The checker checks that the clauses cover every constructor exactly once and that recursive calls are only on subterms (so the function terminates and the equations have a model), then adds the equations as hypotheses. Today a wrong or contradictory equation silently makes the file inconsistent.

Proposed syntax, with a label per clause:

    Functions:
        mirror : tree -> tree
        [mirror leaf] mirror leaf         = leaf
        [mirror node] mirror (node l x r) = node (mirror r) x (mirror l) ;

`[mirror node]` becomes `forall l : tree . forall x : nat . forall r : tree . mirror (node l x r) = node (mirror r) x (mirror l) : tree`, with the pattern variables quantified in order, so proofs that cite it do not change. `Signatures` and `Definitions` stay for what is assumed rather than defined: unknown functions (e.g. a hash function), axioms (e.g. `[DNE]`), and functions the termination check rejects (e.g. merge sort).

Options:
- **Labels**: required on every clause (every cited hypothesis is named by the student), or a default name such as `[mirror 2]`.
- **Patterns**: one constructor deep only (`node l x r`), or nested (`node leaf x r`), which needs a more complex coverage check.
- **Termination**: structural recursion only, or also a measure, for functions like merge sort.

Assessment:
- **Difficulties**: the coverage check (simple for one-level patterns, harder for nested ones); the termination check (recursive calls only on pattern variables in recursive positions); in Lean, showing the generated equations have a model, by defining the function by recursion on the values of the datatype (they are built from smaller values, so this is well founded). Polymorphic functions need polymorphism first.
- **Could it fail?** Unlikely: structural recursion over free datatypes is standard. Fallback: one-level patterns and structural recursion only.
- **Size**: 0.1.0, since it changes how proof files define functions.

---

## Built-in types on the same mechanism

**Status: Open.**

Declare `bool`, `nat`, `list` and pairs as datatypes, keeping their syntax (`[]`, `x :: xs`, `(a , b)`, `suc`) as shorthand for their constructors. This removes the special induction rules and special cases from the checker and the Lean proof. Existing proofs and error messages must not change.

Options:
- **Where they are declared**: a prelude file students can read, or built into the checker.
- **Pairs**: a declared type `('a , 'b) pair` with `(a , b)` as shorthand, or kept primitive.

Assessment:
- **Difficulties**: keeping the shorthand syntax and every error message unchanged; the Lean model represents numbers as `.n k` and lists as `.cons`, so either the model changes to constructor values (re-proving the lemmas that use them) or the two representations are proven to agree; numbers would otherwise be checked as long `suc` chains.
- **Could it fail?** Not in principle, but it is a large refactor of the checker and the Lean proof for little visible change. Fallback: unify the checker only, and keep the built-in rules in Lean as instances of the general one.
- **Size**: 0.0.1 if nothing visible changes; 0.1.0 if the prelude becomes a file students read.

---

## Polymorphic theorems

**Status: Open.**

Allow type parameters in signatures and statements, so one theorem about `'a tree` can be used at `nat tree` and `bool tree`, e.g. `mirror : 'a tree -> 'a tree`. This is the fixed-or-instantiable question of `we get`, for types: `'a` is instantiable and `_a` is fixed, so the two are spelled differently.

Options:
- **Implicit** quantification over `'a`, as in HOL and Isabelle: reads naturally, and the spelling already shows what is instantiable.
- **Explicit** `forall 'a : type .`, to match `forall P : prop`: easier to explain, and consistent with the fix for `we get`.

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

Relations defined by rules, e.g. "sorted", "valid chain" or "well typed", with rule induction. These can only be stated as axioms today, without induction.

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

**Status: Open.** Being added in 0.11.2.1.

Common assumptions as libraries in `extra/library/`, imported when wanted, instead of copied into each file:
- `classical`: `[DNE]` for every proposition, and excluded middle proven from it. Importing it is the visible choice to reason classically; leaving it out keeps a proof intuitionistic.
- `extensionality`: extensionality for a few common function types (`nat -> nat`, `nat -> bool`, `bool -> bool`, `bool -> nat`), since without polymorphism it cannot be stated once for all types.

Both are trusted, not checked, and their headers say so.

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
