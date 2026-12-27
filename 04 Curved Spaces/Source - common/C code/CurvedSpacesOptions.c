//	CurvedSpacesOptions.c
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling (see "Read Me - Deep Tiling.txt").

#include "CurvedSpaces-Common.h"
#include "CurvedSpacesDotLight.h"	//	version 6.3.9:  the objects' sizes for DotFrameAndRadius()
#include <math.h>	//	added November 2026 (version 3)
#include <stdarg.h>	//	version 6.0.1:  AppendLegendLine()
#include <stdio.h>	//	version 6.0.1:  snprintf() and vsnprintf() for LegendText()
#include <string.h>	//	added November 2026 (version 5)


void SetCenterpiece(
	ModelData		*md,
	CenterpieceType	aCenterpieceChoice)
{
	//	Modified November 2026 (version 5):  show only the chosen kind of object
	//	(or none), as Weeks' View > Centerpiece menu always did.
	//	Version 6:  at the tile centers.
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		md->itsObjects[s].itsShown = false;
	if (IsObjectType(aCenterpieceChoice))
	{
		md->itsObjects[ObjectSlotCenter].itsKind	= aCenterpieceChoice;
		md->itsObjects[ObjectSlotCenter].itsShown	= true;
	}

	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;
}


//	Added November 2026 (version 5):  several kinds of objects at once;
//	version 6:  by placement (see ObjectSettings in CurvedSpaces-Common.h).

//	The kinds of object, in the order the program lists them.
static const CenterpieceType	gObjectTypes[]	=
								{
									CenterpieceEarth,
									CenterpieceGalaxy,
									CenterpieceEllipticalGalaxy,
									CenterpieceGalaxyCluster,
									CenterpieceQuasar,			//	version 6.0.1
									CenterpiecePointSource,		//	version 6.0.1
									CenterpieceIrregularGalaxy,	//	version 6.1
									CenterpieceStarHubble,		//	version 6.1
									CenterpieceStarWebb,		//	version 6.1
									CenterpieceGyroscope
								};

bool IsObjectType(
	CenterpieceType	aType)
{
	unsigned int	i;

	for (i = 0; i < BUFFER_LENGTH(gObjectTypes); i++)
		if (gObjectTypes[i] == aType)
			return true;

	return false;
}

ObjectLocation SlotLocation(
	ObjectSlot	aSlot)
{
	//	(Version 6.1:  every row of several per tile, up to MAX_SEVERAL_KINDS of them.)
	if (IsSeveralSlot(aSlot))
		return ObjectsScattered;
	switch (aSlot)
	{
		case ObjectSlotFace:	return ObjectsAtFaceCenters;
		case ObjectSlotVertex:	return ObjectsAtVertices;
		default:				return ObjectsAtCellCenters;
	}
}

bool KindDrawsPoints(
	CenterpieceType	aKind)
{
	//	Added November 2026 (version 6.0.1):  a point source is a round point of fixed size
	//	on the screen;  a quasar's nucleus is one too, drawn with its halo and host galaxy.
	//	(Version 6.1:  and a star, a point with diffraction spikes.)
	return (aKind == CenterpiecePointSource || aKind == CenterpieceQuasar || KindIsStar(aKind));
}

bool KindIsStar(
	CenterpieceType	aKind)
{
	//	Added December 2026 (version 6.1).
	return (aKind == CenterpieceStarHubble || aKind == CenterpieceStarWebb);
}

bool IsSeveralSlot(
	ObjectSlot	aSlot)
{
	//	Added November 2026 (version 6.0.1).
	return (aSlot >= ObjectSlotSeveral && aSlot < ObjectSlotSeveral + MAX_SEVERAL_KINDS);
}

unsigned int SeveralKindsPresent(
	ModelData	*md)
{
	//	Added November 2026 (version 6.0.1):  the rows of several per tile.
	if (md->itsNumSeveralKinds < 1)
		return 1;
	if (md->itsNumSeveralKinds > MAX_SEVERAL_KINDS)
		return MAX_SEVERAL_KINDS;
	return md->itsNumSeveralKinds;
}

unsigned int SeveralFirst(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Added November 2026 (version 6.0.1):  the first of the shared points (ObjectSlotSeveral's)
	//	that aSlot's objects take:  the rows before it take as many as their counts, whether
	//	they're shown or not, so that hiding a row moves no other row's objects.
	//	(Version 6.1:  only the rows that share the points;  a row with points of its own
	//	takes them from its own first point.)
	//	(Version 6.3:  as many as the view draws;  see SeveralCount().)
	unsigned int	s,
					theFirst;

	if ( ! SharesPoints(md, aSlot) )
		return 0;

	theFirst = 0;
	for (s = ObjectSlotSeveral; s < (unsigned int) aSlot && s < ObjectSlotSeveral + SeveralKindsPresent(md); s++)
		if (SharesPoints(md, (ObjectSlot) s))
			theFirst += SeveralCount(md, (ObjectSlot) s);

	return theFirst;
}

unsigned int SeveralTotal(
	ModelData	*md)
{
	//	Added November 2026 (version 6.0.1):  how many points the rows of several per tile share.
	//	(Version 6.3:  as many as the view draws;  see SeveralCount().)
	unsigned int	s,
					theTotal;

	theTotal = 0;
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + SeveralKindsPresent(md); s++)
		if (SharesPoints(md, (ObjectSlot) s))
			theTotal += SeveralCount(md, (ObjectSlot) s);

	return (theTotal < SeveralLimit(md) ? theTotal : SeveralLimit(md));
}

unsigned int SeveralRoom(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Added November 2026 (version 6.0.1):  the most objects aSlot may have,
	//	with the other rows as they are.  (Version 6.1:  a row with points of its own
	//	may have MAX_SCATTERED_OBJECTS.)  (Version 6.3:  the view's limit, SeveralLimit(),
	//	and the other rows as the view draws them.)
	unsigned int	theLimit,
					theOthers,
					theOwn;

	theLimit = SeveralLimit(md);
	if ( ! IsSeveralSlot(aSlot) || ! SharesPoints(md, aSlot) )
		return theLimit;
	theOthers = SeveralTotal(md);
	if ((unsigned int) aSlot < ObjectSlotSeveral + SeveralKindsPresent(md))
	{
		theOwn		= SeveralCount(md, aSlot);
		theOthers	-= (theOwn < theOthers ? theOwn : theOthers);
	}

	return (theOthers < theLimit ? theLimit - theOthers : 1);
}

bool SharesPoints(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Added December 2026 (version 6.1):  does aSlot, a row of several per tile, take its
	//	objects' points from those the rows share (ObjectSlotSeveral's), rather than its own?
	//	The first row always does.
	return (IsSeveralSlot(aSlot)
		 && (aSlot == ObjectSlotSeveral || ! md->itsObjects[aSlot].itsOwnPoints));
}

ObjectSlot PointsSlot(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Added December 2026 (version 6.1):  the placement whose points (itsScatterPoints[]
	//	and itsScatterPool[]) and whose settings for them aSlot's objects use.
	return (SharesPoints(md, aSlot) ? ObjectSlotSeveral : aSlot);
}

//	Added December 2026 (version 6.3):  up to MAX_DENSE_OBJECTS objects of a row in a tile in the
//	de Sitter view of a hyperbolic space, where CollectDeSitterObjects() gathers the objects on
//	the main processor.  The other views draw at most MAX_SCATTERED_OBJECTS of a row in a tile
//	on the GPU, as before.  A row keeps its count (itsCount, up to MAX_DENSE_OBJECTS, the rows
//	that share the points at most MAX_DENSE_OBJECTS together), and the views draw the counts
//	fitted to their limit (SeveralCount()):  outside the de Sitter view, each row at most
//	MAX_SCATTERED_OBJECTS and the rows that share the points at most MAX_SCATTERED_OBJECTS
//	together, taken from the last rows, each keeping at least one, as FitSeveralCounts()
//	took them before version 6.3.  As long as the counts fit MAX_SCATTERED_OBJECTS, every view
//	draws them as before, numbers that vary from tile to tile included (see SeveralCaps()),
//	so that the settings of version 6.2 show the same objects as before.

bool DenseRowsAllowed(
	ModelData	*md)
{
	//	May a row show more than MAX_SCATTERED_OBJECTS in a tile?  (Version 6.3:  only in the
	//	de Sitter view of a hyperbolic space.  Version 6.3.12:  in every view of every space, the
	//	views that draw the objects on the GPU within a frame budget;  see "the dense rows and the
	//	frame budget" below.  A row's count and the views' numbers no longer change when the
	//	de Sitter view goes on or off.)
	(void) md;
	return true;
}

unsigned int SeveralLimit(
	ModelData	*md)
{
	//	The most of a row of several per tile in a tile, and of the rows that share the points
	//	together, that the view allows.
	return (DenseRowsAllowed(md) ? MAX_DENSE_OBJECTS : MAX_SCATTERED_OBJECTS);
}

static bool CountsFitScattered(
	ModelData	*md)
{
	//	Is each row's count at most MAX_SCATTERED_OBJECTS, and are the counts of the rows
	//	that share the points at most MAX_SCATTERED_OBJECTS together?
	unsigned int	theTotal,
					s;

	theTotal = 0;
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + SeveralKindsPresent(md); s++)
	{
		if (md->itsObjects[s].itsCount > MAX_SCATTERED_OBJECTS)
			return false;
		if (SharesPoints(md, (ObjectSlot) s))
			theTotal += md->itsObjects[s].itsCount;
	}
	return theTotal <= MAX_SCATTERED_OBJECTS;
}

static unsigned int SeveralDrawLimit(
	ModelData	*md)
{
	//	The limit that the view fits the rows' numbers in a tile to:  SeveralLimit(), unless
	//	the counts fit MAX_SCATTERED_OBJECTS, which keeps the numbers that vary from tile
	//	to tile within it as before (see SeveralCaps()).
	return (DenseRowsAllowed(md) && ! CountsFitScattered(md) ? MAX_DENSE_OBJECTS : MAX_SCATTERED_OBJECTS);
}

static void FitCounts(
	ModelData		*md,
	unsigned int	aLimit,
	unsigned int	someCounts[MAX_SEVERAL_KINDS])	//	output
{
	//	The rows' counts, each 1 to aLimit, and those of the rows present that share the points
	//	at most aLimit together, taken from the last rows, each keeping at least one.
	unsigned int	theTotal,
					theExcess,
					theCut,
					r;

	for (r = 0; r < MAX_SEVERAL_KINDS; r++)
	{
		someCounts[r] = md->itsObjects[ObjectSlotSeveral + r].itsCount;
		if (someCounts[r] < 1)
			someCounts[r] = 1;
		if (someCounts[r] > aLimit)
			someCounts[r] = aLimit;
	}
	theTotal = 0;
	for (r = 0; r < SeveralKindsPresent(md); r++)
		if (SharesPoints(md, (ObjectSlot)(ObjectSlotSeveral + r)))
			theTotal += someCounts[r];
	for (r = SeveralKindsPresent(md); r-- > 0 && theTotal > aLimit; )
	{
		if ( ! SharesPoints(md, (ObjectSlot)(ObjectSlotSeveral + r)) )
			continue;
		theExcess	= theTotal - aLimit;
		theCut		= someCounts[r] - 1;
		if (theCut > theExcess)
			theCut = theExcess;
		someCounts[r]	-= theCut;
		theTotal		-= theCut;
	}
}

unsigned int SeveralCount(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	How many of aSlot's row of several per tile the view draws in a tile:
	//	its count, fitted to the view's limit (see above).
	unsigned int	theCounts[MAX_SEVERAL_KINDS];

	if ( ! IsSeveralSlot(aSlot) )
		return ((unsigned int) aSlot < NUM_OBJECT_SLOTS ? md->itsObjects[aSlot].itsCount : 0);
	FitCounts(md, SeveralDrawLimit(md), theCounts);
	return theCounts[aSlot - ObjectSlotSeveral];
}


//	Added December 2026 (version 6.3.12):  the dense rows and the frame budget.
//
//	Version 6.3 let a row of several per tile show more than MAX_SCATTERED_OBJECTS in a tile only in
//	the de Sitter view of a hyperbolic space, which gathers the objects on the main processor and keeps
//	at most DE_SITTER_MAX_OBJECTS of a row in a frame.  From version 6.3.12 on, every view of every
//	space takes up to MAX_DENSE_OBJECTS (see DenseRowsAllowed()).  The other views draw the rows on
//	the GPU, as many objects in every tile that the view keeps (see CullAndSortVisibleCells() in
//	CurvedSpacesDirichlet.c), and a deep view of a hyperbolic space may keep hundreds of thousands of
//	tiles.  So when the views fit the rows' counts to MAX_DENSE_OBJECTS (see DenseRowsDrawn()), such
//	a view draws the rows of several per tile only in the tiles nearest the observer:  those whose
//	centers lie within the depth at which the tiles that the view keeps hold, on average,
//	DENSE_BUDGET_AIM of the frame budget, itsDenseBudget objects of those rows in a frame, and never
//	more of those tiles than the budget itself allows (see CutDenseRows()).  The legend says how deep
//	the rows go.  When the counts fit MAX_SCATTERED_OBJECTS, every view draws them in every tile it
//	keeps, as before.
//
//	The depth comes from the number of tiles that the view keeps within a distance r of the observer,
//	on average over the observer's places and turns (see ExpectedTilesWithin()):
//
//		N(r) = n ∫₀^r A(σ(s)) S(s) ds,
//
//	n being the number of tiles per unit volume, S(s) the area of the sphere of radius s divided by 4π,
//	that is, s² in flat space and sinh² s in a hyperbolic space, and A(σ) the solid angle of
//	the directions in which CullAndSortVisibleCells() keeps a tile whose center lies at distance s,
//	σ(s) = g(ρ)/g(s) measuring how far the sphere it tests, of radius ρ (the tile's outradius and the
//	objects' reach beyond it), reaches across the view's sides (see KeptSolidAngle()).  Beyond the
//	horizon's distance plus the outradius no tile is kept.  In a spherical space every tile is kept,
//	and N(r) is n times the volume of the ball of radius r.

bool DenseRowsDrawn(
	ModelData	*md)
{
	//	Do the views fit the rows' numbers to MAX_DENSE_OBJECTS, rather than to MAX_SCATTERED_OBJECTS?
	//	Only then may the frame budget keep the rows of several per tile out of the farther tiles.
	return SeveralDrawLimit(md) == MAX_DENSE_OBJECTS;
}

bool DenseRowsBudgeted(
	ModelData	*md)
{
	//	Do the views draw the rows of several per tile within the frame budget (see CutDenseRows())?
	//	When the views fit the rows' numbers to MAX_DENSE_OBJECTS (see DenseRowsDrawn()), in every view
	//	that draws the objects on the GPU, tile by tile:  every view but the de Sitter view of a
	//	hyperbolic space, which gathers its objects on the main processor, as in version 6.3.
	return DenseRowsDrawn(md)
		&& ! (DeSitterViewActive(md) && md->itsSpaceType == SpaceHyperbolic);
}

void SetDenseBudget(
	ModelData		*md,
	unsigned int	aBudget)
{
	if (aBudget < MIN_DENSE_BUDGET)
		aBudget = MIN_DENSE_BUDGET;
	if (aBudget > MAX_DENSE_BUDGET)
		aBudget = MAX_DENSE_BUDGET;
	md->itsDenseBudget = aBudget;
	md->itsChangeCount++;
}

unsigned int DenseObjectsPerTile(
	ModelData	*md)
{
	//	The objects of the rows of several per tile that a view drawing them on the GPU draws in a tile,
	//	all the rows together, counted as the renderer counts them (see -writeObjectFrame:… in
	//	CurvedSpacesRenderer.m):  for each row shown whose objects are scattered, as many as it may show
	//	in a tile (see SeveralCap()), or, when every tile has the same points, as many of the points
	//	as are left to it.
	unsigned int	theTotal,
					theCap,
					theFirst,
					theNum,
					s;
	ObjectSlot		theGroup;

	theTotal = 0;
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + MAX_SEVERAL_KINDS; s++)
	{
		if ( ! ObjectIsShown(md, (ObjectSlot) s)
		 || SlotDrawLocation(md, (ObjectSlot) s, md->itsDepthCuesAvailable) != ObjectsScattered )
			continue;
		theGroup	= PointsSlot(md, (ObjectSlot) s);
		theCap		= SeveralCap(md, (ObjectSlot) s);
		if (md->itsObjects[theGroup].itsDifferentPerTile)
			theNum = (md->itsScatterPoolSize[theGroup] == SCATTER_POOL_SIZE ? theCap : 0);
		else
		{
			theFirst	= SeveralCapFirst(md, (ObjectSlot) s);
			theNum		= (theFirst < md->itsNumScatterPoints[theGroup] ? md->itsNumScatterPoints[theGroup] - theFirst : 0);
			if (theNum > theCap)
				theNum = theCap;
		}
		theTotal += theNum;
	}
	return theTotal;
}

//	The Gauss-Legendre rule on [-1, 1] with 16 points:  the positive nodes and their weights
//	(the negative nodes have the same weights).
static const double	gGaussLegendre16[8][2] =
					{
						{0.095012509837637441, 0.18945061045506864},
						{0.28160355077925892,  0.18260341504492364},
						{0.45801677765722737,  0.16915651939500265},
						{0.61787624440264377,  0.14959598881657671},
						{0.755404408355003,    0.12462897125553407},
						{0.86563120238783176,  0.095158511682492605},
						{0.9445750230732326,   0.062253523938647456},
						{0.98940093499164994,  0.027152459411754176}
					};

static double GaussNode16(
	unsigned int	j)	//	0 to 15
{
	//	The rule's nodes in increasing order.
	return (j < 8 ? - gGaussLegendre16[7 - j][0] : gGaussLegendre16[j - 8][0]);
}

static double GaussWeight16(
	unsigned int	j)	//	0 to 15
{
	return (j < 8 ? gGaussLegendre16[7 - j][1] : gGaussLegendre16[j - 8][1]);
}

static double SmoothedPoint(
	double	aStart,
	double	anEnd,
	bool	aRootFlag0,		//	smooth a square root at aStart?
	bool	aRootFlag1,		//	at anEnd?
	double	x,				//	from -1 to 1
	double	*aDerivative)	//	output, may be NULL:  the point's derivative with respect to t = (1 + x)/2
{
	//	The point from aStart to anEnd, w apart, at which the rules below evaluate an integrand:
	//	at t = (1 + x)/2 from 0 to 1, aStart + w t² when only aStart has a square root (which the
	//	substitution turns into a function of t that is smooth at 0), anEnd - w (1 - t)² when only anEnd
	//	has one, aStart + w (3t² - 2t³) when both have, and aStart + w t when neither has.
	double	w,
			t,
			u,
			thePoint,
			theDerivative;

	w	= anEnd - aStart;
	t	= 0.5 * (1.0 + x);
	u	= 0.5 * (1.0 - x);	//	1 - t
	if (aRootFlag0 && aRootFlag1)
	{
		thePoint		= aStart + w * t * t * (3.0 - 2.0 * t);
		theDerivative	= 6.0 * w * t * u;
	}
	else if (aRootFlag0)
	{
		thePoint		= aStart + w * t * t;
		theDerivative	= 2.0 * w * t;
	}
	else if (aRootFlag1)
	{
		thePoint		= anEnd - w * u * u;
		theDerivative	= 2.0 * w * u;
	}
	else
	{
		thePoint		= aStart + w * t;
		theDerivative	= w;
	}
	if (aDerivative != NULL)
		*aDerivative = theDerivative;

	return thePoint;
}

//	The view whose kept directions KeptSolidAngle() measures.
typedef struct
{
	double	itsCosA,
			itsSinA,
			itsCosB,
			itsSinB,
			itsSine;	//	σ
} KeptView;

static double KeptArc(
	const KeptView	*aView,
	double			z,			//	cos θ, θ being the directions' angle from the view's axis
	double			aRadius)	//	sin θ
{
	//	The angle about the view's axis that the kept directions at angle θ from it cover, Φ(θ)
	//	(see KeptSolidAngle()).
	double	X,
			Y,
			theArc;

	if (z <= - aView->itsSine)
		return 0.0;
	X = (z * aView->itsSinA + aView->itsSine) / aView->itsCosA;
	Y = (z * aView->itsSinB + aView->itsSine) / aView->itsCosB;
	if ( ! (X > 0.0) || ! (Y > 0.0) )
		return 0.0;
	theArc	= asin(Y >= aRadius ? 1.0 : Y / aRadius)
			- acos(X >= aRadius ? 1.0 : X / aRadius);

	return (theArc > 0.0 ? 4.0 * theArc : 0.0);
}

static double KeptPanel(
	const KeptView	*aView,
	double			aStart,		//	θ₀
	double			anEnd,		//	θ₁
	bool			aRootFlag0,	//	does Φ change like a square root at θ₀?
	bool			aRootFlag1)	//	at θ₁?
{
	//	The integral of Φ(θ) sin θ from θ₀ to θ₁ by the 16-point Gauss-Legendre rule, after the
	//	substitution that smooths the square roots at the ends that have them (see SmoothedPoint()).
	double			theSum,
					theta,
					theDerivative;
	unsigned int	j;

	theSum = 0.0;
	for (j = 0; j < 16; j++)
	{
		theta = SmoothedPoint(aStart, anEnd, aRootFlag0, aRootFlag1, GaussNode16(j), &theDerivative);
		theSum += GaussWeight16(j) * theDerivative * sin(theta) * KeptArc(aView, cos(theta), sin(theta));
	}

	return 0.5 * theSum;	//	dt = dx/2
}

static double KeptPiece(
	const KeptView	*aView,
	double			aStart,		//	θ₀
	double			anEnd,		//	θ₁
	bool			aRootFlag0,	//	as for KeptPanel()
	bool			aRootFlag1,
	double			aGap0,		//	how far below θ₀ the nearest point lies at which Φ's formula is singular
	double			aGap1)		//	how far above θ₁
{
	//	The integral of Φ(θ) sin θ between two of its corners, θ₀ and θ₁.  Φ is smooth between them, but
	//	its formula may be singular close beyond either end, where a single rule over the piece would lose
	//	its accuracy.  Then the piece is cut into panels that double in width away from that end, each
	//	as wide as its distance from the singular point, on which the rule keeps its accuracy.
	double	theLength,
			theMeeting,
			a,
			b,
			w,
			theSum;

	theLength = anEnd - aStart;
	if ( ! (theLength > 0.0) )
		return 0.0;
	if ( ! (aGap0 > 0.0) )
		aGap0 = theLength;
	if ( ! (aGap1 > 0.0) )
		aGap1 = theLength;
	if (aGap0 >= theLength && aGap1 >= theLength)
		return KeptPanel(aView, aStart, anEnd, aRootFlag0, aRootFlag1);

	//	The panels from each end with a singular point close beyond it meet in the middle, or at the other
	//	end.  A panel that would leave less than its own width before the meeting point takes the rest too,
	//	so that no narrow panel lies next to the other end, whose own square root, if it has one, would
	//	then lie close to a wide panel.
	theMeeting = (aGap0 < theLength && aGap1 < theLength ? 0.5 * (aStart + anEnd) : (aGap0 < theLength ? anEnd : aStart));
	theSum = 0.0;
	for (a = aStart, w = aGap0; a < theMeeting; a = b, w *= 2.0)
	{
		b = (theMeeting - a < 2.0 * w ? theMeeting : a + w);
		theSum += KeptPanel(aView, a, b, aRootFlag0 && a == aStart, aRootFlag1 && b == anEnd);
	}
	for (b = anEnd, w = aGap1; b > theMeeting; b = a, w *= 2.0)
	{
		a = (b - theMeeting < 2.0 * w ? theMeeting : b - w);
		theSum += KeptPanel(aView, a, b, aRootFlag0 && a == aStart, aRootFlag1 && b == anEnd);
	}

	return theSum;
}

