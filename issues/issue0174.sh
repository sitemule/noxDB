#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# issue0174.sh - a stream file that can not be opened sets the
# error; an empty array as CSV closes the file
#
# Runs ISSUE0174 (issue0174.rpgle) and checks:
#   - json_writeJsonStmf / xml_writeXmlStmf / json_writeCsvStmf
#     into a folder that does not exist: no crash, json_error()
#     *ON, json_message() names the file
#   - a file that can be written leaves json_error() *OFF
#   - json_writeCsvStmf of an empty array: the BOM is on disk
#     while the program still runs (the file was closed)
# Prints a PASS or FAIL line per check, exits with the number
# of failures.
#
#   cd issues; gmake SRC=issue0174.rpgle BIN_LIB=<lib>
#   issues/issue0174.sh <lib> [<pgmlib>]
# <lib> holds the service program and is put first in the library
# list (default NOXDB); <pgmlib> holds ISSUE0174 (default <lib>).
# -------------------------------------------------------------
LIB="${1:-NOXDB}"
PGMLIB="${2:-$LIB}"
PGM="ISSUE0174"
DIR=/tmp/noxdb-issue0174
RES="$DIR/result.json"
failed=0

pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; failed=$((failed + 1)); }
check() { local what="$1"; shift; if "$@"; then pass "$what"; else fail "$what"; fi; }
has() { grep -qF -- "$1" "$RES" 2>/dev/null; }

rm -rf "$DIR"
mkdir -p "$DIR"

out=$(qsh -c "liblist -af $LIB >/dev/null; system 'CALL $PGMLIB/$PGM'" </dev/null 2>&1)
[ -n "$out" ] && printf '%s\n' "$out"

check "the program ended normally (result written)"  [ -s "$RES" ]
[ -s "$RES" ] && echo "--- $(cat "$RES")"

for w in json xml csv; do
    check "$w writer, missing folder: error *ON"       has "\"${w}_error\":true"
    check "$w writer, missing folder: message names the file" \
        has "\"${w}_message\":\"File $DIR/no-such-folder/x.$w not open:"
done
check "a file that can be written: error *OFF"         has '"ok_error":false'
check "ok.json written"                                [ -s "$DIR/ok.json" ]

check "empty array as CSV: file closed, BOM readable while the program ran" \
    has '"emptycsv_bytes":3'

echo "issue0174: $failed failed"
exit "$failed"
