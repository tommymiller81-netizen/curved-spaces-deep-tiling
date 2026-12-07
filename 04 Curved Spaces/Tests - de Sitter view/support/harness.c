//	harness.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
//
//	What the tests need besides the program's C code:  the two functions that the
//	platform's own code normally provides, and LoadSpace(), which builds a space's tiling
//	from its generator file as the program does.
#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

//	The platform-dependent code normally provides these two.
ErrorText GetFileContents(const Char16 *aDirectory, const Char16 *aFileName, unsigned int *aNumRawBytes, Byte **someRawBytes)
{
	(void) aDirectory; (void) aFileName;
	*aNumRawBytes = 0; *someRawBytes = NULL;
	return u"GetFileContents() is not available in the tests.";
}
void FreeFileContents(unsigned int *aNumRawBytes, Byte **someRawBytes)
{
	if (aNumRawBytes != NULL) *aNumRawBytes = 0;
	if (someRawBytes != NULL) { free(*someRawBytes); *someRawBytes = NULL; }
}

static void PrintErrorText(ErrorText anError)
{
	const Char16 *c;
	for (c = anError; c != NULL && *c != 0; c++)
		fputc(*c < 128 ? (int) *c : '?', stderr);
	fputc('\n', stderr);
}

ModelData *LoadSpace(const char *aPath, double aBuildRadius)
{
	FILE		*f;
	long		n;
	Byte		*theText;
	ModelData	*md;
	ErrorText	theError;

	f = fopen(aPath, "rb");
	if (f == NULL) { fprintf(stderr, "can't open %s\n", aPath); return NULL; }
	fseek(f, 0, SEEK_END); n = ftell(f); fseek(f, 0, SEEK_SET);
	theText = (Byte *) malloc(n + 1);
	if (fread(theText, 1, n, f) != (size_t) n) { fclose(f); free(theText); return NULL; }
	theText[n] = 0;
	fclose(f);

	md = (ModelData *) calloc(1, SizeOfModelData());
	SetUpModelData(md);
	md->itsRequestedBuildRadius = aBuildRadius;
	theError = LoadGeneratorFile(md, theText);
	free(theText);
	if (theError != NULL) { PrintErrorText(theError); free(md); return NULL; }
	return md;
}
