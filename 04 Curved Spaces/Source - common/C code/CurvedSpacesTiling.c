//	CurvedSpacesTiling.c
//
//	Given a Dirichlet domain, construct a tiling.
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: the telescope build (see "Read Me - Deep Tiling.txt").

#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include <math.h>
#include <stdlib.h>	//	for qsort()
#include <string.h>	//	for memset() (version 6.1)
#if defined(__APPLE__) && ! defined(TILING_BIG_MEMORY_FROM_MALLOC)
#include <sys/mman.h>	//	for mmap() (version 6.1)
#endif


//	If a generator equals its inverse,
//	it should do so to pretty much full hardware precision
//	(so even 1e-8 is a looser bound than is really needed).
#define GENERATOR_EPSILON	1e-8

//	Comparing matrices within a tiling is trickier,
//	especially in the hyperbolic case where substantial
//	numerical error may accumulate.  But even a value of 1e-3
//	would be loose enough to accommodate the numerical error
//	yet still tight enough to distinguish different matrices.
#define TILING_EPSILON		1e-5

//	How accurately do we know our sort key?
//	For sure large hyperbolic tilings will be the worst case.
//	Happily, tests on a mirrored dodecahedron found sort key errors
//	running from ~10⁻¹⁴ at a tiling radius of 4.0,
//	to ~10⁻¹³ at a tiling radius of 6.0.
//	Of course other hyperbolic manifolds, with less precise
//	initial generators (and few zeros in the matrices!) will fare worse.
#define SORT_KEY_EPSILON	1e-8

//	The SORT_KEY_W_DEPENDENCE should be weak enough that it doesn't
//	disturb the symmetrical distribution of values on flat and hyperbolic
//	spaces, yet strong enough to reliably distinguish spherical points
//	differing only in w.
//	All these epsilons remind me why exact arithmetic is so appealing.  ☺
//	Yet exact arithmetic is surely too slow for present purposes.  ☹
#define SORT_KEY_W_DEPENDENCE	1e-4

//	For testing whether the antipodal matrix is present,
//	any reasonable value for ANTIPODAL_EPSILON will do.
#define ANTIPODAL_EPSILON		1e-8

//	__cdecl isn't defined or needed on macOS,
//	so make it disappear from our callback function prototypes.
#ifndef __cdecl
#define __cdecl
#endif


//	Modified December 2026 (version 6.1):  a search in progress keeps its tiles in blocks,
//	in the order in which it finds them, which is also the order in which it processes them
//	(Weeks' queue).  A hash table on the sort key recognizes a tile found before.  Weeks'
//	binary tree gave the same answers, but most of the search's time went to waiting on
//	memory while walking it.  The tree's order is still needed at the end:  the tiles are
//	sorted by distance with qsort(), which isn't stable, so PreorderOfSearchTree() lists them
//	in the order in which Weeks' CopyPointersToArray() listed them, and the tiling comes out
//	exactly as before, tile for tile.
typedef struct Tile
{
	//	The matrix itself
	Matrix		itsMatrix;

	//	How far does it translate the origin (0,0,0,1) ?
	double		itsTranslationDistance;

	//	The sort key (see MakeSortKey() and TelescopeSortKey())
	double		itsSortKey;

} Tile;

#define TILE_BLOCK_BITS		16						//	65,536 tiles, about 10 MB, in each block
#define TILE_BLOCK_SIZE		(1u << TILE_BLOCK_BITS)
#define TILE_BUCKET_WIDTH	1e-6					//	of the sort key, at scale 1 (see TileBucketLevel())
#define TILE_SCALE_SLACK	1e-4					//	more than the relative change of the scale between equal matrices
#define TILE_MAX_NUM_TILES	0xFFFFFFF0u

typedef struct
{
	double		itsSortKey;
	uint32_t	itsTilePlusOne;	//	the tile's index + 1, or 0 for an empty slot
	int32_t		itsLevel;		//	the tile's scale level (see TileBucketLevel())
} TileSlot;

//	The TilingInProgress serves to group some variable together,
//	more for conceptual clarity than any profound algorithm reason.
typedef struct
{
	//	How many tiles do we have?
	unsigned int	itsNumTiles;

	//	The tiles, in the order found, TILE_BLOCK_SIZE to a block.
	Tile			**itsBlocks;
	unsigned int	itsNumBlocks,
					itsMaxNumBlocks;

	//	The hash table, with open addressing.  Its size is a power of two,
	//	at least twice the number of tiles.  PreorderOfSearchTree() reuses its memory.
	TileSlot		*itsSlots;
	uint64_t		itsNumSlots;

	//	In the telescope's and the horn's searches the tolerances grow with the size
	//	of the matrix entries, so the buckets do too (see TileBucketLevel()).
	bool			itsScaledFlag;

} TilingInProgress;


static void					FreeTilingInProgress(TilingInProgress *aTiling);	//	version 6.1
static void					FreeTileTable(TilingInProgress *aTiling);			//	version 6.1
static inline Tile			*TileAt(const TilingInProgress *aTiling, unsigned int anIndex);	//	version 6.1
static double				MakeSortKey(Matrix *aMatrix);
static void					TelescopeSortKeyAxis(Matrix *aViewMatrix, SpaceType aSpaceType, double aConeHalfAngle, double anAxis[4]);	//	added November 2026 (version 4)
static double				TelescopeSortKey(Matrix *aMatrix, const double anAxis[4]);												//	added November 2026 (version 4)
static ErrorText			AddToTiling(TilingInProgress *aTiling, Matrix *aMatrix, double aSortKey, double aTranslationDistance, double aScale);
static double				TranslationDistance(Matrix *aMatrix);
static bool					TilingContainsMatrix(const TilingInProgress *aTiling, Matrix *aMatrix, double aSortKey,
								double aSortKeyEpsilon, double aMatrixEpsilon, double aScale);	//	version 6.1
static ErrorText			ConstructRegionHolonomyGroup(MatrixList *aFacePairings, Matrix *aViewMatrix, SpaceType aSpaceType,
								double aKeyHalfAngle, bool (*aRegionTest)(Matrix *, Matrix *, const void *), const void *aRegion,
								unsigned int aMaxNumTiles, ErrorText aTooManyTilesMessage, double aMinTranslationDistance,
								MatrixList **aHolonomyGroup);	//	added November 2026 (version 5), modified (version 6)
static bool					HornAccepts(Matrix *aCandidate, Matrix *aViewMatrix, const HornShape *aHorn);	//	added November 2026 (version 5)
static bool					TelescopeAccepts(Matrix *aCandidate, Matrix *aViewMatrix, SpaceType aSpaceType, double aBallRadius,
								double aConeDepth, double aConeHalfAngle, double aMargin, double aSinhMargin);	//	added November 2026
static ErrorText			PreorderOfSearchTree(TilingInProgress *aTiling, Tile **anArray);	//	version 6.1
static void					*GetBigMemory(size_t aNumBytes);								//	version 6.1
static void					FreeBigMemory(void *aMemory, size_t aNumBytes);				//	version 6.1
static __cdecl signed int	CompareTranslationDistances(const void *p1, const void *p2);


//	Added November 2026 (version 4):  progress reports and cancellation
//	(see the comment accompanying ProgressPhase in CurvedSpaces-Common.h).
//	Modified November 2026 (version 5):  the state is thread-local, so that the
//	automatic deep build, on a background thread, has its own progress and
//	its own way to stop, apart from a build on the main thread.

const Char16	gBuildCancelledText[]	= u"Stopped at your request.";

static _Thread_local ProgressCallback	gProgressCallback		= NULL;
static _Thread_local void				*gProgressContext		= NULL;
static _Thread_local bool				gProgressCancelled		= false;
static _Thread_local unsigned int		gProgressSuppression	= 0,
										gNumProgressStages		= 0,
										gProgressStage			= 0;
