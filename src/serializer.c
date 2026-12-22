/* SYSIFCOPT(*IFSIO) TERASPACE(*YES *TSIFC) STGMDL(*SNGLVL) */
/* ------------------------------------------------------------- *
 * Company . . . : System & Method A/S                           *
 * Design  . . . : Niels Liisberg                                *
 * Function  . . : NOX - JSON serializer                         *
 *                                                               *
 * By     Date     Task    Description                           *
 * NL     02.06.03 0000000 New program                           *
 * ------------------------------------------------------------- */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <stdarg.h>
#include <ctype.h>
#include <iconv.h>
#include <errno.h>


#include <sys/stat.h>
#include <qp0lstdi.h>
#include "ostypes.h"
#include "sndpgmmsg.h"
#include <except.h>
#include "rtvsysval.h"
#include "parms.h"
#include "utl100.h"
#include "mem001.h"
#include "varchar.h"
#include "streamer.h"
#include "jsonxml.h"


extern int   OutputCcsid;
extern UCHAR jxMessage[512];
extern BOOL  jxError;
extern UCHAR BraBeg, BraEnd, CurBeg, CurEnd, BackSlash, Quot;




/* ---------------------------------------------------------------------------
	--------------------------------------------------------------------------- */
static void   jx_EncodeJsonStream (PSTREAM p , PUCHAR in)
{
	PJWRITE pJw = p->handle;

	while (*in) {
		UCHAR c =  *in;
		if (c == '\n' ||  c == '\r' || c == '\t' || c == '\"' ) {
			stream_putc(p,pJw->backSlash);
			switch (c) {
				case '\n': c = 'n' ; break ;
				case '\r': c = 'r' ; break ;
				case '\t': c = 't' ; break ;
				case '\"': c = '"' ; break ;
			}
		}
		else if  (c  == pJw->backSlash) {
			// Dont double escape unicode escape sequence
			if (strlen(in) < 6 || in[1] != 'u'
				|| !isxdigit(in[2]) || !isxdigit(in[3])
				|| !isxdigit(in[4]) || !isxdigit(in[5])) {
				stream_putc(p,pJw->backSlash);
			}
		}
		else if  (c  < ' ') {
			c = ' ';
		}
		stream_putc(p,c);
		in++;
	}
}
/* In the stream - only  ...
	static PUCHAR jx_EncodeJson (PUCHAR out , PUCHAR in)
	{
		PUCHAR ret = out;
		while (*in) {
			UCHAR c =  *in;
			if (c == '\n' ||  c == '\r' || c == '\t' || c == '\"' ) {
				*(out++) = p->(PJWRITE)handle->backSlash;
			}
			else if  (c  == p->(PJWRITE)handle->backSlash) {
				if (in[1] != 'u') {  // Dont double escape unicode escape sequence
					*(out++) = p->(PJWRITE)handle->backSlash;
				}
			}
			else if  (c  < ' ') {
				c = ' ';
			}
			*(out++) = c;
			in++;
		}
		*(out++) = '\0';
		return ret;
	}
....
*/
static void indent (PSTREAM pStream , int indent)
{
	int i;
	PJWRITE pjWrite = pStream->handle;
	if (pjWrite->doTrim) return;

	//if(!pjWrite->wasHere) {
	//   pjWrite->wasHere = true;
	//} else {
		stream_putc(pStream, '\n');
	//}
	for(i=0;i<indent; i++) {
		stream_putc(pStream, '\t');
	}
}
/* --------------------------------------------------------------------------- */
void checkParentRelation(PJXNODE pNode , PJXNODE pParent)
{
	 if (pNode->pNodeParent != pParent) {
		// A broken parent may point anywhere: the handler keeps the log line from ending the job
		#pragma exception_handler (badNode, 0, _C1_ALL, _C2_MH_ESCAPE, _CTLA_HANDLE_NO_MSG)
		joblog("Invalid parent relation %s , %s for %s",
			pNode->pNodeParent->Name,
			pParent->Name,
			pNode->Name
		);
		#pragma disable_handler
	 }
badNode:
   ;
}
/* --------------------------------------------------------------------------- */
static void  jsonStreamPrintObject  (PJXNODE pParent, PSTREAM pStream, SHORT level)
{
	PJXNODE pNode;
	PJWRITE pJw = pStream->handle;
	SHORT nextLevel = level +1;

	// indent (pStream ,level);
	stream_putc (pStream, pJw->curBeg);
	for (pNode = pParent->pNodeChildHead ; pNode ; pNode=pNode->pNodeSibling) {
		indent (pStream ,nextLevel);
		stream_printf (pStream, "%c%s%c:",pJw->quote, pNode->Name, pJw->quote);
		checkParentRelation(pNode , pParent);
		jsonStreamPrintNode (pNode , pStream, nextLevel);
		if (pNode->pNodeSibling) stream_putc  (pStream, ',' );
	}
	indent (pStream , level);
	stream_putc (pStream, pJw->curEnd);
}
/* --------------------------------------------------------------------------- */
static void  jsonStreamPrintArray (PJXNODE pParent, PSTREAM pStream, SHORT level)
{
	PJXNODE pNode;
	PJWRITE pJw = pStream->handle;
	SHORT nextLevel = level +1;

	// indent (pStream ,level);
	stream_putc (pStream, pJw->braBeg);

	indent (pStream ,nextLevel);
	for (pNode = pParent->pNodeChildHead ; pNode ; pNode=pNode->pNodeSibling) {
		// indent (pStream ,nextLevel);
		checkParentRelation(pNode , pParent);
		jsonStreamPrintNode (pNode , pStream, nextLevel);
		if (pNode->pNodeSibling) stream_putc  (pStream, ',' );
	}
	indent (pStream , level);
	stream_putc (pStream, pJw->braEnd);
}
/* --------------------------------------------------------------------------- */
static void jsonStreamPrintValue   (PJXNODE pNode, PSTREAM pStream)
{
	PJWRITE pJw = pStream->handle;
	// Has value?
	if (pNode->Value && pNode->Value[0] > '\0') {
		if (pNode->isLiteral) {
			stream_puts (pStream, pNode->Value);
		} else {
			stream_putc(pStream , pJw->quote);
			jx_EncodeJsonStream(pStream ,pNode->Value);
			stream_putc(pStream , pJw->quote);
		}
	// Else it is some kind of null: Strings are "". Literals will return "null"
	} else {
		if (pNode->isLiteral) {
			stream_puts (pStream, "null");
		} else {
			stream_printf (pStream, "%c%c", pJw->quote, pJw->quote);
		}
	}
}
/* -- Experimental for issue90 ----------------------------------------------- */
/* Transcode - analyse what node type it might be                              */
/* XML Elements - if no children then a value else an object object            */
/* --------------------------------------------------------------------------- */
static void jsonStreamPrintTranscode (PJXNODE pNode, PSTREAM pStream, SHORT level)
{
	if (pNode->pNodeChildHead) {
		jsonStreamPrintObject  (pNode, pStream, level);
	} else {
		jsonStreamPrintValue   (pNode, pStream);
	}
}
/* --------------------------------------------------------------------------- */
/* Invalid node types a just jeft out                                          */
/* --------------------------------------------------------------------------- */
static void  jsonStreamPrintNode (PJXNODE pNode, PSTREAM pStream, SHORT level)
{
	switch (pNode->type) {
		case OBJECT:
			jsonStreamPrintObject  (pNode, pStream, level);
			break;

		case ARRAY:
			jsonStreamPrintArray   (pNode, pStream, level);
			break;

		case VALUE:
		case POINTER_VALUE:
			jsonStreamPrintValue   (pNode, pStream);
			break;

		case NOXDB_SUBGRAPH:
			jsonStreamPrintNode   ((PJXNODE) pNode->Value, pStream, level);
			break;

		default:
			jsonStreamPrintTranscode (pNode, pStream, level);
	 }
}
/* --------------------------------------------------------------------------- */
void  jx_AsJsonStream (PJXNODE pNode, PSTREAM pStream)
{
	if (pNode == NULL) {
		stream_puts (pStream, "null");
	} else {

		// Issue #87
		// Backwards support form older streamer implementation that dont set control chars
		PJWRITE pJw = pStream->handle;
		if ( pJw->braBeg == '\0' ) {
			#pragma convert(1252)
			XlateBufferQ(&pJw->braBeg , "[]{}\\\"" , 6, 1252 ,0 );
			#pragma convert(0)
		}

		jsonStreamPrintNode (pNode, pStream, 0);
	}
}
// ----------------------------------------------------------------------------
static LONG jx_memWriter  (PSTREAM p , PUCHAR buf , ULONG len)
{
	PJWRITE pjWrite = p->handle;
	ULONG newLen =  pjWrite->bufLen + len;
	if ( newLen  > pjWrite->maxSize) {
		ULONG restlen = pjWrite->maxSize - pjWrite->bufLen;
		memcpy ( pjWrite->buf +  pjWrite->bufLen , buf , restlen  );
		pjWrite->bufLen = pjWrite->maxSize;
		return pjWrite->bufLen;
	}
	memcpy ( pjWrite->buf +  pjWrite->bufLen , buf , len);
	pjWrite->bufLen += len;
	return pjWrite->bufLen;
}

