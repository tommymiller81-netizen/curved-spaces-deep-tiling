//	test-gpu-reversed-depth.cpp
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.1).  See "Read Me - Tests.txt".
//
//	Tests of the reversed depth of hyperbolic spaces (see "The reversed depth" in
//	CurvedSpacesGPUFunctions.metal), which keeps the images in the right order however far
//	the tiling reaches.  The program's real GPU source (converted by support/gpu/metal2cpp.py,
//	compiled with support/gpu/metal_shim.h) runs here on the CPU in single precision, on the
//	matrices of telescope tilings that the program's real C code builds down narrow fields of
//	view (BuildTelescopeTiling()), converted as the renderer converts them
//	(ConvertTileViewMatrixToSIMD()).
//
//	(a)	Each point of a tile is drawn by the usual depth (the plain matrix, uniforms'
//		itsReversedDepth 0) and by the reversed depth (the sheared matrix, itsReversedDepth
//		1/(n - 1)).  The position on the screen, x, y and the clip w, must be the same to the
//		bit, and so must the vertex's x, y and z in the observer's coordinates;  its w, which the
//		depth cues use, may differ only by rounding.  The reversed depth must agree with
//		(w - z) / ((n - 1) z) worked out in long double precision from the same double-precision
//		matrices, and lie between 0 and 1.
//	(b)	For pairs of points on one line of sight inside the view, the nearer in one tile and the
//		farther in another, Delta = 1, 0.1, 0.01 and 0.001 apart, the reversed depth must put the
//		nearer in front (the greater depth) at every distance the tiling reaches, whenever their
//		exact depths differ by more than RESOLVABLE (a millionth of the depth, some 16 steps of
//		a float).  Closer pairs are counted:  no depth of 32 bits that the GPU can interpolate
//		tells them apart, because along a line of sight at the angle theta from the view's
//		center the depth is (theta^2 / 2 + 2 e^(-2d)) / (n - 1) to first order, so far away its
//		change with d sits in its last digits at the edges of the view.  (With "Draw deeper as
//		the view narrows" the program keeps theta^2 e^(2d) about the same in every view, so
//		what is resolvable at the far edge of the narrowest view is about what it is at 90 degrees.)
//		The usual depth (the less) is run on the same points, and must get some of them wrong far
//		away, as it did before version 6.3.1, or the test would not test the problem.
//		Which point of a pair is in front is the word of their exact depths.  Where long double is
//		only double, as on Apple's own processors, the construction may swap a pair too close to
//		resolve far away (see below), and those pairs are counted;  elsewhere it must not swap any.
//	(c)	The same for point sources (CurvedSpacesPointVertexFunction).
//	(d)	The de Sitter view's own instances, whose depth comes from their place U in the
//		proper geometry:  objects on one line of sight, out to the depth that the program draws
//		in the field of view (6 + ln(90 degrees / the field), as "Draw deeper as the view
//		narrows" keeps the number of tiles), must be in the right order with the reversed depth
//		when resolvable, as in (b), and the old form of their w - z, |U| - U.z, which loses its
//		digits near the horizon in a narrow field of view, is counted too.
//
//	usage:	test-gpu-reversed-depth <space.gen> <build radius> <cone depth> <cone half-angle in radians>
//				[<space.gen> <build radius> <cone depth> <cone half-angle> ...]
#include <cfloat>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <algorithm>
#include <string>
#include "gpu_bridge.h"
#include "CurvedSpacesGPUFunctions.inc"	//	the GPU source as support/gpu/metal2cpp.py converts it (run-tests.sh puts it on the path);
										//	after the standard headers, because metal_shim.h defines "constant" and "device" as macros

typedef long double LD;

#define RESOLVABLE	1.0e-6	//	exact depths that differ by more than this share of the depth must be in order

static unsigned long long	gChecks = 0, gFailures = 0;
static void Fail(const char *aWhat, double aValue, double anExpected)
{
	gFailures++;
	if (gFailures <= 30)
		printf("    FAILED:  %s:  %.9g (expected %.9g)\n", aWhat, aValue, anExpected);
}
static void CheckTrue(const char *aWhat, bool aCondition, double aValue = 0.0, double anExpected = 0.0)
{
	gChecks++;
	if ( ! aCondition )
		Fail(aWhat, aValue, anExpected);
}
static bool SameBits(float a, float b)
{
	uint32_t	x, y;

	memcpy(&x, &a, 4);
	memcpy(&y, &b, 4);
	return x == y;
}

