// CMD:CRTCMOD
/* -------------------------------------------------------------
 * Company . . . : System & Method A/S
 * Design  . . . : Niels Liisberg
 * Function  . . : NOX - main service program API exports
 *
 * By     Date     Task    Description
 * ------ -------- ------- -------------------------------------
 * NL     02.06.03 0000000 New program
 * NL     27.02.08 0000510 Allow also no namespace for *:tag
 * NL     27.02.08 0000510 nox_NodeCopy
 * NL     13.05.08 0000577 nox_NodeInsert / WriteNote
 * NL     13.05.08 0000577 Support for refference location
 * NL     01.06.18 0001000 noxdb2 version 2 implementation
 *
 *
 * ------------------------------------------------------------- */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <errno.h>
#include <leod.h>
#include <sys/stat.h>
#include <qp0lstdi.h>

#include "ostypes.h"
#include "varchar.h"
#include "parms.h"
#include "sndpgmmsg.h"
#define NOX_BUILD
#include "noxDbUtf8.h"

__thread extern UCHAR jxMessage[512];
__thread extern BOOL  jxError;

static int setStmfCcsid (PUCHAR fileName, int ccsid);

// ---------------------------------------------------------------------------
// Write a UTF-8 string to a stream file (#174)
// A new file is created in 1208. An existing file is kept (owner, authorities,
// symbolic link - see nox_OpenStmfForWrite) and tagged 1208: fopen's o_ccsid
// applies only when the file is created, so UTF-8 was written into a file
// still tagged with its old CCSID. In append mode an existing file is appended
// to; an empty one is tagged 1208, one with content keeps its tag - tagging it
// would make what is already in it unreadable.
// Returns NULL when the file could not be opened (nox_Error() is *ON and
// nox_Message() tells why; before, fwrite got a NULL file: nothing written,
// no error), otherwise the
// data written.
// ---------------------------------------------------------------------------
PLVARCHAR nox_WriteStrStmf  (PLVARCHAR data,PUCHAR file , LGL appendP)
{
     PNPMPARMLISTADDRP pParms = _NPMPARMLISTADDR();
     BOOL append = (pParms->OpDescList->NbrOfParms >= 3 && appendP == ON);
     struct stat st;
     FILE * f;

     if (append && stat(file, &st) == 0) {
        f = fopen(file , "ab");
        if (f == NULL) {
           nox_StmfNotOpen (file);
           return NULL;
        }
        if (st.st_size == 0 && st.st_ccsid != 1208) {
           setStmfCcsid (file, 1208);
        }
     } else {
        f = nox_OpenStmfForWrite (file, 1208, "o_ccsid");
        if (f == NULL) return NULL; // the error is set
     }
     fwrite (data->String, 1 , data->Length , f);
     fclose(f);
     return data;
}
// ---------------------------------------------------------------------------
// Set the CCSID of a stream file (the object's attribute, not its data)
// ---------------------------------------------------------------------------
static int setStmfCcsid (PUCHAR fileName, int ccsid)
{
   struct {
      Qlg_Path_Name_T qlg;
      UCHAR           path[1024];
   } pathName;
   struct {
      Qp0l_Attr_Header_t head;
      uint               ccsid;
   } attr;
   int len = strlen(fileName);

   if (len >= sizeof(pathName.path)) return -1;
   memset(&pathName, 0, sizeof(pathName));
   pathName.qlg.CCSID       = 0;  // the job's CCSID, as fopen() takes the name
   pathName.qlg.Path_Type   = QLG_CHAR_SINGLE;
   pathName.qlg.Path_Length = len;
   pathName.qlg.Path_Name_Delimiter[0] = '/';
   memcpy(pathName.path, fileName, len);

   memset(&attr, 0, sizeof(attr));
   attr.head.Attr_ID   = QP0L_ATTR_CCSID;
   attr.head.Attr_Size = sizeof(attr.ccsid);
   attr.ccsid          = ccsid;
   return Qp0lSetAttr(&pathName.qlg, (char *) &attr, sizeof(attr), QP0L_FOLLOW_SYMLNK);
}
// ---------------------------------------------------------------------------
// Open a stream file for writing in a CCSID (#171)
// A new file is created in that CCSID: createOption is the fopen keyword,
// "o_ccsid" or "codepage". An existing file is kept - owner, private and
// *PUBLIC authorities, authorization list, audit value and a symbolic link
// stay as they are: it is truncated and only its CCSID is changed. Both
// keywords apply only when fopen creates the file - so the JSON and XML
// writers deleted the file and created it again (a new object, new
// authorities), and the CSV writer left an existing file in its old CCSID.
// ---------------------------------------------------------------------------
FILE * nox_OpenStmfForWrite (PUCHAR fileName, int ccsid, PUCHAR createOption)
{
   struct stat st;
   UCHAR  mode[64];
   FILE * f;

   if (stat(fileName, &st) != 0) {
      sprintf(mode , "wb,%s=%d", createOption, ccsid);
      f = fopen (fileName , mode);
   } else {
      f = fopen (fileName , "wb"); // truncates - the object stays
      if (f != NULL && ccsid > 0 && st.st_ccsid != ccsid) {
         setStmfCcsid (fileName, ccsid);
      }
   }
   if (f == NULL) {
      nox_StmfNotOpen (fileName);
   }
   return f;
}
// ---------------------------------------------------------------------------
// A stream file could not be opened for writing (#174): the writers returned
// without a word (nox_WriteStrStmf called fwrite with a NULL file). Now nox_Error() is *ON
// and nox_Message() tells why - and the job log. A successful write leaves the
// error state as it was.
// ---------------------------------------------------------------------------
void nox_StmfNotOpen (PUCHAR fileName)
{
   int err = errno;
   jxMessage[0] = '\0';
   nox_SetMessage( "File %s not open: %s", fileName, strerror(err));
   joblog ( "%s" , jxMessage);
   jxError = true;
}
