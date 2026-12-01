//	CurvedSpacesOptions.c
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling (see "Read Me - Deep Tiling.txt").

#include "CurvedSpaces-Common.h"
#include <math.h>	//	added November 2026 (version 3)
#include <string.h>	//	added November 2026 (version 5)


void SetCenterpiece(
	ModelData		*md,
	CenterpieceType	aCenterpieceChoice)
{
	//	Modified November 2026 (version 5):  show only the chosen kind of object
	//	(or none), as Weeks' View > Centerpiece menu always did.
	unsigned int	t;

	for (t = 0; t < NUM_OBJECT_TYPES; t++)
		md->itsObjects[t].itsShown = false;
	if (IsObjectType(aCenterpieceChoice))
	{
		md->itsObjects[aCenterpieceChoice].itsShown = true;
		SetObjectPlacement(md, aCenterpieceChoice, md->itsObjects[aCenterpieceChoice].itsLocation);	//	does any work the placement needs
	}

	md->itsCenterpieceType = aCenterpieceChoice;
	md->itsChangeCount++;
}


//	Added November 2026 (version 5):  several kinds of objects at once
//	(see ObjectSettings in CurvedSpaces-Common.h).

//	The kinds of object, in the order the program lists them.
static const CenterpieceType	gObjectTypes[]	=
								{
									CenterpieceEarth,
									CenterpieceGalaxy,
									CenterpieceEllipticalGalaxy,
									CenterpieceGalaxyCluster,
									CenterpieceGyroscope
								};

bool IsObjectType(
	CenterpieceType	aType)
{
	unsigned int	i;

	for (i = 0; i < BUFFER_LENGTH(gObjectTypes); i++)
		if (gObjectTypes[i] == aType)
			return true;

	return false;
}

void SetUpObjectSettings(
	ModelData	*md)
{
	//	Every kind of object gets the program's single-centerpiece settings,
	//	and the kind in itsCenterpieceType (if any) is shown.
	unsigned int	t;

	for (t = 0; t < NUM_OBJECT_TYPES; t++)
	{
		md->itsObjects[t].itsShown				= false;
		md->itsObjects[t].itsLocation			= md->itsObjectLocation;
		md->itsObjects[t].itsCount				= 10;
		md->itsObjects[t].itsEvenlySpread		= false;
		md->itsObjects[t].itsDifferentPerTile	= false;
		md->itsObjects[t].itsScale				= md->itsCenterpieceScale;
		md->itsObjects[t].itsSeed				= t;
		md->itsNumScatterPoints[t]				= 0;
		md->itsScatterPoolSize[t]				= 0;
	}
	if (IsObjectType(md->itsCenterpieceType))
		md->itsObjects[md->itsCenterpieceType].itsShown = true;
	md->itsScatterChangeCount = 0;
}

bool ObjectIsShown(
	ModelData		*md,
	CenterpieceType	aType)
{
	return (IsObjectType(aType) && md->itsObjects[aType].itsShown);
}

bool AnyObjectShown(
	ModelData	*md)
{
	unsigned int	i;

	for (i = 0; i < BUFFER_LENGTH(gObjectTypes); i++)
		if (md->itsObjects[gObjectTypes[i]].itsShown)
			return true;

	return false;
}

bool AnyObjectsAtVertices(
	ModelData	*md)
{
	unsigned int	i;

	for (i = 0; i < BUFFER_LENGTH(gObjectTypes); i++)
		if (md->itsObjects[gObjectTypes[i]].itsShown
		 && md->itsObjects[gObjectTypes[i]].itsLocation == ObjectsAtVertices)
			return true;

	return false;
}

void SyncLegacyCenterpiece(
	ModelData	*md)
{
	//	itsCenterpieceType, itsObjectLocation and itsCenterpieceScale describe
	//	the first kind shown, for the code that expects a single centerpiece.
	unsigned int	i;

	md->itsCenterpieceType = CenterpieceNone;
	for (i = 0; i < BUFFER_LENGTH(gObjectTypes); i++)
		if (md->itsObjects[gObjectTypes[i]].itsShown)
		{
			md->itsCenterpieceType	= gObjectTypes[i];
			md->itsObjectLocation	= md->itsObjects[gObjectTypes[i]].itsLocation;
			md->itsCenterpieceScale	= md->itsObjects[gObjectTypes[i]].itsScale;
			break;
		}
}

static void DoObjectPlacementWork(
	ModelData		*md,
	CenterpieceType	aType)
{
	//	Objects at the vertices of an orbifold need to know which tile carries
	//	the object at each shared vertex (for a manifold RefreshVertexOwnership()
	//	returns at once), and scattered objects need their points.
	if (md->itsObjects[aType].itsShown
	 && md->itsObjects[aType].itsLocation == ObjectsAtVertices
	 && md->itsVertexOwnership == NULL)
	{
		//	Added November 2026 (version 5):  the ownership goes with the full tiling,
		//	so the automatic deep build's horn, if installed, gives way first.
		RestoreFullTiling(md);
		if (md->itsVertexOwnership == NULL)
			RefreshVertexOwnership(md);
	}
	if (md->itsObjects[aType].itsLocation == ObjectsScattered
	 && md->itsNumScatterPoints[aType] != md->itsObjects[aType].itsCount)
	{
		RefreshScatterPoints(md, aType);
	}
}

