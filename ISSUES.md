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
