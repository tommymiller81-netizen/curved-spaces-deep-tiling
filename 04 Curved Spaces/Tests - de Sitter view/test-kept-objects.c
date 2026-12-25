//	test-kept-objects.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
//	Rewritten for version 6.3.2, whose de Sitter view keeps every object of the tiles that it
//	draws, less those that two settings leave out.  (Versions 6.2 to 6.3.1 kept 1/(z + 1)³ of
//	the objects, and these tests were about that thinning.)
//
//	Tests of the objects that the de Sitter view draws in a hyperbolic space
//	(CollectDeSitterObjects() in CurvedSpacesDirichlet.c, DeSitterBlackCosh() in CurvedSpacesOptions.c):
//	1.  the distance from which "Black beyond the range" leaves an image no light, for each
//	    distance law, against the laws' redshifts written out here;
//	2.  the objects kept are exactly those of a plain count straight from the definitions, with
//	    the same matrices:  every object of the tiles drawn, less those that "Limit at z = 255"
//	    leaves out and those that lie wholly beyond the black end of the color range, which the
//	    plain count works out in another way (with angles on the 3-sphere);
//	3.  when the list is full, the objects left out are those that come last in the honeycomb's
//	    order, near to far, and the collector says that it left some out, and only then;
//	4.  an object that shows in the view is never left out;
//	5.  how long it takes;
//	6.  a telescope tiling keeps the same objects as the full tiling, where both hold the tiles,
//	    and the plain count's objects out to the cone's depth, where the limit at z = 255 applies;
//	7.  the deep tiling keeps the full tiling's objects and the plain count's, and the full
//	    tiling's come back with it;
//	8.  rows of more than 64 objects a tile (version 6.3);
//	9.  all the rows in one pass over the tiles, which goes in blocks of tiles (version 6.3.4:
//	    CollectDeSitterRows()), give each row the very objects that the row alone gets in one
//	    walk over the tiles, in the same order and with the same matrices;
//	10. frame after frame, as the observer flies or turns, objects equally far from the observer, or
//	    nearly so, keep their order, so that no two change places and change back unless their
//	    distances themselves do (version 6.3.5:  the sort takes cosh d rounded to the nearest 2^-20 of
//	    it, about 10^-6 (see DE_SITTER_SORT_MASK), and objects at the same rounded cosh d in the order
//	    of the frame before;  see SortDeSitterRow()).
//
//	usage:	test-kept-objects													part 1
//			test-kept-objects <space.gen> <build radius> ...				parts 2 to 5, for each space
//			test-kept-objects telescope <space.gen> <build radius> <cone depth> <cone half-angle> ...
//																				part 6, for each space
//			test-kept-objects deep <space.gen> <build radius> <field of view> <0 or 1> ...
//																				part 7, for each space
//																				(1:  some tiles empty)
//			test-kept-objects dense <space.gen> <build radius> ...			parts 8a and 8c, for each space
//			test-kept-objects spread <space.gen> ...						part 8b, for each space
//			test-kept-objects rows <space.gen> <build radius> ...			part 9, for each space
//			test-kept-objects order <space.gen> <build radius> <frames> <frames flying far> ...
//																				part 10, for each space
#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <time.h>
#include <limits.h>	//	for UINT_MAX (version 6.3.4)

extern ModelData *LoadSpace(const char *aPath, double aBuildRadius);

static unsigned int	gFailures = 0;
#define CHECK(cond, ...)	do { if (!(cond)) { gFailures++; printf("    FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

static double Now(void)
{
	struct timespec	t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return (double) t.tv_sec + 1.0e-9 * (double) t.tv_nsec;
}

static const char *SpaceName(const char *aPath)
{
	return (strrchr(aPath, '/') != NULL ? strrchr(aPath, '/') + 1 : aPath);
}


//	------------------------------------------------------------------
//	The settings that leave objects out, written out here
//	------------------------------------------------------------------

//	"Limit at z = 255":  no object whose center lies at z + 1 = cosh d ≥ 256.
#define OWN_LIMIT_COSH	256.0

//	The redshift that colors an image at distance d, by each law (h = d, R = 1):
//	z + 1 = cosh d for de Sitter's, z = d for the Hubble law, z + 1 = 1/cos d for de Sitter's
//	elliptical space (infinite from the horizon at d = π/2 on), and none (-1).  The laws with
//	the metric's brightness keep these redshifts.
static double OwnRedshift(DistanceLaw aLaw, double d)
{
	switch (aLaw)
	{
		case DistanceLawDeSitter:
		case DistanceLawDeSitterMetric:		return cosh(d) - 1.0;
		case DistanceLawHubble:				return d;
		case DistanceLawElliptical:
		case DistanceLawEllipticalMetric:	return (d < 0.5 * PI ? 1.0 / cos(d) - 1.0 : INFINITY);
		default:							return -1.0;
	}
}

//	The law in use:  the one chosen, or by the geometry de Sitter's in a hyperbolic space,
//	the Hubble law in a flat one, and in a spherical one de Sitter's elliptical space
//	with the de Sitter view on and none with it off.
static DistanceLaw OwnLaw(ModelData *md)
{
	if (md->itsDistanceLaw != DistanceLawByGeometry)
		return md->itsDistanceLaw;
	switch (md->itsSpaceType)
	{
		case SpaceHyperbolic:	return DistanceLawDeSitter;
		case SpaceFlat:			return DistanceLawHubble;
		case SpaceSpherical:	return (md->itsDeSitterView && md->itsDepthCuesAvailable ? DistanceLawElliptical : DistanceLawNone);
		default:				return DistanceLawNone;
	}
}

//	cosh d of the distance d from which an image has no light left, or INFINITY if none fades:
//	"Black beyond the range" must be on, the redshift colors too (as the renderer's itsRedshiftBlack
//	asks), and the law must give a redshift.  The light goes at z = z_max, and the redshift grows
//	with the distance, so bisection finds the distance.
static double OwnBlackCosh(ModelData *md)
{
	DistanceLaw		theLaw;
	double			lo = 0.0, hi = 1000.0, mid;
	unsigned int	i;

	if ( ! md->itsBlackBeyondRange || md->itsRedshiftColoring == RedshiftColoringNone )
		return INFINITY;
	theLaw = OwnLaw(md);
	if (OwnRedshift(theLaw, 1.0) < 0.0)
		return INFINITY;
	if (OwnRedshift(theLaw, hi) < md->itsRedshiftRange)
		return INFINITY;	//	no image is that far:  cosh 1000 is no number
	for (i = 0; i < 200; i++)
	{
		mid = 0.5 * (lo + hi);
		if (OwnRedshift(theLaw, mid) >= md->itsRedshiftRange)
			hi = mid;
		else
			lo = mid;
	}
	return cosh(hi);
}

//	Does every point of an object lie at least as far as aBlackCosh?  The proper geometry of the
//	static universe is a hemisphere of the unit 3-sphere about the observer, where the point at
//	distance d lies at the angle χ from the observer, tan χ = sinh d (cos χ = 1/cosh d).  The
//	object's points lie within the angle α of its center, sin α = its Klein radius times its size
//	(see DeSitterProperPoint() in CurvedSpacesGPUFunctions.metal).  So when α < χ its nearest
//	point lies at the angle χ - α, and it is unseen when cos(χ - α) ≤ 1/aBlackCosh;  when α ≥ χ
//	the observer is inside it.  *aBorderline tells when rounding may decide it either way,
//	and *anInside when the object is seen only because the observer is inside it:  its
//	farthest point, at the angle α - χ on the far side, would be unseen.
static bool OwnUnseen(double aCosh, double aSine, double aBlackCosh, bool *aBorderline, bool *anInside)
{
	double	theChi, theAlpha, theMargin;

	*aBorderline	= false;
	*anInside		= false;
	if ( ! (aBlackCosh < INFINITY) )
		return false;
	theChi		= atan(sqrt(fmax(aCosh * aCosh - 1.0, 0.0)));
	theAlpha	= asin(fmin(fmax(aSine, 0.0), 1.0));
	if (theAlpha >= theChi)
	{
		*anInside = (aBlackCosh * cos(theAlpha - theChi) < 1.0 - 1.0e-9);
		return false;
	}
	theMargin		= aBlackCosh * cos(theChi - theAlpha) - 1.0;
	*aBorderline	= (fabs(theMargin) < 1.0e-9);
	return (theMargin <= 0.0);
}

typedef struct
{
	const char			*itsName;
	bool				itsLimit,		//	"Limit at z = 255"
						itsBlack;		//	"Black beyond the range"
	RedshiftColoring	itsColoring;
	DistanceLaw			itsLaw;
	double				itsRange,		//	z_max
						itsKleinRadius;	//	how far the row's objects reach from their centers (see CollectDeSitterObjects())
} Setting;

//	Part 2's settings.  The black ends lie within the tiles that part 2 counts, so that objects
//	are left out there;  the limit at z = 255 lies beyond them but for Seifert Weber R's large
//	tiles (parts 6 and 7 reach it).
static const Setting	gSettings[] =
{
	{"every object, points",										false, false, RedshiftColoringNone,		DistanceLawByGeometry,		 200.0, 0.0 },
	{"limit at z = 255, Klein radius 0.3",							true,  false, RedshiftColoringNone,		DistanceLawByGeometry,		 200.0, 0.3 },
	{"black beyond z = 2, points",									false, true,  RedshiftColoringSpectrum,	DistanceLawByGeometry,		   2.0, 0.0 },
	{"black beyond z = 0.5, Klein radius 0.3",						false, true,  RedshiftColoringRedBlue,	DistanceLawDeSitter,		   0.5, 0.3 },
	{"Hubble law, black beyond z = 1.2, Klein radius 0.4",			false, true,  RedshiftColoringSpectrum,	DistanceLawHubble,			   1.2, 0.4 },
	{"elliptical law (metric), black beyond z = 1, limit, Klein radius 0.05",
																	true,  true,  RedshiftColoringSpectrum,	DistanceLawEllipticalMetric,   1.0, 0.05},
	{"black beyond z = 0.1, Klein radius 0.7 (observer inside the near objects)",
																	false, true,  RedshiftColoringSpectrum,	DistanceLawDeSitterMetric,	   0.1, 0.7 },
	{"black on, colors off:  nothing left out",						false, true,  RedshiftColoringNone,		DistanceLawDeSitter,		   0.3, 0.1 },
	{"black on, no redshift (law none):  nothing left out",			false, true,  RedshiftColoringSpectrum,	DistanceLawNone,			   0.3, 0.1 },
	{"black beyond z = 0.3, Klein radius 0.05 (far:  only the largest)",	false, true,  RedshiftColoringSpectrum,	DistanceLawDeSitter,		   0.3, 0.05},
};
#define NUM_SETTINGS	(sizeof(gSettings) / sizeof(gSettings[0]))

static void ApplySetting(ModelData *md, const Setting *aSetting)
{
	SetDeSitterRedshiftLimit(md, aSetting->itsLimit);
	SetBlackBeyondRange(md, aSetting->itsBlack);
	SetRedshiftColoring(md, aSetting->itsColoring);
	SetDistanceLaw(md, aSetting->itsLaw);
	SetRedshiftRange(md, aSetting->itsRange);
}


//	------------------------------------------------------------------
//	1.  The black end
//	------------------------------------------------------------------

static void TestBlackEnd(void)
{
	static const DistanceLaw	theLaws[] = {DistanceLawByGeometry, DistanceLawDeSitter, DistanceLawHubble, DistanceLawNone,
											 DistanceLawElliptical, DistanceLawDeSitterMetric, DistanceLawEllipticalMetric};
	static const double			theRanges[] = {0.1, 0.3, 1.0, 2.0, 20.0, 200.0, 1.0e4, 1.0e6};
	static const double			theDistances[] = {0.0, 0.001, 0.3, 1.0, 1.5, 1.5707, 2.0, 6.2, 14.0};
	static const SpaceType		theSpaces[] = {SpaceHyperbolic, SpaceFlat, SpaceSpherical, SpaceSpherical};
	ModelData		*md;
	unsigned int	sp, l, r, c, b, i, theCount = 0, theFinite = 0;
	double			theProgram, theOwn, z, t;

	printf("1. The distance from which \"Black beyond the range\" leaves an image no light\n");
	CHECK(DE_SITTER_LIMIT_COSH == OWN_LIMIT_COSH, "the limit is at cosh d = %g, not 256 (z = 255)", (double) DE_SITTER_LIMIT_COSH);

	//	the laws' redshifts
	for (l = 0; l < sizeof(theLaws)/sizeof(theLaws[0]); l++)
		for (i = 0; i < sizeof(theDistances)/sizeof(theDistances[0]); i++)
		{
			z = RedshiftOfDistance(theLaws[l], theDistances[i]);
			theOwn = OwnRedshift(theLaws[l], theDistances[i]);
			CHECK((z == theOwn) || fabs(z - theOwn) <= 1.0e-13 * fmax(1.0, fabs(theOwn)),
				"law %u at d = %g:  the program's redshift %.17g, the law's %.17g", (unsigned) theLaws[l], theDistances[i], z, theOwn);
		}

	md = (ModelData *) calloc(1, SizeOfModelData());
	SetUpModelData(md);
	md->itsDepthCuesAvailable = true;
	for (sp = 0; sp < sizeof(theSpaces)/sizeof(theSpaces[0]); sp++)
	{
		md->itsSpaceType	= theSpaces[sp];
		md->itsDeSitterView	= (sp == 3);	//	the last:  a spherical space with the view on
		for (l = 0; l < sizeof(theLaws)/sizeof(theLaws[0]); l++)
		{
			SetDistanceLaw(md, theLaws[l]);
			CHECK(EffectiveDistanceLaw(md) == OwnLaw(md), "space type %u, law %u:  the law in use is %u, not %u",
				(unsigned) theSpaces[sp], (unsigned) theLaws[l], (unsigned) EffectiveDistanceLaw(md), (unsigned) OwnLaw(md));
			for (r = 0; r < sizeof(theRanges)/sizeof(theRanges[0]); r++)
				for (c = 0; c < 3; c++)
					for (b = 0; b < 2; b++)
					{
						SetRedshiftRange(md, theRanges[r]);
						SetRedshiftColoring(md, (RedshiftColoring) c);
						SetBlackBeyondRange(md, b != 0);
						theProgram	= DeSitterBlackCosh(md);
						theOwn		= OwnBlackCosh(md);
						theCount++;
						if (theOwn < INFINITY)
						{
							theFinite++;
							CHECK(fabs(theProgram - theOwn) <= 1.0e-12 * theOwn,
								"space type %u, law %u, z_max %g:  the black end is at cosh d = %.17g, not %.17g",
								(unsigned) theSpaces[sp], (unsigned) theLaws[l], theRanges[r], theProgram, theOwn);
							//	there the redshift is z_max, and an image keeps no light;  a little nearer it keeps some
							z = RedshiftOfDistance(EffectiveDistanceLaw(md), acosh(theProgram));
							CHECK(fabs(z - theRanges[r]) <= 1.0e-9 * theRanges[r] + 1.0e-12,
								"law %u, z_max %g:  the redshift at the black end is %.17g", (unsigned) theLaws[l], theRanges[r], z);
							t = RedshiftColorParameter(theRanges[r], theRanges[r]);
							CHECK(RedshiftLightFactor(t, true) == 0.0, "z_max %g:  an image at the black end keeps %g of its light",
								theRanges[r], RedshiftLightFactor(t, true));
							t = RedshiftColorParameter(theRanges[r] * (1.0 - 1.0e-6), theRanges[r]);
							CHECK(RedshiftLightFactor(t, true) > 0.0, "z_max %g:  an image a little nearer than the black end keeps no light", theRanges[r]);
						}
						else
							CHECK(theProgram == INFINITY, "space type %u, law %u, z_max %g, colors %u, black %u:  a black end at cosh d = %g, where nothing fades",
								(unsigned) theSpaces[sp], (unsigned) theLaws[l], theRanges[r], c, b, theProgram);
					}
		}
	}
	free(md);
	printf("    %u settings, %u of them with a black end:  the program's black end agrees with the laws' redshifts\n", theCount, theFinite);
}


//	------------------------------------------------------------------
//	2.  The collector against a plain count
//	------------------------------------------------------------------

typedef struct
{
	double			itsCosh;
	unsigned int	itsCell,
					itsIndex,		//	the object's anchor in its tile:  face, vertex class or point
					itsEntry;
	bool			itsKept,		//	by the definitions
					itsBorderline;	//	so near the limit or the black end that rounding may decide it either way
	Vector			itsCenter;		//	in the observer's coordinates
} RefObject;

typedef struct
{
	double	itsShown,		//	the objects that the tiles drawn show
			itsLimit,		//	left out by "Limit at z = 255"
			itsUnseen,		//	left out as wholly beyond the black end
			itsInside,		//	kept only because the observer is inside them
			itsBorderline,	//	near enough to either edge that rounding may decide
			itsKept;		//	by the collector
} Tally;

//	The buffers, made as large as a row needs.  A row's objects may number up to OBJECT_BUDGET:
//	the plain count's and the collector's lists of so many take about 220 MB.
#define OBJECT_BUDGET	1000000u
static DeSitterObject	*gObjects		= NULL,
						*gObjects2		= NULL;
static RefObject		*gRefs			= NULL,
						*gRefs2			= NULL;
static unsigned int		*gMatch			= NULL;
static unsigned char	*gUsed			= NULL;
static unsigned int		gRoom			= 0;
#define NO_MATCH		0xFFFFFFFFu

static void MakeRoom(unsigned int aNumObjects)
{
	if (aNumObjects <= gRoom)
		return;
	free(gObjects);  free(gObjects2);  free(gRefs);  free(gRefs2);  free(gMatch);  free(gUsed);
	gRoom		= aNumObjects + aNumObjects / 4 + 1024;
	gObjects	= (DeSitterObject *) malloc(gRoom * sizeof(DeSitterObject));
	gObjects2	= (DeSitterObject *) malloc(gRoom * sizeof(DeSitterObject));
	gRefs		= (RefObject *) malloc(gRoom * sizeof(RefObject));
	gRefs2		= (RefObject *) malloc(gRoom * sizeof(RefObject));
	gMatch		= (unsigned int *) malloc(gRoom * sizeof(unsigned int));
	gUsed		= (unsigned char *) malloc(gRoom);
	if (gObjects == NULL || gObjects2 == NULL || gRefs == NULL || gRefs2 == NULL || gMatch == NULL || gUsed == NULL)
	{
		printf("    out of memory for %u objects\n", gRoom);
		exit(1);
	}
}

