#!/QOpenSys/pkgs/bin/bash
# -------------------------------------------------------------
# smoke.sh - the smoke run of noxDB, on the IBM i, against the
# library just built. PASS / FAIL per check, a one-line summary at
# the end, exit code = the number of failed checks (at most 255).
#
#   gmake smoke BIN_LIB=<lib> [RUN_LIB=<lib>]
#   .sitemule/smoke.sh <lib> [<runlib>]
#
# <lib>    the library noxDB was built into; the test programs are
#          compiled into it (they bind to its JSONXML)
# <runlib> the library put first in the library list when they
#          run (default <lib>) - to run the same tests against
#          another build of noxDB (the programs bind JSONXML
#          through *LIBL)
# SMOKE_COMPILE=0 runs the programs already in <lib>.
#
# What it runs:
#   1. The core check: test/noxsmoke.rpgle parses, sets, serializes
#      and writes JSON, XML and CSV stream files; the files are
#      checked here.
#   2. Every issues/issueNNNN.rpgle not in SKIP below:
#      - with an issues/issueNNNN.sh: that script, with its own
#        PASS / FAIL lines (exit code = its failures)
#      - without one: the program runs in a CCSID 500 job (as the
#        issue tests are written for) and its job log is read:
#        "ASSERT FAILED" messages, an escape message that ended the
#        program, or a machine check / function check (MCH*,
#        CEE9901, CPF9999, RNQ*, RNX*) are FAILs. A test like that
#        must have asserts (json_joblog('ASSERT FAILED: ...')).
#
# A new issue test is in the smoke run by its name. One that can
# not run unattended goes into SKIP, with the reason.
# -------------------------------------------------------------
set -u

LIB=$(echo "${1:-}" | tr '[:lower:]' '[:upper:]')
RUNLIB=$(echo "${2:-$LIB}" | tr '[:lower:]' '[:upper:]')
[ -n "$LIB" ] || { sed -n '2,35p' "$0" | sed 's/^# \{0,1\}//'; exit 99; }
COMPILE="${SMOKE_COMPILE:-1}"
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DIR=/tmp/noxdb-smoke
export PATH=/QOpenSys/pkgs/bin:/QOpenSys/usr/bin:$PATH

# Issue tests that are not in the smoke run, and why
declare -A SKIP=(
    [issue0028]="no checks - shows its result with DSPLY"
    [issue0037]="no checks; reads /prj/noxdb/testdata (a fixed path)"
    [issue0069]="no checks - a demo, the result is looked at by hand"
    [issue0078]="no checks - a demo, the result is looked at by hand"
    [issue0081]="no checks - a demo, the result is looked at by hand"
    [issue0082]="no checks; writes into /prj/noxdb/testout (a fixed path)"
    [issue0084]="no checks - a demo, the result is looked at by hand"
    [issue0087]="no checks; needs the NOXDBDEMO sample tables"
    [issue0090]="no checks - a demo, the result is looked at by hand"
    [issue0091]="no checks; reads /prj/noxdb/testdata (a fixed path)"
    [issue0092]="no checks; needs the NOXDBDEMO sample tables"
    [issue0114]="no checks; needs the NOXDBDEMO sample tables"
    [issue0116]="no checks; needs the NOXDBDEMO sample tables"
    [issue0117]="no checks; writes into /prj/noxdb/testout (a fixed path)"
    [issue0126]="reads /prj/noxdb/testdata and writes /prj/noxdb/testout (fixed paths)"
    [issue0126-http]="needs two IceBreak servers running the echo applications (ports 60277 and 60500)"
    [issue0137]="no checks; needs the NOXDBDEMO sample tables and an HTTP server"
    [issue0167]="the result (\"fails\": 0) is written to /prj/noxdb/testout and looked at by hand; 50000 loops"
)

# Issue tests that fail today for a known, open finding: they run, their failures are shown
# as KNOWN and counted apart - not in the exit code. Remove the line with the fix.
declare -A KNOWN=(
    [issue0156]="data-gen options given as the second operand of %gen (userParm) are not read - only json_dataGen's own options are"
)

