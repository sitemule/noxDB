#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# issue0174.sh - nox_WriteStrStmf tags an existing file 1208 and
# reports a file it can not open; the writers set the error; an
# empty array as CSV closes the file
#
# Sets up keep.txt (content, CCSID 277), empty.txt (empty, 277)
# and append.txt (content, 1208), runs ISSUE0174
# (issue0174.rpgle) and checks:
#   - keep.txt: the same object (inode), CCSID 1208, the new
#     content in UTF-8, nothing of the old left
#   - empty.txt (append): CCSID 1208, content
#   - append.txt (append): old content + new, CCSID 1208
#   - new.txt: created in 1208
#   - nox_WriteStrStmf / nox_WriteJsonStmf / nox_WriteXmlStmf /
#     nox_WriteCsvStmf into a folder that does not exist: no
#     crash, nox_Error() *ON, nox_Message() names the file,
#     nox_WriteStrStmf returns *NULL
#   - a file that can be written leaves nox_Error() *OFF
#   - nox_WriteCsvStmf of an empty array: the BOM is on disk
#     while the program still runs (the file was closed)
# Prints a PASS or FAIL line per check, exits with the number
# of failures.
#
#   gmake issues/issue0174.rpgle BIN_LIB=<lib>   (noxdbutf8 folder)
#   issues/issue0174.sh <lib> [<pgmlib>]
# <lib> holds the service program and is put first in the library
# list (default NOXDBUTF8); <pgmlib> holds ISSUE0174 (default <lib>).
# -------------------------------------------------------------
LIB="${1:-NOXDBUTF8}"
PGMLIB="${2:-$LIB}"
PGM="ISSUE0174"
DIR=/tmp/noxdb-issue0174
RES="$DIR/result.json"
failed=0

pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; failed=$((failed + 1)); }
check() { local what="$1"; shift; if "$@"; then pass "$what"; else fail "$what"; fi; }
has() { grep -qF -- "$1" "$RES" 2>/dev/null; }
ccsid_of() { qsh -c "attr '$1' CCSID" </dev/null 2>/dev/null; }
inode_of() { ls -di "$1" 2>/dev/null | awk '{print $1}'; }
hex_of() { od -An -tx1 "$1" 2>/dev/null | tr -d ' \n'; }

rm -rf "$DIR"
mkdir -p "$DIR"
printf 'old content - longer than what is written now - old old old\n' > "$DIR/keep.txt"
setccsid 277 "$DIR/keep.txt"
: > "$DIR/empty.txt"
setccsid 277 "$DIR/empty.txt"
printf 'first' > "$DIR/append.txt"
setccsid 1208 "$DIR/append.txt"
INODE=$(inode_of "$DIR/keep.txt")
check "setup: keep.txt CCSID 277"   [ "$(ccsid_of "$DIR/keep.txt")" = "277" ]

out=$(qsh -c "liblist -af $LIB >/dev/null; system 'CALL $PGMLIB/$PGM'" </dev/null 2>&1)
[ -n "$out" ] && printf '%s\n' "$out"

check "the program ended normally (result written)"  [ -s "$RES" ]
[ -s "$RES" ] && echo "--- $(cat "$RES")"

# 'abc Æ new' in UTF-8
check "keep.txt: the same object"          [ "$(inode_of "$DIR/keep.txt")" = "$INODE" ]
check "keep.txt: CCSID 1208"               [ "$(ccsid_of "$DIR/keep.txt")" = "1208" ]
check "keep.txt: content in UTF-8"         [ "$(hex_of "$DIR/keep.txt")" = "61626320c386206e6577" ]
check "keep.txt: returned the data"        has '"keep_ret":true'
check "empty.txt (append): CCSID 1208"     [ "$(ccsid_of "$DIR/empty.txt")" = "1208" ]
check "empty.txt (append): content"        [ "$(cat "$DIR/empty.txt")" = "abc" ]
check "append.txt: appended"               [ "$(cat "$DIR/append.txt")" = "first more" ]
check "append.txt: CCSID 1208"             [ "$(ccsid_of "$DIR/append.txt")" = "1208" ]
check "new.txt: CCSID 1208"                [ "$(ccsid_of "$DIR/new.txt")" = "1208" ]
check "new.txt: content"                   [ "$(cat "$DIR/new.txt")" = "abc" ]

check "WriteStrStmf, missing folder: *NULL returned"  has '"str_ret":false'
for w in str:txt json:json xml:xml csv:csv; do
    n=${w%%:*}; ext=${w##*:}
    check "$n writer, missing folder: error *ON"       has "\"${n}_error\":true"
    check "$n writer, missing folder: message names the file" \
        has "\"${n}_message\":\"File $DIR/no-such-folder/x.$ext not open:"
done
check "a file that can be written: error *OFF"         has '"ok_error":false'
check "ok.json written"                                [ -s "$DIR/ok.json" ]

check "empty array as CSV: file closed, BOM readable while the program ran" \
    has '"emptycsv_bytes":3'

echo "issue0174: $failed failed"
exit "$failed"
