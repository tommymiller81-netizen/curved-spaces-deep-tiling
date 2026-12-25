//	test-gpu-inside.cpp
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.10).  See "Read Me - Tests.txt".
//
//	Tests of the fade of objects you are inside and of the wireframes (see "Objects you are inside"
//	and "Wireframes" in CurvedSpacesGPUFunctions.metal).  The program's real GPU source (converted by
//	support/gpu/metal2cpp.py, compiled with support/gpu/metal_shim.h) runs here on the CPU in single
//	precision.  The objects, their placements, the tiles' matrices and the observer's places are made
//	up here, in double precision, as isometries of each geometry;  the GPU functions get them in
//	single precision, as the renderer gives them, and the expected values are worked out in double
//	precision from the same objects (their points as the GPU gets them) and the exact isometries.
//
//	(a)	The fade factor.  In each geometry (hyperbolic, flat, spherical), for each kind of part:
//		a square (Weeks' galaxy, the irregular galaxy), whose outline passes through its corners;
//		the quasar's glows, which fade as one inside the outline that the draw gives (its host
//		galaxy's);  a glow on its own (the elliptical galaxy's, the galaxy cluster's);  and a mesh of
//		squares (the cluster's spirals, four corners in a row), whose center, the mean of its corners,
//		and outline, through the farthest corner, the vertex function finds from the four corners,
//		read from the mesh itself, so that all four vertices must fade alike, to the bit.  The parts are
//		made as the renderer makes them, dilated by the object-size slider in the space's own geometry,
//		and in a hyperbolic space kept inside the space.  With and without a placement, a variety
//		(a turn and a size) and, in a hyperbolic space, the reversed depth;  the observer at random
//		distances from the part's center, from the center itself to three times the outline's radius,
//		and far beyond, and in a spherical space a quarter of the time as near the part's antipode
//		instead, the point halfway around the 3-sphere, where the part's image fills the view as one
//		the observer is inside does;  and in a spherical space a third of the time in the back
//		hemisphere's pass, with the antipodal map applied to the tile's matrix, as the renderer draws
//		the light that comes the long way around (and a third in the front's).  The vertex function
//		runs with the fade on and off, and the ratio of the colors, the factor, must be
//		smoothstep(R/2, R, d), d being the observer's distance from the part's center (in a spherical
//		space, from the center or its antipode, whichever is nearer) and R the outline's radius,
//		worked out from their definitions.  Where the outline
//		is small the factor is steep, so the tolerance is 2e-6 plus its slope (at most 3/R) times
//		4e-6 (1 + d + R), for the single precision of the positions.  Wherever d is beyond R by more
//		than that margin, every output must be the same to the bit as with the fade off (the fade
//		leaves everything outside the outlines as it was);  wherever d is within R/2 by as much,
//		the factor must be 0 (the part is gone).
//	(b)	The same in the de Sitter view of a hyperbolic space, where each object keeps its shape in the
//		proper geometry, and the distances are on that geometry's 3-sphere:  the observer's from the
//		part's center, and the outline's radius, which for a glow of radius rho is asin(tanh rho).
//	(c)	Only the color changes:  with the fade on, every other output (the position, the texture
//		coordinates, the depth cue, the redshift, the tint, the slice, the two positions for the
//		fragment's distance and the line flag) is the same to the bit as with it off.  And a draw
//		whose itsFadeMode is GPU_FADE_NONE is the same to the bit, color and all, with the fade on.
//	(d)	The wireframes.  With the uniforms' itsWireframe 1, a placement's draw gives its vertices the
//		line flag and the line color:  the vertex's color at full brightness, opaque, on a black
//		background (white for a vertex without color), and opaque black on a white one;  every
//		other output is the same to the bit as without the wireframes.  Draws that aren't a
//		placement's, and the Shape of Space figures, keep their own.  The fade scales the line
//		color as it scales the image's.  The fragment function draws a line in the vertex's color,
//		with the depth cue, without the object's image:  a glow's line is drawn beyond the glow's
//		edge, where the image is discarded.
//
//	usage:	test-gpu-inside
#include <cfloat>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include "CurvedSpacesGPUFunctions.inc"	//	the GPU source as support/gpu/metal2cpp.py converts it (run-tests.sh puts it on the path);
										//	after the standard headers, because metal_shim.h defines "constant" and "device" as macros

static unsigned long long	gChecks = 0, gFailures = 0;
static void Fail(const char *aWhat, double aValue, double anExpected)
{
	gFailures++;
	if (gFailures <= 40)
		printf("    FAILED:  %s:  %.9g (expected %.9g)\n", aWhat, aValue, anExpected);
}
static void Check(const char *aWhat, bool aCondition, double aValue = 0.0, double anExpected = 0.0)
{
	gChecks++;
	if ( ! aCondition )
		Fail(aWhat, aValue, anExpected);
}
static bool SameBits(const void *a, const void *b, size_t n)
{
	return memcmp(a, b, n) == 0;
}

static uint64_t gState = 0x9E3779B97F4A7C15ull;
static uint64_t Next()
{
	gState ^= gState << 13;
	gState ^= gState >> 7;
	gState ^= gState << 17;
	return gState;
}
static double Unit()					{ return (double)(Next() >> 11) * (1.0 / 9007199254740992.0); }
static double Range(double a, double b)	{ return a + (b - a) * Unit(); }
static unsigned Pick(unsigned n)		{ return (unsigned)(Next() % n); }


//	Points and isometries in double precision.  The matrices act on column vectors, as the GPU's do:
//	m[i][j] is row i, column j, and the GPU's float4x4 holds its columns.

struct V4 { double x[4]; };
struct M4 { double m[4][4]; };

static V4 MakeV4(double a, double b, double c, double d)	{ V4 r = {{a, b, c, d}};	return r; }
static V4 Origin()											{ return MakeV4(0.0, 0.0, 0.0, 1.0); }
static V4 Add(const V4 &a, const V4 &b)						{ V4 r;	for (int i = 0; i < 4; i++) r.x[i] = a.x[i] + b.x[i];	return r; }
static V4 Sub(const V4 &a, const V4 &b)						{ V4 r;	for (int i = 0; i < 4; i++) r.x[i] = a.x[i] - b.x[i];	return r; }
static V4 Scale(const V4 &a, double s)						{ V4 r;	for (int i = 0; i < 4; i++) r.x[i] = s * a.x[i];		return r; }
static double Length3(const V4 &a)							{ return sqrt(a.x[0]*a.x[0] + a.x[1]*a.x[1] + a.x[2]*a.x[2]); }
static double Length4(const V4 &a)							{ return sqrt(a.x[0]*a.x[0] + a.x[1]*a.x[1] + a.x[2]*a.x[2] + a.x[3]*a.x[3]); }

