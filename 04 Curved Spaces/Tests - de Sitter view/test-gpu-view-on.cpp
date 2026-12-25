//	test-gpu-view-on.cpp
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
//
//	Tests of the de Sitter view's GPU functions (and, since version 6.3.9, of the placements'
//	objects in every view:  part 8).  The program's real GPU source (converted by
//	support/gpu/metal2cpp.py, compiled with support/gpu/metal_shim.h) runs here on the CPU in
//	single precision, on instance matrices that the program's real C code makes
//	(CollectDeSitterObjects(), DeSitterProperPlacement(), ConvertMatrix44ToSIMD(),
//	MakeProjectionMatrix()), and its results are compared with a separate calculation
//	in long double precision.
//
//	usage:	test-gpu-view-on <space.gen> <build radius> [<space.gen> <build radius> ...]
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include "gpu_bridge.h"
#include "CurvedSpacesGPUFunctions.inc"	//	the GPU source as support/gpu/metal2cpp.py converts it (run-tests.sh puts it on the path);
										//	after the standard headers, because metal_shim.h defines "constant" and "device" as macros

typedef long double LD;

static unsigned long long	gChecks = 0, gFailures = 0;
static void Fail(const char *aWhat, double aValue, double anExpected)
{
	gFailures++;
	if (gFailures <= 40)
		printf("    FAIL  %s: %.9g, expected %.9g\n", aWhat, aValue, anExpected);
}
static void CheckNear(const char *aWhat, double aValue, double anExpected, double aTolerance)
{
	gChecks++;
	if ( ! (fabs(aValue - anExpected) <= aTolerance) )
		Fail(aWhat, aValue, anExpected);
}
static void CheckTrue(const char *aWhat, bool aCondition)
{
	gChecks++;
	if ( ! aCondition )
		Fail(aWhat, 0.0, 1.0);
}

static uint64_t gState = 0x13198A2E03707344ull;
static uint64_t Next()
{
	uint64_t z = (gState += 0x9E3779B97F4A7C15ull);
	z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
	z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
	return z ^ (z >> 31);
}
static double Unit()					{ return (double)(Next() >> 11) * (1.0 / 9007199254740992.0); }
static double Range(double a, double b)	{ return a + (b - a) * Unit(); }


//	------------------------------------------------------------------
//	The separate calculation
//	------------------------------------------------------------------

//	The map from the optical geometry to the proper geometry, for a point of the hyperboloid.
static void Phi(const LD p[4], LD q[4])
{
	q[0] = p[0] / p[3];  q[1] = p[1] / p[3];  q[2] = p[2] / p[3];  q[3] = 1.0L / p[3];
}

struct Frame
{
	LD	C[4],		//	the object's center on the 3-sphere
		f[3][4],	//	the unit vectors there along the object's axes
		coshD,		//	cosh of the object's optical distance
		stretch[3];	//	cosh d times the length of the derivative of Phi along each axis (1 if Phi shrinks lengths by 1/cosh d)
};

//	The frame comes from the optical placement by following the object's axes a short way
//	in hyperbolic space and seeing where Phi takes the points:  a numerical derivative,
//	which uses no formula of the program's.
static void MakeFrame(const double T[4][4], Frame &F)
{
	LD	c[4];
	for (int j = 0; j < 4; j++) c[j] = T[3][j];
	Phi(c, F.C);
	F.coshD = c[3];
	for (int i = 0; i < 3; i++)
	{
		LD	d[2][4];
		for (int pass = 0; pass < 2; pass++)
		{
			LD e = (pass == 0 ? 1.0e-3L : 0.5e-3L), a[4], b[4], pa[4], pb[4];
			for (int j = 0; j < 4; j++)
			{
				a[j] = c[j] * coshl(e) + (LD) T[i][j] * sinhl(e);
				b[j] = c[j] * coshl(e) - (LD) T[i][j] * sinhl(e);
			}
			Phi(a, pa);  Phi(b, pb);
			for (int j = 0; j < 4; j++) d[pass][j] = (pa[j] - pb[j]) / (2.0L * e);
		}
		LD n = 0.0L;
		for (int j = 0; j < 4; j++) { F.f[i][j] = (4.0L * d[1][j] - d[0][j]) / 3.0L;  n += F.f[i][j] * F.f[i][j]; }
		n = sqrtl(n);
		F.stretch[i] = n * F.coshD;
		for (int j = 0; j < 4; j++) F.f[i][j] /= n;
	}
}

//	The place on the 3-sphere of the point with Klein coordinates k in the object's own
//	coordinates:  at distance asin|k| from the object's center, in the direction of k.
static void ProperPoint(const Frame &F, const LD k[3], LD V[4])
{
	LD k2 = k[0]*k[0] + k[1]*k[1] + k[2]*k[2];
	LD kn = sqrtl(k2);
	LD rho = asinl(kn);
	for (int j = 0; j < 4; j++)
	{
		LD dir = (kn > 0.0L ? (k[0] * F.f[0][j] + k[1] * F.f[1][j] + k[2] * F.f[2][j]) / kn : 0.0L);
		V[j] = cosl(rho) * F.C[j] + sinl(rho) * dir;
	}
}

static LD Dot4(const LD a[4], const LD b[4])	{ return a[0]*b[0] + a[1]*b[1] + a[2]*b[2] + a[3]*b[3]; }


//	------------------------------------------------------------------
//	The draw
//	------------------------------------------------------------------

static CurvedSpacesUniformData	gUniforms;
static double					gProjection[4][4];	//	acts on row vectors
static float4x4					gIdentity;
static const float4						gNoMeshVertices[12] = {};	//	version 6.3.10:  a mesh for the fade of objects you are inside, never read here (no draw has GPU_FADE_SQUARES)
static const float4						gNoDotLight[2] = {};	//	version 6.3.9:  the steady dots' light tables, never read here (no draw has a light model)
static std::vector<ObjectVarietyData>	gVariety(GPU_SCATTER_POOL_SIZE);
static std::vector<double>				gVarietyMatrix(9 * GPU_SCATTER_POOL_SIZE);	//	the same turns and sizes, in double precision

static void SetPipeline(uint aType, bool anEllipticalFlag)
{
	gFogAndClipBoxType		= aType;
	gUseCubeMap				= false;
	gShapeOfSpaceFigure		= 0;
	gIrregularGalaxyValue	= false;
	gIrregularGalaxy		= false;
	gUsePlainTexture		= true;
	gEllipticalGalaxyValue	= anEllipticalFlag;
	gEllipticalGalaxy		= anEllipticalFlag;
	gUsePlainTextureSample	= ! anEllipticalFlag;
}

static void SetUniforms(int aSpaceType, float aCurvature, float aDistanceLaw, bool aDimmingFlag)
{
	float	theGPUMatrix[16];

	memset(&gUniforms, 0, sizeof(gUniforms));
	BridgeProjection(1000.0, 800.0, 1.0, aSpaceType, gProjection, theGPUMatrix);
	memcpy(&gUniforms.itsProjectionMatrixForBoxFull, theGPUMatrix, sizeof(theGPUMatrix));
	gUniforms.itsPointSizePx		= 3.0f;
	gUniforms.itsFogInverseLength	= 0.25f;
	gUniforms.itsBrightness			= 1.3f;
	gUniforms.itsDimmingFlag		= (aDimmingFlag ? 1.0f : 0.0f);
	gUniforms.itsDimmingReference	= 0.5f;
	gUniforms.itsRedshiftLogScale	= (float)(1.0 / log(1.0 + 10.0));
	gUniforms.itsLightBackground	= 0.0f;
	gUniforms.itsRedshiftColoring	= 1.0f;
	gUniforms.itsCurvature			= aCurvature;
	gUniforms.itsDistanceLaw		= aDistanceLaw;
}

static ObjectPlacementData Placement(uint aDeSitterFlags, uint aVarietyMode)
{
	ObjectPlacementData	p;

	memset(&p, 0, sizeof(p));
	p.itsLuminosity		= 0.8f;
	p.itsVarietyMode	= aVarietyMode;
	p.itsDeSitter		= aDeSitterFlags;
	return p;
}

static VertexOutput RunVertex(const float4x4 &aMatrix, uint anEntry, const ObjectPlacementData &p, float4 aPosition, float3 aTex)
{
	VertexInput	in;
	uint		theSeed = anEntry;
	uint2		theFill = uint2{0u, 0u};

	in.pos = aPosition;
	in.tex = aTex;
	in.col = mk_float4(1.0f);
	return CurvedSpacesVertexFunction(in, &aMatrix, gUniforms, &gIdentity, &theSeed, p, &theFill, gVariety.data(), gNoDotLight, gNoMeshVertices, 0u, 0u);
}

static float4x4 GPUMatrix(const float m[16])
{
	float4x4 r;
	memcpy(&r, m, 16 * sizeof(float));
	return r;
}

//	What the projection did, undone:  from a clip position and a clip distance, the point U
//	of the 3-sphere (not normalized) and the fourth coordinate the vertex was drawn with.
static void Unproject(const VertexOutput &out, LD U[4], LD &aDrawnW)
{
	//	clip = (x, y, z, w) · P  with  P[0][0], P[1][1], P[2][2] = b, P[2][3] = 1, P[3][2] = −a
	U[0] = (LD) out.position.x / gProjection[0][0];
	U[1] = (LD) out.position.y / gProjection[1][1];
	U[2] = (LD) out.position.w;
	U[3] = (LD) out.clipDistance;
	aDrawnW = ((LD) out.position.z - gProjection[2][2] * (LD) out.position.w) / gProjection[3][2];
}


//	------------------------------------------------------------------
//	1.  A vertex of an object
//	------------------------------------------------------------------

struct Worst { double clip = 0, depth = 0, cue = 0, redshift = 0, wall = 0, norm = 0; };

static void TestObjectVertex(const BridgeObject &anObject, const Frame &F, const LD k[3], float aScale,
	uint aVarietyMode, Worst &aWorst, bool aCheckWall)
{
	//	The vertex with Klein coordinates k in the object's own coordinates, before the variety's turn and size.
	LD	kv[3], V[4], theClipRef[4], theDrawnW, U[4];
	uint	theEntry = anObject.entry & (GPU_SCATTER_POOL_SIZE - 1);

	for (int a = 0; a < 3; a++)
	{
		if (aVarietyMode != GPU_VARIETY_NONE)	//	the variety's matrix, by columns
			kv[a] = gVarietyMatrix[9*theEntry + 0 + a] * k[0] + gVarietyMatrix[9*theEntry + 3 + a] * k[1] + gVarietyMatrix[9*theEntry + 6 + a] * k[2];
		else
			kv[a] = k[a];
	}
	ProperPoint(F, kv, V);

	ObjectPlacementData	p = Placement(GPU_DE_SITTER_PROPER_SIZE, aVarietyMode);
	float4				thePosition = mk_float4((float) k[0] * aScale, (float) k[1] * aScale, (float) k[2] * aScale, aScale);
	VertexOutput		out = RunVertex(GPUMatrix(anObject.properGPU), theEntry, p, thePosition, mk_float3(0.0f, 0.0f, 0.1f));

	//	The vertex is drawn where the optical geometry has V:  at (V.xyz, |V|) = (V.xyz, 1), times the scale.
	LD	h[4] = {V[0], V[1], V[2], 1.0L};
	for (int j = 0; j < 4; j++)
	{
		theClipRef[j] = 0.0L;
		for (int i = 0; i < 4; i++)
			theClipRef[j] += h[i] * (LD) gProjection[i][j];
	}
	float	c[4] = {out.position.x, out.position.y, out.position.z, out.position.w};
	for (int j = 0; j < 4; j++)
	{
		double e = fabs((double)(c[j] / aScale - theClipRef[j]));
		if (e > aWorst.clip) aWorst.clip = e;
		CheckNear("clip position", c[j] / aScale, (double) theClipRef[j], 4.0e-6);
	}
	CheckNear("clip distance", out.clipDistance / aScale, (double) V[3], 2.0e-6);

	//	the drawn fourth coordinate is |U|
	Unproject(out, U, theDrawnW);
	LD	n = sqrtl(Dot4(U, U));
	if (fabsl(theDrawnW / n - 1.0L) > aWorst.norm) aWorst.norm = (double) fabsl(theDrawnW / n - 1.0L);
	CheckNear("drawn w over |U|", (double)(theDrawnW / n), 1.0, 2.0e-3);

	//	in front of the observer:  the depth, and the same picture as a wall's point there
	if (V[2] > 0.02L)
	{
		LD	theDepthRef = (LD) gProjection[2][2] + (LD) gProjection[3][2] / V[2];
		double e = fabs((double)((LD) out.position.z / (LD) out.position.w - theDepthRef));
		if (e > aWorst.depth) aWorst.depth = e;
		CheckNear("depth", out.position.z / out.position.w, (double) theDepthRef, 3.0e-6);

		if (aCheckWall && V[3] > 0.004L)
		{
			//	The point of hyperbolic space that V is, drawn as the walls are drawn.
			ObjectPlacementData	q = Placement(0u, GPU_VARIETY_NONE);
			float4				thePoint = mk_float4((float)(V[0] / V[3]), (float)(V[1] / V[3]), (float)(V[2] / V[3]), (float)(1.0L / V[3]));
			VertexOutput		wall = RunVertex(gIdentity, 0u, q, thePoint, mk_float3(0.0f, 0.0f, 0.1f));
			double	ex = fabs((double) wall.position.x / wall.position.w - (double) out.position.x / out.position.w),
					ey = fabs((double) wall.position.y / wall.position.w - (double) out.position.y / out.position.w),
					ez = fabs((double) wall.position.z / wall.position.w - (double) out.position.z / out.position.w);
			double	theScaleXY = 1.0 + fabs((double) out.position.x / out.position.w) + fabs((double) out.position.y / out.position.w);
			if (ex / theScaleXY > aWorst.wall) aWorst.wall = ex / theScaleXY;
			if (ey / theScaleXY > aWorst.wall) aWorst.wall = ey / theScaleXY;
			if (ez > aWorst.wall) aWorst.wall = ez;
			CheckNear("wall point x", ex / theScaleXY, 0.0, 2.0e-5);
			CheckNear("wall point y", ey / theScaleXY, 0.0, 2.0e-5);
			CheckNear("wall point depth", ez, 0.0, 3.0e-6);
			CheckNear("wall point redshift", wall.redshift, out.redshift, 2.0e-4);
		}
	}

	//	the depth cues:  brightness, luminosity and fog, and no inverse-square factor
	//	(with one of the metric's two laws and inverse-square dimming on, 1/(z + 1)⁴ instead,
	//	and z + 1 = 1/V[3])
	if (V[3] > 0.002L)
	{
		LD		d = acoshl(1.0L / V[3]);
		double	theLuminosity = 0.8 * (aVarietyMode != GPU_VARIETY_NONE ? gVariety[theEntry].itsLuminosity : 1.0),
				theCueRef = 1.3 * theLuminosity * exp(-0.25 * (double) d),
				theRedshiftRef = fmin((double) logl(1.0L / V[3]) / log(11.0), 1.0),
				theCueTolerance = 2.0e-4;
		if (gUniforms.itsDimmingFlag != 0.0f && gUniforms.itsDistanceLaw > 3.5f)
		{
			theCueRef		*= (double)(V[3] * V[3] * V[3] * V[3]);
			theCueTolerance	+= 1.0e-6 / (double) V[3];	//	the vertex's own V[3] is known to about 1 part in 10⁷ of 1
		}
		double	e = fabs(out.depthCue / theCueRef - 1.0);
		if (e > aWorst.cue) aWorst.cue = e;
		CheckNear("depth cue", out.depthCue / theCueRef, 1.0, theCueTolerance);
		e = fabs(out.redshift - theRedshiftRef);
		if (e > aWorst.redshift) aWorst.redshift = e;
		CheckNear("redshift", out.redshift, theRedshiftRef, 2.0e-4);
	}
	else if (V[3] < -1.0e-5L)
	{
		CheckTrue("beyond the horizon, the clip distance is negative", out.clipDistance < 0.0f);
		CheckNear("beyond the horizon, redshift", out.redshift, 1.0, 1.0e-6);
	}
}

