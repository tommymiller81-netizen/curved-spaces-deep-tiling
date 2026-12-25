//	test-gpu-dots.cpp
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.9).  See "Read Me - Tests.txt".
//
//	Tests of the steady dots (see "The steady dots" in CurvedSpacesGPUFunctions.metal and
//	GPU_DOT_LIGHT_NONE in CurvedSpacesGPUDefinitions.h).  The program's real GPU source (converted by
//	support/gpu/metal2cpp.py, compiled with support/gpu/metal_shim.h) runs here on the CPU in single
//	precision, in hyperbolic, flat and spherical space, against what the test works out in double precision.
//	The observer looks along +z from (0, 0, 0, 1) with a field of view of 90 degrees across an image of
//	1000 by 800 pixels.  The draws carry GPU_PLACEMENT_OBJECTS, as the renderer's draws of a placement's
//	objects do (the only draws with dots), so that neither the mesh nor the dot takes the inverse-square factor.
//	Each object sits at the center of its tile, its own axes s Q e_i (Q a rotation,
//	s its size), the tile drawn by a matrix that takes that center a distance d from the observer, at an
//	angle from the view's center.
//
//	(a)	The dot's shape (DotSolidShape()):  G's rows, the image's radius on the screen, N (its length,
//		and its direction, along the line of sight towards the observer), 1/D and the depth slope b,
//		against the derivatives of the projection of the object's own points near its center (finite
//		differences, in double precision) and the observer's place in the object's own units.
//	(b)	The program's own light table (CurvedSpacesDotLight.h) as the GPU reads it:  each kind's light
//		from random directions, sizes and distances against its light worked out in double precision
//		from the table's entries as GPU_DOT_LIGHT_NONE lays them out.  (make-dot-light.py checks the
//		entries themselves against the light of the program's own meshes and images.)
//	(c)	Perspective, end to end:  white objects whose light the test works out itself, a flat square
//		(GPU_DOT_LIGHT_FLAT), a cube with each face cut in four (GPU_DOT_LIGHT_FACES) and a sphere of 320 faces
//		(GPU_DOT_LIGHT_GRID, its grid fitted as make-dot-light.py fits Earth's), the light that the GPU gives each against
//		the area of its image on the screen, the sum of its faces' images, each a polygon whose corners
//		the test projects in double precision.  First on the line of sight, where the model's only
//		approximation is its own (see GPU_DOT_LARGEST_KAPPA), from far off to 1/D = 6;  then as the dots
//		are drawn, images from 0.05 to 2 pixels in radius anywhere in the view, in hyperbolic space with
//		1/D up to 6 (an object 6 times its usual size).  The errors are given by 1/D, up to 1, 2, 3 and 6,
//		and the square's by |b|, up to 1 and 2.
//	(d)	The handover:  the mesh's share of the light (in its depth cue) and the dot's add up to the whole
//		at every radius, the dot taking none at GPU_DOT_START_RADIUS_PX and above, and all of it at
//		GPU_DOT_FULL_RADIUS_PX and below, where the mesh is left out;  for the test's cube, and for Weeks'
//		galaxy from the program's table, whose dot hands over at its light's radius and is centered on its
//		light's center.  Each dot's σ, and its quad's corners GPU_DOT_REACH σ from its center on the screen.
//	(e)	The dot's fragments (CurvedSpacesDotFragmentFunction()):  their light summed over the pixels
//		is the dot's light, within 0.4% wherever the dot's center is in its pixel, and their alpha is 0
//		on a black background, so that dots add.
//	(f)	The depth point lies the object's reach from its center towards the observer, and the dot's depth
//		is that of the mesh's vertex there, with the usual depth and with the reversed depth of hyperbolic spaces.
//	(g)	Faint dots:  drawn by their chance p and 1/p times brighter, so that their light is right on
//		average, and the four corners of a dot always together.
//	(h)	The glows (GPU_DOT_LIGHT_GLOWS), the elliptical galaxy's, the quasar's and the galaxy cluster's:
//		GPU_DOT_KING_LIGHT against the King profile's light in closed form and from EllipticalGalaxyGlow(),
//		and the glow's σ per radius;  then glows 0.5 to 3.6 pixels in radius, round or flattened, at an
//		object's center or away from it, against the light of their mesh, the program's own fragment function
//		integrated over the disk's image (whose size the test takes from the mesh's own vertices, projected in
//		double precision):  on a black background the dot has w times the mesh's light, alpha 0, and the mesh
//		the rest;  on a white one the dot has w times the mesh's color and alpha, and the darkening of the two
//		adds up to the mesh's alone;  the handover at GPU_DOT_GLOW_START_RADIUS_PX and GPU_DOT_GLOW_FULL_RADIUS_PX,
//		the dot's σ and its 16-gon GPU_DOT_REACH σ out.  Last the quasar's three glows faint, which share its
//		center:  each drawn by its chance and 1/p times brighter, and nested (see DotRandom()).
//	(i)	Each kind's own axes and radius (DotFrameAndRadius() in CurvedSpacesOptions.c, which the renderer passes on):
//		the rows of the object's turn, scaled as the renderer scales its mesh, and the radius of its farthest point.
//
//	usage:	test-gpu-dots
#include <cfloat>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <algorithm>
#include "gpu_bridge.h"
#include "CurvedSpacesGPUFunctions.inc"	//	the GPU source as support/gpu/metal2cpp.py converts it (run-tests.sh puts it on the path);
										//	after the standard headers, because metal_shim.h defines "constant" and "device" as macros
#include "CurvedSpacesDotLight.h"		//	the light table, which run-tests.sh finds in "Source - common/C code"

static unsigned long long	gChecks = 0, gFailures = 0;
static void Fail(const char *aWhat, double aValue, double anExpected)
{
	gFailures++;
	if (gFailures <= 40)
		printf("    FAILED:  %s:  %.9g (expected %.9g)\n", aWhat, aValue, anExpected);
}
static void CheckTrue(const char *aWhat, bool aCondition, double aValue = 0.0, double anExpected = 0.0)
{
	gChecks++;
	if ( ! aCondition )
		Fail(aWhat, aValue, anExpected);
}
static double RelativeError(double a, double b)
{
	return fabs(a - b) / std::max(fabs(b), 1e-300);
}
static void CheckClose(const char *aWhat, double aValue, double anExpected, double aTolerance, double *aWorst = nullptr)
{
	double	e = RelativeError(aValue, anExpected);

	if (aWorst != nullptr && e > *aWorst)
		*aWorst = e;
	CheckTrue(aWhat, e <= aTolerance, aValue, anExpected);
}

static uint64_t gState = 0x9E3779B97F4A7C15ull;
static uint64_t Next()
{
	gState ^= gState << 13;
	gState ^= gState >> 7;
	gState ^= gState << 17;
	return gState;
}
static double Unit()						{ return (double)(Next() >> 11) * (1.0 / 9007199254740992.0); }
static double Range(double a, double b)		{ return a + (b - a) * Unit(); }
static double LogRange(double a, double b)	{ return exp(Range(log(a), log(b))); }


//	Geometry in double precision:  4-vectors (x, y, z, w) and matrices acting on column vectors,
//	as the GPU functions take them.  k is the curvature:  -1 hyperbolic, 0 flat, +1 spherical.

struct V4 { double x, y, z, w; };
struct M4 { double m[4][4]; };

static M4 Identity()
{
	M4	r;
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++)
			r.m[i][j] = (i == j ? 1.0 : 0.0);
	return r;
}
static M4 Mul(const M4 &a, const M4 &b)
{
	M4	r;
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++)
			r.m[i][j] = a.m[i][0] * b.m[0][j] + a.m[i][1] * b.m[1][j] + a.m[i][2] * b.m[2][j] + a.m[i][3] * b.m[3][j];
	return r;
}
static V4 Apply(const M4 &a, const V4 &p)
{
	const double	v[4] = {p.x, p.y, p.z, p.w};
	double			r[4];
	for (int i = 0; i < 4; i++)
		r[i] = a.m[i][0] * v[0] + a.m[i][1] * v[1] + a.m[i][2] * v[2] + a.m[i][3] * v[3];
	return V4{r[0], r[1], r[2], r[3]};
}
static M4 TranslateZ(int k, double d)	//	takes (0, 0, 0, 1) a distance d along +z
{
	M4	r = Identity();
	if (k < 0)		{ r.m[2][2] = cosh(d);	r.m[2][3] = sinh(d);	r.m[3][2] = sinh(d);	r.m[3][3] = cosh(d);	}
	else if (k > 0)	{ r.m[2][2] = cos(d);	r.m[2][3] = sin(d);		r.m[3][2] = -sin(d);	r.m[3][3] = cos(d);		}
	else			{ r.m[2][3] = d;	}
	return r;
}
static M4 Rotate(int anAxis, double anAngle)	//	about the x (0), y (1) or z (2) axis
{
	M4	r = Identity();
	int	a = (anAxis + 1) % 3,
		b = (anAxis + 2) % 3;
	r.m[a][a] = cos(anAngle);	r.m[a][b] = -sin(anAngle);
	r.m[b][a] = sin(anAngle);	r.m[b][b] = cos(anAngle);
	return r;
}
static M4 RandomRotation()
{
	//	a rotation chosen evenly from all rotations (about z, then a tilt whose cosine is even, then about z)
	return Mul(Rotate(2, Range(0.0, 2.0 * M_PI)), Mul(Rotate(0, acos(Range(-1.0, 1.0))), Rotate(2, Range(0.0, 2.0 * M_PI))));
}
static float4x4 ToGPU(const M4 &a)
{
	float4x4	r;
	for (int j = 0; j < 4; j++)
		r.columns[j] = mk_float4((float) a.m[0][j], (float) a.m[1][j], (float) a.m[2][j], (float) a.m[3][j]);
	return r;
}


//	The GPU functions' inputs

static CurvedSpacesUniformData			gUniforms;
static double							gProjection[4][4];	//	acts on row vectors
static float4x4							gIdentity;
static std::vector<ObjectVarietyData>	gVariety(GPU_SCATTER_POOL_SIZE);
static std::vector<float4>				gTable;				//	the program's own light table
static const float4						gNoMeshVertices[12] = {};	//	version 6.3.10:  never read here (no draw has GPU_FADE_SQUARES)
static const double						gHalfWidth = 500.0, gHalfHeight = 400.0;

static void SetSpace(int k, bool aReversedFlag = false)
{
	float	theGPUMatrix[16];

	gFogAndClipBoxType		= (k < 0 ? ShaderHyperbolicFogBoxFull : k > 0 ? ShaderSphericalFogBoxFull : ShaderEuclideanFogBoxFull);
	gUseCubeMap				= false;
	gShapeOfSpaceFigure		= 0;
	gIrregularGalaxyValue	= false;
	gIrregularGalaxy		= false;
	gUsePlainTexture		= true;
	gEllipticalGalaxyValue	= false;
	gEllipticalGalaxy		= false;
	gUsePlainTextureSample	= true;
	gDotModeValue			= false;
	gDotMode				= false;

	memset(&gUniforms, 0, sizeof(gUniforms));
	BridgeProjection(2.0 * gHalfWidth, 2.0 * gHalfHeight, 1.0, (k < 0 ? 3 : k > 0 ? 1 : 2), gProjection, theGPUMatrix);	//	90 degrees across
	memcpy(&gUniforms.itsProjectionMatrixForBoxFull, theGPUMatrix, sizeof(theGPUMatrix));
	gUniforms.itsPointSizePx		= 3.0f;
	gUniforms.itsFogInverseLength	= 0.25f;
	gUniforms.itsBrightness			= 1.3f;
	gUniforms.itsDimmingFlag		= 0.0f;
	gUniforms.itsDimmingReference	= 0.5f;
	gUniforms.itsRedshiftLogScale	= (float)(1.0 / log(1.0 + 10.0));
	gUniforms.itsRedshiftColoring	= 0.0f;		//	no redshift's color:  the dot's light is the image's
	gUniforms.itsCurvature			= (float) k;
	gUniforms.itsDistanceLaw		= 0.0f;
	gUniforms.itsReversedDepth		= (aReversedFlag ? (float) BridgeReversedDepthFactor() : 0.0f);
	gUniforms.itsImageWidthPx		= (float)(2.0 * gHalfWidth);
	gUniforms.itsImageHeightPx		= (float)(2.0 * gHalfHeight);
	gUniforms.itsDotLeastPeak		= 0.0f;
	gUniforms.itsLightBackground	= 0.0f;
}
static void SetDotMode(bool aFlag)
{
	gDotModeValue	= aFlag;
	gDotMode		= aFlag;
}

//	A point's place on the screen, in pixels from its center, as the GPU's projection puts it, in double precision.
static bool Screen(const M4 &aTileToView, const V4 &p, double *x, double *y, double *aClipW = nullptr)
{
	V4		v = Apply(aTileToView, p);
	double	c[4],
			r[4] = {v.x, v.y, v.z, v.w};
	for (int j = 0; j < 4; j++)
		c[j] = r[0] * gProjection[0][j] + r[1] * gProjection[1][j] + r[2] * gProjection[2][j] + r[3] * gProjection[3][j];
	if (aClipW != nullptr)
		*aClipW = c[3];
	if ( ! (c[3] > 0.0) )
		return false;
	*x = gHalfWidth  * c[0] / c[3];
	*y = gHalfHeight * c[1] / c[3];
	return true;
}

//	The area on the screen of the polygon whose corners are the points p (in the tile's coordinates),
//	or -1 if a corner isn't in front of the observer.
static double ImageArea(const M4 &aTileToView, const std::vector<V4> &p)
{
	std::vector<double>	x(p.size()), y(p.size());
	double				a = 0.0;
	for (size_t i = 0; i < p.size(); i++)
		if ( ! Screen(aTileToView, p[i], &x[i], &y[i]) )
			return -1.0;
	for (size_t i = 0; i < p.size(); i++)
		a += x[i] * y[(i + 1) % p.size()] - x[(i + 1) % p.size()] * y[i];
	return 0.5 * fabs(a);
}


//	An object placed for a test:  at the center of its tile (0, 0, 0, 1), its own axes s Q e_i.

