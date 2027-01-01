//	test-maps.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.14).  See "Read Me - Tests.txt".
//
//	Test 23:  the maps (CurvedSpacesMaps.c), three cuts of the observer's tile through the observer.
//	The test finds what the maps should show with calculations of its own, and with the parts of the
//	program that draw the space itself:  its walls' mesh with its colors, its view's projection, its
//	objects and its way of flying.
//	1.  The layout, for windows of any size:  three equal squares, as large as either arrangement
//	    allows, with nothing over anything else;  the same place at the same distance across on the maps
//	    from above and from the front, and at the same height on those from the front and from the side.
//	2.  The drawing, for observers drawn at random in many spaces, looking any way, plain or mirrored:
//	    which points of a map's square lie in the tile, and which of them in the view;  the walls, each
//	    where it lies and in its own hue, and none missing;  the outline of the cut through the middle;
//	    the other two maps' lines;  the dot at the observer's place;  the arrow, against flying ahead;
//	    the names of the tile's sides;  the objects near the cut, against those that the view draws;
//	    and the whole tile inside the square.
//	3.  Going, looking, scrolling, leveling and going back:  where the observer ends up, that a click in
//	    the tile leads to that very point and one outside it to the nearest point of its border, that the
//	    observer never leaves the tile and never turns on the way, that looking puts the point in the
//	    middle of the view and keeps a level view level, that scrolling moves the cut by as many points as asked,
//	    up to the wall, and that Back retraces it all, whatever a frame in between does to a placement's last bits;
//	    and what the telescope tiling and spaces without walls refuse.
//	4.  The text:  the distances, against the program's own and against flying to the wall ahead.
//
//	usage:	test-maps layout <windows>
//			test-maps draw <views in each space> <space.gen> ...
//			test-maps moves <moves in each space> <space.gen> ...
//			test-maps refusals <hyperbolic.gen> <space without walls.gen> ...
//			test-maps picture <space.gen> <out.svg> <width> <height> <x> <y> <z> <yaw> <pitch> <roll> <field of view> <light> <objects>
//																		no test:  the maps to look at, for an observer at (x, y, z) of P
#include "CurvedSpacesMaps.h"
#include "GeometryGamesUtilities-Common.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

extern ModelData *LoadSpace(const char *aPath, double aBuildRadius);

static unsigned int	gFailures	= 0,
					gChecks		= 0;
#define CHECK(cond, ...)	do { gChecks++; if (!(cond)) { gFailures++; if (gFailures <= 40) { printf("    FAIL: "); printf(__VA_ARGS__); printf("\n"); } } } while (0)

static const char *SpaceName(const char *aPath)
{
	return (strrchr(aPath, '/') != NULL ? strrchr(aPath, '/') + 1 : aPath);
}

static uint64_t	gRandom = 0x2545F4914F6CDD1Dull;
static double Random(void)	//	in [0, 1), the same numbers on every run
{
	gRandom ^= gRandom << 13;
	gRandom ^= gRandom >> 7;
	gRandom ^= gRandom << 17;
	return (double) (gRandom >> 11) * (1.0 / 9007199254740992.0);
}

static double Between(double aLow, double aHigh)
{
	return aLow + (aHigh - aLow) * Random();
}

static MapsPicture	gPicture,
					gOther;


//	------------------------------------------------------------------
//	The test's own geometry and its own copy of the maps' design
//	------------------------------------------------------------------

//	Across, up the page and through it, each a coordinate of the tile (0 = x, 1 = y, 2 = z), and the
//	sense of the last that points toward the reader:  the reader looks down from the top, in from the front,
//	and in from the right side.
static const struct
{
	const char		*itsTitle;
	unsigned int	itsAcross,
					itsUp,
					itsThrough;
	double			itsToward;
} gOwnMaps[NUM_MAPS] =
{
	{"From above",		0, 2, 1, +1.0},
	{"From the front",	0, 1, 2, -1.0},
	{"From the side",	2, 1, 0, +1.0}
};
static const char	*gOwnSides[3][2] = {{"left", "right"}, {"bottom", "top"}, {"front", "back"}};	//	toward smaller and larger x, y, z

#define OWN_NAME_WIDTH	2.3		//	the room for the longest name beside the tile, "front" or "back", in units of its type's size (test 24 measures them on a Mac)
#define OWN_SLAB		0.10	//	an object shows within this much of the tile's reach from the cut

//	The colors, dark and light background.
typedef struct
{
	float	itsPage[4],
			itsGround[4],
			itsCut[4],
			itsView[4],
			itsMiddle[4],
			itsText[4],
			itsObjects[4],
			itsYou[4],
			itsYouEdge[4],
			itsArrow[4],
			itsPlanes[3][4];
	double	itsWallSaturation,
			itsWallLightness;
} OwnColors;
static const OwnColors	gOwnColors[2] =
{
	{
		{0.0902f, 0.0980f, 0.1098f, 1.0f}, {0.1176f, 0.1294f, 0.1412f, 1.0f}, {0.19f, 0.20f, 0.24f, 1.0f}, {0.42f, 0.41f, 0.30f, 1.0f},
		{0.42f, 0.43f, 0.48f, 1.0f}, {0.80f, 0.80f, 0.83f, 1.0f}, {0.88f, 0.87f, 0.80f, 1.0f}, {1.00f, 1.00f, 1.00f, 1.0f},
		{0.00f, 0.00f, 0.00f, 1.0f}, {1.00f, 0.86f, 0.25f, 1.0f},
		{{0.40f, 0.76f, 0.98f, 1.0f}, {0.98f, 0.66f, 0.20f, 1.0f}, {0.95f, 0.58f, 0.82f, 1.0f}}, 0.70, 0.60
	},
	{
		{1.0000f, 1.0000f, 1.0000f, 1.0f}, {0.9569f, 0.9686f, 0.9765f, 1.0f}, {0.86f, 0.87f, 0.90f, 1.0f}, {1.00f, 0.94f, 0.66f, 1.0f},
		{0.55f, 0.56f, 0.60f, 1.0f}, {0.20f, 0.20f, 0.23f, 1.0f}, {0.30f, 0.30f, 0.34f, 1.0f}, {0.00f, 0.00f, 0.00f, 1.0f},
		{1.00f, 1.00f, 1.00f, 1.0f}, {0.75f, 0.12f, 0.05f, 1.0f},
		{{0.00f, 0.40f, 0.65f, 1.0f}, {0.72f, 0.36f, 0.00f, 1.0f}, {0.62f, 0.18f, 0.46f, 1.0f}}, 0.75, 0.42
	}
};

static bool IsColor(const MapColor *aColor, const float aWanted[4], double anAlpha)
{
	return (fabs(aColor->itsRed   - aWanted[0]) < 0.002
		 && fabs(aColor->itsGreen - aWanted[1]) < 0.002
		 && fabs(aColor->itsBlue  - aWanted[2]) < 0.002
		 && fabs(aColor->itsAlpha - aWanted[3] * anAlpha) < 0.002);
}

static double HueOf(double r, double g, double b)	//	0 = red, 1/3 = green, 2/3 = blue;  -1 for a gray
{
	double	theMax	= fmax(r, fmax(g, b)),
			theMin	= fmin(r, fmin(g, b)),
			theHue;

	if (theMax - theMin < 1.0e-6)
		return -1.0;
	if (theMax == r)
		theHue = (g - b) / (theMax - theMin);
	else if (theMax == g)
		theHue = 2.0 + (b - r) / (theMax - theMin);
	else
		theHue = 4.0 + (r - g) / (theMax - theMin);
	theHue /= 6.0;
	return theHue - floor(theHue);
}

static double HueDifference(double aHue, double anotherHue)
{
	double	d = fabs(aHue - anotherHue);

	return fmin(d, 1.0 - d);
}

static double Curvature(ModelData *md)
{
	return (md->itsSpaceType == SpaceSpherical ? +1.0 : (md->itsSpaceType == SpaceFlat ? 0.0 : -1.0));
}

static double Product(double k, const double u[4], const double v[4])
{
	return u[0]*v[0] + u[1]*v[1] + u[2]*v[2] + k*u[3]*v[3];
}

static void Shown(ModelData *md, const double X[4], double aShown[3])
{
	//	What the maps show of a point of the space, on all three axes.
	double			d = X[3] + (md->itsSpaceType == SpaceSpherical ? 1.0 : 0.0);
	unsigned int	j;

	for (j = 0; j < 3; j++)
		aShown[j] = X[j] / d;
}

static bool Unshown(
	ModelData		*md,
	unsigned int	aMap,
	double			anAcross,	//	what the map shows
	double			anUp,
	double			aThrough,	//	x/w, y/w or z/w, the cut's own
	double			X[4])		//	output:  the point of the space, normalized
{
	//	The point of the cut that the map shows there.  In a spherical space the place on the map is
	//	x/(1 + w) = (x/w) / (1 + 1/w), and bisection finds 1/w = √(1 + (x/w)² + (y/w)² + (z/w)²).
	double			k	= Curvature(md),
					a,
					b,
					s,
					lo,
					hi,
					mid;
	unsigned int	i;

	s = 1.0;
	if (md->itsSpaceType == SpaceSpherical)
	{
		if (anAcross*anAcross + anUp*anUp >= 1.0)
			return false;	//	beyond the half of the 3-sphere around the tile's center
		lo = 2.0;
		hi = 1.0e12;
		for (i = 0; i < 200; i++)
		{
			mid = (hi > 4.0*lo ? sqrt(lo*hi) : 0.5*(lo + hi));
			//	1 + 1/w grows with mid slower than mid does.
			if (1.0 + sqrt(1.0 + mid*mid*(anAcross*anAcross + anUp*anUp) + aThrough*aThrough) > mid)
				lo = mid;
			else
				hi = mid;
		}
		s = lo;
	}
	a = s * anAcross;
	b = s * anUp;
	if ( ! (1.0 + k*(a*a + b*b + aThrough*aThrough) > 0.0) )
		return false;	//	beyond the end of a hyperbolic space
	X[3]						= 1.0 / sqrt(1.0 + k*(a*a + b*b + aThrough*aThrough));
	X[gOwnMaps[aMap].itsAcross]	= a * X[3];
	X[gOwnMaps[aMap].itsUp]		= b * X[3];
	X[gOwnMaps[aMap].itsThrough]= aThrough * X[3];
	return true;
}

static double OwnReach(ModelData *md)
{
	//	The farthest that the tile's points lie from its center on a map, along the axes.
	Vector			theVertices[1024];
	unsigned int	n,
					i,
					j;
	double			theReach	= 0.0;

	if (md->itsSpaceType == SpaceSpherical)
		return tan(0.5 * DirichletDomainOutradius(md->itsDirichletDomain));
	n = GetDirichletDomainVertices(md->itsDirichletDomain, 1024, theVertices);
	for (i = 0; i < n; i++)
		for (j = 0; j < 3; j++)
			theReach = fmax(theReach, fabs(theVertices[i].v[j] / theVertices[i].v[3]));
	return theReach;
}

typedef struct
{
	double	itsCenter[2],	//	in the window
			itsScale,		//	points for a unit of what the map shows
			itsUnit;		//	the sizes of the lines and dots grow with the map
} OwnPlace;

static double RoomBesideNames(const MapsLayout *aLayout)
{
	//	How far from a map's center the names of the sides begin, which stand 3 points from the square's edge.
	return 0.5*aLayout->itsMaps[0].itsWidth - 3.0 - OWN_NAME_WIDTH*aLayout->itsLabelSize;
}

static double OwnLineReach(const MapsLayout *aLayout)
{
	//	The lines for the other two maps' cuts end 2 points before the names
	//	(but in a map too small for the names, which the window's smallest size doesn't allow).
	return fmax(RoomBesideNames(aLayout) - 2.0, 0.30*aLayout->itsMaps[0].itsWidth);
}

static double OwnTileReach(const MapsLayout *aLayout)
{
	//	The tile's farthest walls lie the thickness of their line before that.
	return OwnLineReach(aLayout) - 4.0*aLayout->itsMaps[0].itsWidth/300.0;
}

static OwnPlace PlaceOfMap(const MapsLayout *aLayout, unsigned int aMap, double aReach)
{
	const MapRect	*r = &aLayout->itsMaps[aMap];
	OwnPlace		thePlace;

	thePlace.itsCenter[0]	= r->itsLeft + 0.5*r->itsWidth;
	thePlace.itsCenter[1]	= r->itsTop  + 0.5*r->itsHeight;
	thePlace.itsScale		= OwnTileReach(aLayout) / aReach;
	thePlace.itsUnit		= r->itsWidth / 300.0;
	return thePlace;
}

static void ToWindow(const OwnPlace *aPlace, unsigned int aMap, const double aShown[3], double aPoint[2])
{
	aPoint[0] = aPlace->itsCenter[0] + aPlace->itsScale * aShown[gOwnMaps[aMap].itsAcross];
	aPoint[1] = aPlace->itsCenter[1] - aPlace->itsScale * aShown[gOwnMaps[aMap].itsUp];
}

static double Beyond(ModelData *md, const double X[4])
{
	//	The largest <wall, X> / |wall| / |X|:  negative inside the tile, 0 on a wall.
	static Vector	theWalls[512];
	unsigned int	n,
					i;
	double			theLargest	= -INFINITY,
					theValue;

	n = GetDirichletDomainFaces(md->itsDirichletDomain, 512, theWalls, NULL);
	for (i = 0; i < n && i < 512; i++)
	{
		theValue = (theWalls[i].v[0]*X[0] + theWalls[i].v[1]*X[1] + theWalls[i].v[2]*X[2] + theWalls[i].v[3]*X[3])
				 / sqrt(theWalls[i].v[0]*theWalls[i].v[0] + theWalls[i].v[1]*theWalls[i].v[1] + theWalls[i].v[2]*theWalls[i].v[2] + theWalls[i].v[3]*theWalls[i].v[3])
				 / sqrt(X[0]*X[0] + X[1]*X[1] + X[2]*X[2] + X[3]*X[3]);
		theLargest = fmax(theLargest, theValue);
	}
	return theLargest;
}

static double SecondBeyond(ModelData *md, const double X[4])
{
	//	The second largest.
	static Vector	theWalls[512];
	unsigned int	n,
					i;
	double			theLargest	= -INFINITY,
					theSecond	= -INFINITY,
					theValue;

	n = GetDirichletDomainFaces(md->itsDirichletDomain, 512, theWalls, NULL);
	for (i = 0; i < n && i < 512; i++)
	{
		theValue = (theWalls[i].v[0]*X[0] + theWalls[i].v[1]*X[1] + theWalls[i].v[2]*X[2] + theWalls[i].v[3]*X[3])
				 / sqrt(theWalls[i].v[0]*theWalls[i].v[0] + theWalls[i].v[1]*theWalls[i].v[1] + theWalls[i].v[2]*theWalls[i].v[2] + theWalls[i].v[3]*theWalls[i].v[3])
				 / sqrt(X[0]*X[0] + X[1]*X[1] + X[2]*X[2] + X[3]*X[3]);
		if (theValue > theLargest)
		{
			theSecond	= theLargest;
			theLargest	= theValue;
		}
		else
			theSecond = fmax(theSecond, theValue);
	}
	return theSecond;
}

//	The hues of the walls, from the mesh that the program draws them with.
typedef struct
{
	double			itsCorners[3][4],
					itsHue;
} WallPiece;
static WallPiece	*gPieces	= NULL;
static unsigned int	gNumPieces	= 0;

static void ReadWallPieces(ModelData *md)
{
	unsigned int	theNumVertices	= 0,
					theNumFacets	= 0,
					(*theFacets)[3]	= NULL,
					i,
					j;
	double			(*thePositions)[4]	= NULL,
					(*theTexCoords)[3]	= NULL,
					(*theColors)[4]		= NULL;

	MakeDirichletMesh(md->itsDirichletDomain, 0.0, true, &theNumVertices, &thePositions, &theTexCoords, &theColors, &theNumFacets, &theFacets);
	free(gPieces);
	gPieces		= (WallPiece *) malloc((theNumFacets + 1) * sizeof(WallPiece));
	gNumPieces	= theNumFacets;
	for (i = 0; i < theNumFacets; i++)
	{
		for (j = 0; j < 3; j++)
			memcpy(gPieces[i].itsCorners[j], thePositions[theFacets[i][j]], sizeof(gPieces[i].itsCorners[j]));
		gPieces[i].itsHue = HueOf(theColors[theFacets[i][0]][0], theColors[theFacets[i][0]][1], theColors[theFacets[i][0]][2]);
	}
	FreeDirichletMesh(&theNumVertices, &thePositions, &theTexCoords, &theColors, &theNumFacets, &theFacets);
}

static double Determinant4(double m[4][4])
{
	double			d	= 1.0,
					t;
	unsigned int	i,
					j,
					c,
					p;

	for (c = 0; c < 4; c++)
	{
		p = c;
		for (i = c + 1; i < 4; i++)
			if (fabs(m[i][c]) > fabs(m[p][c]))
				p = i;
		if (m[p][c] == 0.0)
			return 0.0;
		if (p != c)
		{
			for (j = 0; j < 4; j++) { t = m[p][j]; m[p][j] = m[c][j]; m[c][j] = t; }
			d = -d;
		}
		d *= m[c][c];
		for (i = c + 1; i < 4; i++)
		{
			t = m[i][c] / m[c][c];
			for (j = c; j < 4; j++)
				m[i][j] -= t * m[c][j];
		}
	}
	return d;
}

