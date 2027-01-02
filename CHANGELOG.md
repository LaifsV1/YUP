# Change Log
This file will document changes of YUP.

## [0.12.2.3] - 2026-12-31
### Fixes
- The error for a proof after `because` that is not simple also lists `choose t . p`.
### Extras
- **The manual is easier to read**, above all where it was dense: polymorphism, evaluation, checked definitions, `Types`, `Imports`, `we get`, and induction on declared types. The examples use terms that students know.
- New in the manual: a small complete proof at the start, induction when the goal has more than one `forall`, when to use `by evaluation`, `evaluation on` or `equality on`, and what `equality on` does with the equalities that it is given.
- Corrected in the manual: which names are new (names under a `forall` or `exists` do not count); why `plus n zero` is not evaluated; `Definitions` are assumed, and not true by themselves; every entry of a top-level section ends with `;`; one assumption is enough to replace equal terms in every predicate; different constructors are not equal as functions.
- `[rev xs]` and `[append xs]` in the manual are `[rev cons]` and `[append cons]`, as in the library `lists`. Polymorphism comes after Theorems, since it uses them.

## [0.12.2.2] - 2026-12-30
### Fixes
- When `equality on` or `evaluation on` fails because nothing says at which type to use the cited facts, the error gives the line that chooses one. It is only shown if the proof works with it. The manual explains it.
- The lines of an error no longer depend on what comes before it in the file: a message is split into lines after its types are numbered.

## [0.12.2.1] - 2026-12-30
### Fixes
- Two libraries with the same name are not taken for one file any more. It happened when YUP was started through a symbolic link to its folder, with a library of the same name in a folder `extra/library` of one's own.
- When `equality on` or `evaluation on` fails because the type of a name in the goal is not known, and a cited fact is about one type only, the error says so, and what can be written instead.
### Extras
- **Lean proves that types are found whenever there are some**, that they are most general, and that finding them stops (`correctness/YUP/Complete.lean`), for terms and propositions. It does not hold for whole proofs, on purpose.
- `tests/planted_mistakes.md` says for each of the 81 planted mistakes that no test noticed why it was not. 13 of them matter, and are noticed now; there are 26 more test proofs.
- Roadmap: `equality on` for predicates.

## [0.12.2] - 2026-12-30
### Features
- **A function can call itself on any smaller part of its pattern**, not only on a variable: `fib (suc (suc n)) = plus (fib (suc n)) (fib n)`, `sorted` and `last` are checked definitions.
- **`choose` leaves the types of its term open** until a simple proof is checked, and can be used after `because`.
- The cases of an induction on `nat`, `list` and `bool` can be in any order, as for declared types.
### Changes
- **Citing an equation no longer decides a type that is unknown in the goal** of `equality on` and `evaluation on`. The order of the cited equations does not matter any more; a few proofs that depended on it are rejected.
- When a name is given to two hypotheses at once, as in `we know ([A] , [A]) because [H]`, the second one is meant. It was the first.
- A name with a capital letter in `Signatures` must have type `prop`: `P : nat -> prop` was accepted, but could not be used.
### Fixes
- Errors: a missing argument of `with` is named, renamed variables are readable (`x1`, not `_var_1_`), proofs are printed as they are written, and `since`, an unclosed `[`, two equations with the same name, an imported folder and a capitalised predicate have better messages.
- `TODO` warnings are in the order of the proof, and the parts of a proof are checked in that order.
- `equality on` is fast with many equations: a chain of 120 took 8 s, and takes 0.05 s.
- The library is found when YUP is started through a symbolic link, and a byte order mark at the start of a file is skipped.
### Extras
- **The notes**: alpha-equivalence of `forall` and `exists` swapped the wrong variable; the first version of the induction rules, without new variables, is removed; pattern variables of a definition must be from its `forall`s. Free variables, substitution, swapping, entailment, `{ t }`, annotations, all simple proofs, and unknown types in proofs have rules. `TODO` has none. (⊃L) and (∀L) are marked as not used.
- **Lean has the rules as the notes write them**, with names (`Names.lean`, `Written.lean`), and proves that they are sound. Alpha-equivalence, substitution, the new rule for definitions, and unknown types in proofs (`Fixed.lean`, `Found.lean`) are proven right. `M |= A` is about the types that the notes say.
- **`make test`** notices a changed rule or definition in Lean, an axiom anywhere in the proof, and a deleted test. There are 302 more test proofs, after 250 of 1276 planted mistakes in the checker were not noticed (`tests/README.md`).
- The manual is corrected, and its quick reference has a grammar of proofs.

