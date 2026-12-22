**free
// -------------------------------------------------------------
// issue 172:
// Every value was trimmed when it was set: jx_NodeSet copied it
// with memStrTrimDup, which dropped every trailing byte <= blank
// - line feed, CR and tab too. A text that ends in a line break
// lost it. Copy and merge (json_copyValue, json_merge,
// json_setValue with json_EVAL) trimmed a second time, so even a
// parsed value with a trailing line break lost it.
//
// Now only blanks are removed at set time (a fixed-length field
// passed with options(*string) still loses its padding), copy and
// merge keep the value as it is, and json_setFixedStr is the
// explicit way to store a fixed-length field.
//
// This program only builds the document and writes it to
// /tmp/noxdb-issue0172/out.json (CCSID 1208, no pretty print).
// issues/issue0172.sh runs it and checks every value.
//   cd issues; gmake SRC=issue0172.rpgle BIN_LIB=<lib>
//   issues/issue0172.sh <lib>
// -------------------------------------------------------------
Ctl-Opt BndDir('NOXDB') dftactgrp(*NO) ACTGRP('QILE') main(main)
        ccsid(*char:*jobrun);
/include qrpgleRef,noxdb

dcl-c DIR '/tmp/noxdb-issue0172/';
// No braces or backslashes in literals: the source compiles in any CCSID
dcl-c U_CURBEG u'007B';
dcl-c U_CUREND u'007D';
dcl-c U_BSL    u'005C';

dcl-proc main;

    Dcl-S  pOut   Pointer;
    Dcl-S  pSrc   Pointer;
    Dcl-S  pMerge Pointer;
    Dcl-S  fix    Char(10);
    Dcl-S  lf     Char(1) inz(x'25');
    Dcl-S  cr     Char(1) inz(x'0D');
    Dcl-S  tab    Char(1) inz(x'05');
    Dcl-S  bs     Char(1);
    Dcl-S  text   VarChar(1000);

    bs = %char(U_BSL);
    pOut = json_newObject();

    // Set time: only blanks are removed
    json_setStr(pOut : 'lf'    : 'line1' + lf);
    json_setStr(pOut : 'crlf'  : 'line1' + cr + lf);
    json_setStr(pOut : 'tab'   : 'x' + tab);
    json_setStr(pOut : 'lfblk' : 'line1' + lf + '   ');
    json_setStr(pOut : 'blank' : 'x  ');
    fix = 'abc';
    json_setStr(pOut : 'fixstr' : fix);

    // json_setFixedStr: the value without its trailing blanks
    json_setFixedStr(pOut : 'fixed'   : fix);
    json_setFixedStr(pOut : 'fixedlf' : 'abc' + lf + '   ');
    json_setFixedStr(pOut : 'fixedtab': 'abc' + tab);
    json_setFixedStr(pOut : 'fixedall': '     ');
    json_setFixedStr(pOut : 'fixednul': fix : *ON);

    // Values in a tree already - parsed, so not trimmed at all:
    //   lf: "a\n"  tab: "b\t"  blank: "c  "
    text = %char(U_CURBEG)
         + '"lf":"a' + bs + 'n",'
         + '"tab":"b' + bs + 't",'
         + '"blank":"c  "'
         + %char(U_CUREND);
    pSrc = json_parseString(text);

    // Copy keeps them as they are
    json_copyValue(pOut : 'copylf'    : pSrc : 'lf');
    json_copyValue(pOut : 'copytab'   : pSrc : 'tab');
    json_copyValue(pOut : 'copyblank' : pSrc : 'blank');

    // Merge keeps them as they are
    pMerge = json_newObject();
    json_merge(pMerge : pSrc);
    json_moveObjectInto(pOut : 'merged' : pMerge);

    // Evaluate (parse + merge) keeps them as they are
    json_setValue(pOut : 'evald' : text : json_EVAL);

    json_writeJsonStmf(pOut : DIR + 'out.json' : -1208 : *ON);

    json_delete(pSrc);
    json_delete(pOut);

end-proc;