struct Object
{
	int		k;
	M4		tileToView,		//	takes the object's tile to the observer's coordinates
			turn;			//	Q
	double	size,			//	s
			distance,		//	from the observer to its center
			offAxis;		//	the angle of its center from the view's center
};

static M4 TileToView(int k, double aDistance, double anOffAxis, double anAzimuth)
{
	return Mul(Rotate(2, anAzimuth), Mul(Rotate(0, anOffAxis), TranslateZ(k, aDistance)));
}
static Object Place(int k, double aDistance, double anOffAxis, double aSize)
{
	Object	o;

	o.k				= k;
	o.distance		= aDistance;
	o.offAxis		= anOffAxis;
	o.size			= aSize;
	o.turn			= RandomRotation();
	o.tileToView	= TileToView(k, aDistance, anOffAxis, Range(0.0, 2.0 * M_PI));
	return o;
}
static V4 OwnPoint(const Object &o, double u0, double u1, double u2)	//	the object's point at its own (u0, u1, u2)
{
	double	s = o.size;
	return V4{	s * (o.turn.m[0][0] * u0 + o.turn.m[0][1] * u1 + o.turn.m[0][2] * u2),
				s * (o.turn.m[1][0] * u0 + o.turn.m[1][1] * u1 + o.turn.m[1][2] * u2),
				s * (o.turn.m[2][0] * u0 + o.turn.m[2][1] * u1 + o.turn.m[2][2] * u2),
				1.0};
}
static float3 OwnAxis(const Object &o, int i)	//	s Q e_i, as the placement's itsDotFrame holds it
{
	return mk_float3((float)(o.size * o.turn.m[0][i]), (float)(o.size * o.turn.m[1][i]), (float)(o.size * o.turn.m[2][i]));
}
static float Reach(const Object &o, float aRadius)	//	as CurvedSpacesVertexFunction() works it out
{
	float	theReach = 0.0f;
	for (int i = 0; i < 3; i++)
		theReach = std::max(theReach, length(OwnAxis(o, i)));
	return 1.01f * aRadius * theReach;
}
static DotShapeData Shape(const Object &o, double aRadius)
{
	return DotSolidShape(mk_float4(0.0f, 0.0f, 0.0f, 1.0f),
						 mk_float4(OwnAxis(o, 0), 0.0f), mk_float4(OwnAxis(o, 1), 0.0f), mk_float4(OwnAxis(o, 2), 0.0f),
						 (float) aRadius, Reach(o, (float) aRadius), ToGPU(o.tileToView), gUniforms.itsProjectionMatrixForBoxFull,
						 mk_float2((float) gHalfWidth, (float) gHalfHeight), (float) o.k);
}
//	The observer's place in the object's own units, in the projective model of its tile (Klein's model,
//	flat space, or the gnomonic model) centered on the object:  e = Q^T (E.xyz / E.w) / s.
static void ObserverInOwnUnits(const Object &o, double e[3])
{
	double	A[4][5], E[4], x[3];

	//	E, the observer in the tile's coordinates:  the tile-to-view matrix times E is (0, 0, 0, 1)
	for (int i = 0; i < 4; i++)
	{
		for (int j = 0; j < 4; j++)
			A[i][j] = o.tileToView.m[i][j];
		A[i][4] = (i == 3 ? 1.0 : 0.0);
	}
	for (int c = 0; c < 4; c++)
	{
		int	p = c;
		for (int r = c + 1; r < 4; r++)
			if (fabs(A[r][c]) > fabs(A[p][c]))
				p = r;
		for (int j = 0; j < 5; j++)
			std::swap(A[c][j], A[p][j]);
		for (int r = 0; r < 4; r++)
			if (r != c)
			{
				double	f = A[r][c] / A[c][c];
				for (int j = 0; j < 5; j++)
					A[r][j] -= f * A[c][j];
			}
	}
	for (int i = 0; i < 4; i++)
		E[i] = A[i][4] / A[i][i];
	for (int i = 0; i < 3; i++)
		x[i] = E[i] / E[3];
	for (int i = 0; i < 3; i++)
		e[i] = (o.turn.m[0][i] * x[0] + o.turn.m[1][i] * x[1] + o.turn.m[2][i] * x[2]) / o.size;
}
//	An object placed as above, its size chosen so that the image of its light radius aRadius has the radius aRadiusPx
//	(which G's linearity in s makes exact).
static Object PlaceByRadius(int k, double aDistance, double anOffAxis, double aRadius, double aRadiusPx)
{
	Object	o = Place(k, aDistance, anOffAxis, 1.0);
	o.size = aRadiusPx / Shape(o, aRadius).itsRadiusPx;
	return o;
}


//	(a)	The dot's shape

static void TestShape()
{
	const char	*theNames[3] = {"hyperbolic", "flat", "spherical"};

	printf("(a) the dot's shape against the projection's derivatives\n");
	for (int k = -1; k <= 1; k++)
	{
		double	theWorstRows = 0.0, theWorstRadius = 0.0, theWorstN = 0.0, theWorstAngle = 0.0,
				theWorstKappa = 0.0, theWorstSlope = 0.0, theWorstFar = 0.0;
		int		theCount = 0;

		SetSpace(k);
		for (int t = 0; t < 400; t++)
		{
			double	d = (k < 0 ? LogRange(0.25, 13.5) : k > 0 ? Range(0.2, 1.4) : LogRange(0.25, 300.0));
			Object	o = Place(k, d, Range(0.0, 0.6), LogRange(0.01, 3.0));
			double	J[2][3], h = 1.0e-4;

			//	J:  the screen's pixels per unit along the object's own axes, by central differences
			for (int i = 0; i < 3; i++)
			{
				double	u[3] = {0.0, 0.0, 0.0}, x1, y1, x0, y0;
				u[i] = h;
				Screen(o.tileToView, OwnPoint(o, u[0], u[1], u[2]), &x1, &y1);
				Screen(o.tileToView, OwnPoint(o, -u[0], -u[1], -u[2]), &x0, &y0);
				J[0][i] = (x1 - x0) / (2.0 * h);
				J[1][i] = (y1 - y0) / (2.0 * h);
			}
			DotShapeData	theShape = Shape(o, 0.1);
			double			gx[3] = {theShape.itsRowX.x, theShape.itsRowX.y, theShape.itsRowX.z},
							gy[3] = {theShape.itsRowY.x, theShape.itsRowY.y, theShape.itsRowY.z},
							theRowError = 0.0, theRowSize = 0.0;
			for (int i = 0; i < 3; i++)
			{
				theRowError	= std::max(theRowError, std::max(fabs(gx[i] - J[0][i]), fabs(gy[i] - J[1][i])));
				theRowSize	= std::max(theRowSize, std::max(fabs(J[0][i]), fabs(J[1][i])));
			}
			theWorstRows = std::max(theWorstRows, theRowError / theRowSize);
			if (d > 10.0)
				theWorstFar = std::max(theWorstFar, theRowError / theRowSize);
			CheckTrue("G's rows", theRowError <= 2.0e-5 * theRowSize, theRowError / theRowSize, 0.0);

			//	N:  the cross product of J's rows, along the line of sight (to which J is blind) towards the observer
			double	N[3] = {	J[0][1] * J[1][2] - J[0][2] * J[1][1],
								J[0][2] * J[1][0] - J[0][0] * J[1][2],
								J[0][0] * J[1][1] - J[0][1] * J[1][0]},
					e[3];
			ObserverInOwnUnits(o, e);
			double	theLength		= sqrt(N[0] * N[0] + N[1] * N[1] + N[2] * N[2]),
					theEye			= sqrt(e[0] * e[0] + e[1] * e[1] + e[2] * e[2]),
					a[3]			= {theShape.itsAxis.x, theShape.itsAxis.y, theShape.itsAxis.z},
					theGPULength	= sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]),
					theAngle		= acos(std::min((a[0] * e[0] + a[1] * e[1] + a[2] * e[2]) / (theGPULength * theEye), 1.0));
			CheckClose("N's length", theGPULength, theLength, 4.0e-5, &theWorstN);
			theWorstAngle = std::max(theWorstAngle, theAngle);
			CheckTrue("N along the line of sight, towards the observer", theAngle < 2.0e-4, theAngle, 0.0);

			//	the radius:  0.1 times J's largest singular value
			double	a11 = J[0][0] * J[0][0] + J[0][1] * J[0][1] + J[0][2] * J[0][2],
					a12 = J[0][0] * J[1][0] + J[0][1] * J[1][1] + J[0][2] * J[1][2],
					a22 = J[1][0] * J[1][0] + J[1][1] * J[1][1] + J[1][2] * J[1][2],
					hh = 0.5 * (a11 - a22),
					theStretch = sqrt(0.5 * (a11 + a22) + sqrt(hh * hh + a12 * a12));
			CheckClose("the image's radius", theShape.itsRadiusPx, 0.1 * theStretch, 2.0e-5, &theWorstRadius);

			//	1/D:  D the observer's distance from the object's center in the projective model, in its own units
			CheckClose("1/D", theShape.itsInverseDistance, 1.0 / theEye, 1.0e-5, &theWorstKappa);

			//	b:  the clip w's change along each own axis over the center's clip w
			double	w0, w1, xx, yy;
			Screen(o.tileToView, V4{0.0, 0.0, 0.0, 1.0}, &xx, &yy, &w0);
			for (int i = 0; i < 3; i++)
			{
				V4	p = OwnPoint(o, i == 0, i == 1, i == 2);
				p.w = 0.0;	//	the axis itself, a vector
				Screen(o.tileToView, p, &xx, &yy, &w1);
				double	b = w1 / w0,
						g = (i == 0 ? theShape.itsDepthSlope.x : i == 1 ? theShape.itsDepthSlope.y : theShape.itsDepthSlope.z),
						theError = fabs(g - b) / std::max(1.0 / theEye, fabs(b));
				theWorstSlope = std::max(theWorstSlope, theError);
				CheckTrue("b", theError <= 2.0e-5, g, b);
			}
			theCount++;
		}
		printf("    %-10s  %d placements:  G within %.2g (beyond 10, %.2g), radius %.2g, |N| %.2g, N's direction %.2g radians,"
			   " 1/D %.2g, b %.2g\n",
			   theNames[k + 1], theCount, theWorstRows, theWorstFar, theWorstRadius, theWorstN, theWorstAngle, theWorstKappa, theWorstSlope);
	}
}


//	(b)	The program's light table as the GPU reads it

static DotShapeData HandShape(const double v[3], double aScale, double aKappa, double b0 = 0.0, double b1 = 0.0)
{
	DotShapeData	s;
	memset(&s, 0, sizeof(s));
	s.itsAxis				= mk_float3((float)(aScale * v[0]), (float)(aScale * v[1]), (float)(aScale * v[2]));
	s.itsInverseDistance	= (float) aKappa;
	s.itsDepthSlope			= mk_float3((float) b0, (float) b1, 0.0f);
	s.itsRadiusPx			= 0.5f;
	return s;
}
static void RandomDirection(double v[3])
{
	double	z = Range(-1.0, 1.0), phi = Range(0.0, 2.0 * M_PI), r = sqrt(1.0 - z * z);
	v[0] = r * cos(phi);	v[1] = r * sin(phi);	v[2] = z;
}
static void FloatDirection(const double v[3], double vf[3])	//	the unit vector as the GPU sees it (see DotTableLight())
{
	float3	a = mk_float3((float) v[0], (float) v[1], (float) v[2]);
	float	l = length(a);
	vf[0] = a.x / l;	vf[1] = a.y / l;	vf[2] = a.z / l;
}
static ObjectPlacementData DotPlacement(uint aLight, uint aFirst, uint aCount)
{
	ObjectPlacementData	p;
	memset(&p, 0, sizeof(p));
	p.itsDeSitter	= GPU_PLACEMENT_OBJECTS;	//	as the renderer marks every draw of a placement's objects, the only draws with dots,
												//	which so take no inverse-square factor, the mesh nor the dot (see GPU_PLACEMENT_OBJECTS)
	p.itsLuminosity	= 1.0f;
	p.itsDotLight	= aLight;
	p.itsDotFirst	= aFirst;
	p.itsDotCount	= aCount;
	p.itsDotFrame[0] = p.itsDotFrame[4] = p.itsDotFrame[8] = 1.0f;
	p.itsDotRadius	= 0.1f;
	return p;
}

