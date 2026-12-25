//	test-dense-rows.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.12).  See "Read Me - Tests.txt".
//
//	Test 20:  rows of up to 1,024 objects a tile in every view, and the frame budget ("the dense rows
//	and the frame budget" in CurvedSpacesOptions.c, and WriteWideFills() in CurvedSpacesDirichlet.c).
//	1.  The solid angle of the directions in which the view keeps a tile (KeptSolidAngle()):  at σ = 0
//	    against the exact solid angle of the view's pyramid, 4 asin(sin a sin b);  at every σ against a
//	    computation of the test's own, which cuts the sphere into circles about the x axis rather than
//	    the z axis, finds each circle's kept arcs exactly from the five planes, and integrates between the
//	    heights of the region's corners and of its edges' extremes;  and it grows with σ and with the view.
//	2.  The depth (DenseRowsDepth()) gives back the number of tiles asked for (ExpectedTilesWithin()),
//	    is endless exactly when the view keeps fewer tiles, and grows with the number and as the view
//	    narrows, and shrinks as the tiles' reach grows;  the number of tiles within a distance against an
//	    integral of the test's own;  and the time the depth takes.
//	3.  The number of tiles that the view keeps within a distance, against the tiles that
//	    CullAndSortVisibleCells() keeps in real spaces, for observers placed uniformly in the central tile
//	    and turned at random.  For such observers the mean number of tiles within distance r in any region
//	    that moves with the observer is exactly the tiles' density times the region's volume, so the share
//	    of all the tiles within r that the view keeps must be, on average, the share of the volume, whatever
//	    the density;  and the program's density (itsTilesPerUnitVolume) is checked against the count itself.
//	    In a spherical space every tile is kept.
//	4.  The cut (CutDenseRows()) in real spaces:  never more objects of the rows than the budget;  the tiles
//	    that show them are the nearest, within the depth, and the next one lies beyond it unless the budget
//	    itself stopped them;  the plain and reflected tiles among them;  the tiles within the depth on
//	    average, against the budget's aim;  and no cut when the rows' counts fit 64, as before, or in the
//	    de Sitter view of a hyperbolic space, which gathers its own objects.  The objects per tile
//	    (DenseObjectsPerTile()) in a few plain settings.
//	5.  The numbers in full that the GPU reads for a row of more than 127 a tile (WriteWideFills()), against
//	    CellSeveralCount(), in the three orders of the tiles' matrices.
//
//	usage:	test-dense-rows angle													parts 1 and 2
//			test-dense-rows tiles <space.gen> <build radius> <depth> <observers> ...	part 3, for each space
//			test-dense-rows cut <space.gen> <build radius> <depth> <observers> ...		parts 4 and 5, for each space
#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <time.h>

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

static uint64_t	gRandom = 0x2545F4914F6CDD1Dull;
static double Random(void)	//	in [0, 1), the same numbers on every run
{
	gRandom ^= gRandom << 13;
	gRandom ^= gRandom >> 7;
	gRandom ^= gRandom << 17;
	return (double) (gRandom >> 11) * (1.0 / 9007199254740992.0);
}

static double LogUniform(double aLow, double aHigh)
{
	return aLow * pow(aHigh / aLow, Random());
}

static double Seconds(void)
{
	struct timespec	t;

	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + 1.0e-9 * t.tv_nsec;
}


//	------------------------------------------------------------------
//	The test's own integrals:  the adaptive 15-point Gauss-Kronrod rule
//	------------------------------------------------------------------

//	The Kronrod nodes on [0, 1) and their weights, and the weights of the 7-point Gauss rule at the
//	odd-numbered nodes (as in QUADPACK's QK15).
static const double	gKronrodNodes[8]	=	{0.991455371120812639206854697526329, 0.949107912342758524526189684047851,
											 0.864864423359769072789712788640926, 0.741531185599394439863864773280788,
											 0.586087235467691130294144845693013, 0.405845151377397166906606412076961,
											 0.207784955007898467600689403773245, 0.0},
					gKronrodWeights[8]	=	{0.022935322010529224963732008058970, 0.063092092629978553290700663189204,
											 0.104790010322250183839876322541518, 0.140653259715525918745189590510238,
											 0.169004726639267902826583426598550, 0.190350578064785409913256402421014,
											 0.204432940075298892414161999234649, 0.209482141084727828012999174891714},
					gGaussWeights[4]	=	{0.129484966168869693270611432679082, 0.279705391489276667901467771423780,
											 0.381830050505118944950369775488975, 0.417959183673469387755102040816327};

typedef double (*Integrand)(double x, const void *aContext);

//	The evaluations left to the integral under way, and the most that one has taken.  A program broken on
//	purpose (see support/breakages.py) can give an integrand that the rule never settles, so that it
//	halves its intervals down to the last bit all along the way and takes hours;  the integral then gives
//	up at OWN_INTEGRAL_EVALUATIONS and gives no number, which fails its check at once, and the test's
//	later integrals give none either, as they would only take as long.  (The program as it is needs at
//	most about 6,000 evaluations for one.)
#define OWN_INTEGRAL_EVALUATIONS	100000ul
static unsigned long	gEvaluationsLeft	= 0,
						gMostEvaluations	= 0;
static bool				gGivenUp			= false;

static double Adaptive(Integrand f, const void *aContext, double a, double b, double aTolerance,
	unsigned int aMinDepth, unsigned int aMaxDepth)
{
	//	The integral of f from a to b:  the 15-point Kronrod rule, halving the interval wherever it and the
	//	7-point Gauss rule within it differ by more than the tolerance, which halves too.  The interval
	//	is halved aMinDepth times regardless, as the two rules may agree by chance over an interval in
	//	which f changes its shape.
	double			c = 0.5 * (a + b),
					h = 0.5 * (b - a),
					fc,
					K,
					G,
					f1,
					f2;
	unsigned int	j;

	if (aMinDepth > 0)
		return Adaptive(f, aContext, a, c, 0.5 * aTolerance, aMinDepth - 1, aMaxDepth - 1)
			 + Adaptive(f, aContext, c, b, 0.5 * aTolerance, aMinDepth - 1, aMaxDepth - 1);
	if (gEvaluationsLeft < 15)
	{
		gGivenUp = true;	//	see OWN_INTEGRAL_EVALUATIONS
		return NAN;
	}
	gEvaluationsLeft -= 15;
	fc	= f(c, aContext);
	K	= gKronrodWeights[7] * fc;
	G	= gGaussWeights[3] * fc;
	for (j = 0; j < 7; j++)
	{
		f1 = f(c - h * gKronrodNodes[j], aContext);
		f2 = f(c + h * gKronrodNodes[j], aContext);
		K += gKronrodWeights[j] * (f1 + f2);
		if (j % 2 == 1)
			G += gGaussWeights[j / 2] * (f1 + f2);
	}
	K *= h;
	G *= h;
	if (fabs(K - G) <= aTolerance || aMaxDepth == 0)
		return K;
	return Adaptive(f, aContext, a, c, 0.5 * aTolerance, 0, aMaxDepth - 1)
		 + Adaptive(f, aContext, c, b, 0.5 * aTolerance, 0, aMaxDepth - 1);
}

static double OwnIntegral(Integrand f, const void *aContext, double a, double b, double aTolerance,
	unsigned int aMinDepth, unsigned int aMaxDepth)
{
	//	One of the test's own integrals (see Adaptive()), within OWN_INTEGRAL_EVALUATIONS evaluations of f:
	//	no number if it takes more.
	double	theIntegral;

	if (gGivenUp)
		return NAN;
	gEvaluationsLeft	= OWN_INTEGRAL_EVALUATIONS;
	theIntegral			= Adaptive(f, aContext, a, b, aTolerance, aMinDepth, aMaxDepth);
	if (OWN_INTEGRAL_EVALUATIONS - gEvaluationsLeft > gMostEvaluations)
		gMostEvaluations = OWN_INTEGRAL_EVALUATIONS - gEvaluationsLeft;
	return theIntegral;
}


//	------------------------------------------------------------------
//	1.  The solid angle
//	------------------------------------------------------------------

