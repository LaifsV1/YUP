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

## Checked polymorphic definitions are not fully proven

**Status: Open.**

**Since:** 0.12.0 (polymorphism); the part about assumptions since 0.11.3.

What is proven in Lean: using a theorem at an instance is sound (`sound_inst`, `sound_instL`), and in a whole file no theorem is Falsity provided the definitions can be true at all their instances (`file_sound`, `file_consistent`). That checked polymorphic definitions can be true at all their instances is not proven, which is how the issue above went unnoticed.

Also not covered, since 0.11.3 and for definitions without type parameters too: files that have both checked definitions and assumptions (entries that are not checked definitions), including files that import `classical` or `extensionality`. The theorem of checked definitions (`checked_consistent`) is for files whose entries are all checked definitions.

The checker and the Lean model are matched by reading the code, as for the rest of YUP.

**Plan.** Redo polymorphism bottom up: write its rules in the notes, prove them in Lean, then make the checker match them.
