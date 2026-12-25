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
	BufferIndexVariety			= 7,	//	added December 2026 (version 6.1):  see ObjectVarietyData
	BufferIndexDotLight			= 8,	//	added December 2026 (version 6.3.9):  see GPU_DOT_LIGHT_NONE
	BufferIndexMeshVertices		= 9		//	added December 2026 (version 6.3.10):  see GPU_FADE_NONE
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
//	Added December 2026 (version 6.3.12):  a row of several per tile may show up to 1,024 objects
//	in a tile in every view, more than a fill word's 7 bits hold.  For such a row's draws
//	itsFillFlags is 1 | GPU_TILE_FILL_WIDE, and the tile fills buffer holds, in place of the fill
//	words, the row's number in each tile in full:  the tile shows its first x objects of the row
//	(0 for an empty tile), y being 0.  The buffer then covers only the tiles that the draw takes,
//	the nearest ones that the frame budget lets show the rows (see CutDenseRows() and
//	WriteWideFills() in the C code), in the same order as the tiles' matrices.
#define GPU_TILE_FILL_WIDE			2u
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
//
//	Added December 2026 (version 6.3.9):  the steady dots (see the note "The steady dots" in
//	CurvedSpacesGPUFunctions.metal).  A draw of a placement's objects whose itsDotLight is one of the
//	light models below shares the light of each image whose radius on the screen is less than
//	GPU_DOT_START_RADIUS_PX between its mesh and a dot, which has all of it at GPU_DOT_FULL_RADIUS_PX
//	and below.  The renderer draws the dots right after the meshes, the same instances with the same
//	placement data, with a dot pipeline (gDotMode).  The light table (BufferIndexDotLight, written by
//	support/dots/make-dot-light.py as CurvedSpacesDotLight.h) holds the light of each kind of object as
//	seen from any direction, worked out from the program's own meshes and images:  the sums, over the
//	image of the object drawn in its own units without perspective, of the fragments' red, green, blue
//	and alpha, and of the largest of each fragment's red, green and blue (for the redshift colors).
//	Its entries are float4s:
//		GPU_DOT_LIGHT_FLAT		a flat square, Weeks' galaxy or one of the irregular galaxy's images, seen
//								with light L |n.z| F:  image k's block of GPU_DOT_FLAT_ENTRIES entries at
//								itsDotFirst + GPU_DOT_FLAT_ENTRIES k, for itsDotCount images, the image being
//								the slice (see ObjectVarietyData's itsVariant):  L (r, g, b, alpha), (max, its
//								radius, and the center (u, v) of its light), (0, 0, 0, 0), then its perspective
//								factor F (see below) as log F at the GPU_DOT_FLAT_GRID_SIDE² points of a grid,
//								four to an entry
//		GPU_DOT_LIGHT_GLOWS		the glows of the elliptical galaxy, the quasar and a distant galaxy cluster,
//								each vertex its own glow's:  its color times the King profile's light over
//								the glow's disk;  the table isn't used
//		GPU_DOT_LIGHT_FACES		the itsDotCount faces of a convex mesh, seen with light the sum of
//								max(0, n.v) L (in perspective, see below):  GPU_DOT_FACE_ENTRIES entries for
//								each, (nx, ny, nz, max), (r, g, b, alpha), the center c of its light and the
//								distance h = n.c of its plane from the object's center (cx, cy, cz, h), and the
//								second moments of its light about c, (Sxx, Syy, Szz, Sxy), (Sxz, Syz, 0, 0)
//		GPU_DOT_LIGHT_GRID		the light seen from each direction of a grid on the octahedron, which the
//								GPU interpolates (see DotTableLight()):  (R, the number of faces, 0, 0), then at
//								each of its (M + 1)² points, M = itsDotCount, GPU_DOT_GRID_ENTRIES entries,
//								the light's L0, L1 and L2 (see below) as (r, g, b, alpha) of each and then the
//								max of each, (max0, max1, max2, 0), then the faces, if any, as above
//	A light model other than GPU_DOT_LIGHT_NONE needs the light table bound;  GPU_DOT_LIGHT_NONE
//	draws every image as its mesh, as before.
//
//	The light seen without perspective is right to first order only.  In perspective the nearer parts of an
//	object look larger and the farther ones smaller, and in a hyperbolic space that doesn't go away with
//	distance:  a depth δ there changes the scale of an image by about e^δ however far the object is.
//	For a flat image the factor is exact.  Its point (u, v) is the 4-vector C + u a0 + v a1, whose clip
//	coordinates are B + u S0 + v S1, so its image's area there is the area at its center times
//	(1 + u b0 + v b1)^-3, with b = (S0.w, S1.w) / B.w, and F(b) is the mean of that over the image's light.
//	The grid has b0, b1 = -GPU_DOT_FLAT_GRID_REACH + 2 GPU_DOT_FLAT_GRID_REACH i / (GPU_DOT_FLAT_GRID_SIDE - 1),
//	point (i, j) being number j GPU_DOT_FLAT_GRID_SIDE + i;  beyond it the GPU takes its edge.
//	A solid object, Earth or the gyroscope, seen from the direction v at the distance D in the projective model,
//	in its own units, with kappa = 1/D:  a piece of a face at x is seen while the eye is in front of the
//	face's plane, n.v > kappa h, with its area without perspective times (n.v - kappa h) / (n.v) (1 - kappa v.x)^-3.
//	For faces the GPU takes that factor's mean over each face's light to second order in x - c (see DotFacesLight()).
//	For a grid it takes (L0 + kappa L1 + kappa² L2) / (1 - (kappa R)²), the three fitted to the object's light
//	worked out in perspective at each grid point (R being Earth's radius, or 0), times, if the grid has faces, their
//	light in perspective over their light without (the gyroscope's:  its grid holds what their sum leaves out,
//	the parts that others hide).  Kappa is taken no larger than GPU_DOT_LARGEST_KAPPA.  In a hyperbolic space,
//	far off, kappa is about the object's size (1 for Earth or the gyroscope at its usual size, so R/D is 0.1
//	there), and an object more than 6 times its usual size takes the light of one 6 times its usual size.
#define GPU_DOT_FLAT_GRID_SIDE			25
#define GPU_DOT_FLAT_GRID_REACH			3.0f
#define GPU_DOT_FLAT_ENTRIES			(3 + (GPU_DOT_FLAT_GRID_SIDE * GPU_DOT_FLAT_GRID_SIDE + 3) / 4)
#define GPU_DOT_FACE_ENTRIES			5
#define GPU_DOT_GRID_ENTRIES			4
#define GPU_DOT_LARGEST_KAPPA			6.0f	//	1/D at most, in the object's own units (Earth and the gyroscope reach 0.1 from their centers)
#define GPU_DOT_LIGHT_NONE				0u
#define GPU_DOT_LIGHT_FLAT				1u
#define GPU_DOT_LIGHT_GLOWS				2u
#define GPU_DOT_LIGHT_FACES				3u
#define GPU_DOT_LIGHT_GRID				4u
#define GPU_DOT_START_RADIUS_PX			2.0f	//	an image's radius on the screen at which its dot starts to take over
#define GPU_DOT_FULL_RADIUS_PX			1.0f	//		and at which the dot has all its light
#define GPU_DOT_GLOW_START_RADIUS_PX	3.0f	//	the same for a glow, its radius being the King profile's edge
#define GPU_DOT_GLOW_FULL_RADIUS_PX		1.5f
#define GPU_DOT_MIN_SIGMA_PX			0.6f	//	a dot's smallest Gaussian radius:  sampled once per pixel, its light
												//		then varies by less than 0.4% with its place in the pixel
