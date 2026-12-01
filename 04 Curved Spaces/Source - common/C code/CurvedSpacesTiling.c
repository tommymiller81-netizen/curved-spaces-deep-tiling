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
#include <stdatomic.h>	//	version 6.1
#if defined(__APPLE__)
#include <dispatch/dispatch.h>	//	for the search on all cores (version 6.1)
#include <pthread/qos.h>
#include <sys/sysctl.h>
#define TILING_IN_PARALLEL	1
#else
#define TILING_IN_PARALLEL	0
#endif
#if defined(__APPLE__) && ! defined(TILING_BIG_MEMORY_FROM_MALLOC)
#include <sys/mman.h>	//	for mmap() (version 6.1)
#include <unistd.h>		//	for getpagesize() (version 6.1)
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

typedef struct
{
	double			itsSortKey;		//	the tile's sort key, and later its translation distance (see PreorderOfSearchTree())
	unsigned int	itsTile;
} KeyedTile;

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

//	Added December 2026 (version 6.1):  what a search looks for (see SearchTiles()).
typedef bool (*RegionTest)(Matrix *aCandidate, Matrix *aViewMatrix, const void *aRegion);
typedef struct
{
	MatrixList		*itsGenerators;			//	the search multiplies each tile by these
	bool			itsRegionFlag;			//	the telescope or the horn?
	double			itsTilingRadius;		//	the full search's radius
	RegionTest		itsRegionTest;			//	the region search's test, view matrix and region
	Matrix			*itsViewMatrix;
	const void		*itsRegion;
	const double	*itsKeyAxis;			//	for TelescopeSortKey()
	SpaceType		itsSpaceType;
	unsigned int	itsMaxNumTiles;			//	the region search stops beyond this
	ErrorText		itsTooManyTilesMessage;
} TileSearch;


static void					FreeTilingInProgress(TilingInProgress *aTiling);	//	version 6.1
static void					FreeTileTable(TilingInProgress *aTiling);			//	version 6.1
static void					TrimTileTable(TilingInProgress *aTiling, size_t aNumBytesToKeep);	//	version 6.1
static inline Tile			*TileAt(const TilingInProgress *aTiling, unsigned int anIndex);	//	version 6.1
static double				MakeSortKey(Matrix *aMatrix);
static void					TelescopeSortKeyAxis(Matrix *aViewMatrix, SpaceType aSpaceType, double aConeHalfAngle, double anAxis[4]);	//	added November 2026 (version 4)
static double				TelescopeSortKey(Matrix *aMatrix, const double anAxis[4]);												//	added November 2026 (version 4)
static ErrorText			AddToTiling(TilingInProgress *aTiling, Matrix *aMatrix, double aSortKey, double aTranslationDistance, double aScale);
static ErrorText			SearchTiles(TilingInProgress *aTiling, const TileSearch *aSearch);	//	version 6.1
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
static ErrorText			PreorderOfSearchTree(TilingInProgress *aTiling, KeyedTile **someTiles);	//	version 6.1
static void					SortTilesByDistance(TilingInProgress *aTiling, KeyedTile *someTiles);		//	version 6.1
static void					CopyTileMatrices(const TilingInProgress *aTiling, const KeyedTile *someSortedTiles, unsigned int aFirst, MatrixList *aList);	//	version 6.1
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
	TileSearch			theSearch;													//	added December 2026 (version 6.1)
	Matrix				theIdentityMatrix,
						theInverse;
	KeyedTile			*theSortedTiles				= NULL;	//	added December 2026 (version 6.1)
	unsigned int		i;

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

	//	Search (modified December 2026, version 6.1:  on all the cores, with the same result;
	//	see SearchTiles()).
	theSearch.itsGenerators			= theExtendedGeneratorList;
	theSearch.itsRegionFlag			= false;
	theSearch.itsTilingRadius		= aTilingRadius;
	theSearch.itsRegionTest			= NULL;
	theSearch.itsViewMatrix			= NULL;
	theSearch.itsRegion				= NULL;
	theSearch.itsKeyAxis			= NULL;
	theSearch.itsSpaceType			= SpaceNone;
	theSearch.itsMaxNumTiles		= 0;
	theSearch.itsTooManyTilesMessage	= NULL;
	theErrorMessage = SearchTiles(&theTilingInProgress, &theSearch);
	if (theErrorMessage != NULL)
		goto CleanUpConstructHolonomyGroup;

	//	Sort the Tiles.
	//
	//	Note:  We'll sort the tiles again at render time,
	//	but I'm leaving this sort in place here as well,
	//	for future flexibility and robustness.
	//	In effect, this sort sorts relative to the original
	//	distances within the tiling, while the render-time sort
	//	sorts relative to the distance to the observer.

	//		Version 6.1:  list the Tiles in the order in which Weeks' tree listed them
	//		(see PreorderOfSearchTree()), as (sort key, tile) pairs in the hash table's memory.
	theErrorMessage = PreorderOfSearchTree(&theTilingInProgress, &theSortedTiles);
	if (theErrorMessage != NULL)
		goto CleanUpConstructHolonomyGroup;

	//		Call the standard library's QuickSort implementation
	//		to sort the Tiles by distance.
	//		(Added November 2026, version 4:  progress reports before and after.)
	if ( ! ReportProgress(ProgressPhaseSorting, 0.0, theTilingInProgress.itsNumTiles) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpConstructHolonomyGroup;
	}
	SortTilesByDistance(&theTilingInProgress, theSortedTiles);

	//	Copy the matrices to aHolonomyGroup (our final output variable!).
	*aHolonomyGroup = AllocateMatrixList(theTilingInProgress.itsNumTiles);
	if (*aHolonomyGroup == NULL)
	{
		theErrorMessage = u"Couldn't get memory for aHolonomyGroup in ConstructHolonomyGroup().";
		goto CleanUpConstructHolonomyGroup;
	}
	CopyTileMatrices(&theTilingInProgress, theSortedTiles, 0, *aHolonomyGroup);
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

	//	The Tiles live in theTilingInProgress's blocks (version 6.1),
	//	and theSortedTiles in its hash table's memory.
	FreeTilingInProgress(&theTilingInProgress);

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
//	(Version 6.1:  RegionTest is defined near the top of the file.)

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
	TileSearch			theSearch;												//	added December 2026 (version 6.1)
	Matrix				theIdentityMatrix;
	double				theKeyAxis[4];	//	added November 2026 (version 4)
	KeyedTile			*theSortedTiles			= NULL;	//	added December 2026 (version 6.1)
	unsigned int		theNumSkipped;					//	added November 2026 (version 6)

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

	//	Version 6.1:  the search on all the cores, with the same result (see SearchTiles()).
	theSearch.itsGenerators			= aFacePairings;
	theSearch.itsRegionFlag			= true;
	theSearch.itsTilingRadius		= 0.0;
	theSearch.itsRegionTest			= aRegionTest;
	theSearch.itsViewMatrix			= aViewMatrix;
	theSearch.itsRegion				= aRegion;
	theSearch.itsKeyAxis			= theKeyAxis;
	theSearch.itsSpaceType			= aSpaceType;
	theSearch.itsMaxNumTiles		= aMaxNumTiles;
	theSearch.itsTooManyTilesMessage	= aTooManyTilesMessage;
	theErrorMessage = SearchTiles(&theTilingInProgress, &theSearch);
	if (theErrorMessage != NULL)
		goto CleanUpConstructTelescopeHolonomyGroup;

	//	Sort the tiles by their distance from the basepoint, as ConstructHolonomyGroup() does.
	theErrorMessage = PreorderOfSearchTree(&theTilingInProgress, &theSortedTiles);	//	version 6.1
	if (theErrorMessage != NULL)
		goto CleanUpConstructTelescopeHolonomyGroup;
	if ( ! ReportProgress(ProgressPhaseSorting, 0.0, theTilingInProgress.itsNumTiles) )	//	added November 2026 (version 4)
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpConstructTelescopeHolonomyGroup;
	}
	SortTilesByDistance(&theTilingInProgress, theSortedTiles);

	//	Added November 2026 (version 6):  leave out the nearest tiles, if asked to.
	//	(Version 6.1:  theSortedTiles hold the translation distances.)
	theNumSkipped = 0;
	if (aMinTranslationDistance >= 0.0)
		while (theNumSkipped < theTilingInProgress.itsNumTiles
			&& theSortedTiles[theNumSkipped].itsSortKey <= aMinTranslationDistance)
			theNumSkipped++;

	*aHolonomyGroup = AllocateMatrixList(theTilingInProgress.itsNumTiles - theNumSkipped);
	if (*aHolonomyGroup == NULL)
	{
		theErrorMessage = u"Couldn't get memory for aHolonomyGroup in ConstructTelescopeHolonomyGroup().";
		goto CleanUpConstructTelescopeHolonomyGroup;
	}
	CopyTileMatrices(&theTilingInProgress, theSortedTiles, theNumSkipped, *aHolonomyGroup);
	if ( ! ReportProgress(ProgressPhaseSorting, theTilingInProgress.itsNumTiles, theTilingInProgress.itsNumTiles) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpConstructTelescopeHolonomyGroup;
	}

CleanUpConstructTelescopeHolonomyGroup:

	if (theErrorMessage != NULL)
		FreeMatrixList(aHolonomyGroup);

	FreeTilingInProgress(&theTilingInProgress);	//	version 6.1:  the tiles, and theSortedTiles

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