static _Thread_local ProgressStage		gProgressStages[MAX_PROGRESS_STAGES];
static _Thread_local double				gProgressStageStarts[MAX_PROGRESS_STAGES],	//	fraction of the job done when each stage begins
										gProgressStageShares[MAX_PROGRESS_STAGES],	//	fraction of the job that each stage takes
										gProgressLastFraction	= 0.0;

void StartProgress(
	ProgressCallback	aCallback,
	void				*aContext)
{
	gProgressCallback		= aCallback;
	gProgressContext		= aContext;
	gProgressCancelled		= false;
	gProgressSuppression	= 0;
	gNumProgressStages		= 0;
	gProgressStage			= 0;
	gProgressLastFraction	= 0.0;
}

void StopProgress(void)
{
	gProgressCallback		= NULL;
	gProgressContext		= NULL;
	gProgressSuppression	= 0;
	gNumProgressStages		= 0;
	gProgressStage			= 0;
}

bool ProgressCancelled(void)
{
	return gProgressCancelled;
}

bool ProgressIsActive(void)
{
	//	Is anyone listening?
	return (gProgressCallback != NULL && gProgressSuppression == 0);
}

void PlanProgress(
	unsigned int		aNumStages,
	const ProgressStage	someStages[])
{
	double			theTotalWeight	= 0.0,
					theStart		= 0.0;
	unsigned int	i;

	if (aNumStages > MAX_PROGRESS_STAGES)
		aNumStages = MAX_PROGRESS_STAGES;

	for (i = 0; i < aNumStages; i++)
	{
		gProgressStages[i] = someStages[i];
		if (gProgressStages[i].itsWeight < 0.0)
			gProgressStages[i].itsWeight = 0.0;
		theTotalWeight += gProgressStages[i].itsWeight;
	}

	for (i = 0; i < aNumStages; i++)
	{
		gProgressStageShares[i]	= (theTotalWeight > 0.0 ? gProgressStages[i].itsWeight / theTotalWeight : 0.0);
		gProgressStageStarts[i]	= theStart;
		theStart				+= gProgressStageShares[i];
	}

	gNumProgressStages		= (theTotalWeight > 0.0 ? aNumStages : 0);
	gProgressStage			= 0;
	gProgressLastFraction	= 0.0;
}

void SetProgressStageSteps(
	unsigned int	aStage,
	double			aNumSteps)
{
	//	A better estimate of a later stage's size, once an earlier stage has finished.
	//	The stages' shares of the job stay as they were planned.
	if (aStage < gNumProgressStages && aNumSteps >= 0.0)
		gProgressStages[aStage].itsSteps = aNumSteps;
}

void SuppressProgress(
	bool	aSuppressFlag)
{
	//	Quick preliminary computations (for example the small tiling that
	//	estimates the size of a big one) run with their reports suppressed.
	if (aSuppressFlag)
		gProgressSuppression++;
	else
	if (gProgressSuppression > 0)
		gProgressSuppression--;
}

bool ReportProgress(
	ProgressPhase	aPhase,
	double			aDone,
	double			aTotal)	//	0 = use the planned number of steps
{
	ProgressReport	theReport;
	unsigned int	i;
	double			theTotal,
					theStageFraction;

	if (gProgressCancelled)
		return false;
	if (gProgressCallback == NULL || gProgressSuppression > 0)
		return true;

	//	Move on to the next planned stage of this phase, if this phase
	//	isn't the current stage's.  (A phase may come up more than once:
	//	a flat space is tiled twice, first provisionally.)
	if (gNumProgressStages > 0
	 && gProgressStages[gProgressStage].itsPhase != aPhase)
	{
		for (i = gProgressStage + 1; i < gNumProgressStages; i++)
		{
			if (gProgressStages[i].itsPhase == aPhase)
			{
				gProgressStage = i;
				break;
			}
		}
	}

	theReport.itsPhase				= aPhase;
	theReport.itsDone				= aDone;
	theReport.itsTotalIsEstimate	= false;
	if (aTotal > 0.0)
		theTotal = aTotal;
	else
	if (gNumProgressStages > 0 && gProgressStages[gProgressStage].itsPhase == aPhase)
	{
		//	An estimated count.  If the estimate proves too small,
		//	stretch it a little ahead of the count, so the fraction
		//	never claims the stage is finished before it is.
		if (aDone > 0.98 * gProgressStages[gProgressStage].itsSteps
		 && gProgressStages[gProgressStage].itsSteps > 0.0)
		{
			gProgressStages[gProgressStage].itsSteps = 1.03 * aDone;
		}
		theTotal						= gProgressStages[gProgressStage].itsSteps;
		theReport.itsTotalIsEstimate	= true;
	}
	else
		theTotal = 0.0;
	theReport.itsTotal = theTotal;

	theStageFraction = (theTotal > 0.0 ? aDone / theTotal : 0.0);
	if (theStageFraction > 1.0)
		theStageFraction = 1.0;
	if (theStageFraction < 0.0)
		theStageFraction = 0.0;

	//	Make the stage's fraction follow its time rather than its steps
	//	(see ProgressStage's itsShape).
	if (gNumProgressStages > 0
	 && gProgressStages[gProgressStage].itsPhase == aPhase
	 && gProgressStages[gProgressStage].itsShape > 0.0)
	{
		theStageFraction = pow(theStageFraction, gProgressStages[gProgressStage].itsShape);
	}

	if (gNumProgressStages > 0)
	{
		//	A phase that the plan doesn't list holds the fraction where it is,
		//	and the fraction never goes backwards.
		if (gProgressStages[gProgressStage].itsPhase == aPhase)
			theReport.itsFraction = gProgressStageStarts[gProgressStage]
								  + gProgressStageShares[gProgressStage] * theStageFraction;
		else
			theReport.itsFraction = gProgressLastFraction;
		if (theReport.itsFraction < gProgressLastFraction)
			theReport.itsFraction = gProgressLastFraction;
		gProgressLastFraction = theReport.itsFraction;
	}
	else
		theReport.itsFraction = (theTotal > 0.0 ? theStageFraction : -1.0);

	if ( ! (*gProgressCallback)(gProgressContext, &theReport) )
		gProgressCancelled = true;

	return ! gProgressCancelled;
}


