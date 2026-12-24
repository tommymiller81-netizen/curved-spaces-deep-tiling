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
	BufferIndexTileFills		= 6,	//	added December 2026 (version 6.1):  see ObjectPlacementData
	BufferIndexVariety			= 7		//	added December 2026 (version 6.1):  see ObjectVarietyData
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
//
//	Added December 2026 (version 6.1):  each row's variety.  With itsVarietyMode set, the variety
//	buffer holds the row's GPU_SCATTER_POOL_SIZE entries (ObjectVarietyData), and each object takes
//	one of them (as VarietyEntryIndex() in CurvedSpacesOptions.c takes it):
//		GPU_VARIETY_BY_OBJECT	the entry of its point (several per tile:  its pool point when the points
//								differ from tile to tile, otherwise its number), or entry 0 at the tile centers;
//		GPU_VARIETY_BY_TILE		the entry that its tile's seed picks, for an object at the tile centers
//								when each tile has its own objects;
//		GPU_VARIETY_BY_INSTANCE	the entry in the tile seeds buffer at its instance, which for the objects
//								at the face centers and vertices holds each object's entry.
//	GPU_VARIETY_FLATTEN, added to the mode, flattens elliptical galaxies.  The entry turns the object
//	and scales it about its center, multiplies its luminosity and tints it.  For the irregular galaxy,
//	its itsVariant is the image, the slice of the galaxy's texture array (version 6.1, step 8).
#define GPU_VARIETY_NONE			0u
#define GPU_VARIETY_BY_OBJECT		1u
#define GPU_VARIETY_BY_TILE			2u
#define GPU_VARIETY_BY_INSTANCE		3u
#define GPU_VARIETY_MODE_MASK		3u
#define GPU_VARIETY_FLATTEN			4u
//
//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's images (see gIrregularGalaxies
//	in CurvedSpacesOptions.c), each with the factor that gives it the same total light as the others:
//	the median of the images' total light, each image scaled so that the brightest 0.5% of its pixels
//	reach white, about 0.1 of Weeks' spiral galaxy's.  Computed from "irregular galaxies.png" as the
//	GPU reads it (premultiplied in 8 bits, then sRGB-decoded;  luminance 0.2126 R + 0.7152 G + 0.0722 B).
#define GPU_NUM_IRREGULAR_VARIANTS	24
#define GPU_IRREGULAR_LIGHT_FACTORS			\
	{										\
		1.5962f, 0.5923f, 2.3718f, 3.6416f, 2.0270f, 2.0002f,	\
		0.6495f, 3.9639f, 2.4114f, 0.5102f, 2.0682f, 2.0830f,	\
		1.9489f, 0.9166f, 1.6590f, 1.4571f, 3.1052f, 1.6280f,	\
		2.3980f, 0.3863f, 12.5154f, 3.7437f, 1.0858f, 1.1214f	\
	}
//
//	Added December 2026 (version 6.2):  the de Sitter view (see the note "The de Sitter view"
//	in CurvedSpacesGPUFunctions.metal).  A draw of a placement's objects sets
//		GPU_DE_SITTER_PROPER_SIZE	the objects keep their proper size.  In a hyperbolic space the draw has
//									one instance for each object, whose matrix is the object's placement in
//									the proper geometry of the observer's static universe (see
//									DeSitterProperPlacement()), and the vertex function draws each vertex
//									where the optical geometry has its place.  In every space the objects
//									get no inverse-square factor, because their apparent size carries it.
//	(Which objects are drawn is the renderer's work:  see CollectDeSitterObjects().)
#define GPU_DE_SITTER_PROPER_SIZE	1u
//
//	Added December 2026 (version 6.3.9):  in every view, every draw of a placement's objects
//	(a row of the Objects tab) also sets
//		GPU_PLACEMENT_OBJECTS		the draw is a placement's objects, which get no inverse-square factor in any
//									view.  An image larger than a pixel already dims as it shrinks:  its light
//									falls as its area does, so its light per pixel, its surface brightness,
//									stays the same, and the inverse-square law shows only once an image is
//									smaller than a pixel.  With one of the metric's two laws its light falls
//									by 1/(z + 1)⁴ instead, as in the de Sitter view.  Point sources and stars,
//									drawn by the point function, keep the inverse-square law, and so do the
//									draws that set neither flag:  the walls, the vertex figures and your own
//									images.  See DepthCueFactor() in CurvedSpacesGPUFunctions.metal.
#define GPU_PLACEMENT_OBJECTS		2u

