#!/bin/sh
# Runs YUP on every test proof and compares its output (and exit status) with the expected output.
# author: Yu-Yang Lin
#
# usage: tests/run_tests.sh [--update]
#   --update   overwrite the expected outputs with the current outputs,
#              use this after an intended change and review the changes with 'git diff'
#
# Tests:
#   ../extra/sample_proofs/*.proof   sample proofs, expected outputs in samples/
#   ../extra/library/*.proof         the standard library, expected outputs in library/
#   valid/*.proof                    valid proofs using every proof construct
#   checker/*.proof                  proofs that parse but fail checking
#   parse_errors/*.proof             hand-written parse errors
#   parser_states/*.proof            one parse error per parser error state, made by generate_state_tests.sh
#   imports/*.proof, imports/*/*.proof  files importing libraries, and the libraries they import
#   arguments/*.expected             command-line arguments other than one proof file, and --strict-definitions

cd "$(dirname "$0")" || exit 1
YUP=../src/yup.exe
if [ ! -x "$YUP" ]; then echo "cannot find $YUP, run make in src first"; exit 1; fi

update=0
if [ "$1" = "--update" ]; then update=1; fi

# stop proofs that make the tool hang, if 'timeout' is available
if command -v timeout >/dev/null 2>&1; then RUN="timeout 10"; else RUN=""; fi

pass=0; fail=0; failed=""
actual_file=$(mktemp) || exit 1
trap 'rm -f "$actual_file"' EXIT

# usage: run_one <name> <expected output file> <arguments to yup.exe>...
run_one () {
  proof=$1; expected=$2; shift 2
  { $RUN "$YUP" "$@" 2>&1; echo "exit: $?"; } > "$actual_file"
  if [ $update = 1 ]; then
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
mkdir -p arguments
run_one "no arguments"       arguments/no_arguments.expected
run_one "two proof files"    arguments/two_files.expected valid/constructs.proof checker/nil_as_function.proof
run_one "--version"          arguments/version.expected --version
run_one "missing proof file" arguments/missing_file.expected arguments/does_not_exist.proof
run_one "--strict-definitions, checked"   arguments/strict_checked.expected --strict-definitions valid/def_checked.proof
run_one "--strict-definitions, unchecked" arguments/strict_unchecked.expected --strict-definitions valid/def_not_smaller.proof
run_one "--strict-definitions, missing case" arguments/strict_missing_case.expected --strict-definitions valid/def_not_exhaustive.proof
run_one "--strict-definitions, open type" arguments/strict_open_type.expected --strict-definitions valid/def_open_type.proof
run_one "--strict-definitions, polymorphic recursion" arguments/strict_poly_recursion.expected --strict-definitions valid/def_poly_recursion.proof
run_one "--strict-definitions, shadowed binder" arguments/strict_shadowed_binder.expected --strict-definitions valid/def_shadowed_binder.proof
run_one "--strict-definitions, instance overlap" arguments/strict_instance_overlap.expected --strict-definitions valid/def_instance_overlap.proof
run_one "--strict-definitions, instance without overlap" arguments/strict_instance_no_overlap.expected --strict-definitions valid/def_instance_no_overlap.proof

if [ $update = 1 ]; then echo "expected outputs updated, review them with 'git diff'"; exit 0; fi
echo "$pass passed, $fail failed"
if [ $fail -gt 0 ]; then exit 1; fi
exit 0
