//	test-kept-objects.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
//
//	Tests of the objects that the de Sitter view keeps in a hyperbolic space
//	(CollectDeSitterObjects() and DeSitterObjectNumber() in CurvedSpacesDirichlet.c):
//	1.  the numbers u that decide what is kept are uniform and independent;
//	2.  the objects kept are exactly those of a plain count straight from the definitions,
//	    with the same matrices, and their number has the expected mean;
//	3.  an object that shows in the view is never left out;
//	4.  the kept objects fill the proper volume of the static universe evenly, which is the
//	    count dN/dz = n 4π √(z(z+2))/(z+1)³ in redshift;
//	5.  how long it takes;
//	6.  the kept objects by redshift follow 1/(z+1)³;
//	7.  and so they do on the average over other sets of numbers on the same tiles;
//	8.  a telescope tiling keeps the same objects as the full tiling, where both hold the tiles;
//	9.  the deep tiling keeps the full tiling's objects, and the full tiling's come back with it;
//	10. (version 6.3) rows of 64 or fewer keep the objects of version 6.2.2.
//
//	usage:	test-kept-objects													part 1 alone
//			test-kept-objects <space.gen> <build radius> ...				parts 2 to 6, for each space
//			test-kept-objects other <space.gen> <build radius> <sets>		part 7
//			test-kept-objects telescope <space.gen> <build radius> <cone depth> <cone half-angle> ...
//																				part 8, for each space
//			test-kept-objects deep <space.gen> <build radius> <field of view> <0 or 1> ...
//																				part 9, for each space
//																				(1:  some tiles empty)
//			test-kept-objects dense <space.gen> <build radius> ...			part 10, for each space
#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <time.h>

extern ModelData *LoadSpace(const char *aPath, double aBuildRadius);

static unsigned int	gFailures = 0;
#define CHECK(cond, ...)	do { if (!(cond)) { gFailures++; printf("    FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

static double Now(void)
{
	struct timespec	t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return (double) t.tv_sec + 1.0e-9 * (double) t.tv_nsec;
}

static uint32_t SeedOfCell(Honeycell *aCell)
{
	//	as ThinningSeedsTask() makes it, written out again here
	uint64_t	theState;

	theState = TileHash(&aCell->itsMatrix) ^ 0x6A09E667F3BCC909ull;
	return (uint32_t)(SplitMix64(&theState) >> 32);
}


//	------------------------------------------------------------------
//	1.  The numbers u
//	------------------------------------------------------------------

static double ChiSquare(const unsigned int *aHistogram, unsigned int aNumBins, double aTotal)
{
	double			theExpected = aTotal / aNumBins,
					theSum = 0.0;
	unsigned int	i;

	for (i = 0; i < aNumBins; i++)
		theSum += ((double) aHistogram[i] - theExpected) * ((double) aHistogram[i] - theExpected) / theExpected;
	return theSum;
}

static void TestNumbers(void)
{
	static const unsigned int	theSizes[] = {1, 2, 3, 6, 12, 20, 64};
	enum { N = 2000000, BINS = 100 };
	unsigned int	theHistA[BINS], theHistB[BINS], theHistMin[BINS], theHist3[512];
	unsigned int	s, n, i, k, theMinCount;
	uint64_t		theState = 12345;
	double			u[64], m, sumA, sumB, sumAB, sumAA, sumBB, r,
					sumRow, sumRowRow, sumARow, sumNext, sumNextNext, sumANext, uRow, uNext;
	uint32_t		theSeed;

	printf("1. The numbers u (DeSitterObjectNumber)\n");
	for (s = 0; s < sizeof(theSizes)/sizeof(theSizes[0]); s++)
	{
		n = theSizes[s];
		memset(theHistA, 0, sizeof(theHistA));
		memset(theHistB, 0, sizeof(theHistB));
		memset(theHistMin, 0, sizeof(theHistMin));
		memset(theHist3, 0, sizeof(theHist3));
		sumA = sumB = sumAB = sumAA = sumBB = 0.0;
		sumRow = sumRowRow = sumARow = sumNext = sumNextNext = sumANext = 0.0;
		theMinCount = 0;
		for (i = 0; i < N; i++)
		{
			//	half the seeds random, half consecutive (the hardest case for a weak hash)
			theSeed = ((i & 1) ? (uint32_t)(SplitMix64(&theState) >> 32) : (uint32_t)(i >> 1));
			m = 2.0;
			for (k = 0; k < n; k++)
			{
				u[k] = DeSitterObjectNumber(theSeed, (ObjectSlot)(i % NUM_OBJECT_SLOTS), n, k);
				if (u[k] < m)
					m = u[k];
			}
			for (k = 0; k < n; k++)
			{
				if ( ! (u[k] > 0.0 && u[k] < 1.0) )
					CHECK(false, "u out of range: %g", u[k]);
				if (u[k] == m)
					theMinCount++;
			}
			theHistA[(unsigned int)(u[0] * BINS)]++;
			theHistB[(unsigned int)(u[n - 1] * BINS)]++;
			//	the smallest of n uniform numbers:  1 - (1 - m)^n is uniform
			theHistMin[(unsigned int)((1.0 - pow(1.0 - m, (double) n)) * BINS * 0.999999999999)]++;
			if (n >= 3)
				theHist3[((unsigned int)(u[0] * 8) << 6) | ((unsigned int)(u[1] * 8) << 3) | (unsigned int)(u[2] * 8)]++;
			sumA += u[0];  sumAA += u[0] * u[0];
			if (n >= 2)
			{
				sumB += u[1];  sumBB += u[1] * u[1];  sumAB += u[0] * u[1];
			}
			//	another row of the same tile, and the tile with the next seed
			uRow	= DeSitterObjectNumber(theSeed, (ObjectSlot)((i + 1) % NUM_OBJECT_SLOTS), n, 0);
			uNext	= DeSitterObjectNumber(theSeed + 1, (ObjectSlot)(i % NUM_OBJECT_SLOTS), n, 0);
			sumRow += uRow;  sumRowRow += uRow * uRow;  sumARow += u[0] * uRow;
			sumNext += uNext;  sumNextNext += uNext * uNext;  sumANext += u[0] * uNext;
		}
		printf("  n = %2u:  chi2(99) first %.0f, last %.0f, smallest %.0f", n,
			ChiSquare(theHistA, BINS, N), ChiSquare(theHistB, BINS, N), ChiSquare(theHistMin, BINS, N));
		CHECK(ChiSquare(theHistA, BINS, N) < 160.0, "first number not uniform");
		CHECK(ChiSquare(theHistB, BINS, N) < 160.0, "last number not uniform");
		CHECK(ChiSquare(theHistMin, BINS, N) < 160.0, "smallest number has the wrong law");
		CHECK(theMinCount == N, "the smallest number isn't unique (%u of %u)", theMinCount, (unsigned int) N);
		printf(";  mean %.5f, variance %.5f", sumA / N, sumAA / N - (sumA / N) * (sumA / N));
		CHECK(fabs(sumA / N - 0.5) < 0.001, "mean");
		CHECK(fabs(sumAA / N - (sumA / N) * (sumA / N) - 1.0/12.0) < 0.0005, "variance");
		if (n >= 2)
		{
			r = (sumAB / N - (sumA / N) * (sumB / N))
			  / sqrt((sumAA / N - (sumA / N) * (sumA / N)) * (sumBB / N - (sumB / N) * (sumB / N)));
			printf(";  r(u0,u1) %+.5f", r);
			CHECK(fabs(r) < 4.0 / sqrt((double) N), "objects of a tile correlated");
		}
		r = (sumARow / N - (sumA / N) * (sumRow / N))
		  / sqrt((sumAA / N - (sumA / N) * (sumA / N)) * (sumRowRow / N - (sumRow / N) * (sumRow / N)));
		printf(";  r(rows) %+.5f", r);
		CHECK(fabs(r) < 4.0 / sqrt((double) N), "rows correlated");
		r = (sumANext / N - (sumA / N) * (sumNext / N))
		  / sqrt((sumAA / N - (sumA / N) * (sumA / N)) * (sumNextNext / N - (sumNext / N) * (sumNext / N)));
		printf(";  r(next seed) %+.5f", r);
		CHECK(fabs(r) < 4.0 / sqrt((double) N), "neighboring seeds correlated");
		if (n >= 3)
		{
			printf(";  chi2(511) of (u0,u1,u2) %.0f", ChiSquare(theHist3, 512, N));
			CHECK(ChiSquare(theHist3, 512, N) < 660.0, "triples not uniform");
		}
		printf("\n");
	}

	//	The small numbers decide what is kept far away:  the fraction below P must be P.
	{
		static const double			theP[] = {1.0e-2, 1.0e-4, 1.0e-6};
		static const unsigned int	theNs[] = {1, 20, 64};
		const unsigned int			theTrials = 100000000u;
		unsigned int				theCounts[3][3], p, q;
		double						theExpected, theSigma, v;

		memset(theCounts, 0, sizeof(theCounts));
		for (i = 0; i < theTrials; i++)
			for (q = 0; q < 3; q++)
			{
				v = DeSitterObjectNumber((uint32_t) i, ObjectSlotSeveral, theNs[q], (i * 7u + 3u) % theNs[q]);
				for (p = 0; p < 3; p++)
					if (v < theP[p])
						theCounts[q][p]++;
			}
		for (q = 0; q < 3; q++)
			for (p = 0; p < 3; p++)
			{
				theExpected	= theTrials * theP[p];
				theSigma	= sqrt(theExpected);
				printf("  n = %2u:  %u of 1e8 numbers below %g (expected %.0f +- %.0f)\n",
					theNs[q], theCounts[q][p], theP[p], theExpected, theSigma);
				CHECK(fabs(theCounts[q][p] - theExpected) < 4.5 * theSigma, "small numbers have the wrong frequency");
			}
	}

	//	A tile's objects are kept independently of one another:  the number of a tile's n numbers
	//	that lie below P must follow the binomial law, with the mean nP and the variance nP(1 − P).
	{
		static const unsigned int	theNs[] = {4, 20, 64};
		static const double			theP[] = {0.3, 0.005};
		const unsigned int			theTiles = 1000000u;
		unsigned int				q, p, t, theCount;
		double						theSum, theSumOfSquares, theMean, theVariance, theBinomialMean, theBinomialVariance,
									theMeanSigma, theVarianceSigma;

		for (q = 0; q < 3; q++)
			for (p = 0; p < 2; p++)
			{
				n = theNs[q];
				theSum = theSumOfSquares = 0.0;
				for (t = 0; t < theTiles; t++)
				{
					theSeed		= (uint32_t)(SplitMix64(&theState) >> 32);
					theCount	= 0;
					for (k = 0; k < n; k++)
						if (DeSitterObjectNumber(theSeed, (ObjectSlot)(t % NUM_OBJECT_SLOTS), n, k) < theP[p])
							theCount++;
					theSum			+= theCount;
					theSumOfSquares	+= (double) theCount * (double) theCount;
				}
				theMean				= theSum / theTiles;
				theVariance			= theSumOfSquares / theTiles - theMean * theMean;
				theBinomialMean		= n * theP[p];
				theBinomialVariance	= n * theP[p] * (1.0 - theP[p]);
				theMeanSigma		= sqrt(theBinomialVariance / theTiles);
				//	the variance of a sample variance:  (the fourth central moment − σ⁴)/N,
				//	and the binomial law's fourth central moment is σ² (1 + 3 (n − 2) P (1 − P))
				theVarianceSigma	= sqrt((theBinomialVariance * (1.0 + 3.0 * (n - 2.0) * theP[p] * (1.0 - theP[p]))
										- theBinomialVariance * theBinomialVariance) / theTiles);
				printf("  n = %2u:  numbers below %g in a tile, over 1e6 tiles:  mean %.5f (binomial %.5f, %+.2f sigma), variance %.5f (binomial %.5f, %+.2f sigma)\n",
					n, theP[p], theMean, theBinomialMean, (theMean - theBinomialMean) / theMeanSigma,
					theVariance, theBinomialVariance, (theVariance - theBinomialVariance) / theVarianceSigma);
				CHECK(fabs(theMean - theBinomialMean) < 4.5 * theMeanSigma, "the number kept in a tile has the wrong mean");
				CHECK(fabs(theVariance - theBinomialVariance) < 4.5 * theVarianceSigma, "the number kept in a tile has the wrong variance");
			}
	}
}


