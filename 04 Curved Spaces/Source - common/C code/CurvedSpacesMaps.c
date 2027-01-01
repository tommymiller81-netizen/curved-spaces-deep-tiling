//	CurvedSpacesMaps.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.14).
//	See CurvedSpacesMaps.h and "The maps" in "Read Me - Deep Tiling.txt".
//
//	Where the maps put a point of the tile.  Write the point as (x, y, z, w) in the tile's own
//	coordinates, with the tile's center at (0, 0, 0, 1), and let P = (x/w, y/w, z/w).
//	In a flat space P is the point's ordinary place.  In a hyperbolic space it is its place in
//	the Klein model, at the distance tanh d from the center (r₁/R, in the de Sitter view's terms).
//	In a spherical space it is its place in the gnomonic projection, at the distance tan d.
//	In all three every straight line of the space is straight, and every wall is flat.  So a cut
//	through you, which keeps one of the three coordinates of P at your own value, is a part of a
//	plane of the space, its border is a polygon with one side for each wall that it meets, and
//	what your view takes in of it is a wedge with straight sides.
//
//	The maps of flat and hyperbolic spaces show P as it is.  A lens space's tile reaches out to
//	d = π/2, where tan d is infinite, so the maps of spherical spaces show P at the distance
//	tan(d/2) from the center instead (the stereographic projection), and their walls look curved.
//
//	A few letters:  k is the metric's last sign, +1 for spherical, 0 for flat and -1 for hyperbolic
//	spaces, so that <u,v> = ux vx + uy vy + uz vz + k uw vw.  The rows of the observer's placement are
//	the observer's right, up and forward vectors and the observer's own point, in the tile's coordinates.

#include "CurvedSpacesMaps.h"
#include "GeometryGamesUtilities-Common.h"
#include <math.h>
#include <stdio.h>
#include <string.h>


const MapInfo	gMapInfo[NUM_MAPS] =
{
	{"From above",		"left",		"right",	"front",	"back",		0, 2, 1, +1.0},
	{"From the front",	"left",		"right",	"bottom",	"top",		0, 1, 2, -1.0},
	{"From the side",	"front",	"back",		"bottom",	"top",		2, 1, 0, +1.0}
};

//	The names of the tile's sides stand in each map's square, NAME_MARGIN points from its edge.  The longest
//	of those beside the tile, "front" and "back", take a little less than NAME_WIDTH times their type's size.
#define NAME_MARGIN			3.0
#define NAME_WIDTH			2.3

//	The room for a map's title, in units of its type's size.
#define TITLE_HEIGHT		1.7

//	Objects show on a map when they lie within this much of the tile's size from the cut.
#define SLAB_SHARE			0.10

//	A click outside the cut, or on its very border, leads this far of the way from the middle of the cut
//	to the nearest point of its border, so that you stay in the tile.
#define BORDER_SHARE		0.998

//	An observer on a wall, or past it by a rounding, counts as inside it by this share of the way to the wall.
#define WALL_HAIR			1.0e-9

//	The sides of the polygon that the walls' cuts start from, in units of P:  farther out than any tile reaches,
//	but in a lens space, whose tile reaches out to infinity.
#define HYPERBOLIC_FAR		1.0
#define SPHERICAL_FAR		1.0e6

#define MAX_CUT_CORNERS		(MAX_MAP_WALLS + 16)
#define MAX_MAP_CORNERS		1024			//	the tile's corners;  one with more has no objects at vertices either (see MAX_DOMAIN_VERTICES in CurvedSpacesFileIO.c)
#if (MAX_FACE_CENTERS > MAX_MAP_CORNERS)
#error DrawObjects() keeps the points on the walls and those at the corners in the same memory.
#endif
#define ARC_STEP			(PI / 60.0)		//	how finely the curved lines of a spherical space's maps are drawn
#define MAX_ARC_PIECES		64				//	in one line

//	A tile's walls and the observer in it.
typedef struct
{
	SpaceType		itsSpaceType;
	double			itsCurvature;				//	k, see above
	unsigned int	itsNumWalls;
	Vector			itsWalls[MAX_MAP_WALLS];	//	inside the tile, <wall, point> ≤ 0 with an ordinary (++++) product
	double			itsHues[MAX_MAP_WALLS];
	bool			itsMirrors[MAX_MAP_WALLS];
	double			itsReach;					//	the farthest that the tile's shown points lie from the center,
												//		measured along the axes
	Matrix			itsPlacement;				//	the observer's
	double			itsPoint[3];				//	the observer's P
} MapTile;

//	A convex polygon in a cut, given by the P of its corners across and up the map.
//	Side i runs from corner i to the next one.
typedef struct
{
	unsigned int	itsNumCorners;
	double			itsCorners[MAX_CUT_CORNERS][2];
	int				itsSides[MAX_CUT_CORNERS];	//	the wall that side i lies on, or -1
} MapCut;

//	What the maps are drawn in.
typedef struct
{
	MapColor	itsPage,
				itsGround,		//	a map's square
				itsCut,			//	the cut through you
				itsView,		//		the part of it in your view
				itsMiddle,		//	the outline of the cut through the tile's middle
				itsText,
				itsObjects,
				itsYou,
				itsYouEdge,
				itsArrow,
				itsPlanes[NUM_MAPS];	//	each map's own color, for its title and its line on the other two
	double		itsWallSaturation,
				itsWallLightness;
} MapPalette;

//	The first two are the page's and the panel's color of the plain round look (CurvedSpacesLook.c) since version 6.3.18.
static const MapPalette	gDarkPalette =
{
	{0.0902f, 0.0980f, 0.1098f, 1.0f},
	{0.1176f, 0.1294f, 0.1412f, 1.0f},
	{0.19f, 0.20f, 0.24f, 1.0f},
	{0.42f, 0.41f, 0.30f, 1.0f},
	{0.42f, 0.43f, 0.48f, 1.0f},
	{0.80f, 0.80f, 0.83f, 1.0f},
	{0.88f, 0.87f, 0.80f, 1.0f},
	{1.00f, 1.00f, 1.00f, 1.0f},
	{0.00f, 0.00f, 0.00f, 1.0f},
	{1.00f, 0.86f, 0.25f, 1.0f},
	{{0.40f, 0.76f, 0.98f, 1.0f}, {0.98f, 0.66f, 0.20f, 1.0f}, {0.95f, 0.58f, 0.82f, 1.0f}},
	0.70, 0.60
};
static const MapPalette	gLightPalette =
{
	{1.0000f, 1.0000f, 1.0000f, 1.0f},
	{0.9569f, 0.9686f, 0.9765f, 1.0f},
	{0.86f, 0.87f, 0.90f, 1.0f},
	{1.00f, 0.94f, 0.66f, 1.0f},
	{0.55f, 0.56f, 0.60f, 1.0f},
	{0.20f, 0.20f, 0.23f, 1.0f},
	{0.30f, 0.30f, 0.34f, 1.0f},
	{0.00f, 0.00f, 0.00f, 1.0f},
	{1.00f, 1.00f, 1.00f, 1.0f},
	{0.75f, 0.12f, 0.05f, 1.0f},
	{{0.00f, 0.40f, 0.65f, 1.0f}, {0.72f, 0.36f, 0.00f, 1.0f}, {0.62f, 0.18f, 0.46f, 1.0f}},
	0.75, 0.42
};


#pragma mark -
#pragma mark Layout

static double Clamp(double x, double aMin, double aMax)
{
	return (x < aMin ? aMin : (x > aMax ? aMax : x));
}

static double TitleSize(
	double	aSide)	//	of the map
{
	return Clamp(0.05 * aSide, 13.0, 26.0);
}

static double LargestSide(	//	of a map with its title above it
	double	aWidth,		//	the room for the two
	double	aHeight)
{
	//	The side s for which s and the title's height, TITLE_HEIGHT times TitleSize(s), take all of aHeight:
	//	the title is at its smallest up to s = 13/0.05 = 260 and at its largest from s = 26/0.05 = 520 on.
	double	s;

	s = aHeight - TITLE_HEIGHT * 13.0;
	if (s > 260.0)
		s = aHeight / (1.0 + TITLE_HEIGHT * 0.05);
	if (s > 520.0)
		s = aHeight - TITLE_HEIGHT * 26.0;
	return fmax(1.0, floor(fmin(aWidth, s)));
}

void LayOutMaps(
	double		aWidth,
	double		aHeight,
	MapsLayout	*aLayout)
{
	//	Two by two, or in a row of four, whichever makes the maps larger.
	const double	theMargin		= 12.0,
					theSquareSide	= LargestSide((aWidth - 3.0*theMargin) / 2.0, (aHeight - 3.0*theMargin) / 2.0),
					theRowSide		= LargestSide((aWidth - 5.0*theMargin) / 4.0,  aHeight - 2.0*theMargin),
					theSide			= fmax(theSquareSide, theRowSide),
					theTitleHeight	= TITLE_HEIGHT * TitleSize(theSide);
	double			theLeft,
					theTop;
	unsigned int	i,
					theColumn,
					theRow;

	//	The type grows with the maps:  15 points for a map 300 points across.
	aLayout->itsRowFlag		= (theRowSide > theSquareSide);
	aLayout->itsTitleSize	= TitleSize(theSide);
	aLayout->itsLabelSize	= Clamp(0.043 * theSide, 12.0, 22.0);

	//	The tile takes what the names leave of a map, at its widest, and so do the lines for the other two maps'
	//	cuts, which show a little beyond a wall (4 points thick on a map 300 points across).
	aLayout->itsLineReach	= fmax(0.5*theSide - NAME_MARGIN - NAME_WIDTH*aLayout->itsLabelSize - 2.0, 0.30*theSide);
	aLayout->itsTileReach	= aLayout->itsLineReach - 4.0*theSide/300.0;

	if (aLayout->itsRowFlag)
	{
		theLeft	= floor(0.5 * (aWidth  - 4.0*theSide - 3.0*theMargin));
		theTop	= floor(0.5 * (aHeight - theSide - theTitleHeight));
	}
	else
	{
		theLeft	= floor(0.5 * (aWidth  - 2.0*theSide - theMargin));
		theTop	= floor(0.5 * (aHeight - 2.0*(theSide + theTitleHeight) - theMargin));
	}

	for (i = 0; i <= NUM_MAPS; i++)	//	the text comes last in a row, and top right in the square
	{
		MapRect	theCell;

		if (aLayout->itsRowFlag)
		{
			theColumn	= i;
			theRow		= 0;
		}
		else
		{
			theColumn	= (i == MapFromSide || i == NUM_MAPS ? 1 : 0);
			theRow		= (i == MapFromFront || i == MapFromSide ? 1 : 0);
		}
		theCell.itsLeft		= theLeft + theColumn * (theSide + theMargin);
		theCell.itsTop		= theTop  + theRow    * (theSide + theTitleHeight + theMargin);
		theCell.itsWidth	= theSide;
		theCell.itsHeight	= theSide + theTitleHeight;

		if (i < NUM_MAPS)
		{
			aLayout->itsTitles[i]				= theCell;
			aLayout->itsTitles[i].itsHeight		= theTitleHeight;
			aLayout->itsMaps[i]					= theCell;
			aLayout->itsMaps[i].itsTop			+= theTitleHeight;
			aLayout->itsMaps[i].itsHeight		= theSide;
		}
		else
			aLayout->itsTextRect = theCell;
	}
}

