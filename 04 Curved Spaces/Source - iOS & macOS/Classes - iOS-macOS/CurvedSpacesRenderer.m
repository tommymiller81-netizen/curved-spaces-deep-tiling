//	CurvedSpacesRenderer.m
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling (see "Read Me - Deep Tiling.txt").
//	Modified December 2026 (version 6.2): the de Sitter view (see -writeDeSitterObjectsIntoFrame:…).
//	Modified December 2026 (version 6.3.13): the synthetic deep field (see -syntheticPictureForScreenWithModelData:).


#import "CurvedSpacesRenderer.h"
#import "CurvedSpaces-Common.h"
#import "CurvedSpacesGPUDefinitions.h"
#include "CurvedSpacesDotLight.h"	//	added December 2026 (version 6.3.9):  the steady dots' light table
#import "GeometryGamesUtilities-Common.h"
#import "GeometryGamesUtilities-Mac-iOS.h"
#import "GeometryGamesFauxSimd.h"	//	Metal file would need explicit path
#import <MetalKit/MetalKit.h>
#import <QuartzCore/QuartzCore.h>	//	added December 2026 (version 6.3.13), for CACurrentMediaTime()
#import <ImageIO/ImageIO.h>	//	added November 2026, for LoadTexture()
#include <math.h>	//	added November 2026
#if TARGET_OS_OSX
#import <AppKit/AppKit.h>	//	added November 2026 (version 3), for ReportGPUFunctionFallback()
#import <CoreText/CoreText.h>	//	added November 2026 (version 6.0.1), for CreateLegendImage()
#endif

//	Added November 2026:  the most objects drawn at vertices in one frame
//	(4,194,304 instance matrices, 256 MiB per in-flight buffer set).
//	The visible tiles come sorted near to far, so the farthest objects are the ones left out.
#define MAX_VERTEX_OBJECTS	(1u << 22)

//	Added December 2026 (version 6.2):  DE_SITTER_MAX_OBJECTS, the most objects of one placement
//	that the de Sitter view draws in a hyperbolic space, is in CurvedSpaces-Common.h since version 6.3.2.

//	Added December 2026 (version 6.3.13):  the color space that the frame buffer's numbers are taken to be in
//	(see GeometryGamesRenderer.m), in which the synthetic deep field's picture must be made.
#if TARGET_OS_OSX
#define SYNTHETIC_PICTURE_IN_DISPLAY_P3	true
#else
#define SYNTHETIC_PICTURE_IN_DISPLAY_P3	false
#endif


//	How big should the possible centerpieces be?
#ifdef SHAPE_OF_SPACE_CH_16
#define EARTH_RADIUS		0.20	//	Use larger-than-normal  Earth  in Seifert-Weber space.
#define GALAXY_RADIUS		0.17	//	Use smaller-than-normal galaxy in Poincaré dodecahedral space.
#else
#define EARTH_RADIUS		0.1
#define GALAXY_RADIUS		0.25
#endif

//	Added November 2026 (version 4):  the elliptical galaxy, a glowing ball
//	drawn as a 16-gon that faces the observer (see EllipticalGalaxyVertex()
//	in CurvedSpacesGPUFunctions.metal).  The color is a warm white, as for
//	an old stellar population; premultiplied alpha, linear sRGB.
#define ELLIPTICAL_GALAXY_RADIUS	0.30
#define ELLIPTICAL_GALAXY_SIDES		16
#define ELLIPTICAL_GALAXY_COLOR		{1.00, 0.72, 0.45, 1.00}
//	Added November 2026 (version 6.0.1):  the quasar, three glows that add their light
//	(King profiles, as the elliptical galaxy's) and a point of fixed size for the nucleus:
//	a faint warm host galaxy, a blue-white halo two fifths of its size, and a small bright core.
#define QUASAR_HOST_RADIUS			0.30
#define QUASAR_HOST_COLOR			{0.20, 0.144, 0.090, 0.0}	//	the elliptical galaxy's color, at 0.2
#define QUASAR_HALO_RADIUS			0.12
#define QUASAR_HALO_COLOR			{0.22, 0.34, 0.75, 0.0}
#define QUASAR_CORE_RADIUS			0.02
#define QUASAR_CORE_COLOR			{1.00, 1.10, 1.30, 0.0}
#define QUASAR_NUCLEUS_PIXELS		3.0							//	at size 1
#define QUASAR_NUCLEUS_COLOR		{0.80f, 0.90f, 1.00f}		//	linear RGB

//	Added November 2026 (version 5):  the galaxy cluster (see MakeGalaxyCluster()
//	in CurvedSpacesOptions.c), with radius CLUSTER_RADIUS in the program's units
//	at normal size.  Images whose cluster is less than CLUSTER_NEAR_PIXELS in radius
//	on the screen show only the brightest galaxies, and images less than
//	CLUSTER_DISTANT_PIXELS a single glow (see -writeBandsIntoBufferSet:…).
#define CLUSTER_RADIUS				0.45
#define CLUSTER_NEAR_PIXELS			40.0
#define CLUSTER_DISTANT_PIXELS		8.0
#define CLUSTER_SEED				1

//	At most CLUSTER_MAX_FULL_IMAGES images show every galaxy, and at most
//	CLUSTER_MAX_NEAR_IMAGES more the brightest ones, which keeps the cost bounded
//	in flat spaces, where distant clusters shrink only slowly.
#define CLUSTER_MAX_FULL_IMAGES		4096
#define CLUSTER_MAX_NEAR_IMAGES		49152

//	Added November 2026 (version 5):  the partly transparent objects are drawn back to
//	front in bands of distance, every kind in a band before the next nearer band.
#define MAX_BANDS					16

//	Added December 2026 (version 6.3.9):  the steady dots (see "The steady dots" in
//	CurvedSpacesGPUFunctions.metal).  In a color buffer of 8 bits a channel (or the 10 bits
//	of the iOS formats), a faint dot keeps only part of its light, so a share of the dots
//	whose light at the center would be less than these is drawn that much brighter.
//	An 8-bit sRGB simulation of the dots (test 18) gave the light lost on average:
//	at a peak of 0.02 on a black background about 0.6%, at a darkening of 0.3 on a white one
//	about 1%.  A buffer of half floats keeps it all.
#define DOT_LEAST_PEAK_ON_BLACK		0.02f
#define DOT_LEAST_PEAK_ON_WHITE		0.30f

//	How fast should the galaxy, Earth and gyroscope spin?
//	Express their speeds as integer multiples of the default rotation speed.
//	The reason they're integer multiples is that itsRotationAngle
//	occasionally jumps by 2π.
#define EARTH_SPEED				2
#define GALAXY_SPEED			1
#define GYROSCOPE_SPEED			6

//	How big should the dart that represents the observer be?
//
//	Note:  In a 3-sphere, the image of the dart at the user's origin
//	and/or antipodal point will display correctly iff the clipping distance
//	is at most about DART_INNER_WIDTH/2.
//
#define DART_HALF_LENGTH	0.050
#define DART_OUTER_WIDTH	0.017
#define DART_INNER_WIDTH	0.004

//	What colors should the fletches be?
#define DART_COLOR_FLETCH_LEFT		PREMULTIPLY_RGBA(1.000, 0.250, 0.375, 1.0)	//	linear sRGB color coordinates
#define DART_COLOR_FLETCH_RIGHT		PREMULTIPLY_RGBA(0.250, 1.000, 0.375, 1.0)	//	linear sRGB color coordinates
#define DART_COLOR_FLETCH_BOTTOM	PREMULTIPLY_RGBA(0.250, 0.375, 1.000, 1.0)	//	linear sRGB color coordinates
#define DART_COLOR_FLETCH_TOP		PREMULTIPLY_RGBA(1.000, 1.000, 0.250, 1.0)	//	linear sRGB color coordinates
#define DART_COLOR_TAIL				PREMULTIPLY_RGBA(0.500, 0.500, 0.500, 1.0)	//	linear sRGB color coordinates

//	How many levels of detail should we support?
#define MAX_NUM_LOD_LEVELS	4

//	Added November 2026 (version 3).
//	Above this many visible tiles, compose the tile and view matrices in parallel.
#define PARALLEL_TILE_WRITE_THRESHOLD	65536
#define TILE_WRITE_BLOCK_SIZE			16384


#ifdef START_OUTSIDE
//	When viewing the fundamental polyhedron from outside,
//	how far away should it sit?
#define EXTRINSIC_VIEWING_DISTANCE	0.75
#endif


typedef struct
{
	simd_float4		pos;	//	position (x,y,z,w)
	simd_float3		tex;	//	2D texture coordinates (u,v,-) or cube map texture coordinates (u,v,w)
	faux_simd_half4	col;	//	premultiplied (αR,αG,αB,α)
} CurvedSpacesVertexData;
//	Added December 2026 (version 6.3.10):  the GPU functions read a vertex's position from the mesh
//	itself, as GPU_MESH_VERTEX_WORDS float4s a vertex (see GPU_FADE_SQUARES).
_Static_assert(sizeof(CurvedSpacesVertexData) == 16 * GPU_MESH_VERTEX_WORDS, "CurvedSpacesVertexData isn't GPU_MESH_VERTEX_WORDS float4s");


typedef struct
{
	Matrix	itsViewMatrix;

	double	itsProjectionMatrixForBoxFull[4][4],
			itsProjectionMatrixForBoxFront[4][4],
			itsProjectionMatrixForBoxBack[4][4];

} ViewProjectionMatrixSet;


//	ARC can't handle object references within C structs,
//	so package up the following as Objective-C objects instead.

@interface TilingBufferSet : NSObject
{
@public
	//	How many visible cells does this TilingBufferSet hold?
	//
	//		The buffers may include empty space at the end,
	//		following the valid matrices, so we can't rely
	//		on the buffer sizes to tell us how many matrices are present.
	//
	unsigned int	itsNumPlainTiles,
					itsNumReflectedTiles,
					itsTotalNumTiles,
					itsNumInvertedTiles;

	//	For opaque content, we'll want to draw
	//	the plain images and the reflected images separately,
	//	to get the backface culling right.
	//
	//		On macOS (non-deferred rendering) it may be
	//			more efficient to draw the scene front-to-back
	//			to minimize overdraw.
	//		On iOS (deferred rendering) the drawing order
	//			shouldn't matter, because the renderer
	//			sorts all triangles before it draws anything.
	//
	//	These buffers contain only the visible tiles' matrices,
	//	already post-multiplied by the view matrix.
	//
	id<MTLBuffer>	itsPlainFrontToBackTilingBuffer,
					itsReflectedFrontToBackTilingBuffer;

	//	On iOS as well as macOS, it's essential that we draw
	//	all semi-transparent content in a single pass,
	//	back-to-front, to get the transparency right.
	//
	//	Curved Spaces' only semi-transparent content is the galaxy,
	//	which we draw with backface culling disabled.
	//	If we needed to draw semi-transparent surfaces
	//	with distinct front and back faces, then this approach
	//	wouldn't work.  Luckily we don't need to do that.
	//
	//	This buffer contains only the visible tiles' matrices,
	//	already post-multiplied by the view matrix.
	//
	id<MTLBuffer>	itsFullBackToFrontTilingBuffer;
	
	//	For spherical spaces with antipodal symmetry,
	//	we need render only the front hemisphere,
	//	because any scenery in the back hemisphere
	//	gets precisely eclipsed by its antipodal objects
	//	in the front hemisphere.
	//	But for spherical spaces without antipodal symmetry
	//	(for example odd-order lens spaces and the 3-sphere itself),
	//	we need to render the back and front hemispheres separately.
	//
	//		Note #1:  Performance isn't an issue for these
	//		small spherical symmetry groups, so to keep
	//		the code simple we copy the whole group into the buffer,
	//		with no culling or sorting whatsoever.
	//
	//		Note #2:  Partially transparent scenery might
	//		not get rendered correctly in the back hemisphere.
	//		To render it correctly, we'd need to create
	//		an array of pointers and sort them according
	//		to the distance from the observer to the inverted images.
	//		To avoid this issue, -encodeFullSphereWithEncoder:…
	//		doesn't render partially transparent scenery.
	//
	//	Each matrix in this buffer will be post-multiplied
	//	by the antipodal map as well as the view matrix.
	//
	id<MTLBuffer>	itsInvertedTilingBuffer;

	//	Added November 2026 (version 5):  each tile's choice of scattered objects
	//	(Honeycell's itsScatterSeed), in the same orders as the plain, reflected
	//	and full buffers above, when some kind of object differs from tile to tile;
	//	otherwise nil.
	id<MTLBuffer>	itsPlainSeedBuffer,
					itsReflectedSeedBuffer,
					itsFullSeedBuffer;

	//	Added December 2026 (version 6.3.9):  do the seed buffers hold the tiles' own seeds,
	//	as -writeSeedsIntoBufferSet:… writes them, which the steady dots may use (see DotRandom()
	//	in the .metal file)?  The sets of objects at the vertices and face centers and the
	//	de Sitter view's hold the objects' variety entries there instead.
	bool			itsTileSeedsFlag;

	//	Added December 2026 (version 6.1):  each tile's fill word (Honeycell's itsFillWord),
	//	in the same orders as the plain, reflected, full and inverted buffers above, when some
	//	tile differs from the others in what it shows (see TileFillActive());  otherwise nil.
	//	The sets of objects at the vertices and face centers have none:  their instances
	//	are objects, and the empty tiles' objects are left out of them.  (The words are 64 bits
	//	since the rows got their own fills;  the GPU functions read each as a uint2.)
	id<MTLBuffer>	itsPlainFillBuffer,
					itsReflectedFillBuffer,
					itsFullFillBuffer,
					itsInvertedFillBuffer;

	//	Added December 2026 (version 6.3.12):  the frame budget's cut of the rows of several per tile
	//	(see CutDenseRows()):  when itsDenseCut.itsActive, a row scattered in the tiles is drawn in the
	//	nearest itsDenseCut.itsNumTiles tiles only, of which the first itsNumPlainTiles plain ones and the
	//	first itsNumReflectedTiles reflected ones.  And for each row r whose tiles may show more than
	//	a fill word holds while the tiles differ (itsWideFillNeeded[r]), its numbers in full in those
	//	tiles (see GPU_TILE_FILL_WIDE and WriteWideFills()), in the same three orders as the tiles'
	//	matrices;  otherwise nil.  All zero, inactive and nil in the sets that only ever hold
	//	other instances (the vertex and face objects, the de Sitter view's).
	DenseRowsCut	itsDenseCut;
	bool			itsWideFillNeeded[MAX_SEVERAL_KINDS];
	id<MTLBuffer>	itsPlainWideFillBuffers[MAX_SEVERAL_KINDS],
					itsReflectedWideFillBuffers[MAX_SEVERAL_KINDS],
					itsFullWideFillBuffers[MAX_SEVERAL_KINDS];

	//	Added November 2026 (version 5):  bands of distance for the partly transparent
	//	objects, as ranges [itsBandEdges[b], itsBandEdges[b+1]) of front-to-back indices
	//	(tiles, or objects for the vertex objects), with the galaxy cluster's level
	//	of detail in each band.
	unsigned int	itsNumBands,
					itsBandEdges[MAX_BANDS + 1],
					itsClusterLevels[MAX_BANDS];
}
@end
@implementation TilingBufferSet
@end

@interface Mesh : NSObject
{
@public
	unsigned int	itsNumFacets;
	id<MTLBuffer>	itsVertexBuffer,
					itsIndexBuffer;
	bool			itsCubeMapFlag;	//	true = cube map;  false = traditional texture
	bool			itsEllipticalFlag;	//	added November 2026 (version 4):  the elliptical galaxy's disk
	bool			itsNoDepthWriteFlag;	//	added November 2026 (version 5):  drawn without writing depth
	bool			itsIrregularFlag;	//	added December 2026 (version 6.1, step 8):  the irregular galaxy's square
	//	Added December 2026 (version 6.3.9):  the steady dots' light model for this level of detail,
	//	the part of the light table worked out from this very mesh (see ObjectPlacementData and
	//	SetObjectDotLights()), or GPU_DOT_LIGHT_NONE (0) for no dots.
	unsigned int	itsDotLight,
					itsDotFirst,
					itsDotCount;
	//	Added December 2026 (version 6.3.10):  how the mesh's parts fade as the observer comes inside
	//	them, or GPU_FADE_NONE (0) for not at all (see "Objects you are inside" in the .metal file).
	unsigned int	itsFadeMode;
}
@end
@implementation Mesh
@end

@interface MeshSet : NSObject
{
@public
	//	itsMeshes[0] represents the finest level of detail
	//		and must always be present.
	//
	//	itsMeshes[1], itsMeshes[2], …
	//		are optional and represent successively coarser levels of detail.
	//
	//	Unused levels must be set to nil.
	//
	Mesh	*itsMeshes[MAX_NUM_LOD_LEVELS];
}
@end
@implementation MeshSet
@end

//	Added November 2026 (version 5):  one frame's objects, for every kind shown;
//	version 6:  for every placement (ObjectSlot) shown, each with its own kind.
//	Each kind has one or two parts (the galaxy cluster's glows and spirals).
//	(Version 6:  the objects at face centers, like those at vertices, are instances,
//	one per face of the tiling;  see -writeAnchoredObjectsIntoBufferSet:… .)
@interface ObjectFrameData : NSObject
{
@public
	bool								itsShown[NUM_OBJECT_SLOTS];
	CenterpieceType						itsKind[NUM_OBJECT_SLOTS];			//	version 6
	ObjectLocation						itsLocation[NUM_OBJECT_SLOTS];		//	where this frame draws them
	MeshSet								*itsMeshSets[NUM_OBJECT_SLOTS][2];	//	with the current rotation and size
	id<MTLBuffer>						itsPlacements[NUM_OBJECT_SLOTS];	//	scattered objects' translations
	unsigned int						itsNumPerTile[NUM_OBJECT_SLOTS];
	bool								itsDifferentPerTile[NUM_OBJECT_SLOTS];
	id<MTLBuffer>						itsPoints[NUM_OBJECT_SLOTS];		//	point sources' positions
	NSUInteger							itsNumPoints[NUM_OBJECT_SLOTS];
	//	Added November 2026 (version 6.0.1):  each placement's luminosity, whether it draws points
	//	(point sources and quasar nuclei) and their size and color, and for a row of several per tile
	//	with points different in each tile, the first of the points it takes (see SeveralFirst()).
	float								itsLuminosity[NUM_OBJECT_SLOTS];
	bool								itsPointsFlag[NUM_OBJECT_SLOTS];
	float								itsPointSizePx[NUM_OBJECT_SLOTS],
										itsPointColor[NUM_OBJECT_SLOTS][3];
	unsigned int						itsFirst[NUM_OBJECT_SLOTS];
	//	Added December 2026 (version 6.1):  each placement's variety, a copy of its entries
	//	(md->itsVariety[]) for the GPU functions, and how its objects take them (GPU_VARIETY_…).
	id<MTLBuffer>						itsVariety[NUM_OBJECT_SLOTS];
	unsigned int						itsVarietyMode[NUM_OBJECT_SLOTS];
	//	Added December 2026 (version 6.2):  the de Sitter view.  itsDeSitterFlags (GPU_DE_SITTER_…)
	//	goes into the placement data of every draw of the frame's objects (version 6.3.9:  with
	//	GPU_PLACEMENT_OBJECTS, which every such draw sets, in every view).  In a hyperbolic space
	//	the view draws each placement's objects as instances of the placement's own set here,
	//	one instance for each object that the view keeps (see -writeDeSitterObjectsIntoFrame:…);
	//	otherwise itsDeSitterInstances is false and the sets are nil.
	unsigned int						itsDeSitterFlags;
	bool								itsDeSitterInstances;
	TilingBufferSet						*itsDeSitterSets[NUM_OBJECT_SLOTS];
	//	Added December 2026 (version 6.3.9):  each placement's objects' own axes and radius
	//	for their steady dots, with this frame's turn and size (see DotFrameAndRadius()).
	float								itsDotFrame[NUM_OBJECT_SLOTS][9],
										itsDotRadius[NUM_OBJECT_SLOTS];
	//	Added December 2026 (version 6.3.10):  a quasar's outline for the fade of objects you are inside,
	//	its host galaxy's radius with this frame's size (see GPU_FADE_OBJECT_GLOWS), 0 for the other kinds.
	float								itsFadeRadius[NUM_OBJECT_SLOTS];
}
@end
@implementation ObjectFrameData
@end

//	Added December 2026 (version 6.1):  the C code's ObjectVariety and the GPU functions'
//	ObjectVarietyData must agree field by field.
_Static_assert(sizeof(ObjectVariety) == sizeof(ObjectVarietyData), "ObjectVariety and ObjectVarietyData differ in size");
_Static_assert(offsetof(ObjectVariety, itsLuminosity) == offsetof(ObjectVarietyData, itsLuminosity)
			&& offsetof(ObjectVariety, itsTint) == offsetof(ObjectVarietyData, itsTint)
			&& offsetof(ObjectVariety, itsVariant) == offsetof(ObjectVarietyData, itsVariant),
			"ObjectVariety and ObjectVarietyData differ in layout");
_Static_assert(VARIETY_POOL_SIZE == GPU_SCATTER_POOL_SIZE, "the variety's entries and the GPU functions' pool differ in number");

static id<MTLBuffer> BufferOfLength(
	id<MTLDevice>	aDevice,
	id<MTLBuffer>	aBuffer,
	NSUInteger		aLength)
{
	//	Added December 2026 (version 6.1):  nil for no length, aBuffer if it's long enough,
	//	otherwise a new one 25% longer than required (as in -writeSortedVisibleTilesIntoBufferSet:…).
	if (aLength == 0)
		return nil;
	if ([aBuffer length] >= aLength)
		return aBuffer;
	return [aDevice newBufferWithLength:(NSUInteger)(1.25 * aLength) options:MTLResourceStorageModeShared];
}

static bool VarietyNeedsSeeds(unsigned int aVarietyMode)
{
	//	Added December 2026 (version 6.1):  do the objects take their entries from the tile seeds buffer?
	return (aVarietyMode & GPU_VARIETY_MODE_MASK) == GPU_VARIETY_BY_TILE
		|| (aVarietyMode & GPU_VARIETY_MODE_MASK) == GPU_VARIETY_BY_INSTANCE;
}

//	Added November 2026 (version 5):  several objects per tile (see ObjectPlacementData).
typedef struct
{
	unsigned int						itsCount;			//	objects per tile, or 0 for one at each instance's matrix
	bool								itsDifferentPerTile;
	__unsafe_unretained id<MTLBuffer>	itsPlacements;		//	translations, as float4x4
	unsigned int						itsFirst;			//	version 6.0.1:  see ObjectPlacementData
} ScatterDraw;



//	Added December 2026 (version 6.1, step 8):  are a placement's points at the face centers drawn
//	as the face objects' instances, one point per face, rather than as each tile's points at all
//	its face centers?  With variety, so that each face's object takes its own entry;  and for a
//	star, because the two tiles on either side of a face would otherwise each draw the face's
//	star, and the blended star would come out twice as bright.
#define FacePointsAsInstances(aFrame, s)	((aFrame)->itsLocation[s] == ObjectsAtFaceCenters			\
											&& ((aFrame)->itsVarietyMode[s] != GPU_VARIETY_NONE || KindIsStar((aFrame)->itsKind[s])))
#define SpikesOfKind(aKind)					((aKind) == CenterpieceStarHubble ? GPU_SPIKES_HUBBLE :			\
											 ((aKind) == CenterpieceStarWebb ? GPU_SPIKES_WEBB : GPU_SPIKES_NONE))

//	Added December 2026 (version 6.1, step 8):  MakePipelineState()'s choice of shading.
//	(Before, a bool said whether the pipeline was the elliptical galaxy's, so false and true
//	still mean ShadingPlain and ShadingElliptical.)
enum
{
	ShadingPlain		= 0,
	ShadingElliptical	= 1,
	ShadingIrregular	= 2,
	ShadingDot			= 3		//	version 6.3.9:  the steady dots (see "The steady dots" in the .metal file)
};

static id<MTLRenderPipelineState>	MakePipelineState(id<MTLDevice> aDevice, MTLPixelFormat aColorPixelFormat, id<MTLLibrary> aGPUFunctionLibrary,
										bool aMultisamplingFlag, ShaderFogAndClipBoxType aShaderFogAndClipBoxType, bool aCubeMapFlag, bool anAlphaBlendingFlag,
										unsigned int aShading);	//	version 6.1, step 8:  ShadingPlain, ShadingElliptical or ShadingIrregular (version 6.3.9:  or ShadingDot)
static TilingBufferSet				*MakeEmptyTilingBufferSet(void);
static MeshSet						*MakeEmptyMeshSet(void);
static Mesh							*MakeEmptyMesh(void);
static void							RefreshDirichletWalls(MeshSet *aMeshSet, id<MTLDevice> aDevice, ModelData *md);
static MeshSet						*MakeCenterpieceMeshSet(CenterpieceType aCenterpieceType, id<MTLDevice> aDevice);
static MeshSet						*MakeEarthMeshSet(id<MTLDevice> aDevice);
static MeshSet						*MakeGalaxyMeshSet(id<MTLDevice> aDevice);
static MeshSet						*MakeEllipticalGalaxyMeshSet(id<MTLDevice> aDevice);	//	added November 2026 (version 4)
static MeshSet						*MakeIrregularGalaxyMeshSet(id<MTLDevice> aDevice);	//	added December 2026 (version 6.1, step 8)
static bool							CenterpieceIsTransparent(CenterpieceType aCenterpieceType);
static void							MakeGalaxyClusterMeshSets(id<MTLDevice> aDevice, MeshSet **aGlowMeshSet, MeshSet **aSpiralMeshSet);	//	added November 2026 (version 5)
static MeshSet						*MakeQuasarMeshSet(id<MTLDevice> aDevice);	//	added November 2026 (version 6.0.1)
static void							AddGlowToArrays(CurvedSpacesVertexData *someVertices, UInt16 (*someFacets)[3],
										unsigned int *aNumVertices, unsigned int *aNumFacets,
										const double aCenter[3], double aRadius, const double aColor[4]);
static Mesh							*MakeMeshFromVertexData(id<MTLDevice> aDevice, CurvedSpacesVertexData *someVertices, unsigned int aNumVertices,
										UInt16 (*someFacets)[3], unsigned int aNumFacets);
static ObjectLocation				EffectiveObjectLocation(ModelData *md, unsigned int aKind, bool aPlacementsAvailable);
static double						LargestScaleOfKind(ModelData *md, CenterpieceType aKind);	//	added November 2026 (version 6)
static unsigned int					NumObjectParts(unsigned int aKind);
static bool							KindHasDots(CenterpieceType aKind);						//	added December 2026 (version 6.3.9)
static void							SetObjectDotLights(CenterpieceType aKind, MeshSet *aMeshSet);	//	version 6.3.9
static MeshSet						*MakeGyroscopeMeshSet(id<MTLDevice> aDevice);
#ifdef SHAPE_OF_SPACE_CH_7
static MeshSet						*MakeCubeMeshSet(id<MTLDevice> aDevice);
#endif
static MeshSet						*MakeVertexFigureMeshSet(id<MTLDevice> aDevice, ModelData *md);
static MeshSet						*MakeObserverMeshSet(id<MTLDevice> aDevice);
static Mesh							*MakeMeshFromArrays(id<MTLDevice> aDevice,
										unsigned int aNumMeshVertices, double (*someMeshVertexPositions)[4], double (*someMeshVertexTexCoords)[3], double (*someMeshVertexColors)[4],
										unsigned int aNumMeshFacets, unsigned int (*someMeshFacets)[3],
										bool aCubeMapFlag);
static unsigned int					GetNumLevelsOfDetail(MeshSet *aMeshSet);
static double						MeshSetKleinRadius(MeshSet *aMeshSet);	//	version 6.2
static bool							ReadMeshKleinRadius(Mesh *aMesh, double *aKleinRadius);	//	version 6.3.5
static id<MTLRenderPipelineState>	MakeStarPipelineState(id<MTLDevice> aDevice, MTLPixelFormat aColorPixelFormat, id<MTLLibrary> aGPUFunctionLibrary,
										bool aMultisamplingFlag, ShaderFogAndClipBoxType aShaderFogAndClipBoxType);	//	version 6.1, step 8
static id<MTLRenderPipelineState>	MakePointPipelineState(id<MTLDevice> aDevice, MTLPixelFormat aColorPixelFormat, id<MTLLibrary> aGPUFunctionLibrary,
										bool aMultisamplingFlag, ShaderFogAndClipBoxType aShaderFogAndClipBoxType);
static id<MTLRenderPipelineState>	MakeLegendPipelineState(id<MTLDevice> aDevice, MTLPixelFormat aColorPixelFormat, id<MTLLibrary> aGPUFunctionLibrary,
										bool aMultisamplingFlag);	//	version 6.0.1
static simd_float4					ScaleCenterpieceVertex(simd_float4 aPosition, double aScale, SpaceType aSpaceType);
static double						ScaledGlowRadius(double aRadius, double aScale, SpaceType aSpaceType);	//	version 6.3.10
static id<MTLTexture>				LoadTexture(MTKTextureLoader *aTextureLoader, NSString *aTextureName,
										NSDictionary<MTKTextureLoaderOption, id> *someTextureLoaderOptions, NSError **anError);


//	Privately-declared methods
//	Added November 2026 (version 3).
static void							ReportGPUFunctionFallback(NSString *someMessages);
static bool							WriteVisibleTileMatricesInParallel(Honeycomb *aHoneycomb, Matrix *aViewMatrix,
										simd_float4x4 *aPlainBufferData, simd_float4x4 *aReflectedBufferData, simd_float4x4 *aFullBufferData,
										bool aReversedDepthFlag);	//	version 6.3.1

@interface CurvedSpacesRenderer()

- (void)   setUpPipelineStates;
- (void)shutDownPipelineStates;
- (void)makePipelineStatesWithLibrary:(id<MTLLibrary>)theGPUFunctionLibrary;	//	added November 2026 (version 3)
- (bool)allPipelineStatesExist;												//	added November 2026 (version 3)
- (void)makeEllipticalPipelineStatesWithLibrary:(id<MTLLibrary>)theGPUFunctionLibrary;	//	added November 2026 (version 4)
- (bool)dotsAvailable;																	//	added December 2026 (version 6.3.9)
- (id<MTLRenderPipelineState>)dotPipelineStateForSpace:(SpaceType)aSpaceType fog:(bool)aFogFlag;	//	version 6.3.9
- (float)dotLeastPeakWithModelData:(ModelData *)md;										//	version 6.3.9

- (void)   setUpDepthStencilState;
- (void)shutDownDepthStencilState;
- (bool)usesReversedDepthInSpace:(SpaceType)aSpaceType;								//	added December 2026 (version 6.3.1)
- (id<MTLDepthStencilState>)depthStencilStateForSpace:(SpaceType)aSpaceType;			//	version 6.3.1
- (id<MTLDepthStencilState>)transparentDepthStencilStateForSpace:(SpaceType)aSpaceType;	//	version 6.3.1

- (void)   setUpFixedBuffersWithModelData:(ModelData *)md;
- (void)shutDownFixedBuffers;

- (void)   setUpInflightBuffers;
- (void)shutDownInflightBuffers;

- (void)   setUpTextures;
- (void)shutDownTextures;

- (void)   setUpSamplers;
- (void)shutDownSamplers;

- (ViewProjectionMatrixSet)makeViewProjectionMatrixSetForImageSize:(CGSize)anImageSize modelData:(ModelData *)md;
- (void)writeUniformsIntoBuffer:(id<MTLBuffer>)aUniformsBuffer forImageSize:(CGSize)anImageSize matrixSet:(ViewProjectionMatrixSet)aMatrixSet modelData:(ModelData *)md;
- (void)writeSortedVisibleTilesIntoBufferSet:(TilingBufferSet *)aTilingBufferSet forImageSize:(CGSize)anImageSize matrixSet:(ViewProjectionMatrixSet)aMatrixSet
	objectReach:(double)anObjectReach modelData:(ModelData *)md;	//	version 6.3.5:  objectReach
- (double)objectReachForFrame:(ObjectFrameData *)aFrame modelData:(ModelData *)md;	//	version 6.3.5
- (void)writeDenseCutIntoBufferSet:(TilingBufferSet *)aTilingBufferSet objectFrame:(ObjectFrameData *)aFrame forImageSize:(CGSize)anImageSize
	matrixSet:(ViewProjectionMatrixSet)aMatrixSet objectReach:(double)anObjectReach modelData:(ModelData *)md;	//	version 6.3.12
- (void)encodeLegendWithEncoder:(id<MTLRenderCommandEncoder>)anEncoder renderPassDescriptor:(MTLRenderPassDescriptor *)aRenderPassDescriptor
	modelData:(ModelData *)md;	//	version 6.0.1

//	Added December 2026 (version 6.3.13):  the synthetic deep field.
- (bool)drawsSyntheticFieldWithModelData:(ModelData *)md;
- (void)forgetSyntheticPictures;
- (id<MTLTexture>)syntheticPictureForScreenWithModelData:(ModelData *)md;
- (id<MTLTexture>)syntheticPictureOfWidth:(unsigned int)aWidth height:(unsigned int)aHeight level:(unsigned int)aLevel
	reusing:(id<MTLTexture>)aTexture modelData:(ModelData *)md;
- (void)encodeSyntheticPicture:(id<MTLTexture>)aPicture withEncoder:(id<MTLRenderCommandEncoder>)anEncoder;

@end


@implementation CurvedSpacesRenderer
{
	//	Modified November 2026 (version 5):  every kind of object has its own meshes
	//	and texture, made when the kind is first shown (see -updateMeshesAndTexturesAsNeededUsingModelData:).
	//	Part 1 is the galaxy cluster's spirals;  the other kinds have only part 0.
	MeshSet						*itsUnrotatedObjectMeshSets[NUM_OBJECT_TYPES][2];
	id<MTLTexture>				itsObjectTextures[NUM_OBJECT_TYPES];
	bool						itsObjectMade[NUM_OBJECT_TYPES];

	//	Added November 2026 (version 6.0.1):  the placement data for the placement being drawn,
	//	with its luminosity and point size and color;  each draw adds its own count of objects
	//	per tile (see ObjectPlacementData).  All zero outside -encodeObjectsWithEncoder:… .
	ObjectPlacementData			itsSlotPlacement;

	//	Added December 2026 (version 6.1):  whether the draws now under way are a placement's
	//	objects, which an empty tile leaves out (see -bindFillsForTiling:…).
	bool						itsFillApplies;

	//	Added December 2026 (version 6.3.12):  whether the draws now under way are a row of several
	//	per tile scattered in the tiles, which the frame budget may keep to the nearest tiles
	//	(see -denseDrawInTiling:), and which row (0 to MAX_SEVERAL_KINDS - 1).
	bool						itsDenseDraw;
	unsigned int				itsDenseRow;

	id<MTLBuffer>				itsUniformBuffer[NUM_INFLIGHT_BUFFERS];
	TilingBufferSet				*itsTilingBufferSet[NUM_INFLIGHT_BUFFERS];
	ObjectFrameData				*itsObjectFrames[NUM_INFLIGHT_BUFFERS];	//	added November 2026 (version 5)
	MeshSet						*itsTransformedObserverMeshSet[NUM_INFLIGHT_BUFFERS];
	
	id<MTLRenderPipelineState>	itsRenderPipelineStateSphericalFogBoxFull,
								itsRenderPipelineStateSphericalFogBoxFullCubeMap,
								itsRenderPipelineStateSphericalFogBoxFullBlended,
								itsRenderPipelineStateSphericalFogBoxFront,
								itsRenderPipelineStateSphericalFogBoxFrontCubeMap,
								itsRenderPipelineStateSphericalFogBoxBack,
								itsRenderPipelineStateSphericalFogBoxBackCubeMap,
								itsRenderPipelineStateEuclideanFogBoxFull,
								itsRenderPipelineStateEuclideanFogBoxFullCubeMap,
								itsRenderPipelineStateEuclideanFogBoxFullBlended,
								itsRenderPipelineStateHyperbolicFogBoxFull,
								itsRenderPipelineStateHyperbolicFogBoxFullCubeMap,
								itsRenderPipelineStateHyperbolicFogBoxFullBlended,
								itsRenderPipelineStateNoFogBoxFull,
								itsRenderPipelineStateNoFogBoxFullCubeMap,
								itsRenderPipelineStateNoFogBoxFullBlended,
								itsRenderPipelineStateNoFogBoxFront,
								itsRenderPipelineStateNoFogBoxFrontCubeMap,
								itsRenderPipelineStateNoFogBoxBack,
								itsRenderPipelineStateNoFogBoxBackCubeMap;
	id<MTLDepthStencilState>	itsDepthStencilState,
								itsTransparentDepthStencilState;	//	added November 2026 (version 5):  tests depth without writing it
	//	Added December 2026 (version 6.3.1):  the same two for the reversed depth of a hyperbolic space,
	//	which keep the greater depth (see -usesReversedDepthInSpace:).
	id<MTLDepthStencilState>	itsReversedDepthStencilState,
								itsReversedTransparentDepthStencilState;

	//	Added November 2026:  point sources, and objects at the centers of faces or at vertices.
	id<MTLRenderPipelineState>	itsPointPipelineStateSphericalFog,
								itsPointPipelineStateEuclideanFog,
								itsPointPipelineStateHyperbolicFog,
								itsPointPipelineStateNoFog;

	//	Added November 2026 (version 4):  the elliptical galaxy, which needs
	//	the version 3 GPU functions (or later), and is otherwise left out.
	id<MTLRenderPipelineState>	itsEllipticalPipelineStateSphericalFog,
								itsEllipticalPipelineStateEuclideanFog,
								itsEllipticalPipelineStateHyperbolicFog,
								itsEllipticalPipelineStateNoFog;
	//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's pipelines and the stars'.
	id<MTLRenderPipelineState>	itsIrregularPipelineStateSphericalFog,
								itsIrregularPipelineStateEuclideanFog,
								itsIrregularPipelineStateHyperbolicFog,
								itsIrregularPipelineStateNoFog,
								itsStarPipelineStateSphericalFog,
								itsStarPipelineStateEuclideanFog,
								itsStarPipelineStateHyperbolicFog,
								itsStarPipelineStateNoFog;
	//	Added December 2026 (version 6.3.9):  the steady dots' pipelines (see "The steady dots"
	//	in CurvedSpacesGPUFunctions.metal), their light table, and the quad that a solid object's
	//	dot is drawn on;  without all of them no object has a dot (see -dotsAvailable).
	//	itsDotPass tells -encodeTypicalSpaceWithEncoder:… to draw the opaque objects' dots
	//	rather than their meshes.
	id<MTLRenderPipelineState>	itsDotPipelineStateSphericalFog,
								itsDotPipelineStateEuclideanFog,
								itsDotPipelineStateHyperbolicFog,
								itsDotPipelineStateNoFog;
	id<MTLBuffer>				itsDotLightBuffer;
	Mesh						*itsDotQuadMesh;
	bool						itsDotPass;
	//	Added December 2026 (version 6.3.10):  while -encodeObjectsWithEncoder:… draws the objects'
	//	meshes as wireframes, so that -encodeTransparentMesh:… can draw their dots filled between them.
	bool						itsObjectLines;
	TilingBufferSet				*itsVertexTilingBufferSet[NUM_INFLIGHT_BUFFERS];	//	one instance matrix per vertex object
	TilingBufferSet				*itsFaceTilingBufferSet[NUM_INFLIGHT_BUFFERS];		//	version 6:  one per face object

	//	itsDirichletWallsMeshSet and itsVertexFigureMeshSet
	//	get used directly by the GPU.
	//	By contrast, itsUnrotatedObjectMeshSets and
	//	itsUntransformedObserverMeshSet serve only
	//	as the input data that gets transformed and written to
	//	itsObjectFrames and itsTransformedObserverMeshSet
	//	once per frame.
	MeshSet						*itsDirichletWallsMeshSet,
								*itsVertexFigureMeshSet,
								*itsUntransformedObserverMeshSet;

	id<MTLTexture>				itsWoodWallTexture,
								itsPaperWallTexture,
								itsStoneVertexFigureTexture,
								itsWhiteObserverTexture;

	id<MTLSamplerState>			itsAnisotropicTextureSampler;

	//	Added November 2026 (version 3).  Did the version 3 GPU functions compile?
	//	If not, the renderer uses the version 2.1 GPU functions, which lack
	//	the version 3 depth cues, and itsGPUFallbackMessages holds the compiler's messages
	//	until they have been reported.
	bool						itsDepthCuesAvailable;
	NSString					*itsGPUFallbackMessages;

	//	Added November 2026 (version 3).  Is the field of view narrow enough
	//	for the higher levels of detail?  Set once per frame.
	bool						itsNarrowView;

	//	Added November 2026 (version 6.0.1):  the legend (see -encodeLegendWithEncoder:…).
	//	The texture is remade whenever its text, size or colors change.
	id<MTLRenderPipelineState>	itsLegendPipelineState;		//	nil if the GPU functions lack it
	id<MTLDepthStencilState>	itsLegendDepthStencilState;	//	neither tests nor writes depth
	id<MTLSamplerState>			itsLegendSampler;
	id<MTLTexture>				itsLegendTexture;
	NSString					*itsLegendTextureText;
	double						itsLegendTextureFontPx,
								itsLegendTextureMaxWidthPx;
	bool						itsLegendTextureLight;

	//	Added December 2026 (version 6.3.13):  the synthetic deep field's picture on the screen
	//	(see -syntheticPictureForScreenWithModelData:), with what the legend and the panel say of it.
	SyntheticPacer				itsSyntheticPacer;
	id<MTLTexture>				itsSyntheticTextures[NUM_INFLIGHT_BUFFERS];
	unsigned int				itsSyntheticTextureIndex;	//	the latest picture's
	bool						itsSyntheticPictureIsShown;	//	a frame on the screen has the latest picture (added January 2027, version 6.3.18)
	NSMutableData				*itsSyntheticPixels;		//	where the pictures are made
	SyntheticReport				itsSyntheticScreenReport;
	bool						itsMovieFrame;				//	while a video's frame is being drawn
}


- (id)initWithLayer:(CAMetalLayer *)aLayer device:(id<MTLDevice>)aDevice
	multisampling:(bool)aMultisamplingFlag depthBuffer:(bool)aDepthBufferFlag stencilBuffer:(bool)aStencilBufferFlag
{
	self = [super initWithLayer:aLayer device:aDevice
		multisampling:aMultisamplingFlag depthBuffer:aDepthBufferFlag stencilBuffer:aStencilBufferFlag
		mayExportWithTransparentBackground:false];
	if (self != nil)
	{
	}
	return self;
}


#pragma mark -
#pragma mark graphics setup/shutdown

- (void)setUpGraphicsWithModelData:(ModelData *)md
{
	//	This method gets called once when the view is first created, and then
	//	again whenever the app comes out of background and re-enters the foreground.
	//
	//		Technical note:  An added advantage of setting up the graphics here,
	//		instead of in initWithLayer:…, is that we avoid calling [self …]
	//		from within the initializer.  In the present implementation,
	//		calls to [self …] from the initializer would be harmless,
	//		but the risk is that if we ever wrote a subclass of this class,
	//		then such calls would be received by a not-yet-fully-initialized object.
	//
	
	[super setUpGraphicsWithModelData:md];

	[self setUpPipelineStates];
	//	Added November 2026 (version 3).
	md->itsDepthCuesAvailable = itsDepthCuesAvailable;
	if (itsGPUFallbackMessages != nil)
	{
		ReportGPUFunctionFallback(itsGPUFallbackMessages);
		itsGPUFallbackMessages = nil;
	}
	[self setUpDepthStencilState];
	[self setUpFixedBuffersWithModelData:md];
	[self setUpInflightBuffers];
	[self setUpTextures];
	[self setUpSamplers];

	//	Added December 2026 (version 6.3.9):  with the version 3 GPU functions, the steady dots
	//	should be there.  If Metal couldn't make their part, the program runs on without them
	//	(see -dotsAvailable), and says so in the log, which GitHub's Mac shows from the program's
	//	runs for tests 15 and 17 (see "Read Me - Tests.txt").
#if ! (defined(CENTERPIECE_DISPLACEMENT) || defined(SHAPE_OF_SPACE_CH_7) || defined(SHAPE_OF_SPACE_CH_15) || defined(SHAPE_OF_SPACE_CH_16))
	if (itsDepthCuesAvailable && ! [self dotsAvailable])
		NSLog(@"warning:  the steady dots are off:  Metal could not make %@.",
			(itsDotLightBuffer == nil || itsDotQuadMesh == nil) ? @"their light table's buffer or their quad" : @"their pipeline states");
#endif

	//	There's no urgent need to redraw the space immediately,
	//	but it seems like a good thing to do anyhow,
	//	so if there are ever any problems, they'll be visible immediately.
	//
	md->itsChangeCount++;
}

- (void)shutDownGraphicsWithModelData:(ModelData *)md
{
	//	This method gets called when the view
	//	leaves the foreground and goes into the background.
	//	There's no need to call it when the view gets deallocated,
	//	because at that point ARC automatically releases all
	//	the view's Metal objects.

	[self shutDownPipelineStates];
	[self shutDownDepthStencilState];
	[self shutDownFixedBuffers];
	[self shutDownInflightBuffers];
	[self shutDownTextures];
	[self shutDownSamplers];
	
	[super shutDownGraphicsWithModelData:md];
}

- (void)setUpPipelineStates
{
	id<MTLLibrary>	theGPUFunctionLibrary;
	NSError			*theError	= nil;

	//	Modified November 2026 (version 3).  Compile the version 3 GPU functions.
	//	If they fail to compile, or any of their pipeline states fails to build,
	//	fall back to the version 2.1 GPU functions, which lack the version 3
	//	depth cues (fog length, inverse-square dimming, brightness and
	//	the light background).  See makeGPUFunctionLibraryFromSource:header:
	//	in GeometryGamesRenderer.m.
	itsDepthCuesAvailable	= false;
	itsGPUFallbackMessages	= nil;

	theGPUFunctionLibrary = [self makeGPUFunctionLibraryFromSource:@"CurvedSpacesGPUFunctions"
															header:@"CurvedSpacesGPUDefinitions"
															 error:&theError];
	if (theGPUFunctionLibrary != nil)
	{
		[self makePipelineStatesWithLibrary:theGPUFunctionLibrary];
		if ([self allPipelineStatesExist])
		{
			itsDepthCuesAvailable = true;
			[self makeEllipticalPipelineStatesWithLibrary:theGPUFunctionLibrary];	//	added November 2026 (version 4)
		}
		else
			itsGPUFallbackMessages = @"The version 3 GPU functions compiled, but Metal could not build their pipeline states.";
	}
	else
	{
		itsGPUFallbackMessages = (theError != nil ?
			[theError localizedDescription] :
			@"The program's Resources/Shaders folder is missing CurvedSpacesGPUFunctions.metal or CurvedSpacesGPUDefinitions.h.");
	}

	if ( ! itsDepthCuesAvailable )
	{
		//	A failure here gets reported as fatal.
		theGPUFunctionLibrary = [self makeGPUFunctionLibraryFromSource:@"CurvedSpacesGPUFunctions-v2.1"
																header:@"CurvedSpacesGPUDefinitions-v2.1"];
		[self makePipelineStatesWithLibrary:theGPUFunctionLibrary];
	}

	//	Added November 2026 (version 6.0.1):  the legend, from whichever GPU functions are in use.
	//	Without it, the program runs as before, with no legend.
	itsLegendPipelineState = (theGPUFunctionLibrary != nil ?
		MakeLegendPipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag) : nil);
}

- (void)makePipelineStatesWithLibrary:(id<MTLLibrary>)theGPUFunctionLibrary
{

	itsRenderPipelineStateSphericalFogBoxFull			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFull,		false,	false,	false);
	itsRenderPipelineStateSphericalFogBoxFullCubeMap	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFull,		true,	false,	false);
	itsRenderPipelineStateSphericalFogBoxFullBlended	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFull,		false,	true,	false);

	itsRenderPipelineStateSphericalFogBoxFront			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFront,	false,	false,	false);
	itsRenderPipelineStateSphericalFogBoxFrontCubeMap	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFront,	true,	false,	false);

	itsRenderPipelineStateSphericalFogBoxBack			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxBack,		false,	false,	false);
	itsRenderPipelineStateSphericalFogBoxBackCubeMap	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxBack,		true,	false,	false);

	itsRenderPipelineStateEuclideanFogBoxFull			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderEuclideanFogBoxFull,		false,	false,	false);
	itsRenderPipelineStateEuclideanFogBoxFullCubeMap	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderEuclideanFogBoxFull,		true,	false,	false);
	itsRenderPipelineStateEuclideanFogBoxFullBlended	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderEuclideanFogBoxFull,		false,	true,	false);

	itsRenderPipelineStateHyperbolicFogBoxFull			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderHyperbolicFogBoxFull,	false,	false,	false);
	itsRenderPipelineStateHyperbolicFogBoxFullCubeMap	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderHyperbolicFogBoxFull,	true,	false,	false);
	itsRenderPipelineStateHyperbolicFogBoxFullBlended	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderHyperbolicFogBoxFull,	false,	true,	false);

	itsRenderPipelineStateNoFogBoxFull					= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFull,			false,	false,	false);
	itsRenderPipelineStateNoFogBoxFullCubeMap			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFull,			true,	false,	false);
	itsRenderPipelineStateNoFogBoxFullBlended			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFull,			false,	true,	false);

	itsRenderPipelineStateNoFogBoxFront					= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFront,			false,	false,	false);
	itsRenderPipelineStateNoFogBoxFrontCubeMap			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFront,			true,	false,	false);

	itsRenderPipelineStateNoFogBoxBack					= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxBack,			false,	false,	false);
	itsRenderPipelineStateNoFogBoxBackCubeMap			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxBack,			true,	false,	false);

	//	Added November 2026:  point sources.
	itsPointPipelineStateSphericalFog	= MakePointPipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFull);
	itsPointPipelineStateEuclideanFog	= MakePointPipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderEuclideanFogBoxFull);
	itsPointPipelineStateHyperbolicFog	= MakePointPipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderHyperbolicFogBoxFull);
	itsPointPipelineStateNoFog			= MakePointPipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFull);
}

- (void)makeEllipticalPipelineStatesWithLibrary:(id<MTLLibrary>)theGPUFunctionLibrary	//	added November 2026 (version 4)
{
	//	Blended pipelines with the elliptical galaxy's function constant set.
	//	If one fails, the elliptical galaxy is left out; nothing else changes.
	itsEllipticalPipelineStateSphericalFog	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFull,	false,	true,	true);
	itsEllipticalPipelineStateEuclideanFog	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderEuclideanFogBoxFull,	false,	true,	true);
	itsEllipticalPipelineStateHyperbolicFog	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderHyperbolicFogBoxFull,	false,	true,	true);
	itsEllipticalPipelineStateNoFog			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFull,			false,	true,	true);

	//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's pipelines and the stars'.
	//	If one fails, its kind is left out;  nothing else changes.
	itsIrregularPipelineStateSphericalFog	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFull,	false,	true,	ShadingIrregular);
	itsIrregularPipelineStateEuclideanFog	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderEuclideanFogBoxFull,	false,	true,	ShadingIrregular);
	itsIrregularPipelineStateHyperbolicFog	= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderHyperbolicFogBoxFull,	false,	true,	ShadingIrregular);
	itsIrregularPipelineStateNoFog			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFull,			false,	true,	ShadingIrregular);
	itsStarPipelineStateSphericalFog		= MakeStarPipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFull);
	itsStarPipelineStateEuclideanFog		= MakeStarPipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderEuclideanFogBoxFull);
	itsStarPipelineStateHyperbolicFog		= MakeStarPipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderHyperbolicFogBoxFull);
	itsStarPipelineStateNoFog				= MakeStarPipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFull);

	//	Added December 2026 (version 6.3.9):  the steady dots' pipelines, blended, for the full clipping box.
	//	If one fails, no object gets a dot (see -dotsAvailable);  nothing else changes.
	itsDotPipelineStateSphericalFog			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderSphericalFogBoxFull,	false,	true,	ShadingDot);
	itsDotPipelineStateEuclideanFog			= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderEuclideanFogBoxFull,	false,	true,	ShadingDot);
	itsDotPipelineStateHyperbolicFog		= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderHyperbolicFogBoxFull,	false,	true,	ShadingDot);
	itsDotPipelineStateNoFog				= MakePipelineState(itsDevice, itsColorPixelFormat, theGPUFunctionLibrary, itsMultisamplingFlag, ShaderNoFogBoxFull,			false,	true,	ShadingDot);
}

//	Added December 2026 (version 6.3.9):  the steady dots (see "The steady dots" in CurvedSpacesGPUFunctions.metal).
- (bool)dotsAvailable
{
	//	Not with the version 2.1 GPU functions, nor in the builds that move the centerpiece
	//	or make the Shape of Space figures, whose objects differ from those that
	//	the light table was worked out for.
#if (defined(CENTERPIECE_DISPLACEMENT) || defined(SHAPE_OF_SPACE_CH_7) || defined(SHAPE_OF_SPACE_CH_15) || defined(SHAPE_OF_SPACE_CH_16))
	return false;
#else
	return itsDepthCuesAvailable
		&& itsDotPipelineStateSphericalFog	!= nil
		&& itsDotPipelineStateEuclideanFog	!= nil
		&& itsDotPipelineStateHyperbolicFog	!= nil
		&& itsDotPipelineStateNoFog			!= nil
		&& itsDotLightBuffer				!= nil
		&& itsDotQuadMesh					!= nil;
#endif
}

- (id<MTLRenderPipelineState>)dotPipelineStateForSpace:(SpaceType)aSpaceType fog:(bool)aFogFlag
{
	if ( ! aFogFlag )
		return itsDotPipelineStateNoFog;
	switch (aSpaceType)
	{
		case SpaceSpherical:	return itsDotPipelineStateSphericalFog;
		case SpaceHyperbolic:	return itsDotPipelineStateHyperbolicFog;
		default:				return itsDotPipelineStateEuclideanFog;
	}
}

- (float)dotLeastPeakWithModelData:(ModelData *)md
{
	//	The faintest dot that the color buffer keeps well (see DOT_LEAST_PEAK_ON_BLACK).
	if (itsColorPixelFormat == MTLPixelFormatRGBA16Float)
		return 0.0f;
	return ((md->itsLightBackgroundFlag && itsDepthCuesAvailable) ? DOT_LEAST_PEAK_ON_WHITE : DOT_LEAST_PEAK_ON_BLACK);
}

- (bool)allPipelineStatesExist	//	added November 2026 (version 3)
{
	id<MTLRenderPipelineState>	theStates[]	=
								{
									itsRenderPipelineStateSphericalFogBoxFull,
									itsRenderPipelineStateSphericalFogBoxFullCubeMap,
									itsRenderPipelineStateSphericalFogBoxFullBlended,
									itsRenderPipelineStateSphericalFogBoxFront,
									itsRenderPipelineStateSphericalFogBoxFrontCubeMap,
									itsRenderPipelineStateSphericalFogBoxBack,
									itsRenderPipelineStateSphericalFogBoxBackCubeMap,
									itsRenderPipelineStateEuclideanFogBoxFull,
									itsRenderPipelineStateEuclideanFogBoxFullCubeMap,
									itsRenderPipelineStateEuclideanFogBoxFullBlended,
									itsRenderPipelineStateHyperbolicFogBoxFull,
									itsRenderPipelineStateHyperbolicFogBoxFullCubeMap,
									itsRenderPipelineStateHyperbolicFogBoxFullBlended,
									itsRenderPipelineStateNoFogBoxFull,
									itsRenderPipelineStateNoFogBoxFullCubeMap,
									itsRenderPipelineStateNoFogBoxFullBlended,
									itsRenderPipelineStateNoFogBoxFront,
									itsRenderPipelineStateNoFogBoxFrontCubeMap,
									itsRenderPipelineStateNoFogBoxBack,
									itsRenderPipelineStateNoFogBoxBackCubeMap,
									itsPointPipelineStateSphericalFog,
									itsPointPipelineStateEuclideanFog,
									itsPointPipelineStateHyperbolicFog,
									itsPointPipelineStateNoFog
								};
	unsigned int				i;

	for (i = 0; i < sizeof(theStates)/sizeof(theStates[0]); i++)
		if (theStates[i] == nil)
			return false;

	return true;
}

- (void)shutDownPipelineStates
{
	itsRenderPipelineStateSphericalFogBoxFull			= nil;
	itsRenderPipelineStateSphericalFogBoxFullCubeMap	= nil;
	itsRenderPipelineStateSphericalFogBoxFullBlended	= nil;

	itsEllipticalPipelineStateSphericalFog	= nil;	//	added November 2026 (version 4)
	itsEllipticalPipelineStateEuclideanFog	= nil;
	itsEllipticalPipelineStateHyperbolicFog	= nil;
	itsEllipticalPipelineStateNoFog			= nil;
	itsIrregularPipelineStateSphericalFog	= nil;	//	version 6.1, step 8
	itsIrregularPipelineStateEuclideanFog	= nil;
	itsIrregularPipelineStateHyperbolicFog	= nil;
	itsIrregularPipelineStateNoFog			= nil;
	itsStarPipelineStateSphericalFog		= nil;
	itsStarPipelineStateEuclideanFog		= nil;
	itsStarPipelineStateHyperbolicFog		= nil;
	itsStarPipelineStateNoFog				= nil;
	itsDotPipelineStateSphericalFog			= nil;	//	version 6.3.9
	itsDotPipelineStateEuclideanFog			= nil;
	itsDotPipelineStateHyperbolicFog		= nil;
	itsDotPipelineStateNoFog				= nil;

	itsRenderPipelineStateSphericalFogBoxFront			= nil;
	itsRenderPipelineStateSphericalFogBoxFrontCubeMap	= nil;

	itsRenderPipelineStateSphericalFogBoxBack			= nil;
	itsRenderPipelineStateSphericalFogBoxBackCubeMap	= nil;

	itsRenderPipelineStateEuclideanFogBoxFull			= nil;
	itsRenderPipelineStateEuclideanFogBoxFullCubeMap	= nil;
	itsRenderPipelineStateEuclideanFogBoxFullBlended	= nil;

	itsRenderPipelineStateHyperbolicFogBoxFull			= nil;
	itsRenderPipelineStateHyperbolicFogBoxFullCubeMap	= nil;
	itsRenderPipelineStateHyperbolicFogBoxFullBlended	= nil;

	itsRenderPipelineStateNoFogBoxFull					= nil;
	itsRenderPipelineStateNoFogBoxFullCubeMap			= nil;
	itsRenderPipelineStateNoFogBoxFullBlended			= nil;

	itsRenderPipelineStateNoFogBoxFront					= nil;
	itsRenderPipelineStateNoFogBoxFrontCubeMap			= nil;

	itsRenderPipelineStateNoFogBoxBack					= nil;
	itsRenderPipelineStateNoFogBoxBackCubeMap			= nil;

	itsPointPipelineStateSphericalFog	= nil;
	itsPointPipelineStateEuclideanFog	= nil;
	itsPointPipelineStateHyperbolicFog	= nil;
	itsPointPipelineStateNoFog			= nil;
	itsLegendPipelineState				= nil;	//	version 6.0.1
}

- (void)setUpDepthStencilState
{
	MTLDepthStencilDescriptor	*theDepthStencilDescriptor;

	theDepthStencilDescriptor = [[MTLDepthStencilDescriptor alloc] init];
	[theDepthStencilDescriptor setDepthCompareFunction:MTLCompareFunctionLess];
	[theDepthStencilDescriptor setDepthWriteEnabled:YES];
	itsDepthStencilState = [itsDevice newDepthStencilStateWithDescriptor:theDepthStencilDescriptor];

	//	Added November 2026 (version 5):  the glows and the galaxy cluster's spirals
	//	are hidden by nearer opaque objects, but don't hide what's drawn after them.
	[theDepthStencilDescriptor setDepthWriteEnabled:NO];
	itsTransparentDepthStencilState = [itsDevice newDepthStencilStateWithDescriptor:theDepthStencilDescriptor];

	//	Added November 2026 (version 6.0.1):  the legend goes over everything.
	[theDepthStencilDescriptor setDepthCompareFunction:MTLCompareFunctionAlways];
	itsLegendDepthStencilState = [itsDevice newDepthStencilStateWithDescriptor:theDepthStencilDescriptor];

	//	Added December 2026 (version 6.3.1):  the reversed depth keeps the greater depth.
	[theDepthStencilDescriptor setDepthCompareFunction:MTLCompareFunctionGreater];
	[theDepthStencilDescriptor setDepthWriteEnabled:YES];
	itsReversedDepthStencilState = [itsDevice newDepthStencilStateWithDescriptor:theDepthStencilDescriptor];
	[theDepthStencilDescriptor setDepthWriteEnabled:NO];
	itsReversedTransparentDepthStencilState = [itsDevice newDepthStencilStateWithDescriptor:theDepthStencilDescriptor];
}

- (void)shutDownDepthStencilState
{
	itsDepthStencilState			= nil;
	itsTransparentDepthStencilState	= nil;
	itsLegendDepthStencilState		= nil;	//	version 6.0.1
	itsReversedDepthStencilState			= nil;	//	version 6.3.1
	itsReversedTransparentDepthStencilState	= nil;
}

//	Added December 2026 (version 6.3.1):  a hyperbolic space has the reversed depth (see "The reversed depth"
//	in CurvedSpacesGPUFunctions.metal), unless the program fell back on the version 2.1 GPU functions,
//	which know nothing of it.  There the depth buffer starts at 0 and the depth test keeps the greater
//	depth, the tile matrices give w - z in place of w (see ConvertTileViewMatrixToSIMD()), and
//	the uniforms' itsReversedDepth says so to the GPU functions.  The other spaces keep the usual depth.
- (bool)usesReversedDepthInSpace:(SpaceType)aSpaceType
{
	return (itsDepthCuesAvailable && aSpaceType == SpaceHyperbolic);
}

- (id<MTLDepthStencilState>)depthStencilStateForSpace:(SpaceType)aSpaceType
{
	return ([self usesReversedDepthInSpace:aSpaceType] ? itsReversedDepthStencilState : itsDepthStencilState);
}

- (id<MTLDepthStencilState>)transparentDepthStencilStateForSpace:(SpaceType)aSpaceType
{
	return ([self usesReversedDepthInSpace:aSpaceType] ? itsReversedTransparentDepthStencilState : itsTransparentDepthStencilState);
}

- (void)setUpFixedBuffersWithModelData:(ModelData *)md
{
	itsDirichletWallsMeshSet = MakeEmptyMeshSet();
	RefreshDirichletWalls(itsDirichletWallsMeshSet, itsDevice, md);
	
	//	Modified November 2026 (version 5):  the objects' meshes get made when first needed.
	[self forgetObjectMeshesAndTextures];
	itsVertexFigureMeshSet			= MakeVertexFigureMeshSet(itsDevice, md);
	itsUntransformedObserverMeshSet	= MakeObserverMeshSet(itsDevice);

	//	Added December 2026 (version 6.3.9):  the steady dots' light table (see CurvedSpacesDotLight.h)
	//	and the quad that a solid object's dot is drawn on:  its corners (±1, ±1) in tex.xy,
	//	which the vertex function puts around the image's center (see "The steady dots"
	//	in CurvedSpacesGPUFunctions.metal).
	{
		static const float		theDotLight[DOT_LIGHT_TABLE_LENGTH][4]	= DOT_LIGHT_TABLE;
		static const float		theCorners[4][2]						= {{-1.0f, -1.0f}, {1.0f, -1.0f}, {1.0f, 1.0f}, {-1.0f, 1.0f}};
		CurvedSpacesVertexData	theQuadVertices[4];
		UInt16					theQuadFacets[2][3]						= {{0, 1, 2}, {0, 2, 3}};
		unsigned int			i;

		itsDotLightBuffer = [itsDevice newBufferWithBytes:theDotLight length:sizeof(theDotLight) options:MTLResourceStorageModeShared];
		for (i = 0; i < 4; i++)
		{
			theQuadVertices[i].pos = (simd_float4){0.0f, 0.0f, 0.0f, 1.0f};
			theQuadVertices[i].tex = (simd_float3){theCorners[i][0], theCorners[i][1], 0.0f};
			theQuadVertices[i].col = (faux_simd_half4){(__fp16)1.0f, (__fp16)1.0f, (__fp16)1.0f, (__fp16)1.0f};
		}
		itsDotQuadMesh = MakeMeshFromVertexData(itsDevice, theQuadVertices, 4, theQuadFacets, 2);
	}
}

- (void)shutDownFixedBuffers
{
	itsDirichletWallsMeshSet		= nil;
	[self forgetObjectMeshesAndTextures];
	itsVertexFigureMeshSet			= nil;
	itsUntransformedObserverMeshSet	= nil;
	itsDotLightBuffer				= nil;	//	version 6.3.9
	itsDotQuadMesh					= nil;
}

- (void)setUpInflightBuffers
{
	unsigned int	i;
	
	for (i = 0; i < NUM_INFLIGHT_BUFFERS; i++)
	{
		itsUniformBuffer[i]					= [itsDevice newBufferWithLength:sizeof(CurvedSpacesUniformData) options:MTLResourceStorageModeShared];
		itsTilingBufferSet[i]				= MakeEmptyTilingBufferSet();
		itsObjectFrames[i]					= [[ObjectFrameData alloc] init];	//	added November 2026 (version 5)
		itsTransformedObserverMeshSet[i]	= MakeEmptyMeshSet();
		itsVertexTilingBufferSet[i]			= MakeEmptyTilingBufferSet();
		itsFaceTilingBufferSet[i]			= MakeEmptyTilingBufferSet();	//	version 6
	}
}

- (void)shutDownInflightBuffers
{
	unsigned int	i;
	
	for (i = 0; i < NUM_INFLIGHT_BUFFERS; i++)
	{
		itsUniformBuffer[i]					= nil;
		itsTilingBufferSet[i]				= nil;
		itsObjectFrames[i]					= nil;
		itsTransformedObserverMeshSet[i]	= nil;
		itsVertexTilingBufferSet[i]			= nil;
		itsFaceTilingBufferSet[i]			= nil;	//	version 6
	}
}

- (void)setUpTextures
{
	MTKTextureLoader							*theTextureLoader;
	NSDictionary<MTKTextureLoaderOption, id>	*theTextureLoaderOptions;
	NSError										*theError = nil;
	
	theTextureLoader		= [[MTKTextureLoader alloc] initWithDevice:itsDevice];
	theTextureLoaderOptions	=
	@{
		MTKTextureLoaderOptionTextureUsage			:	@(MTLTextureUsageShaderRead),
		MTKTextureLoaderOptionTextureStorageMode	:	@(MTLStorageModePrivate),
		MTKTextureLoaderOptionAllocateMipmaps		:	@(YES),
		MTKTextureLoaderOptionGenerateMipmaps		:	@(YES)	//	-newTextureWithName:… ignores this option
																//		(as confirmed in its documentation).
																//	Instead, the Asset Catalog provides the mipmaps.
	};

#if   (SHAPE_OF_SPACE_CH_16 == 3)
	itsWoodWallTexture			= [self makeRGBATextureOfColor:(ColorP3Linear){0.00, 1.00, 0.50, 1.00} size:1];
									//	The 3rd edition of The Shape of Space used a texture
									//	whose gamma-encode color values were sRGB(0.00, 1.00, 0.75).
									//	If we ever wanted to match that shade exactly, we could
									//	easily convert that color to Linear Display P3.
									//	For now, the more saturated color Linear P3(0.0, 1.0, 0.5)
									//	looks OK, and in any case, the final figure in the book
									//	would have been adapted to whatever color gamut
									//	the printer supports.
#elif (SHAPE_OF_SPACE_CH_16 == 6)
	itsWoodWallTexture			= [self makeRGBATextureOfColor:(ColorP3Linear){0.25, 0.25, 1.00, 1.00} size:1];
									//	The 3rd edition of The Shape of Space used a texture
									//	whose gamma-encode color values were sRGB(0.50, 0.50, 1.00).
									//	See comment immediately above for further discussion.
#else
	itsWoodWallTexture			= LoadTexture(theTextureLoader, @"wood", theTextureLoaderOptions, &theError);
#endif

	itsPaperWallTexture			= LoadTexture(theTextureLoader, @"paper", theTextureLoaderOptions, &theError);

	//	(Modified November 2026, version 5:  the objects' textures get loaded when first needed.)

	itsStoneVertexFigureTexture	= LoadTexture(theTextureLoader, @"stone", theTextureLoaderOptions, &theError);

	itsWhiteObserverTexture		= [self makeRGBATextureOfColor:(ColorP3Linear){1.0, 1.0, 1.0, 1.0} size:1];

	ResetSyntheticPacer(&itsSyntheticPacer);	//	version 6.3.13:  no picture of the synthetic deep field yet
}

- (void)shutDownTextures
{
	itsWoodWallTexture			= nil;
	itsPaperWallTexture			= nil;
	[self forgetObjectMeshesAndTextures];
	itsStoneVertexFigureTexture	= nil;
	itsWhiteObserverTexture		= nil;
	itsLegendTexture			= nil;	//	version 6.0.1
	itsLegendTextureText		= nil;
	[self forgetSyntheticPictures];		//	version 6.3.13
}

- (void)setUpSamplers
{
	MTLSamplerDescriptor	*theDescriptor;
	
	theDescriptor = [[MTLSamplerDescriptor alloc] init];

	[theDescriptor setNormalizedCoordinates:YES];

	[theDescriptor setSAddressMode:MTLSamplerAddressModeRepeat];
	[theDescriptor setTAddressMode:MTLSamplerAddressModeRepeat];

	[theDescriptor setMinFilter:MTLSamplerMinMagFilterLinear];
	[theDescriptor setMagFilter:MTLSamplerMinMagFilterLinear];
	[theDescriptor setMipFilter:MTLSamplerMipFilterLinear];
	
	[theDescriptor setMaxAnisotropy:16];
	
	itsAnisotropicTextureSampler = [itsDevice newSamplerStateWithDescriptor:theDescriptor];

	//	Added November 2026 (version 6.0.1):  the legend's texture, drawn pixel for pixel.
	theDescriptor = [[MTLSamplerDescriptor alloc] init];
	[theDescriptor setNormalizedCoordinates:YES];
	[theDescriptor setSAddressMode:MTLSamplerAddressModeClampToEdge];
	[theDescriptor setTAddressMode:MTLSamplerAddressModeClampToEdge];
	[theDescriptor setMinFilter:MTLSamplerMinMagFilterLinear];
	[theDescriptor setMagFilter:MTLSamplerMinMagFilterLinear];
	[theDescriptor setMipFilter:MTLSamplerMipFilterNotMipmapped];
	itsLegendSampler = [itsDevice newSamplerStateWithDescriptor:theDescriptor];
}

- (void)shutDownSamplers
{
	itsAnisotropicTextureSampler	= nil;
	itsLegendSampler				= nil;	//	version 6.0.1
}


#pragma mark -
#pragma mark render

- (NSDictionary<NSString *, id> *)prepareInflightDataBuffersAtIndex:(unsigned int)anInflightBufferIndex modelData:(ModelData *)md
{
	NSMutableDictionary<NSString *, id>	*theDictionary;
	ViewProjectionMatrixSet				theViewProjectionMatrixSet;
	double								theObjectReach;	//	added December 2026 (version 6.3.12)

	theDictionary = [[NSMutableDictionary<NSString *, id> alloc] initWithCapacity:2];

	//	Added December 2026 (version 6.3.13):  the synthetic deep field takes the whole frame,
	//	so the frame needs nothing else but the legend.
	if ([self drawsSyntheticFieldWithModelData:md])
	{
		[theDictionary setValue:	[self syntheticPictureForScreenWithModelData:md]
						 forKey:	@"synthetic picture"];
		return theDictionary;
	}
	if (itsSyntheticPacer.itsKeyFlag)
		[self forgetSyntheticPictures];

	theViewProjectionMatrixSet = [self makeViewProjectionMatrixSetForImageSize:itsOnscreenNativeSizePx modelData:md];
	
	[self writeUniformsIntoBuffer:	itsUniformBuffer[anInflightBufferIndex]
					forImageSize:	itsOnscreenNativeSizePx
					matrixSet:		theViewProjectionMatrixSet
					modelData:		md];
	[theDictionary setValue:	itsUniformBuffer[anInflightBufferIndex]
					 forKey:	@"uniform buffer"];

	//	Modified December 2026 (version 6.3.5):  the objects' meshes for this frame come first,
	//	so that the test of which tiles lie in the view knows how far the objects reach
	//	(see -objectReachForFrame:…).  Neither step depends on the tiles in view.
	[self updateMeshesAndTexturesAsNeededUsingModelData:md];

	//	Modified November 2026 (version 5):  every kind of object shown,
	//	as meshes, face copies, scattered placements and point sources.
	[self writeObjectFrame:itsObjectFrames[anInflightBufferIndex] modelData:md];
	[theDictionary setValue:	itsObjectFrames[anInflightBufferIndex]
					 forKey:	@"object frame"];

	theObjectReach = [self objectReachForFrame:itsObjectFrames[anInflightBufferIndex] modelData:md];
	[self writeSortedVisibleTilesIntoBufferSet:	itsTilingBufferSet[anInflightBufferIndex]
								forImageSize:	itsOnscreenNativeSizePx
								matrixSet:		theViewProjectionMatrixSet
								objectReach:	theObjectReach
								modelData:		md];
	//	Added December 2026 (version 6.3.12):  how far the rows of several per tile go within the frame budget.
	[self writeDenseCutIntoBufferSet:	itsTilingBufferSet[anInflightBufferIndex]
						 objectFrame:	itsObjectFrames[anInflightBufferIndex]
						forImageSize:	itsOnscreenNativeSizePx
						   matrixSet:	theViewProjectionMatrixSet
						 objectReach:	theObjectReach
						   modelData:	md];
	[theDictionary setValue:	itsTilingBufferSet[anInflightBufferIndex]
					 forKey:	@"tiling buffer set"];
	[self writeAnchoredObjectsIntoBufferSet:	itsVertexTilingBufferSet[anInflightBufferIndex]
									   slot:	ObjectSlotVertex
								 viewMatrix:	&theViewProjectionMatrixSet.itsViewMatrix
								objectFrame:	itsObjectFrames[anInflightBufferIndex]
									 tiling:	itsTilingBufferSet[anInflightBufferIndex]
								  modelData:	md];
	[theDictionary setValue:	itsVertexTilingBufferSet[anInflightBufferIndex]
					 forKey:	@"vertex tiling buffer set"];
	[self writeAnchoredObjectsIntoBufferSet:	itsFaceTilingBufferSet[anInflightBufferIndex]	//	version 6
									   slot:	ObjectSlotFace
								 viewMatrix:	&theViewProjectionMatrixSet.itsViewMatrix
								objectFrame:	itsObjectFrames[anInflightBufferIndex]
									 tiling:	itsTilingBufferSet[anInflightBufferIndex]
								  modelData:	md];
	[theDictionary setValue:	itsFaceTilingBufferSet[anInflightBufferIndex]
					 forKey:	@"face tiling buffer set"];
	
	//	Added December 2026 (version 6.2):  the objects that the de Sitter view keeps (the frame carries them).
	[self writeDeSitterObjectsIntoFrame:	itsObjectFrames[anInflightBufferIndex]
							 viewMatrix:	&theViewProjectionMatrixSet.itsViewMatrix
						   forImageSize:	itsOnscreenNativeSizePx
							  modelData:	md];

	[self writeTransformedObserverIntoMeshSet:itsTransformedObserverMeshSet[anInflightBufferIndex] modelData:md];
	[theDictionary setValue:	itsTransformedObserverMeshSet[anInflightBufferIndex]
					 forKey:	@"transformed observer mesh set"];

	return theDictionary;
}

- (NSDictionary<NSString *, id> *)prepareInflightDataBuffersForOffscreenRenderingAtSize:(CGSize)anImageSize modelData:(ModelData *)md
{
	NSMutableDictionary<NSString *, id>	*theDictionary;
	ViewProjectionMatrixSet				theViewProjectionMatrixSet;
	id<MTLBuffer>						theOneShotUniformBuffer;
	TilingBufferSet						*theOneShotTilingBufferSet;
	MeshSet								*theOneShotObserverMeshSet;
	ObjectFrameData						*theOneShotObjectFrame;		//	added November 2026 (version 5)
	double								theObjectReach;				//	added December 2026 (version 6.3.12)
	
	theDictionary = [[NSMutableDictionary<NSString *, id> alloc] initWithCapacity:2];

	//	Added December 2026 (version 6.3.13):  the synthetic deep field, always the whole picture,
	//	except in a video's frame while the view moves:  that one shows the screen's latest picture,
	//	since a whole one for each frame would slow the flight that the video shows.
	if ([self drawsSyntheticFieldWithModelData:md])
	{
		if (itsMovieFrame && itsSyntheticPacer.itsLevel > 0 && itsSyntheticTextures[itsSyntheticTextureIndex] != nil)
			[theDictionary setValue:	itsSyntheticTextures[itsSyntheticTextureIndex]
							 forKey:	@"synthetic picture"];
		else
		{
			[theDictionary setValue:	[self syntheticPictureOfWidth:	(unsigned int) anImageSize.width
																height:	(unsigned int) anImageSize.height
																 level:	0
															   reusing:	nil
															 modelData:	md]
							 forKey:	@"synthetic picture"];
			itsSyntheticPixels = nil;	//	an image may be much larger than the screen
		}
		return theDictionary;
	}

	theViewProjectionMatrixSet = [self makeViewProjectionMatrixSetForImageSize:anImageSize modelData:md];
	
	theOneShotUniformBuffer	= [itsDevice newBufferWithLength:sizeof(CurvedSpacesUniformData) options:MTLResourceStorageModeShared];
	[self writeUniformsIntoBuffer:	theOneShotUniformBuffer
					forImageSize:	anImageSize
					matrixSet:		theViewProjectionMatrixSet
					modelData:		md];
	[theDictionary setValue:	theOneShotUniformBuffer
					 forKey:	@"uniform buffer"];

	//	Modified December 2026 (version 6.3.5):  the objects' meshes first, as for the screen.
	[self updateMeshesAndTexturesAsNeededUsingModelData:md];

	//	Modified November 2026 (version 5):  every kind of object shown.
	theOneShotObjectFrame = [[ObjectFrameData alloc] init];
	[self writeObjectFrame:theOneShotObjectFrame modelData:md];
	[theDictionary setValue:	theOneShotObjectFrame
					 forKey:	@"object frame"];

	theOneShotTilingBufferSet = MakeEmptyTilingBufferSet();
	theObjectReach = [self objectReachForFrame:theOneShotObjectFrame modelData:md];
	[self writeSortedVisibleTilesIntoBufferSet:	theOneShotTilingBufferSet
								forImageSize:	anImageSize
								matrixSet:		theViewProjectionMatrixSet
								objectReach:	theObjectReach
								modelData:		md];
	[self writeDenseCutIntoBufferSet:	theOneShotTilingBufferSet	//	version 6.3.12
						 objectFrame:	theOneShotObjectFrame
						forImageSize:	anImageSize
						   matrixSet:	theViewProjectionMatrixSet
						 objectReach:	theObjectReach
						   modelData:	md];
	[theDictionary setValue:	theOneShotTilingBufferSet
					 forKey:	@"tiling buffer set"];

	{
		TilingBufferSet	*theOneShotVertexTilingBufferSet,
						*theOneShotFaceTilingBufferSet;	//	version 6

		theOneShotVertexTilingBufferSet = MakeEmptyTilingBufferSet();
		[self writeAnchoredObjectsIntoBufferSet:	theOneShotVertexTilingBufferSet
										   slot:	ObjectSlotVertex
									 viewMatrix:	&theViewProjectionMatrixSet.itsViewMatrix
									objectFrame:	theOneShotObjectFrame
										 tiling:	theOneShotTilingBufferSet
									  modelData:	md];
		[theDictionary setValue:	theOneShotVertexTilingBufferSet
						 forKey:	@"vertex tiling buffer set"];

		theOneShotFaceTilingBufferSet = MakeEmptyTilingBufferSet();	//	version 6
		[self writeAnchoredObjectsIntoBufferSet:	theOneShotFaceTilingBufferSet
										   slot:	ObjectSlotFace
									 viewMatrix:	&theViewProjectionMatrixSet.itsViewMatrix
									objectFrame:	theOneShotObjectFrame
										 tiling:	theOneShotTilingBufferSet
									  modelData:	md];
		[theDictionary setValue:	theOneShotFaceTilingBufferSet
						 forKey:	@"face tiling buffer set"];
	}
	
	//	Added December 2026 (version 6.2):  the objects that the de Sitter view keeps (the frame carries them).
	[self writeDeSitterObjectsIntoFrame:	theOneShotObjectFrame
							 viewMatrix:	&theViewProjectionMatrixSet.itsViewMatrix
						   forImageSize:	anImageSize
							  modelData:	md];

	theOneShotObserverMeshSet = MakeEmptyMeshSet();
	[self writeTransformedObserverIntoMeshSet:theOneShotObserverMeshSet modelData:md];
	[theDictionary setValue:	theOneShotObserverMeshSet
					 forKey:	@"transformed observer mesh set"];

	return theDictionary;
}

- (ViewProjectionMatrixSet)makeViewProjectionMatrixSetForImageSize:(CGSize)anImageSize modelData:(ModelData *)md
{
	ViewProjectionMatrixSet	theViewProjectionMatrixSet;
	double					theZoomFactor;

	//	Added November 2026 (version 3):  field of view.
	theZoomFactor = FieldOfViewZoomFactor(md->itsFieldOfView);

	//	view matrix
	MatrixGeometricInverse(&md->itsUserBodyPlacement, &theViewProjectionMatrixSet.itsViewMatrix);

	//	projection matrices

	//	The BoxFull projection matrix is always needed.
	//	In the (somewhat unusual) case of SpaceSpherical with itsDrawBackHemisphere,
	//	the BoxFull matrix is used only for culling.
	//	(Added December 2026, version 6.2:  the de Sitter view draws a spherical space out to the horizon
	//	at distance π/2 and no farther, in a single pass.  The flat-space projection does just that:
	//	its far clipping plane is w = 0, the horizon of the observer at (0,0,0,1).)
	MakeProjectionMatrix(anImageSize.width, anImageSize.height, theZoomFactor,
		((md->itsSpaceType == SpaceSpherical && DeSitterViewActive(md)) ? SpaceFlat : md->itsSpaceType),
		BoxFull, theViewProjectionMatrixSet.itsProjectionMatrixForBoxFull);

	//	The BoxFront and BoxBack projection matrices
	//	are needed only for SpaceSpherical with itsDrawBackHemisphere.
	if (md->itsSpaceType == SpaceSpherical
	 && DrawsBackHemisphere(md))	//	version 6.2:  not in the de Sitter view
	{
		MakeProjectionMatrix(anImageSize.width, anImageSize.height, theZoomFactor, md->itsSpaceType, BoxFront, theViewProjectionMatrixSet.itsProjectionMatrixForBoxFront);
		MakeProjectionMatrix(anImageSize.width, anImageSize.height, theZoomFactor, md->itsSpaceType, BoxBack,  theViewProjectionMatrixSet.itsProjectionMatrixForBoxBack );
	}
	else
	{
		Matrix44Identity(theViewProjectionMatrixSet.itsProjectionMatrixForBoxFront);
		Matrix44Identity(theViewProjectionMatrixSet.itsProjectionMatrixForBoxBack );
	}
	
	return theViewProjectionMatrixSet;
}

- (void)writeUniformsIntoBuffer:	(id<MTLBuffer>)aUniformsBuffer
					forImageSize:	(CGSize)anImageSize
					matrixSet:		(ViewProjectionMatrixSet)aMatrixSet
					modelData:		(ModelData *)md
{
	CurvedSpacesUniformData	*theUniformData;


	GEOMETRY_GAMES_ASSERT(
		[aUniformsBuffer length] == sizeof(CurvedSpacesUniformData),
		"internal error:  aUniformsBuffer has wrong size");
	
	theUniformData = (CurvedSpacesUniformData *) [aUniformsBuffer contents];

	theUniformData->itsProjectionMatrixForBoxFull	= ConvertMatrix44ToSIMD(aMatrixSet.itsProjectionMatrixForBoxFull );
	theUniformData->itsProjectionMatrixForBoxFront	= ConvertMatrix44ToSIMD(aMatrixSet.itsProjectionMatrixForBoxFront);
	theUniformData->itsProjectionMatrixForBoxBack	= ConvertMatrix44ToSIMD(aMatrixSet.itsProjectionMatrixForBoxBack );

	//	Added November 2026:  diameter of point sources, in pixels.
	theUniformData->itsPointSizePx = (float) fmax(1.0, 4.0 * md->itsCenterpieceScale);

	//	Added November 2026 (version 3):  depth cues and background,
	//	see DepthCueFactor() in CurvedSpacesGPUFunctions.metal.
	theUniformData->itsFogInverseLength	= (md->itsFogFlag ? (float)(1.0 / md->itsFogLength) : 0.0f);
	theUniformData->itsBrightness		= (float) md->itsBrightness;
	theUniformData->itsDimmingFlag		= (md->itsDimmingFlag ? 1.0f : 0.0f);
	theUniformData->itsDimmingReference	= (float) md->itsDimmingReference;	//	version 6:  a setting
	theUniformData->itsRedshiftLogScale	= (float) (1.0 / log1p(md->itsRedshiftRange > 0.0 ? md->itsRedshiftRange : DEFAULT_REDSHIFT_RANGE));
	theUniformData->itsLightBackground	= ((md->itsLightBackgroundFlag && itsDepthCuesAvailable) ? 1.0f : 0.0f);
	theUniformData->itsRedshiftColoring	= (float) md->itsRedshiftColoring;
	theUniformData->itsCurvature		= (md->itsSpaceType == SpaceSpherical  ?  1.0f :	//	added November 2026 (version 4)
										  (md->itsSpaceType == SpaceHyperbolic ? -1.0f : 0.0f));
	switch (EffectiveDistanceLaw(md))	//	added December 2026 (version 6.1.1)
	{
		case DistanceLawDeSitter:			theUniformData->itsDistanceLaw = 0.0f;	break;
		case DistanceLawHubble:				theUniformData->itsDistanceLaw = 1.0f;	break;
		case DistanceLawElliptical:			theUniformData->itsDistanceLaw = 3.0f;	break;	//	version 6.2
		case DistanceLawDeSitterMetric:		theUniformData->itsDistanceLaw = 4.0f;	break;	//	version 6.2:  the metric's D_L
		case DistanceLawEllipticalMetric:	theUniformData->itsDistanceLaw = 5.0f;	break;	//	version 6.2:  the metric's D_L
		default:							theUniformData->itsDistanceLaw = 2.0f;	break;
	}

	//	Added December 2026 (version 6.2):  "Black beyond the range", which goes with the redshift colors.
	theUniformData->itsRedshiftBlack	= ((md->itsBlackBeyondRange && md->itsRedshiftColoring != RedshiftColoringNone) ? 1.0f : 0.0f);

	//	Added December 2026 (version 6.3.1):  the reversed depth of a hyperbolic space (see -usesReversedDepthInSpace:).
	theUniformData->itsReversedDepth	= ([self usesReversedDepthInSpace:md->itsSpaceType] ? (float) ReversedDepthFactor() : 0.0f);

	//	Added December 2026 (version 6.3.9):  the steady dots (see "The steady dots" in the .metal file):
	//	the image's size in pixels, which is 0 when no object may have a dot, and the faintest dot
	//	that the color buffer keeps well.
	theUniformData->itsImageWidthPx		= ([self dotsAvailable] ? (float) anImageSize.width  : 0.0f);
	theUniformData->itsImageHeightPx	= ([self dotsAvailable] ? (float) anImageSize.height : 0.0f);
	theUniformData->itsDotLeastPeak		= [self dotLeastPeakWithModelData:md];

	//	Added December 2026 (version 6.3.10):  the objects you are inside fade, and the objects may be
	//	wireframes (see "Objects you are inside" and "Wireframes" in the .metal file).  The version 2.1
	//	fallback GPU functions know neither.
	theUniformData->itsInsideFade		= ((md->itsInsideFadeFlag && itsDepthCuesAvailable) ? 1.0f : 0.0f);
	theUniformData->itsWireframe		= ((md->itsWireframeFlag  && itsDepthCuesAvailable) ? 1.0f : 0.0f);

	//	Weeks' fog, below, is used only by the version 2.1 fallback GPU functions.
	//	(Modified November 2026, version 3:  it scales to the effective drawing depth.)

	switch (md->itsSpaceType)
	{
		case SpaceSpherical:

			theUniformData->itsSphFogSaturationNear	= 0.000;	//	at distance  0
			theUniformData->itsSphFogSaturationMid	= 0.750;	//	at distance  π
			theUniformData->itsSphFogSaturationFar	= 0.875;	//	at distance 2π

			break;
		
		case SpaceFlat:

			//	Fog is proportional to d².
			//	Rather than passing that saturation distance directly,
			//	and thus forcing the vertex shader to compute an inverse square,
			//	pass the saturation distance in a pre-digested form.
			//	Better to compute the inverse square once and for all here,
			//	rather than over and over in the shader, once for each vertex.
			//
			theUniformData->itsEucFogInverseSquareSaturationDistance = 1.0 / (EffectiveHorizonRadius(md) * EffectiveHorizonRadius(md));

			break;
		
		case SpaceHyperbolic:

			//	Fog is proportional to log(w) = log(cosh(d)).
			//	Rather than passing that saturation distance directly,
			//	and thus forcing the vertex shader to compute an inverse log cosh,
			//	pass the saturation distance in a pre-digested form.
			//	Better to compute the inverse log cosh once and for all here,
			//	rather than over and over in the shader, once for each vertex.
			//
			theUniformData->itsHypFogInverseLogCoshSaturationDistance =
				//	Typically we're tiling deep enough
				//	that we don't need fog to suppress flickering
				//	(the beams are so thin and the Earth so small that
				//	they "self-suppress" at large distances).
				//	We do still need some fog for a depth cue, though,
				//	so try half-strength fog.
//				1.0 / log(cosh(md->itsHorizonRadius));
				0.5 / log(cosh(EffectiveHorizonRadius(md)));

			break;
		
		case SpaceNone:
			break;
	}
}

- (void)writeSortedVisibleTilesIntoBufferSet:	(TilingBufferSet *)aTilingBufferSet
								forImageSize:	(CGSize)anImageSize
								matrixSet:		(ViewProjectionMatrixSet)aMatrixSet
								objectReach:	(double)anObjectReach	//	version 6.3.5 (see -objectReachForFrame:…)
								modelData:		(ModelData *)md
{
	unsigned int	theRequiredPlainBufferLengthInBytes,
					theRequiredReflectedBufferLengthInBytes,
					theRequiredFullBufferLengthInBytes,
					theRequiredInvertedBufferLengthInBytes;
	simd_float4x4	*thePlainBufferData,
					*theReflectedBufferData,
					*theFullBufferData,
					*theInvertedBufferData;
#ifdef START_OUTSIDE
	Matrix			theTranslation;
#endif
	Honeycell		**theHoneyCellPtr;
	simd_float4x4	*thePlainMatrix,
					*theReflectedMatrix,
					*theFullMatrix;
	unsigned int	i,
					theNumSerialCells;	//	added November 2026 (version 3)
	Matrix			theTileViewMatrix;
	simd_float4x4	theTileViewMatrixAsSIMD;
	Matrix			theAntipodalMap;
	Honeycell		*theHoneyCell;
	simd_float4x4	*theInvertedMatrix;
	Matrix			theInvertedTileMatrix,
					theInvertedTileViewMatrix;
	bool			theReversedDepthFlag;	//	added December 2026 (version 6.3.1)


	//	Added December 2026 (version 6.3.1):  with the reversed depth of a hyperbolic space
	//	the matrices give w - z in place of w (see -usesReversedDepthInSpace:).
	//	The inverted matrices, for the back hemisphere of a spherical space, stay as they are.
	theReversedDepthFlag = [self usesReversedDepthInSpace:md->itsSpaceType];

	//	If no honeycomb is present, release all buffers and return.
	if (md->itsHoneycomb == NULL)
	{
		aTilingBufferSet->itsNumPlainTiles		= 0;
		aTilingBufferSet->itsNumReflectedTiles	= 0;
		aTilingBufferSet->itsTotalNumTiles		= 0;
		aTilingBufferSet->itsNumInvertedTiles	= 0;

		aTilingBufferSet->itsPlainFrontToBackTilingBuffer		= nil;
		aTilingBufferSet->itsReflectedFrontToBackTilingBuffer	= nil;
		aTilingBufferSet->itsFullBackToFrontTilingBuffer		= nil;
		aTilingBufferSet->itsInvertedTilingBuffer				= nil;

		//	Added November 2026 (version 5).
		aTilingBufferSet->itsPlainSeedBuffer		= nil;
		aTilingBufferSet->itsReflectedSeedBuffer	= nil;
		aTilingBufferSet->itsFullSeedBuffer			= nil;
		aTilingBufferSet->itsTileSeedsFlag			= false;	//	version 6.3.9
		aTilingBufferSet->itsNumBands				= 0;

		//	Added December 2026 (version 6.1).
		aTilingBufferSet->itsPlainFillBuffer		= nil;
		aTilingBufferSet->itsReflectedFillBuffer	= nil;
		aTilingBufferSet->itsFullFillBuffer			= nil;
		aTilingBufferSet->itsInvertedFillBuffer		= nil;

		return;
	}


	//	Determine which cells are visible relative
	//	to the current view and projection matrices,
	//	and sort them in order of increasing distance from the observer
	//	(so transparency effects come out right, and also
	//	so level-of-detail gets applied correctly).
	//	CullAndSortVisibleCells() also counts
	//	how many cells will be "plain" (not mirror-reversed) and
	//	how many cells will be "reflected" (mirror-reversed)
	//	after factoring in the parity of the current view matrix.
	//
#ifdef START_OUTSIDE
	if (md->itsViewpoint != ViewpointIntrinsic)
		SelectFirstCellOnly(md->itsHoneycomb);
	else
#endif
	//	(Modified November 2026, version 3:  field of view, automatic depth,
	//	and no sorting for the telescope build, whose tiles are already
	//	sorted by distance from the observer, who may turn but not move.)
	//	(Modified November 2026, version 5:  the automatic deep build's horn, also built
	//	for an observer who stays put, skips the full sort too;  its coverage depends
	//	on the view's shape, kept in md for EffectiveHorizonRadius().)
	//	(Modified December 2026, version 6.3.5:  a tile is kept when its objects may reach
	//	into the view, though its own sphere lies outside it;  see -objectReachForFrame:… .
	//	And tiles equally far from the observer keep their order from frame to frame;
	//	see CullAndSortVisibleCells().)
	md->itsViewWidthPx	= anImageSize.width;
	md->itsViewHeightPx	= anImageSize.height;
	CullAndSortVisibleCells(md->itsHoneycomb,
							&aMatrixSet.itsViewMatrix,
							anImageSize.width,
							anImageSize.height,
							FieldOfViewZoomFactor(md->itsFieldOfView),
							EffectiveHorizonRadius(md),
							DirichletDomainOutradius(md->itsDirichletDomain),
							anObjectReach,
							md->itsSpaceType,
							! (md->itsTelescopeFlag || md->itsHornInstalled),
							true);

	//	There should always be a cell containing the origin,
	//	and it should be visible.  Nevertheless the code below
	//	allows for the case that no cells are visible, in which case
	//	it either lets [itsDevice -newBufferWithLength:0 options:…] return nil,
	//	or it writes 0 matrices into a pre-existing buffer.
	aTilingBufferSet->itsNumPlainTiles		= md->itsHoneycomb->itsNumVisiblePlainCells;
	aTilingBufferSet->itsNumReflectedTiles	= md->itsHoneycomb->itsNumVisibleReflectedCells;
	aTilingBufferSet->itsTotalNumTiles		= md->itsHoneycomb->itsNumVisibleCells;
	aTilingBufferSet->itsNumInvertedTiles	= (DrawsBackHemisphere(md) ? md->itsHoneycomb->itsNumCells : 0);	//	version 6.2:  not in the de Sitter view

	//	Make sure each buffer is big enough to hold the required number of matrices.
	//	If it isn't, replace it with a buffer that's 125% the new required size.
	//	The reason for the factor of 125% is to avoid replacing a buffer over and over,
	//	adding only one or two more matrices each time.
	//
	//		Note #1:
	//			[itsDevice newBufferWithLength:0 options:…] refuses to create
	//			a buffer of zero length, and instead flags an error.
	//
	//		Note #2:
	//			[nil length] returns 0 (and is officially documented to do so),
	//			so the following code works as intended.
	//

	theRequiredPlainBufferLengthInBytes		= aTilingBufferSet->itsNumPlainTiles     * sizeof(simd_float4x4);
	theRequiredReflectedBufferLengthInBytes	= aTilingBufferSet->itsNumReflectedTiles * sizeof(simd_float4x4);
	theRequiredFullBufferLengthInBytes		= aTilingBufferSet->itsTotalNumTiles     * sizeof(simd_float4x4);
	theRequiredInvertedBufferLengthInBytes	= aTilingBufferSet->itsNumInvertedTiles  * sizeof(simd_float4x4);

	if ([aTilingBufferSet->itsPlainFrontToBackTilingBuffer length] < theRequiredPlainBufferLengthInBytes)
	{
		aTilingBufferSet->itsPlainFrontToBackTilingBuffer = [itsDevice
			newBufferWithLength:	(unsigned int)(1.25 * theRequiredPlainBufferLengthInBytes)
			options:				MTLResourceStorageModeShared];
	}

	if ([aTilingBufferSet->itsReflectedFrontToBackTilingBuffer length] < theRequiredReflectedBufferLengthInBytes)
	{
		aTilingBufferSet->itsReflectedFrontToBackTilingBuffer = [itsDevice
			newBufferWithLength:	(unsigned int)(1.25 * theRequiredReflectedBufferLengthInBytes)
			options:				MTLResourceStorageModeShared];
	}

	if ([aTilingBufferSet->itsFullBackToFrontTilingBuffer length] < theRequiredFullBufferLengthInBytes)
	{
		aTilingBufferSet->itsFullBackToFrontTilingBuffer = [itsDevice
			newBufferWithLength:	(unsigned int)(1.25 * theRequiredFullBufferLengthInBytes)
			options:				MTLResourceStorageModeShared];
	}

	if ([aTilingBufferSet->itsInvertedTilingBuffer length] < theRequiredInvertedBufferLengthInBytes)
	{
		aTilingBufferSet->itsInvertedTilingBuffer = [itsDevice
			newBufferWithLength:	(unsigned int)(1.25 * theRequiredInvertedBufferLengthInBytes)
			options:				MTLResourceStorageModeShared];
	}

	thePlainBufferData		= (simd_float4x4 *) [aTilingBufferSet->itsPlainFrontToBackTilingBuffer     contents];
	theReflectedBufferData	= (simd_float4x4 *) [aTilingBufferSet->itsReflectedFrontToBackTilingBuffer contents];
	theFullBufferData		= (simd_float4x4 *) [aTilingBufferSet->itsFullBackToFrontTilingBuffer      contents];
	theInvertedBufferData	= (simd_float4x4 *) [aTilingBufferSet->itsInvertedTilingBuffer             contents];

#ifdef START_OUTSIDE
	if (md->itsViewpoint != ViewpointIntrinsic)
	{
		MatrixTranslation(	&theTranslation,
							md->itsSpaceType,
							0.0,
							0.0,
							md->itsViewpointTransition * EXTRINSIC_VIEWING_DISTANCE);
	}
#endif

	//	Copy the visible tiles' tiling matrices into the various buffers.
	theHoneyCellPtr		= md->itsHoneycomb->itsVisibleCells;						//	source
	thePlainMatrix		= thePlainBufferData;										//	destination
	theReflectedMatrix	= theReflectedBufferData;									//	destination
	theFullMatrix		= theFullBufferData + md->itsHoneycomb->itsNumVisibleCells;	//	destination, but writing in reverse order

	//	Added November 2026 (version 3):  write a large tiling's matrices in parallel.
	//	The serial loop below then has nothing left to do.
	theNumSerialCells = md->itsHoneycomb->itsNumVisibleCells;
	if (theNumSerialCells >= PARALLEL_TILE_WRITE_THRESHOLD
#ifdef START_OUTSIDE
	 && md->itsViewpoint == ViewpointIntrinsic
#endif
	 && WriteVisibleTileMatricesInParallel(md->itsHoneycomb, &aMatrixSet.itsViewMatrix,
			thePlainBufferData, theReflectedBufferData, theFullBufferData, theReversedDepthFlag))
	{
		thePlainMatrix		+= aTilingBufferSet->itsNumPlainTiles;
		theReflectedMatrix	+= aTilingBufferSet->itsNumReflectedTiles;
		theFullMatrix		-= md->itsHoneycomb->itsNumVisibleCells;
		theHoneyCellPtr		+= md->itsHoneycomb->itsNumVisibleCells;
		theNumSerialCells	= 0;
	}

	for (i = 0; i < theNumSerialCells; i++)
	{
		//	Compose each tiling matrix with the view matrix now,
		//	so the vertex shader doesn't have to multiply
		//	by the view matrix over and over, for each vertex.
		MatrixProduct(	&(*theHoneyCellPtr)->itsMatrix,
						&aMatrixSet.itsViewMatrix,
						&theTileViewMatrix);
#ifdef START_OUTSIDE
		if (md->itsViewpoint != ViewpointIntrinsic)
			MatrixProduct(&theTileViewMatrix, &theTranslation, &theTileViewMatrix);
#endif
		theTileViewMatrixAsSIMD = ConvertTileViewMatrixToSIMD(theTileViewMatrix.m, theReversedDepthFlag);	//	version 6.3.1

		//	Write the tile-view matrix to either the plain buffer or the reflected buffer, as appropriate.
		if (theTileViewMatrix.itsParity == ImagePositive)
		{
			GEOMETRY_GAMES_ASSERT(thePlainMatrix != NULL,     "'impossible' NULL pointer (thePlainMatrix)");		//	suppress static analyzer warning
			*thePlainMatrix++		= theTileViewMatrixAsSIMD;
		}
		else
		{
			GEOMETRY_GAMES_ASSERT(theReflectedMatrix != NULL, "'impossible' NULL pointer (theReflectedMatrix)");	//	suppress static analyzer warning
			*theReflectedMatrix++	= theTileViewMatrixAsSIMD;
		}

		//	Write the same matrix to the full back-to-front buffer as well.
		GEOMETRY_GAMES_ASSERT(theFullMatrix != NULL, "'impossible' NULL pointer (theFullMatrix)");	//	suppress static analyzer warning
		*--theFullMatrix = theTileViewMatrixAsSIMD;
		
		//	Advance to the next HoneyCell pointer.
		theHoneyCellPtr++;
	}
	GEOMETRY_GAMES_ASSERT(
			thePlainMatrix		== thePlainBufferData     + aTilingBufferSet->itsNumPlainTiles
		 && theReflectedMatrix	== theReflectedBufferData + aTilingBufferSet->itsNumReflectedTiles
		 && theFullMatrix		== theFullBufferData      + 0,
		"Wrote unexpected number of visible-tile matrices in -writeSortedVisibleTilesIntoBufferSet:...");
	
	//	If the space is an odd-order lens space or the 3-sphere itself,
	//	then compose the matrices for back-hemisphere rendering with the antipodal and view matrices,
	//	and write them into the inverted-matrix buffer.
	//
	//		Warning:  This code does not culling or sorting.
	//		For these small symmetry groups, the simplicity of the code
	//		is more important than the run-time performance.
	//		The main drawback is that partially transparent content
	//		may get rendered incorrectly.
	//
	if (DrawsBackHemisphere(md))	//	version 6.2
	{
		MatrixAntipodalMap(&theAntipodalMap);
		
		theHoneyCell 		= md->itsHoneycomb->itsCells;	//	source;  all the cells, not just itsVisibleCells
		theInvertedMatrix	= theInvertedBufferData;		//	destination
		for (i = 0; i < md->itsHoneycomb->itsNumCells; i++)
		{
			MatrixProduct(	&theHoneyCell->itsMatrix,
							&theAntipodalMap,
							&theInvertedTileMatrix);

			MatrixProduct(	&theInvertedTileMatrix,
							&aMatrixSet.itsViewMatrix,
							&theInvertedTileViewMatrix);

			*theInvertedMatrix++ = ConvertMatrix44ToSIMD(theInvertedTileViewMatrix.m);
			
			theHoneyCell++;
		}
		GEOMETRY_GAMES_ASSERT(
			theInvertedMatrix == theInvertedBufferData + aTilingBufferSet->itsNumInvertedTiles,
			"Wrote unexpected number of inverted back-hemisphere matrices in -writeSortedVisibleTilesIntoBufferSet:...");
	}

	//	Added November 2026 (version 5):  the tiles' choices of scattered objects,
	//	and the bands of distance for the partly transparent objects.
	[self writeSeedsIntoBufferSet:aTilingBufferSet viewMatrix:&aMatrixSet.itsViewMatrix modelData:md];
	[self writeFillsIntoBufferSet:aTilingBufferSet viewMatrix:&aMatrixSet.itsViewMatrix modelData:md];	//	version 6.1
	[self writeBandsIntoBufferSet:aTilingBufferSet forImageSize:anImageSize modelData:md];
}

//	Added December 2026 (version 6.1).
- (void)writeFillsIntoBufferSet:	(TilingBufferSet *)aTilingBufferSet
					 viewMatrix:	(const Matrix *)aViewMatrix
					  modelData:	(ModelData *)md
{
	//	When some tile differs from the others in what it shows, each visible tile's fill word
	//	(see RefreshTileFill(), which brings the words up to date first), in the same three
	//	orders as the tiles' matrices, and every tile's, in the honeycomb's order, for the
	//	back hemisphere of the spaces that need it drawn.
	unsigned int	theNumCells,
					theNumAllCells,
					thePlainCount,
					theReflectedCount,
					i;
	NSUInteger		theLength,
					theAllLength;
	uint64_t		*thePlainFills,					//	version 6.1:  64 bits (see TILE_FILL_EMPTY)
					*theReflectedFills,
					*theFullFills,
					*theInvertedFills	= NULL;
	Honeycell		*theCell;

#if (TILE_FILL_EMPTY != GPU_TILE_FILL_EMPTY || TILE_FILL_COUNT_BITS != GPU_TILE_FILL_COUNT_BITS || TILE_FILL_COUNT_MASK != GPU_TILE_FILL_COUNT_MASK \
  || TILE_FILL_ROW_EMPTY_BIT != GPU_TILE_FILL_ROW_EMPTY_BIT)
#error The GPU functions must read the fill words as RefreshTileFill() writes them.
#endif
	_Static_assert(ObjectSlotSeveral == GPU_FIRST_SEVERAL_ROW, "GPU_FIRST_SEVERAL_ROW must be ObjectSlotSeveral");

	theNumCells		= md->itsHoneycomb->itsNumVisibleCells;
	theNumAllCells	= md->itsHoneycomb->itsNumCells;
	if ( ! TileFillActive(md) || theNumCells == 0 )
	{
		aTilingBufferSet->itsPlainFillBuffer		= nil;
		aTilingBufferSet->itsReflectedFillBuffer	= nil;
		aTilingBufferSet->itsFullFillBuffer			= nil;
		aTilingBufferSet->itsInvertedFillBuffer		= nil;
		return;
	}

	RefreshTileFill(md);

	theLength = theNumCells * sizeof(uint64_t);
	if ([aTilingBufferSet->itsFullFillBuffer length] < theLength)
	{
		aTilingBufferSet->itsPlainFillBuffer		= [itsDevice newBufferWithLength:(NSUInteger)(1.25 * theLength) options:MTLResourceStorageModeShared];
		aTilingBufferSet->itsReflectedFillBuffer	= [itsDevice newBufferWithLength:(NSUInteger)(1.25 * theLength) options:MTLResourceStorageModeShared];
		aTilingBufferSet->itsFullFillBuffer			= [itsDevice newBufferWithLength:(NSUInteger)(1.25 * theLength) options:MTLResourceStorageModeShared];
	}
	if (DrawsBackHemisphere(md))	//	version 6.2
	{
		theAllLength = theNumAllCells * sizeof(uint64_t);
		if ([aTilingBufferSet->itsInvertedFillBuffer length] < theAllLength)
			aTilingBufferSet->itsInvertedFillBuffer = [itsDevice newBufferWithLength:(NSUInteger)(1.25 * theAllLength) options:MTLResourceStorageModeShared];
		theInvertedFills = (uint64_t *) [aTilingBufferSet->itsInvertedFillBuffer contents];
	}
	else
		aTilingBufferSet->itsInvertedFillBuffer = nil;
	thePlainFills		= (uint64_t *) [aTilingBufferSet->itsPlainFillBuffer		contents];
	theReflectedFills	= (uint64_t *) [aTilingBufferSet->itsReflectedFillBuffer	contents];
	theFullFills		= (uint64_t *) [aTilingBufferSet->itsFullFillBuffer		contents];
	if (thePlainFills == NULL || theReflectedFills == NULL || theFullFills == NULL
	 || (DrawsBackHemisphere(md) && theInvertedFills == NULL))
	{
		aTilingBufferSet->itsPlainFillBuffer		= nil;
		aTilingBufferSet->itsReflectedFillBuffer	= nil;
		aTilingBufferSet->itsFullFillBuffer			= nil;
		aTilingBufferSet->itsInvertedFillBuffer		= nil;
		return;
	}

	thePlainCount		= 0;
	theReflectedCount	= 0;
	for (i = 0; i < theNumCells; i++)
	{
		theCell = md->itsHoneycomb->itsVisibleCells[i];
		if (theCell->itsMatrix.itsParity == aViewMatrix->itsParity)
			thePlainFills[thePlainCount++]			= theCell->itsFillWord;
		else
			theReflectedFills[theReflectedCount++]	= theCell->itsFillWord;
		theFullFills[theNumCells - 1 - i] = theCell->itsFillWord;
	}
	if (theInvertedFills != NULL)
		for (i = 0; i < theNumAllCells; i++)
			theInvertedFills[i] = md->itsHoneycomb->itsCells[i].itsFillWord;
}

//	Added December 2026 (version 6.1):  for a draw of a placement's objects one or more per tile,
//	the fill words of the tiles in aFillBuffer (one of aTilingBufferSet's, or nil), from tile
//	aFirstTile on, and placement data that tells the GPU functions to read them.  Returns false,
//	binding nothing, if the fill doesn't apply:  when the draws aren't a placement's objects
//	(see -setSlotPlacementForFrame:…), when the instances are objects rather than tiles (the
//	vertex and face sets), or when every tile shows the same.
- (bool)bindFillsForTiling:	(TilingBufferSet *)aTilingBufferSet
						buffer:	(id<MTLBuffer>)aFillBuffer
						  from:	(NSUInteger)aFirstTile
					   encoder:	(id<MTLRenderCommandEncoder>)anEncoder
{
	if ( ! itsFillApplies || aTilingBufferSet->itsFullFillBuffer == nil || aFillBuffer == nil )
		return false;
	[anEncoder setVertexBuffer:aFillBuffer offset:aFirstTile * sizeof(uint64_t) atIndex:BufferIndexTileFills];
	return true;
}

- (void)setPlacementData:	(ObjectPlacementData)aPlacementData
				   fillFlag:	(bool)aFillFlag
					encoder:	(id<MTLRenderCommandEncoder>)anEncoder
{
	//	Added December 2026 (version 6.1).
	aPlacementData.itsFillFlags = (aFillFlag ? 1 : 0);
	[anEncoder setVertexBytes:&aPlacementData length:sizeof(aPlacementData) atIndex:BufferIndexPlacementData];
}

//	Added December 2026 (version 6.3.12):  the frame budget.  How many of the nearest tiles in view show
//	the rows of several per tile (see CutDenseRows()), with the frame's own count of those rows' objects
//	in a tile, as its draws take them;  and the numbers in full of each row that needs them
//	(see GPU_TILE_FILL_WIDE).  Call after -writeSortedVisibleTilesIntoBufferSet:…, which culls and sorts
//	the tiles and brings their fills up to date, with the same image size, matrices and reach.
//	The frame's cut goes into md too, for the legend.
- (void)writeDenseCutIntoBufferSet:	(TilingBufferSet *)aTilingBufferSet
					   objectFrame:	(ObjectFrameData *)aFrame
					  forImageSize:	(CGSize)anImageSize
						 matrixSet:	(ViewProjectionMatrixSet)aMatrixSet
					   objectReach:	(double)anObjectReach
						 modelData:	(ModelData *)md
{
	unsigned int	theObjectsPerTile,
					theNumTiles,
					r,
					s;
	NSUInteger		theLength;
	uint32_t		(*thePlainFills)[2],
					(*theReflectedFills)[2],
					(*theFullFills)[2];

#if (MAX_DENSE_OBJECTS > 0xFFFFFFFFu || TILE_FILL_COUNT_MASK != GPU_TILE_FILL_COUNT_MASK)
#error The numbers in full must fit the GPU's 32 bits, and a fill word must hold what the GPU reads from it.
#endif

	//	The rows' objects in a tile, all of them together, as -writeObjectFrame:… gave them to the draws;
	//	none in the de Sitter view of a hyperbolic space, which gathers its own objects.
	theObjectsPerTile = 0;
	if ( ! aFrame->itsDeSitterInstances )
	{
		for (r = 0; r < MAX_SEVERAL_KINDS; r++)
		{
			s = ObjectSlotSeveral + r;
			if (aFrame->itsShown[s] && aFrame->itsLocation[s] == ObjectsScattered)
				theObjectsPerTile += aFrame->itsNumPerTile[s];
		}
	}

	CutDenseRows(md, theObjectsPerTile, anImageSize.width, anImageSize.height, FieldOfViewZoomFactor(md->itsFieldOfView),
		anObjectReach, aMatrixSet.itsViewMatrix.itsParity, &aTilingBufferSet->itsDenseCut);
	md->itsDenseCut = aTilingBufferSet->itsDenseCut;

	//	The numbers in full, in the tiles that show the rows.
	theNumTiles = (aTilingBufferSet->itsDenseCut.itsActive ? aTilingBufferSet->itsDenseCut.itsNumTiles : 0);
	for (r = 0; r < MAX_SEVERAL_KINDS; r++)
	{
		s = ObjectSlotSeveral + r;
		aTilingBufferSet->itsWideFillNeeded[r] = (aTilingBufferSet->itsDenseCut.itsActive
											   && aTilingBufferSet->itsFullFillBuffer != nil	//	the tiles differ (see -writeFillsIntoBufferSet:…)
											   && aFrame->itsShown[s]
											   && aFrame->itsLocation[s] == ObjectsScattered
											   && aFrame->itsNumPerTile[s] > GPU_TILE_FILL_COUNT_MASK);
		theLength = (aTilingBufferSet->itsWideFillNeeded[r] ? theNumTiles * 2 * sizeof(uint32_t) : 0);
		aTilingBufferSet->itsPlainWideFillBuffers[r]		= BufferOfLength(itsDevice, aTilingBufferSet->itsPlainWideFillBuffers[r],		theLength);
		aTilingBufferSet->itsReflectedWideFillBuffers[r]	= BufferOfLength(itsDevice, aTilingBufferSet->itsReflectedWideFillBuffers[r],	theLength);
		aTilingBufferSet->itsFullWideFillBuffers[r]			= BufferOfLength(itsDevice, aTilingBufferSet->itsFullWideFillBuffers[r],		theLength);
		if (theLength == 0)
			continue;
		thePlainFills		= (uint32_t (*)[2]) [aTilingBufferSet->itsPlainWideFillBuffers[r]		contents];
		theReflectedFills	= (uint32_t (*)[2]) [aTilingBufferSet->itsReflectedWideFillBuffers[r]	contents];
		theFullFills		= (uint32_t (*)[2]) [aTilingBufferSet->itsFullWideFillBuffers[r]		contents];
		if (thePlainFills == NULL || theReflectedFills == NULL || theFullFills == NULL)
		{
			//	Without them the row's draws are left out (see -denseDrawInTiling:).
			aTilingBufferSet->itsPlainWideFillBuffers[r]		= nil;
			aTilingBufferSet->itsReflectedWideFillBuffers[r]	= nil;
			aTilingBufferSet->itsFullWideFillBuffers[r]			= nil;
			continue;
		}
		WriteWideFills(md->itsHoneycomb, r, theNumTiles, aMatrixSet.itsViewMatrix.itsParity,
			thePlainFills, theReflectedFills, theFullFills);
	}
}

//	Added December 2026 (version 6.3.12):  is the draw now under way a row of several per tile that
//	the frame budget keeps to the nearest tiles of aTilingBufferSet (see -writeDenseCutIntoBufferSet:…)?
//	Such a draw stops at itsDenseCut.itsNumTiles tiles, and reads the row's numbers in full where
//	itsWideFillNeeded says so.
- (bool)denseDrawInTiling:(TilingBufferSet *)aTilingBufferSet
{
	return itsDenseDraw && itsDenseRow < MAX_SEVERAL_KINDS && aTilingBufferSet->itsDenseCut.itsActive;
}

//	Added December 2026 (version 6.3.12):  does the dense row now drawn read its numbers in full?
//	*aMissingFlag says whether it needs them but they couldn't be written, so that its draw must be left out.
- (bool)wideFillsInTiling:(TilingBufferSet *)aTilingBufferSet missing:(bool *)aMissingFlag
{
	bool	theWideFlag;

	theWideFlag		= ([self denseDrawInTiling:aTilingBufferSet] && aTilingBufferSet->itsWideFillNeeded[itsDenseRow]);
	*aMissingFlag	= (theWideFlag
					&& aTilingBufferSet->itsDenseCut.itsNumTiles > 0
					&& (aTilingBufferSet->itsPlainWideFillBuffers[itsDenseRow]		== nil
					 || aTilingBufferSet->itsReflectedWideFillBuffers[itsDenseRow]	== nil
					 || aTilingBufferSet->itsFullWideFillBuffers[itsDenseRow]		== nil));
	return theWideFlag;
}

//	Added November 2026 (version 5).
- (void)writeSeedsIntoBufferSet:	(TilingBufferSet *)aTilingBufferSet
					 viewMatrix:	(const Matrix *)aViewMatrix
					  modelData:	(ModelData *)md
{
	//	For objects that differ from tile to tile, each visible tile's seed
	//	(see TileScatterSeed()), in the same three orders as the tiles' matrices:
	//	the plain and reflected tiles front to back, and all of them back to front,
	//	with the parity test of -writeSortedVisibleTilesIntoBufferSet:… .
	bool			theSeedsWanted;
	unsigned int	theNumCells,
					thePlainCount,
					theReflectedCount,
					t,
					i;
	NSUInteger		theLength;
	uint32_t		*thePlainSeeds,
					*theReflectedSeeds,
					*theFullSeeds;
	Honeycell		*theCell;

	theSeedsWanted = false;
	for (t = 0; t < NUM_OBJECT_SLOTS; t++)	//	version 6:  by placement
	{
		if (ObjectIsShown(md, (ObjectSlot)t)
		 && md->itsObjects[t].itsDifferentPerTile
		 && EffectiveObjectLocation(md, t, itsDepthCuesAvailable) == ObjectsScattered)
		{
			theSeedsWanted = true;
		}
		//	Added December 2026 (version 6.1):  objects at the tile centers, each tile its own
		//	(see GPU_VARIETY_BY_TILE).  (Several per tile take the first test's seeds.)
		if (ObjectIsShown(md, (ObjectSlot)t)
		 && VarietyActive(md, (ObjectSlot)t)
		 && OwnObjectsPerTile(md, (ObjectSlot)t)
		 && itsDepthCuesAvailable
		 && ! DrawsBackHemisphere(md)	//	version 6.2
		 && EffectiveObjectLocation(md, t, itsDepthCuesAvailable) == ObjectsAtCellCenters)
		{
			theSeedsWanted = true;
		}
		//	Added December 2026 (version 6.3.9):  objects in the tiles whose images may become steady dots
		//	too faint for the color buffer, a share of which is drawn brighter by each object's fixed
		//	chance (see DotRandom() in the .metal file).  Not in the spaces whose back hemisphere
		//	gets drawn, nor in the de Sitter view of a hyperbolic space, where there are no dots.
		if (ObjectIsShown(md, (ObjectSlot)t)
		 && KindHasDots(md->itsObjects[t].itsKind)
		 && [self dotsAvailable]
		 && [self dotLeastPeakWithModelData:md] > 0.0f
		 && ! DrawsBackHemisphere(md)
		 && ! (DeSitterViewActive(md) && md->itsSpaceType == SpaceHyperbolic)
		 && (EffectiveObjectLocation(md, t, itsDepthCuesAvailable) == ObjectsAtCellCenters
		  || EffectiveObjectLocation(md, t, itsDepthCuesAvailable) == ObjectsScattered))
		{
			theSeedsWanted = true;
		}
	}

	aTilingBufferSet->itsTileSeedsFlag = false;	//	version 6.3.9:  until they're written below
	theNumCells = md->itsHoneycomb->itsNumVisibleCells;
	if ( ! theSeedsWanted || theNumCells == 0 )
	{
		aTilingBufferSet->itsPlainSeedBuffer		= nil;
		aTilingBufferSet->itsReflectedSeedBuffer	= nil;
		aTilingBufferSet->itsFullSeedBuffer			= nil;
		return;
	}

	theLength = theNumCells * sizeof(uint32_t);
	if ([aTilingBufferSet->itsFullSeedBuffer length] < theLength)
	{
		aTilingBufferSet->itsPlainSeedBuffer		= [itsDevice newBufferWithLength:(NSUInteger)(1.25 * theLength) options:MTLResourceStorageModeShared];
		aTilingBufferSet->itsReflectedSeedBuffer	= [itsDevice newBufferWithLength:(NSUInteger)(1.25 * theLength) options:MTLResourceStorageModeShared];
		aTilingBufferSet->itsFullSeedBuffer			= [itsDevice newBufferWithLength:(NSUInteger)(1.25 * theLength) options:MTLResourceStorageModeShared];
	}
	thePlainSeeds		= (uint32_t *) [aTilingBufferSet->itsPlainSeedBuffer		contents];
	theReflectedSeeds	= (uint32_t *) [aTilingBufferSet->itsReflectedSeedBuffer	contents];
	theFullSeeds		= (uint32_t *) [aTilingBufferSet->itsFullSeedBuffer			contents];
	if (thePlainSeeds == NULL || theReflectedSeeds == NULL || theFullSeeds == NULL)
	{
		aTilingBufferSet->itsPlainSeedBuffer		= nil;
		aTilingBufferSet->itsReflectedSeedBuffer	= nil;
		aTilingBufferSet->itsFullSeedBuffer			= nil;
		return;
	}

	thePlainCount		= 0;
	theReflectedCount	= 0;
	for (i = 0; i < theNumCells; i++)
	{
		theCell = md->itsHoneycomb->itsVisibleCells[i];
		if (theCell->itsMatrix.itsParity == aViewMatrix->itsParity)
			thePlainSeeds[thePlainCount++]			= theCell->itsScatterSeed;
		else
			theReflectedSeeds[theReflectedCount++]	= theCell->itsScatterSeed;
		theFullSeeds[theNumCells - 1 - i] = theCell->itsScatterSeed;
	}
	aTilingBufferSet->itsTileSeedsFlag = true;	//	version 6.3.9
}

//	Added November 2026 (version 5).
- (void)writeBandsIntoBufferSet:	(TilingBufferSet *)aTilingBufferSet
				   forImageSize:	(CGSize)anImageSize
					  modelData:	(ModelData *)md
{
	//	The partly transparent objects get drawn back to front, every kind in a band
	//	of distance before the next nearer band.  The bands' edges come at the tile
	//	indices 1, 8, 64, …, and where the galaxy cluster's images change their level
	//	of detail:  where the cluster's radius on the screen falls below CLUSTER_NEAR_PIXELS
	//	and CLUSTER_DISTANT_PIXELS (or the counts of CLUSTER_MAX_FULL_IMAGES and
	//	CLUSTER_MAX_NEAR_IMAGES are reached).  An object of radius ρ at distance d looks about
	//	ρ/S(d) radians in radius, with S(d) = sinh d in hyperbolic space and d in flat space;
	//	a spherical space shows every image of the cluster in full.
	unsigned int	theNumTiles,
					theEdges[MAX_BANDS + 3],
					theNumEdges,
					theNearIndex,
					theDistantIndex,
					theEdge,
					theValue,
					b,
					i,
					j;
	double			thePixelsPerUnit,
					theRadius;

	theNumTiles		= aTilingBufferSet->itsTotalNumTiles;
	theNumEdges		= 0;
	theNearIndex	= theNumTiles;
	theDistantIndex	= theNumTiles;

	for (theEdge = 1; theEdge < theNumTiles && theNumEdges < 9; theEdge *= 8)
		theEdges[theNumEdges++] = theEdge;

	if (KindIsShown(md, CenterpieceGalaxyCluster)	//	version 6:  in any placement
	 && md->itsSpaceType != SpaceSpherical
	 && theNumTiles > 0)
	{
		thePixelsPerUnit	= 0.5 * fmax(anImageSize.width, anImageSize.height) * FieldOfViewZoomFactor(md->itsFieldOfView);
		theRadius			= CLUSTER_RADIUS * LargestScaleOfKind(md, CenterpieceGalaxyCluster);
		theNearIndex		= [self firstVisibleTileBeyondSize:thePixelsPerUnit * theRadius / CLUSTER_NEAR_PIXELS
												modelData:md];
		theDistantIndex		= [self firstVisibleTileBeyondSize:thePixelsPerUnit * theRadius / CLUSTER_DISTANT_PIXELS
												modelData:md];
		if (theNearIndex > CLUSTER_MAX_FULL_IMAGES)
			theNearIndex = CLUSTER_MAX_FULL_IMAGES;
		if (theDistantIndex > theNearIndex + CLUSTER_MAX_NEAR_IMAGES)
			theDistantIndex = theNearIndex + CLUSTER_MAX_NEAR_IMAGES;
		if (theNearIndex > 0 && theNearIndex < theNumTiles)
			theEdges[theNumEdges++] = theNearIndex;
		if (theDistantIndex > 0 && theDistantIndex < theNumTiles)
			theEdges[theNumEdges++] = theDistantIndex;
	}

	//	Sort the edges, drop repeats, and make the bands.
	for (i = 1; i < theNumEdges; i++)
	{
		theValue = theEdges[i];
		for (j = i; j > 0 && theEdges[j-1] > theValue; j--)
			theEdges[j] = theEdges[j-1];
		theEdges[j] = theValue;
	}
	b = 0;
	aTilingBufferSet->itsBandEdges[b] = 0;
	for (i = 0; i < theNumEdges; i++)
		if (theEdges[i] > aTilingBufferSet->itsBandEdges[b] && b + 1 < MAX_BANDS)
			aTilingBufferSet->itsBandEdges[++b] = theEdges[i];
	if (theNumTiles > aTilingBufferSet->itsBandEdges[b])
		aTilingBufferSet->itsBandEdges[++b] = theNumTiles;
	aTilingBufferSet->itsNumBands = b;

	for (b = 0; b < aTilingBufferSet->itsNumBands; b++)
		aTilingBufferSet->itsClusterLevels[b] =
			(aTilingBufferSet->itsBandEdges[b] < theNearIndex ? 0 :
			(aTilingBufferSet->itsBandEdges[b] < theDistantIndex ? 1 : 2));
}

//	Added November 2026 (version 5).
- (unsigned int)firstVisibleTileBeyondSize:	(double)aSize		//	S(d), see -writeBandsIntoBufferSet:…
								 modelData:	(ModelData *)md
{
	//	The visible tiles come sorted near to far, so a binary search finds
	//	the first one whose distance d has S(d) ≥ aSize.
	double			theDistance;
	unsigned int	theLow,
					theHigh,
					theMiddle;

	theDistance = (md->itsSpaceType == SpaceHyperbolic ? asinh(aSize) : aSize);

	theLow	= 0;
	theHigh	= md->itsHoneycomb->itsNumVisibleCells;
	while (theLow < theHigh)
	{
		theMiddle = theLow + (theHigh - theLow) / 2;
		if (md->itsHoneycomb->itsVisibleCells[theMiddle]->itsDistanceCameraToCellCenter < theDistance)
			theLow = theMiddle + 1;
		else
			theHigh = theMiddle;
	}

	return theLow;
}


- (void)updateMeshesAndTexturesAsNeededUsingModelData:(ModelData *)md
{
	MTKTextureLoader							*theTextureLoader;
	NSDictionary<MTKTextureLoaderOption, id>	*theTextureLoaderOptions;
	NSError										*theError = nil;
	unsigned int								t;

	if (md->itsDirichletWallsMeshNeedsRefresh)
	{
		RefreshDirichletWalls(itsDirichletWallsMeshSet, itsDevice, md);
		md->itsDirichletWallsMeshNeedsRefresh = false;
	}

	//	Modified November 2026 (version 5):  each kind of object gets its meshes
	//	and texture when it is first shown, and keeps them.
	theTextureLoader		= nil;
	theTextureLoaderOptions	= nil;
	for (t = 0; t < NUM_OBJECT_TYPES; t++)
	{
		if ( ! KindIsShown(md, (CenterpieceType)t) || itsObjectMade[t] )	//	version 6:  in any placement
			continue;

		if (theTextureLoader == nil)
		{
			theTextureLoader		= [[MTKTextureLoader alloc] initWithDevice:itsDevice];
			theTextureLoaderOptions	=
			@{
				MTKTextureLoaderOptionTextureUsage			:	@(MTLTextureUsageShaderRead),
				MTKTextureLoaderOptionTextureStorageMode	:	@(MTLStorageModePrivate),
				MTKTextureLoaderOptionAllocateMipmaps		:	@(YES),
				MTKTextureLoaderOptionGenerateMipmaps		:	@(YES)	//	-newTextureWithName:… ignores this option
																		//		(as confirmed in its documentation).
																		//	Instead, the Asset Catalog provides the mipmaps.
			};
		}

		if (t == CenterpieceGalaxyCluster)
		{
			MeshSet	*theGlows	= nil,
					*theSpirals	= nil;

			MakeGalaxyClusterMeshSets(itsDevice, &theGlows, &theSpirals);
			itsUnrotatedObjectMeshSets[t][0] = theGlows;
			itsUnrotatedObjectMeshSets[t][1] = theSpirals;
		}
		else
		{
			itsUnrotatedObjectMeshSets[t][0] = MakeCenterpieceMeshSet((CenterpieceType)t, itsDevice);
			itsUnrotatedObjectMeshSets[t][1] = nil;
		}
		itsObjectTextures[t]	= [self loadTextureForCenterpiece:	(CenterpieceType)t
										textureLoader:				theTextureLoader
										textureLoaderOptions:		theTextureLoaderOptions
										error:						&theError];
		if (t == CenterpieceIrregularGalaxy && itsObjectTextures[t] == nil)	//	version 6.1, step 8:  no images, no galaxies
			itsUnrotatedObjectMeshSets[t][0] = nil;
		SetObjectDotLights((CenterpieceType)t, itsUnrotatedObjectMeshSets[t][0]);	//	version 6.3.9:  the steady dots
		itsObjectMade[t]		= true;
	}

	if (md->itsVertexFigureMeshNeedsReplacement)
	{
		itsVertexFigureMeshSet = MakeVertexFigureMeshSet(itsDevice, md);
		md->itsVertexFigureMeshNeedsReplacement = false;
	}
}

//	Added November 2026 (version 5).
- (void)forgetObjectMeshesAndTextures
{
	unsigned int	t;

	for (t = 0; t < NUM_OBJECT_TYPES; t++)
	{
		itsUnrotatedObjectMeshSets[t][0]	= nil;
		itsUnrotatedObjectMeshSets[t][1]	= nil;
		itsObjectTextures[t]				= nil;
		itsObjectMade[t]					= false;
	}
}

//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's images.  The texture
//	"irregular galaxies" holds them in IRREGULAR_ATLAS_COLUMNS columns and IRREGULAR_ATLAS_ROWS rows of
//	IRREGULAR_CELL_PX pixels square (see gIrregularGalaxies in CurvedSpacesOptions.c).  Each goes
//	into its own slice of a texture array, with mipmaps of its own, so that a distant galaxy's
//	small mipmaps never take in light from its neighbors in the atlas.
- (id<MTLTexture>)makeIrregularGalaxyTextureWithLoader:(MTKTextureLoader *)aTextureLoader
	options:(NSDictionary<MTKTextureLoaderOption, id> *)someTextureLoaderOptions error:(NSError **)anError
{
	id<MTLTexture>				theAtlas,
								theArray;
	MTLTextureDescriptor		*theDescriptor;
	id<MTLCommandBuffer>		theCommandBuffer;
	id<MTLBlitCommandEncoder>	theBlitEncoder;
	NSUInteger					v;

	theAtlas = LoadTexture(aTextureLoader, @"irregular galaxies", someTextureLoaderOptions, anError);
	if (theAtlas == nil
	 || [theAtlas width]  != IRREGULAR_ATLAS_COLUMNS * IRREGULAR_CELL_PX
	 || [theAtlas height] != IRREGULAR_ATLAS_ROWS    * IRREGULAR_CELL_PX)
		return nil;

	theDescriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:[theAtlas pixelFormat]
						width:IRREGULAR_CELL_PX height:IRREGULAR_CELL_PX mipmapped:YES];
	[theDescriptor setTextureType:MTLTextureType2DArray];
	[theDescriptor setArrayLength:NUM_IRREGULAR_VARIANTS];
	[theDescriptor setUsage:MTLTextureUsageShaderRead];
	[theDescriptor setStorageMode:MTLStorageModePrivate];
	theArray = [itsDevice newTextureWithDescriptor:theDescriptor];
	theCommandBuffer = [itsCommandQueue commandBuffer];
	if (theArray == nil || theCommandBuffer == nil)
		return nil;

	theBlitEncoder = [theCommandBuffer blitCommandEncoder];
	[theBlitEncoder setLabel:@"irregular galaxies:  atlas to array"];
	for (v = 0; v < NUM_IRREGULAR_VARIANTS; v++)
	{
		[theBlitEncoder	copyFromTexture:	theAtlas
							sourceSlice:		0
							sourceLevel:		0
							sourceOrigin:		MTLOriginMake(	(v % IRREGULAR_ATLAS_COLUMNS) * IRREGULAR_CELL_PX,
																(v / IRREGULAR_ATLAS_COLUMNS) * IRREGULAR_CELL_PX, 0)
							sourceSize:			MTLSizeMake(IRREGULAR_CELL_PX, IRREGULAR_CELL_PX, 1)
							toTexture:			theArray
							destinationSlice:	v
							destinationLevel:	0
							destinationOrigin:	MTLOriginMake(0, 0, 0)];
	}
	[theBlitEncoder generateMipmapsForTexture:theArray];
	[theBlitEncoder endEncoding];
	[theCommandBuffer commit];
	[theCommandBuffer waitUntilCompleted];

	return ([theCommandBuffer status] == MTLCommandBufferStatusCompleted ? theArray : nil);
}

- (id<MTLTexture>)loadTextureForCenterpiece:(CenterpieceType)aCenterpieceType
	textureLoader:aTextureLoader textureLoaderOptions:someTextureLoaderOptions error:(NSError **)anError
{
	switch (aCenterpieceType)
	{
		case CenterpieceNone:		return nil;

		case CenterpieceEarth:		return LoadTexture(aTextureLoader, @"blue marble", someTextureLoaderOptions, anError);

		case CenterpieceGalaxy:		return LoadTexture(aTextureLoader, @"galaxy", someTextureLoaderOptions, anError);

		case CenterpieceGyroscope:	return LoadTexture(aTextureLoader, @"gyroscope", someTextureLoaderOptions, anError);

		//	Added November 2026 (version 4):  the GPU functions shade the elliptical galaxy
		//	themselves, so its texture is plain white (and goes unused).
		case CenterpieceEllipticalGalaxy:
			return [self makeRGBATextureOfColor:(ColorP3Linear){1.0, 1.0, 1.0, 1.0} size:1];

		//	Added November 2026 (version 5):  the galaxy cluster's spirals use Weeks' galaxy image
		//	(and its glows, like the elliptical galaxy, use no texture).
		case CenterpieceGalaxyCluster:	return LoadTexture(aTextureLoader, @"galaxy", someTextureLoaderOptions, anError);

		//	Added November 2026 (version 6.0.1):  the quasar's glows use no texture, like the elliptical
		//	galaxy's, and the point sources none at all.
		case CenterpieceQuasar:
			return [self makeRGBATextureOfColor:(ColorP3Linear){1.0, 1.0, 1.0, 1.0} size:1];
		case CenterpiecePointSource:	return nil;

		//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's images, one slice each
		//	of a texture array;  the stars are points, with no texture.
		case CenterpieceIrregularGalaxy:
			return [self makeIrregularGalaxyTextureWithLoader:aTextureLoader options:someTextureLoaderOptions error:anError];
		case CenterpieceStarHubble:
		case CenterpieceStarWebb:		return nil;

#ifdef SHAPE_OF_SPACE_CH_7
		case CenterpieceCube:		return [self makeRGBATextureOfColor:(ColorP3Linear){1.0, 1.0, 1.0, 1.0} size:1 roughingFactor:0.0];
#endif
	}
}


- (bool)wantsClearWithModelData:(ModelData *)md
{
	UNUSED_PARAMETER(md);

	return true;
}

- (ColorP3Linear)clearColorWithModelData:(ModelData *)md
{
	UNUSED_PARAMETER(md);

#if defined(SHAPE_OF_SPACE_CH_7)
	//	At first I tried using a white background,
	//	but the image looked like four separate subfigures.
	//	Better to use light grey, to hold the figure together
	//	as a single image.
	return (ColorP3Linear){0.8750, 1.0000, 1.0000, 1.0000};
#elif (defined(SHAPE_OF_SPACE_CH_15) || defined(SHAPE_OF_SPACE_CH_16))	//	Fig 15.4, 16.3 or 16.6
	return (ColorP3Linear){1.0000, 1.0000, 1.0000, 1.0000};
#else
	//	Added November 2026 (version 3):  light background.
	//	(The version 2.1 fallback GPU functions fade to black only.)
	if (md->itsLightBackgroundFlag && itsDepthCuesAvailable)
		return (ColorP3Linear){1.00, 1.00, 1.00, 1.00};

	//	We could use some other background color (say, dark blue)
	//	but we'd need to adjust the fog to blend to it.
	return (ColorP3Linear){0.00, 0.00, 0.00, 1.00};
#endif

	//	A transparent background can be useful for screenshots.
//	return (ColorP3Linear){0.00, 0.00, 0.00, 0.00};
}

- (void)encodeCommandsToCommandBuffer:(id<MTLCommandBuffer>)aCommandBuffer
	withRenderPassDescriptor:(MTLRenderPassDescriptor *)aRenderPassDescriptor
	inflightDataBuffers:(NSDictionary<NSString *, id> *)someInflightDataBuffers
	modelData:(ModelData *)md
{
	id<MTLBuffer>				theUniformBuffer;
	TilingBufferSet				*theTilingBufferSet;
	MeshSet						*theObserverMeshSet;
	ObjectFrameData				*theObjectFrame;				//	added November 2026 (version 5)
	TilingBufferSet				*theVertexTilingBufferSet,		//	added November 2026
								*theFaceTilingBufferSet;		//	version 6
	id<MTLRenderCommandEncoder>	theRenderEncoder;
	bool						theDepthCueFlag;	//	added November 2026 (version 3)
	id<MTLTexture>				theSyntheticPicture;	//	added December 2026 (version 6.3.13)

	//	Unpack the dictionary of inflight data buffers.
	theUniformBuffer		= [someInflightDataBuffers objectForKey:@"uniform buffer"				];
	theTilingBufferSet		= [someInflightDataBuffers objectForKey:@"tiling buffer set"			];
	theObserverMeshSet		= [someInflightDataBuffers objectForKey:@"transformed observer mesh set"];
	//	Added November 2026
	theObjectFrame			= [someInflightDataBuffers objectForKey:@"object frame"					];
	theVertexTilingBufferSet	= [someInflightDataBuffers objectForKey:@"vertex tiling buffer set"	];
	theFaceTilingBufferSet		= [someInflightDataBuffers objectForKey:@"face tiling buffer set"	];	//	version 6
	theSyntheticPicture			= [someInflightDataBuffers objectForKey:@"synthetic picture"		];	//	version 6.3.13:  if there, the others aren't

	//	Added November 2026 (version 3):  use the "fog" pipeline states
	//	whenever any depth cue is on.  The version 2.1 fallback GPU functions
	//	know only Weeks' fog.  Spherical spaces get no inverse-square dimming.
	theDepthCueFlag = (itsDepthCuesAvailable ?
						(md->itsFogFlag
					  || (md->itsDimmingFlag && EffectiveDistanceLaw(md) != DistanceLawNone)	//	version 6.1.1:  the law, not the geometry
					  || (md->itsRedshiftColoring != RedshiftColoringNone && EffectiveDistanceLaw(md) != DistanceLawNone)
					  || md->itsBrightness != 1.0
					  || AnyLuminosityChanged(md)) :	//	version 6.0.1:  the depth cue carries the luminosity
						md->itsFogFlag);
	itsNarrowView = (FieldOfViewZoomFactor(md->itsFieldOfView) >= 2.0);

	//	Added December 2026 (version 6.3.1):  the reversed depth of a hyperbolic space starts at 0,
	//	the far end of every line of sight;  the usual depth starts at 1 (see -usesReversedDepthInSpace:).
	//	The render pass descriptor comes from GeometryGamesRenderer.m, for the screen or for an image.
	[[aRenderPassDescriptor depthAttachment] setClearDepth:([self usesReversedDepthInSpace:md->itsSpaceType] ? 0.0 : 1.0)];

	//	Create a MTLRenderCommandEncoder no matter what,
	//	to ensure that the framebuffer gets cleared to the background color,
	//	but then...
	theRenderEncoder = [aCommandBuffer renderCommandEncoderWithDescriptor:aRenderPassDescriptor];

	//	Added December 2026 (version 6.3.13):  the synthetic deep field instead of the tiling, or...
	if (theSyntheticPicture != nil)
	{
		[self encodeSyntheticPicture:theSyntheticPicture withEncoder:theRenderEncoder];
		if (theSyntheticPicture == itsSyntheticTextures[itsSyntheticTextureIndex] && ! itsMovieFrame)
			itsSyntheticPictureIsShown = true;	//	added January 2027 (version 6.3.18)
	}
	else
	//	...draw a tiling only if itsTotalNumTiles > 0.
	if (theTilingBufferSet != nil && theTilingBufferSet->itsTotalNumTiles > 0)
	{
		[theRenderEncoder setDepthStencilState:[self depthStencilStateForSpace:md->itsSpaceType]];	//	version 6.3.1:  for the space

		[theRenderEncoder setVertexBuffer:theUniformBuffer
							offset:0
							atIndex:BufferIndexUniforms];

		//	Added December 2026 (version 6.1):  every draw, the walls' and vertex figures' too, finds
		//	placement data (none) and the other buffers that the vertex function declares bound;
		//	the uniform buffer stands in for those it doesn't read (see -encodeObjectsWithEncoder:…).
		{
			ObjectPlacementData	theNoPlacement = {0, 0, 0, 0.0f, 0.0f, {0.0f, 0.0f, 0.0f}, 0, 0, GPU_VARIETY_NONE, GPU_SPIKES_NONE, 0, {0.0f}, 0.0f, GPU_DOT_LIGHT_NONE, 0, 0, 0, GPU_FADE_NONE, 0.0f};	//	version 6.2:  and the de Sitter view's field (version 6.3.9:  and the dots')

			[theRenderEncoder setVertexBytes:&theNoPlacement length:sizeof(theNoPlacement) atIndex:BufferIndexPlacementData];
			[theRenderEncoder setVertexBuffer:theUniformBuffer offset:0 atIndex:BufferIndexPlacements];
			[theRenderEncoder setVertexBuffer:theUniformBuffer offset:0 atIndex:BufferIndexTileSeeds];
			[theRenderEncoder setVertexBuffer:theUniformBuffer offset:0 atIndex:BufferIndexTileFills];
			[theRenderEncoder setVertexBuffer:theUniformBuffer offset:0 atIndex:BufferIndexVariety];
			[theRenderEncoder setVertexBuffer:(itsDotLightBuffer != nil ? itsDotLightBuffer : theUniformBuffer)
								offset:0 atIndex:BufferIndexDotLight];	//	version 6.3.9:  the steady dots' light table
			[theRenderEncoder setVertexBuffer:theUniformBuffer offset:0 atIndex:BufferIndexMeshVertices];	//	version 6.3.10:  see GPU_FADE_SQUARES
		}

		//	Added November 2026 (version 3):  the fragment function
		//	needs to know the background color.
		[theRenderEncoder setFragmentBuffer:theUniformBuffer
							offset:0
							atIndex:BufferIndexUniforms];

		[theRenderEncoder setFragmentSamplerState:itsAnisotropicTextureSampler
							atIndex:SamplerIndexPrimary];

		//	Dirichlet domain
		//	(Modified November 2026:  the walls may be hidden.)
		if (md->itsShowWalls)
		{
			[theRenderEncoder
				setFragmentTexture:	(md->itsShowColorCoding ? itsPaperWallTexture : itsWoodWallTexture)
				atIndex:			TextureIndexPrimary];
			[self encodeMeshWithEncoder:	theRenderEncoder
								meshSet:	itsDirichletWallsMeshSet	//	always non-nil, but will be empty if no Dirichlet domain is visible
								 tiling:	theTilingBufferSet
							  spaceType:	md->itsSpaceType
					 drawBackHemisphere:	DrawsBackHemisphere(md)	//	version 6.2
						  alphaBlending:	false
									fog:	theDepthCueFlag];
		}
		
		//	vertex figures
		if (md->itsShowVertexFigures)
		{
			[theRenderEncoder
				setFragmentTexture:itsStoneVertexFigureTexture
				atIndex:TextureIndexPrimary];
			[self encodeMeshWithEncoder:	theRenderEncoder
								meshSet:	itsVertexFigureMeshSet
								 tiling:	theTilingBufferSet
							  spaceType:	md->itsSpaceType
					 drawBackHemisphere:	DrawsBackHemisphere(md)	//	version 6.2
						  alphaBlending:	false
									fog:	theDepthCueFlag];
		}
		
		//	observer
		if (md->itsShowObserver)
		{
			[theRenderEncoder
				setFragmentTexture:itsWhiteObserverTexture
				atIndex:TextureIndexPrimary];
			[self encodeMeshWithEncoder:	theRenderEncoder
								meshSet:	theObserverMeshSet
								 tiling:	theTilingBufferSet
							  spaceType:	md->itsSpaceType
					 drawBackHemisphere:	DrawsBackHemisphere(md)	//	version 6.2
						  alphaBlending:	false
									fog:	theDepthCueFlag];
		}
		
		//	centerpiece
		//
		//		The galaxy is transparent so, if present,
		//		it should be drawn last, after all opaque content.
		//
		//	Modified November 2026:  the centerpiece may be drawn as point sources,
		//	and at the centers of the faces or at the vertices instead of the center of each tile.
		//	Modified November 2026 (version 5):  several kinds of objects at once, each at its
		//	own placement, which may put several in each tile (see -encodeObjectsWithEncoder:…).
		//
		[self encodeObjectsWithEncoder:	theRenderEncoder
						  objectFrame:	theObjectFrame
							   tiling:	theTilingBufferSet
						 vertexTiling:	theVertexTilingBufferSet
						   faceTiling:	theFaceTilingBufferSet
						uniformBuffer:	theUniformBuffer
							modelData:	md
								  fog:	theDepthCueFlag];
	}

	//	Added November 2026 (version 6.0.1):  the legend, last and over everything, so that it
	//	appears on the screen, in saved and copied images and in movies alike.
	if (md->itsLegendFlag)
		[self encodeLegendWithEncoder:theRenderEncoder renderPassDescriptor:aRenderPassDescriptor modelData:md];

	[theRenderEncoder endEncoding];

	//	Added December 2026 (version 6.3.13):  an image's own numbers were for its legend;  the panel's are the screen's.
	if (theSyntheticPicture != nil && itsSyntheticPacer.itsKeyFlag)
		md->itsSyntheticReport = itsSyntheticScreenReport;
}


#pragma mark -
#pragma mark synthetic deep field

//	Added December 2026 (version 6.3.13).  While the synthetic deep field is on, a frame is one picture,
//	made by the CPU (see CurvedSpacesSynthetic.c) and drawn over the whole frame as the legend's texture
//	is over its corner, with the legend on top.  A new picture is made only when the view or a setting
//	changes.  While the view moves the pictures are smaller ones, scaled up, as many as this computer can
//	make smoothly;  when it has rested for a moment comes the whole one, pixel for pixel (see
//	"Keeping up with a view that changes" in CurvedSpacesSynthetic.c).

- (bool)drawsSyntheticFieldWithModelData:(ModelData *)md
{
	//	Without the legend's GPU functions (see -setUpPipelineStates) the picture couldn't be drawn.
	return SyntheticFieldActive(md) && itsLegendPipelineState != nil;
}

- (void)forgetSyntheticPictures
{
	unsigned int	i;

	ResetSyntheticPacer(&itsSyntheticPacer);
	for (i = 0; i < NUM_INFLIGHT_BUFFERS; i++)
		itsSyntheticTextures[i] = nil;	//	(the GPU keeps the one that a frame still needs)
	itsSyntheticPixels = nil;
}

- (id<MTLTexture>)syntheticPictureForScreenWithModelData:(ModelData *)md
{
	unsigned int		theWidth	= (unsigned int) itsOnscreenNativeSizePx.width,	//	-drawViewWithModelData: checks that they aren't 0
						theHeight	= (unsigned int) itsOnscreenNativeSizePx.height,
						theLevel;
	SyntheticPictureKey	theKey;
	double				theStartTime;
	bool				theAgainFlag;

	GetSyntheticPictureKey(md, theWidth, theHeight, SYNTHETIC_PICTURE_IN_DISPLAY_P3, &theKey);
	theStartTime	= CACurrentMediaTime();
	theLevel		= NextSyntheticLevel(&itsSyntheticPacer, &theKey, theStartTime, &theAgainFlag);
	if (theLevel != SYNTHETIC_KEEP_PICTURE)
	{
		//	The frames before this one that the GPU may still be drawing, at most NUM_INFLIGHT_BUFFERS - 1
		//	of them, show the latest pictures, so the oldest texture is free.
		//	(Modified January 2027 (version 6.3.18):  a frame may be put off when its picture is made already
		//	(see -drawableWithoutLongWait in GeometryGamesRenderer.m).  No frame shows that picture,
		//	so the free texture is its own.)
		if (itsSyntheticPictureIsShown)
			itsSyntheticTextureIndex = (itsSyntheticTextureIndex + 1) % NUM_INFLIGHT_BUFFERS;
		itsSyntheticPictureIsShown = false;
		itsSyntheticTextures[itsSyntheticTextureIndex]
			= [self syntheticPictureOfWidth:	theWidth
									 height:	theHeight
									  level:	theLevel
									reusing:	itsSyntheticTextures[itsSyntheticTextureIndex]
								  modelData:	md];
		itsSyntheticScreenReport = md->itsSyntheticReport;
		NoteSyntheticPicture(&itsSyntheticPacer, theLevel, theStartTime, CACurrentMediaTime());
	}

	//	-updateAnimation in GeometryGamesGraphicsViewMac.m read the count of changes
	//	before it called this renderer, so one more brings one more frame.
	if (theAgainFlag)
		md->itsChangeCount++;

	return itsSyntheticTextures[itsSyntheticTextureIndex];
}

- (id<MTLTexture>)syntheticPictureOfWidth:	(unsigned int)aWidth	//	the view's or the image's, in pixels
								   height:	(unsigned int)aHeight
									level:	(unsigned int)aLevel	//	0 for the whole picture, or a smaller one
								  reusing:	(id<MTLTexture>)aTexture	//	may be nil
								modelData:	(ModelData *)md
{
	unsigned int			thePictureWidth,
							thePictureHeight;
	size_t					theBytesPerRow;
	ErrorText				theError;
	MTLTextureDescriptor	*theDescriptor;

	SyntheticPictureSize(aWidth, aHeight, aLevel, &thePictureWidth, &thePictureHeight);
	theBytesPerRow = 4 * (size_t) thePictureWidth;
	if (itsSyntheticPixels == nil || [itsSyntheticPixels length] < theBytesPerRow * thePictureHeight)
		itsSyntheticPixels = [NSMutableData dataWithLength:theBytesPerRow * thePictureHeight];
	if (itsSyntheticPixels == nil)
		return nil;

	//	If there's too little memory for the galaxies, the picture is of the sky without them.
	theError = MakeSyntheticPicture(md, aWidth, aHeight, aLevel, SYNTHETIC_PICTURE_IN_DISPLAY_P3, [itsSyntheticPixels mutableBytes], theBytesPerRow);
	if (theError != NULL)
		NSLog(@"The synthetic deep field:  %@", GetNSStringFromZeroTerminatedString(theError));

	if (aTexture == nil || [aTexture width] != thePictureWidth || [aTexture height] != thePictureHeight)
	{
		//	The picture's bytes are coded as the frame buffer's are (with sRGB's curve, which is Display P3's too).
		theDescriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm_sRGB
							width:thePictureWidth height:thePictureHeight mipmapped:NO];
		[theDescriptor setUsage:MTLTextureUsageShaderRead];
		aTexture = [itsDevice newTextureWithDescriptor:theDescriptor];
	}
	[aTexture replaceRegion:MTLRegionMake2D(0, 0, thePictureWidth, thePictureHeight)
				mipmapLevel:0 withBytes:[itsSyntheticPixels bytes] bytesPerRow:theBytesPerRow];

	return aTexture;
}

- (void)encodeSyntheticPicture:	(id<MTLTexture>)aPicture
				   withEncoder:	(id<MTLRenderCommandEncoder>)anEncoder
{
	//	The whole picture lands pixel for pixel;  a smaller one is scaled up smoothly.
	float	theRect[4] = {-1.0f, -1.0f, 1.0f, 1.0f};	//	(x0, y0, x1, y1) in clip coordinates:  the whole frame

	[anEncoder setRenderPipelineState:itsLegendPipelineState];
	[anEncoder setDepthStencilState:itsLegendDepthStencilState];
	[anEncoder setCullMode:MTLCullModeNone];
	[anEncoder setVertexBytes:theRect length:sizeof(theRect) atIndex:BufferIndexVertexAttributes];
	[anEncoder setFragmentTexture:aPicture atIndex:TextureIndexPrimary];
	[anEncoder setFragmentSamplerState:itsLegendSampler atIndex:SamplerIndexPrimary];
	[anEncoder drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
}

#if TARGET_OS_OSX
- (bool)renderOffscreenIntoPixelBuffer:(CVPixelBufferRef)aPixelBuffer modelData:(ModelData *)md
{
	//	A frame of a video, right after the same frame on the screen (see
	//	-didDrawFrameWithModelData: in CurvedSpacesGraphicsViewMac.m).
	bool	theResult;

	itsMovieFrame	= true;
	theResult		= [super renderOffscreenIntoPixelBuffer:aPixelBuffer modelData:md];
	itsMovieFrame	= false;

	return theResult;
}
#endif


#pragma mark -
#pragma mark legend and objects

//	Added November 2026 (version 6.0.1):  the legend in the frame's bottom-left corner,
//	its size a fixed fraction of the frame's height.
#define LEGEND_FONT_FRACTION		0.016	//	of the frame's height
#define LEGEND_MIN_FONT_PX			11.0
#define LEGEND_MARGIN_FRACTION		0.015
#define LEGEND_MAX_WIDTH_FRACTION	0.45	//	of the frame's width;  longer lines wrap
- (void)encodeLegendWithEncoder:(id<MTLRenderCommandEncoder>)anEncoder
	renderPassDescriptor:(MTLRenderPassDescriptor *)aRenderPassDescriptor
	modelData:(ModelData *)md
{
	id<MTLTexture>			theTarget;
	double					theWidthPx,
							theHeightPx,
							theFontPx,
							theMaxWidthPx,
							theMarginPx;
	char					theText[LEGEND_TEXT_SIZE];
	NSString				*theString;
	CGImageRef				theImage;
	CFDataRef				theData;
	MTLTextureDescriptor	*theDescriptor;
	float					theRect[4];	//	(x0, y0, x1, y1) in clip coordinates

	theTarget	= [[aRenderPassDescriptor colorAttachments][0] texture];
	theWidthPx	= (double) [theTarget width];
	theHeightPx	= (double) [theTarget height];
	if (itsLegendPipelineState == nil || theWidthPx < 1.0 || theHeightPx < 1.0)
		return;

	//	The text, with this frame's count of visible tiles.
	LegendText(md, (md->itsHoneycomb != NULL ? md->itsHoneycomb->itsNumVisibleCells : 0), theText, sizeof(theText));
	if (theText[0] == 0)
		return;
	theString = [NSString stringWithUTF8String:theText];
	if (theString == nil)
		return;

	theFontPx		= fmax(LEGEND_MIN_FONT_PX, round(LEGEND_FONT_FRACTION * theHeightPx));
	theMaxWidthPx	= round(LEGEND_MAX_WIDTH_FRACTION * theWidthPx);
	if (itsLegendTexture == nil
	 || ! [theString isEqualToString:itsLegendTextureText]
	 || theFontPx != itsLegendTextureFontPx
	 || theMaxWidthPx != itsLegendTextureMaxWidthPx
	 || md->itsLightBackgroundFlag != itsLegendTextureLight)
	{
		itsLegendTexture			= nil;
		itsLegendTextureText		= theString;
		itsLegendTextureFontPx		= theFontPx;
		itsLegendTextureMaxWidthPx	= theMaxWidthPx;
		itsLegendTextureLight		= md->itsLightBackgroundFlag;

		theImage = CreateLegendImage(theString, theFontPx, md->itsLightBackgroundFlag, theMaxWidthPx);
		if (theImage != NULL)
		{
			theData = CGDataProviderCopyData(CGImageGetDataProvider(theImage));
			if (theData != NULL)
			{
				//	The bytes go in unchanged:  premultiplied RGBA, sRGB-encoded.
				theDescriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm_sRGB
									width:CGImageGetWidth(theImage) height:CGImageGetHeight(theImage) mipmapped:NO];
				[theDescriptor setUsage:MTLTextureUsageShaderRead];
				itsLegendTexture = [itsDevice newTextureWithDescriptor:theDescriptor];
				[itsLegendTexture replaceRegion:MTLRegionMake2D(0, 0, CGImageGetWidth(theImage), CGImageGetHeight(theImage))
									mipmapLevel:0 withBytes:CFDataGetBytePtr(theData) bytesPerRow:CGImageGetBytesPerRow(theImage)];
				CFRelease(theData);
			}
			CGImageRelease(theImage);
		}
	}
	if (itsLegendTexture == nil)
		return;

	//	Whole pixels from the bottom-left corner, so each texel lands on one pixel.
	theMarginPx = round(LEGEND_MARGIN_FRACTION * theHeightPx);
	theRect[0] = (float) (2.0 *  theMarginPx								/ theWidthPx	- 1.0);
	theRect[1] = (float) (2.0 *  theMarginPx								/ theHeightPx	- 1.0);
	theRect[2] = (float) (2.0 * (theMarginPx + [itsLegendTexture width ])	/ theWidthPx	- 1.0);
	theRect[3] = (float) (2.0 * (theMarginPx + [itsLegendTexture height])	/ theHeightPx	- 1.0);

	[anEncoder setRenderPipelineState:itsLegendPipelineState];
	[anEncoder setDepthStencilState:itsLegendDepthStencilState];
	[anEncoder setCullMode:MTLCullModeNone];
	[anEncoder setVertexBytes:theRect length:sizeof(theRect) atIndex:BufferIndexVertexAttributes];
	[anEncoder setFragmentTexture:itsLegendTexture atIndex:TextureIndexPrimary];
	[anEncoder setFragmentSamplerState:itsLegendSampler atIndex:SamplerIndexPrimary];
	[anEncoder drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
}

//	Added November 2026 (version 5):  every kind of object shown, each at its own placement.
//	Modified November 2026 (version 6):  every placement shown, each with its own kind;
//	the objects at face centers are instances, like those at vertices.
#define FACE_OBJECT_DEPTH_BIAS		(-16.0f)	//	version 6:  a galaxy in a face's plane stays in front of the face's wall
#define FACE_OBJECT_SLOPE_BIAS		(-1.0f)
//	Added December 2026 (version 6.3.1):  the same for the reversed depth of a hyperbolic space, which keeps
//	the greater depth.  The unit in which a 32-bit depth buffer counts the bias is a fixed share of the depth
//	itself, about 10⁻⁷, so 64 units, a few millionths of the depth, keep the object ahead of its wall's
//	rounding at every distance.
#define FACE_OBJECT_REVERSED_DEPTH_BIAS	(64.0f)
#define FACE_OBJECT_REVERSED_SLOPE_BIAS	(1.0f)
- (void)encodeObjectsWithEncoder:	(id<MTLRenderCommandEncoder>)anEncoder
					 objectFrame:	(ObjectFrameData *)aFrame
						  tiling:	(TilingBufferSet *)aTilingBufferSet
					vertexTiling:	(TilingBufferSet *)aVertexTilingBufferSet
					  faceTiling:	(TilingBufferSet *)aFaceTilingBufferSet		//	version 6
				   uniformBuffer:	(id<MTLBuffer>)aUniformBuffer
					   modelData:	(ModelData *)md
							 fog:	(bool)aFogFlag
{
	//	Modified November 2026 (version 6.0.1):  the point sources are a kind of object,
	//	drawn last, after the others, with the quasars' nuclei.  The opaque kinds
	//	come first, in any order, and the partly transparent ones follow, back to front
	//	in bands of distance:  in each band, from the farthest to the nearest, the galaxy
	//	cluster, the elliptical galaxy and Weeks' galaxy.  Within a band the kinds
	//	don't hide one another correctly, but nearer bands come out in front of farther ones.
	//	Partly transparent objects write no depth (version 6), so overlapping ones
	//	never cut holes in one another.
	static const CenterpieceType	theTransparentKinds[5] = {CenterpieceGalaxyCluster, CenterpieceEllipticalGalaxy, CenterpieceQuasar, CenterpieceGalaxy,
															CenterpieceIrregularGalaxy};	//	version 6.1, step 8:  and the irregular galaxy
	ObjectPlacementData				theNoPlacement = {0, 0, 0, 0.0f, 0.0f, {0.0f, 0.0f, 0.0f}, 0, 0, GPU_VARIETY_NONE, GPU_SPIKES_NONE, 0, {0.0f}, 0.0f, GPU_DOT_LIGHT_NONE, 0, 0, 0, GPU_FADE_NONE, 0.0f};	//	version 6.0.1:  all fields (version 6.1:  and the fill's and variety's;  version 6.2:  and the de Sitter view's;  version 6.3.9:  and the dots')
	ScatterDraw						theScatter;
	TilingBufferSet					*theInstances;
	unsigned int					s,
									k,
									p,
									b,
									theLevel;
	CenterpieceType					t;
	MeshSet							*theMeshSet;
	float							theDepthBias,	//	added December 2026 (version 6.3.1)
									theSlopeBias;

	if (aFrame == nil)
		return;

	//	Added December 2026 (version 6.3.1):  the reversed depth of a hyperbolic space keeps
	//	the greater depth, so there an object in a face's plane is pushed forwards by a positive bias.
	if ([self usesReversedDepthInSpace:md->itsSpaceType])
	{
		theDepthBias	= FACE_OBJECT_REVERSED_DEPTH_BIAS;
		theSlopeBias	= FACE_OBJECT_REVERSED_SLOPE_BIAS;
	}
	else
	{
		theDepthBias	= FACE_OBJECT_DEPTH_BIAS;
		theSlopeBias	= FACE_OBJECT_SLOPE_BIAS;
	}

	//	Each draw finds placement data, tile seeds and placements bound;  the GPU functions
	//	read the last two only for scattered objects, so the uniform buffer stands in otherwise.
	[anEncoder setVertexBytes:	&theNoPlacement
					   length:	sizeof(theNoPlacement)
					  atIndex:	BufferIndexPlacementData];
	[anEncoder setVertexBuffer:aUniformBuffer offset:0 atIndex:BufferIndexPlacements];
	[anEncoder setVertexBuffer:aUniformBuffer offset:0 atIndex:BufferIndexTileSeeds];
	[anEncoder setVertexBuffer:aUniformBuffer offset:0 atIndex:BufferIndexTileFills];	//	version 6.1
	[anEncoder setVertexBuffer:aUniformBuffer offset:0 atIndex:BufferIndexVariety];		//	version 6.1
	[anEncoder setVertexBuffer:aUniformBuffer offset:0 atIndex:BufferIndexMeshVertices];	//	version 6.3.10

	//	Added December 2026 (version 6.3.10):  wireframes (see "Wireframes" in the .metal file).
	//	The objects' meshes are drawn as lines, while their steady dots stay filled (see below and
	//	-encodeTransparentMesh:…), and whatever is drawn after the objects is filled again.
	itsObjectLines = (md->itsWireframeFlag && itsDepthCuesAvailable);
	[anEncoder setTriangleFillMode:(itsObjectLines ? MTLTriangleFillModeLines : MTLTriangleFillModeFill)];

	//	opaque objects
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		t = aFrame->itsKind[s];
		if ( ! aFrame->itsShown[s] || CenterpieceIsTransparent(t) || t == CenterpiecePointSource || KindIsStar(t) )	//	version 6.1, step 8:  stars are points
			continue;

		[self setSlotPlacementForFrame:aFrame slot:s encoder:anEncoder];	//	version 6.0.1:  the luminosity
		[anEncoder setFragmentTexture:itsObjectTextures[t] atIndex:TextureIndexPrimary];

		//	Added December 2026 (version 6.2):  in the de Sitter view of a hyperbolic space the placement's
		//	objects are the instances of its own set, wherever the placement puts them
		//	(see -writeDeSitterObjectsIntoFrame:…).
		if (aFrame->itsDeSitterInstances)
		{
			theInstances = aFrame->itsDeSitterSets[s];
			if (theInstances != nil
			 && theInstances->itsTotalNumTiles > 0
			 && aFrame->itsMeshSets[s][0] != nil)
			{
				if (aFrame->itsLocation[s] == ObjectsAtFaceCenters)
					[anEncoder setDepthBias:theDepthBias slopeScale:theSlopeBias clamp:0.0f];
				[self encodeMeshWithEncoder:	anEncoder
									meshSet:	aFrame->itsMeshSets[s][0]
									 tiling:	theInstances
								  spaceType:	md->itsSpaceType
						 drawBackHemisphere:	false
							  alphaBlending:	false
										fog:	aFogFlag];
				if (aFrame->itsLocation[s] == ObjectsAtFaceCenters)
					[anEncoder setDepthBias:0.0f slopeScale:0.0f clamp:0.0f];
			}
			continue;
		}

		switch (aFrame->itsLocation[s])
		{
			case ObjectsAtFaceCenters:
			case ObjectsAtVertices:
				theInstances = (aFrame->itsLocation[s] == ObjectsAtFaceCenters ? aFaceTilingBufferSet : aVertexTilingBufferSet);
				if (theInstances->itsTotalNumTiles > 0)
				{
					if (aFrame->itsLocation[s] == ObjectsAtFaceCenters)
						[anEncoder setDepthBias:theDepthBias slopeScale:theSlopeBias clamp:0.0f];
					[self encodeMeshWithEncoder:	anEncoder
										meshSet:	aFrame->itsMeshSets[s][0]
										 tiling:	theInstances
									  spaceType:	md->itsSpaceType
							 drawBackHemisphere:	false
								  alphaBlending:	false
											fog:	aFogFlag];
					if (aFrame->itsLocation[s] == ObjectsAtFaceCenters)
						[anEncoder setDepthBias:0.0f slopeScale:0.0f clamp:0.0f];
				}
				break;

			case ObjectsScattered:
				theScatter = (ScatterDraw){aFrame->itsNumPerTile[s], aFrame->itsDifferentPerTile[s], aFrame->itsPlacements[s], aFrame->itsFirst[s]};
				if (aFrame->itsMeshSets[s][0]->itsMeshes[0] != nil)
				{
					[self encodeTypicalSpaceWithEncoder:	anEncoder
												meshSet:	aFrame->itsMeshSets[s][0]
												 tiling:	aTilingBufferSet
											  spaceType:	md->itsSpaceType
										  alphaBlending:	false
													fog:	aFogFlag
												scatter:	&theScatter];
				}
				break;

			default:	//	ObjectsAtCellCenters
				[self encodeMeshWithEncoder:	anEncoder
									meshSet:	aFrame->itsMeshSets[s][0]
									 tiling:	aTilingBufferSet
								  spaceType:	md->itsSpaceType
						 drawBackHemisphere:	DrawsBackHemisphere(md)	//	version 6.2
							  alphaBlending:	false
										fog:	aFogFlag];
				break;
		}
	}

	//	Added December 2026 (version 6.3.9):  the opaque objects' steady dots, after all of the opaque
	//	meshes, whose depth they test without writing their own (see "The steady dots" in the .metal file).
	//	The same draws as the meshes', with -encodeTypicalSpaceWithEncoder:… drawing each level's dots
	//	in place of its mesh.  None in the spaces whose back hemisphere gets drawn, nor in the de Sitter
	//	view of a hyperbolic space, which have no dots.
	if ([self dotsAvailable]
	 && md->itsSpaceType != SpaceNone
	 && ! DrawsBackHemisphere(md)
	 && ! aFrame->itsDeSitterInstances)
	{
		itsDotPass = true;
		[anEncoder setTriangleFillMode:MTLTriangleFillModeFill];	//	version 6.3.10:  a dot is never a wireframe
		[anEncoder setDepthStencilState:[self transparentDepthStencilStateForSpace:md->itsSpaceType]];
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		{
			t = aFrame->itsKind[s];
			if ( ! aFrame->itsShown[s] || CenterpieceIsTransparent(t) || t == CenterpiecePointSource || KindIsStar(t)
			 || ! KindHasDots(t)
			 || aFrame->itsMeshSets[s][0] == nil
			 || aFrame->itsMeshSets[s][0]->itsMeshes[0] == nil )
				continue;

			[self setSlotPlacementForFrame:aFrame slot:s encoder:anEncoder];
			switch (aFrame->itsLocation[s])
			{
				case ObjectsAtFaceCenters:
				case ObjectsAtVertices:
					theInstances = (aFrame->itsLocation[s] == ObjectsAtFaceCenters ? aFaceTilingBufferSet : aVertexTilingBufferSet);
					if (theInstances->itsTotalNumTiles > 0)
					{
						if (aFrame->itsLocation[s] == ObjectsAtFaceCenters)
							[anEncoder setDepthBias:theDepthBias slopeScale:theSlopeBias clamp:0.0f];
						[self encodeTypicalSpaceWithEncoder:	anEncoder
													meshSet:	aFrame->itsMeshSets[s][0]
													 tiling:	theInstances
												  spaceType:	md->itsSpaceType
											  alphaBlending:	false
														fog:	aFogFlag
													scatter:	NULL];
						if (aFrame->itsLocation[s] == ObjectsAtFaceCenters)
							[anEncoder setDepthBias:0.0f slopeScale:0.0f clamp:0.0f];
					}
					break;

				case ObjectsScattered:
					theScatter = (ScatterDraw){aFrame->itsNumPerTile[s], aFrame->itsDifferentPerTile[s], aFrame->itsPlacements[s], aFrame->itsFirst[s]};
					[self encodeTypicalSpaceWithEncoder:	anEncoder
												meshSet:	aFrame->itsMeshSets[s][0]
												 tiling:	aTilingBufferSet
											  spaceType:	md->itsSpaceType
										  alphaBlending:	false
													fog:	aFogFlag
												scatter:	&theScatter];
					break;

				default:	//	ObjectsAtCellCenters
					[self encodeTypicalSpaceWithEncoder:	anEncoder
												meshSet:	aFrame->itsMeshSets[s][0]
												 tiling:	aTilingBufferSet
											  spaceType:	md->itsSpaceType
										  alphaBlending:	false
													fog:	aFogFlag
												scatter:	NULL];
					break;
			}
		}
		itsDotPass = false;
		[anEncoder setTriangleFillMode:(itsObjectLines ? MTLTriangleFillModeLines : MTLTriangleFillModeFill)];	//	version 6.3.10
		[anEncoder setDepthStencilState:[self depthStencilStateForSpace:md->itsSpaceType]];
	}

	//	partly transparent objects, which Weeks' code leaves out of the spaces
	//	that need their back hemisphere drawn (see -encodeFullSphereWithEncoder:…)
	if (DrawsBackHemisphere(md))	//	version 6.2:  not in the de Sitter view
	{
		[self clearSlotPlacementWithEncoder:anEncoder];	//	version 6.0.1
		itsObjectLines = false;	//	version 6.3.10
		[anEncoder setTriangleFillMode:MTLTriangleFillModeFill];
		return;
	}
	//	(Version 6.2:  in the de Sitter view of a hyperbolic space, each placement's own objects in
	//	MAX_BANDS bands of depth, the same bands for every placement, and every galaxy cluster in full.)
	for (b = (aFrame->itsDeSitterInstances ? MAX_BANDS : aTilingBufferSet->itsNumBands); b-- > 0; )
	{
		for (k = 0; k < BUFFER_LENGTH(theTransparentKinds); k++)
		{
			t = theTransparentKinds[k];
			for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			{
				if ( ! aFrame->itsShown[s] || aFrame->itsKind[s] != t )
					continue;

				[self setSlotPlacementForFrame:aFrame slot:s encoder:anEncoder];	//	version 6.0.1:  the luminosity
				[anEncoder setFragmentTexture:itsObjectTextures[t] atIndex:TextureIndexPrimary];
				theLevel = ((t == CenterpieceGalaxyCluster && ! aFrame->itsDeSitterInstances) ? aTilingBufferSet->itsClusterLevels[b] : 0);
				if (aFrame->itsLocation[s] == ObjectsAtFaceCenters)
					[anEncoder setDepthBias:theDepthBias slopeScale:theSlopeBias clamp:0.0f];

				for (p = 0; p < NumObjectParts(t); p++)
				{
					theMeshSet = aFrame->itsMeshSets[s][p];
					if (theMeshSet == nil || theLevel >= MAX_NUM_LOD_LEVELS)
						continue;

					if (aFrame->itsDeSitterInstances)	//	version 6.2:  the de Sitter view's objects (see above)
					{
						if (aFrame->itsDeSitterSets[s] != nil)
							[self encodeTransparentMesh:theMeshSet->itsMeshes[theLevel] withEncoder:anEncoder
								instances:aFrame->itsDeSitterSets[s] band:b scatter:NULL spaceType:md->itsSpaceType fog:aFogFlag];
						continue;
					}

					switch (aFrame->itsLocation[s])
					{
						case ObjectsAtFaceCenters:
							[self encodeTransparentMesh:theMeshSet->itsMeshes[theLevel] withEncoder:anEncoder
								instances:aFaceTilingBufferSet band:b scatter:NULL spaceType:md->itsSpaceType fog:aFogFlag];
							break;

						case ObjectsAtVertices:
							[self encodeTransparentMesh:theMeshSet->itsMeshes[theLevel] withEncoder:anEncoder
								instances:aVertexTilingBufferSet band:b scatter:NULL spaceType:md->itsSpaceType fog:aFogFlag];
							break;

						case ObjectsScattered:
							theScatter = (ScatterDraw){aFrame->itsNumPerTile[s], aFrame->itsDifferentPerTile[s], aFrame->itsPlacements[s], aFrame->itsFirst[s]};
							[self encodeTransparentMesh:theMeshSet->itsMeshes[theLevel] withEncoder:anEncoder
								instances:aTilingBufferSet band:b scatter:&theScatter spaceType:md->itsSpaceType fog:aFogFlag];
							break;

						default:	//	ObjectsAtCellCenters
							[self encodeTransparentMesh:theMeshSet->itsMeshes[theLevel] withEncoder:anEncoder
								instances:aTilingBufferSet band:b scatter:NULL spaceType:md->itsSpaceType fog:aFogFlag];
							break;
					}
				}

				if (aFrame->itsLocation[s] == ObjectsAtFaceCenters)
					[anEncoder setDepthBias:0.0f slopeScale:0.0f clamp:0.0f];
			}
		}
	}

	[anEncoder setDepthStencilState:[self depthStencilStateForSpace:md->itsSpaceType]];	//	version 6.3.1:  for the space
	itsObjectLines = false;	//	version 6.3.10:  the meshes are done
	[anEncoder setTriangleFillMode:MTLTriangleFillModeFill];

	//	Added November 2026 (version 6.0.1):  the point sources and the quasars' nuclei, last,
	//	so that a nucleus shows in front of its own halo.  (The partly transparent objects
	//	write no depth, so a distant nucleus shows through a nearer galaxy's glow too.)
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if ( ! aFrame->itsShown[s] || ! aFrame->itsPointsFlag[s] )
			continue;

		[self setSlotPlacementForFrame:aFrame slot:s encoder:anEncoder];
		if (aFrame->itsDeSitterInstances)	//	version 6.2:  one point for each object that the de Sitter view keeps
		{
			if (aFrame->itsDeSitterSets[s] != nil)
				[self encodePointsWithEncoder:	anEncoder
							  pointBuffer:	aFrame->itsPoints[s]
							   pointCount:	aFrame->itsNumPoints[s]
								   tiling:	aFrame->itsDeSitterSets[s]
						 differentPerTile:	false
									first:	0
								spaceType:	md->itsSpaceType
									  fog:	aFogFlag];
			continue;
		}
		[self encodePointsWithEncoder:	anEncoder
						  pointBuffer:	aFrame->itsPoints[s]
						   pointCount:	aFrame->itsNumPoints[s]
							   tiling:	(aFrame->itsLocation[s] == ObjectsAtVertices ?
											aVertexTilingBufferSet :
										 FacePointsAsInstances(aFrame, s) ?
											aFaceTilingBufferSet :	//	version 6.1:  each face object its own entry
											aTilingBufferSet)
					 differentPerTile:	(aFrame->itsLocation[s] == ObjectsScattered && aFrame->itsDifferentPerTile[s])
								first:	aFrame->itsFirst[s]
							spaceType:	md->itsSpaceType
								  fog:	aFogFlag];
	}
	[self clearSlotPlacementWithEncoder:anEncoder];
}

//	Added November 2026 (version 6.0.1):  the placement data for the draws of placement aSlot,
//	with its luminosity and its points' size and color, and back to none afterwards.
- (void)setSlotPlacementForFrame:	(ObjectFrameData *)aFrame
							slot:	(unsigned int)aSlot
						 encoder:	(id<MTLRenderCommandEncoder>)anEncoder
{
	itsSlotPlacement = (ObjectPlacementData){0, 0, 0, aFrame->itsLuminosity[aSlot], aFrame->itsPointSizePx[aSlot],
						{aFrame->itsPointColor[aSlot][0], aFrame->itsPointColor[aSlot][1], aFrame->itsPointColor[aSlot][2]},
						0, 1 + aSlot,	//	version 6.1:  the row (see TileShowsObject())
						(aFrame->itsVariety[aSlot] != nil ? aFrame->itsVarietyMode[aSlot] : GPU_VARIETY_NONE),	//	version 6.1
						SpikesOfKind(aFrame->itsKind[aSlot]),	//	version 6.1, step 8:  a star's spikes
						aFrame->itsDeSitterFlags				//	version 6.2:  the de Sitter view (see ObjectFrameData)
						  | GPU_PLACEMENT_OBJECTS,				//	version 6.3.9:  a placement's objects, in every view
						{0.0f}, 0.0f, GPU_DOT_LIGHT_NONE, 0, 0, 0,	//	version 6.3.9:  the dots' fields, set below and by each draw
						GPU_FADE_NONE, aFrame->itsFadeRadius[aSlot]};	//	version 6.3.10:  each draw sets its mesh's fade
	//	Added December 2026 (version 6.3.9):  the objects' own axes and radius for their steady dots;
	//	each draw adds its mesh's light model (see -encodeTypicalSpaceWithEncoder:… and -encodeTransparentMesh:…).
	memcpy(itsSlotPlacement.itsDotFrame, aFrame->itsDotFrame[aSlot], sizeof(itsSlotPlacement.itsDotFrame));
	itsSlotPlacement.itsDotRadius = aFrame->itsDotRadius[aSlot];
	itsFillApplies = true;	//	version 6.1:  an empty tile shows none of these (see -bindFillsForTiling:…)
	//	Version 6.3.12:  a row of several per tile scattered in the tiles may stop at the frame budget's depth.
	itsDenseDraw	= (IsSeveralSlot((ObjectSlot) aSlot)
					&& aFrame->itsLocation[aSlot] == ObjectsScattered
					&& ! aFrame->itsDeSitterInstances);
	itsDenseRow		= (itsDenseDraw ? aSlot - ObjectSlotSeveral : 0);
	[anEncoder setVertexBytes:&itsSlotPlacement length:sizeof(itsSlotPlacement) atIndex:BufferIndexPlacementData];
	if (itsSlotPlacement.itsVarietyMode != GPU_VARIETY_NONE)	//	version 6.1:  the row's entries
		[anEncoder setVertexBuffer:aFrame->itsVariety[aSlot] offset:0 atIndex:BufferIndexVariety];
}

- (void)clearSlotPlacementWithEncoder:(id<MTLRenderCommandEncoder>)anEncoder
{
	itsSlotPlacement = (ObjectPlacementData){0, 0, 0, 0.0f, 0.0f, {0.0f, 0.0f, 0.0f}, 0, 0, GPU_VARIETY_NONE, GPU_SPIKES_NONE, 0, {0.0f}, 0.0f, GPU_DOT_LIGHT_NONE, 0, 0, 0, GPU_FADE_NONE, 0.0f};	//	version 6.2:  and the de Sitter view's field (version 6.3.9:  and the dots')
	itsFillApplies = false;	//	version 6.1
	itsDenseDraw = false;	//	version 6.3.12
	itsDenseRow = 0;
	[anEncoder setVertexBytes:&itsSlotPlacement length:sizeof(itsSlotPlacement) atIndex:BufferIndexPlacementData];
}

//	Added November 2026 (version 5):  one band of a partly transparent object's images.
- (void)encodeTransparentMesh:	(Mesh *)aMesh
				  withEncoder:	(id<MTLRenderCommandEncoder>)anEncoder
					instances:	(TilingBufferSet *)anInstanceSet	//	the tiles, or the vertex objects
						 band:	(unsigned int)aBand
					  scatter:	(const ScatterDraw *)aScatter		//	may be NULL
					spaceType:	(SpaceType)aSpaceType
						  fog:	(bool)aFogFlag
{
	unsigned int				theTotal,
								theFirst,
								theLast,
								thePerTile;
	id<MTLRenderPipelineState>	thePipelineState;
	ObjectPlacementData			thePlacementData;
	bool						theFillFlag;	//	added December 2026 (version 6.1)
	bool						theScatterFlag,	//	added December 2026 (version 6.3.9) from here on
								theDotsFlag,
								theDotSeedsFlag,
								theFadeFlag;	//	added December 2026 (version 6.3.10)
	Mesh						*theDotMesh;
	bool						theDenseFlag,	//	added December 2026 (version 6.3.12)
								theWideFlag,
								theWideMissing	= false;

	if (aMesh == nil
	 || aMesh->itsNumFacets == 0
	 || aBand >= anInstanceSet->itsNumBands
	 || anInstanceSet->itsFullBackToFrontTilingBuffer == nil)
	{
		return;
	}

	theTotal	= anInstanceSet->itsTotalNumTiles;
	theFirst	= anInstanceSet->itsBandEdges[aBand];
	theLast		= anInstanceSet->itsBandEdges[aBand + 1];
	if (theLast > theTotal)
		theLast = theTotal;
	//	Added December 2026 (version 6.3.12):  a row of several per tile stops at the frame budget's depth,
	//	in the nearest itsDenseCut.itsNumTiles tiles, and reads its numbers in full where it needs them.
	theDenseFlag	= (aScatter != NULL && aScatter->itsCount > 0 && [self denseDrawInTiling:anInstanceSet]);
	theWideFlag		= (theDenseFlag && [self wideFillsInTiling:anInstanceSet missing:&theWideMissing]);
	if (theDenseFlag && theLast > anInstanceSet->itsDenseCut.itsNumTiles)
		theLast = anInstanceSet->itsDenseCut.itsNumTiles;
	if (theFirst >= theLast)
		return;
	if (theWideFlag && theWideMissing)
		return;

	thePerTile = 1;
	if (aScatter != NULL && aScatter->itsCount > 0)
	{
		if (aScatter->itsDifferentPerTile && anInstanceSet->itsFullSeedBuffer == nil)
			return;
		thePerTile = aScatter->itsCount;
	}
	if (VarietyNeedsSeeds(itsSlotPlacement.itsVarietyMode) && anInstanceSet->itsFullSeedBuffer == nil)	//	version 6.1
		return;

	//	The pipeline:  the elliptical galaxy's, for the glows, or the blended one.
	if (aMesh->itsEllipticalFlag)
	{
		if ( ! aFogFlag )
			thePipelineState = itsEllipticalPipelineStateNoFog;
		else
		switch (aSpaceType)
		{
			case SpaceSpherical:	thePipelineState = itsEllipticalPipelineStateSphericalFog;	break;
			case SpaceHyperbolic:	thePipelineState = itsEllipticalPipelineStateHyperbolicFog;	break;
			default:				thePipelineState = itsEllipticalPipelineStateEuclideanFog;	break;
		}
	}
	else
	{
		if ( ! aFogFlag )
			thePipelineState = itsRenderPipelineStateNoFogBoxFullBlended;
		else
		switch (aSpaceType)
		{
			case SpaceSpherical:	thePipelineState = itsRenderPipelineStateSphericalFogBoxFullBlended;	break;
			case SpaceHyperbolic:	thePipelineState = itsRenderPipelineStateHyperbolicFogBoxFullBlended;	break;
			default:				thePipelineState = itsRenderPipelineStateEuclideanFogBoxFullBlended;	break;
		}
	}
	if (thePipelineState == nil)
		return;

	[anEncoder setRenderPipelineState:thePipelineState];
	//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's own pipelines.
	if (aMesh->itsIrregularFlag)
	{
		if ( ! aFogFlag )
			thePipelineState = itsIrregularPipelineStateNoFog;
		else
		switch (aSpaceType)
		{
			case SpaceSpherical:	thePipelineState = itsIrregularPipelineStateSphericalFog;	break;
			case SpaceHyperbolic:	thePipelineState = itsIrregularPipelineStateHyperbolicFog;	break;
			default:				thePipelineState = itsIrregularPipelineStateEuclideanFog;	break;
		}
		if (thePipelineState == nil)
			return;
		[anEncoder setRenderPipelineState:thePipelineState];
	}
	[anEncoder setDepthStencilState:((aMesh->itsEllipticalFlag || aMesh->itsNoDepthWriteFlag) ?
										[self transparentDepthStencilStateForSpace:aSpaceType] :
										[self depthStencilStateForSpace:aSpaceType])];	//	version 6.3.1:  for the space
	[anEncoder setCullMode:MTLCullModeNone];				//	the transparent content is 2-sided
	[anEncoder setFrontFacingWinding:MTLWindingClockwise];	//	unnecessary but harmless
	[anEncoder setVertexBuffer:aMesh->itsVertexBuffer offset:0 atIndex:BufferIndexVertexAttributes];

	//	The band's instances [theFirst, theLast), counted front to back,
	//	are [theTotal - theLast, theTotal - theFirst) in the back-to-front buffer.
	[anEncoder setVertexBuffer:	anInstanceSet->itsFullBackToFrontTilingBuffer
						offset:	(theTotal - theLast) * sizeof(simd_float4x4)
					   atIndex:	BufferIndexTilingGroup];
	//	(Version 6.3.12:  the numbers in full hold only the nearest itsDenseCut.itsNumTiles tiles, far to near.)
	if (theWideFlag)
		theFillFlag = [self bindFillsForTiling:anInstanceSet buffer:anInstanceSet->itsFullWideFillBuffers[itsDenseRow]
							from:(anInstanceSet->itsDenseCut.itsNumTiles - theLast) encoder:anEncoder];
	else
		theFillFlag = [self bindFillsForTiling:anInstanceSet buffer:anInstanceSet->itsFullFillBuffer
							from:(theTotal - theLast) encoder:anEncoder];	//	version 6.1

	//	The placement data:  the placement's (version 6.0.1:  with the luminosity), with the objects
	//	per tile when they're scattered, the fill flag (version 6.1), and the mesh's light model
	//	for its steady dots (version 6.3.9:  see "The steady dots" in the .metal file), with the tiles'
	//	own seeds where they're written, which let the dots leave out the faint ones' share
	//	by their fixed chance (see DotRandom()).
	theScatterFlag	= (aScatter != NULL && aScatter->itsCount > 0);
	theDotsFlag		= ([self dotsAvailable] && aMesh->itsDotLight != GPU_DOT_LIGHT_NONE
					&& ! ((itsSlotPlacement.itsDeSitter & GPU_DE_SITTER_PROPER_SIZE) != 0 && aSpaceType == SpaceHyperbolic));	//	none for the de Sitter view's own objects
	theDotSeedsFlag	= (theDotsFlag && anInstanceSet->itsTileSeedsFlag && anInstanceSet->itsFullSeedBuffer != nil);
	theFadeFlag		= (aMesh->itsFadeMode != GPU_FADE_NONE);	//	version 6.3.10:  see "Objects you are inside" in the .metal file
	thePlacementData = itsSlotPlacement;
	if (theScatterFlag)
	{
		thePlacementData.itsCount				= aScatter->itsCount;
		thePlacementData.itsDifferentPerTile	= (aScatter->itsDifferentPerTile ? 1 : 0);
		thePlacementData.itsFirst				= aScatter->itsFirst;
	}
	thePlacementData.itsFillFlags = (theFillFlag ? (theWideFlag ? 1u | GPU_TILE_FILL_WIDE : 1u) : 0u);	//	version 6.3.12:  wide
	if (theDotsFlag)
	{
		thePlacementData.itsDotLight	= aMesh->itsDotLight;
		thePlacementData.itsDotFirst	= aMesh->itsDotFirst;
		thePlacementData.itsDotCount	= aMesh->itsDotCount;
		thePlacementData.itsDotSeeds	= (theDotSeedsFlag ? 1 : 0);
	}
	if (theFadeFlag)	//	version 6.3.10:  the mesh's fade, and for a mesh of squares the mesh itself
	{
		thePlacementData.itsFadeMode = aMesh->itsFadeMode;
		if (aMesh->itsFadeMode == GPU_FADE_SQUARES)
			[anEncoder setVertexBuffer:aMesh->itsVertexBuffer offset:0 atIndex:BufferIndexMeshVertices];
	}
	if (theScatterFlag || theFillFlag || theDotsFlag || theFadeFlag)
		[anEncoder setVertexBytes:&thePlacementData length:sizeof(thePlacementData) atIndex:BufferIndexPlacementData];
	if (theScatterFlag)
	{
		[anEncoder setVertexBuffer:aScatter->itsPlacements offset:0 atIndex:BufferIndexPlacements];
		if (aScatter->itsDifferentPerTile)
			[anEncoder setVertexBuffer:	anInstanceSet->itsFullSeedBuffer
								offset:	(theTotal - theLast) * sizeof(uint32_t)
							   atIndex:	BufferIndexTileSeeds];
	}
	if (VarietyNeedsSeeds(itsSlotPlacement.itsVarietyMode)	//	version 6.1:  the objects' entries come from the seeds
	 || theDotSeedsFlag)									//	version 6.3.9:  or the dots' chances
		[anEncoder setVertexBuffer:	anInstanceSet->itsFullSeedBuffer
							offset:	(theTotal - theLast) * sizeof(uint32_t)
						   atIndex:	BufferIndexTileSeeds];

	[anEncoder	drawIndexedPrimitives:	MTLPrimitiveTypeTriangle
				indexCount:				3 * aMesh->itsNumFacets
				indexType:				MTLIndexTypeUInt16
				indexBuffer:			aMesh->itsIndexBuffer
				indexBufferOffset:		0
				instanceCount:			(theLast - theFirst) * thePerTile];

	//	Added December 2026 (version 6.3.9):  the images' steady dots, right after the images, so that
	//	the bands stay back to front:  the dot quad for a flat galaxy, each glow's own 16-gon for the glows.
	//	They test the depth without writing it, and add their light (see "The steady dots" in the .metal file).
	if (theDotsFlag)
	{
		theDotMesh			= (aMesh->itsDotLight == GPU_DOT_LIGHT_GLOWS ? aMesh : itsDotQuadMesh);
		thePipelineState	= [self dotPipelineStateForSpace:aSpaceType fog:aFogFlag];
		if (thePipelineState != nil && theDotMesh->itsNumFacets > 0)
		{
			[anEncoder setRenderPipelineState:thePipelineState];
			[anEncoder setDepthStencilState:[self transparentDepthStencilStateForSpace:aSpaceType]];
			[anEncoder setVertexBuffer:theDotMesh->itsVertexBuffer offset:0 atIndex:BufferIndexVertexAttributes];
			[anEncoder setTriangleFillMode:MTLTriangleFillModeFill];	//	version 6.3.10:  a dot is never a wireframe
			[anEncoder	drawIndexedPrimitives:	MTLPrimitiveTypeTriangle
						indexCount:				3 * theDotMesh->itsNumFacets
						indexType:				MTLIndexTypeUInt16
						indexBuffer:			theDotMesh->itsIndexBuffer
						indexBufferOffset:		0
						instanceCount:			(theLast - theFirst) * thePerTile];
			if (itsObjectLines)
				[anEncoder setTriangleFillMode:MTLTriangleFillModeLines];
		}
	}

	if (theScatterFlag || theFillFlag || theDotsFlag || theFadeFlag)
	{
		thePlacementData = itsSlotPlacement;	//	version 6.0.1:  back to one object per instance (version 6.1:  and no fill;  version 6.3.9:  and no dots)
		[anEncoder setVertexBytes:&thePlacementData length:sizeof(thePlacementData) atIndex:BufferIndexPlacementData];
	}
}

- (void)encodeMeshWithEncoder:	(id<MTLRenderCommandEncoder>)aRenderEncoder
					  meshSet:	(MeshSet *)aMeshSet
					   tiling:	(TilingBufferSet *)aTilingBufferSet
					spaceType:	(SpaceType)aSpaceType
		   drawBackHemisphere:	(bool)aDrawBackHemisphereFlag
				alphaBlending:	(bool)anAlphaBlendingFlag
						  fog:	(bool)aFogFlag
{
	if (aSpaceType == SpaceNone)
		return;
	
	if (aMeshSet->itsMeshes[0] == nil)	//	MeshSet is empty?
		return;

	if (aDrawBackHemisphereFlag)	//	3-sphere or odd-order lens space?
	{
		[self   encodeFullSphereWithEncoder:	aRenderEncoder
									meshSet:	aMeshSet
									 tiling:	aTilingBufferSet
								  spaceType:	aSpaceType
							  alphaBlending:	anAlphaBlendingFlag
										fog:	aFogFlag];
	}
	else							//	typical space
	{
		[self encodeTypicalSpaceWithEncoder:	aRenderEncoder
									meshSet:	aMeshSet
									 tiling:	aTilingBufferSet
								  spaceType:	aSpaceType
							  alphaBlending:	anAlphaBlendingFlag
										fog:	aFogFlag
									scatter:	NULL];
	}
}

- (void)encodeFullSphereWithEncoder:	(id<MTLRenderCommandEncoder>)aRenderEncoder
							meshSet:	(MeshSet *)aMeshSet
							 tiling:	(TilingBufferSet *)aTilingBufferSet
						  spaceType:	(SpaceType)aSpaceType
					  alphaBlending:	(bool)anAlphaBlendingFlag
								fog:	(bool)aFogFlag
{
	Mesh						*theMesh;
	id<MTLRenderPipelineState>	thePipelineStateBoxFront	= nil,
								thePipelineStateBoxBack		= nil;
	bool						theFillFlag;	//	added December 2026 (version 6.1)
	
	GEOMETRY_GAMES_ASSERT(aSpaceType == SpaceSpherical, "expected spherical space");
	
	//	Curved Space does not currently support partially transparent content
	//	in spaces that require back-hemisphere rendering (namely the 3-sphere
	//	and odd-order lens spaces).  See comments accompanying the declaration
	//	of itsInvertedTilingBuffer in TilingBufferSet.
	if (anAlphaBlendingFlag)
		return;
	
	//	As explained in -encodeTypicalSpaceWithEncoder: below,
	//	spherical spaces look best when we use the finest mesh
	//	for the whole tiling.
	theMesh = aMeshSet->itsMeshes[0];

	//	We'll draw each mesh twice, once for the back hemisphere
	//	and once for the front hemisphere.
	if (theMesh->itsCubeMapFlag)
	{
		if (aFogFlag)
		{
			thePipelineStateBoxFront	= itsRenderPipelineStateSphericalFogBoxFrontCubeMap;
			thePipelineStateBoxBack		= itsRenderPipelineStateSphericalFogBoxBackCubeMap;
		}
		else	//	! aFogFlag
		{
			thePipelineStateBoxFront	= itsRenderPipelineStateNoFogBoxFrontCubeMap;
			thePipelineStateBoxBack		= itsRenderPipelineStateNoFogBoxBackCubeMap;
		}
	}
	else	//	traditional texture
	{
		if (aFogFlag)
		{
			thePipelineStateBoxFront	= itsRenderPipelineStateSphericalFogBoxFront;
			thePipelineStateBoxBack		= itsRenderPipelineStateSphericalFogBoxBack;
		}
		else	//	! aFogFlag
		{
			thePipelineStateBoxFront	= itsRenderPipelineStateNoFogBoxFront;
			thePipelineStateBoxBack		= itsRenderPipelineStateNoFogBoxBack;
		}
	}

	[aRenderEncoder
		setVertexBuffer:theMesh->itsVertexBuffer
		offset:0
		atIndex:BufferIndexVertexAttributes];

	//	All spherical spaces are orientable, so the front-face winding
	//	is always the same.  Following Metal conventions, we set it to clockwise.
	[aRenderEncoder setCullMode:MTLCullModeBack];
	[aRenderEncoder setFrontFacingWinding:MTLWindingClockwise];

	//	Added December 2026 (version 6.1):  an object's images in the empty tiles are left out.
	theFillFlag = [self bindFillsForTiling:aTilingBufferSet buffer:aTilingBufferSet->itsInvertedFillBuffer
						from:0 encoder:aRenderEncoder];
	if (theFillFlag)
		[self setPlacementData:itsSlotPlacement fillFlag:true encoder:aRenderEncoder];

	//	back hemisphere
	[aRenderEncoder setRenderPipelineState:thePipelineStateBoxBack];
	[aRenderEncoder setVertexBuffer:aTilingBufferSet->itsInvertedTilingBuffer
						offset:0
						atIndex:BufferIndexTilingGroup];
	[aRenderEncoder	drawIndexedPrimitives:	MTLPrimitiveTypeTriangle
					indexCount:				3 * theMesh->itsNumFacets
					indexType:				MTLIndexTypeUInt16
					indexBuffer:			theMesh->itsIndexBuffer
					indexBufferOffset:		0
					instanceCount:			aTilingBufferSet->itsNumInvertedTiles];

	//	front hemisphere
	if (theFillFlag)	//	version 6.1
		[self bindFillsForTiling:aTilingBufferSet buffer:aTilingBufferSet->itsFullFillBuffer from:0 encoder:aRenderEncoder];
	[aRenderEncoder setRenderPipelineState:thePipelineStateBoxFront];
	[aRenderEncoder setVertexBuffer:aTilingBufferSet->itsFullBackToFrontTilingBuffer
						offset:0
						atIndex:BufferIndexTilingGroup];
	[aRenderEncoder	drawIndexedPrimitives:	MTLPrimitiveTypeTriangle
					indexCount:				3 * theMesh->itsNumFacets
					indexType:				MTLIndexTypeUInt16
					indexBuffer:			theMesh->itsIndexBuffer
					indexBufferOffset:		0
					instanceCount:			aTilingBufferSet->itsTotalNumTiles];

	if (theFillFlag)	//	version 6.1
		[self setPlacementData:itsSlotPlacement fillFlag:false encoder:aRenderEncoder];
}

- (void)encodeTypicalSpaceWithEncoder:	(id<MTLRenderCommandEncoder>)aRenderEncoder
							  meshSet:	(MeshSet *)aMeshSet
							   tiling:	(TilingBufferSet *)aTilingBufferSet
							spaceType:	(SpaceType)aSpaceType
						alphaBlending:	(bool)anAlphaBlendingFlag
								  fog:	(bool)aFogFlag
							  scatter:	(const ScatterDraw *)aScatter	//	added November 2026 (version 5); may be NULL
{
	unsigned int				thePerTile;			//	added November 2026 (version 5)
	bool						theVarietySeedsFlag	= false;	//	added December 2026 (version 6.1)
	ObjectPlacementData			thePlacementData	= itsSlotPlacement;	//	(several objects a tile change it below)
	bool						theFillFlag;		//	added December 2026 (version 6.1)
	ObjectPlacementData			theLevelPlacement;	//	added December 2026 (version 6.3.9) from here on
	bool						theDotSeedsFlag,
								theDotFieldsSent;
	Mesh						*theDrawnMesh;
	unsigned int				theNumLevelsOfDetail;
	id<MTLRenderPipelineState>	thePipelineState	= nil;
	unsigned int				thePlainLevelCutoffs[MAX_NUM_LOD_LEVELS + 1],
								theReflectedLevelCutoffs[MAX_NUM_LOD_LEVELS + 1],
								theLevel;
	Mesh						*theMesh;
	unsigned int				theNumPlainInstances,
								theNumReflectedInstances;
	bool						theDenseFlag,		//	added December 2026 (version 6.3.12)
								theWideFlag,
								theWideMissing	= false;

#if (MAX_NUM_LOD_LEVELS != 4)
#error The code below assumes the maximum number of levels-of-detail is exactly 4 .
#endif
	//	After how many instances should we drop to the next lower level-of-detail?
	//	With the current values,
	//
	//		instance    0        gets rendered with mesh 0
	//		instances   1 -  63  get  rendered with mesh 1
	//		instances  64 - 255  get  rendered with mesh 2
	//		instances 256 -      get  rendered with mesh 3
	//
	//	Modified November 2026 (version 3):  a narrow field of view (itsNarrowView)
	//	gets the higher levels of detail, as Figure 16.3 does.
	const unsigned int	theNarrowLevelCutoffs[MAX_NUM_LOD_LEVELS + 1] = {0, 32, 256, 4024, UINT_MAX};
#if (defined(MAKE_SCREENSHOTS) || SHAPE_OF_SPACE_CH_16 == 3)
	//	In The Shape of Space 3rd edition, Figure 16.3 uses a narrow field of view,
	//	so let's draw higher level-of-detail images of the Earth.
	//	And let's also just higher level-of-detail images for screenshots.
	const unsigned int	theWideLevelCutoffs[MAX_NUM_LOD_LEVELS + 1] = {0, 32, 256, 4024, UINT_MAX};
#else
	const unsigned int	theWideLevelCutoffs[MAX_NUM_LOD_LEVELS + 1] = {0, 1, 64, 256, UINT_MAX};
#endif
	const unsigned int	*theLevelCutoffs = (itsNarrowView ? theNarrowLevelCutoffs : theWideLevelCutoffs);
	
	
	//	How many levels of detail does aMeshSet contain?
	theNumLevelsOfDetail = GetNumLevelsOfDetail(aMeshSet);

	switch (aSpaceType)
	{
		case SpaceSpherical:

			//	For spherical spaces, use the best level of detail for the whole tiling,
			//	because the number of cells is typically not too large, and
			//	the spinning Earths near the antipodal point appear large
			//	and require best quality.
			for (theLevel = 0; theLevel <= theNumLevelsOfDetail; theLevel++)
			{
				thePlainLevelCutoffs[theLevel]		= (theLevel == 0 ? 0 : UINT_MAX);
				
				//	Spherical manifolds never have reflected tiles, but
				//	spherical orbfolds -- for example a mirrored lens -- may have them.
				theReflectedLevelCutoffs[theLevel]	= (theLevel == 0 ? 0 : UINT_MAX);
			}

			break;
		
		case SpaceFlat:
		case SpaceHyperbolic:

			//	Either all the tiles will be plain (not reflected)...
			if (aTilingBufferSet->itsNumReflectedTiles == 0)
			{
				for (theLevel = 0; theLevel <= theNumLevelsOfDetail; theLevel++)
				{
					thePlainLevelCutoffs[theLevel]		= theLevelCutoffs[theLevel];
					theReflectedLevelCutoffs[theLevel]	= 0;
				}
			}
			else	//	... or they'll be roughly half plain and half reflected.
			{
				//	Split the number of instances at each level
				//	between the plain tiles and the reflected ones.
				for (theLevel = 0; theLevel <= theNumLevelsOfDetail; theLevel++)
				{
					thePlainLevelCutoffs[theLevel]		= (theLevelCutoffs[theLevel] < UINT_MAX ?
															(theLevelCutoffs[theLevel] + 1) / 2 :	//	add +1 so integer division rounds up
															UINT_MAX );
					theReflectedLevelCutoffs[theLevel]	= thePlainLevelCutoffs[theLevel];
				}
			}
			
			break;
		
		case SpaceNone:
			GEOMETRY_GAMES_ABORT("The caller should have already excluded SpaceNone");
	}
	
	//	Added December 2026 (version 6.2):  in the de Sitter view of a hyperbolic space the instances
	//	are a placement's objects (see -writeDeSitterObjectsIntoFrame:…).  There an object never looks
	//	smaller than its own size in radians, however far it is, and the objects are few,
	//	so every one gets the finest mesh, as in a spherical space.
	if ((itsSlotPlacement.itsDeSitter & GPU_DE_SITTER_PROPER_SIZE) != 0	//	version 6.3.9:  the view's flag alone, since every
	 && aSpaceType == SpaceHyperbolic)										//		placement's draw now sets GPU_PLACEMENT_OBJECTS too
	{
		for (theLevel = 0; theLevel <= theNumLevelsOfDetail; theLevel++)
		{
			thePlainLevelCutoffs[theLevel]		= (theLevel == 0 ? 0 : UINT_MAX);
			theReflectedLevelCutoffs[theLevel]	= (theLevel == 0 ? 0 : UINT_MAX);
		}
	}

	//	Limit the level cutoffs to the number of tiles actually present.
	for (theLevel = 0; theLevel <= theNumLevelsOfDetail; theLevel++)
	{
		if (thePlainLevelCutoffs[theLevel]     > aTilingBufferSet->itsNumPlainTiles)
			thePlainLevelCutoffs[theLevel]     = aTilingBufferSet->itsNumPlainTiles;
		if (theReflectedLevelCutoffs[theLevel] > aTilingBufferSet->itsNumReflectedTiles)
			theReflectedLevelCutoffs[theLevel] = aTilingBufferSet->itsNumReflectedTiles;
	}
	
	//	The last available level-of-detail should handle all remaining tiles.
	thePlainLevelCutoffs[theNumLevelsOfDetail]		= aTilingBufferSet->itsNumPlainTiles;
	theReflectedLevelCutoffs[theNumLevelsOfDetail]	= aTilingBufferSet->itsNumReflectedTiles;

	//	Added December 2026 (version 6.3.12):  a row of several per tile stops at the frame budget's depth,
	//	in the nearest plain and reflected tiles that the cut lets show it (see -writeDenseCutIntoBufferSet:…),
	//	and reads its numbers in full where a fill word can't hold them;  without them it's left out.
	theDenseFlag	= (aScatter != NULL && aScatter->itsCount > 0 && [self denseDrawInTiling:aTilingBufferSet]);
	theWideFlag		= (theDenseFlag && [self wideFillsInTiling:aTilingBufferSet missing:&theWideMissing]);
	if (theWideFlag && theWideMissing)
		return;
	if (theDenseFlag)
	{
		for (theLevel = 0; theLevel <= theNumLevelsOfDetail; theLevel++)
		{
			if (thePlainLevelCutoffs[theLevel]     > aTilingBufferSet->itsDenseCut.itsNumPlainTiles)
				thePlainLevelCutoffs[theLevel]     = aTilingBufferSet->itsDenseCut.itsNumPlainTiles;
			if (theReflectedLevelCutoffs[theLevel] > aTilingBufferSet->itsDenseCut.itsNumReflectedTiles)
				theReflectedLevelCutoffs[theLevel] = aTilingBufferSet->itsDenseCut.itsNumReflectedTiles;
		}
	}

	if (aFogFlag)
	{
		//	The same GPU vertex function would work for all three geometries
		//	(spherical, Euclidean and hyperbolic), except that
		//	it uses a different fog formula in each case.
		switch (aSpaceType)
		{
			case SpaceSpherical:
				if (anAlphaBlendingFlag)
					thePipelineState = itsRenderPipelineStateSphericalFogBoxFullBlended;
				else
				if (aMeshSet->itsMeshes[0]->itsCubeMapFlag)
					thePipelineState = itsRenderPipelineStateSphericalFogBoxFullCubeMap;
				else
					thePipelineState = itsRenderPipelineStateSphericalFogBoxFull;
				break;
			
			case SpaceFlat:
				if (anAlphaBlendingFlag)
					thePipelineState = itsRenderPipelineStateEuclideanFogBoxFullBlended;
				else
				if (aMeshSet->itsMeshes[0]->itsCubeMapFlag)
					thePipelineState = itsRenderPipelineStateEuclideanFogBoxFullCubeMap;
				else
					thePipelineState = itsRenderPipelineStateEuclideanFogBoxFull;
				break;
				
			case SpaceHyperbolic:
				if (anAlphaBlendingFlag)
					thePipelineState = itsRenderPipelineStateHyperbolicFogBoxFullBlended;
				else
				if (aMeshSet->itsMeshes[0]->itsCubeMapFlag)
					thePipelineState = itsRenderPipelineStateHyperbolicFogBoxFullCubeMap;
				else
					thePipelineState = itsRenderPipelineStateHyperbolicFogBoxFull;
				break;
				
			case SpaceNone:	//	should never occur
				thePipelineState = itsRenderPipelineStateEuclideanFogBoxFull;
				break;
		}
	}
	else	//	! aFogFlag
	{
		if (anAlphaBlendingFlag)
			thePipelineState = itsRenderPipelineStateNoFogBoxFullBlended;
		else
		if (aMeshSet->itsMeshes[0]->itsCubeMapFlag)
			thePipelineState = itsRenderPipelineStateNoFogBoxFullCubeMap;
		else
			thePipelineState = itsRenderPipelineStateNoFogBoxFull;
	}
	//	Added November 2026 (version 4):  the elliptical galaxy has its own pipelines,
	//	which exist only with the version 3 GPU functions or later.
	//	Added December 2026 (version 6.1, step 8):  the irregular galaxy has its own pipelines too.
	if (anAlphaBlendingFlag && aMeshSet->itsMeshes[0]->itsIrregularFlag)
	{
		if ( ! aFogFlag )
			thePipelineState = itsIrregularPipelineStateNoFog;
		else
		switch (aSpaceType)
		{
			case SpaceSpherical:	thePipelineState = itsIrregularPipelineStateSphericalFog;	break;
			case SpaceHyperbolic:	thePipelineState = itsIrregularPipelineStateHyperbolicFog;	break;
			default:				thePipelineState = itsIrregularPipelineStateEuclideanFog;	break;
		}
	}
	if (anAlphaBlendingFlag && aMeshSet->itsMeshes[0]->itsEllipticalFlag)
	{
		if ( ! aFogFlag )
			thePipelineState = itsEllipticalPipelineStateNoFog;
		else
		switch (aSpaceType)
		{
			case SpaceSpherical:	thePipelineState = itsEllipticalPipelineStateSphericalFog;	break;
			case SpaceHyperbolic:	thePipelineState = itsEllipticalPipelineStateHyperbolicFog;	break;
			default:				thePipelineState = itsEllipticalPipelineStateEuclideanFog;	break;
		}
		if (thePipelineState == nil)
			return;
	}
	//	Added December 2026 (version 6.3.9):  the opaque objects' steady dots (see -encodeObjectsWithEncoder:…).
	if (itsDotPass)
	{
		if (anAlphaBlendingFlag)
			return;
		thePipelineState = [self dotPipelineStateForSpace:aSpaceType fog:aFogFlag];
		if (thePipelineState == nil)
			return;
	}
	[aRenderEncoder setRenderPipelineState:thePipelineState];


	if (anAlphaBlendingFlag)
	{
		//	Curved Spaces' partially transparent content (namely the galaxy)
		//	uses only one level-of-detail, so there's no need for a loop
		//	like in the opaque case below.
		theMesh = aMeshSet->itsMeshes[0];
		[aRenderEncoder setVertexBuffer:theMesh->itsVertexBuffer
							offset:0
							atIndex:BufferIndexVertexAttributes];
		
		//	Curved Spaces' partially transparent content (namely the galaxy)
		//	is 2-sided, so we can disable backface culling.
		[aRenderEncoder setCullMode:MTLCullModeNone];
		[aRenderEncoder setFrontFacingWinding:MTLWindingClockwise];	//	unnecessary but harmless

		//	Draw the instances back-to-front, so more distant instances
		//	appear underneath nearer ones.
		//
		//		Note:  We must draw the plain and reflected instances
		//		all together, in a single back-to-front pass,
		//		to get the transparency right.
		//		All instances will get drawn correctly
		//		because we disabled backface culling.
		//
		[aRenderEncoder setVertexBuffer:aTilingBufferSet->itsFullBackToFrontTilingBuffer
							offset:0
							atIndex:BufferIndexTilingGroup];

		//	Added December 2026 (version 6.1):  the empty tiles' objects left out.
		theFillFlag = [self bindFillsForTiling:aTilingBufferSet buffer:aTilingBufferSet->itsFullFillBuffer
							from:0 encoder:aRenderEncoder];
		if (theFillFlag)
			[self setPlacementData:itsSlotPlacement fillFlag:true encoder:aRenderEncoder];
		if (VarietyNeedsSeeds(itsSlotPlacement.itsVarietyMode))	//	version 6.1:  the variety's entries
		{
			if (aTilingBufferSet->itsFullSeedBuffer == nil)
				return;
			[aRenderEncoder setVertexBuffer:aTilingBufferSet->itsFullSeedBuffer offset:0 atIndex:BufferIndexTileSeeds];
		}

		[aRenderEncoder	drawIndexedPrimitives:	MTLPrimitiveTypeTriangle
						indexCount:				3 * theMesh->itsNumFacets
						indexType:				MTLIndexTypeUInt16
						indexBuffer:			theMesh->itsIndexBuffer
						indexBufferOffset:		0
#if (defined(PREPARE_FOR_SCREENSHOT) || defined(MAKE_SCREENSHOTS) || defined(HIGH_RESOLUTION_SCREENSHOT) || (SHAPE_OF_SPACE_CH_16 == 6))
	//	Omit the two nearest images of the galaxy, to avoid obscuring the view.
	//	Somehow it seems that the second image is the one causing the problem
	//	(the most central image is probably behind the observer), which is
	//	why we must omit two images instead of only one.
						instanceCount:			aTilingBufferSet->itsTotalNumTiles - 2];
//	NOT NEEDED:
//		//	omit both the nearest image and the farthest image
//						instanceCount:			aTilingBufferSet->itsTotalNumTiles - 2
//						baseInstance:			1
//						];
#else	//	typical case
						instanceCount:			aTilingBufferSet->itsTotalNumTiles];
#endif
		if (theFillFlag)	//	version 6.1
			[self setPlacementData:itsSlotPlacement fillFlag:false encoder:aRenderEncoder];
	}
	else	//	! anAlphaBlendingFlag
	{
#ifdef START_OUTSIDE
		if (aTilingBufferSet->itsTotalNumTiles == 1)	//	occurs iff md->itsViewpoint != ViewpointIntrinsic
			[aRenderEncoder setCullMode:MTLCullModeNone];
		else
#endif
		[aRenderEncoder setCullMode:MTLCullModeBack];
		if (itsDotPass)	//	version 6.3.9:  a dot faces the observer whichever way it's wound
			[aRenderEncoder setCullMode:MTLCullModeNone];

		//	Added November 2026 (version 5):  several objects in each tile, at the placements'
		//	points, the same in every tile or chosen by each tile's seed (see ObjectPlacementData).
		thePerTile = 1;
		//	Added December 2026 (version 6.1):  the empty tiles' objects left out (the plain and
		//	reflected fill buffers are bound below, with the tiles' matrices).
		theFillFlag = (itsFillApplies && aTilingBufferSet->itsFullFillBuffer != nil);
		if (theFillFlag && ! (aScatter != NULL && aScatter->itsCount > 0))
			[self setPlacementData:itsSlotPlacement fillFlag:true encoder:aRenderEncoder];
		//	Added December 2026 (version 6.1):  the variety's entries may come from the seeds.
		theVarietySeedsFlag = VarietyNeedsSeeds(itsSlotPlacement.itsVarietyMode);
		if (theVarietySeedsFlag
		 && ((aTilingBufferSet->itsNumPlainTiles     > 0 && aTilingBufferSet->itsPlainSeedBuffer     == nil)
		  || (aTilingBufferSet->itsNumReflectedTiles > 0 && aTilingBufferSet->itsReflectedSeedBuffer == nil)))
		{
			return;
		}
		if (aScatter != NULL && aScatter->itsCount > 0)
		{
			if (aScatter->itsDifferentPerTile
			 && (aTilingBufferSet->itsPlainSeedBuffer == nil || aTilingBufferSet->itsReflectedSeedBuffer == nil))
			{
				return;
			}
			thePerTile								= aScatter->itsCount;
			thePlacementData						= itsSlotPlacement;	//	version 6.0.1:  with the luminosity
			thePlacementData.itsCount				= aScatter->itsCount;
			thePlacementData.itsDifferentPerTile	= (aScatter->itsDifferentPerTile ? 1 : 0);
			thePlacementData.itsFirst				= aScatter->itsFirst;
			thePlacementData.itsFillFlags			= (theFillFlag ? (theWideFlag ? 1u | GPU_TILE_FILL_WIDE : 1u) : 0u);	//	version 6.1 (version 6.3.12:  wide)
			[aRenderEncoder setVertexBytes:	&thePlacementData
									length:	sizeof(thePlacementData)
								   atIndex:	BufferIndexPlacementData];
			[aRenderEncoder setVertexBuffer:aScatter->itsPlacements
									offset:0
								   atIndex:BufferIndexPlacements];
		}

		//	Added December 2026 (version 6.3.9):  the steady dots (see "The steady dots" in the .metal file).
		//	Each level's mesh has its own light model for its dots, which the mesh needs too, to fade
		//	as its dot takes over, so each level with one gets the placement data above with it.
		//	The dot pass leaves out the levels without dots, and draws the dot quad (or each glow's own
		//	16-gon) in place of the mesh, with the tiles' own seeds where they're written, which
		//	let it leave out the faint dots' share by their fixed chance (see DotRandom()).
		theLevelPlacement = ((aScatter != NULL && aScatter->itsCount > 0) ? thePlacementData : itsSlotPlacement);
		if ( ! (aScatter != NULL && aScatter->itsCount > 0) )
			theLevelPlacement.itsFillFlags = (theFillFlag ? 1 : 0);
		theDotSeedsFlag		= (itsDotPass
							&& aTilingBufferSet->itsTileSeedsFlag
							&& (aTilingBufferSet->itsNumPlainTiles     == 0 || aTilingBufferSet->itsPlainSeedBuffer     != nil)
							&& (aTilingBufferSet->itsNumReflectedTiles == 0 || aTilingBufferSet->itsReflectedSeedBuffer != nil));
		theDotFieldsSent	= false;

		for (theLevel = 0; theLevel < theNumLevelsOfDetail; theLevel++)
		{
			theMesh = aMeshSet->itsMeshes[theLevel];

			//	Added December 2026 (version 6.3.9):  the level's light model for its dots (see above).
			if (itsDotPass && theMesh->itsDotLight == GPU_DOT_LIGHT_NONE)
				continue;
			if (theMesh->itsDotLight != GPU_DOT_LIGHT_NONE || theDotFieldsSent)
			{
				theLevelPlacement.itsDotLight	= theMesh->itsDotLight;
				theLevelPlacement.itsDotFirst	= theMesh->itsDotFirst;
				theLevelPlacement.itsDotCount	= theMesh->itsDotCount;
				theLevelPlacement.itsDotSeeds	= (theDotSeedsFlag ? 1 : 0);
				[aRenderEncoder setVertexBytes:	&theLevelPlacement
										length:	sizeof(theLevelPlacement)
									   atIndex:	BufferIndexPlacementData];
				theDotFieldsSent = true;
			}
			theDrawnMesh = ((itsDotPass && theMesh->itsDotLight != GPU_DOT_LIGHT_GLOWS) ? itsDotQuadMesh : theMesh);

			[aRenderEncoder setVertexBuffer:theDrawnMesh->itsVertexBuffer
								offset:0
								atIndex:BufferIndexVertexAttributes];

			//	plain images
			theNumPlainInstances = thePlainLevelCutoffs[theLevel + 1] - thePlainLevelCutoffs[theLevel];
			if (theNumPlainInstances > 0)
			{
				[aRenderEncoder setVertexBuffer:	aTilingBufferSet->itsPlainFrontToBackTilingBuffer
								offset:				thePlainLevelCutoffs[theLevel] * sizeof(simd_float4x4)
								atIndex:			BufferIndexTilingGroup];
				if ((aScatter != NULL && aScatter->itsCount > 0 && aScatter->itsDifferentPerTile)	//	added November 2026 (version 5)
				 || theVarietySeedsFlag																//	(version 6.1:  or the variety's)
				 || theDotSeedsFlag)																	//	(version 6.3.9:  or the dots')
					[aRenderEncoder setVertexBuffer:	aTilingBufferSet->itsPlainSeedBuffer
									offset:				thePlainLevelCutoffs[theLevel] * sizeof(uint32_t)
									atIndex:			BufferIndexTileSeeds];
				if (theFillFlag)	//	version 6.1 (version 6.3.12:  or the row's numbers in full, which start at the nearest tile too)
					[self bindFillsForTiling:aTilingBufferSet
									buffer:(theWideFlag ? aTilingBufferSet->itsPlainWideFillBuffers[itsDenseRow] : aTilingBufferSet->itsPlainFillBuffer)
									from:thePlainLevelCutoffs[theLevel] encoder:aRenderEncoder];
				[aRenderEncoder setFrontFacingWinding:MTLWindingClockwise];			//	Metal's default
				[aRenderEncoder	drawIndexedPrimitives:	MTLPrimitiveTypeTriangle
								indexCount:				3 * theDrawnMesh->itsNumFacets	//	version 6.3.9:  the mesh, or its dots
								indexType:				MTLIndexTypeUInt16
								indexBuffer:			theDrawnMesh->itsIndexBuffer
								indexBufferOffset:		0
								instanceCount:			theNumPlainInstances * thePerTile];
			}

			//	reflected images (if any)
			theNumReflectedInstances = theReflectedLevelCutoffs[theLevel + 1] - theReflectedLevelCutoffs[theLevel];
			if (theNumReflectedInstances > 0)
			{
				[aRenderEncoder setVertexBuffer:	aTilingBufferSet->itsReflectedFrontToBackTilingBuffer
								offset:				theReflectedLevelCutoffs[theLevel] * sizeof(simd_float4x4)
								atIndex:			BufferIndexTilingGroup];
				if ((aScatter != NULL && aScatter->itsCount > 0 && aScatter->itsDifferentPerTile)	//	added November 2026 (version 5)
				 || theVarietySeedsFlag																//	(version 6.1:  or the variety's)
				 || theDotSeedsFlag)																	//	(version 6.3.9:  or the dots')
					[aRenderEncoder setVertexBuffer:	aTilingBufferSet->itsReflectedSeedBuffer
									offset:				theReflectedLevelCutoffs[theLevel] * sizeof(uint32_t)
									atIndex:			BufferIndexTileSeeds];
				if (theFillFlag)	//	version 6.1 (version 6.3.12:  or the row's numbers in full)
					[self bindFillsForTiling:aTilingBufferSet
									buffer:(theWideFlag ? aTilingBufferSet->itsReflectedWideFillBuffers[itsDenseRow] : aTilingBufferSet->itsReflectedFillBuffer)
									from:theReflectedLevelCutoffs[theLevel] encoder:aRenderEncoder];
				[aRenderEncoder setFrontFacingWinding:MTLWindingCounterClockwise];	//	the opposite of Metal's default
				[aRenderEncoder	drawIndexedPrimitives:	MTLPrimitiveTypeTriangle
								indexCount:				3 * theDrawnMesh->itsNumFacets	//	version 6.3.9:  the mesh, or its dots
								indexType:				MTLIndexTypeUInt16
								indexBuffer:			theDrawnMesh->itsIndexBuffer
								indexBufferOffset:		0
								instanceCount:			theNumReflectedInstances * thePerTile];
			}
		}

		//	Added November 2026 (version 5):  back to one object per instance.
		//	(Version 6.1:  and no fill;  version 6.3.9:  and no light model for the dots.)
		if ((aScatter != NULL && aScatter->itsCount > 0) || theFillFlag || theDotFieldsSent)
		{
			thePlacementData = itsSlotPlacement;	//	version 6.0.1
			[aRenderEncoder setVertexBytes:	&thePlacementData
									length:	sizeof(thePlacementData)
								   atIndex:	BufferIndexPlacementData];
		}
	}
}


#pragma mark -
#pragma mark mesh transformations

//	Modified November 2026:  aFacePlacement (may be NULL) moves the centerpiece
//	to the center of a face, and md->itsCenterpieceScale sets its size.
//	Modified November 2026 (version 5):  any kind of object, and either of its parts
//	(see itsUnrotatedObjectMeshSets), with the kind's own size.
- (void)writeRotatedObject:(unsigned int)aSlot part:(unsigned int)aPart intoMeshSet:(MeshSet *)aRotatedCenterpieceMeshSet
	modelData:(ModelData *)md facePlacement:(const Matrix *)aFacePlacement
	dotFrame:(float *)aDotFrame dotRadius:(float *)aDotRadius	//	version 6.3.9:  outputs for the steady dots, or NULL
{
	//	Modified November 2026 (version 6):  for a placement (ObjectSlot), with its kind and size.
	//	Objects at face centers and vertices get their spin only:  their instance matrices
	//	turn their axis along the line from the tile's center (see ObjectSlotIsOriented()).
	unsigned int			aKind;
	MeshSet					*theUnrotatedMeshSet;	//	added November 2026 (version 5)
	double					theScale;
	unsigned int			theNumLevelsOfDetail,
							theLevel;
	NSUInteger				theVertexBufferLengthInBytes,
							theIndexBufferLengthInBytes;
	CurvedSpacesVertexData	*theSrcVertexData,
							*theDstVertexData;
	Matrix					theSpin,
							theTilt,
							theOrientation;	//	“orientation” in the sense of an element of O(3),
											//		not a connected component of O(3)
#ifdef CENTERPIECE_DISPLACEMENT
	Matrix					thePlacement;
#endif
	simd_float4x4			thePlacementAsSIMD;
	NSUInteger				theNumVertices;
	unsigned int			i;
	UInt16					(*theSrcIndexData)[3],
							(*theDstIndexData)[3];
#ifdef CENTERPIECE_DISPLACEMENT
	UInt16					theSwapValue;
#endif


	if (aSlot >= NUM_OBJECT_SLOTS)
		return;
	aKind				= (unsigned int) md->itsObjects[aSlot].itsKind;
	if (aKind >= NUM_OBJECT_TYPES)
		return;
	theUnrotatedMeshSet	= itsUnrotatedObjectMeshSets[aKind][aPart];
	theScale			= md->itsObjects[aSlot].itsScale;
	if (theUnrotatedMeshSet == nil || theUnrotatedMeshSet->itsMeshes[0] == nil)
	{
		for (theLevel = 0; theLevel < MAX_NUM_LOD_LEVELS; theLevel++)
			aRotatedCenterpieceMeshSet->itsMeshes[theLevel] = nil;
		return;
	}

	switch ((CenterpieceType)aKind)
	{
		case CenterpieceNone:
			MatrixIdentity(&theSpin);
			MatrixIdentity(&theTilt);
			break;

		case CenterpieceEarth:
			MatrixRotation(&theSpin, 0.0, 0.0, EARTH_SPEED * md->itsRotationAngle);
			MatrixRotation(&theTilt, -PI/2, 0.0, 0.0);	//	takes Earth's spin axis from z-axis to y-axis
			break;
			
		case CenterpieceGalaxy:
			MatrixRotation(&theSpin, 0.0, 0.0, GALAXY_SPEED * md->itsRotationAngle);
			MatrixRotation(&theTilt, 0.2, 0.3, 0.0);	//	arbitrary spin axis that looks nice
			break;
			
		case CenterpieceGyroscope:
			MatrixRotation(&theSpin, 0.0, 0.0, GYROSCOPE_SPEED * md->itsRotationAngle);
			MatrixRotation(&theTilt, -PI/2, 0.0, 0.0);	//	takes gyroscope's spin axis from z-axis to y-axis
			break;

		case CenterpieceEllipticalGalaxy:	//	added November 2026 (version 4):  spherical, so no spin
		case CenterpieceGalaxyCluster:		//	added November 2026 (version 5):  no spin either
		case CenterpieceQuasar:				//	added November 2026 (version 6.0.1):  nor here
		case CenterpiecePointSource:
		case CenterpieceStarHubble:			//	added December 2026 (version 6.1, step 8)
		case CenterpieceStarWebb:
			MatrixIdentity(&theSpin);
			MatrixIdentity(&theTilt);
			break;

		case CenterpieceIrregularGalaxy:	//	added December 2026 (version 6.1, step 8):  tilted as Weeks' galaxy, without its spin
			MatrixIdentity(&theSpin);
			MatrixRotation(&theTilt, 0.2, 0.3, 0.0);
			break;

#ifdef SHAPE_OF_SPACE_CH_7
		case CenterpieceCube:
			MatrixRotation(&theSpin, 0.0, 0.0, 0.0);
			MatrixRotation(&theTilt, 0.0, 0.0, 0.0);
			break;
#endif
	}
	if (ObjectSlotIsOriented((ObjectSlot) aSlot))	//	version 6:  the spin only
		MatrixIdentity(&theTilt);
	MatrixProduct(&theSpin, &theTilt, &theOrientation);
	//	Added December 2026 (version 6.3.9):  the object's own axes and radius for its steady dot,
	//	in the coordinates of the mesh written below (see DotFrameAndRadius()).
	if (aDotFrame != NULL && aDotRadius != NULL)
		DotFrameAndRadius((CenterpieceType)aKind, theScale, md->itsSpaceType, theOrientation.m, aDotFrame, aDotRadius);
	if (aFacePlacement != NULL)	//	added November 2026
		MatrixProduct(&theOrientation, aFacePlacement, &theOrientation);
#ifdef CENTERPIECE_DISPLACEMENT
	MatrixProduct(&theOrientation, &md->itsCenterpiecePlacement, &thePlacement);
	thePlacementAsSIMD = ConvertMatrix44ToSIMD(thePlacement.m);
#else
	thePlacementAsSIMD = ConvertMatrix44ToSIMD(theOrientation.m);	//	translational component is zero
#endif

	theNumLevelsOfDetail = GetNumLevelsOfDetail(theUnrotatedMeshSet);

	for (theLevel = 0; theLevel < theNumLevelsOfDetail; theLevel++)
	{
		//	Make sure that this level of detail
		//	is present in aRotatedCenterpieceMeshSet ...
		if (aRotatedCenterpieceMeshSet->itsMeshes[theLevel] == nil)
			aRotatedCenterpieceMeshSet->itsMeshes[theLevel] = MakeEmptyMesh();

		//	... and that it contains buffers of the correct size.

		theVertexBufferLengthInBytes	= [theUnrotatedMeshSet->itsMeshes[theLevel]->itsVertexBuffer length];
		theIndexBufferLengthInBytes		= [theUnrotatedMeshSet->itsMeshes[theLevel]->itsIndexBuffer  length];

		GEOMETRY_GAMES_ASSERT(theVertexBufferLengthInBytes > 0, "Source vertex buffer is empty");
		GEOMETRY_GAMES_ASSERT(theIndexBufferLengthInBytes > 0,  "Source index buffer is empty" );

		[self adjustSizeOfMesh:	aRotatedCenterpieceMeshSet->itsMeshes[theLevel]
			 vertexBufferBytes:	theVertexBufferLengthInBytes
			  indexBufferBytes:	theIndexBufferLengthInBytes];

		//	Copy itsNumFacets.
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsNumFacets = theUnrotatedMeshSet->itsMeshes[theLevel]->itsNumFacets;

		//	Copy the vertex data.
		theSrcVertexData = (CurvedSpacesVertexData *) [theUnrotatedMeshSet->itsMeshes[theLevel]->itsVertexBuffer contents];
		theDstVertexData = (CurvedSpacesVertexData *) [aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsVertexBuffer contents];
		memcpy(theDstVertexData, theSrcVertexData, theVertexBufferLengthInBytes);

		//	Rotate the vertex data.
		GEOMETRY_GAMES_ASSERT(
			theVertexBufferLengthInBytes % sizeof(CurvedSpacesVertexData) == 0,
			"The vertex buffer length is not an integer multiple of the CurvedSpacesVertexData size.");
		theNumVertices = theVertexBufferLengthInBytes / sizeof(CurvedSpacesVertexData);
		for (i = 0; i < theNumVertices; i++)
		{
			//	The SIMD library uses right-to-left matrix actions,
			//	in contrast to our left-to-right actions.
			//	So to realize our
			//
			//		(column vector) (matrix)
			//
			//	we need to pass simd_mul(matrix, row vector).
			//
			theDstVertexData[i].pos = simd_mul(thePlacementAsSIMD,
				ScaleCenterpieceVertex(theSrcVertexData[i].pos, theScale, md->itsSpaceType));	//	scaling added November 2026

			//	Added November 2026 (version 4):  the elliptical galaxy's disk carries its center
			//	in pos (placed above, at the tile's or the face's center) and its radius in tex.z,
			//	kept small enough that the 16-gon's corners stay inside a hyperbolic space
			//	and within a quarter-turn in a spherical one.
			//	(Modified in version 5:  each glow's own radius, for the galaxy cluster.)
			if (theUnrotatedMeshSet->itsMeshes[theLevel]->itsEllipticalFlag)
			{
				theDstVertexData[i].tex.z = (float) ScaledGlowRadius(theSrcVertexData[i].tex.z, theScale, md->itsSpaceType);	//	version 6.3.10:  as a function
			}
		}

		//	Copy the index data.
		theSrcIndexData = (UInt16 (*)[3]) [theUnrotatedMeshSet->itsMeshes[theLevel]->itsIndexBuffer contents];
		theDstIndexData = (UInt16 (*)[3]) [aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsIndexBuffer contents];
		memcpy(theDstIndexData, theSrcIndexData, theIndexBufferLengthInBytes);

#ifdef CENTERPIECE_DISPLACEMENT
		//	If itsCenterpiecePlacement has negative chirality,
		//	then reverse the order of each triangle's indices,
		//	so that aRotatedCenterpieceMeshSet always has
		//	the same winding sense as theUnrotatedMeshSet.
		//
		if (md->itsCenterpiecePlacement.itsParity == ImageNegative)
		{
			for (i = 0; i < aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsNumFacets; i++)
			{
				theSwapValue			= theDstIndexData[i][0];
				theDstIndexData[i][0]	= theDstIndexData[i][2];
				theDstIndexData[i][2]	= theSwapValue;
			}
		}
#endif

		//	Copy itsCubeMapFlag.
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsCubeMapFlag = theUnrotatedMeshSet->itsMeshes[theLevel]->itsCubeMapFlag;
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsEllipticalFlag = theUnrotatedMeshSet->itsMeshes[theLevel]->itsEllipticalFlag;
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsNoDepthWriteFlag = theUnrotatedMeshSet->itsMeshes[theLevel]->itsNoDepthWriteFlag;	//	added November 2026 (version 5)	//	added November 2026 (version 4)
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsIrregularFlag = theUnrotatedMeshSet->itsMeshes[theLevel]->itsIrregularFlag;	//	added December 2026 (version 6.1, step 8)
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsDotLight = theUnrotatedMeshSet->itsMeshes[theLevel]->itsDotLight;	//	added December 2026 (version 6.3.9)
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsDotFirst = theUnrotatedMeshSet->itsMeshes[theLevel]->itsDotFirst;
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsDotCount = theUnrotatedMeshSet->itsMeshes[theLevel]->itsDotCount;
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel]->itsFadeMode = theUnrotatedMeshSet->itsMeshes[theLevel]->itsFadeMode;	//	added December 2026 (version 6.3.10)
	}

	//	Clear any unneeded levels of detail.
	for (theLevel = theNumLevelsOfDetail; theLevel < MAX_NUM_LOD_LEVELS; theLevel++)
	{
		aRotatedCenterpieceMeshSet->itsMeshes[theLevel] = nil;
	}
}

- (void)writeTransformedObserverIntoMeshSet:(MeshSet *)aTransformedObserverMeshSet modelData:(ModelData *)md
{
	NSUInteger				theVertexBufferLengthInBytes,
							theIndexBufferLengthInBytes;
	CurvedSpacesVertexData	*theSrcVertexData,
							*theDstVertexData;
	simd_float4x4			theUserBodyPlacementAsSIMD;
	NSUInteger				theNumVertices;
	unsigned int			i;
	UInt16					(*theSrcIndexData)[3],
							(*theDstIndexData)[3],
							theSwapValue;
	unsigned int			theLevel;

	//	The observer mesh set has only one level of detail.
	if (md->itsShowObserver)
	{
		//	Make sure that level of detail 0
		//	is present in aTransformedObserverMeshSet ...
		if (aTransformedObserverMeshSet->itsMeshes[0] == nil)
			aTransformedObserverMeshSet->itsMeshes[0] = MakeEmptyMesh();

		//	... and that it contains buffers of the correct size.

		theVertexBufferLengthInBytes	= [itsUntransformedObserverMeshSet->itsMeshes[0]->itsVertexBuffer length];
		theIndexBufferLengthInBytes		= [itsUntransformedObserverMeshSet->itsMeshes[0]->itsIndexBuffer  length];

		GEOMETRY_GAMES_ASSERT(theVertexBufferLengthInBytes > 0, "Source vertex buffer is empty");
		GEOMETRY_GAMES_ASSERT(theIndexBufferLengthInBytes > 0,  "Source index buffer is empty" );

		[self adjustSizeOfMesh:	aTransformedObserverMeshSet->itsMeshes[0]
			 vertexBufferBytes:	theVertexBufferLengthInBytes
			  indexBufferBytes:	theIndexBufferLengthInBytes];

		//	Copy itsNumFacets.
		aTransformedObserverMeshSet->itsMeshes[0]->itsNumFacets = itsUntransformedObserverMeshSet->itsMeshes[0]->itsNumFacets;

		//	Copy the vertex data.
		theSrcVertexData = (CurvedSpacesVertexData *) [itsUntransformedObserverMeshSet->itsMeshes[0]->itsVertexBuffer contents];
		theDstVertexData = (CurvedSpacesVertexData *) [aTransformedObserverMeshSet->itsMeshes[0]->itsVertexBuffer contents];
		memcpy(theDstVertexData, theSrcVertexData, theVertexBufferLengthInBytes);

		//	Rotate the vertex data.
		theUserBodyPlacementAsSIMD = ConvertMatrix44ToSIMD(md->itsUserBodyPlacement.m);
		GEOMETRY_GAMES_ASSERT(
			theVertexBufferLengthInBytes % sizeof(CurvedSpacesVertexData) == 0,
			"The vertex buffer length is not an integer multiple of the CurvedSpacesVertexData size.");
		theNumVertices = theVertexBufferLengthInBytes / sizeof(CurvedSpacesVertexData);
		for (i = 0; i < theNumVertices; i++)
		{
			//	The SIMD library uses right-to-left matrix actions,
			//	in contrast to our left-to-right actions.
			//	So to realize our
			//
			//		(column vector) (matrix)
			//
			//	we need to pass simd_mul(matrix, row vector).
			//
			theDstVertexData[i].pos = simd_mul(theUserBodyPlacementAsSIMD, theSrcVertexData[i].pos);
		}

		//	Copy the index data.
		theSrcIndexData = (UInt16 (*)[3]) [itsUntransformedObserverMeshSet->itsMeshes[0]->itsIndexBuffer contents];
		theDstIndexData = (UInt16 (*)[3]) [aTransformedObserverMeshSet->itsMeshes[0]->itsIndexBuffer contents];
		memcpy(theDstIndexData, theSrcIndexData, theIndexBufferLengthInBytes);

		//	If itsUserBodyPlacement has negative chirality,
		//	then reverse the order of each triangle's indices,
		//	so that aTransformedObserverMeshSet always has
		//	the same winding sense as itsUntransformedObserverMeshSet.
		//
		if (md->itsUserBodyPlacement.itsParity == ImageNegative)
		{
			for (i = 0; i < aTransformedObserverMeshSet->itsMeshes[0]->itsNumFacets; i++)
			{
				theSwapValue			= theDstIndexData[i][0];
				theDstIndexData[i][0]	= theDstIndexData[i][2];
				theDstIndexData[i][2]	= theSwapValue;
			}
		}

		//	Copy itsCubeMapFlag.
		aTransformedObserverMeshSet->itsMeshes[0]->itsCubeMapFlag = itsUntransformedObserverMeshSet->itsMeshes[0]->itsCubeMapFlag;
	}
	else	//	! itsShowObserver
	{
		aTransformedObserverMeshSet->itsMeshes[0] = nil;
	}

	//	The remaining levels of detail should always be nil.
	for (theLevel = 1; theLevel < MAX_NUM_LOD_LEVELS; theLevel++)
		aTransformedObserverMeshSet->itsMeshes[theLevel] = nil;
}

//	Added November 2026 (version 5).
//	Modified November 2026 (version 6):  by placement (ObjectSlot).
- (void)writeObjectFrame:(ObjectFrameData *)aFrame modelData:(ModelData *)md
{
	//	For each placement shown:  where this frame draws it, and either the positions
	//	of its point sources or its meshes, with the current rotation and size, along with
	//	the placements of its scattered copies.  (The objects at face centers and vertices
	//	get their instance matrices in -writeAnchoredObjectsIntoBufferSet:… .)
	//	The point buffer holds up to SCATTER_POOL_SIZE points (at least MAX_FACE_CENTERS),
	//	and the placements buffer as many translations.
	bool			thePointsFlag,
					theDifferentFlag;
	unsigned int	s,
					p,
					k,
					theNumSources,
					theGroup,		//	version 6.0.1
					theFirst;
	static const float	theNucleusColor[3] = QUASAR_NUCLEUS_COLOR;	//	version 6.0.1
	CenterpieceType	t;
	Vector			*theSources;
	simd_float4		*thePoints;
	simd_float4x4	*thePlacements;
	Matrix			theTranslation;

#if (SCATTER_POOL_SIZE != GPU_SCATTER_POOL_SIZE || SCATTER_POOL_SIZE < MAX_FACE_CENTERS)
#error SCATTER_POOL_SIZE must match GPU_SCATTER_POOL_SIZE, and the point buffer must hold the face centers.
#endif

	//	Added December 2026 (version 6.2):  the de Sitter view (see ObjectFrameData).
	aFrame->itsDeSitterFlags		= (DeSitterViewActive(md) ? GPU_DE_SITTER_PROPER_SIZE : 0);
	aFrame->itsDeSitterInstances	= (DeSitterViewActive(md) && md->itsSpaceType == SpaceHyperbolic);

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		t = md->itsObjects[s].itsKind;
		aFrame->itsKind[s]			= t;
		//	Version 6.0.1:  point sources and quasar nuclei are points, but not in the spaces
		//	whose back hemisphere gets drawn, which leave out the partly transparent objects too.
		thePointsFlag				= (KindDrawsPoints(t) && ! DrawsBackHemisphere(md));	//	version 6.2:  not in the de Sitter view
		aFrame->itsPointsFlag[s]	= thePointsFlag;
		aFrame->itsShown[s]	= (ObjectIsShown(md, (ObjectSlot) s)
							&& (unsigned int) t < NUM_OBJECT_TYPES
							&& ((t == CenterpiecePointSource || KindIsStar(t)) ?	//	version 6.1, step 8:  or a star
									thePointsFlag :
									itsUnrotatedObjectMeshSets[t][0] != nil));
		if ( ! aFrame->itsShown[s] )
		{
			//	Let go of what may be large.
			aFrame->itsPlacements[s]	= nil;
			aFrame->itsPoints[s]		= nil;
			aFrame->itsVariety[s]		= nil;	//	version 6.1
			aFrame->itsVarietyMode[s]	= GPU_VARIETY_NONE;
			continue;
		}

		//	Version 6.0.1:  the luminosity, and the points' size and color (0 for white).
		aFrame->itsLuminosity[s]	= (float) md->itsObjects[s].itsLuminosity;
		aFrame->itsFirst[s]			= 0;
		for (k = 0; k < 3; k++)
			aFrame->itsPointColor[s][k] = (t == CenterpieceQuasar ? theNucleusColor[k] : 0.0f);
		aFrame->itsPointSizePx[s]	= (float) (KindIsStar(t) ? md->itsObjects[s].itsScale :	//	version 6.1, step 8:  a star's size factor
											t == CenterpieceQuasar ?
											fmax(1.5, QUASAR_NUCLEUS_PIXELS * md->itsObjects[s].itsScale) :
											fmax(1.0, 4.0 * md->itsObjects[s].itsScale));

		aFrame->itsLocation[s]			= EffectiveObjectLocation(md, s, itsDepthCuesAvailable);
		aFrame->itsNumPerTile[s]		= 0;

		//	Added December 2026 (version 6.1):  the row's variety (see ObjectVarietyData).
		//	The objects several per tile take the entries of their points, those at the face centers
		//	and vertices the entries -writeAnchoredObjectsIntoBufferSet:… writes for each object,
		//	and those at the tile centers entry 0, or each tile its own.  The spaces whose back
		//	hemisphere is drawn have no tile seeds there, so their tiles share their objects.
		//	(The version 2.1 GPU functions draw no variety.)
		aFrame->itsVarietyMode[s] = GPU_VARIETY_NONE;
		if (VarietyActive(md, (ObjectSlot) s) && itsDepthCuesAvailable)
		{
			unsigned int	theMode;

			switch (aFrame->itsLocation[s])
			{
				case ObjectsScattered:
					theMode = GPU_VARIETY_BY_OBJECT;
					break;
				case ObjectsAtFaceCenters:
				case ObjectsAtVertices:
					theMode = GPU_VARIETY_BY_INSTANCE;
					break;
				default:	//	at the tile centers
					theMode = ((OwnObjectsPerTile(md, (ObjectSlot) s) && ! DrawsBackHemisphere(md)) ?
								GPU_VARIETY_BY_TILE : GPU_VARIETY_BY_OBJECT);
					break;
			}
			//	Added December 2026 (version 6.2):  in the de Sitter view of a hyperbolic space every object
			//	is an instance with its own entry (see -writeDeSitterObjectsIntoFrame:…).
			if (aFrame->itsDeSitterInstances)
				theMode = GPU_VARIETY_BY_INSTANCE;
			if (t == CenterpieceEllipticalGalaxy && md->itsObjects[s].itsOrientation == OrientationRandom)
				theMode |= GPU_VARIETY_FLATTEN;
			if ([aFrame->itsVariety[s] length] < sizeof(md->itsVariety[s]))
				aFrame->itsVariety[s] = [itsDevice newBufferWithLength:sizeof(md->itsVariety[s]) options:MTLResourceStorageModeShared];
			if ([aFrame->itsVariety[s] contents] != NULL)
			{
				memcpy([aFrame->itsVariety[s] contents], md->itsVariety[s], sizeof(md->itsVariety[s]));
				aFrame->itsVarietyMode[s] = theMode;
			}
		}
		else
			aFrame->itsVariety[s] = nil;
		aFrame->itsDifferentPerTile[s]	= false;
		theDifferentFlag				= false;
		theSources						= NULL;
		theNumSources					= 0;
		if (aFrame->itsLocation[s] == ObjectsScattered)
		{
			//	Version 6.0.1:  the rows of several per tile share ObjectSlotSeveral's points;
			//	each takes its own run of them (see SeveralFirst()).
			//	(Version 6.1:  each takes as many as it may show in a tile;  see SeveralCap().)
			//	(Version 6.1:  unless the row has points of its own;  see PointsSlot().)
			theGroup			= (IsSeveralSlot((ObjectSlot) s) ? PointsSlot(md, (ObjectSlot) s) : s);
			theFirst			= (IsSeveralSlot((ObjectSlot) s) ? SeveralCapFirst(md, (ObjectSlot) s) : 0);
			theDifferentFlag	= md->itsObjects[theGroup].itsDifferentPerTile;
			if (theDifferentFlag)
			{
				if (md->itsScatterPoolSize[theGroup] == SCATTER_POOL_SIZE)
				{
					theSources		= md->itsScatterPool[theGroup];
					theNumSources	= SCATTER_POOL_SIZE;
				}
				aFrame->itsNumPerTile[s]	= SeveralCap(md, (ObjectSlot) s);	//	version 6.1:  was itsCount
				aFrame->itsFirst[s]			= theFirst;
			}
			else
			{
				if (theFirst < md->itsNumScatterPoints[theGroup])
				{
					theSources		= md->itsScatterPoints[theGroup] + theFirst;
					theNumSources	= md->itsNumScatterPoints[theGroup] - theFirst;
					if (theNumSources > SeveralCap(md, (ObjectSlot) s))	//	version 6.1:  was itsCount
						theNumSources = SeveralCap(md, (ObjectSlot) s);
				}
				aFrame->itsNumPerTile[s] = theNumSources;
			}
			aFrame->itsDifferentPerTile[s] = theDifferentFlag;
			if (theNumSources == 0 || aFrame->itsNumPerTile[s] == 0)
			{
				//	no points yet
				aFrame->itsShown[s]			= false;
				aFrame->itsPlacements[s]	= nil;
				aFrame->itsPoints[s]		= nil;
				continue;
			}
		}

		if (thePointsFlag)
		{
			if ([aFrame->itsPoints[s] length] < SCATTER_POOL_SIZE * sizeof(simd_float4))
				aFrame->itsPoints[s] = [itsDevice newBufferWithLength:SCATTER_POOL_SIZE * sizeof(simd_float4) options:MTLResourceStorageModeShared];
			thePoints = (simd_float4 *) [aFrame->itsPoints[s] contents];
			aFrame->itsNumPoints[s] = 0;
			if (thePoints != NULL)
			{
				//	Added December 2026 (version 6.2):  in the de Sitter view of a hyperbolic space every object
				//	is an instance (see -writeDeSitterObjectsIntoFrame:…), so a single point at the basepoint
				//	suffices, as for the objects at the vertices.
				if (aFrame->itsDeSitterInstances)
				{
					thePoints[0] = (simd_float4){0.0f, 0.0f, 0.0f, 1.0f};
					aFrame->itsNumPoints[s] = 1;
				}
				else
				switch (aFrame->itsLocation[s])
				{
					case ObjectsAtFaceCenters:
						//	Added December 2026 (version 6.1):  with variety, the points are drawn as the
						//	face objects' instances, each with its own entry, so a single point at the
						//	basepoint suffices, as at the vertices.  (Step 8:  stars too, once per face.)
						if (FacePointsAsInstances(aFrame, s))
						{
							thePoints[0] = (simd_float4){0.0f, 0.0f, 0.0f, 1.0f};
							aFrame->itsNumPoints[s] = 1;
							break;
						}
						//	The points sit at the centers of all the faces, in the tile's own coordinates.
						//	(Coincident points look the same as single points.)
						//	Version 6.1:  when some tiles are empty, only at the faces whose objects
						//	the tile carries (see FaceCenterKind), so that a face's point shows
						//	when and only when its object would.
						p = 0;
						for (k = 0; k < md->itsNumFaceCenters && k < MAX_FACE_CENTERS; k++)
						{
							if (FillVaries(md, ObjectSlotFace) && md->itsFaceCenterKinds[k] == FaceCenterSecondary)
								continue;
							thePoints[p++] = (simd_float4){	(float) md->itsFaceCenters[k].v[0],
															(float) md->itsFaceCenters[k].v[1],
															(float) md->itsFaceCenters[k].v[2],
															(float) md->itsFaceCenters[k].v[3]};
						}
						aFrame->itsNumPoints[s] = p;
						break;

					case ObjectsScattered:
						//	The objects' points, or the whole pool, from which
						//	each tile's seed picks itsNumPerTile points.
						for (k = 0; k < theNumSources; k++)
							thePoints[k] = (simd_float4){	(float) theSources[k].v[0],
															(float) theSources[k].v[1],
															(float) theSources[k].v[2],
															(float) theSources[k].v[3]};
						aFrame->itsNumPoints[s] = aFrame->itsNumPerTile[s];
						break;

					default:
						//	The center of the Dirichlet domain.  For objects at vertices
						//	a single point at the basepoint suffices, because each vertex
						//	object's instance matrix already carries the translation to its vertex.
						thePoints[0] = (simd_float4){0.0f, 0.0f, 0.0f, 1.0f};
						aFrame->itsNumPoints[s] = 1;
						break;
				}
			}
			if (t == CenterpiecePointSource || KindIsStar(t))	//	version 6.0.1:  a quasar has its glows as well (version 6.1, step 8:  a star none)
			{
				aFrame->itsPlacements[s] = nil;
				continue;
			}
		}
		else
			aFrame->itsPoints[s] = nil;

		//	Version 6.3.9:  the objects' own axes and radius for their steady dots,
		//	which both parts share (the identity and 0 until part 0 sets them).
		for (k = 0; k < 9; k++)
			aFrame->itsDotFrame[s][k] = (k % 4 == 0 ? 1.0f : 0.0f);
		aFrame->itsDotRadius[s] = 0.0f;

		//	Version 6.3.10:  a quasar's outline for the fade of objects you are inside, its host galaxy's
		//	glow as -writeRotatedObject:… scales it (see GPU_FADE_OBJECT_GLOWS).
		aFrame->itsFadeRadius[s] = (t == CenterpieceQuasar ?
			(float) ScaledGlowRadius((float) QUASAR_HOST_RADIUS, md->itsObjects[s].itsScale, md->itsSpaceType) : 0.0f);
		for (p = 0; p < 2; p++)
		{
			if (p < NumObjectParts(t))
			{
				if (aFrame->itsMeshSets[s][p] == nil)
					aFrame->itsMeshSets[s][p] = MakeEmptyMeshSet();
				[self writeRotatedObject:s part:p intoMeshSet:aFrame->itsMeshSets[s][p] modelData:md facePlacement:NULL
					dotFrame:(p == 0 ? aFrame->itsDotFrame[s] : NULL) dotRadius:(p == 0 ? &aFrame->itsDotRadius[s] : NULL)];
			}
			else
				aFrame->itsMeshSets[s][p] = nil;
		}

		if (aFrame->itsLocation[s] == ObjectsScattered)
		{
			if ([aFrame->itsPlacements[s] length] < SCATTER_POOL_SIZE * sizeof(simd_float4x4))
				aFrame->itsPlacements[s] = [itsDevice newBufferWithLength:SCATTER_POOL_SIZE * sizeof(simd_float4x4) options:MTLResourceStorageModeShared];
			thePlacements = (simd_float4x4 *) [aFrame->itsPlacements[s] contents];
			if (thePlacements == NULL)
			{
				aFrame->itsLocation[s] = ObjectsAtCellCenters;	//	couldn't get the memory
				continue;
			}
			for (k = 0; k < theNumSources; k++)
			{
				MatrixTranslationToPoint(&theTranslation, md->itsSpaceType, &theSources[k]);
				thePlacements[k] = ConvertMatrix44ToSIMD(theTranslation.m);
			}
		}
		else
			aFrame->itsPlacements[s] = nil;
	}
}

//	Added December 2026 (version 6.3.5).
- (double)objectReachForFrame:(ObjectFrameData *)aFrame modelData:(ModelData *)md
{
	//	How far beyond its own sphere a tile's drawing may reach, for the test of which tiles
	//	lie in the view (see CullAndSortVisibleCells()).  Each placement shown reaches as far as
	//	its meshes reach in this frame, at the row's size and at every level of detail, and the
	//	observer, whom Show self draws in every tile, as far as its own mesh reaches;  TileReach()
	//	adds the rest (the variety's sizes, where the objects sit in the tiles, a margin for
	//	rounding).  The images of points (point sources, stars, a quasar's nucleus) are the GPU's
	//	to clip, as before, and in the de Sitter view of a hyperbolic space the objects come from
	//	their own pass, which tests each of them against the view (see -writeDeSitterObjectsIntoFrame:…).
	//	A mesh that can't be read keeps every tile in range.  -writeObjectFrame:… must have written aFrame.
	double			theKleinRadii[NUM_OBJECT_SLOTS],
					theObserverRadius,
					theMeshRadius;
	ObjectLocation	theLocations[NUM_OBJECT_SLOTS];
	unsigned int	s,
					p,
					theLevel;
	CenterpieceType	t;

	if (md->itsDirichletDomain == NULL)
		return 0.0;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		theKleinRadii[s]	= 0.0;
		theLocations[s]		= aFrame->itsLocation[s];

		if ( ! aFrame->itsShown[s] || aFrame->itsDeSitterInstances )
			continue;

		t = aFrame->itsKind[s];
		if (t == CenterpiecePointSource || KindIsStar(t))	//	points only (see -writeObjectFrame:…)
			continue;

		for (p = 0; p < NumObjectParts(t) && p < 2; p++)
		{
			if (aFrame->itsMeshSets[s][p] == nil)
				continue;
			for (theLevel = 0; theLevel < MAX_NUM_LOD_LEVELS; theLevel++)
			{
				if ( ! ReadMeshKleinRadius(aFrame->itsMeshSets[s][p]->itsMeshes[theLevel], &theMeshRadius) )
					return INFINITY;
				if (theMeshRadius > theKleinRadii[s])
					theKleinRadii[s] = theMeshRadius;
			}
		}
	}

	theObserverRadius = 0.0;
	if (md->itsShowObserver && itsUntransformedObserverMeshSet != nil)
	{
		if ( ! ReadMeshKleinRadius(itsUntransformedObserverMeshSet->itsMeshes[0], &theObserverRadius) )
			return INFINITY;
	}

	return TileReach(md, theKleinRadii, theLocations, theObserverRadius, DirichletDomainOutradius(md->itsDirichletDomain));
}

//	Added November 2026:  objects at vertices.
//	Modified November 2026 (version 6):  and at face centers, each turned along the line
//	from its tile's center through its point (see ObjectAnchorPlacement()).
#define MAX_ANCHORS		(MAX_FACE_CENTERS > MAX_VERTEX_CLASSES ? MAX_FACE_CENTERS : MAX_VERTEX_CLASSES)
- (void)writeAnchoredObjectsIntoBufferSet:	(TilingBufferSet *)aBufferSet
									 slot:	(ObjectSlot)aSlot		//	ObjectSlotVertex or ObjectSlotFace
							   viewMatrix:	(const Matrix *)aViewMatrix
							  objectFrame:	(ObjectFrameData *)aFrame
								   tiling:	(TilingBufferSet *)aTilingBufferSet	//	for the bands of distance
								modelData:	(ModelData *)md
{
	//	At the vertices, each visible tile carries one object for each vertex class it owns
	//	(see RefreshVertexOwnership()).  At the face centers, each visible tile carries
	//	one object for each FaceCenterPrimary face, and one for each FaceCenterSelfPaired
	//	face if the tile and the view have the same parity, so that each face of the tiling
	//	carries exactly one (see FaceCenterKind).  An object's instance matrix turns it and
	//	moves it from the basepoint to its point (see ObjectAnchorPlacement()), then applies
	//	the tile matrix and the view matrix.  The visible tiles come sorted near to far,
	//	so the objects come out sorted too:  near to far in the plain and reflected buffers
	//	(for opaque objects) and far to near in the full buffer (for partly transparent
	//	objects and point sources).
	Matrix			thePlacements[MAX_ANCHORS],
					theTileViewMatrix,
					theObjectMatrix;
	bool			theAnchorDrawn[MAX_ANCHORS],		//	for faces:  drawn in every tile (primary)
					theAnchorPlainOnly[MAX_ANCHORS];	//	for faces:  drawn in tiles of the view's parity only (self-paired)
	unsigned int	theNumAnchors,
					theNumAlways,
					theNumPlainOnly,
					theNumVisibleCells,
					theNumCellsUsed,
					theNumPlain,
					theNumReflected,
					theTotal,
					theCount,
					i,
					k;
	uint64_t		theAllClasses,
					theMask;
	Honeycell		*theCell;
	bool			theVertexFlag,
					theViewIsPlain,
					theTilePlainFlag,
					theFullBufferFlag,
					thePlainBuffersFlag,
					theCappedFlag,
					theFillFlag;	//	added December 2026 (version 6.1)
	unsigned int	s,
					theBand,
					theNumBands;
	NSUInteger		thePlainLength,
					theReflectedLength,
					theFullLength;
	simd_float4x4	*thePlainMatrix		= NULL,
					*theReflectedMatrix	= NULL,
					*theFullMatrix		= NULL,
					theObjectMatrixAsSIMD;
	bool			theVarietyFlag;			//	added December 2026 (version 6.1) from here on
	uint32_t		*thePlainEntries,
					*theReflectedEntries,
					*theFullEntries,
					theEntry;
	bool			theReversedDepthFlag;	//	added December 2026 (version 6.3.1)

	theVertexFlag = (aSlot == ObjectSlotVertex);

	//	Added December 2026 (version 6.3.1):  with the reversed depth of a hyperbolic space
	//	the matrices give w - z in place of w (see -usesReversedDepthInSpace:).
	theReversedDepthFlag = [self usesReversedDepthInSpace:md->itsSpaceType];

	aBufferSet->itsNumPlainTiles		= 0;
	aBufferSet->itsNumReflectedTiles	= 0;
	aBufferSet->itsTotalNumTiles		= 0;
	aBufferSet->itsNumInvertedTiles		= 0;
	aBufferSet->itsInvertedTilingBuffer	= nil;
	aBufferSet->itsNumBands				= 0;	//	added November 2026 (version 5)
	if (theVertexFlag)
	{
		md->itsNumVertexObjectsDrawn	= 0;
		md->itsVertexObjectsCapped		= false;
	}

	theFullBufferFlag	= false;
	thePlainBuffersFlag	= false;
	s = (unsigned int) aSlot;
	if (s < NUM_OBJECT_SLOTS
	 && aFrame->itsShown[s]
	 && aFrame->itsLocation[s] == (theVertexFlag ? ObjectsAtVertices : ObjectsAtFaceCenters))
	{
		//	Version 6.0.1:  per placement.  A point source at the face centers needs no instances
		//	of its own (its points use the tiles'), but a quasar's glows there do.
		if (aFrame->itsPointsFlag[s] || CenterpieceIsTransparent(aFrame->itsKind[s]))
			theFullBufferFlag	= true;
		else
			thePlainBuffersFlag	= true;
		if ((aFrame->itsKind[s] == CenterpiecePointSource || KindIsStar(aFrame->itsKind[s])) && ! theVertexFlag
		 && ! FacePointsAsInstances(aFrame, s))	//	version 6.1:  points with variety (step 8:  or stars) are drawn as instances
			theFullBufferFlag	= false;
	}

	theNumAnchors = (theVertexFlag ? md->itsNumVertexClasses : md->itsNumFaceCenters);
	if (theNumAnchors > MAX_ANCHORS)
		theNumAnchors = MAX_ANCHORS;

	//	Added December 2026 (version 6.1):  with variety, each object's entry (see VarietyEntryIndex()),
	//	in the same orders as the instance matrices, in the buffers that hold the tiles' seeds
	//	in the tiles' set (see GPU_VARIETY_BY_INSTANCE).
	theVarietyFlag = (s < NUM_OBJECT_SLOTS && aFrame->itsVarietyMode[s] != GPU_VARIETY_NONE);

	if ( ! (theFullBufferFlag || thePlainBuffersFlag)
	 || md->itsHoneycomb == NULL
	 || theNumAnchors == 0
	 || DrawsBackHemisphere(md)			//	version 6.2:  not in the de Sitter view,
	 || aFrame->itsDeSitterInstances)	//		which has its own sets in a hyperbolic space (see -writeDeSitterObjectsIntoFrame:…)
	{
		//	Let go of the buffers, which may be large.
		aBufferSet->itsPlainFrontToBackTilingBuffer		= nil;
		aBufferSet->itsReflectedFrontToBackTilingBuffer	= nil;
		aBufferSet->itsFullBackToFrontTilingBuffer		= nil;
		aBufferSet->itsPlainSeedBuffer					= nil;	//	version 6.1
		aBufferSet->itsReflectedSeedBuffer				= nil;
		aBufferSet->itsFullSeedBuffer					= nil;
		return;
	}

	theAllClasses	= 0;
	theNumAlways	= 0;
	theNumPlainOnly	= 0;
	for (k = 0; k < theNumAnchors; k++)
	{
		if (theVertexFlag)
		{
			ObjectAnchorPlacement(md->itsSpaceType, &md->itsVertexRepresentatives[k], &thePlacements[k]);
			theAnchorDrawn[k]		= true;
			theAnchorPlainOnly[k]	= false;
		}
		else
		{
			ObjectAnchorPlacement(md->itsSpaceType, &md->itsFaceCenters[k], &thePlacements[k]);
			theAnchorDrawn[k]		= (md->itsFaceCenterKinds[k] == FaceCenterPrimary);
			theAnchorPlainOnly[k]	= (md->itsFaceCenterKinds[k] == FaceCenterSelfPaired);
			if (theAnchorDrawn[k])
				theNumAlways++;
			if (theAnchorPlainOnly[k])
				theNumPlainOnly++;
		}
	}
	if (theVertexFlag)	//	at most MAX_VERTEX_CLASSES = 64
		theAllClasses = (theNumAnchors >= 64 ? ~(uint64_t)0 : (((uint64_t)1 << theNumAnchors) - 1));

	//	Added December 2026 (version 6.1):  a tile that leaves out this row carries none of its objects.
	//	(-writeSortedVisibleTilesIntoBufferSet:… has brought the tiles' fill words up to date.)
	theFillFlag = (TileFillActive(md) && FillVaries(md, aSlot));

	//	Count the objects, and how many come out plain or mirror-reversed,
	//	stopping before MAX_VERTEX_OBJECTS would be exceeded.
	theNumVisibleCells	= md->itsHoneycomb->itsNumVisibleCells;
	theViewIsPlain		= (aViewMatrix->itsParity == ImagePositive);
	theNumPlain			= 0;
	theNumReflected		= 0;
	theCappedFlag		= false;
	theBand				= 0;
	theNumBands			= aTilingBufferSet->itsNumBands;
	for (i = 0; i < theNumVisibleCells; i++)
	{
		//	Added November 2026 (version 5):  the bands' edges, as object indices.
		while (theBand <= theNumBands && aTilingBufferSet->itsBandEdges[theBand] <= i)
			aBufferSet->itsBandEdges[theBand++] = theNumPlain + theNumReflected;

		theCell				= md->itsHoneycomb->itsVisibleCells[i];
		//	MatrixProduct() gives the tile-view matrix positive parity
		//	iff the tile and the view have the same parity.
		theTilePlainFlag	= ((theCell->itsMatrix.itsParity == ImagePositive) == theViewIsPlain);
		if (theVertexFlag)
		{
			theMask = theAllClasses;
			if (md->itsVertexOwnership != NULL)
				theMask &= md->itsVertexOwnership[theCell - md->itsHoneycomb->itsCells];
			theCount = (unsigned int) __builtin_popcountll(theMask);
		}
		else
			theCount = theNumAlways + (theTilePlainFlag ? theNumPlainOnly : 0);
		if (theFillFlag && TileFillRowEmpty(theCell->itsFillWord, aSlot))	//	version 6.1:  a tile without this row
			theCount = 0;

		if (theNumPlain + theNumReflected + theCount > MAX_VERTEX_OBJECTS)
		{
			theCappedFlag = true;
			break;
		}

		if (theTilePlainFlag)
			theNumPlain		+= theCount;
		else
			theNumReflected	+= theCount;
	}
	theNumCellsUsed	= i;
	theTotal		= theNumPlain + theNumReflected;
	while (theBand <= theNumBands)
		aBufferSet->itsBandEdges[theBand++] = theTotal;
	for (theBand = 0; theBand < theNumBands; theBand++)
		aBufferSet->itsClusterLevels[theBand] = aTilingBufferSet->itsClusterLevels[theBand];

	//	Make sure each needed buffer is big enough, replacing it if necessary
	//	with one 25% larger than required (as in -writeSortedVisibleTilesIntoBufferSet:…).
	//	Buffers that this frame won't draw get released.
	thePlainLength		= (thePlainBuffersFlag ? theNumPlain     : 0) * sizeof(simd_float4x4);
	theReflectedLength	= (thePlainBuffersFlag ? theNumReflected : 0) * sizeof(simd_float4x4);
	theFullLength		= (theFullBufferFlag   ? theTotal        : 0) * sizeof(simd_float4x4);

	if (thePlainLength == 0)
		aBufferSet->itsPlainFrontToBackTilingBuffer = nil;
	else
	if ([aBufferSet->itsPlainFrontToBackTilingBuffer length] < thePlainLength)
		aBufferSet->itsPlainFrontToBackTilingBuffer = [itsDevice
			newBufferWithLength:	(NSUInteger)(1.25 * thePlainLength)
			options:				MTLResourceStorageModeShared];

	if (theReflectedLength == 0)
		aBufferSet->itsReflectedFrontToBackTilingBuffer = nil;
	else
	if ([aBufferSet->itsReflectedFrontToBackTilingBuffer length] < theReflectedLength)
		aBufferSet->itsReflectedFrontToBackTilingBuffer = [itsDevice
			newBufferWithLength:	(NSUInteger)(1.25 * theReflectedLength)
			options:				MTLResourceStorageModeShared];

	if (theFullLength == 0)
		aBufferSet->itsFullBackToFrontTilingBuffer = nil;
	else
	if ([aBufferSet->itsFullBackToFrontTilingBuffer length] < theFullLength)
		aBufferSet->itsFullBackToFrontTilingBuffer = [itsDevice
			newBufferWithLength:	(NSUInteger)(1.25 * theFullLength)
			options:				MTLResourceStorageModeShared];

	if (thePlainLength > 0)
		thePlainMatrix		= (simd_float4x4 *) [aBufferSet->itsPlainFrontToBackTilingBuffer contents];
	if (theReflectedLength > 0)
		theReflectedMatrix	= (simd_float4x4 *) [aBufferSet->itsReflectedFrontToBackTilingBuffer contents];
	if (theFullLength > 0)
		theFullMatrix		= (simd_float4x4 *) [aBufferSet->itsFullBackToFrontTilingBuffer contents] + theTotal;	//	written in reverse order

	if ((thePlainLength     > 0 && thePlainMatrix     == NULL)
	 || (theReflectedLength > 0 && theReflectedMatrix == NULL)
	 || (theFullLength      > 0 && theFullMatrix      == NULL))
	{
		return;	//	couldn't get the memory; draw no objects here
	}

	//	Added December 2026 (version 6.1):  the objects' entries, as many as their matrices.
	thePlainEntries		= NULL;
	theReflectedEntries	= NULL;
	theFullEntries		= NULL;
	aBufferSet->itsPlainSeedBuffer		= BufferOfLength(itsDevice, aBufferSet->itsPlainSeedBuffer,		(theVarietyFlag ? thePlainLength     / sizeof(simd_float4x4) * sizeof(uint32_t) : 0));
	aBufferSet->itsReflectedSeedBuffer	= BufferOfLength(itsDevice, aBufferSet->itsReflectedSeedBuffer,	(theVarietyFlag ? theReflectedLength / sizeof(simd_float4x4) * sizeof(uint32_t) : 0));
	aBufferSet->itsFullSeedBuffer		= BufferOfLength(itsDevice, aBufferSet->itsFullSeedBuffer,		(theVarietyFlag ? theFullLength      / sizeof(simd_float4x4) * sizeof(uint32_t) : 0));
	if (theVarietyFlag)
	{
		if (thePlainLength > 0)
			thePlainEntries		= (uint32_t *) [aBufferSet->itsPlainSeedBuffer contents];
		if (theReflectedLength > 0)
			theReflectedEntries	= (uint32_t *) [aBufferSet->itsReflectedSeedBuffer contents];
		if (theFullLength > 0)
			theFullEntries		= (uint32_t *) [aBufferSet->itsFullSeedBuffer contents] + theTotal;	//	written in reverse order
		if ((thePlainLength     > 0 && thePlainEntries     == NULL)
		 || (theReflectedLength > 0 && theReflectedEntries == NULL)
		 || (theFullLength      > 0 && theFullEntries      == NULL))
		{
			aFrame->itsVarietyMode[s] = GPU_VARIETY_NONE;	//	couldn't get the memory; draw the objects alike
			theVarietyFlag = false;
		}
	}

	//	Write the instance matrices.
	for (i = 0; i < theNumCellsUsed; i++)
	{
		theCell				= md->itsHoneycomb->itsVisibleCells[i];
		if (theFillFlag && TileFillRowEmpty(theCell->itsFillWord, aSlot))	//	version 6.1:  a tile without this row
			continue;
		theTilePlainFlag	= ((theCell->itsMatrix.itsParity == ImagePositive) == theViewIsPlain);
		theMask				= theAllClasses;
		if (theVertexFlag)
		{
			if (md->itsVertexOwnership != NULL)
				theMask &= md->itsVertexOwnership[theCell - md->itsHoneycomb->itsCells];
			if (theMask == 0)
				continue;
		}

		MatrixProduct(&theCell->itsMatrix, aViewMatrix, &theTileViewMatrix);

		for (k = 0; k < theNumAnchors; k++)
		{
			if (theVertexFlag ?
					(theMask & ((uint64_t)1 << k)) == 0 :
					! (theAnchorDrawn[k] || (theAnchorPlainOnly[k] && theTilePlainFlag)))
				continue;

			//	The anchor's placement has positive parity, so theObjectMatrix
			//	has the same parity as theTileViewMatrix.
			MatrixProduct(&thePlacements[k], &theTileViewMatrix, &theObjectMatrix);
			theObjectMatrixAsSIMD = ConvertTileViewMatrixToSIMD(theObjectMatrix.m, theReversedDepthFlag);	//	version 6.3.1
			theEntry = (theVarietyFlag ? VarietyEntryIndex(md, aSlot, theCell->itsScatterSeed, k) : 0);	//	version 6.1

			if (theFullBufferFlag)
			{
				*--theFullMatrix = theObjectMatrixAsSIMD;
				if (theFullEntries != NULL)
					*--theFullEntries = theEntry;
			}
			if (thePlainBuffersFlag)	//	(modified November 2026, version 5:  either or both)
			{
				if (theTileViewMatrix.itsParity == ImagePositive)
				{
					*thePlainMatrix++ = theObjectMatrixAsSIMD;
					if (thePlainEntries != NULL)
						*thePlainEntries++ = theEntry;
				}
				else
				{
					*theReflectedMatrix++ = theObjectMatrixAsSIMD;
					if (theReflectedEntries != NULL)
						*theReflectedEntries++ = theEntry;
				}
			}
		}
	}

	aBufferSet->itsNumPlainTiles		= theNumPlain;
	aBufferSet->itsNumReflectedTiles	= theNumReflected;
	aBufferSet->itsTotalNumTiles		= theTotal;
	aBufferSet->itsNumBands				= theNumBands;
	if (theVertexFlag)
	{
		md->itsNumVertexObjectsDrawn	= theTotal;
		md->itsVertexObjectsCapped		= theCappedFlag;
	}
}

//	Added December 2026 (version 6.2):  the de Sitter view's objects in a hyperbolic space.
- (void)writeDeSitterObjectsIntoFrame:	(ObjectFrameData *)aFrame
						   viewMatrix:	(Matrix *)aViewMatrix
						 forImageSize:	(CGSize)anImageSize
							modelData:	(ModelData *)md
{
	//	In the de Sitter view of a hyperbolic space (see itsDeSitterView in ModelData) the objects of
	//	each placement shown are the ones that CollectDeSitterRows() keeps, each drawn at its placement
	//	in the proper geometry (see "The de Sitter view" in CurvedSpacesGPUFunctions.metal).
	//	(Version 6.3.4:  all the placements in one pass over the tiles;  versions 6.2 to 6.3.3 walked
	//	the tiles once for each placement, with CollectDeSitterObjects().)  Each placement
	//	gets a set of instances of its own, one instance for each object, in a TilingBufferSet's three orders:
	//	the plain objects and the mirror-reversed ones near to far, and all of them far to near.
	//	With variety, each object's entry goes where the tiles' set keeps the tiles' seeds
	//	(see GPU_VARIETY_BY_INSTANCE).  The partly transparent objects get drawn in MAX_BANDS bands
	//	of equal depth in the proper geometry, the same bands for every placement (see DeSitterObjectBands()).
	//	The sets hold no fill words:  the objects of an empty tile are left out of them.
	//	When the view is off, or the space isn't hyperbolic, the frame lets go of the sets.
	DeSitterObject		*theObjects;
	DeSitterRowRequest	theRequests[NUM_OBJECT_SLOTS];
	DeSitterCollection	*theCollection;
	TilingBufferSet		*theSet;
	CenterpieceType	t;
	unsigned int	s,
					p,
					b,
					theNumObjects,
					theNumPlain,
					theNumReflected;
	double			theKleinRadius,
					thePartRadius;
	bool			theFrustumFlag,
					theVarietyFlag,
					theCappedFlag;
	NSUInteger		theMatricesLength,
					theEntriesLength;
	simd_float4x4	*thePlainMatrices,
					*theReflectedMatrices,
					*theFullMatrices;
	uint32_t		*thePlainEntries,
					*theReflectedEntries,
					*theFullEntries;

	theObjects = NULL;
	if (aFrame->itsDeSitterInstances && md->itsHoneycomb != NULL)
		theObjects = (DeSitterObject *) malloc(DE_SITTER_MAX_OBJECTS * sizeof(DeSitterObject));

	//	Version 6.3.2:  for the Deep Tiling panel, all the rows together
	md->itsNumDeSitterObjectsDrawn	= 0;
	md->itsDeSitterCappedRows		= 0;

	//	Version 6.3.4:  what each placement shown asks of the pass over the tiles.
	//	A mesh may show while its center lies outside the view, by as much as the mesh reaches
	//	from its center.  A point's image has a size of its own on the screen, a star's with
	//	its spikes, so the objects of a kind that draws points (a quasar has its nucleus) are kept
	//	in every direction, and the GPU clips them just as it clips the tiles' points.
	//	(Version 6.3.2:  the mesh's reach is found for every kind, a quasar's halo and host galaxy
	//	too, as CollectDeSitterRows() also uses it to leave out the objects that lie wholly
	//	beyond the black end of the color range.)
	memset(theRequests, 0, sizeof(theRequests));
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if (theObjects == NULL || ! aFrame->itsShown[s])
			continue;

		t				= aFrame->itsKind[s];
		theFrustumFlag	= ! KindDrawsPoints(t);
		theKleinRadius	= 0.0;
		for (p = 0; p < NumObjectParts(t) && p < 2; p++)
		{
			thePartRadius = MeshSetKleinRadius(aFrame->itsMeshSets[s][p]);
			if (thePartRadius > theKleinRadius)
				theKleinRadius = thePartRadius;
		}
		theKleinRadius *= 1.0625;	//	a margin for rounding

		theRequests[s].itsWanted		= true;
		theRequests[s].itsLocation		= aFrame->itsLocation[s];
		theRequests[s].itsKleinRadius	= theKleinRadius;
		theRequests[s].itsInViewOnly	= theFrustumFlag;
	}
	theCollection = (theObjects != NULL ?
						CollectDeSitterRows(md, aViewMatrix, anImageSize.width, anImageSize.height,
							FieldOfViewZoomFactor(md->itsFieldOfView), theRequests, DE_SITTER_MAX_OBJECTS,
							true) :	//	version 6.3.5:  equally far objects keep their order (see SortDeSitterRow())
						NULL);

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if (theObjects == NULL || ! aFrame->itsShown[s])
		{
			aFrame->itsDeSitterSets[s] = nil;	//	let go of the buffers
			continue;
		}

		//	the row's objects near to far, with their matrices (none when the pass had no memory)
		theNumObjects = DeSitterRowObjects(theCollection, (ObjectSlot) s, theObjects, &theCappedFlag);
		if (s == ObjectSlotVertex)	//	for the Deep Tiling panel, as -writeAnchoredObjectsIntoBufferSet:… reports them
		{
			md->itsNumVertexObjectsDrawn	= theNumObjects;
			md->itsVertexObjectsCapped		= theCappedFlag;
		}
		md->itsNumDeSitterObjectsDrawn += theNumObjects;	//	version 6.3.2
		if (theCappedFlag)
			md->itsDeSitterCappedRows |= (uint32_t)1 << s;

		theSet = aFrame->itsDeSitterSets[s];
		if (theSet == nil)
		{
			theSet = MakeEmptyTilingBufferSet();
			aFrame->itsDeSitterSets[s] = theSet;
		}
		theSet->itsNumPlainTiles		= 0;
		theSet->itsNumReflectedTiles	= 0;
		theSet->itsTotalNumTiles		= 0;
		theSet->itsNumInvertedTiles		= 0;
		theSet->itsNumBands				= 0;

		//	Each buffer has room for all the objects (25% more when it has to grow;  see BufferOfLength()),
		//	and is let go when there are none.
		theVarietyFlag		= (aFrame->itsVarietyMode[s] != GPU_VARIETY_NONE);
		theMatricesLength	= theNumObjects * sizeof(simd_float4x4);
		theEntriesLength	= (theVarietyFlag ? theNumObjects * sizeof(uint32_t) : 0);
		theSet->itsPlainFrontToBackTilingBuffer		= BufferOfLength(itsDevice, theSet->itsPlainFrontToBackTilingBuffer,		theMatricesLength);
		theSet->itsReflectedFrontToBackTilingBuffer	= BufferOfLength(itsDevice, theSet->itsReflectedFrontToBackTilingBuffer,	theMatricesLength);
		theSet->itsFullBackToFrontTilingBuffer		= BufferOfLength(itsDevice, theSet->itsFullBackToFrontTilingBuffer,		theMatricesLength);
		theSet->itsPlainSeedBuffer					= BufferOfLength(itsDevice, theSet->itsPlainSeedBuffer,					theEntriesLength);
		theSet->itsReflectedSeedBuffer				= BufferOfLength(itsDevice, theSet->itsReflectedSeedBuffer,				theEntriesLength);
		theSet->itsFullSeedBuffer					= BufferOfLength(itsDevice, theSet->itsFullSeedBuffer,					theEntriesLength);
		if (theNumObjects == 0)
			continue;

		thePlainMatrices		= (simd_float4x4 *) [theSet->itsPlainFrontToBackTilingBuffer		contents];
		theReflectedMatrices	= (simd_float4x4 *) [theSet->itsReflectedFrontToBackTilingBuffer	contents];
		theFullMatrices			= (simd_float4x4 *) [theSet->itsFullBackToFrontTilingBuffer		contents];
		thePlainEntries			= (uint32_t *) [theSet->itsPlainSeedBuffer		contents];	//	NULL without variety
		theReflectedEntries		= (uint32_t *) [theSet->itsReflectedSeedBuffer	contents];
		theFullEntries			= (uint32_t *) [theSet->itsFullSeedBuffer		contents];
		if (thePlainMatrices == NULL || theReflectedMatrices == NULL || theFullMatrices == NULL
		 || (theVarietyFlag && (thePlainEntries == NULL || theReflectedEntries == NULL || theFullEntries == NULL)))
		{
			continue;	//	couldn't get the memory;  draw none of these objects
		}

		WriteDeSitterObjects(theObjects, theNumObjects,
			thePlainMatrices, theReflectedMatrices, theFullMatrices,
			thePlainEntries, theReflectedEntries, theFullEntries,
			&theNumPlain, &theNumReflected);

		theSet->itsNumPlainTiles		= theNumPlain;
		theSet->itsNumReflectedTiles	= theNumReflected;
		theSet->itsTotalNumTiles		= theNumObjects;

		//	The bands of depth for the partly transparent objects, with every galaxy cluster in full:
		//	an object of the view looks no smaller than its own size in radians, however far it is.
		theSet->itsNumBands = MAX_BANDS;
		DeSitterObjectBands(theObjects, theNumObjects, MAX_BANDS, theSet->itsBandEdges);
		for (b = 0; b < MAX_BANDS; b++)
			theSet->itsClusterLevels[b] = 0;
	}

	FreeDeSitterCollection(&theCollection);
	if (theObjects != NULL)
		free(theObjects);
}

//	Added November 2026:  point sources.
- (void)encodePointsWithEncoder:	(id<MTLRenderCommandEncoder>)aRenderEncoder
					pointBuffer:	(id<MTLBuffer>)aPointBuffer
					 pointCount:	(NSUInteger)aPointCount
						 tiling:	(TilingBufferSet *)aTilingBufferSet
			   differentPerTile:	(bool)aDifferentPerTileFlag		//	added November 2026 (version 5)
						  first:	(unsigned int)aFirst				//	added November 2026 (version 6.0.1)
					  spaceType:	(SpaceType)aSpaceType
							fog:	(bool)aFogFlag
{
	id<MTLRenderPipelineState>	thePipelineState	= nil;
	ObjectPlacementData			thePlacementData;
	bool						theFillFlag;	//	added December 2026 (version 6.1)
	unsigned int				theNumTiles,	//	added December 2026 (version 6.3.12) from here on
								theOffset;
	bool						theDenseFlag,
								theWideFlag,
								theWideMissing	= false;

	//	Added December 2026 (version 6.3.12):  a row of several per tile stops at the frame budget's depth,
	//	in the nearest itsDenseCut.itsNumTiles tiles, which come last in the back-to-front buffers,
	//	and reads its numbers in full where a fill word can't hold them;  without them it's left out.
	theNumTiles		= aTilingBufferSet->itsTotalNumTiles;
	theOffset		= 0;
	theDenseFlag	= [self denseDrawInTiling:aTilingBufferSet];
	theWideFlag		= (theDenseFlag && [self wideFillsInTiling:aTilingBufferSet missing:&theWideMissing]);
	if (theDenseFlag && aTilingBufferSet->itsDenseCut.itsNumTiles < theNumTiles)
	{
		theNumTiles	= aTilingBufferSet->itsDenseCut.itsNumTiles;
		theOffset	= aTilingBufferSet->itsTotalNumTiles - theNumTiles;
	}
	if (theWideFlag && theWideMissing)
		return;

	if (aPointBuffer == nil || aPointCount == 0 || theNumTiles == 0)
		return;
	if ((aDifferentPerTileFlag || VarietyNeedsSeeds(itsSlotPlacement.itsVarietyMode))	//	version 6.1:  or the variety's
	 && aTilingBufferSet->itsFullSeedBuffer == nil)
		return;

	if (aFogFlag)
	{
		switch (aSpaceType)
		{
			case SpaceSpherical:	thePipelineState = itsPointPipelineStateSphericalFog;	break;
			case SpaceFlat:			thePipelineState = itsPointPipelineStateEuclideanFog;	break;
			case SpaceHyperbolic:	thePipelineState = itsPointPipelineStateHyperbolicFog;	break;
			case SpaceNone:			thePipelineState = nil;									break;
		}
	}
	else
	{
		thePipelineState = itsPointPipelineStateNoFog;
	}
	//	Added December 2026 (version 6.1, step 8):  a star, with its own pipelines.
	if (itsSlotPlacement.itsSpikes != GPU_SPIKES_NONE)
	{
		if ( ! aFogFlag )
			thePipelineState = itsStarPipelineStateNoFog;
		else
		switch (aSpaceType)
		{
			case SpaceSpherical:	thePipelineState = itsStarPipelineStateSphericalFog;		break;
			case SpaceFlat:			thePipelineState = itsStarPipelineStateEuclideanFog;		break;
			case SpaceHyperbolic:	thePipelineState = itsStarPipelineStateHyperbolicFog;		break;
			case SpaceNone:			thePipelineState = nil;									break;
		}
	}

	if (thePipelineState == nil)
		return;

	[aRenderEncoder setRenderPipelineState:thePipelineState];
	[aRenderEncoder setCullMode:MTLCullModeNone];
	[aRenderEncoder setVertexBuffer:aPointBuffer
							offset:0
							atIndex:BufferIndexVertexAttributes];
	[aRenderEncoder setVertexBuffer:aTilingBufferSet->itsFullBackToFrontTilingBuffer
							offset:theOffset * sizeof(simd_float4x4)	//	version 6.3.12:  the nearest tiles, for a dense row
							atIndex:BufferIndexTilingGroup];

	//	Added November 2026 (version 5):  with points that differ from tile to tile,
	//	aPointBuffer holds the whole pool, and each tile's seed picks aPointCount of them.
	//	(Version 6.1:  and the tiles' fill words, unless the instances are the vertex objects.)
	//	(Version 6.3.12:  or the row's numbers in full, which hold only the nearest tiles.)
	if (theWideFlag)
		theFillFlag = [self bindFillsForTiling:aTilingBufferSet buffer:aTilingBufferSet->itsFullWideFillBuffers[itsDenseRow]
							from:0 encoder:aRenderEncoder];
	else
		theFillFlag = [self bindFillsForTiling:aTilingBufferSet buffer:aTilingBufferSet->itsFullFillBuffer
							from:theOffset encoder:aRenderEncoder];
	thePlacementData						= itsSlotPlacement;	//	version 6.0.1:  the luminosity, size and color
	thePlacementData.itsCount				= 0;
	thePlacementData.itsDifferentPerTile	= (aDifferentPerTileFlag ? 1 : 0);
	thePlacementData.itsFirst				= aFirst;
	thePlacementData.itsFillFlags			= (theFillFlag ? (theWideFlag ? 1u | GPU_TILE_FILL_WIDE : 1u) : 0u);	//	version 6.3.12:  wide
	[aRenderEncoder setVertexBytes:&thePlacementData length:sizeof(thePlacementData) atIndex:BufferIndexPlacementData];
	if (aDifferentPerTileFlag || VarietyNeedsSeeds(itsSlotPlacement.itsVarietyMode))	//	version 6.1:  or the variety's
		[aRenderEncoder setVertexBuffer:aTilingBufferSet->itsFullSeedBuffer offset:theOffset * sizeof(uint32_t) atIndex:BufferIndexTileSeeds];

	if (itsSlotPlacement.itsSpikes != GPU_SPIKES_NONE)	//	version 6.1, step 8:  a star is blended, and writes no depth
		[aRenderEncoder setDepthStencilState:[self transparentDepthStencilStateForSpace:aSpaceType]];	//	version 6.3.1:  for the space
	[aRenderEncoder drawPrimitives:	MTLPrimitiveTypePoint
						vertexStart:	0
						vertexCount:	aPointCount
					  instanceCount:	theNumTiles];	//	version 6.3.12:  was itsTotalNumTiles
	if (itsSlotPlacement.itsSpikes != GPU_SPIKES_NONE)
		[aRenderEncoder setDepthStencilState:[self depthStencilStateForSpace:aSpaceType]];

	thePlacementData = itsSlotPlacement;	//	version 6.0.1
	[aRenderEncoder setVertexBytes:&thePlacementData length:sizeof(thePlacementData) atIndex:BufferIndexPlacementData];
}

- (void)adjustSizeOfMesh:	(Mesh *)aMesh
	   vertexBufferBytes:	(NSUInteger)aRequiredVertexBufferLengthInBytes
		indexBufferBytes:	(NSUInteger)aRequiredIndexBufferLengthInBytes
{
	//	vertex buffer

	if (aRequiredVertexBufferLengthInBytes > 0)
	{
		if (aMesh->itsVertexBuffer == nil
		 || [aMesh->itsVertexBuffer length] != aRequiredVertexBufferLengthInBytes)
		{
			aMesh->itsVertexBuffer = [itsDevice
				newBufferWithLength:	aRequiredVertexBufferLengthInBytes
				options:				MTLResourceStorageModeShared];
		}
	}
	else
	{
		aMesh->itsVertexBuffer = nil;
	}

	//	index buffer
	
	if (aRequiredIndexBufferLengthInBytes > 0)
	{
		if (aMesh->itsIndexBuffer == nil
		 || [aMesh->itsIndexBuffer length] != aRequiredIndexBufferLengthInBytes)
		{
			aMesh->itsIndexBuffer = [itsDevice
				newBufferWithLength:	aRequiredIndexBufferLengthInBytes
				options:				MTLResourceStorageModeShared];
		}
	}
	else
	{
		aMesh->itsIndexBuffer = nil;
	}
}


@end


static id<MTLRenderPipelineState> MakePipelineState(
	id<MTLDevice>			aDevice,
	MTLPixelFormat			aColorPixelFormat,
	id<MTLLibrary>			aGPUFunctionLibrary,
	bool					aMultisamplingFlag,
	ShaderFogAndClipBoxType	aShaderFogAndClipBoxType,
	bool					aCubeMapFlag,
	bool					anAlphaBlendingFlag,
	unsigned int			aShading)	//	added November 2026 (version 4):  the elliptical galaxy's (version 6.1, step 8:  or the irregular galaxy's)
{
	MTLFunctionConstantValues	*theCompileTimeConstants;
	uint32_t					theFogAndClipBoxType;
	uint8_t						theCubeMapFlag;
	id<MTLFunction>				theGPUVertexFunction,
								theGPUFragmentFunction;
	NSError						*theError;
	MTLVertexDescriptor			*theVertexDescriptor;
	MTLRenderPipelineDescriptor	*thePipelineDescriptor;
	id<MTLRenderPipelineState>	thePipelineState;

#if defined(SHAPE_OF_SPACE_CH_7)
	uint32_t					theShapeOfSpaceFigure	= 70;	//	various figures in Chapter 7
#elif defined(SHAPE_OF_SPACE_CH_15)	//	Fig 15.4
	uint32_t					theShapeOfSpaceFigure	= 154;	//	figure 15.4
#elif (SHAPE_OF_SPACE_CH_16 == 3)	//	Fig 16.3
	uint32_t					theShapeOfSpaceFigure	= 163;	//	figure 16.3
#elif (SHAPE_OF_SPACE_CH_16 == 6)	//	Fig 16.6
	uint32_t					theShapeOfSpaceFigure	= 166;	//	figure 16.6
#else
	uint32_t					theShapeOfSpaceFigure	= 0;	//	not making a Shape of Space figure
#endif

	//	GPU functions

	theCompileTimeConstants	= [[MTLFunctionConstantValues alloc] init];
	theFogAndClipBoxType	= aShaderFogAndClipBoxType;	//	copy to 32-bit variable, don't assume that aShaderFogAndClipBoxType is 32-bit
	theCubeMapFlag			= aCubeMapFlag;				//	copy to  8-bit variable, don't assume that aCubeMapFlag is 8-bit
	[theCompileTimeConstants setConstantValue:&theFogAndClipBoxType		type:MTLDataTypeUInt withName:@"gFogAndClipBoxType"	];
	[theCompileTimeConstants setConstantValue:&theCubeMapFlag			type:MTLDataTypeBool withName:@"gUseCubeMap"		];
	[theCompileTimeConstants setConstantValue:&theShapeOfSpaceFigure	type:MTLDataTypeUInt withName:@"gShapeOfSpaceFigure"];
	if (aShading == ShadingElliptical)	//	added November 2026 (version 4); the constant is optional, see the .metal file
	{
		uint8_t	theEllipticalFlag = 1;
		[theCompileTimeConstants setConstantValue:&theEllipticalFlag type:MTLDataTypeBool withName:@"gEllipticalGalaxyValue"];
	}
	if (aShading == ShadingIrregular)	//	added December 2026 (version 6.1, step 8); optional too
	{
		uint8_t	theIrregularFlag = 1;
		[theCompileTimeConstants setConstantValue:&theIrregularFlag type:MTLDataTypeBool withName:@"gIrregularGalaxyValue"];
	}
	if (aShading == ShadingDot)	//	added December 2026 (version 6.3.9); optional too
	{
		uint8_t	theDotFlag = 1;
		[theCompileTimeConstants setConstantValue:&theDotFlag type:MTLDataTypeBool withName:@"gDotModeValue"];
	}
	theGPUVertexFunction	= [aGPUFunctionLibrary newFunctionWithName:@"CurvedSpacesVertexFunction"
								constantValues:theCompileTimeConstants error:&theError];
	if (aShading == ShadingDot)	//	version 6.3.9:  the dots' own fragment function, which takes no constants
		theGPUFragmentFunction	= [aGPUFunctionLibrary newFunctionWithName:@"CurvedSpacesDotFragmentFunction"];
	else
		theGPUFragmentFunction	= [aGPUFunctionLibrary newFunctionWithName:@"CurvedSpacesFragmentFunction"
									constantValues:theCompileTimeConstants error:&theError];
	if (aShading == ShadingDot && (theGPUVertexFunction == nil || theGPUFragmentFunction == nil))
		return nil;	//	no dots (see -makeEllipticalPipelineStatesWithLibrary:)

	//	vertex descriptor

	theVertexDescriptor = [MTLVertexDescriptor vertexDescriptor];

	[[theVertexDescriptor attributes][VertexAttributePosition] setFormat:MTLVertexFormatFloat4];
	[[theVertexDescriptor attributes][VertexAttributePosition] setBufferIndex:BufferIndexVertexAttributes];
	[[theVertexDescriptor attributes][VertexAttributePosition] setOffset:offsetof(CurvedSpacesVertexData, pos)];

	[[theVertexDescriptor attributes][VertexAttributeTexCoords] setFormat:MTLVertexFormatFloat3];
	[[theVertexDescriptor attributes][VertexAttributeTexCoords] setBufferIndex:BufferIndexVertexAttributes];
	[[theVertexDescriptor attributes][VertexAttributeTexCoords] setOffset:offsetof(CurvedSpacesVertexData, tex)];

	[[theVertexDescriptor attributes][VertexAttributeColor] setFormat:MTLVertexFormatHalf4];
	[[theVertexDescriptor attributes][VertexAttributeColor] setBufferIndex:BufferIndexVertexAttributes];
	[[theVertexDescriptor attributes][VertexAttributeColor] setOffset:offsetof(CurvedSpacesVertexData, col)];

	[[theVertexDescriptor layouts][BufferIndexVertexAttributes] setStepFunction:MTLVertexStepFunctionPerVertex];
	[[theVertexDescriptor layouts][BufferIndexVertexAttributes] setStride:sizeof(CurvedSpacesVertexData)];

	//	pipeline state

	thePipelineDescriptor = [[MTLRenderPipelineDescriptor alloc] init];
	[thePipelineDescriptor setLabel:@"Curved Spaces render pipeline"];
	[thePipelineDescriptor setSampleCount:(aMultisamplingFlag ? METAL_MULTISAMPLING_NUM_SAMPLES : 1)];
	[thePipelineDescriptor setVertexFunction:  theGPUVertexFunction  ];
	[thePipelineDescriptor setFragmentFunction:theGPUFragmentFunction];
	[thePipelineDescriptor setVertexDescriptor:theVertexDescriptor];
	[[thePipelineDescriptor colorAttachments][0] setPixelFormat:aColorPixelFormat];
	[thePipelineDescriptor setDepthAttachmentPixelFormat:MTLPixelFormatDepth32Float];
	[thePipelineDescriptor setStencilAttachmentPixelFormat:MTLPixelFormatInvalid];	//	redundant -- this is the default

	//	Alpha blending determines how the final fragment
	//	blends in with the previous color buffer contents.
	//	For opaque surfaces we may disable blending.
	//	For partially transparent surfaces we may enable blending
	//	but must take care to draw the scene in back-to-front order.
	if (anAlphaBlendingFlag)
	{
		//	The comment accompanying the definition of PREMULTIPLY_RGBA()
		//	explains the (1, 1 - α) blend factors.
		[[thePipelineDescriptor colorAttachments][0] setBlendingEnabled:YES];
		[[thePipelineDescriptor colorAttachments][0] setRgbBlendOperation:MTLBlendOperationAdd];
		[[thePipelineDescriptor colorAttachments][0] setAlphaBlendOperation:MTLBlendOperationAdd];
		[[thePipelineDescriptor colorAttachments][0] setSourceRGBBlendFactor:MTLBlendFactorOne];
		[[thePipelineDescriptor colorAttachments][0] setSourceAlphaBlendFactor:MTLBlendFactorOne];
		[[thePipelineDescriptor colorAttachments][0] setDestinationRGBBlendFactor:MTLBlendFactorOneMinusSourceAlpha];
		[[thePipelineDescriptor colorAttachments][0] setDestinationAlphaBlendFactor:MTLBlendFactorOneMinusSourceAlpha];
	}
	else
	{
		[[thePipelineDescriptor colorAttachments][0] setBlendingEnabled:NO];	//	redundant -- this is the default
	}

	thePipelineState = [aDevice newRenderPipelineStateWithDescriptor:thePipelineDescriptor error:NULL];
	
	return thePipelineState;
}


//	Added November 2026:  point sources.
static id<MTLRenderPipelineState> MakePointPipelineState(
	id<MTLDevice>			aDevice,
	MTLPixelFormat			aColorPixelFormat,
	id<MTLLibrary>			aGPUFunctionLibrary,
	bool					aMultisamplingFlag,
	ShaderFogAndClipBoxType	aShaderFogAndClipBoxType)
{
	MTLFunctionConstantValues	*theCompileTimeConstants;
	uint32_t					theFogAndClipBoxType;
	id<MTLFunction>				theGPUVertexFunction,
								theGPUFragmentFunction;
	NSError						*theError	= nil;
	MTLRenderPipelineDescriptor	*thePipelineDescriptor;

	theCompileTimeConstants	= [[MTLFunctionConstantValues alloc] init];
	theFogAndClipBoxType	= aShaderFogAndClipBoxType;	//	copy to 32-bit variable
	[theCompileTimeConstants setConstantValue:&theFogAndClipBoxType type:MTLDataTypeUInt withName:@"gFogAndClipBoxType"];
	theGPUVertexFunction	= [aGPUFunctionLibrary newFunctionWithName:@"CurvedSpacesPointVertexFunction"
								constantValues:theCompileTimeConstants error:&theError];
	theGPUFragmentFunction	= [aGPUFunctionLibrary newFunctionWithName:@"CurvedSpacesPointFragmentFunction"];
	if (theGPUVertexFunction == nil || theGPUFragmentFunction == nil)
		return nil;

	thePipelineDescriptor = [[MTLRenderPipelineDescriptor alloc] init];
	[thePipelineDescriptor setLabel:@"Curved Spaces point-source pipeline"];
	[thePipelineDescriptor setSampleCount:(aMultisamplingFlag ? METAL_MULTISAMPLING_NUM_SAMPLES : 1)];
	[thePipelineDescriptor setVertexFunction:  theGPUVertexFunction  ];
	[thePipelineDescriptor setFragmentFunction:theGPUFragmentFunction];
	[thePipelineDescriptor setInputPrimitiveTopology:MTLPrimitiveTopologyClassPoint];
	[[thePipelineDescriptor colorAttachments][0] setPixelFormat:aColorPixelFormat];
	[[thePipelineDescriptor colorAttachments][0] setBlendingEnabled:NO];
	[thePipelineDescriptor setDepthAttachmentPixelFormat:MTLPixelFormatDepth32Float];
	[thePipelineDescriptor setStencilAttachmentPixelFormat:MTLPixelFormatInvalid];

	return [aDevice newRenderPipelineStateWithDescriptor:thePipelineDescriptor error:NULL];
}

//	Added December 2026 (version 6.1, step 8):  the stars' pipeline:  the points' vertex function with
//	the star's fragment function, blending premultiplied colors (see CurvedSpacesStarFragmentFunction).
static id<MTLRenderPipelineState> MakeStarPipelineState(
	id<MTLDevice>			aDevice,
	MTLPixelFormat			aColorPixelFormat,
	id<MTLLibrary>			aGPUFunctionLibrary,
	bool					aMultisamplingFlag,
	ShaderFogAndClipBoxType	aShaderFogAndClipBoxType)
{
	MTLFunctionConstantValues	*theCompileTimeConstants;
	uint32_t					theFogAndClipBoxType;
	id<MTLFunction>				theGPUVertexFunction,
								theGPUFragmentFunction;
	NSError						*theError	= nil;
	MTLRenderPipelineDescriptor	*thePipelineDescriptor;

	theCompileTimeConstants	= [[MTLFunctionConstantValues alloc] init];
	theFogAndClipBoxType	= aShaderFogAndClipBoxType;	//	copy to 32-bit variable
	[theCompileTimeConstants setConstantValue:&theFogAndClipBoxType type:MTLDataTypeUInt withName:@"gFogAndClipBoxType"];
	theGPUVertexFunction	= [aGPUFunctionLibrary newFunctionWithName:@"CurvedSpacesPointVertexFunction"
								constantValues:theCompileTimeConstants error:&theError];
	theGPUFragmentFunction	= [aGPUFunctionLibrary newFunctionWithName:@"CurvedSpacesStarFragmentFunction"];
	if (theGPUVertexFunction == nil || theGPUFragmentFunction == nil)
		return nil;

	thePipelineDescriptor = [[MTLRenderPipelineDescriptor alloc] init];
	[thePipelineDescriptor setLabel:@"Curved Spaces star pipeline"];
	[thePipelineDescriptor setSampleCount:(aMultisamplingFlag ? METAL_MULTISAMPLING_NUM_SAMPLES : 1)];
	[thePipelineDescriptor setVertexFunction:  theGPUVertexFunction  ];
	[thePipelineDescriptor setFragmentFunction:theGPUFragmentFunction];
	[thePipelineDescriptor setInputPrimitiveTopology:MTLPrimitiveTopologyClassPoint];
	[[thePipelineDescriptor colorAttachments][0] setPixelFormat:aColorPixelFormat];
	[[thePipelineDescriptor colorAttachments][0] setBlendingEnabled:YES];
	[[thePipelineDescriptor colorAttachments][0] setRgbBlendOperation:MTLBlendOperationAdd];
	[[thePipelineDescriptor colorAttachments][0] setAlphaBlendOperation:MTLBlendOperationAdd];
	[[thePipelineDescriptor colorAttachments][0] setSourceRGBBlendFactor:MTLBlendFactorOne];
	[[thePipelineDescriptor colorAttachments][0] setSourceAlphaBlendFactor:MTLBlendFactorOne];
	[[thePipelineDescriptor colorAttachments][0] setDestinationRGBBlendFactor:MTLBlendFactorOneMinusSourceAlpha];
	[[thePipelineDescriptor colorAttachments][0] setDestinationAlphaBlendFactor:MTLBlendFactorOneMinusSourceAlpha];
	[thePipelineDescriptor setDepthAttachmentPixelFormat:MTLPixelFormatDepth32Float];
	[thePipelineDescriptor setStencilAttachmentPixelFormat:MTLPixelFormatInvalid];

	return [aDevice newRenderPipelineStateWithDescriptor:thePipelineDescriptor error:NULL];
}

//	Added November 2026 (version 6.0.1):  the legend's pipeline, with premultiplied-alpha blending.
static id<MTLRenderPipelineState> MakeLegendPipelineState(
	id<MTLDevice>		aDevice,
	MTLPixelFormat		aColorPixelFormat,
	id<MTLLibrary>		aGPUFunctionLibrary,
	bool				aMultisamplingFlag)
{
	id<MTLFunction>					theGPUVertexFunction,
									theGPUFragmentFunction;
	MTLRenderPipelineDescriptor		*thePipelineDescriptor;
	MTLRenderPipelineColorAttachmentDescriptor	*theColorAttachment;

	theGPUVertexFunction	= [aGPUFunctionLibrary newFunctionWithName:@"CurvedSpacesLegendVertexFunction"];
	theGPUFragmentFunction	= [aGPUFunctionLibrary newFunctionWithName:@"CurvedSpacesLegendFragmentFunction"];
	if (theGPUVertexFunction == nil || theGPUFragmentFunction == nil)
		return nil;

	thePipelineDescriptor = [[MTLRenderPipelineDescriptor alloc] init];
	[thePipelineDescriptor setLabel:@"Curved Spaces legend pipeline"];
	[thePipelineDescriptor setSampleCount:(aMultisamplingFlag ? METAL_MULTISAMPLING_NUM_SAMPLES : 1)];
	[thePipelineDescriptor setVertexFunction:  theGPUVertexFunction  ];
	[thePipelineDescriptor setFragmentFunction:theGPUFragmentFunction];
	[thePipelineDescriptor setInputPrimitiveTopology:MTLPrimitiveTopologyClassTriangle];
	theColorAttachment = [thePipelineDescriptor colorAttachments][0];
	[theColorAttachment setPixelFormat:aColorPixelFormat];
	[theColorAttachment setBlendingEnabled:YES];
	[theColorAttachment setRgbBlendOperation:MTLBlendOperationAdd];
	[theColorAttachment setAlphaBlendOperation:MTLBlendOperationAdd];
	[theColorAttachment setSourceRGBBlendFactor:MTLBlendFactorOne];
	[theColorAttachment setSourceAlphaBlendFactor:MTLBlendFactorOne];
	[theColorAttachment setDestinationRGBBlendFactor:MTLBlendFactorOneMinusSourceAlpha];
	[theColorAttachment setDestinationAlphaBlendFactor:MTLBlendFactorOneMinusSourceAlpha];
	[thePipelineDescriptor setDepthAttachmentPixelFormat:MTLPixelFormatDepth32Float];
	[thePipelineDescriptor setStencilAttachmentPixelFormat:MTLPixelFormatInvalid];

	return [aDevice newRenderPipelineStateWithDescriptor:thePipelineDescriptor error:NULL];
}

//	Added November 2026 (version 6.0.1):  the legend's image.
#define LEGEND_PADDING_EM			0.55
#define LEGEND_LINE_SPACING_EM		1.25
#define LEGEND_CORNER_EM			0.45
#define LEGEND_SUBSCRIPT_SCALE		0.70
#define LEGEND_SUBSCRIPT_DROP_EM	0.16
#define LEGEND_BACKING_ALPHA_DARK	0.55
#define LEGEND_BACKING_ALPHA_LIGHT	0.75

static NSArray<NSArray *> *LegendRuns(
	NSString	*aLine)
{
	//	The line as runs @[text, @(subscript?)], with "r_max", "z_max" and "D_0" set as r, z and D
	//	with subscripts "max", "max" and "0".
	NSArray<NSArray<NSString *> *>	*theTokens	= @[@[@"r_max", @"r", @"max"], @[@"z_max", @"z", @"max"], @[@"D_0", @"D", @"0"], @[@"D_L", @"D", @"L"]];	//	D_L:  version 6.1.1
	NSMutableArray<NSArray *>		*theRuns	= [NSMutableArray array];
	NSUInteger						theStart	= 0,
									theLength	= [aLine length];
	NSRange							theFound,
									theBest;
	NSArray<NSString *>				*theToken,
									*theBestToken;

	while (theStart < theLength)
	{
		theBest			= NSMakeRange(NSNotFound, 0);
		theBestToken	= nil;
		for (theToken in theTokens)
		{
			theFound = [aLine rangeOfString:theToken[0] options:0 range:NSMakeRange(theStart, theLength - theStart)];
			if (theFound.location != NSNotFound && (theBest.location == NSNotFound || theFound.location < theBest.location))
			{
				theBest			= theFound;
				theBestToken	= theToken;
			}
		}
		if (theBestToken == nil)
		{
			[theRuns addObject:@[[aLine substringFromIndex:theStart], @NO]];
			break;
		}
		if (theBest.location > theStart)
			[theRuns addObject:@[[aLine substringWithRange:NSMakeRange(theStart, theBest.location - theStart)], @NO]];
		[theRuns addObject:@[theBestToken[1], @NO]];
		[theRuns addObject:@[theBestToken[2], @YES]];
		theStart = theBest.location + theBest.length;
	}

	return theRuns;
}

CGImageRef CreateLegendImage(
	NSString	*aText,					//	lines separated by newlines (see LegendText())
	double		aFontSizePx,
	bool		aLightBackgroundFlag,	//	dark text on a light backing?
	double		aMaxWidthPx)			//	longer lines without subscripts wrap
{
	CTFontRef						theFont,
									theSubscriptFont;
	CGColorSpaceRef					theColorSpace;
	CGColorRef						theTextColor;
	CGFloat							theTextComponents[4],
									theAscent,
									theDescent,
									thePadding,
									theLineSpacing,
									theWidth,
									theMaxWidth,
									theX,
									theY,
									theIndent;
	NSMutableArray<NSArray *>		*theVisualLines;	//	each an array of @[CTLine, @(subscript?), @(width)]
	NSMutableArray<NSArray *>		*theVisualLine;
	NSArray<NSArray *>				*theRuns;
	NSArray							*theRun;
	NSAttributedString				*theString;
	CTTypesetterRef					theTypesetter;
	CTLineRef						theCTLine;
	CFIndex							theStart,
									theCount,
									theLength;
	size_t							theImageWidth,
									theImageHeight;
	CGContextRef					theContext;
	CGPathRef						theBacking;
	CGImageRef						theImage;
	NSUInteger						i;

	if (aText == nil || [aText length] == 0 || !(aFontSizePx > 0.0))
		return NULL;
	if (aMaxWidthPx < 12.0 * aFontSizePx)
		aMaxWidthPx = 12.0 * aFontSizePx;

	theFont = CTFontCreateUIFontForLanguage(kCTFontUIFontSystem, aFontSizePx, NULL);
	if (theFont == NULL)
		return NULL;
	theSubscriptFont		= CTFontCreateCopyWithAttributes(theFont, LEGEND_SUBSCRIPT_SCALE * aFontSizePx, NULL, NULL);
	theColorSpace			= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	theTextComponents[0]	= theTextComponents[1] = theTextComponents[2] = (aLightBackgroundFlag ? 0.0 : 1.0);
	theTextComponents[3]	= 1.0;
	theTextColor			= CGColorCreate(theColorSpace, theTextComponents);

	//	Lay out the lines.
	theVisualLines = [NSMutableArray array];
	for (NSString *theLine in [aText componentsSeparatedByString:@"\n"])
	{
		theRuns = LegendRuns(theLine);
		if ([theRuns count] <= 1)
		{
			theString = [[NSAttributedString alloc] initWithString:theLine attributes:@{
							(id)kCTFontAttributeName:				(__bridge id)theFont,
							(id)kCTForegroundColorAttributeName:	(__bridge id)theTextColor}];
			theTypesetter	= CTTypesetterCreateWithAttributedString((__bridge CFAttributedStringRef)theString);
			theLength		= (CFIndex) [theLine length];
			theStart		= 0;
			do
			{
				//	A continuation line gets a hanging indent of one em.
				theIndent	= (theStart > 0 ? round(aFontSizePx) : 0.0);
				theCount	= (theLength > theStart ? CTTypesetterSuggestLineBreak(theTypesetter, theStart, aMaxWidthPx - theIndent) : 0);
				if (theCount <= 0)
					theCount = theLength - theStart;
				theCTLine	= CTTypesetterCreateLine(theTypesetter, CFRangeMake(theStart, theCount));
				theWidth	= CTLineGetTypographicBounds(theCTLine, NULL, NULL, NULL) - CTLineGetTrailingWhitespaceWidth(theCTLine);
				[theVisualLines addObject:(theIndent > 0.0 ?
					@[@[[NSNull null], @NO, @(theIndent)], @[CFBridgingRelease(theCTLine), @NO, @(theWidth)]] :
					@[@[CFBridgingRelease(theCTLine), @NO, @(theWidth)]])];
				theStart += theCount;
			} while (theStart < theLength);
			CFRelease(theTypesetter);
		}
		else
		{
			theVisualLine = [NSMutableArray array];
			for (theRun in theRuns)
			{
				theString = [[NSAttributedString alloc] initWithString:theRun[0] attributes:@{
								(id)kCTFontAttributeName:				(__bridge id)([theRun[1] boolValue] ? theSubscriptFont : theFont),
								(id)kCTForegroundColorAttributeName:	(__bridge id)theTextColor}];
				theCTLine	= CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)theString);
				theWidth	= CTLineGetTypographicBounds(theCTLine, NULL, NULL, NULL);
				[theVisualLine addObject:@[CFBridgingRelease(theCTLine), theRun[1], @(theWidth)]];
			}
			[theVisualLines addObject:theVisualLine];
		}
	}

	//	The image's size.
	theAscent		= CTFontGetAscent(theFont);
	theDescent		= CTFontGetDescent(theFont);
	thePadding		= round(LEGEND_PADDING_EM * aFontSizePx);
	theLineSpacing	= round(LEGEND_LINE_SPACING_EM * aFontSizePx);
	theMaxWidth		= 0.0;
	for (theVisualLine in theVisualLines)
	{
		theWidth = 0.0;
		for (theRun in theVisualLine)
			theWidth += [theRun[2] doubleValue];
		theMaxWidth = fmax(theMaxWidth, theWidth);
	}
	theImageWidth	= (size_t) ceil(theMaxWidth + 2.0 * thePadding);
	theImageHeight	= (size_t) ceil(2.0 * thePadding + theAscent + theDescent + ([theVisualLines count] - 1) * theLineSpacing);

	//	The backing, then the text.
	theContext = CGBitmapContextCreate(NULL, theImageWidth, theImageHeight, 8, 0, theColorSpace,
					(uint32_t) kCGImageAlphaPremultipliedLast | (uint32_t) kCGBitmapByteOrder32Big);
	theImage = NULL;
	if (theContext != NULL)
	{
		CGContextClearRect(theContext, CGRectMake(0.0, 0.0, theImageWidth, theImageHeight));
		theBacking = CGPathCreateWithRoundedRect(CGRectMake(0.0, 0.0, theImageWidth, theImageHeight),
						LEGEND_CORNER_EM * aFontSizePx, LEGEND_CORNER_EM * aFontSizePx, NULL);
		CGContextAddPath(theContext, theBacking);
		if (aLightBackgroundFlag)
			CGContextSetRGBFillColor(theContext, 1.0, 1.0, 1.0, LEGEND_BACKING_ALPHA_LIGHT);
		else
			CGContextSetRGBFillColor(theContext, 0.0, 0.0, 0.0, LEGEND_BACKING_ALPHA_DARK);
		CGContextFillPath(theContext);
		CGPathRelease(theBacking);

		CGContextSetShouldSmoothFonts(theContext, false);	//	the backing is translucent
		CGContextSetTextMatrix(theContext, CGAffineTransformIdentity);
		theY = theImageHeight - thePadding - theAscent;
		for (i = 0; i < [theVisualLines count]; i++)
		{
			theX = thePadding;
			for (theRun in theVisualLines[i])
			{
				if (theRun[0] != [NSNull null])	//	not an indent
				{
					CGContextSetTextPosition(theContext, theX,
						theY - i * theLineSpacing - ([theRun[1] boolValue] ? LEGEND_SUBSCRIPT_DROP_EM * aFontSizePx : 0.0));
					CTLineDraw((__bridge CTLineRef) theRun[0], theContext);
				}
				theX += [theRun[2] doubleValue];
			}
		}
		theImage = CGBitmapContextCreateImage(theContext);
		CGContextRelease(theContext);
	}

	CGColorRelease(theTextColor);
	CGColorSpaceRelease(theColorSpace);
	CFRelease(theSubscriptFont);
	CFRelease(theFont);

	return theImage;
}

//	Added November 2026:  the object-size slider.
static simd_float4 ScaleCenterpieceVertex(
	simd_float4	aPosition,	//	projective coordinates, typically with w = 1
	double		aScale,
	SpaceType	aSpaceType)
{
	//	Dilate the centerpiece about its own center by the factor aScale,
	//	measuring distances in the space's own geometry.
	double	x,
			y,
			z,
			w,
			k,
			r,
			f;

	if (aScale == 1.0)
		return aPosition;	//	Weeks's original vertex, unchanged

	x = aPosition.x;
	y = aPosition.y;
	z = aPosition.z;
	w = aPosition.w;
	if (w <= 0.0)
		return aPosition;

	//	Distance from the center in the projective model
	//	(the Klein model in hyperbolic space).
	k = sqrt(x*x + y*y + z*z) / w;
	if (k <= 0.0)
		return aPosition;

	switch (aSpaceType)
	{
		case SpaceHyperbolic:
			//	The point at distance atanh(k) moves to distance r = aScale * atanh(k),
			//	written as (sinh(r) u, cosh(r)) on the hyperboloid.
			r = aScale * atanh(fmin(k, 0.999999));
			f = sinh(r) / (k * w);
			return (simd_float4){(float)(f*x), (float)(f*y), (float)(f*z), (float)cosh(r)};

		case SpaceSpherical:
			//	The point at distance atan(k) moves to distance r = aScale * atan(k),
			//	written as (sin(r) u, cos(r)) on the 3-sphere.
			r = fmin(aScale * atan(k), 0.49 * PI);
			f = sin(r) / (k * w);
			return (simd_float4){(float)(f*x), (float)(f*y), (float)(f*z), (float)cos(r)};

		case SpaceFlat:
		case SpaceNone:
		default:
			return (simd_float4){(float)(aScale*x), (float)(aScale*y), (float)(aScale*z), (float)w};
	}
}


static TilingBufferSet *MakeEmptyTilingBufferSet(void)
{
	TilingBufferSet	*theTilingBufferSet;
	
	theTilingBufferSet = [[TilingBufferSet alloc] init];

	theTilingBufferSet->itsNumPlainTiles		= 0;
	theTilingBufferSet->itsNumReflectedTiles	= 0;
	theTilingBufferSet->itsTotalNumTiles		= 0;

	theTilingBufferSet->itsPlainFrontToBackTilingBuffer		= nil;
	theTilingBufferSet->itsReflectedFrontToBackTilingBuffer	= nil;
	theTilingBufferSet->itsFullBackToFrontTilingBuffer		= nil;

	return theTilingBufferSet;
}


static MeshSet *MakeEmptyMeshSet(void)
{
	MeshSet			*theMeshSet;
	unsigned int	i;
	
	theMeshSet = [[MeshSet alloc] init];

	for (i = 0; i < MAX_NUM_LOD_LEVELS; i++)
		theMeshSet->itsMeshes[i] = nil;
	
	return theMeshSet;
}

static Mesh *MakeEmptyMesh(void)
{
	Mesh	*theMesh;
	
	theMesh = [[Mesh alloc] init];

	theMesh->itsNumFacets		= 0;
	theMesh->itsVertexBuffer	= nil;
	theMesh->itsIndexBuffer		= nil;
	theMesh->itsCubeMapFlag		= false;
	theMesh->itsEllipticalFlag	= false;	//	added November 2026 (version 4)
	theMesh->itsNoDepthWriteFlag	= false;	//	added November 2026 (version 5)
	theMesh->itsIrregularFlag	= false;	//	added December 2026 (version 6.1, step 8)
	
	return theMesh;
}

static void RefreshDirichletWalls(
	MeshSet			*aMeshSet,	//	output;  ≠ nil, but the Meshes within it may be nil
	id<MTLDevice>	aDevice,	//	input
	ModelData		*md)		//	input
{
	unsigned int	theNumMeshVertices				= 0;
	double			(*theMeshVertexPositions)[4]	= NULL,
					(*theMeshVertexTexCoords)[3]	= NULL,	//	last tex coord is always zero, because we don't use a cube map texture
					(*theMeshVertexColors)[4]		= NULL;	//	premultiplied alpha
	unsigned int	theNumMeshFacets				= 0,
					(*theMeshFacets)[3]				= NULL,
					theLevel;


	//	itsMeshes[0] should be present iff
	//
	//		a Dirichlet domain is present
	//	and
	//		the aperture is at least partly closed.
	//
	if (md->itsDirichletDomain == NULL	//	Dirichlet domain not present
	 || md->itsAperture == 1.0)			//	aperture fully open (meaning walls are completely invisible)
	{
		aMeshSet->itsMeshes[0] = nil;
	}
	else	//	Dirichlet domain is present and visible
	{
		//	Create a mesh for the Dirichlet domain
		//	with windows cut in its walls.
		MakeDirichletMesh(	md->itsDirichletDomain,
							md->itsAperture,
							md->itsShowColorCoding,
							&theNumMeshVertices,
							&theMeshVertexPositions,
							&theMeshVertexTexCoords,
							&theMeshVertexColors,
							&theNumMeshFacets,
							&theMeshFacets);

		//	The Dirichlet domain walls are kept in a single Mesh object,
		//	(containing one vertex buffer and one index buffer),
		//	not a series of "inflight" Mesh objects.
		//	So we must be careful not to modify a buffer
		//	that the GPU might currently be using.
		//	To rigorously avoid trouble, let's create a new Mesh object
		//	each time RefreshDirichletWalls() gets called.
		//	This may be less efficient, but users spend only
		//	a small amount of time adjusting the aperture size,
		//	so the inefficiency is unlikely to be significant.
		//
		//		Comment:  Standard practice seems to be
		//		to recycle the "inflight" buffers used for uniforms
		//		and other data that changes once per frame,
		//		but to be honest I don't understand why
		//		the time required to re-allocate those buffers
		//		once per frame wouldn't be trivial.
		//		(Maybe things are more complicated with
		//		managed buffers that must be coordinated
		//		between the CPU and the GPU, even if
		//		buffers in shared memory could be allocated quickly?)
		//
		aMeshSet->itsMeshes[0] = MakeMeshFromArrays(
									aDevice,
									theNumMeshVertices,
									theMeshVertexPositions,
									theMeshVertexTexCoords,
									theMeshVertexColors,
									theNumMeshFacets,
									theMeshFacets,
									false);	//	traditional texture (not a cube map)
		
		//	Free the Dirichlet mesh data.
		FreeDirichletMesh(	&theNumMeshVertices,
							&theMeshVertexPositions,
							&theMeshVertexTexCoords,
							&theMeshVertexColors,
							&theNumMeshFacets,
							&theMeshFacets);
	}
	
	//	The Dirichlet domain walls never need any additional levels of detail.
	for (theLevel = 1; theLevel < MAX_NUM_LOD_LEVELS; theLevel++)
		aMeshSet->itsMeshes[theLevel] = nil;
}


static MeshSet *MakeCenterpieceMeshSet(
	CenterpieceType	aCenterpieceType,
	id<MTLDevice>	aDevice)
{
	switch (aCenterpieceType)
	{
		case CenterpieceNone:		return MakeEmptyMeshSet();
		case CenterpieceEarth:		return MakeEarthMeshSet(aDevice);
		case CenterpieceGalaxy:		return MakeGalaxyMeshSet(aDevice);
		case CenterpieceGyroscope:	return MakeGyroscopeMeshSet(aDevice);
		case CenterpieceEllipticalGalaxy:	return MakeEllipticalGalaxyMeshSet(aDevice);	//	added November 2026 (version 4)
		case CenterpieceGalaxyCluster:		//	added November 2026 (version 5):  the glows only;  see MakeGalaxyClusterMeshSets()
		{
			MeshSet	*theGlows,
					*theSpirals;

			MakeGalaxyClusterMeshSets(aDevice, &theGlows, &theSpirals);
			return theGlows;
		}
		case CenterpiecePointSource:	return MakeEmptyMeshSet();			//	added November 2026 (version 6.0.1):  points only
		case CenterpieceQuasar:			return MakeQuasarMeshSet(aDevice);	//	added November 2026 (version 6.0.1)
		case CenterpieceIrregularGalaxy:	return MakeIrregularGalaxyMeshSet(aDevice);	//	added December 2026 (version 6.1, step 8)
		case CenterpieceStarHubble:		//	added December 2026 (version 6.1, step 8):  points only
		case CenterpieceStarWebb:		return MakeEmptyMeshSet();
#ifdef SHAPE_OF_SPACE_CH_7
		case CenterpieceCube:		return MakeCubeMeshSet(aDevice);
#endif
	}
}

static MeshSet *MakeEarthMeshSet(
	id<MTLDevice>	aDevice)
{
	MeshSet			*theMeshSet;
	unsigned int	theLevel,
					theNumSubdivisions;
	unsigned int	theNumMeshVertices				= 0;
	double			(*theMeshVertexPositions)[4]	= NULL,
					(*theMeshVertexTexCoords)[3]	= NULL,	//	3 tex coords for cube map texture
					(*theMeshVertexColors)[4]		= NULL;	//	premultiplied alpha
	unsigned int	theNumMeshFacets				= 0,
					(*theMeshFacets)[3]				= NULL;

	static const unsigned int	theNumLevels		= 4;
	static const double			theWhiteColor[4]	= {1.0, 1.0, 1.0, 1.0};	//	pre-multiplied (αR, αG, αB, α)

	GEOMETRY_GAMES_ASSERT(
		MAX_NUM_LOD_LEVELS >= theNumLevels,
		"Sphere mesh set creation code uses 4 levels of detail");
	
	theMeshSet = MakeEmptyMeshSet();

	for (theLevel = 0; theLevel < theNumLevels; theLevel++)
	{
		//	Level 0 holds the finest subdivision.
		//	Level 1 holds the second finest subdivision.
		//	Level 2 is next.   Then
		//	Level 3 holds the coarsest subdivision (a plain dodecahedron).
		theNumSubdivisions = (theNumLevels - 1) - theLevel;
		
		//	Let the platform-independent code create the mesh
		//	and return the data as C arrays
		//	(which we must free when we're done with them).
		//
		//		Design note:  Each call to MakeSphereMesh()
		//		generates all the subdivisions.  We don't mind
		//		the inefficiency, because this MakeEarthMeshSet() method
		//		gets called only once.  The simplicity of the code
		//		is more important.
		//
		MakeSphereMesh(	EARTH_RADIUS,
						theNumSubdivisions,
						theWhiteColor,
						&theNumMeshVertices,
						&theMeshVertexPositions,
						&theMeshVertexTexCoords,
						&theMeshVertexColors,
						&theNumMeshFacets,
						&theMeshFacets);

		//	Use the C arrays to construct a Mesh object for this level.
		theMeshSet->itsMeshes[theLevel] = MakeMeshFromArrays(
												aDevice,
												theNumMeshVertices,
												theMeshVertexPositions,
												theMeshVertexTexCoords,
												theMeshVertexColors,
												theNumMeshFacets,
												theMeshFacets,
												true);	//	The sphere mesh uses a cube map texture

		//	Free the temporary C arrays.
		FreeSphereMesh(	&theNumMeshVertices,
						&theMeshVertexPositions,
						&theMeshVertexTexCoords,
						&theMeshVertexColors,
						&theNumMeshFacets,
						&theMeshFacets);
	}

	//	All done!
	return theMeshSet;
}


//	Added December 2026 (version 6.3.10):  a glow's radius at its object's size, kept small enough
//	that the 16-gon's corners stay inside a hyperbolic space and within a quarter-turn in a spherical
//	one, as -writeRotatedObject:… writes it (and as a quasar's outline takes it, for GPU_FADE_OBJECT_GLOWS).
static double ScaledGlowRadius(
	double		aRadius,
	double		aScale,
	SpaceType	aSpaceType)
{
	return fmin(aRadius * aScale, aSpaceType == SpaceHyperbolic ? 2.2 : (aSpaceType == SpaceSpherical ? 0.45 * PI : 1.0e6));
}

static MeshSet *MakeGalaxyMeshSet(
	id<MTLDevice>	aDevice)
{
	MeshSet	*theMeshSet;
	Mesh	*theMesh;

	const CurvedSpacesVertexData	theSquareVertices[4] =
	{
		{{-GALAXY_RADIUS, -GALAXY_RADIUS, 0.0, 1.0}, {0.0, 1.0, 0.0}, {1.0, 1.0, 1.0, 1.0}},
		{{-GALAXY_RADIUS, +GALAXY_RADIUS, 0.0, 1.0}, {0.0, 0.0, 0.0}, {1.0, 1.0, 1.0, 1.0}},
		{{+GALAXY_RADIUS, -GALAXY_RADIUS, 0.0, 1.0}, {1.0, 1.0, 0.0}, {1.0, 1.0, 1.0, 1.0}},
		{{+GALAXY_RADIUS, +GALAXY_RADIUS, 0.0, 1.0}, {1.0, 0.0, 0.0}, {1.0, 1.0, 1.0, 1.0}}
	};
	
	const UInt16					theSquareFacets[2][3] =
	{
		{0, 1, 2},
		{2, 1, 3}
	};

	theMeshSet					= MakeEmptyMeshSet();
	theMeshSet->itsMeshes[0]	= MakeEmptyMesh();
	theMesh						= theMeshSet->itsMeshes[0];

	theMesh->itsNumFacets = BUFFER_LENGTH(theSquareFacets);

	theMesh->itsVertexBuffer = [aDevice
		newBufferWithBytes:	theSquareVertices
		length:				sizeof(theSquareVertices)
		options:			MTLResourceStorageModeShared];

	theMesh->itsIndexBuffer = [aDevice
		newBufferWithBytes:	theSquareFacets
		length:				sizeof(theSquareFacets)
		options:			MTLResourceStorageModeShared];

	theMesh->itsCubeMapFlag = false;

	//	Added November 2026 (version 6):  partly transparent, so it writes no depth,
	//	and overlapping galaxies (as at the faces of a mirrored space) never cut
	//	holes in one another.
	theMesh->itsNoDepthWriteFlag = true;

	//	Added December 2026 (version 6.3.10):  it fades as the observer comes inside its outline,
	//	the sphere through its corners (see "Objects you are inside" in the .metal file).
	theMesh->itsFadeMode = GPU_FADE_SQUARE;
	
	return theMeshSet;
}


//	Added December 2026 (version 6.1, step 8):  the irregular galaxy, a square like Weeks' galaxy,
//	drawn with the irregular galaxy's pipelines, which take its image from a texture array
//	(see -makeIrregularGalaxyTextureWithLoader:…).
static MeshSet *MakeIrregularGalaxyMeshSet(
	id<MTLDevice>	aDevice)
{
	MeshSet	*theMeshSet;

	theMeshSet = MakeGalaxyMeshSet(aDevice);
	theMeshSet->itsMeshes[0]->itsIrregularFlag = true;

	return theMeshSet;
}


//	Added November 2026 (version 4):  the elliptical galaxy.
static MeshSet *MakeEllipticalGalaxyMeshSet(
	id<MTLDevice>	aDevice)
{
	//	A 16-gon around the unit circle, as a fan of triangles about its center.
	//	Every vertex holds the galaxy's center (0,0,0,1) in pos, its own (u,v)
	//	in tex.xy and the radius in tex.z.  The GPU vertex function turns the disk
	//	to face the observer, and the fragment function shades it.
	MeshSet					*theMeshSet;
	Mesh					*theMesh;
	CurvedSpacesVertexData	theVertices[ELLIPTICAL_GALAXY_SIDES + 1];
	UInt16					theFacets[ELLIPTICAL_GALAXY_SIDES][3];
	double					theCircumradius,
							theAngle;
	unsigned int			i;

	static const double		theColor[4]	= ELLIPTICAL_GALAXY_COLOR;

	theCircumradius = 1.0 / cos(PI / ELLIPTICAL_GALAXY_SIDES);	//	so the polygon contains the unit circle

	for (i = 0; i <= ELLIPTICAL_GALAXY_SIDES; i++)
	{
		theVertices[i].pos		= (simd_float4){0.0f, 0.0f, 0.0f, 1.0f};
		if (i == 0)
			theVertices[i].tex	= (simd_float3){0.0f, 0.0f, (float)ELLIPTICAL_GALAXY_RADIUS};
		else
		{
			theAngle			= (2.0 * PI * (i - 1)) / ELLIPTICAL_GALAXY_SIDES;
			theVertices[i].tex	= (simd_float3){(float)(theCircumradius * cos(theAngle)),
												(float)(theCircumradius * sin(theAngle)),
												(float)ELLIPTICAL_GALAXY_RADIUS};
		}
		theVertices[i].col.x	= theColor[0];
		theVertices[i].col.y	= theColor[1];
		theVertices[i].col.z	= theColor[2];
		theVertices[i].col.w	= theColor[3];
	}

	for (i = 0; i < ELLIPTICAL_GALAXY_SIDES; i++)
	{
		theFacets[i][0] = 0;
		theFacets[i][1] = (UInt16)(1 + i);
		theFacets[i][2] = (UInt16)(1 + (i + 1) % ELLIPTICAL_GALAXY_SIDES);
	}

	theMeshSet					= MakeEmptyMeshSet();
	theMeshSet->itsMeshes[0]	= MakeEmptyMesh();
	theMesh						= theMeshSet->itsMeshes[0];

	theMesh->itsNumFacets		= ELLIPTICAL_GALAXY_SIDES;
	theMesh->itsVertexBuffer	= [aDevice
		newBufferWithBytes:	theVertices
		length:				sizeof(theVertices)
		options:			MTLResourceStorageModeShared];
	theMesh->itsIndexBuffer		= [aDevice
		newBufferWithBytes:	theFacets
		length:				sizeof(theFacets)
		options:			MTLResourceStorageModeShared];
	theMesh->itsCubeMapFlag		= false;
	theMesh->itsEllipticalFlag	= true;
	theMesh->itsFadeMode		= GPU_FADE_GLOWS;	//	version 6.3.10:  see "Objects you are inside" in the .metal file

	return theMeshSet;
}

static bool CenterpieceIsTransparent(	//	added November 2026 (version 4)
	CenterpieceType	aCenterpieceType)
{
	//	The galaxies are partly transparent, so they get drawn last, back to front.
	return (aCenterpieceType == CenterpieceGalaxy
		 || aCenterpieceType == CenterpieceEllipticalGalaxy
		 || aCenterpieceType == CenterpieceGalaxyCluster	//	added November 2026 (version 5)
		 || aCenterpieceType == CenterpieceQuasar			//	added November 2026 (version 6.0.1)
		 || aCenterpieceType == CenterpieceIrregularGalaxy);	//	added December 2026 (version 6.1, step 8)
}

//	Added December 2026 (version 6.3.9):  the kinds whose images become steady dots when smaller
//	than a pixel (see "The steady dots" in CurvedSpacesGPUFunctions.metal).  Point sources and stars
//	are points already, and the Shape of Space cube and the observer's dart have no light table.
static bool KindHasDots(
	CenterpieceType	aKind)
{
	switch (aKind)
	{
		case CenterpieceEarth:
		case CenterpieceGalaxy:
		case CenterpieceGyroscope:
		case CenterpieceEllipticalGalaxy:
		case CenterpieceGalaxyCluster:
		case CenterpieceQuasar:
		case CenterpieceIrregularGalaxy:
			return true;
		default:
			return false;
	}
}

static void SetMeshDotLight(
	Mesh			*aMesh,		//	may be nil
	unsigned int	aDotLight,
	unsigned int	aFirst,
	unsigned int	aCount)
{
	if (aMesh == nil)
		return;
	aMesh->itsDotLight	= aDotLight;
	aMesh->itsDotFirst	= aFirst;
	aMesh->itsDotCount	= aCount;
}

//	The light table's parts were worked out from these very meshes (see CurvedSpacesDotLight.h).
_Static_assert(DOT_LIGHT_EARTH_FIRST_3 - DOT_LIGHT_IRREGULAR_FIRST == GPU_DOT_FLAT_ENTRIES * NUM_IRREGULAR_VARIANTS,
				"the light table's irregular galaxies differ in number from the program's");
_Static_assert(DOT_LIGHT_FLAT_ENTRIES == GPU_DOT_FLAT_ENTRIES
			&& DOT_LIGHT_FACE_ENTRIES == GPU_DOT_FACE_ENTRIES
			&& DOT_LIGHT_GRID_ENTRIES == GPU_DOT_GRID_ENTRIES,
				"the light table's layout differs from the GPU functions'");
_Static_assert(MAX_NUM_LOD_LEVELS >= 4, "the light table has four levels of Earth");

static void SetObjectDotLights(
	CenterpieceType	aKind,
	MeshSet			*aMeshSet)	//	the kind's part 0, unrotated;  may be nil
{
	//	Added December 2026 (version 6.3.9):  each level of the kind's meshes gets the light model
	//	of its steady dots, the part of the light table that make-dot-light.py worked out from that
	//	same mesh.  The galaxy cluster's nearer images (levels 0 and 1) and its spirals (part 1)
	//	have none:  only its distant image, a single glow, becomes a dot.
	unsigned int	theLevel;

	if (aMeshSet == nil)
		return;

	switch (aKind)
	{
		case CenterpieceEarth:	//	the grid of directions for the finer meshes, the sum over its faces for the coarsest
			SetMeshDotLight(aMeshSet->itsMeshes[0], GPU_DOT_LIGHT_GRID,  DOT_LIGHT_EARTH_FIRST_0, DOT_LIGHT_EARTH_GRID);
			SetMeshDotLight(aMeshSet->itsMeshes[1], GPU_DOT_LIGHT_GRID,  DOT_LIGHT_EARTH_FIRST_1, DOT_LIGHT_EARTH_GRID);
			SetMeshDotLight(aMeshSet->itsMeshes[2], GPU_DOT_LIGHT_GRID,  DOT_LIGHT_EARTH_FIRST_2, DOT_LIGHT_EARTH_GRID);
			SetMeshDotLight(aMeshSet->itsMeshes[3], GPU_DOT_LIGHT_FACES, DOT_LIGHT_EARTH_FIRST_3, DOT_LIGHT_EARTH_COUNT_3);
			break;

		case CenterpieceGyroscope:
			SetMeshDotLight(aMeshSet->itsMeshes[0], GPU_DOT_LIGHT_GRID, DOT_LIGHT_GYROSCOPE_FIRST, DOT_LIGHT_GYROSCOPE_GRID);
			break;

		case CenterpieceGalaxy:
			SetMeshDotLight(aMeshSet->itsMeshes[0], GPU_DOT_LIGHT_FLAT, DOT_LIGHT_GALAXY_FIRST, 1);
			break;

		case CenterpieceIrregularGalaxy:
			SetMeshDotLight(aMeshSet->itsMeshes[0], GPU_DOT_LIGHT_FLAT, DOT_LIGHT_IRREGULAR_FIRST, NUM_IRREGULAR_VARIANTS);
			break;

		case CenterpieceEllipticalGalaxy:
		case CenterpieceQuasar:
			for (theLevel = 0; theLevel < MAX_NUM_LOD_LEVELS; theLevel++)
				SetMeshDotLight(aMeshSet->itsMeshes[theLevel], GPU_DOT_LIGHT_GLOWS, 0, 0);
			break;

		case CenterpieceGalaxyCluster:
			SetMeshDotLight(aMeshSet->itsMeshes[2], GPU_DOT_LIGHT_GLOWS, 0, 0);
			break;

		default:
			break;
	}
}

//	Added November 2026 (version 6.0.1):  the quasar's glows (see QUASAR_HOST_RADIUS etc.),
//	all at the center, drawn as the elliptical galaxy is.  The nucleus is a point
//	(see -encodeObjectsWithEncoder:…).
static MeshSet *MakeQuasarMeshSet(
	id<MTLDevice>	aDevice)
{
	CurvedSpacesVertexData	theVertices[3 * (ELLIPTICAL_GALAXY_SIDES + 1)];
	UInt16					theFacets[3 * ELLIPTICAL_GALAXY_SIDES][3];
	unsigned int			theNumVertices	= 0,
							theNumFacets	= 0;
	MeshSet					*theMeshSet;
	static const double		theCenter[3]	= {0.0, 0.0, 0.0},
							theHostColor[4]	= QUASAR_HOST_COLOR,
							theHaloColor[4]	= QUASAR_HALO_COLOR,
							theCoreColor[4]	= QUASAR_CORE_COLOR;

	AddGlowToArrays(theVertices, theFacets, &theNumVertices, &theNumFacets, theCenter, QUASAR_HOST_RADIUS, theHostColor);
	AddGlowToArrays(theVertices, theFacets, &theNumVertices, &theNumFacets, theCenter, QUASAR_HALO_RADIUS, theHaloColor);
	AddGlowToArrays(theVertices, theFacets, &theNumVertices, &theNumFacets, theCenter, QUASAR_CORE_RADIUS, theCoreColor);

	theMeshSet								= MakeEmptyMeshSet();
	theMeshSet->itsMeshes[0]				= MakeMeshFromVertexData(aDevice, theVertices, theNumVertices, theFacets, theNumFacets);
	theMeshSet->itsMeshes[0]->itsCubeMapFlag	= false;
	theMeshSet->itsMeshes[0]->itsEllipticalFlag	= true;
	theMeshSet->itsMeshes[0]->itsFadeMode		= GPU_FADE_OBJECT_GLOWS;	//	version 6.3.10:  its glows fade as one, inside its host galaxy

	return theMeshSet;
}

//	Added November 2026 (version 5):  the galaxy cluster.
static void MakeGalaxyClusterMeshSets(
	id<MTLDevice>	aDevice,
	MeshSet			**aGlowMeshSet,		//	output
	MeshSet			**aSpiralMeshSet)	//	output
{
	//	The cluster of MakeGalaxyCluster() (in CurvedSpacesOptions.c), CLUSTER_RADIUS in radius.
	//	Its glows, the intracluster light and the ellipticals, are drawn as the elliptical galaxy
	//	is, each with its own center, radius and color, and its spirals are Weeks' galaxy image
	//	on squares.  Three levels of detail:  every galaxy;  the brightest ones only, with the
	//	others' light added to the intracluster light;  and a single glow with the cluster's
	//	total light (the spirals' mesh set has no third level).  The glows add their light
	//	(alpha 0), the spirals cover what lies behind them as Weeks' galaxy does,
	//	and neither writes depth (see -encodeTransparentMesh:…).
	GalaxyCluster			*theCluster;
	CurvedSpacesVertexData	*theVertices;
	UInt16					(*theFacets)[3];
	unsigned int			theLevel,
							theNumVertices,
							theNumFacets,
							i,
							c;
	ClusterMember			*m;
	double					theCenter[3],
							theColor[4],
							s,
							u;
	Mesh					*theMesh;

	*aGlowMeshSet	= MakeEmptyMeshSet();
	*aSpiralMeshSet	= MakeEmptyMeshSet();

	theCluster	= (GalaxyCluster *) malloc(sizeof(GalaxyCluster));
	theVertices	= (CurvedSpacesVertexData *) malloc((CLUSTER_MAX_MEMBERS + 1) * (ELLIPTICAL_GALAXY_SIDES + 1) * sizeof(CurvedSpacesVertexData));
	theFacets	= (UInt16 (*)[3]) malloc((CLUSTER_MAX_MEMBERS + 1) * ELLIPTICAL_GALAXY_SIDES * sizeof(*theFacets));
	if (theCluster != NULL && theVertices != NULL && theFacets != NULL)
	{
		MakeGalaxyCluster(theCluster, CLUSTER_SEED);

		for (theLevel = 0; theLevel < 3; theLevel++)
		{
			//	the glows
			theNumVertices	= 0;
			theNumFacets	= 0;
			for (i = 0; i <= theCluster->itsNumMembers; i++)
			{
				m = (i < theCluster->itsNumMembers ? &theCluster->itsMembers[i] : &theCluster->itsDistantImage);
				if (m->itsType == ClusterSpiral)
					continue;
				if ((theLevel == 2) != (i == theCluster->itsNumMembers))	//	the distant image alone, or no distant image
					continue;
				if (theLevel == 1 && ! ClusterMemberIsNear(i))
					continue;

				for (c = 0; c < 3; c++)
				{
					theCenter[c]	= CLUSTER_RADIUS * m->itsCenter[c];
					theColor[c]		= (theLevel == 1 && i == 0 ? theCluster->itsNearLightColor[c] : m->itsColor[c]);
				}
				theColor[3] = 0.0;	//	adds its light
				AddGlowToArrays(theVertices, theFacets, &theNumVertices, &theNumFacets,
								theCenter, CLUSTER_RADIUS * m->itsRadius, theColor);
			}
			theMesh = MakeMeshFromVertexData(aDevice, theVertices, theNumVertices, theFacets, theNumFacets);
			theMesh->itsEllipticalFlag		= true;
			theMesh->itsNoDepthWriteFlag	= true;
			theMesh->itsFadeMode			= GPU_FADE_GLOWS;	//	version 6.3.10:  each glow on its own
			(*aGlowMeshSet)->itsMeshes[theLevel] = theMesh;

			//	the spirals, as in MakeGalaxyMeshSet():  corners (-,-), (-,+), (+,-), (+,+)
			//	along the two axes, with Weeks' texture coordinates
			if (theLevel < 2)
			{
				theNumVertices	= 0;
				theNumFacets	= 0;
				for (i = 0; i < theCluster->itsNumMembers; i++)
				{
					m = &theCluster->itsMembers[i];
					if (m->itsType != ClusterSpiral || (theLevel == 1 && ! ClusterMemberIsNear(i)))
						continue;

					for (c = 0; c < 4; c++)
					{
						s = (c < 2 ? -1.0 : +1.0);
						u = ((c & 1) == 0 ? -1.0 : +1.0);
						theVertices[theNumVertices + c].pos = (simd_float4){
							(float)(CLUSTER_RADIUS * (m->itsCenter[0] + m->itsRadius * (s * m->itsAxes[0][0] + u * m->itsAxes[1][0]))),
							(float)(CLUSTER_RADIUS * (m->itsCenter[1] + m->itsRadius * (s * m->itsAxes[0][1] + u * m->itsAxes[1][1]))),
							(float)(CLUSTER_RADIUS * (m->itsCenter[2] + m->itsRadius * (s * m->itsAxes[0][2] + u * m->itsAxes[1][2]))),
							1.0f};
						theVertices[theNumVertices + c].tex = (simd_float3){(float)(0.5 * (s + 1.0)), (float)(0.5 * (1.0 - u)), 0.0f};
						theVertices[theNumVertices + c].col = (faux_simd_half4){(__fp16)m->itsColor[0], (__fp16)m->itsColor[1],
																			(__fp16)m->itsColor[2], (__fp16)m->itsColor[0]};
					}
					theFacets[theNumFacets + 0][0] = (UInt16)(theNumVertices + 0);
					theFacets[theNumFacets + 0][1] = (UInt16)(theNumVertices + 1);
					theFacets[theNumFacets + 0][2] = (UInt16)(theNumVertices + 2);
					theFacets[theNumFacets + 1][0] = (UInt16)(theNumVertices + 2);
					theFacets[theNumFacets + 1][1] = (UInt16)(theNumVertices + 1);
					theFacets[theNumFacets + 1][2] = (UInt16)(theNumVertices + 3);
					theNumVertices	+= 4;
					theNumFacets	+= 2;
				}
				if (theNumFacets > 0)
				{
					theMesh = MakeMeshFromVertexData(aDevice, theVertices, theNumVertices, theFacets, theNumFacets);
					theMesh->itsNoDepthWriteFlag = true;
					theMesh->itsFadeMode = GPU_FADE_SQUARES;	//	version 6.3.10:  each spiral on its own, its four corners in a row
					(*aSpiralMeshSet)->itsMeshes[theLevel] = theMesh;
				}
			}
		}
	}

	free(theCluster);
	free(theVertices);
	free(theFacets);
}

static void AddGlowToArrays(
	CurvedSpacesVertexData	*someVertices,
	UInt16					(*someFacets)[3],
	unsigned int			*aNumVertices,	//	input and output
	unsigned int			*aNumFacets,	//	input and output
	const double			aCenter[3],
	double					aRadius,
	const double			aColor[4])		//	premultiplied
{
	//	One glow, as in MakeEllipticalGalaxyMeshSet():  a 16-gon around the unit circle,
	//	every vertex holding the glow's center in pos, its own (u,v) in tex.xy
	//	and the radius in tex.z.
	unsigned int	theFirst,
					i;
	double			theCircumradius,
					theAngle;

	theFirst		= *aNumVertices;
	theCircumradius	= 1.0 / cos(PI / ELLIPTICAL_GALAXY_SIDES);	//	so the polygon contains the unit circle

	for (i = 0; i <= ELLIPTICAL_GALAXY_SIDES; i++)
	{
		someVertices[theFirst + i].pos = (simd_float4){(float)aCenter[0], (float)aCenter[1], (float)aCenter[2], 1.0f};
		if (i == 0)
			someVertices[theFirst + i].tex = (simd_float3){0.0f, 0.0f, (float)aRadius};
		else
		{
			theAngle = (2.0 * PI * (i - 1)) / ELLIPTICAL_GALAXY_SIDES;
			someVertices[theFirst + i].tex = (simd_float3){(float)(theCircumradius * cos(theAngle)),
														   (float)(theCircumradius * sin(theAngle)),
														   (float)aRadius};
		}
		someVertices[theFirst + i].col = (faux_simd_half4){(__fp16)aColor[0], (__fp16)aColor[1], (__fp16)aColor[2], (__fp16)aColor[3]};
	}

	for (i = 0; i < ELLIPTICAL_GALAXY_SIDES; i++)
	{
		someFacets[*aNumFacets + i][0] = (UInt16)(theFirst);
		someFacets[*aNumFacets + i][1] = (UInt16)(theFirst + 1 + i);
		someFacets[*aNumFacets + i][2] = (UInt16)(theFirst + 1 + (i + 1) % ELLIPTICAL_GALAXY_SIDES);
	}

	*aNumVertices	+= ELLIPTICAL_GALAXY_SIDES + 1;
	*aNumFacets		+= ELLIPTICAL_GALAXY_SIDES;
}

static Mesh *MakeMeshFromVertexData(
	id<MTLDevice>			aDevice,
	CurvedSpacesVertexData	*someVertices,
	unsigned int			aNumVertices,
	UInt16					(*someFacets)[3],
	unsigned int			aNumFacets)
{
	Mesh	*theMesh;

	theMesh = MakeEmptyMesh();
	if (aNumVertices > 0 && aNumFacets > 0)
	{
		theMesh->itsNumFacets		= aNumFacets;
		theMesh->itsVertexBuffer	= [aDevice
			newBufferWithBytes:	someVertices
			length:				aNumVertices * sizeof(CurvedSpacesVertexData)
			options:			MTLResourceStorageModeShared];
		theMesh->itsIndexBuffer		= [aDevice
			newBufferWithBytes:	someFacets
			length:				aNumFacets * sizeof(*someFacets)
			options:			MTLResourceStorageModeShared];
	}

	return theMesh;
}

static double LargestScaleOfKind(
	ModelData		*md,
	CenterpieceType	aKind)
{
	//	Added November 2026 (version 6):  the largest size of aKind among the placements showing it.
	double			theScale	= 0.0;
	unsigned int	s;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if (ObjectIsShown(md, (ObjectSlot) s) && md->itsObjects[s].itsKind == aKind)
			theScale = fmax(theScale, md->itsObjects[s].itsScale);

	return (theScale > 0.0 ? theScale : 1.0);
}

static ObjectLocation EffectiveObjectLocation(
	ModelData		*md,
	unsigned int	aKind,
	bool			aPlacementsAvailable)	//	Do the GPU functions have the placement tables?
{
	//	Added November 2026 (version 5);  version 6:  aKind is the placement, an ObjectSlot.
	//	Modified November 2026 (version 6.0.1):  the rule is SlotDrawLocation()'s, in C,
	//	where the rows of several per tile find their shared points.
	return SlotDrawLocation(md, (ObjectSlot) aKind, aPlacementsAvailable);
}

static unsigned int NumObjectParts(
	unsigned int	aKind)
{
	//	Added November 2026 (version 5):  the galaxy cluster's glows and spirals.
	return (aKind == CenterpieceGalaxyCluster ? 2 : 1);
}


static MeshSet *MakeGyroscopeMeshSet(
	id<MTLDevice>	aDevice)
{
	MeshSet			*theMeshSet;
	unsigned int	theNumMeshVertices				= 0;
	double			(*theMeshVertexPositions)[4]	= NULL,
					(*theMeshVertexTexCoords)[3]	= NULL,	//	last tex coord is always zero, because we don't use a cube map texture
					(*theMeshVertexColors)[4]		= NULL;	//	premultiplied alpha
	unsigned int	theNumMeshFacets				= 0,
					(*theMeshFacets)[3]				= NULL;

	theMeshSet = MakeEmptyMeshSet();

	//	Let the platform-independent code create the mesh
	//	and return the data as C arrays
	//	(which we must free when we're done with them).
	//
	MakeGyroscopeMesh(	&theNumMeshVertices,
						&theMeshVertexPositions,
						&theMeshVertexTexCoords,
						&theMeshVertexColors,
						&theNumMeshFacets,
						&theMeshFacets);

	//	Use the C arrays to construct a Mesh object.
	theMeshSet->itsMeshes[0] = MakeMeshFromArrays(
								aDevice,
								theNumMeshVertices,
								theMeshVertexPositions,
								theMeshVertexTexCoords,
								theMeshVertexColors,
								theNumMeshFacets,
								theMeshFacets,
								false);	//	traditional texture (not a cube map)

	//	Free the temporary C arrays.
	FreeGyroscopeMesh(	&theNumMeshVertices,
						&theMeshVertexPositions,
						&theMeshVertexTexCoords,
						&theMeshVertexColors,
						&theNumMeshFacets,
						&theMeshFacets);
	
	return theMeshSet;
}


#ifdef SHAPE_OF_SPACE_CH_7

static MeshSet *MakeCubeMeshSet(
	id<MTLDevice>	aDevice)
{
	MeshSet			*theMeshSet;
	unsigned int	theNumMeshVertices				= 0;
	double			(*theMeshVertexPositions)[4]	= NULL,
					(*theMeshVertexTexCoords)[3]	= NULL,	//	last tex coord is always zero, because we don't use a cube map texture
					(*theMeshVertexColors)[4]		= NULL;	//	premultiplied alpha
	unsigned int	theNumMeshFacets				= 0,
					(*theMeshFacets)[3]				= NULL;

	theMeshSet = MakeEmptyMeshSet();

	//	Let the platform-independent code create the mesh
	//	and return the data as C arrays
	//	(which we must free when we're done with them).
	//
	MakeCubeMesh(	&theNumMeshVertices,
					&theMeshVertexPositions,
					&theMeshVertexTexCoords,
					&theMeshVertexColors,
					&theNumMeshFacets,
					&theMeshFacets);

	//	Use the C arrays to construct a Mesh object.
	theMeshSet->itsMeshes[0] = MakeMeshFromArrays(
								aDevice,
								theNumMeshVertices,
								theMeshVertexPositions,
								theMeshVertexTexCoords,
								theMeshVertexColors,
								theNumMeshFacets,
								theMeshFacets,
								false);	//	traditional texture (not a cube map)

	//	Free the temporary C arrays.
	FreeCubeMesh(	&theNumMeshVertices,
					&theMeshVertexPositions,
					&theMeshVertexTexCoords,
					&theMeshVertexColors,
					&theNumMeshFacets,
					&theMeshFacets);
	
	return theMeshSet;
}

#endif


static MeshSet *MakeVertexFigureMeshSet(
	id<MTLDevice>	aDevice,
	ModelData		*md)
{
	MeshSet			*theMeshSet;
	unsigned int	theNumMeshVertices				= 0;
	double			(*theMeshVertexPositions)[4]	= NULL,
					(*theMeshVertexTexCoords)[3]	= NULL,	//	last tex coord is always zero, because we don't use a cube map texture
					(*theMeshVertexColors)[4]		= NULL;	//	premultiplied alpha
	unsigned int	theNumMeshFacets				= 0,
					(*theMeshFacets)[3]				= NULL;

	theMeshSet = MakeEmptyMeshSet();

	if (md->itsDirichletDomain != NULL)
	{
		//	Let the platform-independent code create the mesh
		//	and return the data as C arrays
		//	(which we must free when we're done with them).
		//
		MakeVertexFigureMesh(	md->itsDirichletDomain,
								md->itsRightAngleMarksFlag,	//	version 6.0.1
								&theNumMeshVertices,
								&theMeshVertexPositions,
								&theMeshVertexTexCoords,
								&theMeshVertexColors,
								&theNumMeshFacets,
								&theMeshFacets);

		//	Use the C arrays to construct a Mesh object.
		theMeshSet->itsMeshes[0] = MakeMeshFromArrays(
									aDevice,
									theNumMeshVertices,
									theMeshVertexPositions,
									theMeshVertexTexCoords,
									theMeshVertexColors,
									theNumMeshFacets,
									theMeshFacets,
									false);	//	traditional texture (not a cube map)

		//	Free the temporary C arrays.
		FreeVertexFigureMesh(	&theNumMeshVertices,
								&theMeshVertexPositions,
								&theMeshVertexTexCoords,
								&theMeshVertexColors,
								&theNumMeshFacets,
								&theMeshFacets);
	}
	
	return theMeshSet;
}


static MeshSet *MakeObserverMeshSet(
	id<MTLDevice>	aDevice)
{
	MeshSet	*theMeshSet;
	Mesh	*theMesh;

//	Represent the observer as a dart with four fletches.

	const CurvedSpacesVertexData	theObserverVertices[4*4 + 8] =
									{
										//	left fletch
										{{-DART_INNER_WIDTH, +DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_FLETCH_LEFT	},
										{{-DART_INNER_WIDTH, -DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_FLETCH_LEFT	},
										{{-DART_OUTER_WIDTH,  0.0,              -DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_FLETCH_LEFT	},
										{{ 0.0,               0.0,              +DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_FLETCH_LEFT	},

										//	right fletch
										{{+DART_INNER_WIDTH, -DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_FLETCH_RIGHT	},
										{{+DART_INNER_WIDTH, +DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_FLETCH_RIGHT	},
										{{+DART_OUTER_WIDTH,  0.0,              -DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_FLETCH_RIGHT	},
										{{ 0.0,               0.0,              +DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_FLETCH_RIGHT	},

										//	bottom fletch
										{{-DART_INNER_WIDTH, -DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_FLETCH_BOTTOM	},
										{{+DART_INNER_WIDTH, -DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_FLETCH_BOTTOM	},
										{{ 0.0,              -DART_OUTER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_FLETCH_BOTTOM	},
										{{ 0.0,               0.0,              +DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_FLETCH_BOTTOM	},

										//	top fletch
										{{+DART_INNER_WIDTH, +DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_FLETCH_TOP		},
										{{-DART_INNER_WIDTH, +DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_FLETCH_TOP		},
										{{ 0.0,              +DART_OUTER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_FLETCH_TOP		},
										{{ 0.0,               0.0,              +DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_FLETCH_TOP		},
										
										//	tail
										{{-DART_OUTER_WIDTH,  0.0,              -DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_TAIL			},
										{{-DART_INNER_WIDTH, -DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_TAIL			},
										{{ 0.0,              -DART_OUTER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_TAIL			},
										{{+DART_INNER_WIDTH, -DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_TAIL			},
										{{+DART_OUTER_WIDTH,  0.0,              -DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_TAIL			},
										{{+DART_INNER_WIDTH, +DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_TAIL			},
										{{ 0.0,              +DART_OUTER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 1.0, 0.0}, DART_COLOR_TAIL			},
										{{-DART_INNER_WIDTH, +DART_INNER_WIDTH, -DART_HALF_LENGTH, 1.0}, {0.0, 0.0, 0.0}, DART_COLOR_TAIL			},
									};
	
	const UInt16					theObserverFacets[4*2 + 6][3] =
									{
										//	left fletch
										{ 2,  3,  0},
										{ 2,  1,  3},

										//	right fletch
										{ 6,  7,  4},
										{ 6,  5,  7},

										//	bottom fletch
										{10, 11,  8},
										{10,  9, 11},

										//	top fletch
										{14, 15, 12},
										{14, 13, 15},
										
										//	“transom”
										{16, 23, 17},
										{18, 17, 19},
										{20, 19, 21},
										{22, 21, 23},
										{17, 21, 19},
										{21, 17, 23}
									};

	theMeshSet					= MakeEmptyMeshSet();
	theMeshSet->itsMeshes[0]	= MakeEmptyMesh();
	theMesh						= theMeshSet->itsMeshes[0];

	theMesh->itsNumFacets = BUFFER_LENGTH(theObserverFacets);

	theMesh->itsVertexBuffer = [aDevice
		newBufferWithBytes:	theObserverVertices
		length:				sizeof(theObserverVertices)
		options:			MTLResourceStorageModeShared];

	theMesh->itsIndexBuffer = [aDevice
		newBufferWithBytes:	theObserverFacets
		length:				sizeof(theObserverFacets)
		options:			MTLResourceStorageModeShared];

	theMesh->itsCubeMapFlag = false;
	
	return theMeshSet;
}


static Mesh *MakeMeshFromArrays(
	id<MTLDevice>	aDevice,
	unsigned int	aNumMeshVertices,
	double			(*someMeshVertexPositions)[4],
	double			(*someMeshVertexTexCoords)[3],
	double			(*someMeshVertexColors)[4],
	unsigned int	aNumMeshFacets,
	unsigned int	(*someMeshFacets)[3],
	bool			aCubeMapFlag)
{
	Mesh					*theMesh;
	unsigned int			theNumRequiredVertexBufferBytes,
							theNumRequiredIndexBufferBytes;
	CurvedSpacesVertexData	*theVertexBufferData;
	UInt16					(*theIndexBufferData)[3];
	unsigned int			i,
							j;

	//	Create a new empty Mesh.
	theMesh = MakeEmptyMesh();
	
	//	Record the number of mesh faces.
	theMesh->itsNumFacets = aNumMeshFacets;

	//	Allocate the Metal vertex buffer.
	theNumRequiredVertexBufferBytes	= aNumMeshVertices * sizeof(CurvedSpacesVertexData);
	theMesh->itsVertexBuffer = [aDevice
		newBufferWithLength:	theNumRequiredVertexBufferBytes
		options:				MTLResourceStorageModeShared];

	//	Allocate the Metal index buffer.
	theNumRequiredIndexBufferBytes	= aNumMeshFacets * sizeof(UInt16 [3]);
	theMesh->itsIndexBuffer = [aDevice
		newBufferWithLength:	theNumRequiredIndexBufferBytes
		options:				MTLResourceStorageModeShared];

	//	Copy the mesh data into the Metal buffers.

	theVertexBufferData = (CurvedSpacesVertexData *) [theMesh->itsVertexBuffer contents];
	for (i = 0; i < aNumMeshVertices; i++)
	{
		for (j = 0; j < 4; j++)
			theVertexBufferData[i].pos[j] = someMeshVertexPositions[i][j];

		for (j = 0; j < 3; j++)
			theVertexBufferData[i].tex[j] = someMeshVertexTexCoords[i][j];

		for (j = 0; j < 4; j++)
			theVertexBufferData[i].col[j] = someMeshVertexColors[i][j];
	}

	theIndexBufferData = (UInt16 (*)[3]) [theMesh->itsIndexBuffer contents];
	for (i = 0; i < aNumMeshFacets; i++)
		for (j = 0; j < 3; j++)
			theIndexBufferData[i][j] = someMeshFacets[i][j];

	//	Does the mesh expect a cube map texture?
	theMesh->itsCubeMapFlag		= aCubeMapFlag;
	theMesh->itsEllipticalFlag	= false;	//	added November 2026 (version 4)
	
	return theMesh;
}


static double MeshSetKleinRadius(
	MeshSet	*aMeshSet)	//	may be nil
{
	//	Added December 2026 (version 6.2):  how far aMeshSet's finest mesh reaches from the object's
	//	center (0,0,0,1), as |xyz|/w, for the de Sitter view's test of what may show (see
	//	CollectDeSitterRows()), which draws every object at its finest.  Returns 0 for no mesh,
	//	and 1, which leaves every object in the view, for a mesh that can't be read.
	//	(Version 6.3.5:  the work is ReadMeshKleinRadius()'s.)
	double	theRadius;

	if (aMeshSet == nil)
		return 0.0;

	return (ReadMeshKleinRadius(aMeshSet->itsMeshes[0], &theRadius) ? theRadius : 1.0);
}

static bool ReadMeshKleinRadius(
	Mesh	*aMesh,			//	may be nil
	double	*aKleinRadius)	//	output
{
	//	Added December 2026 (version 6.3.5, from version 6.2's MeshSetKleinRadius()):  how far
	//	aMesh reaches from the object's center (0,0,0,1), as |xyz|/w.  A glow's vertices all carry
	//	the glow's center in pos, with their places on the glow's disk in tex.xy and the glow's
	//	radius in tex.z (see AddGlowToArrays()), and the disk reaches no farther than the center's
	//	|xyz|/w plus the radius times |tex.xy|, at any size that the object's variety gives it
	//	(the tanh of a length is less than the length).  Gives 0 for no mesh.  Returns false,
	//	with *aKleinRadius = 0, for a mesh that can't be read.
	CurvedSpacesVertexData	*theVertices;
	NSUInteger				theNumVertices,
							i;
	double					theRadius,
							theReach;

	*aKleinRadius = 0.0;

	if (aMesh == nil || aMesh->itsVertexBuffer == nil)
		return true;

	theVertices = (CurvedSpacesVertexData *) [aMesh->itsVertexBuffer contents];
	if (theVertices == NULL)
		return false;
	theNumVertices = [aMesh->itsVertexBuffer length] / sizeof(CurvedSpacesVertexData);

	theRadius = 0.0;
	for (i = 0; i < theNumVertices; i++)
	{
		if ( ! (theVertices[i].pos.w > 0.0f) )
			return false;
		theReach = sqrt((double) theVertices[i].pos.x * (double) theVertices[i].pos.x
					  + (double) theVertices[i].pos.y * (double) theVertices[i].pos.y
					  + (double) theVertices[i].pos.z * (double) theVertices[i].pos.z)
				 / (double) theVertices[i].pos.w;
		if (aMesh->itsEllipticalFlag)
			theReach += (double) theVertices[i].tex.z
					  * sqrt((double) theVertices[i].tex.x * (double) theVertices[i].tex.x
						   + (double) theVertices[i].tex.y * (double) theVertices[i].tex.y);
		if (theReach > theRadius)
			theRadius = theReach;
	}

	*aKleinRadius = theRadius;
	return true;
}


static unsigned int GetNumLevelsOfDetail(
	MeshSet	*aMeshSet)
{
	unsigned int	theNumLevelsOfDetail,
					theLevel,
					theCoarserLevel;

	//	How many levels of detail does aMeshSet contain?
	
	theNumLevelsOfDetail = 0;

	if (aMeshSet != nil)
	{
		for (theLevel = 0; theLevel < MAX_NUM_LOD_LEVELS; theLevel++)
		{
			if (aMeshSet->itsMeshes[theLevel] != nil)
			{
				theNumLevelsOfDetail++;
			}
			else
			{
				//	This level isn't present,
				//	so no coarser levels should be present either.
				for (theCoarserLevel = theLevel + 1; theCoarserLevel < MAX_NUM_LOD_LEVELS; theCoarserLevel++)
				{
					GEOMETRY_GAMES_ASSERT(
						aMeshSet->itsMeshes[theCoarserLevel] == nil,
						"A coarser mesh level-of-detail is present when some finer level-of-detail is not.");
				}
			}
		}
	}
	
	return theNumLevelsOfDetail;
}


#pragma mark -
#pragma mark textures without an Asset Catalog

//	Added November 2026.
//
//	LoadTexture() loads a texture from the program's Asset Catalog,
//	exactly as the original code did, whenever the program has one.
//	A build made without Xcode's asset catalog compiler (see build-mac.sh)
//	has no Asset Catalog, but instead has the same images as plain files
//	in Resources/Textures.  A cube map is a single image with its six faces
//	stacked vertically, in the order +X, -X, +Y, -Y, +Z, -Z,
//	in Resources/Textures/Cube maps.
//
//	The Geometry Games use premultiplied alpha throughout, so a 2D image
//	is first drawn into a premultiplied-alpha bitmap.  (galaxy.png has
//	straight alpha, with nonzero colors where alpha is zero.)

static id<MTLTexture> LoadTexture(
	MTKTextureLoader							*aTextureLoader,
	NSString									*aTextureName,
	NSDictionary<MTKTextureLoaderOption, id>	*someTextureLoaderOptions,
	NSError										**anError)
{
	NSBundle										*theBundle;
	NSURL											*theImageURL;
	NSMutableDictionary<MTKTextureLoaderOption, id>	*theOptions;
	CGImageSourceRef								theImageSource;
	CGImageRef										theImage,
													thePremultipliedImage;
	size_t											theWidth,
													theHeight;
	CGColorSpaceRef									theColorSpace;
	CGContextRef									theBitmapContext;
	id<MTLTexture>									theTexture;

	theBundle = [NSBundle mainBundle];

	//	Normal case:  a build made with Xcode.
	if ([theBundle URLForResource:@"Assets" withExtension:@"car"] != nil)
	{
		return [aTextureLoader	newTextureWithName:	aTextureName
								scaleFactor:		1.0
								bundle:				nil
								options:			someTextureLoaderOptions
								error:				anError];
	}

	theOptions = [someTextureLoaderOptions mutableCopy];
	[theOptions setObject:@(YES) forKey:MTKTextureLoaderOptionSRGB];	//	all the images are sRGB

	//	Cube map (opaque, so no premultiplication needed)
	theImageURL = [theBundle URLForResource:aTextureName withExtension:@"jpg" subdirectory:@"Textures/Cube maps"];
	if (theImageURL != nil)
	{
		[theOptions setObject:MTKTextureLoaderCubeLayoutVertical forKey:MTKTextureLoaderOptionCubeLayout];
		return [aTextureLoader newTextureWithContentsOfURL:theImageURL options:theOptions error:anError];
	}

	//	2D texture
	theImageURL = [theBundle URLForResource:aTextureName withExtension:@"jpg" subdirectory:@"Textures"];
	if (theImageURL == nil)
		theImageURL = [theBundle URLForResource:aTextureName withExtension:@"png" subdirectory:@"Textures"];
	if (theImageURL == nil)
		return nil;

	theImageSource = CGImageSourceCreateWithURL((__bridge CFURLRef)theImageURL, NULL);
	if (theImageSource == NULL)
		return nil;
	theImage = CGImageSourceCreateImageAtIndex(theImageSource, 0, NULL);
	CFRelease(theImageSource);
	if (theImage == NULL)
		return nil;

	theWidth			= CGImageGetWidth(theImage);
	theHeight			= CGImageGetHeight(theImage);
	theColorSpace		= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	theBitmapContext	= CGBitmapContextCreate(NULL, theWidth, theHeight, 8, 4 * theWidth, theColorSpace,
							(CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
	CGColorSpaceRelease(theColorSpace);
	if (theBitmapContext == NULL)
	{
		CGImageRelease(theImage);
		return nil;
	}
	CGContextSetBlendMode(theBitmapContext, kCGBlendModeCopy);
	CGContextDrawImage(theBitmapContext, CGRectMake(0.0, 0.0, theWidth, theHeight), theImage);
	thePremultipliedImage = CGBitmapContextCreateImage(theBitmapContext);
	CGContextRelease(theBitmapContext);
	CGImageRelease(theImage);
	if (thePremultipliedImage == NULL)
		return nil;

	theTexture = [aTextureLoader newTextureWithCGImage:thePremultipliedImage options:theOptions error:anError];
	CGImageRelease(thePremultipliedImage);

	return theTexture;
}


#pragma mark -
#pragma mark version 3 additions

static bool WriteVisibleTileMatricesInParallel(
	Honeycomb		*aHoneycomb,
	Matrix			*aViewMatrix,
	simd_float4x4	*aPlainBufferData,
	simd_float4x4	*aReflectedBufferData,
	simd_float4x4	*aFullBufferData,
	bool			aReversedDepthFlag)	//	added December 2026 (version 6.3.1):  see ConvertTileViewMatrixToSIMD()
{
	unsigned int	theNumCells,
					theNumBlocks,
					*thePlainStarts,	//	where each block's plain tiles begin
					b,
					theSum;
	Honeycell		**theCells;

	//	Write the same matrices, in the same order, as the serial loop in
	//	-writeSortedVisibleTilesIntoBufferSet:…  Each block first counts its plain
	//	(not mirror-reversed) tiles, so that every block knows where its
	//	plain and reflected matrices go.  The parity test is the one that
	//	CullAndSortVisibleCells() used to count the plain and reflected tiles.

	theNumCells		= aHoneycomb->itsNumVisibleCells;
	theCells		= aHoneycomb->itsVisibleCells;
	theNumBlocks	= (theNumCells + TILE_WRITE_BLOCK_SIZE - 1) / TILE_WRITE_BLOCK_SIZE;

	thePlainStarts = (unsigned int *) malloc((theNumBlocks + 1) * sizeof(unsigned int));
	if (thePlainStarts == NULL)
		return false;	//	The caller will use the serial loop instead.

	//	Count each block's plain tiles.
	dispatch_apply(theNumBlocks, dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^(size_t aBlock)
	{
		unsigned int	theStart,
						theStop,
						theCount,
						k;

		theStart	= (unsigned int) aBlock * TILE_WRITE_BLOCK_SIZE;
		theStop		= theStart + TILE_WRITE_BLOCK_SIZE;
		if (theStop > theNumCells)
			theStop = theNumCells;

		theCount = 0;
		for (k = theStart; k < theStop; k++)
			if (theCells[k]->itsMatrix.itsParity == aViewMatrix->itsParity)
				theCount++;

		thePlainStarts[aBlock + 1] = theCount;
	});

	//	Convert the counts to starting positions.
	thePlainStarts[0] = 0;
	theSum = 0;
	for (b = 1; b <= theNumBlocks; b++)
	{
		theSum += thePlainStarts[b];
		thePlainStarts[b] = theSum;
	}

	//	Compose and write the matrices.
	dispatch_apply(theNumBlocks, dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^(size_t aBlock)
	{
		unsigned int	theStart,
						theStop,
						k;
		simd_float4x4	*thePlainMatrix,
						*theReflectedMatrix;
		Matrix			theTileViewMatrix;
		simd_float4x4	theTileViewMatrixAsSIMD;

		theStart	= (unsigned int) aBlock * TILE_WRITE_BLOCK_SIZE;
		theStop		= theStart + TILE_WRITE_BLOCK_SIZE;
		if (theStop > theNumCells)
			theStop = theNumCells;

		thePlainMatrix		= aPlainBufferData     +  thePlainStarts[aBlock];
		theReflectedMatrix	= aReflectedBufferData + (theStart - thePlainStarts[aBlock]);

		for (k = theStart; k < theStop; k++)
		{
			MatrixProduct(&theCells[k]->itsMatrix, aViewMatrix, &theTileViewMatrix);
			theTileViewMatrixAsSIMD = ConvertTileViewMatrixToSIMD(theTileViewMatrix.m, aReversedDepthFlag);	//	version 6.3.1

			if (theCells[k]->itsMatrix.itsParity == aViewMatrix->itsParity)
				*thePlainMatrix++		= theTileViewMatrixAsSIMD;
			else
				*theReflectedMatrix++	= theTileViewMatrixAsSIMD;

			aFullBufferData[theNumCells - 1 - k] = theTileViewMatrixAsSIMD;
		}
	});

	free(thePlainStarts);

	return true;
}

static void ReportGPUFunctionFallback(
	NSString	*someMessages)
{
	NSLog(@"CurvedSpacesGPUFunctions.metal could not be used; using CurvedSpacesGPUFunctions-v2.1.metal instead:\n%@", someMessages);

#if TARGET_OS_OSX
	//	Show the alert once the window is up.
	dispatch_async(dispatch_get_main_queue(), ^{
		NSAlert			*theAlert;
		NSScrollView	*theScrollView;
		NSTextView		*theTextView;
		NSButton		*theButton;

		theScrollView	= [NSTextView scrollableTextView];
		[theScrollView setFrame:NSMakeRect(0.0, 0.0, 640.0, 320.0)];
		theTextView		= (NSTextView *)[theScrollView documentView];
		[theTextView setEditable:NO];
		[theTextView setSelectable:YES];
		[theTextView setFont:[NSFont userFixedPitchFontOfSize:11.0]];
		[theTextView setString:someMessages];

		theAlert = [[NSAlert alloc] init];
		[theAlert setMessageText:@"The version 3 GPU functions did not compile."];
		[theAlert setInformativeText:@"The program will run with its version 2.1 GPU functions, without fog length, inverse-square dimming, brightness and the light background.  The compiler's messages are below.  You can select and copy them."];
		[theAlert setAccessoryView:theScrollView];
		//	Since version 6.3.15:  hover explanations (see CurvedSpacesExplained.h, which the tests that compile this file don't have).
		theButton = [theAlert addButtonWithTitle:@"Continue"];
		if ([theButton respondsToSelector:NSSelectorFromString(@"setExplanation:")])
		{
			[theButton		setValue:@"Goes on without those parts of the drawing. The rest of the program works as usual." forKey:@"explanation"];
			[theScrollView	setValue:@"Shows the compiler's messages. Select and copy them if you want to ask someone about them." forKey:@"explanation"];
		}
		[theAlert runModal];
	});
#endif
}
