#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# issue0161.sh - long column values are read whole
#
# Runs ISSUE0161 (issue0161.rpgle) in a new job, once with the
# normal and once with the debug heap, and shows its PASS and FAIL
# lines. Exits with the number of failures.
#
#   cd issues; gmake SRC=issue0161.rpgle BIN_LIB=<lib>
#   issues/issue0161.sh <lib> [<pgmlib>]
# <lib> holds the service program and is put first in the library
# list (default NOXDB); <pgmlib> holds ISSUE0161 (default <lib>).
# -------------------------------------------------------------
LIB="${1:-NOXDB}"
PGMLIB="${2:-$LIB}"
failed=0

run() {
    local heap="$1" setup="$2" out
    out=$(qsh -c "liblist -af $LIB >/dev/null; $setup /QSYS.LIB/$PGMLIB.LIB/ISSUE0161.PGM" </dev/null 2>&1)
    printf '%s\n' "$out" | grep -E '^(PASS|FAIL) ' | sed -E "s/^(PASS|FAIL) /\1 $heap heap: /"
    failed=$((failed + $(printf '%s\n' "$out" | grep -c '^FAIL ')))
    if ! printf '%s\n' "$out" | grep -q '^failures: '; then
        echo "FAIL $heap heap: the program did not end normally: $(printf '%s\n' "$out" | grep -v -E '^(PASS|FAIL|$)' | tail -1)"
        failed=$((failed + 1))
    fi
}

run normal ""
run debug  "export -s QIBM_MALLOC_TYPE=DEBUG;"
exit $failed