#define GPU_DOT_SIGMA_PER_RADIUS		0.70710678f	//	a solid image's dot:  sigma = r/√2, its peak the mean brightness of a disk of radius r
#define GPU_DOT_GLOW_SIGMA_PER_RADIUS	0.17628285f	//	a glow's:  sigma = r sqrt(K/2π), its peak the King profile's center (K = GPU_DOT_KING_LIGHT);
													//		below GPU_DOT_GLOW_START_RADIUS_PX that is less than GPU_DOT_MIN_SIGMA_PX
#define GPU_DOT_KING_LIGHT				0.195254031f	//	the King profile over the unit disk (see EllipticalGalaxyGlow())
#define GPU_DOT_REACH					4.0f	//	the disk on which a dot is drawn, in sigmas

//	Added December 2026 (version 6.3.10):  objects you are inside (see the note of that name in
//	CurvedSpacesGPUFunctions.metal).  With the uniforms' itsInsideFade on, a draw of a partly
//	transparent kind fades each of its parts as the observer comes inside the part's outline,
//	the sphere about its center that holds it:  the part is drawn in full at its outline and
//	beyond, is gone within GPU_FADE_INNER of the outline's radius, and fades by a smoothstep of
//	the distance in between.  itsFadeMode says what the parts are:
//		GPU_FADE_NONE			no fade:  the opaque kinds, which show nothing from inside (their back
//								faces are culled), the point sources and stars, and every draw that
//								isn't a placement's objects
//		GPU_FADE_SQUARE			Weeks' galaxy and the irregular galaxy:  one square about the object's
//								center, whose outline passes through its corners
//		GPU_FADE_OBJECT_GLOWS	the quasar:  glows about the object's center that fade as one, inside
//								the outline itsFadeRadius (its host galaxy's radius, as the renderer
//								scales it) times the object's size in its row's variety
//		GPU_FADE_GLOWS			the elliptical galaxy and the galaxy cluster's glows:  each glow on its
//								own, its outline its own radius
//		GPU_FADE_SQUARES		the galaxy cluster's spirals:  each square on its own, its four corners
//								in a row in the mesh's vertex buffer (vertices 4n to 4n + 3), which the
//								vertex function reads from the buffer itself (BufferIndexMeshVertices,
//								GPU_MESH_VERTEX_WORDS float4s per vertex):  the square's center is the mean
//								of its corners and its outline passes through the farthest, the same for
//								all four of its vertices, so that the square fades as one
//	The fade scales the fragment's premultiplied color and alpha alike, so a part that is gone
//	leaves what lies behind it as it was.
#define GPU_FADE_NONE			0u
#define GPU_FADE_SQUARE			1u
#define GPU_FADE_OBJECT_GLOWS	2u
#define GPU_FADE_GLOWS			3u
#define GPU_FADE_SQUARES		4u
#define GPU_FADE_INNER			0.5f	//	a part is gone within this fraction of its outline's radius
#define GPU_MESH_VERTEX_WORDS	3u		//	the renderer's CurvedSpacesVertexData, in float4s, its position first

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
	float			itsDotFrame[9],		//	version 6.3.9 from here on:  the steady dots (see GPU_DOT_LIGHT_NONE).
										//		The object's own axes in its mesh's coordinates, by columns:
										//		its spin and tilt times its size (see DotFrameAndRadius()
										//		in CurvedSpacesOptions.c)
					itsDotRadius;		//	the distance from the object's center to its farthest point,
										//		in its own units as itsDotFrame scales them
	unsigned int	itsDotLight,		//	GPU_DOT_LIGHT_NONE, ...
					itsDotFirst,		//	the kind's first entry in the light table
					itsDotCount,		//	its number of images or faces, or its grid's M
					itsDotSeeds,		//	1 if tileSeeds holds the instances' seeds (see DotRandom()), else 0,
										//		and then no faint dot is left out (see itsDotLeastPeak)
					itsFadeMode;		//	version 6.3.10 from here on:  GPU_FADE_NONE, ... (see above)
	float			itsFadeRadius;		//	GPU_FADE_OBJECT_GLOWS's outline, in the space's own distance,
										//		as the renderer scales the object (0 for the other modes)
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

	//	Added December 2026 (version 6.3.9), also at the end:  the size of the image being drawn,
	//	in pixels, for the steady dots (see "The steady dots" in CurvedSpacesGPUFunctions.metal),
	//	and the least light at a dot's center that the color buffer keeps (0 for no least).
	float	itsImageWidthPx,
			itsImageHeightPx,
			itsDotLeastPeak;

	//	Added December 2026 (version 6.3.10), also at the end:  1 = the partly transparent objects
	//	fade as you enter them (see GPU_FADE_NONE), 0 = they don't;  1 = the objects' meshes are drawn
	//	as wireframes (see "Wireframes" in CurvedSpacesGPUFunctions.metal), 0 = as surfaces.
	float	itsInsideFade,
			itsWireframe;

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