static void TrimTileTable(
	TilingInProgress	*aTiling,
	size_t				aNumBytesToKeep)
{
	//	Version 6.1:  once the search is done, PreorderOfSearchTree() needs only the start of
	//	the hash table's memory, and gives back the rest (when it came from mmap()).
#if defined(__APPLE__) && ! defined(TILING_BIG_MEMORY_FROM_MALLOC)
	size_t	thePageSize,
			theOldSize,
			theNewSize;

	thePageSize	= (size_t) getpagesize();
	theOldSize	= aTiling->itsNumSlots * sizeof(TileSlot);
	theNewSize	= (aNumBytesToKeep + thePageSize - 1) / thePageSize * thePageSize;
	if (aTiling->itsSlots != NULL && theNewSize >= sizeof(TileSlot) && theNewSize < theOldSize
	 && munmap((char *) aTiling->itsSlots + theNewSize, theOldSize - theNewSize) == 0)
		aTiling->itsNumSlots = theNewSize / sizeof(TileSlot);	//	so that FreeTileTable() frees the rest
#else
	(void) aTiling;
	(void) aNumBytesToKeep;
#endif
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


//	Version 6.1:  the search on all cores.
//
//	Weeks' search is a breadth-first search.  It takes the tiles in the order found, and
//	for each tile, and each generator in turn, it makes a candidate tile and keeps it unless
//	it was found before.  The parallel search takes the tiles in batches, in the same order,
//	each batch being tiles already found, and does each batch in three passes:
//
//	1.	All cores make the batch's candidates and look each one up among the tiles found
//		so far.  The hash table doesn't change during this pass.  A candidate found there
//		is dropped, as Weeks' search drops it; the rest are kept, in the order in which
//		Weeks' search would have made them.
//	2.	Two kept candidates may be the same tile, reached from two tiles of the batch.
//		Weeks' search keeps the first and drops the later ones.  So the kept candidates are
//		divided into groups by sort key, and each core takes some of the groups, going
//		through each group's candidates in Weeks' order and keeping each one unless it is
//		the same tile as one it kept earlier.  A candidate whose duplicates could lie in
//		another group (its sort key is that close to the group's edge) gets looked up in
//		that group too, afterwards; if it matches a candidate there, which essentially
//		never happens, the pass is redone on one core, in Weeks' order.
//	3.	The candidates that remain are added to the tiling, in Weeks' order, and go into
//		the hash table.
//
//	So the tiles, and their order, are exactly those of Weeks' search, on any number of
//	cores.  Small batches (the first few layers around the origin) are done Weeks' way,
//	one tile at a time.

#define TILE_BATCH_SIZE				(1u << 18)	//	at most this many tiles in a batch
#define TILE_CHUNK_SIZE				256			//	tiles in each piece of pass 1
#define PARALLEL_MIN_CANDIDATES		4096		//	smaller batches are done one tile at a time (thin flat telescopes have many small ones)
#define TILE_GROUP_BITS				10			//	a group holds 1024 consecutive buckets
#define TILE_GROUPS_PER_THREAD		4


typedef struct
{
	uint32_t	itsParent;				//	the tile that, times the generator, gives the candidate
	uint16_t	itsGenerator;
	uint8_t		itsAcceptedFlag,
				itsFragileFlag;			//	could a duplicate lie in another group?
	double		itsSortKey,
				itsTranslationDistance;
	uint32_t	itsGroup;
	int32_t		itsLevel;
} Candidate;

static _Atomic unsigned int	gTilingNumThreads	= 0;	//	0 means all the cores
#ifdef TILING_TEST_HOOKS
static _Atomic bool			gTilingRedoDuplicatesOnOneCore	= false;
static _Atomic unsigned int	gTilingNumBatches				= 0,
							gTilingNumRedos					= 0;
void TilingTestRedoDuplicatesOnOneCore(bool aFlag) { atomic_store(&gTilingRedoDuplicatesOnOneCore, aFlag); }
void TilingTestCounts(unsigned int *aNumBatches, unsigned int *aNumRedos) { *aNumBatches = atomic_load(&gTilingNumBatches); *aNumRedos = atomic_load(&gTilingNumRedos); }
#endif

void SetTilingThreadCount(unsigned int aNumThreads)
{
	//	For the tests:  how many cores a build may use (0 for all of them).
	atomic_store(&gTilingNumThreads, aNumThreads);
}

unsigned int TilingThreadCount(void)
{
	unsigned int	theNumThreads;
#if TILING_IN_PARALLEL
	int				theNumCores		= 0;
	size_t			theSize			= sizeof(theNumCores);
#endif

	theNumThreads = atomic_load(&gTilingNumThreads);
	if (theNumThreads > 0)
		return theNumThreads;
#if TILING_IN_PARALLEL
	if (sysctlbyname("hw.activecpu", &theNumCores, &theSize, NULL, 0) == 0 && theNumCores > 0)
		return (unsigned int) theNumCores;
#endif
	return 1;
}

static inline double CandidateScale(
	const TileSearch	*aSearch,
	const Matrix		*aCandidate,
	double				aTranslationDistance)
{
	double	theScale;

	if ( ! aSearch->itsRegionFlag )
		return 1.0;

	theScale = fabs(aCandidate->m[3][3]);
	if (aSearch->itsSpaceType == SpaceFlat)
		theScale = 1.0 + aTranslationDistance;
	if (theScale < 1.0)
		theScale = 1.0;
	return theScale;
}

static inline bool MakeCandidate(
	const TileSearch	*aSearch,
	const Matrix		*aTileMatrix,
	unsigned int		aGenerator,
	Matrix				*aCandidate,			//	output
	double				*aTranslationDistance,	//	output
	double				*aSortKey,				//	output
	double				*aScale)				//	output
{
	//	Exactly what Weeks' search does with each tile and generator
	//	(and, for the telescope and the horn, what version 4 does).

	//	Pre-multiplying (not post-multiplying!) a matrix
	//	by a generator yields a neighbor of the given tile.
	MatrixProduct(&aSearch->itsGenerators->itsMatrices[aGenerator], aTileMatrix, aCandidate);
	*aTranslationDistance = TranslationDistance(aCandidate);

	if ( ! aSearch->itsRegionFlag )
	{
		if (*aTranslationDistance > aSearch->itsTilingRadius)
			return false;
		*aSortKey	= MakeSortKey(aCandidate);
		*aScale		= 1.0;
	}
	else
	{
		if ( ! (*aSearch->itsRegionTest)(aCandidate, aSearch->itsViewMatrix, aSearch->itsRegion) )
			return false;
		*aSortKey	= TelescopeSortKey(aCandidate, aSearch->itsKeyAxis);
		*aScale		= CandidateScale(aSearch, aCandidate, *aTranslationDistance);
	}

	return true;
}

#if TILING_IN_PARALLEL
typedef struct
{
	void			*itsContext;
	void			(*itsTask)(void *aContext, unsigned int aTask);
	unsigned int	itsNumTasks;
	_Atomic unsigned int	itsNextTask;
} SimpleParallelJob;

static void SimpleParallelWorker(void *aJob)
{
	SimpleParallelJob	*theJob	= (SimpleParallelJob *) aJob;
	unsigned int		theTask;

	for ( ; ; )
	{
		theTask = atomic_fetch_add_explicit(&theJob->itsNextTask, 1, memory_order_relaxed);
		if (theTask >= theJob->itsNumTasks)
			break;
		(*theJob->itsTask)(theJob->itsContext, theTask);
	}
}
#endif

static void ParallelFor(
	void			*aContext,
	void			(*aTask)(void *aContext, unsigned int aTask),
	unsigned int	aNumTasks)
{
	//	Runs aTask for every task number, on as many cores as TilingThreadCount() allows.

	unsigned int		theNumWorkers,
						i;
#if TILING_IN_PARALLEL
	SimpleParallelJob	theJob;
	dispatch_group_t	theGroup;
	dispatch_queue_t	theQueue;
#endif

	theNumWorkers = TilingThreadCount();
	if (theNumWorkers > aNumTasks)
		theNumWorkers = aNumTasks;

#if TILING_IN_PARALLEL
	if (theNumWorkers > 1)
	{
		theJob.itsContext	= aContext;
		theJob.itsTask		= aTask;
		theJob.itsNumTasks	= aNumTasks;
		atomic_init(&theJob.itsNextTask, 0);
		theGroup = dispatch_group_create();
		theQueue = dispatch_get_global_queue(qos_class_self(), 0);
		for (i = 0; i < theNumWorkers; i++)
			dispatch_group_async_f(theGroup, theQueue, &theJob, SimpleParallelWorker);
		dispatch_group_wait(theGroup, DISPATCH_TIME_FOREVER);
		dispatch_release(theGroup);
		return;
	}
#endif

	for (i = 0; i < aNumTasks; i++)
		(*aTask)(aContext, i);
}

#if TILING_IN_PARALLEL
typedef struct
{
	void			*itsContext;
	void			(*itsTask)(void *aContext, unsigned int aTask);
	unsigned int	itsNumTasks;
	_Atomic unsigned int	itsNextTask,
							itsNumDone;
	_Atomic bool	itsCancelFlag;
} ReportingParallelJob;

static void ReportingParallelWorker(void *aJob)
{
	ReportingParallelJob	*theJob	= (ReportingParallelJob *) aJob;
	unsigned int			theTask;

	while ( ! atomic_load_explicit(&theJob->itsCancelFlag, memory_order_relaxed) )
	{
		theTask = atomic_fetch_add_explicit(&theJob->itsNextTask, 1, memory_order_relaxed);
		if (theTask >= theJob->itsNumTasks)
			break;
		(*theJob->itsTask)(theJob->itsContext, theTask);
		atomic_fetch_add_explicit(&theJob->itsNumDone, 1, memory_order_relaxed);
	}
}
#endif

bool ParallelForReportingProgress(
	void			*aContext,
	void			(*aTask)(void *aContext, unsigned int aTask),
	unsigned int	aNumTasks,
	ProgressPhase	aPhase,
	double			aTotal)		//	what the progress reports count to
{
	//	Added December 2026 (version 6.1):  runs aTask for every task number on as many cores
	//	as TilingThreadCount() allows, while this thread reports progress in aPhase (every
	//	50 ms; the progress reports belong to the thread that started them).  On one core it
	//	runs the tasks in order, reporting progress before each.  Returns false if the user
	//	stopped the work, in which case some tasks may not have run.

	unsigned int			theNumWorkers,
							i;
#if TILING_IN_PARALLEL
	ReportingParallelJob	theJob;
	dispatch_group_t		theGroup;
	dispatch_queue_t		theQueue;
	bool					theCancelledFlag;
#endif

	theNumWorkers = TilingThreadCount();
	if (theNumWorkers > aNumTasks)
		theNumWorkers = aNumTasks;

#if TILING_IN_PARALLEL
	if (theNumWorkers > 1)
	{
		if ( ! ReportProgress(aPhase, 0.0, aTotal) )	//	the stage begins
			return false;
		theJob.itsContext	= aContext;
		theJob.itsTask		= aTask;
		theJob.itsNumTasks	= aNumTasks;
		atomic_init(&theJob.itsNextTask, 0);
		atomic_init(&theJob.itsNumDone, 0);
		atomic_init(&theJob.itsCancelFlag, false);
		theGroup = dispatch_group_create();
		theQueue = dispatch_get_global_queue(qos_class_self(), 0);
		for (i = 0; i < theNumWorkers; i++)
			dispatch_group_async_f(theGroup, theQueue, &theJob, ReportingParallelWorker);
		while (dispatch_group_wait(theGroup, dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC)) != 0)
		{
			if ( ! ReportProgress(aPhase, aTotal * atomic_load(&theJob.itsNumDone) / aNumTasks, aTotal) )
				atomic_store(&theJob.itsCancelFlag, true);
		}
		dispatch_release(theGroup);
		theCancelledFlag = atomic_load(&theJob.itsCancelFlag);
		return ! theCancelledFlag && ReportProgress(aPhase, aTotal, aTotal);
	}
#endif

	for (i = 0; i < aNumTasks; i++)
	{
		if ( ! ReportProgress(aPhase, aTotal * i / aNumTasks, aTotal) )
			return false;
		(*aTask)(aContext, i);
	}
	return true;
}

