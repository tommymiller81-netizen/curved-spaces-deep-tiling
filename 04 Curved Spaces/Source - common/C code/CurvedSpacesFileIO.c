//	CurvedSpacesFileIO.c
//
//	Accept files in either UTF-8 or Latin-1,
//	subject to the condition that non-ASCII characters
//	may appear only in comments.  In other words, assume
//	the matrix entries are written using plain 7-bit ASCII only.
//	If using UTF-8, allow but do not require a byte-order-mark.
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling (see "Read Me - Deep Tiling.txt").

#include "CurvedSpaces-Common.h"
#if (defined(HIGH_RESOLUTION_SCREENSHOT) || defined(SHAPE_OF_SPACE_CH_15) || defined(SHAPE_OF_SPACE_CH_16))
#include <math.h>
#endif
#include <math.h>	//	added November 2026, for sinh() and cbrt()
#include <stdio.h>	//	added November 2026, for snprintf()
#include <string.h>	//	added November 2026 (version 4), for memcpy()
#include "GeometryGamesUtilities-Common.h"	//	added November 2026, for GET_MEMORY()


#define HYPERBOLIC_TILING_RADIUS_PADDING	1.0

//	Added November 2026 (version 3):  besides the cone, the telescope build keeps
//	all tiles out to this distance (or to the full build's radius, if smaller),
//	so the scenery around the observer stays in place when the observer turns.
#define TELESCOPE_BALL_RADIUS_HYPERBOLIC	5.0
#define TELESCOPE_BALL_RADIUS_FLAT			11.0

//	How far out to tile hyperbolic spaces (the "horizon radius").
//	Jeff Weeks's original values were 4.0 and 3.0.
//	Each +1.0 multiplies the number of tiles by about e² ≈ 7.4.
#define HYPERBOLIC_HORIZON_RADIUS_LARGE		6.0	//	Seifert-Weber space and mirrored dodecahedron
#define HYPERBOLIC_HORIZON_RADIUS_OTHER		5.0	//	all other hyperbolic spaces


//	A quick-and-dirty hack tiles the mirrored dodecahedron
//	and the Seifert-Weber space (which have relatively large volumes)
//	more deeply than the smaller-volume hyperbolic spaces.
//	A more robust algorithm would examine the size
//	of the fundamental domain.
typedef enum
{
	HyperbolicSpaceGeneric,
	HyperbolicSpaceMirroredDodecahedron,
	HyperbolicSpaceSeifertWeber
} HyperbolicSpaceType;


static bool			StringBeginsWith(Byte *anInputText, Byte *aPossibleBeginning);
static void			RemoveComments(Byte *anInputText);
static ErrorText	ReadMatrices(Byte *anInputText, MatrixList **aMatrixList);
static bool			ReadOneNumber(Byte *aString, double *aValue, Byte **aStoppingPoint, ErrorText *anError);
static ErrorText	LoadGenerators(ModelData *md, MatrixList *aGeneratorList, HyperbolicSpaceType aHyperbolicSpaceType);
static ErrorText	DetectSpaceType(MatrixList *aGeneratorList, SpaceType *aSpaceType);
static double		EstimateNumTiles(MatrixList *aGeneratorList, SpaceType aSpaceType, double aTilingRadius, double *aVolume);	//	added November 2026 (version 4)
static void			PlanLoadProgress(ModelData *md, MatrixList *aGeneratorList);											//	added November 2026 (version 4)


//	Added November 2026 (version 4):  the expected cost of each step of a build,
//	in microseconds per tile, measured with this code for builds of about a million tiles
//	(see "Read Me - Deep Tiling.txt").  They set each stage's share of the progress bar.
//	The whole build takes longer per tile as the tiling grows, about in proportion to
//	N^BUILD_TIME_EXPONENT, which EstimateBuildSeconds() includes.
//	(Version 6.1:  measured again on all eight cores of an Apple M1, 4 performance and
//	4 efficiency cores, since the builds now use all the cores;  version 6.0.1's values,
//	for one core, were 2.5, 2.7, 3.1, 2.0, 0.26, 0.035, 0.03 and the exponent 0.18.
//	The objects at shared vertices are still done on one core.)
#define COST_TILE_HYPERBOLIC		0.27	//	finding the tiles of a hyperbolic space (0.22 to 0.32 in the sample spaces)
#define COST_TILE_FLAT				0.235	//	finding the tiles of a flat space, per pass (0.22 to 0.25)
#define COST_TILE_TELESCOPE			0.40	//	the telescope's search in a hyperbolic space (0.35 to 0.52)
#define COST_TILE_TELESCOPE_FLAT	0.52	//	the same in a flat space (0.46 to 0.58)
#define COST_TILE_SORTING			0.035	//	sorting the tiles, copying them out and freeing the search's memory (0.029 to 0.044)
#define COST_TILE_DOMAIN			0.03	//	the Dirichlet domain (0.016 to 0.068)
#define COST_TILE_HONEYCOMB			0.02	//	the honeycomb (0.016 to 0.034)
#define COST_TILE_VERTICES			0.27	//	objects at the shared vertices of the mirrored dodecahedron (one core)
#define COST_TILE_VERTICES_SHARING	0.002	//	the same, per tile and per stabilizer element
#define BUILD_TIME_EXPONENT			0.10	//	0.01 to 0.17 between one and nine million tiles

//	The searches' steps don't take equal times.  With a fraction x of the tiles done,
//	about x^p of the search's time has passed, with these values of p
//	(see ProgressStage's itsShape), measured on the eight cores of an M1 for builds of
//	0.46 to 3.4 million tiles of the Seifert-Weber space, the mirrored dodecahedron
//	and Hyperbolic First, Second and Third, of 0.3 to 1 million tiles of the cubic and
//	hexagonal 3-tori, and for telescopes of 0.7 to 4 million tiles.
//	(Version 6.0.1's values, for one core, were 0.82, 1.35, 0.95 and 1.40.)
#define SHAPE_TILES_HYPERBOLIC		0.74	//	0.57 to 0.81
#define SHAPE_TILES_FLAT			0.97	//	0.82 to 1.03
#define SHAPE_TELESCOPE_HYPERBOLIC	1.02	//	0.98 to 1.07
#define SHAPE_TELESCOPE_FLAT		0.98	//	0.96 to 1.00


ErrorText LoadGeneratorFile(
	ModelData	*md,
	Byte		*anInputText)	//	zero-terminated, and hopefully UTF-8 or Latin-1
{
	ErrorText			theErrorMessage	= NULL;
	HyperbolicSpaceType	theHyperbolicSpaceType;
	MatrixList			*theGenerators	= NULL;

	//	Make sure we didn't get UTF-16 data by mistake.
	if ((anInputText[0] == 0xFF && anInputText[1] == 0xFE)
	 || (anInputText[0] == 0xFE && anInputText[1] == 0xFF))
	{
		theErrorMessage = u"The matrix file is in UTF-16 format.  Please convert to UTF-8.";
		goto CleanUpLoadGeneratorFile;
	}
	
	//	If a UTF-8 byte-order-mark is present, skip over it.
	if (anInputText[0] == 0xEF && anInputText[1] == 0xBB && anInputText[2] == 0xBF)
		anInputText += 3;

	//	As special cases, check whether anInputText begins with
	//
	//		#	Mirrored Right-Angled Dodecahedron
	//	or
	//		#	Seifert-Weber Dodecahedral Space
	//
	if (StringBeginsWith(anInputText, (Byte *)"#	Mirrored Right-Angled Dodecahedron"))
		theHyperbolicSpaceType = HyperbolicSpaceMirroredDodecahedron;
	else
	if (StringBeginsWith(anInputText, (Byte *)"#	Seifert-Weber Dodecahedral Space"))
		theHyperbolicSpaceType = HyperbolicSpaceSeifertWeber;
	else
		theHyperbolicSpaceType = HyperbolicSpaceGeneric;

	//	Remove comments.
	//	What remains should be plain 7-bit ASCII (common to both UTF-8 and Latin-1).
	RemoveComments(anInputText);

	//	Parse the input text into 4×4 matrices.
	theErrorMessage = ReadMatrices(anInputText, &theGenerators);
	if (theErrorMessage != NULL)
		goto CleanUpLoadGeneratorFile;
		
	//	Load theGenerators.
	theErrorMessage = LoadGenerators(md, theGenerators, theHyperbolicSpaceType);
	if (theErrorMessage != NULL)
		goto CleanUpLoadGeneratorFile;

CleanUpLoadGeneratorFile:

	FreeMatrixList(&theGenerators);

	return theErrorMessage;
}

static bool StringBeginsWith(
	Byte	*anInputText,			//	zero-terminated, UTF-8 or Latin-1
	Byte	*aPossibleBeginning)	//	zero-terminated, UTF-8 or Latin-1
{
	Byte	*a,
			*b;
	
	a = anInputText;
	b = aPossibleBeginning;
	
	while (*b != 0)
	{
		if (*a++ != *b++)
			return false;
	}
	
	return true;
}

static void RemoveComments(
	Byte *anInputText)	//	Zero-terminated input string also serves for output.
{
	//	Remove comments in place.
	//	A comment begins with a '#' character and runs to the end of the line,
	//	which may be marked by '\r' or '\n' or both.
	//	The input text must be zero-terminated.
	//	Both UTF-8 and Latin-1 are acceptable.

	Byte	*r,	//	read  location
			*w;	//	write location

	r = anInputText;
	w = anInputText;

	do
	{
		if (*r == '#')
		{
			do
			{
				r++;
			} while (*r != '\r' && *r != '\n' && *r != 0);
		}
	} while ((*w++ = *r++) != 0);
}


static ErrorText ReadMatrices(
	Byte			*anInputText,	//	zero-terminated comment-free input string
	MatrixList		**aMatrixList)
{
	ErrorText		theErrorMessage		= NULL;
	unsigned int	theNumNumbers		= 0,
					theNumGenerators	= 0;
	Byte			*theMarker			= NULL;
	unsigned int	i,
					j,
					k;

	//	Check the input parameters.
	if (*aMatrixList != NULL)
		return u"ReadMatrices() was passed a non-NULL output pointer.";

	//	Count the number of numbers in anInputText.
	theNumNumbers	= 0;
	theMarker		= anInputText;
	while (ReadOneNumber(theMarker, NULL, &theMarker, &theErrorMessage))
	{
		theNumNumbers++;
	}
	if (theErrorMessage != NULL)
		goto CleanUpReadMatrices;

	//	If anInputText contains a set of 4×4 matrices,
	//	the number of numbers should be a positive multiple of 16.
	if (theNumNumbers % 16 != 0)
	{
		theErrorMessage = u"A matrix generator file should contain a list of 4×4 matrices and nothing else.\nUnfortunately the number of entries in the present file is not a multiple of 16.";
		goto CleanUpReadMatrices;
	}

	//	How many generators?
	theNumGenerators = theNumNumbers / 16;

	//	Allocate space for the matrices.
	*aMatrixList = AllocateMatrixList(theNumGenerators);
	if (*aMatrixList == NULL)
	{
		theErrorMessage = u"Couldn't allocate memory for matrix generators.";
		goto CleanUpReadMatrices;
	}

	//	Reread the string, writing the numbers directly into the matrices,
	//	and then compute the determinant to determine the parity.
	theMarker = anInputText;
	for (i = 0; i < theNumGenerators; i++)
	{
		for (j = 0; j < 4; j++)
			for (k = 0; k < 4; k++)
				if ( ! ReadOneNumber(theMarker, &(*aMatrixList)->itsMatrices[i].m[j][k], &theMarker, NULL) )
				{
					theErrorMessage = u"\"Impossible\" error in ReadMatrices().";
					goto CleanUpReadMatrices;
				}
		(*aMatrixList)->itsMatrices[i].itsParity =
			(MatrixDeterminant(&(*aMatrixList)->itsMatrices[i]) > 0.0) ?
			ImagePositive : ImageNegative;
	}

CleanUpReadMatrices:

	if (theErrorMessage != NULL)
		FreeMatrixList(aMatrixList);

	return theErrorMessage;
}


static bool ReadOneNumber(
	Byte		*aString,			//	input, null-terminated string
	double		*aValue,			//	output, may be null
	Byte		**aStoppingPoint,	//	output, may be null, *aStoppingPoint may equal aString
	ErrorText	*anError)			//	output, may be null
{
	char		*theStartingPoint	= NULL,
				*theStoppingPoint	= NULL;
	double		theNumber			= 0.0;

	theStartingPoint = (char *) aString;

	//	The strtod() documentation defines whitespace as spaces and tabs only.
	//	In practice strtod() also skips over newlines, but one hates
	//	to rely on undocumented behavior, so skip over all whitespace
	//	before calling strtod().
	while (*theStartingPoint == ' '
		|| *theStartingPoint == '\t'
		|| *theStartingPoint == '\r'
		|| *theStartingPoint == '\n')
	{
		theStartingPoint++;
	}

	//	Try to read a number.
	theNumber = strtod(theStartingPoint, &theStoppingPoint);

	//	Did we get one?
	//
	//	Note:  When strtod() fails it returns 0.0, making it awkward to distinguish
	//	failure from a successfully read 0.0.   The documentation doesn't say exactly
	//	what to expect from errno when no conversion can be done.
	//	The practical (and safe) approach seems to be to check whether
	//	theStoppingPoint differs from the theStartingPoint.

	if (theStoppingPoint != theStartingPoint)	//	success
	{
		if (aValue != NULL)
			*aValue = theNumber;

		if (aStoppingPoint != NULL)
			*aStoppingPoint = (Byte *) theStoppingPoint;

		if (anError != NULL)
			*anError = NULL;

		return true;
	}
	else										//	failure
	{
		if (aValue != NULL)
			*aValue = 0.0;

		if (aStoppingPoint != NULL)
			*aStoppingPoint = aString;

		//	The only valid reason not to get a number is reaching the end of the string.
		if (anError != NULL)
			*anError = (*theStoppingPoint != 0) ?
				u"Matrix file contains text other than numbers." :	//	bad characters
				NULL;												//	no error

		return false;
	}
}


//	Added November 2026:  objects at the vertices of the tiling.
//	See the comment accompanying MAX_VERTEX_CLASSES in CurvedSpaces-Common.h.

