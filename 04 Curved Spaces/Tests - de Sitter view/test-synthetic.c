//	test-synthetic.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.13).  See "Read Me - Tests.txt".
//
//	Test 21:  the synthetic deep field (CurvedSpacesSynthetic.c), each number, place, size and color against
//	a calculation of the test's own.  The test has its own copy of the measured numbers, typed from the
//	papers, and never reads the program's tables.
//	1.  The model.  The number of galaxies on the sky brighter than any magnitude, in the Hubble Ultra Deep
//	    Field, and their median redshift, against the test's own double integral over distance and
//	    luminosity, for settings drawn at random;  the R that matches the Ultra Deep Field's catalog, and
//	    that no smaller R does;  the magnitudes, against the light itself:  its spectrum shifted and
//	    squeezed by z + 1 and spread over the sphere of the luminosity distance.
//	2.  The settings:  each by the name under which it's saved, with nonsense in its place too, rounded as a
//	    slider rounds it, and fitted to its range;  the two sets of starting values;  where the field applies;
//	    a copy without the original's tables;  the budget (never exceeded, and it keeps the brightest);  the
//	    same galaxies every time, and others for another field number;  and what the legend and the panel say
//	    of the field.
//	3.  The galaxies one by one.  Each image tells where in the tile its galaxy lies and which way its
//	    three axes point there.  All images of a galaxy, from any observer and in any tile, plain or
//	    mirrored, must give the same place, the same axes, size, luminosity, type and colors.  Then, from the
//	    galaxies of one tile, the test works out every image that another observer sees through all the
//	    tiles, and the program's list must hold these, each at its place, and no others.  Six views cover
//	    the sky once.  An observer who crosses a wall sees the same sky.  With the galaxies spread evenly
//	    through space, each galaxy shows out to a distance of its own, and not beyond.
//	4.  The galaxies in number:  how many a view shows, by redshift, magnitude, luminosity and type, in
//	    views from 90° down to 0.01° across and tiles of a few thousand galaxies up to 10¹⁷, against the
//	    test's integrals;  the sizes, tilts, thicknesses, colors and places against their distributions.
//	5.  The edges:  a view shows what the middle of a larger view shows, every galaxy whose light reaches
//	    into a wide view from beyond its edge is there, and none of those is stretched.
//	6.  The drawing:  the light of a galaxy is the light that it was given, however large and tilted it is,
//	    with arms and clumps or without;  the two profiles against their formulas;  the sizes that circles
//	    measure on the pictures, against the measured ones;  the blur;  no seams between the bands of rows;
//	    what the drawing leaves out as too faint;  the bytes against the tone curve, for an sRGB and a
//	    Display P3 screen, on a dark and a light background;  and the sky's glow and grain against the Ultra
//	    Deep Field picture's own, on empty sky and under the light of a galaxy.
//	7.  When the view needs a new picture, and how large:  everything that changes the picture changes its
//	    key, and what doesn't leaves it alone;  the smaller pictures show the same view;  and the pacer keeps
//	    a moving view moving, on pretended computers from the fastest to one a thousand times slower, and gives a
//	    resting one its whole picture once.
//
//	usage:	test-synthetic model <hyperbolic space.gen> <number of settings>							part 1
//			test-synthetic settings <hyperbolic.gen> <flat.gen> <spherical.gen>							part 2
//			test-synthetic images <space.gen> <build radius> <R> <greatest redshift> ...				part 3, for each space
//			test-synthetic numbers <Hyperbolic First.gen> <Mirrored Dodecahedron.gen> <Seifert Weber R.gen> <fields>	part 4
//			test-synthetic edges <hyperbolic space.gen>													part 5
//			test-synthetic draw <hyperbolic space.gen> <galaxies to measure>							part 6
//			test-synthetic pictures <hyperbolic space.gen> <Mirrored Dodecahedron.gen> <Seifert Weber R.gen> <flat.gen>	part 7
//			test-synthetic picture <space.gen> <out.ppm> [<setting>=<value> ...]						no test:  a picture to look at
//				(see support/synthetic/fit-picture.py)
#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include <stdio.h>
#include <stdlib.h>
#include <stddef.h>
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

