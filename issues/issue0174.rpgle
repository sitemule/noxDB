**FREE
// Issue 174: nox_WriteStrStmf wrote UTF-8 into an existing file that kept its old CCSID
//            tag (o_ccsid applies only when fopen creates the file), and had no check
//            after fopen: a file that could not be opened was "written" with fwrite(NULL)
//            - nothing written, no error, and no return value.
//            The JSON, XML and CSV writers returned without a word in that case, and
//            nox_WriteCsvStmf left the file open for an empty array.
//            Now nox_WriteStrStmf keeps an existing file and tags it 1208 (an empty one
//            also in append mode), returns *NULL when the file can not be opened, and
//            every writer sets nox_Error() / nox_Message() then.
//
// This program writes the files and what it found to /tmp/noxdb-issue0174/result.json.
// issues/issue0174.sh sets up the existing files first, runs it and checks.
//   gmake issues/issue0174.rpgle BIN_LIB=<lib>    (from the noxdbutf8 folder)
//   issues/issue0174.sh <lib>
ctl-opt main( main )
             option(*srcstmt : *nodebugio: *showcpy : *expdds: *nounref)
             extbinint(*yes)
             decedit(',')
             bnddir( 'NOXDBUTF8/NOXDBUTF8' )
             ccsid(*char:*jobrun);

/include noxdbutf8/qrpgleref,noxdbutf8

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

    dcl-s pRes  pointer;
    dcl-s pObj  pointer;
    dcl-s pXml  pointer;
    dcl-s pArr  pointer;
    dcl-s pRet  pointer;
    dcl-s fd    int(10);
    dcl-s buf   char(16);

    pRes = nox_NewObject();
    pObj = nox_NewObject();
    nox_SetStr(pObj : 'name' : 'abc');
    pXml = nox_ParseString('<root><name>abc</name></root>');
    pArr = nox_NewArray();

    // nox_WriteStrStmf: an existing file tagged 277 - kept and tagged 1208
    pRet = nox_WriteStrStmf('abc ' + %char(u'00C6') + ' new' : DIR + 'keep.txt');
    nox_SetBool(pRes : 'keep_ret' : pRet <> *null);
    // append to an existing empty file tagged 277 - tagged 1208
    nox_WriteStrStmf('abc' : DIR + 'empty.txt' : *ON);
    // append to an existing file with content tagged 1208
    nox_WriteStrStmf(' more' : DIR + 'append.txt' : *ON);
    // a new file
    nox_WriteStrStmf('abc' : DIR + 'new.txt');

    // A folder that does not exist: *NULL, the error is set
    pRet = nox_WriteStrStmf('abc' : MISSING + 'x.txt');
    nox_SetBool(pRes : 'str_ret' : pRet <> *null);
    report(pRes : 'str' : pObj);

    clearError();
    nox_WriteJsonStmf(pObj : MISSING + 'x.json' : 1208 : *ON);
    report(pRes : 'json' : pObj);

    clearError();
    nox_WriteXmlStmf(pXml : MISSING + 'x.xml' : 1208 : *ON);
    report(pRes : 'xml' : pObj);

    clearError();
    nox_WriteCsvStmf(pArr : MISSING + 'x.csv' : 1208 : *ON);
    report(pRes : 'csv' : pObj);

    // A file that can be written: the error state is not touched
    clearError();
    nox_WriteJsonStmf(pObj : DIR + 'ok.json' : 1208 : *ON);
    report(pRes : 'ok' : pObj);

    // An empty array as CSV: the file is closed - its BOM can be read
    // while this program still runs
    nox_WriteCsvStmf(pArr : DIR + 'empty.csv' : 1208 : *ON);
    fd = ifsOpen(DIR + 'empty.csv' : O_RDONLY);
    nox_SetInt(pRes : 'emptycsv_bytes' : ifsRead(fd : %addr(buf) : %size(buf)));
    ifsClose(fd);

    nox_WriteJsonStmf(pRes : DIR + 'result.json' : 1208 : *ON);

    nox_Delete(pRes);
    nox_Delete(pObj);
    nox_Delete(pXml);
    nox_Delete(pArr);

end-proc;

dcl-proc clearError;
    nox_Delete(nox_ParseString('<ok/>'));
end-proc;

dcl-proc report;
    dcl-pi *n;
        pRes  pointer value;
        name  varchar(20) const;
        pNode pointer value;
    end-pi;
    nox_SetBool(pRes : name + '_error' : nox_Error(pNode));
    nox_SetStr (pRes : name + '_message' : nox_Message(pNode));
end-proc;
