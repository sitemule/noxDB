**FREE
// Issue 169: every CLOB value read kept memory in the job. noxdbutf8 runs the SQL CLI in
//            UTF-8 mode, and there SQLGetCol with the C type SQL_CLOB (or SQL_CHAR) on a CLOB
//            or DBCLOB column keeps storage - about 60 KB for every statement and LOB column -
//            until the job ends. Closing the statement, commit, rollback or disconnect do not
//            give it back. A server job grew until the heap was full (MCH6903, then SQL0901
//            on every statement).
//            Now a CLOB in CCSID 1208 is read as SQL_BLOB (its bytes are UTF-8 already), any
//            other CLOB and a DBCLOB as SQL_DBCLOB (UTF-16), converted to UTF-8 by noxDB -
//            the CLI keeps nothing for either. A long value is read in parts of 4 MB: one
//            SQLGetCol over about 16 MB ended in MCH5003 inside the CLI, and so did the column
//            after a value that long. Before, a BLOB over 1 MB failed, and a CLOB in another
//            CCSID than 1208 that grew in UTF-8 past 1 MB came back cut.
//
// The test: the job's temporary storage before and after a few hundred statements that read
// LOBs (nox_sqlResultRow and nox_sqlResultSet), and the values themselves - CCSID 1208, 277,
// 37, DBCLOB 1200 and 13488, characters outside Latin-1 and outside the BMP, NULL, empty,
// BLOBs, JSON in a CLOB, and values longer than the first 1 MB buffer, up to 17 MB.
// It prints a PASS or FAIL line for every check; issues/issue0169.sh runs it and exits with
// the number of failures. Failed checks are also nox_Assert messages in the job log.
ctl-opt main( main )
             option(*srcstmt : *nodebugio: *showcpy : *expdds: *nounref)
             extbinint(*yes)
             decedit(',')
             bnddir( 'NOXDBUTF8/NOXDBUTF8' )
             ccsid(*char:*jobrun);

/include noxdbutf8/qrpgleref,noxdbutf8

// Note: no [ ] { } in literals here - this source compiles in any job CCSID. National
// characters come from ux'..' literals in the SQL, and the expected values are UTF-8 bytes.

dcl-pr strlen uns(10) extproc('strlen');
    p pointer value;
end-pr;

dcl-pr writeFd int(10) extproc('write');
    fd   int(10) value;
    buf  pointer value;
    size uns(10) value;
end-pr;

dcl-c LETTER_X  120;   // the UTF-8 byte of x
dcl-c DIGITS    48;    // 0123456789 repeated
dcl-c AE_PAIRS  -2;    // C3 A6 (ae) repeated
dcl-c IS_NULL   -1;

// Rows read for the storage check, and the growth allowed for them (the job's temporary
// storage is counted in MB). Before the fix 300 rows took about 18 MB.
dcl-c ROWS        300;
dcl-c MAX_GROW_MB 3;

dcl-s pCon     pointer;
dcl-s failures int(10);