typedef struct
{
	unsigned int	itsCount,
					itsDifferentPerTile,
					itsFirst;			//	version 6.0.1 from here on
	float			itsLuminosity,
					itsPointSizePx,
					itsPointColor[3];	//	linear RGB
	unsigned int	itsFillFlags,		//	version 6.1 from here on
					itsFillRow,
					itsVarietyMode,		//	GPU_VARIETY_NONE, ... (see above)
					itsSpikes,			//	version 6.1, step 8:  a star's diffraction spikes, GPU_SPIKES_NONE for a
										//		round point;  a star's itsPointSizePx is its size factor (see StarIntensity())
					itsDeSitter;		//	version 6.2:  GPU_DE_SITTER_... flags (version 6.3.9:  and GPU_PLACEMENT_OBJECTS),
										//		0 for a draw that isn't a placement's objects
} ObjectPlacementData;

//	Added December 2026 (version 6.1):  one entry of a row's variety, laid out as ObjectVariety
//	in CurvedSpaces-Common.h (scalars only, so that C and the Metal shading language agree).
typedef struct
{
	float			itsMatrix[9],		//	the turn times the size, by columns, for the object's (x, y, z) about its center
					itsLuminosity,		//	times the draw's luminosity
					itsSize,			//	the size factor in itsMatrix
					itsFlattening,		//	an elliptical galaxy's axis ratio, 1 for round
					itsTint[3];			//	times the object's color
	unsigned int	itsVariant;			//	for the irregular galaxy
} ObjectVarietyData;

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

	//	Added December 2026 (version 6.1.1), also at the end:  the distance law,
	//	0 = de Sitter, 1 = Hubble law, 2 = none (see EffectiveDistanceLaw()).
	//	(Version 6.2:  3 = de Sitter's elliptical space;  4 and 5 = laws 0 and 3 with the luminosity
	//	distance that the metric gives a source at rest, (z + 1)² times theirs.)
	float	itsDistanceLaw;

	//	Added December 2026 (version 6.2), also at the end:  "Black beyond the range",
	//	1 = the redshift colors end in black at z_max, 0 = they end in red as before
	//	(see RedshiftLightFactor() in CurvedSpacesGPUFunctions.metal).
	float	itsRedshiftBlack;

	//	Added December 2026 (version 6.3.1), also at the end:  the reversed depth of a hyperbolic space,
	//	1/(n - 1) for the near plane w = n z, or 0 for the usual depth (see "The reversed depth"
	//	in CurvedSpacesGPUFunctions.metal).  When it isn't 0, every matrix of the tiling group
	//	gives w - z in place of w, except those of the de Sitter view's own instances.
	float	itsReversedDepth;

} CurvedSpacesUniformData;

//	Added December 2026 (version 6.2):  with "Black beyond the range" the color ramp ends at this value
//	of the color parameter t, and the light fades from there to nothing at t = 1.
//	REDSHIFT_BLACK_START in CurvedSpaces-Common.h must have the same value.
#define GPU_REDSHIFT_BLACK_START	0.75f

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