//	The light from the table's entries, in double precision, as GPU_DOT_LIGHT_NONE lays them out
//	(L[0..3] red, green, blue and alpha, L[4] the sum of the largest of each fragment's red, green and blue).
static void FacesLight(const std::vector<float4> &T, uint aFirst, uint aCount, const double v[3], double aKappa, double L[5])
{
	for (int c = 0; c < 5; c++)
		L[c] = 0.0;
	for (uint f = 0; f < aCount; f++)
	{
		uint	e = aFirst + GPU_DOT_FACE_ENTRIES * f;
		double	n[3] = {T[e][0], T[e][1], T[e][2]},
				c[3] = {T[e + 2][0], T[e + 2][1], T[e + 2][2]},
				h = T[e + 2][3],
				theFront = n[0] * v[0] + n[1] * v[1] + n[2] * v[2] - aKappa * h;
		if ( ! (theFront > 0.0) )
			continue;
		double	t = std::max(1.0 - aKappa * (c[0] * v[0] + c[1] * v[1] + c[2] * v[2]), 0.1),
				vSv = v[0] * v[0] * T[e + 3][0] + v[1] * v[1] * T[e + 3][1] + v[2] * v[2] * T[e + 3][2]
					+ 2.0 * (v[0] * v[1] * T[e + 3][3] + v[0] * v[2] * T[e + 4][0] + v[1] * v[2] * T[e + 4][1]),
				theFactor = theFront / (t * t * t) * (1.0 + 6.0 * aKappa * aKappa * vSv / (t * t));
		for (int q = 0; q < 4; q++)
			L[q] += theFactor * T[e + 1][q];
		L[4] += theFactor * T[e][3];
	}
}
static void OctahedronPoint(const double v[3], double *u, double *w)
{
	double	s = fabs(v[0]) + fabs(v[1]) + fabs(v[2]),
			p[3] = {v[0] / s, v[1] / s, v[2] / s};
	if (p[2] < 0.0)
	{
		*u = (1.0 - fabs(p[1])) * (p[0] >= 0.0 ? 1.0 : -1.0);
		*w = (1.0 - fabs(p[0])) * (p[1] >= 0.0 ? 1.0 : -1.0);
	}
	else
	{
		*u = p[0];
		*w = p[1];
	}
}
static void GridLight(const std::vector<float4> &T, uint aFirst, uint M, const double v[3], double aKappa, double aScale, double L[5])
{
	double	k = std::min(aKappa, (double) GPU_DOT_LARGEST_KAPPA),
			R = T[aFirst][0],
			u, w;
	uint	theFaces = (uint) T[aFirst][1],
			theGrid = aFirst + 1;
	OctahedronPoint(v, &u, &w);
	double	x = (u + 1.0) * 0.5 * M, y = (w + 1.0) * 0.5 * M;
	int		i = std::min(std::max((int) floor(x), 0), (int) M - 1),
			j = std::min(std::max((int) floor(y), 0), (int) M - 1);
	double	fx = x - i, fy = y - j,
			theWeights[4] = {(1 - fx) * (1 - fy), fx * (1 - fy), (1 - fx) * fy, fx * fy};
	uint	thePoints[4] = {j * (M + 1) + i, j * (M + 1) + i + 1, (j + 1) * (M + 1) + i, (j + 1) * (M + 1) + i + 1};
	for (int c = 0; c < 5; c++)
		L[c] = 0.0;
	for (int q = 0; q < 4; q++)
	{
		uint	e = theGrid + GPU_DOT_GRID_ENTRIES * thePoints[q];
		for (int c = 0; c < 4; c++)
			L[c] += theWeights[q] * (T[e][c] + k * T[e + 1][c] + k * k * T[e + 2][c]);
		L[4] += theWeights[q] * (T[e + 3][0] + k * T[e + 3][1] + k * k * T[e + 3][2]);
	}
	for (int c = 0; c < 5; c++)
		L[c] *= aScale / (1.0 - std::min(k * R * k * R, 0.36));
	if (theFaces > 0)
	{
		double	theNear[5], theFar[5];
		uint	theFirstFace = theGrid + GPU_DOT_GRID_ENTRIES * (M + 1) * (M + 1);
		FacesLight(T, theFirstFace, theFaces, v, k, theNear);
		FacesLight(T, theFirstFace, theFaces, v, 0.0, theFar);
		for (int c = 0; c < 5; c++)
			if (theFar[c] > 0.0)
				L[c] *= theNear[c] / theFar[c];
	}
}
static double FlatFactor(const std::vector<float4> &T, uint aBlock, double b0, double b1)
{
	const int		n = GPU_DOT_FLAT_GRID_SIDE;
	const double	R = GPU_DOT_FLAT_GRID_REACH, h = 2.0 * R / (n - 1);
	double			x = (std::min(std::max(b0, -R), R) + R) / h,
					y = (std::min(std::max(b1, -R), R) + R) / h;
	int				i = std::min(std::max((int) floor(x), 0), n - 2),
					j = std::min(std::max((int) floor(y), 0), n - 2);
	double			fx = x - i, fy = y - j, L[4];
	for (int q = 0; q < 4; q++)
	{
		uint	p = (uint)((j + (q >> 1)) * n + i + (q & 1));
		L[q] = T[aBlock + 3 + p / 4][p % 4];
	}
	return exp((1 - fy) * ((1 - fx) * L[0] + fx * L[1]) + fy * ((1 - fx) * L[2] + fx * L[3]));
}
static void CheckLight(const char *aWhat, DotLightData aGPU, const double L[5], double *aWorst)
{
	double	theGPU[5] = {aGPU.itsLight.x, aGPU.itsLight.y, aGPU.itsLight.z, aGPU.itsLight.w, aGPU.itsMax},
			theSize = 0.0;
	for (int c = 0; c < 5; c++)
		theSize = std::max(theSize, fabs(L[c]));
	for (int c = 0; c < 5; c++)
	{
		double	e = fabs(theGPU[c] - L[c]) / std::max(theSize, 1e-300);
		*aWorst = std::max(*aWorst, e);
		CheckTrue(aWhat, e <= 2.0e-5, theGPU[c], L[c]);
	}
}

static void TestTable()
{
	double	theWorstNodes = 0.0, theWorstFlat = 0.0, theWorstFaces = 0.0, theWorstGrid = 0.0, theWorstGyroscope = 0.0;

	printf("(b) the program's light table as the GPU reads it\n");
	SetSpace(-1);

	//	The flat images:  F at the grid's points and between them, and their light
	for (uint theImage = 0; theImage <= GPU_NUM_IRREGULAR_VARIANTS; theImage++)
	{
		uint	theFirst	= (theImage == 0 ? DOT_LIGHT_GALAXY_FIRST : DOT_LIGHT_IRREGULAR_FIRST),
				theCount	= (theImage == 0 ? 1 : GPU_NUM_IRREGULAR_VARIANTS),
				theSlice	= (theImage == 0 ? 0 : theImage - 1),
				theBlock	= theFirst + GPU_DOT_FLAT_ENTRIES * theSlice;
		for (int t = 0; t < 40; t++)
		{
			int		i = (int)(Next() % GPU_DOT_FLAT_GRID_SIDE), j = (int)(Next() % GPU_DOT_FLAT_GRID_SIDE);
			double	h = 2.0 * GPU_DOT_FLAT_GRID_REACH / (GPU_DOT_FLAT_GRID_SIDE - 1),
					b0 = -GPU_DOT_FLAT_GRID_REACH + h * i,
					b1 = -GPU_DOT_FLAT_GRID_REACH + h * j;
			uint	p = (uint)(j * GPU_DOT_FLAT_GRID_SIDE + i);
			CheckClose("F at a grid point", DotFlatPerspective(gTable.data(), theBlock, mk_float2((float) b0, (float) b1)),
					   exp((double) gTable[theBlock + 3 + p / 4][p % 4]), 2.0e-6, &theWorstNodes);

			float	f0 = (float) Range(-3.5, 3.5), f1 = (float) Range(-3.5, 3.5);
			CheckClose("F between grid points", DotFlatPerspective(gTable.data(), theBlock, mk_float2(f0, f1)),
					   FlatFactor(gTable, theBlock, f0, f1), 2.0e-6, &theWorstFlat);

			double	v[3], vf[3], theScale = LogRange(1e-3, 10.0);
			RandomDirection(v);
			FloatDirection(v, vf);
			DotShapeData	theShape	= HandShape(v, theScale, 1.0, f0, f1);
			double			theFactor	= fabs((double) theShape.itsAxis.z) * FlatFactor(gTable, theBlock, f0, f1),
							L[5] = {theFactor * gTable[theBlock].x, theFactor * gTable[theBlock].y, theFactor * gTable[theBlock].z,
									theFactor * gTable[theBlock].w, theFactor * gTable[theBlock + 1].x};
			CheckLight("a flat image's light", DotTableLight(DotPlacement(GPU_DOT_LIGHT_FLAT, theFirst, theCount), gTable.data(), theShape, theSlice),
					   L, &theWorstFlat);
		}
	}

	//	Earth's coarsest mesh:  its faces, 1/D from 0 to 8 (taken no higher than GPU_DOT_LARGEST_KAPPA)
	for (int t = 0; t < 2000; t++)
	{
		double	v[3], vf[3], L[5], theScale = LogRange(1e-3, 10.0), theKappa = (t % 5 == 0 ? 0.0 : Range(0.0, 8.0));
		RandomDirection(v);
		FloatDirection(v, vf);
		FacesLight(gTable, DOT_LIGHT_EARTH_FIRST_3, DOT_LIGHT_EARTH_COUNT_3, vf, std::min(theKappa, (double) GPU_DOT_LARGEST_KAPPA), L);
		DotShapeData	theShape = HandShape(v, theScale, theKappa);
		for (int c = 0; c < 5; c++)
			L[c] *= length(theShape.itsAxis);
		CheckLight("Earth's faces", DotTableLight(DotPlacement(GPU_DOT_LIGHT_FACES, DOT_LIGHT_EARTH_FIRST_3, DOT_LIGHT_EARTH_COUNT_3),
												  gTable.data(), theShape, 0), L, &theWorstFaces);
	}

	//	Earth's finer meshes and the gyroscope:  their grids
	const uint	theFirsts[4] = {DOT_LIGHT_EARTH_FIRST_0, DOT_LIGHT_EARTH_FIRST_1, DOT_LIGHT_EARTH_FIRST_2, DOT_LIGHT_GYROSCOPE_FIRST},
				theSides[4] = {DOT_LIGHT_EARTH_GRID, DOT_LIGHT_EARTH_GRID, DOT_LIGHT_EARTH_GRID, DOT_LIGHT_GYROSCOPE_GRID};
	for (int g = 0; g < 4; g++)
	{
		CheckTrue("the grid's number of faces", (uint) gTable[theFirsts[g]].y == (g == 3 ? (uint) DOT_LIGHT_GYROSCOPE_FACES : 0u),
				  gTable[theFirsts[g]].y, (g == 3 ? DOT_LIGHT_GYROSCOPE_FACES : 0));
		for (int t = 0; t < 1000; t++)
		{
			double	v[3], vf[3], L[5], theScale = LogRange(1e-3, 10.0), theKappa = (t % 5 == 0 ? 0.0 : Range(0.0, 8.0));
			RandomDirection(v);
			if (t % 7 == 0)	//	on the octahedron's edges and corners too
			{
				v[Next() % 3] = 0.0;
				if (t % 21 == 0)
					v[Next() % 3] = 0.0;
				double	r = sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
				if (r == 0.0)
					v[2] = r = 1.0;
				for (int c = 0; c < 3; c++)
					v[c] /= r;
			}
			FloatDirection(v, vf);
			DotShapeData	theShape = HandShape(v, theScale, theKappa);
			GridLight(gTable, theFirsts[g], theSides[g], vf, theKappa, length(theShape.itsAxis), L);
			CheckLight(g < 3 ? "Earth's grid" : "the gyroscope's grid",
					   DotTableLight(DotPlacement(GPU_DOT_LIGHT_GRID, theFirsts[g], theSides[g]), gTable.data(), theShape, 0), L,
					   g < 3 ? &theWorstGrid : &theWorstGyroscope);
		}
	}
	printf("    the flat images' F within %.2g at the grid's points, and within %.2g between them and in their light;\n"
		   "    Earth's faces within %.2g, its grids %.2g, the gyroscope's %.2g\n",
		   theWorstNodes, theWorstFlat, theWorstFaces, theWorstGrid, theWorstGyroscope);
}


//	(c)	Perspective, end to end, with white objects of the test's own

struct Face
{
	std::vector<V4>	corners;	//	in the object's own units (w = 1)
	double			n[3],		//	outward unit normal
					c[3],		//	the center of its area
					S[6],		//	its second moments about c, over its area:  Sxx, Syy, Szz, Sxy, Sxz, Syz
					area;
};
static Face MakeFace(const std::vector<V4> &someCorners)	//	a flat convex polygon, its corners in order
{
	static const int	theIndices[6][2] = {{0, 0}, {1, 1}, {2, 2}, {0, 1}, {0, 2}, {1, 2}};
	Face				f;
	double				theFirst[3] = {0, 0, 0}, theSecond[6] = {0, 0, 0, 0, 0, 0}, theNormal[3] = {0, 0, 0};

	f.corners	= someCorners;
	f.area		= 0.0;
	//	as a fan of triangles from corner 0, each with its area, centroid and second moments about the origin
	for (size_t i = 1; i + 1 < someCorners.size(); i++)
	{
		const V4	&a = someCorners[0], &b = someCorners[i], &c = someCorners[i + 1];
		double		u[3] = {b.x - a.x, b.y - a.y, b.z - a.z},
					w[3] = {c.x - a.x, c.y - a.y, c.z - a.z},
					m[3] = {u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]},
					A = 0.5 * sqrt(m[0] * m[0] + m[1] * m[1] + m[2] * m[2]),
					p[3][3] = {{a.x, a.y, a.z}, {b.x, b.y, b.z}, {c.x, c.y, c.z}};
		for (int q = 0; q < 3; q++)
		{
			theNormal[q]	+= m[q];
			theFirst[q]		+= A * (p[0][q] + p[1][q] + p[2][q]) / 3.0;
		}
		//	over a triangle, the mean of x x^T is (the sum of p p^T + (the sum of p)(the sum of p)^T) / 12
		for (int s = 0; s < 6; s++)
		{
			int		r = theIndices[s][0], q = theIndices[s][1];
			double	theSum = 0.0, sr = 0.0, sq = 0.0;
			for (int v = 0; v < 3; v++)
			{
				theSum	+= p[v][r] * p[v][q];
				sr		+= p[v][r];
				sq		+= p[v][q];
			}
			theSecond[s] += A * (theSum + sr * sq) / 12.0;
		}
		f.area += A;
	}
	double	theLength = sqrt(theNormal[0] * theNormal[0] + theNormal[1] * theNormal[1] + theNormal[2] * theNormal[2]);
	for (int q = 0; q < 3; q++)
	{
		f.n[q] = theNormal[q] / theLength;
		f.c[q] = theFirst[q] / f.area;
	}
	if (f.n[0] * f.c[0] + f.n[1] * f.c[1] + f.n[2] * f.c[2] < 0.0)	//	outward, for a convex object about its center
		for (int q = 0; q < 3; q++)
			f.n[q] = -f.n[q];
	for (int s = 0; s < 6; s++)
		f.S[s] = theSecond[s] / f.area - f.c[theIndices[s][0]] * f.c[theIndices[s][1]];
	return f;
}
static void AddFaces(std::vector<float4> &T, const std::vector<Face> &someFaces)	//	white faces, as GPU_DOT_LIGHT_FACES lays them out
{
	for (const Face &f : someFaces)
	{
		T.push_back(mk_float4((float) f.n[0], (float) f.n[1], (float) f.n[2], (float) f.area));
		T.push_back(mk_float4((float) f.area));
		T.push_back(mk_float4((float) f.c[0], (float) f.c[1], (float) f.c[2], (float)(f.n[0] * f.c[0] + f.n[1] * f.c[1] + f.n[2] * f.c[2])));
		T.push_back(mk_float4((float) f.S[0], (float) f.S[1], (float) f.S[2], (float) f.S[3]));
		T.push_back(mk_float4((float) f.S[4], (float) f.S[5], 0.0f, 0.0f));
	}
}
//	The faces' model of their light in perspective (as FacesLight() above), in double precision, for the white faces.
static double FacesModel(const std::vector<Face> &someFaces, const double v[3], double aKappa)
{
	double	L = 0.0;
	for (const Face &f : someFaces)
	{
		double	h = f.n[0] * f.c[0] + f.n[1] * f.c[1] + f.n[2] * f.c[2],
				theFront = f.n[0] * v[0] + f.n[1] * v[1] + f.n[2] * v[2] - aKappa * h;
		if ( ! (theFront > 0.0) )
			continue;
		double	t = 1.0 - aKappa * (f.c[0] * v[0] + f.c[1] * v[1] + f.c[2] * v[2]),
				vSv = v[0] * v[0] * f.S[0] + v[1] * v[1] * f.S[1] + v[2] * v[2] * f.S[2]
					+ 2.0 * (v[0] * v[1] * f.S[3] + v[0] * v[2] * f.S[4] + v[1] * v[2] * f.S[5]);
		L += f.area * theFront / (t * t * t) * (1.0 + 6.0 * aKappa * aKappa * vSv / (t * t));
	}
	return L;
}
//	The true area of the object's image:  the sum of the images of the faces that the observer is in front of,
//	or -1 if a corner isn't in front of the observer.
static double TrueArea(const Object &o, const std::vector<Face> &someFaces, bool aTwoSidedFlag = false)
{
	double	e[3], A = 0.0;
	ObserverInOwnUnits(o, e);
	for (const Face &f : someFaces)
	{
		double	h = f.n[0] * f.c[0] + f.n[1] * f.c[1] + f.n[2] * f.c[2];
		if ( ! aTwoSidedFlag && ! (f.n[0] * e[0] + f.n[1] * e[1] + f.n[2] * e[2] > h) )
			continue;
		std::vector<V4>	p;
		for (const V4 &q : f.corners)
			p.push_back(OwnPoint(o, q.x, q.y, q.z));
		double	a = ImageArea(o.tileToView, p);
		if (a < 0.0)
			return -1.0;
		A += a;
	}
	return A;
}