static unsigned int RowAnchors(ModelData *md, ObjectSlot aSlot, ObjectLocation aLocation,
	unsigned int *aGroup, unsigned int *aFirst, bool *aDifferentFlag)
{
	//	How many objects a tile of the row may show at most, as the renderer draws them:  one at
	//	the tile's center, one on each face, one at each vertex class, or the row's points (shared
	//	by the rows of several per tile, or the row's own;  the same in every tile, or each tile
	//	its own from the pool).  See CollectDeSitterObjects() and the renderer's -writeObjectFrame:….
	unsigned int	n;

	*aGroup			= (unsigned int) aSlot;
	*aFirst			= 0;
	*aDifferentFlag	= false;
	switch (aLocation)
	{
		case ObjectsAtFaceCenters:
			return (md->itsNumFaceCenters < MAX_FACE_CENTERS ? md->itsNumFaceCenters : MAX_FACE_CENTERS);

		case ObjectsAtVertices:
			return (md->itsNumVertexClasses < MAX_VERTEX_CLASSES ? md->itsNumVertexClasses : MAX_VERTEX_CLASSES);

		case ObjectsScattered:
			if ( ! IsSeveralSlot(aSlot) )
				return 0;
			*aGroup			= (unsigned int) PointsSlot(md, aSlot);
			*aFirst			= SeveralCapFirst(md, aSlot);
			*aDifferentFlag	= md->itsObjects[*aGroup].itsDifferentPerTile;
			n				= SeveralCap(md, aSlot);
			if (*aDifferentFlag)
			{
				if (md->itsScatterPoolSize[*aGroup] != SCATTER_POOL_SIZE)
					n = 0;
			}
			else
			{
				if (*aFirst >= md->itsNumScatterPoints[*aGroup])
					n = 0;
				else if (n > md->itsNumScatterPoints[*aGroup] - *aFirst)
					n = md->itsNumScatterPoints[*aGroup] - *aFirst;
			}
			return (n < MAX_DENSE_OBJECTS ? n : MAX_DENSE_OBJECTS);

		default:	//	ObjectsAtCellCenters
			return 1;
	}
}

static double TileLimit(ModelData *md)
{
	//	A tile counts while its center lies within the drawing depth plus the outradius of the
	//	observer, as in CullAndSortVisibleCells().
	return cosh(EffectiveHorizonRadius(md) + DirichletDomainOutradius(md->itsDirichletDomain));
}

static unsigned int TilesWithin(ModelData *md, Matrix *aViewMatrix, double aCoshLimit)
{
	Vector			theCenter;
	unsigned int	i, n = 0;

	for (i = 0; i < md->itsHoneycomb->itsNumCells; i++)
	{
		VectorTimesMatrix(&md->itsHoneycomb->itsCells[i].itsCellCenterInWorldSpace, aViewMatrix, &theCenter);
		if (theCenter.v[3] < aCoshLimit)
			n++;
	}
	return n;
}

static unsigned int RowBound(ModelData *md, ObjectSlot aSlot, Matrix *aViewMatrix)
{
	//	at most how many objects the row's tiles within reach show
	unsigned int	theGroup, theFirst;
	bool			theDifferentFlag;
	double			theBound;

	theBound = (double) TilesWithin(md, aViewMatrix, TileLimit(md))
			 * (double) RowAnchors(md, aSlot, SlotDrawLocation(md, aSlot, true), &theGroup, &theFirst, &theDifferentFlag);
	return (theBound < 4.0e9 ? (unsigned int) theBound : 4000000000u);
}

static bool AnchorPlacement(ModelData *md, ObjectLocation aLocation, unsigned int aCell, unsigned int k,
	unsigned int aGroup, unsigned int aFirst, bool aDifferentFlag, bool aTilePlainFlag, Vector *aPoint, Matrix *aPlacement)
{
	//	Does the tile show its object k, and where is it in the tile's own coordinates?
	Honeycell	*theCell = &md->itsHoneycomb->itsCells[aCell];
	uint32_t	theSeed = theCell->itsScatterSeed;

	switch (aLocation)
	{
		case ObjectsAtFaceCenters:
			//	a primary face in every tile, a face glued to itself in the tiles of the view's own parity
			if ( ! (md->itsFaceCenterKinds[k] == FaceCenterPrimary
				 || (md->itsFaceCenterKinds[k] == FaceCenterSelfPaired && aTilePlainFlag)) )
				return false;
			*aPoint = md->itsFaceCenters[k];
			ObjectAnchorPlacement(SpaceHyperbolic, aPoint, aPlacement);
			return true;

		case ObjectsAtVertices:
			if (md->itsVertexOwnership != NULL && ((md->itsVertexOwnership[aCell] >> k) & 1) == 0)
				return false;
			*aPoint = md->itsVertexRepresentatives[k];
			ObjectAnchorPlacement(SpaceHyperbolic, aPoint, aPlacement);
			return true;

		case ObjectsScattered:
			*aPoint = (aDifferentFlag ?
				md->itsScatterPool[aGroup][((theSeed & 0xFFFFu) + (aFirst + k) * (theSeed >> 16)) & (SCATTER_POOL_SIZE - 1)] :
				md->itsScatterPoints[aGroup][aFirst + k]);
			MatrixTranslationToPoint(aPlacement, SpaceHyperbolic, aPoint);
			return true;

		default:	//	ObjectsAtCellCenters
			*aPoint = (Vector){{0.0, 0.0, 0.0, 1.0}};
			MatrixIdentity(aPlacement);
			return true;
	}
}

static unsigned int TileCount(ModelData *md, ObjectLocation aLocation, ObjectSlot aSlot, unsigned int aCell,
	unsigned int aNumAnchors, bool aFillFlag)
{
	//	how many of its anchors the tile fills:  all of them, or for a row of several per tile
	//	with numbers that vary, the tile's own number, read from the honeycomb's list for a row
	//	that may show more than the fill word's 7 bits hold (see CellSeveralCount())
	Honeycomb		*theHoneycomb = md->itsHoneycomb;
	Honeycell		*theCell = &theHoneycomb->itsCells[aCell];
	unsigned int	theCount = aNumAnchors;

	if (aLocation == ObjectsScattered && aFillFlag)
	{
		if (theHoneycomb->itsFillCounts[aSlot] != NULL)
			theCount = ((theCell->itsFillWord & TILE_FILL_EMPTY) != 0 ? 0 : theHoneycomb->itsFillCounts[aSlot][aCell]);
		else
			theCount = TileFillCount(theCell->itsFillWord, aSlot - ObjectSlotSeveral);
		if (theCount > aNumAnchors)
			theCount = aNumAnchors;
	}
	return theCount;
}

//	Every object of the row, straight from the definitions, with no shortcuts:  the tiles whose
//	centers lie within the drawing depth plus the outradius, the objects each one shows, and the
//	two settings, worked out here in another way (OWN_LIMIT_COSH, OwnBlackCosh(), OwnUnseen()).
//	The objects kept, and those that rounding may decide either way, go into someRefs in the
//	honeycomb's order (tile by tile, and in a tile anchor by anchor), the order in which the
//	collector meets them.  Returns how many;  aTally counts them all.
static unsigned int PlainCount(
	ModelData *md, ObjectSlot aSlot, ObjectLocation aLocation, Matrix *aViewMatrix, double aKleinRadius,
	RefObject *someRefs, unsigned int aMax, Tally *aTally)
{
	Honeycomb		*theHoneycomb = md->itsHoneycomb;
	Honeycell		*theCell;
	unsigned int	theNum = 0, theNumAnchors, theGroup, theFirst, theCount, theEntry, i, k;
	bool			theDifferentFlag, theFillFlag, theViewIsPlain, theTilePlain, theVarietyFlag,
					theLimitFlag, theCut, theCutNear, theUnseen, theUnseenNear, theInside, theKept, theBorderline;
	double			theTileLimit, theBlackCosh, c, theSine;
	Vector			thePoint, theWorld, theCenter, theTileCenter;
	Matrix			thePlacement;

	theNumAnchors = RowAnchors(md, aSlot, aLocation, &theGroup, &theFirst, &theDifferentFlag);
	if (theNumAnchors == 0)
		return 0;

	theFillFlag = TileFillActive(md);
	if (theFillFlag)
		RefreshTileFill(md);
	theVarietyFlag	= VarietyActive(md, aSlot);
	theTileLimit	= TileLimit(md);
	theLimitFlag	= md->itsDeSitterRedshiftLimit;
	theBlackCosh	= OwnBlackCosh(md);
	theViewIsPlain	= (aViewMatrix->itsParity == ImagePositive);

	for (i = 0; i < theHoneycomb->itsNumCells; i++)
	{
		theCell = &theHoneycomb->itsCells[i];
		VectorTimesMatrix(&theCell->itsCellCenterInWorldSpace, aViewMatrix, &theTileCenter);
		if ( ! (theTileCenter.v[3] < theTileLimit) )
			continue;
		if (theFillFlag && TileFillRowEmpty(theCell->itsFillWord, aSlot))
			continue;
		theTilePlain	= ((theCell->itsMatrix.itsParity == ImagePositive) == theViewIsPlain);
		theCount		= TileCount(md, aLocation, aSlot, i, theNumAnchors, theFillFlag);
		for (k = 0; k < theCount; k++)
		{
			if ( ! AnchorPlacement(md, aLocation, i, k, theGroup, theFirst, theDifferentFlag, theTilePlain, &thePoint, &thePlacement) )
				continue;
			VectorTimesMatrix(&thePoint, &theCell->itsMatrix, &theWorld);
			VectorTimesMatrix(&theWorld, aViewMatrix, &theCenter);
			c = theCenter.v[3];
			aTally->itsShown += 1.0;

			theEntry	= VarietyEntryIndex(md, aSlot, theCell->itsScatterSeed, k);
			theSine		= aKleinRadius * (theVarietyFlag ? (double) md->itsVariety[aSlot][theEntry].itsSize : 1.0);

			//	the two settings, and whether rounding may decide either
			theCut			= (theLimitFlag && c >= OWN_LIMIT_COSH);
			theCutNear		= (theLimitFlag && fabs(c / OWN_LIMIT_COSH - 1.0) < 1.0e-9);
			theUnseen		= OwnUnseen(c, theSine, theBlackCosh, &theUnseenNear, &theInside);
			if (theInside && ! theCut)
				aTally->itsInside += 1.0;
			theKept			= ( ! theCut && ! theUnseen );
			if (theUnseen && ! theUnseenNear)
				theBorderline = false;		//	left out whatever the limit does
			else if (theCut && ! theCutNear)
				theBorderline = false;		//	left out whatever the black end does
			else
				theBorderline = (theCutNear || theUnseenNear);

			if (theBorderline)
				aTally->itsBorderline += 1.0;
			else if (theCut)
				aTally->itsLimit += 1.0;
			else if (theUnseen)
				aTally->itsUnseen += 1.0;

			if (theKept || theBorderline)
			{
				if (theNum < aMax)
				{
					someRefs[theNum].itsCosh		= (c > 1.0 ? c : 1.0);	//	as the collector rounds it
					someRefs[theNum].itsCell		= i;
					someRefs[theNum].itsIndex		= k;
					someRefs[theNum].itsEntry		= theEntry;
					someRefs[theNum].itsKept		= theKept;
					someRefs[theNum].itsBorderline	= theBorderline;
					someRefs[theNum].itsCenter		= theCenter;
				}
				theNum++;
			}
		}
	}
	return theNum;
}

static int CompareRefs(const void *a, const void *b)
{
	double	d = ((const RefObject *) a)->itsCosh - ((const RefObject *) b)->itsCosh;
	return (d < 0.0 ? -1 : (d > 0.0 ? +1 : 0));
}

static uint64_t SortBits(double aCosh)
{
	//	Version 6.3.5:  the bits of cosh d by which the collector sorts a row:  rounded to the nearest
	//	2^-20 of cosh d (see DE_SITTER_SORT_MASK)
	uint64_t	theBits;

	memcpy(&theBits, &aCosh, sizeof(theBits));
	return (theBits + DE_SITTER_SORT_HALF) & DE_SITTER_SORT_MASK;
}

static double LowestOfStep(double aCosh)
{
	//	Version 6.3.5:  the smallest cosh d that the sort rounds to the same value as aCosh
	uint64_t	theBits = SortBits(aCosh) - DE_SITTER_SORT_HALF;
	double		theLowest;

	memcpy(&theLowest, &theBits, sizeof(theLowest));
	return theLowest;
}

//	Pairs each object of the collector's list, sorted by distance, with an object of the plain
//	count's list, sorted too, at the same place with the same entry of the row's variety:  the
//	lists are made in different ways, so equal distances may differ in the last digits and
//	objects at equal distances may come in either order.  (Version 6.3.5:  the collector sorts
//	by cosh d rounded to the nearest 2^-20 of it, and objects that round alike keep the order
//	of the frame before, or the order met, so within one such step a nearer object may come
//	after a farther one.  So the search for an object's pair starts below the lowest value of
//	its step, which no later object in the collector's list lies below.)  aMatch[i] is the
//	plain object's index, or NO_MATCH;  aUsed[j] tells whether the plain object j has its pair.
//	Returns how many of the collector's objects have none.
static unsigned int MatchObjects(const DeSitterObject *someObjects, unsigned int aNumObjects,
	const RefObject *someRefs, unsigned int aNumRefs, unsigned int *aMatch, unsigned char *aUsed)
{
	unsigned int	i, j, lo = 0, theUnmatched = 0;
	double			c, theTolerance, theLowest;

	memset(aUsed, 0, aNumRefs);
	for (i = 0; i < aNumObjects; i++)
	{
		c				= someObjects[i].itsCoshDistance;
		theTolerance	= 1.0e-9 * c;
		theLowest		= LowestOfStep(c);
		while (lo < aNumRefs && someRefs[lo].itsCosh < theLowest - theTolerance)
			lo++;
		aMatch[i] = NO_MATCH;
		for (j = lo; j < aNumRefs && someRefs[j].itsCosh <= c + theTolerance; j++)
		{
			if (aUsed[j] || someRefs[j].itsEntry != someObjects[i].itsEntry)
				continue;
			//	the object's center, where its instance matrix takes the basepoint (0, 0, 0, 1)
			if (fabs(someRefs[j].itsCenter.v[0] - someObjects[i].itsMatrix.m[3][0]) <= theTolerance
			 && fabs(someRefs[j].itsCenter.v[1] - someObjects[i].itsMatrix.m[3][1]) <= theTolerance
			 && fabs(someRefs[j].itsCenter.v[2] - someObjects[i].itsMatrix.m[3][2]) <= theTolerance
			 && fabs(someRefs[j].itsCenter.v[3] - someObjects[i].itsMatrix.m[3][3]) <= theTolerance)
			{
				aMatch[i]	= j;
				aUsed[j]	= 1;
				break;
			}
		}
		if (aMatch[i] == NO_MATCH)
			theUnmatched++;
	}
	return theUnmatched;
}

static double MatrixDifference(ModelData *md, ObjectSlot aSlot, ObjectLocation aLocation, Matrix *aViewMatrix,
	const RefObject *aRef, const DeSitterObject *anObject, bool *aParityFlag)
{
	//	The plain instance matrix, the object's placement in its tile times the tile's matrix times
	//	the view matrix, against the collector's:  the largest difference, over cosh d.
	unsigned int	theGroup, theFirst, j, k;
	bool			theDifferentFlag, theTilePlain;
	Vector			thePoint;
	Matrix			thePlacement, theTileView, thePlain;
	Honeycell		*theCell = &md->itsHoneycomb->itsCells[aRef->itsCell];
	double			theWorst = 0.0;

	(void) RowAnchors(md, aSlot, aLocation, &theGroup, &theFirst, &theDifferentFlag);
	theTilePlain = ((theCell->itsMatrix.itsParity == ImagePositive) == (aViewMatrix->itsParity == ImagePositive));
	(void) AnchorPlacement(md, aLocation, aRef->itsCell, aRef->itsIndex, theGroup, theFirst, theDifferentFlag, theTilePlain, &thePoint, &thePlacement);
	MatrixProduct(&theCell->itsMatrix, aViewMatrix, &theTileView);
	MatrixProduct(&thePlacement, &theTileView, &thePlain);
	for (j = 0; j < 4; j++)
		for (k = 0; k < 4; k++)
			theWorst = fmax(theWorst, fabs(anObject->itsMatrix.m[j][k] - thePlain.m[j][k]) / aRef->itsCosh);
	*aParityFlag = (anObject->itsMatrix.itsParity == thePlain.itsParity);
	return theWorst;
}