static M4 Identity()
{
	M4 r;
	memset(&r, 0, sizeof(r));
	for (int i = 0; i < 4; i++) r.m[i][i] = 1.0;
	return r;
}
static M4 Mul(const M4 &a, const M4 &b)	//	b first, then a
{
	M4 r;
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++)
		{
			r.m[i][j] = 0.0;
			for (int k = 0; k < 4; k++)
				r.m[i][j] += a.m[i][k] * b.m[k][j];
		}
	return r;
}
static V4 Apply(const M4 &a, const V4 &v)
{
	V4 r;
	for (int i = 0; i < 4; i++)
		r.x[i] = a.m[i][0] * v.x[0] + a.m[i][1] * v.x[1] + a.m[i][2] * v.x[2] + a.m[i][3] * v.x[3];
	return r;
}

static void RandomDirection(double n[3])
{
	double	s;
	do
	{
		n[0] = Range(-1.0, 1.0);	n[1] = Range(-1.0, 1.0);	n[2] = Range(-1.0, 1.0);
		s = n[0]*n[0] + n[1]*n[1] + n[2]*n[2];
	} while (s < 0.01 || s > 1.0);
	s = 1.0 / sqrt(s);
	n[0] *= s;	n[1] *= s;	n[2] *= s;
}

static void RandomRotation3(double R[3][3])
{
	//	from a random unit quaternion
	double	q[4],
			s;
	do
	{
		for (int i = 0; i < 4; i++) q[i] = Range(-1.0, 1.0);
		s = q[0]*q[0] + q[1]*q[1] + q[2]*q[2] + q[3]*q[3];
	} while (s < 0.01 || s > 1.0);
	s = 1.0 / sqrt(s);
	for (int i = 0; i < 4; i++) q[i] *= s;
	double w = q[0], x = q[1], y = q[2], z = q[3];
	R[0][0] = 1 - 2*(y*y + z*z);	R[0][1] = 2*(x*y - w*z);		R[0][2] = 2*(x*z + w*y);
	R[1][0] = 2*(x*y + w*z);		R[1][1] = 1 - 2*(x*x + z*z);	R[1][2] = 2*(y*z - w*x);
	R[2][0] = 2*(x*z - w*y);		R[2][1] = 2*(y*z + w*x);		R[2][2] = 1 - 2*(x*x + y*y);
}

static M4 Rotation(const double R[3][3])	//	fixes the origin
{
	M4 r = Identity();
	for (int i = 0; i < 3; i++)
		for (int j = 0; j < 3; j++)
			r.m[i][j] = R[i][j];
	return r;
}

static M4 Translation(const double n[3], double t, int k)	//	takes the origin a distance t along the unit vector n
{
	M4 r = Identity();
	if (k == 0)
	{
		for (int i = 0; i < 3; i++) r.m[i][3] = t * n[i];
		return r;
	}
	double c = (k > 0 ? cos(t) : cosh(t)),
		   s = (k > 0 ? sin(t) : sinh(t));
	for (int i = 0; i < 3; i++)
	{
		for (int j = 0; j < 3; j++)
			r.m[i][j] += (c - 1.0) * n[i] * n[j];
		r.m[i][3] = s * n[i];
		r.m[3][i] = (k > 0 ? -s : s) * n[i];
	}
	r.m[3][3] = c;
	return r;
}

static V4 Normalize(const V4 &p, int k)	//	the point on the unit 3-sphere, on the hyperboloid, or at w = 1
{
	if (k > 0)
		return Scale(p, 1.0 / Length4(p));
	if (k < 0)
		return Scale(p, 1.0 / sqrt(p.x[3]*p.x[3] - (p.x[0]*p.x[0] + p.x[1]*p.x[1] + p.x[2]*p.x[2])));
	return Scale(p, 1.0 / p.x[3]);
}

static double Distance(const V4 &a, const V4 &b, int k)	//	between two points, normalized or not
{
	V4		u = Normalize(a, k),
			v = Normalize(b, k);
	if (k > 0)
		return 2.0 * atan2(Length4(Sub(u, v)), Length4(Add(u, v)));
	if (k < 0)
	{
		V4		c = Sub(u, v);
		double	q = c.x[0]*c.x[0] + c.x[1]*c.x[1] + c.x[2]*c.x[2] - c.x[3]*c.x[3];
		return 2.0 * asinh(0.5 * sqrt(q > 0.0 ? q : 0.0));
	}
	return Length3(Sub(u, v));
}

static double ObserverDistance(const V4 &p, int k)	//	from the observer at the origin
{
	if (k > 0)
		return atan2(Length3(p), p.x[3]);
	if (k < 0)
		return asinh(Length3(p) / sqrt(p.x[3]*p.x[3] - (p.x[0]*p.x[0] + p.x[1]*p.x[1] + p.x[2]*p.x[2])));
	return Length3(p) / p.x[3];
}

static double FadeReferenceDistance(const V4 &p, int k)
{
	//	The observer's distance that the fade takes (see FadeObserverDistance()):  on the 3-sphere,
	//	from the point or from its antipode, whichever is nearer.
	double	d = ObserverDistance(p, k);
	return (k > 0 ? fmin(d, M_PI - d) : d);
}

static M4 Negated(const M4 &a)	//	the same isometry followed by the antipodal map
{
	M4	r;
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++)
			r.m[i][j] = -a.m[i][j];
	return r;
}

static M4 MoveToOrigin(const V4 &p, int k)	//	an isometry that takes p to the origin
{
	V4		u = Normalize(p, k);
	double	n[3],
			t = ObserverDistance(u, k),
			l = Length3(u);

	if (l < 1e-300)
		return Identity();
	for (int i = 0; i < 3; i++) n[i] = u.x[i] / l;
	return Translation(n, -t, k);
}

static double SmoothStep(double e0, double e1, double x)
{
	double t = (x - e0) / (e1 - e0);
	t = (t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t));
	return t * t * (3.0 - 2.0 * t);
}

static V4 SliderScaled(const V4 &v, double aScale, int k)
{
	//	ScaleCenterpieceVertex() (CurvedSpacesRenderer.m), in double precision:  the object-size slider
	//	dilates an object about its center in the space's own geometry, and in a curved space writes
	//	its points on the hyperboloid or the 3-sphere, as the renderer's vertex buffers hold them.
	double	x = v.x[0], y = v.x[1], z = v.x[2], w = v.x[3],
			q, r, f;

	if (aScale == 1.0 || w <= 0.0)
		return v;
	q = sqrt(x*x + y*y + z*z) / w;
	if (q <= 0.0)
		return v;
	if (k < 0)
	{
		r = aScale * atanh(fmin(q, 0.999999));
		f = sinh(r) / (q * w);
		return MakeV4(f*x, f*y, f*z, cosh(r));
	}
	if (k > 0)
	{
		r = fmin(aScale * atan(q), 0.49 * M_PI);
		f = sin(r) / (q * w);
		return MakeV4(f*x, f*y, f*z, cos(r));
	}
	return MakeV4(aScale*x, aScale*y, aScale*z, w);
}