ErrorText ConstructHolonomyGroup(
	MatrixList		*aGeneratorList,
	double			aTilingRadius,
	MatrixList		**aHolonomyGroup)			//	output
{
	ErrorText			theErrorMessage				= NULL;
	MatrixList			*theExtendedGeneratorList	= NULL;
	TilingInProgress	theTilingInProgress			= {0, NULL, 0, 0, NULL, 0, false};	//	modified December 2026 (version 6.1)
	Matrix				theIdentityMatrix,
						theInverse;
	Tile				*theTile;
	Matrix				theCandidate;
	double				theTranslationDistance,
						theSortKey;
	Tile				**theTileArray				= NULL;
	size_t				theTileArraySize			= 0;	//	added December 2026 (version 6.1)
	unsigned int		i,
						theTileIndex,						//	added December 2026 (version 6.1)
						theNumProcessed				= 0;	//	added November 2026 (version 4)

	if (*aHolonomyGroup != NULL)
		return u"ConstructHolonomyGroup() received a non-NULL output location.";

	//	Extend the list of generators to include explicit inverses.
	//
	//	Warning:  Error checking here is minimal.
	//	We assume the input generators do not contain
	//	the identity matrix and do not contain explicit inverses,
	//	and of course as always we assume they belong to one
	//	of O(4), Isom(E³) or O(3,1) and define a discrete group
	//	that doesn't fix the origin.

	//		Allow space for twice as many matrices as we were given.
	theExtendedGeneratorList = AllocateMatrixList( 2 * aGeneratorList->itsNumMatrices );
	if (theExtendedGeneratorList == NULL)
		return u"Couldn't get memory for theExtendedGeneratorList in ConstructHolonomyGroup().";

	//		Copy the generators and their inverses (when distinct)
	//		and count them as we go along.
	theExtendedGeneratorList->itsNumMatrices = 0;
	for (i = 0; i < aGeneratorList->itsNumMatrices; i++)
	{
		//	Always add the generator itself.
		theExtendedGeneratorList->itsMatrices[theExtendedGeneratorList->itsNumMatrices++]
			= aGeneratorList->itsMatrices[i];

		//	Add the generator's inverse iff it's distinct.
		MatrixGeometricInverse(&aGeneratorList->itsMatrices[i], &theInverse);
		if ( ! MatrixEquality(&aGeneratorList->itsMatrices[i], &theInverse, GENERATOR_EPSILON) )
			theExtendedGeneratorList->itsMatrices[theExtendedGeneratorList->itsNumMatrices++]
				= theInverse;
	}

	//	Initialize theTilingInProgress to an empty tiling.
	//	(Redundant but makes our meaning clear.)
	theTilingInProgress.itsNumTiles		= 0;
	theTilingInProgress.itsBlocks		= NULL;
	theTilingInProgress.itsSlots		= NULL;
	theTilingInProgress.itsScaledFlag	= false;	//	the full search's tolerances are absolute

	//	Add the identity matrix to the tiling.
	MatrixIdentity(&theIdentityMatrix);
	theErrorMessage = AddToTiling(	&theTilingInProgress,
									&theIdentityMatrix,
									MakeSortKey(&theIdentityMatrix),
									0.0,
									1.0);
	if (theErrorMessage != NULL)
		goto CleanUpConstructHolonomyGroup;

	//	Process the queue, which is the tiles in the order found (version 6.1).
	for (theTileIndex = 0; theTileIndex < theTilingInProgress.itsNumTiles; theTileIndex++)
	{
		theTile = TileAt(&theTilingInProgress, theTileIndex);

		//	Added November 2026 (version 4):  report progress, and stop if asked to.
		if ((++theNumProcessed & 0x3FF) == 0
		 && ! ReportProgress(ProgressPhaseTiles, theNumProcessed, 0.0))
		{
			theErrorMessage = BUILD_CANCELLED;
			goto CleanUpConstructHolonomyGroup;
		}

		//	For each generator...
		for (i = 0; i < theExtendedGeneratorList->itsNumMatrices; i++)
		{
			//	...pre-multiplying (not post-multiplying!) a matrix
			//	by a generator yields a neighbor of the given tile.
			MatrixProduct(	&theExtendedGeneratorList->itsMatrices[i],
							&theTile->itsMatrix,
							&theCandidate);

			//	Note the candidate's translation distance.
			theTranslationDistance = TranslationDistance(&theCandidate);

			//	Reject candidates that translate too far.
			if (theTranslationDistance > aTilingRadius)
				continue;

			//	Note the candidate's sort key.
			theSortKey = MakeSortKey(&theCandidate);

			//	Reject candidates already found earlier.
			if (TilingContainsMatrix(&theTilingInProgress, &theCandidate, theSortKey,
						SORT_KEY_EPSILON, TILING_EPSILON, 1.0))
				continue;

			//	Add the candidate to the tiling.
			theErrorMessage = AddToTiling(	&theTilingInProgress,
											&theCandidate,
											theSortKey,
											theTranslationDistance,
											1.0);
			if (theErrorMessage != NULL)
				goto CleanUpConstructHolonomyGroup;
		}
	}

	//	Sort the Tiles.
	//
	//	Note:  We'll sort the tiles again at render time,
	//	but I'm leaving this sort in place here as well,
	//	for future flexibility and robustness.
	//	In effect, this sort sorts relative to the original
	//	distances within the tiling, while the render-time sort
	//	sorts relative to the distance to the observer.

	//		Allocate an array to hold pointers to the Tiles.
	theTileArraySize = theTilingInProgress.itsNumTiles * sizeof(Tile *);	//	version 6.1
	theTileArray = (Tile **) GetBigMemory(theTileArraySize);
	if (theTileArray == NULL)
	{
		theErrorMessage = u"Can't get memory to sort Tiles in ConstructHolonomyGroup().";
		goto CleanUpConstructHolonomyGroup;
	}

	//		List the Tiles in the order in which Weeks' tree listed them (version 6.1).
	//		This frees the hash table, whose work is done.
	theErrorMessage = PreorderOfSearchTree(&theTilingInProgress, theTileArray);
	if (theErrorMessage != NULL)
		goto CleanUpConstructHolonomyGroup;

	//		Call the standard library's QuickSort implementation
	//		to sort the pointers.
	//		(Added November 2026, version 4:  progress reports before and after.)
	if ( ! ReportProgress(ProgressPhaseSorting, 0.0, theTilingInProgress.itsNumTiles) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpConstructHolonomyGroup;
	}
	qsort(	theTileArray,
			theTilingInProgress.itsNumTiles,
			sizeof(Tile *),
			CompareTranslationDistances);

	//	Copy the matrices to aHolonomyGroup (our final output variable!).
	*aHolonomyGroup = AllocateMatrixList(theTilingInProgress.itsNumTiles);
	if (*aHolonomyGroup == NULL)
	{
		theErrorMessage = u"Couldn't get memory for aHolonomyGroup in ConstructHolonomyGroup().";
		goto CleanUpConstructHolonomyGroup;
	}
	for (i = 0; i < theTilingInProgress.itsNumTiles; i++)
		(*aHolonomyGroup)->itsMatrices[i] = theTileArray[i]->itsMatrix;
	if ( ! ReportProgress(ProgressPhaseSorting, theTilingInProgress.itsNumTiles, theTilingInProgress.itsNumTiles) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpConstructHolonomyGroup;
	}

CleanUpConstructHolonomyGroup:

	//	As the code is now written, *aHolonomyGroup will be NULL
	//	until the last moment.  But best to leave this check in place
	//	in case I modify the code in the future.
	if (theErrorMessage != NULL)
		FreeMatrixList(aHolonomyGroup);

	//	The Tiles live in theTilingInProgress's blocks (version 6.1);
	//	theTileArray holds only pointers to them.
	FreeTilingInProgress(&theTilingInProgress);
	FreeBigMemory(theTileArray, theTileArraySize);

	//	Free the extended generator list.
	FreeMatrixList(&theExtendedGeneratorList);

	return theErrorMessage;
}


//	Added November 2026 (version 3):  the telescope build.
//
//	ConstructTelescopeHolonomyGroup() works like ConstructHolonomyGroup() above,
//	but keeps a tile only if its center lies within aBallRadius of the basepoint,
//	or within aConeDepth of the observer and inside (or within aMargin of)
//	the cone of half-angle aConeHalfAngle around the observer's direction of view.
//	aViewMatrix takes world coordinates to the observer's coordinates,
//	in which the observer sits at (0,0,0,1) looking along +z.
//
//	The search moves from tile to tile through the faces of the Dirichlet domain:
//	aFacePairings holds the matrices that pair its faces, and pre-multiplying
//	a tile's matrix by one of them gives the neighbor across that face.
//	Every tile that meets the cone can be reached through a chain of face-adjacent
//	tiles that stay within one outradius of the cone, so aMargin should be
//	at least the outradius.  The margin costs little:  in hyperbolic space the
//	neighborhood of a ray has the same cross-section at every depth.
//
//	At depths of 10 or more, the matrix entries reach cosh(10) ≈ 11,000 and beyond,
//	and their rounding errors grow in proportion.  So the tolerances for recognizing
//	a tile found before grow with the size of the entries, instead of staying fixed
//	as in the full search.  Distinct tiles still differ by amounts of order
//	the entries themselves, far above the tolerances.
//
//	If the tiling would hold more than aMaxNumTiles tiles, the function stops
//	and returns an error message, before the memory runs out.

//	Modified November 2026 (version 5):  the search of the telescope build, for any region
//	that aRegionTest() describes, so that the horn (see ConstructHornHolonomyGroup()) uses it too.
typedef bool (*RegionTest)(Matrix *aCandidate, Matrix *aViewMatrix, const void *aRegion);

typedef struct
{
	SpaceType	itsSpaceType;
	double		itsBallRadius,
				itsConeDepth,
				itsConeHalfAngle,
				itsMargin,
				itsSinhMargin;
} TelescopeRegion;