static uint64_t gState = 0x2545F4914F6CDD1Dull;
static uint64_t Next()
{
	gState ^= gState << 13;
	gState ^= gState >> 7;
	gState ^= gState << 17;
	return gState;
}
static double Unit()					{ return (double)(Next() >> 11) * (1.0 / 9007199254740992.0); }
static double Range(double a, double b)	{ return a + (b - a) * Unit(); }


//	The GPU functions' inputs

static CurvedSpacesUniformData			gUniforms;
static double							gProjection[4][4];	//	acts on row vectors
static float4x4							gIdentity;
static const float4						gNoMeshVertices[12] = {};	//	version 6.3.10:  a mesh for the fade of objects you are inside, never read here (no draw has GPU_FADE_SQUARES)
static const float4						gNoDotLight[2] = {};	//	version 6.3.9:  the steady dots' light tables, never read here (no draw has a light model)
static std::vector<ObjectVarietyData>	gVariety(GPU_SCATTER_POOL_SIZE);
static double							gReversedDepthFactor;	//	1/(n - 1)

static void SetPipeline()
{
	gFogAndClipBoxType		= ShaderHyperbolicFogBoxFull;
	gUseCubeMap				= false;
	gShapeOfSpaceFigure		= 0;
	gIrregularGalaxyValue	= false;
	gIrregularGalaxy		= false;
	gUsePlainTexture		= true;
	gEllipticalGalaxyValue	= false;
	gEllipticalGalaxy		= false;
	gUsePlainTextureSample	= true;
}

static void SetUniforms(double aFieldOfView, bool aReversedFlag)	//	aFieldOfView in degrees
{
	float	theGPUMatrix[16];

	memset(&gUniforms, 0, sizeof(gUniforms));
	//	FieldOfViewZoomFactor() (CurvedSpacesProjection.c), as the renderer passes it on
	BridgeProjection(1000.0, 800.0, 1.0 / tan(0.5 * aFieldOfView * M_PI / 180.0), 3, gProjection, theGPUMatrix);
	memcpy(&gUniforms.itsProjectionMatrixForBoxFull, theGPUMatrix, sizeof(theGPUMatrix));
	gUniforms.itsPointSizePx		= 3.0f;
	gUniforms.itsFogInverseLength	= 0.25f;
	gUniforms.itsBrightness			= 1.3f;
	gUniforms.itsDimmingFlag		= 1.0f;
	gUniforms.itsDimmingReference	= 0.5f;
	gUniforms.itsRedshiftLogScale	= (float)(1.0 / log(1.0 + 10.0));
	gUniforms.itsRedshiftColoring	= 1.0f;
	gUniforms.itsCurvature			= -1.0f;
	gUniforms.itsDistanceLaw		= 0.0f;
	gUniforms.itsReversedDepth		= (aReversedFlag ? (float) gReversedDepthFactor : 0.0f);
}

static ObjectPlacementData Placement(uint aDeSitterFlags)
{
	ObjectPlacementData	p;

	memset(&p, 0, sizeof(p));
	p.itsLuminosity	= 0.8f;
	p.itsDeSitter	= aDeSitterFlags;
	return p;
}

static VertexOutput RunVertex(const float4x4 &aMatrix, const ObjectPlacementData &p, float4 aPosition)
{
	VertexInput	in;
	uint		theSeed = 0u;
	uint2		theFill = uint2{0u, 0u};

	in.pos = aPosition;
	in.tex = mk_float3(0.5f, 0.5f, 0.0f);
	in.col = mk_float4(1.0f);
	return CurvedSpacesVertexFunction(in, &aMatrix, gUniforms, &gIdentity, &theSeed, p, &theFill, gVariety.data(), gNoDotLight, gNoMeshVertices, 0u, 0u);
}

static PointVertexOutput RunPoint(const float4x4 &aMatrix, const ObjectPlacementData &p, float4 aPosition)
{
	uint	theSeed = 0u;
	uint2	theFill = uint2{0u, 0u};

	return CurvedSpacesPointVertexFunction(&aPosition, &aMatrix, gUniforms, &theSeed, p, &theFill, gVariety.data(), 0u, 0u);
}

static float4x4 GPUMatrix(const float m[16])
{
	float4x4 r;
	memcpy(&r, m, 16 * sizeof(float));
	return r;
}


//	Long double arithmetic on the tile matrices (which act on row vectors)

static void RowTimes(const LD v[4], const double M[4][4], LD r[4])
{
	for (int j = 0; j < 4; j++)
		r[j] = v[0] * M[0][j] + v[1] * M[1][j] + v[2] * M[2][j] + v[3] * M[3][j];
}

