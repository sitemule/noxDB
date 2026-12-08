**FREE
// Issue 164: sqlNaming:false (system naming, the library list) could not be activated.
//            nox_sqlConnect set the environment attribute SQL_ATTR_SYS_NAMING on the
//            connection, so noxDbUtf8 always had SQL naming; its options were ignored;
//            nox_sqlSetOptions(*null : ...) crashed; and options given as a string from
//            RPG were lost (the prototype passed a varchar, the C code read a C string).
//            Now the default is system naming, and the options - a JSON string in the
//            job's CCSID or an object tree - work on nox_sqlConnect, on nox_sqlSetOptions
//            for a connection, and on nox_sqlSetOptions(*null : ...) for the next connects.
//
// The test table is a declared temporary table in QTEMP: unqualified, system naming finds
// it through the library list, SQL naming looks for it in the schema of the user profile.
ctl-opt main( main )
             option(*srcstmt : *nodebugio: *showcpy : *expdds: *nounref)
             extbinint(*yes)
             decedit(',')
             bnddir( 'NOXDBUTF8/NOXDBUTF8' )
             ccsid(*char:*jobrun);

/include noxdbutf8/qrpgleref,noxdbutf8

// Note: no [ ] { } in literals here - this source compiles in any job CCSID. The options
// come from hex (UTF-8) and are assigned to a field in the job's CCSID - that is what an
// RPG literal is when the program runs:
//   {"sqlNaming":true}  and  {"sqlNaming":false}
dcl-s sqlNamingTrueU8  varchar(32) ccsid(*utf8)
      inz(x'7B2273716C4E616D696E67223A747275657D');
dcl-s sqlNamingFalseU8 varchar(32) ccsid(*utf8)
      inz(x'7B2273716C4E616D696E67223A66616C73657D');
dcl-s sqlNamingTrue  varchar(32);
dcl-s sqlNamingFalse varchar(32);

dcl-c SELECT_T164 'select a from t164';

dcl-proc main;

    dcl-s MemStart int(20);
    dcl-s MemNow   int(20);
    dcl-s pCon     pointer;
    dcl-s pOpt     pointer;
    dcl-s failed   ind;

    nox_Assert ('Start issue0164') ;
    sqlNamingTrue  = sqlNamingTrueU8;
    sqlNamingFalse = sqlNamingFalseU8;
    MemStart = nox_memUse();

    // Default: system naming
    pCon = nox_sqlConnect();
    nox_Assert ('default connect' : pCon <> *null);
    failed = nox_sqlExec(pCon : 'declare global temporary table t164 (a int) '
                              + 'on commit preserve rows with replace');
    nox_Assert ('temporary table declared' : not failed);
    failed = nox_sqlExec(pCon : 'insert into session.t164 values (164)');
    nox_Assert ('row inserted' : not failed);
    found ('default: system naming finds t164 in QTEMP' : pCon : *on);

    // nox_sqlSetOptions on the connection, as a string: the library list off and on again
    nox_sqlSetOptions(pCon : sqlNamingTrue);
    found ('setOptions(pCon : sqlNaming true): SQL naming' : pCon : *off);
    nox_sqlSetOptions(pCon : sqlNamingFalse);
    found ('setOptions(pCon : sqlNaming false): system naming' : pCon : *on);
    nox_sqlDisconnect(pCon);

    // nox_sqlConnect with a string
    pCon = nox_sqlConnect(sqlNamingTrue);
    found ('connect(sqlNaming true): SQL naming' : pCon : *off);
    nox_sqlDisconnect(pCon);
    pCon = nox_sqlConnect(sqlNamingFalse);
    found ('connect(sqlNaming false): system naming' : pCon : *on);
    nox_sqlDisconnect(pCon);

    // nox_sqlConnect with an object tree: used, and still the caller's afterwards
    pOpt = nox_NewObject();
    nox_SetBool(pOpt : 'sqlNaming' : *on);
    pCon = nox_sqlConnect(pOpt);
    found ('connect(graph sqlNaming true): SQL naming' : pCon : *off);
    nox_sqlDisconnect(pCon);
    nox_Assert ('the graph is left to the caller' : nox_Locate(pOpt : 'sqlNaming') <> *null);

    // nox_sqlSetOptions(*null : ...): the options for the next connects - no crash
    nox_sqlSetOptions(*null : sqlNamingTrue);
    pCon = nox_sqlConnect();
    found ('setOptions(*null : string), then connect(): SQL naming' : pCon : *off);
    nox_sqlDisconnect(pCon);
    pCon = nox_sqlConnect(sqlNamingFalse);
    found ('own options win over the ones set with *null' : pCon : *on);
    nox_sqlDisconnect(pCon);

    nox_sqlSetOptions(*null : pOpt);
    nox_delete(pOpt);  // noxDB keeps its own copy
    pCon = nox_sqlConnect();
    found ('setOptions(*null : graph), graph deleted, then connect(): SQL naming' : pCon : *off);
    nox_sqlDisconnect(pCon);

    nox_sqlSetOptions(*null : *null);
    pCon = nox_sqlConnect();
    found ('setOptions(*null : *null): the default again' : pCon : *on);
    nox_sqlDisconnect(pCon);

    // options that are not JSON: no connection
    pCon = nox_sqlConnect('sqlNaming');
    nox_Assert ('connect(not JSON): *null' : pCon = *null);
    nox_Assert ('connect(not JSON): nox_Message tells why' : nox_Message() <> '');
    nox_sqlDisconnect(pCon);

    // nox_sqlSetOptions with the options left out: nothing changes
    pCon = nox_sqlConnect();
    nox_sqlSetOptions(pCon);
    found ('setOptions(pCon) without options: unchanged' : pCon : *on);
    nox_sqlDisconnect(pCon);

    MemNow  = nox_memUse();
    nox_Assert ( 'Mem leak' : MemNow = MemStart);

    nox_Assert ('End issue0164') ;

end-proc;

// --------------------------------------------------------------------
// Is the unqualified t164 found on this connection?
// --------------------------------------------------------------------
dcl-proc found;

    dcl-pi *n;
        label    varchar(80) const;
        pCon     pointer value;
        expected ind value;
    end-pi;

    dcl-s pRow pointer;

    if pCon = *null;
        nox_Assert (label + ': connected' : *off);
        return;
    endif;
    pRow = nox_sqlResultRow(pCon : SELECT_T164);
    if expected;
        nox_Assert (label + ': found' : pRow <> *null and nox_GetInt(pRow : 'a' : -1) = 164);
    else;
        nox_Assert (label + ': not found' : pRow = *null);
    endif;
    nox_delete(pRow);

end-proc;