static bool TelescopeRegionContains(Matrix *aCandidate, Matrix *aViewMatrix, const void *aRegion)
{
	const TelescopeRegion	*r = (const TelescopeRegion *) aRegion;

	return TelescopeAccepts(aCandidate, aViewMatrix, r->itsSpaceType, r->itsBallRadius,
				r->itsConeDepth, r->itsConeHalfAngle, r->itsMargin, r->itsSinhMargin);
}

static bool HornRegionContains(Matrix *aCandidate, Matrix *aViewMatrix, const void *aRegion)
{
	return HornAccepts(aCandidate, aViewMatrix, (const HornShape *) aRegion);
}

ErrorText ConstructTelescopeHolonomyGroup(
	MatrixList		*aFacePairings,
	Matrix			*aViewMatrix,
	SpaceType		aSpaceType,
	double			aBallRadius,
	double			aConeDepth,
	double			aConeHalfAngle,
	double			aMargin,
	unsigned int	aMaxNumTiles,
	MatrixList		**aHolonomyGroup)	//	output
{
	TelescopeRegion	theRegion;

	theRegion.itsSpaceType		= aSpaceType;
	theRegion.itsBallRadius		= aBallRadius;
	theRegion.itsConeDepth		= aConeDepth;
	theRegion.itsConeHalfAngle	= aConeHalfAngle;
	theRegion.itsMargin			= aMargin;
	theRegion.itsSinhMargin		= (aSpaceType == SpaceHyperbolic ? sinh(aMargin) : aMargin);

	return ConstructRegionHolonomyGroup(aFacePairings, aViewMatrix, aSpaceType, aConeHalfAngle,
				TelescopeRegionContains, &theRegion, aMaxNumTiles,
				u"The telescope build would need more tiles than the program allows.  Choose a smaller depth or a narrower field of view.",
				-1.0, aHolonomyGroup);
}

//	Added November 2026 (version 5):  the horn of the automatic deep build.
ErrorText ConstructHornHolonomyGroup(
	MatrixList			*aFacePairings,
	Matrix				*aViewMatrix,
	const HornShape		*aHorn,
	unsigned int		aMaxNumTiles,
	MatrixList			**aHolonomyGroup)	//	output
{
	//	The sort key's small part along the axis (see TelescopeSortKeyAxis()) follows the horn's
	//	narrowest part:  with the 90° view's half-angle instead, a flat space's horn,
	//	long and thin at its far end, took ten times as long to build (11.5 s instead of 1.2 s
	//	for 677,889 tiles of the 3-torus), with the same tiles.
	//	Modified November 2026 (version 6):  the search passes through the full tiling,
	//	but only the tiles beyond it are kept (see MergeHoneycombs() for those at its edge).
	return ConstructRegionHolonomyGroup(aFacePairings, aViewMatrix, aHorn->itsSpaceType,
				HornHalfAngle(aHorn, aHorn->itsMaxDepth),
				HornRegionContains, aHorn, aMaxNumTiles,
				u"The automatic deep build would need more tiles than the program allows.",
				aHorn->itsFullTilingRadius - HORN_DUPLICATE_BAND,
				aHolonomyGroup);
}

static ErrorText ConstructRegionHolonomyGroup(
	MatrixList		*aFacePairings,
	Matrix			*aViewMatrix,
	SpaceType		aSpaceType,
	double			aKeyHalfAngle,		//	for the sort key (see TelescopeSortKeyAxis())
	RegionTest		aRegionTest,
	const void		*aRegion,
	unsigned int	aMaxNumTiles,
	ErrorText		aTooManyTilesMessage,
	double			aMinTranslationDistance,	//	version 6:  leave out the tiles that translate no farther (if not negative)
	MatrixList		**aHolonomyGroup)	//	output
{
	ErrorText			theErrorMessage			= NULL;
	TilingInProgress	theTilingInProgress		= {0, NULL, 0, 0, NULL, 0, true};	//	modified December 2026 (version 6.1)
	Matrix				theIdentityMatrix;
	Tile				*theTile;
	Matrix				theCandidate;
	double				theTranslationDistance,
						theSortKey,
						theScale,
						theKeyAxis[4];	//	added November 2026 (version 4)
	Tile				**theTileArray			= NULL;
	size_t				theTileArraySize		= 0;	//	added December 2026 (version 6.1)
	unsigned int		i,
						theTileIndex,					//	added December 2026 (version 6.1)
						theNumProcessed			= 0,	//	added November 2026 (version 4)
						theNumSkipped;					//	added November 2026 (version 6)

	if (*aHolonomyGroup != NULL)
		return u"ConstructTelescopeHolonomyGroup() received a non-NULL output location.";
	if (aFacePairings == NULL || aFacePairings->itsNumMatrices == 0)
		return u"ConstructTelescopeHolonomyGroup() received no face pairings.";
	if (aSpaceType != SpaceFlat && aSpaceType != SpaceHyperbolic)
		return u"The telescope build is available for flat and hyperbolic spaces only.";

	TelescopeSortKeyAxis(aViewMatrix, aSpaceType, aKeyHalfAngle, theKeyAxis);	//	added November 2026 (version 4)

	MatrixIdentity(&theIdentityMatrix);
	theErrorMessage = AddToTiling(	&theTilingInProgress,
									&theIdentityMatrix,
									TelescopeSortKey(&theIdentityMatrix, theKeyAxis),
									0.0,
									1.0);
	if (theErrorMessage != NULL)
		goto CleanUpConstructTelescopeHolonomyGroup;

	for (theTileIndex = 0; theTileIndex < theTilingInProgress.itsNumTiles; theTileIndex++)
	{
		theTile = TileAt(&theTilingInProgress, theTileIndex);

		//	Added November 2026 (version 4):  report progress, and stop if asked to.
		if ((++theNumProcessed & 0x3FF) == 0
		 && ! ReportProgress(ProgressPhaseTiles, theNumProcessed, 0.0))
		{
			theErrorMessage = BUILD_CANCELLED;
			goto CleanUpConstructTelescopeHolonomyGroup;
		}

		for (i = 0; i < aFacePairings->itsNumMatrices; i++)
		{
			MatrixProduct(	&aFacePairings->itsMatrices[i],
							&theTile->itsMatrix,
							&theCandidate);

			theTranslationDistance = TranslationDistance(&theCandidate);

			if ( ! (*aRegionTest)(&theCandidate, aViewMatrix, aRegion) )
				continue;

			theSortKey	= TelescopeSortKey(&theCandidate, theKeyAxis);	//	modified November 2026 (version 4)
			theScale	= fabs(theCandidate.m[3][3]);
			if (aSpaceType == SpaceFlat)
				theScale = 1.0 + theTranslationDistance;
			if (theScale < 1.0)
				theScale = 1.0;

			if (TilingContainsMatrix(&theTilingInProgress, &theCandidate, theSortKey,
						SORT_KEY_EPSILON * theScale, TILING_EPSILON * theScale, theScale))
				continue;

			if (theTilingInProgress.itsNumTiles >= aMaxNumTiles)
			{
				theErrorMessage = aTooManyTilesMessage;
				goto CleanUpConstructTelescopeHolonomyGroup;
			}

			theErrorMessage = AddToTiling(	&theTilingInProgress,
											&theCandidate,
											theSortKey,
											theTranslationDistance,
											theScale);
			if (theErrorMessage != NULL)
				goto CleanUpConstructTelescopeHolonomyGroup;
		}
	}

	//	Sort the tiles by their distance from the basepoint, as ConstructHolonomyGroup() does.
	theTileArraySize = theTilingInProgress.itsNumTiles * sizeof(Tile *);	//	version 6.1
	theTileArray = (Tile **) GetBigMemory(theTileArraySize);
	if (theTileArray == NULL)
	{
		theErrorMessage = u"Can't get memory to sort Tiles in ConstructTelescopeHolonomyGroup().";
		goto CleanUpConstructTelescopeHolonomyGroup;
	}
	theErrorMessage = PreorderOfSearchTree(&theTilingInProgress, theTileArray);	//	version 6.1 (frees the hash table)
	if (theErrorMessage != NULL)
		goto CleanUpConstructTelescopeHolonomyGroup;
	if ( ! ReportProgress(ProgressPhaseSorting, 0.0, theTilingInProgress.itsNumTiles) )	//	added November 2026 (version 4)
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpConstructTelescopeHolonomyGroup;
	}
	qsort(	theTileArray,
			theTilingInProgress.itsNumTiles,
			sizeof(Tile *),
			CompareTranslationDistances);

	//	Added November 2026 (version 6):  leave out the nearest tiles, if asked to.
	theNumSkipped = 0;
	if (aMinTranslationDistance >= 0.0)
		while (theNumSkipped < theTilingInProgress.itsNumTiles
			&& theTileArray[theNumSkipped]->itsTranslationDistance <= aMinTranslationDistance)
			theNumSkipped++;

	*aHolonomyGroup = AllocateMatrixList(theTilingInProgress.itsNumTiles - theNumSkipped);
	if (*aHolonomyGroup == NULL)
	{
		theErrorMessage = u"Couldn't get memory for aHolonomyGroup in ConstructTelescopeHolonomyGroup().";
		goto CleanUpConstructTelescopeHolonomyGroup;
	}
	for (i = theNumSkipped; i < theTilingInProgress.itsNumTiles; i++)
		(*aHolonomyGroup)->itsMatrices[i - theNumSkipped] = theTileArray[i]->itsMatrix;
	if ( ! ReportProgress(ProgressPhaseSorting, theTilingInProgress.itsNumTiles, theTilingInProgress.itsNumTiles) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpConstructTelescopeHolonomyGroup;
	}

