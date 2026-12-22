**free
// -------------------------------------------------------------
// issue 171:
// Writing a stream file that already exists deleted it and
// created it again - only to get the new CCSID on it, since
// o_ccsid / codepage in fopen apply only when the file is
// created. The new file was another object: a new owner,
// default authorities (private authorities and *PUBLIC lost),
// no authorization list or audit value, and a symbolic link
// at that path was replaced by a plain file.
//
// Now an existing file is kept: it is truncated and only its
// CCSID is changed. A new file is created as before.
//
// This program only writes the files. issues/issue0171.sh sets
// them up first (CCSID 277, a private authority, *PUBLIC
// *EXCLUDE, a symbolic link), runs it, and checks the object,
// its authorities, its CCSID, the content and the BOM.
//   cd issues; gmake SRC=issue0171.rpgle BIN_LIB=<lib>
//   issues/issue0171.sh <lib>
// -------------------------------------------------------------
Ctl-Opt BndDir('NOXDB') dftactgrp(*NO) ACTGRP('QILE') main(main);
/include qrpgleRef,noxdb

dcl-c DIR '/tmp/noxdb-issue0171/';

dcl-proc main;

    Dcl-S  pObj  Pointer;
    Dcl-S  pArr  Pointer;
    Dcl-S  pRow  Pointer;
    Dcl-S  pXml  Pointer;

    // No braces in literals: this source compiles in CCSID 500
    pObj = json_newObject();
    json_setStr(pObj : 'name' : 'abc');

    // Files that exist: the object stays, the CCSID changes.
    // A positive CCSID writes a BOM for 1208, a negative one not
    json_writeJsonStmf(pObj : DIR + 'keep.json'    :  1252 : *OFF);
    json_writeJsonStmf(pObj : DIR + 'keepbom.json' :  1208 : *OFF);
    json_writeJsonStmf(pObj : DIR + 'link.json'    : -1208 : *OFF);

    // New files
    json_writeJsonStmf(pObj : DIR + 'newbom.json'  :  1208 : *OFF);
    json_writeJsonStmf(pObj : DIR + 'new.json'     : -1208 : *OFF);

    pXml = xml_parseString('<root><name>abc</name></root>');
    xml_writeXmlStmf(pXml : DIR + 'keep.xml' : 1252 : *OFF);
    xml_writeXmlStmf(pXml : DIR + 'new.xml'  : 1252 : *OFF);

    pArr = json_newArray();
    pRow = json_newObject();
    json_setStr(pRow : 'name' : 'abc');
    json_arrayPush(pArr : pRow);
    json_writeCsvStmf(pArr : DIR + 'keep.csv' : 1252 : *OFF);
    json_writeCsvStmf(pArr : DIR + 'new.csv'  : 1252 : *OFF);

    json_delete(pObj);
    json_delete(pXml);
    json_delete(pArr);

end-proc;