static void FibonacciPoint(unsigned i, unsigned n, LD aRadius, LD k[3])
{
	LD	z = 1.0L - (2.0L * i + 1.0L) / n,
		r = sqrtl(1.0L - z * z),
		phi = 2.399963229728653L * i;
	k[0] = aRadius * r * cosl(phi);  k[1] = aRadius * r * sinl(phi);  k[2] = aRadius * z;
}

static void TestObject(const BridgeObject &anObject, Worst &aWorst, double &aWorstFrame)
{
	Frame	F;
	LD		k[3];

	MakeFrame(anObject.optical, F);

	//	DeSitterProperPlacement() against the numerical frame:  its rows are the frame and the center,
	//	and the map shrinks lengths by 1/cosh d in every direction.
	for (int i = 0; i < 3; i++)
	{
		CheckNear("conformal factor", (double) F.stretch[i], 1.0, 1.0e-7);
		for (int j = 0; j < 4; j++)
		{
			double e = fabs(anObject.proper[i][j] - (double) F.f[i][j]);
			if (e > aWorstFrame) aWorstFrame = e;
			CheckNear("proper placement, axis", anObject.proper[i][j], (double) F.f[i][j], 1.0e-7);
		}
	}
	for (int j = 0; j < 4; j++)
		CheckNear("proper placement, center", anObject.proper[3][j], (double) F.C[j], 1.0e-12);
	for (int i = 0; i < 4; i++)
		for (int j = 0; j <= i; j++)
		{
			double s = 0.0;
			for (int a = 0; a < 4; a++) s += anObject.proper[i][a] * anObject.proper[j][a];
			CheckNear("proper placement is a rotation", s, (i == j ? 1.0 : 0.0), 1.0e-8);
		}

	//	vertices of small and large objects, in three forms of homogeneous coordinates, with and without variety
	static const LD		theRadii[4] = {0.01L, 0.05L, 0.3L, 0.8L};
	for (int r = 0; r < 4; r++)
		for (unsigned i = 0; i < 14; i++)
		{
			FibonacciPoint(i, 14, theRadii[r], k);
			float theScale = (i % 3 == 0 ? 1.0f : (i % 3 == 1 ? (float)(1.0L / sqrtl(1.0L - theRadii[r] * theRadii[r])) : 2.5f));
			TestObjectVertex(anObject, F, k, theScale, GPU_VARIETY_NONE, aWorst, true);
			if (theRadii[r] < 0.4L)	//	the variety's size is up to 2
				TestObjectVertex(anObject, F, k, theScale, GPU_VARIETY_BY_INSTANCE, aWorst, true);
		}
	k[0] = k[1] = k[2] = 0.0L;
	TestObjectVertex(anObject, F, k, 1.0f, GPU_VARIETY_NONE, aWorst, true);
}


//	------------------------------------------------------------------
//	2.  The size law
//	------------------------------------------------------------------

static void MakeTestObject(double aCoshD, BridgeObject &anObject)
{
	//	an object at the distance with the given cosh, in a random direction, turned at random
	double	d = acosh(aCoshD), a[3], n, q[4];
	double	B[4][4], R1[4][4], R2[4][4], M[4][4];

	//	two random rotations of 3-space, from quaternions, and a translation along the first axis
	for (int pass = 0; pass < 2; pass++)
	{
		double (*R)[4] = (pass == 0 ? R1 : R2);
		do { n = 0.0; for (int i = 0; i < 4; i++) { q[i] = Range(-1.0, 1.0); n += q[i]*q[i]; } } while (n < 0.01 || n > 1.0);
		n = sqrt(n);
		double w = q[0]/n, x = q[1]/n, y = q[2]/n, z = q[3]/n;
		memset(R, 0, 16 * sizeof(double));
		R[0][0] = 1-2*(y*y+z*z);	R[0][1] = 2*(x*y+w*z);		R[0][2] = 2*(x*z-w*y);
		R[1][0] = 2*(x*y-w*z);		R[1][1] = 1-2*(x*x+z*z);	R[1][2] = 2*(y*z+w*x);
		R[2][0] = 2*(x*z+w*y);		R[2][1] = 2*(y*z-w*x);		R[2][2] = 1-2*(x*x+y*y);
		R[3][3] = 1.0;
	}
	(void) a;
	memset(B, 0, sizeof(B));
	B[0][0] = cosh(d);  B[0][3] = sinh(d);  B[3][0] = sinh(d);  B[3][3] = cosh(d);  B[1][1] = B[2][2] = 1.0;
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++)
		{
			M[i][j] = 0.0;
			for (int s = 0; s < 4; s++)
				for (int t = 0; t < 4; t++)
					M[i][j] += R1[i][s] * B[s][t] * R2[t][j];
		}
	memcpy(anObject.optical, M, sizeof(M));
	anObject.plain			= 1;
	anObject.coshDistance	= M[3][3];
	anObject.entry			= (unsigned)(Next() & 1023);
	BridgeProperPlacement(M, anObject.proper, anObject.properGPU, anObject.opticalGPU);
}

static double AngularRadius(const BridgeObject &anObject, const float m[16], uint aDeSitterFlags, LD aKleinRadius)
{
	//	the largest angle on the sky between the object's center and the vertices of a ball
	//	of the given Klein radius about it, from what the vertex function puts out
	const unsigned		n = 40000;
	ObjectPlacementData	p = Placement(aDeSitterFlags, GPU_VARIETY_NONE);
	float4x4			theMatrix = GPUMatrix(m);
	VertexOutput		c = RunVertex(theMatrix, 0u, p, mk_float4(0.0f, 0.0f, 0.0f, 1.0f), mk_float3(0.0f, 0.0f, 0.1f));
	LD	dc[3] = {(LD) c.position.x / gProjection[0][0], (LD) c.position.y / gProjection[1][1], (LD) c.position.w},
		nc = sqrtl(dc[0]*dc[0] + dc[1]*dc[1] + dc[2]*dc[2]),
		theLargest = 0.0L, k[3];

	for (unsigned i = 0; i < n; i++)
	{
		FibonacciPoint(i, n, aKleinRadius, k);
		VertexOutput	v = RunVertex(theMatrix, 0u, p, mk_float4((float) k[0], (float) k[1], (float) k[2], 1.0f), mk_float3(0.0f, 0.0f, 0.1f));
		LD	dv[3] = {(LD) v.position.x / gProjection[0][0], (LD) v.position.y / gProjection[1][1], (LD) v.position.w},
			nv = sqrtl(dv[0]*dv[0] + dv[1]*dv[1] + dv[2]*dv[2]),
			cr[3] = {dc[1]*dv[2] - dc[2]*dv[1], dc[2]*dv[0] - dc[0]*dv[2], dc[0]*dv[1] - dc[1]*dv[0]},
			theAngle = atan2l(sqrtl(cr[0]*cr[0] + cr[1]*cr[1] + cr[2]*cr[2]), dc[0]*dv[0] + dc[1]*dv[1] + dc[2]*dv[2]);
		(void) nc; (void) nv;
		if (theAngle > theLargest) theLargest = theAngle;
	}
	return (double) theLargest;
}

static void TestSizeLaw()
{
	static const double	theCosh[7] = {1.2, 2.0, 4.0, 8.0, 15.0, 50.0, 200.0};
	static const double	theKlein[2] = {0.05, 0.004};

	printf("2. The size law:  a ball of Klein radius k (in its own coordinates) at distance d\n");
	printf("     z + 1 = cosh d     k      de Sitter view      asin(k/tanh d)    Weeks' geometry    asin(sinh(atanh k)/sinh d)\n");
	for (int r = 0; r < 2; r++)
		for (int i = 0; i < 7; i++)
		{
			BridgeObject	theObject;
			double			d = acosh(theCosh[i]), k = theKlein[r];

			if (k / tanh(d) >= 1.0)
				continue;
			MakeTestObject(theCosh[i], theObject);
			double	theProper	= AngularRadius(theObject, theObject.properGPU,  GPU_DE_SITTER_PROPER_SIZE, k),
					thePlain	= AngularRadius(theObject, theObject.opticalGPU, 0u, k),
					theProperRef	= asin(k / tanh(d)),
					thePlainRef		= asin(sinh(atanh(k)) / sinh(d));
			printf("     %8.1f       %6.3f   %14.8f   %14.8f   %14.8f   %14.8f\n", theCosh[i], k, theProper, theProperRef, thePlain, thePlainRef);
			//	(The sample of the ball's surface reaches its outline to within about 1 part in 10⁴ of the radius.)
			CheckNear("angular radius, de Sitter view", theProper / theProperRef, 1.0, 3.0e-4);
			CheckNear("angular radius, Weeks' geometry", thePlain / thePlainRef, 1.0, 3.0e-4 + 2.0e-7 * theCosh[i] * theCosh[i] / k);
		}
}


//	------------------------------------------------------------------
//	3.  The elliptical galaxy
//	------------------------------------------------------------------

