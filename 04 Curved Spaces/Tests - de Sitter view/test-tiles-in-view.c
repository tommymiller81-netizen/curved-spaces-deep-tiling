//	test-tiles-in-view.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.5).  See "Read Me - Tests.txt".
//
//	Test 16:  the tiles that the usual view draws, and their order
//	(CullAndSortVisibleCells() in CurvedSpacesDirichlet.c, and the objects' reach in CurvedSpacesOptions.c):
//	1.  frame after frame, as the observer flies or turns, the tiles in view come near to far by
//	    their distances rounded to the nearest multiple of 2^-20, and the tiles at one rounded distance come
//	    in the order of the frame before, those that it didn't show after the others in the
//	    honeycomb's order, so that no two tiles change places and change back unless their distances
//	    themselves do;
//	2.  every tile some part of whose objects lies in the view gets drawn:  points on the surfaces
//	    of the objects, at the tile's center, at its face centers or vertices or anywhere in the tile,
//	    are put through the program's own projection matrix, and no tile that has such a point on the
//	    screen may be left out;  and the tiles drawn are exactly those that the rule says, with the
//	    sides of the view worked out here from the projection matrix;
//	3.  the rules that give the objects' reach (KleinRadiusToDistance(), ObjectReach(),
//	    ReachBeyondTile() and TileReach()), against their definitions.
//
//	usage:	test-tiles-in-view rules												part 3
//			test-tiles-in-view order <space.gen> <build radius> <depth> <frames> <frames flying far> ...
//																					part 1, for each space
//			test-tiles-in-view view <space.gen> <build radius> <depth> <observers> <0 or 1> ...
//																					part 2, for each space
//																					(1:  more views)
#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

extern ModelData *LoadSpace(const char *aPath, double aBuildRadius);

static unsigned int	gFailures	= 0,
					gChecks		= 0;
#define CHECK(cond, ...)	do { gChecks++; if (!(cond)) { gFailures++; printf("    FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
//	The first few failures of a kind are enough to read.
#define CHECK_FEW(count, cond, ...)	do { gChecks++; if (!(cond)) { gFailures++; if ((count)++ < 5) { printf("    FAIL: "); printf(__VA_ARGS__); printf("\n"); } } } while (0)

static const char *SpaceName(const char *aPath)
{
	return (strrchr(aPath, '/') != NULL ? strrchr(aPath, '/') + 1 : aPath);
}

static uint64_t	gRandom = 0x9E3779B97F4A7C15ull;
static double Random(void)	//	in [0, 1), the same numbers on every run
{
	gRandom ^= gRandom << 13;
	gRandom ^= gRandom >> 7;
	gRandom ^= gRandom << 17;
	return (double) (gRandom >> 11) * (1.0 / 9007199254740992.0);
}


//	------------------------------------------------------------------
//	Geometry written out here
//	------------------------------------------------------------------

//	The distance from the observer, at (0,0,0,1), to a point given in the observer's coordinates.
static double OwnDistance(SpaceType aSpaceType, const double p[4])
{
	switch (aSpaceType)
	{
		case SpaceHyperbolic:	return acosh(fmax(p[3], 1.0));
		case SpaceFlat:			return sqrt(p[0]*p[0] + p[1]*p[1] + p[2]*p[2]);
		default:				return acos(fmax(-1.0, fmin(p[3], 1.0)));
	}
}

//	The distance rounded to the nearest multiple of 2^-20.
static double OwnRounded(double aDistance)
{
	return floor(aDistance * 1048576.0 + 0.5) / 1048576.0;
}

static void PointTimesMatrix(const double p[4], const Matrix *aMatrix, double q[4])
{
	unsigned int	i,
					j;

	for (j = 0; j < 4; j++)
	{
		q[j] = 0.0;
		for (i = 0; i < 4; i++)
			q[j] += p[i] * aMatrix->m[i][j];
	}
}

//	The inner product that keeps the space's points at unit length:  Minkowski's in a hyperbolic
//	space, with the last coordinate's sign negative;  the usual one in a spherical space.
static double Inner(SpaceType aSpaceType, const double a[4], const double b[4])
{
	return a[0]*b[0] + a[1]*b[1] + a[2]*b[2] + (aSpaceType == SpaceHyperbolic ? -1.0 : +1.0) * a[3]*b[3];
}

//	The point at distance r from the point q in the direction e (x, y, z), in q's own tangent space:
//	e is first made orthogonal to q, then of unit length.  (In a flat space, q + r e.)
static void PointNear(SpaceType aSpaceType, const double q[4], const double e[3], double r, double p[4])
{
	double			t[4],
					theDot,
					theLength;
	unsigned int	i;

	if (aSpaceType == SpaceFlat)
	{
		theLength = sqrt(e[0]*e[0] + e[1]*e[1] + e[2]*e[2]);
		for (i = 0; i < 3; i++)
			p[i] = q[i] + r * e[i] / theLength;
		p[3] = q[3];
		return;
	}

	t[0] = e[0];	t[1] = e[1];	t[2] = e[2];	t[3] = 0.0;
	theDot = Inner(aSpaceType, t, q) / Inner(aSpaceType, q, q);
	for (i = 0; i < 4; i++)
		t[i] -= theDot * q[i];
	theLength = sqrt(Inner(aSpaceType, t, t));
	for (i = 0; i < 4; i++)
		p[i] = (aSpaceType == SpaceHyperbolic ? cosh(r) * q[i] + sinh(r) * t[i] / theLength
											   :  cos(r) * q[i] +  sin(r) * t[i] / theLength);
}

//	A matrix that moves the basepoint a distance s along z (rows act on row vectors, as in the program).
static void Translation(SpaceType aSpaceType, double s, Matrix *aMatrix)
{
	MatrixIdentity(aMatrix);
	switch (aSpaceType)
	{
		case SpaceHyperbolic:
			aMatrix->m[2][2] = cosh(s);	aMatrix->m[2][3] = sinh(s);
			aMatrix->m[3][2] = sinh(s);	aMatrix->m[3][3] = cosh(s);
			break;
		case SpaceFlat:
			aMatrix->m[3][2] = s;
			break;
		default:
			aMatrix->m[2][2] =  cos(s);	aMatrix->m[2][3] = -sin(s);
			aMatrix->m[3][2] =  sin(s);	aMatrix->m[3][3] =  cos(s);
			break;
	}
}

//	A random turn about the basepoint, from a random unit quaternion.
static void RandomTurn(Matrix *aMatrix)
{
	double	a, b, c, d, n;

	do
	{
		a = 2.0 * Random() - 1.0;	b = 2.0 * Random() - 1.0;
		c = 2.0 * Random() - 1.0;	d = 2.0 * Random() - 1.0;
		n = a*a + b*b + c*c + d*d;
	} while (n > 1.0 || n < 0.01);
	n = sqrt(n);	a /= n;	b /= n;	c /= n;	d /= n;
	MatrixIdentity(aMatrix);
	aMatrix->m[0][0] = a*a + b*b - c*c - d*d;	aMatrix->m[0][1] = 2.0*(b*c + a*d);			aMatrix->m[0][2] = 2.0*(b*d - a*c);
	aMatrix->m[1][0] = 2.0*(b*c - a*d);			aMatrix->m[1][1] = a*a - b*b + c*c - d*d;	aMatrix->m[1][2] = 2.0*(c*d + a*b);
	aMatrix->m[2][0] = 2.0*(b*d + a*c);			aMatrix->m[2][1] = 2.0*(c*d - a*b);			aMatrix->m[2][2] = a*a - b*b - c*c + d*d;
	aMatrix->itsParity = ImagePositive;
}