static std::vector<Face> Cube(double a)	//	a cube of half-side a, each face cut in four, as a mesh's faces are cut
{
	static const double	q[4][2] = {{0, 0}, {1, 0}, {1, 1}, {0, 1}};
	std::vector<Face>	F;
	for (int theAxis = 0; theAxis < 3; theAxis++)
		for (int s = -1; s <= 1; s += 2)
			for (int i = -1; i <= 0; i++)
				for (int j = -1; j <= 0; j++)
				{
					std::vector<V4>	p;
					for (int c = 0; c < 4; c++)
					{
						double	x[3];
						x[theAxis]				= s * a;
						x[(theAxis + 1) % 3]	= (i + q[c][0]) * a;
						x[(theAxis + 2) % 3]	= (j + q[c][1]) * a;
						p.push_back(V4{x[0], x[1], x[2], 1.0});
					}
					F.push_back(MakeFace(p));
				}
	return F;
}
static std::vector<Face> Sphere(double R)	//	an icosahedron with each face cut into 16, its corners taken out to the radius R
{
	const double	g = 0.5 * (1.0 + sqrt(5.0));
	const double	theCorners[12][3] = {{-1, g, 0}, {1, g, 0}, {-1, -g, 0}, {1, -g, 0}, {0, -1, g}, {0, 1, g},
										 {0, -1, -g}, {0, 1, -g}, {g, 0, -1}, {g, 0, 1}, {-g, 0, -1}, {-g, 0, 1}};
	const int		theFaces[20][3] = {{0, 11, 5}, {0, 5, 1}, {0, 1, 7}, {0, 7, 10}, {0, 10, 11}, {1, 5, 9}, {5, 11, 4},
									   {11, 10, 2}, {10, 7, 6}, {7, 1, 8}, {3, 9, 4}, {3, 4, 2}, {3, 2, 6}, {3, 6, 8},
									   {3, 8, 9}, {4, 9, 5}, {2, 4, 11}, {6, 2, 10}, {8, 6, 7}, {9, 8, 1}};
	const int		n = 4;
	std::vector<Face>	F;
	auto Point = [&](const double *a, const double *b, const double *c, int i, int j) -> V4
	{
		double	x[3], r;
		for (int q = 0; q < 3; q++)
			x[q] = a[q] + (b[q] - a[q]) * i / n + (c[q] - a[q]) * j / n;
		r = sqrt(x[0] * x[0] + x[1] * x[1] + x[2] * x[2]);
		return V4{R * x[0] / r, R * x[1] / r, R * x[2] / r, 1.0};
	};
	for (int f = 0; f < 20; f++)
	{
		const double	*a = theCorners[theFaces[f][0]], *b = theCorners[theFaces[f][1]], *c = theCorners[theFaces[f][2]];
		for (int i = 0; i < n; i++)
			for (int j = 0; i + j < n; j++)
			{
				F.push_back(MakeFace({Point(a, b, c, i, j), Point(a, b, c, i + 1, j), Point(a, b, c, i, j + 1)}));
				if (i + j < n - 1)
					F.push_back(MakeFace({Point(a, b, c, i + 1, j), Point(a, b, c, i + 1, j + 1), Point(a, b, c, i, j + 1)}));
			}
	}
	return F;
}
static void OctahedronDirection(double u, double w, double v[3])	//	the inverse of OctahedronPoint()
{
	double	z = 1.0 - fabs(u) - fabs(w),
			x = (z >= 0.0 ? u : (1.0 - fabs(w)) * (u >= 0.0 ? 1.0 : -1.0)),
			y = (z >= 0.0 ? w : (1.0 - fabs(u)) * (w >= 0.0 ? 1.0 : -1.0)),
			r = sqrt(x * x + y * y + z * z);
	v[0] = x / r;	v[1] = y / r;	v[2] = z / r;
}
//	A grid of the white faces' light, fitted as make-dot-light.py's PerspectiveFit() fits Earth's:
//	L0 the light seen from far off, and L1 and L2 least squares over 1/D = 1, ..., 6 of
//	(1 - (R/D)^2) L(1/D) - L0 = L1/D + L2/D^2.
static uint AddGrid(std::vector<float4> &T, const std::vector<Face> &someFaces, uint M, double R)
{
	uint	theFirst = (uint) T.size();
	T.push_back(mk_float4((float) R, 0.0f, 0.0f, 0.0f));
	for (uint j = 0; j <= M; j++)
		for (uint i = 0; i <= M; i++)
		{
			double	v[3], s11 = 0, s12 = 0, s22 = 0, r1 = 0, r2 = 0;
			OctahedronDirection(-1.0 + 2.0 * i / M, -1.0 + 2.0 * j / M, v);
			double	L0 = FacesModel(someFaces, v, 0.0);
			for (int q = 1; q <= 6; q++)
			{
				double	k = q,
						Y = FacesModel(someFaces, v, k) * (1.0 - k * k * R * R) - L0;
				s11 += k * k;		s12 += k * k * k;	s22 += k * k * k * k;
				r1	+= k * Y;		r2	+= k * k * Y;
			}
			double	theDeterminant = s11 * s22 - s12 * s12,
					L1 = (r1 * s22 - r2 * s12) / theDeterminant,
					L2 = (s11 * r2 - s12 * r1) / theDeterminant;
			T.push_back(mk_float4((float) L0));
			T.push_back(mk_float4((float) L1));
			T.push_back(mk_float4((float) L2));
			T.push_back(mk_float4((float) L0, (float) L1, (float) L2, 0.0f));
		}
	return theFirst;
}
//	F for a white square of half-side a:  the mean of (1 + b.u)^-3 over it, the depth taken no less than 0.05
//	(as make-dot-light.py's FlatPerspective()), by the midpoint rule.
static double SquareFactor(double a, double b0, double b1)
{
	const int	n = 400;
	double		theSum = 0.0;
	for (int i = 0; i < n; i++)
		for (int j = 0; j < n; j++)
		{
			double	u = (-1.0 + (2.0 * i + 1.0) / n) * a,
					v = (-1.0 + (2.0 * j + 1.0) / n) * a,
					t = std::max(1.0 + u * b0 + v * b1, 0.05);
			theSum += 1.0 / (t * t * t);
		}
	return theSum / ((double) n * n);
}

struct WhiteObjects
{
	std::vector<float4>	itsTable;
	std::vector<Face>	itsSquare,
						itsCube,
						itsSphere;
	uint				itsSquareFirst,
						itsCubeFirst,
						itsSphereFirst;
};
static const double	gSquareHalfSide = 0.25, gCubeHalfSide = 0.06, gSphereRadius = 0.1;
static WhiteObjects	gWhite;

static void MakeWhiteObjects()
{
	const double	a = gSquareHalfSide, A = 4.0 * a * a, h = 2.0 * GPU_DOT_FLAT_GRID_REACH / (GPU_DOT_FLAT_GRID_SIDE - 1);
	std::vector<float>	theLogs(4 * (GPU_DOT_FLAT_ENTRIES - 3), 0.0f);

	gWhite.itsSquare	= {MakeFace({V4{-a, -a, 0, 1}, V4{a, -a, 0, 1}, V4{a, a, 0, 1}, V4{-a, a, 0, 1}})};
	gWhite.itsCube		= Cube(gCubeHalfSide);
	gWhite.itsSphere	= Sphere(gSphereRadius);

	//	the square's block (as GPU_DOT_LIGHT_FLAT lays it out):  its light seen face-on, its largest component's,
	//	the radius within which nine tenths of its light lie, the center of its light, and log F at the grid's points
	gWhite.itsSquareFirst = (uint) gWhite.itsTable.size();
	gWhite.itsTable.push_back(mk_float4((float) A));
	gWhite.itsTable.push_back(mk_float4((float) A, 0.2f, 0.0f, 0.0f));
	gWhite.itsTable.push_back(mk_float4(0.0f));
	for (int j = 0; j < GPU_DOT_FLAT_GRID_SIDE; j++)
		for (int i = 0; i < GPU_DOT_FLAT_GRID_SIDE; i++)
			theLogs[j * GPU_DOT_FLAT_GRID_SIDE + i] = (float) log(SquareFactor(a, -GPU_DOT_FLAT_GRID_REACH + h * i, -GPU_DOT_FLAT_GRID_REACH + h * j));
	for (int e = 0; e < GPU_DOT_FLAT_ENTRIES - 3; e++)
		gWhite.itsTable.push_back(mk_float4(theLogs[4 * e], theLogs[4 * e + 1], theLogs[4 * e + 2], theLogs[4 * e + 3]));

	gWhite.itsCubeFirst = (uint) gWhite.itsTable.size();
	AddFaces(gWhite.itsTable, gWhite.itsCube);
	gWhite.itsSphereFirst = AddGrid(gWhite.itsTable, gWhite.itsSphere, DOT_LIGHT_EARTH_GRID, gSphereRadius);
}

static int KappaBin(double aKappa)	{ return aKappa <= 1.0 ? 0 : aKappa <= 2.0 ? 1 : aKappa <= 3.0 ? 2 : 3; }
static int SlopeBin(double aSlope)	{ return aSlope <= 1.0 ? 0 : 1; }

struct Errors
{
	double	itsWorst[3][4] = {{0, 0, 0, 0}, {0, 0, 0, 0}, {0, 0, 0, 0}};	//	[square, cube, sphere][bin:  |b| for the square, 1/D for the others]
	int		itsCount[3][4] = {{0, 0, 0, 0}, {0, 0, 0, 0}, {0, 0, 0, 0}};
};
//	The largest errors that the models allow.  The square:  its F as the grid reads it, for |b| up to 1 and 2
//	(bilinear in log F, which is convex, so a little high, most for an even light such as this square's:
//	make-dot-light.py finds 0.27% and 0.49% for the program's images, whose light is brighter in the middle).
//	The cube and the sphere, by 1/D up to 1, 2, 3 and 6:  the faces' second-order expansion about their centers,
//	and the sphere's grid fitted to it, read between its directions.
static const double	gTolerances[3][4] = {	{0.006, 0.015, 0.0, 0.0},		//	at most 0.47% and 1.28% for this square, worked out on a fine grid of b
											{0.0005, 0.001, 0.002, 0.02},
											{0.005, 0.005, 0.005, 0.01}};