## [0.12.1.1] - 2026-12-30
### Fixes
- **An annotation says at which types a polymorphic `exists` is opened**: `we know [h] : y = y : nat with y because [e]` is accepted for `[e] : exists x : 'a . x = x : 'a`. The types were fixed before the annotation was looked at.
- Types that are not known yet are numbered from 1 in each message (`?1`, not `?37`), as are types that nothing fixes (`'_1`), and the manual explains them.
### Extras
- **The notes give the rules for finding types** (section 17.7): unification, inference and checking with unknown types, what happens to those that are left, and the instances that `equality on` and `evaluation on` use. Before, they only said that types are found by unification.
- **Lean proves that the types found by these rules are right** (`correctness/YUP/Infer.lean`): a term that is accepted has a type by the rules, once the unknown types are filled in, whatever is given to those that are left. Not proven are that the rules find types whenever there are some, and that they stop.
- `tests/lean/theorems.expected` has the new theorems, and no longer an error line.

## [0.12.1] - 2026-12-28
### Features
- **Induction on pairs**: `by induction on pair : case (a , b) : p` proves a statement about every pair. There is one case, and no induction hypothesis, since a pair has no smaller pair inside it. Before, a statement such as `forall z : nat * bool . swap (swap z) = z` could not be proven, only one about `(a , b)`. `pair` is not a reserved word. In the notes (sections 7 and 13.5) and in Lean it is the same rule as the other inductions.
- **`[_]` is the name of a hypothesis that is not used**, e.g. `case (suc n) : [_] . p`. It can be given to any number of hypotheses, and using it is an error.
### Fixes
- When evaluation fails and the equations of a function in the result are unchecked, the error says that they were not used.
- A missing hypothesis in `[H] with (...)` is reported at the `with`.
### Changes
- `[_]` could be used as any other name before; a proof that does so has to rename it.

## [0.12.0.4] - 2026-12-26
### Fixes
- **Warnings about definitions are also shown when a proof fails**, before the error. Before, they were only shown when the whole file was correct. Missing cases are only reported if all the definitions were read.
- **Errors point at the mistake.** A wrong `by [H]`, `[H] with (...)`, `therefore` or annotation is reported where it is written, and not at the proposition it is compared with. An error after a finished step, such as `we know [H] : ... because ... .`, is no longer said to be in that step.
- A comment that is not closed is an error with its position, and terms nested too deeply are an error: both ended in an exception.
- **Evaluation also stops with an error if the result has more than 100000 symbols.** A few steps can give a result so large that YUP hung.
- When evaluation gives terms that are written alike but use a polymorphic name at different types, the message says so.
### Changes
- **Checking many definitions is much faster**: 80 polymorphic functions take 0.1 seconds instead of 40. The rules for evaluation are computed when a proof first uses them, and not after every definition.
### Extras
- **`make test` fails in cases where it passed**: an axiom added to the Lean proof, a main theorem that is changed or removed, a Lean file that is not part of the proof, and a deleted test. The main theorems and their axioms are in `tests/lean/theorems.expected`. `tests/run_tests.sh` compiles YUP first, does not save the output of a proof that was stopped, and the random tests have a time limit.

## [0.12.0.3] - 2026-12-26
### Fixes
- **Annotations in exists elimination** are compared with the hypothesis they name: in `we know [h] : A with y because [e]`, `A` is about `y`. It was compared with the proposition before the variable was renamed, so right annotations were rejected and some wrong ones accepted, and with polymorphic names all were rejected.
- **Annotations must be well formed**, e.g. a type in them must be declared. The error was ignored before.
- **A polymorphic theorem can be an argument of `with`**, at the type the premise needs, without an annotation.
### Changes
- **Entries of `Definitions` that do not define a function are assumptions, and YUP says nothing about them.** The warning of 0.12.0.2 about equations at one type that overlap a definition is removed: it could be wrong, and missed most equations that contradict a definition. No check can find all of them. Definitions are checked as before, also with `--strict-definitions`.
- YUP does not warn about missing cases of a function that an assumption mentions.
### Extras
- The manual gives the right precedence for `suc`: `suc a :: []` is `(suc a) :: []`.
- **The notes give the rules of sections 13 to 17 as inference rules and equations**, instead of in English.
- **Lean states the same rules** (`correctness/YUP/Notes.lean`), section by section, and the theorems are proven for them. That there is an order of the functions now follows from the condition that there are no cycles. See `correctness/README.md`.
- `soundness.ml` (`tests/random`) also tests functions defined by other polymorphic functions, used at two types.