static void CompareWithPlainCount(ModelData *md, const char *aName, ObjectSlot aSlot, Matrix *aViewMatrix,
	double aKleinRadius, Tally *aTally)
{
	ObjectLocation	theLocation = SlotDrawLocation(md, aSlot, true);
	unsigned int	theBound, theNum, theNumRefs, theUnmatched, theMissing = 0, theNotSorted = 0, theBadParity = 0, i, j;
	bool			theCapped, theParity;
	double			theWorst = 0.0;

	theBound = RowBound(md, aSlot, aViewMatrix);
	CHECK(theBound <= OBJECT_BUDGET, "%s row %u:  as many as %u objects, more than the test's budget", aName, (unsigned) aSlot, theBound);
	if (theBound > OBJECT_BUDGET)
		return;
	MakeRoom(theBound + 1);
	theNum		= CollectDeSitterObjects(md, aSlot, theLocation, aViewMatrix, 0.0, 0.0, 1.0, aKleinRadius, gObjects, theBound + 1, &theCapped);
	theNumRefs	= PlainCount(md, aSlot, theLocation, aViewMatrix, aKleinRadius, gRefs, theBound + 1, aTally);
	CHECK( ! theCapped, "%s row %u:  the list was full", aName, (unsigned) aSlot);
	CHECK(theNumRefs <= theBound, "%s row %u:  %u objects in the plain count, more than %u", aName, (unsigned) aSlot, theNumRefs, theBound);
	if (theNumRefs > theBound)
		return;
	aTally->itsKept += theNum;

	for (i = 1; i < theNum; i++)
		if (SortBits(gObjects[i].itsCoshDistance) < SortBits(gObjects[i - 1].itsCoshDistance))	//	version 6.3.5:  as the sort takes them
			theNotSorted++;
	qsort(gRefs, theNumRefs, sizeof(RefObject), CompareRefs);
	theUnmatched = MatchObjects(gObjects, theNum, gRefs, theNumRefs, gMatch, gUsed);
	for (j = 0; j < theNumRefs; j++)
		if ( ! gUsed[j] && gRefs[j].itsKept && ! gRefs[j].itsBorderline )
			theMissing++;
	for (i = 0; i < theNum; i++)
		if (gMatch[i] != NO_MATCH)
		{
			//	(an object the plain count leaves out isn't in its list unless it's borderline)
			if ( ! gRefs[gMatch[i]].itsKept && ! gRefs[gMatch[i]].itsBorderline )
				theUnmatched++;
			theWorst = fmax(theWorst, MatrixDifference(md, aSlot, theLocation, aViewMatrix, &gRefs[gMatch[i]], &gObjects[i], &theParity));
			if ( ! theParity )
				theBadParity++;
		}
	CHECK(theNotSorted == 0, "%s row %u:  the list isn't sorted by distance (%u places)", aName, (unsigned) aSlot, theNotSorted);
	CHECK(theUnmatched == 0, "%s row %u:  %u of the collector's %u objects aren't among the plain count's", aName, (unsigned) aSlot, theUnmatched, theNum);
	CHECK(theMissing == 0, "%s row %u:  %u of the plain count's objects are missing from the collector's %u", aName, (unsigned) aSlot, theMissing, theNum);
	CHECK(theWorst < 1.0e-12, "%s row %u:  the instance matrices differ by %g", aName, (unsigned) aSlot, theWorst);
	CHECK(theBadParity == 0, "%s row %u:  %u instance matrices of the wrong parity", aName, (unsigned) aSlot, theBadParity);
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

static void SetObserverAtVertex(ModelData *md, unsigned int aWhich, Matrix *aViewMatrix)
{
	//	as far from the basepoint as the observer can get:  at the farthest vertex of the
	//	central tile (aWhich 0), or the next farthest (aWhich 1)
	Matrix			theRotation, theTranslation;
	unsigned int	theBest = 0, theSecond = 0, q;

	for (q = 0; q < md->itsNumVertexClasses; q++)
		if (md->itsVertexRepresentatives[q].v[3] > md->itsVertexRepresentatives[theBest].v[3])
			theBest = q;
	for (q = 0; q < md->itsNumVertexClasses; q++)
		if (q != theBest && (theSecond == theBest || md->itsVertexRepresentatives[q].v[3] > md->itsVertexRepresentatives[theSecond].v[3]))
			theSecond = q;
	MatrixRotation(&theRotation, 0.3 + aWhich, -1.1, 0.7 * aWhich);
	MatrixTranslationToPoint(&theTranslation, md->itsSpaceType, &md->itsVertexRepresentatives[aWhich == 0 ? theBest : theSecond]);
	MatrixProduct(&theRotation, &theTranslation, &md->itsUserBodyPlacement);
	MatrixGeometricInverse(&md->itsUserBodyPlacement, aViewMatrix);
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

static void FillEveryTile(ModelData *md)
{
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		SetFillPercent(md, (ObjectSlot) s, 100.0);
		SetCountScatter(md, (ObjectSlot) s, ScatterNone);
		SetFillTiles(md, (ObjectSlot) s, FILL_TILES_SHARED);
	}
}

static double ChooseTrim(ModelData *md, unsigned int aMaxTiles)
{
	//	The deepest drawing depth, in steps of 0.25 from 1 to 3, at which no more than aMaxTiles
	//	tiles count from the basepoint, so that the plain count can take every object of every tile.
	Matrix	theIdentity;
	double	theTrim, theBest = 1.0, theOutradius = DirichletDomainOutradius(md->itsDirichletDomain);

	MatrixIdentity(&theIdentity);
	for (theTrim = 1.0; theTrim <= 3.0 + 1.0e-9; theTrim += 0.25)
		if (theTrim <= EffectiveHorizonRadius(md) && TilesWithin(md, &theIdentity, cosh(theTrim + theOutradius)) <= aMaxTiles)
			theBest = theTrim;
	return theBest;
}

static void TestSpace(const char *aPath, double aBuildRadius, uint64_t aSeed);	//	parts 2 to 5, below


//	------------------------------------------------------------------
//	3.  A full list
//	------------------------------------------------------------------

static int CompareObjectsByCosh(const void *a, const void *b)
{
	double	d = ((const DeSitterObject *) a)->itsCoshDistance - ((const DeSitterObject *) b)->itsCoshDistance;
	return (d < 0.0 ? -1 : (d > 0.0 ? +1 : 0));
}

static void TestFullList(ModelData *md, const char *aName, uint64_t *aState)
{
	//	With room for fewer objects than the row keeps, the collector keeps those it meets first:
	//	the tiles go in the honeycomb's order, near to far from the basepoint, and the anchors of
	//	a tile in their own order.  It sorts them by distance, and says that it left some out,
	//	only when it did.  The plain count gives the objects in the same order.  (Part 2's setting 9
	//	has far tiles where only the largest objects are visited, in their order in the tile.
	//	So besides five rooms that cut the list anywhere, up to MAX_TILE_CUTS rooms cut it between
	//	two objects of one tile, the farthest such places first, where the order in the tile decides
	//	which object stays.)
	#define MAX_TILE_CUTS	6
	static const unsigned int	theSettings[] = {0, 3, 9};
	unsigned int	t, s, v, q, i, theTotal, theRoom, theNum, theNumRefs, theNumKept, theUnmatched, theChecked = 0, theSkipped = 0,
					theNumRooms, theTileCuts = 0;
	unsigned int	theRooms[5 + MAX_TILE_CUTS];
	bool			theCapped;
	Matrix			theView;
	Tally			theTally;
	ObjectLocation	theLocation;

	printf("3. %s:  a full list keeps the objects met first\n", aName);
	for (t = 0; t < sizeof(theSettings)/sizeof(theSettings[0]); t++)
	{
		ApplySetting(md, &gSettings[theSettings[t]]);
		for (v = 0; v < 2; v++)
		{
			SetObserver(md, aState, 0.6 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
			for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			{
				theLocation = SlotDrawLocation(md, (ObjectSlot) s, true);
				MakeRoom(RowBound(md, (ObjectSlot) s, &theView) + 1);
				memset(&theTally, 0, sizeof(theTally));
				theNumRefs = PlainCount(md, (ObjectSlot) s, theLocation, &theView, gSettings[theSettings[t]].itsKleinRadius, gRefs, gRoom, &theTally);
				if (theTally.itsBorderline > 0.0)
				{
					theSkipped++;	//	rounding might decide an object either way
					continue;
				}
				theTotal = theNumRefs;	//	every object in the list is kept
				if (theTotal == 0)
					continue;
				theRooms[0] = theTotal + 7;
				theRooms[1] = theTotal;
				theRooms[2] = theTotal - 1;
				theRooms[3] = theTotal / 3;
				theRooms[4] = 1;
				theNumRooms = 5;
				for (i = theTotal - 1; i >= 1 && theNumRooms < 5 + MAX_TILE_CUTS; i--)
					if (gRefs[i - 1].itsCell == gRefs[i].itsCell)	//	room for i:  the tile's next object is left out
					{
						theRooms[theNumRooms++] = i;
						theTileCuts++;
					}
				for (q = 0; q < theNumRooms; q++)
				{
					theRoom = theRooms[q];
					if (theRoom == 0)
						continue;
					theNum = CollectDeSitterObjects(md, (ObjectSlot) s, theLocation, &theView, 0.0, 0.0, 1.0,
								gSettings[theSettings[t]].itsKleinRadius, gObjects, theRoom, &theCapped);
					theNumKept = (theTotal < theRoom ? theTotal : theRoom);
					CHECK(theNum == theNumKept, "%s row %u, room for %u:  %u objects, not %u", aName, s, theRoom, theNum, theNumKept);
					CHECK(theCapped == (theTotal > theRoom), "%s row %u, room for %u of %u:  says it %s",
						aName, s, theRoom, theTotal, theCapped ? "left some out" : "left none out");
					if (theNum != theNumKept)
						continue;
					//	the first theNumKept of the plain count's objects, which come in the honeycomb's order, sorted
					memcpy(gRefs2, gRefs, theNumKept * sizeof(RefObject));
					qsort(gRefs2, theNumKept, sizeof(RefObject), CompareRefs);
					theUnmatched = MatchObjects(gObjects, theNum, gRefs2, theNumKept, gMatch, gUsed);
					CHECK(theUnmatched == 0, "%s row %u, room for %u of %u:  %u objects aren't the first ones met",
						aName, s, theRoom, theTotal, theUnmatched);
					theChecked++;
				}
			}
		}
	}
	printf("    %u lists checked (%u of them cut between two objects of a tile), every one the objects met first, sorted, and \"full\" exactly when some were left out",
		theChecked, theTileCuts);
	if (theSkipped > 0)
		printf(" (%u rows passed over:  an object at an edge)", theSkipped);
	printf("\n");
	ApplySetting(md, &gSettings[0]);
}


//	------------------------------------------------------------------
//	4.  The view:  no object that shows may be left out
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
	//	For each view and each size of object, the list with the view must be a part of the list
	//	without it (the same objects, the same matrices), and hold every object of that list that
	//	reaches into the view:  an object of proper radius ρ at distance d looks asin(tanh ρ / tanh d)
	//	in radius.  With and without the black end (part 2's setting 3), whose objects left out
	//	depend on the size too.  The last radius is each row's own, which gives the row's largest
	//	object a Klein radius of 0.95:  with variety, the test of a tile against the view with each
	//	object's own size (version 6.3.4, PlanDeSitterRow()) then leaves out far more of a tile's
	//	small objects than the test with its largest object would.
	static const double		theSizes[][3] = {{1600.0, 900.0, 1.0}, {900.0, 1600.0, 1.0}, {1200.0, 1200.0, 8.0}, {3840.0, 2160.0, 0.6}};
	static const double		theRadii[] = {0.0, 0.02, 0.3, 0.9, -0.95};	//	−0.95:  0.95 for the row's largest object
	static const unsigned int	theNumRadii = sizeof(theRadii) / sizeof(theRadii[0]);
	static const unsigned int	theSettings[] = {0, 3};
	Matrix			theView;
	unsigned int	t, s, v, r, theNumAll, theNumSeen, theBound, i, j, theTrue, theMissed,
					theTotalTrue = 0, theTotalSeen = 0, theTotalAll = 0;
	ObjectLocation	theLocation;
	double			w, h, c, theSine, theTheta, theAngle, n[3], theLength, theSize, theRadius;
	bool			theCapped;
	char			theRadiusText[32];

	printf("4. %s:  the view\n", aName);
	for (t = 0; t < sizeof(theSettings)/sizeof(theSettings[0]); t++)
	{
		ApplySetting(md, &gSettings[theSettings[t]]);
		for (v = 0; v < 4; v++)
		{
			SetObserver(md, aState, 0.5 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
			w = 0.5 * theSizes[v][0];
			h = 0.5 * theSizes[v][1];
			c = CharacteristicViewSize(theSizes[v][0], theSizes[v][1]) * theSizes[v][2];
			for (r = 0; r < theNumRadii; r++)
			{
				theMissed = 0;
				for (s = 0; s < NUM_OBJECT_SLOTS; s++)
				{
					theRadius	= (theRadii[r] >= 0.0 ? theRadii[r] :
									- theRadii[r] / (VarietyActive(md, (ObjectSlot) s) ? LargestVarietySize(md, (ObjectSlot) s) : 1.0));
					theLocation	= SlotDrawLocation(md, (ObjectSlot) s, true);
					theBound	= RowBound(md, (ObjectSlot) s, &theView) + 1;
					MakeRoom(theBound);
					theNumAll	= CollectDeSitterObjects(md, (ObjectSlot) s, theLocation, &theView, 0.0, 0.0, 1.0, theRadius, gObjects, theBound, &theCapped);
					CHECK( ! theCapped, "%s row %u:  the list was full", aName, s);
					theNumSeen	= CollectDeSitterObjects(md, (ObjectSlot) s, theLocation, &theView, theSizes[v][0], theSizes[v][1], theSizes[v][2], theRadius, gObjects2, theBound, &theCapped);
					theTotalAll += theNumAll;  theTotalSeen += theNumSeen;
					//	both lists are sorted by distance, and the second is a part of the first
					j = 0;
					theTrue = 0;
					for (i = 0; i < theNumAll; i++)
					{
						bool	theKept = (j < theNumSeen
										&& gObjects2[j].itsCoshDistance == gObjects[i].itsCoshDistance
										&& gObjects2[j].itsEntry == gObjects[i].itsEntry
										//	the matrices' entries and parities, not the bytes of the two structures:
										//	a Matrix ends in padding bytes, which no one sets
										&& memcmp(gObjects2[j].itsMatrix.m, gObjects[i].itsMatrix.m, sizeof(gObjects[i].itsMatrix.m)) == 0
										&& gObjects2[j].itsMatrix.itsParity == gObjects[i].itsMatrix.itsParity);
						if (theKept)
							j++;
						//	does the object really reach into the view?
						theLength = sqrt(gObjects[i].itsMatrix.m[3][0]*gObjects[i].itsMatrix.m[3][0] + gObjects[i].itsMatrix.m[3][1]*gObjects[i].itsMatrix.m[3][1] + gObjects[i].itsMatrix.m[3][2]*gObjects[i].itsMatrix.m[3][2]);
						theSize = (VarietyActive(md, (ObjectSlot) s) ? (double) md->itsVariety[s][gObjects[i].itsEntry].itsSize : 1.0);
						theSine = theRadius * theSize;
						if (theSine > 1.0)
							theSine = 1.0;
						theSine = theSine * gObjects[i].itsCoshDistance / (theLength > 1.0e-300 ? theLength : 1.0e-300);	//	tanh rho / tanh d
						theTheta = (theSine >= 1.0 ? PI : asin(theSine));
						if (theLength > 1.0e-12)
						{
							n[0] = gObjects[i].itsMatrix.m[3][0] / theLength;
							n[1] = gObjects[i].itsMatrix.m[3][1] / theLength;
							n[2] = gObjects[i].itsMatrix.m[3][2] / theLength;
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
					CHECK(j == theNumSeen, "%s row %u:  the list with a view isn't part of the list without (%u of %u matched)", aName, s, j, theNumSeen);
					theTotalTrue += theTrue;
				}
				if (theRadii[r] >= 0.0)
					snprintf(theRadiusText, sizeof(theRadiusText), "%.2f", theRadii[r]);
				else
					snprintf(theRadiusText, sizeof(theRadiusText), "%.2f for the largest", - theRadii[r]);
				CHECK(theMissed == 0, "%s, %s, view %u, radius %s:  %u objects that show were left out",
					aName, gSettings[theSettings[t]].itsName, v, theRadiusText, theMissed);
			}
		}
	}
	printf("    %u objects kept in all, %u of them reach into a view, the view test passes %u (never leaves out one that shows)\n",
		theTotalAll, theTotalTrue, theTotalSeen);
	CHECK(theTotalSeen >= theTotalTrue, "view test");
	CHECK(theTotalSeen < 1.3 * theTotalTrue + 50, "the view test keeps too many objects out of view");
	ApplySetting(md, &gSettings[0]);
}


//	------------------------------------------------------------------
//	5.  Timing
//	------------------------------------------------------------------

static void TestTiming(ModelData *md, const char *aName, uint64_t *aState)
{
	//	As the renderer asks, at the full drawing depth:  a view of 1600 by 900 pixels, at most
	//	DE_SITTER_MAX_OBJECTS objects a row, without the black end and with it (part 2's setting 2).
	//	Version 6.3.4:  all the rows in one pass, with their matrices, as the renderer takes them,
	//	then each row alone, as versions 6.2 to 6.3.3 took them.  (The tests' stand-in for a Mac's
	//	libdispatch on Linux runs the blocks of tiles one after another, on one core.)
	static const unsigned int	theSettings[] = {0, 2};
	DeSitterRowRequest	theRequests[NUM_OBJECT_SLOTS];
	DeSitterCollection	*theCollection;
	Matrix			theView;
	unsigned int	t, s, v, theNum = 0, theTotal = 0, theRuns = 20;
	double			theStart, theTime, thePassStart, thePassTime, theRowsTime, theCullStart, theCullTime;
	bool			theCapped = false;

	MakeRoom(DE_SITTER_MAX_OBJECTS);
	SetObserver(md, aState, 0.5 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
	theCullStart = Now();
	for (v = 0; v < theRuns; v++)
		CullAndSortVisibleCells(md->itsHoneycomb, &theView, 1600.0, 900.0, 1.0, EffectiveHorizonRadius(md),
			DirichletDomainOutradius(md->itsDirichletDomain), 0.0, md->itsSpaceType, true, true);	//	version 6.3.5:  no objects' reach,
																										//		and the order kept, as the renderer keeps it
	theCullTime = (Now() - theCullStart) / theRuns;
	printf("5. %s:  %u tiles, drawing depth %.2f;  the usual culling and sorting takes %.2f ms a frame (%u tiles in view);  the kept objects take\n",
		aName, md->itsHoneycomb->itsNumCells, EffectiveHorizonRadius(md), 1000.0 * theCullTime, md->itsHoneycomb->itsNumVisibleCells);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		theRequests[s].itsWanted		= true;
		theRequests[s].itsLocation		= SlotDrawLocation(md, (ObjectSlot) s, true);
		theRequests[s].itsKleinRadius	= 0.05;
		theRequests[s].itsInViewOnly	= true;
	}
	for (t = 0; t < sizeof(theSettings)/sizeof(theSettings[0]); t++)
	{
		ApplySetting(md, &gSettings[theSettings[t]]);
		printf("    %s:\n", gSettings[theSettings[t]].itsName);

		//	all the rows in one pass:  the first pass refreshes what the rows' settings need;
		//	the frames that follow are timed (version 6.3.5:  with the order kept, as the renderer keeps it)
		theCollection = CollectDeSitterRows(md, &theView, 1600.0, 900.0, 1.0, theRequests, DE_SITTER_MAX_OBJECTS, true);
		FreeDeSitterCollection(&theCollection);
		thePassTime	= 0.0;
		theStart	= Now();
		for (v = 0; v < theRuns; v++)
		{
			thePassStart	= Now();
			theCollection	= CollectDeSitterRows(md, &theView, 1600.0, 900.0, 1.0, theRequests, DE_SITTER_MAX_OBJECTS, true);
			thePassTime		+= Now() - thePassStart;
			theTotal		= 0;
			for (s = 0; s < NUM_OBJECT_SLOTS; s++)
				theTotal += DeSitterRowObjects(theCollection, (ObjectSlot) s, gObjects, &theCapped);
			FreeDeSitterCollection(&theCollection);
		}
		theTime		= (Now() - theStart) / theRuns;
		thePassTime	/= theRuns;
		printf("      all %u rows in one pass:  %7.3f ms (the pass %.3f ms, the matrices %.3f ms), %u objects in view\n",
			NUM_OBJECT_SLOTS, 1000.0 * theTime, 1000.0 * thePassTime, 1000.0 * (theTime - thePassTime), theTotal);

		//	each row alone
		theRowsTime = 0.0;
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		{
			(void) CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theView, 1600.0, 900.0, 1.0, 0.05, gObjects, DE_SITTER_MAX_OBJECTS, &theCapped);
			theStart = Now();
			for (v = 0; v < theRuns; v++)
				theNum = CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theView, 1600.0, 900.0, 1.0, 0.05, gObjects, DE_SITTER_MAX_OBJECTS, &theCapped);
			theTime = (Now() - theStart) / theRuns;
			theRowsTime += theTime;
			printf("      row %2u alone:  %7.3f ms, %5u objects in view%s\n", s, 1000.0 * theTime, theNum, theCapped ? " (the list is full)" : "");
		}
		printf("      the rows one at a time:  %7.3f ms in all\n", 1000.0 * theRowsTime);
	}
	ApplySetting(md, &gSettings[0]);
}


//	------------------------------------------------------------------
//	Parts 2 to 5 for one space
//	------------------------------------------------------------------

static void TestSpace(const char *aPath, double aBuildRadius, uint64_t aSeed)
{
	ModelData		*md;
	Matrix			theView;
	uint64_t		theState = aSeed;
	unsigned int	s, v, t, theMode, theNumObservers, theFailuresBefore;
	const char		*theName = SpaceName(aPath);
	double			theTrim, theLargest;
	Tally			theTally;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	theTrim = ChooseTrim(md, 1500);
	SetDepthTrim(md, theTrim);
	{
		Matrix	theIdentity;
		MatrixIdentity(&theIdentity);
		printf("2. %s:  %u tiles, outradius %.4f, %u faces, %u vertex classes;  drawn to depth %.2f of %.2f, which counts %u tiles from the basepoint\n",
			theName, md->itsHoneycomb->itsNumCells, DirichletDomainOutradius(md->itsDirichletDomain),
			md->itsNumFaceCenters, md->itsNumVertexClasses, EffectiveHorizonRadius(md), aBuildRadius,
			TilesWithin(md, &theIdentity, TileLimit(md)));
	}

	for (theMode = 0; theMode < 3; theMode++)
	{
		//	mode 0:  the same points in every tile, no variety, every tile full
		//	mode 1:  each tile its own points, variety, every tile full
		//	mode 2:  as mode 1, with some tiles empty and the numbers per tile varying
		FillEveryTile(md);
		ShowAllRows(md, theMode >= 1, theMode >= 1);
		if (theMode == 2)
			LeaveSomeTilesEmpty(md);
		printf("  mode %u (%s), vertex ownership %s, fill %s\n", theMode,
			theMode == 0 ? "the same points in every tile" : theMode == 1 ? "each tile its own points, variety" : "as mode 1, some tiles empty, numbers varying",
			md->itsVertexOwnership != NULL ? "yes" : "no (manifold)", TileFillActive(md) ? "active" : "off");
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			if (VarietyActive(md, (ObjectSlot) s))
			{
				unsigned int	e;
				theLargest = LargestVarietySize(md, (ObjectSlot) s);
				for (e = 0; e < VARIETY_POOL_SIZE; e++)
					CHECK((double) md->itsVariety[s][e].itsSize <= theLargest, "%s row %u:  entry %u is larger (%g) than the largest size, %g",
						theName, s, e, (double) md->itsVariety[s][e].itsSize, theLargest);
			}
		printf("    setting                                                               shown      kept   limit  unseen  inside  either way\n");
		for (t = 0; t < NUM_SETTINGS; t++)
		{
			ApplySetting(md, &gSettings[t]);
			memset(&theTally, 0, sizeof(theTally));
			theFailuresBefore = gFailures;
			//	the basepoint, a place near the corner of the tile, and (for the first settings) more
			theNumObservers = (t < 4 || t == 9 ? 5 : 2);
			for (v = 0; v < theNumObservers; v++)
			{
				if (v == 1)
					SetObserverAtVertex(md, 0, &theView);
				else if (v == 4)
					SetObserverAtVertex(md, 1, &theView);
				else
					SetObserver(md, &theState, (v == 0 ? 0.0 : 0.6 * DirichletDomainOutradius(md->itsDirichletDomain)), &theView);
				if (v & 1)	//	a mirror-reversed view now and then
					theView.itsParity = (theView.itsParity == ImagePositive ? ImageNegative : ImagePositive);
				for (s = 0; s < NUM_OBJECT_SLOTS; s++)
					CompareWithPlainCount(md, theName, (ObjectSlot) s, &theView, gSettings[t].itsKleinRadius, &theTally);
			}
			printf("    %-68s %9.0f %9.0f %7.0f %7.0f %7.0f %6.0f%s\n", gSettings[t].itsName,
				theTally.itsShown, theTally.itsKept, theTally.itsLimit, theTally.itsUnseen, theTally.itsInside, theTally.itsBorderline,
				gFailures == theFailuresBefore ? "" : "   <-- FAILED");
			//	what each setting must do here
			if (t == 0)
				CHECK(theTally.itsKept == theTally.itsShown, "%s, %s:  kept %.0f of %.0f", theName, gSettings[t].itsName, theTally.itsKept, theTally.itsShown);
			if ((t >= 2 && t <= 6) || t == 9)
				CHECK(theTally.itsUnseen > 0.0, "%s, %s:  no object left out at the black end", theName, gSettings[t].itsName);
			if (t == 6)
				CHECK(theTally.itsInside > 0.0, "%s, %s:  no observer inside an object", theName, gSettings[t].itsName);
			if (t == 7 || t == 8)
				CHECK(theTally.itsUnseen == 0.0 && theTally.itsKept == theTally.itsShown, "%s, %s:  objects left out", theName, gSettings[t].itsName);
		}
	}
	ApplySetting(md, &gSettings[0]);

	//	the other parts, with each tile its own points, variety, and every tile full
	FillEveryTile(md);
	ShowAllRows(md, true, true);
	CHECK( ! TileFillActive(md), "the fill should be off again");
	TestFullList(md, theName, &theState);
	TestView(md, theName, &theState);
	SetDepthTrim(md, 0.0);
	TestTiming(md, theName, &theState);
	free(md);	//	(the tests leak the rest;  the process ends soon)
}


//	------------------------------------------------------------------
//	Objects kept in every row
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

static KeptRecord *GatherKeptObjects(ModelData *md, Matrix *aViewMatrix, double aCoshLimit, unsigned int *aNum)
{
	//	The objects that the collector keeps in every row with the current settings, in every
	//	direction, nearer than aCoshLimit, sorted by row and distance.  The caller frees them.
	KeptRecord		*theRecords;
	unsigned int	n = 0, s, i, k, theNum, theBound, theTotal = 0;
	bool			theCapped;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		theTotal += RowBound(md, (ObjectSlot) s, aViewMatrix);
	theRecords = (KeptRecord *) malloc((theTotal + 1) * sizeof(KeptRecord));
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		theBound = RowBound(md, (ObjectSlot) s, aViewMatrix) + 1;
		MakeRoom(theBound);
		theNum = CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), aViewMatrix,
					0.0, 0.0, 1.0, 0.0, gObjects, theBound, &theCapped);
		CHECK( ! theCapped, "row %u:  the list was full", s);
		for (i = 0; i < theNum && n <= theTotal; i++)
		{
			if ( ! (gObjects[i].itsCoshDistance < aCoshLimit) )
				continue;
			theRecords[n].itsRow	= s;
			theRecords[n].itsEntry	= gObjects[i].itsEntry;
			theRecords[n].itsCosh	= gObjects[i].itsCoshDistance;
			for (k = 0; k < 4; k++)
				theRecords[n].itsCenter[k] = gObjects[i].itsMatrix.m[3][k];
			n++;
		}
	}
	qsort(theRecords, n, sizeof(KeptRecord), CompareKeptRecords);
	*aNum = n;
	return theRecords;
}