//	------------------------------------------------------------------
//	2.  The collector against a plain count
//	------------------------------------------------------------------

//	A tally of one observer's objects by z + 1 = cosh d, for parts 4 and 6:  the objects kept,
//	and the sums over all the objects, kept or not, of their probabilities p = 1/cosh³ d,
//	of p (1 − p) and of p².  One observer's objects are kept independently of one another,
//	so the number kept in a bin has the mean Σp and the variance Σp(1 − p) exactly.
#define MAX_TALLY_BINS	24
typedef struct
{
	unsigned int	itsNumBins;
	double			itsEdges[MAX_TALLY_BINS + 1],	//	in cosh d, increasing
					itsKept[MAX_TALLY_BINS],
					itsExpected[MAX_TALLY_BINS],	//	Σp
					itsVariance[MAX_TALLY_BINS],	//	Σp(1 − p)
					itsSquares[MAX_TALLY_BINS];		//	Σp²
} Tally;
static Tally	*gTally = NULL;	//	PlainCount() adds to this one, if any

//	Part 7 repeats the plain count with other sets of numbers:  PlainCount() changes
//	every tile's seed by this, with an exclusive or (0 for the program's own numbers).
static uint32_t	gSeedChange = 0;

static void ClearTally(Tally *aTally, unsigned int aNumBins, const double *someEdges)
{
	unsigned int	i;

	memset(aTally, 0, sizeof(Tally));
	aTally->itsNumBins = aNumBins;
	for (i = 0; i <= aNumBins; i++)
		aTally->itsEdges[i] = someEdges[i];
}

//	part 6's tally, by redshift, over one observer in each space,
//	and each space's own chi-square for its observer
#define NUM_Z_BINS	9
#define MAX_SPACES	16
static const double	gZBinEdges[NUM_Z_BINS + 1] = {1.0, 1.5, 2.0, 3.0, 5.0, 9.0, 17.0, 33.0, 65.0, 256.0};
static Tally		gRedshiftTally;
static double		gSpaceChi2[MAX_SPACES];
static unsigned int	gNumSpaces = 0;

//	part 4's check (c), added up over the first observer of each space
static double		gNumbersChi2	= 0.0;
static unsigned int	gNumbersDegrees	= 0;

typedef struct
{
	double			itsCosh;
	unsigned int	itsCell,
					itsIndex,
					itsEntry;
	Vector			itsCenter;	//	in the observer's coordinates
	Matrix			itsMatrix;
} RefObject;

static int CompareRef(const void *a, const void *b)
{
	double d = ((const RefObject *) a)->itsCosh - ((const RefObject *) b)->itsCosh;
	return (d < 0.0 ? -1 : (d > 0.0 ? +1 : 0));
}

//	Every object of the row, straight from the definitions, with no shortcuts:
//	which objects a tile shows, each object's number, the rule u cosh³ d < 1.
//	Returns the number kept;  *aNumShown counts the objects shown before thinning
//	and *anExpected adds up their probabilities 1/cosh³ d (0 from cosh d = 256 on).
static unsigned int PlainCount(
	ModelData *md, ObjectSlot aSlot, ObjectLocation aLocation, Matrix *aViewMatrix,
	RefObject *someObjects, unsigned int aMax, double *aNumShown, double *anExpected, double *aVariance)
{
	Honeycomb		*theHoneycomb = md->itsHoneycomb;
	unsigned int	theNum = 0, theNumAnchors, theGroup = aSlot, theFirst = 0, theCount, i, k;
	bool			theDifferentFlag = false, theFillFlag, theViewIsPlain, theTilePlain;
	double			theLimit, theTileCosh, u, c;
	Vector			thePoint, theWorld, theCenter, theTileCenterInView;
	Matrix			thePlacement, theTileView;
	uint32_t		theSeed, theScatterSeed;
	Honeycell		*theCell;

	*aNumShown	= 0.0;
	*anExpected	= 0.0;
	*aVariance	= 0.0;
	switch (aLocation)
	{
		case ObjectsAtFaceCenters:	theNumAnchors = md->itsNumFaceCenters;		break;
		case ObjectsAtVertices:		theNumAnchors = md->itsNumVertexClasses;	break;
		case ObjectsScattered:
			theGroup			= PointsSlot(md, aSlot);
			theFirst			= SeveralCapFirst(md, aSlot);
			theDifferentFlag	= md->itsObjects[theGroup].itsDifferentPerTile;
			theNumAnchors		= SeveralCap(md, aSlot);
			if ( ! theDifferentFlag )
			{
				if (theFirst >= md->itsNumScatterPoints[theGroup])
					theNumAnchors = 0;
				else if (theNumAnchors > md->itsNumScatterPoints[theGroup] - theFirst)
					theNumAnchors = md->itsNumScatterPoints[theGroup] - theFirst;
			}
			break;
		default:					theNumAnchors = 1;	break;
	}
	if (theNumAnchors == 0)
		return 0;

	theFillFlag = TileFillActive(md);
	if (theFillFlag)
		RefreshTileFill(md);
	theLimit		= cosh(EffectiveHorizonRadius(md) + DirichletDomainOutradius(md->itsDirichletDomain));
	theViewIsPlain	= (aViewMatrix->itsParity == ImagePositive);

	for (i = 0; i < theHoneycomb->itsNumCells; i++)
	{
		theCell = &theHoneycomb->itsCells[i];
		VectorTimesMatrix(&theCell->itsCellCenterInWorldSpace, aViewMatrix, &theTileCenterInView);
		theTileCosh = theTileCenterInView.v[3];
		if (theTileCosh >= theLimit)
			continue;
		if (theFillFlag && TileFillRowEmpty(theCell->itsFillWord, aSlot))
			continue;
		theSeed			= SeedOfCell(theCell);
		theScatterSeed	= theCell->itsScatterSeed;
		theTilePlain	= ((theCell->itsMatrix.itsParity == ImagePositive) == theViewIsPlain);
		theCount		= theNumAnchors;
		if (aLocation == ObjectsScattered && theFillFlag)
		{
			theCount = TileFillCount(theCell->itsFillWord, aSlot - ObjectSlotSeveral);
			if (theCount > theNumAnchors)
				theCount = theNumAnchors;
		}
		MatrixProduct(&theCell->itsMatrix, aViewMatrix, &theTileView);
		for (k = 0; k < theCount; k++)
		{
			switch (aLocation)
			{
				case ObjectsAtFaceCenters:
					if (md->itsFaceCenterKinds[k] == FaceCenterSecondary
					 || (md->itsFaceCenterKinds[k] == FaceCenterSelfPaired && ! theTilePlain))
						continue;
					thePoint = md->itsFaceCenters[k];
					ObjectAnchorPlacement(SpaceHyperbolic, &thePoint, &thePlacement);
					break;
				case ObjectsAtVertices:
					if (md->itsVertexOwnership != NULL && ((md->itsVertexOwnership[i] >> k) & 1) == 0)
						continue;
					thePoint = md->itsVertexRepresentatives[k];
					ObjectAnchorPlacement(SpaceHyperbolic, &thePoint, &thePlacement);
					break;
				case ObjectsScattered:
					thePoint = (theDifferentFlag ?
						md->itsScatterPool[theGroup][((theScatterSeed & 0xFFFFu) + (theFirst + k) * (theScatterSeed >> 16)) & (SCATTER_POOL_SIZE - 1)] :
						md->itsScatterPoints[theGroup][theFirst + k]);
					MatrixTranslationToPoint(&thePlacement, SpaceHyperbolic, &thePoint);
					break;
				default:
					thePoint = (Vector){{0.0, 0.0, 0.0, 1.0}};
					MatrixIdentity(&thePlacement);
					break;
			}
			VectorTimesMatrix(&thePoint, &theCell->itsMatrix, &theWorld);
			VectorTimesMatrix(&theWorld, aViewMatrix, &theCenter);
			c = theCenter.v[3];
			*aNumShown += 1.0;
			if (c < DE_SITTER_MAX_COSH)
			{
				*anExpected	+= 1.0 / (c * c * c);
				*aVariance	+= (1.0 / (c * c * c)) * (1.0 - 1.0 / (c * c * c));
			}
			u = DeSitterObjectNumber(theSeed ^ gSeedChange, aSlot, theNumAnchors, k);
			if (gTally != NULL && c < DE_SITTER_MAX_COSH
			 && c >= gTally->itsEdges[0] && c < gTally->itsEdges[gTally->itsNumBins])
			{
				unsigned int	theBin = 0;
				double			theProbability = 1.0 / (c * c * c);
				while (theBin + 1 < gTally->itsNumBins && c >= gTally->itsEdges[theBin + 1])
					theBin++;
				gTally->itsExpected[theBin]	+= theProbability;
				gTally->itsVariance[theBin]	+= theProbability * (1.0 - theProbability);
				gTally->itsSquares[theBin]	+= theProbability * theProbability;
				if (u * c * c * c < 1.0)
					gTally->itsKept[theBin] += 1.0;
			}
			if (c < DE_SITTER_MAX_COSH && u * c * c * c < 1.0)
			{
				if (theNum < aMax)
				{
					someObjects[theNum].itsCosh		= c;
					someObjects[theNum].itsCell		= i;
					someObjects[theNum].itsIndex	= k;
					someObjects[theNum].itsEntry	= VarietyEntryIndex(md, aSlot, theScatterSeed, k);
					someObjects[theNum].itsCenter	= theCenter;
					MatrixProduct(&thePlacement, &theTileView, &someObjects[theNum].itsMatrix);
				}
				theNum++;
			}
		}
	}
	if (theNum <= aMax)
		qsort(someObjects, theNum, sizeof(RefObject), CompareRef);
	return theNum;
}

static void SetObserver(ModelData *md, uint64_t *aState, double aReach, Matrix *aViewMatrix)
{
	//	a random orientation and a random place within aReach of the basepoint,
	//	brought back into the central tile as the program does
	Matrix	theRotation, theTranslation, thePlacement;

	MatrixRotation(&theRotation, 6.0 * RandomFraction(aState) - 3.0, 6.0 * RandomFraction(aState) - 3.0, 6.0 * RandomFraction(aState) - 3.0);
	MatrixTranslation(&theTranslation, md->itsSpaceType,
		aReach * (2.0 * RandomFraction(aState) - 1.0), aReach * (2.0 * RandomFraction(aState) - 1.0), aReach * (2.0 * RandomFraction(aState) - 1.0));
	MatrixProduct(&theRotation, &theTranslation, &thePlacement);
	StayInDirichletDomain(md->itsDirichletDomain, &thePlacement);
	md->itsUserBodyPlacement = thePlacement;
	MatrixGeometricInverse(&md->itsUserBodyPlacement, aViewMatrix);
}

#define MAX_OBJECTS	400000

