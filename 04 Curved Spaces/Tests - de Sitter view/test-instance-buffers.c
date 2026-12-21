//	test-instance-buffers.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
//
//	Tests of WriteDeSitterObjects() and DeSitterObjectBands() in CurvedSpacesDirichlet.c,
//	which hand the de Sitter view's kept objects to the renderer's instance buffers:
//	every object's proper placement and entry, in the three orders the renderer draws,
//	nothing written past the end, and the bands of equal proper depth.
//
//	usage:	test-instance-buffers <space.gen> <build radius> ...
#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

extern ModelData *LoadSpace(const char *aPath, double aBuildRadius);

static unsigned int		gFailures = 0;
static unsigned long	gChecks = 0;
#define CHECK(cond, ...)	do { gChecks++; if (!(cond)) { gFailures++; if (gFailures < 40) { printf("    FAIL: "); printf(__VA_ARGS__); printf("\n"); } } } while (0)

static uint64_t SortBits(double aCosh)
{
	//	Version 6.3.5:  the bits of cosh d by which the collector sorts a row:  rounded to the nearest
	//	2^-20 of cosh d (see DE_SITTER_SORT_MASK)
	uint64_t	theBits;

	memcpy(&theBits, &aCosh, sizeof(theBits));
	return (theBits + DE_SITTER_SORT_HALF) & DE_SITTER_SORT_MASK;
}

static void SetObserver(ModelData *md, uint64_t *aState, double aReach, bool aMirror, Matrix *aViewMatrix)
{
	//	a random orientation and a random place within aReach of the basepoint, brought back
	//	into the central tile as the program does;  with aMirror, a mirror-reversed observer
	Matrix	theRotation, theTranslation, thePlacement, theMirror;

	MatrixRotation(&theRotation, 6.0 * RandomFraction(aState) - 3.0, 6.0 * RandomFraction(aState) - 3.0, 6.0 * RandomFraction(aState) - 3.0);
	MatrixTranslation(&theTranslation, md->itsSpaceType,
		aReach * (2.0 * RandomFraction(aState) - 1.0), aReach * (2.0 * RandomFraction(aState) - 1.0), aReach * (2.0 * RandomFraction(aState) - 1.0));
	MatrixProduct(&theRotation, &theTranslation, &thePlacement);
	if (aMirror)
	{
		MatrixIdentity(&theMirror);
		theMirror.m[0][0]	= -1.0;
		theMirror.itsParity	= ImageNegative;
		MatrixProduct(&theMirror, &thePlacement, &thePlacement);
	}
	StayInDirichletDomain(md->itsDirichletDomain, &thePlacement);
	md->itsUserBodyPlacement = thePlacement;
	MatrixGeometricInverse(&md->itsUserBodyPlacement, aViewMatrix);
}

static void ShowAllRows(ModelData *md)
{
	unsigned int	s;

	SetObjectShown(md, ObjectSlotCenter, true);
	SetObjectShown(md, ObjectSlotFace, true);
	SetObjectShown(md, ObjectSlotVertex, true);
	SetNumSeveralKinds(md, MAX_SEVERAL_KINDS);
	for (s = ObjectSlotSeveral; s < NUM_OBJECT_SLOTS; s++)
	{
		SetObjectShown(md, (ObjectSlot) s, true);
		SetObjectCount(md, (ObjectSlot) s, (s & 1) ? 64 : 9);
	}
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, true);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		SetRowOrientation(md, (ObjectSlot) s, OrientationRandom);
		SetRowSize(md, (ObjectSlot) s, SizeRandom, 0.3, 0.0);
	}
	RefreshAllScatterPoints(md);
	RefreshAllVariety(md);
}

#define MAX_OBJECTS	65536

static bool SameMatrix(const simd_float4x4 *a, double b[4][4])
{
	simd_float4x4	c = ConvertMatrix44ToSIMD(b);
	return memcmp(a, &c, sizeof(simd_float4x4)) == 0;
}