#define MAX_DOMAIN_VERTICES		1024	//	Dirichlet domains with more vertices get no vertex objects
#define VERTEX_MATCH_EPSILON	1e-6	//	relative tolerance for "these two vertices coincide"
#define VERTEX_ORDER_EPSILON	1e-9	//	relative tolerance for "these two distances are equal"

static double DistanceFromBasepoint(
	Vector		*aPoint,		//	normalized relative to aSpaceType
	SpaceType	aSpaceType)
{
	switch (aSpaceType)
	{
		case SpaceHyperbolic:
			return (aPoint->v[3] > 1.0 ? acosh(aPoint->v[3]) : 0.0);

		case SpaceSpherical:
			return acos(aPoint->v[3] < -1.0 ? -1.0 : (aPoint->v[3] > 1.0 ? 1.0 : aPoint->v[3]));

		case SpaceFlat:
			return sqrt(aPoint->v[0]*aPoint->v[0] + aPoint->v[1]*aPoint->v[1] + aPoint->v[2]*aPoint->v[2]);

		default:
			return 0.0;
	}
}

static bool PointsCoincide(
	Vector	*aPointA,
	Vector	*aPointB)
{
	unsigned int	i;

	for (i = 0; i < 4; i++)
		if (fabs(aPointA->v[i] - aPointB->v[i]) > VERTEX_MATCH_EPSILON * (1.0 + fabs(aPointB->v[i])))
			return false;

	return true;
}

static unsigned int FindVertexClassRoot(
	unsigned int	aParent[],
	unsigned int	aVertex)
{
	while (aParent[aVertex] != aVertex)
	{
		aParent[aVertex] = aParent[aParent[aVertex]];	//	path halving
		aVertex = aParent[aVertex];
	}

	return aVertex;
}

static bool TileCenterPrecedes(
	Vector		*aStabilizerCenter,	//	image of the basepoint under a stabilizer element h
	Matrix		*aCellMatrix,		//	the cell's matrix M, so the competing tile's center is (aStabilizerCenter)(M)
	Vector		*aCellCenter,		//	the cell's own center (basepoint)(M)
	SpaceType	aSpaceType)
{
	//	Order tile centers by distance from the basepoint, nearest first,
	//	breaking exact ties by comparing coordinates.  Return true iff
	//	the competing tile's center comes strictly before the cell's own center.
	Vector			theCompetitor;
	double			theCompetitorKey,
					theOwnKey,
					theTolerance;
	unsigned int	i;

	if (aSpaceType == SpaceFlat)
	{
		VectorTimesMatrix(aStabilizerCenter, aCellMatrix, &theCompetitor);
		theCompetitorKey	= theCompetitor.v[0]*theCompetitor.v[0]
							+ theCompetitor.v[1]*theCompetitor.v[1]
							+ theCompetitor.v[2]*theCompetitor.v[2];
		theOwnKey			= aCellCenter->v[0]*aCellCenter->v[0]
							+ aCellCenter->v[1]*aCellCenter->v[1]
							+ aCellCenter->v[2]*aCellCenter->v[2];
	}
	else
	{
		//	Only the last coordinate is needed:  it is cosh(distance)
		//	in hyperbolic space and cos(distance) in spherical space.
		theCompetitorKey	= aStabilizerCenter->v[0] * aCellMatrix->m[0][3]
							+ aStabilizerCenter->v[1] * aCellMatrix->m[1][3]
							+ aStabilizerCenter->v[2] * aCellMatrix->m[2][3]
							+ aStabilizerCenter->v[3] * aCellMatrix->m[3][3];
		theOwnKey			= aCellCenter->v[3];

		if (aSpaceType == SpaceSpherical)
		{
			theCompetitorKey	= -theCompetitorKey;
			theOwnKey			= -theOwnKey;
		}
	}

	theTolerance = VERTEX_ORDER_EPSILON * (1.0 + fmax(fabs(theCompetitorKey), fabs(theOwnKey)));
	if (theCompetitorKey < theOwnKey - theTolerance)
		return true;
	if (theCompetitorKey > theOwnKey + theTolerance)
		return false;

	//	Equal distances:  compare coordinates.
	VectorTimesMatrix(aStabilizerCenter, aCellMatrix, &theCompetitor);
	for (i = 0; i < 4; i++)
	{
		theTolerance = VERTEX_ORDER_EPSILON * (1.0 + fmax(fabs(theCompetitor.v[i]), fabs(aCellCenter->v[i])));
		if (theCompetitor.v[i] < aCellCenter->v[i] - theTolerance)
			return true;
		if (theCompetitor.v[i] > aCellCenter->v[i] + theTolerance)
			return false;
	}

	return false;	//	the same tile
}

static void ComputeVertexClasses(
	ModelData	*md)
{
	//	Sort the Dirichlet domain's vertices into classes, and find the stabilizer
	//	of each class's representative, by checking which group elements take
	//	vertices to vertices.  Any such element moves the basepoint at most twice
	//	the Dirichlet domain's outradius, and the honeycomb lists its cells
	//	in order of increasing distance from the basepoint, so only the first
	//	few cells need checking.
	Vector			*theVertices	= NULL,
					theImage;
	unsigned int	*theParent		= NULL,
					*theFixCount	= NULL,
					theNumVertices,
					theNumScannedCells,
					theNumStabilizerCenters,
					theRepresentatives[MAX_VERTEX_CLASSES],
					theRootA,
					theRootB,
					i,
					j,
					k,
					c;
	double			theScanRadius;
	Honeycell		*theCell;

	ClearVertexClasses(md);

	if (md->itsDirichletDomain == NULL || md->itsHoneycomb == NULL)
		goto CleanUpComputeVertexClasses;

	theVertices	= (Vector *)       GET_MEMORY(MAX_DOMAIN_VERTICES * sizeof(Vector)      );
	theParent	= (unsigned int *) GET_MEMORY(MAX_DOMAIN_VERTICES * sizeof(unsigned int));
	theFixCount	= (unsigned int *) GET_MEMORY(MAX_DOMAIN_VERTICES * sizeof(unsigned int));
	if (theVertices == NULL || theParent == NULL || theFixCount == NULL)
		goto CleanUpComputeVertexClasses;

	theNumVertices = GetDirichletDomainVertices(md->itsDirichletDomain, MAX_DOMAIN_VERTICES, theVertices);
	if (theNumVertices == 0 || theNumVertices == MAX_DOMAIN_VERTICES)
		goto CleanUpComputeVertexClasses;

	for (i = 0; i < theNumVertices; i++)
	{
		theParent[i]	= i;
		theFixCount[i]	= 0;
	}

	theScanRadius = 2.0 * DirichletDomainOutradius(md->itsDirichletDomain) + 1e-3;
	for (c = 0; c < md->itsHoneycomb->itsNumCells; c++)
	{
		theCell = &md->itsHoneycomb->itsCells[c];
		if (DistanceFromBasepoint(&theCell->itsCellCenterInWorldSpace, md->itsSpaceType) > theScanRadius)
			break;

		for (i = 0; i < theNumVertices; i++)
		{
			VectorTimesMatrix(&theVertices[i], &theCell->itsMatrix, &theImage);

			for (j = 0; j < theNumVertices; j++)
			{
				if (PointsCoincide(&theImage, &theVertices[j]))
				{
					if (j == i)
						theFixCount[i]++;	//	counts the identity too
					else
					{
						//	Merge the two classes, keeping the lower index as the root.
						theRootA = FindVertexClassRoot(theParent, i);
						theRootB = FindVertexClassRoot(theParent, j);
						if (theRootA < theRootB)
							theParent[theRootB] = theRootA;
						if (theRootB < theRootA)
							theParent[theRootA] = theRootB;
					}
					break;
				}
			}
		}
	}
	theNumScannedCells = c;

	//	Each class's representative is its lowest-numbered vertex.
	for (i = 0; i < theNumVertices; i++)
	{
		if (FindVertexClassRoot(theParent, i) == i)
		{
			if (md->itsNumVertexClasses == MAX_VERTEX_CLASSES)
				break;	//	any further classes get no objects

			k = md->itsNumVertexClasses++;
			theRepresentatives[k]				= i;
			md->itsVertexRepresentatives[k]		= theVertices[i];
			md->itsVertexClassSizes[k]			= 0;
			md->itsVertexStabilizerOrders[k]	= (theFixCount[i] > 0 ? theFixCount[i] : 1);
		}
	}
	for (i = 0; i < theNumVertices; i++)
	{
		theRootA = FindVertexClassRoot(theParent, i);
		for (k = 0; k < md->itsNumVertexClasses; k++)
			if (theRepresentatives[k] == theRootA)
				md->itsVertexClassSizes[k]++;
	}

	//	Record the images of the basepoint under the non-identity elements
	//	of each representative's stabilizer.  (No element other than the identity
	//	fixes the basepoint, so the identity is the only cell at distance 0.)
	theNumStabilizerCenters = 0;
	for (k = 0; k < md->itsNumVertexClasses; k++)
		theNumStabilizerCenters += md->itsVertexStabilizerOrders[k] - 1;

	md->itsVertexStabilizerCenters = (Vector *) GET_MEMORY((theNumStabilizerCenters > 0 ? theNumStabilizerCenters : 1) * sizeof(Vector));
	if (md->itsVertexStabilizerCenters == NULL)
	{
		md->itsNumVertexClasses = 0;
		goto CleanUpComputeVertexClasses;
	}

	j = 0;
	for (k = 0; k < md->itsNumVertexClasses; k++)
	{
		for (c = 0; c < theNumScannedCells; c++)
		{
			theCell = &md->itsHoneycomb->itsCells[c];
			if (DistanceFromBasepoint(&theCell->itsCellCenterInWorldSpace, md->itsSpaceType) < 1e-6)
				continue;	//	the identity

			VectorTimesMatrix(&md->itsVertexRepresentatives[k], &theCell->itsMatrix, &theImage);
			if (PointsCoincide(&theImage, &md->itsVertexRepresentatives[k])
			 && j < theNumStabilizerCenters)
			{
				md->itsVertexStabilizerCenters[j++] = theCell->itsCellCenterInWorldSpace;
			}
		}
	}

CleanUpComputeVertexClasses:

	FREE_MEMORY_SAFELY(theVertices);
	FREE_MEMORY_SAFELY(theParent);
	FREE_MEMORY_SAFELY(theFixCount);
}

void ClearVertexClasses(
	ModelData	*md)
{
	md->itsNumVertexClasses = 0;
	FREE_MEMORY_SAFELY(md->itsVertexStabilizerCenters);
	FREE_MEMORY_SAFELY(md->itsVertexOwnership);
}

void RefreshVertexOwnership(
	ModelData	*md)
{
	//	Modified November 2026 (version 4):  ComputeVertexOwnership() does the work.
	//	If it is stopped, md->itsVertexOwnership stays NULL.
	uint64_t	*theOwnership	= NULL;

	FREE_MEMORY_SAFELY(md->itsVertexOwnership);

	if (ComputeVertexOwnership(md, md->itsHoneycomb, &theOwnership) == NULL)
		md->itsVertexOwnership = theOwnership;
	else
		FREE_MEMORY_SAFELY(theOwnership);
}

ErrorText ComputeVertexOwnership(
	ModelData	*md,				//	input only:  the vertex classes
	Honeycomb	*aHoneycomb,		//	input only
	uint64_t	**aVertexOwnership)	//	output:  NULL when every cell carries every class
{
	//	For each honeycomb cell and each vertex class, decide whether the cell
	//	carries the object at its copy of the class representative.
	//	The tiles sharing that copy are (h)(M) for h in the representative's
	//	stabilizer, and the one whose center lies nearest the basepoint carries it.
	//
	//	Added November 2026 (version 4):  this function only reads md, so it can
	//	compute the ownership for a honeycomb that isn't installed yet.
	//	It reports its progress and returns BUILD_CANCELLED if stopped.
	unsigned int	theOffsets[MAX_VERTEX_CLASSES],
					theOffset,
					k,
					h,
					c;
	bool			theSharingFlag	= false,
					theOwnerFlag;
	uint64_t		theMask,
					*theOwnership;
	Honeycell		*theCell;

	*aVertexOwnership = NULL;

	if (aHoneycomb == NULL
	 || md->itsNumVertexClasses == 0
	 || md->itsVertexStabilizerCenters == NULL)
		return NULL;

	theOffset = 0;
	for (k = 0; k < md->itsNumVertexClasses; k++)
	{
		theOffsets[k]	= theOffset;
		theOffset		+= md->itsVertexStabilizerOrders[k] - 1;
		if (md->itsVertexStabilizerOrders[k] > 1)
			theSharingFlag = true;
	}

	//	In a manifold every tile carries one object for each class.
	if ( ! theSharingFlag )
		return NULL;

	theOwnership = (uint64_t *) GET_MEMORY(aHoneycomb->itsNumCells * sizeof(uint64_t));
	if (theOwnership == NULL)
		return NULL;	//	every tile sharing a vertex will then draw its own copy

	for (c = 0; c < aHoneycomb->itsNumCells; c++)
	{
		if ((c & 0x3FFF) == 0
		 && ! ReportProgress(ProgressPhaseVertices, c, aHoneycomb->itsNumCells))
		{
			FREE_MEMORY_SAFELY(theOwnership);
			return BUILD_CANCELLED;
		}

		theCell	= &aHoneycomb->itsCells[c];
		theMask	= 0;

		for (k = 0; k < md->itsNumVertexClasses; k++)
		{
			theOwnerFlag = true;
			for (h = 0; h < md->itsVertexStabilizerOrders[k] - 1; h++)
			{
				if (TileCenterPrecedes(	&md->itsVertexStabilizerCenters[theOffsets[k] + h],
										&theCell->itsMatrix,
										&theCell->itsCellCenterInWorldSpace,
										md->itsSpaceType))
				{
					theOwnerFlag = false;
					break;
				}
			}
			if (theOwnerFlag)
				theMask |= ((uint64_t) 1) << k;
		}

		theOwnership[c] = theMask;
	}

	*aVertexOwnership = theOwnership;
	return NULL;
}


double InitialUserSpeed(void)
{
	//	Added November 2026 (version 4), from LoadGenerators(), so that
	//	"Restore Defaults for This Space" can start the observer moving
	//	the same way loading a space does.
#ifdef START_OUTSIDE
	return 2.0 * USER_SPEED_INCREMENT;
#elif defined(PREPARE_FOR_SCREENSHOT)
	return 0.0;
#else
	return 8.0 * USER_SPEED_INCREMENT;	//	slow forward motion (but not too slow!)
#endif
}