static void CompareWithPlainCount(ModelData *md, const char *aName, ObjectSlot aSlot, Matrix *aViewMatrix,
	double *aKeptTotal, double *anExpectedTotal, double *aVarianceTotal)
{
	static DeSitterObject	theObjects[MAX_OBJECTS];
	static RefObject		theRefs[MAX_OBJECTS];
	ObjectLocation	theLocation = SlotDrawLocation(md, aSlot, true);
	unsigned int	theNum, theNumRef, i, j, k, theBad = 0;
	bool			theCapped;
	double			theShown, theExpected, theVariance, theWorst = 0.0, theError;
	Vector			theBase = {{0.0, 0.0, 0.0, 1.0}}, theImage;

	theNum		= CollectDeSitterObjects(md, aSlot, theLocation, aViewMatrix, 0.0, 0.0, 1.0, 0.0, theObjects, MAX_OBJECTS, &theCapped);
	theNumRef	= PlainCount(md, aSlot, theLocation, aViewMatrix, theRefs, MAX_OBJECTS, &theShown, &theExpected, &theVariance);
	CHECK( ! theCapped, "%s slot %d: capped", aName, (int) aSlot);
	CHECK(theNum == theNumRef, "%s slot %d: collector kept %u, plain count %u", aName, (int) aSlot, theNum, theNumRef);
	if (theNum == theNumRef)
	{
		for (i = 0; i < theNum; i++)
		{
			if (i > 0 && theObjects[i].itsCoshDistance < theObjects[i-1].itsCoshDistance)
				theBad++;
			if (fabs(theObjects[i].itsCoshDistance - theRefs[i].itsCosh) > 1.0e-9 * theRefs[i].itsCosh
			 || theObjects[i].itsEntry != theRefs[i].itsEntry)
				theBad++;
			//	the instance matrix:  the same as the plain product, and it takes the basepoint to the object's center
			for (j = 0; j < 4; j++)
				for (k = 0; k < 4; k++)
				{
					theError = fabs(theObjects[i].itsMatrix.m[j][k] - theRefs[i].itsMatrix.m[j][k]) / theRefs[i].itsCosh;
					if (theError > theWorst)
						theWorst = theError;
				}
			if (theObjects[i].itsMatrix.itsParity != theRefs[i].itsMatrix.itsParity)
				theBad++;
			VectorTimesMatrix(&theBase, &theObjects[i].itsMatrix, &theImage);
			for (k = 0; k < 4; k++)
				if (fabs(theImage.v[k] - theRefs[i].itsCenter.v[k]) > 1.0e-9 * theRefs[i].itsCosh)
					theBad++;
		}
		CHECK(theBad == 0, "%s slot %d: %u mismatches", aName, (int) aSlot, theBad);
		CHECK(theWorst < 1.0e-12, "%s slot %d: matrices differ by %g", aName, (int) aSlot, theWorst);
	}
	printf("    slot %2d at %s: %9.0f shown, %6u kept, expected %8.1f +- %.1f%s\n", (int) aSlot,
		theLocation == ObjectsAtCellCenters ? "centers " : theLocation == ObjectsAtFaceCenters ? "faces   " :
		theLocation == ObjectsAtVertices ? "vertices" : "points  ",
		theShown, theNum, theExpected, sqrt(theExpected), (theNum == theNumRef && theBad == 0) ? "" : "   <-- MISMATCH");
	*aKeptTotal		+= theNum;
	*anExpectedTotal	+= theExpected;
	*aVarianceTotal		+= theVariance;
}

//	------------------------------------------------------------------
//	3.  The view:  no object that shows may be left out
//	------------------------------------------------------------------

static double Angle3(const double a[3], const double b[3])
{
	double	theCross[3] = {a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2], a[0]*b[1] - a[1]*b[0]},
			theDot = a[0]*b[0] + a[1]*b[1] + a[2]*b[2];
	return atan2(sqrt(theCross[0]*theCross[0] + theCross[1]*theCross[1] + theCross[2]*theCross[2]), theDot);
}

static double AngleToView(const double n[3], double w, double h, double c)
{
	//	The angle from the direction n to the nearest direction in the view,
	//	the directions (x, y, z) with z > 0, |x| <= z w/c and |y| <= z h/c:  0 inside it.
	double			theCorners[4][3] = {{-w, -h, c}, {w, -h, c}, {w, h, c}, {-w, h, c}},
					theNormal[3], theLength, theDot, p[3], theBest = 1.0e9, theAngle, a[3], b[3], t1[3], t2[3];
	unsigned int	i, j;

	for (i = 0; i < 4; i++)
	{
		theLength = sqrt(theCorners[i][0]*theCorners[i][0] + theCorners[i][1]*theCorners[i][1] + theCorners[i][2]*theCorners[i][2]);
		for (j = 0; j < 3; j++)
			theCorners[i][j] /= theLength;
	}
	if (n[2] > 0.0 && fabs(n[0]) * c <= n[2] * w && fabs(n[1]) * c <= n[2] * h)
		return 0.0;
	for (i = 0; i < 4; i++)
	{
		for (j = 0; j < 3; j++) { a[j] = theCorners[i][j];  b[j] = theCorners[(i + 1) % 4][j]; }
		theNormal[0] = a[1]*b[2] - a[2]*b[1];
		theNormal[1] = a[2]*b[0] - a[0]*b[2];
		theNormal[2] = a[0]*b[1] - a[1]*b[0];
		theLength = sqrt(theNormal[0]*theNormal[0] + theNormal[1]*theNormal[1] + theNormal[2]*theNormal[2]);
		for (j = 0; j < 3; j++)
			theNormal[j] /= theLength;
		theDot = n[0]*theNormal[0] + n[1]*theNormal[1] + n[2]*theNormal[2];
		for (j = 0; j < 3; j++)
			p[j] = n[j] - theDot * theNormal[j];
		//	is the foot p of the perpendicular between a and b?
		t1[0] = a[1]*p[2] - a[2]*p[1];  t1[1] = a[2]*p[0] - a[0]*p[2];  t1[2] = a[0]*p[1] - a[1]*p[0];
		t2[0] = p[1]*b[2] - p[2]*b[1];  t2[1] = p[2]*b[0] - p[0]*b[2];  t2[2] = p[0]*b[1] - p[1]*b[0];
		if (t1[0]*theNormal[0] + t1[1]*theNormal[1] + t1[2]*theNormal[2] >= 0.0
		 && t2[0]*theNormal[0] + t2[1]*theNormal[1] + t2[2]*theNormal[2] >= 0.0)
			theAngle = fabs(asin(theDot > 1.0 ? 1.0 : (theDot < -1.0 ? -1.0 : theDot)));
		else
		{
			theAngle = Angle3(n, a);
			if (Angle3(n, b) < theAngle)
				theAngle = Angle3(n, b);
		}
		if (theAngle < theBest)
			theBest = theAngle;
	}
	return theBest;
}