//	Added December 2026 (version 6.1):  the star with diffraction spikes, drawn as a point sprite
//	(see CurvedSpacesStarFragmentFunction() in CurvedSpacesGPUFunctions.metal).  The GPU functions
//	and the test harness share the code below, so that the harness draws on the CPU the same star
//	that the GPU draws.  x and y are in pixels from the star's center.  The star's brightness b
//	is its depth cue (see DepthCueFactor()), 1 at full brightness, and its size s the row's
//	size.  Its light is b times StarFlux(s), in pixels of full white;  STAR_SPIKE_SHARE of it
//	is in the spikes.  A spike's surface brightness falls off with the distance t from the
//	center as t0^2 / (t0^2 + t^2), far out as 1/t^2, as a straight strut's diffraction spike
//	does, minus its value at the spike's end, so that it fades to nothing there.  The profile is
//	smooth at the center, where each spike meets the opposite one, so that the GPU's one sample
//	per pixel gets the star's light within 1% wherever the star falls within its pixel and a
//	moving star doesn't twinkle (a profile with a corner at the center, t0^2 / (t0 + t)^2,
//	varied by up to 14%).  A brighter star's spikes fade below a given level farther out, at a
//	distance that grows as sqrt(b), and so its spikes are longer:  STAR_SPIKE_LENGTH_PX * s * sqrt(b),
//	within the largest point size.
#define GPU_SPIKES_NONE			0u
#define GPU_SPIKES_HUBBLE		1u		//	four spikes, along the screen's axes
#define GPU_SPIKES_WEBB			2u		//	six long spikes, two of them vertical, and two short horizontal ones
#define STAR_CORE_SIGMA_PX		0.8f	//	the core's Gaussian radius, at size 1
#define STAR_SPIKE_SIGMA_PX		0.55f	//	a spike's Gaussian half-width
#define STAR_SPIKE_ROOT_PX		2.0f	//	t0
#define STAR_SPIKE_SHARE		0.2f	//	of the star's light
#define STAR_SPIKE_LENGTH_PX	12.0f	//	a long spike's length at brightness 1 and size 1
#define STAR_MIN_SPIKE_PX		2.0f
#define STAR_MAX_HALF_SIZE_PX	127.0f	//	half the largest point size, 255 pixels
#define STAR_WEBB_SHORT_LENGTH	0.5f	//	Webb's two short spikes:  their length, relative to a long one's,
#define STAR_WEBB_SHORT_SHARE	0.3f	//		and their light
#ifdef __METAL_VERSION__
#define STAR_FUNCTION			static inline
#define StarSqrt(x)				sqrt(x)
#define StarExp(x)				exp(x)
#define StarAtan(x)				atan(x)
#define StarMax(a, b)			max(a, b)
#define StarMin(a, b)			min(a, b)
#else
#include <math.h>
#define STAR_FUNCTION			static inline
#define StarSqrt(x)				sqrtf(x)
#define StarExp(x)				expf(x)
#define StarAtan(x)				atanf(x)
#define StarMax(a, b)			fmaxf(a, b)
#define StarMin(a, b)			fminf(a, b)
#endif

STAR_FUNCTION unsigned int StarNumSpikes(unsigned int aPattern)
{
	return (aPattern == GPU_SPIKES_HUBBLE ? 4u : (aPattern == GPU_SPIKES_WEBB ? 8u : 0u));
}

//	Spike k's direction (x, y), with y up:  Hubble's at 0, 90, 180 and 270 degrees;  Webb's long ones
//	at 90, 150, 210, 270, 330 and 30 degrees, and its short ones at 0 and 180 degrees.  Every spike
//	has an opposite one, so each line through the center is symmetric.
STAR_FUNCTION float StarSpikeX(unsigned int aPattern, unsigned int k)
{
	if (aPattern == GPU_SPIKES_HUBBLE)
		return (k == 0u ? 1.0f : (k == 2u ? -1.0f : 0.0f));
	switch (k)
	{
		case 1u:
		case 2u:	return -0.8660254f;
		case 4u:
		case 5u:	return  0.8660254f;
		case 6u:	return  1.0f;
		case 7u:	return -1.0f;
		default:	return  0.0f;
	}
}

STAR_FUNCTION float StarSpikeY(unsigned int aPattern, unsigned int k)
{
	if (aPattern == GPU_SPIKES_HUBBLE)
		return (k == 1u ? 1.0f : (k == 3u ? -1.0f : 0.0f));
	switch (k)
	{
		case 0u:	return  1.0f;
		case 1u:
		case 5u:	return  0.5f;
		case 2u:
		case 4u:	return -0.5f;
		case 3u:	return -1.0f;
		default:	return  0.0f;
	}
}

STAR_FUNCTION float StarSpikeLength(unsigned int aPattern, unsigned int k)	//	relative to a long spike's
{
	return (aPattern == GPU_SPIKES_WEBB && k >= 6u ? STAR_WEBB_SHORT_LENGTH : 1.0f);
}

