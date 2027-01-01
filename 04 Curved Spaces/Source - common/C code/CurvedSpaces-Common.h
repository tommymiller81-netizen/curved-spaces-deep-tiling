//	CurvedSpaces-Common.h
//
//	Platform-independent definitions for Curved Spaces' internal code.
//	The internal code doesn't know or care what platform (iOS or macOS) it's running on.
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling (see "Read Me - Deep Tiling.txt").

#pragma once

#include "GeometryGames-Common.h"
#include "GeometryGamesMatrix44.h"
#include "GeometryGamesUtilities-SIMD.h"


//	Don't let the user open more than one window at once.  
//	On my 2006 iMac's Radeon X1600, opening 2 or 3 windows 
//	with depth buffers, or 3 or 4 windows without depth buffers, 
//	suddenly brings the computer to a near standstill.
//	On my 2008 MacBook's GeForce 9400M the problem seems not to occur.
//	To enable multiple-window support for testing purposes, 
//	uncomment the following line.
//#define ALLOW_MULTIPLE_WINDOWS
#ifdef ALLOW_MULTIPLE_WINDOWS
#warning ALLOW_MULTIPLE_WINDOWS is enabled
#endif


//	When the 3-torus is first introduced in the Shape of Space lecture,
//	it's nice to start with walls closed and zero speed.
//#define START_STILL
#ifdef START_STILL
#warning START_STILL is enabled
#endif

//	For the Shape of Space presentation it’s nice
//	to be able to move the Earth.  I've suppressed this feature
//	from the public version because it introduces artifacts:
//	1.	The centerpiece may extend beyond the fundamental domain,
//		leading to a "popping" artifact when the fundamental domain
//		passes outside the view pyramid and no longer gets drawn.
//	2.	The centerpiece also suffers a noticeable "popping" artifact
//		when it's near the back of the visible region in the flat case.
//		In such cases the beams also "pop" in theory,
//		but in practice they're not noticeable.
//	3.	The wrong resolution might get used for the spinning Earth,
//		because it's no longer at the center.
//#define CENTERPIECE_DISPLACEMENT
#ifdef CENTERPIECE_DISPLACEMENT
#warning CENTERPIECE_DISPLACEMENT is enabled
#endif

//	For the Shape of Space presentation it’s nice
//	to start outside the dodecahedron and then move in.
//	I’m not sure whether this will work well
//	in the publicly released version or not, because
//	of potential conflicts with existing features.
//	So for now let’s keep it as a compile-time option.
//#define START_OUTSIDE
#ifdef START_OUTSIDE
#warning START_OUTSIDE is enabled
#endif

//	For the Non-Euclidean Billiards talk it's nice to start
//	with the walls mostly open, leaving beams to represent
//	the geodesics (at least in spaces where the beams
//	continue straight through the vertices and out the other side).
//	This option also leaves the observer hidden by default.
//
//		See the file
//			"Mystery Spaces - Read Me.txt"
//		for instructions on how to install the Mystery Spaces.
//
//#define NON_EUCLIDEAN_BILLIARDS
#ifdef NON_EUCLIDEAN_BILLIARDS
#warning NON_EUCLIDEAN_BILLIARDS is enabled
#endif

//	To produce a good screenshot, tile deep (can also omit the centerpiece
//	in the home cell to avoid obscuring the view) (might also want
//	to improve the level-of-detail of the spinning Earths)
//	(hmmm... maybe current off-the-shelf settings are OK).
//#define HIGH_RESOLUTION_SCREENSHOT
#ifdef HIGH_RESOLUTION_SCREENSHOT
#warning HIGH_RESOLUTION_SCREENSHOT is enabled
#define SCREENSHOT_FOR_GEOMETRY_GAMES_CURVED_SPACES_PAGE
#endif

//	Use PREPARE_FOR_SCREENSHOT while looking
//	for an aesthetically pleasing view of each space, and then...
//#define PREPARE_FOR_SCREENSHOT
#ifdef PREPARE_FOR_SCREENSHOT
#warning PREPARE_FOR_SCREENSHOT is enabled
#endif
//	...use MAKE_SCREENSHOTS to reproduce the aesthetically pleasing views
//	whenever they're needed for screenshots.
//#define MAKE_SCREENSHOTS
#ifdef MAKE_SCREENSHOTS
#warning MAKE_SCREENSHOTS is enabled
#endif

#if defined(PREPARE_FOR_SCREENSHOT) && defined(MAKE_SCREENSHOTS)
#error You can’t use a previous screenshot configuration while preparing a new one.
#endif


//	A quick-and-dirty hack to show the corkscrew axes
//	in the Hantzsche-Wendt space, for Jon Rogness to use
//	in one of his MathFest 2010 talks.
//#define HANTZSCHE_WENDT_AXES
#ifdef HANTZSCHE_WENDT_AXES
#warning HANTZSCHE_WENDT_AXES is enabled
#endif

//	For the Spazi Finiti or Spin Graphics talks
//	we want to start with beams but no centerpiece.
//	We also want to be able to show Clifford parallels
//	while in a prism space.  And for the Spin Graphics talk
//	we need to show 1, 2 and 3 sets of mutually orthogonal
//	Clifford parallels.
//#define CLIFFORD_FLOWS_FOR_TALKS
#ifdef CLIFFORD_FLOWS_FOR_TALKS
#warning CLIFFORD_FLOWS_FOR_TALKS is enabled
#endif

//	To generate the Tiling View images for the 3rd edition of The Shape of Space.

//#define SHAPE_OF_SPACE_CH_7
#ifdef SHAPE_OF_SPACE_CH_7
#warning SHAPE_OF_SPACE_CH_7 is enabled
#endif

//#define SHAPE_OF_SPACE_CH_15
#ifdef SHAPE_OF_SPACE_CH_15
#warning SHAPE_OF_SPACE_CH_15 is enabled
#endif

//#define SHAPE_OF_SPACE_CH_16	3	//	= 3 or 6, for Figure 16.3 or 16.6
#ifdef SHAPE_OF_SPACE_CH_16
#warning SHAPE_OF_SPACE_CH_16 is enabled
#endif

#if (defined(SHAPE_OF_SPACE_CH_7) || defined(SHAPE_OF_SPACE_CH_15) || defined(SHAPE_OF_SPACE_CH_16))
#define PRINT_USER_BODY_PLACEMENT
#endif


//	π
#define PI	3.14159265358979323846


//	The  up -arrow key decreases the user's speed by USER_SPEED_INCREMENT.
//	The down-arrow key increases the user's speed by USER_SPEED_INCREMENT.
//	The space bar sets the user's speed to zero.
#define USER_SPEED_INCREMENT	0.02
#define MAX_USER_SPEED			0.25


//	Clifford parallels options
typedef enum
{
	CliffordNone,
	CliffordBicolor,
	CliffordCenterlines,
	CliffordOneSet,
	CliffordTwoSets,
	CliffordThreeSets
} CliffordMode;


//	Opaque typedef
typedef struct HEPolyhedron	DirichletDomain;


//	Transparent typedefs

typedef enum
{
	SpaceNone,
    SpaceSpherical,
    SpaceFlat,
    SpaceHyperbolic
} SpaceType;

typedef enum
{
	ImagePositive,	//	not mirror-reversed
	ImageNegative	//	mirror-reversed
} ImageParity;

typedef enum
{
	BoxFull,	//	render into the full clipping box  0  ≤ z ≤  w
	BoxFront,	//	render into the front half         0  ≤ z ≤ w/2
	BoxBack		//	render into the back  half        w/2 ≤ z ≤  w
} ClippingBoxPortion;

typedef struct
{
	double	v[4];
} Vector;

typedef struct
{
	double		m[4][4];
	ImageParity	itsParity;	//	Is determinant positive or negative?
} Matrix;

typedef struct
{
	unsigned int	itsNumMatrices;
	Matrix			*itsMatrices;
} MatrixList;

#define MAX_FILL_GROUPS	12	//	added December 2026 (version 6.1):  1 + NUM_OBJECT_SLOTS (see FillGroup())
#define MAX_THINNING_ROWS	(MAX_FILL_GROUPS - 1)	//	added December 2026 (version 6.2):  NUM_OBJECT_SLOTS (the name stays from the thinning, gone in version 6.3.2)

typedef struct
{
	Matrix			itsMatrix;
	Vector			itsCellCenterInWorldSpace;
	double			itsDistanceCameraToCellCenter;	//	version 6.3.5:  rounded to the nearest multiple of CELL_DISTANCE_STEP
	uint32_t		itsScatterSeed;	//	added November 2026 (version 5):  see TileScatterSeed()
	uint32_t		itsFillNumbers;	//	added December 2026 (version 6.1):  see RefreshTileFill()
	uint64_t		itsFillWord;	//	version 6.1:  which rows of objects the tile shows, and its numbers several per tile
	uint32_t		itsOrderRank,	//	added December 2026 (version 6.3.5):  the cell's place among the visible cells in
					itsOrderRound;	//		the honeycomb's sort of number itsOrderRound (see CullAndSortVisibleCells())
} Honeycell;
typedef struct
{
	//	A fixed list of the cells, sorted relative
	//	to their distance from the basepoint (0,0,0,1).
	unsigned int	itsNumCells;
	Honeycell		*itsCells;

	//	At render time, we'll let CullAndSortVisibleCells() make a temporary list
	//	of the visible cells and sort them according to their distance
	//	from the observer (near to far).  While it's at it, CullAndSortVisibleCells()
	//	will count how many of those cells will be "plain" (not mirror-reversed)
	//	and how many will be "reflected" (mirror-reversed) after factoring in
	//	the parity of the current view matrix.
	//
	//		itsNumVisibleCells = itsNumVisiblePlainCells + itsNumVisibleReflectedCells
	//
	unsigned int	itsNumVisibleCells,
					itsNumVisiblePlainCells,		//	non mirror-reversed, after accounting for view matrix parity
					itsNumVisibleReflectedCells;	//	    mirror-reversed, after accounting for view matrix parity
	Honeycell		**itsVisibleCells;

	//	Added December 2026 (version 6.1):  whether the cells' itsFillNumbers hold their
	//	random and their even numbers yet, and the signature of the settings that the cells'
	//	itsFillWord was computed for, or 0 if none (see RefreshTileFill()).
	bool			itsFillRandomReady,
					itsFillEvenReady;
	uint64_t		itsFillSignature;

	//	Added December 2026 (version 6.1):  for each group g > 0 of tile numbers (a row's own;
	//	see FillGroup()), the cells' even numbers, or NULL until a row needs them.  Group 0's
	//	are the high 16 bits of the cells' itsFillNumbers.
	uint16_t		*itsFillGroupEven[MAX_FILL_GROUPS];

	//	(Versions 6.2 to 6.3.1 kept here, for the de Sitter view's thinning, a number for each cell
	//	and for each row the cells that might keep one of its objects, with their blocks of objects.
	//	Version 6.3.2 has no thinning.)

	//	Added December 2026 (version 6.3):  for each row of several per tile (by its ObjectSlot)
	//	that may show more than TILE_FILL_COUNT_MASK in a tile while the tiles differ, each cell's
	//	number, which the cell's itsFillWord can't hold, or NULL (see RefreshTileFill() and
	//	CellSeveralCount()).
	uint16_t		*itsFillCounts[MAX_THINNING_ROWS];

	//	Added December 2026 (version 6.3.5):  what the sorts that keep the order of equally far tiles
	//	and objects remember from one frame to the next:  the number of the last sort of the visible
	//	cells that kept it (each cell keeps its place in that sort;  see CullAndSortVisibleCells()),
	//	and the de Sitter view's objects of its last pass that kept it, each with its place in its row
	//	(see CollectDeSitterRows()), or NULL.
	uint32_t				itsOrderRound;
	struct DeSitterOrder	*itsDeSitterOrder;
} Honeycomb;

//	Added November 2026 (version 3):  coloring by redshift.
typedef enum
{
	RedshiftColoringNone,
	RedshiftColoringRedBlue,	//	blue at z = 0, shading to red as z grows
	RedshiftColoringSpectrum	//	blue, cyan, green, yellow, red
} RedshiftColoring;

//	Added December 2026 (version 6.1.1):  the relation that gives each image's
//	redshift z and luminosity distance D_L from its distance d (h = d, R = 1),
//	chosen on the Light tab in every geometry.  The default, DistanceLawByGeometry,
//	is de Sitter in hyperbolic spaces, the Hubble law in flat spaces and none in
//	spherical spaces, as in versions 6 to 6.1;  see EffectiveDistanceLaw().
//	(Version 6.2:  DistanceLawElliptical, de Sitter's law in his elliptical space, the default
//	in spherical spaces while the de Sitter view is on.  The settings store a law by its number,
//	so new laws go at the end.)
//	(Version 6.2 also:  two laws to choose, never defaults.  They keep de Sitter's redshift and
//	take the luminosity distance that his metric gives a source at rest, (z + 1)² times the
//	distance above:  each photon arrives with 1/(z + 1) of its energy, and the photons arrive
//	at 1/(z + 1) of the rate at which they left.  See DistanceLawUsesMetricBrightness().)
typedef enum
{
	DistanceLawByGeometry,	//	the default
	DistanceLawDeSitter,	//	z + 1 = cosh d,  D_L = tanh d
	DistanceLawHubble,		//	z = d,  D_L = d  (q₀ = 1)
	DistanceLawNone,		//	no inverse-square dimming and no redshift colors
	DistanceLawElliptical,	//	z + 1 = 1/cos d,  D_L = sin d,  out to the horizon at d = π/2
	DistanceLawDeSitterMetric,		//	z + 1 = cosh d,  D_L = sinh d cosh d
	DistanceLawEllipticalMetric		//	z + 1 = 1/cos d,  D_L = sin d / cos² d,  out to the horizon at d = π/2
} DistanceLaw;

typedef enum
{
	CenterpieceNone,
	CenterpieceEarth,
	CenterpieceGalaxy,
	CenterpieceGyroscope,
	CenterpieceEllipticalGalaxy,	//	added November 2026 (version 4):  a spherical galaxy, drawn as a glowing ball
	CenterpieceGalaxyCluster,		//	added November 2026 (version 5):  a cluster of galaxies
	CenterpiecePointSource,			//	added November 2026 (version 6.0.1):  a round point of fixed size on the screen
	CenterpieceQuasar,				//	added November 2026 (version 6.0.1):  a point-like nucleus, its halo and a faint host galaxy
	CenterpieceIrregularGalaxy,		//	added December 2026 (version 6.1):  a clumpy, lopsided disk, in eight variants
	CenterpieceStarHubble,			//	added December 2026 (version 6.1):  a star with Hubble's four diffraction spikes
	CenterpieceStarWebb				//	added December 2026 (version 6.1):  a star with Webb's six spikes and two short ones
									//	(The settings store a kind by its number, so new kinds go at the end.)
#ifdef SHAPE_OF_SPACE_CH_7
	, CenterpieceCube	//	For figures in Chapter 7 of The Shape of Space
#endif
} CenterpieceType;