static ErrorText SearchFromTile(
	TilingInProgress	*aTiling,
	const TileSearch	*aSearch,
	unsigned int		aTileIndex)
{
	//	Weeks' way, for one tile.

	ErrorText		theErrorMessage;
	const Tile		*theTile;
	Matrix			theCandidate;
	double			theTranslationDistance,
					theSortKey,
					theScale;
	unsigned int	i;

	//	AddToTiling() never moves a tile, so theTile stays valid.
	theTile = TileAt(aTiling, aTileIndex);

	for (i = 0; i < aSearch->itsGenerators->itsNumMatrices; i++)
	{
		if ( ! MakeCandidate(aSearch, &theTile->itsMatrix, i, &theCandidate,
				&theTranslationDistance, &theSortKey, &theScale) )
			continue;

		//	Reject candidates already found earlier.
		if (TilingContainsMatrix(aTiling, &theCandidate, theSortKey,
				SORT_KEY_EPSILON * theScale, TILING_EPSILON * theScale, theScale))
			continue;

		if (aSearch->itsRegionFlag && aTiling->itsNumTiles >= aSearch->itsMaxNumTiles)
			return aSearch->itsTooManyTilesMessage;

		//	Add the candidate to the tiling.
		theErrorMessage = AddToTiling(aTiling, &theCandidate, theSortKey, theTranslationDistance, theScale);
		if (theErrorMessage != NULL)
			return theErrorMessage;
	}

	return NULL;
}

#if TILING_IN_PARALLEL

typedef struct
{
	TilingInProgress	*itsTiling;
	const TileSearch	*itsSearch;
	unsigned int		itsBatchStart,
						itsBatchEnd,
						itsNumGenerators,
						itsNumChunks,
						itsNumGroups;
	size_t				itsChunkCapacity;		//	candidates in each chunk's piece of itsCandidates
	Candidate			*itsCandidates;			//	each chunk's candidates, in Weeks' order
	size_t				itsCandidatesSize;		//	bytes
	unsigned int		*itsChunkCounts,		//	how many candidates each chunk kept in pass 1
						*itsGroupCounts,		//	itsNumChunks x itsNumGroups, then where each goes in itsGroupOrder
						*itsGroupStarts,		//	itsNumGroups + 1
						*itsGroupOrder,			//	the candidates (their places in itsCandidates), by group, in Weeks' order
						*itsAcceptedCounts;		//	how many candidates each chunk adds to the tiling
	size_t				itsGroupOrderSize;
	TileSlot			*itsGroupSlots;			//	each group's hash table
	uint64_t			*itsGroupSlotStarts,	//	itsNumGroups + 1
						itsNumGroupSlots;
	_Atomic bool		itsCancelFlag,
						itsRedoFlag;			//	a duplicate may lie in another group
	_Atomic unsigned int	itsNumTilesDone;	//	for the progress reports
	TileSlot			*itsOldSlots;			//	when the table grows
	uint64_t			itsNumOldSlots;
} TileBatch;

typedef struct
{
	TileBatch		*itsBatch;
	void			(*itsTask)(TileBatch *aBatch, unsigned int aTask);
	unsigned int	itsNumTasks;
	_Atomic unsigned int	itsNextTask;
} ParallelJob;

static void ParallelWorker(void *aJob)
{
	ParallelJob		*theJob	= (ParallelJob *) aJob;
	unsigned int	theTask;

	while ( ! atomic_load_explicit(&theJob->itsBatch->itsCancelFlag, memory_order_relaxed) )
	{
		theTask = atomic_fetch_add_explicit(&theJob->itsNextTask, 1, memory_order_relaxed);
		if (theTask >= theJob->itsNumTasks)
			break;
		(*theJob->itsTask)(theJob->itsBatch, theTask);
	}
}

static bool RunInParallel(
	TileBatch		*aBatch,
	void			(*aTask)(TileBatch *aBatch, unsigned int aTask),
	unsigned int	aNumTasks,
	unsigned int	aNumProcessedBefore)	//	for the progress reports
{
	//	Runs aTask for every task number on all the cores, while this thread waits,
	//	reporting progress every 50 ms.  Only this thread reports progress, since the
	//	progress reports belong to the thread that started them (see StartProgress()).
	//	Returns false if the user stopped the build.

	ParallelJob			theJob;
	dispatch_group_t	theGroup;
	dispatch_queue_t	theQueue;
	unsigned int		theNumWorkers,
						i;

	if (aNumTasks == 0)
		return ! atomic_load(&aBatch->itsCancelFlag);

	theJob.itsBatch		= aBatch;
	theJob.itsTask		= aTask;
	theJob.itsNumTasks	= aNumTasks;
	atomic_init(&theJob.itsNextTask, 0);

	theNumWorkers = TilingThreadCount();
	if (theNumWorkers > aNumTasks)
		theNumWorkers = aNumTasks;

	theGroup = dispatch_group_create();
	theQueue = dispatch_get_global_queue(qos_class_self(), 0);
	for (i = 0; i < theNumWorkers; i++)
		dispatch_group_async_f(theGroup, theQueue, &theJob, ParallelWorker);

	while (dispatch_group_wait(theGroup, dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC)) != 0)
	{
		if ( ! ReportProgress(ProgressPhaseTiles,
				aNumProcessedBefore + atomic_load_explicit(&aBatch->itsNumTilesDone, memory_order_relaxed), 0.0) )
			atomic_store(&aBatch->itsCancelFlag, true);
	}
	dispatch_release(theGroup);

	return ! atomic_load(&aBatch->itsCancelFlag);
}

static inline uint32_t TileGroup(
	const TileBatch	*aBatch,
	int64_t			aBucket,
	int32_t			aLevel)
{
	return (uint32_t) (TileBucketHash(aBucket >> TILE_GROUP_BITS, aLevel) % aBatch->itsNumGroups);
}

static void BatchFindCandidates(		//	pass 1, for one chunk of tiles
	TileBatch		*aBatch,
	unsigned int	aChunk)
{
	const TileSearch	*theSearch		= aBatch->itsSearch;
	unsigned int		theFirstTile	= aBatch->itsBatchStart + aChunk * TILE_CHUNK_SIZE,
						theLastTile		= theFirstTile + TILE_CHUNK_SIZE,
						theNumKept		= 0,
						*theGroupCounts	= aBatch->itsGroupCounts + (size_t) aChunk * aBatch->itsNumGroups,
						t,
						i;
	Candidate			*theKept		= aBatch->itsCandidates + aChunk * aBatch->itsChunkCapacity,
						*k;
	const Tile			*theTile;
	Matrix				theCandidate;
	double				theTranslationDistance,
						theSortKey,
						theScale;
	int32_t				theLevel;

	if (theLastTile > aBatch->itsBatchEnd)
		theLastTile = aBatch->itsBatchEnd;

	for (t = theFirstTile; t < theLastTile; t++)
	{
		theTile = TileAt(aBatch->itsTiling, t);
		for (i = 0; i < aBatch->itsNumGenerators; i++)
		{
			if ( ! MakeCandidate(theSearch, &theTile->itsMatrix, i, &theCandidate,
					&theTranslationDistance, &theSortKey, &theScale) )
				continue;
			if (TilingContainsMatrix(aBatch->itsTiling, &theCandidate, theSortKey,
					SORT_KEY_EPSILON * theScale, TILING_EPSILON * theScale, theScale))
				continue;

			theLevel = TileBucketLevel(aBatch->itsTiling, theScale);
			k = &theKept[theNumKept++];
			k->itsParent				= t;
			k->itsGenerator				= (uint16_t) i;
			k->itsAcceptedFlag			= false;
			k->itsFragileFlag			= false;
			k->itsSortKey				= theSortKey;
			k->itsTranslationDistance	= theTranslationDistance;
			k->itsLevel					= theLevel;
			k->itsGroup					= TileGroup(aBatch, TileBucket(theSortKey, theLevel), theLevel);
			theGroupCounts[k->itsGroup]++;
		}
	}

	aBatch->itsChunkCounts[aChunk] = theNumKept;
	atomic_fetch_add_explicit(&aBatch->itsNumTilesDone, theLastTile - theFirstTile, memory_order_relaxed);
}

static void BatchSortIntoGroups(		//	for one chunk
	TileBatch		*aBatch,
	unsigned int	aChunk)
{
	unsigned int	*theNextPlaces	= aBatch->itsGroupCounts + (size_t) aChunk * aBatch->itsNumGroups,	//	by now, where each group's candidates go
					theFirst		= (unsigned int) (aChunk * aBatch->itsChunkCapacity),
					j;
	const Candidate	*theKept		= aBatch->itsCandidates + theFirst;

	for (j = 0; j < aBatch->itsChunkCounts[aChunk]; j++)
		aBatch->itsGroupOrder[theNextPlaces[theKept[j].itsGroup]++] = theFirst + j;
}

static inline void CandidateMatrix(
	const TileBatch	*aBatch,
	const Candidate	*aCandidate,
	Matrix			*aMatrix)	//	output
{
	//	The same product as in pass 1, so the same matrix, to the last bit.
	MatrixProduct(	&aBatch->itsSearch->itsGenerators->itsMatrices[aCandidate->itsGenerator],
					&TileAt(aBatch->itsTiling, aCandidate->itsParent)->itsMatrix,
					aMatrix);
}