static unsigned int FindKeptObjects(const KeptRecord *someRecords, unsigned int aNum, const KeptRecord *someOthers, unsigned int aNumOthers,
	double *aWorst, unsigned int *aNumUnused)
{
	//	How many of someRecords aren't among someOthers, at the same place, with the same row and entry?
	//	(Both are sorted by row and distance;  see MatchObjects() on why not one by one.)
	unsigned char	*theUsed = (unsigned char *) calloc(aNumOthers + 1, 1);
	unsigned int	i, j, k, lo = 0, theMissing = 0;
	double			c, theTolerance, theError;
	bool			theFound;

	*aWorst = 0.0;
	for (i = 0; i < aNum; i++)
	{
		c				= someRecords[i].itsCosh;
		theTolerance	= 1.0e-9 * c;
		while (lo < aNumOthers
		 && (someOthers[lo].itsRow < someRecords[i].itsRow
		  || (someOthers[lo].itsRow == someRecords[i].itsRow && someOthers[lo].itsCosh < c - theTolerance)))
			lo++;
		theFound = false;
		for (j = lo; j < aNumOthers && someOthers[j].itsRow == someRecords[i].itsRow && someOthers[j].itsCosh <= c + theTolerance && ! theFound; j++)
		{
			if (theUsed[j] || someOthers[j].itsEntry != someRecords[i].itsEntry)
				continue;
			theError = 0.0;
			for (k = 0; k < 4; k++)
				theError = fmax(theError, fabs(someOthers[j].itsCenter[k] - someRecords[i].itsCenter[k]) / c);
			if (theError < 1.0e-9)
			{
				theFound	= true;
				theUsed[j]	= 1;
				*aWorst		= fmax(*aWorst, theError);
			}
		}
		if ( ! theFound )
			theMissing++;
	}
	*aNumUnused = 0;
	for (j = 0; j < aNumOthers; j++)
		if ( ! theUsed[j] )
			(*aNumUnused)++;
	free(theUsed);
	return theMissing;
}

static void ShowLightRows(ModelData *md)
{
	//	For the plain count on the large tilings:  the tiles' centers, and two rows of several per
	//	tile, one at each tile's own point with variety, the other at two points of its own, the same
	//	in every tile, with sizes that vary.  No faces or vertices, which part 2 and the tests with
	//	the full tiling cover.
	unsigned int	s;

	FillEveryTile(md);
	SetObjectShown(md, ObjectSlotCenter, true);
	SetObjectShown(md, ObjectSlotFace, false);
	SetObjectShown(md, ObjectSlotVertex, false);
	SetNumSeveralKinds(md, 2);
	SetObjectShown(md, ObjectSlotSeveral, true);
	SetObjectShown(md, ObjectSlotSeveral2, true);
	SetOwnPoints(md, ObjectSlotSeveral2, true);
	SetObjectCount(md, ObjectSlotSeveral, 1);
	SetObjectCount(md, ObjectSlotSeveral2, 2);
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, true);
	SetObjectDifferentPerTile(md, ObjectSlotSeveral2, false);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		SetRowOrientation(md, (ObjectSlot) s, OrientationRandom);
		SetRowSize(md, (ObjectSlot) s, (s == ObjectSlotCenter ? SizeNone : SizeRandom), 0.3, 0.0);
		SetRowOwnObjects(md, (ObjectSlot) s, false);
	}
	RefreshAllScatterPoints(md);
	RefreshAllVariety(md);
}

static void CompareFarObjects(ModelData *md, const char *aName, Matrix *aViewMatrix, const char *aWhat)
{
	//	The collector against the plain count, out to the tiling's drawing depth, in every row that
	//	fits the test's budget:  with every object, with the limit at z = 255, with the black end
	//	half a unit short of the drawing depth, and with both the limit and the black end near it.
	//	The objects there are small:  near the horizon an object keeps a point nearer than the
	//	black end at z_max whenever its Klein radius times its size exceeds 1/(1 + z_max)
	//	(cos(χ − α) tends to sin α), and the tests above take the larger ones.
	Setting			theSettings[4];
	unsigned int	t, s, theFailuresBefore, theNumRows = 0, theNumSkipped = 0;
	double			theDepth = EffectiveHorizonRadius(md);
	Tally			theTally;

	theSettings[0] = gSettings[0];
	theSettings[1] = gSettings[1];
	theSettings[2] = (Setting) {"black half a unit short of the drawing depth, Klein radius 0.001", false, true,
								RedshiftColoringSpectrum, DistanceLawDeSitter, cosh(theDepth - 0.5) - 1.0, 0.001};
	theSettings[3] = (Setting) {"limit at z = 255 and black beyond z = 200, Klein radius 0.0005", true, true,
								RedshiftColoringRedBlue, DistanceLawDeSitter, 200.0, 0.0005};
	printf("    %s, out to depth %.2f (the limit at z = 255 lies at d = %.2f):\n", aWhat, theDepth, acosh(OWN_LIMIT_COSH));
	printf("    setting                                                               shown      kept   limit  unseen  inside  either way\n");
	for (t = 0; t < 4; t++)
	{
		ApplySetting(md, &theSettings[t]);
		memset(&theTally, 0, sizeof(theTally));
		theFailuresBefore = gFailures;
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		{
			if ( ! md->itsObjects[s].itsShown && ! (s == ObjectSlotCenter || s == ObjectSlotFace || s == ObjectSlotVertex) )
				continue;
			if (RowBound(md, (ObjectSlot) s, aViewMatrix) > OBJECT_BUDGET)
			{
				if (t == 0)
					theNumSkipped++;
				continue;
			}
			if (t == 0)
				theNumRows++;
			CompareWithPlainCount(md, aName, (ObjectSlot) s, aViewMatrix, theSettings[t].itsKleinRadius, &theTally);
		}
		printf("    %-68s %9.0f %9.0f %7.0f %7.0f %7.0f %6.0f%s\n", theSettings[t].itsName,
			theTally.itsShown, theTally.itsKept, theTally.itsLimit, theTally.itsUnseen, theTally.itsInside, theTally.itsBorderline,
			gFailures == theFailuresBefore ? "" : "   <-- FAILED");
		if (t == 1 || t == 3)
			CHECK(theDepth + DirichletDomainOutradius(md->itsDirichletDomain) < acosh(OWN_LIMIT_COSH) || theTally.itsLimit > 0.0,
				"%s:  the limit at z = 255 left nothing out", aName);
		if (t == 2)
			CHECK(theTally.itsUnseen > 0.0, "%s:  the black end left nothing out", aName);
	}
	printf("    (%u rows compared", theNumRows);
	if (theNumSkipped > 0)
		printf(";  %u with more objects than the test's budget, which the tests with fewer tiles cover", theNumSkipped);
	printf(")\n");
	ApplySetting(md, &gSettings[0]);
}


//	------------------------------------------------------------------
//	6.  A telescope tiling keeps the same objects
//	------------------------------------------------------------------

static void TestTelescope(const char *aPath, double aBuildRadius, double aConeDepth, double aConeHalfAngle, uint64_t aSeed)
{
	//	A tile shows the same objects in every tiling that holds it:  its fill and its points come
	//	from the tile alone (see TileHash()).  The telescope tiling holds the ball of tiles that the
	//	full tiling holds (out to the build radius plus 1, for build radii up to 5) and a cone of
	//	tiles beyond it.  For one observer:
	//	(a)	out to the distance to which the ball is sure to hold every object,
	//		(build radius) + 1 - (outradius) - (the observer's distance from the basepoint),
	//		and no farther than 2.5, the two tilings must keep the same objects at the same places
	//		in every row;
	//	(b)	on the telescope tiling the collector must keep exactly the plain count's objects
	//		out to the cone's depth, where the limit at z = 255 cuts.
	KeptRecord		*theFull, *theTelescope;
	ModelData		*md;
	const char		*theName = SpaceName(aPath);
	uint64_t		theState = aSeed;
	Matrix			theView;
	double			theOutradius, theObserverDistance, theReach, theWorst = 0.0;
	unsigned int	theNumFull, theNumTelescope, theNumFullTiles, theMissing, theUnused;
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
	if (theReach > 2.5)
		theReach = 2.5;
	theReach			-= 1.0e-6;	//	a margin for rounding
	theNumFullTiles		= md->itsHoneycomb->itsNumCells;
	SetDepthTrim(md, theReach);
	theFull				= GatherKeptObjects(md, &theView, cosh(theReach), &theNumFull);
	SetDepthTrim(md, 0.0);

	theErrorText = BuildTelescopeTiling(md, aConeDepth, aConeHalfAngle);
	CHECK(theErrorText == NULL, "%s:  the telescope tiling wasn't built", theName);
	if (theErrorText != NULL) { free(theFull); free(md); return; }
	MatrixGeometricInverse(&md->itsUserBodyPlacement, &theView);
	printf("6. %s:  full tiling built to %.1f, %u tiles;  telescope tiling to %.1f with half-angle %.2f, %u tiles, drawing depth %.2f;  observer %.3f from the basepoint\n",
		theName, aBuildRadius, theNumFullTiles, aConeDepth, aConeHalfAngle, md->itsHoneycomb->itsNumCells,
		EffectiveHorizonRadius(md), theObserverDistance);

	//	(a)
	SetDepthTrim(md, theReach);
	theTelescope = GatherKeptObjects(md, &theView, cosh(theReach), &theNumTelescope);
	SetDepthTrim(md, 0.0);
	theMissing = FindKeptObjects(theFull, theNumFull, theTelescope, theNumTelescope, &theWorst, &theUnused);
	CHECK(theMissing == 0 && theUnused == 0, "%s:  within %.3f the full tiling keeps %u objects and the telescope tiling %u;  %u of the first and %u of the second have no match",
		theName, theReach, theNumFull, theNumTelescope, theMissing, theUnused);
	CHECK(theNumFull >= 1000, "%s:  only %u objects to compare", theName, theNumFull);
	printf("    (a) within d = %.3f of the observer the full tiling keeps %u objects in its rows and the telescope tiling %u:  %s (places agree to %.1e)\n",
		theReach, theNumFull, theNumTelescope, (theMissing == 0 && theUnused == 0) ? "the same objects" : "NOT THE SAME OBJECTS", theWorst);
	free(theFull);
	free(theTelescope);

	//	(b)
	ShowLightRows(md);
	printf("    (b) the plain count on the telescope tiling, %u tiles within reach,", TilesWithin(md, &theView, TileLimit(md)));
	CompareFarObjects(md, theName, &theView, "the tiles' centers and two rows of one or two a tile");
	free(md);
}