static double ScaledGlow(double aRadius, double aScale, int k)
{
	//	ScaledGlowRadius() (CurvedSpacesRenderer.m):  a glow's radius at its object's size
	return fmin(aRadius * aScale, k < 0 ? 2.2 : (k > 0 ? 0.45 * M_PI : 1.0e6));
}


//	Between double and the GPU's single precision

static float4x4 ToGPU(const M4 &a)
{
	float4x4 r;
	for (int j = 0; j < 4; j++)
		r.columns[j] = mk_float4((float) a.m[0][j], (float) a.m[1][j], (float) a.m[2][j], (float) a.m[3][j]);
	return r;
}
static M4 FromGPU(const float4x4 &a)
{
	M4 r;
	for (int j = 0; j < 4; j++)
		for (int i = 0; i < 4; i++)
			r.m[i][j] = (double) a.columns[j][i];
	return r;
}
static float4 ToGPU(const V4 &v)	{ return mk_float4((float) v.x[0], (float) v.x[1], (float) v.x[2], (float) v.x[3]); }
static V4 FromGPU(float4 v)			{ return MakeV4(v.x, v.y, v.z, v.w); }


//	The GPU functions' inputs

static CurvedSpacesUniformData			gUniforms;
static float4x4							gIdentity;
static const float4						gNoDotLight[2] = {};	//	no draw here has a light model for the steady dots
static std::vector<ObjectVarietyData>	gVariety(GPU_SCATTER_POOL_SIZE);

enum Mode	{ ModeSquare, ModeObjectGlows, ModeGlows, ModeSquares, NumModes };
static const char	*gModeName[NumModes]	= {"a square", "the quasar's glows", "a glow", "the spirals' squares"};
static const uint	gModeFlag[NumModes]		= {GPU_FADE_SQUARE, GPU_FADE_OBJECT_GLOWS, GPU_FADE_GLOWS, GPU_FADE_SQUARES};

static void SetPipeline(bool aGlowFlag, int k)
{
	gFogAndClipBoxType		= (k > 0 ? ShaderSphericalFogBoxFull : (k < 0 ? ShaderHyperbolicFogBoxFull : ShaderEuclideanFogBoxFull));
	gUseCubeMap				= false;
	gShapeOfSpaceFigure		= 0;
	gIrregularGalaxyValue	= false;
	gIrregularGalaxy		= false;
	gUsePlainTexture		= true;
	gEllipticalGalaxyValue	= aGlowFlag;
	gEllipticalGalaxy		= aGlowFlag;
	gUsePlainTextureSample	= ! aGlowFlag;
	gDotModeValue			= false;
	gDotMode				= false;
}

static void SetUniforms(int k, bool aReversedFlag)
{
	memset(&gUniforms, 0, sizeof(gUniforms));
	//	A plain perspective projection:  the fade and the wireframes don't depend on it.
	gUniforms.itsProjectionMatrixForBoxFull.columns[0] = mk_float4(1.0f, 0.0f, 0.0f, 0.0f);
	gUniforms.itsProjectionMatrixForBoxFull.columns[1] = mk_float4(0.0f, 1.25f, 0.0f, 0.0f);
	gUniforms.itsProjectionMatrixForBoxFull.columns[2] = mk_float4(0.0f, 0.0f, 1.0f, 1.0f);
	gUniforms.itsProjectionMatrixForBoxFull.columns[3] = mk_float4(0.0f, 0.0f, -0.01f, 0.0f);
	gUniforms.itsProjectionMatrixForBoxFront	= gUniforms.itsProjectionMatrixForBoxFull;
	gUniforms.itsProjectionMatrixForBoxBack		= gUniforms.itsProjectionMatrixForBoxFull;
	gUniforms.itsPointSizePx		= 3.0f;
	gUniforms.itsFogInverseLength	= 0.25f;
	gUniforms.itsBrightness			= 1.3f;
	gUniforms.itsDimmingFlag		= 1.0f;
	gUniforms.itsDimmingReference	= 0.5f;
	gUniforms.itsRedshiftLogScale	= (float)(1.0 / log(1.0 + 10.0));
	gUniforms.itsRedshiftColoring	= 1.0f;
	gUniforms.itsCurvature			= (float) k;
	gUniforms.itsReversedDepth		= (aReversedFlag ? 0.001f : 0.0f);
	gUniforms.itsImageWidthPx		= 1000.0f;
	gUniforms.itsImageHeightPx		= 800.0f;
}

static void SetVariety(double aSize)
{
	double	R[3][3];
	ObjectVarietyData	v;

	RandomRotation3(R);
	memset(&v, 0, sizeof(v));
	for (int j = 0; j < 3; j++)
		for (int i = 0; i < 3; i++)
			v.itsMatrix[3*j + i] = (float)(aSize * R[i][j]);	//	by columns
	v.itsLuminosity	= 1.0f;
	v.itsSize		= (float) aSize;
	v.itsFlattening	= 1.0f;
	v.itsTint[0] = v.itsTint[1] = v.itsTint[2] = 1.0f;
	v.itsVariant	= 0;
	for (size_t i = 0; i < gVariety.size(); i++)
		gVariety[i] = v;
}

static V4 Turned(const V4 &v, bool aVarietyFlag)	//	as the vertex function turns and scales the object's points
{
	if ( ! aVarietyFlag )
		return v;
	const float	*m = gVariety[0].itsMatrix;
	V4			r;
	for (int i = 0; i < 3; i++)
		r.x[i] = (double) m[i] * v.x[0] + (double) m[3 + i] * v.x[1] + (double) m[6 + i] * v.x[2];
	r.x[3] = v.x[3];
	return r;
}

static V4 Proper(const V4 &v)	//	DeSitterProperPoint(), in double precision
{
	double	q = v.x[3]*v.x[3] - (v.x[0]*v.x[0] + v.x[1]*v.x[1] + v.x[2]*v.x[2]);
	return MakeV4(v.x[0], v.x[1], v.x[2], sqrt(q > 0.0 ? q : 0.0));
}

static VertexOutput RunVertex(const ObjectPlacementData &p, const float4x4 &aTileToView, const float4x4 &aPlacement,
							  const float4 *aMesh, uint aVertexID, float4 aPosition, float3 aTexCoords, float4 aColor)
{
	VertexInput	in;
	uint		theSeed = 0u;
	uint2		theFill = uint2{0u, 0u};

	in.pos = aPosition;
	in.tex = aTexCoords;
	in.col = aColor;
	return CurvedSpacesVertexFunction(in, &aTileToView, gUniforms, &aPlacement, &theSeed, p, &theFill, gVariety.data(),
									  gNoDotLight, aMesh, 0u, aVertexID);
}

