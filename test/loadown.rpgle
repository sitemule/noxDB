**FREE
// -------------------------------------------------------------
// noxDB - Not only XML. JSON, SQL and XML made easy for RPG

// Company . . . : System & Method A/S - Sitemule
// Design  . . . : Niels Liisberg

// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.

// json_LoadServiceProgramProc / json_CallProcedure never load one of noxDB's
// own service programs (JSONXML, NOXDB2, NOXDBUTF8) - over *LIBL or in their
// own library. Any other service program still loads, and a program or
// procedure that is not there gives *null (it ended in MCH3601 before).
//
// Run it with the JSONXML under test first in the library list and look for
// "ASSERT FAILED" in the joblog - none means OK. Each refusal leaves a
// "noxDB: <lib>/<srvpgm> is a noxDB service program - not loaded" message.
// -------------------------------------------------------------
Ctl-Opt BndDir('NOXDB') dftactgrp(*NO) ACTGRP('QILE') main(main);

/include qrpgleRef,noxdb

dcl-proc main;

    json_joblog('loadown start');

    assert('noxDB itself is not loaded over *LIBL' :
        json_LoadServiceProgramProc('*LIBL' : 'JSONXML' : 'jx_NewObject') = *null);
    assert('noxDB in its own library is not loaded' :
        json_LoadServiceProgramProc(noxLibrary() : 'JSONXML' : 'jx_NewObject') = *null);
    assert('noxDB itself is not called over *LIBL' :
        json_CallProcedure('*LIBL' : 'JSONXML' : 'jx_MemUse' : '{}') = *null);
    assert('another service program still loads (QSYS/QLEAWI)' :
        json_LoadServiceProgramProc('QSYS' : 'QLEAWI' : 'QleGetExp') <> *null);

    // A program or procedure that is not there: *null, no MCH3601
    assert('missing program gives *null' :
        json_CallProgram('*LIBL' : 'NOSUCHPGM' : '{}') = *null);
    assert('missing procedure gives *null' :
        json_CallProcedure('QSYS' : 'QLEAWI' : 'noSuchProc' : '{}') = *null);

    json_joblog('loadown done');
end-proc;

// The library JSONXML is found in over the library list
dcl-proc noxLibrary;
    dcl-pi *n char(10) end-pi;
    dcl-s pRow pointer;
    dcl-s lib  char(10);
    pRow = json_sqlResultRow(
        'select objlib as "lib" from table(qsys2.object_statistics(' +
        '''*LIBL'', ''*SRVPGM'', ''JSONXML'')) x fetch first 1 rows only');
    lib = json_GetStr(pRow : 'lib' : '*LIBL');
    json_delete(pRow);
    json_sqlDisconnect();
    return lib;
end-proc;

dcl-proc assert;

    dcl-pi *n;
        text varchar(256) value;
        ok   ind value;
    end-pi;

    if not ok;
        json_joblog('ASSERT FAILED: ' + text);
    endif;
end-proc;
