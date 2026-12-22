#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# issue0173.sh - json_writeJsonStmf writes the right [ ] { } " in
# every target CCSID
#
# Runs ISSUE0173 (issue0173.rpgle), which writes the same document
# in 1208 (with and without BOM), 1252, 37, 277 and 500, and in
# 1252 and 277 after json_setDelimitersByCcsid(37). Converts every
# file back to UTF-8 and compares it with the document; checks the
# CCSID tag and the BOM. Prints a PASS or FAIL line per check,
# exits with the number of failures.
#
#   cd issues; gmake SRC=issue0173.rpgle BIN_LIB=<lib>
#   issues/issue0173.sh <lib> [<pgmlib>]
# <lib> holds the service program and is put first in the library
# list (default NOXDB); <pgmlib> holds ISSUE0173 (default <lib>).
# -------------------------------------------------------------
LIB="${1:-NOXDB}"
PGMLIB="${2:-$LIB}"
PGM="ISSUE0173"
DIR=/tmp/noxdb-issue0173
EXPECTED='{"name":"abc","n":1,"list":[{}]}'
failed=0

pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; failed=$((failed + 1)); }
check() { local what="$1"; shift; if "$@"; then pass "$what"; else fail "$what"; fi; }

ccsid_of() { qsh -c "attr '$1' CCSID" </dev/null 2>/dev/null; }
bom_of() { head -c 3 "$1" | od -An -tx1 | tr -d ' \n'; }

rm -rf "$DIR"
mkdir -p "$DIR"

out=$(qsh -c "liblist -af $LIB >/dev/null; system 'CALL $PGMLIB/$PGM'" </dev/null 2>&1)
[ -n "$out" ] && printf '%s\n' "$out"

# written <file> <ccsid> <iconv codeset>: the file in UTF-8 is exactly the document
written() {
    local f="$DIR/$1" ccsid="$2" cs="$3" text
    if [ "$cs" = "UTF-8" ]; then
        if [ "$(bom_of "$f")" = "efbbbf" ]; then
            text=$(tail -c +4 "$f" 2>/dev/null)
        else
            text=$(cat "$f" 2>/dev/null)
        fi
    else
        text=$(iconv -f "$cs" -t UTF-8 "$f" 2>/dev/null)
    fi
    check "$1: CCSID $ccsid"            [ "$(ccsid_of "$f")" = "$ccsid" ]
    if [ "$text" = "$EXPECTED" ]; then
        pass "$1: $text"
    else
        fail "$1: '$text' - expected '$EXPECTED'"
    fi
}

written w1208.json    1208 UTF-8
written w1208bom.json 1208 UTF-8
written w1252.json    1252 IBM-1252
written w37.json        37 IBM-037
written w277.json      277 IBM-277
written w500.json      500 IBM-500
written d1252.json    1252 IBM-1252
written d277.json      277 IBM-277

check "w1208bom.json: BOM written"  [ "$(bom_of "$DIR/w1208bom.json")" = "efbbbf" ]
check "w1208.json: no BOM"          [ "$(bom_of "$DIR/w1208.json")" != "efbbbf" ]

echo "issue0173: $failed failed"
exit "$failed"