static bool Invert(const double M[4][4], LD I[4][4])
{
	//	Gauss-Jordan elimination with partial pivoting, in long double
	LD	A[4][8];

	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 8; j++)
			A[i][j] = (j < 4 ? (LD) M[i][j] : (j - 4 == i ? 1.0L : 0.0L));
	for (int c = 0; c < 4; c++)
	{
		int	p = c;
		for (int r = c + 1; r < 4; r++)
			if (fabsl(A[r][c]) > fabsl(A[p][c]))
				p = r;
		if (A[p][c] == 0.0L)
			return false;
		for (int j = 0; j < 8; j++)
			std::swap(A[c][j], A[p][j]);
		LD	theFactor = 1.0L / A[c][c];
		for (int j = 0; j < 8; j++)
			A[c][j] *= theFactor;
		for (int r = 0; r < 4; r++)
			if (r != c && A[r][c] != 0.0L)
			{
				LD	f = A[r][c];
				for (int j = 0; j < 8; j++)
					A[r][j] -= f * A[c][j];
			}
	}
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++)
			I[i][j] = A[i][4 + j];
	return true;
}

//	The reversed depth (w - z) / ((n - 1) z) of the point P (in its tile's coordinates) that the
//	tile-view matrix M draws, with w - z taken from M's columns w - z as the renderer's sheared
//	matrix has them, so that nothing cancels but what must.
static LD ReferenceDepth(const LD P[4], const double M[4][4], LD *aDistance)
{
	LD	theWMinusZ	= 0.0L,
		theZ		= 0.0L,
		theW		= 0.0L,
		theXY		= 0.0L,
		x = 0.0L, y = 0.0L;

	for (int i = 0; i < 4; i++)
	{
		theWMinusZ	+= P[i] * ((LD) M[i][3] - (LD) M[i][2]);
		theZ		+= P[i] * (LD) M[i][2];
		theW		+= P[i] * (LD) M[i][3];
		x			+= P[i] * (LD) M[i][0];
		y			+= P[i] * (LD) M[i][1];
	}
	theXY = x * x + y * y;
	if (aDistance != NULL)	//	the distance of (x, y, z, w) taken to the hyperboloid
		*aDistance = asinhl(sqrtl(theXY + theZ * theZ) / sqrtl(fmaxl(theW * theW - theXY - theZ * theZ, 1.0e-300L)));
	return theWMinusZ / ((1.0L / (LD) gReversedDepthFactor) * theZ);
}


//	(a), (b), (c):  the tiles of a telescope tiling

#define MAX_TILES	400000

struct Stats
{
	unsigned long long	itsPairs			= 0,
						itsReversedWrong	= 0,
						itsUsualWrong		= 0,
						itsUsualWrongFar	= 0,	//	of those, beyond d = 6
						itsPointPairs		= 0,
						itsPointReversedWrong	= 0,
						itsPointUsualWrong		= 0,
						itsUnresolvable		= 0,	//	pairs whose exact depths differ by RESOLVABLE or less
						itsUnresolvableWrong	= 0,
						itsSwapped			= 0;	//	pairs the construction put in the other order (only where long double is double)
	double				itsWorstDepthError	= 0.0,	//	relative, GPU against long double
						itsWorstViewW		= 0.0,	//	relative difference of the vertex's w, reversed against usual
						itsFarthest			= 0.0;
	unsigned long long	itsWrongByBand[8]	= {0};	//	usual depth's wrong orders by distance band of 2, from 0
	unsigned long long	itsPairsByBand[8]	= {0};
};

struct Drawn
{
	float	itsReversed,	//	z/w of the reversed depth, as the GPU's depth test sees it
			itsUsual;		//	z/w of the usual depth
};