//	The inward normals of the five planes that bound the kept directions, n·u ≥ -σ:  the front
//	(u_z > -σ) and the view's four sides, as MakeCullingHyperplanes() makes them, with tan a = aSlopeX
//	and tan b = aSlopeY.
static void KeptNormals(double aSlopeX, double aSlopeY, double n[5][3])
{
	double	ca = 1.0 / sqrt(1.0 + aSlopeX*aSlopeX),
			sa = aSlopeX * ca,
			cb = 1.0 / sqrt(1.0 + aSlopeY*aSlopeY),
			sb = aSlopeY * cb;

	n[0][0] = 0.0;	n[0][1] = 0.0;	n[0][2] = 1.0;
	n[1][0] = -ca;	n[1][1] = 0.0;	n[1][2] = sa;
	n[2][0] = +ca;	n[2][1] = 0.0;	n[2][2] = sa;
	n[3][0] = 0.0;	n[3][1] = -cb;	n[3][2] = sb;
	n[4][0] = 0.0;	n[4][1] = +cb;	n[4][2] = sb;
}

//	Arcs of the circle θ in [0, 2π), as a list of disjoint intervals.
typedef struct
{
	unsigned int	itsNum;
	double			itsArcs[16][2];
} ArcList;

static void IntersectArcs(ArcList *aList, double aStart, double aLength)
{
	//	Keep only the parts of aList within the arc from aStart, of length aLength (0 to 2π).
	ArcList			theResult;
	double			thePieces[2][2],
					lo,
					hi;
	unsigned int	theNumPieces,
					i,
					j;

	aStart = fmod(aStart, 2.0 * PI);
	if (aStart < 0.0)
		aStart += 2.0 * PI;
	thePieces[0][0] = aStart;
	if (aStart + aLength <= 2.0 * PI)
	{
		thePieces[0][1]	= aStart + aLength;
		theNumPieces	= 1;
	}
	else
	{
		thePieces[0][1]	= 2.0 * PI;
		thePieces[1][0]	= 0.0;
		thePieces[1][1]	= aStart + aLength - 2.0 * PI;
		theNumPieces	= 2;
	}

	theResult.itsNum = 0;
	for (i = 0; i < aList->itsNum; i++)
		for (j = 0; j < theNumPieces; j++)
		{
			lo = fmax(aList->itsArcs[i][0], thePieces[j][0]);
			hi = fmin(aList->itsArcs[i][1], thePieces[j][1]);
			if (hi > lo && theResult.itsNum < 16)
			{
				theResult.itsArcs[theResult.itsNum][0] = lo;
				theResult.itsArcs[theResult.itsNum][1] = hi;
				theResult.itsNum++;
			}
		}
	*aList = theResult;
}

static double KeptArcAboutX(const double n[5][3], double aSine, double x)
{
	//	The angle of the circle of the unit sphere at u_x = x, u = (x, ρ cos θ, ρ sin θ), whose points
	//	satisfy all five conditions n·u ≥ -σ.  Each reads ρ μ cos(θ - φ) ≥ -σ - n_x x, with
	//	(n_y, n_z) = μ (cos φ, sin φ), which holds on an arc about φ, everywhere, or nowhere.
	ArcList			theList;
	double			rho,
					mu,
					phi,
					c,
					t,
					theSum;
	unsigned int	k,
					i;

	rho = sqrt(fmax(0.0, 1.0 - x*x));
	theList.itsNum			= 1;
	theList.itsArcs[0][0]	= 0.0;
	theList.itsArcs[0][1]	= 2.0 * PI;
	for (k = 0; k < 5; k++)
	{
		mu	= sqrt(n[k][1]*n[k][1] + n[k][2]*n[k][2]);
		phi	= atan2(n[k][2], n[k][1]);
		c	= - aSine - n[k][0] * x;
		if (rho * mu == 0.0)
		{
			if (c > 0.0)
				return 0.0;
			continue;
		}
		t = c / (rho * mu);
		if (t <= -1.0)
			continue;	//	the whole circle
		if (t >= 1.0)
			return 0.0;	//	none of it
		IntersectArcs(&theList, phi - acos(t), 2.0 * acos(t));
	}

	theSum = 0.0;
	for (i = 0; i < theList.itsNum; i++)
		theSum += theList.itsArcs[i][1] - theList.itsArcs[i][0];
	return theSum;
}

static int CompareDoubles(const void *p1, const void *p2)
{
	double	a = *(const double *) p1,
			b = *(const double *) p2;

	return (a < b ? -1 : (a > b ? +1 : 0));
}

typedef struct
{
	const double	(*itsNormals)[3];
	double			itsSine,
					itsStart,
					itsLength;
} PieceAboutX;

static double PieceIntegrand(double t, const void *aContext)
{
	//	The angle that the circle at x keeps, times dx/dt, with x = x₀ + (x₁ - x₀)(3t² - 2t³).
	const PieceAboutX	*p = aContext;

	return p->itsLength * 6.0 * t * (1.0 - t)
		* KeptArcAboutX(p->itsNormals, p->itsSine, p->itsStart + p->itsLength * t*t * (3.0 - 2.0*t));
}

static double SolidAngleAboutX(double aSlopeX, double aSlopeY, double aSine)
{
	//	The test's own solid angle:  by Archimedes' theorem, the integral over x from -1 to 1 of the angle
	//	that the circle at u_x = x keeps, taken piece by piece between the heights in x where that angle
	//	has corners:  the extremes in x of each plane's circle (where an arc appears or covers its circle)
	//	and the corners of the region, where two planes' circles cross (where two arcs' ends meet).  Each
	//	piece by the adaptive Gauss-Kronrod rule after the substitution x = x₀ + (x₁ - x₀)(3t² - 2t³),
	//	to about 1e-12 of the whole.  (Asked for less, a thin view's arcs, differences of nearly equal
	//	angles, are too rough at the last digits for the rule to settle.)
	double			n[5][3],
					theBreaks[64],
					r,
					g,
					alpha,
					gamma2,
					m[3],
					mLength,
					theRough = 0.0,
					theSum = 0.0;
	unsigned int	theNumBreaks,
					k,
					l,
					i,
					j;
	int				sign;
	PieceAboutX		thePiece;

	if (aSine >= 1.0)
		return 4.0 * PI;
	KeptNormals(aSlopeX, aSlopeY, n);
	theNumBreaks = 0;
	theBreaks[theNumBreaks++] = -1.0;
	theBreaks[theNumBreaks++] =  0.0;
	theBreaks[theNumBreaks++] = +1.0;
	r = sqrt(1.0 - aSine*aSine);
	for (k = 0; k < 5; k++)	//	each plane's circle:  center -σ n, radius √(1 - σ²), in the plane normal to n
		for (sign = -1; sign <= 1; sign += 2)
			theBreaks[theNumBreaks++] = - aSine * n[k][0] + sign * r * sqrt(fmax(0.0, 1.0 - n[k][0]*n[k][0]));
	for (k = 0; k < 5; k++)	//	the corners:  u = α (n_k + n_l) ± γ m, with m the unit vector normal to both
		for (l = k + 1; l < 5; l++)
		{
			g		= n[k][0]*n[l][0] + n[k][1]*n[l][1] + n[k][2]*n[l][2];
			alpha	= - aSine / (1.0 + g);
			gamma2	= 1.0 - 2.0 * aSine*aSine / (1.0 + g);
			if (gamma2 < 0.0)
				continue;
			m[0] = n[k][1]*n[l][2] - n[k][2]*n[l][1];
			m[1] = n[k][2]*n[l][0] - n[k][0]*n[l][2];
			m[2] = n[k][0]*n[l][1] - n[k][1]*n[l][0];
			mLength = sqrt(m[0]*m[0] + m[1]*m[1] + m[2]*m[2]);
			if (mLength == 0.0)
				continue;
			for (sign = -1; sign <= 1; sign += 2)
				theBreaks[theNumBreaks++] = alpha * (n[k][0] + n[l][0]) + sign * sqrt(gamma2) * m[0] / mLength;
		}
	for (i = 0; i < theNumBreaks; i++)
		theBreaks[i] = fmin(1.0, fmax(-1.0, theBreaks[i]));
	qsort(theBreaks, theNumBreaks, sizeof(double), CompareDoubles);

	//	A rough sum first, to set the tolerance.
	thePiece.itsNormals	= (const double (*)[3]) n;
	thePiece.itsSine	= aSine;
	for (j = 0; j < 2; j++)
	{
		theSum = 0.0;
		for (i = 0; i + 1 < theNumBreaks; i++)
		{
			if ( ! (theBreaks[i + 1] > theBreaks[i]) )
				continue;
			thePiece.itsStart	= theBreaks[i];
			thePiece.itsLength	= theBreaks[i + 1] - theBreaks[i];
			theSum += (j == 0 ? OwnIntegral(PieceIntegrand, &thePiece, 0.0, 1.0, INFINITY, 0, 0)
							  : OwnIntegral(PieceIntegrand, &thePiece, 0.0, 1.0, 1.0e-12 * theRough + 1.0e-300, 1, 50));
		}
		theRough = theSum;
	}
	return theSum;
}