MapKind MapAtPoint(
	const MapsLayout	*aLayout,
	double				aLeft,
	double				aTop)
{
	unsigned int	i;

	for (i = 0; i < NUM_MAPS; i++)
		if (aLeft >= aLayout->itsMaps[i].itsLeft
		 && aLeft <  aLayout->itsMaps[i].itsLeft + aLayout->itsMaps[i].itsWidth
		 && aTop  >= aLayout->itsMaps[i].itsTop
		 && aTop  <  aLayout->itsMaps[i].itsTop  + aLayout->itsMaps[i].itsHeight)
		{
			return (MapKind) i;
		}

	return NUM_MAPS;
}


#pragma mark -
#pragma mark The tile

static double MetricProduct(	//	<u,v>, see the top of the file
	double			aCurvature,
	const double	u[4],
	const double	v[4])
{
	return u[0]*v[0] + u[1]*v[1] + u[2]*v[2] + aCurvature*u[3]*v[3];
}

static double PlainProduct(
	const double	u[4],
	const double	v[4])
{
	return u[0]*v[0] + u[1]*v[1] + u[2]*v[2] + u[3]*v[3];
}

static double DistanceFromCenter(	//	of the observer's tile, which is at (0, 0, 0, 1)
	SpaceType		aSpaceType,
	const double	aPoint[4])
{
	const double	theLength	= sqrt(aPoint[0]*aPoint[0] + aPoint[1]*aPoint[1] + aPoint[2]*aPoint[2]);

	switch (aSpaceType)
	{
		case SpaceHyperbolic:	return asinh(theLength);
		case SpaceSpherical:	return atan2(theLength, aPoint[3]);
		default:				return theLength;
	}
}

static MapsState ReadMapTile(
	ModelData	*md,
	MapTile		*aTile)
{
	static const double	theFarthest	= 1.0e9;	//	in units of P:  no tile that's a closed space reaches so far
	Vector				*theVertices;
	unsigned int		theNumVertices,
						i,
						j;
	double				w,
						t,
						s;

	if (md->itsDirichletDomain == NULL
	 || (md->itsSpaceType != SpaceSpherical && md->itsSpaceType != SpaceFlat && md->itsSpaceType != SpaceHyperbolic))
	{
		return MapsNoTile;
	}

	aTile->itsSpaceType	= md->itsSpaceType;
	aTile->itsCurvature	= (md->itsSpaceType == SpaceSpherical ? +1.0 : (md->itsSpaceType == SpaceFlat ? 0.0 : -1.0));
	aTile->itsNumWalls	= GetDirichletDomainFaces(md->itsDirichletDomain, MAX_MAP_WALLS, aTile->itsWalls, NULL);
	if (aTile->itsNumWalls > MAX_MAP_WALLS)
		return MapsTooManyWalls;
	GetDirichletDomainFaceHues(md->itsDirichletDomain, MAX_MAP_WALLS, aTile->itsHues, aTile->itsMirrors);

	//	How far the tile reaches.
	aTile->itsReach = 0.0;
	if (aTile->itsSpaceType == SpaceSpherical)
		aTile->itsReach = tan(0.5 * DirichletDomainOutradius(md->itsDirichletDomain));
	else
	{
		theVertices = (Vector *) GET_MEMORY(MAX_MAP_CORNERS * sizeof(Vector));
		if (theVertices == NULL)
			return MapsNoTile;
		theNumVertices = GetDirichletDomainVertices(md->itsDirichletDomain, MAX_MAP_CORNERS, theVertices);
		for (i = 0; i < theNumVertices; i++)
			for (j = 0; j < 3; j++)
				if (theVertices[i].v[3] > 0.0
				 && aTile->itsReach < fabs(theVertices[i].v[j]) / theVertices[i].v[3])
				{
					aTile->itsReach = fabs(theVertices[i].v[j]) / theVertices[i].v[3];
				}
		FREE_MEMORY_SAFELY(theVertices);
	}
	if ( ! (aTile->itsReach > 0.0 && aTile->itsReach < theFarthest) )
		return MapsNoTile;

	//	The observer, brought back into the tile if a slide has just taken him/her out of it
	//	(the program does that itself before the next frame:  see UpdateUserPlacement()).
	aTile->itsPlacement = md->itsUserBodyPlacement;
	for (i = 0; i < 8; i++)
		StayInDirichletDomain(md->itsDirichletDomain, &aTile->itsPlacement);
	w = aTile->itsPlacement.m[3][3];
	if ( ! (w > 1.0 / SPHERICAL_FAR) )	//	on the rim of a lens
		w = 1.0 / SPHERICAL_FAR;
	for (j = 0; j < 3; j++)
		aTile->itsPoint[j] = aTile->itsPlacement.m[3][j] / w;

	//	On a wall, or past it by as little as the program allows (see RESTORING_EPSILON), a map cut along
	//	that wall would be empty.  So bring the point to at least a hair inside, toward the tile's center.
	s = 1.0;
	for (i = 0; i < aTile->itsNumWalls; i++)
	{
		t = aTile->itsWalls[i].v[0]*aTile->itsPoint[0] + aTile->itsWalls[i].v[1]*aTile->itsPoint[1] + aTile->itsWalls[i].v[2]*aTile->itsPoint[2];
		w = (1.0 - WALL_HAIR) * fmax(0.0, - aTile->itsWalls[i].v[3]);
		if (s*t > w)
			s = w / t;
	}
	for (j = 0; j < 3; j++)
		aTile->itsPoint[j] *= s;

	return MapsDrawn;
}

static void ShownPoint(	//	what a map shows of the point P (see the top of the file)
	const MapTile	*aTile,
	const double	aPoint[3],
	double			aShownPoint[3])
{
	double			theFactor;
	unsigned int	j;

	theFactor = 1.0;
	if (aTile->itsSpaceType == SpaceSpherical)
		theFactor = 1.0 / (1.0 + sqrt(1.0 + aPoint[0]*aPoint[0] + aPoint[1]*aPoint[1] + aPoint[2]*aPoint[2]));
	for (j = 0; j < 3; j++)
		aShownPoint[j] = theFactor * aPoint[j];
}

static void PointShownAt(	//	the point P of the observer's cut that aMap shows at (across, up)
	const MapTile	*aTile,
	MapKind			aMap,
	double			anAcross,
	double			anUp,
	double			aPoint[3])
{
	const MapInfo	*theInfo	= &gMapInfo[aMap];
	double			t			= aTile->itsPoint[theInfo->itsThrough],
					q2,
					w,
					theFactor	= 1.0;

	if (aTile->itsSpaceType == SpaceSpherical)
	{
		//	The point is (x, y, z, w) on the unit 3-sphere, and the map shows (x, y, z)/(1 + w).  With
		//	q² = across² + up², and t w for the coordinate through the page, x² + y² + z² + w² = 1 gives
		//		(1 + q² + t²) w² + 2 q² w + q² - 1 = 0.
		//	Out to q = 1 lies the half of the sphere around the tile's center.  (Its very edge would be at infinity.)
		static const double	theLargest	= 0.99999;	//	which stays well within SPHERICAL_FAR

		q2 = anAcross*anAcross + anUp*anUp;
		if (q2 > theLargest)
		{
			anAcross	*= sqrt(theLargest / q2);
			anUp		*= sqrt(theLargest / q2);
			q2			 = theLargest;
		}
		w = (sqrt(1.0 + t*t*(1.0 - q2)) - q2) / (1.0 + q2 + t*t);
		theFactor = (1.0 + w) / w;
	}
	aPoint[theInfo->itsAcross]	= theFactor * anAcross;
	aPoint[theInfo->itsUp]		= theFactor * anUp;
	aPoint[theInfo->itsThrough]	= t;
}

//	A straight line of a cut, as a map shows it:  straight, or in a spherical space curved,
//	and then drawn in pieces, equal steps along the great circle between its ends.
typedef struct
{
	double			itsEnds[2][4],	//	(P, 1), which in a spherical space is brought to the unit 3-sphere
					itsAngle;		//	between the two there, 0 in the other spaces
	unsigned int	itsNumPieces;
} MapLine;

static void StartLine(
	const MapTile	*aTile,
	MapKind			aMap,
	const double	aStart[2],	//	the P of its ends, across and up the map
	const double	aStop[2],
	double			aThrough,
	MapLine			*aLine)
{
	const MapInfo	*theInfo	= &gMapInfo[aMap];
	double			theLength;
	unsigned int	i,
					j;

	for (i = 0; i < 2; i++)
	{
		aLine->itsEnds[i][theInfo->itsAcross]	= (i == 0 ? aStart : aStop)[0];
		aLine->itsEnds[i][theInfo->itsUp]		= (i == 0 ? aStart : aStop)[1];
		aLine->itsEnds[i][theInfo->itsThrough]	= aThrough;
		aLine->itsEnds[i][3]					= 1.0;
	}
	aLine->itsAngle		= 0.0;
	aLine->itsNumPieces	= 1;

	if (aTile->itsSpaceType == SpaceSpherical)
	{
		for (i = 0; i < 2; i++)
		{
			theLength = sqrt(PlainProduct(aLine->itsEnds[i], aLine->itsEnds[i]));
			for (j = 0; j < 4; j++)
				aLine->itsEnds[i][j] /= theLength;
		}
		aLine->itsAngle		= SafeAcos(PlainProduct(aLine->itsEnds[0], aLine->itsEnds[1]));
		aLine->itsNumPieces	= 1 + (unsigned int) (aLine->itsAngle / ARC_STEP);
		if (aLine->itsNumPieces > MAX_ARC_PIECES)
			aLine->itsNumPieces = MAX_ARC_PIECES;
	}
}