dcl-proc main;

    dcl-s MemStart int(20);
    dcl-s MemNow   int(20);
    dcl-s pRes     pointer;

    nox_Assert ('Start issue0169') ;
    MemStart = nox_memUse();
    pCon = nox_sqlConnect();

    // --- the job does not grow -----------------------------------------------------------
    growthRow  ('resultRow, clob(16M) ccsid 1208'
               : 'select cast(''abc'' as clob(16M) ccsid 1208) as v from sysibm.sysdummy1');
    growthRow  ('resultRow, clob(2G) ccsid 1208'
               : 'select cast(''abc'' as clob(2G) ccsid 1208) as v from sysibm.sysdummy1');
    growthRow  ('resultRow, clob(1M) ccsid 277'
               : 'select cast(''abc'' as clob(1M) ccsid 277) as v from sysibm.sysdummy1');
    growthRow  ('resultRow, dbclob(1M) ccsid 1200'
               : 'select cast(''abc'' as dbclob(1M) ccsid 1200) as v from sysibm.sysdummy1');
    growthSet  ('resultSet, clob 1208 + 37 + dbclob'
               : 'select cast(''row '' concat varchar(ordinal_position) as clob(16M) ccsid 1208) a,'
               + ' cast(column_name as clob(1M) ccsid 37) b,'
               + ' cast(column_name as dbclob(1M) ccsid 1200) c'
               + ' from qsys2.syscolumns');

    // --- the values ------------------------------------------------------------------------
    // ae oe aa in UTF-8: C3A6 C3B8 C3A5; e-acute u-umlaut: C3A9 C3BC; euro: E282AC;
    // a smiley outside the BMP (UTF-16 D83D DE00): F09F9880
    checkHex ('clob 1208 national'  : 'cast(ux''00E600F800E5'' as clob(100) ccsid 1208)'
                                    : x'C3A6C3B8C3A5');
    checkHex ('clob 277 national'   : 'cast(ux''00E600F800E5'' as clob(100) ccsid 277)'
                                    : x'C3A6C3B8C3A5');
    checkHex ('clob 37 national'    : 'cast(ux''00E900FC'' as clob(100) ccsid 37)'
                                    : x'C3A9C3BC');
    checkHex ('clob 1208 outside the BMP' : 'cast(ux''D83DDE00'' as clob(100) ccsid 1208)'
                                    : x'F09F9880');
    checkHex ('dbclob 1200 ae euro' : 'cast(ux''00E620AC'' as dbclob(100) ccsid 1200)'
                                    : x'C3A6E282AC');
    checkHex ('dbclob 1200 outside the BMP' : 'cast(ux''D83DDE00'' as dbclob(100) ccsid 1200)'
                                    : x'F09F9880');
    checkHex ('dbclob 13488 ae'     : 'cast(ux''00E6'' as dbclob(100) ccsid 13488)'
                                    : x'C3A6');
    checkHex ('clob 1208 trailing blanks kept' : 'cast(''ab  '' as clob(100) ccsid 1208)'
                                    : x'61622020');
    checkHex ('blob'                : 'cast(x''414243'' as blob(100))'
                                    : x'414243');
    checkValue ('null clob 1208'    : 'cast(null as clob(1M) ccsid 1208)' : IS_NULL : 0);
    checkValue ('null clob 277'     : 'cast(null as clob(1M) ccsid 277)' : IS_NULL : 0);
    checkValue ('null dbclob'       : 'cast(null as dbclob(1M) ccsid 1200)' : IS_NULL : 0);
    checkValue ('null blob'         : 'cast(null as blob(1M))' : IS_NULL : 0);
    checkValue ('empty clob 1208'   : 'cast('''' as clob(1M) ccsid 1208)' : 0 : 0);
    checkValue ('empty clob 277'    : 'cast('''' as clob(1M) ccsid 277)' : 0 : 0);
    checkValue ('empty dbclob'      : 'cast('''' as dbclob(1M) ccsid 1200)' : 0 : 0);
    checkValue ('clob 1208 1 MB + 3 digits'
               : 'repeat(cast(''0123456789'' as clob(3M) ccsid 1208), 104858) concat ''012'''
               : 1048583 : DIGITS);
    checkValue ('clob 1208 3 MB'    : 'repeat(cast(''x'' as clob(3M) ccsid 1208), 3000000)'
                                    : 3000000 : LETTER_X);
    checkValue ('clob 1208 17 MB in a clob(2G)'
               : 'cast(repeat(cast(''x'' as clob(20M) ccsid 1208), 17000000) as clob(2G) ccsid 1208)'
               : 17000000 : LETTER_X);
    checkValue ('clob 277 2 MB of ae: 4 MB of UTF-8'
               : 'repeat(cast(ux''00E6'' as clob(3M) ccsid 277), 2000000)' : 4000000 : AE_PAIRS);
    checkValue ('clob 37 1 MB + 3 digits'
               : 'repeat(cast(''0123456789'' as clob(3M) ccsid 37), 104858) concat ''012'''
               : 1048583 : DIGITS);
    // around the end of the first buffer (1 MB - 2 bytes): read in one call or in two
    checkValue ('clob 1208 1048572' : 'repeat(cast(''x'' as clob(3M) ccsid 1208), 1048572)'
                                    : 1048572 : LETTER_X);
    checkValue ('clob 1208 1048573' : 'repeat(cast(''x'' as clob(3M) ccsid 1208), 1048573)'
                                    : 1048573 : LETTER_X);
    checkValue ('clob 1208 1048574' : 'repeat(cast(''x'' as clob(3M) ccsid 1208), 1048574)'
                                    : 1048574 : LETTER_X);
    checkValue ('clob 1208 1048575' : 'repeat(cast(''x'' as clob(3M) ccsid 1208), 1048575)'
                                    : 1048575 : LETTER_X);
    checkValue ('clob 277 524286 chars' : 'repeat(cast(''x'' as clob(3M) ccsid 277), 524286)'
                                    : 524286 : LETTER_X);
    checkValue ('clob 277 524287 chars' : 'repeat(cast(''x'' as clob(3M) ccsid 277), 524287)'
                                    : 524287 : LETTER_X);
    checkValue ('clob 277 524288 chars' : 'repeat(cast(''x'' as clob(3M) ccsid 277), 524288)'
                                    : 524288 : LETTER_X);
    checkValue ('blob 2 MB'
               : 'cast(repeat(cast(''x'' as clob(3M) ccsid 1208), 2000000) as blob(3M))'
               : 2000000 : LETTER_X);
    checkValue ('dbclob 1.5 M characters'
               : 'repeat(cast(''0123456789'' as dbclob(2M) ccsid 1200), 150000)'
               : 1500000 : DIGITS);

    // JSON in a CLOB in CCSID 277 is parsed as before: {"a":1}
    pRes = nox_sqlResultRow(pCon
         : 'select cast(ux''007B002200610022003A0031007D'' as clob(100) ccsid 277) as v'
         + ' from sysibm.sysdummy1'
         : *null : NOX_GRACEFUL_ERROR);
    ok ('json in a clob 277 is parsed' : nox_GetInt(nox_Locate(pRes : 'v') : 'a' : -1) = 1);
    nox_delete(pRes);

    // The job goes on
    pRes = nox_sqlResultRow(pCon : 'select 42 as answer from sysibm.sysdummy1'
                                 : *null : NOX_GRACEFUL_ERROR);
    ok ('a statement after them' : nox_GetInt(pRes : 'answer' : -1) = 42);
    nox_delete(pRes);

    return;