//	------------------------------------------------------------------
//	7.  The deep tiling keeps the same objects
//	------------------------------------------------------------------

//	the view's size in pixels, which the renderer sets when it draws
#define DEEP_VIEW_WIDTH		1600.0
#define DEEP_VIEW_HEIGHT	1000.0

static void TestDeepTiling(const char *aPath, double aBuildRadius, double aFieldOfView, bool aSomeTilesEmpty, uint64_t aSeed)
{
	//	With "Draw deeper as the view narrows" on, the program builds a deep tiling once a narrow
	//	view has been still:  the full tiling's tiles and, after them, a horn of tiles that lie
	//	beyond the full tiling around the line of sight (see InstallHornTiling()).  A large horn
	//	comes in two stages, the second replacing the first.  The full tiling comes back when the
	//	horn is of no more use (see RestoreFullTiling()).  The steps here are the window
	//	controller's.  For one observer:
	//	(a)	out to the distance to which the full tiling is sure to hold every object,
	//		(the full tiling's radius) - (outradius) - (the observer's distance from the basepoint),
	//		and no farther than the full tiling's drawing depth or 2.5, the deep tiling must keep
	//		the full tiling's objects at the same places in every row, and no others;
	//	(b)	on the deep tiling the collector must keep exactly the plain count's objects,
	//		out to the deep tiling's drawing depth, in every row that fits the test's budget;
	//	(c)	with the full tiling back, the collector must keep exactly what it kept before.
	KeptRecord		*theFull, *theDeep, *theBack;
	ModelData		*md;
	const char		*theName = SpaceName(aPath);
	uint64_t		theState = aSeed;
	Matrix			theView;
	HornShape		theHorn;
	HornBuildInputs	*theInputs = NULL;
	Honeycomb		*theHornTiles = NULL;
	ErrorText		theErrorText;
	double			theOutradius, theObserverDistance, theReach, theFullDepth, theDeepDepth, theWorst = 0.0, theStart, theFirstTime, theLaterTime;
	unsigned int	theNumFull, theNumDeep, theNumBack, theNumFullTiles, theStage = 0, theNumStages = 0,
					theNumBuilds, theMissing, theUnused, theNumChanged = 0, i, k, s, theNum = 0, theCount;
	bool			theCapped;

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
	CHECK( ! md->itsHornInstalled, "%s:  a deep tiling before any was built", theName);
	theFullDepth	= EffectiveHorizonRadius(md);
	theReach		= FullTilingRadius(md) - theOutradius - theObserverDistance;
	if (theReach > theFullDepth)
		theReach = theFullDepth;
	if (theReach > 2.5)
		theReach = 2.5;
	theReach		-= 1.0e-6;	//	a margin for rounding
	theNumFullTiles	= md->itsHoneycomb->itsNumCells;
	SetDepthTrim(md, theReach);
	theFull			= GatherKeptObjects(md, &theView, HUGE_VAL, &theNumFull);
	SetDepthTrim(md, 0.0);
	CHECK(EffectiveHorizonRadius(md) == theFullDepth, "%s:  the drawing depth didn't come back", theName);
	printf("7. %s, %s:  full tiling built to %.1f, %u tiles, drawing depth %.2f;  observer %.3f from the basepoint;  field of view %g degrees\n",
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
		CHECK(theErrorText == NULL && theHornTiles != NULL, "%s:  stage %u of the horn wasn't built", theName, theStage);
		if (theErrorText != NULL || theHornTiles == NULL)
			break;
		CHECK(HornBuildServesView(md, &theHorn, &md->itsUserBodyPlacement, DEEP_VIEW_WIDTH, DEEP_VIEW_HEIGHT),
			"%s:  the horn doesn't serve the view it was built for", theName);
		printf("   stage %u of %u:  a horn to depth %.2f, %u tiles beyond the full tiling\n",
			theStage, theNumStages, theHorn.itsMaxDepth, theHornTiles->itsNumCells);
		InstallHornTiling(md, &theHornTiles, &theHorn, &md->itsUserBodyPlacement);
	}
	CHECK(theStage == 0, "%s:  the deep tiling took more than two stages", theName);
	CHECK(md->itsHornInstalled, "%s:  no deep tiling", theName);
	if ( ! md->itsHornInstalled ) { free(theFull); free(md); return; }
	theDeepDepth = EffectiveHorizonRadius(md);
	printf("   deep tiling:  %u tiles, drawing depth %.2f\n", md->itsHoneycomb->itsNumCells, theDeepDepth);
	CHECK(theDeepDepth > theFullDepth, "%s:  the deep tiling draws no deeper (%.3f) than the full tiling (%.3f)",
		theName, theDeepDepth, theFullDepth);

	//	How long does a frame take on the deep tiling, the first one and the next?  (Every row, as
	//	the renderer asks:  in the view, at most DE_SITTER_MAX_OBJECTS objects a row.)
	MakeRoom(DE_SITTER_MAX_OBJECTS);
	for (k = 0; k < 2; k++)
	{
		theStart	= Now();
		theCount	= 0;
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		{
			theNum = CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theView,
						DEEP_VIEW_WIDTH, DEEP_VIEW_HEIGHT, 1.0 / tan(0.5 * aFieldOfView * PI / 180.0), 0.05, gObjects, DE_SITTER_MAX_OBJECTS, &theCapped);
			theCount += theNum;
		}
		if (k == 0)
			theFirstTime = Now() - theStart;
		else
			theLaterTime = Now() - theStart;
	}
	printf("   the objects in view of all the rows (%u) take %.1f ms in the first frame on the deep tiling, and %.1f ms in the next\n",
		theCount, 1000.0 * theFirstTime, 1000.0 * theLaterTime);

	//	(a)
	SetDepthTrim(md, theReach);
	theDeep = GatherKeptObjects(md, &theView, HUGE_VAL, &theNumDeep);
	SetDepthTrim(md, 0.0);
	theMissing = FindKeptObjects(theFull, theNumFull, theDeep, theNumDeep, &theWorst, &theUnused);
	CHECK(theMissing == 0 && theUnused == 0, "%s:  within %.3f the full tiling keeps %u objects and the deep tiling %u;  %u of the first and %u of the second have no match",
		theName, theReach, theNumFull, theNumDeep, theMissing, theUnused);
	CHECK(theNumFull >= 200, "%s:  only %u objects within %.3f to compare", theName, theNumFull, theReach);
	printf("    (a) drawn to depth %.3f, the full tiling keeps %u objects in its rows and the deep tiling %u:  %s (places agree to %.1e)\n",
		theReach, theNumFull, theNumDeep, (theMissing == 0 && theUnused == 0) ? "the same objects" : "NOT THE SAME OBJECTS", theWorst);
	free(theDeep);

	//	(b)
	printf("    (b) the plain count on the deep tiling, %u tiles within reach,", TilesWithin(md, &theView, TileLimit(md)));
	CompareFarObjects(md, theName, &theView, "every row");

	//	(c)  "Draw deeper as the view narrows" goes off, and the full tiling comes back
	SetAutoDepthFlag(md, false);
	CHECK(HornShouldGiveWay(md), "%s:  the deep tiling should give way", theName);
	RestoreFullTiling(md);
	CHECK( ! md->itsHornInstalled && md->itsHoneycomb->itsNumCells == theNumFullTiles,
		"%s:  the full tiling didn't come back as it was", theName);
	SetAutoDepthFlag(md, true);
	CHECK(EffectiveHorizonRadius(md) == theFullDepth, "%s:  the drawing depth didn't come back as it was", theName);
	SetDepthTrim(md, theReach);
	theBack = GatherKeptObjects(md, &theView, HUGE_VAL, &theNumBack);
	SetDepthTrim(md, 0.0);
	CHECK(theNumBack == theNumFull, "%s:  with the full tiling back the collector keeps %u objects, before %u", theName, theNumBack, theNumFull);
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
	CHECK(theNumChanged == 0, "%s:  with the full tiling back %u objects differ from before", theName, theNumChanged);
	printf("    (c) with the full tiling back:  %u objects, %s\n", theNumBack,
		(theNumBack == theNumFull && theNumChanged == 0) ? "the same as before in every digit" : "NOT THE SAME AS BEFORE");
	free(theFull);
	free(theBack);
	free(md);
}


//	------------------------------------------------------------------
//	8.  Rows of more than 64 objects a tile (added December 2026, version 6.3)
//	------------------------------------------------------------------

//	8a.  The numbers per tile with the view off and on.  From version 6.3.12 a row may ask
//	for up to 1,024 in every view of every space, and the rows that share the points 1,024
//	together (version 6.3:  1,024 only in the de Sitter view of a hyperbolic space, 64 in the
//	others).  So the numbers no longer change when the view goes off or on;  the views that
//	draw on the GPU keep the rows within a frame budget instead (see test 20).  Numbers of
//	64 or fewer that vary from tile to tile keep 6.2's limit of 64.  With the view on, the
//	shared rows' points in a tile are all different, up to the pool's 1,024.

static void SetSeveralRowsOnly(ModelData *md, unsigned int aNumRows)
{
	//	every tile full, no trends, no scatter;  only the first aNumRows rows several per tile
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		SetFillPercent(md, (ObjectSlot) s, 100.0);
		SetFillTrend(md, (ObjectSlot) s, TrendNone);
		SetCountTrend(md, (ObjectSlot) s, TrendNone);
		SetCountScatter(md, (ObjectSlot) s, ScatterNone);
		SetFillTiles(md, (ObjectSlot) s, FILL_TILES_SHARED);
	}
	SetObjectShown(md, ObjectSlotCenter, false);
	SetObjectShown(md, ObjectSlotFace, false);
	SetObjectShown(md, ObjectSlotVertex, false);
	SetNumSeveralKinds(md, aNumRows);
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + aNumRows; s++)
	{
		if (s > ObjectSlotSeveral)
			SetOwnPoints(md, (ObjectSlot) s, false);
		SetObjectShown(md, (ObjectSlot) s, true);
		SetObjectCount(md, (ObjectSlot) s, 1);
	}
}

static unsigned int CoincidentObjects(DeSitterObject *someObjects, unsigned int aNumObjects)
{
	//	How many pairs of objects sit at the same place?  (Two objects at one place have
	//	the same distance, so after sorting by distance they are neighbors, or nearly.)
	unsigned int	i, j, k, theCount = 0;
	double			theDifference;

	qsort(someObjects, aNumObjects, sizeof(DeSitterObject), CompareObjectsByCosh);
	for (i = 0; i < aNumObjects; i++)
		for (j = i + 1; j < aNumObjects && someObjects[j].itsCoshDistance - someObjects[i].itsCoshDistance < 1.0e-9 * someObjects[i].itsCoshDistance; j++)
		{
			theDifference = 0.0;
			for (k = 0; k < 4; k++)
				theDifference += fabs(someObjects[i].itsMatrix.m[3][k] - someObjects[j].itsMatrix.m[3][k]);
			if (theDifference < 1.0e-9 * someObjects[i].itsCoshDistance)
				theCount++;
		}
	return theCount;
}

static double MeanTileCount(ModelData *md, ObjectSlot aSlot, unsigned int *aLargest, unsigned int *aNumTiles)
{
	//	The mean of the row's numbers in the tiles that show some, the largest, and how many tiles show some.
	Honeycomb		*theHoneycomb = md->itsHoneycomb;
	unsigned int	i, n, theTiles = 0;
	double			theSum = 0.0;

	*aLargest = 0;
	RefreshTileFill(md);
	for (i = 0; i < theHoneycomb->itsNumCells; i++)
	{
		n = CellSeveralCount(theHoneycomb, i, aSlot - ObjectSlotSeveral);
		if (n == 0)
			continue;
		theSum += n;
		theTiles++;
		if (n > *aLargest)
			*aLargest = n;
	}
	*aNumTiles = theTiles;
	return (theTiles > 0 ? theSum / theTiles : 0.0);
}