## [0.12.0.2] - 2026-12-24
### Fixes
- **Soundness: evaluation could use a polymorphic definition at the wrong type, and prove `Falsity`.** A type parameter `'a` of a stored entry (any type) and the `'a` of a proof (one fixed type) gave instances of a polymorphic name the same internal name, so the first one in the file was used for both. The same mistake rejected some valid evaluations, depending on what came earlier in the file and on how the type parameter was named. They now have different names. See `ISSUES.md`.
- **Definition checks: a hidden variable was not noticed.** `forall x : 'b . forall x : 'a . f x = zero : nat` was accepted as a checked definition, although the first `x` is not in the arguments of `f`. Two `forall`s with the same name in a definition now give a warning, and an error with `--strict-definitions`.
### Changes
- **New warning: an equation at one type that overlaps a definition at every type**, e.g. `forall x : nat . f x = suc zero : nat` when `f x = zero` is defined for `x : 'a`. The two can contradict each other. It is an error with `--strict-definitions`. Equations at one type that overlap no definition are accepted as before.
### Extras
- **Lean: checked polymorphic definitions are proven consistent**, in standard models (as in HOL: a function type has every function). Every rule is sound in these models at every choice of types; checked definitions, including polymorphic recursion, can be made true in every one of them; so `Falsity` can only come from the assumptions of a file. The assumptions of the libraries `classical` and `extensionality` hold in all of them. See `correctness/README.md`.
- `ISSUES.md`: the open entry about this proof is closed, and the three problems above are added.
- New random tests (`tests/random`). `soundness.ml` checks random polymorphic definitions and theorems, and tests that what is accepted is true in a model, and that accepting a theorem does not depend on earlier theorems or on the names of type parameters; it finds the first and third problems above in 0.12.0.1. `patterns.ml` tests overlapping patterns, missing cases, unification and the names of instances.
- **One test**: `make test` now runs every check (the proofs, the parser messages, the random tests, and the Lean proof if Lean is installed) and ends with one result. `make check-messages` and `tests/random/run.sh` are removed.

## [0.12.0.1] - 2026-12-18
### Fixes
- **Soundness: a checked polymorphic definition could lead to `Falsity`.** In 0.12.0, an entry such as `c = p [] : nat`, whose right side uses `p` at a type that the type of `c` does not fix, was accepted as a checked definition, also with `--strict-definitions`. It then holds at every type, so together with assumptions that are consistent on their own (`p` at `nat list` is `zero`, at `bool list` is `suc zero`) it proves `zero = suc zero`. Such an entry is now not checked: YUP warns, and rejects it with `--strict-definitions`. See `ISSUES.md`.
### Changes
- New `ISSUES.md`, listing problems found in released versions; linked from the README. That checked polymorphic definitions are consistent is still not fully proven in Lean, and is listed there.

## [0.12.0] - 2026-12-17
### Features
- **Polymorphism.** A type parameter `'a` in `Signatures`, `Definitions` and theorem statements means "for every type", as in OCaml: `rev : 'a list -> 'a list`, and a theorem about `'a list` is proven once and used at `nat list`, `bool list` or `nat tree`. Each use of a polymorphic name gets its own type by inference; inside a proof `'a` is one fixed type; theorems and definitions are used at the type each use needs, worked out from `with` arguments, the goal of `by`, written annotations, and the other equations of `equality on` / `evaluation on`. A type that nothing fixes stays a type variable, as in OCaml. A polymorphic name has one value per type (`rev` at `nat list` and at `bool list` are different functions), so equality and evaluation only identify uses at the same type. Checked definitions and evaluation work on polymorphic functions. The rules are in the notes (section 17), and Lean proves that using a theorem at a type is sound, also across a whole file (`sound_inst`, `file_sound`, `file_consistent`); that checked polymorphic definitions can be true at all their instances is not yet proven.
- Standard library: `lists` is polymorphic and has `map`, `rev`, `concat`, `fold_right`, `fold_left` and `filter`, with lemmas such as `[append assoc]`, `[rev rev]` and `[map of append]`; and `extensionality` is one polymorphic `[ext]`. New sample `polymorphism.proof`.
- Inside a proof, a `we know` claim whose types it does not fix itself (e.g. a bare `[]`) gets them from its justification.
### Changes
- A type parameter `'a` in a signature is no longer an error.
- **Removed the fixed unknown types `_a`**: they are replaced by declared types, and are redundant now. One fixed type that nothing is known about is a declared abstract type (`Types: person ;`), and a proof for any type is a polymorphic theorem about `'a`. Writing `_person` gives an error saying which to use. The samples `married_puzzle`, `irrational_root_two` and `predicate_logic_1` declare their types; `rev_involution_unknown_type` uses `'a`. The Vim and Emacs modes no longer highlight `_a`.
- A theorem's statement is checked before its proof, so a `TODO` in the proof of an ill-typed statement is no longer reported before the error.
- When two propositions are written alike but use a polymorphic name at different types, the error message says so.
- `suc` takes one argument, as a constructor in OCaml: `suc zero :: []` is `(suc zero) :: []` (it was `suc (zero :: [])`), and `suc (f x)` and `suc (suc n)` need their brackets.