void SetStartingPlacement(
	ModelData	*md)
{
	//	Added November 2026 (version 6):  compute the starting view of a space
	//	the Space tab offers (see ComputeStartingPlacement()), and put the observer there,
	//	with the motion stopped.  The caller calls this right after loading the space.
	//	If no starting view can be found, the observer stays at Weeks' starting point.
	md->itsStartingPlacementFlag = (ComputeStartingPlacement(md->itsDirichletDomain, md->itsHoneycomb,
										START_VIEW_HALF_ANGLE, &md->itsStartingPlacement, NULL) == NULL);
	if ( ! md->itsStartingPlacementFlag )
		MatrixIdentity(&md->itsStartingPlacement);
	GoToStartingPlacement(md);
}

void GoToStartingPlacement(
	ModelData	*md)
{
	//	Added November 2026 (version 6):  back to the space's starting view, with the motion stopped.
	if (md->itsStartingPlacementFlag)
		md->itsUserBodyPlacement = md->itsStartingPlacement;
	else
		MatrixIdentity(&md->itsUserBodyPlacement);
	md->itsUserSpeed			= 0.0;
	md->itsPrePauseUserSpeed	= 0.0;
	md->itsChangeCount++;
}

static ErrorText LoadGenerators(
	ModelData			*md,
	MatrixList			*aGeneratorList,
	HyperbolicSpaceType	aHyperbolicSpaceType)
{
	ErrorText	theErrorMessage					= NULL;
	double		theDirichletDomainOutradius;
	MatrixList	*theProvisionalHolonomyGroup	= NULL,
				*theFullHolonomyGroup			= NULL;
	double		theProvisionalNumTiles			= 0.0;	//	added November 2026 (version 4)
#if (defined(HIGH_RESOLUTION_SCREENSHOT) || defined(SHAPE_OF_SPACE_CH_15) || defined(SHAPE_OF_SPACE_CH_16))
	Matrix		theRotation,
				theTranslation;
#endif

	//	Delete any pre-existing Dirichlet domain and honeycomb,
	//	reset the user's placement and speed, and reset the centerpiece.
	RestoreFullTiling(md);		//	added November 2026 (version 5)
	md->itsSpaceGeneration++;
	md->itsSpaceType = SpaceNone;
	md->itsTelescopeFlag		= false;	//	added November 2026 (version 3)
	md->itsTelescopeNumTiles	= 0;
	FreeDirichletDomain(&md->itsDirichletDomain);
	FreeHoneycomb(&md->itsHoneycomb);
	ClearVertexClasses(md);	//	added November 2026
	MatrixIdentity(&md->itsUserBodyPlacement);
	md->itsUserSpeed = InitialUserSpeed();	//	modified November 2026 (version 4):  Weeks' choices, moved into InitialUserSpeed()
	md->itsStartingPlacementFlag = false;	//	version 6:  see SetStartingPlacement()
	MatrixIdentity(&md->itsStartingPlacement);
#ifdef CENTERPIECE_DISPLACEMENT
	MatrixIdentity(&md->itsCenterpiecePlacement);
#endif

	//	Detect the new geometry and make sure it's consistent.
	theErrorMessage = DetectSpaceType(aGeneratorList, &md->itsSpaceType);
	if (theErrorMessage != NULL)
		goto CleanUpLoadGenerators;
	
	//	Set itsHorizonRadius according to the SpaceType.
	//
	//	A more sophisticated approach would take into account
	//	the translation distances of the generators (assuming
	//	the generators have been efficiently chosen) to tile 
	//	more/less deeply when the fundamental domain is likely 
	//	to be large/small, but the present code doesn't do that.
	switch (md->itsSpaceType)
	{
		case SpaceSpherical:
			//	Any value greater than π will suffice to tile all of S³.
			md->itsHorizonRadius = 3.15;
			break;

		case SpaceFlat:

			//	August 2018
			//
			//	On my 2016 MacBook Pro, now running Curved Spaces on Metal,
			//	Curved Spaces just barely manages 60 fps
			//	in its default square window, but then deteriorates
			//	to a jerky 30-40 fps when drawing full screen.
			//	I can understand why the GPU usage would go up
			//	(more pixels to draw) but I'm mystified about
			//	why the CPU usage would increase so dramatically.
			//	It's not simply a matter of the non-square aspect ratio
			//	requiring more group elements, because a small non-square
			//	window produces no such effect.  My only guess
			//	is that this might be due to thermal throttling:
			//	when the integrated GPU needs to process all those extra pixels,
			//	and thus threatens to heat up the whole CPU-GPU chip,
			//	macOS preemptively throttles back the clock speed,
			//	which means the CPU takes longer to do the same amount of work.
			//	I'm not at all convinced that that explanation is correct,
			//	but it's the only reason I can think of for why
			//	going full screen would increase the CPU load.
			//
			//	My iPad Air 2 and iPod Touch (6th generation)
			//	both comfortably hold 60 fps
			//	when Curved Spaces tiles to radius 11.
			//	Neither is CPU limited.
			//	Not sure why the Mac has that problem in fullscreen mode.
		
			//	The number of tiles grows cubicly with the radius,
			//	so we can afford to tile deeper in the flat case
			//	than in the hyperbolic case.
			md->itsHorizonRadius = 11.0;

			break;

		case SpaceHyperbolic:
			//	The number of tiles grows exponentially with the radius,
			//	so we can't tile too deep in the hyperbolic case.

#if defined(HIGH_RESOLUTION_SCREENSHOT)

			UNUSED_PARAMETER(aHyperbolicSpaceType);

			//	For a static screenshot, speed isn't an issue,
			//	and neither is popping.
			//
			//		Note:  Radius 5.5 is OK, but radius 6.5 generates the Metal error
			//		"instance_id type is not big enough to draw this many instances (122812)".
			//		To eliminate this error, we'd need to replace
			//
			//				ushort	iid	[[ instance_id	]]
			//		with
			//				uint	iid	[[ instance_id	]]
			//
			//		in the GPU vertex function.
			//
			md->itsHorizonRadius = 5.5;

#elif defined(MAKE_SCREENSHOTS)

			//	See comment above about iid needing
			//	to become a uint instead of a ushort
			//	if we go to radius 6.5.
			md->itsHorizonRadius = 5.5;

#elif defined(SHAPE_OF_SPACE_CH_15)

			//	See comment below about iid needing
			//	to become a uint instead of a ushort.
			md->itsHorizonRadius = 6.5;

#elif defined(SHAPE_OF_SPACE_CH_16)

			//	The Seifert-Weber space is big,
			//	so we can afford to tile deep.
			//
			//		Note:  Values from around 6.0 on up require replacing
			//
			//				ushort	iid	[[ instance_id	]]
			//		with
			//				uint	iid	[[ instance_id	]]
			//
			//		in the GPU vertex function.
			//
			md->itsHorizonRadius = 7.0;

#else	//	normal resolution

			if (aHyperbolicSpaceType != HyperbolicSpaceGeneric)
			{
				//	Tile deeper for larger spaces like the mirrored dodecahedron
				//	or the Seifert-Weber space.  Setting
				//
				//		md->itsHorizonRadius = 6.0;  or 5.5 -- see Note immediately above
				//
				//	looks best, but it's still a little slow
				//	on integrated graphics from 2008
				//	(and even in 2018, Curved Spaces is CPU-limited
				//	and triggers thermal throttling).
				//	Maybe in a few more years I can use that radius.
				//	For now be satisfied with a less impressive radius,
				//	to keep a smooth 60 fps even on iOS devices.
				md->itsHorizonRadius = HYPERBOLIC_HORIZON_RADIUS_LARGE;
			}
			else
			{
				//	Tile less deep for other hyperbolic spaces,
				//	typically the lowest-volume ones.
				md->itsHorizonRadius = HYPERBOLIC_HORIZON_RADIUS_OTHER;
			}

#endif	//	HIGH_RESOLUTION_SCREENSHOT or not

			break;
		
		default:
			md->itsHorizonRadius = 0.0;
			break;
	}

	//	Added November 2026 (version 6.0.1):  the space's own 90° depth, to which
	//	a double-click on the "Draw out to" slider trims the drawing depth.
	md->itsDefaultHorizonRadius = md->itsHorizonRadius;

	//	Modified November 2026:  The user may ask for a different build depth
	//	(the Deep Tiling panel's "Build tiling to" setting).
	if (md->itsRequestedBuildRadius > 0.0)
	{
		if (md->itsSpaceType == SpaceHyperbolic)
			md->itsHorizonRadius = md->itsRequestedBuildRadius;
		else
		if (md->itsSpaceType == SpaceFlat && md->itsRequestedBuildRadius > md->itsHorizonRadius)
			md->itsHorizonRadius = md->itsRequestedBuildRadius;
	}
	md->itsMaxHorizonRadius = md->itsHorizonRadius;

	//	Added November 2026 (version 4):  plan the progress reports.
	PlanLoadProgress(md, aGeneratorList);

	if (md->itsSpaceType != SpaceHyperbolic)
	{
		//	We face a chicken-and-egg problem:
		//	We need a holonomy group in order to construct a Dirichlet domain,
		//	but we need to know the Dirichlet domain's radius
		//	to ensure that the holonomy group tiles out
		//	to the required radius but no further.
		//	The solution is to create a provisional holonomy group,
		//	use it to construct the Dirichlet domain,
		//	and then replace the provisional holonomy group
		//	with a slight larger permanent one.

		//	Use the generators to construct the provisional holonomy group
		//	out to the desired tiling radius, but with no allowance
		//	for the radius of the Dirichlet domain.
		//	Assume the group is discrete and no element fixes the origin.
		theErrorMessage = ConstructHolonomyGroup(
							aGeneratorList,
							md->itsHorizonRadius,
							&theProvisionalHolonomyGroup);
		if (theErrorMessage != NULL)
			goto CleanUpLoadGenerators;
		theProvisionalNumTiles = theProvisionalHolonomyGroup->itsNumMatrices;	//	added November 2026 (version 4)

		//	Use the provisional holonomy group to construct a Dirichlet domain.
		theErrorMessage = ConstructDirichletDomain(
							theProvisionalHolonomyGroup,
							&md->itsDirichletDomain);
		if (theErrorMessage != NULL)
			goto CleanUpLoadGenerators;
		
		//	Free theProvisionalHolonomyGroup before constructing theFullHolonomyGroup.
		FreeMatrixList(&theProvisionalHolonomyGroup);

		//	Use the generators and the Dirichlet domain radius
		//	to construct the full holonomy group, allowing for the fact
		//	that a translate of the Dirichlet domain might overlap
		//	the tiling sphere even if that translate's center
		//	lies outside the tiling sphere.  More precisely,
		//	because the user may fly up to theDirichletDomainOutradius units
		//	away from the origin (before a generating matrix moves him/her
		//	to an equivalent but closer position), and the Dirichlet domain's
		//	content may sit up to theDirichletDomainOutradius units away
		//	from the Dirichlet domain's center, we want to include all translates
		//	of the Dirichlet domain whose center sits within
		//
		//		aHorizonRadius  +  2 * theDirichletDomainOutradius
		//
		//	units of the origin.
		//
		//	Assume the group is discrete and no element fixes the origin.
		//
		theDirichletDomainOutradius = DirichletDomainOutradius(md->itsDirichletDomain);
		if (md->itsSpaceType == SpaceFlat && md->itsHorizonRadius > 0.0)
		{
			//	Added November 2026 (version 4):  now that the outradius is known,
			//	a better estimate of the full tiling's size (stage 3 in PlanLoadProgress()).
			SetProgressStageSteps(3, theProvisionalNumTiles
				* pow((md->itsHorizonRadius + 2.0 * theDirichletDomainOutradius) / md->itsHorizonRadius, 3.0));
		}
		theErrorMessage = ConstructHolonomyGroup(
							aGeneratorList,
							md->itsHorizonRadius  +  2.0 * theDirichletDomainOutradius,
							&theFullHolonomyGroup);
		if (theErrorMessage != NULL)
			goto CleanUpLoadGenerators;
	}
	else	//	md->itsSpaceType == SpaceHyperbolic
	{
		//	The number of images in a hyperbolic tiling
		//	grows exponentially fast as a function of the tiling radius.
		//	For a space with a large fundamental domain
		//	-- for example the mirrored dodecahedron, which
		//	has outradius 1.22… -- asking ConstructHolonomyGroup()
		//	to tile out an extra 2.44… units would make
		//	the computation unacceptably slow,
		//	and on my iPod Touch it even causes iOS
		//	to terminate the app for using too much memory.
		//
		//	To avoid those problems, for hyperbolic spaces we'll tile
		//	only as far as itsHorizonRadius with a small amount of padding,
		//	ignoring theDirichletDomainOutradius.  This approach
		//	introduces some "popping" as images come into view,
		//	but in practice the popping is hardly noticeable
		//	because the scenery elements already very thin
		//	at this distance in hyperbolic space.
		//

		//	Use the generators to construct the provisional holonomy group
		//	out to the desired tiling radius, but with no allowance
		//	for the radius of the Dirichlet domain.
		//	Assume the group is discrete and no element fixes the origin.
		theErrorMessage = ConstructHolonomyGroup(
							aGeneratorList,
							md->itsHorizonRadius + HYPERBOLIC_TILING_RADIUS_PADDING,
							&theFullHolonomyGroup);
		if (theErrorMessage != NULL)
			goto CleanUpLoadGenerators;

		//	Use the provisional holonomy group to construct a Dirichlet domain.
		theErrorMessage = ConstructDirichletDomain(
							theFullHolonomyGroup,
							&md->itsDirichletDomain);
		if (theErrorMessage != NULL)
			goto CleanUpLoadGenerators;
	}

	//	In the case of a spherical space, we'll want to draw the back hemisphere
	//	if and only if the holonomy group does not contain the antipodal matrix.
	theErrorMessage = NeedsBackHemisphere(theFullHolonomyGroup, md->itsSpaceType, &md->itsDrawBackHemisphere);
	if (theErrorMessage != NULL)
		goto CleanUpLoadGenerators;
	
	//	The space is a 3-sphere iff theHolonomyGroup 
	//	contains the identity matrix alone.
	md->itsThreeSphereFlag = (theFullHolonomyGroup->itsNumMatrices == 1);

	//	Use the holonomy group and the Dirichlet domain
	//	to construct a honeycomb.
	theErrorMessage = ConstructHoneycomb(	theFullHolonomyGroup,
											md->itsDirichletDomain,
											&md->itsHoneycomb);
	if (theErrorMessage != NULL)
		goto CleanUpLoadGenerators;

	//	Modified November 2026:
	//
	//	For a hyperbolic space, estimate the volume from the number of tiles.
	//	The honeycomb contains every tile whose center lies within
	//	r = itsMaxHorizonRadius + HYPERBOLIC_TILING_RADIUS_PADDING of the basepoint,
	//	and a ball of radius r has volume pi (sinh 2r - 2r).
	if (md->itsSpaceType == SpaceHyperbolic && md->itsHoneycomb->itsNumCells > 0)
	{
		double	r = md->itsMaxHorizonRadius + HYPERBOLIC_TILING_RADIUS_PADDING;

		md->itsVolumeEstimate = PI * (sinh(2.0 * r) - 2.0 * r) / md->itsHoneycomb->itsNumCells;
	}
	else
		md->itsVolumeEstimate = 0.0;

	//	Added November 2026 (version 3):  for the telescope's estimates,
	//	remember the build radius and the number of tiles per unit volume.
	md->itsFullBuildRadius		= md->itsMaxHorizonRadius;
	md->itsTilesPerUnitVolume	= 0.0;
	if (md->itsSpaceType == SpaceHyperbolic && md->itsVolumeEstimate > 0.0)
		md->itsTilesPerUnitVolume = 1.0 / md->itsVolumeEstimate;
	if (md->itsSpaceType == SpaceFlat && md->itsHoneycomb->itsNumCells > 0)
	{
		double	r = md->itsMaxHorizonRadius + 2.0 * DirichletDomainOutradius(md->itsDirichletDomain);

		md->itsTilesPerUnitVolume = md->itsHoneycomb->itsNumCells / ((4.0/3.0) * PI * r*r*r);
	}

	//	Draw as deep as the user asked, but no deeper than the honeycomb goes.
	if (md->itsRequestedHorizonRadius > 0.0
	 && md->itsRequestedHorizonRadius < md->itsMaxHorizonRadius)
		md->itsHorizonRadius = md->itsRequestedHorizonRadius;
	else
		md->itsHorizonRadius = md->itsMaxHorizonRadius;

	//	Record the face centers, for objects centered in the faces.
	md->itsNumFaceCenters = GetDirichletDomainFaceCenters(md->itsDirichletDomain,
								MAX_FACE_CENTERS, md->itsFaceCenters, md->itsFaceCenterKinds);

	//	Record the vertex classes, for objects at the vertices,
	//	and if those objects are showing, decide which tiles carry them.
	ComputeVertexClasses(md);
	if (AnyObjectsAtVertices(md))
	{
		RefreshVertexOwnership(md);
		if (ProgressCancelled())	//	added November 2026 (version 4)
		{
			theErrorMessage = BUILD_CANCELLED;
			goto CleanUpLoadGenerators;
		}
	}
	
	//	Added November 2026 (version 5):  the points of the new Dirichlet domain
	//	for scattered objects.
	theErrorMessage = RefreshAllScatterPoints(md);
	if (theErrorMessage != NULL)
		goto CleanUpLoadGenerators;

	//	Free theFullHolonomyGroup.
	FreeMatrixList(&theFullHolonomyGroup);

	//	The Dirichlet domain has changed, so let the platform-dependent code
	//	know that it needs to re-create the meshes that it uses
	//	to represent the walls and the vertex figures (if present).
	md->itsDirichletWallsMeshNeedsRefresh	= true;
	md->itsVertexFigureMeshNeedsReplacement	= true;

	//	Added November 2026 (version 3):  draw the vertex figures at the size
	//	the user chose, as far as this Dirichlet domain allows.
	md->itsVertexFigureScaleLimit = VertexFigureScaleLimit(md->itsDirichletDomain);
	if (md->itsVertexFigureScaleLimit > MAX_VERTEX_FIGURE_SCALE)
		md->itsVertexFigureScaleLimit = MAX_VERTEX_FIGURE_SCALE;
	if (EffectiveVertexFigureScale(md) != 1.0)
	{
		theErrorMessage = RescaleVertexFigures(md->itsDirichletDomain, EffectiveVertexFigureScale(md));
		if (theErrorMessage != NULL)
			goto CleanUpLoadGenerators;
	}

#ifdef CENTERPIECE_DISPLACEMENT
	//	For ad hoc convenience in the Shape of Space lecture,
	//	move the user back a bit, move the centerpiece forward a bit,
	//	and set the speed to zero.
	//	This will look good when the fundamental domain is a unit cube.
	//
	//	Technical note:  When the aperture is closed and 
	//	only the central Dirichlet domain is drawn, it's crucial that 
	//	we place the user at -1/2 + ε rather that at -1/2, so the user
	//	doesn't land at +1/2 instead.  Also, we want to have at least
	//	a near clipping distance's margin between the user and the back wall,
	//	in case s/he turns around!
	//
	MatrixTranslation(&md->itsUserBodyPlacement, md->itsSpaceType, 0.0, 0.0, -0.49);
	MatrixTranslation(&md->itsCenterpiecePlacement, md->itsSpaceType, 0.0, 0.0, 0.25);
	md->itsUserSpeed = 0.0;
#endif
#ifdef START_STILL
	//	For ad hoc convenience in the Shape of Space lecture,
	//	move the user back a bit and set the speed to zero.
	MatrixTranslation(&md->itsUserBodyPlacement, md->itsSpaceType, 0.0, 0.0, -0.49);
	md->itsUserSpeed = 0.0;
#endif
#if (defined(HIGH_RESOLUTION_SCREENSHOT) || (SHAPE_OF_SPACE_CH_16 == 3))
	//	Ad hoc placement for viewing dodecahedron
	MatrixRotation(&theRotation, 0.0, SafeAcos(cos(PI/3)/sin(PI/5)), 0.0);
#if (defined(HIGH_RESOLUTION_SCREENSHOT))
	MatrixTranslation(&theTranslation, md->itsSpaceType, 0.0, 0.0, -0.125);
#else
	MatrixIdentity(&theTranslation);
#endif
	//	Ultimately theViewMatrix will be the inverse of itsUserBodyPlacement,
	//	so we must multiply the factors here in a possibly unexpected order.
	MatrixProduct(&theTranslation, &theRotation, &md->itsUserBodyPlacement);
	md->itsUserSpeed = 0.0;
#endif	//	HIGH_RESOLUTION_SCREENSHOT || SHAPE_OF_SPACE_CH_16
#ifdef SHAPE_OF_SPACE_CH_15
	Matrix	theInitialPlacementInMirroredDodecahedron =
	{
		{
			{ 0.85065080835203999,  0.00000000000000000, -0.52573111211913359,  0.00000000000000055},
			{ 0.00000000000000000,  1.00000000000000000,  0.00000000000000000,  0.00000000000000000},
			{ 0.70261593828905788,  0.00000000000000000,  1.13685646918909544, -0.88662945376008673},
			{-0.46612868876286961,  0.00000000000000000, -0.75421206154974574,  1.33645493312528485}
		},
		ImagePositive
	};

	md->itsUserBodyPlacement	= theInitialPlacementInMirroredDodecahedron;
	md->itsUserSpeed			= 0.0;
#endif
#if (SHAPE_OF_SPACE_CH_16 == 6)
	Matrix	theInitialPlacementInPDS =
	{
		{
			{ 0.80640807679039528, -0.30789150884337557, -0.50487771385008196,  0.00270675578517899},
			{ 0.24471800986291653,  0.95095974716323428, -0.18901291012249430,  0.00792305061178555},
			{ 0.53714479936460013,  0.02928877281824072,  0.83968564844840987, -0.07446908145088317},
			{ 0.03598018692993523, -0.00453275238554037,  0.06557915563892300,  0.99718817414266625}
		},
		ImagePositive
	};

	md->itsUserBodyPlacement	= theInitialPlacementInPDS;
	md->itsUserSpeed			= 0.0;
#endif
#ifdef SHAPE_OF_SPACE_CH_7
	//	Set z ~ -1.0 to ensure that the cube at the lower left is in "home position",
	//	with a red right face, a yellow top face and a a blue near face.
	MatrixTranslation(&md->itsUserBodyPlacement, md->itsSpaceType, 0.5, 0.5, -0.804);
	md->itsUserSpeed = 0.0;
#endif

CleanUpLoadGenerators:

	if (theErrorMessage != NULL)
	{
		FreeDirichletDomain(&md->itsDirichletDomain);
		FreeHoneycomb(&md->itsHoneycomb);
		ClearVertexClasses(md);	//	added November 2026
	}

	md->itsChangeCount++;

	FreeMatrixList(&theProvisionalHolonomyGroup);
	FreeMatrixList(&theFullHolonomyGroup);

	return theErrorMessage;
}


