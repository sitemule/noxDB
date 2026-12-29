**free
// -------------------------------------------------------------
// issue 180:
// jx_GetNodeValueStr ended with MCH3601 when the node was there
// but had no value: an empty XML element, or one that only holds
// a comment. Now it returns the default, as for a missing node -
// and an empty string when no default is given.
//   cd issues; gmake SRC=issue0180.rpgle BIN_LIB=<lib>
//   issues/issue0180.sh <lib>
// -------------------------------------------------------------
Ctl-Opt BndDir('NOXDB') dftactgrp(*NO) ACTGRP('QILE') main(main);
/include qrpgleRef,noxdb

dcl-pr nodeValueStr pointer extproc(*CWIDEN : 'jx_GetNodeValueStr') opdesc;
    value  pointer value;
    pNode  pointer value;
    dft    pointer value options(*string : *nopass);
end-pr;

dcl-proc main;

    Dcl-S  pRes  Pointer;
    Dcl-S  pXml  Pointer;

    pRes = json_newObject();
    pXml = xml_parseString(
        '<c><empty></empty><short/><comment><!-- only this --></comment><full>abc</full></c>');

    get(pRes : 'empty'   : xml_locate(pXml : '/c/empty'));
    get(pRes : 'short'   : xml_locate(pXml : '/c/short'));
    get(pRes : 'comment' : xml_locate(pXml : '/c/comment'));
    get(pRes : 'full'    : xml_locate(pXml : '/c/full'));
    get(pRes : 'missing' : xml_locate(pXml : '/c/missing'));

    json_writeJsonStmf(pRes : '/tmp/noxdb-issue0180/result.json' : -1208 : *ON);
    json_delete(pRes);
    xml_delete(pXml);

end-proc;

dcl-proc get;
    dcl-pi *n;
        pRes  pointer value;
        name  varchar(20) const;
        pNode pointer value;
    end-pi;
    dcl-s buf char(100);

    buf = *ALL'x';
    nodeValueStr(%addr(buf) : pNode : 'dft');
    json_setStr(pRes : name : %str(%addr(buf)));

    buf = *ALL'x';
    nodeValueStr(%addr(buf) : pNode);
    json_setStr(pRes : name + '_nodft' : '(' + %str(%addr(buf)) + ')');
end-proc;