## [0.11.4] - 2026-12-17
### Features
- **Evaluation.** Two new simple proofs: `by evaluation` proves `t = u : T` when applying the checked function definitions to both sides, from left to right, gives the same term, e.g. `half (suc (suc (suc (suc zero)))) = suc (suc zero) : nat`, or a partial evaluation such as `= suc (half (suc (suc zero)))`. `evaluation on ([H] ; ...)` also evaluates the cited equations and then uses them as `equality on` does, e.g. with induction hypotheses. Only definitions that pass the checks of 0.11.3 are used, so that evaluation stops; in any case it stops with an error after 100000 steps. The rule is in the notes (section 16) and proven sound in Lean (`byEval`).
- New sample `evaluation.proof`: `mirror (mirror t) = t` and associativity of `plus`, with evaluation.
- Syntax highlighting for `by evaluation` and `evaluation on`, as justifications.

## [0.11.3] - 2026-12-17
### Features
- **Checked function definitions.** An entry of `Definitions` that defines a function, `forall ... . f p_1 ... p_n = r` with `f` declared in `Signatures` and patterns as arguments, is checked to have a solution, since an equation no function satisfies (e.g. `f n = suc (f n)`) makes `Falsity` provable. All the entries for `f`, in the file and its libraries, are checked together: each variable occurs once in the arguments, no two entries apply to the same arguments, every recursive call has all its arguments and is on a smaller argument, and no functions are defined in terms of each other. If a check fails, YUP warns and accepts the entries unchecked, as before. It also warns when the entries do not cover every argument. Other entries, such as `[DNE]` or conditional equations, are assumptions and are not checked. The rules are in the notes (section 15), and Lean proves that definitions passing the checks cannot prove `Falsity`, including higher-order ones such as `map` (`correctness/YUP/Definitions.lean`).
- **`--strict-definitions`**: `./yup.exe --strict-definitions <file>` rejects definitions that cannot be checked, instead of warning. Missing cases stay warnings.
### Changes
- Sample `correctness_insert_sort.proof`: `[eq m m]` is now a theorem proven by induction, instead of an assumption (it follows from the other equations for `eq`).
- Sample `strong_induction.proof` is warned about: `zeroes` recurses on half its argument, which terminates but is not structural. Its header says so.

## [0.11.2.1] - 2026-12-15
### Extras
- Standard library: `classical` **assumes** double negation elimination for every proposition (`[DNE]`) and proves excluded middle from it; importing it is the choice to reason classically. `extensionality` **assumes** function extensionality for `nat -> nat`, `nat -> bool`, `bool -> bool` and `bool -> nat` (per type, since there is no polymorphism yet). Both are trusted, not checked, and say so.
- Roadmap: function extensionality, anonymous functions, YUP in YUP, and libraries of assumptions.

## [0.11.2] - 2026-12-15
### Features
- **Libraries.** A file can start with `Imports: nat_arith ; lists ;` to use other proof files: their types, signatures, definitions and theorems, whose proofs are checked too. A name `lists` is the file `lists.proof`, looked for next to the importing file, then in the standard library folder `extra/library/`. Libraries can import libraries; each file is included at most once, and a cycle is an error. Errors and `TODO`s in a library are reported with its file name.
- **Standard library** in `extra/library/`: `nat_arith` (addition), `nat_order` (`lt` and strong induction) and `lists` (`append`, `length`). New sample `using_libraries.proof`.
### Changes
- Redeclaring a variable in `Signatures` is now an error, in a file or across libraries (before, the second declaration silently took over). No proof in the repository did this.
- `Imports` is a new keyword.
- Parse errors report the last token of the file where they happened.

## [0.11.1.2] - 2026-12-15
### Changes
- **Warning for reused names:** a top-level definition or theorem that reuses a name for a different proposition prints a warning, since from then on the name means the new proposition. Reusing a name for the same proposition gives no warning. The sample `natural_deduction_1.proof`, which reused `[DNE]` for a different proposition, now calls the second one `[DNE D]`.
- **Whitespace in multi-word keywords:** `we know`, `equality on`, `by absurdity of`, `on the left` and the other multi-word keywords can have any spaces, tabs or line breaks between their words (before, exactly one space). Line numbers stay right when a keyword spans lines. The Emacs and Vim modes also highlight them with extra spaces or tabs.
- After a warning, the end of the checking line is laid out as after a `TODO` warning.
### Extras
- New sample `rose_trees.proof`: trees with any number of children, in the first-child, next-sibling encoding, since nested types are not supported yet.
- New sample `strong_induction.proof`: strong induction on `nat` proven from ordinary induction, with `lt` defined by its equations, and used on a function that halves (`zeroes (suc n) = zeroes (half (suc n))`) to prove `zeroes n = zero`.