static void TestView(ModelData *md, const char *aName, uint64_t *aState)
{
	static DeSitterObject	theAll[MAX_OBJECTS], theSeen[MAX_OBJECTS];
	static const double		theSizes[][3] = {{1600.0, 900.0, 1.0}, {900.0, 1600.0, 1.0}, {1200.0, 1200.0, 8.0}, {3840.0, 2160.0, 0.6}};
	static const double		theRadii[] = {0.0, 0.02, 0.3, 0.9};
	Matrix			theView;
	unsigned int	s, v, r, theNumAll, theNumSeen, i, j, theTrue, theMissed, theTotalTrue = 0, theTotalSeen = 0, theTotalAll = 0;
	ObjectLocation	theLocation;
	double			w, h, c, theSine, theTheta, theAngle, n[3], theLength, theSize;
	bool			theCapped;

	printf("3. %s: the view\n", aName);
	for (v = 0; v < 4; v++)
	{
		SetObserver(md, aState, 0.5 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
		w = 0.5 * theSizes[v][0];
		h = 0.5 * theSizes[v][1];
		c = CharacteristicViewSize(theSizes[v][0], theSizes[v][1]) * theSizes[v][2];
		for (r = 0; r < 4; r++)
		{
			theMissed = 0;
			for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			{
				theLocation	= SlotDrawLocation(md, (ObjectSlot) s, true);
				theNumAll	= CollectDeSitterObjects(md, (ObjectSlot) s, theLocation, &theView, 0.0, 0.0, 1.0, 0.0, theAll, MAX_OBJECTS, &theCapped);
				theNumSeen	= CollectDeSitterObjects(md, (ObjectSlot) s, theLocation, &theView, theSizes[v][0], theSizes[v][1], theSizes[v][2], theRadii[r], theSeen, MAX_OBJECTS, &theCapped);
				theTotalAll += theNumAll;  theTotalSeen += theNumSeen;
				//	both lists are sorted by distance, and the second is a part of the first
				j = 0;
				theTrue = 0;
				for (i = 0; i < theNumAll; i++)
				{
					bool	theKept = (j < theNumSeen
									&& theSeen[j].itsCoshDistance == theAll[i].itsCoshDistance
									&& theSeen[j].itsEntry == theAll[i].itsEntry
									//	the matrices' entries and parities, not the bytes of the two structures:
									//	a Matrix ends in padding bytes, which no one sets
									&& memcmp(theSeen[j].itsMatrix.m, theAll[i].itsMatrix.m, sizeof(theAll[i].itsMatrix.m)) == 0
									&& theSeen[j].itsMatrix.itsParity == theAll[i].itsMatrix.itsParity);
					if (theKept)
						j++;
					//	does the object really reach into the view?
					theLength = sqrt(theAll[i].itsMatrix.m[3][0]*theAll[i].itsMatrix.m[3][0] + theAll[i].itsMatrix.m[3][1]*theAll[i].itsMatrix.m[3][1] + theAll[i].itsMatrix.m[3][2]*theAll[i].itsMatrix.m[3][2]);
					theSize = (VarietyActive(md, (ObjectSlot) s) ? (double) md->itsVariety[s][theAll[i].itsEntry].itsSize : 1.0);
					theSine = theRadii[r] * theSize;
					if (theSine > 1.0)
						theSine = 1.0;
					theSine = theSine * theAll[i].itsCoshDistance / (theLength > 1.0e-300 ? theLength : 1.0e-300);	//	tanh rho / tanh d
					theTheta = (theSine >= 1.0 ? PI : asin(theSine));
					if (theLength > 1.0e-12)
					{
						n[0] = theAll[i].itsMatrix.m[3][0] / theLength;
						n[1] = theAll[i].itsMatrix.m[3][1] / theLength;
						n[2] = theAll[i].itsMatrix.m[3][2] / theLength;
						theAngle = AngleToView(n, w, h, c);
					}
					else
						theAngle = 0.0;
					if (theAngle <= theTheta + 1.0e-9)
					{
						theTrue++;
						if ( ! theKept )
							theMissed++;
					}
				}
				CHECK(j == theNumSeen, "%s slot %u: the list with a view isn't part of the list without (%u of %u matched)", aName, s, j, theNumSeen);
				theTotalTrue += theTrue;
			}
			CHECK(theMissed == 0, "%s view %u radius %.2f: %u objects that show were left out", aName, v, theRadii[r], theMissed);
		}
	}
	printf("    %u objects kept in all, %u of them reach into a view, the view test passes %u (never leaves out one that shows)\n",
		theTotalAll, theTotalTrue, theTotalSeen);
	CHECK(theTotalSeen >= theTotalTrue, "view test");
	CHECK(theTotalSeen < 1.3 * theTotalTrue + 50, "the view test keeps too many objects out of view");
}


//	------------------------------------------------------------------
//	4.  The kept objects fill the proper volume evenly
//	------------------------------------------------------------------

static double ProperVolumeWithin(double aCosh)
{
	//	The proper volume of the static universe within the distance d, cosh d = aCosh:
	//	a cap of the unit 3-sphere of angular radius χ, sin χ = tanh d, so cos χ = 1/cosh d,
	//	and the volume is the integral of 4π sin² χ dχ, 2π (χ − sin χ cos χ).
	double	theChi = acos(1.0 / aCosh);

	return 2.0 * PI * (theChi - sin(theChi) * cos(theChi));
}

static void TestProperVolume(ModelData *md, const char *aName, uint64_t *aState)
{
	//	The eight rows of several per tile get 64 objects each, at each tile's own random points
	//	(every row with points of its own).  Before thinning the objects are then spread evenly
	//	through the hyperbolic (optical) space, n = 512/V to the unit volume, V being the tile's
	//	volume.  The view keeps each with probability p = 1/cosh³ d.  The proper geometry of
	//	the static universe is a hemisphere of the unit 3-sphere, sin χ = tanh d.  So
	//
	//	(a)	the sum of p over all the objects of a shell must be n times the shell's proper volume.
	//		Nothing is random here but the objects' places, so the sum scatters by about
	//		the root of the sum of p² only;
	//	(b)	the number of objects kept in a shell must scatter about n times its proper volume
	//		as a Poisson count does;  and
	//	(c)	the number kept in a shell must scatter about the shell's own sum of p with the
	//		variance Σp(1 − p).  Here the objects' places are given and only their numbers are
	//		random, so (c) tells whether the numbers depend on the places.
	//
	//	In redshift, z + 1 = cosh d = 1/cos χ, (a) and (b) say that the kept objects follow
	//	dN/dz = n 4π √(z(z+2))/(z+1)³, whose integral is the proper volume.
	//
	//	The density n is fitted to the shells' sums of p together, each weighted by its scatter
	//	(with 0.2% of the sum added, so that the far shells, whose sums hardly scatter, count
	//	about alike).  It must agree with 512/V for the program's estimate of V, which is good
	//	to a few percent;  the fitted density gives the volume more closely.  (For comparison:
	//	the Weeks manifold, which Hyperbolic First appears to be, has the volume 0.942707, and
	//	the regular dodecahedra with dihedral angles of 90 and 72 degrees, the tiles of
	//	the Mirrored Dodecahedron and of the Seifert-Weber space, have the volumes 4.306208
	//	and 11.199065, by Lobachevsky's formula.  See "Read Me - Tests.txt".)
	//
	//	A shell counts only if the tiling is sure to hold all of its objects.  The tiles reach
	//	the drawing depth plus 1 from the basepoint (HYPERBOLIC_TILING_RADIUS_PADDING), and
	//	an object lies within the outradius of its tile's center, so the shells count out to
	//	(drawing depth) + 1 − (outradius) − (the observer's distance from the basepoint),
	//	and no farther than the drawing depth.
	//
	//	Each observer is tested alone:  the observers of one space share the tiles' numbers,
	//	so their counts may not be added up.
	enum { SHELLS = 17, OBSERVERS = 3 };
	static RefObject	theRefs[MAX_OBJECTS];
	Tally			theTally;
	double			theEdges[SHELLS + 1], theVolumes[SHELLS], theShown, theExpected, theVariance,
					theOutradius, theReach, theWeight, theSumOfSums, theSumOfVolumes, theDensity, theNominalDensity,
					theModel, theDifference, theTolerance, theWorst, theChi2, theNumbersChi2, theLimit;
	unsigned int	s, v, i, theNumShells;
	Matrix			theView;

	//	shells in χ:  0 to 20 degrees, then every 5 degrees to 85 degrees (z = 10.5), then out to z = 16, 32 and 64
	theEdges[0] = 1.0;
	for (i = 1; i <= 14; i++)
		theEdges[i] = 1.0 / cos((15.0 + 5.0 * i) * PI / 180.0);
	theEdges[15] = 17.0;
	theEdges[16] = 33.0;
	theEdges[17] = 65.0;
	for (i = 0; i < SHELLS; i++)
		theVolumes[i] = ProperVolumeWithin(theEdges[i + 1]) - ProperVolumeWithin(theEdges[i]);

	for (s = ObjectSlotSeveral + 1; s < NUM_OBJECT_SLOTS; s++)
		SetOwnPoints(md, (ObjectSlot) s, true);	//	first, so that no row shares the first row's 64 points
	for (s = ObjectSlotSeveral; s < NUM_OBJECT_SLOTS; s++)
	{
		SetObjectCount(md, (ObjectSlot) s, MAX_SCATTERED_OBJECTS);
		SetObjectDifferentPerTile(md, (ObjectSlot) s, true);
	}
	RefreshAllScatterPoints(md);
	theNominalDensity = (double)(MAX_SEVERAL_KINDS * MAX_SCATTERED_OBJECTS) / md->itsVolumeEstimate;
	theOutradius = DirichletDomainOutradius(md->itsDirichletDomain);

	printf("4. %s: the proper volume, with %u objects in each tile (the program's estimate of the tile's volume is %.4f)\n",
		aName, MAX_SEVERAL_KINDS * MAX_SCATTERED_OBJECTS, md->itsVolumeEstimate);
	for (v = 0; v < OBSERVERS; v++)
	{
		SetObserver(md, aState, (v == 0 ? 0.0 : 0.3 * theOutradius), &theView);
		theReach = EffectiveHorizonRadius(md) + 1.0 - theOutradius - acosh(md->itsUserBodyPlacement.m[3][3]);
		if (theReach > EffectiveHorizonRadius(md))
			theReach = EffectiveHorizonRadius(md);
		theLimit = cosh(theReach);
		for (theNumShells = 0; theNumShells < SHELLS && theEdges[theNumShells + 1] <= theLimit; theNumShells++)
			;
		CHECK(theNumShells >= 12, "%s: the tiling is too shallow for this test", aName);
		if (theNumShells < 2)
			continue;

		ClearTally(&theTally, theNumShells, theEdges);
		gTally = &theTally;
		for (s = ObjectSlotSeveral; s < NUM_OBJECT_SLOTS; s++)
		{
			CHECK(SeveralCap(md, (ObjectSlot) s) == MAX_SCATTERED_OBJECTS && md->itsObjects[PointsSlot(md, (ObjectSlot) s)].itsDifferentPerTile,
				"row %u isn't 64 objects at each tile's own points", s);
			(void) PlainCount(md, (ObjectSlot) s, ObjectsScattered, &theView, theRefs, MAX_OBJECTS, &theShown, &theExpected, &theVariance);
		}
		gTally = NULL;

		//	least squares for (sum of p) = n (volume), each shell weighted by its variance
		theSumOfSums = theSumOfVolumes = 0.0;
		for (i = 0; i < theNumShells; i++)
		{
			theWeight		= 1.0 / (theTally.itsSquares[i] + 0.002 * 0.002 * theTally.itsExpected[i] * theTally.itsExpected[i]);
			theSumOfSums	+= theWeight * theTally.itsExpected[i] * theVolumes[i];
			theSumOfVolumes	+= theWeight * theVolumes[i] * theVolumes[i];
		}
		theDensity = theSumOfSums / theSumOfVolumes;

		if (v == 0)
			printf("    chi from   to    z from      to     sum of p   n x volume   ratio     kept   off the sum of p by   off n x volume by\n");
		theWorst		= 0.0;
		theChi2			= 0.0;
		theNumbersChi2	= 0.0;
		for (i = 0; i < theNumShells; i++)
		{
			theModel		= theDensity * theVolumes[i];
			theDifference	= theTally.itsExpected[i] - theModel;
			theTolerance	= 5.0 * sqrt(theTally.itsSquares[i]) + 0.005 * theModel;
			CHECK(fabs(theDifference) < theTolerance, "%s: the shell from z + 1 = %.3f to %.3f holds %.2f in probability, not %.2f",
				aName, theEdges[i], theEdges[i + 1], theTally.itsExpected[i], theModel);
			if (fabs(theDifference) / theTolerance > fabs(theWorst))
				theWorst = theDifference / theTolerance;
			theChi2 += (theTally.itsKept[i] - theModel) * (theTally.itsKept[i] - theModel) / theModel;
			theNumbersChi2 += (theTally.itsKept[i] - theTally.itsExpected[i]) * (theTally.itsKept[i] - theTally.itsExpected[i]) / theTally.itsVariance[i];
			if (v == 0)
				printf("    %7.2f %6.2f %8.3f %8.3f %10.2f %10.2f   %.4f  %6.0f      %+.2f sigma          %+.2f sigma\n",
					acos(1.0 / theEdges[i]) * 180.0 / PI, acos(1.0 / theEdges[i + 1]) * 180.0 / PI, theEdges[i] - 1.0, theEdges[i + 1] - 1.0,
					theTally.itsExpected[i], theModel, theTally.itsExpected[i] / theModel,
					theTally.itsKept[i],
					(theTally.itsKept[i] - theTally.itsExpected[i]) / sqrt(theTally.itsVariance[i]),
					(theTally.itsKept[i] - theModel) / sqrt(theModel));
		}
		printf("    observer %u (%.3f from the basepoint), %u shells out to z = %.1f:  n = %.3f, which is %.4f of %u/V and makes V = %.4f;\n"
			   "        (a) the sums of p are off by %+.2f of what is allowed at most (5 x scatter + 0.5%%);\n"
			   "        (b) kept objects against n x volume, chi2(%u) = %.1f;  (c) kept objects against the sums of p, chi2(%u) = %.1f\n",
			v, acosh(md->itsUserBodyPlacement.m[3][3]), theNumShells, theEdges[theNumShells] - 1.0,
			theDensity, theDensity / theNominalDensity, MAX_SEVERAL_KINDS * MAX_SCATTERED_OBJECTS,
			(double)(MAX_SEVERAL_KINDS * MAX_SCATTERED_OBJECTS) / theDensity,
			theWorst, theNumShells, theChi2, theNumShells, theNumbersChi2);
		CHECK(fabs(theDensity / theNominalDensity - 1.0) < 0.03, "%s: the density is %.4f of %u/V", aName,
			theDensity / theNominalDensity, MAX_SEVERAL_KINDS * MAX_SCATTERED_OBJECTS);
		//	chi2 with k degrees of freedom has the mean k and the variance 2k
		//	(the density comes from the sums of p, not from the counts, so k is the number of shells)
		CHECK(theChi2 < theNumShells + 6.0 * sqrt(2.0 * theNumShells) + 10.0,
			"%s: the kept objects don't fill the proper volume evenly (chi2(%u) = %.1f)", aName, theNumShells, theChi2);
		CHECK(theNumbersChi2 < theNumShells + 6.0 * sqrt(2.0 * theNumShells) + 10.0,
			"%s: the objects kept in the shells don't follow their probabilities (chi2(%u) = %.1f)", aName, theNumShells, theNumbersChi2);
		if (v == 0)	//	one observer of each space:  a space's observers share its tiles' numbers
		{
			gNumbersChi2	+= theNumbersChi2;
			gNumbersDegrees	+= theNumShells;
		}
	}
}


//	------------------------------------------------------------------
//	5.  Timing
//	------------------------------------------------------------------

static void TestTiming(ModelData *md, const char *aName, uint64_t *aState)
{
	static DeSitterObject	theObjects[MAX_OBJECTS];
	Matrix			theView;
	unsigned int	s, v, theNum = 0, theRuns = 20;
	double			theStart, theTime, theCullStart, theCullTime;
	bool			theCapped;

	SetObserver(md, aState, 0.5 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
	(void) CollectDeSitterObjects(md, ObjectSlotCenter, ObjectsAtCellCenters, &theView, 1600.0, 900.0, 1.0, 0.05, theObjects, MAX_OBJECTS, &theCapped);	//	makes the seeds
	theCullStart = Now();
	for (v = 0; v < theRuns; v++)
		CullAndSortVisibleCells(md->itsHoneycomb, &theView, 1600.0, 900.0, 1.0, EffectiveHorizonRadius(md),
			DirichletDomainOutradius(md->itsDirichletDomain), md->itsSpaceType, true);
	theCullTime = (Now() - theCullStart) / theRuns;
	printf("5. %s: %u tiles;  the usual culling and sorting takes %.2f ms a frame (%u tiles in view);  the kept objects take\n",
		aName, md->itsHoneycomb->itsNumCells, 1000.0 * theCullTime, md->itsHoneycomb->itsNumVisibleCells);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		//	The first call makes the row's list of tiles, if the row's settings have changed since the last one
		//	(part 9 times that).  The frames that follow are the ones timed.
		(void) CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theView, 1600.0, 900.0, 1.0, 0.05, theObjects, MAX_OBJECTS, &theCapped);
		theStart = Now();
		for (v = 0; v < theRuns; v++)
			theNum = CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theView, 1600.0, 900.0, 1.0, 0.05, theObjects, MAX_OBJECTS, &theCapped);
		theTime = (Now() - theStart) / theRuns;
		printf("    row %2u: %.3f ms (%u objects in view)\n", s, 1000.0 * theTime, theNum);
	}
}

