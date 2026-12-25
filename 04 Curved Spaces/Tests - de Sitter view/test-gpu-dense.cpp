//	test-gpu-dense.cpp
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.12).  See "Read Me - Tests.txt".
//
//	Test 20, the GPU's part:  the numbers in full of a row of up to 1,024 objects a tile
//	(GPU_TILE_FILL_WIDE in CurvedSpacesGPUDefinitions.h, read by TileShowsObject() in
//	CurvedSpacesGPUFunctions.metal).  The program's real GPU source (converted by
//	support/gpu/metal2cpp.py, compiled with support/gpu/metal_shim.h) runs here on the CPU.
//
//	(a)	With 1 | GPU_TILE_FILL_WIDE in the placement's itsFillFlags, object k of a tile shows exactly
//		when k is less than the tile's number in full (the entry's x), from 0 to 1,024, whatever the
//		entry's y and whatever the draw's row:  for a mesh's draw (instance = tile × objects per tile
//		+ k), with the objects the same in every tile or different in each, and for the points' draw
//		(instance = tile, vertex = k).  Every k next to the number (k = n - 2 to n + 1) is tried,
//		and others at random.  An object that shows gives every output the same to the bit as the
//		same draw without fills, and one left out goes outside the clipping box, as before.
//	(b)	Without GPU_TILE_FILL_WIDE (itsFillFlags 1), the fill words as version 6.1 reads them:
//		nothing in a tile whose word has GPU_TILE_FILL_EMPTY, the tile centers, face centers and
//		vertices unless their own empty bit is set, and row r of several per tile its first
//		(x >> 7r) & 0x7F objects for r < 4, (y >> 7(r - 4)) & 0x7F for r = 4 to 7, worked out
//		here from that description, for every row from 0 to 11 (0:  every object).
//
//	usage:	test-gpu-dense [<number of draws>]
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include "CurvedSpacesGPUFunctions.inc"	//	the GPU source as support/gpu/metal2cpp.py converts it (run-tests.sh puts it on the path);
										//	after the standard headers, because metal_shim.h defines "constant" and "device" as macros

static unsigned long long	gChecks = 0, gFailures = 0;
static void Check(bool aCondition, const char *aFormat, unsigned a = 0, unsigned b = 0, unsigned c = 0, unsigned d = 0)
{
	gChecks++;
	if ( ! aCondition )
	{
		gFailures++;
		if (gFailures <= 30)
		{
			printf("    FAILED:  ");
			printf(aFormat, a, b, c, d);
			printf("\n");
		}
	}
}

static uint64_t gState = 0x452821E638D01377ull;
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

//	the bits of a float or half value, so that outputs compare to the bit
template <typename T> static bool Same(const T &a, const T &b)	{ return memcmp(&a, &b, sizeof(T)) == 0; }
static bool Same4(float4 a, float4 b)	{ return Same(a.x, b.x) && Same(a.y, b.y) && Same(a.z, b.z) && Same(a.w, b.w); }
static bool Same3(float3 a, float3 b)	{ return Same(a.x, b.x) && Same(a.y, b.y) && Same(a.z, b.z); }

static bool SameOutput(const VertexOutput &a, const VertexOutput &b)
{
	return Same4(a.position, b.position) && Same3(a.texCoords, b.texCoords) && Same4(a.color, b.color)
		&& Same(a.depthCue, b.depthCue) && Same(a.redshift, b.redshift) && Same3(a.tint, b.tint) && a.slice == b.slice
		&& Same4(a.viewPosition, b.viewPosition) && Same4(a.modelPosition, b.modelPosition)
#if DE_SITTER_CLIPS_AT_HORIZON
		&& Same(a.clipDistance, b.clipDistance)
#endif
		&& a.lineFlag == b.lineFlag;
}
static bool SamePointOutput(const PointVertexOutput &a, const PointVertexOutput &b)
{
	return Same4(a.position, b.position) && Same(a.pointSize, b.pointSize) && Same4(a.color, b.color)
		&& Same(a.starBrightness, b.starBrightness) && Same(a.starSize, b.starSize) && Same(a.spritePx, b.spritePx)
		&& a.spikes == b.spikes;
}
static bool LeftOut(float4 aPosition)	//	outside the clipping box, as the vertex functions put an object left out
{
	return aPosition.x == 4.0f && aPosition.y == 4.0f && aPosition.z == 2.0f && aPosition.w == 1.0f;
}

//	(b)'s rule, from its description in CurvedSpacesGPUDefinitions.h
static bool WordShows(uint2 aWord, unsigned aFillRow, unsigned anIndex)
{
	unsigned	theSlot,
				theRow,
				theCount;

	if ((aWord.x & 0x80000000u) != 0u)
		return false;
	if (aFillRow == 0)
		return true;
	theSlot = aFillRow - 1;
	if (theSlot < 3)
		return ((aWord.x >> (28 + theSlot)) & 1u) == 0u;
	theRow = theSlot - 3;
	theCount = (theRow < 4 ? (aWord.x >> (7 * theRow)) : (aWord.y >> (7 * (theRow - 4)))) & 0x7Fu;
	return anIndex < theCount;
}