static bool CandidateMatchesInGroup(
	const TileBatch	*aBatch,
	const TileSlot	*someSlots,			//	the group's hash table
	uint64_t		aNumSlots,
	int64_t			aBucket,
	int32_t			aLevel,
	const Candidate	*aCandidate,
	Matrix			*aMatrix,
	double			aSortKeyEpsilon,
	double			aMatrixEpsilon,
	bool			anAcceptedOnlyFlag)
{
	//	Is there a candidate in this bucket of the group's hash table that's the same tile?
	//	The same test as in TilingContainsMatrix().

	uint64_t		theMask	= aNumSlots - 1,
					j;
	const TileSlot	*theSlot;
	const Candidate	*theOther;
	Matrix			theOtherMatrix;

	for (j = TileBucketHash(aBucket, aLevel) & theMask; ; j = (j + 1) & theMask)
	{
		theSlot = &someSlots[j];
		if (theSlot->itsTilePlusOne == 0)
			return false;

		if (theSlot->itsLevel == aLevel
		 && ! (aCandidate->itsSortKey < theSlot->itsSortKey - aSortKeyEpsilon)
		 && ! (aCandidate->itsSortKey > theSlot->itsSortKey + aSortKeyEpsilon))
		{
			theOther = &aBatch->itsCandidates[theSlot->itsTilePlusOne - 1];
			if ( ! anAcceptedOnlyFlag || theOther->itsAcceptedFlag )
			{
				CandidateMatrix(aBatch, theOther, &theOtherMatrix);
				if (MatrixEquality(&theOtherMatrix, aMatrix, aMatrixEpsilon))
					return true;
			}
		}
	}
}

static void SettleCandidates(
	TileBatch		*aBatch,
	const uint32_t	*someCandidates,	//	places in aBatch->itsCandidates, in Weeks' order
	unsigned int	aNumCandidates,
	TileSlot		*someSlots,			//	an empty hash table, at least twice aNumCandidates
	uint64_t		aNumSlots,
	int64_t			aGroup)				//	-1 when settling all the candidates at once
{
	//	Keep each candidate unless an earlier one kept is the same tile, as Weeks' search does.

	unsigned int	k;
	Candidate		*theCandidate;
	Matrix			theMatrix;
	double			theScale,
					theSortKeyEpsilon,
					theMatrixEpsilon,
					theWidth;
	int32_t			theLowLevel,
					theHighLevel,
					theLevel;
	int64_t			theLowBucket,
					theHighBucket,
					theBucket;
	bool			theMatchFlag,
					theFragileFlag;
	TileSlot		theSlot;

	for (k = 0; k < aNumCandidates; k++)
	{
		theCandidate = &aBatch->itsCandidates[someCandidates[k]];
		CandidateMatrix(aBatch, theCandidate, &theMatrix);
		theScale			= CandidateScale(aBatch->itsSearch, &theMatrix, theCandidate->itsTranslationDistance);
		theSortKeyEpsilon	= SORT_KEY_EPSILON * theScale;
		theMatrixEpsilon	= TILING_EPSILON * theScale;

		//	The levels and buckets that TilingContainsMatrix() would look in.
		theLowLevel		= theCandidate->itsLevel;
		theHighLevel	= theCandidate->itsLevel;
		if (aBatch->itsTiling->itsScaledFlag)
		{
			if (TileBucketLevel(aBatch->itsTiling, theScale * (1.0 - TILE_SCALE_SLACK)) < theCandidate->itsLevel)
				theLowLevel = theCandidate->itsLevel - 1;
			if (TileBucketLevel(aBatch->itsTiling, theScale * (1.0 + TILE_SCALE_SLACK)) > theCandidate->itsLevel)
				theHighLevel = theCandidate->itsLevel + 1;
		}

		theMatchFlag	= false;
		theFragileFlag	= false;
		for (theLevel = theLowLevel; theLevel <= theHighLevel && ! theMatchFlag; theLevel++)
		{
			theWidth		= ldexp(TILE_BUCKET_WIDTH, theLevel);
			theLowBucket	= (int64_t) floor((theCandidate->itsSortKey - 2.0 * theSortKeyEpsilon) / theWidth);
			theHighBucket	= (int64_t) floor((theCandidate->itsSortKey + 2.0 * theSortKeyEpsilon) / theWidth);
			for (theBucket = theLowBucket; theBucket <= theHighBucket && ! theMatchFlag; theBucket++)
			{
				if (aGroup >= 0 && TileGroup(aBatch, theBucket, theLevel) != (uint32_t) aGroup)
				{
					theFragileFlag = true;	//	checked in another group afterwards
					continue;
				}
				theMatchFlag = CandidateMatchesInGroup(aBatch, someSlots, aNumSlots, theBucket, theLevel,
								theCandidate, &theMatrix, theSortKeyEpsilon, theMatrixEpsilon, true);
			}
		}

		theCandidate->itsAcceptedFlag	= ! theMatchFlag;
		theCandidate->itsFragileFlag	= theFragileFlag;

		theSlot.itsSortKey		= theCandidate->itsSortKey;
		theSlot.itsTilePlusOne	= someCandidates[k] + 1;
		theSlot.itsLevel		= theCandidate->itsLevel;
		InsertIntoTileTable(someSlots, aNumSlots, theSlot);
	}
}

static void BatchSettleGroup(		//	pass 2, for one group
	TileBatch		*aBatch,
	unsigned int	aGroup)
{
	SettleCandidates(	aBatch,
						aBatch->itsGroupOrder + aBatch->itsGroupStarts[aGroup],
						aBatch->itsGroupStarts[aGroup + 1] - aBatch->itsGroupStarts[aGroup],
						aBatch->itsGroupSlots + aBatch->itsGroupSlotStarts[aGroup],
						aBatch->itsGroupSlotStarts[aGroup + 1] - aBatch->itsGroupSlotStarts[aGroup],
						aGroup);
}

static void BatchCheckGroupEdges(		//	pass 2, afterwards, for one group
	TileBatch		*aBatch,
	unsigned int	aGroup)
{
	//	Could a candidate near the group's edge be the same tile as a candidate in the
	//	next group?  If so, settling the groups separately might not give Weeks' answer.
	//	(Checking every such pair, kept or not, earlier or later, is more than needed,
	//	but it's simple, and it's rare enough not to matter.)

	unsigned int	k;
	const Candidate	*theCandidate;
	Matrix			theMatrix;
	double			theScale,
					theSortKeyEpsilon,
					theMatrixEpsilon,
					theWidth;
	int32_t			theLowLevel,
					theHighLevel,
					theLevel;
	int64_t			theLowBucket,
					theHighBucket,
					theBucket;
	uint32_t		theOtherGroup;

	for (k = aBatch->itsGroupStarts[aGroup]; k < aBatch->itsGroupStarts[aGroup + 1]; k++)
	{
		theCandidate = &aBatch->itsCandidates[aBatch->itsGroupOrder[k]];
		if ( ! theCandidate->itsFragileFlag )
			continue;

		CandidateMatrix(aBatch, theCandidate, &theMatrix);
		theScale			= CandidateScale(aBatch->itsSearch, &theMatrix, theCandidate->itsTranslationDistance);
		theSortKeyEpsilon	= SORT_KEY_EPSILON * theScale;
		theMatrixEpsilon	= TILING_EPSILON * theScale;

		theLowLevel		= theCandidate->itsLevel;
		theHighLevel	= theCandidate->itsLevel;
		if (aBatch->itsTiling->itsScaledFlag)
		{
			if (TileBucketLevel(aBatch->itsTiling, theScale * (1.0 - TILE_SCALE_SLACK)) < theCandidate->itsLevel)
				theLowLevel = theCandidate->itsLevel - 1;
			if (TileBucketLevel(aBatch->itsTiling, theScale * (1.0 + TILE_SCALE_SLACK)) > theCandidate->itsLevel)
				theHighLevel = theCandidate->itsLevel + 1;
		}

		for (theLevel = theLowLevel; theLevel <= theHighLevel; theLevel++)
		{
			theWidth		= ldexp(TILE_BUCKET_WIDTH, theLevel);
			theLowBucket	= (int64_t) floor((theCandidate->itsSortKey - 2.0 * theSortKeyEpsilon) / theWidth);
			theHighBucket	= (int64_t) floor((theCandidate->itsSortKey + 2.0 * theSortKeyEpsilon) / theWidth);
			for (theBucket = theLowBucket; theBucket <= theHighBucket; theBucket++)
			{
				theOtherGroup = TileGroup(aBatch, theBucket, theLevel);
				if (theOtherGroup == aGroup)
					continue;
				if (CandidateMatchesInGroup(aBatch,
						aBatch->itsGroupSlots + aBatch->itsGroupSlotStarts[theOtherGroup],
						aBatch->itsGroupSlotStarts[theOtherGroup + 1] - aBatch->itsGroupSlotStarts[theOtherGroup],
						theBucket, theLevel, theCandidate, &theMatrix, theSortKeyEpsilon, theMatrixEpsilon, false))
				{
					atomic_store(&aBatch->itsRedoFlag, true);
					return;
				}
			}
		}
	}
}

static void BatchCountAccepted(		//	pass 3, for one chunk
	TileBatch		*aBatch,
	unsigned int	aChunk)
{
	const Candidate	*theKept	= aBatch->itsCandidates + aChunk * aBatch->itsChunkCapacity;
	unsigned int	theCount	= 0,
					j;

	for (j = 0; j < aBatch->itsChunkCounts[aChunk]; j++)
		if (theKept[j].itsAcceptedFlag)
			theCount++;
	aBatch->itsAcceptedCounts[aChunk] = theCount;
}

static void InsertIntoTileTableConcurrently(
	TileSlot	*someSlots,
	uint64_t	aNumSlots,	//	a power of two
	TileSlot	aSlot)
{
	//	Several threads may insert at once.  Each claims an empty slot atomically, and only
	//	then fills in the rest of it.  Lookups wait until all the insertions are done.
	//	The slots the tiles land in depend on the timing, but a lookup looks at every slot
	//	from the bucket's first one to the next empty one, so it finds the same tiles.

	uint64_t	theMask	= aNumSlots - 1,
				j;
	uint32_t	theEmpty;

	for (j = TileBucketHash(TileBucket(aSlot.itsSortKey, aSlot.itsLevel), aSlot.itsLevel) & theMask; ; j = (j + 1) & theMask)
	{
		theEmpty = 0;
		if (__atomic_compare_exchange_n(&someSlots[j].itsTilePlusOne, &theEmpty, aSlot.itsTilePlusOne,
				false, __ATOMIC_RELAXED, __ATOMIC_RELAXED))
		{
			someSlots[j].itsSortKey	= aSlot.itsSortKey;
			someSlots[j].itsLevel	= aSlot.itsLevel;
			return;
		}
	}
}

#define TILE_REHASH_CHUNK	(1u << 16)	//	slots