//	Added November 2026 (version 4):  progress reports and cancellation.
//
//	The long computations -- finding the tiles, building the Dirichlet domain
//	and the honeycomb, assigning the objects at shared vertices -- call
//	ReportProgress() every few thousand steps.  When the platform-dependent code
//	has installed a callback with StartProgress(), ReportProgress() passes it
//	the fraction of the whole job done so far, and returns false once the
//	callback has returned false (the user asked to stop).  The computation then
//	stops and returns BUILD_CANCELLED.  PlanProgress() divides a job into stages,
//	each with its expected number of steps and its share of the expected time.
//	All of this runs on the main thread.
typedef enum
{
	ProgressPhaseNone,
	ProgressPhaseTiles,			//	finding the tiles (breadth-first search through the group)
	ProgressPhaseSorting,		//	sorting them by distance
	ProgressPhaseDomain,		//	building the Dirichlet domain
	ProgressPhaseHoneycomb,		//	storing the tiles in the honeycomb
	ProgressPhaseVertices		//	deciding which tile carries the object at each shared vertex
} ProgressPhase;

typedef struct
{
	ProgressPhase	itsPhase;
	double			itsSteps,	//	expected number of steps (0 if not known)
					itsWeight,	//	expected share of the job's time (any positive scale)
					itsShape;	//	p such that, with a fraction x of the steps done, about x^p of the stage's time
								//	has passed (0 for p = 1:  the steps take equal times)
} ProgressStage;

typedef struct
{
	ProgressPhase	itsPhase;
	double			itsDone,		//	steps done in the current stage
					itsTotal,		//	steps expected in the current stage (0 if not known)
					itsFraction;	//	fraction of the whole job done, 0 to 1, or -1 if not known
	bool			itsTotalIsEstimate;
} ProgressReport;

typedef bool	(*ProgressCallback)(void *aContext, const ProgressReport *aReport);	//	returns false to stop

extern const Char16	gBuildCancelledText[];
#define BUILD_CANCELLED		((ErrorText) gBuildCancelledText)
#define MAX_PROGRESS_STAGES	12

#ifdef START_OUTSIDE
typedef enum
{
	ViewpointIntrinsic,		//	normal operation
	ViewpointExtrinsic,		//	external view of fundamental domain
	ViewpointEntering		//	transition from extrinsic to intrinsic
} Viewpoint;
#endif


//	Added November 2026:  objects at the centers of the Dirichlet domain's faces.
//
//	Each face of the tiling is shared by two tiles.  To put exactly one object
//	on each face of the tiling, the renderer draws an object
//
//		- on each FaceCenterPrimary face, in every tile,
//		- on each FaceCenterSelfPaired face (a face glued to itself by a reflection),
//			only in the tiles with the same parity as the view, and
//		- on FaceCenterSecondary faces (the mates of primary faces), never.
//
//	Point sources are cheap, so they get drawn on all faces in all tiles;
//	coincident points look the same as single points.
//
#define MAX_FACE_CENTERS	256
typedef enum
{
	FaceCenterPrimary,
	FaceCenterSecondary,
	FaceCenterSelfPaired
} FaceCenterKind;

//	Added November 2026:  where the copies of the centerpiece go.
typedef enum
{
	ObjectsAtCellCenters,	//	at the center of each tile (Curved Spaces' usual behavior)
	ObjectsAtFaceCenters,	//	at the center of each face of the tiling
	ObjectsAtVertices,		//	at each vertex of the tiling
	ObjectsScattered		//	added November 2026 (version 5):  several at chosen points in each tile
} ObjectLocation;

//	Added November 2026 (version 5):  several kinds of objects at once.
//	Modified November 2026 (version 6):  four placements, each with its own kind of object.
//
//	ModelData's itsObjects[] holds the settings of each placement (ObjectSlot):
//	the tile centers, the face centers, the vertices, and several per tile.
//	Each placement may show any kind of object (itsKind:  Earth, spiral galaxy,
//	elliptical galaxy, galaxy cluster, gyroscope) at its own size.  Several per tile
//	puts itsCount objects in each tile, at random or evenly spread points of the
//	Dirichlet domain:  either the same points in every tile, so that every tile holds
//	images of the same objects, as in a multiply connected space, or, with
//	itsDifferentPerTile, points chosen for each tile from a pool of SCATTER_POOL_SIZE
//	random points (see TileHash() and ScatterPoolIndex()).  Objects at face centers
//	and vertices turn their axis (a galaxy's disk normal, Earth's or the gyroscope's
//	spin axis) along the line from the tile's center through their point, so a spiral
//	galaxy at a face center lies in the face;  the others keep Weeks' tilt.
//	itsCenterpieceType remains, as the first kind shown (or CenterpieceNone),
//	for the code that expects a single centerpiece.
typedef enum
{
	ObjectSlotCenter,	//	at the center of each tile
	ObjectSlotFace,		//	at the center of each face of the tiling
	ObjectSlotVertex,	//	at each vertex of the tiling
	ObjectSlotSeveral,	//	several at chosen points in each tile
	ObjectSlotSeveral2,	//	version 6.0.1:  up to three more kinds several per tile, at the same points
	ObjectSlotSeveral3,	//		(see SeveralFirst())
	ObjectSlotSeveral4,
	ObjectSlotSeveral5,	//	version 6.1:  up to eight kinds several per tile
	ObjectSlotSeveral6,
	ObjectSlotSeveral7,
	ObjectSlotSeveral8,
	NUM_OBJECT_SLOTS
} ObjectSlot;
#define MAX_SEVERAL_KINDS		8		//	ObjectSlotSeveral to ObjectSlotSeveral8 (version 6.0.1:  4)
_Static_assert(MAX_FILL_GROUPS == 1 + NUM_OBJECT_SLOTS, "MAX_FILL_GROUPS must be 1 + NUM_OBJECT_SLOTS");
#define NUM_OBJECT_TYPES		12		//	room for every CenterpieceType (version 6.0.1:  and the cube;  version 6.1:  and three new kinds)
#define MIN_OBJECT_LUMINOSITY	(1.0/16.0)	//	version 6.0.1:  the range of each placement's luminosity
#define MAX_OBJECT_LUMINOSITY	256.0
#define MAX_SCATTERED_OBJECTS	64		//	the most of a row in a tile, and of the rows that share points together,
										//		that every view draws as version 6.2 drew them (see SeveralDrawLimit())
#define SCATTER_POOL_SIZE		1024	//	a power of 2 (see ScatterPoolIndex())
#define MAX_DENSE_OBJECTS		1024	//	version 6.3:  the most in the de Sitter view of a hyperbolic space
										//		(version 6.3.12:  in every view;  see SeveralLimit())
_Static_assert(MAX_DENSE_OBJECTS == SCATTER_POOL_SIZE, "a tile's points from the pool must all differ");

//	Added December 2026 (version 6.3.12):  the dense rows.  When the rows of several per tile hold
//	more than MAX_SCATTERED_OBJECTS in a tile (see DenseRowsDrawn()), a view that draws the tiles'
//	objects tile by tile on the GPU draws those rows in the tiles nearest the observer only:  out to
//	the depth at which the tiles kept in view hold, on average, DENSE_BUDGET_AIM of the frame budget
//	(itsDenseBudget objects of those rows in a frame, all of them together), and never in more tiles
//	than the budget itself allows (see CutDenseRows() in CurvedSpacesOptions.c).
#define DEFAULT_DENSE_BUDGET	100000u
#define MIN_DENSE_BUDGET		10000u
#define MAX_DENSE_BUDGET		10000000u
#define DENSE_BUDGET_AIM		0.9

typedef struct
{
	bool			itsActive,				//	the frame draws dense rows tile by tile
					itsCut,					//	they stop short of the tiles kept in view, at itsDepth
					itsLimitReached;		//	the budget itself stopped them short of itsDepth in this frame
	double			itsDepth,				//	the farthest distance of a tile's center that shows them,
											//		INFINITY when they aren't cut
					itsAimDepth;			//	the depth at which the tiles kept hold DENSE_BUDGET_AIM of the
											//		budget on average, INFINITY when they hold less;  itsDepth
											//		but for itsLimitReached (the legend shows it;  see LegendText())
	unsigned int	itsObjectsPerTile,		//	the dense rows' objects in a tile, all of them together
					itsBudget,				//	the frame budget
					itsNumTiles,			//	the nearest tiles kept in view that show them
					itsNumPlainTiles,		//		of which plain
					itsNumReflectedTiles;	//		and reflected
} DenseRowsCut;

typedef struct
{
	//	The inputs of the depth last worked out, and the depth (see CutDenseRows()).
	bool		itsValid;
	SpaceType	itsSpaceType;
	double		itsTilesPerUnitVolume,
				itsSlopeX,
				itsSlopeY,
				itsTileRadius,
				itsTilingRadius,
				itsNumTiles,
				itsDepth;
} DenseDepthMemo;

//	Added December 2026 (version 6.1):  some tiles filled and the others empty, and the number
//	of each kind several per tile varying from tile to tile, both perhaps with the distance d
//	from the start (the basepoint), from their values at d = 0 to their far values at d = D,
//	and the far values beyond (see RefreshTileFill() and FillFraction()).  Each row of objects
//	(each ObjectSlot) has its own settings (see ObjectSettings).
typedef enum
{
	TrendNone,			//	the same at every distance
	TrendLinear,		//	linear in d up to D
	TrendExponential	//	exponential in d up to D
} DistanceTrend;
typedef enum
{
	ScatterNone,		//	every tile the same number
	ScatterUniform,		//	the number times a factor uniform from 0 to 2
	ScatterExponential	//	the number times an exponential factor of mean 1 (cut off at 4.83)
} CountScatter;
//	A cell's itsFillWord (64 bits;  the GPU functions read it as two 32-bit words, low then high):
//		bit 31			TILE_FILL_EMPTY:  the tile shows none of its objects;
//		bits 28-30		the tile centers', face centers' or vertices' row is empty in this tile;
//		bits 0-27		the numbers of rows 0-3 of several per tile, 7 bits each (bits 7r to 7r + 6);
//		bits 32-59		those of rows 4-7 (bits 32 + 7(r - 4) on).
//	See TileFillCount() and TileFillRowEmpty().
#define TILE_FILL_EMPTY			0x80000000u
#define TILE_FILL_ROW_EMPTY_BIT	28u
#define TILE_FILL_COUNT_BITS	7u
#define TILE_FILL_COUNT_MASK	0x7Fu
#define MIN_FILL_DISTANCE		0.125			//	the range of the distance D
#define MAX_FILL_DISTANCE		1024.0
#define MAX_COUNT_FAR_FACTOR	8.0				//	the range of the factor at D (from 0)

//	Added December 2026 (version 6.1):  a row's choice of tile numbers (ObjectSettings' itsFillTiles).
//	Rows that use the same numbers fill nested sets of tiles when they choose them the same way
//	(at random or evenly):  a row filled at a lower percentage shows only in tiles that a row filled
//	at a higher one shows in.  Rows with different numbers fill their tiles independently.
#define FILL_TILES_SHARED		(-1)	//	the numbers all such rows share (the default)
#define FILL_TILES_OWN			(-2)	//	the row's own numbers
										//	0 to NUM_OBJECT_SLOTS - 1:  the same numbers as that row, chosen as it chooses

//	Added December 2026 (version 6.1):  each row's variety.  The row's objects may differ from one
//	another in orientation, brightness, size and color (see ObjectSettings).  RefreshVariety() draws
//	each row's values into VARIETY_POOL_SIZE entries (ModelData's itsVariety[]), from the row's own
//	seed, and the GPU functions read them:  an object several per tile takes the entry of its point,
//	and an object at the tile centers, face centers or vertices entry k for the k-th object of every
//	tile ("the same objects") or an entry that the tile's seed picks ("each tile its own objects");
//	see VarietyEntryIndex().
typedef enum
{
	OrientationFixed,		//	as drawn, with Weeks' tilt
	OrientationRandom		//	uniform over all rotations;  elliptical galaxies get a random flattening too
} ObjectOrientation;
typedef enum
{
	BrightnessNone,			//	every object the row's luminosity
	BrightnessLogNormal,	//	log-normal about the row's luminosity, with a spread in magnitudes
	BrightnessSchechter		//	Schechter's law, with L* the row's luminosity, down to a faint limit
} BrightnessLaw;
typedef enum
{
	SizeNone,				//	every object the row's size
	SizeRandom,				//	log-normal about the row's size, with a spread in dex
	SizeTied				//	the row's size times (L/L_row)^beta, times a log-normal spread
} SizeLaw;
typedef enum
{
	ColorNone,				//	the object's own colors
	ColorTint,				//	a random tint towards blue or red
	ColorTwoPopulations		//	a red population and a blue one
} ColorLaw;
#define VARIETY_POOL_SIZE			1024	//	the entries of a row (= SCATTER_POOL_SIZE)
#define NUM_IRREGULAR_VARIANTS		24		//	the irregular galaxy's images (see gIrregularGalaxies)
#define NUM_IRREGULAR_TYPES			8		//	three images of each type
#define IRREGULAR_PER_TYPE			3
#define IRREGULAR_ATLAS_COLUMNS		6		//	"irregular galaxies.png" holds the images in 6 columns and 4 rows,
#define IRREGULAR_ATLAS_ROWS		4		//		image v in column v % 6 and row v / 6, row 0 at the top
#define IRREGULAR_CELL_PX			512
#define IRREGULAR_IMAGES_ALL		(-1)	//	ObjectSettings' itsIrregularImages:  all the images, a type (0 to 7),
#define IRREGULAR_IMAGES_GALAXY(g)	(100 + (int) (g))	//		or one galaxy (100 + its number)
_Static_assert(NUM_IRREGULAR_VARIANTS == NUM_IRREGULAR_TYPES * IRREGULAR_PER_TYPE, "three images of each type");
_Static_assert(NUM_IRREGULAR_VARIANTS == IRREGULAR_ATLAS_COLUMNS * IRREGULAR_ATLAS_ROWS, "the atlas must hold every image");
#define MAX_BRIGHTNESS_SPREAD		3.0		//	magnitudes
#define MIN_SCHECHTER_ALPHA			(-2.0)
#define MAX_SCHECHTER_ALPHA			0.0
#define MIN_SCHECHTER_FAINT_LIMIT	0.5		//	magnitudes below L*
#define MAX_SCHECHTER_FAINT_LIMIT	10.0
#define MAX_SIZE_SPREAD				0.6		//	dex
#define MAX_SIZE_EXPONENT			1.0		//	beta
#define MAX_COLOR_SPREAD			1.0
#define MIN_VARIETY_SIZE			(1.0/16.0)	//	the range of an object's size factor
#define MAX_VARIETY_SIZE			16.0
#define MIN_FLATTENING				0.3		//	an E7 galaxy's axis ratio
typedef struct
{
	float		itsMatrix[9],		//	the object's turn times its size factor, by columns:  the object's point
									//		(x, y, z) about its center goes to x col0 + y col1 + z col2
				itsLuminosity,		//	times the row's luminosity
				itsSize,			//	the size factor, as in itsMatrix
				itsFlattening,		//	an elliptical galaxy's axis ratio, from 1 (E0) to MIN_FLATTENING (E7)
				itsTint[3];			//	times the object's color (linear RGB, of luminance 1)
	uint32_t	itsVariant;			//	0 to NUM_IRREGULAR_VARIANTS - 1
} ObjectVariety;	//	64 bytes, as the GPU functions' ObjectVarietyData