## [0.11.1.1] - 2026-12-14
### Fixes
- The Notepad++ mode did not colour `then either` or type parameters (`'a`).

## [0.11.1] - 2026-12-14
### Features
- **Facts about constructors.** Two new simple proofs: `by distinctness` proves `c ... = d ... : T => Falsity` for different constructors `c` and `d` of `T`, and `by injectivity` proves `c t_1 ... t_n = c u_1 ... u_n : T => t_i = u_i : T_i`, for one argument or for all of them joined by `and` in order. Both sides must be constructors applied to all their arguments. They work for declared types and for the built-in constructors (`zero` and `suc`, `[]` and `::`, `true` and `false`, pairs), so e.g. `zero = suc n : nat => Falsity` can now be proven. The rules are in the notes (section 14) and proven sound in Lean.
- New sample `constructor_facts.proof`: no number is its own successor, and no tree is its own left subtree.
- Syntax highlighting: justifications (`tt`, `by [H]`, `by absurdity of`, `equality on`, `by distinctness`, `by injectivity`) have their own colour, apart from the keywords that build a proof.
### Fixes
- The Emacs mode did not colour `by absurdity of` since `of` became a keyword in 0.11.0.
- The message for a proof after `because` that is not a simple proof listed syntax that does not exist (`left p`, `by equality on`); it now lists every simple proof. Proofs are printed with `on the left` and `on the right`, as they are written.
- The reference manual listed the old syntax for simple proofs and `with` clauses (`p on left`, `equality on ([A],[B])`, `[H] with (a,b,c)`); it now uses `on the left` and `;`.
### Changes
- `ROADMAP.md` records, for each idea, its options and which was taken; entries are kept when done.

## [0.11.0] - 2026-12-14
### Features
- **Declared types.** A new `Types` section declares types by their constructors, as in ML, e.g. `tree = leaf | node of tree * nat * tree ;`. Types can have parameters (`'a tree`, `('a , 'b) either`), used as `nat tree` or `(nat , bool) either`, and a declaration without constructors (`hash ;`) declares an abstract type. Constructors are terms, applied one argument at a time (`node l x r`).
- **Induction on declared types**: `by induction on tree : case leaf : p case (node l x r) : [IH l] , [IH r] . q`, with one case for each constructor and one induction hypothesis for each recursive argument. The case variables must be fresh and distinct. An induction inside a case takes the cases that follow it, so it needs brackets unless it is in the last case.
- Declarations are checked: types are declared once, with distinct parameters and constructors; a constructor argument is either the type itself with its own parameters, or a type using only the parameters and earlier types (no nested, mutual or non-uniform types, and no recursion under `->`); and some constructor has no recursive argument, so the type has values. Types must be declared before they are used, with their number of parameters, and type parameters only appear in declarations. Constructor names cannot be used as variables.
- The rules are in the notes (section 13), and are proven sound in Lean (`correctness/`): constructors have their declared types, every value of a declared type is built by its constructors, and induction on declared types is sound. `correctness/README.md` explains why a type needs a constructor without recursive arguments.
- New samples `binary_trees.proof` and `blockchain.proof`.
### Fixes
- Fixed `equality on` rejecting valid proofs when an equation had a pair on both sides, e.g. `(a , b) = (b , a)` could not be used to prove `f (a , b) = f (b , a)`. The congruence closure never turned a pair into a constant, so such equations were never used. This only rejected valid proofs; it never accepted invalid ones. Tested by `tests/valid/equality_pairs.proof`.
- Fixed `swap_prop` not renaming a binder named after the second variable of the swap. The checker only swaps with fresh names, so this could not happen in practice.
### Changes
- **Language change:** in types, postfix types (`list` and declared types) bind tighter than `*`, as in ML: `nat * nat list` is now `nat * (nat list)`, it was `(nat * nat) list`. No proof in the repository was affected.
- `Types`, `of`, `|` and type parameters (`'a`) are new tokens, so `of` can no longer be a variable name.
- Each item of a proof file is now checked in order, before the rest of the file. Previously the rest of the file was checked first, so `TODO` warnings were printed starting from the last theorem.
- Parse error messages for the new syntax, and updated messages for types: the parser now reads all postfix types in one state, so some type errors give a more general message.
- Checked substitution, free variables and α-equivalence (`AlphaEquivalence.ml`) against a de Bruijn reference, and `equality on` (`CongruenceClosure.ml`) against a naive congruence closure, on random inputs. Apart from the two fixes above, they agree. The tests are in `tests/random`, run with `tests/random/run.sh`.
- Built and tested with OCaml 4.07.1, 4.08.1, 4.14.1, 5.0.0 and 5.4.1: all tests pass on each.
- Removed the unused precedence declaration for function application (`Apply_TERM_OP`) from `Parser.mly`, so Menhir builds the parser without warnings. The parser is unchanged: application already binds tightest through the precedence of the tokens that start an argument.

