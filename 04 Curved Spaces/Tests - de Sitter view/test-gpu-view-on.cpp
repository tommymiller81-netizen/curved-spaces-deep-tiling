//	test-gpu-view-on.cpp
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
//
//	Tests of the de Sitter view's GPU functions.  The program's real GPU source (converted by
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
	return CurvedSpacesVertexFunction(in, &aMatrix, gUniforms, &gIdentity, &theSeed, p, &theFill, gVariety.data(), 0u);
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
	if (V[3] > 0.002L)
	{
		LD		d = acoshl(1.0L / V[3]);
		double	theLuminosity = 0.8 * (aVarietyMode != GPU_VARIETY_NONE ? gVariety[theEntry].itsLuminosity : 1.0),
				theCueRef = 1.3 * theLuminosity * exp(-0.25 * (double) d),
				theRedshiftRef = fmin((double) logl(1.0L / V[3]) / log(11.0), 1.0);
		double	e = fabs(out.depthCue / theCueRef - 1.0);
		if (e > aWorst.cue) aWorst.cue = e;
		CheckNear("depth cue", out.depthCue / theCueRef, 1.0, 2.0e-4);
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

static void TestGalaxy(const BridgeObject &anObject, bool aVarietyFlag, double &aWorst)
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

	//	the color against the formula:  brightness × luminosity × fog × (D₀ / tanh d)², by the redshift's color
	double	d = acosh(anObject.coshDistance),
			DL = tanh(d),
			theCue = 1.3 * 0.8 * exp(-0.25 * d) * (DL > 0.5 ? 0.25 / (DL * DL) : 1.0),
			t = fmin(log(anObject.coshDistance) / log(11.0), 1.0),
			theRed   = fmin(theCue, 1.0) * (0.10 + t * (1.00 - 0.10)),
			theBlue  = fmin(theCue, 1.0) * (1.00 + t * (0.05 - 1.00));
	CheckNear("point red",  a.color.x, theRed,  3.0e-4 * (1.0 + theRed));
	CheckNear("point blue", a.color.z, theBlue, 3.0e-4 * (1.0 + theBlue));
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

int main(int argc, char **argv)
{
	static BridgeObject	theObjects[65536];
	Worst				theWorst;
	double				theWorstFrame = 0.0, theWorstGalaxy = 0.0, theWorstPoint = 0.0;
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
					SetPipeline(ShaderHyperbolicFogBoxFull, false);
					SetUniforms(3, -1.0f, 0.0f, (i & 1) != 0);	//	with and without inverse-square dimming:  an object gets none
					TestObject(theObjects[i], theWorst, theWorstFrame);
					SetUniforms(3, -1.0f, 0.0f, true);
					TestPoint(theObjects[i], theWorstPoint);
					SetPipeline(ShaderHyperbolicFogBoxFull, true);
					TestGalaxy(theObjects[i], (i & 2) != 0, theWorstGalaxy);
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
			SetPipeline(ShaderHyperbolicFogBoxFull, false);
			SetUniforms(3, -1.0f, 0.0f, (i & 1) != 0);
			TestObject(theObject, theWorst, theWorstFrame);
			SetUniforms(3, -1.0f, 0.0f, true);
			TestPoint(theObject, theWorstPoint);
			SetPipeline(ShaderHyperbolicFogBoxFull, true);
			TestGalaxy(theObject, (i & 2) != 0, theWorstGalaxy);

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
		   "                        galaxy's radius %.1e;  point vs. optical placement %.1e\n",
		theWorstFrame, theWorst.clip, theWorst.depth, theWorst.wall, theWorst.norm, theWorst.cue, theWorst.redshift, theWorstGalaxy, theWorstPoint);

	SetPipeline(ShaderHyperbolicFogBoxFull, false);
	SetUniforms(3, -1.0f, 0.0f, true);
	TestSizeLaw();

	TestElliptical();

	printf("%llu checks, %llu failures\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