//	Runs one point of one tile both ways, makes the checks of (a), and gives both depths.
static Drawn DrawPoint(const float4x4 &aPlain, const float4x4 &aSheared, const double M[4][4],
	const float aPosition[4], double aFieldOfView, Stats &s, bool aPointFlag)
{
	Drawn	theResult;
	float4	P = mk_float4(aPosition[0], aPosition[1], aPosition[2], aPosition[3]);
	LD		Q[4] = {aPosition[0], aPosition[1], aPosition[2], aPosition[3]},
			theReference;

	theReference = ReferenceDepth(Q, M, NULL);

	if ( ! aPointFlag )
	{
		SetUniforms(aFieldOfView, false);
		VertexOutput	u = RunVertex(aPlain, Placement(0u), P);
		SetUniforms(aFieldOfView, true);
		VertexOutput	r = RunVertex(aSheared, Placement(0u), P);

		CheckTrue("(a) x on the screen, the same bits", SameBits(u.position.x, r.position.x), r.position.x, u.position.x);
		CheckTrue("(a) y on the screen, the same bits", SameBits(u.position.y, r.position.y), r.position.y, u.position.y);
		CheckTrue("(a) the clip w, the same bits", SameBits(u.position.w, r.position.w), r.position.w, u.position.w);
		CheckTrue("(a) the vertex's x, the same bits", SameBits(u.viewPosition.x, r.viewPosition.x), r.viewPosition.x, u.viewPosition.x);
		CheckTrue("(a) the vertex's y, the same bits", SameBits(u.viewPosition.y, r.viewPosition.y), r.viewPosition.y, u.viewPosition.y);
		CheckTrue("(a) the vertex's z, the same bits", SameBits(u.viewPosition.z, r.viewPosition.z), r.viewPosition.z, u.viewPosition.z);
		double	theViewW = fabs((double) r.viewPosition.w / (double) u.viewPosition.w - 1.0);
		if (theViewW > s.itsWorstViewW)
			s.itsWorstViewW = theViewW;
		//	The w that the depth cues use comes back as (w - z) + z, rounded once more, through
		//	the tile's point (some 1.2e-6 at worst in the Seifert-Weber space, whose tiles are the
		//	largest):  the distance acosh(w) moves by that much, a millionth, at most.
		CheckTrue("(a) the vertex's w, to within rounding", theViewW <= 4.0e-6, theViewW, 4.0e-6);
		CheckTrue("(a) the depth cue, to within half precision",
			fabs((double)(float) r.depthCue - (double)(float) u.depthCue) <= 2.0e-3 * fmax(1.0, fabs((double)(float) u.depthCue)),
			(double)(float) r.depthCue, (double)(float) u.depthCue);
		CheckTrue("(a) the redshift, to within half precision",
			fabs((double)(float) r.redshift - (double)(float) u.redshift) <= 2.0e-3,
			(double)(float) r.redshift, (double)(float) u.redshift);

		theResult.itsUsual		= u.position.z / u.position.w;
		theResult.itsReversed	= r.position.z / r.position.w;
	}
	else
	{
		SetUniforms(aFieldOfView, false);
		PointVertexOutput	u = RunPoint(aPlain, Placement(0u), P);
		SetUniforms(aFieldOfView, true);
		PointVertexOutput	r = RunPoint(aSheared, Placement(0u), P);

		CheckTrue("(c) a point's x on the screen, the same bits", SameBits(u.position.x, r.position.x), r.position.x, u.position.x);
		CheckTrue("(c) a point's y on the screen, the same bits", SameBits(u.position.y, r.position.y), r.position.y, u.position.y);
		CheckTrue("(c) a point's clip w, the same bits", SameBits(u.position.w, r.position.w), r.position.w, u.position.w);
		CheckTrue("(c) a point's size, the same bits", SameBits(u.pointSize, r.pointSize), r.pointSize, u.pointSize);

		theResult.itsUsual		= u.position.z / u.position.w;
		theResult.itsReversed	= r.position.z / r.position.w;
	}

	double	theError = fabs((double) theResult.itsReversed / (double) theReference - 1.0);
	if (theError > s.itsWorstDepthError)
		s.itsWorstDepthError = theError;
	CheckTrue("(a) the reversed depth, against long double", theError <= 2.0e-5, theResult.itsReversed, (double) theReference);
	CheckTrue("(a) the reversed depth, from 0 to 1", theResult.itsReversed >= 0.0f && theResult.itsReversed <= 1.0f, theResult.itsReversed, 0.5);

	return theResult;
}