static bool SameOutputs(const VertexOutput &a, const VertexOutput &b, bool aColorFlag)
{
	//	every output to the bit, the color only if aColorFlag
	return SameBits(&a.position, &b.position, sizeof(a.position))
		&& SameBits(&a.texCoords, &b.texCoords, sizeof(a.texCoords))
		&& ( ! aColorFlag || SameBits(&a.color, &b.color, sizeof(a.color)) )
		&& SameBits(&a.depthCue, &b.depthCue, sizeof(a.depthCue))
		&& SameBits(&a.redshift, &b.redshift, sizeof(a.redshift))
		&& SameBits(&a.tint, &b.tint, sizeof(a.tint))
		&& a.slice == b.slice
		&& SameBits(&a.viewPosition, &b.viewPosition, sizeof(a.viewPosition))
		&& SameBits(&a.modelPosition, &b.modelPosition, sizeof(a.modelPosition))
#if DE_SITTER_CLIPS_AT_HORIZON
		&& SameBits(&a.clipDistance, &b.clipDistance, sizeof(a.clipDistance))
#endif
		&& a.lineFlag == b.lineFlag;
}


//	(a), (b) and (c):  the fade

struct FadeStats
{
	unsigned long long	itsParts,
						itsVertices,
						itsInside,		//	vertices with 0 < factor < 1
						itsGone,		//	vertices with factor 0
						itsOutside;		//	vertices with the outputs unchanged
	double				itsWorst;		//	the largest error as a share of its tolerance
	double				itsWorstError;
	unsigned long long	itsSquares;		//	the spirals' squares whose four vertices fade alike, to the bit
	unsigned long long	itsAntipodal,	//	spherical:  parts whose center lies beyond a quarter-turn from the observer
						itsBack;		//		and parts drawn in the back hemisphere's pass
};

static double DrawDistance(double R, int k, bool aProperFlag)
{
	//	The observer's distance from a part's center:  mostly near its outline, sometimes far.
	double	u = Unit(),
			d;
	if (u < 0.30)		d = R * Range(0.0, 0.5);
	else if (u < 0.65)	d = R * Range(0.5, 1.0);
	else if (u < 0.90)	d = R * Range(1.0, 3.0);
	else				d = R * Range(3.0, 30.0);
	if (k > 0 || aProperFlag)
		d = fmin(d, 3.0);	//	on the 3-sphere, short of the antipode
	if (k > 0 && ! aProperFlag && Pick(4) == 0)
		d = M_PI - d;		//	as near the part's antipode instead
	if (k < 0 && ! aProperFlag)
		d = fmin(d, 9.0);
	return d;
}