on-exit;

    nox_sqlDisconnect(pCon);
    MemNow  = nox_memUse();
    ok ('no noxDB memory left (nox_memUse)' : MemNow = MemStart);
    say ('issue0169: ' + %char(failures) + ' failed');
    nox_Assert ('End issue0169') ;

end-proc;

// --------------------------------------------------------------------
// One check: a PASS or FAIL line, and a nox_Assert message when it fails
// --------------------------------------------------------------------
dcl-proc ok;

    dcl-pi *n;
        label varchar(100) const;
        cond  ind const;
    end-pi;

    nox_Assert (label : cond);
    if cond;
        say ('PASS ' + label);
    else;
        failures += 1;
        say ('FAIL ' + label);
    endif;

end-proc;

// --------------------------------------------------------------------
// A line on standard output (x'25': the job's new line)
// --------------------------------------------------------------------
dcl-proc say;

    dcl-pi *n;
        text varchar(200) const;
    end-pi;

    dcl-s line varchar(201);

    line = text + x'25';
    writeFd (1 : %addr(line : *data) : %len(line));

end-proc;

// --------------------------------------------------------------------
// The job's temporary storage in MB
// --------------------------------------------------------------------
dcl-proc tempStorage;

    dcl-pi *n int(10);
    end-pi;

    dcl-s pRes pointer;
    dcl-s mb   int(10);

    pRes = nox_sqlResultRow(pCon : 'select temporary_storage as mb from table('
         + 'qsys2.active_job_info(job_name_filter => ''*'', detailed_info => ''ALL'')) x'
         : *null : NOX_GRACEFUL_ERROR);
    mb = nox_GetInt(pRes : 'mb' : -1);
    nox_delete(pRes);
    return mb;

end-proc;

// --------------------------------------------------------------------
// ROWS times nox_sqlResultRow: the job's storage may not grow
// --------------------------------------------------------------------
dcl-proc growthRow;

    dcl-pi *n;
        label     varchar(60) const;
        statement varchar(300) const;
    end-pi;

    dcl-s pRes   pointer;
    dcl-s i      int(10);
    dcl-s before int(10);
    dcl-s after  int(10);
    dcl-s good   int(10);

    // warm up: the first statements allocate what the job keeps anyway
    for i = 1 to 20;
        pRes = nox_sqlResultRow(pCon : statement);
        nox_delete(pRes);
    endfor;

    before = tempStorage();
    for i = 1 to ROWS;
        pRes = nox_sqlResultRow(pCon : statement);
        if nox_GetStr(pRes : 'v') = 'abc';
            good += 1;
        endif;
        nox_delete(pRes);
    endfor;
    after = tempStorage();

    ok (label + ': ' + %char(ROWS) + ' values read' : good = ROWS);
    ok (label + ': storage ' + %char(before) + ' MB -> ' + %char(after) + ' MB'
        : before >= 0 and after >= 0 and after - before <= MAX_GROW_MB);

end-proc;