static void TestDenseCounts(ModelData *md, const char *aName)
{
	unsigned int	theNum1, theNum2, theCoincident, theCapVaryOff, theCapVaryOn, theCapOff, theCapOn,
					theLargestOff, theLargestOn, theTilesOff, theTilesOn, theBound;
	double			theMeanOff, theMeanOn;
	uint64_t		theState = 5551212u;
	Matrix			theView;
	bool			theCapped, theAdded;

	printf("8a. %s:  the numbers per tile with the de Sitter view off and on\n", aName);
	SetDeSitterView(md, false);
	SetSeveralRowsOnly(md, 1);
	SetObjectEvenlySpread(md, ObjectSlotSeveral, false);
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, false);

	//	one row
	SetObjectCount(md, ObjectSlotSeveral, 1024);
	CHECK(DenseRowsAllowed(md) && SeveralLimit(md) == 1024, "view off:  the limit is %u, not 1024", SeveralLimit(md));
	CHECK(md->itsObjects[ObjectSlotSeveral].itsCount == 1024 && SeveralCount(md, ObjectSlotSeveral) == 1024
	   && SeveralTotal(md) == 1024 && md->itsNumScatterPoints[ObjectSlotSeveral] == 1024,
		"view off:  a row asking for 1024 has %u, draws %u, %u in all, %u points (1024 each expected)",
		md->itsObjects[ObjectSlotSeveral].itsCount, SeveralCount(md, ObjectSlotSeveral), SeveralTotal(md),
		md->itsNumScatterPoints[ObjectSlotSeveral]);
	SetDeSitterView(md, true);
	CHECK(DenseRowsAllowed(md) && SeveralLimit(md) == 1024, "view on:  the limit is %u", SeveralLimit(md));
	CHECK(SeveralRoom(md, ObjectSlotSeveral) == 1024, "view on:  room %u, not 1024", SeveralRoom(md, ObjectSlotSeveral));
	SetObjectCount(md, ObjectSlotSeveral, 1024);
	CHECK(md->itsObjects[ObjectSlotSeveral].itsCount == 1024 && SeveralCount(md, ObjectSlotSeveral) == 1024
	   && SeveralTotal(md) == 1024 && md->itsNumScatterPoints[ObjectSlotSeveral] == 1024,
		"view on:  a row of 1024 has %u, draws %u, %u in all, %u points", md->itsObjects[ObjectSlotSeveral].itsCount,
		SeveralCount(md, ObjectSlotSeveral), SeveralTotal(md), md->itsNumScatterPoints[ObjectSlotSeveral]);
	SetDeSitterView(md, false);
	CHECK(md->itsObjects[ObjectSlotSeveral].itsCount == 1024 && SeveralCount(md, ObjectSlotSeveral) == 1024
	   && SeveralTotal(md) == 1024 && md->itsNumScatterPoints[ObjectSlotSeveral] == 1024,
		"view off again:  the row keeps %u, draws %u, %u in all, %u points (1024 each expected)", md->itsObjects[ObjectSlotSeveral].itsCount,
		SeveralCount(md, ObjectSlotSeveral), SeveralTotal(md), md->itsNumScatterPoints[ObjectSlotSeveral]);
	SetDeSitterView(md, true);
	CHECK(SeveralCount(md, ObjectSlotSeveral) == 1024 && md->itsNumScatterPoints[ObjectSlotSeveral] == 1024,
		"view on again:  draws %u, %u points", SeveralCount(md, ObjectSlotSeveral), md->itsNumScatterPoints[ObjectSlotSeveral]);

	//	numbers that vary from tile to tile (uniform scatter, from 0 to twice the number):  with the view
	//	off or on, a tile shows the smaller of 1024 and 2048 u for u uniform from 0 to 1, 768 on average
	//	(standard deviation 331), the same numbers in the same tiles
	SetCountScatter(md, ObjectSlotSeveral, ScatterUniform);
	SetDeSitterView(md, false);
	theMeanOff = MeanTileCount(md, ObjectSlotSeveral, &theLargestOff, &theTilesOff);
	SetDeSitterView(md, true);
	theMeanOn = MeanTileCount(md, ObjectSlotSeveral, &theLargestOn, &theTilesOn);
	printf("    a row of 1024 a tile, uniform scatter:  the view off shows %.1f a tile on average, at most %u;  on, %.1f, at most %u (768 and 1024 expected);  %u and %u tiles\n",
		theMeanOff, theLargestOff, theMeanOn, theLargestOn, theTilesOff, theTilesOn);
	CHECK(theTilesOff == theTilesOn && theMeanOff == theMeanOn && theLargestOff == theLargestOn,
		"view off:  the tiles show %.1f on average, at most %u, in %u tiles;  view on, %.1f, %u, %u (the same expected)",
		theMeanOff, theLargestOff, theTilesOff, theMeanOn, theLargestOn, theTilesOn);
	CHECK(theTilesOn > 100 && fabs(theMeanOn - 768.0) < 0.5 + 5.0 * 331.0 / sqrt(theTilesOn) && theLargestOn > 127 && theLargestOn <= 1024,
		"view on:  the tiles show %.1f on average, at most %u", theMeanOn, theLargestOn);
	SetCountScatter(md, ObjectSlotSeveral, ScatterNone);

	//	a second row:  points of its own when the shared ones hold 64 or more;  shared, the room that is left
	SetObjectCount(md, ObjectSlotSeveral, 1000);
	theAdded = AddSeveralKind(md);
	CHECK(theAdded && md->itsObjects[ObjectSlotSeveral2].itsOwnPoints, "the row added to 1000 shared objects has %s",
		theAdded ? "no points of its own" : "not been added");
	SetOwnPoints(md, ObjectSlotSeveral2, false);
	SetObjectCount(md, ObjectSlotSeveral2, 1024);
	CHECK(md->itsObjects[ObjectSlotSeveral2].itsCount == 24 && SeveralFirst(md, ObjectSlotSeveral2) == 1000 && SeveralTotal(md) == 1024,
		"view on:  the second shared row has %u, from %u, %u in all (24, 1000, 1024 expected)",
		md->itsObjects[ObjectSlotSeveral2].itsCount, SeveralFirst(md, ObjectSlotSeveral2), SeveralTotal(md));
	SetDeSitterView(md, false);
	CHECK(SeveralCount(md, ObjectSlotSeveral) == 1000 && SeveralCount(md, ObjectSlotSeveral2) == 24
	   && SeveralFirst(md, ObjectSlotSeveral2) == 1000 && SeveralTotal(md) == 1024 && SeveralRoom(md, ObjectSlotSeveral2) == 24,
		"view off:  the shared rows draw %u and %u, from %u, %u in all, room %u (1000, 24, 1000, 1024, 24 expected)",
		SeveralCount(md, ObjectSlotSeveral), SeveralCount(md, ObjectSlotSeveral2), SeveralFirst(md, ObjectSlotSeveral2),
		SeveralTotal(md), SeveralRoom(md, ObjectSlotSeveral2));
	SetDeSitterView(md, true);

	//	with points of its own, 1024 of its own
	SetOwnPoints(md, ObjectSlotSeveral2, true);
	SetObjectCount(md, ObjectSlotSeveral2, 1024);
	CHECK(md->itsObjects[ObjectSlotSeveral2].itsCount == 1024 && SeveralCount(md, ObjectSlotSeveral2) == 1024
	   && SeveralTotal(md) == 1000 && md->itsNumScatterPoints[ObjectSlotSeveral2] == 1024,
		"view on:  the row with its own points has %u, draws %u, shared %u, %u points",
		md->itsObjects[ObjectSlotSeveral2].itsCount, SeveralCount(md, ObjectSlotSeveral2), SeveralTotal(md),
		md->itsNumScatterPoints[ObjectSlotSeveral2]);
	SetDeSitterView(md, false);
	CHECK(SeveralCount(md, ObjectSlotSeveral) == 1000 && SeveralCount(md, ObjectSlotSeveral2) == 1024,
		"view off:  the rows draw %u and %u (1000 and 1024 expected)", SeveralCount(md, ObjectSlotSeveral), SeveralCount(md, ObjectSlotSeveral2));
	SetDeSitterView(md, true);

	//	Version 6.3.12:  a count written directly beyond the limit, as no setter and no saved setting
	//	writes it (the window clamps a saved count to 1024):  the views draw it cut to the limit of 1024,
	//	and FitSeveralKinds(), which follows the settings written directly, cuts it so;  the rows that
	//	share the points, written as 1024 each, keep 1024 together, taken from the last row, each
	//	keeping at least one (see FitSeveralCounts()).
	md->itsObjects[ObjectSlotSeveral2].itsCount = 5000;
	CHECK(SeveralCount(md, ObjectSlotSeveral2) == 1024 && SeveralCount(md, ObjectSlotSeveral) == 1000,
		"a row with its own points written as 5000:  the rows draw %u and %u (1000 and 1024 expected)",
		SeveralCount(md, ObjectSlotSeveral), SeveralCount(md, ObjectSlotSeveral2));
	FitSeveralKinds(md);
	RefreshAllScatterPoints(md);
	CHECK(md->itsObjects[ObjectSlotSeveral].itsCount == 1000 && md->itsObjects[ObjectSlotSeveral2].itsCount == 1024
	   && md->itsObjects[ObjectSlotSeveral2].itsOwnPoints && md->itsNumScatterPoints[ObjectSlotSeveral2] == 1024,
		"a row with its own points written as 5000:  after FitSeveralKinds() the rows have %u and %u, %u points of its own (1000, 1024, 1024 expected)",
		md->itsObjects[ObjectSlotSeveral].itsCount, md->itsObjects[ObjectSlotSeveral2].itsCount, md->itsNumScatterPoints[ObjectSlotSeveral2]);
	md->itsObjects[ObjectSlotSeveral2].itsOwnPoints	= false;
	md->itsObjects[ObjectSlotSeveral].itsCount		= 1024;
	md->itsObjects[ObjectSlotSeveral2].itsCount		= 1024;
	CHECK(SeveralCount(md, ObjectSlotSeveral) == 1023 && SeveralCount(md, ObjectSlotSeveral2) == 1 && SeveralTotal(md) == 1024,
		"two shared rows written as 1024 each:  they draw %u and %u, %u in all (1023, 1, 1024 expected)",
		SeveralCount(md, ObjectSlotSeveral), SeveralCount(md, ObjectSlotSeveral2), SeveralTotal(md));
	FitSeveralKinds(md);
	RefreshAllScatterPoints(md);
	CHECK(md->itsObjects[ObjectSlotSeveral].itsCount == 1023 && md->itsObjects[ObjectSlotSeveral2].itsCount == 1
	   && SeveralTotal(md) == 1024 && md->itsNumScatterPoints[ObjectSlotSeveral] == 1024,
		"two shared rows written as 1024 each:  after FitSeveralKinds() they have %u and %u, %u in all, %u points (1023, 1, 1024, 1024 expected)",
		md->itsObjects[ObjectSlotSeveral].itsCount, md->itsObjects[ObjectSlotSeveral2].itsCount, SeveralTotal(md),
		md->itsNumScatterPoints[ObjectSlotSeveral]);
	SetOwnPoints(md, ObjectSlotSeveral2, true);
	SetObjectCount(md, ObjectSlotSeveral, 1000);
	SetObjectCount(md, ObjectSlotSeveral2, 1024);

	//	numbers of 64 or fewer that vary from tile to tile:  the view on keeps 64 as the limit
	SetOwnPoints(md, ObjectSlotSeveral2, false);
	SetObjectCount(md, ObjectSlotSeveral, 40);
	SetObjectCount(md, ObjectSlotSeveral2, 20);
	SetCountScatter(md, ObjectSlotSeveral, ScatterExponential);
	theCapOn		= SeveralCap(md, ObjectSlotSeveral);
	theCapVaryOn	= SeveralCapTotal(md);
	SetDeSitterView(md, false);
	theCapOff		= SeveralCap(md, ObjectSlotSeveral);
	theCapVaryOff	= SeveralCapTotal(md);
	SetDeSitterView(md, true);
	CHECK(theCapOn == theCapOff && theCapVaryOn == theCapVaryOff && theCapVaryOn <= 64,
		"numbers of 64 or fewer that vary:  view on, the row may show %u and the rows %u;  view off, %u and %u",
		theCapOn, theCapVaryOn, theCapOff, theCapVaryOff);
	SetCountScatter(md, ObjectSlotSeveral, ScatterNone);

	//	different in each tile:  1000 + 24 objects of the shared rows, all at different points
	//	(drawn to depth 1.5, so that every object of the tiles drawn fits the list)
	SetObjectCount(md, ObjectSlotSeveral, 1000);
	SetObjectCount(md, ObjectSlotSeveral2, 1024);
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, true);
	RefreshAllScatterPoints(md);
	SetDepthTrim(md, 1.5);
	SetObserver(md, &theState, 0.6 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
	theBound = RowBound(md, ObjectSlotSeveral, &theView) + RowBound(md, ObjectSlotSeveral2, &theView) + 2;
	MakeRoom(theBound);
	theNum1 = CollectDeSitterObjects(md, ObjectSlotSeveral, ObjectsScattered, &theView, 0.0, 0.0, 1.0, 0.0,
				gObjects, theBound, &theCapped);
	CHECK( ! theCapped, "the first shared row:  the list was full");
	theNum2 = CollectDeSitterObjects(md, ObjectSlotSeveral2, ObjectsScattered, &theView, 0.0, 0.0, 1.0, 0.0,
				gObjects + theNum1, theBound - theNum1, &theCapped);
	CHECK( ! theCapped, "the second shared row:  the list was full");
	theCoincident = CoincidentObjects(gObjects, theNum1 + theNum2);
	printf("    rows of 1000 and 24 objects a tile, different in each tile, drawn to depth 1.5:  %u and %u objects kept, %u pairs at the same place\n",
		theNum1, theNum2, theCoincident);
	CHECK(theNum1 > 0 && theNum2 > 0 && theCoincident == 0, "the shared rows' objects:  %u pairs at the same place", theCoincident);
	SetDepthTrim(md, 0.0);
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, false);
	SetDeSitterView(md, false);
}

//	8b.  Evenly spread points, more than 64 (Mitchell's best candidate):  inside the Dirichlet
//	domain, the same each time for the same seed, and farther apart than random points, counting
//	the points' images in the neighboring tiles.

static void NearestDistances(MatrixList *somePairings, const Vector *somePoints, unsigned int aNumPoints,
	double *aSmallest, double *aMean)
{
	static Vector	theImages[1024 * 64];
	unsigned int	theNumImages = 0, i, j, t, theNumTransforms;
	double			c, theBest, theSum = 0.0;

	theNumTransforms = (somePairings != NULL ? somePairings->itsNumMatrices : 0);
	if (theNumTransforms > 63)
		theNumTransforms = 63;
	for (j = 0; j < aNumPoints; j++)
	{
		theImages[theNumImages++] = somePoints[j];
		for (t = 0; t < theNumTransforms; t++)
			VectorTimesMatrix((Vector *) &somePoints[j], &somePairings->itsMatrices[t], &theImages[theNumImages++]);
	}
	*aSmallest = 1.0e9;
	for (i = 0; i < aNumPoints; i++)
	{
		theBest = 1.0e9;
		for (j = 0; j < theNumImages; j++)
		{
			if (j == i * (theNumTransforms + 1))	//	the point itself
				continue;
			c = somePoints[i].v[3] * theImages[j].v[3] - somePoints[i].v[0] * theImages[j].v[0]
			  - somePoints[i].v[1] * theImages[j].v[1] - somePoints[i].v[2] * theImages[j].v[2];
			if (c < theBest)
				theBest = c;
		}
		theBest = acosh(fmax(theBest, 1.0));
		theSum += theBest;
		if (theBest < *aSmallest)
			*aSmallest = theBest;
	}
	*aMean = theSum / aNumPoints;
}

static void TestDensePoints(ModelData *md, const char *aName)
{
	static Vector	theSpread[1024], theAgain[1024], theRandom[1024];
	MatrixList		*thePairings;
	ErrorText		theError;
	unsigned int	i, theOutside = 0;
	double			theTime, theSmallest, theMean, theRandomSmallest, theRandomMean;

	printf("8b. %s:  1024 evenly spread points (the best of 12 random candidates each)\n", aName);
	theTime		= Now();
	theError	= MakeScatterPoints(md->itsDirichletDomain, md->itsSpaceType, 1024, true, 4242u, theSpread);
	theTime		= Now() - theTime;
	CHECK(theError == NULL, "%s:  no points", aName);
	if (theError != NULL)
		return;
	MakeScatterPoints(md->itsDirichletDomain, md->itsSpaceType, 1024, true, 4242u, theAgain);
	MakeScatterPoints(md->itsDirichletDomain, md->itsSpaceType, 1024, false, 4242u, theRandom);
	for (i = 0; i < 1024; i++)
		if ( ! DirichletDomainContainsPoint(md->itsDirichletDomain, &theSpread[i]) )
			theOutside++;
	thePairings = GetDirichletDomainFacePairings(md->itsDirichletDomain);
	NearestDistances(thePairings, theSpread, 1024, &theSmallest, &theMean);
	NearestDistances(thePairings, theRandom, 1024, &theRandomSmallest, &theRandomMean);
	FreeMatrixList(&thePairings);
	printf("    made in %.2f s;  %u outside the domain;  the nearest other point at least %.4f away (random points %.4f), on average %.4f (random %.4f)\n",
		theTime, theOutside, theSmallest, theRandomSmallest, theMean, theRandomMean);
	CHECK(theOutside == 0, "%s:  %u points outside the domain", aName, theOutside);
	CHECK(memcmp(theSpread, theAgain, sizeof(theSpread)) == 0, "%s:  not the same points for the same seed", aName);
	CHECK(theSmallest > 2.0 * theRandomSmallest, "%s:  the spread points come as close as %.4f (random points %.4f)", aName, theSmallest, theRandomSmallest);
	CHECK(theMean > 1.2 * theRandomMean, "%s:  the spread points are %.4f apart on average (random points %.4f)", aName, theMean, theRandomMean);
}

//	8c.  Rows of up to 1,024 objects a tile against the plain count (part 2's), which takes
//	every object of every tile straight from the definitions:  the same objects, in three ways
//	(one row the same in every tile;  rows different in each tile, shared and with points of
//	their own;  the same with some tiles empty and numbers per tile that vary, more than
//	the tile's 7-bit count holds), each with every object and with the black end.  Drawn to
//	depth 1.5, so that the plain count can take every object of every tile.  Then the time
//	that a frame takes for each row.  (Version 6.3.2:  and with a setting whose far tiles keep
//	a few of the largest objects of a row's variety, which the collector visits alone there,
//	lists cut between two objects of a tile;  see CheckTileCuts().)

//	With room for i objects, where the plain count's i-th and (i + 1)-th objects lie in one tile,
//	the collector must keep the first i that the plain count meets, so the order of a tile's
//	objects counts:  in a far tile, where only the largest objects of a row's variety are
//	visited, they must still come in their order in the tile (see SortIndices() in
//	CurvedSpacesDirichlet.c).  Tries up to aMaxCuts such places, the last first, which lie in
//	the farthest tiles, and returns how many it tried:  none if an object lies so near an edge
//	that rounding might decide it.
static unsigned int CheckTileCuts(ModelData *md, const char *aName, ObjectSlot aSlot, Matrix *aViewMatrix,
	double aKleinRadius, unsigned int aMaxCuts)
{
	ObjectLocation	theLocation = SlotDrawLocation(md, aSlot, true);
	unsigned int	theBound, theNumRefs, theNum, theUnmatched, i, theTried = 0;
	bool			theCapped;
	Tally			theTally;

	theBound = RowBound(md, aSlot, aViewMatrix);
	if (theBound > OBJECT_BUDGET)
		return 0;
	MakeRoom(theBound + 1);
	memset(&theTally, 0, sizeof(theTally));
	theNumRefs = PlainCount(md, aSlot, theLocation, aViewMatrix, aKleinRadius, gRefs, theBound + 1, &theTally);
	if (theTally.itsBorderline > 0.0 || theNumRefs < 2)
		return 0;
	for (i = theNumRefs - 1; i >= 1 && theTried < aMaxCuts; i--)
	{
		if (gRefs[i - 1].itsCell != gRefs[i].itsCell)
			continue;
		theTried++;
		theNum = CollectDeSitterObjects(md, aSlot, theLocation, aViewMatrix, 0.0, 0.0, 1.0, aKleinRadius, gObjects, i, &theCapped);
		CHECK(theNum == i && theCapped, "%s row %u, room for %u of %u:  %u objects, %s",
			aName, (unsigned) aSlot, i, theNumRefs, theNum, theCapped ? "said full" : "not said full");
		if (theNum != i)
			continue;
		memcpy(gRefs2, gRefs, i * sizeof(RefObject));
		qsort(gRefs2, i, sizeof(RefObject), CompareRefs);
		theUnmatched = MatchObjects(gObjects, theNum, gRefs2, i, gMatch, gUsed);
		CHECK(theUnmatched == 0, "%s row %u, room for %u of %u, cut between two objects of a tile:  %u objects aren't the first ones met",
			aName, (unsigned) aSlot, i, theNumRefs, theUnmatched);
	}
	return theTried;
}

static void SetDenseMode(ModelData *md, unsigned int aMode)
{
	SetSeveralRowsOnly(md, aMode == 0 ? 1 : 3);
	if (aMode == 0)
	{
		SetObjectEvenlySpread(md, ObjectSlotSeveral, true);
		SetObjectDifferentPerTile(md, ObjectSlotSeveral, false);
		SetObjectCount(md, ObjectSlotSeveral, 1024);
	}
	else
	{
		SetObjectDifferentPerTile(md, ObjectSlotSeveral, true);
		SetOwnPoints(md, ObjectSlotSeveral3, true);
		SetObjectDifferentPerTile(md, ObjectSlotSeveral3, false);
		SetObjectEvenlySpread(md, ObjectSlotSeveral3, true);
		SetObjectCount(md, ObjectSlotSeveral, 500);
		SetObjectCount(md, ObjectSlotSeveral2, 200);
		SetObjectCount(md, ObjectSlotSeveral3, aMode == 1 ? 1024 : 300);
		SetRowOrientation(md, ObjectSlotSeveral2, OrientationRandom);
		SetRowSize(md, ObjectSlotSeveral3, SizeRandom, 0.3, 0.0);
		if (aMode == 2)
		{
			SetFillPercent(md, ObjectSlotSeveral, 60.0);
			SetCountScatter(md, ObjectSlotSeveral, ScatterUniform);
			SetFillPercent(md, ObjectSlotSeveral3, 40.0);
			SetFillTiles(md, ObjectSlotSeveral3, FILL_TILES_OWN);
			SetCountScatter(md, ObjectSlotSeveral3, ScatterExponential);
		}
	}
	RefreshAllScatterPoints(md);
	RefreshAllVariety(md);
}

