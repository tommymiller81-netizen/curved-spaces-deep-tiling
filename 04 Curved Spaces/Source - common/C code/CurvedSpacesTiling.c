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


typedef struct Tile
{
	//	The matrix itself
	Matrix		itsMatrix;

	//	How far does it translate the origin (0,0,0,1) ?
	double		itsTranslationDistance;

	//	Support for the binary tree used during construction
	double		itsSortKey;
	struct Tile	*itsLeftChild,
				*itsRightChild;

	//	Support for the queue used during construction
	struct Tile	*itsQueueNext;

} Tile;


//	The TilingInProgress serves to group some variable together,
//	more for conceptual clarity than any profound algorithm reason.
typedef struct
{
	//	How many tiles do we have?
	unsigned int	itsNumTiles;

	//	Keep the Tiles on a binary tree during construction.
	//	To keep the tree balanced, the sort key should not correlate
	//	with the structure of the group.  When the construction
	//	is complete, destroy the tree and set itsTree to NULL.
	Tile			*itsTree;

	//	Keep Tiles waiting to be processed on a singly-linked list,
	//	as well as on the binary tree.  When the construction
	//	is complete, destroy the list and set itsQueueFirst and
	//	itsQueueLast to NULL.
	Tile			*itsQueueFirst,
					*itsQueueLast;

} TilingInProgress;


static void					FreeTree(Tile **aTree);
static double				MakeSortKey(Matrix *aMatrix);
static void					TelescopeSortKeyAxis(Matrix *aViewMatrix, SpaceType aSpaceType, double aConeHalfAngle, double anAxis[4]);	//	added November 2026 (version 4)
static double				TelescopeSortKey(Matrix *aMatrix, const double anAxis[4]);												//	added November 2026 (version 4)
static ErrorText			AddToTiling(TilingInProgress *aTiling, Matrix *aMatrix, double aSortKey, double aTranslationDistance);
static Tile					*GetTileFromQueue(TilingInProgress *aTiling);
static double				TranslationDistance(Matrix *aMatrix);
static bool					TreeContainsMatrix(Tile *aTree, Matrix *aMatrix, double aSortKey);
static bool					TreeContainsMatrixWithin(Tile *aTree, Matrix *aMatrix, double aSortKey, double aSortKeyEpsilon, double aMatrixEpsilon);	//	added November 2026
static ErrorText			ConstructRegionHolonomyGroup(MatrixList *aFacePairings, Matrix *aViewMatrix, SpaceType aSpaceType,
								double aKeyHalfAngle, bool (*aRegionTest)(Matrix *, Matrix *, const void *), const void *aRegion,
								unsigned int aMaxNumTiles, ErrorText aTooManyTilesMessage, double aMinTranslationDistance,
								MatrixList **aHolonomyGroup);	//	added November 2026 (version 5), modified (version 6)
static bool					HornAccepts(Matrix *aCandidate, Matrix *aViewMatrix, const HornShape *aHorn);	//	added November 2026 (version 5)
static bool					TelescopeAccepts(Matrix *aCandidate, Matrix *aViewMatrix, SpaceType aSpaceType, double aBallRadius,
								double aConeDepth, double aConeHalfAngle, double aMargin, double aSinhMargin);	//	added November 2026