//	The 26 directions from the center of a cube to its corners, the middles of its edges and the
//	centers of its faces.
static unsigned int	gNumDirections = 0;
static double		gDirections[26][3];
static void MakeDirections(void)
{
	int	x, y, z;

	gNumDirections = 0;
	for (x = -1; x <= 1; x++)
		for (y = -1; y <= 1; y++)
			for (z = -1; z <= 1; z++)
				if (x != 0 || y != 0 || z != 0)
				{
					gDirections[gNumDirections][0] = x;
					gDirections[gNumDirections][1] = y;
					gDirections[gNumDirections][2] = z;
					gNumDirections++;
				}
}


//	------------------------------------------------------------------
//	3.  The rules for the objects' reach
//	------------------------------------------------------------------

static void SameNumber(double aValue, double anExpected, const char *aWhat)
{
	bool	theSame;

	if (isinf(anExpected) || anExpected == 0.0)
		theSame = (aValue == anExpected);
	else
		theSame = (fabs(aValue - anExpected) <= 1.0e-13 * fabs(anExpected));
	CHECK(theSame, "%s:  %.17g, not %.17g", aWhat, aValue, anExpected);
}

static void SetVariety(ModelData *md, ObjectSlot aSlot, bool anOnFlag, double aLargest)
{
	unsigned int	i;

	md->itsObjects[aSlot].itsKind			= CenterpieceEarth;
	md->itsObjects[aSlot].itsOrientation	= OrientationFixed;
	md->itsObjects[aSlot].itsBrightnessLaw	= BrightnessNone;
	md->itsObjects[aSlot].itsSizeLaw		= (anOnFlag ? SizeRandom : SizeNone);
	md->itsObjects[aSlot].itsColorLaw		= ColorNone;
	for (i = 0; i < VARIETY_POOL_SIZE; i++)
		md->itsVariety[aSlot][i].itsSize = (float) (i == 7 ? aLargest : 0.5);
}