// ----------------------------------------------------------------------------
static LONG jx_fileWriter  (PSTREAM p , PUCHAR buf , ULONG len)
{
	PJWRITE pjWrite = p->handle;
	int outlen = 4 * len;
	size_t inbytesleft, outbytesleft, rc;
	PUCHAR temp , input , output ;

	input = buf;
	inbytesleft  = len;

	output = temp = malloc   (outlen);
	outbytesleft = outlen;

	rc = iconv ( pjWrite->iconv , &input , &inbytesleft, &output , &outbytesleft);
	outlen = output - temp;
	fwrite (temp  , 1 , outlen , pjWrite->outFile);
	free (temp);
	return rc;
}

/* ---------------------------------------------------------------------------
	 targetCcsid (optional, 0/omitted = current job ccsid, unchanged from
	 before): the ccsid the caller wants the serialised structural characters
	 ([]{}\" for JSON) written in, regardless of the job's own ccsid. Node
	 VALUE content is not re-encoded - it is copied as-is, same as always;
	 this only controls the punctuation noxDB itself generates.
	 --------------------------------------------------------------------------- */
LONG jx_AsJsonTextMem (PJXNODE pNode, PUCHAR buf , ULONG maxLenP, int targetCcsid)
{
	PNPMPARMLISTADDRP pParms = _NPMPARMLISTADDR();
	PSTREAM  pStream;
	LONG     len;
	PJWRITE  pjWrite;
	JXDELIM  storeDelimiters;
	int      resolvedCcsid = (pParms->OpDescList && pParms->OpDescList->NbrOfParms >= 4) ? targetCcsid : 0;


	if (pNode == NULL) return 0;
	if (pNode->signature != NODESIG) {
		strcpy (buf, (PUCHAR) pNode);
		return strlen(buf);
	}

	storeDelimiters = * jx_GetDelimiters();
	jx_setDelimitersByCcsid (resolvedCcsid);

	pStream = stream_new (4096);
	pStream->writer  = jx_memWriter;
	pStream->handle = pjWrite = jx_newWriter();
	if (resolvedCcsid != 0) { // the [ ] { } \ " of the target ccsid, set above
		pjWrite->braBeg    = BraBeg;
		pjWrite->braEnd    = BraEnd;
		pjWrite->curBeg    = CurBeg;
		pjWrite->curEnd    = CurEnd;
		pjWrite->backSlash = BackSlash;
		pjWrite->quote     = Quot;
	}
	pjWrite->buf = buf;
	pjWrite->doTrim = true;
	pjWrite->maxSize =   pParms->OpDescList == NULL
					|| (pParms->OpDescList && pParms->OpDescList->NbrOfParms >= 3) ? maxLenP : MEMMAX;

	jx_AsJsonStream (pNode , pStream);
	len = pStream->totalSize;
	stream_putc   (pStream,'\0');
	stream_delete (pStream);
	// The length of what is in "buf" - not the length the whole JSON text would
	// have had: the writer stops at maxSize
	if (len > (LONG) pjWrite->bufLen) len = pjWrite->bufLen;
	jx_deleteWriter(pjWrite);

	jx_SetDelimiters2 (&storeDelimiters);

	return  len;

}
/* ---------------------------------------------------------------------------
	 --------------------------------------------------------------------------- */