static void					CopyPointersToArray(Tile *aTree, Tile ***anArray);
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
	TilingInProgress	theTilingInProgress			= {0, NULL, NULL, NULL};
	Matrix				theIdentityMatrix,
						theInverse;
	Tile				*theTile;
	Matrix				theCandidate;
	double				theTranslationDistance,
						theSortKey;
	Tile				**theTileArray				= NULL,
						**theWriteLocation;
	unsigned int		i,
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
	theTilingInProgress.itsTree			= NULL;
	theTilingInProgress.itsQueueFirst	= NULL;
	theTilingInProgress.itsQueueLast	= NULL;

	//	Add the identity matrix to the tiling.
	MatrixIdentity(&theIdentityMatrix);
	theErrorMessage = AddToTiling(	&theTilingInProgress,
									&theIdentityMatrix,
									MakeSortKey(&theIdentityMatrix),
									0.0);
	if (theErrorMessage != NULL)
		goto CleanUpConstructHolonomyGroup;

	//	Process the queue.
	while ((theTile = GetTileFromQueue(&theTilingInProgress)) != NULL)
	{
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
			if (TreeContainsMatrix(theTilingInProgress.itsTree, &theCandidate, theSortKey))
				continue;

			//	Add the candidate to the tiling.
			theErrorMessage = AddToTiling(	&theTilingInProgress,
											&theCandidate,
											theSortKey,
											theTranslationDistance);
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
	theTileArray = (Tile **) GET_MEMORY(theTilingInProgress.itsNumTiles * sizeof(Tile *));
	if (theTileArray == NULL)
	{
		theErrorMessage = u"Can't get memory to sort Tiles in ConstructHolonomyGroup().";
		goto CleanUpConstructHolonomyGroup;
	}

	//		Copy the pointers from the tree structure recursively,
	//		advancing the destination pointer theTile as we go.
	//		Afterwards, make sure we wrote exactly the right number of tiles.
	theWriteLocation = theTileArray;
	CopyPointersToArray(theTilingInProgress.itsTree, &theWriteLocation);
	if (theWriteLocation != theTileArray + theTilingInProgress.itsNumTiles)
	{
		theErrorMessage = u"Grave error while copying Tile addresses in ConstructHolonomyGroup().";
		goto CleanUpConstructHolonomyGroup;
	}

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

	//	The Tiles get stored on three independent data structures:
	//	the tree, the queue and the array.  Let's free the Tiles
	//	as part of the tree, because each Tile goes onto the tree
	//	immediately upon its creation and remains there thereafter.
	//	(By contrast, Tiles get taken off the queue, and the array
	//	doesn't even exist until late in the algorithm.)
	FreeTree(&theTilingInProgress.itsTree);
	theTilingInProgress.itsQueueFirst	= NULL;
	theTilingInProgress.itsQueueLast	= NULL;
	FREE_MEMORY_SAFELY(theTileArray);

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
//	as in TreeContainsMatrix().  Distinct tiles still differ by amounts of order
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
	TilingInProgress	theTilingInProgress		= {0, NULL, NULL, NULL};
	Matrix				theIdentityMatrix;
	Tile				*theTile;
	Matrix				theCandidate;
	double				theTranslationDistance,
						theSortKey,
						theScale,
						theKeyAxis[4];	//	added November 2026 (version 4)
	Tile				**theTileArray			= NULL,
						**theWriteLocation;
	unsigned int		i,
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
									0.0);
	if (theErrorMessage != NULL)
		goto CleanUpConstructTelescopeHolonomyGroup;

	while ((theTile = GetTileFromQueue(&theTilingInProgress)) != NULL)
	{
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

			if (TreeContainsMatrixWithin(theTilingInProgress.itsTree, &theCandidate, theSortKey,
						SORT_KEY_EPSILON * theScale, TILING_EPSILON * theScale))
				continue;

			if (theTilingInProgress.itsNumTiles >= aMaxNumTiles)
			{
				theErrorMessage = aTooManyTilesMessage;
				goto CleanUpConstructTelescopeHolonomyGroup;
			}

			theErrorMessage = AddToTiling(	&theTilingInProgress,
											&theCandidate,
											theSortKey,
											theTranslationDistance);
			if (theErrorMessage != NULL)
				goto CleanUpConstructTelescopeHolonomyGroup;
		}
	}

	//	Sort the tiles by their distance from the basepoint, as ConstructHolonomyGroup() does.
	theTileArray = (Tile **) GET_MEMORY(theTilingInProgress.itsNumTiles * sizeof(Tile *));
	if (theTileArray == NULL)
	{
		theErrorMessage = u"Can't get memory to sort Tiles in ConstructTelescopeHolonomyGroup().";
		goto CleanUpConstructTelescopeHolonomyGroup;
	}
	theWriteLocation = theTileArray;
	CopyPointersToArray(theTilingInProgress.itsTree, &theWriteLocation);
	if (theWriteLocation != theTileArray + theTilingInProgress.itsNumTiles)
	{
		theErrorMessage = u"Grave error while copying Tile addresses in ConstructTelescopeHolonomyGroup().";
		goto CleanUpConstructTelescopeHolonomyGroup;
	}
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

	FreeTree(&theTilingInProgress.itsTree);
	theTilingInProgress.itsQueueFirst	= NULL;
	theTilingInProgress.itsQueueLast	= NULL;
	FREE_MEMORY_SAFELY(theTileArray);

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

static bool TreeContainsMatrixWithin(
	Tile	*aTree,
	Matrix	*aMatrix,
	double	aSortKey,
	double	aSortKeyEpsilon,
	double	aMatrixEpsilon)
{
	Tile	*theTile;

	theTile = aTree;
	while (theTile != NULL)
	{
		if (aSortKey < theTile->itsSortKey - aSortKeyEpsilon)
		{
			theTile = theTile->itsLeftChild;
		}
		else
		if (aSortKey > theTile->itsSortKey + aSortKeyEpsilon)
		{
			theTile = theTile->itsRightChild;
		}
		else
		{
			if (MatrixEquality(&theTile->itsMatrix, aMatrix, aMatrixEpsilon))
				return true;
			return TreeContainsMatrixWithin(theTile->itsLeftChild,  aMatrix, aSortKey, aSortKeyEpsilon, aMatrixEpsilon)
				|| TreeContainsMatrixWithin(theTile->itsRightChild, aMatrix, aSortKey, aSortKeyEpsilon, aMatrixEpsilon);
		}
	}

	return false;
}