static void TestDenseAgainstPlain(const char *aPath, double aBuildRadius)
{
	static const char * const	theModes[3] = {"one row of 1024, the same evenly spread points in every tile",
										   "rows of 500 and 200 sharing points and 1024 with points of their own, different in each tile",
										   "the same with 60% and 40% of the tiles filled, numbers that vary, up to 824 and 1024"};
	//	Version 6.3.2:  a setting whose far tiles keep several of their largest objects, which the
	//	collector visits alone there (see CheckTileCuts()):  with Klein radius 0.05, as part 2's
	//	setting 9 has it, such a tile keeps one at most.
	static const Setting	theFarSetting = {"black beyond z = 0.3, Klein radius 0.1 (far tiles keep a few of their largest)",
												false, true, RedshiftColoringSpectrum, DistanceLawDeSitter, 0.3, 0.1};
	const Setting	*theSettings[3] = {&gSettings[0], &gSettings[3], &theFarSetting};
	ModelData		*md;
	const char		*theName = SpaceName(aPath);
	unsigned int	theMode, t, v, s, n, theLargest, theTiles, theFailuresBefore, theCuts;
	uint64_t		theState = 271828u;
	Matrix			theView;
	double			theTime, theFirst, theMean;
	bool			theCapped;
	Tally			theTally;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	SetDepthTrim(md, 1.5);
	printf("8c. %s, drawn to depth %.2f:  rows of up to 1024 a tile against the plain count\n", theName, EffectiveHorizonRadius(md));
	SetDeSitterView(md, true);
	for (theMode = 0; theMode < 3; theMode++)
	{
		SetDenseMode(md, theMode);
		printf("    %s (the rows may show %u, %u and %u in a tile)\n", theModes[theMode],
			SeveralCap(md, ObjectSlotSeveral), theMode > 0 ? SeveralCap(md, ObjectSlotSeveral2) : 0,
			theMode > 0 ? SeveralCap(md, ObjectSlotSeveral3) : 0);
		if (theMode == 2)
		{
			//	the first row's numbers, the smaller of 824 and 1000 u for u uniform from 0 to 1:
			//	484.5 on average (standard deviation 267) in the tiles that show some, more than 127 in many
			theMean = MeanTileCount(md, ObjectSlotSeveral, &theLargest, &theTiles);
			printf("      row 1's numbers per tile:  %.1f on average in the %u tiles that show some (484.5 expected), at most %u\n",
				theMean, theTiles, theLargest);
			CHECK(theTiles > 20 && fabs(theMean - 484.5) < 0.5 + 5.0 * 267.0 / sqrt(theTiles) && theLargest > 127 && theLargest <= 824,
				"%s:  row 1 shows %.1f a tile on average, at most %u", theName, theMean, theLargest);
		}
		for (t = 0; t < sizeof(theSettings)/sizeof(theSettings[0]); t++)
		{
			ApplySetting(md, theSettings[t]);
			memset(&theTally, 0, sizeof(theTally));
			theFailuresBefore = gFailures;
			theCuts = 0;
			for (v = 0; v < 2; v++)
			{
				SetObserver(md, &theState, 0.6 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
				for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + SeveralKindsPresent(md); s++)
				{
					if (v == 0 && t == 0)
					{
						//	the time of a frame, after the first, which prepares the lists
						MakeRoom(RowBound(md, (ObjectSlot) s, &theView) + 1);
						theFirst = Now();
						n = CollectDeSitterObjects(md, (ObjectSlot) s, ObjectsScattered, &theView, 0.0, 0.0, 1.0, 0.0, gObjects, gRoom, &theCapped);
						theFirst = Now() - theFirst;
						theTime = Now();
						n = CollectDeSitterObjects(md, (ObjectSlot) s, ObjectsScattered, &theView, 0.0, 0.0, 1.0, 0.0, gObjects, gRoom, &theCapped);
						theTime = Now() - theTime;
						printf("      row %u:  %u objects kept in the whole sky;  the first frame took %.1f ms, the next %.2f ms\n",
							s - ObjectSlotSeveral + 1, n, 1000.0 * theFirst, 1000.0 * theTime);
					}
					CompareWithPlainCount(md, theName, (ObjectSlot) s, &theView, theSettings[t]->itsKleinRadius, &theTally);
					if (t == 2)	//	version 6.3.2:  the far tiles' order
						theCuts += CheckTileCuts(md, theName, (ObjectSlot) s, &theView, theSettings[t]->itsKleinRadius, 6);
				}
			}
			printf("      %s, two observers:  %.0f objects shown, %.0f kept, %.0f left out at the black end, %.0f either way",
				theSettings[t]->itsName, theTally.itsShown, theTally.itsKept, theTally.itsUnseen, theTally.itsBorderline);
			if (t == 2)
				printf(";  %u lists cut between two objects of a tile", theCuts);
			printf("%s\n", gFailures == theFailuresBefore ? "" : "   <-- FAILED");
			if (t == 0)
				CHECK(theTally.itsKept == theTally.itsShown && theTally.itsShown > 0.0, "%s, %s:  kept %.0f of %.0f",
					theName, theModes[theMode], theTally.itsKept, theTally.itsShown);
			else
				CHECK(theTally.itsUnseen > 0.0, "%s, %s:  nothing left out at the black end", theName, theModes[theMode]);
			if (t == 2)
				CHECK(theCuts > 0, "%s, %s:  no list was cut between two objects of a tile", theName, theModes[theMode]);
		}
	}
	ApplySetting(md, &gSettings[0]);
	free(md);
}

static void TestDenseRows(const char *aPath, double aBuildRadius)
{
	ModelData		*md;
	const char		*theName = SpaceName(aPath);

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	TestDenseCounts(md, theName);
	free(md);
	TestDenseAgainstPlain(aPath, aBuildRadius - 1.0);
}

static void TestSpreadPoints(const char *aPath)
{
	ModelData		*md;
	const char		*theName = SpaceName(aPath);

	md = LoadSpace(aPath, 1.0);	//	the Dirichlet domain is all it needs
	if (md == NULL) { gFailures++; return; }
	TestDensePoints(md, theName);
	free(md);
}

//	------------------------------------------------------------------
//	9.  All the rows in one pass (version 6.3.4)
//	------------------------------------------------------------------

static unsigned int ListDifferences(
	const DeSitterObject	*someObjects,
	unsigned int			aNum,
	bool					aCappedFlag,
	const DeSitterObject	*someOthers,
	unsigned int			aNumOthers,
	bool					anOtherCappedFlag)
{
	//	0 when the two lists are the same:  as many objects, in the same order, with the same
	//	distances, entries and matrices (their entries and parities:  a Matrix ends in padding
	//	bytes, which no one sets), and the same answer to whether objects were left out.
	unsigned int	i,
					theDifferences = 0;

	if (aNum != aNumOthers || aCappedFlag != anOtherCappedFlag)
		return 1 + (aNum > aNumOthers ? aNum - aNumOthers : aNumOthers - aNum);
	for (i = 0; i < aNum; i++)
		if (someObjects[i].itsCoshDistance != someOthers[i].itsCoshDistance
		 || someObjects[i].itsEntry != someOthers[i].itsEntry
		 || memcmp(someObjects[i].itsMatrix.m, someOthers[i].itsMatrix.m, sizeof(someObjects[i].itsMatrix.m)) != 0
		 || someObjects[i].itsMatrix.itsParity != someOthers[i].itsMatrix.itsParity)
		{
			theDifferences++;
		}
	return theDifferences;
}

typedef struct
{
	unsigned int	itsPasses,
					itsRows,
					itsRowsLeftOut,
					itsCappedRows,
					itsObjects;
} RowsTally;

static void CompareRowsTogether(
	ModelData		*md,
	const char		*aName,
	const char		*aWhat,		//	the case, for a failure's message
	Matrix			*aViewMatrix,
	const double	aView[3],	//	width, height and zoom factor;  a width of 0 for no view
	uint64_t		*aState,
	unsigned int	aMaxNumObjects,
	const unsigned int	*someBlockSizes,
	unsigned int	aNumBlockSizes,
	RowsTally		*aTally)
{
	//	One pass for all the rows, the rows asked for at random, each with its own size and
	//	with or without the view, once for each size of block, against each row alone in a
	//	single block (one walk over the tiles, as versions 6.3.2 and 6.3.3 made it).
	static const double	theRadii[] = {0.0, 0.02, 0.05, 0.3, 0.9};
	DeSitterRowRequest	theRequests[NUM_OBJECT_SLOTS];
	DeSitterCollection	*theCollections[8];
	unsigned int		s,
						b,
						theNum,
						theNumAlone,
						theDifferences;
	bool				theCapped,
						theCappedAlone,
						theInView;

	if (aNumBlockSizes > 8)
		aNumBlockSizes = 8;
	MakeRoom(aMaxNumObjects);

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		theRequests[s].itsWanted		= (RandomFraction(aState) < 0.8);
		theRequests[s].itsLocation		= SlotDrawLocation(md, (ObjectSlot) s, true);
		theRequests[s].itsKleinRadius	= theRadii[(unsigned int) (5.0 * RandomFraction(aState)) % 5];
		theRequests[s].itsInViewOnly	= (RandomFraction(aState) < 0.67);
	}

	for (b = 0; b < aNumBlockSizes; b++)
	{
		gDeSitterTilesPerBlock	= someBlockSizes[b];
		theCollections[b]		= CollectDeSitterRows(md, aViewMatrix, aView[0], aView[1], aView[2], theRequests, aMaxNumObjects, false);
	}
	gDeSitterTilesPerBlock = UINT_MAX;	//	one block:  one walk over the tiles

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if (theRequests[s].itsWanted)
		{
			theInView	= theRequests[s].itsInViewOnly && aView[0] > 0.0;
			theNumAlone	= CollectDeSitterObjects(md, (ObjectSlot) s, theRequests[s].itsLocation, aViewMatrix,
							theInView ? aView[0] : 0.0, theInView ? aView[1] : 0.0, theInView ? aView[2] : 1.0,
							theRequests[s].itsKleinRadius, gObjects, aMaxNumObjects, &theCappedAlone);
			aTally->itsRows++;
			aTally->itsObjects += theNumAlone;
			if (theCappedAlone)
				aTally->itsCappedRows++;
		}
		else
		{
			theNumAlone		= 0;
			theCappedAlone	= false;
			aTally->itsRowsLeftOut++;
		}

		for (b = 0; b < aNumBlockSizes; b++)
		{
			theNum			= DeSitterRowObjects(theCollections[b], (ObjectSlot) s, gObjects2, &theCapped);
			theDifferences	= ListDifferences(gObjects2, theNum, theCapped, gObjects, theNumAlone, theCappedAlone);
			CHECK(theDifferences == 0, "%s, %s, row %u, %u tiles a block, at most %u:  %u objects in one pass%s, %u alone%s, %u differences",
				aName, aWhat, s, someBlockSizes[b], aMaxNumObjects, theNum, theCapped ? " (capped)" : "",
				theNumAlone, theCappedAlone ? " (capped)" : "", theDifferences);
		}
	}

	for (b = 0; b < aNumBlockSizes; b++)
		FreeDeSitterCollection(&theCollections[b]);
	gDeSitterTilesPerBlock = DE_SITTER_TILES_PER_BLOCK;
	aTally->itsPasses += aNumBlockSizes;
}

static void TestRowsTogether(const char *aPath, double aBuildRadius, uint64_t aSeed)
{
	//	Version 6.3.4:  the renderer takes all its rows in one pass over the tiles, which walks
	//	the tiles in blocks, several at once on a Mac's cores, and joins the blocks' objects in
	//	the tiles' order (see CollectDeSitterRows()).  First at a depth of about 3000 tiles, with
	//	blocks of 1, 7, 64 and 1024 tiles and one block, then at the full depth with blocks of
	//	64 and 1024 tiles and one block;  with the same points in every tile, each tile its own
	//	points with variety, some tiles empty, and rows of up to 1024 a tile;  without the black
	//	end and with it;  and with lists that may hold the renderer's 32,768 objects, a few
	//	hundred or thousand, or fewer than 50, which fill up in the middle of a block.
	static const double			theViews[][3] = {{0.0, 0.0, 1.0}, {1600.0, 900.0, 1.0}, {900.0, 1600.0, 4.0}, {1200.0, 1200.0, 40.0}};
	static const unsigned int	theNearSizes[] = {1, 7, 64, DE_SITTER_TILES_PER_BLOCK, UINT_MAX},
								theFullSizes[] = {64, DE_SITTER_TILES_PER_BLOCK, UINT_MAX},
								theSettings[] = {0, 3, 9};
	static const char * const	theModes[4] = {"the same points in every tile", "each tile its own points, variety",
											   "some tiles empty, numbers varying", "rows of up to 1024 a tile"};
	ModelData		*md;
	const char		*theName = SpaceName(aPath);
	uint64_t		theState = aSeed;
	Matrix			theView;
	unsigned int	theDepth, theMode, t, v, c, theMost, theFailuresBefore;
	char			theWhat[256];
	RowsTally		theTally;
	DeSitterRowRequest	theNone[NUM_OBJECT_SLOTS];

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }

	//	no row asked for:  nothing to collect
	memset(theNone, 0, sizeof(theNone));
	MatrixIdentity(&theView);
	CHECK(CollectDeSitterRows(md, &theView, 1600.0, 900.0, 1.0, theNone, DE_SITTER_MAX_OBJECTS, false) == NULL, "%s:  a pass with no rows", theName);
	CHECK(DeSitterRowObjects(NULL, ObjectSlotCenter, gObjects, NULL) == 0, "%s:  the objects of no pass", theName);

	for (theDepth = 0; theDepth < 2; theDepth++)
	{
		SetDepthTrim(md, theDepth == 0 ? ChooseTrim(md, 3000) : 0.0);
		{
			Matrix	theIdentity;
			MatrixIdentity(&theIdentity);
			printf("9. %s, drawn to depth %.2f (%u tiles from the basepoint):\n", theName, EffectiveHorizonRadius(md),
				TilesWithin(md, &theIdentity, TileLimit(md)));
		}
		for (theMode = 0; theMode < 4; theMode++)
		{
			if (theDepth == 1 && (theMode == 0 || theMode == 2))
				continue;
			FillEveryTile(md);
			ShowAllRows(md, theMode >= 1, theMode >= 1);
			if (theMode == 2)
				LeaveSomeTilesEmpty(md);
			if (theMode == 3)
				SetDenseMode(md, 2);
			memset(&theTally, 0, sizeof(theTally));
			theFailuresBefore = gFailures;
			for (t = 0; t < sizeof(theSettings)/sizeof(theSettings[0]); t++)
			{
				if (theDepth == 1 && t == 1)
					continue;
				ApplySetting(md, &gSettings[theSettings[t]]);
				for (v = 0; v < 4; v++)
				{
					if (theDepth == 1 && (v == 0 || v == 2))
						continue;
					SetObserver(md, &theState, 0.6 * DirichletDomainOutradius(md->itsDirichletDomain), &theView);
					if (v & 1)	//	a mirror-reversed view now and then
						theView.itsParity = (theView.itsParity == ImagePositive ? ImageNegative : ImagePositive);
					for (c = 0; c < 3; c++)
					{
						theMost = (c == 0 ? DE_SITTER_MAX_OBJECTS :
								   c == 1 ? 200 + (unsigned int) (3000.0 * RandomFraction(&theState)) :
											1 + (unsigned int) (49.0 * RandomFraction(&theState)));
						snprintf(theWhat, sizeof(theWhat), "%s, %s, view %u", theModes[theMode], gSettings[theSettings[t]].itsName, v);
						if (theDepth == 0)
							CompareRowsTogether(md, theName, theWhat, &theView, theViews[v], &theState, theMost,
								theNearSizes, sizeof(theNearSizes)/sizeof(theNearSizes[0]), &theTally);
						else
							CompareRowsTogether(md, theName, theWhat, &theView, theViews[v], &theState, theMost,
								theFullSizes, sizeof(theFullSizes)/sizeof(theFullSizes[0]), &theTally);
					}
				}
			}
			printf("    %-36s %5u passes, %5u rows (%u full) with %9u objects, the same as each row alone;  %u rows not asked for%s\n",
				theModes[theMode], theTally.itsPasses, theTally.itsRows, theTally.itsCappedRows, theTally.itsObjects,
				theTally.itsRowsLeftOut, gFailures == theFailuresBefore ? "" : "   <-- FAILED");
			CHECK(theTally.itsCappedRows > 0 && theTally.itsCappedRows < theTally.itsRows && theTally.itsRowsLeftOut > 0,
				"%s, %s:  %u rows full of %u, %u not asked for", theName, theModes[theMode],
				theTally.itsCappedRows, theTally.itsRows, theTally.itsRowsLeftOut);
		}
	}
	ApplySetting(md, &gSettings[0]);
	free(md);
}


//	------------------------------------------------------------------
//	10.  Equally far objects keep their order from frame to frame (version 6.3.5)
//	------------------------------------------------------------------

//	An object is known from one frame to the next by where it is in the space:  its center's
//	coordinates in the tiling's own frame, x/w, y/w and z/w, each rounded to 10⁻⁶.  The slot keeps all
//	three, since a hash of them alone may take two places for one:  this test's first hash did, for
//	places that are mirror images of each other, which Mirrored Dodecahedron is full of.  (Two objects
//	at the very same place, as the two tiles of a face glued to itself by a half turn give, are one
//	place here, and a frame that has both leaves the place's rank unknown.)
#define ORDER_SLOTS	(1u << 20)
typedef struct
{
	long long	itsCoordinates[3];	//	x/w, y/w and z/w in units of 10⁻⁶
} OrderPlace;
typedef struct
{
	OrderPlace	itsPlace;
	bool		itsUsedFlag;	//	false for a free slot
	int			itsRank[3],		//	the object's place in the list of frame f, at [f % 3], or -1 if unknown ...
				itsFrame[3];	//	... if itsFrame[f % 3] == f
	double		itsCosh[3];		//	... and the cosh d of the object as drawn in frame f
} OrderSlot;
static OrderSlot	*gOrderSlots		= NULL;
static unsigned int	gNumOrderSlotsUsed	= 0;

static void ClearOrderSlots(void)
{
	memset(gOrderSlots, 0, ORDER_SLOTS * sizeof(OrderSlot));
	gNumOrderSlotsUsed = 0;
}