double KeptSolidAngle(
	double	aSlopeX,	//	tan a, a being half the view's horizontal angle
	double	aSlopeY,	//	tan b, b being half the view's vertical angle
	double	aSine)		//	σ, from 0 to 1
{
	//	The solid angle of the directions u (unit vectors, z forward) in which CullAndSortVisibleCells()
	//	keeps a tile whose center lies at distance s from the observer, when the sphere it tests, of
	//	radius ρ, has g(ρ)/g(s) = σ, g being sinh in a hyperbolic space and the identity in flat space:
	//	the center's z must exceed -g(ρ), so u_z > -σ, and for each side of the view, with n the side's
	//	inward unit normal (see MakeCullingHyperplanes()), n·u ≥ -σ, which reads
	//
	//		|u_x| cos a ≤ u_z sin a + σ	and	|u_y| cos b ≤ u_z sin b + σ.
	//
	//	At σ = 0 these are the directions inside the view's pyramid, 4 asin(sin a sin b);  at σ ≥ 1, all
	//	directions, 4π.  With u = (sin θ cos φ, sin θ sin φ, cos θ), θ being the angle from the view's
	//	axis, the solid angle is the integral over θ of Φ(θ) sin θ, Φ(θ) being the angle about the axis that
	//	the kept directions at angle θ cover.  There, with z = cos θ and ρ = sin θ, the conditions read
	//	|cos φ| ≤ X/ρ and |sin φ| ≤ Y/ρ, with X = (z sin a + σ)/cos a and Y = (z sin b + σ)/cos b, which in
	//	each quarter of the circle hold from φ = acos(min(1, X/ρ)) to φ = asin(min(1, Y/ρ)), and no
	//	direction is kept beyond θ = π/2 + β, β = asin σ, where u_z = -σ.  Φ is continuous, with corners
	//	where X/ρ or Y/ρ reaches 1 (θ = a + β, θ = π + a - β, and likewise with b), at which it changes like
	//	a square root, and where the arc's two ends meet (X² + Y² = ρ²).  So the integral is taken piece
	//	by piece between those angles, each piece by the 16-point Gauss-Legendre rule after a substitution
	//	that smooths the square roots at its ends (see KeptPanel()).  Beyond a piece the formula for Φ is
	//	singular where ρ = 0 (θ = 0, π), where X/ρ or Y/ρ is 1 or -1 (θ = π - a + β, 2π - a - β, and the
	//	corners above), and at the same angles 2π farther;  where such a point lies close to a piece,
	//	the piece is cut into panels that keep the rule's accuracy (see KeptPiece()).  The result is good
	//	to about 1e-13 of itself.
	KeptView		theView;
	double			a,
					b,
					theBeta,
					theEnd,
					theRoots[4],
					theSingular[14],
					theBreaks[8],
					theSlopes2,
					theLinear,
					theConstant,
					theDiscriminant,
					q,
					theZetas[2],
					theCorner,
					theSwap,
					theGap0,
					theGap1,
					theta0,
					theta1,
					theMiddle,
					z,
					theRadius,
					theSum;
	bool			theWholeX,
					theWholeY,
					theRoot0,
					theRoot1;
	unsigned int	theNumBreaks,
					i,
					j,
					k;
	const double	theTolerance = 1.0e-12;	//	angles closer than this count as the same

	if ( ! (aSlopeX > 0.0) || ! (aSlopeY > 0.0) )
		return 0.0;
	if (aSine >= 1.0)
		return 4.0 * PI;
	if ( ! (aSine > 0.0) )
		aSine = 0.0;

	theView.itsCosA	= 1.0 / sqrt(1.0 + aSlopeX*aSlopeX);
	theView.itsSinA	= aSlopeX * theView.itsCosA;
	theView.itsCosB	= 1.0 / sqrt(1.0 + aSlopeY*aSlopeY);
	theView.itsSinB	= aSlopeY * theView.itsCosB;
	theView.itsSine	= aSine;

	a		= atan(aSlopeX);
	b		= atan(aSlopeY);
	theBeta	= asin(aSine);
	theEnd	= 0.5 * PI + theBeta;

	//	The square roots:  X = ρ at θ = a + β and θ = π + a - β, Y = ρ likewise.
	theRoots[0]	= a + theBeta;
	theRoots[1]	= PI + a - theBeta;
	theRoots[2]	= b + theBeta;
	theRoots[3]	= PI + b - theBeta;

	//	The points at which the formula for Φ is singular:  where ρ = 0, and where X/ρ = ±1 or Y/ρ = ±1,
	//	those within 2π of the region.
	theSingular[0]	= 0.0;
	theSingular[1]	= PI;
	theSingular[2]	= theRoots[0];				//	X = ρ
	theSingular[3]	= theRoots[1];
	theSingular[4]	= PI - a + theBeta;			//	X = -ρ
	theSingular[5]	= 2.0 * PI - a - theBeta;
	theSingular[6]	= - a - theBeta;
	theSingular[7]	= theRoots[0] - 2.0 * PI;
	theSingular[8]	= theRoots[2];				//	Y = ρ
	theSingular[9]	= theRoots[3];
	theSingular[10]	= PI - b + theBeta;			//	Y = -ρ
	theSingular[11]	= 2.0 * PI - b - theBeta;
	theSingular[12]	= - b - theBeta;
	theSingular[13]	= theRoots[2] - 2.0 * PI;

	//	The corners.
	theNumBreaks = 0;
	theBreaks[theNumBreaks++] = 0.0;
	theBreaks[theNumBreaks++] = theEnd;
	for (i = 0; i < 4; i++)
		if (theRoots[i] > 0.0 && theRoots[i] < theEnd)
			theBreaks[theNumBreaks++] = theRoots[i];
	//	Where the ends meet, X² + Y² = ρ², a quadratic in ζ = 1 - z,
	//
	//		(1 + tan²a + tan²b) ζ² - (2 (1 + tan²a + tan²b) + 2σ (tan a / cos a + tan b / cos b)) ζ + X₁² + Y₁² = 0,
	//
	//	X₁ and Y₁ being X and Y at z = 1, whose smaller root keeps its accuracy near the axis.
	theSlopes2		= 1.0 + aSlopeX*aSlopeX + aSlopeY*aSlopeY;
	theLinear		= 2.0 * theSlopes2 + 2.0 * aSine * (aSlopeX / theView.itsCosA + aSlopeY / theView.itsCosB);
	theConstant		= (theView.itsSinA + aSine) * (theView.itsSinA + aSine) / (theView.itsCosA * theView.itsCosA)
					+ (theView.itsSinB + aSine) * (theView.itsSinB + aSine) / (theView.itsCosB * theView.itsCosB);
	theDiscriminant	= theLinear * theLinear - 4.0 * theSlopes2 * theConstant;
	if (theDiscriminant >= 0.0)
	{
		q = 0.5 * (theLinear + sqrt(theDiscriminant));
		theZetas[0] = q / theSlopes2;
		theZetas[1] = theConstant / q;
		for (i = 0; i < 2; i++)
			if (theZetas[i] > 0.0 && theZetas[i] < 2.0)
			{
				theCorner = 2.0 * asin(sqrt(0.5 * theZetas[i]));	//	θ, as 1 - cos θ = 2 sin²(θ/2)
				if (theCorner > 0.0 && theCorner < theEnd)
					theBreaks[theNumBreaks++] = theCorner;
			}
	}
	for (i = 1; i < theNumBreaks; i++)	//	in order
		for (j = i; j > 0 && theBreaks[j - 1] > theBreaks[j]; j--)
		{
			theSwap				= theBreaks[j - 1];
			theBreaks[j - 1]	= theBreaks[j];
			theBreaks[j]		= theSwap;
		}

	theSum = 0.0;
	for (i = 0; i + 1 < theNumBreaks; i++)
	{
		theta0 = theBreaks[i];
		theta1 = theBreaks[i + 1];
		if ( ! (theta1 > theta0) )
			continue;

		//	Between corners X/ρ and Y/ρ stay on one side of 1 and the arc stays empty or not, so the
		//	piece's middle tells what Φ is there.
		theMiddle	= 0.5 * (theta0 + theta1);
		z			= cos(theMiddle);
		theRadius	= sin(theMiddle);
		theWholeX	= ((z * theView.itsSinA + aSine) / theView.itsCosA >= theRadius);
		theWholeY	= ((z * theView.itsSinB + aSine) / theView.itsCosB >= theRadius);
		if (theWholeX && theWholeY)		//	the whole circle:  2π (cos θ₀ - cos θ₁)
		{
			theSum += 4.0 * PI * sin(theMiddle) * sin(0.5 * (theta1 - theta0));
			continue;
		}
		if (KeptArc(&theView, z, theRadius) == 0.0)	//	none of it
			continue;

		//	The square roots at the piece's ends, and its distances from the singular points beyond them,
		//	counting only the parts of the formula that the piece uses.
		theGap0		= INFINITY;
		theGap1		= INFINITY;
		theRoot0	= false;
		theRoot1	= false;
		for (k = 0; k < 14; k++)
		{
			if ((theWholeX && k >= 2 && k < 8) || (theWholeY && k >= 8))
				continue;
			if (theSingular[k] < theta0 - theTolerance)
				theGap0 = fmin(theGap0, theta0 - theSingular[k]);
			if (theSingular[k] > theta1 + theTolerance)
				theGap1 = fmin(theGap1, theSingular[k] - theta1);
		}
		for (k = 0; k < 4; k++)
		{
			if ((theWholeX && k < 2) || (theWholeY && k >= 2))
				continue;
			if (fabs(theRoots[k] - theta0) <= theTolerance)
				theRoot0 = true;
			if (fabs(theRoots[k] - theta1) <= theTolerance)
				theRoot1 = true;
		}
		theSum += KeptPiece(&theView, theta0, theta1, theRoot0, theRoot1, theGap0, theGap1);
	}

	return theSum;
}

static double DenseBallVolume(
	SpaceType	aSpaceType,
	double		r)
{
	//	The volume of a ball of radius r, in a space of curvature 0 or ±1.
	switch (aSpaceType)
	{
		case SpaceSpherical:	r = fmin(fmax(r, 0.0), PI);	return PI * (2.0*r - sin(2.0*r));
		case SpaceFlat:			r = fmax(r, 0.0);			return (4.0/3.0) * PI * r*r*r;
		case SpaceHyperbolic:	r = fmax(r, 0.0);			return PI * (sinh(2.0*r) - 2.0*r);
		default:											return 0.0;
	}
}

//	The integral over the distance s (see ExpectedTilesWithin()) in a flat or hyperbolic space.
typedef struct
{
	SpaceType		itsSpaceType;
	double			itsSlopeX,
					itsSlopeY,
					itsTileRadius,		//	ρ, the tile's outradius plus the objects' reach beyond it
					itsTileSine,		//	g(ρ)
					itsTilingRadius,	//	beyond which no tile is kept
					itsEvents[4];		//	in increasing order (see MakeDenseShells())
	unsigned int	itsNumEvents;
} DenseShells;

static void MakeDenseShells(
	DenseShells	*aShells,
	SpaceType	aSpaceType,
	double		aSlopeX,
	double		aSlopeY,
	double		aTileRadius,
	double		aTilingRadius)
{
	//	The solid angle A(σ) (see KeptSolidAngle()) is smooth in σ but at four values, where the region
	//	of the kept directions changes its shape, and A changes there like (σ - σ*)^(3/2) or (σ - σ*)²:
	//	where the circle of the side x = ... (the boundary of the directions it rejects, a disk about
	//	(cos a, 0, -sin a) of angular radius acos σ) touches the circle u_z = -σ, σ = sin(π/4 + a/2), and
	//	likewise with b;  where the corner of the two sides' circles reaches u_z = -σ, where
	//	σ² (1 + tan²(π/4 - a/2) + tan²(π/4 - b/2)) = 1;  and where the two sides' circles touch each other,
	//	cos 2γ = sin a sin b, γ = acos σ.  The integral over s takes panels that end at the distances s*
	//	at which σ(s) = g(ρ)/g(s) reaches those values (see DenseShellPanel()).
	double			a,
					b,
					theTanA,
					theTanB,
					theSines[4],
					s,
					theSwap;
	unsigned int	i,
					j;

	aShells->itsSpaceType		= aSpaceType;
	aShells->itsSlopeX			= aSlopeX;
	aShells->itsSlopeY			= aSlopeY;
	aShells->itsTileRadius		= aTileRadius;
	aShells->itsTileSine		= (aSpaceType == SpaceHyperbolic ? sinh(aTileRadius) : aTileRadius);
	aShells->itsTilingRadius	= aTilingRadius;
	aShells->itsNumEvents		= 0;

	a		= atan(fmax(aSlopeX, 0.0));
	b		= atan(fmax(aSlopeY, 0.0));
	theTanA	= tan(0.25 * PI - 0.5 * a);
	theTanB	= tan(0.25 * PI - 0.5 * b);
	theSines[0]	= sin(0.25 * PI + 0.5 * a);
	theSines[1]	= sin(0.25 * PI + 0.5 * b);
	theSines[2]	= 1.0 / sqrt(1.0 + theTanA*theTanA + theTanB*theTanB);
	theSines[3]	= sqrt(0.5 * (1.0 + sin(a) * sin(b)));
	for (i = 0; i < 4; i++)
	{
		if ( ! (theSines[i] > 0.0 && theSines[i] < 1.0) )
			continue;
		s = aShells->itsTileSine / theSines[i];
		if (aSpaceType == SpaceHyperbolic)
			s = asinh(s);
		if (s > aTileRadius)
			aShells->itsEvents[aShells->itsNumEvents++] = s;
	}
	for (i = 1; i < aShells->itsNumEvents; i++)	//	in order
		for (j = i; j > 0 && aShells->itsEvents[j - 1] > aShells->itsEvents[j]; j--)
		{
			theSwap						= aShells->itsEvents[j - 1];
			aShells->itsEvents[j - 1]	= aShells->itsEvents[j];
			aShells->itsEvents[j]		= theSwap;
		}
}

static double DenseNextBreak(
	const DenseShells	*aShells,
	double				aStart,			//	from the tile's radius to the tiling's
	bool				*anEventFlag)	//	output:  does the panel end at an event?
{
	//	The end of the panel that starts at aStart.  The panels are 1/16 wide, or s/16 beyond s = 1,
	//	where in flat space the integrand changes on the scale of s itself.  A panel ends at the next
	//	event (see MakeDenseShells()) if it lies within two such widths, and otherwise no nearer to it
	//	than its own width, so that the 16-point rule keeps its accuracy;  for an event just beyond the
	//	tiling's radius the panels narrow toward it, each half the distance left.  ExpectedTilesWithin()
	//	and DenseRowsDepth() take the same panels, so that the depth gives back its number of tiles exactly.
	double			theWidth,
					theEvent,
					theEnd;
	unsigned int	i;

	theWidth	= fmax(1.0/16.0, aStart/16.0);
	theEvent	= INFINITY;
	for (i = 0; i < aShells->itsNumEvents; i++)
		if (aShells->itsEvents[i] > aStart)
		{
			theEvent = aShells->itsEvents[i];
			break;
		}

	if (theEvent <= aShells->itsTilingRadius && theEvent < aStart + 2.0 * theWidth)
	{
		*anEventFlag = true;
		return theEvent;
	}
	*anEventFlag	= false;
	theEnd			= fmin(fmin(aStart + theWidth, 0.5 * (aStart + theEvent)), aShells->itsTilingRadius);
	if ( ! (theEnd > aStart) )	//	an event just above aStart, beyond the tiling's radius
		theEnd = aShells->itsTilingRadius;

	return theEnd;
}

static double DenseShellPanel(
	const DenseShells	*aShells,
	double				aStart,
	double				anEnd,
	bool				anEventFlag0,	//	does the panel start at an event?
	bool				anEventFlag1,	//	end at one?
	double				someValues[16])	//	output:  the integrand times ds/dt at the rule's nodes, in order
{
	//	The integral of A(σ(s)) S(s) from aStart to anEnd, by the 16-point Gauss-Legendre rule, after
	//	the substitution that smooths A's changes at the events (see SmoothedPoint()).
	double			theSum,
					s,
					ds,
					g;
	unsigned int	j;

	theSum = 0.0;
	for (j = 0; j < 16; j++)
	{
		s = SmoothedPoint(aStart, anEnd, anEventFlag0, anEventFlag1, GaussNode16(j), &ds);
		g = (aShells->itsSpaceType == SpaceHyperbolic ? sinh(s) : s);
		someValues[j] = g * g * ds
			* KeptSolidAngle(aShells->itsSlopeX, aShells->itsSlopeY, (g > aShells->itsTileSine ? aShells->itsTileSine / g : 1.0));
		theSum += GaussWeight16(j) * someValues[j];
	}

	return 0.5 * theSum;	//	dt = dx/2
}

static void DenseLegendre(
	const double	someValues[16],			//	as DenseShellPanel() gives them
	double			someCoefficients[16])	//	output
{
	//	The polynomial of degree 15 that takes someValues at the rule's nodes, as Σ c_k P_k(x),
	//	P_k being Legendre's polynomials:  c_k = (2k + 1)/2 Σ_j w_j v_j P_k(x_j), as the rule is exact
	//	for the products of P_k and that polynomial.
	double			x,
					p0,
					p1,
					p2;
	unsigned int	j,
					k;

	for (k = 0; k < 16; k++)
		someCoefficients[k] = 0.0;
	for (j = 0; j < 16; j++)
	{
		x	= GaussNode16(j);
		p0	= 1.0;
		p1	= x;
		someCoefficients[0] += GaussWeight16(j) * someValues[j] * p0;
		someCoefficients[1] += GaussWeight16(j) * someValues[j] * p1;
		for (k = 1; k < 15; k++)
		{
			p2 = ((2.0*k + 1.0) * x * p1 - k * p0) / (k + 1.0);
			someCoefficients[k + 1] += GaussWeight16(j) * someValues[j] * p2;
			p0 = p1;
			p1 = p2;
		}
	}
	for (k = 0; k < 16; k++)
		someCoefficients[k] *= 0.5 * (2.0*k + 1.0);
}

static double DensePartial(
	const double	someCoefficients[16],	//	as DenseLegendre() gives them
	double			x)						//	from -1 to 1
{
	//	The integral of the panel's integrand from its start to the point at x (see SmoothedPoint()), from
	//	the polynomial through the integrand's values:  ½ [c₀ (x + 1) + Σ c_k (P_{k+1}(x) - P_{k-1}(x)) / (2k + 1)],
	//	the sum over k from 1.  At x = 1 it is the panel's integral by the rule, at x = -1 zero.
	double			P[17],
					theSum;
	unsigned int	k;

	P[0] = 1.0;
	P[1] = x;
	for (k = 1; k < 16; k++)
		P[k + 1] = ((2.0*k + 1.0) * x * P[k] - k * P[k - 1]) / (k + 1.0);
	theSum = someCoefficients[0] * (x + 1.0);
	for (k = 1; k < 16; k++)
		theSum += someCoefficients[k] * (P[k + 1] - P[k - 1]) / (2.0*k + 1.0);

	return 0.5 * theSum;	//	dt = dx/2
}

static double SmoothedParameter(
	double	aStart,
	double	anEnd,
	bool	aRootFlag0,
	bool	aRootFlag1,
	double	aPoint)	//	from aStart to anEnd
{
	//	The x from -1 to 1 at which SmoothedPoint() gives aPoint.
	double			w,
					t,
					theLow,
					theHigh;
	unsigned int	i;

	w = anEnd - aStart;
	if ( ! (w > 0.0) )
		return 1.0;
	if (aRootFlag0 && aRootFlag1)
	{
		theLow	= 0.0;	//	3t² - 2t³ grows from 0 to 1
		theHigh	= 1.0;
		for (i = 0; i < 64; i++)
		{
			t = 0.5 * (theLow + theHigh);
			if (aStart + w * t * t * (3.0 - 2.0 * t) < aPoint)
				theLow	= t;
			else
				theHigh	= t;
		}
		t = theHigh;
	}
	else if (aRootFlag0)
		t = sqrt(fmax(0.0, aPoint - aStart) / w);
	else if (aRootFlag1)
		t = 1.0 - sqrt(fmax(0.0, anEnd - aPoint) / w);
	else
		t = (aPoint - aStart) / w;

	return fmin(1.0, fmax(-1.0, 2.0 * t - 1.0));
}

static double DenseVolumeWithin(
	const DenseShells	*aShells,
	double				aDistance)
{
	//	∫₀^r A(σ(s)) S(s) ds, the volume about the observer in which the view keeps the tiles' centers,
	//	out to the distance r (see ExpectedTilesWithin()):  within the tile's radius, where every direction
	//	is kept (σ ≥ 1), the ball;  beyond, panel by panel (see DenseNextBreak()), and in the last panel up
	//	to r from the polynomial through the integrand's values at the rule's nodes.
	double	r,
			theVolume,
			s0,
			s1,
			thePanel,
			theValues[16],
			theCoefficients[16];
	bool	theEvent0,
			theEvent1;

	r = fmin(aDistance, aShells->itsTilingRadius);
	if ( ! (r > 0.0) )
		return 0.0;
	if (r <= aShells->itsTileRadius)
		return DenseBallVolume(aShells->itsSpaceType, r);

	theVolume = DenseBallVolume(aShells->itsSpaceType, aShells->itsTileRadius);
	for (s0 = aShells->itsTileRadius, theEvent0 = false; s0 < r; s0 = s1, theEvent0 = theEvent1)
	{
		s1			= DenseNextBreak(aShells, s0, &theEvent1);
		thePanel	= DenseShellPanel(aShells, s0, s1, theEvent0, theEvent1, theValues);
		if (r < s1)
		{
			DenseLegendre(theValues, theCoefficients);
			theVolume += DensePartial(theCoefficients, SmoothedParameter(s0, s1, theEvent0, theEvent1, r));
			break;
		}
		theVolume += thePanel;
	}

	return theVolume;
}

double ExpectedTilesWithin(
	SpaceType	aSpaceType,
	double		aTilesPerUnitVolume,	//	n
	double		aSlopeX,				//	the view's sides, as for KeptSolidAngle()
	double		aSlopeY,
	double		aTileRadius,			//	ρ, the tile's outradius plus the objects' reach beyond it
	double		aTilingRadius,			//	the horizon's distance plus the outradius (see CullAndSortVisibleCells())
	double		aDistance)				//	r
{
	//	The number of tiles that the view keeps whose centers lie within r of the observer,
	//	on average over the observer's places and turns (see above).
	DenseShells	theShells;

	if ( ! (aTilesPerUnitVolume > 0.0) || ! (aDistance > 0.0) )
		return 0.0;
	if (aSpaceType == SpaceSpherical)
		return aTilesPerUnitVolume * DenseBallVolume(SpaceSpherical, aDistance);
	if (aSpaceType != SpaceFlat && aSpaceType != SpaceHyperbolic)
		return 0.0;

	MakeDenseShells(&theShells, aSpaceType, aSlopeX, aSlopeY, fmax(aTileRadius, 0.0), aTilingRadius);
	return aTilesPerUnitVolume * DenseVolumeWithin(&theShells, aDistance);
}

double DenseRowsDepth(
	SpaceType	aSpaceType,
	double		aTilesPerUnitVolume,	//	as for ExpectedTilesWithin()
	double		aSlopeX,
	double		aSlopeY,
	double		aTileRadius,
	double		aTilingRadius,
	double		aNumTiles)
{
	//	The distance r at which ExpectedTilesWithin() reaches aNumTiles, or INFINITY when the view
	//	keeps no more than aNumTiles tiles on average at any distance.
	DenseShells		theShells;
	double			theTarget,
					theLow,
					theHigh,
					theMiddle,
					theVolume,
					thePanel,
					theInner,
					theValues[16],
					theCoefficients[16],
					s0,
					s1;
	bool			theEvent0,
					theEvent1;
	unsigned int	i;

	if ( ! (aNumTiles > 0.0) )
		return 0.0;
	if ( ! (aTilesPerUnitVolume > 0.0) )
		return INFINITY;
	theTarget = aNumTiles / aTilesPerUnitVolume;	//	the volume wanted

	if (aSpaceType == SpaceSpherical)
	{
		if (DenseBallVolume(SpaceSpherical, PI) <= theTarget)
			return INFINITY;
		theLow	= 0.0;
		theHigh	= PI;
		for (i = 0; i < 64; i++)
		{
			theMiddle = 0.5 * (theLow + theHigh);
			if (DenseBallVolume(SpaceSpherical, theMiddle) < theTarget)
				theLow	= theMiddle;
			else
				theHigh	= theMiddle;
		}
		return theHigh;
	}
	if (aSpaceType != SpaceFlat && aSpaceType != SpaceHyperbolic)
		return INFINITY;
	if ( ! (aTilingRadius > 0.0) )
		return INFINITY;
	if ( ! (aTileRadius > 0.0) )
		aTileRadius = 0.0;

	//	Within the tile's radius the view keeps every direction.
	theInner = fmin(aTileRadius, aTilingRadius);
	if (DenseBallVolume(aSpaceType, theInner) >= theTarget)
	{
		theLow	= 0.0;
		theHigh	= theInner;
		for (i = 0; i < 64; i++)
		{
			theMiddle = 0.5 * (theLow + theHigh);
			if (DenseBallVolume(aSpaceType, theMiddle) < theTarget)
				theLow	= theMiddle;
			else
				theHigh	= theMiddle;
		}
		return theHigh;
	}
	if (aTileRadius >= aTilingRadius)
		return INFINITY;

	//	Beyond it, panel by panel, as DenseVolumeWithin() takes them, and within the panel that reaches
	//	the volume wanted, from the polynomial through the integrand's values, by bisection.
	MakeDenseShells(&theShells, aSpaceType, aSlopeX, aSlopeY, aTileRadius, aTilingRadius);
	theVolume = DenseBallVolume(aSpaceType, aTileRadius);
	for (s0 = aTileRadius, theEvent0 = false; s0 < aTilingRadius; s0 = s1, theEvent0 = theEvent1)
	{
		s1			= DenseNextBreak(&theShells, s0, &theEvent1);
		thePanel	= DenseShellPanel(&theShells, s0, s1, theEvent0, theEvent1, theValues);
		if (theVolume + thePanel >= theTarget)
		{
			DenseLegendre(theValues, theCoefficients);
			theLow	= -1.0;
			theHigh	= +1.0;
			for (i = 0; i < 64; i++)
			{
				theMiddle = 0.5 * (theLow + theHigh);
				if (theVolume + DensePartial(theCoefficients, theMiddle) < theTarget)
					theLow	= theMiddle;
				else
					theHigh	= theMiddle;
			}
			return fmin(s1, SmoothedPoint(s0, s1, theEvent0, theEvent1, theHigh, NULL));
		}
		theVolume += thePanel;
	}

	return INFINITY;
}