typedef struct
{
	bool			itsShown;
	CenterpieceType	itsKind;				//	version 6:  the kind of object, never CenterpieceNone
	ObjectLocation	itsLocation;			//	version 6:  fixed by the placement (see SlotLocation())
	unsigned int	itsCount;				//	for ObjectsScattered:  1 to MAX_DENSE_OBJECTS (version 6.3;  the views
											//		draw it as SeveralCount() fits it;  was 1 to MAX_SCATTERED_OBJECTS)
	bool			itsEvenlySpread,		//	for ObjectsScattered:  evenly spread points rather than random ones
					itsDifferentPerTile;	//	for ObjectsScattered:  each tile its own random points
	double			itsScale;				//	size relative to the normal size (point size for point sources)
	unsigned int	itsSeed;				//	for the random points
	double			itsLuminosity;			//	version 6.0.1:  relative to the usual, MIN_ to MAX_OBJECT_LUMINOSITY;
											//		it multiplies the brightness, before the inverse-square dimming

	//	Added December 2026 (version 6.1):  which tiles show the row's objects, and, for several
	//	per tile, how many (see RefreshTileFill()).  A tile shows them when its number, random or
	//	spread evenly, is less than the fraction filled at its distance d from the start:
	//	itsFillPercent at d = 0, itsFillFarPercent at d = itsFillDistance and beyond, along
	//	itsFillTrend in between.  A row of several per tile shows, in a tile that shows it, its
	//	count times the trend factor (1 at d = 0, itsCountFarFactor at d = itsCountDistance and
	//	beyond) times the tile's scatter factor (mean 1), rounded at random to a whole number of
	//	the same mean.  The tile at the start always shows every row.
	double			itsFillPercent,			//	0 to 100;  100 fills every tile, as before
					itsFillFarPercent,
					itsFillDistance;
	bool			itsFillEvenlyFlag;		//	false = at random, true = spread evenly
	DistanceTrend	itsFillTrend;
	int				itsFillTiles;			//	FILL_TILES_SHARED, FILL_TILES_OWN or another row's ObjectSlot
	DistanceTrend	itsCountTrend;			//	several per tile only
	double			itsCountFarFactor,
					itsCountDistance;
	CountScatter	itsCountScatter;
	bool			itsOwnPoints;			//	several per tile after the first row:  points of its own
											//		rather than the first row's (see PointsSlot())

	//	Added December 2026 (version 6.1):  the row's variety (see ObjectVariety and RefreshVariety()).
	//	Each law draws its values from its own stream of random numbers, so changing one law
	//	leaves the others' values as they were.
	ObjectOrientation	itsOrientation;
	BrightnessLaw	itsBrightnessLaw;
	double			itsBrightnessSpread,	//	log-normal:  sigma, in magnitudes
					itsSchechterAlpha,		//	Schechter:  the faint-end slope alpha
					itsSchechterFaintLimit;	//		and the faint limit, in magnitudes below L*
	SizeLaw			itsSizeLaw;
	double			itsSizeSpread,			//	sigma, in dex
					itsSizeExponent;		//	tied to brightness:  beta
	ColorLaw		itsColorLaw;
	double			itsColorSpread,			//	sigma of the tint (1 = the full red or blue tint)
					itsRedFraction;			//	two populations:  the fraction red, 0 to 1
	bool			itsOwnObjects;			//	tile centers, face centers and vertices:  each tile its own
											//		objects rather than the same ones (several per tile
											//		follow their points' itsDifferentPerTile)
	unsigned int	itsVarietySeed;
	int				itsIrregularImages;		//	version 6.1, step 8:  the irregular galaxy's images to draw from,
											//		IRREGULAR_IMAGES_ALL, a type or IRREGULAR_IMAGES_GALAXY(g)
} ObjectSettings;

//	Added December 2026 (version 6.1, step 8):  the irregular galaxy's images, real Hubble and
//	Webb images of peculiar galaxies (see gIrregularGalaxies in CurvedSpacesOptions.c).
typedef struct
{
	const char		*itsKey,			//	in the settings
					*itsName,			//	in the menus
					*itsDescription,
					*itsCredit;
	unsigned int	itsType;			//	0 to NUM_IRREGULAR_TYPES - 1
} IrregularGalaxyInfo;
typedef struct
{
	const char		*itsKey,
					*itsName;
} IrregularTypeInfo;

//	Added November 2026 (version 5):  the galaxy cluster, one fixed arrangement of
//	galaxies, the same in every image (see MakeGalaxyCluster() in CurvedSpacesOptions.c).
//	Lengths are in units of the cluster's radius.
#define CLUSTER_NUM_ELLIPTICALS		40		//	besides the brightest galaxy
#define CLUSTER_NUM_SPIRALS			10
#define CLUSTER_MAX_MEMBERS			(2 + CLUSTER_NUM_ELLIPTICALS + CLUSTER_NUM_SPIRALS)
#define CLUSTER_NEAR_ELLIPTICALS	12		//	how many ellipticals and spirals moderately distant
#define CLUSTER_NEAR_SPIRALS		3		//		images show, besides the brightest galaxy and the light

typedef enum
{
	ClusterLight,		//	the intracluster light, a large faint glow
	ClusterElliptical,	//	a glow, drawn as the elliptical galaxy is
	ClusterSpiral		//	Weeks' galaxy image on a square
} ClusterMemberType;

typedef struct
{
	ClusterMemberType	itsType;
	double				itsCenter[3];
	double				itsRadius;		//	the glow's radius, or half the square's side
	double				itsColor[3];	//	linear sRGB, premultiplied:  the glow's color at its center,
										//		or the factor for the spiral's image
	double				itsAxes[2][3];	//	spirals only:  orthonormal axes of the square
	double				itsLuminosity;	//	in units of L* (0 for the intracluster light)
} ClusterMember;

typedef struct
{
	unsigned int	itsNumMembers;
	ClusterMember	itsMembers[CLUSTER_MAX_MEMBERS];	//	the intracluster light, the brightest galaxy,
														//		the other ellipticals, then the spirals,
														//		each group by decreasing luminosity
	double			itsNearLightColor[3];				//	the intracluster light's color in moderately distant
														//		images, which show only the brightest galaxies:
														//		it also carries the light of the galaxies left out
	ClusterMember	itsDistantImage;					//	one glow with the cluster's total light
} GalaxyCluster;

//	Added November 2026:  objects at the vertices of the tiling.
//
//	The face pairings sort the Dirichlet domain's vertices into classes.
//	In a manifold each vertex of the tiling is the image of each class
//	representative under exactly one group element, so drawing one object
//	per class in every tile puts exactly one object at each vertex.
//	In an orbifold a vertex may be fixed by a nontrivial group element
//	(for example, three mirrors meet at each vertex of the mirrored
//	right-angled dodecahedron, so 8 tiles share it).  The tiles sharing
//	a vertex then agree that the one whose center lies nearest
//	the basepoint carries the object; RefreshVertexOwnership() records
//	that choice as one bit per class, so at most 64 classes get objects.
//
#define MAX_VERTEX_CLASSES	64


//	Added November 2026 (version 3):  depth cues and field of view.
//	All lengths are in the program's own units, in which spherical and
//	hyperbolic spaces have curvature radius 1.
//	The dimming reference D₀ is the luminosity distance out to which images
//	keep their full brightness when inverse-square dimming is on (version 6:
//	a setting, "Full brightness to").  The Brightness slider rescales the result.
//	The redshift range z_max is the redshift that takes the last color of the
//	redshift colors (version 6;  see RedshiftColorParameter()).
#define DEFAULT_DIMMING_REFERENCE		0.25
#define MIN_DIMMING_REFERENCE			0.001
#define MAX_DIMMING_REFERENCE			100.0
#define DEFAULT_REDSHIFT_RANGE			200.0
#define MIN_REDSHIFT_RANGE				0.1
#define MAX_REDSHIFT_RANGE				1.0e6
//	Added December 2026 (version 6.2):  with "Black beyond the range" on, the color ramp ends
//	at this value of the color parameter t, and the light fades from there to nothing at t = 1
//	(see itsBlackBeyondRange).  GPU_REDSHIFT_BLACK_START in CurvedSpacesGPUDefinitions.h
//	must have the same value.
#define REDSHIFT_BLACK_START			0.75
#define MIN_DEPTH_TRIM					0.25	//	the "Draw out to" slider's lower end (version 6.0.1)
#define START_VIEW_HALF_ANGLE			0.95531661812450927816	//	atan(√2):  a 90° view of any shape (version 6, see ComputeStartingPlacement())
#define CUSTOM_SPACE_APERTURE			0.9375	//	the thinnest walls that still show (version 6)
#define DEFAULT_FOG_LENGTH				8.0		//	λ
#define MIN_FOG_LENGTH					0.25
#define MAX_FOG_LENGTH					256.0
#define DEFAULT_FIELD_OF_VIEW			90.0	//	degrees, Weeks' fixed value
#define MIN_FIELD_OF_VIEW				0.01	//	degrees (version 6.1:  was 0.1;  the Hubble Deep Field is 0.020 wide,
											//		and the GPU's positions stay within a pixel there, see narrow_test.c)
#define MIN_VERTEX_FIGURE_SCALE			0.25
#define MAX_VERTEX_FIGURE_SCALE			4.0
#define MIN_BRIGHTNESS					(1.0/16.0)
#define MAX_BRIGHTNESS					256.0
#define MAX_TELESCOPE_TILES				12000000	//	about 4 GB while the telescope tiling is built (version 6.1; 6 GB before)
#define MAX_HONEYCOMB_CELLS				(0xFFFFFFFFu / (unsigned int) sizeof(Honeycell))	//	version 6:  the limit in AllocateHoneycomb()
#define TELESCOPE_CONE_MARGIN			1.25		//	the cone's half-angle, relative to the view's half-diagonal

//	Added November 2026 (version 5):  the horn, the region of the automatic deep build.
//	Modified November 2026 (version 6):  the deep tiling is the full tiling plus a horn beyond it.
//	Seen from the observer, looking along the direction of view, the horn holds the tiles that
//	"Draw deeper as the view narrows" draws for the field of view it was built for and every
//	narrower one its depth allows:  at a distance d, the smaller of the cone of that field
//	(itsBaseHalfAngle, TELESCOPE_CONE_MARGIN times the view's half-diagonal) and the cone of
//	the field whose automatic depth is d (see HornHalfAngle() in CurvedSpacesFileIO.c), so it
//	narrows with distance.  Only the tiles beyond the full tiling (translation distance more
//	than itsFullTilingRadius) are kept;  the full tiling supplies the rest, in every direction.
//	Tiles whose centers lie within itsMargin of the horn are kept too.  The half-angles
//	of the automatic depth are tabulated at HORN_TABLE_SIZE + 1 evenly spaced distances
//	from D to itsTableEnd.
#define HORN_TABLE_SIZE					1024
typedef struct HornBuildInputs	HornBuildInputs;	//	see PrepareHornBuild()
#define HORN_TILE_BUDGET				6000000		//	about 1.7 GB while the horn is built (measured, Seifert-Weber space)
#define HORN_MIN_GAIN					0.05		//	version 6:  a horn is built only if it draws at least this much deeper than the full tiling
#define HORN_SINGLE_STAGE_TILES			400000		//	version 6:  a larger horn comes in two stages, the first for the current view
#define HORN_DUPLICATE_BAND				1.0e-6		//	version 6:  tiles this near the full tiling's edge may be in both (see MergeHoneycombs())
#define HORN_ANGLE_TOLERANCE			1.0e-6		//	version 6:  radians;  a still view's aim angle comes out near 1e-8, not 0
typedef struct
{
	SpaceType	itsSpaceType;
	double		itsDrawDepth,		//	D, the drawing depth of the 90° view ("Draw out to")
				itsMaxDepth,		//	the horn's depth, at most itsTableEnd
				itsTableEnd,		//	the automatic depth of the narrowest field of view
				itsAspect,			//	the view's half-diagonal over its half-width along the larger side
				itsWideHalfAngle,	//	the cone half-angle of the 90° view
				itsBaseHalfAngle,	//	version 6:  the cone half-angle of the field the horn was built for
				itsBaseField,		//	version 6:  that field of view, in degrees
				itsFullRadius,		//	version 6:  the depth the full tiling can be drawn to (its itsMaxHorizonRadius)
				itsFullTilingRadius,//	version 6:  the full tiling holds every tile within this translation distance
				itsNarrowFrom,		//	version 6:  nearer than this the search follows the horn's width there (see HornAccepts())
				itsMargin,
				itsSinhMargin,		//	sinh(itsMargin), or itsMargin in flat space
				itsPadding,			//	the search goes this much deeper, as the telescope build's does
				itsHalfAngles[HORN_TABLE_SIZE + 1];
} HornShape;

//	Added November 2026 (version 6.0.1):  what the legend in the view shows, one line each,
//	in this order (see LegendText()).
typedef enum
{
	LegendItemSpace			= 0x0001,
	LegendItemTilesVisible	= 0x0002,
	LegendItemDrawDepth		= 0x0004,	//	r_max, the depth drawn now
	LegendItemFieldOfView	= 0x0008,
	LegendItemBuildRadius	= 0x0010,
	LegendItemDeepTiling	= 0x0020,
	LegendItemObjects		= 0x0040,
	LegendItemBrightness	= 0x0080,
	LegendItemDimming		= 0x0100,	//	D_0
	LegendItemRedshift		= 0x0200,	//	z_max
	LegendItemFog			= 0x0400,
	LegendItemWalls			= 0x0800,
	LegendItemVersion		= 0x1000,
	LegendItemDistanceLaw	= 0x2000	//	version 6.1.1:  the distance law's formulas
} LegendItem;
#define NUM_LEGEND_ITEMS		14
#define ALL_LEGEND_ITEMS		0x3FFF
#define DEFAULT_LEGEND_ITEMS	(LegendItemTilesVisible | LegendItemDrawDepth | LegendItemFieldOfView)
#define LEGEND_NAME_SIZE		128		//	bytes of UTF-8, with the terminating zero
#define LEGEND_OBJECTS_SIZE		512
#define LEGEND_TEXT_SIZE		2048	//	for LegendText()'s buffer


//	Added December 2026 (version 6.3.13):  the synthetic deep field, galaxies at measured numbers,
//	sizes and light, made only where the view looks and drawn in place of the tiling
//	(see CurvedSpacesSynthetic.c, whose opening comment says what the model holds).
typedef enum
{
	SyntheticRadiusMatched,		//	R chosen so that the model has as many galaxies as the Hubble Ultra Deep Field's catalog
	SyntheticRadius253,			//	253 megaparsecs
	SyntheticRadius4000,		//	4,000 megaparsecs
	SyntheticRadius1200000,		//	1.2 million megaparsecs
	SyntheticRadiusCustom		//	itsCustomRadius
} SyntheticRadiusChoice;
#define NUM_SYNTHETIC_RADIUS_CHOICES	5

typedef enum
{
	SyntheticThroughSpace,		//	as many galaxies in every cubic megaparsec of de Sitter's space, near or far:
								//		an image at redshift z shows only the share 1/(z + 1)³ of its tile's galaxies
	SyntheticThroughTiles		//	every image of the tile shows all its galaxies
} SyntheticDensityRule;
#define NUM_SYNTHETIC_DENSITY_RULES		2

