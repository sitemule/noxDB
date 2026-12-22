**FREE
// Issue 172: values and trimming. noxDB (master) trimmed every value when it was set -
//            line feed, CR and tab too; noxDB UTF-8 stores values as given, so a
//            fixed-length char field came with its padding ("abc       ").
//            nox_SetFixedStr is the explicit way to store a fixed-length field: the
//            value without its trailing blanks - only blanks, a trailing line feed,
//            CR or tab is data and stays. The same as json_setFixedStr in noxDB.
//            nox_SetStr, copy and merge keep values as they are.
//
// This program only builds the document and writes it to /tmp/noxdb-issue0172/out.json
// (CCSID 1208, no pretty print). issues/issue0172.sh runs it and checks every value.
//   gmake issues/issue0172.rpgle BIN_LIB=<lib>    (from the noxdbutf8 folder)
//   issues/issue0172.sh <lib>
ctl-opt main( main )
             option(*srcstmt : *nodebugio: *showcpy : *expdds: *nounref)
             extbinint(*yes)
             decedit(',')
             bnddir( 'NOXDBUTF8/NOXDBUTF8' )
             ccsid(*char:*jobrun);

/include noxdbutf8/qrpgleref,noxdbutf8

// Note: no [ ] { } \ in literals here - this source compiles in any job CCSID.

dcl-c DIR '/tmp/noxdb-issue0172/';
dcl-c U_CURBEG u'007B';
dcl-c U_CUREND u'007D';
dcl-c U_BSL    u'005C';

dcl-proc main;

    dcl-s pOut   pointer;
    dcl-s pSrc   pointer;
    dcl-s pMerge pointer;
    dcl-s fix    char(10);
    dcl-s lf     char(1) inz(x'25');
    dcl-s cr     char(1) inz(x'0D');
    dcl-s tab    char(1) inz(x'05');
    dcl-s bs     char(1);
    dcl-s text   varchar(1000);

    bs = %char(U_BSL);
    pOut = nox_NewObject();

    // nox_SetStr: as given
    nox_SetStr(pOut : 'lf'    : 'line1' + lf);
    nox_SetStr(pOut : 'crlf'  : 'line1' + cr + lf);
    nox_SetStr(pOut : 'tab'   : 'x' + tab);
    nox_SetStr(pOut : 'blank' : 'x  ');
    fix = 'abc';
    nox_SetStr(pOut : 'fixstr' : fix);

    // nox_SetFixedStr: the value without its trailing blanks
    nox_SetFixedStr(pOut : 'fixed'    : fix);
    nox_SetFixedStr(pOut : 'fixedlf'  : 'abc' + lf + '   ');
    nox_SetFixedStr(pOut : 'fixedtab' : 'abc' + tab);
    nox_SetFixedStr(pOut : 'fixedall' : '     ');
    nox_SetFixedStr(pOut : 'fixednul' : fix : *ON);
    // the caller's variable is not changed
    text = 'abc   ';
    nox_SetFixedStr(pOut : 'fixedvar' : text);
    nox_SetStr(pOut : 'fixedvarlen' : %char(%len(text)));

    // Values in a tree already:  lf: "a\n"  tab: "b\t"  blank: "c  "
    text = %char(U_CURBEG)
         + '"lf":"a' + bs + 'n",'
         + '"tab":"b' + bs + 't",'
         + '"blank":"c  "'
         + %char(U_CUREND);
    pSrc = nox_ParseString(text);

    nox_CopyValue(pOut : 'copylf'    : pSrc : 'lf');
    nox_CopyValue(pOut : 'copytab'   : pSrc : 'tab');
    nox_CopyValue(pOut : 'copyblank' : pSrc : 'blank');

    pMerge = nox_NewObject();
    nox_MergeObjects(pMerge : pSrc : MO_MERGE_NEW);
    nox_MoveObjectInto(pOut : 'merged' : pMerge);

    nox_SetEval(pOut : 'evald' : text);

    nox_WriteJsonStmf(pOut : DIR + 'out.json' : 1208 : *ON);

    nox_Delete(pSrc);
    nox_Delete(pOut);

end-proc;