static void TestRules(void)
{
	static const SpaceType	theTypes[] = {SpaceHyperbolic, SpaceFlat, SpaceSpherical};
	static const double		theRadii[] = {1.0e-9, 0.1, 0.5, 0.9, 0.99, 4.0};
	ModelData				*md;
	double					theCap = tanh(MAX_OBJECT_REACH),
							theKleinRadii[NUM_OBJECT_SLOTS],
							k,
							theExpected,
							R;
	ObjectLocation			theLocations[NUM_OBJECT_SLOTS];
	unsigned int			t,
							i,
							s;
	char					theWhat[256];

	printf("16, part 3.  The rules for how far the objects reach\n");

	//	KleinRadiusToDistance():  atanh, the length itself or atan, by the geometry;  in a hyperbolic
	//	space no more than MAX_OBJECT_REACH, which a radius of tanh(MAX_OBJECT_REACH) or more gives,
	//	at the sphere at infinity and beyond too;  INFINITY passes through elsewhere;  0 for 0, for
	//	less than 0 and for no number.
	for (t = 0; t < 3; t++)
	{
		for (i = 0; i < sizeof(theRadii)/sizeof(theRadii[0]); i++)
		{
			k = theRadii[i];
			switch (theTypes[t])
			{
				case SpaceHyperbolic:	theExpected = (k < theCap ? atanh(k) : MAX_OBJECT_REACH);	break;
				case SpaceFlat:			theExpected = k;											break;
				default:				theExpected = atan(k);										break;
			}
			snprintf(theWhat, sizeof(theWhat), "KleinRadiusToDistance(geometry %u, %g)", (unsigned) theTypes[t], k);
			SameNumber(KleinRadiusToDistance(theTypes[t], k), theExpected, theWhat);
		}
		snprintf(theWhat, sizeof(theWhat), "KleinRadiusToDistance(geometry %u, INFINITY)", (unsigned) theTypes[t]);
		SameNumber(KleinRadiusToDistance(theTypes[t], INFINITY),
			theTypes[t] == SpaceHyperbolic ? MAX_OBJECT_REACH : (theTypes[t] == SpaceFlat ? INFINITY : 0.5 * PI), theWhat);
		CHECK(KleinRadiusToDistance(theTypes[t], 0.0) == 0.0
		   && KleinRadiusToDistance(theTypes[t], -0.5) == 0.0
		   && KleinRadiusToDistance(theTypes[t], -INFINITY) == 0.0
		   && KleinRadiusToDistance(theTypes[t], NAN) == 0.0,
			"KleinRadiusToDistance(geometry %u, ...) for 0, -0.5, -INFINITY or no number isn't 0", (unsigned) theTypes[t]);
	}
	SameNumber(KleinRadiusToDistance(SpaceHyperbolic, 1.0), MAX_OBJECT_REACH, "KleinRadiusToDistance(hyperbolic, 1)");
	SameNumber(KleinRadiusToDistance(SpaceHyperbolic, nextafter(theCap, 0.0)), atanh(nextafter(theCap, 0.0)),
		"KleinRadiusToDistance(hyperbolic, just below tanh 3)");
	CHECK(fabs(KleinRadiusToDistance(SpaceHyperbolic, nextafter(theCap, 0.0)) - MAX_OBJECT_REACH) < 1.0e-12,
		"KleinRadiusToDistance() jumps at tanh 3");
	CHECK(KleinRadiusToDistance(SpaceNone, 0.5) == 0.0, "KleinRadiusToDistance(SpaceNone, 0.5) isn't 0");

	//	ObjectReach():  the row's mesh at the largest size of the row's variety, when the variety is on.
	md = (ModelData *) calloc(1, SizeOfModelData());
	if (md == NULL) { printf("    out of memory\n"); exit(1); }
	SetUpModelData(md);
	CHECK(ObjectReach(NULL, ObjectSlotFace, 0.5) == 0.0, "ObjectReach(NULL, ...) isn't 0");
	for (t = 0; t < 3; t++)
	{
		md->itsSpaceType = theTypes[t];
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			SetVariety(md, (ObjectSlot) s, false, 2.5);
		SameNumber(ObjectReach(md, ObjectSlotFace, 0.3), KleinRadiusToDistance(theTypes[t], 0.3), "ObjectReach(), the variety off");
		CHECK(ObjectReach(md, ObjectSlotFace, 0.0) == 0.0 && ObjectReach(md, ObjectSlotFace, -1.0) == 0.0
		   && ObjectReach(md, ObjectSlotFace, NAN) == 0.0, "ObjectReach() of 0, less or no number isn't 0");
		SetVariety(md, ObjectSlotFace, true, 2.5);
		SameNumber(ObjectReach(md, ObjectSlotFace, 0.3), KleinRadiusToDistance(theTypes[t], 0.3 * 2.5), "ObjectReach(), the variety on");
		SameNumber(ObjectReach(md, ObjectSlotCenter, 0.3), KleinRadiusToDistance(theTypes[t], 0.3), "ObjectReach(), another row's variety on");
		SetVariety(md, ObjectSlotFace, false, 2.5);
		md->itsObjects[ObjectSlotFace].itsKind = CenterpieceIrregularGalaxy;	//	whose objects always differ
		SameNumber(ObjectReach(md, ObjectSlotFace, 0.3), KleinRadiusToDistance(theTypes[t], 0.3 * 2.5), "ObjectReach(), irregular galaxies");
		SetVariety(md, ObjectSlotFace, true, 0.25);
		SameNumber(ObjectReach(md, ObjectSlotFace, 0.3), KleinRadiusToDistance(theTypes[t], 0.3 * 0.5), "ObjectReach(), every size less than 1");
	}

	//	ReachBeyondTile():  an object at the tile's center only as far as it reaches past the tile's
	//	sphere, the others as far as they reach from their own centers, which lie within the sphere.
	R = 0.8;
	SameNumber(ReachBeyondTile(ObjectsAtCellCenters, 1.3, R), 1.3 - R, "ReachBeyondTile(center, 1.3, 0.8)");
	SameNumber(ReachBeyondTile(ObjectsAtCellCenters, 0.5, R), 0.0, "ReachBeyondTile(center, 0.5, 0.8)");
	SameNumber(ReachBeyondTile(ObjectsAtCellCenters, INFINITY, R), INFINITY, "ReachBeyondTile(center, INFINITY, 0.8)");
	SameNumber(ReachBeyondTile(ObjectsAtFaceCenters, 0.5, R), 0.5, "ReachBeyondTile(faces, 0.5, 0.8)");
	SameNumber(ReachBeyondTile(ObjectsAtVertices, 0.5, R), 0.5, "ReachBeyondTile(vertices, 0.5, 0.8)");
	SameNumber(ReachBeyondTile(ObjectsScattered, 0.5, R), 0.5, "ReachBeyondTile(scattered, 0.5, 0.8)");
	SameNumber(ReachBeyondTile(ObjectsScattered, INFINITY, R), INFINITY, "ReachBeyondTile(scattered, INFINITY, 0.8)");
	CHECK(ReachBeyondTile(ObjectsAtFaceCenters, 0.0, R) == 0.0 && ReachBeyondTile(ObjectsAtFaceCenters, -1.0, R) == 0.0
	   && ReachBeyondTile(ObjectsAtFaceCenters, NAN, R) == 0.0 && ReachBeyondTile(ObjectsAtCellCenters, NAN, R) == 0.0,
		"ReachBeyondTile() of 0, less or no number isn't 0");

	//	TileReach():  the largest of the rows' and the observer's, each mesh's reach made larger
	//	by REACH_ROUNDING_MARGIN first;  rows with no meshes count for nothing.
	for (t = 0; t < 3; t++)
	{
		md->itsSpaceType = theTypes[t];
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		{
			SetVariety(md, (ObjectSlot) s, false, 2.5);
			theKleinRadii[s] = 0.0;
			theLocations[s] = ObjectsAtCellCenters;
		}
		snprintf(theWhat, sizeof(theWhat), "TileReach(geometry %u), nothing drawn", (unsigned) theTypes[t]);
		SameNumber(TileReach(md, theKleinRadii, theLocations, 0.0, R), 0.0, theWhat);

		theKleinRadii[ObjectSlotCenter] = 0.9;
		snprintf(theWhat, sizeof(theWhat), "TileReach(geometry %u), a large object at the center", (unsigned) theTypes[t]);
		SameNumber(TileReach(md, theKleinRadii, theLocations, 0.0, R),
			fmax(0.0, KleinRadiusToDistance(theTypes[t], REACH_ROUNDING_MARGIN * 0.9) - R), theWhat);

		theKleinRadii[ObjectSlotFace]	= 0.2;
		theLocations[ObjectSlotFace]	= ObjectsAtFaceCenters;
		SetVariety(md, ObjectSlotFace, true, 2.5);
		theExpected = fmax(fmax(0.0, KleinRadiusToDistance(theTypes[t], REACH_ROUNDING_MARGIN * 0.9) - R),
						KleinRadiusToDistance(theTypes[t], REACH_ROUNDING_MARGIN * 0.2 * 2.5));
		snprintf(theWhat, sizeof(theWhat), "TileReach(geometry %u), and objects at the faces with variety", (unsigned) theTypes[t]);
		SameNumber(TileReach(md, theKleinRadii, theLocations, 0.0, R), theExpected, theWhat);

		snprintf(theWhat, sizeof(theWhat), "TileReach(geometry %u), and the observer", (unsigned) theTypes[t]);
		SameNumber(TileReach(md, theKleinRadii, theLocations, 0.7, R),
			fmax(theExpected, KleinRadiusToDistance(theTypes[t], REACH_ROUNDING_MARGIN * 0.7)), theWhat);

		theKleinRadii[ObjectSlotVertex]	= -1.0;		//	(no meshes)
		theLocations[ObjectSlotVertex]	= ObjectsAtVertices;
		snprintf(theWhat, sizeof(theWhat), "TileReach(geometry %u), a row with no meshes", (unsigned) theTypes[t]);
		SameNumber(TileReach(md, theKleinRadii, theLocations, 0.0, R), theExpected, theWhat);

		theKleinRadii[ObjectSlotVertex]	= 0.999;	//	past tanh 3 with the margin, in a hyperbolic space
		snprintf(theWhat, sizeof(theWhat), "TileReach(geometry %u), a very large object at the vertices", (unsigned) theTypes[t]);
		SameNumber(TileReach(md, theKleinRadii, theLocations, 0.0, R),
			fmax(theExpected, KleinRadiusToDistance(theTypes[t], REACH_ROUNDING_MARGIN * 0.999)), theWhat);
		if (theTypes[t] == SpaceHyperbolic)
			SameNumber(TileReach(md, theKleinRadii, theLocations, 0.0, R), MAX_OBJECT_REACH, "TileReach(hyperbolic), the cap");
	}

	free(md);
	printf("    %u checks\n", gChecks);
}


//	------------------------------------------------------------------
//	The view, worked out here
//	------------------------------------------------------------------

typedef struct
{
	double	itsWidth,
			itsHeight,
			itsZoom,
			itsProjection[4][4],	//	the program's (MakeProjectionMatrix())
			itsSides[4][3];			//	inward unit normals to the four sides, worked out here
} OwnView;

