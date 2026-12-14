#!/bin/sh
# Random tests of the parts of the checker that the Lean proof does not cover.
# Not part of 'make test'; they take about 10 seconds.
#
#   alpha_equivalence.ml    substitution, free variables and alpha-equivalence (AlphaEquivalence.ml),
#                           compared with a de Bruijn version
#   congruence_closure.ml   'equality on' (CongruenceClosure.ml), compared with a naive congruence closure
#
# usage: tests/random/run.sh [seed]
# Build YUP first (make in src). Programs are compiled in a temporary directory.

cd "$(dirname "$0")" || exit 1
SRC=../../src
if [ ! -f "$SRC/AlphaEquivalence.cmo" ]; then echo "cannot find the compiled modules, run make in src first"; exit 1; fi
SEED=${1:-2026}
MENHIRLIB=$(menhir --suggest-menhirLib)
BUILD=$(mktemp -d) || exit 1
trap 'rm -rf "$BUILD"' EXIT
MODULES="$SRC/AbstractSyntax.cmo $SRC/StringFormats.cmo $SRC/Helper.cmo $SRC/AlphaEquivalence.cmo $SRC/CongruenceClosure.cmo"

status=0
for t in alpha_equivalence congruence_closure; do
    cp $t.ml "$BUILD/" &&
    ocamlc -I "$SRC" -I "$SRC/parser" -I "$BUILD" -c "$BUILD/$t.ml" &&
    ocamlc -I "$MENHIRLIB" menhirLib.cma $MODULES "$BUILD/$t.cmo" -o "$BUILD/$t.exe" || exit 1
    echo "$t (seed $SEED):"
    "$BUILD/$t.exe" "$SEED" || status=1
done
exit $status