static void TestTelescope(const char *aPath, double aBuildRadius, double aConeDepth, double aHalfAngle)
{
	static double	theTiles[MAX_TILES][4][4];
	std::vector<float4x4>	thePlain, theSheared;
	std::vector<double>		theDistances;
	const char		*theName = strrchr(aPath, '/') != NULL ? strrchr(aPath, '/') + 1 : aPath;
	double			theFieldOfView = 2.0 * aHalfAngle * 180.0 / M_PI / sqrt(1.0 + 0.8 * 0.8),	//	the cone holds the view's corners
					theDeltas[4] = {1.0, 0.1, 0.01, 0.001};
	Stats			s;
	int				theNumTiles,
					theSeed;

	for (theSeed = 0; theSeed < 2; theSeed++)
	{
		theNumTiles = BridgeTelescopeTileViews(aPath, aBuildRadius, 0x9E3779B97F4A7C15ull * (theSeed + 1),
							aConeDepth, aHalfAngle, theTiles, MAX_TILES);
		CheckTrue("the telescope tiling was built", theNumTiles > 0, theNumTiles, 1);
		if (theNumTiles <= 0)
			return;
		CheckTrue("the telescope tiling fits the test", theNumTiles < MAX_TILES, theNumTiles, MAX_TILES);

		thePlain.resize(theNumTiles);
		theSheared.resize(theNumTiles);
		theDistances.resize(theNumTiles);
		for (int k = 0; k < theNumTiles; k++)
		{
			float	m[16];

			BridgeTileViewToGPU(theTiles[k], 0, m);
			thePlain[k] = GPUMatrix(m);
			BridgeTileViewToGPU(theTiles[k], 1, m);
			theSheared[k] = GPUMatrix(m);
			theDistances[k] = acosh(fmax(theTiles[k][3][3], 1.0));
			if (theDistances[k] > s.itsFarthest)
				s.itsFarthest = theDistances[k];
		}

		//	Up to 2,500 tiles B, spread over the distances;  in each, a point near the center,
		//	and on its line of sight a nearer point Delta closer, in the tile whose center is nearest it.
		int	theStep = (theNumTiles + 2499) / 2500;
		for (int b = (int)(Next() % (uint64_t) theStep); b < theNumTiles; b += theStep)
		{
			LD		theFar[4],
					theFarView[4],
					theLength,
					theDistance,
					theDirection[3];
			float	theFarFloat[4];
			double	theRadius = Range(0.0, 0.3),
					c = Range(-1.0, 1.0),
					a = Range(0.0, 2.0 * M_PI),
					sn = sqrt(1.0 - c * c);

			//	the farther point, in tile B's own coordinates
			theFarFloat[0] = (float)(sinh(theRadius) * sn * cos(a));
			theFarFloat[1] = (float)(sinh(theRadius) * sn * sin(a));
			theFarFloat[2] = (float)(sinh(theRadius) * c);
			theFarFloat[3] = (float) cosh(theRadius);
			for (int i = 0; i < 4; i++)
				theFar[i] = theFarFloat[i];
			RowTimes(theFar, theTiles[b], theFarView);
			theLength = sqrtl(theFarView[0] * theFarView[0] + theFarView[1] * theFarView[1] + theFarView[2] * theFarView[2]);
			if ( ! (theFarView[2] > 0.0L && theLength > 0.0L) )
				continue;	//	not in front of the observer
			for (int i = 0; i < 3; i++)
				theDirection[i] = theFarView[i] / theLength;
			if (theDirection[2] < cosl((LD) aHalfAngle))
				continue;	//	outside the cone, and the view (the tiles about the observer reach out of it)
			theDistance = asinhl(theLength / sqrtl(fmaxl(theFarView[3] * theFarView[3] - theLength * theLength, 1.0e-300L)));

			Drawn	theFarDrawn		 = DrawPoint(thePlain[b], theSheared[b], theTiles[b], theFarFloat, theFieldOfView, s, false),
					theFarPointDrawn = DrawPoint(thePlain[b], theSheared[b], theTiles[b], theFarFloat, theFieldOfView, s, true);

			for (double theDelta : theDeltas)
			{
				LD		theNear[4],
						theNearView[4],
						theInverse[4][4],
						theBest = 1.0e300L,
						theNearDistance = theDistance - (LD) theDelta;
				float	theNearFloat[4];
				int		a2 = -1;

				if (theNearDistance < 0.3L)
					continue;
				for (int i = 0; i < 3; i++)
					theNearView[i] = sinhl(theNearDistance) * theDirection[i];
				theNearView[3] = coshl(theNearDistance);

				//	the tile whose center is nearest the nearer point
				for (int k = 0; k < theNumTiles; k++)
				{
					LD	theCosh = (LD) theTiles[k][3][3] * theNearView[3]
								- (LD) theTiles[k][3][0] * theNearView[0]
								- (LD) theTiles[k][3][1] * theNearView[1]
								- (LD) theTiles[k][3][2] * theNearView[2];
					if (theCosh < theBest)
					{
						theBest	= theCosh;
						a2		= k;
					}
				}
				if (a2 < 0 || ! Invert(theTiles[a2], theInverse))
					continue;
				for (int j = 0; j < 4; j++)
				{
					theNear[j] = 0.0L;
					for (int i = 0; i < 4; i++)
						theNear[j] += theNearView[i] * theInverse[i][j];
					theNearFloat[j] = (float) theNear[j];
				}

				LD	thePoint[4] = {theNearFloat[0], theNearFloat[1], theNearFloat[2], theNearFloat[3]},
					theNearRef,
					theFarRef,
					theUnused;
				theNearRef	= ReferenceDepth(thePoint, theTiles[a2], &theUnused);
				theFarRef	= ReferenceDepth(theFar, theTiles[b], &theUnused);

				//	Which of the two is nearer is the exact depths' word.  Where long double is longer
				//	than double, as on Intel's processors, the construction must agree with it.  Where it
				//	is only double, as on Apple's own processors, the nearer point, placed through view
				//	coordinates and an inverse whose rounding reaches some 2^-52 e^(2d), can land a few
				//	hundred-thousandths off its line of sight far away (d = 13.5 in the narrowest view),
				//	enough to swap two points Delta = 0.001 apart near the edge of the view, whose exact
				//	depths differ there by less than RESOLVABLE;  those pairs are counted, and the
				//	reference depths, which nothing in them cancels, still say which is in front.
				bool	theSwapped = ! (theNearRef > theFarRef);
				if (LDBL_MANT_DIG > DBL_MANT_DIG)
					CheckTrue("(b) the nearer point has the greater depth, in long double", ! theSwapped,
						(double) theNearRef, (double) theFarRef);
				else
				if (theSwapped)
					s.itsSwapped++;

				Drawn	theNearDrawn		= DrawPoint(thePlain[a2], theSheared[a2], theTiles[a2], theNearFloat, theFieldOfView, s, false),
						theNearPointDrawn	= DrawPoint(thePlain[a2], theSheared[a2], theTiles[a2], theNearFloat, theFieldOfView, s, true);
				const Drawn	&theFront		= (theSwapped ? theFarDrawn : theNearDrawn),	//	the nearer by the exact depths
							&theBack		= (theSwapped ? theNearDrawn : theFarDrawn),
							&theFrontPoint	= (theSwapped ? theFarPointDrawn : theNearPointDrawn),
							&theBackPoint	= (theSwapped ? theNearPointDrawn : theFarPointDrawn);
				LD		theFrontRef	= (theSwapped ? theFarRef : theNearRef),
						theBackRef	= (theSwapped ? theNearRef : theFarRef);
				int		theBand = std::min(7, (int)(theDistance / 2.0L));

				bool	theResolvable = (theFrontRef - theBackRef > (LD) RESOLVABLE * theBackRef);

				s.itsPairs++;
				s.itsPairsByBand[theBand]++;
				if ( ! theResolvable )
				{
					s.itsUnresolvable++;
					if ( ! (theFront.itsReversed > theBack.itsReversed) )
						s.itsUnresolvableWrong++;
				}
				else
				if ( ! (theFront.itsReversed > theBack.itsReversed) )	//	the depth test Greater
				{
					s.itsReversedWrong++;
					char	theWhat[160];
					snprintf(theWhat, sizeof(theWhat), "(b) %s:  the nearer point in front with the reversed depth, at d = %.3f, Delta = %g",
						theName, (double) theDistance, theDelta);
					CheckTrue(theWhat, false, theFront.itsReversed, theBack.itsReversed);
				}
				else
					gChecks++;
				if ( ! (theFront.itsUsual < theBack.itsUsual) )			//	the depth test Less
				{
					s.itsUsualWrong++;
					s.itsWrongByBand[theBand]++;
					if (theDistance > 6.0L)
						s.itsUsualWrongFar++;
				}

				s.itsPointPairs++;
				if ( ! theResolvable )
					;	//	counted above
				else
				if ( ! (theFrontPoint.itsReversed > theBackPoint.itsReversed) )
				{
					s.itsPointReversedWrong++;
					CheckTrue("(c) the nearer point source in front with the reversed depth", false,
						theFrontPoint.itsReversed, theBackPoint.itsReversed);
				}
				else
					gChecks++;
				if ( ! (theFrontPoint.itsUsual < theBackPoint.itsUsual) )
					s.itsPointUsualWrong++;
			}
		}
	}

	printf("%s:  telescope tilings to %.2f, half-angle %.5f rad (field of view %.4f deg), %d tiles in the last;  farthest tile %.2f\n",
		theName, aConeDepth, aHalfAngle, theFieldOfView, theNumTiles, s.itsFarthest);
	printf("    (a) worst reversed depth against long double:  %.2e (relative);  worst vertex w against the usual:  %.2e\n",
		s.itsWorstDepthError, s.itsWorstViewW);
	printf("    (b) %llu pairs on one line of sight:  the reversed depth wrong %llu times, the usual depth %llu (%llu beyond d = 6)\n",
		s.itsPairs, s.itsReversedWrong, s.itsUsualWrong, s.itsUsualWrongFar);
	printf("        %llu pairs closer than a millionth of the depth (Delta 0.001 far away at the edge of the view), of which the reversed depth puts %llu in the wrong order\n",
		s.itsUnresolvable, s.itsUnresolvableWrong);
	if (LDBL_MANT_DIG <= DBL_MANT_DIG)
		printf("        long double is only double here:  %llu pairs that the construction put in the other order, taken in the exact depths' order\n",
			s.itsSwapped);
	printf("        the usual depth wrong, by distance:");
	for (int k = 0; k < 8; k++)
		if (s.itsPairsByBand[k] > 0)
			printf("  %d-%s %llu/%llu", 2 * k, k == 7 ? "" : std::to_string(2 * k + 2).c_str(), s.itsWrongByBand[k], s.itsPairsByBand[k]);
	printf("\n");
	printf("    (c) %llu pairs of point sources:  the reversed depth wrong %llu times, the usual depth %llu\n",
		s.itsPointPairs, s.itsPointReversedWrong, s.itsPointUsualWrong);

	CheckTrue("(b) pairs were tested beyond d = 8", s.itsPairsByBand[4] + s.itsPairsByBand[5] + s.itsPairsByBand[6] + s.itsPairsByBand[7] > 0, 0.0, 1.0);
	if (s.itsFarthest > 8.0)
		CheckTrue("(b) the usual depth gets some far pairs wrong (or the test would not test the problem)",
			s.itsUsualWrongFar > 0, (double) s.itsUsualWrongFar, 1.0);
}


