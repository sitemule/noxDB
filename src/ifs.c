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
#include <leod.h>
#include <sys/stat.h>
#include <qp0lstdi.h>

#include "ostypes.h"
#include "varchar.h"
#include "parms.h"
#define NOX_BUILD
#include "noxDbUtf8.h"

// ---------------------------------------------------------------------------
void nox_WriteStrStmf  (PLVARCHAR data,PUCHAR file , LGL appendP)
{
     PNPMPARMLISTADDRP pParms = _NPMPARMLISTADDR();
     BOOL append = (pParms->OpDescList->NbrOfParms >= 3 && appendP == ON);

     FILE * f;
     int l;
     f = fopen(file , append ? "ab,o_ccsid=1208" : "wb,o_ccsid=1208");
     l = fwrite (data->String, 1 , data->Length , f);
     fclose(f);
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
      return fopen (fileName , mode);
   }

   f = fopen (fileName , "wb"); // truncates - the object stays
   if (f != NULL && ccsid > 0 && st.st_ccsid != ccsid) {
      setStmfCcsid (fileName, ccsid);
   }
   return f;
}