CleanUpConstructTelescopeHolonomyGroup:

	if (theErrorMessage != NULL)
		FreeMatrixList(aHolonomyGroup);

	FreeTilingInProgress(&theTilingInProgress);	//	version 6.1
	FreeBigMemory(theTileArray, theTileArraySize);

	return theErrorMessage;
}

static bool TelescopeAccepts(
	Matrix		*aCandidate,
	Matrix		*aViewMatrix,
	SpaceType	aSpaceType,
	double		aBallRadius,
	double		aConeDepth,
	double		aConeHalfAngle,
	double		aMargin,
	double		aSinhMargin)	//	sinh(aMargin) in hyperbolic space, aMargin in flat space
{
	Vector	theCenter,
			theCenterInViewSpace;
	double	theDistance,
			theRho,
			theAngle,
			theRatio;

	//	Near the basepoint keep every tile.
	if (TranslationDistance(aCandidate) <= aBallRadius)
		return true;

	//	The tile's center (0,0,0,1)·M, in the observer's coordinates.
	theCenter.v[0] = aCandidate->m[3][0];
	theCenter.v[1] = aCandidate->m[3][1];
	theCenter.v[2] = aCandidate->m[3][2];
	theCenter.v[3] = aCandidate->m[3][3];
	VectorTimesMatrix(&theCenter, aViewMatrix, &theCenterInViewSpace);

	theRho = sqrt(	theCenterInViewSpace.v[0] * theCenterInViewSpace.v[0]
				  + theCenterInViewSpace.v[1] * theCenterInViewSpace.v[1]
				  + theCenterInViewSpace.v[2] * theCenterInViewSpace.v[2]);	//	sinh(d) or d
	theDistance = (aSpaceType == SpaceHyperbolic ? SafeAcosh(theCenterInViewSpace.v[3]) : theRho);

	if (theDistance > aConeDepth)
		return false;
	if (theDistance <= aMargin || theRho <= 0.0)
		return true;

	//	Angle between the direction to the center and the axis of view (+z).
	theAngle = atan2(sqrt(	theCenterInViewSpace.v[0] * theCenterInViewSpace.v[0]
						  + theCenterInViewSpace.v[1] * theCenterInViewSpace.v[1]),
					 theCenterInViewSpace.v[2]);
	if (theAngle <= aConeHalfAngle)
		return true;

	//	Distance from the center to the cone:  a point at distance d whose direction
	//	makes an angle φ < π/2 with the cone's surface lies at distance δ from it, with
	//	sinh δ = sinh d · sin φ (hyperbolic) or δ = d sin φ (flat).
	theRatio = aSinhMargin / theRho;
	if (theRatio >= 1.0)
		return true;
	return (theAngle - aConeHalfAngle <= asin(theRatio));
}

//	Added November 2026 (version 5):  is the tile's center in the horn (see HornShape),
//	or within aHorn->itsMargin of it?  As in TelescopeAccepts(), in the observer's coordinates.
static bool HornAccepts(
	Matrix			*aCandidate,
	Matrix			*aViewMatrix,
	const HornShape	*aHorn)
{
	Vector	theCenter,
			theCenterInViewSpace;
	double	theDistance,
			theRho,
			theAngle,
			theHalfAngle,
			theRatio;

	theCenter.v[0] = aCandidate->m[3][0];
	theCenter.v[1] = aCandidate->m[3][1];
	theCenter.v[2] = aCandidate->m[3][2];
	theCenter.v[3] = aCandidate->m[3][3];
	VectorTimesMatrix(&theCenter, aViewMatrix, &theCenterInViewSpace);

	theRho = sqrt(	theCenterInViewSpace.v[0] * theCenterInViewSpace.v[0]
				  + theCenterInViewSpace.v[1] * theCenterInViewSpace.v[1]
				  + theCenterInViewSpace.v[2] * theCenterInViewSpace.v[2]);	//	sinh(d) or d
	theDistance = (aHorn->itsSpaceType == SpaceHyperbolic ? SafeAcosh(theCenterInViewSpace.v[3]) : theRho);

	if (theDistance > aHorn->itsMaxDepth)
		return false;
	if (theDistance <= aHorn->itsMargin || theRho <= 0.0)
		return true;

	theAngle = atan2(sqrt(	theCenterInViewSpace.v[0] * theCenterInViewSpace.v[0]
						  + theCenterInViewSpace.v[1] * theCenterInViewSpace.v[1]),
					 theCenterInViewSpace.v[2]);
	//	Version 6:  the horn's tiles lie beyond the full tiling, at least itsNarrowFrom
	//	from the observer, and the horn narrows with distance, so nearer than that
	//	the search needs only the horn's width there to reach them all:  the region
	//	stays star-shaped from the observer.
	theHalfAngle = HornHalfAngle(aHorn, fmax(theDistance, aHorn->itsNarrowFrom));
	if (theAngle <= theHalfAngle)
		return true;

	theRatio = aHorn->itsSinhMargin / theRho;
	if (theRatio >= 1.0)
		return true;
	return (theAngle - theHalfAngle <= asin(theRatio));
}

//	Version 6.1:  the tiles of a search in progress, and the hash table that recognizes them.
//
//	The hash table's buckets are intervals of the sort key, TILE_BUCKET_WIDTH wide
//	for the full search.  A tile found before has a sort key within aSortKeyEpsilon
//	of the candidate's, so TilingContainsMatrix() looks in the candidate's bucket and,
//	when the key is near the bucket's edge, in the next one too, and then asks exactly
//	what Weeks' TreeContainsMatrix() asked of each tile it met:  is the sort key within
//	aSortKeyEpsilon, and does MatrixEquality() call the matrices equal?  The tree's
//	search met every tile whose key was that close (it went down both branches when
//	the keys were close), so the two searches give the same answer, every time.
//
//	In the telescope's and the horn's searches both tolerances are proportional to the
//	scale of the matrix (its m[3][3], or 1 + its translation distance in flat space),
//	which ranges from 1 to a million and more, so a tile's bucket depends on its scale
//	level too, which is floor(log2(scale)):  at level L the buckets are 2^L times as
//	wide.  Two matrices that MatrixEquality() calls equal have scales within a part in
//	10^4 of each other, so TilingContainsMatrix() also looks at the neighboring level
//	when the candidate's scale is that close to a power of two.