//	Added November 2026 (version 4):  the expected size of a build, for the progress reports.

static double EstimateNumTiles(
	MatrixList	*aGeneratorList,
	SpaceType	aSpaceType,
	double		aTilingRadius,	//	the radius that ConstructHolonomyGroup() will be given
	double		*aVolume)		//	output:  the volume of the space, roughly (0 if not estimated)
{
	//	Tile a small ball, quickly, and scale its tile count by the ratio
	//	of the ball volumes, pi (sinh 2r - 2r) in hyperbolic space and (4/3) pi r^3
	//	in flat space.  The small ball grows until it holds a few thousand tiles,
	//	which takes a few hundredths of a second.  Small tilings and spherical
	//	spaces get no estimate (0), because they take only a moment.
	MatrixList	*thePilot		= NULL;
	double		theRadius,
				theStep,
				theLimit,
				theCount		= 0.0,
				theBallVolume;

	*aVolume = 0.0;

	switch (aSpaceType)
	{
		case SpaceHyperbolic:
			if (aTilingRadius < 5.5)
				return 0.0;
			theRadius	= 3.0;
			theStep		= 0.5;
			theLimit	= aTilingRadius - 2.0;
			break;

		case SpaceFlat:
			if (aTilingRadius < 15.0)
				return 0.0;
			theRadius	= 4.0;
			theStep		= 2.0;
			theLimit	= 0.4 * aTilingRadius;
			break;

		default:
			return 0.0;
	}

	SuppressProgress(true);
	for ( ; ; )
	{
		if (ConstructHolonomyGroup(aGeneratorList, theRadius, &thePilot) != NULL)
		{
			theCount = 0.0;
			break;
		}
		theCount = thePilot->itsNumMatrices;
		FreeMatrixList(&thePilot);

		if (theCount >= 3000.0 || theRadius + theStep > theLimit)
			break;
		theRadius += theStep;
	}
	SuppressProgress(false);

	if ( ! (theCount > 0.0) )
		return 0.0;

	if (aSpaceType == SpaceHyperbolic)
	{
		theBallVolume	= PI * (sinh(2.0 * theRadius) - 2.0 * theRadius);
		*aVolume		= theBallVolume / theCount;
		return theCount * (sinh(2.0 * aTilingRadius) - 2.0 * aTilingRadius)
						/ (sinh(2.0 * theRadius   ) - 2.0 * theRadius   );
	}
	else
	{
		theBallVolume	= (4.0/3.0) * PI * theRadius * theRadius * theRadius;
		*aVolume		= theBallVolume / theCount;
		return theCount * pow(aTilingRadius / theRadius, 3.0);
	}
}

static void PlanLoadProgress(
	ModelData	*md,
	MatrixList	*aGeneratorList)
{
	//	The stages of LoadGenerators(), with the expected number of tiles
	//	and each stage's expected share of the time (see the COST_ constants).
	ProgressStage	theStages[MAX_PROGRESS_STAGES];
	unsigned int	n				= 0;
	double			theVolume,
					theNumTiles,
					theNumProvisional,
					theOutradius;
	bool			theVerticesFlag;

	//	With nobody listening, skip the small trial tiling.
	if ( ! ProgressIsActive() )
		return;

	theVerticesFlag	= (AnyObjectsAtVertices(md));

	switch (md->itsSpaceType)
	{
		case SpaceHyperbolic:
			theNumTiles = EstimateNumTiles(aGeneratorList, SpaceHyperbolic,
							md->itsHorizonRadius + HYPERBOLIC_TILING_RADIUS_PADDING, &theVolume);
			if (theNumTiles <= 0.0)
				return;
			theStages[n++] = (ProgressStage){ProgressPhaseTiles,		theNumTiles, theNumTiles * COST_TILE_HYPERBOLIC, SHAPE_TILES_HYPERBOLIC};
			theStages[n++] = (ProgressStage){ProgressPhaseSorting,		theNumTiles, theNumTiles * COST_TILE_SORTING, 0.0};
			theStages[n++] = (ProgressStage){ProgressPhaseDomain,		theNumTiles, theNumTiles * COST_TILE_DOMAIN, 0.0};
			theStages[n++] = (ProgressStage){ProgressPhaseHoneycomb,	theNumTiles, theNumTiles * COST_TILE_HONEYCOMB, 0.0};
			if (theVerticesFlag)
				theStages[n++] = (ProgressStage){ProgressPhaseVertices,	theNumTiles, theNumTiles * COST_TILE_VERTICES, 0.0};
			break;

		case SpaceFlat:
			//	A provisional tiling (to find the Dirichlet domain), then the full one,
			//	which reaches two outradii further (see below).  Stage 3's size gets
			//	corrected once the outradius is known.
			theNumProvisional = EstimateNumTiles(aGeneratorList, SpaceFlat, md->itsHorizonRadius, &theVolume);
			if (theNumProvisional <= 0.0)
				return;
			theOutradius	= 0.9 * cbrt(theVolume);
			theNumTiles		= theNumProvisional * pow((md->itsHorizonRadius + 2.0 * theOutradius) / md->itsHorizonRadius, 3.0);
			theStages[n++] = (ProgressStage){ProgressPhaseTiles,		theNumProvisional,	theNumProvisional * COST_TILE_FLAT,	SHAPE_TILES_FLAT};
			theStages[n++] = (ProgressStage){ProgressPhaseSorting,		theNumProvisional,	theNumProvisional * COST_TILE_SORTING, 0.0};
			theStages[n++] = (ProgressStage){ProgressPhaseDomain,		theNumProvisional,	theNumProvisional * COST_TILE_DOMAIN, 0.0};
			theStages[n++] = (ProgressStage){ProgressPhaseTiles,		theNumTiles,		theNumTiles * COST_TILE_FLAT,		SHAPE_TILES_FLAT};
			theStages[n++] = (ProgressStage){ProgressPhaseSorting,		theNumTiles,		theNumTiles * COST_TILE_SORTING, 0.0};
			theStages[n++] = (ProgressStage){ProgressPhaseHoneycomb,	theNumTiles,		theNumTiles * COST_TILE_HONEYCOMB, 0.0};
			if (theVerticesFlag)
				theStages[n++] = (ProgressStage){ProgressPhaseVertices,	theNumTiles,		theNumTiles * COST_TILE_VERTICES, 0.0};
			break;

		default:
			return;
	}

	PlanProgress(n, theStages);
}