static void TestGalaxy(const BridgeObject &anObject, bool aVarietyFlag, double &aWorst, double &aWorstCue)
{
	Frame	F;
	LD		km[3], Vm[4];
	uint	theEntry = anObject.entry & (GPU_SCATTER_POOL_SIZE - 1);
	uint	theMode = (aVarietyFlag ? (GPU_VARIETY_BY_INSTANCE | GPU_VARIETY_FLATTEN) : GPU_VARIETY_NONE);

	MakeFrame(anObject.optical, F);

	//	the galaxy's center in the object's coordinates:  the object's center, or a member of a cluster away from it
	for (int m = 0; m < 3; m++)
	{
		LD	kraw[3] = {0.0L, 0.0L, 0.0L};
		if (m > 0) { kraw[0] = Range(-0.2, 0.2); kraw[1] = Range(-0.2, 0.2); kraw[2] = Range(-0.2, 0.2); }
		for (int a = 0; a < 3; a++)
			km[a] = (aVarietyFlag ?
				gVarietyMatrix[9*theEntry + 0 + a] * kraw[0] + gVarietyMatrix[9*theEntry + 3 + a] * kraw[1] + gVarietyMatrix[9*theEntry + 6 + a] * kraw[2] :
				kraw[a]);
		ProperPoint(F, km, Vm);

		//	the galaxy's radius, short axis and axis ratio
		double	theSize = (aVarietyFlag ? gVariety[theEntry].itsSize : 1.0),
				theRho = 0.07 * theSize,
				q = (aVarietyFlag ? gVariety[theEntry].itsFlattening : 1.0);
		LD		a3[3] = {0.0L, 0.0L, 1.0L}, Ax[4], t[4], sky[4];
		if (aVarietyFlag)	//	the third column of the variety's matrix, over its size
			for (int a = 0; a < 3; a++) a3[a] = gVarietyMatrix[9*theEntry + 6 + a] / theSize;
		for (int j = 0; j < 4; j++) Ax[j] = a3[0] * F.f[0][j] + a3[1] * F.f[1][j] + a3[2] * F.f[2][j];
		LD	s = Dot4(Ax, Vm);
		for (int j = 0; j < 4; j++) Ax[j] -= s * Vm[j];					//	tangent to the 3-sphere at the galaxy
		LD	an = sqrtl(Dot4(Ax, Ax));
		//	the unit tangent vector at the galaxy towards the observer at (0, 0, 0, 1)
		LD	tn = sqrtl(1.0L - Vm[3] * Vm[3]);
		for (int j = 0; j < 4; j++) t[j] = ((j == 3 ? 1.0L : 0.0L) - Vm[3] * Vm[j]) / tn;
		LD	cosi = Dot4(Ax, t) / an;
		for (int j = 0; j < 4; j++) sky[j] = Ax[j] / an - cosi * t[j];
		LD	sin2 = Dot4(sky, sky),
			ratio = (q < 0.999 && sin2 > 1.0e-6L ? sqrtl(cosi * cosi + (LD) q * q * sin2) : 1.0L);
		if (sin2 > 0.0L) { LD sn = sqrtl(sin2); for (int j = 0; j < 4; j++) sky[j] /= sn; }

		ObjectPlacementData	p = Placement(GPU_DE_SITTER_PROPER_SIZE, theMode);
		float4		thePosition = mk_float4((float) kraw[0], (float) kraw[1], (float) kraw[2], 1.0f);
		LD			tau[2][4];
		for (int corner = 0; corner < 6; corner++)
		{
			static const double	uv[6][2] = {{1.0, 0.0}, {0.0, 1.0}, {-1.0, 0.0}, {0.0, -1.0}, {0.6, 0.8}, {-0.8, 0.6}};
			VertexOutput	out = RunVertex(GPUMatrix(anObject.properGPU), theEntry, p, thePosition,
										mk_float3((float) uv[corner][0], (float) uv[corner][1], 0.07f));
			LD	U[4], theDrawnW, W[4];
			Unproject(out, U, theDrawnW);
			LD	n = sqrtl(Dot4(U, U));
			for (int j = 0; j < 4; j++) W[j] = U[j] / n;

			//	its distance from the galaxy's center:  tan = sinh ρ √(u² + (ratio v)²)
			LD	theCos = Dot4(W, Vm), theSin = sqrtl(fmaxl(1.0L - theCos * theCos, 0.0L)),
				theTanRef = sinhl((LD) theRho) * sqrtl(uv[corner][0] * uv[corner][0] + ratio * ratio * uv[corner][1] * uv[corner][1]);
			double	e = fabs((double)(theSin / theCos / theTanRef - 1.0L));
			if (e > aWorst) aWorst = e;
			CheckNear("galaxy: radius", (double)(theSin / theCos / theTanRef), 1.0, 3.0e-4);

			//	the direction from the center to the vertex:  across the line of sight
			LD	tv[4];
			for (int j = 0; j < 4; j++) tv[j] = (W[j] - theCos * Vm[j]) / theSin;
			if (tn > 1.0e-9L)	//	(a galaxy centered on the observer has no line of sight)
				CheckNear("galaxy: disk faces the observer", (double) Dot4(tv, t), 0.0, 3.0e-4);
			if (corner < 2)
				for (int j = 0; j < 4; j++) tau[corner][j] = tv[j];
			if (ratio < 0.9999L)
			{
				//	the short axis lies along the galaxy's axis on the sky
				if (corner == 1) CheckNear("galaxy: short axis", (double) fabsl(Dot4(tv, sky)), 1.0, 3.0e-4);
				if (corner == 0) CheckNear("galaxy: long axis",  (double) Dot4(tv, sky), 0.0, 3.0e-4);
			}
			CheckNear("galaxy: the disk lies at the center's distance", out.clipDistance, (float) Vm[3] * (float) 1.0, 2.0e-6 + 1.0 * fabs((double)(n - 1.0L)));

			//	the depth cues at the vertex, whose distance d has cosh d = |U| / U.w:  brightness, luminosity and fog,
			//	no inverse-square factor, and 1/(z + 1)⁴ with one of the metric's two laws and inverse-square dimming on
			if (U[3] > 0.002L * n)
			{
				LD		theCosh = n / U[3],
						d = acoshl(fmaxl(theCosh, 1.0L));
				double	theLuminosity = 0.8 * (aVarietyFlag ? gVariety[theEntry].itsLuminosity : 1.0),
						theCueRef = 1.3 * theLuminosity * exp(-0.25 * (double) d),
						theCueTolerance = 3.0e-4;
				if (gUniforms.itsDimmingFlag != 0.0f && gUniforms.itsDistanceLaw > 3.5f)
				{
					theCueRef		/= (double)(theCosh * theCosh * theCosh * theCosh);
					theCueTolerance	+= 1.0e-6 * (double) theCosh;
				}
				double	eCue = fabs(out.depthCue / theCueRef - 1.0);
				if (eCue > aWorstCue) aWorstCue = eCue;
				CheckNear("galaxy: depth cue", out.depthCue / theCueRef, 1.0, theCueTolerance);
			}
		}
		CheckNear("galaxy: axes at right angles", (double) Dot4(tau[0], tau[1]), 0.0, 3.0e-4);
	}
}


//	------------------------------------------------------------------
//	4.  Points
//	------------------------------------------------------------------

static void TestPoint(const BridgeObject &anObject, double &aWorst)
{
	//	The object's point, drawn through its proper placement, lands where the optical placement
	//	puts it, with the same depth cues (a point source keeps the inverse-square law).
	ObjectPlacementData	p = Placement(GPU_DE_SITTER_PROPER_SIZE, GPU_VARIETY_NONE),
						q = Placement(0u, GPU_VARIETY_NONE);
	float4				thePoint = mk_float4(0.0f, 0.0f, 0.0f, 1.0f);
	float4x4			theProper = GPUMatrix(anObject.properGPU), theOptical = GPUMatrix(anObject.opticalGPU);
	uint				theSeed = 0u;
	uint2				theFill = uint2{0u, 0u};
	PointVertexOutput	a = CurvedSpacesPointVertexFunction(&thePoint, &theProper,  gUniforms, &theSeed, p, &theFill, gVariety.data(), 0u, 0u),
						b = CurvedSpacesPointVertexFunction(&thePoint, &theOptical, gUniforms, &theSeed, q, &theFill, gVariety.data(), 0u, 0u);

	if (fabs(b.position.w) > 0.02f * fabs((float) anObject.coshDistance))
	{
		double	ex = fabs((double) a.position.x / a.position.w - (double) b.position.x / b.position.w),
				ey = fabs((double) a.position.y / a.position.w - (double) b.position.y / b.position.w),
				ez = fabs((double) a.position.z / a.position.w - (double) b.position.z / b.position.w),
				s  = 1.0 + fabs((double) b.position.x / b.position.w) + fabs((double) b.position.y / b.position.w);
		if (ex / s > aWorst) aWorst = ex / s;
		if (ey / s > aWorst) aWorst = ey / s;
		if (ez > aWorst) aWorst = ez;
		CheckNear("point x", ex / s, 0.0, 1.0e-5);
		CheckNear("point y", ey / s, 0.0, 1.0e-5);
		CheckNear("point depth", ez, 0.0, 2.0e-6);
	}
	for (int j = 0; j < 4; j++)
		CheckNear("point color", a.color[j], b.color[j], 2.0e-4 * (1.0 + fabs(b.color[j])));
	CheckNear("point size", a.pointSize, b.pointSize, 0.0);

	//	the color against the formula:  brightness × luminosity × fog × (D₀ / D_L)², by the redshift's color,
	//	with D_L = tanh d, or sinh d cosh d with the metric's law.  With "Black beyond the range" the color ramp
	//	ends at 3/4 of the range, and the light falls in a straight line from there to nothing at z = z_max.
	//	On the light background the point fades towards white.
	double	d = acosh(anObject.coshDistance),
			DL = (gUniforms.itsDistanceLaw > 3.5f ? sinh(d) * cosh(d) : tanh(d)),
			theCue = 1.3 * 0.8 * exp(-0.25 * d) * (DL > 0.5 ? 0.25 / (DL * DL) : 1.0),
			t = fmin(log(anObject.coshDistance) / log(11.0), 1.0),
			theRamp = t,
			theLight = 1.0;
	if (gUniforms.itsRedshiftBlack != 0.0f)
	{
		theRamp		= fmin(t / 0.75, 1.0);
		theLight	= fmin(fmax((1.0 - t) / 0.25, 0.0), 1.0);
	}
	double	theShare = fmin(theCue * theLight, 1.0),
			theRed   = theShare * (0.10 + theRamp * (1.00 - 0.10)),
			theBlue  = theShare * (1.00 + theRamp * (0.05 - 1.00));
	if (gUniforms.itsLightBackground != 0.0f)
	{
		theRed  = 1.0 - theShare * (1.0 - (0.10 + theRamp * (1.00 - 0.10)));
		theBlue = 1.0 - theShare * (1.0 - (1.00 + theRamp * (0.05 - 1.00)));
	}
	CheckNear("point red",  a.color.x, theRed,  3.0e-4 * (1.0 + theRed));
	CheckNear("point blue", a.color.z, theBlue, 3.0e-4 * (1.0 + theBlue));
	if (gUniforms.itsRedshiftBlack != 0.0f && log(anObject.coshDistance) / log(11.0) > 1.0001)
	{
		//	beyond the range the point is exactly the background's color
		float	theBackground = (gUniforms.itsLightBackground != 0.0f ? 1.0f : 0.0f);
		CheckTrue("a point beyond the range has the background's color",
			a.color.x == theBackground && a.color.y == theBackground && a.color.z == theBackground);
	}
}


//	------------------------------------------------------------------
//	5.  Spherical spaces:  de Sitter's elliptical space
//	------------------------------------------------------------------

static void TestElliptical()
{
	unsigned long long	theStart = gChecks;
	float	theGPUMatrix[16];
	double	theFlat[4][4];

	printf("5. Spherical spaces with the view:  z + 1 = 1/cos d, D_L = sin d, and the far clipping plane at d = pi/2\n");
	SetPipeline(ShaderSphericalFogBoxFull, false);
	SetUniforms(2 /* the renderer makes the flat-space projection matrix for the view */, 1.0f, 3.0f, true);
	BridgeProjection(1000.0, 800.0, 1.0, 2, theFlat, theGPUMatrix);

	for (int i = 0; i < 4000; i++)
	{
		//	a point at distance d from the observer, in a random direction in front
		double	d = Range(0.001, 3.14), x = Range(-0.6, 0.6), y = Range(-0.5, 0.5), n = sqrt(x*x + y*y + 1.0);
		float4	thePoint = mk_float4((float)(sin(d) * x / n), (float)(sin(d) * y / n), (float)(sin(d) / n), (float) cos(d));
		ObjectPlacementData	q = Placement(0u, GPU_VARIETY_NONE),
							p = Placement(GPU_DE_SITTER_PROPER_SIZE, GPU_VARIETY_NONE);
		VertexOutput	wall	= RunVertex(gIdentity, 0u, q, thePoint, mk_float3(0.0f, 0.0f, 0.1f)),
						object	= RunVertex(gIdentity, 0u, p, thePoint, mk_float3(0.0f, 0.0f, 0.1f));

		//	the far clipping plane is the horizon
		if (fabs(d - 1.5707963) > 1.0e-4)
			CheckTrue("horizon at the far clipping plane", (wall.position.z <= wall.position.w) == (d < 1.5707963));
		CheckTrue("the object is drawn where the wall's point is",
			object.position.x == wall.position.x && object.position.y == wall.position.y
		 && object.position.z == wall.position.z && object.position.w == wall.position.w);
		CheckNear("clip distance in a spherical space", object.clipDistance, 1.0, 0.0);

		if (d < 1.5607963)
		{
			double	DL = sin(d),
					theFog = 1.3 * 0.8 * exp(-0.25 * d),
					theWallCue = theFog * (DL > 0.5 ? 0.25 / (DL * DL) : 1.0),
					theRedshift = fmin(-log(cos(d)) / log(11.0), 1.0);
			CheckNear("elliptical: wall's cue", wall.depthCue / theWallCue, 1.0, 3.0e-4);
			CheckNear("elliptical: object's cue", object.depthCue / theFog, 1.0, 3.0e-4);
			CheckNear("elliptical: redshift", wall.redshift, theRedshift, 3.0e-4 + 3.0e-6 / (cos(d) * cos(d)));
			CheckNear("elliptical: object's redshift", object.redshift, wall.redshift, 0.0);
		}
		else if (d > 1.5807963)
		{
			CheckNear("elliptical: redshift beyond the horizon", wall.redshift, 1.0, 0.0);
			CheckNear("elliptical: cue beyond the horizon", wall.depthCue / (1.3 * 0.8 * exp(-0.25 * d) * 0.25), 1.0, 3.0e-4);
		}
	}
	printf("     %llu checks\n", gChecks - theStart);
}


//	------------------------------------------------------------------
//	6.  The two laws with the metric's luminosity distance
//	------------------------------------------------------------------

static const LD	kHalfPi = 1.57079632679489661923L;

//	The redshift's color parameter t = ln(1 + z) / ln(1 + z_max) of an image at distance d,
//	at most 1, or -1 if the law has no redshift.  aLaw is the GPU's number for the law.
static LD ReferenceParameter(float aLaw, LD d, LD aLogScale)
{
	LD	theLog, t;

	if (aLaw < 0.5f || (aLaw > 3.5f && aLaw < 4.5f))	theLog = logl(coshl(d));	//	z + 1 = cosh d
	else if (aLaw < 1.5f)								theLog = logl(1.0L + d);	//	z = d
	else if (aLaw < 2.5f)								return -1.0L;
	else																			//	z + 1 = 1/cos d
	{
		if (d >= kHalfPi)
			return 1.0L;
		theLog = -logl(cosl(d));
	}
	t = theLog * aLogScale;
	return (t < 1.0L ? t : 1.0L);
}