STAR_FUNCTION float StarSpikeShare(unsigned int aPattern, unsigned int k)	//	relative to a long spike's
{
	return (aPattern == GPU_SPIKES_WEBB && k >= 6u ? STAR_WEBB_SHORT_SHARE : 1.0f);
}

STAR_FUNCTION float StarSpikeLengthPx(float aBrightness, float aSize)	//	a long spike's
{
	return StarMin(StarMax(STAR_SPIKE_LENGTH_PX * aSize * StarSqrt(StarMax(aBrightness, 0.0f)), STAR_MIN_SPIKE_PX),
					STAR_MAX_HALF_SIZE_PX - 3.0f * STAR_SPIKE_SIGMA_PX);
}

STAR_FUNCTION float StarHalfSizePx(float aBrightness, float aSize)	//	half the point size
{
	return StarMin(StarMax(StarSpikeLengthPx(aBrightness, aSize) + 3.0f * STAR_SPIKE_SIGMA_PX,
							4.0f * STAR_CORE_SIGMA_PX * aSize),
					STAR_MAX_HALF_SIZE_PX);
}

STAR_FUNCTION float StarFlux(float aSize)	//	the star's light at brightness 1
{
	float	theSigma = STAR_CORE_SIGMA_PX * aSize;

	return 6.2831853f * theSigma * theSigma / (1.0f - STAR_SPIKE_SHARE);
}

STAR_FUNCTION float StarIntensity(
	float			x,				//	pixels from the center, to the right
	float			y,				//	pixels from the center, up
	float			aBrightness,
	float			aSize,
	unsigned int	aPattern)		//	GPU_SPIKES_HUBBLE or GPU_SPIKES_WEBB
{
	float			theSigma,
					theLength,
					theSpikesLight,
					theTotalShare,
					theIntensity,
					t0,
					theReach,
					theEnd,
					theNorm,
					t,
					w,
					theWeight;
	unsigned int	theNumSpikes,
					k;

	theSigma		= STAR_CORE_SIGMA_PX * aSize;
	theLength		= StarSpikeLengthPx(aBrightness, aSize);
	theSpikesLight	= STAR_SPIKE_SHARE * StarFlux(aSize);
	theNumSpikes	= StarNumSpikes(aPattern);
	theTotalShare	= 0.0f;
	for (k = 0u; k < theNumSpikes; k++)
		theTotalShare += StarSpikeShare(aPattern, k);

	//	the core
	theIntensity = StarExp(-(x*x + y*y) / (2.0f * theSigma * theSigma));

	//	the spikes, each with its share of the light:  the profile's integral along the spike
	//	is t0 atan(R/t0) - R e, with e its value at the end, and across it sqrt(2 pi) sigma.
	//	A point on the spike's line through the center (t = 0) is half this spike's, half the
	//	opposite one's.
	t0 = STAR_SPIKE_ROOT_PX;
	for (k = 0u; k < theNumSpikes; k++)
	{
		theReach	= theLength * StarSpikeLength(aPattern, k);
		t			= x * StarSpikeX(aPattern, k) + y * StarSpikeY(aPattern, k);
		if (t < 0.0f || t >= theReach)
			continue;
		theWeight	= (t > 0.0f ? 1.0f : 0.5f);
		w			= y * StarSpikeX(aPattern, k) - x * StarSpikeY(aPattern, k);
		theEnd		= t0 * t0 / (t0 * t0 + theReach * theReach);
		theNorm		= (t0 * StarAtan(theReach / t0) - theReach * theEnd) * 2.5066283f * STAR_SPIKE_SIGMA_PX;
		theIntensity += theWeight * theSpikesLight * StarSpikeShare(aPattern, k) / (theTotalShare * theNorm)
					  * (t0 * t0 / (t0 * t0 + t * t) - theEnd)
					  * StarExp(-w * w / (2.0f * STAR_SPIKE_SIGMA_PX * STAR_SPIKE_SIGMA_PX));
	}

	return aBrightness * theIntensity;
}

#endif	//	CurvedSpacesGPUDefinitions_h