static bool WallHasHue(const double X[4], double aHue, double aTolerance)
{
	//	Is there a wall of that hue in whose plane X lies?  Four points lie in one plane of the
	//	space when the determinant of their coordinates is 0.
	unsigned int	i;
	double			m[4][4],
					theSize;

	for (i = 0; i < gNumPieces; i++)
	{
		if (HueDifference(gPieces[i].itsHue, aHue) > 0.004)
			continue;
		//	the volume over the triangle's own size, which gives a distance from its plane
		memcpy(m[0], X, sizeof(m[0]));
		memcpy(m[1], gPieces[i].itsCorners[0], sizeof(m[1]));
		memcpy(m[2], gPieces[i].itsCorners[1], sizeof(m[2]));
		memcpy(m[3], gPieces[i].itsCorners[2], sizeof(m[3]));
		{
			//	the triangle's hyperplane by its cofactors
			double			c[4],
							s[3][3];
			unsigned int	a,
							b,
							r;

			theSize = 0.0;
			for (a = 0; a < 4; a++)
			{
				for (r = 0; r < 3; r++)
					for (b = 0; b < 3; b++)
						s[r][b] = m[r + 1][b + (b >= a ? 1 : 0)];
				c[a] = s[0][0]*(s[1][1]*s[2][2] - s[1][2]*s[2][1]) - s[0][1]*(s[1][0]*s[2][2] - s[1][2]*s[2][0]) + s[0][2]*(s[1][0]*s[2][1] - s[1][1]*s[2][0]);
				theSize += c[a]*c[a];
			}
			theSize = sqrt(theSize * (X[0]*X[0] + X[1]*X[1] + X[2]*X[2] + X[3]*X[3]));
		}
		if (theSize < 1.0e-9)
			continue;	//	a sliver
		if (fabs(Determinant4(m)) < aTolerance * theSize)
			return true;
	}
	return false;
}


//	------------------------------------------------------------------
//	Observers drawn at random
//	------------------------------------------------------------------

static bool SameMatrix(const Matrix *aMatrix, const Matrix *anotherMatrix)
{
	return memcmp(aMatrix->m, anotherMatrix->m, sizeof(aMatrix->m)) == 0 && aMatrix->itsParity == anotherMatrix->itsParity;
}

static bool NearlySame(const Matrix *aMatrix, const Matrix *anotherMatrix)
{
	unsigned int	i,
					j;

	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			if ( ! (fabs(aMatrix->m[i][j] - anotherMatrix->m[i][j]) <= 1.0e-6 * (1.0 + fabs(anotherMatrix->m[i][j]))) )
				return false;
	return aMatrix->itsParity == anotherMatrix->itsParity;
}

static void RandomPlacement(ModelData *md, double aReach)
{
	//	Anywhere in the tile, sometimes at its center or at a wall, looking any way, or level, or straight along an axis.
	double			P[3]	= {0.0, 0.0, 0.0},
					X[4],
					k		= Curvature(md),
					theFar	= (md->itsSpaceType == SpaceSpherical ? tan(fmin(1.4, DirichletDomainOutradius(md->itsDirichletDomain))) : aReach),
					s,
					lo,
					hi;
	Vector			theVector;
	Matrix			theTurn,
					theTilt,
					theRoll,
					theSlide,
					thePlacement;
	unsigned int	i,
					j,
					theKind	= (unsigned int) (Random() * 10.0);

	for (i = 0; i < 100000; i++)
	{
		for (j = 0; j < 3; j++)
			P[j] = Between(-theFar, +theFar);
		if ( ! (1.0 + k*(P[0]*P[0] + P[1]*P[1] + P[2]*P[2]) > 0.0) )
			continue;
		X[0] = P[0];	X[1] = P[1];	X[2] = P[2];	X[3] = 1.0;
		if (Beyond(md, X) < 0.0)
			break;
	}
	if (theKind == 0)	//	the center
		P[0] = P[1] = P[2] = 0.0;
	if (theKind == 1)	//	right at a wall
	{
		lo = 1.0;	hi = 1.0e3;
		for (i = 0; i < 100; i++)
		{
			s = 0.5*(lo + hi);
			X[0] = s*P[0];	X[1] = s*P[1];	X[2] = s*P[2];	X[3] = 1.0;
			if (Beyond(md, X) < 0.0)
				lo = s;
			else
				hi = s;
		}
		for (j = 0; j < 3; j++)
			P[j] *= lo * (1.0 - 1.0e-9);
	}
	s = 1.0 / sqrt(1.0 + k*(P[0]*P[0] + P[1]*P[1] + P[2]*P[2]));
	for (j = 0; j < 3; j++)
		theVector.v[j] = s * P[j];
	theVector.v[3] = s;

	theKind = (unsigned int) (Random() * 10.0);
	MatrixRotation(&theRoll, 0.0, 0.0, (theKind < 3 ? 0.0 : Between(-PI, PI)));
	MatrixRotation(&theTilt, (theKind == 0 ? 0.5*PI : (theKind == 1 ? -0.5*PI : (theKind == 2 ? 0.0 : asin(Between(-1.0, 1.0))))), 0.0, 0.0);
	MatrixRotation(&theTurn, 0.0, (theKind < 2 ? 0.0 : (theKind == 2 ? 0.5*PI*floor(4.0*Random()) : Between(-PI, PI))), 0.0);
	MatrixTranslationToPoint(&theSlide, md->itsSpaceType, &theVector);
	MatrixProduct(&theRoll, &theTilt, &thePlacement);
	MatrixProduct(&thePlacement, &theTurn, &thePlacement);
	MatrixProduct(&thePlacement, &theSlide, &thePlacement);
	if (Random() < 0.3)	//	mirrored, as an observer is who came through a mirror or a wall of a space like Klein's
	{
		for (j = 0; j < 4; j++)
			thePlacement.m[0][j] = - thePlacement.m[0][j];
		thePlacement.itsParity = ImageNegative;
	}
	md->itsUserBodyPlacement = thePlacement;
}

static void RandomObjects(ModelData *md, bool aNewPointsFlag)
{
	//	Rows of objects at the tiles' centers, face centers and vertices, and several scattered, up to a thousand of them,
	//	the same in every tile or not, as many in every tile or not, and some tiles left empty (but never the observer's own).
	//	New points for the scattered ones take much longer than all the rest.
	unsigned int	s,
					theNumRows	= 1 + (unsigned int) (Random() * 3.0);

	while (aNewPointsFlag && SeveralKindsPresent(md) > 1)
		RemoveSeveralKind(md, (ObjectSlot) (ObjectSlotSeveral + 1));
	while (aNewPointsFlag && SeveralKindsPresent(md) < theNumRows)
		AddSeveralKind(md);
	theNumRows = SeveralKindsPresent(md);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		md->itsObjects[s].itsShown	= (Random() < 0.6);
		md->itsObjects[s].itsKind	= (Random() < 0.5 ? CenterpieceGalaxy : CenterpieceEarth);
		md->itsObjects[s].itsFillPercent	= (Random() < 0.5 ? 100.0 : Between(0.0, 100.0));
		if (IsSeveralSlot((ObjectSlot) s) && s < ObjectSlotSeveral + theNumRows)
			md->itsObjects[s].itsCountScatter	= (CountScatter) (3.0 * Random());
		if (IsSeveralSlot((ObjectSlot) s) && s < ObjectSlotSeveral + theNumRows && aNewPointsFlag)
		{
			md->itsObjects[s].itsCount				= 1 + (unsigned int) (exp(Random() * log(300.0)));
			md->itsObjects[s].itsDifferentPerTile	= (Random() < 0.5);
		}
	}
	(void) RefreshAllScatterPoints(md);
	if (AnyObjectsAtVertices(md) && md->itsVertexOwnership == NULL)
		RefreshVertexOwnership(md);	//	as SetObjectShown() does
	//	The maps must bring the tiles' fill up to date by themselves (see RefreshTileFill()).
}


//	------------------------------------------------------------------
//	Part 1:  the layout
//	------------------------------------------------------------------

static bool Apart(const MapRect *a, const MapRect *b)
{
	return (a->itsLeft + a->itsWidth  <= b->itsLeft + 1.0e-9 || b->itsLeft + b->itsWidth  <= a->itsLeft + 1.0e-9
		 || a->itsTop  + a->itsHeight <= b->itsTop  + 1.0e-9 || b->itsTop  + b->itsHeight <= a->itsTop  + 1.0e-9);
}

static double LargestMap(double aWidth, double aHeight, bool aRowFlag)
{
	//	The largest whole number of points across for which the arrangement fits, with 12 points around everything
	//	and a title over each map, by trying them all.
	unsigned int	n;
	double			theLargest	= 0.0,
					theTitle;

	for (n = 1; n < 4000; n++)
	{
		theTitle = 1.7 * fmin(26.0, fmax(13.0, 0.05 * n));
		if (aRowFlag ?
			(4.0*n + 60.0 <= aWidth && n + theTitle + 24.0 <= aHeight) :
			(2.0*n + 36.0 <= aWidth && 2.0*(n + theTitle) + 36.0 <= aHeight))
		{
			theLargest = n;
		}
	}
	return theLargest;
}

static void TestLayout(unsigned int aNumWindows)
{
	unsigned int	n,
					i,
					j,
					theNumRows	= 0;
	double			w,
					h,
					theSquareSide,
					theRowSide,
					theSide,
					x,
					y;
	MapsLayout		L;
	MapRect			theRects[7];
	MapKind			theMap,
					theFound;

	for (n = 0; n < aNumWindows; n++)
	{
		w = (n == 0 ? MAPS_MIN_WIDTH  : (n == 1 ? MAPS_START_WIDTH  : MAPS_MIN_WIDTH * pow(6.0, Random())));
		h = (n == 0 ? MAPS_MIN_HEIGHT : (n == 1 ? MAPS_START_HEIGHT : 260.0 * pow(8.0, Random())));
		if (n % 3 != 0)
		{
			w = floor(w);
			h = floor(h);
		}
		memset(&L, 0xFF, sizeof(L));
		LayOutMaps(w, h, &L);
		theSide = L.itsMaps[0].itsWidth;

		for (i = 0; i < 3; i++)
		{
			theRects[i]		= L.itsMaps[i];
			theRects[3 + i]	= L.itsTitles[i];
			CHECK(L.itsMaps[i].itsWidth == theSide && L.itsMaps[i].itsHeight == theSide && theSide >= 1.0,
				"window %g x %g:  map %u is %g x %g, map 0 is %g across", w, h, i, L.itsMaps[i].itsWidth, L.itsMaps[i].itsHeight, theSide);
			CHECK(L.itsTitles[i].itsLeft == L.itsMaps[i].itsLeft && fabs(L.itsTitles[i].itsTop + L.itsTitles[i].itsHeight - L.itsMaps[i].itsTop) < 1.0e-9
			   && L.itsTitles[i].itsHeight >= 1.5 * L.itsTitleSize,
				"window %g x %g:  title %u isn't right above its map", w, h, i);
		}
		theRects[6] = L.itsTextRect;
		for (i = 0; i < 7; i++)
		{
			CHECK(theRects[i].itsLeft >= 11.0 && theRects[i].itsLeft + theRects[i].itsWidth  <= w - 11.0
			   && theRects[i].itsTop  >= 11.0 && theRects[i].itsTop  + theRects[i].itsHeight <= h - 11.0,
				"window %g x %g:  part %u reaches the window's edge (%g, %g, %g, %g)", w, h, i,
				theRects[i].itsLeft, theRects[i].itsTop, theRects[i].itsWidth, theRects[i].itsHeight);
			for (j = 0; j < i; j++)
				CHECK(Apart(&theRects[i], &theRects[j]), "window %g x %g:  parts %u and %u overlap", w, h, j, i);
		}
		CHECK(L.itsTextRect.itsWidth >= theSide && L.itsTextRect.itsHeight >= theSide,
			"window %g x %g:  the text has %g x %g, a map %g", w, h, L.itsTextRect.itsWidth, L.itsTextRect.itsHeight, theSide);
		CHECK(L.itsMaps[MapFromFront].itsTop == L.itsMaps[MapFromSide].itsTop, "window %g x %g:  front and side aren't at the same height", w, h);
		if (L.itsRowFlag)
			CHECK(L.itsMaps[MapFromAbove].itsTop == L.itsMaps[MapFromFront].itsTop && L.itsMaps[MapFromAbove].itsLeft < L.itsMaps[MapFromFront].itsLeft
			   && L.itsMaps[MapFromFront].itsLeft < L.itsMaps[MapFromSide].itsLeft && L.itsMaps[MapFromSide].itsLeft < L.itsTextRect.itsLeft,
				"window %g x %g:  the row isn't in order", w, h);
		else
			CHECK(L.itsMaps[MapFromAbove].itsLeft == L.itsMaps[MapFromFront].itsLeft && L.itsMaps[MapFromAbove].itsTop < L.itsMaps[MapFromFront].itsTop
			   && L.itsMaps[MapFromFront].itsLeft < L.itsMaps[MapFromSide].itsLeft && L.itsTextRect.itsLeft == L.itsMaps[MapFromSide].itsLeft
			   && L.itsTextRect.itsTop < L.itsMaps[MapFromSide].itsTop,
				"window %g x %g:  the four parts aren't in order", w, h);

		//	as large as either arrangement allows
		theSquareSide	= LargestMap(w, h, false);
		theRowSide		= LargestMap(w, h, true);
		CHECK(theSide == fmax(theSquareSide, theRowSide) && L.itsRowFlag == (theRowSide > theSquareSide),
			"window %g x %g:  maps of %g points, where %g would fit in a square and %g in a row", w, h, theSide, theSquareSide, theRowSide);
		theNumRows += L.itsRowFlag;

		//	type that is easy to read:  15 points for a map 300 points across, and never small
		CHECK(L.itsTitleSize >= 13.0 && L.itsLabelSize >= 12.0 && L.itsTitleSize >= L.itsLabelSize && L.itsTitleSize <= 26.0,
			"window %g x %g:  type of %g and %g points", w, h, L.itsTitleSize, L.itsLabelSize);

		//	the tile as wide as the names beside it allow
		CHECK(fabs(L.itsTileReach - OwnTileReach(&L)) < 1.0e-9 && fabs(L.itsLineReach - OwnLineReach(&L)) < 1.0e-9 && L.itsTileReach >= 0.28*theSide,
			"window %g x %g:  the tile reaches %g points from a map's center and the lines %g", w, h, L.itsTileReach, L.itsLineReach);
		if (w >= MAPS_MIN_WIDTH && h >= MAPS_MIN_HEIGHT)
			CHECK(L.itsTileReach + 2.0*theSide/300.0 <= RoomBesideNames(&L) && L.itsLineReach + 1.0 <= RoomBesideNames(&L) && L.itsTileReach >= 0.34*theSide,
				"window %g x %g:  the names of the sides begin %g points from a map's center, the tile reaches %g and the lines %g", w, h,
				RoomBesideNames(&L), L.itsTileReach, L.itsLineReach);

		//	the map under a point
		for (i = 0; i < 20; i++)
		{
			x = Between(-20.0, w + 20.0);
			y = Between(-20.0, h + 20.0);
			theMap = NUM_MAPS;
			for (j = 0; j < 3; j++)
				if (x >= L.itsMaps[j].itsLeft && x < L.itsMaps[j].itsLeft + theSide && y >= L.itsMaps[j].itsTop && y < L.itsMaps[j].itsTop + theSide)
					theMap = (MapKind) j;
			theFound = MapAtPoint(&L, x, y);
			CHECK(theFound == theMap, "window %g x %g:  point (%g, %g) is on map %d, not %d", w, h, x, y, (int) theFound, (int) theMap);
		}
	}
	printf("  %u windows, %u of them with the maps in a row\n", aNumWindows, theNumRows);
}


//	------------------------------------------------------------------
//	Part 2:  the drawing
//	------------------------------------------------------------------

typedef struct
{
	const MapShape	*itsShapes[400];
	unsigned int	itsNumShapes;
} ShapeList;

static void ShapesOf(const MapsPicture *aPicture, int aMap, MapShapeKind aKind, const float aColor[4], double anAlpha, ShapeList *aList)
{
	unsigned int	i;

	aList->itsNumShapes = 0;
	for (i = 0; i < aPicture->itsNumShapes; i++)
		if (aPicture->itsShapes[i].itsMap == aMap && aPicture->itsShapes[i].itsKind == aKind
		 && IsColor(&aPicture->itsShapes[i].itsColor, aColor, anAlpha) && aList->itsNumShapes < 400)
			aList->itsShapes[aList->itsNumShapes++] = &aPicture->itsShapes[i];
}

static bool InPolygon(const MapsPicture *aPicture, const MapShape *aShape, double x, double y)
{
	const float		(*p)[2]	= &aPicture->itsPoints[aShape->itsFirstPoint];
	unsigned int	i,
					j;
	bool			theFlag	= false;

	for (i = 0, j = aShape->itsNumPoints - 1; i < aShape->itsNumPoints; j = i++)
		if ((p[i][1] > y) != (p[j][1] > y)
		 && x < (double) (p[j][0] - p[i][0]) * (y - p[i][1]) / (double) (p[j][1] - p[i][1]) + p[i][0])
			theFlag = ! theFlag;
	return theFlag;
}