static void ShowAllRows(ModelData *md, bool aDifferentPerTile, bool aVariety)
{
	unsigned int	s;

	SetObjectShown(md, ObjectSlotCenter, true);
	SetObjectShown(md, ObjectSlotFace, true);
	SetObjectShown(md, ObjectSlotVertex, true);
	SetNumSeveralKinds(md, MAX_SEVERAL_KINDS);
	for (s = ObjectSlotSeveral; s < NUM_OBJECT_SLOTS; s++)
	{
		if (s > ObjectSlotSeveral)
			SetOwnPoints(md, (ObjectSlot) s, (s & 1) != 0);	//	some rows with points of their own
		SetObjectShown(md, (ObjectSlot) s, true);
	}
	for (s = ObjectSlotSeveral; s < NUM_OBJECT_SLOTS; s++)
		SetObjectCount(md, (ObjectSlot) s, (s & 1) ? 64 : 9);
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, aDifferentPerTile);
	for (s = ObjectSlotSeveral + 1; s < NUM_OBJECT_SLOTS; s++)
		if (md->itsObjects[s].itsOwnPoints)
			SetObjectDifferentPerTile(md, (ObjectSlot) s, (s % 4 == 1) ? ! aDifferentPerTile : aDifferentPerTile);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		SetRowOrientation(md, (ObjectSlot) s, aVariety ? OrientationRandom : OrientationFixed);
		SetRowSize(md, (ObjectSlot) s, aVariety ? SizeRandom : SizeNone, 0.3, 0.0);
		SetRowOwnObjects(md, (ObjectSlot) s, aVariety && (s & 1));
	}
	RefreshAllScatterPoints(md);
	RefreshAllVariety(md);
}

static void LeaveSomeTilesEmpty(ModelData *md)
{
	//	some tiles empty and the numbers per tile varying (after ShowAllRows())
	SetFillPercent(md, ObjectSlotCenter, 60.0);
	SetFillPercent(md, ObjectSlotFace, 35.0);
	SetFillPercent(md, ObjectSlotVertex, 80.0);
	SetFillPercent(md, ObjectSlotSeveral, 50.0);
	SetCountScatter(md, ObjectSlotSeveral, ScatterExponential);
	SetCountScatter(md, ObjectSlotSeveral3, ScatterUniform);
	SetFillPercent(md, ObjectSlotSeveral4, 20.0);
	SetFillTiles(md, ObjectSlotSeveral4, FILL_TILES_OWN);
	RefreshAllScatterPoints(md);
}

static void TestSpace(const char *aPath, double aBuildRadius, unsigned int aNumObservers, uint64_t aSeed)
{
	ModelData		*md;
	Matrix			theView;
	uint64_t		theState = aSeed;
	unsigned int	s, v, theMode;
	const char		*theName = strrchr(aPath, '/') ? strrchr(aPath, '/') + 1 : aPath;
	double			theKept, theExpected, theVariance, theZ, theWorstZ = 0.0, theSumZ2 = 0.0, theSpaceChi2 = 0.0;
	unsigned int	theNumZ = 0, b;
	Tally			theSpaceTally;	//	part 6:  one observer's objects by redshift

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	ClearTally(&theSpaceTally, NUM_Z_BINS, gZBinEdges);
	printf("2. %s: %u tiles, outradius %.4f, drawing depth %.2f, %u faces, %u vertex classes, vertex sharing %s\n",
		theName, md->itsHoneycomb->itsNumCells, DirichletDomainOutradius(md->itsDirichletDomain),
		EffectiveHorizonRadius(md), md->itsNumFaceCenters, md->itsNumVertexClasses, "(see below)");

	for (theMode = 0; theMode < 3; theMode++)
	{
		//	mode 0:  the same points in every tile, no variety, every tile full
		//	mode 1:  each tile its own points, variety, every tile full
		//	mode 2:  as mode 1, with some tiles empty and the numbers per tile varying
		ShowAllRows(md, theMode >= 1, theMode >= 1);
		if (theMode == 2)
			LeaveSomeTilesEmpty(md);
		printf("  mode %u (%s), vertex ownership %s, fill %s\n", theMode,
			theMode == 0 ? "same points in every tile" : theMode == 1 ? "each tile its own points, variety" : "as mode 1, some tiles empty, numbers varying",
			md->itsVertexOwnership != NULL ? "yes" : "no (manifold)", TileFillActive(md) ? "active" : "off");
		for (v = 0; v < aNumObservers + 2; v++)
		{
			SetObserver(md, &theState, (v == 0 ? 0.0 : 0.6 * DirichletDomainOutradius(md->itsDirichletDomain)), &theView);
			if (v >= aNumObservers)
			{
				//	as far from the basepoint as the observer can get:  at a vertex of the central tile,
				//	the farthest one first
				Matrix			theRotation, theTranslation;
				unsigned int	theBest = 0, theSecond = 0, q;
				for (q = 0; q < md->itsNumVertexClasses; q++)
					if (md->itsVertexRepresentatives[q].v[3] > md->itsVertexRepresentatives[theBest].v[3])
						theBest = q;
				for (q = 0; q < md->itsNumVertexClasses; q++)
					if (q != theBest && (theSecond == theBest || md->itsVertexRepresentatives[q].v[3] > md->itsVertexRepresentatives[theSecond].v[3]))
						theSecond = q;
				MatrixRotation(&theRotation, 0.3 + v, -1.1, 0.7 * v);
				MatrixTranslationToPoint(&theTranslation, md->itsSpaceType, &md->itsVertexRepresentatives[v == aNumObservers ? theBest : theSecond]);
				MatrixProduct(&theRotation, &theTranslation, &md->itsUserBodyPlacement);
				MatrixGeometricInverse(&md->itsUserBodyPlacement, &theView);
			}
			if (v & 1)	//	a mirror-reversed view now and then
				theView.itsParity = (theView.itsParity == ImagePositive ? ImageNegative : ImagePositive);
			theKept = theExpected = theVariance = 0.0;
			printf("   observer %u (%.3f from the basepoint, view parity %s)\n", v,
				acosh(md->itsUserBodyPlacement.m[3][3]), theView.itsParity == ImagePositive ? "+" : "-");
			gTally = (theMode == 1 && v == 1 ? &theSpaceTally : NULL);	//	one observer in each space
			for (s = 0; s < NUM_OBJECT_SLOTS; s++)
				CompareWithPlainCount(md, theName, (ObjectSlot) s, &theView, &theKept, &theExpected, &theVariance);
			gTally = NULL;
			//	One observer's objects are kept independently of one another, each with its own probability,
			//	so the number kept has this mean and this variance exactly.
			theZ = (theKept - theExpected) / sqrt(theVariance);
			printf("    all rows: kept %.0f, expected %.1f +- %.1f  (%+.2f sigma)\n", theKept, theExpected, sqrt(theVariance), theZ);
			CHECK(fabs(theZ) < 4.5, "%s: kept %.0f, expected %.1f +- %.1f", theName, theKept, theExpected, sqrt(theVariance));
			if (fabs(theZ) > fabs(theWorstZ))
				theWorstZ = theZ;
			theSumZ2 += theZ * theZ;
			theNumZ++;
		}
	}
	//	(The observers of one space share the tiles' numbers, so their counts are not independent of one another.)
	printf("  %s: %u observers, the count farthest from its expectation is off by %+.2f sigma (rms %.2f)\n",
		theName, theNumZ, theWorstZ, sqrt(theSumZ2 / theNumZ));

	//	part 6:  the space's observer by redshift, alone and added to the other spaces' observers
	for (b = 0; b < NUM_Z_BINS; b++)
	{
		if (theSpaceTally.itsVariance[b] > 0.0)
			theSpaceChi2 += (theSpaceTally.itsKept[b] - theSpaceTally.itsExpected[b]) * (theSpaceTally.itsKept[b] - theSpaceTally.itsExpected[b])
						  / theSpaceTally.itsVariance[b];
		gRedshiftTally.itsKept[b]		+= theSpaceTally.itsKept[b];
		gRedshiftTally.itsExpected[b]	+= theSpaceTally.itsExpected[b];
		gRedshiftTally.itsVariance[b]	+= theSpaceTally.itsVariance[b];
		gRedshiftTally.itsSquares[b]	+= theSpaceTally.itsSquares[b];
	}
	if (gNumSpaces < MAX_SPACES)
		gSpaceChi2[gNumSpaces++] = theSpaceChi2;

	//	the other tests, with each tile its own points, variety, and every tile full
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		SetFillPercent(md, (ObjectSlot) s, 100.0);
		SetCountScatter(md, (ObjectSlot) s, ScatterNone);
		SetFillTiles(md, (ObjectSlot) s, FILL_TILES_SHARED);
	}
	ShowAllRows(md, true, true);
	CHECK( ! TileFillActive(md), "the fill should be off again");
	TestView(md, theName, &theState);
	TestProperVolume(md, theName, &theState);
	TestTiming(md, theName, &theState);
	free(md);	//	(the tests leak the rest;  the process ends soon)
}

static void PrintTally(void)
{
	unsigned int	i;
	double			theChi2 = 0.0, theSum = 0.0, theDegrees;

	printf("6. Kept objects by redshift, one observer in each space, every row (exact expectations)\n");
	printf("    z + 1 from    to     kept   expected  +-\n");
	for (i = 0; i < NUM_Z_BINS; i++)
	{
		printf("    %8.1f %6.1f %8.0f %9.1f %6.1f  (%+.2f sigma)\n", gZBinEdges[i], gZBinEdges[i + 1],
			gRedshiftTally.itsKept[i], gRedshiftTally.itsExpected[i], sqrt(gRedshiftTally.itsVariance[i]),
			(gRedshiftTally.itsKept[i] - gRedshiftTally.itsExpected[i]) / sqrt(gRedshiftTally.itsVariance[i]));
		theChi2 += (gRedshiftTally.itsKept[i] - gRedshiftTally.itsExpected[i]) * (gRedshiftTally.itsKept[i] - gRedshiftTally.itsExpected[i])
				 / gRedshiftTally.itsVariance[i];
	}
	printf("    chi2(%d) = %.1f for the spaces added up", NUM_Z_BINS, theChi2);
	CHECK(theChi2 < 30.0, "the kept objects don't follow 1/(z+1)^3");

	//	the spaces one by one
	if (gNumSpaces > 1)
	{
		printf(";  the spaces one by one:  chi2(%d) =", NUM_Z_BINS);
		for (i = 0; i < gNumSpaces; i++)
		{
			printf("%s %.1f", i > 0 ? "," : "", gSpaceChi2[i]);
			theSum += gSpaceChi2[i];
		}
		theDegrees = (double)(NUM_Z_BINS * gNumSpaces);
		printf(", in all chi2(%.0f) = %.1f", theDegrees, theSum);
		CHECK(theSum < theDegrees + 5.0 * sqrt(2.0 * theDegrees), "the kept objects don't follow 1/(z+1)^3 in the spaces one by one");
	}
	printf("\n");

	//	part 4's check (c), over the shells of the first observer of each space
	if (gNumbersDegrees > 0)
	{
		theDegrees = (double) gNumbersDegrees;
		printf("   (part 4, check (c), over the shells of the first observer of each space:  chi2(%.0f) = %.1f, %+.2f sigma)\n",
			theDegrees, gNumbersChi2, (gNumbersChi2 - theDegrees) / sqrt(2.0 * theDegrees));
		CHECK(gNumbersChi2 < theDegrees + 5.0 * sqrt(2.0 * theDegrees), "the objects kept in the shells don't follow their probabilities");
	}
}

//	------------------------------------------------------------------
//	7.  Other sets of numbers on the same tiles
//	------------------------------------------------------------------