static void ShownPointOfLine(
	const MapTile	*aTile,
	const MapLine	*aLine,
	unsigned int	aPiece,			//	the point where that piece begins, or for itsNumPieces the line's end
	double			aShownPoint[3])
{
	double			s	= (double) aPiece / (double) aLine->itsNumPieces,
					theWeights[2],
					theLast,
					thePoint[3];
	unsigned int	j;

	theWeights[0]	= (aLine->itsAngle > 1.0e-6 ? sin((1.0 - s) * aLine->itsAngle) : 1.0 - s);
	theWeights[1]	= (aLine->itsAngle > 1.0e-6 ? sin(       s  * aLine->itsAngle) :       s);
	theLast			= theWeights[0]*aLine->itsEnds[0][3] + theWeights[1]*aLine->itsEnds[1][3];
	for (j = 0; j < 3; j++)
		thePoint[j] = (theWeights[0]*aLine->itsEnds[0][j] + theWeights[1]*aLine->itsEnds[1][j]) / theLast;
	ShownPoint(aTile, thePoint, aShownPoint);
}

static void CutWithHalfspace(
	MapCut			*aCut,			//	input and output
	const double	aHalfspace[4],	//	what remains has <halfspace, (P, 1)> ≤ 0
	const MapInfo	*anInfo,
	double			aThrough,		//	the cut's own coordinate
	int				aSide)			//	for itsSides[]
{
	//	Sutherland and Hodgman's way of cutting a polygon, for a convex one:  at most one side of it goes,
	//	with the corners beyond the line, and the line itself becomes a side.
	MapCut			theResult;
	double			theValues[MAX_CUT_CORNERS],
					s;
	unsigned int	i,
					j;

	for (i = 0; i < aCut->itsNumCorners; i++)
		theValues[i] = aHalfspace[anInfo->itsAcross ] * aCut->itsCorners[i][0]
					 + aHalfspace[anInfo->itsUp     ] * aCut->itsCorners[i][1]
					 + aHalfspace[anInfo->itsThrough] * aThrough
					 + aHalfspace[3];

	theResult.itsNumCorners = 0;
	for (i = 0; i < aCut->itsNumCorners; i++)
	{
		j = (i + 1) % aCut->itsNumCorners;

		if (theResult.itsNumCorners + 2 > MAX_CUT_CORNERS)
			break;	//	can't happen:  each half-space adds one corner at most

		if (theValues[i] <= 0.0)
		{
			theResult.itsCorners[theResult.itsNumCorners][0]	= aCut->itsCorners[i][0];
			theResult.itsCorners[theResult.itsNumCorners][1]	= aCut->itsCorners[i][1];
			theResult.itsSides[theResult.itsNumCorners]			= aCut->itsSides[i];
			theResult.itsNumCorners++;
		}
		if ((theValues[i] <= 0.0) != (theValues[j] <= 0.0))
		{
			s = theValues[i] / (theValues[i] - theValues[j]);
			theResult.itsCorners[theResult.itsNumCorners][0]	= aCut->itsCorners[i][0] + s*(aCut->itsCorners[j][0] - aCut->itsCorners[i][0]);
			theResult.itsCorners[theResult.itsNumCorners][1]	= aCut->itsCorners[i][1] + s*(aCut->itsCorners[j][1] - aCut->itsCorners[i][1]);
			//	Where the border leaves the half-space, its line begins.
			theResult.itsSides[theResult.itsNumCorners]			= (theValues[i] <= 0.0 ? aSide : aCut->itsSides[i]);
			theResult.itsNumCorners++;
		}
	}
	if (theResult.itsNumCorners < 3)
		theResult.itsNumCorners = 0;

	*aCut = theResult;
}

static bool SideShows(
	const MapCut	*aCut,
	unsigned int	aSide)
{
	//	A wall that only touches the cut, at a corner, has a side of no length there.
	const double	*theStart	= aCut->itsCorners[aSide],
					*theStop	= aCut->itsCorners[(aSide + 1) % aCut->itsNumCorners];

	return (aCut->itsSides[aSide] >= 0
		 && hypot(theStop[0] - theStart[0], theStop[1] - theStart[1]) > 1.0e-7);
}

static void CutTile(
	const MapTile	*aTile,
	MapKind			aMap,
	double			aThrough,	//	the observer's own coordinate through the page, or 0 for the tile's middle
	MapCut			*aCut)
{
	double			theFar;
	unsigned int	i;

	theFar = (aTile->itsSpaceType == SpaceHyperbolic ?	HYPERBOLIC_FAR :
			 (aTile->itsSpaceType == SpaceFlat ?		4.0 * aTile->itsReach : SPHERICAL_FAR));

	aCut->itsNumCorners = 4;
	for (i = 0; i < 4; i++)
	{
		aCut->itsCorners[i][0]	= (i == 1 || i == 2 ? +theFar : -theFar);
		aCut->itsCorners[i][1]	= (i == 2 || i == 3 ? +theFar : -theFar);
		aCut->itsSides[i]		= -1;
	}
	for (i = 0; i < aTile->itsNumWalls; i++)
		CutWithHalfspace(aCut, aTile->itsWalls[i].v, &gMapInfo[aMap], aThrough, (int) i);
}


#pragma mark -
#pragma mark Drawing

static MapColor WallColor(
	const MapPalette	*aPalette,
	double				aHue)
{
	//	The wall's own hue in a stronger color than the view's (AssignFaceColors() has
	//	saturation 0.3, lightness 0.5), as a thin line has little room to show it.
	RGBAColor	theColor;

	HSLAtoRGBA(&(HSLAColor){aHue, aPalette->itsWallSaturation, aPalette->itsWallLightness, 1.0}, &theColor);
	return (MapColor){(float) theColor.r, (float) theColor.g, (float) theColor.b, 1.0f};
}

static MapColor FaintColor(
	MapColor	aColor,
	double		anAlpha)
{
	aColor.itsAlpha *= (float) anAlpha;
	return aColor;
}

//	The shapes are made one at a time:  StartShape(), its points, EndShape().
typedef struct
{
	const MapTile		*itsTile;
	MapsPicture			*itsPicture;
	MapShape			itsShape;
	bool				itsGoodFlag;	//	every point so far had room and was a number
	MapKind				itsMap;
	double				itsCenter[2],	//	the map's middle in the window
						itsScale;		//	points for each unit of what the map shows
} MapPen;

static void StartShape(
	MapPen			*aPen,
	MapShapeKind	aKind,
	MapColor		aColor,
	double			aSize)
{
	memset(&aPen->itsShape, 0, sizeof(MapShape));	//	so that SameMaps() may compare every byte
	aPen->itsShape.itsKind			= aKind;
	aPen->itsShape.itsColor			= aColor;
	aPen->itsShape.itsSize			= (float) aSize;
	aPen->itsShape.itsFirstPoint	= aPen->itsPicture->itsNumPoints;
	aPen->itsShape.itsMap			= (int) aPen->itsMap;
	aPen->itsGoodFlag				= true;
}

static void AddWindowPoint(
	MapPen	*aPen,
	double	aLeft,
	double	aTop)
{
	unsigned int	theIndex	= aPen->itsShape.itsFirstPoint + aPen->itsShape.itsNumPoints;

	if (theIndex >= MAX_MAP_POINTS || ! isfinite(aLeft) || ! isfinite(aTop))
	{
		aPen->itsGoodFlag = false;
		return;
	}
	aPen->itsPicture->itsPoints[theIndex][0]	= (float) aLeft;
	aPen->itsPicture->itsPoints[theIndex][1]	= (float) aTop;
	aPen->itsShape.itsNumPoints++;
}

static void AddShownPoint(	//	of what the map shows, from the tile's center
	MapPen	*aPen,
	double	anAcross,
	double	anUp)
{
	AddWindowPoint(aPen, aPen->itsCenter[0] + aPen->itsScale * anAcross, aPen->itsCenter[1] - aPen->itsScale * anUp);
}

static void EndShape(
	MapPen	*aPen)
{
	MapsPicture	*thePicture = aPen->itsPicture;

	if (aPen->itsGoodFlag && aPen->itsShape.itsNumPoints > 0 && thePicture->itsNumShapes < MAX_MAP_SHAPES)
	{
		memcpy(&thePicture->itsShapes[thePicture->itsNumShapes++], &aPen->itsShape, sizeof(MapShape));	//	padding and all
		thePicture->itsNumPoints += aPen->itsShape.itsNumPoints;
	}
}

static void AddStraightLine(
	MapPen			*aPen,
	const double	aStart[2],	//	the P of its ends, across and up the map
	const double	aStop[2],
	double			aThrough,
	bool			aLastFlag)	//	with its last point too?
{
	const MapInfo	*theInfo	= &gMapInfo[aPen->itsMap];
	MapLine			theLine;
	double			theShownPoint[3];
	unsigned int	i;

	StartLine(aPen->itsTile, aPen->itsMap, aStart, aStop, aThrough, &theLine);
	for (i = 0; i < theLine.itsNumPieces + (aLastFlag ? 1 : 0); i++)
	{
		ShownPointOfLine(aPen->itsTile, &theLine, i, theShownPoint);
		AddShownPoint(aPen, theShownPoint[theInfo->itsAcross], theShownPoint[theInfo->itsUp]);
	}
}