//	brightness × luminosity × fog × min(1, (D₀ / D_L)²), with the test's uniforms
//	(brightness 1.3, luminosity 0.8, fog length 4, D₀ = 0.5)
static double ReferenceCue(double d, double aLuminosityDistance, bool aDimmingFlag)
{
	double	theCue = 1.3 * 0.8 * exp(-0.25 * d);

	if (aDimmingFlag && aLuminosityDistance > 0.5)
		theCue *= 0.25 / (aLuminosityDistance * aLuminosityDistance);	//	0 if the distance is infinite
	return theCue;
}

static void TestMetricLaws()
{
	unsigned long long	theStart = gChecks;
	double				theWorst = 0.0;

	printf("6. The laws with the metric's luminosity distance:  D_L = sinh d cosh d, and D_L = sin d / cos² d in the elliptical space\n");

	//	the C functions:  (z + 1)² times the first laws' distances, with the first laws' redshifts
	for (int k = 0; k <= 6; k++)
		CheckTrue("which laws take the metric's brightness", (BridgeUsesMetricBrightness(k) != 0) == (k == 5 || k == 6));
	for (int i = 0; i < 2000; i++)
	{
		double	d = (i < 1000 ? Range(0.0, 12.0) : Range(0.0, 1.5607)),
				z = (i < 1000 ? cosh(d) - 1.0 : 1.0 / cos(d) - 1.0);
		int		theFirst = (i < 1000 ? 1 : 4), theMetric = (i < 1000 ? 5 : 6);

		CheckTrue("the metric law's redshift is the first law's", BridgeRedshiftOfDistance(theMetric, d) == BridgeRedshiftOfDistance(theFirst, d));
		CheckNear("the redshift", BridgeRedshiftOfDistance(theMetric, d), z, 1.0e-12 * (1.0 + z));
		CheckNear("D_L = (z + 1)² times the first law's",
			BridgeLuminosityDistance(theMetric, d) / ((z + 1.0) * (z + 1.0) * BridgeLuminosityDistance(theFirst, d) + 1.0e-300), (d > 0.0 ? 1.0 : 0.0), 1.0e-12);
		CheckNear("D_L by its formula",
			BridgeLuminosityDistance(theMetric, d), (i < 1000 ? sinh(d) * cosh(d) : sin(d) / (cos(d) * cos(d))), 1.0e-12 * (1.0 + sinh(d) * cosh(d)));
	}
	for (int i = 0; i < 200; i++)
	{
		double d = Range(1.5708, 6.3);
		CheckTrue("elliptical, the metric's D_L is infinite from the horizon on", std::isinf(BridgeLuminosityDistance(6, d)) && BridgeLuminosityDistance(6, d) > 0.0);
		CheckTrue("elliptical, the redshift is infinite from the horizon on", std::isinf(BridgeRedshiftOfDistance(6, d)));
	}

	//	hyperbolic spaces, the GPU's law 4:  the center of a tile at distance d, drawn as walls and
	//	objects are drawn (with inverse-square dimming) and as a point
	SetPipeline(ShaderHyperbolicFogBoxFull, false);
	for (int i = 0; i < 3000; i++)
	{
		BridgeObject		theObject;
		ObjectPlacementData	q = Placement(0u, GPU_VARIETY_NONE);
		float4				theCenter = mk_float4(0.0f, 0.0f, 0.0f, 1.0f);
		uint				theSeed = 0u;
		uint2				theFill = uint2{0u, 0u};

		MakeTestObject(exp(Range(log(1.0001), log(4000.0))), theObject);
		float4x4	theMatrix = GPUMatrix(theObject.opticalGPU);
		double		d = acosh(theObject.coshDistance);

		SetUniforms(3, -1.0f, 4.0f, true);
		VertexOutput		theMetric		= RunVertex(theMatrix, 0u, q, theCenter, mk_float3(0.0f, 0.0f, 0.1f));
		PointVertexOutput	theMetricPoint	= CurvedSpacesPointVertexFunction(&theCenter, &theMatrix, gUniforms, &theSeed, q, &theFill, gVariety.data(), 0u, 0u);
		SetUniforms(3, -1.0f, 4.0f, false);
		VertexOutput		theMetricPlain	= RunVertex(theMatrix, 0u, q, theCenter, mk_float3(0.0f, 0.0f, 0.1f));
		SetUniforms(3, -1.0f, 0.0f, true);
		VertexOutput		theFirst		= RunVertex(theMatrix, 0u, q, theCenter, mk_float3(0.0f, 0.0f, 0.1f));
		SetUniforms(3, -1.0f, 0.0f, false);
		VertexOutput		theFirstPlain	= RunVertex(theMatrix, 0u, q, theCenter, mk_float3(0.0f, 0.0f, 0.1f));

		double	theCueRef	= ReferenceCue(d, BridgeLuminosityDistance(5, d), true),
				theCueOwn	= ReferenceCue(d, cosh(d) * cosh(d) * tanh(d), true),
				e			= fabs(theMetric.depthCue / theCueRef - 1.0);
		if (e > theWorst) theWorst = e;
		CheckNear("law 4: the cue by the C code's D_L", theMetric.depthCue / theCueRef, 1.0, 3.0e-4);
		CheckNear("law 4: the cue by (z + 1)² tanh d", theMetric.depthCue / theCueOwn, 1.0, 3.0e-4);
		CheckTrue("law 4: the redshift is law 0's", theMetric.redshift == theFirst.redshift);
		CheckTrue("law 4: the position is law 0's",
			theMetric.position.x == theFirst.position.x && theMetric.position.y == theFirst.position.y
		 && theMetric.position.z == theFirst.position.z && theMetric.position.w == theFirst.position.w);
		CheckTrue("law 4: without inverse-square dimming the cue is law 0's", theMetricPlain.depthCue == theFirstPlain.depthCue);
		CheckTrue("law 4: dims more than law 0", theMetric.depthCue <= theFirst.depthCue);

		//	the point's color:  the cue (at most 1) times the redshift's color
		double	t = fmin(log(theObject.coshDistance) / log(11.0), 1.0),
				theRed = fmin(theCueRef, 1.0) * (0.10 + t * 0.90);
		CheckNear("law 4: the point's red", theMetricPoint.color.x, theRed, 3.0e-4 * (1.0 + theRed));
	}

	//	spherical spaces with the view, the GPU's law 5:  walls and points with D_L = sin d / cos² d,
	//	and objects that keep their proper size with 1/(z + 1)⁴ = cos⁴ d
	SetPipeline(ShaderSphericalFogBoxFull, false);
	for (int i = 0; i < 4000; i++)
	{
		double	d = (i % 4 == 3 ? Range(1.5808, 3.14) : Range(0.001, 1.5607)),
				x = Range(-0.6, 0.6), y = Range(-0.5, 0.5), n = sqrt(x*x + y*y + 1.0);
		float4	thePoint = mk_float4((float)(sin(d) * x / n), (float)(sin(d) * y / n), (float)(sin(d) / n), (float) cos(d));
		ObjectPlacementData	q = Placement(0u, GPU_VARIETY_NONE),
							p = Placement(GPU_DE_SITTER_PROPER_SIZE, GPU_VARIETY_NONE);

		SetUniforms(2, 1.0f, 5.0f, true);
		VertexOutput	theWall		= RunVertex(gIdentity, 0u, q, thePoint, mk_float3(0.0f, 0.0f, 0.1f)),
						theBody		= RunVertex(gIdentity, 0u, p, thePoint, mk_float3(0.0f, 0.0f, 0.1f));
		SetUniforms(2, 1.0f, 5.0f, false);
		VertexOutput	theBodyPlain = RunVertex(gIdentity, 0u, p, thePoint, mk_float3(0.0f, 0.0f, 0.1f));
		SetUniforms(2, 1.0f, 3.0f, true);
		VertexOutput	theFirst	= RunVertex(gIdentity, 0u, q, thePoint, mk_float3(0.0f, 0.0f, 0.1f)),
						theFirstBody = RunVertex(gIdentity, 0u, p, thePoint, mk_float3(0.0f, 0.0f, 0.1f));

		CheckTrue("law 5: the redshift is law 3's", theWall.redshift == theFirst.redshift && theBody.redshift == theFirst.redshift);
		CheckTrue("law 5: the position is law 3's", theWall.position.x == theFirst.position.x && theWall.position.z == theFirst.position.z);
		CheckTrue("law 5: without inverse-square dimming an object's cue is law 3's", theBodyPlain.depthCue == theFirstBody.depthCue);
		if (d < 1.5608)
		{
			double	theFog		= 1.3 * 0.8 * exp(-0.25 * d),
					theCueRef	= ReferenceCue(d, BridgeLuminosityDistance(6, d), true),
					theBodyRef	= theFog * cos(d) * cos(d) * cos(d) * cos(d),
					theSlack	= 3.0e-4 + 1.0e-6 / (cos(d) * cos(d));	//	the float's cos d near the horizon
			double	e = fabs(theWall.depthCue / theCueRef - 1.0);
			if (e / (theSlack / 3.0e-4) > theWorst) theWorst = e / (theSlack / 3.0e-4);
			CheckNear("law 5: the wall's cue", theWall.depthCue / theCueRef, 1.0, theSlack);
			CheckNear("law 5: the object's cue, 1/(z + 1)⁴ of its fog", theBody.depthCue / theBodyRef, 1.0, theSlack);
			CheckNear("law 3: the object's cue, its fog alone", theFirstBody.depthCue / theFog, 1.0, 3.0e-4);
		}
		else
		{
			//	beyond the horizon D_L is infinite:  no light
			CheckNear("law 5: the wall's cue beyond the horizon", theWall.depthCue, 0.0, 1.0e-12);
			CheckNear("law 5: the object's cue beyond the horizon", theBody.depthCue, 0.0, 1.0e-12);
		}
	}
	printf("     %llu checks;  largest difference of a cue from its formula %.1e\n", gChecks - theStart, theWorst);
}


//	------------------------------------------------------------------
//	7.  "Black beyond the range"
//	------------------------------------------------------------------

//	An isometry of the space of the given type (1 spherical, 2 flat, 3 hyperbolic) that takes the origin
//	a given distance away, in double precision and as the GPU takes it.  It acts on row vectors.
static void MakeIsometry(int aSpaceType, double aDistance, double M[4][4], float aGPUMatrix[16])
{
	double	R1[4][4], R2[4][4], B[4][4], q[4], n;

	for (int pass = 0; pass < 2; pass++)
	{
		double (*R)[4] = (pass == 0 ? R1 : R2);
		do { n = 0.0; for (int i = 0; i < 4; i++) { q[i] = Range(-1.0, 1.0); n += q[i]*q[i]; } } while (n < 0.01 || n > 1.0);
		n = sqrt(n);
		double w = q[0]/n, x = q[1]/n, y = q[2]/n, z = q[3]/n;
		memset(R, 0, 16 * sizeof(double));
		R[0][0] = 1-2*(y*y+z*z);	R[0][1] = 2*(x*y+w*z);		R[0][2] = 2*(x*z-w*y);
		R[1][0] = 2*(x*y-w*z);		R[1][1] = 1-2*(x*x+z*z);	R[1][2] = 2*(y*z+w*x);
		R[2][0] = 2*(x*z+w*y);		R[2][1] = 2*(y*z-w*x);		R[2][2] = 1-2*(x*x+y*y);
		R[3][3] = 1.0;
	}
	memset(B, 0, sizeof(B));
	B[0][0] = B[1][1] = B[2][2] = B[3][3] = 1.0;
	if (aSpaceType == 3)		{ B[0][0] = cosh(aDistance);  B[0][3] = sinh(aDistance);   B[3][0] = sinh(aDistance);  B[3][3] = cosh(aDistance); }
	else if (aSpaceType == 1)	{ B[0][0] = cos(aDistance);   B[0][3] = -sin(aDistance);   B[3][0] = sin(aDistance);   B[3][3] = cos(aDistance);  }
	else						{ B[3][0] = aDistance; }
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++)
		{
			M[i][j] = 0.0;
			for (int s = 0; s < 4; s++)
				for (int t = 0; t < 4; t++)
					M[i][j] += R1[i][s] * B[s][t] * R2[t][j];
			aGPUMatrix[4*i + j] = (float) M[i][j];
		}
}

//	The distance from the observer of the point with the given homogeneous coordinates in its tile,
//	for the tile's isometry in double precision:  the separate calculation of ViewDistance().
static LD ReferenceViewDistance(uint aPipelineType, const LD aModel[4], const double T[4][4])
{
	LD	V[4], r;

	for (int j = 0; j < 4; j++)
	{
		V[j] = 0.0L;
		for (int i = 0; i < 4; i++)
			V[j] += aModel[i] * (LD) T[i][j];
	}
	r = sqrtl(V[0]*V[0] + V[1]*V[1] + V[2]*V[2]);
	switch (aPipelineType)
	{
		case ShaderSphericalFogBoxFull:
		case ShaderSphericalFogBoxFront:	return atan2l(r, V[3]);
		case ShaderSphericalFogBoxBack:		return 3.14159265358979323846L + atan2l(r, V[3]);
		case ShaderEuclideanFogBoxFull:		return r / V[3];
		default:							return acoshl(fmaxl(V[3] / sqrtl(aModel[3]*aModel[3] - aModel[0]*aModel[0] - aModel[1]*aModel[1] - aModel[2]*aModel[2]), 1.0L));
	}
}