typedef struct
{
	bool					itsFlag;			//	show the synthetic deep field?
	SyntheticRadiusChoice	itsRadiusChoice;
	double					itsCustomRadius;	//	in megaparsecs
	SyntheticDensityRule	itsDensityRule;
	double					itsMagnitudeLimit,	//	the faintest galaxy drawn, in the near infrared (775 nanometers, AB magnitudes)
							itsRedshiftLimit,	//	the greatest redshift drawn
							itsFaintEnd,		//	the least luminous galaxy, as an absolute magnitude
							itsNumberFactor,	//	1 = the number of galaxies measured nearby
							itsSizeFactor,		//	1 = the sizes measured nearby
							itsYoungShare,		//	0 = the colors measured nearby;  up to 1, the share of the light of spirals and
												//		irregulars that comes from young blue stars instead
							itsExposure,		//	the surface brightness drawn white, in magnitudes per square arcsecond
							itsStretch;			//	0 to 1:  how far the faint parts are raised (see SyntheticTone())
	bool					itsBlurFlag,		//	blur the picture as Hubble's does?
							itsSkyFlag;			//	add the glow and the grain of the sky, as in the Ultra Deep Field's picture?
	unsigned int			itsFieldNumber;		//	another number is another set of galaxies
} SyntheticSettings;

//	Starting values for all the settings but itsFlag and itsFieldNumber.
typedef enum
{
	SyntheticStartClosest,		//	the closest match to the Hubble Ultra Deep Field's published picture:  the galaxies
								//		are larger and bluer than those measured nearby (see SYNTHETIC_CLOSEST_SIZE_FACTOR)
	SyntheticStartMeasured		//	the same, with the sizes and the colors measured nearby
} SyntheticStart;
#define NUM_SYNTHETIC_STARTS			2

//	The settings one by one, for the program's preferences, the files of saved views and the Deep Tiling panel
//	(see SyntheticSettingKey(), GetSyntheticSetting() and PutSyntheticSetting()).
typedef enum
{
	SyntheticSettingOn,
	SyntheticSettingRadius,			//	a SyntheticRadiusChoice
	SyntheticSettingCustomRadius,
	SyntheticSettingDensity,		//	a SyntheticDensityRule
	SyntheticSettingMagnitude,
	SyntheticSettingRedshift,
	SyntheticSettingFaintEnd,
	SyntheticSettingNumbers,
	SyntheticSettingSizes,
	SyntheticSettingYoungStars,
	SyntheticSettingExposure,
	SyntheticSettingStretch,
	SyntheticSettingBlur,
	SyntheticSettingSky,
	SyntheticSettingFieldNumber,
	NUM_SYNTHETIC_SETTINGS
} SyntheticSetting;

typedef enum
{
	SyntheticSettingFlag,			//	0 or 1
	SyntheticSettingWhole,
	SyntheticSettingReal
} SyntheticSettingType;

#define DEFAULT_SYNTHETIC_CUSTOM_RADIUS	4000.0
#define MIN_SYNTHETIC_RADIUS			10.0
#define MAX_SYNTHETIC_RADIUS			2.0e6
#define DEFAULT_SYNTHETIC_MAGNITUDE		29.0	//	the depth of the Hubble Ultra Deep Field
#define MIN_SYNTHETIC_MAGNITUDE			14.0
#define MAX_SYNTHETIC_MAGNITUDE			32.0
#define DEFAULT_SYNTHETIC_REDSHIFT		6.0
#define MIN_SYNTHETIC_REDSHIFT			0.05
#define MAX_SYNTHETIC_REDSHIFT			7.0		//	beyond about 7.4 the 775 nm band is dark (see gSpectrumLogs)
#define DEFAULT_SYNTHETIC_FAINT_END		(-16.0)
#define MIN_SYNTHETIC_FAINT_END			(-20.0)	//	the most luminous
#define MAX_SYNTHETIC_FAINT_END			(-12.0)	//	the least luminous
#define MIN_SYNTHETIC_NUMBER_FACTOR		0.01
#define MAX_SYNTHETIC_NUMBER_FACTOR		100.0
#define MIN_SYNTHETIC_SIZE_FACTOR		0.1
#define MAX_SYNTHETIC_SIZE_FACTOR		10.0
#define SYNTHETIC_CLOSEST_SIZE_FACTOR	2.0		//	fitted to the picture, with R matched to the catalog's count
#define SYNTHETIC_CLOSEST_YOUNG_SHARE	0.05	//		(see "Tests - de Sitter view/support/synthetic/fit-picture.py")
#define DEFAULT_SYNTHETIC_EXPOSURE		22.0	//		the same
#define MIN_SYNTHETIC_EXPOSURE			15.0
#define MAX_SYNTHETIC_EXPOSURE			31.0
#define DEFAULT_SYNTHETIC_STRETCH		0.0
#define DEFAULT_SYNTHETIC_FIELD_NUMBER	1
#define MAX_SYNTHETIC_FIELD_NUMBER		999999
#define ULTRA_DEEP_FIELD_COUNT			10040.0	//	the galaxies in the Hubble Ultra Deep Field's catalog (see CurvedSpacesSynthetic.c)
#define MAX_SYNTHETIC_GALAXIES			3000000	//	in one frame, up to about 400 MB while it's made;  the frame budget (itsDenseBudget) is usually less

//	One galaxy of the synthetic field, as one frame draws it.  Lengths are in pixels.
#define SYNTHETIC_NUM_BANDS				3		//	red, green, blue:  775, 606 and 435 nanometers, the Ultra Deep Field's filters
typedef struct
{
	float		itsX,						//	the center, from the view's top left corner
				itsY,
				itsAxes[3][2],				//	how the galaxy's own three axes show:  its half-light radius along the disk's two
											//		(or the spheroid's two long ones) and along the short one
				itsLight[2][SYNTHETIC_NUM_BANDS],	//	the light of the spheroid (0) and the disk (1), as the sum
											//		over the pixels of the brightness drawn, 1 being white
				itsThickness,				//	of a spheroid that is the whole galaxy
				itsMagnitude,				//	in the 775 nm band
				itsAbsoluteMagnitude,		//	at the reference wavelength (see CurvedSpacesSynthetic.c)
				itsSinhDistance,			//	sinh d, exact enough even near the observer;  z + 1 = cosh d = √(1 + sinh² d)
				itsColorParameter;			//	the redshift colors' (see RedshiftColorParameter())
	uint32_t	itsClass;					//	SyntheticClass
	uint64_t	itsIdentity;				//	the galaxy's own number, the same in every image of it
} SyntheticGalaxy;

typedef enum
{
	SyntheticClassSpheroid,		//	E and S0
	SyntheticClassEarlySpiral,	//	S0/a to Sb
	SyntheticClassLateSpiral,	//	Sbc to Sd
	SyntheticClassIrregular,	//	Im
	NUM_SYNTHETIC_CLASSES
} SyntheticClass;

//	What the latest frame showed, for the legend and the panel.
typedef struct
{
	unsigned int	itsNumGalaxies;		//	whose centers lie in the view
	double			itsMagnitudeCut;	//	the faintest magnitude drawn
	bool			itsBudgetCut;		//	did the frame budget stop short of the magnitude limit?
} SyntheticReport;

typedef struct SyntheticModel	SyntheticModel;	//	private to CurvedSpacesSynthetic.c

//	All that the picture of the field depends on.  While none of it changes, the view needs no new picture.
typedef struct
{
	SyntheticSettings	itsSettings;
	Matrix				itsPlacement;			//	the observer's
	uint64_t			itsTileNumber;			//	made from the tile's faces, so that another tile has another
	double				itsFieldOfView,
						itsBrightness,
						itsRedshiftRange;		//	0 with the redshift colors off, when it changes nothing
	RedshiftColoring	itsRedshiftColoring;
	unsigned int		itsWidth,				//	in pixels
						itsHeight,
						itsBudget;				//	the frame budget
	bool				itsMetricLaw,
						itsBlackBeyondRange,	//	false with the redshift colors off
						itsLightBackground,
						itsDisplayP3;
} SyntheticPictureKey;

//	A whole picture of the field takes a while to make, a tenth of a second or more on some computers.
//	So while the view changes, the program makes smaller ones with fewer galaxies (level 1 and up,
//	see gSyntheticLevels), and once it has been still for a moment, a whole one (level 0).
//	The pacer says when, and learns from the time that each picture took which level keeps up.
#define NUM_SYNTHETIC_LEVELS			6
#define SYNTHETIC_KEEP_PICTURE			NUM_SYNTHETIC_LEVELS	//	from NextSyntheticLevel():  no new picture is needed
#define SYNTHETIC_REST_TIME				0.2		//	seconds without a change, before the whole picture
#define SYNTHETIC_GOAL_TIME				0.030	//	how long a picture may take while the view changes:  as intended,
#define SYNTHETIC_LIMIT_TIME			0.040	//		and at most, before the next ones become smaller
#define SYNTHETIC_QUICK_TIME			0.010	//	Pictures quicker than this may become larger.
typedef struct
{
	SyntheticPictureKey	itsKey;				//	of the picture asked for last
	bool				itsKeyFlag,			//	Has one been asked for?
						itsMotionFlag;		//	Was it asked for while the view changed?
	unsigned int		itsLevel,			//	the level of the picture on display
						itsMotionLevel,		//	the level to use while the view changes
						itsNumQuick,		//	how many pictures in a row were quick,
						itsNumQuickNeeded;	//		and how many of them it takes to try the next larger size
	double				itsTime;			//	when the picture on display was done, in seconds
} SyntheticPacer;


//	All platform-independent data about the space and
//	how it's displayed live in the ModelData structure.
struct ModelData
{	
	//	When the platform-independent code modifies the ModelData
	//	it increments itsChangeCount as a signal to the platform-dependent code
	//	that it should redraw the view at the next opportunity.
	//
	//		Note:  It's OK to have two or more views of the same ModelData.
	//		Each view keeps its own private variable telling the change count
	//		when the view was last redrawn.
	//
	uint64_t		itsChangeCount;		//	wraparound, while unlikely, would be harmless

	//	Most of the code doesn't need to know the curvature
	//	of space.  However, some parts do, for example
	//	the part that draws the back hemisphere of S³.
	SpaceType		itsSpaceType;
	
	//	For flat and hyperbolic spaces, this flag is ignored.
	bool			itsDrawBackHemisphere;
	
	//	An arbitrary finite set of Clifford parallels
	//	lives most naturally in the 3-sphere,
	//	so enable the Clifford Parallels option only there.
	bool			itsThreeSphereFlag;
	
	//	Everything out to itsHorizonRadius should be visible,
	//	with the fogging reaching pure black just as it reaches itsHorizonRadius.
	//	itsHorizonRadius determines how far out we tile.
	//	Set it carefully to get a good balance between image quality and performance.
	double			itsHorizonRadius;
	
	//	Keep track of the user's placement in the world.  itsUserBodyPlacement moves
	//	the user's body from its default position (0,0,0,1) with right vector (1,0,0,0),
	//	up vector (0,1,0,0) and forward vector (0,0,1,0) to the user's current placement.
	//	It's an element of Isom(S³) = O(4), Isom(E³) or Isom(H³) = O(3,1), according
	//	to whether the space is spherical, flat or hyperbolic.
	Matrix			itsUserBodyPlacement;

	//	How fast is the user moving?
	//	The only sustained momentum is straight forward.
	double			itsUserSpeed;
	
	//	When the user pauses the motion, remember the previous speed.
	double			itsPrePauseUserSpeed;

	//	Added January 2027 (version 6.3.17):  while a note is being written the view stands still.
	//	The flight and the centerpiece's turning rest, but keep their speeds, so that they go on
	//	afterwards as before.
	bool			itsMotionHeldFlag;

	//	Added November 2026 (version 6):  the starting view of the Space tab's spaces,
	//	computed by ComputeStartingPlacement() when such a space is loaded
	//	(see SetStartingPlacement()).  Other spaces start where Weeks' program does.
	bool			itsStartingPlacementFlag;
	Matrix			itsStartingPlacement;

#ifdef CENTERPIECE_DISPLACEMENT
	//	Keep track of the centerpiece's placement in the world.  The transformation moves
	//	the centerpiece from its default position (0,0,0,1) with right vector (1,0,0,0),
	//	up vector (0,1,0,0) and forward vector (0,0,1,0) to its current placement.
	Matrix			itsCenterpiecePlacement;
#endif
	
	//	Keep a Dirichlet domain for the discrete group.
	//	Assume no group element fixes the origin.
	DirichletDomain	*itsDirichletDomain;
	
	//	Keep a list of all translates of the Dirichlet domain
	//	that sit sufficiently close to the origin.
	//	For a spherical manifold the list will typically include
	//	the whole finite group.  For all manifolds the list
	//	is sorted near-to-far. 
	Honeycomb		*itsHoneycomb;
	
	//	The aperture in each face of the Dirichlet domain may be
	//	fully closed (0.0), fully open (1.0), or anywhere in between.
	//	On a touch screen device or on a laptop with a trackpad,
	//	a pinch gesture adjusts the aperture.
	//	As a fallback, on a computer with no trackpad
	//	the left and right arrow keys adjust it.
	double			itsAperture;
	
	//	Set a flag to let the platform-dependent code
	//	know when it needs to call MakeDirichletMesh()
	//	to re-create the mesh that it uses to represent
	//	the Dirichlet domain with apertures cut into its faces.
	//	That mesh will need to be re-created whenever
	//	either the aperture or the Dirichlet domain itself changes.
	bool			itsDirichletWallsMeshNeedsRefresh;
	
	//	Set a flag to let the platform-dependent code know
	//	when the mesh used to represent the vertex figures
	//	needs to be replaced.  This happens only when
	//	the Dirichlet domain itself changes.
	bool			itsVertexFigureMeshNeedsReplacement;
	
	//	What centerpiece should we display within each translate
	//	of the fundamental cell?
	CenterpieceType	itsCenterpieceType;
	
	//	Let the centerpiece (Earth, galaxy or gyroscope) rotate.
	double			itsRotationAngle;	//	in radians
	
	//	Draw the observer (as a small colored dart,
	//	representing the user's spaceship) ?
	bool			itsShowObserver;
	
	//	Color code the faces?
	bool			itsShowColorCoding;
	
	//	Draw Clifford parallels in spherical spaces?
	CliffordMode	itsCliffordMode;

#ifdef CLIFFORD_FLOWS_FOR_TALKS
	//	Rotate in XY and/or ZW planes?
	bool			itsCliffordFlowXYEnabled,
					itsCliffordFlowZWEnabled;
#endif
	
	//	Draw vertex figures?
	bool			itsShowVertexFigures;

	//	Added November 2026 (version 6.0.1):  mark the vertex figures' right angles
	//	(see MakeVertexFigureMesh())?
	bool			itsRightAngleMarksFlag;

