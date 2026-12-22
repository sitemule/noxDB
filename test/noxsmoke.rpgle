**free
// -------------------------------------------------------------
// noxsmoke - the core check of the smoke run (.sitemule/smoke.sh)
//
// Parse, set, serialize and write a stream file, for JSON, XML
// and CSV. .sitemule/smoke.sh writes the input files (UTF-8, with
// national letters) into /tmp/noxdb-smoke/, runs this program and
// checks the files it wrote:
//   in.json      -> name changed, "added" set     -> out.json  (1208)
//   in.xml       -> /root/name changed            -> out.xml   (1208)
//   in-rows.json -> a row pushed (noxDB parses no CSV) -> out.csv (1208)
// The JSON is also serialized in memory (json_asJsonText),
// parsed again and written to back.json, so both serializers run.
// No [ ] { } in the literals: this source compiles in CCSID 500.
//
//   test/noxsmoke.rpgle is compiled and run by .sitemule/smoke.sh
// -------------------------------------------------------------
Ctl-Opt BndDir('NOXDB') dftactgrp(*NO) ACTGRP('QILE') main(main);
/include qrpgleRef,noxdb

dcl-c DIR '/tmp/noxdb-smoke/';

dcl-proc main;

    dcl-s pJson  pointer;
    dcl-s pBack  pointer;
    dcl-s pXml   pointer;
    dcl-s pRows  pointer;
    dcl-s pRow   pointer;
    dcl-s txt    varchar(32767);

    // JSON
    pJson = json_parseFile(DIR + 'in.json');
    if json_error(pJson);
        json_joblog('noxsmoke: in.json not parsed: ' + json_message(pJson));
        return;
    endif;
    json_setStr(pJson : 'name'  : 'changed');
    json_setInt(pJson : 'added' : 42);
    json_writeJsonStmf(pJson : DIR + 'out.json' : 1208 : *ON);

    txt = json_asJsonText(pJson);
    pBack = json_parseString(txt);
    json_writeJsonStmf(pBack : DIR + 'back.json' : 1208 : *ON);

    // XML
    pXml = xml_parseFile(DIR + 'in.xml');
    if xml_error(pXml);
        json_joblog('noxsmoke: in.xml not parsed: ' + xml_message(pXml));
        return;
    endif;
    xml_setStr(pXml : '/root/name' : 'changed');
    xml_writeXmlStmf(pXml : DIR + 'out.xml' : 1208 : *OFF);

    // CSV: rows from JSON, one more pushed
    pRows = json_parseFile(DIR + 'in-rows.json');
    if json_error(pRows);
        json_joblog('noxsmoke: in-rows.json not parsed: ' + json_message(pRows));
        return;
    endif;
    pRow = json_newObject();
    json_setInt(pRow : 'id'   : 3);
    json_setStr(pRow : 'name' : 'pushed');
    json_arrayPush(pRows : pRow);
    json_writeCsvStmf(pRows : DIR + 'out.csv' : 1208 : *OFF);

    json_delete(pJson);
    json_delete(pBack);
    json_delete(pXml);
    json_delete(pRows);

end-proc;