//	What the rasterizer hands the fragment function at the point of a triangle with the given weights
//	(the weights of its corners in the four coordinates, which is what interpolation "with perspective" gives).
static FragmentInput Interpolate(const VertexOutput v[3], const float w[3])
{
	FragmentInput	f;

	f.texCoords		= v[0].texCoords * w[0] + v[1].texCoords * w[1] + v[2].texCoords * w[2];
	f.color			= v[0].color     * w[0] + v[1].color     * w[1] + v[2].color     * w[2];
	f.depthCue		= v[0].depthCue  * w[0] + v[1].depthCue  * w[1] + v[2].depthCue  * w[2];
	f.redshift		= v[0].redshift  * w[0] + v[1].redshift  * w[1] + v[2].redshift  * w[2];
	f.tint			= v[0].tint      * w[0] + v[1].tint      * w[1] + v[2].tint      * w[2];
	f.slice			= v[0].slice;
	f.lineFlag		= v[0].lineFlag;	//	version 6.3.10 (flat, as the slice)
	f.viewPosition	= v[0].viewPosition  * w[0] + v[1].viewPosition  * w[1] + v[2].viewPosition  * w[2];
	f.modelPosition	= v[0].modelPosition * w[0] + v[1].modelPosition * w[1] + v[2].modelPosition * w[2];
	return f;
}

static half4 RunFragment(const FragmentInput &f)
{
	texture2d<half>			thePlainTexture;
	texturecube<half>		theCubeMapTexture;
	texture2d_array<half>	theIrregularTexture;
	sampler					theSampler;

	gFragmentDiscarded = false;
	return CurvedSpacesFragmentFunction(f, gUniforms, thePlainTexture, theCubeMapTexture, theIrregularTexture, theSampler);
}

//	The fragment's color by the rules, for the redshift's color parameter t (negative for none).
//	The textures of the tests are white;  aGlow is the elliptical galaxy's glow there, or 1.
static void ReferenceFragment(const FragmentInput &f, double t, double aGlow, double aColor[4])
{
	bool	theBlackFlag = (gUniforms.itsRedshiftBlack != 0.0f);
	double	c[4] = {f.color.x * aGlow, f.color.y * aGlow, f.color.z * aGlow, f.color.w * aGlow},
			theLight = 1.0, theRamp[3], theCue;

	if (t >= 0.0)
	{
		double	theValue = fmax(c[0], fmax(c[1], c[2])),
				theTint[3] = {f.tint.x, f.tint.y, f.tint.z};
		BridgeRedshiftColorRGB((int) gUniforms.itsRedshiftColoring, BridgeRedshiftColorRamp(t, theBlackFlag), theRamp);
		for (int k = 0; k < 3; k++) c[k] = theValue * theRamp[k] * theTint[k];
		if (theBlackFlag)
			theLight = fmin(fmax((1.0 - t) / 0.25, 0.0), 1.0);
	}
	else
	{
		c[0] *= f.tint.x;  c[1] *= f.tint.y;  c[2] *= f.tint.z;
	}
	if (gUniforms.itsLightBackground != 0.0f)
	{
		theCue = fmin((double) f.depthCue, 1.0) * theLight;
		for (int k = 0; k < 3; k++) aColor[k] = theCue * c[k] + (1.0 - theCue) * c[3];
	}
	else
	{
		theCue = (double) f.depthCue * theLight;
		for (int k = 0; k < 3; k++) aColor[k] = theCue * c[k];
	}
	aColor[3] = c[3];
}

struct TriangleCounts { unsigned long long fragments = 0, black = 0, fading = 0, lit = 0;  double worst = 0.0, worstParameter = 0.0; };

//	One triangle, as the program draws it, and fragments all over it.
//
//	The triangle's corners are given in the coordinates of their tile (or, for an object that keeps
//	its proper size in the de Sitter view, in the object's own coordinates), and T is the tile's isometry
//	(or the object's placement in the proper geometry).  The vertex function runs on the three corners,
//	the rasterizer's interpolation is done here, and the fragment function's color is compared with
//	the color that the rules give for the fragment's own distance, worked out separately in long double
//	precision from the corners and the weights.  With "Black beyond the range" off, the color has to be
//	the one that the redshift interpolated from the corners gives, as before version 6.2.
static void TestTriangle(uint aPipelineType, int aSpaceType, float aCurvature, float aLaw,
	const double T[4][4], const float aGPUMatrix[16], const float aCorner[3][4],
	bool aProperSizeFlag, bool aGalaxyFlag, TriangleCounts &aCounts)
{
	static const float	theFixedWeights[7][3] = {{1.0f, 0.0f, 0.0f}, {0.0f, 1.0f, 0.0f}, {0.0f, 0.0f, 1.0f},
												 {0.5f, 0.5f, 0.0f}, {0.0f, 0.5f, 0.5f}, {0.5f, 0.0f, 0.5f},
												 {1.0f/3.0f, 1.0f/3.0f, 1.0f/3.0f}};
	bool				theDeSitterObject = (aProperSizeFlag && aSpaceType == 3);
	float4x4			theMatrix = GPUMatrix(aGPUMatrix);
	ObjectPlacementData	p = Placement(aProperSizeFlag ? GPU_DE_SITTER_PROPER_SIZE : 0u, GPU_VARIETY_NONE);
	VertexOutput		v[3];
	LD					theCornerPoint[3][4];	//	the corner, for the separate calculation
	uint				theSeed = 0u;
	uint2				theFill = uint2{0u, 0u};
	LD					theLogScale = 1.0L / logl(11.0L);

	SetPipeline(aPipelineType, aGalaxyFlag);
	SetUniforms(aSpaceType, aCurvature, aLaw, (Next() & 1) != 0);
	gUniforms.itsRedshiftColoring	= (float)(1 + (int)(Next() % 2));	//	red/blue or the spectrum
	gUniforms.itsLightBackground	= (Next() % 3 == 0 ? 1.0f : 0.0f);

	for (int i = 0; i < 3; i++)
	{
		VertexInput	in;
		if (aGalaxyFlag)
		{
			//	an elliptical galaxy:  every corner arrives with the galaxy's center, and its place on the disk's rim
			static const float	theRim[3][2] = {{1.0f, 0.0f}, {-0.5f, 0.8660254f}, {-0.5f, -0.8660254f}};
			in.pos = mk_float4(aCorner[0][0], aCorner[0][1], aCorner[0][2], aCorner[0][3]);
			in.tex = mk_float3(theRim[i][0], theRim[i][1], 0.25f);
		}
		else
		{
			in.pos = mk_float4(aCorner[i][0], aCorner[i][1], aCorner[i][2], aCorner[i][3]);
			in.tex = mk_float3(0.3f, 0.6f, 0.1f);
		}
		in.col = mk_float4(0.9f, 0.6f, 0.3f, 1.0f);
		v[i] = CurvedSpacesVertexFunction(in, &theMatrix, gUniforms, &gIdentity, &theSeed, p, &theFill, gVariety.data(), gNoDotLight, gNoMeshVertices, 0u, 0u);

		//	The positions that the vertex function passes on are the ones it draws with.
		if (theDeSitterObject)
		{
			float4	theDrawn = gUniforms.itsProjectionMatrixForBoxFull * mk_float4(v[i].viewPosition.xyz, length(v[i].viewPosition));
			CheckTrue("an object's proper position is the one drawn",
				theDrawn.x == v[i].position.x && theDrawn.y == v[i].position.y && theDrawn.z == v[i].position.z && theDrawn.w == v[i].position.w
			 && v[i].clipDistance == v[i].viewPosition.w);
			CheckTrue("an object's model position is zero",
				v[i].modelPosition.x == 0.0f && v[i].modelPosition.y == 0.0f && v[i].modelPosition.z == 0.0f && v[i].modelPosition.w == 0.0f);
		}
		else
		{
			float4	theView = theMatrix * v[i].modelPosition,
					theDrawn = (aPipelineType == ShaderSphericalFogBoxFront ? gUniforms.itsProjectionMatrixForBoxFront :
							   (aPipelineType == ShaderSphericalFogBoxBack  ? gUniforms.itsProjectionMatrixForBoxBack  :
																			  gUniforms.itsProjectionMatrixForBoxFull)) * v[i].viewPosition;
			CheckTrue("the view position is the tile's matrix times the model position",
				theView.x == v[i].viewPosition.x && theView.y == v[i].viewPosition.y && theView.z == v[i].viewPosition.z && theView.w == v[i].viewPosition.w);
			CheckTrue("the view position is the one drawn",
				theDrawn.x == v[i].position.x && theDrawn.y == v[i].position.y && theDrawn.z == v[i].position.z && theDrawn.w == v[i].position.w);
			if ( ! aGalaxyFlag )
				CheckTrue("the model position is the vertex",
					v[i].modelPosition.x == in.pos.x && v[i].modelPosition.y == in.pos.y && v[i].modelPosition.z == in.pos.z && v[i].modelPosition.w == in.pos.w);
		}

		//	the corner for the separate calculation
		if (aGalaxyFlag)	//	the galaxy's disk is checked in test 3;  here its vertices are taken as the vertex function gives them
			for (int j = 0; j < 4; j++)
				theCornerPoint[i][j] = (theDeSitterObject ? (LD) v[i].viewPosition[j] : (LD) v[i].modelPosition[j]);
		else if (theDeSitterObject)
		{
			//	the corner's place on the 3-sphere, in the observer's coordinates
			LD	q[4] = {(LD) aCorner[i][0], (LD) aCorner[i][1], (LD) aCorner[i][2], 0.0L};
			q[3] = sqrtl(fmaxl((LD) aCorner[i][3] * aCorner[i][3] - q[0]*q[0] - q[1]*q[1] - q[2]*q[2], 0.0L));
			for (int j = 0; j < 4; j++)
			{
				theCornerPoint[i][j] = 0.0L;
				for (int a = 0; a < 4; a++)
					theCornerPoint[i][j] += q[a] * (LD) T[a][j];
			}
		}
		else
			for (int j = 0; j < 4; j++)
				theCornerPoint[i][j] = (LD) aCorner[i][j];
	}

	for (int s = 0; s < 19; s++)
	{
		float	w[3];
		if (s < 7)
			for (int i = 0; i < 3; i++) w[i] = theFixedWeights[s][i];
		else
		{
			double a = Unit(), b = Unit();
			if (a + b > 1.0) { a = 1.0 - a;  b = 1.0 - b; }
			w[0] = (float) a;  w[1] = (float) b;  w[2] = (float)(1.0 - a - b);
		}

		//	the fragment's own point and distance, separately
		LD	P[4], d;
		for (int j = 0; j < 4; j++)
			P[j] = (LD) w[0] * theCornerPoint[0][j] + (LD) w[1] * theCornerPoint[1][j] + (LD) w[2] * theCornerPoint[2][j];
		if (theDeSitterObject)
		{
			LD	n = sqrtl(Dot4(P, P));
			if (fabsl(P[3]) < 1.0e-4L * n)
				continue;	//	on the horizon:  either side, within rounding
			if (P[3] < 0.0L)
				continue;	//	beyond the horizon:  the clip distance removes the fragment
			d = acoshl(fmaxl(n / P[3], 1.0L));
		}
		else if (aGalaxyFlag)
		{
			//	P is the fragment's model position, and its view position is the tile's (float) matrix times it
			double	theIdentity[4][4] = {{1,0,0,0},{0,1,0,0},{0,0,1,0},{0,0,0,1}};
			LD		V[4];
			for (int j = 0; j < 4; j++)
				V[j] = (LD) w[0] * v[0].viewPosition[j] + (LD) w[1] * v[1].viewPosition[j] + (LD) w[2] * v[2].viewPosition[j];
			if (aPipelineType == ShaderHyperbolicFogBoxFull)
				d = acoshl(fmaxl(V[3] / sqrtl(P[3]*P[3] - P[0]*P[0] - P[1]*P[1] - P[2]*P[2]), 1.0L));
			else
				d = ReferenceViewDistance(aPipelineType, V, theIdentity);
		}
		else
			d = ReferenceViewDistance(aPipelineType, P, T);

		FragmentInput	f = Interpolate(v, w);
		double			theGlow = 1.0;
		if (aGalaxyFlag)
		{
			theGlow = EllipticalGalaxyGlow(dot(f.texCoords.xy, f.texCoords.xy));
			if (theGlow <= 0.0)
				continue;	//	off the galaxy's disk:  the fragment function discards it
		}

		LD	t = ReferenceParameter(aLaw, d, theLogScale);

		//	with "Black beyond the range":  the color by the fragment's own distance
		gUniforms.itsRedshiftBlack = 1.0f;
		{
			half4	theColor = RunFragment(f);
			double	theRef[4];
			ReferenceFragment(f, (f.redshift >= 0.0f ? (double) t : -1.0), theGlow, theRef);
			float	c[4] = {theColor.x, theColor.y, theColor.z, theColor.w};
			//	Near the horizon of the elliptical space the float's cos d is known less well.
			double	theSlack = 3.0e-4 + ((aLaw > 2.5f && aLaw < 3.5f) || aLaw > 4.5f ? 3.0e-6 / (double)(cosl(fminl(d, 1.5L)) * cosl(fminl(d, 1.5L))) : 0.0);
			for (int k = 0; k < 4; k++)
			{
				double e = fabs((double) c[k] - theRef[k]) / (1.0 + fabs(theRef[k]));
				if (e > aCounts.worst) aCounts.worst = e;
				CheckNear("black beyond the range: the fragment's color", c[k], theRef[k], theSlack * (1.0 + fabs(theRef[k])));
			}
			CheckTrue("the fragment is drawn", ! gFragmentDiscarded);
			aCounts.fragments++;
			if (t >= 1.0L)
			{
				//	beyond the range:  exactly the background, black or (times the coverage) white
				aCounts.black++;
				if (t > 1.0L || d > 0.0L)	//	(always)
				{
					float	theBackground = (gUniforms.itsLightBackground != 0.0f ? c[3] : 0.0f);
					if ((double) ReferenceParameter(aLaw, d, theLogScale * (1.0L - 1.0e-4L)) >= 1.0)	//	clearly beyond, not within rounding of the edge
						CheckTrue("beyond the range the fragment has the background's color",
							c[0] == theBackground && c[1] == theBackground && c[2] == theBackground);
				}
			}
			else if (t > 0.75L)	aCounts.fading++;
			else if (t >= 0.0L)	aCounts.lit++;

			//	the parameter itself, as the fragment function works it out
			if (f.redshift >= 0.0f)
			{
				double	theGPU = RedshiftParameter(FragmentDistance(f.viewPosition, f.modelPosition), gUniforms),
						e = fabs(theGPU - (double) t);
				if (e > aCounts.worstParameter) aCounts.worstParameter = e;
				CheckNear("the fragment's own redshift parameter", theGPU, (double) t, theSlack);
			}
		}

		//	without it:  the color by the redshift interpolated from the corners, as before
		gUniforms.itsRedshiftBlack = 0.0f;
		{
			half4	theColor = RunFragment(f);
			double	theRef[4];
			ReferenceFragment(f, (double) f.redshift, theGlow, theRef);
			float	c[4] = {theColor.x, theColor.y, theColor.z, theColor.w};
			for (int k = 0; k < 4; k++)
				CheckNear("setting off: the fragment's color", c[k], theRef[k], 1.0e-5 * (1.0 + fabs(theRef[k])));
		}
	}
}

