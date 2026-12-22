#!/QOpenSys/pkgs/bin/bash
# Issue 169: run the test on the IBM i and exit with the number of failed checks.
#   gmake issues/issue0169.rpgle BIN_LIB=<lib>    (from the noxdbutf8 folder - builds ISSUE0169)
#   issues/issue0169.sh <lib> [<pgmlib>]            (the library it was built into, default NOXDBUTF8;
#                                                   <pgmlib> holds ISSUE0169, default <lib>)
# A new job (qsh), so the job's temporary storage counts only this test; the library first in
# its library list, where the program finds the service program.
LIB="${1:-NOXDBUTF8}"
lib=$(echo "${2:-$LIB}" | tr '[:upper:]' '[:lower:]')
out=$(qsh -c "liblist -af $LIB >/dev/null; /qsys.lib/$lib.lib/issue0169.pgm" 2>&1)
printf '%s\n' "$out" | grep -E '^(PASS|FAIL|issue0169:)'
printf '%s\n' "$out" | grep -qE '^issue0169: ' || { echo "FAIL the test did not end"; exit 1; }
failed=$(printf '%s\n' "$out" | grep -c '^FAIL')
exit "$failed"