static void BatchRehash(		//	when the table grows, for one piece of the old table
	TileBatch		*aBatch,
	unsigned int	aPiece)
{
	uint64_t	theStart	= (uint64_t) aPiece * TILE_REHASH_CHUNK,
				theEnd		= theStart + TILE_REHASH_CHUNK,
				i;

	if (theEnd > aBatch->itsNumOldSlots)
		theEnd = aBatch->itsNumOldSlots;
	for (i = theStart; i < theEnd; i++)
		if (aBatch->itsOldSlots[i].itsTilePlusOne != 0)
			InsertIntoTileTableConcurrently(aBatch->itsTiling->itsSlots, aBatch->itsTiling->itsNumSlots, aBatch->itsOldSlots[i]);
}

static void BatchAddTiles(		//	pass 3, for one chunk
	TileBatch		*aBatch,
	unsigned int	aChunk)
{
	const Candidate	*theKept	= aBatch->itsCandidates + aChunk * aBatch->itsChunkCapacity;
	unsigned int	theIndex	= aBatch->itsAcceptedCounts[aChunk],	//	by now, the chunk's first new tile
					j;
	Tile			*theTile;
	TileSlot		theSlot;

	for (j = 0; j < aBatch->itsChunkCounts[aChunk]; j++)
	{
		if ( ! theKept[j].itsAcceptedFlag )
			continue;

		theTile = TileAt(aBatch->itsTiling, theIndex);
		CandidateMatrix(aBatch, &theKept[j], &theTile->itsMatrix);
		theTile->itsSortKey				= theKept[j].itsSortKey;
		theTile->itsTranslationDistance	= theKept[j].itsTranslationDistance;

		theSlot.itsSortKey		= theKept[j].itsSortKey;
		theSlot.itsTilePlusOne	= theIndex + 1;
		theSlot.itsLevel		= theKept[j].itsLevel;
		InsertIntoTileTableConcurrently(aBatch->itsTiling->itsSlots, aBatch->itsTiling->itsNumSlots, theSlot);

		theIndex++;
	}
}

static ErrorText MakeRoomForTiles(
	TilingInProgress	*aTiling,
	unsigned int		aNumTiles)		//	the tiling's size, once the new tiles are in
{
	//	Enough blocks for aNumTiles tiles.

	unsigned int	theNumBlocks,
					theMaxNumBlocks,
					i;
	Tile			**theBlocks;

	theNumBlocks = (unsigned int) (((uint64_t) aNumTiles + TILE_BLOCK_SIZE - 1) >> TILE_BLOCK_BITS);
	if (theNumBlocks > aTiling->itsMaxNumBlocks)
	{
		theMaxNumBlocks = (aTiling->itsMaxNumBlocks > 0 ? aTiling->itsMaxNumBlocks : 16);
		while (theMaxNumBlocks < theNumBlocks)
			theMaxNumBlocks *= 2;
		theBlocks = (Tile **) GET_MEMORY(theMaxNumBlocks * sizeof(Tile *));
		if (theBlocks == NULL)
			return u"Out of memory in MakeRoomForTiles().";
		for (i = 0; i < aTiling->itsNumBlocks; i++)
			theBlocks[i] = aTiling->itsBlocks[i];
		FREE_MEMORY_SAFELY(aTiling->itsBlocks);
		aTiling->itsBlocks			= theBlocks;
		aTiling->itsMaxNumBlocks	= theMaxNumBlocks;
	}
	while (aTiling->itsNumBlocks < theNumBlocks)
	{
		aTiling->itsBlocks[aTiling->itsNumBlocks] = (Tile *) GetBigMemory(TILE_BLOCK_SIZE * sizeof(Tile));
		if (aTiling->itsBlocks[aTiling->itsNumBlocks] == NULL)
			return u"Out of memory in MakeRoomForTiles().";
		aTiling->itsNumBlocks++;
	}

	return NULL;
}

static ErrorText SearchBatchInParallel(
	TilingInProgress	*aTiling,
	const TileSearch	*aSearch,
	unsigned int		aBatchStart,
	unsigned int		aBatchEnd,
	unsigned int		aNumProcessedBefore)
{
	ErrorText		theErrorMessage	= NULL;
	TileBatch		theBatch;
	unsigned int	theTotal,
					theCount,
					theNumAccepted,
					c,
					g;
	uint64_t		theNumSlots,
					theOffset;
	TileSlot		*theOneTable;

	memset(&theBatch, 0, sizeof(theBatch));
	theBatch.itsTiling			= aTiling;
	theBatch.itsSearch			= aSearch;
	theBatch.itsBatchStart		= aBatchStart;
	theBatch.itsBatchEnd		= aBatchEnd;
	theBatch.itsNumGenerators	= aSearch->itsGenerators->itsNumMatrices;
	theBatch.itsNumChunks		= (aBatchEnd - aBatchStart + TILE_CHUNK_SIZE - 1) / TILE_CHUNK_SIZE;
	theBatch.itsNumGroups		= TILE_GROUPS_PER_THREAD * TilingThreadCount();
	theBatch.itsChunkCapacity	= (size_t) TILE_CHUNK_SIZE * theBatch.itsNumGenerators;
	atomic_init(&theBatch.itsCancelFlag, false);
	atomic_init(&theBatch.itsRedoFlag, false);
	atomic_init(&theBatch.itsNumTilesDone, 0);

	//	Room for every candidate a chunk could make.  Only the pages used take up memory.
	theBatch.itsCandidatesSize	= theBatch.itsNumChunks * theBatch.itsChunkCapacity * sizeof(Candidate);
	theBatch.itsCandidates		= (Candidate *) GetBigMemory(theBatch.itsCandidatesSize);
	theBatch.itsChunkCounts		= (unsigned int *) GET_MEMORY(theBatch.itsNumChunks * sizeof(unsigned int));
	theBatch.itsAcceptedCounts	= (unsigned int *) GET_MEMORY(theBatch.itsNumChunks * sizeof(unsigned int));
	theBatch.itsGroupCounts		= (unsigned int *) GetBigMemory((size_t) theBatch.itsNumChunks * theBatch.itsNumGroups * sizeof(unsigned int));
	theBatch.itsGroupStarts		= (unsigned int *) GET_MEMORY((theBatch.itsNumGroups + 1) * sizeof(unsigned int));
	theBatch.itsGroupSlotStarts	= (uint64_t *) GET_MEMORY((theBatch.itsNumGroups + 1) * sizeof(uint64_t));
	if (theBatch.itsCandidates == NULL || theBatch.itsChunkCounts == NULL || theBatch.itsAcceptedCounts == NULL
	 || theBatch.itsGroupCounts == NULL || theBatch.itsGroupStarts == NULL || theBatch.itsGroupSlotStarts == NULL)
	{
		theErrorMessage = u"Out of memory in SearchBatchInParallel().";
		goto CleanUpSearchBatchInParallel;
	}

	//	Pass 1:  the candidates not found before.
	if ( ! RunInParallel(&theBatch, BatchFindCandidates, theBatch.itsNumChunks, aNumProcessedBefore) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpSearchBatchInParallel;
	}

	//	Pass 2:  where each group's candidates go in itsGroupOrder, keeping Weeks' order.
	theTotal = 0;
	for (g = 0; g < theBatch.itsNumGroups; g++)
	{
		theBatch.itsGroupStarts[g] = theTotal;
		for (c = 0; c < theBatch.itsNumChunks; c++)
		{
			theCount = theBatch.itsGroupCounts[(size_t) c * theBatch.itsNumGroups + g];
			theBatch.itsGroupCounts[(size_t) c * theBatch.itsNumGroups + g] = theTotal;
			theTotal += theCount;
		}
	}
	theBatch.itsGroupStarts[theBatch.itsNumGroups] = theTotal;

	theBatch.itsGroupOrderSize	= (size_t) theTotal * sizeof(unsigned int);
	theBatch.itsGroupOrder		= (unsigned int *) GetBigMemory(theBatch.itsGroupOrderSize);
	theOffset = 0;
	for (g = 0; g < theBatch.itsNumGroups; g++)
	{
		theBatch.itsGroupSlotStarts[g] = theOffset;
		theNumSlots = 16;
		while (theNumSlots < 2 * (uint64_t) (theBatch.itsGroupStarts[g + 1] - theBatch.itsGroupStarts[g]))
			theNumSlots *= 2;
		theOffset += theNumSlots;
	}
	theBatch.itsGroupSlotStarts[theBatch.itsNumGroups] = theOffset;
	theBatch.itsNumGroupSlots	= theOffset;
	theBatch.itsGroupSlots		= (TileSlot *) GetBigMemory(theOffset * sizeof(TileSlot));
	if (theBatch.itsGroupOrder == NULL || theBatch.itsGroupSlots == NULL)
	{
		theErrorMessage = u"Out of memory in SearchBatchInParallel().";
		goto CleanUpSearchBatchInParallel;
	}

	if ( ! RunInParallel(&theBatch, BatchSortIntoGroups, theBatch.itsNumChunks, aNumProcessedBefore)
	 || ! RunInParallel(&theBatch, BatchSettleGroup, theBatch.itsNumGroups, aNumProcessedBefore)
	 || ! RunInParallel(&theBatch, BatchCheckGroupEdges, theBatch.itsNumGroups, aNumProcessedBefore) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpSearchBatchInParallel;
	}

#ifdef TILING_TEST_HOOKS
	atomic_fetch_add(&gTilingNumBatches, 1);
	if (atomic_load(&theBatch.itsRedoFlag))
		atomic_fetch_add(&gTilingNumRedos, 1);
	if (atomic_load(&gTilingRedoDuplicatesOnOneCore))
		atomic_store(&theBatch.itsRedoFlag, true);
#endif
	if (atomic_load(&theBatch.itsRedoFlag))
	{
		//	Settle all the candidates on this core, in Weeks' order.
		//	The candidates in itsCandidates are already in Weeks' order, chunk by chunk,
		//	so itsGroupOrder can list them that way.
		theTotal = 0;
		for (c = 0; c < theBatch.itsNumChunks; c++)
			for (g = 0; g < theBatch.itsChunkCounts[c]; g++)
				theBatch.itsGroupOrder[theTotal++] = (unsigned int) (c * theBatch.itsChunkCapacity + g);
		theNumSlots = 16;
		while (theNumSlots < 2 * (uint64_t) theTotal)
			theNumSlots *= 2;
		theOneTable = (TileSlot *) GetBigMemory(theNumSlots * sizeof(TileSlot));
		if (theOneTable == NULL)
		{
			theErrorMessage = u"Out of memory in SearchBatchInParallel().";
			goto CleanUpSearchBatchInParallel;
		}
		SettleCandidates(&theBatch, theBatch.itsGroupOrder, theTotal, theOneTable, theNumSlots, -1);
		FreeBigMemory(theOneTable, theNumSlots * sizeof(TileSlot));
	}

	//	Pass 3:  add the candidates kept, in Weeks' order.
	if ( ! RunInParallel(&theBatch, BatchCountAccepted, theBatch.itsNumChunks, aNumProcessedBefore) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpSearchBatchInParallel;
	}
	theNumAccepted = 0;
	for (c = 0; c < theBatch.itsNumChunks; c++)
	{
		theCount = theBatch.itsAcceptedCounts[c];
		theBatch.itsAcceptedCounts[c] = aTiling->itsNumTiles + theNumAccepted;
		theNumAccepted += theCount;
	}

	if (aSearch->itsRegionFlag && (uint64_t) aTiling->itsNumTiles + theNumAccepted > aSearch->itsMaxNumTiles)
	{
		theErrorMessage = aSearch->itsTooManyTilesMessage;
		goto CleanUpSearchBatchInParallel;
	}
	if ((uint64_t) aTiling->itsNumTiles + theNumAccepted >= TILE_MAX_NUM_TILES)
	{
		theErrorMessage = u"Too many tiles in SearchBatchInParallel().";
		goto CleanUpSearchBatchInParallel;
	}

	theErrorMessage = MakeRoomForTiles(aTiling, aTiling->itsNumTiles + theNumAccepted);
	if (theErrorMessage != NULL)
		goto CleanUpSearchBatchInParallel;

	//	Keep the hash table at most half full.
	if (2 * ((uint64_t) aTiling->itsNumTiles + theNumAccepted) > aTiling->itsNumSlots)
	{
		theNumSlots = (aTiling->itsNumSlots > 0 ? aTiling->itsNumSlots : 4096);
		while (theNumSlots < 2 * ((uint64_t) aTiling->itsNumTiles + theNumAccepted))
			theNumSlots *= 2;
		theBatch.itsOldSlots	= aTiling->itsSlots;
		theBatch.itsNumOldSlots	= aTiling->itsNumSlots;
		aTiling->itsSlots		= (TileSlot *) GetBigMemory(theNumSlots * sizeof(TileSlot));
		if (aTiling->itsSlots == NULL)
		{
			aTiling->itsSlots		= theBatch.itsOldSlots;
			theBatch.itsOldSlots	= NULL;
			theErrorMessage = u"Out of memory for the tiles' hash table in SearchBatchInParallel().";
			goto CleanUpSearchBatchInParallel;
		}
		aTiling->itsNumSlots = theNumSlots;
		if ( ! RunInParallel(&theBatch, BatchRehash,
				(unsigned int) ((theBatch.itsNumOldSlots + TILE_REHASH_CHUNK - 1) / TILE_REHASH_CHUNK), aNumProcessedBefore) )
		{
			//	The tiling is abandoned when the build is cancelled, so its half-filled table doesn't matter.
			theErrorMessage = BUILD_CANCELLED;
			goto CleanUpSearchBatchInParallel;
		}
		FreeBigMemory(theBatch.itsOldSlots, theBatch.itsNumOldSlots * sizeof(TileSlot));
		theBatch.itsOldSlots = NULL;
	}

	if ( ! RunInParallel(&theBatch, BatchAddTiles, theBatch.itsNumChunks, aNumProcessedBefore) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpSearchBatchInParallel;
	}
	aTiling->itsNumTiles += theNumAccepted;

CleanUpSearchBatchInParallel:

	FreeBigMemory(theBatch.itsCandidates, theBatch.itsCandidatesSize);
	FREE_MEMORY_SAFELY(theBatch.itsChunkCounts);
	FREE_MEMORY_SAFELY(theBatch.itsAcceptedCounts);
	FreeBigMemory(theBatch.itsGroupCounts, (size_t) theBatch.itsNumChunks * theBatch.itsNumGroups * sizeof(unsigned int));
	FREE_MEMORY_SAFELY(theBatch.itsGroupStarts);
	FREE_MEMORY_SAFELY(theBatch.itsGroupSlotStarts);
	FreeBigMemory(theBatch.itsGroupOrder, theBatch.itsGroupOrderSize);
	FreeBigMemory(theBatch.itsGroupSlots, theBatch.itsNumGroupSlots * sizeof(TileSlot));
	FreeBigMemory(theBatch.itsOldSlots, theBatch.itsNumOldSlots * sizeof(TileSlot));

	return theErrorMessage;
}