## [0.10.0] - 2026-12-13
### Fixes
- Fixed unsound instantiation (`we get`). It replaced proposition variables in any hypothesis, including definitions about particular propositions, assumptions and existential witnesses, so e.g. `[P to Q] : P => Q` gave `Truth => Falsity` and proved `Falsity`. It also skipped occurrences under `forall` and `exists`. Instantiation is now universal elimination over propositions: only hypotheses of the form `forall A : prop . ...` can be instantiated, every occurrence is replaced without capturing variables, and the instance is type checked. See Changes for the new syntax.
- Fixed unsound universal introduction: `assume x : type` did not check that `type` is the type being quantified over, so `assume z : _b` could prove `forall x : _a . ...`. This allowed proving `Falsity` from true axioms.
- Fixed the congruence closure turning pairs into list cells when rewriting inside a pair (`expand_replace`).
- Fixed unsound variable capture: a variable introduced by `assume x`, `we know ... with x` or an induction case was not checked to be fresh, so it could capture a variable already used in the goal or the hypotheses. This allowed proving false statements, e.g. `Falsity` from true axioms. Such variables must now not be free in the goal or any hypothesis, otherwise checking fails with "variable not fresh". The rule is described in the reference manual.
- Fixed unsound substitution under a binder of the same variable: substituting for `x` in `forall x . A` also replaced the bound `x`, so e.g. `forall x . x = zero => forall x . x = zero` was accepted.
- Fixed `freevars` keeping only the bound variable of a quantifier instead of removing it.
- Fixed the proof of `[there is an x such that Qx]` in `predicate_logic_1.proof`, which named the existential witness `a`, a constant already in use, and was only accepted because of the capture bug. The constant `a` is removed, and the lemma `[Pa implies Qa so exists x Qx]` is now proven for every `a`, so it can be applied to the witness.
- Giving more than one argument is now an error. Previously only the first file was checked and the rest were silently ignored. Giving no arguments now prints the usage instead of an unexpected exception.
- Fixed the syntax highlighting instructions in the README, which named files that don't exist; the files are `yup-mode.xml`, `yup-mode.el`, `yup-detect.vim` and `yup.vim`.
### Changes
- **Language change:** proposition variables declared in `Signatures` are now fixed propositions. To state something for every proposition, quantify it with `forall P : prop . A`, prove it with `assume P : prop .` (`P` must be fresh), and instantiate it with `we get` (the names in `with (P is B ; ...)` must match the quantifiers in order). Proofs that used `we get` on unquantified hypotheses must quantify them, e.g. `[DNE] : forall A : prop . ((A => Falsity) => Falsity) => A`. The samples `propositional_logic_1` and `natural_deduction_2` are updated.
- Added `correctness/`, a Lean 4 formalisation of the rules in the notes with a proof that they are sound, and that the congruence closure transitions are sound. See `correctness/README.md` for what is and is not proved.
- Updated the notes: the rules for `forall P : prop`, the freshness side conditions on exists elimination, forall introduction and induction, and the induction hypothesis of nat induction, which was written as `[m ↦ zero] C` instead of `[m ↦ n] C`.
- Regenerated `notes.pdf`, which was out of date. `notes.tex` no longer loads `boxproof`, which it did not use and which is not on CTAN.
- `tests/valid/constructs.proof` now passes checking, so every construct in it is checked and not only parsed.
- Removed the remaining 54 shift/reduce conflicts in `Parser.mly` with explicit precedence declarations. They were already resolved the intended way, so parsing is unchanged, but this no longer depends on how Menhir resolves conflicts by default:
	- postfix proofs (`on the left`, `on the right`, `therefore`) apply to the nearest proof, e.g. `assume [A] : A . p on the left` is `assume [A] : A . (p on the left)`;
	- function application binds tighter than `suc`, `::` and `,`, e.g. `x :: f y` is `x :: (f y)`.
- Replaced the Windows compiling instructions (WODI/GODI, which no longer exists) with WSL or native OPAM.