static void TestFade(int k, bool aProperFlag, Mode aMode, unsigned aNumParts, FadeStats *s)
{
	//	k:  the geometry, +1, 0 or -1.  aProperFlag:  the de Sitter view of a hyperbolic space (k = -1).
	int					kd = (aProperFlag ? 1 : k);	//	the geometry of the distances
	bool				theGlowFlag = (aMode == ModeObjectGlows || aMode == ModeGlows);
	char				theWhat[200];

	memset(s, 0, sizeof(*s));
	SetPipeline(theGlowFlag, k);

	for (unsigned part = 0; part < aNumParts; part++)
	{
		bool				thePlacementFlag	= ( ! aProperFlag && Pick(2) == 0 ),
							theVarietyFlag		= ( Pick(2) == 0 ),
							theReversedFlag		= ( k < 0 && Pick(2) == 0 ),	//	(the de Sitter view's own instances keep plain matrices)
							theShearedFlag		= ( theReversedFlag && ! aProperFlag ),
							theInsideFlag		= false;
		double				theSize				= 1.0,
							theSlider			= 1.0,
							a,
							e1[3], e2[3], n[3], R3[3][3];
		ObjectPlacementData	p;
		std::vector<V4>		theVertices;		//	the part's vertices, in the object's own coordinates, as the renderer's buffer holds them
		std::vector<float3>	theTexCoords;
		std::vector<float4>	theMesh;			//	the spirals' mesh, as the renderer's buffer holds it
		std::vector<uint>	theIDs;				//	each vertex's number in theMesh
		V4					theCenter;			//	the chosen part's center, in the coordinates where the distances are taken
		double				R;
		M4					Q = Identity(),
							T;
		float4x4			theGPUPlacement,
							theGPUTileToView;
		unsigned			theNumSquares = 1 + Pick(3),
							theTries;

		SetUniforms(k, theReversedFlag);

		memset(&p, 0, sizeof(p));
		p.itsLuminosity		= 0.8f;
		p.itsDeSitter		= GPU_PLACEMENT_OBJECTS | (aProperFlag ? GPU_DE_SITTER_PROPER_SIZE : 0u);
		p.itsVarietyMode	= (theVarietyFlag ? GPU_VARIETY_BY_OBJECT : GPU_VARIETY_NONE);
		p.itsCount			= (thePlacementFlag ? 1u : 0u);
		p.itsDotLight		= GPU_DOT_LIGHT_NONE;
		p.itsFadeMode		= gModeFlag[aMode];

		//	The object's placement in its tile:  an isometry that moves it up to 0.8.
		if (thePlacementFlag)
		{
			RandomDirection(n);
			RandomRotation3(R3);
			Q = Mul(Translation(n, Range(0.0, (k > 0 ? 0.5 : 0.8)), k), Rotation(R3));
		}
		theGPUPlacement	= ToGPU(Q);
		Q				= FromGPU(theGPUPlacement);	//	the parts' centers and outlines come from what the GPU gets

		//	The part, in the object's own coordinates:  made in the projective coordinates of the program's
		//	meshes (w = 1), dilated by the object-size slider as the renderer dilates them (in a curved
		//	space that writes them on the hyperboloid or the 3-sphere), in single precision, and turned
		//	and scaled by 1/2 to 2 by its variety.  In a hyperbolic space each point must stay inside
		//	the space, as the program's objects do:  a part that reaches beyond 0.9 of the way to the
		//	sphere at infinity, in the projective model, is made again.
		for (theTries = 0; theTries < 1000 && ! theInsideFlag; theTries++)
		{
			theVertices.clear();
			theTexCoords.clear();
			theMesh.clear();
			theIDs.clear();
			theSize		= (theVarietyFlag ? Range(0.5, 2.0) : 1.0);
			theSlider	= (Pick(2) == 0 ? Range(0.3, 3.0) : 1.0);
			SetVariety(theSize);
			p.itsFadeRadius = 0.0f;

			switch (aMode)
			{
				case ModeSquare:
					RandomDirection(e1);
					do { RandomDirection(e2); } while (fabs(e1[0]*e2[0] + e1[1]*e2[1] + e1[2]*e2[2]) > 0.9);
					{
						double	c = e1[0]*e2[0] + e1[1]*e2[1] + e1[2]*e2[2];
						for (int i = 0; i < 3; i++) e2[i] -= c * e1[i];
						c = 1.0 / sqrt(e2[0]*e2[0] + e2[1]*e2[1] + e2[2]*e2[2]);
						for (int i = 0; i < 3; i++) e2[i] *= c;
					}
					a = Range(0.01, 0.35);
					for (unsigned c = 0; c < 4; c++)
					{
						double	sc = (c < 2 ? -1.0 : 1.0),
								uc = ((c & 1) == 0 ? -1.0 : 1.0);
						theVertices.push_back(SliderScaled(MakeV4(a * (sc * e1[0] + uc * e2[0]), a * (sc * e1[1] + uc * e2[1]),
															  a * (sc * e1[2] + uc * e2[2]), 1.0), theSlider, k));
						theTexCoords.push_back(mk_float3((float)(0.5 * (sc + 1.0)), (float)(0.5 * (1.0 - uc)), 0.0f));
						theIDs.push_back(c);
					}
					break;

				case ModeObjectGlows:
					//	the quasar's three glows about the object's center, each glow's vertices holding its center,
					//	and its host galaxy's outline
					p.itsFadeRadius = (float) ScaledGlow(Range(0.05, 0.5), theSlider, k);
					for (unsigned g = 0; g < 3; g++)
					{
						float	theGlowRadius = (float) ScaledGlow(Range(0.02, 0.3), theSlider, k);
						for (unsigned c = 0; c < 3; c++)
						{
							theVertices.push_back(Origin());
							theTexCoords.push_back(mk_float3((float) Range(-1.0, 1.0), (float) Range(-1.0, 1.0), theGlowRadius));
							theIDs.push_back(3 * g + c);
						}
					}
					break;

				case ModeGlows:
				{
					V4		v;
					float	theGlowRadius;

					RandomDirection(n);
					a				= Range(0.0, 0.5);
					v				= SliderScaled(MakeV4(a * n[0], a * n[1], a * n[2], 1.0), theSlider, k);
					theGlowRadius	= (float) ScaledGlow(Range(0.01, 0.5), theSlider, k);
					for (unsigned c = 0; c < 4; c++)
					{
						theVertices.push_back(v);
						theTexCoords.push_back(mk_float3((float) Range(-1.2, 1.2), (float) Range(-1.2, 1.2), theGlowRadius));
						theIDs.push_back(c);
					}
					break;
				}

				case ModeSquares:
					//	several spirals in one mesh, as the cluster's:  corners (-,-), (-,+), (+,-), (+,+)
					for (unsigned q = 0; q < theNumSquares; q++)
					{
						double	ctr[3];
						RandomDirection(n);
						a = Range(0.0, 0.5);
						for (int i = 0; i < 3; i++) ctr[i] = a * n[i];
						RandomDirection(e1);
						do { RandomDirection(e2); } while (fabs(e1[0]*e2[0] + e1[1]*e2[1] + e1[2]*e2[2]) > 0.9);
						{
							double	c = e1[0]*e2[0] + e1[1]*e2[1] + e1[2]*e2[2];
							for (int i = 0; i < 3; i++) e2[i] -= c * e1[i];
							c = 1.0 / sqrt(e2[0]*e2[0] + e2[1]*e2[1] + e2[2]*e2[2]);
							for (int i = 0; i < 3; i++) e2[i] *= c;
						}
						a = Range(0.01, 0.2);
						for (unsigned c = 0; c < 4; c++)
						{
							double	sc = (c < 2 ? -1.0 : 1.0),
									uc = ((c & 1) == 0 ? -1.0 : 1.0);
							V4		v = FromGPU(ToGPU(SliderScaled(MakeV4(ctr[0] + a * (sc * e1[0] + uc * e2[0]), ctr[1] + a * (sc * e1[1] + uc * e2[1]),
																		  ctr[2] + a * (sc * e1[2] + uc * e2[2]), 1.0), theSlider, k)));
							theVertices.push_back(v);
							theTexCoords.push_back(mk_float3((float)(0.5 * (sc + 1.0)), (float)(0.5 * (1.0 - uc)), 0.0f));
							theIDs.push_back(4 * q + c);
							//	the renderer's vertex:  its position, then its texture coordinates and its color,
							//	which must never be read for the position (NaN here, so that a wrong read shows)
							theMesh.push_back(ToGPU(v));
							theMesh.push_back(mk_float4(NAN));
							theMesh.push_back(mk_float4(NAN));
						}
					}
					break;

				default:
					return;
			}
			for (size_t i = 0; i < theVertices.size(); i++)
				theVertices[i] = FromGPU(ToGPU(theVertices[i]));

			theInsideFlag = true;
			if (k < 0)
				for (size_t i = 0; i < theVertices.size(); i++)
				{
					V4	w = Turned(theVertices[i], theVarietyFlag);
					if ( ! (Length3(w) <= 0.9 * w.x[3]) )
						theInsideFlag = false;
				}
		}
		Check("the test couldn't make a part inside the hyperbolic space", theInsideFlag);

		//	The part that the observer comes near:  for the spirals, one of the squares, and the
		//	observer's distance taken from it (the other squares' factors are checked as well).
		unsigned	theChosen = (aMode == ModeSquares ? Pick(theNumSquares) : 0);

		//	Each vertex's part:  its center and its outline's radius, in the coordinates where the
		//	distances are taken (the tile's, or in the de Sitter view the 3-sphere's, before the instance's
		//	matrix, which is an isometry), from their definitions.
		auto Place = [&](const V4 &v) -> V4
		{
			V4 w = Turned(v, theVarietyFlag);
			if (aProperFlag)
				return Proper(w);
			return (thePlacementFlag ? Apply(Q, w) : w);
		};
		auto PartOf = [&](size_t i, V4 *aCenter, double *aRadius)
		{
			switch (aMode)
			{
				case ModeSquare:
					*aCenter = Place(Origin());
					*aRadius = Distance(*aCenter, Place(theVertices[i]), kd);
					break;
				case ModeObjectGlows:
					*aCenter = Place(Origin());
					*aRadius = (double) p.itsFadeRadius * (theVarietyFlag ? (double) gVariety[0].itsSize : 1.0);
					if (aProperFlag)
						*aRadius = asin(fmin(tanh(*aRadius), 1.0));
					break;
				case ModeGlows:
					*aCenter = Place(theVertices[i]);
					*aRadius = (double) theTexCoords[i].z * (theVarietyFlag ? (double) gVariety[0].itsSize : 1.0);
					if (aProperFlag)
						*aRadius = asin(fmin(tanh(*aRadius), 1.0));
					break;
				case ModeSquares:
				{
					//	the mean of the square's four corners, and the farthest corner's distance from it
					size_t	theFirst	= i - (i % 4);
					V4		u[4],
							theSum		= MakeV4(0.0, 0.0, 0.0, 0.0);
					for (int j = 0; j < 4; j++)
					{
						u[j]	= Normalize(Place(theVertices[theFirst + j]), kd);
						theSum	= Add(theSum, u[j]);
					}
					*aCenter = Normalize(theSum, kd);
					*aRadius = 0.0;
					for (int j = 0; j < 4; j++)
						*aRadius = fmax(*aRadius, Distance(*aCenter, u[j], kd));
					break;
				}
				default:
					break;
			}
		};
		PartOf(4 * theChosen, &theCenter, &R);

		//	The tile's matrix (in the de Sitter view, the instance's), which puts the part's center at
		//	the chosen distance from the observer, in a random direction, turned at random.  The expected
		//	values take it as it is, an isometry in double precision;  the GPU gets it in single precision
		//	(which far away in a hyperbolic space is no longer quite an isometry:  see FadeObserverDistance()),
		//	and with the reversed depth sheared, as the program's tiling group gives it.
		double	d = DrawDistance(R, k, aProperFlag);
		RandomDirection(n);
		RandomRotation3(R3);
		T = Mul(Translation(n, d, kd), Mul(Rotation(R3), MoveToOrigin(theCenter, kd)));
		if (theShearedFlag)
		{
			M4	S = T;	//	w - z in place of w (see "The reversed depth")
			for (int j = 0; j < 4; j++)
				S.m[3][j] = T.m[3][j] - T.m[2][j];
			theGPUTileToView = ToGPU(S);
		}
		else
			theGPUTileToView = ToGPU(T);

		//	In a spherical space, the front and back hemispheres' passes too, the back's with the antipodal
		//	map, as the renderer draws a space whose group lacks it (see CurvedSpacesProjection.c).
		//	The part's image there is the one that the light makes by going the long way around,
		//	which the fade takes at the same distance (see FadeObserverDistance()).
		if (k > 0 && ! aProperFlag)
		{
			if (ObserverDistance(Apply(T, theCenter), k) > 0.5 * M_PI)
				s->itsAntipodal++;
			switch (Pick(3))
			{
				case 0:		gFogAndClipBoxType = ShaderSphericalFogBoxFull;		break;
				case 1:		gFogAndClipBoxType = ShaderSphericalFogBoxFront;	break;
				default:	gFogAndClipBoxType = ShaderSphericalFogBoxBack;
							theGPUTileToView = ToGPU(Negated(T));
							s->itsBack++;
							break;
			}
		}

		//	Each vertex, with the fade on and off.
		std::vector<float4>	theFadedColors;
		s->itsParts++;
		for (size_t i = 0; i < theVertices.size(); i++)
		{
			V4				c;
			double			r,
							dd,
							f,
							theFactor,
							theSlope,
							theMargin,
							theTolerance,
							theError;
			float4			theColor	= mk_float4(0.75f, 0.5f, 0.25f, 0.875f);
			VertexOutput	theOn,
							theOff,
							theNone;
			uint			theSavedMode = p.itsFadeMode;

			PartOf(i, &c, &r);
			dd = FadeReferenceDistance(Apply(T, c), kd);
			f  = SmoothStep(0.5 * r, r, dd);

			gUniforms.itsInsideFade = 1.0f;
			theOn	= RunVertex(p, theGPUTileToView, theGPUPlacement, theMesh.data(), theIDs[i], ToGPU(theVertices[i]), theTexCoords[i], theColor);
			gUniforms.itsInsideFade = 0.0f;
			theOff	= RunVertex(p, theGPUTileToView, theGPUPlacement, theMesh.data(), theIDs[i], ToGPU(theVertices[i]), theTexCoords[i], theColor);
			gUniforms.itsInsideFade = 1.0f;
			p.itsFadeMode = GPU_FADE_NONE;
			theNone	= RunVertex(p, theGPUTileToView, theGPUPlacement, theMesh.data(), theIDs[i], ToGPU(theVertices[i]), theTexCoords[i], theColor);
			p.itsFadeMode = theSavedMode;
			gUniforms.itsInsideFade = 0.0f;
			s->itsVertices++;
			theFadedColors.push_back(theOn.color);

			snprintf(theWhat, sizeof(theWhat), "%s, %s%s:  with the fade on, the outputs other than the color change",
				(k > 0 ? "spherical" : (k < 0 ? (aProperFlag ? "de Sitter view" : "hyperbolic") : "flat")), gModeName[aMode],
				(theReversedFlag ? ", the reversed depth" : ""));
			Check(theWhat, SameOutputs(theOn, theOff, false));
			Check("with itsFadeMode GPU_FADE_NONE, the fade changes an output", SameOutputs(theNone, theOff, true));
			Check("with the fade off, the color isn't the vertex's", SameBits(&theOff.color, &theColor, sizeof(theColor)));

			//	The factor, from the color's four components.
			theFactor	= (double) theOn.color.x / (double) theColor.x;
			for (int j = 1; j < 4; j++)
				if ((double) theOn.color[j] != (double)(float)(theFactor * (double) theColor[j])
				 && fabs((double) theOn.color[j] / (double) theColor[j] - theFactor) > 1e-7)
				{
					Check("the color's components aren't scaled alike", false, (double) theOn.color[j] / (double) theColor[j], theFactor);
					break;
				}

			theSlope		= 3.0 / r;
			theMargin		= 4.0e-6 * (1.0 + dd + r);
			theTolerance	= 2.0e-6 + theSlope * theMargin;
			theError		= fabs(theFactor - f);
			snprintf(theWhat, sizeof(theWhat), "%s, %s%s%s%s:  the factor at d/R = %.6f, R = %.6g",
				(k > 0 ? "spherical" : (k < 0 ? (aProperFlag ? "de Sitter view" : "hyperbolic") : "flat")), gModeName[aMode],
				(thePlacementFlag ? ", placed" : ""), (theVarietyFlag ? ", turned and scaled" : ""),
				(theReversedFlag ? ", the reversed depth" : ""), dd / r, r);
			Check(theWhat, theError <= theTolerance, theFactor, f);
			if (theError / theTolerance > s->itsWorst)
			{
				s->itsWorst			= theError / theTolerance;
				s->itsWorstError	= theError;
			}

			if (dd >= r + theMargin)
			{
				s->itsOutside++;
				Check("outside the outline, the color changes", SameBits(&theOn.color, &theOff.color, sizeof(theOn.color)), theFactor, 1.0);
			}
			else
			if (dd <= 0.5 * r - theMargin)
			{
				s->itsGone++;
				Check("within half of the outline's radius, the part isn't gone", theOn.color.x == 0.0f && theOn.color.y == 0.0f
					&& theOn.color.z == 0.0f && theOn.color.w == 0.0f, theFactor, 0.0);
			}
			else
			if (theFactor > 0.0 && theFactor < 1.0)
				s->itsInside++;
		}

		//	A spiral's four vertices fade alike, to the bit (their colors here are the same), so that
		//	the square fades as one however the object-size slider has stretched it.
		if (aMode == ModeSquares)
			for (size_t q = 0; q + 3 < theFadedColors.size(); q += 4)
			{
				bool	theSameFlag = true;
				for (size_t j = 1; j < 4; j++)
					if ( ! SameBits(&theFadedColors[q + j], &theFadedColors[q], sizeof(float4)) )
						theSameFlag = false;
				Check("a spiral's four vertices don't fade alike", theSameFlag, theFadedColors[q + 1].x, theFadedColors[q].x);
				if (theSameFlag)
					s->itsSquares++;
			}
	}
}


