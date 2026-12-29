#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# issue0180.sh - jx_GetNodeValueStr of a node without a value
# gives the default. Runs ISSUE0180 (issue0180.rpgle). Prints a
# PASS or FAIL line per check, exits with the number of failures.
#
#   cd issues; gmake SRC=issue0180.rpgle BIN_LIB=<lib>
#   issues/issue0180.sh <lib> [<pgmlib>]
# -------------------------------------------------------------
LIB="${1:-NOXDB}"
PGMLIB="${2:-$LIB}"
DIR=/tmp/noxdb-issue0180
RES="$DIR/result.json"
failed=0
check() { if grep -qF -- "$2" "$RES" 2>/dev/null; then echo "PASS $1"; else echo "FAIL $1"; failed=$((failed + 1)); fi; }

rm -rf "$DIR"; mkdir -p "$DIR"
out=$(qsh -c "liblist -af $LIB >/dev/null; system 'CALL $PGMLIB/ISSUE0180'" </dev/null 2>&1)
[ -n "$out" ] && printf '%s\n' "$out"
[ -s "$RES" ] && echo "--- $(cat "$RES")"

for n in empty short comment missing; do
    check "$n: the default"                    "\"$n\":\"dft\""
    check "$n, no default given: empty"        "\"${n}_nodft\":\"()\""
done
check "an element with a value: the value"     '"full":"abc"'
check "the same, no default given"             '"full_nodft":"(abc)"'

echo "issue0180: $failed failed"
exit "$failed"