static void DrawCutArea(
	MapPen			*aPen,
	const MapCut	*aCut,
	double			aThrough,
	MapColor		aColor)
{
	const float		(*thePoints)[2];
	unsigned int	i;

	StartShape(aPen, MapShapeArea, aColor, 0.0);
	for (i = 0; i < aCut->itsNumCorners; i++)
		AddStraightLine(aPen, aCut->itsCorners[i], aCut->itsCorners[(i + 1) % aCut->itsNumCorners], aThrough, false);

	//	A view that looks away from the cut meets it at your own place alone, and that's no area.
	thePoints = &aPen->itsPicture->itsPoints[aPen->itsShape.itsFirstPoint];
	for (i = 0; i < aPen->itsShape.itsNumPoints; i++)
		if (fabs(thePoints[i][0] - thePoints[0][0]) + fabs(thePoints[i][1] - thePoints[0][1]) > 0.01)
			break;
	if (i >= aPen->itsShape.itsNumPoints)
		aPen->itsGoodFlag = false;

	EndShape(aPen);
}

static void AddText(
	MapPen			*aPen,
	bool			aTitleFlag,	//	above its map rather than in it?
	const char		*aText,
	MapTextAlign	anAlign,
	double			aLeft,
	double			aTop,
	double			aSize,
	MapColor		aColor)
{
	StartShape(aPen, MapShapeText, aColor, aSize);
	AddWindowPoint(aPen, aLeft, aTop);
	aPen->itsShape.itsText	= aText;
	aPen->itsShape.itsAlign	= anAlign;
	if (aTitleFlag)
		aPen->itsShape.itsMap = -1;
	EndShape(aPen);
}

static unsigned int HomeCell(
	ModelData	*md)
{
	//	The tile that the observer is in, which the program always keeps at the middle of the tiling:
	//	the honeycomb's cells come near to far, so it's the first, if there is a honeycomb.
	unsigned int	i;

	if (md->itsHoneycomb != NULL)
		for (i = 0; i < md->itsHoneycomb->itsNumCells && i < 16; i++)
			if (fabs(md->itsHoneycomb->itsCells[i].itsMatrix.m[3][3] - 1.0) < 1.0e-9
			 && fabs(md->itsHoneycomb->itsCells[i].itsMatrix.m[3][0]) < 1.0e-5
			 && fabs(md->itsHoneycomb->itsCells[i].itsMatrix.m[3][1]) < 1.0e-5
			 && fabs(md->itsHoneycomb->itsCells[i].itsMatrix.m[3][2]) < 1.0e-5)
			{
				return i;
			}
	return 0xFFFFFFFF;
}

static unsigned int SharedPoints(
	ModelData		*md,
	const MapTile	*aTile,
	ObjectSlot		aSlot,				//	a row shown at the centers of the walls, or at the corners
	Vector			*somePoints,		//	output
	unsigned int	aMaxNumPoints)
{
	//	Where the row's objects show on the observer's tile when the row leaves some tiles empty (see FillVaries()).
	//	The observer's own tile is never empty, but an object on a wall or at a corner belongs to just one of
	//	the tiles that meet there, and the views draw it only if that tile shows the row (see CollectDeSitterObjects()).
	//	So this goes through the tiles that may touch the observer's, and takes those of their objects that lie on it.
	const double	theReach	= 2.0 * DirichletDomainOutradius(md->itsDirichletDomain) + 1.0e-6;
	const bool		theFaceFlag	= (SlotDrawLocation(md, aSlot, true) == ObjectsAtFaceCenters);
	unsigned int	theNumAnchors,
					theNumPoints	= 0,
					i,
					j,
					k;
	Honeycell		*theCell;
	bool			thePlainFlag;
	Vector			thePoint;

	if (md->itsHoneycomb == NULL)
		return 0;
	if (theFaceFlag)
		theNumAnchors = (md->itsNumFaceCenters < MAX_FACE_CENTERS ? md->itsNumFaceCenters : MAX_FACE_CENTERS);
	else
		theNumAnchors = (md->itsNumVertexClasses < MAX_VERTEX_CLASSES ? md->itsNumVertexClasses : MAX_VERTEX_CLASSES);

	for (i = 0; i < md->itsHoneycomb->itsNumCells; i++)
	{
		theCell = &md->itsHoneycomb->itsCells[i];
		if (DistanceFromCenter(aTile->itsSpaceType, theCell->itsMatrix.m[3]) > theReach)
			break;	//	the tiles come near to far
		if (TileFillRowEmpty(theCell->itsFillWord, aSlot))
			continue;
		thePlainFlag = (theCell->itsMatrix.itsParity == aTile->itsPlacement.itsParity);

		for (k = 0; k < theNumAnchors; k++)
		{
			//	Is the object this tile's to draw?
			if (theFaceFlag)
			{
				if ( ! (md->itsFaceCenterKinds[k] == FaceCenterPrimary
					 || (md->itsFaceCenterKinds[k] == FaceCenterSelfPaired && thePlainFlag)) )
					continue;
			}
			else
			if (md->itsVertexOwnership != NULL && (md->itsVertexOwnership[i] & ((uint64_t)1 << k)) == 0)
				continue;

			VectorTimesMatrix((theFaceFlag ? &md->itsFaceCenters[k] : &md->itsVertexRepresentatives[k]), &theCell->itsMatrix, &thePoint);
			for (j = 0; j < aTile->itsNumWalls; j++)
				if (PlainProduct(aTile->itsWalls[j].v, thePoint.v) > 1.0e-6)
					break;
			if (j == aTile->itsNumWalls && theNumPoints < aMaxNumPoints)
				somePoints[theNumPoints++] = thePoint;
		}
	}
	return theNumPoints;
}

static unsigned int RowPoints(
	ModelData		*md,
	ObjectSlot		aSlot,
	const Vector	**somePoints,	//	output:  the row's points in the observer's tile, but see aPoolFlag
	unsigned int	*aFirst,		//	output:  the number of the row's first point
	bool			*aPoolFlag)		//	output:  the points come out of a pool, in the tile's own order (see ScatterPoolIndex())
{
	//	How many objects the row has in the observer's tile, and where, as the views draw them
	//	(see PlanDeSitterRow() in CurvedSpacesDirichlet.c).  Objects at vertices are left to the caller, and
	//	so are those on the walls when some tiles are empty (see SharedPoints()).
	ObjectSlot		theGroup;
	unsigned int	theCount,
					theCell;

	*somePoints	= NULL;
	*aFirst		= 0;
	*aPoolFlag	= false;

	switch (SlotDrawLocation(md, aSlot, true))
	{
		case ObjectsAtFaceCenters:
			*somePoints = md->itsFaceCenters;
			return (md->itsNumFaceCenters < MAX_FACE_CENTERS ? md->itsNumFaceCenters : MAX_FACE_CENTERS);

		case ObjectsAtVertices:
			return 0;

		case ObjectsScattered:
			theGroup	= PointsSlot(md, aSlot);
			*aFirst		= SeveralCapFirst(md, aSlot);
			*aPoolFlag	= md->itsObjects[theGroup].itsDifferentPerTile;
			*somePoints	= (*aPoolFlag ? md->itsScatterPool[theGroup] : md->itsScatterPoints[theGroup]);
			theCount	= SeveralCap(md, aSlot);
			//	The number may vary from tile to tile.
			if (TileFillActive(md))
			{
				theCell = HomeCell(md);
				if (theCell != 0xFFFFFFFF
				 && theCount > CellSeveralCount(md->itsHoneycomb, theCell, (unsigned int) (aSlot - ObjectSlotSeveral)))
				{
					theCount = CellSeveralCount(md->itsHoneycomb, theCell, (unsigned int) (aSlot - ObjectSlotSeveral));
				}
			}
			if (*aPoolFlag)
				return (md->itsScatterPoolSize[theGroup] == SCATTER_POOL_SIZE ? theCount : 0);
			if (*aFirst >= md->itsNumScatterPoints[theGroup])
				return 0;
			return (theCount < md->itsNumScatterPoints[theGroup] - *aFirst ? theCount : md->itsNumScatterPoints[theGroup] - *aFirst);

		default:	//	ObjectsAtCellCenters
			return 1;
	}
}

static void DrawObjects(
	ModelData			*md,
	MapPen				*aPen,
	const MapPalette	*aPalette,
	double				aUnit)
{
	//	The objects of the observer's tile whose centers lie near the cut, as small dots:  first those
	//	farther from it, small and dim, then the nearer ones, over them.  The synthetic deep field
	//	shows in place of the objects.
	const MapInfo		*theInfo	= &gMapInfo[aPen->itsMap];
	const double		theSlab		= SLAB_SHARE * aPen->itsTile->itsReach;
	static const Vector	theCenter	= {{0.0, 0.0, 0.0, 1.0}};
	Matrix				theIdentity;
	uint64_t			theTileHash;
	double				theObserver[3],
						thePoint[3],
						theShownPoint[3],
						theDistance;
	const Vector		*thePoints,
						*theVector;
	Vector				*theVertices		= NULL,
						*theSharedPoints	= NULL;
	unsigned int		theNumVertices	= 0,
						theFirst,
						theCount,
						theNearness,
						s,
						i,
						j;
	ObjectLocation		theLocation;
	bool				thePoolFlag;

	if (SyntheticFieldActive(md))
		return;

	RefreshTileFill(md);	//	the maps may be drawn before the view's next frame
	MatrixIdentity(&theIdentity);
	theTileHash = TileHash(&theIdentity);
	ShownPoint(aPen->itsTile, aPen->itsTile->itsPoint, theObserver);

	if (md->itsNumVertexClasses > 0)	//	otherwise the views draw no objects at vertices
	{
		theVertices = (Vector *) GET_MEMORY(MAX_MAP_CORNERS * sizeof(Vector));
		if (theVertices == NULL)
			return;
		theNumVertices = GetDirichletDomainVertices(md->itsDirichletDomain, MAX_MAP_CORNERS, theVertices);
	}

	for (theNearness = 0; theNearness < 2; theNearness++)
	{
		StartShape(aPen, MapShapeDots, FaintColor(aPalette->itsObjects, theNearness == 0 ? 0.55 : 1.0),
					(theNearness == 0 ? 2.6 : 3.8) * aUnit);
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		{
			if ( ! ObjectIsShown(md, (ObjectSlot) s) || (IsSeveralSlot((ObjectSlot) s) && s >= ObjectSlotSeveral + SeveralKindsPresent(md)) )
				continue;
			theCount = RowPoints(md, (ObjectSlot) s, &thePoints, &theFirst, &thePoolFlag);
			theLocation = SlotDrawLocation(md, (ObjectSlot) s, true);
			if ((theLocation == ObjectsAtFaceCenters || theLocation == ObjectsAtVertices) && FillVaries(md, (ObjectSlot) s))
			{
				if (theSharedPoints == NULL)
					theSharedPoints = (Vector *) GET_MEMORY(MAX_MAP_CORNERS * sizeof(Vector));
				if (theSharedPoints == NULL)
					continue;
				thePoints	= theSharedPoints;
				theCount	= SharedPoints(md, aPen->itsTile, (ObjectSlot) s, theSharedPoints, MAX_MAP_CORNERS);
			}
			else
			if (theLocation == ObjectsAtVertices)
			{
				thePoints	= theVertices;
				theCount	= theNumVertices;
			}
			for (i = 0; i < theCount; i++)
			{
				theVector = (thePoints == NULL ? &theCenter :
							&thePoints[thePoolFlag ? ScatterPoolIndex(theTileHash, theFirst + i) : theFirst + i]);
				if (theVector->v[3] <= 1.0 / SPHERICAL_FAR)
					continue;	//	on the rim of a lens
				for (j = 0; j < 3; j++)
					thePoint[j] = theVector->v[j] / theVector->v[3];
				ShownPoint(aPen->itsTile, thePoint, theShownPoint);
				theDistance = fabs(theShownPoint[theInfo->itsThrough] - theObserver[theInfo->itsThrough]);
				if (theNearness == 0 ? (theDistance > 0.5*theSlab && theDistance <= theSlab) : theDistance <= 0.5*theSlab)
					AddShownPoint(aPen, theShownPoint[theInfo->itsAcross], theShownPoint[theInfo->itsUp]);
			}
		}
		EndShape(aPen);
	}

	FREE_MEMORY_SAFELY(theSharedPoints);
	FREE_MEMORY_SAFELY(theVertices);
}