static OrderPlace ObjectPlace(const Matrix *anObjectMatrix, const Matrix *aBodyPlacement)
{
	double			w[4];
	OrderPlace		thePlace;
	unsigned int	j, k;

	for (k = 0; k < 4; k++)
	{
		w[k] = 0.0;
		for (j = 0; j < 4; j++)
			w[k] += anObjectMatrix->m[3][j] * aBodyPlacement->m[j][k];
	}
	for (k = 0; k < 3; k++)
		thePlace.itsCoordinates[k] = llround(w[k] / w[3] * 1.0e6);
	return thePlace;
}

static uint64_t MixBits(uint64_t x)
{
	//	the last steps of splitmix64:  every bit of x stirs every bit of the result
	x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9ull;
	x = (x ^ (x >> 27)) * 0x94D049BB133111EBull;
	return x ^ (x >> 31);
}

static OrderSlot *OrderSlotOf(OrderPlace aPlace)
{
	uint64_t		theHash = 0;
	unsigned int	i, k;

	for (k = 0; k < 3; k++)
		theHash = MixBits(theHash ^ (uint64_t) aPlace.itsCoordinates[k] ^ (0x9E3779B97F4A7C15ull * (k + 1)));
	i = (unsigned int) (theHash & (ORDER_SLOTS - 1));
	while (gOrderSlots[i].itsUsedFlag
	 && memcmp(&gOrderSlots[i].itsPlace, &aPlace, sizeof(OrderPlace)) != 0)
	{
		i = (i + 1) & (ORDER_SLOTS - 1);
	}
	if ( ! gOrderSlots[i].itsUsedFlag)
	{
		gOrderSlots[i].itsUsedFlag	= true;
		gOrderSlots[i].itsPlace		= aPlace;
		for (k = 0; k < 3; k++)
			gOrderSlots[i].itsFrame[k] = -1;
		gNumOrderSlotsUsed++;
	}
	return &gOrderSlots[i];
}

static void NoteRank(OrderSlot *aSlot, int aFrame, int aRank)
{
	if (aSlot->itsFrame[aFrame % 3] == aFrame)
		aSlot->itsRank[aFrame % 3] = -1;	//	a second object at the place:  which is which can't be known
	else
	{
		aSlot->itsRank[aFrame % 3]	= aRank;
		aSlot->itsFrame[aFrame % 3]	= aFrame;
	}
}

static int RankAt(const OrderSlot *aSlot, int aFrame)
{
	return (aFrame >= 0 && aSlot->itsFrame[aFrame % 3] == aFrame ? aSlot->itsRank[aFrame % 3] : -1);
}

static bool InFrame(const OrderSlot *aSlot, int aFrame)
{
	//	whether frame aFrame had an object at the place, even two (whose rank is then unknown)
	return (aFrame >= 0 && aSlot->itsFrame[aFrame % 3] == aFrame);
}

static bool NearerAsDrawn(const OrderSlot *aNearer, const OrderSlot *aFarther, int aFrame)
{
	//	whether, as drawn in frame aFrame (which had both objects), the first object was nearer than the
	//	second by more than the arithmetic's noise
	double	c0 = aNearer->itsCosh[aFrame % 3],
			c1 = aFarther->itsCosh[aFrame % 3];

	return (c0 < c1 - 1.0e-13 * c1);
}

static void TestOrder(const char *aPath, double aBuildRadius, unsigned int aNumFrames, unsigned int aNumLongFrames)
{
	//	The observer starts at the basepoint, where symmetry makes many objects equally far, and flies
	//	straight ahead, or turns in place, or both, at 60 frames a second, and last flies straight ahead
	//	ten times as fast, far enough for the rounding of each frame to carry it a hair off the tiling's
	//	mirrors (see SortDeSitterRow()).  Each frame takes the row's objects as the renderer does, in a
	//	pass that keeps their order.  Then in each frame:
	//	  - the objects come near to far by cosh d as the sort takes it (SortBits());
	//	  - two objects next to each other at the same rounded cosh d come in the order that they had in
	//	    the frame before, when both were in it;
	//	  - an object that the frame before didn't have comes after those at its rounded cosh d that it
	//	    had;
	//	  - no two objects next to each other changed places in the frame before and change back now,
	//	    which is what makes a flicker, unless their distances themselves did.  Flying while turning,
	//	    the observer goes on a curve, and two distances may change order and change back within two
	//	    frames, as the drawing then should;  so a change back counts as a flicker unless the frame
	//	    before and this one each drew the two objects in the order of their distances, by more than
	//	    the arithmetic's noise.  Flying straight, the difference of two objects' cosh d goes as
	//	    a cosh t + b sinh t, which is zero at most once:  there the distances can't change back.
	//	Versions 6.3.2 to 6.3.4 sorted by cosh d as it came, and in Mirrored Dodecahedron such changes
	//	came by the hundred;  sorting by a rounded cosh d alone, they came by the thousand on the long
	//	flight.  An object is known from one frame to the next by where it lies in the tiling (see
	//	ObjectPlace());  the renderer's own pass knows it by its tile and its number in the tile.
	//	When the observer leaves the central tile, StayInDirichletDomain() brings it back by one of the
	//	tiling's own motions, so that each object then lies in another tile and at another place in
	//	the tiling:  neither the pass nor this test knows it again, and the order of equally far objects
	//	may change once (and only once:  the next frame keeps it).  So the checks start afresh there.
	static const double	theMotions[][3] = {{0.1, 0.0, 1.0}, {0.0, 0.003, 1.0}, {0.1, 0.003, 1.0}, {1.0, 0.0, 0.0}};	//	speed, turn per frame, short or long
	static const char	*theMotionNames[] = {"flying straight ahead", "turning in place", "flying and turning", "flying far"};
	static const ObjectSlot	theRows[] = {ObjectSlotCenter, ObjectSlotFace, ObjectSlotSeveral};
	ModelData			*md;
	const char			*theName = SpaceName(aPath);
	Matrix				theView,
						theTurn;
	OrderSlot			**theSlots;
	DeSitterRowRequest	theRequests[NUM_OBJECT_SLOTS];
	DeSitterCollection	*theCollection;
	Matrix				theExpected;
	unsigned int		m, r, f, i, j, n, theFrames, theNumTies, theNumNear, theNumKept, theNumChanges, theNumBacks, theNumTrueBacks,
						theMost, theNumReturns, theNumNewFirst, theNumNewAfter, theAllTies = 0, theAllNear = 0, theAllKept = 0,
						theAllNewAfter = 0;
	int					a, b;
	bool				theCapped,
						theKnownInRun,
						theNewInRun;
	double				theWorstNoise,
						theDifference;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	if (gOrderSlots == NULL)
		gOrderSlots = (OrderSlot *) malloc(ORDER_SLOTS * sizeof(OrderSlot));
	theSlots = (OrderSlot **) malloc(DE_SITTER_MAX_OBJECTS * sizeof(OrderSlot *));
	if (gOrderSlots == NULL || theSlots == NULL) { printf("    out of memory\n"); exit(1); }

	SetDepthTrim(md, ChooseTrim(md, 400));
	FillEveryTile(md);
	ShowAllRows(md, false, false);
	ApplySetting(md, &gSettings[0]);
	MakeRoom(DE_SITTER_MAX_OBJECTS);
	printf("10. %s, drawn to depth %.2f, %u frames each (flying far:  %u):\n", theName, EffectiveHorizonRadius(md), aNumFrames, aNumLongFrames);

	for (m = 0; m < sizeof(theMotions)/sizeof(theMotions[0]); m++)
		for (r = 0; r < sizeof(theRows)/sizeof(theRows[0]); r++)
		{
			memset(theRequests, 0, sizeof(theRequests));
			theRequests[theRows[r]].itsWanted		= true;
			theRequests[theRows[r]].itsLocation		= SlotDrawLocation(md, theRows[r], true);
			theRequests[theRows[r]].itsKleinRadius	= 0.05;
			theRequests[theRows[r]].itsInViewOnly	= true;

			ClearOrderSlots();
			MatrixIdentity(&md->itsUserBodyPlacement);
			md->itsUserSpeed = theMotions[m][0];
			MatrixIdentity(&theTurn);
			theTurn.m[0][0] = cos(theMotions[m][1]);	theTurn.m[0][2] = -sin(theMotions[m][1]);
			theTurn.m[2][0] = sin(theMotions[m][1]);	theTurn.m[2][2] =  cos(theMotions[m][1]);
			theFrames = (theMotions[m][2] != 0.0 ? aNumFrames : aNumLongFrames);
			theNumTies = theNumNear = theNumKept = theNumChanges = theNumBacks = theNumTrueBacks = theMost = theNumReturns
				= theNumNewFirst = theNumNewAfter = 0;
			theWorstNoise = 0.0;
			for (f = 0; f < theFrames; f++)
			{
				//	the frame's step, and whether StayInDirichletDomain() brought the observer back
				theExpected = md->itsUserBodyPlacement;
				theExpected.m[3][0] = cosh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[3][0] + sinh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[2][0];
				theExpected.m[3][1] = cosh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[3][1] + sinh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[2][1];
				theExpected.m[3][2] = cosh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[3][2] + sinh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[2][2];
				theExpected.m[3][3] = cosh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[3][3] + sinh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[2][3];
				SimulationUpdate(md, 1.0 / 60.0);
				for (j = 0; j < 4; j++)
					if (fabs(md->itsUserBodyPlacement.m[3][j] - theExpected.m[3][j]) > 1.0e-6 * (1.0 + fabs(theExpected.m[3][j])))
						break;
				if (j < 4)
				{
					theNumReturns++;
					ClearOrderSlots();	//	the checks start afresh (see above)
				}
				if (theMotions[m][1] != 0.0)
				{
					MatrixProduct(&theTurn, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
					FastGramSchmidt(&md->itsUserBodyPlacement, md->itsSpaceType);
				}
				MatrixGeometricInverse(&md->itsUserBodyPlacement, &theView);
				theCollection	= CollectDeSitterRows(md, &theView, 1600.0, 900.0, 1.0, theRequests, DE_SITTER_MAX_OBJECTS, true);
				n				= DeSitterRowObjects(theCollection, theRows[r], gObjects, &theCapped);
				FreeDeSitterCollection(&theCollection);
				CHECK( ! theCapped, "%s row %u, %s, frame %u:  the list was full", theName, (unsigned) theRows[r], theMotionNames[m], f);
				if (n > theMost)
					theMost = n;
				if (gNumOrderSlotsUsed > ORDER_SLOTS / 2)
					ClearOrderSlots();	//	the places of the frames before pile up
				for (i = 0; i < n; i++)
				{
					theSlots[i] = OrderSlotOf(ObjectPlace(&gObjects[i].itsMatrix, &md->itsUserBodyPlacement));
					NoteRank(theSlots[i], (int) f, (int) i);
					theSlots[i]->itsCosh[f % 3] = gObjects[i].itsMatrix.m[3][3];	//	the center as drawn:  (x, y, z, cosh d)
				}
				//	objects new to the list after the others at their rounded cosh d
				theKnownInRun = theNewInRun = false;
				for (i = 0; i < n && f >= 1; i++)
				{
					if (i == 0 || SortBits(gObjects[i].itsCoshDistance) != SortBits(gObjects[i - 1].itsCoshDistance))
						theKnownInRun = theNewInRun = false;
					if ( ! InFrame(theSlots[i], (int) f - 1) )
					{
						if (theKnownInRun)
							theNumNewAfter++;
						theNewInRun = true;
					}
					else if (RankAt(theSlots[i], (int) f - 1) >= 0)
					{
						if (theNewInRun)
							theNumNewFirst++;
						theKnownInRun = true;
					}
				}
				for (i = 0; i + 1 < n; i++)
				{
					if (SortBits(gObjects[i + 1].itsCoshDistance) < SortBits(gObjects[i].itsCoshDistance))
					{
						CHECK(false, "%s row %u, %s, frame %u:  objects %u and %u not near to far",
							theName, (unsigned) theRows[r], theMotionNames[m], f, i, i + 1);
					}
					if (theSlots[i] == theSlots[i + 1])
						continue;	//	two objects at one place (on a face, say):  their order can't show

					//	at the same rounded cosh d:  equally far (as good as the same cosh d), or nearly so
					if (SortBits(gObjects[i].itsCoshDistance) == SortBits(gObjects[i + 1].itsCoshDistance))
					{
						theDifference = fabs(gObjects[i + 1].itsCoshDistance - gObjects[i].itsCoshDistance) / gObjects[i].itsCoshDistance;
						if (theDifference < 1.0e-13)
						{
							theNumTies++;
							theWorstNoise = fmax(theWorstNoise, theDifference);
						}
						else
							theNumNear++;
						a = RankAt(theSlots[i], (int) f - 1);
						b = RankAt(theSlots[i + 1], (int) f - 1);
						if (a >= 0 && b >= 0)
						{
							theNumKept++;
							CHECK(a < b, "%s row %u, %s, frame %u:  objects %u and %u at the same rounded cosh d (%.17g and %.17g) "
								"not in the order of the frame before (%d and %d)", theName, (unsigned) theRows[r], theMotionNames[m],
								f, i, i + 1, gObjects[i].itsCoshDistance, gObjects[i + 1].itsCoshDistance, a, b);
						}
					}

					//	changes of order, and changes back
					if (f >= 1
					 && RankAt(theSlots[i], (int) f - 1) >= 0 && RankAt(theSlots[i + 1], (int) f - 1) >= 0
					 && RankAt(theSlots[i], (int) f - 1) > RankAt(theSlots[i + 1], (int) f - 1))
					{
						theNumChanges++;
						if (f >= 2
						 && RankAt(theSlots[i], (int) f - 2) >= 0 && RankAt(theSlots[i + 1], (int) f - 2) >= 0
						 && RankAt(theSlots[i], (int) f - 2) < RankAt(theSlots[i + 1], (int) f - 2))
						{
							if (NearerAsDrawn(theSlots[i + 1], theSlots[i], (int) f - 1)
							 && NearerAsDrawn(theSlots[i], theSlots[i + 1], (int) f))
								theNumTrueBacks++;	//	the distances themselves changed order and changed back
							else
								theNumBacks++;
						}
					}
				}
			}
			theAllTies += theNumTies;
			theAllKept += theNumKept;
			theAllNewAfter += theNumNewAfter;
			if (theMotions[m][2] == 0.0)
				theAllNear += theNumNear;
			CHECK(theNumBacks == 0, "%s row %u, %s:  %u times two objects changed places and changed back",
				theName, (unsigned) theRows[r], theMotionNames[m], theNumBacks);
			CHECK(theNumTrueBacks == 0 || (theMotions[m][0] != 0.0 && theMotions[m][1] != 0.0),
				"%s row %u, %s:  %u times the distances of two objects changed order and changed back, which they can't "
				"without both flying and turning", theName, (unsigned) theRows[r], theMotionNames[m], theNumTrueBacks);
			CHECK(theNumNewFirst == 0, "%s row %u, %s:  %u times an object new to the list came before one that the frame "
				"before had, at the same rounded cosh d", theName, (unsigned) theRows[r], theMotionNames[m], theNumNewFirst);
			printf("    row %u, %-22s up to %5u objects, back in the central tile %2u times;  at one rounded cosh d:  %6u pairs "
				"equally far (to %.0e), %6u nearly so, %6u of them both in the frame before;  %7u changes of order, %u of them back again "
				"(and %u as the distances themselves went)\n",
				(unsigned) theRows[r], theMotionNames[m], theMost, theNumReturns, theNumTies, theWorstNoise, theNumNear, theNumKept,
				theNumChanges, theNumBacks, theNumTrueBacks);
		}
	CHECK(theAllTies > 0 && theAllKept > 0, "%s:  no two objects were ever equally far, so this part tested nothing", theName);
	CHECK(theAllNewAfter > 0, "%s:  no object new to the list was ever as far as one known from the frame before, "
		"so the order of such objects went untested", theName);
	printf("    objects new to the list after others at the same rounded cosh d that the frame before had:  %u\n", theAllNewAfter);
	CHECK(aNumLongFrames == 0 || theAllNear > 0, "%s:  the long flight never came near a mirror's pairs, so it tested nothing", theName);

	free(theSlots);
	free(md);	//	(the tests leak the rest;  the process ends soon)
}

static int Finish(void)
{
	printf("%s (%u failures)\n", gFailures == 0 ? "ALL PASSED" : "FAILED", gFailures);
	return (gFailures == 0 ? 0 : 1);
}

int main(int argc, char **argv)
{
	int	i;

	if (argc >= 6 && strcmp(argv[1], "order") == 0)
	{
		for (i = 2; i + 3 < argc; i += 4)
			TestOrder(argv[i], atof(argv[i + 1]), (unsigned int) atoi(argv[i + 2]), (unsigned int) atoi(argv[i + 3]));
		return Finish();
	}
	if (argc >= 4 && strcmp(argv[1], "rows") == 0)
	{
		for (i = 2; i + 1 < argc; i += 2)
			TestRowsTogether(argv[i], atof(argv[i + 1]), 4242u + (unsigned int) i);
		return Finish();
	}
	if (argc >= 3 && strcmp(argv[1], "spread") == 0)
	{
		for (i = 2; i < argc; i++)
			TestSpreadPoints(argv[i]);
		return Finish();
	}
	if (argc >= 4 && strcmp(argv[1], "dense") == 0)
	{
		for (i = 2; i + 1 < argc; i += 2)
			TestDenseRows(argv[i], atof(argv[i + 1]));
		return Finish();
	}
	if (argc >= 6 && strcmp(argv[1], "deep") == 0)
	{
		for (i = 2; i + 3 < argc; i += 4)
			TestDeepTiling(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), atoi(argv[i + 3]) != 0, 900u + (unsigned int) i);
		return Finish();
	}
	if (argc >= 6 && strcmp(argv[1], "telescope") == 0)
	{
		for (i = 2; i + 3 < argc; i += 4)
			TestTelescope(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), atof(argv[i + 3]), 777u + (unsigned int) i);
		return Finish();
	}
	if (argc < 2)
		TestBlackEnd();
	for (i = 1; i + 1 < argc; i += 2)
		TestSpace(argv[i], atof(argv[i + 1]), 20261207u + i);
	return Finish();
}