	//	Added November 2026 (version 6.0.1):  the legend in the view's bottom-left corner
	//	(see LegendText()), with the strings only the window controller knows.
	bool			itsLegendFlag;
	unsigned int	itsLegendItems;								//	LegendItem flags
	char			itsLegendSpaceName[LEGEND_NAME_SIZE],
					itsLegendObjects[LEGEND_OBJECTS_SIZE],
					itsProgramVersion[LEGEND_NAME_SIZE];

	//	Added December 2026 (version 6.3.10):  the partly transparent objects fade as the observer
	//	comes inside them, on by default (see "Objects you are inside" in CurvedSpacesGPUFunctions.metal),
	//	and the objects may be drawn as wireframes, off by default (see "Wireframes" there).
	bool			itsInsideFadeFlag,
					itsWireframeFlag;

	//	Added December 2026 (version 6.3.12):  the frame budget of the dense rows, in objects
	//	(see DEFAULT_DENSE_BUDGET).
	unsigned int	itsDenseBudget;

	//	Added December 2026 (version 6.3.13):  the synthetic deep field's settings, the tables made
	//	from them (see SyntheticModelFor()), and what the latest frame showed, written by the
	//	renderer while it holds the model lock.  The frame budget above applies to it too.
	SyntheticSettings	itsSynthetic;
	SyntheticModel		*itsSyntheticModel;
	SyntheticReport		itsSyntheticReport;
	
	//	Enable fog?
	bool			itsFogFlag;

#ifdef START_OUTSIDE
	//	View the fundamental domain from within, from without,
	//	or somewhere in between?
	Viewpoint		itsViewpoint;

	//	If we’re viewing the fundamental domain from somewhere
	//	in between, how far along are we?
	//		0.0 = ViewpointIntrinsic
	//		1.0 = ViewpointExtrinsic
	double			itsViewpointTransition;
	
	//	Keep the fundamental domain spinning.
	double			itsExtrinsicRotation;
#endif

#ifdef HANTZSCHE_WENDT_AXES
	bool			itsHantzscheWendtSpaceIsLoaded,
					itsShowHantzscheWendtAxes;
#endif

	//	Added November 2026 for deep hyperbolic tiling.
	//
	//	itsHorizonRadius (above) is the depth to which tiles get drawn.
	//	The user may change it at any time, up to itsMaxHorizonRadius,
	//	which is the depth to which LoadGenerators() built the honeycomb.
	double			itsMaxHorizonRadius;
	double			itsRequestedHorizonRadius;	//	0.0 = draw as deep as the honeycomb goes
	double			itsRequestedBuildRadius;		//	0.0 = use the default depth for the space type

	//	Added November 2026 (version 6.0.1):  the "Draw out to" slider in trim mode.
	//	The slider shows the depth drawn now, up to DepthLimit() for the current field of view;
	//	itsDepthTrim > 0 caps the drawn depth there (see EffectiveHorizonRadius()), and 0 follows
	//	the limit.  A double-click trims to itsDefaultHorizonRadius, the 90° depth the space
	//	gets with its default build (6.0 for the Seifert-Weber space, see LoadGenerators()).
	double			itsDepthTrim,
					itsDefaultHorizonRadius;

	//	Size of the centerpiece relative to its normal size.
	double			itsCenterpieceScale;

	//	Modified November 2026 (version 6.0.1):  the point sources are a kind of object
	//	(CenterpiecePointSource), so each placement has its own;  itsPointSourceFlag is gone.

	//	Put the centerpieces at the center of the Dirichlet domain (the default),
	//	at the centers of its faces, or at its vertices?
	ObjectLocation	itsObjectLocation;

	//	Added November 2026 (version 5):  the settings of each kind of object,
	//	and the points of the Dirichlet domain where scattered objects go
	//	(normalized relative to the SpaceType).  itsScatterChangeCount
	//	tells the renderer when the points have changed.
	ObjectSettings	itsObjects[NUM_OBJECT_SLOTS];			//	version 6:  by placement (ObjectSlot)
	unsigned int	itsNumScatterPoints[NUM_OBJECT_SLOTS];
	Vector			itsScatterPoints[NUM_OBJECT_SLOTS][MAX_DENSE_OBJECTS];	//	version 6.3:  was MAX_SCATTERED_OBJECTS
	unsigned int	itsScatterPoolSize[NUM_OBJECT_SLOTS];
	Vector			itsScatterPool[NUM_OBJECT_SLOTS][SCATTER_POOL_SIZE];
	unsigned int	itsScatterChangeCount;

	//	Added December 2026 (version 6.1):  each row's variety, drawn by RefreshVariety();
	//	itsVarietyChangeCount counts the changes.
	ObjectVariety	itsVariety[NUM_OBJECT_SLOTS][VARIETY_POOL_SIZE];
	unsigned int	itsVarietyChangeCount;

	//	Added November 2026 (version 6.0.1):  how many kinds of object several per tile has rows for,
	//	1 to MAX_SEVERAL_KINDS (ObjectSlotSeveral and the next ones).  The rows share one set
	//	of points, held by ObjectSlotSeveral:  as many as all the rows' counts together, at most
	//	MAX_SCATTERED_OBJECTS, and each row takes the next of them (see SeveralFirst()).
	//	(Version 6.3:  at most MAX_DENSE_OBJECTS in the de Sitter view of a hyperbolic space;
	//	see SeveralLimit().)
	//	The rows share the points' settings too (evenly spread, different per tile, seed),
	//	those of ObjectSlotSeveral.  (Version 6.1:  up to 8 rows, and a row after the first
	//	may have points of its own instead, with its own settings;  see PointsSlot().)
	unsigned int	itsNumSeveralKinds;

	//	(Version 6.1's fill settings are each row's:  see ObjectSettings.)

	//	Draw the walls of the Dirichlet domain?
	bool			itsShowWalls;

	//	For a hyperbolic space, the volume estimated from the number of tiles N
	//	within distance r of the basepoint, using N = pi (sinh 2r - 2r) / Vol.
	//	Zero for other geometries.
	double			itsVolumeEstimate;

	//	The face centers of the Dirichlet domain, normalized relative to the SpaceType.
	unsigned int	itsNumFaceCenters;
	Vector			itsFaceCenters[MAX_FACE_CENTERS];
	FaceCenterKind	itsFaceCenterKinds[MAX_FACE_CENTERS];

	//	The vertex classes of the Dirichlet domain (see the comment
	//	accompanying MAX_VERTEX_CLASSES).  For each class:
	//		itsVertexRepresentatives[]	one of its vertices, normalized relative to the SpaceType,
	//		itsVertexClassSizes[]		how many of the Dirichlet domain's vertices it contains,
	//		itsVertexStabilizerOrders[]	how many group elements fix the representative (1 for a manifold).
	//	itsVertexStabilizerCenters lists, class by class, the images of the basepoint
	//	under the non-identity elements of each stabilizer (itsVertexStabilizerOrders[k] - 1 entries).
	unsigned int	itsNumVertexClasses;
	Vector			itsVertexRepresentatives[MAX_VERTEX_CLASSES];
	unsigned int	itsVertexClassSizes[MAX_VERTEX_CLASSES],
					itsVertexStabilizerOrders[MAX_VERTEX_CLASSES];
	Vector			*itsVertexStabilizerCenters;

	//	For each honeycomb cell, bit k is set iff the cell carries the object
	//	for vertex class k.  NULL means every cell carries every class,
	//	which is correct for a manifold.
	uint64_t		*itsVertexOwnership;

	//	Written by the renderer while it holds the model lock, for display only:
	//	how many vertex objects the latest frame drew, and whether
	//	MAX_VERTEX_OBJECTS cut the list short.
	unsigned int	itsNumVertexObjectsDrawn;
	bool			itsVertexObjectsCapped;
	//	Added December 2026 (version 6.3.2), written in the same way:  how many objects the
	//	de Sitter view of a hyperbolic space drew in the latest frame, all its rows together,
	//	and the rows (bit s for ObjectSlot s) whose objects DE_SITTER_MAX_OBJECTS cut short.
	unsigned int	itsNumDeSitterObjectsDrawn;
	uint32_t		itsDeSitterCappedRows;
	//	Added December 2026 (version 6.3.12), written in the same way:  the latest frame's cut of the
	//	dense rows (see CutDenseRows()), for the legend, and the depth's inputs, so that the depth
	//	is worked out again only when they change.
	DenseRowsCut	itsDenseCut;
	DenseDepthMemo	itsDenseDepthMemo;

	//	Added November 2026 (version 3);  modified (version 6).
	//
	//	Brightness, fog and inverse-square dimming, applied on the GPU
	//	(see DepthCueFactor() in CurvedSpacesGPUFunctions.metal).
	//	An image at distance d from the observer has its color multiplied by
	//
	//		itsBrightness  ×  exp(-d/itsFogLength)  ×  min(1, (D₀/D_L)²)
	//
	//	where the exponential factor applies when itsFogFlag is set
	//	and the last factor when itsDimmingFlag is set.  d is measured along
	//	the line of sight in the program's own units, in which spherical and
	//	hyperbolic spaces have curvature radius R = 1, and (version 6) the
	//	light-travel distance h equals d.  The luminosity distance is
	//
	//		flat spaces			Hubble law (q₀ = 1)		D_L = d
	//		hyperbolic spaces	de Sitter, R = 1, h = d	D_L = tanh d
	//		spherical spaces	no inverse-square dimming
	//
	//	and D₀ is itsDimmingReference ("Full brightness to").
	//
	//	itsRedshiftColoring colors each image by its redshift z,
	//
	//		hyperbolic spaces	de Sitter		z + 1 = cosh d
	//		flat spaces			Hubble law		z = d
	//		spherical spaces	none
	//
	//	through the parameter t = ln(1+z) / ln(1+z_max), clamped to [0,1], with
	//	z_max = itsRedshiftRange (version 6:  colors evenly spread in ln(1+z);
	//	see RedshiftColorParameter() and RedshiftColorRGB()).
	double			itsFogLength;			//	λ
	bool			itsDimmingFlag;
	double			itsDimmingReference,	//	version 6:  D₀
					itsRedshiftRange;		//	version 6:  z_max
	RedshiftColoring	itsRedshiftColoring;
	DistanceLaw		itsDistanceLaw;			//	version 6.1.1:  replaces the choice by geometry above
	double			itsBrightness;			//	1.0 = the images' own colors

	//	Added December 2026 (version 6.2):  "Black beyond the range (Olbers)", off by default.
	//	With the redshift colors on, the color ramp ends at t = REDSHIFT_BLACK_START instead of
	//	t = 1, and from there the image's light fades away, to nothing at t = 1, that is at
	//	z = z_max (see RedshiftColorRamp() and RedshiftLightFactor()).  So an image whose light
	//	has shifted beyond the range is not seen, as light that has shifted from the visible
	//	into the infrared is not seen by eye.  The image fades towards the background:
	//	towards black, or towards white on the light background.
	bool			itsBlackBeyondRange;

	//	Added December 2026 (version 6.2):  the de Sitter view, off by default.
	//
	//	With h = d and R = 1, the program's hyperbolic space is the optical geometry of
	//	de Sitter's static universe:  light follows its geodesics, so every image appears
	//	in the right direction.  The universe's own (proper) geometry is a hemisphere of
	//	a 3-sphere, in which the point at hyperbolic distance h sits at the angle χ from
	//	the observer with sin χ = tanh h, the horizon (h = ∞) at χ = π/2.  Lengths at h are
	//	cosh h times shorter in the proper geometry than in the optical one.  So an object
	//	of proper size ℓ subtends ℓ / tanh h, not ℓ / sinh h, and objects spread evenly
	//	through the optical geometry are (z + 1)³ = cosh³ h times as many per proper volume
	//	at h as near the observer.  While the view is on, in a hyperbolic space each object is
	//	drawn at its proper size and shape, cut off at the horizon (the GPU functions find
	//	each of its vertices in the proper geometry;  see "The de Sitter view" in
	//	CurvedSpacesGPUFunctions.metal), every object of the tiles drawn (see
	//	CollectDeSitterObjects();  versions 6.2 to 6.3.1 kept each with probability
	//	1/cosh³ h, h being its distance from the observer now),
	//	while the walls, the vertex figures and the observer's own images stay where the
	//	optical geometry puts them.  A spherical space is taken as de Sitter's elliptical
	//	space, whose geometry is already the proper one, so there the view changes only
	//	the light:  the distance law by geometry becomes DistanceLawElliptical, and nothing
	//	shows beyond the horizon at d = π/2.  Flat spaces stay as they are.
	//	See DeSitterViewActive().
	bool			itsDeSitterView;

	//	Added December 2026 (version 6.3.2):  "Limit at z = 255", off by default.  In the de Sitter
	//	view of a hyperbolic space, leaves out every object whose center lies at z + 1 = cosh h
	//	≥ DE_SITTER_LIMIT_COSH = 256 (h ≥ 6.24), as versions 6.2 and 6.3 always did.
	bool			itsDeSitterRedshiftLimit;

	//	Draw on a white background instead of a black one?  The depth cues
	//	then fade each image towards white instead of towards black,
	//	and point sources are drawn dark.
	bool			itsLightBackgroundFlag;

	//	Set by the renderer.  False if the version 3 GPU functions
	//	failed to compile and the version 2.1 ones are in use instead,
	//	in which case only Weeks's fog is available.
	bool			itsDepthCuesAvailable;

	//	The size of the vertex figures relative to Weeks's size,
	//	as requested by the user.  itsVertexFigureScaleLimit is the largest
	//	scale at which the vertex figures at the two ends of an edge stay apart.
	double			itsVertexFigureScale,
					itsVertexFigureScaleLimit;

	//	Field of view, in degrees, across the larger of the view's
	//	width and height.  Weeks's program always uses 90°.
	double			itsFieldOfView;

	//	When the field of view is narrower than 90°, draw deeper,
	//	so that about the same number of tiles stays in view?
	//	(See EffectiveHorizonRadius().)
	bool			itsAutoDepthFlag;

	//	The telescope build (see BuildTelescopeTiling()):  a tiling that reaches
	//	much deeper, but only within a cone around the direction of view.
	//	While itsTelescopeFlag is set the observer may turn but not move,
	//	because crossing a wall would carry the observer into another copy
	//	of the fundamental domain, where the cone would point elsewhere.
	bool			itsTelescopeFlag;
	double			itsTelescopeDepth,		//	how far out the cone was built
					itsTelescopeHalfAngle;	//	half-angle of the cone, in radians
	Vector			itsTelescopeAxis;		//	the cone's axis, a unit tangent vector at the observer (world coordinates)
	unsigned int	itsTelescopeNumTiles;	//	tiles in the telescope build

	//	Added November 2026 (version 5):  the automatic deep build (see HornShape).
	//	While itsHornInstalled is set, itsHoneycomb holds the full tiling's tiles followed
	//	by the horn's (version 6), and itsFullHoneycomb the full tiling alone, which comes back
	//	as soon as the observer moves, or when the view no longer needs the horn
	//	(see RestoreFullTiling() and HornShouldGiveWay()).
	bool			itsAutoDeepenFlag,		//	"Deepen automatically when the view is still"
					itsHornInstalled;
	Honeycomb		*itsFullHoneycomb;
	uint64_t		*itsFullVertexOwnership;
	HornShape		itsHorn;				//	the installed horn, with its depth in itsMaxDepth
	Matrix			itsHornPlacement;		//	the observer's placement it was built for
	unsigned int	itsSpaceGeneration;		//	changes whenever the space or its full tiling is replaced
	double			itsViewWidthPx,			//	the size of the last frame drawn
					itsViewHeightPx;

