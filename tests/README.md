# Tests

`make test` in `src` runs all of them (see the top of `run_tests.sh`). After an intended change, `tests/run_tests.sh --update` saves the new outputs; review them with `git diff`.

**How well the tests notice mistakes.** 1276 small mistakes were planted in `src` one at a time (a condition negated, a case removed, two arguments swapped, ...), and the proofs of this folder were run for each. In 0.12.1.1, 250 were not noticed, some of which let `Falsity` be proven. The proofs added since (`accept_*`, `reject_*`, `def_*`, `alpha_shadowed_*`, `weget_one_type`) notice those that change what is accepted, as far as is known. By reading, those that are left:

- are in code that no proof reaches, or that only gives an internal error;
- drop a condition that always holds, since the types were checked before;
- change a limit, a warning, or the path that a message shows.