void jx_AsJsonText16M ( PVARCHAR_16M result , PJXNODE pNode, int targetCcsid)
{
	PNPMPARMLISTADDRP pParms = _NPMPARMLISTADDR();
	// RTNPARM: the result is a hidden first parameter and counts - targetCcsid is the 3rd (#150)
	int resolvedCcsid = (pParms->OpDescList && pParms->OpDescList->NbrOfParms >= 3) ? targetCcsid : 0;

	result->Length = jx_AsJsonTextMem (pNode, result->String , sizeof(VARCHAR_16M)-4, resolvedCcsid);
}
/* ---------------------------------------------------------------------------
	 --------------------------------------------------------------------------- */
static void  jx_AsJsonStreamRunner   (PSTREAM pStream)
{
	PJXNODE  pNode = pStream->context;
	jx_AsJsonStream (pNode , pStream);
}
/* ---------------------------------------------------------------------------
	 --------------------------------------------------------------------------- */
PSTREAM jx_Stream  (PJXNODE pNode)
{
	 PSTREAM  pStream;
	 LONG     len;
	 PJWRITE  pjWrite;

	 pStream = stream_new (4096);
	 pStream->handle = pjWrite = jx_newWriter();
	 pjWrite->doTrim  = true;
	 pjWrite->maxSize = MEMMAX;
	 pStream->runner  = jx_AsJsonStreamRunner;
	 pStream->context = pNode;
	 return  pStream;
}