static ErrorText DetectSpaceType(
	MatrixList		*aGeneratorList,
	SpaceType		*aSpaceType)
{
	SpaceType		theSpaceType	= SpaceNone;
	unsigned int	i;
	
	//	Special case:
	//	If no generators are present, the space is a 3-sphere.
	if (aGeneratorList->itsNumMatrices == 0)
	{
		*aSpaceType = SpaceSpherical;
		return NULL;
	}

	//	Generic case:
	//	Set *aSpaceType to the type of the first generator,
	//	then make sure all the rest agree.

	*aSpaceType = SpaceNone;

	for (i = 0; i < aGeneratorList->itsNumMatrices; i++)
	{
		if (aGeneratorList->itsMatrices[i].m[3][3] <  1.0)
			theSpaceType = SpaceSpherical;
		if (aGeneratorList->itsMatrices[i].m[3][3] == 1.0)
			theSpaceType = SpaceFlat;
		if (aGeneratorList->itsMatrices[i].m[3][3] >  1.0)
			theSpaceType = SpaceHyperbolic;

		if (*aSpaceType == SpaceNone)
			*aSpaceType = theSpaceType;
		else
		{
			if (*aSpaceType != theSpaceType)
			{
				*aSpaceType = SpaceNone;
				return u"Matrix generators have inconsistent geometries (spherical, flat, hyperbolic), or perhaps an unneeded identity matrix is present.";
			}
		}
	}

	return NULL;
}


//	Added November 2026:  the flat comparison space.
ErrorText LoadFlatComparisonSpace(
	ModelData	*md,
	double		aVolume,		//	volume of the hyperbolic space being replaced
	double		aBuildRadius)	//	how far out to tile, or 0.0 for the usual 11.0 (added November 2026, version 3)
{
	//	Load a cubic 3-torus with the given volume, so its tiles
	//	(and the objects in them) have the same density as in the hyperbolic space.
	//	The generator format is the same as in "Torus Cubic.gen":
	//	the bottom row of each matrix holds the translation vector.
	char		theText[1024];
	double		L,
				theSavedBuildRadius;
	ErrorText	theError;

	if ( ! (aVolume > 0.0) )
		return u"The flat comparison needs the volume of a hyperbolic space.";

	L = cbrt(aVolume);

	snprintf(theText, sizeof(theText),
		"#\tFlat comparison space:  a cubic 3-torus\n"
		"#\twith side %.12f and volume %.6f\n"
		"\n"
		"1 0 0 0\n0 1 0 0\n0 0 1 0\n%.12f 0 0 1\n\n"
		"1 0 0 0\n0 1 0 0\n0 0 1 0\n0 %.12f 0 1\n\n"
		"1 0 0 0\n0 1 0 0\n0 0 1 0\n0 0 %.12f 1\n",
		L, aVolume, L, L, L);

	//	Modified November 2026 (version 3):  LoadGenerators() tiles a flat space
	//	out to itsRequestedBuildRadius when that exceeds the usual 11.0.
	//	Use aBuildRadius for this space only, keeping the user's build setting
	//	for the hyperbolic space.
	theSavedBuildRadius			= md->itsRequestedBuildRadius;
	md->itsRequestedBuildRadius	= (aBuildRadius > 0.0 ? aBuildRadius : 0.0);
	theError					= LoadGeneratorFile(md, (Byte *) theText);
	md->itsRequestedBuildRadius	= theSavedBuildRadius;

	return theError;
}


//	Added November 2026 (version 3):  the telescope build.
//
//	BuildTelescopeTiling() replaces the honeycomb with one that keeps all tiles
//	near the observer but reaches out to aConeDepth only within a cone of
//	half-angle aConeHalfAngle around the current direction of view
//	(see ConstructTelescopeHolonomyGroup()).  The number of tiles is then
//	proportional to the cone's solid angle, so a narrow field of view can be
//	tiled much more deeply.  The Dirichlet domain stays as it is, and so does
//	the observer's placement.  While the telescope build is in use the observer
//	may turn but not move.  Loading a space again (or loading another one)
//	ends the telescope build.

static void TelescopeRadii(
	ModelData	*md,
	double		*aPadding,
	double		*aBallRadius,
	double		*aMargin)
{
	double	theOutradius;

	theOutradius = DirichletDomainOutradius(md->itsDirichletDomain);
	if (md->itsSpaceType == SpaceHyperbolic)
	{
		*aPadding		= HYPERBOLIC_TILING_RADIUS_PADDING;
		*aBallRadius	= (md->itsFullBuildRadius < TELESCOPE_BALL_RADIUS_HYPERBOLIC ?
							md->itsFullBuildRadius : TELESCOPE_BALL_RADIUS_HYPERBOLIC);
	}
	else
	{
		*aPadding		= 2.0 * theOutradius;
		*aBallRadius	= (md->itsFullBuildRadius < TELESCOPE_BALL_RADIUS_FLAT ?
							md->itsFullBuildRadius : TELESCOPE_BALL_RADIUS_FLAT);
	}
	*aBallRadius	+= *aPadding;
	*aMargin		= 2.0 * theOutradius;
}

ErrorText BuildTelescopeTiling(
	ModelData	*md,
	double		aConeDepth,
	double		aConeHalfAngle)	//	in radians
{
	//	Modified November 2026 (version 4):  ComputeTelescopeTiling() builds the tiling
	//	without changing md, and InstallTelescopeTiling() puts it in place.
	//	The program itself calls those two directly, so that it can show the old tiling,
	//	and keep it if the user stops the build.
	ErrorText	theErrorMessage	= NULL;
	Honeycomb	*theHoneycomb	= NULL;
	uint64_t	*theOwnership	= NULL;
	Matrix		thePlacement;

	thePlacement	= md->itsUserBodyPlacement;
	theErrorMessage	= ComputeTelescopeTiling(md, &thePlacement, aConeDepth, aConeHalfAngle, &theHoneycomb, &theOwnership);
	if (theErrorMessage == NULL)
		InstallTelescopeTiling(md, &theHoneycomb, &theOwnership, &thePlacement, aConeDepth, aConeHalfAngle);

	FreeHoneycomb(&theHoneycomb);
	FREE_MEMORY_SAFELY(theOwnership);

	md->itsChangeCount++;

	return theErrorMessage;
}

ErrorText ComputeTelescopeTiling(
	ModelData	*md,					//	input only:  the space, its Dirichlet domain and the settings
	Matrix		*aUserBodyPlacement,	//	input:  the observer's placement, which sets the cone's axis
	double		aConeDepth,
	double		aConeHalfAngle,			//	in radians
	Honeycomb	**aHoneycomb,			//	output
	uint64_t	**aVertexOwnership)		//	output:  for objects at the vertices of an orbifold, else NULL
{
	//	Added November 2026 (version 4), from the first half of version 3's BuildTelescopeTiling().
	//	md is only read:  its Dirichlet domain, its vertex classes and the settings.
	//	The main thread is the only one that changes those, so this may run without
	//	the lock while the renderer goes on drawing the current tiling.
	ErrorText		theErrorMessage	= NULL;
	MatrixList		*theFacePairings	= NULL,
					*theGroup			= NULL;
	Matrix			theViewMatrix;
	double			thePadding,
					theBallRadius,
					theMargin,
					theExpected;
	ProgressStage	theStages[4];
	unsigned int	n				= 0;

	*aHoneycomb			= NULL;
	*aVertexOwnership	= NULL;

	if (md->itsDirichletDomain == NULL || md->itsHoneycomb == NULL)
		return u"No space is loaded.";
	if (md->itsSpaceType != SpaceFlat && md->itsSpaceType != SpaceHyperbolic)
		return u"The telescope build is available for flat and hyperbolic spaces only.  (Spherical spaces are always drawn whole.)";
	if ( ! (aConeHalfAngle > 0.0 && aConeHalfAngle < 0.5*PI) )
		return u"The telescope build needs a narrower field of view.";
	if ( ! (aConeDepth > 0.0) )
		return u"The telescope build needs a positive depth.";

	TelescopeRadii(md, &thePadding, &theBallRadius, &theMargin);

	theFacePairings = GetDirichletDomainFacePairings(md->itsDirichletDomain);
	if (theFacePairings == NULL)
	{
		theErrorMessage = u"Couldn't get the face pairings of the Dirichlet domain.";
		goto CleanUpComputeTelescopeTiling;
	}

	MatrixGeometricInverse(aUserBodyPlacement, &theViewMatrix);

	//	Plan the progress reports.
	theExpected = EstimateTelescopeTileCount(md, aConeDepth, aConeHalfAngle);
	if (theExpected > 0.0)
	{
		theStages[n++] = (ProgressStage){ProgressPhaseTiles,		theExpected,
								theExpected * (md->itsSpaceType == SpaceFlat ? COST_TILE_TELESCOPE_FLAT : COST_TILE_TELESCOPE),
								(md->itsSpaceType == SpaceFlat ? SHAPE_TELESCOPE_FLAT : SHAPE_TELESCOPE_HYPERBOLIC)};
		theStages[n++] = (ProgressStage){ProgressPhaseSorting,		theExpected, theExpected * COST_TILE_SORTING, 0.0};
		theStages[n++] = (ProgressStage){ProgressPhaseHoneycomb,	theExpected, theExpected * COST_TILE_HONEYCOMB, 0.0};
		if (AnyObjectsAtVertices(md))
			theStages[n++] = (ProgressStage){ProgressPhaseVertices,	theExpected, theExpected * COST_TILE_VERTICES, 0.0};
		PlanProgress(n, theStages);
	}

	theErrorMessage = ConstructTelescopeHolonomyGroup(
						theFacePairings,
						&theViewMatrix,
						md->itsSpaceType,
						theBallRadius,
						aConeDepth + thePadding,
						aConeHalfAngle,
						theMargin,
						MAX_TELESCOPE_TILES,
						&theGroup);
	if (theErrorMessage != NULL)
		goto CleanUpComputeTelescopeTiling;

	theErrorMessage = ConstructHoneycomb(theGroup, md->itsDirichletDomain, aHoneycomb);
	if (theErrorMessage != NULL)
		goto CleanUpComputeTelescopeTiling;

	//	For objects at the vertices of an orbifold, decide which tiles carry them.
	if (AnyObjectsAtVertices(md))
	{
		theErrorMessage = ComputeVertexOwnership(md, *aHoneycomb, aVertexOwnership);
		if (theErrorMessage != NULL)
			goto CleanUpComputeTelescopeTiling;
	}

CleanUpComputeTelescopeTiling:

	FreeMatrixList(&theFacePairings);
	FreeMatrixList(&theGroup);

	if (theErrorMessage != NULL)
	{
		FreeHoneycomb(aHoneycomb);
		FREE_MEMORY_SAFELY(*aVertexOwnership);
	}

	return theErrorMessage;
}

void InstallTelescopeTiling(
	ModelData	*md,
	Honeycomb	**aHoneycomb,			//	input, taken over (set to NULL)
	uint64_t	**aVertexOwnership,		//	input, taken over (set to NULL)
	Matrix		*aUserBodyPlacement,	//	the placement the tiling was built for
	double		aConeDepth,
	double		aConeHalfAngle)
{
	//	Added November 2026 (version 4), from the second half of version 3's BuildTelescopeTiling().
	//	The caller must hold the lock on md.

	//	Install the new honeycomb, and the objects at shared vertices that go with it.
	//	(If the objects aren't at the vertices, SetObjectLocation() computes them when needed.)
	RestoreFullTiling(md);		//	added November 2026 (version 5)
	md->itsSpaceGeneration++;
	FreeHoneycomb(&md->itsHoneycomb);
	md->itsHoneycomb	= *aHoneycomb;
	*aHoneycomb			= NULL;
	FREE_MEMORY_SAFELY(md->itsVertexOwnership);
	md->itsVertexOwnership	= *aVertexOwnership;
	*aVertexOwnership		= NULL;

	md->itsTelescopeFlag		= true;
	md->itsTelescopeDepth		= aConeDepth;
	md->itsTelescopeHalfAngle	= aConeHalfAngle;
	md->itsTelescopeNumTiles	= (md->itsHoneycomb != NULL ? md->itsHoneycomb->itsNumCells : 0);

	//	The observer goes back to the placement the cone was built for,
	//	in case the observer drifted while the tiling was being built.
	md->itsUserBodyPlacement = *aUserBodyPlacement;

	//	The cone's axis is the observer's forward direction,
	//	the image of (0,0,1,0) under itsUserBodyPlacement.
	md->itsTelescopeAxis.v[0]	= md->itsUserBodyPlacement.m[2][0];
	md->itsTelescopeAxis.v[1]	= md->itsUserBodyPlacement.m[2][1];
	md->itsTelescopeAxis.v[2]	= md->itsUserBodyPlacement.m[2][2];
	md->itsTelescopeAxis.v[3]	= md->itsUserBodyPlacement.m[2][3];

	//	Draw out to the telescope's depth.
	md->itsMaxHorizonRadius	= aConeDepth;
	md->itsHorizonRadius	= aConeDepth;

	//	The observer may turn but not move.
	md->itsUserSpeed			= 0.0;
	md->itsPrePauseUserSpeed	= 0.0;

	md->itsChangeCount++;
}

