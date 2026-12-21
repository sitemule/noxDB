**free
// -------------------------------------------------------------
// issue:
// json_mergeObjects now and then damages the name of a merged
// node: a key such as "usrusrtkn" comes back as "<>rusrtk", so
// json_getNum(pDest : 'usrusrtkn') returns 0.
//
// jx_MergeObjects moves every source node in with
// jx_NodeMoveInto(pDest, pNode->Name, pNode), and jx_NodeRename
// freed the old name before it copied the new one - here the
// same block.
//
// The test merges a 30 key row into an object again and again,
// with some other allocations in between, and counts the times
// the object was not intact. Expected: "fails": 0
// (before the fix: about 1 of 800 merges).
//
// The fix made jx_NodeMoveInto read the source node's name, so
// json_moveObjectInto(pObj : 'access' : *null) - a lookup that
// found nothing - ended in MCH3601. It is a no-op again.
// Expected: "nullSource": "{}"
// -------------------------------------------------------------
Ctl-Opt BndDir('NOXDB') dftactgrp(*NO) ACTGRP('QILE') main(main);
/include qrpgleRef,noxdb

dcl-c LOOPS 50000;
dcl-c KEYS  31;

dcl-proc main;

    Dcl-S  pDest       Pointer;
    Dcl-S  pSource     Pointer;
    Dcl-S  pResult     Pointer;
    Dcl-S  pNode       Pointer;
    Dcl-S  pOther      Pointer dim(40);
    Dcl-S  i           Int(10);
    Dcl-S  j           Int(10);
    Dcl-S  count       Int(10);
    Dcl-S  fails       Int(10);
    Dcl-S  firstFail   Int(10);
    Dcl-S  firstDoc    VarChar(4000);
    Dcl-S  pad         VarChar(600);
    Dcl-S  pEmpty      Pointer;
    Dcl-S  nullSource  VarChar(100);

    // Moving *null into an object: nothing happens
    pEmpty = json_newObject();
    json_moveObjectInto(pEmpty : 'access' : *null);
    nullSource = json_asJsonText(pEmpty);
    json_delete(pEmpty);

    pad = *all'x';
    pDest = newDest();

    for i = 1 to LOOPS;

        // Other allocations of changing sizes
        j = %rem(i : 40) + 1;
        json_delete(pOther(j));
        pOther(j) = json_newObject();
        json_setStr(pOther(j) : 'k' + %char(%rem(i : 7))
                              : %subst(pad : 1 : %rem(i * 13 : 590) + 1));

        pSource = newRow();
        json_mergeObjects(pDest : pSource : MO_MERGE_REPLACE);
        json_delete(pSource);

        // Still all keys, and the first one by its name?
        count = 0;
        pNode = json_getChild(pDest);
        dow pNode <> *null and count < 1000;
            count += 1;
            pNode = json_getNext(pNode);
        enddo;

        if json_getNum(pDest : 'usrusrtkn') <> 4711 or count <> KEYS;
            fails += 1;
            if firstFail = 0;
                firstFail = i;
                if count < 1000;
                    firstDoc = json_asJsonText(pDest);
                endif;
            endif;
            // Go on with a good object, so each failure counts once.
            // The damaged one is left alone
            pDest = newDest();
        endif;
    endfor;

    pResult = json_newObject();
    json_setInt(pResult : 'loops'       : LOOPS);
    json_setInt(pResult : 'fails'       : fails);
    json_setInt(pResult : 'firstFailAt' : firstFail);
    json_setStr(pResult : 'firstFailDoc': firstDoc);
    json_setStr(pResult : 'nullSource'  : nullSource);
    json_WriteJsonStmf(pResult:'/prj/noxdb/testout/issue167.json':1208:*OFF);

on-exit;
    json_delete(pResult);
    json_delete(pDest);
    for j = 1 to %elem(pOther);
        json_delete(pOther(j));
    endfor;

end-proc;
// -------------------------------------------------------------
// A row like one from json_sqlResultRow: 30 keys
// -------------------------------------------------------------
dcl-proc newRow;

    Dcl-Pi *n Pointer End-Pi;
    Dcl-S  pRow  Pointer;
    Dcl-S  k     Int(10);

    pRow = json_newObject();
    json_setInt(pRow : 'usrusrtkn' : 4711);
    for k = 1 to 29;
        json_setStr(pRow : 'usrcolumn' + %char(k) : 'value of column ' + %char(k));
    endfor;
    return pRow;

end-proc;
// -------------------------------------------------------------
// The object merged into: the row and one key of its own
// -------------------------------------------------------------
dcl-proc newDest;

    Dcl-Pi *n Pointer End-Pi;
    Dcl-S  pDest Pointer;

    pDest = newRow();
    json_setStr(pDest : 'roles' : 'admin,user,report');
    return pDest;

end-proc;