// --------------------------------------------------------------------
// ROWS times nox_sqlResultSet of two rows: the job's storage may not grow.
// (The CLI keeps the storage per statement that reads a LOB, not per row: one result set of
// many rows grows little - many statements do.)
// --------------------------------------------------------------------
dcl-proc growthSet;

    dcl-pi *n;
        label     varchar(60) const;
        statement varchar(500) const;
    end-pi;

    dcl-s pRes   pointer;
    dcl-s i      int(10);
    dcl-s before int(10);
    dcl-s after  int(10);
    dcl-s got    int(10);

    for i = 1 to 20;   // warm up
        pRes = nox_sqlResultSet(pCon : statement : *null : 0 : 1 : 2);
        nox_delete(pRes);
    endfor;

    before = tempStorage();
    for i = 1 to ROWS;
        pRes = nox_sqlResultSet(pCon : statement : *null : 0 : 1 : 2);
        got += nox_GetLength(pRes);
        nox_delete(pRes);
    endfor;
    after = tempStorage();

    ok (label + ': ' + %char(ROWS) + ' x 2 rows (got ' + %char(got) + ')' : got = ROWS * 2);
    ok (label + ': storage ' + %char(before) + ' MB -> ' + %char(after) + ' MB'
        : before >= 0 and after >= 0 and after - before <= MAX_GROW_MB);

end-proc;

// --------------------------------------------------------------------
// select <expression> as v, 7 as after: v is exactly these UTF-8 bytes
// --------------------------------------------------------------------
dcl-proc checkHex;

    dcl-pi *n;
        label      varchar(40) const;
        expression varchar(200) const;
        expected   varchar(100) ccsid(*hex) const;
    end-pi;

    dcl-s pRes   pointer;
    dcl-s pValue pointer;
    dcl-s got    char(100) ccsid(*hex) based(pValue);
    dcl-s len    uns(10);

    pRes = nox_sqlResultRow(pCon : 'select ' + expression + ' as v, 7 as after from sysibm.sysdummy1'
                                 : *null : NOX_GRACEFUL_ERROR);
    if pRes = *null or nox_Locate(pRes : 'success') <> *null;
        ok (label + ': a row, no error' : *off);
        nox_delete(pRes);
        return;
    endif;
    pValue = nox_GetValuePtr(nox_Locate(pRes : 'v'));
    if pValue = *null;
        ok (label + ': has a value' : *off);
    else;
        len = strlen(pValue);
        ok (label + ': the UTF-8 bytes' : len = %len(expected)
                                          and %subst(got : 1 : len) = expected);
    endif;
    ok (label + ': next column intact' : nox_GetInt(pRes : 'after' : -1) = 7);
    nox_delete(pRes);

end-proc;

// --------------------------------------------------------------------
// select <expression> as v, 7 as after - its length and its bytes, and the column after it.
// expectLen IS_NULL: the value is NULL
// --------------------------------------------------------------------
dcl-proc checkValue;

    dcl-pi *n;
        label      varchar(40) const;
        expression varchar(200) const;
        expectLen  int(10) const;
        fill       int(10) const;      // the byte repeated, DIGITS or AE_PAIRS
    end-pi;

    dcl-s pRes   pointer;
    dcl-s pValue pointer;
    dcl-s pByte  pointer;
    dcl-s byte   uns(3) based(pByte);
    dcl-s len    uns(10);
    dcl-s i      uns(10);
    dcl-s bad    uns(10);
    dcl-s expect int(10);

    pRes = nox_sqlResultRow(pCon : 'select ' + expression + ' as v, 7 as after from sysibm.sysdummy1'
                                 : *null : NOX_GRACEFUL_ERROR);
    if pRes = *null or nox_Locate(pRes : 'success') <> *null;
        ok (label + ': a row, no error' : *off);
        nox_delete(pRes);
        return;
    endif;

    if expectLen = IS_NULL;
        ok (label + ': null' : nox_isNull(pRes : 'v'));
    else;
        pValue = nox_GetValuePtr(nox_Locate(pRes : 'v'));
        if pValue = *null;
            ok (label + ': has a value' : *off);
        else;
            ok (label + ': not null' : not nox_isNull(pRes : 'v'));
            len = strlen(pValue);
            ok (label + ': length ' + %char(expectLen) + ' (got ' + %char(len) + ')'
                : len = expectLen);
            pByte = pValue;
            for i = 1 to len;
                select;
                    when fill = DIGITS;
                        expect = DIGITS + %rem(i - 1 : 10);
                    when fill = AE_PAIRS;
                        if %rem(i : 2) = 1;
                            expect = 195;   // C3
                        else;
                            expect = 166;   // A6
                        endif;
                    other;
                        expect = fill;
                endsl;
                if byte <> expect;
                    bad += 1;
                endif;
                pByte += 1;
            endfor;
            ok (label + ': every byte in place' : bad = 0);
        endif;
    endif;

    ok (label + ': next column intact' : nox_GetInt(pRes : 'after' : -1) = 7);
    nox_delete(pRes);

end-proc;