static void TestOtherNumbers(const char *aPath, double aBuildRadius, unsigned int aNumSets)
{
	//	The numbers of a space's tiles are one sample, and part 6 can tell only whether that one
	//	sample is a likely one.  Here the plain count is repeated with other sets of numbers on
	//	the same tiles, for one observer and every row:  each tile's seed is changed by the same
	//	constant, so every object gets a new number.  Over the sets, the number kept in each
	//	range of redshift must have the mean Σp and the variance Σp(1 − p).
	static RefObject	theRefs[MAX_OBJECTS];
	ModelData		*md;
	Matrix			theView;
	Tally			theTally;
	uint64_t		theState = 20261207u;
	const char		*theName = strrchr(aPath, '/') ? strrchr(aPath, '/') + 1 : aPath;
	double			theSums[NUM_Z_BINS], theSumsOfSquares[NUM_Z_BINS], theExpected[NUM_Z_BINS], theVariance[NUM_Z_BINS],
					theShown, theRowExpected, theRowVariance, theMean, theDeviation, theSpread, theChi2 = 0.0, theDegrees, theOff;
	unsigned int	s, b, k;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL || aNumSets < 2) { gFailures++; return; }
	ShowAllRows(md, true, true);
	SetObserver(md, &theState, 0.6 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
	memset(theSums, 0, sizeof(theSums));
	memset(theSumsOfSquares, 0, sizeof(theSumsOfSquares));
	for (k = 1; k <= aNumSets; k++)
	{
		gSeedChange = k * 0x9E3779B9u;
		ClearTally(&theTally, NUM_Z_BINS, gZBinEdges);
		gTally = &theTally;
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			(void) PlainCount(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theView,
				theRefs, MAX_OBJECTS, &theShown, &theRowExpected, &theRowVariance);
		gTally = NULL;
		for (b = 0; b < NUM_Z_BINS; b++)
		{
			theSums[b]			+= theTally.itsKept[b];
			theSumsOfSquares[b]	+= theTally.itsKept[b] * theTally.itsKept[b];
			theExpected[b]		= theTally.itsExpected[b];
			theVariance[b]		= theTally.itsVariance[b];
			theChi2 += (theTally.itsKept[b] - theExpected[b]) * (theTally.itsKept[b] - theExpected[b]) / theVariance[b];
		}
	}
	gSeedChange = 0;

	printf("7. %s: %u tiles, drawing depth %.2f, one observer %.3f from the basepoint, every row, %u other sets of numbers\n",
		theName, md->itsHoneycomb->itsNumCells, EffectiveHorizonRadius(md), acosh(md->itsUserBodyPlacement.m[3][3]), aNumSets);
	printf("    z + 1 from    to   mean kept   expected   (mean off by)    its spread   expected\n");
	for (b = 0; b < NUM_Z_BINS; b++)
	{
		theMean			= theSums[b] / aNumSets;
		theDeviation	= (theMean - theExpected[b]) / sqrt(theVariance[b] / aNumSets);
		theSpread		= sqrt((theSumsOfSquares[b] - aNumSets * theMean * theMean) / (aNumSets - 1));
		printf("    %8.1f %6.1f %10.2f %10.2f   (%+.2f sigma)  %10.2f %10.2f\n", gZBinEdges[b], gZBinEdges[b + 1],
			theMean, theExpected[b], theDeviation, theSpread, sqrt(theVariance[b]));
		CHECK(fabs(theDeviation) < 4.5, "%s: over %u sets, %.2f kept on the average from z + 1 = %.1f to %.1f, expected %.2f",
			theName, aNumSets, theMean, gZBinEdges[b], gZBinEdges[b + 1], theExpected[b]);
	}
	//	Every count of every set against its mean and variance:  chi2 with (ranges x sets) degrees of freedom,
	//	whose mean is that number and whose variance is twice it.  Too small would be as wrong as too large.
	theDegrees	= (double)(NUM_Z_BINS * aNumSets);
	theOff		= (theChi2 - theDegrees) / sqrt(2.0 * theDegrees);
	printf("    all the counts of all the sets:  chi2(%.0f) = %.1f  (%+.2f sigma)\n", theDegrees, theChi2, theOff);
	CHECK(fabs(theOff) < 5.0, "%s: the counts scatter %s than independent objects' counts would", theName, theOff > 0.0 ? "more" : "less");
	free(md);
}



//	------------------------------------------------------------------
//	8.  A telescope tiling keeps the same objects
//	------------------------------------------------------------------

typedef struct
{
	unsigned int	itsRow,
					itsEntry;
	double			itsCosh,
					itsCenter[4];	//	in the observer's coordinates
} KeptRecord;

static int CompareKeptRecords(const void *a, const void *b)
{
	const KeptRecord	*p = (const KeptRecord *) a,
						*q = (const KeptRecord *) b;

	if (p->itsRow != q->itsRow)
		return (p->itsRow < q->itsRow ? -1 : +1);
	return (p->itsCosh < q->itsCosh ? -1 : (p->itsCosh > q->itsCosh ? +1 : 0));
}

static unsigned int GatherKeptObjects(ModelData *md, Matrix *aViewMatrix, KeptRecord *someRecords, unsigned int aMax,
	double aCoshLimit, unsigned int *aNumBeyond)
{
	//	the objects that the collector keeps in every row, nearer than aCoshLimit, sorted by row and distance
	static DeSitterObject	theObjects[MAX_OBJECTS];
	unsigned int	n = 0, s, i, k, theNum;
	Vector			theBase = {{0.0, 0.0, 0.0, 1.0}}, theImage;
	bool			theCapped;

	*aNumBeyond = 0;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		theNum = CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), aViewMatrix,
					0.0, 0.0, 1.0, 0.0, theObjects, MAX_OBJECTS, &theCapped);
		CHECK( ! theCapped, "slot %u: capped", s);
		for (i = 0; i < theNum; i++)
		{
			if ( ! (theObjects[i].itsCoshDistance < aCoshLimit) )
			{
				(*aNumBeyond)++;
				continue;
			}
			if (n >= aMax)
			{
				CHECK(false, "too many objects");
				break;
			}
			VectorTimesMatrix(&theBase, &theObjects[i].itsMatrix, &theImage);
			someRecords[n].itsRow	= s;
			someRecords[n].itsEntry	= theObjects[i].itsEntry;
			someRecords[n].itsCosh	= theObjects[i].itsCoshDistance;
			for (k = 0; k < 4; k++)
				someRecords[n].itsCenter[k] = theImage.v[k];
			n++;
		}
	}
	qsort(someRecords, n, sizeof(KeptRecord), CompareKeptRecords);
	return n;
}

static void TestTelescope(const char *aPath, double aBuildRadius, double aConeDepth, double aConeHalfAngle, uint64_t aSeed)
{
	//	A tile's numbers come from the tile alone (see TileHash()), so a tile keeps the same objects
	//	in every tiling that holds it.  The telescope tiling holds the ball of tiles that the full
	//	tiling holds (out to the build radius plus 1, for build radii up to 5) and a cone of tiles
	//	beyond it.  So, for one observer and every row:
	//	(a)	on the telescope tiling the collector must keep exactly the objects of the plain count;
	//	(b)	out to the distance to which the ball is sure to hold every object,
	//		(build radius) + 1 − (outradius) − (the observer's distance from the basepoint),
	//		and no farther than the full tiling's drawing depth, the two tilings must keep
	//		the same objects at the same places.
	static KeptRecord	theFull[MAX_OBJECTS], theTelescope[MAX_OBJECTS];
	ModelData		*md;
	const char		*theName = strrchr(aPath, '/') ? strrchr(aPath, '/') + 1 : aPath;
	uint64_t		theState = aSeed;
	Matrix			theView;
	double			theOutradius, theObserverDistance, theReach, theKept, theExpected, theVariance, theWorst = 0.0, theError;
	unsigned int	theNumFull, theNumTelescope, theNumFullTiles, theNumBeyond, i, k, s, theBad = 0;
	ErrorText		theErrorText;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	CHECK(aBuildRadius <= 5.0, "this test is for build radii up to 5");
	ShowAllRows(md, true, true);
	theOutradius = DirichletDomainOutradius(md->itsDirichletDomain);
	SetObserver(md, &theState, 0.5 * theOutradius, &theView);
	theObserverDistance	= acosh(md->itsUserBodyPlacement.m[3][3]);
	theReach			= EffectiveHorizonRadius(md) + 1.0 - theOutradius - theObserverDistance;
	if (theReach > EffectiveHorizonRadius(md))
		theReach = EffectiveHorizonRadius(md);
	theReach			-= 1.0e-6;	//	a margin for rounding
	theNumFullTiles		= md->itsHoneycomb->itsNumCells;
	theNumFull			= GatherKeptObjects(md, &theView, theFull, MAX_OBJECTS, cosh(theReach), &theNumBeyond);

	theErrorText = BuildTelescopeTiling(md, aConeDepth, aConeHalfAngle);
	CHECK(theErrorText == NULL, "%s: the telescope tiling wasn't built", theName);
	if (theErrorText != NULL) { free(md); return; }
	MatrixGeometricInverse(&md->itsUserBodyPlacement, &theView);
	printf("8. %s: full tiling built to %.1f, %u tiles;  telescope tiling to %.1f with half-angle %.2f, %u tiles, drawing depth %.2f;  observer %.3f from the basepoint\n",
		theName, aBuildRadius, theNumFullTiles, aConeDepth, aConeHalfAngle, md->itsHoneycomb->itsNumCells,
		EffectiveHorizonRadius(md), theObserverDistance);

	//	(a)
	theKept = theExpected = theVariance = 0.0;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		CompareWithPlainCount(md, theName, (ObjectSlot) s, &theView, &theKept, &theExpected, &theVariance);
	printf("    telescope tiling, all rows: kept %.0f, expected %.1f +- %.1f  (%+.2f sigma)\n",
		theKept, theExpected, sqrt(theVariance), (theKept - theExpected) / sqrt(theVariance));
	CHECK(fabs(theKept - theExpected) < 4.5 * sqrt(theVariance), "%s, telescope tiling: kept %.0f, expected %.1f +- %.1f",
		theName, theKept, theExpected, sqrt(theVariance));

	//	(b)
	theNumTelescope = GatherKeptObjects(md, &theView, theTelescope, MAX_OBJECTS, cosh(theReach), &theNumBeyond);
	CHECK(theNumFull == theNumTelescope, "%s: within %.3f the full tiling keeps %u objects and the telescope tiling %u",
		theName, theReach, theNumFull, theNumTelescope);
	if (theNumFull == theNumTelescope)
		for (i = 0; i < theNumFull; i++)
		{
			if (theFull[i].itsRow != theTelescope[i].itsRow || theFull[i].itsEntry != theTelescope[i].itsEntry)
				theBad++;
			for (k = 0; k < 4; k++)
			{
				theError = fabs(theFull[i].itsCenter[k] - theTelescope[i].itsCenter[k]) / theFull[i].itsCosh;
				if (theError > theWorst)
					theWorst = theError;
			}
		}
	CHECK(theBad == 0, "%s: %u objects of the two tilings differ", theName, theBad);
	CHECK(theWorst < 1.0e-9, "%s: the objects' places in the two tilings differ by %g", theName, theWorst);
	CHECK(theNumFull >= 100, "%s: only %u objects to compare", theName, theNumFull);
	printf("    within d = %.3f of the observer the full tiling keeps %u objects and the telescope tiling %u:  %s (places agree to %.1e);\n"
		   "    the telescope tiling keeps %u more beyond that distance\n",
		theReach, theNumFull, theNumTelescope,
		(theNumFull == theNumTelescope && theBad == 0) ? "the same objects" : "NOT THE SAME OBJECTS", theWorst, theNumBeyond);
	free(md);
}


//	------------------------------------------------------------------
//	9.  The deep tiling keeps the same objects
//	------------------------------------------------------------------

//	the view's size in pixels, which the renderer sets when it draws
#define DEEP_VIEW_WIDTH		1600.0
#define DEEP_VIEW_HEIGHT	1000.0

static bool SameKeptObject(const KeptRecord *a, const KeptRecord *b, double *anError)
{
	//	the same row, the same entry of the row's variety and the same place?
	unsigned int	k;

	*anError = 0.0;
	if (a->itsRow != b->itsRow || a->itsEntry != b->itsEntry)
		return false;
	for (k = 0; k < 4; k++)
		*anError = fmax(*anError, fabs(a->itsCenter[k] - b->itsCenter[k]) / a->itsCosh);
	return (*anError < 1.0e-9);
}

