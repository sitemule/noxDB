**FREE
// Issue 171: writing a stream file that already exists deleted it and created it again -
//            only to get the new CCSID on it, since o_ccsid / codepage in fopen apply only
//            when the file is created. The new file was another object: a new owner,
//            default authorities (private authorities and *PUBLIC lost), no authorization
//            list or audit value, and a symbolic link at that path was replaced by a plain
//            file (nox_WriteJsonStmf, nox_WriteXmlStmf). nox_WriteCsvStmf did not delete
//            the file, but left an existing file in its old CCSID.
//            Now an existing file is kept: it is truncated and only its CCSID is changed.
//            A new file is created as before.
//
// This program only writes the files. issues/issue0171.sh sets them up first (CCSID 277,
// a private authority, *PUBLIC *EXCLUDE, a symbolic link), runs it, and checks the object,
// its authorities, its CCSID, the content and the BOM.
//   gmake issues/issue0171.rpgle BIN_LIB=<lib>    (from the noxdbutf8 folder)
//   issues/issue0171.sh <lib>
ctl-opt main( main )
             option(*srcstmt : *nodebugio: *showcpy : *expdds: *nounref)
             extbinint(*yes)
             decedit(',')
             bnddir( 'NOXDBUTF8/NOXDBUTF8' )
             ccsid(*char:*jobrun);

/include noxdbutf8/qrpgleref,noxdbutf8

// Note: no [ ] { } in literals here - this source compiles in any job CCSID.

dcl-c DIR '/tmp/noxdb-issue0171/';

dcl-proc main;

    dcl-s pObj pointer;
    dcl-s pArr pointer;
    dcl-s pRow pointer;
    dcl-s pXml pointer;

    pObj = nox_NewObject();
    nox_SetStr(pObj : 'name' : 'abc');

    // Files that exist: the object stays, the CCSID changes.
    // A negative CCSID writes a BOM (1208 and 1200)
    nox_WriteJsonStmf(pObj : DIR + 'keep.json'    :  1252 : *OFF);
    nox_WriteJsonStmf(pObj : DIR + 'keepbom.json' : -1208 : *OFF);
    nox_WriteJsonStmf(pObj : DIR + 'link.json'    :  1208 : *OFF);

    // New files
    nox_WriteJsonStmf(pObj : DIR + 'newbom.json'  : -1208 : *OFF);
    nox_WriteJsonStmf(pObj : DIR + 'new.json'     :  1208 : *OFF);

    pXml = nox_ParseString('<root><name>abc</name></root>');
    nox_WriteXmlStmf(pXml : DIR + 'keep.xml' : 1252 : *OFF);
    nox_WriteXmlStmf(pXml : DIR + 'new.xml'  : 1252 : *OFF);

    pArr = nox_NewArray();
    pRow = nox_NewObject();
    nox_SetStr(pRow : 'name' : 'abc');
    nox_ArrayPush(pArr : pRow);
    nox_WriteCsvStmf(pArr : DIR + 'keep.csv' : 1252 : *OFF);
    nox_WriteCsvStmf(pArr : DIR + 'new.csv'  : 1252 : *OFF);

    nox_Delete(pObj);
    nox_Delete(pXml);
    nox_Delete(pArr);

end-proc;