static void TestSolidAngle(void)
{
	unsigned int	i,
					theBadExact = 0,
					theBadOwn = 0,
					theBadGrowth = 0;
	double			sx,
					sy,
					s,
					A,
					B,
					theExpected,
					theWorst = 0.0,
					theWorstExact = 0.0;

	printf("20, part 1.  The solid angle of the directions in which the view keeps a tile\n");

	//	σ = 0:  the view's pyramid
	for (i = 0; i < 4000; i++)
	{
		sx = LogUniform(1.0e-4, 30.0);
		sy = LogUniform(1.0e-4, 30.0);
		A = KeptSolidAngle(sx, sy, 0.0);
		theExpected = 4.0 * asin(sin(atan(sx)) * sin(atan(sy)));
		theWorstExact = fmax(theWorstExact, fabs(A - theExpected) / theExpected);
		CHECK_FEW(theBadExact, fabs(A - theExpected) <= 1.0e-9 * theExpected,
			"slopes %.6g and %.6g, σ = 0:  %.15g, not 4 asin(sin a sin b) = %.15g", sx, sy, A, theExpected);
	}

	//	every σ, against the test's own computation about the x axis
	for (i = 0; i < 600; i++)
	{
		sx = LogUniform(1.0e-3, 30.0);
		sy = LogUniform(1.0e-3, 30.0);
		switch (i % 4)
		{
			case 0:		s = 1.0e-6 * Random();			break;
			case 1:		s = 1.0 - 1.0e-6 * Random();	break;
			default:	s = Random();					break;
		}
		A = KeptSolidAngle(sx, sy, s);
		B = SolidAngleAboutX(sx, sy, s);
		theWorst = fmax(theWorst, fabs(A - B) / B);
		CHECK_FEW(theBadOwn, fabs(A - B) <= 1.0e-9 * B + 1.0e-13,
			"slopes %.6g and %.6g, σ = %.9g:  %.15g, but %.15g about the x axis", sx, sy, s, A, B);

		//	it grows with σ and with either slope
		CHECK_FEW(theBadGrowth,
			   KeptSolidAngle(sx, sy, fmin(1.0, s + 0.01)) >= A - 1.0e-12
			&& KeptSolidAngle(1.1 * sx, sy, s) >= A - 1.0e-12
			&& KeptSolidAngle(sx, 1.1 * sy, s) >= A - 1.0e-12,
			"slopes %.6g and %.6g, σ = %.9g:  the solid angle %.15g shrinks as σ or the view grows", sx, sy, s, A);
	}
	printf("    the view's pyramid at σ = 0, 4000 views:  worst error %.2g;  every σ against the test's own, 600 cases:  worst %.2g\n",
		theWorstExact, theWorst);

	//	the ends
	CHECK(KeptSolidAngle(1.0, 0.75, 1.0) == 4.0 * PI && KeptSolidAngle(1.0, 0.75, 7.0) == 4.0 * PI,
		"σ ≥ 1 isn't the whole sphere:  %.17g, %.17g", KeptSolidAngle(1.0, 0.75, 1.0), KeptSolidAngle(1.0, 0.75, 7.0));
	CHECK(KeptSolidAngle(1.0, 0.75, -0.5) == KeptSolidAngle(1.0, 0.75, 0.0)
	   && KeptSolidAngle(1.0, 0.75, NAN) == KeptSolidAngle(1.0, 0.75, 0.0),
		"σ below 0 or no number isn't taken as 0");
	CHECK(KeptSolidAngle(0.0, 0.75, 0.5) == 0.0 && KeptSolidAngle(1.0, -1.0, 0.5) == 0.0 && KeptSolidAngle(NAN, 1.0, 0.5) == 0.0,
		"a view of no width doesn't keep nothing");
}


//	------------------------------------------------------------------
//	2.  The depth
//	------------------------------------------------------------------

static double BallVolume(SpaceType aSpaceType, double r)
{
	switch (aSpaceType)
	{
		case SpaceSpherical:	r = fmin(r, PI);	return PI * (2.0*r - sin(2.0*r));
		case SpaceFlat:			return (4.0/3.0) * PI * r*r*r;
		default:				return PI * (sinh(2.0*r) - 2.0*r);
	}
}

typedef struct
{
	SpaceType	itsSpaceType;
	double		itsSlopeX,
				itsSlopeY,
				itsTileSine;
} ShellIntegrand;

static double ShellAt(double s, const void *aContext)
{
	const ShellIntegrand	*p = aContext;
	double					g = (p->itsSpaceType == SpaceHyperbolic ? sinh(s) : s);

	return g * g * KeptSolidAngle(p->itsSlopeX, p->itsSlopeY, p->itsTileSine / g);
}

static double OwnTilesWithin(SpaceType aSpaceType, double aDensity, double aSlopeX, double aSlopeY,
	double aTileRadius, double aTilingRadius, double aDistance)
{
	//	The test's own integral of the number of tiles kept within aDistance:  the ball within the tile's
	//	radius, then the integral of A(σ(s)) S(s) by the adaptive Gauss-Kronrod rule, to about 1e-13 of
	//	itself, which knows nothing of where A changes its shape (see MakeDenseShells() in
	//	CurvedSpacesOptions.c):  256 intervals at least, each halved further as the rule asks.
	ShellIntegrand	theShell;
	double			r,
					theRough;

	if (aSpaceType == SpaceSpherical)
		return aDensity * BallVolume(aSpaceType, aDistance);
	r = fmin(aDistance, aTilingRadius);
	if (r <= aTileRadius)
		return aDensity * BallVolume(aSpaceType, r);
	theShell.itsSpaceType	= aSpaceType;
	theShell.itsSlopeX		= aSlopeX;
	theShell.itsSlopeY		= aSlopeY;
	theShell.itsTileSine	= (aSpaceType == SpaceHyperbolic ? sinh(aTileRadius) : aTileRadius);
	theRough = BallVolume(aSpaceType, aTileRadius) + OwnIntegral(ShellAt, &theShell, aTileRadius, r, INFINITY, 0, 0);
	return aDensity * (BallVolume(aSpaceType, aTileRadius) + OwnIntegral(ShellAt, &theShell, aTileRadius, r, 1.0e-13 * theRough, 8, 60));
}