static void TestDeepTiling(const char *aPath, double aBuildRadius, double aFieldOfView, bool aSomeTilesEmpty, uint64_t aSeed)
{
	//	With "Draw deeper as the view narrows" on, the program builds a deep tiling once a narrow
	//	view has been still:  the full tiling's tiles and, after them, a horn of tiles that lie
	//	beyond the full tiling around the line of sight (see InstallHornTiling()).  A large horn
	//	comes in two stages, the second replacing the first.  The full tiling comes back when the
	//	horn is of no more use (see RestoreFullTiling()).  The steps here are the window
	//	controller's.  For one observer and every row:
	//	(a)	on the deep tiling the collector must keep exactly the objects of the plain count;
	//	(b)	every object that the full tiling keeps must be kept in the deep tiling, at the same
	//		place, and the deep tiling must keep no others out to the distance to which the
	//		full tiling is sure to hold every object:  (the full tiling's radius) − (outradius)
	//		− (the observer's distance from the basepoint), and no farther than the full
	//		tiling's drawing depth;
	//	(c)	the objects that the deep tiling adds are those of the tiles that it adds, so their
	//		number must have the mean and the variance that the two plain counts give for them;
	//	(d)	with the full tiling back, the collector must keep exactly what it kept before.
	static KeptRecord		theFull[MAX_OBJECTS], theDeep[MAX_OBJECTS], theBack[MAX_OBJECTS];
	static RefObject		theRefs[MAX_OBJECTS];
	static unsigned char	theUsed[MAX_OBJECTS];
	ModelData		*md;
	const char		*theName = strrchr(aPath, '/') ? strrchr(aPath, '/') + 1 : aPath;
	uint64_t		theState = aSeed;
	Matrix			theView;
	HornShape		theHorn;
	HornBuildInputs	*theInputs = NULL;
	Honeycomb		*theHornTiles = NULL;
	ErrorText		theErrorText;
	double			theOutradius, theObserverDistance, theReach, theFullDepth, theDeepDepth,
					theShown, theRowExpected, theRowVariance, theFullExpected = 0.0, theFullVariance = 0.0,
					theKept = 0.0, theExpected = 0.0, theVariance = 0.0, theAddedExpected, theAddedSpread,
					theWorst = 0.0, theError, theStart, theFirstTime, theLaterTime;
	unsigned int	theNumFull, theNumDeep, theNumAgain, theNumBack, theNumFullTiles, theNumBeyond, theStage = 0, theNumStages = 0,
					theNumBuilds, theNumWithinFull = 0, theNumWithinDeep = 0, theNumMissing = 0, theNumAdded,
					theNumChanged = 0, i, j, k, s;
	bool			theFound;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	ShowAllRows(md, true, true);
	if (aSomeTilesEmpty)
		LeaveSomeTilesEmpty(md);
	theOutradius = DirichletDomainOutradius(md->itsDirichletDomain);
	SetObserver(md, &theState, 0.5 * theOutradius, &theView);
	theObserverDistance = acosh(md->itsUserBodyPlacement.m[3][3]);

	//	a narrow view, which the full tiling serves at first
	md->itsViewWidthPx	= DEEP_VIEW_WIDTH;
	md->itsViewHeightPx	= DEEP_VIEW_HEIGHT;
	SetAutoDepthFlag(md, true);
	SetFieldOfView(md, aFieldOfView);
	CHECK( ! md->itsHornInstalled, "%s: a deep tiling before any was built", theName);
	theFullDepth	= EffectiveHorizonRadius(md);
	theReach		= FullTilingRadius(md) - theOutradius - theObserverDistance;
	if (theReach > theFullDepth)
		theReach = theFullDepth;
	theReach		-= 1.0e-6;	//	a margin for rounding
	theNumFullTiles	= md->itsHoneycomb->itsNumCells;
	theNumFull		= GatherKeptObjects(md, &theView, theFull, MAX_OBJECTS, DE_SITTER_MAX_COSH, &theNumBeyond);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		(void) PlainCount(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theView,
			theRefs, MAX_OBJECTS, &theShown, &theRowExpected, &theRowVariance);
		theFullExpected	+= theRowExpected;
		theFullVariance	+= theRowVariance;
	}
	printf("9. %s, %s: full tiling built to %.1f, %u tiles, drawing depth %.2f;  observer %.3f from the basepoint;  field of view %g degrees\n",
		theName, aSomeTilesEmpty ? "some tiles empty" : "every tile full", aBuildRadius, theNumFullTiles, theFullDepth,
		theObserverDistance, aFieldOfView);

	//	the deep tiling, as the window controller's timer builds it:  one stage or two,
	//	and then nothing more to build
	for (theNumBuilds = 0; theNumBuilds < 3; theNumBuilds++)
	{
		PlanHornBuild(md, DEEP_VIEW_WIDTH, DEEP_VIEW_HEIGHT, HornBudget(md), &theHorn, &theStage, &theNumStages);
		if (theStage == 0)
			break;
		theErrorText = PrepareHornBuild(md, &theHorn, &theInputs);
		if (theErrorText == NULL)
			theErrorText = RunHornBuild(theInputs, &theHornTiles);
		FreeHornBuild(&theInputs);
		CHECK(theErrorText == NULL && theHornTiles != NULL, "%s: stage %u of the horn wasn't built", theName, theStage);
		if (theErrorText != NULL || theHornTiles == NULL)
			break;
		CHECK(HornBuildServesView(md, &theHorn, &md->itsUserBodyPlacement, DEEP_VIEW_WIDTH, DEEP_VIEW_HEIGHT),
			"%s: the horn doesn't serve the view it was built for", theName);
		printf("   stage %u of %u: a horn to depth %.2f, %u tiles beyond the full tiling\n",
			theStage, theNumStages, theHorn.itsMaxDepth, theHornTiles->itsNumCells);
		InstallHornTiling(md, &theHornTiles, &theHorn, &md->itsUserBodyPlacement);
	}
	CHECK(theStage == 0, "%s: the deep tiling took more than two stages", theName);
	CHECK(md->itsHornInstalled, "%s: no deep tiling", theName);
	if ( ! md->itsHornInstalled ) { free(md); return; }
	theDeepDepth = EffectiveHorizonRadius(md);
	printf("   deep tiling: %u tiles, drawing depth %.2f\n", md->itsHoneycomb->itsNumCells, theDeepDepth);
	CHECK(theDeepDepth > theFullDepth, "%s: the deep tiling draws no deeper (%.3f) than the full tiling (%.3f)",
		theName, theDeepDepth, theFullDepth);

	//	The first frame on a new tiling makes the tiles' numbers and each row's list of tiles.
	//	How long does it take, and how long does a later frame take?  (All eleven rows, in every direction.)
	theStart		= Now();
	theNumDeep		= GatherKeptObjects(md, &theView, theDeep, MAX_OBJECTS, DE_SITTER_MAX_COSH, &theNumBeyond);
	theFirstTime	= Now() - theStart;
	theStart		= Now();
	theNumAgain		= GatherKeptObjects(md, &theView, theDeep, MAX_OBJECTS, DE_SITTER_MAX_COSH, &theNumBeyond);
	theLaterTime	= Now() - theStart;
	CHECK(theNumAgain == theNumDeep, "%s: the deep tiling keeps %u objects in one frame and %u in the next", theName, theNumDeep, theNumAgain);
	printf("   the kept objects of all the rows take %.1f ms in the first frame on the deep tiling, and %.1f ms in the next\n",
		1000.0 * theFirstTime, 1000.0 * theLaterTime);

	//	(a)
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		CompareWithPlainCount(md, theName, (ObjectSlot) s, &theView, &theKept, &theExpected, &theVariance);
	printf("    deep tiling, all rows: kept %.0f, expected %.1f +- %.1f  (%+.2f sigma)\n",
		theKept, theExpected, sqrt(theVariance), (theKept - theExpected) / sqrt(theVariance));
	CHECK(fabs(theKept - theExpected) < 4.5 * sqrt(theVariance), "%s, deep tiling: kept %.0f, expected %.1f +- %.1f",
		theName, theKept, theExpected, sqrt(theVariance));

	//	(b)
	memset(theUsed, 0, sizeof(theUsed));
	for (i = 0; i < theNumFull; i++)
	{
		theFound = false;
		for (j = 0; j < theNumDeep && ! theFound; j++)
			if ( ! theUsed[j] && SameKeptObject(&theFull[i], &theDeep[j], &theError) )
			{
				theFound	= true;
				theUsed[j]	= 1;
				if (theError > theWorst)
					theWorst = theError;
			}
		if ( ! theFound )
			theNumMissing++;
		if (theFull[i].itsCosh < cosh(theReach))
			theNumWithinFull++;
	}
	for (j = 0; j < theNumDeep; j++)
		if (theDeep[j].itsCosh < cosh(theReach))
			theNumWithinDeep++;
	CHECK(theNumMissing == 0, "%s: %u of the full tiling's %u objects are not kept in the deep tiling", theName, theNumMissing, theNumFull);
	CHECK(theNumWithinDeep == theNumWithinFull, "%s: within %.3f the full tiling keeps %u objects and the deep tiling %u",
		theName, theReach, theNumWithinFull, theNumWithinDeep);
	CHECK(theNumWithinFull >= 20, "%s: only %u objects within %.3f to compare", theName, theNumWithinFull, theReach);

	//	(c)
	theNumAdded			= (theNumDeep >= theNumFull ? theNumDeep - theNumFull : 0);
	theAddedExpected	= theExpected - theFullExpected;
	theAddedSpread		= sqrt(fmax(theVariance - theFullVariance, 0.0));
	CHECK(theNumDeep >= theNumFull, "%s: the deep tiling keeps fewer objects (%u) than the full tiling (%u)", theName, theNumDeep, theNumFull);
	CHECK(fabs((double) theNumAdded - theAddedExpected) <= 4.5 * theAddedSpread + 1.0e-6,
		"%s: the deep tiling adds %u objects, expected %.1f +- %.1f", theName, theNumAdded, theAddedExpected, theAddedSpread);
	if (theAddedExpected >= 10.0)
		CHECK(theNumAdded > 0, "%s: the deep tiling adds no objects, expected %.1f", theName, theAddedExpected);
	printf("    the full tiling keeps %u objects and the deep tiling %u:  %s (places agree to %.1e), and %u more (expected %.1f +- %.1f);\n"
		   "    within d = %.3f of the observer the full tiling keeps %u and the deep tiling %u\n",
		theNumFull, theNumDeep, theNumMissing == 0 ? "each of the full tiling's" : "NOT EACH OF THE FULL TILING'S", theWorst,
		theNumAdded, theAddedExpected, theAddedSpread, theReach, theNumWithinFull, theNumWithinDeep);

	//	(d)  "Draw deeper as the view narrows" goes off, and the full tiling comes back
	SetAutoDepthFlag(md, false);
	CHECK(HornShouldGiveWay(md), "%s: the deep tiling should give way", theName);
	RestoreFullTiling(md);
	CHECK( ! md->itsHornInstalled && md->itsHoneycomb->itsNumCells == theNumFullTiles && EffectiveHorizonRadius(md) == theFullDepth,
		"%s: the full tiling didn't come back as it was", theName);
	theNumBack = GatherKeptObjects(md, &theView, theBack, MAX_OBJECTS, DE_SITTER_MAX_COSH, &theNumBeyond);
	CHECK(theNumBack == theNumFull, "%s: with the full tiling back the collector keeps %u objects, before %u", theName, theNumBack, theNumFull);
	if (theNumBack == theNumFull)
		for (i = 0; i < theNumFull; i++)
		{
			if (theBack[i].itsRow != theFull[i].itsRow || theBack[i].itsEntry != theFull[i].itsEntry
			 || theBack[i].itsCosh != theFull[i].itsCosh)
				theNumChanged++;
			else
				for (k = 0; k < 4; k++)
					if (theBack[i].itsCenter[k] != theFull[i].itsCenter[k])
					{
						theNumChanged++;
						break;
					}
		}
	CHECK(theNumChanged == 0, "%s: with the full tiling back %u objects differ from before", theName, theNumChanged);
	printf("    with the full tiling back: %u objects, %s\n", theNumBack,
		(theNumBack == theNumFull && theNumChanged == 0) ? "the same as before in every digit" : "NOT THE SAME AS BEFORE");
	free(md);
}

