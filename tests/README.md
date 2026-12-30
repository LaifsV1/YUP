# Tests

`make test` in `src` runs all of them (see the top of `run_tests.sh`). After an intended change, `tests/run_tests.sh --update` saves the new outputs; review them with `git diff`.

**How well the tests notice mistakes.** 1276 small mistakes were planted in `src` one at a time (a condition negated, a case removed, two arguments swapped, ...), and the proofs of this folder were run for each. In 0.12.1.1, 250 were not noticed, some of which let `Falsity` be proven; in 0.12.2, 81. Tests were added for those that matter, and [planted_mistakes.md](planted_mistakes.md) says for each of the 81 why it was not noticed. The 57 that are left make no difference, or only change the lines of a message or the time.
