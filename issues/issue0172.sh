#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# issue0172.sh - values are trimmed of blanks only, copy and
# merge keep them as they are, json_setFixedStr
#
# Runs ISSUE0172 (issue0172.rpgle), which builds a document with
# json_setStr, json_setFixedStr, json_copyValue, json_merge and
# json_setValue(json_EVAL) and writes it in CCSID 1208, and checks
# every value in it. Prints a PASS or FAIL line per check, exits
# with the number of failures.
#
#   cd issues; gmake SRC=issue0172.rpgle BIN_LIB=<lib>
#   issues/issue0172.sh <lib> [<pgmlib>]
# <lib> holds the service program and is put first in the library
# list (default NOXDB); <pgmlib> holds ISSUE0172 (default <lib>).
# -------------------------------------------------------------
LIB="${1:-NOXDB}"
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

# Set time: a trailing LF, CR LF or tab survives json_setStr, blanks go
has "setStr LF"                '"lf":"line1\n"'
has "setStr CR LF"             '"crlf":"line1\r\n"'
has "setStr tab"               '"tab":"x\t"'
has "setStr LF then blanks"    '"lfblk":"line1\n"'
has "setStr blanks removed"    '"blank":"x"'
has "setStr char(10)"          '"fixstr":"abc"'

# json_setFixedStr
has "setFixedStr char(10)"     '"fixed":"abc"'
has "setFixedStr LF kept"      '"fixedlf":"abc\n"'
has "setFixedStr tab kept"     '"fixedtab":"abc\t"'
has "setFixedStr all blanks"   '"fixedall":""'
has "setFixedStr nullIf"       '"fixednul":null'

# Copy and merge keep the value as it is in the tree
has "copyValue LF"             '"copylf":"a\n"'
has "copyValue tab"            '"copytab":"b\t"'
has "copyValue blanks"         '"copyblank":"c  "'
has "merge"                    '"merged":{"lf":"a\n","tab":"b\t","blank":"c  "}'
has "setValue json_EVAL"       '"evald":{"lf":"a\n","tab":"b\t","blank":"c  "}'

echo "issue0172: $failed failed"
exit "$failed"