//	------------------------------------------------------------------
//	10.  Rows of more than 64 objects a tile (added December 2026, version 6.3)
//	------------------------------------------------------------------

//	10a.  Rows of 64 or fewer keep exactly the objects that version 6.2.2 kept.
//	The objects that the rows keep, for three observers, in the whole sky and in a view,
//	go into one number, a fingerprint, for each of three settings of the rows.  The
//	fingerprints were computed with the code of version 6.2.2 (on 14 December 2026)
//	and are written below.  The fingerprint takes the number of objects each row keeps,
//	and each object's entry of its row's variety, its distance (cosh d to 4 decimals)
//	and the parity of its image:  numbers that a different rounding on another
//	processor would change only for an object within 1e-12 of a boundary.
//
//	The rows at the faces and at the vertices are left out.  On GitHub's Mac their objects
//	differ from Linux's with the code of version 6.2.2 too (part 2's counts of them differ,
//	on the same tilings):  the first face of each glued pair in the Dirichlet domain's list
//	of faces takes the object at the face, and the order of that list can change with the
//	processor's rounding.  Version 6.3 changes nothing in those rows.  When a fingerprint
//	differs, a short number for each row (the faces' and vertices' included) is printed,
//	to show which rows differ.

static void MixInto(uint64_t *aHash, uint64_t aValue)
{
	uint64_t	theState;

	theState	= *aHash ^ aValue;
	*aHash		= SplitMix64(&theState);
}

static void SetRowsForMode(ModelData *md, unsigned int aMode)
{
	//	mode 0:  the same points in every tile, no variety, every tile full
	//	mode 1:  each tile its own points, variety, every tile full
	//	mode 2:  as mode 1, with some tiles empty and the numbers per tile varying
	//	(as in part 2, but each mode starting from every tile full)
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		SetFillPercent(md, (ObjectSlot) s, 100.0);
		SetCountScatter(md, (ObjectSlot) s, ScatterNone);
		SetFillTiles(md, (ObjectSlot) s, FILL_TILES_SHARED);
	}
	ShowAllRows(md, aMode >= 1, aMode >= 1);
	if (aMode == 2)
		LeaveSomeTilesEmpty(md);
}

static uint64_t KeptFingerprint(ModelData *md, uint64_t aSeed,
	uint64_t someRowHashes[NUM_OBJECT_SLOTS])	//	output, each row's alone, for a printout
{
	static DeSitterObject	theObjects[MAX_OBJECTS];
	uint64_t		theHash		= 0x6A09E667F3BCC908ull,
					theState	= aSeed,
					theRowHash;
	Matrix			theView;
	unsigned int	v, s, f, i, n;
	bool			theCapped;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		someRowHashes[s] = 0x6A09E667F3BCC908ull;
	for (v = 0; v < 3; v++)
	{
		SetObserver(md, &theState, 0.6 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
		if (v == 2)	//	a mirror-reversed view
			theView.itsParity = (theView.itsParity == ImagePositive ? ImageNegative : ImagePositive);
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			for (f = 0; f < 2; f++)
			{
				n = CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theView,
						(f ? 1600.0 : 0.0), (f ? 900.0 : 0.0), 1.0, (f ? 0.05 : 0.0), theObjects, MAX_OBJECTS, &theCapped);
				theRowHash = ((uint64_t) v << 16) | ((uint64_t) s << 8) | f;
				MixInto(&theRowHash, n);
				MixInto(&theRowHash, theCapped);
				for (i = 0; i < n; i++)
				{
					MixInto(&theRowHash, theObjects[i].itsEntry);
					MixInto(&theRowHash, (uint64_t)(int64_t) floor(theObjects[i].itsCoshDistance * 1.0e4));
					MixInto(&theRowHash, (uint64_t) theObjects[i].itsMatrix.itsParity);
				}
				MixInto(&someRowHashes[s], theRowHash);
				if (s != ObjectSlotFace && s != ObjectSlotVertex)	//	see above
					MixInto(&theHash, theRowHash);
			}
	}
	return theHash;
}

static void PrintRowHashes(const char *aTitle, const uint64_t someRowHashes[NUM_OBJECT_SLOTS])
{
	unsigned int	s;

	printf("      %s, each row's (center, faces, vertices, several 1 to 8):", aTitle);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		printf(" %04X", (unsigned int)(someRowHashes[s] >> 48));
	printf("\n");
}

typedef struct
{
	const char		*itsSpace;
	double			itsBuildRadius;
	unsigned int	itsMode;
	uint64_t		itsFingerprint;
} Fingerprint;

//	Computed with the code of version 6.2.2 (commit ee1ce01) on Linux, with the de Sitter view off;
//	version 6.2.2 gave the same with the view on.
static const Fingerprint	gFingerprints622[] =
{
	{"Hyperbolic First.gen", 4.5, 0, 0xA82809323652DD7Eull},
	{"Hyperbolic First.gen", 4.5, 1, 0x6C07340F2EA2DAE5ull},
	{"Hyperbolic First.gen", 4.5, 2, 0x7A923FB351E30B9Aull},
	{"Hyperbolic First.gen", 5.0, 0, 0x7164E1766AE49B6Full},
	{"Hyperbolic First.gen", 5.0, 1, 0xB3E928437A758F7Aull},
	{"Hyperbolic First.gen", 5.0, 2, 0x20C5333C58FF855Dull},
	{"Mirrored Dodecahedron.gen", 5.0, 0, 0xA645DF59BDAB325Full},
	{"Mirrored Dodecahedron.gen", 5.0, 1, 0x4D06C51AD5FB68A5ull},
	{"Mirrored Dodecahedron.gen", 5.0, 2, 0x276CBB30B27C7DB3ull},
	{"Seifert Weber R.gen", 5.5, 0, 0x0043859A9020364Aull},
	{"Seifert Weber R.gen", 5.5, 1, 0x59326324AEBF1256ull},
	{"Seifert Weber R.gen", 5.5, 2, 0xEBD06BB5106B835Eull},
	{"Hyperbolic Second.gen", 5.0, 0, 0x708BC9D10C30FA11ull},
	{"Hyperbolic Second.gen", 5.0, 1, 0xBAB4E8EDBBE370C7ull},
	{"Hyperbolic Second.gen", 5.0, 2, 0xF1CEC5462BFC90A0ull},
	{"Hyperbolic Third.gen", 5.0, 0, 0x11270B2493ABA18Eull},
	{"Hyperbolic Third.gen", 5.0, 1, 0xD9DB0957FDC0BF85ull},
	{"Hyperbolic Third.gen", 5.0, 2, 0xB649D103E84FA29Eull}
};

static void TestSameAsBefore(ModelData *md, const char *aName, double aBuildRadius)
{
	unsigned int	theMode,
					i;
	uint64_t		theOff,
					theOn,
					theOffRows[NUM_OBJECT_SLOTS],
					theOnRows[NUM_OBJECT_SLOTS];
	const Fingerprint	*theExpected;

	printf("10a. %s built to depth %.1f:  rows of 64 or fewer, fingerprints of the objects kept\n", aName, aBuildRadius);
	for (theMode = 0; theMode < 3; theMode++)
	{
		SetRowsForMode(md, theMode);
		theOff	= KeptFingerprint(md, 20261214u + theMode, theOffRows);
		SetDeSitterView(md, true);
		theOn	= KeptFingerprint(md, 20261214u + theMode, theOnRows);
		SetDeSitterView(md, false);
		theExpected = NULL;
		for (i = 0; i < sizeof(gFingerprints622)/sizeof(gFingerprints622[0]); i++)
			if (strcmp(gFingerprints622[i].itsSpace, aName) == 0
			 && fabs(gFingerprints622[i].itsBuildRadius - aBuildRadius) < 1.0e-9
			 && gFingerprints622[i].itsMode == theMode)
			{
				theExpected = &gFingerprints622[i];
			}
		printf("    mode %u:  view off 0x%016llX, view on 0x%016llX, version 6.2.2 %s%s\n", theMode,
			(unsigned long long) theOff, (unsigned long long) theOn,
			theExpected != NULL ? "" : "(none recorded for this tiling)",
			theExpected != NULL && theOff == theExpected->itsFingerprint && theOn == theExpected->itsFingerprint ? "the same" :
				(theExpected != NULL ? "DIFFERENT" : ""));
		if (theExpected == NULL || theOff != theExpected->itsFingerprint || theOn != theExpected->itsFingerprint)
		{
			PrintRowHashes("view off", theOffRows);
			PrintRowHashes("view on ", theOnRows);
		}
		if (theExpected != NULL)
		{
			CHECK(theOff == theExpected->itsFingerprint, "%s, mode %u, view off:  not the objects of version 6.2.2 (0x%016llX)",
				aName, theMode, (unsigned long long) theExpected->itsFingerprint);
			CHECK(theOn  == theExpected->itsFingerprint, "%s, mode %u, view on:  not the objects of version 6.2.2 (0x%016llX)",
				aName, theMode, (unsigned long long) theExpected->itsFingerprint);
		}
	}
}

static void TestDenseRows(const char *aPath, double aBuildRadius)
{
	ModelData		*md;
	const char		*theName = strrchr(aPath, '/') ? strrchr(aPath, '/') + 1 : aPath;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	TestSameAsBefore(md, theName, aBuildRadius);
	free(md);
}

int main(int argc, char **argv)
{
	int	i;

	ClearTally(&gRedshiftTally, NUM_Z_BINS, gZBinEdges);
	if (argc >= 4 && strcmp(argv[1], "dense") == 0)
	{
		for (i = 2; i + 1 < argc; i += 2)
			TestDenseRows(argv[i], atof(argv[i + 1]));
		printf("%s (%u failures)\n", gFailures == 0 ? "ALL PASSED" : "FAILED", gFailures);
		return (gFailures == 0 ? 0 : 1);
	}
	if (argc >= 6 && strcmp(argv[1], "deep") == 0)
	{
		for (i = 2; i + 3 < argc; i += 4)
			TestDeepTiling(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), atoi(argv[i + 3]) != 0, 900u + (unsigned int) i);
		printf("%s (%u failures)\n", gFailures == 0 ? "ALL PASSED" : "FAILED", gFailures);
		return (gFailures == 0 ? 0 : 1);
	}
	if (argc >= 6 && strcmp(argv[1], "telescope") == 0)
	{
		for (i = 2; i + 3 < argc; i += 4)
			TestTelescope(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), atof(argv[i + 3]), 777u + (unsigned int) i);
		printf("%s (%u failures)\n", gFailures == 0 ? "ALL PASSED" : "FAILED", gFailures);
		return (gFailures == 0 ? 0 : 1);
	}
	if (argc == 5 && strcmp(argv[1], "other") == 0)
	{
		TestOtherNumbers(argv[2], atof(argv[3]), (unsigned int) atoi(argv[4]));
		printf("%s (%u failures)\n", gFailures == 0 ? "ALL PASSED" : "FAILED", gFailures);
		return (gFailures == 0 ? 0 : 1);
	}
	if (argc < 2)
	{
		TestNumbers();
	}
	for (i = 1; i + 1 < argc; i += 2)
		TestSpace(argv[i], atof(argv[i + 1]), 3, 20261207u + i);
	if (argc >= 3)
		PrintTally();
	printf("%s (%u failures)\n", gFailures == 0 ? "ALL PASSED" : "FAILED", gFailures);
	return (gFailures == 0 ? 0 : 1);
}