//	The search's large arrays (the blocks of tiles, the hash table, and the arrays for
//	sorting) come straight from the operating system, so that their memory goes back to it
//	as soon as the search is done.  The macOS allocator keeps freed blocks this large for
//	reuse, and they went on counting toward the program's memory use, as Activity Monitor
//	shows it, long after the search.  GetBigMemory()'s memory starts out zeroed.
static void *GetBigMemory(size_t aNumBytes)
{
#if defined(__APPLE__) && ! defined(TILING_BIG_MEMORY_FROM_MALLOC)	//	the tests build with malloc too, for the address sanitizer
	void	*theMemory;

	theMemory = mmap(NULL, aNumBytes > 0 ? aNumBytes : 1, PROT_READ | PROT_WRITE, MAP_ANON | MAP_PRIVATE, -1, 0);
	return (theMemory != MAP_FAILED ? theMemory : NULL);
#else
	void	*theMemory;

	theMemory = GET_MEMORY(aNumBytes > 0 ? aNumBytes : 1);
	if (theMemory != NULL)
		memset(theMemory, 0, aNumBytes);
	return theMemory;
#endif
}

static void FreeBigMemory(
	void	*aMemory,
	size_t	aNumBytes)
{
	if (aMemory == NULL)
		return;
#if defined(__APPLE__) && ! defined(TILING_BIG_MEMORY_FROM_MALLOC)
	munmap(aMemory, aNumBytes > 0 ? aNumBytes : 1);
#else
	(void) aNumBytes;
	FREE_MEMORY(aMemory);
#endif
}

static inline Tile *TileAt(
	const TilingInProgress	*aTiling,
	unsigned int			anIndex)
{
	return aTiling->itsBlocks[anIndex >> TILE_BLOCK_BITS] + (anIndex & (TILE_BLOCK_SIZE - 1));
}

static inline int32_t TileBucketLevel(
	const TilingInProgress	*aTiling,
	double					aScale)
{
	int	theExponent;

	if ( ! aTiling->itsScaledFlag || ! (aScale >= 1.0) )
		return 0;

	(void) frexp(aScale, &theExponent);	//	aScale = f · 2^theExponent with 1/2 ≤ f < 1
	return theExponent - 1;
}

static inline int64_t TileBucket(
	double	aSortKey,
	int32_t	aLevel)
{
	return (int64_t) floor(aSortKey / ldexp(TILE_BUCKET_WIDTH, aLevel));
}

static inline uint64_t TileBucketHash(
	int64_t	aBucket,
	int32_t	aLevel)
{
	uint64_t	x;

	//	the "splitmix64" finalizer
	x = (uint64_t) aBucket ^ ((uint64_t) (uint32_t) aLevel << 52);
	x += 0x9E3779B97F4A7C15ull;
	x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9ull;
	x = (x ^ (x >> 27)) * 0x94D049BB133111EBull;
	return x ^ (x >> 31);
}

static void InsertIntoTileTable(
	TileSlot	*someSlots,
	uint64_t	aNumSlots,	//	a power of two
	TileSlot	aSlot)
{
	uint64_t	theMask	= aNumSlots - 1,
				j;

	for (j = TileBucketHash(TileBucket(aSlot.itsSortKey, aSlot.itsLevel), aSlot.itsLevel) & theMask;
		 someSlots[j].itsTilePlusOne != 0;
		 j = (j + 1) & theMask)
		;
	someSlots[j] = aSlot;
}

static ErrorText GrowTileTable(TilingInProgress *aTiling)
{
	uint64_t	theNumSlots,
				i;
	TileSlot	*theSlots;

	//	GetBigMemory() gives zeroed memory, which is all empty slots.
	theNumSlots = (aTiling->itsNumSlots > 0 ? 2 * aTiling->itsNumSlots : 4096);
	theSlots = (TileSlot *) GetBigMemory(theNumSlots * sizeof(TileSlot));
	if (theSlots == NULL)
		return u"Out of memory for the tiles' hash table in AddToTiling().";

	for (i = 0; i < aTiling->itsNumSlots; i++)
		if (aTiling->itsSlots[i].itsTilePlusOne != 0)
			InsertIntoTileTable(theSlots, theNumSlots, aTiling->itsSlots[i]);

	FreeTileTable(aTiling);
	aTiling->itsSlots		= theSlots;
	aTiling->itsNumSlots	= theNumSlots;

	return NULL;
}

static bool TilingContainsMatrix(
	const TilingInProgress	*aTiling,
	Matrix					*aMatrix,
	double					aSortKey,
	double					aSortKeyEpsilon,
	double					aMatrixEpsilon,
	double					aScale)		//	1 for the full search
{
	int32_t			theLevel,
					theLowLevel,
					theHighLevel,
					theLevelToSearch;
	double			theWidth;
	int64_t			theLowBucket,
					theHighBucket,
					theBucket;
	uint64_t		theMask,
					j;
	const TileSlot	*theSlot;

	if (aTiling->itsNumSlots == 0)
		return false;
	theMask = aTiling->itsNumSlots - 1;

	theLevel		= TileBucketLevel(aTiling, aScale);
	theLowLevel		= theLevel;
	theHighLevel	= theLevel;
	if (aTiling->itsScaledFlag)
	{
		if (TileBucketLevel(aTiling, aScale * (1.0 - TILE_SCALE_SLACK)) < theLevel)
			theLowLevel = theLevel - 1;
		if (TileBucketLevel(aTiling, aScale * (1.0 + TILE_SCALE_SLACK)) > theLevel)
			theHighLevel = theLevel + 1;
	}

	for (theLevelToSearch = theLowLevel; theLevelToSearch <= theHighLevel; theLevelToSearch++)
	{
		//	The buckets are at least 50 times as wide as 2·aSortKeyEpsilon,
		//	so this is usually one bucket.
		theWidth		= ldexp(TILE_BUCKET_WIDTH, theLevelToSearch);
		theLowBucket	= (int64_t) floor((aSortKey - 2.0 * aSortKeyEpsilon) / theWidth);
		theHighBucket	= (int64_t) floor((aSortKey + 2.0 * aSortKeyEpsilon) / theWidth);

		for (theBucket = theLowBucket; theBucket <= theHighBucket; theBucket++)
		{
			for (j = TileBucketHash(theBucket, theLevelToSearch) & theMask; ; j = (j + 1) & theMask)
			{
				theSlot = &aTiling->itsSlots[j];
				if (theSlot->itsTilePlusOne == 0)
					break;

				//	The same test as in Weeks' TreeContainsMatrix().
				if (theSlot->itsLevel == theLevelToSearch
				 && ! (aSortKey < theSlot->itsSortKey - aSortKeyEpsilon)
				 && ! (aSortKey > theSlot->itsSortKey + aSortKeyEpsilon)
				 && MatrixEquality(&TileAt(aTiling, theSlot->itsTilePlusOne - 1)->itsMatrix, aMatrix, aMatrixEpsilon))
				{
					return true;
				}
			}
		}
	}

	return false;
}

static void FreeTileTable(TilingInProgress *aTiling)
{
	FreeBigMemory(aTiling->itsSlots, aTiling->itsNumSlots * sizeof(TileSlot));
	aTiling->itsSlots		= NULL;
	aTiling->itsNumSlots	= 0;
}

static void FreeTilingInProgress(TilingInProgress *aTiling)
{
	unsigned int	i;

	if (aTiling->itsBlocks != NULL)
	{
		for (i = 0; i < aTiling->itsNumBlocks; i++)
			FreeBigMemory(aTiling->itsBlocks[i], TILE_BLOCK_SIZE * sizeof(Tile));
		FREE_MEMORY_SAFELY(aTiling->itsBlocks);
	}
	aTiling->itsNumBlocks		= 0;
	aTiling->itsMaxNumBlocks	= 0;
	aTiling->itsNumTiles		= 0;
	FreeTileTable(aTiling);
}