static void ShownDirection(
	const MapTile	*aTile,
	const double	aVector[4],			//	a unit tangent vector at the observer
	double			aDirection[3])		//	output:  which way it points among what the maps show, of length 1
{
	//	The point (x, y, z, w) shows at (x, y, z)/w, or in a spherical space at (x, y, z)/(1 + w).
	//	This is the rate at which it moves as you go along the vector.
	const double	*p			= aTile->itsPlacement.m[3];
	double			w			= p[3] + (aTile->itsSpaceType == SpaceSpherical ? 1.0 : 0.0),
					theLength;
	unsigned int	j;

	for (j = 0; j < 3; j++)
		aDirection[j] = aVector[j] - (p[j] / w) * aVector[3];
	theLength = sqrt(aDirection[0]*aDirection[0] + aDirection[1]*aDirection[1] + aDirection[2]*aDirection[2]);
	for (j = 0; j < 3; j++)
		aDirection[j] /= theLength;
}

static void DrawObserver(
	MapPen				*aPen,
	const MapPalette	*aPalette,
	double				aUnit)
{
	//	You:  a round dot, with an arrow the way you look.  The arrow is as long as it would be drawn on a
	//	model of the tile seen from the map's side, so it gets shorter as you look into the page or out of it;
	//	then the dot has a point in it when you look out of the page, toward the reader (the tip of the arrow),
	//	and a cross when you look into it (its feathers).
	const MapInfo	*theInfo	= &gMapInfo[aPen->itsMap];
	double			theDirection[3],
					theObserver[3],
					x,
					y,
					theLength,
					theThrough,
					ax,
					ay;
	unsigned int	i;

	ShownPoint(aPen->itsTile, aPen->itsTile->itsPoint, theObserver);
	ShownDirection(aPen->itsTile, aPen->itsTile->itsPlacement.m[2], theDirection);
	x			= aPen->itsCenter[0] + aPen->itsScale * theObserver[theInfo->itsAcross];
	y			= aPen->itsCenter[1] - aPen->itsScale * theObserver[theInfo->itsUp];
	theLength	= hypot(theDirection[theInfo->itsAcross], theDirection[theInfo->itsUp]);
	theThrough	= theInfo->itsTowardReader * theDirection[theInfo->itsThrough];

	if (theLength > 0.15)
	{
		ax = theDirection[theInfo->itsAcross] / theLength;
		ay = - theDirection[theInfo->itsUp]   / theLength;
		theLength *= 58.0 * aUnit;	//	from the middle of the dot to the arrow's tip
		StartShape(aPen, MapShapeLine, aPalette->itsArrow, 3.5 * aUnit);
		AddWindowPoint(aPen, x, y);
		AddWindowPoint(aPen, x + fmax(0.0, theLength - 12.0*aUnit) * ax, y + fmax(0.0, theLength - 12.0*aUnit) * ay);
		EndShape(aPen);
		StartShape(aPen, MapShapeArea, aPalette->itsArrow, 0.0);
		AddWindowPoint(aPen, x + theLength*ax, y + theLength*ay);
		AddWindowPoint(aPen, x + (theLength - 15.0*aUnit)*ax - 7.0*aUnit*ay, y + (theLength - 15.0*aUnit)*ay + 7.0*aUnit*ax);
		AddWindowPoint(aPen, x + (theLength - 15.0*aUnit)*ax + 7.0*aUnit*ay, y + (theLength - 15.0*aUnit)*ay - 7.0*aUnit*ax);
		EndShape(aPen);
	}

	StartShape(aPen, MapShapeDots, aPalette->itsYouEdge, 8.5 * aUnit);
	AddWindowPoint(aPen, x, y);
	EndShape(aPen);
	StartShape(aPen, MapShapeDots, aPalette->itsYou, 7.0 * aUnit);
	AddWindowPoint(aPen, x, y);
	EndShape(aPen);
	if (theThrough > 0.5)
	{
		StartShape(aPen, MapShapeDots, aPalette->itsYouEdge, 2.5 * aUnit);
		AddWindowPoint(aPen, x, y);
		EndShape(aPen);
	}
	else if (theThrough < -0.5)
	{
		for (i = 0; i < 2; i++)
		{
			StartShape(aPen, MapShapeLine, aPalette->itsYouEdge, 2.0 * aUnit);
			AddWindowPoint(aPen, x - 4.0*aUnit, y + (i == 0 ? -4.0 : +4.0)*aUnit);
			AddWindowPoint(aPen, x + 4.0*aUnit, y + (i == 0 ? +4.0 : -4.0)*aUnit);
			EndShape(aPen);
		}
	}
}

static void DrawOtherCuts(
	MapPen				*aPen,
	const MapPalette	*aPalette,
	double				aLineReach,		//	from the tile's center, in units of the tile's own reach
	double				aUnit)
{
	//	Where the other two maps cut the tile:  one line across this map and one up it, crossing at you,
	//	each in its own map's color.
	const MapInfo	*theInfo	= &gMapInfo[aPen->itsMap];
	const double	q			= aLineReach * aPen->itsTile->itsReach,
					theThrough	= aPen->itsTile->itsPoint[theInfo->itsThrough];
	double			theOther,
					theFar,
					theStart[2],
					theStop[2];
	unsigned int	i,
					theKept;	//	the coordinate that the other map's cut keeps:  0 = across this map, 1 = up it

	for (i = 0; i < NUM_MAPS; i++)
	{
		if (i == (unsigned int) aPen->itsMap)
			continue;
		theKept = (gMapInfo[i].itsThrough == theInfo->itsAcross ? 0 : 1);
		theOther = aPen->itsTile->itsPoint[gMapInfo[i].itsThrough];

		//	In a spherical space the map shows the point with the coordinates (theOther, s, theThrough) at
		//	q = s / (1 + √(1 + theOther² + theThrough² + s²)) along the line, so s² (1 - q²) - 2 s q = q² (theOther² + theThrough²).
		//	The half of the sphere around the tile's center ends at q = 1.
		theFar = q;
		if (aPen->itsTile->itsSpaceType == SpaceSpherical)
			theFar = (q < 0.9999 ?
						q * (1.0 + sqrt(1.0 + (1.0 - q*q)*(theOther*theOther + theThrough*theThrough))) / (1.0 - q*q) :
						SPHERICAL_FAR);

		theStart[theKept]		= theStop[theKept] = theOther;
		theStart[1 - theKept]	= -theFar;
		theStop[1 - theKept]	= +theFar;
		StartShape(aPen, MapShapeLine, FaintColor(aPalette->itsPlanes[i], 0.80), 1.5 * aUnit);
		AddStraightLine(aPen, theStart, theStop, theThrough, true);
		EndShape(aPen);
	}
}

