**free
// -------------------------------------------------------------
// nox_sqlRowsAffected: the rows the last statement changed
// Expected: create 0, insert 3, update 2, delete 1, failed -1
// CRTRPGMOD + CRTPGM ... BNDSRVPGM((NOXDBUTF8)) BNDDIR(QC2LE),
// then run it from QSH: it prints to stdout
// -------------------------------------------------------------
ctl-opt main(main);
/include qrpgleref,noxDbUtf8

dcl-pr printf int(10) extproc('printf');
    fmt pointer value options(*string);
end-pr;

dcl-proc main;
    dcl-s pCon pointer;

    pCon = nox_sqlConnect();
    nox_sqlExec(pCon : 'create table qtemp.rowst (a int)');
    show('create' : nox_sqlRowsAffected(pCon));
    nox_sqlExec(pCon : 'insert into qtemp.rowst values (1), (2), (3)');
    show('insert' : nox_sqlRowsAffected(pCon));
    nox_sqlExec(pCon : 'update qtemp.rowst set a = a + 10 where a < 3');
    show('update' : nox_sqlRowsAffected(pCon));
    nox_sqlExec(pCon : 'delete from qtemp.rowst where a = 3');
    show('delete' : nox_sqlRowsAffected(pCon));
    nox_sqlExec(pCon : 'delete from qtemp.nosuchtable');
    show('failed' : nox_sqlRowsAffected(pCon));
    nox_sqlDisconnect(pCon);
end-proc;

dcl-proc show;
    dcl-pi *n;
        what char(10) const;
        n    int(10) value;
    end-pi;
    printf(%trim(what) + ' ' + %char(n) + x'25');
end-proc;