static void CheckWhite(const Object &o, Errors *someErrors, double anExtra)
{
	static const char	*theNames[3] = {"a white square's light", "a white cube's light", "a white sphere's light"};
	const double		theRadii[3] = {0.2, gCubeHalfSide * sqrt(3.0), gSphereRadius};
	const uint			theKinds[3] = {GPU_DOT_LIGHT_FLAT, GPU_DOT_LIGHT_FACES, GPU_DOT_LIGHT_GRID},
						theFirsts[3] = {gWhite.itsSquareFirst, gWhite.itsCubeFirst, gWhite.itsSphereFirst},
						theCounts[3] = {1, (uint) gWhite.itsCube.size(), DOT_LIGHT_EARTH_GRID};
	const std::vector<Face>	*theFaces[3] = {&gWhite.itsSquare, &gWhite.itsCube, &gWhite.itsSphere};

	for (int theObject = 0; theObject < 3; theObject++)
	{
		DotShapeData	theShape = Shape(o, theRadii[theObject]);
		double			theKappa = theShape.itsInverseDistance;
		int				theBin = KappaBin(theKappa);
		if ( ! (theShape.itsRadiusPx > 0.0f) || theKappa > GPU_DOT_LARGEST_KAPPA )
			continue;
		if (theObject == 0)	//	the square:  not nearly edge-on, and |b| no more than 2
		{
			double	N = length(theShape.itsAxis),
					b = sqrt(theShape.itsDepthSlope.x * theShape.itsDepthSlope.x + theShape.itsDepthSlope.y * theShape.itsDepthSlope.y);
			if ( ! (fabs(theShape.itsAxis.z) > 0.2 * N) || b > 2.0 )
				continue;
			theBin = SlopeBin(b);
		}
		double	theTruth = TrueArea(o, *theFaces[theObject], theObject == 0);
		if ( ! (theTruth > 0.0) )
			continue;
		double	theLight = DotTableLight(DotPlacement(theKinds[theObject], theFirsts[theObject], theCounts[theObject]),
										 gWhite.itsTable.data(), theShape, 0).itsLight.x;
		someErrors->itsCount[theObject][theBin]++;
		CheckClose(theNames[theObject], theLight, theTruth, gTolerances[theObject][theBin] + anExtra, &someErrors->itsWorst[theObject][theBin]);
	}
}
static void PrintErrors(const char *aWhat, const Errors &e)
{
	static const char	*theNames[3] = {"square", "cube", "sphere"};
	printf("    %s\n", aWhat);
	for (int theObject = 0; theObject < 3; theObject++)
	{
		printf("      %-7s", theNames[theObject]);
		for (int b = 0; b < 4; b++)
			if (e.itsCount[theObject][b] > 0)
				printf("  %s %.2g%% (%d)", b == 0 ? (theObject == 0 ? "|b| up to 1:" : "1/D up to 1:") : b == 1 ? "to 2:" : b == 2 ? "to 3:" : "to 6:",
					   100.0 * e.itsWorst[theObject][b], e.itsCount[theObject][b]);
		printf("\n");
	}
}

static void TestPerspective()
{
	static const char	*theNames[3] = {"hyperbolic", "flat", "spherical"};
	char				theTitle[200];

	printf("(c) perspective:  white objects' light against the area of their images (largest errors, and number of images)\n");
	MakeWhiteObjects();

	//	On the line of sight, from far off to 1/D = 6:  s chosen for 1/D, the observer's distance in the
	//	projective model being tanh d, d or tan d.
	for (int k = -1; k <= 1; k++)
	{
		Errors	e;
		SetSpace(k);
		for (int t = 0; t < 600; t++)
		{
			double	theKappa	= Range(0.02, 6.0),
					d			= (k < 0 ? LogRange(0.3, 8.0) : k > 0 ? Range(0.2, 1.4) : LogRange(0.3, 100.0)),
					s			= theKappa * (k < 0 ? tanh(d) : k > 0 ? tan(d) : d);
			CheckWhite(Place(k, d, 0.0, s), &e, 0.0);
		}
		snprintf(theTitle, sizeof(theTitle), "%s space, on the line of sight:", theNames[k + 1]);
		PrintErrors(theTitle, e);
	}

	//	As the dots are drawn:  images 0.05 to 2 pixels in radius, anywhere in the view.  In hyperbolic space,
	//	1/D from 0.05 to 6, the distance found by bisection;  in flat and spherical space, 1/D is less than
	//	the image's radius in pixels over 50 (the view's 500 pixels per unit over a radius of 0.1).
	for (int k = -1; k <= 1; k++)
	{
		Errors	e;
		SetSpace(k);
		for (int t = 0; t < 1500; t++)
		{
			double	theRadiusPx	= LogRange(0.05, 2.0),
					theOffAxis	= Range(0.0, 0.6),
					theAzimuth	= Range(0.0, 2.0 * M_PI);
			Object	o;
			if (k < 0)
			{
				double	theKappa = Range(0.05, 6.0), lo = 0.01, hi = 14.0;
				o = Place(k, 1.0, theOffAxis, 1.0);
				for (int i = 0; i < 80; i++)
				{
					double	d = 0.5 * (lo + hi);
					o.distance		= d;
					o.size			= theKappa * tanh(d);
					o.tileToView	= TileToView(k, d, theOffAxis, theAzimuth);
					(Shape(o, gSphereRadius).itsRadiusPx > theRadiusPx ? lo : hi) = d;
				}
				if (fabs(Shape(o, gSphereRadius).itsRadiusPx / theRadiusPx - 1.0) > 1e-3)
					continue;
			}
			else
				o = PlaceByRadius(k, (k > 0 ? Range(0.2, 1.4) : LogRange(0.5, 1000.0)), theOffAxis, gSphereRadius, theRadiusPx);
			CheckWhite(o, &e, 0.0);
		}
		snprintf(theTitle, sizeof(theTitle), "%s space, images 0.05 to 2 pixels in radius (the sphere's) anywhere in the view:", theNames[k + 1]);
		PrintErrors(theTitle, e);
	}

	//	Without perspective the cube's light far off in hyperbolic space, at 1/D = 3, would be wrong by several percent:
	//	the test can tell.
	{
		double	theLargest = 0.0;
		SetSpace(-1);
		for (int t = 0; t < 200; t++)
		{
			Object			o			= Place(-1, 8.0, Range(0.0, 0.6), 3.0 * tanh(8.0));
			DotShapeData	theShape	= Shape(o, gCubeHalfSide * sqrt(3.0));
			theShape.itsInverseDistance = 0.0f;
			theLargest = std::max(theLargest, RelativeError(DotTableLight(DotPlacement(GPU_DOT_LIGHT_FACES, gWhite.itsCubeFirst, (uint) gWhite.itsCube.size()),
																		  gWhite.itsTable.data(), theShape, 0).itsLight.x,
														   TrueArea(o, gWhite.itsCube)));
		}
		printf("    without perspective, the cube's light at 1/D = 3, 8 off in hyperbolic space, would be off by as much as %.2g%%\n",
			   100.0 * theLargest);
		CheckTrue("the test sees perspective", theLargest > 5.0 * gTolerances[1][2], theLargest, 5.0 * gTolerances[1][2]);
	}
}


//	(d) to (g):  the vertex function, with the test's white cube

static VertexOutput RunVertex(const Object &o, const ObjectPlacementData &p, float4 aPosition, float3 aTexCoords,
							  uint aSeed = 0u, const float4x4 *aTileGroup = nullptr, const float4 *aTable = nullptr)
{
	VertexInput	in;
	uint		theSeed = aSeed;
	uint2		theFill = uint2{0u, 0u};
	float4x4	theMatrix = (aTileGroup != nullptr ? *aTileGroup : ToGPU(o.tileToView));

	in.pos = aPosition;
	in.tex = aTexCoords;
	in.col = mk_float4(1.0f);
	return CurvedSpacesVertexFunction(in, &theMatrix, gUniforms, &gIdentity, &theSeed, p, &theFill, gVariety.data(),
									  (aTable != nullptr ? aTable : gWhite.itsTable.data()), gNoMeshVertices, 0u, 0u);
}
static ObjectPlacementData SolidPlacement(const Object &o, uint aLight, uint aFirst, uint aCount, double aRadius)	//	the object's own axes in itsDotFrame
{
	ObjectPlacementData	p = DotPlacement(aLight, aFirst, aCount);
	for (int i = 0; i < 3; i++)
	{
		float3	theAxis = OwnAxis(o, i);	//	column i of itsDotFrame
		p.itsDotFrame[3 * i]		= theAxis.x;
		p.itsDotFrame[3 * i + 1]	= theAxis.y;
		p.itsDotFrame[3 * i + 2]	= theAxis.z;
	}
	p.itsDotRadius = (float) aRadius;
	return p;
}
static ObjectPlacementData CubePlacement(const Object &o)
{
	return SolidPlacement(o, GPU_DOT_LIGHT_FACES, gWhite.itsCubeFirst, (uint) gWhite.itsCube.size(), gCubeHalfSide * sqrt(3.0));
}
static double Smoothstep(double r)
{
	double	t = std::min(std::max((GPU_DOT_START_RADIUS_PX - r) / (GPU_DOT_START_RADIUS_PX - GPU_DOT_FULL_RADIUS_PX), 0.0), 1.0);
	return t * t * (3.0 - 2.0 * t);
}
static bool Outside(const VertexOutput &v)	{ return v.position.x == 4.0f && v.position.y == 4.0f; }
static Object PlaceSolid(int k, double aRadiusPx, double R)	//	an object whose light has the radius R, placed at random with the given image radius
{
	double			theOffAxis = Range(0.0, 0.6);

	if (k < 0)
	{
		//	In hyperbolic space a size up to 3, so that the cube lies well inside Klein's ball (0.31 of its radius),
		//	at the distance (found by bisection) that gives the radius
		Object	o = Place(k, 1.0, theOffAxis, LogRange(0.05, 3.0));
		double	lo = 0.01, hi = 14.0, theAzimuth = Range(0.0, 2.0 * M_PI);
		for (int i = 0; i < 80; i++)
		{
			double	d = 0.5 * (lo + hi);
			o.distance		= d;
			o.tileToView	= TileToView(k, d, theOffAxis, theAzimuth);
			(Shape(o, R).itsRadiusPx > aRadiusPx ? lo : hi) = d;
		}
		return o;
	}
	else	//	no farther than 100 in flat space, where the fog would take the light below the smallest float
		return PlaceByRadius(k, (k > 0 ? Range(0.2, 1.4) : LogRange(0.5, 100.0)), theOffAxis, R, aRadiusPx);
}
static Object PlaceCube(int k, double aRadiusPx)	//	the cube, placed at random with the given image radius
{
	return PlaceSolid(k, aRadiusPx, gCubeHalfSide * sqrt(3.0));
}

//	A dot's σ, and its quad's corner (1, 1) GPU_DOT_REACH σ each way from the image's center on the screen,
//	shifted by (aShiftX, aShiftY) pixels (a flat image's light's center).
static void DotCorner(const Object &o, const VertexOutput &aDot, double aRadiusPx, double aShiftX, double aShiftY,
					  double *aWorstSigma, double *aWorstCorner)
{
	double	theSigma = std::max((double) GPU_DOT_MIN_SIGMA_PX, GPU_DOT_SIGMA_PER_RADIUS * aRadiusPx),
			x0, y0;

	Screen(o.tileToView, V4{0.0, 0.0, 0.0, 1.0}, &x0, &y0);
	CheckClose("the dot's sigma", aDot.texCoords.z, theSigma, 1.0e-4, aWorstSigma);
	double	dx = gHalfWidth  * aDot.position.x / aDot.position.w - (x0 + aShiftX + GPU_DOT_REACH * theSigma),
			dy = gHalfHeight * aDot.position.y / aDot.position.w - (y0 + aShiftY + GPU_DOT_REACH * theSigma);
	*aWorstCorner = std::max(*aWorstCorner, std::max(fabs(dx), fabs(dy)));
	CheckTrue("the dot's corner, GPU_DOT_REACH sigma from its center", fabs(dx) <= 1.0e-3 && fabs(dy) <= 1.0e-3, std::max(fabs(dx), fabs(dy)), 0.0);
}