static double DistanceToLine(const MapsPicture *aPicture, const MapShape *aShape, bool aClosedFlag, double x, double y)
{
	const float		(*p)[2]	= &aPicture->itsPoints[aShape->itsFirstPoint];
	double			theBest	= INFINITY,
					dx,
					dy,
					l2,
					s;
	unsigned int	i,
					j,
					n	= aShape->itsNumPoints;

	if (n == 1)
		return hypot(x - p[0][0], y - p[0][1]);
	for (i = 0; i < (aClosedFlag ? n : n - 1); i++)
	{
		j	= (i + 1) % n;
		dx	= (double) p[j][0] - p[i][0];
		dy	= (double) p[j][1] - p[i][1];
		l2	= dx*dx + dy*dy;
		s	= (l2 > 0.0 ? ((x - p[i][0])*dx + (y - p[i][1])*dy) / l2 : 0.0);
		s	= fmin(1.0, fmax(0.0, s));
		theBest = fmin(theBest, hypot(x - (p[i][0] + s*dx), y - (p[i][1] + s*dy)));
	}
	return theBest;
}

static void CheckWallLines(
	ModelData			*md,
	const MapsPicture	*aPicture,
	unsigned int		aMap,
	const OwnPlace		*aPlace,
	double				aThrough,		//	the cut's own coordinate
	const double		aStart[2],		//	a point inside the cut, across and up the map (of P)
	bool				aWallFlag,		//	the walls, in their hues, or the gray outline of the cut through the middle?
	const OwnColors		*aColors,
	const char			*aSpaceName,
	double				*aWorst)
{
	//	Every point of every line lies on a wall, of the line's hue, and around the tile no wall is missing.
	const float			theMiddleColor[4]	= {aColors->itsMiddle[0], aColors->itsMiddle[1], aColors->itsMiddle[2], aColors->itsMiddle[3]};
	const MapShape		*theLines[600];
	unsigned int		theNumLines	= 0,
						i,
						j,
						n;
	double				X[4],
						theAngle,
						s,
						lo,
						hi,
						k	= Curvature(md),
						theShown[3],
						theWindow[2],
						theNearest,
						theSecond,
						d,
						a,
						b,
						theLeast;
	const MapShape		*theNearestLine;
	double				theMax,
						theMin;

	for (i = 0; i < aPicture->itsNumShapes; i++)
	{
		const MapShape	*theShape = &aPicture->itsShapes[i];

		if (theShape->itsMap != (int) aMap || theShape->itsKind != MapShapeLine)
			continue;
		if (aWallFlag)
		{
			if (fabs(theShape->itsSize - 4.0*aPlace->itsUnit) > 1.0e-3)
				continue;
			//	in the walls' own saturation and lightness
			theMax = fmax(theShape->itsColor.itsRed, fmax(theShape->itsColor.itsGreen, theShape->itsColor.itsBlue));
			theMin = fmin(theShape->itsColor.itsRed, fmin(theShape->itsColor.itsGreen, theShape->itsColor.itsBlue));
			CHECK(fabs(0.5*(theMax + theMin) - aColors->itsWallLightness) < 0.01
			   && fabs((theMax - theMin) / (1.0 - fabs(theMax + theMin - 1.0)) - aColors->itsWallSaturation) < 0.02
			   && theShape->itsColor.itsAlpha == 1.0f,
				"%s, map %u:  a wall's color (%.3f, %.3f, %.3f) is off", aSpaceName, aMap, theShape->itsColor.itsRed, theShape->itsColor.itsGreen, theShape->itsColor.itsBlue);
		}
		else
		{
			if ( ! IsColor(&theShape->itsColor, theMiddleColor, 1.0) || fabs(theShape->itsSize - 1.0*aPlace->itsUnit) > 1.0e-3)
				continue;
		}
		if (theNumLines < 600)
			theLines[theNumLines++] = theShape;

		for (j = 0; j < theShape->itsNumPoints; j++)
		{
			a = (aPicture->itsPoints[theShape->itsFirstPoint + j][0] - aPlace->itsCenter[0]) / aPlace->itsScale;
			b = (aPlace->itsCenter[1] - aPicture->itsPoints[theShape->itsFirstPoint + j][1]) / aPlace->itsScale;
			if (md->itsSpaceType == SpaceSpherical && a*a + b*b >= 0.9999)
				continue;	//	on a lens's rim, where the map's edge is
			if ( ! Unshown(md, aMap, a, b, aThrough, X) )
			{
				CHECK(false, "%s, map %u:  a wall's line leaves the space", aSpaceName, aMap);
				continue;
			}
			d = Beyond(md, X);
			*aWorst = fmax(*aWorst, fabs(d));
			CHECK(fabs(d) < 2.0e-5, "%s, map %u:  a point of a wall's line lies %.2g beyond the tile", aSpaceName, aMap, d);
			if (aWallFlag)
				CHECK(WallHasHue(X, HueOf(theShape->itsColor.itsRed, theShape->itsColor.itsGreen, theShape->itsColor.itsBlue), 3.0e-5),
					"%s, map %u:  no wall of hue %.3f passes a point of its line", aSpaceName, aMap,
					HueOf(theShape->itsColor.itsRed, theShape->itsColor.itsGreen, theShape->itsColor.itsBlue));
		}
	}

	//	Out from the starting point, all around, to the first wall.
	for (n = 0; n < 40; n++)
	{
		theAngle = Between(0.0, 2.0*PI);
		lo = 0.0;
		hi = (md->itsSpaceType == SpaceHyperbolic ? 2.0 : (md->itsSpaceType == SpaceFlat ? 1.0e3 : 1.0e5));
		for (i = 0; i < 80; i++)
		{
			s = 0.5*(lo + hi);
			X[gOwnMaps[aMap].itsAcross]		= aStart[0] + s*cos(theAngle);
			X[gOwnMaps[aMap].itsUp]			= aStart[1] + s*sin(theAngle);
			X[gOwnMaps[aMap].itsThrough]	= aThrough;
			X[3]							= 1.0;
			if (1.0 + k*(X[0]*X[0] + X[1]*X[1] + X[2]*X[2]) > 0.0 && Beyond(md, X) < 0.0)
				lo = s;
			else
				hi = s;
		}
		if (md->itsSpaceType == SpaceSpherical && lo > 9.0e4)
			continue;	//	toward the rim of a lens, no wall is met before it
		theLeast = 1.0 / sqrt(1.0 + k*(X[0]*X[0] + X[1]*X[1] + X[2]*X[2]));
		for (j = 0; j < 4; j++)
			X[j] *= theLeast;
		Shown(md, X, theShown);
		ToWindow(aPlace, aMap, theShown, theWindow);
		theNearest		= INFINITY;
		theSecond		= INFINITY;
		theNearestLine	= NULL;
		for (i = 0; i < theNumLines; i++)
		{
			d = DistanceToLine(aPicture, theLines[i], false, theWindow[0], theWindow[1]);
			if (d < theNearest)
			{
				theSecond		= theNearest;
				theNearest		= d;
				theNearestLine	= theLines[i];
			}
			else
				theSecond = fmin(theSecond, d);
		}
		CHECK(theNearest < 0.3, "%s, map %u:  no line where a wall is, but one %.2f points away", aSpaceName, aMap, theNearest);
		if (aWallFlag && theNearestLine != NULL && theSecond > 0.5)
			CHECK(WallHasHue(X, HueOf(theNearestLine->itsColor.itsRed, theNearestLine->itsColor.itsGreen, theNearestLine->itsColor.itsBlue), 1.0e-6),
				"%s, map %u:  the wall met has another color than its line", aSpaceName, aMap);
	}
}

static double Distance(ModelData *md, const double X[4], const double Y[4]);

static void KeepObject(ModelData *md, const double X[4], double (*someObjects)[4], unsigned int *aNumObjects, unsigned int aMaxNumObjects)
{
	//	Once for each place:  at a mirror, or where walls meet, the tiles on all sides have their objects at the same point.
	unsigned int	i;

	if (X[3] <= 0.0 || Beyond(md, X) > 1.0e-7)
		return;	//	in another tile
	for (i = 0; i < *aNumObjects; i++)
		if (fabs(someObjects[i][0] - X[0]) + fabs(someObjects[i][1] - X[1]) + fabs(someObjects[i][2] - X[2]) + fabs(someObjects[i][3] - X[3]) < 1.0e-7)
			return;
	if (*aNumObjects < aMaxNumObjects)
		memcpy(someObjects[(*aNumObjects)++], X, 4*sizeof(double));
}

static bool OwnerShowsIt(ModelData *md, ObjectSlot aSlot, const Vector *aPlace)
{
	//	An object on a wall or at a corner of the observer's tile belongs to one of the tiles that meet there.
	//	Look at the place from each of them:  is it where that tile draws an object, and does the tile show the row?
	const bool		theFaceFlag		= (SlotDrawLocation(md, aSlot, true) == ObjectsAtFaceCenters);
	const double	theOutradius	= DirichletDomainOutradius(md->itsDirichletDomain);
	Matrix			theInverse;
	Vector			thePlace		= *aPlace,
					thePlaceInTile;
	const Vector	*theAnchor;
	Honeycell		*theCell;
	unsigned int	theNumOwners	= 0,
					i,
					k;
	bool			theShownFlag	= false;

	for (i = 0; i < md->itsHoneycomb->itsNumCells; i++)
	{
		theCell = &md->itsHoneycomb->itsCells[i];
		if (Distance(md, theCell->itsMatrix.m[3], thePlace.v) > theOutradius + 1.0e-6)
			continue;
		MatrixGeometricInverse(&theCell->itsMatrix, &theInverse);
		VectorTimesMatrix(&thePlace, &theInverse, &thePlaceInTile);
		for (k = 0; k < (theFaceFlag ? md->itsNumFaceCenters : md->itsNumVertexClasses); k++)
		{
			theAnchor = (theFaceFlag ? &md->itsFaceCenters[k] : &md->itsVertexRepresentatives[k]);
			if (Distance(md, theAnchor->v, thePlaceInTile.v) > 1.0e-5)
				continue;
			if (theFaceFlag ?
				(md->itsFaceCenterKinds[k] == FaceCenterSecondary
				 || (md->itsFaceCenterKinds[k] == FaceCenterSelfPaired && theCell->itsMatrix.itsParity != md->itsUserBodyPlacement.itsParity)) :
				(md->itsVertexOwnership != NULL && ((md->itsVertexOwnership[i] >> k) & 1) == 0))
				continue;
			theNumOwners++;
			theShownFlag = ! TileFillRowEmpty(theCell->itsFillWord, aSlot);
		}
	}
	CHECK(theNumOwners == 1, "an object on the tile's border belongs to %u tiles", theNumOwners);
	return theShownFlag;
}

static unsigned int CollectOwnObjects(ModelData *md, double (*someObjects)[4], unsigned int aMaxNumObjects)
{
	//	The objects in the observer's tile.  In a hyperbolic space, those that the de Sitter view collects to
	//	draw, brought from the view back to the tile.  In the others, as the GPU functions place them:  a tile with
	//	points of its own takes them from the pool in the order that its seed gives.
	static DeSitterObject	theObjects[DE_SITTER_MAX_OBJECTS];
	Matrix					theViewMatrix,
							theIdentity;
	Vector					theCenter	= {{0.0, 0.0, 0.0, 1.0}},
							thePlace,
							theVertices[1024];
	ObjectSlot				theGroup;
	uint32_t				theSeed;
	unsigned int			theNumObjects	= 0,
							theHome,
							s,
							n,
							i;
	bool					theCappedFlag;

	RefreshTileFill(md);
	MatrixIdentity(&theIdentity);
	theSeed = TileScatterSeed(&theIdentity);
	for (theHome = 0; theHome < md->itsHoneycomb->itsNumCells; theHome++)
		if (MatrixEquality(&md->itsHoneycomb->itsCells[theHome].itsMatrix, &theIdentity, 1.0e-6))
			break;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if ( ! ObjectIsShown(md, (ObjectSlot) s) || (IsSeveralSlot((ObjectSlot) s) && s >= ObjectSlotSeveral + SeveralKindsPresent(md)) )
			continue;
		if (md->itsSpaceType == SpaceHyperbolic)
		{
			MatrixGeometricInverse(&md->itsUserBodyPlacement, &theViewMatrix);
			n = CollectDeSitterObjects(md, (ObjectSlot) s, SlotDrawLocation(md, (ObjectSlot) s, true), &theViewMatrix,
										0.0, 0.0, 1.0, 0.0, theObjects, DE_SITTER_MAX_OBJECTS, &theCappedFlag);
			for (i = 0; i < n; i++)
			{
				VectorTimesMatrix(&theCenter, &theObjects[i].itsMatrix, &thePlace);
				VectorTimesMatrix(&thePlace, &md->itsUserBodyPlacement, &thePlace);
				KeepObject(md, thePlace.v, someObjects, &theNumObjects, aMaxNumObjects);
			}
			continue;
		}
		switch (SlotDrawLocation(md, (ObjectSlot) s, true))
		{
			case ObjectsAtCellCenters:
				KeepObject(md, theCenter.v, someObjects, &theNumObjects, aMaxNumObjects);
				break;

			case ObjectsAtFaceCenters:
				for (i = 0; i < md->itsNumFaceCenters; i++)
					if ( ! FillVaries(md, (ObjectSlot) s) || OwnerShowsIt(md, (ObjectSlot) s, &md->itsFaceCenters[i]))
						KeepObject(md, md->itsFaceCenters[i].v, someObjects, &theNumObjects, aMaxNumObjects);
				break;

			case ObjectsAtVertices:
				n = GetDirichletDomainVertices(md->itsDirichletDomain, 1024, theVertices);
				for (i = 0; i < n && md->itsNumVertexClasses > 0; i++)
					if ( ! FillVaries(md, (ObjectSlot) s) || OwnerShowsIt(md, (ObjectSlot) s, &theVertices[i]))
						KeepObject(md, theVertices[i].v, someObjects, &theNumObjects, aMaxNumObjects);
				break;

			case ObjectsScattered:
				theGroup = PointsSlot(md, (ObjectSlot) s);
				n = SeveralCap(md, (ObjectSlot) s);
				if (TileFillActive(md) && theHome < md->itsHoneycomb->itsNumCells)
					n = (unsigned int) fmin(n, CellSeveralCount(md->itsHoneycomb, theHome, s - ObjectSlotSeveral));
				for (i = SeveralCapFirst(md, (ObjectSlot) s); n-- > 0; i++)
				{
					if (md->itsObjects[theGroup].itsDifferentPerTile)
						KeepObject(md, md->itsScatterPool[theGroup][((theSeed & 0xFFFFu) + i*(theSeed >> 16)) % SCATTER_POOL_SIZE].v, someObjects, &theNumObjects, aMaxNumObjects);
					else if (i < md->itsNumScatterPoints[theGroup])
						KeepObject(md, md->itsScatterPoints[theGroup][i].v, someObjects, &theNumObjects, aMaxNumObjects);
				}
				break;
		}
	}
	return theNumObjects;
}

static void CheckObjects(
	ModelData			*md,
	const MapsPicture	*aPicture,
	unsigned int		aMap,
	const OwnPlace		*aPlace,
	double				aReach,
	const double		anObserver[3],	//	as shown
	const OwnColors		*aColors,
	const double		(*someObjects)[4],
	unsigned int		aNumObjects,
	const char			*aSpaceName,
	unsigned int		*aCount)
{
	//	Each object near the cut has its dot, large and bright within half the way, and there are no other dots.
	ShapeList		theDots[2];
	static double	thePlaces[2][20000][2];
	unsigned int	theClass,
					theNumDots[2]	= {0, 0},
					theNumPlaces[2]	= {0, 0},
					i,
					j,
					n;
	double			theShown[3],
					theWindow[2],
					d,
					theBest;
	bool			theEdgeFlag;

	ShapesOf(aPicture, (int) aMap, MapShapeDots, aColors->itsObjects, 0.55, &theDots[0]);
	ShapesOf(aPicture, (int) aMap, MapShapeDots, aColors->itsObjects, 1.00, &theDots[1]);
	for (theClass = 0; theClass < 2; theClass++)
		for (j = 0; j < theDots[theClass].itsNumShapes; j++)
		{
			for (i = 0; i < theDots[theClass].itsShapes[j]->itsNumPoints; i++)
			{
				const float	(*p)[2] = &aPicture->itsPoints[theDots[theClass].itsShapes[j]->itsFirstPoint];

				for (n = 0; n < i && hypot(p[n][0] - p[i][0], p[n][1] - p[i][1]) > 1.0e-3; n++)
					;
				theNumDots[theClass] += (n == i);	//	each place once
			}
			CHECK(fabs(theDots[theClass].itsShapes[j]->itsSize - (theClass == 0 ? 2.6 : 3.8)*aPlace->itsUnit) < 1.0e-3,
				"%s, map %u:  the objects' dots have the radius %g", aSpaceName, aMap, theDots[theClass].itsShapes[j]->itsSize);
		}

	theEdgeFlag = false;
	for (i = 0; i < aNumObjects; i++)
	{
		if (someObjects[i][3] < 1.0e-5)
			continue;	//	on a lens's rim
		Shown(md, someObjects[i], theShown);
		d = fabs(theShown[gOwnMaps[aMap].itsThrough] - anObserver[gOwnMaps[aMap].itsThrough]) / (OWN_SLAB * aReach);
		if (fabs(d - 0.5) < 1.0e-5 || fabs(d - 1.0) < 1.0e-5)
		{
			theEdgeFlag = true;	//	rounding decides
			continue;
		}
		if (d > 1.0)
			continue;
		theClass = (d < 0.5 ? 1 : 0);
		ToWindow(aPlace, aMap, theShown, theWindow);
		for (n = 0; n < theNumPlaces[theClass] && hypot(thePlaces[theClass][n][0] - theWindow[0], thePlaces[theClass][n][1] - theWindow[1]) > 1.0e-3; n++)
			;	//	two may lie one behind the other
		if (n == theNumPlaces[theClass] && n < 20000)
			memcpy(thePlaces[theClass][theNumPlaces[theClass]++], theWindow, sizeof(theWindow));
		theBest = INFINITY;
		for (j = 0; j < theDots[theClass].itsNumShapes; j++)
			for (n = 0; n < theDots[theClass].itsShapes[j]->itsNumPoints; n++)
				theBest = fmin(theBest, hypot(theWindow[0] - aPicture->itsPoints[theDots[theClass].itsShapes[j]->itsFirstPoint + n][0],
											  theWindow[1] - aPicture->itsPoints[theDots[theClass].itsShapes[j]->itsFirstPoint + n][1]));
		CHECK(theBest < 0.01, "%s, map %u:  an object near the cut has no dot (the nearest is %.3g points away)", aSpaceName, aMap, theBest);
	}
	if ( ! theEdgeFlag )
		CHECK(theNumDots[0] == theNumPlaces[0] && theNumDots[1] == theNumPlaces[1],
			"%s, map %u:  %u faint and %u bright dots for %u and %u objects", aSpaceName, aMap, theNumDots[0], theNumDots[1], theNumPlaces[0], theNumPlaces[1]);
	*aCount += theNumDots[0] + theNumDots[1];
}

