**FREE
// Issue 161 (master, JSONXML):
// CLOB / BLOB values over 1 MB, and VARGRAPHIC values at full length, are read whole: a value
// longer than the column buffer is read on into a buffer of its full length. The same test as
// main's issue0161.
ctl-opt main(main) dftactgrp(*no) actgrp(*new)
        option(*srcstmt : *nodebugio : *nounref)
        bnddir('JSONXML');

/include qrpgleref,jsonxml

// The values are checked whatever CCSID they come back in: a letter repeated (every byte the
// same as the first), or the digits 0-9 over and over (byte i the same as byte i-10, the
// first ten all different), so a byte lost or doubled where the value is read on shows.
// No [ ] in paths or literals here - this source compiles in any job CCSID.
// Output: a PASS or FAIL line per check, then "failures: n".

dcl-pr strlen uns(10) extproc('strlen');
    p pointer value;
end-pr;
dcl-pr printf int(10) extproc('printf');
    fmt pointer value options(*string);
    arg pointer value options(*string : *nopass);
end-pr;

dcl-c LETTER  1;
dcl-c DIGITS  2;
dcl-c IS_NULL -1;

dcl-s failures int(10);

dcl-proc check;
    dcl-pi *n;
        label varchar(80) const;
        ok    ind const;
    end-pi;
    if ok;
        printf('PASS %s' + x'25' : label);
    else;
        printf('FAIL %s' + x'25' : label);
        failures += 1;
    endif;
end-proc;

// One value: select <expression> as v, 7 as after - its length and its bytes, and the column
// after it. expectLen IS_NULL: the value is NULL
dcl-proc checkValue;
    dcl-pi *n;
        label      varchar(32) const;
        expression varchar(200) const;
        expectLen  int(10) const;
        kind       int(10) const;
    end-pi;

    dcl-s pRes   pointer;
    dcl-s pValue pointer;
    dcl-s pByte  pointer;
    dcl-s pBack  pointer;
    dcl-s byte   uns(3) based(pByte);
    dcl-s back   uns(3) based(pBack);
    dcl-s first  uns(3);
    dcl-s len    uns(10);
    dcl-s i      uns(10);
    dcl-s j      uns(10);
    dcl-s bad    uns(10);

    pRes = ROW('select ' + expression + ' as v, 7 as after from sysibm.sysdummy1');
    check (label + ': a row, no error' : pRes <> *null and LOCATE(pRes : 'success') = *null);
    if pRes = *null;
        return;
    endif;

    if expectLen = IS_NULL;
        check (label + ': null' : ISNULL(pRes : 'v'));
    else;
        pValue = VALUEPTR(LOCATE(pRes : 'v'));
        check (label + ': has a value' : pValue <> *null);
        if pValue = *null;
            SHOWROW(pRes);
        endif;
        if pValue <> *null;
            len = strlen(pValue);
            check (label + ': length ' + %char(expectLen) + ' (got ' + %char(len) + ')'
                  : len = expectLen);
            pByte = pValue;
            first = byte;
            for i = 1 to len;
                if kind = LETTER;
                    if byte <> first;
                        bad += 1;
                    endif;
                elseif i > 10;
                    pBack = pByte - 10;
                    if byte <> back;
                        bad += 1;
                    endif;
                else;
                    pBack = pValue;
                    for j = 1 to i - 1;
                        if back = byte;
                            bad += 1;
                        endif;
                        pBack += 1;
                    endfor;
                endif;
                pByte += 1;
            endfor;
            check (label + ': every byte in place' : bad = 0);
        endif;
    endif;

    check (label + ': next column intact' : GETINT(pRes : 'after' : -1) = 7);
    dropNode(pRes);
end-proc;

dcl-proc runAll;
    dcl-s pRes pointer;
    checkValue ('null clob'      : 'cast(null as clob(2M))' : IS_NULL : 0);
    checkValue ('clob 1000'      : 'repeat(cast(''a'' as clob(3M)), 1000)' : 1000 : LETTER);
    checkValue ('clob 1 MB - 16' : 'repeat(cast(''b'' as clob(3M)), 1048560)' : 1048560 : LETTER);
    checkValue ('clob 1 MB'      : 'repeat(cast(''c'' as clob(3M)), 1048576)' : 1048576 : LETTER);
    checkValue ('clob 2 MB'      : 'repeat(cast(''d'' as clob(3M)), 2000000)' : 2000000 : LETTER);
    checkValue ('clob 3 MB'      : 'repeat(cast(''f'' as clob(3M)), 3145728)' : 3145728 : LETTER);
    checkValue ('digits 2 MB'    : 'repeat(cast(''0123456789'' as clob(3M)), 200000)' : 2000000 : DIGITS);
    checkValue ('digits 1 MB + 3': 'repeat(cast(''0123456789'' as clob(3M)), 104858) concat ''012'''
                                 : 1048583 : DIGITS);
    checkValue ('blob 2 MB'      : 'blob(repeat(cast(''h'' as clob(3M)), 2000000), 3000000)'
                                 : 2000000 : LETTER);
    checkValue ('null vargraphic': 'cast(null as vargraphic(100) ccsid 1200)' : IS_NULL : 0);
    checkValue ('vargraphic 5000': 'cast(repeat(''e'', 5000) as vargraphic(6000) ccsid 1200)'
                                 : 5000 : LETTER);
    checkValue ('vargraphic 16000': 'cast(repeat(''g'', 16000) as vargraphic(16000) ccsid 1200)'
                                 : 16000 : LETTER);

    // The job goes on: a statement after the long values (it failed with MCH3402 on main)
    pRes = ROW('select 42 as answer from sysibm.sysdummy1');
    check ('a statement after them' : GETINT(pRes : 'answer' : -1) = 42);
    dropNode(pRes);
end-proc;

dcl-proc main;
    dcl-s memStart uns(20);
    printf('Start issue0161 (master)' + x'25');
    memStart = jx_memUse();
    jx_sqlConnect();
    runAll();
    jx_sqlDisconnect();
    check ('no memory leak' : jx_memUse() = memStart);
    printf('failures: %s' + x'25' : %char(failures));
end-proc;

dcl-proc ROW;
    dcl-pi *n pointer;
        sql varchar(400) const;
    end-pi;
    return jx_sqlResultRow(sql : *null : JX_GRACEFUL_ERROR);
end-proc;
dcl-proc LOCATE;
    dcl-pi *n pointer;
        p pointer value;
        path varchar(32) const;
    end-pi;
    return jx_locate(p : path);
end-proc;
dcl-proc ISNULL;
    dcl-pi *n ind;
        p pointer value;
        path varchar(32) const;
    end-pi;
    return jx_isNull(p : path);
end-proc;
dcl-proc VALUEPTR;
    dcl-pi *n pointer;
        p pointer value;
    end-pi;
    if p = *null;
        return *null;
    endif;
    return jx_getValuePtr(p);
end-proc;
dcl-proc GETINT;
    dcl-pi *n int(20);
        p pointer value;
        path varchar(32) const;
        dft int(20) value;
    end-pi;
    return jx_getInt(p : path : dft);
end-proc;
dcl-proc dropNode;
    dcl-pi *n;
        p pointer value;
    end-pi;
    jx_delete(p);
end-proc;
dcl-proc SHOWROW;
    dcl-pi *n;
        p pointer value;
    end-pi;
    dcl-s t varchar(32767);
    t = jx_asJsonText(p);
    printf('     row: %s' + x'25' : %subst(t : 1 : %min(%len(t) : 300)));
end-proc;