void SetObjectShown(
	ModelData		*md,
	CenterpieceType	aType,
	bool			aShownFlag)
{
	if ( ! IsObjectType(aType) )
		return;
	md->itsObjects[aType].itsShown = aShownFlag;
	DoObjectPlacementWork(md, aType);
	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;
}

void SetObjectPlacement(
	ModelData		*md,
	CenterpieceType	aType,
	ObjectLocation	aLocation)
{
	if ( ! IsObjectType(aType) )
		return;
	if (aLocation != ObjectsAtCellCenters && aLocation != ObjectsAtFaceCenters
	 && aLocation != ObjectsAtVertices && aLocation != ObjectsScattered)
		aLocation = ObjectsAtCellCenters;
	md->itsObjects[aType].itsLocation = aLocation;
	DoObjectPlacementWork(md, aType);
	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;
}

void SetObjectCount(
	ModelData		*md,
	CenterpieceType	aType,
	unsigned int	aCount)
{
	if ( ! IsObjectType(aType) )
		return;
	if (aCount < 1)
		aCount = 1;
	if (aCount > MAX_SCATTERED_OBJECTS)
		aCount = MAX_SCATTERED_OBJECTS;
	md->itsObjects[aType].itsCount = aCount;
	RefreshScatterPoints(md, aType);
	md->itsChangeCount++;
}

void SetObjectEvenlySpread(
	ModelData		*md,
	CenterpieceType	aType,
	bool			anEvenlySpreadFlag)
{
	if ( ! IsObjectType(aType) )
		return;
	md->itsObjects[aType].itsEvenlySpread = anEvenlySpreadFlag;
	RefreshScatterPoints(md, aType);
	md->itsChangeCount++;
}

void SetObjectDifferentPerTile(
	ModelData		*md,
	CenterpieceType	aType,
	bool			aDifferentFlag)
{
	if ( ! IsObjectType(aType) )
		return;
	md->itsObjects[aType].itsDifferentPerTile = aDifferentFlag;
	md->itsScatterChangeCount++;
	md->itsChangeCount++;
}

void SetObjectScale(
	ModelData		*md,
	CenterpieceType	aType,
	double			aScale)
{
	if ( ! IsObjectType(aType) )
		return;
	if ( ! (aScale >= 0.125) )
		aScale = 0.125;
	if (aScale > 8.0)
		aScale = 8.0;
	md->itsObjects[aType].itsScale = aScale;
	SyncLegacyCenterpiece(md);
	md->itsChangeCount++;
}

void SetObjectSeed(
	ModelData		*md,
	CenterpieceType	aType,
	unsigned int	aSeed)
{
	if ( ! IsObjectType(aType) )
		return;
	md->itsObjects[aType].itsSeed = aSeed;
	RefreshScatterPoints(md, aType);
	md->itsChangeCount++;
}

ErrorText RefreshScatterPoints(
	ModelData		*md,
	CenterpieceType	aType)
{
	//	The points of the Dirichlet domain for aType's scattered objects:
	//	itsCount points, random or evenly spread, and the pool of random points
	//	from which each tile draws its own when itsDifferentPerTile is set.
	ErrorText	theErrorMessage;

	if ( ! IsObjectType(aType) )
		return NULL;

	md->itsNumScatterPoints[aType]	= 0;
	md->itsScatterPoolSize[aType]	= 0;
	md->itsScatterChangeCount++;
	md->itsChangeCount++;

	if (md->itsSpaceType != SpaceSpherical
	 && md->itsSpaceType != SpaceFlat
	 && md->itsSpaceType != SpaceHyperbolic)
	{
		return NULL;	//	no space yet
	}

	theErrorMessage = MakeScatterPoints(md->itsDirichletDomain, md->itsSpaceType,
						md->itsObjects[aType].itsCount, md->itsObjects[aType].itsEvenlySpread,
						md->itsObjects[aType].itsSeed, md->itsScatterPoints[aType]);
	if (theErrorMessage != NULL)
		return theErrorMessage;
	md->itsNumScatterPoints[aType] = md->itsObjects[aType].itsCount;

	theErrorMessage = MakeScatterPoints(md->itsDirichletDomain, md->itsSpaceType,
						SCATTER_POOL_SIZE, false,
						md->itsObjects[aType].itsSeed ^ 0x2545F491u, md->itsScatterPool[aType]);
	if (theErrorMessage != NULL)
		return theErrorMessage;
	md->itsScatterPoolSize[aType] = SCATTER_POOL_SIZE;

	return NULL;
}

ErrorText RefreshAllScatterPoints(
	ModelData	*md)
{
	//	After a new space is loaded:  forget the old points,
	//	and make the new ones that the scattered kinds need.
	ErrorText		theErrorMessage	= NULL,
					theError;
	unsigned int	t;

	for (t = 0; t < NUM_OBJECT_TYPES; t++)
	{
		md->itsNumScatterPoints[t]	= 0;
		md->itsScatterPoolSize[t]	= 0;
	}
	for (t = 0; t < NUM_OBJECT_TYPES; t++)
	{
		if (IsObjectType((CenterpieceType) t)
		 && md->itsObjects[t].itsLocation == ObjectsScattered)
		{
			theError = RefreshScatterPoints(md, (CenterpieceType) t);
			if (theErrorMessage == NULL)
				theErrorMessage = theError;
		}
	}
	md->itsScatterChangeCount++;

	return theErrorMessage;
}