void DrawMaps(
	ModelData			*md,
	double				aViewWidth,		//	the main view's size, in any units
	double				aViewHeight,
	const MapsLayout	*aLayout,
	MapsPicture			*aPicture)
{
	const MapPalette	*thePalette	= (md->itsLightBackgroundFlag ? &gLightPalette : &gDarkPalette);
	MapTile				theTile;
	MapCut				theCut,
						theMiddle,
						theView;
	Matrix				theViewMatrix;
	double				theHalfWidth,	//	of what the view shows, at the distance 1 ahead
						theHalfHeight,
						theSize,
						theHalfspaces[4][4],
						theUnit,
						theThrough;
	const MapRect		*theRect;
	const MapInfo		*theInfo;
	MapPen				thePen;
	unsigned int		m,
						i,
						j;

	aPicture->itsNumShapes	= 0;
	aPicture->itsNumPoints	= 0;
	aPicture->itsPageColor	= thePalette->itsPage;
	aPicture->itsState		= ReadMapTile(md, &theTile);
	if (aPicture->itsState != MapsDrawn)
		return;

	//	What the view takes in:  the points with |x| ≤ z theHalfWidth and |y| ≤ z theHalfHeight
	//	in the observer's own coordinates, four half-spaces with the observer on their borders.
	MatrixGeometricInverse(&theTile.itsPlacement, &theViewMatrix);
	theHalfWidth	= 0.0;
	theHalfHeight	= 0.0;
	if (aViewWidth > 0.0 && aViewHeight > 0.0)
	{
		theSize			= CharacteristicViewSize(aViewWidth, aViewHeight) * FieldOfViewZoomFactor(md->itsFieldOfView);
		theHalfWidth	= 0.5 * aViewWidth  / theSize;
		theHalfHeight	= 0.5 * aViewHeight / theSize;
	}
	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			theHalfspaces[i][j] = (i & 1 ? -1.0 : +1.0) * theViewMatrix.m[j][i < 2 ? 0 : 1]
								- (i < 2 ? theHalfWidth : theHalfHeight) * theViewMatrix.m[j][2];

	memset(&thePen, 0, sizeof(thePen));
	thePen.itsTile		= &theTile;
	thePen.itsPicture	= aPicture;

	for (m = 0; m < NUM_MAPS; m++)
	{
		theRect				= &aLayout->itsMaps[m];
		theInfo				= &gMapInfo[m];
		thePen.itsMap		= (MapKind) m;
		thePen.itsCenter[0]	= theRect->itsLeft + 0.5 * theRect->itsWidth;
		thePen.itsCenter[1]	= theRect->itsTop  + 0.5 * theRect->itsHeight;
		thePen.itsScale		= aLayout->itsTileReach / theTile.itsReach;
		theUnit				= theRect->itsWidth / 300.0;
		theThrough			= theTile.itsPoint[theInfo->itsThrough];

		//	the map's square
		StartShape(&thePen, MapShapeArea, thePalette->itsGround, 0.0);
		AddWindowPoint(&thePen, theRect->itsLeft,						theRect->itsTop							);
		AddWindowPoint(&thePen, theRect->itsLeft + theRect->itsWidth,	theRect->itsTop							);
		AddWindowPoint(&thePen, theRect->itsLeft + theRect->itsWidth,	theRect->itsTop + theRect->itsHeight	);
		AddWindowPoint(&thePen, theRect->itsLeft,						theRect->itsTop + theRect->itsHeight	);
		EndShape(&thePen);

		//	the cut through you, and the part of it in your view
		CutTile(&theTile, (MapKind) m, theThrough, &theCut);
		DrawCutArea(&thePen, &theCut, theThrough, thePalette->itsCut);
		theView = theCut;
		for (i = 0; i < 4; i++)
			CutWithHalfspace(&theView, theHalfspaces[i], theInfo, theThrough, -1);
		DrawCutArea(&thePen, &theView, theThrough, thePalette->itsView);

		//	the outline of the cut through the tile's middle, which stays put as you move,
		//	and the tile's center
		CutTile(&theTile, (MapKind) m, 0.0, &theMiddle);
		for (i = 0; i < theMiddle.itsNumCorners; i++)
			if (SideShows(&theMiddle, i))
			{
				StartShape(&thePen, MapShapeLine, thePalette->itsMiddle, 1.0 * theUnit);
				AddStraightLine(&thePen, theMiddle.itsCorners[i], theMiddle.itsCorners[(i + 1) % theMiddle.itsNumCorners], 0.0, true);
				EndShape(&thePen);
			}
		for (i = 0; i < 2; i++)
		{
			StartShape(&thePen, MapShapeLine, thePalette->itsMiddle, 1.5 * theUnit);
			AddWindowPoint(&thePen, thePen.itsCenter[0] - (i == 0 ? 6.0 : 0.0)*theUnit, thePen.itsCenter[1] - (i == 0 ? 0.0 : 6.0)*theUnit);
			AddWindowPoint(&thePen, thePen.itsCenter[0] + (i == 0 ? 6.0 : 0.0)*theUnit, thePen.itsCenter[1] + (i == 0 ? 0.0 : 6.0)*theUnit);
			EndShape(&thePen);
		}

		DrawOtherCuts(&thePen, thePalette, aLayout->itsLineReach / aLayout->itsTileReach, theUnit);

		//	the walls
		for (i = 0; i < theCut.itsNumCorners; i++)
			if (SideShows(&theCut, i))
			{
				StartShape(&thePen, MapShapeLine, WallColor(thePalette, theTile.itsHues[theCut.itsSides[i]]), 4.0 * theUnit);
				AddStraightLine(&thePen, theCut.itsCorners[i], theCut.itsCorners[(i + 1) % theCut.itsNumCorners], theThrough, true);
				EndShape(&thePen);
			}

		DrawObjects(md, &thePen, thePalette, theUnit);
		DrawObserver(&thePen, thePalette, theUnit);

		//	the names of the tile's sides, and the map's title
		AddText(&thePen, false, theInfo->itsLeftText,		MapTextLeft,		theRect->itsLeft + NAME_MARGIN,						theRect->itsTop + 0.5*theRect->itsHeight - 0.8*aLayout->itsLabelSize,	aLayout->itsLabelSize, thePalette->itsText);
		AddText(&thePen, false, theInfo->itsRightText,		MapTextRight,		theRect->itsLeft + theRect->itsWidth - NAME_MARGIN,	theRect->itsTop + 0.5*theRect->itsHeight - 0.8*aLayout->itsLabelSize,	aLayout->itsLabelSize, thePalette->itsText);
		AddText(&thePen, false, theInfo->itsBottomText,	MapTextCentered,	theRect->itsLeft + 0.5*theRect->itsWidth,	theRect->itsTop + theRect->itsHeight - 0.7*aLayout->itsLabelSize,		aLayout->itsLabelSize, thePalette->itsText);
		AddText(&thePen, false, theInfo->itsTopText,		MapTextCentered,	theRect->itsLeft + 0.5*theRect->itsWidth,	theRect->itsTop + 0.7*aLayout->itsLabelSize,							aLayout->itsLabelSize, thePalette->itsText);
		AddText(&thePen, true, theInfo->itsTitle,			MapTextLeft,		aLayout->itsTitles[m].itsLeft,				aLayout->itsTitles[m].itsTop + 0.5*aLayout->itsTitles[m].itsHeight,	aLayout->itsTitleSize, thePalette->itsPlanes[m]);
	}
}

bool SameMaps(
	const MapsPicture	*aPicture,
	const MapsPicture	*anotherPicture)
{
	return (aPicture->itsState		== anotherPicture->itsState
		 && aPicture->itsNumShapes	== anotherPicture->itsNumShapes
		 && aPicture->itsNumPoints	== anotherPicture->itsNumPoints
		 && memcmp(&aPicture->itsPageColor,	&anotherPicture->itsPageColor,	sizeof(MapColor)) == 0
		 && memcmp(aPicture->itsShapes,		anotherPicture->itsShapes,		aPicture->itsNumShapes * sizeof(MapShape)) == 0
		 && memcmp(aPicture->itsPoints,		anotherPicture->itsPoints,		aPicture->itsNumPoints * sizeof(aPicture->itsPoints[0])) == 0);
}


#pragma mark -
#pragma mark Finding your way

bool MapsAllowMoves(
	ModelData	*md)
{
	return (md->itsDirichletDomain != NULL && ! md->itsTelescopeFlag);
}

static bool PointToVector(
	const MapTile	*aTile,
	const double	aPoint[3],		//	P
	double			aVector[4])		//	(x, y, z, w), normalized relative to the space's geometry
{
	double			theSquare	= aPoint[0]*aPoint[0] + aPoint[1]*aPoint[1] + aPoint[2]*aPoint[2],
					w2			= 1.0 + aTile->itsCurvature * theSquare;	//	1/w²
	unsigned int	j;

	if ( ! (w2 > 1.0e-12) )
		return false;	//	at or beyond the end of a hyperbolic space
	aVector[3] = 1.0 / sqrt(w2);
	for (j = 0; j < 3; j++)
		aVector[j] = aPoint[j] * aVector[3];
	return true;
}

static void StopFlight(
	ModelData	*md)
{
	//	As GestureTap() stops it, so that Stop or Go goes on with it, from the new place.
	if (md->itsUserSpeed != 0.0)
	{
		md->itsPrePauseUserSpeed	= md->itsUserSpeed;
		md->itsUserSpeed			= 0.0;
	}
}

static void CarryPlacement(
	Matrix			*aPlacement,
	const double	q[4],
	double			k)
{
	//	Straight to the point q, without turning:  the observer's right, up and forward vectors are carried
	//	along the straight line from the old place p to the new one (parallel transport),
	//		v  ->  v - k <q,v> / (1 + k <p,q>) (p + q).
	double			p[4],
					theFactor;
	unsigned int	i,
					j;

	memcpy(p, aPlacement->m[3], sizeof(p));
	for (i = 0; i < 3; i++)
	{
		theFactor = k * MetricProduct(k, q, aPlacement->m[i]) / (1.0 + k * MetricProduct(k, p, q));
		for (j = 0; j < 4; j++)
			aPlacement->m[i][j] -= theFactor * (p[j] + q[j]);
	}
	memcpy(aPlacement->m[3], q, sizeof(p));
}

static bool MoveObserver(
	ModelData		*md,
	const MapTile	*aTile,
	const double	aPoint[3])	//	P
{
	static const double	theCenter[4]	= {0.0, 0.0, 0.0, 1.0};
	const double		k				= aTile->itsCurvature;
	double				q[4];
	Matrix				thePlacement;

	if ( ! PointToVector(aTile, aPoint, q) )
		return false;

	//	Between two opposite points of a 3-sphere, which only a lens can hold both of, on its rim,
	//	there's no one straight line, so there the way leads through the tile's center.
	thePlacement = aTile->itsPlacement;
	if (1.0 + k * MetricProduct(k, thePlacement.m[3], q) < 0.01)
		CarryPlacement(&thePlacement, theCenter, k);
	CarryPlacement(&thePlacement, q, k);
	FastGramSchmidt(&thePlacement, md->itsSpaceType);

	StopFlight(md);
	md->itsUserBodyPlacement = thePlacement;
	md->itsChangeCount++;
	return true;
}