static void TestBlackBeyondRange()
{
	unsigned long long	theStart = gChecks;
	double				theWorst = 0.0;

	printf("7. \"Black beyond the range\"\n");

	//	the C functions that draw the panel's color bar, by their rules, and the GPU functions against them
	SetPipeline(ShaderHyperbolicFogBoxFull, false);
	SetUniforms(3, -1.0f, 0.0f, true);
	for (int i = 0; i <= 3000; i++)
	{
		double	t = -0.5 + i / 1500.0,
				theClamped = fmin(fmax(t, 0.0), 1.0);

		CheckNear("C: the ramp, setting off",  BridgeRedshiftColorRamp(t, 0), theClamped, 1.0e-15);
		CheckNear("C: the ramp, setting on",   BridgeRedshiftColorRamp(t, 1), fmin(theClamped / 0.75, 1.0), 1.0e-15);
		CheckNear("C: the light, setting off", BridgeRedshiftLightFactor(t, 0), 1.0, 0.0);
		CheckNear("C: the light, setting on",  BridgeRedshiftLightFactor(t, 1), fmin(fmax((1.0 - t) / 0.25, 0.0), 1.0), 1.0e-15);

		for (int theBlack = 0; theBlack < 2; theBlack++)
			for (int theColoring = 1; theColoring <= 2; theColoring++)
			{
				double	theRGB[3];
				gUniforms.itsRedshiftBlack		= (float) theBlack;
				gUniforms.itsRedshiftColoring	= (float) theColoring;
				half3	theColor = RedshiftColor((half) t, gUniforms);
				BridgeRedshiftColorRGB(theColoring, BridgeRedshiftColorRamp(t, theBlack), theRGB);
				float	c[3] = {theColor.x, theColor.y, theColor.z};
				for (int k = 0; k < 3; k++)
				{
					double e = fabs((double) c[k] - theRGB[k]);
					if (e > theWorst) theWorst = e;
					CheckNear("GPU: the redshift's color is the color bar's", c[k], theRGB[k], 2.0e-6);
				}
				CheckNear("GPU: the light is the color bar's", RedshiftLightFactor((half) t, gUniforms),
					(t < 0.0 ? 1.0 : BridgeRedshiftLightFactor(t, theBlack)), 2.0e-6);
			}
	}
	{
		//	the ramp's two ends and the place where the light starts to fall
		double	a[3], b[3];
		BridgeRedshiftColorRGB(1, BridgeRedshiftColorRamp(0.75, 1), a);
		BridgeRedshiftColorRGB(1, 1.0, b);
		CheckTrue("with the setting on the ramp's last color comes at 3/4 of the range", a[0] == b[0] && a[1] == b[1] && a[2] == b[2]);
		CheckTrue("the light is whole up to 3/4 of the range", BridgeRedshiftLightFactor(0.75, 1) == 1.0 && BridgeRedshiftLightFactor(0.0, 1) == 1.0);
		CheckTrue("the light is gone at the end of the range", BridgeRedshiftLightFactor(1.0, 1) == 0.0 && BridgeRedshiftLightFactor(7.0, 1) == 0.0);
	}
	printf("     the color bar's functions and the GPU's:  %llu checks, largest difference %.1e\n", gChecks - theStart, theWorst);

	//	A wall whose corners all lie beyond the range and whose middle doesn't:  the corners of a tile's face
	//	at distance 1.9 from the observer, 55° from the line to the face's center, with z_max = 2.
	//	The middle has to keep its color;  only the parts beyond the range go black.
	{
		unsigned long long	theSectionStart = gChecks;
		ObjectPlacementData	p = Placement(0u, GPU_VARIETY_NONE);
		VertexOutput		v[3];
		const double		theDistance = 1.9, theAngle = 55.0 * 3.14159265358979323846 / 180.0;

		SetPipeline(ShaderHyperbolicFogBoxFull, false);
		SetUniforms(3, -1.0f, 0.0f, false);
		gUniforms.itsRedshiftLogScale = (float)(1.0 / log(1.0 + 2.0));
		for (int i = 0; i < 3; i++)
		{
			double	phi = 2.0 * 3.14159265358979323846 * i / 3.0;
			v[i] = RunVertex(gIdentity, 0u, p,
					mk_float4((float)(sinh(theDistance) * sin(theAngle) * cos(phi)), (float)(sinh(theDistance) * sin(theAngle) * sin(phi)),
							  (float)(sinh(theDistance) * cos(theAngle)), (float) cosh(theDistance)),
					mk_float3(0.3f, 0.6f, 0.1f));
			CheckNear("the corner's redshift is past the range", v[i].redshift, 1.0, 0.0);
		}
		const float	theCornerWeights[3] = {1.0f, 0.0f, 0.0f}, theMiddleWeights[3] = {1.0f/3.0f, 1.0f/3.0f, 1.0f/3.0f};
		FragmentInput	theCorner = Interpolate(v, theCornerWeights), theMiddle = Interpolate(v, theMiddleWeights);
		double			theMiddleDistance = atanh(tanh(theDistance) * cos(theAngle)),
						theMiddleParameter = log(cosh(theMiddleDistance)) / log(3.0),
						theRef[4];

		gUniforms.itsRedshiftBlack = 1.0f;
		half4	theCornerColor = RunFragment(theCorner), theMiddleColor = RunFragment(theMiddle);
		CheckTrue("the corner is black", theCornerColor.x == 0.0f && theCornerColor.y == 0.0f && theCornerColor.z == 0.0f && theCornerColor.w == 1.0f);
		ReferenceFragment(theMiddle, theMiddleParameter, 1.0, theRef);
		CheckNear("the middle's red",   theMiddleColor.x, theRef[0], 3.0e-4);
		CheckNear("the middle's green", theMiddleColor.y, theRef[1], 3.0e-4);
		CheckNear("the middle's blue",  theMiddleColor.z, theRef[2], 3.0e-4);
		CheckTrue("the middle keeps its light", theMiddleColor.z > 0.2f && theMiddleParameter < 0.75);
		printf("     a wall with its corners at z = %.3f and its middle at z = %.3f, with z_max = 2:\n"
			   "       the corner's color (%.3f, %.3f, %.3f), the middle's (%.3f, %.3f, %.3f), expected (%.3f, %.3f, %.3f);  %llu checks\n",
			cosh(theDistance) - 1.0, cosh(theMiddleDistance) - 1.0,
			theCornerColor.x, theCornerColor.y, theCornerColor.z, theMiddleColor.x, theMiddleColor.y, theMiddleColor.z,
			theRef[0], theRef[1], theRef[2], gChecks - theSectionStart);
	}

	//	triangles of every kind, with fragments all over them
	{
		static const char	*theNames[6] = {"walls and objects in hyperbolic spaces", "in spherical spaces", "in flat spaces",
											"objects of the de Sitter view", "elliptical galaxies", "elliptical galaxies of the de Sitter view"};
		for (int theKind = 0; theKind < 6; theKind++)
		{
			unsigned long long	theSectionStart = gChecks;
			TriangleCounts		theCounts;
			int					theNumTriangles = (theKind < 4 ? 2500 : 800);

			for (int n = 0; n < theNumTriangles; n++)
			{
				double	T[4][4];
				float	theGPUMatrix[16], theCorner[3][4];
				uint	thePipelineType = ShaderHyperbolicFogBoxFull;
				int		theSpaceType = 3;
				float	theCurvature = -1.0f, theLaw = 0.0f;
				bool	theProperSizeFlag = false, theGalaxyFlag = (theKind >= 4);

				if (theKind == 0 || theKind == 4)
				{
					//	a tile up to distance 9, and corners in it up to 1.9 from its center, in three forms of their four coordinates
					static const float	theLaws[3] = {0.0f, 4.0f, 1.0f};
					theLaw = theLaws[Next() % 3];
					MakeIsometry(3, Range(0.0, 1.0) * Range(0.0, 9.0), T, theGPUMatrix);
					for (int i = 0; i < 3; i++)
					{
						double	a = Range(0.05, 1.9), x = Range(-1.0, 1.0), y = Range(-1.0, 1.0), z = Range(-1.0, 1.0), r = sqrt(x*x + y*y + z*z) + 1.0e-9,
								s = (Next() % 3 == 0 ? 1.0 : (Next() % 2 == 0 ? 1.0 / cosh(a) : 2.5));
						theCorner[i][0] = (float)(s * sinh(a) * x / r);  theCorner[i][1] = (float)(s * sinh(a) * y / r);
						theCorner[i][2] = (float)(s * sinh(a) * z / r);  theCorner[i][3] = (float)(s * cosh(a));
					}
				}
				else if (theKind == 1)
				{
					static const float	theLaws[4] = {3.0f, 5.0f, 1.0f, 0.0f};
					static const uint	theTypes[3] = {ShaderSphericalFogBoxFull, ShaderSphericalFogBoxFront, ShaderSphericalFogBoxBack};
					theLaw = theLaws[Next() % 4];
					thePipelineType = theTypes[Next() % 3];
					theSpaceType = 1;  theCurvature = 1.0f;
					MakeIsometry(1, Range(0.0, 3.1), T, theGPUMatrix);
					for (int i = 0; i < 3; i++)
					{
						double	a = Range(0.02, 0.6), x = Range(-1.0, 1.0), y = Range(-1.0, 1.0), z = Range(-1.0, 1.0), r = sqrt(x*x + y*y + z*z) + 1.0e-9,
								s = (Next() % 2 == 0 ? 1.0 : 1.7);
						theCorner[i][0] = (float)(s * sin(a) * x / r);  theCorner[i][1] = (float)(s * sin(a) * y / r);
						theCorner[i][2] = (float)(s * sin(a) * z / r);  theCorner[i][3] = (float)(s * cos(a));
					}
				}
				else if (theKind == 2)
				{
					static const float	theLaws[2] = {1.0f, 0.0f};
					theLaw = theLaws[Next() % 2];
					thePipelineType = ShaderEuclideanFogBoxFull;
					theSpaceType = 2;  theCurvature = 0.0f;
					MakeIsometry(2, Range(0.0, 1.0) * Range(0.0, 14.0), T, theGPUMatrix);
					for (int i = 0; i < 3; i++)
					{
						double	s = (Next() % 2 == 0 ? 1.0 : 0.6);
						theCorner[i][0] = (float)(s * Range(-0.8, 0.8));  theCorner[i][1] = (float)(s * Range(-0.8, 0.8));
						theCorner[i][2] = (float)(s * Range(-0.8, 0.8));  theCorner[i][3] = (float) s;
					}
				}
				else
				{
					//	an object that keeps its proper size, out to z = 254, with corners up to 0.8 from its center
					//	in its Klein coordinates (for a galaxy, its center up to 0.3)
					static const double	theCosh[8] = {1.0001, 1.5, 3.0, 8.0, 12.0, 30.0, 100.0, 255.0};
					BridgeObject	theObject;
					theLaw = (Next() % 2 == 0 ? 0.0f : 4.0f);
					theProperSizeFlag = true;
					MakeTestObject(theCosh[n % 8] * Range(1.0, 1.0001), theObject);
					memcpy(T, theObject.proper, sizeof(theObject.proper));
					memcpy(theGPUMatrix, theObject.properGPU, sizeof(theObject.properGPU));
					for (int i = 0; i < 3; i++)
					{
						double	k = (theGalaxyFlag ? Range(0.0, 0.3) : Range(0.01, 0.8)), x = Range(-1.0, 1.0), y = Range(-1.0, 1.0), z = Range(-1.0, 1.0),
								r = sqrt(x*x + y*y + z*z) + 1.0e-9, s = (Next() % 2 == 0 ? 1.0 : 2.5);
						theCorner[i][0] = (float)(s * k * x / r);  theCorner[i][1] = (float)(s * k * y / r);
						theCorner[i][2] = (float)(s * k * z / r);  theCorner[i][3] = (float) s;
					}
				}
				TestTriangle(thePipelineType, theSpaceType, theCurvature, theLaw, T, theGPUMatrix, theCorner, theProperSizeFlag, theGalaxyFlag, theCounts);
			}
			printf("     %-42s %7llu fragments (%llu lit, %llu fading, %llu black), %9llu checks;  color %.1e, parameter %.1e\n",
				theNames[theKind], theCounts.fragments, theCounts.lit, theCounts.fading, theCounts.black,
				gChecks - theSectionStart, theCounts.worst, theCounts.worstParameter);
		}
	}

	//	Where there is no redshift to color by, the setting changes nothing:  the law "none",
	//	redshift colors off, and the pipelines without depth cues.
	{
		unsigned long long	theSectionStart = gChecks;
		for (int n = 0; n < 1500; n++)
		{
			double				T[4][4];
			float				theGPUMatrix[16];
			ObjectPlacementData	p = Placement(0u, GPU_VARIETY_NONE);
			VertexOutput		v[3];
			int					theCase = n % 3;

			SetPipeline(theCase == 2 ? ShaderNoFogBoxFull : ShaderHyperbolicFogBoxFull, false);
			SetUniforms(3, -1.0f, (theCase == 0 ? 2.0f : 0.0f), true);
			if (theCase == 1)
				gUniforms.itsRedshiftColoring = 0.0f;
			gUniforms.itsLightBackground = (float)(Next() % 2);
			MakeIsometry(3, Range(0.0, 6.0), T, theGPUMatrix);
			float4x4	theMatrix = GPUMatrix(theGPUMatrix);
			for (int i = 0; i < 3; i++)
				v[i] = RunVertex(theMatrix, 0u, p, mk_float4((float) Range(-0.5, 0.5), (float) Range(-0.5, 0.5), (float) Range(-0.5, 0.5), 1.0f), mk_float3(0.3f, 0.6f, 0.1f));
			for (int s = 0; s < 6; s++)
			{
				double	a = Unit(), b = Unit();
				if (a + b > 1.0) { a = 1.0 - a;  b = 1.0 - b; }
				const float		w[3] = {(float) a, (float) b, (float)(1.0 - a - b)};
				FragmentInput	f = Interpolate(v, w);
				gUniforms.itsRedshiftBlack = 0.0f;
				half4	theOff = RunFragment(f);
				gUniforms.itsRedshiftBlack = 1.0f;
				half4	theOn = RunFragment(f);
				CheckTrue("no redshift:  the setting changes nothing",
					f.redshift < 0.0f && theOn.x == theOff.x && theOn.y == theOff.y && theOn.z == theOff.z && theOn.w == theOff.w);
			}
		}
		printf("     no redshift to color by (law \"none\", colors off, no depth cues):  %llu checks\n", gChecks - theSectionStart);
	}

	//	points and stars
	{
		unsigned long long	theSectionStart = gChecks, theNumDark = 0;
		double				theWorstPoint = 0.0;
		for (int n = 0; n < 3000; n++)
		{
			BridgeObject	theObject;
			MakeTestObject(exp(Range(log(1.0001), log(300.0))), theObject);
			double	t = log(theObject.coshDistance) / log(11.0);

			SetPipeline(ShaderHyperbolicFogBoxFull, false);
			SetUniforms(3, -1.0f, (n % 4 == 3 ? 4.0f : 0.0f), (n & 1) != 0);
			gUniforms.itsRedshiftBlack		= 1.0f;
			gUniforms.itsLightBackground	= (n % 3 == 0 ? 1.0f : 0.0f);
			if ((n & 1) == 0)	//	TestPoint()'s formula has the inverse-square law in it
			{
				gUniforms.itsDimmingFlag = 1.0f;
			}
			TestPoint(theObject, theWorstPoint);

			//	a star:  its brightness is the point's cue, so past the range it gives no light at all
			ObjectPlacementData	p = Placement(0u, GPU_VARIETY_NONE);
			float4				theCenter = mk_float4(0.0f, 0.0f, 0.0f, 1.0f);
			float4x4			theMatrix = GPUMatrix(theObject.opticalGPU);
			uint				theSeed = 0u;
			uint2				theFill = uint2{0u, 0u};
			p.itsSpikes			= (n & 2 ? GPU_SPIKES_HUBBLE : GPU_SPIKES_WEBB);
			p.itsPointSizePx	= 1.5f;
			PointVertexOutput	theStar = CurvedSpacesPointVertexFunction(&theCenter, &theMatrix, gUniforms, &theSeed, p, &theFill, gVariety.data(), 0u, 0u);
			gUniforms.itsRedshiftBlack = 0.0f;
			PointVertexOutput	thePlainStar = CurvedSpacesPointVertexFunction(&theCenter, &theMatrix, gUniforms, &theSeed, p, &theFill, gVariety.data(), 0u, 0u);
			double	theLight = fmin(fmax((1.0 - t) / 0.25, 0.0), 1.0);
			CheckNear("a star's brightness", theStar.starBrightness, thePlainStar.starBrightness * theLight, 3.0e-4 * (1.0e-6 + thePlainStar.starBrightness));
			if (t < 0.7499)
				CheckTrue("a star within 3/4 of the range keeps its light", theStar.starBrightness == thePlainStar.starBrightness && theStar.pointSize == thePlainStar.pointSize);
			if (t > 1.0001)
			{
				StarFragmentInput	in;
				bool				theAllDiscarded = true;
				theNumDark++;
				CheckTrue("a star beyond the range has no brightness", theStar.starBrightness == 0.0f);
				CheckTrue("its sprite has a size", theStar.pointSize > 0.0f && theStar.pointSize < 4096.0f);
				in.color = theStar.color;  in.starBrightness = theStar.starBrightness;  in.starSize = theStar.starSize;
				in.spritePx = theStar.spritePx;  in.spikes = theStar.spikes;
				for (int a = 0; a <= 16; a++)
					for (int b = 0; b <= 16; b++)
					{
						gFragmentDiscarded = false;
						(void) CurvedSpacesStarFragmentFunction(in, mk_float2(a / 16.0f, b / 16.0f));
						if ( ! gFragmentDiscarded )
							theAllDiscarded = false;
					}
				CheckTrue("none of its pixels is drawn", theAllDiscarded);
			}
		}
		printf("     points and stars:  %llu checks (%llu stars beyond the range)\n", gChecks - theSectionStart, theNumDark);
	}

	//	the legend's lines
	{
		unsigned long long	theSectionStart = gChecks;
		char				theText[2048];
		int					theLaw;

		theLaw = BridgeLegend(5, 0, 10.0, 0, theText, sizeof(theText));
		CheckTrue("legend: the metric's de Sitter law", theLaw == 5
			&& strstr(theText, "de Sitter: z + 1 = cosh d, D_L = sinh d cosh d") != NULL
			&& strstr(theText, "z_max = 10") != NULL && strstr(theText, "black beyond") == NULL);
		theLaw = BridgeLegend(6, 1, 10.0, 0, theText, sizeof(theText));
		CheckTrue("legend: the metric's elliptical law, black beyond", theLaw == 6
			&& strstr(theText, "de Sitter, elliptical: z + 1 = 1/cos d, D_L = sin d / cos\xC2\xB2 d") != NULL
			&& strstr(theText, "z_max = 10, black beyond") != NULL);
		theLaw = BridgeLegend(1, 1, 1000.0, 0, theText, sizeof(theText));
		CheckTrue("legend: a large range, black beyond", theLaw == 1
			&& strstr(theText, "de Sitter: z + 1 = cosh d, D_L = tanh d") != NULL
			&& strstr(theText, "z_max = 1,000, black beyond") != NULL);
		theLaw = BridgeLegend(0, 0, 1000.0, 1, theText, sizeof(theText));
		CheckTrue("legend: by geometry, the law is never one of the metric's two", theLaw == 1
			&& strstr(theText, "D_L = tanh d") != NULL && strstr(theText, "sinh d cosh d") == NULL
			&& strstr(theText, "z_max = 1,000") != NULL && strstr(theText, "black beyond") == NULL);
		printf("     the legend's lines:  %llu checks\n", gChecks - theSectionStart);
	}

	printf("     %llu checks in all\n", gChecks - theStart);
}