void SetShowObserver(
	ModelData	*md,
	bool		aShowObserverChoice)
{
	md->itsShowObserver = aShowObserverChoice;
	md->itsChangeCount++;
}

void SetShowColorCoding(
	ModelData	*md,
	bool		aShowColorCodingChoice)
{
	md->itsShowColorCoding = aShowColorCodingChoice;
	md->itsDirichletWallsMeshNeedsRefresh = true;	//	The color is written into the mesh itself, so rebuild it.
	md->itsChangeCount++;
}

void SetShowCliffordParallels(
	ModelData		*md,
	CliffordMode	aCliffordMode)
{
	md->itsCliffordMode = aCliffordMode;
	md->itsChangeCount++;
}

void SetShowVertexFigures(
	ModelData	*md,
	bool		aShowVertexFiguresChoice)
{
	md->itsShowVertexFigures = aShowVertexFiguresChoice;
	md->itsChangeCount++;
}

void SetFogFlag(
	ModelData	*md,
	bool		aFogFlag)
{
	md->itsFogFlag = aFogFlag;
	md->itsChangeCount++;
}

//	Added November 2026 for deep hyperbolic tiling.

void SetHorizonRadius(
	ModelData	*md,
	double		aRadius)
{
	//	Remember the request, so it can be honored when another space gets loaded,
	//	but never draw deeper than the honeycomb goes.
	md->itsRequestedHorizonRadius = aRadius;

	if (aRadius > md->itsMaxHorizonRadius)
		aRadius = md->itsMaxHorizonRadius;
	if (aRadius < 0.0)
		aRadius = 0.0;
	md->itsHorizonRadius = aRadius;

	md->itsChangeCount++;
}

void SetCenterpieceScale(
	ModelData	*md,
	double		aScale)
{
	//	Modified November 2026 (version 5):  every kind of object gets the size.
	unsigned int	t;

	for (t = 0; t < NUM_OBJECT_TYPES; t++)
		md->itsObjects[t].itsScale = aScale;
	md->itsCenterpieceScale = aScale;
	md->itsChangeCount++;
}

void SetPointSourceFlag(
	ModelData	*md,
	bool		aPointSourceFlag)
{
	md->itsPointSourceFlag = aPointSourceFlag;
	md->itsChangeCount++;
}

void SetObjectLocation(
	ModelData		*md,
	ObjectLocation	anObjectLocation)
{
	//	Modified November 2026 (version 5):  every kind of object gets the placement.
	unsigned int	t;

	md->itsObjectLocation = anObjectLocation;
	for (t = 0; t < NUM_OBJECT_TYPES; t++)
		md->itsObjects[t].itsLocation = anObjectLocation;

	//	In an orbifold, decide which tile carries the object at each shared vertex.
	//	(For a manifold RefreshVertexOwnership() returns at once.)
	if (AnyObjectsAtVertices(md)
	 && md->itsVertexOwnership == NULL)
	{
		RefreshVertexOwnership(md);
	}
	if (anObjectLocation == ObjectsScattered)
		RefreshAllScatterPoints(md);

	md->itsChangeCount++;
}

void SetShowWalls(
	ModelData	*md,
	bool		aShowWallsFlag)
{
	md->itsShowWalls = aShowWallsFlag;
	md->itsChangeCount++;
}

//	Added November 2026 (version 3):  depth cues, vertex figure size and field of view.

void SetFogLength(
	ModelData	*md,
	double		aFogLength)
{
	if (aFogLength < MIN_FOG_LENGTH)
		aFogLength = MIN_FOG_LENGTH;
	if (aFogLength > MAX_FOG_LENGTH)
		aFogLength = MAX_FOG_LENGTH;
	md->itsFogLength = aFogLength;
	md->itsChangeCount++;
}

void SetDimmingFlag(
	ModelData	*md,
	bool		aDimmingFlag)
{
	md->itsDimmingFlag = aDimmingFlag;
	md->itsChangeCount++;
}

void SetBrightness(
	ModelData	*md,
	double		aBrightness)
{
	if (aBrightness < MIN_BRIGHTNESS)
		aBrightness = MIN_BRIGHTNESS;
	if (aBrightness > MAX_BRIGHTNESS)
		aBrightness = MAX_BRIGHTNESS;
	md->itsBrightness = aBrightness;
	md->itsChangeCount++;
}

void SetLightBackgroundFlag(
	ModelData	*md,
	bool		aLightBackgroundFlag)
{
	md->itsLightBackgroundFlag = aLightBackgroundFlag;
	md->itsChangeCount++;
}

void SetRedshiftColoring(
	ModelData			*md,
	RedshiftColoring	aRedshiftColoring)
{
	md->itsRedshiftColoring = aRedshiftColoring;
	md->itsChangeCount++;
}