/* ---------------------------------------------------------------------------
	 --------------------------------------------------------------------------- */
VARCHAR jx_AsJsonText (PJXNODE pNode, int targetCcsid)
{
	 PNPMPARMLISTADDRP pParms = _NPMPARMLISTADDR();
	 int resolvedCcsid = (pParms->OpDescList && pParms->OpDescList->NbrOfParms >= 2) ? targetCcsid : 0;
	 VARCHAR  res;
	 res.Length = jx_AsJsonTextMem ( pNode ,  res.String, sizeof(res.String), resolvedCcsid);
	 return res;
}
/* ---------------------------------------------------------------------------
	 --------------------------------------------------------------------------- */

PJWRITE jx_newWriter ()
{
	PJWRITE pjWrite = malloc (sizeof(JWRITE));
	memset(pjWrite , 0 , sizeof(JWRITE) - sizeof(pjWrite->filler));
	// The JSON is written in the current job ccsid - not with the delimiters
	// of the moment: those are for parsing paths, and a caller may have set
	// them to another ccsid with jx_SetDelimiters() (IceBreak and programs
	// compiled in 277 in a job of 285 or 1148 wrote [ ] { } in 277 since ddce225, #140).
	// An explicit targetCcsid is applied by jx_AsJsonTextMem after this.
	#pragma convert(1252)
	XlateBufferQ(&pjWrite->braBeg , "[]{}\\\"" , 6, 1252 ,0 );
	#pragma convert(0)
	return pjWrite;
}
/* ---------------------------------------------------------------------------
	 --------------------------------------------------------------------------- */