#endif	//	TILING_IN_PARALLEL

static ErrorText SearchTiles(
	TilingInProgress	*aTiling,
	const TileSearch	*aSearch)
{
	//	The search, from the tiles already found (the identity, to start).

	ErrorText		theErrorMessage;
	unsigned int	theNextTile		= 0,
					theBatchEnd,
					theNumProcessed	= 0;

	while (theNextTile < aTiling->itsNumTiles)
	{
		theBatchEnd = aTiling->itsNumTiles;
		if (theBatchEnd - theNextTile > TILE_BATCH_SIZE)
			theBatchEnd = theNextTile + TILE_BATCH_SIZE;

#if TILING_IN_PARALLEL
		if (TilingThreadCount() > 1
		 && (uint64_t) (theBatchEnd - theNextTile) * aSearch->itsGenerators->itsNumMatrices >= PARALLEL_MIN_CANDIDATES)
		{
			theErrorMessage = SearchBatchInParallel(aTiling, aSearch, theNextTile, theBatchEnd, theNumProcessed);
			if (theErrorMessage != NULL)
				return theErrorMessage;
			theNumProcessed	+= theBatchEnd - theNextTile;
			theNextTile		= theBatchEnd;
			if ( ! ReportProgress(ProgressPhaseTiles, theNumProcessed, 0.0) )
				return BUILD_CANCELLED;
			continue;
		}
#endif

		for ( ; theNextTile < theBatchEnd; theNextTile++)
		{
			//	Added November 2026 (version 4):  report progress, and stop if asked to.
			if ((++theNumProcessed & 0x3FF) == 0
			 && ! ReportProgress(ProgressPhaseTiles, theNumProcessed, 0.0))
				return BUILD_CANCELLED;

			theErrorMessage = SearchFromTile(aTiling, aSearch, theNextTile);
			if (theErrorMessage != NULL)
				return theErrorMessage;
		}
	}

	return NULL;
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


//	Version 6.1:  sorting the tiles.
//
//	Weeks' search kept the tiles on a binary tree, putting each new tile below the others,
//	to the left of a tile whose sort key exceeds its own and otherwise to the right, and
//	CopyPointersToArray() then listed them in pre-order:  each tile, then the tiles to its
//	left, then those to its right.  The first tile found is the root, the tiles to its left
//	are those whose keys are less than the root's, in the order found, and the tiles to its
//	right are the rest, in the order found.  So separating the tiles that way, keeping their
//	order, and doing the same within each part, lists them exactly as CopyPointersToArray()
//	did.  The parts are separate, so the cores can share the work.
//
//	qsort() then sorts them by distance, as before.  qsort() isn't stable, and tiles at equal
//	distances are common (in flat spaces especially), so the tiling comes out in Weeks' order
//	only if qsort() gets the tiles in Weeks' order.  It sorts (distance, tile) pairs rather
//	than pointers to the tiles; it compares only the distances, so it puts the pairs in the
//	same order as it put the pointers, and it doesn't have to look up the tiles.
//
//	The pairs live in the hash table's memory, which holds at least two pairs for each tile
//	and isn't needed once the search is done.

#define PREORDER_TASK_MIN	(1u << 15)	//	tiles; smaller parts stay with the core that has them
#define TILE_COPY_CHUNK		(1u << 14)	//	tiles

typedef struct
{
	const TilingInProgress	*itsTiling;
	KeyedTile				*itsTiles,
							*itsScratch;
	_Atomic bool			itsOutOfMemoryFlag;
#if TILING_IN_PARALLEL
	dispatch_group_t		itsGroup;			//	NULL on one core
	dispatch_queue_t		itsQueue;
	dispatch_semaphore_t	itsFreeThreads;		//	how many more tasks may run at once
#endif
} PreorderJob;

typedef struct
{
	unsigned int	itsStart,
					itsEnd;
} TileRange;

static void PreorderRange(PreorderJob *aJob, unsigned int aStart, unsigned int anEnd);

#if TILING_IN_PARALLEL

typedef struct
{
	PreorderJob		*itsJob;
	unsigned int	itsStart,
					itsEnd;
} PreorderTask;

static void PreorderTaskFunction(void *aTask)
{
	PreorderTask	*theTask	= (PreorderTask *) aTask;
	PreorderJob		*theJob		= theTask->itsJob;

	PreorderRange(theJob, theTask->itsStart, theTask->itsEnd);
	free(theTask);
	dispatch_semaphore_signal(theJob->itsFreeThreads);
}

#endif

static void PreorderRange(
	PreorderJob		*aJob,
	unsigned int	aStart,
	unsigned int	anEnd)
{
	//	Puts the tiles of [aStart, anEnd), which are those of one subtree in the order found,
	//	into the subtree's pre-order, which is where Weeks' CopyPointersToArray() listed them.

	TileRange		theLocalRanges[256],
					*theRanges		= theLocalRanges,
					*theMoreRanges;
	unsigned int	theNumRanges	= 0,
					theMaxNumRanges	= 256,
					theStart,
					theEnd,
					theNumLeft,
					theNumRight,
					i;
	KeyedTile		*theTiles		= aJob->itsTiles,
					*theScratch		= aJob->itsScratch,
					thePivot;
#if TILING_IN_PARALLEL
	PreorderTask	*theTask;
#endif

	theRanges[theNumRanges++] = (TileRange) {aStart, anEnd};
	while (theNumRanges > 0)
	{
		theNumRanges--;
		theStart	= theRanges[theNumRanges].itsStart;
		theEnd		= theRanges[theNumRanges].itsEnd;

		while (theStart < theEnd)
		{
			//	The range's first tile is the root of its subtree.
			//	Separate the rest, keeping their order.
			thePivot	= theTiles[theStart];
			theNumLeft	= 0;
			theNumRight	= 0;
			for (i = theStart + 1; i < theEnd; i++)
			{
				if (theTiles[i].itsSortKey < thePivot.itsSortKey)
					theTiles[theStart + 1 + theNumLeft++] = theTiles[i];
				else
					theScratch[theStart + 1 + theNumRight++] = theTiles[i];
			}
			memcpy(&theTiles[theStart + 1 + theNumLeft], &theScratch[theStart + 1], theNumRight * sizeof(KeyedTile));

			//	The right part, now or later, here or on another core.
			if (theNumRight > 0)
			{
#if TILING_IN_PARALLEL
				if (aJob->itsGroup != NULL
				 && theNumRight >= PREORDER_TASK_MIN
				 && dispatch_semaphore_wait(aJob->itsFreeThreads, DISPATCH_TIME_NOW) == 0)
				{
					theTask = (PreorderTask *) malloc(sizeof(PreorderTask));
					if (theTask != NULL)
					{
						theTask->itsJob		= aJob;
						theTask->itsStart	= theStart + 1 + theNumLeft;
						theTask->itsEnd		= theEnd;
						dispatch_group_async_f(aJob->itsGroup, aJob->itsQueue, theTask, PreorderTaskFunction);
						goto RightPartTaken;
					}
					dispatch_semaphore_signal(aJob->itsFreeThreads);
				}
#endif
				if (theNumRanges == theMaxNumRanges)
				{
					theMoreRanges = (TileRange *) malloc(2 * theMaxNumRanges * sizeof(TileRange));
					if (theMoreRanges == NULL)
					{
						atomic_store(&aJob->itsOutOfMemoryFlag, true);
						goto CleanUpPreorderRange;
					}
					memcpy(theMoreRanges, theRanges, theNumRanges * sizeof(TileRange));
					if (theRanges != theLocalRanges)
						free(theRanges);
					theRanges		= theMoreRanges;
					theMaxNumRanges	*= 2;
				}
				theRanges[theNumRanges++] = (TileRange) {theStart + 1 + theNumLeft, theEnd};
			}
#if TILING_IN_PARALLEL
RightPartTaken:
#endif

			//	Then the left part.
			theEnd		= theStart + 1 + theNumLeft;
			theStart	= theStart + 1;
		}
	}

CleanUpPreorderRange:

	if (theRanges != theLocalRanges)
		free(theRanges);
}

typedef struct
{
	const TilingInProgress	*itsTiling;
	KeyedTile				*itsTiles;
	const KeyedTile			*itsSortedTiles;
	unsigned int			itsFirst,
							itsNumTiles;
	MatrixList				*itsList;
} TileCopyJob;

static void ParallelFor(
	void			*aContext,
	void			(*aTask)(void *aContext, unsigned int aTask),
	unsigned int	aNumTasks);

static void CopyKeysTask(void *aJob, unsigned int aTask)
{
	TileCopyJob		*theJob		= (TileCopyJob *) aJob;
	unsigned int	theStart	= aTask * TILE_COPY_CHUNK,
					theEnd		= theStart + TILE_COPY_CHUNK,
					i;

	if (theEnd > theJob->itsNumTiles)
		theEnd = theJob->itsNumTiles;
	for (i = theStart; i < theEnd; i++)
	{
		theJob->itsTiles[i].itsSortKey	= TileAt(theJob->itsTiling, i)->itsSortKey;
		theJob->itsTiles[i].itsTile		= i;
	}
}

static void CopyDistancesTask(void *aJob, unsigned int aTask)
{
	TileCopyJob		*theJob		= (TileCopyJob *) aJob;
	unsigned int	theStart	= aTask * TILE_COPY_CHUNK,
					theEnd		= theStart + TILE_COPY_CHUNK,
					i;

	if (theEnd > theJob->itsNumTiles)
		theEnd = theJob->itsNumTiles;
	for (i = theStart; i < theEnd; i++)
		theJob->itsTiles[i].itsSortKey = TileAt(theJob->itsTiling, theJob->itsTiles[i].itsTile)->itsTranslationDistance;
}

static void CopyMatricesTask(void *aJob, unsigned int aTask)
{
	TileCopyJob		*theJob		= (TileCopyJob *) aJob;
	unsigned int	theStart	= aTask * TILE_COPY_CHUNK,
					theEnd		= theStart + TILE_COPY_CHUNK,
					i;

	if (theEnd > theJob->itsList->itsNumMatrices)
		theEnd = theJob->itsList->itsNumMatrices;
	for (i = theStart; i < theEnd; i++)
		theJob->itsList->itsMatrices[i] = TileAt(theJob->itsTiling, theJob->itsSortedTiles[theJob->itsFirst + i].itsTile)->itsMatrix;
}

static ErrorText PreorderOfSearchTree(
	TilingInProgress	*aTiling,
	KeyedTile			**someTiles)	//	output, in the hash table's memory
{
	PreorderJob		theJob;
	TileCopyJob		theCopyJob;
	unsigned int	theNumTiles	= aTiling->itsNumTiles;
#if TILING_IN_PARALLEL
	unsigned int	theNumThreads;
#endif

	*someTiles = NULL;
	if (theNumTiles == 0)
		return NULL;

	if (aTiling->itsSlots == NULL
	 || aTiling->itsNumSlots * sizeof(TileSlot) < 2 * (uint64_t) theNumTiles * sizeof(KeyedTile))
		return u"Grave error:  no room to sort the Tiles in PreorderOfSearchTree().";

	theJob.itsTiling	= aTiling;
	theJob.itsTiles		= (KeyedTile *) aTiling->itsSlots;
	theJob.itsScratch	= theJob.itsTiles + theNumTiles;
	atomic_init(&theJob.itsOutOfMemoryFlag, false);

	//	The tiles in the order found, with their sort keys.
	theCopyJob.itsTiling		= aTiling;
	theCopyJob.itsTiles			= theJob.itsTiles;
	theCopyJob.itsSortedTiles	= NULL;
	theCopyJob.itsFirst			= 0;
	theCopyJob.itsNumTiles		= theNumTiles;
	theCopyJob.itsList			= NULL;
	ParallelFor(&theCopyJob, CopyKeysTask, (theNumTiles + TILE_COPY_CHUNK - 1) / TILE_COPY_CHUNK);

#if TILING_IN_PARALLEL
	theNumThreads = TilingThreadCount();
	if (theNumThreads > 1)
	{
		theJob.itsGroup			= dispatch_group_create();
		theJob.itsQueue			= dispatch_get_global_queue(qos_class_self(), 0);
		theJob.itsFreeThreads	= dispatch_semaphore_create(theNumThreads - 1);
	}
	else
	{
		theJob.itsGroup			= NULL;
		theJob.itsQueue			= NULL;
		theJob.itsFreeThreads	= NULL;
	}
#endif

	PreorderRange(&theJob, 0, theNumTiles);

#if TILING_IN_PARALLEL
	if (theJob.itsGroup != NULL)
	{
		dispatch_group_wait(theJob.itsGroup, DISPATCH_TIME_FOREVER);
		dispatch_release(theJob.itsGroup);
		dispatch_release(theJob.itsFreeThreads);
	}
#endif

	if (atomic_load(&theJob.itsOutOfMemoryFlag))
		return u"Out of memory in PreorderOfSearchTree().";

	//	Give back the memory beyond the pairs, which the sort and the copy don't need.
	TrimTileTable(aTiling, theNumTiles * sizeof(KeyedTile));

	*someTiles = theJob.itsTiles;
	return NULL;
}

//	Version 6.1:  the sort on all the cores.
//
//	TilingQsort() is the standard library's qsort(), as Apple's Libc implements it
//	(stdlib/FreeBSD/qsort.c and heapsort.c, from 4.4BSD:  Bentley and McIlroy's quicksort,
//	with insertion sort for short runs and heapsort past a depth limit), written out for
//	KeyedTiles.  The quicksort's two parts are independent, so another core may sort one
//	part while this core sorts the other, and the result is the same as on one core.
//	Since qsort() isn't stable, only a sort that makes exactly the same moves gives
//	exactly the same order to tiles at equal distances.  The tests check TilingQsort()
//	against qsort() itself.
//
//	The code below follows Libc's qsort.c and heapsort.c, which carry this notice:
//
//	Copyright (c) 1991, 1992, 1993
//		The Regents of the University of California.  All rights reserved.
//
//	Redistribution and use in source and binary forms, with or without
//	modification, are permitted provided that the following conditions
//	are met:
//	1. Redistributions of source code must retain the above copyright
//	   notice, this list of conditions and the following disclaimer.
//	2. Redistributions in binary form must reproduce the above copyright
//	   notice, this list of conditions and the following disclaimer in the
//	   documentation and/or other materials provided with the distribution.
//	3. Neither the name of the University nor the names of its contributors
//	   may be used to endorse or promote products derived from this software
//	   without specific prior written permission.
//
//	THIS SOFTWARE IS PROVIDED BY THE REGENTS AND CONTRIBUTORS ``AS IS'' AND
//	ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
//	IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
//	ARE DISCLAIMED.  IN NO EVENT SHALL THE REGENTS OR CONTRIBUTORS BE LIABLE
//	FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
//	DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS
//	OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION)
//	HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
//	LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY
//	OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
//	SUCH DAMAGE.

#define SORT_TASK_MIN	(1u << 14)	//	parts smaller than this stay with the core that has them

typedef struct
{
#if TILING_IN_PARALLEL
	dispatch_group_t		itsGroup;			//	NULL on one core
	dispatch_queue_t		itsQueue;
	dispatch_semaphore_t	itsFreeThreads;		//	how many more tasks may run at once
#else
	int						itsUnused;
#endif
} SortJob;

static inline int CompareKeyedTiles(const KeyedTile *a, const KeyedTile *b)
{
	return CompareTranslationDistances(a, b);
}

static inline void SwapKeyedTiles(KeyedTile *a, KeyedTile *b)
{
	KeyedTile	t;

	t	= *a;
	*a	= *b;
	*b	= t;
}

static inline void SwapKeyedTileRuns(KeyedTile *a, KeyedTile *b, size_t n)
{
	size_t	i;

	for (i = 0; i < n; i++)
		SwapKeyedTiles(&a[i], &b[i]);
}

static inline KeyedTile *MedianOf3(KeyedTile *a, KeyedTile *b, KeyedTile *c)
{
	return CompareKeyedTiles(a, b) < 0 ?
		   (CompareKeyedTiles(b, c) < 0 ? b : (CompareKeyedTiles(a, c) < 0 ? c : a ))
		  :(CompareKeyedTiles(b, c) > 0 ? b : (CompareKeyedTiles(a, c) < 0 ? a : c ));
}

static bool InsertionSortKeyedTiles(KeyedTile *a, size_t n, int aSwapLimit)
{
	int			theSwapCount	= 0;
	KeyedTile	*pm,
				*pl;

	for (pm = a + 1; pm < a + n; pm++)
	{
		for (pl = pm; pl > a && CompareKeyedTiles(pl - 1, pl) > 0; pl--)
		{
			SwapKeyedTiles(pl, pl - 1);
			if (aSwapLimit && ++theSwapCount > aSwapLimit)
				return false;
		}
	}
	return true;
}

static void HeapsortKeyedTiles(KeyedTile *a, size_t nmemb)
{
	KeyedTile	*base,
				*child,
				*par,
				k;
	size_t		i,
				j,
				l;

	if (nmemb <= 1)
		return;

	//	Items are numbered from 1 to nmemb.
	base = a - 1;

	for (l = nmemb / 2 + 1; --l; )
	{
		for (i = l; (j = i * 2) <= nmemb; i = j)
		{
			child = base + j;
			if (j < nmemb && CompareKeyedTiles(child, child + 1) < 0)
			{
				child++;
				j++;
			}
			par = base + i;
			if (CompareKeyedTiles(child, par) <= 0)
				break;
			SwapKeyedTiles(par, child);
		}
	}

	while (nmemb > 1)
	{
		k				= base[nmemb];
		base[nmemb]		= base[1];
		--nmemb;
		for (i = 1; (j = i * 2) <= nmemb; i = j)
		{
			child = base + j;
			if (j < nmemb && CompareKeyedTiles(child, child + 1) < 0)
			{
				child++;
				j++;
			}
			par		= base + i;
			*par	= *child;
		}
		for ( ; ; )
		{
			j		= i;
			i		= j / 2;
			child	= base + j;
			par		= base + i;
			if (j == 1 || CompareKeyedTiles(&k, par) < 0)
			{
				*child = k;
				break;
			}
			*child = *par;
		}
	}
}

static void QuicksortKeyedTiles(SortJob *aJob, KeyedTile *a, size_t n, int aDepthLimit);

#if TILING_IN_PARALLEL

typedef struct
{
	SortJob		*itsJob;
	KeyedTile	*itsTiles;
	size_t		itsNumTiles;
	int			itsDepthLimit;
} SortTask;

static void SortTaskFunction(void *aTask)
{
	SortTask	*theTask	= (SortTask *) aTask;
	SortJob		*theJob		= theTask->itsJob;

	QuicksortKeyedTiles(theJob, theTask->itsTiles, theTask->itsNumTiles, theTask->itsDepthLimit);
	free(theTask);
	dispatch_semaphore_signal(theJob->itsFreeThreads);
}

#endif

static void SortPart(SortJob *aJob, KeyedTile *a, size_t n, int aDepthLimit)
{
	//	The recursive call of qsort.c, here or on another core.
#if TILING_IN_PARALLEL
	SortTask	*theTask;

	if (aJob->itsGroup != NULL
	 && n >= SORT_TASK_MIN
	 && dispatch_semaphore_wait(aJob->itsFreeThreads, DISPATCH_TIME_NOW) == 0)
	{
		theTask = (SortTask *) malloc(sizeof(SortTask));
		if (theTask != NULL)
		{
			theTask->itsJob			= aJob;
			theTask->itsTiles		= a;
			theTask->itsNumTiles	= n;
			theTask->itsDepthLimit	= aDepthLimit;
			dispatch_group_async_f(aJob->itsGroup, aJob->itsQueue, theTask, SortTaskFunction);
			return;
		}
		dispatch_semaphore_signal(aJob->itsFreeThreads);
	}
#endif
	QuicksortKeyedTiles(aJob, a, n, aDepthLimit);
}

static void QuicksortKeyedTiles(SortJob *aJob, KeyedTile *a, size_t n, int aDepthLimit)
{
	KeyedTile	*pa,
				*pb,
				*pc,
				*pd,
				*pl,
				*pm,
				*pn;
	size_t		d1,
				d2,
				d;
	int			cmp_result,
				swap_cnt,
				r;

loop:
	swap_cnt = 0;

	if (aDepthLimit-- <= 0)
	{
		//	We've hit our recursion limit, switch to heapsort.
		HeapsortKeyedTiles(a, n);
		return;
	}

	if (n <= 7)
	{
		//	For sufficiently small inputs, we'll just insertion sort.
		(void) InsertionSortKeyedTiles(a, n, 0);
		return;
	}

	//	Compute the pseudomedian.  Small arrays use 3 samples, large ones use 9.
	pl = a;
	pm = a + n / 2;
	pn = a + (n - 1);
	if (n > 40)
	{
		d = n / 8;
		pl = MedianOf3(pl, pl + d, pl + 2 * d);
		pm = MedianOf3(pm - d, pm, pm + d);
		pn = MedianOf3(pn - 2 * d, pn - d, pn);
	}
	pm = MedianOf3(pl, pm, pn);

	//	Pull the median to the front.
	SwapKeyedTiles(a, pm);
	pa = pb = a + 1;
	pc = pd = a + (n - 1);

	for ( ; ; )
	{
		while (pb <= pc && (cmp_result = CompareKeyedTiles(pb, a)) <= 0)
		{
			if (cmp_result == 0)
			{
				swap_cnt = 1;
				SwapKeyedTiles(pa, pb);
				pa++;
			}
			pb++;
		}
		while (pb <= pc && (cmp_result = CompareKeyedTiles(pc, a)) >= 0)
		{
			if (cmp_result == 0)
			{
				swap_cnt = 1;
				SwapKeyedTiles(pc, pd);
				pd--;
			}
			pc--;
		}
		if (pb > pc)
			break;
		SwapKeyedTiles(pb, pc);
		swap_cnt = 1;
		pb++;
		pc--;
	}

	//	Swap the equal elements into the middle.
	pn = a + n;
	d1 = (size_t) (pa - a) < (size_t) (pb - pa) ? (size_t) (pa - a) : (size_t) (pb - pa);
	SwapKeyedTileRuns(a, pb - d1, d1);
	d1 = (size_t) (pd - pc) < (size_t) (pn - pd - 1) ? (size_t) (pd - pc) : (size_t) (pn - pd - 1);
	SwapKeyedTileRuns(pb, pn - d1, d1);

	if (swap_cnt == 0)
	{
		//	Switch to insertion sort.
		r = 1 + (int) (n / 4);
		if (InsertionSortKeyedTiles(a, n, r))
			return;
		//	Otherwise "nevermind", as qsort.c says, and go on.
	}

	d1 = (size_t) (pb - pa);
	d2 = (size_t) (pd - pc);
	if (d1 <= d2)
	{
		//	Recurse on left partition, then iterate on right partition.
		if (d1 > 1)
			SortPart(aJob, a, d1, aDepthLimit);
		if (d2 > 1)
		{
			a = pn - d2;
			n = d2;
			goto loop;
		}
	}
	else
	{
		//	Recurse on right partition, then iterate on left partition.
		if (d2 > 1)
			SortPart(aJob, pn - d2, d2, aDepthLimit);
		if (d1 > 1)
		{
			n = d1;
			goto loop;
		}
	}
}

static void TilingQsort(KeyedTile *someTiles, size_t aNumTiles)
{
	SortJob			theJob;
	int				theDepthLimit;
	size_t			m;
#if TILING_IN_PARALLEL
	unsigned int	theNumThreads;

	theNumThreads = TilingThreadCount();
	if (theNumThreads > 1 && aNumTiles >= 2 * SORT_TASK_MIN)
	{
		theJob.itsGroup			= dispatch_group_create();
		theJob.itsQueue			= dispatch_get_global_queue(qos_class_self(), 0);
		theJob.itsFreeThreads	= dispatch_semaphore_create(theNumThreads - 1);
	}
	else
	{
		theJob.itsGroup			= NULL;
		theJob.itsQueue			= NULL;
		theJob.itsFreeThreads	= NULL;
	}
#else
	theJob.itsUnused = 0;
#endif

	//	qsort.c's DEPTH(n), 2 * (flsl(n) - 1).
	theDepthLimit = -2;
	for (m = aNumTiles; m > 0; m >>= 1)
		theDepthLimit += 2;

	QuicksortKeyedTiles(&theJob, someTiles, aNumTiles, theDepthLimit);

#if TILING_IN_PARALLEL
	if (theJob.itsGroup != NULL)
	{
		dispatch_group_wait(theJob.itsGroup, DISPATCH_TIME_FOREVER);
		dispatch_release(theJob.itsGroup);
		dispatch_release(theJob.itsFreeThreads);
	}
#endif
}


static void SortTilesByDistance(
	TilingInProgress	*aTiling,
	KeyedTile			*someTiles)		//	from PreorderOfSearchTree()
{
	TileCopyJob	theCopyJob;

	theCopyJob.itsTiling		= aTiling;
	theCopyJob.itsTiles			= someTiles;
	theCopyJob.itsSortedTiles	= NULL;
	theCopyJob.itsFirst			= 0;
	theCopyJob.itsNumTiles		= aTiling->itsNumTiles;
	theCopyJob.itsList			= NULL;
	ParallelFor(&theCopyJob, CopyDistancesTask, (aTiling->itsNumTiles + TILE_COPY_CHUNK - 1) / TILE_COPY_CHUNK);

	//	Call the standard library's QuickSort implementation
	//	(version 6.1:  written out, to run on all the cores; see TilingQsort()).
	TilingQsort(someTiles, aTiling->itsNumTiles);
}

static void CopyTileMatrices(
	const TilingInProgress	*aTiling,
	const KeyedTile			*someSortedTiles,
	unsigned int			aFirst,		//	the first of the sorted tiles to copy
	MatrixList				*aList)		//	output, with room for the rest
{
	TileCopyJob	theCopyJob;

	theCopyJob.itsTiling		= aTiling;
	theCopyJob.itsTiles			= NULL;
	theCopyJob.itsSortedTiles	= someSortedTiles;
	theCopyJob.itsFirst			= aFirst;
	theCopyJob.itsNumTiles		= aTiling->itsNumTiles;
	theCopyJob.itsList			= aList;
	ParallelFor(&theCopyJob, CopyMatricesTask, (aList->itsNumMatrices + TILE_COPY_CHUNK - 1) / TILE_COPY_CHUNK);
}


static __cdecl signed int CompareTranslationDistances(
	const void	*p1,
	const void	*p2)
{
	double	theDifference;

	//	Version 6.1:  p1 and p2 point to KeyedTiles holding the translation distances.
	theDifference = ((const KeyedTile *) p1)->itsSortKey
				  - ((const KeyedTile *) p2)->itsSortKey;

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