//	(d)	The de Sitter view's own instances

//	An object's matrix in the optical geometry:  at distance d along the unit vector u,
//	with the frame (a, b, u) (acting on row vectors).
static void MakeOptical(LD d, const LD a[3], const LD b[3], const LD u[3], double M[4][4])
{
	for (int j = 0; j < 3; j++)
	{
		M[0][j] = (double) a[j];
		M[1][j] = (double) b[j];
		M[2][j] = (double)(coshl(d) * u[j]);
		M[3][j] = (double)(sinhl(d) * u[j]);
	}
	M[0][3] = 0.0;
	M[1][3] = 0.0;
	M[2][3] = (double) sinhl(d);
	M[3][3] = (double) coshl(d);
}

static void TestDeSitter(double aFieldOfView)
{
	const double	theDeltas[2] = {0.5, 0.05},
					theDepth = 6.0 + log(90.0 / aFieldOfView);	//	as "Draw deeper as the view narrows" draws
	unsigned long long	thePairs = 0, theWrong = 0, theOldWrong = 0, theOldWrongFar = 0, theUnresolvable = 0;
	double			theWorst = 0.0;
	ObjectPlacementData	p = Placement(GPU_DE_SITTER_PROPER_SIZE);

	SetUniforms(aFieldOfView, true);
	for (int theRay = 0; theRay < 400; theRay++)
	{
		//	a direction inside the view, and a frame about it
		double	theAngle	= Range(0.0, 0.45 * aFieldOfView * M_PI / 180.0),
				theTurn		= Range(0.0, 2.0 * M_PI);
		LD		u[3] = {sinl(theAngle) * cosl(theTurn), sinl(theAngle) * sinl(theTurn), cosl(theAngle)},
				a[3], b[3], theLength;

		//	a = (0, 1, 0) × u, normalized;  b = u × a
		a[0] = u[2];  a[1] = 0.0L;  a[2] = -u[0];
		theLength = sqrtl(a[0] * a[0] + a[2] * a[2]);
		a[0] /= theLength;  a[2] /= theLength;
		b[0] = u[1] * a[2] - u[2] * a[1];
		b[1] = u[2] * a[0] - u[0] * a[2];
		b[2] = u[0] * a[1] - u[1] * a[0];

		for (double d = 0.5; d < theDepth; d += Range(0.05, 0.6))
			for (double theDelta : theDeltas)
			{
				double	theOptical[2][4][4],
						theProper[2][4][4];
				float	theProperGPU[2][16],
						theOpticalGPU[2][16],
						theDrawn[2],
						theOld[2];
				LD		theRef[2];

				for (int k = 0; k < 2; k++)
				{
					MakeOptical((LD)(d + k * theDelta), a, b, u, theOptical[k]);
					BridgeProperPlacement(theOptical[k], theProper[k], theProperGPU[k], theOpticalGPU[k]);

					VertexOutput	o = RunVertex(GPUMatrix(theProperGPU[k]), p, mk_float4(0.0f, 0.0f, 0.0f, 1.0f));
					float4			U = o.viewPosition;	//	for these objects, the place in the proper geometry
					float			theNorm = std::sqrt(U.x * U.x + U.y * U.y + U.z * U.z + U.w * U.w);

					theDrawn[k]	= o.position.z / o.position.w;
					theOld[k]	= (float) gReversedDepthFactor * (theNorm - U.z) / U.z;	//	|U| - U.z, as version 6.3.1 first had it

					//	the center's place U in long double:  the proper placement's last row
					LD	V[4] = {theProper[k][3][0], theProper[k][3][1], theProper[k][3][2], theProper[k][3][3]},
						N = sqrtl(V[0] * V[0] + V[1] * V[1] + V[2] * V[2] + V[3] * V[3]);
					theRef[k] = ((V[0] * V[0] + V[1] * V[1] + V[3] * V[3]) / (N + V[2])) / ((1.0L / (LD) gReversedDepthFactor) * V[2]);

					double	theError = fabs((double) theDrawn[k] / (double) theRef[k] - 1.0);
					if (theError > theWorst)
						theWorst = theError;
					CheckTrue("(d) a de Sitter object's reversed depth, against long double", theError <= 1.0e-4, theDrawn[k], (double) theRef[k]);
				}

				thePairs++;
				CheckTrue("(d) the nearer object has the greater depth, in long double", theRef[0] > theRef[1], (double) theRef[0], (double) theRef[1]);
				if ( ! (theRef[0] - theRef[1] > (LD) RESOLVABLE * theRef[1]) )
					theUnresolvable++;
				else
				if ( ! (theDrawn[0] > theDrawn[1]) )
				{
					theWrong++;
					char	theWhat[120];
					snprintf(theWhat, sizeof(theWhat), "(d) the nearer de Sitter object in front, at d = %.3f, Delta = %g", d, theDelta);
					CheckTrue(theWhat, false, theDrawn[0], theDrawn[1]);
				}
				else
					gChecks++;
				if ( ! (theOld[0] > theOld[1]) )
				{
					theOldWrong++;
					if (d > 8.0)
						theOldWrongFar++;
				}
			}
	}

	printf("de Sitter view, field of view %.4f deg:  %llu pairs of objects on one line of sight out to d = %.1f;  wrong %llu times, "
		"%llu closer than a millionth (with |U| - U.z:  %llu wrong, %llu beyond d = 8);  worst depth against long double %.2e\n",
		aFieldOfView, thePairs, theDepth, theWrong, theUnresolvable, theOldWrong, theOldWrongFar, theWorst);
	if (aFieldOfView < 0.1)
		CheckTrue("(d) |U| - U.z gets some far pairs wrong in a narrow view (or the test would not test the problem)",
			theOldWrongFar > 0, (double) theOldWrongFar, 1.0);
}