void CutDenseRows(
	ModelData		*md,
	unsigned int	anObjectsPerTile,	//	the frame's objects of the rows of several per tile in a tile, all the rows
										//		together (see DenseObjectsPerTile());  0 when it draws none
	double			anImageWidth,		//	as for CullAndSortVisibleCells()
	double			anImageHeight,
	double			aZoomFactor,		//	as for CullAndSortVisibleCells()
	double			anObjectReach,		//	as for CullAndSortVisibleCells()
	ImageParity		aViewParity,		//	the view matrix's, to count the plain and the reflected tiles
	DenseRowsCut	*aCut)				//	output
{
	//	Call after CullAndSortVisibleCells(), which puts the tiles kept in view near to far, with the
	//	same image size, zoom factor and reach, and with the horizon and space in md.  Says how many of
	//	the nearest tiles show the rows of several per tile:  every tile kept, unless the views fit the
	//	rows' numbers to MAX_DENSE_OBJECTS (see DenseRowsDrawn()) and the frame draws them on the GPU,
	//	tile by tile.  Then only the tiles whose centers lie within the depth at which the tiles kept hold,
	//	on average, DENSE_BUDGET_AIM of the budget (see DenseRowsDepth()), from the nearest on, and
	//	never more than the budget allows, itsDenseBudget objects in all.  (With the telescope and the
	//	automatic deep build only the nearest NUM_NEAR_CELLS_SORTED tiles are sorted;  beyond them the
	//	tiles come nearly in order, and the count stops at the first tile beyond the depth.)
	Honeycomb		*theHoneycomb;
	DenseDepthMemo	*theMemo;
	unsigned int	theNumVisible,
					theLimit,
					theNumNear,
					theNumPlain,
					i;
	double			theBudget,
					theSize,
					theSlopeX,
					theSlopeY,
					theOutradius,
					theTileRadius,
					theTilingRadius,
					theDensity,
					theNumTiles,
					theDepth;

	theHoneycomb	= md->itsHoneycomb;
	theNumVisible	= (theHoneycomb != NULL ? theHoneycomb->itsNumVisibleCells : 0);

	aCut->itsActive				= false;
	aCut->itsCut				= false;
	aCut->itsLimitReached		= false;
	aCut->itsDepth				= INFINITY;
	aCut->itsAimDepth			= INFINITY;
	aCut->itsObjectsPerTile		= anObjectsPerTile;
	aCut->itsBudget				= md->itsDenseBudget;
	aCut->itsNumTiles			= theNumVisible;
	aCut->itsNumPlainTiles		= (theHoneycomb != NULL ? theHoneycomb->itsNumVisiblePlainCells : 0);
	aCut->itsNumReflectedTiles	= (theHoneycomb != NULL ? theHoneycomb->itsNumVisibleReflectedCells : 0);

	if (theHoneycomb == NULL
	 || anObjectsPerTile == 0
	 || ! DenseRowsBudgeted(md)
	 || ! (anImageWidth > 0.0) || ! (anImageHeight > 0.0))
	{
		return;
	}
	aCut->itsActive = true;

	theBudget = (double) md->itsDenseBudget;
	if (theBudget < MIN_DENSE_BUDGET)
		theBudget = MIN_DENSE_BUDGET;
	if (theBudget > MAX_DENSE_BUDGET)
		theBudget = MAX_DENSE_BUDGET;
	aCut->itsBudget = (unsigned int) theBudget;

	//	The view's sides, as MakeCullingHyperplanes() takes them, and the tiles' sizes and number.
	theSize = CharacteristicViewSize(anImageWidth, anImageHeight) * aZoomFactor;
	if ( ! (theSize > 0.0) )
		return;
	theSlopeX		= 0.5 * anImageWidth  / theSize;
	theSlopeY		= 0.5 * anImageHeight / theSize;
	theOutradius	= DirichletDomainOutradius(md->itsDirichletDomain);
	theTileRadius	= theOutradius + (anObjectReach > 0.0 ? anObjectReach : 0.0);
	theTilingRadius	= EffectiveHorizonRadius(md) + theOutradius;
	theDensity		= (md->itsSpaceType == SpaceSpherical ?
						theHoneycomb->itsNumCells / (2.0 * PI * PI) :	//	every tile, in the 3-sphere's volume 2π²
						md->itsTilesPerUnitVolume);
	theNumTiles		= DENSE_BUDGET_AIM * theBudget / anObjectsPerTile;

	//	The depth, worked out again only when its inputs change.
	theMemo = &md->itsDenseDepthMemo;
	if ( ! theMemo->itsValid
	 || theMemo->itsSpaceType			!= md->itsSpaceType
	 || theMemo->itsTilesPerUnitVolume	!= theDensity
	 || theMemo->itsSlopeX				!= theSlopeX
	 || theMemo->itsSlopeY				!= theSlopeY
	 || theMemo->itsTileRadius			!= theTileRadius
	 || theMemo->itsTilingRadius		!= theTilingRadius
	 || theMemo->itsNumTiles			!= theNumTiles)
	{
		theMemo->itsValid				= true;
		theMemo->itsSpaceType			= md->itsSpaceType;
		theMemo->itsTilesPerUnitVolume	= theDensity;
		theMemo->itsSlopeX				= theSlopeX;
		theMemo->itsSlopeY				= theSlopeY;
		theMemo->itsTileRadius			= theTileRadius;
		theMemo->itsTilingRadius		= theTilingRadius;
		theMemo->itsNumTiles			= theNumTiles;
		theMemo->itsDepth				= DenseRowsDepth(md->itsSpaceType, theDensity, theSlopeX, theSlopeY,
											theTileRadius, theTilingRadius, theNumTiles);
	}
	theDepth = theMemo->itsDepth;

	//	The nearest tiles within the depth, and never more than the budget allows.
	theLimit	= (unsigned int) floor(theBudget / anObjectsPerTile);
	theNumNear	= 0;
	while (theNumNear < theNumVisible
		&& theNumNear < theLimit
		&& theHoneycomb->itsVisibleCells[theNumNear]->itsDistanceCameraToCellCenter <= theDepth)
	{
		theNumNear++;
	}
	aCut->itsLimitReached = (theNumNear == theLimit
						  && theNumNear < theNumVisible
						  && theHoneycomb->itsVisibleCells[theNumNear]->itsDistanceCameraToCellCenter <= theDepth);

	theNumPlain = 0;
	for (i = 0; i < theNumNear; i++)
		if (theHoneycomb->itsVisibleCells[i]->itsMatrix.itsParity == aViewParity)
			theNumPlain++;

	aCut->itsCut				= (theNumNear < theNumVisible);
	aCut->itsAimDepth			= theDepth;
	aCut->itsDepth				= (aCut->itsLimitReached ?
									(theNumNear > 0 ? theHoneycomb->itsVisibleCells[theNumNear - 1]->itsDistanceCameraToCellCenter : 0.0) :
									theDepth);
	aCut->itsNumTiles			= theNumNear;
	aCut->itsNumPlainTiles		= theNumPlain;
	aCut->itsNumReflectedTiles	= theNumNear - theNumPlain;
}

static void ShareSeveralSettings(
	ModelData	*md)
{
	//	Added November 2026 (version 6.0.1):  every row of several per tile
	//	gets ObjectSlotSeveral's settings for the points.  (Version 6.1:  every row
	//	that shares the points;  the first row always does.)
	unsigned int	s;

	md->itsObjects[ObjectSlotSeveral].itsOwnPoints = false;
	for (s = ObjectSlotSeveral + 1; s < ObjectSlotSeveral + MAX_SEVERAL_KINDS; s++)
	{
		if ( ! SharesPoints(md, (ObjectSlot) s) )
			continue;
		md->itsObjects[s].itsEvenlySpread		= md->itsObjects[ObjectSlotSeveral].itsEvenlySpread;
		md->itsObjects[s].itsDifferentPerTile	= md->itsObjects[ObjectSlotSeveral].itsDifferentPerTile;
		md->itsObjects[s].itsSeed				= md->itsObjects[ObjectSlotSeveral].itsSeed;
	}
}

static void FitSeveralCounts(
	ModelData	*md)
{
	//	Added November 2026 (version 6.0.1):  at most MAX_SCATTERED_OBJECTS in all,
	//	taken from the last rows, each keeping at least one.  (Version 6.1:  in all among
	//	the rows that share the points;  a row with points of its own has that many of its own.)
	//	(Version 6.3:  the counts kept, at most MAX_DENSE_OBJECTS;  the views fit them to their own
	//	limit when they draw them, in the same way;  see SeveralCount().)
	unsigned int	theCounts[MAX_SEVERAL_KINDS],
					r;

	FitCounts(md, MAX_DENSE_OBJECTS, theCounts);
	for (r = 0; r < MAX_SEVERAL_KINDS; r++)
		md->itsObjects[ObjectSlotSeveral + r].itsCount = theCounts[r];
}

void FitSeveralKinds(
	ModelData	*md)
{
	//	Added November 2026 (version 6.0.1):  after settings have been written directly
	//	(see WriteModelSettings() in the window controller):  the number of rows within range,
	//	the rows beyond it hidden, at most MAX_SCATTERED_OBJECTS objects in all (version 6.3:
	//	MAX_DENSE_OBJECTS;  see FitSeveralCounts()), and the points' settings shared.
	//	The caller refreshes the points (RefreshAllScatterPoints()).
	unsigned int	s;

	md->itsNumSeveralKinds = SeveralKindsPresent(md);
	md->itsObjects[ObjectSlotSeveral].itsOwnPoints = false;	//	version 6.1
	for (s = ObjectSlotSeveral + md->itsNumSeveralKinds; s < ObjectSlotSeveral + MAX_SEVERAL_KINDS; s++)
		md->itsObjects[s].itsShown = false;
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + MAX_SEVERAL_KINDS; s++)
		md->itsObjects[s].itsLocation = ObjectsScattered;
	FitSeveralCounts(md);
	ShareSeveralSettings(md);
}

static void RefreshSeveralPoints(
	ModelData	*md,
	bool		anAlwaysFlag)	//	refresh the shared points even if they're as many as needed?
{
	//	Added December 2026 (version 6.1):  the points the rows of several per tile share,
	//	and those of each row that has its own, when they aren't as many as the rows may show.
	unsigned int	s;

	if (anAlwaysFlag || md->itsNumScatterPoints[ObjectSlotSeveral] != SeveralCapTotal(md))
		RefreshScatterPoints(md, ObjectSlotSeveral);
	for (s = ObjectSlotSeveral + 1; s < ObjectSlotSeveral + SeveralKindsPresent(md); s++)
		if ( ! SharesPoints(md, (ObjectSlot) s)
		 && (md->itsNumScatterPoints[s] != SeveralCap(md, (ObjectSlot) s)
		  || md->itsScatterPoolSize[s] != SCATTER_POOL_SIZE) )
		{
			RefreshScatterPoints(md, (ObjectSlot) s);
		}
}

void SetNumSeveralKinds(
	ModelData		*md,
	unsigned int	aNumKinds)
{
	//	Added November 2026 (version 6.0.1):  rows beyond the new number are hidden.
	md->itsNumSeveralKinds = (aNumKinds < 1 ? 1 : (aNumKinds > MAX_SEVERAL_KINDS ? MAX_SEVERAL_KINDS : aNumKinds));
	FitSeveralKinds(md);
	RefreshSeveralPoints(md, true);
	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;
}

bool AddSeveralKind(
	ModelData	*md)
{
	//	Added November 2026 (version 6.0.1):  one more row, shown, with the kind it had
	//	(see SetUpObjectSettings()) unless an earlier row has that kind, in which case the first
	//	kind no row has, and as many objects as it had (at most what's left).
	//	Version 6.1:  up to 8 rows.  The new row takes the first row's fill settings (see
	//	ObjectSettings), and points of its own when the shared ones are all taken.
	ObjectSlot		theSlot;
	unsigned int	theRoom,
					i,
					s;
	bool			theKindUsed;
	ObjectSettings	*theRow,
					*theFirstRow;

	if (SeveralKindsPresent(md) >= MAX_SEVERAL_KINDS)
		return false;
	theSlot		= (ObjectSlot)(ObjectSlotSeveral + SeveralKindsPresent(md));
	theRow		= &md->itsObjects[theSlot];
	theFirstRow	= &md->itsObjects[ObjectSlotSeveral];

	//	the fill, as the first row's
	theRow->itsFillPercent		= theFirstRow->itsFillPercent;
	theRow->itsFillFarPercent	= theFirstRow->itsFillFarPercent;
	theRow->itsFillDistance		= theFirstRow->itsFillDistance;
	theRow->itsFillEvenlyFlag	= theFirstRow->itsFillEvenlyFlag;
	theRow->itsFillTrend		= theFirstRow->itsFillTrend;
	theRow->itsFillTiles		= (theFirstRow->itsFillTiles == FILL_TILES_OWN ? (int) ObjectSlotSeveral : theFirstRow->itsFillTiles);
	theRow->itsCountTrend		= theFirstRow->itsCountTrend;
	theRow->itsCountFarFactor	= theFirstRow->itsCountFarFactor;
	theRow->itsCountDistance	= theFirstRow->itsCountDistance;
	theRow->itsCountScatter		= theFirstRow->itsCountScatter;

	//	the points (version 6.3:  points of its own when the shared ones hold MAX_SCATTERED_OBJECTS,
	//	as before, so that the row shows its count outside the de Sitter view too, and at most
	//	what the view's limit leaves;  version 6.3.12:  every view allows MAX_DENSE_OBJECTS, and
	//	the rule stays as it was)
	theRow->itsOwnPoints = (SeveralTotal(md) >= MAX_SCATTERED_OBJECTS);
	theRoom = (theRow->itsOwnPoints ? SeveralLimit(md) : SeveralLimit(md) - SeveralTotal(md));
	if (theRow->itsOwnPoints)
	{
		theRow->itsEvenlySpread		= theFirstRow->itsEvenlySpread;
		theRow->itsDifferentPerTile	= theFirstRow->itsDifferentPerTile;
		theRow->itsSeed				= theFirstRow->itsSeed + 7919u * (unsigned int)(theSlot - ObjectSlotSeveral);
	}

	//	the kind
	theKindUsed	= ! IsObjectType(theRow->itsKind);
	for (s = ObjectSlotSeveral; s < (unsigned int) theSlot; s++)
		if (md->itsObjects[s].itsKind == theRow->itsKind)
			theKindUsed = true;
	for (i = 0; i < BUFFER_LENGTH(gObjectTypes) && theKindUsed; i++)
	{
		theKindUsed = false;
		for (s = ObjectSlotSeveral; s < (unsigned int) theSlot; s++)
			if (md->itsObjects[s].itsKind == gObjectTypes[i])
				theKindUsed = true;
		if ( ! theKindUsed )
		{
			theRow->itsKind = gObjectTypes[i];
			break;
		}
	}
	if ( ! IsObjectType(theRow->itsKind) )
		theRow->itsKind = CenterpieceGalaxy;
	if (theRow->itsCount < 1)
		theRow->itsCount = 1;
	if (theRow->itsCount > theRoom)
		theRow->itsCount = theRoom;
	theRow->itsShown = true;
	md->itsNumSeveralKinds = SeveralKindsPresent(md) + 1;
	ShareSeveralSettings(md);
	FitTileFillSettings(md);
	RefreshSeveralPoints(md, true);
	RefreshVariety(md, theSlot);	//	version 6.1:  the row keeps the variety it had
	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;

	return true;
}

bool RemoveSeveralKind(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Added November 2026 (version 6.0.1):  the rows after aSlot move up one;
	//	the points' settings stay those of the first row.  (Version 6.1:  the rows that took
	//	their tiles from aSlot's numbers take the shared ones, and those that took them from
	//	a row that moved follow it.)
	ObjectSettings	theFirstRow;
	unsigned int	theNumKinds,
					s;
	int				t;

	theNumKinds = SeveralKindsPresent(md);
	if (theNumKinds < 2 || ! IsSeveralSlot(aSlot) || (unsigned int) aSlot >= ObjectSlotSeveral + theNumKinds)
		return false;
	theFirstRow = md->itsObjects[ObjectSlotSeveral];
	for (s = aSlot; s + 1 < ObjectSlotSeveral + theNumKinds; s++)
		md->itsObjects[s] = md->itsObjects[s + 1];
	md->itsObjects[ObjectSlotSeveral + theNumKinds - 1].itsShown = false;
	md->itsObjects[ObjectSlotSeveral].itsEvenlySpread		= theFirstRow.itsEvenlySpread;
	md->itsObjects[ObjectSlotSeveral].itsDifferentPerTile	= theFirstRow.itsDifferentPerTile;
	md->itsObjects[ObjectSlotSeveral].itsSeed				= theFirstRow.itsSeed;
	md->itsObjects[ObjectSlotSeveral].itsOwnPoints			= false;
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + MAX_SEVERAL_KINDS; s++)
		md->itsObjects[s].itsLocation = ObjectsScattered;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		t = md->itsObjects[s].itsFillTiles;
		if (t == (int) aSlot)
			md->itsObjects[s].itsFillTiles = FILL_TILES_SHARED;
		else if (t > (int) aSlot && t < (int)(ObjectSlotSeveral + theNumKinds))
			md->itsObjects[s].itsFillTiles = t - 1;
	}
	md->itsNumSeveralKinds = theNumKinds - 1;
	ShareSeveralSettings(md);
	FitSeveralCounts(md);
	FitTileFillSettings(md);
	for (s = ObjectSlotSeveral + 1; s < ObjectSlotSeveral + MAX_SEVERAL_KINDS; s++)
		md->itsNumScatterPoints[s] = md->itsScatterPoolSize[s] = 0;	//	the rows' own points moved with them
	RefreshSeveralPoints(md, true);
	RefreshAllVariety(md);	//	version 6.1:  the rows moved with their variety, drawn again for their new places
	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;

	return true;
}

void SetOwnPoints(
	ModelData	*md,
	ObjectSlot	aSlot,
	bool		anOwnFlag)
{
	//	Added December 2026 (version 6.1):  a row of several per tile after the first takes
	//	points of its own, starting from the shared points' settings with a seed of its own,
	//	or goes back to the shared points, with at most as many objects as the other rows leave.
	ObjectSettings	*theRow;

	if ( ! IsSeveralSlot(aSlot) || aSlot == ObjectSlotSeveral)
		return;
	theRow = &md->itsObjects[aSlot];
	if (theRow->itsOwnPoints == anOwnFlag)
		return;
	if (anOwnFlag)
	{
		theRow->itsOwnPoints		= true;
		theRow->itsEvenlySpread		= md->itsObjects[ObjectSlotSeveral].itsEvenlySpread;
		theRow->itsDifferentPerTile	= md->itsObjects[ObjectSlotSeveral].itsDifferentPerTile;
		theRow->itsSeed				= md->itsObjects[ObjectSlotSeveral].itsSeed + 7919u * (unsigned int)(aSlot - ObjectSlotSeveral);
	}
	else
	{
		theRow->itsOwnPoints = false;
		if (theRow->itsCount > SeveralRoom(md, aSlot))
			theRow->itsCount = SeveralRoom(md, aSlot);
		md->itsNumScatterPoints[aSlot]	= 0;
		md->itsScatterPoolSize[aSlot]	= 0;
	}
	ShareSeveralSettings(md);
	RefreshSeveralPoints(md, true);
	md->itsScatterChangeCount++;
	md->itsChangeCount++;
}

void SetObjectLuminosity(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aLuminosity)
{
	//	Added November 2026 (version 6.0.1).
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	if ( ! (aLuminosity >= MIN_OBJECT_LUMINOSITY) )
		aLuminosity = MIN_OBJECT_LUMINOSITY;
	if (aLuminosity > MAX_OBJECT_LUMINOSITY)
		aLuminosity = MAX_OBJECT_LUMINOSITY;
	md->itsObjects[aSlot].itsLuminosity = aLuminosity;
	md->itsChangeCount++;
}

bool AnyLuminosityChanged(
	ModelData	*md)
{
	//	Added November 2026 (version 6.0.1):  does any object shown have a luminosity other than 1?
	//	(Then the GPU functions apply the depth cues, which carry the luminosity.)
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if (ObjectIsShown(md, (ObjectSlot) s) && fabs(md->itsObjects[s].itsLuminosity - 1.0) > 1.0e-9)
			return true;

	return false;
}

ObjectLocation SlotDrawLocation(
	ModelData	*md,
	ObjectSlot	aSlot,
	bool		aPlacementsAvailable)	//	Do the GPU functions have the placement tables?
{
	//	Added November 2026 (version 6.0.1), from the renderer's EffectiveObjectLocation() (version 5):
	//	where a frame draws a placement's objects:  at the placement, or at the tiles' centers when it
	//	isn't available (no face centers;  objects at vertices, at face centers or scattered in a space
	//	that needs its back hemisphere drawn, which those don't support;  scattered objects with the
	//	fallback GPU functions, or without their points).  The rows of several per tile share
	//	ObjectSlotSeveral's points;  with the same points in every tile, each row takes its own run.
	//	(Version 6.2:  the de Sitter view draws no back hemisphere;  see DrawsBackHemisphere().)
	ObjectSlot	theGroup;

	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return ObjectsAtCellCenters;

	switch (SlotLocation(aSlot))
	{
		case ObjectsAtFaceCenters:
			return ((md->itsNumFaceCenters > 0 && ! DrawsBackHemisphere(md)) ? ObjectsAtFaceCenters : ObjectsAtCellCenters);

		case ObjectsAtVertices:
			return (DrawsBackHemisphere(md) ? ObjectsAtCellCenters : ObjectsAtVertices);

		case ObjectsScattered:
			if (DrawsBackHemisphere(md) || ! aPlacementsAvailable)
				return ObjectsAtCellCenters;
			theGroup = (IsSeveralSlot(aSlot) ? PointsSlot(md, aSlot) : aSlot);	//	version 6.1:  a row's own points
			if (md->itsObjects[theGroup].itsDifferentPerTile ?
					(md->itsScatterPoolSize[theGroup] < SCATTER_POOL_SIZE || md->itsObjects[aSlot].itsCount == 0) :
					 md->itsNumScatterPoints[theGroup] <= SeveralCapFirst(md, aSlot))
			{
				return ObjectsAtCellCenters;
			}
			return ObjectsScattered;

		default:
			return ObjectsAtCellCenters;
	}
}

bool ObjectSlotIsOriented(
	ObjectSlot	aSlot)
{
	//	Objects at face centers and vertices turn their axis along the line
	//	from the tile's center through their point (see ObjectSettings).
	return (aSlot == ObjectSlotFace || aSlot == ObjectSlotVertex);
}

//	Added November 2026 (version 6):  the placement of an object at a face center or a vertex
//	(see ObjectSettings in CurvedSpaces-Common.h).
void ObjectAnchorPlacement(
	SpaceType		aSpaceType,
	const Vector	*aPoint,		//	in the tile's own coordinates, normalized relative to aSpaceType
	Matrix			*aPlacement)	//	output
{
	//	A rotation about the basepoint that takes the object's axis, the z-axis,
	//	to the direction of aPoint, followed by the translation from the basepoint
	//	to aPoint.  The translation moves along the line from the tile's center through
	//	aPoint, so the object's axis lies along that line.  (In the program's convention,
	//	a row vector times the rotation, then times the translation.)  For a face center,
	//	the line is perpendicular to the face, so a galaxy's disk lies in the face.
	double			d[3],
					e1[3],
					e2[3],
					theLength;
	Matrix			theRotation,
					theTranslation;
	unsigned int	i;

	theLength = sqrt(aPoint->v[0]*aPoint->v[0] + aPoint->v[1]*aPoint->v[1] + aPoint->v[2]*aPoint->v[2]);
	MatrixIdentity(&theRotation);
	if (theLength > 1.0e-12)
	{
		for (i = 0; i < 3; i++)
			d[i] = aPoint->v[i] / theLength;

		//	e1 = (y-axis × d) normalized, or the x-axis if d lies along the y-axis;  e2 = d × e1.
		e1[0] =  d[2];
		e1[1] =  0.0;
		e1[2] = -d[0];
		theLength = sqrt(e1[0]*e1[0] + e1[2]*e1[2]);
		if (theLength > 1.0e-9)
		{
			e1[0] /= theLength;
			e1[2] /= theLength;
		}
		else
		{
			e1[0] = 1.0;
			e1[1] = 0.0;
			e1[2] = 0.0;
		}
		e2[0] = d[1]*e1[2] - d[2]*e1[1];
		e2[1] = d[2]*e1[0] - d[0]*e1[2];
		e2[2] = d[0]*e1[1] - d[1]*e1[0];

		for (i = 0; i < 3; i++)
		{
			theRotation.m[0][i] = e1[i];
			theRotation.m[1][i] = e2[i];
			theRotation.m[2][i] = d[i];
		}
	}
	theRotation.itsParity = ImagePositive;

	MatrixTranslationToPoint(&theTranslation, aSpaceType, aPoint);
	MatrixProduct(&theRotation, &theTranslation, aPlacement);
}

static double DotScaledRadius(
	double		aRadius,	//	a distance from the object's center, in the projective model
	double		aScale,
	SpaceType	aSpaceType)
{
	//	Where the renderer's ScaleCenterpieceVertex() takes a point at aRadius from the center.
	if (aScale == 1.0)
		return aRadius;
	switch (aSpaceType)
	{
		case SpaceHyperbolic:
			return tanh(aScale * atanh(fmin(aRadius, 0.999999)));
		case SpaceSpherical:
			return tan(fmin(aScale * atan(aRadius), 0.49 * PI));
		default:
			return aScale * aRadius;
	}
}

//	Added December 2026 (version 6.3.9):  the steady dots (see "The steady dots"
//	in CurvedSpacesGPUFunctions.metal).
void DotFrameAndRadius(
	CenterpieceType	aKind,
	double			aScale,				//	the size slider's factor (see ScaleCenterpieceVertex() in the renderer)
	SpaceType		aSpaceType,
	const double	anOrientation[4][4],	//	the turn that the renderer gives the object's mesh
	float			aDotFrame[9],		//	output:  the object's own axes in the tile, scaled (see ObjectPlacementData)
	float			*aDotRadius)		//	output:  the distance to its farthest point, in its own units so scaled
{
	//	The renderer turns each vertex of the object's mesh (a row vector times anOrientation)
	//	after ScaleCenterpieceVertex() has scaled its distance from the center, which isn't
	//	quite a uniform scaling in a curved space.  The dot takes a uniform scaling, the one
	//	that the image's light comes from:  the ratio at a typical distance from the center
	//	(DOT_GYROSCOPE_SCALE_RADIUS for the gyroscope, whose light comes mostly from its middle,
	//	otherwise its farthest point).  The farthest point is then at aDotRadius in its own units,
	//	so that the image's edge, and the depth that the dot takes, are right.
	double			theScaleRadius,
					theFarthest,
					theFactor;
	unsigned int	i,
					j;

	switch (aKind)
	{
		case CenterpieceEarth:
			theScaleRadius	= DOT_EARTH_RADIUS;
			theFarthest		= DOT_EARTH_RADIUS;
			break;

		case CenterpieceGyroscope:
			theScaleRadius	= DOT_GYROSCOPE_SCALE_RADIUS;
			theFarthest		= DOT_GYROSCOPE_RADIUS;
			break;

		case CenterpieceGalaxy:
		case CenterpieceIrregularGalaxy:
			theScaleRadius	= DOT_GALAXY_RADIUS;
			theFarthest		= DOT_GALAXY_RADIUS;
			break;

		default:	//	the glows take their own sizes, and the other kinds have no dots
			theScaleRadius	= 0.0;
			theFarthest		= 0.0;
			break;
	}

	theFactor = (theScaleRadius > 0.0 ? DotScaledRadius(theScaleRadius, aScale, aSpaceType) / theScaleRadius : aScale);
	if ( ! (theFactor > 0.0) )
		theFactor = 1.0;

	//	The object's axis i is row i of anOrientation, the columns of the GPU functions' 3 x 3 matrix.
	for (i = 0; i < 3; i++)
		for (j = 0; j < 3; j++)
			aDotFrame[3*i + j] = (float) (theFactor * anOrientation[i][j]);
	*aDotRadius = (float) (DotScaledRadius(theFarthest, aScale, aSpaceType) / theFactor);
}

void SetUpObjectSettings(
	ModelData	*md)
{
	//	The tile centers show the kind in itsCenterpieceType (if any), as Weeks' program does;
	//	the other placements are off, each with its own kind ready.
	static const CenterpieceType	theKinds[NUM_OBJECT_SLOTS] =
									{
										CenterpieceEarth,				//	tile centers
										CenterpieceGalaxy,				//	face centers
										CenterpieceEllipticalGalaxy,	//	vertices
										CenterpieceGalaxy,				//	several per tile
										CenterpieceQuasar,				//	version 6.0.1:  the second kind several per tile,
										CenterpieceEllipticalGalaxy,	//		the third
										CenterpiecePointSource,			//		and the fourth (see AddSeveralKind())
										CenterpieceGalaxyCluster,		//	version 6.1:  the fifth to the eighth
										CenterpieceGalaxy,
										CenterpieceEllipticalGalaxy,
										CenterpieceQuasar
									};
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		md->itsObjects[s].itsShown				= false;
		md->itsObjects[s].itsKind				= theKinds[s];
		md->itsObjects[s].itsLocation			= SlotLocation((ObjectSlot) s);
		md->itsObjects[s].itsCount				= (s > ObjectSlotSeveral ? 4 : 10);	//	version 6.0.1:  4 in the added rows
		md->itsObjects[s].itsEvenlySpread		= false;
		md->itsObjects[s].itsDifferentPerTile	= false;
		md->itsObjects[s].itsScale				= md->itsCenterpieceScale;
		md->itsObjects[s].itsSeed				= (s > ObjectSlotSeveral ? ObjectSlotSeveral : s);	//	version 6.0.1:  shared
		md->itsObjects[s].itsLuminosity			= 1.0;											//	version 6.0.1
		SetUpRowFillSettings(&md->itsObjects[s]);										//	version 6.1
		SetUpRowVarietySettings(&md->itsObjects[s], (ObjectSlot) s);					//	version 6.1
		md->itsNumScatterPoints[s]				= 0;
		md->itsScatterPoolSize[s]				= 0;
	}
	if (IsObjectType(md->itsCenterpieceType))
	{
		md->itsObjects[ObjectSlotCenter].itsKind	= md->itsCenterpieceType;
		md->itsObjects[ObjectSlotCenter].itsShown	= true;
	}
	md->itsScatterChangeCount	= 0;
	md->itsNumSeveralKinds		= 1;	//	version 6.0.1
	md->itsVarietyChangeCount	= 0;	//	version 6.1:  no variety
	RefreshAllVariety(md);
}