//	(d):  the wireframes

static half4 RunFragment(const FragmentInput &f)
{
	texture2d<half>			thePlainTexture;
	texturecube<half>		theCubeMapTexture;
	texture2d_array<half>	theIrregularTexture;
	sampler					theSampler;

	gFragmentDiscarded = false;
	return CurvedSpacesFragmentFunction(f, gUniforms, thePlainTexture, theCubeMapTexture, theIrregularTexture, theSampler);
}

static void TestWireframes(int k, unsigned aNumVertices, unsigned long long *aNumLines)
{
	float4x4	theGPUTileToView,
				theGPUPlacement = gIdentity;
	double		n[3],
				R3[3][3];

	for (unsigned v = 0; v < aNumVertices; v++)
	{
		bool				theGlowFlag	= (Pick(2) == 0),
							theWhiteFlag	= (Pick(2) == 0),
							thePlacementFlag = (Pick(4) != 0);
		ObjectPlacementData	p;
		VertexOutput		theLines,
							theImage,
							theFaded,
							theFadedImage;
		float4				theColor,
							theExpected;
		float3				theTexCoords	= mk_float3((float) Range(-1.2, 1.2), (float) Range(-1.2, 1.2), (float) Range(0.02, 0.4));
		float4				thePosition		= mk_float4((float) Range(-0.3, 0.3), (float) Range(-0.3, 0.3), (float) Range(-0.3, 0.3), 1.0f);
		float				theLargest;

		SetPipeline(theGlowFlag, k);
		SetUniforms(k, false);
		gUniforms.itsLightBackground = (theWhiteFlag ? 1.0f : 0.0f);

		memset(&p, 0, sizeof(p));
		p.itsLuminosity	= 0.8f;
		p.itsDeSitter	= (thePlacementFlag ? GPU_PLACEMENT_OBJECTS : 0u);
		p.itsFadeMode	= (theGlowFlag ? GPU_FADE_GLOWS : GPU_FADE_SQUARE);

		switch (Pick(4))
		{
			case 0:		theColor = mk_float4(0.0f, 0.0f, 0.0f, (float) Unit());	break;	//	no color
			case 1:		theColor = mk_float4((float) Unit(), 0.0f, 0.0f, 0.0f);	break;	//	adds its light (alpha 0)
			default:	theColor = mk_float4((float) Unit(), (float) Unit(), (float) Unit(), (float) Unit());	break;
		}

		RandomDirection(n);
		RandomRotation3(R3);
		theGPUTileToView = ToGPU(Mul(Translation(n, Range(0.5, 2.0), k), Rotation(R3)));

		gUniforms.itsWireframe = 1.0f;
		theLines = RunVertex(p, theGPUTileToView, theGPUPlacement, nullptr, 0u, thePosition, theTexCoords, theColor);
		gUniforms.itsWireframe = 0.0f;
		theImage = RunVertex(p, theGPUTileToView, theGPUPlacement, nullptr, 0u, thePosition, theTexCoords, theColor);

		//	The image's color is the vertex's (on white, an elliptical galaxy's is brown).
		if ( ! thePlacementFlag )
		{
			Check("a draw that isn't a placement's gets the line flag", theLines.lineFlag == 0u, theLines.lineFlag, 0);
			Check("a draw that isn't a placement's changes with the wireframes on", SameOutputs(theLines, theImage, true));
			continue;
		}
		(*aNumLines)++;
		Check("a placement's draw doesn't get the line flag", theLines.lineFlag == 1u, theLines.lineFlag, 1);
		Check("an image gets the line flag", theImage.lineFlag == 0u, theImage.lineFlag, 0);
		{
			VertexOutput	a = theLines,
							b = theImage;
			a.lineFlag = b.lineFlag = 0u;
			Check("the wireframes change an output other than the color and the line flag", SameOutputs(a, b, false));
		}
		theLargest = fmaxf(theColor.x, fmaxf(theColor.y, theColor.z));
		if (theWhiteFlag)
			theExpected = mk_float4(0.0f, 0.0f, 0.0f, 1.0f);
		else
		if (theLargest > 0.0f)
			theExpected = mk_float4(theColor.x / theLargest, theColor.y / theLargest, theColor.z / theLargest, 1.0f);
		else
			theExpected = mk_float4(1.0f);
		for (int j = 0; j < 4; j++)
			Check(theWhiteFlag ? "on white, a line isn't opaque black" :
				  (theLargest > 0.0f ? "on black, a line isn't the vertex's color at full brightness, opaque" : "on black, a line without color isn't white"),
				  fabs((double) theLines.color[j] - (double) theExpected[j]) <= 1e-6, theLines.color[j], theExpected[j]);

		//	The Shape of Space figures keep their own.
		gShapeOfSpaceFigure = 70;
		gUniforms.itsWireframe = 1.0f;
		{
			VertexOutput	a = RunVertex(p, theGPUTileToView, theGPUPlacement, nullptr, 0u, thePosition, theTexCoords, theColor);
			gUniforms.itsWireframe = 0.0f;
			VertexOutput	b = RunVertex(p, theGPUTileToView, theGPUPlacement, nullptr, 0u, thePosition, theTexCoords, theColor);
			Check("a Shape of Space figure gets the line flag", a.lineFlag == 0u && SameOutputs(a, b, true), a.lineFlag, 0);
		}
		gShapeOfSpaceFigure = 0;

		//	The fade scales the lines' color as it scales the image's:  the observer at random distances
		//	from the glow's center or the square's (the object's center), inside its outline and near it.
		{
			V4			theFadeCenter	= (theGlowFlag ? FromGPU(thePosition) : Origin());
			double		theFadeRadius	= (theGlowFlag ? (double) theTexCoords.z : Distance(Origin(), FromGPU(thePosition), k)),
						theLineFactor,
						theImageFactor,
						theExpectedFactor,
						theImageLargest = 0.0;
			M4			T;
			float4x4	G;
			VertexOutput	theUnfadedImage;

			RandomDirection(n);
			T = Mul(Translation(n, theFadeRadius * Range(0.0, 1.2), k), Mul(Rotation(R3), MoveToOrigin(theFadeCenter, k)));
			G = ToGPU(T);
			theExpectedFactor = SmoothStep(0.5 * theFadeRadius, theFadeRadius, FadeReferenceDistance(Apply(T, theFadeCenter), k));
			gUniforms.itsInsideFade	= 1.0f;
			gUniforms.itsWireframe	= 1.0f;
			theFaded		= RunVertex(p, G, theGPUPlacement, nullptr, 0u, thePosition, theTexCoords, theColor);
			gUniforms.itsWireframe	= 0.0f;
			theFadedImage	= RunVertex(p, G, theGPUPlacement, nullptr, 0u, thePosition, theTexCoords, theColor);
			gUniforms.itsInsideFade	= 0.0f;
			theUnfadedImage	= RunVertex(p, G, theGPUPlacement, nullptr, 0u, thePosition, theTexCoords, theColor);

			//	A line's color is opaque, so its alpha is the factor itself.
			theLineFactor = (double) theFaded.color.w;
			for (int j = 0; j < 4; j++)
				theImageLargest = fmax(theImageLargest, (double) theUnfadedImage.color[j]);
			Check("with the fade on, a line loses the line flag", theFaded.lineFlag == 1u, theFaded.lineFlag, 1);
			Check("the fade doesn't scale a line's color as the image's", fabs(theLineFactor - theExpectedFactor) <= 1e-4,
				theLineFactor, theExpectedFactor);
			for (int j = 0; j < 4; j++)
				Check("the fade doesn't scale a line's color components alike",
					fabs((double) theFaded.color[j] - theLineFactor * (double) theLines.color[j]) <= 1e-6,
					theFaded.color[j], theLineFactor * (double) theLines.color[j]);
			if (theImageLargest > 0.0)
			{
				for (int j = 0; j < 4; j++)
				{
					theImageFactor = (double) theFadedImage.color[j] / theImageLargest;
					Check("the fade doesn't scale a line's color as the image's",
						fabs(theImageFactor - theLineFactor * (double) theUnfadedImage.color[j] / theImageLargest) <= 1e-6,
						theImageFactor, theLineFactor * (double) theUnfadedImage.color[j] / theImageLargest);
				}
			}
		}

		//	The fragment function:  the line's color times the depth cue, without the image.
		{
			FragmentInput	f;
			half4			theLine,
							theWithout;
			float			theCue = (float) Range(0.1, 1.5);

			memset(&f, 0, sizeof(f));
			f.texCoords		= mk_float3(0.9f, 0.9f, theTexCoords.z);	//	beyond the glow's edge (r² = 1.62)
			f.color			= theLines.color;
			f.depthCue		= theCue;
			f.redshift		= -1.0f;
			f.tint			= mk_float3(1.0f);
			f.slice			= 0u;
			f.viewPosition	= theLines.viewPosition;
			f.modelPosition	= theLines.modelPosition;
			f.lineFlag		= 1u;
			theLine = RunFragment(f);
			Check("a line's fragment is discarded", ! gFragmentDiscarded);
			if (theWhiteFlag)
				theExpected = mk_float4(1.0f - fminf(theCue, 1.0f), 1.0f - fminf(theCue, 1.0f), 1.0f - fminf(theCue, 1.0f), 1.0f);
			else
				theExpected = mk_float4(theCue * theLines.color.x, theCue * theLines.color.y, theCue * theLines.color.z, 1.0f);
			for (int j = 0; j < 4; j++)
				Check("a line's fragment isn't its color with the depth cue", fabs((double) theLine[j] - (double) theExpected[j]) <= 2e-6,
					theLine[j], theExpected[j]);

			//	The same fragment of the image:  a glow's is discarded there.
			f.color		= theImage.color;
			f.lineFlag	= 0u;
			theWithout	= RunFragment(f);
			if (theGlowFlag)
				Check("a glow's image isn't discarded beyond its edge", gFragmentDiscarded);
			(void) theWithout;
		}
	}
}