	//	For the telescope's estimates:  the radius of the last full build,
	//	and the number of tiles per unit volume (flat and hyperbolic spaces).
	double			itsFullBuildRadius,
					itsTilesPerUnitVolume;

};


//	Color definitions

typedef struct
{
	double	h,
			s,
			l,
			a;
} HSLAColor;

typedef struct
{
	double	r,	//	red,   premultiplied by alpha
			g,	//	green, premultiplied by alpha
			b,	//	blue,  premultiplied by alpha
			a;	//	alpha = opacity
} RGBAColor;


//	Platform-independent global functions

//	in CurvedSpacesProjection.c
extern double		CharacteristicViewSize(double aFrameWidth, double aFrameHeight);
extern void			MakeProjectionMatrix(double aFrameWidth, double aFrameHeight, double aZoomFactor, SpaceType aSpaceType, ClippingBoxPortion aClippingBoxPortion, double aProjectionMatrix[4][4]);
extern double		FieldOfViewZoomFactor(double aFieldOfView);	//	added November 2026 (version 3)
extern double		ReversedDepthFactor(void);					//	added December 2026 (version 6.3.1)
extern simd_float4x4	ConvertTileViewMatrixToSIMD(const double aMatrix[4][4], bool aReversedDepthFlag);	//	version 6.3.1
extern double		AutomaticDepth(SpaceType aSpaceType, double aDepth, double aFieldOfView);	//	added November 2026 (version 5)
extern double		ViewSolidAngle(double aZoomFactor);			//	added November 2026 (version 3)

//	in CurvedSpacesOptions.c
extern void			SetCenterpiece(ModelData *md, CenterpieceType aCenterpieceChoice);
//	Added November 2026 (version 5):  several kinds of objects
extern void			SetUpObjectSettings(ModelData *md);
extern bool			IsObjectType(CenterpieceType aType);
extern ObjectLocation	SlotLocation(ObjectSlot aSlot);	//	version 6:  the slots replace the kinds below
extern void			SetObjectShown(ModelData *md, ObjectSlot aSlot, bool aShownFlag);
extern void			SetObjectKind(ModelData *md, ObjectSlot aSlot, CenterpieceType aKind);
extern void			SetObjectCount(ModelData *md, ObjectSlot aSlot, unsigned int aCount);
extern void			SetObjectEvenlySpread(ModelData *md, ObjectSlot aSlot, bool anEvenlySpreadFlag);
extern void			SetObjectDifferentPerTile(ModelData *md, ObjectSlot aSlot, bool aDifferentFlag);
extern void			SetObjectScale(ModelData *md, ObjectSlot aSlot, double aScale);
extern void			SetObjectSeed(ModelData *md, ObjectSlot aSlot, unsigned int aSeed);
extern bool			ObjectIsShown(ModelData *md, ObjectSlot aSlot);
extern bool			KindIsShown(ModelData *md, CenterpieceType aKind);
extern bool			ObjectSlotIsOriented(ObjectSlot aSlot);
extern void			ObjectAnchorPlacement(SpaceType aSpaceType, const Vector *aPoint, Matrix *aPlacement);
extern void			DotFrameAndRadius(CenterpieceType aKind, double aScale, SpaceType aSpaceType, const double anOrientation[4][4],
						float aDotFrame[9], float *aDotRadius);	//	version 6.3.9
extern bool			AnyObjectShown(ModelData *md);
extern bool			AnyObjectsAtVertices(ModelData *md);
extern void			SyncLegacyCenterpiece(ModelData *md);
extern ErrorText	RefreshScatterPoints(ModelData *md, ObjectSlot aSlot);
extern ErrorText	RefreshAllScatterPoints(ModelData *md);
extern void			MakeGalaxyCluster(GalaxyCluster *aCluster, uint64_t aSeed);	//	added November 2026 (version 5)
extern bool			ClusterMemberIsNear(unsigned int anIndex);
extern void			SetShowObserver(ModelData *md, bool aShowObserverChoice);
extern void			SetShowColorCoding(ModelData *md, bool aShowColorCodingChoice);
extern void			SetShowCliffordParallels(ModelData *md, CliffordMode aCliffordMode);
extern void			SetShowVertexFigures(ModelData *md, bool aShowVertexFiguresChoice);
extern void			SetRightAngleMarks(ModelData *md, bool aRightAngleMarksFlag);	//	version 6.0.1
extern void			SetLegendFlag(ModelData *md, bool aLegendFlag);					//	version 6.0.1
extern void			SetLegendItems(ModelData *md, unsigned int someLegendItems);
extern void			SetLegendStrings(ModelData *md, const char *aSpaceName, const char *anObjectsText, const char *aProgramVersion);
extern void			LegendText(ModelData *md, unsigned int aNumTilesVisible, char *aBuffer, size_t aBufferSize);
extern void			SyntheticRadiusText(double aRadius, char *aBuffer, size_t aBufferSize);	//	version 6.3.13 from here on
extern void			LargeNumberText(double aNumber, char *aBuffer, size_t aBufferSize);
extern void			SyntheticCountText(const SyntheticReport *aReport, char *aBuffer, size_t aBufferSize);
extern void			SyntheticModelText(ModelData *md, char *aBuffer, size_t aBufferSize);
extern void			SetInsideFadeFlag(ModelData *md, bool anInsideFadeFlag);		//	version 6.3.10
extern void			SetWireframeFlag(ModelData *md, bool aWireframeFlag);			//	version 6.3.10
extern void			SetFogFlag(ModelData *md, bool aFogFlag);
extern void			SetHorizonRadius(ModelData *md, double aRadius);
extern void			SetCenterpieceScale(ModelData *md, double aScale);
extern bool			IsSeveralSlot(ObjectSlot aSlot);								//	version 6.0.1 from here on
extern unsigned int	SeveralKindsPresent(ModelData *md);
extern unsigned int	SeveralTotal(ModelData *md);
extern unsigned int	SeveralFirst(ModelData *md, ObjectSlot aSlot);
extern unsigned int	SeveralRoom(ModelData *md, ObjectSlot aSlot);
extern bool			AddSeveralKind(ModelData *md);
extern bool			RemoveSeveralKind(ModelData *md, ObjectSlot aSlot);
extern void			SetNumSeveralKinds(ModelData *md, unsigned int aNumKinds);
extern void			FitSeveralKinds(ModelData *md);
extern void			SetFillPercent(ModelData *md, ObjectSlot aSlot, double aPercent);	//	version 6.1 from here on
extern void			SetFillEvenly(ModelData *md, ObjectSlot aSlot, bool anEvenlyFlag);
extern void			SetFillTrend(ModelData *md, ObjectSlot aSlot, DistanceTrend aTrend);
extern void			SetFillFarPercent(ModelData *md, ObjectSlot aSlot, double aPercent);
extern void			SetFillDistance(ModelData *md, ObjectSlot aSlot, double aDistance);
extern void			SetFillTiles(ModelData *md, ObjectSlot aSlot, int aTiles);
extern void			SetCountTrend(ModelData *md, ObjectSlot aSlot, DistanceTrend aTrend);
extern void			SetCountFarFactor(ModelData *md, ObjectSlot aSlot, double aFactor);
extern void			SetCountDistance(ModelData *md, ObjectSlot aSlot, double aDistance);
extern void			SetCountScatter(ModelData *md, ObjectSlot aSlot, CountScatter aScatter);
extern void			SetOwnPoints(ModelData *md, ObjectSlot aSlot, bool anOwnFlag);
extern void			FitTileFillSettings(ModelData *md);
extern void			SetUpRowVarietySettings(ObjectSettings *aRow, ObjectSlot aSlot);	//	version 6.1 from here on:  the variety
extern bool			RowVarietyActive(const ObjectSettings *aRow);
extern bool			RowVarietyDiffersFromDefault(const ObjectSettings *aRow, ObjectSlot aSlot);
extern bool			VarietyActive(ModelData *md, ObjectSlot aSlot);
extern bool			OwnObjectsPerTile(ModelData *md, ObjectSlot aSlot);
extern void			RefreshVariety(ModelData *md, ObjectSlot aSlot);
extern void			RefreshAllVariety(ModelData *md);
extern void			SetRowOrientation(ModelData *md, ObjectSlot aSlot, ObjectOrientation anOrientation);
extern void			SetRowBrightness(ModelData *md, ObjectSlot aSlot, BrightnessLaw aLaw, double aSpread, double anAlpha, double aFaintLimit);
extern void			SetRowSize(ModelData *md, ObjectSlot aSlot, SizeLaw aLaw, double aSpread, double anExponent);
extern void			SetRowColor(ModelData *md, ObjectSlot aSlot, ColorLaw aLaw, double aSpread, double aRedFraction);
extern void			SetRowOwnObjects(ModelData *md, ObjectSlot aSlot, bool anOwnFlag);
extern void			SetRowVarietySeed(ModelData *md, ObjectSlot aSlot, unsigned int aSeed);
extern unsigned int	VarietyEntryIndex(ModelData *md, ObjectSlot aSlot, uint32_t aTileSeed, unsigned int anIndex);
extern double		SchechterFraction(double anAlpha, double aFaintLimit, double aLuminosity);
extern void			VarietyTint(double aParameter, float aTint[3]);
extern void			SetUpTileFillSettings(ModelData *md);
extern void			SetUpRowFillSettings(ObjectSettings *aRow);
extern bool			RowFillDiffersFromDefault(const ObjectSettings *aRow);
extern bool			FillVaries(ModelData *md, ObjectSlot aSlot);
extern bool			CountsVary(ModelData *md, ObjectSlot aSlot);
extern bool			RowFillActive(ModelData *md, ObjectSlot aSlot);
extern bool			TileFillActive(ModelData *md);
extern unsigned int	FillGroup(ModelData *md, ObjectSlot aSlot, bool *anEvenlyFlag);
extern double		FillFraction(ModelData *md, ObjectSlot aSlot, double aDistance);
extern double		CountTrendFactor(ModelData *md, ObjectSlot aSlot, double aDistance);
extern double		CountScatterFactor(CountScatter aScatter, double aUniform);
extern double		CountScatterMax(CountScatter aScatter);
extern bool			SharesPoints(ModelData *md, ObjectSlot aSlot);
extern ObjectSlot	PointsSlot(ModelData *md, ObjectSlot aSlot);
extern unsigned int	SeveralCap(ModelData *md, ObjectSlot aSlot);
extern unsigned int	SeveralCapFirst(ModelData *md, ObjectSlot aSlot);
extern unsigned int	SeveralCapTotal(ModelData *md);
extern bool			DenseRowsAllowed(ModelData *md);	//	version 6.3 from here on
extern unsigned int	SeveralLimit(ModelData *md);
extern unsigned int	SeveralCount(ModelData *md, ObjectSlot aSlot);
extern bool			DenseRowsDrawn(ModelData *md);		//	version 6.3.12 from here on
extern bool			DenseRowsBudgeted(ModelData *md);
extern void			SetDenseBudget(ModelData *md, unsigned int aBudget);
extern unsigned int	DenseObjectsPerTile(ModelData *md);
extern double		KeptSolidAngle(double aSlopeX, double aSlopeY, double aSine);
extern double		ExpectedTilesWithin(SpaceType aSpaceType, double aTilesPerUnitVolume, double aSlopeX, double aSlopeY,
						double aTileRadius, double aTilingRadius, double aDistance);
extern double		DenseRowsDepth(SpaceType aSpaceType, double aTilesPerUnitVolume, double aSlopeX, double aSlopeY,
						double aTileRadius, double aTilingRadius, double aNumTiles);
extern void			CutDenseRows(ModelData *md, unsigned int anObjectsPerTile, double anImageWidth, double anImageHeight,
						double aZoomFactor, double anObjectReach, ImageParity aViewParity, DenseRowsCut *aCut);
extern void			SetObjectLuminosity(ModelData *md, ObjectSlot aSlot, double aLuminosity);
extern bool			KindDrawsPoints(CenterpieceType aKind);
extern bool			KindIsStar(CenterpieceType aKind);					//	version 6.1
extern const IrregularGalaxyInfo	gIrregularGalaxies[NUM_IRREGULAR_VARIANTS];	//	version 6.1
extern const IrregularTypeInfo		gIrregularTypes[NUM_IRREGULAR_TYPES];
extern bool			IrregularImagesValid(int aChoice);
extern unsigned int	IrregularImageCount(int aChoice);
extern unsigned int	IrregularImage(int aChoice, double aUniform);
extern const char	*IrregularImagesKey(int aChoice);
extern int			IrregularImagesFromKey(const char *aKey);			//	-2 for an unknown key
extern void			SetRowIrregularImages(ModelData *md, ObjectSlot aSlot, int aChoice);
extern ObjectLocation	SlotDrawLocation(ModelData *md, ObjectSlot aSlot, bool aPlacementsAvailable);
extern bool			AnyLuminosityChanged(ModelData *md);
extern void			SetObjectLocation(ModelData *md, ObjectLocation anObjectLocation);
extern void			SetShowWalls(ModelData *md, bool aShowWallsFlag);
//	Added November 2026 (version 3)
extern void			SetFogLength(ModelData *md, double aFogLength);
extern void			SetDimmingFlag(ModelData *md, bool aDimmingFlag);
extern void			SetDimmingReference(ModelData *md, double aDimmingReference);	//	version 6
extern void			SetRedshiftRange(ModelData *md, double aRedshiftRange);			//	version 6
extern void			SetBrightness(ModelData *md, double aBrightness);
extern void			SetLightBackgroundFlag(ModelData *md, bool aLightBackgroundFlag);
extern void			SetRedshiftColoring(ModelData *md, RedshiftColoring aRedshiftColoring);
extern void			SetDistanceLaw(ModelData *md, DistanceLaw aDistanceLaw);	//	version 6.1.1
extern DistanceLaw	EffectiveDistanceLaw(ModelData *md);						//	version 6.1.1:  never DistanceLawByGeometry
extern void			SetDeSitterView(ModelData *md, bool aDeSitterView);			//	version 6.2
extern bool			DeSitterViewActive(ModelData *md);							//	version 6.2
extern bool			DrawsBackHemisphere(ModelData *md);							//	version 6.2
extern double		RedshiftOfDistance(DistanceLaw aDistanceLaw, double aDistance);	//	version 6:  h = d, R = 1
extern double		LuminosityDistance(DistanceLaw aDistanceLaw, double aDistance);	//	version 6
extern double		RedshiftColorParameter(double aRedshift, double aRedshiftRange);	//	version 6
extern void			RedshiftColorRGB(RedshiftColoring aRedshiftColoring, double t, double anRGB[3]);
extern bool			DistanceLawUsesMetricBrightness(DistanceLaw aDistanceLaw);			//	version 6.2
extern void			SetBlackBeyondRange(ModelData *md, bool aBlackBeyondRange);			//	version 6.2
extern void			SetDeSitterRedshiftLimit(ModelData *md, bool aLimitFlag);			//	version 6.3.2
extern double		DeSitterBlackCosh(ModelData *md);									//	version 6.3.2
extern double		LargestVarietySize(ModelData *md, ObjectSlot aSlot);				//	version 6.3.2
extern double		RedshiftColorRamp(double t, bool aBlackBeyondRange);				//	version 6.2
extern double		RedshiftLightFactor(double t, bool aBlackBeyondRange);				//	version 6.2
extern void			SetVertexFigureScale(ModelData *md, double aScale);
extern double		EffectiveVertexFigureScale(ModelData *md);
extern void			SetFieldOfView(ModelData *md, double aFieldOfView);
extern void			SetAutoDepthFlag(ModelData *md, bool anAutoDepthFlag);
extern double		EffectiveHorizonRadius(ModelData *md);
extern double		DepthLimit(ModelData *md, double aViewWidth, double aViewHeight, bool aDeepTilingPossible);	//	version 6.0.1
extern void			SetDepthTrim(ModelData *md, double aTrim);													//	version 6.0.1
#ifdef HANTZSCHE_WENDT_AXES
extern void			SetShowHantzscheWendtAxes(ModelData *md, bool aShowHantzscheWendtAxesChoice);
#endif