static void TestDepth(void)
{
	static const SpaceType	theTypes[3] = {SpaceHyperbolic, SpaceFlat, SpaceSpherical};
	unsigned int	i,
					theBadBack = 0,
					theBadEndless = 0,
					theBadGrowth = 0,
					theBadOwn = 0,
					theNumFinite = 0,
					theNumEndless = 0;
	SpaceType		t;
	double			theDensity,
					sx,
					sy,
					R,
					H,
					Rt,
					theAll,
					theTarget,
					d,
					N,
					theOwn,
					theWorstBack = 0.0,
					theWorstOwn = 0.0,
					theTime,
					theSlowest = 0.0;

	printf("20, part 2.  The depth that gives the number of tiles asked for\n");

	for (i = 0; i < 300; i++)
	{
		t			= theTypes[i % 3];
		theDensity	= LogUniform(0.05, 20.0);
		sx			= LogUniform(0.01, 3.0);
		sy			= sx * LogUniform(0.4, 2.5);
		R			= (t == SpaceSpherical ? 0.3 : LogUniform(0.2, 1.5));
		H			= (t == SpaceHyperbolic ? 1.0 + 7.0 * Random() : 1.0 + 25.0 * Random());
		Rt			= H + R;
		theAll		= ExpectedTilesWithin(t, theDensity, sx, sy, R, Rt, (t == SpaceSpherical ? PI : Rt));
		theTarget	= theAll * LogUniform(1.0e-4, 2.0);

		theTime	= Seconds();
		d		= DenseRowsDepth(t, theDensity, sx, sy, R, Rt, theTarget);
		theTime	= Seconds() - theTime;
		theSlowest = fmax(theSlowest, theTime);

		if (theTarget >= theAll * (1.0 + 1.0e-12))
		{
			theNumEndless++;
			CHECK_FEW(theBadEndless, isinf(d), "geometry %u:  %.6g tiles asked for, %.6g kept at most, but the depth is %.9g",
				(unsigned) t, theTarget, theAll, d);
			continue;
		}
		if (theTarget <= theAll * (1.0 - 1.0e-9))
		{
			theNumFinite++;
			N = ExpectedTilesWithin(t, theDensity, sx, sy, R, Rt, d);
			theWorstBack = fmax(theWorstBack, fabs(N - theTarget) / theTarget);
			CHECK_FEW(theBadBack, isfinite(d) && d > 0.0 && d <= (t == SpaceSpherical ? PI : Rt) && fabs(N - theTarget) <= 1.0e-9 * theTarget,
				"geometry %u, density %.6g, slopes %.6g and %.6g, R = %.6g, Rt = %.6g:  the depth %.12g gives %.12g tiles, not %.12g",
				(unsigned) t, theDensity, sx, sy, R, Rt, d, N, theTarget);

			//	more tiles, a narrower view, or a smaller reach:  deeper, or as deep within the rounding when
			//	the tiles kept don't change (within the tile's radius every direction is kept whatever the
			//	view, and just beyond it A(σ) doesn't depend on the view's sides yet)
			CHECK_FEW(theBadGrowth,
				   DenseRowsDepth(t, theDensity, sx, sy, R, Rt, 1.1 * theTarget) >= d
				&& DenseRowsDepth(t, theDensity, 0.5 * sx, 0.5 * sy, R, Rt, theTarget) >= d * (1.0 - 1.0e-12)
				&& (t == SpaceSpherical || DenseRowsDepth(t, theDensity, sx, sy, R + 0.2, Rt + 0.2, theTarget) <= d * (1.0 + 1.0e-12)),
				"geometry %u:  the depth %.9g doesn't move the right way", (unsigned) t, d);

			//	the number of tiles against the test's own integral, a few times
			if (i % 10 < 3)
			{
				N		= ExpectedTilesWithin(t, theDensity, sx, sy, R, Rt, 0.5 * (d + R));
				theOwn	= OwnTilesWithin(t, theDensity, sx, sy, R, Rt, 0.5 * (d + R));
				theWorstOwn = fmax(theWorstOwn, fabs(N - theOwn) / theOwn);
				CHECK_FEW(theBadOwn, fabs(N - theOwn) <= 1.0e-10 * theOwn,
					"geometry %u:  %.12g tiles within %.9g, but %.12g by the test's own integral", (unsigned) t, N, 0.5 * (d + R), theOwn);
			}
		}
	}
	printf("    %u depths:  the number of tiles given back to within %.2g;  %u endless where the view keeps fewer;  against the test's own integral, to within %.2g;  the slowest took %.1f ms\n",
		theNumFinite, theWorstBack, theNumEndless, theWorstOwn, 1000.0 * theSlowest);
	printf("    the test's own integrals took at most %lu evaluations each (they give up beyond %lu)\n",
		gMostEvaluations, (unsigned long) OWN_INTEGRAL_EVALUATIONS);
	CHECK( ! gGivenUp, "one of the test's own integrals gave up after %lu evaluations, and the later ones weren't worked out",
		(unsigned long) OWN_INTEGRAL_EVALUATIONS);
	CHECK(theNumFinite > 150 && theNumEndless > 20, "too few depths of either kind:  %u finite, %u endless", theNumFinite, theNumEndless);
	CHECK(theSlowest < 0.25, "a depth took %.0f ms", 1000.0 * theSlowest);

	//	the ends and the closed forms
	CHECK(DenseRowsDepth(SpaceHyperbolic, 1.0, 1.0, 0.6, 0.8, 4.0, 0.0) == 0.0
	   && DenseRowsDepth(SpaceHyperbolic, 1.0, 1.0, 0.6, 0.8, 4.0, -5.0) == 0.0,
		"no tiles asked for, but the depth isn't 0");
	CHECK(isinf(DenseRowsDepth(SpaceHyperbolic, 0.0, 1.0, 0.6, 0.8, 4.0, 10.0)), "no density of tiles, but the depth isn't endless");
	d = DenseRowsDepth(SpaceSpherical, 120.0 / (2.0 * PI * PI), 1.0, 0.6, 0.3, 0.0, 60.0);
	CHECK(fabs(120.0 * (2.0*d - sin(2.0*d)) / (2.0 * PI) - 60.0) < 1.0e-9 && fabs(d - 0.5 * PI) < 1.0e-12,
		"a spherical space of 120 tiles, half of them:  the depth is %.15g, not π/2", d);
	d = DenseRowsDepth(SpaceFlat, 2.0, 1.0, 0.6, 0.8, 4.0, 2.0 * (4.0/3.0) * PI * 0.5*0.5*0.5);
	CHECK(fabs(d - 0.5) < 1.0e-12, "flat space, within the tile's radius:  the depth is %.15g, not 0.5", d);
	CHECK(ExpectedTilesWithin(SpaceFlat, 2.0, 1.0, 0.6, 0.8, 4.0, 0.7) == 2.0 * (4.0/3.0) * PI * 0.7*0.7*0.7,
		"flat space, within the tile's radius:  not every direction");
	CHECK(ExpectedTilesWithin(SpaceHyperbolic, 1.0, 1.0, 0.6, 0.8, 4.0, 9.0) == ExpectedTilesWithin(SpaceHyperbolic, 1.0, 1.0, 0.6, 0.8, 4.0, 4.0),
		"tiles kept beyond the drawing depth");
}


//	------------------------------------------------------------------
//	Observers placed uniformly in the central tile
//	------------------------------------------------------------------

