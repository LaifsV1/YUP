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
#   valid/*.proof                    valid proofs using every proof construct
#   checker/*.proof                  proofs that parse but fail checking
#   parse_errors/*.proof             hand-written parse errors
#   parser_states/*.proof            one parse error per parser error state, made by generate_state_tests.sh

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

run_one () {
  proof=$1; expected=$2
  { $RUN "$YUP" "$proof" 2>&1; echo "exit: $?"; } > "$actual_file"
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
  run_one "$proof" "samples/$(basename "$proof" .proof).expected"
done
for proof in valid/*.proof checker/*.proof parse_errors/*.proof parser_states/*.proof; do
  run_one "$proof" "${proof%.proof}.expected"
done

if [ $update = 1 ]; then echo "expected outputs updated, review them with 'git diff'"; exit 0; fi
echo "$pass passed, $fail failed"
if [ $fail -gt 0 ]; then exit 1; fi
exit 0
