//	CurvedSpacesGPUDefinitions.h
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling and depth cues (see "Read Me - Deep Tiling.txt").

#ifndef CurvedSpacesGPUDefinitions_h
#define CurvedSpacesGPUDefinitions_h

#include <simd/simd.h>


enum
{
	VertexAttributePosition		= 0,
	VertexAttributeTexCoords	= 1,
	VertexAttributeColor		= 2
};

enum
{
	BufferIndexVertexAttributes	= 0,
	BufferIndexTilingGroup		= 1,
	BufferIndexUniforms			= 2,
	BufferIndexPlacements		= 3,	//	added November 2026 (version 5):  several objects per tile
	BufferIndexTileSeeds		= 4,
	BufferIndexPlacementData	= 5,
	BufferIndexTileFills		= 6	//	added December 2026 (version 6.1):  see ObjectPlacementData
};

//	Added November 2026 (version 5):  several objects in each tile, at the points of a table
//	of placements (translations in the tile's own coordinates).  With itsCount > 0 the
//	instance index counts objects:  object k of tile t has instance index t * itsCount + k,
//	and sits at placement k, or, with itsDifferentPerTile, at placement
//	(start + k * step) mod GPU_SCATTER_POOL_SIZE, where the tile's seed holds start
//	in its low 16 bits and the (odd) step in its high 16 bits.  itsCount = 0 draws
//	one object at each instance's own matrix, as before.  Point sources take their
//	positions from the point buffer, one vertex per object and one instance per tile.
//
//	Added November 2026 (version 6.0.1):  several kinds of object per tile share one pool;
//	with itsDifferentPerTile, object k of a kind takes the pool's point number itsFirst + k
//	in the tile's sequence, so the kinds never share a point.  Each draw of an object also
//	carries its luminosity, which multiplies its depth cue (see DepthCueFactor()), and
//	a point source's size and color.  Zero in any of these last fields means the usual:
//	luminosity 1, the uniforms' point size, white.
//
//	Added December 2026 (version 6.1):  with itsFillFlags set, the tile fills buffer holds
//	each tile's fill word (see RefreshTileFill()), in the same order as the tiles' matrices,
//	as two 32-bit words (x the low half, y the high).  A tile whose word has GPU_TILE_FILL_EMPTY
//	set in x shows none of its objects.  Otherwise itsFillRow = 1 + the placement (ObjectSlot)
//	says which row the draw's objects are:  the tile centers, face centers or vertices show
//	unless their bit GPU_TILE_FILL_ROW_EMPTY_BIT + the placement is set in x, and row r of
//	several per tile shows its first (x >> 7r) & 0x7F objects for r < 4, (y >> 7(r - 4)) & 0x7F
//	for r = 4 to 7.  itsFillRow = 0 shows every object.  The objects left out are moved outside
//	the clipping box.
#define GPU_SCATTER_POOL_SIZE	1024
#define GPU_TILE_FILL_EMPTY			0x80000000u
#define GPU_TILE_FILL_ROW_EMPTY_BIT	28u
#define GPU_TILE_FILL_COUNT_BITS	7u
#define GPU_TILE_FILL_COUNT_MASK	0x7Fu
#define GPU_FIRST_SEVERAL_ROW		3u	//	ObjectSlotSeveral
typedef struct
{
	unsigned int	itsCount,
					itsDifferentPerTile,
					itsFirst;			//	version 6.0.1 from here on
	float			itsLuminosity,
					itsPointSizePx,
					itsPointColor[3];	//	linear RGB
	unsigned int	itsFillFlags,		//	version 6.1 from here on
					itsFillRow;
} ObjectPlacementData;

enum
{
	TextureIndexPrimary	= 0
};
enum
{
	SamplerIndexPrimary	= 0
};


typedef struct
{
	simd_float4x4	itsProjectionMatrixForBoxFull,
					itsProjectionMatrixForBoxFront,
					itsProjectionMatrixForBoxBack;

	__fp16	itsSphFogSaturationNear,					//	fog saturation at distance  0  (the observer)
			itsSphFogSaturationMid,						//	fog saturation at distance  π  (the antipode)
			itsSphFogSaturationFar,						//	fog saturation at distance 2π  (back at the observer again)
			itsEucFogInverseSquareSaturationDistance,	//	1 / (max_r)²
			itsHypFogInverseLogCoshSaturationDistance;	//	1 / log(cosh(max_r))

	//	Added November 2026:  diameter of point sources, in pixels.
	float	itsPointSizePx;

	//	Added November 2026 (version 3):  depth cues, used by the "fog" pipelines
	//	(see DepthCueFactor() in CurvedSpacesGPUFunctions.metal).
	//	These fields come last, so that the version 2.1 GPU functions,
	//	which the program falls back on if these fail to compile,
	//	read the fields above at the same offsets.
	float	itsFogInverseLength,		//	1/λ, or 0 for no fog
			itsBrightness,				//	overall brightness factor
			itsDimmingFlag,				//	1 = inverse-square dimming, 0 = none
			itsDimmingReference,		//	luminosity distance D₀ of full brightness
			itsRedshiftLogScale,		//	version 6:  1/ln(1 + z_max), for the redshift colors (was R_dS)
			itsLightBackground,			//	1 = white background, 0 = black
			itsRedshiftColoring;		//	0 = none, 1 = red/blue, 2 = spectrum

	//	Added November 2026 (version 4), also at the end:  the curvature of space,
	//	+1 (spherical), 0 (flat) or -1 (hyperbolic), for the elliptical galaxy.
	float	itsCurvature;

} CurvedSpacesUniformData;

//	For the most part the same GPU vertex function works for all three geometries
//	(spherical, Euclidean and hyperbolic).  The exceptions are
//
//		- a different fog formula in each geometry
//
//		- special projection matrices for use
//			in spherical spaces that lack antipodal symmetry
//			(namely odd-order lens spaces and the 3-sphere itself), to map
//			the  back hemisphere to the back  half of the clipping box, and
//			the front hemisphere to the front half of the clipping box.
//
typedef enum
{
	ShaderSphericalFogBoxFull,
	ShaderSphericalFogBoxFront,
	ShaderSphericalFogBoxBack,
	ShaderEuclideanFogBoxFull,
	ShaderHyperbolicFogBoxFull,
	ShaderNoFogBoxFull,
	ShaderNoFogBoxFront,
	ShaderNoFogBoxBack
} ShaderFogAndClipBoxType;

#endif	//	CurvedSpacesGPUDefinitions_h