//	in CurvedSpacesSimulation.c
extern void			FastGramSchmidt(Matrix *aMatrix, SpaceType aSpaceType);

//	in CurvedSpacesMouse.c
extern void			MouseMoved(ModelData *md, DisplayPointInC aMouseLocation, DisplayPointMotionInC aMouseMotion, bool aTranslationFlag, bool aZAxisFlag, bool aCenterpieceFlag);

//	in CurvedSpacesGestures.c
extern void			GestureRotate(ModelData *md, double anAngle);
extern void			GesturePinch(ModelData *md, double anExpansionFactor);
extern void			GestureTap(ModelData *md);

//	in CurvedSpacesFileIO.c
extern ErrorText	LoadGeneratorFile(ModelData *md, Byte *anInputText);
extern ErrorText	LoadFlatComparisonSpace(ModelData *md, double aVolume, double aBuildRadius);
extern ErrorText	BuildTelescopeTiling(ModelData *md, double aConeDepth, double aConeHalfAngle);	//	added November 2026 (version 3)
extern double		EstimateTelescopeTileCount(ModelData *md, double aConeDepth, double aConeHalfAngle);
extern void			MakeHornShape(ModelData *md, double aViewWidth, double aViewHeight, HornShape *aHorn);	//	added November 2026 (version 5)
extern double		HornHalfAngle(const HornShape *aHorn, double aDistance);
extern double		HornCoverageDepth(const HornShape *aHorn, double anAngle);
extern double		EstimateHornTileCount(ModelData *md, const HornShape *aHorn, double aMaxDepth);
extern double		HornDepthForBudget(ModelData *md, const HornShape *aHorn, double aBudget);
extern ErrorText	ComputeHornTiling(ModelData *md, Matrix *aUserBodyPlacement, const HornShape *aHorn,
						Honeycomb **aHoneycomb, uint64_t **aVertexOwnership);
extern ErrorText	PrepareHornBuild(ModelData *md, const HornShape *aHorn, HornBuildInputs **anInputs);
extern ErrorText	RunHornBuild(HornBuildInputs *anInputs, Honeycomb **aHoneycomb);
extern void			FreeHornBuild(HornBuildInputs **anInputs);
extern double		EstimateHornTiles(SpaceType aSpaceType, double aTilesPerUnitVolume, const HornShape *aHorn, double aMaxDepth);
extern double		EstimateHornNewTiles(SpaceType aSpaceType, double aTilesPerUnitVolume, const HornShape *aHorn, double aMaxDepth);	//	added November 2026 (version 6)
extern void			InstallHornTiling(ModelData *md, Honeycomb **aHoneycomb, const HornShape *aHorn, const Matrix *aPlacement);
extern void			RestoreFullTiling(ModelData *md);
extern double		HornCoverage(ModelData *md);
extern bool			HornShouldGiveWay(ModelData *md);
//	Added November 2026 (version 6)
extern double		FullTilingRadius(ModelData *md);
extern bool			HornNeeded(ModelData *md);
extern double		HornViewAngle(ModelData *md, const Matrix *aHornPlacement, double aViewWidth, double aViewHeight);
extern bool			HornPositionMatches(ModelData *md, const Matrix *aHornPlacement);
extern bool			PlacementsMatch(const Matrix *aPlacementA, const Matrix *aPlacementB, unsigned int aFirstRow, unsigned int aLastRow);
extern void			PlanHornBuild(ModelData *md, double aViewWidth, double aViewHeight, double aBudget,
						HornShape *aHorn, unsigned int *aStage, unsigned int *aNumStages);
extern bool			HornBuildServesView(ModelData *md, const HornShape *aHorn, const Matrix *aPlacement,
						double aViewWidth, double aViewHeight);
extern double		HornBudget(ModelData *md);
extern double		TelescopeAimAngle(ModelData *md);
extern double		ViewHalfDiagonalAngle(double aViewWidth, double aViewHeight, double aFieldOfView);
extern void			ClearVertexClasses(ModelData *md);
extern void			RefreshVertexOwnership(ModelData *md);
//	Added November 2026 (version 4):  building a space or a tiling without touching
//	the ModelData that is on display, so that the old space stays in place
//	(and in view) until the new one is complete, and stays if the user stops the build.
extern ErrorText	ComputeVertexOwnership(ModelData *md, Honeycomb *aHoneycomb, uint64_t **aVertexOwnership);
extern ModelData	*CopyModelDataSettings(ModelData *md);
extern void			FreeModelDataCopy(ModelData **aModelDataCopy);
extern void			InstallLoadedSpace(ModelData *md, ModelData *aLoadedSpace);
extern ErrorText	ComputeTelescopeTiling(ModelData *md, Matrix *aUserBodyPlacement, double aConeDepth, double aConeHalfAngle,
						Honeycomb **aHoneycomb, uint64_t **aVertexOwnership);
extern void			InstallTelescopeTiling(ModelData *md, Honeycomb **aHoneycomb, uint64_t **aVertexOwnership,
						Matrix *aUserBodyPlacement, double aConeDepth, double aConeHalfAngle);
extern double		EstimateFullBuildTileCount(ModelData *md, double aBuildRadius);
extern double		EstimateBuildSeconds(ModelData *md, double aNumTiles, bool aTelescopeFlag);
extern double		InitialUserSpeed(void);
extern void			SetStartingPlacement(ModelData *md);	//	version 6
extern void			GoToStartingPlacement(ModelData *md);	//	version 6

//	in CurvedSpacesTiling.c
//	Added November 2026 (version 4):  progress reports and cancellation (see ProgressPhase above).
extern void			StartProgress(ProgressCallback aCallback, void *aContext);
extern void			StopProgress(void);
extern bool			ProgressCancelled(void);
extern bool			ProgressIsActive(void);
extern void			PlanProgress(unsigned int aNumStages, const ProgressStage someStages[]);
extern void			SetProgressStageSteps(unsigned int aStage, double aNumSteps);
extern void			SuppressProgress(bool aSuppressFlag);
extern bool			ReportProgress(ProgressPhase aPhase, double aDone, double aTotal);
extern ErrorText	ConstructHolonomyGroup(MatrixList *aGeneratorList, double aTilingRadius, MatrixList **aHolonomyGroup);
extern void			SetTilingThreadCount(unsigned int aNumThreads);	//	version 6.1:  for the tests (0 means all the cores)
extern unsigned int	TilingThreadCount(void);						//	version 6.1
extern bool			ParallelForReportingProgress(void *aContext, void (*aTask)(void *aContext, unsigned int aTask),
						unsigned int aNumTasks, ProgressPhase aPhase, double aTotal);	//	version 6.1
extern void			ParallelFor(void *aContext, void (*aTask)(void *aContext, unsigned int aTask), unsigned int aNumTasks);	//	version 6.1
extern ErrorText	NeedsBackHemisphere(MatrixList *aHolonomyGroup, SpaceType aSpaceType, bool *aDrawBackHemisphereFlag);
extern ErrorText	ConstructHornHolonomyGroup(MatrixList *aFacePairings, Matrix *aViewMatrix, const HornShape *aHorn,
						unsigned int aMaxNumTiles, MatrixList **aHolonomyGroup);	//	added November 2026 (version 5)
extern ErrorText	ConstructTelescopeHolonomyGroup(MatrixList *aFacePairings, Matrix *aViewMatrix, SpaceType aSpaceType,
						double aBallRadius, double aConeDepth, double aConeHalfAngle, double aMargin,
						unsigned int aMaxNumTiles, MatrixList **aHolonomyGroup);	//	added November 2026 (version 3)

//	in CurvedSpacesDirichlet.c
extern ErrorText	ConstructDirichletDomain(MatrixList *aHolonomyGroup, DirichletDomain **aDirichletDomain);
//	Added November 2026 (version 5):  points for scattered objects
extern bool			DirichletDomainContainsPoint(DirichletDomain *aDirichletDomain, Vector *aPoint);
extern ErrorText	MakeScatterPoints(DirichletDomain *aDirichletDomain, SpaceType aSpaceType, unsigned int aNumPoints,
						bool anEvenlySpreadFlag, unsigned int aSeed, Vector *somePoints);
extern uint64_t		TileHash(Matrix *aTileMatrix);
extern uint64_t		SplitMix64(uint64_t *aState);		//	added November 2026 (version 5)
extern double		RandomFraction(uint64_t *aState);	//	uniform in [0, 1)
extern unsigned int	ScatterPoolIndex(uint64_t aTileHash, unsigned int anObjectIndex);
extern uint32_t		TileScatterSeed(Matrix *aTileMatrix);	//	added November 2026 (version 5)
extern uint64_t		TileFillSignature(ModelData *md);		//	added December 2026 (version 6.1)
extern void			RefreshTileFill(ModelData *md);
extern double		TileFillResolution(MatrixList *aFacePairings);
extern void			TileFillNumbers(const Vector *aCellCenter, const Matrix *aCellMatrix, MatrixList *aFacePairings,
						double aResolution, bool anEvenFlag, uint32_t *someNumbers);
extern unsigned int	TileFillCount(uint64_t aFillWord, unsigned int aRow);
extern bool			TileFillRowEmpty(uint64_t aFillWord, ObjectSlot aSlot);
extern unsigned int	CellSeveralCount(Honeycomb *aHoneycomb, unsigned int aCell, unsigned int aRow);	//	version 6.3
extern void			WriteWideFills(Honeycomb *aHoneycomb, unsigned int aRow, unsigned int aNumTiles, ImageParity aViewParity,
						uint32_t (*somePlainFills)[2], uint32_t (*someReflectedFills)[2], uint32_t (*someFullFills)[2]);	//	version 6.3.12
//	Added December 2026 (version 6.2):  the de Sitter view's objects (see CollectDeSitterObjects()).
//	(Version 6.3.1:  DE_SITTER_MAX_COSH, the cosh d = z + 1 = 256 from which versions 6.2 and 6.3 kept
//	no object, is gone.  Version 6.3.2:  it comes back as the setting "Limit at z = 255";  see
//	itsDeSitterRedshiftLimit.)
#define DE_SITTER_LIMIT_COSH	256.0	//	version 6.3.2:  with itsDeSitterRedshiftLimit, no object from z + 1 = cosh d = 256 on
//	The most objects of one row that the de Sitter view draws in a hyperbolic space;  beyond it the
//	objects of the tiles farthest from the central tile are the ones left out, and the Deep Tiling
//	panel says so (see itsDeSitterCappedRows).  (Version 6.2:  16384, in the renderer.  Version 6.3:
//	32768, as a row may have 1,024 objects in a tile.  Version 6.3.2:  here, for the panel too.  The
//	view now keeps every object of the tiles that it draws, so a row of many objects in each tile
//	reaches the limit in a deep view;  a Mac draws 32,768 Earths, each with all its triangles,
//	slowly enough already.)
#define DE_SITTER_MAX_OBJECTS	32768
//	Added December 2026 (version 6.3.5):  a row's objects come near to far by cosh d rounded to 20 of its
//	52 bits of fraction, a step of 2^-20 or about 10^-6 of cosh d, and objects at the same rounded cosh d in
//	the order of the last pass when CollectDeSitterRows() is asked to keep it, the others in the order met,
//	for the reason given at CELL_DISTANCE_STEP (see SortDeSitterRecords()).  The bits of cosh d (a double
//	≥ 1, or a hair less) as an unsigned integer, plus DE_SITTER_SORT_HALF, with DE_SITTER_SORT_MASK, give
//	the rounded value's bits, which come in the same order as the numbers:  cosh d rounded to the nearest
//	step, so that a whole number, or any number with few bits, lies in the middle of its step and not
//	at its edge, where the rounding of the moment would put it in one step and the next by turns.
#define DE_SITTER_SORT_MASK		(~(uint64_t) 0xFFFFFFFF)
#define DE_SITTER_SORT_HALF		((uint64_t) 0x80000000)
typedef struct
{
	Matrix		itsMatrix;			//	the object's placement in its tile, then the tile's matrix, then the view matrix
	double		itsCoshDistance;	//	cosh d, d being the distance from the observer to the object's center
	uint32_t	itsEntry;			//	the object's entry in its row's variety (see VarietyEntryIndex())
} DeSitterObject;
extern unsigned int	CollectDeSitterObjects(ModelData *md, ObjectSlot aSlot, ObjectLocation aLocation, Matrix *aViewMatrix,
						double anImageWidth, double anImageHeight, double aZoomFactor, double aKleinRadius,
						DeSitterObject *someObjects, unsigned int aMaxNumObjects, bool *aCappedFlag);
//	Added December 2026 (version 6.3.4):  the objects of all the rows in one pass over the tiles
//	(see CollectDeSitterRows()).  CollectDeSitterObjects() takes one row that way.
typedef struct
{
	bool			itsWanted;		//	collect this row's objects?
	ObjectLocation	itsLocation;	//	where the frame draws the row (see SlotDrawLocation())
	double			itsKleinRadius;	//	as CollectDeSitterObjects()'s aKleinRadius
	bool			itsInViewOnly;	//	only the objects that may show in the view (when it has a size)?
} DeSitterRowRequest;
typedef struct DeSitterCollection	DeSitterCollection;
extern DeSitterCollection	*CollectDeSitterRows(ModelData *md, Matrix *aViewMatrix, double anImageWidth, double anImageHeight,
								double aZoomFactor, const DeSitterRowRequest someRequests[NUM_OBJECT_SLOTS], unsigned int aMaxNumObjects,
								bool aKeepOrderFlag);	//	version 6.3.5:  aKeepOrderFlag (see SortDeSitterRow())
extern unsigned int			DeSitterRowObjects(DeSitterCollection *aCollection, ObjectSlot aSlot, DeSitterObject *someObjects, bool *aCappedFlag);
extern void					FreeDeSitterCollection(DeSitterCollection **aCollection);
#define DE_SITTER_TILES_PER_BLOCK	1024	//	the tiles CollectDeSitterRows() walks on one core at a time
extern unsigned int			gDeSitterTilesPerBlock;	//	DE_SITTER_TILES_PER_BLOCK, which the tests change
extern void			DeSitterProperPlacement(Matrix *anOpticalPlacement, double aProperPlacement[4][4]);
extern void			WriteDeSitterObjects(DeSitterObject *someObjects, unsigned int aNumObjects,
						simd_float4x4 *somePlainMatrices, simd_float4x4 *someReflectedMatrices, simd_float4x4 *someFullMatrices,
						uint32_t *somePlainEntries, uint32_t *someReflectedEntries, uint32_t *someFullEntries,
						unsigned int *aNumPlain, unsigned int *aNumReflected);