static void TelescopeSortKeyAxis(
	Matrix		*aViewMatrix,
	SpaceType	aSpaceType,
	double		aConeHalfAngle,
	double		anAxis[4])	//	output
{
	//	Added November 2026 (version 4).  The telescope build keeps its tiles
	//	on the same kind of binary tree as ConstructHolonomyGroup(), sorted by
	//	a sort key, which stays shallow only if the tiles do not arrive in the order
	//	of their keys.  In a flat space the search reaches the tiles of a narrow cone
	//	roughly in order of their distance along the cone's axis, so a key that
	//	grows along that axis, as MakeSortKey()'s does for most directions of view,
	//	makes the tree nearly as deep as a list, and the search slows down with the depth.
	//	So in flat spaces the key uses the part of MakeSortKey()'s arbitrary axis
	//	perpendicular to the cone's axis, plus a small part along the cone's axis
	//	(a tenth of the cone's spread), which tells apart tiles that lie one behind
	//	another.  Hyperbolic spaces keep MakeSortKey()'s axis, which serves them well.
	//	Only the speed depends on the choice:  the duplicate test compares the
	//	matrices themselves, so the tiles found are the same.
	//	(Version 6.1:  the search now recognizes tiles with a hash table, but the
	//	tree's order is still reconstructed at the end, by PreorderOfSearchTree(),
	//	at a cost that grows with the tree's depth, so the choice still matters.)
	static const double	theArbitraryAxis[3]	= {0.16790445172382044311, 0.31996944449851782048, 0.93243104285444785608},
						theSecondAxis[3]	= {0.85065080835203993218, -0.52573111211913360603, 0.0};
	Matrix			thePlacement;
	double			theForward[3],
					thePerpendicular[3],
					theDot,
					theNorm,
					theAlong;
	unsigned int	i;

	for (i = 0; i < 3; i++)
		anAxis[i] = theArbitraryAxis[i];
	anAxis[3] = SORT_KEY_W_DEPENDENCE;

	if (aSpaceType != SpaceFlat)
		return;

	//	The cone's axis, in the space's coordinates, is the observer's
	//	forward direction, the image of (0,0,1,0) under the observer's placement.
	MatrixGeometricInverse(aViewMatrix, &thePlacement);
	theNorm = 0.0;
	for (i = 0; i < 3; i++)
	{
		theForward[i]	= thePlacement.m[2][i];
		theNorm			+= theForward[i] * theForward[i];
	}
	if ( ! (theNorm > 1.0e-12) )
		return;
	theNorm = sqrt(theNorm);
	for (i = 0; i < 3; i++)
		theForward[i] /= theNorm;

	//	The part of the arbitrary axis perpendicular to the cone's axis
	//	(or of a second axis, if the first is too close to the cone's).
	theDot = theArbitraryAxis[0]*theForward[0] + theArbitraryAxis[1]*theForward[1] + theArbitraryAxis[2]*theForward[2];
	for (i = 0; i < 3; i++)
		thePerpendicular[i] = theArbitraryAxis[i] - theDot * theForward[i];
	theNorm = sqrt(thePerpendicular[0]*thePerpendicular[0] + thePerpendicular[1]*thePerpendicular[1] + thePerpendicular[2]*thePerpendicular[2]);
	if (theNorm < 0.25)
	{
		theDot = theSecondAxis[0]*theForward[0] + theSecondAxis[1]*theForward[1] + theSecondAxis[2]*theForward[2];
		for (i = 0; i < 3; i++)
			thePerpendicular[i] = theSecondAxis[i] - theDot * theForward[i];
		theNorm = sqrt(thePerpendicular[0]*thePerpendicular[0] + thePerpendicular[1]*thePerpendicular[1] + thePerpendicular[2]*thePerpendicular[2]);
	}
	if ( ! (theNorm > 1.0e-6) )
		return;

	theAlong = 0.1 * sin(aConeHalfAngle);
	for (i = 0; i < 3; i++)
		anAxis[i] = thePerpendicular[i] / theNorm + theAlong * theForward[i];
}

static double TelescopeSortKey(
	Matrix			*aMatrix,
	const double	anAxis[4])
{
	//	Added November 2026 (version 4):  like MakeSortKey(), with the axis
	//	from TelescopeSortKeyAxis().
	return anAxis[0] * aMatrix->m[3][0]
		 + anAxis[1] * aMatrix->m[3][1]
		 + anAxis[2] * aMatrix->m[3][2]
		 + anAxis[3] * aMatrix->m[3][3];
}

static double MakeSortKey(Matrix *aMatrix)
{
	//	To store the tiles efficiently on a binary tree,
	//	we need a sort key that is likely to take distinct values
	//	for distinct matrices.  I don't see any way to achieve
	//	this goal with complete rigor (one can't map R³ into R
	//	injectively), but we should obtain fairly good results
	//	by taking the image of the origin (0,0,0,1) and projecting
	//	it onto an arbitrarily chosen axis.  If the chosen axis
	//	doesn't align with the group in any way, the sort keys
	//	should all be distinct.
	//
	//	A further benefit of this scheme is that the binary tree's
	//	root node, which will contain the identity matrix, will get
	//	a value of zero, exactly in the middle of the distribution!
	//	From there, one expects the remaining nodes to fill out
	//	a more-or-less balanced tree.
	//
	//	Uh-oh.  I forgot that in the spherical case different group
	//	elements will sit "one above the other", meaning their images
	//	of the origin differ only in the sign of the w-cooordinate.
	//	So let's throw in a weak dependence on w to resolve such
	//	degeneracies without making the sort key distribution
	//	too asymetrical in the flat and hyperbolic cases.
	//
	//	Of course, if one were using exact arithmetic then more robust
	//	schemes would be possible.

	static const double	theArbitraryAxis[4] =
						{
							0.16790445172382044311,
							0.31996944449851782048,
							0.93243104285444785608,
							SORT_KEY_W_DEPENDENCE
						};

	return theArbitraryAxis[0] * aMatrix->m[3][0]
		 + theArbitraryAxis[1] * aMatrix->m[3][1]
		 + theArbitraryAxis[2] * aMatrix->m[3][2]
		 + theArbitraryAxis[3] * aMatrix->m[3][3];
}


static ErrorText AddToTiling(
	TilingInProgress	*aTiling,
	Matrix				*aMatrix,
	double				aSortKey,
	double				aTranslationDistance,
	double				aScale)		//	version 6.1:  1 for the full search (see TileBucketLevel())
{
	unsigned int	theIndex,
					theMaxNumBlocks,
					i;
	Tile			**theBlocks,
					*theNewTile;
	ErrorText		theErrorMessage;
	TileSlot		theSlot;

	//	Modified December 2026 (version 6.1):  the new tile goes at the end of the
	//	blocks, which is also the end of the queue, and into the hash table.

	theIndex = aTiling->itsNumTiles;
	if (theIndex >= TILE_MAX_NUM_TILES)
		return u"Too many tiles in AddToTiling().";

	//	Start a new block when the last one is full.
	if ((theIndex & (TILE_BLOCK_SIZE - 1)) == 0)
	{
		if (aTiling->itsNumBlocks == aTiling->itsMaxNumBlocks)
		{
			theMaxNumBlocks = (aTiling->itsMaxNumBlocks > 0 ? 2 * aTiling->itsMaxNumBlocks : 16);
			theBlocks = (Tile **) GET_MEMORY(theMaxNumBlocks * sizeof(Tile *));
			if (theBlocks == NULL)
				return u"Out of memory in AddToTiling().";
			for (i = 0; i < aTiling->itsNumBlocks; i++)
				theBlocks[i] = aTiling->itsBlocks[i];
			FREE_MEMORY_SAFELY(aTiling->itsBlocks);
			aTiling->itsBlocks			= theBlocks;
			aTiling->itsMaxNumBlocks	= theMaxNumBlocks;
		}
		aTiling->itsBlocks[aTiling->itsNumBlocks] = (Tile *) GetBigMemory(TILE_BLOCK_SIZE * sizeof(Tile));
		if (aTiling->itsBlocks[aTiling->itsNumBlocks] == NULL)
			return u"Out of memory in AddToTiling().";
		aTiling->itsNumBlocks++;
	}

	//	Keep the hash table at most half full.
	if (2 * ((uint64_t) theIndex + 1) > aTiling->itsNumSlots)
	{
		theErrorMessage = GrowTileTable(aTiling);
		if (theErrorMessage != NULL)
			return theErrorMessage;
	}

	//	Copy the basic data.
	theNewTile = TileAt(aTiling, theIndex);
	theNewTile->itsMatrix				= *aMatrix;
	theNewTile->itsSortKey				= aSortKey;
	theNewTile->itsTranslationDistance	= aTranslationDistance;

	theSlot.itsSortKey		= aSortKey;
	theSlot.itsTilePlusOne	= theIndex + 1;
	theSlot.itsLevel		= TileBucketLevel(aTiling, aScale);
	InsertIntoTileTable(aTiling->itsSlots, aTiling->itsNumSlots, theSlot);

	//	Update the tile count.
	aTiling->itsNumTiles++;

	return NULL;
}