bool ObjectIsShown(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	return ((unsigned int) aSlot < NUM_OBJECT_SLOTS
		 && md->itsObjects[aSlot].itsShown
		 && IsObjectType(md->itsObjects[aSlot].itsKind));
}

bool KindIsShown(
	ModelData		*md,
	CenterpieceType	aKind)
{
	//	Is aKind shown in any placement?  (Added November 2026, version 6.)
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if (ObjectIsShown(md, (ObjectSlot) s) && md->itsObjects[s].itsKind == aKind)
			return true;

	return false;
}

bool AnyObjectShown(
	ModelData	*md)
{
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if (ObjectIsShown(md, (ObjectSlot) s))
			return true;

	return false;
}

bool AnyObjectsAtVertices(
	ModelData	*md)
{
	return ObjectIsShown(md, ObjectSlotVertex);
}

void SyncLegacyCenterpiece(
	ModelData	*md)
{
	//	itsCenterpieceType, itsObjectLocation and itsCenterpieceScale describe
	//	the first placement shown, for the code that expects a single centerpiece.
	unsigned int	s;

	md->itsCenterpieceType = CenterpieceNone;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if (ObjectIsShown(md, (ObjectSlot) s))
		{
			md->itsCenterpieceType	= md->itsObjects[s].itsKind;
			md->itsObjectLocation	= md->itsObjects[s].itsLocation;
			md->itsCenterpieceScale	= md->itsObjects[s].itsScale;
			break;
		}
}

static void DoObjectPlacementWork(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Objects at the vertices of an orbifold need to know which tile carries
	//	the object at each shared vertex (for a manifold RefreshVertexOwnership()
	//	returns at once), and scattered objects need their points.
	if (aSlot == ObjectSlotVertex
	 && ObjectIsShown(md, aSlot)
	 && md->itsVertexOwnership == NULL)
	{
		//	Added November 2026 (version 5):  the ownership goes with the full tiling,
		//	so the automatic deep build's horn, if installed, gives way first.
		RestoreFullTiling(md);
		if (md->itsVertexOwnership == NULL)
			RefreshVertexOwnership(md);
	}
	if (IsSeveralSlot(aSlot))	//	version 6.0.1:  the points all the rows share
		RefreshSeveralPoints(md, false);	//	(version 6.1:  and each row's own;  see SeveralCap())
}

void SetObjectShown(
	ModelData	*md,
	ObjectSlot	aSlot,
	bool		aShownFlag)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsShown = aShownFlag;
	DoObjectPlacementWork(md, aSlot);
	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;
}

void SetObjectKind(
	ModelData		*md,
	ObjectSlot		aSlot,
	CenterpieceType	aKind)
{
	//	Added November 2026 (version 6).
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS || ! IsObjectType(aKind))
		return;
	md->itsObjects[aSlot].itsKind = aKind;
	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;
}

void SetObjectCount(
	ModelData		*md,
	ObjectSlot		aSlot,
	unsigned int	aCount)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	if (aCount < 1)
		aCount = 1;
	if (aCount > SeveralRoom(md, aSlot))	//	version 6.0.1:  what the other rows leave
		aCount = SeveralRoom(md, aSlot);
	md->itsObjects[aSlot].itsCount = aCount;
	RefreshScatterPoints(md, aSlot);
	md->itsChangeCount++;
}

void SetObjectEvenlySpread(
	ModelData	*md,
	ObjectSlot	aSlot,
	bool		anEvenlySpreadFlag)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	if (IsSeveralSlot(aSlot))	//	version 6.0.1:  shared by the rows (version 6.1:  unless the row has its own points)
		aSlot = PointsSlot(md, aSlot);
	md->itsObjects[aSlot].itsEvenlySpread = anEvenlySpreadFlag;
	ShareSeveralSettings(md);
	RefreshScatterPoints(md, aSlot);
	md->itsChangeCount++;
}

void SetObjectDifferentPerTile(
	ModelData	*md,
	ObjectSlot	aSlot,
	bool		aDifferentFlag)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	if (IsSeveralSlot(aSlot))	//	version 6.0.1:  shared by the rows (version 6.1:  unless the row has its own points)
		aSlot = PointsSlot(md, aSlot);
	md->itsObjects[aSlot].itsDifferentPerTile = aDifferentFlag;
	ShareSeveralSettings(md);
	md->itsScatterChangeCount++;
	md->itsChangeCount++;
}

void SetObjectScale(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aScale)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	if ( ! (aScale >= 0.125) )
		aScale = 0.125;
	if (aScale > 8.0)
		aScale = 8.0;
	md->itsObjects[aSlot].itsScale = aScale;
	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;
}

void SetObjectSeed(
	ModelData		*md,
	ObjectSlot		aSlot,
	unsigned int	aSeed)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	if (IsSeveralSlot(aSlot))	//	version 6.0.1:  shared by the rows (version 6.1:  unless the row has its own points)
		aSlot = PointsSlot(md, aSlot);
	md->itsObjects[aSlot].itsSeed = aSeed;
	ShareSeveralSettings(md);
	RefreshScatterPoints(md, aSlot);
	md->itsChangeCount++;
}

ErrorText RefreshScatterPoints(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	The points of the Dirichlet domain for a placement's scattered objects:
	//	itsCount points, random or evenly spread, and the pool of random points
	//	from which each tile draws its own when itsDifferentPerTile is set.
	ErrorText	theErrorMessage;

	unsigned int	theCount;

	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return NULL;

	//	Version 6.0.1:  the rows of several per tile share ObjectSlotSeveral's points,
	//	as many as all their counts together.  (Version 6.1:  as many as the most that
	//	the rows may show in a tile, more than their counts when the counts vary from
	//	tile to tile;  see SeveralCap().)
	if (IsSeveralSlot(aSlot) && SharesPoints(md, aSlot))
	{
		aSlot		= ObjectSlotSeveral;
		theCount	= SeveralCapTotal(md);
	}
	else if (IsSeveralSlot(aSlot))	//	version 6.1:  a row with points of its own
		theCount	= SeveralCap(md, aSlot);
	else
		theCount	= md->itsObjects[aSlot].itsCount;

	md->itsNumScatterPoints[aSlot]	= 0;
	md->itsScatterPoolSize[aSlot]	= 0;
	md->itsScatterChangeCount++;
	md->itsChangeCount++;

	if (md->itsSpaceType != SpaceSpherical
	 && md->itsSpaceType != SpaceFlat
	 && md->itsSpaceType != SpaceHyperbolic)
	{
		return NULL;	//	no space yet
	}

	theErrorMessage = MakeScatterPoints(md->itsDirichletDomain, md->itsSpaceType,
						theCount, md->itsObjects[aSlot].itsEvenlySpread,
						md->itsObjects[aSlot].itsSeed, md->itsScatterPoints[aSlot]);
	if (theErrorMessage != NULL)
		return theErrorMessage;
	md->itsNumScatterPoints[aSlot] = theCount;

	theErrorMessage = MakeScatterPoints(md->itsDirichletDomain, md->itsSpaceType,
						SCATTER_POOL_SIZE, false,
						md->itsObjects[aSlot].itsSeed ^ 0x2545F491u, md->itsScatterPool[aSlot]);
	if (theErrorMessage != NULL)
		return theErrorMessage;
	md->itsScatterPoolSize[aSlot] = SCATTER_POOL_SIZE;

	return NULL;
}

ErrorText RefreshAllScatterPoints(
	ModelData	*md)
{
	//	After a new space is loaded:  forget the old points,
	//	and make the new ones that several per tile needs.
	ErrorText		theErrorMessage	= NULL;
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		md->itsNumScatterPoints[s]	= 0;
		md->itsScatterPoolSize[s]	= 0;
	}
	theErrorMessage = RefreshScatterPoints(md, ObjectSlotSeveral);
	for (s = ObjectSlotSeveral + 1; s < ObjectSlotSeveral + SeveralKindsPresent(md) && theErrorMessage == NULL; s++)
		if ( ! SharesPoints(md, (ObjectSlot) s) )	//	version 6.1:  the rows' own points
			theErrorMessage = RefreshScatterPoints(md, (ObjectSlot) s);
	md->itsScatterChangeCount++;

	return theErrorMessage;
}


//	Added December 2026 (version 6.1):  some tiles filled and the others empty, and the number
//	of each kind several per tile varying from tile to tile, each row of objects (ObjectSlot)
//	with its own settings.  The functions below give the fraction filled and the factors for
//	the numbers;  RefreshTileFill() in CurvedSpacesDirichlet.c applies them to the tiles.
//
//	A trend runs from its value at d = 0 to its far value at d = D, linearly or exponentially
//	in the distance d from the start, and keeps the far value beyond D.  An exponential trend
//	can't start or end at 0, so there a fill of 0% counts as FILL_EXPONENTIAL_FLOOR and a factor
//	of 0 as COUNT_EXPONENTIAL_FLOOR.
//
//	The scatter multiplies a tile's numbers by a factor of mean 1, either uniform from 0 to 2
//	or exponential, cut off where 1% of the exponential distribution remains (at 4.6 times its
//	scale) and divided by the mean of what remains, so that the factor ranges from 0 to 4.83.
//	Each row of several per tile may show up to SeveralCap() objects in a tile:  its count times
//	the largest trend factor and scatter factor, at most MAX_SCATTERED_OBJECTS for all the rows
//	that share the points (the counts themselves always fit;  the rows share what room is left),
//	or for a row with points of its own, MAX_SCATTERED_OBJECTS.  (Version 6.3:  MAX_DENSE_OBJECTS
//	instead in the de Sitter view of a hyperbolic space, once a row's count, or the counts
//	of the rows that share the points together, exceed MAX_SCATTERED_OBJECTS;  see SeveralDrawLimit().)

#define FILL_EXPONENTIAL_FLOOR		1.0e-4
#define COUNT_EXPONENTIAL_FLOOR		(1.0 / 64.0)
#define SCATTER_EXPONENTIAL_CUT		4.6
#define DEFAULT_FILL_FAR_PERCENT	10.0
#define DEFAULT_FILL_DISTANCE		4.0
#define DEFAULT_COUNT_FAR_FACTOR	0.25

static double ClampFillValue(
	double	aValue,
	double	aMin,
	double	aMax)
{
	if ( ! (aValue >= aMin) )	//	catches NaN too
		return aMin;
	if (aValue > aMax)
		return aMax;
	return aValue;
}

static void FitRowVarietySettings(ObjectSettings *aRow, ObjectSlot aSlot);	//	version 6.1, with the variety below

static void FitRowFillSettings(
	ObjectSettings	*aRow,
	ObjectSlot		aSlot)
{
	aRow->itsFillPercent	= ClampFillValue(aRow->itsFillPercent,		0.0, 100.0);
	aRow->itsFillFarPercent	= ClampFillValue(aRow->itsFillFarPercent,	0.0, 100.0);
	aRow->itsFillDistance	= ClampFillValue(aRow->itsFillDistance,		MIN_FILL_DISTANCE, MAX_FILL_DISTANCE);
	aRow->itsCountFarFactor	= ClampFillValue(aRow->itsCountFarFactor,	0.0, MAX_COUNT_FAR_FACTOR);
	aRow->itsCountDistance	= ClampFillValue(aRow->itsCountDistance,	MIN_FILL_DISTANCE, MAX_FILL_DISTANCE);
	if ((unsigned int) aRow->itsFillTrend > (unsigned int) TrendExponential)
		aRow->itsFillTrend = TrendNone;
	if ((unsigned int) aRow->itsCountTrend > (unsigned int) TrendExponential)
		aRow->itsCountTrend = TrendNone;
	if ((unsigned int) aRow->itsCountScatter > (unsigned int) ScatterExponential)
		aRow->itsCountScatter = ScatterNone;
	if (aRow->itsFillTiles != FILL_TILES_SHARED
	 && aRow->itsFillTiles != FILL_TILES_OWN
	 && (aRow->itsFillTiles < 0 || aRow->itsFillTiles >= (int) NUM_OBJECT_SLOTS || aRow->itsFillTiles == (int) aSlot))
	{
		aRow->itsFillTiles = FILL_TILES_SHARED;
	}
	if ( ! IsSeveralSlot(aSlot) || aSlot == ObjectSlotSeveral )
		aRow->itsOwnPoints = false;
}

void FitTileFillSettings(
	ModelData	*md)
{
	//	The settings within their ranges, after they've been written directly
	//	(see WriteModelSettings() in the window controller) or set up.
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		FitRowFillSettings(&md->itsObjects[s], (ObjectSlot) s);
		FitRowVarietySettings(&md->itsObjects[s], (ObjectSlot) s);	//	the variety's too
	}
}

void SetUpRowFillSettings(
	ObjectSettings	*aRow)
{
	//	Every tile filled, with the row's own number, as before version 6.1.
	aRow->itsFillPercent	= 100.0;
	aRow->itsFillEvenlyFlag	= false;
	aRow->itsFillTrend		= TrendNone;
	aRow->itsFillFarPercent	= DEFAULT_FILL_FAR_PERCENT;
	aRow->itsFillDistance	= DEFAULT_FILL_DISTANCE;
	aRow->itsFillTiles		= FILL_TILES_SHARED;
	aRow->itsCountTrend		= TrendNone;
	aRow->itsCountFarFactor	= DEFAULT_COUNT_FAR_FACTOR;
	aRow->itsCountDistance	= DEFAULT_FILL_DISTANCE;
	aRow->itsCountScatter	= ScatterNone;
	aRow->itsOwnPoints		= false;
}

void SetUpTileFillSettings(
	ModelData	*md)
{
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		SetUpRowFillSettings(&md->itsObjects[s]);
}

bool RowFillDiffersFromDefault(
	const ObjectSettings	*aRow)
{
	//	Does any of the row's fill settings differ from SetUpRowFillSettings()'s?
	ObjectSettings	theDefault;

	SetUpRowFillSettings(&theDefault);
	return aRow->itsFillPercent		!= theDefault.itsFillPercent
		|| aRow->itsFillEvenlyFlag	!= theDefault.itsFillEvenlyFlag
		|| aRow->itsFillTrend		!= theDefault.itsFillTrend
		|| aRow->itsFillFarPercent	!= theDefault.itsFillFarPercent
		|| aRow->itsFillDistance	!= theDefault.itsFillDistance
		|| aRow->itsFillTiles		!= theDefault.itsFillTiles
		|| aRow->itsCountTrend		!= theDefault.itsCountTrend
		|| aRow->itsCountFarFactor	!= theDefault.itsCountFarFactor
		|| aRow->itsCountDistance	!= theDefault.itsCountDistance
		|| aRow->itsCountScatter	!= theDefault.itsCountScatter
		|| aRow->itsOwnPoints		!= theDefault.itsOwnPoints;
}

static void TileFillSettingChanged(
	ModelData	*md)
{
	//	The rows of several per tile may now show more or fewer objects at most,
	//	and so need more or fewer points.  The tiles themselves are refreshed when next drawn
	//	(see RefreshTileFill()).
	FitTileFillSettings(md);
	RefreshSeveralPoints(md, false);
	md->itsChangeCount++;
}

void SetFillPercent(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aPercent)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsFillPercent = aPercent;
	TileFillSettingChanged(md);
}

void SetFillEvenly(
	ModelData	*md,
	ObjectSlot	aSlot,
	bool		anEvenlyFlag)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsFillEvenlyFlag = anEvenlyFlag;
	TileFillSettingChanged(md);
}

void SetFillTrend(
	ModelData		*md,
	ObjectSlot		aSlot,
	DistanceTrend	aTrend)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsFillTrend = aTrend;
	TileFillSettingChanged(md);
}

void SetFillFarPercent(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aPercent)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsFillFarPercent = aPercent;
	TileFillSettingChanged(md);
}

void SetFillDistance(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aDistance)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsFillDistance = aDistance;
	TileFillSettingChanged(md);
}

void SetFillTiles(
	ModelData	*md,
	ObjectSlot	aSlot,
	int			aTiles)		//	FILL_TILES_SHARED, FILL_TILES_OWN or another row
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsFillTiles = aTiles;
	TileFillSettingChanged(md);
}

void SetCountTrend(
	ModelData		*md,
	ObjectSlot		aSlot,
	DistanceTrend	aTrend)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsCountTrend = aTrend;
	TileFillSettingChanged(md);
}

void SetCountFarFactor(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aFactor)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsCountFarFactor = aFactor;
	TileFillSettingChanged(md);
}

void SetCountDistance(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aDistance)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsCountDistance = aDistance;
	TileFillSettingChanged(md);
}

void SetCountScatter(
	ModelData		*md,
	ObjectSlot		aSlot,
	CountScatter	aScatter)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsCountScatter = aScatter;
	TileFillSettingChanged(md);
}

bool FillVaries(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Does any tile leave out aSlot's objects?
	const ObjectSettings	*theRow;

	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return false;
	theRow = &md->itsObjects[aSlot];
	return theRow->itsFillPercent < 100.0
		|| (theRow->itsFillTrend != TrendNone && theRow->itsFillFarPercent < 100.0);
}

bool CountsVary(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Does the row of several per tile aSlot show other numbers than its count?
	const ObjectSettings	*theRow;

	if ( ! IsSeveralSlot(aSlot) )
		return false;
	theRow = &md->itsObjects[aSlot];
	return (theRow->itsCountTrend != TrendNone && theRow->itsCountFarFactor != 1.0)
		|| theRow->itsCountScatter != ScatterNone;
}

bool RowFillActive(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Is aSlot shown, and do the tiles differ in what they show of it?
	return ObjectIsShown(md, aSlot)
		&& (FillVaries(md, aSlot) || CountsVary(md, aSlot));
}

bool TileFillActive(
	ModelData	*md)
{
	//	Does any tile differ from the others in what it shows?  If not, everything
	//	is drawn as before version 6.1.
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if (RowFillActive(md, (ObjectSlot) s))
			return true;

	return false;
}

unsigned int FillGroup(
	ModelData	*md,
	ObjectSlot	aSlot,
	bool		*anEvenlyFlag)	//	output:  the even numbers rather than the random ones?  (may be NULL)
{
	//	The tile numbers that aSlot's fill uses:  group 0, the numbers that the rows with
	//	FILL_TILES_SHARED share, or group 1 + t, row t's own (FILL_TILES_OWN).  A row with
	//	the same numbers as another follows that row, to the row that settles it, and chooses
	//	its tiles as that row does, at random or evenly.  (A loop of rows each the same as
	//	the next counts as shared.)
	unsigned int	s,
					n;
	int				t;

	s = (unsigned int) aSlot;
	for (n = 0; n <= NUM_OBJECT_SLOTS && s < NUM_OBJECT_SLOTS; n++)
	{
		t = md->itsObjects[s].itsFillTiles;
		if (t == FILL_TILES_OWN)
		{
			if (anEvenlyFlag != NULL)
				*anEvenlyFlag = md->itsObjects[s].itsFillEvenlyFlag;
			return 1 + s;
		}
		if (t < 0 || t >= (int) NUM_OBJECT_SLOTS || t == (int) s)
		{
			if (anEvenlyFlag != NULL)
				*anEvenlyFlag = md->itsObjects[s].itsFillEvenlyFlag;
			return 0;
		}
		s = (unsigned int) t;
	}

	if (anEvenlyFlag != NULL)
		*anEvenlyFlag = ((unsigned int) aSlot < NUM_OBJECT_SLOTS ? md->itsObjects[aSlot].itsFillEvenlyFlag : false);
	return 0;
}

static double TrendValue(
	DistanceTrend	aTrend,
	double			aNearValue,		//	at d = 0
	double			aFarValue,		//	at d = aReach and beyond
	double			aReach,
	double			aFloor,			//	for the exponential trend
	double			aDistance)
{
	double	t;

	if (aTrend == TrendNone || ! (aReach > 0.0))
		return aNearValue;

	t = aDistance / aReach;
	if ( ! (t > 0.0) )
		t = 0.0;
	if (t > 1.0)
		t = 1.0;

	if (aTrend == TrendLinear)
		return aNearValue + (aFarValue - aNearValue) * t;

	if (aNearValue <= 0.0 && aFarValue <= 0.0)
		return 0.0;
	aNearValue	= fmax(aNearValue, aFloor);
	aFarValue	= fmax(aFarValue,  aFloor);
	return aNearValue * pow(aFarValue / aNearValue, t);
}

double FillFraction(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aDistance)	//	from the start
{
	//	The fraction of the tiles that show aSlot's objects at aDistance from the start.
	const ObjectSettings	*theRow;

	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return 1.0;
	theRow = &md->itsObjects[aSlot];
	return TrendValue(theRow->itsFillTrend, 0.01 * theRow->itsFillPercent, 0.01 * theRow->itsFillFarPercent,
						theRow->itsFillDistance, FILL_EXPONENTIAL_FLOOR, aDistance);
}

double CountTrendFactor(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aDistance)	//	from the start
{
	//	The factor for the row's numbers several per tile at aDistance from the start.
	const ObjectSettings	*theRow;

	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return 1.0;
	theRow = &md->itsObjects[aSlot];
	return TrendValue(theRow->itsCountTrend, 1.0, theRow->itsCountFarFactor,
						theRow->itsCountDistance, COUNT_EXPONENTIAL_FLOOR, aDistance);
}

static double ExponentialScatterMean(void)
{
	//	The mean of the exponential distribution (scale 1) cut off at SCATTER_EXPONENTIAL_CUT.
	return 1.0 - SCATTER_EXPONENTIAL_CUT * exp(-SCATTER_EXPONENTIAL_CUT) / (1.0 - exp(-SCATTER_EXPONENTIAL_CUT));
}

double CountScatterFactor(
	CountScatter	aScatter,
	double			aUniform)	//	uniform in [0, 1)
{
	//	A tile's scatter factor, of mean 1, from a uniform random number.
	switch (aScatter)
	{
		case ScatterUniform:
			return 2.0 * aUniform;

		case ScatterExponential:
			//	the inverse of the cut-off distribution function, divided by the mean
			return - log1p( - aUniform * (1.0 - exp(-SCATTER_EXPONENTIAL_CUT)) ) / ExponentialScatterMean();

		default:
			return 1.0;
	}
}

double CountScatterMax(
	CountScatter	aScatter)
{
	//	The largest scatter factor.
	switch (aScatter)
	{
		case ScatterUniform:		return 2.0;
		case ScatterExponential:	return SCATTER_EXPONENTIAL_CUT / ExponentialScatterMean();
		default:					return 1.0;
	}
}

static unsigned int RowCapWanted(
	ModelData		*md,
	ObjectSlot		aSlot,
	unsigned int	aCount,
	unsigned int	aLimit)		//	version 6.3:  SeveralLimit()
{
	//	The most aSlot's row would show in a tile, without limit:  its count times
	//	the largest trend and scatter factors, rounded up (at most twice aLimit).
	const ObjectSettings	*theRow;
	double					theFactor,
							theWanted;

	if ( ! CountsVary(md, aSlot) )
		return aCount;
	theRow		= &md->itsObjects[aSlot];
	theFactor	= CountScatterMax(theRow->itsCountScatter);
	if (theRow->itsCountTrend != TrendNone && theRow->itsCountFarFactor > 1.0)
		theFactor *= theRow->itsCountFarFactor;
	theWanted = ceil(aCount * theFactor - 1.0e-9);
	if (theWanted < (double) aCount)
		return aCount;
	if (theWanted > 2.0 * aLimit)
		return 2 * aLimit;
	return (unsigned int) theWanted;
}

static void SeveralCaps(
	ModelData		*md,
	unsigned int	someCaps[MAX_SEVERAL_KINDS])	//	output, for the rows present (their counts beyond)
{
	unsigned int	theNumRows,
					theLimit,
					theCounts[MAX_SEVERAL_KINDS],
					theExtras[MAX_SEVERAL_KINDS],
					theTotal,
					theExtraTotal,
					theRoom,
					theGiven,
					theBest,
					r;
	double			theShares[MAX_SEVERAL_KINDS];
	ObjectSlot		s;

	//	Version 6.3:  the counts as the view draws them, and the limit it fits them to (see SeveralCount()).
	theNumRows	= SeveralKindsPresent(md);
	theLimit	= SeveralDrawLimit(md);
	FitCounts(md, theLimit, theCounts);
	theTotal = 0;
	for (r = 0; r < MAX_SEVERAL_KINDS; r++)
	{
		someCaps[r]		= theCounts[r];
		theExtras[r]	= 0;
		theShares[r]	= 0.0;
	}

	//	The rows with points of their own:  their own MAX_SCATTERED_OBJECTS (version 6.3:  the limit).
	for (r = 0; r < theNumRows; r++)
	{
		s = (ObjectSlot)(ObjectSlotSeveral + r);
		if ( ! SharesPoints(md, s) )
		{
			someCaps[r] = RowCapWanted(md, s, theCounts[r], theLimit);
			if (someCaps[r] > theLimit)
				someCaps[r] = theLimit;
		}
		else
			theTotal += theCounts[r];
	}
	if (theTotal >= theLimit)
		return;

	//	The rows that share the points:  the room left after their counts,
	//	shared in proportion to what they would add.
	theExtraTotal = 0;
	for (r = 0; r < theNumRows; r++)
	{
		s = (ObjectSlot)(ObjectSlotSeveral + r);
		if ( ! SharesPoints(md, s) )
			continue;
		theExtras[r] = RowCapWanted(md, s, theCounts[r], theLimit) - theCounts[r];
		theExtraTotal += theExtras[r];
	}
	theRoom = theLimit - theTotal;
	if (theExtraTotal <= theRoom)
	{
		for (r = 0; r < theNumRows; r++)
			someCaps[r] += theExtras[r];
		return;
	}
	theGiven = 0;
	for (r = 0; r < theNumRows; r++)
	{
		theShares[r]	= (double) theExtras[r] * theRoom / theExtraTotal;
		someCaps[r]		+= (unsigned int) floor(theShares[r]);
		theGiven		+= (unsigned int) floor(theShares[r]);
		theShares[r]	-= floor(theShares[r]);
		if (theExtras[r] == 0)
			theShares[r] = -1.0;
	}
	while (theGiven < theRoom)	//	the rest to the largest remainders, earlier rows first
	{
		theBest = 0;
		for (r = 1; r < theNumRows; r++)
			if (theShares[r] > theShares[theBest])
				theBest = r;
		if (theShares[theBest] < 0.0)
			break;
		someCaps[theBest]++;
		theShares[theBest] = -1.0;
		theGiven++;
	}
}

