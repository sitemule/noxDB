#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# issue0175.sh - nox_CopyValue copies the value at the source
# name, every time
#
# Runs ISSUE0175 (issue0175.rpgle), which copies two values 100
# times and counts the copies that were not the value, and copies
# a node without a source name. Prints a PASS or FAIL line per
# check, exits with the number of failures.
#
#   gmake issues/issue0175.rpgle BIN_LIB=<lib>   (noxdbutf8 folder)
#   issues/issue0175.sh <lib> [<pgmlib>]
# <lib> holds the service program and is put first in the library
# list (default NOXDBUTF8); <pgmlib> holds ISSUE0175 (default <lib>).
# -------------------------------------------------------------
LIB="${1:-NOXDBUTF8}"
PGMLIB="${2:-$LIB}"
PGM="ISSUE0175"
DIR=/tmp/noxdb-issue0175
OUT="$DIR/out.json"
failed=0

pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; failed=$((failed + 1)); }
has() { if grep -qF -- "$2" "$OUT" 2>/dev/null; then pass "$1: $2"; else fail "$1: $2"; fi; }

rm -rf "$DIR"
mkdir -p "$DIR"

out=$(qsh -c "liblist -af $LIB >/dev/null; system 'CALL $PGMLIB/$PGM'" </dev/null 2>&1)
[ -n "$out" ] && printf '%s\n' "$out"
[ -s "$OUT" ] && echo "--- $(cat "$OUT")"

has "the program ran all loops"            '"loops":100'
has "every copy was the value"             '"wrong":0'
has "no source name: the node itself"      '"whole":"y"'

echo "issue0175: $failed failed"
exit "$failed"