extern void			DeSitterObjectBands(DeSitterObject *someObjects, unsigned int aNumObjects,
						unsigned int aNumBands, unsigned int *someBandEdges);
extern void			FreeDirichletDomain(DirichletDomain **aDirichletDomain);
extern double		DirichletDomainOutradius(DirichletDomain *aDirichletDomain);
extern void			StayInDirichletDomain(DirichletDomain *aDirichletDomain, Matrix *aPlacement);
extern ErrorText	ConstructHoneycomb(MatrixList *aHolonomyGroup, DirichletDomain *aDirichletDomain, Honeycomb **aHoneycomb);
extern void			FreeHoneycomb(Honeycomb **aHoneycomb);
extern ErrorText	MergeHoneycombs(Honeycomb *aFirst, const uint64_t *aFirstOwnership, Honeycomb *aSecond, const uint64_t *aSecondOwnership,
						Honeycomb **aMerged, uint64_t **aMergedOwnership);	//	added November 2026 (version 6)
extern void			MakeDirichletMesh(DirichletDomain *aDirichletDomain, double aCurrentAperture, bool aShowColorCoding,
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets, unsigned int (**someMeshFacets)[3]);
extern void			FreeDirichletMesh(
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets, unsigned int (**someMeshFacets)[3]);
extern void			MakeVertexFigureMesh(DirichletDomain *aDirichletDomain, bool aRightAngleMarksFlag,
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets, unsigned int (**someMeshFacets)[3]);
extern unsigned int	CountRightAngleCorners(DirichletDomain *aDirichletDomain);	//	version 6.0.1
extern bool			GetVertexFigureCorner(DirichletDomain *aDirichletDomain, unsigned int aCorner,
						Vector *aVertex, Vector *aPointA, Vector *aPointB, bool *aRightAngle);	//	version 6.0.1
extern void			FreeVertexFigureMesh(
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets, unsigned int (**someMeshFacets)[3]);
extern void			CullAndSortVisibleCells(Honeycomb *aHoneycomb, Matrix *aViewMatrix, double anImageWidth, double anImageHeight, double aZoomFactor,
						double aHorizonRadius, double aDirichletDomainRadius, double anObjectReach, SpaceType aSpaceType, bool aSortFlag,
						bool aKeepOrderFlag);
//	Added December 2026 (version 6.3.5):  the visible tiles come near to far by their distances rounded
//	to the nearest multiple of CELL_DISTANCE_STEP.  With aKeepOrderFlag, tiles at the same rounded distance come
//	in the order of the honeycomb's last sort that kept it, and those that it didn't show after them in the
//	honeycomb's order;  without it, all in the honeycomb's order.  Tiles equally far from the observer, as
//	symmetry often makes them, then keep their order from one frame to the next instead of taking whatever
//	order the rounding of the moment gives them, and so do tiles whose distances differ by less than the
//	step, as when the rounding of a long straight flight has carried the observer a hair off a mirror of
//	the tiling (see CullAndSortVisibleCells()).  The step, 2^-20 or about 10^-6, lies far above that
//	rounding, about 10^-15 to 10^-14, and far below any difference in distance that the drawing could show.
#define CELL_DISTANCE_STEP_BITS	20
#define CELL_DISTANCE_STEP		(1.0 / 1048576.0)	//	2^-CELL_DISTANCE_STEP_BITS
extern double		RoundedCellDistance(double aDistance);
//	Added December 2026 (version 6.3.5):  how far the objects drawn about a tile reach beyond the tile's
//	sphere, for the test of which tiles lie in the view (see CullAndSortVisibleCells() and the renderer's
//	-objectReachForFrame:…).  KleinRadiusToDistance() turns a mesh's reach from its center, as |xyz|/w,
//	into a distance in the space;  ObjectReach() does so at the largest size that the row's variety gives
//	an object;  ReachBeyondTile() gives how far such an object may reach past the tile's sphere, from
//	where it sits in the tile;  TileReach() takes the largest such reach of the rows and of the observer,
//	with each mesh's reach first made larger by REACH_ROUNDING_MARGIN, for rounding, as the de Sitter view
//	does.  In a hyperbolic space a reach stops at MAX_OBJECT_REACH:  an object larger than that (|xyz|/w
//	above tanh 3, about 0.995, or at or past the sphere at infinity, where a variety's large sizes can take
//	a large object) would otherwise keep every tile in range in the view.
#define MAX_OBJECT_REACH		3.0
#define REACH_ROUNDING_MARGIN	1.0625
extern double		KleinRadiusToDistance(SpaceType aSpaceType, double aKleinRadius);
extern double		ObjectReach(ModelData *md, ObjectSlot aSlot, double aKleinRadius);
extern double		ReachBeyondTile(ObjectLocation aLocation, double anObjectReach, double anOutradius);
extern double		TileReach(ModelData *md, const double someKleinRadii[NUM_OBJECT_SLOTS], const ObjectLocation someLocations[NUM_OBJECT_SLOTS],
						double anObserverKleinRadius, double anOutradius);
extern MatrixList	*GetDirichletDomainFacePairings(DirichletDomain *aDirichletDomain);	//	added November 2026 (version 3)
extern unsigned int	GetDirichletDomainFaces(DirichletDomain *aDirichletDomain, unsigned int aMaxNumFaces,
						Vector someHalfspaces[], Matrix someMatrices[]);				//	added December 2026 (version 6.3.13)
extern unsigned int	GetDirichletDomainFaceHues(DirichletDomain *aDirichletDomain, unsigned int aMaxNumFaces,
						double someHues[], bool someMirrors[]);							//	added December 2026 (version 6.3.14)
extern double		VertexFigureScaleLimit(DirichletDomain *aDirichletDomain);				//	added November 2026 (version 3)
extern ErrorText	RescaleVertexFigures(DirichletDomain *aDirichletDomain, double aScale);	//	added November 2026 (version 3)
#ifdef START_OUTSIDE
extern void			SelectFirstCellOnly(Honeycomb *aHoneycomb);
#endif
extern unsigned int	GetDirichletDomainFaceCenters(DirichletDomain *aDirichletDomain, unsigned int aMaxNumFaces, Vector someFaceCenters[], FaceCenterKind someKinds[]);
extern unsigned int	GetDirichletDomainVertices(DirichletDomain *aDirichletDomain, unsigned int aMaxNumVertices, Vector someVertices[]);
extern unsigned int	GetDirichletDomainEdges(DirichletDomain *aDirichletDomain, unsigned int aMaxNumEdges, Vector someEnds[][2]);	//	version 6
//	Added November 2026 (version 6):  the starting view (see ComputeStartingPlacement()).
typedef struct
{
	Vector			itsDirection;			//	(x,y,z,0), unit length:  from the basepoint toward the observer
	double			itsDistance,			//	from the observer to the basepoint, where the centerpiece sits
					itsExitDistance,		//	how far the central tile reaches in that direction
					itsWallMargin,			//	from the observer to the nearest face plane
					itsInradius,
					itsOutradius,
					itsNearestEdgeInView;	//	from the observer to the nearest wall edge within the view cone
	unsigned int	itsNumEdges,			//	edges of the tiling near the basepoint, each once
					itsNumEdgePoints,
					itsNumDirections,
					itsDirectionIndex;		//	which direction won (see ComputeStartingPlacement())
} StartingPointReport;
extern ErrorText	ComputeStartingPlacement(DirichletDomain *aDirichletDomain, Honeycomb *aHoneycomb, double aViewHalfAngle,
						Matrix *aPlacement, StartingPointReport *aReport);
extern double		NearestEdgeInView(DirichletDomain *aDirichletDomain, Honeycomb *aHoneycomb, const Matrix *aPlacement,
						double aViewHalfAngle, unsigned int aSamplesPerEdge, double aMaxDistanceFromBasepoint);

//	in CurvedSpacesSynthetic.c, added December 2026 (version 6.3.13)
extern void			SetUpSyntheticSettings(SyntheticSettings *someSettings);
extern void			StartSyntheticSettings(SyntheticSettings *someSettings, SyntheticStart aStart);
extern void			FitSyntheticSettings(SyntheticSettings *someSettings);
extern void			SetSyntheticSettings(ModelData *md, const SyntheticSettings *someSettings);
extern int			SyntheticStartOf(const SyntheticSettings *someSettings);
extern const char	*SyntheticSettingKey(SyntheticSetting aSetting);
extern SyntheticSettingType	SyntheticSettingTypeOf(SyntheticSetting aSetting);
extern double		GetSyntheticSetting(const SyntheticSettings *someSettings, SyntheticSetting aSetting);
extern void			PutSyntheticSetting(SyntheticSettings *someSettings, SyntheticSetting aSetting, double aValue);
extern double		RoundSyntheticSetting(SyntheticSetting aSetting, double aValue);	//	what a slider gives, as a number of few digits
extern bool			SyntheticFieldActive(ModelData *md);
extern void			FreeSyntheticModel(ModelData *md);
extern double		SyntheticRadius(ModelData *md);
extern double		SyntheticCountPerSteradian(ModelData *md, double aMagnitude);
extern double		SyntheticCountInUltraDeepField(ModelData *md);
extern double		SyntheticMedianRedshift(ModelData *md);
extern double		SyntheticGalaxiesPerTile(ModelData *md);
extern double		SyntheticMagnitude(ModelData *md, SyntheticClass aClass, unsigned int aBand, double anAbsoluteMagnitude, double aDistance);
extern double		SyntheticTone(double aStretch, unsigned int aBand, double aBrightness);
extern ErrorText	MakeSyntheticGalaxies(ModelData *md, unsigned int aWidth, unsigned int aHeight,
						SyntheticGalaxy **someGalaxies, unsigned int *aNumGalaxies, SyntheticReport *aReport);
extern void			FreeSyntheticGalaxies(SyntheticGalaxy **someGalaxies);
extern void			DrawSyntheticGalaxies(ModelData *md, unsigned int aWidth, unsigned int aHeight,
						const SyntheticGalaxy *someGalaxies, unsigned int aNumGalaxies, bool aDisplayP3Flag,
						uint8_t *someRGBA, size_t aBytesPerRow, float *someLight);
extern void			SyntheticPictureSize(unsigned int aWidth, unsigned int aHeight, unsigned int aLevel,
						unsigned int *aPictureWidth, unsigned int *aPictureHeight);
extern ErrorText	MakeSyntheticPicture(ModelData *md, unsigned int aWidth, unsigned int aHeight, unsigned int aLevel, bool aDisplayP3Flag,
						uint8_t *someRGBA, size_t aBytesPerRow);
extern void			GetSyntheticPictureKey(ModelData *md, unsigned int aWidth, unsigned int aHeight, bool aDisplayP3Flag, SyntheticPictureKey *aKey);
extern bool			SameSyntheticPicture(const SyntheticPictureKey *aKey, const SyntheticPictureKey *anotherKey);
extern void			ResetSyntheticPacer(SyntheticPacer *aPacer);
extern unsigned int	NextSyntheticLevel(SyntheticPacer *aPacer, const SyntheticPictureKey *aKey, double aTime, bool *anAgainFlag);
extern void			NoteSyntheticPicture(SyntheticPacer *aPacer, unsigned int aLevel, double aStartTime, double anEndTime);

//	in CurvedSpacesSphere.c
extern void			MakeSphereMesh(double aRadius, unsigned int aNumSubdivisions, const double aColor[4],
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets,unsigned int (**someMeshFacets)[3]);
extern void			FreeSphereMesh(
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets,unsigned int (**someMeshFacets)[3]);

//	in CurvedSpacesGyroscope.c
extern void			MakeGyroscopeMesh(
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets,unsigned int (**someMeshFacets)[3]);
extern void			FreeGyroscopeMesh(
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets,unsigned int (**someMeshFacets)[3]);

#ifdef SHAPE_OF_SPACE_CH_7
//	in CurvedSpacesCube.c
extern void			MakeCubeMesh(
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets,unsigned int (**someMeshFacets)[3]);
extern void			FreeCubeMesh(
						unsigned int *aNumMeshVertices, double (**someMeshVertexPositions)[4], double (**someMeshVertexTexCoords)[3], double (**someMeshVertexColors)[4],
						unsigned int *aNumMeshFacets,unsigned int (**someMeshFacets)[3]);
#endif

//	in CurvedSpacesMatrices.c
extern void			MatrixIdentity(Matrix *aMatrix);
extern bool			MatrixIsIdentity(Matrix *aMatrix);
extern void			MatrixAntipodalMap(Matrix *aMatrix);
extern void			MatrixTranslation(Matrix *aMatrix, SpaceType aSpaceType, double dx, double dy, double dz);
extern void			MatrixTranslationToPoint(Matrix *aMatrix, SpaceType aSpaceType, const Vector *aPoint);
extern void			MatrixRotation(Matrix *aMatrix, double da, double db, double dc);
extern void			MatrixGeometricInverse(Matrix *aMatrix, Matrix *anInverse);
extern double		MatrixDeterminant(Matrix *aMatrix);
extern void			VectorTernaryCrossProduct(Vector *aFactorA, Vector *aFactorB, Vector *aFactorC, Vector *aProduct);
extern bool			MatrixEquality(Matrix *aMatrixA, Matrix *aMatrixB, double anEpsilon);
extern void			MatrixProduct(const Matrix *aMatrixA, const Matrix *aMatrixB, Matrix *aProduct);
extern void			VectorNegate(Vector *aVector, Vector *aNegation);
extern void			VectorSum(Vector *aVectorA, Vector *aVectorB, Vector *aSum);
extern void			VectorDifference(Vector *aVectorA, Vector *aVectorB, Vector *aDifference);
extern void			VectorInterpolate(Vector *aVectorA, Vector *aVectorB, double t, Vector *aResult);
extern double		VectorDotProduct(Vector *aVectorA, Vector *aVectorB);
extern ErrorText	VectorNormalize(Vector *aRawVector, SpaceType aSpaceType, Vector *aNormalizedVector);
extern double		VectorGeometricDistance(Vector *aVector);
extern double		VectorGeometricDistance2(Vector *aVectorA, Vector *aVectorB);
extern void			VectorTimesMatrix(Vector *aVector, Matrix *aMatrix, Vector *aProduct);
extern void			ScalarTimesVector(double aScalar, Vector *aVector, Vector *aProduct);
extern MatrixList	*AllocateMatrixList(unsigned int aNumMatrices);
extern void			FreeMatrixList(MatrixList **aMatrixList);

//	in CurvedSpacesSafeMath.c
extern double		SafeAcos(double x);
extern double		SafeAcosh(double x);

//	in CurvedSpacesColors.c
extern void			HSLAtoRGBA(HSLAColor *anHSLAColor, RGBAColor *anRGBAColor);