static double Distance(SpaceType aSpaceType, const double p[4], const double q[4])
{
	switch (aSpaceType)
	{
		case SpaceHyperbolic:
			return acosh(fmax(1.0, p[3]*q[3] - p[0]*q[0] - p[1]*q[1] - p[2]*q[2]));
		case SpaceFlat:
			return sqrt((p[0] - q[0])*(p[0] - q[0]) + (p[1] - q[1])*(p[1] - q[1]) + (p[2] - q[2])*(p[2] - q[2]));
		default:
			return acos(fmax(-1.0, fmin(1.0, p[0]*q[0] + p[1]*q[1] + p[2]*q[2] + p[3]*q[3])));
	}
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

static const double *CellCenter(Honeycomb *aHoneycomb, unsigned int i)
{
	return aHoneycomb->itsCells[i].itsCellCenterInWorldSpace.v;
}

static unsigned int NumNearCells(ModelData *md)
{
	//	The cells whose centers lie within twice the outradius of the basepoint:  the only ones that
	//	can be nearer than the basepoint to a point of the central tile.
	Honeycomb		*theHoneycomb = md->itsHoneycomb;
	double			R = DirichletDomainOutradius(md->itsDirichletDomain);
	unsigned int	n;

	for (n = 1; n < theHoneycomb->itsNumCells; n++)
		if (Distance(md->itsSpaceType, CellCenter(theHoneycomb, 0), CellCenter(theHoneycomb, n)) > 2.0 * R + 1.0e-9)
			break;
	return n;
}

static void PlaceObserver(ModelData *md, unsigned int aNumNear, Matrix *aPlacement, double aPosition[4])
{
	//	A place uniform in the central tile (the Dirichlet domain), by volume, turned at random:
	//	a place uniform in the ball of the tile's outradius R about the basepoint, kept only when
	//	no other tile's center lies nearer to it than the basepoint.  The distance s from the
	//	basepoint has density s² in flat space, sinh² s in a hyperbolic space and sin² s in a spherical
	//	space:  s = R ∛u, kept with probability (g(s)/s)² / (g(R)/R)².
	Honeycomb		*theHoneycomb = md->itsHoneycomb;
	SpaceType		t = md->itsSpaceType;
	double			R = DirichletDomainOutradius(md->itsDirichletDomain),
					s,
					theKeep,
					d0;
	Matrix			theTurn1,
					theTurn2,
					theStep;
	unsigned int	i,
					k;

	for ( ; ; )
	{
		s = R * cbrt(Random());
		switch (t)
		{
			case SpaceHyperbolic:	theKeep = (s > 0.0 ? pow((sinh(s) / s) / (sinh(R) / R), 2.0) : 0.0);	break;
			case SpaceSpherical:	theKeep = (s > 0.0 ? pow(sin(s) / s, 2.0) : 1.0);						break;
			default:				theKeep = 1.0;															break;
		}
		if (Random() >= theKeep)
			continue;
		RandomTurn(&theTurn1);
		RandomTurn(&theTurn2);
		Translation(t, s, &theStep);
		MatrixProduct(&theTurn1, &theStep, aPlacement);
		MatrixProduct(aPlacement, &theTurn2, aPlacement);
		for (k = 0; k < 4; k++)
			aPosition[k] = aPlacement->m[3][k];
		d0 = Distance(t, aPosition, CellCenter(theHoneycomb, 0));
		for (i = 1; i < aNumNear; i++)
			if (Distance(t, aPosition, CellCenter(theHoneycomb, i)) < d0)
				break;
		if (i == aNumNear)
			return;
	}
}

static double FormulaDepth(ModelData *md)
{
	//	the depth that CutDenseRows() worked out last, before the budget's own limit
	return md->itsDenseDepthMemo.itsDepth;
}

static void Thousands(unsigned int aNumber, char *aBuffer, size_t aSize)
{
	//	the number with a comma every three digits, as the legend writes it
	char	theDigits[32];
	size_t	theLength,
			i,
			j;

	snprintf(theDigits, sizeof(theDigits), "%u", aNumber);
	theLength = strlen(theDigits);
	for (i = 0, j = 0; i < theLength && j + 2 < aSize; i++)
	{
		if (i > 0 && (theLength - i) % 3 == 0)
			aBuffer[j++] = ',';
		aBuffer[j++] = theDigits[i];
	}
	aBuffer[j] = 0;
}

static bool LegendShowsCut(ModelData *md, const DenseRowsCut *aCut, bool *aRightFlag)
{
	//	The legend's line for the cut (with its r_max item only), and whether it says what it should:
	//	the depth of the budget's aim, or this frame's when the aim's is endless, and the budget.
	char			theLegend[LEGEND_TEXT_SIZE],
					theExpected[256],
					theBudget[32];
	unsigned int	theItems;
	DenseRowsCut	theCutBefore;
	const char		*theLine;

	theItems			= md->itsLegendItems;
	theCutBefore		= md->itsDenseCut;
	md->itsLegendItems	= LegendItemDrawDepth;
	md->itsDenseCut		= *aCut;
	LegendText(md, 0, theLegend, sizeof(theLegend));
	md->itsLegendItems	= theItems;
	md->itsDenseCut		= theCutBefore;

	Thousands(aCut->itsBudget, theBudget, sizeof(theBudget));
	snprintf(theExpected, sizeof(theExpected), "Several per tile to r = %.2f (at most %s a frame)",
		isfinite(aCut->itsAimDepth) ? aCut->itsAimDepth : aCut->itsDepth, theBudget);
	theLine		= strstr(theLegend, "Several per tile");
	*aRightFlag	= (theLine != NULL && strncmp(theLine, theExpected, strlen(theExpected)) == 0
				&& (theLine[strlen(theExpected)] == 0 || theLine[strlen(theExpected)] == '\n'));
	return theLine != NULL;
}

static double TilingRadius(ModelData *md)
{
	//	the farthest a tile's center may lie and be kept (see CullAndSortVisibleCells())
	return EffectiveHorizonRadius(md) + DirichletDomainOutradius(md->itsDirichletDomain);
}

static double ViewSlope(double aWidth, double aHeight, double aZoom, bool aWidthFlag)
{
	//	tan a or tan b, as MakeCullingHyperplanes() takes them
	return 0.5 * (aWidthFlag ? aWidth : aHeight) / (CharacteristicViewSize(aWidth, aHeight) * aZoom);
}


//	------------------------------------------------------------------
//	3.  The tiles kept within a distance, in real spaces
//	------------------------------------------------------------------

#define NUM_RADII	6

static void TestTiles(const char *aPath, double aBuildRadius, double aDepth, unsigned int aNumObservers)
{
	static const double	theViews[][3] = {{1600.0, 900.0, 1.0}, {900.0, 1600.0, 3.73}, {1600.0, 900.0, 22.9}};
	static const double	theReaches[2] = {0.0, 0.4};
	ModelData			*md;
	Honeycomb			*theHoneycomb;
	const char			*theName = SpaceName(aPath);
	SpaceType			t;
	Matrix				thePlacement,
						theViewMatrix;
	double				thePosition[4],
						H,
						R,
						Rt,
						theRadii[NUM_RADII],
						*theKept,		//	[observer][view][reach][radius]
						*theAll,		//	[observer][radius]
						d,
						sx,
						sy,
						theExpected,
						theShare,
						theMeanKept,
						theMeanAll,
						theVariance,
						theError,
						theDensity,
						theWorstSigmas = 0.0;
	unsigned int		theNumNear,
						theNumViews = sizeof(theViews) / sizeof(theViews[0]),
						o,
						v,
						e,
						j,
						i,
						theBad = 0;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	md->itsDepthTrim	= aDepth;
	t					= md->itsSpaceType;
	H					= EffectiveHorizonRadius(md);
	R					= DirichletDomainOutradius(md->itsDirichletDomain);
	Rt					= H + R;
	theHoneycomb		= md->itsHoneycomb;
	theNumNear			= NumNearCells(md);
	printf("20, part 3.  %s:  %u tiles, drawn to depth %.2f, tile radius R = %.4f, %u observers placed uniformly in the central tile\n",
		theName, theHoneycomb->itsNumCells, H, R, aNumObservers);
	CHECK(Distance(t, CellCenter(theHoneycomb, 0), CellCenter(theHoneycomb, 0)) == 0.0
	   && (t == SpaceFlat ? CellCenter(theHoneycomb, 0)[3] == 1.0 : fabs(CellCenter(theHoneycomb, 0)[3] - 1.0) < 1.0e-12),
		"%s:  the first cell isn't the central tile", theName);
	if (t != SpaceSpherical)
		CHECK(Distance(t, CellCenter(theHoneycomb, 0), CellCenter(theHoneycomb, theHoneycomb->itsNumCells - 1)) >= H + 2.0 * R,
			"%s:  the tiling isn't built far enough for the test (%.4f, not %.4f)", theName,
			Distance(t, CellCenter(theHoneycomb, 0), CellCenter(theHoneycomb, theHoneycomb->itsNumCells - 1)), H + 2.0 * R);

	for (j = 0; j < NUM_RADII; j++)
		theRadii[j] = (t == SpaceSpherical ? PI * (j + 1) / NUM_RADII : R + H * (j + 1) / NUM_RADII);
	theKept	= (double *) calloc((size_t) aNumObservers * theNumViews * 2 * NUM_RADII, sizeof(double));
	theAll	= (double *) calloc((size_t) aNumObservers * NUM_RADII, sizeof(double));
	if (theKept == NULL || theAll == NULL) { printf("    out of memory\n"); exit(1); }

	for (o = 0; o < aNumObservers; o++)
	{
		PlaceObserver(md, theNumNear, &thePlacement, thePosition);
		MatrixGeometricInverse(&thePlacement, &theViewMatrix);
		for (i = 0; i < theHoneycomb->itsNumCells; i++)
		{
			d = Distance(t, thePosition, CellCenter(theHoneycomb, i));
			for (j = 0; j < NUM_RADII; j++)
				if (d <= theRadii[j])
					theAll[o * NUM_RADII + j] += 1.0;
		}
		for (v = 0; v < theNumViews; v++)
			for (e = 0; e < 2; e++)
			{
				CullAndSortVisibleCells(theHoneycomb, &theViewMatrix, theViews[v][0], theViews[v][1], theViews[v][2],
					H, R, theReaches[e], t, true, false);
				for (i = 0; i < theHoneycomb->itsNumVisibleCells; i++)
				{
					d = Distance(t, thePosition, theHoneycomb->itsVisibleCells[i]->itsCellCenterInWorldSpace.v);
					for (j = 0; j < NUM_RADII; j++)
						if (d <= theRadii[j])
							theKept[((o * theNumViews + v) * 2 + e) * NUM_RADII + j] += 1.0;
				}
			}
	}

	//	The share of all the tiles within each distance that the view keeps, against the share of the volume.
	//	The standard error of the ratio of the means comes from the observers' own numbers.
	for (v = 0; v < theNumViews; v++)
		for (e = 0; e < 2; e++)
		{
			sx = ViewSlope(theViews[v][0], theViews[v][1], theViews[v][2], true);
			sy = ViewSlope(theViews[v][0], theViews[v][1], theViews[v][2], false);
			printf("    view %.0f × %.0f, zoom %.3g, reach %.1f:", theViews[v][0], theViews[v][1], theViews[v][2], theReaches[e]);
			for (j = 0; j < NUM_RADII; j++)
			{
				theMeanKept	= 0.0;
				theMeanAll	= 0.0;
				for (o = 0; o < aNumObservers; o++)
				{
					theMeanKept	+= theKept[((o * theNumViews + v) * 2 + e) * NUM_RADII + j];
					theMeanAll	+= theAll[o * NUM_RADII + j];
				}
				theMeanKept	/= aNumObservers;
				theMeanAll	/= aNumObservers;
				theShare	= theMeanKept / theMeanAll;
				theVariance	= 0.0;
				for (o = 0; o < aNumObservers; o++)
					theVariance += pow(theKept[((o * theNumViews + v) * 2 + e) * NUM_RADII + j] - theShare * theAll[o * NUM_RADII + j], 2.0);
				theError	= sqrt(theVariance / (aNumObservers - 1.0) / aNumObservers) / theMeanAll;
				theExpected	= ExpectedTilesWithin(t, 1.0, sx, sy, R + theReaches[e], Rt, theRadii[j]) / BallVolume(t, theRadii[j]);
				if (theError > 0.0)
					theWorstSigmas = fmax(theWorstSigmas, fabs(theShare - theExpected) / theError);
				printf("  %.3f/%.3f", theShare, theExpected);
				CHECK_FEW(theBad, fabs(theShare - theExpected) <= 5.0 * theError + 1.0e-3 * theExpected,
					"%s, view %u, reach %.1f, within %.3f:  the view keeps %.5f of the tiles, ± %.5f, but %.5f of the volume",
					theName, v, theReaches[e], theRadii[j], theShare, theError, theExpected);
			}
			printf("\n");
		}
	printf("    (the share of the tiles within each distance that the view keeps / the share of the volume;  the worst is %.2f standard errors off)\n",
		theWorstSigmas);

	//	The program's density of tiles, against the count within the largest distance.
	theMeanAll = 0.0;
	for (o = 0; o < aNumObservers; o++)
		theMeanAll += theAll[o * NUM_RADII + NUM_RADII - 1];
	theMeanAll /= aNumObservers;
	theDensity = (t == SpaceSpherical ? theHoneycomb->itsNumCells / (2.0 * PI * PI) : md->itsTilesPerUnitVolume);
	printf("    the program's density of tiles %.6g, the count's %.6g within %.3f (ratio %.4f)\n",
		theDensity, theMeanAll / BallVolume(t, theRadii[NUM_RADII - 1]), theRadii[NUM_RADII - 1],
		theDensity / (theMeanAll / BallVolume(t, theRadii[NUM_RADII - 1])));
	CHECK(fabs(theDensity / (theMeanAll / BallVolume(t, theRadii[NUM_RADII - 1])) - 1.0) < (t == SpaceSpherical ? 1.0e-9 + 0.02 : 0.1),
		"%s:  the program's density of tiles is %.6g, the count's %.6g", theName, theDensity, theMeanAll / BallVolume(t, theRadii[NUM_RADII - 1]));

	free(theKept);
	free(theAll);
	free(md);	//	(the tests leak the rest;  the process ends soon)
}


//	------------------------------------------------------------------
//	4.  The cut, and 5.  the numbers in full
//	------------------------------------------------------------------

static void SetRows(ModelData *md, unsigned int aNumRows, unsigned int aCount, bool anOwnFlag)
{
	//	every tile full, no trends, no scatter;  only the first aNumRows rows several per tile,
	//	each of aCount, the rows after the first with points of their own or not
	unsigned int	s;

	SetDeSitterView(md, false);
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
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, false);
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + aNumRows; s++)
	{
		if (s > ObjectSlotSeveral)
			SetOwnPoints(md, (ObjectSlot) s, anOwnFlag);
		SetObjectShown(md, (ObjectSlot) s, true);
		SetObjectCount(md, (ObjectSlot) s, 1);
	}
	for (s = ObjectSlotSeveral; s < ObjectSlotSeveral + aNumRows; s++)
		SetObjectCount(md, (ObjectSlot) s, aCount);
	RefreshAllScatterPoints(md);
}