static double Between(double aLow, double aHigh)
{
	return aLow + (aHigh - aLow) * Random();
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

static void *Memory(size_t aNumBytes)
{
	void	*theMemory = malloc(aNumBytes > 0 ? aNumBytes : 1);

	if (theMemory == NULL)
	{
		printf("    FAIL: the test ran out of memory\n");
		exit(1);
	}
	return theMemory;
}


//	------------------------------------------------------------------
//	The test's own copy of the measured numbers
//	------------------------------------------------------------------

#define NUM_TYPES	4
#define NUM_BANDS	3

//	Nakamura et al. 2003 (astro-ph/0212405, table 2):  φ*, M* - 5 log h, α of each type.
//	Shimasaku et al. 2001 (astro-ph/0105401, table 1) for the colors from 3540 Å on, and the ultraviolet
//	interpolated between Gil de Paz et al. 2007 and Quilley & de Lapparent 2022, as the program's opening
//	comment says:  AB magnitudes relative to 6230 Å.  Then the bulge's share of the light at 5660 Å.
static const struct
{
	const char	*itsName;
	double		itsNumber,
				itsMStar,
				itsAlpha,
				itsColors[8],
				itsBulgeShare;
} gOwnTypes[NUM_TYPES] =
{
	{"E and S0",	0.47, -20.75, -0.83, {7.20, 7.20, 5.90, 2.528, 0.795, 0.0, -0.397, -0.663}, 1.00},
	{"S0/a to Sb",	0.95, -20.30, -1.15, {4.54, 4.54, 3.80, 2.089, 0.648, 0.0, -0.364, -0.587}, 0.25},
	{"Sbc to Sd",	0.43, -20.30, -0.71, {3.31, 3.31, 2.80, 1.710, 0.453, 0.0, -0.258, -0.323}, 0.08},
	{"Im",			0.04, -20.00, -1.90, {1.80, 1.80, 1.60, 1.617, 0.461, 0.0, -0.206, -0.248}, 0.00}
};
static const double	gOwnWavelengths[8]			= {912.0, 1530.0, 2270.0, 3540.0, 4770.0, 6230.0, 7630.0, 9130.0},
					gOwnBands[NUM_BANDS]		= {7690.0, 5920.0, 4330.0},
					gOwnBandWeights[NUM_BANDS]	= {1.0, 1.4, 3.2},		//	fitted to the published picture (support/synthetic/fit-picture.py),
					gOwnKnees[NUM_BANDS]		= {0.3, 0.2, 0.5};		//		and so are these
#define OWN_HUBBLE				0.7			//	h
#define OWN_FULL_CATALOG		10040.0		//	Beckwith et al. 2006:  galaxies in the Hubble Ultra Deep Field,
#define OWN_FIELD_AREA			(11.0 / (60.0 * 60.0) * (PI / 180.0) * (PI / 180.0))	//	its 11 square arcminutes,
#define OWN_FIELD_DEPTH			29.0													//	and its depth
#define OWN_FIELD_BLUR			0.081		//	arcseconds, full width at half maximum
#define ARCSECOND				(PI / 648000.0)

//	What the settings ask for, as physics
typedef struct
{
	double	itsRadius,			//	R, in megaparsecs
			itsRedshiftLimit,
			itsFaintEnd,
			itsNumberFactor,
			itsYoungShare;
	bool	itsThroughSpace,	//	or through the tiles
			itsMetricLaw;		//	D_L = R sinh d cosh d, or r₁ = R tanh d
} Universe;

static double OwnSchechter(double M, double aNumber, double anMStar, double anAlpha)
{
	//	φ(M) = 0.4 ln 10 · φ* · (L/L*)^(α+1) · exp(-L/L*), per magnitude
	double	theLogRatio = 0.4 * M_LN10 * (anMStar - M);

	return 0.4 * M_LN10 * aNumber * exp((anAlpha + 1.0) * theLogRatio - exp(theLogRatio));
}

static double OwnDensity(unsigned int aType, double M)
{
	//	Galaxies of one type, per cubic megaparsec and magnitude:  as many of all types as Blanton et al. 2003
	//	count, shared among the types as Nakamura et al. count them.
	double			theShift = 5.0 * log10(OWN_HUBBLE),
					theParts[NUM_TYPES],
					theSum = 0.0;
	unsigned int	c;

	for (c = 0; c < NUM_TYPES; c++)
		theSum += theParts[c] = OwnSchechter(M, gOwnTypes[c].itsNumber, gOwnTypes[c].itsMStar + theShift, gOwnTypes[c].itsAlpha);

	return OwnSchechter(M, 0.0149 * OWN_HUBBLE * OWN_HUBBLE * OWN_HUBBLE, -20.44 + theShift, -1.05) * theParts[aType] / theSum;
}

//	The number of galaxies of a type more luminous than M, per cubic megaparsec:  the five-point Gauss-Legendre
//	rule on steps of 1/64 magnitude, from two magnitudes beyond the program's bright end.
#define OWN_BRIGHT_END			(-27.0)
#define OWN_FAINT_END			(-12.0)
#define OWN_STEPS_PER_MAGNITUDE	64
#define OWN_NUM_STEPS			((unsigned int)((OWN_FAINT_END - OWN_BRIGHT_END) * OWN_STEPS_PER_MAGNITUDE))
static double	gOwnCumulative[NUM_TYPES][(27 - 12) * OWN_STEPS_PER_MAGNITUDE + 1];
static const double	gLegendreNodes[5]	= {-0.906179845938663993, -0.538469310105683091, 0.0, 0.538469310105683091, 0.906179845938663993},
					gLegendreWeights[5]	= { 0.236926885056189088,  0.478628670499366468, 0.568888888888888889, 0.478628670499366468, 0.236926885056189088};

static double DensityIntegral(unsigned int aType, double M1, double M2)
{
	double			theSum = 0.0;
	unsigned int	i;

	for (i = 0; i < 5; i++)
		theSum += gLegendreWeights[i] * OwnDensity(aType, 0.5 * (M1 + M2) + 0.5 * (M2 - M1) * gLegendreNodes[i]);
	return 0.5 * (M2 - M1) * theSum;
}

static double OwnCumulative(unsigned int aType, double M)
{
	static bool		theTableReady = false;
	unsigned int	c,
					k;
	double			t;

	if ( ! theTableReady )
	{
		for (c = 0; c < NUM_TYPES; c++)
			for (k = 0; k < OWN_NUM_STEPS; k++)
				gOwnCumulative[c][k + 1] = gOwnCumulative[c][k]
					+ DensityIntegral(c, OWN_BRIGHT_END + (double) k / OWN_STEPS_PER_MAGNITUDE, OWN_BRIGHT_END + (double)(k + 1) / OWN_STEPS_PER_MAGNITUDE);
		theTableReady = true;
	}

	if ( ! (M > OWN_BRIGHT_END) )
		return 0.0;
	t = (M - OWN_BRIGHT_END) * OWN_STEPS_PER_MAGNITUDE;
	k = (t < OWN_NUM_STEPS ? (unsigned int) t : OWN_NUM_STEPS);
	return gOwnCumulative[aType][k] + (t > k ? DensityIntegral(aType, OWN_BRIGHT_END + (double) k / OWN_STEPS_PER_MAGNITUDE, M) : 0.0);
}

static double OwnSpectrum(unsigned int aType, double aYoungShare, double aWavelength)
{
	//	The light per unit frequency at a wavelength of the galaxy's own frame, over that at 5660 Å.
	//	Young stars shine alike at every frequency, and ellipticals have none.
	double			theMagnitudes[2],
					theWavelengths[2],
					theLight;
	unsigned int	i,
					j;

	if (aWavelength < 912.0)
		return 0.0;
	theWavelengths[0] = aWavelength;
	theWavelengths[1] = 5660.0;	//	the middle of the Sloan r band, 6230 Å, shifted to z = 0.1, as Blanton et al. measured
	for (j = 0; j < 2; j++)
	{
		for (i = 1; i < 7 && theWavelengths[j] > gOwnWavelengths[i]; i++)
			;
		theMagnitudes[j] = gOwnTypes[aType].itsColors[i - 1]
						 + (gOwnTypes[aType].itsColors[i] - gOwnTypes[aType].itsColors[i - 1])
						   * log10(theWavelengths[j] / gOwnWavelengths[i - 1]) / log10(gOwnWavelengths[i] / gOwnWavelengths[i - 1]);
	}
	theLight = pow(10.0, 0.4 * (theMagnitudes[1] - theMagnitudes[0]));

	return (aType == 0 ? theLight : (1.0 - aYoungShare) * theLight + aYoungShare);
}

static double OwnDistance(const Universe *aUniverse, double aSinh, double aCosh)
{
	//	the luminosity distance, in megaparsecs
	return aUniverse->itsRadius * (aUniverse->itsMetricLaw ? aSinh * aCosh : aSinh / aCosh);
}

static double OwnMagnitude(const Universe *aUniverse, unsigned int aType, unsigned int aBand, double M, double aSinh, double aCosh)
{
	//	From the light itself.  At ten parsecs the galaxy's light per unit frequency at 5660 Å is 10^(-0.4 M),
	//	in units of the AB scale's.  It is seen at λ/(z+1) in its own frame, squeezed into a range of
	//	frequencies z + 1 times narrower, and spread over a sphere of radius D_L.
	double	theLight = pow(10.0, -0.4 * M)
					 * OwnSpectrum(aType, aUniverse->itsYoungShare, gOwnBands[aBand] / aCosh)
					 * aCosh
					 * pow(1.0e-5 / OwnDistance(aUniverse, aSinh, aCosh), 2.0);

	return (theLight > 0.0 ? -2.5 * log10(theLight) : INFINITY);
}

static double OwnFaintness(const Universe *aUniverse, unsigned int aType, double aSinh, double aCosh)
{
	return OwnMagnitude(aUniverse, aType, 0, 0.0, aSinh, aCosh);
}


//	------------------------------------------------------------------
//	The test's own integrals:  the adaptive 15-point Gauss-Kronrod rule (as in test-dense-rows.c)
//	------------------------------------------------------------------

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

static double Adaptive(Integrand f, const void *aContext, double a, double b, double aTolerance,
	unsigned int aMinDepth, unsigned int aMaxDepth)
{
	//	Halve the interval wherever the 15-point Kronrod rule and the 7-point Gauss rule within it differ
	//	by more than the tolerance.  aMaxDepth keeps a corner of the integrand from taking long.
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

typedef struct
{
	const Universe	*itsUniverse;
	double			itsMagnitude;
} CountContext;

static double CountIntegrand(double w, const void *aContext)
{
	//	Galaxies brighter than a magnitude, per steradian and unit of w = ln sinh d.
	//
	//	The static space of de Sitter's universe is a 3-sphere of radius R.  A galaxy at redshift z lies at
	//	the angle χ along it, with 1/cos χ = z + 1, and a steradian of the sky holds R³ sin²χ dχ of its volume.
	//	With sinh d = tan χ, cosh d = 1/cos χ:  dχ = sin χ cos χ dw.
	//	Through the tiles, the hyperbolic volume R³ sinh² d dd counts instead, with dd = tanh d dw.
	const CountContext	*theContext	= aContext;
	const Universe		*u			= theContext->itsUniverse;
	double				theSinh		= exp(w),
						theCosh		= sqrt(1.0 + theSinh * theSinh),
						theSine		= theSinh / theCosh,		//	sin χ = tanh d
						theCosine	= 1.0 / theCosh,			//	cos χ
						theVolume,
						theSum		= 0.0;
	unsigned int		c;

	theVolume = (u->itsThroughSpace ? theSine * theSine * (theSine * theCosine) : theSinh * theSinh * theSine)
				* pow(u->itsRadius, 3.0) * u->itsNumberFactor;
	for (c = 0; c < NUM_TYPES; c++)
		theSum += OwnCumulative(c, fmin(u->itsFaintEnd, theContext->itsMagnitude - OwnFaintness(u, c, theSinh, theCosh)));

	return theVolume * theSum;
}

static double OwnCount(const Universe *aUniverse, double aMagnitude, double aRedshift)
{
	//	Galaxies per steradian brighter than aMagnitude and nearer than aRedshift, within about 1 part in 10⁶.
	CountContext	theContext	= {aUniverse, aMagnitude};
	double			theCosh		= 1.0 + fmin(aRedshift, aUniverse->itsRedshiftLimit),
					theEnd		= log(sqrt((theCosh - 1.0) * (theCosh + 1.0))),
					theStart	= theEnd - 25.0,
					theScale	= 0.0;
	unsigned int	i;

	for (i = 0; i < 400; i++)
		theScale += CountIntegrand(theStart + (i + 0.5) * (theEnd - theStart) / 400.0, &theContext) * (theEnd - theStart) / 400.0;
	if ( ! (theScale > 0.0) )
		return 0.0;
	return Adaptive(CountIntegrand, &theContext, theStart, theEnd, 3.0e-7 * theScale, 5, 20);
}


//	------------------------------------------------------------------
//	1.  The model
//	------------------------------------------------------------------

static Universe UniverseOf(ModelData *md)
{
	//	The settings of md, as physics.  (R is the program's own where it is matched:  TestModel() checks it.)
	const SyntheticSettings	*s = &md->itsSynthetic;
	Universe				u;

	switch (s->itsRadiusChoice)
	{
		case SyntheticRadius253:		u.itsRadius = 253.0;				break;
		case SyntheticRadius4000:		u.itsRadius = 4000.0;				break;
		case SyntheticRadius1200000:	u.itsRadius = 1200000.0;			break;
		case SyntheticRadiusCustom:		u.itsRadius = s->itsCustomRadius;	break;
		default:						u.itsRadius = SyntheticRadius(md);	break;
	}
	u.itsRedshiftLimit	= s->itsRedshiftLimit;
	u.itsFaintEnd		= s->itsFaintEnd;
	u.itsNumberFactor	= s->itsNumberFactor;
	u.itsYoungShare		= s->itsYoungShare;
	u.itsThroughSpace	= (s->itsDensityRule == SyntheticThroughSpace);
	u.itsMetricLaw		= (md->itsDistanceLaw == DistanceLawDeSitterMetric);

	return u;
}

static void TestModel(const char *aPath, unsigned int aNumSettings)
{
	ModelData			*md = LoadSpace(aPath, 1.0);
	SyntheticSettings	s;
	Universe			u,
						v;
	double				theOwn,
						theProgram,
						m,
						theWorstCount	= 0.0,
						theWorstMatch	= 0.0,
						theWorstMedian	= 0.0,
						theWorstMagnitude = 0.0,
						theRadius,
						r,
						theError,
						d,
						theHalf,
						theLow,
						theHigh,
						z;
	unsigned int		i,
						j,
						theCountFailures	= 0,
						theMatchFailures	= 0,
						theMedianFailures	= 0,
						theMagnitudeFailures = 0,
						theNumCounts	= 0,
						theNumMatches	= 0,
						theNumMedians	= 0,
						theNumDark		= 0,
						theType,
						theBand;

	if (md == NULL) { gFailures++; return; }

	for (i = 0; i < aNumSettings; i++)
	{
		//	The first ones are those that the panel offers, then any.
		SetUpSyntheticSettings(&s);
		s.itsFlag = true;
		md->itsDistanceLaw = DistanceLawByGeometry;
		if (i < 10)
		{
			s.itsRadiusChoice	= (SyntheticRadiusChoice)(i % 5);
			s.itsDensityRule	= (i < 5 ? SyntheticThroughSpace : SyntheticThroughTiles);
		}
		else if (i < 12)
		{
			StartSyntheticSettings(&s, SyntheticStartMeasured);
			if (i == 11)
				md->itsDistanceLaw = DistanceLawDeSitterMetric;
		}
		else
		{
			s.itsRadiusChoice	= (Random() < 0.3 ? SyntheticRadiusMatched : SyntheticRadiusCustom);
			s.itsCustomRadius	= LogUniform(10.0, 2.0e6);
			s.itsDensityRule	= (Random() < 0.5 ? SyntheticThroughSpace : SyntheticThroughTiles);
			s.itsRedshiftLimit	= (Random() < 0.3 ? 6.0 : LogUniform(0.05, 7.0));
			s.itsFaintEnd		= (Random() < 0.3 ? -16.0 : Between(-20.0, -12.0));
			s.itsNumberFactor	= (Random() < 0.5 ? 1.0 : LogUniform(0.01, 100.0));
			s.itsYoungShare		= (Random() < 0.5 ? 0.2 : Random());
			s.itsMagnitudeLimit	= Between(18.0, 32.0);
			if (Random() < 0.3)
				md->itsDistanceLaw = DistanceLawDeSitterMetric;
		}
		SetSyntheticSettings(md, &s);
		theRadius	= SyntheticRadius(md);
		u			= UniverseOf(md);

		//	the numbers on the sky
		for (j = 0; j < 4; j++)
		{
			m			= (j == 0 ? s.itsMagnitudeLimit : Between(16.0, 32.0));
			theOwn		= OwnCount(&u, m, INFINITY);
			theProgram	= SyntheticCountPerSteradian(md, m);
			if (theOwn < 1.0e-6)
			{
				CHECK_FEW(theCountFailures, theProgram < 2.0e-6, "R = %.4g, magnitude %.2f:  %.3g galaxies per steradian, not %.3g", u.itsRadius, m, theProgram, theOwn);
				continue;
			}
			theError = fabs(theProgram / theOwn - 1.0);
			theWorstCount = fmax(theWorstCount, theError);
			theNumCounts++;
			CHECK_FEW(theCountFailures, theError < 2.0e-3, "R = %.4g, magnitude %.2f, rule %d, faint end %.2f, z to %.2f:  %.6g galaxies per steradian, not %.6g",
				u.itsRadius, m, (int) s.itsDensityRule, s.itsFaintEnd, s.itsRedshiftLimit, theProgram, theOwn);
		}

		//	the Ultra Deep Field, and the R that matches its catalog
		theOwn		= OWN_FIELD_AREA * OwnCount(&u, OWN_FIELD_DEPTH, INFINITY);
		theProgram	= SyntheticCountInUltraDeepField(md);
		CHECK_FEW(theCountFailures, fabs(theProgram - theOwn) <= 2.0e-3 * theOwn + 1.0e-9, "R = %.4g:  %.5g galaxies in the Ultra Deep Field, not %.5g", u.itsRadius, theProgram, theOwn);
		if (s.itsRadiusChoice == SyntheticRadiusMatched)
		{
			CHECK_FEW(theMatchFailures, theRadius >= 10.0 && theRadius <= 2.0e6, "the matched R is %g", theRadius);
			if (theRadius < 2.0e6)
			{
				theError = fabs(theOwn / OWN_FULL_CATALOG - 1.0);
				theWorstMatch = fmax(theWorstMatch, theError);
				theNumMatches++;
				CHECK_FEW(theMatchFailures, theError < 5.0e-4, "the matched R, %.6g, gives %.2f galaxies in the Ultra Deep Field, not 10,040", theRadius, theOwn);
			}
			for (r = 0.97 * theRadius; r > 10.0; r *= 0.6)
			{
				v = u;
				v.itsRadius = r;
				theOwn = OWN_FIELD_AREA * OwnCount(&v, OWN_FIELD_DEPTH, INFINITY);
				CHECK_FEW(theMatchFailures, theOwn < OWN_FULL_CATALOG, "a smaller R than the matched one, %.6g instead of %.6g, gives %.1f galaxies, enough already", r, theRadius, theOwn);
			}
		}
		else
			CHECK_FEW(theMatchFailures, theRadius == u.itsRadius, "R is %.17g, not %.17g", theRadius, u.itsRadius);

		//	the median redshift, of the galaxies brighter than the limit
		theOwn = OwnCount(&u, s.itsMagnitudeLimit, INFINITY);
		if (theOwn > 1.0e-3 && i % 3 == 0)
		{
			theHalf	= 0.5 * theOwn;
			theLow	= 1.0e-12;
			theHigh	= u.itsRedshiftLimit;
			for (j = 0; j < 24; j++)
			{
				z = sqrt(theLow * theHigh);
				if (OwnCount(&u, s.itsMagnitudeLimit, z) < theHalf)
					theLow	= z;
				else
					theHigh	= z;
			}
			theProgram	= SyntheticMedianRedshift(md);
			theError	= fabs(theProgram / theHigh - 1.0);
			theWorstMedian = fmax(theWorstMedian, theError);
			theNumMedians++;
			CHECK_FEW(theMedianFailures, theError < 1.0e-3, "R = %.4g, magnitude %.2f:  median redshift %.6g, not %.6g", u.itsRadius, s.itsMagnitudeLimit, theProgram, theHigh);
		}

		//	the magnitudes, in the three bands
		for (j = 0; j < 40; j++)
		{
			theType		= (unsigned int)(4.0 * Random());
			theBand		= (unsigned int)(3.0 * Random());
			d			= (Random() < 0.5 ? Between(0.0, 2.8) : LogUniform(1.0e-6, 2.8));
			m			= Between(-25.0, -12.0);
			theOwn		= OwnMagnitude(&u, theType, theBand, m, sinh(d), cosh(d));
			theProgram	= SyntheticMagnitude(md, (SyntheticClass) theType, theBand, m, d);
			if (isinf(theOwn))
			{
				theNumDark++;
				CHECK_FEW(theMagnitudeFailures, isinf(theProgram) && theProgram > 0.0, "at z = %.3f the light in band %u comes from below 912 Å, but its magnitude is %.3f", cosh(d) - 1.0, theBand, theProgram);
				continue;
			}
			theError = fabs(theProgram - theOwn);
			theWorstMagnitude = fmax(theWorstMagnitude, theError);
			CHECK_FEW(theMagnitudeFailures, theError < 1.0e-9, "type %u, band %u, M = %.2f, z = %.4g:  magnitude %.12f, not %.12f", theType, theBand, m, cosh(d) - 1.0, theProgram, theOwn);
		}

		if (i == 0 || i == 10)
			printf("    %s:  R = %.1f megaparsecs matches the catalog;  median redshift %.3f\n",
				i == 0 ? "the starting values closest to the Ultra Deep Field" : "the sizes and colors measured nearby             ",
				theRadius, SyntheticMedianRedshift(md));
	}

	printf("    %u settings:  %u counts within %.1e of the test's integrals, %u matched R within %.1e, %u median redshifts within %.1e\n",
		aNumSettings, theNumCounts, theWorstCount, theNumMatches, theWorstMatch, theNumMedians, theWorstMedian);
	printf("    magnitudes within %.1e of the light's own calculation (%u in a band that is dark at that redshift)\n", theWorstMagnitude, theNumDark);
	ShutDownModelData(md);
	free(md);
}


//	------------------------------------------------------------------
//	Views and observers
//	------------------------------------------------------------------

static double PixelsPerUnit(ModelData *md, unsigned int aWidth, unsigned int aHeight)
{
	//	The field of view spans the larger of the view's width and height.
	return 0.5 * (aWidth > aHeight ? aWidth : aHeight) / tan(0.5 * md->itsFieldOfView * PI / 180.0);
}

static double ViewArea(ModelData *md, unsigned int aWidth, unsigned int aHeight)
{
	//	The solid angle of the view, a pyramid with half-angles a and b:  4 arcsin(sin a sin b).
	double	c = PixelsPerUnit(md, aWidth, aHeight);

	return 4.0 * asin(sin(atan(0.5 * aWidth / c)) * sin(atan(0.5 * aHeight / c)));
}

static bool InView(const SyntheticGalaxy *aGalaxy, unsigned int aWidth, unsigned int aHeight)
{
	return aGalaxy->itsX >= 0.0f && aGalaxy->itsX < (float) aWidth
		&& aGalaxy->itsY >= 0.0f && aGalaxy->itsY < (float) aHeight;
}

static void Turn(double anAngle, unsigned int anAxis, Matrix *aMatrix)
{
	//	about the x axis (0), the y axis (1) or the z axis (2)
	unsigned int	i = (anAxis + 1) % 3,
					j = (anAxis + 2) % 3;

	MatrixIdentity(aMatrix);
	aMatrix->m[i][i] =  cos(anAngle);	aMatrix->m[i][j] = sin(anAngle);
	aMatrix->m[j][i] = -sin(anAngle);	aMatrix->m[j][j] = cos(anAngle);
}

static void RandomTurn(Matrix *aMatrix)
{
	//	any turn, as likely as any other:  about z, then a tilt whose cosine is uniform, then about z again
	Matrix	theTurn;

	Turn(2.0 * PI * Random(), 2, aMatrix);
	Turn(acos(2.0 * Random() - 1.0), 0, &theTurn);
	MatrixProduct(aMatrix, &theTurn, aMatrix);
	Turn(2.0 * PI * Random(), 2, &theTurn);
	MatrixProduct(aMatrix, &theTurn, aMatrix);
}

#define MAX_FACES	64
typedef struct
{
	unsigned int	itsNumFaces;
	Vector			itsHalfspaces[MAX_FACES];
	Matrix			itsMatrices[MAX_FACES],
					itsInverses[MAX_FACES];
	double			itsOutradius;
} Tile;

static bool ReadTile(ModelData *md, Tile *aTile)
{
	unsigned int	f;

	aTile->itsNumFaces	= GetDirichletDomainFaces(md->itsDirichletDomain, MAX_FACES, aTile->itsHalfspaces, aTile->itsMatrices);
	aTile->itsOutradius	= DirichletDomainOutradius(md->itsDirichletDomain);
	CHECK(aTile->itsNumFaces >= 4 && aTile->itsNumFaces <= MAX_FACES, "the tile has %u faces", aTile->itsNumFaces);
	if (aTile->itsNumFaces > MAX_FACES)
		return false;
	for (f = 0; f < aTile->itsNumFaces; f++)
		MatrixGeometricInverse(&aTile->itsMatrices[f], &aTile->itsInverses[f]);
	return true;
}

static double FaceValue(const Tile *aTile, unsigned int aFace, const double p[4])
{
	const double	*h = aTile->itsHalfspaces[aFace].v;

	return h[0]*p[0] + h[1]*p[1] + h[2]*p[2] + h[3]*p[3];
}

static void PlaceObserver(const Tile *aTile, Matrix *aPlacement)
{
	//	A place uniform in the tile, by hyperbolic volume, turned at random:  uniform in the ball of the tile's
	//	outradius, kept if it lies on the inner side of every face.
	Matrix			theTurn1,
					theTurn2,
					theStep;
	double			s,
					theMost = sinh(aTile->itsOutradius) / aTile->itsOutradius;
	unsigned int	f;

	for ( ; ; )
	{
		s = aTile->itsOutradius * cbrt(Random());
		if (Random() >= pow(sinh(s) / s / theMost, 2.0))
			continue;
		RandomTurn(&theTurn1);
		RandomTurn(&theTurn2);
		MatrixIdentity(&theStep);
		theStep.m[2][2] = theStep.m[3][3] = cosh(s);
		theStep.m[2][3] = theStep.m[3][2] = sinh(s);
		MatrixProduct(&theTurn1, &theStep, aPlacement);
		MatrixProduct(aPlacement, &theTurn2, aPlacement);
		for (f = 0; f < aTile->itsNumFaces; f++)
			if (FaceValue(aTile, f, aPlacement->m[3]) > 0.0)
				break;
		if (f == aTile->itsNumFaces)
			return;
	}
}

static SyntheticGalaxy *Galaxies(ModelData *md, unsigned int aWidth, unsigned int aHeight, unsigned int *aNumber, SyntheticReport *aReport)
{
	SyntheticGalaxy	*theGalaxies	= NULL;
	unsigned int	theNumInView	= 0,
					i;
	ErrorText		theError;

	theError = MakeSyntheticGalaxies(md, aWidth, aHeight, &theGalaxies, aNumber, aReport);
	CHECK(theError == NULL, "MakeSyntheticGalaxies() reports an error");
	for (i = 0; i < *aNumber; i++)
		theNumInView += InView(&theGalaxies[i], aWidth, aHeight);
	CHECK(aReport->itsNumGalaxies == theNumInView, "the report says %u galaxies, and the list has %u in view", aReport->itsNumGalaxies, theNumInView);
	return theGalaxies;
}


//	------------------------------------------------------------------
//	2.  The settings
//	------------------------------------------------------------------

static int CompareDoubles(const void *p1, const void *p2)
{
	double	a = *(const double *) p1,
			b = *(const double *) p2;

	return (a < b ? -1 : (a > b ? +1 : 0));
}

static int CompareIdentities(const void *p1, const void *p2)
{
	const SyntheticGalaxy	*g1 = p1,
							*g2 = p2;

	if (g1->itsIdentity != g2->itsIdentity)
		return (g1->itsIdentity < g2->itsIdentity ? -1 : +1);
	return (g1->itsSinhDistance < g2->itsSinhDistance ? -1 : (g1->itsSinhDistance > g2->itsSinhDistance ? +1 : 0));
}

static int CompareMagnitudes(const void *p1, const void *p2)
{
	float	m1 = ((const SyntheticGalaxy *) p1)->itsMagnitude,
			m2 = ((const SyntheticGalaxy *) p2)->itsMagnitude;

	return (m1 < m2 ? -1 : (m1 > m2 ? +1 : 0));
}

static unsigned int NumShared(const SyntheticGalaxy *someGalaxies, unsigned int aNumber, const SyntheticGalaxy *someOthers, unsigned int anOtherNumber)
{
	//	How many of one list are in the other, bit for bit?  Both sorted by CompareIdentities().
	unsigned int	i = 0,
					j = 0,
					n = 0;
	int				theOrder;

	while (i < aNumber && j < anOtherNumber)
	{
		theOrder = CompareIdentities(&someGalaxies[i], &someOthers[j]);
		if (theOrder == 0)
		{
			if (memcmp(&someGalaxies[i], &someOthers[j], sizeof(SyntheticGalaxy)) == 0)
				n++;
			i++;
			j++;
		}
		else if (theOrder < 0)
			i++;
		else
			j++;
	}
	return n;
}

static void TestLegend(ModelData *md, ModelData *mdFlat)
{
	//	What the legend in the view says of the synthetic field, line by line.  mdFlat is a flat space with the field's
	//	switch on, where the legend must stay as it was.
	SyntheticSettings		s;
	char					theText[LEGEND_TEXT_SIZE],
							theItemText[LEGEND_TEXT_SIZE],
							theSum[LEGEND_TEXT_SIZE + 16],
							theRadius[64];
	unsigned int			i,
							j,
							theOldItems	= md->itsLegendItems;
	double					theOldView	= md->itsFieldOfView;
	SyntheticReport			theOldReport = md->itsSyntheticReport;
	static const struct
	{
		double		itsRadius;
		const char	*itsText;
	} theRadii[] =
	{
		{10.0, "10"}, {12.34, "12.3"}, {99.94, "99.9"}, {99.96, "100"}, {253.0, "253"}, {999.4, "999"}, {999.6, "1,000"},
		{9068.7, "9,069"}, {123456.0, "123,456"}, {1200000.0, "1,200,000"}, {2000000.0, "2,000,000"}
	};

	for (i = 0; i < sizeof(theRadii) / sizeof(theRadii[0]); i++)
	{
		SyntheticRadiusText(theRadii[i].itsRadius, theRadius, sizeof(theRadius));
		CHECK(strcmp(theRadius, theRadii[i].itsText) == 0, "an R of %g is written %s, not %s", theRadii[i].itsRadius, theRadius, theRadii[i].itsText);
	}

	SetLegendStrings(md, "A Hyperbolic Space", "3 objects a tile", "Version 1.2.3");
	SetLegendItems(md, ALL_LEGEND_ITEMS);
	for (j = 0; j < 4; j++)
	{
		const char	*theRight;

		SetUpSyntheticSettings(&s);
		s.itsFlag			= true;
		md->itsFieldOfView	= 0.0517;
		switch (j)
		{
			case 0:		//	at the start
				s.itsFieldNumber			= 7;
				md->itsSyntheticReport		= (SyntheticReport) {1234567, 29.0, false};
				theRight =	"A Hyperbolic Space\nSynthetic deep field 7: 1,234,567 galaxies\nR = 9,069 Mpc (matched), z ≤ 6, magnitude ≤ 29.0\n"
							"Galaxies as measured nearby, but sizes × 2, 5% young light\nField of view: 0.0517°\nBrightness × 1\nNo redshift colors\n"
							"de Sitter: z + 1 = cosh d, D_L = tanh d\nGalaxies spread evenly through space\nVersion 1.2.3";
				break;
			case 1:		//	everything else, with the budget's cut
				StartSyntheticSettings(&s, SyntheticStartMeasured);
				s.itsRadiusChoice			= SyntheticRadius253;
				s.itsDensityRule			= SyntheticThroughTiles;
				s.itsRedshiftLimit			= 2.5;
				md->itsSyntheticReport		= (SyntheticReport) {90012, 25.04, true};
				md->itsDistanceLaw			= DistanceLawDeSitterMetric;
				md->itsRedshiftColoring		= RedshiftColoringSpectrum;
				md->itsRedshiftRange		= 1000.0;
				md->itsBlackBeyondRange		= true;
				md->itsBrightness			= 4.0;
				theRight =	"A Hyperbolic Space\nSynthetic deep field 1: the brightest 90,012 galaxies\nR = 253 Mpc, z ≤ 2.5, magnitude ≤ 25.0\n"
							"Galaxies as measured nearby\nField of view: 0.0517°\nBrightness × 4\nz_max = 1,000, black beyond\n"
							"de Sitter: z + 1 = cosh d, D_L = sinh d cosh d\nGalaxies spread evenly through the tiles\nVersion 1.2.3";
				break;
			case 2:		//	a law that the field doesn't know:  it keeps de Sitter's
				s.itsRadiusChoice			= SyntheticRadiusCustom;
				s.itsCustomRadius			= 12.34;
				s.itsNumberFactor			= 0.5;
				s.itsYoungShare				= 0.0;
				s.itsMagnitudeLimit			= 26.96;
				md->itsSyntheticReport		= (SyntheticReport) {1, 26.96, false};
				md->itsDistanceLaw			= DistanceLawNone;
				md->itsRedshiftColoring		= RedshiftColoringSpectrum;
				md->itsRedshiftRange		= 6.0;
				theRight =	"A Hyperbolic Space\nSynthetic deep field 1: 1 galaxy\nR = 12.3 Mpc, z ≤ 6, magnitude ≤ 27.0\n"
							"Galaxies as measured nearby, but numbers × 0.5, sizes × 2\nField of view: 0.0517°\nBrightness × 1\nz_max = 6\n"
							"de Sitter: z + 1 = cosh d, D_L = tanh d\nGalaxies spread evenly through space\nVersion 1.2.3";
				break;
			default:	//	switched off
				s.itsFlag					= false;
				theRight					= NULL;
				break;
		}
		SetSyntheticSettings(md, &s);
		LegendText(md, 4321, theText, sizeof(theText));
		if (theRight != NULL)
			CHECK(strcmp(theText, theRight) == 0, "the legend, case %u, says\n%s\n    and not\n%s", j, theText, theRight);
		else
			CHECK(strstr(theText, "ynthetic") == NULL && strstr(theText, "alax") == NULL && strstr(theText, "\nTiles visible: 4,321\nr_max = ") != NULL
				&& strstr(theText, "Fog length") != NULL && strstr(theText, "3 objects a tile") != NULL,
				"with the field switched off, the legend says\n%s", theText);

		//	Each item alone gives its own lines, and the items together those of each, in order.
		theSum[0] = 0;
		for (i = 0; i < NUM_LEGEND_ITEMS; i++)
		{
			//	the order in the legend:  the law comes before the version
			unsigned int	theItem = (i == 12 ? LegendItemDistanceLaw : i == 13 ? LegendItemVersion : 1u << i);

			SetLegendItems(md, theItem);
			LegendText(md, 4321, theItemText, sizeof(theItemText));
			if (theRight != NULL && (theItem == LegendItemObjects || theItem == LegendItemFieldOfView))
				continue;	//	their order is the other way round in the synthetic field;  see below
			if (theItemText[0] != 0)
				snprintf(theSum + strlen(theSum), sizeof(theSum) - strlen(theSum), "%s%s", theSum[0] != 0 ? "\n" : "", theItemText);
			if (theRight != NULL && theItem == LegendItemDrawDepth)
			{
				SetLegendItems(md, LegendItemObjects);
				LegendText(md, 4321, theItemText, sizeof(theItemText));
				snprintf(theSum + strlen(theSum), sizeof(theSum) - strlen(theSum), "\n%s", theItemText);
				SetLegendItems(md, LegendItemFieldOfView);
				LegendText(md, 4321, theItemText, sizeof(theItemText));
				snprintf(theSum + strlen(theSum), sizeof(theSum) - strlen(theSum), "\n%s", theItemText);
			}
		}
		CHECK(strcmp(theSum, theText) == 0, "the legend, case %u, isn't the sum of its items:\n%s\n    and\n%s", j, theText, theSum);
		SetLegendItems(md, ALL_LEGEND_ITEMS);

		md->itsDistanceLaw		= DistanceLawByGeometry;
		md->itsRedshiftColoring	= RedshiftColoringNone;
		md->itsRedshiftRange	= DEFAULT_REDSHIFT_RANGE;
		md->itsBlackBeyondRange	= false;
		md->itsBrightness		= 1.0;
	}

	//	In a flat space the switch changes nothing.
	SetLegendItems(mdFlat, ALL_LEGEND_ITEMS);
	LegendText(mdFlat, 4321, theText, sizeof(theText));
	SetUpSyntheticSettings(&s);
	SetSyntheticSettings(mdFlat, &s);
	LegendText(mdFlat, 4321, theItemText, sizeof(theItemText));
	CHECK(strcmp(theText, theItemText) == 0 && strstr(theText, "Tiles visible: 4,321") != NULL, "in a flat space the legend says\n%s\n    and with the field switched off\n%s", theText, theItemText);

	md->itsFieldOfView		= theOldView;
	md->itsSyntheticReport	= theOldReport;
	SetLegendItems(md, theOldItems);
	printf("    the legend's lines, in three states of the field, switched off, and in a flat space\n");
}

static void TestPanelTexts(ModelData *md)
{
	//	The Deep Tiling panel's status lines while the synthetic field shows:  the galaxies in the view, and
	//	what the model gives with its R.
	SyntheticSettings	s;
	char				theText[1024],
						theNumber[64];
	unsigned int		i;
	double				theCount;
	static const struct
	{
		double		itsNumber;
		const char	*itsText;
	} theNumbers[] =
	{
		{0.0, "less than 0.01"}, {0.0099, "less than 0.01"}, {0.0101, "0.01"}, {0.234, "0.23"}, {0.996, "1"}, {4.06, "4.1"}, {9.96, "10"},
		{72.1, "72"}, {926.6, "930"}, {994.9, "990"}, {995.1, "1,000"}, {9068.7, "9,100"}, {372000.0, "370,000"}, {994999.0, "990,000"},
		{996000.0, "1 million"}, {4.06e6, "4.1 million"}, {1.58e10, "16 billion"}, {3.44e11, "340 billion"}, {9.96e11, "1 trillion"},
		{4.1e16, "41 quadrillion"}, {1.7e19, "17 quintillion"}, {4.5e20, "450 quintillion"}, {NAN, "less than 0.01"}
	};
	static const struct
	{
		SyntheticReport	itsReport;
		const char		*itsText;
	} theReports[] =
	{
		{{0, 29.0, false},			"Synthetic galaxies in this view: 0"},
		{{10012, 29.0, false},		"Synthetic galaxies in this view: 10,012"},
		{{90012, 26.34, true},		"Synthetic galaxies in this view: the brightest 90,012\n(down to magnitude 26.3, as many as the View tab's frame budget allows)"}
	};

	for (i = 0; i < sizeof(theNumbers) / sizeof(theNumbers[0]); i++)
	{
		LargeNumberText(theNumbers[i].itsNumber, theNumber, sizeof(theNumber));
		CHECK(strcmp(theNumber, theNumbers[i].itsText) == 0, "%g is written %s, not %s", theNumbers[i].itsNumber, theNumber, theNumbers[i].itsText);
	}
	for (i = 0; i < sizeof(theReports) / sizeof(theReports[0]); i++)
	{
		SyntheticCountText(&theReports[i].itsReport, theText, sizeof(theText));
		CHECK(strcmp(theText, theReports[i].itsText) == 0, "the panel says\n%s\n    and not\n%s", theText, theReports[i].itsText);
	}

	for (i = 0; i < 5; i++)
	{
		const char	*theRight	= NULL;

		SetUpSyntheticSettings(&s);
		s.itsFlag = true;
		switch (i)
		{
			case 0:	//	at the start
				theRight = "R = 9,069 megaparsecs, which gives the Hubble Ultra Deep Field as many galaxies as its catalog, 10,040. "
						   "Half of those down to magnitude 29.0 lie nearer than z = 0.94. A tile holds about 16 billion.";
				break;
			case 1:
				s.itsRadiusChoice	= SyntheticRadius4000;
				s.itsMagnitudeLimit	= 26.0;
				break;
			case 2:
				s.itsRadiusChoice	= SyntheticRadiusCustom;
				s.itsCustomRadius	= 10.0;
				s.itsRedshiftLimit	= 2.0;
				break;
			case 3:	//	as few galaxies as the settings allow:  an R still gives the catalog's number
				s.itsNumberFactor	= MIN_SYNTHETIC_NUMBER_FACTOR;
				s.itsRedshiftLimit	= MIN_SYNTHETIC_REDSHIFT;
				s.itsFaintEnd		= MIN_SYNTHETIC_FAINT_END;
				break;
			case 4:	//	only the nearest
				s.itsRadiusChoice	= SyntheticRadius1200000;
				s.itsMagnitudeLimit	= 14.0;
				break;
		}
		SetSyntheticSettings(md, &s);
		SyntheticModelText(md, theText, sizeof(theText));
		if (theRight != NULL)
			CHECK(strcmp(theText, theRight) == 0, "the panel says\n%s\n    and not\n%s", theText, theRight);
		else
		{
			char	theParts[3][256],
					theRadius[64],
					theOwn[1024];

			theCount = SyntheticCountInUltraDeepField(md);
			SyntheticRadiusText(SyntheticRadius(md), theRadius, sizeof(theRadius));
			LargeNumberText(theCount, theNumber, sizeof(theNumber));
			CHECK((i == 3) == (fabs(theCount - 10040.0) < 1.0), "case %u has %g galaxies in the Ultra Deep Field", i, theCount);
			CHECK((i == 2) == (theCount < 0.01), "case %u has %g galaxies in the Ultra Deep Field", i, theCount);
			CHECK((i == 4) == (SyntheticMedianRedshift(md) < 0.001), "case %u has the median redshift %g", i, SyntheticMedianRedshift(md));
			if (i == 3)
				snprintf(theParts[0], sizeof(theParts[0]), "R = %s megaparsecs, which gives the Hubble Ultra Deep Field as many galaxies as its catalog, 10,040. ", theRadius);
			else
				snprintf(theParts[0], sizeof(theParts[0]), "R = %s megaparsecs, which gives the Hubble Ultra Deep Field %s%s galaxies. Its catalog has 10,040. ", theRadius, i == 2 ? "" : "about ", theNumber);
			if (i == 4)
				snprintf(theParts[1], sizeof(theParts[1]), "More than half of those down to magnitude 14.0 lie nearer than z = 0.001. ");
			else
				snprintf(theParts[1], sizeof(theParts[1]), "Half of those down to magnitude %.1f lie nearer than z = %.2g. ", s.itsMagnitudeLimit, SyntheticMedianRedshift(md));
			LargeNumberText(SyntheticGalaxiesPerTile(md), theNumber, sizeof(theNumber));
			snprintf(theParts[2], sizeof(theParts[2]), "A tile holds about %s.", theNumber);
			snprintf(theOwn, sizeof(theOwn), "%s%s%s", theParts[0], theParts[1], theParts[2]);
			CHECK(strcmp(theText, theOwn) == 0, "case %u:  the panel says\n%s\n    and not\n%s", i, theText, theOwn);
		}
		if (i == 2 || i == 4)
			printf("    \"%s\"\n", theText);
	}

	//	A buffer that is too short gets no half of a letter, and nothing past its end.
	for (i = 1; i < 200; i++)
	{
		memset(theText, 'x', sizeof(theText));
		SyntheticModelText(md, theText, i);
		CHECK(strlen(theText) < i && theText[i] == 'x', "a text of %u bytes runs over a buffer of %u", (unsigned int) strlen(theText), i);
	}
}

//	The settings one by one, as the program's preferences and the files of saved views hold them.
//	Files written once are read for years, so the names below may never change.
static const struct
{
	const char				*itsKey;
	SyntheticSettingType	itsType;
	size_t					itsOffset;
} gFileSettings[] =
{
	{"Synthetic.On",			SyntheticSettingFlag,	offsetof(SyntheticSettings, itsFlag)},
	{"Synthetic.Radius",		SyntheticSettingWhole,	offsetof(SyntheticSettings, itsRadiusChoice)},
	{"Synthetic.CustomRadius",	SyntheticSettingReal,	offsetof(SyntheticSettings, itsCustomRadius)},
	{"Synthetic.Density",		SyntheticSettingWhole,	offsetof(SyntheticSettings, itsDensityRule)},
	{"Synthetic.Magnitude",		SyntheticSettingReal,	offsetof(SyntheticSettings, itsMagnitudeLimit)},
	{"Synthetic.RedshiftLimit",	SyntheticSettingReal,	offsetof(SyntheticSettings, itsRedshiftLimit)},
	{"Synthetic.FaintEnd",		SyntheticSettingReal,	offsetof(SyntheticSettings, itsFaintEnd)},
	{"Synthetic.Numbers",		SyntheticSettingReal,	offsetof(SyntheticSettings, itsNumberFactor)},
	{"Synthetic.Sizes",			SyntheticSettingReal,	offsetof(SyntheticSettings, itsSizeFactor)},
	{"Synthetic.YoungStars",	SyntheticSettingReal,	offsetof(SyntheticSettings, itsYoungShare)},
	{"Synthetic.Exposure",		SyntheticSettingReal,	offsetof(SyntheticSettings, itsExposure)},
	{"Synthetic.Stretch",		SyntheticSettingReal,	offsetof(SyntheticSettings, itsStretch)},
	{"Synthetic.Blur",			SyntheticSettingFlag,	offsetof(SyntheticSettings, itsBlurFlag)},
	{"Synthetic.Sky",			SyntheticSettingFlag,	offsetof(SyntheticSettings, itsSkyFlag)},
	{"Synthetic.FieldNumber",	SyntheticSettingWhole,	offsetof(SyntheticSettings, itsFieldNumber)}
};
#define NUM_FILE_SETTINGS	(sizeof(gFileSettings) / sizeof(gFileSettings[0]))

static double FieldOf(const SyntheticSettings *someSettings, unsigned int aSetting)	//	read without GetSyntheticSetting()
{
	const char	*theField = (const char *) someSettings + gFileSettings[aSetting].itsOffset;

	switch (gFileSettings[aSetting].itsType)
	{
		case SyntheticSettingFlag:	return (*(const bool *) theField ? 1.0 : 0.0);
		case SyntheticSettingWhole:	return (double) *(const unsigned int *) theField;	//	the enumerations are of this size too
		default:					return *(const double *) theField;
	}
}

static void TestSettingsByName(void)
{
	SyntheticSettings	s,
						t,
						u;
	unsigned int		i,
						j,
						k,
						theFailures = 0;
	static const double	theValues[NUM_FILE_SETTINGS][2] =	//	two that each setting may have, neither of them its starting value
							{{1, 1}, {1, 4}, {123.0, 1.0e6}, {1, 1}, {14.0, 28.5}, {0.05, 3.25}, {-20.0, -12.5}, {0.01, 77.0}, {0.1, 1.0}, {0.0, 1.0},
							 {15.0, 24.25}, {0.5, 1.0}, {0, 0}, {0, 0}, {2, 999999}},
						theNonsense[5] = {NAN, INFINITY, -INFINITY, -1.0e300, 1.0e300};

	_Static_assert(sizeof(SyntheticRadiusChoice) == sizeof(unsigned int) && sizeof(SyntheticDensityRule) == sizeof(unsigned int), "FieldOf() reads enumerations as whole numbers");

	CHECK(NUM_SYNTHETIC_SETTINGS == NUM_FILE_SETTINGS, "%u settings have names, not %u", (unsigned int) NUM_SYNTHETIC_SETTINGS, (unsigned int) NUM_FILE_SETTINGS);
	if (NUM_SYNTHETIC_SETTINGS != NUM_FILE_SETTINGS)
		return;
	for (i = 0; i < NUM_FILE_SETTINGS; i++)
	{
		CHECK(strcmp(SyntheticSettingKey((SyntheticSetting) i), gFileSettings[i].itsKey) == 0, "setting %u is %s, not %s", i, SyntheticSettingKey((SyntheticSetting) i), gFileSettings[i].itsKey);
		CHECK(SyntheticSettingTypeOf((SyntheticSetting) i) == gFileSettings[i].itsType, "%s has the wrong type", gFileSettings[i].itsKey);

		//	Each reads its own field, and changes only that one.
		for (k = 0; k < 2; k++)
		{
			SetUpSyntheticSettings(&s);
			t = s;
			CHECK_FEW(theFailures, FieldOf(&s, i) != theValues[i][k], "%s starts at %g already", gFileSettings[i].itsKey, theValues[i][k]);
			PutSyntheticSetting(&t, (SyntheticSetting) i, theValues[i][k]);
			CHECK_FEW(theFailures, FieldOf(&t, i) == theValues[i][k], "%s, set to %g, holds %g", gFileSettings[i].itsKey, theValues[i][k], FieldOf(&t, i));
			for (j = 0; j < NUM_FILE_SETTINGS; j++)
			{
				CHECK_FEW(theFailures, GetSyntheticSetting(&t, (SyntheticSetting) j) == FieldOf(&t, j), "%s reads as %g, but is %g", gFileSettings[j].itsKey, GetSyntheticSetting(&t, (SyntheticSetting) j), FieldOf(&t, j));
				CHECK_FEW(theFailures, j == i || FieldOf(&t, j) == FieldOf(&s, j), "setting %s changes %s", gFileSettings[i].itsKey, gFileSettings[j].itsKey);
			}
			u = t;
			FitSyntheticSettings(&u);
			CHECK_FEW(theFailures, memcmp(&t, &u, sizeof(t)) == 0, "%s at %g is outside its range", gFileSettings[i].itsKey, theValues[i][k]);
			PutSyntheticSetting(&t, (SyntheticSetting) i, FieldOf(&s, i));
			CHECK_FEW(theFailures, memcmp(&s, &t, sizeof(s)) == 0, "%s doesn't go back to what it was", gFileSettings[i].itsKey);
		}

		//	A damaged file:  a number that makes no sense leaves settings that do.
		for (k = 0; k < 5; k++)
		{
			SetUpSyntheticSettings(&t);
			t.itsRadiusChoice	= SyntheticRadius4000;
			t.itsDensityRule	= SyntheticThroughTiles;
			s = t;
			PutSyntheticSetting(&t, (SyntheticSetting) i, theNonsense[k]);
			u = t;
			FitSyntheticSettings(&u);
			CHECK_FEW(theFailures, memcmp(&t, &u, sizeof(t)) == 0, "%s takes %g as it is", gFileSettings[i].itsKey, theNonsense[k]);
			for (j = 0; j < NUM_FILE_SETTINGS; j++)
				CHECK_FEW(theFailures, j == i || FieldOf(&t, j) == FieldOf(&s, j), "setting %s to %g changes %s", gFileSettings[i].itsKey, theNonsense[k], gFileSettings[j].itsKey);
			if (i == 1 || i == 3)
				CHECK_FEW(theFailures, FieldOf(&t, i) == FieldOf(&s, i), "%s takes the choice %g, which doesn't exist", gFileSettings[i].itsKey, theNonsense[k]);
		}
	}
	SetUpSyntheticSettings(&t);
	PutSyntheticSetting(&t, SyntheticSettingRadius, NUM_SYNTHETIC_RADIUS_CHOICES);
	PutSyntheticSetting(&t, SyntheticSettingDensity, NUM_SYNTHETIC_DENSITY_RULES);
	CHECK(t.itsRadiusChoice == SyntheticRadiusMatched && t.itsDensityRule == SyntheticThroughSpace, "a choice past the last is taken");
	PutSyntheticSetting(&t, SyntheticSettingOn, NAN);
	CHECK( ! t.itsFlag, "a switch that isn't a number is on");

	//	Which starting values the settings have, whatever the switch, the field's number and a custom R out of use
	for (k = 0; k < NUM_SYNTHETIC_STARTS; k++)
	{
		SetUpSyntheticSettings(&s);
		StartSyntheticSettings(&s, (SyntheticStart) k);
		CHECK(SyntheticStartOf(&s) == (int) k, "starting values %u are taken for %d", k, SyntheticStartOf(&s));
		for (i = 0; i < NUM_FILE_SETTINGS; i++)
		{
			t = s;
			PutSyntheticSetting(&t, (SyntheticSetting) i, theValues[i][k == 0 ? 0 : 1]);
			if (i == SyntheticSettingSizes)	//	(1 is the measured start's own)
				PutSyntheticSetting(&t, SyntheticSettingSizes, 3.0);
			if (i == SyntheticSettingYoungStars)
				PutSyntheticSetting(&t, SyntheticSettingYoungStars, 0.5);
			if (i == SyntheticSettingOn || i == SyntheticSettingFieldNumber || i == SyntheticSettingCustomRadius)
				CHECK(SyntheticStartOf(&t) == (int) k, "%s makes starting values %u unknown", gFileSettings[i].itsKey, k);
			else
				CHECK(SyntheticStartOf(&t) == -1, "with another %s the settings are still taken for starting values %d", gFileSettings[i].itsKey, SyntheticStartOf(&t));
		}
	}

	//	What a slider gives, against the number that printf() writes with as many digits
	for (i = 0; i < NUM_FILE_SETTINGS; i++)
	{
		static const char * const	theFormats[NUM_FILE_SETTINGS] = {NULL, NULL, "%.1e", NULL, "%.1f", "%.1e", "%.1f", "%.1e", "%.1e", "%.2f", "%.1f", "%.2f", NULL, NULL, NULL};
		double						v,
									w,
									theLow,
									theHigh;
		char						theText[32];

		for (k = 0; k < NUM_SYNTHETIC_STARTS; k++)	//	a slider, logarithmic or not, that comes back to a starting value
		{
			SetUpSyntheticSettings(&s);
			StartSyntheticSettings(&s, (SyntheticStart) k);
			v = FieldOf(&s, i);
			CHECK(RoundSyntheticSetting((SyntheticSetting) i, v) == v, "%s's starting value, %g, is rounded to %.17g", gFileSettings[i].itsKey, v, RoundSyntheticSetting((SyntheticSetting) i, v));
			if (theFormats[i] != NULL && theFormats[i][3] == 'e')
				for (j = 0; j < 3; j++)
				{
					w = RoundSyntheticSetting((SyntheticSetting) i, pow(10.0, log10(v) + ((double) j - 1.0) * 1.0e-15));
					CHECK(w == v, "%s's logarithmic slider makes %.17g of its starting value %g", gFileSettings[i].itsKey, w, v);
				}
		}
		if (theFormats[i] == NULL)
			continue;
		PutSyntheticSetting(&s, (SyntheticSetting) i, -1.0e9);
		theLow = FieldOf(&s, i);
		PutSyntheticSetting(&s, (SyntheticSetting) i, 1.0e9);
		theHigh = FieldOf(&s, i);
		CHECK(theLow < theHigh && RoundSyntheticSetting((SyntheticSetting) i, theLow) == theLow && RoundSyntheticSetting((SyntheticSetting) i, theHigh) == theHigh,
			"the ends of %s's range, %g and %g, aren't rounded numbers", gFileSettings[i].itsKey, theLow, theHigh);
		for (j = 0; j < 20000; j++)
		{
			v = (theFormats[i][3] == 'e' ? LogUniform(theLow, theHigh) : Between(theLow, theHigh));
			w = RoundSyntheticSetting((SyntheticSetting) i, v);
			snprintf(theText, sizeof(theText), theFormats[i], v);
			CHECK_FEW(theFailures, w == strtod(theText, NULL), "%s of %.17g is rounded to %.17g, not %s", gFileSettings[i].itsKey, v, w, theText);
			CHECK_FEW(theFailures, w >= theLow && w <= theHigh, "%s of %.17g is rounded out of its range", gFileSettings[i].itsKey, v);
		}
	}
	printf("    %u settings by name, in and out, with nonsense in their place;  the starting values recognized, also from a slider\n", (unsigned int) NUM_FILE_SETTINGS);
}

static void TestSettings(const char *aHyperbolicPath, const char *aFlatPath, const char *aSphericalPath)
{
	ModelData			*md,
						*mdOther;
	SyntheticSettings	s,
						t;
	SyntheticGalaxy		*theGalaxies,
						*theOthers;
	SyntheticReport		theReport,
						theOtherReport;
	Tile				theTile;
	unsigned int		theNumber,
						theOtherNumber,
						theChangeCount,
						theBudget,
						i,
						j,
						theFailures = 0;
	double				*theValue,
						theCut,
						R1,
						R2,
						N1;
	static const unsigned int	theBudgets[5] = {10000, 12345, 30000, 60000, 1000000};
	static const struct
	{
		size_t	itsOffset;
		double	itsLeast,
				itsMost,
				itsDefault;
	} theRanges[] =
	{
		{offsetof(SyntheticSettings, itsCustomRadius),		10.0,	2.0e6,	4000.0},
		{offsetof(SyntheticSettings, itsMagnitudeLimit),	14.0,	32.0,	29.0},
		{offsetof(SyntheticSettings, itsRedshiftLimit),		0.05,	7.0,	6.0},
		{offsetof(SyntheticSettings, itsFaintEnd),			-20.0,	-12.0,	-16.0},
		{offsetof(SyntheticSettings, itsNumberFactor),		0.01,	100.0,	1.0},
		{offsetof(SyntheticSettings, itsSizeFactor),		0.1,	10.0,	1.0},
		{offsetof(SyntheticSettings, itsYoungShare),		0.0,	1.0,	0.0},
		{offsetof(SyntheticSettings, itsExposure),			15.0,	31.0,	22.0},
		{offsetof(SyntheticSettings, itsStretch),			0.0,	1.0,	0.0}
	};

	//	The starting values
	memset(&s, 0xFF, sizeof(s));
	SetUpSyntheticSettings(&s);
	CHECK( ! s.itsFlag && s.itsFieldNumber == 1, "the synthetic field starts on, or with field %u", s.itsFieldNumber);
	CHECK(s.itsRadiusChoice == SyntheticRadiusMatched && s.itsDensityRule == SyntheticThroughSpace && s.itsMagnitudeLimit == 29.0
		&& s.itsRedshiftLimit == 6.0 && s.itsFaintEnd == -16.0 && s.itsNumberFactor == 1.0 && s.itsSizeFactor == 2.0 && s.itsYoungShare == 0.05
		&& s.itsExposure == 22.0 && s.itsStretch == 0.0 && s.itsBlurFlag && s.itsSkyFlag, "the settings at launch aren't those closest to the Ultra Deep Field");
	s.itsFlag			= true;
	s.itsFieldNumber	= 77;
	s.itsRadiusChoice	= SyntheticRadius253;
	s.itsDensityRule	= SyntheticThroughTiles;
	s.itsBlurFlag		= s.itsSkyFlag = false;
	for (i = 0; i < sizeof(theRanges) / sizeof(theRanges[0]); i++)
		*(double *)((char *) &s + theRanges[i].itsOffset) = 12.3;
	StartSyntheticSettings(&s, SyntheticStartMeasured);
	CHECK(s.itsRadiusChoice == SyntheticRadiusMatched && s.itsDensityRule == SyntheticThroughSpace && s.itsMagnitudeLimit == 29.0
		&& s.itsRedshiftLimit == 6.0 && s.itsFaintEnd == -16.0 && s.itsNumberFactor == 1.0 && s.itsSizeFactor == 1.0 && s.itsYoungShare == 0.0
		&& s.itsExposure == 22.0 && s.itsStretch == 0.0 && s.itsBlurFlag && s.itsSkyFlag && s.itsCustomRadius == 4000.0, "the measured starting values are off");
	CHECK(s.itsFlag && s.itsFieldNumber == 77, "the starting values change the switch or the field's number");

	//	Each number in its range
	for (i = 0; i < sizeof(theRanges) / sizeof(theRanges[0]); i++)
	{
		static const double	theAsks[6] = {-1.0e300, 1.0e300, NAN, INFINITY, -INFINITY, 0.0};

		for (j = 0; j < 7; j++)
		{
			double	theAsk		= (j < 6 ? theAsks[j] : 0.37 * theRanges[i].itsLeast + 0.63 * theRanges[i].itsMost),
					theRight	= (isfinite(theAsk) ? fmin(fmax(theAsk, theRanges[i].itsLeast), theRanges[i].itsMost) : theRanges[i].itsDefault);

			SetUpSyntheticSettings(&s);
			t			= s;
			theValue	= (double *)((char *) &t + theRanges[i].itsOffset);
			*theValue	= theAsk;
			FitSyntheticSettings(&t);
			CHECK_FEW(theFailures, *theValue == theRight, "setting %u, asked for %g, becomes %g, not %g", i, theAsk, *theValue, theRight);
			*theValue	= *(double *)((char *) &s + theRanges[i].itsOffset);
			CHECK_FEW(theFailures, memcmp(&s, &t, sizeof(s)) == 0, "fitting setting %u changes another", i);
		}
	}
	SetUpSyntheticSettings(&s);
	s.itsRadiusChoice	= (SyntheticRadiusChoice) 99;
	s.itsDensityRule	= (SyntheticDensityRule) 99;
	s.itsFieldNumber	= 0;
	FitSyntheticSettings(&s);
	CHECK(s.itsRadiusChoice == SyntheticRadiusMatched && s.itsDensityRule == SyntheticThroughSpace && s.itsFieldNumber == 1, "a choice that doesn't exist isn't mended");
	s.itsFieldNumber	= 4000000000u;
	FitSyntheticSettings(&s);
	CHECK(s.itsFieldNumber == 999999, "field 4,000,000,000 becomes %u", s.itsFieldNumber);

	TestSettingsByName();

	//	Where it applies
	for (i = 0; i < 2; i++)
	{
		md = LoadSpace(i == 0 ? aFlatPath : aSphericalPath, 1.0);
		if (md == NULL) { gFailures++; return; }
		SetUpSyntheticSettings(&s);
		s.itsFlag = true;
		SetSyntheticSettings(md, &s);
		CHECK( ! SyntheticFieldActive(md), "the synthetic field is active in %s", SpaceName(i == 0 ? aFlatPath : aSphericalPath));
		theGalaxies = Galaxies(md, 300, 300, &theNumber, &theReport);
		CHECK(theNumber == 0 && theGalaxies == NULL, "%s has %u synthetic galaxies", SpaceName(i == 0 ? aFlatPath : aSphericalPath), theNumber);
		FreeSyntheticGalaxies(&theGalaxies);
		free(md);	//	(the tests leak the rest;  the process ends soon)
	}
	md = LoadSpace(aHyperbolicPath, 1.0);
	if (md == NULL || ! ReadTile(md, &theTile)) { gFailures++; return; }
	CHECK( ! md->itsSynthetic.itsFlag && ! SyntheticFieldActive(md), "the synthetic field is on in a new model");
	SetUpSyntheticSettings(&s);
	s.itsFlag			= true;
	s.itsSizeFactor		= 1.0e9;
	theChangeCount		= (unsigned int) md->itsChangeCount;
	SetSyntheticSettings(md, &s);
	CHECK(SyntheticFieldActive(md), "the synthetic field isn't active in %s", SpaceName(aHyperbolicPath));
	CHECK((unsigned int) md->itsChangeCount != theChangeCount, "new settings don't ask for a new frame");
	CHECK(md->itsSynthetic.itsSizeFactor == 10.0, "SetSyntheticSettings() doesn't fit the settings to their ranges");

	//	The tables follow the settings:  the same numbers after other settings as before them, and as in a new model.
	SetUpSyntheticSettings(&s);
	s.itsFlag = true;
	SetSyntheticSettings(md, &s);
	R1 = SyntheticRadius(md);
	N1 = SyntheticCountPerSteradian(md, 27.0);
	for (i = 0; i < 8; i++)
	{
		t = s;
		switch (i)
		{
			case 0:	t.itsRadiusChoice	= SyntheticRadius253;		break;
			case 1:	t.itsDensityRule	= SyntheticThroughTiles;	break;
			case 2:	t.itsRedshiftLimit	= 1.0;						break;
			case 3:	t.itsFaintEnd		= -18.0;					break;
			case 4:	t.itsNumberFactor	= 2.0;						break;
			case 5:	t.itsYoungShare		= 0.0;						break;
			case 6:	md->itsDistanceLaw	= DistanceLawDeSitterMetric;	break;
			case 7:	t.itsRadiusChoice	= SyntheticRadiusCustom;	break;
		}
		SetSyntheticSettings(md, &t);
		CHECK(SyntheticCountPerSteradian(md, 27.0) != N1, "change %u leaves the number of galaxies as it was", i);
		md->itsDistanceLaw	= DistanceLawByGeometry;
		SetSyntheticSettings(md, &s);
		CHECK(SyntheticRadius(md) == R1 && SyntheticCountPerSteradian(md, 27.0) == N1, "after change %u and back, R is %g instead of %g", i, SyntheticRadius(md), R1);
	}
	mdOther = LoadSpace(aHyperbolicPath, 1.0);
	if (mdOther != NULL)
	{
		SetSyntheticSettings(mdOther, &s);
		R2 = SyntheticRadius(mdOther);
		CHECK(R1 == R2, "R is %.17g in one model and %.17g in another", R1, R2);
		ShutDownModelData(mdOther);
		free(mdOther);
	}

	//	To open another space, the program works on a copy of the settings, and then frees the copy.
	//	The copy has the same settings and tables of its own, or the tables in use would go with it.
	R1		= SyntheticRadius(md);
	mdOther	= CopyModelDataSettings(md);
	CHECK(mdOther != NULL && mdOther->itsSyntheticModel == NULL && md->itsSyntheticModel != NULL, "a copy shares the tables of its original");
	if (mdOther != NULL && mdOther->itsSyntheticModel == NULL)
	{
		CHECK(memcmp(&mdOther->itsSynthetic, &md->itsSynthetic, sizeof(md->itsSynthetic)) == 0, "a copy has other settings");
		CHECK(SyntheticRadius(mdOther) == R1, "R is %g in a copy, not %g", SyntheticRadius(mdOther), R1);
		FreeModelDataCopy(&mdOther);
		CHECK(SyntheticRadius(md) == R1 && SyntheticCountPerSteradian(md, 27.0) == N1, "without its copy, R is %g, not %g", SyntheticRadius(md), R1);
	}

	//	The galaxies that a tile holds:  their density times R³ times the tile's volume
	CHECK(md->itsVolumeEstimate > 0.5 && md->itsVolumeEstimate < 2.0, "the tile's volume is taken for %g", md->itsVolumeEstimate);
	for (i = 0; i < 4; i++)
	{
		double			theRight = 0.0;
		unsigned int	k;

		t = s;
		switch (i)
		{
			case 1:	t.itsRadiusChoice	= SyntheticRadius253;																break;
			case 2:	t.itsFaintEnd		= -12.0;	t.itsNumberFactor	= 3.0;											break;
			case 3:	t.itsDensityRule	= SyntheticThroughTiles;	t.itsMagnitudeLimit = 20.0;	t.itsRedshiftLimit = 0.1;	break;	//	limits of the view, not of the tile
		}
		SetSyntheticSettings(md, &t);
		for (k = 0; k < NUM_TYPES; k++)
			theRight += t.itsNumberFactor * OwnCumulative(k, t.itsFaintEnd);
		theRight *= pow(SyntheticRadius(md), 3.0) * md->itsVolumeEstimate;
		CHECK(fabs(SyntheticGalaxiesPerTile(md) / theRight - 1.0) < 1.0e-3, "case %u:  a tile holds %.6g galaxies, not %.6g", i, SyntheticGalaxiesPerTile(md), theRight);
		if (i == 0)
			printf("    R = %.1f megaparsecs with the starting values:  %.3g galaxies to a tile of volume %.4f R³\n", SyntheticRadius(md), SyntheticGalaxiesPerTile(md), md->itsVolumeEstimate);
	}

	//	How long the tables take, which a moving slider in the panel makes again and again
	N1 = Seconds();
	for (i = 0; i < 20; i++)
	{
		t.itsFaintEnd		= -16.0 - 0.1 * i;
		t.itsRadiusChoice	= SyntheticRadiusMatched;
		t.itsNumberFactor	= 1.0;
		SetSyntheticSettings(md, &t);
		CHECK(SyntheticRadius(md) > 0.0, "no R");
	}
	printf("    %.1f thousandths of a second for the tables, the matched R included\n", 1000.0 * (Seconds() - N1) / i);
	SetSyntheticSettings(md, &s);

	//	The budget:  a view of about 100,000 galaxies, drawn with less and less room
	md->itsFieldOfView	= 0.17;
	md->itsDenseBudget	= 10000000;
	PlaceObserver(&theTile, &md->itsUserBodyPlacement);
	theGalaxies = Galaxies(md, 900, 900, &theNumber, &theReport);
	CHECK(theNumber > 60000 && ! theReport.itsBudgetCut && theReport.itsMagnitudeCut == 29.0,
		"without a budget the view has %u galaxies to magnitude %.3f", theNumber, theReport.itsMagnitudeCut);
	qsort(theGalaxies, theNumber, sizeof(SyntheticGalaxy), CompareMagnitudes);
	for (i = 0; i < 5; i++)
	{
		theBudget			= theBudgets[i];
		md->itsDenseBudget	= theBudget;
		theOthers			= Galaxies(md, 900, 900, &theOtherNumber, &theOtherReport);
		CHECK(theOtherNumber <= theBudget, "a budget of %u gives %u galaxies", theBudget, theOtherNumber);
		CHECK(theOtherReport.itsBudgetCut == (0.9 * theBudget < theNumber), "a budget of %u %s", theBudget, theOtherReport.itsBudgetCut ? "cuts" : "doesn't cut");
		if (theOtherReport.itsBudgetCut)
			CHECK(theOtherNumber > 0.86 * theBudget, "a budget of %u leaves only %u galaxies", theBudget, theOtherNumber);
		//	It keeps exactly the brightest:  all as bright as the cut that the report names.
		theCut = theOtherReport.itsMagnitudeCut;
		for (j = 0; j < theNumber && theGalaxies[j].itsMagnitude <= theCut; j++)
			;
		CHECK(j == theOtherNumber, "a budget of %u keeps %u galaxies, but %u are as bright as its cut, %.4f", theBudget, theOtherNumber, j, theCut);
		qsort(theOthers, theOtherNumber, sizeof(SyntheticGalaxy), CompareMagnitudes);
		CHECK(theOtherNumber == 0 || (theOthers[theOtherNumber - 1].itsMagnitude <= theCut && theOthers[0].itsIdentity == theGalaxies[0].itsIdentity),
			"a budget of %u drops the brightest galaxy, or keeps one beyond its cut", theBudget);
		FreeSyntheticGalaxies(&theOthers);
	}

	//	The same galaxies every time, and others in another field
	md->itsDenseBudget = 1000000;
	qsort(theGalaxies, theNumber, sizeof(SyntheticGalaxy), CompareIdentities);
	theOthers = Galaxies(md, 900, 900, &theOtherNumber, &theOtherReport);
	qsort(theOthers, theOtherNumber, sizeof(SyntheticGalaxy), CompareIdentities);
	CHECK(theOtherNumber == theNumber && memcmp(theGalaxies, theOthers, theNumber * sizeof(SyntheticGalaxy)) == 0, "the same view has other galaxies the second time");
	FreeSyntheticGalaxies(&theOthers);
	s.itsFieldNumber = 2;
	SetSyntheticSettings(md, &s);
	theOthers = Galaxies(md, 900, 900, &theOtherNumber, &theOtherReport);
	qsort(theOthers, theOtherNumber, sizeof(SyntheticGalaxy), CompareIdentities);
	i = NumShared(theGalaxies, theNumber, theOthers, theOtherNumber);
	CHECK(theOtherNumber > 0.95 * theNumber && theOtherNumber < 1.05 * theNumber && i == 0, "field 2 has %u galaxies, %u of them those of field 1, which has %u", theOtherNumber, i, theNumber);
	FreeSyntheticGalaxies(&theOthers);

	//	The size factor changes the sizes and nothing else.
	s.itsFieldNumber	= 1;
	s.itsSizeFactor		= 1.0;
	SetSyntheticSettings(md, &s);
	theOthers = Galaxies(md, 900, 900, &theOtherNumber, &theOtherReport);
	qsort(theOthers, theOtherNumber, sizeof(SyntheticGalaxy), CompareIdentities);
	theFailures = 0;
	for (i = 0, j = 0; i < theNumber && j < theOtherNumber; )
	{
		int	theOrder = CompareIdentities(&theGalaxies[i], &theOthers[j]);

		if (theOrder == 0)
		{
			//	from factor 2 to 1
			CHECK_FEW(theFailures, fabsf(theOthers[j].itsAxes[0][0] - 0.5f * theGalaxies[i].itsAxes[0][0]) <= 1.0e-5f * fabsf(theGalaxies[i].itsAxes[0][0]) + 1.0e-9f
				&& theOthers[j].itsX == theGalaxies[i].itsX && theOthers[j].itsLight[1][0] == theGalaxies[i].itsLight[1][0], "half the size factor doesn't halve a galaxy, or does more");
			i++;
			j++;
		}
		else if (theOrder < 0)	//	too small now to reach into the view from beyond its edge
		{
			CHECK_FEW(theFailures, ! InView(&theGalaxies[i], 900, 900), "with half the size factor a galaxy in view is missing");
			i++;
		}
		else
		{
			CHECK_FEW(theFailures, false, "with half the size factor there is a new galaxy");
			j++;
		}
	}
	FreeSyntheticGalaxies(&theOthers);
	printf("    starting values, ranges, where the field applies, budgets, field numbers and the size factor, with a view of %u galaxies\n", theNumber);
	FreeSyntheticGalaxies(&theGalaxies);

	//	The budget again:  in narrow and in wide views the cut leaves room for nine tenths of it on average.
	SetUpSyntheticSettings(&s);
	s.itsFlag = true;
	SetSyntheticSettings(md, &s);
	theBudget = 10000;
	for (i = 0; i < 4; i++)
	{
		static const double	theViews[4] = {0.17, 5.0, 45.0, 90.0};

		md->itsFieldOfView	= theViews[i];
		md->itsDenseBudget	= theBudget;
		theOthers			= Galaxies(md, 900, 700, &theOtherNumber, &theOtherReport);
		N1					= ViewArea(md, 900, 700) * SyntheticCountPerSteradian(md, theOtherReport.itsMagnitudeCut);
		CHECK(theOtherReport.itsBudgetCut && fabs(N1 / (0.9 * theBudget) - 1.0) < 0.002, "a view of %g° with a budget of %u is cut at magnitude %.3f, which shows %.0f galaxies on average",
			theViews[i], theBudget, theOtherReport.itsMagnitudeCut, N1);
		FreeSyntheticGalaxies(&theOthers);
	}

	//	Where chance brings more galaxies than that, the faintest go.  Twice the budget shows which ones those are.
	md->itsFieldOfView	= 10.0;
	theBudget			= 100;
	theFailures			= 0;
	j					= 0;	//	How often does it?
	for (s.itsFieldNumber = 1; s.itsFieldNumber <= 100; s.itsFieldNumber++)
	{
		SetSyntheticSettings(md, &s);
		md->itsDenseBudget	= 2 * theBudget;
		theGalaxies			= Galaxies(md, 300, 300, &theNumber, &theReport);
		md->itsDenseBudget	= theBudget;
		theOthers			= Galaxies(md, 300, 300, &theOtherNumber, &theOtherReport);
		qsort(theGalaxies, theNumber, sizeof(SyntheticGalaxy), CompareMagnitudes);
		qsort(theOthers, theOtherNumber, sizeof(SyntheticGalaxy), CompareMagnitudes);
		CHECK_FEW(theFailures, theOtherNumber <= theBudget && theOtherNumber < theNumber, "field %u with a budget of %u shows %u galaxies of %u", s.itsFieldNumber, theBudget, theOtherNumber, theNumber);
		for (i = 0; i < theOtherNumber && i < theNumber; i++)
			if (theOthers[i].itsIdentity != theGalaxies[i].itsIdentity)
				break;
		CHECK_FEW(theFailures, i == theOtherNumber, "field %u with a budget of %u leaves out its number %u in brightness", s.itsFieldNumber, theBudget, i + 1);
		j += (theOtherNumber == theBudget);
		FreeSyntheticGalaxies(&theGalaxies);
		FreeSyntheticGalaxies(&theOthers);
	}
	CHECK(j > 5 && j < 60, "%u of 100 fields fill the budget", j);
	printf("    the budget in views from 0.17° to 90°, and in 100 fields, to %u of which chance brings more galaxies than it allows\n", j);

	//	The legend
	mdOther = LoadSpace(aFlatPath, 1.0);
	if (mdOther == NULL) { gFailures++; return; }
	SetUpSyntheticSettings(&s);
	s.itsFlag = true;
	SetSyntheticSettings(mdOther, &s);
	TestPanelTexts(md);
	TestLegend(md, mdOther);
	ShutDownModelData(mdOther);
	free(mdOther);

	ShutDownModelData(md);
	free(md);
}


//	------------------------------------------------------------------
//	3.  The galaxies one by one
//	------------------------------------------------------------------

//	What one image tells of its galaxy
typedef struct
{
	uint64_t		itsIdentity;
	unsigned int	itsType;
	double			itsPlace[4],		//	in the central tile
					itsAxes[3][4],		//	its three axes there, unit vectors
					itsAbsoluteMagnitude,
					itsLength,			//	its half-light radius, in units of R
					itsTint[NUM_BANDS],	//	how far its magnitude in each band lies from its type's, per octave from 7690 Å
					itsThickness,
					itsSinh;			//	sinh d of this image;  z + 1 = cosh d
	bool			itsWallFlag;		//	is it so near a wall of the tile that rounding may put it on either side?
	//	for the galaxies spread evenly through space
	double			itsFarthestShown,
					itsNearestHidden;
} OwnGalaxy;

static double Dot(const double a[3], const double b[3])
{
	return a[0]*b[0] + a[1]*b[1] + a[2]*b[2];
}

static void Cross(const double a[3], const double b[3], double c[3])
{
	c[0] = a[1]*b[2] - a[2]*b[1];
	c[1] = a[2]*b[0] - a[0]*b[2];
	c[2] = a[0]*b[1] - a[1]*b[0];
}

static void Times(const double v[4], const Matrix *aMatrix, double aProduct[4])
{
	double			w[4];
	unsigned int	j;

	for (j = 0; j < 4; j++)
		w[j] = v[0]*aMatrix->m[0][j] + v[1]*aMatrix->m[1][j] + v[2]*aMatrix->m[2][j] + v[3]*aMatrix->m[3][j];
	for (j = 0; j < 4; j++)
		aProduct[j] = w[j];
}

static double LightPerFlux(ModelData *md, double aPixelsPerUnit, double aStretch)
{
	//	The picture shows brightness, and white is the surface brightness of itsExposure magnitudes per square
	//	arcsecond, over the Brightness setting.  A galaxy's light per area of the sky, added up over the pixels,
	//	is its light over the area of the sky that a pixel covers there:  1/(c² r³) steradians, where r = 1/cos of
	//	the angle from the view's center.
	return md->itsBrightness * pow(10.0, 0.4 * md->itsSynthetic.itsExposure) * ARCSECOND * ARCSECOND
			* aPixelsPerUnit * aPixelsPerUnit * pow(aStretch, 3.0);
}

static unsigned int	gImageFailures = 0;

static void ReadImage(ModelData *md, const Universe *aUniverse, const Tile *aTile, const SyntheticGalaxy *g,
	unsigned int aWidth, unsigned int aHeight, OwnGalaxy *aGalaxy)
{
	//	From an image in view back to its galaxy, checking on the way what one image alone can show:  that its
	//	three axes are at right angles and equally long, seen in perspective;  its magnitude;  its light in each
	//	band;  and its bulge's share.
	double			c = PixelsPerUnit(md, aWidth, aHeight),
					X = (g->itsX - 0.5 * aWidth) / c,
					Y = (0.5 * aHeight - g->itsY) / c,
					r = sqrt(1.0 + X*X + Y*Y),
					n[3] = {X/r, Y/r, 1.0/r},
					S = g->itsSinhDistance,
					C = sqrt(1.0 + S*S),
					theTangents[3][3],
					theSize,
					theSum = 0.0,
					u1[3],
					u2[3],
					B[3][3],
					theFirst[3],
					theSecond[3],
					theThird[3],
					theSign,
					theLight,
					theOwn,
					theBulge,
					theMagnitude,
					theLeast,
					theCosh;
	Matrix			theWay,
					theNext;
	unsigned int	i,
					j,
					f,
					theBest;

	aGalaxy->itsIdentity			= g->itsIdentity;
	aGalaxy->itsType				= g->itsClass;
	aGalaxy->itsAbsoluteMagnitude	= g->itsAbsoluteMagnitude;
	aGalaxy->itsThickness			= g->itsThickness;
	aGalaxy->itsSinh				= S;

	//	the axes, from the flat picture back to directions on the sky
	for (i = 0; i < 3; i++)
	{
		double	dX =  g->itsAxes[i][0] / c,
				dY = -g->itsAxes[i][1] / c,
				t  = n[0]*dX + n[1]*dY;

		theTangents[i][0] = (dX - n[0]*t) / r;
		theTangents[i][1] = (dY - n[1]*t) / r;
		theTangents[i][2] = (   - n[2]*t) / r;
		theSum += Dot(theTangents[i], theTangents[i]);
	}
	theSize = sqrt(0.5 * theSum);	//	three unit vectors at right angles, seen from any side, have squares that add up to 2
	aGalaxy->itsLength = theSize * S / C;	//	a length L spans the angle L / (R tanh d)
	Cross(n, (const double [3]) {fabs(X) < 0.5 ? 1.0 : 0.0, fabs(X) < 0.5 ? 0.0 : 1.0, 0.0}, u1);
	theLeast = sqrt(Dot(u1, u1));
	for (j = 0; j < 3; j++)
		u1[j] /= theLeast;
	Cross(n, u1, u2);
	for (i = 0; i < 3; i++)
	{
		theFirst[i]		= B[i][0] = Dot(theTangents[i], u1) / theSize;
		theSecond[i]	= B[i][1] = Dot(theTangents[i], u2) / theSize;
	}
	CHECK_FEW(gImageFailures, fabs(Dot(theFirst, theFirst) - 1.0) < 2.0e-4 && fabs(Dot(theSecond, theSecond) - 1.0) < 2.0e-4 && fabs(Dot(theFirst, theSecond)) < 2.0e-4,
		"a galaxy at (%.1f, %.1f) shows axes that aren't at right angles:  %.5f %.5f %.5f", g->itsX, g->itsY, Dot(theFirst, theFirst), Dot(theSecond, theSecond), Dot(theFirst, theSecond));
	Cross(theFirst, theSecond, theThird);	//	along the line of sight, up to the sign

	//	the way back to the central tile:  toward whichever tile's center is nearer, until none is
	for (j = 0; j < 3; j++)
		aGalaxy->itsPlace[j] = S * n[j];
	aGalaxy->itsPlace[3] = C;
	theWay = md->itsUserBodyPlacement;
	Times(aGalaxy->itsPlace, &theWay, aGalaxy->itsPlace);
	for ( ; ; )
	{
		theBest		= aTile->itsNumFaces;
		theLeast	= aGalaxy->itsPlace[3];
		aGalaxy->itsWallFlag = false;
		for (f = 0; f < aTile->itsNumFaces; f++)
		{
			theCosh = 0.0;
			for (j = 0; j < 4; j++)
				theCosh += aGalaxy->itsPlace[j] * aTile->itsInverses[f].m[j][3];
			if (fabs(theCosh - aGalaxy->itsPlace[3]) < 1.0e-4)
				aGalaxy->itsWallFlag = true;
			if (theCosh < theLeast - 1.0e-9)
			{
				theLeast	= theCosh;
				theBest		= f;
			}
		}
		if (theBest == aTile->itsNumFaces)
			break;
		Times(aGalaxy->itsPlace, &aTile->itsInverses[theBest], aGalaxy->itsPlace);
		MatrixProduct(&theWay, &aTile->itsInverses[theBest], &theNext);
		theWay = theNext;
	}

	//	The axes there.  Every galaxy's axes are a turn of (x, y, z), never its mirror image, in its own tile.
	theSign = (MatrixDeterminant(&theWay) > 0.0 ? +1.0 : -1.0);
	for (i = 0; i < 3; i++)
	{
		for (j = 0; j < 3; j++)
			aGalaxy->itsAxes[i][j] = B[i][0] * u1[j] + B[i][1] * u2[j] + theSign * theThird[i] * C * n[j];
		aGalaxy->itsAxes[i][3] = theSign * theThird[i] * S;
		Times(aGalaxy->itsAxes[i], &theWay, aGalaxy->itsAxes[i]);
	}

	//	its magnitude and its light
	theOwn = OwnMagnitude(aUniverse, g->itsClass, 0, g->itsAbsoluteMagnitude, S, C);
	CHECK_FEW(gImageFailures, fabs(g->itsMagnitude - theOwn) < 2.0e-4, "a galaxy of M = %.4f at z = %.4f has magnitude %.5f, not %.5f", g->itsAbsoluteMagnitude, C - 1.0, g->itsMagnitude, theOwn);
	for (i = 0; i < NUM_BANDS; i++)
	{
		theLight	= (double) g->itsLight[0][i] + g->itsLight[1][i];
		theOwn		= OwnMagnitude(aUniverse, g->itsClass, i, g->itsAbsoluteMagnitude, S, C);
		aGalaxy->itsTint[i] = 0.0;
		if (isinf(theOwn))
		{
			CHECK_FEW(gImageFailures, theLight == 0.0, "a galaxy at z = %.4f shows light from below 912 Å in band %u", C - 1.0, i);
			continue;
		}
		theMagnitude = -2.5 * log10(theLight / (gOwnBandWeights[i] * LightPerFlux(md, c, r)));
		if (i == 0)
			CHECK_FEW(gImageFailures, fabs(theMagnitude - theOwn) < 2.0e-4, "a galaxy of magnitude %.5f has the light of one of %.5f", theOwn, theMagnitude);
		else
			aGalaxy->itsTint[i] = (theMagnitude - theOwn) / log2(gOwnBands[0] / gOwnBands[i]);

		//	Its bulge has the colors of an elliptical, and never more than all the light.
		theBulge = gOwnTypes[g->itsClass].itsBulgeShare;
		if (theBulge > 0.0)
			theBulge = fmin(1.0, theBulge * OwnSpectrum(0, 0.0, gOwnBands[i] / C) / OwnSpectrum(g->itsClass, aUniverse->itsYoungShare, gOwnBands[i] / C));
		CHECK_FEW(gImageFailures, fabs(g->itsLight[0][i] / theLight - theBulge) < 2.0e-4, "type %u at z = %.4f:  in band %u the bulge has %.4f of the light, not %.4f",
			g->itsClass, C - 1.0, i, g->itsLight[0][i] / theLight, theBulge);
	}
	if (aGalaxy->itsTint[1] != 0.0 && aGalaxy->itsTint[2] != 0.0)
		CHECK_FEW(gImageFailures, fabs(aGalaxy->itsTint[1] - aGalaxy->itsTint[2]) < 1.0e-3, "a galaxy's colors stray by %.4f and %.4f magnitudes per octave", aGalaxy->itsTint[1], aGalaxy->itsTint[2]);
}

static int CompareOwnGalaxies(const void *p1, const void *p2)
{
	const OwnGalaxy	*g1 = p1,
					*g2 = p2;

	if (g1->itsIdentity != g2->itsIdentity)
		return (g1->itsIdentity < g2->itsIdentity ? -1 : +1);
	return (g1->itsSinh < g2->itsSinh ? -1 : (g1->itsSinh > g2->itsSinh ? +1 : 0));
}

static double Redshift(const OwnGalaxy *anImage)
{
	return sqrt(1.0 + anImage->itsSinh * anImage->itsSinh) - 1.0;
}

static double Difference(const double *a, const double *b, unsigned int aNumber)
{
	double			theMost = 0.0;
	unsigned int	i;

	for (i = 0; i < aNumber; i++)
		theMost = fmax(theMost, fabs(a[i] - b[i]));
	return theMost;
}

static const SyntheticGalaxy *FindImage(const SyntheticGalaxy *someGalaxies, unsigned int aNumber, uint64_t anIdentity, double aSinh, double x, double y)
{
	//	The image of a galaxy at a place, in a list sorted by CompareIdentities(), or NULL
	unsigned int			theLow			= 0,
							theHigh			= aNumber,
							theMiddle;
	double					theMiss,
							theLeastMiss	= 1.0;
	const SyntheticGalaxy	*theImage		= NULL;

	while (theLow < theHigh)
	{
		theMiddle = (theLow + theHigh) / 2;
		if (someGalaxies[theMiddle].itsIdentity < anIdentity)
			theLow	= theMiddle + 1;
		else
			theHigh	= theMiddle;
	}
	for ( ; theLow < aNumber && someGalaxies[theLow].itsIdentity == anIdentity; theLow++)
	{
		//	(A galaxy near a mirror has its mirror image next to it:  take the nearest.)
		theMiss = fmax(fmax(fabs(someGalaxies[theLow].itsX - x) / 0.02, fabs(someGalaxies[theLow].itsY - y) / 0.02),
						fabs(someGalaxies[theLow].itsSinhDistance / aSinh - 1.0) / 1.0e-4);
		if (theMiss < theLeastMiss)
		{
			theLeastMiss	= theMiss;
			theImage		= &someGalaxies[theLow];
		}
	}
	return theImage;
}

#define NUM_SKY_VIEWS	6
#define SKY_SIZE		600		//	pixels along each side
static void SkyPlacement(const Matrix *aPlacement, unsigned int aView, Matrix *aTurnedPlacement)
{
	//	six square views of 90° that cover the sky:  ahead, right, behind, left, up, down
	Matrix	theTurn;

	if (aView < 4)
		Turn(0.5 * PI * aView, 1, &theTurn);
	else
		Turn(aView == 4 ? 0.5 * PI : -0.5 * PI, 0, &theTurn);
	MatrixProduct(&theTurn, aPlacement, aTurnedPlacement);
}

static void PredictImages(ModelData *md, const Universe *aUniverse, OwnGalaxy *someOwn, unsigned int aNumOwn,
	SyntheticGalaxy *someGalaxies, unsigned int aNumber, unsigned int aWidth, unsigned int aHeight, unsigned int *aNumPredicted)
{
	//	Every image that the observer sees, worked out from the galaxies of one tile (someOwn) and the tiles of
	//	the program's own tiling (its honeycomb, which the synthetic field doesn't use), against the list
	//	(sorted by CompareIdentities()).  With the galaxies spread through the tiles, both must hold the same.
	//	With the galaxies spread evenly through space, some don't show:  note how far each does.
	double			c			= PixelsPerUnit(md, aWidth, aHeight),
					theLimit	= 1.0 + aUniverse->itsRedshiftLimit,
					theMagnitudeLimit = md->itsSynthetic.itsMagnitudeLimit,
					q[4],
					v[4],
					X,
					Y,
					x,
					y,
					S,
					r,
					n[3],
					m,
					theSize,
					t,
					dX,
					dY;
	Matrix			theView,
					theTile;
	bool			*theUsedFlags	= Memory(aNumber * sizeof(bool)),
					theDoubtFlag;
	const SyntheticGalaxy	*g;
	unsigned int	theMissing		= 0,
					theAxisFailures	= 0,
					theUnexpected	= 0,
					i,
					j,
					k;

	memset(theUsedFlags, 0, aNumber * sizeof(bool));
	MatrixGeometricInverse(&md->itsUserBodyPlacement, &theView);
	for (j = 0; j < md->itsHoneycomb->itsNumCells; j++)
	{
		MatrixProduct(&md->itsHoneycomb->itsCells[j].itsMatrix, &theView, &theTile);
		for (k = 0; k < aNumOwn; k++)
		{
			const double	*p = someOwn[k].itsPlace;

			q[3] = p[0]*theTile.m[0][3] + p[1]*theTile.m[1][3] + p[2]*theTile.m[2][3] + p[3]*theTile.m[3][3];
			if (q[3] > theLimit * 1.00001)
				continue;
			Times(p, &theTile, q);
			if (q[2] <= 0.0)
				continue;
			X = q[0] / q[2];
			Y = q[1] / q[2];
			x = 0.5 * aWidth  + c * X;
			y = 0.5 * aHeight - c * Y;
			if (x < -0.02 || x > aWidth + 0.02 || y < -0.02 || y > aHeight + 0.02)
				continue;
			S = sqrt(q[0]*q[0] + q[1]*q[1] + q[2]*q[2]);
			m = OwnMagnitude(aUniverse, someOwn[k].itsType, 0, someOwn[k].itsAbsoluteMagnitude, S, q[3]);
			if (m > theMagnitudeLimit + 1.0e-3)
				continue;
			theDoubtFlag = (q[3] > theLimit * 0.99999 || x < 0.02 || x > aWidth - 0.02 || y < 0.02 || y > aHeight - 0.02 || m > theMagnitudeLimit - 1.0e-3);

			g = FindImage(someGalaxies, aNumber, someOwn[k].itsIdentity, S, x, y);
			if (g == NULL)
			{
				if (theDoubtFlag)
					continue;
				if (aUniverse->itsThroughSpace)
					someOwn[k].itsNearestHidden = fmin(someOwn[k].itsNearestHidden, q[3]);
				else
					CHECK_FEW(theMissing, false, "a galaxy that should be at (%.2f, %.2f), z = %.5f, isn't there", x, y, q[3] - 1.0);
				continue;
			}
			theUsedFlags[g - someGalaxies] = true;
			(*aNumPredicted)++;
			if (someOwn[k].itsWallFlag)
			{
				//	Which side of the wall is it on?  If the wall is a mirror, that decides how its axes point, and
				//	its mirror image is so near that the two may have changed places here.
				for (i = 0; i < aNumber; i++)
					if (someGalaxies[i].itsIdentity == someOwn[k].itsIdentity && fabs(someGalaxies[i].itsX - x) < 0.5 && fabs(someGalaxies[i].itsY - y) < 0.5)
						theUsedFlags[i] = true;
				continue;
			}
			someOwn[k].itsFarthestShown = fmax(someOwn[k].itsFarthestShown, q[3]);

			//	its axes, as this view should show them
			r = sqrt(1.0 + X*X + Y*Y);
			for (i = 0; i < 3; i++)
				n[i] = q[i] / S;
			theSize = someOwn[k].itsLength * q[3] / S;
			for (i = 0; i < 3; i++)
			{
				Times(someOwn[k].itsAxes[i], &theTile, v);
				t  = Dot(v, n);
				dX = (v[0] - t*n[0] - X * (v[2] - t*n[2])) * r;
				dY = (v[1] - t*n[1] - Y * (v[2] - t*n[2])) * r;
				t  = fmax(fabs(g->itsAxes[i][0] - theSize * c * dX), fabs(g->itsAxes[i][1] + theSize * c * dY)) / (theSize * c * r * r);
					CHECK_FEW(theAxisFailures, t < 2.0e-3, "axis %u of a galaxy at (%.2f, %.2f), z = %.5f, shows as (%g, %g) pixels, not (%g, %g)", i, x, y, q[3] - 1.0,
					g->itsAxes[i][0], g->itsAxes[i][1], theSize * c * dX, - theSize * c * dY);
			}
			CHECK_FEW(theAxisFailures, g->itsAbsoluteMagnitude == (float) someOwn[k].itsAbsoluteMagnitude && g->itsClass == someOwn[k].itsType
				&& g->itsThickness == (float) someOwn[k].itsThickness, "a galaxy changes its luminosity, type or thickness from tile to tile");
		}
	}
	for (i = 0; i < aNumber; i++)
		if (InView(&someGalaxies[i], aWidth, aHeight) && ! theUsedFlags[i])
			CHECK_FEW(theUnexpected, someGalaxies[i].itsX < 0.02 || someGalaxies[i].itsX > aWidth - 0.02 || someGalaxies[i].itsY < 0.02 || someGalaxies[i].itsY > aHeight - 0.02,
				"a galaxy at (%.2f, %.2f), z = %.5f, belongs to no tile's galaxies", someGalaxies[i].itsX, someGalaxies[i].itsY, sqrt(1.0 + pow(someGalaxies[i].itsSinhDistance, 2.0)) - 1.0);
	free(theUsedFlags);
}

static void TestImages(const char *aPath, double aBuildRadius, double aRadius, double aRedshift)
{
	ModelData			*md = LoadSpace(aPath, aBuildRadius);
	Tile				theTile;
	SyntheticSettings	s;
	Universe			u;
	SyntheticGalaxy		*theGalaxies,
						*theOthers;
	SyntheticReport		theReport;
	OwnGalaxy			*theImages		= NULL,
						*theOwn;
	Matrix				theObserver;
	double				theDistance,
						theWorstPlace	= 0.0,
						theWorstAxes	= 0.0,
						theWorstLength	= 0.0,
						theExpected,
						theVariance,
						t;
	unsigned int		theNumber,
						theOtherNumber,
						theNumImages,
						theRoom			= 0,
						theNumOwn,
						theFirst,
						theOnWalls,
						theTwice,
						theFailures		= 0,
						theNumPredicted,
						theNumListed,
						thePart,
						theObservers,
						f,
						i,
						j,
						k;

	if (md == NULL) { gFailures++; return; }
	printf("  %s\n", SpaceName(aPath));
	if ( ! ReadTile(md, &theTile) )
		return;

	//	The faces:  each half-space holds the points that lie nearer to the tile's center than to the center of
	//	the tile across that face, and the matrix there is an isometry whose inverse belongs to a face too.
	for (f = 0; f < theTile.itsNumFaces; f++)
	{
		const double	*c = theTile.itsMatrices[f].m[3];		//	the neighbor's center
		double			h[4] = {c[0], c[1], c[2], 1.0 - c[3]},	//	cosh d(p, center) - cosh d(p, neighbor's) = p₃ - (p₃c₃ - p·c)
						theScale = theTile.itsHalfspaces[f].v[3] / h[3];
		Matrix			theProduct;

		CHECK_FEW(theFailures, theScale > 0.0 && fabs(theTile.itsHalfspaces[f].v[0] - theScale * h[0]) + fabs(theTile.itsHalfspaces[f].v[1] - theScale * h[1])
			+ fabs(theTile.itsHalfspaces[f].v[2] - theScale * h[2]) < 1.0e-9 * theScale * fabs(h[3]), "face %u isn't halfway to the tile across it", f);
		MatrixProduct(&theTile.itsMatrices[f], &theTile.itsInverses[f], &theProduct);
		t = 0.0;
		for (i = 0; i < 4; i++)
			for (j = 0; j < 4; j++)
				t = fmax(t, fabs(theProduct.m[i][j] - (i == j)));
		CHECK_FEW(theFailures, t < 1.0e-9, "face %u's matrix isn't an isometry", f);
		for (i = 0; i < theTile.itsNumFaces; i++)
			if (Difference(&theTile.itsMatrices[i].m[0][0], &theTile.itsInverses[f].m[0][0], 16) < 1.0e-6)
				break;
		CHECK_FEW(theFailures, i < theTile.itsNumFaces, "face %u leads through no face back", f);
	}
	CHECK(GetDirichletDomainFaces(md->itsDirichletDomain, 1, NULL, NULL) == theTile.itsNumFaces, "GetDirichletDomainFaces() counts only what it has room for");

	theDistance = acosh(1.0 + aRedshift);
	CHECK(theDistance + 2.0 * theTile.itsOutradius <= aBuildRadius, "this test needs a tiling built to %.2f, not %.2f", theDistance + 2.0 * theTile.itsOutradius, aBuildRadius);
	md->itsDenseBudget = 10000000;

	for (thePart = 0; thePart < 3; thePart++)
	{
		//	0:  every image of every tile's galaxies, by the r₁ rule;  1:  the same with the metric's rule and a magnitude
		//	limit that leaves some out;  2:  the galaxies evenly through space
		SetUpSyntheticSettings(&s);
		if (thePart == 1)
			StartSyntheticSettings(&s, SyntheticStartMeasured);
		s.itsFlag			= true;
		s.itsRadiusChoice	= SyntheticRadiusCustom;
		s.itsCustomRadius	= aRadius;
		s.itsRedshiftLimit	= aRedshift;
		s.itsMagnitudeLimit	= 32.0;
		s.itsDensityRule	= (thePart == 2 ? SyntheticThroughSpace : SyntheticThroughTiles);
		s.itsFieldNumber	= 11 + thePart;
		if (thePart == 2)
			s.itsCustomRadius	*= 1.5;
		md->itsDistanceLaw	= (thePart == 1 ? DistanceLawDeSitterMetric : DistanceLawByGeometry);
		md->itsFieldOfView	= 90.0;
		SetSyntheticSettings(md, &s);
		u = UniverseOf(md);

		//	The sky of two observers, in six views each
		theNumImages	= 0;
		theExpected		= 4.0 * PI * OwnCount(&u, s.itsMagnitudeLimit, INFINITY);
		theRoom			= 4096 + (unsigned int)(3.0 * theExpected);
		theImages		= Memory(theRoom * sizeof(OwnGalaxy));
		theFailures		= 0;
		for (theObservers = 0; theObservers < 2; theObservers++)
		{
			theFirst = theNumImages;
			PlaceObserver(&theTile, &theObserver);
			for (k = 0; k < NUM_SKY_VIEWS; k++)
			{
				SkyPlacement(&theObserver, k, &md->itsUserBodyPlacement);
				theGalaxies = Galaxies(md, SKY_SIZE, SKY_SIZE, &theNumber, &theReport);
				for (i = 0; i < theNumber; i++)
					if (InView(&theGalaxies[i], SKY_SIZE, SKY_SIZE) && theNumImages < theRoom)
						ReadImage(md, &u, &theTile, &theGalaxies[i], SKY_SIZE, SKY_SIZE, &theImages[theNumImages++]);
				FreeSyntheticGalaxies(&theGalaxies);
			}

			//	The six views show each image once, and as many as the test's integral says.  (The images of one
			//	galaxy come and go together, so the number strays by the root of the sum of their squares.)
			qsort(&theImages[theFirst], theNumImages - theFirst, sizeof(OwnGalaxy), CompareOwnGalaxies);
			theTwice	= 0;
			theVariance	= 0.0;
			for (i = theFirst; i < theNumImages; i = j)
			{
				for (j = i; j < theNumImages && theImages[j].itsIdentity == theImages[i].itsIdentity; j++)
					if (j > i && fabs(theImages[j].itsSinh - theImages[j-1].itsSinh) < 1.0e-7 * theImages[j].itsSinh)
						theTwice++;
				theVariance += (double)(j - i) * (j - i);
			}
			CHECK(theTwice <= 2 + theNumImages / 20000, "%u of %u images show in two of the six views", theTwice, theNumImages - theFirst);
			t = (theNumImages - theFirst - theExpected) / sqrt(theVariance);
			CHECK(fabs(t) < 4.5, "the sky has %u images, %.1f expected (%.1f sigma)", theNumImages - theFirst, theExpected, t);
			printf("    part %u:  %7u images in the whole sky, %9.1f expected (%+.1f sigma)\n", thePart, theNumImages - theFirst, theExpected, t);
		}

		//	All images of a galaxy agree.
		qsort(theImages, theNumImages, sizeof(OwnGalaxy), CompareOwnGalaxies);
		theOwn		= Memory(theNumImages * sizeof(OwnGalaxy));
		theNumOwn	= 0;
		theOnWalls	= 0;
		for (i = 0; i < theNumImages; i = j)
		{
			k = i;
			for (j = i; j < theNumImages && theImages[j].itsIdentity == theImages[i].itsIdentity; j++)
				if ( ! theImages[j].itsWallFlag && (theImages[k].itsWallFlag || theImages[j].itsSinh < theImages[k].itsSinh) )
					k = j;	//	the one whose place comes out the most precise
			theOwn[theNumOwn] = theImages[k];
			theOwn[theNumOwn].itsFarthestShown	= 1.0;
			theOwn[theNumOwn].itsNearestHidden	= INFINITY;
			if (theImages[k].itsWallFlag)
				theOnWalls++;
			else
			{
				for (j = i; j < theNumImages && theImages[j].itsIdentity == theImages[i].itsIdentity; j++)
				{
					CHECK_FEW(theFailures, theImages[j].itsType == theImages[k].itsType && theImages[j].itsAbsoluteMagnitude == theImages[k].itsAbsoluteMagnitude
						&& theImages[j].itsThickness == theImages[k].itsThickness && fabs(theImages[j].itsTint[1] - theImages[k].itsTint[1]) < 2.0e-3
						&& fabs(theImages[j].itsTint[2] - theImages[k].itsTint[2]) < 2.0e-3, "two images of a galaxy, at z = %.4f and %.4f, differ in type, luminosity, thickness or colors",
						Redshift(&theImages[j]), Redshift(&theImages[k]));
					t = fabs(theImages[j].itsLength / theImages[k].itsLength - 1.0);
					theWorstLength = fmax(theWorstLength, t);
					CHECK_FEW(theFailures, t < 1.0e-4, "two images of a galaxy, at z = %.4f and %.4f, differ in size by a factor of %.6f",
						Redshift(&theImages[j]), Redshift(&theImages[k]), theImages[j].itsLength / theImages[k].itsLength);
					if (theImages[j].itsWallFlag)
						continue;
					t = Difference(theImages[j].itsPlace, theImages[k].itsPlace, 4);
					theWorstPlace = fmax(theWorstPlace, t);
					CHECK_FEW(theFailures, t < 3.0e-5, "two images of a galaxy, at z = %.4f and %.4f, lie at places in the tile that differ by %.2g",
						Redshift(&theImages[j]), Redshift(&theImages[k]), t);
					t = Difference(&theImages[j].itsAxes[0][0], &theImages[k].itsAxes[0][0], 12);
					theWorstAxes = fmax(theWorstAxes, t);
					CHECK_FEW(theFailures, t < 1.0e-2, "two images of a galaxy, at z = %.4f and %.4f, point different ways, by %.2g",
						Redshift(&theImages[j]), Redshift(&theImages[k]), t);
				}
			}
			for (j = i; j < theNumImages && theImages[j].itsIdentity == theImages[i].itsIdentity; j++)
				;
			theNumOwn++;
		}
		CHECK(theOnWalls < 5 + theNumOwn / 50, "%u of %u galaxies lie on the tile's walls", theOnWalls, theNumOwn);
		printf("            %u galaxies in the tile;  their images agree within %.1e (places), %.1e (axes) and %.1e (sizes)\n", theNumOwn, theWorstPlace, theWorstAxes, theWorstLength);

		//	Every image of another observer's views, from the galaxies of the tile
		if (thePart == 1)
		{
			s.itsMagnitudeLimit = -17.0 + 5.0 * log10(aRadius * 1.0e5);	//	near M = -17
			SetSyntheticSettings(md, &s);
			u = UniverseOf(md);
		}
		theNumPredicted	= 0;
		theNumListed	= 0;
		for (theObservers = 0; theObservers < 2; theObservers++)
		{
			PlaceObserver(&theTile, &theObserver);
			for (k = 0; k < (thePart == 2 ? NUM_SKY_VIEWS : 2); k++)
			{
				unsigned int	theWidth	= (thePart != 2 && k == 1 ? 1000 : SKY_SIZE),
								theHeight	= SKY_SIZE;

				md->itsFieldOfView = (thePart != 2 && k == 1 ? 25.0 : 90.0);
				SkyPlacement(&theObserver, k, &md->itsUserBodyPlacement);
				theGalaxies = Galaxies(md, theWidth, theHeight, &theNumber, &theReport);
				qsort(theGalaxies, theNumber, sizeof(SyntheticGalaxy), CompareIdentities);
				if (thePart < 2)
				{
					for (i = 0; i < theNumber; i++)
						if (InView(&theGalaxies[i], theWidth, theHeight))
							theNumListed++;
					PredictImages(md, &u, theOwn, theNumOwn, theGalaxies, theNumber, theWidth, theHeight, &theNumPredicted);
				}
				else
				{
					//	Only the galaxies that the first two observers saw are known here.
					unsigned int	theKept = 0;

					for (i = 0, j = 0; i < theNumber; i++)
					{
						while (j < theNumOwn && theOwn[j].itsIdentity < theGalaxies[i].itsIdentity)
							j++;
						if (j < theNumOwn && theOwn[j].itsIdentity == theGalaxies[i].itsIdentity)
							theGalaxies[theKept++] = theGalaxies[i];
					}
					for (i = 0; i < theKept; i++)
						if (InView(&theGalaxies[i], theWidth, theHeight))
							theNumListed++;
					PredictImages(md, &u, theOwn, theNumOwn, theGalaxies, theKept, theWidth, theHeight, &theNumPredicted);
				}
				FreeSyntheticGalaxies(&theGalaxies);
			}
		}
		CHECK(theNumPredicted > 150 && abs((int) theNumPredicted - (int) theNumListed) <= (int)(4 + theNumListed / 2000), "%u images predicted, %u in view", theNumPredicted, theNumListed);
		if (thePart < 2)
			printf("            %u images of two other observers, each where the tile's galaxies and the tiles put it\n", theNumPredicted);
		else
		{
			//	Each galaxy shows as far as its own random number allows:  its nearest hidden image lies beyond its farthest shown one.
			theFailures	= 0;
			theFirst	= 0;
			for (k = 0; k < theNumOwn; k++)
				if (theOwn[k].itsFarthestShown > 1.0 && isfinite(theOwn[k].itsNearestHidden))
				{
					theFirst++;
					CHECK_FEW(theFailures, theOwn[k].itsNearestHidden > theOwn[k].itsFarthestShown * (1.0 - 1.0e-6),
						"a galaxy shows at z = %.4f but not at z = %.4f", theOwn[k].itsFarthestShown - 1.0, theOwn[k].itsNearestHidden - 1.0);
				}
			CHECK(theFirst > theNumOwn / 4, "only %u of %u galaxies show and hide", theFirst, theNumOwn);
			printf("            %u galaxies show out to a distance of their own and not beyond (%u images)\n", theFirst, theNumPredicted);
		}
		free(theImages);
		free(theOwn);

		//	Across a wall:  from a point of a face, and from the point of the opposite face where the same step ends
		if (thePart != 1)
		{
			Matrix			theStep,
							theBefore,
							theAfter;
			double			a = 0.0,
							b = 2.0 * theTile.itsOutradius,
							theMiddle;
			unsigned int	theWall = 0,
							theUnmatched = 0,
							theCompared = 0;

			PlaceObserver(&theTile, &theObserver);
			MatrixIdentity(&theStep);
			for (i = 0; i < 60; i++)	//	straight ahead to the wall
			{
				theMiddle = 0.5 * (a + b);
				theStep.m[2][2] = theStep.m[3][3] = cosh(theMiddle);
				theStep.m[2][3] = theStep.m[3][2] = sinh(theMiddle);
				MatrixProduct(&theStep, &theObserver, &theBefore);
				for (f = 0; f < theTile.itsNumFaces; f++)
					if (FaceValue(&theTile, f, theBefore.m[3]) > 0.0)
						break;
				if (f < theTile.itsNumFaces)
				{
					b		= theMiddle;
					theWall	= f;
				}
				else
					a = theMiddle;
			}
			MatrixProduct(&theBefore, &theTile.itsInverses[theWall], &theAfter);
			CHECK(fabs(theAfter.m[3][3] - theBefore.m[3][3]) < 1.0e-9, "the test didn't reach a wall");
			md->itsFieldOfView			= 70.0;
			md->itsUserBodyPlacement	= theBefore;
			theGalaxies = Galaxies(md, 800, 500, &theNumber, &theReport);
			md->itsUserBodyPlacement	= theAfter;
			theOthers = Galaxies(md, 800, 500, &theOtherNumber, &theReport);
			qsort(theOthers, theOtherNumber, sizeof(SyntheticGalaxy), CompareIdentities);
			for (i = 0; i < theNumber; i++)
			{
				const SyntheticGalaxy	*g = FindImage(theOthers, theOtherNumber, theGalaxies[i].itsIdentity, theGalaxies[i].itsSinhDistance, theGalaxies[i].itsX, theGalaxies[i].itsY);

				theCompared++;
				if (g == NULL)
					theUnmatched++;
				else
					CHECK_FEW(theFailures, fabsf(g->itsAxes[0][0] - theGalaxies[i].itsAxes[0][0]) + fabsf(g->itsAxes[2][1] - theGalaxies[i].itsAxes[2][1])
						< 1.0e-3f * (fabsf(g->itsAxes[0][0]) + fabsf(g->itsAxes[0][1]) + fabsf(g->itsAxes[1][0]) + fabsf(g->itsAxes[1][1])), "a galaxy turns as the observer crosses a wall");
			}
			CHECK(theUnmatched <= 1 + theNumber / 5000 && abs((int) theNumber - (int) theOtherNumber) <= (int)(1 + theNumber / 5000),
				"crossing a wall changes %u of %u galaxies (then there are %u)", theUnmatched, theNumber, theOtherNumber);
			printf("            the same %u galaxies on both sides of a wall\n", theCompared);
			FreeSyntheticGalaxies(&theGalaxies);
			FreeSyntheticGalaxies(&theOthers);
		}
	}
	free(md);
}


//	------------------------------------------------------------------
//	4.  The galaxies in number
//	------------------------------------------------------------------

typedef struct
{
	const char		*itsTitle;
	unsigned int	itsSpace;			//	0 = Hyperbolic First, 1 = Mirrored Dodecahedron, 2 = Seifert Weber R
	double			itsFieldOfView;		//	in degrees
	unsigned int	itsWidth,
					itsHeight;
	double			itsRadius;			//	0 = matched
	bool			itsThroughSpace,
					itsMetricLaw;
	double			itsMagnitudeLimit,
					itsRedshiftLimit,
					itsFaintEnd,
					itsNumberFactor,
					itsSizeFactor,
					itsYoungShare;
} Survey;

static const Survey	gSurveys[] =
{
	{"the Ultra Deep Field, starting values",	0, 0.0517, 1000, 1000,     0.0, true,  false, 29.0, 6.0, -16.0,  1.0, 3.0, 0.2},
	{"measured values, the metric's rule",		1, 0.1,    1200,  700,     0.0, true,  true,  28.5, 6.0, -16.0,  1.0, 1.0, 0.0},
	{"through the tiles, R = 253",				2, 2.5,     800,  800,   253.0, false, false, 29.0, 6.0, -16.0,  1.0, 1.0, 0.2},
	{"R = 1.2 million, the narrowest view",		0, 0.01,    900,  900,   1.2e6, true,  false, 27.5, 6.0, -16.0,  1.0, 1.0, 0.0},
	{"R = 1.2 million, the whole view",			0, 90.0,   1000,  600,   1.2e6, false, false, 15.0, 6.0, -16.0,  1.0, 1.0, 0.0},
	{"R = 4,000, faint galaxies, z to 1.5",		1, 0.4,     800,  800,  4000.0, true,  false, 26.0, 1.5, -12.0,  0.5, 2.0, 0.5},
	{"R = 40, the whole view, z to 2",			0, 90.0,    800,  800,    40.0, false, false, 29.0, 2.0, -14.0,  1.0, 1.0, 0.2}
};
#define NUM_SURVEYS		(sizeof(gSurveys) / sizeof(gSurveys[0]))

#define NUM_BINS		8
typedef struct
{
	const char		*itsName;
	unsigned int	itsNumBins;
	double			itsEdges[NUM_BINS + 1],
					itsExpected[NUM_BINS],	//	per steradian
					itsCounts[NUM_BINS],
					itsSquares[NUM_BINS];	//	the sum over the galaxies of the squares of their numbers of images
} Histogram;

//	The galaxies' distributions, worked out on a grid of w = ln sinh d
#define NUM_NODES		3000
static void ExpectedNumbers(const Universe *aUniverse, double aMagnitudeLimit, Histogram *aRedshifts, Histogram *aMagnitudes, Histogram *anAbsolutes, Histogram *aTypes)
{
	double			theLimit	= 1.0 + aUniverse->itsRedshiftLimit,
					theEnd		= log(sqrt((theLimit - 1.0) * (theLimit + 1.0))),
					theStart	= theEnd - 22.0,
					theStep		= (theEnd - theStart) / NUM_NODES,
					*theNumbers	= Memory(NUM_NODES * sizeof(double)),
					theTotal	= 0.0,
					theSum,
					theSinh,
					theCosh,
					theVolume,
					theFaintness,
					theCut,
					theLast,
					theNumber;
	unsigned int	i,
					c,
					k;

	aMagnitudes->itsNumBins = anAbsolutes->itsNumBins = aRedshifts->itsNumBins = NUM_BINS;
	aTypes->itsNumBins = NUM_TYPES;
	for (k = 0; k < NUM_BINS; k++)
	{
		static const double	theSteps[NUM_BINS] = {-40.0, -4.0, -3.0, -2.0, -1.4, -0.9, -0.5, -0.2};

		aMagnitudes->itsEdges[k]	= aMagnitudeLimit + theSteps[k];
		anAbsolutes->itsEdges[k]	= aUniverse->itsFaintEnd + 1.25 * theSteps[k];
		aMagnitudes->itsExpected[k]	= anAbsolutes->itsExpected[k] = aRedshifts->itsExpected[k] = aTypes->itsExpected[k] = 0.0;
	}
	aMagnitudes->itsEdges[NUM_BINS]	= aMagnitudeLimit;
	anAbsolutes->itsEdges[NUM_BINS]	= aUniverse->itsFaintEnd;
	for (k = 0; k <= NUM_TYPES; k++)
		aTypes->itsEdges[k] = k - 0.5;

	for (i = 0; i < NUM_NODES; i++)
	{
		//	the volume as CountIntegrand() has it
		theSinh		= exp(theStart + (i + 0.5) * theStep);
		theCosh		= sqrt(1.0 + theSinh * theSinh);
		theVolume	= (aUniverse->itsThroughSpace ? pow(theSinh, 3.0) / pow(theCosh, 4.0) : pow(theSinh, 3.0) / theCosh)
						* pow(aUniverse->itsRadius, 3.0) * aUniverse->itsNumberFactor * theStep;
		theNumbers[i] = 0.0;
		for (c = 0; c < NUM_TYPES; c++)
		{
			theFaintness	= OwnFaintness(aUniverse, c, theSinh, theCosh);
			theCut			= fmin(aUniverse->itsFaintEnd, aMagnitudeLimit - theFaintness);
			theNumber		= theVolume * OwnCumulative(c, theCut);
			if (theNumber <= 0.0)
				continue;
			theNumbers[i]			+= theNumber;
			aTypes->itsExpected[c]	+= theNumber;
			theLast = 0.0;
			for (k = 0; k < NUM_BINS; k++)
			{
				theNumber = theVolume * OwnCumulative(c, fmin(aUniverse->itsFaintEnd, aMagnitudes->itsEdges[k + 1] - theFaintness));
				aMagnitudes->itsExpected[k] += theNumber - theLast;
				theLast = theNumber;
			}
			theLast = 0.0;
			for (k = 0; k < NUM_BINS; k++)
			{
				theNumber = theVolume * OwnCumulative(c, fmin(theCut, anAbsolutes->itsEdges[k + 1]));
				anAbsolutes->itsExpected[k] += theNumber - theLast;
				theLast = theNumber;
			}
		}
		theTotal += theNumbers[i];
	}

	//	redshifts:  bins of equal numbers, as nearly as the grid allows
	theSum	= 0.0;
	k		= 0;
	aRedshifts->itsEdges[0] = 0.0;
	for (i = 0; i < NUM_NODES; i++)
	{
		theSum						+= theNumbers[i];
		aRedshifts->itsExpected[k]	+= theNumbers[i];
		if (k + 1 < NUM_BINS && theSum >= theTotal * (k + 1) / NUM_BINS)
			aRedshifts->itsEdges[++k] = exp(theStart + (i + 1) * theStep);	//	as sinh d, which keeps its digits
	}
	aRedshifts->itsNumBins			= k + 1;
	aRedshifts->itsEdges[k + 1]		= 1.0e9;
	free(theNumbers);
}

//	The largest gap between the share of the sample below each value and the distribution's own, times √n
//	(Kolmogorov and Smirnov).  Above 2.2 comes by chance once in 8,000 times.
static double LargestGap(double *someValues, unsigned int aNumber)	//	values that should be uniform in [0, 1]
{
	double			theGap = 0.0;
	unsigned int	i;

	qsort(someValues, aNumber, sizeof(double), CompareDoubles);
	for (i = 0; i < aNumber; i++)
		theGap = fmax(theGap, fmax((i + 1.0) / aNumber - someValues[i], someValues[i] - (double) i / aNumber));
	return theGap * sqrt(aNumber);
}

static double NormalShare(double t)	//	the share of a normal distribution below t
{
	return 0.5 * erfc(-t / M_SQRT2);
}

//	Shen et al. 2003 (10.1046/j.1365-8711.2003.06740.x):  half-light radii measured in circles, in kiloparsecs.
//	Early types, equation 14:  log R = -0.4 a M + b;  late types, equation 15;  the scatter of ln R, equation 16.
static double MeasuredSize(unsigned int aType, double M)
{
	if (aType == 0)
		return pow(10.0, -0.4 * 0.60 * fmin(M, -19.0) - 4.63);	//	(fainter ellipticals keep the size they have at -19)
	return pow(10.0, -0.4 * 0.21 * M + (0.53 - 0.21) * log10(1.0 + pow(10.0, -0.4 * (M + 20.52))) - 1.31);
}
static double MeasuredScatter(double M)
{
	return 0.25 + (0.48 - 0.25) / (1.0 + pow(10.0, -0.8 * (M + 20.52)));
}
//	What measuring in circles does to galaxies tilted at random:  the typical ratio of the measured radius to the galaxy's
//	own, and the scatter of its logarithm.  (TestDrawing() measures both on the pictures.)
static const double	gCircleFactors[NUM_TYPES]	= {0.9011, 0.7643, 0.7592, 0.7591},
					gCircleScatters[NUM_TYPES]	= {0.092,  0.162,  0.165,  0.164};

static void TestNumbers(const char *const somePaths[3], unsigned int aNumFields)
{
	ModelData		*md[3];
	Tile			theTiles[3];
	Histogram		theHistograms[4];		//	redshift, magnitude, absolute magnitude, type
	unsigned int	theSurvey,
					theField,
					i,
					j,
					k,
					h,
					b,
					theNumber,
					theNumUnique,
					theRoom,
					theNumValues,
					theNumScores			= 0;
	double			theSquaresOfScores		= 0.0,
					theWorstScore			= 0.0,
					theWorstGap				= 0.0,
					*theValues[8],
					t,
					theArea,
					theExpected,
					theCount,
					theSquare,
					theTypeSums[NUM_TYPES][4][2];
	static const char	*theValueNames[8] = {"sizes", "tilts of the short axis", "tilts of a long axis", "directions of the short axis", "thicknesses",
											 "colors", "places across", "places down"};

	for (i = 0; i < 3; i++)
	{
		md[i] = LoadSpace(somePaths[i], 1.0);
		if (md[i] == NULL || ! ReadTile(md[i], &theTiles[i])) { gFailures++; return; }
	}

	for (theSurvey = 0; theSurvey < NUM_SURVEYS; theSurvey++)
	{
		const Survey		*v = &gSurveys[theSurvey];
		ModelData			*m = md[v->itsSpace];
		SyntheticSettings	s;
		Universe			u;
		SyntheticReport		theReport;
		SyntheticGalaxy		*theGalaxies;
		OwnGalaxy			*theOwn;
		double				theSeconds = Seconds();

		SetUpSyntheticSettings(&s);
		s.itsFlag			= true;
		s.itsRadiusChoice	= (v->itsRadius > 0.0 ? SyntheticRadiusCustom : SyntheticRadiusMatched);
		s.itsCustomRadius	= (v->itsRadius > 0.0 ? v->itsRadius : 4000.0);
		s.itsDensityRule	= (v->itsThroughSpace ? SyntheticThroughSpace : SyntheticThroughTiles);
		s.itsMagnitudeLimit	= v->itsMagnitudeLimit;
		s.itsRedshiftLimit	= v->itsRedshiftLimit;
		s.itsFaintEnd		= v->itsFaintEnd;
		s.itsNumberFactor	= v->itsNumberFactor;
		s.itsSizeFactor		= v->itsSizeFactor;
		s.itsYoungShare		= v->itsYoungShare;
		m->itsDistanceLaw	= (v->itsMetricLaw ? DistanceLawDeSitterMetric : DistanceLawByGeometry);
		m->itsFieldOfView	= v->itsFieldOfView;
		m->itsDenseBudget	= 10000000;
		SetSyntheticSettings(m, &s);
		u		= UniverseOf(m);
		theArea	= ViewArea(m, v->itsWidth, v->itsHeight);

		memset(theHistograms, 0, sizeof(theHistograms));
		theHistograms[0].itsName = "redshift";
		theHistograms[1].itsName = "magnitude";
		theHistograms[2].itsName = "absolute magnitude";
		theHistograms[3].itsName = "type";
		ExpectedNumbers(&u, v->itsMagnitudeLimit, &theHistograms[0], &theHistograms[1], &theHistograms[2], &theHistograms[3]);
		theExpected	= theArea * OwnCount(&u, v->itsMagnitudeLimit, INFINITY);
		theRoom		= (unsigned int)(2.0 * aNumFields * theExpected) + 1000;
		for (i = 0; i < 8; i++)
			theValues[i] = Memory(theRoom * sizeof(double));
		theNumValues	= 0;
		theNumUnique	= 0;
		theCount		= 0.0;
		theSquare		= 0.0;
		memset(theTypeSums, 0, sizeof(theTypeSums));

		for (theField = 0; theField < aNumFields; theField++)
		{
			//	another field and another observer each time
			s.itsFieldNumber = 100 * (theSurvey + 1) + theField;
			SetSyntheticSettings(m, &s);
			PlaceObserver(&theTiles[v->itsSpace], &m->itsUserBodyPlacement);
			theGalaxies = Galaxies(m, v->itsWidth, v->itsHeight, &theNumber, &theReport);
			qsort(theGalaxies, theNumber, sizeof(SyntheticGalaxy), CompareIdentities);
			theOwn = Memory((theNumber + 1) * sizeof(OwnGalaxy));
			for (i = 0, k = 0; i < theNumber; i++)
				if (InView(&theGalaxies[i], v->itsWidth, v->itsHeight))
				{
					theGalaxies[k] = theGalaxies[i];
					ReadImage(m, &u, &theTiles[v->itsSpace], &theGalaxies[k], v->itsWidth, v->itsHeight, &theOwn[k]);
					k++;
				}
			theNumber = k;

			for (i = 0; i < theNumber; i = j)
			{
				double	theCounts[4][NUM_BINS];

				//	A galaxy's images, in the bins
				memset(theCounts, 0, sizeof(theCounts));
				for (j = i; j < theNumber && theGalaxies[j].itsIdentity == theGalaxies[i].itsIdentity; j++)
				{
					double	theQuantities[4] = {theOwn[j].itsSinh, theGalaxies[j].itsMagnitude, theOwn[j].itsAbsoluteMagnitude, theOwn[j].itsType};

					for (h = 0; h < 4; h++)
					{
						for (b = 0; b + 1 < theHistograms[h].itsNumBins && theQuantities[h] >= theHistograms[h].itsEdges[b + 1]; b++)
							;
						theCounts[h][b] += 1.0;
					}
				}
				for (h = 0; h < 4; h++)
					for (b = 0; b < theHistograms[h].itsNumBins; b++)
					{
						theHistograms[h].itsCounts[b]	+= theCounts[h][b];
						theHistograms[h].itsSquares[b]	+= theCounts[h][b] * theCounts[h][b];
					}
				theCount	+= j - i;
				theSquare	+= (double)(j - i) * (j - i);

				//	Its own numbers, once for all its images, each turned into a value that should be uniform from 0 to 1
				if (theNumUnique < theRoom)
				{
					const OwnGalaxy			*o = &theOwn[i];
					const SyntheticGalaxy	*g = &theGalaxies[i];
					double	c	= PixelsPerUnit(m, v->itsWidth, v->itsHeight),
							X	= (g->itsX - 0.5 * v->itsWidth) / c,
							Y	= (0.5 * v->itsHeight - g->itsY) / c,
							theTilt[3],
							theScatter = sqrt(pow(MeasuredScatter(o->itsAbsoluteMagnitude), 2.0) - pow(gCircleScatters[o->itsType], 2.0));

					t = log(o->itsLength * u.itsRadius * 1000.0
							/ (v->itsSizeFactor * MeasuredSize(o->itsType, o->itsAbsoluteMagnitude) / gCircleFactors[o->itsType])) / theScatter;
					CHECK_FEW(gImageFailures, fabs(t) < 3.001, "a galaxy's size strays by %.4f sigma", t);
					theValues[0][theNumUnique] = NormalShare(t);
					b = (unsigned int) fmin(3.0, fmax(0.0, (u.itsFaintEnd - o->itsAbsoluteMagnitude) / 1.25));
					theTypeSums[o->itsType][b][0] += 1.0;
					theTypeSums[o->itsType][b][1] += t;

					//	how far an axis points along the line of sight, from its part across it
					for (k = 0; k < 3; k++)
					{
						double	dX =  g->itsAxes[k][0] / c,
								dY = -g->itsAxes[k][1] / c,
								r2 = 1.0 + X*X + Y*Y;

						//	the metric of the flat picture:  ds² = ((1+X²+Y²)(dX²+dY²) - (X dX + Y dY)²) / (1+X²+Y²)²
						t = (r2 * (dX*dX + dY*dY) - (X*dX + Y*dY) * (X*dX + Y*dY)) / (r2 * r2);
						theTilt[k] = sqrt(fmax(0.0, 1.0 - t / pow(o->itsLength * sqrt(1.0 + o->itsSinh * o->itsSinh) / o->itsSinh, 2.0)));
					}
					theValues[1][theNumUnique] = theTilt[2];
					theValues[2][theNumUnique] = theTilt[0];
					//	the short axis' direction around the line of sight, from the direction toward the middle of the picture,
					//	with the flat picture's stretching undone:  1/cos² along that direction and 1/cos across it
					{
						double	r	= hypot(X, Y),
								dX	=  g->itsAxes[2][0],
								dY	= -g->itsAxes[2][1];

						theValues[3][theNumUnique] = atan2((X*dY - Y*dX) / r / sqrt(1.0 + r*r), (X*dX + Y*dY) / r / (1.0 + r*r)) / (2.0 * PI) + 0.5;
					}
					theValues[4][theNumUnique] = (g->itsThickness - 0.4) / 0.6;
					theValues[6][theNumUnique] = g->itsX / v->itsWidth;
					theValues[7][theNumUnique] = g->itsY / v->itsHeight;
					if (o->itsTint[1] != 0.0)
					{
						CHECK_FEW(gImageFailures, fabs(o->itsTint[1]) < 0.901, "a galaxy's colors stray by %.4f", o->itsTint[1]);
						theValues[5][theNumValues++] = NormalShare(o->itsTint[1] / 0.3);
					}
					theNumUnique++;
				}
			}
			free(theOwn);
			FreeSyntheticGalaxies(&theGalaxies);
		}

		//	The numbers
		t = (theCount - aNumFields * theExpected) / sqrt(fmax(theSquare, aNumFields * theExpected));
		CHECK(fabs(t) < 4.5, "%s:  %.0f images, not %.1f (%.1f sigma)", v->itsTitle, theCount, aNumFields * theExpected, t);
		printf("    %-40s  %7.0f images in %u views, %9.1f expected (%+.1f sigma), of %u galaxies;  %.1f s\n",
			v->itsTitle, theCount, aNumFields, aNumFields * theExpected, t, theNumUnique, Seconds() - theSeconds);
		for (h = 0; h < 4; h++)
		{
			double	theOwnSum = 0.0;

			for (b = 0; b < theHistograms[h].itsNumBins; b++)
			{
				double	E = aNumFields * theArea * theHistograms[h].itsExpected[b];

				theOwnSum += E;
				if (E < 25.0)
				{
					CHECK(theHistograms[h].itsCounts[b] < 25.0 + 5.0 * sqrt(E) + 40.0, "%s, bin %u of %s:  %.0f images, not %.1f", v->itsTitle, b, theHistograms[h].itsName, theHistograms[h].itsCounts[b], E);
					continue;
				}
				t = (theHistograms[h].itsCounts[b] - E) / sqrt(fmax(theHistograms[h].itsSquares[b], E));
				theWorstScore = fmax(theWorstScore, fabs(t));
				theSquaresOfScores += t * t;
				theNumScores++;
				CHECK(fabs(t) < 4.5, "%s, bin %u of %s:  %.0f images, not %.1f (%.1f sigma)", v->itsTitle, b, theHistograms[h].itsName, theHistograms[h].itsCounts[b], E, t);
			}
			CHECK(fabs(theOwnSum / (aNumFields * theExpected) - 1.0) < 2.0e-3, "the test's two integrals disagree on %s:  %g and %g", theHistograms[h].itsName, theOwnSum, aNumFields * theExpected);
		}

		//	The distributions
		for (i = 0; i < 8; i++)
		{
			if (i >= 6 && v->itsFieldOfView > 5.0)
				continue;	//	a wide flat picture doesn't show the sky evenly
			t = LargestGap(theValues[i], i == 5 ? theNumValues : theNumUnique);
			theWorstGap = fmax(theWorstGap, t);
			CHECK(t < 2.2, "%s:  the %s don't follow their distribution (%.2f)", v->itsTitle, theValueNames[i], t);
		}
		for (i = 0; i < NUM_TYPES; i++)
			for (b = 0; b < 4; b++)
				if (theTypeSums[i][b][0] > 20.0)
				{
					t = theTypeSums[i][b][1] / sqrt(theTypeSums[i][b][0]);
					theWorstScore = fmax(theWorstScore, fabs(t));
					CHECK(fabs(t) < 4.5, "%s:  the sizes of type %u, luminosity bin %u, are off (%.1f sigma of %.0f galaxies)", v->itsTitle, i, b, t, theTypeSums[i][b][0]);
				}
		for (i = 0; i < 8; i++)
			free(theValues[i]);
	}

	t = (theSquaresOfScores - theNumScores) / sqrt(2.0 * theNumScores);
	CHECK(fabs(t) < 5.0, "the bins' scatter isn't chance's:  the squares of %u scores add up to %.1f", theNumScores, theSquaresOfScores);
	printf("    %u bins by redshift, magnitude, luminosity and type:  worst %.1f sigma, mean square %.2f;  distributions' largest gap %.2f\n",
		theNumScores, theWorstScore, theSquaresOfScores / theNumScores, theWorstGap);
	for (i = 0; i < 3; i++)
		free(md[i]);
}


//	------------------------------------------------------------------
//	5.  The edges of the view
//	------------------------------------------------------------------

static double AngleToView(const double n[3], double a, double b, double aNearest[3])
{
	//	How far the direction n lies from the view's pyramid, |x| ≤ a z, |y| ≤ b z:  0 inside;  else the angle to the
	//	nearest point of its four sides, each an arc of a great circle, or of its four corners.
	double			theLeast = PI,
					t,
					f[3],
					theCorner[3],
					N[3],
					r;
	unsigned int	i,
					j;

	memcpy(aNearest, n, 3 * sizeof(double));
	if (n[2] > 0.0 && fabs(n[0]) <= a * n[2] && fabs(n[1]) <= b * n[2])
		return 0.0;
	for (i = 0; i < 4; i++)
	{
		//	the side x = ±a z or y = ±b z, with the unit normal N
		r		= (i < 2 ? a : b);
		N[0]	= (i < 2 ? (i % 2 ? 1.0 : -1.0) : 0.0) / sqrt(1.0 + r*r);
		N[1]	= (i < 2 ? 0.0 : (i % 2 ? 1.0 : -1.0)) / sqrt(1.0 + r*r);
		N[2]	= r / sqrt(1.0 + r*r);
		t		= Dot(n, N);
		for (j = 0; j < 3; j++)
			f[j] = n[j] - t * N[j];
		if (f[2] > 0.0 && (i < 2 ? fabs(f[1]) <= b * f[2] : fabs(f[0]) <= a * f[2])
		 && asin(fmin(1.0, fabs(t))) < theLeast)
		{
			theLeast = asin(fmin(1.0, fabs(t)));
			for (j = 0; j < 3; j++)
				aNearest[j] = f[j] / sqrt(1.0 - t*t);
		}
		theCorner[0] = (i & 1 ? a : -a) / sqrt(1.0 + a*a + b*b);
		theCorner[1] = (i & 2 ? b : -b) / sqrt(1.0 + a*a + b*b);
		theCorner[2] = 1.0 / sqrt(1.0 + a*a + b*b);
		if (acos(fmin(1.0, Dot(n, theCorner))) < theLeast)
		{
			theLeast = acos(fmin(1.0, Dot(n, theCorner)));
			memcpy(aNearest, theCorner, sizeof(theCorner));
		}
	}
	return theLeast;
}

static double BrightestBeyond(ModelData *md, const Universe *aUniverse, const OwnGalaxy *g, double S, double C,
	const double n[3], const double someAxes[3][4], const double aNearest[3], double anAngle)
{
	//	How bright a galaxy gets, white being 1, in the part of the sky that lies anAngle or more from it in the
	//	direction of aNearest.  Its lines of equal brightness are ellipses of one shape.  Of a round galaxy the
	//	brightness at x half-light radii is F(x), and squeezed to an ellipse whose span toward aNearest is s, with the area
	//	A over π, it is nowhere beyond anAngle more than F(anAngle/s) / A.
	double			u[3],
					w[3],
					t,
					theSize	= g->itsLength * C / S,
					theBest	= 0.0;
	unsigned int	b,
					i,
					thePart;

	for (i = 0; i < 3; i++)
		u[i] = aNearest[i] - Dot(aNearest, n) * n[i];
	t = sqrt(Dot(u, u));
	for (i = 0; i < 3; i++)
		u[i] /= t;
	Cross(n, u, w);
	for (b = 0; b < NUM_BANDS; b++)
	{
		double	m		= OwnMagnitude(aUniverse, g->itsType, b, g->itsAbsoluteMagnitude, S, C),
				theFlux,
				theBulge,
				theSum	= 0.0;

		if (isinf(m))
			continue;
		m			+= g->itsTint[b] * log2(gOwnBands[0] / gOwnBands[b]);
		theFlux		 = gOwnBandWeights[b] * md->itsBrightness * pow(10.0, 0.4 * (md->itsSynthetic.itsExposure - m)) * ARCSECOND * ARCSECOND;
		theBulge	 = gOwnTypes[g->itsType].itsBulgeShare;
		if (theBulge > 0.0)
			theBulge = fmin(1.0, theBulge * OwnSpectrum(0, 0.0, gOwnBands[b] / C) / OwnSpectrum(g->itsType, aUniverse->itsYoungShare, gOwnBands[b] / C));
		for (thePart = 0; thePart < 2; thePart++)	//	the spheroid, the disk
		{
			static const double	theRadii[2][NUM_TYPES] = {{1.0, 0.25, 0.20, 0.20}, {0.0, 1.28042, 1.07132, 1.0}};
			double	theThickness	= (thePart == 1 ? 0.2 : (g->itsType == 0 ? g->itsThickness : 0.6)),
					theRadius		= theSize * theRadii[thePart][g->itsType],
					uu = 0.0,
					uw = 0.0,
					ww = 0.0,
					x,
					F;

			if (theRadius == 0.0)
				continue;
			for (i = 0; i < 3; i++)
			{
				double	p = theRadius * Dot(someAxes[i], u) * (i == 2 ? theThickness : 1.0),
						q = theRadius * Dot(someAxes[i], w) * (i == 2 ? theThickness : 1.0);

				uu += p*p;
				uw += p*q;
				ww += q*q;
			}
			x = anAngle / sqrt(uu);
			if (thePart == 0)
				F = 0.8682 * exp(-7.66925 * (pow(0.93179 * x, 0.25) - 1.0)) / 22.665;	//	(half its light, as it is drawn, lies within 1;  see part 6)
			else
				F = pow(1.67835, 2.0) / (2.0 * PI) * exp(-1.67835 * x);
			theSum += theFlux * (thePart == 0 ? theBulge : 1.0 - theBulge) * F / sqrt(uu*ww - uw*uw);
		}
		theBest = fmax(theBest, theSum);
	}
	return theBest;
}

static void TestEdges(const char *aPath)
{
	ModelData			*md = LoadSpace(aPath, 4.5);
	Tile				theTile;
	SyntheticSettings	s;
	Universe			u;
	SyntheticGalaxy		*theGalaxies,
						*theOthers;
	SyntheticReport		theReport;
	unsigned int		theNumber,
						theOtherNumber,
						i,
						j,
						k,
						x,
						y,
						b;
	Matrix				theObserver;
	static const struct
	{
		double			itsFieldOfView;
		unsigned int	itsWidth,
						itsHeight,
						itsMargin;
		double			itsTolerance;	//	of the brightness, white = 1
	} theCuts[] =
	{
		{ 0.0517,	500,	400,	150,	0.002},
		{ 2.0,		400,	500,	200,	0.002},
		{40.0,		400,	400,	150,	0.10}
	};

	if (md == NULL || ! ReadTile(md, &theTile)) { gFailures++; return; }
	md->itsDenseBudget = 10000000;

	//	A view, and the middle of a view with more around it at the same scale:  the same light, though the galaxies
	//	beyond the edge are found and drawn in another way.  (In the wide view, where the flat picture's scale changes
	//	across a galaxy, that way is only nearly the same.)
	for (k = 0; k < sizeof(theCuts) / sizeof(theCuts[0]); k++)
	{
		unsigned int	W	= theCuts[k].itsWidth,
						H	= theCuts[k].itsHeight,
						P	= theCuts[k].itsMargin,
						W2	= W + 2*P,
						H2	= H + 2*P,
						theBeyond	= 0;
		float			*theLight	= Memory(3 * (size_t) W * H * sizeof(float)),
						*theOther	= Memory(3 * (size_t) W2 * H2 * sizeof(float));
		double			theWorst	= 0.0,
						theSum		= 0.0,
						theOtherSum	= 0.0,
						theGap		= 0.0;

		SetUpSyntheticSettings(&s);
		s.itsFlag		= true;
		s.itsSkyFlag	= false;
		if (k > 0)
		{
			s.itsRadiusChoice	= SyntheticRadiusCustom;
			s.itsCustomRadius	= (k == 1 ? 1000.0 : 10.0);
			s.itsNumberFactor	= (k == 1 ? 1.0 : 12.0);
			s.itsSizeFactor		= 10.0;
			s.itsRedshiftLimit	= (k == 1 ? 6.0 : 2.0);
			s.itsMagnitudeLimit	= (k == 1 ? 24.0 : 29.0);
			s.itsDensityRule	= SyntheticThroughTiles;
			s.itsExposure		= 23.5;
		}
		SetSyntheticSettings(md, &s);
		PlaceObserver(&theTile, &md->itsUserBodyPlacement);
		md->itsFieldOfView = theCuts[k].itsFieldOfView;
		theGalaxies = Galaxies(md, W, H, &theNumber, &theReport);
		for (i = 0; i < theNumber; i++)
			if ( ! InView(&theGalaxies[i], W, H))
				theBeyond++;
		DrawSyntheticGalaxies(md, W, H, theGalaxies, theNumber, false, NULL, 0, theLight);
		md->itsFieldOfView = 360.0 / PI * atan(tan(0.5 * md->itsFieldOfView * PI / 180.0) * (W2 > H2 ? W2 : H2) / (W > H ? W : H));
		theOthers = Galaxies(md, W2, H2, &theOtherNumber, &theReport);
		DrawSyntheticGalaxies(md, W2, H2, theOthers, theOtherNumber, false, NULL, 0, theOther);
		for (y = 0; y < H; y++)
			for (x = 0; x < W; x++)
				for (b = 0; b < 3; b++)
				{
					double	t1 = theLight[3 * ((size_t) y * W + x) + b],
							t2 = theOther[3 * ((size_t)(y + P) * W2 + (x + P)) + b];

					theWorst	 = fmax(theWorst, fabs(t1 - t2) / (1.0 + fmin(t1, t2)));
					theGap		+= fabs(t1 - t2);
					theSum		+= t1;
					theOtherSum	+= t2;
				}
		CHECK(theBeyond > 3 && theSum > 0.0, "only %u galaxies lie beyond the view's edge, with light %g", theBeyond, theSum);
		CHECK(theWorst < theCuts[k].itsTolerance, "at %.4g° a pixel differs by %.4f of white from the same pixel of a larger view", theCuts[k].itsFieldOfView, theWorst);
		CHECK(theGap < 0.1 * theCuts[k].itsTolerance * theSum, "at %.4g° the pixels differ from a larger view's by %.5f of all the light", theCuts[k].itsFieldOfView, theGap / theSum);
		printf("    a view of %.4g° and the middle of a larger one:  %u galaxies in or near it, %u of them beyond its edge;  pixels within %.5f of white, light within %.1e\n",
			theCuts[k].itsFieldOfView, theNumber, theBeyond, theWorst, fabs(theSum / theOtherSum - 1.0));
		FreeSyntheticGalaxies(&theGalaxies);
		FreeSyntheticGalaxies(&theOthers);
		free(theLight);
		free(theOther);
	}

	//	The whole view of 90°, among galaxies a hundred times nearer, for their size, than in any survey:  every galaxy whose
	//	light reaches into the view is there, and none that lies beyond its edge shows larger than it would at the edge.
	{
		OwnGalaxy		*theOwn;
		Matrix			theView,
						theWay;
		unsigned int	W				= 700,
						H				= 500,
						theNumOwn		= 0,
						theBeyond		= 0,
						theReaching		= 0,
						theFailures		= 0;
		double			theLargest		= 0.0,
						theFaintest		= 0.0;

		SetUpSyntheticSettings(&s);
		s.itsFlag			= true;
		s.itsRadiusChoice	= SyntheticRadiusCustom;
		s.itsCustomRadius	= 10.0;
		s.itsNumberFactor	= 20.0;
		s.itsSizeFactor		= 10.0;
		s.itsRedshiftLimit	= 2.0;
		s.itsDensityRule	= SyntheticThroughTiles;
		s.itsFieldNumber	= 5;
		s.itsExposure		= 27.0;
		SetSyntheticSettings(md, &s);
		u = UniverseOf(md);
		md->itsFieldOfView = 90.0;
		PlaceObserver(&theTile, &theObserver);

		//	the galaxies of the tile, from the six views of the whole sky, one image each
		theOwn = Memory(400000 * sizeof(OwnGalaxy));
		for (k = 0; k < NUM_SKY_VIEWS; k++)
		{
			SkyPlacement(&theObserver, k, &md->itsUserBodyPlacement);
			theGalaxies = Galaxies(md, SKY_SIZE, SKY_SIZE, &theNumber, &theReport);
			for (i = 0; i < theNumber; i++)
				if (InView(&theGalaxies[i], SKY_SIZE, SKY_SIZE) && theNumOwn < 400000)
					ReadImage(md, &u, &theTile, &theGalaxies[i], SKY_SIZE, SKY_SIZE, &theOwn[theNumOwn++]);
			FreeSyntheticGalaxies(&theGalaxies);
		}
		qsort(theOwn, theNumOwn, sizeof(OwnGalaxy), CompareOwnGalaxies);
		for (i = 0, j = 0; i < theNumOwn; i++)
			if (j == 0 || theOwn[i].itsIdentity != theOwn[j - 1].itsIdentity)
				theOwn[j++] = theOwn[i];
		theNumOwn = j;

		PlaceObserver(&theTile, &md->itsUserBodyPlacement);
		theGalaxies = Galaxies(md, W, H, &theNumber, &theReport);
		qsort(theGalaxies, theNumber, sizeof(SyntheticGalaxy), CompareIdentities);
		MatrixGeometricInverse(&md->itsUserBodyPlacement, &theView);
		for (j = 0; j < md->itsHoneycomb->itsNumCells; j++)
		{
			MatrixProduct(&md->itsHoneycomb->itsCells[j].itsMatrix, &theView, &theWay);
			for (i = 0; i < theNumOwn; i++)
			{
				double		q[4],
							n[3],
							theNearest[3],
							theAxes[3][4],
							S,
							theAngle,
							theSize,
							theBrightest,
							c = PixelsPerUnit(md, W, H),
							theEdge,
							theSum;

				Times(theOwn[i].itsPlace, &theWay, q);
				if (q[3] > 2.9999)
					continue;
				S			= sqrt(q[0]*q[0] + q[1]*q[1] + q[2]*q[2]);
				for (k = 0; k < 3; k++)
					n[k] = q[k] / S;
				theSize		= theOwn[i].itsLength * q[3] / S;
				theAngle	= AngleToView(n, 0.5 * W / c, 0.5 * H / c, theNearest);
				if (theAngle == 0.0 || theAngle > 0.35 || theSize > 0.49 || theSize * c < 2.0)
					continue;	//	(farther out, the sky's curvature counts;  and a galaxy of a pixel or less is mostly blur)
				for (k = 0; k < 3; k++)
					Times(theOwn[i].itsAxes[k], &theWay, theAxes[k]);
				theBrightest = BrightestBeyond(md, &u, &theOwn[i], S, q[3], n, theAxes, theNearest, theAngle);

				//	Its image, by its identity and its distance (its place is that of the nearest direction in the view)
				for (k = 0; k < theNumber; k++)
					if (theGalaxies[k].itsIdentity == theOwn[i].itsIdentity && fabs(theGalaxies[k].itsSinhDistance / S - 1.0) < 1.0e-5)
						break;
				if (k == theNumber)
				{
					theFaintest = fmax(theFaintest, theBrightest);
					CHECK_FEW(theFailures, theBrightest < 0.5/255.0, "a galaxy %.3f of its half-light radius beyond the edge isn't there, though it shines up to %.2f steps of 255 into the view",
						theAngle / theSize, 255.0 * theBrightest);
					continue;
				}
				theBeyond++;
				if (theBrightest > 0.5/255.0)
					theReaching++;
				theSum = 0.0;
				for (b = 0; b < 3; b++)
					theSum += theGalaxies[k].itsAxes[b][0] * theGalaxies[k].itsAxes[b][0] + theGalaxies[k].itsAxes[b][1] * theGalaxies[k].itsAxes[b][1];
				theEdge = 1.0 + (0.25 * W * W + 0.25 * H * H) / (c * c);	//	1/cos² of the angle to the corners
				theSum	= sqrt(theSum / (theSize * theSize * c * c * (theEdge * theEdge + theEdge)));
				theLargest = fmax(theLargest, theSum);
				CHECK_FEW(theFailures, theSum < 1.001 && theSum > 0.5, "a galaxy %.3f radians beyond the edge shows %.3f as large as at the corner", theAngle, theSum);
			}
		}
		CHECK(theBeyond > 50 && theReaching > 20, "only %u galaxies beyond the edge, %u of them bright enough to show", theBeyond, theReaching);
		printf("    a view of 90° has all galaxies that shine into it from beyond its edge (%u listed, %u of them bright enough to show;  the others miss by %.2f steps of 255 at most),\n"
			   "        and none is larger than at its corners (%.3f at most)\n",
			theBeyond, theReaching, 255.0 * theFaintest, theLargest);
		free(theOwn);
		FreeSyntheticGalaxies(&theGalaxies);
	}
	free(md);
}


//	------------------------------------------------------------------
//	6.  The drawing
//	------------------------------------------------------------------

//	Galaxies made by hand, drawn on a dark sky.

static void MakeOne(SyntheticGalaxy *g, unsigned int aType, double aSize, const Matrix *aRotation, double aThickness, double aLight, double x, double y, uint64_t anIdentity)
{
	//	aSize is the half-light radius in pixels, aLight the sum over the pixels of red;  green has 0.7 and blue 0.4 of it.
	static const double	theColor[NUM_BANDS] = {1.0, 0.7, 0.4};
	unsigned int		i,
						j;

	memset(g, 0, sizeof(*g));
	g->itsIdentity	= anIdentity;
	g->itsClass		= (SyntheticClass) aType;
	g->itsX			= x;
	g->itsY			= y;
	g->itsThickness	= aThickness;
	g->itsMagnitude	= 20.0;
	for (i = 0; i < 3; i++)
		for (j = 0; j < 2; j++)
			g->itsAxes[i][j] = aSize * aRotation->m[i][j];
	for (i = 0; i < NUM_BANDS; i++)
	{
		g->itsLight[0][i] = gOwnTypes[aType].itsBulgeShare * aLight * theColor[i];
		g->itsLight[1][i] = (1.0 - gOwnTypes[aType].itsBulgeShare) * aLight * theColor[i];
	}
}

static float *DrawLight(ModelData *md, unsigned int aWidth, unsigned int aHeight, const SyntheticGalaxy *someGalaxies, unsigned int aNumber)
{
	float	*theLight = Memory(3 * (size_t) aWidth * aHeight * sizeof(float));

	DrawSyntheticGalaxies(md, aWidth, aHeight, someGalaxies, aNumber, false, NULL, 0, theLight);
	return theLight;
}

static double HalfLightInCircles(const float *aLight, unsigned int aSide, double x, double y, double aTotal)
{
	//	The radius of the circle around (x, y) that holds half of the total light (red), as Shen et al. measured it.
	//	The light within each radius, on a grid of radii an eighth of a pixel apart, each pixel spread over the
	//	pixel's own width in radius.
	unsigned int	theNumBins	= 8 * aSide,
					i,
					j,
					k;
	double			*theBins	= Memory(theNumBins * sizeof(double)),
					r,
					theSum		= 0.0,
					theAnswer	= 0.0;

	for (k = 0; k < theNumBins; k++)
		theBins[k] = 0.0;
	for (i = 0; i < aSide; i++)
		for (j = 0; j < aSide; j++)
		{
			r = hypot(j + 0.5 - x, i + 0.5 - y);
			for (k = 0; k < 8; k++)
				theBins[(unsigned int) fmin(theNumBins - 1, fmax(0.0, 8.0 * (r - 0.4375 + 0.125 * k)))] += 0.125 * aLight[3 * ((size_t) i * aSide + j)];
		}
	for (k = 0; k < theNumBins; k++)
	{
		if (theSum + theBins[k] >= 0.5 * aTotal)
		{
			theAnswer = 0.125 * (k + (0.5 * aTotal - theSum) / theBins[k]);
			break;
		}
		theSum += theBins[k];
	}
	free(theBins);
	return theAnswer;
}

static double OwnTone(double aStretch, unsigned int aBand, double x)
{
	//	Straight up to the band's knee, then toward 1, with no corner at the knee.  Then the Deep Field window's stretch.
	double	k = gOwnKnees[aBand],
			a = pow(1000.0, aStretch) - 1.0,
			v = (x > k ? 1.0 - (1.0 - k) * exp((k - x) / (1.0 - k)) : x);

	return (aStretch > 0.0 ? log(1.0 + a * v) / log(1.0 + a) : v);
}

static void PrimariesToXYZ(const double somePrimaries[4][2], double m[3][3])
{
	//	The matrix whose columns are the X, Y, Z of a screen's red, green and blue, from their chromaticities
	//	(x, y) and those of white, so that equal parts of the three make white with Y = 1.
	double			p[3][3],
					w[3],
					theDeterminant,
					s;
	unsigned int	i,
					j;

	for (j = 0; j < 3; j++)
	{
		p[0][j] = somePrimaries[j][0] / somePrimaries[j][1];
		p[1][j] = 1.0;
		p[2][j] = (1.0 - somePrimaries[j][0] - somePrimaries[j][1]) / somePrimaries[j][1];
	}
	w[0] = somePrimaries[3][0] / somePrimaries[3][1];
	w[1] = 1.0;
	w[2] = (1.0 - somePrimaries[3][0] - somePrimaries[3][1]) / somePrimaries[3][1];
	#define DETERMINANT(a, b, c)	((a)[0]*((b)[1]*(c)[2] - (b)[2]*(c)[1]) - (a)[1]*((b)[0]*(c)[2] - (b)[2]*(c)[0]) + (a)[2]*((b)[0]*(c)[1] - (b)[1]*(c)[0]))
	{
		double	c[3][3];	//	the columns

		for (j = 0; j < 3; j++)
			for (i = 0; i < 3; i++)
				c[j][i] = p[i][j];
		theDeterminant = DETERMINANT(c[0], c[1], c[2]);
		for (j = 0; j < 3; j++)
		{
			//	Cramer's rule
			s = (j == 0 ? DETERMINANT(w, c[1], c[2]) : (j == 1 ? DETERMINANT(c[0], w, c[2]) : DETERMINANT(c[0], c[1], w))) / theDeterminant;
			for (i = 0; i < 3; i++)
				m[i][j] = s * p[i][j];
		}
	}
}

static void SolveThree(double m[3][3], const double b[3], double x[3])
{
	double			c[3][3],
					theDeterminant;
	unsigned int	i,
					j;

	for (j = 0; j < 3; j++)
		for (i = 0; i < 3; i++)
			c[j][i] = m[i][j];
	theDeterminant	= DETERMINANT(c[0], c[1], c[2]);
	x[0]			= DETERMINANT(b, c[1], c[2]) / theDeterminant;
	x[1]			= DETERMINANT(c[0], b, c[2]) / theDeterminant;
	x[2]			= DETERMINANT(c[0], c[1], b) / theDeterminant;
}

static double Decode(double v)	//	sRGB's transfer function (IEC 61966-2-1), Display P3's too
{
	return (v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4));
}
static double Encode(double v)
{
	return (v <= 0.0031308 ? 12.92 * v : 1.055 * pow(v, 1.0/2.4) - 0.055);
}

static void PictureStatistics(const uint8_t *somePixels, unsigned int aWidth, unsigned int aHeight, double someMeans[3], double someScatters[3])
{
	size_t			theNumber = (size_t) aWidth * aHeight,
					i;
	unsigned int	b;

	for (b = 0; b < 3; b++)
	{
		double	theSum = 0.0, theSquare = 0.0;

		for (i = 0; i < theNumber; i++)
		{
			theSum		+= somePixels[4*i + b];
			theSquare	+= (double) somePixels[4*i + b] * somePixels[4*i + b];
		}
		someMeans[b]	= theSum / theNumber;
		someScatters[b]	= sqrt(theSquare / theNumber - someMeans[b] * someMeans[b]);
	}
}

static void TestDrawing(const char *aPath, unsigned int aNumToMeasure)
{
	ModelData			*md = LoadSpace(aPath, 1.0);
	Tile				theTile;
	SyntheticSettings	s;
	SyntheticGalaxy		g,
						*theGalaxies;
	SyntheticReport		theReport;
	Matrix				theRotation,
						theTilt,
						theTurn;
	float				*theLight,
						*theOther;
	unsigned int		theType,
						i,
						j,
						k,
						b,
						n,
						theNumber,
						theFailures		= 0;
	double				t,
						r,
						x,
						y,
						theWorst;

	if (md == NULL || ! ReadTile(md, &theTile)) { gFailures++; return; }
	SetUpSyntheticSettings(&s);
	s.itsFlag		= true;
	s.itsSkyFlag	= false;
	s.itsBlurFlag	= false;	//	the least blur, 0.6 pixel
	SetSyntheticSettings(md, &s);
	md->itsFieldOfView = 0.0517;

	//	The light that a galaxy is given is the light that it shows, whatever its size, its tilt and its details.
	{
		static const double	theSizes[8] = {0.001, 0.1, 0.5, 1.7, 4.5, 9.0, 16.0, 30.0};
		double				theWorsts[2] = {0.0, 0.0};

		for (theType = 0; theType < NUM_TYPES; theType++)
			for (i = 0; i < 8; i++)
				for (j = 0; j < 4; j++)
				{
					RandomTurn(&theRotation);
					n = 60 + (unsigned int)(44.0 * theSizes[i]);
					t = 1.0e6 * (1.0 + theSizes[i] * theSizes[i]);
					MakeOne(&g, theType, theSizes[i], &theRotation, Between(0.4, 1.0), t, 0.5 * n + Random(), 0.5 * n + Random(), 1 + (uint64_t)(1.0e15 * Random()));
					theLight = DrawLight(md, n, n, &g, 1);
					for (b = 0; b < NUM_BANDS; b++)
					{
						double	theSum = 0.0;

						for (k = 0; k < n * n; k++)
							theSum += theLight[3*k + b];
						theSum /= (double) g.itsLight[0][b] + g.itsLight[1][b];
						theWorsts[theSizes[i] < 1.0] = fmax(theWorsts[theSizes[i] < 1.0], fabs(theSum - 1.0));
						CHECK_FEW(theFailures, fabs(theSum - 1.0) < 0.004, "type %u, %.3g pixels large:  band %u shows %.5f of the light", theType, theSizes[i], b, theSum);
					}
					free(theLight);
				}
		printf("    the light of 128 galaxies of all types, 0.001 to 30 pixels large:  within %.1e of what they were given (%.1e under a pixel)\n", theWorsts[0], theWorsts[1]);
	}

	//	The profiles, face on, in rings:  de Vaucouleurs' law, and an exponential disk whose arms average out.
	{
		const double	theSize		= 40.0;
		double			theWorsts[2] = {0.0, 0.0},
						theHalves[NUM_TYPES];

		n = 1000;
		MatrixIdentity(&theRotation);
		for (theType = 0; theType < 2; theType++)
		{
			//	each law's brightness at the radius r, in half-light radii of its own, for a total light of 1
			double			theRings[400]	= {0.0},
							theCounts[400]	= {0.0},
							theLaw,
							theLawTotal		= 0.0,
							theOwnRadius	= (theType == 0 ? theSize / 0.93179 : 1.28042 * theSize);
			const double	theB			= (theType == 0 ? 7.669249442500805 : 1.6783469900166605);

			for (i = 0; i < 80000; i++)
			{
				r = (i + 0.5) * 1.0e-4 * (theType == 0 ? 1.0 : 2.0);
				theLawTotal += 2.0 * PI * r * (theType == 0 ? exp(-theB * (pow(r, 0.25) - 1.0)) : exp(-theB * r)) * 1.0e-4 * (theType == 0 ? 1.0 : 2.0);
			}
			MakeOne(&g, theType, theSize, &theRotation, 1.0, 1.0e9, 500.3, 499.8, 5);
			if (theType == 1)
				for (b = 0; b < NUM_BANDS; b++)
				{
					g.itsLight[1][b] += g.itsLight[0][b];	//	a disk alone
					g.itsLight[0][b]  = 0.0;
				}
			theLight = DrawLight(md, n, n, &g, 1);
			for (i = 0; i < n; i++)
				for (j = 0; j < n; j++)
				{
					r = hypot(j + 0.5 - g.itsX, i + 0.5 - g.itsY);
					if (r < 399.0)
					{
						theRings[(unsigned int) r]	+= theLight[3 * ((size_t) i * n + j)];
						theCounts[(unsigned int) r]	+= 1.0;
					}
				}
			free(theLight);
			for (k = 8; k < 200; k++)
			{
				r		= (k + 0.5) / theOwnRadius;
				theLaw	= (theType == 0 ? exp(-theB * (pow(r, 0.25) - 1.0)) : exp(-theB * r)) / theLawTotal / (theOwnRadius * theOwnRadius) * 1.0e9;
				t		= theRings[k] / theCounts[k] / theLaw / (theType == 0 ? 1.0 / 1.02475 : 1.0);
				if (theType == 1 && r > 4.0)
					break;
				theWorsts[theType] = fmax(theWorsts[theType], fabs(t - 1.0));
				CHECK_FEW(theFailures, fabs(t - 1.0) < 0.08, "%s at %.2f half-light radii:  %.3f of the law's brightness", theType == 0 ? "a spheroid" : "a disk", r, t);
			}
		}
		for (theType = 0; theType < NUM_TYPES; theType++)
		{
			MakeOne(&g, theType, theSize, &theRotation, 1.0, 1.0e9, 500.3, 499.8, 6);
			theLight = DrawLight(md, n, n, &g, 1);
			theHalves[theType] = HalfLightInCircles(theLight, n, g.itsX, g.itsY, 1.0e9) / theSize;
			//	(the clumps of an irregular galaxy move its light about)
			CHECK(fabs(theHalves[theType] - 1.0) < (theType == 3 ? 0.12 : (theType == 2 ? 0.05 : 0.01)), "type %u, face on:  half its light lies within %.4f of its half-light radius", theType, theHalves[theType]);
			free(theLight);
		}
		printf("    de Vaucouleurs' law within %.3f, the exponential disk within %.3f of the brightness;  half the light within %.4f, %.4f, %.4f, %.4f of the half-light radius\n",
			theWorsts[0], theWorsts[1], theHalves[0], theHalves[1], theHalves[2], theHalves[3]);
	}

	//	The blur, and the shapes of tilted disks, by their second moments
	{
		double	theMoments[3],
				theSum,
				theBlur,
				theRight[3],
				theWorsts[2] = {0.0, 0.0};

		for (k = 0; k < 24; k++)
		{
			bool	theBlurFlag = (k % 2 == 0);

			n				= 400;
			s.itsBlurFlag	= theBlurFlag;
			SetSyntheticSettings(md, &s);
			md->itsFieldOfView = (k % 4 == 0 ? 0.0517 * 0.4 : 0.01 / 2.5);	//	0.19" and 0.036" a pixel
			theBlur	= (theBlurFlag ? fmax(0.6, PixelsPerUnit(md, n, n) * OWN_FIELD_BLUR * ARCSECOND / (2.0 * sqrt(2.0 * log(2.0)))) : 0.6);
			RandomTurn(&theRotation);
			//	a point, or a disk too small for arms;  or with the wide blur one so small that the program draws terms of its profile together
			t		= (k < 4 ? 1.0e-4 : (k % 4 == 2 ? Between(0.3, 1.5) : Between(1.0, 7.5)));
			MakeOne(&g, 1, t, &theRotation, 1.0, 1.0e8, 0.5 * n + Random(), 0.5 * n + Random(), 9 + k);
			for (b = 0; b < NUM_BANDS; b++)
			{
				g.itsLight[1][b] += g.itsLight[0][b];
				g.itsLight[0][b]  = 0.0;
			}
			theLight	= DrawLight(md, n, n, &g, 1);
			theSum		= 0.0;
			theMoments[0] = theMoments[1] = theMoments[2] = 0.0;
			for (i = 0; i < n; i++)
				for (j = 0; j < n; j++)
				{
					x	= j + 0.5 - g.itsX;
					y	= i + 0.5 - g.itsY;
					r	= theLight[3 * ((size_t) i * n + j)];
					theSum			+= r;
					theMoments[0]	+= r * x * x;
					theMoments[1]	+= r * x * y;
					theMoments[2]	+= r * y * y;
				}
			free(theLight);
			//	An exponential disk with half its light within r₁ has the mean square 3 (r₁/1.67835)² along each of its two
			//	long axes, and the program gives it a fifth of that thickness along the short one.
			t = 3.0 * pow(1.28042 / 1.6783469900166605, 2.0);
			theRight[0] = theBlur*theBlur + t * (pow(g.itsAxes[0][0], 2.0) + pow(g.itsAxes[1][0], 2.0) + 0.04 * pow(g.itsAxes[2][0], 2.0));
			theRight[1] =				    t * (g.itsAxes[0][0] * g.itsAxes[0][1] + g.itsAxes[1][0] * g.itsAxes[1][1] + 0.04 * g.itsAxes[2][0] * g.itsAxes[2][1]);
			theRight[2] = theBlur*theBlur + t * (pow(g.itsAxes[0][1], 2.0) + pow(g.itsAxes[1][1], 2.0) + 0.04 * pow(g.itsAxes[2][1], 2.0));
			for (i = 0; i < 3; i++)
			{
				r = fabs(theMoments[i] / theSum - theRight[i]) / (0.5 * (theRight[0] + theRight[2]));
				theWorsts[theBlur > 0.9] = fmax(theWorsts[theBlur > 0.9], r);
				//	(A blur of 0.6 pixel, seen at the pixels' centers only, widens or narrows a point by up to 0.021 of this, by where it lies.)
				CHECK_FEW(theFailures, r < (theBlur > 0.9 ? 0.007 : 0.025), "a disk's second moment %u, with a blur of %.3f pixels, is %.4f instead of %.4f", i, theBlur, theMoments[i] / theSum, theRight[i]);
			}
		}
		s.itsBlurFlag = false;
		SetSyntheticSettings(md, &s);
		md->itsFieldOfView = 0.0517;
		printf("    the blur and the shapes of 24 tilted disks:  second moments within %.4f, and within %.4f where the blur is less than a pixel\n", theWorsts[1], theWorsts[0]);
	}

	//	Sizes as Shen et al. measured them, in circles, at every tilt.  The galaxies' own sizes are the measured ones over the
	//	typical ratio, and their scatter leaves out what the tilts add, so that measuring them gives back the measurements.
	for (theType = 0; theType < NUM_TYPES; theType++)
	{
		double	theMean		= 0.0,
				theSquare	= 0.0;

		n = 440;
		for (k = 0; k < aNumToMeasure; k++)
		{
			//	evenly over the cosine of the tilt, and over the thickness
			Turn(acos((k + 0.5) / aNumToMeasure), 0, &theTilt);
			Turn(2.0 * PI * Random(), 2, &theTurn);
			MatrixProduct(&theTilt, &theTurn, &theRotation);
			t = 0.4 + 0.6 * fmod((k + 0.5) * 0.6180339887498949, 1.0);
			MakeOne(&g, theType, 20.0, &theRotation, t, 1.0e8, 0.5 * n + Random(), 0.5 * n + Random(), 1 + (uint64_t)(1.0e15 * Random()));
			theLight = DrawLight(md, n, n, &g, 1);
			t = log(HalfLightInCircles(theLight, n, g.itsX, g.itsY, 1.0e8) / 20.0);
			free(theLight);
			theMean		+= t / aNumToMeasure;
			theSquare	+= t * t / aNumToMeasure;
		}
		t = sqrt(theSquare - theMean * theMean);
		//	(The clumps move a galaxy's light about:  little in a late spiral, but in an irregular one they hold a third of it.)
		r = (theType < 2 ? 0.006 : (theType == 2 ? 0.006 + 0.2 / sqrt(aNumToMeasure) : 0.06));
		CHECK(fabs(exp(theMean) / gCircleFactors[theType] - 1.0) < r && fabs(t - gCircleScatters[theType]) < r,
			"type %u measures %.4f of its size in circles, with a scatter of %.4f, not %.4f and %.4f", theType, exp(theMean), t, gCircleFactors[theType], gCircleScatters[theType]);
		printf("    %-10s  measured in circles at %u tilts:  %.4f of its half-light radius, scatter %.4f\n", gOwnTypes[theType].itsName, aNumToMeasure, exp(theMean), t);
	}

	//	The details of a large galaxy:  a spiral has arms, a late spiral and an irregular galaxy have clumps, a spheroid has neither,
	//	and no small one has any.
	for (theType = 0; theType < NUM_TYPES; theType++)
		for (k = 0; k < 2; k++)
		{
			double			theSize		= (k == 0 ? 30.0 : 2.9),
							theSum		= 0.0,
							theSquare	= 0.0;
			unsigned int	theNumOnRing = 0;

			n = 300;
			MatrixIdentity(&theRotation);
			MakeOne(&g, theType, theSize, &theRotation, 1.0, 1.0e9, 150.0, 150.0, 77 + theType);
			theLight = DrawLight(md, n, n, &g, 1);
			for (i = 0; i < n; i++)
				for (j = 0; j < n; j++)
				{
					r = hypot(j + 0.5 - 150.0, i + 0.5 - 150.0);
					if (fabs(r - 1.2 * theSize) < 0.5)
					{
						//	the brightness on a ring, with the radius' own slope taken out
						t = log(theLight[3 * ((size_t) i * n + j)]) + 2.0 * (r / theSize - 1.2);
						theSum		+= t;
						theSquare	+= t * t;
						theNumOnRing++;
					}
				}
			free(theLight);
			t = sqrt(theSquare / theNumOnRing - pow(theSum / theNumOnRing, 2.0));
			if (theType == 0 || k == 1)
				CHECK(t < 0.05, "type %u, %.1f pixels large:  the brightness around a ring scatters by %.3f", theType, theSize, t);
			else
				CHECK(t > (theType == 1 ? 0.12 : 0.25), "type %u, %.1f pixels large, shows no arms or clumps:  the brightness around a ring scatters by %.3f only", theType, theSize, t);
		}

	//	No seams.  The picture is drawn in bands of rows:  the same galaxies half a band lower are the same picture half a band lower.
	//	Among them are ellipticals so bright that their outer parts, far from their centers, show.
	{
		SyntheticGalaxy	theFew[60];
		unsigned int	W = 500,
						H = 500,
						P = 32,
						theWorstRow = 0;

		for (k = 0; k < 60; k++)
		{
			RandomTurn(&theRotation);
			theType = (k < 6 ? 0 : k % 4);
			t		= (k < 6 ? Between(8.0, 20.0) : LogUniform(0.3, 20.0));
			MakeOne(&theFew[k], theType, t, &theRotation, Between(0.4, 1.0), (k < 6 ? 60.0 : LogUniform(0.1, 30.0)) * t * t, Between(0.0, W), Between(0.0, H), 1000 + k);
		}
		theLight = DrawLight(md, W, H, theFew, 60);
		for (k = 0; k < 60; k++)
			theFew[k].itsY += P;
		theOther = DrawLight(md, W, H + 2 * P, theFew, 60);
		theWorst = 0.0;
		for (i = 0; i < H; i++)
			for (j = 0; j < W; j++)
				for (b = 0; b < NUM_BANDS; b++)
				{
					t = fabs(theLight[3 * ((size_t) i * W + j) + b] - theOther[3 * ((size_t)(i + P) * W + j) + b])
						/ (1.0 + theLight[3 * ((size_t) i * W + j) + b]);
					if (t > theWorst)
					{
						theWorst	= t;
						theWorstRow	= i;
					}
				}
		free(theLight);
		free(theOther);
		CHECK(theWorst < 1.0e-4, "the same galaxies half a band of rows lower differ by %.5f of white, in row %u", theWorst, theWorstRow);
		printf("    the bands of rows join within %.1e of white\n", theWorst);

		//	What the drawing leaves out because it's too faint to see:  the same galaxies, a million times as bright
		//	with a white a million times as bright.
		for (i = 0; i < 2; i++)
		{
			double	theLeftOut	= 0.0,
					theMean		= 0.0,
					theBright	= 1.0e6;

			s.itsStretch = (i == 0 ? 0.0 : 0.5);
			SetSyntheticSettings(md, &s);
			theLight = DrawLight(md, W, H, theFew, 60);
			for (k = 0; k < 60; k++)
				for (b = 0; b < NUM_BANDS; b++)
				{
					theFew[k].itsLight[0][b] *= theBright;
					theFew[k].itsLight[1][b] *= theBright;
				}
			theOther = DrawLight(md, W, H, theFew, 60);
			for (k = 0; k < 60; k++)
				for (b = 0; b < NUM_BANDS; b++)
				{
					theFew[k].itsLight[0][b] /= theBright;
					theFew[k].itsLight[1][b] /= theBright;
				}
			for (k = 0; k < W * H; k++)
			{
				//	in the picture's own values
				t = OwnTone(s.itsStretch, 0, theOther[3*k] / theBright) - OwnTone(s.itsStretch, 0, theLight[3*k]);
				theLeftOut	 = fmax(theLeftOut, fabs(t));
				theMean		+= t / (W * H);
			}
			free(theLight);
			free(theOther);
			CHECK(theLeftOut < 1.0/255.0 && fabs(theMean) < 0.4/255.0, "with a stretch of %.1f the drawing leaves out up to %.2f steps of 255, %.3f on average", s.itsStretch, 255.0 * theLeftOut, 255.0 * theMean);
			printf("    with a stretch of %.1f it leaves out at most %.2f steps of 255 of what is too faint to see, %.3f on average\n", s.itsStretch, 255.0 * theLeftOut, 255.0 * theMean);
		}
	}

	//	The bytes:  each pixel's light through the test's own tone curve, for both kinds of screen, on both backgrounds,
	//	in the galaxies' own colors and in the redshift colors.
	{
		static const double	theSRGB[4][2]	= {{0.640, 0.330}, {0.300, 0.600}, {0.150, 0.060}, {0.3127, 0.3290}},
							theP3[4][2]		= {{0.680, 0.320}, {0.265, 0.690}, {0.150, 0.060}, {0.3127, 0.3290}};
		double				theFromSRGB[3][3],
							theFromP3[3][3];
		uint8_t				*thePixels;
		unsigned int		W				= 317,
							H				= 203,
							theRowBytes		= 4 * W + 36,
							theCase,
							theLargest		= 0;

		PrimariesToXYZ(theSRGB, theFromSRGB);
		PrimariesToXYZ(theP3,   theFromP3);
		thePixels	= Memory(theRowBytes * (size_t) H);
		theLight	= Memory(3 * (size_t) W * H * sizeof(float));
		PlaceObserver(&theTile, &md->itsUserBodyPlacement);
		for (theCase = 0; theCase < 24; theCase++)
		{
			bool	theP3Flag		= theCase & 1,
					theLightFlag	= (theCase >> 1) & 1,
					theColorsFlag	= (theCase >> 2) & 1;
			static const double	theStretches[3] = {0.0, 0.4, 1.0};

			SetUpSyntheticSettings(&s);
			s.itsFlag		= true;
			s.itsSkyFlag	= false;
			s.itsStretch	= theStretches[theCase / 8];
			s.itsExposure	= (theCase / 8 == 0 ? 23.5 : 22.0);
			SetSyntheticSettings(md, &s);
			md->itsLightBackgroundFlag	= theLightFlag;
			md->itsRedshiftColoring		= (theColorsFlag ? RedshiftColoringSpectrum : RedshiftColoringNone);
			md->itsFieldOfView			= 0.03;
			theGalaxies = Galaxies(md, W, H, &theNumber, &theReport);
			memset(thePixels, 0xAB, theRowBytes * (size_t) H);
			DrawSyntheticGalaxies(md, W, H, theGalaxies, theNumber, theP3Flag, thePixels, theRowBytes, theLight);
			FreeSyntheticGalaxies(&theGalaxies);
			for (i = 0; i < H; i++)
			{
				const uint8_t	*theRow = thePixels + (size_t) i * theRowBytes;

				for (j = 0; j < W; j++)
				{
					const float	*l = &theLight[3 * ((size_t) i * W + j)];
					double		theMost		= fmax(l[0], fmax(l[1], l[2])),
								theTone,
								v[3],
								c[3],
								w[3];

					if ( ! theColorsFlag )
					{
						//	each color by its own curve;  the negative is gray
						for (b = 0; b < 3; b++)
							v[b] = OwnTone(s.itsStretch, b, l[b]);
						if (theLightFlag)
							v[0] = v[1] = v[2] = 1.0 - (v[0] + v[1] + v[2]) / 3.0;
					}
					else
					{
						//	the strongest color's tone, the others in proportion, on black or white
						theTone = OwnTone(s.itsStretch, 0, theMost);
						for (b = 0; b < 3; b++)
							v[b] = (theLightFlag ? 1.0 - theTone : 0.0) + (theMost > 0.0 ? l[b] / theMost * theTone : 0.0);
					}
					if (theP3Flag)
					{
						for (b = 0; b < 3; b++)
							c[b] = Decode(v[b]);
						for (b = 0; b < 3; b++)
							w[b] = theFromSRGB[b][0] * c[0] + theFromSRGB[b][1] * c[1] + theFromSRGB[b][2] * c[2];
						SolveThree(theFromP3, w, c);
						for (b = 0; b < 3; b++)
							v[b] = Encode(fmin(1.0, fmax(0.0, c[b])));
					}
					for (b = 0; b < 3; b++)
					{
						k = (unsigned int) fabs(theRow[4*j + b] - 255.0 * v[b] + 0.0);
						if (k > theLargest)
							theLargest = k;
						CHECK_FEW(theFailures, fabs(theRow[4*j + b] - 255.0 * v[b]) < (theP3Flag ? 1.0 : 0.52), "case %u, pixel (%u, %u):  color %u is %u, not %.2f", theCase, j, i, b, theRow[4*j + b], 255.0 * v[b]);
					}
					CHECK_FEW(theFailures, theRow[4*j + 3] == 255, "case %u, pixel (%u, %u) has the opacity %u", theCase, j, i, theRow[4*j + 3]);
				}
				for (j = 4 * W; j < theRowBytes; j++)
					CHECK_FEW(theFailures, theRow[j] == 0xAB, "case %u writes beyond row %u", theCase, i);
			}
		}
		for (x = 0.0; x < 30.0; x = (x + 1.0e-3) * 1.07)
			for (t = 0.0; t <= 1.0; t += 0.125)
				for (b = 0; b < NUM_BANDS; b++)
					CHECK_FEW(theFailures, fabs(SyntheticTone(t, b, x) - OwnTone(t, b, x)) < 1.0e-9, "the tone of %g in band %u with a stretch of %g is %g, not %g",
						x, b, t, SyntheticTone(t, b, x), OwnTone(t, b, x));
		free(thePixels);
		free(theLight);
		md->itsLightBackgroundFlag	= false;
		md->itsRedshiftColoring		= RedshiftColoringNone;
		printf("    the bytes of 24 pictures (stretches, sRGB and Display P3, dark and light background, own and redshift colors) follow the tone curve\n");
	}

	//	The sky, against the published picture's (measured by support/synthetic/measure-picture.py in ten dark parts of it, as published
	//	and with 2 × 2 and 4 × 4 of its pixels averaged), in steps of 255
	{
		static const double	theLevels[3]		= {12.7, 11.0, 9.3},
							theGrains[3][3]		= {{14.7, 10.1, 17.6}, {8.8, 6.3, 10.3}, {4.7, 3.5, 5.4}};
		uint8_t				*thePictures[4];
		double				theMeans[3],
							theScatters[3],
							theOnes[3],
							theOnesScatters[3];

		n = 700;
		for (k = 0; k < 4; k++)
			thePictures[k] = Memory(4 * (size_t) n * n);
		SetUpSyntheticSettings(&s);
		s.itsFlag = true;
		SetSyntheticSettings(md, &s);
		for (k = 0; k < 3; k++)
		{
			md->itsFieldOfView = 360.0 / PI * atan(0.5 * n * 0.03 * (1 << k) * ARCSECOND);
			DrawSyntheticGalaxies(md, n, n, NULL, 0, false, thePictures[0], 4 * n, NULL);
			PictureStatistics(thePictures[0], n, n, theMeans, theScatters);
			for (b = 0; b < 3; b++)
				CHECK(fabs(theMeans[b] - theLevels[b]) < 0.3 && fabs(theScatters[b] - theGrains[k][b]) < 0.5, "the sky at %.2f\" a pixel, band %u:  %.2f ± %.2f, not %.1f ± %.1f",
					0.03 * (1 << k), b, theMeans[b], theScatters[b], theLevels[b], theGrains[k][b]);
			printf("    the sky at %.2f\" a pixel:  (%.1f, %.1f, %.1f) ± (%.1f, %.1f, %.1f) of 255;  the published picture's  (%.1f, %.1f, %.1f) ± (%.1f, %.1f, %.1f)\n", 0.03 * (1 << k),
				theMeans[0], theMeans[1], theMeans[2], theScatters[0], theScatters[1], theScatters[2],
				theLevels[0], theLevels[1], theLevels[2], theGrains[k][0], theGrains[k][1], theGrains[k][2]);
		}

		//	Under a galaxy's light.  Where the picture's sky falls below black, it was cut off, and light lifts it out again:
		//	in blue, whose sky lies below black on average, light of 0.2 of white adds about 0.1 to the picture, not 0.2.  The test draws one large
		//	galaxy and compares, at each brightness, the mean and the scatter of its pixels with those of max(L + l + s n, 0),
		//	n being normally distributed.  l and s are the ones whose own mean and scatter, without light, are the empty sky's.
		{
			static const double	theAverages[3] = {1.0, 0.602, 0.3235};	//	the picture's own grain with 2 × 2 and 4 × 4 pixels averaged, over a pixel's, in the mean of the colors
			double				theWorstMean	= 0.0,
								theWorstScatter	= 0.0;

			theLight = Memory(3 * (size_t) n * n * sizeof(float));
			MatrixIdentity(&theRotation);
			for (k = 0; k < 3; k++)
			{
				double	theSums[3][12][3];

				md->itsFieldOfView = 360.0 / PI * atan(0.5 * n * 0.03 * (1 << k) * ARCSECOND);
				memset(theSums, 0, sizeof(theSums));
				MakeOne(&g, 1, 130.0, &theRotation, 1.0, 1.0, 0.5 * n, 0.5 * n, 31);
				for (b = 0; b < NUM_BANDS; b++)
				{
					//	a disk alone, whose center has the brightness 1 in every band
					g.itsLight[0][b] = 0.0;
					g.itsLight[1][b] = 2.0 * PI * pow(130.0 * 1.28042 / 1.67835, 2.0);
				}
				DrawSyntheticGalaxies(md, n, n, &g, 1, false, thePictures[2], 4 * n, theLight);
				for (b = 0; b < NUM_BANDS; b++)
				{
					double	theStart	= -3.0,
							theEnd		= 5.0,
							theUnit,
							h,
							P,
							p,
							theMean,
							theScatter;

					//	l/s from the scatter over the mean, then s
					for (i = 0; i < 60; i++)
					{
						h		= 0.5 * (theStart + theEnd);
						P		= 0.5 + 0.5 * erf(h / sqrt(2.0));
						p		= exp(-0.5 * h * h) / sqrt(2.0 * PI);
						theMean	= h * P + p;
						if (sqrt((h*h + 1.0) * P + h * p - theMean * theMean) / theMean > theGrains[0][b] / theLevels[b])
							theStart = h;
						else
							theEnd = h;
					}
					theUnit = theLevels[b] / 255.0 / theMean;
					for (i = 0; i < n * n; i++)
					{
						double	L = theLight[3*i + b],
								v = thePictures[2][4*i + b] / 255.0,
								e = gOwnKnees[b];

						if (L > 5.9 * theUnit || L < 0.02 * theUnit)
							continue;
						if (v > e)		//	back through the tone curve
							v = e - (1.0 - e) * log((1.0 - v) / (1.0 - e));
						h			= theStart + L / theUnit;
						P			= 0.5 + 0.5 * erf(h / sqrt(2.0));
						p			= exp(-0.5 * h * h) / sqrt(2.0 * PI);
						theMean		= h * P + p;
						theScatter	= sqrt((h*h + 1.0) * P + h * p - theMean * theMean) * theAverages[k];
						j			= (unsigned int)(2.0 * L / theUnit);
						t			= (v / theUnit - theMean) / theScatter;
						theSums[b][j][0] += 1.0;
						theSums[b][j][1] += t;
						theSums[b][j][2] += t * t;
					}
					for (j = 0; j < 12; j++)
					{
						double	N = theSums[b][j][0];

						if (N < 2000.0)
							continue;
						t = theSums[b][j][1] / N;
						r = sqrt(theSums[b][j][2] / N - t * t);
						theWorstMean	= fmax(theWorstMean, fabs(t));
						theWorstScatter	= fmax(theWorstScatter, fabs(r - 1.0));
						CHECK(fabs(t) < 0.02 + 5.0 / sqrt(N) && fabs(r - 1.0) < 0.03 + 5.0 / sqrt(2.0 * N),
							"at %.2f\" a pixel, band %u, light of %.2f of white:  the sky's mean is off by %.3f of its scatter, and the scatter is %.3f of what it should be",
							0.03 * (1 << k), b, (0.5 * j + 0.25) * theUnit, t, r);
					}
					CHECK(theSums[b][0][0] + theSums[b][1][0] > 2000.0 && theSums[b][6][0] > 2000.0, "the test's galaxy has too few pixels in band %u", b);
				}
			}
			free(theLight);
			printf("    under a galaxy's light, from none to 6 times the sky's grain:  the mean within %.3f of the grain, the grain within %.1f%%\n", theWorstMean, 100.0 * theWorstScatter);
			md->itsFieldOfView = 360.0 / PI * atan(0.5 * n * 0.03 * 4 * ARCSECOND);
		}

		//	The same view has the same sky, and another place, direction, field number or field of view another.  Neighbors don't go together.
		DrawSyntheticGalaxies(md, n, n, NULL, 0, false, thePictures[1], 4 * n, NULL);
		CHECK(memcmp(thePictures[0], thePictures[1], 4 * (size_t) n * n) == 0, "the same view has another sky the second time");
		PictureStatistics(thePictures[0], n, n, theOnes, theOnesScatters);
		theWorst = 0.0;
		for (k = 0; k < 8; k++)
		{
			unsigned int	dx	= (k == 4 || k == 6),
							dy	= (k == 5 || k == 6),
							db	= (k == 7);
			Matrix			thePlacement	= md->itsUserBodyPlacement;
			double			theFieldOfView	= md->itsFieldOfView,
							theSum			= 0.0;

			if (k == 0)
				md->itsUserBodyPlacement.m[3][0] += 1.0e-9;
			if (k == 1)
			{
				Turn(1.0e-7, 1, &theTurn);
				MatrixProduct(&theTurn, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
			}
			if (k == 2)
			{
				s.itsFieldNumber++;
				SetSyntheticSettings(md, &s);
			}
			if (k == 3)
				md->itsFieldOfView *= 1.0001;
			DrawSyntheticGalaxies(md, n, n, NULL, 0, false, thePictures[2], 4 * n, NULL);
			PictureStatistics(thePictures[2], n, n, theMeans, theScatters);
			for (i = 0; i + 1 < n; i++)
				for (j = 0; j + 1 < n; j++)
					theSum += (thePictures[0][4 * ((size_t) i * n + j)] - theOnes[0]) * (thePictures[2][4 * ((size_t)(i + dy) * n + j + dx) + db] - theMeans[db]);
			t = theSum / ((n - 1.0) * (n - 1.0)) / (theOnesScatters[0] * theScatters[db]);
			theWorst = fmax(theWorst, fabs(t));
			CHECK(fabs(t) < 0.012, "the sky's grain goes together with that of %s (%.3f)", k < 4 ? "another view" : (k < 7 ? "the next pixels" : "the next color"), t);
			md->itsUserBodyPlacement	= thePlacement;
			md->itsFieldOfView			= theFieldOfView;
			if (k == 2)
			{
				s.itsFieldNumber--;
				SetSyntheticSettings(md, &s);
			}
		}

		//	Gray, with the redshift colors on, as bright as the three together
		SetSyntheticSettings(md, &s);
		md->itsRedshiftColoring = RedshiftColoringSpectrum;
		DrawSyntheticGalaxies(md, n, n, NULL, 0, false, thePictures[3], 4 * n, NULL);
		PictureStatistics(thePictures[3], n, n, theMeans, theScatters);
		for (i = 0, k = 0; i < n * n; i++)
			k += (thePictures[3][4*i] != thePictures[3][4*i + 1] || thePictures[3][4*i] != thePictures[3][4*i + 2]);
		CHECK(k == 0, "with the redshift colors on, %u pixels of the sky aren't gray", k);
		CHECK(fabs(theMeans[0] - 11.0) < 1.0, "with the redshift colors on, the sky has the brightness %.1f, not 11.0", theMeans[0]);
		md->itsRedshiftColoring = RedshiftColoringNone;

		//	A longer exposure:  one magnitude makes the sky 2.512 times as bright.
		s.itsExposure += 1.0;
		SetSyntheticSettings(md, &s);
		DrawSyntheticGalaxies(md, n, n, NULL, 0, false, thePictures[3], 4 * n, NULL);
		PictureStatistics(thePictures[3], n, n, theMeans, theScatters);
		for (b = 0; b < 3; b++)
			CHECK(fabs(theMeans[b] / theOnes[b] - 2.512) < 0.05, "an exposure one magnitude longer makes the sky %.3f times as bright", theMeans[b] / theOnes[b]);
		s.itsExposure -= 1.0;
		SetSyntheticSettings(md, &s);

		//	Brightness is a gain on the whole picture before its tone curve, as the Deep Field window's is on a real one:  it leaves
		//	the galaxies as easy to tell from the sky's grain as they were.  First the galaxies' light alone.  (It is cut off where
		//	it can't be seen, a little farther out in a brighter picture.)
		{
			float			*theFaint	= Memory(3 * sizeof(float) * n * n),
							*theBright	= Memory(3 * sizeof(float) * n * n);
			SyntheticGalaxy	*theGalaxies;
			SyntheticReport	theReport;
			unsigned int	theNumber,
							theNumLit	= 0,
							theNumUnlike,
							theLargest;
			double			theWorstGain	= 0.0;

			theGalaxies	= Galaxies(md, n, n, &theNumber, &theReport);
			DrawSyntheticGalaxies(md, n, n, theGalaxies, theNumber, false, NULL, 0, theFaint);
			free(theGalaxies);
			SetBrightness(md, 3.0);
			theGalaxies	= Galaxies(md, n, n, &theNumber, &theReport);
			DrawSyntheticGalaxies(md, n, n, theGalaxies, theNumber, false, NULL, 0, theBright);
			free(theGalaxies);
			SetBrightness(md, 1.0);
			for (i = 0; i < 3 * n * n; i++)
			{
				theWorstGain = fmax(theWorstGain, fabs(theBright[i] - 3.0 * theFaint[i]) / fmax(1.0, theBright[i]));
				theNumLit	+= (theBright[i] > 1.0);
			}
			CHECK(theWorstGain < 0.02, "three times the Brightness leaves the galaxies' light off by %.5f of white", theWorstGain);
			CHECK(theNumLit > 1000, "the view for the Brightness has only %u bright pixels", theNumLit);
			free(theFaint);
			free(theBright);
			printf("    three times the Brightness is three times the galaxies' light, within %.4f of white\n", theWorstGain);

			//	The sky comes after that light, so look for it in the picture's bytes:  a Brightness of 10^0.4 draws the very
			//	picture that an exposure one magnitude longer draws, the grain too, of an empty sky and of one with galaxies.
			for (k = 0; k < 2; k++)
			{
				s.itsExposure += 1.0;
				SetSyntheticSettings(md, &s);
				theNumber	= 0;
				theGalaxies	= (k == 0 ? NULL : Galaxies(md, n, n, &theNumber, &theReport));
				DrawSyntheticGalaxies(md, n, n, theGalaxies, theNumber, false, thePictures[2], 4 * n, NULL);
				free(theGalaxies);
				s.itsExposure -= 1.0;
				SetSyntheticSettings(md, &s);
				SetBrightness(md, pow(10.0, 0.4));
				theNumber	= 0;
				theGalaxies	= (k == 0 ? NULL : Galaxies(md, n, n, &theNumber, &theReport));
				DrawSyntheticGalaxies(md, n, n, theGalaxies, theNumber, false, thePictures[3], 4 * n, NULL);
				free(theGalaxies);
				SetBrightness(md, 1.0);
				for (i = 0, theNumUnlike = 0, theLargest = 0; i < 4 * n * n; i++)
				{
					unsigned int	theDifference = (unsigned int) abs((int) thePictures[2][i] - (int) thePictures[3][i]);

					theNumUnlike	+= (theDifference != 0);
					theLargest		 = (theDifference > theLargest ? theDifference : theLargest);
				}
				CHECK(theLargest <= 1 && theNumUnlike < 4 * n * n / 1000,
					"a Brightness of 2.512 and an exposure one magnitude longer differ in %u bytes of %s, by up to %u",
					theNumUnlike, k == 0 ? "an empty sky" : "a sky with galaxies", theLargest);
			}
		}

		//	No sky at all without the setting
		s.itsSkyFlag = false;
		SetSyntheticSettings(md, &s);
		DrawSyntheticGalaxies(md, n, n, NULL, 0, false, thePictures[3], 4 * n, NULL);
		PictureStatistics(thePictures[3], n, n, theMeans, theScatters);
		CHECK(theMeans[0] == 0.0 && theMeans[1] == 0.0 && theMeans[2] == 0.0, "without the sky, the empty picture has the brightness %g", theMeans[0]);
		for (k = 0; k < 4; k++)
			free(thePictures[k]);
		printf("    the sky's grain:  correlations of %.4f at most with other views, the next pixels and the next color\n", theWorst);
	}

	//	The whole picture in one call is the same as in two, with the report that goes with it.
	{
		uint8_t	*thePicture	= Memory(4 * 1000 * 1000),
				*theSame	= Memory(4 * 1000 * 1000);
		double	theTimes[3];

		SetUpSyntheticSettings(&s);
		s.itsFlag = true;
		SetSyntheticSettings(md, &s);
		md->itsFieldOfView	= 0.0517;
		md->itsDenseBudget	= 1000000;
		theTimes[0]	= Seconds();
		theGalaxies = Galaxies(md, 1000, 1000, &theNumber, &theReport);
		theTimes[1]	= Seconds();
		DrawSyntheticGalaxies(md, 1000, 1000, theGalaxies, theNumber, true, thePicture, 4000, NULL);
		theTimes[2]	= Seconds();
		FreeSyntheticGalaxies(&theGalaxies);
		CHECK(MakeSyntheticPicture(md, 1000, 1000, 0, true, theSame, 4000) == NULL, "MakeSyntheticPicture() reports an error");
		CHECK(memcmp(thePicture, theSame, 4 * 1000 * 1000) == 0, "the picture made in one call isn't the one made in two");
		CHECK(memcmp(&md->itsSyntheticReport, &theReport, sizeof(theReport)) == 0 && theReport.itsNumGalaxies > 7000, "the picture's report says %u galaxies, not %u", md->itsSyntheticReport.itsNumGalaxies, theReport.itsNumGalaxies);
		free(thePicture);
		free(theSame);
		printf("    a view of the Ultra Deep Field's width, 1,000 × 1,000 pixels, takes %.0f + %.0f ms here, one processor at a time\n", 1000.0 * (theTimes[1] - theTimes[0]), 1000.0 * (theTimes[2] - theTimes[1]));
	}
	free(md);
}


//	------------------------------------------------------------------
//	7.  When the view needs a new picture, and how large
//	------------------------------------------------------------------

#define KEY_WIDTH	900		//	the view whose pictures tell whether a change shows
#define KEY_HEIGHT	100

//	One change of what the view shows.  The base says what is set before it.
typedef enum { BasePlain, BaseClose, BaseColors, BaseCustomRadius } Base;
typedef enum
{
	TurnALittle, StepALittle, Zoom, Brighter, LightBackground, OtherScreen, OneColumnMore, OneRowMore,
	ColorsOn, MetricLaw, OtherBudget, OtherRadius, OtherRule, BrighterLimit, NearerLimit, OtherFaintEnd,
	MoreGalaxies, LargerGalaxies, YoungerGalaxies, LongerExposure, MoreStretch, NoBlur, NoSky, OtherField,
	OtherRange, BlackBeyond, OtherColors, OtherCustomRadius,
	TurningCenterpiece, OtherCenterpiece, Fog, Dimming, Legend, DrawDepth, ChangeCount, NumChanges
} Change;
static const struct
{
	const char	*itsName;
	Change		itsChange;
	Base		itsBase;
	bool		itShows;
} gChanges[] =
{
	{"a turn of 0.003°",						TurnALittle,		BasePlain,			true},
	{"a step of 0.0001",						StepALittle,		BasePlain,			true},
	{"a field of view 1% narrower",				Zoom,				BasePlain,			true},
	{"the brightness",							Brighter,			BasePlain,			true},
	{"the light background",					LightBackground,	BasePlain,			true},
	{"the screen's colors",						OtherScreen,		BasePlain,			true},
	{"a column more",							OneColumnMore,		BasePlain,			true},
	{"a row more",								OneRowMore,			BasePlain,			true},
	{"the redshift colors",						ColorsOn,			BasePlain,			true},
	{"the metric's distance law",				MetricLaw,			BasePlain,			true},
	{"the frame budget",						OtherBudget,		BasePlain,			true},
	{"the choice of R",							OtherRadius,		BasePlain,			true},
	{"the density rule",						OtherRule,			BasePlain,			true},
	{"the magnitude limit",						BrighterLimit,		BasePlain,			true},
	{"the redshift limit",						NearerLimit,		BasePlain,			true},
	{"the faint end",							OtherFaintEnd,		BasePlain,			true},
	{"the number factor",						MoreGalaxies,		BasePlain,			true},
	{"the size factor",							LargerGalaxies,		BasePlain,			true},
	{"the young share",							YoungerGalaxies,	BasePlain,			true},
	{"the exposure",							LongerExposure,		BasePlain,			true},
	{"the stretch",								MoreStretch,		BasePlain,			true},
	{"the blur",								NoBlur,				BaseClose,			true},
	{"the sky",									NoSky,				BasePlain,			true},
	{"the field's number",						OtherField,			BasePlain,			true},
	{"the colors' range",						OtherRange,			BaseColors,			true},
	{"black beyond the range",					BlackBeyond,		BaseColors,			true},
	{"the kind of colors",						OtherColors,		BaseColors,			true},
	{"the custom R",							OtherCustomRadius,	BaseCustomRadius,	true},
	{"the custom R, not in use",				OtherCustomRadius,	BasePlain,			false},
	{"the colors' range, with the colors off",	OtherRange,			BasePlain,			false},
	{"black beyond the range, the colors off",	BlackBeyond,		BasePlain,			false},
	{"the centerpiece's turning",				TurningCenterpiece,	BasePlain,			false},
	{"another centerpiece",						OtherCenterpiece,	BasePlain,			false},
	{"the fog",									Fog,				BasePlain,			false},
	{"the dimming",								Dimming,			BasePlain,			false},
	{"the legend",								Legend,				BasePlain,			false},
	{"the drawing depth",						DrawDepth,			BasePlain,			false},
	{"a frame asked for",						ChangeCount,		BasePlain,			false}
};
#define NUM_CHANGES	(sizeof(gChanges) / sizeof(gChanges[0]))

static void SetBase(ModelData *md, Base aBase, const Matrix *aPlacement)
{
	SyntheticSettings	s;

	SetUpSyntheticSettings(&s);
	s.itsFlag = true;
	if (aBase == BaseCustomRadius)
		s.itsRadiusChoice = SyntheticRadiusCustom;
	SetSyntheticSettings(md, &s);
	md->itsUserBodyPlacement	= *aPlacement;
	md->itsFieldOfView			= (aBase == BaseClose ? 0.01 : 0.6);	//	Only a close view shows the telescope's blur.
	md->itsBrightness			= 1.0;
	md->itsLightBackgroundFlag	= false;
	md->itsRedshiftColoring		= (aBase == BaseColors ? RedshiftColoringSpectrum : RedshiftColoringNone);
	md->itsRedshiftRange		= 2.0;
	md->itsBlackBeyondRange		= false;
	md->itsDistanceLaw			= DistanceLawByGeometry;
	md->itsDenseBudget			= 10000;
}

static void MakeChange(ModelData *md, Change aChange, unsigned int *aWidth, unsigned int *aHeight, bool *aDisplayP3Flag)
{
	SyntheticSettings	s	= md->itsSynthetic;
	Matrix				theMatrix;

	switch (aChange)
	{
		case TurnALittle:
			Turn(0.003 * PI / 180.0, 1, &theMatrix);
			MatrixProduct(&theMatrix, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
			break;
		case StepALittle:
			MatrixIdentity(&theMatrix);
			theMatrix.m[2][2] = theMatrix.m[3][3] = cosh(0.0001);
			theMatrix.m[2][3] = theMatrix.m[3][2] = sinh(0.0001);
			MatrixProduct(&theMatrix, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
			break;
		case Zoom:					md->itsFieldOfView *= 0.99;									break;
		case Brighter:				md->itsBrightness = 1.05;									break;
		case LightBackground:		md->itsLightBackgroundFlag = true;							break;
		case OtherScreen:			*aDisplayP3Flag = ! *aDisplayP3Flag;						break;
		case OneColumnMore:			(*aWidth)++;												break;
		case OneRowMore:			(*aHeight)++;												break;
		case ColorsOn:				md->itsRedshiftColoring = RedshiftColoringSpectrum;			break;
		case MetricLaw:				md->itsDistanceLaw = DistanceLawDeSitterMetric;				break;
		case OtherBudget:			md->itsDenseBudget = 12000;									break;
		case OtherRadius:			s.itsRadiusChoice	= SyntheticRadius4000;					break;
		case OtherRule:				s.itsDensityRule	= SyntheticThroughTiles;				break;
		case BrighterLimit:			s.itsMagnitudeLimit	= 20.0;									break;	//	(the budget stops at about 26)
		case NearerLimit:			s.itsRedshiftLimit	= 1.0;									break;
		case OtherFaintEnd:			s.itsFaintEnd		= -19.0;								break;
		case MoreGalaxies:			s.itsNumberFactor	= 1.1;									break;
		case LargerGalaxies:		s.itsSizeFactor		= 2.1;									break;
		case YoungerGalaxies:		s.itsYoungShare		= 0.1;									break;
		case LongerExposure:		s.itsExposure		= 22.1;									break;
		case MoreStretch:			s.itsStretch		= 0.1;									break;
		case NoBlur:				s.itsBlurFlag		= false;								break;
		case NoSky:					s.itsSkyFlag		= false;								break;
		case OtherField:			s.itsFieldNumber	= 2;									break;
		case OtherRange:			md->itsRedshiftRange = 2.1;									break;
		case BlackBeyond:			md->itsBlackBeyondRange = true;								break;
		case OtherColors:			md->itsRedshiftColoring = RedshiftColoringRedBlue;			break;
		case OtherCustomRadius:		s.itsCustomRadius	= 5000.0;								break;
		case TurningCenterpiece:	md->itsRotationAngle += 0.1;								break;
		case OtherCenterpiece:		SetCenterpiece(md, md->itsCenterpieceType == CenterpieceEarth ? CenterpieceGalaxy : CenterpieceEarth);	break;
		case Fog:					SetFogFlag(md, ! md->itsFogFlag);							break;
		case Dimming:				SetDimmingFlag(md, ! md->itsDimmingFlag);					break;
		case Legend:				SetLegendFlag(md, ! md->itsLegendFlag);						break;
		case DrawDepth:				md->itsHorizonRadius *= 0.9;								break;
		case ChangeCount:			md->itsChangeCount++;										break;
		default:					break;
	}
	if (memcmp(&s, &md->itsSynthetic, sizeof(s)) != 0)
		SetSyntheticSettings(md, &s);
}

static uint8_t *Picture(ModelData *md, unsigned int aWidth, unsigned int aHeight, unsigned int aLevel, bool aDisplayP3Flag, unsigned int *aPictureWidth, unsigned int *aPictureHeight)
{
	uint8_t	*thePixels;

	SyntheticPictureSize(aWidth, aHeight, aLevel, aPictureWidth, aPictureHeight);
	thePixels = Memory(4 * (size_t) *aPictureWidth * *aPictureHeight);
	CHECK(MakeSyntheticPicture(md, aWidth, aHeight, aLevel, aDisplayP3Flag, thePixels, 4 * (size_t) *aPictureWidth) == NULL, "MakeSyntheticPicture() reports an error");
	return thePixels;
}

static void TestKeys(
	const char	*somePaths[3],	//	hyperbolic spaces, the last two with tiles of as many faces
	const char	*aFlatPath)
{
	ModelData			*md,
						*mdOther;
	Tile				theTile;
	Matrix				thePlacement,
						theMatrix;
	SyntheticPictureKey	theKey,
						theOtherKey,
						theKeys[3];
	SyntheticSettings	s;
	uint8_t				*thePicture,
						*theOther;
	unsigned int		theNumFaces[3],
						W,
						H,
						w,
						h,
						i,
						j,
						theNumShown	= 0;
	bool				theP3Flag,
						theSameFlag,
						theShownFlag;

	md = LoadSpace(somePaths[0], 1.0);
	if (md == NULL || ! ReadTile(md, &theTile)) { gFailures++; return; }
	PlaceObserver(&theTile, &thePlacement);

	for (i = 0; i < NUM_CHANGES; i++)
	{
		W			= KEY_WIDTH;
		H			= KEY_HEIGHT;
		theP3Flag	= false;
		SetBase(md, gChanges[i].itsBase, &thePlacement);
		GetSyntheticPictureKey(md, W, H, theP3Flag, &theKey);
		CHECK(SameSyntheticPicture(&theKey, &theKey), "a key differs from itself");
		thePicture = Picture(md, W, H, 0, theP3Flag, &w, &h);
		MakeChange(md, gChanges[i].itsChange, &W, &H, &theP3Flag);
		GetSyntheticPictureKey(md, W, H, theP3Flag, &theOtherKey);
		theOther		= Picture(md, W, H, 0, theP3Flag, &w, &h);
		theSameFlag		= SameSyntheticPicture(&theKey, &theOtherKey) && SameSyntheticPicture(&theOtherKey, &theKey);
		theShownFlag	= (W != KEY_WIDTH || H != KEY_HEIGHT || memcmp(thePicture, theOther, 4 * KEY_WIDTH * KEY_HEIGHT) != 0);
		CHECK(theShownFlag == gChanges[i].itShows, "%s %s the picture", gChanges[i].itsName, theShownFlag ? "changes" : "doesn't change");
		CHECK(theSameFlag == ! gChanges[i].itShows, "%s %s", gChanges[i].itsName, theSameFlag ? "asks for no new picture" : "asks for a new picture");
		theNumShown += theShownFlag;
		free(thePicture);
		free(theOther);
	}

	//	Another space, whose tile may get the same address and may have as many faces
	for (i = 0; i < 3; i++)
	{
		mdOther = LoadSpace(somePaths[i], 1.0);
		if (mdOther == NULL) { gFailures++; return; }
		SetBase(mdOther, BasePlain, &thePlacement);
		GetSyntheticPictureKey(mdOther, KEY_WIDTH, KEY_HEIGHT, false, &theKeys[i]);
		theNumFaces[i] = GetDirichletDomainFaces(mdOther->itsDirichletDomain, 0, NULL, NULL);
		ShutDownModelData(mdOther);
		free(mdOther);
		for (j = 0; j < i; j++)
			CHECK( ! SameSyntheticPicture(&theKeys[i], &theKeys[j]), "%s asks for no new picture after %s", SpaceName(somePaths[i]), SpaceName(somePaths[j]));
	}
	CHECK(theNumFaces[1] == theNumFaces[2], "the tiles of %s and %s have %u and %u faces, so this test can't tell whether the key goes by more than their number",
		SpaceName(somePaths[1]), SpaceName(somePaths[2]), theNumFaces[1], theNumFaces[2]);

	//	The program straightens the placement in every frame, which may change its last bits.
	for (i = 0; i < 200; i++)
	{
		PlaceObserver(&theTile, &thePlacement);
		SetBase(md, BasePlain, &thePlacement);
		GetSyntheticPictureKey(md, KEY_WIDTH, KEY_HEIGHT, false, &theKey);
		for (w = 0; w < 50; w++)
			FastGramSchmidt(&md->itsUserBodyPlacement, SpaceHyperbolic);
		GetSyntheticPictureKey(md, KEY_WIDTH, KEY_HEIGHT, false, &theOtherKey);
		CHECK(SameSyntheticPicture(&theKey, &theOtherKey), "straightening the placement asks for a new picture");
		//	but a turn by a twentieth of a pixel, in the narrowest view on a wide screen, does
		Turn(0.05 * (0.01 * PI / 180.0) / 4000.0, i % 3, &theMatrix);
		MatrixProduct(&theMatrix, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
		GetSyntheticPictureKey(md, KEY_WIDTH, KEY_HEIGHT, false, &theOtherKey);
		CHECK( ! SameSyntheticPicture(&theKey, &theOtherKey), "a turn of a twentieth of a pixel in the narrowest view asks for no new picture");
	}

	//	The program needs no steady stream of frames while the field rests, though the centerpiece would turn.
	SetCenterpiece(md, CenterpieceEarth);
	md->itsUserSpeed = 0.0;
	CHECK( ! SimulationWantsUpdates(md), "at rest, the synthetic field asks for frame after frame");
	md->itsUserSpeed = 0.01;
	CHECK(SimulationWantsUpdates(md), "in flight, the synthetic field asks for no new frames");
	md->itsUserSpeed = 0.0;
	s			= md->itsSynthetic;
	s.itsFlag	= false;
	SetSyntheticSettings(md, &s);
	CHECK(SimulationWantsUpdates(md), "without the synthetic field, the centerpiece doesn't turn");
	mdOther = LoadSpace(aFlatPath, 1.0);
	if (mdOther == NULL) { gFailures++; return; }
	s.itsFlag = true;
	SetSyntheticSettings(mdOther, &s);
	SetCenterpiece(mdOther, CenterpieceEarth);
	mdOther->itsUserSpeed = 0.0;
	CHECK(SimulationWantsUpdates(mdOther), "in a flat space, which has no synthetic field, the centerpiece doesn't turn");
	free(mdOther);	//	(the rest leaks;  the process ends soon)
	ShutDownModelData(md);
	free(md);
	printf("    %u changes of the view and the settings, of which %u show in the picture:  a new picture for these and for no others\n", (unsigned int) NUM_CHANGES, theNumShown);
}

static void TestSizes(const char *aPath)
{
	//	A smaller picture is the one that a smaller view of the same field would show, with a share of the budget.
	ModelData			*md;
	Tile				theTile;
	SyntheticSettings	s;
	SyntheticGalaxy		*theGalaxies;
	SyntheticReport		theReport,
						theOtherReport;
	unsigned int		theNumber,
						theShares[NUM_SYNTHETIC_LEVELS],
						theWidths[NUM_SYNTHETIC_LEVELS],
						L,
						w,
						h,
						i;
	uint8_t				*thePicture,
						*theOther;

	md = LoadSpace(aPath, 1.0);
	if (md == NULL || ! ReadTile(md, &theTile)) { gFailures++; return; }
	PlaceObserver(&theTile, &md->itsUserBodyPlacement);
	SetUpSyntheticSettings(&s);
	s.itsFlag = true;
	SetSyntheticSettings(md, &s);
	md->itsFieldOfView = 1.0;

	for (L = 0; L < NUM_SYNTHETIC_LEVELS; L++)
	{
		//	801 × 603 pixels, which no size divides:  the smaller picture has as many as it takes to cover the view.
		SyntheticPictureSize(801, 603, L, &w, &h);
		for (i = 1; (801 + i - 1) / i > w; i++)
			;
		CHECK(w == (801 + i - 1) / i && h == (603 + i - 1) / i && (L == 0) == (i == 1), "level %u of a view of 801 × 603 pixels has %u × %u", L, w, h);
		theWidths[L] = w;

		//	Which share of the budget does it take?  A half, or a half of a half, and so on.
		md->itsDenseBudget	= 256000;
		thePicture			= Picture(md, 801, 603, L, true, &w, &h);
		theReport			= md->itsSyntheticReport;
		theOther			= Memory(4 * (size_t) w * h);
		theShares[L]		= 0;
		for (i = 1; i <= 128 && theShares[L] == 0; i *= 2)
		{
			md->itsDenseBudget = 256000 / i;
			CHECK(MakeSyntheticPicture(md, w, h, 0, true, theOther, 4 * (size_t) w) == NULL, "MakeSyntheticPicture() reports an error");
			theOtherReport = md->itsSyntheticReport;
			if (theOtherReport.itsNumGalaxies == theReport.itsNumGalaxies && theOtherReport.itsMagnitudeCut == theReport.itsMagnitudeCut
			 && theOtherReport.itsBudgetCut == theReport.itsBudgetCut)
			{
				theShares[L] = i;
				CHECK(memcmp(thePicture, theOther, 4 * (size_t) w * h) == 0, "level %u isn't the picture of a view of %u × %u pixels with 1/%u of the budget", L, w, h, i);
			}
		}
		CHECK(theShares[L] > 0, "level %u shows %u galaxies, at no share of the budget", L, theReport.itsNumGalaxies);
		free(thePicture);
		free(theOther);
		CHECK(theReport.itsNumGalaxies > 0.86 * 256000 / (theShares[L] > 0 ? theShares[L] : 1), "level %u shows only %u galaxies", L, theReport.itsNumGalaxies);
		CHECK(L == 0 ? theShares[0] == 1 : (theShares[L] >= theShares[L - 1] && theWidths[L] <= theWidths[L - 1] && (theShares[L] > theShares[L - 1] || theWidths[L] < theWidths[L - 1])),
			"level %u is no less work than the one before", L);

		//	Every level may show 2,000 galaxies, or as many as the budget allows.
		md->itsDenseBudget = 2000;
		free(Picture(md, 801, 603, L, false, &w, &h));
		CHECK(md->itsSyntheticReport.itsNumGalaxies > 1600 && md->itsSyntheticReport.itsNumGalaxies <= 2000, "with a budget of 2,000, level %u shows %u galaxies", L, md->itsSyntheticReport.itsNumGalaxies);
		md->itsDenseBudget = 10000;
		free(Picture(md, 801, 603, L, false, &w, &h));
		CHECK(md->itsSyntheticReport.itsNumGalaxies > 1600, "with a budget of 10,000, level %u shows %u galaxies", L, md->itsSyntheticReport.itsNumGalaxies);
	}

	//	The largest budget is more than a picture may show, and the shares are of what it may.
	L = NUM_SYNTHETIC_LEVELS - 1;
	md->itsDenseBudget = 10000000;
	free(Picture(md, 801, 603, L, true, &w, &h));
	theReport = md->itsSyntheticReport;
	md->itsDenseBudget = MAX_SYNTHETIC_GALAXIES;
	free(Picture(md, 801, 603, L, true, &w, &h));
	theOtherReport = md->itsSyntheticReport;
	CHECK(theReport.itsNumGalaxies == theOtherReport.itsNumGalaxies && theReport.itsNumGalaxies < 1.01 * MAX_SYNTHETIC_GALAXIES / theShares[L],
		"the last level shows %u galaxies with a budget of 10,000,000 and %u with one of %u", theReport.itsNumGalaxies, theOtherReport.itsNumGalaxies, MAX_SYNTHETIC_GALAXIES);

	//	MakeSyntheticGalaxies() goes by the whole budget.
	md->itsDenseBudget = 10000;
	theGalaxies = Galaxies(md, 801, 603, &theNumber, &theReport);
	CHECK(theNumber > 8600 && theNumber <= 10000, "a budget of 10,000 gives %u galaxies", theNumber);
	FreeSyntheticGalaxies(&theGalaxies);

	printf("    the pictures of a view of 801 × 603 pixels, from the whole one to the smallest:");
	for (L = 0; L < NUM_SYNTHETIC_LEVELS; L++)
		printf("%s %u across with 1/%u of the budget", (L > 0 ? "," : ""), theWidths[L], theShares[L]);
	printf("\n");
	ShutDownModelData(md);
	free(md);
}

//	A pretended computer and its display, for the pacer
typedef struct
{
	SyntheticPacer		itsPacer;
	SyntheticPictureKey	itsKey;
	const double		*itsShares;				//	how long the pictures of each level take,
	double				itsWholeTime,			//		times this
						itsTime,
						itsLastDuration;
	unsigned int		itsNumPictures[NUM_SYNTHETIC_LEVELS];
	bool				itsAgainFlag;
} Computer;

static unsigned int NextFrame(Computer *aComputer)
{
	//	One refresh of the display, 60 a second:  asks the pacer, makes the picture, and waits for the next.
	unsigned int	theLevel	= NextSyntheticLevel(&aComputer->itsPacer, &aComputer->itsKey, aComputer->itsTime, &aComputer->itsAgainFlag);
	double			theStart	= aComputer->itsTime;

	if (theLevel != SYNTHETIC_KEEP_PICTURE)
	{
		CHECK(theLevel < NUM_SYNTHETIC_LEVELS, "the pacer asks for level %u", theLevel);
		if (theLevel >= NUM_SYNTHETIC_LEVELS)
			theLevel = 0;
		aComputer->itsLastDuration	= aComputer->itsWholeTime * aComputer->itsShares[theLevel] * Between(0.9, 1.1);
		aComputer->itsTime		   += aComputer->itsLastDuration;
		NoteSyntheticPicture(&aComputer->itsPacer, theLevel, theStart, aComputer->itsTime);
		aComputer->itsNumPictures[theLevel]++;
	}
	aComputer->itsTime = (floor(60.0 * aComputer->itsTime + 1.0e-6) + 1.0) / 60.0;
	return theLevel;
}

static void TestPacer(const char *aPath)
{
	static const double	theWholeTimes[]	= {0.002, 0.01, 0.028, 0.034, 0.05, 0.07, 0.1, 0.2, 0.5, 2.0},
						theShares[4][NUM_SYNTHETIC_LEVELS] =
						{
							{1.00, 0.45, 0.30, 0.22, 0.12, 0.08},	//	as the pacer expects
							{1.00, 0.40, 0.21, 0.14, 0.07, 0.04},	//	as measured in the widest views,
							{1.00, 0.46, 0.47, 0.47, 0.35, 0.26},	//		and in the narrowest
							{1.00, 0.90, 0.80, 0.70, 0.60, 0.05}	//	most unlike
						};
	ModelData			*md;
	Tile				theTile;
	Matrix				theTurn;
	Computer			c;
	SyntheticSettings	s;
	unsigned int		i,
						j,
						k,
						n,
						theLevel,
						theLastLevel,
						theNumSwitches,
						theMostSwitches	= 0,
						theBest,
						theFailures		= 0;
	double				theStop,
						theEnd,
						theLongestWait	= 0.0;

	md = LoadSpace(aPath, 1.0);
	if (md == NULL || ! ReadTile(md, &theTile)) { gFailures++; return; }
	PlaceObserver(&theTile, &md->itsUserBodyPlacement);
	SetUpSyntheticSettings(&s);
	s.itsFlag = true;
	SetSyntheticSettings(md, &s);
	Turn(0.001, 1, &theTurn);

	for (j = 0; j < 4; j++)
	{
		for (i = 0; i < sizeof(theWholeTimes) / sizeof(theWholeTimes[0]); i++)
		{
			const double	T = theWholeTimes[i];

			memset(&c, 0, sizeof(c));
			ResetSyntheticPacer(&c.itsPacer);
			c.itsShares		= theShares[j];
			c.itsWholeTime	= T;
			c.itsTime		= 1000.0 * Random();

			//	the largest pictures that take no longer than they may, or else the smallest
			for (theBest = 0; theBest < NUM_SYNTHETIC_LEVELS - 1 && 1.1 * T * theShares[j][theBest] > SYNTHETIC_LIMIT_TIME; theBest++)
				;

			//	The first picture is a whole one, and at rest it is the only one.
			GetSyntheticPictureKey(md, 1600, 1000, true, &c.itsKey);
			CHECK_FEW(theFailures, NextFrame(&c) == 0 && ! c.itsAgainFlag, "the first picture isn't whole, or not the last");
			for (k = 0; k < 100; k++)
				CHECK_FEW(theFailures, NextFrame(&c) == SYNTHETIC_KEEP_PICTURE && ! c.itsAgainFlag, "a view at rest gets another picture");

			//	The view turns for 20 seconds.
			theNumSwitches	= 0;
			theLastLevel	= NUM_SYNTHETIC_LEVELS;
			theStop			= c.itsTime + 20.0;
			for (n = 0; c.itsTime < theStop; n++)
			{
				MatrixProduct(&theTurn, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
				GetSyntheticPictureKey(md, 1600, 1000, true, &c.itsKey);
				theLevel = NextFrame(&c);
				CHECK_FEW(theFailures, theLevel != SYNTHETIC_KEEP_PICTURE, "a turning view gets no new picture");
				if (theLevel == SYNTHETIC_KEEP_PICTURE)
					break;
				CHECK_FEW(theFailures, c.itsAgainFlag == (theLevel > 0), "after a picture of level %u the pacer %s for another frame", theLevel, c.itsAgainFlag ? "asks" : "doesn't ask");
				theNumSwitches	+= (n > 0 && theLevel != theLastLevel);
				theLastLevel	 = theLevel;
			}
			theMostSwitches = (theNumSwitches > theMostSwitches ? theNumSwitches : theMostSwitches);
			//	A picture that takes too long is a rare try.  (The slowest computers can't do better than the last level.)
			for (theLevel = 0, k = 0; theLevel < theBest; theLevel++)
				k += c.itsNumPictures[theLevel];
			CHECK_FEW(theFailures, k <= 12, "a computer that takes %g s for a whole picture made %u slow ones of %u while the view turned", T, k, n);
			//	None is smaller than needed:  one size too small at most, or quick enough to be tried for only a moment.
			for (theLevel = theBest + 1, k = 0; theLevel < NUM_SYNTHETIC_LEVELS; theLevel++)
				if (T * theShares[j][theLevel - 1] < 0.9 * SYNTHETIC_QUICK_TIME)
					k += c.itsNumPictures[theLevel];
			CHECK_FEW(theFailures, k <= 200, "a computer that takes %g s for a whole picture made %u of %u smaller than it had to", T, k, n);
			CHECK_FEW(theFailures, theNumSwitches <= 14, "the pictures changed size %u times in 20 seconds", theNumSwitches);

			//	It stops.  The whole picture comes after the rest time, once.
			if (theLastLevel > 0)
			{
				theEnd = c.itsPacer.itsTime;
				for (k = 0; k < 1000 && c.itsAgainFlag; k++)
					if (NextFrame(&c) != SYNTHETIC_KEEP_PICTURE)
						break;
				CHECK_FEW(theFailures, c.itsPacer.itsLevel == 0, "a view that has stopped never gets its whole picture");
				theEnd = c.itsPacer.itsTime - c.itsLastDuration - theEnd;
				CHECK_FEW(theFailures, theEnd >= 0.2 - 1.0e-6 && theEnd < 0.2 + 2.1 / 60.0, "the whole picture begins %.3f s after the view has stopped", theEnd);
				theLongestWait = fmax(theLongestWait, theEnd);
			}
			for (k = 0; k < 100; k++)
				CHECK_FEW(theFailures, NextFrame(&c) == SYNTHETIC_KEEP_PICTURE && ! c.itsAgainFlag, "a view that has stopped gets more than one whole picture");

			//	One new setting:  the whole picture at once.
			s.itsFieldNumber = s.itsFieldNumber % 1000 + 1;
			SetSyntheticSettings(md, &s);
			GetSyntheticPictureKey(md, 1600, 1000, true, &c.itsKey);
			CHECK_FEW(theFailures, NextFrame(&c) == 0 && ! c.itsAgainFlag, "a new setting gets no whole picture");
			for (k = 0; k < 30; k++)
				CHECK_FEW(theFailures, NextFrame(&c) == SYNTHETIC_KEEP_PICTURE && ! c.itsAgainFlag, "a new setting gets a second picture");

			//	A slider that moves in every frame:  one whole picture, and then those of a moving view.
			memset(c.itsNumPictures, 0, sizeof(c.itsNumPictures));
			for (k = 0; k < 60; k++)
			{
				s.itsSizeFactor = 1.0 + 0.01 * k;
				SetSyntheticSettings(md, &s);
				GetSyntheticPictureKey(md, 1600, 1000, true, &c.itsKey);
				CHECK_FEW(theFailures, NextFrame(&c) != SYNTHETIC_KEEP_PICTURE, "a new size factor gets no new picture");
			}
			if (1.1 * T > SYNTHETIC_LIMIT_TIME)
				CHECK_FEW(theFailures, c.itsNumPictures[0] == 1, "a moving slider gets %u whole pictures of %g s", c.itsNumPictures[0], T);
			for (k = 0; k < 1000 && c.itsAgainFlag; k++)
				(void) NextFrame(&c);
			CHECK_FEW(theFailures, c.itsPacer.itsLevel == 0 && ! c.itsAgainFlag, "a slider that has stopped gets no whole picture");

			//	The computer's clock is set back by an hour while a smaller picture shows.
			MatrixProduct(&theTurn, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
			GetSyntheticPictureKey(md, 1600, 1000, true, &c.itsKey);
			(void) NextFrame(&c);
			c.itsTime -= 3600.0;
			for (k = 0; k < 100 && c.itsAgainFlag; k++)
				(void) NextFrame(&c);
			CHECK_FEW(theFailures, c.itsPacer.itsLevel == 0 && ! c.itsAgainFlag, "after the clock was set back, the whole picture doesn't come");
		}
	}
	printf("    40 pretended computers, a whole picture taking from 0.002 to 2 s:  while the view turned for 20 s the size of the pictures\n"
		   "    changed %u times at most, and the whole picture began %.2f s at most after the view had stopped\n", theMostSwitches, theLongestWait);
	ShutDownModelData(md);
	free(md);
}


//	------------------------------------------------------------------
//	A picture to look at
//	------------------------------------------------------------------

static bool DrawPicture(const char *aSpace, const char *aPicture, int aNumSettings, char **someSettings)
{
	//	No test.  Draws the field with any settings:  for support/synthetic/fit-picture.py, which compares it with the
	//	published picture, and for looking at.  "-" for aPicture writes none.  "light=<file>" writes the light itself, as the
	//	tone curve gets it but without the sky and the bands' weights:  red, green and blue of each pixel, 32-bit floating point numbers.
	SyntheticSettings	s;
	SyntheticReport		theReport;
	SyntheticGalaxy		*theGalaxies	= NULL;
	ModelData			*md;
	const char			*theLightFile	= NULL;
	unsigned int		theNumber		= 0,
						W,
						H,
						b;
	size_t				k;
	double				theWidth		= 1000.0,
						theHeight		= 1000.0,
						theView			= 0.0517,		//	degrees along the longer side, here as wide as the published picture
						theStart		= 0.0,			//	1 for the values measured nearby
						theRadius		= 0.0,			//	megaparsecs;  0 for the matched one
						theRule			= -1.0,
						theBlur			= -1.0,
						theSky			= -1.0,
						theField		= 1.0,
						theLaw			= 0.0,			//	1 for the metric's
						theBudget		= 100000.0,
						theColors		= 0.0,			//	1 for the redshift colors
						theBackground	= 0.0,			//	1 for a light one
						theP3			= 0.0;
	struct
	{
		const char	*itsName;
		double		*itsValue;
	}					theNames[] =
						{
							{"start",		&theStart},		//	first:  it sets all the others
							{"width",		&theWidth},				{"height",		&theHeight},			{"view",		&theView},
							{"R",			&theRadius},			{"rule",		&theRule},				{"law",			&theLaw},
							{"depth",		&s.itsMagnitudeLimit},	{"redshift",	&s.itsRedshiftLimit},	{"faint",		&s.itsFaintEnd},
							{"number",		&s.itsNumberFactor},	{"size",		&s.itsSizeFactor},		{"young",		&s.itsYoungShare},
							{"exposure",	&s.itsExposure},		{"stretch",		&s.itsStretch},			{"blur",		&theBlur},
							{"sky",			&theSky},				{"field",		&theField},				{"budget",		&theBudget},
							{"colors",		&theColors},			{"background",	&theBackground},		{"p3",			&theP3}
						};
	const unsigned int	theNumNames		= sizeof(theNames) / sizeof(theNames[0]);
	uint8_t				*thePixels;
	FILE				*theFile;
	int					i;
	bool				theAnswer		= false;

	SetUpSyntheticSettings(&s);
	for (k = 0; k < theNumNames; k++)
	{
		for (i = 0; i < aNumSettings; i++)
		{
			size_t	n = strlen(theNames[k].itsName);

			if (strncmp(someSettings[i], theNames[k].itsName, n) == 0 && someSettings[i][n] == '=')
				*theNames[k].itsValue = atof(someSettings[i] + n + 1);
			else if (k == 0 && strncmp(someSettings[i], "light=", 6) == 0)
				theLightFile = someSettings[i] + 6;
		}
		if (k == 0)
			StartSyntheticSettings(&s, theStart == 1.0 ? SyntheticStartMeasured : SyntheticStartClosest);
	}
	for (i = 0; i < aNumSettings; i++)
	{
		for (k = 0; k < theNumNames; k++)
			if (strncmp(someSettings[i], theNames[k].itsName, strlen(theNames[k].itsName)) == 0 && someSettings[i][strlen(theNames[k].itsName)] == '=')
				break;
		if (k == theNumNames && strncmp(someSettings[i], "light=", 6) != 0)
		{
			printf("no setting is called that:  %s\n", someSettings[i]);
			return false;
		}
	}
	s.itsFlag			= true;
	s.itsFieldNumber	= (unsigned int) theField;
	if (theRadius > 0.0)
	{
		s.itsRadiusChoice	= SyntheticRadiusCustom;
		s.itsCustomRadius	= theRadius;
	}
	if (theRule >= 0.0)
		s.itsDensityRule	= (theRule == 1.0 ? SyntheticThroughTiles : SyntheticThroughSpace);
	if (theBlur >= 0.0)
		s.itsBlurFlag		= (theBlur == 1.0);
	if (theSky >= 0.0)
		s.itsSkyFlag		= (theSky == 1.0);

	md = LoadSpace(aSpace, 1.5);
	if (md == NULL)
		return false;
	SetSyntheticSettings(md, &s);
	md->itsFieldOfView			= theView;
	md->itsDenseBudget			= (unsigned int) theBudget;
	md->itsDepthCuesAvailable	= true;
	md->itsLightBackgroundFlag	= (theBackground == 1.0);
	if (theColors == 1.0)
	{
		md->itsRedshiftColoring	= RedshiftColoringSpectrum;
		md->itsRedshiftRange	= 6.0;
	}
	if (theLaw == 1.0)
		md->itsDistanceLaw = DistanceLawDeSitterMetric;
	W = (unsigned int) fmin(16384.0, fmax(1.0, theWidth));
	H = (unsigned int) fmin(16384.0, fmax(1.0, theHeight));

	thePixels = Memory(4 * (size_t) W * H);
	if (MakeSyntheticGalaxies(md, W, H, &theGalaxies, &theNumber, &theReport) == NULL)
	{
		theAnswer = true;
		DrawSyntheticGalaxies(md, W, H, theGalaxies, theNumber, theP3 == 1.0, thePixels, 4 * W, NULL);
		printf("R = %.1f megaparsecs;  %.1f galaxies expected in the Ultra Deep Field, median redshift %.3f;  %u in this view, to magnitude %.2f%s\n",
			SyntheticRadius(md), SyntheticCountInUltraDeepField(md), SyntheticMedianRedshift(md),
			theReport.itsNumGalaxies, theReport.itsMagnitudeCut, theReport.itsBudgetCut ? " (the budget's cut)" : "");
		if (strcmp(aPicture, "-") != 0)
		{
			theFile = fopen(aPicture, "wb");
			if (theFile != NULL)
			{
				fprintf(theFile, "P6\n%u %u\n255\n", W, H);
				for (k = 0; k < (size_t) W * H; k++)
					fwrite(&thePixels[4 * k], 1, 3, theFile);
			}
			theAnswer = (theFile != NULL && fclose(theFile) == 0);
		}
		if (theLightFile != NULL && theAnswer)
		{
			float	*theLight = DrawLight(md, W, H, theGalaxies, theNumber);

			for (k = 0; k < (size_t) W * H; k++)
				for (b = 0; b < NUM_BANDS; b++)
					theLight[3 * k + b] /= gOwnBandWeights[b];
			theFile		= fopen(theLightFile, "wb");
			theAnswer	= (theFile != NULL && fwrite(theLight, 3 * sizeof(float), (size_t) W * H, theFile) == (size_t) W * H);
			theAnswer	= (theFile != NULL && fclose(theFile) == 0 && theAnswer);
			free(theLight);
		}
		if ( ! theAnswer )
			printf("a file could not be written\n");
	}
	else
		printf("the program could not make the picture\n");
	free(thePixels);
	FreeSyntheticGalaxies(&theGalaxies);
	free(md);
	return theAnswer;
}


//	------------------------------------------------------------------

static int Finish(void)
{
	printf("%s (%u checks, %u failures)\n", gFailures == 0 ? "ALL PASSED" : "FAILED", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}

int main(int argc, char **argv)
{
	int	i;

	if (argc == 4 && strcmp(argv[1], "model") == 0)
	{
		TestModel(argv[2], (unsigned int) atoi(argv[3]));
		return Finish();
	}
	if (argc == 5 && strcmp(argv[1], "settings") == 0)
	{
		TestSettings(argv[2], argv[3], argv[4]);
		return Finish();
	}
	if (argc >= 6 && strcmp(argv[1], "images") == 0)
	{
		for (i = 2; i + 3 < argc; i += 4)
			TestImages(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), atof(argv[i + 3]));
		return Finish();
	}
	if (argc == 6 && strcmp(argv[1], "numbers") == 0)
	{
		const char	*theSpaces[3] = {argv[2], argv[3], argv[4]};

		TestNumbers(theSpaces, (unsigned int) atoi(argv[5]));
		return Finish();
	}
	if (argc == 3 && strcmp(argv[1], "edges") == 0)
	{
		TestEdges(argv[2]);
		return Finish();
	}
	if (argc == 4 && strcmp(argv[1], "draw") == 0)
	{
		TestDrawing(argv[2], (unsigned int) atoi(argv[3]));
		return Finish();
	}
	if (argc == 6 && strcmp(argv[1], "pictures") == 0)
	{
		const char	*theSpaces[3] = {argv[2], argv[3], argv[4]};

		TestKeys(theSpaces, argv[5]);
		TestSizes(argv[2]);
		TestPacer(argv[2]);
		return Finish();
	}
	if (argc >= 4 && strcmp(argv[1], "picture") == 0)
		return (DrawPicture(argv[2], argv[3], argc - 4, &argv[4]) ? 0 : 1);
	printf("usage:	test-synthetic model <hyperbolic space.gen> <number of settings>\n"
		   "		test-synthetic settings <hyperbolic.gen> <flat.gen> <spherical.gen>\n"
		   "		test-synthetic images <space.gen> <build radius> <R> <greatest redshift> ...\n"
		   "		test-synthetic numbers <Hyperbolic First.gen> <Mirrored Dodecahedron.gen> <Seifert Weber R.gen> <fields>\n"
		   "		test-synthetic edges <hyperbolic space.gen>\n"
		   "		test-synthetic draw <hyperbolic space.gen> <galaxies to measure>\n"
		   "		test-synthetic pictures <hyperbolic space.gen> <Mirrored Dodecahedron.gen> <Seifert Weber R.gen> <flat.gen>\n"
		   "		test-synthetic picture <space.gen> <out.ppm> [<setting>=<value> ...]\n");
	return 2;
}