int main(int argc, char **argv)
{
	const unsigned	theNumDraws = (argc > 1 ? (unsigned) atoi(argv[1]) : 300);
	const unsigned	kPool = GPU_SCATTER_POOL_SIZE, kTiles = 7;
	static const unsigned	thePerTile[6] = {128, 200, 513, 1000, 1023, 1024};
	static const float4		theNoDotLight[2] = {};
	static const float4		theNoMeshVertices[12] = {};
	unsigned long long		theShown = 0, theLeftOut = 0, theWordChecks = 0;

	std::vector<float4x4>			thePlacements(kPool);
	std::vector<ObjectVarietyData>	theVariety(kPool);
	std::vector<float4>				thePoints(kPool);

	printf("20, the GPU's part.  %u draws, each with %u tiles\n", theNumDraws, kTiles);

	for (unsigned d = 0; d < theNumDraws; d++)
	{
		CurvedSpacesUniformData	u;
		ObjectPlacementData		p,
								theNoFills;
		float					theCurvature;
		unsigned				n,
								theCounts[kTiles];
		std::vector<float4x4>	theTiling(kTiles * 1024);
		std::vector<uint>		theSeeds(kTiles * 1024);
		std::vector<uint2>		theWide(kTiles * 1024),
								theWords(kTiles * 1024);

		//	the pipeline's constants:  plain objects, each geometry's fog
		gFogAndClipBoxType		= Pick(3) == 0 ? ShaderSphericalFogBoxFull : (Pick(2) == 0 ? ShaderEuclideanFogBoxFull : ShaderHyperbolicFogBoxFull);
		gUseCubeMap				= false;
		gShapeOfSpaceFigure		= 0;
		gIrregularGalaxyValue	= false;
		gIrregularGalaxy		= false;
		gUsePlainTexture		= true;
		gEllipticalGalaxyValue	= Pick(2);
		gEllipticalGalaxy		= gEllipticalGalaxyValue;
		gUsePlainTextureSample	= gUsePlainTexture && ! gEllipticalGalaxy;
		theCurvature = (gFogAndClipBoxType == ShaderSphericalFogBoxFull ? 1.0f : gFogAndClipBoxType == ShaderEuclideanFogBoxFull ? 0.0f : -1.0f);

		memset(&u, 0, sizeof(u));
		u.itsProjectionMatrixForBoxFull		= ToGPU(RandomIsometry(0.0, 1.0));
		u.itsProjectionMatrixForBoxFront	= ToGPU(RandomIsometry(0.0, 1.0));
		u.itsProjectionMatrixForBoxBack		= ToGPU(RandomIsometry(0.0, 1.0));
		u.itsPointSizePx			= (float) Range(1.0, 8.0);
		u.itsFogInverseLength		= (float) Range(0.0, 1.0);
		u.itsBrightness				= (float) Range(0.2, 3.0);
		u.itsDimmingFlag			= (float) Pick(2);
		u.itsDimmingReference		= (float) Range(0.05, 2.0);
		u.itsRedshiftLogScale		= (float) Range(0.1, 2.0);
		u.itsLightBackground		= (float) Pick(2);
		u.itsRedshiftColoring		= (float) Pick(3);
		u.itsCurvature				= theCurvature;
		u.itsDistanceLaw			= (float) Pick(3);

		//	a row of several per tile, scattered, with more than a fill word holds
		n = thePerTile[Pick(6)];
		memset(&p, 0, sizeof(p));
		p.itsCount				= n;
		p.itsDifferentPerTile	= Pick(2);
		p.itsFirst				= 0;
		p.itsLuminosity			= (float) Range(0.1, 4.0);
		p.itsPointSizePx		= (Pick(3) == 0 ? 0.0f : (float) Range(0.5, 6.0));
		p.itsFillFlags			= 1u | GPU_TILE_FILL_WIDE;
		p.itsFillRow			= 1u + GPU_FIRST_SEVERAL_ROW + Pick(8);
		p.itsVarietyMode		= (Pick(2) ? GPU_VARIETY_BY_OBJECT : GPU_VARIETY_NONE);
		p.itsDeSitter			= GPU_PLACEMENT_OBJECTS;
		theNoFills				= p;
		theNoFills.itsFillFlags	= 0u;

		//	the tiles, and their numbers in full:  some empty, some full, the rest anything from 1 to n
		for (unsigned t = 0; t < kTiles; t++)
		{
			theTiling[t]	= ToGPU(RandomIsometry(theCurvature, theCurvature > 0.5f ? 3.1 : 4.0));
			theSeeds[t]		= (uint) Next() | 0x00010000u;
			switch (Pick(4))
			{
				case 0:		theCounts[t] = 0;					break;
				case 1:		theCounts[t] = n;					break;
				default:	theCounts[t] = 1 + Pick(n);		break;
			}
			theWide[t]	= uint2{theCounts[t], (uint) Next()};	//	y is ignored
			theWords[t]	= uint2{(uint) Next(), (uint) Next()};
			if (Pick(4)) theWords[t].x &= ~GPU_TILE_FILL_EMPTY;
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

		//	(a) a vertex of the mesh and the points, for the objects next to each tile's number and some others
		VertexInput in;
		in.pos = mk_float4((float) Range(-0.3, 0.3), (float) Range(-0.3, 0.3), (float) Range(-0.3, 0.3), 1.0f);
		in.tex = mk_float3((float) Range(-1.0, 1.0), (float) Range(-1.0, 1.0), (float) Range(0.02, 0.4));
		in.col = mk_float4((float) Unit(), (float) Unit(), (float) Unit(), (float) Unit());
		for (unsigned t = 0; t < kTiles; t++)
		{
			unsigned	theIndices[12],
						theNumIndices = 0;

			for (int j = -2; j <= 1; j++)
				if ((int) theCounts[t] + j >= 0 && (int) theCounts[t] + j < (int) n)
					theIndices[theNumIndices++] = (unsigned) ((int) theCounts[t] + j);
			theIndices[theNumIndices++] = 0;
			theIndices[theNumIndices++] = n - 1;
			while (theNumIndices < 12)
				theIndices[theNumIndices++] = Pick(n);

			for (unsigned j = 0; j < theNumIndices; j++)
			{
				unsigned	k		= theIndices[j];
				bool		theRule	= (k < theCounts[t]);
				uint		iid		= t * n + k;

				VertexOutput theWith	= CurvedSpacesVertexFunction(in, theTiling.data(), u, thePlacements.data(), theSeeds.data(), p,
											theWide.data(), theVariety.data(), theNoDotLight, theNoMeshVertices, iid, 0u);
				VertexOutput theWithout	= CurvedSpacesVertexFunction(in, theTiling.data(), u, thePlacements.data(), theSeeds.data(), theNoFills,
											theWide.data(), theVariety.data(), theNoDotLight, theNoMeshVertices, iid, 0u);
				if (theRule)
				{
					Check(SameOutput(theWith, theWithout), "the mesh's draw:  tile %u (number %u of %u), object %u shows, but not as without fills",
						t, theCounts[t], n, k);
					theShown++;
				}
				else
				{
					Check(LeftOut(theWith.position), "the mesh's draw:  tile %u (number %u of %u), object %u isn't left out",
						t, theCounts[t], n, k);
					theLeftOut++;
				}

				//	the points' draw:  one instance per tile, one vertex per object
				PointVertexOutput thePointWith		= CurvedSpacesPointVertexFunction(thePoints.data(), theTiling.data(), u, theSeeds.data(), p,
														theWide.data(), theVariety.data(), k, t);
				PointVertexOutput thePointWithout	= CurvedSpacesPointVertexFunction(thePoints.data(), theTiling.data(), u, theSeeds.data(), theNoFills,
														theWide.data(), theVariety.data(), k, t);
				if (theRule)
					Check(SamePointOutput(thePointWith, thePointWithout), "the points' draw:  tile %u (number %u of %u), point %u shows, but not as without fills",
						t, theCounts[t], n, k);
				else
					Check(LeftOut(thePointWith.position), "the points' draw:  tile %u (number %u of %u), point %u isn't left out",
						t, theCounts[t], n, k);
			}
		}

		//	(b) the fill words without GPU_TILE_FILL_WIDE, for every row, objects 0 to 127 of a few tiles
		{
			ObjectPlacementData	q = p;

			q.itsCount		= 128;
			q.itsFillFlags	= 1u;
			for (unsigned r = 0; r < 12; r++)
			{
				q.itsFillRow = r;
				for (unsigned t = 0; t < 3; t++)
					for (unsigned k = 0; k < 128; k += 1 + Pick(9))
					{
						bool			theRule	= WordShows(theWords[t], r, k);
						VertexOutput	theOut	= CurvedSpacesVertexFunction(in, theTiling.data(), u, thePlacements.data(), theSeeds.data(), q,
													theWords.data(), theVariety.data(), theNoDotLight, theNoMeshVertices, t * 128 + k, 0u);
						Check(LeftOut(theOut.position) == ! theRule, "the fill words:  row %u, tile %u, object %u:  %s",
							r, t, k, theRule ? 0u : 1u);
						theWordChecks++;
					}
			}
		}
	}

	printf("    numbers in full:  %llu objects shown, the same to the bit as without fills, %llu left out (mesh and points each);  fill words as before:  %llu objects\n",
		theShown, theLeftOut, theWordChecks);
	if (gFailures == 0)
		printf("ALL PASSED (%llu checks, 0 failures)\n", gChecks);
	else
		printf("FAILED (%llu checks, %llu failures)\n", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