static void TestObjectsPerTile(ModelData *md, const char *aName)
{
	unsigned int	T;

	//	one row of 1024, the same points in every tile
	SetRows(md, 1, 1024, false);
	T = DenseObjectsPerTile(md);
	CHECK(T == 1024 && DenseRowsDrawn(md), "%s:  one row of 1024 draws %u a tile (1024 expected), dense %d", aName, T, DenseRowsDrawn(md));
	//	a row of 64:  version 6.2's picture, no dense rows
	SetRows(md, 1, 64, false);
	CHECK(DenseObjectsPerTile(md) == 64 && ! DenseRowsDrawn(md), "%s:  one row of 64 draws %u a tile, dense %d (64, no)", aName,
		DenseObjectsPerTile(md), DenseRowsDrawn(md));
	//	two rows sharing the points, 1000 and 24
	SetRows(md, 2, 1, false);
	SetObjectCount(md, ObjectSlotSeveral, 1000);
	SetObjectCount(md, ObjectSlotSeveral2, 24);
	RefreshAllScatterPoints(md);
	CHECK(DenseObjectsPerTile(md) == 1024 && DenseRowsDrawn(md), "%s:  shared rows of 1000 and 24 draw %u a tile (1024 expected)", aName,
		DenseObjectsPerTile(md));
	//	the second row hidden
	SetObjectShown(md, ObjectSlotSeveral2, false);
	CHECK(DenseObjectsPerTile(md) == 1000, "%s:  with the second row hidden, %u a tile (1000 expected)", aName, DenseObjectsPerTile(md));
	//	two rows of 1024 with points of their own
	SetRows(md, 2, 1024, true);
	CHECK(DenseObjectsPerTile(md) == 2048, "%s:  two rows of 1024 with their own points draw %u a tile (2048 expected)", aName,
		DenseObjectsPerTile(md));
	//	different in each tile
	SetRows(md, 1, 700, false);
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, true);
	RefreshAllScatterPoints(md);
	CHECK(DenseObjectsPerTile(md) == 700, "%s:  a row of 700 different in each tile draws %u a tile", aName, DenseObjectsPerTile(md));
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, false);
	//	numbers that vary from tile to tile:  as many as a tile may show
	SetRows(md, 1, 600, false);
	SetCountScatter(md, ObjectSlotSeveral, ScatterUniform);
	RefreshAllScatterPoints(md);
	CHECK(DenseObjectsPerTile(md) == SeveralCap(md, ObjectSlotSeveral) && SeveralCap(md, ObjectSlotSeveral) > 600,
		"%s:  a row of 600 that varies draws %u a tile, may show %u", aName, DenseObjectsPerTile(md), SeveralCap(md, ObjectSlotSeveral));
	SetCountScatter(md, ObjectSlotSeveral, ScatterNone);
}

typedef struct
{
	unsigned int	itsNumRows,
					itsCount,
					itsBudget;
	bool			itsOwnFlag,
					itsVaryFlag;	//	numbers that vary from tile to tile, and some tiles empty
} CutSetting;