double EstimateTelescopeTileCount(
	ModelData	*md,
	double		aConeDepth,
	double		aConeHalfAngle)
{
	double			thePadding,
					theBallRadius,
					theMargin,
					theSinhMargin,
					theOuterRadius,
					theStep,
					r,
					theShellVolume,
					theAngle,
					theCount;
	unsigned int	i;

	if (md->itsDirichletDomain == NULL
	 || md->itsTilesPerUnitVolume <= 0.0
	 || (md->itsSpaceType != SpaceFlat && md->itsSpaceType != SpaceHyperbolic))
		return 0.0;

	TelescopeRadii(md, &thePadding, &theBallRadius, &theMargin);
	theSinhMargin	= (md->itsSpaceType == SpaceHyperbolic ? sinh(theMargin) : theMargin);
	theOuterRadius	= aConeDepth + thePadding;

	//	the ball around the basepoint
	if (md->itsSpaceType == SpaceHyperbolic)
		theCount = PI * (sinh(2.0*theBallRadius) - 2.0*theBallRadius);
	else
		theCount = (4.0/3.0) * PI * theBallRadius * theBallRadius * theBallRadius;

	//	the cone beyond it, widened by the margin
	if (theOuterRadius > theBallRadius)
	{
		theStep = (theOuterRadius - theBallRadius) / 400.0;
		for (i = 0; i < 400; i++)
		{
			r = theBallRadius + (i + 0.5) * theStep;
			if (md->itsSpaceType == SpaceHyperbolic)
			{
				theShellVolume	= 4.0 * PI * sinh(r) * sinh(r) * theStep;
				theAngle		= aConeHalfAngle + (theSinhMargin < sinh(r) ? asin(theSinhMargin / sinh(r)) : 0.5*PI);
			}
			else
			{
				theShellVolume	= 4.0 * PI * r * r * theStep;
				theAngle		= aConeHalfAngle + (theSinhMargin < r ? asin(theSinhMargin / r) : 0.5*PI);
			}
			if (theAngle > PI)
				theAngle = PI;
			theCount += 0.5 * (1.0 - cos(theAngle)) * theShellVolume;
		}
	}

	return theCount * md->itsTilesPerUnitVolume;
}

//	Added November 2026 (version 5):  the horn of the automatic deep build (see HornShape).
//	Modified November 2026 (version 6):  the horn narrows with distance and lies beyond
//	the full tiling, which stays in place;  the deep tiling is the full tiling plus the horn.

static double BallVolume(
	SpaceType	aSpaceType,
	double		r)
{
	return (aSpaceType == SpaceHyperbolic ? PI * (sinh(2.0*r) - 2.0*r) : (4.0/3.0) * PI * r * r * r);
}

static double AutomaticHalfAngle(
	const HornShape	*aHorn,
	double			aDistance)
{
	//	The cone half-angle of the field of view whose automatic depth is aDistance.
	//	Beyond the drawing depth D, the field whose automatic depth is d has a view
	//	whose square solid angle is the 90° view's times V(D)/V(d) (see AutomaticDepth());
	//	a square view whose half-width has tangent t has solid angle Ω = 4 arcsin(t²/(1 + t²)),
	//	so t² = s/(1 - s) with s = sin(Ω/4), and the cone's half-angle is
	//	TELESCOPE_CONE_MARGIN times the half-diagonal angle, arctan(t · itsAspect).
	double	theSolidAngle,
			s,
			t;

	if (aDistance <= aHorn->itsDrawDepth)
		return aHorn->itsWideHalfAngle;

	theSolidAngle	= ViewSolidAngle(1.0) * BallVolume(aHorn->itsSpaceType, aHorn->itsDrawDepth)
								 / BallVolume(aHorn->itsSpaceType, aDistance);
	s				= sin(0.25 * theSolidAngle);
	t				= sqrt(s / (1.0 - s));

	return fmin(TELESCOPE_CONE_MARGIN * atan(t * aHorn->itsAspect), aHorn->itsWideHalfAngle);
}

static double ExactHornHalfAngle(
	const HornShape	*aHorn,
	double			aDistance)
{
	//	The horn's half-angle at distance d:  the cone of the field of view it was built for,
	//	narrowed where d is deeper than that field's automatic depth, to the cone of the
	//	field whose automatic depth is d.  So the horn narrows with distance.
	return fmin(aHorn->itsBaseHalfAngle, AutomaticHalfAngle(aHorn, aDistance));
}

double FullTilingRadius(
	ModelData	*md)
{
	//	The full tiling holds every tile whose translation distance is at most this
	//	(see LoadGenerators() and LoadFlatComparisonSpace()).
	if (md->itsSpaceType == SpaceHyperbolic)
		return md->itsMaxHorizonRadius + HYPERBOLIC_TILING_RADIUS_PADDING;
	if (md->itsDirichletDomain == NULL)
		return md->itsMaxHorizonRadius;
	return md->itsMaxHorizonRadius + 2.0 * DirichletDomainOutradius(md->itsDirichletDomain);
}

void MakeHornShape(
	ModelData	*md,
	double		aViewWidth,
	double		aViewHeight,
	HornShape	*aHorn)		//	output, for the current field of view, with itsMaxDepth at the deepest field
{
	double			thePadding,
					theBallRadius,
					theMargin,
					theLarger,
					theSmaller;
	unsigned int	i;

	TelescopeRadii(md, &thePadding, &theBallRadius, &theMargin);

	theLarger	= fmax(aViewWidth, aViewHeight);
	theSmaller	= fmin(aViewWidth, aViewHeight);

	aHorn->itsSpaceType			= md->itsSpaceType;
	aHorn->itsDrawDepth			= md->itsHorizonRadius;
	aHorn->itsAspect			= (theLarger > 0.0 ? sqrt(theLarger*theLarger + theSmaller*theSmaller) / theLarger : sqrt(2.0));
	aHorn->itsWideHalfAngle		= fmin(TELESCOPE_CONE_MARGIN * atan(aHorn->itsAspect), 0.5*PI - 0.01);	//	the 90° view's half-width has tangent 1
	aHorn->itsBaseField			= md->itsFieldOfView;
	aHorn->itsBaseHalfAngle		= fmin(TELESCOPE_CONE_MARGIN * atan(aHorn->itsAspect / FieldOfViewZoomFactor(md->itsFieldOfView)),
									aHorn->itsWideHalfAngle);
	aHorn->itsFullRadius		= md->itsMaxHorizonRadius;
	aHorn->itsFullTilingRadius	= FullTilingRadius(md);
	aHorn->itsMargin			= theMargin;
	aHorn->itsNarrowFrom		= fmax(0.0, aHorn->itsFullTilingRadius - theMargin);	//	the horn's tiles lie at least this far from the observer
	aHorn->itsSinhMargin		= (md->itsSpaceType == SpaceHyperbolic ? sinh(theMargin) : theMargin);
	aHorn->itsPadding			= thePadding;
	aHorn->itsTableEnd			= AutomaticDepth(md->itsSpaceType, md->itsHorizonRadius, MIN_FIELD_OF_VIEW);
	aHorn->itsMaxDepth			= aHorn->itsTableEnd;

	for (i = 0; i <= HORN_TABLE_SIZE; i++)
		aHorn->itsHalfAngles[i] = AutomaticHalfAngle(aHorn,
			aHorn->itsDrawDepth + (aHorn->itsTableEnd - aHorn->itsDrawDepth) * i / HORN_TABLE_SIZE);
}

double HornHalfAngle(
	const HornShape	*aHorn,
	double			aDistance)
{
	//	The tabulated half-angle at the nearer of the two neighboring distances:
	//	the half-angle shrinks with the distance, so the horn never comes out too narrow.
	double			x;
	unsigned int	i;

	if (aDistance <= aHorn->itsDrawDepth || aHorn->itsTableEnd <= aHorn->itsDrawDepth)
		return aHorn->itsBaseHalfAngle;

	x = HORN_TABLE_SIZE * (aDistance - aHorn->itsDrawDepth) / (aHorn->itsTableEnd - aHorn->itsDrawDepth);
	i = (x >= HORN_TABLE_SIZE ? HORN_TABLE_SIZE : (unsigned int) floor(x));

	return fmin(aHorn->itsBaseHalfAngle, aHorn->itsHalfAngles[i]);
}

double HornCoverageDepth(
	const HornShape	*aHorn,
	double			anAngle)	//	the largest angle between the horn's axis and the directions to be seen
{
	//	How deep is the horn complete for every direction within anAngle of its axis?
	//	Not at all if anAngle is wider than the horn's base (the full tiling then serves alone);
	//	else out to where the horn narrows to anAngle.
	double			theLow,
					theHigh,
					theMiddle;
	unsigned int	i;

	anAngle -= HORN_ANGLE_TOLERANCE;
	if (anAngle > aHorn->itsBaseHalfAngle)
		return 0.0;
	if (ExactHornHalfAngle(aHorn, aHorn->itsMaxDepth) >= anAngle)
		return aHorn->itsMaxDepth;

	theLow	= aHorn->itsDrawDepth;
	theHigh	= aHorn->itsMaxDepth;
	for (i = 0; i < 48; i++)
	{
		theMiddle = 0.5 * (theLow + theHigh);
		if (ExactHornHalfAngle(aHorn, theMiddle) >= anAngle)
			theLow	= theMiddle;
		else
			theHigh	= theMiddle;
	}

	return theLow;
}

static void EstimateHornCounts(
	SpaceType		aSpaceType,
	double			aTilesPerUnitVolume,
	const HornShape	*aHorn,
	double			aMaxDepth,
	double			*aSearched,		//	output:  the tiles the search finds
	double			*aNew)			//	output:  those beyond the full tiling
{
	//	The horn's volume, shell by shell, widened by the margin as in EstimateTelescopeTileCount(),
	//	out to aMaxDepth plus the padding (see RunHornBuild()), times the number of tiles per unit volume.
	double			theOuterRadius,
					theStep,
					r,
					theSize,
					theAngle,
					theVolume;
	unsigned int	i;

	*aSearched	= 0.0;
	*aNew		= 0.0;

	if (aTilesPerUnitVolume <= 0.0
	 || (aSpaceType != SpaceFlat && aSpaceType != SpaceHyperbolic))
		return;

	theOuterRadius	= aMaxDepth + aHorn->itsPadding;
	theStep			= theOuterRadius / 800.0;
	for (i = 0; i < 800; i++)
	{
		r		= (i + 0.5) * theStep;
		theSize	= (aSpaceType == SpaceHyperbolic ? sinh(r) : r);
		if (r <= aHorn->itsMargin || aHorn->itsSinhMargin >= theSize)
			theAngle = PI;
		else
			theAngle = HornHalfAngle(aHorn, fmax(r, aHorn->itsNarrowFrom)) + asin(aHorn->itsSinhMargin / theSize);	//	as HornAccepts() has it
		if (theAngle > PI)
			theAngle = PI;
		theVolume = 0.5 * (1.0 - cos(theAngle)) * 4.0 * PI * theSize * theSize * theStep;
		*aSearched += theVolume;
		if (r > aHorn->itsFullTilingRadius)
			*aNew += theVolume;
	}

	*aSearched	*= aTilesPerUnitVolume;
	*aNew		*= aTilesPerUnitVolume;
}

double EstimateHornTiles(
	SpaceType		aSpaceType,
	double			aTilesPerUnitVolume,
	const HornShape	*aHorn,
	double			aMaxDepth)
{
	//	The tiles the horn's search finds, which it holds in memory until it is done.
	double	theSearched,
			theNew;

	EstimateHornCounts(aSpaceType, aTilesPerUnitVolume, aHorn, aMaxDepth, &theSearched, &theNew);

	return theSearched;
}

double EstimateHornNewTiles(
	SpaceType		aSpaceType,
	double			aTilesPerUnitVolume,
	const HornShape	*aHorn,
	double			aMaxDepth)
{
	//	The tiles the horn adds to the full tiling (added November 2026, version 6).
	double	theSearched,
			theNew;

	EstimateHornCounts(aSpaceType, aTilesPerUnitVolume, aHorn, aMaxDepth, &theSearched, &theNew);

	return theNew;
}

double EstimateHornTileCount(
	ModelData		*md,
	const HornShape	*aHorn,
	double			aMaxDepth)
{
	if (md->itsDirichletDomain == NULL)
		return 0.0;

	return EstimateHornTiles(md->itsSpaceType, md->itsTilesPerUnitVolume, aHorn, aMaxDepth);
}

double HornDepthForBudget(
	ModelData		*md,
	const HornShape	*aHorn,
	double			aBudget)	//	tiles
{
	//	The deepest horn, down to the narrowest field of view, whose search fits in aBudget tiles.
	double			theLow,
					theHigh,
					theMiddle;
	unsigned int	i;

	if (EstimateHornTileCount(md, aHorn, aHorn->itsTableEnd) <= aBudget)
		return aHorn->itsTableEnd;

	theLow	= aHorn->itsDrawDepth;
	theHigh	= aHorn->itsTableEnd;
	for (i = 0; i < 40; i++)
	{
		theMiddle = 0.5 * (theLow + theHigh);
		if (EstimateHornTileCount(md, aHorn, theMiddle) <= aBudget)
			theLow	= theMiddle;
		else
			theHigh	= theMiddle;
	}

	return theLow;
}

//	The automatic deep build runs on a background thread, while the main thread
//	may change the space, so it works only on copies:  PrepareHornBuild(), on the
//	main thread, copies what RunHornBuild() needs, and RunHornBuild() reads nothing else.
//	(ConstructHoneycomb() needs no Dirichlet domain.)  Whoever installs the result
//	checks that it still fits (see InstallHornTiling()).
struct HornBuildInputs
{
	MatrixList	*itsFacePairings;
	Matrix		itsPlacement;			//	the observer's placement, which sets the horn's axis
	HornShape	itsHorn;				//	itsMaxDepth is the depth to build to
	double		itsTilesPerUnitVolume;
};

ErrorText PrepareHornBuild(
	ModelData			*md,
	const HornShape		*aHorn,
	HornBuildInputs		**anInputs)		//	output;  free with FreeHornBuild()
{
	*anInputs = NULL;

	if (md->itsDirichletDomain == NULL || md->itsHoneycomb == NULL)
		return u"No space is loaded.";
	if (md->itsSpaceType != SpaceFlat && md->itsSpaceType != SpaceHyperbolic)
		return u"The automatic deep build is available for flat and hyperbolic spaces only.";

	*anInputs = (HornBuildInputs *) GET_MEMORY(sizeof(HornBuildInputs));
	if (*anInputs == NULL)
		return u"Couldn't get memory for the automatic deep build.";

	(*anInputs)->itsFacePairings		= GetDirichletDomainFacePairings(md->itsDirichletDomain);
	(*anInputs)->itsPlacement			= md->itsUserBodyPlacement;
	(*anInputs)->itsHorn				= *aHorn;
	(*anInputs)->itsTilesPerUnitVolume	= md->itsTilesPerUnitVolume;
	if ((*anInputs)->itsFacePairings == NULL)
	{
		FreeHornBuild(anInputs);
		return u"Couldn't get the face pairings of the Dirichlet domain.";
	}

	return NULL;
}

