#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# issue0172.sh - nox_SetFixedStr; nox_SetStr, copy and merge
# keep values as they are
#
# Runs ISSUE0172 (issue0172.rpgle), which builds a document with
# nox_SetStr, nox_SetFixedStr, nox_CopyValue, nox_MergeObjects and
# nox_SetEval and writes it in CCSID 1208, and checks every value
# in it. Prints a PASS or FAIL line per check, exits
# with the number of failures.
#
#   gmake issues/issue0172.rpgle BIN_LIB=<lib>   (noxdbutf8 folder)
#   issues/issue0172.sh <lib> [<pgmlib>]
# <lib> holds the service program and is put first in the library
# list (default NOXDBUTF8); <pgmlib> holds ISSUE0172 (default <lib>).
# -------------------------------------------------------------
LIB="${1:-NOXDBUTF8}"
PGMLIB="${2:-$LIB}"
PGM="ISSUE0172"
DIR=/tmp/noxdb-issue0172
OUT="$DIR/out.json"
failed=0

pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; failed=$((failed + 1)); }
# has <what> <text>: the JSON written holds exactly <text>
has() { if grep -qF -- "$2" "$OUT" 2>/dev/null; then pass "$1: $2"; else fail "$1: $2"; fi; }

rm -rf "$DIR"
mkdir -p "$DIR"

out=$(qsh -c "liblist -af $LIB >/dev/null; system 'CALL $PGMLIB/$PGM'" </dev/null 2>&1)
[ -n "$out" ] && printf '%s\n' "$out"

if [ ! -s "$OUT" ]; then
    fail "no document written ($OUT)"
    echo "issue0172: $failed failed"
    exit "$failed"
fi
echo "--- $(cat "$OUT")"

# nox_SetStr: as given
has "SetStr LF"                '"lf":"line1\n"'
has "SetStr CR LF"             '"crlf":"line1\r\n"'
has "SetStr tab"               '"tab":"x\t"'
has "SetStr blanks kept"       '"blank":"x  "'
has "SetStr char(10) as given" '"fixstr":"abc       "'

# nox_SetFixedStr
has "SetFixedStr char(10)"     '"fixed":"abc"'
has "SetFixedStr LF kept"      '"fixedlf":"abc\n"'
has "SetFixedStr tab kept"     '"fixedtab":"abc\t"'
has "SetFixedStr all blanks"   '"fixedall":""'
has "SetFixedStr nullIf"       '"fixednul":null'
has "SetFixedStr varchar"      '"fixedvar":"abc"'
has "caller's value unchanged" '"fixedvarlen":"6"'

# Copy and merge keep the value as it is in the tree
has "CopyValue LF"             '"copylf":"a\n"'
has "CopyValue tab"            '"copytab":"b\t"'
has "CopyValue blanks"         '"copyblank":"c  "'
has "MergeObjects"             '"merged":{"lf":"a\n","tab":"b\t","blank":"c  "}'
has "SetEval"                  '"evald":{"lf":"a\n","tab":"b\t","blank":"c  "}'

echo "issue0172: $failed failed"
exit "$failed"