//	------------------------------------------------------------------

//	------------------------------------------------------------------
//	8.  The placements' objects in every view (version 6.3.9)
//	------------------------------------------------------------------

//	A point at the distance d in front of the observer, in a random direction, in the space of
//	the given type (1 spherical, 2 flat, 3 hyperbolic), as a vertex in the tile's own coordinates.
static float4 PointAtDistance(int aSpaceType, double d)
{
	double	x = Range(-0.6, 0.6), y = Range(-0.5, 0.5), n = sqrt(x*x + y*y + 1.0),
			s, c;

	switch (aSpaceType)
	{
		case 1:		s = sin(d);		c = cos(d);		break;
		case 2:		s = d;			c = 1.0;		break;
		default:	s = sinh(d);	c = cosh(d);	break;
	}
	return mk_float4((float)(s * x / n), (float)(s * y / n), (float)(s / n), (float) c);
}

//	The luminosity distance of the GPU's law (0 de Sitter, 1 Hubble, 2 none, 3 elliptical,
//	4 and 5 the metric's), with DepthCueFactor()'s own limits:  0 for none.
static double GPULuminosityDistance(int aLaw, double d)
{
	double	h = (d < (double) kHalfPi ? d : (double) kHalfPi),
			c;

	switch (aLaw)
	{
		case 0:		return tanh(d);
		case 1:		return d;
		case 2:		return 0.0;
		case 3:		return sin(h);
		case 4:		return sinh(fmin(d, 20.0)) * cosh(fmin(d, 20.0));
		default:	c = fmax(cos(h), 1.0e-4);	return sin(h) / (c * c);
	}
}

//	z + 1 of the metric's two laws, with DepthCueFactor()'s own limits.
static double GPUOnePlusZ(int aLaw, double d)
{
	return (aLaw == 4 ? cosh(fmin(d, 20.0)) : 1.0 / fmax(cos(fmin(d, (double) kHalfPi)), 1.0e-4));
}