static void TestSpace(const char *aPath, double aBuildRadius, uint64_t aSeed)
{
	static DeSitterObject	theObjects[MAX_OBJECTS];
	static simd_float4x4	thePlain[MAX_OBJECTS + 1], theReflected[MAX_OBJECTS + 1], theFull[MAX_OBJECTS + 1];
	static uint32_t			thePlainEntries[MAX_OBJECTS + 1], theReflectedEntries[MAX_OBJECTS + 1], theFullEntries[MAX_OBJECTS + 1];
	static const unsigned int	theBandCounts[] = {1, 2, 5, 16};
	ModelData		*md;
	Matrix			theView;
	uint64_t		theState = aSeed;
	unsigned int	s, v, i, b, n, theNum, theNumPlain, theNumReflected, thePlainIndex, theReflectedIndex,
					theEdges[18], theTotalObjects = 0, theTotalPlain = 0, theTotalReflected = 0, theBandHistogram[16] = {0};
	bool			theCapped;
	double			theProper[4][4], theChi, theWidth;
	const char		*theName = strrchr(aPath, '/') ? strrchr(aPath, '/') + 1 : aPath;
	simd_float4x4	theGuard;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	md->itsDepthCuesAvailable = true;
	//	Version 6.3.2:  the view keeps every object of the tiles that it draws, so the tiles
	//	are drawn to depth 2, where each row's objects fit the list (MAX_OBJECTS).
	SetDepthTrim(md, 2.0);
	ShowAllRows(md);
	memset(&theGuard, 0x5A, sizeof(theGuard));

	for (v = 0; v < 6; v++)
	{
		SetObserver(md, &theState, (v == 0 ? 0.0 : 0.6 * DirichletDomainOutradius(md->itsDirichletDomain)), (v & 1) != 0, &theView);
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		{
			//	every direction for some observers, a wide view for the others
			theNum = CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theView,
						(v & 2) ? 1600.0 : 0.0, (v & 2) ? 900.0 : 0.0, 1.0, 0.3, theObjects, MAX_OBJECTS, &theCapped);
			CHECK( ! theCapped, "%s row %u: capped", theName, s);

			for (i = 0; i <= theNum; i++)
			{
				thePlain[i] = theGuard;  theReflected[i] = theGuard;  theFull[i] = theGuard;
				thePlainEntries[i] = 0xA5A5A5A5u;  theReflectedEntries[i] = 0xA5A5A5A5u;  theFullEntries[i] = 0xA5A5A5A5u;
			}
			theNumPlain = 12345;  theNumReflected = 54321;
			WriteDeSitterObjects(theObjects, theNum, thePlain, theReflected, theFull,
				thePlainEntries, theReflectedEntries, theFullEntries, &theNumPlain, &theNumReflected);
			CHECK(theNumPlain + theNumReflected == theNum, "%s row %u: %u plain + %u reflected != %u", theName, s, theNumPlain, theNumReflected, theNum);

			thePlainIndex = 0;  theReflectedIndex = 0;
			for (i = 0; i < theNum; i++)
			{
				if (i > 0)
					CHECK(SortBits(theObjects[i].itsCoshDistance) >= SortBits(theObjects[i-1].itsCoshDistance), "%s row %u: not sorted", theName, s);	//	version 6.3.5:  as the sort takes them
				DeSitterProperPlacement(&theObjects[i].itsMatrix, theProper);
				if (theObjects[i].itsMatrix.itsParity == ImagePositive)
				{
					CHECK(thePlainIndex < theNumPlain && SameMatrix(&thePlain[thePlainIndex], theProper), "%s row %u object %u: plain matrix", theName, s, i);
					CHECK(thePlainEntries[thePlainIndex] == theObjects[i].itsEntry, "%s row %u object %u: plain entry", theName, s, i);
					thePlainIndex++;
				}
				else
				{
					CHECK(theReflectedIndex < theNumReflected && SameMatrix(&theReflected[theReflectedIndex], theProper), "%s row %u object %u: reflected matrix", theName, s, i);
					CHECK(theReflectedEntries[theReflectedIndex] == theObjects[i].itsEntry, "%s row %u object %u: reflected entry", theName, s, i);
					theReflectedIndex++;
				}
				CHECK(SameMatrix(&theFull[theNum - 1 - i], theProper), "%s row %u object %u: full matrix", theName, s, i);
				CHECK(theFullEntries[theNum - 1 - i] == theObjects[i].itsEntry, "%s row %u object %u: full entry", theName, s, i);
				CHECK(theObjects[i].itsEntry < VARIETY_POOL_SIZE, "%s row %u object %u: entry out of range", theName, s, i);
			}
			CHECK(thePlainIndex == theNumPlain && theReflectedIndex == theNumReflected, "%s row %u: counts", theName, s);
			//	nothing written past the end
			CHECK(memcmp(&thePlain[theNumPlain], &theGuard, sizeof(theGuard)) == 0
			   && memcmp(&theReflected[theNumReflected], &theGuard, sizeof(theGuard)) == 0
			   && memcmp(&theFull[theNum], &theGuard, sizeof(theGuard)) == 0
			   && thePlainEntries[theNumPlain] == 0xA5A5A5A5u && theReflectedEntries[theNumReflected] == 0xA5A5A5A5u && theFullEntries[theNum] == 0xA5A5A5A5u,
			   "%s row %u: wrote past the end", theName, s);

			//	without entries
			WriteDeSitterObjects(theObjects, theNum, thePlain, theReflected, theFull, NULL, NULL, NULL, &theNumPlain, &theNumReflected);
			CHECK(theNumPlain == thePlainIndex && theNumReflected == theReflectedIndex, "%s row %u: counts without entries", theName, s);

			//	the bands
			for (n = 0; n < sizeof(theBandCounts)/sizeof(theBandCounts[0]); n++)
			{
				for (b = 0; b <= 17; b++)
					theEdges[b] = 0xFFFFFFFFu;
				DeSitterObjectBands(theObjects, theNum, theBandCounts[n], theEdges);
				theWidth = 0.5 * PI / theBandCounts[n];
				CHECK(theEdges[0] == 0 && theEdges[theBandCounts[n]] == theNum, "%s row %u: band ends", theName, s);
				CHECK(theEdges[theBandCounts[n] + 1] == 0xFFFFFFFFu, "%s row %u: wrote past the last band edge", theName, s);
				for (b = 0; b < theBandCounts[n]; b++)
				{
					CHECK(theEdges[b] <= theEdges[b + 1] && theEdges[b + 1] <= theNum, "%s row %u: band %u edges %u %u", theName, s, b, theEdges[b], theEdges[b + 1]);
					for (i = theEdges[b]; i < theEdges[b + 1] && i < theNum; i++)
					{
						theChi = acos(1.0 / theObjects[i].itsCoshDistance);
						CHECK(theChi >= b * theWidth - 1.0e-12 && theChi < (b + 1) * theWidth + 1.0e-12,
							"%s row %u object %u: chi %.6f not in band %u of %u", theName, s, i, theChi, b, theBandCounts[n]);
						if (theBandCounts[n] == 16)
							theBandHistogram[b]++;
					}
				}
			}

			theTotalObjects		+= theNum;
			theTotalPlain		+= theNumPlain;
			theTotalReflected	+= theNumReflected;
		}
	}
	printf("%s: %u objects (%u plain, %u mirror-reversed);  per band of 16:", theName, theTotalObjects, theTotalPlain, theTotalReflected);
	for (b = 0; b < 16; b++)
		printf(" %u", theBandHistogram[b]);
	printf("\n");
}

int main(int argc, char **argv)
{
	int				i;
	unsigned int	theEdges[17];

	//	no objects at all
	for (i = 0; i <= 16; i++)
		theEdges[i] = 77;
	DeSitterObjectBands(NULL, 0, 16, theEdges);
	for (i = 0; i <= 16; i++)
		CHECK(theEdges[i] == 0, "empty list: edge %d is %u", i, theEdges[i]);

	for (i = 1; i + 1 < argc; i += 2)
		TestSpace(argv[i], atof(argv[i + 1]), 20261207u + i);
	printf("%lu checks, %s (%u failures)\n", gChecks, gFailures == 0 ? "ALL PASSED" : "FAILED", gFailures);
	return (gFailures == 0 ? 0 : 1);
}