static double TranslationDistance(Matrix *aMatrix)
{
	//	Spherical case O(4)
	if (aMatrix->m[3][3] <  1.0)
		return SafeAcos(aMatrix->m[3][3]);

	//	Flat case Isom(E³)
	//	(Would also work for elements of O(4) and O(3,1) that fix the origin,
	//	even though Curved Spaces allows no such elements except the identity.)
	if (aMatrix->m[3][3] == 1.0)
		return sqrt(aMatrix->m[3][0] * aMatrix->m[3][0]
				  + aMatrix->m[3][1] * aMatrix->m[3][1]
				  + aMatrix->m[3][2] * aMatrix->m[3][2]);

	//	Hyperbolic case O(3,1)
	if (aMatrix->m[3][3] >  1.0)
		return SafeAcosh(aMatrix->m[3][3]);

	return 0.0;	//	suppress compiler warnings
}


static ErrorText PreorderOfSearchTree(
	TilingInProgress	*aTiling,
	Tile				**anArray)	//	output, aTiling->itsNumTiles pointers
{
	//	Added December 2026 (version 6.1).  Weeks' search kept the tiles on a binary tree,
	//	putting each new tile below the others, to the left of a tile whose sort key
	//	exceeds its own and otherwise to the right, and CopyPointersToArray() then listed
	//	them in pre-order:  each tile, then the tiles to its left, then those to its right.
	//	The first tile found is the root, the tiles to its left are those whose keys are
	//	less than the root's, in the order found, and the tiles to its right are the rest,
	//	in the order found.  So separating the tiles that way, keeping their order, and
	//	doing the same within each part, lists them exactly as CopyPointersToArray() did.
	//	qsort() isn't stable, and tiles at equal distances are common (in flat spaces
	//	especially), so the tiling comes out in Weeks' order only if qsort() gets
	//	the tiles in Weeks' order.
	//
	//	The search is done with the hash table, so its memory (16 bytes for each of at least
	//	twice as many slots as there are tiles) holds the two arrays of keyed tiles here,
	//	and the function frees it at the end.

	typedef struct
	{
		double			itsSortKey;
		unsigned int	itsTile;
	} KeyedTile;
	typedef struct
	{
		unsigned int	itsStart,
						itsEnd;
	} TileRange;

	ErrorText		theErrorMessage	= NULL;
	unsigned int	theNumTiles		= aTiling->itsNumTiles,
					theNumListed	= 0,
					theNumRanges	= 0,
					theStart,
					theEnd,
					theNumLeft,
					theNumRight,
					i;
	KeyedTile		*theTiles		= NULL,
					*theRightTiles	= NULL,
					thePivot;
	TileRange		*theRanges		= NULL;

	if (theNumTiles == 0)
		goto CleanUpPreorderOfSearchTree;

	if (aTiling->itsSlots == NULL
	 || aTiling->itsNumSlots * sizeof(TileSlot) < 2 * (uint64_t) theNumTiles * sizeof(KeyedTile))
	{
		theErrorMessage = u"Grave error:  no room to list the Tiles in PreorderOfSearchTree().";
		goto CleanUpPreorderOfSearchTree;
	}
	theTiles		= (KeyedTile *) aTiling->itsSlots;
	theRightTiles	= theTiles + theNumTiles;

	//	At most one range waits for each tile, but in practice only a few hundred do,
	//	and GetBigMemory()'s pages take up memory only when used.
	theRanges = (TileRange *) GetBigMemory(theNumTiles * sizeof(TileRange));
	if (theRanges == NULL)
	{
		theErrorMessage = u"Can't get memory to sort Tiles.";
		goto CleanUpPreorderOfSearchTree;
	}

	for (i = 0; i < theNumTiles; i++)
	{
		theTiles[i].itsSortKey	= TileAt(aTiling, i)->itsSortKey;
		theTiles[i].itsTile		= i;
	}

	theRanges[theNumRanges++] = (TileRange) {0, theNumTiles};
	while (theNumRanges > 0)
	{
		theNumRanges--;
		theStart	= theRanges[theNumRanges].itsStart;
		theEnd		= theRanges[theNumRanges].itsEnd;

		while (theStart < theEnd)
		{
			//	The range's first tile is the root of its subtree.
			thePivot = theTiles[theStart];
			anArray[theNumListed++] = TileAt(aTiling, thePivot.itsTile);

			//	Separate the rest, keeping their order.
			theNumLeft	= 0;
			theNumRight	= 0;
			for (i = theStart + 1; i < theEnd; i++)
			{
				if (theTiles[i].itsSortKey < thePivot.itsSortKey)
					theTiles[theStart + 1 + theNumLeft++] = theTiles[i];
				else
					theRightTiles[theNumRight++] = theTiles[i];
			}
			for (i = 0; i < theNumRight; i++)
				theTiles[theStart + 1 + theNumLeft + i] = theRightTiles[i];

			//	List the left part next, and the right part after it.
			if (theNumRight > 0)
				theRanges[theNumRanges++] = (TileRange) {theStart + 1 + theNumLeft, theEnd};
			theStart	= theStart + 1;
			theEnd		= theStart + theNumLeft;
		}
	}

	if (theNumListed != theNumTiles)
		theErrorMessage = u"Grave error while listing the Tiles in PreorderOfSearchTree().";

CleanUpPreorderOfSearchTree:

	FreeBigMemory(theRanges, theNumTiles * sizeof(TileRange));
	FreeTileTable(aTiling);

	return theErrorMessage;
}


static __cdecl signed int CompareTranslationDistances(
	const void	*p1,
	const void	*p2)
{
	double	theDifference;

	theDifference = (*((Tile **) p1))->itsTranslationDistance
				  - (*((Tile **) p2))->itsTranslationDistance;

	if (theDifference < 0.0)
		return -1;

	if (theDifference > 0.0)
		return +1;

	return 0;
}


ErrorText NeedsBackHemisphere(
	MatrixList	*aHolonomyGroup,			//	input
	SpaceType	aSpaceType,					//	input
	bool		*aDrawBackHemisphereFlag)	//	output
{
	unsigned int	i;

	//	Test for missing input.
	if (aHolonomyGroup == NULL)
		return u"NULL matrix list passed to NeedsBackHemisphere().";

	if (aSpaceType == SpaceSpherical)
	{
		//	If the antipodal matrix is present the scenery will be
		//	antipodally symmetric and there'll be no need to draw
		//	the back hemisphere.

		*aDrawBackHemisphereFlag = true;

		for (i = 0; i < aHolonomyGroup->itsNumMatrices; i++)
			if (fabs(aHolonomyGroup->itsMatrices[i].m[3][3] - (-1.0)) < ANTIPODAL_EPSILON)
				*aDrawBackHemisphereFlag = false;
	}
	else
	{
		//	Flat and hyperbolic spaces never need to draw a "back hemisphere".
		*aDrawBackHemisphereFlag = false;
	}

	return NULL;
}

