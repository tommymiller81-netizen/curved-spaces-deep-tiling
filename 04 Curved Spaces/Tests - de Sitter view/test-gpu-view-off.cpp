//	test-gpu-view-off.cpp
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
//
//	Runs the program's vertex functions on many made-up draws that don't use the de Sitter view,
//	and writes every output to a file.  Built once with the GPU functions as they were just
//	before the view (support/gpu/before-the-view) and once with the present ones, the two files
//	must be identical:  the view changes nothing when it is off.
//
//	Each output of a vertex function then goes through the fragment functions, as the value at
//	one fragment, and what they return is written to the file as well.  ("Black beyond the range",
//	which version 6.2 added to the fragment function, is off in every draw here, as the view is.)
//
//	usage:	test-gpu-view-off <output file> [<number of draws>]
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include "CurvedSpacesGPUFunctions.inc"	//	the GPU source as support/gpu/metal2cpp.py converts it (run-tests.sh puts it on the path);
										//	after the standard headers, because metal_shim.h defines "constant" and "device" as macros

//	Version 6.3.9:  the vertex function's light tables for the steady dots, which only the present
//	GPU code has.  No draw here has a light model (itsDotLight is GPU_DOT_LIGHT_NONE), so they
//	are never read, and the outputs stay those of the code before the view.
#ifdef GPU_DOT_LIGHT_NONE
static const float4	gNoDotLight[2] = {};
#define DOT_LIGHT_ARGUMENT	gNoDotLight,
#else
#define DOT_LIGHT_ARGUMENT
#endif

//	Version 6.3.10:  the vertex function's mesh, for the fade of objects you are inside, and the vertex's
//	number, which only the present GPU code has.  No draw here fades (the uniforms' itsInsideFade and
//	the placements' itsFadeMode are 0), and none is a wireframe (itsWireframe is 0), so the mesh is never
//	read and the line flag is 0, and the outputs stay those of the code before the view.
#ifdef GPU_FADE_NONE
static const float4	gNoMeshVertices[12] = {};
#define MESH_VERTICES_ARGUMENT	gNoMeshVertices,
#define VERTEX_ID_ARGUMENT		, 0u
#else
#define MESH_VERTICES_ARGUMENT
#define VERTEX_ID_ARGUMENT
#endif

static uint64_t gState = 0x243F6A8885A308D3ull;
static uint64_t Next()
{
	uint64_t z = (gState += 0x9E3779B97F4A7C15ull);
	z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
	z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
	return z ^ (z >> 31);
}
static double Unit()					{ return (double)(Next() >> 11) * (1.0 / 9007199254740992.0); }
static double Range(double a, double b)	{ return a + (b - a) * Unit(); }
static unsigned Pick(unsigned n)		{ return (unsigned)(Next() % n); }

//	4 x 4 matrices acting on row vectors, as the program's do
struct M4 { double m[4][4]; };
static M4 Identity()
{
	M4 r; memset(&r, 0, sizeof(r));
	for (int i = 0; i < 4; i++) r.m[i][i] = 1.0;
	return r;
}
static M4 Mul(const M4 &a, const M4 &b)	//	first a, then b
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
static M4 RandomRotation3()
{
	double q[4], n = 0.0;
	for (int i = 0; i < 4; i++) { q[i] = Range(-1.0, 1.0); n += q[i]*q[i]; }
	n = sqrt(n); if (n < 1e-3) { q[0] = 1; q[1] = q[2] = q[3] = 0; n = 1; }
	double w = q[0]/n, x = q[1]/n, y = q[2]/n, z = q[3]/n;
	M4 r = Identity();
	r.m[0][0] = 1-2*(y*y+z*z);	r.m[0][1] = 2*(x*y+w*z);	r.m[0][2] = 2*(x*z-w*y);
	r.m[1][0] = 2*(x*y-w*z);	r.m[1][1] = 1-2*(x*x+z*z);	r.m[1][2] = 2*(y*z+w*x);
	r.m[2][0] = 2*(x*z+w*y);	r.m[2][1] = 2*(y*z-w*x);	r.m[2][2] = 1-2*(x*x+y*y);
	return r;
}
static M4 Translation(double aCurvature, double d)	//	along the first axis
{
	M4 r = Identity();
	if (aCurvature < -0.5)		{ r.m[0][0] = cosh(d); r.m[0][3] = sinh(d); r.m[3][0] = sinh(d); r.m[3][3] = cosh(d); }
	else if (aCurvature > 0.5)	{ r.m[0][0] = cos(d);  r.m[0][3] = -sin(d); r.m[3][0] = sin(d);  r.m[3][3] = cos(d);  }
	else						{ r.m[3][0] = d; }
	return r;
}
static M4 RandomIsometry(double aCurvature, double aMaxDistance)
{
	return Mul(Mul(RandomRotation3(), Translation(aCurvature, Range(0.0, aMaxDistance))), RandomRotation3());
}
static float4x4 ToGPU(const M4 &a)
{
	float4x4 r;
	for (int i = 0; i < 4; i++)
		for (int j = 0; j < 4; j++)
			r.columns[i][j] = (float) a.m[i][j];
	return r;
}