pass=0; fail=0; skip=0; known=0; current=""; declare -A shown=()
ok()   { pass=$((pass + 1)); echo "PASS $*"; }
bad()  {
    if [ -n "$current" ] && [ -n "${KNOWN[$current]:-}" ]; then
        known=$((known + 1)); echo "KNOWN $*"
        [ -n "${shown[$current]:-}" ] || { echo "      ($current is a known failure: ${KNOWN[$current]})"; shown[$current]=1; }
    else
        fail=$((fail + 1)); echo "FAIL $*"
    fi
}
skp()  { skip=$((skip + 1)); echo "SKIP $*"; }

# Run CL in a new job with <runlib> first in the library list
run_cl() { qsh -c "liblist -af $RUNLIB >/dev/null; system \"$1\"" </dev/null 2>&1; }
pgm_exists() { system -q "CHKOBJ OBJ($LIB/$1) OBJTYPE(*PGM)" </dev/null >/dev/null 2>&1; }

# compile <stmf relative to ROOT> <object name>: CCSID 500 source, as issues/Makefile does
compile() {
    local src="$1" obj="$2" out
    [ "$COMPILE" = "0" ] && { pgm_exists "$obj" && return 0; bad "$obj: not in $LIB (SMOKE_COMPILE=0)"; return 1; }
    system -q "DLTPGM PGM($LIB/$obj)" </dev/null >/dev/null 2>&1
    out=$(cd "$ROOT/$(dirname "$src")" && gmake -s -f "$ROOT/issues/Makefile" SRC="$(basename "$src")" BIN_LIB="$LIB" </dev/null 2>&1)
    if pgm_exists "$obj"; then return 0; fi
    printf '%s\n' "$out" | grep -v -E '^CPC|^CPI|^$' | head -20
    bad "$obj: did not compile"
    return 1
}