unsigned int SeveralCap(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	The most objects that aSlot's row of several per tile may show in a tile:
	//	its count, unless its numbers vary from tile to tile.
	unsigned int	theCaps[MAX_SEVERAL_KINDS];
	bool			theVaryFlag;
	unsigned int	s;

	if ( ! IsSeveralSlot(aSlot) || (unsigned int) aSlot >= ObjectSlotSeveral + SeveralKindsPresent(md) )
		return SeveralCount(md, aSlot);	//	version 6.3:  was itsCount
	theVaryFlag = false;
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + SeveralKindsPresent(md); s++)
		if (CountsVary(md, (ObjectSlot) s))
			theVaryFlag = true;
	if ( ! theVaryFlag )
		return SeveralCount(md, aSlot);	//	version 6.3:  was itsCount
	SeveralCaps(md, theCaps);
	return theCaps[aSlot - ObjectSlotSeveral];
}

unsigned int SeveralCapFirst(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	As SeveralFirst(), with the rows taking as many points as they may show.
	unsigned int	theFirst,
					s;

	if ( ! SharesPoints(md, aSlot) )
		return 0;
	theFirst = 0;
	for (s = ObjectSlotSeveral; s < (unsigned int) aSlot && s < ObjectSlotSeveral + SeveralKindsPresent(md); s++)
		if (SharesPoints(md, (ObjectSlot) s))
			theFirst += SeveralCap(md, (ObjectSlot) s);
	return theFirst;
}

unsigned int SeveralCapTotal(
	ModelData	*md)
{
	//	As SeveralTotal(), with the rows taking as many points as they may show.
	unsigned int	theTotal,
					s;

	theTotal = 0;
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + SeveralKindsPresent(md); s++)
		if (SharesPoints(md, (ObjectSlot) s))
			theTotal += SeveralCap(md, (ObjectSlot) s);
	return (theTotal < SeveralDrawLimit(md) ? theTotal : SeveralDrawLimit(md));	//	version 6.3:  was MAX_SCATTERED_OBJECTS
}

void SetShowObserver(
	ModelData	*md,
	bool		aShowObserverChoice)
{
	md->itsShowObserver = aShowObserverChoice;
	md->itsChangeCount++;
}

void SetShowColorCoding(
	ModelData	*md,
	bool		aShowColorCodingChoice)
{
	md->itsShowColorCoding = aShowColorCodingChoice;
	md->itsDirichletWallsMeshNeedsRefresh = true;	//	The color is written into the mesh itself, so rebuild it.
	md->itsChangeCount++;
}

void SetShowCliffordParallels(
	ModelData		*md,
	CliffordMode	aCliffordMode)
{
	md->itsCliffordMode = aCliffordMode;
	md->itsChangeCount++;
}

void SetShowVertexFigures(
	ModelData	*md,
	bool		aShowVertexFiguresChoice)
{
	md->itsShowVertexFigures = aShowVertexFiguresChoice;
	md->itsChangeCount++;
}

void SetRightAngleMarks(
	ModelData	*md,
	bool		aRightAngleMarksFlag)
{
	//	Added November 2026 (version 6.0.1):  the vertex figures' mesh carries the marks.
	if (md->itsRightAngleMarksFlag != aRightAngleMarksFlag)
	{
		md->itsRightAngleMarksFlag				= aRightAngleMarksFlag;
		md->itsVertexFigureMeshNeedsReplacement	= true;
	}
	md->itsChangeCount++;
}

//	Added November 2026 (version 6.0.1):  the legend drawn in the view's bottom-left corner.

void SetLegendFlag(
	ModelData	*md,
	bool		aLegendFlag)
{
	md->itsLegendFlag = aLegendFlag;
	md->itsChangeCount++;
}

//	Added December 2026 (version 6.3.10):  objects you are inside fade, and wireframes
//	(see itsInsideFadeFlag and itsWireframeFlag).

void SetInsideFadeFlag(
	ModelData	*md,
	bool		anInsideFadeFlag)
{
	md->itsInsideFadeFlag = anInsideFadeFlag;
	md->itsChangeCount++;
}

void SetWireframeFlag(
	ModelData	*md,
	bool		aWireframeFlag)
{
	md->itsWireframeFlag = aWireframeFlag;
	md->itsChangeCount++;
}

void SetLegendItems(
	ModelData		*md,
	unsigned int	someLegendItems)	//	LegendItem flags
{
	md->itsLegendItems = someLegendItems & ALL_LEGEND_ITEMS;
	md->itsChangeCount++;
}

static void CopyUTF8(
	char		*aDestination,
	size_t		aDestinationSize,
	const char	*aSource)
{
	//	Copy aSource, cutting it short if need be at the start of a UTF-8 character.
	size_t	n;

	if (aDestinationSize == 0)
		return;
	if (aSource == NULL)
	{
		aDestination[0] = 0;
		return;
	}
	n = strlen(aSource);
	if (n > aDestinationSize - 1)
	{
		n = aDestinationSize - 1;
		while (n > 0 && (((unsigned char) aSource[n]) & 0xC0) == 0x80)	//	a continuation byte
			n--;
	}
	memcpy(aDestination, aSource, n);
	aDestination[n] = 0;
}

void SetLegendStrings(
	ModelData	*md,
	const char	*aSpaceName,		//	UTF-8, or NULL to leave as is
	const char	*anObjectsText,
	const char	*aProgramVersion)
{
	//	The window controller calls this at every refresh of its panel,
	//	so only a change counts as one.
	char	theSpaceName[LEGEND_NAME_SIZE],
			theObjectsText[LEGEND_OBJECTS_SIZE],
			theProgramVersion[LEGEND_NAME_SIZE];

	CopyUTF8(theSpaceName,		sizeof(theSpaceName),		aSpaceName		!= NULL ? aSpaceName		: md->itsLegendSpaceName);
	CopyUTF8(theObjectsText,		sizeof(theObjectsText),		anObjectsText	!= NULL ? anObjectsText	: md->itsLegendObjects);
	CopyUTF8(theProgramVersion,	sizeof(theProgramVersion),	aProgramVersion	!= NULL ? aProgramVersion	: md->itsProgramVersion);
	if (strcmp(theSpaceName,		md->itsLegendSpaceName)	!= 0
	 || strcmp(theObjectsText,		md->itsLegendObjects)	!= 0
	 || strcmp(theProgramVersion,	md->itsProgramVersion)	!= 0)
	{
		memcpy(md->itsLegendSpaceName,	theSpaceName,		sizeof(theSpaceName));
		memcpy(md->itsLegendObjects,	theObjectsText,		sizeof(theObjectsText));
		memcpy(md->itsProgramVersion,	theProgramVersion,	sizeof(theProgramVersion));
		md->itsChangeCount++;
	}
}

static void FormatWithSeparators(
	unsigned long long	aCount,
	char				*aBuffer,		//	at least 32 bytes
	size_t				aBufferSize)
{
	char			theDigits[32];
	unsigned int	theNumDigits,
					i,
					j;

	theNumDigits = (unsigned int) snprintf(theDigits, sizeof(theDigits), "%llu", aCount);
	for (i = 0, j = 0; i < theNumDigits && j + 2 < aBufferSize; i++)
	{
		if (i > 0 && (theNumDigits - i) % 3 == 0)
			aBuffer[j++] = ',';
		aBuffer[j++] = theDigits[i];
	}
	aBuffer[j] = 0;
}

static void AppendLegendLine(
	char		*aBuffer,
	size_t		aBufferSize,
	const char	*aFormat,
	...)
{
	//	Append one line (after a newline, unless it's the first), or nothing if it doesn't fit whole.
	char	theLine[LEGEND_OBJECTS_SIZE + 64];
	size_t	theLength,
			theLineLength;
	va_list	theArguments;

	va_start(theArguments, aFormat);
	vsnprintf(theLine, sizeof(theLine), aFormat, theArguments);
	va_end(theArguments);

	theLength		= strlen(aBuffer);
	theLineLength	= strlen(theLine);
	if (theLength + (theLength > 0 ? 1 : 0) + theLineLength + 1 > aBufferSize)
		return;
	if (theLength > 0)
		aBuffer[theLength++] = '\n';
	memcpy(aBuffer + theLength, theLine, theLineLength + 1);
}

static void AppendSyntheticLegendLines(
	ModelData		*md,
	unsigned int	someItems,		//	LegendItem flags
	char			*aBuffer,
	size_t			aBufferSize)
{
	//	Added December 2026 (version 6.3.13):  what the view shows of the synthetic deep field:
	//	its galaxies in the latest frame, R with the limits, and how the galaxies differ from those
	//	measured nearby.
	const SyntheticSettings	*s	= &md->itsSynthetic;
	const SyntheticReport	*r	= &md->itsSyntheticReport;
	double					theRadius;
	char					theNumber[32],
							theChanges[128];

	if (someItems & LegendItemTilesVisible)
	{
		FormatWithSeparators(r->itsNumGalaxies, theNumber, sizeof(theNumber));
		AppendLegendLine(aBuffer, aBufferSize, "Synthetic deep field %u: %s%s %s", s->itsFieldNumber,
			r->itsBudgetCut ? "the brightest " : "", theNumber, r->itsNumGalaxies == 1 ? "galaxy" : "galaxies");
	}
	if (someItems & LegendItemDrawDepth)
	{
		theRadius = SyntheticRadius(md);
		if (theRadius > 0.0)	//	0 = no memory for the model
		{
			SyntheticRadiusText(theRadius, theNumber, sizeof(theNumber));
			AppendLegendLine(aBuffer, aBufferSize, "R = %s Mpc%s, z \u2264 %.3g, magnitude \u2264 %.1f", theNumber,
				s->itsRadiusChoice == SyntheticRadiusMatched ? " (matched)" : "", s->itsRedshiftLimit,
				r->itsBudgetCut ? r->itsMagnitudeCut : s->itsMagnitudeLimit);
		}
	}
	if (someItems & LegendItemObjects)
	{
		theChanges[0] = 0;
		if (s->itsNumberFactor != 1.0)
			snprintf(theChanges, sizeof(theChanges), ", numbers \u00D7 %.3g", s->itsNumberFactor);
		if (s->itsSizeFactor != 1.0)
			snprintf(theChanges + strlen(theChanges), sizeof(theChanges) - strlen(theChanges), ", sizes \u00D7 %.3g", s->itsSizeFactor);
		if (s->itsYoungShare != 0.0)
			snprintf(theChanges + strlen(theChanges), sizeof(theChanges) - strlen(theChanges), ", %.3g%% young light", 100.0 * s->itsYoungShare);
		AppendLegendLine(aBuffer, aBufferSize, "Galaxies as measured nearby%s%s", theChanges[0] != 0 ? ", but" : "",
			theChanges[0] != 0 ? theChanges + 1 : "");
	}
}

void SyntheticRadiusText(	//	added December 2026 (version 6.3.13):  "253", "9,069", "1,200,000" or "12.5"
	double	aRadius,		//	in megaparsecs
	char	*aBuffer,		//	at least 32 bytes
	size_t	aBufferSize)
{
	if (aRadius < 99.95)
		snprintf(aBuffer, aBufferSize, "%.3g", aRadius);
	else
		FormatWithSeparators((unsigned long long) llround(aRadius), aBuffer, aBufferSize);
}

void LargeNumberText(	//	added December 2026 (version 6.3.13):  a number known roughly, with two digits:
	double	aNumber,		//		"0.23", "72", "9,100", "16 billion" or "less than 0.01"
	char	*aBuffer,		//	at least 32 bytes
	size_t	aBufferSize)
{
	static const struct
	{
		double		itsSize;
		const char	*itsName;
	}				theScales[] = {{1.0e18, "quintillion"}, {1.0e15, "quadrillion"}, {1.0e12, "trillion"}, {1.0e9, "billion"}, {1.0e6, "million"}};
	double			theUnit;
	unsigned int	i;

	if ( ! (aNumber >= 0.01) )
	{
		snprintf(aBuffer, aBufferSize, "less than 0.01");
		return;
	}
	theUnit = pow(10.0, floor(log10(aNumber)) - 1.0);
	aNumber = round(aNumber / theUnit) * theUnit;
	for (i = 0; i < sizeof(theScales) / sizeof(theScales[0]); i++)
		if (aNumber >= theScales[i].itsSize * (1.0 - 1.0e-9))
		{
			snprintf(aBuffer, aBufferSize, "%.3g %s", aNumber / theScales[i].itsSize, theScales[i].itsName);
			return;
		}
	if (aNumber < 100.0)
		snprintf(aBuffer, aBufferSize, "%.3g", aNumber);
	else
		FormatWithSeparators((unsigned long long) llround(aNumber), aBuffer, aBufferSize);
}

void SyntheticCountText(	//	added December 2026 (version 6.3.13):  the Deep Tiling panel's line on what
	const SyntheticReport	*aReport,	//	the latest frame of the synthetic field showed
	char					*aBuffer,
	size_t					aBufferSize)
{
	char	theNumber[32];

	FormatWithSeparators(aReport->itsNumGalaxies, theNumber, sizeof(theNumber));
	if (aReport->itsBudgetCut)
		snprintf(aBuffer, aBufferSize, "Synthetic galaxies in this view: the brightest %s\n(down to magnitude %.1f, as many as the View tab's frame budget allows)",
			theNumber, aReport->itsMagnitudeCut);
	else
		snprintf(aBuffer, aBufferSize, "Synthetic galaxies in this view: %s", theNumber);
}

void SyntheticModelText(	//	added December 2026 (version 6.3.13):  the Deep Tiling panel's lines on what
	ModelData	*md,		//	the synthetic field's model gives with its R
	char		*aBuffer,	//	plain ASCII;  a text that doesn't fit is cut
	size_t		aBufferSize)
{
	double	theRadius	= SyntheticRadius(md),
			theCount	= SyntheticCountInUltraDeepField(md),
			theMedian	= SyntheticMedianRedshift(md);
	char	theRadiusText[32],
			theNumber[32],
			theCatalog[32],
			theText[640];
	size_t	n;

	if (aBuffer == NULL || aBufferSize == 0)
		return;
	aBuffer[0] = 0;
	if ( ! (theRadius > 0.0) )
		return;		//	no memory for the model

	SyntheticRadiusText(theRadius, theRadiusText, sizeof(theRadiusText));
	LargeNumberText(theCount, theNumber, sizeof(theNumber));
	FormatWithSeparators((unsigned long long) llround(ULTRA_DEEP_FIELD_COUNT), theCatalog, sizeof(theCatalog));
	if (md->itsSynthetic.itsRadiusChoice == SyntheticRadiusMatched && fabs(theCount / ULTRA_DEEP_FIELD_COUNT - 1.0) < 0.001)
		snprintf(theText, sizeof(theText), "R = %s megaparsecs, which gives the Hubble Ultra Deep Field as many galaxies as its catalog, %s. ",
			theRadiusText, theCatalog);
	else
		snprintf(theText, sizeof(theText), "R = %s megaparsecs, which gives the Hubble Ultra Deep Field %s%s galaxies. Its catalog has %s. ",
			theRadiusText, theCount < 0.01 ? "" : "about ", theNumber, theCatalog);
	n = strlen(theText);
	n += snprintf(theText + n, sizeof(theText) - n, "%s of those down to magnitude %.1f lie nearer than z = %.2g. ",
			theMedian < 0.001 ? "More than half" : "Half", md->itsSynthetic.itsMagnitudeLimit, fmax(theMedian, 0.001));
	LargeNumberText(SyntheticGalaxiesPerTile(md), theNumber, sizeof(theNumber));
	snprintf(theText + n, sizeof(theText) - n, "A tile holds about %s.", theNumber);

	snprintf(aBuffer, aBufferSize, "%s", theText);
}

void LegendText(
	ModelData		*md,
	unsigned int	aNumTilesVisible,	//	in the frame being drawn
	char			*aBuffer,			//	output:  UTF-8, one line per item;  the renderer typesets
	size_t			aBufferSize)		//		"r_max", "z_max" and "D_0" with subscripts
{
	unsigned int	theItems;
	char			theCount[32];
	bool			theCuesFlag,
					theSyntheticFlag;	//	version 6.3.13

	if (aBuffer == NULL || aBufferSize == 0)
		return;
	aBuffer[0] = 0;
	theItems	= md->itsLegendItems;
	theCuesFlag	= md->itsDepthCuesAvailable && EffectiveDistanceLaw(md) != DistanceLawNone;	//	version 6.1.1:  was "not spherical"

	//	Added December 2026 (version 6.3.13):  the synthetic deep field takes the tiling's place.  Its count of
	//	galaxies, and R with the limits that they are drawn to, take the places of the count of tiles and
	//	of r_max, and what tells of things that it doesn't draw is left out.
	theSyntheticFlag = SyntheticFieldActive(md);
	if (theSyntheticFlag)
	{
		theCuesFlag	= true;
		theItems	&= ~(LegendItemBuildRadius | LegendItemDeepTiling | LegendItemDimming | LegendItemFog | LegendItemWalls);
	}

	if ((theItems & LegendItemSpace) && md->itsLegendSpaceName[0] != 0)
		AppendLegendLine(aBuffer, aBufferSize, "%s", md->itsLegendSpaceName);
	if (theSyntheticFlag)
	{
		AppendSyntheticLegendLines(md, theItems, aBuffer, aBufferSize);
		theItems &= ~(LegendItemTilesVisible | LegendItemDrawDepth | LegendItemObjects);
	}
	if (theItems & LegendItemTilesVisible)
	{
		FormatWithSeparators(aNumTilesVisible, theCount, sizeof(theCount));
		AppendLegendLine(aBuffer, aBufferSize, "Tiles visible: %s", theCount);
	}
	if (theItems & LegendItemDrawDepth)
	{
		AppendLegendLine(aBuffer, aBufferSize, "r_max = %.2f", EffectiveHorizonRadius(md));
		//	Added December 2026 (version 6.3.12):  how far the rows of several per tile go, when the frame
		//	budget stops them short of the tiles in view (see CutDenseRows()).  The depth of the budget's
		//	aim, which stays put as the observer moves;  in a frame whose view holds more tiles than
		//	average the budget itself may stop them a little nearer.  When the view holds fewer tiles
		//	than the aim on average, the depth that this frame's budget reached.
		if (md->itsDenseCut.itsActive && md->itsDenseCut.itsCut)
		{
			FormatWithSeparators(md->itsDenseCut.itsBudget, theCount, sizeof(theCount));
			AppendLegendLine(aBuffer, aBufferSize, "Several per tile to r = %.2f (at most %s a frame)",
				isfinite(md->itsDenseCut.itsAimDepth) ? md->itsDenseCut.itsAimDepth : md->itsDenseCut.itsDepth, theCount);
		}
	}
	if (theItems & LegendItemFieldOfView)
		AppendLegendLine(aBuffer, aBufferSize, "Field of view: %.3g\u00B0", md->itsFieldOfView);
	if (theItems & LegendItemBuildRadius)
		AppendLegendLine(aBuffer, aBufferSize, "Tiling built to %.2f", md->itsMaxHorizonRadius);
	if (theItems & LegendItemDeepTiling)
	{
		if (md->itsHornInstalled)
			AppendLegendLine(aBuffer, aBufferSize, "Deep tiling built to %.2f", md->itsHorn.itsMaxDepth);
		else
			AppendLegendLine(aBuffer, aBufferSize, "No deep tiling");
	}
	if ((theItems & LegendItemObjects) && md->itsLegendObjects[0] != 0)
		AppendLegendLine(aBuffer, aBufferSize, "%s", md->itsLegendObjects);
	if (theItems & LegendItemBrightness)
		AppendLegendLine(aBuffer, aBufferSize, "Brightness \u00D7 %.3g", md->itsBrightness);
	if (theItems & LegendItemDimming)
	{
		if (md->itsDimmingFlag && theCuesFlag)
			AppendLegendLine(aBuffer, aBufferSize, "D_0 = %.3g", md->itsDimmingReference);
		else
			AppendLegendLine(aBuffer, aBufferSize, "No dimming");
	}
	if (theItems & LegendItemRedshift)
	{
		if (md->itsRedshiftColoring != RedshiftColoringNone && theCuesFlag)
		{
			//	Version 6.2:  with "Black beyond the range" the line says so.
			if (md->itsRedshiftRange < 100.0)
				AppendLegendLine(aBuffer, aBufferSize, "z_max = %.3g%s", md->itsRedshiftRange,
					md->itsBlackBeyondRange ? ", black beyond" : "");
			else
			{
				FormatWithSeparators((unsigned long long) llround(md->itsRedshiftRange), theCount, sizeof(theCount));
				AppendLegendLine(aBuffer, aBufferSize, "z_max = %s%s", theCount,
					md->itsBlackBeyondRange ? ", black beyond" : "");
			}
		}
		else
			AppendLegendLine(aBuffer, aBufferSize, "No redshift colors");
	}
	if (theItems & LegendItemFog)
	{
		if (md->itsFogFlag)
			AppendLegendLine(aBuffer, aBufferSize, "Fog length \u03BB = %.3g", md->itsFogLength);
		else
			AppendLegendLine(aBuffer, aBufferSize, "No fog");
	}
	if (theItems & LegendItemWalls)
	{
		if (md->itsShowWalls)
			AppendLegendLine(aBuffer, aBufferSize, "Wall thickness %.0f%%", 100.0 * (1.0 - md->itsAperture));
		else
			AppendLegendLine(aBuffer, aBufferSize, "Walls hidden");
	}
	if ((theItems & LegendItemDistanceLaw) && theSyntheticFlag)	//	version 6.3.13:  de Sitter's law always, with one of its two rules
	{
		AppendLegendLine(aBuffer, aBufferSize, "de Sitter: z + 1 = cosh d, D_L = %s",
			EffectiveDistanceLaw(md) == DistanceLawDeSitterMetric ? "sinh d cosh d" : "tanh d");
		AppendLegendLine(aBuffer, aBufferSize, "Galaxies spread evenly through %s",
			md->itsSynthetic.itsDensityRule == SyntheticThroughTiles ? "the tiles" : "space");
	}
	else if (theItems & LegendItemDistanceLaw)	//	version 6.1.1
	{
		if ( ! md->itsDepthCuesAvailable )
			AppendLegendLine(aBuffer, aBufferSize, "No distance law");
		else switch (EffectiveDistanceLaw(md))
		{
			case DistanceLawDeSitter:
				AppendLegendLine(aBuffer, aBufferSize, "de Sitter: z + 1 = cosh d, D_L = tanh d");
				break;
			case DistanceLawHubble:
				AppendLegendLine(aBuffer, aBufferSize, "Hubble law: z = d, D_L = d");
				break;
			case DistanceLawElliptical:	//	version 6.2
				AppendLegendLine(aBuffer, aBufferSize, "de Sitter, elliptical: z + 1 = 1/cos d, D_L = sin d");
				break;
			case DistanceLawDeSitterMetric:	//	version 6.2
				AppendLegendLine(aBuffer, aBufferSize, "de Sitter: z + 1 = cosh d, D_L = sinh d cosh d");
				break;
			case DistanceLawEllipticalMetric:	//	version 6.2
				AppendLegendLine(aBuffer, aBufferSize, "de Sitter, elliptical: z + 1 = 1/cos d, D_L = sin d / cos\u00B2 d");
				break;
			default:
				AppendLegendLine(aBuffer, aBufferSize, "No distance law");
				break;
		}

		//	Added December 2026 (version 6.2):  the de Sitter view, when it is on.
		if (DeSitterViewActive(md))
		{
			if (md->itsSpaceType == SpaceHyperbolic)
				AppendLegendLine(aBuffer, aBufferSize, "de Sitter view: sizes 1/tanh d, density 1/(z + 1)\u00B3");
			else
				AppendLegendLine(aBuffer, aBufferSize, "de Sitter view: horizon at d = \u03C0/2");
		}
	}
	if ((theItems & LegendItemVersion) && md->itsProgramVersion[0] != 0)
		AppendLegendLine(aBuffer, aBufferSize, "%s", md->itsProgramVersion);
}

void SetFogFlag(
	ModelData	*md,
	bool		aFogFlag)
{
	md->itsFogFlag = aFogFlag;
	md->itsChangeCount++;
}

//	Added November 2026 for deep hyperbolic tiling.

void SetHorizonRadius(
	ModelData	*md,
	double		aRadius)
{
	//	Remember the request, so it can be honored when another space gets loaded,
	//	but never draw deeper than the honeycomb goes.
	md->itsRequestedHorizonRadius = aRadius;

	if (aRadius > md->itsMaxHorizonRadius)
		aRadius = md->itsMaxHorizonRadius;
	if (aRadius < 0.0)
		aRadius = 0.0;
	md->itsHorizonRadius = aRadius;

	md->itsChangeCount++;
}

void SetCenterpieceScale(
	ModelData	*md,
	double		aScale)
{
	//	Modified November 2026 (version 5):  every kind of object gets the size;
	//	version 6:  every placement.
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		md->itsObjects[s].itsScale = aScale;
	md->itsCenterpieceScale = aScale;
	md->itsChangeCount++;
}

void SetObjectLocation(
	ModelData		*md,
	ObjectLocation	anObjectLocation)
{
	//	Modified November 2026 (version 6):  Weeks' single centerpiece (the first kind shown)
	//	moves to the given placement, alone, as version 4's "Place objects at" did.
	CenterpieceType	theKind;
	ObjectSlot		theSlot;
	unsigned int	s;

	switch (anObjectLocation)
	{
		case ObjectsAtFaceCenters:	theSlot = ObjectSlotFace;		break;
		case ObjectsAtVertices:		theSlot = ObjectSlotVertex;		break;
		case ObjectsScattered:		theSlot = ObjectSlotSeveral;	break;
		default:					theSlot = ObjectSlotCenter;		break;
	}

	theKind = md->itsCenterpieceType;
	md->itsObjectLocation = SlotLocation(theSlot);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		md->itsObjects[s].itsShown = false;
	if (IsObjectType(theKind))
	{
		md->itsObjects[theSlot].itsKind		= theKind;
		md->itsObjects[theSlot].itsShown	= true;
		DoObjectPlacementWork(md, theSlot);
	}
	SyncLegacyCenterpiece(md);

	md->itsChangeCount++;
}

void SetShowWalls(
	ModelData	*md,
	bool		aShowWallsFlag)
{
	md->itsShowWalls = aShowWallsFlag;
	md->itsChangeCount++;
}

//	Added November 2026 (version 3):  depth cues, vertex figure size and field of view.