static void FreeTree(Tile **aTree)
{
	if (*aTree != NULL)
	{
		FreeTree(&(*aTree)->itsLeftChild );
		FreeTree(&(*aTree)->itsRightChild);
		FREE_MEMORY_SAFELY(*aTree);
	}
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
	double				aTranslationDistance)
{
	Tile	*theNewTile,
			**theNewLocation;

	//	Allocate a Tile.
	theNewTile = (Tile *) GET_MEMORY(sizeof(Tile));
	if (theNewTile == NULL)
		return u"Out of memory in AddToTiling().";

	//	Copy the basic data.
	theNewTile->itsMatrix				= *aMatrix;
	theNewTile->itsSortKey				= aSortKey;
	theNewTile->itsTranslationDistance	= aTranslationDistance;

	//	Add theNewTile to the tree.

	theNewTile->itsLeftChild	= NULL;
	theNewTile->itsRightChild	= NULL;

	theNewLocation = &aTiling->itsTree;
	while (*theNewLocation != NULL)
	{
		if (aSortKey < (*theNewLocation)->itsSortKey)
			theNewLocation = &(*theNewLocation)->itsLeftChild;
		else
			theNewLocation = &(*theNewLocation)->itsRightChild;
	}
	*theNewLocation = theNewTile;

	//	Put theNewTile onto the end of the to-be-processed queue.
	if (aTiling->itsQueueLast != NULL)
	{
		aTiling->itsQueueLast->itsQueueNext = theNewTile;
	}
	else
	{
		aTiling->itsQueueFirst = theNewTile;
	}
	theNewTile->itsQueueNext	= NULL;
	aTiling->itsQueueLast		= theNewTile;

	//	Update the tile count.
	aTiling->itsNumTiles++;

	return NULL;
}


static Tile *GetTileFromQueue(TilingInProgress *aTiling)
{
	//	Remove the first Tile from the to-be-processed queue,
	//	but do *not* remove it from the permanent data structure.

	Tile	*theTile;

	theTile = aTiling->itsQueueFirst;

	if (theTile != NULL)
	{
		aTiling->itsQueueFirst = theTile->itsQueueNext;
		if (aTiling->itsQueueFirst == NULL)
			aTiling->itsQueueLast = NULL;
		theTile->itsQueueNext = NULL;
	}

	return theTile;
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


static bool TreeContainsMatrix(
	Tile	*aTree,
	Matrix	*aMatrix,
	double	aSortKey)
{
	Tile	*theTile;

	//	Does the given matrix already appear on the tree?
	//	This seemingly simple tree search is complicated by the fact
	//	that we know the sort key values only up to some numerical error,
	//	which may be substantial in the hyperbolic case.

	theTile = aTree;
	while (theTile != NULL)
	{
		if (aSortKey < theTile->itsSortKey - SORT_KEY_EPSILON)
		{
			theTile = theTile->itsLeftChild;
		}
		else
		if (aSortKey > theTile->itsSortKey + SORT_KEY_EPSILON)
		{
			theTile = theTile->itsRightChild;
		}
		else
		{
			//	The sort keys match to within SORT_KEY_EPSILON.

			//	If we've found the desired matrix, we're done.
			if (MatrixEquality(	&theTile->itsMatrix,
								aMatrix,
								TILING_EPSILON))
				return true;

			//	Otherwise the desired matrix could be on the left subtree,
			//	on the right subtree, or not on the tree at all.
			//	In practice the algorithm never reaches this point
			//	(at least not for the Poincaré dodecahedral space,
			//	the cubic 3-torus or a radius=6 hyperbolic tiling
			//	by mirrored dodecahedra), but it's good to have
			//	this code in place in case it's ever needed.
			//	One wouldn't want to call it often, though, because
			//	the forking could easily slow an otherwise fast search
			//	to a near halt.
			return TreeContainsMatrix(theTile->itsLeftChild,  aMatrix, aSortKey)
				|| TreeContainsMatrix(theTile->itsRightChild, aMatrix, aSortKey);
		}
	}

	return false;
}


static void CopyPointersToArray(
	Tile	*aTree,		//	read from here
	Tile	***anArray)	//	write to here
{
	if (aTree != NULL)
	{
		*(*anArray)++ = aTree;
		CopyPointersToArray(aTree->itsLeftChild,  anArray);
		CopyPointersToArray(aTree->itsRightChild, anArray);
	}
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