static void TestHandover()
{
	const float4	theCenter = mk_float4(0.0f, 0.0f, 0.0f, 1.0f);
	double			theWorst = 0.0, theWorstSigma = 0.0, theWorstCorner = 0.0;
	int				theCount = 0, theDotsOnly = 0, theMeshesOnly = 0;

	printf("(d) the handover from the mesh to the dot\n");
	for (int k = -1; k <= 1; k++)
	{
		SetSpace(k);
		gUniforms.itsDimmingFlag = 1.0f;	//	the depth cues as usual, inverse-square dimming included
		for (int t = 0; t < 200; t++)
		{
			Object				o			= PlaceCube(k, Range(0.6, 2.6));
			ObjectPlacementData	p			= CubePlacement(o),
								theNone		= p;
			theNone.itsDotLight = GPU_DOT_LIGHT_NONE;
			DotShapeData		theShape	= Shape(o, p.itsDotRadius);
			double				r			= theShape.itsRadiusPx,
								w			= Smoothstep(r);

			SetDotMode(false);
			VertexOutput	theWhole	= RunVertex(o, theNone, theCenter, mk_float3(0.5f, 0.5f, 0.0f)),
							theMesh		= RunVertex(o, p, theCenter, mk_float3(0.5f, 0.5f, 0.0f));
			SetDotMode(true);
			VertexOutput	theDot		= RunVertex(o, p, theCenter, mk_float3(1.0f, 1.0f, 0.0f));
			SetDotMode(false);

			double	theCue			= theWhole.depthCue,
					theLight		= DotTableLight(p, gWhite.itsTable.data(), theShape, 0).itsLight.x,
					theMeshShare	= (Outside(theMesh) ? 0.0 : theMesh.depthCue / theCue),
					theDotShare		= (Outside(theDot) ? 0.0 : theDot.viewPosition.x / (theLight * theCue));
			theWorst = std::max(theWorst, fabs(theMeshShare + theDotShare - 1.0));
			CheckTrue("the mesh's share and the dot's add up to 1", fabs(theMeshShare + theDotShare - 1.0) < 1.0e-5, theMeshShare + theDotShare, 1.0);
			CheckTrue("the dot's share", fabs(theDotShare - w) < 1.0e-5, theDotShare, w);
			CheckTrue("no dot at the start radius and beyond", (r >= GPU_DOT_START_RADIUS_PX) == Outside(theDot), r, GPU_DOT_START_RADIUS_PX);
			CheckTrue("no mesh at the full radius and below", (r <= GPU_DOT_FULL_RADIUS_PX) == Outside(theMesh), r, GPU_DOT_FULL_RADIUS_PX);
			if ( ! Outside(theDot) )
				DotCorner(o, theDot, r, 0.0, 0.0, &theWorstSigma, &theWorstCorner);
			theDotsOnly		+= Outside(theMesh);
			theMeshesOnly	+= Outside(theDot);
			theCount++;
		}
	}
	printf("    the cube:  %d images 0.6 to 2.6 pixels in radius (%d with the dot alone, %d with the mesh alone):"
		   "  the shares add up to 1 within %.2g\n", theCount, theDotsOnly, theMeshesOnly, theWorst);

	//	A flat image, Weeks' galaxy from the program's own table:  its dot takes over at the radius of its light
	//	(within which nine tenths of it lie), and is centered on its light's center (u, v), which G takes to the screen.
	const uint	e = DOT_LIGHT_GALAXY_FIRST;
	const double	theLightRadius = gTable[e + 1].y, uc = gTable[e + 1].z, vc = gTable[e + 1].w;
	double		theWorstFlat = 0.0;
	int			theFlats = 0;
	for (int k = -1; k <= 1; k++)
	{
		SetSpace(k);
		gUniforms.itsDimmingFlag = 1.0f;
		for (int t = 0; t < 150; t++)
		{
			Object				o			= PlaceSolid(k, Range(0.6, 2.6), theLightRadius);
			ObjectPlacementData	p			= SolidPlacement(o, GPU_DOT_LIGHT_FLAT, e, 1u, DOT_GALAXY_RADIUS),
								theNone		= p;
			theNone.itsDotLight = GPU_DOT_LIGHT_NONE;
			DotShapeData		theShape	= Shape(o, theLightRadius);
			if ( ! (fabs(theShape.itsAxis.z) > 0.2 * length(theShape.itsAxis)) )	//	not seen nearly edge-on, where its light is nearly 0
				continue;
			double				r			= theShape.itsRadiusPx,
								w			= Smoothstep(r);

			SetDotMode(false);
			VertexOutput	theWhole	= RunVertex(o, theNone, theCenter, mk_float3(0.5f, 0.5f, 0.0f), 0u, nullptr, gTable.data()),
							theMesh		= RunVertex(o, p, theCenter, mk_float3(0.5f, 0.5f, 0.0f), 0u, nullptr, gTable.data());
			SetDotMode(true);
			VertexOutput	theDot		= RunVertex(o, p, theCenter, mk_float3(1.0f, 1.0f, 0.0f), 0u, nullptr, gTable.data());
			SetDotMode(false);

			double	theCue			= theWhole.depthCue,
					theLight		= DotTableLight(p, gTable.data(), theShape, 0).itsLight.x,
					theMeshShare	= (Outside(theMesh) ? 0.0 : theMesh.depthCue / theCue),
					theDotShare		= (Outside(theDot) ? 0.0 : theDot.viewPosition.x / (theLight * theCue));
			theWorstFlat = std::max(theWorstFlat, fabs(theMeshShare + theDotShare - 1.0));
			CheckTrue("a flat image:  the mesh's share and the dot's add up to 1", fabs(theMeshShare + theDotShare - 1.0) < 1.0e-5, theMeshShare + theDotShare, 1.0);
			CheckTrue("a flat image:  the dot's share at its light's radius", fabs(theDotShare - w) < 1.0e-5, theDotShare, w);
			CheckTrue("a flat image:  no dot at the start radius and beyond", (r >= GPU_DOT_START_RADIUS_PX) == Outside(theDot), r, GPU_DOT_START_RADIUS_PX);
			CheckTrue("a flat image:  no mesh at the full radius and below", (r <= GPU_DOT_FULL_RADIUS_PX) == Outside(theMesh), r, GPU_DOT_FULL_RADIUS_PX);
			if ( ! Outside(theDot) )
				DotCorner(o, theDot, r,
						  theShape.itsRowX.x * uc + theShape.itsRowX.y * vc,
						  theShape.itsRowY.x * uc + theShape.itsRowY.y * vc, &theWorstSigma, &theWorstCorner);
			theFlats++;
		}
	}
	printf("    Weeks' galaxy:  %d images, its light's radius %.4f:  the shares add up to 1 within %.2g;  each dot's sigma within %.2g,"
		   " its corner GPU_DOT_REACH sigma from the light's center within %.2g pixels\n",
		   theFlats, theLightRadius, theWorstFlat, theWorstSigma, theWorstCorner);
}

static void TestFragments()
{
	const double	theSigmas[6] = {GPU_DOT_MIN_SIGMA_PX, 0.7, 0.85, 1.0, 1.5, 2.5};

	printf("(e) the dot's fragments\n");
	//	a solid image's σ = r/√2, so that the dot's peak, its light over 2πσ², is the mean brightness of a disk of radius r
	CheckClose("a solid image's sigma per radius, GPU_DOT_SIGMA_PER_RADIUS", GPU_DOT_SIGMA_PER_RADIUS, M_SQRT1_2, 1.0e-7);
	for (double theSigma : theSigmas)
	{
		double	theLowest = 1e9, theHighest = 0.0;
		for (int a = 0; a < 8; a++)
			for (int b = 0; b < 8; b++)
			{
				//	the dot's center at (cx, cy) in its pixel;  each pixel whose center lies in the quad, GPU_DOT_REACH σ each way
				double	cx = (a + 0.5) / 8.0, cy = (b + 0.5) / 8.0, theSum = 0.0, theReach = GPU_DOT_REACH * theSigma;
				bool	theAlphaZero = true;
				for (int i = -12; i <= 12; i++)
					for (int j = -12; j <= 12; j++)
					{
						double	dx = (i + 0.5) - cx, dy = (j + 0.5) - cy;
						if (fabs(dx) > theReach || fabs(dy) > theReach)
							continue;
						DotFragmentInput	in;
						in.texCoords	= mk_float3((float) dx, (float) dy, (float) theSigma);
						in.viewPosition	= mk_float4(1.0f, 1.0f, 1.0f, 0.0f);
						half4	c = CurvedSpacesDotFragmentFunction(in);
						theSum += c.x;
						theAlphaZero = theAlphaZero && (c.w == 0.0f);
					}
				theLowest	= std::min(theLowest, theSum);
				theHighest	= std::max(theHighest, theSum);
				CheckTrue("the dot's light summed over its pixels", fabs(theSum - 1.0) < 0.004, theSum, 1.0);
				CheckTrue("alpha 0 on a black background", theAlphaZero);
			}
		printf("    sigma %.2f pixels:  the light summed over the pixels %.5f to %.5f of the dot's, at 64 places of its center in its pixel\n",
			   theSigma, theLowest, theHighest);
	}

	//	on a white background a fragment covers at most the whole pixel
	DotFragmentInput	in;
	in.texCoords	= mk_float3(0.0f, 0.0f, (float) GPU_DOT_MIN_SIGMA_PX);
	in.viewPosition	= mk_float4(5.0f, 5.0f, 5.0f, 5.0f);
	half4	c = CurvedSpacesDotFragmentFunction(in);
	CheckTrue("a dot on a white background covers at most the pixel", c.w <= 1.0f + 1e-6f, c.w, 1.0);
}

static void TestDepth()
{
	double	theWorst[2] = {0.0, 0.0}, theWorstReach = 0.0, theWorstSine = 0.0;
	int		theCount[2] = {0, 0};

	printf("(f) the dot's depth\n");
	for (int theReversed = 0; theReversed <= 1; theReversed++)
		for (int k = -1; k <= (theReversed ? -1 : 1); k++)
		{
			SetSpace(k, theReversed != 0);
			for (int t = 0; t < 200; t++)
			{
				Object				o			= PlaceCube(k, Range(0.1, 1.95));
				ObjectPlacementData	p			= CubePlacement(o),
									theNone		= p;
				float4x4			theGroup	= ToGPU(o.tileToView);
				theNone.itsDotLight = GPU_DOT_LIGHT_NONE;
				if (theReversed)
				{
					double	R[4][4];	//	acting on row vectors, as the program's C code has it
					float	theGPU[16];
					for (int i = 0; i < 4; i++)
						for (int j = 0; j < 4; j++)
							R[i][j] = o.tileToView.m[j][i];
					BridgeTileViewToGPU(R, 1, theGPU);
					memcpy(&theGroup, theGPU, sizeof(theGPU));
				}
				DotShapeData	theShape = Shape(o, p.itsDotRadius);

				//	The depth point:  in the tile's projective model, the object's reach from its center
				//	(the center being the tile's own), towards the observer.
				double	theEyeOwn[3], x[3],
						dp[3] = {	theShape.itsDepthPoint.x / theShape.itsDepthPoint.w,
									theShape.itsDepthPoint.y / theShape.itsDepthPoint.w,
									theShape.itsDepthPoint.z / theShape.itsDepthPoint.w};
				ObserverInOwnUnits(o, theEyeOwn);	//	the observer in the object's own units, and so in the tile's:  x = s Q e
				for (int i = 0; i < 3; i++)
					x[i] = o.size * (o.turn.m[i][0] * theEyeOwn[0] + o.turn.m[i][1] * theEyeOwn[1] + o.turn.m[i][2] * theEyeOwn[2]);
				double	c[3]		= {dp[1] * x[2] - dp[2] * x[1], dp[2] * x[0] - dp[0] * x[2], dp[0] * x[1] - dp[1] * x[0]},
						theLength	= sqrt(dp[0] * dp[0] + dp[1] * dp[1] + dp[2] * dp[2]),
						theEye		= sqrt(x[0] * x[0] + x[1] * x[1] + x[2] * x[2]),
						theSine		= sqrt(c[0] * c[0] + c[1] * c[1] + c[2] * c[2]) / std::max(theLength * theEye, 1e-300);
				CheckClose("the depth point:  the object's reach from its center", theLength, Reach(o, p.itsDotRadius), 1.0e-5, &theWorstReach);
				theWorstSine = std::max(theWorstSine, theSine);
				CheckTrue("the depth point:  towards the observer", theSine <= 1.0e-5 && dp[0] * x[0] + dp[1] * x[1] + dp[2] * x[2] > 0.0, theSine, 0.0);

				SetDotMode(true);
				VertexOutput	theDot = RunVertex(o, p, mk_float4(0.0f, 0.0f, 0.0f, 1.0f), mk_float3(-1.0f, 1.0f, 0.0f), 0u, &theGroup);
				SetDotMode(false);
				VertexOutput	theVertex = RunVertex(o, theNone, theShape.itsDepthPoint, mk_float3(0.5f, 0.5f, 0.0f), 0u, &theGroup);
				CheckTrue("a dot drawn", ! Outside(theDot));
				if (Outside(theDot))
					continue;
				double	a = theDot.position.z / theDot.position.w,
						b = theVertex.position.z / theVertex.position.w,
						e = fabs(a - b) / std::max(fabs(b), 1e-30);
				theWorst[theReversed] = std::max(theWorst[theReversed], e);
				CheckTrue(theReversed ? "the dot's reversed depth" : "the dot's depth", e <= 1.0e-5, a, b);
				theCount[theReversed]++;
			}
		}
	printf("    the depth point the object's reach from its center within %.2g, towards the observer within %.2g radians;"
		   "  the dot's depth that of the mesh's vertex there:  within %.2g with the usual depth (%d dots),"
		   " %.2g with the reversed depth (%d)\n", theWorstReach, theWorstSine, theWorst[0], theCount[0], theWorst[1], theCount[1]);
}

static void TestFaintDots()
{
	const float4	theCenter = mk_float4(0.0f, 0.0f, 0.0f, 1.0f);

	printf("(g) faint dots\n");
	SetSpace(-1);
	for (int theCase = 0; theCase < 3; theCase++)
	{
		Object				o = PlaceByRadius(-1, 3.0, 0.2, gCubeHalfSide * sqrt(3.0), (theCase == 0 ? 0.03 : theCase == 1 ? 0.06 : 0.12));
		ObjectPlacementData	p = CubePlacement(o);
		p.itsDotSeeds = 1u;

		//	the dot in full, and its peak
		gUniforms.itsDotLeastPeak = 0.0f;
		SetDotMode(true);
		VertexOutput	theFull = RunVertex(o, p, theCenter, mk_float3(1.0f, 1.0f, 0.0f), 12345u);
		double			theSigma	= theFull.texCoords.z,
						thePeak		= theFull.viewPosition.x / (2.0 * M_PI * theSigma * theSigma),
						theShare	= std::min(thePeak / 0.02, 1.0),
						theSum		= 0.0;
		int				theDrawn = 0, n = 20000;
		bool			theTogether = true;

		gUniforms.itsDotLeastPeak = 0.02f;
		for (int t = 0; t < n; t++)
		{
			static const float	c[4][2] = {{-1, -1}, {1, -1}, {1, 1}, {-1, 1}};
			uint				theSeed = (uint) Next();
			VertexOutput		theCorners[4];
			for (int q = 0; q < 4; q++)
				theCorners[q] = RunVertex(o, p, theCenter, mk_float3(c[q][0], c[q][1], 0.0f), theSeed);
			for (int q = 1; q < 4; q++)
				theTogether = theTogether && (Outside(theCorners[q]) == Outside(theCorners[0]));
			if ( ! Outside(theCorners[0]) )
			{
				theDrawn++;
				theSum += theCorners[0].viewPosition.x;
			}
		}
		SetDotMode(false);
		gUniforms.itsDotLeastPeak = 0.0f;

		double	theMean		= theSum / n,
				theSpread	= theFull.viewPosition.x * sqrt((1.0 - theShare) / (theShare * n)),	//	the mean's standard deviation
				theFraction	= theDrawn / (double) n;
		CheckTrue("a faint dot's corners together", theTogether);
		CheckTrue("faint dots drawn by their chance", fabs(theFraction - theShare) <= 4.0 * sqrt(theShare * (1.0 - theShare) / n) + 1e-9,
				  theFraction, theShare);
		CheckTrue("faint dots' light right on average", fabs(theMean - theFull.viewPosition.x) <= 4.0 * theSpread + 1e-6 * theFull.viewPosition.x,
				  theMean, theFull.viewPosition.x);
		printf("    peak %.4f (the least 0.02):  drawn %d times in %d (chance %.4f), mean light %.6g of %.6g (its standard deviation %.2g)\n",
			   thePeak, theDrawn, n, theShare, theMean, (double) theFull.viewPosition.x, theSpread);
	}
}


//	(h)	The glows (GPU_DOT_LIGHT_GLOWS):  the elliptical galaxy's, the quasar's and the galaxy cluster's