static double WayUp(
	const MapTile	*aTile,
	const Matrix	*aPlacement,
	double			aWayUp[2])	//	output:  its parts along the observer's right and up vectors, scaled to length 1
{
	//	Where the way up lies in the observer's view:  the direction in which a point (x, y, z) of P goes to
	//	(x, y + s, z), which is (0, 1, 0, 0) made perpendicular to the observer's point.  Returns the sine of
	//	the angle between it and the direction of view, 0 when the observer looks straight up or down.
	const double	k	= aTile->itsCurvature;
	double			theVector[4]	= {0.0, 1.0, 0.0, 0.0},
					theFactor,
					theFullLength,
					theLength;
	unsigned int	j;

	theFactor = k * MetricProduct(k, theVector, aPlacement->m[3]);
	for (j = 0; j < 4; j++)
		theVector[j] -= theFactor * aPlacement->m[3][j];
	theFullLength = sqrt(MetricProduct(k, theVector, theVector));

	aWayUp[0]	= MetricProduct(k, theVector, aPlacement->m[0]);
	aWayUp[1]	= MetricProduct(k, theVector, aPlacement->m[1]);
	theLength	= hypot(aWayUp[0], aWayUp[1]);
	if ( ! (theLength > 1.0e-9 && theFullLength > 1.0e-9) )
		return 0.0;
	aWayUp[0] /= theLength;
	aWayUp[1] /= theLength;
	return theLength / theFullLength;
}

static void RollPlacement(
	Matrix			*aPlacement,
	const double	anOldWayUp[2],	//	where the way up lies in the view (see WayUp())
	const double	aNewWayUp[2])	//		and where it's to lie, by a roll about the direction of view
{
	//	The new up vector is cosine u + sine r, and the new right vector cosine r - sine u.
	const double	theCosine	= anOldWayUp[1]*aNewWayUp[1] + anOldWayUp[0]*aNewWayUp[0],
					theSine		= anOldWayUp[0]*aNewWayUp[1] - anOldWayUp[1]*aNewWayUp[0];
	double			r,
					u;
	unsigned int	j;

	for (j = 0; j < 4; j++)
	{
		r = aPlacement->m[0][j];
		u = aPlacement->m[1][j];
		aPlacement->m[0][j] = theCosine*r - theSine  *u;
		aPlacement->m[1][j] = theSine  *r + theCosine*u;
	}
}

static bool TurnObserver(
	ModelData		*md,
	const MapTile	*aTile,
	const double	aPoint[3])	//	P
{
	//	Turn to look at the point, by the smallest turn that does it, in the plane of the old direction f
	//	and the new one t:
	//		v  ->  v - <v, f + t> / (1 + <f,t>) (f + t) + 2 <v,f> t.
	//	If that rolls the view, roll it back, so that a level view stays level;  but not when it looks
	//	within 20 degrees of straight up or down, before or after, where the view would spin.
	static const double	theSteepSine	= 0.342;	//	of 20 degrees
	const double		k				= aTile->itsCurvature;
	double				q[4],
						t[4],
						f[4],
						theOldWayUp[2],
						theNewWayUp[2],
						theOldSine,
						theLength,
						theCosine,
						a,
						b;
	Matrix				thePlacement;
	unsigned int		i,
						j;

	if ( ! PointToVector(aTile, aPoint, q) )
		return false;

	//	The direction from the observer's point p to q.
	thePlacement = aTile->itsPlacement;
	a = (k == 0.0 ? 1.0 : k * MetricProduct(k, thePlacement.m[3], q));
	for (j = 0; j < 4; j++)
		t[j] = q[j] - a * thePlacement.m[3][j];
	theLength = MetricProduct(k, t, t);
	if ( ! (theLength > 1.0e-12) )
		return false;	//	you can't look at your own place
	theLength = sqrt(theLength);
	for (j = 0; j < 4; j++)
		t[j] /= theLength;

	theOldSine = WayUp(aTile, &thePlacement, theOldWayUp);

	//	Straight behind, any half turn would do:  about the up vector.
	if (1.0 + MetricProduct(k, thePlacement.m[2], t) < 1.0e-6)
		for (j = 0; j < 4; j++)
		{
			thePlacement.m[0][j] = - thePlacement.m[0][j];
			thePlacement.m[2][j] = - thePlacement.m[2][j];
		}
	memcpy(f, thePlacement.m[2], sizeof(f));
	theCosine = MetricProduct(k, f, t);
	for (i = 0; i < 3; i++)
	{
		b = MetricProduct(k, thePlacement.m[i], f);
		a = (b + MetricProduct(k, thePlacement.m[i], t)) / (1.0 + theCosine);
		for (j = 0; j < 4; j++)
			thePlacement.m[i][j] += 2.0*b*t[j] - a*(f[j] + t[j]);
	}

	if (theOldSine > theSteepSine
	 && WayUp(aTile, &thePlacement, theNewWayUp) > theSteepSine)
	{
		RollPlacement(&thePlacement, theNewWayUp, theOldWayUp);
	}
	FastGramSchmidt(&thePlacement, md->itsSpaceType);

	md->itsUserBodyPlacement = thePlacement;
	md->itsChangeCount++;
	return true;
}

static void NearestPointOfCut(
	const MapTile	*aTile,
	MapKind			aMap,
	const MapCut	*aCut,
	double			anAcross,	//	where on the map
	double			anUp,
	double			aPoint[3])	//	P, input (as from PointShownAt()) and output
{
	//	A point inside the cut stays as it is.  One outside, or on the border, goes to the point of
	//	the border that's nearest on the map, and a hair from there toward the middle of the cut
	//	(see BORDER_SHARE).  A spherical space's map is a disk, and what lies beyond the disk has no P,
	//	so the distances are from the place on the map.
	const MapInfo	*theInfo		= &gMapInfo[aMap];
	const double	theThrough		= aPoint[theInfo->itsThrough];
	double			thePlace[2]		= {aPoint[theInfo->itsAcross], aPoint[theInfo->itsUp]},
					theMiddle[2]	= {0.0, 0.0},
					theOuter[4],
					theEnds[2][3],
					dx,
					dy,
					theLength2,
					theSquare,
					theBestSquare	= INFINITY,
					theBest[2]		= {0.0, 0.0},
					s;
	MapLine			theLine;
	bool			theInsideFlag	= true;
	unsigned int	i,
					j,
					n;

	for (i = 0; i < aCut->itsNumCorners; i++)
		for (j = 0; j < 2; j++)
			theMiddle[j] += aCut->itsCorners[i][j] / aCut->itsNumCorners;

	//	Would the point still lie in the tile, moved out from the middle by the hair?  That's a question to the
	//	walls and not to the cut's sides:  a wall that only touches the cut, at a corner, has a side of no length there.
	theOuter[theInfo->itsAcross]	= theMiddle[0] + (thePlace[0] - theMiddle[0]) / BORDER_SHARE;
	theOuter[theInfo->itsUp]		= theMiddle[1] + (thePlace[1] - theMiddle[1]) / BORDER_SHARE;
	theOuter[theInfo->itsThrough]	= theThrough;
	theOuter[3]						= 1.0;
	for (i = 0; i < aTile->itsNumWalls; i++)
		if (PlainProduct(aTile->itsWalls[i].v, theOuter) > 0.0)
			theInsideFlag = false;
	if (theInsideFlag)
		return;

	for (i = 0; i < aCut->itsNumCorners; i++)
	{
		StartLine(aTile, aMap, aCut->itsCorners[i], aCut->itsCorners[(i + 1) % aCut->itsNumCorners], theThrough, &theLine);
		ShownPointOfLine(aTile, &theLine, 0, theEnds[0]);
		for (n = 0; n < theLine.itsNumPieces; n++)
		{
			ShownPointOfLine(aTile, &theLine, n + 1, theEnds[1]);
			dx			= theEnds[1][theInfo->itsAcross] - theEnds[0][theInfo->itsAcross];
			dy			= theEnds[1][theInfo->itsUp    ] - theEnds[0][theInfo->itsUp    ];
			theLength2	= dx*dx + dy*dy;
			s			= (theLength2 > 0.0 ? ((anAcross - theEnds[0][theInfo->itsAcross])*dx + (anUp - theEnds[0][theInfo->itsUp])*dy) / theLength2 : 0.0);
			s			= Clamp(s, 0.0, 1.0);
			dx			= theEnds[0][theInfo->itsAcross] + s*dx;
			dy			= theEnds[0][theInfo->itsUp    ] + s*dy;
			theSquare	= (dx - anAcross)*(dx - anAcross) + (dy - anUp)*(dy - anUp);
			if (theSquare < theBestSquare)
			{
				theBestSquare	= theSquare;
				theBest[0]		= dx;
				theBest[1]		= dy;
			}
			memcpy(theEnds[0], theEnds[1], sizeof(theEnds[0]));
		}
	}

	PointShownAt(aTile, aMap, theBest[0], theBest[1], aPoint);
	aPoint[theInfo->itsAcross]	= theMiddle[0] + BORDER_SHARE * (aPoint[theInfo->itsAcross]	- theMiddle[0]);
	aPoint[theInfo->itsUp]		= theMiddle[1] + BORDER_SHARE * (aPoint[theInfo->itsUp]		- theMiddle[1]);
}

static bool MapPointToTile(
	const MapTile		*aTile,
	const MapsLayout	*aLayout,
	MapKind				aMap,
	double				aLeft,		//	in the window
	double				aTop,
	double				aPoint[3])	//	output:  P, of the cut's nearest point if it lies outside
{
	const MapRect	*theRect;
	double			theScale,
					theAcross,
					theUp;
	MapCut			theCut;

	if ((unsigned int) aMap >= NUM_MAPS || ! isfinite(aLeft) || ! isfinite(aTop))
		return false;

	theRect		= &aLayout->itsMaps[aMap];
	theScale	= aLayout->itsTileReach / aTile->itsReach;
	theAcross	=  (aLeft - (theRect->itsLeft + 0.5*theRect->itsWidth )) / theScale;
	theUp		= -(aTop  - (theRect->itsTop  + 0.5*theRect->itsHeight)) / theScale;
	PointShownAt(aTile, aMap, theAcross, theUp, aPoint);
	CutTile(aTile, aMap, aTile->itsPoint[gMapInfo[aMap].itsThrough], &theCut);
	if (theCut.itsNumCorners == 0)
		return false;	//	you're on a corner of the tile
	NearestPointOfCut(aTile, aMap, &theCut, theAcross, theUp, aPoint);
	return true;
}

bool GoToMapPoint(
	ModelData			*md,
	const MapsLayout	*aLayout,
	MapKind				aMap,
	double				aLeft,
	double				aTop)
{
	MapTile	theTile;
	double	thePoint[3];

	return (MapsAllowMoves(md)
		 && ReadMapTile(md, &theTile) == MapsDrawn
		 && MapPointToTile(&theTile, aLayout, aMap, aLeft, aTop, thePoint)
		 && MoveObserver(md, &theTile, thePoint));
}