double RedshiftOfDistance(
	SpaceType	aSpaceType,
	double		aDeSitterRadius,	//	R_dS, the distance d at which h = R (hyperbolic) or z = 1 (flat)
	double		aDistance)			//	d
{
	//	The redshift used for coloring (see itsRedshiftColoring), or -1.0 if none.
	switch (aSpaceType)
	{
		case SpaceHyperbolic:	return cosh(aDistance / aDeSitterRadius) - 1.0;	//	de Sitter
		case SpaceFlat:			return aDistance / aDeSitterRadius;				//	Hubble law
		default:				return -1.0;
	}
}

void RedshiftColorRGB(
	RedshiftColoring	aRedshiftColoring,
	double				t,				//	z/(1+z), in [0,1)
	double				anRGB[3])		//	output, linear sRGB
{
	//	The same color ramps as RedshiftColor() in CurvedSpacesGPUFunctions.metal.
	static const double	theRedBlue[2][3]	=	{ {0.10, 0.25, 1.00}, {1.00, 0.10, 0.05} },
						theSpectrum[5][3]	=	{
													{0.15, 0.20, 1.00},	//	blue		t = 0
													{0.00, 0.80, 1.00},	//	cyan		t = 1/4  (z = 1/3)
													{0.10, 1.00, 0.15},	//	green		t = 1/2  (z = 1)
													{1.00, 0.85, 0.00},	//	yellow		t = 3/4  (z = 3)
													{1.00, 0.10, 0.00}	//	red			t = 1    (z → ∞)
												};
	double			s;
	unsigned int	i,
					k;

	if (t < 0.0)	t = 0.0;
	if (t > 1.0)	t = 1.0;

	switch (aRedshiftColoring)
	{
		case RedshiftColoringRedBlue:
			for (i = 0; i < 3; i++)
				anRGB[i] = (1.0 - t) * theRedBlue[0][i] + t * theRedBlue[1][i];
			break;

		case RedshiftColoringSpectrum:
			s = 4.0 * t;
			k = (s < 4.0 ? (unsigned int) s : 3);
			s -= k;
			for (i = 0; i < 3; i++)
				anRGB[i] = (1.0 - s) * theSpectrum[k][i] + s * theSpectrum[k+1][i];
			break;

		default:
			anRGB[0] = anRGB[1] = anRGB[2] = 1.0;
			break;
	}
}

void SetDeSitterRadius(
	ModelData	*md,
	double		aDeSitterRadius)
{
	if (aDeSitterRadius < MIN_DE_SITTER_RADIUS)
		aDeSitterRadius = MIN_DE_SITTER_RADIUS;
	if (aDeSitterRadius > MAX_DE_SITTER_RADIUS)
		aDeSitterRadius = MAX_DE_SITTER_RADIUS;
	md->itsDeSitterRadius = aDeSitterRadius;
	md->itsChangeCount++;
}

double EffectiveVertexFigureScale(
	ModelData	*md)
{
	return (md->itsVertexFigureScale < md->itsVertexFigureScaleLimit ?
			md->itsVertexFigureScale : md->itsVertexFigureScaleLimit);
}

void SetVertexFigureScale(
	ModelData	*md,
	double		aScale)
{
	if (aScale < MIN_VERTEX_FIGURE_SCALE)
		aScale = MIN_VERTEX_FIGURE_SCALE;
	if (aScale > MAX_VERTEX_FIGURE_SCALE)
		aScale = MAX_VERTEX_FIGURE_SCALE;
	md->itsVertexFigureScale = aScale;

	//	Recompute the vertex figures' corners in the Dirichlet domain,
	//	and let the renderer rebuild their mesh.
	if (md->itsDirichletDomain != NULL
	 && RescaleVertexFigures(md->itsDirichletDomain, EffectiveVertexFigureScale(md)) == NULL)
	{
		md->itsVertexFigureMeshNeedsReplacement = true;
	}

	md->itsChangeCount++;
}

void SetFieldOfView(
	ModelData	*md,
	double		aFieldOfView)	//	in degrees, across the larger of the view's width and height
{
	if (aFieldOfView < MIN_FIELD_OF_VIEW)
		aFieldOfView = MIN_FIELD_OF_VIEW;
	if (aFieldOfView > DEFAULT_FIELD_OF_VIEW)
		aFieldOfView = DEFAULT_FIELD_OF_VIEW;
	md->itsFieldOfView = aFieldOfView;
	md->itsChangeCount++;
}

void SetAutoDepthFlag(
	ModelData	*md,
	bool		anAutoDepthFlag)
{
	md->itsAutoDepthFlag = anAutoDepthFlag;
	md->itsChangeCount++;
}

static double HyperbolicBallVolume(double r)	//	in units of R³
{
	return PI * (sinh(2.0*r) - 2.0*r);
}