void SetFogLength(
	ModelData	*md,
	double		aFogLength)
{
	if (aFogLength < MIN_FOG_LENGTH)
		aFogLength = MIN_FOG_LENGTH;
	if (aFogLength > MAX_FOG_LENGTH)
		aFogLength = MAX_FOG_LENGTH;
	md->itsFogLength = aFogLength;
	md->itsChangeCount++;
}

void SetDimmingFlag(
	ModelData	*md,
	bool		aDimmingFlag)
{
	md->itsDimmingFlag = aDimmingFlag;
	md->itsChangeCount++;
}

void SetBrightness(
	ModelData	*md,
	double		aBrightness)
{
	if (aBrightness < MIN_BRIGHTNESS)
		aBrightness = MIN_BRIGHTNESS;
	if (aBrightness > MAX_BRIGHTNESS)
		aBrightness = MAX_BRIGHTNESS;
	md->itsBrightness = aBrightness;
	md->itsChangeCount++;
}

void SetLightBackgroundFlag(
	ModelData	*md,
	bool		aLightBackgroundFlag)
{
	md->itsLightBackgroundFlag = aLightBackgroundFlag;
	md->itsChangeCount++;
}

void SetRedshiftColoring(
	ModelData			*md,
	RedshiftColoring	aRedshiftColoring)
{
	md->itsRedshiftColoring = aRedshiftColoring;
	md->itsChangeCount++;
}

void SetDistanceLaw(
	ModelData	*md,
	DistanceLaw	aDistanceLaw)
{
	//	Added December 2026 (version 6.1.1).
	md->itsDistanceLaw = aDistanceLaw;
	md->itsChangeCount++;
}

DistanceLaw EffectiveDistanceLaw(
	ModelData	*md)
{
	//	Added December 2026 (version 6.1.1):  the law in use.  The default follows the geometry.
	//	(Version 6.2:  with the de Sitter view on, a spherical space is de Sitter's elliptical
	//	space, with its law.)
	if (md->itsDistanceLaw != DistanceLawByGeometry)
		return md->itsDistanceLaw;
	switch (md->itsSpaceType)
	{
		case SpaceHyperbolic:	return DistanceLawDeSitter;
		case SpaceFlat:			return DistanceLawHubble;
		case SpaceSpherical:	return (DeSitterViewActive(md) ? DistanceLawElliptical : DistanceLawNone);
		default:				return DistanceLawNone;
	}
}

void SetDeSitterView(
	ModelData	*md,
	bool		aDeSitterView)
{
	//	Added December 2026 (version 6.2):  see itsDeSitterView.
	//	(Version 6.3:  the rows of several per tile may show more in a tile with the view on,
	//	so their points follow;  see SeveralLimit().  Version 6.3.12:  every view allows the
	//	same numbers, so the points are already as many as needed and nothing is remade.)
	md->itsDeSitterView = aDeSitterView;
	RefreshSeveralPoints(md, false);
	md->itsChangeCount++;
}

bool DeSitterViewActive(
	ModelData	*md)
{
	//	Added December 2026 (version 6.2):  is the de Sitter view on, and does it apply?
	//	It needs the version 3 GPU functions, and it leaves flat spaces as they are.
	return md->itsDeSitterView
		&& md->itsDepthCuesAvailable
		&& (md->itsSpaceType == SpaceHyperbolic || md->itsSpaceType == SpaceSpherical);
}

bool DrawsBackHemisphere(
	ModelData	*md)
{
	//	Added December 2026 (version 6.2):  does the renderer draw the back hemisphere of
	//	a spherical space without antipodal symmetry (the 3-sphere, an odd lens space) in a pass
	//	of its own?  Not in the de Sitter view, which shows nothing beyond the horizon at d = π/2,
	//	so that a single pass draws all there is to see in any spherical space.
	return md->itsDrawBackHemisphere
		&& ! DeSitterViewActive(md);
}

double RedshiftOfDistance(
	DistanceLaw	aDistanceLaw,
	double		aDistance)	//	d
{
	//	The redshift used for coloring (see itsRedshiftColoring), or -1.0 if none.
	//	Version 6:  h = d and R = 1.  Version 6.1.1:  the law is chosen, in every geometry
	//	(it was de Sitter in hyperbolic spaces, the Hubble law in flat ones, none in spherical ones).
	//	Version 6.2:  de Sitter's elliptical space, whose redshift is infinite from the horizon
	//	d = π/2 on.
	//	(Version 6.2 also:  the laws with the metric's luminosity distance keep these redshifts.)
	switch (aDistanceLaw)
	{
		case DistanceLawDeSitter:
		case DistanceLawDeSitterMetric:
			return cosh(aDistance) - 1.0;	//	de Sitter:  z + 1 = cosh d
		case DistanceLawHubble:
			return aDistance;				//	Hubble law:  z = d
		case DistanceLawElliptical:
		case DistanceLawEllipticalMetric:
			return (aDistance < 0.5 * PI && cos(aDistance) > 0.0 ?
						1.0 / cos(aDistance) - 1.0 :	//	elliptical space:  z + 1 = 1/cos d
						INFINITY);
		default:
			return -1.0;
	}
}

double LuminosityDistance(
	DistanceLaw	aDistanceLaw,
	double		aDistance)	//	d
{
	//	Added November 2026 (version 6):  the luminosity distance used for
	//	inverse-square dimming (see DepthCueFactor() in CurvedSpacesGPUFunctions.metal),
	//	or 0.0 if there is none.  Version 6.1.1:  the law is chosen.
	//	Version 6.2:  de Sitter's elliptical space, D_L = sin d out to the horizon d = π/2.
	//	From the horizon on D_L stays 1, as DepthCueFactor() has it.
	//	Version 6.2 also:  the two laws with the luminosity distance that de Sitter's metric gives
	//	a source at rest, (z + 1)² times the one above (see DistanceLawUsesMetricBrightness()).
	//	In the elliptical space that distance is infinite from the horizon on.
	switch (aDistanceLaw)
	{
		case DistanceLawDeSitter:	return tanh(aDistance);	//	de Sitter, R = 1, h = d
		case DistanceLawHubble:		return aDistance;		//	Hubble law, q₀ = 1
		case DistanceLawElliptical:	return (aDistance < 0.5 * PI ? sin(aDistance) : 1.0);	//	elliptical space, R = 1, χ = d
		case DistanceLawDeSitterMetric:
			return sinh(aDistance) * cosh(aDistance);		//	(z + 1)² tanh d
		case DistanceLawEllipticalMetric:
			return (aDistance < 0.5 * PI && cos(aDistance) > 0.0 ?
						sin(aDistance) / (cos(aDistance) * cos(aDistance)) :	//	(z + 1)² sin d
						INFINITY);
		default:					return 0.0;
	}
}

bool DistanceLawUsesMetricBrightness(
	DistanceLaw	aDistanceLaw)
{
	//	Added December 2026 (version 6.2):  does the law take the luminosity distance that
	//	de Sitter's metric gives a source at rest?
	//
	//	In the static metric the light of a source at rest at distance d reaches the observer
	//	at the origin spread over the area 4π sinh² d (with h = d and R = 1;  in the elliptical
	//	space 4π tan² d).  Each photon arrives with 1/(z + 1) of its energy, and the photons
	//	arrive at 1/(z + 1) of the rate at which they left, because the observer sees the
	//	source's clock run slow by the same factor that reddens its light.  So the flux is
	//	L / (4π D_L²) with D_L = sinh d cosh d = (z + 1)² tanh d (elliptical:  sin d / cos² d
	//	= (z + 1)² sin d).  The program's first laws, DistanceLawDeSitter and
	//	DistanceLawElliptical, take D_L = tanh d and D_L = sin d instead, the distance r₁ of
	//	the paper that the program follows, with neither factor of z + 1.  They stay the defaults.
	//
	//	With a metric law, inverse-square dimming also dims the objects that keep their proper
	//	size in the de Sitter view, by 1/(z + 1)⁴:  such an object's image has the area that
	//	goes with tanh d (or sin d), so its surface brightness falls by the square of
	//	D_L / tanh d = (z + 1)².  See DepthCueFactor() in CurvedSpacesGPUFunctions.metal.
	return aDistanceLaw == DistanceLawDeSitterMetric
		|| aDistanceLaw == DistanceLawEllipticalMetric;
}

void SetBlackBeyondRange(
	ModelData	*md,
	bool		aBlackBeyondRange)
{
	//	Added December 2026 (version 6.2):  see itsBlackBeyondRange.
	md->itsBlackBeyondRange = aBlackBeyondRange;
	md->itsChangeCount++;
}

void SetDeSitterRedshiftLimit(
	ModelData	*md,
	bool		aLimitFlag)
{
	//	Added December 2026 (version 6.3.2):  see itsDeSitterRedshiftLimit.
	md->itsDeSitterRedshiftLimit = aLimitFlag;
	md->itsChangeCount++;
}

double DeSitterBlackCosh(
	ModelData	*md)
{
	//	Added December 2026 (version 6.3.2):  with "Black beyond the range" in effect, cosh d
	//	of the distance d from which an image's light has faded to nothing, where its redshift
	//	reaches z_max (see RedshiftLightFactor());  INFINITY if no image fades there.  As the
	//	renderer's itsRedshiftBlack:  the redshift colors must be on, and the distance law must
	//	give a redshift.  CollectDeSitterObjects() leaves out the objects beyond it.
	double	theRange;

	if ( ! md->itsBlackBeyondRange
	 || md->itsRedshiftColoring == RedshiftColoringNone )
	{
		return INFINITY;
	}

	theRange = md->itsRedshiftRange;	//	z_max
	if ( ! (theRange > 0.0) )
		return INFINITY;

	switch (EffectiveDistanceLaw(md))
	{
		case DistanceLawDeSitter:
		case DistanceLawDeSitterMetric:
			return 1.0 + theRange;							//	z + 1 = cosh d
		case DistanceLawHubble:
			return cosh(theRange);							//	z = d
		case DistanceLawElliptical:
		case DistanceLawEllipticalMetric:
			return cosh(acos(1.0 / (1.0 + theRange)));		//	z + 1 = 1/cos d
		default:
			return INFINITY;								//	no redshift
	}
}

double LargestVarietySize(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Added December 2026 (version 6.3.2):  the largest size factor among the row's
	//	variety entries (see itsVariety), or 1.0 for a row that isn't valid.
	double			theLargest;
	unsigned int	i;

	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return 1.0;

	theLargest = 0.0;
	for (i = 0; i < VARIETY_POOL_SIZE; i++)
		if ((double) md->itsVariety[aSlot][i].itsSize > theLargest)
			theLargest = (double) md->itsVariety[aSlot][i].itsSize;

	return (theLargest > 0.0 ? theLargest : 1.0);
}

double KleinRadiusToDistance(
	SpaceType	aSpaceType,
	double		aKleinRadius)	//	|xyz|/w of a point, with the center at (0,0,0,1)
{
	//	Added December 2026 (version 6.3.5):  how far from the center a point lies, as a distance
	//	in the space, when |xyz|/w = aKleinRadius:  |xyz|/w is tanh of the distance in a hyperbolic
	//	space, the distance itself in a flat space and tan of it in a spherical space.
	//	In a hyperbolic space the distance stops at MAX_OBJECT_REACH (see CurvedSpaces-Common.h),
	//	which it reaches at |xyz|/w = tanh(MAX_OBJECT_REACH), and keeps at 1 and beyond, where
	//	a point would lie at or past the sphere at infinity.  INFINITY passes through elsewhere.
	if ( ! (aKleinRadius > 0.0) )
		return 0.0;

	switch (aSpaceType)
	{
		case SpaceHyperbolic:
			return (aKleinRadius < tanh(MAX_OBJECT_REACH) ? atanh(aKleinRadius) : MAX_OBJECT_REACH);
		case SpaceFlat:
			return aKleinRadius;
		case SpaceSpherical:
			return atan(aKleinRadius);
		default:
			return 0.0;
	}
}

double ObjectReach(
	ModelData	*md,
	ObjectSlot	aSlot,
	double		aKleinRadius)	//	how far the row's mesh reaches from its center at its own size, as |xyz|/w
{
	//	Added December 2026 (version 6.3.5):  how far the row's objects reach from their centers,
	//	as a distance in the space (see CullAndSortVisibleCells()).  An object's variety scales its
	//	mesh's x, y and z about its center and leaves w as it is (see CurvedSpacesVertexFunction),
	//	and an elliptical galaxy's disk with them, so |xyz|/w grows by the entry's size factor,
	//	and the largest of the row's entries gives the farthest reach.
	if (md == NULL || ! (aKleinRadius > 0.0))
		return 0.0;

	return KleinRadiusToDistance(md->itsSpaceType,
				aKleinRadius * (VarietyActive(md, aSlot) ? LargestVarietySize(md, aSlot) : 1.0));
}

double ReachBeyondTile(
	ObjectLocation	aLocation,		//	where the row's objects sit in each tile
	double			anObjectReach,	//	how far they reach from their own centers (see ObjectReach())
	double			anOutradius)	//	the radius of the tile's sphere (the Dirichlet domain's outradius)
{
	//	Added December 2026 (version 6.3.5):  how much larger than the tile's own sphere a sphere
	//	about the tile's center must be to hold the row's objects as well.  An object at the tile's
	//	center reaches past the tile's sphere only by as much as it is larger.  The other objects
	//	have their centers in the Dirichlet domain, at its face centers and vertices or at points
	//	scattered through it, all within anOutradius of the tile's center, so they reach past
	//	the tile's sphere by as much as they reach from their own centers.
	if ( ! (anObjectReach > 0.0) )
		return 0.0;

	if (aLocation == ObjectsAtCellCenters)
		return (anObjectReach > anOutradius ? anObjectReach - anOutradius : 0.0);

	return anObjectReach;
}

double TileReach(
	ModelData				*md,
	const double			someKleinRadii[NUM_OBJECT_SLOTS],	//	how far each row's meshes reach, at the row's size, as |xyz|/w;
																//		0 for a row that draws no meshes in the tiles
	const ObjectLocation	someLocations[NUM_OBJECT_SLOTS],	//	where each row's objects sit in the tiles
	double					anObserverKleinRadius,				//	how far the observer's mesh reaches;  0 when it isn't shown
	double					anOutradius)						//	the Dirichlet domain's outradius
{
	//	Added December 2026 (version 6.3.5):  how much farther than the tiles' own spheres the objects
	//	drawn in the tiles may reach, for CullAndSortVisibleCells():  the largest reach of the rows
	//	(see ReachBeyondTile()) and of the observer, whom Show self draws in every tile, at its place
	//	in the Dirichlet domain.  Each mesh's reach first grows by REACH_ROUNDING_MARGIN, for rounding.
	unsigned int	s;
	double			theReach;

	theReach = 0.0;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if (someKleinRadii[s] > 0.0)
			theReach = fmax(theReach, ReachBeyondTile(	someLocations[s],
														ObjectReach(md, (ObjectSlot) s, REACH_ROUNDING_MARGIN * someKleinRadii[s]),
														anOutradius));

	if (anObserverKleinRadius > 0.0)
		theReach = fmax(theReach, KleinRadiusToDistance(md->itsSpaceType, REACH_ROUNDING_MARGIN * anObserverKleinRadius));

	return theReach;
}

double RedshiftColorRamp(
	double	t,					//	the redshift's color parameter (see RedshiftColorParameter())
	bool	aBlackBeyondRange)	//	itsBlackBeyondRange
{
	//	Added December 2026 (version 6.2):  the place along the color ramp, in [0,1], to pass
	//	to RedshiftColorRGB().  With "Black beyond the range" the ramp ends at
	//	t = REDSHIFT_BLACK_START, and the last color stays from there on while the light
	//	fades (see RedshiftLightFactor()).  RedshiftColor() in CurvedSpacesGPUFunctions.metal
	//	does the same.
	if ( ! (t > 0.0) )
		return 0.0;
	if (t > 1.0)
		t = 1.0;
	if (aBlackBeyondRange)
	{
		t /= REDSHIFT_BLACK_START;
		if (t > 1.0)
			t = 1.0;
	}

	return t;
}

double RedshiftLightFactor(
	double	t,					//	the redshift's color parameter (see RedshiftColorParameter())
	bool	aBlackBeyondRange)	//	itsBlackBeyondRange
{
	//	Added December 2026 (version 6.2):  the share of its light that an image keeps,
	//	1 unless "Black beyond the range" is on.  Then the light falls in a straight line
	//	from 1 at t = REDSHIFT_BLACK_START to 0 at t = 1, where z = z_max, and stays 0 beyond.
	//	RedshiftLightFactor() in CurvedSpacesGPUFunctions.metal does the same.
	double	theFactor;

	if ( ! aBlackBeyondRange )
		return 1.0;

	theFactor = (1.0 - t) / (1.0 - REDSHIFT_BLACK_START);
	if ( ! (theFactor > 0.0) )
		return 0.0;

	return (theFactor < 1.0 ? theFactor : 1.0);
}

double RedshiftColorParameter(
	double	aRedshift,		//	z ≥ 0
	double	aRedshiftRange)	//	z_max
{
	//	Added November 2026 (version 6):  the place t in [0,1] of the redshift z
	//	along the color ramp, with the colors evenly spread in ln(1+z) from z = 0
	//	to z = z_max:  t = ln(1+z) / ln(1+z_max), clamped.  RedshiftParameter() in
	//	CurvedSpacesGPUFunctions.metal computes the same from the distance.
	double	t;

	if ( ! (aRedshift > 0.0) )
		return 0.0;
	if ( ! (aRedshiftRange > 0.0) )
		return 1.0;
	t = log1p(aRedshift) / log1p(aRedshiftRange);

	return (t < 1.0 ? t : 1.0);
}

void RedshiftColorRGB(
	RedshiftColoring	aRedshiftColoring,
	double				t,				//	in [0,1] (version 6:  see RedshiftColorParameter())
	double				anRGB[3])		//	output, linear sRGB
{
	//	The same color ramps as RedshiftColor() in CurvedSpacesGPUFunctions.metal.
	static const double	theRedBlue[2][3]	=	{ {0.10, 0.25, 1.00}, {1.00, 0.10, 0.05} },
						theSpectrum[5][3]	=	{
													{0.15, 0.20, 1.00},	//	blue		t = 0
													{0.00, 0.80, 1.00},	//	cyan		t = 1/4
													{0.10, 1.00, 0.15},	//	green		t = 1/2
													{1.00, 0.85, 0.00},	//	yellow		t = 3/4
													{1.00, 0.10, 0.00}	//	red			t = 1    (z ≥ z_max)
												};
	double			s;
	unsigned int	i,
					k;

	if (t < 0.0)	t = 0.0;
	if (t > 1.0)	t = 1.0;

	switch (aRedshiftColoring)
	{
		case RedshiftColoringRedBlue:
			for (i = 0; i < 3; i++)
				anRGB[i] = (1.0 - t) * theRedBlue[0][i] + t * theRedBlue[1][i];
			break;

		case RedshiftColoringSpectrum:
			s = 4.0 * t;
			k = (s < 4.0 ? (unsigned int) s : 3);
			s -= k;
			for (i = 0; i < 3; i++)
				anRGB[i] = (1.0 - s) * theSpectrum[k][i] + s * theSpectrum[k+1][i];
			break;

		default:
			anRGB[0] = anRGB[1] = anRGB[2] = 1.0;
			break;
	}
}

void SetDimmingReference(
	ModelData	*md,
	double		aDimmingReference)
{
	//	Added November 2026 (version 6):  "Full brightness to:  D_L = D₀".
	if ( ! (aDimmingReference >= MIN_DIMMING_REFERENCE) )
		aDimmingReference = MIN_DIMMING_REFERENCE;
	if (aDimmingReference > MAX_DIMMING_REFERENCE)
		aDimmingReference = MAX_DIMMING_REFERENCE;
	md->itsDimmingReference = aDimmingReference;
	md->itsChangeCount++;
}

void SetRedshiftRange(
	ModelData	*md,
	double		aRedshiftRange)
{
	//	Added November 2026 (version 6):  "Redshift color range", z_max.
	if ( ! (aRedshiftRange >= MIN_REDSHIFT_RANGE) )
		aRedshiftRange = MIN_REDSHIFT_RANGE;
	if (aRedshiftRange > MAX_REDSHIFT_RANGE)
		aRedshiftRange = MAX_REDSHIFT_RANGE;
	md->itsRedshiftRange = aRedshiftRange;
	md->itsChangeCount++;
}

double EffectiveVertexFigureScale(
	ModelData	*md)
{
	return (md->itsVertexFigureScale < md->itsVertexFigureScaleLimit ?
			md->itsVertexFigureScale : md->itsVertexFigureScaleLimit);
}

void SetVertexFigureScale(
	ModelData	*md,
	double		aScale)
{
	if (aScale < MIN_VERTEX_FIGURE_SCALE)
		aScale = MIN_VERTEX_FIGURE_SCALE;
	if (aScale > MAX_VERTEX_FIGURE_SCALE)
		aScale = MAX_VERTEX_FIGURE_SCALE;
	md->itsVertexFigureScale = aScale;

	//	Recompute the vertex figures' corners in the Dirichlet domain,
	//	and let the renderer rebuild their mesh.
	if (md->itsDirichletDomain != NULL
	 && RescaleVertexFigures(md->itsDirichletDomain, EffectiveVertexFigureScale(md)) == NULL)
	{
		md->itsVertexFigureMeshNeedsReplacement = true;
	}

	md->itsChangeCount++;
}

void SetFieldOfView(
	ModelData	*md,
	double		aFieldOfView)	//	in degrees, across the larger of the view's width and height
{
	if (aFieldOfView < MIN_FIELD_OF_VIEW)
		aFieldOfView = MIN_FIELD_OF_VIEW;
	if (aFieldOfView > DEFAULT_FIELD_OF_VIEW)
		aFieldOfView = DEFAULT_FIELD_OF_VIEW;
	md->itsFieldOfView = aFieldOfView;
	md->itsChangeCount++;
}

void SetAutoDepthFlag(
	ModelData	*md,
	bool		anAutoDepthFlag)
{
	md->itsAutoDepthFlag = anAutoDepthFlag;
	md->itsChangeCount++;
}

static double HyperbolicBallVolume(double r)	//	in units of R³
{
	return PI * (sinh(2.0*r) - 2.0*r);
}

static double UntrimmedHorizonRadius(
	ModelData	*md)
{
	double	theDepth;

	//	Version 6.0.1:  what EffectiveHorizonRadius() returned until version 6,
	//	the deepest the tiling in place draws the current view, before any trim.

	//	Added November 2026 (version 5):  with the automatic deep build's horn installed,
	//	draw as deep as the automatic depth asks, as far as the deep tiling holds the view:
	//	at least as deep as the full tiling, which is part of it (version 6).
	if (md->itsHornInstalled)
	{
		theDepth = md->itsHorizonRadius;
		if (md->itsAutoDepthFlag && md->itsFieldOfView < DEFAULT_FIELD_OF_VIEW && theDepth > 0.0)
			theDepth = AutomaticDepth(md->itsSpaceType, theDepth, md->itsFieldOfView);
		return fmin(theDepth, fmax(md->itsHorn.itsFullRadius, fmin(md->itsHorn.itsMaxDepth, HornCoverage(md))));
	}

	//	itsHorizonRadius is the drawing depth the user chose (the "Draw out to" slider).
	//	With itsAutoDepthFlag set and a field of view narrower than 90°, draw deeper,
	//	so that the cone of view holds about as many tiles as the 90° view would hold
	//	at the chosen depth:  the tile count is proportional to
	//
	//		(solid angle of the view)  ×  (volume of the ball of radius d),
	//
	//	with ball volume (4/3)πd³ in flat space and π(sinh 2d - 2d) in hyperbolic space.
	//	Spherical spaces are drawn whole anyway.  Never draw deeper than the tiling was built.
	theDepth = md->itsHorizonRadius;

	if (md->itsAutoDepthFlag
	 && md->itsFieldOfView < DEFAULT_FIELD_OF_VIEW
	 && theDepth > 0.0
	 && theDepth < md->itsMaxHorizonRadius)
	{
		//	(Modified November 2026, version 5:  AutomaticDepth() does the work,
		//	so that the automatic deep build uses the same rule.)
		theDepth = AutomaticDepth(md->itsSpaceType, theDepth, md->itsFieldOfView);

		if (theDepth > md->itsMaxHorizonRadius)
			theDepth = md->itsMaxHorizonRadius;
	}

	return theDepth;
}

double EffectiveHorizonRadius(
	ModelData	*md)
{
	double	theDepth;

	//	Modified November 2026 (version 6.0.1):  the depth to which tiles get drawn now.
	//	The "Draw out to" slider may trim it (itsDepthTrim > 0) without changing what the tiling,
	//	or the deep tiling, holds:  the deep tiling stays built for the full depth, and dragging
	//	the slider back up draws deeper at once.
	theDepth = UntrimmedHorizonRadius(md);
	if (md->itsDepthTrim > 0.0 && md->itsDepthTrim < theDepth)
		theDepth = md->itsDepthTrim;

	return theDepth;
}

double DepthLimit(
	ModelData	*md,
	double		aViewWidth,				//	any units;  only the view's shape matters
	double		aViewHeight,
	bool		aDeepTilingPossible)	//	would the automatic deep build build a deep tiling for this view?
{
	double		theInPlace,
				theDepth;
	HornShape	theHorn;

	//	Added November 2026 (version 6.0.1):  the "Draw out to" slider's upper limit, the deepest
	//	the current field of view may be drawn.  Where a deep tiling can be built, that's the depth
	//	"Draw deeper as the view narrows" asks for (as many tiles as the 90° view holds at the
	//	full depth), as far as a deep tiling of HornBudget() tiles reaches;  elsewhere it's the depth
	//	to which the tiling in place holds the view.  It doesn't depend on whether the deep tiling
	//	has been built yet, so it changes only with the field of view, the view's shape and the settings.
	theInPlace = UntrimmedHorizonRadius(md);

	if ( ! (aDeepTilingPossible
		 && md->itsAutoDepthFlag
		 && md->itsFieldOfView < DEFAULT_FIELD_OF_VIEW
		 && md->itsHorizonRadius > 0.0
		 && ! md->itsTelescopeFlag
		 && (md->itsSpaceType == SpaceHyperbolic || md->itsSpaceType == SpaceFlat)
		 && md->itsDirichletDomain != NULL
		 && md->itsHoneycomb != NULL
		 && aViewWidth > 0.0 && aViewHeight > 0.0) )
	{
		return theInPlace;
	}

	theDepth = AutomaticDepth(md->itsSpaceType, md->itsHorizonRadius, md->itsFieldOfView);
	MakeHornShape(md, aViewWidth, aViewHeight, &theHorn);
	theDepth = fmin(theDepth, fmax(theHorn.itsFullRadius, HornDepthForBudget(md, &theHorn, HornBudget(md))));

	return fmax(theDepth, theInPlace);
}

