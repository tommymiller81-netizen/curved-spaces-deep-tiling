//	CurvedSpacesInit.c
//
//	Initializes the ModelData.
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling (see "Read Me - Deep Tiling.txt").

#include "CurvedSpaces-Common.h"
#include "GeometryGamesLocalization.h"
#include <string.h>	//	added December 2026 (version 6.3.12), for memset()


const Char16 *GetLanguageFileBaseName(void)
{
	return u"CurvedSpaces";
}

unsigned int SizeOfModelData(void)
{
	return sizeof(ModelData);
}

void SetUpModelData(ModelData *md)
{
	md->itsChangeCount			= 0;

	md->itsSpaceType			= SpaceNone;
	md->itsDrawBackHemisphere	= false;
	md->itsThreeSphereFlag		= false;
	md->itsHorizonRadius		= 0.0;	//	LoadGenerators() will set the horizon radius.
	MatrixIdentity(&md->itsUserBodyPlacement);
	md->itsUserSpeed			= 0.0;	//	LoadGenerators() will set the speed.
	md->itsPrePauseUserSpeed	= 0.0;
	md->itsMotionHeldFlag		= false;	//	added January 2027 (version 6.3.17)
	md->itsStartingPlacementFlag	= false;	//	version 6
	MatrixIdentity(&md->itsStartingPlacement);

#ifdef CENTERPIECE_DISPLACEMENT
	MatrixIdentity(&md->itsCenterpiecePlacement);
#endif

	md->itsDirichletDomain		= NULL;
	md->itsHoneycomb			= NULL;

	//	Added November 2026 for deep hyperbolic tiling.
	md->itsMaxHorizonRadius			= 0.0;
	md->itsDepthTrim				= 0.0;	//	version 6.0.1:  follow the limit
	md->itsDefaultHorizonRadius		= 0.0;	//	version 6.0.1:  LoadGenerators() sets it
	md->itsRequestedHorizonRadius	= 0.0;
	md->itsRequestedBuildRadius		= 0.0;
	md->itsCenterpieceScale			= 1.0;
	md->itsObjectLocation			= ObjectsAtCellCenters;
	md->itsShowWalls				= true;
	md->itsVolumeEstimate			= 0.0;
	md->itsNumFaceCenters			= 0;
	md->itsNumVertexClasses			= 0;
	md->itsVertexStabilizerCenters	= NULL;
	md->itsVertexOwnership			= NULL;
	md->itsNumVertexObjectsDrawn	= 0;
	md->itsVertexObjectsCapped		= false;
	md->itsNumDeSitterObjectsDrawn	= 0;	//	version 6.3.2
	md->itsDeSitterCappedRows		= 0;
	memset(&md->itsDenseCut, 0, sizeof(md->itsDenseCut));				//	version 6.3.12:  no cut yet
	memset(&md->itsDenseDepthMemo, 0, sizeof(md->itsDenseDepthMemo));	//		and no depth worked out

	//	Added November 2026 (version 3).
	md->itsFogLength				= DEFAULT_FOG_LENGTH;
	md->itsDimmingFlag				= false;
	md->itsDimmingReference			= DEFAULT_DIMMING_REFERENCE;	//	version 6
	md->itsRedshiftRange			= DEFAULT_REDSHIFT_RANGE;
	md->itsBrightness				= 1.0;
	md->itsLightBackgroundFlag		= false;
	md->itsRedshiftColoring			= RedshiftColoringNone;
	md->itsDistanceLaw				= DistanceLawByGeometry;	//	version 6.1.1
	md->itsBlackBeyondRange			= false;	//	version 6.2
	md->itsDeSitterRedshiftLimit	= false;	//	version 6.3.2
	md->itsDeSitterView				= false;	//	version 6.2
	md->itsDepthCuesAvailable		= true;	//	the renderer clears it if it must use the version 2.1 GPU functions
	md->itsVertexFigureScale		= 1.0;
	md->itsVertexFigureScaleLimit	= MAX_VERTEX_FIGURE_SCALE;
	md->itsFieldOfView				= DEFAULT_FIELD_OF_VIEW;
	md->itsAutoDepthFlag			= false;
	md->itsTelescopeFlag			= false;
	md->itsTelescopeDepth			= 0.0;
	md->itsTelescopeHalfAngle		= 0.0;
	md->itsTelescopeAxis			= (Vector){{0.0, 0.0, 1.0, 0.0}};
	md->itsTelescopeNumTiles		= 0;
	md->itsAutoDeepenFlag			= true;		//	added November 2026 (version 5)
	md->itsHornInstalled			= false;
	md->itsFullHoneycomb			= NULL;
	md->itsFullVertexOwnership		= NULL;
	md->itsSpaceGeneration			= 0;
	md->itsViewWidthPx				= 0.0;
	md->itsViewHeightPx				= 0.0;
	MatrixIdentity(&md->itsHornPlacement);
	md->itsFullBuildRadius			= 0.0;
	md->itsTilesPerUnitVolume		= 0.0;

#if defined(START_STILL)
	md->itsAperture				= 0.00;
	md->itsCenterpieceType		= CenterpieceEarth;
#elif defined(CENTERPIECE_DISPLACEMENT)
	md->itsAperture				= 0.00;
	md->itsCenterpieceType		= CenterpieceEarth;
#elif defined(START_OUTSIDE)
	md->itsAperture				= 0.00;
	md->itsCenterpieceType		= CenterpieceGalaxy;
#elif defined(NON_EUCLIDEAN_BILLIARDS)
	md->itsAperture				= 0.875;
	md->itsCenterpieceType		= CenterpieceNone;
#elif defined(CLIFFORD_FLOWS_FOR_TALKS)
	md->itsAperture				= 0.9375;
	md->itsCenterpieceType		= CenterpieceNone;
#elif defined(HIGH_RESOLUTION_SCREENSHOT)
	md->itsAperture				= 0.875;
#ifdef SCREENSHOT_FOR_GEOMETRY_GAMES_CURVED_SPACES_PAGE
	md->itsCenterpieceType		= CenterpieceGalaxy;
#else
	md->itsCenterpieceType		= CenterpieceNone;
#endif	//	SCREENSHOT_FOR_GEOMETRY_GAMES_CURVED_SPACES_PAGE
#elif defined(SHAPE_OF_SPACE_CH_7)
	md->itsAperture				= 1.000;
	md->itsCenterpieceType		= CenterpieceCube;
#elif defined(SHAPE_OF_SPACE_CH_15)
	md->itsAperture				= 0.954;
	md->itsCenterpieceType		= CenterpieceNone;
#elif (SHAPE_OF_SPACE_CH_16 == 3)	//	Fig 16.3
	md->itsAperture				= 0.875;
	md->itsCenterpieceType		= CenterpieceEarth;
#elif (SHAPE_OF_SPACE_CH_16 == 6)	//	Fig 16.6
	md->itsAperture				= 0.954;
	md->itsCenterpieceType		= CenterpieceGalaxy;
#else
	md->itsAperture				= 0.25;
	md->itsCenterpieceType		= CenterpieceEarth;
#endif

	//	Added November 2026 (version 5):  the settings of each kind of object,
	//	from the single centerpiece chosen above.
	SetUpObjectSettings(md);
	SetUpTileFillSettings(md);	//	added December 2026 (version 6.1):  every tile filled

	md->itsDirichletWallsMeshNeedsRefresh	= true;	//	no mesh is present at launch
	md->itsVertexFigureMeshNeedsReplacement	= true;	//	no mesh is present at launch

#if (SHAPE_OF_SPACE_CH_16 == 3)
	md->itsRotationAngle		= 0.5 * PI;	//	Let the most visible Earth show something other than just the Pacific.
											//	Note that because EARTH_SPEED is 2.0, setting itsRotationAngle to π/2
											//	sets the effective Earth rotation to π.
#else
	md->itsRotationAngle		= 0.0;
#endif

#if    defined(START_STILL)					\
	|| defined(CENTERPIECE_DISPLACEMENT)	\
	|| defined(START_OUTSIDE)				\
	|| defined(NON_EUCLIDEAN_BILLIARDS)		\
	|| defined(HANTZSCHE_WENDT_AXES)		\
	|| defined(CLIFFORD_FLOWS_FOR_TALKS)	\
	|| defined(HIGH_RESOLUTION_SCREENSHOT)	\
	|| defined(SHAPE_OF_SPACE_CH_7)			\
	|| defined(SHAPE_OF_SPACE_CH_15)		\
	|| defined(SHAPE_OF_SPACE_CH_16)
	md->itsShowObserver			= false;
#else
	md->itsShowObserver			= true;
#endif

#ifdef CENTERPIECE_DISPLACEMENT
	md->itsShowColorCoding		= true;
#else
	md->itsShowColorCoding		= false;
#endif

	md->itsCliffordMode			= CliffordNone;
#ifdef CLIFFORD_FLOWS_FOR_TALKS
	md->itsCliffordFlowXYEnabled = false;
	md->itsCliffordFlowZWEnabled = false;
#endif
	md->itsShowVertexFigures	= false;
	md->itsRightAngleMarksFlag	= false;	//	version 6.0.1:  Weeks' vertex figures (on for the Space tab's spaces)
	md->itsLegendFlag			= false;	//	version 6.0.1:  no legend (on for the Space tab's spaces)
	md->itsLegendItems			= DEFAULT_LEGEND_ITEMS;
	md->itsLegendSpaceName[0]	= 0;
	md->itsLegendObjects[0]		= 0;
	md->itsProgramVersion[0]		= 0;
	md->itsInsideFadeFlag		= true;		//	version 6.3.10:  objects you are inside fade
	md->itsWireframeFlag		= false;	//	version 6.3.10:  surfaces, not wireframes
	md->itsDenseBudget			= DEFAULT_DENSE_BUDGET;	//	version 6.3.12:  objects of the dense rows in a frame
	SetUpSyntheticSettings(&md->itsSynthetic);			//	version 6.3.13:  the synthetic deep field, off
	md->itsSyntheticModel		= NULL;
	memset(&md->itsSyntheticReport, 0, sizeof(md->itsSyntheticReport));
#if (defined(HIGH_RESOLUTION_SCREENSHOT)	\
  || defined(SHAPE_OF_SPACE_CH_15)			\
  || (SHAPE_OF_SPACE_CH_16 == 3))
	md->itsFogFlag				= false;
#else
	md->itsFogFlag				= true;
#endif

#ifdef START_OUTSIDE
	md->itsViewpoint			= ViewpointExtrinsic;
	md->itsViewpointTransition	= 1.0;
	md->itsExtrinsicRotation	= 0.0;
#endif

#ifdef HANTZSCHE_WENDT_AXES
	md->itsHantzscheWendtSpaceIsLoaded	= false;
	md->itsShowHantzscheWendtAxes		= false;
#endif
}

void ShutDownModelData(ModelData *md)
{
	//	Free any allocated memory.
	//	Leave other information untouched.
	RestoreFullTiling(md);	//	added November 2026 (version 5):  frees the horn, so that the full tiling gets freed below
	FreeDirichletDomain(&md->itsDirichletDomain);
	FreeHoneycomb(&md->itsHoneycomb);
	ClearVertexClasses(md);	//	added November 2026
	FreeSyntheticModel(md);	//	added December 2026 (version 6.3.13)
}