static void TestPlacementObjects()
{
	static const uint	theTypes[3] = {ShaderSphericalFogBoxFull, ShaderEuclideanFogBoxFull, ShaderHyperbolicFogBoxFull};
	static const double	theReach[3] = {3.1, 60.0, 8.0};	//	the farthest distance tried in each space
	unsigned long long	theStart = gChecks,
						theNumDimmer = 0;
	double				theWorst[3][6] = {{0.0}};	//	for each space and law, the largest difference of an object's cue from its formula

	printf("8. The placements' objects in every view (version 6.3.9):  no inverse-square factor, with the de Sitter view off too\n");

	for (int g = 0; g < 3; g++)
	{
		int		theSpaceType = g + 1;
		float	theCurvature = (g == 0 ? 1.0f : g == 1 ? 0.0f : -1.0f);

		SetPipeline(theTypes[g], false);
		for (int i = 0; i < 6000; i++)
		{
			int			theLaw		= i % 6;
			bool		theDimming	= ((i / 6) % 2) == 0;
			double		d			= (i % 5 == 0 ? Range(0.0, 0.6) : Range(0.0, theReach[g]));
			float4		thePoint	= PointAtDistance(theSpaceType, d);
			float4x4	theMatrix	= gIdentity;
			uint		theSeed		= 0u;
			uint2		theFill		= uint2{0u, 0u};

			//	In a hyperbolic space a far point's coordinates are large, and the vertex function takes
			//	the normalization from the vertex as the tile holds it, which is small.  So there the
			//	vertex is the tile's center and the tile's matrix takes it the distance d away.
			if (g == 2)
			{
				BridgeObject	theTile;
				MakeTestObject(cosh(d), theTile);
				theMatrix	= GPUMatrix(theTile.opticalGPU);
				thePoint	= mk_float4(0.0f, 0.0f, 0.0f, 1.0f);
				d			= acosh(theTile.coshDistance);
			}
			ObjectPlacementData	theWallDraw		= Placement(0u, GPU_VARIETY_NONE),
								theObjectDraw	= Placement(GPU_PLACEMENT_OBJECTS, GPU_VARIETY_NONE),
								theProperDraw	= Placement(GPU_DE_SITTER_PROPER_SIZE, GPU_VARIETY_NONE),
								theBothDraw		= Placement(GPU_DE_SITTER_PROPER_SIZE | GPU_PLACEMENT_OBJECTS, GPU_VARIETY_NONE);

			SetUniforms(theSpaceType, theCurvature, (float) theLaw, theDimming);
			VertexOutput	theWall		= RunVertex(theMatrix, 0u, theWallDraw,   thePoint, mk_float3(0.0f, 0.0f, 0.1f)),
							theObject	= RunVertex(theMatrix, 0u, theObjectDraw, thePoint, mk_float3(0.0f, 0.0f, 0.1f));

			//	the fog, the brightness 1.3 and the luminosity 0.8;  for a wall, an image of the walls'
			//	kind, the factor min(1, (D₀/D_L)²) with D₀ = 0.5 when inverse-square dimming is on;  for
			//	an object none, but 1/(z + 1)⁴ with the metric's two laws;  never more than 1024
			double	theFog		= 1.3 * 0.8 * exp(-0.25 * d),
					theDL		= GPULuminosityDistance(theLaw, d),
					theWallRef	= theFog * ((theDimming && theDL > 0.5) ? 0.25 / (theDL * theDL) : 1.0),
					theBodyRef	= theFog;
			if (theDimming && theLaw >= 4)
				theBodyRef /= pow(GPUOnePlusZ(theLaw, d), 4.0);
			theWallRef = fmin(theWallRef, 1024.0);
			theBodyRef = fmin(theBodyRef, 1024.0);

			double	theSlack = 3.0e-4 + (theLaw == 3 || theLaw == 5 ? 1.0e-6 / fmax(cos(fmin(d, (double) kHalfPi)) * cos(fmin(d, (double) kHalfPi)), 1.0e-8) : 0.0);
			if (theBodyRef > 1.0e-30)
			{
				double e = fabs(theObject.depthCue / theBodyRef - 1.0);
				if (e > theWorst[g][theLaw]) theWorst[g][theLaw] = e;
				CheckNear("an object's cue:  no inverse-square factor (1/(z + 1)⁴ with the metric's laws)", theObject.depthCue / theBodyRef, 1.0, theSlack);
			}
			else
				CheckNear("an object's cue, with no light left", theObject.depthCue, 0.0, 1.0e-20);
			if (theWallRef > 1.0e-30)
				CheckNear("a wall's cue:  the inverse-square factor as before", theWall.depthCue / theWallRef, 1.0, theSlack);
			else
				CheckNear("a wall's cue, with no light left", theWall.depthCue, 0.0, 1.0e-20);

			//	The flag changes nothing but the cue.
			CheckTrue("an object is drawn where a wall's vertex is",
				theObject.position.x == theWall.position.x && theObject.position.y == theWall.position.y
			 && theObject.position.z == theWall.position.z && theObject.position.w == theWall.position.w);
			CheckTrue("an object has a wall's redshift", theObject.redshift == theWall.redshift);
			if (theLaw <= 3 && theObject.depthCue < theWall.depthCue)
				theNumDimmer++;
			CheckTrue("with the first four laws an object is never dimmer than a wall", theLaw > 3 || theObject.depthCue >= theWall.depthCue);
			if ( ! theDimming )
				CheckTrue("without inverse-square dimming an object's cue is a wall's", theObject.depthCue == theWall.depthCue);

			//	Outside a hyperbolic space the de Sitter view's flag gives the same cue, alone or with the new one.
			if (g < 2)
			{
				VertexOutput	theProper	= RunVertex(gIdentity, 0u, theProperDraw, thePoint, mk_float3(0.0f, 0.0f, 0.1f)),
								theBoth		= RunVertex(gIdentity, 0u, theBothDraw,   thePoint, mk_float3(0.0f, 0.0f, 0.1f));
				CheckTrue("the de Sitter view's flag:  the same cue as the new flag's", theProper.depthCue == theObject.depthCue);
				CheckTrue("both flags:  the same cue as the de Sitter view's alone", theBoth.depthCue == theProper.depthCue);
			}

			//	A point keeps the inverse-square law, with the flag or without it.
			PointVertexOutput	thePointWall	= CurvedSpacesPointVertexFunction(&thePoint, &theMatrix, gUniforms, &theSeed, theWallDraw,   &theFill, gVariety.data(), 0u, 0u),
								thePointObject	= CurvedSpacesPointVertexFunction(&thePoint, &theMatrix, gUniforms, &theSeed, theObjectDraw, &theFill, gVariety.data(), 0u, 0u);
			CheckTrue("a point's color is the same with the flag",
				thePointObject.color.x == thePointWall.color.x && thePointObject.color.y == thePointWall.color.y
			 && thePointObject.color.z == thePointWall.color.z && thePointObject.color.w == thePointWall.color.w);
			CheckTrue("a point's place and size are the same with the flag",
				thePointObject.position.x == thePointWall.position.x && thePointObject.position.w == thePointWall.position.w
			 && thePointObject.pointSize == thePointWall.pointSize);
		}
	}

	//	In a hyperbolic space with the view on, an object that keeps its proper size takes both flags:
	//	the same picture and cue as with the view's flag alone.
	SetPipeline(ShaderHyperbolicFogBoxFull, false);
	for (int i = 0; i < 2000; i++)
	{
		BridgeObject		theBody;
		ObjectPlacementData	theProperDraw	= Placement(GPU_DE_SITTER_PROPER_SIZE, GPU_VARIETY_NONE),
							theBothDraw		= Placement(GPU_DE_SITTER_PROPER_SIZE | GPU_PLACEMENT_OBJECTS, GPU_VARIETY_NONE);
		float4				theVertex = mk_float4((float) Range(-0.08, 0.08), (float) Range(-0.08, 0.08), (float) Range(-0.08, 0.08), 1.0f);

		MakeTestObject(exp(Range(log(1.0001), log(250.0))), theBody);
		SetUniforms(3, -1.0f, (float)(i % 2 == 0 ? 0 : 4), (i % 4) < 2);
		float4x4		theMatrix	= GPUMatrix(theBody.properGPU);
		VertexOutput	theProper	= RunVertex(theMatrix, 0u, theProperDraw, theVertex, mk_float3(0.0f, 0.0f, 0.1f)),
						theBoth		= RunVertex(theMatrix, 0u, theBothDraw,   theVertex, mk_float3(0.0f, 0.0f, 0.1f));
		CheckTrue("the view's objects:  the same cue with both flags", theBoth.depthCue == theProper.depthCue);
		CheckTrue("the view's objects:  the same place with both flags",
			theBoth.position.x == theProper.position.x && theBoth.position.y == theProper.position.y
		 && theBoth.position.z == theProper.position.z && theBoth.position.w == theProper.position.w);
	}

	//	the largest differences, in each space for the six laws:  de Sitter, Hubble, none, elliptical,
	//	and the metric's two.  The elliptical laws have more slack near d = pi/2, where cos d is small.
	for (int g = 0; g < 3; g++)
		printf("     %-11s largest difference of an object's cue from its formula, law by law:  %.1e %.1e %.1e %.1e %.1e %.1e\n",
			(g == 0 ? "spherical:" : g == 1 ? "flat:" : "hyperbolic:"),
			theWorst[g][0], theWorst[g][1], theWorst[g][2], theWorst[g][3], theWorst[g][4], theWorst[g][5]);
	printf("     %llu checks;  %llu objects dimmer than walls with the first four laws (none expected)\n",
		gChecks - theStart, theNumDimmer);
}


int main(int argc, char **argv)
{
	static BridgeObject	theObjects[65536];
	Worst				theWorst;
	double				theWorstFrame = 0.0, theWorstGalaxy = 0.0, theWorstGalaxyCue = 0.0, theWorstPoint = 0.0;
	unsigned long long	theNumObjects = 0, theNumBeyond = 0;
	(void) theNumObjects;

	memset(&gIdentity, 0, sizeof(gIdentity));
	for (int i = 0; i < 4; i++) gIdentity.columns[i][i] = 1.0f;

	//	the variety:  a turn times a size for each entry, a luminosity and a flattening
	for (unsigned e = 0; e < GPU_SCATTER_POOL_SIZE; e++)
	{
		double q[4], n;
		do { n = 0.0; for (int i = 0; i < 4; i++) { q[i] = Range(-1.0, 1.0); n += q[i]*q[i]; } } while (n < 0.01 || n > 1.0);
		n = sqrt(n);
		double w = q[0]/n, x = q[1]/n, y = q[2]/n, z = q[3]/n, s = Range(0.5, 2.0);
		double R[9] = {	1-2*(y*y+z*z), 2*(x*y+w*z), 2*(x*z-w*y),
						2*(x*y-w*z), 1-2*(x*x+z*z), 2*(y*z+w*x),
						2*(x*z+w*y), 2*(y*z-w*x), 1-2*(x*x+y*y)};
		memset(&gVariety[e], 0, sizeof(ObjectVarietyData));
		for (int i = 0; i < 9; i++)
		{
			gVariety[e].itsMatrix[i] = (float)(s * R[i]);
			gVarietyMatrix[9*e + i]  = (double) gVariety[e].itsMatrix[i];
		}
		gVariety[e].itsLuminosity	= (float) Range(0.3, 2.5);
		gVariety[e].itsSize			= (float) s;
		gVariety[e].itsFlattening	= (float)(e % 5 == 0 ? 1.0 : Range(0.3, 0.95));
		gVariety[e].itsTint[0] = gVariety[e].itsTint[1] = gVariety[e].itsTint[2] = 1.0f;
	}

	//	1, 3, 4:  objects that the program's own code collects, in real spaces
	printf("1, 3, 4. Objects in the de Sitter view of hyperbolic spaces (their vertices, elliptical galaxies, points)\n");
	for (int a = 1; a + 1 < argc; a += 2)
	{
		const char	*theName = strrchr(argv[a], '/') ? strrchr(argv[a], '/') + 1 : argv[a];
		if (BridgeOpen(argv[a], atof(argv[a + 1])) != 0) { printf("  can't load %s\n", argv[a]); gFailures++; continue; }
		unsigned long long	theStart = gChecks, theCount = 0;
		for (int theSlot = 0; theSlot < 5; theSlot++)	//	tile centers, face centers, vertices, and two rows of several per tile
			for (int theObserver = 0; theObserver < 3; theObserver++)
			{
				int n = BridgeCollect(theSlot, 1000u + 17u * a + 5u * theSlot + theObserver, (theObserver == 0 ? 0.0 : 0.6), theObserver == 2, theObjects, 65536);
				//	the nearest objects, the farthest ones, and a sample of the rest
				for (int i = 0; i < n; i++)
				{
					if ( ! (i < 40 || i >= n - 40 || i % 23 == 0) )
						continue;
					//	With and without inverse-square dimming:  an object gets none.  One object in three
					//	takes the metric's law (the GPU's law 4), with which its light falls by 1/(z + 1)⁴
					//	when inverse-square dimming is on.
					float	theLaw = (theCount % 3 == 2 ? 4.0f : 0.0f);
					SetPipeline(ShaderHyperbolicFogBoxFull, false);
					SetUniforms(3, -1.0f, theLaw, (i & 1) != 0);
					TestObject(theObjects[i], theWorst, theWorstFrame);
					SetUniforms(3, -1.0f, 0.0f, true);
					TestPoint(theObjects[i], theWorstPoint);
					SetPipeline(ShaderHyperbolicFogBoxFull, true);
					SetUniforms(3, -1.0f, theLaw, (i & 1) == 0);
					TestGalaxy(theObjects[i], (i & 2) != 0, theWorstGalaxy, theWorstGalaxyCue);
					theCount++;
				}
			}
		theNumObjects += theCount;
		printf("  %-28s %6llu objects, %9llu checks\n", theName, theCount, gChecks - theStart);
	}

	//	objects out to z + 1 = 255, some of them reaching past the horizon
	{
		unsigned long long	theStart = gChecks;
		static const double	theCosh[10] = {1.0001, 1.5, 3.0, 10.0, 19.0, 30.0, 60.0, 120.0, 200.0, 255.0};
		for (int i = 0; i < 400; i++)
		{
			BridgeObject	theObject;
			MakeTestObject(theCosh[i % 10] * Range(1.0, 1.0001), theObject);
			float	theLaw = (i % 3 == 2 ? 4.0f : 0.0f);	//	as above
			SetPipeline(ShaderHyperbolicFogBoxFull, false);
			SetUniforms(3, -1.0f, theLaw, (i & 1) != 0);
			TestObject(theObject, theWorst, theWorstFrame);
			SetUniforms(3, -1.0f, 0.0f, true);
			TestPoint(theObject, theWorstPoint);
			SetPipeline(ShaderHyperbolicFogBoxFull, true);
			SetUniforms(3, -1.0f, theLaw, (i & 1) == 0);
			TestGalaxy(theObject, (i & 2) != 0, theWorstGalaxy, theWorstGalaxyCue);

			//	how much of a ball of Klein radius 0.05 lies beyond the horizon
			if (i % 10 >= 5)
			{
				Frame	F;
				LD		k[3], V[4];
				MakeFrame(theObject.optical, F);
				for (unsigned j = 0; j < 14; j++) { FibonacciPoint(j, 14, 0.05L, k); ProperPoint(F, k, V); if (V[3] < 0.0L) theNumBeyond++; }
			}
		}
		printf("  %-28s %6d objects, %9llu checks (%llu of their sample vertices lie beyond the horizon)\n",
			"made-up objects to z = 254", 400, gChecks - theStart, theNumBeyond);
	}
	printf("  largest differences:  proper placement vs. numerical frame %.1e;  clip position %.1e;  depth %.1e;\n"
		   "                        same picture as a wall's point %.1e;  drawn w vs. |U| %.1e;  depth cue %.1e;  redshift %.1e;\n"
		   "                        galaxy's radius %.1e, its depth cue %.1e;  point vs. optical placement %.1e\n",
		theWorstFrame, theWorst.clip, theWorst.depth, theWorst.wall, theWorst.norm, theWorst.cue, theWorst.redshift, theWorstGalaxy, theWorstGalaxyCue, theWorstPoint);

	SetPipeline(ShaderHyperbolicFogBoxFull, false);
	SetUniforms(3, -1.0f, 0.0f, true);
	TestSizeLaw();

	TestElliptical();

	TestMetricLaws();

	TestBlackBeyondRange();

	TestPlacementObjects();	//	version 6.3.9

	printf("%llu checks, %llu failures\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
