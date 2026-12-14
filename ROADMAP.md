# Potential additions

Potential additions to YUP, not yet decided. If one is taken up, it follows the same process as the datatypes: write the rules in the notes, prove them sound in Lean (`correctness/`), implement them in the checker, add a failing test for every check (mutation-checked), and update the manual. Additions that are done move to `CHANGELOG.md`.

## Facts about constructors

Generate named hypotheses for each declared type, so they do not have to be written (and trusted) as definitions:

- distinctness: `[tree distinct]`, e.g. `leaf = node l x r` gives `Falsity`;
- injectivity: `[node injective]`, e.g. `node l x r = node l' x' r'` gives `l = l'`, `x = x'` and `r = r'`.

They hold in the Lean model already (different constructors give different values). To decide: whether to generate the same facts for `nat`, `bool` and `list`.

## Function definitions

Define functions by cases on constructors, instead of stating their equations as axioms in `Definitions`:

    Functions:
        mirror : tree -> tree
        [mirror leaf] mirror leaf         = leaf
        [mirror node] mirror (node l x r) = node (mirror r) x (mirror l) ;

- Each clause has a label, and becomes the hypothesis a student would write by hand today, e.g. `[mirror node] : forall l : tree . forall x : nat . forall r : tree . mirror (node l x r) = node (mirror r) x (mirror l) : tree`, with the pattern variables quantified in order. So proofs that cite `[mirror node]` do not change.
- The checker checks that the clauses cover every constructor exactly once, and that recursive calls are only on subterms (so the function terminates). Then the equations always have a model, unlike hand-written ones, which can contradict each other.
- `Signatures` and `Definitions` stay for what is assumed rather than defined: unknown functions (e.g. a hash function), axioms (e.g. `[DNE]`), and functions the termination check does not accept (e.g. merge sort).
- To decide: the exact syntax, and whether a clause without a label is an error (proposed) or gets a default name.

## Built-in types on the same mechanism

Declare `bool`, `nat`, `list` and pairs in a prelude loaded automatically, keeping their syntax (`[]`, `x :: xs`, `(a , b)`, `suc`) as shorthand for their constructors. This removes the special induction rules and special cases from the checker and the Lean proof. Existing proofs must check unchanged.

## Polymorphic theorems

Allow type parameters (`'a`) in signatures and statements, so one theorem about `'a tree` can be used at `nat tree` and `bool tree`, e.g. `mirror : 'a tree -> 'a tree`. `'a` is instantiable and `_a` is fixed, so the two are spelled differently. To decide: implicit quantification over `'a` (as in HOL and Isabelle) or explicit `forall 'a : type .` (to match `forall P : prop`).

## Inductive predicates

Relations defined by rules, e.g. "sorted", "valid chain" or "well typed", with rule induction. These can only be stated as axioms today, without induction.

## Possible later additions

- Nested datatypes (`rose = node of nat * rose list`) and mutual datatypes.
- Strong or well-founded induction.
- A counterexample in Lean showing why recursion under `->` (`bad = mk of (bad -> bool)`) must be rejected. Today the restriction is only needed to define the model.