double EffectiveHorizonRadius(
	ModelData	*md)
{
	double	theDepth;

	//	Added November 2026 (version 5):  with the automatic deep build's horn installed,
	//	draw as deep as the automatic depth asks, as far as the horn holds the view.
	if (md->itsHornInstalled)
	{
		theDepth = md->itsHorizonRadius;
		if (md->itsAutoDepthFlag && md->itsFieldOfView < DEFAULT_FIELD_OF_VIEW && theDepth > 0.0)
			theDepth = AutomaticDepth(md->itsSpaceType, theDepth, md->itsFieldOfView);
		return fmin(theDepth, fmin(md->itsHorn.itsMaxDepth, fmax(HornCoverage(md), md->itsHorn.itsMargin)));
	}

	//	itsHorizonRadius is the drawing depth the user chose (the "Draw out to" slider).
	//	With itsAutoDepthFlag set and a field of view narrower than 90°, draw deeper,
	//	so that the cone of view holds about as many tiles as the 90° view would hold
	//	at the chosen depth:  the tile count is proportional to
	//
	//		(solid angle of the view)  ×  (volume of the ball of radius d),
	//
	//	with ball volume (4/3)πd³ in flat space and π(sinh 2d - 2d) in hyperbolic space.
	//	Spherical spaces are drawn whole anyway.  Never draw deeper than the tiling was built.
	theDepth = md->itsHorizonRadius;

	if (md->itsAutoDepthFlag
	 && md->itsFieldOfView < DEFAULT_FIELD_OF_VIEW
	 && theDepth > 0.0
	 && theDepth < md->itsMaxHorizonRadius)
	{
		//	(Modified November 2026, version 5:  AutomaticDepth() does the work,
		//	so that the automatic deep build uses the same rule.)
		theDepth = AutomaticDepth(md->itsSpaceType, theDepth, md->itsFieldOfView);

		if (theDepth > md->itsMaxHorizonRadius)
			theDepth = md->itsMaxHorizonRadius;
	}

	return theDepth;
}

double AutomaticDepth(
	SpaceType	aSpaceType,
	double		aDepth,			//	the depth of the 90° view
	double		aFieldOfView)	//	in degrees
{
	//	Added November 2026 (version 5), from version 3's EffectiveHorizonRadius():
	//	the depth at which the cone of view of aFieldOfView holds about as many tiles
	//	as the 90° view holds at aDepth, without any limit from the tiling.
	double	theDepth,
			theRatio,
			theTarget,
			theLow,
			theHigh,
			theMiddle;
	int		i;

	theDepth = aDepth;
	if ( ! (aFieldOfView < DEFAULT_FIELD_OF_VIEW && aDepth > 0.0) )
		return theDepth;

	theRatio = ViewSolidAngle(1.0) / ViewSolidAngle(FieldOfViewZoomFactor(aFieldOfView));

	switch (aSpaceType)
	{
		case SpaceFlat:
			theDepth *= cbrt(theRatio);
			break;

		case SpaceHyperbolic:
			theTarget	= theRatio * HyperbolicBallVolume(theDepth);
			theLow		= theDepth;
			theHigh		= theDepth;
			for (i = 0; i < 64 && HyperbolicBallVolume(theHigh) < theTarget; i++)
				theHigh += 1.0;
			for (i = 0; i < 48; i++)	//	bisection
			{
				theMiddle = 0.5 * (theLow + theHigh);
				if (HyperbolicBallVolume(theMiddle) < theTarget)
					theLow = theMiddle;
				else
					theHigh = theMiddle;
			}
			theDepth = 0.5 * (theLow + theHigh);
			break;

		default:
			break;
	}

	return theDepth;
}

#ifdef HANTZSCHE_WENDT_AXES
void SetShowHantzscheWendtAxes(
	ModelData	*md,
	bool		aShowHantzscheWendtAxesChoice)
{
	md->itsShowHantzscheWendtAxes = aShowHantzscheWendtAxesChoice;
	md->itsChangeCount++;
}
#endif


//	Added November 2026 (version 5):  the galaxy cluster.
//
//	The cluster's brightest galaxy, an elliptical, sits at the center, with
//	CLUSTER_NUM_ELLIPTICALS more ellipticals and CLUSTER_NUM_SPIRALS spirals around it
//	and a faint glow of intracluster light.  Lengths are in units of the cluster's
//	radius r_t.  The galaxies' centers have the space density whose projection is
//	King's (1962) surface density
//
//		Σ(R)  ∝  [ (1 + R²/r_c²)^(-1/2) - (1 + r_t²/r_c²)^(-1/2) ]²		(R < r_t),
//
//	which by Abel inversion is
//
//		ρ(r)  ∝  [ arccos(z)/z - √(1 - z²) ] / z²,		z² = (1 + r²/r_c²) / (1 + r_t²/r_c²),
//
//	with core radius r_c = 0.2 r_t for the ellipticals and 0.5 r_t for the spirals,
//	which in rich clusters lie farther out.  Luminosities follow Schechter's (1976) law,
//	φ(L) ∝ (L/L*)^α exp(-L/L*) with α = -1.25, above 0.1 L*, and the brightest galaxy
//	has L = 9 L*.  The ellipticals' glows all have the same central brightness and
//	radii proportional to √L, so that an elliptical's total light is proportional to L.
//	A spiral, Weeks' galaxy image on a square, has the same half-light radius and
//	(seen face-on) the same total light as an elliptical of the same luminosity.
//	Each galaxy keeps a distance of at least CLUSTER_SEPARATION times the sum of
//	the radii from the larger galaxies, which are placed first.
//
//	Moderately distant images show only the brightest galaxies, with the light of
//	the others added to the intracluster light (itsNearLightColor), and distant images,
//	too small to show the galaxies, use itsDistantImage, a single glow with the
//	cluster's total light and the ellipticals' distribution (King's profile with r_c = 0.2),
//	the spirals' light averaged over the directions they are seen from.

