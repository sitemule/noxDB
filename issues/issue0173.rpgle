**free
// -------------------------------------------------------------
// issue 173:
// jx_WriteJsonStmf had "if (Ccsid = 1208 || Ccsid== 1252)" - an
// assignment, so the block that sets the [ ] { } \ " of the
// document ran for every target CCSID. Since #140 jx_newWriter
// sets the same delimiters for every writer, so the block is gone.
//
// This program writes the same document in several CCSIDs, also
// after json_setDelimitersByCcsid was set for another CCSID (the
// caller's delimiters are for parsing paths, not for the writer).
// issues/issue0173.sh checks that every file, converted back to
// UTF-8, is exactly the document and has the CCSID asked for.
//   cd issues; gmake SRC=issue0173.rpgle BIN_LIB=<lib>
//   issues/issue0173.sh <lib>
// -------------------------------------------------------------
Ctl-Opt BndDir('NOXDB') dftactgrp(*NO) ACTGRP('QILE') main(main);
/include qrpgleRef,noxdb

dcl-c DIR '/tmp/noxdb-issue0173/';

dcl-proc main;

    Dcl-S  pObj  Pointer;
    Dcl-S  pArr  Pointer;

    // No braces in literals: this source compiles in any CCSID
    pObj = json_newObject();
    json_setStr(pObj : 'name' : 'abc');
    pArr = json_newArray();
    json_arrayPush(pArr : json_newObject());
    json_setInt(pObj : 'n' : 1);
    json_moveObjectInto(pObj : 'list' : pArr);

    // A positive CCSID writes a BOM for 1208, a negative one not
    json_writeJsonStmf(pObj : DIR + 'w1208.json'    : -1208 : *ON);
    json_writeJsonStmf(pObj : DIR + 'w1208bom.json' :  1208 : *ON);
    json_writeJsonStmf(pObj : DIR + 'w1252.json'    :  1252 : *ON);
    json_writeJsonStmf(pObj : DIR + 'w37.json'      :    37 : *ON);
    json_writeJsonStmf(pObj : DIR + 'w277.json'     :   277 : *ON);
    json_writeJsonStmf(pObj : DIR + 'w500.json'     :   500 : *ON);

    // The caller's delimiters (for another CCSID) do not change what is written
    json_setDelimitersByCcsid(37);
    json_writeJsonStmf(pObj : DIR + 'd1252.json'    :  1252 : *ON);
    json_writeJsonStmf(pObj : DIR + 'd277.json'     :   277 : *ON);
    json_setDelimitersByCcsid(0);

    json_delete(pObj);

end-proc;