//	Is a point, in the observer's coordinates, on the screen, a hair inside its edges?
static bool OnScreen(const OwnView *aView, const double p[4])
{
	double			c[4];
	unsigned int	i,
					j;

	if ( ! (p[2] > 0.0) )
		return false;
	for (j = 0; j < 4; j++)
	{
		c[j] = 0.0;
		for (i = 0; i < 4; i++)
			c[j] += p[i] * aView->itsProjection[i][j];
	}
	return c[3] > 0.0
		&& fabs(c[0]) <= (1.0 - 1.0e-9) * c[3]
		&& fabs(c[1]) <= (1.0 - 1.0e-9) * c[3];
}

//	The view's sides, from where the projection matrix puts the edges of the screen:  a ray in the
//	direction (sin θ, 0, cos θ) or (0, sin θ, cos θ) leaves the screen at θ = atan(the side's slope).
static void MakeOwnView(SpaceType aSpaceType, double aWidth, double aHeight, double aZoom, OwnView *aView)
{
	double			theLow,
					theHigh,
					theMiddle,
					p[4],
					theSlope[2],
					n;
	unsigned int	a,
					i;

	aView->itsWidth		= aWidth;
	aView->itsHeight	= aHeight;
	aView->itsZoom		= aZoom;
	MakeProjectionMatrix(aWidth, aHeight, aZoom, aSpaceType, BoxFull, aView->itsProjection);

	for (a = 0; a < 2; a++)
	{
		theLow	= 0.0;
		theHigh	= 0.5 * PI;
		for (i = 0; i < 100; i++)
		{
			theMiddle = 0.5 * (theLow + theHigh);
			p[0] = (a == 0 ? sin(theMiddle) : 0.0);
			p[1] = (a == 1 ? sin(theMiddle) : 0.0);
			p[2] = cos(theMiddle);
			p[3] = 1.0;
			if (aSpaceType == SpaceHyperbolic)
			{
				p[0] *= sinh(0.5);	p[1] *= sinh(0.5);	p[2] *= sinh(0.5);	p[3] = cosh(0.5);
			}
			if (OnScreen(aView, p))
				theLow	= theMiddle;
			else
				theHigh	= theMiddle;
		}
		theSlope[a] = tan(0.5 * (theLow + theHigh));
	}

	//	x ≥ -s z, x ≤ s z, y ≥ -t z, y ≤ t z
	n = 1.0 / sqrt(1.0 + theSlope[0] * theSlope[0]);
	aView->itsSides[0][0] =  n;	aView->itsSides[0][1] = 0.0;	aView->itsSides[0][2] = theSlope[0] * n;
	aView->itsSides[1][0] = -n;	aView->itsSides[1][1] = 0.0;	aView->itsSides[1][2] = theSlope[0] * n;
	n = 1.0 / sqrt(1.0 + theSlope[1] * theSlope[1]);
	aView->itsSides[2][0] = 0.0;	aView->itsSides[2][1] =  n;	aView->itsSides[2][2] = theSlope[1] * n;
	aView->itsSides[3][0] = 0.0;	aView->itsSides[3][1] = -n;	aView->itsSides[3][2] = theSlope[1] * n;
}


//	------------------------------------------------------------------
//	1.  The tiles' order from frame to frame
//	------------------------------------------------------------------

typedef struct
{
	int		itsPlace[3],	//	the tile's place in the list of frame f, at [f % 3], ...
			itsFrame[3];	//	... if itsFrame[f % 3] == f
	double	itsDistance[3];	//	... and its distance then, as worked out here
} TileRecord;

static int PlaceAt(const TileRecord *aRecord, int aFrame)
{
	return (aFrame >= 0 && aRecord->itsFrame[aFrame % 3] == aFrame ? aRecord->itsPlace[aFrame % 3] : -1);
}

static bool Nearer(const TileRecord *aNearer, const TileRecord *aFarther, int aFrame)
{
	//	whether in frame aFrame (which showed both tiles) the first tile was nearer than the second
	//	by more than the arithmetic's noise
	double	d0 = aNearer->itsDistance[aFrame % 3],
			d1 = aFarther->itsDistance[aFrame % 3];

	return (d0 < d1 - 1.0e-13 * (1.0 + d1));
}

static TileRecord		*gRecords		= NULL;
static unsigned int		*gRun			= NULL,
						*gExpected		= NULL;
static double			*gDistances		= NULL;
static unsigned int		gRoom			= 0;

static int CompareKeys(const void *p1, const void *p2)
{
	uint64_t	a = *(const uint64_t *) p1,
				b = *(const uint64_t *) p2;

	return (a < b ? -1 : (a > b ? +1 : 0));
}