# The program that runs a test in a CCSID 500 job and writes its job log
make_runner() {
    [ "$COMPILE" = "0" ] && pgm_exists SMOKERUN && return 0
    cat > "$DIR/smokerun.clle" <<'EOF'
/* Run a noxDB issue test in CCSID 500 and write the job log - .sitemule/smoke.sh */
PGM PARM(&PGMLIB &PGM &STMF)
  DCL VAR(&PGMLIB) TYPE(*CHAR) LEN(10)
  DCL VAR(&PGM)    TYPE(*CHAR) LEN(10)
  DCL VAR(&STMF)   TYPE(*CHAR) LEN(128)
  DCL VAR(&RESULT) TYPE(*CHAR) LEN(20) VALUE('ended normally')
  CHGJOB CCSID(500) LOG(4 0 *SECLVL)
  CALL PGM(&PGMLIB/&PGM)
  MONMSG MSGID(CPF0000 CEE0000 MCH0000) EXEC(CHGVAR VAR(&RESULT) +
         VALUE('ended in error'))
  SNDPGMMSG MSG('SMOKERUN:' *BCAT &PGM *BCAT &RESULT)
  DLTF FILE(QTEMP/SMOKEJL)
  MONMSG MSGID(CPF0000)
  RUNSQL SQL('create table qtemp.smokejl as (select +
              coalesce(message_id, ''-'') message_id, +
              coalesce(message_type, ''-'') message_type, +
              cast(coalesce(message_text, '''') as varchar(1000) +
              ccsid 1208) message_text +
              from table(qsys2.joblog_info(''*'')) x) with data') +
         COMMIT(*NONE) NAMING(*SQL)
  CPYTOIMPF FROMFILE(QTEMP/SMOKEJL) TOSTMF(&STMF) MBROPT(*REPLACE) +
            STMFCCSID(1208) RCDDLM(*LF) STRDLM(*NONE) FLDDLM(';')
ENDPGM
EOF
    system -q "CRTSRCPF FILE($LIB/QCLLESRC) RCDLEN(112)" </dev/null >/dev/null 2>&1
    system -q "CPYFRMSTMF FROMSTMF('$DIR/smokerun.clle') TOMBR('/QSYS.LIB/$LIB.LIB/QCLLESRC.FILE/SMOKERUN.MBR') MBROPT(*REPLACE)" </dev/null >/dev/null 2>&1
    system -q "CRTBNDCL PGM($LIB/SMOKERUN) SRCFILE($LIB/QCLLESRC) SRCMBR(SMOKERUN)" </dev/null >/dev/null 2>&1
    pgm_exists SMOKERUN || { bad "SMOKERUN (the job log runner): did not compile"; return 1; }
}

# joblog_test <id>: run the program, read its job log
joblog_test() {
    local id="$1" obj log ended
    obj=$(echo "$id" | tr '[:lower:]' '[:upper:]')
    log="$DIR/$id.joblog"
    rm -f "$log"
    # The path padded to the parameter's 128: a longer literal than 32 is passed as long as it is
    run_cl "CALL PGM($LIB/SMOKERUN) PARM('$LIB' '$obj' '$(printf '%-128s' "$log")')" >/dev/null
    if [ ! -s "$log" ]; then bad "$id: no job log written"; return; fi
    ended=$(grep -E "^[^;]*;[^;]*;SMOKERUN: $obj " "$log" | sed 's/.*SMOKERUN: [^ ]* //')
    case "$ended" in
        "ended normally") ;;
        "ended in error") bad "$id: ended in error: $(grep -E '^[^;]*;ESCAPE;' "$log" | grep -v -E '^(CPF2105|CPF5715);' | tail -1 | cut -d';' -f1,3-)" ;;
        *) bad "$id: the job log has no end marker - the test did not run"; return ;;
    esac
    local asserts exc
    asserts=$(grep -E '^[^;]*;[^;]*;ASSERT FAILED' "$log" | cut -d';' -f3-)
    exc=$(grep -E '^(MCH[0-9]{4}|CEE9901|CPF9999|RNQ[0-9]{4}|RNX[0-9]{4});' "$log" | cut -d';' -f1,3- | sort -u)
    if [ -n "$asserts" ]; then
        while IFS= read -r a; do bad "$id: $a"; done <<< "$asserts"
    fi
    if [ -n "$exc" ]; then
        while IFS= read -r e; do bad "$id: job log: $e"; done <<< "$exc"
    fi
    [ -z "$asserts" ] && [ -z "$exc" ] && [ "$ended" = "ended normally" ] && ok "$id: no assert failed (job log read)"
}

# script_test <id>: the issue's own script
script_test() {
    local id="$1" out rc p f
    out=$(/QOpenSys/pkgs/bin/bash "$ROOT/issues/$id.sh" "$RUNLIB" "$LIB" </dev/null 2>&1); rc=$?
    printf '%s\n' "$out" | grep -E '^PASS ' | sed "s/^PASS /PASS $id: /"
    p=$(printf '%s\n' "$out" | grep -c '^PASS ')
    f=$(printf '%s\n' "$out" | grep -c '^FAIL ')
    pass=$((pass + p))
    while IFS= read -r line; do bad "$id: ${line#FAIL }"; done < <(printf '%s\n' "$out" | grep -E '^FAIL ')
    if [ "$rc" -ne 0 ] && [ "$f" -eq 0 ]; then bad "$id: exit code $rc without a FAIL line"; fi
    if [ "$p" -eq 0 ] && [ "$f" -eq 0 ]; then bad "$id: no PASS or FAIL lines"; fi
}

# ---- 1. Core check ----------------------------------------------------
core_check() {
    local f
    printf '%s\n' '{"name":"abc","nordic":"æøå","n":1,"list":[1,2]}' > "$DIR/in.json"
    printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?><root><name>abc</name><nordic>æøå</nordic><item id="7">x</item></root>' > "$DIR/in.xml"
    printf '%s\n' '[{"id":1,"name":"first"},{"id":2,"name":"æøå"}]' > "$DIR/in-rows.json"
    for f in in.json in.xml in-rows.json; do setccsid 1208 "$DIR/$f"; done
    compile test/noxsmoke.rpgle NOXSMOKE || return
    joblog_test noxsmoke

    has() { tr -d ' \r\n' < "$DIR/$1" 2>/dev/null | sed 's/^\xef\xbb\xbf//' | grep -qF -- "$2"; }
    check() { local what="$1"; shift; if "$@"; then ok "core: $what"; else bad "core: $what"; fi; }
    ccsid_of() { qsh -c "attr '$1' CCSID" </dev/null 2>/dev/null; }

    check "out.json written in CCSID 1208"     [ "$(ccsid_of "$DIR/out.json")" = "1208" ]
    check "out.json: value set"                has out.json '"name":"changed"'
    check "out.json: national letters kept"    has out.json '"nordic":"æøå"'
    check "out.json: number and array kept"    has out.json '"n":1,"list":[1,2]'
    check "out.json: new value added"          has out.json '"added":42'
    check "back.json: asJsonText + parse"      has back.json '{"name":"changed","nordic":"æøå","n":1,"list":[1,2],"added":42}'
    check "out.xml written in CCSID 1208"      [ "$(ccsid_of "$DIR/out.xml")" = "1208" ]
    check "out.xml: value set"                 has out.xml '<name>changed</name>'
    check "out.xml: national letters kept"     has out.xml '<nordic>æøå</nordic>'
    check "out.xml: attribute kept"            has out.xml '<itemid="7">x</item>'
    check "out.csv written in CCSID 1208"      [ "$(ccsid_of "$DIR/out.csv")" = "1208" ]
    check "out.csv: parsed rows"               bash -c "sed 's/^\xef\xbb\xbf//' '$DIR/out.csv' | tr -d '\r' | grep -q '^1;\"first\"$' && grep -q 'æøå' '$DIR/out.csv'"
    check "out.csv: pushed row"                bash -c "tr -d '\r' < '$DIR/out.csv' | grep -q '^3;\"pushed\"$'"
}

# ---- main -------------------------------------------------------------
rm -rf "$DIR"; mkdir -p "$DIR"
echo "noxDB smoke: programs in $LIB, run against $RUNLIB"
if ! system -q "CHKOBJ OBJ($RUNLIB/JSONXML) OBJTYPE(*SRVPGM)" </dev/null >/dev/null 2>&1; then
    bad "$RUNLIB/JSONXML not found"
else
    runner_ok=1; make_runner || runner_ok=0
    [ "$runner_ok" = 1 ] && core_check
    for src in "$ROOT"/issues/issue[0-9][0-9][0-9][0-9].rpgle; do
        id=$(basename "$src" .rpgle); current="$id"
        if [ -n "${SKIP[$id]:-}" ]; then skp "$id: ${SKIP[$id]}"; continue; fi
        compile "issues/$id.rpgle" "$(echo "$id" | tr '[:lower:]' '[:upper:]')" || continue
        if [ -f "$ROOT/issues/$id.sh" ]; then
            script_test "$id"
        elif ! grep -q 'ASSERT FAILED' "$src"; then
            bad "$id: no asserts and no $id.sh - give it checks, or put it in SKIP with the reason"
        elif [ "$runner_ok" = 1 ]; then
            joblog_test "$id"
        fi
    done
    current=""
    for sh in "$ROOT"/issues/*.sh; do
        id=$(basename "$sh" .sh)
        [ -f "$ROOT/issues/$id.rpgle" ] && continue
        if [ -n "${SKIP[$id]:-}" ]; then skp "$id.sh: ${SKIP[$id]}"; else bad "$id.sh: no $id.rpgle - put it in SKIP with the reason, or name it after its test"; fi
    done
    for id in "${!KNOWN[@]}"; do
        case "$id" in core-*) continue ;; esac
        [ -f "$ROOT/issues/$id.rpgle" ] || bad "KNOWN lists $id, which is not in issues/"
    done
fi

echo "noxDB smoke ($LIB, run against $RUNLIB): $pass passed, $fail failed, $known known failures, $skip skipped"
[ "$fail" -gt 255 ] && exit 255
exit "$fail"
