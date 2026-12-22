#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# issue0171.sh - writing an existing stream file keeps the object
#
# Sets up stream files in CCSID 277 with a private authority
# (QUSER *RX) and *PUBLIC *EXCLUDE, and a symbolic link, runs
# ISSUE0171 (issue0171.rpgle), which writes them with the JSON,
# XML and CSV writers in another CCSID, and checks:
#   - the same object (inode), owner and authorities as before
#   - the new CCSID, the new content, nothing of the old left
#   - the symbolic link is still a link
#   - new files are created in the CCSID asked for
#   - a BOM when asked for, none when not
# Prints a PASS or FAIL line per check, exits with the number
# of failures.
#
#   gmake issues/issue0171.rpgle BIN_LIB=<lib>   (noxdbutf8 folder)
#   issues/issue0171.sh <lib> [<pgmlib>]
# <lib> holds the service program and is put first in the library
# list (default NOXDBUTF8); <pgmlib> holds ISSUE0171 (default <lib>) -
# to run the test against another build of noxDB.
# -------------------------------------------------------------
LIB="${1:-NOXDBUTF8}"
PGMLIB="${2:-$LIB}"
PGM="ISSUE0171"
DIR=/tmp/noxdb-issue0171
failed=0

pass() { echo "PASS $*"; }
fail() { echo "FAIL $*"; failed=$((failed + 1)); }
check() { local what="$1"; shift; if "$@"; then pass "$what"; else fail "$what"; fi; }

ccsid_of() { qsh -c "attr '$1' CCSID" </dev/null 2>/dev/null; }
inode_of() { ls -di "$1" 2>/dev/null | awk '{print $1}'; }
owner_of() { ls -ld "$1" 2>/dev/null | awk '{print $3}'; }
privs_of() {
    qsh -c "db2 \"select authorization_name concat ' ' concat data_authority from table(qsys2.ifs_object_privileges('$1')) x order by 1\"" \
        </dev/null 2>&1 | grep -E '^[A-Z*][A-Z0-9_*]* +\*'
}
bom_of() { head -c 3 "$1" | od -An -tx1 | tr -d ' \n'; }

OLD='old content - longer than what is written now - old old old old old'

# An existing file the way an administrator set it up
make_file() {
    local f="$DIR/$1"
    printf '%s\n' "$OLD" > "$f"
    setccsid 277 "$f"
    system "CHGAUT OBJ('$f') USER(QUSER) DTAAUT(*RX) OBJAUT(*NONE)" </dev/null >/dev/null
    system "CHGAUT OBJ('$f') USER(*PUBLIC) DTAAUT(*EXCLUDE) OBJAUT(*NONE)" </dev/null >/dev/null
}

declare -A INODE OWNER PRIVS

rm -rf "$DIR"
mkdir -p "$DIR"
for f in keep.json keepbom.json target.json keep.xml keep.csv; do
    make_file "$f"
    INODE[$f]=$(inode_of "$DIR/$f")
    OWNER[$f]=$(owner_of "$DIR/$f")
    PRIVS[$f]=$(privs_of "$DIR/$f")
done
ln -s "$DIR/target.json" "$DIR/link.json"

# The setup itself must be right, or the checks below prove nothing
check "setup: private authority and *PUBLIC *EXCLUDE" \
    bash -c "printf '%s\n' \"${PRIVS[keep.json]}\" | grep -qE '^QUSER +\*RX' && printf '%s\n' \"${PRIVS[keep.json]}\" | grep -qE '^\*PUBLIC +\*EXCLUDE'"
check "setup: CCSID 277" [ "$(ccsid_of "$DIR/keep.json")" = "277" ]

out=$(qsh -c "liblist -af $LIB >/dev/null; system 'CALL $PGMLIB/$PGM'" </dev/null 2>&1)
[ -n "$out" ] && printf '%s\n' "$out"

# Files that existed: same object, same owner and authorities, new CCSID and content
kept() {
    local f="$1" ccsid="$2" path="$DIR/$1"
    check "$f: the same object (inode ${INODE[$f]})"   [ "$(inode_of "$path")" = "${INODE[$f]}" ]
    check "$f: owner kept (${OWNER[$f]})"             [ "$(owner_of "$path")" = "${OWNER[$f]}" ]
    check "$f: authorities kept"                      [ "$(privs_of "$path")" = "${PRIVS[$f]}" ]
    check "$f: CCSID $ccsid"                          [ "$(ccsid_of "$path")" = "$ccsid" ]
    check "$f: new content written"                   grep -q abc "$path"
    check "$f: nothing of the old content left"       bash -c "! grep -q old '$path'"
}
kept keep.json    1252
kept keepbom.json 1208
kept target.json  1208
kept keep.xml     1252
kept keep.csv     1252

check "link.json: still a symbolic link"      [ -L "$DIR/link.json" ]
check "keepbom.json: BOM written"             [ "$(bom_of "$DIR/keepbom.json")" = "efbbbf" ]
check "target.json: no BOM"                   [ "$(bom_of "$DIR/target.json")" != "efbbbf" ]

# New files
check "newbom.json: created in CCSID 1208"    [ "$(ccsid_of "$DIR/newbom.json")" = "1208" ]
check "newbom.json: BOM written"              [ "$(bom_of "$DIR/newbom.json")" = "efbbbf" ]
check "new.json: created in CCSID 1208"       [ "$(ccsid_of "$DIR/new.json")" = "1208" ]
check "new.json: no BOM"                      [ "$(bom_of "$DIR/new.json")" != "efbbbf" ]
check "new.json: content"                     grep -q abc "$DIR/new.json"
check "new.xml: created in CCSID 1252"        [ "$(ccsid_of "$DIR/new.xml")" = "1252" ]
check "new.xml: content"                      grep -q abc "$DIR/new.xml"
# The CSV writer creates a file with fopen's codepage keyword (unchanged):
# codepage 1252 gives CCSID 5348 (1252 with the euro sign)
check "new.csv: created in CCSID 5348"        [ "$(ccsid_of "$DIR/new.csv")" = "5348" ]
check "new.csv: content"                      grep -q abc "$DIR/new.csv"

echo "issue0171: $failed failed"
exit "$failed"