static void TestOrder(const char *aPath, double aBuildRadius, double aDepth, unsigned int aNumFrames, unsigned int aNumLongFrames)
{
	//	The observer starts at the basepoint, where symmetry makes many tiles equally far, and flies
	//	straight ahead, or turns in place, or both, at 60 frames a second, and last flies straight ahead
	//	ten times as fast, far enough for the rounding of each frame to carry it a hair off any mirror
	//	of the tiling (see CullAndSortVisibleCells()).  Each frame culls and sorts the tiles as the
	//	renderer does, keeping their order, and then
	//	  - the tiles come near to far by their rounded distances, and each one's rounded distance is
	//	    its distance, worked out here, rounded to the nearest multiple of 2^-20 (or to the multiple
	//	    on the other side, when the distance lies within its own rounding of a point halfway between
	//	    two multiples);
	//	  - the tiles at one rounded distance come in the order of the frame before, and those that
	//	    the frame before didn't show come after the others, in the honeycomb's order;
	//	  - no two tiles next to each other changed places in the frame before and change back now,
	//	    unless their distances themselves did:  flying while turning, the observer goes on a curve,
	//	    and two distances may change order and change back within two frames, as the order then
	//	    should;  so a change back counts as a flicker unless the frame before and this one each put
	//	    the two tiles in the order of their distances, by more than the arithmetic's noise.  Flying
	//	    straight, two tiles' distances can change order only once (in hyperbolic space the
	//	    difference of their cosh d goes as a cosh t + b sinh t, in flat space the difference of
	//	    their squared distances as a + b t).
	//	A tile is known by its place in the honeycomb, as the program knows it, and when the program
	//	brings the observer back into the central tile, each tile keeps its place in the order:
	//	so the checks of the order go on across such a return, which may set equally far tiles in
	//	another order once (by their old order), and only once.  But the jump of the observer, by one
	//	of the tiling's own motions, changes every tile's distance at once, as each motion's first
	//	frame does, which puts the observer back at the basepoint:  two tiles may change places with
	//	the jump and change back as the flight goes on, as the tiles that they stand for do not, so
	//	changes of order count only between frames with no jump.  The test runs the motions one after
	//	another on the same honeycomb, as frames of one flight.
	static const double	theMotions[][3] = {{0.1, 0.0, 1.0}, {0.0, 0.003, 1.0}, {0.1, 0.003, 1.0}, {1.0, 0.0, 0.0}};	//	speed, turn per frame, short or long
	static const char	*theMotionNames[] = {"flying straight ahead", "turning in place", "flying and turning", "flying far"};
	ModelData			*md;
	Honeycomb			*theHoneycomb;
	Matrix				theView,
						theTurn,
						theExpectedPlacement;
	const char			*theName = SpaceName(aPath);
	double				H,
						R,
						p[4],
						d,
						theRounded,
						theLeast,
						theMost;
	uint64_t			*theKeys;
	unsigned int		m,
						f,
						F,
						i,
						j,
						k,
						n,
						c,
						theFrames,
						theStart,
						theStop,
						theNumKnown,
						theNumReturns,
						theNumRuns,
						theNumNear,
						theLastJump = 0,
						theNumChanges,
						theNumBacks,
						theNumTrueBacks,
						theMostTiles,
						theNotSorted = 0,
						theBadDistances = 0,
						theBadOrders = 0,
						theAllRuns = 0,
						theAllNear = 0;
	int					a,
						b;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	md->itsDepthTrim	= aDepth;
	H					= EffectiveHorizonRadius(md);
	R					= DirichletDomainOutradius(md->itsDirichletDomain);
	theHoneycomb		= md->itsHoneycomb;
	if (theHoneycomb->itsNumCells > gRoom)
	{
		free(gRecords);	free(gRun);	free(gExpected);	free(gDistances);
		gRoom		= theHoneycomb->itsNumCells;
		gRecords	= (TileRecord *) malloc(gRoom * sizeof(TileRecord));
		gRun		= (unsigned int *) malloc(gRoom * sizeof(unsigned int));
		gExpected	= (unsigned int *) malloc(gRoom * sizeof(unsigned int));
		gDistances	= (double *) malloc(gRoom * sizeof(double));
	}
	theKeys = (uint64_t *) malloc(theHoneycomb->itsNumCells * sizeof(uint64_t));
	if (gRecords == NULL || gRun == NULL || gExpected == NULL || gDistances == NULL || theKeys == NULL) { printf("    out of memory\n"); exit(1); }
	for (c = 0; c < theHoneycomb->itsNumCells; c++)
		for (k = 0; k < 3; k++)
			gRecords[c].itsFrame[k] = -1;

	printf("16, part 1.  %s:  %u tiles, drawn to depth %.2f\n", theName, theHoneycomb->itsNumCells, H);

	F = 0;	//	the frame, counted over all the motions
	for (m = 0; m < sizeof(theMotions)/sizeof(theMotions[0]); m++)
	{
		MatrixIdentity(&md->itsUserBodyPlacement);
		md->itsUserSpeed = theMotions[m][0];
		MatrixIdentity(&theTurn);
		theTurn.m[0][0] = cos(theMotions[m][1]);	theTurn.m[0][2] = -sin(theMotions[m][1]);
		theTurn.m[2][0] = sin(theMotions[m][1]);	theTurn.m[2][2] =  cos(theMotions[m][1]);
		theFrames = (theMotions[m][2] != 0.0 ? aNumFrames : aNumLongFrames);
		theNumReturns = theNumRuns = theNumNear = theNumChanges = theNumBacks = theNumTrueBacks = theMostTiles = 0;

		for (f = 0; f < theFrames; f++, F++)
		{
			//	the frame's step, and whether the program brought the observer back into the central tile
			theExpectedPlacement = md->itsUserBodyPlacement;
			for (j = 0; j < 4; j++)
				theExpectedPlacement.m[3][j] = (md->itsSpaceType == SpaceHyperbolic ?
						cosh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[3][j] + sinh(theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[2][j] :
						md->itsUserBodyPlacement.m[3][j] + (theMotions[m][0] / 60.0) * md->itsUserBodyPlacement.m[2][j]);
			SimulationUpdate(md, 1.0 / 60.0);
			for (j = 0; j < 4; j++)
				if (fabs(md->itsUserBodyPlacement.m[3][j] - theExpectedPlacement.m[3][j]) > 1.0e-6 * (1.0 + fabs(theExpectedPlacement.m[3][j])))
					break;
			if (j < 4)
				theNumReturns++;
			if (j < 4 || f == 0)
				theLastJump = F;	//	a return, or the motion's first frame
			if (theMotions[m][1] != 0.0)
			{
				MatrixProduct(&theTurn, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
				FastGramSchmidt(&md->itsUserBodyPlacement, md->itsSpaceType);
			}
			MatrixGeometricInverse(&md->itsUserBodyPlacement, &theView);
			CullAndSortVisibleCells(theHoneycomb, &theView, 1600.0, 900.0, 1.0, H, R, 0.0, md->itsSpaceType, true, true);
			n = theHoneycomb->itsNumVisibleCells;
			if (n > theMostTiles)
				theMostTiles = n;

			//	near to far, and each rounded distance as it should be
			for (i = 0; i < n; i++)
			{
				if (i > 0 && theHoneycomb->itsVisibleCells[i]->itsDistanceCameraToCellCenter
							< theHoneycomb->itsVisibleCells[i - 1]->itsDistanceCameraToCellCenter)
				{
					CHECK_FEW(theNotSorted, false, "%s, %s, frame %u:  tiles %u and %u not near to far", theName, theMotionNames[m], f, i - 1, i);
				}
				PointTimesMatrix(theHoneycomb->itsVisibleCells[i]->itsCellCenterInWorldSpace.v, &theView, p);
				d			= OwnDistance(md->itsSpaceType, p);
				gDistances[i] = d;
				theRounded	= theHoneycomb->itsVisibleCells[i]->itsDistanceCameraToCellCenter;
				CHECK_FEW(theBadDistances,
					theRounded == OwnRounded(d)
				 || theRounded == OwnRounded(d + 1.0e-12 * (1.0 + d))
				 || theRounded == OwnRounded(d - 1.0e-12 * (1.0 + d)),
					"%s, %s, frame %u:  tile %u has the rounded distance %.17g, for a distance of %.17g",
					theName, theMotionNames[m], f, i, theRounded, d);
			}

			//	each run of tiles at one rounded distance in the order that it should have:  the tiles of
			//	the frame before in their order then, the others after them in the honeycomb's order
			for (theStart = 0; theStart < n; theStart = theStop)
			{
				for (theStop = theStart + 1;
					 theStop < n && theHoneycomb->itsVisibleCells[theStop]->itsDistanceCameraToCellCenter
								 == theHoneycomb->itsVisibleCells[theStart]->itsDistanceCameraToCellCenter;
					 theStop++)
					;
				if (theStop - theStart < 2)
					continue;

				theNumKnown	= 0;
				theLeast	= INFINITY;
				theMost		= 0.0;
				for (i = theStart; i < theStop; i++)
				{
					c = (unsigned int) (theHoneycomb->itsVisibleCells[i] - theHoneycomb->itsCells);
					gRun[i - theStart] = c;
					a = PlaceAt(&gRecords[c], (int) F - 1);
					if (a >= 0)
						theNumKnown++;
					//	known tiles first, by their places in the frame before, then the others by their places in the honeycomb
					theKeys[i - theStart] = (a >= 0 ? (uint64_t) a : (uint64_t) 0x100000000ull + c) << 24 | (uint64_t) (i - theStart);
					PointTimesMatrix(theHoneycomb->itsVisibleCells[i]->itsCellCenterInWorldSpace.v, &theView, p);
					d = OwnDistance(md->itsSpaceType, p);
					theLeast	= fmin(theLeast, d);
					theMost		= fmax(theMost, d);
				}
				if (theNumKnown >= 2)
					theNumRuns++;
				if (theMost - theLeast > 1.0e-13 * (1.0 + theMost))
					theNumNear++;
				qsort(theKeys, theStop - theStart, sizeof(uint64_t), CompareKeys);
				for (i = 0; i < theStop - theStart; i++)
					gExpected[i] = gRun[theKeys[i] & 0xFFFFFF];
				for (i = 0; i < theStop - theStart; i++)
					if (gExpected[i] != gRun[i])
						break;
				CHECK_FEW(theBadOrders, i == theStop - theStart,
					"%s, %s, frame %u:  the %u tiles at the rounded distance %.17g, from place %u on, not in the order of the frame before "
					"(tile %u where tile %u belongs)", theName, theMotionNames[m], f, theStop - theStart,
					theHoneycomb->itsVisibleCells[theStart]->itsDistanceCameraToCellCenter, theStart, gRun[i], gExpected[i]);
			}

			//	changes of order, and changes back
			for (i = 0; i < n; i++)
			{
				c = (unsigned int) (theHoneycomb->itsVisibleCells[i] - theHoneycomb->itsCells);
				gRecords[c].itsPlace[F % 3]		= (int) i;
				gRecords[c].itsFrame[F % 3]		= (int) F;
				gRecords[c].itsDistance[F % 3]	= gDistances[i];
			}
			for (i = 0; i + 1 < n && theLastJump < F; i++)
			{
				TileRecord	*r0 = &gRecords[theHoneycomb->itsVisibleCells[i]     - theHoneycomb->itsCells],
							*r1 = &gRecords[theHoneycomb->itsVisibleCells[i + 1] - theHoneycomb->itsCells];

				a = PlaceAt(r0, (int) F - 1);
				b = PlaceAt(r1, (int) F - 1);
				if (a >= 0 && b >= 0 && a > b)
				{
					theNumChanges++;
					a = PlaceAt(r0, (int) F - 2);
					b = PlaceAt(r1, (int) F - 2);
					if (a >= 0 && b >= 0 && a < b && theLastJump < F - 1)
					{
						if (Nearer(r1, r0, (int) F - 1) && Nearer(r0, r1, (int) F))
							theNumTrueBacks++;	//	the distances themselves changed order and changed back
						else
							theNumBacks++;
					}
				}
			}
		}

		CHECK(theNumBacks == 0, "%s, %s:  %u times two tiles changed places and changed back", theName, theMotionNames[m], theNumBacks);
		CHECK(theNumTrueBacks == 0 || (theMotions[m][0] != 0.0 && theMotions[m][1] != 0.0),
			"%s, %s:  %u times the distances of two tiles changed order and changed back, which they can't without both "
			"flying and turning", theName, theMotionNames[m], theNumTrueBacks);
		theAllRuns	+= theNumRuns;
		if (theMotions[m][2] == 0.0)
			theAllNear	+= theNumNear;
		printf("    %-22s up to %5u tiles in view, back in the central tile %3u times;  %6u runs of equally far tiles "
			"known from the frame before, %5u of them only nearly equally far;  %6u changes of order, %u of them back again "
			"(and %u as the distances themselves went)\n",
			theMotionNames[m], theMostTiles, theNumReturns, theNumRuns, theNumNear, theNumChanges, theNumBacks, theNumTrueBacks);
	}
	CHECK(theAllRuns > 0, "%s:  no two tiles were ever equally far, so this part tested nothing", theName);
	if (aNumLongFrames > 0 && md->itsSpaceType == SpaceHyperbolic)
		printf("    (the long flight's runs of tiles only nearly equally far:  %u)\n", theAllNear);

	free(theKeys);
	free(md);	//	(the tests leak the rest;  the process ends soon)
}


//	------------------------------------------------------------------
//	2.  The tiles in view
//	------------------------------------------------------------------

//	Where the objects of a row sit in a tile, in the tile's own coordinates.
#define MAX_PLACES	1024
typedef struct
{
	ObjectLocation	itsLocation;
	ObjectSlot		itsSlot;
	double			itsKleinRadius,		//	the row's meshes' reach, as |xyz|/w
					itsLargestSize;		//	the variety's largest size, or 1
	const char		*itsName;
} OwnRow;

static unsigned int RowPlaces(ModelData *md, ObjectLocation aLocation, double somePlaces[MAX_PLACES][4], bool someFaceFlags[MAX_PLACES], unsigned int someFaces[MAX_PLACES])
{
	//	The points where the row's objects may sit in a tile:  its center;  its face centers (each with
	//	its face's number, for the faces that a tile draws only when its parity is the view's);  its
	//	vertices, one of each class;  or, for objects scattered through the tile, points all over the
	//	Dirichlet domain, out to its vertices, the farthest points from its center.
	static Vector	theVertices[512];
	unsigned int	theNum = 0,
					theNumVertices,
					i,
					j;
	double			theSum[4],
					theLength;

	switch (aLocation)
	{
		case ObjectsAtCellCenters:
			somePlaces[0][0] = somePlaces[0][1] = somePlaces[0][2] = 0.0;	somePlaces[0][3] = 1.0;
			someFaceFlags[0] = false;
			return 1;

		case ObjectsAtFaceCenters:
			for (i = 0; i < md->itsNumFaceCenters && theNum < MAX_PLACES; i++)
			{
				if (md->itsFaceCenterKinds[i] == FaceCenterSecondary)
					continue;	//	its mate's tile draws it
				memcpy(somePlaces[theNum], md->itsFaceCenters[i].v, sizeof(somePlaces[theNum]));
				someFaceFlags[theNum]	= (md->itsFaceCenterKinds[i] == FaceCenterSelfPaired);
				someFaces[theNum]		= i;
				theNum++;
			}
			return theNum;

		case ObjectsAtVertices:
			for (i = 0; i < md->itsNumVertexClasses && theNum < MAX_PLACES; i++)
			{
				memcpy(somePlaces[theNum], md->itsVertexRepresentatives[i].v, sizeof(somePlaces[theNum]));
				someFaceFlags[theNum]	= false;
				someFaces[theNum]		= i;
				theNum++;
			}
			return theNum;

		default:	//	scattered
			theNumVertices = GetDirichletDomainVertices(md->itsDirichletDomain, 512, theVertices);
			somePlaces[theNum][0] = somePlaces[theNum][1] = somePlaces[theNum][2] = 0.0;	somePlaces[theNum][3] = 1.0;
			someFaceFlags[theNum++] = false;
			for (i = 0; i < theNumVertices && theNum + 2 <= MAX_PLACES; i++)
			{
				memcpy(somePlaces[theNum], theVertices[i].v, sizeof(somePlaces[theNum]));
				someFaceFlags[theNum++] = false;
				//	halfway from the center to the vertex
				for (j = 0; j < 4; j++)
					theSum[j] = theVertices[i].v[j] + (j == 3 ? 1.0 : 0.0);
				theLength = sqrt(fabs(Inner(md->itsSpaceType, theSum, theSum)));
				if (md->itsSpaceType == SpaceFlat)
				{
					for (j = 0; j < 3; j++)
						somePlaces[theNum][j] = 0.5 * theSum[j];
					somePlaces[theNum][3] = 1.0;
				}
				else
					for (j = 0; j < 4; j++)
						somePlaces[theNum][j] = theSum[j] / theLength;
				someFaceFlags[theNum++] = false;
			}
			for (i = 0; i < md->itsNumFaceCenters && theNum < MAX_PLACES; i++)
			{
				memcpy(somePlaces[theNum], md->itsFaceCenters[i].v, sizeof(somePlaces[theNum]));
				someFaceFlags[theNum++] = false;
			}
			return theNum;
	}
}

static void TestView(const char *aPath, double aBuildRadius, double aDepth, unsigned int aNumObservers, bool aMoreViewsFlag)
{
	//	For each observer (the first at the basepoint, the others at random places within the central
	//	tile, turned at random), for each view and for each row of objects, the test works out the
	//	objects' reach as the renderer does (TileReach()), culls the tiles with it, and then
	//	  - checks each tile against the rule written out here:  drawn when its center lies within the
	//	    drawing depth plus the tile's radius R, and the sphere of radius R + reach about its center
	//	    reaches in front of the observer and inside each of the view's four sides (a tile within
	//	    10^-9 of a bound may go either way);
	//	  - puts points on the surface of each object that a tile not drawn would draw through the
	//	    program's own projection matrix:  none may be on the screen;
	//	  - culls once more with no reach, as versions up to 6.3.4 did, and counts the tiles left out
	//	    that have points of their objects on the screen:  those were the objects that came and
	//	    went at the edges of the view, and some must turn up, or the test tests nothing;
	//	  - with an endless reach, every tile within the drawing depth plus R is drawn.
	//	In a spherical space every tile is drawn, whatever the reach.
	static const double		theViews[][3] = {{1600.0, 900.0, 1.0}, {900.0, 1600.0, 3.73}, {1600.0, 900.0, 22.9}, {900.0, 1600.0, 1.0}};
	static const OwnRow		theRows[] =
							{
								{ObjectsAtCellCenters,	ObjectSlotCenter,	0.9,	1.0, "a large object at each tile's center"},
								{ObjectsAtFaceCenters,	ObjectSlotFace,		0.25,	2.0, "objects at the face centers, sizes up to 2"},
								{ObjectsAtVertices,		ObjectSlotVertex,	0.3,	1.0, "objects at the vertices"},
								{ObjectsScattered,		ObjectSlotSeveral,	0.2,	1.0, "objects scattered through the tiles"}
							};
	static double			thePlaces[MAX_PLACES][4];
	static bool				theFaceFlags[MAX_PLACES];
	static unsigned int		theFaces[MAX_PLACES];
	ModelData				*md;
	Honeycomb				*theHoneycomb;
	const char				*theName = SpaceName(aPath);
	OwnView					theView;
	Matrix					theTurn1,
							theTurn2,
							theStep,
							thePlacement,
							theViewMatrix;
	unsigned char			*theKept,
							*theKeptBefore;
	double					theKleinRadii[NUM_OBJECT_SLOTS],
							H,
							R,
							theReach,
							S,
							c[4],
							q[4],
							s[4],
							w[4],
							e[3],
							d,
							theDot,
							theObjectRadius;
	ObjectLocation			theLocations[NUM_OBJECT_SLOTS];
	unsigned int			theNumViews = (aMoreViewsFlag ? 4 : 2),
							theNumPlaces,
							o,
							v,
							r,
							i,
							j,
							k,
							x,
							theNumCells,
							theNumKept,
							theNumWithin,
							theNumBorder,
							theRuleMismatches = 0,
							theMissing = 0,
							theRescued,
							theAllRescued = 0,
							theEndless = 0;
	bool					theRule,
							theBorder,
							theSeen,
							theViewIsPlain;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	md->itsDepthTrim	= aDepth;
	H					= EffectiveHorizonRadius(md);
	R					= DirichletDomainOutradius(md->itsDirichletDomain);
	theHoneycomb		= md->itsHoneycomb;
	theNumCells			= theHoneycomb->itsNumCells;
	theKept				= (unsigned char *) malloc(theNumCells);
	theKeptBefore		= (unsigned char *) malloc(theNumCells);
	if (theKept == NULL || theKeptBefore == NULL) { printf("    out of memory\n"); exit(1); }
	MakeDirections();

	printf("16, part 2.  %s:  %u tiles, drawn to depth %.2f, tile radius R = %.4f, %u observer%s, %u views\n",
		theName, theNumCells, H, R, aNumObservers, aNumObservers == 1 ? "" : "s", theNumViews);

	for (o = 0; o < aNumObservers; o++)
	{
		//	the observer:  at the basepoint, or at a random place within 0.9 R of it, turned at random
		MatrixIdentity(&thePlacement);
		if (o > 0)
		{
			RandomTurn(&theTurn1);
			RandomTurn(&theTurn2);
			Translation(md->itsSpaceType, 0.9 * R * Random(), &theStep);
			MatrixProduct(&theTurn1, &theStep, &thePlacement);
			MatrixProduct(&thePlacement, &theTurn2, &thePlacement);
		}
		MatrixGeometricInverse(&thePlacement, &theViewMatrix);
		theViewIsPlain = (theViewMatrix.itsParity == ImagePositive);

		for (v = 0; v < theNumViews; v++)
		{
			MakeOwnView(md->itsSpaceType, theViews[v][0], theViews[v][1], theViews[v][2], &theView);

			for (r = 0; r <= sizeof(theRows)/sizeof(theRows[0]); r++)
			{
				//	the reach, as the renderer works it out (r past the rows:  an endless reach)
				for (i = 0; i < NUM_OBJECT_SLOTS; i++)
				{
					SetVariety(md, (ObjectSlot) i, false, 1.0);
					theKleinRadii[i]	= 0.0;
					theLocations[i]		= ObjectsAtCellCenters;
				}
				if (r < sizeof(theRows)/sizeof(theRows[0]))
				{
					if (theRows[r].itsLargestSize != 1.0)
						SetVariety(md, theRows[r].itsSlot, true, theRows[r].itsLargestSize);
					theKleinRadii[theRows[r].itsSlot]	= theRows[r].itsKleinRadius;
					theLocations[theRows[r].itsSlot]	= theRows[r].itsLocation;
					theReach = TileReach(md, theKleinRadii, theLocations, 0.0, R);
				}
				else
					theReach = INFINITY;

				CullAndSortVisibleCells(theHoneycomb, &theViewMatrix, theView.itsWidth, theView.itsHeight, theView.itsZoom,
					H, R, theReach, md->itsSpaceType, true, false);
				memset(theKept, 0, theNumCells);
				for (i = 0; i < theHoneycomb->itsNumVisibleCells; i++)
					theKept[theHoneycomb->itsVisibleCells[i] - theHoneycomb->itsCells] = 1;
				theNumKept = theHoneycomb->itsNumVisibleCells;

				if (md->itsSpaceType == SpaceSpherical)
				{
					CHECK(theNumKept == theNumCells, "%s:  %u tiles of %u drawn in a spherical space", theName, theNumKept, theNumCells);
					continue;
				}

				//	each tile against the rule
				S = (md->itsSpaceType == SpaceHyperbolic ? sinh(R + theReach) : R + theReach);
				theNumWithin = theNumBorder = 0;
				for (x = 0; x < theNumCells; x++)
				{
					PointTimesMatrix(theHoneycomb->itsCells[x].itsCellCenterInWorldSpace.v, &theViewMatrix, c);
					d = OwnDistance(md->itsSpaceType, c);
					theRule		= (d < H + R);
					theBorder	= (fabs(d - (H + R)) < 1.0e-9 * (1.0 + H + R));
					if (d < H + R)
						theNumWithin++;
					theRule		= theRule && (c[2] > -S);
					theBorder	= theBorder || (fabs(c[2] + S) < 1.0e-9 * (1.0 + S));
					for (k = 0; k < 4; k++)
					{
						theDot = c[0] * theView.itsSides[k][0] + c[1] * theView.itsSides[k][1] + c[2] * theView.itsSides[k][2];
						theRule		= theRule && (theDot >= -S);
						theBorder	= theBorder || (fabs(theDot + S) < 1.0e-9 * (1.0 + S));
					}
					if (theBorder)
						theNumBorder++;
					else
						CHECK_FEW(theRuleMismatches, theRule == (theKept[x] != 0),
							"%s, observer %u, view %u, %s:  tile %u %s, which the rule %s", theName, o, v,
							r < sizeof(theRows)/sizeof(theRows[0]) ? theRows[r].itsName : "an endless reach",
							x, theKept[x] ? "drawn" : "left out", theRule ? "keeps" : "leaves out");
				}
				if (r == sizeof(theRows)/sizeof(theRows[0]))
				{
					CHECK(theNumKept + theNumBorder >= theNumWithin && theNumKept <= theNumWithin + theNumBorder,
						"%s, observer %u, view %u:  an endless reach drew %u tiles, with %u within the depth plus R",
						theName, o, v, theNumKept, theNumWithin);
					theEndless++;
					continue;
				}

				//	no tile left out with points of its objects on the screen;  and with no reach, as before
				//	version 6.3.5, the tiles left out with such points
				theNumPlaces = RowPlaces(md, theRows[r].itsLocation, thePlaces, theFaceFlags, theFaces);
				theObjectRadius = KleinRadiusToDistance(md->itsSpaceType, theRows[r].itsKleinRadius * theRows[r].itsLargestSize);
				memcpy(theKeptBefore, theKept, theNumCells);
				CullAndSortVisibleCells(theHoneycomb, &theViewMatrix, theView.itsWidth, theView.itsHeight, theView.itsZoom,
					H, R, 0.0, md->itsSpaceType, true, false);
				memset(theKept, 0, theNumCells);
				for (i = 0; i < theHoneycomb->itsNumVisibleCells; i++)
					theKept[theHoneycomb->itsVisibleCells[i] - theHoneycomb->itsCells] = 1;
				theRescued = 0;
				for (x = 0; x < theNumCells; x++)
				{
					if (theKept[x] && theKeptBefore[x])
						continue;	//	drawn either way
					PointTimesMatrix(theHoneycomb->itsCells[x].itsCellCenterInWorldSpace.v, &theViewMatrix, c);
					d = OwnDistance(md->itsSpaceType, c);
					if ( ! (d < H + R - 1.0e-9 * (1.0 + H + R)) )
						continue;	//	beyond the drawing depth:  never drawn
					theSeen = false;
					for (i = 0; i < theNumPlaces && ! theSeen; i++)
					{
						if (theFaceFlags[i]
						 && (theHoneycomb->itsCells[x].itsMatrix.itsParity == ImagePositive) != theViewIsPlain)
							continue;	//	a face glued to itself by a reflection, whose object the other tile draws
						for (j = 0; j <= gNumDirections && ! theSeen; j++)
						{
							if (j < gNumDirections)
							{
								e[0] = gDirections[j][0];	e[1] = gDirections[j][1];	e[2] = gDirections[j][2];
								PointNear(md->itsSpaceType, thePlaces[i], e, theObjectRadius, q);
							}
							else
								memcpy(q, thePlaces[i], sizeof(q));
							PointTimesMatrix(q, &theHoneycomb->itsCells[x].itsMatrix, s);
							PointTimesMatrix(s, &theViewMatrix, w);
							theSeen = OnScreen(&theView, w);
						}
					}
					if ( ! theSeen )
						continue;
					CHECK_FEW(theMissing, theKeptBefore[x],
						"%s, observer %u, view %u, %s:  tile %u left out, with points of its objects on the screen",
						theName, o, v, theRows[r].itsName, x);
					if ( ! theKept[x] )
						theRescued++;
				}
				theAllRescued += theRescued;
				if (o == 0 || aNumObservers <= 2)
					printf("    observer %u, %4.0f x %4.0f, zoom %5.2f, %-44s reach %.4f:  %6u tiles drawn, %4u of them for the reach;  "
						"with no reach %4u with objects in view would be left out\n",
						o, theView.itsWidth, theView.itsHeight, theView.itsZoom, theRows[r].itsName, theReach, theNumKept,
						theNumKept - theHoneycomb->itsNumVisibleCells, theRescued);
			}
		}
	}
	if (md->itsSpaceType != SpaceSpherical)
	{
		CHECK(theAllRescued > 0, "%s:  no tile left out with no reach had objects in view, so this part tested nothing", theName);
		printf("    in all, %u tiles that versions up to 6.3.4 would have left out had parts of their objects on the screen;  "
			"%u views with an endless reach;  %u checks so far\n", theAllRescued, theEndless, gChecks);
	}
	else
		printf("    every tile drawn in each view, whatever the reach;  %u checks so far\n", gChecks);

	free(theKept);
	free(theKeptBefore);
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

	if (argc == 2 && strcmp(argv[1], "rules") == 0)
	{
		TestRules();
		return Finish();
	}
	if (argc >= 7 && strcmp(argv[1], "order") == 0)
	{
		for (i = 2; i + 4 < argc; i += 5)
			TestOrder(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), (unsigned int) atoi(argv[i + 3]), (unsigned int) atoi(argv[i + 4]));
		return Finish();
	}
	if (argc >= 7 && strcmp(argv[1], "view") == 0)
	{
		for (i = 2; i + 4 < argc; i += 5)
			TestView(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), (unsigned int) atoi(argv[i + 3]), atoi(argv[i + 4]) != 0);
		return Finish();
	}
	printf("usage:	test-tiles-in-view rules\n"
		   "		test-tiles-in-view order <space.gen> <build radius> <depth> <frames> <frames flying far> ...\n"
		   "		test-tiles-in-view view <space.gen> <build radius> <depth> <observers> <0 or 1> ...\n");
	return 2;
}
