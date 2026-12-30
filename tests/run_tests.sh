#!/bin/sh
# The test of YUP: everything that is checked automatically, with one result at the end.
# author: Yu-Yang Lin
#
# usage: make test (in src), which compiles YUP first
#        tests/run_tests.sh --update   only overwrite the expected outputs of part 1 with the current outputs,
#                                      use this after an intended change and review the changes with 'git diff'
#
# All parts run, also when an earlier one fails:
#   1. proofs: runs YUP on every test proof and compares its output (and exit status) with the expected output
#   2. parser messages: every error state of the parser has a message in ../src/parser/Parser.messages
#   3. random tests, in random/, always the same ones; 'make test SEED=<number>' runs others
#   4. the Lean proof of the rules, in ../correctness; if Lean is not installed, the result says it was not checked
#
# Proofs:
#   ../extra/sample_proofs/*.proof   sample proofs, expected outputs in samples/
#   ../extra/library/*.proof         the standard library, expected outputs in library/
#   valid/*.proof                    valid proofs using every proof construct
#   checker/*.proof                  proofs that parse but fail checking
#   parse_errors/*.proof             hand-written parse errors
#   parser_states/*.proof            one parse error per parser error state, made by generate_state_tests.sh
#   imports/*.proof, imports/*/*.proof  files importing libraries, and the libraries they import
#   strict/*.proof                   definitions checked with --strict-definitions
#   own_library/*.proof              libraries of one's own with the name of a standard one, and YUP behind a link
#   arguments/*.expected             command-line arguments other than one proof file, --strict-definitions,
#                                    a library that is a folder, and YUP started through a symbolic link

cd "$(dirname "$0")" || exit 1
YUP=../src/yup.exe
# compiles first, so that the current source is tested
if ! make -s -C ../src > /dev/null; then echo "FAILED: YUP does not compile"; exit 1; fi

update=0
if [ "$1" = "--update" ]; then update=1; fi

# stop proofs that make the tool hang, if 'timeout' is available
if command -v timeout >/dev/null 2>&1; then RUN="timeout 10"; RUN_RANDOM="timeout 300"; else RUN=""; RUN_RANDOM=""; fi

pass=0; fail=0; failed=""
BUILD=$(mktemp -d) || exit 1
trap 'rm -rf "$BUILD"' EXIT
actual_file=$BUILD/actual
bad=""; unchecked=""      # the parts that failed, and those that could not run

# usage: run_one <name> <expected output file> <arguments to yup.exe>...
run_one () {
  proof=$1; expected=$2; shift 2
  $RUN "$YUP" "$@" > "$actual_file" 2>&1; status=$?
  echo "exit: $status" >> "$actual_file"
  echo "$expected" >> "$BUILD/used"
  if [ $status -ge 124 ]; then
    fail=$((fail+1))
    echo "[FAIL] $proof : stopped, it took too long or crashed (exit $status)"
  elif [ $update = 1 ]; then
    cp "$actual_file" "$expected"
  elif [ ! -f "$expected" ]; then
    fail=$((fail+1)); failed="$failed $proof"
    echo "[FAIL] $proof : no expected output, run with --update to create it"
  elif cmp -s "$expected" "$actual_file"; then
    pass=$((pass+1))
  else
    fail=$((fail+1)); failed="$failed $proof"
    echo "[FAIL] $proof"
    diff "$expected" "$actual_file" | head -20
  fi
}

for proof in ../extra/sample_proofs/*.proof; do
  run_one "$proof" "samples/$(basename "$proof" .proof).expected" "$proof"
done
mkdir -p library
for proof in ../extra/library/*.proof; do
  run_one "$proof" "library/$(basename "$proof" .proof).expected" "$proof"
done
for proof in valid/*.proof checker/*.proof parse_errors/*.proof parser_states/*.proof imports/*.proof imports/*/*.proof; do
  run_one "$proof" "${proof%.proof}.expected" "$proof"