static const double	gEllipticalColor[4]	= {1.00, 0.72, 0.45, 1.00};		//	ELLIPTICAL_GALAXY_COLOR in CurvedSpacesRenderer.m
static const double	gQuasarRadii[3]		= {0.30, 0.12, 0.02},			//	QUASAR_HOST_RADIUS, QUASAR_HALO_RADIUS and QUASAR_CORE_RADIUS
					gQuasarColors[3][4]	= {	{0.20, 0.144, 0.090, 0.0},	//		and their colors
											{0.22, 0.34,  0.75,  0.0},
											{1.00, 1.10,  1.30,  0.0}};

static void SetGlowPipelines(bool aFlag)	//	the elliptical galaxy's pipelines (gUsePlainTextureSample = gUsePlainTexture && ! gEllipticalGalaxy)
{
	gEllipticalGalaxyValue	= aFlag;
	gEllipticalGalaxy		= aFlag;
	gUsePlainTextureSample	= ! aFlag;
}
static void SetGlowVariety(const M4 &aTurn, double aSize, double aFlattening)	//	entry 0, which the glows' draw takes
{
	ObjectVarietyData	&e = gVariety[0];
	memset(&e, 0, sizeof(e));
	for (int j = 0; j < 3; j++)
		for (int i = 0; i < 3; i++)
			e.itsMatrix[3 * j + i] = (float)(aSize * aTurn.m[i][j]);	//	the turn times the size, by columns
	e.itsLuminosity	= 1.0f;
	e.itsSize		= (float) aSize;
	e.itsFlattening	= (float) aFlattening;
	e.itsTint[0] = e.itsTint[1] = e.itsTint[2] = 1.0f;
}
static ObjectPlacementData GlowPlacement(uint aLight)	//	the draw's objects turned, scaled and flattened by the variety's entry 0
{
	ObjectPlacementData	p = DotPlacement(aLight, 0u, 0u);
	p.itsVarietyMode = GPU_VARIETY_BY_OBJECT | GPU_VARIETY_FLATTEN;
	return p;
}
static VertexOutput RunGlowVertex(const M4 &aTileToView, const ObjectPlacementData &p, const double aPosition[3], double u, double v,
								  double aRadius, const double aColor[4], uint aSeed = 0u)
{
	VertexInput	in;
	uint		theSeed = aSeed;
	uint2		theFill = uint2{0u, 0u};
	float4x4	theMatrix = ToGPU(aTileToView);

	in.pos = mk_float4((float) aPosition[0], (float) aPosition[1], (float) aPosition[2], 1.0f);	//	the glow's center, in the object's own units
	in.tex = mk_float3((float) u, (float) v, (float) aRadius);										//	its own (u, v), and the radius of its disk
	in.col = mk_float4((float) aColor[0], (float) aColor[1], (float) aColor[2], (float) aColor[3]);
	return CurvedSpacesVertexFunction(in, &theMatrix, gUniforms, &gIdentity, &theSeed, p, &theFill, gVariety.data(), gTable.data(), gNoMeshVertices, 0u, 0u);
}

//	The image of a glow's disk to first order, S (the screen's pixels per unit of the disk's own u and v),
//	by central differences of the mesh's own vertices, which EllipticalGalaxyVertex() places in the tile,
//	each projected in double precision;  its radius on the screen (S's largest stretch, the disk's edge
//	at u² + v² = 1) and its area (|det S|, pixels² per unit area of the disk).
struct GlowImage { double itsRadiusPx, itsArea; };
static GlowImage ImageOfGlow(const M4 &aTileToView, const double aPosition[3], double aRadius)
{
	const ObjectPlacementData	theWhole	= GlowPlacement(GPU_DOT_LIGHT_NONE);
	const double				h			= 0.25;
	double						S[2][2];
	GlowImage					theImage	= {0.0, 0.0};

	for (int j = 0; j < 2; j++)
	{
		double	x[2], y[2];
		for (int s = 0; s < 2; s++)
		{
			double			u		= (s == 0 ? h : -h);
			VertexOutput	theVertex = RunGlowVertex(aTileToView, theWhole, aPosition, (j == 0 ? u : 0.0), (j == 1 ? u : 0.0), aRadius, gEllipticalColor);
			V4				p		= {theVertex.modelPosition.x, theVertex.modelPosition.y, theVertex.modelPosition.z, theVertex.modelPosition.w};
			if ( ! Screen(aTileToView, p, &x[s], &y[s]) )
				return theImage;
		}
		S[0][j] = (x[0] - x[1]) / (2.0 * h);
		S[1][j] = (y[0] - y[1]) / (2.0 * h);
	}
	double	a = S[0][0] * S[0][0] + S[1][0] * S[1][0],	//	S^T S
			b = S[0][0] * S[0][1] + S[1][0] * S[1][1],
			c = S[0][1] * S[0][1] + S[1][1] * S[1][1],
			hh = 0.5 * (a - c);
	theImage.itsRadiusPx	= sqrt(0.5 * (a + c) + sqrt(hh * hh + b * b));
	theImage.itsArea		= fabs(S[0][0] * S[1][1] - S[0][1] * S[1][0]);
	return theImage;
}

//	The light of a glow's mesh, summed over its image:  the program's own fragment function, given the mesh vertex's
//	color and depth cue, integrated over the disk (the King profile depends on u² + v² = s alone, so the integral over
//	the disk is π times the integral over s from 0 to 1, by Simpson's rule), times the area of its image.
static void MeshLight(const VertexOutput &aVertex, double anArea, double L[4])
{
	const int				n = 2000;
	texture2d<half>			thePlainTexture;
	texturecube<half>		theCubeMapTexture;
	texture2d_array<half>	theIrregularTexture;
	sampler					theSampler;

	for (int c = 0; c < 4; c++)
		L[c] = 0.0;
	for (int i = 0; i <= n; i++)
	{
		FragmentInput	f;
		double			s = (double) i / n,
						w = (i == 0 || i == n ? 1.0 : (i % 2 != 0 ? 4.0 : 2.0)) / (3.0 * n);
		f.texCoords		= mk_float3((float) sqrt(s), 0.0f, aVertex.texCoords.z);
		f.color			= aVertex.color;
		f.depthCue		= aVertex.depthCue;
		f.redshift		= aVertex.redshift;
		f.tint			= aVertex.tint;
		f.slice			= aVertex.slice;
		f.lineFlag		= aVertex.lineFlag;	//	version 6.3.10
		f.viewPosition	= aVertex.viewPosition;
		f.modelPosition	= aVertex.modelPosition;
		gFragmentDiscarded = false;
		half4	theColor = CurvedSpacesFragmentFunction(f, gUniforms, thePlainTexture, theCubeMapTexture, theIrregularTexture, theSampler);
		if (gFragmentDiscarded)
			continue;
		L[0] += w * theColor.x;	L[1] += w * theColor.y;	L[2] += w * theColor.z;	L[3] += w * theColor.w;
	}
	for (int c = 0; c < 4; c++)
		L[c] *= M_PI * anArea;
}
static double GlowSmoothstep(double r)
{
	double	t = std::min(std::max((GPU_DOT_GLOW_START_RADIUS_PX - r) / (GPU_DOT_GLOW_START_RADIUS_PX - GPU_DOT_GLOW_FULL_RADIUS_PX), 0.0), 1.0);
	return t * t * (3.0 - 2.0 * t);
}
//	A glow placed at random with the given radius on the screen:  its tile's matrix, its center in the object's own units
//	(a galaxy cluster's member away from the object's center, half the time) and the radius of its disk (in.tex.z),
//	the variety's entry 0 holding its turn, size and flattening.
static bool PlaceGlow(int k, double aRadiusPx, M4 *aTileToView, double aPosition[3], double *aRadius)
{
	for (int theTry = 0; theTry < 200; theTry++)
	{
		double	theSize		= LogRange(0.3, 3.0),
				theOffAxis	= Range(0.0, 0.6),
				theAzimuth	= Range(0.0, 2.0 * M_PI),
				lo			= (k < 0 ? 0.5 : k > 0 ? 0.3 : 1.0),
				hi			= (k < 0 ? 12.0 : k > 0 ? 1.5 : 100.0);	//	in flat space no farther than 100 (see PlaceCube())
		M4		theTurn		= RandomRotation();

		*aRadius = (k > 0 ? LogRange(0.0005, 0.01) : LogRange(0.02, 0.3));	//	in spherical space images get no smaller than at a distance of π/2
		double	theOffset = (k > 0 ? std::min(0.1, 20.0 * *aRadius * theSize) : 0.1);	//	so that the floats keep a tiny glow's disk well enough for the test
		for (int i = 0; i < 3; i++)
			aPosition[i] = (Unit() < 0.5 ? 0.0 : Range(-theOffset, theOffset) / theSize);	//	no more than 0.17 from the object's center
		SetGlowVariety(theTurn, theSize, Range(0.3, 1.0));
		if (ImageOfGlow(TileToView(k, lo, theOffAxis, theAzimuth), aPosition, *aRadius).itsRadiusPx < aRadiusPx
		 || ImageOfGlow(TileToView(k, hi, theOffAxis, theAzimuth), aPosition, *aRadius).itsRadiusPx > aRadiusPx)
			continue;	//	that radius isn't reached between the nearest and the farthest distance
		for (int i = 0; i < 60; i++)
		{
			double	d = 0.5 * (lo + hi);
			(ImageOfGlow(TileToView(k, d, theOffAxis, theAzimuth), aPosition, *aRadius).itsRadiusPx > aRadiusPx ? lo : hi) = d;
		}
		*aTileToView = TileToView(k, 0.5 * (lo + hi), theOffAxis, theAzimuth);
		return true;
	}
	return false;
}
static double Largest(const double L[4])	{ return std::max(fabs(L[0]), std::max(fabs(L[1]), fabs(L[2]))); }