void SetDepthTrim(
	ModelData	*md,
	double		aTrim)	//	0 (or less) follows DepthLimit();  otherwise at least MIN_DEPTH_TRIM
{
	//	Added November 2026 (version 6.0.1).
	if (aTrim > 0.0)
		md->itsDepthTrim = (aTrim > MIN_DEPTH_TRIM ? aTrim : MIN_DEPTH_TRIM);
	else
		md->itsDepthTrim = 0.0;

	md->itsChangeCount++;
}

double AutomaticDepth(
	SpaceType	aSpaceType,
	double		aDepth,			//	the depth of the 90° view
	double		aFieldOfView)	//	in degrees
{
	//	Added November 2026 (version 5), from version 3's EffectiveHorizonRadius():
	//	the depth at which the cone of view of aFieldOfView holds about as many tiles
	//	as the 90° view holds at aDepth, without any limit from the tiling.
	double	theDepth,
			theRatio,
			theTarget,
			theLow,
			theHigh,
			theMiddle;
	int		i;

	theDepth = aDepth;
	if ( ! (aFieldOfView < DEFAULT_FIELD_OF_VIEW && aDepth > 0.0) )
		return theDepth;

	theRatio = ViewSolidAngle(1.0) / ViewSolidAngle(FieldOfViewZoomFactor(aFieldOfView));

	switch (aSpaceType)
	{
		case SpaceFlat:
			theDepth *= cbrt(theRatio);
			break;

		case SpaceHyperbolic:
			theTarget	= theRatio * HyperbolicBallVolume(theDepth);
			theLow		= theDepth;
			theHigh		= theDepth;
			for (i = 0; i < 64 && HyperbolicBallVolume(theHigh) < theTarget; i++)
				theHigh += 1.0;
			for (i = 0; i < 48; i++)	//	bisection
			{
				theMiddle = 0.5 * (theLow + theHigh);
				if (HyperbolicBallVolume(theMiddle) < theTarget)
					theLow = theMiddle;
				else
					theHigh = theMiddle;
			}
			theDepth = 0.5 * (theLow + theHigh);
			break;

		default:
			break;
	}

	return theDepth;
}

#ifdef HANTZSCHE_WENDT_AXES
void SetShowHantzscheWendtAxes(
	ModelData	*md,
	bool		aShowHantzscheWendtAxesChoice)
{
	md->itsShowHantzscheWendtAxes = aShowHantzscheWendtAxesChoice;
	md->itsChangeCount++;
}
#endif


//	Added November 2026 (version 5):  the galaxy cluster.
//
//	The cluster's brightest galaxy, an elliptical, sits at the center, with
//	CLUSTER_NUM_ELLIPTICALS more ellipticals and CLUSTER_NUM_SPIRALS spirals around it
//	and a faint glow of intracluster light.  Lengths are in units of the cluster's
//	radius r_t.  The galaxies' centers have the space density whose projection is
//	King's (1962) surface density
//
//		Σ(R)  ∝  [ (1 + R²/r_c²)^(-1/2) - (1 + r_t²/r_c²)^(-1/2) ]²		(R < r_t),
//
//	which by Abel inversion is
//
//		ρ(r)  ∝  [ arccos(z)/z - √(1 - z²) ] / z²,		z² = (1 + r²/r_c²) / (1 + r_t²/r_c²),
//
//	with core radius r_c = 0.2 r_t for the ellipticals and 0.5 r_t for the spirals,
//	which in rich clusters lie farther out.  Luminosities follow Schechter's (1976) law,
//	φ(L) ∝ (L/L*)^α exp(-L/L*) with α = -1.25, above 0.1 L*, and the brightest galaxy
//	has L = 9 L*.  The ellipticals' glows all have the same central brightness and
//	radii proportional to √L, so that an elliptical's total light is proportional to L.
//	A spiral, Weeks' galaxy image on a square, has the same half-light radius and
//	(seen face-on) the same total light as an elliptical of the same luminosity.
//	Each galaxy keeps a distance of at least CLUSTER_SEPARATION times the sum of
//	the radii from the larger galaxies, which are placed first.
//
//	Moderately distant images show only the brightest galaxies, with the light of
//	the others added to the intracluster light (itsNearLightColor), and distant images,
//	too small to show the galaxies, use itsDistantImage, a single glow with the
//	cluster's total light and the ellipticals' distribution (King's profile with r_c = 0.2),
//	the spirals' light averaged over the directions they are seen from.

#define CLUSTER_CORE_ELLIPTICALS	0.2
#define CLUSTER_CORE_SPIRALS		0.5
#define CLUSTER_SCHECHTER_ALPHA		(-1.25)
#define CLUSTER_MIN_LUMINOSITY		0.1
#define CLUSTER_MAX_LUMINOSITY		10.0	//	exp(-10) leaves out a negligible fraction
#define CLUSTER_BRIGHTEST			9.0		//	the brightest galaxy's luminosity
#define CLUSTER_GALAXY_RADIUS		0.09	//	the radius of an L* elliptical's glow
#define CLUSTER_SPIRAL_SIZE			0.452	//	a spiral's half-side over the radius of an elliptical of the same luminosity:
											//		the glow's half-light radius is 0.238 times its radius,
											//		galaxy.png's 0.527 times its half-side
#define CLUSTER_BRIGHTNESS			0.80	//	the ellipticals' central brightness
#define CLUSTER_ELLIPTICAL_COLOR	{1.00, 0.72, 0.45}		//	as the elliptical galaxy
#define CLUSTER_LIGHT_RADIUS		0.75
#define CLUSTER_LIGHT_COLOR			{0.060, 0.047, 0.033}
#define CLUSTER_SEPARATION			0.2
#define CLUSTER_MAX_TRIES			1000
#define CLUSTER_DISTANT_RADIUS		1.0
#define CLUSTER_SPIRAL_IMAGE_LIGHT	{0.3348, 0.2754, 0.2742}	//	mean premultiplied linear color of galaxy.png
#define CLUSTER_MEAN_FORESHORTENING	0.5		//	a square's mean projected area, over all directions, per unit area

static double KingSpaceDensityTimesR2(
	double	r,			//	0 ≤ r ≤ 1
	double	aCore)		//	core radius
{
	double	z2,
			z;

	z2 = (1.0 + r*r/(aCore*aCore)) / (1.0 + 1.0/(aCore*aCore));
	if (z2 >= 1.0)
		return 0.0;
	z = sqrt(z2);

	return (acos(z)/z - sqrt(1.0 - z2)) / z2 * r * r;
}

static double MaxKingSpaceDensityTimesR2(
	double	aCore)
{
	double			theMax,
					f;
	unsigned int	i;

	theMax = 0.0;
	for (i = 1; i <= 1000; i++)
	{
		f = KingSpaceDensityTimesR2(i / 1000.0, aCore);
		if (f > theMax)
			theMax = f;
	}

	return 1.01 * theMax;	//	a little room for the maximum between grid points
}

static double ClusterLuminosity(
	uint64_t	*aState)
{
	//	Schechter's law between CLUSTER_MIN_LUMINOSITY and CLUSTER_MAX_LUMINOSITY:
	//	the power law L^α by inversion, then the factor exp(-L) by rejection.
	double	a1,
			lo,
			hi,
			L;

	a1 = CLUSTER_SCHECHTER_ALPHA + 1.0;
	lo = pow(CLUSTER_MIN_LUMINOSITY, a1);
	hi = pow(CLUSTER_MAX_LUMINOSITY, a1);
	do
	{
		L = pow(lo + RandomFraction(aState) * (hi - lo), 1.0 / a1);
	} while (RandomFraction(aState) >= exp(CLUSTER_MIN_LUMINOSITY - L));

	return L;
}

static void RandomDirection(
	uint64_t	*aState,
	double		aDirection[3])
{
	double	z,
			phi,
			s;

	z	= 2.0 * RandomFraction(aState) - 1.0;
	phi	= 2.0 * PI * RandomFraction(aState);
	s	= sqrt(fmax(0.0, 1.0 - z*z));
	aDirection[0] = s * cos(phi);
	aDirection[1] = s * sin(phi);
	aDirection[2] = z;
}

static void SortDecreasing(
	double			*someValues,
	unsigned int	aCount)
{
	unsigned int	i,
					j;
	double			theValue;

	for (i = 1; i < aCount; i++)
	{
		theValue = someValues[i];
		for (j = i; j > 0 && someValues[j-1] < theValue; j--)
			someValues[j] = someValues[j-1];
		someValues[j] = theValue;
	}
}

bool ClusterMemberIsNear(
	unsigned int	anIndex)	//	in GalaxyCluster's itsMembers[]
{
	//	Is the member shown in moderately distant images?  The light, the brightest
	//	galaxy, and the CLUSTER_NEAR_ELLIPTICALS and CLUSTER_NEAR_SPIRALS brightest
	//	of the other ellipticals and the spirals.
	if (anIndex < 2 + CLUSTER_NUM_ELLIPTICALS)
		return anIndex < 2 + CLUSTER_NEAR_ELLIPTICALS;
	else
		return anIndex < 2 + CLUSTER_NUM_ELLIPTICALS + CLUSTER_NEAR_SPIRALS;
}

void MakeGalaxyCluster(
	GalaxyCluster	*aCluster,
	uint64_t		aSeed)
{
	static const double	theEllipticalColor[3]	= CLUSTER_ELLIPTICAL_COLOR,
						theLightColor[3]		= CLUSTER_LIGHT_COLOR,
						theSpiralLight[3]		= CLUSTER_SPIRAL_IMAGE_LIGHT;
	uint64_t			theState;
	double				theMaxDensity[2],
						theLuminosities[CLUSTER_MAX_MEMBERS],
						theDirection[3],
						theNormal[3],
						theHelper[3],
						theAxis[2][3],
						r,
						d,
						theDot,
						theNorm,
						theSpin,
						theGlowLight,
						theSpiralFactor,
						theLight,
						e,
						theTotal[3],
						theLeftOut[3];
	unsigned int		theNumMembers,
						theOrder[CLUSTER_MAX_MEMBERS],
						i,
						j,
						k,
						c,
						theTry;
	ClusterMember		*m,
						*n;
	bool				theFitFlag;

	theState		= aSeed;
	theNumMembers	= CLUSTER_MAX_MEMBERS;

	//	The glow (see EllipticalGalaxyGlow() in the GPU functions) integrates over the disk
	//	of radius ρ to ρ² K with
	//
	//		K = (π/25) [ln 26 - 4e(√26 - 1) + 25e²] / (1 - e)²,	e = 1/√26,
	//
	//	while a spiral's square of side 2ρ gives (2ρ)² times the mean of its image.
	//	Equal light, measured by the luminance Y (linear sRGB), sets the spirals' factor.
	e				= 1.0 / sqrt(26.0);
	theGlowLight	= (PI / 25.0) * (log(26.0) - 4.0 * e * (sqrt(26.0) - 1.0) + 25.0 * e * e) / ((1.0 - e) * (1.0 - e));
	theSpiralFactor	= CLUSTER_BRIGHTNESS
					* (0.2126 * theEllipticalColor[0] + 0.7152 * theEllipticalColor[1] + 0.0722 * theEllipticalColor[2])
					* theGlowLight
					/ (4.0 * CLUSTER_SPIRAL_SIZE * CLUSTER_SPIRAL_SIZE
						* (0.2126 * theSpiralLight[0] + 0.7152 * theSpiralLight[1] + 0.0722 * theSpiralLight[2]));
	theMaxDensity[0] = MaxKingSpaceDensityTimesR2(CLUSTER_CORE_ELLIPTICALS);
	theMaxDensity[1] = MaxKingSpaceDensityTimesR2(CLUSTER_CORE_SPIRALS);

	//	Luminosities, each group by decreasing luminosity.
	for (i = 0; i < CLUSTER_NUM_ELLIPTICALS + CLUSTER_NUM_SPIRALS; i++)
		theLuminosities[i] = ClusterLuminosity(&theState);
	SortDecreasing(&theLuminosities[0], CLUSTER_NUM_ELLIPTICALS);
	SortDecreasing(&theLuminosities[CLUSTER_NUM_ELLIPTICALS], CLUSTER_NUM_SPIRALS);

	for (i = 0; i < theNumMembers; i++)
	{
		m = &aCluster->itsMembers[i];
		memset(m, 0, sizeof(ClusterMember));

		if (i == 0)		//	the intracluster light
		{
			m->itsType			= ClusterLight;
			m->itsRadius		= CLUSTER_LIGHT_RADIUS;
			m->itsLuminosity	= 0.0;
			for (c = 0; c < 3; c++)
				m->itsColor[c] = theLightColor[c];
		}
		else
		if (i <= 1 + CLUSTER_NUM_ELLIPTICALS)	//	the ellipticals, starting with the brightest
		{
			m->itsType			= ClusterElliptical;
			m->itsLuminosity	= (i == 1 ? CLUSTER_BRIGHTEST : theLuminosities[i - 2]);
			m->itsRadius		= CLUSTER_GALAXY_RADIUS * sqrt(m->itsLuminosity);
			for (c = 0; c < 3; c++)
				m->itsColor[c] = CLUSTER_BRIGHTNESS * theEllipticalColor[c];
		}
		else	//	the spirals
		{
			m->itsType			= ClusterSpiral;
			m->itsLuminosity	= theLuminosities[i - 2];
			m->itsRadius		= CLUSTER_SPIRAL_SIZE * CLUSTER_GALAXY_RADIUS * sqrt(m->itsLuminosity);
			for (c = 0; c < 3; c++)
				m->itsColor[c] = theSpiralFactor;
		}
	}

	//	Positions, the larger galaxies first.  The light and the brightest galaxy
	//	stay at the center.
	for (i = 0; i < theNumMembers; i++)
		theOrder[i] = i;
	for (i = 3; i < theNumMembers; i++)		//	insertion sort of theOrder[2...] by decreasing radius
	{
		k = theOrder[i];
		for (j = i; j > 2 && aCluster->itsMembers[theOrder[j-1]].itsRadius < aCluster->itsMembers[k].itsRadius; j--)
			theOrder[j] = theOrder[j-1];
		theOrder[j] = k;
	}
	for (i = 2; i < theNumMembers; i++)
	{
		m = &aCluster->itsMembers[theOrder[i]];
		for (theTry = 0; theTry < CLUSTER_MAX_TRIES; theTry++)
		{
			k = (m->itsType == ClusterSpiral ? 1 : 0);
			do
			{
				r = RandomFraction(&theState);
			} while (RandomFraction(&theState) * theMaxDensity[k]
					>= KingSpaceDensityTimesR2(r, k == 1 ? CLUSTER_CORE_SPIRALS : CLUSTER_CORE_ELLIPTICALS));
			RandomDirection(&theState, theDirection);
			for (c = 0; c < 3; c++)
				m->itsCenter[c] = r * theDirection[c];

			theFitFlag = true;
			for (j = 1; j < i && theFitFlag; j++)	//	the galaxies placed so far, not the light
			{
				n = &aCluster->itsMembers[theOrder[j]];
				d = sqrt( (m->itsCenter[0] - n->itsCenter[0]) * (m->itsCenter[0] - n->itsCenter[0])
						+ (m->itsCenter[1] - n->itsCenter[1]) * (m->itsCenter[1] - n->itsCenter[1])
						+ (m->itsCenter[2] - n->itsCenter[2]) * (m->itsCenter[2] - n->itsCenter[2]));
				if (d < CLUSTER_SEPARATION * (m->itsRadius + n->itsRadius))
					theFitFlag = false;
			}
			if (theFitFlag)
				break;
		}

		//	A spiral's square, at a random inclination.
		if (m->itsType == ClusterSpiral)
		{
			RandomDirection(&theState, theNormal);
			for (c = 0; c < 3; c++)
				theHelper[c] = 0.0;
			k = (fabs(theNormal[0]) <= fabs(theNormal[1]) && fabs(theNormal[0]) <= fabs(theNormal[2])) ? 0 :
				(fabs(theNormal[1]) <= fabs(theNormal[2]) ? 1 : 2);
			theHelper[k] = 1.0;
			theDot = theHelper[0]*theNormal[0] + theHelper[1]*theNormal[1] + theHelper[2]*theNormal[2];
			for (c = 0; c < 3; c++)
				theAxis[0][c] = theHelper[c] - theDot * theNormal[c];
			theNorm = sqrt(theAxis[0][0]*theAxis[0][0] + theAxis[0][1]*theAxis[0][1] + theAxis[0][2]*theAxis[0][2]);
			for (c = 0; c < 3; c++)
				theAxis[0][c] /= theNorm;
			theAxis[1][0] = theNormal[1]*theAxis[0][2] - theNormal[2]*theAxis[0][1];
			theAxis[1][1] = theNormal[2]*theAxis[0][0] - theNormal[0]*theAxis[0][2];
			theAxis[1][2] = theNormal[0]*theAxis[0][1] - theNormal[1]*theAxis[0][0];
			theSpin = 2.0 * PI * RandomFraction(&theState);
			for (c = 0; c < 3; c++)
			{
				m->itsAxes[0][c] =  cos(theSpin) * theAxis[0][c] + sin(theSpin) * theAxis[1][c];
				m->itsAxes[1][c] = -sin(theSpin) * theAxis[0][c] + cos(theSpin) * theAxis[1][c];
			}
		}
	}
	aCluster->itsNumMembers = theNumMembers;

	//	The light of the moderately distant images' intracluster glow, and of the distant
	//	image, with the spirals' light averaged over the directions they are seen from.
	for (c = 0; c < 3; c++)
	{
		theTotal[c]		= 0.0;
		theLeftOut[c]	= 0.0;
	}
	for (i = 0; i < theNumMembers; i++)
	{
		m = &aCluster->itsMembers[i];
		for (c = 0; c < 3; c++)
		{
			theLight = m->itsColor[c] * m->itsRadius * m->itsRadius
					 * (m->itsType == ClusterSpiral ? CLUSTER_MEAN_FORESHORTENING * 4.0 * theSpiralLight[c] : theGlowLight);
			theTotal[c] += theLight;
			if ( ! ClusterMemberIsNear(i) )
				theLeftOut[c] += theLight;
		}
	}
	for (c = 0; c < 3; c++)
		aCluster->itsNearLightColor[c] = aCluster->itsMembers[0].itsColor[c]
			+ theLeftOut[c] / (theGlowLight * CLUSTER_LIGHT_RADIUS * CLUSTER_LIGHT_RADIUS);
	m = &aCluster->itsDistantImage;
	memset(m, 0, sizeof(ClusterMember));
	m->itsType		= ClusterElliptical;
	m->itsRadius	= CLUSTER_DISTANT_RADIUS;
	for (c = 0; c < 3; c++)
		m->itsColor[c] = theTotal[c] / (theGlowLight * CLUSTER_DISTANT_RADIUS * CLUSTER_DISTANT_RADIUS);
	for (i = 1; i < theNumMembers; i++)
		m->itsLuminosity += aCluster->itsMembers[i].itsLuminosity;
}


#pragma mark -
#pragma mark Variety (added December 2026, version 6.1)

//	Each row's objects may differ from one another in orientation, brightness, size and color
//	(see ObjectSettings and ObjectVariety).  RefreshVariety() draws a row's values into the
//	VARIETY_POOL_SIZE entries of md->itsVariety[aSlot], from the row's variety seed.  Each law
//	has its own stream of random numbers, and each entry its own numbers in that stream, so an
//	entry's values depend only on the law's settings, the seed and the entry's number:  changing
//	one law leaves the other values as they were, and the same settings give the same values
//	in every tiling and at every launch.

#define VARIETY_TAG_TURN		1u
#define VARIETY_TAG_FLATTENING	2u
#define VARIETY_TAG_BRIGHTNESS	3u
#define VARIETY_TAG_SIZE		4u
#define VARIETY_TAG_COLOR		5u
#define VARIETY_TAG_VARIANT		6u

#define SCHECHTER_TABLE_SIZE	2048
#define SCHECHTER_MAX_LUMINOSITY	30.0	//	in units of L*;  e^-30 is far below any faint limit's weight

void SetUpRowVarietySettings(
	ObjectSettings	*aRow,
	ObjectSlot		aSlot)
{
	//	No variety:  every object of the row alike, as before version 6.1.
	aRow->itsOrientation			= OrientationFixed;
	aRow->itsBrightnessLaw			= BrightnessNone;
	aRow->itsBrightnessSpread		= 0.75;
	aRow->itsSchechterAlpha			= -1.25;
	aRow->itsSchechterFaintLimit	= 5.0;
	aRow->itsSizeLaw				= SizeNone;
	aRow->itsSizeSpread				= 0.15;
	aRow->itsSizeExponent			= 0.3;
	aRow->itsColorLaw				= ColorNone;
	aRow->itsColorSpread			= 0.3;
	aRow->itsRedFraction			= 0.3;
	aRow->itsOwnObjects				= false;
	aRow->itsVarietySeed			= 1u + (unsigned int) aSlot;
	aRow->itsIrregularImages		= IRREGULAR_IMAGES_ALL;	//	version 6.1, step 8
}

static double ClampVarietyValue(
	double	aValue,
	double	aMin,
	double	aMax)
{
	if ( ! (aValue >= aMin) )	//	catches NaN too
		return aMin;
	if (aValue > aMax)
		return aMax;
	return aValue;
}

static void FitRowVarietySettings(
	ObjectSettings	*aRow,
	ObjectSlot		aSlot)
{
	if ((unsigned int) aRow->itsOrientation > (unsigned int) OrientationRandom)
		aRow->itsOrientation = OrientationFixed;
	if ((unsigned int) aRow->itsBrightnessLaw > (unsigned int) BrightnessSchechter)
		aRow->itsBrightnessLaw = BrightnessNone;
	if ((unsigned int) aRow->itsSizeLaw > (unsigned int) SizeTied)
		aRow->itsSizeLaw = SizeNone;
	if ((unsigned int) aRow->itsColorLaw > (unsigned int) ColorTwoPopulations)
		aRow->itsColorLaw = ColorNone;
	if ( ! IrregularImagesValid(aRow->itsIrregularImages) )	//	version 6.1, step 8
		aRow->itsIrregularImages = IRREGULAR_IMAGES_ALL;
	aRow->itsBrightnessSpread		= ClampVarietyValue(aRow->itsBrightnessSpread,		0.0, MAX_BRIGHTNESS_SPREAD);
	aRow->itsSchechterAlpha			= ClampVarietyValue(aRow->itsSchechterAlpha,		MIN_SCHECHTER_ALPHA, MAX_SCHECHTER_ALPHA);
	aRow->itsSchechterFaintLimit	= ClampVarietyValue(aRow->itsSchechterFaintLimit,	MIN_SCHECHTER_FAINT_LIMIT, MAX_SCHECHTER_FAINT_LIMIT);
	aRow->itsSizeSpread				= ClampVarietyValue(aRow->itsSizeSpread,			0.0, MAX_SIZE_SPREAD);
	aRow->itsSizeExponent			= ClampVarietyValue(aRow->itsSizeExponent,			0.0, MAX_SIZE_EXPONENT);
	aRow->itsColorSpread			= ClampVarietyValue(aRow->itsColorSpread,			0.0, MAX_COLOR_SPREAD);
	aRow->itsRedFraction			= ClampVarietyValue(aRow->itsRedFraction,			0.0, 1.0);
	if (IsSeveralSlot(aSlot))
		aRow->itsOwnObjects = false;	//	several per tile follow their points (see OwnObjectsPerTile())
}

bool RowVarietyActive(
	const ObjectSettings	*aRow)
{
	//	Do the row's objects differ from one another?
	return aRow->itsOrientation		!= OrientationFixed
		|| aRow->itsBrightnessLaw	!= BrightnessNone
		|| aRow->itsSizeLaw			!= SizeNone
		|| aRow->itsColorLaw		!= ColorNone;
}

bool RowVarietyDiffersFromDefault(
	const ObjectSettings	*aRow,
	ObjectSlot				aSlot)
{
	ObjectSettings	theDefault;

	SetUpRowVarietySettings(&theDefault, aSlot);
	return aRow->itsOrientation				!= theDefault.itsOrientation
		|| aRow->itsBrightnessLaw			!= theDefault.itsBrightnessLaw
		|| aRow->itsBrightnessSpread		!= theDefault.itsBrightnessSpread
		|| aRow->itsSchechterAlpha			!= theDefault.itsSchechterAlpha
		|| aRow->itsSchechterFaintLimit		!= theDefault.itsSchechterFaintLimit
		|| aRow->itsSizeLaw					!= theDefault.itsSizeLaw
		|| aRow->itsSizeSpread				!= theDefault.itsSizeSpread
		|| aRow->itsSizeExponent			!= theDefault.itsSizeExponent
		|| aRow->itsColorLaw				!= theDefault.itsColorLaw
		|| aRow->itsColorSpread				!= theDefault.itsColorSpread
		|| aRow->itsRedFraction				!= theDefault.itsRedFraction
		|| aRow->itsOwnObjects				!= theDefault.itsOwnObjects
		|| aRow->itsVarietySeed				!= theDefault.itsVarietySeed
		|| aRow->itsIrregularImages			!= theDefault.itsIrregularImages;	//	version 6.1, step 8
}

bool VarietyActive(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Version 6.1, step 8:  the irregular galaxies always differ, each taking its image
	//	from its entry's variant (see MakeIrregularGalaxyAtlas()).
	return (unsigned int) aSlot < NUM_OBJECT_SLOTS
		&& (RowVarietyActive(&md->itsObjects[aSlot]) || md->itsObjects[aSlot].itsKind == CenterpieceIrregularGalaxy);
}

bool OwnObjectsPerTile(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Does each tile have its own objects of this row (rather than the same ones in every tile)?
	//	Several per tile:  when their points differ from tile to tile.
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return false;
	if (IsSeveralSlot(aSlot))
		return md->itsObjects[PointsSlot(md, aSlot)].itsDifferentPerTile;
	return md->itsObjects[aSlot].itsOwnObjects;
}

unsigned int VarietyEntryIndex(
	ModelData		*md,
	ObjectSlot		aSlot,
	uint32_t		aTileSeed,	//	the tile's itsScatterSeed (see TileScatterSeed())
	unsigned int	anIndex)	//	the object's number in its tile:  its number in its row
								//		several per tile, the face center's or vertex class's number
{
	//	The entry of md->itsVariety[aSlot] that an object takes, as the GPU functions take it:
	//	several per tile, the entry of the object's point (its pool point, from the tile's seed,
	//	when the points differ from tile to tile);  otherwise entry anIndex for the same objects
	//	in every tile, or an entry from the tile's seed for each tile's own objects.
	unsigned int	theStart,
					theStep,
					theFirst;

	theStart	= aTileSeed & 0xFFFFu;
	theStep		= aTileSeed >> 16;
	theFirst	= 0;
	if (IsSeveralSlot(aSlot) && OwnObjectsPerTile(md, aSlot))
		theFirst = SeveralCapFirst(md, aSlot);
	if (OwnObjectsPerTile(md, aSlot))
		return (theStart + (theFirst + anIndex) * theStep) & (VARIETY_POOL_SIZE - 1);
	return anIndex & (VARIETY_POOL_SIZE - 1);
}