static void CheckObserver(
	ModelData			*md,
	const MapsPicture	*aPicture,
	unsigned int		aMap,
	const OwnPlace		*aPlace,
	const double		anObserver[3],	//	as shown
	const OwnColors		*aColors,
	const char			*aSpaceName,
	double				*aWorstAngle)
{
	//	The dot, and the arrow against flying ahead by a hair.
	const double	theStep	= 1.0e-5;
	ShapeList		theDots,
					theEdges,
					theShaft,
					theHead,
					theCross;
	double			theWindow[2],
					theAhead[2][3],
					theDirection[3],
					theLength,
					theShare,
					theThrough,
					x,
					y,
					theAngle;
	Matrix			theIncrement,
					theMoved;
	unsigned int	i,
					j;

	ToWindow(aPlace, aMap, anObserver, theWindow);
	ShapesOf(aPicture, (int) aMap, MapShapeDots, aColors->itsYou,		1.0, &theDots);
	ShapesOf(aPicture, (int) aMap, MapShapeDots, aColors->itsYouEdge,	1.0, &theEdges);
	ShapesOf(aPicture, (int) aMap, MapShapeLine, aColors->itsArrow,		1.0, &theShaft);
	ShapesOf(aPicture, (int) aMap, MapShapeArea, aColors->itsArrow,		1.0, &theHead);
	ShapesOf(aPicture, (int) aMap, MapShapeLine, aColors->itsYouEdge,	1.0, &theCross);

	CHECK(theDots.itsNumShapes == 1 && theDots.itsShapes[0]->itsNumPoints == 1 && fabs(theDots.itsShapes[0]->itsSize - 7.0*aPlace->itsUnit) < 1.0e-3
	   && hypot(aPicture->itsPoints[theDots.itsShapes[0]->itsFirstPoint][0] - theWindow[0], aPicture->itsPoints[theDots.itsShapes[0]->itsFirstPoint][1] - theWindow[1]) < 1.0e-3,
		"%s, map %u:  the dot isn't where you are", aSpaceName, aMap);
	CHECK(theEdges.itsNumShapes >= 1 && fabs(theEdges.itsShapes[0]->itsSize - 8.5*aPlace->itsUnit) < 1.0e-3 && theDots.itsNumShapes == 1 && theEdges.itsShapes[0] < theDots.itsShapes[0],
		"%s, map %u:  the dot has no ring", aSpaceName, aMap);

	//	which way you look, among what the maps show:  fly a hair ahead and a hair back
	for (i = 0; i < 2; i++)
	{
		MatrixTranslation(&theIncrement, md->itsSpaceType, 0.0, 0.0, (i == 0 ? -theStep : +theStep));
		MatrixProduct(&theIncrement, &md->itsUserBodyPlacement, &theMoved);
		Shown(md, theMoved.m[3], theAhead[i]);
	}
	theLength = 0.0;
	for (j = 0; j < 3; j++)
	{
		theDirection[j]	 = (theAhead[1][j] - theAhead[0][j]) / (2.0*theStep);
		theLength		+= theDirection[j]*theDirection[j];
	}
	theLength	= sqrt(theLength);
	x			= theDirection[gOwnMaps[aMap].itsAcross] / theLength;
	y			= - theDirection[gOwnMaps[aMap].itsUp]   / theLength;
	theThrough	= gOwnMaps[aMap].itsToward * theDirection[gOwnMaps[aMap].itsThrough] / theLength;
	theShare	= hypot(x, y);
	if (fabs(theShare - 0.15) > 1.0e-5)
	{
		CHECK(theShaft.itsNumShapes == (theShare > 0.15 ? 1 : 0) && theHead.itsNumShapes == (theShare > 0.15 ? 1 : 0),
			"%s, map %u:  %u arrows, looking %.3f along the page", aSpaceName, aMap, theHead.itsNumShapes, theShare);
		if (theShare > 0.15 && theHead.itsNumShapes == 1 && theShaft.itsNumShapes == 1)
		{
			const float	*theTip		= aPicture->itsPoints[theHead.itsShapes[0]->itsFirstPoint],
						*theFoot	= aPicture->itsPoints[theShaft.itsShapes[0]->itsFirstPoint],
						*theNeck	= aPicture->itsPoints[theShaft.itsShapes[0]->itsFirstPoint + 1];
			double		tx			= theTip[0] - theWindow[0],
						ty			= theTip[1] - theWindow[1];

			theAngle		= fabs(atan2(tx*y - ty*x, tx*x + ty*y));
			*aWorstAngle	= fmax(*aWorstAngle, theAngle);
			CHECK(theAngle < 1.0e-3, "%s, map %u:  the arrow is off by %.2g radians", aSpaceName, aMap, theAngle);
			CHECK(fabs(hypot(tx, ty) - 58.0*aPlace->itsUnit*theShare) < 0.01, "%s, map %u:  the arrow is %.2f points long, not %.2f",
				aSpaceName, aMap, hypot(tx, ty), 58.0*aPlace->itsUnit*theShare);
			CHECK(hypot(theFoot[0] - theWindow[0], theFoot[1] - theWindow[1]) < 1.0e-3 && fabs((theNeck[0] - theWindow[0])*y - (theNeck[1] - theWindow[1])*x) < 0.01
			   && hypot(theNeck[0] - theWindow[0], theNeck[1] - theWindow[1]) <= hypot(tx, ty),
				"%s, map %u:  the arrow's shaft is off", aSpaceName, aMap);
			CHECK(theHead.itsShapes[0]->itsNumPoints == 3 && theShaft.itsShapes[0] < theHead.itsShapes[0] && theHead.itsShapes[0] < theDots.itsShapes[0],
				"%s, map %u:  the arrow's parts are out of order", aSpaceName, aMap);
		}
	}
	if (fabs(fabs(theThrough) - 0.5) > 1.0e-5)
	{
		CHECK(theEdges.itsNumShapes == (theThrough > +0.5 ? 2 : 1), "%s, map %u:  the tip of the arrow %s, looking %.2f out of the page", aSpaceName, aMap,
			(theEdges.itsNumShapes == 2 ? "shows" : "is missing"), theThrough);
		CHECK(theCross.itsNumShapes == (theThrough < -0.5 ? 2 : 0), "%s, map %u:  the arrow's feathers %s, looking %.2f out of the page", aSpaceName, aMap,
			(theCross.itsNumShapes == 2 ? "show" : "are missing"), theThrough);
	}
}

static void CheckBorderObjects(ModelData *md, double aReach, const char *aSpaceName, unsigned int aNumTold[2])
{
	//	When some tiles are empty, an object on a wall or at a corner of the observer's tile shows if and only if
	//	the tile that it belongs to isn't empty.  So look at each such place in turn, from where a map is cut close by it.
	static double	theObjects[20000][4];
	static Vector	thePlaces[1024 + MAX_FACE_CENTERS];
	MapsLayout		L;
	OwnPlace		thePlace;
	ShapeList		theDots;
	Vector			theVector;
	double			P[3],
					X[4],
					theShown[3],
					theOther[3],
					theObserver[3],
					theWindow[2],
					theOtherWindow[2],
					s;
	const double	k	= Curvature(md);
	unsigned int	theNumPlaces,
					theNumObjects,
					theRound,
					theTry,
					i,
					j,
					m,
					n;
	bool			theWantedFlag,
					theDrawnFlag,
					theMirrorFlag;

	LayOutMaps(720.0, 770.0, &L);
	md->itsLightBackgroundFlag = false;
	theNumPlaces = GetDirichletDomainVertices(md->itsDirichletDomain, 1024, thePlaces);
	for (i = 0; i < md->itsNumFaceCenters; i++)
		thePlaces[theNumPlaces++] = md->itsFaceCenters[i];

	for (theRound = 0; theRound < 4; theRound++)
	{
		for (j = 0; j < NUM_OBJECT_SLOTS; j++)
			md->itsObjects[j].itsShown = (j == ObjectSlotFace || j == ObjectSlotVertex);
		md->itsObjects[ObjectSlotFace	].itsFillPercent = Between(30.0, 70.0);
		md->itsObjects[ObjectSlotVertex	].itsFillPercent = Between(30.0, 70.0);
		if (md->itsVertexOwnership == NULL)
			RefreshVertexOwnership(md);
		theMirrorFlag = (theRound % 2 == 1);
		md->itsUserBodyPlacement = (Matrix){{{1.0, 0.0, 0.0, 0.0}, {0.0, 1.0, 0.0, 0.0}, {0.0, 0.0, 1.0, 0.0}, {0.0, 0.0, 0.0, 1.0}}, (theMirrorFlag ? ImageNegative : ImagePositive)};
		if (theMirrorFlag)
			md->itsUserBodyPlacement.m[0][0] = -1.0;
		theNumObjects = CollectOwnObjects(md, theObjects, 20000);

		for (i = 0; i < theNumPlaces; i++)
		{
			if (thePlaces[i].v[3] < 0.05)
				continue;	//	on a lens's rim
			m = (unsigned int) (Random() * 3.0);
			Shown(md, thePlaces[i].v, theShown);
			for (theTry = 0; theTry < 300; theTry++)
			{
				for (j = 0; j < 3; j++)
					P[j] = thePlaces[i].v[j] / thePlaces[i].v[3] * Between(0.0, 1.0) + Between(-0.3, +0.3) * aReach;
				P[gOwnMaps[m].itsThrough] = thePlaces[i].v[gOwnMaps[m].itsThrough] / thePlaces[i].v[3] * 0.97;
				s = 1.0 + k*(P[0]*P[0] + P[1]*P[1] + P[2]*P[2]);
				X[0] = P[0];	X[1] = P[1];	X[2] = P[2];	X[3] = 1.0;
				if (s > 0.0 && Beyond(md, X) < 0.0)
					break;
			}
			if (theTry == 300)
				continue;
			for (j = 0; j < 4; j++)
				theVector.v[j] = X[j] / sqrt(s);
			MatrixTranslationToPoint(&md->itsUserBodyPlacement, md->itsSpaceType, &theVector);
			if (theMirrorFlag)
			{
				for (j = 0; j < 4; j++)
					md->itsUserBodyPlacement.m[0][j] = - md->itsUserBodyPlacement.m[0][j];
				md->itsUserBodyPlacement.itsParity = ImageNegative;
			}
			Shown(md, theVector.v, theObserver);
			if (fabs(theShown[gOwnMaps[m].itsThrough] - theObserver[gOwnMaps[m].itsThrough]) > 0.9 * OWN_SLAB * aReach)
				continue;	//	too far from the cut

			DrawMaps(md, 1000.0, 800.0, &L, &gPicture);
			thePlace = PlaceOfMap(&L, m, aReach);
			ToWindow(&thePlace, m, theShown, theWindow);
			theWantedFlag = false;
			for (n = 0; n < theNumObjects; n++)	//	this one, or another in front of it or behind
			{
				Shown(md, theObjects[n], theOther);
				ToWindow(&thePlace, m, theOther, theOtherWindow);
				if (theObjects[n][3] > 1.0e-5
				 && hypot(theOtherWindow[0] - theWindow[0], theOtherWindow[1] - theWindow[1]) < 0.01
				 && fabs(theOther[gOwnMaps[m].itsThrough] - theObserver[gOwnMaps[m].itsThrough]) <= OWN_SLAB * aReach)
				{
					theWantedFlag = true;
				}
			}
			theDrawnFlag = false;
			for (n = 0; n < 2; n++)
			{
				unsigned int	a,
								b;

				ShapesOf(&gPicture, (int) m, MapShapeDots, gOwnColors[0].itsObjects, (n == 0 ? 0.55 : 1.0), &theDots);
				for (a = 0; a < theDots.itsNumShapes; a++)
					for (b = 0; b < theDots.itsShapes[a]->itsNumPoints; b++)
						if (hypot(gPicture.itsPoints[theDots.itsShapes[a]->itsFirstPoint + b][0] - theWindow[0],
								  gPicture.itsPoints[theDots.itsShapes[a]->itsFirstPoint + b][1] - theWindow[1]) < 0.01)
							theDrawnFlag = true;
			}
			CHECK(theDrawnFlag == theWantedFlag, "%s, map %u:  an object on the tile's border %s, but the view %s", aSpaceName, m,
				(theDrawnFlag ? "shows" : "doesn't show"), (theWantedFlag ? "has it" : "doesn't"));
			aNumTold[theWantedFlag ? 0 : 1]++;
		}
	}
}

static double AreaOfCut(const OwnColors *aColors, unsigned int aMap)	//	in square points, as gPicture has it
{
	ShapeList		theCut;
	const float		(*p)[2];
	double			theArea	= 0.0;
	unsigned int	i,
					j,
					n;

	ShapesOf(&gPicture, (int) aMap, MapShapeArea, aColors->itsCut, 1.0, &theCut);
	if (theCut.itsNumShapes != 1)
		return 0.0;
	p	= &gPicture.itsPoints[theCut.itsShapes[0]->itsFirstPoint];
	n	= theCut.itsShapes[0]->itsNumPoints;
	for (i = 0; i < n; i++)
	{
		j = (i + 1) % n;
		theArea += 0.5 * ((p[i][0] - p[0][0])*(p[j][1] - p[0][1]) - (p[j][0] - p[0][0])*(p[i][1] - p[0][1]));
	}
	return fabs(theArea);
}

static void CheckAtWalls(ModelData *md, const char *aSpaceName)
{
	//	On a wall, exactly or to a rounding, or past it by less than the program notices (see RESTORING_EPSILON),
	//	the maps are those from just inside the wall, also a map that's cut along the wall.
	static const double	theHairs[4]	= {-1.0e-5, -1.0e-12, 0.0, +3.0e-10};
	MapsLayout			L;
	double				P[3],
						X[4],
						theAreas[4][3],
						s,
						lo,
						hi;
	const double		k	= Curvature(md);
	Vector				theVector;
	unsigned int		theWay,
						h,
						i,
						j;

	LayOutMaps(720.0, 770.0, &L);
	md->itsLightBackgroundFlag = false;
	for (theWay = 0; theWay < 6; theWay++)	//	from the tile's center to the right, to the left, up, down, ahead and back
	{
		for (j = 0; j < 3; j++)
			P[j] = (j == theWay / 2 ? (theWay % 2 == 0 ? +1.0 : -1.0) : 0.0);
		lo = 0.0;	hi = 1.0e3;
		for (i = 0; i < 100; i++)
		{
			s = 0.5*(lo + hi);
			X[0] = s*P[0];	X[1] = s*P[1];	X[2] = s*P[2];	X[3] = 1.0;
			if (1.0 + k*s*s > 0.0 && Beyond(md, X) < 0.0)
				lo = s;
			else
				hi = s;
		}
		if (lo > 100.0)
			continue;	//	along a lens, which has no wall there
		for (h = 0; h < 4; h++)
		{
			s = lo * (1.0 + theHairs[h]);
			for (j = 0; j < 3; j++)
				theVector.v[j] = s * P[j] / sqrt(1.0 + k*s*s);
			theVector.v[3] = 1.0 / sqrt(1.0 + k*s*s);
			MatrixTranslationToPoint(&md->itsUserBodyPlacement, md->itsSpaceType, &theVector);
			DrawMaps(md, 1000.0, 800.0, &L, &gPicture);
			for (i = 0; i < 3; i++)
			{
				theAreas[h][i] = AreaOfCut(&gOwnColors[0], i);
				CHECK(fabs(theAreas[h][i] - theAreas[0][i]) < 0.001 * L.itsMaps[i].itsWidth * L.itsMaps[i].itsHeight,
					"%s, map %u:  at a wall the cut has %.1f square points, and just inside it %.1f", aSpaceName, i, theAreas[h][i], theAreas[0][i]);
			}
		}
	}
}

