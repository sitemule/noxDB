**FREE
// Issue 175: nox_CopyValue now and then copied the whole source object instead of the
//            value at the source name. nox_CopyValueVC called nox_CopyValue from C, and
//            nox_CopyValue took the source name only when its parameter count - never
//            passed from C - was 3 or more (and the name is the 4th parameter).
//            Now nox_CopyValueVC checks its own count and passes the name.
//
// This program copies values many times, also without a source name, and writes the
// result to /tmp/noxdb-issue0175/out.json. issues/issue0175.sh checks it.
//   gmake issues/issue0175.rpgle BIN_LIB=<lib>    (from the noxdbutf8 folder)
//   issues/issue0175.sh <lib>
ctl-opt main( main )
             option(*srcstmt : *nodebugio: *showcpy : *expdds: *nounref)
             extbinint(*yes)
             decedit(',')
             bnddir( 'NOXDBUTF8/NOXDBUTF8' )
             ccsid(*char:*jobrun);

/include noxdbutf8/qrpgleref,noxdbutf8

dcl-c DIR '/tmp/noxdb-issue0175/';
dcl-c LOOPS 100;

dcl-proc main;

    dcl-s pOut  pointer;
    dcl-s pSrc  pointer;
    dcl-s pTmp  pointer;
    dcl-s pVal  pointer;
    dcl-s i     int(10);
    dcl-s wrong int(10);

    pSrc = nox_NewObject();
    nox_SetStr(pSrc : 'a' : 'x');
    nox_SetStr(pSrc : 'b' : 'y');
    pOut = nox_NewObject();

    // With a source name: always the value, never the whole object
    for i = 1 to LOOPS;
        pTmp = nox_NewObject();
        nox_CopyValue(pTmp : 'ca' : pSrc : 'a');
        nox_CopyValue(pTmp : 'cb' : pSrc : 'b');
        if nox_GetStr(pTmp : 'ca') <> 'x' or nox_GetStr(pTmp : 'cb') <> 'y';
            wrong += 1;
        endif;
        nox_Delete(pTmp);
    endfor;
    nox_SetInt(pOut : 'wrong' : wrong);
    nox_SetInt(pOut : 'loops' : LOOPS);

    // Without a source name: the source node itself
    pVal = nox_Locate(pSrc : 'b');
    nox_CopyValue(pOut : 'whole' : pVal);

    nox_WriteJsonStmf(pOut : DIR + 'out.json' : 1208 : *ON);

    nox_Delete(pSrc);
    nox_Delete(pOut);

end-proc;
