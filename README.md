# YUP Proof Checker
##### `version: 0.12.2.1` #####
YUP is a tool that performs automatic checking of simple program-correctness proofs of functional programs through inductive and equational reasoning.

**To learn how to write proofs in YUP, read the [reference manual](/reference_manual.md).** It is the guide to the proof language. The [sample proofs](/extra/sample_proofs) show it in use.

The aim of YUP is to provide a simple proof assistant for the purpose of teaching. As such, it has the following design aspects:

- Proofs are written in a language made to look more like informal mathematical pen-and-paper proofs.
- YUP exchanges conciseness for readability.
- Emphasis is given to equational reasoning; congruence and equality are automated whilst propositional reasoning is purposely made explicit.

The proof rules are proven sound in Lean 4 (see [Documentation](#documentation)); the implementation is tested against them, though not formally verified.

## Compiling

You will require GNU make, Menhir, `ocamllex`, and the OCaml batch compiler `ocamlc`, version 4.07 or later (tested with OCaml 4.07.1, 4.08.1, 4.14.1, 5.0.0 and 5.4.1). The compiled tool is named `yup.exe` on every system.

### Linux and macOS

Install OCaml and Menhir through [OPAM](https://opam.ocaml.org/), then build from the `src` directory:

    opam install menhir
    cd src
    make

### Windows

The simplest way to compile on Windows is through the [Windows Subsystem for Linux (WSL)](https://learn.microsoft.com/windows/wsl/install): install a Linux distribution such as Ubuntu, then follow the Linux instructions above from the WSL terminal.

OPAM 2.2 and later can also install OCaml natively on Windows; install Menhir with `opam install menhir` and run `make` from the `src` directory.

## Usage

To use the tool, run `yup.exe` on a proof file. By default, the extension for proof files is `.proof`. e.g. from the `src` directory:

    ./yup.exe ../extra/sample_proofs/rev_involution.proof

If every proof in the file is valid, YUP prints `VALIDATION SUCCESSFUL` and returns `0`. If the file contains a `TODO`, it prints `VALIDATION SUCCESSFUL---INCOMPLETE PROOF(S) FOUND` with a warning for each `TODO`, and returns `1`. Otherwise it prints an error message with the position where checking failed, and returns `1`.

YUP warns about function definitions in `Definitions` that it cannot check to have a solution (see the reference manual). To make these errors instead, run `./yup.exe --strict-definitions <file>`.

For examples of the proof syntax, see the sample proofs in [extra/sample_proofs](/extra/sample_proofs). Proof files can use libraries with `Imports:`; the standard library is in [extra/library](/extra/library). For the full language, see the [reference manual](/reference_manual.md).

### Syntax Highlighting

Under [extra](/extra), you can find a syntax highlight mode for notepad++ (`yup-mode.xml`), emacs (`yup-mode.el`), and vim (`yup-detect.vim` and `yup.vim`).

To use the notepad++ mode, import the `.xml` file into notepad++, or place the file in the home path used by notepad++.

To use the emacs mode, add the following into your `.emacs` file:

    (load "<path>/yup-mode.el")
    (add-to-list 'auto-mode-alist '("\\.proof$" . yup-mode))

To use the vim mode, add `yup-detect.vim` to the `~/.vim/ftdetect/` directory (you will need to create this directory if it doesn't already exist). Then add `yup.vim` to the `~/.vim/syntax/` directory (again, you will need to create this directory if it doesn't exist). Finally, make sure you have the line `syntax on` in your `~/.vimrc` file.

**Warning:** Given the way notepad++ modes are created, I recommend using the emacs mode over the notepad++ as the notepad++ mode might not be accurate.

## Documentation

- The [reference manual](/reference_manual.md) describes the proof language.
- The [notes](/notes.pdf) describe how YUP works internally, and give the rules it checks.
- `correctness` contains a Lean 4 formalisation of the rules in the notes, with a proof that they are sound: if the definitions can all be true, the rules cannot prove `Falsity`. To check it, install Lean 4 with [elan](https://lean-lang.org/) and run `lake build` in `correctness`; elan fetches the Lean version pinned in `correctness/lean-toolchain` automatically, and no other libraries are needed. It proves the rules, not the OCaml implementation; see `correctness/README.md` for what is and is not proved.

## Development

### Testing

To check that nothing is broken, run `make test` from the `src` directory. It is the only test to run, takes under a minute, and ends with `ALL TESTS PASSED`, or `FAILED` and what failed. It checks:

1. **Proofs**: runs YUP on every proof in `tests` and in `extra`, and compares the output and exit status with the expected output saved for each test. It prints the differences for any failing test.
2. **Parser messages**: every error state of the parser has an error message.
3. **Random tests** (`tests/random`): substitution, α-equivalence, `equality on`, unification and the checks of patterns are compared with simpler reference versions. `soundness.ml` checks random polymorphic definitions and theorems, and tests that what is accepted is true in a model. They are the same on every run; `make test SEED=<number>` runs others.
4. **The Lean proof** in `correctness`, if Lean is installed: that it compiles without gaps, and that the main theorems and the axioms they use are those in `tests/lean/theorems.expected`. If it is not, the result says that the proof was not checked. The first run takes longer, to compile it.

The test proofs are in:

- `tests/valid`: valid proofs using every proof construct.
- `tests/checker`: proofs that parse but fail checking.
- `tests/strict`: definitions checked with `--strict-definitions`.
- `tests/parse_errors`: hand-written parse errors.
- `tests/parser_states`: one parse error for every error state of the parser, generated by `tests/generate_state_tests.sh`.
- `tests/samples`: the expected outputs for the sample proofs.

After an intended change in output, run `tests/run_tests.sh --update` to save the new outputs, and review them with `git diff`.

### Changing the Grammar

The parser is generated by Menhir from `src/parser/Parser.mly` when compiling, and uses Menhir's runtime library (`menhirLib`), which is installed with Menhir. Parse error messages are written in `src/parser/Parser.messages`, one for each state the parser can fail in.

After changing the grammar:

1. run `make test` from the `src` directory to find parser states that are missing a message, and add them to `Parser.messages`;
2. run `tests/generate_state_tests.sh`, since the parser states will have changed. If you added tokens, add them to its table first, which gives the text written for each token;
3. run `tests/run_tests.sh --update` and review the new outputs with `git diff`.

### Roadmap

Potential additions are listed in [ROADMAP.md](/ROADMAP.md).

### Known Issues

Problems found in released versions, and whether they are fixed, are listed in [ISSUES.md](/ISSUES.md).

### Rebuilding the Notes

To rebuild `notes.pdf` from `notes.tex`, run `pdflatex notes`, `bibtex notes`, then `pdflatex notes` twice.