void FreeHornBuild(
	HornBuildInputs	**anInputs)
{
	if (*anInputs != NULL)
	{
		FreeMatrixList(&(*anInputs)->itsFacePairings);
		FREE_MEMORY_SAFELY(*anInputs);
	}
}

ErrorText RunHornBuild(
	HornBuildInputs	*anInputs,
	Honeycomb		**aHoneycomb)	//	output:  the horn's tiles beyond the full tiling, or NULL if there are none
{
	ErrorText		theErrorMessage	= NULL;
	MatrixList		*theGroup		= NULL;
	Matrix			theViewMatrix;
	HornShape		theHorn;
	double			theSearched,
					theNew;
	ProgressStage	theStages[3];

	*aHoneycomb = NULL;

	//	The search accepts tiles out to the depth plus the padding.
	theHorn				= anInputs->itsHorn;
	theHorn.itsMaxDepth	= anInputs->itsHorn.itsMaxDepth + anInputs->itsHorn.itsPadding;
	if (theHorn.itsTableEnd < anInputs->itsHorn.itsMaxDepth)
		theHorn.itsTableEnd = anInputs->itsHorn.itsMaxDepth;

	MatrixGeometricInverse(&anInputs->itsPlacement, &theViewMatrix);

	EstimateHornCounts(theHorn.itsSpaceType, anInputs->itsTilesPerUnitVolume,
					&anInputs->itsHorn, anInputs->itsHorn.itsMaxDepth, &theSearched, &theNew);
	if (theSearched > 0.0)
	{
		theStages[0] = (ProgressStage){ProgressPhaseTiles,		theSearched,
							theSearched * (theHorn.itsSpaceType == SpaceFlat ? COST_TILE_TELESCOPE_FLAT : COST_TILE_TELESCOPE),
							(theHorn.itsSpaceType == SpaceFlat ? SHAPE_TELESCOPE_FLAT : SHAPE_TELESCOPE_HYPERBOLIC)};
		theStages[1] = (ProgressStage){ProgressPhaseSorting,	theSearched, theSearched * COST_TILE_SORTING, 0.0};
		theStages[2] = (ProgressStage){ProgressPhaseHoneycomb,	theNew, theNew * COST_TILE_HONEYCOMB, 0.0};
		PlanProgress(3, theStages);
	}

	theErrorMessage = ConstructHornHolonomyGroup(anInputs->itsFacePairings, &theViewMatrix, &theHorn,
						MAX_TELESCOPE_TILES, &theGroup);
	if (theErrorMessage == NULL && theGroup->itsNumMatrices > 0)
		theErrorMessage = ConstructHoneycomb(theGroup, NULL, aHoneycomb);

	FreeMatrixList(&theGroup);
	if (theErrorMessage != NULL)
		FreeHoneycomb(aHoneycomb);

	return theErrorMessage;
}

ErrorText ComputeHornTiling(
	ModelData		*md,					//	input only:  the space, its Dirichlet domain and the settings
	Matrix			*aUserBodyPlacement,	//	input:  the observer's placement, which sets the horn's axis
	const HornShape	*aHorn,					//	its itsMaxDepth is the depth to build to
	Honeycomb		**aHoneycomb,			//	output:  the horn's tiles beyond the full tiling, or NULL if none
	uint64_t		**aVertexOwnership)		//	output:  for objects at the vertices of an orbifold, else NULL
{
	//	As ComputeTelescopeTiling(), for the horn, all on one thread.
	ErrorText		theErrorMessage;
	HornBuildInputs	*theInputs	= NULL;

	*aHoneycomb			= NULL;
	*aVertexOwnership	= NULL;

	theErrorMessage = PrepareHornBuild(md, aHorn, &theInputs);
	if (theErrorMessage == NULL)
	{
		theInputs->itsPlacement = *aUserBodyPlacement;
		theErrorMessage = RunHornBuild(theInputs, aHoneycomb);
	}
	if (theErrorMessage == NULL && *aHoneycomb != NULL && AnyObjectsAtVertices(md))
		theErrorMessage = ComputeVertexOwnership(md, *aHoneycomb, aVertexOwnership);

	FreeHornBuild(&theInputs);
	if (theErrorMessage != NULL)
	{
		FreeHoneycomb(aHoneycomb);
		FREE_MEMORY_SAFELY(*aVertexOwnership);
	}

	return theErrorMessage;
}

void InstallHornTiling(
	ModelData		*md,
	Honeycomb		**aHoneycomb,	//	input, the horn's tiles beyond the full tiling, taken over (set to NULL)
	const HornShape	*aHorn,
	const Matrix	*aPlacement)	//	the placement it was built for
{
	//	The caller holds the lock on md and has checked that the horn still fits:
	//	the same space (itsSpaceGeneration) and the observer where the horn was built for.
	//	The deep tiling is the full tiling followed by the horn's tiles (version 6);
	//	the full tiling also stays aside, for RestoreFullTiling(), and an earlier horn goes away.
	//	The objects at shared vertices get their tiles in the horn.  If memory runs out,
	//	what's there stays.
	Honeycomb	*theFull,
				*theMerged				= NULL;
	uint64_t	*theFullOwnership,
				*theHornOwnership		= NULL,
				*theMergedOwnership		= NULL;

	if (*aHoneycomb == NULL)
		return;

	theFull				= (md->itsHornInstalled ? md->itsFullHoneycomb		 : md->itsHoneycomb);
	theFullOwnership	= (md->itsHornInstalled ? md->itsFullVertexOwnership : md->itsVertexOwnership);
	if (theFull == NULL)
	{
		FreeHoneycomb(aHoneycomb);
		return;
	}

	if (AnyObjectsAtVertices(md)
	 && ComputeVertexOwnership(md, *aHoneycomb, &theHornOwnership) != NULL)
	{
		FreeHoneycomb(aHoneycomb);
		return;
	}

	if (MergeHoneycombs(theFull, theFullOwnership, *aHoneycomb, theHornOwnership,
				&theMerged, &theMergedOwnership) != NULL)
	{
		FreeHoneycomb(aHoneycomb);
		FREE_MEMORY_SAFELY(theHornOwnership);
		return;
	}

	FreeHoneycomb(aHoneycomb);
	FREE_MEMORY_SAFELY(theHornOwnership);

	if ( ! md->itsHornInstalled )
	{
		md->itsFullHoneycomb		= md->itsHoneycomb;
		md->itsFullVertexOwnership	= md->itsVertexOwnership;
	}
	else
	{
		FreeHoneycomb(&md->itsHoneycomb);
		FREE_MEMORY_SAFELY(md->itsVertexOwnership);
	}
	md->itsHoneycomb		= theMerged;
	md->itsVertexOwnership	= theMergedOwnership;
	md->itsHorn				= *aHorn;
	md->itsHornPlacement	= *aPlacement;
	md->itsHornInstalled	= true;

	md->itsChangeCount++;
}

void RestoreFullTiling(
	ModelData	*md)
{
	//	Back to the full tiling, at once.  The caller holds the lock on md.
	if ( ! md->itsHornInstalled )
		return;

	FreeHoneycomb(&md->itsHoneycomb);
	FREE_MEMORY_SAFELY(md->itsVertexOwnership);
	md->itsHoneycomb				= md->itsFullHoneycomb;
	md->itsFullHoneycomb			= NULL;
	md->itsVertexOwnership			= md->itsFullVertexOwnership;
	md->itsFullVertexOwnership		= NULL;
	md->itsHornInstalled			= false;

	md->itsChangeCount++;
}

static double HornAimAngle(
	ModelData		*md,
	const Matrix	*aHornPlacement)
{
	//	The angle between the observer's direction of view and the one the horn
	//	was built for, the images of (0,0,1,0) under the two placements:  unit tangent
	//	vectors at the same point, if the observer hasn't moved.
	double			theDot;
	unsigned int	i;

	theDot = 0.0;
	for (i = 0; i < 3; i++)
		theDot += md->itsUserBodyPlacement.m[2][i] * aHornPlacement->m[2][i];
	if (md->itsSpaceType == SpaceHyperbolic)
		theDot -= md->itsUserBodyPlacement.m[2][3] * aHornPlacement->m[2][3];
	else
		theDot += md->itsUserBodyPlacement.m[2][3] * aHornPlacement->m[2][3];

	return SafeAcos(theDot);
}

bool HornPositionMatches(
	ModelData		*md,
	const Matrix	*aHornPlacement)
{
	//	Is the observer where the horn was built for?  (Added November 2026, version 6.)
	unsigned int	i;

	for (i = 0; i < 4; i++)
		if (fabs(md->itsUserBodyPlacement.m[3][i] - aHornPlacement->m[3][i]) > 1.0e-9 * (1.0 + fabs(aHornPlacement->m[3][i])))
			return false;

	return true;
}

double HornViewAngle(
	ModelData		*md,
	const Matrix	*aHornPlacement,
	double			aViewWidth,
	double			aViewHeight)
{
	//	The largest angle between the axis of a horn built at aHornPlacement and the
	//	directions the current view must show:  the view's cone (TELESCOPE_CONE_MARGIN
	//	times its half-diagonal), turned by the aim angle.  (Added November 2026, version 6.)
	double	theAspect,
			theLarger,
			theSmaller;

	theLarger	= fmax(aViewWidth, aViewHeight);
	theSmaller	= fmin(aViewWidth, aViewHeight);
	theAspect	= (theLarger > 0.0 ? sqrt(theLarger*theLarger + theSmaller*theSmaller) / theLarger : sqrt(2.0));

	return HornAimAngle(md, aHornPlacement)
		 + TELESCOPE_CONE_MARGIN * atan(theAspect / FieldOfViewZoomFactor(md->itsFieldOfView));
}

double HornCoverage(
	ModelData	*md)
{
	//	How deep does the deep tiling hold every tile of the current view?
	//	The full tiling holds them out to its own depth in every direction;
	//	beyond it, the horn holds them if the view lies within the horn's base
	//	and the observer hasn't moved.
	if ( ! md->itsHornInstalled )
		return 0.0;

	if ( ! HornPositionMatches(md, &md->itsHornPlacement) )
		return md->itsHorn.itsFullRadius;

	return fmax(md->itsHorn.itsFullRadius,
				HornCoverageDepth(&md->itsHorn,
					HornViewAngle(md, &md->itsHornPlacement, md->itsViewWidthPx, md->itsViewHeightPx)));
}

bool HornNeeded(
	ModelData	*md)
{
	//	Would "Draw deeper as the view narrows" draw the current view deeper than
	//	the full tiling reaches?  If not, no horn is needed:  at 90°, for instance.
	//	(Added November 2026, version 6.)
	double	theFullRadius;

	if ( ! md->itsAutoDepthFlag || md->itsTelescopeFlag
	 || (md->itsSpaceType != SpaceFlat && md->itsSpaceType != SpaceHyperbolic)
	 || ! (md->itsFieldOfView < 90.0) )
		return false;

	theFullRadius = (md->itsHornInstalled ? md->itsHorn.itsFullRadius : md->itsMaxHorizonRadius);

	return AutomaticDepth(md->itsSpaceType, md->itsHorizonRadius, md->itsFieldOfView) > theFullRadius + HORN_MIN_GAIN;
}

bool PlacementsMatch(
	const Matrix	*aPlacementA,
	const Matrix	*aPlacementB,
	unsigned int	aFirstRow,
	unsigned int	aLastRow)
{
	//	The placement goes through FastGramSchmidt() every frame, which may change
	//	its last bit while the observer is still, so compare with a tolerance.
	//	(Version 6.3.14:  the maps' Back uses this too;  see NumPlacesBack().)
	unsigned int	i,
					j;

	for (i = aFirstRow; i <= aLastRow; i++)
		for (j = 0; j < 4; j++)
			if (fabs(aPlacementA->m[i][j] - aPlacementB->m[i][j]) > 1.0e-9 * (1.0 + fabs(aPlacementB->m[i][j])))
				return false;

	return true;
}

double HornBudget(
	ModelData	*md)
{
	//	How many tiles may the horn's search hold?  HORN_TILE_BUDGET, and no more
	//	than leaves room for the full tiling in the deep tiling (see MergeHoneycombs()).
	//	(Added November 2026, version 6.)
	Honeycomb	*theFull;
	double		theRoom;

	theFull = (md->itsHornInstalled ? md->itsFullHoneycomb : md->itsHoneycomb);
	theRoom = (double) MAX_HONEYCOMB_CELLS - (theFull != NULL ? (double) theFull->itsNumCells : 0.0) - 1.0;

	return fmax(0.0, fmin((double) HORN_TILE_BUDGET, theRoom));
}