#define CLUSTER_CORE_ELLIPTICALS	0.2
#define CLUSTER_CORE_SPIRALS		0.5
#define CLUSTER_SCHECHTER_ALPHA		(-1.25)
#define CLUSTER_MIN_LUMINOSITY		0.1
#define CLUSTER_MAX_LUMINOSITY		10.0	//	exp(-10) leaves out a negligible fraction
#define CLUSTER_BRIGHTEST			9.0		//	the brightest galaxy's luminosity
#define CLUSTER_GALAXY_RADIUS		0.09	//	the radius of an L* elliptical's glow
#define CLUSTER_SPIRAL_SIZE			0.452	//	a spiral's half-side over the radius of an elliptical of the same luminosity:
											//		the glow's half-light radius is 0.238 times its radius,
											//		galaxy.png's 0.527 times its half-side
#define CLUSTER_BRIGHTNESS			0.80	//	the ellipticals' central brightness
#define CLUSTER_ELLIPTICAL_COLOR	{1.00, 0.72, 0.45}		//	as the elliptical galaxy
#define CLUSTER_LIGHT_RADIUS		0.75
#define CLUSTER_LIGHT_COLOR			{0.060, 0.047, 0.033}
#define CLUSTER_SEPARATION			0.2
#define CLUSTER_MAX_TRIES			1000
#define CLUSTER_DISTANT_RADIUS		1.0
#define CLUSTER_SPIRAL_IMAGE_LIGHT	{0.3348, 0.2754, 0.2742}	//	mean premultiplied linear color of galaxy.png
#define CLUSTER_MEAN_FORESHORTENING	0.5		//	a square's mean projected area, over all directions, per unit area

static double KingSpaceDensityTimesR2(
	double	r,			//	0 ≤ r ≤ 1
	double	aCore)		//	core radius
{
	double	z2,
			z;

	z2 = (1.0 + r*r/(aCore*aCore)) / (1.0 + 1.0/(aCore*aCore));
	if (z2 >= 1.0)
		return 0.0;
	z = sqrt(z2);

	return (acos(z)/z - sqrt(1.0 - z2)) / z2 * r * r;
}

static double MaxKingSpaceDensityTimesR2(
	double	aCore)
{
	double			theMax,
					f;
	unsigned int	i;

	theMax = 0.0;
	for (i = 1; i <= 1000; i++)
	{
		f = KingSpaceDensityTimesR2(i / 1000.0, aCore);
		if (f > theMax)
			theMax = f;
	}

	return 1.01 * theMax;	//	a little room for the maximum between grid points
}

static double ClusterLuminosity(
	uint64_t	*aState)
{
	//	Schechter's law between CLUSTER_MIN_LUMINOSITY and CLUSTER_MAX_LUMINOSITY:
	//	the power law L^α by inversion, then the factor exp(-L) by rejection.
	double	a1,
			lo,
			hi,
			L;

	a1 = CLUSTER_SCHECHTER_ALPHA + 1.0;
	lo = pow(CLUSTER_MIN_LUMINOSITY, a1);
	hi = pow(CLUSTER_MAX_LUMINOSITY, a1);
	do
	{
		L = pow(lo + RandomFraction(aState) * (hi - lo), 1.0 / a1);
	} while (RandomFraction(aState) >= exp(CLUSTER_MIN_LUMINOSITY - L));

	return L;
}

static void RandomDirection(
	uint64_t	*aState,
	double		aDirection[3])
{
	double	z,
			phi,
			s;

	z	= 2.0 * RandomFraction(aState) - 1.0;
	phi	= 2.0 * PI * RandomFraction(aState);
	s	= sqrt(fmax(0.0, 1.0 - z*z));
	aDirection[0] = s * cos(phi);
	aDirection[1] = s * sin(phi);
	aDirection[2] = z;
}

static void SortDecreasing(
	double			*someValues,
	unsigned int	aCount)
{
	unsigned int	i,
					j;
	double			theValue;

	for (i = 1; i < aCount; i++)
	{
		theValue = someValues[i];
		for (j = i; j > 0 && someValues[j-1] < theValue; j--)
			someValues[j] = someValues[j-1];
		someValues[j] = theValue;
	}
}

bool ClusterMemberIsNear(
	unsigned int	anIndex)	//	in GalaxyCluster's itsMembers[]
{
	//	Is the member shown in moderately distant images?  The light, the brightest
	//	galaxy, and the CLUSTER_NEAR_ELLIPTICALS and CLUSTER_NEAR_SPIRALS brightest
	//	of the other ellipticals and the spirals.
	if (anIndex < 2 + CLUSTER_NUM_ELLIPTICALS)
		return anIndex < 2 + CLUSTER_NEAR_ELLIPTICALS;
	else
		return anIndex < 2 + CLUSTER_NUM_ELLIPTICALS + CLUSTER_NEAR_SPIRALS;
}

