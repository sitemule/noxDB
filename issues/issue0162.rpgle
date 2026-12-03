**FREE
// Issue 162: NOX_DISABLE_AUTO_PARSER (64) was declared in the header but noxDB UTF-8 never
//            checked it: a text column whose value starts with { or [ was always parsed as
//            JSON. The only way to keep such a value - source code, free text - a string was
//            the connection option autoParseContent, switched off and on again around the
//            statement. Now the statement keeps its format options and the value stays a
//            string with NOX_DISABLE_AUTO_PARSER - for that statement only.
ctl-opt main( main )
             option(*srcstmt : *nodebugio: *showcpy : *expdds: *nounref)
             extbinint(*yes)
             decedit(',')
             bnddir( 'NOXDBUTF8/NOXDBUTF8' )
             ccsid(*char:*jobrun);

/include noxdbutf8/qrpgleref,noxdbutf8

// Note: no [ ] { } in paths or literals here - this source compiles in any job CCSID.
// The JSON values are made by SQL (json_object, json_array) and the expected strings come
// from hex (UTF-8): {"a":1} and [1,2]
dcl-s objectText varchar(16) ccsid(*utf8) inz(x'7B2261223A317D');
dcl-s arrayText  varchar(16) ccsid(*utf8) inz(x'5B312C325D');

dcl-c STMT 'select json_object(''a'' value 1) as o, json_array(1, 2) as a, 7 as after from sysibm.sysdummy1';
dcl-c VALUES_EXPR 'json_object(''a'' value 1), json_array(1, 2)';

dcl-s pCon pointer;

dcl-proc main;

    dcl-s MemStart int(20);
    dcl-s MemNow   int(20);
    dcl-s pRes     pointer;
    dcl-s pFirst   pointer;

    nox_Assert ('Start issue0162') ;
    MemStart = nox_memUse();
    pCon = nox_sqlConnect();

    // nox_sqlResultRow: parsed by default, strings with the option, parsed again without it
    pRes = nox_sqlResultRow(pCon : STMT : *null : NOX_GRACEFUL_ERROR);
    checkParsed ('row, default' : pRes);
    nox_delete(pRes);

    pRes = nox_sqlResultRow(pCon : STMT : *null : NOX_GRACEFUL_ERROR + NOX_DISABLE_AUTO_PARSER);
    checkStrings ('row, NOX_DISABLE_AUTO_PARSER' : pRes);
    nox_delete(pRes);

    pRes = nox_sqlResultRow(pCon : STMT : *null : NOX_GRACEFUL_ERROR);
    checkParsed ('row, default again - the option is not left on the connection' : pRes);
    nox_delete(pRes);

    // nox_sqlResultSet: the rows of an array
    pRes = nox_sqlResultSet(pCon : STMT : *null : NOX_GRACEFUL_ERROR + NOX_DISABLE_AUTO_PARSER);
    nox_Assert ('set, NOX_DISABLE_AUTO_PARSER: one row' : nox_GetLength(pRes) = 1);
    checkStrings ('set, NOX_DISABLE_AUTO_PARSER' : nox_GetChild(pRes));
    nox_delete(pRes);

    pRes = nox_sqlResultSet(pCon : STMT : *null : NOX_GRACEFUL_ERROR);
    checkParsed ('set, default' : nox_GetChild(pRes));
    nox_delete(pRes);

    // nox_sqlValues: expressions (it runs "values (...)"), two of them - an array of the values
    pRes = nox_sqlValues(pCon : VALUES_EXPR : *null : NOX_GRACEFUL_ERROR);
    pFirst = nox_GetChild(pRes);
    nox_Assert ('values, default: 2 values' : nox_GetLength(pRes) = 2);
    nox_Assert ('values, default: an object'  : nox_NodeType(pFirst) = NOX_TYPE_NOX_OBJECT);
    nox_Assert ('values, default: an array'   : nox_NodeType(nox_GetNext(pFirst)) = NOX_TYPE_NOX_ARRAY);
    nox_delete(pRes);

    pRes = nox_sqlValues(pCon : VALUES_EXPR : *null : NOX_GRACEFUL_ERROR + NOX_DISABLE_AUTO_PARSER);
    pFirst = nox_GetChild(pRes);
    nox_Assert ('values, NOX_DISABLE_AUTO_PARSER: 2 values' : nox_GetLength(pRes) = 2);
    nox_Assert ('values, NOX_DISABLE_AUTO_PARSER: the object text'
               : nox_GetValueStr(pFirst : '') = objectText);
    nox_Assert ('values, NOX_DISABLE_AUTO_PARSER: the array text'
               : nox_GetValueStr(nox_GetNext(pFirst) : '') = arrayText);
    nox_delete(pRes);

    return;

on-exit;

    nox_sqlDisconnect(pCon);
    MemNow  = nox_memUse();
    nox_Assert ( 'Mem leak' : MemNow = MemStart);

    nox_Assert ('End issue0162') ;

end-proc;

// --------------------------------------------------------------------
// The JSON values parsed: o is an object with a = 1, a an array of 2
// --------------------------------------------------------------------
dcl-proc checkParsed;

    dcl-pi *n;
        label varchar(80) const;
        pRow  pointer value;
    end-pi;

    nox_Assert (label + ': a row' : pRow <> *null and nox_Locate(pRow : 'success') = *null);
    if pRow = *null;
        return;
    endif;
    nox_Assert (label + ': o is an object' : nox_NodeType(nox_Locate(pRow : 'o')) = NOX_TYPE_NOX_OBJECT);
    nox_Assert (label + ': o.a = 1'         : nox_GetInt(nox_Locate(pRow : 'o') : 'a' : -1) = 1);
    nox_Assert (label + ': a is an array'   : nox_NodeType(nox_Locate(pRow : 'a')) = NOX_TYPE_NOX_ARRAY);
    nox_Assert (label + ': a has 2 entries' : nox_GetLength(nox_Locate(pRow : 'a')) = 2);
    nox_Assert (label + ': after = 7'       : nox_GetInt(pRow : 'after' : -1) = 7);

end-proc;

// --------------------------------------------------------------------
// The JSON values kept as strings, as the database has them
// --------------------------------------------------------------------
dcl-proc checkStrings;

    dcl-pi *n;
        label varchar(80) const;
        pRow  pointer value;
    end-pi;

    nox_Assert (label + ': a row' : pRow <> *null and nox_Locate(pRow : 'success') = *null);
    if pRow = *null;
        return;
    endif;
    nox_Assert (label + ': o is a value, not an object'
               : nox_NodeType(nox_Locate(pRow : 'o')) <> NOX_TYPE_NOX_OBJECT);
    nox_Assert (label + ': o is the text' : nox_GetStr(pRow : 'o' : '') = objectText);
    nox_Assert (label + ': a is a value, not an array'
               : nox_NodeType(nox_Locate(pRow : 'a')) <> NOX_TYPE_NOX_ARRAY);
    nox_Assert (label + ': a is the text' : nox_GetStr(pRow : 'a' : '') = arrayText);
    nox_Assert (label + ': after = 7'     : nox_GetInt(pRow : 'after' : -1) = 7);

end-proc;
