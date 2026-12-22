**free
// -------------------------------------------------------------
// issue 174:
// The writers returned without a word when the stream file could
// not be opened: json_error() stayed *OFF and json_message() was
// empty. And json_writeCsvStmf returned for an empty array after
// it had opened the file - the file was never closed (the BOM
// stayed in the buffer, one descriptor kept per call).
//
// Now json_error() is *ON and json_message() tells which file and
// why; the CSV writer closes the file for an empty array.
//
// This program writes into a folder that does not exist with each
// writer, and an empty array as CSV, and writes what it found to
// /tmp/noxdb-issue0174/result.json. issues/issue0174.sh checks it.
//   cd issues; gmake SRC=issue0174.rpgle BIN_LIB=<lib>
//   issues/issue0174.sh <lib>
// -------------------------------------------------------------
Ctl-Opt BndDir('NOXDB') dftactgrp(*NO) ACTGRP('QILE') main(main);
/include qrpgleRef,noxdb

dcl-c DIR     '/tmp/noxdb-issue0174/';
dcl-c MISSING '/tmp/noxdb-issue0174/no-such-folder/';

dcl-pr ifsOpen int(10) extproc('open');
    path  pointer value options(*string);
    flags int(10) value;
end-pr;
dcl-pr ifsRead int(10) extproc('read');
    fd    int(10) value;
    buf   pointer value;
    len   uns(10) value;
end-pr;
dcl-pr ifsClose int(10) extproc('close');
    fd    int(10) value;
end-pr;
dcl-c O_RDONLY 1;

dcl-proc main;

    Dcl-S  pRes  Pointer;
    Dcl-S  pObj  Pointer;
    Dcl-S  pXml  Pointer;
    Dcl-S  pArr  Pointer;
    Dcl-S  fd    Int(10);
    Dcl-S  buf   Char(16);

    pRes = json_newObject();
    pObj = json_newObject();
    json_setStr(pObj : 'name' : 'abc');
    pXml = xml_parseString('<root><name>abc</name></root>');
    pArr = json_newArray();

    // Each writer on its own: a parse sets the error state back to OK
    json_writeJsonStmf(pObj : MISSING + 'x.json' : 1208 : *ON);
    report(pRes : 'json' : pObj);

    clearError();
    xml_writeXmlStmf(pXml : MISSING + 'x.xml' : 1208 : *ON);
    report(pRes : 'xml' : pObj);

    clearError();
    json_writeCsvStmf(pArr : MISSING + 'x.csv' : 1208 : *ON);
    report(pRes : 'csv' : pObj);

    // A file that can be written: the error state is not touched
    clearError();
    json_writeJsonStmf(pObj : DIR + 'ok.json' : 1208 : *ON);
    report(pRes : 'ok' : pObj);

    // An empty array as CSV: the file is closed - its BOM can be read
    // while this program still runs
    json_writeCsvStmf(pArr : DIR + 'empty.csv' : 1208 : *ON);
    fd = ifsOpen(DIR + 'empty.csv' : O_RDONLY);
    json_setInt(pRes : 'emptycsv_bytes' : ifsRead(fd : %addr(buf) : %size(buf)));
    ifsClose(fd);

    json_writeJsonStmf(pRes : DIR + 'result.json' : -1208 : *ON);

    json_delete(pRes);
    json_delete(pObj);
    json_delete(pXml);
    json_delete(pArr);

end-proc;

dcl-proc clearError;
    json_delete(xml_parseString('<ok/>'));
end-proc;

dcl-proc report;
    dcl-pi *n;
        pRes  pointer value;
        name  varchar(20) const;
        pNode pointer value;
    end-pi;
    json_setBool(pRes : name + '_error' : json_error(pNode));
    json_setStr (pRes : name + '_message' : json_message(pNode));
end-proc;