void MakeGalaxyCluster(
	GalaxyCluster	*aCluster,
	uint64_t		aSeed)
{
	static const double	theEllipticalColor[3]	= CLUSTER_ELLIPTICAL_COLOR,
						theLightColor[3]		= CLUSTER_LIGHT_COLOR,
						theSpiralLight[3]		= CLUSTER_SPIRAL_IMAGE_LIGHT;
	uint64_t			theState;
	double				theMaxDensity[2],
						theLuminosities[CLUSTER_MAX_MEMBERS],
						theDirection[3],
						theNormal[3],
						theHelper[3],
						theAxis[2][3],
						r,
						d,
						theDot,
						theNorm,
						theSpin,
						theGlowLight,
						theSpiralFactor,
						theLight,
						e,
						theTotal[3],
						theLeftOut[3];
	unsigned int		theNumMembers,
						theOrder[CLUSTER_MAX_MEMBERS],
						i,
						j,
						k,
						c,
						theTry;
	ClusterMember		*m,
						*n;
	bool				theFitFlag;

	theState		= aSeed;
	theNumMembers	= CLUSTER_MAX_MEMBERS;

	//	The glow (see EllipticalGalaxyGlow() in the GPU functions) integrates over the disk
	//	of radius ρ to ρ² K with
	//
	//		K = (π/25) [ln 26 - 4e(√26 - 1) + 25e²] / (1 - e)²,	e = 1/√26,
	//
	//	while a spiral's square of side 2ρ gives (2ρ)² times the mean of its image.
	//	Equal light, measured by the luminance Y (linear sRGB), sets the spirals' factor.
	e				= 1.0 / sqrt(26.0);
	theGlowLight	= (PI / 25.0) * (log(26.0) - 4.0 * e * (sqrt(26.0) - 1.0) + 25.0 * e * e) / ((1.0 - e) * (1.0 - e));
	theSpiralFactor	= CLUSTER_BRIGHTNESS
					* (0.2126 * theEllipticalColor[0] + 0.7152 * theEllipticalColor[1] + 0.0722 * theEllipticalColor[2])
					* theGlowLight
					/ (4.0 * CLUSTER_SPIRAL_SIZE * CLUSTER_SPIRAL_SIZE
						* (0.2126 * theSpiralLight[0] + 0.7152 * theSpiralLight[1] + 0.0722 * theSpiralLight[2]));
	theMaxDensity[0] = MaxKingSpaceDensityTimesR2(CLUSTER_CORE_ELLIPTICALS);
	theMaxDensity[1] = MaxKingSpaceDensityTimesR2(CLUSTER_CORE_SPIRALS);

	//	Luminosities, each group by decreasing luminosity.
	for (i = 0; i < CLUSTER_NUM_ELLIPTICALS + CLUSTER_NUM_SPIRALS; i++)
		theLuminosities[i] = ClusterLuminosity(&theState);
	SortDecreasing(&theLuminosities[0], CLUSTER_NUM_ELLIPTICALS);
	SortDecreasing(&theLuminosities[CLUSTER_NUM_ELLIPTICALS], CLUSTER_NUM_SPIRALS);

	for (i = 0; i < theNumMembers; i++)
	{
		m = &aCluster->itsMembers[i];
		memset(m, 0, sizeof(ClusterMember));

		if (i == 0)		//	the intracluster light
		{
			m->itsType			= ClusterLight;
			m->itsRadius		= CLUSTER_LIGHT_RADIUS;
			m->itsLuminosity	= 0.0;
			for (c = 0; c < 3; c++)
				m->itsColor[c] = theLightColor[c];
		}
		else
		if (i <= 1 + CLUSTER_NUM_ELLIPTICALS)	//	the ellipticals, starting with the brightest
		{
			m->itsType			= ClusterElliptical;
			m->itsLuminosity	= (i == 1 ? CLUSTER_BRIGHTEST : theLuminosities[i - 2]);
			m->itsRadius		= CLUSTER_GALAXY_RADIUS * sqrt(m->itsLuminosity);
			for (c = 0; c < 3; c++)
				m->itsColor[c] = CLUSTER_BRIGHTNESS * theEllipticalColor[c];
		}
		else	//	the spirals
		{
			m->itsType			= ClusterSpiral;
			m->itsLuminosity	= theLuminosities[i - 2];
			m->itsRadius		= CLUSTER_SPIRAL_SIZE * CLUSTER_GALAXY_RADIUS * sqrt(m->itsLuminosity);
			for (c = 0; c < 3; c++)
				m->itsColor[c] = theSpiralFactor;
		}
	}

	//	Positions, the larger galaxies first.  The light and the brightest galaxy
	//	stay at the center.
	for (i = 0; i < theNumMembers; i++)
		theOrder[i] = i;
	for (i = 3; i < theNumMembers; i++)		//	insertion sort of theOrder[2...] by decreasing radius
	{
		k = theOrder[i];
		for (j = i; j > 2 && aCluster->itsMembers[theOrder[j-1]].itsRadius < aCluster->itsMembers[k].itsRadius; j--)
			theOrder[j] = theOrder[j-1];
		theOrder[j] = k;
	}
	for (i = 2; i < theNumMembers; i++)
	{
		m = &aCluster->itsMembers[theOrder[i]];
		for (theTry = 0; theTry < CLUSTER_MAX_TRIES; theTry++)
		{
			k = (m->itsType == ClusterSpiral ? 1 : 0);
			do
			{
				r = RandomFraction(&theState);
			} while (RandomFraction(&theState) * theMaxDensity[k]
					>= KingSpaceDensityTimesR2(r, k == 1 ? CLUSTER_CORE_SPIRALS : CLUSTER_CORE_ELLIPTICALS));
			RandomDirection(&theState, theDirection);
			for (c = 0; c < 3; c++)
				m->itsCenter[c] = r * theDirection[c];

			theFitFlag = true;
			for (j = 1; j < i && theFitFlag; j++)	//	the galaxies placed so far, not the light
			{
				n = &aCluster->itsMembers[theOrder[j]];
				d = sqrt( (m->itsCenter[0] - n->itsCenter[0]) * (m->itsCenter[0] - n->itsCenter[0])
						+ (m->itsCenter[1] - n->itsCenter[1]) * (m->itsCenter[1] - n->itsCenter[1])
						+ (m->itsCenter[2] - n->itsCenter[2]) * (m->itsCenter[2] - n->itsCenter[2]));
				if (d < CLUSTER_SEPARATION * (m->itsRadius + n->itsRadius))
					theFitFlag = false;
			}
			if (theFitFlag)
				break;
		}

		//	A spiral's square, at a random inclination.
		if (m->itsType == ClusterSpiral)
		{
			RandomDirection(&theState, theNormal);
			for (c = 0; c < 3; c++)
				theHelper[c] = 0.0;
			k = (fabs(theNormal[0]) <= fabs(theNormal[1]) && fabs(theNormal[0]) <= fabs(theNormal[2])) ? 0 :
				(fabs(theNormal[1]) <= fabs(theNormal[2]) ? 1 : 2);
			theHelper[k] = 1.0;
			theDot = theHelper[0]*theNormal[0] + theHelper[1]*theNormal[1] + theHelper[2]*theNormal[2];
			for (c = 0; c < 3; c++)
				theAxis[0][c] = theHelper[c] - theDot * theNormal[c];
			theNorm = sqrt(theAxis[0][0]*theAxis[0][0] + theAxis[0][1]*theAxis[0][1] + theAxis[0][2]*theAxis[0][2]);
			for (c = 0; c < 3; c++)
				theAxis[0][c] /= theNorm;
			theAxis[1][0] = theNormal[1]*theAxis[0][2] - theNormal[2]*theAxis[0][1];
			theAxis[1][1] = theNormal[2]*theAxis[0][0] - theNormal[0]*theAxis[0][2];
			theAxis[1][2] = theNormal[0]*theAxis[0][1] - theNormal[1]*theAxis[0][0];
			theSpin = 2.0 * PI * RandomFraction(&theState);
			for (c = 0; c < 3; c++)
			{
				m->itsAxes[0][c] =  cos(theSpin) * theAxis[0][c] + sin(theSpin) * theAxis[1][c];
				m->itsAxes[1][c] = -sin(theSpin) * theAxis[0][c] + cos(theSpin) * theAxis[1][c];
			}
		}
	}
	aCluster->itsNumMembers = theNumMembers;

	//	The light of the moderately distant images' intracluster glow, and of the distant
	//	image, with the spirals' light averaged over the directions they are seen from.
	for (c = 0; c < 3; c++)
	{
		theTotal[c]		= 0.0;
		theLeftOut[c]	= 0.0;
	}
	for (i = 0; i < theNumMembers; i++)
	{
		m = &aCluster->itsMembers[i];
		for (c = 0; c < 3; c++)
		{
			theLight = m->itsColor[c] * m->itsRadius * m->itsRadius
					 * (m->itsType == ClusterSpiral ? CLUSTER_MEAN_FORESHORTENING * 4.0 * theSpiralLight[c] : theGlowLight);
			theTotal[c] += theLight;
			if ( ! ClusterMemberIsNear(i) )
				theLeftOut[c] += theLight;
		}
	}
	for (c = 0; c < 3; c++)
		aCluster->itsNearLightColor[c] = aCluster->itsMembers[0].itsColor[c]
			+ theLeftOut[c] / (theGlowLight * CLUSTER_LIGHT_RADIUS * CLUSTER_LIGHT_RADIUS);
	m = &aCluster->itsDistantImage;
	memset(m, 0, sizeof(ClusterMember));
	m->itsType		= ClusterElliptical;
	m->itsRadius	= CLUSTER_DISTANT_RADIUS;
	for (c = 0; c < 3; c++)
		m->itsColor[c] = theTotal[c] / (theGlowLight * CLUSTER_DISTANT_RADIUS * CLUSTER_DISTANT_RADIUS);
	for (i = 1; i < theNumMembers; i++)
		m->itsLuminosity += aCluster->itsMembers[i].itsLuminosity;
}