void jx_deleteWriter (PJWRITE  pjWrite)
{
	free(pjWrite);
}
/* ---------------------------------------------------------------------------
	 Set the CCSID of a stream file (the object's attribute, not its data)
	 --------------------------------------------------------------------------- */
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
/* ---------------------------------------------------------------------------
	 Open a stream file for writing in a CCSID (#171)
	 A new file is created in that CCSID: createOption is the fopen keyword,
	 "o_ccsid" or "codepage". An existing file is kept - owner, private and
	 *PUBLIC authorities, authorization list, audit value and a symbolic link
	 stay as they are: it is truncated and only its CCSID is changed. Both
	 keywords apply only when fopen creates the file - so the JSON writer
	 deleted the file and created it again (a new object, new authorities),
	 and the others left an existing file in its old CCSID.
	 --------------------------------------------------------------------------- */
FILE * jx_OpenStmfForWrite (PUCHAR fileName, int ccsid, PUCHAR createOption)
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
		jx_StmfNotOpen (fileName);
	}
	return f;
}
/* ---------------------------------------------------------------------------
	 A stream file could not be opened for writing (#174): the writers returned
	 without a word. Now json_error() is *ON and json_message() tells why - and
	 the job log. A successful write leaves the error state as it was.
	 --------------------------------------------------------------------------- */
void jx_StmfNotOpen (PUCHAR fileName)
{
	int err = errno;
	jxMessage[0] = '\0';
	jx_SetMessage( "File %s not open: %s", fileName, strerror(err));
	jx_joblog ( "%s" , jxMessage);
	jxError = true;
}
/* ---------------------------------------------------------------------------
	 --------------------------------------------------------------------------- */
void jx_WriteJsonStmf (PJXNODE pNode, PUCHAR FileName, int Ccsid, LGL trimOut, PJXNODE options)
{
	PNPMPARMLISTADDRP pParms = _NPMPARMLISTADDR();
	PSTREAM pStream;
	PJWRITE pjWrite;
	UCHAR  sigUtf8[]  =  {0xef , 0xbb , 0xbf , 0x00};
	UCHAR  sigUtf16[] =  {0xff , 0xfe , 0x00};

	// Hack for quick fix no bom , just set ccsid negative
	BOOL   makeBomCode  = Ccsid > 0;
	Ccsid = Ccsid < 0  ? - Ccsid : Ccsid;



	if (pNode == NULL) return;

	pjWrite = jx_newWriter();

	pjWrite->outFile  = jx_OpenStmfForWrite ( strTrim(FileName) , Ccsid , "o_ccsid");
	if (pjWrite->outFile == NULL) { // json_error() / json_message() tell why (#174)
		jx_deleteWriter(pjWrite);
		return;
	}

	pStream = stream_new (4096);
	pStream->writer = jx_fileWriter;
	pStream->handle = pjWrite;

	pjWrite->doTrim = (pParms->OpDescList && pParms->OpDescList->NbrOfParms >= 4 && trimOut == OFF) ? FALSE : TRUE;
	pjWrite->iconv  = XlateOpenDescriptor(OutputCcsid , Ccsid , false);

	if (makeBomCode) {
		switch(Ccsid) {
			case 1208 :
				fputs (sigUtf8, pjWrite->outFile );
				break;
			case 1200 :
				fputs (sigUtf16, pjWrite->outFile );
				break;
		}
	}

	// The [ ] { } \ " are those of the job CCSID for every target CCSID: jx_newWriter
	// sets them (#140) and the iconv above converts them with the rest. (Here was an
	// "if (Ccsid = 1208 || Ccsid== 1252)" - an assignment, so it always ran and
	// repeated what jx_newWriter does: #173)

	jx_AsJsonStream (pNode , pStream);

	stream_delete (pStream);
	fclose(pjWrite->outFile);
	iconv_close(pjWrite->iconv);
	jx_deleteWriter(pjWrite);
}