void PlanHornBuild(
	ModelData		*md,
	double			aViewWidth,
	double			aViewHeight,
	double			aBudget,		//	tiles the search may hold (see HornBudget())
	HornShape		*aHorn,			//	output:  the horn to build, with itsMaxDepth the stage's depth
	unsigned int	*aStage,		//	output:  0 if there's nothing to build, else 1 or 2
	unsigned int	*aNumStages)	//	output
{
	//	What should the automatic deep build build for the current view, which has
	//	been still long enough?  (Added November 2026, version 6;  the window controller
	//	calls it.)  A horn for the current field of view, as deep as aBudget allows,
	//	if the view would be drawn deeper than the deep tiling holds it now.
	//	A large horn comes in two stages, the first deep enough for the current view;
	//	the second follows when the first is in place.
	double	theTarget,
			theNeed,
			theCoverage;
	bool	theSameHornFlag;

	*aStage		= 0;
	*aNumStages	= 0;

	if ( ! HornNeeded(md) )
		return;

	MakeHornShape(md, aViewWidth, aViewHeight, aHorn);
	theTarget = HornDepthForBudget(md, aHorn, aBudget);
	if (theTarget <= md->itsMaxHorizonRadius + HORN_MIN_GAIN)	//	a horn would add nothing
		return;
	theNeed		= fmin(AutomaticDepth(md->itsSpaceType, md->itsHorizonRadius, md->itsFieldOfView), theTarget);
	theCoverage	= (md->itsHornInstalled ? HornCoverage(md) : md->itsMaxHorizonRadius);

	//	Is the first stage of a horn for this very view in place?
	theSameHornFlag = (md->itsHornInstalled
					&& PlacementsMatch(&md->itsUserBodyPlacement, &md->itsHornPlacement, 0, 3)
					&& md->itsHorn.itsDrawDepth == aHorn->itsDrawDepth
					&& md->itsHorn.itsBaseField == aHorn->itsBaseField
					&& fabs(md->itsHorn.itsAspect - aHorn->itsAspect) <= 1.0e-3 * aHorn->itsAspect);
	if (theSameHornFlag)
	{
		if (md->itsHorn.itsMaxDepth < theTarget - 1.0e-6)
		{
			aHorn->itsMaxDepth	= theTarget;
			*aStage				= 2;
			*aNumStages			= 2;
		}
		return;
	}

	if (theCoverage >= theNeed - 1.0e-6)	//	the deep tiling already holds the view as deep as it is drawn
		return;

	aHorn->itsMaxDepth	= theTarget;
	*aStage				= 1;
	*aNumStages			= 1;
	if (theNeed < theTarget - 1.0e-6
	 && EstimateHornTileCount(md, aHorn, theTarget) > HORN_SINGLE_STAGE_TILES)
	{
		aHorn->itsMaxDepth	= fmax(theNeed, fmin(theTarget, md->itsMaxHorizonRadius + 2.0 * HORN_MIN_GAIN));
		*aNumStages			= 2;
	}
}

bool HornBuildServesView(
	ModelData		*md,
	const HornShape	*aHorn,
	const Matrix	*aPlacement,	//	the placement it was built for
	double			aViewWidth,
	double			aViewHeight)
{
	//	Would a horn built (or being built) for aPlacement serve the current view?
	//	Only if the view needs a horn, the observer is still there, the drawing depth
	//	is the same, and the view lies within the horn's base.  (Added November 2026, version 6.)
	return HornNeeded(md)
		&& HornPositionMatches(md, aPlacement)
		&& md->itsHorizonRadius == aHorn->itsDrawDepth
		&& HornViewAngle(md, aPlacement, aViewWidth, aViewHeight) <= aHorn->itsBaseHalfAngle + HORN_ANGLE_TOLERANCE;
}

bool HornShouldGiveWay(
	ModelData	*md)
{
	//	Should the full tiling come back?  Yes if the observer has moved, if the
	//	settings that called for the horn have changed, or if the view no longer
	//	needs a horn (zoomed out to 90°, say).  Turning doesn't call for it (version 6):
	//	the full tiling, which is part of the deep tiling, then serves the view,
	//	and once the view is still, a new horn replaces the old one.
	if ( ! md->itsHornInstalled )
		return false;

	if ( ! md->itsAutoDeepenFlag || ! md->itsAutoDepthFlag || md->itsTelescopeFlag )
		return true;

	if ( ! HornPositionMatches(md, &md->itsHornPlacement) )
		return true;

	return ! HornNeeded(md);
}

double TelescopeAimAngle(
	ModelData	*md)
{
	//	The angle between the observer's current direction of view and the
	//	telescope's axis.  Both are unit tangent vectors at the observer's
	//	position, which hasn't moved since the telescope build.
	Vector	*a,
			b;
	double	theDot,
			theNormA,
			theNormB;

	if ( ! md->itsTelescopeFlag )
		return 0.0;

	a = &md->itsTelescopeAxis;
	b.v[0] = md->itsUserBodyPlacement.m[2][0];
	b.v[1] = md->itsUserBodyPlacement.m[2][1];
	b.v[2] = md->itsUserBodyPlacement.m[2][2];
	b.v[3] = md->itsUserBodyPlacement.m[2][3];

	theDot		= a->v[0]*b.v[0] + a->v[1]*b.v[1] + a->v[2]*b.v[2];
	theNormA	= a->v[0]*a->v[0] + a->v[1]*a->v[1] + a->v[2]*a->v[2];
	theNormB	= b.v[0]*b.v[0] + b.v[1]*b.v[1] + b.v[2]*b.v[2];
	if (md->itsSpaceType == SpaceHyperbolic)	//	Minkowski inner product (+,+,+,-)
	{
		theDot		-= a->v[3]*b.v[3];
		theNormA	-= a->v[3]*a->v[3];
		theNormB	-= b.v[3]*b.v[3];
	}
	if (theNormA <= 0.0 || theNormB <= 0.0)
		return 0.0;

	return SafeAcos(theDot / sqrt(theNormA * theNormB));
}



//	Added November 2026 (version 4):  loading a space into a copy of the ModelData.
//
//	The program loads a new space (or rebuilds the current one more deeply)
//	into a copy made by CopyModelDataSettings(), without holding the lock on md.
//	The renderer goes on drawing the old space meanwhile.  If the build finishes,
//	InstallLoadedSpace() moves the new space into md (with md locked);
//	if the user stops it, or it fails, FreeModelDataCopy() discards it
//	and the old space stays as it was.

ModelData *CopyModelDataSettings(
	ModelData	*md)
{
	//	A ModelData with md's settings and no space of its own.
	ModelData	*theCopy;

	theCopy = (ModelData *) GET_MEMORY(SizeOfModelData());
	if (theCopy == NULL)
		return NULL;

	*theCopy = *md;

	//	The copy must not share md's memory.
	theCopy->itsDirichletDomain			= NULL;
	theCopy->itsHoneycomb				= NULL;
	theCopy->itsNumVertexClasses		= 0;
	theCopy->itsVertexStabilizerCenters	= NULL;
	theCopy->itsVertexOwnership			= NULL;
	theCopy->itsTelescopeFlag			= false;
	theCopy->itsTelescopeNumTiles		= 0;
	theCopy->itsHornInstalled			= false;	//	added November 2026 (version 5):  the horn and the full
	theCopy->itsFullHoneycomb			= NULL;		//	tiling it set aside stay with md
	theCopy->itsFullVertexOwnership		= NULL;
	theCopy->itsSyntheticModel			= NULL;		//	added December 2026 (version 6.3.13):  the synthetic field's tables

	return theCopy;
}

void FreeModelDataCopy(
	ModelData	**aModelDataCopy)
{
	if (aModelDataCopy != NULL
	 && *aModelDataCopy != NULL)
	{
		ShutDownModelData(*aModelDataCopy);	//	frees whatever space it still holds
		FREE_MEMORY_SAFELY(*aModelDataCopy);
	}
}

void InstallLoadedSpace(
	ModelData	*md,			//	the ModelData on display, which the caller has locked
	ModelData	*aLoadedSpace)	//	a copy into which LoadGeneratorFile() has loaded a space
{
	//	Replace md's space with aLoadedSpace's, leaving md's settings
	//	(objects, walls, light, field of view, ...) as they are.
	//	The fields moved here are the ones LoadGenerators() sets.
	//	aLoadedSpace keeps its settings but loses its space.

	RestoreFullTiling(md);		//	added November 2026 (version 5)
	md->itsSpaceGeneration++;
	FreeDirichletDomain(&md->itsDirichletDomain);
	FreeHoneycomb(&md->itsHoneycomb);
	ClearVertexClasses(md);

	md->itsSpaceType			= aLoadedSpace->itsSpaceType;
	md->itsDrawBackHemisphere	= aLoadedSpace->itsDrawBackHemisphere;
	md->itsThreeSphereFlag		= aLoadedSpace->itsThreeSphereFlag;
	md->itsHorizonRadius		= aLoadedSpace->itsHorizonRadius;
	md->itsMaxHorizonRadius		= aLoadedSpace->itsMaxHorizonRadius;
	md->itsDefaultHorizonRadius	= aLoadedSpace->itsDefaultHorizonRadius;	//	version 6.0.1
	md->itsUserBodyPlacement	= aLoadedSpace->itsUserBodyPlacement;
	md->itsUserSpeed			= aLoadedSpace->itsUserSpeed;
	md->itsStartingPlacementFlag	= aLoadedSpace->itsStartingPlacementFlag;	//	version 6
	md->itsStartingPlacement		= aLoadedSpace->itsStartingPlacement;
#ifdef CENTERPIECE_DISPLACEMENT
	md->itsCenterpiecePlacement	= aLoadedSpace->itsCenterpiecePlacement;
#endif

	md->itsDirichletDomain				= aLoadedSpace->itsDirichletDomain;
	aLoadedSpace->itsDirichletDomain	= NULL;
	md->itsHoneycomb					= aLoadedSpace->itsHoneycomb;
	aLoadedSpace->itsHoneycomb			= NULL;

	md->itsVolumeEstimate		= aLoadedSpace->itsVolumeEstimate;
	md->itsFullBuildRadius		= aLoadedSpace->itsFullBuildRadius;
	md->itsTilesPerUnitVolume	= aLoadedSpace->itsTilesPerUnitVolume;

	md->itsNumFaceCenters = aLoadedSpace->itsNumFaceCenters;
	memcpy(md->itsFaceCenters,		aLoadedSpace->itsFaceCenters,		sizeof(md->itsFaceCenters));
	memcpy(md->itsFaceCenterKinds,	aLoadedSpace->itsFaceCenterKinds,	sizeof(md->itsFaceCenterKinds));

	md->itsNumVertexClasses = aLoadedSpace->itsNumVertexClasses;
	memcpy(md->itsVertexRepresentatives,	aLoadedSpace->itsVertexRepresentatives,		sizeof(md->itsVertexRepresentatives));
	memcpy(md->itsVertexClassSizes,			aLoadedSpace->itsVertexClassSizes,			sizeof(md->itsVertexClassSizes));
	memcpy(md->itsVertexStabilizerOrders,	aLoadedSpace->itsVertexStabilizerOrders,	sizeof(md->itsVertexStabilizerOrders));
	md->itsVertexStabilizerCenters				= aLoadedSpace->itsVertexStabilizerCenters;
	aLoadedSpace->itsVertexStabilizerCenters	= NULL;
	aLoadedSpace->itsNumVertexClasses			= 0;
	md->itsVertexOwnership						= aLoadedSpace->itsVertexOwnership;
	aLoadedSpace->itsVertexOwnership			= NULL;
	md->itsNumVertexObjectsDrawn				= 0;
	md->itsVertexObjectsCapped					= false;
	md->itsNumDeSitterObjectsDrawn				= 0;	//	version 6.3.2
	md->itsDeSitterCappedRows					= 0;
	memset(&md->itsDenseCut, 0, sizeof(md->itsDenseCut));				//	version 6.3.12
	memset(&md->itsDenseDepthMemo, 0, sizeof(md->itsDenseDepthMemo));

	md->itsVertexFigureScaleLimit	= aLoadedSpace->itsVertexFigureScaleLimit;

	//	Added November 2026 (version 5):  the points for scattered objects.
	memcpy(md->itsNumScatterPoints,	aLoadedSpace->itsNumScatterPoints,	sizeof(md->itsNumScatterPoints));
	memcpy(md->itsScatterPoints,	aLoadedSpace->itsScatterPoints,		sizeof(md->itsScatterPoints));
	memcpy(md->itsScatterPoolSize,	aLoadedSpace->itsScatterPoolSize,	sizeof(md->itsScatterPoolSize));
	memcpy(md->itsScatterPool,		aLoadedSpace->itsScatterPool,		sizeof(md->itsScatterPool));
	md->itsScatterChangeCount++;

	md->itsTelescopeFlag		= false;
	md->itsTelescopeNumTiles	= 0;

	//	The renderer must make new meshes for the walls and the vertex figures.
	md->itsDirichletWallsMeshNeedsRefresh	= true;
	md->itsVertexFigureMeshNeedsReplacement	= true;

	md->itsChangeCount++;
}

double EstimateFullBuildTileCount(
	ModelData	*md,
	double		aBuildRadius)	//	the "Build tiling to" radius
{
	//	The number of tiles a full build of the current space out to aBuildRadius
	//	would hold, estimated from the current build's density of tiles,
	//	or 0 if that isn't known.
	double	r;

	if (md->itsTilesPerUnitVolume <= 0.0 || aBuildRadius <= 0.0)
		return 0.0;

	switch (md->itsSpaceType)
	{
		case SpaceHyperbolic:
			r = aBuildRadius + HYPERBOLIC_TILING_RADIUS_PADDING;
			return PI * (sinh(2.0 * r) - 2.0 * r) * md->itsTilesPerUnitVolume;

		case SpaceFlat:
			r = aBuildRadius + 2.0 * DirichletDomainOutradius(md->itsDirichletDomain);
			return (4.0/3.0) * PI * r * r * r * md->itsTilesPerUnitVolume;

		default:
			return 0.0;
	}
}

double EstimateBuildSeconds(
	ModelData	*md,
	double		aNumTiles,
	bool		aTelescopeFlag)
{
	//	How long a full build (or a telescope build) of aNumTiles tiles should take
	//	on an Apple M1 (see the COST_ constants;  version 6.1:  on all its cores).
	//	The program rescales this by the speed it measured in its own earlier builds
	//	of the same space.
	double			theCostPerTile,
					theSharing		= 0.0;
	unsigned int	k;

	if (aNumTiles <= 0.0)
		return 0.0;

	if (AnyObjectsAtVertices(md))
		for (k = 0; k < md->itsNumVertexClasses; k++)
			theSharing += md->itsVertexStabilizerOrders[k] - 1;

	if (aTelescopeFlag)
		theCostPerTile	= (md->itsSpaceType == SpaceFlat ? COST_TILE_TELESCOPE_FLAT : COST_TILE_TELESCOPE)
						+ COST_TILE_SORTING + COST_TILE_HONEYCOMB;
	else
	if (md->itsSpaceType == SpaceFlat)	//	two passes, provisional and full
		theCostPerTile	= 2.0 * (COST_TILE_FLAT + COST_TILE_SORTING) + COST_TILE_DOMAIN + COST_TILE_HONEYCOMB;
	else
		theCostPerTile	= COST_TILE_HYPERBOLIC + COST_TILE_SORTING + COST_TILE_DOMAIN + COST_TILE_HONEYCOMB;
	theCostPerTile += theSharing * COST_TILE_VERTICES_SHARING;

	return 1.0e-6 * aNumTiles * theCostPerTile * pow(aNumTiles / 1.0e6, BUILD_TIME_EXPONENT);
}