static void TestGlows()
{
	const char	*theNames[3] = {"hyperbolic", "flat", "spherical"};
	double		theKing		= 0.0,
				e			= 1.0 / sqrt(26.0),
				theClosed	= M_PI * (log(26.0) / 25.0 - 2.0 * e * (2.0 / 25.0) * (sqrt(26.0) - 1.0) + e * e) / ((1.0 - e) * (1.0 - e));

	printf("(h) the glows' dots\n");

	//	The King profile's light over the unit disk, as EllipticalGalaxyGlow() gives it (π times its integral over s = r²,
	//	by Simpson's rule), and in closed form;  and the glow's σ, whose peak is the profile's center.
	for (int i = 0; i <= 20000; i++)
	{
		double	s = i / 20000.0,
				w = (i == 0 || i == 20000 ? 1.0 : (i % 2 != 0 ? 4.0 : 2.0)) / 60000.0;
		theKing += w * M_PI * EllipticalGalaxyGlow((float) s);
	}
	CheckClose("the King profile's light over the unit disk, GPU_DOT_KING_LIGHT", GPU_DOT_KING_LIGHT, theClosed, 1.0e-7);
	CheckClose("the King profile's light from EllipticalGalaxyGlow()", theKing, theClosed, 1.0e-6);
	CheckClose("a glow's sigma per radius, GPU_DOT_GLOW_SIGMA_PER_RADIUS", GPU_DOT_GLOW_SIGMA_PER_RADIUS, sqrt(theClosed / (2.0 * M_PI)), 1.0e-6);
	printf("    the King profile's light over the unit disk:  %.9f in closed form, %.9f from the fragment function's profile, %.9f in the program;"
		   "  sigma per radius %.8f (sqrt(K/2 pi) %.8f)\n", theClosed, theKing, (double) GPU_DOT_KING_LIGHT,
		   (double) GPU_DOT_GLOW_SIGMA_PER_RADIUS, sqrt(theClosed / (2.0 * M_PI)));

	//	Each geometry:  glows from 0.5 to 3.6 pixels in radius, on a black background and on a white one.
	for (int k = -1; k <= 1; k++)
	{
		double	theWorstLight = 0.0, theWorstShare = 0.0, theWorstWhite = 0.0, theWorstDarkening = 0.0, theWorstOffset = 0.0;
		int		theCount = 0, theDotsOnly = 0, theMeshesOnly = 0, theDarkened = 0;

		for (int t = 0; t < 200; t++)
		{
			M4		theTileToView;
			double	thePosition[3], theRadius;

			SetSpace(k);
			gUniforms.itsDimmingFlag = 1.0f;	//	the depth cues as usual, inverse-square dimming included
			SetGlowPipelines(true);
			if ( ! PlaceGlow(k, Range(0.5, 3.6), &theTileToView, thePosition, &theRadius) )
			{
				CheckTrue("a glow placed", false);
				continue;
			}
			GlowImage	theImage	= ImageOfGlow(theTileToView, thePosition, theRadius);
			double		r			= theImage.itsRadiusPx,
						w			= GlowSmoothstep(r);
			bool		theEdge		= fabs(r - GPU_DOT_GLOW_START_RADIUS_PX) < 1.0e-3 || fabs(r - GPU_DOT_GLOW_FULL_RADIUS_PX) < 1.0e-3;

			for (int theWhite = 0; theWhite <= 1; theWhite++)
			{
				gUniforms.itsLightBackground = (float) theWhite;

				//	the whole mesh (no dot), the mesh and the dot
				SetDotMode(false);
				VertexOutput	theWhole	= RunGlowVertex(theTileToView, GlowPlacement(GPU_DOT_LIGHT_NONE), thePosition, 0.0, 0.0, theRadius, gEllipticalColor),
								theMesh		= RunGlowVertex(theTileToView, GlowPlacement(GPU_DOT_LIGHT_GLOWS), thePosition, 0.0, 0.0, theRadius, gEllipticalColor);
				SetDotMode(true);
				VertexOutput	theDot		= RunGlowVertex(theTileToView, GlowPlacement(GPU_DOT_LIGHT_GLOWS), thePosition, 0.0, 0.0, theRadius, gEllipticalColor),
								theRim		= RunGlowVertex(theTileToView, GlowPlacement(GPU_DOT_LIGHT_GLOWS), thePosition,
															M_SQRT1_2 / cos(M_PI / 16.0), -M_SQRT1_2 / cos(M_PI / 16.0), theRadius, gEllipticalColor);
				SetDotMode(false);

				double	W[4], M[4], D[4] = {theDot.viewPosition.x, theDot.viewPosition.y, theDot.viewPosition.z, theDot.viewPosition.w};
				MeshLight(theWhole, theImage.itsArea, W);

				if ( ! theEdge )
				{
					CheckTrue("no dot at the glow's start radius and beyond", (r >= GPU_DOT_GLOW_START_RADIUS_PX) == Outside(theDot), r, GPU_DOT_GLOW_START_RADIUS_PX);
					CheckTrue("no mesh at the glow's full radius and below", (r <= GPU_DOT_GLOW_FULL_RADIUS_PX) == Outside(theMesh), r, GPU_DOT_GLOW_FULL_RADIUS_PX);
				}
				if (theWhite == 0)
				{
					theDotsOnly		+= Outside(theMesh);
					theMeshesOnly	+= Outside(theDot);
				}
				if (Outside(theDot))
					for (int c = 0; c < 4; c++)
						D[c] = 0.0;
				if (Outside(theMesh))
					for (int c = 0; c < 4; c++)
						M[c] = 0.0;
				else
					MeshLight(theMesh, theImage.itsArea, M);

				if (theWhite == 0)
				{
					//	On black:  the dot's light is w times the whole mesh's, and its alpha 0, so that dots add;
					//	the mesh keeps 1 - w of it.
					double	theScale	= Largest(W),
							theError	= 0.0;
					for (int c = 0; c < 3; c++)
						theError = std::max(theError, fabs(D[c] - w * W[c]) / theScale);
					theWorstLight = std::max(theWorstLight, theError);
					CheckTrue("a glow's dot:  its light w times the mesh's", theError <= 1.0e-4, D[0], w * W[0]);
					CheckTrue("a glow's dot:  alpha 0 on a black background", D[3] == 0.0, D[3], 0.0);
					double	theShares = (M[0] + D[0]) / W[0];
					theWorstShare = std::max(theWorstShare, fabs(theShares - 1.0));
					CheckTrue("a glow's mesh and dot:  their light adds up to the whole", fabs(theShares - 1.0) <= 1.0e-4, theShares, 1.0);
				}
				else
				{
					//	On white:  the dot is w times the whole mesh's color, alpha included, and the darkening
					//	that the mesh and the dot each give (alpha minus red) adds up to the whole mesh's.
					double	theScale	= std::max(Largest(W), fabs(W[3])),
							theError	= 0.0;
					for (int c = 0; c < 4; c++)
						theError = std::max(theError, fabs(D[c] - w * W[c]) / theScale);
					theWorstWhite = std::max(theWorstWhite, theError);
					CheckTrue("a glow's dot on white:  w times the mesh's color and alpha", theError <= 1.0e-4, D[3], w * W[3]);
					if (std::min((double) theWhole.depthCue, 1.0) >= 0.01)	//	a fainter image's darkening is lost in the float's rounding of alpha minus red
					{
						double	theDarkening	= ((M[3] - M[0]) + (D[3] - D[0])) / (W[3] - W[0]);
						theWorstDarkening = std::max(theWorstDarkening, fabs(theDarkening - 1.0));
						CheckTrue("a glow's mesh and dot on white:  their darkening adds up to the whole", fabs(theDarkening - 1.0) <= 1.0e-4, theDarkening, 1.0);
						theDarkened++;
					}
				}

				//	The dot's σ, and its 16-gon around the image's center, GPU_DOT_REACH σ out
				if ( ! Outside(theDot) )
				{
					double	theSigma	= std::max((double) GPU_DOT_MIN_SIGMA_PX, GPU_DOT_GLOW_SIGMA_PER_RADIUS * r),
							dx			= gHalfWidth  * (theRim.position.x / theRim.position.w - theDot.position.x / theDot.position.w),
							dy			= gHalfHeight * (theRim.position.y / theRim.position.w - theDot.position.y / theDot.position.w),
							ex			= theRim.texCoords.x, ey = theRim.texCoords.y,
							theOffset	= std::max(fabs(dx - ex), fabs(dy - ey)),
							theCorner	= M_SQRT1_2 / cos(M_PI / 16.0) * GPU_DOT_REACH * theSigma;
					CheckClose("a glow's dot:  its sigma", theDot.texCoords.z, theSigma, 1.0e-4);
					CheckTrue("a glow's dot:  its 16-gon's corner as the rasterizer gets it", theOffset <= 1.0e-3, dx, ex);
					CheckClose("a glow's dot:  its 16-gon's corner, GPU_DOT_REACH sigma out", ex, theCorner, 1.0e-4);
					CheckClose("a glow's dot:  its 16-gon's corner, GPU_DOT_REACH sigma out", -ey, theCorner, 1.0e-4);
					theWorstOffset = std::max(theWorstOffset, theOffset);
				}
			}
			theCount++;
		}
		printf("    %-10s  %d glows 0.5 to 3.6 pixels in radius (%d with the dot alone, %d with the mesh alone):  on black the dot's light"
			   " within %.2g of w times the mesh's, the shares adding up within %.2g;  on white its color and alpha within %.2g, the darkening"
			   " adding up within %.2g (%d glows);  its 16-gon's corners within %.2g pixels\n",
			   theNames[k + 1], theCount, theDotsOnly, theMeshesOnly, theWorstLight, theWorstShare, theWorstWhite, theWorstDarkening, theDarkened,
			   theWorstOffset);
	}

	//	The quasar's three glows, which share its center, faint:  each drawn by its own chance, 1/p times brighter, all of each
	//	glow's corners together, and nested, a glow drawn only with the glows more likely to be drawn (see DotRandom()).
	{
		const double	thePosition[3] = {0.0, 0.0, 0.0};
		M4				theTileToView;
		double			theFull[3], theShare[3], theSum[3] = {0.0, 0.0, 0.0}, theDrawn[3] = {0.0, 0.0, 0.0};
		bool			theTogether = true, theNested = true;
		int				n = 20000;

		SetSpace(-1);
		SetGlowPipelines(true);
		SetGlowVariety(Identity(), 1.0, 1.0);
		theTileToView = TileToView(-1, 6.0, 0.2, 0.7);	//	the host 0.7 pixels in radius, the halo 0.3 and the core 0.05
		ObjectPlacementData	p = GlowPlacement(GPU_DOT_LIGHT_GLOWS);
		p.itsDotSeeds = 1u;
		SetDotMode(true);
		double	thePeak[3], theLeastPeak = 0.0;
		for (int g = 0; g < 3; g++)
		{
			VertexOutput	v = RunGlowVertex(theTileToView, p, thePosition, 0.0, 0.0, gQuasarRadii[g], gQuasarColors[g], 12345u);
			theFull[g]	= std::max(v.viewPosition.x, std::max(v.viewPosition.y, v.viewPosition.z));
			thePeak[g]	= theFull[g] / (2.0 * M_PI * v.texCoords.z * v.texCoords.z);
			theLeastPeak = std::max(theLeastPeak, 2.0 * thePeak[g]);	//	so that the likeliest glow is drawn half the time
		}
		for (int g = 0; g < 3; g++)
			theShare[g]	= std::min(thePeak[g] / (double)(float) theLeastPeak, 1.0);
		gUniforms.itsDotLeastPeak = (float) theLeastPeak;
		for (int t = 0; t < n; t++)
		{
			uint	theSeed = (uint) Next();
			bool	theShown[3];
			for (int g = 0; g < 3; g++)
			{
				VertexOutput	theCenter	= RunGlowVertex(theTileToView, p, thePosition, 0.0, 0.0, gQuasarRadii[g], gQuasarColors[g], theSeed),
								theRim1		= RunGlowVertex(theTileToView, p, thePosition, 1.0195, 0.0, gQuasarRadii[g], gQuasarColors[g], theSeed),
								theRim2		= RunGlowVertex(theTileToView, p, thePosition, 0.0, -1.0195, gQuasarRadii[g], gQuasarColors[g], theSeed);
				theShown[g]	= ! Outside(theCenter);
				theTogether	= theTogether && Outside(theRim1) == Outside(theCenter) && Outside(theRim2) == Outside(theCenter);
				if (theShown[g])
				{
					theDrawn[g]	+= 1.0;
					theSum[g]	+= std::max(theCenter.viewPosition.x, std::max(theCenter.viewPosition.y, theCenter.viewPosition.z));
				}
			}
			for (int g = 0; g < 3; g++)
				for (int h = 0; h < 3; h++)
					if (theShare[h] > theShare[g] && theShown[g] && ! theShown[h])
						theNested = false;
		}
		SetDotMode(false);
		gUniforms.itsDotLeastPeak = 0.0f;
		CheckTrue("a faint glow's corners together", theTogether);
		CheckTrue("a faint quasar's glows nested", theNested);
		for (int g = 0; g < 3; g++)
		{
			double	theFraction	= theDrawn[g] / n,
					theMean		= theSum[g] / n,
					theSpread	= theFull[g] * sqrt((1.0 - theShare[g]) / (theShare[g] * n));
			CheckTrue("a faint glow:  never sure to be drawn", theShare[g] < 1.0, theShare[g], 1.0);
			CheckTrue("faint glows drawn by their chance", fabs(theFraction - theShare[g]) <= 4.0 * sqrt(theShare[g] * (1.0 - theShare[g]) / n) + 1e-9,
					  theFraction, theShare[g]);
			CheckTrue("faint glows' light right on average", fabs(theMean - theFull[g]) <= 4.0 * theSpread + 1e-6 * theFull[g], theMean, theFull[g]);
			printf("    the quasar's %s glow, faint:  drawn %d times in %d (chance %.4f), mean light %.6g of %.6g (its standard deviation %.2g)\n",
				   (g == 0 ? "host" : g == 1 ? "halo" : "core"), (int) theDrawn[g], n, theShare[g], theMean, theFull[g], theSpread);
		}
		printf("    each glow's corners together:  %s;  the glows nested:  %s\n", theTogether ? "yes" : "NO", theNested ? "yes" : "NO");
	}

	SetGlowPipelines(false);
	memset(&gVariety[0], 0, sizeof(gVariety[0]));
}


//	(i)	Each kind's own axes and radius, as DotFrameAndRadius() (CurvedSpacesOptions.c) gives them to the GPU:  the rows
//		of the turn that the renderer gives the object's mesh, scaled as ScaleCenterpieceVertex() in CurvedSpacesRenderer.m
//		scales a point at the kind's typical distance from its center, and the radius at which its farthest point then is.

static void TestFrames()
{
	const double	theScaleRadii[4]	= {DOT_EARTH_RADIUS, DOT_GALAXY_RADIUS, DOT_GYROSCOPE_SCALE_RADIUS, DOT_GALAXY_RADIUS},
					theFarthest[4]		= {DOT_EARTH_RADIUS, DOT_GALAXY_RADIUS, DOT_GYROSCOPE_RADIUS, DOT_GALAXY_RADIUS},
					theScales[4]		= {1.0, 0.4, 1.7, 3.0};
	double			theWorstFrame = 0.0, theWorstRadius = 0.0;
	int				theCount = 0;

	printf("(i) each kind's own axes and radius (DotFrameAndRadius())\n");
	for (int theSpace = 1; theSpace <= 3; theSpace++)	//	spherical, flat, hyperbolic
		for (int theKind = 0; theKind < 5; theKind++)
			for (double s : theScales)
			{
				M4		Q = RandomRotation();
				double	O[4][4];
				float	F[9], R;
				auto	Scaled = [&](double r)	//	where ScaleCenterpieceVertex() takes a point at r from the center, in the projective model
						{
							return (s == 1.0 ? r :
									theSpace == 3 ? tanh(s * atanh(std::min(r, 0.999999))) :
									theSpace == 1 ? tan(std::min(s * atan(r), 0.49 * M_PI)) :
									s * r);
						};

				for (int i = 0; i < 4; i++)
					for (int j = 0; j < 4; j++)
						O[i][j] = Q.m[i][j];
				BridgeDotFrameAndRadius(theKind, s, theSpace, O, F, &R);

				double	f = (theKind < 4 ? Scaled(theScaleRadii[theKind]) / theScaleRadii[theKind] : s),
						theError = 0.0;
				for (int i = 0; i < 3; i++)
					for (int j = 0; j < 3; j++)
						theError = std::max(theError, fabs(F[3 * i + j] - f * O[i][j]) / f);	//	the object's axis i, column i of itsDotFrame
				theWorstFrame = std::max(theWorstFrame, theError);
				CheckTrue("an object's own axes:  the rows of its turn, scaled", theError <= 1.0e-6, theError, 0.0);
				if (theKind < 4)
					CheckClose("an object's radius:  where its farthest point is, in its own units", R, Scaled(theFarthest[theKind]) / f, 1.0e-6, &theWorstRadius);
				else
					CheckTrue("the elliptical galaxy's radius:  none (its glows have their own sizes)", R == 0.0f, R, 0.0);
				theCount++;
			}
	printf("    %d frames (4 kinds and the elliptical galaxy, 4 sizes, 3 geometries):  the axes within %.2g, the radii within %.2g\n",
		   theCount, theWorstFrame, theWorstRadius);
}


int main()
{
	printf("test-gpu-dots:  the steady dots, the GPU functions in single precision against double precision\n");
	for (int i = 0; i < 4; i++)
		gIdentity.columns[i] = mk_float4(i == 0 ? 1.0f : 0.0f, i == 1 ? 1.0f : 0.0f, i == 2 ? 1.0f : 0.0f, i == 3 ? 1.0f : 0.0f);
	{
		static const float	theTable[DOT_LIGHT_TABLE_LENGTH][4] = DOT_LIGHT_TABLE;
		for (int i = 0; i < DOT_LIGHT_TABLE_LENGTH; i++)
			gTable.push_back(mk_float4(theTable[i][0], theTable[i][1], theTable[i][2], theTable[i][3]));
	}

	TestShape();
	TestTable();
	TestPerspective();
	TestHandover();
	TestFragments();
	TestDepth();
	TestFaintDots();
	TestGlows();
	TestFrames();

	printf("%llu checks, %llu failed\n", gChecks, gFailures);
	return gFailures == 0 ? 0 : 1;
}