int main(int argc, char **argv)
{
	if (argc < 5 || (argc - 1) % 4 != 0)
	{
		fprintf(stderr, "usage:  %s <space.gen> <build radius> <cone depth> <cone half-angle> ...\n", argv[0]);
		return 2;
	}

	memset(&gIdentity, 0, sizeof(gIdentity));
	gIdentity[0].x = gIdentity[1].y = gIdentity[2].z = gIdentity[3].w = 1.0f;
	memset(gVariety.data(), 0, gVariety.size() * sizeof(ObjectVarietyData));
	gReversedDepthFactor = BridgeReversedDepthFactor();	//	1/(n - 1), n being the near plane's w/z (W_NEAR_CLIP)
	CheckTrue("1/(n - 1) is the reciprocal of a whole number above 1",
		gReversedDepthFactor > 0.0 && gReversedDepthFactor < 1.0 && fabs(1.0 / gReversedDepthFactor - round(1.0 / gReversedDepthFactor)) < 1.0e-9,
		gReversedDepthFactor, 1.0 / 511.0);
	printf("The reversed depth's factor 1/(n - 1) = 1/%.0f\n", 1.0 / gReversedDepthFactor);
	SetPipeline();

	for (int i = 1; i + 3 < argc; i += 4)
		TestTelescope(argv[i], atof(argv[i + 1]), atof(argv[i + 2]), atof(argv[i + 3]));
	TestDeSitter(0.0177);
	TestDeSitter(30.0);

	printf("%llu checks, %llu failures\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