bool LookAtMapPoint(
	ModelData			*md,
	const MapsLayout	*aLayout,
	MapKind				aMap,
	double				aLeft,
	double				aTop)
{
	MapTile	theTile;
	double	thePoint[3];

	return (ReadMapTile(md, &theTile) == MapsDrawn
		 && MapPointToTile(&theTile, aLayout, aMap, aLeft, aTop, thePoint)
		 && TurnObserver(md, &theTile, thePoint));
}

bool MoveThroughMap(
	ModelData			*md,
	const MapsLayout	*aLayout,
	MapKind				aMap,
	double				aNumPoints)
{
	//	Straight through the page, as far as the walls let you:  the other two maps show
	//	you moving by as many points.
	MapTile			theTile;
	const MapInfo	*theInfo;
	double			thePoint[3],
					theShownPoint[3],
					theStep,
					r2,
					s,
					theRate,
					theRoom;
	unsigned int	i;

	if ( ! MapsAllowMoves(md)
	 || (unsigned int) aMap >= NUM_MAPS
	 || ! isfinite(aNumPoints)
	 || ReadMapTile(md, &theTile) != MapsDrawn)
	{
		return false;
	}
	theInfo	= &gMapInfo[aMap];
	memcpy(thePoint, theTile.itsPoint, sizeof(thePoint));
	theStep	= theInfo->itsTowardReader * aNumPoints * theTile.itsReach / aLayout->itsTileReach;
	if (theTile.itsSpaceType == SpaceSpherical)
	{
		//	From a step on the maps to one of P.  With t for P's coordinate through the page and r² for
		//	the sum of the other two's squares, the maps show s = t/(1 + sqrt(1 + r² + t²)), so that
		//	(1 - s²) t² - 2 s t - r² s² = 0.
		static const double	theLargest	= 0.99999;	//	as in PointShownAt()

		ShownPoint(&theTile, thePoint, theShownPoint);
		r2		= thePoint[theInfo->itsAcross]*thePoint[theInfo->itsAcross] + thePoint[theInfo->itsUp]*thePoint[theInfo->itsUp];
		s		= Clamp(theShownPoint[theInfo->itsThrough] + theStep, -theLargest, +theLargest);
		theStep	= s * (1.0 + sqrt(1.0 + (1.0 - s*s)*r2)) / (1.0 - s*s) - thePoint[theInfo->itsThrough];
	}

	theRoom = INFINITY;
	for (i = 0; i < theTile.itsNumWalls; i++)
	{
		theRate = theTile.itsWalls[i].v[theInfo->itsThrough] * (theStep < 0.0 ? -1.0 : +1.0);
		if (theRate > 0.0)
			theRoom = fmin(theRoom, fmax(0.0, - (theTile.itsWalls[i].v[0]*thePoint[0] + theTile.itsWalls[i].v[1]*thePoint[1]
											   + theTile.itsWalls[i].v[2]*thePoint[2] + theTile.itsWalls[i].v[3])) / theRate);
	}
	thePoint[theInfo->itsThrough] += (theStep < 0.0 ? -1.0 : +1.0) * fmin(fabs(theStep), BORDER_SHARE * theRoom);

	if (thePoint[theInfo->itsThrough] == theTile.itsPoint[theInfo->itsThrough])
		return false;
	return MoveObserver(md, &theTile, thePoint);
}

bool LevelObserver(
	ModelData	*md)
{
	//	Roll about the direction of view, until the way to the tile's top is as nearly up as it can be.
	static const double	theLevelWayUp[2]	= {0.0, 1.0};
	MapTile				theTile;
	double				theWayUp[2];

	if (ReadMapTile(md, &theTile) != MapsDrawn
	 || WayUp(&theTile, &theTile.itsPlacement, theWayUp) < 1.0e-6	//	you look straight up or down
	 || (theWayUp[1] > 0.0 && fabs(theWayUp[0]) < 1.0e-6))			//	already level
	{
		return false;
	}
	RollPlacement(&theTile.itsPlacement, theWayUp, theLevelWayUp);
	FastGramSchmidt(&theTile.itsPlacement, md->itsSpaceType);

	md->itsUserBodyPlacement = theTile.itsPlacement;
	md->itsChangeCount++;
	return true;
}

void RememberMapsPlace(
	ModelData	*md,
	MapsHistory	*aHistory)
{
	if (aHistory->itsSpaceGeneration != md->itsSpaceGeneration)	//	another space, or none so far
	{
		aHistory->itsNumPlaces			= 0;
		aHistory->itsSpaceGeneration	= md->itsSpaceGeneration;
	}
	if (aHistory->itsNumPlaces > 0
	 && PlacementsMatch(&aHistory->itsPlaces[aHistory->itsNumPlaces - 1], &md->itsUserBodyPlacement, 0, 3))
	{
		return;
	}
	if (aHistory->itsNumPlaces >= MAX_MAP_PLACES)
	{
		memmove(&aHistory->itsPlaces[0], &aHistory->itsPlaces[1], (MAX_MAP_PLACES - 1) * sizeof(Matrix));
		aHistory->itsNumPlaces = MAX_MAP_PLACES - 1;
	}
	aHistory->itsPlaces[aHistory->itsNumPlaces++] = md->itsUserBodyPlacement;
}

static unsigned int NumPlacesBack(
	ModelData			*md,
	const MapsHistory	*aHistory)
{
	//	Not counting the last ones if you're there now:  a click that led nowhere, say.  Each frame since
	//	then may have changed the last bits of your placement, so equal bits would be too much to ask.
	unsigned int	theNumPlaces;

	if ( ! MapsAllowMoves(md) || aHistory->itsSpaceGeneration != md->itsSpaceGeneration )
		return 0;
	theNumPlaces = aHistory->itsNumPlaces;
	while (theNumPlaces > 0
		&& PlacementsMatch(&aHistory->itsPlaces[theNumPlaces - 1], &md->itsUserBodyPlacement, 0, 3))
	{
		theNumPlaces--;
	}
	return theNumPlaces;
}

bool CanGoBack(
	ModelData			*md,
	const MapsHistory	*aHistory)
{
	return (NumPlacesBack(md, aHistory) > 0);
}

bool GoBackOnMaps(
	ModelData	*md,
	MapsHistory	*aHistory)
{
	unsigned int	theNumPlaces	= NumPlacesBack(md, aHistory);

	if (theNumPlaces == 0)
		return false;

	StopFlight(md);
	aHistory->itsNumPlaces		= theNumPlaces - 1;
	md->itsUserBodyPlacement	= aHistory->itsPlaces[theNumPlaces - 1];
	md->itsChangeCount++;
	return true;
}


#pragma mark -
#pragma mark The text

const char *MapsHowToText(
	ModelData	*md)
{
	//	In three lines or fewer, whatever the type's size.
	MapTile	theTile;

	if (ReadMapTile(md, &theTile) != MapsDrawn)
		return "";
	if ( ! MapsAllowMoves(md) )
		return "Option-drag on a map to look there.\nA telescope tiling can be seen from one place only, so you can't move.";
	return "Drag on a map to go there.\nOption-drag to look there.\nScroll to move through the cuts.";
}

void MapsPlaceText(
	ModelData	*md,
	char		*aBuffer,
	size_t		aBufferSize)
{
	MapTile	theTile;

	switch (ReadMapTile(md, &theTile))
	{
		case MapsNoTile:
			snprintf(aBuffer, aBufferSize, md->itsSpaceType == SpaceNone ? "There is no space to map." :
						"This space has no walls, so there is no tile to map.");
			return;

		case MapsTooManyWalls:
			snprintf(aBuffer, aBufferSize, "This space's tile has more than %d walls, too many to map.", MAX_MAP_WALLS);
			return;

		case MapsDrawn:
			break;
	}

	snprintf(aBuffer, aBufferSize, "You are %.2f from the tile's center. Its farthest point is %.2f from there.%s",
				DistanceFromCenter(theTile.itsSpaceType, theTile.itsPlacement.m[3]), DirichletDomainOutradius(md->itsDirichletDomain),
				(theTile.itsPlacement.itsParity == ImageNegative ? " You are mirror-reversed." : ""));
}

bool MapsWallText(
	ModelData	*md,
	char		*aBuffer,
	size_t		aBufferSize,
	MapColor	*aColor)
{
	//	The first wall that the line p + s f meets, f being the observer's forward vector:
	//	at the distance d with tanh d = s in a hyperbolic space, tan d = s in a spherical one
	//	(where a line that leaves the wall behind meets it farther round), and d = s in a flat one.
	MapTile			theTile;
	double			theNearness,
					theRate,
					theDistance,
					theNearest	= INFINITY;
	unsigned int	theWall		= 0,
					i;

	if (aBufferSize > 0)
		aBuffer[0] = 0;
	if (ReadMapTile(md, &theTile) != MapsDrawn)
		return false;

	for (i = 0; i < theTile.itsNumWalls; i++)
	{
		theNearness	= fmax(0.0, - PlainProduct(theTile.itsWalls[i].v, theTile.itsPlacement.m[3]));
		theRate		= PlainProduct(theTile.itsWalls[i].v, theTile.itsPlacement.m[2]);
		if (theTile.itsSpaceType == SpaceSpherical)
			theDistance = atan2(theNearness, theRate);
		else
		if (theRate <= 0.0)
			continue;
		else
		if (theTile.itsSpaceType == SpaceFlat)
			theDistance = theNearness / theRate;
		else
			theDistance = (theNearness < theRate ? atanh(theNearness / theRate) : INFINITY);
		if (theDistance < theNearest)
		{
			theNearest	= theDistance;
			theWall		= i;
		}
	}
	if ( ! (theNearest < INFINITY) )
		return false;

	if (aColor != NULL)
		*aColor = WallColor(md->itsLightBackgroundFlag ? &gLightPalette : &gDarkPalette, theTile.itsHues[theWall]);
	snprintf(aBuffer, aBufferSize, (theTile.itsMirrors[theWall] ?
				"Straight ahead, %.2f away: a mirror." :
				"Straight ahead, %.2f away: a wall. You come back in through the other wall of this color."), theNearest);
	return true;
}
