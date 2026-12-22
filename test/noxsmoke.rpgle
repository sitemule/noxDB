**FREE
// -------------------------------------------------------------
// noxsmoke - the core check of the smoke run (.sitemule/smoke.sh)
//
// Parse, set, serialize and write a stream file, for JSON, XML
// and CSV. .sitemule/smoke.sh writes the input files (UTF-8, with
// national letters) into /tmp/noxdbutf8-smoke/, runs this program
// and checks the files it wrote:
//   in.json      -> name changed, "added" set     -> out.json  (1208)
//   in.xml       -> /root/name changed            -> out.xml   (1208)
//   in-rows.json -> a row pushed (noxDB parses no CSV) -> out.csv (1208)
// The JSON is also serialized in memory (nox_AsJsonText), parsed
// again and written to back.json, so both serializers run.
// No [ ] { } in the literals: this source compiles in any job CCSID.
//
//   test/noxsmoke.rpgle is compiled and run by .sitemule/smoke.sh
// -------------------------------------------------------------
ctl-opt main( main )
             option(*srcstmt : *nodebugio : *nounref)
             dftactgrp(*no) actgrp('QILE')
             bnddir( 'NOXDBUTF8' )
             ccsid(*char:*jobrun);

/include qrpgleref,noxdbutf8

dcl-c DIR '/tmp/noxdbutf8-smoke/';

dcl-proc main;

    dcl-s pJson  pointer;
    dcl-s pBack  pointer;
    dcl-s pXml   pointer;
    dcl-s pRows  pointer;
    dcl-s pRow   pointer;

    // JSON
    pJson = nox_ParseFile(DIR + 'in.json');
    if nox_Error(pJson);
        nox_Joblog('noxsmoke: in.json not parsed: ' + nox_Message(pJson));
        return;
    endif;
    nox_SetStr(pJson : 'name'  : 'changed');
    nox_SetInt(pJson : 'added' : 42);
    nox_WriteJsonStmf(pJson : DIR + 'out.json' : 1208 : *ON);

    pBack = nox_ParseString(nox_AsJsonText(pJson));
    nox_WriteJsonStmf(pBack : DIR + 'back.json' : 1208 : *ON);

    // XML
    pXml = nox_ParseFile(DIR + 'in.xml');
    if nox_Error(pXml);
        nox_Joblog('noxsmoke: in.xml not parsed: ' + nox_Message(pXml));
        return;
    endif;
    nox_SetStr(pXml : '/root/name' : 'changed');
    nox_WriteXmlStmf(pXml : DIR + 'out.xml' : 1208 : *OFF);

    // CSV: rows from JSON, one more pushed
    pRows = nox_ParseFile(DIR + 'in-rows.json');
    if nox_Error(pRows);
        nox_Joblog('noxsmoke: in-rows.json not parsed: ' + nox_Message(pRows));
        return;
    endif;
    pRow = nox_NewObject();
    nox_SetInt(pRow : 'id'   : 3);
    nox_SetStr(pRow : 'name' : 'pushed');
    nox_ArrayPush(pRows : pRow);
    nox_WriteCsvStmf(pRows : DIR + 'out.csv' : 1208 : *OFF);

    nox_Delete(pJson);
    nox_Delete(pBack);
    nox_Delete(pXml);
    nox_Delete(pRows);

end-proc;
