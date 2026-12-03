**FREE
// Issue 161: a CLOB over 1 MB broke the job. nox_sqlFormatRow gave SQLGetCol LONG_MAX as the
//            buffer length for BLOB / CLOB / GRAPHIC columns, but the column buffer is 1 MB for
//            a LOB: a longer value - and the zero termination after it - was written past the
//            buffer. The heap broke and every later SQL statement in the job failed (CEE9901
//            on the value, then MCH3402 in nox_sqlNewStatement), until the job ended. For a
//            NULL value the termination went to the byte before the buffer.
//            Now SQLGetCol gets the real buffer size and a longer value is read on into a
//            buffer of its full length.
//            Run it also with the debug heap - QIBM_MALLOC_TYPE=DEBUG - where a write past
//            the buffer traps at once (it did at exactly 1 MB before the fix).
ctl-opt main( main )
             option(*srcstmt : *nodebugio: *showcpy : *expdds: *nounref)
             extbinint(*yes)
             decedit(',')
             bnddir( 'NOXDBUTF8/NOXDBUTF8' )
             ccsid(*char:*jobrun);

/include noxdbutf8/qrpgleref,noxdbutf8

// Note: no [ ] in paths or literals here - this source compiles in any job CCSID.
// The values are checked as UTF-8 bytes: a letter repeated, or the digits 0-9 over and over
// (position i holds digit (i-1) mod 10), so a byte lost or doubled where the value is read
// on shows.

dcl-pr strlen uns(10) extproc('strlen');
    p pointer value;
end-pr;

dcl-c LETTER_A  97;    // the UTF-8 bytes of a b c d e and 0
dcl-c LETTER_B  98;
dcl-c LETTER_C  99;
dcl-c LETTER_D  100;
dcl-c LETTER_E  101;
dcl-c DIGITS    48;    // 0123456789 repeated
dcl-c IS_NULL   -1;

dcl-s pCon pointer;

dcl-proc main;

    dcl-s MemStart int(20);
    dcl-s MemNow   int(20);
    dcl-s pRes     pointer;

    nox_Assert ('Start issue0161') ;
    MemStart = nox_memUse();
    pCon = nox_sqlConnect();

    checkValue ('null clob'     : 'cast(null as clob(2M))' : IS_NULL : 0);
    checkValue ('clob 1000'     : 'repeat(cast(''a'' as clob(3M)), 1000)' : 1000 : LETTER_A);
    checkValue ('clob 1 MB - 16': 'repeat(cast(''b'' as clob(3M)), 1048560)' : 1048560 : LETTER_B);
    checkValue ('clob 1 MB'     : 'repeat(cast(''c'' as clob(3M)), 1048576)' : 1048576 : LETTER_C);
    checkValue ('clob 2 MB'     : 'repeat(cast(''d'' as clob(3M)), 2000000)' : 2000000 : LETTER_D);
    checkValue ('digits 2 MB'   : 'repeat(cast(''0123456789'' as clob(3M)), 200000)' : 2000000 : DIGITS);
    checkValue ('digits 1 MB + 3' : 'repeat(cast(''0123456789'' as clob(3M)), 104858) concat ''012'''
                                : 1048583 : DIGITS);
    checkValue ('null vargraphic' : 'cast(null as vargraphic(100) ccsid 1200)' : IS_NULL : 0);
    checkValue ('vargraphic 5000' : 'cast(repeat(''e'', 5000) as vargraphic(6000) ccsid 1200)'
                                : 5000 : LETTER_E);

    // The job goes on: a statement after the long values (it failed with MCH3402)
    pRes = nox_sqlResultRow(pCon : 'select 42 as answer from sysibm.sysdummy1'
                                 : *null : NOX_GRACEFUL_ERROR);
    nox_Assert ('a statement after them' : nox_GetInt(pRes : 'answer' : -1) = 42);
    nox_delete(pRes);

    return;

on-exit;

    nox_sqlDisconnect(pCon);
    MemNow  = nox_memUse();
    nox_Assert ( 'Mem leak' : MemNow = MemStart);

    nox_Assert ('End issue0161') ;

end-proc;

// --------------------------------------------------------------------
// One value: select <expression> as v, 7 as after - its length and its bytes, and the column
// after it. expectLen IS_NULL: the value is NULL
// --------------------------------------------------------------------
dcl-proc checkValue;

    dcl-pi *n;
        label      varchar(32) const;
        expression varchar(200) const;
        expectLen  int(10) const;
        fill       int(10) const;      // the byte repeated, or DIGITS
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
    nox_Assert (label + ': a row, no error' : pRes <> *null and nox_Locate(pRes : 'success') = *null);
    if pRes = *null;
        return;
    endif;

    if expectLen = IS_NULL;
        nox_Assert (label + ': null' : nox_isNull(pRes : 'v'));
    else;
        pValue = nox_GetValuePtr(nox_Locate(pRes : 'v'));
        nox_Assert (label + ': has a value' : pValue <> *null);
        if pValue <> *null;
            len = strlen(pValue);
            nox_Assert (label + ': length ' + %char(expectLen) : len = expectLen);
            pByte = pValue;
            for i = 1 to len;
                if fill = DIGITS;
                    expect = DIGITS + %rem(i - 1 : 10);
                else;
                    expect = fill;
                endif;
                if byte <> expect;
                    bad += 1;
                endif;
                pByte += 1;
            endfor;
            nox_Assert (label + ': every byte in place' : bad = 0);
        endif;
    endif;

    nox_Assert (label + ': next column intact' : nox_GetInt(pRes : 'after' : -1) = 7);
    nox_delete(pRes);

end-proc;