done
for proof in strict/*.proof; do
  run_one "$proof" "${proof%.proof}.expected" --strict-definitions "$proof"
done
mkdir -p arguments
run_one "no arguments"       arguments/no_arguments.expected
run_one "two proof files"    arguments/two_files.expected valid/constructs.proof checker/nil_as_function.proof
run_one "--version"          arguments/version.expected --version
run_one "missing proof file" arguments/missing_file.expected arguments/does_not_exist.proof
run_one "a library that is a folder" arguments/import_folder.expected arguments/import_folder.proof
real=$YUP; YUP=$BUILD/yup.exe; ln -s "$(pwd)/$real" "$YUP"
run_one "started through a symbolic link" arguments/symbolic_link.expected imports/uses_standard_library.proof
YUP=$real
# YUP started through a link to its folder, with a library of the same name as one of YUP in a folder of the same name
mkdir -p "$BUILD/own/extra/library"; ln -s "$(pwd)/../src" "$BUILD/own/bin"; cp own_library/*.proof "$BUILD/own/extra/library/"
here=$(pwd); YUP=$here/own_library/run.sh; export BUILD
run_one "own library with the name of a standard one" own_library/uses_both.expected extra/library/uses_both.proof
run_one "own library that declares what a standard one declares" own_library/declared_twice.expected extra/library/declared_twice.proof
YUP=$real
run_one "--strict-definitions, checked"   arguments/strict_checked.expected --strict-definitions valid/def_checked.proof
run_one "--strict-definitions, unchecked" arguments/strict_unchecked.expected --strict-definitions valid/def_not_smaller.proof
run_one "--strict-definitions, missing case" arguments/strict_missing_case.expected --strict-definitions valid/def_not_exhaustive.proof
run_one "--strict-definitions, open type" arguments/strict_open_type.expected --strict-definitions valid/def_open_type.proof
run_one "--strict-definitions, polymorphic recursion" arguments/strict_poly_recursion.expected --strict-definitions valid/def_poly_recursion.proof
run_one "--strict-definitions, shadowed binder" arguments/strict_shadowed_binder.expected --strict-definitions valid/def_shadowed_binder.proof
run_one "--strict-definitions, instance overlap" arguments/strict_instance_overlap.expected --strict-definitions valid/def_instance_overlap.proof
run_one "--strict-definitions, instance without overlap" arguments/strict_instance_no_overlap.expected --strict-definitions valid/def_instance_no_overlap.proof

# a deleted test: fewer proofs than there were
total=$(wc -l < "$BUILD/used" | tr -d ' ')
if [ $update = 1 ]; then echo "$total" > number_of_proofs
elif [ "$total" != "$(cat number_of_proofs)" ]; then
  fail=$((fail+1))
  echo "[FAIL] there are $total proofs, and there were $(cat number_of_proofs): run with --update if this is intended"
fi

# an expected output that no test uses: its proof was deleted or renamed
for expected in */*.expected imports/*/*.expected; do
  if [ "$expected" != lean/theorems.expected ] && ! grep -qxF "$expected" "$BUILD/used"; then
    fail=$((fail+1)); echo "[FAIL] $expected : its test is missing"
  fi
done

if [ $update = 1 ]; then
  if [ $fail -gt 0 ]; then echo "$fail expected outputs were not updated, see above"; exit 1; fi
  echo "expected outputs updated, review them with 'git diff'"; exit 0
fi
echo "proofs: $pass passed, $fail failed"
if [ $fail -gt 0 ]; then bad="$bad, proofs"; fi

# 2. parser messages
SRC=../src
if menhir --list-errors $SRC/parser/Parser.mly > "$BUILD/all.messages" 2> "$BUILD/log" &&
   menhir --compare-errors "$BUILD/all.messages" --compare-errors $SRC/parser/Parser.messages $SRC/parser/Parser.mly >> "$BUILD/log" 2>&1
then echo "parser messages: passed"
else cat "$BUILD/log"; echo "parser messages: FAILED"; bad="$bad, parser messages"; fi

# 3. random tests, at the same time
SEED=${SEED:-2026}
MENHIRLIB=$(menhir --suggest-menhirLib)
MODULES="$SRC/AbstractSyntax.cmo $SRC/StringFormats.cmo $SRC/Helper.cmo $SRC/Types.cmo $SRC/AlphaEquivalence.cmo $SRC/CongruenceClosure.cmo $SRC/Checker.cmo $SRC/Definitions.cmo"
random_test () {
  cp "random/$1.ml" "$BUILD/" &&
  ocamlc -I $SRC -I $SRC/parser -I "$BUILD" -c "$BUILD/$1.ml" &&
  ocamlc -I "$MENHIRLIB" menhirLib.cma $MODULES "$BUILD/$1.cmo" -o "$BUILD/$1.exe" &&
  $RUN_RANDOM "$BUILD/$1.exe" "$SEED" && touch "$BUILD/$1.passed"
}
RANDOM_TESTS="alpha_equivalence congruence_closure soundness patterns"
for t in $RANDOM_TESTS; do random_test $t > "$BUILD/$t.log" 2>&1 & done
wait
for t in $RANDOM_TESTS; do
  if [ -f "$BUILD/$t.passed" ]; then echo "random $t: passed ($(tail -n 1 "$BUILD/$t.log"))"
  else cat "$BUILD/$t.log"; echo "random $t (seed $SEED): FAILED"; bad="$bad, random $t"; fi
done

# 4. the Lean proof: it compiles, without a gap ('sorry', a warning), every file is part of it, and the main
#    theorems, the rules they are about, and the axioms of all theorems are those in lean/theorems.expected
lean_proof () {
  cd ../correctness || return 1
  for f in YUP/*.lean; do
    name=$(basename "$f" .lean)
    if [ "$name" != Spike ] && ! grep -qx "import YUP.$name" YUP.lean; then echo "$f is not imported in YUP.lean"; return 1; fi
  done
  lake build && lake env lean ../tests/lean/theorems.lean > "$BUILD/theorems" 2>&1
  if ! cmp -s "$BUILD/theorems" ../tests/lean/theorems.expected; then
    echo "the main theorems, the rules or the axioms changed:"; diff ../tests/lean/theorems.expected "$BUILD/theorems"; return 1
  fi
}
if ! command -v lake >/dev/null 2>&1; then
  echo "Lean proof: NOT CHECKED, Lean is not installed"; unchecked=" (the Lean proof was not checked)"
elif (lean_proof) > "$BUILD/lean.log" 2>&1 && ! grep -q "sorry" "$BUILD/lean.log"; then
  echo "Lean proof: passed"
else cat "$BUILD/lean.log"; echo "Lean proof: FAILED"; bad="$bad, Lean proof"; fi

echo
if [ -n "$bad" ]; then echo "FAILED: ${bad#, }$unchecked"; exit 1; fi
echo "ALL TESTS PASSED$unchecked"