int main(void)
{
	static const int	theGeometries[3]	= {-1, 0, +1};
	static const char	*theNames[3]		= {"hyperbolic", "flat", "spherical"};
	unsigned long long	theLines = 0;

	memset(&gIdentity, 0, sizeof(gIdentity));
	gIdentity.columns[0] = mk_float4(1.0f, 0.0f, 0.0f, 0.0f);
	gIdentity.columns[1] = mk_float4(0.0f, 1.0f, 0.0f, 0.0f);
	gIdentity.columns[2] = mk_float4(0.0f, 0.0f, 1.0f, 0.0f);
	gIdentity.columns[3] = mk_float4(0.0f, 0.0f, 0.0f, 1.0f);
	SetVariety(1.0);

	printf("(a) the fade factor, against smoothstep(R/2, R, d) from the definitions;\n"
		   "(c) with the fade on, only the color changes, and with itsFadeMode GPU_FADE_NONE nothing does\n");
	for (int g = 0; g < 3; g++)
		for (int m = 0; m < NumModes; m++)
		{
			FadeStats	s;
			TestFade(theGeometries[g], false, (Mode) m, 1500, &s);
			printf("    %-10s  %-21s  %5llu parts, %6llu vertices:  %5llu fading, %5llu gone, %5llu unchanged outside;  "
				   "the largest error %.2g (%.2f of its tolerance)",
				theNames[g], gModeName[m], s.itsParts, s.itsVertices, s.itsInside, s.itsGone, s.itsOutside, s.itsWorstError, s.itsWorst);
			if (m == ModeSquares)
				printf(";  %llu squares faded as one", s.itsSquares);
			if (theGeometries[g] > 0)
				printf(";  %llu beyond a quarter-turn, %llu in the back hemisphere's pass", s.itsAntipodal, s.itsBack);
			printf("\n");
		}

	printf("(b) the de Sitter view of a hyperbolic space, the distances on the proper geometry's 3-sphere\n");
	for (int m = 0; m < NumModes; m++)
	{
		FadeStats	s;
		TestFade(-1, true, (Mode) m, 1500, &s);
		printf("    %-21s  %5llu parts, %6llu vertices:  %5llu fading, %5llu gone, %5llu unchanged outside;  "
			   "the largest error %.2g (%.2f of its tolerance)",
			gModeName[m], s.itsParts, s.itsVertices, s.itsInside, s.itsGone, s.itsOutside, s.itsWorstError, s.itsWorst);
		if (m == ModeSquares)
			printf(";  %llu squares faded as one", s.itsSquares);
		printf("\n");
	}

	printf("(d) the wireframes:  the line flag and the line color, the other outputs unchanged, and the fragments\n");
	for (int g = 0; g < 3; g++)
	{
		unsigned long long	theBefore = theLines;
		TestWireframes(theGeometries[g], 2000, &theLines);
		printf("    %-10s  %llu placements' vertices as lines, and other draws\n", theNames[g], theLines - theBefore);
	}

	printf("%llu checks, %llu failed\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