## [0.9.4] - 2026-12-12
### Fixes
- Fixed type inference error messages. `nil_inference_error` was defined twice, so the second definition (the message for pairs) shadowed the one for lists. The pair message is now `pair_inference_error`, and `infer_term` uses it for pairs.
- Fixed `--version` returning `1`; it now returns `0`.
- Fixed `src/Makefile` failing to build from a clean tree. There was no rule for `parser/Parser.mli`, and newer Menhir versions no longer accept `--graph`.
- Parse errors at the end of a file now report the last token matched as `end of file` instead of `""`.
- Fixed the parser not terminating on some inputs at the end of a file, e.g. a missing `QED`, or a `QED` without the final `.` in the last theorem.
### Changes
- Rewrote parse error reporting. The `error` productions in `Parser.mly` have been removed (which also removes most of the grammar's conflicts), and parse errors are now reported through Menhir's error message mechanism:
	- `src/parser/Parser.messages` gives a message for every state the parser can fail in, so every parse error has a specific message. `make check-messages` checks that no state is missing a message after changing the grammar.
	- `src/parser/ParserDriver.ml` runs the parser through Menhir's incremental API and looks up the message for the failing state.
	- The reported position now ranges from the end of the last thing parsed to the offending token.
	- The parser is built with Menhir's table back-end and needs `menhirLib`.
	- Parse trees are unchanged for all sample proofs, and for a test file covering the proof constructs the samples do not use.
- Added tests in `tests`, run with `make test` from `src`. These cover the sample proofs, valid proofs using every proof construct, checker failures, hand-written parse errors, and one parse error for every parser error state.
- Removed out-of-date parser files: `Parser_NoErrors.mly` (superseded by the error-free `Parser.mly`), `Parser.dot` and `Parser.ps` (graphs of the old grammar), `newparse.ml` (an unused experiment) and `parser_test.ml` (used parser entry points that no longer exist).
- Generated files (`Parser.ml`, `Parser.mli`, `Parser.conflicts`, `Lexer.ml`, `ParserMessages.ml`) are no longer kept in the repository; they are generated when compiling.
- `equality on` no longer uses `equality_error` as a sentinel for the empty accumulator; the fold now starts from `Ok []`. The grammar never produces an empty sequence, so behaviour is unchanged. `equality_error` has been removed.
- The version number is now defined once in `src/Version.ml` and used by `--version`. The README and reference manual still state it by hand.
### Extras
- Added Linux/macOS (OPAM) compiling instructions to the README and reference manual.

## [0.9.3.4] - 2015-11-13
### Fixes
- Fixed bug with internal error messages, these shouldn't be internal and have been replaced with their corresponding type-check error message.

## [0.9.3.3] - 2015-11-08
### Fixes
- Fixed bug with `equality on` in `checker.ml`.
	- Bug Explanation: if there is one valid element in the spine, every error following it is ignored. This is because `Wrong equality_error` is used to denote an empty list (the accumulator). This means that invalid hypotheses are accepted, as long as they are in the tail of a valid element.
	- Fix Explanation: within the innermost nested function, if the tail is `Wrong msg`, then `msg` is checked. If `msg = equality_error`, then the tail is empty, i.e. ignore the error is the head is valid. If `msg =/= error`, then return an error.
- Fixed error with exit status (0 for success, 1 for failure)
### Extras
- Added "--version" argument

## [0.9.3.2] - 2015-11-03
### Fixes
- Fixed non-termination of parser. Something in the `toplevel` errors was causing an infinite loop when encountering sudden end of file. I couldn't work out what it was, so I deleted the whole thing.
- Fixed bug with `checker.ml`. Hypothesis labelling clauses did not have their propositions checked, so you could write any proposition in a label, even if it didn't type check.
- Result now follows Unix conventions, 0 for success, >0 for failures. Yet to add any failure codes.
- Fixed error message for alpha-equivalence `some_alpha_equiv_result`. Failure now returns the first argument's position rather than the second one. This fixes errors where checking two propositions are equal tells us the axiom is wrong, rather than the instantiation.
- Fixed error message for spine application. Position data is now passed to the spine application so the error message returns the spine's position rather than the axiom's position.

### Extra
- Fixed sample proof for involution on fixed types. 

## [0.9.3.1] - 2015-10-21
### Fixes
- Fixed pair term grammar that was causing pairs to always be expected over application; removed `term COMMA term` from `simple_term` and placed it in `complex_term`

### Features
- Changed `<a,b>` to just `a,b` by setting precedence of `,` in the parser.
- Specified precedence for term application, pairs `,`, and quantifiers.
- Changed associativity of `*` and `,` from `%left` to `%nonassoc%`.
- Changed spines, equality, and instantiation tuples from `(a,b)` to `(a;b)` in the parser.
- Added last token matched output to Parser error message in TopLevel.
- Added better exception handling, and better exception messages to TopLevel.
- Updated StringFormats to reflect all changes. 

### Extra
- Updated reference manual to reflect fix of pair grammar:
	- Updated quick reference section
- Updated reference manual to reflect change of pairs:
	- `<a,b>` to `a,b`
	- Updated precedence table and lexical conventions sections.
- Updated reference manual to reflect change for spines, equality, and instantiation tuples:
	- `with (a,b)` to `with (a;b)`
	- `equality on (a,b)` to `equality on (a;b)`
	- `(A is A',B is B')` to `(A is A';B is B')`
	- Updated lexical conventions section.
- Removed Example proofs from reference manual.
- Updated all sample proofs.

## [0.9.3.0] - 2015-10-20
### Features
- Added pairs to notes.
- Added pairs to YUP source:
	- Updated Abstract Syntax
	- Updated String Formats
	- Updated Alpha Equivalence
	- Updated Congruence Closure
	- Updated Helper
	- Updated Checker
- Added pairs to Parser:
	- Added Pair type `A * B` to Parser
	- Added Pair instance `(A , B)` to parser
	- Added Pair Type Operator (Product) `*` to Lexer
	- Surprisingly, didn't introduce new reduce/reduce conflicts, in fact, change somehow reduced the number of shift/reduce conflicts by 5 
	- 2 new reduce/reduce conflicts were somehow arbitrarily solved, even though no additional reduce/reduce conflict was introduced 

### Extra
- Updated Reference Manual:
	- Added pair types and pair instances to reference manual
	- Added precedence and associativity table
	- Added quick reference section with examples
- Added pair types to emacs and notepad++ mode
- Removed `scr/testing`

### Comments
- `( term , term )` introduced a conflict with `( term )` which could not be solved without drastically changing the grammar. Thus, `< term , term >` is used for pairs
- `*` is left associative like `and`. Thus, `_a * _b * _c` is the same as `(_a * _b) * _c`. This is fine for types, but when providing an instance, one must say `<<A,B>,C>` instead of `<A,B,C>` or `<A,<B,C>>`

## [0.9.2.6] - 2015-10-20
### Extra
- Changed syntax for "type variables" from `'` to `_`
- Changed "type variables" to "fixed unknown type variables"
- Updated manual to reflect change from "type variables" to "fixed type variables".
- Updated sample proofs to reflect change from "type variables" to "fixed type variables".
- Updated emacs and notepad++ modes to use `_` for fixed type variables.

## [0.9.2.5] - 2015-10-18
### Extra
- Added apostrophes to all identifiers. Yet to test for inconsistencies.
- Updated emacs mode, couldn't update notepad++ mode.
- Added warning on README about using notepad++ mode.

## [0.9.2.4] - 2015-10-17
### Fixes
- Fixed the Makefile. Reorganised it so it's pretty and has some structure rather than just being a wall of commands. 
- Renamed the output file to `yup.exe`. Haven't changed the extension names though.
- Renamed proof-checker-mode.el and proof-checker-mode.xml to yup.el and yup.xml respectively.
- Updated README and reference manual to reflect naming of YUP

## [0.9.2.3] - 2015-10-16
### Extra
- Named the proof checker YUP. Meaning:
	-  (jʌp) exclamation & noun. variant spelling of yep (yes).
	-  YU-yang’s Proof-checker
- TODO, modify makefile to reflect new name

## [0.9.2.2] - 2015-09-09
### Extra
- Added sample proof `correctness_insert_sort.proof` for a correctness proof of insertion sort. The proof is incomplete, but this way it shows syntax for `TODO`.
### Fixes
- Fixed sprintf of lists. i.e. (%s) list => (%s list)
- Fixed sprintf of arrow. i.e. %s -> %s => (%s -> %s)
- Fixed sprintf of cons. i.e. %s :: %s => (%s :: %s)
- Fixed bug with Alpha Equivalence error messages. Now it prints the user-input proposition position details rather than the expected proposition position details.

## [0.9.2.1] - 2015-09-06
### Fixes
- Fixed sprintf of tuples, the last element no longer prints a comma. e.g. `(a,b,)` now prints `(a,b)`.

## [0.9.2.0] - 2015-09-06
### Features
- Added `{` and `}` for Predicates--terms which evaluate to type `prop` and are used within propositions. 

	To do this, a new constructor in the Propositions datatype was added, `TermProp term`, which is constructed by parsing `{ term }`.
- Updated Reference Manual to reflect addition of Predicates.

### Extra
- Added sample proof `predicate_logic_1.proof` to showcase the new feature.
- Added sample proof `predicate_logic_2.proof` to showcase an alternative form of predicates, which treat functions as predicates with definitions.

### Fixes
- Fixed error with Emacs mode not using greedy regexp for type variables. i.e. it used to just match 'a in 'abc, now it matches the whole word.
- Fixed sprintf of `suc n` in StringFormats, instead of printing `suc (n)`, it now prints `(suc n)`. This fixes printing of function application, `f suc (n)` now correctly prints `f (suc n)`.

## [0.9.1.0] - 2015-09-05
### Features
- Added `TODO` keyword to allow validation of incomplete proofs.
- Updated Reference Manual to reflect addition of `TODO`.
- Updated both the Emacs mode and Notepad++ xml to reflect addition of `TODO`.