static FILE *gFile;
static void Put(const void *p, size_t n)	{ fwrite(p, 1, n, gFile); }
static void PutF(float f)					{ Put(&f, sizeof(f)); }
static void PutU(uint u)					{ Put(&u, sizeof(u)); }
static void Put4(float4 v)					{ PutF(v.x); PutF(v.y); PutF(v.z); PutF(v.w); }
static void Put3(float3 v)					{ PutF(v.x); PutF(v.y); PutF(v.z); }

//	what a fragment function returned:  its color, or zeros and a 1 if it discarded the fragment
static void PutFragment(half4 aColor)
{
	if (gFragmentDiscarded)
		aColor = mk_float4(0.0f);
	Put4(aColor);
	PutU(gFragmentDiscarded ? 1u : 0u);
	gFragmentDiscarded = false;
}

int main(int argc, char **argv)
{
	const unsigned	theNumDraws = (argc > 2 ? (unsigned) atoi(argv[2]) : 6000);
	const unsigned	kPool = GPU_SCATTER_POOL_SIZE, kTiles = 6, kCount = 5, kVertices = 16;
	static const uint	theFigures[5] = {0, 70, 154, 163, 166};
	unsigned long long	theNumOutputs = 0, theNumFragments = 0, theClipDistanceFailures = 0;
	//	places in a point's square at which the two point fragment functions run:
	//	the center, a place inside the round dot, and a corner (which the round dot leaves out)
	static const float	thePointCoords[3][2] = {{0.5f, 0.5f}, {0.3125f, 0.625f}, {0.9375f, 0.0625f}};

	if (argc < 2) { fprintf(stderr, "usage: test-gpu-view-off <output file> [<number of draws>]\n"); return 2; }
	gFile = fopen(argv[1], "wb");
	if (gFile == NULL) return 2;

	std::vector<float4x4>			theTiling(kTiles * kCount), thePlacements(kPool);
	std::vector<uint>				theSeeds(kTiles * kCount);
	std::vector<uint2>				theFills(kTiles * kCount);
	std::vector<ObjectVarietyData>	theVariety(kPool);
	std::vector<float4>				thePoints(kPool);

	for (unsigned d = 0; d < theNumDraws; d++)
	{
		CurvedSpacesUniformData	u;
		ObjectPlacementData		p;
		float					theCurvature;

		//	the pipeline's constants
		gFogAndClipBoxType		= Pick(8);
		gUseCubeMap				= Pick(2);
		gShapeOfSpaceFigure		= (Pick(4) == 0 ? theFigures[Pick(5)] : 0);
		gIrregularGalaxyValue	= (Pick(4) == 0);
		gIrregularGalaxy		= gIrregularGalaxyValue;
		gUsePlainTexture		= ! gUseCubeMap && ! gIrregularGalaxy;
		gEllipticalGalaxyValue	= Pick(2);
		gEllipticalGalaxy		= gEllipticalGalaxyValue;
		gUsePlainTextureSample	= gUsePlainTexture && ! gEllipticalGalaxy;

		switch (gFogAndClipBoxType)
		{
			case ShaderSphericalFogBoxFull: case ShaderSphericalFogBoxFront: case ShaderSphericalFogBoxBack:	theCurvature = 1.0f;	break;
			case ShaderEuclideanFogBoxFull:		theCurvature =  0.0f;	break;
			case ShaderHyperbolicFogBoxFull:	theCurvature = -1.0f;	break;
			default:							theCurvature = (float) Pick(3) - 1.0f;	break;
		}

		//	the uniforms
		memset(&u, 0, sizeof(u));
		u.itsProjectionMatrixForBoxFull		= ToGPU(RandomIsometry(0.0, 1.0));
		u.itsProjectionMatrixForBoxFront	= ToGPU(RandomIsometry(0.0, 1.0));
		u.itsProjectionMatrixForBoxBack		= ToGPU(RandomIsometry(0.0, 1.0));
		u.itsPointSizePx			= (float) Range(1.0, 8.0);
		u.itsFogInverseLength		= (Pick(3) == 0 ? 0.0f : (float) Range(0.0, 1.0));
		u.itsBrightness				= (float) Range(0.2, 3.0);
		u.itsDimmingFlag			= (float) Pick(2);
		u.itsDimmingReference		= (float) Range(0.05, 2.0);
		u.itsRedshiftLogScale		= (float) Range(0.1, 2.0);
		u.itsLightBackground		= (float) Pick(2);
		u.itsRedshiftColoring		= (float) Pick(3);
		u.itsCurvature				= theCurvature;
		u.itsDistanceLaw			= (float) Pick(3);	//	de Sitter, Hubble law, none

		//	the draw
		memset(&p, 0, sizeof(p));
		p.itsCount				= (Pick(2) ? kCount : 0);
		p.itsDifferentPerTile	= Pick(2);
		p.itsFirst				= Pick(40);
		p.itsLuminosity			= (Pick(3) == 0 ? 0.0f : (float) Range(0.1, 4.0));
		p.itsPointSizePx		= (Pick(3) == 0 ? 0.0f : (float) Range(0.5, 6.0));
		if (Pick(2)) { p.itsPointColor[0] = (float) Unit(); p.itsPointColor[1] = (float) Unit(); p.itsPointColor[2] = (float) Unit(); }
		p.itsFillFlags			= Pick(2);
		p.itsFillRow			= Pick(12);
		p.itsVarietyMode		= Pick(4) | (Pick(2) ? GPU_VARIETY_FLATTEN : 0u);
		p.itsSpikes				= (Pick(3) == 0 ? 1u + Pick(2) : 0u);

		//	the buffers
		for (unsigned i = 0; i < kTiles * kCount; i++)
		{
			theTiling[i]	= ToGPU(RandomIsometry(theCurvature, theCurvature > 0.5f ? 3.1 : 5.0));
			theSeeds[i]		= (uint) Next() | 0x00010000u;
			theFills[i]		= uint2{(uint) Next(), (uint) Next()};
			if (Pick(4)) theFills[i].x &= ~GPU_TILE_FILL_EMPTY;
		}
		for (unsigned i = 0; i < kPool; i++)
		{
			M4 t = RandomIsometry(theCurvature, 0.5), r = RandomRotation3();
			double s = Range(0.4, 2.0);
			thePlacements[i] = ToGPU(t);
			for (int a = 0; a < 3; a++)
				for (int b = 0; b < 3; b++)
					theVariety[i].itsMatrix[3*a + b] = (float)(s * r.m[a][b]);
			theVariety[i].itsLuminosity	= (float) Range(0.2, 3.0);
			theVariety[i].itsSize		= (float) s;
			theVariety[i].itsFlattening	= (float) Range(0.3, 1.0);
			for (int a = 0; a < 3; a++) theVariety[i].itsTint[a] = (float) Range(0.5, 1.5);
			theVariety[i].itsVariant	= Pick(30);
			thePoints[i] = mk_float4((float) Range(-0.4, 0.4), (float) Range(-0.4, 0.4), (float) Range(-0.4, 0.4), 1.0f);
		}

		//	the mesh's vertices, at each instance
		for (unsigned v = 0; v < kVertices; v++)
		{
			VertexInput in;
			in.pos = mk_float4((float) Range(-0.3, 0.3), (float) Range(-0.3, 0.3), (float) Range(-0.3, 0.3), 1.0f);
			if (Pick(2)) in.pos = in.pos * (1.0f / std::sqrt(std::fabs(1.0f + theCurvature * dot(in.pos.xyz, in.pos.xyz))));
			in.tex = mk_float3((float) Range(-1.0, 1.0), (float) Range(-1.0, 1.0), (float) Range(0.02, 0.4));
			in.col = mk_float4((float) Unit(), (float) Unit(), (float) Unit(), (float) Unit());
			for (uint iid = 0; iid < (p.itsCount > 0 ? kTiles * kCount : kTiles); iid++)
			{
				VertexOutput out = CurvedSpacesVertexFunction(in, theTiling.data(), u, thePlacements.data(), theSeeds.data(), p, theFills.data(), theVariety.data(), DOT_LIGHT_ARGUMENT MESH_VERTICES_ARGUMENT iid VERTEX_ID_ARGUMENT);
				Put4(out.position); Put3(out.texCoords); Put4(out.color); PutF(out.depthCue); PutF(out.redshift); Put3(out.tint); PutU(out.slice);
#ifdef GPU_DE_SITTER_PROPER_SIZE
				if (out.clipDistance != 1.0f) theClipDistanceFailures++;
#endif
				theNumOutputs++;

				//	the fragment function, with the vertex's values as the fragment's
				{
					FragmentInput			f;
					texture2d<half>			thePlainTexture;
					texturecube<half>		theCubeMapTexture;
					texture2d_array<half>	theIrregularTexture;
					sampler					theSampler;

					f.texCoords	= out.texCoords;
					f.color		= out.color;
					f.depthCue	= out.depthCue;
					f.redshift	= out.redshift;
					f.tint		= out.tint;
					f.slice		= out.slice;
#ifdef GPU_REDSHIFT_BLACK_START
					f.viewPosition	= out.viewPosition;		//	version 6.2's two additions to FragmentInput
					f.modelPosition	= out.modelPosition;
#endif
#ifdef GPU_FADE_NONE
					f.lineFlag		= out.lineFlag;			//	version 6.3.10's addition (0 here:  no wireframes)
#endif
					gFragmentDiscarded = false;
					PutFragment(CurvedSpacesFragmentFunction(f, u, thePlainTexture, theCubeMapTexture, theIrregularTexture, theSampler));
					theNumFragments++;
				}
			}
		}

		//	the points:  one instance for each tile, a vertex for each point
		for (uint iid = 0; iid < kTiles; iid++)
			for (uint vid = 0; vid < 12; vid++)
			{
				PointVertexOutput out = CurvedSpacesPointVertexFunction(thePoints.data(), theTiling.data(), u, theSeeds.data(), p, theFills.data(), theVariety.data(), vid, iid);
				Put4(out.position); PutF(out.pointSize); Put4(out.color); PutF(out.starBrightness); PutF(out.starSize); PutF(out.spritePx); PutU(out.spikes);
				theNumOutputs++;

				//	the round dot's and the star's fragment functions, at three places in the point's square
				{
					PointFragmentInput	thePoint;
					StarFragmentInput	theStar;

					thePoint.color			= out.color;
					theStar.color			= out.color;
					theStar.starBrightness	= out.starBrightness;
					theStar.starSize		= out.starSize;
					theStar.spritePx		= out.spritePx;
					theStar.spikes			= out.spikes;
					for (unsigned k = 0; k < 3; k++)
					{
						float2	theCoord = mk_float2(thePointCoords[k][0], thePointCoords[k][1]);

						gFragmentDiscarded = false;
						PutFragment(CurvedSpacesPointFragmentFunction(thePoint, theCoord));
						gFragmentDiscarded = false;
						PutFragment(CurvedSpacesStarFragmentFunction(theStar, theCoord));
						theNumFragments += 2;
					}
				}
			}
	}

	fclose(gFile);
	printf("%llu outputs of the vertex functions and %llu of the fragment functions written to %s", theNumOutputs, theNumFragments, argv[1]);
#ifdef GPU_DE_SITTER_PROPER_SIZE
	printf(";  clip distance other than 1:  %llu", theClipDistanceFailures);
#endif
	printf("\n");

	return (theClipDistanceFailures == 0 ? 0 : 1);
}