static uint64_t VarietyKey(
	const ObjectSettings	*aRow,
	ObjectSlot				aSlot,
	unsigned int			aTag)
{
	//	The key of one law's stream for one row.  The rows that share their points
	//	share their seeds too, so the row's number enters the key.
	uint64_t	theState;

	theState = ((uint64_t) aRow->itsVarietySeed << 32)
			 ^ ((uint64_t) (aSlot + 1u) * 0x9E3779B97F4A7C15ull)
			 ^ ((uint64_t) aTag * 0xD1B54A32D192ED03ull);
	return SplitMix64(&theState);
}

static double VarietyUniform(
	uint64_t		aKey,
	unsigned int	anEntry,
	unsigned int	aDraw)
{
	//	The aDraw-th uniform number in [0, 1) of entry anEntry, in the stream with key aKey.
	uint64_t	theState;

	theState = aKey
			 ^ ((uint64_t) (anEntry + 1u) * 0xBF58476D1CE4E5B9ull)
			 ^ ((uint64_t) (aDraw + 1u) * 0x94D049BB133111EBull);
	(void) SplitMix64(&theState);
	return RandomFraction(&theState);
}

static double VarietyNormal(
	uint64_t		aKey,
	unsigned int	anEntry,
	unsigned int	aDraw)	//	uses draws aDraw and aDraw + 1
{
	//	A standard normal number, by the Box-Muller method.
	double	u1,
			u2;

	u1 = VarietyUniform(aKey, anEntry, aDraw);
	u2 = VarietyUniform(aKey, anEntry, aDraw + 1u);
	return sqrt(-2.0 * log(1.0 - u1)) * cos(2.0 * PI * u2);
}

typedef struct
{
	double	itsLogL[SCHECHTER_TABLE_SIZE],
			itsCDF[SCHECHTER_TABLE_SIZE];
} SchechterTable;

static void MakeSchechterTable(
	double			anAlpha,
	double			aFaintLimit,	//	magnitudes below L*
	SchechterTable	*aTable)
{
	//	The cumulative distribution of L/L* for Schechter's law  phi(L) ∝ (L/L*)^alpha e^(-L/L*)
	//	from the faint limit L_min = L* 10^(-0.4 m) to SCHECHTER_MAX_LUMINOSITY L*, on a grid
	//	in ln L, by the trapezoid rule:  dN ∝ x^(alpha + 1) e^(-x) d ln x, with x = L/L*.
	double			a,
					b,
					h,
					f0,
					f1;
	unsigned int	i;

	a = -0.4 * aFaintLimit * log(10.0);
	b = log(SCHECHTER_MAX_LUMINOSITY);
	h = (b - a) / (SCHECHTER_TABLE_SIZE - 1);
	aTable->itsLogL[0]	= a;
	aTable->itsCDF[0]	= 0.0;
	f0 = exp((anAlpha + 1.0) * a - exp(a));
	for (i = 1; i < SCHECHTER_TABLE_SIZE; i++)
	{
		aTable->itsLogL[i]	= a + i * h;
		f1					= exp((anAlpha + 1.0) * aTable->itsLogL[i] - exp(aTable->itsLogL[i]));
		aTable->itsCDF[i]	= aTable->itsCDF[i - 1] + 0.5 * h * (f0 + f1);
		f0					= f1;
	}
	for (i = 1; i < SCHECHTER_TABLE_SIZE; i++)
		aTable->itsCDF[i] /= aTable->itsCDF[SCHECHTER_TABLE_SIZE - 1];
}

static double SchechterInverse(
	const SchechterTable	*aTable,
	double					u)	//	in [0, 1)
{
	//	L/L* with cumulative fraction u, interpolated linearly in ln L between the table's points.
	unsigned int	lo,
					hi,
					mid;
	double			c0,
					c1;

	lo = 0;
	hi = SCHECHTER_TABLE_SIZE - 1;
	while (hi - lo > 1)
	{
		mid = (lo + hi) / 2;
		if (aTable->itsCDF[mid] <= u)
			lo = mid;
		else
			hi = mid;
	}
	c0 = aTable->itsCDF[lo];
	c1 = aTable->itsCDF[hi];
	return exp(aTable->itsLogL[lo]
			+ (c1 > c0 ? (u - c0) / (c1 - c0) : 0.0) * (aTable->itsLogL[hi] - aTable->itsLogL[lo]));
}

double SchechterFraction(
	double	anAlpha,
	double	aFaintLimit,	//	magnitudes below L*
	double	aLuminosity)	//	L/L*
{
	//	The fraction of a Schechter population (as RefreshVariety() draws it) fainter than aLuminosity,
	//	by Simpson's rule on a fine grid in ln L, independent of the table above (for the tests).
	double			a,
					b,
					t,
					h,
					theSum,
					theTotal;
	unsigned int	i,
					n;

	a = -0.4 * aFaintLimit * log(10.0);
	b = log(SCHECHTER_MAX_LUMINOSITY);
	if ( ! (aLuminosity > exp(a)) )
		return 0.0;
	if (aLuminosity >= SCHECHTER_MAX_LUMINOSITY)
		return 1.0;
	n = 20000;	//	even
	theTotal = 0.0;
	theSum = 0.0;
	h = (b - a) / n;
	for (i = 0; i <= n; i++)
	{
		t = a + i * h;
		theTotal += (i == 0 || i == n ? 1.0 : (i % 2 != 0 ? 4.0 : 2.0)) * exp((anAlpha + 1.0) * t - exp(t));
	}
	h = (log(aLuminosity) - a) / n;
	for (i = 0; i <= n; i++)
	{
		t = a + i * h;
		theSum += (i == 0 || i == n ? 1.0 : (i % 2 != 0 ? 4.0 : 2.0)) * exp((anAlpha + 1.0) * t - exp(t));
	}
	return (theSum * (log(aLuminosity) - a)) / (theTotal * (b - a));
}

void VarietyTint(
	double	aParameter,		//	-1 (blue) to +1 (red), 0 for none
	float	aTint[3])
{
	//	A color factor towards red (old stars) or blue (young stars), scaled to luminance 1
	//	(Rec. 709 weights for linear RGB), so that the tint leaves the brightness as it was.
	static const double	theRed[3]	= {1.00, 0.62, 0.38},
						theBlue[3]	= {0.62, 0.78, 1.00};
	const double		*theEnd;
	double				a,
						rgb[3],
						Y;
	unsigned int		k;

	theEnd	= (aParameter >= 0.0 ? theRed : theBlue);
	a		= fmin(fabs(aParameter), 1.0);
	for (k = 0; k < 3; k++)
		rgb[k] = 1.0 + a * (theEnd[k] - 1.0);
	Y = 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2];
	for (k = 0; k < 3; k++)
		aTint[k] = (float) (rgb[k] / Y);
}

static void RandomTurn(
	double	u1,
	double	u2,
	double	u3,
	double	aTurn[3][3])	//	output:  aTurn[i][j] = row i, column j
{
	//	A rotation uniform over all rotations, from three uniform numbers, by Shoemake's
	//	unit quaternion (x, y, z, w).
	double	s1,
			s2,
			x,
			y,
			z,
			w;

	s1 = sqrt(1.0 - u1);
	s2 = sqrt(u1);
	x = s1 * sin(2.0 * PI * u2);
	y = s1 * cos(2.0 * PI * u2);
	z = s2 * sin(2.0 * PI * u3);
	w = s2 * cos(2.0 * PI * u3);
	aTurn[0][0] = 1.0 - 2.0*(y*y + z*z);	aTurn[0][1] = 2.0*(x*y - z*w);			aTurn[0][2] = 2.0*(x*z + y*w);
	aTurn[1][0] = 2.0*(x*y + z*w);			aTurn[1][1] = 1.0 - 2.0*(x*x + z*z);	aTurn[1][2] = 2.0*(y*z - x*w);
	aTurn[2][0] = 2.0*(x*z - y*w);			aTurn[2][1] = 2.0*(y*z + x*w);			aTurn[2][2] = 1.0 - 2.0*(x*x + y*y);
}

void RefreshVariety(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	//	Draw the row's VARIETY_POOL_SIZE entries (see ObjectVariety).  Without variety
	//	every entry is the identity:  no turn, luminosity and size 1, round, no tint.
	ObjectSettings	*theRow;
	ObjectVariety	*theEntry;
	SchechterTable	theSchechter,	//	32 KB
					*theTable	= NULL;
	uint64_t		theTurnKey,
					theFlatKey,
					theBrightKey,
					theSizeKey,
					theColorKey,
					theVariantKey;
	double			theTurn[3][3],
					L,
					theSize,
					c;
	unsigned int	i,
					j,
					k;

	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	theRow = &md->itsObjects[aSlot];

	if (theRow->itsBrightnessLaw == BrightnessSchechter)
	{
		theTable = &theSchechter;
		MakeSchechterTable(theRow->itsSchechterAlpha, theRow->itsSchechterFaintLimit, theTable);
	}

	theTurnKey		= VarietyKey(theRow, aSlot, VARIETY_TAG_TURN);
	theFlatKey		= VarietyKey(theRow, aSlot, VARIETY_TAG_FLATTENING);
	theBrightKey	= VarietyKey(theRow, aSlot, VARIETY_TAG_BRIGHTNESS);
	theSizeKey		= VarietyKey(theRow, aSlot, VARIETY_TAG_SIZE);
	theColorKey		= VarietyKey(theRow, aSlot, VARIETY_TAG_COLOR);
	theVariantKey	= VarietyKey(theRow, aSlot, VARIETY_TAG_VARIANT);

	for (i = 0; i < VARIETY_POOL_SIZE; i++)
	{
		theEntry = &md->itsVariety[aSlot][i];

		//	orientation, and an elliptical galaxy's flattening
		if (theRow->itsOrientation == OrientationRandom)
		{
			RandomTurn(	VarietyUniform(theTurnKey, i, 0),
						VarietyUniform(theTurnKey, i, 1),
						VarietyUniform(theTurnKey, i, 2), theTurn);
			theEntry->itsFlattening = (float) (MIN_FLATTENING + (1.0 - MIN_FLATTENING) * VarietyUniform(theFlatKey, i, 0));
		}
		else
		{
			for (j = 0; j < 3; j++)
				for (k = 0; k < 3; k++)
					theTurn[j][k] = (j == k ? 1.0 : 0.0);
			theEntry->itsFlattening = 1.0f;
		}

		//	brightness, as a factor of the row's luminosity
		switch (theRow->itsBrightnessLaw)
		{
			case BrightnessLogNormal:
				L = pow(10.0, -0.4 * theRow->itsBrightnessSpread * VarietyNormal(theBrightKey, i, 0));
				break;
			case BrightnessSchechter:
				L = (theTable != NULL ? SchechterInverse(theTable, VarietyUniform(theBrightKey, i, 0)) : 1.0);
				break;
			default:
				L = 1.0;
				break;
		}

		//	size, as a factor of the row's size
		switch (theRow->itsSizeLaw)
		{
			case SizeRandom:
				theSize = pow(10.0, theRow->itsSizeSpread * VarietyNormal(theSizeKey, i, 0));
				break;
			case SizeTied:
				theSize = pow(L, theRow->itsSizeExponent) * pow(10.0, theRow->itsSizeSpread * VarietyNormal(theSizeKey, i, 0));
				break;
			default:
				theSize = 1.0;
				break;
		}
		theSize = ClampVarietyValue(theSize, MIN_VARIETY_SIZE, MAX_VARIETY_SIZE);

		//	color
		switch (theRow->itsColorLaw)
		{
			case ColorTint:
				c = theRow->itsColorSpread * VarietyNormal(theColorKey, i, 0);
				break;
			case ColorTwoPopulations:
				c = (VarietyUniform(theColorKey, i, 2) < theRow->itsRedFraction ? 0.6 : -0.4)
				  + theRow->itsColorSpread * VarietyNormal(theColorKey, i, 0);
				break;
			default:
				c = 0.0;
				break;
		}
		c = ClampVarietyValue(c, -1.0, 1.0);
		VarietyTint(c, theEntry->itsTint);

		//	the matrix, by columns:  column k is the turn's column k times the size
		for (k = 0; k < 3; k++)
			for (j = 0; j < 3; j++)
				theEntry->itsMatrix[3*k + j] = (float) (theTurn[j][k] * theSize);
		theEntry->itsLuminosity	= (float) L;
		theEntry->itsSize		= (float) theSize;
		theEntry->itsVariant	= IrregularImage(theRow->itsIrregularImages, VarietyUniform(theVariantKey, i, 0));	//	the irregular galaxy's image
	}

	md->itsVarietyChangeCount++;
}

void RefreshAllVariety(
	ModelData	*md)
{
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		RefreshVariety(md, (ObjectSlot) s);
}

static void VarietySettingChanged(
	ModelData	*md,
	ObjectSlot	aSlot)
{
	FitRowVarietySettings(&md->itsObjects[aSlot], aSlot);
	RefreshVariety(md, aSlot);
	md->itsChangeCount++;
}

void SetRowOrientation(
	ModelData			*md,
	ObjectSlot			aSlot,
	ObjectOrientation	anOrientation)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsOrientation = anOrientation;
	VarietySettingChanged(md, aSlot);
}

void SetRowBrightness(
	ModelData		*md,
	ObjectSlot		aSlot,
	BrightnessLaw	aLaw,
	double			aSpread,		//	log-normal:  magnitudes
	double			anAlpha,		//	Schechter:  the faint-end slope
	double			aFaintLimit)	//		and the faint limit, in magnitudes below L*
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsBrightnessLaw			= aLaw;
	md->itsObjects[aSlot].itsBrightnessSpread		= aSpread;
	md->itsObjects[aSlot].itsSchechterAlpha			= anAlpha;
	md->itsObjects[aSlot].itsSchechterFaintLimit	= aFaintLimit;
	VarietySettingChanged(md, aSlot);
}

void SetRowSize(
	ModelData	*md,
	ObjectSlot	aSlot,
	SizeLaw		aLaw,
	double		aSpread,	//	dex
	double		anExponent)	//	tied to brightness:  beta
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsSizeLaw		= aLaw;
	md->itsObjects[aSlot].itsSizeSpread		= aSpread;
	md->itsObjects[aSlot].itsSizeExponent	= anExponent;
	VarietySettingChanged(md, aSlot);
}

void SetRowColor(
	ModelData	*md,
	ObjectSlot	aSlot,
	ColorLaw	aLaw,
	double		aSpread,
	double		aRedFraction)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsColorLaw		= aLaw;
	md->itsObjects[aSlot].itsColorSpread	= aSpread;
	md->itsObjects[aSlot].itsRedFraction	= aRedFraction;
	VarietySettingChanged(md, aSlot);
}

void SetRowOwnObjects(
	ModelData	*md,
	ObjectSlot	aSlot,
	bool		anOwnFlag)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsOwnObjects = anOwnFlag;
	VarietySettingChanged(md, aSlot);
}

void SetRowVarietySeed(
	ModelData		*md,
	ObjectSlot		aSlot,
	unsigned int	aSeed)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS)
		return;
	md->itsObjects[aSlot].itsVarietySeed = aSeed;
	VarietySettingChanged(md, aSlot);
}



#pragma mark -
#pragma mark the irregular galaxy (version 6.1, step 8)

//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's images, real Hubble and Webb
//	images of peculiar galaxies, three of each of eight types, cut out of their published images,
//	the sky around them and the foreground stars removed.  They are the cells of the texture
//	"irregular galaxies" (see IRREGULAR_ATLAS_COLUMNS), in this order.  Each image's light is set
//	by GPU_IRREGULAR_LIGHT_FACTORS (see CurvedSpacesGPUDefinitions.h), so that all of them give
//	the same total light.  The credits are those of the images' NASA pages.

const IrregularTypeInfo	gIrregularTypes[NUM_IRREGULAR_TYPES] =
{
	{"Dwarfs",			"Dwarf irregulars"			},
	{"CompactDwarfs",	"Blue compact dwarfs"		},
	{"Pairs",			"Colliding pairs"			},
	{"Rings",			"Ring galaxies"				},
	{"PolarRings",		"Polar rings"				},
	{"Mergers",			"Mergers"					},
	{"Jellyfish",		"Jellyfish galaxies"		},
	{"Distorted",		"Distorted by encounters"	}
};

const IrregularGalaxyInfo	gIrregularGalaxies[NUM_IRREGULAR_VARIANTS] =
{
	{"NGC1427A",	"NGC 1427A",
		"irregular galaxy plunging into the Fornax galaxy cluster",
		"NASA, ESA, and The Hubble Heritage Team (STScI / AURA); Acknowledgment: M. Gregg (Univ. Calif.-Davis and Inst. for Geophysics and Planetary Physics, Lawrence Livermore Natl. Lab.)",
		0},
	{"NGC4485",	"NGC 4485",
		"irregular dwarf galaxy, disturbed by its neighbor NGC 4490",
		"NASA and ESA; Acknowledgment: T. Roberts (Durham University, UK), D. Calzetti (University of Massachusetts) and the LEGUS Team, R. Tully (University of Hawaii), and R. Chandar (University of Toledo)",
		0},
	{"NGC4214",	"NGC 4214",
		"dwarf irregular galaxy with young star clusters",
		"NASA, ESA, and the Hubble Heritage (STScI / AURA)- ESA /Hubble Collaboration; Acknowledgment: R. O'Connell (University of Virginia) and the WFC3 Scientific Oversight Committee",
		0},
	{"IZw18",	"I Zwicky 18",
		"blue compact dwarf galaxy",
		"NASA, ESA, and A. Aloisi (Space Telescope Science Institute, Baltimore, Md., and European Space Agency)",
		1},
	{"Henize2-10",	"Henize 2-10",
		"dwarf starburst galaxy",
		"NASA, ESA, Zachary Schutte (XGI), Amy Reines (XGI); Image Processing: Alyssa Pagan (STScI)",
		1},
	{"Mrk209",	"Markarian 209",
		"blue compact dwarf galaxy",
		"ESA/Hubble & NASA Acknowledgement: Nick Rose",
		1},
	{"Antennae",	"Antennae (NGC 4038/4039)",
		"two colliding spiral galaxies",
		"NASA, ESA, and the Hubble Heritage Team (STScI/AURA)-ESA/Hubble Collaboration; Acknowledgment: B. Whitmore (Space Telescope Science Institute)",
		2},
	{"Mice",	"Mice (NGC 4676)",
		"two colliding galaxies with long tidal tails",
		"NASA, H. Ford (JHU), G. Illingworth (UCSC/LO), M.Clampin (STScI), G. Hartig (STScI), the ACS Science Team, and ESA; The ACS Science Team: H. Ford, G. Illingworth, M. Clampin, G. Hartig, T. Allen, K. Anderson, F. Bartko, N. Benitez, J. Blakeslee, R. Bouwens, T. Broadhurst, R. Brown, C. Burrows, D. Campbell, E. Cheng, N. Cross, P. Feldman, M. Franx, D. Golimowski, C. Gronwall, R. Kimble, J. Krist, M. Lesser, D. Magee, A. Martel, W. J. McCann, G. Meurer, G. Miley, M. Postman, P. Rosati, M. Sirianni, W. Sparks, P. Sullivan, H. Tran, Z. Tsvetanov, R. White, and R. Woodruff.",
		2},
	{"Arp273",	"Arp 273",
		"two interacting galaxies",
		"NASA, ESA, and the Hubble Heritage Team (STScI / AURA)",
		2},
	{"Cartwheel",	"Cartwheel",
		"ring galaxy formed by a collision; Webb infrared image",
		"Image: NASA, ESA, CSA, STScI, Webb ERO Production Team",
		3},
	{"Hoag",	"Hoag's Object",
		"ring of blue stars around a yellow nucleus",
		"NASA and The Hubble Heritage Team (STScI / AURA); Acknowledgment: Ray A. Lucas (STScI / AURA)",
		3},
	{"Arp147",	"Arp 147",
		"collisional ring galaxy and the galaxy that passed through it",
		"NASA, ESA, and M. Livio (STScI)",
		3},
	{"NGC4650A",	"NGC 4650A",
		"polar ring galaxy",
		"NASA, Hubble Heritage Project",
		4},
	{"Arp230",	"Arp 230",
		"galaxy with a polar ring",
		"ESA/Hubble & NASA, Acknowledgement: Flickr user Det58",
		4},
	{"NGC660",	"NGC 660",
		"polar ring galaxy",
		"Hubble/NASA/European Space Agency",
		4},
	{"Arp220",	"Arp 220",
		"two galaxies merging",
		"NASA, ESA, the Hubble Heritage (STScI / AURA)- ESA /Hubble Collaboration, and A. Evans (University of Virginia, Charlottesville/NRAO/Stony Brook University)",
		5},
	{"NGC6240",	"NGC 6240",
		"two galaxies merging, with two nuclei",
		"NASA, ESA, the Hubble Heritage (STScI / AURA)- ESA /Hubble Collaboration, and A. Evans (University of Virginia, Charlottesville/NRAO/Stony Brook University)",
		5},
	{"NGC3256",	"NGC 3256",
		"remnant of a galaxy merger",
		"Image: NASA, ESA, Hubble Heritage–ESA/Hubble Collaboration, Aaron Evans (UVA, NRAO, State University of New York at Stony Brook)",
		5},
	{"ESO137-001",	"ESO 137-001",
		"galaxy losing its gas in the Norma cluster",
		"NASA, ESA, and the Hubble Heritage Team (STScI / AURA); Acknowledgment: M. Sun (University of Alabama, Huntsville)",
		6},
	{"D100",	"D100",
		"galaxy in the Coma cluster, its dust being stripped",
		"NASA, ESA, M. Sun (University of Alabama), and W. Cramer and J. Kenney (Yale University)",
		6},
	{"CometGalaxy",	"Comet Galaxy",
		"galaxy being stripped by the cluster Abell 2667",
		"NASA, ESA, and J. -P. Kneib (Laboratorie d'Astrophysique de Marseille)",
		6},
	{"Tadpole",	"Tadpole (UGC 10214)",
		"galaxy with a long tidal tail",
		"NASA, H. Ford (JHU), G. Illingworth (UCSC/LO), M.Clampin (STScI), G. Hartig (STScI), the ACS Science Team, and ESA; The ACS Science Team: H. Ford, G. Illingworth, M. Clampin, G. Hartig, T. Allen, K. Anderson, F. Bartko, N. Benitez, J. Blakeslee, R. Bouwens, T. Broadhurst, R. Brown, C. Burrows, D. Campbell, E. Cheng, N. Cross, P. Feldman, M. Franx, D. Golimowski, C. Gronwall, R. Kimble, J. Krist, M. Lesser, D. Magee, A. Martel, W. J. McCann, G. Meurer, G. Miley, M. Postman, P. Rosati, M. Sirianni, W. Sparks, P. Sullivan, H. Tran, Z. Tsvetanov, R. White, and R. Woodruff.",
		7},
	{"ESO510-G13",	"ESO 510-G13",
		"edge-on galaxy with a warped dust disk",
		"NASA and The Hubble Heritage Team (STScI / AURA); Acknowledgment: C. Conselice (U. Wisconsin/ STScI)",
		7},
	{"Arp148",	"Arp 148",
		"collision remnant:  a ring and an elongated companion",
		"NASA, ESA, the Hubble Heritage (STScI / AURA)- ESA /Hubble Collaboration, and A. Evans (University of Virginia, Charlottesville/NRAO/Stony Brook University)",
		7}
};

bool IrregularImagesValid(
	int	aChoice)
{
	return aChoice == IRREGULAR_IMAGES_ALL
		|| (aChoice >= 0 && aChoice < NUM_IRREGULAR_TYPES)
		|| (aChoice >= IRREGULAR_IMAGES_GALAXY(0) && aChoice < IRREGULAR_IMAGES_GALAXY(NUM_IRREGULAR_VARIANTS));
}

unsigned int IrregularImageCount(	//	the number of images to draw from
	int	aChoice)
{
	if (aChoice >= 0 && aChoice < NUM_IRREGULAR_TYPES)
		return IRREGULAR_PER_TYPE;
	if (aChoice >= IRREGULAR_IMAGES_GALAXY(0) && aChoice < IRREGULAR_IMAGES_GALAXY(NUM_IRREGULAR_VARIANTS))
		return 1;
	return NUM_IRREGULAR_VARIANTS;
}

unsigned int IrregularImage(	//	the image that a uniform number in [0, 1) picks
	int		aChoice,
	double	aUniform)
{
	unsigned int	n,
					k;
	double			u;

	n = IrregularImageCount(aChoice);
	u = aUniform * n;
	k = (u > 0.0 ? (unsigned int) fmin(u, n - 1.0) : 0);	//	rounding, or a number outside [0, 1) (NaN to 0),
															//		clamped before the conversion
	if (aChoice >= 0 && aChoice < NUM_IRREGULAR_TYPES)
		return IRREGULAR_PER_TYPE * (unsigned int) aChoice + k;
	if (aChoice >= IRREGULAR_IMAGES_GALAXY(0) && aChoice < IRREGULAR_IMAGES_GALAXY(NUM_IRREGULAR_VARIANTS))
		return (unsigned int) (aChoice - IRREGULAR_IMAGES_GALAXY(0));
	return k;
}

const char *IrregularImagesKey(	//	for the settings:  "All", a type's key or a galaxy's
	int	aChoice)
{
	if (aChoice >= 0 && aChoice < NUM_IRREGULAR_TYPES)
		return gIrregularTypes[aChoice].itsKey;
	if (aChoice >= IRREGULAR_IMAGES_GALAXY(0) && aChoice < IRREGULAR_IMAGES_GALAXY(NUM_IRREGULAR_VARIANTS))
		return gIrregularGalaxies[aChoice - IRREGULAR_IMAGES_GALAXY(0)].itsKey;
	return "All";
}

int IrregularImagesFromKey(
	const char	*aKey)
{
	unsigned int	i;

	if (aKey == NULL)
		return -2;
	if (strcmp(aKey, "All") == 0)
		return IRREGULAR_IMAGES_ALL;
	for (i = 0; i < NUM_IRREGULAR_TYPES; i++)
		if (strcmp(aKey, gIrregularTypes[i].itsKey) == 0)
			return (int) i;
	for (i = 0; i < NUM_IRREGULAR_VARIANTS; i++)
		if (strcmp(aKey, gIrregularGalaxies[i].itsKey) == 0)
			return IRREGULAR_IMAGES_GALAXY(i);
	return -2;
}

void SetRowIrregularImages(
	ModelData	*md,
	ObjectSlot	aSlot,
	int			aChoice)
{
	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS || ! IrregularImagesValid(aChoice))
		return;
	md->itsObjects[aSlot].itsIrregularImages = aChoice;
	VarietySettingChanged(md, aSlot);
}