static void TestDraw(unsigned int aNumViews, const char *aPath)
{
	ModelData		*md	= LoadSpace(aPath, 0.0);
	const char		*theName	= SpaceName(aPath);
	unsigned int	v,
					m,
					i,
					n,
					theNumObjects,
					theNumDots	= 0,
					theNumInTile	= 0,
					theNumInView	= 0,
					theNumPoints	= 0,
					theNumUnsure	= 0,
					theNumTold[2]	= {0, 0};
	static double	theObjects[20000][4];
	double			theReach,
					theObserver[3],
					thePoint[3],
					theWidth,
					theHeight,
					w,
					h,
					theWorst		= 0.0,
					theWorstAngle	= 0.0,
					X[4],
					x,
					y,
					theProjection[4][4],
					theCamera[4],
					theClip[4];
	MapsLayout		L;
	OwnPlace		thePlace;
	const OwnColors	*theColors;
	ShapeList		theList,
					theCut,
					theView;
	Matrix			theViewMatrix;
	bool			theTileFlag,
					theViewFlag,
					theDrawnFlag;

	if (md == NULL || md->itsDirichletDomain == NULL)
	{
		CHECK(false, "%s didn't load, or has no walls", aPath);
		return;
	}
	theReach = OwnReach(md);
	ReadWallPieces(md);

	for (v = 0; v < aNumViews; v++)
	{
		RandomPlacement(md, theReach);
		RandomObjects(md, v % 5 == 0);
		md->itsLightBackgroundFlag	= (Random() < 0.4);
		theColors					= &gOwnColors[md->itsLightBackgroundFlag ? 1 : 0];
		SetFieldOfView(md, (Random() < 0.5 ? 90.0*pow(0.01/90.0, Random()) : Between(20.0, 90.0)));
		theWidth	= Between(300.0, 3000.0);
		theHeight	= Between(300.0, 2000.0);
		w			= Between(MAPS_MIN_WIDTH, 1800.0);
		h			= Between(MAPS_MIN_HEIGHT, 1200.0);
		LayOutMaps(w, h, &L);

		memset(&gPicture, 0xEE, sizeof(gPicture));
		DrawMaps(md, theWidth, theHeight, &L, &gPicture);
		CHECK(gPicture.itsState == MapsDrawn && gPicture.itsNumShapes > 0 && gPicture.itsNumShapes <= MAX_MAP_SHAPES && gPicture.itsNumPoints <= MAX_MAP_POINTS,
			"%s:  no maps (state %d, %u shapes)", theName, (int) gPicture.itsState, gPicture.itsNumShapes);
		if (gPicture.itsState != MapsDrawn)
			continue;
		CHECK(IsColor(&gPicture.itsPageColor, theColors->itsPage, 1.0), "%s:  the page's color is off", theName);

		for (i = 0, n = 0; i < gPicture.itsNumShapes; i++)	//	the shapes' points follow each other, and all are numbers
		{
			CHECK(gPicture.itsShapes[i].itsFirstPoint == n && gPicture.itsShapes[i].itsNumPoints > 0, "%s:  shape %u's points are out of place", theName, i);
			n += gPicture.itsShapes[i].itsNumPoints;
		}
		CHECK(n == gPicture.itsNumPoints, "%s:  %u points, not %u", theName, gPicture.itsNumPoints, n);
		for (i = 0; i < gPicture.itsNumPoints; i++)
			if ( ! isfinite(gPicture.itsPoints[i][0]) || ! isfinite(gPicture.itsPoints[i][1]))
				CHECK(false, "%s:  a point is no number", theName);

		//	the same again, and the same maps from the same observer
		DrawMaps(md, theWidth, theHeight, &L, &gOther);
		CHECK(SameMaps(&gPicture, &gOther), "%s:  the same maps drawn twice differ", theName);

		Shown(md, md->itsUserBodyPlacement.m[3], theObserver);
		for (i = 0; i < 3; i++)
			thePoint[i] = md->itsUserBodyPlacement.m[3][i] / md->itsUserBodyPlacement.m[3][3];
		MatrixGeometricInverse(&md->itsUserBodyPlacement, &theViewMatrix);
		MakeProjectionMatrix(theWidth, theHeight, FieldOfViewZoomFactor(md->itsFieldOfView), md->itsSpaceType, BoxFull, theProjection);
		theNumObjects = CollectOwnObjects(md, theObjects, 20000);

		for (m = 0; m < 3; m++)
		{
			const MapRect	*r = &L.itsMaps[m];
			const double	theThrough	= thePoint[gOwnMaps[m].itsThrough],
							theStart[2]	= {thePoint[gOwnMaps[m].itsAcross], thePoint[gOwnMaps[m].itsUp]},
							theZeros[2]	= {0.0, 0.0};

			thePlace = PlaceOfMap(&L, m, theReach);

			//	the square, first of all
			ShapesOf(&gPicture, (int) m, MapShapeArea, theColors->itsGround, 1.0, &theList);
			CHECK(theList.itsNumShapes == 1 && theList.itsShapes[0]->itsNumPoints == 4, "%s, map %u:  no square", theName, m);
			for (i = 0; i < gPicture.itsNumShapes && gPicture.itsShapes[i].itsMap != (int) m; i++)
				;
			CHECK(theList.itsNumShapes == 1 && &gPicture.itsShapes[i] == theList.itsShapes[0], "%s, map %u:  something lies under the square", theName, m);
			if (theList.itsNumShapes == 1)
				for (i = 0; i < 4; i++)
				{
					const float	*p = gPicture.itsPoints[theList.itsShapes[0]->itsFirstPoint + i];

					CHECK((fabs(p[0] - r->itsLeft) < 1.0e-3 || fabs(p[0] - r->itsLeft - r->itsWidth ) < 1.0e-3)
					   && (fabs(p[1] - r->itsTop ) < 1.0e-3 || fabs(p[1] - r->itsTop  - r->itsHeight) < 1.0e-3), "%s, map %u:  the square is off", theName, m);
				}

			//	the cut and the view, point by point
			ShapesOf(&gPicture, (int) m, MapShapeArea, theColors->itsCut,	1.0, &theCut);
			ShapesOf(&gPicture, (int) m, MapShapeArea, theColors->itsView,	1.0, &theView);
			if (theView.itsNumShapes == 1)
			{
				const float	(*p)[2]	= &gPicture.itsPoints[theView.itsShapes[0]->itsFirstPoint];

				for (n = 1; n < theView.itsShapes[0]->itsNumPoints && hypot(p[n][0] - p[0][0], p[n][1] - p[0][1]) < 1.0e-3; n++)
					;
				CHECK(n < theView.itsShapes[0]->itsNumPoints, "%s, map %u:  the part in your view is a point", theName, m);
			}
			CHECK(theCut.itsNumShapes == 1 && theView.itsNumShapes <= 1, "%s, map %u:  %u cuts, %u views", theName, m, theCut.itsNumShapes, theView.itsNumShapes);
			if (theCut.itsNumShapes == 1)
				for (n = 0; n < 60; n++)
				{
					if (n < 30 || theView.itsNumShapes == 0)
					{
						x = Between(r->itsLeft, r->itsLeft + r->itsWidth);
						y = Between(r->itsTop,  r->itsTop  + r->itsHeight);
					}
					else	//	in or near the view's part, which may be thin
					{
						const MapShape	*theShape	= theView.itsShapes[0];
						unsigned int	a			= (unsigned int) (Random() * theShape->itsNumPoints),
										b			= (unsigned int) (Random() * theShape->itsNumPoints);
						double			s			= Random();

						x = gPicture.itsPoints[theShape->itsFirstPoint + a][0]*(1.0 - s) + gPicture.itsPoints[theShape->itsFirstPoint + b][0]*s;
						y = gPicture.itsPoints[theShape->itsFirstPoint + a][1]*(1.0 - s) + gPicture.itsPoints[theShape->itsFirstPoint + b][1]*s;
						if (n % 2 == 1)
						{
							x += Between(-8.0, 8.0);
							y += Between(-8.0, 8.0);
						}
					}
					theTileFlag = (Unshown(md, m, (x - thePlace.itsCenter[0]) / thePlace.itsScale, (thePlace.itsCenter[1] - y) / thePlace.itsScale, theThrough, X)
								&& Beyond(md, X) <= 0.0);
					theViewFlag = false;
					if (theTileFlag)
					{
						for (i = 0; i < 4; i++)
							theCamera[i] = X[0]*theViewMatrix.m[0][i] + X[1]*theViewMatrix.m[1][i] + X[2]*theViewMatrix.m[2][i] + X[3]*theViewMatrix.m[3][i];
						for (i = 0; i < 4; i++)
							theClip[i] = theCamera[0]*theProjection[0][i] + theCamera[1]*theProjection[1][i] + theCamera[2]*theProjection[2][i] + theCamera[3]*theProjection[3][i];
						theViewFlag = (theCamera[2] > 0.0 && fabs(theClip[0]) <= theClip[3] && fabs(theClip[1]) <= theClip[3]);
					}
					theNumPoints++;
					theNumInTile += theTileFlag;
					theNumInView += theViewFlag;

					//	A point closer than 0.3 points to the edge may go either way:  a spherical space's curved
					//	lines are drawn in short straight pieces.
					theDrawnFlag = InPolygon(&gPicture, theCut.itsShapes[0], x, y);
					if (theDrawnFlag != theTileFlag)
					{
						theNumUnsure++;
						CHECK(DistanceToLine(&gPicture, theCut.itsShapes[0], true, x, y) < 0.3, "%s, map %u:  a point %s the tile is drawn %s it, %.2f points from its edge",
							theName, m, (theTileFlag ? "in" : "outside"), (theDrawnFlag ? "in" : "outside"), DistanceToLine(&gPicture, theCut.itsShapes[0], true, x, y));
					}
					theDrawnFlag = (theView.itsNumShapes == 1 && InPolygon(&gPicture, theView.itsShapes[0], x, y));
					if (theDrawnFlag != theViewFlag && theTileFlag)
					{
						theNumUnsure++;
						CHECK(theView.itsNumShapes == 1 && DistanceToLine(&gPicture, theView.itsShapes[0], true, x, y) < 0.3, "%s, map %u:  a point %s the view is drawn %s it",
							theName, m, (theViewFlag ? "in" : "outside"), (theDrawnFlag ? "in" : "outside"));
					}
				}

			//	the walls, and the outline of the cut through the middle
			CheckWallLines(md, &gPicture, m, &thePlace, theThrough,	theStart, true,  theColors, theName, &theWorst);
			CheckWallLines(md, &gPicture, m, &thePlace, 0.0,		theZeros, false, theColors, theName, &theWorst);

			//	all of it well inside the square, with room for the names
			for (i = 0; i < gPicture.itsNumShapes; i++)
				if (gPicture.itsShapes[i].itsMap == (int) m && gPicture.itsShapes[i].itsKind != MapShapeText
				 && ! IsColor(&gPicture.itsShapes[i].itsColor, theColors->itsGround, 1.0)
				 && ! IsColor(&gPicture.itsShapes[i].itsColor, theColors->itsArrow, 1.0))
					for (n = 0; n < gPicture.itsShapes[i].itsNumPoints; n++)
					{
						const float	*p = gPicture.itsPoints[gPicture.itsShapes[i].itsFirstPoint + n];

						CHECK(fabs(p[0] - thePlace.itsCenter[0]) < 0.5*0.86*r->itsWidth && fabs(p[1] - thePlace.itsCenter[1]) < 0.5*0.86*r->itsHeight,
							"%s, map %u:  the drawing reaches the names", theName, m);
						//	(You may stand beside a name, but no wall and no other line may touch one.)
						if (gPicture.itsShapes[i].itsKind == MapShapeLine && ! IsColor(&gPicture.itsShapes[i].itsColor, theColors->itsYouEdge, 1.0))
							CHECK(fmax(fabs(p[0] - thePlace.itsCenter[0]), fabs(p[1] - thePlace.itsCenter[1])) + 0.5*gPicture.itsShapes[i].itsSize < RoomBesideNames(&L),
								"%s, map %u:  a line reaches %.1f points from the map's center, where the names begin at %.1f", theName, m,
								fmax(fabs(p[0] - thePlace.itsCenter[0]), fabs(p[1] - thePlace.itsCenter[1])) + 0.5*gPicture.itsShapes[i].itsSize, RoomBesideNames(&L));
					}

			//	the center's mark
			ShapesOf(&gPicture, (int) m, MapShapeLine, theColors->itsMiddle, 1.0, &theList);
			for (i = 0, n = 0; i < theList.itsNumShapes; i++)
				if (fabs(theList.itsShapes[i]->itsSize - 1.5*thePlace.itsUnit) < 1.0e-3 && theList.itsShapes[i]->itsNumPoints == 2
				 && DistanceToLine(&gPicture, theList.itsShapes[i], false, thePlace.itsCenter[0], thePlace.itsCenter[1]) < 1.0e-3)
					n++;
			CHECK(n == 2, "%s, map %u:  the center has %u of its 2 strokes", theName, m, n);

			//	the other two maps' cuts:  each a line of its map's color, through the observer, along which
			//	that map's own coordinate stays the observer's
			for (n = 0; n < 3; n++)
			{
				if (n == m)
					continue;
				ShapesOf(&gPicture, (int) m, MapShapeLine, theColors->itsPlanes[n], 0.8, &theList);
				CHECK(theList.itsNumShapes == 1, "%s, map %u:  %u lines for map %u", theName, m, theList.itsNumShapes, n);
				if (theList.itsNumShapes != 1)
					continue;
				ToWindow(&thePlace, m, theObserver, theClip);
				CHECK(DistanceToLine(&gPicture, theList.itsShapes[0], false, theClip[0], theClip[1]) < 0.3, "%s, map %u:  map %u's line misses you by %.2f points", theName, m, n,
					DistanceToLine(&gPicture, theList.itsShapes[0], false, theClip[0], theClip[1]));
				for (i = 0; i < theList.itsShapes[0]->itsNumPoints; i++)
				{
					const float	*p = gPicture.itsPoints[theList.itsShapes[0]->itsFirstPoint + i];

					x = (p[0] - thePlace.itsCenter[0]) / thePlace.itsScale;
					y = (thePlace.itsCenter[1] - p[1]) / thePlace.itsScale;
					if (md->itsSpaceType == SpaceSpherical && x*x + y*y > 0.9999)
						continue;
					if ( ! Unshown(md, m, x, y, theThrough, X) )
						continue;	//	beyond the end of a hyperbolic space
					CHECK(fabs(X[gOwnMaps[n].itsThrough] - thePoint[gOwnMaps[n].itsThrough]*X[3]) < 1.0e-4 * hypot(1.0, theReach) * (1.0 + (md->itsSpaceType == SpaceSpherical ? fabs(thePoint[gOwnMaps[n].itsThrough]) : 0.0)),
						"%s, map %u:  map %u's line leaves that map's cut by %.2g", theName, m, n, X[gOwnMaps[n].itsThrough] - thePoint[gOwnMaps[n].itsThrough]*X[3]);
				}
				//	and it reaches across the tile and beyond its walls (but no farther than half of a sphere)
				if (theList.itsShapes[0]->itsNumPoints >= 2)
				{
					const float	*p = gPicture.itsPoints[theList.itsShapes[0]->itsFirstPoint],
								*q = gPicture.itsPoints[theList.itsShapes[0]->itsFirstPoint + theList.itsShapes[0]->itsNumPoints - 1];
					double		a	= (gOwnMaps[n].itsThrough == gOwnMaps[m].itsAcross ? fabs(q[1] - p[1]) : fabs(q[0] - p[0]));

					CHECK(fabs(a - 2.0 * fmin(OwnLineReach(&L), (md->itsSpaceType == SpaceSpherical ? thePlace.itsScale : INFINITY))) < 0.1,
						"%s, map %u:  map %u's line is %.1f points long, where the tile takes %.1f at most", theName, m, n, a, 2.0*OwnTileReach(&L));
				}
			}

			CheckObserver(md, &gPicture, m, &thePlace, theObserver, theColors, theName, &theWorstAngle);
			CheckObjects(md, &gPicture, m, &thePlace, theReach, theObserver, theColors, (const double (*)[4]) theObjects, theNumObjects, theName, &theNumDots);

			//	the names of the tile's sides, each on its side, and the title in the map's own color
			for (i = 0, n = 0; i < gPicture.itsNumShapes; i++)
			{
				const MapShape	*t = &gPicture.itsShapes[i];
				const float		*p = gPicture.itsPoints[t->itsFirstPoint];

				if (t->itsKind != MapShapeText)
				{
					CHECK(t->itsText == NULL, "%s:  a shape without text has one", theName);
					continue;
				}
				if (t->itsMap == (int) m)
				{
					CHECK(IsColor(&t->itsColor, theColors->itsText, 1.0) && fabs(t->itsSize - L.itsLabelSize) < 1.0e-3, "%s, map %u:  a name's color or size is off", theName, m);
					if (strcmp(t->itsText, gOwnSides[gOwnMaps[m].itsAcross][0]) == 0)
						n += (t->itsAlign == MapTextLeft     && p[0] >= r->itsLeft && p[0] < r->itsLeft + 6.0 && fabs(p[1] - thePlace.itsCenter[1]) < 0.1*r->itsHeight);
					else if (strcmp(t->itsText, gOwnSides[gOwnMaps[m].itsAcross][1]) == 0)
						n += (t->itsAlign == MapTextRight    && p[0] <= r->itsLeft + r->itsWidth && p[0] > r->itsLeft + r->itsWidth - 6.0 && fabs(p[1] - thePlace.itsCenter[1]) < 0.1*r->itsHeight);
					else if (strcmp(t->itsText, gOwnSides[gOwnMaps[m].itsUp][0]) == 0)
						n += (t->itsAlign == MapTextCentered && fabs(p[0] - thePlace.itsCenter[0]) < 1.0e-3 && p[1] > r->itsTop + r->itsHeight - 1.1*L.itsLabelSize && p[1] <= r->itsTop + r->itsHeight - 0.5*L.itsLabelSize);
					else if (strcmp(t->itsText, gOwnSides[gOwnMaps[m].itsUp][1]) == 0)
						n += (t->itsAlign == MapTextCentered && fabs(p[0] - thePlace.itsCenter[0]) < 1.0e-3 && p[1] < r->itsTop + 1.1*L.itsLabelSize && p[1] >= r->itsTop + 0.5*L.itsLabelSize);
					else
						CHECK(false, "%s, map %u:  \"%s\" doesn't belong there", theName, m, t->itsText);
				}
				else if (t->itsMap == -1 && strcmp(t->itsText, gOwnMaps[m].itsTitle) == 0)
				{
					n += 10;
					CHECK(IsColor(&t->itsColor, theColors->itsPlanes[m], 1.0) && fabs(t->itsSize - L.itsTitleSize) < 1.0e-3 && t->itsAlign == MapTextLeft
					   && fabs(p[0] - L.itsTitles[m].itsLeft) < 1.0e-3 && p[1] > L.itsTitles[m].itsTop + 0.4*L.itsTitleSize && p[1] < L.itsTitles[m].itsTop + L.itsTitles[m].itsHeight - 0.4*L.itsTitleSize,
						"%s, map %u:  the title is off", theName, m);
				}
			}
			CHECK(n == 14, "%s, map %u:  the names and the title are off (%u)", theName, m, n);
		}

		//	Anything that changes the maps shows.
		switch (v % 5)
		{
			case 0:	md->itsUserBodyPlacement.m[3][0] += 1.0e-4;				break;
			case 1:
				//	from the tile's center, where the field of view never covers a whole cut
				MatrixRotation(&md->itsUserBodyPlacement, Between(-PI, PI), Between(-PI, PI), Between(-PI, PI));
				SetFieldOfView(md, 30.0);
				DrawMaps(md, theWidth, theHeight, &L, &gPicture);
				SetFieldOfView(md, 60.0);
				break;
			case 2:	md->itsLightBackgroundFlag = ! md->itsLightBackgroundFlag;	break;
			case 3:	LayOutMaps(w + 30.0, h + 30.0, &L);						break;
			case 4:
				MatrixRotation(&theViewMatrix, 0.01, 0.01, 0.0);
				MatrixProduct(&theViewMatrix, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
				break;
		}
		DrawMaps(md, theWidth, theHeight, &L, &gOther);
		if (v % 5 == 1)
		{
			//	(A view that looks away from all three cuts shows on none of the maps.)
			for (m = 0, n = 0; m < 3; m++)
			{
				ShapesOf(&gPicture, (int) m, MapShapeArea, theColors->itsView, 1.0, &theList);
				n += theList.itsNumShapes;
			}
			if (n == 0)
				continue;
		}
		CHECK( ! SameMaps(&gPicture, &gOther), "%s:  change %u doesn't show", theName, v % 5);
	}
	CheckBorderObjects(md, theReach, theName, theNumTold);
	CheckAtWalls(md, theName);
	printf("  %-40s %u views;  %u points, %u in the tile, %u in view, %u at an edge;  %u objects' dots, on the border %u there and %u not;  walls to %.1g, arrows to %.1g\n",
		theName, aNumViews, theNumPoints, theNumInTile, theNumInView, theNumUnsure, theNumDots, theNumTold[0], theNumTold[1], theWorst, theWorstAngle);
	ShutDownModelData(md);
	free(md);
}


//	------------------------------------------------------------------
//	Part 3:  finding your way
//	------------------------------------------------------------------

static bool GoodPlacement(ModelData *md, const Matrix *aPlacement, double aTolerance)
{
	//	The three directions at right angles to one another and to the place, all of the right length.
	double			k	= Curvature(md),
					theWanted,
					theValue;
	unsigned int	i,
					j;

	for (i = 0; i < 4; i++)
		for (j = 0; j <= i; j++)
		{
			if (md->itsSpaceType == SpaceFlat)
			{
				if (i == 3)
					continue;
				theWanted = (i == j ? 1.0 : 0.0);
			}
			else
				theWanted = (i == j ? (i == 3 ? k : 1.0) : 0.0);
			theValue = Product(k, aPlacement->m[i], aPlacement->m[j]);
			if ( ! (fabs(theValue - theWanted) < aTolerance) )
				return false;
		}
	if (md->itsSpaceType == SpaceFlat && (fabs(aPlacement->m[3][3] - 1.0) > aTolerance || fabs(aPlacement->m[0][3]) + fabs(aPlacement->m[1][3]) + fabs(aPlacement->m[2][3]) > aTolerance))
		return false;
	return true;
}

static double Distance(ModelData *md, const double X[4], const double Y[4])
{
	double	k	= Curvature(md),
			d2	= 0.0;
	unsigned int	j;

	//	from the chord, which stays sharp at small distances
	for (j = 0; j < 3; j++)
		d2 += (X[j] - Y[j])*(X[j] - Y[j]);
	if (md->itsSpaceType == SpaceFlat)
		return sqrt(d2);
	d2 += k*(X[3] - Y[3])*(X[3] - Y[3]);
	d2 = fmax(d2, 0.0);
	return (k > 0.0 ? 2.0*asin(fmin(1.0, 0.5*sqrt(d2))) : 2.0*asinh(0.5*sqrt(d2)));
}

static bool Toward(ModelData *md, const double X[4], const double Y[4], double aDirection[4])
{
	//	The unit vector at X that points along the straight line to Y.
	double			k	= Curvature(md),
					d	= Distance(md, X, Y),
					c	= (md->itsSpaceType == SpaceFlat ? 1.0 : (k > 0.0 ? cos(d) : cosh(d))),
					s	= (md->itsSpaceType == SpaceFlat ? d   : (k > 0.0 ? sin(d) : sinh(d)));
	unsigned int	j;

	if (s < 1.0e-9)
		return false;
	for (j = 0; j < 4; j++)
		aDirection[j] = (Y[j] - c*X[j]) / s;
	return true;
}

static double RollOf(ModelData *md, double *aSteepness)
{
	//	The angle in the view from straight up to where the tile's top lies:  that of a point a hair above the observer.
	const double	theHair	= 1.0e-6;
	double			P[3],
					X[4],
					k	= Curvature(md),
					s;
	Matrix			theViewMatrix;
	double			c[4];
	unsigned int	i;

	for (i = 0; i < 3; i++)
		P[i] = md->itsUserBodyPlacement.m[3][i] / md->itsUserBodyPlacement.m[3][3];
	P[1] += theHair;
	s = 1.0 / sqrt(1.0 + k*(P[0]*P[0] + P[1]*P[1] + P[2]*P[2]));
	X[0] = s*P[0];	X[1] = s*P[1];	X[2] = s*P[2];	X[3] = s;
	MatrixGeometricInverse(&md->itsUserBodyPlacement, &theViewMatrix);
	for (i = 0; i < 4; i++)
		c[i] = X[0]*theViewMatrix.m[0][i] + X[1]*theViewMatrix.m[1][i] + X[2]*theViewMatrix.m[2][i] + X[3]*theViewMatrix.m[3][i];
	*aSteepness = hypot(c[0], c[1]) / sqrt(c[0]*c[0] + c[1]*c[1] + c[2]*c[2]);	//	0 when looking straight up or down
	return atan2(c[0], c[1]);
}

static double AngleApart(double a, double b)
{
	double	d = fmod(fabs(a - b), 2.0*PI);

	return fmin(d, 2.0*PI - d);
}

static void RandomPlaceElsewhere(ModelData *md, double aReach, const Matrix *aPlacement)
{
	//	(Two of RandomPlacement()'s may be one and the same, at the tile's center for example, but for their last bits.)
	do
		RandomPlacement(md, aReach);
	while (NearlySame(&md->itsUserBodyPlacement, aPlacement));
}

static unsigned int	gNumRests	= 0,	//	how often LetFramesGoBy() was called,
					gNumNewBits	= 0;	//	and how often it changed the placement

static void LetFramesGoBy(ModelData *md)
{
	//	What three frames do while the observer rests:  each squares his/her placement up again, which may
	//	change its last bits (see PlacementsMatch()).  Back must still know the place.
	Matrix			theOld	= md->itsUserBodyPlacement;
	unsigned int	i;

	md->itsUserSpeed = 0.0;
	for (i = 0; i < 3; i++)
		SimulationUpdate(md, 1.0 / 60.0);
	gNumRests++;
	if ( ! SameMatrix(&md->itsUserBodyPlacement, &theOld) )
		gNumNewBits++;
}

static void TestMoves(unsigned int aNumMoves, const char *aPath)
{
	ModelData		*md	= LoadSpace(aPath, 0.0);
	const char		*theName	= SpaceName(aPath);
	static MapsHistory	theHistory;
	double			theReach,
					theThrough,
					theThroughAfter,
					x,
					y,
					a,
					b,
					k,
					X[4],
					Y[4],
					t0[4],
					t1[4],
					theAlpha,
					theShown[3],
					theWindow[2],
					theNearest,
					theRoll,
					theRollAfter,
					theSteepness,
					theSteepnessAfter,
					theCosine,
					theTrace,
					theMost,
					theWorstPlace	= 0.0,
					theWorstTurn	= 0.0,
					theWorstLook	= 0.0,
					theWorstRoll	= 0.0,
					theWorstBorder	= 0.0,
					theWorstScroll	= 0.0,
					theWorstLevel	= 0.0;
	Matrix			theOld,
					theNew,
					theViewMatrix,
					thePast[8];
	uint64_t		theCount;
	unsigned int	n,
					m,
					i,
					j,
					theNumInside	= 0,
					theNumOutside	= 0,
					theNumLevel		= 0,
					theNumStops		= 0,
					theNumOut		= 0,
					theNumCrossed	= 0,
					theNumHairs		= 0;
	MapsLayout		L;
	OwnPlace		thePlace;
	ShapeList		theCut;
	bool			theFlag;

	if (md == NULL || md->itsDirichletDomain == NULL)
	{
		CHECK(false, "%s didn't load, or has no walls", aPath);
		return;
	}
	k			= Curvature(md);
	theReach	= OwnReach(md);
	memset(&theHistory, 0, sizeof(theHistory));

	for (n = 0; n < aNumMoves; n++)
	{
		RandomPlacement(md, theReach);
		LayOutMaps(Between(MAPS_MIN_WIDTH, 1800.0), Between(MAPS_MIN_HEIGHT, 1200.0), &L);
		m			= (unsigned int) (3.0 * Random());
		thePlace	= PlaceOfMap(&L, m, theReach);
		x			= Between(L.itsMaps[m].itsLeft, L.itsMaps[m].itsLeft + L.itsMaps[m].itsWidth);
		y			= Between(L.itsMaps[m].itsTop,  L.itsMaps[m].itsTop  + L.itsMaps[m].itsHeight);
		if (n % 7 == 0)	//	or dragged off the map
		{
			x += Between(-3.0, 3.0) * L.itsMaps[m].itsWidth;
			y += Between(-3.0, 3.0) * L.itsMaps[m].itsWidth;
		}
		a			= (x - thePlace.itsCenter[0]) / thePlace.itsScale;
		b			= (thePlace.itsCenter[1] - y) / thePlace.itsScale;
		theOld		= md->itsUserBodyPlacement;
		theThrough	= theOld.m[3][gOwnMaps[m].itsThrough] / theOld.m[3][3];
		theFlag		= (Unshown(md, m, a, b, theThrough, X) && Beyond(md, X) < 0.0);
		theCount	= md->itsChangeCount;

		//	-------- going there

		md->itsUserSpeed			= (n % 2 == 0 ? 0.125 : 0.0);
		md->itsPrePauseUserSpeed	= 0.0625;
		CHECK(GoToMapPoint(md, &L, (MapKind) m, x, y), "%s:  can't go", theName);
		theNew = md->itsUserBodyPlacement;
		CHECK(md->itsChangeCount != theCount, "%s:  going isn't noticed", theName);
		CHECK(md->itsUserSpeed == 0.0 && md->itsPrePauseUserSpeed == (n % 2 == 0 ? 0.125 : 0.0625), "%s:  going doesn't stop the flight as Stop or Go does", theName);
		CHECK(GoodPlacement(md, &theNew, 1.0e-9) && theNew.itsParity == theOld.itsParity, "%s:  a bad placement after going", theName);
		CHECK(Beyond(md, theNew.m[3]) < 1.0e-9, "%s:  going led %.2g out of the tile", theName, Beyond(md, theNew.m[3]));
		theThroughAfter = theNew.m[3][gOwnMaps[m].itsThrough] / theNew.m[3][3];
		CHECK(fabs(theThroughAfter - theThrough) < 1.0e-6 * (1.0 + fabs(theThrough)), "%s:  going left the cut by %.2g", theName, theThroughAfter - theThrough);
		Shown(md, theNew.m[3], theShown);
		ToWindow(&thePlace, m, theShown, theWindow);
		if (theFlag && Beyond(md, X) < -0.004)
		{
			theNumInside++;
			theWorstPlace = fmax(theWorstPlace, hypot(theWindow[0] - x, theWindow[1] - y));
			CHECK(hypot(theWindow[0] - x, theWindow[1] - y) < 1.0e-5, "%s:  going led %.2g points past the click", theName, hypot(theWindow[0] - x, theWindow[1] - y));
		}
		else if ( ! theFlag )
		{
			//	the nearest point of the drawn border, a hair (1/500 of the way to the middle) inside
			theNumOutside++;
			md->itsUserBodyPlacement = theOld;
			DrawMaps(md, 1000.0, 1000.0, &L, &gPicture);
			md->itsUserBodyPlacement = theNew;
			ShapesOf(&gPicture, (int) m, MapShapeArea, gOwnColors[0].itsCut, 1.0, &theCut);
			theNearest = (theCut.itsNumShapes == 1 ? DistanceToLine(&gPicture, theCut.itsShapes[0], true, x, y) : -1.0);
			theWorstBorder = fmax(theWorstBorder, fabs(hypot(theWindow[0] - x, theWindow[1] - y) - theNearest) / L.itsMaps[m].itsWidth);
			CHECK(fabs(hypot(theWindow[0] - x, theWindow[1] - y) - theNearest) < 0.003 * L.itsMaps[m].itsWidth,
				"%s, map %u:  a click outside the tile led to a point %.2f points away, but its border is %.2f away", theName, m, hypot(theWindow[0] - x, theWindow[1] - y), theNearest);
			CHECK(theCut.itsNumShapes == 1 && DistanceToLine(&gPicture, theCut.itsShapes[0], true, theWindow[0], theWindow[1]) < 0.003 * L.itsMaps[m].itsWidth,
				"%s, map %u:  a click outside the tile led away from its border", theName, m);
		}

		//	without a turn:  along the way there, each direction keeps its angle with the way and all else
		if (Toward(md, theOld.m[3], theNew.m[3], t0) && Toward(md, theNew.m[3], theOld.m[3], t1) && Distance(md, theOld.m[3], theNew.m[3]) < 3.0)
			for (i = 0; i < 3; i++)
			{
				theAlpha = Product(k, theOld.m[i], t0);
				for (j = 0; j < 4; j++)
				{
					a = theOld.m[i][j] - theAlpha*t0[j];
					b = theNew.m[i][j] + theAlpha*t1[j];	//	t1 points back
					theWorstTurn = fmax(theWorstTurn, fabs(a - b));
					CHECK(fabs(a - b) < 1.0e-6, "%s:  going turned you by %.2g", theName, fabs(a - b));
				}
			}

		//	-------- looking there, from the old place

		md->itsUserBodyPlacement	= theOld;
		md->itsUserSpeed			= 0.125;
		theCount					= md->itsChangeCount;
		if (LookAtMapPoint(md, &L, (MapKind) m, x, y))
		{
			CHECK(md->itsChangeCount != theCount && md->itsUserSpeed == 0.125, "%s:  looking isn't noticed, or changes your speed", theName);
			CHECK(GoodPlacement(md, &md->itsUserBodyPlacement, 1.0e-9) && md->itsUserBodyPlacement.itsParity == theOld.itsParity, "%s:  a bad placement after looking", theName);
			CHECK(Distance(md, theOld.m[3], md->itsUserBodyPlacement.m[3]) < 1.0e-9, "%s:  looking moved you", theName);
			//	the point that going leads to is in the very middle of the view
			MatrixGeometricInverse(&md->itsUserBodyPlacement, &theViewMatrix);
			for (i = 0; i < 4; i++)
				Y[i] = theNew.m[3][0]*theViewMatrix.m[0][i] + theNew.m[3][1]*theViewMatrix.m[1][i] + theNew.m[3][2]*theViewMatrix.m[2][i] + theNew.m[3][3]*theViewMatrix.m[3][i];
			theAlpha = atan2(hypot(Y[0], Y[1]), Y[2]);
			if (Distance(md, theOld.m[3], theNew.m[3]) > 1.0e-3)
			{
				theWorstLook = fmax(theWorstLook, theAlpha);
				CHECK(theAlpha < 1.0e-6, "%s:  the point looked at lies %.2g radians from the middle of the view", theName, theAlpha);
			}
			//	the smallest turn that does it, less any roll
			theNew = md->itsUserBodyPlacement;
			md->itsUserBodyPlacement = theOld;
			theRoll = RollOf(md, &theSteepness);
			md->itsUserBodyPlacement = theNew;
			theRollAfter = RollOf(md, &theSteepnessAfter);
			theCosine = Product(k, theOld.m[2], theNew.m[2]);
			if (theSteepness > 0.35 && theSteepnessAfter > 0.35)
			{
				theWorstRoll = fmax(theWorstRoll, AngleApart(theRoll, theRollAfter));
				CHECK(AngleApart(theRoll, theRollAfter) < 1.0e-5, "%s:  looking rolled the view by %.2g", theName, AngleApart(theRoll, theRollAfter));
			}
			else if ((theSteepness < 0.33 || theSteepnessAfter < 0.33) && theCosine > -0.999)
			{
				//	1 + 2 cos of the turn's angle is the trace of the matrix that turns the old directions into the new
				theTrace = 0.0;
				for (i = 0; i < 3; i++)
					theTrace += Product(k, theOld.m[i], theNew.m[i]);
				CHECK(fabs(theTrace - (1.0 + 2.0*theCosine)) < 1.0e-6, "%s:  looking turned you by more than needed (%.3g)", theName, theTrace - (1.0 + 2.0*theCosine));
			}
		}
		else
			CHECK(Distance(md, theOld.m[3], theNew.m[3]) < 1.0e-5 && SameMatrix(&md->itsUserBodyPlacement, &theOld), "%s:  can't look", theName);

		//	-------- scrolling:  the cut moves by as many points on the other two maps

		md->itsUserBodyPlacement	= theOld;
		md->itsUserSpeed			= 0.125;
		a							= Between(-1.0, 1.0) * pow(10.0, Between(-1.0, 2.5));
		if (MoveThroughMap(md, &L, (MapKind) m, a))
		{
			theNew = md->itsUserBodyPlacement;
			CHECK(md->itsUserSpeed == 0.0 && GoodPlacement(md, &theNew, 1.0e-9) && Beyond(md, theNew.m[3]) < 1.0e-9, "%s:  scrolling led out of the tile", theName);
			CHECK(fabs(theNew.m[3][gOwnMaps[m].itsAcross] / theNew.m[3][3] - theOld.m[3][gOwnMaps[m].itsAcross] / theOld.m[3][3]) < 1.0e-6 * (1.0 + fabs(theOld.m[3][gOwnMaps[m].itsAcross] / theOld.m[3][3]))
			   && fabs(theNew.m[3][gOwnMaps[m].itsUp    ] / theNew.m[3][3] - theOld.m[3][gOwnMaps[m].itsUp    ] / theOld.m[3][3]) < 1.0e-6 * (1.0 + fabs(theOld.m[3][gOwnMaps[m].itsUp    ] / theOld.m[3][3])),
				"%s:  scrolling led across the page", theName);
			Shown(md, theOld.m[3], theShown);
			b = theShown[gOwnMaps[m].itsThrough];
			Shown(md, theNew.m[3], theShown);
			b = gOwnMaps[m].itsToward * (theShown[gOwnMaps[m].itsThrough] - b) * thePlace.itsScale;	//	points toward the reader
			CHECK(a*b >= 0.0 || fabs(b) < 1.0e-6, "%s:  scrolling %.2f points moved the cut %.2f", theName, a, b);
			//	how far the wall lets you:  bisection toward it
			{
				double	P[3],
						s,
						lo	= 0.0,
						hi	= (md->itsSpaceType == SpaceSpherical ? 1.0e6 : 4.0*theReach);

				for (i = 0; i < 100; i++)
				{
					s = 0.5*(lo + hi);
					for (j = 0; j < 3; j++)
						P[j] = theOld.m[3][j] / theOld.m[3][3];
					P[gOwnMaps[m].itsThrough] += (a*gOwnMaps[m].itsToward > 0.0 ? s : -s);
					X[0] = P[0];	X[1] = P[1];	X[2] = P[2];	X[3] = 1.0;
					if (1.0 + k*(P[0]*P[0] + P[1]*P[1] + P[2]*P[2]) > 0.0 && Beyond(md, X) < 0.0)
						lo = s;
					else
						hi = s;
				}
				theMost = lo;	//	of P
			}
			theAlpha = fabs(theNew.m[3][gOwnMaps[m].itsThrough]/theNew.m[3][3] - theOld.m[3][gOwnMaps[m].itsThrough]/theOld.m[3][3]);
			if (theAlpha > 0.997*theMost)
			{
				theNumStops++;
				CHECK(theAlpha <= 0.9981*theMost + 1.0e-9, "%s:  scrolling led to %.6f of the way to the wall", theName, theAlpha / theMost);
			}
			else if (md->itsSpaceType == SpaceSpherical && fabs(theShown[gOwnMaps[m].itsThrough]) > 0.9999)
			{
				//	at the edge of the half of the sphere that a map can show, with no wall before it
				theNumStops++;
				CHECK(fabs(b) <= fabs(a) && fabs(a - b) > 0.0, "%s:  scrolling %.4f points led to the map's edge, %.4f away", theName, a, b);
			}
			else
			{
				theWorstScroll = fmax(theWorstScroll, fabs(a - b));
				CHECK(fabs(a - b) < 1.0e-6 * (1.0 + fabs(a)), "%s:  scrolling %.4f points moved the cut %.4f", theName, a, b);
			}
		}

		//	-------- leveling

		md->itsUserBodyPlacement	= theOld;
		theRoll						= RollOf(md, &theSteepness);
		if (LevelObserver(md))
		{
			theNumLevel++;
			theNew = md->itsUserBodyPlacement;
			CHECK(GoodPlacement(md, &theNew, 1.0e-9) && theNew.itsParity == theOld.itsParity && Distance(md, theOld.m[3], theNew.m[3]) < 1.0e-9, "%s:  leveling moved you", theName);
			CHECK(fabs(Product(k, theOld.m[2], theNew.m[2]) - 1.0) < 1.0e-9, "%s:  leveling turned your view", theName);
			theRollAfter = RollOf(md, &theSteepnessAfter);
			if (theSteepness > 0.01)
			{
				theWorstLevel = fmax(theWorstLevel, fabs(theRollAfter));
				CHECK(fabs(theRollAfter) < 1.0e-5, "%s:  leveled, the tile's top lies %.2g from up", theName, theRollAfter);
			}
			CHECK( ! LevelObserver(md) || theSteepness < 1.0e-3, "%s:  leveling a level view does something", theName);
		}
		else
			CHECK((theSteepness < 1.0e-5 || fabs(theRoll) < 1.0e-5) && SameMatrix(&md->itsUserBodyPlacement, &theOld), "%s:  a view rolled by %.3g isn't leveled", theName, theRoll);

		//	-------- going back

		if (n % 10 == 0)
		{
			theHistory.itsNumPlaces = 0;
			for (i = 0; i < 8; i++)
			{
				thePast[i] = md->itsUserBodyPlacement;
				RememberMapsPlace(md, &theHistory);
				LetFramesGoBy(md);
				RememberMapsPlace(md, &theHistory);	//	twice, for a click that leads nowhere:  once is enough
				RandomPlaceElsewhere(md, theReach, &thePast[i]);
			}
			CHECK(theHistory.itsNumPlaces == 8, "%s:  %u places kept, not 8", theName, theHistory.itsNumPlaces);
			for (i = 8; i-- > 0; )
			{
				RememberMapsPlace(md, &theHistory);	//	a click that leads nowhere is no step for Back
				LetFramesGoBy(md);
				md->itsUserSpeed = 0.25;
				CHECK(CanGoBack(md, &theHistory) && GoBackOnMaps(md, &theHistory), "%s:  can't go back", theName);
				CHECK(SameMatrix(&md->itsUserBodyPlacement, &thePast[i]) && md->itsUserSpeed == 0.0,
					"%s:  Back leads elsewhere", theName);
			}
			RememberMapsPlace(md, &theHistory);
			LetFramesGoBy(md);
			CHECK( ! CanGoBack(md, &theHistory) && ! GoBackOnMaps(md, &theHistory), "%s:  nowhere further back to go, and yet", theName);
			if (MoveThroughMap(md, &L, (MapKind) m, 1.0e-3)	//	but a scroll by a thousandth of a point is one, where a wall allows it
			 && Distance(md, thePast[0].m[3], md->itsUserBodyPlacement.m[3]) > 1.0e-8)
			{
				theNumHairs++;
				CHECK(CanGoBack(md, &theHistory) && GoBackOnMaps(md, &theHistory) && SameMatrix(&md->itsUserBodyPlacement, &thePast[0]),
					"%s:  Back doesn't know a place a hair away", theName);
			}
		}
	}

	//	Looking straight behind, exactly, where any half turn would do:  it's the one that keeps your head up.
	for (m = 0; m < 3; m++)
	{
		LayOutMaps(720.0, 770.0, &L);
		thePlace = PlaceOfMap(&L, m, theReach);
		MatrixIdentity(&md->itsUserBodyPlacement);	//	at the tile's center, looking along +z
		if (m == 1)
			MatrixRotation(&md->itsUserBodyPlacement, 0.0, 0.5*PI, 0.0);	//	along +x, for the map from the front, which shows no z
		theOld = md->itsUserBodyPlacement;
		x = thePlace.itsCenter[0] - thePlace.itsScale * (theOld.m[2][gOwnMaps[m].itsAcross]) * 0.2*theReach;
		y = thePlace.itsCenter[1] + thePlace.itsScale * (theOld.m[2][gOwnMaps[m].itsUp])     * 0.2*theReach;
		theFlag = LookAtMapPoint(md, &L, (MapKind) m, x, y);
		theNew = md->itsUserBodyPlacement;
		CHECK(theFlag && GoodPlacement(md, &theNew, 1.0e-9), "%s, map %u:  can't look straight behind", theName, m);
		for (i = 0; i < 3; i++)
			for (j = 0; j < 4; j++)
				CHECK(fabs(theNew.m[i][j] - (i == 1 ? +1.0 : -1.0)*theOld.m[i][j]) < 1.0e-9, "%s, map %u:  looking straight behind turns you head over heels", theName, m);
	}

	//	An observer who has just flown through a wall:  until the next frame brings him/her back into the tile,
	//	the maps show the place where that will be, and a click there leads on from it.
	for (n = 0; n < aNumMoves; n++)
	{
		Matrix	theStep,
				theOutside,
				theInside;

		RandomPlacement(md, theReach);
		LayOutMaps(720.0, 770.0, &L);
		MatrixTranslation(&theStep, md->itsSpaceType, 0.0, 0.0, Between(0.0, 1.5) * fmin(1.0, DirichletDomainOutradius(md->itsDirichletDomain)));
		MatrixProduct(&theStep, &md->itsUserBodyPlacement, &theOutside);
		theInside = theOutside;
		for (i = 0; i < 8; i++)
			StayInDirichletDomain(md->itsDirichletDomain, &theInside);
		if (Beyond(md, theInside.m[3]) > 1.0e-9)
			continue;	//	too far out for that
		if ( ! SameMatrix(&theInside, &theOutside) )
			theNumOut++;
		md->itsUserBodyPlacement = theInside;
		DrawMaps(md, 1000.0, 1000.0, &L, &gPicture);
		md->itsUserBodyPlacement = theOutside;
		DrawMaps(md, 1000.0, 1000.0, &L, &gOther);
		CHECK(SameMaps(&gPicture, &gOther), "%s:  just past a wall, the maps show another place than the one where you come back in", theName);
		m = (unsigned int) (3.0 * Random());
		x = Between(L.itsMaps[m].itsLeft, L.itsMaps[m].itsLeft + L.itsMaps[m].itsWidth);
		y = Between(L.itsMaps[m].itsTop,  L.itsMaps[m].itsTop  + L.itsMaps[m].itsHeight);
		(void) GoToMapPoint(md, &L, (MapKind) m, x, y);
		theNew = md->itsUserBodyPlacement;
		md->itsUserBodyPlacement = theInside;
		(void) GoToMapPoint(md, &L, (MapKind) m, x, y);
		CHECK(SameMatrix(&md->itsUserBodyPlacement, &theNew), "%s:  just past a wall, a click leads elsewhere", theName);
	}

	//	The history keeps the last hundred places, and none of another space.
	while (GoBackOnMaps(md, &theHistory))
		;
	CHECK( ! CanGoBack(md, &theHistory), "%s:  nowhere to go back, and yet", theName);
	for (i = 0; i < 250; i++)
	{
		thePast[0] = md->itsUserBodyPlacement;
		RandomPlaceElsewhere(md, theReach, &thePast[0]);
		if (i == 150)
			theOld = md->itsUserBodyPlacement;
		RememberMapsPlace(md, &theHistory);
		LetFramesGoBy(md);
		RememberMapsPlace(md, &theHistory);
	}
	thePast[0] = md->itsUserBodyPlacement;
	RandomPlaceElsewhere(md, theReach, &thePast[0]);
	for (i = 0; GoBackOnMaps(md, &theHistory); i++)
		;
	CHECK(i == 100 && SameMatrix(&md->itsUserBodyPlacement, &theOld), "%s:  the history goes back %u places", theName, i);
	//	A click that leads nowhere is no place to go back to.
	RememberMapsPlace(md, &theHistory);
	LetFramesGoBy(md);
	CHECK(theHistory.itsNumPlaces == 1 && ! CanGoBack(md, &theHistory) && ! GoBackOnMaps(md, &theHistory), "%s:  Back leads to where you are", theName);
	RandomPlaceElsewhere(md, theReach, &theOld);
	RememberMapsPlace(md, &theHistory);
	LetFramesGoBy(md);
	CHECK(CanGoBack(md, &theHistory) && GoBackOnMaps(md, &theHistory) && SameMatrix(&md->itsUserBodyPlacement, &theOld),
		"%s:  Back doesn't leave where you are", theName);
	RememberMapsPlace(md, &theHistory);
	RandomPlaceElsewhere(md, theReach, &theOld);
	CHECK(CanGoBack(md, &theHistory), "%s:  no way back", theName);
	md->itsSpaceGeneration++;
	CHECK( ! CanGoBack(md, &theHistory) && ! GoBackOnMaps(md, &theHistory), "%s:  Back leads into another space", theName);
	RememberMapsPlace(md, &theHistory);
	thePast[0] = md->itsUserBodyPlacement;
	RandomPlaceElsewhere(md, theReach, &thePast[0]);
	CHECK(theHistory.itsNumPlaces == 1 && CanGoBack(md, &theHistory), "%s:  the new space's places come after the old one's", theName);

	//	-------- the text:  the distances

	ReadWallPieces(md);
	for (n = 0; n < aNumMoves; n++)
	{
		char		theText[512],
					theWanted[512];
		MapColor	theColor;
		double		theDistance,
					theFarthest,
					theFound,
					theShort,
					theLong;
		static const double	theCenter[4]	= {0.0, 0.0, 0.0, 1.0};
		Matrix		theStep;

		RandomPlacement(md, theReach);
		md->itsLightBackgroundFlag = (n % 2 == 1);
		theDistance	= Distance(md, theCenter, md->itsUserBodyPlacement.m[3]);
		theFarthest	= DirichletDomainOutradius(md->itsDirichletDomain);
		snprintf(theWanted, sizeof(theWanted), "You are %.2f from the tile's center. Its farthest point is %.2f from there.%s", theDistance, theFarthest,
			(md->itsUserBodyPlacement.itsParity == ImageNegative ? " You are mirror-reversed." : ""));
		MapsPlaceText(md, theText, sizeof(theText));
		CHECK(strcmp(theText, theWanted) == 0 || fabs(theDistance*100.0 - floor(theDistance*100.0) - 0.5) < 1.0e-6, "%s:  \"%s\", not \"%s\"", theName, theText, theWanted);

		theText[0] = 'x';
		theFlag = MapsWallText(md, theText, sizeof(theText), &theColor);
		if (Beyond(md, md->itsUserBodyPlacement.m[3]) > -1.0e-6)
			continue;	//	at a wall
		//	Fly ahead until a wall is met.
		theShort	= 0.0;
		theLong		= (md->itsSpaceType == SpaceSpherical ? PI : (md->itsSpaceType == SpaceFlat ? 20.0*theReach : 10.0));
		for (i = 0; i < 60; i++)
		{
			theFound = 0.5*(theShort + theLong);
			MatrixTranslation(&theStep, md->itsSpaceType, 0.0, 0.0, theFound);
			MatrixProduct(&theStep, &md->itsUserBodyPlacement, &theNew);
			if (Beyond(md, theNew.m[3]) < 0.0)
				theShort = theFound;
			else
				theLong = theFound;
		}
		CHECK(theFlag && strncmp(theText, "Straight ahead, ", 16) == 0 && fabs(atof(theText + 16) - theFound) < 0.00501, "%s:  \"%s\", but the wall is %.4f away", theName, theText, theFound);
		CHECK(WallHasHue(theNew.m[3], HueOf(theColor.itsRed, theColor.itsGreen, theColor.itsBlue), 1.0e-6), "%s:  the wall ahead has another color", theName);
		//	Flying on, you come back in at the same point if it's a mirror, or else at another, through a wall
		//	of the same color.  (Close to another wall you'd cross that one too.)
		if (SecondBeyond(md, theNew.m[3]) > -0.01)
			continue;
		theOld = theNew;
		MatrixTranslation(&theStep, md->itsSpaceType, 0.0, 0.0, theFound + 1.0e-3);
		MatrixProduct(&theStep, &md->itsUserBodyPlacement, &theNew);
		if (Beyond(md, theNew.m[3]) < 1.0e-4)
			continue;	//	along the wall
		for (i = 0; i < 8; i++)
			StayInDirichletDomain(md->itsDirichletDomain, &theNew);
		theFlag = (Distance(md, theNew.m[3], theOld.m[3]) < 3.0e-3);
		CHECK((strstr(theText, "a mirror") != NULL) == theFlag && (strstr(theText, "a wall") != NULL) == ! theFlag, "%s:  \"%s\", where you %s", theName, theText,
			(theFlag ? "come back in at the same point" : "come back in elsewhere"));
		if ( ! theFlag )
			CHECK(WallHasHue(theNew.m[3], HueOf(theColor.itsRed, theColor.itsGreen, theColor.itsBlue), 3.0e-3), "%s:  you come back in through a wall of another color", theName);
		theNumCrossed++;
	}

	printf("  %-40s %u moves, %u in the tile and %u from outside;  points to %.1g, border to %.1g of the map, turns to %.1g;  looks to %.1g, rolls to %.1g;  "
		   "scrolls to %.1g, %u to a wall;  %u leveled, to %.1g;  %u just past a wall;  back from %u places a hair away;  %u walls crossed\n",
		theName, aNumMoves, theNumInside, theNumOutside, theWorstPlace, theWorstBorder, theWorstTurn, theWorstLook, theWorstRoll, theWorstScroll, theNumStops, theNumLevel, theWorstLevel, theNumOut, theNumHairs, theNumCrossed);

	ShutDownModelData(md);
	free(md);
}


//	------------------------------------------------------------------
//	Part 4:  what is refused
//	------------------------------------------------------------------

static void TestRefusals(int aNumSpaces, char **somePaths)
{
	ModelData		*md;
	MapsLayout		L;
	char			theText[512];
	MapColor		theColor;
	Matrix			theOld;
	uint64_t		theCount;
	static MapsHistory	theHistory;
	int				s;

	LayOutMaps(MAPS_START_WIDTH, MAPS_START_HEIGHT, &L);

	//	The telescope tiling is built for the place where you are:  you may turn, but not move.
	md = LoadSpace(somePaths[0], 0.0);
	if (md == NULL)
	{
		CHECK(false, "%s didn't load", somePaths[0]);
		return;
	}
	RandomPlacement(md, OwnReach(md));
	RememberMapsPlace(md, &theHistory);
	RandomPlacement(md, OwnReach(md));
	CHECK(MapsAllowMoves(md) && CanGoBack(md, &theHistory), "you can't move");
	CHECK(strcmp(MapsHowToText(md), "Drag on a map to go there.\nOption-drag to look there.\nScroll to move through the cuts.") == 0, "\"%s\"", MapsHowToText(md));
	md->itsTelescopeFlag	= true;
	theOld					= md->itsUserBodyPlacement;
	theCount				= md->itsChangeCount;
	CHECK( ! MapsAllowMoves(md) && ! CanGoBack(md, &theHistory), "the telescope tiling lets you move");
	CHECK(strstr(MapsHowToText(md), "Option-drag on a map to look there.") != NULL && strstr(MapsHowToText(md), "you can't move") != NULL, "\"%s\"", MapsHowToText(md));
	CHECK( ! GoToMapPoint(md, &L, MapFromAbove, L.itsMaps[0].itsLeft + 100.0, L.itsMaps[0].itsTop + 100.0)
		&& ! MoveThroughMap(md, &L, MapFromAbove, 10.0) && ! GoBackOnMaps(md, &theHistory)
		&& SameMatrix(&md->itsUserBodyPlacement, &theOld) && md->itsChangeCount == theCount, "the telescope tiling moved you");
	DrawMaps(md, 1000.0, 800.0, &L, &gPicture);
	CHECK(gPicture.itsState == MapsDrawn && gPicture.itsNumShapes > 30, "no maps with the telescope tiling");
	CHECK(LookAtMapPoint(md, &L, MapFromAbove, L.itsMaps[0].itsLeft + 100.0, L.itsMaps[0].itsTop + 100.0)
	   && memcmp(md->itsUserBodyPlacement.m[2], theOld.m[2], sizeof(theOld.m[2])) != 0, "the telescope tiling doesn't let you look");
	md->itsTelescopeFlag	= false;

	//	Points and maps that aren't there.
	theOld		= md->itsUserBodyPlacement;
	theCount	= md->itsChangeCount;
	CHECK( ! GoToMapPoint(md, &L, NUM_MAPS, 100.0, 100.0) && ! LookAtMapPoint(md, &L, NUM_MAPS, 100.0, 100.0) && ! MoveThroughMap(md, &L, NUM_MAPS, 10.0)
		&& ! GoToMapPoint(md, &L, MapFromSide, NAN, 100.0) && ! LookAtMapPoint(md, &L, MapFromSide, 100.0, INFINITY) && ! MoveThroughMap(md, &L, MapFromSide, NAN)
		&& ! MoveThroughMap(md, &L, MapFromSide, 0.0)
		&& SameMatrix(&md->itsUserBodyPlacement, &theOld) && md->itsChangeCount == theCount, "a map that isn't there moves you");

	//	A view of no size has no part in the maps, and the synthetic deep field hides the objects there.
	DrawMaps(md, 0.0, 0.0, &L, &gPicture);
	CHECK(gPicture.itsState == MapsDrawn && gPicture.itsNumShapes > 30, "no maps for a view without a size");
	RandomObjects(md, true);
	md->itsObjects[ObjectSlotCenter].itsShown	= true;
	md->itsUserBodyPlacement = (Matrix){{{1.0, 0.0, 0.0, 0.0}, {0.0, 1.0, 0.0, 0.0}, {0.0, 0.0, 1.0, 0.0}, {0.0, 0.0, 0.0, 1.0}}, ImagePositive};
	{
		unsigned int	i,
						theNumDots[2]	= {0, 0};

		for (s = 0; s < 2; s++)
		{
			md->itsSynthetic.itsFlag = (s == 1);
			DrawMaps(md, 1000.0, 800.0, &L, &gPicture);
			for (i = 0; i < gPicture.itsNumShapes; i++)
				if (gPicture.itsShapes[i].itsKind == MapShapeDots
				 && (IsColor(&gPicture.itsShapes[i].itsColor, gOwnColors[0].itsObjects, 1.0) || IsColor(&gPicture.itsShapes[i].itsColor, gOwnColors[0].itsObjects, 0.55)))
					theNumDots[s] += gPicture.itsShapes[i].itsNumPoints;
		}
		CHECK(theNumDots[0] >= 3 && theNumDots[1] == 0, "%u objects on the maps, and %u with the synthetic deep field", theNumDots[0], theNumDots[1]);
	}
	ShutDownModelData(md);
	free(md);

	//	No space yet.
	md = (ModelData *) calloc(1, SizeOfModelData());
	SetUpModelData(md);
	memset(&gPicture, 0xEE, sizeof(gPicture));
	DrawMaps(md, 1000.0, 800.0, &L, &gPicture);
	MapsPlaceText(md, theText, sizeof(theText));
	CHECK(gPicture.itsState == MapsNoTile && gPicture.itsNumShapes == 0 && strcmp(theText, "There is no space to map.") == 0 && ! MapsWallText(md, theText, sizeof(theText), &theColor) && theText[0] == 0
		&& MapsHowToText(md)[0] == 0,
		"maps without a space:  state %d, %u shapes, \"%s\"", (int) gPicture.itsState, gPicture.itsNumShapes, theText);
	ShutDownModelData(md);
	free(md);

	//	Spaces without walls.
	for (s = 1; s < aNumSpaces; s++)
	{
		md = LoadSpace(somePaths[s], 0.0);
		if (md == NULL)
		{
			CHECK(false, "%s didn't load", somePaths[s]);
			continue;
		}
		md->itsLightBackgroundFlag = true;
		memset(&gPicture, 0xEE, sizeof(gPicture));
		DrawMaps(md, 1000.0, 800.0, &L, &gPicture);
		MapsPlaceText(md, theText, sizeof(theText));
		theOld		= md->itsUserBodyPlacement;
		theCount	= md->itsChangeCount;
		CHECK(gPicture.itsState == MapsNoTile && gPicture.itsNumShapes == 0 && gPicture.itsNumPoints == 0 && IsColor(&gPicture.itsPageColor, gOwnColors[1].itsPage, 1.0),
			"%s:  maps of a space without walls", SpaceName(somePaths[s]));
		CHECK(strcmp(theText, "This space has no walls, so there is no tile to map.") == 0 && ! MapsWallText(md, theText, sizeof(theText), NULL) && MapsHowToText(md)[0] == 0, "%s:  \"%s\"", SpaceName(somePaths[s]), theText);
		CHECK( ! MapsAllowMoves(md) && ! GoToMapPoint(md, &L, MapFromAbove, 100.0, 100.0) && ! LookAtMapPoint(md, &L, MapFromAbove, 100.0, 100.0) && ! MoveThroughMap(md, &L, MapFromAbove, 5.0)
			&& ! LevelObserver(md) && SameMatrix(&md->itsUserBodyPlacement, &theOld) && md->itsChangeCount == theCount, "%s:  a space without walls moves you", SpaceName(somePaths[s]));
		ShutDownModelData(md);
		free(md);
	}
	printf("  the telescope tiling, points off the maps, a view of no size, the synthetic deep field, no space, and %d without walls\n", aNumSpaces - 1);
}


//	------------------------------------------------------------------
//	The maps as a picture, to look at
//	------------------------------------------------------------------

static void PrintColor(FILE *f, const char *aName, const MapColor *aColor)
{
	fprintf(f, " %s='rgb(%d,%d,%d)' %s-opacity='%g'", aName, (int) (255.0*aColor->itsRed + 0.5), (int) (255.0*aColor->itsGreen + 0.5), (int) (255.0*aColor->itsBlue + 0.5), aName, aColor->itsAlpha);
}

static int MakePicture(char **a)
{
	ModelData		*md	= LoadSpace(a[0], 0.0);
	double			w	= atof(a[2]),
					h	= atof(a[3]),
					P[3],
					k,
					s;
	Vector			X;
	Matrix			theRoll,
					theTilt,
					theTurn,
					theSlide,
					M;
	MapsLayout		L;
	FILE			*f;
	unsigned int	i,
					j;
	char			theText[512];
	MapColor		theColor;

	if (md == NULL)
		return 1;
	k = Curvature(md);
	for (j = 0; j < 3; j++)
		P[j] = atof(a[4 + j]);
	s = 1.0 / sqrt(1.0 + k*(P[0]*P[0] + P[1]*P[1] + P[2]*P[2]));
	X = (Vector){{s*P[0], s*P[1], s*P[2], s}};
	MatrixRotation(&theRoll, 0.0, 0.0, atof(a[9])*PI/180.0);
	MatrixRotation(&theTilt, -atof(a[8])*PI/180.0, 0.0, 0.0);
	MatrixRotation(&theTurn, 0.0, atof(a[7])*PI/180.0, 0.0);
	MatrixTranslationToPoint(&theSlide, md->itsSpaceType, &X);
	MatrixProduct(&theRoll, &theTilt, &M);
	MatrixProduct(&M, &theTurn, &M);
	MatrixProduct(&M, &theSlide, &M);
	md->itsUserBodyPlacement	= M;
	SetFieldOfView(md, atof(a[10]));
	md->itsLightBackgroundFlag	= (atoi(a[11]) != 0);
	if (atoi(a[12]) > 0)
	{
		md->itsObjects[ObjectSlotSeveral].itsShown	= true;
		md->itsObjects[ObjectSlotSeveral].itsKind	= CenterpieceGalaxy;
		md->itsObjects[ObjectSlotSeveral].itsCount	= (unsigned int) atoi(a[12]);
		(void) RefreshAllScatterPoints(md);
	}
	LayOutMaps(w, h, &L);
	DrawMaps(md, 1200.0, 800.0, &L, &gPicture);

	f = fopen(a[1], "w");
	if (f == NULL)
		return 1;
	fprintf(f, "<svg xmlns='http://www.w3.org/2000/svg' width='%g' height='%g' font-family='Helvetica, Arial, sans-serif'>\n<rect width='%g' height='%g'", w, h, w, h);
	PrintColor(f, "fill", &gPicture.itsPageColor);
	fprintf(f, "/>\n<defs>");
	for (i = 0; i < 3; i++)
		fprintf(f, "<clipPath id='c%u'><rect x='%g' y='%g' width='%g' height='%g'/></clipPath>", i, L.itsMaps[i].itsLeft, L.itsMaps[i].itsTop, L.itsMaps[i].itsWidth, L.itsMaps[i].itsHeight);
	fprintf(f, "</defs>\n");
	for (i = 0; i < gPicture.itsNumShapes; i++)
	{
		const MapShape	*t		= &gPicture.itsShapes[i];
		const float		(*p)[2]	= &gPicture.itsPoints[t->itsFirstPoint];
		char			theClip[40]	= "";

		if (t->itsMap >= 0)
			snprintf(theClip, sizeof(theClip), " clip-path='url(#c%d)'", t->itsMap);
		switch (t->itsKind)
		{
			case MapShapeArea:
			case MapShapeLine:
				fprintf(f, "<%s%s points='", (t->itsKind == MapShapeArea ? "polygon" : "polyline"), theClip);
				for (j = 0; j < t->itsNumPoints; j++)
					fprintf(f, "%.2f,%.2f ", p[j][0], p[j][1]);
				fprintf(f, "'");
				PrintColor(f, (t->itsKind == MapShapeArea ? "fill" : "stroke"), &t->itsColor);
				if (t->itsKind == MapShapeLine)
					fprintf(f, " fill='none' stroke-linecap='round' stroke-linejoin='round' stroke-width='%g'", t->itsSize);
				fprintf(f, "/>\n");
				break;

			case MapShapeDots:
				for (j = 0; j < t->itsNumPoints; j++)
				{
					fprintf(f, "<circle%s cx='%.2f' cy='%.2f' r='%g'", theClip, p[j][0], p[j][1], t->itsSize);
					PrintColor(f, "fill", &t->itsColor);
					fprintf(f, "/>\n");
				}
				break;

			case MapShapeText:
				fprintf(f, "<text x='%.2f' y='%.2f' dominant-baseline='central' text-anchor='%s' font-size='%g'%s", p[0][0], p[0][1],
					(t->itsAlign == MapTextLeft ? "start" : (t->itsAlign == MapTextRight ? "end" : "middle")), t->itsSize, (t->itsMap < 0 ? " font-weight='bold'" : ""));
				PrintColor(f, "fill", &t->itsColor);
				fprintf(f, ">%s</text>\n", t->itsText);
				break;
		}
	}
	MapsPlaceText(md, theText, sizeof(theText));
	fprintf(f, "<text x='%g' y='%g' font-size='14' fill='%s'>%s</text>\n", L.itsTextRect.itsLeft, L.itsTextRect.itsTop + 40.0, (md->itsLightBackgroundFlag ? "#222" : "#ddd"), theText);
	if (MapsWallText(md, theText, sizeof(theText), &theColor))
	{
		fprintf(f, "<text x='%g' y='%g' font-size='14'", L.itsTextRect.itsLeft, L.itsTextRect.itsTop + 64.0);
		PrintColor(f, "fill", &theColor);
		fprintf(f, ">%s</text>\n", theText);
	}
	fprintf(f, "</svg>\n");
	fclose(f);
	printf("%u shapes, %u points\n", gPicture.itsNumShapes, gPicture.itsNumPoints);
	ShutDownModelData(md);
	free(md);
	return 0;
}


int main(int argc, char **argv)
{
	int	i;

	if (argc == 3 && strcmp(argv[1], "layout") == 0)
		TestLayout((unsigned int) atoi(argv[2]));
	else if (argc >= 4 && strcmp(argv[1], "draw") == 0)
		for (i = 3; i < argc; i++)
			TestDraw((unsigned int) atoi(argv[2]), argv[i]);
	else if (argc >= 4 && strcmp(argv[1], "moves") == 0)
	{
		for (i = 3; i < argc; i++)
			TestMoves((unsigned int) atoi(argv[2]), argv[i]);
		printf("frames went by %u times while the observer rested, and changed the last bits of the placement %u times\n", gNumRests, gNumNewBits);
		CHECK(gNumNewBits > 0, "no frame changed a bit, so this doesn't test whether Back still knows the place");
	}
	else if (argc >= 3 && strcmp(argv[1], "refusals") == 0)
		TestRefusals(argc - 2, argv + 2);
	else if (argc == 15 && strcmp(argv[1], "picture") == 0)
		return MakePicture(argv + 2);
	else
	{
		fprintf(stderr, "usage:  see the opening comment of test-maps.c\n");
		return 2;
	}
	printf("%u checks, %u failures\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
