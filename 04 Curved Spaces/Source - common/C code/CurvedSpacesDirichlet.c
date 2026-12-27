//	CurvedSpacesDirichlet.c
//
//	Given a set of matrix generators, construct a Dirichlet domain.
//	The geometry may be spherical, Euclidean or hyperbolic,
//	but no group element may fix the origin.
//
//	The algorithm works in a projective context in which
//	rays from the origin represent the Dirichlet domain's vertices,
//	planes through the origin represent lines containing
//		the Dirichlet domain's edges, and
//	hyperplanes through the origin represent planes containing
//		the Dirichlet domain's faces.
//
//	For convenience we may visualize this space as the unit 3-sphere,
//	because each ray from the origin determines a unique point on S³.
//
//	The Dirichlet domain's basepoint sits at (0,0,0,1).
//
//	The geometry (spherical, Euclidean or hyperbolic) comes into play
//	only briefly, when deciding what halfspace a given matrix represents.
//	Thereafter the construction is geometry-independent,
//	because it's simply a matter of intersecting halfspaces.
//	[HMMM... THERE COULD BE SOME MORE SUBTLE ISSUES WITH VERTEX NORMALIZATION.]
//
//	Note that in the hyperbolic case, this projective model
//	includes the region outside the lightcone, which corresponds
//	to a region beyond the usual hyperbolic sphere-at-infinity
//	(the latter being the lightcone itself).  But as long as a given
//	Dirichlet domain sits within the lightcone (possibly with
//	vertices on the lightcone) everything will work great.
//	In particular, this model makes it easy to work with Dirichlet
//	domains for cusped manifolds, although of course when the user
//	flies down into the cusp, s/he will see past the finite available
//	portion of the tiling.
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling (see "Read Me - Deep Tiling.txt").


#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include <stddef.h>	//	for offsetof()
#include <math.h>
#include <stdlib.h>	//	for qsort()
#include <limits.h>	//	for UINT_MAX, added December 2026 (version 6.3.4)

//	Added November 2026 (version 5):  see CullAndSortVisibleCells().
#define NUM_NEAR_CELLS_SORTED	65536
#include <string.h>	//	for memmove(), added November 2026
#include <dispatch/dispatch.h>	//	added November 2026 (version 3)


//	Three vectors will be considered linearly independent iff their
//	ternary cross product has squared length at least PLANARITY_EPSILON
//	(meaning length at least √PLANARITY_EPSILON).  Use a fairly large value
//	here -- the low-index matrices should be blatently independent.
#define PLANARITY_EPSILON		1e-4

//	A fourth hyperplane normal will be considered linearly independent
//	iff it avoids the (antipodal) endpoints of the banana defined by
//	the first three hyperplanes.  Numerical accuracy should be good
//	and the linear independence should be robust, so any plausible value
//	should work OK here.  (Famous last words?)
#define HYPERPLANARITY_EPSILON	1e-4

//	How precisely do we expect to be able to infer the order
//	of a cyclic matrix?
#define ORDER_EPSILON			1e-6

//	How well must a vertex satisfy a halfspace equation
//	to be considered lying on that halfspace's boundary?
//	(I HAVEN'T THOUGHT CAREFULLY ABOUT THIS VALUE.)
#define VERTEX_HALFSPACE_EPSILON	1e-6

//	Matching faces should have equal matrices to pretty high precision.
//	Nevertheless, we can safely choose a large value here, since *all*
//	matrix entries must agree to that precision.
#define MATE_MATRIX_EPSILON		1e-6

//	Make sure we're well clear of a face before applying
//	a face-pairing matrix to stay within the fundamental domain.
//	In particular, if we happen to run *along* a face,
//	we don't want to be flipping back and forth.
#define RESTORING_EPSILON		1e-8

//	How large should a vertex figure be?
#define VERTEX_FIGURE_SIZE		0.1	//	in radians of S³

//	How large a hole should get cut the face of a vertex figure?
#define VERTEX_FIGURE_CUTOUT	0.7	//	as fraction of face size

//	How many times should the face texture repeat across a single quad?
#define FACE_TEXTURE_MULTIPLE_PLAIN	6
#define FACE_TEXTURE_MULTIPLE_WOOD	1

//	Added November 2026 (version 3):  culling runs in parallel, in blocks of
//	CULLING_BLOCK_SIZE cells, when more than PARALLEL_CULLING_THRESHOLD cells are in range.
#define PARALLEL_CULLING_THRESHOLD	200000
#define CULLING_BLOCK_SIZE			32768


//	__cdecl isn't defined or needed on macOS,
//	so make it disappear from our callback function prototypes.
#ifndef __cdecl
#define __cdecl
#endif


typedef enum
{
	VertexInsideHalfspace,
	VertexOnBoundary,
	VertexOutsideHalfspace
} VertexVsHalfspace;


//	Use a half-edge data structure to represent a Dirichlet domain.
//	The half-edge data structure is easier to work with than
//	the winged-edge data structure used in Curved Spaces 1.0.
//
//	Orientation conventions
//
//	One may orient the faces all clockwise or all counterclockwise,
//	relative to my standard left-handed coordinate system.
//	The documentation accompanying the following typedefs allows
//	for both possibilities:   the present Curved Spaces code orients
//	faces counterclockwise as seen from *inside* the polyhedron
//	(as the end-user will see them), which is the same as orienting
//	them clockwise as seen from *outside* the polyhedron
//	(as the programmer tends to visualize them while writing the code);
//	future polyhedron-viewing software may wish to reverse the convention
//	if the end-user will view the polyhedra from the outside rather than
//	the inside.
//
//	September 2018
//		When migrating from OpenGL to Metal, I left the orientation convention
//		on the Dirichlet domain the same (faces go counterclockwise
//		when viewed from inside the polyhedron in a left-handed coordinate system),
//		but reversed the orientation convention on the mesh faces that comprise
//		the Dirichlet domain's walls and vertex figures (the mesh faces now
//		go clockise when viewed from inside the polyhedron in a left-handed
//		coordinate system, for consistency with Metal's default clockwise winding direction.)
//

typedef struct HEVertex
{
	//	The projective approach (see comments at top of file)
	//	represents a vertex as a ray from the origin.
	//	For most purposes we need only its direction, not its length.
	//	Eventually, though, we might need its length as well,
	//	for example when determining suitable fog parameters.
	Vector				itsRawPosition,			//	normalized to unit 3-sphere at end of algorithm
						itsNormalizedPosition;	//	normalized relative to SpaceType

	//	Knowing a single adjacent half edge gives easy access to them all.
	//	The given half edge starts at this vertex and points away from it.
	struct HEHalfEdge	*itsOutboundHalfEdge;

	//	IntersectWithHalfspace() evaluates each halfspace inequality on each vertex
	//	and stores the result temporarily in itsHalfspaceStatus.
	//	Otherwise this field is unused and undefined.
	VertexVsHalfspace	itsHalfspaceStatus;

	//	The center of a face of the vertex figure.
	//	Please see the explanation of vertex figures in HEHalfEdge below.
	Vector				itsCenterPoint;

	//	The Dirichlet domain keeps all vertices on a NULL-terminated linked list.
	struct HEVertex		*itsNext;

} HEVertex;

typedef struct HEHalfEdge
{
	//	The vertex this half edge points to.
	struct HEVertex		*itsTip;

	//	The other half of the given edge, pointing in the opposite direction.
	//	As viewed from outside the polyhedron, with faces oriented
	//	clockwise (resp. counterclockwise) the two half edges look like
	//	traffic in Europe or the U.S. (resp. Australia or Japan),
	//	assuming a left-handed {x,y,z} coordinate system.
	struct HEHalfEdge	*itsMate;

	//	Traverse the adjacent face clockwise (resp. counter-clockwise),
	//	as viewed from outside the polyhedron.
	struct HEHalfEdge	*itsCycle;

	//	The face that itsCycle traverses lies to the right (resp. left)
	//	of the edge, as viewed from outside the polyhedron.
	struct HEFace		*itsFace;
	
	//	When we draw a face with a window cut out from its center,
	//	we'll need to compute texture coordinates for the window's vertices.
	//	To do this, we'll need to know the dimensions of the triangle whose base 
	//	is the present HalfEdge and whose vertex is the face's center.
	double				itsBase,		//	normalized so largest base has length 1
						itsAltitude;	//	normalized so largest base has length 1

	//	IntersectWithHalfspace() uses a temporary flag to mark half edges
	//	for deletion.	Thereafter itsDeletionFlag is unused and undefined.
	bool				itsDeletionFlag;

	//	Vertex figures are normally not shown, but if the user requests them,
	//	draw them as a framework.  That is, at each vertex of the fundamental
	//	polyhedron, draw the corresponding face of the vertex figure, but with
	//	a hollow center.  In other words, draw the face as a polyhedral annulus.
	//	Each "outer point" of the annulus sits on the outbound half-edge
	//	emanating from the given vertex of the fundamental polyhedron,
	//	while each "inner point" is interpolated between the outer point
	//	and the center of the face of the vertex figure.
	Vector				itsOuterPoint,
						itsInnerPoint;

	//	The Dirichlet domain keeps all half edges on a NULL-terminated linked list.
	struct HEHalfEdge	*itsNext;

} HEHalfEdge;

typedef struct HEFace
{
	//	Knowing a single adjacent half edge gives easy access to them all.
	//	The adjacent half edges all point clockwise (resp. counter-clockwise)
	//	around the face.
	struct HEHalfEdge	*itsHalfEdge;

	//	The Dirichlet domain is the intersection of halfspaces
	//
	//		ax + by + cz + dw ≤ 0
	//
	//	Let itsHalfspace record the coefficients (a,b,c,d) for the given face.
	Vector				itsHalfspace;

	//	Record the defining matrix.
	Matrix				itsMatrix;

	//	A face and its mate will have the same color.
	unsigned int		itsColorIndex;		//	used only temporarily
	RGBAColor			itsColorRGBA;		//	color as {αr, αg, αb, α}
	double				itsColorGreyscale;	//	color as greyscale

	//	Record the face center.
	//
	//		If we ever wanted to support vertices-at-infinity
	//		(for example to allow "ideal polyhedra" in hyperbolic space,
	//		and chimney or slab spaces in Euclidean space)
	//		we'd need to normalize the face center to the 3-sphere,
	//		to facilitate interpolating from the face center to vertices-at-infinity.
	//		Alas I never pursued that idea far enough to find a suitable
	//		solution for the texture coordinates on such vertices,
	//		so itsRawCenter is currently unused, and vertices-at-infinity
	//		remain unsupported.
	//
	Vector				itsRawCenter,			//	normalized to unit 3-sphere [UNUSED IN CURRENT VERSION]
						itsNormalizedCenter;	//	normalized relative to SpaceType

	//	IntersectWithHalfspace() uses a temporary flag to mark faces
	//	for deletion.	Thereafter itsDeletionFlag is unused and undefined.
	bool				itsDeletionFlag;

	//	The Dirichlet domain keeps all faces on a NULL-terminated linked list.
	struct HEFace		*itsNext;

} HEFace;

struct HEPolyhedron
{
	//	Keep vertices, half edges and faces on NULL-terminated linked lists.
	HEVertex		*itsVertexList;
	HEHalfEdge		*itsHalfEdgeList;
	HEFace			*itsFaceList;
	
	//	For convenience, record the space type and the outradius.
	SpaceType		itsSpaceType;
	double			itsOutradius;
};


static ErrorText			MakeBanana(Matrix *aMatrixA, Matrix *aMatrixB, Matrix *aMatrixC, DirichletDomain **aDirichletDomain);
static ErrorText			MakeLens(Matrix *aMatrixA, Matrix *aMatrixB, DirichletDomain **aDirichletDomain);
static void					MakeHalfspaceInequality(Matrix *aMatrix, Vector *anInequality);
static ErrorText			IntersectWithHalfspace(DirichletDomain *aDirichletDomain, Matrix *aMatrix);
static void					AssignFaceColors(DirichletDomain *aDirichletDomain);
static void					ComputeFaceCenters(DirichletDomain *aDirichletDomain);
static void					ComputeWallDimensions(DirichletDomain *aDirichletDomain);
static ErrorText			ComputeVertexFigures(DirichletDomain *aDirichletDomain, double aVertexFigureSize);
static void					ComputeOutradius(DirichletDomain *aDirichletDomain);
static Honeycomb			*AllocateHoneycomb(unsigned int aNumCells, unsigned int aNumVertices);
static void					MakeCullingHyperplanes(double anImageWidth, double anImageHeight, double aZoomFactor, double someCullingPlanes[4][4]);
static bool					BoundingSphereIntersectsViewFrustum(double aCellCenterInCameraSpace[4], double anAdjustedDirichletDomainRadius, double someCullingPlanes[4][4]);
static __cdecl signed int	CompareCellCenterDistances(const void *p1, const void *p2);
static __cdecl signed int	CompareCellsKeepingOrder(const void *p1, const void *p2);	//	added December 2026 (version 6.3.5)
static bool					CellIsVisible(Honeycell *aHoneycell, Matrix *aViewMatrix, SpaceType aSpaceType, double aTilingRadius,
								double anAdjustedDirichletDomainRadius, double someCullingPlanes[4][4]);	//	added November 2026
static unsigned int			NumCellsWithin(Honeycomb *aHoneycomb, SpaceType aSpaceType, double aStopValue);	//	added November 2026
static __cdecl signed int	CompareDeSitterRecords(const void *p1, const void *p2);	//	added December 2026 (version 6.3.4)
static __cdecl signed int	CompareSizedEntries(const void *p1, const void *p2);	//	added December 2026 (version 6.3.2)
static void					FreeDeSitterOrder(struct DeSitterOrder **anOrder);		//	added December 2026 (version 6.3.5)


ErrorText ConstructDirichletDomain(
	MatrixList		*aHolonomyGroup,
	DirichletDomain	**aDirichletDomain)
{
	ErrorText		theErrorMessage	= NULL;
	Vector			theHalfspaceA,
					theHalfspaceB,
					theHalfspaceC,
					theHalfspaceD,
					theCrossProduct;
	unsigned int	theThirdIndex,
					theFourthIndex,
					i;
	HEVertex		*theVertex;

	if (aHolonomyGroup == NULL)
		return u"ConstructDirichletDomain() received a NULL holonomy group.";

	if (*aDirichletDomain != NULL)
		return u"ConstructDirichletDomain() received a non-NULL output location.";

	//	Do we have at least the identity and two other matrices?
	if (aHolonomyGroup->itsNumMatrices < 3)
	{
		//	Special case:  Allow the identity matrix alone,
		//	which represents the 3-sphere, or
		//	{±Id}, which represents projective 3-space.
		//	We'll need the 3-sphere to display Clifford parallels.
		//	(Confession:  This is a hack.  I hope it causes no trouble.)
		if (aHolonomyGroup->itsNumMatrices > 0)	//	{Id} or {±Id}
			return NULL;	//	Leave *aDirichletDomain == NULL, but report no error.
		else
			return u"ConstructDirichletDomain() received no matrices.";
	}

	//	Make sure group element 0 is the identity matrix, as expected.
	if ( ! MatrixIsIdentity(&aHolonomyGroup->itsMatrices[0]) )
		return u"ConstructDirichletDomain() expects the first matrix to be the identity.";

	//	Thinking projectively (as explained at the top of this file)
	//	each matrix determines a halfspace of R⁴ or, equivalently,
	//	a hemisphere of S³.  Just as any two distinct hemispheres of S²
	//	intersect in a 2-sided wedge-shaped sector (a "lune"),
	//	any three independent hemispheres of S³ intersect in a 3-sided
	//	wedge-shaped solid (a "banana") and any four independent hemispheres
	//	intersect in a tetrahedron.  Here "independent" means that
	//	the hemispheres' normal vectors are linearly independent.

	//	Which four group elements should we use?

	//	Ignore group element 0, which is the identity matrix.
	//	Groups elements 1 and 2 should be fine (they can't be colinear
	//	because we assume no group element fixes the basepoint (0,0,0,1)).
	MakeHalfspaceInequality(&aHolonomyGroup->itsMatrices[1], &theHalfspaceA);
	MakeHalfspaceInequality(&aHolonomyGroup->itsMatrices[2], &theHalfspaceB);

	//	For the third group element, use the first one we find that's
	//	not coplanar with the elements 1 and 2.
	for (theThirdIndex = 3; theThirdIndex < aHolonomyGroup->itsNumMatrices; theThirdIndex++)
	{
		MakeHalfspaceInequality(&aHolonomyGroup->itsMatrices[theThirdIndex], &theHalfspaceC);
		VectorTernaryCrossProduct(&theHalfspaceA, &theHalfspaceB, &theHalfspaceC, &theCrossProduct);
		if (fabs(VectorDotProduct(&theCrossProduct, &theCrossProduct)) > PLANARITY_EPSILON)
			break;	//	success!
	}
	if (theThirdIndex < aHolonomyGroup->itsNumMatrices)
	{
		//	Before seeking a fourth independent group element,
		//	construct the banana defined by the first three.
		theErrorMessage = MakeBanana(	&aHolonomyGroup->itsMatrices[1],
										&aHolonomyGroup->itsMatrices[2],
										&aHolonomyGroup->itsMatrices[theThirdIndex],
										aDirichletDomain);
		if (theErrorMessage != NULL)
			goto CleanUpConstructDirichletDomain;

		//	Look for a fourth independent group element.
		for (	theFourthIndex = theThirdIndex + 1;
				theFourthIndex < aHolonomyGroup->itsNumMatrices;
				theFourthIndex++)
		{
			//	We could in principle test for linear independence by computing
			//	the determinant of the four hyperplane vectors.
			//	However it's simpler (and perhaps more numerically robust?)
			//	to test with the fourth hyperplane avoids the two (antipodal)
			//	banana vertices.
			MakeHalfspaceInequality(&aHolonomyGroup->itsMatrices[theFourthIndex], &theHalfspaceD);
			if (fabs(VectorDotProduct(&theHalfspaceD, &(*aDirichletDomain)->itsVertexList->itsRawPosition)) > HYPERPLANARITY_EPSILON)
				break;	//	success!
		}
		if (theFourthIndex < aHolonomyGroup->itsNumMatrices)
		{
			//	Slice the banana with the (independent!) fourth hemisphere
			//	to get a tetrahedron.
			theErrorMessage = IntersectWithHalfspace(*aDirichletDomain, &aHolonomyGroup->itsMatrices[theFourthIndex]);
			if (theErrorMessage != NULL)
				goto CleanUpConstructDirichletDomain;
		}
		else
		{
			//	No independent fourth element was found.
			//	The group defines some sort of chimney-like space,
			//	which the current code does not support.
			//	Even though we've constructed the Dirichlet domain,
			//	the graphics code isn't prepared to draw it.
			theErrorMessage = u"Chimney-like spaces not supported.";
			goto CleanUpConstructDirichletDomain;
		}
	}
	else
	{
		//	We couldn't find three independent group elements,
		//	so most likely we have a lens space or a slab space.
		//	The current code *is* prepared to handle such a space!
		theErrorMessage = MakeLens(	&aHolonomyGroup->itsMatrices[1],
									&aHolonomyGroup->itsMatrices[2],
									aDirichletDomain);
		if (theErrorMessage != NULL)
			goto CleanUpConstructDirichletDomain;
	}

	//	Intersect the initial banana with the halfspace determined
	//	by each matrix in aHolonomyGroup.  For best numerical accuracy
	//	(and least work!) start with the nearest group elements and work
	//	towards the more distance ones.
	//
	//	Technical note:  For large tilings all but the first handful
	//	of group elements will be irrelevant.  If desired one could
	//	modify this code to break the loop when the slicing halfspaces
	//	lie further away than the most distance vertices.
	for (i = 0; i < aHolonomyGroup->itsNumMatrices; i++)
	{
		//	Added November 2026 (version 4):  report progress, and stop if asked to.
		if ((i & 0xFFF) == 0
		 && ! ReportProgress(ProgressPhaseDomain, i, aHolonomyGroup->itsNumMatrices))
		{
			theErrorMessage = BUILD_CANCELLED;
			goto CleanUpConstructDirichletDomain;
		}

		theErrorMessage = IntersectWithHalfspace(*aDirichletDomain, &aHolonomyGroup->itsMatrices[i]);
		if (theErrorMessage != NULL)
			goto CleanUpConstructDirichletDomain;
	}

	//	Record the space type.
	if (aHolonomyGroup->itsMatrices[1].m[3][3] <  1.0)
		(*aDirichletDomain)->itsSpaceType = SpaceSpherical;
	else
	if (aHolonomyGroup->itsMatrices[1].m[3][3] == 1.0)
		(*aDirichletDomain)->itsSpaceType = SpaceFlat;
	else
		(*aDirichletDomain)->itsSpaceType = SpaceHyperbolic;

	//	Normalize each vertex's position relative to the geometry.
//WILL NEED TO THINK ABOUT THIS STEP WITH VERTICES-AT-INFINITY.
	for (	theVertex = (*aDirichletDomain)->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		theErrorMessage = VectorNormalize(	&theVertex->itsRawPosition,
											(*aDirichletDomain)->itsSpaceType,
											&theVertex->itsNormalizedPosition);
		if (theErrorMessage != NULL)
			goto CleanUpConstructDirichletDomain;
	}

	//	Normalize each vertex's raw position to sit on the unit 3-sphere.
	//	This ignores the space's intrinsic geometry (spherical, flat or
	//	hyperbolic) but provides reasonable interpolation between
	//	finite vertices and vertices-at-infinity.  In addition, it serves
	//	the more prosaic purpose or making it easy to sum vertex positions
	//	to get face centers.
	//
	//	Note:  Unlike (I think) the rest of the algorithm, this step
	//	requires a division.  Consider this if moving to exact arithmetic.
	//	At any rate, the normalization isn't needed for the main algorithm.
	for (	theVertex = (*aDirichletDomain)->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		theErrorMessage = VectorNormalize(	&theVertex->itsRawPosition,
											SpaceSpherical,	//	regardless of true SpaceType
											&theVertex->itsRawPosition);
		if (theErrorMessage != NULL)
			goto CleanUpConstructDirichletDomain;
	}

	//	Assign colors to the Dirichlet domain's faces
	//	so that matching faces have the same color.
	AssignFaceColors(*aDirichletDomain);

	//	Compute the center of each face,
	//	normalized to the unit 3-sphere and to the SpaceType.
	ComputeFaceCenters(*aDirichletDomain);
	
	//	Compute the dimensions of the triangular wedges comprising each face.
	ComputeWallDimensions(*aDirichletDomain);

	//	Compute the faces of the vertex figure(s).
	//	One face of the vertex figure(s) sits at each vertex
	//	of the fundamental polyhedron.
	//	This code relies on the fact that for each vertex,
	//	itsRawPosition has already been normalized to sit on the 3-sphere.
	theErrorMessage = ComputeVertexFigures(*aDirichletDomain, VERTEX_FIGURE_SIZE);
	if (theErrorMessage != NULL)
		goto CleanUpConstructDirichletDomain;
	
	//	Compute the outradius.
	ComputeOutradius(*aDirichletDomain);
	
CleanUpConstructDirichletDomain:

	if (theErrorMessage != NULL)
		FreeDirichletDomain(aDirichletDomain);

	return theErrorMessage;
}


void FreeDirichletDomain(DirichletDomain **aDirichletDomain)
{
	HEVertex	*theDeadVertex;
	HEHalfEdge	*theDeadHalfEdge;
	HEFace		*theDeadFace;

	if (aDirichletDomain != NULL
	 && *aDirichletDomain != NULL)
	{
		while ((*aDirichletDomain)->itsVertexList != NULL)
		{
			theDeadVertex						= (*aDirichletDomain)->itsVertexList;
			(*aDirichletDomain)->itsVertexList	= theDeadVertex->itsNext;
			FREE_MEMORY(theDeadVertex);
		}

		while ((*aDirichletDomain)->itsHalfEdgeList != NULL)
		{
			theDeadHalfEdge							= (*aDirichletDomain)->itsHalfEdgeList;
			(*aDirichletDomain)->itsHalfEdgeList	= theDeadHalfEdge->itsNext;
			FREE_MEMORY(theDeadHalfEdge);
		}

		while ((*aDirichletDomain)->itsFaceList != NULL)
		{
			theDeadFace							= (*aDirichletDomain)->itsFaceList;
			(*aDirichletDomain)->itsFaceList	= theDeadFace->itsNext;
			FREE_MEMORY(theDeadFace);
		}

		FREE_MEMORY_SAFELY(*aDirichletDomain);
	}
}


static ErrorText MakeBanana(
	Matrix			*aMatrixA,			//	input
	Matrix			*aMatrixB,			//	input
	Matrix			*aMatrixC,			//	input
	DirichletDomain	**aDirichletDomain)	//	output
{
	ErrorText		theErrorMessage			= NULL,
					theOutOfMemoryMessage	= u"Out of memory in MakeBanana().";
	Matrix			*theMatrices[3];
	Vector			theHalfspaces[3];
	HEVertex		*theVertices[2];
	HEHalfEdge		*theHalfEdges[3][2];	//	indexed by which face, coming from which vertex
	HEFace			*theFaces[3];
	unsigned int	i,
					j;

	//	Make sure the output pointer is clear.
	if (*aDirichletDomain != NULL)
		return u"MakeBanana() received a non-NULL output location.";

	//	Put the input matrices on an array.
	theMatrices[0] = aMatrixA;
	theMatrices[1] = aMatrixB;
	theMatrices[2] = aMatrixC;

	//	Each matrix determines a halfspace
	//
	//		ax + by + cz + dw ≤ 0
	//
	for (i = 0; i < 3; i++)
		MakeHalfspaceInequality(theMatrices[i], &theHalfspaces[i]);

	//	Allocate the base DirichletDomain structure.
	//	Initialize its lists to NULL immediately, so everything will be kosher
	//	if we encounter an error later in the construction.
	*aDirichletDomain = (DirichletDomain *) GET_MEMORY(sizeof(DirichletDomain));
	if (*aDirichletDomain == NULL)
	{
		theErrorMessage = theOutOfMemoryMessage;
		goto CleanUpMakeBanana;
	}
	(*aDirichletDomain)->itsVertexList		= NULL;
	(*aDirichletDomain)->itsHalfEdgeList	= NULL;
	(*aDirichletDomain)->itsFaceList		= NULL;

	//	Allocate memory for the new vertices, half edges and faces.
	//	Put them on the Dirichlet domain's linked lists immediately,
	//	so that if anything goes wrong all memory will get freed.
	for (i = 0; i < 2; i++)
	{
		theVertices[i] = (HEVertex *) GET_MEMORY(sizeof(HEVertex));
		if (theVertices[i] == NULL)
		{
			theErrorMessage = theOutOfMemoryMessage;
			goto CleanUpMakeBanana;
		}
		theVertices[i]->itsNext				= (*aDirichletDomain)->itsVertexList;
		(*aDirichletDomain)->itsVertexList	= theVertices[i];
	}
	for (i = 0; i < 3; i++)
		for (j = 0; j < 2; j++)
		{
			theHalfEdges[i][j] = (HEHalfEdge *) GET_MEMORY(sizeof(HEHalfEdge));
			if (theHalfEdges[i][j] == NULL)
			{
				theErrorMessage = theOutOfMemoryMessage;
				goto CleanUpMakeBanana;
			}
			theHalfEdges[i][j]->itsNext				= (*aDirichletDomain)->itsHalfEdgeList;
			(*aDirichletDomain)->itsHalfEdgeList	= theHalfEdges[i][j];
		}
	for (i = 0; i < 3; i++)
	{
		theFaces[i] = (HEFace *) GET_MEMORY(sizeof(HEFace));
		if (theFaces[i] == NULL)
		{
			theErrorMessage = theOutOfMemoryMessage;
			goto CleanUpMakeBanana;
		}
		theFaces[i]->itsNext				= (*aDirichletDomain)->itsFaceList;
		(*aDirichletDomain)->itsFaceList	= theFaces[i];
	}

	//	Set up the vertices.

	//	The two vertices are sit antipodally opposite each other.
	//	We must choose which vertex will be +TernaryCrossProduct(...)
	//	and which will be -TernaryCrossProduct(...).  One choice
	//	will yield clockwise-oriented faces while the other choice
	//	yields counterclockwise-oriented faces.  To figure out which
	//	is which, consider the three group elements
	//
	//			(x, y, z) → (x+ε, y,  z )
	//			(x, y, z) → ( x, y+ε, z )
	//			(x, y, z) → ( x,  y, z+ε)
	//
	//	with inequalities x ≤ ε/2, y ≤ ε/2 and z ≤ ε/2, respectively.
	//	The ternary cross product of the coefficient vectors
	//	(1,0,0,-ε/2), (0,1,0,-ε/2) and (0,0,1,-ε/2) comes out to
	//
	//				(-1, -ε/2, -ε/2, -ε/2)
	//
	//	So with the half edge pointers organized as below, we want
	//	the cross product to be vertex 0 (near the south pole (0,0,0,-1))
	//	and it's negative to be vertex 1 (near the north pole (0,0,0,+1))
	//	to give clockwise oriented faces in our left-handed coordinate system.
	//	By continuity, we expect clockwise orientations for all linearly
	//	independent halfspaces (but I should probably think about that
	//	more carefully!).

	VectorTernaryCrossProduct(	&theHalfspaces[0],
								&theHalfspaces[1],
								&theHalfspaces[2],
								&theVertices[0]->itsRawPosition);
	VectorNegate(	&theVertices[0]->itsRawPosition,
					&theVertices[1]->itsRawPosition);

	for (i = 0; i < 2; i++)
	{
		//	Let each vertex see an outbound edge on face 0.
		theVertices[i]->itsOutboundHalfEdge = theHalfEdges[0][i];
	}

	//	Set up the half edges.
	for (i = 0; i < 3; i++)
		for (j = 0; j < 2; j++)
		{
			//	Let theHalfEdges[i][j] run from vertex j to vertex ~j.
			theHalfEdges[i][j]->itsTip = theVertices[!j];

			//	It mate sits on a neighboring face.
			theHalfEdges[i][j]->itsMate = theHalfEdges[(i+1+j)%3][!j];

			//	Two two half edges on each face form their own cycle.
			theHalfEdges[i][j]->itsCycle = theHalfEdges[i][!j];

			//	The edge sees the face.
			theHalfEdges[i][j]->itsFace = theFaces[i];
		}

	//	Set up the faces.
	for (i = 0; i < 3; i++)
	{
		//	The face sees one of its edges.
		theFaces[i]->itsHalfEdge = theHalfEdges[i][0];

		//	Copy the matrix.
		theFaces[i]->itsMatrix = *theMatrices[i];

		//	Set the halfspace inequality.
		theFaces[i]->itsHalfspace = theHalfspaces[i];
	}

CleanUpMakeBanana:

	if (theErrorMessage != NULL)
		FreeDirichletDomain(aDirichletDomain);

	return theErrorMessage;
}


static ErrorText MakeLens(
	Matrix			*aMatrixA,			//	input
	Matrix			*aMatrixB,			//	input
	DirichletDomain	**aDirichletDomain)	//	output
{
	//	This is not a fully general algorithm!
	//	It assumes a central axis passing through the basepoint (0,0,0,1)
	//	and running in the z-direction.  In other words, it assumes
	//	the face planes, whether for a lens or for a slab,
	//	are “parallel” to the xy-plane.

	ErrorText		theErrorMessage			= NULL,
					theOutOfMemoryMessage	= u"Out of memory in MakeLens().";
	unsigned int	n;
	double			theApproximateN;
	HEVertex		**theVertices		= NULL;	//	*theVertices[n]
	HEHalfEdge		*(*theHalfEdges)[2]	= NULL;	//	*theHalfEdges[n][2]
	HEFace			*theFaces[2];
	unsigned int	i,
					j;

	//	Make sure the output pointer is clear.
	if (*aDirichletDomain != NULL)
		return u"MakeLens() received a non-NULL output location.";

	//	The two face planes will meet along the circle
	//	{x² + y² = 1, z² + w² = 0}, which we divide into n segments
	//	(n ≥ 3) in such a way as to respect the group.
	//
	//	Warning:  The determination of n is ad hoc and will
	//	work only with the sorts of matrices we are expecting!
	if (aMatrixA->m[3][3] == 1.0)
	{
		//	Flat space.
		//	n = 4 should work great for the sorts of reflections
		//	and half-turns we are expecting.
		n = 4;
	}
	else if (aMatrixA->m[3][3] < 1.0)
	{
		//	Lens space.
		//	Infer the order from the zw-rotation.
		if (aMatrixA->m[0][2] != 0.0 || aMatrixA->m[0][3] != 0.0
		 || aMatrixA->m[1][2] != 0.0 || aMatrixA->m[1][3] != 0.0
		 || aMatrixA->m[2][0] != 0.0 || aMatrixA->m[2][1] != 0.0
		 || aMatrixA->m[3][0] != 0.0 || aMatrixA->m[3][1] != 0.0)
		{
			theErrorMessage = u"MakeLens() confused by potential lens space.";
			goto CleanUpMakeLens;
		}

		theApproximateN = (2*PI)/fabs(atan2(aMatrixA->m[3][2], aMatrixA->m[3][3]));
		n = (unsigned int)floor(theApproximateN + 0.5);
		if (fabs(theApproximateN - n) > ORDER_EPSILON)
		{
			theErrorMessage = u"MakeLens() couldn't deduce order of potential lens space.";
			goto CleanUpMakeLens;
		}
		if (n < 3)
		{
			theErrorMessage = u"MakeLens() expected a lens space of order at least 3.";
			goto CleanUpMakeLens;
		}
	}
	else
	{
		theErrorMessage = u"MakeLens() can't handle hyperbolic slab spaces.";
		goto CleanUpMakeLens;
	}

	//	Allocate the base DirichletDomain structure.
	//	Initialize its lists to NULL immediately, so everything will be kosher
	//	if we encounter an error later in the construction.
	*aDirichletDomain = (DirichletDomain *) GET_MEMORY(sizeof(DirichletDomain));
	if (*aDirichletDomain == NULL)
	{
		theErrorMessage = theOutOfMemoryMessage;
		goto CleanUpMakeLens;
	}
	(*aDirichletDomain)->itsVertexList		= NULL;
	(*aDirichletDomain)->itsHalfEdgeList	= NULL;
	(*aDirichletDomain)->itsFaceList		= NULL;

	//	Allocate memory for the new vertices, half edges and faces.
	//	Put them on the Dirichlet domain's linked lists immediately,
	//	so that if anything goes wrong all memory will get freed.

	theVertices = (HEVertex **) GET_MEMORY(n * sizeof(HEVertex *));
	if (theVertices == NULL)
	{
		theErrorMessage = theOutOfMemoryMessage;
		goto CleanUpMakeLens;
	}
	for (i = 0; i < n; i++)
	{
		theVertices[i] = (HEVertex *) GET_MEMORY(sizeof(HEVertex));
		if (theVertices[i] == NULL)
		{
			theErrorMessage = theOutOfMemoryMessage;
			goto CleanUpMakeLens;
		}
		theVertices[i]->itsNext				= (*aDirichletDomain)->itsVertexList;
		(*aDirichletDomain)->itsVertexList	= theVertices[i];
	}

	theHalfEdges = (HEHalfEdge *(*)[2]) GET_MEMORY(n * sizeof(HEHalfEdge *[2]));
	if (theHalfEdges == NULL)
	{
		theErrorMessage = theOutOfMemoryMessage;
		goto CleanUpMakeLens;
	}
	for (i = 0; i < n; i++)
		for (j = 0; j < 2; j++)
		{
			theHalfEdges[i][j] = (HEHalfEdge *) GET_MEMORY(sizeof(HEHalfEdge));
			if (theHalfEdges[i][j] == NULL)
			{
				theErrorMessage = theOutOfMemoryMessage;
				goto CleanUpMakeLens;
			}
			theHalfEdges[i][j]->itsNext				= (*aDirichletDomain)->itsHalfEdgeList;
			(*aDirichletDomain)->itsHalfEdgeList	= theHalfEdges[i][j];
		}

	for (i = 0; i < 2; i++)
	{
		theFaces[i] = (HEFace *) GET_MEMORY(sizeof(HEFace));
		if (theFaces[i] == NULL)
		{
			theErrorMessage = theOutOfMemoryMessage;
			goto CleanUpMakeLens;
		}
		theFaces[i]->itsNext				= (*aDirichletDomain)->itsFaceList;
		(*aDirichletDomain)->itsFaceList	= theFaces[i];
	}

	//	Set up the vertices.
	for (i = 0; i < n; i++)
	{
		//	All vertices sit on the xy circle.
		theVertices[i]->itsRawPosition.v[0] = cos(i*2*PI/n);
		theVertices[i]->itsRawPosition.v[1] = sin(i*2*PI/n);
		theVertices[i]->itsRawPosition.v[2] = 0.0;
		theVertices[i]->itsRawPosition.v[3] = 0.0;

		//	Let each vertex see an outbound edge on face 0
		//	(the face sitting at positive z).
		theVertices[i]->itsOutboundHalfEdge = theHalfEdges[i][0];
	}

	//	Set up the half edges.
	for (i = 0; i < n; i++)
	{
		//	Let theHalfEdges[i][j] connect vertex i to vertex (i+1)%n.
		//	On face 0 (at positive z) the half edge runs "forward"
		//	while on face 1 (at negative z) the half edge runs "backwards".
		theHalfEdges[i][0]->itsTip = theVertices[(i+1)%n];
		theHalfEdges[i][1]->itsTip = theVertices[   i   ];

		//	theHalfEdges[i][0] and theHalfEdges[i][1] are mates.
		theHalfEdges[i][0]->itsMate = theHalfEdges[i][1];
		theHalfEdges[i][1]->itsMate = theHalfEdges[i][0];

		//	All half edges should cycle clockwise as seen from the outside.
		theHalfEdges[i][0]->itsCycle = theHalfEdges[( i+1 )%n][0];
		theHalfEdges[i][1]->itsCycle = theHalfEdges[(i+n-1)%n][1];

		//	Note the faces.
		theHalfEdges[i][0]->itsFace = theFaces[0];
		theHalfEdges[i][1]->itsFace = theFaces[1];
	}

	//	Set up the faces.

	//		Each face sees one of its edges.
	theFaces[0]->itsHalfEdge = theHalfEdges[0][0];
	theFaces[1]->itsHalfEdge = theHalfEdges[0][1];

	//		Set the halfspace inequalities.
	MakeHalfspaceInequality(aMatrixA, &theFaces[0]->itsHalfspace);
	MakeHalfspaceInequality(aMatrixB, &theFaces[1]->itsHalfspace);

	//		Copy the matrices.
	theFaces[0]->itsMatrix = *aMatrixA;
	theFaces[1]->itsMatrix = *aMatrixB;

CleanUpMakeLens:

	if (theErrorMessage != NULL)
		FreeDirichletDomain(aDirichletDomain);

	FREE_MEMORY_SAFELY(theHalfEdges);
	FREE_MEMORY_SAFELY(theVertices);

	return theErrorMessage;
}


static void MakeHalfspaceInequality(
	Matrix	*aMatrix,		//	input
	Vector	*anInequality)	//	output
{
	//	Find the halfspace
	//
	//		ax + by + cz + dw ≤ 0
	//
	//	lying midway between the origin (0,0,0,1) and the image
	//	of the origin under the action of aMatrix, and containing the origin.

	double			theLengthSquared;
	unsigned int	i;

	//	The last row of aMatrix gives the image of the basepoint (0,0,0,1).
	//	Compute the difference vector running from the basepoint to that image.
	for (i = 0; i < 4; i++)
		anInequality->v[i] = aMatrix->m[3][i];
	anInequality->v[3] -= 1.0;

	//	Adjust the raw difference vector according to the geometry.

	if (aMatrix->m[3][3] <  1.0)	//	spherical case
	{
		//	no adjustment needed
	}

	if (aMatrix->m[3][3] == 1.0)	//	flat case
	{
		theLengthSquared = VectorDotProduct(anInequality, anInequality);
		anInequality->v[3] = -0.5 * theLengthSquared;
	}

	if (aMatrix->m[3][3] >  1.0)	//	hyperbolic case
	{
		//	mimic Minkowski metric
		anInequality->v[3] = - anInequality->v[3];
	}
}


static ErrorText IntersectWithHalfspace(
	DirichletDomain	*aDirichletDomain,	//	input and output
	Matrix			*aMatrix)			//	input
{
	ErrorText	theMemoryError = u"Memory request failed in IntersectWithHalfspace().";
	Vector		theHalfspace;
	bool		theCutIsNontrivial;
	double		theDotProduct;
	HEVertex	*theVertex,
				*theVertex1,
				*theVertex2,
				*theNewVertex;
	HEHalfEdge	*theHalfEdge1,
				*theHalfEdge1a,
				*theHalfEdge1b,
				*theHalfEdge2,
				*theHalfEdge2a,
				*theHalfEdge2b;
	HEFace		*theFace,
				*theInnerFace,
				*theOuterFace;
	HEHalfEdge	*theGoingOutEdge,
				*theGoingInEdge,
				*theHalfEdge,
				*theInnerHalfEdge,
				*theOuterHalfEdge;
	HEFace		*theNewFace;
	HEVertex	**theVertexPtr,
				*theDeadVertex;
	HEHalfEdge	**theHalfEdgePtr,
				*theDeadHalfEdge;
	HEFace		**theFacePtr,
				*theDeadFace;

	//	Ignore the identity matrix.
	if (MatrixIsIdentity(aMatrix))
		return NULL;	//	Nothing to do, but not an error.

	//	What halfspace does aMatrixDefine?
	MakeHalfspaceInequality(aMatrix, &theHalfspace);

	//	Evaluate the halfspace equation on all vertices
	//	of the provisional Dirichlet domain.
	//	Work with raw (non-normalized) positions for now.

	theCutIsNontrivial = false;

	for (	theVertex = aDirichletDomain->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		theDotProduct = VectorDotProduct(&theHalfspace, &theVertex->itsRawPosition);

		if (theDotProduct < -VERTEX_HALFSPACE_EPSILON)
		{
			theVertex->itsHalfspaceStatus = VertexInsideHalfspace;
		}
		else
		if (theDotProduct > +VERTEX_HALFSPACE_EPSILON)
		{
			theVertex->itsHalfspaceStatus = VertexOutsideHalfspace;
			theCutIsNontrivial = true;
		}
		else
		{
			theVertex->itsHalfspaceStatus = VertexOnBoundary;
		}
	}

	//	If the halfspace fails to cut aDirichletDomain,
	//	nothing needs to be done.
	if ( ! theCutIsNontrivial )
		return NULL;

	//	Wherever the slicing halfspace crosses an edge,
	//	introduce a new vertex at the cut point.
	for (	theHalfEdge1 = aDirichletDomain->itsHalfEdgeList;
			theHalfEdge1 != NULL;
			theHalfEdge1 = theHalfEdge1->itsNext)
	{
		//	Find the mate.
		theHalfEdge2 = theHalfEdge1->itsMate;

		//	Find the adjacent vertices.
		theVertex1 = theHalfEdge1->itsTip;
		theVertex2 = theHalfEdge2->itsTip;

		//	Does the edge get cut?
		//
		//	Technical note:  Consider only the case that
		//	theVertex1 lies inside the halfspace while
		//	theVertex2 lies outside it, so that we'll have
		//	a reliable orientation for the ternary cross product.
		//	The for(;;) loop will eventually consider all half edges,
		//	so all edges will get properly cut.
		if (theVertex1->itsHalfspaceStatus == VertexInsideHalfspace
		 && theVertex2->itsHalfspaceStatus == VertexOutsideHalfspace)
		{
			//	Split the pair of half edges as shown.
			//	(View this diagram in a mirror if you're orienting
			//	your faces counterclockwise rather than clockwise.)
			//
			//		vertex  <---1a---   new   <---1b---  vertex
			//		  1      ---2b---> vertex  ---2a--->   2
			//

			//	Create a new vertex and put it on the list.
			theNewVertex = (HEVertex *) GET_MEMORY(sizeof(HEVertex));
			if (theNewVertex == NULL)
				return theMemoryError;
			theNewVertex->itsNext			= aDirichletDomain->itsVertexList;
			aDirichletDomain->itsVertexList	= theNewVertex;

			//	Set the new vertex's raw position, along with itsHalfspaceStatus.
			//	We'll compute the normalized position when the Dirichlet domain
			//	is complete.
			//
			//	To be honest I'm not sure a priori what ordering of the factors
			//	will give a ternary cross product result with w > 0, but
			//	the result should vary continuously, so if we get it right
			//	for one set of inputs it should remain right for all other
			//	inputs as well.  (Yes, I know, I should give this more
			//	careful thought!)
			VectorTernaryCrossProduct(	&theHalfEdge1->itsFace->itsHalfspace,
										&theHalfEdge2->itsFace->itsHalfspace,
										&theHalfspace,
										&theNewVertex->itsRawPosition);
			theNewVertex->itsHalfspaceStatus = VertexOnBoundary;

			//	We'll set theNewVertex->itsOutboundHalfEdge in a moment,
			//	after the creating the new edges.

			//	Create two new edges and put them on the list.

			theHalfEdge1a = (HEHalfEdge *) GET_MEMORY(sizeof(HEHalfEdge));
			if (theHalfEdge1a == NULL)
				return theMemoryError;
			theHalfEdge1a->itsNext				= aDirichletDomain->itsHalfEdgeList;
			aDirichletDomain->itsHalfEdgeList	= theHalfEdge1a;

			theHalfEdge2a = (HEHalfEdge *) GET_MEMORY(sizeof(HEHalfEdge));
			if (theHalfEdge2a == NULL)
				return theMemoryError;
			theHalfEdge2a->itsNext				= aDirichletDomain->itsHalfEdgeList;
			aDirichletDomain->itsHalfEdgeList	= theHalfEdge2a;

			//	Recycle the existing pair of edges.
			//	Let them become theHalfEdge1b and theHalfEdge2b
			//	(not theHalfEdge1a and theHalfEdge2a) so that other
			//	vertices and edges that used to point to theHalfEdge1
			//	and theHalfEdge2 will remain valid.
			theHalfEdge1b = theHalfEdge1;
			theHalfEdge2b = theHalfEdge2;

			//	Set the tips.
			theHalfEdge1a->itsTip = theHalfEdge1b->itsTip;
			theHalfEdge2a->itsTip = theHalfEdge2b->itsTip;
			theHalfEdge1b->itsTip = theNewVertex;
			theHalfEdge2b->itsTip = theNewVertex;

			//	Set the mates.
			theHalfEdge1a->itsMate	= theHalfEdge2b;
			theHalfEdge2a->itsMate	= theHalfEdge1b;
			theHalfEdge1b->itsMate	= theHalfEdge2a;
			theHalfEdge2b->itsMate	= theHalfEdge1a;

			//	Set the cycles.
			theHalfEdge1a->itsCycle = theHalfEdge1b->itsCycle;
			theHalfEdge2a->itsCycle = theHalfEdge2b->itsCycle;
			theHalfEdge1b->itsCycle = theHalfEdge1a;
			theHalfEdge2b->itsCycle = theHalfEdge2a;

			//	Set the faces.
			theHalfEdge1a->itsFace = theHalfEdge1b->itsFace;
			theHalfEdge2a->itsFace = theHalfEdge2b->itsFace;

			//	The new vertex sits at the tail of both theHalfEdge1a and theHalfEdge2a.
			theNewVertex->itsOutboundHalfEdge = theHalfEdge1a;
		}
	}

	//	Wherever the slicing halfspace crosses a face,
	//	introduce a new edge along the cut.
	//	The required vertices are already in place
	//	from the previous step.
	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		//	Look for half edges where the face's cycle is about to leave
		//	the halfspace and where it's about to re-enter the halfspace.

		theGoingOutEdge	= NULL;
		theGoingInEdge	= NULL;

		theHalfEdge = theFace->itsHalfEdge;
		do
		{
			if (theHalfEdge->itsTip->itsHalfspaceStatus == VertexOnBoundary)
			{
				switch (theHalfEdge->itsCycle->itsTip->itsHalfspaceStatus)
				{
					case VertexInsideHalfspace:		theGoingInEdge  = theHalfEdge;	break;
					case VertexOnBoundary:											break;
					case VertexOutsideHalfspace:	theGoingOutEdge = theHalfEdge;	break;
				}
			}
			theHalfEdge = theHalfEdge->itsCycle;
		} while (theHalfEdge != theFace->itsHalfEdge);

		//	If the halfspace doesn't cut the face, there's nothing to be done.
		if (theGoingOutEdge	== NULL
		 || theGoingInEdge  == NULL)
			continue;

		//	Create two new half edges and one new face.
		//	The face will eventually be discarded,
		//	but install it anyhow to keep the data structure clean.

		theInnerHalfEdge = (HEHalfEdge *) GET_MEMORY(sizeof(HEHalfEdge));
		if (theInnerHalfEdge == NULL)
			return theMemoryError;
		theInnerHalfEdge->itsNext			= aDirichletDomain->itsHalfEdgeList;
		aDirichletDomain->itsHalfEdgeList	= theInnerHalfEdge;

		theOuterHalfEdge = (HEHalfEdge *) GET_MEMORY(sizeof(HEHalfEdge));
		if (theOuterHalfEdge == NULL)
			return theMemoryError;
		theOuterHalfEdge->itsNext			= aDirichletDomain->itsHalfEdgeList;
		aDirichletDomain->itsHalfEdgeList	= theOuterHalfEdge;

		theOuterFace = (HEFace *) GET_MEMORY(sizeof(HEFace));
		if (theOuterFace == NULL)
			return theMemoryError;
		theOuterFace->itsNext			= aDirichletDomain->itsFaceList;
		aDirichletDomain->itsFaceList	= theOuterFace;

		//	Recycle theFace as theInnerFace.
		theInnerFace = theFace;

		//	Set the tips.
		theInnerHalfEdge->itsTip	= theGoingInEdge->itsTip;
		theOuterHalfEdge->itsTip	= theGoingOutEdge->itsTip;

		//	Set the mates.
		theInnerHalfEdge->itsMate	= theOuterHalfEdge;
		theOuterHalfEdge->itsMate	= theInnerHalfEdge;

		//	Set the cycles.
		theInnerHalfEdge->itsCycle	= theGoingInEdge->itsCycle;
		theOuterHalfEdge->itsCycle	= theGoingOutEdge->itsCycle;
		theGoingOutEdge->itsCycle	= theInnerHalfEdge;
		theGoingInEdge->itsCycle	= theOuterHalfEdge;

		//	Set the inner face (which equals the original face).
		theInnerHalfEdge->itsFace	= theInnerFace;
		theInnerFace->itsHalfEdge	= theInnerHalfEdge;

		//	Set the outer face.
		theHalfEdge = theOuterHalfEdge;
		do
		{
			theHalfEdge->itsFace = theOuterFace;
			theHalfEdge = theHalfEdge->itsCycle;
		} while (theHalfEdge != theOuterHalfEdge);
		theOuterFace->itsHalfEdge	= theOuterHalfEdge;
	}

	//	Allocate a new face to lie on the boundary of the halfspace.
	theNewFace = (HEFace *) GET_MEMORY(sizeof(HEFace));
	if (theNewFace == NULL)
		return theMemoryError;
	theNewFace->itsNext				= aDirichletDomain->itsFaceList;
	aDirichletDomain->itsFaceList	= theNewFace;

	//	Mark for deletion all half edges and faces
	//	that are incident to a VertexOutsideHalfspace.
	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		theFace->itsDeletionFlag = false;
	}
	for (	theHalfEdge = aDirichletDomain->itsHalfEdgeList;
			theHalfEdge != NULL;
			theHalfEdge = theHalfEdge->itsNext)
	{
		if (theHalfEdge->itsTip->itsHalfspaceStatus				== VertexOutsideHalfspace
		 || theHalfEdge->itsMate->itsTip->itsHalfspaceStatus	== VertexOutsideHalfspace)
		{
			theHalfEdge->itsDeletionFlag			= true;
			theHalfEdge->itsFace->itsDeletionFlag	= true;
		}
		else
			theHalfEdge->itsDeletionFlag			= false;
	}

	//	Make sure all surviving vertices see a surviving half edge.
	for (	theVertex = aDirichletDomain->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		if (theVertex->itsHalfspaceStatus != VertexOutsideHalfspace)
		{
			while (theVertex->itsOutboundHalfEdge->itsDeletionFlag)
			{
				theVertex->itsOutboundHalfEdge
					= theVertex->itsOutboundHalfEdge->itsMate->itsCycle;
			}
		}
	}

	//	Install the new face.
	for (	theHalfEdge = aDirichletDomain->itsHalfEdgeList;
			theHalfEdge != NULL;
			theHalfEdge = theHalfEdge->itsNext)
	{
		if ( ! theHalfEdge->itsDeletionFlag
		 && theHalfEdge->itsFace->itsDeletionFlag)
		{
			theHalfEdge->itsFace	= theNewFace;
			theNewFace->itsHalfEdge	= theHalfEdge;

			while (theHalfEdge->itsCycle->itsDeletionFlag)
			{
				theHalfEdge->itsCycle = theHalfEdge->itsCycle->itsMate->itsCycle;
			}
		}
	}

	//	Set the new face's halfspace inequality and matrix.
	theNewFace->itsHalfspace	= theHalfspace;
	theNewFace->itsMatrix		= *aMatrix;

	//	Delete excluded vertices, half edges and faces.

	theVertexPtr = &aDirichletDomain->itsVertexList;
	while (*theVertexPtr != NULL)
	{
		if ((*theVertexPtr)->itsHalfspaceStatus == VertexOutsideHalfspace)
		{
			theDeadVertex	= *theVertexPtr;
			*theVertexPtr	= theDeadVertex->itsNext;
			FREE_MEMORY(theDeadVertex);
		}
		else
			theVertexPtr = &(*theVertexPtr)->itsNext;
	}

	theHalfEdgePtr = &aDirichletDomain->itsHalfEdgeList;
	while (*theHalfEdgePtr != NULL)
	{
		if ((*theHalfEdgePtr)->itsDeletionFlag)
		{
			theDeadHalfEdge	= *theHalfEdgePtr;
			*theHalfEdgePtr	= theDeadHalfEdge->itsNext;
			FREE_MEMORY(theDeadHalfEdge);
		}
		else
			theHalfEdgePtr = &(*theHalfEdgePtr)->itsNext;
	}

	theFacePtr = &aDirichletDomain->itsFaceList;
	while (*theFacePtr != NULL)
	{
		if ((*theFacePtr)->itsDeletionFlag)
		{
			theDeadFace	= *theFacePtr;
			*theFacePtr	= theDeadFace->itsNext;
			FREE_MEMORY(theDeadFace);
		}
		else
			theFacePtr = &(*theFacePtr)->itsNext;
	}

	//	Done!
	return NULL;
}


static void AssignFaceColors(DirichletDomain *aDirichletDomain)
{
	HEFace			*theFace;
	unsigned int	theCount;
	Matrix			theInverseMatrix;
	HEFace			*theMate;
	double			theColorParameter;

	//	Initialize each color index to 0xFFFFFFFF as a marker.
	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		theFace->itsColorIndex = 0xFFFFFFFF;
	}

	//	Count the face pairs as we go along.
	theCount = 0;

	//	Assign an index to each face that doesn't already have one.
	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		if (theFace->itsColorIndex == 0xFFFFFFFF)
		{
			//	Assign to theFace the next available color index.
			theFace->itsColorIndex = theCount++;

			//	If theFace has a distinct mate,
			//	assign the same index to the mate.
			MatrixGeometricInverse(&theFace->itsMatrix, &theInverseMatrix);
			for (	theMate = theFace->itsNext;
					theMate != NULL;
					theMate = theMate->itsNext)
			{
				if (MatrixEquality(&theMate->itsMatrix, &theInverseMatrix, MATE_MATRIX_EPSILON))
				{
					theMate->itsColorIndex = theFace->itsColorIndex;
					break;
				}
			}
		}
	}

	//	Now that we know how many face pairs we've got,
	//	we can convert the temporary indices to a set
	//	of evenly spaced colors.
	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		//	Convert the temporary index to a parameter in the range [0,1],
		//	with uniform spacing.
		theColorParameter = (double)theFace->itsColorIndex / (double)theCount;

		//	Interpret theColorParameter as a hue.
		HSLAtoRGBA(	&(HSLAColor){theColorParameter, 0.3, 0.5, 1.0},
					&theFace->itsColorRGBA);

		//	Interpret theColorParameter as a greyscale value.
//		theFace->itsColorGreyscale = 0.5 * (theColorParameter + 1.0);
		theFace->itsColorGreyscale = (theColorParameter + 4.0) / 5.0;
	}
}


static void ComputeFaceCenters(DirichletDomain *aDirichletDomain)
{
	HEFace			*theFace;
	unsigned int	i;

	//	Compute the center of each face, normalized to the unit 3-sphere
	//	for easy interpolation to vertices-at-infinity.

	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		//	The center sits midway between the basepoint (0,0,0,1)
		//	and its image under the face-pairing matrix.
		for (i = 0; i < 4; i++)
			theFace->itsRawCenter.v[i] = 0.5 * theFace->itsMatrix.m[3][i];
		theFace->itsRawCenter.v[3] += 0.5;

		//	Normalize to the unit 3-sphere...
		VectorNormalize(&theFace->itsRawCenter, SpaceSpherical, &theFace->itsRawCenter);
		
		//	...and also relative to the SpaceType.
		VectorNormalize(&theFace->itsRawCenter, aDirichletDomain->itsSpaceType, &theFace->itsNormalizedCenter);
	}
}


static void ComputeWallDimensions(DirichletDomain *aDirichletDomain)
{
	double		theMaxBase;
	HEFace		*theFace;
	Vector		*theFaceCenter;
	HEHalfEdge	*theHalfEdge;
	Vector		*theTail,
				*theTip;
	double		theSide0,
				theSide1,
				theSide2,
				s,
				theArea;

	
	//	Compute the dimensions of the triangular wedges comprising each face.
	theMaxBase = 0;
	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		theFaceCenter = &theFace->itsNormalizedCenter;

		theHalfEdge = theFace->itsHalfEdge;
		do
		{
			//	Advance to the next HalfEdge,
			//	but only after reading the current HalfEdge's tip,
			//	which will be the next HalfEdge's tail.
			theTail		= &theHalfEdge->itsTip->itsNormalizedPosition;
			theHalfEdge	= theHalfEdge->itsCycle;
			theTip		= &theHalfEdge->itsTip->itsNormalizedPosition;

			//	Compute the current wedge's dimensions.
			//	The computation is exact in the flat case,
			//	and serves our purposes well enough in the spherical
			//	and hyperbolic cases.
			theSide0					= VectorGeometricDistance2(theTail, theTip       );
			theSide1					= VectorGeometricDistance2(theTail, theFaceCenter);
			theSide2					= VectorGeometricDistance2(theTip,  theFaceCenter);
			s							= 0.5 * (theSide0 + theSide1 + theSide2);
			theArea						= sqrt( s * (s - theSide0) * (s - theSide1) * (s - theSide2) );	//	Heron's formula
			theHalfEdge->itsBase		= theSide0;
			theHalfEdge->itsAltitude	= 2.0 * theArea / theSide0;
			
			//	Note the largest base length.
			if (theMaxBase < theHalfEdge->itsBase)
				theMaxBase = theHalfEdge->itsBase;

		} while (theHalfEdge != theFace->itsHalfEdge);
	}
	
	//	Rescale itsBase and itsAltitude so that the largest base has length 1.
	if (theMaxBase > 0.0)
	{
		for (	theHalfEdge = aDirichletDomain->itsHalfEdgeList;
				theHalfEdge != NULL;
				theHalfEdge = theHalfEdge->itsNext)
		{
			theHalfEdge->itsBase		/= theMaxBase;
			theHalfEdge->itsAltitude	/= theMaxBase;
		}
	}
}


static ErrorText ComputeVertexFigures(
	DirichletDomain	*aDirichletDomain,
	double			aVertexFigureSize)	//	in radians of S³ (modified November 2026, version 3:  was always VERTEX_FIGURE_SIZE)
{
	ErrorText		theErrorMessage	= NULL;
	HEVertex		*theVertex;
	HEHalfEdge		*theHalfEdge;
	Vector			theTail,
					theTip,
					theComponent,
					theNormal,
					theComponentParallel,
					theComponentPendicular,
					theScaledPointA,
					theScaledPointB;
	double			theDotProduct;

	//	Compute the faces of the vertex figure(s).
	//	One face of the vertex figure(s) sits at each vertex
	//	of the fundamental polyhedron.
	//	This code relies on the fact that for each vertex,
	//	itsRawPosition has already been normalized to sit on the 3-sphere.

	//	Compute the "outer point" on each half edge.
	for (	theHalfEdge = aDirichletDomain->itsHalfEdgeList;
			theHalfEdge != NULL;
			theHalfEdge = theHalfEdge->itsNext)
	{
		theTail			= theHalfEdge->itsMate->itsTip->itsRawPosition;
		theTip			= theHalfEdge->itsTip->itsRawPosition;
		theDotProduct	= VectorDotProduct(&theTail, &theTip);
		ScalarTimesVector(theDotProduct, &theTail, &theComponent);
		VectorDifference(&theTip, &theComponent, &theNormal);
		theErrorMessage	= VectorNormalize(&theNormal, SpaceSpherical, &theNormal);
		if (theErrorMessage != NULL)
			return theErrorMessage;
		ScalarTimesVector(cos(aVertexFigureSize), &theTail,   &theComponentParallel  );
		ScalarTimesVector(sin(aVertexFigureSize), &theNormal, &theComponentPendicular);
		VectorSum(&theComponentParallel, &theComponentPendicular, &theHalfEdge->itsOuterPoint);
		theErrorMessage = VectorNormalize(	&theHalfEdge->itsOuterPoint,
											aDirichletDomain->itsSpaceType,
											&theHalfEdge->itsOuterPoint);
		if (theErrorMessage != NULL)
			return theErrorMessage;
	}

	//	Compute the center of each face of the vertex figure.
	for (	theVertex = aDirichletDomain->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		theVertex->itsCenterPoint = (Vector) {{0.0, 0.0, 0.0, 0.0}};

		theHalfEdge = theVertex->itsOutboundHalfEdge;
		do
		{
			VectorSum(	&theVertex->itsCenterPoint,
						&theHalfEdge->itsOuterPoint,
						&theVertex->itsCenterPoint);

			theHalfEdge = theHalfEdge->itsMate->itsCycle;

		} while (theHalfEdge != theVertex->itsOutboundHalfEdge);

		theErrorMessage = VectorNormalize(	&theVertex->itsCenterPoint,
											aDirichletDomain->itsSpaceType,
											&theVertex->itsCenterPoint);
		if (theErrorMessage != NULL)
			return theErrorMessage;
	}

	//	Interpolate the inner vertices between
	//	the outer vertices and the center.
	for (	theHalfEdge = aDirichletDomain->itsHalfEdgeList;
			theHalfEdge != NULL;
			theHalfEdge = theHalfEdge->itsNext)
	{
		ScalarTimesVector(	VERTEX_FIGURE_CUTOUT,
							&theHalfEdge->itsOuterPoint,
							&theScaledPointA);
		ScalarTimesVector(	1.0 - VERTEX_FIGURE_CUTOUT,
							&theHalfEdge->itsMate->itsTip->itsCenterPoint,
							&theScaledPointB);
		VectorSum(&theScaledPointA, &theScaledPointB, &theHalfEdge->itsInnerPoint);
		theErrorMessage = VectorNormalize(	&theHalfEdge->itsInnerPoint,
											aDirichletDomain->itsSpaceType,
											&theHalfEdge->itsInnerPoint);
		if (theErrorMessage != NULL)
			return theErrorMessage;
	}

	return NULL;
}


//	Added November 2026 (version 3):  vertex figures of adjustable size.
//
//	ComputeVertexFigures() puts the corners of the vertex figure at a vertex
//	at angular distance aVertexFigureSize along each edge (measured on the 3-sphere
//	that holds the vertices' raw positions).  The figures at the two ends of an edge
//	stay apart as long as that distance is less than half the edge.
//	VertexFigureScaleLimit() allows up to 45% of the shortest edge.

double VertexFigureScaleLimit(
	DirichletDomain	*aDirichletDomain)
{
	HEHalfEdge	*theHalfEdge;
	Vector		theTail,
				theTip;
	double		theDotProduct,
				theAngle,
				theShortestEdge	= PI;

	if (aDirichletDomain == NULL)
		return 1.0;

	for (	theHalfEdge = aDirichletDomain->itsHalfEdgeList;
			theHalfEdge != NULL;
			theHalfEdge = theHalfEdge->itsNext)
	{
		theTail			= theHalfEdge->itsMate->itsTip->itsRawPosition;
		theTip			= theHalfEdge->itsTip->itsRawPosition;
		theDotProduct	= VectorDotProduct(&theTail, &theTip);
		if (theDotProduct >  1.0)
			theDotProduct =  1.0;
		if (theDotProduct < -1.0)
			theDotProduct = -1.0;
		theAngle = acos(theDotProduct);
		if (theAngle < theShortestEdge)
			theShortestEdge = theAngle;
	}

	return 0.45 * theShortestEdge / VERTEX_FIGURE_SIZE;
}

ErrorText RescaleVertexFigures(
	DirichletDomain	*aDirichletDomain,
	double			aScale)	//	relative to Weeks' VERTEX_FIGURE_SIZE
{
	if (aDirichletDomain == NULL)
		return NULL;

	return ComputeVertexFigures(aDirichletDomain, aScale * VERTEX_FIGURE_SIZE);
}


//	Added November 2026 (version 3):  the matrices that pair the faces
//	of the Dirichlet domain, for the telescope build.  The caller must free
//	the list with FreeMatrixList().
MatrixList *GetDirichletDomainFacePairings(
	DirichletDomain	*aDirichletDomain)
{
	HEFace			*theFace;
	unsigned int	theNumFaces;
	MatrixList		*theList;

	if (aDirichletDomain == NULL)
		return NULL;

	theNumFaces = 0;
	for (theFace = aDirichletDomain->itsFaceList; theFace != NULL; theFace = theFace->itsNext)
		theNumFaces++;
	if (theNumFaces == 0)
		return NULL;

	theList = AllocateMatrixList(theNumFaces);
	if (theList == NULL)
		return NULL;

	theNumFaces = 0;
	for (theFace = aDirichletDomain->itsFaceList; theFace != NULL; theFace = theFace->itsNext)
		theList->itsMatrices[theNumFaces++] = theFace->itsMatrix;

	return theList;
}

unsigned int GetDirichletDomainFaces(
	DirichletDomain	*aDirichletDomain,
	unsigned int	aMaxNumFaces,		//	how many the arrays have room for
	Vector			someHalfspaces[],	//	output, may be NULL:  inside the domain ax + by + cz + dw ≤ 0
	Matrix			someMatrices[])		//	output, may be NULL:  each takes the domain to its neighbor across the face
{
	//	Added December 2026 (version 6.3.13), for the synthetic deep field:  the faces' half-spaces,
	//	and the matrices that GetDirichletDomainFacePairings() returns, in the same order.
	//	Returns the number of faces, 0 for a 3-sphere, whatever the arrays' room.
	HEFace			*theFace;
	unsigned int	theNumFaces;

	theNumFaces = 0;
	if (aDirichletDomain != NULL)
	{
		for (theFace = aDirichletDomain->itsFaceList; theFace != NULL; theFace = theFace->itsNext)
		{
			if (theNumFaces < aMaxNumFaces)
			{
				if (someHalfspaces != NULL)
					someHalfspaces[theNumFaces]	= theFace->itsHalfspace;
				if (someMatrices != NULL)
					someMatrices[theNumFaces]	= theFace->itsMatrix;
			}
			theNumFaces++;
		}
	}

	return theNumFaces;
}

unsigned int GetDirichletDomainFaceHues(
	DirichletDomain	*aDirichletDomain,
	unsigned int	aMaxNumFaces,	//	how many the array has room for
	double			someHues[],		//	output:  0 = red, 1/3 = green, 2/3 = blue
	bool			someMirrors[])	//	output:  is the face its own partner, a mirror?
{
	//	Added December 2026 (version 6.3.14), for the maps:  the hues that AssignFaceColors() gave the
	//	faces, in the order of GetDirichletDomainFaces().  The two faces of a pair have the same one.
	//	Returns the number of faces, 0 for a 3-sphere, whatever the arrays' room.
	HEFace			*theFace,
					*theMate;
	unsigned int	theNumFaces,
					theNumColors;

	if (aDirichletDomain == NULL)
		return 0;

	theNumColors = 0;
	for (theFace = aDirichletDomain->itsFaceList; theFace != NULL; theFace = theFace->itsNext)
		if (theNumColors <= theFace->itsColorIndex)
			theNumColors = theFace->itsColorIndex + 1;

	theNumFaces = 0;
	for (theFace = aDirichletDomain->itsFaceList; theFace != NULL; theFace = theFace->itsNext)
	{
		if (theNumFaces < aMaxNumFaces)
		{
			someHues[theNumFaces]		= (double) theFace->itsColorIndex / (double) theNumColors;
			someMirrors[theNumFaces]	= (theFace->itsMatrix.itsParity == ImageNegative);
			for (theMate = aDirichletDomain->itsFaceList; theMate != NULL; theMate = theMate->itsNext)
				if (theMate != theFace && theMate->itsColorIndex == theFace->itsColorIndex)
					someMirrors[theNumFaces] = false;
		}
		theNumFaces++;
	}

	return theNumFaces;
}

static void ComputeOutradius(
	DirichletDomain	*aDirichletDomain)
{
	double		theOutradius;
	HEVertex	*theVertex;
	double		theDistance;
	
	GEOMETRY_GAMES_ASSERT(aDirichletDomain != NULL, "expected non-NULL Dirichlet domain");

	theOutradius = 0.0;
	
	for (	theVertex = aDirichletDomain->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		theDistance = VectorGeometricDistance(&theVertex->itsNormalizedPosition);
		
		if (theOutradius < theDistance)
			theOutradius = theDistance;
	}
	
	aDirichletDomain->itsOutradius = theOutradius;
}


double DirichletDomainOutradius(
	DirichletDomain	*aDirichletDomain)
{
	if (aDirichletDomain != NULL)
		return aDirichletDomain->itsOutradius;
	else	//	space is 3-sphere or projective 3-space
		return PI;
}


void StayInDirichletDomain(
	DirichletDomain	*aDirichletDomain,	//	input
	Matrix			*aPlacement)		//	input and output
{
	HEFace			*theFace;
	double			theFaceValue;
	Matrix			theRestoringMatrix;
	unsigned int	i;

	if (aDirichletDomain == NULL)	//	occurs for the 3-sphere and projective 3-space
		return;

	//	The object described by aPlacement is typically
	//	the user him/herself, but may also be the centerpiece
	//	(or anything else, for that matter).

	//	If the object strays out of the Dirichlet domain,
	//	use a face-pairing matrix to bring it back in.
	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		//	Evaluate the halfspace equation on the image of the basepoint (0,0,0,1)
		//	under the action of aPlacement.
		theFaceValue = 0;
		for (i = 0; i < 4; i++)
			theFaceValue += theFace->itsHalfspace.v[i] * aPlacement->m[3][i];

		//	The value we just computed will be positive
		//	iff the user has gone past the given face plane.
		if (theFaceValue > RESTORING_EPSILON)
		{
			//	Apply the inverse of the face-pairing matrix
			//	to bring the user back closer to the origin.
			MatrixGeometricInverse(&theFace->itsMatrix, &theRestoringMatrix);
			MatrixProduct(aPlacement, &theRestoringMatrix, aPlacement);
		}
	}
}


//	Added December 2026 (version 6.1):  the cells of a honeycomb, a piece at a time,
//	so that ConstructHoneycomb() can use all the cores.
#define HONEYCOMB_CELLS_PER_TASK	0x4000

typedef struct
{
	MatrixList	*itsHolonomyGroup;
	Honeycomb	*itsHoneycomb;
} HoneycombCellsJob;

static void HoneycombCellsTask(
	void			*aJob,
	unsigned int	aTask)
{
	HoneycombCellsJob	*theJob			= (HoneycombCellsJob *) aJob;
	unsigned int		theStart		= aTask * HONEYCOMB_CELLS_PER_TASK,
						theEnd			= theStart + HONEYCOMB_CELLS_PER_TASK,
						i;
	Vector				theBasepoint	= {{0.0, 0.0, 0.0, 1.0}};

	if (theEnd > theJob->itsHolonomyGroup->itsNumMatrices)
		theEnd = theJob->itsHolonomyGroup->itsNumMatrices;

	for (i = theStart; i < theEnd; i++)
	{
		//	Set the matrix.
		theJob->itsHoneycomb->itsCells[i].itsMatrix = theJob->itsHolonomyGroup->itsMatrices[i];

		//	Compute the image of the basepoint (0,0,0,1).
		VectorTimesMatrix(	&theBasepoint,
							&theJob->itsHolonomyGroup->itsMatrices[i],
							&theJob->itsHoneycomb->itsCells[i].itsCellCenterInWorldSpace);

		//	Added November 2026 (version 5):  the tile's choice of scattered objects.
		theJob->itsHoneycomb->itsCells[i].itsScatterSeed = TileScatterSeed(&theJob->itsHolonomyGroup->itsMatrices[i]);

		//	Added December 2026 (version 6.3.5):  in no sort yet (see CullAndSortVisibleCells()).
		theJob->itsHoneycomb->itsCells[i].itsOrderRank	= 0;
		theJob->itsHoneycomb->itsCells[i].itsOrderRound	= 0;
	}
}

ErrorText ConstructHoneycomb(
	MatrixList		*aHolonomyGroup,	//	input
	DirichletDomain	*aDirichletDomain,	//	input
	Honeycomb		**aHoneycomb)		//	output
{
	ErrorText			theErrorMessage	= NULL;
	unsigned int		theNumVertices;
	HEVertex			*theVertex;
	HoneycombCellsJob	theCellsJob;	//	added December 2026 (version 6.1)

	if (aHolonomyGroup == NULL)
		return u"ConstructHoneycomb() received a NULL holonomy group.";

	if (*aHoneycomb != NULL)
		return u"ConstructHoneycomb() received a non-NULL output location.";

	//	Special case:  Allow a NULL Dirichlet domain,
	//	which occurs for the 3-sphere.  We'll need
	//	the 3-sphere to display Clifford parallels.
	//	(Confession:  This is a hack.  I hope it causes no trouble.)
//	if (aDirichletDomain == NULL)
//		return u"ConstructHoneycomb() received a NULL Dirichlet domain.";

	//	Count the Dirichlet domain's vertices.
	theNumVertices = 0;
	if (aDirichletDomain != NULL)
	{
		for (	theVertex = aDirichletDomain->itsVertexList;
				theVertex != NULL;
				theVertex = theVertex->itsNext)
		{
			theNumVertices++;
		}
	}

	//	Allocate memory for the honeycomb.
	*aHoneycomb = AllocateHoneycomb(aHolonomyGroup->itsNumMatrices, theNumVertices);
	if (*aHoneycomb == NULL)
	{
		theErrorMessage = u"Couldn't get memory for aHoneycomb in ConstructHoneycomb().";
		goto CleanUpConstructHoneycomb;
	}

	//	For each cell...
	//	(Modified December 2026, version 6.1:  on all the cores, 16,384 cells at a time;
	//	see HoneycombCellsTask().  Progress is reported as before.)
	theCellsJob.itsHolonomyGroup	= aHolonomyGroup;
	theCellsJob.itsHoneycomb		= *aHoneycomb;
	if ( ! ParallelForReportingProgress(&theCellsJob, HoneycombCellsTask,
			(aHolonomyGroup->itsNumMatrices + HONEYCOMB_CELLS_PER_TASK - 1) / HONEYCOMB_CELLS_PER_TASK,
			ProgressPhaseHoneycomb, aHolonomyGroup->itsNumMatrices) )
	{
		theErrorMessage = BUILD_CANCELLED;
		goto CleanUpConstructHoneycomb;
	}

CleanUpConstructHoneycomb:

	//	The present code flags an error only when *aHoneycomb == NULL,
	//	but let's include clean-up code anyhow, for future robustness.
	if (theErrorMessage != NULL)
		FreeHoneycomb(aHoneycomb);

	return theErrorMessage;
}


static Honeycomb *AllocateHoneycomb(
	unsigned int	aNumCells,
	unsigned int	aNumVertices)
{
	Honeycomb		*theHoneycomb	= NULL;
	unsigned int	i;

	if ( aNumCells   > 0xFFFFFFFF / sizeof(Honeycell)	//	for safety
	 || aNumVertices > 0xFFFFFFFF / sizeof(Vector))
		goto CleanUpAllocateHoneycomb;

	theHoneycomb = (Honeycomb *) GET_MEMORY(sizeof(Honeycomb));
	if (theHoneycomb != NULL)
	{
		//	For safe error handling, immediately set all pointers to NULL.
		theHoneycomb->itsCells			= NULL;
		theHoneycomb->itsVisibleCells	= NULL;
		theHoneycomb->itsFillRandomReady	= false;	//	added December 2026 (version 6.1)
		theHoneycomb->itsFillEvenReady		= false;
		theHoneycomb->itsFillSignature		= 0;
		for (i = 0; i < MAX_FILL_GROUPS; i++)
			theHoneycomb->itsFillGroupEven[i] = NULL;
		for (i = 0; i < MAX_THINNING_ROWS; i++)
			theHoneycomb->itsFillCounts[i] = NULL;	//	added December 2026 (version 6.3)
		theHoneycomb->itsOrderRound		= 0;	//	added December 2026 (version 6.3.5)
		theHoneycomb->itsDeSitterOrder	= NULL;
	}
	else
		goto CleanUpAllocateHoneycomb;

	theHoneycomb->itsNumCells	= aNumCells;
	theHoneycomb->itsCells		= (Honeycell *) GET_MEMORY(aNumCells * sizeof(Honeycell));
	if (theHoneycomb->itsCells == NULL)	//	added November 2026 (version 6)
		goto CleanUpAllocateHoneycomb;

	//	Allocate itsVisibleCells and initialize to an empty array.
	//	For simplicity allocate the maximal buffer size, even though
	//	we will never use all of it.
	theHoneycomb->itsNumVisibleCells			= 0;
	theHoneycomb->itsNumVisiblePlainCells		= 0;
	theHoneycomb->itsNumVisibleReflectedCells	= 0;
	theHoneycomb->itsVisibleCells				= (Honeycell **) GET_MEMORY(aNumCells * sizeof(Honeycell *));
	if (theHoneycomb->itsVisibleCells != NULL)
	{
		for (i = 0; i < aNumCells; i++)
			theHoneycomb->itsVisibleCells[i] = NULL;
	}
	else
		goto CleanUpAllocateHoneycomb;

	//	Success
	return theHoneycomb;

CleanUpAllocateHoneycomb:

	//	We reach this point iff some memory allocation call failed.
	//	Free whatever memory may have been allocated.
	//	Other pointers should all be NULL.
	FreeHoneycomb(&theHoneycomb);
	
	//	Failure
	return NULL;
}


void FreeHoneycomb(Honeycomb **aHoneycomb)
{
	unsigned int	i;

	if (aHoneycomb != NULL
	 && *aHoneycomb != NULL)
	{
		FREE_MEMORY_SAFELY((*aHoneycomb)->itsCells);
		FREE_MEMORY_SAFELY((*aHoneycomb)->itsVisibleCells);
		for (i = 0; i < MAX_FILL_GROUPS; i++)	//	added December 2026 (version 6.1)
			FREE_MEMORY_SAFELY((*aHoneycomb)->itsFillGroupEven[i]);
		for (i = 0; i < MAX_THINNING_ROWS; i++)
			FREE_MEMORY_SAFELY((*aHoneycomb)->itsFillCounts[i]);	//	added December 2026 (version 6.3)
		FreeDeSitterOrder(&(*aHoneycomb)->itsDeSitterOrder);	//	added December 2026 (version 6.3.5)
		FREE_MEMORY_SAFELY(*aHoneycomb);
	}
}


//	Added November 2026 (version 6):  the deep tiling, the full tiling followed by a horn's tiles.

static double CellTranslationDistance(
	const Honeycell	*aCell)
{
	//	As TranslationDistance() in CurvedSpacesTiling.c.
	const Matrix	*m = &aCell->itsMatrix;

	if (m->m[3][3] <  1.0)
		return SafeAcos(m->m[3][3]);
	if (m->m[3][3] == 1.0)
		return sqrt(m->m[3][0]*m->m[3][0] + m->m[3][1]*m->m[3][1] + m->m[3][2]*m->m[3][2]);
	return SafeAcosh(m->m[3][3]);
}

ErrorText MergeHoneycombs(
	Honeycomb		*aFirst,			//	input:  the full tiling, sorted by translation distance
	const uint64_t	*aFirstOwnership,	//	input:  its vertex ownership, or NULL
	Honeycomb		*aSecond,			//	input:  tiles beyond it (translation distance more than
										//		the full tiling's radius less HORN_DUPLICATE_BAND), sorted
	const uint64_t	*aSecondOwnership,	//	input:  their vertex ownership, or NULL
	Honeycomb		**aMerged,			//	output:  aFirst's cells, then aSecond's that aFirst lacks
	uint64_t		**aMergedOwnership)	//	output:  NULL if both ownerships are NULL
{
	//	The two honeycombs come from two searches, which may compute a tile at the
	//	full tiling's edge with slightly different translation distances, so a tile
	//	within HORN_DUPLICATE_BAND of the edge may be in both;  it is kept once.
	//	The result stays sorted by translation distance, as CullAndSortVisibleCells() needs.
	//	A NULL ownership means that each tile draws the objects at all its vertices.
	ErrorText		theErrorMessage	= NULL;
	bool			*theDuplicates	= NULL;
	double			theFirstEdge,
					theDistance,
					theScale;
	unsigned int	theNumKept,
					i,
					j,
					k;

	*aMerged			= NULL;
	*aMergedOwnership	= NULL;

	if (aFirst == NULL || aSecond == NULL)
		return u"MergeHoneycombs() received a NULL honeycomb.";

	theDuplicates = (bool *) GET_MEMORY((aSecond->itsNumCells > 0 ? aSecond->itsNumCells : 1) * sizeof(bool));
	if (theDuplicates == NULL)
		return u"Couldn't get memory to merge the tilings.";

	theFirstEdge	= (aFirst->itsNumCells > 0 ? CellTranslationDistance(&aFirst->itsCells[aFirst->itsNumCells - 1]) : 0.0);
	theNumKept		= 0;
	for (i = 0; i < aSecond->itsNumCells; i++)
	{
		theDuplicates[i] = false;
		theDistance = CellTranslationDistance(&aSecond->itsCells[i]);
		if (theDistance <= theFirstEdge + HORN_DUPLICATE_BAND)
		{
			theScale = fmax(1.0, fabs(aSecond->itsCells[i].itsMatrix.m[3][3]));
			if (aSecond->itsCells[i].itsMatrix.m[3][3] == 1.0)
				theScale = 1.0 + theDistance;
			for (j = aFirst->itsNumCells; j-- > 0; )
			{
				if (CellTranslationDistance(&aFirst->itsCells[j]) < theDistance - HORN_DUPLICATE_BAND)
					break;
				if (MatrixEquality(&aFirst->itsCells[j].itsMatrix, &aSecond->itsCells[i].itsMatrix, 1.0e-5 * theScale))
				{
					theDuplicates[i] = true;
					break;
				}
			}
		}
		if ( ! theDuplicates[i] )
			theNumKept++;
	}

	if (aFirst->itsNumCells > MAX_HONEYCOMB_CELLS - theNumKept)
	{
		theErrorMessage = u"The deep tiling would need more tiles than the program allows.";
		goto CleanUpMergeHoneycombs;
	}

	*aMerged = AllocateHoneycomb(aFirst->itsNumCells + theNumKept, 0);
	if (*aMerged == NULL)
	{
		theErrorMessage = u"Couldn't get memory to merge the tilings.";
		goto CleanUpMergeHoneycombs;
	}
	if (aFirst->itsNumCells > 0)
		memcpy((*aMerged)->itsCells, aFirst->itsCells, aFirst->itsNumCells * sizeof(Honeycell));
	for (i = 0, k = aFirst->itsNumCells; i < aSecond->itsNumCells; i++)
		if ( ! theDuplicates[i] )
			(*aMerged)->itsCells[k++] = aSecond->itsCells[i];
	//	Added December 2026 (version 6.3.5):  the merged tiling's cells in no sort yet (see CullAndSortVisibleCells()).
	for (k = 0; k < (*aMerged)->itsNumCells; k++)
	{
		(*aMerged)->itsCells[k].itsOrderRank	= 0;
		(*aMerged)->itsCells[k].itsOrderRound	= 0;
	}
	//	Added December 2026 (version 6.1):  the cells keep their fill numbers, if both had them
	//	(see RefreshTileFill()).  The rows' own groups' even numbers get computed again when needed.
	(*aMerged)->itsFillRandomReady	= (aFirst->itsFillRandomReady && aSecond->itsFillRandomReady);
	(*aMerged)->itsFillEvenReady	= (aFirst->itsFillEvenReady   && aSecond->itsFillEvenReady);

	if (aFirstOwnership != NULL || aSecondOwnership != NULL)
	{
		*aMergedOwnership = (uint64_t *) GET_MEMORY((*aMerged)->itsNumCells * sizeof(uint64_t));
		if (*aMergedOwnership == NULL)
		{
			theErrorMessage = u"Couldn't get memory to merge the tilings.";
			goto CleanUpMergeHoneycombs;
		}
		for (i = 0; i < aFirst->itsNumCells; i++)
			(*aMergedOwnership)[i] = (aFirstOwnership != NULL ? aFirstOwnership[i] : ~(uint64_t)0);
		for (i = 0, k = aFirst->itsNumCells; i < aSecond->itsNumCells; i++)
			if ( ! theDuplicates[i] )
				(*aMergedOwnership)[k++] = (aSecondOwnership != NULL ? aSecondOwnership[i] : ~(uint64_t)0);
	}

CleanUpMergeHoneycombs:

	FREE_MEMORY_SAFELY(theDuplicates);
	if (theErrorMessage != NULL)
	{
		FreeHoneycomb(aMerged);
		FREE_MEMORY_SAFELY(*aMergedOwnership);
	}

	return theErrorMessage;
}


void MakeDirichletMesh(
	DirichletDomain	*aDirichletDomain,				//	input
	double			aCurrentAperture,				//	input
	bool			aShowColorCoding,				//	input
	unsigned int	*aNumMeshVertices,				//	output
	double			(**someMeshVertexPositions)[4],	//	output
	double			(**someMeshVertexTexCoords)[3],	//	output
	double			(**someMeshVertexColors)[4],	//	output;	pre-multiplied (αR, αG, αB, α)
	unsigned int	*aNumMeshFacets,				//	output
	unsigned int	(**someMeshFacets)[3])			//	output
{
	HEFace			*theFace;
	HEHalfEdge		*theHalfEdge;
	unsigned int	theFaceOrder;
	double			theTextureMultiple,
					(*thePosition)[4],
					(*theTexCoords)[3],
					(*theColor)[4];					//	pre-multiplied (αR, αG, αB, α)
	unsigned int	theMeshVertexIndex,
					(*theMeshFace)[3];
	double			theDirichletDomainFaceColor[4];	//	pre-multiplied (αR, αG, αB, α)
	Vector			*theFaceCenter;		//	normalized to the SpaceType
	bool			theParity;
	Vector			*theNearOuterVertex,//	normalized to the SpaceType
					theNearInnerVertex,	//	normalized to the SpaceType
					*theFarOuterVertex,	//	normalized to the SpaceType
					theFarInnerVertex;	//	normalized to the SpaceType
	double			theBaseTex,
					theAltitudeTex;

	GEOMETRY_GAMES_ASSERT(
			aDirichletDomain		!= NULL
		 && aNumMeshVertices		!= NULL
		 && aNumMeshFacets			!= NULL
		 && someMeshVertexPositions	!= NULL
		 && someMeshVertexTexCoords	!= NULL
		 && someMeshVertexColors	!= NULL
		 && someMeshFacets			!= NULL,
		"Output pointers must not be NULL");
	GEOMETRY_GAMES_ASSERT(
			*aNumMeshVertices			== 0
		 && *aNumMeshFacets				== 0
		 && *someMeshVertexPositions	== NULL
		 && *someMeshVertexTexCoords	== NULL
		 && *someMeshVertexColors		== NULL
		 && *someMeshFacets				== NULL,
		"Output pointers must point to NULL arrays");

	//	Create a mesh for a Dirichlet polyhedron with windows cut in its faces.
	//	Each face will be a polygonal annulus.
	//
	//		Note:
	//		Less vertex sharing is possible than you might at first think,
	//		because even when vertices belonging to adjacent facets
	//		share the same position in space, they typically have
	//		different texture coordinates.  Moreover, if we think
	//		of each polygonal annulus as the union of n quads,
	//		then not even consecutive quads can share vertices,
	//		because their required texture coordinates differ.
	//		(If an underlying face of the Dirichlet domain is regular,
	//		then texture coordinates may be assigned in such a way
	//		that consecutive quads may share vertices, but if
	//		an underlying face isn't regular, then that trick doesn't work.)
	//

	//	Each n-sided face contributes an annular region,
	//	realized as n trapezoids, each with 4 vertices and 2 facets.
	//	Count the mesh's total number of vertices and total number of facets.
	
	*aNumMeshVertices	= 0;
	*aNumMeshFacets		= 0;
	
	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		//	Compute the face order n.
		theFaceOrder = 0;
		theHalfEdge = theFace->itsHalfEdge;
		do
		{
			theFaceOrder++;							//	count this edge
			theHalfEdge	= theHalfEdge->itsCycle;	//	move on to the next edge
		} while (theHalfEdge != theFace->itsHalfEdge);
	
		//	Increment the counts.
		*aNumMeshVertices	+= 4 * theFaceOrder;
		*aNumMeshFacets		+= 2 * theFaceOrder;
	}
	
	//	Allocate the arrays.  The caller will take responsibility
	//	for calling FreeDirichletMesh() to free these arrays
	//	when they're no longer needed.
	//
	*someMeshVertexPositions	= (double (*)[4]) GET_MEMORY( (*aNumMeshVertices) * sizeof(double [4]) );
	*someMeshVertexTexCoords	= (double (*)[3]) GET_MEMORY( (*aNumMeshVertices) * sizeof(double [3]) );
	*someMeshVertexColors		= (double (*)[4]) GET_MEMORY( (*aNumMeshVertices) * sizeof(double [4]) );
	*someMeshFacets				= (unsigned int (*)[3]) GET_MEMORY( (*aNumMeshFacets) * sizeof(unsigned int [3]) );

	theTextureMultiple = (aShowColorCoding ? FACE_TEXTURE_MULTIPLE_PLAIN : FACE_TEXTURE_MULTIPLE_WOOD);

	//	Keep running pointers to the current vertex's attributes...
	thePosition		= *someMeshVertexPositions;
	theTexCoords	= *someMeshVertexTexCoords;
	theColor		= *someMeshVertexColors;
	
	//	... and also keep track of its index in the array.
	theMeshVertexIndex = 0;

	//	Keep a running pointer to the current entry in the index buffer.
	theMeshFace = *someMeshFacets;

	//	Process each of the Dirichlet domain's faces in turn.
	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		if (aShowColorCoding)
		{
			//	itsColorRGBA is already alpha-premultiplied
			theDirichletDomainFaceColor[0] = theFace->itsColorRGBA.r;
			theDirichletDomainFaceColor[1] = theFace->itsColorRGBA.g;
			theDirichletDomainFaceColor[2] = theFace->itsColorRGBA.b;
			theDirichletDomainFaceColor[3] = theFace->itsColorRGBA.a;
		}
		else
		{
			//	If the alpha component were less than 1.0,
			//	we'd need to premultiply the RGB components by it.
			theDirichletDomainFaceColor[0] = theFace->itsColorGreyscale;
			theDirichletDomainFaceColor[1] = theFace->itsColorGreyscale;
			theDirichletDomainFaceColor[2] = theFace->itsColorGreyscale;
			theDirichletDomainFaceColor[3] = 1.0;
		}

		theFaceCenter = &theFace->itsNormalizedCenter;

		//	After opening a window in the center of an n-sided face,
		//	an annulus-like shape remains, which we triangulate
		//	as n trapezoids, each with 4 vertices and 2 faces.
		//
		//		An earlier version of this algorithm, archived
		//		in the file "2n+2 vertices per Dirichlet face.c",
		//		used only 2n+2 vertices for the whole annulus,
		//		but got the texturing right only for regular faces,
		//		not irregular ones.  Furthermore it wasn't much faster.
		//

		//	Let the tangential texture coordinate run alternately
		//	forwards and backwards, so the texture coordinates will
		//	match up whenever possible.
		theParity = false;

		theHalfEdge = theFace->itsHalfEdge;
		do
		{
			//	Use outer vertices and face centers normalized to the SpaceType.
			//
			//		Note:  This won't work if we later support vertices-at-infinity.
			//		For vertices-at-infinity, we'd have to use raw positions.
			//		For now let's stick with normalized vectors
			//		to facilitate texturing.  See details below.
			//

			theNearOuterVertex = &theHalfEdge->itsTip->itsNormalizedPosition;
			VectorInterpolate(	theFaceCenter,
								theNearOuterVertex,
								aCurrentAperture,
								&theNearInnerVertex);
			(void) VectorNormalize(&theNearInnerVertex, aDirichletDomain->itsSpaceType, &theNearInnerVertex);

			theFarOuterVertex = &theHalfEdge->itsCycle->itsTip->itsNormalizedPosition;
			VectorInterpolate(	theFaceCenter,
								theFarOuterVertex,
								aCurrentAperture,
								&theFarInnerVertex);
			(void) VectorNormalize(&theFarInnerVertex, aDirichletDomain->itsSpaceType, &theFarInnerVertex);

			//	Convert the triangle's dimensions from physical units
			//	to texture coordinate units.
			theBaseTex		= theTextureMultiple * theHalfEdge->itsCycle->itsBase;
			theAltitudeTex	= theTextureMultiple * theHalfEdge->itsCycle->itsAltitude;
			
			//	Get the proportions for the texturing exactly right
			//	in the flat, regular case and approximately right otherwise.
			//
			//		Note.  Perspectively correct texture mapping
			//		is a real challenge in curved spaces.
			//		In the flat case, we're mapping a trapezoidal portion
			//		of a Dirichlet domain face onto a trapezoidal region
			//		in the texture, and we're guaranteed success just so
			//		we make sure the two trapezoids have the same shape
			//		(otherwise the final texturing will kink along the trapezoid's
			//		diagonal, where it splits into two triangles).
			//		In the spherical and hyperbolic cases, however,
			//		some residual distortion seems inevitable.
			//		Vertices-at-infinity would further complicate matters.
			//

			//	near inner vertex
			
			(*thePosition)[0] = theNearInnerVertex.v[0];
			(*thePosition)[1] = theNearInnerVertex.v[1];
			(*thePosition)[2] = theNearInnerVertex.v[2];
			(*thePosition)[3] = theNearInnerVertex.v[3];
			thePosition++;
			
			(*theTexCoords)[0] = ( theBaseTex * ( theParity ? 0.5 - 0.5*aCurrentAperture : 0.5 + 0.5*aCurrentAperture ) );
			(*theTexCoords)[1] = ( theAltitudeTex * (1.0 - aCurrentAperture) );
			(*theTexCoords)[2] = 0.0;	//	unused for non-cubemap texture
			theTexCoords++;
			
			(*theColor)[0] = theDirichletDomainFaceColor[0];
			(*theColor)[1] = theDirichletDomainFaceColor[1];
			(*theColor)[2] = theDirichletDomainFaceColor[2];
			(*theColor)[3] = theDirichletDomainFaceColor[3];
			theColor++;

			//	far inner vertex

			(*thePosition)[0] = theFarInnerVertex.v[0];
			(*thePosition)[1] = theFarInnerVertex.v[1];
			(*thePosition)[2] = theFarInnerVertex.v[2];
			(*thePosition)[3] = theFarInnerVertex.v[3];
			thePosition++;
			
			(*theTexCoords)[0] = ( theBaseTex * ( theParity ? 0.5 + 0.5*aCurrentAperture : 0.5 - 0.5*aCurrentAperture ) );
			(*theTexCoords)[1] = ( theAltitudeTex * (1.0 - aCurrentAperture) );
			(*theTexCoords)[2] = 0.0;	//	unused for non-cubemap texture
			theTexCoords++;
			
			(*theColor)[0] = theDirichletDomainFaceColor[0];
			(*theColor)[1] = theDirichletDomainFaceColor[1];
			(*theColor)[2] = theDirichletDomainFaceColor[2];
			(*theColor)[3] = theDirichletDomainFaceColor[3];
			theColor++;

			//	near outer vertex

			(*thePosition)[0] = theNearOuterVertex->v[0];
			(*thePosition)[1] = theNearOuterVertex->v[1];
			(*thePosition)[2] = theNearOuterVertex->v[2];
			(*thePosition)[3] = theNearOuterVertex->v[3];
			thePosition++;
			
			(*theTexCoords)[0] = ( theBaseTex * ( theParity ? 0.0 : 1.0 ) );
			(*theTexCoords)[1] = 0.0;
			(*theTexCoords)[2] = 0.0;	//	unused for non-cubemap texture
			theTexCoords++;
			
			(*theColor)[0] = theDirichletDomainFaceColor[0];
			(*theColor)[1] = theDirichletDomainFaceColor[1];
			(*theColor)[2] = theDirichletDomainFaceColor[2];
			(*theColor)[3] = theDirichletDomainFaceColor[3];
			theColor++;

			//	far outer vertex

			(*thePosition)[0] = theFarOuterVertex->v[0];
			(*thePosition)[1] = theFarOuterVertex->v[1];
			(*thePosition)[2] = theFarOuterVertex->v[2];
			(*thePosition)[3] = theFarOuterVertex->v[3];
			thePosition++;
			
			(*theTexCoords)[0] = ( theBaseTex * ( theParity ? 1.0 : 0.0 ) );
			(*theTexCoords)[1] = 0.0;
			(*theTexCoords)[2] = 0.0;	//	unused for non-cubemap texture
			theTexCoords++;
			
			(*theColor)[0] = theDirichletDomainFaceColor[0];
			(*theColor)[1] = theDirichletDomainFaceColor[1];
			(*theColor)[2] = theDirichletDomainFaceColor[2];
			(*theColor)[3] = theDirichletDomainFaceColor[3];
			theColor++;
			
			//	Create a pair of triangles.
			//
			//		If the model and view matrices are both orientation-preserving
			//		(or both orientation-reversing) these two mesh faces will have
			//		clockwise winding number when viewed from inside the Dirichlet domain.
			//

			(*theMeshFace)[0] = theMeshVertexIndex + 0;
			(*theMeshFace)[1] = theMeshVertexIndex + 1;
			(*theMeshFace)[2] = theMeshVertexIndex + 2;
			theMeshFace++;

			(*theMeshFace)[0] = theMeshVertexIndex + 2;
			(*theMeshFace)[1] = theMeshVertexIndex + 1;
			(*theMeshFace)[2] = theMeshVertexIndex + 3;
			theMeshFace++;
		
			//	Advance theMeshVertexIndex.
			theMeshVertexIndex += 4;
		
			//	Let the tangential texture coordinate
			//	run the other way next time.
			theParity = ! theParity;
		
			//	Move on to the next HalfEdge.
			theHalfEdge	= theHalfEdge->itsCycle;

		} while (theHalfEdge != theFace->itsHalfEdge);
	}
	
	//	Did we write the correct number of entries into each of the arrays?
	GEOMETRY_GAMES_ASSERT(
		thePosition  - (*someMeshVertexPositions) == *aNumMeshVertices,
		"Wrong number of elements written into someMeshVertexPositions in MakeDirichletMesh()");
	GEOMETRY_GAMES_ASSERT(
		theTexCoords - (*someMeshVertexTexCoords) == *aNumMeshVertices,
		"Wrong number of elements written into someMeshVertexTexCoords in MakeDirichletMesh()");
	GEOMETRY_GAMES_ASSERT(
		theColor     - (*someMeshVertexColors   ) == *aNumMeshVertices,
		"Wrong number of elements written into someMeshVertexColors in MakeDirichletMesh()");
	GEOMETRY_GAMES_ASSERT(
		theMeshFace - (*someMeshFacets) == *aNumMeshFacets,
		"Wrong number of elements written into someMeshFacets in MakeDirichletMesh()");
}

void FreeDirichletMesh(
	unsigned int	*aNumMeshVertices,				//	output
	double			(**someMeshVertexPositions)[4],	//	output
	double			(**someMeshVertexTexCoords)[3],	//	output
	double			(**someMeshVertexColors)[4],	//	output
	unsigned int	*aNumMeshFacets,				//	output
	unsigned int	(**someMeshFacets)[3])			//	output
{
	GEOMETRY_GAMES_ASSERT(
			aNumMeshVertices		!= NULL
		 && aNumMeshFacets			!= NULL
		 && someMeshVertexPositions	!= NULL
		 && someMeshVertexTexCoords	!= NULL
		 && someMeshVertexColors	!= NULL
		 && someMeshFacets			!= NULL,
		"Output pointers must not be NULL");
	
	*aNumMeshVertices	= 0;
	FREE_MEMORY_SAFELY(*someMeshVertexPositions);
	FREE_MEMORY_SAFELY(*someMeshVertexTexCoords);
	FREE_MEMORY_SAFELY(*someMeshVertexColors);

	*aNumMeshFacets		= 0;
	FREE_MEMORY_SAFELY(*someMeshFacets);
}


//	Added November 2026 (version 6.0.1):  right-angle marks on the vertex figures.
//	Where two edges of a face meet at a right angle (within RIGHT_ANGLE_TOLERANCE),
//	the side of the vertex figure in that face, the hypotenuse of the small right triangle
//	at the corner, may give way to a right-angle mark:  the two far sides of the square
//	on the triangle's legs, drawn as two strips in the face's plane, moved a little
//	towards the tile's center so that they sit in front of the wall.
#define RIGHT_ANGLE_TOLERANCE		1.0e-6	//	radians
#define RIGHT_ANGLE_MARK_THICKNESS	0.25	//	as a fraction of the mark's side
#define RIGHT_ANGLE_MARK_LIFT		0.005	//	the fraction of the way to the tile's center

static double SpaceInnerProduct(
	SpaceType		aSpaceType,
	const Vector	*a,
	const Vector	*b)
{
	switch (aSpaceType)
	{
		case SpaceSpherical:	return a->v[0]*b->v[0] + a->v[1]*b->v[1] + a->v[2]*b->v[2] + a->v[3]*b->v[3];
		case SpaceHyperbolic:	return a->v[0]*b->v[0] + a->v[1]*b->v[1] + a->v[2]*b->v[2] - a->v[3]*b->v[3];
		default:				return a->v[0]*b->v[0] + a->v[1]*b->v[1] + a->v[2]*b->v[2];	//	flat:  x, y and z
	}
}

static double CornerCosine(
	SpaceType		aSpaceType,
	const Vector	*aVertex,	//	all three normalized relative to aSpaceType
	const Vector	*aPointA,
	const Vector	*aPointB)
{
	//	The cosine of the angle at aVertex between the geodesics to aPointA and aPointB,
	//	from their tangent vectors at aVertex.
	Vector			theTangentA,
					theTangentB;
	double			theVV,
					theFactorA,
					theFactorB,
					theNormA,
					theNormB;
	unsigned int	i;

	if (aSpaceType == SpaceSpherical || aSpaceType == SpaceHyperbolic)
	{
		theVV		= SpaceInnerProduct(aSpaceType, aVertex, aVertex);	//	+1 or -1
		theFactorA	= SpaceInnerProduct(aSpaceType, aPointA, aVertex) / theVV;
		theFactorB	= SpaceInnerProduct(aSpaceType, aPointB, aVertex) / theVV;
	}
	else
	{
		theFactorA	= 1.0;	//	flat:  w = 1 for all three points
		theFactorB	= 1.0;
	}
	for (i = 0; i < 4; i++)
	{
		theTangentA.v[i] = aPointA->v[i] - theFactorA * aVertex->v[i];
		theTangentB.v[i] = aPointB->v[i] - theFactorB * aVertex->v[i];
	}
	theNormA = SpaceInnerProduct(aSpaceType, &theTangentA, &theTangentA);
	theNormB = SpaceInnerProduct(aSpaceType, &theTangentB, &theTangentB);
	if ( ! (theNormA > 0.0 && theNormB > 0.0) )
		return 1.0;	//	degenerate:  no angle

	return SpaceInnerProduct(aSpaceType, &theTangentA, &theTangentB) / sqrt(theNormA * theNormB);
}

static bool CornerIsRightAngle(
	DirichletDomain	*aDirichletDomain,
	HEVertex		*aVertex,
	HEHalfEdge		*anOutboundHalfEdge,	//	from aVertex
	HEHalfEdge		*aNextHalfEdge)			//	the next one around aVertex;  the two bound a face
{
	return fabs(CornerCosine(aDirichletDomain->itsSpaceType, &aVertex->itsNormalizedPosition,
				&anOutboundHalfEdge->itsOuterPoint, &aNextHalfEdge->itsOuterPoint))
			< sin(RIGHT_ANGLE_TOLERANCE);
}

unsigned int CountRightAngleCorners(
	DirichletDomain	*aDirichletDomain)
{
	//	The corners of faces of the Dirichlet domain where its edges meet at right angles
	//	(see RIGHT_ANGLE_TOLERANCE), each counted once per vertex.
	HEVertex		*theVertex;
	HEHalfEdge		*theHalfEdge;
	unsigned int	theCount;

	if (aDirichletDomain == NULL)
		return 0;
	theCount = 0;
	for (	theVertex = aDirichletDomain->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		theHalfEdge = theVertex->itsOutboundHalfEdge;
		do
		{
			if (CornerIsRightAngle(aDirichletDomain, theVertex, theHalfEdge, theHalfEdge->itsMate->itsCycle))
				theCount++;
			theHalfEdge = theHalfEdge->itsMate->itsCycle;
		} while (theHalfEdge != theVertex->itsOutboundHalfEdge);
	}

	return theCount;
}

bool GetVertexFigureCorner(
	DirichletDomain	*aDirichletDomain,
	unsigned int	aCorner,		//	in the order MakeVertexFigureMesh() goes:  vertex by vertex, and around each
	Vector			*aVertex,		//	output:  the vertex, normalized relative to the space type
	Vector			*aPointA,		//	output:  the vertex figure's corner on the first edge
	Vector			*aPointB,		//	output:  and on the next edge;  the two edges bound a face
	bool			*aRightAngle)	//	output:  do they meet at a right angle?
{
	//	Added November 2026 (version 6.0.1), for the tests and figures:  one corner of a face.
	HEVertex		*theVertex;
	HEHalfEdge		*theHalfEdge;
	unsigned int	theCount;

	if (aDirichletDomain == NULL)
		return false;
	theCount = 0;
	for (	theVertex = aDirichletDomain->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		theHalfEdge = theVertex->itsOutboundHalfEdge;
		do
		{
			if (theCount == aCorner)
			{
				*aVertex		= theVertex->itsNormalizedPosition;
				*aPointA		= theHalfEdge->itsOuterPoint;
				*aPointB		= theHalfEdge->itsMate->itsCycle->itsOuterPoint;
				*aRightAngle	= CornerIsRightAngle(aDirichletDomain, theVertex, theHalfEdge, theHalfEdge->itsMate->itsCycle);
				return true;
			}
			theCount++;
			theHalfEdge = theHalfEdge->itsMate->itsCycle;
		} while (theHalfEdge != theVertex->itsOutboundHalfEdge);
	}

	return false;
}

static void RightAngleMarkPoint(
	SpaceType		aSpaceType,
	const Vector	*aVertex,	//	the corner
	const Vector	*aPointA,	//	on one edge
	const Vector	*aPointB,	//	on the other
	double			u,			//	0 at aVertex, 1 at aPointA
	double			v,			//	0 at aVertex, 1 at aPointB
	Vector			*aPoint)	//	output
{
	//	The point aVertex + u (aPointA - aVertex) + v (aPointB - aVertex) of the face's plane,
	//	moved RIGHT_ANGLE_MARK_LIFT of the way towards the tile's center (0,0,0,1), normalized.
	//	(In the projective model planes and geodesics are linear, so these combinations stay
	//	in the face's plane;  for a mark this small the square closes to within its thickness.)
	Vector			thePoint;
	unsigned int	i;

	for (i = 0; i < 4; i++)
	{
		thePoint.v[i] = aVertex->v[i] + u * (aPointA->v[i] - aVertex->v[i]) + v * (aPointB->v[i] - aVertex->v[i]);
		thePoint.v[i] = (1.0 - RIGHT_ANGLE_MARK_LIFT) * thePoint.v[i] + (i == 3 ? RIGHT_ANGLE_MARK_LIFT : 0.0);
	}
	if (VectorNormalize(&thePoint, aSpaceType, aPoint) != NULL)
		*aPoint = thePoint;
}

static void AddVertexFigureQuadPair(
	const Vector	*aNearInner,
	const Vector	*aNearOuter,
	const Vector	*aFarInner,
	const Vector	*aFarOuter,
	bool			aParity,			//	which way the tangential texture coordinate runs
	double			(**aPosition)[4],	//	input and output:  running pointers into the mesh's arrays
	double			(**aTexCoords)[3],
	double			(**aColor)[4],
	unsigned int	(**aMeshFace)[3],
	unsigned int	*aMeshVertexIndex)	//	input and output
{
	//	Added November 2026 (version 6.0.1), from Weeks' MakeVertexFigureMesh():
	//	one white outward-facing trapezoid and one grey inward-facing trapezoid,
	//	8 vertices and 4 facets.
	static const double	theWhiteColor[4]		= {1.0, 1.0, 1.0, 1.0},	//	pre-multiplied (αR, αG, αB, α)
						theGreyColor[4]			= {0.5, 0.5, 0.5, 1.0},	//	pre-multiplied (αR, αG, αB, α)
						theTangential[2][4]		= {{0.85, 1.00, 0.15, 0.00}, {0.15, 0.00, 0.85, 1.00}},
						theRadial[4]			= {1.0, 0.0, 1.0, 0.0};
	const Vector		*thePoints[4]			= {aNearInner, aNearOuter, aFarInner, aFarOuter};
	const double		*theColor;
	unsigned int		theSide,
						k,
						c;

	for (theSide = 0; theSide < 2; theSide++)	//	light, then dark
	{
		theColor = (theSide == 0 ? theWhiteColor : theGreyColor);
		for (k = 0; k < 4; k++)
		{
			for (c = 0; c < 4; c++)
				(**aPosition)[c] = thePoints[k]->v[c];
			(*aPosition)++;
			(**aTexCoords)[0] = theTangential[aParity ? 1 : 0][k];
			(**aTexCoords)[1] = theRadial[k];
			(**aTexCoords)[2] = 0.0;	//	unused for non-cubemap texture
			(*aTexCoords)++;
			for (c = 0; c < 4; c++)
				(**aColor)[c] = theColor[c];
			(*aColor)++;
		}
	}

	//	light facets
	(**aMeshFace)[0] = *aMeshVertexIndex + 0;
	(**aMeshFace)[1] = *aMeshVertexIndex + 1;
	(**aMeshFace)[2] = *aMeshVertexIndex + 2;
	(*aMeshFace)++;
	(**aMeshFace)[0] = *aMeshVertexIndex + 2;
	(**aMeshFace)[1] = *aMeshVertexIndex + 1;
	(**aMeshFace)[2] = *aMeshVertexIndex + 3;
	(*aMeshFace)++;
	//	dark facets
	(**aMeshFace)[0] = *aMeshVertexIndex + 4;
	(**aMeshFace)[1] = *aMeshVertexIndex + 6;
	(**aMeshFace)[2] = *aMeshVertexIndex + 5;
	(*aMeshFace)++;
	(**aMeshFace)[0] = *aMeshVertexIndex + 5;
	(**aMeshFace)[1] = *aMeshVertexIndex + 6;
	(**aMeshFace)[2] = *aMeshVertexIndex + 7;
	(*aMeshFace)++;

	*aMeshVertexIndex += 8;
}

void MakeVertexFigureMesh(
	DirichletDomain	*aDirichletDomain,				//	input
	bool			aRightAngleMarksFlag,			//	input (version 6.0.1):  mark the right angles?
	unsigned int	*aNumMeshVertices,				//	output
	double			(**someMeshVertexPositions)[4],	//	output
	double			(**someMeshVertexTexCoords)[3],	//	output
	double			(**someMeshVertexColors)[4],	//	output;	pre-multiplied (αR, αG, αB, α)
	unsigned int	*aNumMeshFacets,				//	output
	unsigned int	(**someMeshFacets)[3])			//	output
{
	HEVertex		*theVertex;
	HEHalfEdge		*theHalfEdge;
	unsigned int	theVertexOrder;
	double			(*thePosition)[4],
					(*theTexCoords)[3],
					(*theColor)[4];		//	pre-multiplied (αR, αG, αB, α)
	unsigned int	theMeshVertexIndex,
					(*theMeshFace)[3];
	bool			theParity;
	HEHalfEdge		*theNextHalfEdge;
	Vector			theMarkPoints[6];	//	version 6.0.1:  a right-angle mark's corners

	GEOMETRY_GAMES_ASSERT(
			aDirichletDomain		!= NULL
		 && aNumMeshVertices		!= NULL
		 && aNumMeshFacets			!= NULL
		 && someMeshVertexPositions	!= NULL
		 && someMeshVertexTexCoords	!= NULL
		 && someMeshVertexColors	!= NULL
		 && someMeshFacets			!= NULL,
		"Output pointers must not be NULL");
	GEOMETRY_GAMES_ASSERT(
			*aNumMeshVertices			== 0
		 && *aNumMeshFacets				== 0
		 && *someMeshVertexPositions	== NULL
		 && *someMeshVertexTexCoords	== NULL
		 && *someMeshVertexColors		== NULL
		 && *someMeshFacets				== NULL,
		"Output pointers must point to NULL arrays");

	//	Create a mesh for the vertex figure faces belonging to this Dirichlet domain.
	//	Each face will be a polygon with a window cut in its center,
	//	in other words, each face will be a polygonal annulus.
	//	Note that we're not create a whole vertex figure in one place,
	//	but rather we're create on polygonal annulus at each
	//	of the Dirichlet domains vertices.  They'll ultimately get
	//	pieced together in the tiling.
	//
	//		Note:
	//		Less vertex sharing is possible than you might at first think,
	//		for the same reason as explained in MakeDirichletMesh().
	//

	//	Each vertex (of the Dirichlet domain) of order n contributes
	//	an annular region, realized as n pairs of trapezoids.
	//	Each pair consists of one white outward-facing trapezoid
	//	and one grey inward-facing trapezoid.
	//	Each trapezoid, in turn, consists of 4 vertices and 2 facets.

	//	Count the mesh's total number of vertices and total number of facets.
	*aNumMeshVertices	= 0;
	*aNumMeshFacets		= 0;
	for (	theVertex = aDirichletDomain->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		//	Compute the vertex order.
		theVertexOrder = 0;
		theHalfEdge = theVertex->itsOutboundHalfEdge;
		do
		{
			theVertexOrder++;								//	count this HalfEdge
			theHalfEdge	= theHalfEdge->itsMate->itsCycle;	//	move on to the next HalfEdge
		} while (theHalfEdge != theVertex->itsOutboundHalfEdge);

		//	Increment the counts.
		*aNumMeshVertices	+= 2 * 4 * theVertexOrder;
		*aNumMeshFacets		+= 2 * 2 * theVertexOrder;

		//	Added November 2026 (version 6.0.1):  a right-angle mark takes two pairs of trapezoids
		//	instead of one.
		if (aRightAngleMarksFlag)
		{
			theHalfEdge = theVertex->itsOutboundHalfEdge;
			do
			{
				if (CornerIsRightAngle(aDirichletDomain, theVertex, theHalfEdge, theHalfEdge->itsMate->itsCycle))
				{
					*aNumMeshVertices	+= 2 * 4;
					*aNumMeshFacets		+= 2 * 2;
				}
				theHalfEdge = theHalfEdge->itsMate->itsCycle;
			} while (theHalfEdge != theVertex->itsOutboundHalfEdge);
		}
	}
	
	//	Allocate the arrays.  The caller will take responsibility
	//	for calling FreeVertexFigureMesh() to free these arrays
	//	when they're no longer needed.
	//
	*someMeshVertexPositions	= (double (*)[4]) GET_MEMORY( (*aNumMeshVertices) * sizeof(double [4]) );
	*someMeshVertexTexCoords	= (double (*)[3]) GET_MEMORY( (*aNumMeshVertices) * sizeof(double [3]) );
	*someMeshVertexColors		= (double (*)[4]) GET_MEMORY( (*aNumMeshVertices) * sizeof(double [4]) );
	*someMeshFacets				= (unsigned int (*)[3]) GET_MEMORY( (*aNumMeshFacets) * sizeof(unsigned int [3]) );

	//	Keep running pointers to the current vertex's attributes...
	thePosition		= *someMeshVertexPositions;
	theTexCoords	= *someMeshVertexTexCoords;
	theColor		= *someMeshVertexColors;
	
	//	... and also keep track of its index in the array.
	theMeshVertexIndex = 0;

	//	Keep a running pointer to the current entry in the index buffer.
	theMeshFace = *someMeshFacets;

	//	Process each of the Dirichlet domain's vertices in turn.
	for (	theVertex = aDirichletDomain->itsVertexList;
			theVertex != NULL;
			theVertex = theVertex->itsNext)
	{
		//	Let the tangential texture coordinate run alternately
		//	forwards and backwards, so the texture coordinates will
		//	match up whenever possible.
		theParity = false;

		theHalfEdge = theVertex->itsOutboundHalfEdge;
		do
		{
			//	Note the next HalfEdge.
			theNextHalfEdge = theHalfEdge->itsMate->itsCycle;


			//	Modified November 2026 (version 6.0.1):  the trapezoids come from AddVertexFigureQuadPair(),
			//	and where the corner is a right angle, a right-angle mark may replace them:  two strips
			//	along the far sides of the square on the corner's legs (see RIGHT_ANGLE_MARK_THICKNESS).
			if (aRightAngleMarksFlag
			 && CornerIsRightAngle(aDirichletDomain, theVertex, theHalfEdge, theNextHalfEdge))
			{
				RightAngleMarkPoint(aDirichletDomain->itsSpaceType, &theVertex->itsNormalizedPosition,
					&theHalfEdge->itsOuterPoint, &theNextHalfEdge->itsOuterPoint, 1.0 - RIGHT_ANGLE_MARK_THICKNESS, 0.0, &theMarkPoints[0]);
				RightAngleMarkPoint(aDirichletDomain->itsSpaceType, &theVertex->itsNormalizedPosition,
					&theHalfEdge->itsOuterPoint, &theNextHalfEdge->itsOuterPoint, 1.0, 0.0, &theMarkPoints[1]);
				RightAngleMarkPoint(aDirichletDomain->itsSpaceType, &theVertex->itsNormalizedPosition,
					&theHalfEdge->itsOuterPoint, &theNextHalfEdge->itsOuterPoint, 1.0 - RIGHT_ANGLE_MARK_THICKNESS, 1.0 - RIGHT_ANGLE_MARK_THICKNESS, &theMarkPoints[2]);
				RightAngleMarkPoint(aDirichletDomain->itsSpaceType, &theVertex->itsNormalizedPosition,
					&theHalfEdge->itsOuterPoint, &theNextHalfEdge->itsOuterPoint, 1.0, 1.0, &theMarkPoints[3]);
				RightAngleMarkPoint(aDirichletDomain->itsSpaceType, &theVertex->itsNormalizedPosition,
					&theHalfEdge->itsOuterPoint, &theNextHalfEdge->itsOuterPoint, 0.0, 1.0 - RIGHT_ANGLE_MARK_THICKNESS, &theMarkPoints[4]);
				RightAngleMarkPoint(aDirichletDomain->itsSpaceType, &theVertex->itsNormalizedPosition,
					&theHalfEdge->itsOuterPoint, &theNextHalfEdge->itsOuterPoint, 0.0, 1.0, &theMarkPoints[5]);
				//	from the first leg's end to the square's far corner, and on to the second leg's end
				AddVertexFigureQuadPair(&theMarkPoints[0], &theMarkPoints[1], &theMarkPoints[2], &theMarkPoints[3],
					theParity, &thePosition, &theTexCoords, &theColor, &theMeshFace, &theMeshVertexIndex);
				AddVertexFigureQuadPair(&theMarkPoints[2], &theMarkPoints[3], &theMarkPoints[4], &theMarkPoints[5],
					! theParity, &thePosition, &theTexCoords, &theColor, &theMeshFace, &theMeshVertexIndex);
			}
			else
			{
				AddVertexFigureQuadPair(&theHalfEdge->itsInnerPoint, &theHalfEdge->itsOuterPoint,
					&theNextHalfEdge->itsInnerPoint, &theNextHalfEdge->itsOuterPoint,
					theParity, &thePosition, &theTexCoords, &theColor, &theMeshFace, &theMeshVertexIndex);
			}


			//	Let the tangential texture coordinate
			//	run the other way next time.
			theParity = ! theParity;
		
			//	Move on to the next HalfEdge.
			theHalfEdge	= theNextHalfEdge;

		} while (theHalfEdge != theVertex->itsOutboundHalfEdge);
	}
	
	//	Did we write the correct number of entries into each of the arrays?
	GEOMETRY_GAMES_ASSERT(
		thePosition  - (*someMeshVertexPositions) == *aNumMeshVertices,
		"Wrong number of elements written into someMeshVertexPositions in MakeVertexFigureMesh()");
	GEOMETRY_GAMES_ASSERT(
		theTexCoords - (*someMeshVertexTexCoords) == *aNumMeshVertices,
		"Wrong number of elements written into someMeshVertexTexCoords in MakeVertexFigureMesh()");
	GEOMETRY_GAMES_ASSERT(
		theColor     - (*someMeshVertexColors   ) == *aNumMeshVertices,
		"Wrong number of elements written into someMeshVertexColors in MakeVertexFigureMesh()");
	GEOMETRY_GAMES_ASSERT(
		theMeshFace - (*someMeshFacets) == *aNumMeshFacets,
		"Wrong number of elements written into someMeshFacets in MakeVertexFigureMesh()");
}

void FreeVertexFigureMesh(
	unsigned int	*aNumMeshVertices,				//	output
	double			(**someMeshVertexPositions)[4],	//	output
	double			(**someMeshVertexTexCoords)[3],	//	output
	double			(**someMeshVertexColors)[4],	//	output
	unsigned int	*aNumMeshFacets,				//	output
	unsigned int	(**someMeshFacets)[3])			//	output
{
	GEOMETRY_GAMES_ASSERT(
			aNumMeshVertices		!= NULL
		 && aNumMeshFacets			!= NULL
		 && someMeshVertexPositions	!= NULL
		 && someMeshVertexTexCoords	!= NULL
		 && someMeshVertexColors	!= NULL
		 && someMeshFacets			!= NULL,
		"Output pointers must not be NULL");
	
	*aNumMeshVertices	= 0;
	FREE_MEMORY_SAFELY(*someMeshVertexPositions);
	FREE_MEMORY_SAFELY(*someMeshVertexTexCoords);
	FREE_MEMORY_SAFELY(*someMeshVertexColors);

	*aNumMeshFacets		= 0;
	FREE_MEMORY_SAFELY(*someMeshFacets);
}


void CullAndSortVisibleCells(
	Honeycomb	*aHoneycomb,
	Matrix		*aViewMatrix,
	double		anImageWidth,
	double		anImageHeight,
	double		aZoomFactor,	//	1.0 for Weeks' 90° view (added November 2026, version 3)
	double		aHorizonRadius,
	double		aDirichletDomainRadius,
	double		anObjectReach,	//	added December 2026 (version 6.3.5):  how far the objects drawn about a tile
								//		reach beyond its sphere of radius aDirichletDomainRadius (see below)
	SpaceType	aSpaceType,
	bool		aSortFlag,		//	added November 2026 (version 3):  false skips the final sort
	bool		aKeepOrderFlag)	//	added December 2026 (version 6.3.5):  tiles at the same rounded distance
								//		in the order of the last sort that kept it (see below)
{
	double			theCullingHyperplanes[4][4];
	double			theTilingRadius,
					theAdjustedDirichletDomainRadius,
					theReach;		//	added December 2026 (version 6.3.5)
	double			theStopDistance,
					theStopValue;	//	added November 2026
	Honeycell		*theHoneycell;
	unsigned int	i;
	unsigned int	theNumCandidates,	//	added November 2026 (version 3)
					theNumBlocks,
					*theBlockCounts;
	uint32_t		theRound;			//	added December 2026 (version 6.3.5)
	int				(*theComparison)(const void *, const void *);

	if (aHoneycomb != NULL)
	{
		//	Count the number of visible cells.
		aHoneycomb->itsNumVisibleCells			= 0;
		aHoneycomb->itsNumVisiblePlainCells		= 0;
		aHoneycomb->itsNumVisibleReflectedCells	= 0;
		
		//	A translated copy of the Dirichlet domain
		//	may intersect the observer's horizon sphere whenever
		//	its center lies within
		//
		//		aHorizonRadius + aDirichletDomainRadius
		//
		//	units of the observer.
		theTilingRadius = aHorizonRadius + aDirichletDomainRadius;
		
		//	Added December 2026 (version 6.3.5):  the objects that a tile carries, at its center, at
		//	its face centers and vertices or scattered through it, may reach past the tile's sphere,
		//	so that a tile whose own sphere lies just outside the view may still show the parts of its
		//	objects that stick out into it.  Weeks' code and versions 3 to 6.3.4 tested the tile's own
		//	sphere, and as the view moved, the objects that reach past it, a spiral galaxy in a corner
		//	of its tile most of all, came and went at the edges of the view.  So the tests of the view's
		//	sides take a sphere larger by anObjectReach, which the renderer works out from the objects
		//	drawn in this frame (see ReachBeyondTile()).  The horizon stays as it was:  a tile is drawn
		//	when its center lies within aHorizonRadius + aDirichletDomainRadius of the observer.
		theReach = (anObjectReach > 0.0 ? anObjectReach : 0.0);	//	INFINITY would keep every tile in range

		//	For best efficiency in BoundingSphereIntersectsViewFrustum(),
		//	pre-compute sine/ø/sinh of aDirichletDomainRadius.
		switch (aSpaceType)
		{
			case SpaceNone:
				GEOMETRY_GAMES_ABORT("unexpected SpaceNone");
				break;
				
			case SpaceSpherical:
				//	This approach works poorly in the spherical case,
				//	because sin(θ) starts decreasing as θ goes past π/2.
				//	To avoid complicating an algorithm that works correctly
				//	and is wonderfully efficient in the more demanding
				//	Euclidean and hyperbolic cases, we'll ignore
				//	theAdjustedDirichletDomainRadius in the spherical case
				//	and simply accept all cells, knowing that performance
				//	isn't an issue in the spherical case anyhow.
				theAdjustedDirichletDomainRadius = sin(aDirichletDomainRadius);
				break;
				
			case SpaceFlat:
				theAdjustedDirichletDomainRadius = aDirichletDomainRadius + theReach;	//	version 6.3.5:  the objects' reach too
				break;
				
			case SpaceHyperbolic:
				theAdjustedDirichletDomainRadius = sinh(aDirichletDomainRadius + theReach);	//	version 6.3.5:  the objects' reach too
				break;
		}
		
		//	We'll want to cull to the view frustum's side faces.
		//	Extend each side to a hyperplane through the origin
		//	in the 4-dimensional embedding space,
		//	and prepare the inward-pointing unit normal vector
		//	to each such hyperplane.
		//
		//		Note:  The frustum's side faces all pass through
		//		the origin (0,0,0,1), so these normal vectors
		//		will all lie in the "horizontal" hyperplane w = 0.
		//
		MakeCullingHyperplanes(anImageWidth, anImageHeight, aZoomFactor, theCullingHyperplanes);

		//	Modified November 2026:  The cells are sorted by their distance
		//	from the basepoint, and the observer never strays more than
		//	aDirichletDomainRadius from the basepoint, so no cell whose center
		//	sits farther than aHorizonRadius + 2*aDirichletDomainRadius
		//	from the basepoint can be visible.  Stopping at the first such cell
		//	makes the cost of culling depend on the drawing depth,
		//	not on how deep the honeycomb was built.
		theStopDistance = aHorizonRadius + 2.0 * aDirichletDomainRadius;
		switch (aSpaceType)
		{
			case SpaceFlat:			theStopValue = theStopDistance * theStopDistance;	break;	//	compare with x² + y² + z²
			case SpaceHyperbolic:	theStopValue = cosh(theStopDistance);				break;	//	compare with w = cosh(distance)
			default:				theStopValue = 0.0;									break;	//	unused
		}

		//	Examine each cell, and put those that are visible
		//	onto itsVisibleCells list.
		//
		//	Modified November 2026 (version 3):  The cells are sorted by their distance
		//	from the basepoint, so a binary search finds the first one beyond
		//	theStopDistance.  The cells before it are examined in parallel
		//	when there are many of them (a telescope build may hold millions),
		//	each block of cells writing its visible cells into its own stretch
		//	of itsVisibleCells, which then gets closed up in the original order.
		//	The test applied to each cell is Weeks' own (see CellIsVisible()).
		theNumCandidates = NumCellsWithin(aHoneycomb, aSpaceType, theStopValue);

		if (theNumCandidates < PARALLEL_CULLING_THRESHOLD)
		{
			for (i = 0; i < theNumCandidates; i++)
			{
				theHoneycell = &aHoneycomb->itsCells[i];
				if (CellIsVisible(theHoneycell, aViewMatrix, aSpaceType, theTilingRadius,
								theAdjustedDirichletDomainRadius, theCullingHyperplanes))
				{
					aHoneycomb->itsVisibleCells[aHoneycomb->itsNumVisibleCells] = theHoneycell;
					aHoneycomb->itsNumVisibleCells++;

					if (theHoneycell->itsMatrix.itsParity == aViewMatrix->itsParity)
						aHoneycomb->itsNumVisiblePlainCells++;
					else
						aHoneycomb->itsNumVisibleReflectedCells++;
				}
			}
		}
		else
		{
			theNumBlocks	= (theNumCandidates + CULLING_BLOCK_SIZE - 1) / CULLING_BLOCK_SIZE;
			theBlockCounts	= (unsigned int *) GET_MEMORY(2 * theNumBlocks * sizeof(unsigned int));
			if (theBlockCounts != NULL)
			{
				Honeycomb		*theHoneycomb	= aHoneycomb;
				Matrix			*theViewMatrix	= aViewMatrix;
				double			(*thePlanes)[4]	= theCullingHyperplanes;
				double			theRadius		= theTilingRadius,
								theAdjusted		= theAdjustedDirichletDomainRadius;
				unsigned int	*theCounts		= theBlockCounts,
								theCandidates	= theNumCandidates;

				dispatch_apply(theNumBlocks, DISPATCH_APPLY_AUTO, ^(size_t k)
				{
					unsigned int	theStart	= (unsigned int) k * CULLING_BLOCK_SIZE,
									theStop		= theStart + CULLING_BLOCK_SIZE,
									theCount	= 0,
									thePlain	= 0,
									j;
					Honeycell		*theCell;

					if (theStop > theCandidates)
						theStop = theCandidates;

					for (j = theStart; j < theStop; j++)
					{
						theCell = &theHoneycomb->itsCells[j];
						if (CellIsVisible(theCell, theViewMatrix, aSpaceType, theRadius, theAdjusted, thePlanes))
						{
							theHoneycomb->itsVisibleCells[theStart + theCount] = theCell;
							theCount++;
							if (theCell->itsMatrix.itsParity == theViewMatrix->itsParity)
								thePlain++;
						}
					}

					theCounts[2*k + 0] = theCount;
					theCounts[2*k + 1] = thePlain;
				});

				for (i = 0; i < theNumBlocks; i++)
				{
					memmove(&aHoneycomb->itsVisibleCells[aHoneycomb->itsNumVisibleCells],
							&aHoneycomb->itsVisibleCells[i * CULLING_BLOCK_SIZE],
							theBlockCounts[2*i + 0] * sizeof(Honeycell *));
					aHoneycomb->itsNumVisibleCells			+= theBlockCounts[2*i + 0];
					aHoneycomb->itsNumVisiblePlainCells		+= theBlockCounts[2*i + 1];
					aHoneycomb->itsNumVisibleReflectedCells	+= theBlockCounts[2*i + 0] - theBlockCounts[2*i + 1];
				}

				FREE_MEMORY_SAFELY(theBlockCounts);
			}
		}

		//	Sort the visible cells in increasing distance
		//	from the observer.  The cells should be roughly sorted
		//	to begin with (because they are sorted in order of
		//	increasing distance from the basepoint (0,0,0,1))
		//	so it makes little difference whether we use qsort()
		//	or a bubble sort.  The important thing is that we're sorting
		//	only the visible cells, not the whole honeycomb.
		//
		//		Note:  Profiling confirms that in practice
		//		the time spent in qsort() is small compared
		//		to the time spent in culling (above).
		//
		//
		//	Added December 2026 (version 6.3.5):  the cells come near to far by their distances rounded
		//	to the nearest multiple of CELL_DISTANCE_STEP (see CellIsVisible()), and cells at the same rounded
		//	distance in a lasting order:  with aKeepOrderFlag, which the renderer gives, in the order of
		//	the honeycomb's last sort that kept it, and those that it didn't show after them in the
		//	honeycomb's order;  otherwise all in the honeycomb's order.  The rounding takes in the rounding
		//	of the moment, about 10^-15 of the distance, which used to set the order of cells equally far
		//	from the observer (see CompareCellCenterDistances()).  The order kept takes in the rest:  two
		//	cells whose distances differ by less than the step lie now in one step and now in two, from
		//	one frame to the next, and with the honeycomb's order for cells in one step the order would
		//	change back and forth wherever the honeycomb's order and the distances' disagree.  Such cells
		//	are common on a long straight flight in a hyperbolic space that started on a mirror of the
		//	tiling:  the rounding of each frame carries the observer off the mirror by about 10^-16, and the
		//	space's curvature makes that grow by a factor of e with each unit flown, so that after some
		//	15 units the cells that the mirror made equally far differ by 10^-9 to 10^-6.  With the order
		//	kept, two cells change places only when their rounded distances say so, which they do once
		//	as the two pass each other, but not again unless the cells' distances themselves change back.
		//	(Each cell keeps its place and the number of the sort, which counts the honeycomb's sorts.)
		if (aKeepOrderFlag)
		{
			theRound = aHoneycomb->itsOrderRound + 1;
			if (theRound == 0)	//	after 2³² sorts
				theRound = 1;
			for (i = 0; i < aHoneycomb->itsNumVisibleCells; i++)
			{
				theHoneycell = aHoneycomb->itsVisibleCells[i];
				if (theHoneycell->itsOrderRound == 0
				 || theHoneycell->itsOrderRound != aHoneycomb->itsOrderRound)
				{
					theHoneycell->itsOrderRank = UINT32_MAX;	//	not in the last sort:  after the others
				}
			}
			theComparison = CompareCellsKeepingOrder;
		}
		else
		{
			theRound		= 0;	//	unused
			theComparison	= CompareCellCenterDistances;
		}

		//	Modified November 2026 (version 3):  The telescope build skips the sort.
		//	While it is in use the observer stays inside the Dirichlet domain,
		//	so the order of distance from the basepoint is nearly right.
		if (aSortFlag)
		{
			qsort(	aHoneycomb->itsVisibleCells,
					aHoneycomb->itsNumVisibleCells,
					sizeof(Honeycell *),
					theComparison);
		}
		else
		{
			//	Added November 2026 (version 5):  the nearest cells still get sorted, so that
			//	partly transparent objects in nearby tiles come out in the right order
			//	when the observer is away from the basepoint.
			qsort(	aHoneycomb->itsVisibleCells,
					(aHoneycomb->itsNumVisibleCells < NUM_NEAR_CELLS_SORTED ?
						aHoneycomb->itsNumVisibleCells : NUM_NEAR_CELLS_SORTED),
					sizeof(Honeycell *),
					theComparison);
		}

		//	Added December 2026 (version 6.3.5):  each visible cell's place, for the next sort.
		if (aKeepOrderFlag)
		{
			for (i = 0; i < aHoneycomb->itsNumVisibleCells; i++)
			{
				aHoneycomb->itsVisibleCells[i]->itsOrderRank	= i;
				aHoneycomb->itsVisibleCells[i]->itsOrderRound	= theRound;
			}
			aHoneycomb->itsOrderRound = theRound;
		}
	}
}

//	Added November 2026 (version 3):  the test that Weeks' culling loop
//	applies to each cell, as a function, so the loop can run in parallel.
static bool CellIsVisible(
	Honeycell	*aHoneycell,
	Matrix		*aViewMatrix,
	SpaceType	aSpaceType,
	double		aTilingRadius,
	double		anAdjustedDirichletDomainRadius,
	double		someCullingPlanes[4][4])
{
	Vector	theCellCenterInCameraSpace;
	double	theDistance;	//	added December 2026 (version 6.3.5)

	VectorTimesMatrix(	&aHoneycell->itsCellCenterInWorldSpace,
						aViewMatrix,
						&theCellCenterInCameraSpace);

	//	Version 6.3.5:  the distance kept for the sort is rounded to the nearest multiple of CELL_DISTANCE_STEP
	//	(see RoundedCellDistance()), while the horizon takes the distance itself, as before.
	theDistance = VectorGeometricDistance(&theCellCenterInCameraSpace);
	aHoneycell->itsDistanceCameraToCellCenter = RoundedCellDistance(theDistance);

	//	See the technical note in Weeks' original loop:  the z test is cheap
	//	and eliminates almost half the cells before the frustum test.
	//	All cells are accepted in a spherical space.
	return
		aSpaceType == SpaceSpherical
	 ||
		(
			theCellCenterInCameraSpace.v[2] > - anAdjustedDirichletDomainRadius
		 &&
			theDistance < aTilingRadius
		 &&
			BoundingSphereIntersectsViewFrustum(theCellCenterInCameraSpace.v,
												anAdjustedDirichletDomainRadius,
												someCullingPlanes)
		);
}

//	Added November 2026 (version 3):  the number of cells, counted from the start
//	of the honeycomb, that lie no farther from the basepoint than the stop value
//	(compared with x² + y² + z² in flat space, with w = cosh(distance) in hyperbolic space).
static unsigned int NumCellsWithin(
	Honeycomb	*aHoneycomb,
	SpaceType	aSpaceType,
	double		aStopValue)
{
	unsigned int	theLow,
					theHigh,
					theMiddle;
	Vector			*c;
	bool			theBeyondFlag;

	if (aSpaceType != SpaceFlat && aSpaceType != SpaceHyperbolic)
		return aHoneycomb->itsNumCells;

	theLow	= 0;
	theHigh	= aHoneycomb->itsNumCells;	//	invariant:  cells before theLow are within, cells from theHigh on are beyond
	while (theLow < theHigh)
	{
		theMiddle	= theLow + (theHigh - theLow) / 2;
		c			= &aHoneycomb->itsCells[theMiddle].itsCellCenterInWorldSpace;
		if (aSpaceType == SpaceFlat)
			theBeyondFlag = (c->v[0]*c->v[0] + c->v[1]*c->v[1] + c->v[2]*c->v[2] > aStopValue);
		else
			theBeyondFlag = (c->v[3] > aStopValue);

		if (theBeyondFlag)
			theHigh	= theMiddle;
		else
			theLow	= theMiddle + 1;
	}

	return theLow;
}

static void MakeCullingHyperplanes(
	double	anImageWidth,				//	input
	double	anImageHeight,				//	input
	double	aZoomFactor,				//	input, 1.0 for Weeks' 90° view (added November 2026, version 3)
	double	someCullingPlanes[4][4])	//	output;  inward-pointing unit normal vectors to the hyperplanes
										//		that pass through the side faces of view frustum
										//		and through the origin (0,0,0,0)
{
	double	w,
			h,
			c,
			theInverseLengthWC,
			theInverseLengthHC;

	//	Note #1:  The frustum's side faces all pass through
	//	the origin (0,0,0,1), so these normal vectors
	//	will all lie in the "horizontal" hyperplane w = 0.
	//
	//	Note #2:  In principle the normal vectors have
	//	unit length relative to the metric on the 4-dimensional
	//	embedding space.  But because the normal vectors
	//	all lie in the "horizontal" hyperplane w = 0,
	//	their length gets computed relative to the part
	//	of the metric that's always positive definite.

	//	MakeProjectionMatrix() uses a viewing frustum with corners at
	//
	//			(±n*(w/c), ±n*(h/c), n)
	//		and
	//			(±f*(w/c), ±f*(h/c), f)
	//
	//	where
	//		w = view width
	//		h = view height
	//		c = characteristic view size (explained immediately below)
	//		n = near clipping distance (ignored here)
	//		f = far  clipping distance (ignored here)
	//
	//	The characteristic view size is the distance in the view,
	//	measured from the center of the view outwards,
	//	that subtends a 45° angle in the observer's field-of-view.
	//
	w = 0.5 * anImageWidth;
	h = 0.5 * anImageHeight;
	c = CharacteristicViewSize(anImageWidth, anImageHeight);
	if (aZoomFactor > 0.0)	//	added November 2026 (version 3):  narrower fields of view
		c *= aZoomFactor;
	GEOMETRY_GAMES_ASSERT(w > 0.0 && h > 0.0, "received image of nonpositive size");
	GEOMETRY_GAMES_ASSERT(c > 0.0, "nonpositive characteristic size");

	//	The caller will cull to the frustum's side faces
	//	(as well as to the horizon radius).  Here we prepare
	//	inward-pointing unit normal vectors to the hyperplanes
	//	that pass through those side faces and also through
	//	the origin (0,0,0,0).

	theInverseLengthWC = 1.0 / sqrt(w*w + c*c);
	theInverseLengthHC = 1.0 / sqrt(h*h + c*c);

	someCullingPlanes[0][0] = -c * theInverseLengthWC;
	someCullingPlanes[0][1] = 0.0;
	someCullingPlanes[0][2] =  w * theInverseLengthWC;
	someCullingPlanes[0][3] = 0.0;

	someCullingPlanes[1][0] = +c * theInverseLengthWC;
	someCullingPlanes[1][1] = 0.0;
	someCullingPlanes[1][2] =  w * theInverseLengthWC;
	someCullingPlanes[1][3] = 0.0;

	someCullingPlanes[2][0] = 0.0;
	someCullingPlanes[2][1] = -c * theInverseLengthHC;
	someCullingPlanes[2][2] =  h * theInverseLengthHC;
	someCullingPlanes[2][3] = 0.0;

	someCullingPlanes[3][0] = 0.0;
	someCullingPlanes[3][1] = +c * theInverseLengthHC;
	someCullingPlanes[3][2] =  h * theInverseLengthHC;
	someCullingPlanes[3][3] = 0.0;
}

static bool BoundingSphereIntersectsViewFrustum(
	double	aCellCenterInCameraSpace[4],
	double	anAdjustedDirichletDomainRadius,	//	= sin(r), r, or sinh(r), as appropriate for the geometry
	double	someCullingPlanes[4][4])			//	inward-pointing unit normals to sides of view frustum
{
	unsigned int	i;
	double			theAdjustedDistance;	//	distance from center of bounding sphere to culling plane
	
	for (i = 0; i < 4; i++)
	{
		//	Taking the dot product of aCellCenterInCameraSpace
		//	with a unit normal vector to a culling plane
		//	gives sin(d), d, or sinh(d), according to the geometry.
		//
		//		Note:  someCullingPlanes[i][3] is always zero,
		//		so don't need to know the sign of geometry-dependent component
		//		of the inner product.  Very convenient!
		//
		theAdjustedDistance	= aCellCenterInCameraSpace[0] * someCullingPlanes[i][0]
							+ aCellCenterInCameraSpace[1] * someCullingPlanes[i][1]
							+ aCellCenterInCameraSpace[2] * someCullingPlanes[i][2]
						//  ± aCellCenterInCameraSpace[3] * 0.0
							;
						
		
		if (theAdjustedDistance < - anAdjustedDirichletDomainRadius)
			return false;
	}
	
	return true;
}


static __cdecl signed int CompareCellCenterDistances(
	const void	*p1,
	const void	*p2)
{
	//	Modified December 2026 (version 6.3.5):  near to far by the rounded distances, and tiles
	//	at the same rounded distance in the honeycomb's order (the cells lie in one array).
	//	Tiles equally far from the observer are common:  symmetry makes them so wherever the observer
	//	stands at the basepoint, flies straight out from it along an axis of the tile, or turns there
	//	in a flat space.  Their distances then differ only by rounding, which changes from frame to
	//	frame, and Weeks' code and every version up to 6.3.4, which sorted by the distances as they
	//	came, drew such tiles in one order in one frame and in the other order in the next.  The partly transparent
	//	objects are drawn back to front by tile, so where two such tiles' galaxies overlap on the
	//	screen, the one in front changed from frame to frame, and the overlap flickered.
	const Honeycell	*a = *((Honeycell * const *) p1),
					*b = *((Honeycell * const *) p2);

	if (a->itsDistanceCameraToCellCenter != b->itsDistanceCameraToCellCenter)
		return (a->itsDistanceCameraToCellCenter < b->itsDistanceCameraToCellCenter ? -1 : +1);

	return (a < b ? -1 : (a > b ? +1 : 0));
}

static __cdecl signed int CompareCellsKeepingOrder(
	const void	*p1,
	const void	*p2)
{
	//	Added December 2026 (version 6.3.5):  near to far by the rounded distances, and tiles at the same
	//	rounded distance in the order of the last sort, those that it didn't show (itsOrderRank = UINT32_MAX)
	//	after the others in the honeycomb's order (see CullAndSortVisibleCells()).
	const Honeycell	*a = *((Honeycell * const *) p1),
					*b = *((Honeycell * const *) p2);

	if (a->itsDistanceCameraToCellCenter != b->itsDistanceCameraToCellCenter)
		return (a->itsDistanceCameraToCellCenter < b->itsDistanceCameraToCellCenter ? -1 : +1);

	if (a->itsOrderRank != b->itsOrderRank)
		return (a->itsOrderRank < b->itsOrderRank ? -1 : +1);

	return (a < b ? -1 : (a > b ? +1 : 0));
}

double RoundedCellDistance(
	double	aDistance)
{
	//	Added December 2026 (version 6.3.5):  aDistance rounded to the nearest multiple of
	//	CELL_DISTANCE_STEP = 2^-20, about 10^-6, far more than the rounding in a distance
	//	worked out in 64 bits, about 10^-15 to 10^-14, and far less than any difference that
	//	matters to the drawing.  Multiplying by a power of 2 is exact, so two tiles equally far
	//	from the observer get the same rounded distance unless their distances lie on either side
	//	of a point halfway between two multiples of the step, which happens in about one frame in
	//	10^8 for each such pair, and then for that frame alone.  The nearest multiple, not the one
	//	below:  in a flat space, tiles often lie at whole distances (2, 3, ...), which are multiples
	//	of the step, and the rounding of the moment would put such a tile now just below a multiple
	//	and now on it, in one step and the next by turns, while the turns of the view left its true
	//	distance as it was.  Halfway points take many more bits to write than such distances do.
	return ldexp(floor(ldexp(aDistance, CELL_DISTANCE_STEP_BITS) + 0.5), - CELL_DISTANCE_STEP_BITS);
}


#ifdef START_OUTSIDE

void SelectFirstCellOnly(
	Honeycomb	*aHoneycomb)
{
	GEOMETRY_GAMES_ASSERT(aHoneycomb != NULL,			"missing aHoneycomb"			);
	GEOMETRY_GAMES_ASSERT(aHoneycomb->itsNumCells > 0,	"aHoneycomb has no Honeycells"	);
	
	aHoneycomb->itsNumVisibleCells			= 1;
	aHoneycomb->itsNumVisiblePlainCells		= 1;
	aHoneycomb->itsNumVisibleReflectedCells	= 0;
	
	aHoneycomb->itsVisibleCells[0] = &aHoneycomb->itsCells[0];
}

#endif	//	START_OUTSIDE


//	Added November 2026 for objects at the centers of faces.
unsigned int GetDirichletDomainFaceCenters(
	DirichletDomain	*aDirichletDomain,
	unsigned int	aMaxNumFaces,
	Vector			someFaceCenters[],	//	output
	FaceCenterKind	someKinds[])		//	output
{
	unsigned int	theCount	= 0;
	HEFace			*theFace,
					*theEarlierFace;
	Matrix			theInverse;

	if (aDirichletDomain == NULL)	//	for example the 3-sphere
		return 0;

	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL && theCount < aMaxNumFaces;
			theFace = theFace->itsNext)
	{
		//	The face center sits midway between the basepoint
		//	and its image under the face-pairing matrix
		//	(see ComputeFaceCenters() above).
		someFaceCenters[theCount] = theFace->itsNormalizedCenter;

		MatrixGeometricInverse(&theFace->itsMatrix, &theInverse);

		if (MatrixEquality(&theFace->itsMatrix, &theInverse, MATE_MATRIX_EPSILON))
		{
			//	The face is glued to itself.  If the gluing is a reflection,
			//	the two tiles that share the face have opposite parity,
			//	so the renderer can draw the face's object in only one of them.
			//	Otherwise (for example a half turn) the object gets drawn twice
			//	in the same place.
			someKinds[theCount] = (theFace->itsMatrix.itsParity == ImageNegative ?
									FaceCenterSelfPaired : FaceCenterPrimary);
		}
		else
		{
			//	The face is glued to a different face.  The first face of the pair
			//	in the face list is the primary one, its mate the secondary one.
			someKinds[theCount] = FaceCenterPrimary;
			for (	theEarlierFace = aDirichletDomain->itsFaceList;
					theEarlierFace != theFace;
					theEarlierFace = theEarlierFace->itsNext)
			{
				if (MatrixEquality(&theEarlierFace->itsMatrix, &theInverse, MATE_MATRIX_EPSILON))
				{
					someKinds[theCount] = FaceCenterSecondary;
					break;
				}
			}
		}

		theCount++;
	}

	return theCount;
}


//	Added November 2026 for objects at the vertices of the tiling.
unsigned int GetDirichletDomainVertices(
	DirichletDomain	*aDirichletDomain,
	unsigned int	aMaxNumVertices,
	Vector			someVertices[])	//	output, normalized relative to the SpaceType
{
	unsigned int	theCount	= 0;
	HEVertex		*theVertex;

	if (aDirichletDomain == NULL)	//	for example the 3-sphere
		return 0;

	for (	theVertex = aDirichletDomain->itsVertexList;
			theVertex != NULL && theCount < aMaxNumVertices;
			theVertex = theVertex->itsNext)
	{
		someVertices[theCount++] = theVertex->itsNormalizedPosition;
	}

	return theCount;
}



unsigned int GetDirichletDomainEdges(
	DirichletDomain	*aDirichletDomain,
	unsigned int	aMaxNumEdges,
	Vector			someEnds[][2])	//	output, normalized relative to the SpaceType
{
	//	Added November 2026 (version 6):  the tile's edges, each once, by their ends.
	unsigned int	theCount	= 0;
	HEHalfEdge		*theHalfEdge;

	if (aDirichletDomain == NULL)
		return 0;

	for (	theHalfEdge = aDirichletDomain->itsHalfEdgeList;
			theHalfEdge != NULL && theCount < aMaxNumEdges;
			theHalfEdge = theHalfEdge->itsNext)
	{
		if (theHalfEdge->itsMate == NULL || (void *) theHalfEdge > (void *) theHalfEdge->itsMate)
			continue;
		someEnds[theCount][0] = theHalfEdge->itsMate->itsTip->itsNormalizedPosition;
		someEnds[theCount][1] = theHalfEdge->itsTip->itsNormalizedPosition;
		theCount++;
	}

	return theCount;
}



#pragma mark -
#pragma mark Points for scattered objects (added November 2026, version 5)

//	Objects scattered through each tile sit at points of the Dirichlet domain,
//	chosen uniformly with respect to the space's volume:  in a ball of radius r
//	about the basepoint the volume grows as pi (sinh 2r - 2r) in hyperbolic space,
//	(4/3) pi r^3 in flat space and pi (2r - sin 2r) in spherical space, so a point
//	at a uniformly chosen fraction of the ball's volume, in a uniformly chosen
//	direction, is uniform in the ball, and keeping only the points inside the
//	Dirichlet domain makes it uniform in the domain.
//
//	"Evenly spread" points come from Lloyd's method:  starting from random points,
//	each point moves to the center of mass of the part of the space nearer to it
//	than to any other point, repeatedly, which spreads the points evenly.  Distances
//	are measured in the space itself, so a point near a face also competes with
//	the images of the points in the neighboring tiles.
//
//	The random numbers come from SplitMix64, so the points depend only on the seed.
//
//	Added December 2026 (version 6.3):  more than MAX_SCATTERED_OBJECTS points get spread
//	evenly by Mitchell's best candidate instead, since Lloyd's method would take seconds
//	for a thousand points and give each only a few samples.  Each point in turn is the one,
//	of BEST_CANDIDATES random points of the domain, farthest from the points already
//	placed and their images across the faces, and from its own images, so that it keeps
//	away from a mirror face too.  The points then keep apart from one another as Lloyd's do,
//	though less regularly.

#define SCATTER_MAX_TRIES_PER_POINT	10000
#define LLOYD_SAMPLES				4000
#define LLOYD_ITERATIONS			15
#define LLOYD_MAX_IMAGES			(1 + MAX_FACE_CENTERS)
#define BEST_CANDIDATES				12

uint64_t SplitMix64(
	uint64_t	*aState)
{
	uint64_t	z;

	z = (*aState += 0x9E3779B97F4A7C15ull);
	z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
	z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
	return z ^ (z >> 31);
}

double RandomFraction(
	uint64_t	*aState)	//	uniform in [0, 1)
{
	return (double)(SplitMix64(aState) >> 11) * (1.0 / 9007199254740992.0);
}

static double BallVolumeShape(
	SpaceType	aSpaceType,
	double		r)
{
	//	The volume of a ball of radius r, up to a constant factor.
	switch (aSpaceType)
	{
		case SpaceHyperbolic:	return sinh(2.0*r) - 2.0*r;
		case SpaceSpherical:	return 2.0*r - sin(2.0*r);
		default:				return r*r*r;
	}
}

static double RadiusOfVolumeFraction(
	SpaceType	aSpaceType,
	double		aMaxRadius,
	double		aFraction)
{
	//	The radius r at which the ball holds aFraction of the volume
	//	of the ball of radius aMaxRadius (by bisection; the volume grows with r).
	double			theTarget,
					theLow,
					theHigh,
					theMiddle;
	unsigned int	i;

	if (aSpaceType == SpaceFlat)
		return aMaxRadius * cbrt(aFraction);

	theTarget	= aFraction * BallVolumeShape(aSpaceType, aMaxRadius);
	theLow		= 0.0;
	theHigh		= aMaxRadius;
	for (i = 0; i < 60; i++)
	{
		theMiddle = 0.5 * (theLow + theHigh);
		if (BallVolumeShape(aSpaceType, theMiddle) < theTarget)
			theLow	= theMiddle;
		else
			theHigh	= theMiddle;
	}
	return 0.5 * (theLow + theHigh);
}

static void RandomPointInBall(
	SpaceType	aSpaceType,
	double		aMaxRadius,
	uint64_t	*aState,
	Vector		*aPoint)	//	output, normalized relative to aSpaceType
{
	double	z,
			phi,
			s,
			r,
			theSine,
			theCosine;

	//	A direction uniform on the 2-sphere, and a radius
	//	at a uniformly chosen fraction of the ball's volume.
	z	= 2.0 * RandomFraction(aState) - 1.0;
	phi	= 2.0 * PI * RandomFraction(aState);
	s	= sqrt(fmax(0.0, 1.0 - z*z));
	r	= RadiusOfVolumeFraction(aSpaceType, aMaxRadius, RandomFraction(aState));

	switch (aSpaceType)
	{
		case SpaceHyperbolic:	theSine = sinh(r);	theCosine = cosh(r);	break;
		case SpaceSpherical:	theSine = sin(r);	theCosine = cos(r);		break;
		default:				theSine = r;		theCosine = 1.0;		break;
	}
	aPoint->v[0] = theSine * s * cos(phi);
	aPoint->v[1] = theSine * s * sin(phi);
	aPoint->v[2] = theSine * z;
	aPoint->v[3] = theCosine;
}

bool DirichletDomainContainsPoint(
	DirichletDomain	*aDirichletDomain,	//	NULL for the 3-sphere and projective 3-space
	Vector			*aPoint)
{
	HEFace	*theFace;

	if (aDirichletDomain == NULL)
		return true;

	for (	theFace = aDirichletDomain->itsFaceList;
			theFace != NULL;
			theFace = theFace->itsNext)
	{
		if (VectorDotProduct(&theFace->itsHalfspace, aPoint) > 0.0)
			return false;
	}

	return true;
}

static void BringIntoDirichletDomain(
	DirichletDomain	*aDirichletDomain,
	SpaceType		aSpaceType,
	Vector			*aPoint)	//	input and output
{
	//	A point beyond a face lies in the neighboring tile, the image of the domain
	//	under the face's matrix M, so its image under M^-1 lies nearer the domain.
	HEFace			*theFace,
					*theWorstFace;
	double			theValue,
					theWorstValue;
	Matrix			theInverse;
	unsigned int	i;

	if (aDirichletDomain == NULL)
		return;

	for (i = 0; i < 16; i++)
	{
		theWorstFace	= NULL;
		theWorstValue	= 0.0;
		for (	theFace = aDirichletDomain->itsFaceList;
				theFace != NULL;
				theFace = theFace->itsNext)
		{
			theValue = VectorDotProduct(&theFace->itsHalfspace, aPoint);
			if (theValue > theWorstValue)
			{
				theWorstValue	= theValue;
				theWorstFace	= theFace;
			}
		}
		if (theWorstFace == NULL)
			return;

		MatrixGeometricInverse(&theWorstFace->itsMatrix, &theInverse);
		VectorTimesMatrix(aPoint, &theInverse, aPoint);
		VectorNormalize(aPoint, aSpaceType, aPoint);
	}
}

static double Closeness(
	SpaceType	aSpaceType,
	Vector		*a,
	Vector		*b)
{
	//	Larger for nearer points:  cos d (spherical), -d^2 (flat), -cosh d (hyperbolic).
	double	dx,
			dy,
			dz;

	switch (aSpaceType)
	{
		case SpaceSpherical:
			return a->v[0]*b->v[0] + a->v[1]*b->v[1] + a->v[2]*b->v[2] + a->v[3]*b->v[3];
		case SpaceHyperbolic:
			return a->v[0]*b->v[0] + a->v[1]*b->v[1] + a->v[2]*b->v[2] - a->v[3]*b->v[3];
		default:
			dx = a->v[0] - b->v[0];
			dy = a->v[1] - b->v[1];
			dz = a->v[2] - b->v[2];
			return -(dx*dx + dy*dy + dz*dz);
	}
}

static ErrorText RandomPointsInDomain(
	DirichletDomain	*aDirichletDomain,
	SpaceType		aSpaceType,
	unsigned int	aNumPoints,
	uint64_t		*aState,
	Vector			*somePoints)	//	output
{
	double			theRadius;
	unsigned int	i,
					theTries;

	theRadius = DirichletDomainOutradius(aDirichletDomain);
	if (aSpaceType == SpaceSpherical && theRadius > PI)
		theRadius = PI;
	if ( ! (theRadius > 0.0) )
		return u"The Dirichlet domain has no size.";

	for (i = 0; i < aNumPoints; i++)
	{
		for (theTries = 0; ; theTries++)
		{
			if (theTries >= SCATTER_MAX_TRIES_PER_POINT)
				return u"Couldn't find points inside the Dirichlet domain.";
			RandomPointInBall(aSpaceType, theRadius, aState, &somePoints[i]);
			if (DirichletDomainContainsPoint(aDirichletDomain, &somePoints[i]))
				break;
		}
	}

	return NULL;
}

static ErrorText SpreadByBestCandidate(
	DirichletDomain	*aDirichletDomain,		//	NULL for the 3-sphere and projective 3-space
	SpaceType		aSpaceType,
	unsigned int	aNumPoints,
	uint64_t		*aState,
	Vector			*somePoints)			//	output
{
	//	Added December 2026 (version 6.3):  see above.
	ErrorText		theErrorMessage	= NULL;
	Matrix			*theTransforms	= NULL;
	Vector			*theImages		= NULL,	//	the placed points' images, point by point
					theCandidate,
					theOwnImage;
	unsigned int	theNumTransforms,
					i,
					j,
					c,
					t;
	double			theNearest,
					theBestNearest,
					theCloseness;
	HEFace			*theFace;

	theTransforms	= (Matrix *) GET_MEMORY(LLOYD_MAX_IMAGES * sizeof(Matrix));
	theImages		= (Vector *) GET_MEMORY((size_t) LLOYD_MAX_IMAGES * aNumPoints * sizeof(Vector));
	if (theTransforms == NULL || theImages == NULL)
	{
		theErrorMessage = u"Couldn't get memory to spread the points evenly.";
		goto CleanUpSpreadByBestCandidate;
	}

	MatrixIdentity(&theTransforms[0]);
	theNumTransforms = 1;
	if (aDirichletDomain != NULL)
	{
		for (	theFace = aDirichletDomain->itsFaceList;
				theFace != NULL && theNumTransforms < LLOYD_MAX_IMAGES;
				theFace = theFace->itsNext)
		{
			theTransforms[theNumTransforms++] = theFace->itsMatrix;
		}
	}

	for (i = 0; i < aNumPoints; i++)
	{
		//	Each point the best of the candidates.
		theBestNearest = INFINITY;
		for (c = 0; c < BEST_CANDIDATES; c++)
		{
			theErrorMessage = RandomPointsInDomain(aDirichletDomain, aSpaceType, 1, aState, &theCandidate);
			if (theErrorMessage != NULL)
				goto CleanUpSpreadByBestCandidate;
			theNearest = -INFINITY;	//	the closeness of the nearest placed point or image, or own image
			for (t = 1; t < theNumTransforms; t++)
			{
				VectorTimesMatrix(&theCandidate, &theTransforms[t], &theOwnImage);
				theCloseness = Closeness(aSpaceType, &theCandidate, &theOwnImage);
				if (theCloseness > theNearest)
					theNearest = theCloseness;
			}
			for (j = 0; j < i * theNumTransforms; j++)
			{
				theCloseness = Closeness(aSpaceType, &theCandidate, &theImages[j]);
				if (theCloseness > theNearest)
					theNearest = theCloseness;
			}
			if (c == 0 || theNearest < theBestNearest)
			{
				theBestNearest	= theNearest;
				somePoints[i]	= theCandidate;
			}
		}
		for (t = 0; t < theNumTransforms; t++)
			VectorTimesMatrix(&somePoints[i], &theTransforms[t], &theImages[i * theNumTransforms + t]);
	}

CleanUpSpreadByBestCandidate:

	FREE_MEMORY_SAFELY(theTransforms);
	FREE_MEMORY_SAFELY(theImages);

	return theErrorMessage;
}

ErrorText MakeScatterPoints(
	DirichletDomain	*aDirichletDomain,		//	NULL for the 3-sphere and projective 3-space
	SpaceType		aSpaceType,
	unsigned int	aNumPoints,
	bool			anEvenlySpreadFlag,
	unsigned int	aSeed,
	Vector			*somePoints)			//	output, room for aNumPoints
{
	ErrorText		theErrorMessage	= NULL;
	uint64_t		theState;
	Vector			*theSamples		= NULL,
					*theImages		= NULL,
					*theSums		= NULL;
	Matrix			*theTransforms	= NULL,
					*theInverses	= NULL;
	unsigned int	*theCounts		= NULL,
					theNumTransforms,
					theIteration,
					i,
					j,
					k,
					theBestPoint,
					theBestTransform;
	HEFace			*theFace;
	double			theCloseness,
					theBestCloseness;
	Vector			theMappedSample;

	if (aNumPoints == 0)
		return NULL;
	if (aSpaceType != SpaceSpherical && aSpaceType != SpaceFlat && aSpaceType != SpaceHyperbolic)
		return u"No space is loaded.";

	theState = 0x5851F42D4C957F2Dull ^ (uint64_t) aSeed;

	theErrorMessage = RandomPointsInDomain(aDirichletDomain, aSpaceType, aNumPoints, &theState, somePoints);
	if (theErrorMessage != NULL || ! anEvenlySpreadFlag || aNumPoints < 2)
		goto CleanUpMakeScatterPoints;

	//	Version 6.3:  many points by the best candidate (see above)
	if (aNumPoints > MAX_SCATTERED_OBJECTS)
	{
		theErrorMessage = SpreadByBestCandidate(aDirichletDomain, aSpaceType, aNumPoints, &theState, somePoints);
		goto CleanUpMakeScatterPoints;
	}

	//	Lloyd's method.  The transforms are the identity and the face pairings,
	//	whose images of the points are the points of the neighboring tiles.
	theSamples		= (Vector *)		GET_MEMORY(LLOYD_SAMPLES * sizeof(Vector));
	theTransforms	= (Matrix *)		GET_MEMORY(LLOYD_MAX_IMAGES * sizeof(Matrix));
	theInverses		= (Matrix *)		GET_MEMORY(LLOYD_MAX_IMAGES * sizeof(Matrix));
	theImages		= (Vector *)		GET_MEMORY(LLOYD_MAX_IMAGES * aNumPoints * sizeof(Vector));
	theSums			= (Vector *)		GET_MEMORY(aNumPoints * sizeof(Vector));
	theCounts		= (unsigned int *)	GET_MEMORY(aNumPoints * sizeof(unsigned int));
	if (theSamples == NULL || theTransforms == NULL || theInverses == NULL
	 || theImages == NULL || theSums == NULL || theCounts == NULL)
	{
		theErrorMessage = u"Couldn't get memory to spread the points evenly.";
		goto CleanUpMakeScatterPoints;
	}

	theErrorMessage = RandomPointsInDomain(aDirichletDomain, aSpaceType, LLOYD_SAMPLES, &theState, theSamples);
	if (theErrorMessage != NULL)
		goto CleanUpMakeScatterPoints;

	MatrixIdentity(&theTransforms[0]);
	MatrixIdentity(&theInverses[0]);
	theNumTransforms = 1;
	if (aDirichletDomain != NULL)
	{
		for (	theFace = aDirichletDomain->itsFaceList;
				theFace != NULL && theNumTransforms < LLOYD_MAX_IMAGES;
				theFace = theFace->itsNext)
		{
			theTransforms[theNumTransforms] = theFace->itsMatrix;
			MatrixGeometricInverse(&theFace->itsMatrix, &theInverses[theNumTransforms]);
			theNumTransforms++;
		}
	}

	for (theIteration = 0; theIteration < LLOYD_ITERATIONS; theIteration++)
	{
		for (j = 0; j < theNumTransforms; j++)
			for (k = 0; k < aNumPoints; k++)
				VectorTimesMatrix(&somePoints[k], &theTransforms[j], &theImages[j*aNumPoints + k]);

		for (k = 0; k < aNumPoints; k++)
		{
			for (i = 0; i < 4; i++)
				theSums[k].v[i] = 0.0;
			theCounts[k] = 0;
		}

		//	Give each sample to the nearest point or image of a point,
		//	carried back to that point's own tile.
		for (i = 0; i < LLOYD_SAMPLES; i++)
		{
			theBestCloseness	= -INFINITY;
			theBestPoint		= 0;
			theBestTransform	= 0;
			for (j = 0; j < theNumTransforms; j++)
				for (k = 0; k < aNumPoints; k++)
				{
					theCloseness = Closeness(aSpaceType, &theSamples[i], &theImages[j*aNumPoints + k]);
					if (theCloseness > theBestCloseness)
					{
						theBestCloseness	= theCloseness;
						theBestPoint		= k;
						theBestTransform	= j;
					}
				}

			VectorTimesMatrix(&theSamples[i], &theInverses[theBestTransform], &theMappedSample);
			for (j = 0; j < 4; j++)
				theSums[theBestPoint].v[j] += theMappedSample.v[j];
			theCounts[theBestPoint]++;
		}

		//	Move each point to the center of mass of its samples, back in the domain.
		for (k = 0; k < aNumPoints; k++)
		{
			if (theCounts[k] == 0)
				continue;
			if (aSpaceType == SpaceFlat)
			{
				for (j = 0; j < 3; j++)
					theSums[k].v[j] /= theCounts[k];
				theSums[k].v[3] = 1.0;
			}
			if (VectorNormalize(&theSums[k], aSpaceType, &theSums[k]) != NULL)
				continue;
			somePoints[k] = theSums[k];
			BringIntoDirichletDomain(aDirichletDomain, aSpaceType, &somePoints[k]);
		}
	}

CleanUpMakeScatterPoints:

	FREE_MEMORY_SAFELY(theSamples);
	FREE_MEMORY_SAFELY(theTransforms);
	FREE_MEMORY_SAFELY(theInverses);
	FREE_MEMORY_SAFELY(theImages);
	FREE_MEMORY_SAFELY(theSums);
	FREE_MEMORY_SAFELY(theCounts);

	return theErrorMessage;
}

uint64_t TileHash(
	Matrix	*aTileMatrix)
{
	//	A number for a tile's choice of scattered objects, from the image of the basepoint
	//	(the matrix's last row), rounded to 1e-4 of its size, so that the same tile
	//	gets the same number in every tiling that contains it, whatever the rounding
	//	errors of the search that found it.  (Corrected November 2026, version 6:
	//	far tiles in nearly the same direction from the basepoint may share a number,
	//	since the rounding is relative to the size;  they then share a pattern, which
	//	does no harm, but the number doesn't identify a tile.)
	double			theScale;
	uint64_t		theHash,
					theState;
	unsigned int	i;

	theScale	= 1.0e4 / (1.0 + fabs(aTileMatrix->m[3][3]));
	theHash		= 0xCBF29CE484222325ull;
	for (i = 0; i < 4; i++)
	{
		theState	= theHash ^ (uint64_t)(int64_t) llround(aTileMatrix->m[3][i] * theScale);
		theHash		= SplitMix64(&theState);
	}

	return theHash;
}

unsigned int ScatterPoolIndex(
	uint64_t		aTileHash,
	unsigned int	anObjectIndex)	//	0 to MAX_SCATTERED_OBJECTS - 1 (version 6.3:  MAX_DENSE_OBJECTS - 1)
{
	//	The anObjectIndex-th pool point for the tile.  Because the step is odd
	//	and SCATTER_POOL_SIZE is a power of 2, a tile's points are all different.
	unsigned int	theStart,
					theStep;

	theStart	= (unsigned int)( aTileHash        & (SCATTER_POOL_SIZE - 1));
	theStep		= (unsigned int)((aTileHash >> 32) & (SCATTER_POOL_SIZE - 1)) | 1u;

	return (theStart + anObjectIndex * theStep) & (SCATTER_POOL_SIZE - 1);
}

uint32_t TileScatterSeed(
	Matrix	*aTileMatrix)
{
	//	The start and step that ScatterPoolIndex() uses for the tile, packed for the GPU
	//	(see ObjectPlacementData in CurvedSpacesGPUDefinitions.h):  the start
	//	in the low 16 bits, the step in the high 16 bits.
	uint64_t	theHash;

	theHash = TileHash(aTileMatrix);

	return (uint32_t)( theHash        & (SCATTER_POOL_SIZE - 1))
		 | (uint32_t)(((theHash >> 32) & (SCATTER_POOL_SIZE - 1)) | 1u) << 16;
}


#pragma mark -
#pragma mark Tile fill (added December 2026, version 6.1)

//	Which tiles show their objects, and how many of each kind several per tile
//	(see the comments on itsFillPercent in ModelData, and FillFraction() and
//	SeveralCap() in CurvedSpacesOptions.c).
//
//	Each tile has two numbers, both fixed by the tile itself, so that the same tile
//	gets the same numbers in the full tiling, the telescope's and the deep tiling's
//	horn, whatever the rounding errors of the searches that found it:
//
//		- its random number u, from FillHash() of the image of the basepoint, rounded
//		  to a grid of spacing FILL_GRID_FRACTION times the smallest distance from the
//		  basepoint to its images across the faces (TileFillResolution()).  Unlike
//		  TileHash()'s rounding, this one stays finer than the spacing of the tiles
//		  at every distance, so different tiles get different hashes.
//
//		- its even number v = (r + u2) / (k + 1), where k is the number of faces,
//		  r the number of the tile's k neighbors across them whose hashes are smaller
//		  than its own, and u2 another uniform number from the hash.  v is uniform
//		  from 0 to 1 like u, but neighbors' values repel one another:  a tile with
//		  v < 1/(k + 1) has the smallest hash among its neighbors, so no two such tiles
//		  are neighbors.  Filling the tiles with v below the fraction wanted therefore
//		  spreads the filled tiles more evenly than filling those with u below it.
//
//	Both are stored as 16-bit numbers in itsFillNumbers (u low, v high), computed when
//	first needed.  A tile is filled when its number, plus 1/2, over 65536, is less than
//	the fraction filled at its distance from the start;  the tile at the start always is.
//	A filled tile's numbers several per tile take a scatter factor and roundings from
//	random numbers seeded by u alone, so that they stay the same whether the tiles
//	are filled at random or evenly.

#define FILL_GRID_FRACTION		0.02
#define FILL_CELLS_PER_TASK		0x4000
#define FILL_START_DISTANCE		1.0e-9	//	the tile at the start, always filled

static uint64_t FillHash(
	const Vector	*aPoint,
	double			anInverseSpacing)
{
	uint64_t		theHash,
					theState;
	unsigned int	i;

	theHash = 0x84222325CBF29CE4ull;
	for (i = 0; i < 4; i++)
	{
		theState	= theHash ^ (uint64_t)(int64_t) llround(aPoint->v[i] * anInverseSpacing);
		theHash		= SplitMix64(&theState);
	}

	return theHash;
}

double TileFillResolution(
	MatrixList	*aFacePairings)
{
	//	The spacing of FillHash()'s grid:  FILL_GRID_FRACTION times the smallest distance,
	//	in the coordinates themselves, from the basepoint (0,0,0,1) to its images across
	//	the faces.  No two images of the basepoint come nearer one another in these
	//	coordinates than 2 sinh(s/2), s being the smallest distance between them in space,
	//	which is at most √(cosh s) times smaller than the distance to the nearest image.
	double			theSmallest,
					theSquare,
					x;
	unsigned int	i,
					j;

	theSmallest = 0.0;
	if (aFacePairings != NULL)
	{
		for (i = 0; i < aFacePairings->itsNumMatrices; i++)
		{
			theSquare = 0.0;
			for (j = 0; j < 4; j++)
			{
				x = aFacePairings->itsMatrices[i].m[3][j] - (j == 3 ? 1.0 : 0.0);
				theSquare += x * x;
			}
			if (theSquare > 0.0 && (theSmallest == 0.0 || theSquare < theSmallest * theSmallest))
				theSmallest = sqrt(theSquare);
		}
	}

	return (theSmallest > 0.0 ? FILL_GRID_FRACTION * theSmallest : 1.0e-3);
}

void TileFillNumbers(
	const Vector	*aCellCenter,		//	the image of the basepoint
	const Matrix	*aCellMatrix,
	MatrixList		*aFacePairings,		//	may be NULL
	double			aResolution,		//	see TileFillResolution()
	bool			anEvenFlag,			//	the even number too?
	uint32_t		*someNumbers)		//	input and output:  u in the low 16 bits, v in the high 16
{
	double			theInverseSpacing,
					theEven;
	uint64_t		theHash;
	unsigned int	theRank,
					theNumNeighbors,
					i;
	Vector			theNeighborPoint,
					theNeighborCenter;

	theInverseSpacing	= 1.0 / aResolution;
	theHash				= FillHash(aCellCenter, theInverseSpacing);
	*someNumbers		= (*someNumbers & 0xFFFF0000u) | (uint32_t)(theHash >> 48);

	if ( ! anEvenFlag )
		return;

	//	The neighbor across face i has the matrix g_i M, so its center is the face pairing's
	//	image of the basepoint (its last row) times M.
	theRank			= 0;
	theNumNeighbors	= 0;
	if (aFacePairings != NULL)
	{
		for (i = 0; i < aFacePairings->itsNumMatrices; i++)
		{
			theNeighborPoint = (Vector){{	aFacePairings->itsMatrices[i].m[3][0],
											aFacePairings->itsMatrices[i].m[3][1],
											aFacePairings->itsMatrices[i].m[3][2],
											aFacePairings->itsMatrices[i].m[3][3]}};
			VectorTimesMatrix(&theNeighborPoint, (Matrix *) aCellMatrix, &theNeighborCenter);
			if (FillHash(&theNeighborCenter, theInverseSpacing) < theHash)
				theRank++;
			theNumNeighbors++;
		}
	}
	theEven = ((double) theRank + ((double)((theHash >> 32) & 0xFFFF) + 0.5) / 65536.0) / (double)(theNumNeighbors + 1);
	theEven = floor(theEven * 65536.0);
	if (theEven > 65535.0)
		theEven = 65535.0;
	if (theEven < 0.0)
		theEven = 0.0;
	*someNumbers = (*someNumbers & 0x0000FFFFu) | ((uint32_t) theEven << 16);
}

//	Added December 2026 (version 6.1):  each row of objects its own fill (see ObjectSettings).
//	The rows that share tile numbers (group 0, FILL_TILES_SHARED) use the numbers above.
//	A row with numbers of its own (group g = 1 + the row) uses the tile's random number u_g
//	from GroupHash() of FillHash(), and its even number v_g, computed as above from the
//	neighbors' GroupHash() and kept in the honeycomb's itsFillGroupEven[g].  A row the same
//	as another uses that row's group (see FillGroup()).  The numbers several per tile take their
//	scatter factor and their roundings from a random stream of the row's group, so that the rows
//	that share tiles also share each tile's richness:  group 0's stream is seeded by u, as
//	before, and the others' by GroupHash().  Each row takes the stream's (1 + r)-th number for
//	its rounding (r its place among the rows of several per tile), so that its numbers depend
//	only on its own settings and its group.

static uint64_t GroupHash(
	uint64_t		aHash,
	unsigned int	aGroup)
{
	uint64_t	theState;

	theState = aHash ^ ((uint64_t) aGroup * 0xD1B54A32D192ED03ull);
	return SplitMix64(&theState);
}

unsigned int TileFillCount(
	uint64_t		aFillWord,
	unsigned int	aRow)	//	0 to MAX_SEVERAL_KINDS - 1
{
	//	How many objects row aRow of several per tile shows in the tile.
	if (aRow >= MAX_SEVERAL_KINDS || (aFillWord & TILE_FILL_EMPTY) != 0)
		return 0;
	if (aRow < 4)
		return (unsigned int)(aFillWord >> (TILE_FILL_COUNT_BITS * aRow)) & TILE_FILL_COUNT_MASK;
	return (unsigned int)(aFillWord >> (32 + TILE_FILL_COUNT_BITS * (aRow - 4))) & TILE_FILL_COUNT_MASK;
}

bool TileFillRowEmpty(
	uint64_t	aFillWord,
	ObjectSlot	aSlot)
{
	//	Does the tile leave out aSlot's objects?
	if ((aFillWord & TILE_FILL_EMPTY) != 0)
		return true;
	if ((unsigned int) aSlot < (unsigned int) ObjectSlotSeveral)
		return (aFillWord & ((uint64_t) 1 << (TILE_FILL_ROW_EMPTY_BIT + (unsigned int) aSlot))) != 0;
	if (IsSeveralSlot(aSlot))
		return TileFillCount(aFillWord, aSlot - ObjectSlotSeveral) == 0;
	return false;
}

unsigned int CellSeveralCount(
	Honeycomb		*aHoneycomb,
	unsigned int	aCell,
	unsigned int	aRow)	//	0 to MAX_SEVERAL_KINDS - 1
{
	//	Added December 2026 (version 6.3):  how many objects row aRow of several per tile shows
	//	in the honeycomb's cell aCell while the tiles differ (see RefreshTileFill()):  the number
	//	in the honeycomb's itsFillCounts[] for a row that may show more than TILE_FILL_COUNT_MASK,
	//	otherwise the one in the cell's itsFillWord.
	uint16_t	*theCounts;

	if (aRow >= MAX_SEVERAL_KINDS || aCell >= aHoneycomb->itsNumCells)
		return 0;
	theCounts = aHoneycomb->itsFillCounts[ObjectSlotSeveral + aRow];
	if (theCounts != NULL)
		return ((aHoneycomb->itsCells[aCell].itsFillWord & TILE_FILL_EMPTY) != 0 ? 0 : theCounts[aCell]);
	return TileFillCount(aHoneycomb->itsCells[aCell].itsFillWord, aRow);
}

void WriteWideFills(
	Honeycomb		*aHoneycomb,
	unsigned int	aRow,					//	0 to MAX_SEVERAL_KINDS - 1
	unsigned int	aNumTiles,				//	the nearest tiles kept in view that the draws take (see CutDenseRows())
	ImageParity		aViewParity,			//	the view matrix's
	uint32_t		(*somePlainFills)[2],	//	output:  the plain tiles among them, near to far
	uint32_t		(*someReflectedFills)[2],	//	output:  the reflected tiles among them, near to far
	uint32_t		(*someFullFills)[2])	//	output:  all of them, far to near
{
	//	Added December 2026 (version 6.3.12):  for the GPU functions' GPU_TILE_FILL_WIDE, which a draw
	//	of a row of several per tile that may show more than TILE_FILL_COUNT_MASK objects in a tile asks
	//	for, each of the nearest aNumTiles tiles kept in view (after CullAndSortVisibleCells() and
	//	RefreshTileFill()) gets the row's number in full in x, 0 when the tile is empty, and 0 in y,
	//	in the three orders of the tiles' matrices.  The arrays hold aNumTiles entries together.
	unsigned int	theNumPlain,
					theNumReflected,
					theCount,
					i;
	Honeycell		*theCell;

	if (aNumTiles > aHoneycomb->itsNumVisibleCells)
		aNumTiles = aHoneycomb->itsNumVisibleCells;

	theNumPlain		= 0;
	theNumReflected	= 0;
	for (i = 0; i < aNumTiles; i++)
	{
		theCell		= aHoneycomb->itsVisibleCells[i];
		theCount	= CellSeveralCount(aHoneycomb, (unsigned int) (theCell - aHoneycomb->itsCells), aRow);
		if (theCell->itsMatrix.itsParity == aViewParity)
		{
			somePlainFills[theNumPlain][0] = theCount;
			somePlainFills[theNumPlain][1] = 0;
			theNumPlain++;
		}
		else
		{
			someReflectedFills[theNumReflected][0] = theCount;
			someReflectedFills[theNumReflected][1] = 0;
			theNumReflected++;
		}
		someFullFills[aNumTiles - 1 - i][0] = theCount;
		someFullFills[aNumTiles - 1 - i][1] = 0;
	}
}

static unsigned int TileFillCountShift(
	unsigned int	aRow)
{
	return (aRow < 4 ? TILE_FILL_COUNT_BITS * aRow : 32 + TILE_FILL_COUNT_BITS * (aRow - 4));
}

static double CellDistanceFromStart(
	const Vector	*aCellCenter,
	SpaceType		aSpaceType)
{
	switch (aSpaceType)
	{
		case SpaceSpherical:	return acos(fmin(fmax(aCellCenter->v[3], -1.0), 1.0));
		case SpaceFlat:			return sqrt(aCellCenter->v[0] * aCellCenter->v[0]
										  + aCellCenter->v[1] * aCellCenter->v[1]
										  + aCellCenter->v[2] * aCellCenter->v[2]);
		case SpaceHyperbolic:	return acosh(fmax(aCellCenter->v[3], 1.0));
		default:				return 0.0;
	}
}

static void MixIntoSignature(
	uint64_t	*aSignature,
	uint64_t	aValue)
{
	uint64_t	theState;

	theState	= *aSignature ^ aValue;
	*aSignature	= SplitMix64(&theState);
}

static uint64_t DoubleBits(
	double	aValue)
{
	uint64_t	theBits;

	memcpy(&theBits, &aValue, sizeof(theBits));
	return theBits;
}

uint64_t TileFillSignature(
	ModelData	*md)
{
	//	A number for everything the cells' itsFillWord depends on, never 0.
	uint64_t				theSignature;
	unsigned int			s;
	bool					theEvenlyFlag;
	const ObjectSettings	*theRow;

	theSignature = 0x2545F4914F6CDD1Dull;
	MixIntoSignature(&theSignature, (uint64_t) md->itsSpaceType);
	MixIntoSignature(&theSignature, (uint64_t) SeveralKindsPresent(md));
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		theRow = &md->itsObjects[s];
		MixIntoSignature(&theSignature, (uint64_t) ObjectIsShown(md, (ObjectSlot) s));
		if ( ! ObjectIsShown(md, (ObjectSlot) s) )
			continue;
		MixIntoSignature(&theSignature, DoubleBits(theRow->itsFillPercent));
		MixIntoSignature(&theSignature, DoubleBits(theRow->itsFillFarPercent));
		MixIntoSignature(&theSignature, DoubleBits(theRow->itsFillDistance));
		MixIntoSignature(&theSignature, (uint64_t) theRow->itsFillTrend);
		MixIntoSignature(&theSignature, (uint64_t) FillGroup(md, (ObjectSlot) s, &theEvenlyFlag));
		MixIntoSignature(&theSignature, (uint64_t) theEvenlyFlag);
		if (IsSeveralSlot((ObjectSlot) s))
		{
			MixIntoSignature(&theSignature, (uint64_t) theRow->itsCount);
			MixIntoSignature(&theSignature, (uint64_t) SeveralCount(md, (ObjectSlot) s));	//	version 6.3:  as the view draws it
			MixIntoSignature(&theSignature, (uint64_t) SeveralCap(md, (ObjectSlot) s));
			MixIntoSignature(&theSignature, (uint64_t) theRow->itsCountTrend);
			MixIntoSignature(&theSignature, DoubleBits(theRow->itsCountFarFactor));
			MixIntoSignature(&theSignature, DoubleBits(theRow->itsCountDistance));
			MixIntoSignature(&theSignature, (uint64_t) theRow->itsCountScatter);
		}
	}

	return theSignature | 1;
}

typedef struct
{
	bool			itsShown,			//	does the row count at all?
					itsFillVaries,
					itsCountsVary,
					itsEvenlyFlag;		//	fill by the group's even numbers?
	unsigned int	itsGroup,
					itsCount,			//	several per tile:  the row's count
					itsCap;				//		and the most it may show
	CountScatter	itsScatter;
} RowFillPlan;

typedef struct
{
	ModelData		*itsModelData;		//	read only
	Honeycomb		*itsHoneycomb;
	MatrixList		*itsFacePairings;
	double			itsResolution;
	bool			itsRandomWanted,	//	compute group 0's random numbers?
					itsEvenWanted,		//	compute group 0's even numbers?
					itsHashWanted,		//	compute the cells' hashes, for the other groups?
					itsNeighborsWanted,	//	the neighbors' hashes too, for the other groups' even numbers?
					itsGroupUsed[MAX_FILL_GROUPS],
					itsGroupStream[MAX_FILL_GROUPS],	//	does some row of the group need its random stream?
					itsGroupEvenToMake[MAX_FILL_GROUPS];
	RowFillPlan		itsRows[NUM_OBJECT_SLOTS];
} TileFillJob;

static void TileFillTask(
	void			*aJob,
	unsigned int	aTask)
{
	TileFillJob		*theJob			= (TileFillJob *) aJob;
	ModelData		*md				= theJob->itsModelData;
	Honeycomb		*theHoneycomb	= theJob->itsHoneycomb;
	unsigned int	theStart		= aTask * FILL_CELLS_PER_TASK,
					theEnd			= theStart + FILL_CELLS_PER_TASK,
					theNumFaces		= 0,
					theNumber,
					theCount,
					theRank,
					i,
					f,
					g,
					r,
					s;
	Honeycell		*theCell;
	double			theDistance,
					theMean,
					theEven,
					theInverseSpacing,
					theUniforms[MAX_FILL_GROUPS],
					theRoundings[MAX_FILL_GROUPS][MAX_SEVERAL_KINDS];
	uint64_t		theHash			= 0,
					theOwnHash,
					theState,
					*theNeighborHashes	= NULL,
					theWord;
	unsigned int	theRandom[MAX_FILL_GROUPS],
					theEvenNumbers[MAX_FILL_GROUPS];
	bool			theFilledFlag,
					theAnyShownFlag;
	Vector			theNeighborPoint,
					theNeighborCenter;
	const RowFillPlan	*thePlan;

	if (theEnd > theHoneycomb->itsNumCells)
		theEnd = theHoneycomb->itsNumCells;
	theInverseSpacing = 1.0 / theJob->itsResolution;
	if (theJob->itsNeighborsWanted && theJob->itsFacePairings != NULL && theJob->itsFacePairings->itsNumMatrices > 0)
	{
		theNumFaces			= theJob->itsFacePairings->itsNumMatrices;
		theNeighborHashes	= (uint64_t *) GET_MEMORY(theNumFaces * sizeof(uint64_t));
		if (theNeighborHashes == NULL)
			theNumFaces = 0;
	}

	for (i = theStart; i < theEnd; i++)
	{
		theCell = &theHoneycomb->itsCells[i];

		//	group 0's numbers, kept in the cell
		if (theJob->itsRandomWanted || theJob->itsEvenWanted)
			TileFillNumbers(&theCell->itsCellCenterInWorldSpace, &theCell->itsMatrix,
							theJob->itsFacePairings, theJob->itsResolution,
							theJob->itsEvenWanted, &theCell->itsFillNumbers);

		//	the other groups' numbers
		if (theJob->itsHashWanted)
			theHash = FillHash(&theCell->itsCellCenterInWorldSpace, theInverseSpacing);
		if (theJob->itsNeighborsWanted)
		{
			for (f = 0; f < theNumFaces; f++)
			{
				theNeighborPoint = (Vector){{	theJob->itsFacePairings->itsMatrices[f].m[3][0],
												theJob->itsFacePairings->itsMatrices[f].m[3][1],
												theJob->itsFacePairings->itsMatrices[f].m[3][2],
												theJob->itsFacePairings->itsMatrices[f].m[3][3]}};
				VectorTimesMatrix(&theNeighborPoint, &theCell->itsMatrix, &theNeighborCenter);
				theNeighborHashes[f] = FillHash(&theNeighborCenter, theInverseSpacing);
			}
			for (g = 1; g < MAX_FILL_GROUPS; g++)
			{
				if ( ! theJob->itsGroupEvenToMake[g] )
					continue;
				theOwnHash	= GroupHash(theHash, g);
				theRank		= 0;
				for (f = 0; f < theNumFaces; f++)
					if (GroupHash(theNeighborHashes[f], g) < theOwnHash)
						theRank++;
				theEven = ((double) theRank + ((double)((theOwnHash >> 32) & 0xFFFF) + 0.5) / 65536.0) / (double)(theNumFaces + 1);
				theEven = floor(theEven * 65536.0);
				theHoneycomb->itsFillGroupEven[g][i] = (uint16_t)(theEven > 65535.0 ? 65535.0 : (theEven < 0.0 ? 0.0 : theEven));
			}
		}

		theDistance = CellDistanceFromStart(&theCell->itsCellCenterInWorldSpace, md->itsSpaceType);

		for (g = 0; g < MAX_FILL_GROUPS; g++)
		{
			if ( ! theJob->itsGroupUsed[g] )
				continue;
			if (g == 0)
			{
				theRandom[0]		= theCell->itsFillNumbers & 0xFFFFu;
				theEvenNumbers[0]	= theCell->itsFillNumbers >> 16;
				theState			= 0x9E3779B97F4A7C15ull ^ (uint64_t) theRandom[0];
			}
			else
			{
				theOwnHash			= GroupHash(theHash, g);
				theRandom[g]		= (unsigned int)(theOwnHash >> 48);
				theEvenNumbers[g]	= (theHoneycomb->itsFillGroupEven[g] != NULL ?
										theHoneycomb->itsFillGroupEven[g][i] : theRandom[g]);
				theState			= 0x9E3779B97F4A7C15ull ^ theOwnHash;
			}
			if (theJob->itsGroupStream[g])
			{
				theUniforms[g] = RandomFraction(&theState);
				for (r = 0; r < MAX_SEVERAL_KINDS; r++)
					theRoundings[g][r] = RandomFraction(&theState);
			}
		}

		theWord			= 0;
		theAnyShownFlag	= false;
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		{
			thePlan = &theJob->itsRows[s];
			if ( ! thePlan->itsShown )
			{
				if (s < (unsigned int) ObjectSlotSeveral)
					theWord |= (uint64_t) 1 << (TILE_FILL_ROW_EMPTY_BIT + s);
				continue;
			}

			//	does the tile show the row?  (The tile at the start shows every row.)
			theFilledFlag = true;
			if (thePlan->itsFillVaries && theDistance > FILL_START_DISTANCE)
			{
				g			= thePlan->itsGroup;
				theNumber	= (thePlan->itsEvenlyFlag ? theEvenNumbers[g] : theRandom[g]);
				theFilledFlag = (((double) theNumber + 0.5) / 65536.0 < FillFraction(md, (ObjectSlot) s, theDistance));
			}

			if (s < (unsigned int) ObjectSlotSeveral)
			{
				if (theFilledFlag)
					theAnyShownFlag = true;
				else
					theWord |= (uint64_t) 1 << (TILE_FILL_ROW_EMPTY_BIT + s);
				continue;
			}

			//	the row's number several per tile
			r			= s - ObjectSlotSeveral;
			theCount	= 0;
			if (theFilledFlag)
			{
				if (thePlan->itsCountsVary)
				{
					g		= thePlan->itsGroup;
					theMean	= thePlan->itsCount * CountTrendFactor(md, (ObjectSlot) s, theDistance)
							* CountScatterFactor(thePlan->itsScatter, theUniforms[g]);
					theMean	= floor(theMean + theRoundings[g][r]);
					theCount = (theMean > 0.0 ? (theMean < (double) thePlan->itsCap ? (unsigned int) theMean : thePlan->itsCap) : 0);
				}
				else
					theCount = thePlan->itsCap;
			}
			if (theHoneycomb->itsFillCounts[s] != NULL)	//	version 6.3:  the number in full
				theHoneycomb->itsFillCounts[s][i] = (uint16_t) theCount;
			if (theCount > TILE_FILL_COUNT_MASK)
				theCount = TILE_FILL_COUNT_MASK;
			if (theCount > 0)
				theAnyShownFlag = true;
			theWord |= (uint64_t) theCount << TileFillCountShift(r);
		}
		if ( ! theAnyShownFlag )
			theWord |= TILE_FILL_EMPTY;
		theCell->itsFillWord = theWord;
	}

	FREE_MEMORY_SAFELY(theNeighborHashes);
}

void RefreshTileFill(
	ModelData	*md)
{
	//	Brings the cells' itsFillWord up to date with the settings, if any tile differs
	//	from the others (see TileFillActive()).  The renderer calls this before it draws,
	//	so a new honeycomb or new settings take effect at the next frame.
	Honeycomb		*theHoneycomb;
	uint64_t		theSignature;
	bool			theEven0Wanted,
					theGroupEvenMissing,
					theGroupEvenWanted[MAX_FILL_GROUPS],
					theCountsWanted[NUM_OBJECT_SLOTS],
					theCountsMissing;
	TileFillJob		theJob;
	unsigned int	g,
					s;
	RowFillPlan		*thePlan;

	theHoneycomb = md->itsHoneycomb;
	if (theHoneycomb == NULL || theHoneycomb->itsNumCells == 0 || ! TileFillActive(md))
		return;

	//	what each row needs
	memset(&theJob, 0, sizeof(theJob));
	for (g = 0; g < MAX_FILL_GROUPS; g++)
		theGroupEvenWanted[g] = false;
	theEven0Wanted = false;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		thePlan = &theJob.itsRows[s];
		thePlan->itsShown		= ObjectIsShown(md, (ObjectSlot) s);
		thePlan->itsFillVaries	= FillVaries(md, (ObjectSlot) s);
		thePlan->itsCountsVary	= CountsVary(md, (ObjectSlot) s);
		thePlan->itsGroup		= FillGroup(md, (ObjectSlot) s, &thePlan->itsEvenlyFlag);
		thePlan->itsCount		= SeveralCount(md, (ObjectSlot) s);	//	version 6.3:  as the view draws it (was itsCount)
		thePlan->itsCap			= (IsSeveralSlot((ObjectSlot) s) ? SeveralCap(md, (ObjectSlot) s) : 0);
		thePlan->itsScatter		= md->itsObjects[s].itsCountScatter;
		//	Version 6.3:  a row that may show more than a cell's itsFillWord holds keeps its numbers
		//	in the honeycomb's itsFillCounts[] (see below).
		theCountsWanted[s]		= (thePlan->itsShown && IsSeveralSlot((ObjectSlot) s) && thePlan->itsCap > TILE_FILL_COUNT_MASK);
		if ( ! thePlan->itsShown || thePlan->itsGroup >= MAX_FILL_GROUPS )
		{
			thePlan->itsFillVaries	= false;
			thePlan->itsCountsVary	= false;
			thePlan->itsGroup		= 0;
			continue;
		}
		if (thePlan->itsFillVaries || thePlan->itsCountsVary)
			theJob.itsGroupUsed[thePlan->itsGroup] = true;
		if (thePlan->itsCountsVary)
			theJob.itsGroupStream[thePlan->itsGroup] = true;
		if (thePlan->itsFillVaries && thePlan->itsEvenlyFlag)
		{
			if (thePlan->itsGroup == 0)
				theEven0Wanted = true;
			else
				theGroupEvenWanted[thePlan->itsGroup] = true;
		}
	}
	theJob.itsGroupUsed[0] = true;	//	the cells' own numbers, always kept
	theGroupEvenMissing = false;
	for (g = 1; g < MAX_FILL_GROUPS; g++)
		if (theGroupEvenWanted[g] && theHoneycomb->itsFillGroupEven[g] == NULL)
			theGroupEvenMissing = true;

	//	Version 6.3:  the numbers in full of the rows that need them, and no others (so that
	//	CellSeveralCount() reads no old ones).  Without the memory, a row shows at most
	//	TILE_FILL_COUNT_MASK in a tile.
	theCountsMissing = false;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if ( ! theCountsWanted[s] )
		{
			FREE_MEMORY_SAFELY(theHoneycomb->itsFillCounts[s]);
		}
		else if (theHoneycomb->itsFillCounts[s] == NULL)
		{
			theHoneycomb->itsFillCounts[s] = (uint16_t *) GET_MEMORY(theHoneycomb->itsNumCells * sizeof(uint16_t));
			if (theHoneycomb->itsFillCounts[s] != NULL)
				theCountsMissing = true;	//	to be filled in
		}
		if (theJob.itsRows[s].itsCap > TILE_FILL_COUNT_MASK && theHoneycomb->itsFillCounts[s] == NULL)
			theJob.itsRows[s].itsCap = TILE_FILL_COUNT_MASK;
	}

	theSignature = TileFillSignature(md);
	if (theHoneycomb->itsFillSignature == theSignature
	 && theHoneycomb->itsFillRandomReady
	 && (theHoneycomb->itsFillEvenReady || ! theEven0Wanted)
	 && ! theGroupEvenMissing
	 && ! theCountsMissing)
	{
		return;
	}

	theJob.itsModelData		= md;
	theJob.itsHoneycomb		= theHoneycomb;
	theJob.itsRandomWanted	= ! theHoneycomb->itsFillRandomReady;
	theJob.itsEvenWanted	= (theEven0Wanted && ! theHoneycomb->itsFillEvenReady);
	theJob.itsHashWanted	= false;
	for (g = 1; g < MAX_FILL_GROUPS; g++)
	{
		if (theJob.itsGroupUsed[g])
			theJob.itsHashWanted = true;
		if (theGroupEvenWanted[g] && theHoneycomb->itsFillGroupEven[g] == NULL)
		{
			theHoneycomb->itsFillGroupEven[g] = (uint16_t *) GET_MEMORY(theHoneycomb->itsNumCells * sizeof(uint16_t));
			if (theHoneycomb->itsFillGroupEven[g] != NULL)	//	otherwise the group's random numbers stand in
			{
				theJob.itsGroupEvenToMake[g]	= true;
				theJob.itsNeighborsWanted		= true;
			}
		}
	}
	theJob.itsFacePairings	= NULL;
	theJob.itsResolution	= 1.0e-3;
	if (theJob.itsRandomWanted || theJob.itsEvenWanted || theJob.itsHashWanted)
	{
		theJob.itsFacePairings	= GetDirichletDomainFacePairings(md->itsDirichletDomain);	//	NULL for the 3-sphere
		theJob.itsResolution	= TileFillResolution(theJob.itsFacePairings);
	}

	ParallelFor(&theJob, TileFillTask, (theHoneycomb->itsNumCells + FILL_CELLS_PER_TASK - 1) / FILL_CELLS_PER_TASK);

	FreeMatrixList(&theJob.itsFacePairings);
	theHoneycomb->itsFillRandomReady	= true;
	if (theJob.itsEvenWanted)
		theHoneycomb->itsFillEvenReady	= true;
	theHoneycomb->itsFillSignature		= theSignature;
}


#pragma mark -
#pragma mark Starting view (added November 2026, version 6)

//	The Space tab's spaces start with the observer inside the central tile,
//	looking at its center, where the centerpiece sits, as far from the center
//	as possible while no edge of any wall lies nearer than the centerpiece
//	within the view.  (With the thinnest walls, the walls show only near their
//	edges, so this keeps the walls from crossing in front of the centerpiece.)
//	The view counts as the cone of half-angle aViewHalfAngle around the line
//	of sight:  START_VIEW_HALF_ANGLE = atan(√2) reaches the corners of a 90° view
//	of any shape, since the 90° spans the larger of the view's width and height.
//
//	The search tries the directions from the center toward the tile's face
//	centers, vertices and edge midpoints, and START_FIBONACCI_DIRECTIONS
//	directions spread evenly over the sphere.  Along each, it backs the observer
//	away from the center until the condition fails, or until the observer comes
//	within START_WALL_MARGIN × the inradius of a wall behind, and keeps the
//	direction that goes farthest.
//
//	The condition is tested exactly, edge by edge:  in the projective (Klein or
//	gnomonic) model centered at the observer, the edges are straight segments,
//	the view cone keeps its angle, and the points nearer than the centerpiece
//	form a round ball, so the nearest point of an edge within the cone
//	follows from a quadratic equation.

#define START_FIBONACCI_DIRECTIONS	160
#define START_COARSE_STEPS			32
#define START_REFINE_STEPS			30
#define START_WALL_MARGIN			0.05	//	times the inradius:  room behind the observer
#define START_DUPLICATE_EDGE		1.0e-7	//	relative tolerance for an edge seen from two tiles

typedef struct
{
	Vector	itsEnd[2],
			itsMidpoint;
	double	itsHalfLength;
} StartEdge;

static const Vector	gBasepoint = {{0.0, 0.0, 0.0, 1.0}};

static double PairValue(
	SpaceType		aSpaceType,
	const Vector	*a,
	const Vector	*b)
{
	//	cosh d, cos d or d² for the distance d between the points a and b
	switch (aSpaceType)
	{
		case SpaceHyperbolic:
			return a->v[3]*b->v[3] - a->v[0]*b->v[0] - a->v[1]*b->v[1] - a->v[2]*b->v[2];

		case SpaceSpherical:
			return a->v[0]*b->v[0] + a->v[1]*b->v[1] + a->v[2]*b->v[2] + a->v[3]*b->v[3];

		case SpaceFlat:
			return (a->v[0] - b->v[0])*(a->v[0] - b->v[0])
				 + (a->v[1] - b->v[1])*(a->v[1] - b->v[1])
				 + (a->v[2] - b->v[2])*(a->v[2] - b->v[2]);

		default:
			return 0.0;
	}
}

static double DistanceFromPairValue(
	SpaceType	aSpaceType,
	double		aValue)
{
	switch (aSpaceType)
	{
		case SpaceHyperbolic:	return SafeAcosh(aValue);
		case SpaceSpherical:	return SafeAcos(aValue);
		case SpaceFlat:			return sqrt(aValue > 0.0 ? aValue : 0.0);
		default:				return 0.0;
	}
}

static double PairValueFromDistance(
	SpaceType	aSpaceType,
	double		aDistance)
{
	switch (aSpaceType)
	{
		case SpaceHyperbolic:	return cosh(aDistance);
		case SpaceSpherical:	return cos(aDistance < PI ? aDistance : PI);
		case SpaceFlat:			return aDistance * aDistance;
		default:				return 0.0;
	}
}

static bool PairValueIsNearer(
	SpaceType	aSpaceType,
	double		aValue,
	double		aReference)
{
	//	Is the distance whose PairValue() is aValue less than the one whose PairValue() is aReference?
	return (aSpaceType == SpaceSpherical ? aValue > aReference : aValue < aReference);
}

static double ProjectiveRadius(
	SpaceType	aSpaceType,
	double		aDistance)
{
	//	The radius, in the projective model centered at the observer, of the ball of radius aDistance.
	switch (aSpaceType)
	{
		case SpaceHyperbolic:	return tanh(aDistance);
		case SpaceSpherical:	return (aDistance < 0.5*PI ? tan(aDistance) : INFINITY);
		default:				return aDistance;
	}
}

static double DistanceFromProjectiveRadius(
	SpaceType	aSpaceType,
	double		aRadius)
{
	switch (aSpaceType)
	{
		case SpaceHyperbolic:	return (aRadius < 1.0 ? atanh(aRadius) : INFINITY);
		case SpaceSpherical:	return atan(aRadius);
		default:				return aRadius;
	}
}

static void PointOnRay(
	SpaceType		aSpaceType,
	const double	u[3],		//	unit vector
	double			r,			//	distance from the basepoint
	Vector			*aPoint)	//	output
{
	double	s,
			c;

	switch (aSpaceType)
	{
		case SpaceHyperbolic:	s = sinh(r);	c = cosh(r);	break;
		case SpaceSpherical:	s = sin(r);		c = cos(r);		break;
		default:				s = r;			c = 1.0;		break;
	}
	aPoint->v[0] = s * u[0];
	aPoint->v[1] = s * u[1];
	aPoint->v[2] = s * u[2];
	aPoint->v[3] = c;
}

static double DistanceToFacePlane(
	SpaceType		aSpaceType,
	const Vector	*aHalfspace,	//	ax + by + cz + dw ≤ 0 inside
	const Vector	*aPoint)		//	a point inside, normalized relative to aSpaceType
{
	double	s,
			n;

	s = -(aHalfspace->v[0]*aPoint->v[0] + aHalfspace->v[1]*aPoint->v[1]
		+ aHalfspace->v[2]*aPoint->v[2] + aHalfspace->v[3]*aPoint->v[3]);

	switch (aSpaceType)
	{
		case SpaceHyperbolic:	//	the plane's Minkowski normal is (a, b, c, -d)
			n = sqrt(aHalfspace->v[0]*aHalfspace->v[0] + aHalfspace->v[1]*aHalfspace->v[1]
				   + aHalfspace->v[2]*aHalfspace->v[2] - aHalfspace->v[3]*aHalfspace->v[3]);
			return (n > 0.0 ? asinh(s / n) : 0.0);

		case SpaceSpherical:
			n = sqrt(aHalfspace->v[0]*aHalfspace->v[0] + aHalfspace->v[1]*aHalfspace->v[1]
				   + aHalfspace->v[2]*aHalfspace->v[2] + aHalfspace->v[3]*aHalfspace->v[3]);
			s = (n > 0.0 ? s / n : 0.0);
			return asin(s < -1.0 ? -1.0 : (s > 1.0 ? 1.0 : s));

		case SpaceFlat:
			n = sqrt(aHalfspace->v[0]*aHalfspace->v[0] + aHalfspace->v[1]*aHalfspace->v[1]
				   + aHalfspace->v[2]*aHalfspace->v[2]);
			return (n > 0.0 ? s / n : 0.0);

		default:
			return 0.0;
	}
}

static double RayExitDistance(
	SpaceType		aSpaceType,
	const Vector	*aHalfspace,	//	contains the basepoint:  aHalfspace->v[3] < 0
	const double	u[3])			//	unit vector
{
	//	How far the ray from the basepoint in the direction u goes before it crosses the face plane.
	double	k,
			d;

	k = aHalfspace->v[0]*u[0] + aHalfspace->v[1]*u[1] + aHalfspace->v[2]*u[2];
	d = - aHalfspace->v[3];

	switch (aSpaceType)
	{
		case SpaceHyperbolic:	return (k > d ? atanh(d / k) : INFINITY);
		case SpaceSpherical:	return atan2(d, k);
		case SpaceFlat:			return (k > 0.0 ? d / k : INFINITY);
		default:				return INFINITY;
	}
}

static bool CellNearBasepoint(
	SpaceType		aSpaceType,
	const Matrix	*aCellMatrix,
	double			aLimitValue)	//	PairValueFromDistance() of the largest distance that counts
{
	//	Does the cell's center, the image of the basepoint, lie within the limit?
	//	(In a spherical space every cell counts:  there are few, and distances wrap around.)
	Vector			theCenter;
	unsigned int	i;

	if (aSpaceType == SpaceSpherical)
		return true;

	for (i = 0; i < 4; i++)
		theCenter.v[i] = aCellMatrix->m[3][i];

	return PairValueIsNearer(aSpaceType, PairValue(aSpaceType, &theCenter, &gBasepoint), aLimitValue);
}

static int CompareStartEdges(
	const void	*a,
	const void	*b)
{
	double	x = ((const StartEdge *) a)->itsMidpoint.v[0],
			y = ((const StartEdge *) b)->itsMidpoint.v[0];

	return (x < y ? -1 : (x > y ? 1 : 0));
}

static bool SameStartEdge(
	const StartEdge	*a,
	const StartEdge	*b)
{
	unsigned int	i;

	for (i = 0; i < 4; i++)
		if (fabs(a->itsMidpoint.v[i] - b->itsMidpoint.v[i]) > START_DUPLICATE_EDGE * (1.0 + fabs(a->itsMidpoint.v[i])))
			return false;

	return true;
}

static ErrorText CollectEdges(
	DirichletDomain	*aDirichletDomain,
	Honeycomb		*aHoneycomb,
	double			aRadius,		//	keep the edges that come within this distance of the basepoint
	StartEdge		**someEdges,	//	output, to be freed by the caller
	unsigned int	*aNumEdges,		//	output
	double			*aMaxHalfLength)//	output
{
	//	The edges of the tiling's walls near the basepoint, each once
	//	(an edge of the tiling belongs to several tiles).
	ErrorText		theErrorMessage	= NULL;
	SpaceType		theSpaceType;
	HEHalfEdge		*theHalfEdge;
	StartEdge		*theTileEdges	= NULL,
					*theEdges		= NULL,
					*theKept		= NULL,
					theEdge;
	unsigned int	theNumTileEdges	= 0,
					theNumEdges		= 0,
					theMaxEdges,
					theNumKept		= 0,
					i,
					j,
					n;
	double			theCellLimit;
	Matrix			*theMatrix;
	Vector			theRaw;
	bool			*theDuplicate	= NULL;

	*someEdges		= NULL;
	*aNumEdges		= 0;
	*aMaxHalfLength	= 0.0;
	if (aDirichletDomain == NULL || aHoneycomb == NULL)
		return u"No tiling for the starting view.";
	theSpaceType = aDirichletDomain->itsSpaceType;

	//	The central tile's edges, each once.
	for (theHalfEdge = aDirichletDomain->itsHalfEdgeList; theHalfEdge != NULL; theHalfEdge = theHalfEdge->itsNext)
		theNumTileEdges++;
	theTileEdges = (StartEdge *) GET_MEMORY((theNumTileEdges > 0 ? theNumTileEdges : 1) * sizeof(StartEdge));
	if (theTileEdges == NULL)
		return u"Couldn't get memory for the starting view.";
	theNumTileEdges = 0;
	for (theHalfEdge = aDirichletDomain->itsHalfEdgeList; theHalfEdge != NULL; theHalfEdge = theHalfEdge->itsNext)
	{
		if (theHalfEdge->itsMate == NULL || (void *) theHalfEdge > (void *) theHalfEdge->itsMate)
			continue;
		theTileEdges[theNumTileEdges].itsEnd[0] = theHalfEdge->itsMate->itsTip->itsNormalizedPosition;
		theTileEdges[theNumTileEdges].itsEnd[1] = theHalfEdge->itsTip->itsNormalizedPosition;
		theNumTileEdges++;
	}

	//	Their images in the tiles near the basepoint.  An edge can come within aRadius
	//	only if its tile's center lies within aRadius + the outradius.
	theCellLimit = PairValueFromDistance(theSpaceType, aRadius + aDirichletDomain->itsOutradius + 1.0e-9);
	for (n = 0; n < aHoneycomb->itsNumCells; n++)
		if (CellNearBasepoint(theSpaceType, &aHoneycomb->itsCells[n].itsMatrix, theCellLimit))
			theNumEdges++;
	theMaxEdges = theNumEdges * theNumTileEdges;
	theEdges = (StartEdge *) GET_MEMORY((theMaxEdges > 0 ? theMaxEdges : 1) * sizeof(StartEdge));
	if (theEdges == NULL)
	{
		theErrorMessage = u"Couldn't get memory for the starting view.";
		goto CleanUpCollectEdges;
	}
	theNumEdges = 0;
	for (n = 0; n < aHoneycomb->itsNumCells; n++)
	{
		theMatrix = &aHoneycomb->itsCells[n].itsMatrix;
		if ( ! CellNearBasepoint(theSpaceType, theMatrix, theCellLimit) )
			continue;
		for (i = 0; i < theNumTileEdges && theNumEdges < theMaxEdges; i++)
		{
			VectorTimesMatrix(&theTileEdges[i].itsEnd[0], theMatrix, &theEdge.itsEnd[0]);
			VectorTimesMatrix(&theTileEdges[i].itsEnd[1], theMatrix, &theEdge.itsEnd[1]);
			VectorSum(&theEdge.itsEnd[0], &theEdge.itsEnd[1], &theRaw);
			if (VectorNormalize(&theRaw, theSpaceType, &theEdge.itsMidpoint) != NULL)
				continue;
			theEdge.itsHalfLength = 0.5 * DistanceFromPairValue(theSpaceType, PairValue(theSpaceType, &theEdge.itsEnd[0], &theEdge.itsEnd[1]));
			if (DistanceFromPairValue(theSpaceType, PairValue(theSpaceType, &theEdge.itsMidpoint, &gBasepoint)) - theEdge.itsHalfLength > aRadius)
				continue;
			theEdges[theNumEdges++] = theEdge;
		}
	}

	//	Each edge once.
	qsort(theEdges, theNumEdges, sizeof(StartEdge), CompareStartEdges);
	theDuplicate	= (bool *) GET_MEMORY((theNumEdges > 0 ? theNumEdges : 1) * sizeof(bool));
	theKept			= (StartEdge *) GET_MEMORY((theNumEdges > 0 ? theNumEdges : 1) * sizeof(StartEdge));
	if (theDuplicate == NULL || theKept == NULL)
	{
		theErrorMessage = u"Couldn't get memory for the starting view.";
		goto CleanUpCollectEdges;
	}
	for (i = 0; i < theNumEdges; i++)
	{
		theDuplicate[i] = false;
		for (j = i; j-- > 0; )
		{
			if (theEdges[i].itsMidpoint.v[0] - theEdges[j].itsMidpoint.v[0]
					> START_DUPLICATE_EDGE * (1.0 + fabs(theEdges[i].itsMidpoint.v[0])))
				break;
			if ( ! theDuplicate[j] && SameStartEdge(&theEdges[i], &theEdges[j]) )
			{
				theDuplicate[i] = true;
				break;
			}
		}
		if ( ! theDuplicate[i] )
		{
			theKept[theNumKept++] = theEdges[i];
			if (theEdges[i].itsHalfLength > *aMaxHalfLength)
				*aMaxHalfLength = theEdges[i].itsHalfLength;
		}
	}

	*someEdges	= theKept;
	theKept		= NULL;
	*aNumEdges	= theNumKept;

CleanUpCollectEdges:

	FREE_MEMORY_SAFELY(theTileEdges);
	FREE_MEMORY_SAFELY(theEdges);
	FREE_MEMORY_SAFELY(theDuplicate);
	FREE_MEMORY_SAFELY(theKept);

	return theErrorMessage;
}

static bool InCone(
	const double	x[3],
	const double	anAxis[3],
	double			aCosHalfAngle)
{
	double	theDot	= x[0]*anAxis[0] + x[1]*anAxis[1] + x[2]*anAxis[2];

	return theDot >= 0.0
		&& theDot*theDot >= aCosHalfAngle*aCosHalfAngle * (x[0]*x[0] + x[1]*x[1] + x[2]*x[2]);
}

static double NearestInConeOnSegment(
	const double	A[3],			//	the segment's ends, in the projective model centered at the observer
	const double	B[3],
	const double	anAxis[3],		//	unit vector:  the line of sight
	double			aCosHalfAngle)
{
	//	The smallest projective radius |x| of the points x of the segment AB within the cone
	//	{x : x·axis ≥ cos(half angle)·|x|}, or INFINITY if the segment misses the cone.
	//	The cone is convex, so the segment meets it in one interval, which lies between
	//	consecutive "breakpoints":  the ends, the roots of (x·axis)² = cos²·|x|², and x·axis = 0.
	double			D[3],
					alpha,
					beta,
					AA,
					AD,
					DD,
					c2,
					a2,
					a1,
					a0,
					theDisc,
					q,
					t[6],
					tLow	= INFINITY,
					tHigh	= -INFINITY,
					tm,
					x[3],
					tStar,
					r2;
	unsigned int	n = 0,
					i,
					j,
					k;

	for (k = 0; k < 3; k++)
		D[k] = B[k] - A[k];
	alpha	= A[0]*anAxis[0] + A[1]*anAxis[1] + A[2]*anAxis[2];
	beta	= D[0]*anAxis[0] + D[1]*anAxis[1] + D[2]*anAxis[2];
	AA		= A[0]*A[0] + A[1]*A[1] + A[2]*A[2];
	AD		= A[0]*D[0] + A[1]*D[1] + A[2]*D[2];
	DD		= D[0]*D[0] + D[1]*D[1] + D[2]*D[2];
	c2		= aCosHalfAngle * aCosHalfAngle;

	t[n++] = 0.0;
	t[n++] = 1.0;
	a2 = beta*beta - c2*DD;
	a1 = 2.0*(alpha*beta - c2*AD);
	a0 = alpha*alpha - c2*AA;
	if (fabs(a2) > 1.0e-15 * (1.0 + DD))
	{
		theDisc = a1*a1 - 4.0*a2*a0;
		if (theDisc >= 0.0)
		{
			q = -0.5 * (a1 + (a1 >= 0.0 ? sqrt(theDisc) : -sqrt(theDisc)));
			if (q != 0.0)
			{
				t[n++] = q / a2;
				t[n++] = a0 / q;
			}
			else
				t[n++] = 0.0;
		}
	}
	else
	if (a1 != 0.0)
		t[n++] = -a0 / a1;
	if (beta != 0.0)
		t[n++] = -alpha / beta;

	//	sort the breakpoints (at most 6)
	for (i = 1; i < n; i++)
		for (j = i; j > 0 && t[j-1] > t[j]; j--)
		{
			tm = t[j];	t[j] = t[j-1];	t[j-1] = tm;
		}

	//	the pieces within [0,1] that lie in the cone
	for (i = 0; i < n; i++)
	{
		if (t[i] < 0.0 || t[i] > 1.0)
			continue;
		for (k = 0; k < 3; k++)
			x[k] = A[k] + t[i]*D[k];
		if (InCone(x, anAxis, aCosHalfAngle))
		{
			if (t[i] < tLow)	tLow	= t[i];
			if (t[i] > tHigh)	tHigh	= t[i];
		}
		if (i + 1 < n && t[i+1] > t[i])
		{
			tm = 0.5*(t[i] + t[i+1]);
			if (tm < 0.0 || tm > 1.0)
				continue;
			for (k = 0; k < 3; k++)
				x[k] = A[k] + tm*D[k];
			if (InCone(x, anAxis, aCosHalfAngle))
			{
				if (t[i]   < tLow)	tLow	= (t[i] > 0.0 ? t[i] : 0.0);
				if (t[i+1] > tHigh)	tHigh	= (t[i+1] < 1.0 ? t[i+1] : 1.0);
			}
		}
	}
	if (tLow > tHigh)
		return INFINITY;

	//	the point of the interval nearest the observer
	tStar = (DD > 0.0 ? -AD / DD : 0.0);
	if (tStar < tLow)	tStar = tLow;
	if (tStar > tHigh)	tStar = tHigh;
	r2 = AA + 2.0*tStar*AD + tStar*tStar*DD;

	return sqrt(r2 > 0.0 ? r2 : 0.0);
}

static double NearestEdgeAlongView(
	SpaceType		aSpaceType,
	const Matrix	*aToObserver,		//	takes the observer to the basepoint
	const double	anAxis[3],			//	the line of sight there, unit length
	const Vector	*anObserver,		//	where the observer is, for skipping far edges
	StartEdge		*someEdges,
	unsigned int	aNumEdges,
	double			aMaxHalfLength,
	double			aCosHalfAngle,
	double			aStopBelow)			//	> 0:  look only for edges nearer than this, and stop at the first
{
	//	The distance from the observer to the nearest point of an edge within the view cone,
	//	or INFINITY if there is none.
	double			theNearest	= INFINITY,
					theStopRadius,
					theSkipValue,
					A[3],
					B[3],
					r;
	Vector			a,
					b;
	unsigned int	i,
					k;

	theStopRadius	= (aStopBelow > 0.0 ? ProjectiveRadius(aSpaceType, aStopBelow) : 0.0);	//	0:  never stop early
	theSkipValue	= (aStopBelow > 0.0 ? PairValueFromDistance(aSpaceType, aStopBelow + aMaxHalfLength + 1.0e-9) : 0.0);

	for (i = 0; i < aNumEdges; i++)
	{
		//	An edge whose midpoint lies farther than aStopBelow + its half length can't come nearer.
		if (aStopBelow > 0.0
		 && ! PairValueIsNearer(aSpaceType, PairValue(aSpaceType, anObserver, &someEdges[i].itsMidpoint), theSkipValue))
			continue;

		VectorTimesMatrix(&someEdges[i].itsEnd[0], (Matrix *) aToObserver, &a);
		VectorTimesMatrix(&someEdges[i].itsEnd[1], (Matrix *) aToObserver, &b);
		if (a.v[3] <= 0.0 || b.v[3] <= 0.0)	//	behind a spherical observer's horizon:  far away
			continue;
		for (k = 0; k < 3; k++)
		{
			A[k] = a.v[k] / a.v[3];
			B[k] = b.v[k] / b.v[3];
		}
		r = NearestInConeOnSegment(A, B, anAxis, aCosHalfAngle);
		if (r < theNearest)
		{
			theNearest = r;
			if (theNearest < theStopRadius)
				break;
		}
	}

	return DistanceFromProjectiveRadius(aSpaceType, theNearest);
}

static double WallMargin(
	DirichletDomain	*aDirichletDomain,
	const Vector	*aPoint)
{
	HEFace	*theFace;
	double	theMargin	= INFINITY,
			d;

	for (theFace = aDirichletDomain->itsFaceList; theFace != NULL; theFace = theFace->itsNext)
	{
		d = DistanceToFacePlane(aDirichletDomain->itsSpaceType, &theFace->itsHalfspace, aPoint);
		if (d < theMargin)
			theMargin = d;
	}

	return theMargin;
}

static double NearestEdgeFromRay(
	DirichletDomain	*aDirichletDomain,
	const double	u[3],
	double			r,
	StartEdge		*someEdges,
	unsigned int	aNumEdges,
	double			aMaxHalfLength,
	double			aCosHalfAngle,
	double			aStopBelow,
	Vector			*aPoint)		//	output:  the observer
{
	//	For the observer at distance r from the center in the direction u, looking at the center.
	SpaceType	theSpaceType	= aDirichletDomain->itsSpaceType;
	Vector		theMirror;
	Matrix		theToObserver;
	double		theAxis[3];

	PointOnRay(theSpaceType, u, r, aPoint);

	//	The translation that takes the observer to the basepoint is the one along the same line
	//	that takes the basepoint to the mirror image of the observer.  It takes the center
	//	to that mirror image too, in the direction -u.
	theMirror.v[0] = - aPoint->v[0];
	theMirror.v[1] = - aPoint->v[1];
	theMirror.v[2] = - aPoint->v[2];
	theMirror.v[3] =   aPoint->v[3];
	MatrixTranslationToPoint(&theToObserver, theSpaceType, &theMirror);
	theAxis[0] = - u[0];
	theAxis[1] = - u[1];
	theAxis[2] = - u[2];

	return NearestEdgeAlongView(theSpaceType, &theToObserver, theAxis, aPoint,
				someEdges, aNumEdges, aMaxHalfLength, aCosHalfAngle, aStopBelow);
}

static bool StartingPointWorks(
	DirichletDomain	*aDirichletDomain,
	const double	u[3],
	double			r,
	double			aWallMargin,
	StartEdge		*someEdges,
	unsigned int	aNumEdges,
	double			aMaxHalfLength,
	double			aCosHalfAngle)
{
	Vector	p;

	if (r <= 0.0)
		return true;

	PointOnRay(aDirichletDomain->itsSpaceType, u, r, &p);
	if (WallMargin(aDirichletDomain, &p) < aWallMargin)
		return false;

	return NearestEdgeFromRay(aDirichletDomain, u, r, someEdges, aNumEdges, aMaxHalfLength, aCosHalfAngle, r, &p) >= r;
}

ErrorText ComputeStartingPlacement(
	DirichletDomain		*aDirichletDomain,
	Honeycomb			*aHoneycomb,
	double				aViewHalfAngle,		//	radians, typically START_VIEW_HALF_ANGLE
	Matrix				*aPlacement,		//	output:  the observer's placement (see itsUserBodyPlacement)
	StartingPointReport	*aReport)			//	output, may be NULL
{
	ErrorText		theErrorMessage		= NULL;
	SpaceType		theSpaceType;
	StartEdge		*theEdges			= NULL;
	unsigned int	theNumEdges			= 0,
					theNumDirections	= 0,
					theMaxDirections,
					theBestIndex		= 0,
					i,
					k;
	double			(*theDirections)[3]	= NULL,
					theMaxHalfLength	= 0.0,
					theInradius,
					theOutradius,
					theReach,
					theCosHalfAngle,
					theWallMargin,
					theExit,
					theLow,
					theHigh,
					theMiddle,
					theBest				= -1.0,
					theBestExit			= 0.0,
					theLength,
					z,
					phi,
					up[3],
					fwd[3],
					theDot;
	HEFace			*theFace;
	HEVertex		*theVertex;
	HEHalfEdge		*theHalfEdge;
	Vector			theRaw,
					p;
	Matrix			theRotation,
					theTranslation;

	if (aDirichletDomain == NULL || aHoneycomb == NULL)
		return u"No tiling for the starting view.";
	theSpaceType = aDirichletDomain->itsSpaceType;
	if (theSpaceType != SpaceHyperbolic && theSpaceType != SpaceFlat && theSpaceType != SpaceSpherical)
		return u"No tiling for the starting view.";
	if ( ! (aViewHalfAngle > 0.0 && aViewHalfAngle < 0.5*PI) )
		return u"Bad view angle for the starting view.";
	theCosHalfAngle = cos(aViewHalfAngle);

	//	The tile's inradius and outradius.
	theInradius		= WallMargin(aDirichletDomain, &gBasepoint);
	theOutradius	= aDirichletDomain->itsOutradius;
	theWallMargin	= START_WALL_MARGIN * theInradius;

	//	An edge point that lies in the view and nearer than the center, seen by an observer
	//	at a distance a ≤ the outradius from the center, lies within theReach of the center:
	//	by the law of cosines, at most as far as a point at the edge of the cone as far away as the center.
	switch (theSpaceType)
	{
		case SpaceHyperbolic:
			theReach = SafeAcosh(1.0 + sinh(theOutradius)*sinh(theOutradius)*(1.0 - theCosHalfAngle));
			break;
		case SpaceSpherical:
			theReach = SafeAcos(1.0 - sin(theOutradius)*sin(theOutradius)*(1.0 - theCosHalfAngle));
			break;
		default:
			theReach = theOutradius * sqrt(2.0*(1.0 - theCosHalfAngle));
			break;
	}
	if (theReach < theOutradius)
		theReach = theOutradius;
	theReach = 1.01 * theReach + 1.0e-9;

	theErrorMessage = CollectEdges(aDirichletDomain, aHoneycomb, theReach, &theEdges, &theNumEdges, &theMaxHalfLength);
	if (theErrorMessage != NULL)
		goto CleanUpComputeStartingPlacement;

	//	The directions to try:  toward the face centers, the vertices and the edge midpoints,
	//	then evenly spread.
	theMaxDirections = START_FIBONACCI_DIRECTIONS;
	for (theFace = aDirichletDomain->itsFaceList; theFace != NULL; theFace = theFace->itsNext)
		theMaxDirections++;
	for (theVertex = aDirichletDomain->itsVertexList; theVertex != NULL; theVertex = theVertex->itsNext)
		theMaxDirections++;
	for (theHalfEdge = aDirichletDomain->itsHalfEdgeList; theHalfEdge != NULL; theHalfEdge = theHalfEdge->itsNext)
		theMaxDirections++;
	theDirections = (double (*)[3]) GET_MEMORY(theMaxDirections * sizeof(double[3]));
	if (theDirections == NULL)
	{
		theErrorMessage = u"Couldn't get memory for the starting view.";
		goto CleanUpComputeStartingPlacement;
	}
#define ADD_DIRECTION(x, y, zz)																\
	do {																					\
		theLength = sqrt((x)*(x) + (y)*(y) + (zz)*(zz));									\
		if (theLength > 1.0e-9 && theNumDirections < theMaxDirections)						\
		{																					\
			theDirections[theNumDirections][0] = (x) / theLength;							\
			theDirections[theNumDirections][1] = (y) / theLength;							\
			theDirections[theNumDirections][2] = (zz) / theLength;							\
			theNumDirections++;																\
		}																					\
	} while (0)
	for (theFace = aDirichletDomain->itsFaceList; theFace != NULL; theFace = theFace->itsNext)
		ADD_DIRECTION(theFace->itsNormalizedCenter.v[0], theFace->itsNormalizedCenter.v[1], theFace->itsNormalizedCenter.v[2]);
	for (theVertex = aDirichletDomain->itsVertexList; theVertex != NULL; theVertex = theVertex->itsNext)
		ADD_DIRECTION(theVertex->itsNormalizedPosition.v[0], theVertex->itsNormalizedPosition.v[1], theVertex->itsNormalizedPosition.v[2]);
	for (theHalfEdge = aDirichletDomain->itsHalfEdgeList; theHalfEdge != NULL; theHalfEdge = theHalfEdge->itsNext)
	{
		if (theHalfEdge->itsMate == NULL || (void *) theHalfEdge > (void *) theHalfEdge->itsMate)
			continue;
		VectorSum(&theHalfEdge->itsTip->itsNormalizedPosition, &theHalfEdge->itsMate->itsTip->itsNormalizedPosition, &theRaw);
		ADD_DIRECTION(theRaw.v[0], theRaw.v[1], theRaw.v[2]);
	}
	for (i = 0; i < START_FIBONACCI_DIRECTIONS; i++)
	{
		z	= 1.0 - (2.0*i + 1.0) / START_FIBONACCI_DIRECTIONS;
		phi	= i * PI * (3.0 - sqrt(5.0));	//	the golden angle
		ADD_DIRECTION(sqrt(1.0 - z*z) * cos(phi), sqrt(1.0 - z*z) * sin(phi), z);
	}
#undef ADD_DIRECTION

	//	Along each direction, how far back can the observer go?
	for (i = 0; i < theNumDirections; i++)
	{
		theExit = INFINITY;
		for (theFace = aDirichletDomain->itsFaceList; theFace != NULL; theFace = theFace->itsNext)
		{
			theMiddle = RayExitDistance(theSpaceType, &theFace->itsHalfspace, theDirections[i]);
			if (theMiddle < theExit)
				theExit = theMiddle;
		}
		if ( ! (theExit > 0.0 && theExit < INFINITY) )
			continue;

		theLow	= 0.0;
		theHigh	= theExit;
		for (k = 1; k <= START_COARSE_STEPS; k++)
		{
			theMiddle = theExit * k / START_COARSE_STEPS;
			if ( ! StartingPointWorks(aDirichletDomain, theDirections[i], theMiddle, theWallMargin,
										theEdges, theNumEdges, theMaxHalfLength, theCosHalfAngle) )
			{
				theHigh = theMiddle;
				break;
			}
			theLow = theMiddle;
		}
		for (k = 0; k < START_REFINE_STEPS && theHigh > theLow; k++)
		{
			theMiddle = 0.5 * (theLow + theHigh);
			if (StartingPointWorks(aDirichletDomain, theDirections[i], theMiddle, theWallMargin,
									theEdges, theNumEdges, theMaxHalfLength, theCosHalfAngle))
				theLow = theMiddle;
			else
				theHigh = theMiddle;
		}

		//	Keep the first direction that goes farthest (the symmetric ones come first).
		if (theLow > theBest * (1.0 + 1.0e-9) + 1.0e-12)
		{
			theBest			= theLow;
			theBestExit		= theExit;
			theBestIndex	= i;
		}
	}
	if (theBest <= 0.0)
	{
		theErrorMessage = u"Found no starting view.";
		goto CleanUpComputeStartingPlacement;
	}

	//	The placement:  at the basepoint, turn to look along -u with "up" as close to +y as possible,
	//	then move the observer back a distance theBest along u.  (Row vectors:  rotation first.)
	for (k = 0; k < 3; k++)
		fwd[k] = - theDirections[theBestIndex][k];
	up[0] = 0.0;	up[1] = 1.0;	up[2] = 0.0;
	if (fabs(fwd[1]) > 0.99)
	{
		up[1] = 0.0;
		up[2] = 1.0;
	}
	theDot = up[0]*fwd[0] + up[1]*fwd[1] + up[2]*fwd[2];
	for (k = 0; k < 3; k++)
		up[k] -= theDot * fwd[k];
	theLength = sqrt(up[0]*up[0] + up[1]*up[1] + up[2]*up[2]);
	for (k = 0; k < 3; k++)
		up[k] /= theLength;
	MatrixIdentity(&theRotation);
	theRotation.m[0][0] = up[1]*fwd[2] - up[2]*fwd[1];	//	right = up × forward
	theRotation.m[0][1] = up[2]*fwd[0] - up[0]*fwd[2];
	theRotation.m[0][2] = up[0]*fwd[1] - up[1]*fwd[0];
	for (k = 0; k < 3; k++)
	{
		theRotation.m[1][k] = up[k];
		theRotation.m[2][k] = fwd[k];
	}
	theRotation.itsParity = ImagePositive;
	PointOnRay(theSpaceType, theDirections[theBestIndex], theBest, &p);
	MatrixTranslationToPoint(&theTranslation, theSpaceType, &p);
	MatrixProduct(&theRotation, &theTranslation, aPlacement);

	if (aReport != NULL)
	{
		for (k = 0; k < 3; k++)
			aReport->itsDirection.v[k]	= theDirections[theBestIndex][k];
		aReport->itsDirection.v[3]		= 0.0;
		aReport->itsDistance			= theBest;
		aReport->itsExitDistance		= theBestExit;
		aReport->itsWallMargin			= WallMargin(aDirichletDomain, &p);
		aReport->itsInradius			= theInradius;
		aReport->itsOutradius			= theOutradius;
		aReport->itsNearestEdgeInView	= NearestEdgeFromRay(aDirichletDomain, theDirections[theBestIndex], theBest,
											theEdges, theNumEdges, theMaxHalfLength, theCosHalfAngle, 0.0, &p);
		aReport->itsNumEdges			= theNumEdges;
		aReport->itsNumEdgePoints		= 0;
		aReport->itsNumDirections		= theNumDirections;
		aReport->itsDirectionIndex		= theBestIndex;
	}

CleanUpComputeStartingPlacement:

	FREE_MEMORY_SAFELY(theEdges);
	FREE_MEMORY_SAFELY(theDirections);

	return theErrorMessage;
}

double NearestEdgeInView(
	DirichletDomain	*aDirichletDomain,
	Honeycomb		*aHoneycomb,
	const Matrix	*aPlacement,				//	the observer's placement
	double			aViewHalfAngle,
	unsigned int	aSamplesPerEdge,			//	0 = exactly (as the search does), n ≥ 2 = at n points per edge
	double			aMaxDistanceFromBasepoint)	//	edges this near the basepoint count
{
	//	For the tests:  the distance from the observer to the nearest wall edge within the view cone,
	//	in the observer's own frame (the inverse of the placement), where the line of sight is +z.
	//	With aSamplesPerEdge ≥ 2 it uses points along the edges instead, a check independent
	//	of NearestInConeOnSegment().  INFINITY if there is no edge in view, -1 on failure.
	SpaceType		theSpaceType;
	StartEdge		*theEdges		= NULL;
	unsigned int	theNumEdges		= 0,
					i,
					j,
					k;
	Matrix			thePlacement,
					theInverse;
	Vector			theRaw,
					x,
					q,
					theObserver;
	double			theCosHalfAngle,
					theMaxHalfLength,
					theAxis[3]		= {0.0, 0.0, 1.0},
					theLength,
					s,
					d,
					theNearest		= INFINITY;

	if (CollectEdges(aDirichletDomain, aHoneycomb, aMaxDistanceFromBasepoint, &theEdges, &theNumEdges, &theMaxHalfLength) != NULL)
		return -1.0;
	theSpaceType	= aDirichletDomain->itsSpaceType;
	thePlacement	= *aPlacement;
	MatrixGeometricInverse(&thePlacement, &theInverse);
	theCosHalfAngle	= cos(aViewHalfAngle);
	for (k = 0; k < 4; k++)
		theObserver.v[k] = thePlacement.m[3][k];

	if (aSamplesPerEdge < 2)
		theNearest = NearestEdgeAlongView(theSpaceType, &theInverse, theAxis, &theObserver,
						theEdges, theNumEdges, theMaxHalfLength, theCosHalfAngle, 0.0);
	else
	{
		for (i = 0; i < theNumEdges; i++)
			for (j = 0; j < aSamplesPerEdge; j++)
			{
				s = (double) j / (double) (aSamplesPerEdge - 1);
				for (k = 0; k < 4; k++)
					theRaw.v[k] = (1.0 - s) * theEdges[i].itsEnd[0].v[k] + s * theEdges[i].itsEnd[1].v[k];
				if (VectorNormalize(&theRaw, theSpaceType, &x) != NULL)
					continue;
				VectorTimesMatrix(&x, &theInverse, &q);
				theLength = sqrt(q.v[0]*q.v[0] + q.v[1]*q.v[1] + q.v[2]*q.v[2]);
				if (theLength > 1.0e-12 && q.v[2] < theCosHalfAngle * theLength)
					continue;
				d = DistanceFromPairValue(theSpaceType, PairValue(theSpaceType, &q, &gBasepoint));
				if (d < theNearest)
					theNearest = d;
			}
	}
	FREE_MEMORY_SAFELY(theEdges);

	return theNearest;
}


#pragma mark -
#pragma mark De Sitter view (added December 2026, version 6.2)

//	The de Sitter view's objects in a hyperbolic space (see itsDeSitterView in ModelData).
//
//	Version 6.3.2:  the view keeps every object of the tiles that it draws, as the usual
//	view does, and draws each at its proper size.  (From version 6.2 to version 6.3.1 it
//	kept each object with probability 1/cosh³ d, d being the distance from the observer to
//	the object's center, so that the objects kept were spread evenly through the proper
//	geometry;  up to version 6.3 it kept none from cosh d = 256 on.)  Spread evenly through
//	the optical geometry, the objects at distance d are cosh³ d = (z + 1)³ times as many to
//	the unit of proper volume as near the observer, so that far away they overlap and hide
//	the sky behind them.  Two settings leave objects out:
//
//		-	"Limit at z = 255" (itsDeSitterRedshiftLimit) leaves out every object whose center
//			lies at cosh d ≥ DE_SITTER_LIMIT_COSH = 256, as versions 6.2 and 6.3 did, and
//		-	"Black beyond the range", while it applies, leaves out every object that has no
//			point nearer than the distance from which an image's light has faded to nothing
//			(see DeSitterBlackCosh()):  such an object could not be seen.
//
//	The proper geometry is a hemisphere of the unit 3-sphere, where the point at distance d
//	lies at the angle χ from the observer with cos χ = 1/cosh d and sin χ = tanh d.  An
//	object whose points lie within the Klein radius k of its center, in its own coordinates,
//	keeps them within the angle α of its center there, with sin α = k (see
//	DeSitterProperPlacement()).  So when α < χ its nearest point lies at the angle χ − α,
//	where
//
//		cos(χ − α) = (cos α + sinh d sin α) / cosh d,
//
//	and when α ≥ χ the observer is inside it.

static bool DeSitterObjectUnseen(
	double	aCosh,		//	cosh d, d being the distance from the observer to the object's center
	double	aSine,		//	sin α, in [0, 1]:  the object's proper angular radius α
	double	aBlackCosh)	//	from DeSitterBlackCosh(), or INFINITY
{
	//	Does every point of the object lie at least as far as cosh d = aBlackCosh?
	double	theCosine,
			theSinh;

	if ( ! (aBlackCosh < INFINITY) )
		return false;
	if (aSine <= 0.0)
		return aCosh >= aBlackCosh;
	theSinh = sqrt(aCosh * aCosh - 1.0);
	if ( ! (theSinh > aSine * aCosh) )	//	tanh d ≤ sin α:  the observer is inside the object
		return false;
	theCosine = sqrt(1.0 - aSine * aSine);

	//	cos(χ − α) ≤ 1/aBlackCosh
	return (theCosine + theSinh * aSine) * aBlackCosh <= aCosh;
}

//	Version 6.3.2:  when the sizes of a row's objects vary (see itsVariety in ModelData),
//	a far tile may hold a few objects large enough to reach nearer than the black end and
//	many that lie wholly beyond it.  An object at distance d has a point nearer than
//	cosh d = B when α > χ − β, with cos β = 1/B, that is, when
//
//		sin α > sin(χ − β) = (sinh d − √(B² − 1)) / (B cosh d).
//
//	The right side grows with d, so in a tile whose objects lie no nearer than d it holds
//	for none of the objects whose sizes fall short of it there.  CollectDeSitterObjects()
//	visits only the tile's objects whose entries of the row's variety are large enough,
//	found from the entries themselves (see ObjectsWithEntry()), when they are few.

#define MAX_DE_SITTER_CANDIDATES	64	//	the most objects of a tile visited that way

typedef struct
{
	float		itsSize;	//	the entry's size factor
	uint32_t	itsEntry;	//	its index in the row's variety
} SizedEntry;

static unsigned int ObjectsWithEntry(
	uint32_t		anEntry,			//	an entry of the row's variety
	bool			anOwnEntriesFlag,	//	does each tile have its own objects (see OwnObjectsPerTile())?
	uint32_t		aTileSeed,			//	the tile's itsScatterSeed
	unsigned int	aFirst,				//	the row's first point, as in VarietyEntryIndex()
	unsigned int	aCount,				//	the tile's objects k = 0, 1, …, aCount − 1
	unsigned int	*someIndices,		//	output:  the objects that take anEntry, in increasing order
	unsigned int	aMaxNumIndices)
{
	//	Which of the tile's objects take anEntry, as VarietyEntryIndex() gives the entries?
	//	Returns how many, or aMaxNumIndices + 1 when they don't all fit.
	//
	//	Without each tile's own objects, object k takes entry k mod N, N being VARIETY_POOL_SIZE,
	//	a power of 2.  With them, object k takes (s + (f + k) t) mod N, where s and t are the
	//	low and high 16 bits of the tile's seed and f is aFirst.  Let g be the largest power of 2
	//	that divides t mod N (g = N when t mod N = 0), and M = N/g.  Then (f + k) t ≡ e − s (mod N)
	//	has solutions only when g divides e − s, and they are f + k ≡ ((e − s)/g) (t/g)⁻¹ (mod M),
	//	t/g being odd.
	uint32_t		theStep,
					theTarget,
					g,
					u,
					theInverse;
	unsigned int	theStart,
					M,
					k,
					theNum;

	if ( ! anOwnEntriesFlag )
	{
		theStart	= anEntry;
		M			= VARIETY_POOL_SIZE;
	}
	else
	{
		theStep		= (aTileSeed >> 16) & (VARIETY_POOL_SIZE - 1);
		theTarget	= (anEntry - (aTileSeed & 0xFFFFu)) & (VARIETY_POOL_SIZE - 1);
		g			= (theStep != 0 ? theStep & (~theStep + 1u) : VARIETY_POOL_SIZE);
		M			= VARIETY_POOL_SIZE / g;
		if ((theTarget & (g - 1)) != 0)
			return 0;

		//	the inverse of the odd number u modulo 2³², right to 3 bits at first
		//	(u² ≡ 1 mod 8), and each step doubles the bits that are right
		//	(when t mod N = 0, u = 0 and M = 1, so that every object takes entry s)
		u			= theStep / g;
		theInverse	= u;
		theInverse	*= 2u - u * theInverse;
		theInverse	*= 2u - u * theInverse;
		theInverse	*= 2u - u * theInverse;
		theStart	= ((theTarget / g) * theInverse - aFirst) & (M - 1);
	}

	theNum = 0;
	for (k = theStart; k < aCount; k += M)
	{
		if (theNum >= aMaxNumIndices)
			return aMaxNumIndices + 1;
		someIndices[theNum++] = k;
	}

	return theNum;
}

static void SortIndices(
	unsigned int	*someIndices,
	unsigned int	aNum)
{
	//	a few objects' numbers in increasing order
	unsigned int	i,
					j,
					theIndex;

	for (i = 1; i < aNum; i++)
	{
		theIndex = someIndices[i];
		for (j = i; j > 0 && someIndices[j - 1] > theIndex; j--)
			someIndices[j] = someIndices[j - 1];
		someIndices[j] = theIndex;
	}
}

//	Version 6.3.4:  the rows' objects in one pass over the tiles.  Versions 6.2 to 6.3.3 walked
//	the tiles once for each row, and looked at every object of every tile within reach, in view
//	or not:  at the full depth of a hyperbolic space with eleven rows shown, 100 ms a frame on
//	one core in a 90° view and 400 ms in a narrow one.  CollectDeSitterRows() walks the tiles once
//	for all the rows, passes over a tile for a row when none of the row's objects there may show
//	in the view, and keeps of each object only what is needed to find its matrix again
//	(DeSitterRecord).  DeSitterRowObjects() then makes the matrices of the objects kept, in their
//	order near to far.  The objects kept, and their matrices, are those that versions 6.3.2 and
//	6.3.3 kept, one row at a time.
//
//	A tile out of view.  The view's sides are planes through the observer, with inward unit
//	normals N in the hyperplane w = 0 (see MakeCullingHyperplanes()).  An object whose center y
//	lies at distance d from the observer, with the proper angular radius α, sin α = k (see
//	DeSitterObjectUnseen() above), may show in the view when, for each side,
//
//		y·N ≥ − k cosh d = − k y_w
//
//	(the test that CollectDeSitterRows() applies to each object).  With k < 1 the vector
//	U = (N, −k)/√(1 − k²) has <U, U> = 1 for the Lorentz inner product <a, b> = a_x b_x + a_y b_y
//	+ a_z b_z − a_w b_w, and y·N + k y_w = √(1 − k²) <y, U>, where <y, U> is sinh of the signed
//	distance from y to the plane of the points p with <p, U> = 0.  The centers of a tile's
//	objects lie within the reach R of the tile's center x (see theReach below), so their signed
//	distances to that plane exceed that of x by R at most, and none of them may show when
//
//		x·N + k x_w < − sinh R √(1 − k²)
//
//	for one of the sides.  An object of a larger size shows wherever a smaller one does, so k is
//	the row's largest (theLargestSine).  The test leaves a margin of 10⁻⁹ x_w, far more than the
//	rounding of either side.

#define DE_SITTER_FIRST_ROOM	4096	//	the records a row has room for at first (the room doubles as needed)
#define DE_SITTER_MATRIX_BLOCK	4096	//	the objects whose matrices DeSitterRowObjects() makes on one core at a time
#define DE_SITTER_NO_TILE		0xFFFFFFFFu

typedef struct
{
	double		itsCosh;	//	cosh d, d being the distance from the observer to the object's center
	uint32_t	itsTile;	//	the object's tile:  its place in the collection's itsTiles
	uint16_t	itsObject;	//	the object's number k in its tile
	uint16_t	itsEntry;	//	its entry of the row's variety (see VarietyEntryIndex())
} DeSitterRecord;
_Static_assert(MAX_DENSE_OBJECTS <= 0x10000 && MAX_FACE_CENTERS <= 0x10000 && MAX_VERTEX_CLASSES <= 0x10000
			&& VARIETY_POOL_SIZE <= 0x10000, "a DeSitterRecord keeps an object's number and its entry in 16 bits");

typedef struct
{
	Matrix		itsTileView;	//	the tile's matrix, then the view matrix
	uint32_t	itsCell,		//	the tile's place in the honeycomb
				itsSeed;		//	and its itsScatterSeed
} DeSitterTile;

typedef struct
{
	//	The row's settings, found once for the pass (see PlanDeSitterRow()).
	bool			itsActive;			//	does the pass collect this row's objects?
	ObjectLocation	itsLocation;
	unsigned int	itsGroup,			//	for scattered objects:  the row whose points they take,
					itsFirst,			//		their first point,
					itsNumAnchors,		//		and how many a tile has at most (for the others too)
					itsEntryFirst;		//	the first point of the row's variety entries
	uint64_t		itsAllClasses;		//	for objects at vertices:  every vertex class
	Vector			*itsAnchors;		//	where the row's objects lie in their tiles:  the face centers, the vertex classes'
										//		representatives, the pool or the row's own points;  NULL at the tiles' centers
	unsigned int	itsNumPlacements;	//	how many of itsAnchors the row's objects may take (see DeSitterAnchorIndex())
	bool			itsDifferentFlag,	//	does each tile take its own points from the pool?
					itsVarietyFlag,
					itsOwnEntriesFlag,
					itsFrustumFlag,		//	only the objects that may show in the view?
					itsTileViewTest,	//	the test of a whole tile against the view (see above)
					itsEntryViewTest,	//	with variety, that test again with each object's own size
					itsSizeOrderFlag;	//	far tiles:  only the entries large enough (see ObjectsWithEntry())
	double			itsKleinRadius,
					itsReachFactor,		//	exp(−R)
					itsLargestSine,		//	k, for the whole tile
					itsViewOffset,		//	sinh R √(1 − k²) plus the margin's share (see above)
					itsBlackRoot;
	SizedEntry		itsBySize[VARIETY_POOL_SIZE];	//	with itsSizeOrderFlag:  the entries from the largest size down
	double			itsEntryOffsets[VARIETY_POOL_SIZE];	//	with itsEntryViewTest:  each entry's sinh R √(1 − k²)

	//	The objects kept, in the order met and, once the pass is over, near to far.
	DeSitterRecord	*itsRecords;
	unsigned int	itsNumRecords,
					itsRoom;
	bool			itsCapped;			//	were objects left out for want of room?
} DeSitterRow;

struct DeSitterCollection
{
	ModelData		*itsModelData;
	Honeycomb		*itsHoneycomb;		//	the tiles of the pass
	DeSitterTile	*itsTiles;			//	the tiles that hold objects kept, with their view matrices
	unsigned int	itsNumTiles,
					itsTileRoom;
	DeSitterRow		itsRows[NUM_OBJECT_SLOTS];
};

static inline void PointTimesMatrix(
	const Vector	*aPoint,
	const Matrix	*aMatrix,
	Vector			*aProduct)
{
	//	Version 6.3.4:  VectorTimesMatrix(), inline, for the de Sitter view's many objects.
	unsigned int	j;

	for (j = 0; j < 4; j++)
		aProduct->v[j]	= aPoint->v[0] * aMatrix->m[0][j]
						+ aPoint->v[1] * aMatrix->m[1][j]
						+ aPoint->v[2] * aMatrix->m[2][j]
						+ aPoint->v[3] * aMatrix->m[3][j];
}

static inline unsigned int DeSitterAnchorIndex(
	const DeSitterRow	*aRow,
	uint32_t			aTileSeed,	//	the tile's itsScatterSeed
	unsigned int		k)			//	the object's number in its tile
{
	//	Where object k of the row lies in its tile:  its place in the row's itsAnchors.
	//	A scattered object of a row whose tiles each take their own points has the point
	//	of the pool that the GPU functions take for it.
	if (aRow->itsLocation == ObjectsScattered)
		return (aRow->itsDifferentFlag ?
				((aTileSeed & 0xFFFFu) + (aRow->itsFirst + k) * (aTileSeed >> 16)) & (SCATTER_POOL_SIZE - 1) :
				aRow->itsFirst + k);
	else
		return k;
}

static inline Vector *DeSitterAnchor(
	const DeSitterRow	*aRow,
	uint32_t			aTileSeed,	//	the tile's itsScatterSeed
	unsigned int		k)			//	the object's number in its tile
{
	//	Where object k of the row lies in its tile, in the tile's own coordinates,
	//	or NULL for an object at the tile's center.
	return (aRow->itsAnchors != NULL ? &aRow->itsAnchors[DeSitterAnchorIndex(aRow, aTileSeed, k)] : NULL);
}

static void PlanDeSitterRow(
	ModelData		*md,
	ObjectSlot		aSlot,
	ObjectLocation	aLocation,		//	where the frame draws the row (see SlotDrawLocation())
	double			aKleinRadius,	//	as for CollectDeSitterObjects()
	bool			aFrustumFlag,	//	only the objects that may show in the view?
	double			anOutradius,	//	the Dirichlet domain's
	double			aBlackCosh,		//	from DeSitterBlackCosh()
	DeSitterRow		*aRow)			//	output;  zeroed by the caller, and left inactive if the row has no objects
{
	unsigned int	theGroup,
					theFirst,
					theNumAnchors,
					theEntryFirst,
					e;
	uint64_t		theAllClasses;
	bool			theDifferentFlag,
					theVarietyFlag,
					theOwnEntriesFlag,
					theSizeOrderFlag;
	double			theReach,
					theLargestSine,
					theSine;

	//	The row's objects in a tile:  how many at most, and where.
	theGroup			= (unsigned int) aSlot;
	theFirst			= 0;
	theDifferentFlag	= false;
	theAllClasses		= 0;
	switch (aLocation)
	{
		case ObjectsAtFaceCenters:
			theNumAnchors = (md->itsNumFaceCenters < MAX_FACE_CENTERS ? md->itsNumFaceCenters : MAX_FACE_CENTERS);
			break;

		case ObjectsAtVertices:
			theNumAnchors = (md->itsNumVertexClasses < MAX_VERTEX_CLASSES ? md->itsNumVertexClasses : MAX_VERTEX_CLASSES);
			theAllClasses = (theNumAnchors >= 64 ? ~(uint64_t)0 : (((uint64_t)1 << theNumAnchors) - 1));
			break;

		case ObjectsScattered:
			//	Only the rows of several per tile have scattered objects (see SlotLocation()).
			if ( ! IsSeveralSlot(aSlot) )
				return;
			//	As the renderer's -writeObjectFrame:… takes the row's points.
			theGroup			= (unsigned int) PointsSlot(md, aSlot);
			theFirst			= SeveralCapFirst(md, aSlot);
			theDifferentFlag	= md->itsObjects[theGroup].itsDifferentPerTile;
			theNumAnchors		= SeveralCap(md, aSlot);
			if (theDifferentFlag)
			{
				if (md->itsScatterPoolSize[theGroup] != SCATTER_POOL_SIZE)
					theNumAnchors = 0;
			}
			else
			{
				if (theFirst >= md->itsNumScatterPoints[theGroup])
					theNumAnchors = 0;
				else
				if (theNumAnchors > md->itsNumScatterPoints[theGroup] - theFirst)
					theNumAnchors = md->itsNumScatterPoints[theGroup] - theFirst;
			}
			if (theNumAnchors > MAX_DENSE_OBJECTS)	//	version 6.3:  was MAX_SCATTERED_OBJECTS
				theNumAnchors = MAX_DENSE_OBJECTS;
			break;

		default:	//	ObjectsAtCellCenters
			theNumAnchors = 1;
			break;
	}
	if (theNumAnchors == 0)
		return;

	theVarietyFlag = VarietyActive(md, aSlot);

	//	Version 6.3.2:  the objects' entries of the row's variety, as VarietyEntryIndex()
	//	takes them, with the row's first point found once rather than for each object.
	theOwnEntriesFlag	= OwnObjectsPerTile(md, aSlot);
	theEntryFirst		= (IsSeveralSlot(aSlot) && theOwnEntriesFlag ? SeveralCapFirst(md, aSlot) : 0);

	//	An object's center lies within theReach of its tile's center, so a tile at distance t
	//	from the observer has no object nearer than t − theReach, and cosh(t − theReach) ≥ cosh(t) exp(−theReach).
	theReach		= (aLocation == ObjectsAtFaceCenters || aLocation == ObjectsAtVertices || aLocation == ObjectsScattered ?
						anOutradius : 0.0);

	//	Version 6.3.2:  the largest angular radius α of the row's objects, with the largest size
	//	of the row's variety, lets a tile be passed over when even such an object at its nearest
	//	would be unseen.  (Version 6.3.4:  or would lie out of view;  see above.)
	theLargestSine	= aKleinRadius * (theVarietyFlag ? LargestVarietySize(md, aSlot) : 1.0);
	if (theLargestSine > 1.0)
		theLargestSine = 1.0;

	//	With variety, the row's entries from the largest size down (see ObjectsWithEntry() above).
	theSizeOrderFlag	= (theVarietyFlag && aBlackCosh < INFINITY && aKleinRadius > 0.0 && theNumAnchors > 1);
	if (theSizeOrderFlag)
	{
		for (e = 0; e < VARIETY_POOL_SIZE; e++)
		{
			aRow->itsBySize[e].itsSize	= md->itsVariety[aSlot][e].itsSize;
			aRow->itsBySize[e].itsEntry	= e;
		}
		qsort(aRow->itsBySize, VARIETY_POOL_SIZE, sizeof(SizedEntry), CompareSizedEntries);
		aRow->itsBlackRoot = sqrt((aBlackCosh - 1.0) * (aBlackCosh + 1.0));
	}

	aRow->itsActive			= true;
	aRow->itsLocation		= aLocation;
	switch (aLocation)
	{
		case ObjectsAtFaceCenters:
			aRow->itsAnchors		= md->itsFaceCenters;
			aRow->itsNumPlacements	= theNumAnchors;
			break;

		case ObjectsAtVertices:
			aRow->itsAnchors		= md->itsVertexRepresentatives;
			aRow->itsNumPlacements	= theNumAnchors;
			break;

		case ObjectsScattered:
			aRow->itsAnchors		= (theDifferentFlag ? md->itsScatterPool[theGroup] : md->itsScatterPoints[theGroup]);
			aRow->itsNumPlacements	= (theDifferentFlag ? SCATTER_POOL_SIZE : theFirst + theNumAnchors);
			break;

		default:	//	ObjectsAtCellCenters
			aRow->itsAnchors		= NULL;
			aRow->itsNumPlacements	= 0;
			break;
	}
	aRow->itsGroup			= theGroup;
	aRow->itsFirst			= theFirst;
	aRow->itsNumAnchors		= theNumAnchors;
	aRow->itsEntryFirst		= theEntryFirst;
	aRow->itsAllClasses		= theAllClasses;
	aRow->itsDifferentFlag	= theDifferentFlag;
	aRow->itsVarietyFlag	= theVarietyFlag;
	aRow->itsOwnEntriesFlag	= theOwnEntriesFlag;
	aRow->itsFrustumFlag	= aFrustumFlag;
	aRow->itsSizeOrderFlag	= theSizeOrderFlag;
	aRow->itsKleinRadius	= aKleinRadius;
	aRow->itsReachFactor	= exp( - theReach);
	aRow->itsLargestSine	= theLargestSine;

	//	Version 6.3.4:  the test of a whole tile against the view (see above), for objects
	//	smaller than a hemisphere of the 3-sphere, and with variety, the same test with each
	//	object's own size, before its center is found:  a tile whose largest objects may show
	//	in the view may hold many smaller ones that cannot.  (An entry as large as a hemisphere
	//	gets an offset of INFINITY, which no tile passes.)
	aRow->itsTileViewTest	= (aFrustumFlag && theLargestSine < 1.0);
	aRow->itsViewOffset		= (aRow->itsTileViewTest ?
								sinh(theReach) * sqrt((1.0 - theLargestSine) * (1.0 + theLargestSine)) : 0.0);
	aRow->itsEntryViewTest	= (aRow->itsTileViewTest && theVarietyFlag && theReach > 0.0);
	if (aRow->itsEntryViewTest)
	{
		for (e = 0; e < VARIETY_POOL_SIZE; e++)
		{
			theSine = aKleinRadius * (double) md->itsVariety[aSlot][e].itsSize;	//	as CollectDeSitterRows() finds it
			aRow->itsEntryOffsets[e] = (theSine < 1.0 ?
										sinh(theReach) * sqrt((1.0 - theSine) * (1.0 + theSine)) : INFINITY);
		}
	}
}

static bool MakeRoomForDeSitterRecords(
	DeSitterRecord	**someRecords,	//	input and output:  the records, or NULL for none yet
	unsigned int	*aRoom,			//	input and output:  how many they have room for
	unsigned int	aNeed,			//	room for at least this many records
	unsigned int	aMost,			//	and at most this many, aNeed ≤ aMost
	unsigned int	aFirstRoom)		//	the room at first
{
	//	Version 6.3.4:  room for aNeed records, the room doubling as needed.
	DeSitterRecord	*theRecords;
	unsigned int	theRoom;

	if (aNeed <= *aRoom)
		return true;
	if (aNeed > aMost)
		return false;

	theRoom = (*aRoom < aFirstRoom ? aFirstRoom : (*aRoom <= aMost / 2 ? 2 * *aRoom : aMost));
	if (theRoom < aNeed)
		theRoom = aNeed;
	if (theRoom > aMost)
		theRoom = aMost;

	if (*someRecords == NULL)
		theRecords = (DeSitterRecord *) GET_MEMORY((size_t) theRoom * sizeof(DeSitterRecord));
	else
		theRecords = (DeSitterRecord *) RESIZE_MEMORY(*someRecords, (size_t) theRoom * sizeof(DeSitterRecord));
	if (theRecords == NULL)
		return false;

	*someRecords	= theRecords;
	*aRoom			= theRoom;
	return true;
}

static bool MakeRoomForDeSitterTiles(
	DeSitterTile	**someTiles,	//	input and output:  the tiles, or NULL for none yet
	unsigned int	*aRoom,			//	input and output:  how many they have room for
	unsigned int	aNeed,			//	room for at least this many tiles
	unsigned int	aFirstRoom)		//	the room at first
{
	//	Version 6.3.4:  room for aNeed tiles, the room doubling as needed.
	DeSitterTile	*theTiles;
	unsigned int	theRoom;

	if (aNeed <= *aRoom)
		return true;
	if (aNeed > 0x7FFFFFFFu / sizeof(DeSitterTile))
		return false;

	theRoom = (*aRoom < aFirstRoom ? aFirstRoom : (*aRoom <= 0x7FFFFFFFu / sizeof(DeSitterTile) / 2 ? 2 * *aRoom : aNeed));
	if (theRoom < aNeed)
		theRoom = aNeed;

	if (*someTiles == NULL)
		theTiles = (DeSitterTile *) GET_MEMORY((size_t) theRoom * sizeof(DeSitterTile));
	else
		theTiles = (DeSitterTile *) RESIZE_MEMORY(*someTiles, (size_t) theRoom * sizeof(DeSitterTile));
	if (theTiles == NULL)
		return false;

	*someTiles	= theTiles;
	*aRoom		= theRoom;
	return true;
}

//	Added December 2026 (version 6.3.5):  the order of the de Sitter view's objects from one pass to the
//	next (see SortDeSitterRow()).  An object is known by its tile's place in the honeycomb and its number
//	in the tile.  For each row the honeycomb keeps the objects of the last pass that kept the order,
//	by tile and number as the pass met them, each with its place in the row's list, near to far.
typedef struct
{
	uint32_t	itsCell,	//	the tile's place in the honeycomb
				itsObject,	//	the object's number in its tile
				itsRank;	//	its place in its row's list
} DeSitterOrderEntry;

struct DeSitterOrder
{
	DeSitterOrderEntry	*itsEntries[NUM_OBJECT_SLOTS],	//	each row's objects of the last pass
						*itsSpare[NUM_OBJECT_SLOTS];	//	and room for the next pass's
	unsigned int		itsNumEntries[NUM_OBJECT_SLOTS],
						itsRoom[NUM_OBJECT_SLOTS],
						itsSpareRoom[NUM_OBJECT_SLOTS];
};

#define DE_SITTER_NO_RANK	0xFFFFFFFFu	//	an object that the last pass didn't keep

static void FreeDeSitterOrder(
	struct DeSitterOrder	**anOrder)
{
	unsigned int	s;

	if (anOrder == NULL || *anOrder == NULL)
		return;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		FREE_MEMORY_SAFELY((*anOrder)->itsEntries[s]);
		FREE_MEMORY_SAFELY((*anOrder)->itsSpare[s]);
	}
	FREE_MEMORY_SAFELY(*anOrder);
}

static bool MakeRoomForOrderEntries(
	DeSitterOrderEntry	**someEntries,	//	input and output:  the entries, or NULL for none yet
	unsigned int		*aRoom,			//	input and output:  how many they have room for
	unsigned int		aNeed)			//	room for at least this many entries
{
	//	Version 6.3.5:  room for aNeed entries, the room doubling as needed.
	DeSitterOrderEntry	*theEntries;
	unsigned int		theRoom;

	if (aNeed <= *aRoom)
		return true;
	if (aNeed > 0x7FFFFFFFu / sizeof(DeSitterOrderEntry))
		return false;

	theRoom = (*aRoom < DE_SITTER_FIRST_ROOM ? DE_SITTER_FIRST_ROOM : *aRoom);
	while (theRoom < aNeed)
		theRoom = (theRoom <= 0x7FFFFFFFu / sizeof(DeSitterOrderEntry) / 2 ? 2 * theRoom : aNeed);

	FREE_MEMORY_SAFELY(*someEntries);	//	what they held is no longer needed
	*aRoom		= 0;
	theEntries	= (DeSitterOrderEntry *) GET_MEMORY((size_t) theRoom * sizeof(DeSitterOrderEntry));
	if (theEntries == NULL)
		return false;

	*someEntries	= theEntries;
	*aRoom			= theRoom;
	return true;
}

static __cdecl signed int CompareSortKeys(
	const void	*p1,
	const void	*p2)
{
	//	Version 6.3.5:  for a long run of the sort's keys (see SortDeSitterRecords()).
	uint64_t	a = *(const uint64_t *) p1,
				b = *(const uint64_t *) p2;

	return (a < b ? -1 : (a > b ? +1 : 0));
}

#define DE_SITTER_SHORT_RUN	32	//	version 6.3.5:  a run of keys this long or shorter gets an insertion sort

static bool SortDeSitterRecords(
	DeSitterRecord	*someRecords,
	unsigned int	aNum,
	const uint32_t	*somePreviousRanks,	//	version 6.3.5:  for each record, by the order met, its place in the last
										//		pass's list, or DE_SITTER_NO_RANK;  NULL keeps the order met
	uint32_t		*someNewRanks)		//	version 6.3.5:  output, may be NULL:  for each record, by the order met,
										//		its place in the sorted list
{
	//	Version 6.3.4:  near to far, and objects at the same distance in the order met.
	//	A record's tile has its place in the collection in the order met, and the objects of
	//	a tile are met in the order of their numbers, so that order is that of itsTile and then
	//	itsObject (see CompareDeSitterRecords()).  A radix sort on the bits of cosh d, eight at
	//	a time from the lowest, gives it:  cosh d ≥ 1, whose bits as an unsigned integer come in
	//	the same order as the numbers, and each pass keeps the order of the one before among
	//	equal bits.  (Versions 6.2 to 6.3.3 sorted the objects themselves with qsort(), each
	//	with its matrix.)  The counts of all the passes come from one look at the records,
	//	since a pass moves the records but changes no count.
	//
	//	Version 6.3.5:  the sort takes the bits of cosh d rounded to 20 bits of fraction (with
	//	DE_SITTER_SORT_HALF and DE_SITTER_SORT_MASK), so that objects equally far from the observer,
	//	whose cosh d differ only by the rounding of the moment, don't change places from one frame
	//	to the next (see CompareCellCenterDistances() on the flicker that the rounding caused).
	//	The radix sort moves keys of 64 bits, the 32 bits of cosh d that it takes and the record's
	//	place in the order met, so four passes suffice, and the records then follow their keys.  With
	//	somePreviousRanks, each run of records at the same rounded cosh d then comes in the order of
	//	the last pass, the records that it didn't keep after the others in the order met (see
	//	SortDeSitterRow() for why).
	//
	//	Returns false if it had no memory for its keys:  the records then come in the order of
	//	CompareDeSitterRecords(), and someNewRanks stays as it was.
	uint64_t		*theKeys,
					*theFrom,
					*theTo,
					*theSwap,
					theBits,
					theHigh,
					theKey;
	DeSitterRecord	*theSorted;
	unsigned int	theCounts[4][256],
					theSum,
					theCount,
					theStart,
					theStop,
					p,
					b,
					n,
					i,
					j;

	if (aNum < 2)
	{
		if (aNum == 1 && someNewRanks != NULL)
			someNewRanks[0] = 0;
		return true;
	}

	theKeys		= (uint64_t *) GET_MEMORY(2 * (size_t) aNum * sizeof(uint64_t));
	theSorted	= (DeSitterRecord *) GET_MEMORY((size_t) aNum * sizeof(DeSitterRecord));
	if (theKeys == NULL || theSorted == NULL)
	{
		FREE_MEMORY_SAFELY(theKeys);
		FREE_MEMORY_SAFELY(theSorted);
		qsort(someRecords, aNum, sizeof(DeSitterRecord), CompareDeSitterRecords);
		return false;
	}

	//	Each key:  the 32 bits of cosh d that count, and below them the record's place in the order met.
	memset(theCounts, 0, sizeof(theCounts));
	for (n = 0; n < aNum; n++)
	{
		memcpy(&theBits, &someRecords[n].itsCosh, sizeof(theBits));
		theKeys[n] = ((theBits + DE_SITTER_SORT_HALF) & DE_SITTER_SORT_MASK) | (uint64_t) n;
		for (p = 0; p < 4; p++)
			theCounts[p][(theKeys[n] >> (32 + 8 * p)) & 0xFF]++;
	}

	theFrom	= theKeys;
	theTo	= theKeys + aNum;
	for (p = 0; p < 4; p++)
	{
		//	A pass in which every key has the same eight bits would change nothing.
		if (theCounts[p][(theFrom[0] >> (32 + 8 * p)) & 0xFF] == aNum)
			continue;

		theSum = 0;
		for (b = 0; b < 256; b++)
		{
			theCount		= theCounts[p][b];
			theCounts[p][b]	= theSum;
			theSum			+= theCount;
		}
		for (n = 0; n < aNum; n++)
			theTo[theCounts[p][(theFrom[n] >> (32 + 8 * p)) & 0xFF]++] = theFrom[n];

		theSwap	= theFrom;
		theFrom	= theTo;
		theTo	= theSwap;
	}

	//	Version 6.3.5:  each run of keys at the same rounded cosh d in the order of the last pass.
	//	For the while, a key holds the record's place in the last pass's list in place of cosh d:
	//	sorted as numbers, the keys then come in that order, and those of records that the last pass
	//	didn't keep (DE_SITTER_NO_RANK) after the others in the order met.
	if (somePreviousRanks != NULL)
	{
		for (theStart = 0; theStart < aNum; theStart = theStop)
		{
			theHigh = theFrom[theStart] & DE_SITTER_SORT_MASK;
			for (theStop = theStart + 1; theStop < aNum && (theFrom[theStop] & DE_SITTER_SORT_MASK) == theHigh; theStop++)
				;
			if (theStop - theStart < 2)
				continue;

			for (i = theStart; i < theStop; i++)
			{
				n			= (unsigned int) (theFrom[i] & 0xFFFFFFFFu);
				theFrom[i]	= ((uint64_t) somePreviousRanks[n] << 32) | (uint64_t) n;
			}
			if (theStop - theStart <= DE_SITTER_SHORT_RUN)
			{
				for (i = theStart + 1; i < theStop; i++)
				{
					theKey = theFrom[i];
					for (j = i; j > theStart && theFrom[j - 1] > theKey; j--)
						theFrom[j] = theFrom[j - 1];
					theFrom[j] = theKey;
				}
			}
			else
				qsort(&theFrom[theStart], theStop - theStart, sizeof(uint64_t), CompareSortKeys);
			for (i = theStart; i < theStop; i++)
				theFrom[i] = theHigh | (theFrom[i] & 0xFFFFFFFFu);
		}
	}

	//	The records in their keys' order.
	for (n = 0; n < aNum; n++)
	{
		i				= (unsigned int) (theFrom[n] & 0xFFFFFFFFu);
		theSorted[n]	= someRecords[i];
		if (someNewRanks != NULL)
			someNewRanks[i] = n;
	}
	memcpy(someRecords, theSorted, (size_t) aNum * sizeof(DeSitterRecord));

	FREE_MEMORY_SAFELY(theKeys);
	FREE_MEMORY_SAFELY(theSorted);

	return true;
}

static void SortDeSitterRow(
	DeSitterCollection		*aCollection,
	ObjectSlot				aSlot,
	struct DeSitterOrder	*anOrder)	//	the order of the last pass that kept it, which this pass's then
										//		replaces, or NULL to keep objects at the same rounded cosh d
										//		in the order met
{
	//	Added December 2026 (version 6.3.5):  the row's objects near to far (see SortDeSitterRecords()),
	//	and with anOrder, objects at the same rounded cosh d in the order of the last pass, those that it
	//	didn't keep after the others in the order met.  The rounding takes in the rounding of the moment,
	//	which used to set the order of objects equally far from the observer.  The order kept takes in
	//	the rest:  two objects whose cosh d differ by less than the step lie now in one step and now in
	//	two, from one frame to the next, and with the order met for objects in one step the order would
	//	change back and forth wherever the order met and the distances' disagree.  Such objects are
	//	common on a long straight flight that started on a mirror of the tiling (see
	//	CullAndSortVisibleCells()):  in Mirrored Dodecahedron, after 15 to 25 units of flight, the order
	//	met made thousands of such changes in 3,000 frames.  With the order kept, two objects change
	//	places only when their rounded cosh d say so, which they do once as the two pass each other.
	//	The objects of the row, each with its place in the list, then replace the last pass's in anOrder.
	//	With no memory for that, anOrder forgets the row's order.
	DeSitterRow			*theRow	= &aCollection->itsRows[aSlot];
	DeSitterOrderEntry	*theOld,
						*theNew,
						*theSwap;
	uint32_t			*theRanks;
	unsigned int		theNum	= theRow->itsNumRecords,
						theNumOld,
						theSwapRoom,
						i,
						j;

	if (anOrder == NULL)
	{
		(void) SortDeSitterRecords(theRow->itsRecords, theNum, NULL, NULL);
		return;
	}

	theRanks = (theNum > 0 ? (uint32_t *) GET_MEMORY(2 * (size_t) theNum * sizeof(uint32_t)) : NULL);
	if (theNum > 0
	 && (theRanks == NULL || ! MakeRoomForOrderEntries(&anOrder->itsSpare[aSlot], &anOrder->itsSpareRoom[aSlot], theNum)))
	{
		FREE_MEMORY_SAFELY(theRanks);
		(void) SortDeSitterRecords(theRow->itsRecords, theNum, NULL, NULL);
		anOrder->itsNumEntries[aSlot] = 0;
		return;
	}

	//	The records come in the order met:  by tile in the honeycomb's order, and in a tile by number.
	//	The last pass's objects come in that order too, so one walk through both finds each record's
	//	place in the last pass's list.
	theOld		= anOrder->itsEntries[aSlot];
	theNumOld	= anOrder->itsNumEntries[aSlot];
	theNew		= anOrder->itsSpare[aSlot];
	for (i = 0, j = 0; i < theNum; i++)
	{
		theNew[i].itsCell	= aCollection->itsTiles[theRow->itsRecords[i].itsTile].itsCell;
		theNew[i].itsObject	= theRow->itsRecords[i].itsObject;
		theNew[i].itsRank	= DE_SITTER_NO_RANK;
		while (j < theNumOld
		 && (theOld[j].itsCell < theNew[i].itsCell
		  || (theOld[j].itsCell == theNew[i].itsCell && theOld[j].itsObject < theNew[i].itsObject)))
		{
			j++;
		}
		theRanks[i] = (j < theNumOld && theOld[j].itsCell == theNew[i].itsCell && theOld[j].itsObject == theNew[i].itsObject ?
						theOld[j].itsRank : DE_SITTER_NO_RANK);
	}

	if (SortDeSitterRecords(theRow->itsRecords, theNum, theRanks, theRanks + theNum))
	{
		for (i = 0; i < theNum; i++)
			theNew[i].itsRank = theRanks[theNum + i];

		//	This pass's order replaces the last one's.
		theSwap							= anOrder->itsEntries[aSlot];
		anOrder->itsEntries[aSlot]		= anOrder->itsSpare[aSlot];
		anOrder->itsSpare[aSlot]		= theSwap;
		theSwapRoom						= anOrder->itsRoom[aSlot];
		anOrder->itsRoom[aSlot]			= anOrder->itsSpareRoom[aSlot];
		anOrder->itsSpareRoom[aSlot]	= theSwapRoom;
		anOrder->itsNumEntries[aSlot]	= theNum;
	}
	else
		anOrder->itsNumEntries[aSlot] = 0;

	FREE_MEMORY_SAFELY(theRanks);
}

typedef struct
{
	//	Version 6.3.4:  what a block of tiles needs from the pass, the same for every block.
	ModelData			*itsModelData;
	Honeycomb			*itsHoneycomb;
	const Matrix		*itsViewMatrix;
	const DeSitterRow	*itsRows;			//	the rows' settings, which no block changes
	double				itsPlanes[4][4],	//	the view's sides, with a view (see MakeCullingHyperplanes())
						itsTileLimit,
						itsLimitCosh,
						itsBlackCosh;
	bool				itsViewFlag,
						itsFillFlag,
						itsViewIsPlain;
} DeSitterPass;

typedef struct
{
	//	Version 6.3.4:  what a block of tiles finds:  each row's objects kept, in the order met,
	//	with their tiles' places in the block's own itsTiles.
	DeSitterRecord	*itsRecords[NUM_OBJECT_SLOTS];
	unsigned int	itsNumRecords[NUM_OBJECT_SLOTS],
					itsRoom[NUM_OBJECT_SLOTS],
					itsMost[NUM_OBJECT_SLOTS];	//	the most records the block keeps for a row:  0 for a row
												//		that it doesn't collect, otherwise one more than the
												//		row has room for, which tells whether the row is capped
	DeSitterTile	*itsTiles;
	unsigned int	itsNumTiles,
					itsTileRoom;
	bool			itsFailedFlag;				//	no memory for what it found
} DeSitterBlock;

#define DE_SITTER_BLOCK_FIRST_ROOM	256	//	the records, or tiles, a block has room for at first
#define DE_SITTER_MAX_BLOCKS		16	//	the most blocks of tiles the pass walks at once

//	Version 6.3.4:  how many tiles a block has (the tests try other numbers;  see CollectDeSitterRows()).
unsigned int	gDeSitterTilesPerBlock	= DE_SITTER_TILES_PER_BLOCK;

static void WalkDeSitterTiles(
	const DeSitterPass	*aPass,
	unsigned int		aStart,		//	the block's tiles i, aStart ≤ i < aStop, in the honeycomb's order
	unsigned int		aStop,
	DeSitterBlock		*aBlock)	//	input and output:  what the block finds is added to it
{
	//	Version 6.3.4:  each row's objects that the de Sitter view keeps in a block of tiles,
	//	as versions 6.3.2 and 6.3.3 found them one row at a time (see CollectDeSitterRows()).
	ModelData			*md;
	Honeycomb			*theHoneycomb;
	const Matrix		*theViewMatrix;
	const DeSitterRow	*theRow;
	DeSitterRecord		*theRecord;
	Honeycell			*theCell;
	Vector				*theTileCenter,
						*thePoint,
						theObjectCenter;
	Matrix				theTileView;
	unsigned int		theCandidates[MAX_DE_SITTER_CANDIDATES],
						theNumCandidates,
						theNumToVisit,
						theNumCollecting,
						theCount,
						theSeed,
						theEntry,
						i,
						j,
						k,
						m,
						n,
						s;
	uint32_t			theTileSlot;
	double				theTileCosh,
						theInsideDistance,
						theCenterX,
						theCenterY,
						theCenterZ,
						theDot,
						theLeastCosh,
						theSineNeeded,
						theSizeNeeded,
						theSine,
						theCosh,
						theSize,
						theMargin;
	uint64_t			theMask;
	bool				theTilePlainFlag,
						theTileViewReady,
						theCandidatesFlag;

	md				= aPass->itsModelData;
	theHoneycomb	= aPass->itsHoneycomb;
	theViewMatrix	= aPass->itsViewMatrix;

	theNumCollecting = 0;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		if (aBlock->itsNumRecords[s] < aBlock->itsMost[s])
			theNumCollecting++;

	theInsideDistance	= 0.0;
	theCenterX			= 0.0;
	theCenterY			= 0.0;
	theCenterZ			= 0.0;

	for (i = aStart; i < aStop && theNumCollecting > 0 && ! aBlock->itsFailedFlag; i++)
	{
		theCell			= &theHoneycomb->itsCells[i];
		theTileCenter	= &theCell->itsCellCenterInWorldSpace;

		//	cosh of the distance from the observer to the tile's center:
		//	the last coordinate of the center in the observer's coordinates
		theTileCosh	= theTileCenter->v[0] * theViewMatrix->m[0][3]
					+ theTileCenter->v[1] * theViewMatrix->m[1][3]
					+ theTileCenter->v[2] * theViewMatrix->m[2][3]
					+ theTileCenter->v[3] * theViewMatrix->m[3][3];
		if (theTileCosh >= aPass->itsTileLimit)
			continue;

		//	how far the tile's center lies inside the view's nearest side,
		//	as x·N, for the test of the whole tile (see above)
		if (aPass->itsViewFlag)
		{
			theCenterX	= theTileCenter->v[0] * theViewMatrix->m[0][0]
						+ theTileCenter->v[1] * theViewMatrix->m[1][0]
						+ theTileCenter->v[2] * theViewMatrix->m[2][0]
						+ theTileCenter->v[3] * theViewMatrix->m[3][0];
			theCenterY	= theTileCenter->v[0] * theViewMatrix->m[0][1]
						+ theTileCenter->v[1] * theViewMatrix->m[1][1]
						+ theTileCenter->v[2] * theViewMatrix->m[2][1]
						+ theTileCenter->v[3] * theViewMatrix->m[3][1];
			theCenterZ	= theTileCenter->v[0] * theViewMatrix->m[0][2]
						+ theTileCenter->v[1] * theViewMatrix->m[1][2]
						+ theTileCenter->v[2] * theViewMatrix->m[2][2]
						+ theTileCenter->v[3] * theViewMatrix->m[3][2];
			for (j = 0; j < 4; j++)
			{
				theDot = theCenterX * aPass->itsPlanes[j][0] + theCenterY * aPass->itsPlanes[j][1] + theCenterZ * aPass->itsPlanes[j][2];
				if (j == 0 || theDot < theInsideDistance)
					theInsideDistance = theDot;
			}
		}

		theTilePlainFlag	= ((theCell->itsMatrix.itsParity == ImagePositive) == aPass->itsViewIsPlain);
		theSeed				= theCell->itsScatterSeed;
		theTileViewReady	= false;				//	the tile's view matrix isn't made yet
		theTileSlot			= DE_SITTER_NO_TILE;	//	and the tile has no place in the block's itsTiles

		for (s = 0; s < NUM_OBJECT_SLOTS && ! aBlock->itsFailedFlag; s++)
		{
			//	a row the block doesn't collect, or whose objects it has all it may keep
			if (aBlock->itsNumRecords[s] >= aBlock->itsMost[s])
				continue;
			theRow = &aPass->itsRows[s];

			//	a tile none of whose objects of the row may show in the view (see above)
			if (theRow->itsTileViewTest
			 && theInsideDistance + theRow->itsLargestSine * theTileCosh
					< - (theRow->itsViewOffset + 1.0e-9 * theTileCosh))
			{
				continue;
			}

			//	Version 6.3.2:  a tile none of whose objects the settings could keep
			theLeastCosh = theTileCosh * theRow->itsReachFactor;
			if (theLeastCosh < 1.0)
				theLeastCosh = 1.0;
			if (theLeastCosh >= aPass->itsLimitCosh
			 || DeSitterObjectUnseen(theLeastCosh, theRow->itsLargestSine, aPass->itsBlackCosh))
			{
				continue;
			}

			//	the objects that the tile shows
			if (aPass->itsFillFlag && TileFillRowEmpty(theCell->itsFillWord, (ObjectSlot) s))
				continue;
			theCount	= theRow->itsNumAnchors;
			theMask		= theRow->itsAllClasses;
			if (theRow->itsLocation == ObjectsScattered && aPass->itsFillFlag)
			{
				theCount = CellSeveralCount(theHoneycomb, i, s - ObjectSlotSeveral);	//	version 6.3:  was TileFillCount()
				if (theCount > theRow->itsNumAnchors)
					theCount = theRow->itsNumAnchors;
			}
			if (theRow->itsLocation == ObjectsAtVertices && md->itsVertexOwnership != NULL)
				theMask &= md->itsVertexOwnership[i];

			//	Version 6.3.2:  when only a few of the row's entries are large enough for an object
			//	of the tile to reach nearer than the black end, only the objects that take them
			//	(see ObjectsWithEntry() above;  every other object is unseen even at the tile's
			//	least distance, and a margin of 10⁻⁹ leaves rounding to the test below)
			theCandidatesFlag = false;
			if (theRow->itsSizeOrderFlag && theCount > 1)
			{
				theSineNeeded = (sqrt((theLeastCosh - 1.0) * (theLeastCosh + 1.0)) - theRow->itsBlackRoot)
							  / (aPass->itsBlackCosh * theLeastCosh);
				if (theSineNeeded > 0.0)
				{
					theSizeNeeded = (1.0 - 1.0e-9) * theSineNeeded / theRow->itsKleinRadius;
					for (m = 0; m < theCount && m < VARIETY_POOL_SIZE && (double) theRow->itsBySize[m].itsSize > theSizeNeeded; m++)
						;
					if (m < theCount)
					{
						theNumCandidates = 0;
						for (n = 0; n < m && theNumCandidates <= MAX_DE_SITTER_CANDIDATES; n++)
							theNumCandidates += ObjectsWithEntry(theRow->itsBySize[n].itsEntry, theRow->itsOwnEntriesFlag, theSeed,
													theRow->itsEntryFirst, theCount,
													theCandidates + theNumCandidates, MAX_DE_SITTER_CANDIDATES - theNumCandidates);
						if (theNumCandidates <= MAX_DE_SITTER_CANDIDATES)
						{
							SortIndices(theCandidates, theNumCandidates);
							theCandidatesFlag = true;
						}
					}
				}
			}
			theNumToVisit = (theCandidatesFlag ? theNumCandidates : theCount);

			for (n = 0; n < theNumToVisit; n++)
			{
				k = (theCandidatesFlag ? theCandidates[n] : n);

				switch (theRow->itsLocation)
				{
					case ObjectsAtFaceCenters:
						if ( ! (md->itsFaceCenterKinds[k] == FaceCenterPrimary
							 || (md->itsFaceCenterKinds[k] == FaceCenterSelfPaired && theTilePlainFlag)) )
							continue;
						break;

					case ObjectsAtVertices:
						if ((theMask & ((uint64_t)1 << k)) == 0)
							continue;
						break;

					default:
						break;
				}

				//	its entry of the row's variety and its size
				theEntry	= (theRow->itsOwnEntriesFlag ?
								(theSeed & 0xFFFFu) + (theRow->itsEntryFirst + k) * (theSeed >> 16) : k)
							& (VARIETY_POOL_SIZE - 1);
				theSize		= (theRow->itsVarietyFlag ? (double) md->itsVariety[s][theEntry].itsSize : 1.0);
				theSine		= theRow->itsKleinRadius * theSize;
				if (theSine > 1.0)
					theSine = 1.0;

				//	with variety, an object too small to show in the view
				//	wherever it lies in the tile (see PlanDeSitterRow())
				if (theRow->itsEntryViewTest
				 && theInsideDistance + theSine * theTileCosh
						< - (theRow->itsEntryOffsets[theEntry] + 1.0e-9 * theTileCosh))
				{
					continue;
				}

				//	the object's center in the observer's coordinates, and cosh d,
				//	with the tile's view matrix, made once for the tile
				thePoint = DeSitterAnchor(theRow, theSeed, k);
				if (thePoint != NULL)
				{
					if ( ! theTileViewReady )
					{
						MatrixProduct(&theCell->itsMatrix, theViewMatrix, &theTileView);
						theTileViewReady = true;
					}
					PointTimesMatrix(thePoint, &theTileView, &theObjectCenter);
				}
				else	//	the tile's center
				{
					theObjectCenter.v[0] = theCenterX;	//	(0 without a view, which doesn't need them)
					theObjectCenter.v[1] = theCenterY;
					theObjectCenter.v[2] = theCenterZ;
					theObjectCenter.v[3] = theTileCosh;
				}
				theCosh = theObjectCenter.v[3];
				if (theCosh < 1.0)	//	rounding
					theCosh = 1.0;
				if (theCosh >= aPass->itsLimitCosh)	//	version 6.3.2:  "Limit at z = 255"
					continue;

				//	whether it may be seen and show in the view
				if (DeSitterObjectUnseen(theCosh, theSine, aPass->itsBlackCosh))	//	version 6.3.2
					continue;
				if (theRow->itsFrustumFlag)
				{
					theMargin = theSine * theCosh;
					for (j = 0; j < 4; j++)
						if (theObjectCenter.v[0] * aPass->itsPlanes[j][0]
						  + theObjectCenter.v[1] * aPass->itsPlanes[j][1]
						  + theObjectCenter.v[2] * aPass->itsPlanes[j][2] < - theMargin)
							break;
					if (j < 4)
						continue;
				}

				//	room for the object, and the tile's view matrix, once for all the rows:
				//	the tile's matrix, then the view matrix, as -writeAnchoredObjectsIntoBufferSet:…
				//	and the GPU functions make it
				if ( ! MakeRoomForDeSitterRecords(&aBlock->itsRecords[s], &aBlock->itsRoom[s],
						aBlock->itsNumRecords[s] + 1, aBlock->itsMost[s], DE_SITTER_BLOCK_FIRST_ROOM) )
				{
					aBlock->itsFailedFlag = true;
					break;
				}
				if (theTileSlot == DE_SITTER_NO_TILE)
				{
					if ( ! MakeRoomForDeSitterTiles(&aBlock->itsTiles, &aBlock->itsTileRoom,
							aBlock->itsNumTiles + 1, DE_SITTER_BLOCK_FIRST_ROOM) )
					{
						aBlock->itsFailedFlag = true;
						break;
					}
					if ( ! theTileViewReady )
					{
						MatrixProduct(&theCell->itsMatrix, theViewMatrix, &theTileView);
						theTileViewReady = true;
					}
					theTileSlot = aBlock->itsNumTiles++;
					aBlock->itsTiles[theTileSlot].itsCell		= i;
					aBlock->itsTiles[theTileSlot].itsSeed		= theSeed;
					aBlock->itsTiles[theTileSlot].itsTileView	= theTileView;
				}

				theRecord				= &aBlock->itsRecords[s][aBlock->itsNumRecords[s]++];
				theRecord->itsCosh		= theCosh;
				theRecord->itsTile		= theTileSlot;
				theRecord->itsObject	= (uint16_t) k;
				theRecord->itsEntry		= (uint16_t) theEntry;

				//	the most the block keeps for the row:  the objects after this one are left out
				if (aBlock->itsNumRecords[s] >= aBlock->itsMost[s])
				{
					theNumCollecting--;
					break;
				}
			}
		}
	}
}

static bool MergeDeSitterBlock(
	DeSitterCollection	*aCollection,
	const DeSitterBlock	*aBlock,
	unsigned int		aMaxNumObjects)
{
	//	Version 6.3.4:  adds what a block of tiles found to what the blocks before it found:
	//	its tiles, and each row's records up to aMaxNumObjects.  A row that gets fewer of
	//	the block's records than the block has is capped.  (A tile whose records are all left
	//	out keeps its place in itsTiles, which the records after it don't need.)
	//	Returns false when there is no memory for them.
	const DeSitterRecord	*theRecord;
	DeSitterRow				*theRow;
	unsigned int			theTileBase,
							theRoomLeft,
							theTake,
							s,
							n;

	if (aBlock->itsFailedFlag)
		return false;

	theTileBase = aCollection->itsNumTiles;
	if (aBlock->itsNumTiles > 0)
	{
		if ( ! MakeRoomForDeSitterTiles(&aCollection->itsTiles, &aCollection->itsTileRoom,
				theTileBase + aBlock->itsNumTiles, DE_SITTER_FIRST_ROOM) )
		{
			return false;
		}
		memcpy(&aCollection->itsTiles[theTileBase], aBlock->itsTiles, aBlock->itsNumTiles * sizeof(DeSitterTile));
		aCollection->itsNumTiles += aBlock->itsNumTiles;
	}

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		theRow = &aCollection->itsRows[s];
		if (aBlock->itsNumRecords[s] == 0 || ! theRow->itsActive || theRow->itsCapped)
			continue;

		theRoomLeft	= aMaxNumObjects - theRow->itsNumRecords;
		theTake		= (aBlock->itsNumRecords[s] < theRoomLeft ? aBlock->itsNumRecords[s] : theRoomLeft);
		if (theTake > 0)
		{
			if ( ! MakeRoomForDeSitterRecords(&theRow->itsRecords, &theRow->itsRoom,
					theRow->itsNumRecords + theTake, aMaxNumObjects, DE_SITTER_FIRST_ROOM) )
			{
				return false;
			}
			for (n = 0; n < theTake; n++)
			{
				theRecord = &aBlock->itsRecords[s][n];
				theRow->itsRecords[theRow->itsNumRecords]			= *theRecord;
				theRow->itsRecords[theRow->itsNumRecords].itsTile	= theTileBase + theRecord->itsTile;
				theRow->itsNumRecords++;
			}
		}
		if (aBlock->itsNumRecords[s] > theRoomLeft)
			theRow->itsCapped = true;	//	the row's list full:  the objects after these are left out
	}

	return true;
}

DeSitterCollection *CollectDeSitterRows(
	ModelData					*md,
	Matrix						*aViewMatrix,
	double						anImageWidth,	//	the view, as for CullAndSortVisibleCells()
	double						anImageHeight,
	double						aZoomFactor,
	const DeSitterRowRequest	someRequests[NUM_OBJECT_SLOTS],
	unsigned int				aMaxNumObjects,	//	the most objects kept in each row
	bool						aKeepOrderFlag)	//	added December 2026 (version 6.3.5):  objects at the same rounded
												//		cosh d in the order of the last pass that kept it (see SortDeSitterRow())
{
	//	The objects of the rows requested that the de Sitter view keeps (see above) and that may
	//	show in the view, each with its entry of the row's variety, in one pass over the tiles.
	//	The tiles are those CullAndSortVisibleCells() would accept for their distance:
	//	a tile's objects count while its center lies within the drawing depth plus the
	//	Dirichlet domain's outradius of the observer.  A tile shows the objects that the usual drawing shows:
	//	its own number several per tile and no empty row (see RefreshTileFill()), one object
	//	on each face of the tiling (see FaceCenterKind) and one at each vertex (see
	//	RefreshVertexOwnership()).  An object of proper radius ρ at distance d looks
	//	asin(tanh ρ / tanh d) in radius, so it may show when its center lies no farther
	//	outside a side of the view than that:  x·N ≥ − tanh ρ cosh d for the side's
	//	inward unit normal N and the center x in the observer's coordinates.
	//	The tiles go in the honeycomb's order, near to far from the basepoint, so that when
	//	a row has aMaxNumObjects the objects left out are those of the farthest tiles.
	//	(Version 6.3.2:  every object, without the thinning.  Version 6.3.4:  all the rows
	//	in one pass;  see above.)
	//
	//	Version 6.3.4:  the pass walks the tiles in blocks of gDeSitterTilesPerBlock, several
	//	blocks at once on the computer's cores:  one block at first, then twice as many each time,
	//	up to DE_SITTER_MAX_BLOCKS.  Each block keeps, for each row, at most one more object than
	//	the row has room for when the blocks start, and the blocks' objects then join the rows'
	//	in the tiles' order (see MergeDeSitterBlock()), so that the rows get the objects that
	//	one walk over the tiles would give them, in the same order.
	//
	//	Returns NULL when there is nothing to collect, or no memory for it.
	//	DeSitterRowObjects() gives each row's objects, and FreeDeSitterCollection() lets go of them.
	DeSitterCollection	*theCollection;
	DeSitterRow			*theRows;
	DeSitterBlock		*theBlocks;
	struct DeSitterOrder	*theOrder;	//	added December 2026 (version 6.3.5)
	DeSitterPass		thePass;
	const DeSitterPass	*thePassPointer;
	Honeycomb			*theHoneycomb;
	unsigned int		theNumCells,
						theTilesPerBlock,
						theNumBlocks,
						theBlocksAtOnce,
						theStart,
						theStop,
						theRoomLeft,
						theNumCollecting,
						b,
						s;
	double				theOutradius,
						theStopValue;
	bool				theViewFlag,
						theFailedFlag;

	theHoneycomb = md->itsHoneycomb;
	if (md->itsSpaceType != SpaceHyperbolic
	 || theHoneycomb == NULL
	 || md->itsDirichletDomain == NULL
	 || someRequests == NULL
	 || aMaxNumObjects == 0)
	{
		return NULL;
	}

	theCollection = (DeSitterCollection *) GET_MEMORY(sizeof(DeSitterCollection));
	if (theCollection == NULL)
		return NULL;
	memset(theCollection, 0, sizeof(DeSitterCollection));
	theCollection->itsModelData	= md;
	theCollection->itsHoneycomb	= theHoneycomb;
	theRows						= theCollection->itsRows;

	memset(&thePass, 0, sizeof(thePass));
	thePass.itsModelData	= md;
	thePass.itsHoneycomb	= theHoneycomb;
	thePass.itsViewMatrix	= aViewMatrix;
	thePass.itsRows			= theRows;

	//	Which tiles show the rows, and how many of their objects?
	thePass.itsFillFlag = TileFillActive(md);
	if (thePass.itsFillFlag)
		RefreshTileFill(md);

	//	The tiles whose centers lie within the drawing depth plus the outradius of
	//	the observer count, as in CullAndSortVisibleCells().
	theOutradius			= DirichletDomainOutradius(md->itsDirichletDomain);
	thePass.itsTileLimit	= cosh(EffectiveHorizonRadius(md) + theOutradius);

	//	Version 6.3.2:  the objects that the settings leave out (see above).
	thePass.itsLimitCosh	= (md->itsDeSitterRedshiftLimit ? DE_SITTER_LIMIT_COSH : INFINITY);
	thePass.itsBlackCosh	= DeSitterBlackCosh(md);

	//	Each row's settings for the pass.
	theViewFlag			= (anImageWidth > 0.0 && anImageHeight > 0.0);
	theNumCollecting	= 0;
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		if (someRequests[s].itsWanted)
			PlanDeSitterRow(md, (ObjectSlot) s, someRequests[s].itsLocation, someRequests[s].itsKleinRadius,
				someRequests[s].itsInViewOnly && theViewFlag, theOutradius, thePass.itsBlackCosh, &theRows[s]);
		if (theRows[s].itsActive)
			theNumCollecting++;
	}
	if (theNumCollecting == 0)
	{
		FreeDeSitterCollection(&theCollection);
		return NULL;
	}

	thePass.itsViewFlag = theViewFlag;
	if (theViewFlag)
		MakeCullingHyperplanes(anImageWidth, anImageHeight, aZoomFactor, thePass.itsPlanes);
	thePass.itsViewIsPlain = (aViewMatrix->itsParity == ImagePositive);

	//	The tiles sit in the honeycomb near to far from the basepoint, and the observer lies
	//	acosh(m[3][3]) from it, so no tile beyond the drawing depth plus the outradius plus that
	//	distance (and a margin for rounding) can count.
	theStopValue	= cosh(EffectiveHorizonRadius(md) + theOutradius
						+ acosh(aViewMatrix->m[3][3] > 1.0 ? aViewMatrix->m[3][3] : 1.0) + 1.0e-6);
	theNumCells		= NumCellsWithin(theHoneycomb, SpaceHyperbolic, theStopValue);

	theBlocks = (DeSitterBlock *) GET_MEMORY(DE_SITTER_MAX_BLOCKS * sizeof(DeSitterBlock));
	if (theBlocks == NULL)
	{
		FreeDeSitterCollection(&theCollection);
		return NULL;
	}
	memset(theBlocks, 0, DE_SITTER_MAX_BLOCKS * sizeof(DeSitterBlock));

	thePassPointer		= &thePass;
	theTilesPerBlock	= (gDeSitterTilesPerBlock > 0 ? gDeSitterTilesPerBlock : 1);
	theBlocksAtOnce		= 1;
	theFailedFlag		= false;
	for (theStart = 0; theStart < theNumCells && theNumCollecting > 0 && ! theFailedFlag; theStart = theStop)
	{
		//	the blocks' tiles theStart ≤ i < theStop
		theNumBlocks = (unsigned int) (((uint64_t) theNumCells - theStart + theTilesPerBlock - 1) / theTilesPerBlock);
		if (theNumBlocks > theBlocksAtOnce)
			theNumBlocks = theBlocksAtOnce;
		theStop = (unsigned int) ((uint64_t) theStart + (uint64_t) theNumBlocks * theTilesPerBlock < theNumCells ?
					(uint64_t) theStart + (uint64_t) theNumBlocks * theTilesPerBlock : theNumCells);

		for (b = 0; b < theNumBlocks; b++)
		{
			for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			{
				theRoomLeft						= aMaxNumObjects - theRows[s].itsNumRecords;
				theBlocks[b].itsNumRecords[s]	= 0;
				theBlocks[b].itsMost[s]			= ( ! theRows[s].itsActive || theRows[s].itsCapped ? 0 :
													theRoomLeft < UINT_MAX ? theRoomLeft + 1 : theRoomLeft);
			}
			theBlocks[b].itsNumTiles	= 0;
			theBlocks[b].itsFailedFlag	= false;
		}

		{
			unsigned int	theFirstTile	= theStart,
							theLastStop		= theStop,
							theBlockTiles	= theTilesPerBlock;

			dispatch_apply(theNumBlocks, DISPATCH_APPLY_AUTO, ^(size_t aBlock)
			{
				unsigned int	theBlockStart,
								theBlockStop;

				theBlockStart	= theFirstTile + (unsigned int) aBlock * theBlockTiles;	//	< theLastStop
				theBlockStop	= (theLastStop - theBlockStart > theBlockTiles ? theBlockStart + theBlockTiles : theLastStop);
				WalkDeSitterTiles(thePassPointer, theBlockStart, theBlockStop, &theBlocks[aBlock]);
			});
		}

		//	the blocks' objects, in the tiles' order
		for (b = 0; b < theNumBlocks && ! theFailedFlag; b++)
			if ( ! MergeDeSitterBlock(theCollection, &theBlocks[b], aMaxNumObjects) )
				theFailedFlag = true;

		theNumCollecting = 0;
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			if (theRows[s].itsActive && ! theRows[s].itsCapped)
				theNumCollecting++;

		if (theBlocksAtOnce < DE_SITTER_MAX_BLOCKS)
			theBlocksAtOnce *= 2;
	}

	for (b = 0; b < DE_SITTER_MAX_BLOCKS; b++)
	{
		for (s = 0; s < NUM_OBJECT_SLOTS; s++)
			FREE_MEMORY_SAFELY(theBlocks[b].itsRecords[s]);
		FREE_MEMORY_SAFELY(theBlocks[b].itsTiles);
	}
	FREE_MEMORY_SAFELY(theBlocks);

	if (theFailedFlag)
	{
		FreeDeSitterCollection(&theCollection);
		return NULL;
	}

	//	Version 6.3.5:  the order of the last pass that kept it, which the honeycomb keeps
	//	(see SortDeSitterRow()).  With no memory for it, the objects come in the order met.
	theOrder = NULL;
	if (aKeepOrderFlag)
	{
		if (theHoneycomb->itsDeSitterOrder == NULL)
		{
			theHoneycomb->itsDeSitterOrder = (struct DeSitterOrder *) GET_MEMORY(sizeof(struct DeSitterOrder));
			if (theHoneycomb->itsDeSitterOrder != NULL)
				memset(theHoneycomb->itsDeSitterOrder, 0, sizeof(struct DeSitterOrder));
		}
		theOrder = theHoneycomb->itsDeSitterOrder;
	}

	//	each row's objects near to far, the rows at once on the computer's cores
	{
		DeSitterCollection		*theCollectionPointer	= theCollection;
		struct DeSitterOrder	*theOrderPointer		= theOrder;

		dispatch_apply(NUM_OBJECT_SLOTS, DISPATCH_APPLY_AUTO, ^(size_t r)
		{
			if (theRows[r].itsActive)
				SortDeSitterRow(theCollectionPointer, (ObjectSlot) r, theOrderPointer);
			else if (theOrderPointer != NULL)
				theOrderPointer->itsNumEntries[r] = 0;	//	version 6.3.5:  a row not collected forgets its order
		});
	}

	return theCollection;
}

unsigned int DeSitterRowObjects(
	DeSitterCollection	*aCollection,	//	from CollectDeSitterRows(), or NULL
	ObjectSlot			aSlot,
	DeSitterObject		*someObjects,	//	output:  the row's objects, sorted near to far;  room for the
										//		aMaxNumObjects given to CollectDeSitterRows()
	bool				*aCappedFlag)	//	output, may be NULL:  were objects left out for want of room?
{
	//	Version 6.3.4:  each object's instance matrix, as -writeAnchoredObjectsIntoBufferSet:… and
	//	the GPU functions make it:  the object's placement in its tile, then the tile's matrix,
	//	then the view matrix.  Returns the number of objects.
	//	The row's placements are made once, one for each of the points its objects may take,
	//	and the objects' matrices in blocks at once on the computer's cores.
	DeSitterRow		*theRow;
	DeSitterTile	*theTiles;
	DeSitterRecord	*theRecords;
	Matrix			*thePlacements;
	unsigned int	theNumRecords,
					theNumBlocks,
					a;

	if (aCappedFlag != NULL)
		*aCappedFlag = false;

	if (aCollection == NULL
	 || (unsigned int) aSlot >= NUM_OBJECT_SLOTS
	 || someObjects == NULL
	 || ! aCollection->itsRows[aSlot].itsActive)
	{
		return 0;
	}

	theRow			= &aCollection->itsRows[aSlot];
	theTiles		= aCollection->itsTiles;
	theRecords		= theRow->itsRecords;
	theNumRecords	= theRow->itsNumRecords;
	if (theNumRecords == 0)
	{
		if (aCappedFlag != NULL)
			*aCappedFlag = theRow->itsCapped;
		return 0;
	}

	//	The placements, as -writeAnchoredObjectsIntoBufferSet:… makes them:  for an object on a face
	//	or at a vertex, with its axis along the line from the tile's center (see ObjectAnchorPlacement()),
	//	and for a scattered one, the translation to its point.  An object at the tile's center
	//	has none.
	thePlacements = NULL;
	if (theRow->itsAnchors != NULL)
	{
		thePlacements = (Matrix *) GET_MEMORY(theRow->itsNumPlacements * sizeof(Matrix));
		if (thePlacements == NULL)
			return 0;	//	no memory:  no objects
		for (a = 0; a < theRow->itsNumPlacements; a++)
		{
			if (theRow->itsLocation == ObjectsScattered)
				MatrixTranslationToPoint(&thePlacements[a], SpaceHyperbolic, &theRow->itsAnchors[a]);
			else
				ObjectAnchorPlacement(SpaceHyperbolic, &theRow->itsAnchors[a], &thePlacements[a]);
		}
	}

	theNumBlocks = (theNumRecords + DE_SITTER_MATRIX_BLOCK - 1) / DE_SITTER_MATRIX_BLOCK;
	dispatch_apply(theNumBlocks, DISPATCH_APPLY_AUTO, ^(size_t b)
	{
		unsigned int	theStart,
						theStop,
						n;
		DeSitterRecord	*theRecord;
		DeSitterTile	*theTile;

		theStart	= (unsigned int) b * DE_SITTER_MATRIX_BLOCK;
		theStop		= theStart + DE_SITTER_MATRIX_BLOCK;
		if (theStop > theNumRecords)
			theStop = theNumRecords;

		for (n = theStart; n < theStop; n++)
		{
			theRecord	= &theRecords[n];
			theTile		= &theTiles[theRecord->itsTile];
			if (thePlacements != NULL)
				MatrixProduct(&thePlacements[DeSitterAnchorIndex(theRow, theTile->itsSeed, theRecord->itsObject)],
								&theTile->itsTileView, &someObjects[n].itsMatrix);
			else
				someObjects[n].itsMatrix = theTile->itsTileView;
			someObjects[n].itsCoshDistance	= theRecord->itsCosh;
			someObjects[n].itsEntry			= theRecord->itsEntry;
		}
	});

	FREE_MEMORY_SAFELY(thePlacements);

	if (aCappedFlag != NULL)
		*aCappedFlag = theRow->itsCapped;

	return theNumRecords;
}

void FreeDeSitterCollection(
	DeSitterCollection	**aCollection)
{
	unsigned int	s;

	if (aCollection == NULL || *aCollection == NULL)
		return;

	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
		FREE_MEMORY_SAFELY((*aCollection)->itsRows[s].itsRecords);
	FREE_MEMORY_SAFELY((*aCollection)->itsTiles);
	FREE_MEMORY_SAFELY(*aCollection);
}

unsigned int CollectDeSitterObjects(
	ModelData		*md,
	ObjectSlot		aSlot,
	ObjectLocation	aLocation,		//	where the frame draws the row (see SlotDrawLocation())
	Matrix			*aViewMatrix,
	double			anImageWidth,	//	the view, as for CullAndSortVisibleCells();
	double			anImageHeight,	//		a width or height of 0 keeps the objects in every direction
	double			aZoomFactor,
	double			aKleinRadius,	//	no point of one of the row's objects lies farther from the object's center
									//		than this, as |xyz|/w in the object's own coordinates (the tanh
									//		of the distance), before the variety's size factor;  0 for points
	DeSitterObject	*someObjects,	//	output:  the objects kept and in view, sorted near to far
	unsigned int	aMaxNumObjects,
	bool			*aCappedFlag)	//	output, may be NULL:  were objects left out for want of room?
{
	//	The objects of row aSlot that the de Sitter view keeps and that may show in the view,
	//	each with its instance matrix and its entry of the row's variety (see CollectDeSitterRows()).
	//	(Version 6.3.4:  the one row of CollectDeSitterRows();  the renderer takes all its rows
	//	in one pass.)
	DeSitterRowRequest	theRequests[NUM_OBJECT_SLOTS];
	DeSitterCollection	*theCollection;
	unsigned int		theNumObjects;

	if (aCappedFlag != NULL)
		*aCappedFlag = false;

	if ((unsigned int) aSlot >= NUM_OBJECT_SLOTS
	 || someObjects == NULL
	 || aMaxNumObjects == 0)
	{
		return 0;
	}

	memset(theRequests, 0, sizeof(theRequests));
	theRequests[aSlot].itsWanted		= true;
	theRequests[aSlot].itsLocation		= aLocation;
	theRequests[aSlot].itsKleinRadius	= aKleinRadius;
	theRequests[aSlot].itsInViewOnly	= true;	//	in view if the view has a size

	theCollection	= CollectDeSitterRows(md, aViewMatrix, anImageWidth, anImageHeight, aZoomFactor, theRequests, aMaxNumObjects, false);
	theNumObjects	= DeSitterRowObjects(theCollection, aSlot, someObjects, aCappedFlag);
	FreeDeSitterCollection(&theCollection);

	return theNumObjects;
}

static __cdecl signed int CompareDeSitterRecords(
	const void	*p1,
	const void	*p2)
{
	//	Version 6.3.4:  near to far, and at the same distance in the order met
	//	(see SortDeSitterRecords()).  Version 6.3.5:  by the bits of cosh d that the radix sort takes.
	const DeSitterRecord	*a = (const DeSitterRecord *) p1,
							*b = (const DeSitterRecord *) p2;
	uint64_t				theBitsA,
							theBitsB;

	memcpy(&theBitsA, &a->itsCosh, sizeof(theBitsA));
	memcpy(&theBitsB, &b->itsCosh, sizeof(theBitsB));
	theBitsA = (theBitsA + DE_SITTER_SORT_HALF) & DE_SITTER_SORT_MASK;
	theBitsB = (theBitsB + DE_SITTER_SORT_HALF) & DE_SITTER_SORT_MASK;
	if (theBitsA != theBitsB)
		return (theBitsA < theBitsB ? -1 : +1);
	if (a->itsTile != b->itsTile)
		return (a->itsTile < b->itsTile ? -1 : +1);
	return (a->itsObject < b->itsObject ? -1 : (a->itsObject > b->itsObject ? +1 : 0));
}

static __cdecl signed int CompareSizedEntries(
	const void	*p1,
	const void	*p2)
{
	//	Added December 2026 (version 6.3.2):  the larger size first, and equal sizes
	//	by their entries, so that the order is always the same.
	const SizedEntry	*a = (const SizedEntry *) p1,
						*b = (const SizedEntry *) p2;

	if (a->itsSize != b->itsSize)
		return (a->itsSize > b->itsSize ? -1 : +1);
	return (a->itsEntry < b->itsEntry ? -1 : (a->itsEntry > b->itsEntry ? +1 : 0));
}

void DeSitterProperPlacement(
	Matrix	*anOpticalPlacement,	//	input:  an object's placement in the observer's coordinates,
									//		an isometry of hyperbolic space (see DeSitterObject's itsMatrix)
	double	aProperPlacement[4][4])	//	output:  the object's placement in the proper geometry,
									//		a rotation of the 3-sphere
{
	//	The de Sitter view draws an object of a hyperbolic space with its proper shape
	//	(see "The de Sitter view" in CurvedSpacesGPUFunctions.metal), at this placement.
	//
	//	The hyperbolic space is the optical geometry of the observer's static universe.
	//	The point (x, y, z, w) of the hyperboloid is the point (x, y, z, 1)/w of the unit
	//	3-sphere, the universe's proper geometry.  That map keeps angles, and shrinks lengths
	//	at the point by the factor 1/w.  Its derivative takes a tangent vector q at the point c to
	//
	//		(q.xyz − (q.w/c.w) c.xyz,  − q.w/c.w) / c.w.
	//
	//	The object's optical placement M takes the object's center (0, 0, 0, 1) to c and
	//	the unit vectors along the object's axes to tangent vectors q₀, q₁ and q₂ at c:
	//	these are M's rows, because matrices act on row vectors.  The rotation that takes
	//	(0, 0, 0, 1) to c's place on the 3-sphere, and the unit vectors along the axes to the
	//	images of the q's (made unit vectors again, which keeps the object's size), has the rows
	//
	//		(qᵢ.xyz − (qᵢ.w/c.w) c.xyz,  − qᵢ.w/c.w)		for i = 0, 1, 2,
	//		(c.xyz, 1) / c.w.
	//
	//	They are orthonormal because M preserves the Lorentz inner product.
	//	(Version 6.3.2:  in double precision they come out orthonormal to within about
	//	10⁻¹⁶ cosh d, d being the object's distance, as measured:  1.3 × 10⁻¹⁰ at d = 13.45,
	//	among the farthest tiles of the narrowest views, far within the GPU's single
	//	precision.  The view now keeps objects as far as the tiles reach;  versions 6.2
	//	to 6.3.1 kept few beyond d = 6.)
	double			*c,
					theFactor;
	unsigned int	i,
					j;

	c = anOpticalPlacement->m[3];	//	c[3] = cosh d ≥ 1

	for (i = 0; i < 3; i++)
	{
		theFactor = anOpticalPlacement->m[i][3] / c[3];
		for (j = 0; j < 3; j++)
			aProperPlacement[i][j] = anOpticalPlacement->m[i][j] - theFactor * c[j];
		aProperPlacement[i][3] = - theFactor;
	}

	for (j = 0; j < 3; j++)
		aProperPlacement[3][j] = c[j] / c[3];
	aProperPlacement[3][3] = 1.0 / c[3];
}

void WriteDeSitterObjects(
	DeSitterObject	*someObjects,			//	input:  the objects, sorted near to far (see CollectDeSitterObjects())
	unsigned int	aNumObjects,
	simd_float4x4	*somePlainMatrices,		//	output:  the plain objects' placements, near to far
	simd_float4x4	*someReflectedMatrices,	//	output:  the mirror-reversed objects' placements, near to far
	simd_float4x4	*someFullMatrices,		//	output:  all the objects' placements, far to near
	uint32_t		*somePlainEntries,		//	output, in the same three orders:  the objects' entries
	uint32_t		*someReflectedEntries,	//		in their row's variety;  all three may be NULL
	uint32_t		*someFullEntries,
	unsigned int	*aNumPlain,				//	output
	unsigned int	*aNumReflected)			//	output
{
	//	The de Sitter view's objects as the GPU functions take them (see GPU_DE_SITTER_PROPER_SIZE
	//	in CurvedSpacesGPUDefinitions.h):  each object's placement in the proper geometry, in the
	//	three orders of the renderer's instance buffers.  Each array must have room for aNumObjects.
	//	An object is plain, not mirror-reversed, when its matrix has positive parity.
	double			theProperPlacement[4][4];
	simd_float4x4	theMatrix;
	unsigned int	thePlainCount,
					theReflectedCount,
					i;

	thePlainCount		= 0;
	theReflectedCount	= 0;

	for (i = 0; i < aNumObjects; i++)
	{
		DeSitterProperPlacement(&someObjects[i].itsMatrix, theProperPlacement);
		theMatrix = ConvertMatrix44ToSIMD(theProperPlacement);

		if (someObjects[i].itsMatrix.itsParity == ImagePositive)
		{
			somePlainMatrices[thePlainCount] = theMatrix;
			if (somePlainEntries != NULL)
				somePlainEntries[thePlainCount] = someObjects[i].itsEntry;
			thePlainCount++;
		}
		else
		{
			someReflectedMatrices[theReflectedCount] = theMatrix;
			if (someReflectedEntries != NULL)
				someReflectedEntries[theReflectedCount] = someObjects[i].itsEntry;
			theReflectedCount++;
		}

		someFullMatrices[aNumObjects - 1 - i] = theMatrix;
		if (someFullEntries != NULL)
			someFullEntries[aNumObjects - 1 - i] = someObjects[i].itsEntry;
	}

	*aNumPlain		= thePlainCount;
	*aNumReflected	= theReflectedCount;
}

void DeSitterObjectBands(
	DeSitterObject	*someObjects,	//	input:  the objects, sorted near to far
	unsigned int	aNumObjects,
	unsigned int	aNumBands,		//	input:  at least 1
	unsigned int	*someBandEdges)	//	output:  aNumBands + 1 indices;  band b holds the objects
									//		from someBandEdges[b] up to, not including, someBandEdges[b+1]
{
	//	Bands of distance for the de Sitter view's partly transparent objects, which the renderer
	//	draws band by band from the farthest to the nearest, the same bands for every row
	//	(see -encodeObjectsWithEncoder:… in CurvedSpacesRenderer.m).  The objects keep their size
	//	in the proper geometry and are spread evenly through it, so the bands have equal depth there:
	//	band b runs from the proper distance χ = b (π/2)/aNumBands to (b + 1)(π/2)/aNumBands,
	//	and an object at distance d from the observer lies at the χ with cos χ = 1/cosh d.
	unsigned int	b,
					theLow,
					theHigh,
					theMiddle;
	double			theCosine;

	someBandEdges[0] = 0;
	for (b = 1; b < aNumBands; b++)
	{
		//	The first object from someBandEdges[b - 1] on with χ ≥ b (π/2)/aNumBands,
		//	that is with cos χ = 1/cosh d ≤ cos(b (π/2)/aNumBands).
		theCosine	= cos((double) b * (0.5 * PI) / (double) aNumBands);
		theLow		= someBandEdges[b - 1];
		theHigh		= aNumObjects;
		while (theLow < theHigh)
		{
			theMiddle = theLow + (theHigh - theLow) / 2;
			if (theCosine * someObjects[theMiddle].itsCoshDistance < 1.0)
				theLow = theMiddle + 1;
			else
				theHigh = theMiddle;
		}
		someBandEdges[b] = theLow;
	}
	someBandEdges[aNumBands] = aNumObjects;
}