static void TestCut(const char *aPath, double aBuildRadius, double aDepth, unsigned int aNumObservers)
{
	static const double		theViews[][3] = {{1600.0, 900.0, 1.0}, {900.0, 1600.0, 3.73}, {1600.0, 900.0, 22.9}};
	static const CutSetting	theSettings[] =
							{
								{1, 1024,   100000, false, false},
								{1,  300,    30000, false, false},
								{2, 1024,  1000000, true,  false},
								{1, 1024,    10000, false, false},
								{2,  600,   100000, false, true}
							};
	ModelData				*md;
	Honeycomb				*theHoneycomb;
	const char				*theName = SpaceName(aPath);
	SpaceType				t;
	Matrix					thePlacement,
							theViewMatrix;
	DenseRowsCut			theCut;
	double					thePosition[4],
							H,
							R,
							theReach,
							theAim,
							theWithin,
							theSumWithin,
							theSumSquares,
							theMeanAll,
							theRatio,
							theMean,
							theError,
							theDepthBefore,
							theWorstAim = 0.0,		//	the worst distance from the aim, in standard errors
							theWorstAimShare = 0.0;	//	and as a share of the aim
	unsigned int			theNumNear,
							theNumViews = sizeof(theViews) / sizeof(theViews[0]),
							T,
							theLimit,
							theNumPlain,
							o,
							v,
							c,
							i,
							k,
							r,
							theNumCut,
							theNumLimited,
							theNumFrames,
							theBadBudget = 0,
							theBadNearest = 0,
							theBadSplit = 0,
							theBadNext = 0,
							theBadFills = 0,
							theBadLegend = 0,
							theNumWideChecked = 0,
							theNumLegends = 0,
							theNumCutAll = 0,
							theNumAims = 0;
	bool					theLegendShown,
							theLegendRight;
	uint32_t				(*thePlainFills)[2],
							(*theReflectedFills)[2],
							(*theFullFills)[2];
	Honeycell				*theCell;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL) { gFailures++; return; }
	md->itsDepthTrim			= aDepth;
	md->itsDepthCuesAvailable	= true;
	t							= md->itsSpaceType;
	H							= EffectiveHorizonRadius(md);
	R							= DirichletDomainOutradius(md->itsDirichletDomain);
	theHoneycomb				= md->itsHoneycomb;
	theNumNear					= NumNearCells(md);
	theReach					= 0.2;
	printf("20, part 4.  %s:  %u tiles, drawn to depth %.2f, tile radius R = %.4f, the objects' reach %.1f, %u observers\n",
		theName, theHoneycomb->itsNumCells, H, R, theReach, aNumObservers);

	TestObjectsPerTile(md, theName);

	thePlainFills		= (uint32_t (*)[2]) malloc(theHoneycomb->itsNumCells * sizeof(uint32_t[2]));
	theReflectedFills	= (uint32_t (*)[2]) malloc(theHoneycomb->itsNumCells * sizeof(uint32_t[2]));
	theFullFills		= (uint32_t (*)[2]) malloc(theHoneycomb->itsNumCells * sizeof(uint32_t[2]));
	if (thePlainFills == NULL || theReflectedFills == NULL || theFullFills == NULL) { printf("    out of memory\n"); exit(1); }

	for (c = 0; c < sizeof(theSettings) / sizeof(theSettings[0]); c++)
	{
		SetRows(md, theSettings[c].itsNumRows, theSettings[c].itsCount, theSettings[c].itsOwnFlag);
		if (theSettings[c].itsVaryFlag)
		{
			for (r = 0; r < theSettings[c].itsNumRows; r++)
			{
				SetCountScatter(md, (ObjectSlot) (ObjectSlotSeveral + r), ScatterUniform);
				SetFillPercent(md, (ObjectSlot) (ObjectSlotSeveral + r), 70.0);
			}
			RefreshAllScatterPoints(md);
		}
		SetDenseBudget(md, theSettings[c].itsBudget);
		RefreshTileFill(md);
		T			= DenseObjectsPerTile(md);
		theLimit	= theSettings[c].itsBudget / T;
		theAim		= DENSE_BUDGET_AIM * theSettings[c].itsBudget / T;

		for (v = 0; v < theNumViews; v++)
		{
			theSumWithin	= 0.0;
			theSumSquares	= 0.0;
			theMeanAll		= 0.0;
			theNumCut		= 0;
			theNumLimited	= 0;
			theNumFrames	= 0;
			theDepthBefore	= -1.0;
			for (o = 0; o < aNumObservers; o++)
			{
				PlaceObserver(md, theNumNear, &thePlacement, thePosition);
				MatrixGeometricInverse(&thePlacement, &theViewMatrix);
				CullAndSortVisibleCells(theHoneycomb, &theViewMatrix, theViews[v][0], theViews[v][1], theViews[v][2],
					H, R, theReach, t, true, false);
				CutDenseRows(md, T, theViews[v][0], theViews[v][1], theViews[v][2], theReach, theViewMatrix.itsParity, &theCut);
				theNumFrames++;

				CHECK_FEW(theBadBudget, theCut.itsActive && theCut.itsObjectsPerTile == T && theCut.itsBudget == theSettings[c].itsBudget
						&& (unsigned long long) theCut.itsNumTiles * T <= theSettings[c].itsBudget,
					"%s, setting %u, view %u:  %u tiles of %u objects for a budget of %u (active %d)", theName, c, v,
					theCut.itsNumTiles, T, theSettings[c].itsBudget, theCut.itsActive);
				if ( ! theCut.itsActive )
					continue;

				//	the depth of the budget's aim, and the legend's line (version 6.3.12)
				CHECK_FEW(theBadNearest, theCut.itsAimDepth == FormulaDepth(md)
						&& (theCut.itsLimitReached || theCut.itsDepth == theCut.itsAimDepth),
					"%s, setting %u, view %u:  the aim's depth %.9g, the formula's %.9g, the cut's %.9g", theName, c, v,
					theCut.itsAimDepth, FormulaDepth(md), theCut.itsDepth);
				theLegendShown = LegendShowsCut(md, &theCut, &theLegendRight);
				CHECK_FEW(theBadLegend, theLegendShown == theCut.itsCut && (theLegendRight || ! theCut.itsCut),
					"%s, setting %u, view %u:  the legend %s the cut%s (cut %d, depth %.9g, aim %.9g)", theName, c, v,
					theLegendShown ? "shows" : "doesn't show", theLegendShown && ! theLegendRight ? ", wrongly" : "",
					theCut.itsCut, theCut.itsDepth, theCut.itsAimDepth);
				theNumLegends += (theLegendShown ? 1 : 0);

				//	the depth itself, the same for every observer
				if ( ! theCut.itsLimitReached )
				{
					if (theDepthBefore < 0.0)
						theDepthBefore = theCut.itsDepth;
					CHECK_FEW(theBadNearest, theCut.itsDepth == theDepthBefore || ! theCut.itsCut,
						"%s, setting %u, view %u:  the depth %.9g, %.9g before", theName, c, v, theCut.itsDepth, theDepthBefore);
				}

				//	the nearest tiles, within the depth;  the next beyond it, unless the budget stopped them
				for (i = 0; i < theCut.itsNumTiles; i++)
					if ( ! (theHoneycomb->itsVisibleCells[i]->itsDistanceCameraToCellCenter <= theCut.itsDepth) )
						break;
				CHECK_FEW(theBadNearest, i == theCut.itsNumTiles,
					"%s, setting %u, view %u:  tile %u of %u lies at %.9g, beyond the depth %.9g", theName, c, v, i, theCut.itsNumTiles,
					theHoneycomb->itsVisibleCells[i]->itsDistanceCameraToCellCenter, theCut.itsDepth);
				CHECK_FEW(theBadNext, theCut.itsCut == (theCut.itsNumTiles < theHoneycomb->itsNumVisibleCells),
					"%s, setting %u, view %u:  cut %d with %u of %u tiles", theName, c, v, theCut.itsCut, theCut.itsNumTiles,
					theHoneycomb->itsNumVisibleCells);
				if (theCut.itsCut)
				{
					theNumCut++;
					theNumCutAll++;
					if (theCut.itsLimitReached)
					{
						theNumLimited++;
						CHECK_FEW(theBadNext, theCut.itsNumTiles == theLimit
								&& theHoneycomb->itsVisibleCells[theCut.itsNumTiles]->itsDistanceCameraToCellCenter <= FormulaDepth(md),
							"%s, setting %u, view %u:  the budget stopped the rows at %u tiles, not %u, the next at %.9g", theName, c, v,
							theCut.itsNumTiles, theLimit, theHoneycomb->itsVisibleCells[theCut.itsNumTiles]->itsDistanceCameraToCellCenter);
					}
					else
						CHECK_FEW(theBadNext, theHoneycomb->itsVisibleCells[theCut.itsNumTiles]->itsDistanceCameraToCellCenter > theCut.itsDepth,
							"%s, setting %u, view %u:  the next tile lies at %.9g, within the depth %.9g", theName, c, v,
							theHoneycomb->itsVisibleCells[theCut.itsNumTiles]->itsDistanceCameraToCellCenter, theCut.itsDepth);
				}

				//	the plain and the reflected tiles among them
				theNumPlain = 0;
				for (i = 0; i < theCut.itsNumTiles; i++)
					if (theHoneycomb->itsVisibleCells[i]->itsMatrix.itsParity == theViewMatrix.itsParity)
						theNumPlain++;
				CHECK_FEW(theBadSplit, theCut.itsNumPlainTiles == theNumPlain && theCut.itsNumReflectedTiles == theCut.itsNumTiles - theNumPlain,
					"%s, setting %u, view %u:  %u plain and %u reflected tiles of %u, not %u plain", theName, c, v,
					theCut.itsNumPlainTiles, theCut.itsNumReflectedTiles, theCut.itsNumTiles, theNumPlain);

				//	the tiles within the depth, before the budget's own limit, and all the tiles within it
				theWithin = 0.0;
				for (i = 0; i < theHoneycomb->itsNumVisibleCells; i++)
				{
					if ( ! (theHoneycomb->itsVisibleCells[i]->itsDistanceCameraToCellCenter <= FormulaDepth(md)) )
						break;
					theWithin += 1.0;
				}
				theSumWithin	+= theWithin;
				theSumSquares	+= theWithin * theWithin;
				for (i = 0; i < theHoneycomb->itsNumCells; i++)
					if (Distance(t, thePosition, CellCenter(theHoneycomb, i)) <= TilingRadius(md))
						theMeanAll += 1.0;

				//	5.  the numbers in full, for each row that may show more than 127 in a tile while the tiles differ
				if (TileFillActive(md))
					for (r = 0; r < theSettings[c].itsNumRows; r++)
					{
						if (SeveralCap(md, (ObjectSlot) (ObjectSlotSeveral + r)) <= TILE_FILL_COUNT_MASK)
							continue;
						WriteWideFills(theHoneycomb, r, theCut.itsNumTiles, theViewMatrix.itsParity,
							thePlainFills, theReflectedFills, theFullFills);
						theNumPlain = 0;
						for (i = 0; i < theCut.itsNumTiles; i++)
						{
							theCell	= theHoneycomb->itsVisibleCells[i];
							k		= CellSeveralCount(theHoneycomb, (unsigned int) (theCell - theHoneycomb->itsCells), r);
							CHECK_FEW(theBadFills, theFullFills[theCut.itsNumTiles - 1 - i][0] == k && theFullFills[theCut.itsNumTiles - 1 - i][1] == 0,
								"%s, row %u:  the far-to-near entry of tile %u is (%u, %u), not (%u, 0)", theName, r, i,
								theFullFills[theCut.itsNumTiles - 1 - i][0], theFullFills[theCut.itsNumTiles - 1 - i][1], k);
							if (theCell->itsMatrix.itsParity == theViewMatrix.itsParity)
							{
								CHECK_FEW(theBadFills, thePlainFills[theNumPlain][0] == k && thePlainFills[theNumPlain][1] == 0,
									"%s, row %u:  plain entry %u is (%u, %u), not (%u, 0)", theName, r, theNumPlain,
									thePlainFills[theNumPlain][0], thePlainFills[theNumPlain][1], k);
								theNumPlain++;
							}
							else
								CHECK_FEW(theBadFills, theReflectedFills[i - theNumPlain][0] == k && theReflectedFills[i - theNumPlain][1] == 0,
									"%s, row %u:  reflected entry %u is (%u, %u), not (%u, 0)", theName, r, i - theNumPlain,
									theReflectedFills[i - theNumPlain][0], theReflectedFills[i - theNumPlain][1], k);
							CHECK_FEW(theBadFills, k <= SeveralCap(md, (ObjectSlot) (ObjectSlotSeveral + r)),
								"%s, row %u:  a tile shows %u, more than the %u it may", theName, r, k, SeveralCap(md, (ObjectSlot) (ObjectSlotSeveral + r)));
							theNumWideChecked++;
						}
					}
			}
			if (theNumFrames == 0)
				continue;

			//	The tiles within the depth on average, against the budget's aim, the program's density of tiles
			//	taken out:  for observers placed uniformly in the tile the mean is the true density times the
			//	volume, and the depth makes the program's density times that volume the aim.
			theMean		= theSumWithin / theNumFrames;
			theError	= sqrt(fmax(0.0, theSumSquares / theNumFrames - theMean * theMean) / (theNumFrames - 1.0));
			theMeanAll	/= theNumFrames;
			theRatio	= (t == SpaceSpherical ? 1.0 :
							(theMeanAll / BallVolume(t, TilingRadius(md))) / md->itsTilesPerUnitVolume);	//	the true density over the program's
			printf("    %u row%s of %u%s%s, budget %u, view %u:  %u a tile, depth %.3f;  %.1f tiles within it on average (± %.1f), aim %.1f × %.4f;  cut in %u of %u frames, by the budget itself in %u\n",
				theSettings[c].itsNumRows, theSettings[c].itsNumRows == 1 ? "" : "s", theSettings[c].itsCount,
				theSettings[c].itsOwnFlag ? ", own points" : "", theSettings[c].itsVaryFlag ? ", varying, 70% full" : "",
				theSettings[c].itsBudget, v, T, FormulaDepth(md), theMean, theError, theAim, theRatio, theNumCut, theNumFrames, theNumLimited);
			if (isfinite(FormulaDepth(md)) && FormulaDepth(md) < TilingRadius(md) - 0.05)
			{
				CHECK(fabs(theMean - theAim * theRatio) <= 5.0 * theError + 0.02 * theAim,
					"%s, setting %u, view %u:  %.2f tiles within the depth on average (± %.2f), not %.2f", theName, c, v,
					theMean, theError, theAim * theRatio);
				theNumAims++;
				theWorstAimShare = fmax(theWorstAimShare, fabs(theMean - theAim * theRatio) / (theAim * theRatio));
				if (theError > 0.0)
					theWorstAim = fmax(theWorstAim, fabs(theMean - theAim * theRatio) / theError);
			}
		}
	}
	printf("    the tiles within the depth on average, against the aim, in %u cases:  at worst %.2f standard errors off, and %.1f%% of the aim\n",
		theNumAims, theWorstAim, 100.0 * theWorstAimShare);
	printf("    the numbers in full for the GPU:  %u tiles' entries checked\n", theNumWideChecked);
	CHECK(theNumWideChecked > 0, "%s:  no numbers in full were checked", theName);
	printf("    the legend's line on the depth:  shown in %u frames, the %u that cut the rows\n", theNumLegends, theNumCutAll);
	CHECK(theNumCutAll > 0 && theNumLegends == theNumCutAll, "%s:  the legend showed the depth in %u frames, the rows were cut in %u",
		theName, theNumLegends, theNumCutAll);

	//	No cut where the counts fit 64, as before, nor in the de Sitter view of a hyperbolic space;
	//	in the de Sitter view of a spherical space, a cut as in the usual view.
	SetRows(md, 1, 64, false);
	SetDenseBudget(md, MIN_DENSE_BUDGET);
	PlaceObserver(md, theNumNear, &thePlacement, thePosition);
	MatrixGeometricInverse(&thePlacement, &theViewMatrix);
	CullAndSortVisibleCells(theHoneycomb, &theViewMatrix, 1600.0, 900.0, 1.0, H, R, theReach, t, true, false);
	CutDenseRows(md, DenseObjectsPerTile(md), 1600.0, 900.0, 1.0, theReach, theViewMatrix.itsParity, &theCut);
	CHECK( ! theCut.itsActive && ! theCut.itsCut && theCut.itsNumTiles == theHoneycomb->itsNumVisibleCells,
		"%s:  64 a tile, as in version 6.2, but the rows are cut (%u tiles of %u)", theName, theCut.itsNumTiles, theHoneycomb->itsNumVisibleCells);
	SetRows(md, 1, 1024, false);
	SetDenseBudget(md, MIN_DENSE_BUDGET);
	if (t != SpaceFlat)
	{
		SetDeSitterView(md, true);
		CutDenseRows(md, DenseObjectsPerTile(md), 1600.0, 900.0, 1.0, theReach, theViewMatrix.itsParity, &theCut);
		if (t == SpaceHyperbolic)
			CHECK( ! theCut.itsActive && theCut.itsNumTiles == theHoneycomb->itsNumVisibleCells,
				"%s:  the de Sitter view of a hyperbolic space cuts the rows", theName);
		else
			CHECK(theCut.itsActive && theCut.itsNumTiles * 1024ull <= MIN_DENSE_BUDGET,
				"%s:  the de Sitter view of a spherical space doesn't cut the rows (%u tiles)", theName, theCut.itsNumTiles);
		SetDeSitterView(md, false);
	}
	CutDenseRows(md, 0, 1600.0, 900.0, 1.0, theReach, theViewMatrix.itsParity, &theCut);
	CHECK( ! theCut.itsActive, "%s:  no objects a tile, but the rows are cut", theName);

	free(thePlainFills);
	free(theReflectedFills);
	free(theFullFills);
	free(md);
}


static int Finish(void)
{
	printf("%s (%u checks, %u failures)\n", gFailures == 0 ? "ALL PASSED" : "FAILED", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}

int main(int argc, char **argv)
{
	int	i;

	if (argc == 2 && strcmp(argv[1], "angle") == 0)
	{
		TestSolidAngle();
		TestDepth();
		return Finish();
	}
	if (argc >= 6 && strcmp(argv[1], "tiles") == 0)
	{
		for (i = 2; i + 3 < argc; i += 4)
			TestTiles(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), (unsigned int) atoi(argv[i + 3]));
		return Finish();
	}
	if (argc >= 6 && strcmp(argv[1], "cut") == 0)
	{
		for (i = 2; i + 3 < argc; i += 4)
			TestCut(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), (unsigned int) atoi(argv[i + 3]));
		return Finish();
	}
	printf("usage:	test-dense-rows angle\n"
		   "		test-dense-rows tiles <space.gen> <build radius> <depth> <observers> ...\n"
		   "		test-dense-rows cut <space.gen> <build radius> <depth> <observers> ...\n");
	return 2;
}
