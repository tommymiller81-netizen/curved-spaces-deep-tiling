//	gpu_bridge.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See gpu_bridge.h.
#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include "GeometryGamesUtilities-SIMD.h"
#include "gpu_bridge.h"
#include <stdlib.h>
#include <string.h>
#include <math.h>

extern ModelData *LoadSpace(const char *aPath, double aBuildRadius);

static ModelData	*gModel = NULL;

#define BRIDGE_MAX_OBJECTS	65536

static void ToGPU(const double aMatrix[4][4], float aGPUMatrix[16])
{
	simd_float4x4	theMatrix;

	theMatrix = ConvertMatrix44ToSIMD(aMatrix);
	memcpy(aGPUMatrix, &theMatrix, 16 * sizeof(float));
}

int BridgeOpen(const char *aPath, double aBuildRadius)
{
	ModelData		*md;
	unsigned int	s;

	md = LoadSpace(aPath, aBuildRadius);
	if (md == NULL || md->itsHoneycomb == NULL || md->itsDirichletDomain == NULL)
		return 1;

	//	every row shown, each tile with points of its own, and variety
	SetObjectShown(md, ObjectSlotCenter, true);
	SetObjectShown(md, ObjectSlotFace, true);
	SetObjectShown(md, ObjectSlotVertex, true);
	SetNumSeveralKinds(md, MAX_SEVERAL_KINDS);
	for (s = ObjectSlotSeveral; s < NUM_OBJECT_SLOTS; s++)
	{
		SetObjectShown(md, (ObjectSlot) s, true);
		SetObjectCount(md, (ObjectSlot) s, 9);
	}
	SetObjectDifferentPerTile(md, ObjectSlotSeveral, true);
	for (s = 0; s < NUM_OBJECT_SLOTS; s++)
	{
		SetRowOrientation(md, (ObjectSlot) s, OrientationRandom);
		SetRowSize(md, (ObjectSlot) s, SizeRandom, 0.3, 0.0);
	}
	RefreshAllScatterPoints(md);
	RefreshAllVariety(md);

	gModel = md;

	return 0;
}

int BridgeCollect(
	int					aSlot,
	unsigned long long	aSeed,
	double				aReachFraction,
	int					aMirror,
	BridgeObject		*someObjects,
	int					aMaxNumObjects)
{
	static DeSitterObject	theObjects[BRIDGE_MAX_OBJECTS];
	ModelData		*md = gModel;
	uint64_t		theState = aSeed;
	Matrix			theRotation,
					theTranslation,
					thePlacement,
					theView;
	double			theReach;
	unsigned int	theNum,
					i;
	bool			theCapped;

	if (md == NULL)
		return 0;

	theReach = aReachFraction * DirichletDomainOutradius(md->itsDirichletDomain);
	MatrixRotation(&theRotation, 6.0 * RandomFraction(&theState) - 3.0, 6.0 * RandomFraction(&theState) - 3.0, 6.0 * RandomFraction(&theState) - 3.0);
	MatrixTranslation(&theTranslation, md->itsSpaceType,
		theReach * (2.0 * RandomFraction(&theState) - 1.0), theReach * (2.0 * RandomFraction(&theState) - 1.0), theReach * (2.0 * RandomFraction(&theState) - 1.0));
	MatrixProduct(&theRotation, &theTranslation, &thePlacement);
	StayInDirichletDomain(md->itsDirichletDomain, &thePlacement);
	md->itsUserBodyPlacement = thePlacement;
	MatrixGeometricInverse(&md->itsUserBodyPlacement, &theView);
	if (aMirror)
		theView.itsParity = (theView.itsParity == ImagePositive ? ImageNegative : ImagePositive);

	theNum = CollectDeSitterObjects(md, (ObjectSlot) aSlot, SlotDrawLocation(md, (ObjectSlot) aSlot, true), &theView,
				0.0, 0.0, 1.0, 0.0, theObjects, BRIDGE_MAX_OBJECTS, &theCapped);
	if (theNum > (unsigned int) aMaxNumObjects)
		theNum = (unsigned int) aMaxNumObjects;

	for (i = 0; i < theNum; i++)
	{
		memcpy(someObjects[i].optical, theObjects[i].itsMatrix.m, sizeof(someObjects[i].optical));
		someObjects[i].plain		= (theObjects[i].itsMatrix.itsParity == ImagePositive);
		someObjects[i].coshDistance	= theObjects[i].itsCoshDistance;
		someObjects[i].entry		= theObjects[i].itsEntry;
		DeSitterProperPlacement(&theObjects[i].itsMatrix, someObjects[i].proper);
		ToGPU(someObjects[i].proper, someObjects[i].properGPU);
		ToGPU(theObjects[i].itsMatrix.m, someObjects[i].opticalGPU);
	}

	return (int) theNum;
}

void BridgeProperPlacement(
	const double	anOptical[4][4],
	double			aProper[4][4],
	float			aProperGPU[16],
	float			anOpticalGPU[16])
{
	Matrix	theMatrix;

	memcpy(theMatrix.m, anOptical, sizeof(theMatrix.m));
	theMatrix.itsParity = ImagePositive;
	DeSitterProperPlacement(&theMatrix, aProper);
	ToGPU(aProper, aProperGPU);
	ToGPU(anOptical, anOpticalGPU);
}

void BridgeProjection(
	double	aWidth,
	double	aHeight,
	double	aZoomFactor,
	int		aSpaceType,
	double	aMatrix[4][4],
	float	aGPUMatrix[16])
{
	MakeProjectionMatrix(aWidth, aHeight, aZoomFactor, (SpaceType) aSpaceType, BoxFull, aMatrix);
	ToGPU(aMatrix, aGPUMatrix);
}

double BridgeRedshiftOfDistance(int aLaw, double aDistance)
{
	return RedshiftOfDistance((DistanceLaw) aLaw, aDistance);
}

double BridgeLuminosityDistance(int aLaw, double aDistance)
{
	return LuminosityDistance((DistanceLaw) aLaw, aDistance);
}

int BridgeUsesMetricBrightness(int aLaw)
{
	return DistanceLawUsesMetricBrightness((DistanceLaw) aLaw) ? 1 : 0;
}

double BridgeRedshiftColorParameter(double aRedshift, double aRedshiftRange)
{
	return RedshiftColorParameter(aRedshift, aRedshiftRange);
}

void BridgeRedshiftColorRGB(int aColoring, double t, double anRGB[3])
{
	RedshiftColorRGB((RedshiftColoring) aColoring, t, anRGB);
}

double BridgeRedshiftColorRamp(double t, int aBlackBeyondRange)
{
	return RedshiftColorRamp(t, aBlackBeyondRange != 0);
}

double BridgeRedshiftLightFactor(double t, int aBlackBeyondRange)
{
	return RedshiftLightFactor(t, aBlackBeyondRange != 0);
}

int BridgeLegend(
	int				aLaw,
	int				aBlackBeyondRange,
	double			aRedshiftRange,
	int				aDeSitterView,
	char			*aBuffer,
	unsigned int	aBufferSize)
{
	ModelData			*md = gModel;
	DistanceLaw			theOldLaw;
	bool				theOldBlack,
						theOldView;
	double				theOldRange;
	RedshiftColoring	theOldColoring;
	unsigned int		theOldItems;
	int					theLawInUse;

	if (aBuffer == NULL || aBufferSize == 0)
		return -1;
	aBuffer[0] = 0;
	if (md == NULL)
		return -1;

	theOldLaw		= md->itsDistanceLaw;
	theOldBlack		= md->itsBlackBeyondRange;
	theOldView		= md->itsDeSitterView;
	theOldRange		= md->itsRedshiftRange;
	theOldColoring	= md->itsRedshiftColoring;
	theOldItems		= md->itsLegendItems;

	SetDistanceLaw(md, (DistanceLaw) aLaw);
	SetBlackBeyondRange(md, aBlackBeyondRange != 0);
	SetDeSitterView(md, aDeSitterView != 0);
	SetRedshiftRange(md, aRedshiftRange);
	SetRedshiftColoring(md, RedshiftColoringRedBlue);
	SetLegendItems(md, LegendItemRedshift | LegendItemDistanceLaw);
	LegendText(md, 0, aBuffer, aBufferSize);
	theLawInUse = (int) EffectiveDistanceLaw(md);

	SetDistanceLaw(md, theOldLaw);
	SetBlackBeyondRange(md, theOldBlack);
	SetDeSitterView(md, theOldView);
	SetRedshiftRange(md, theOldRange);
	SetRedshiftColoring(md, theOldColoring);
	SetLegendItems(md, theOldItems);

	return theLawInUse;
}


//	Added December 2026 (version 6.3.1):  the reversed depth of a hyperbolic space.

int BridgeTelescopeTileViews(
	const char			*aPath,
	double				aBuildRadius,
	unsigned long long	aSeed,
	double				aConeDepth,
	double				aConeHalfAngle,	//	in radians
	double				(*someTileViews)[4][4],
	int					aMaxNumTiles)
{
	ModelData		*md;
	uint64_t		theState = aSeed;
	Matrix			theRotation,
					theTranslation,
					thePlacement,
					theView,
					theTileView;
	double			theReach;
	unsigned int	theNum,
					i;

	//	a fresh copy of the space, since the telescope build replaces its tiling
	if (gModel != NULL)
	{
		ShutDownModelData(gModel);	//	frees its tiling and the rest (CurvedSpacesInit.c)
		free(gModel);
		gModel = NULL;
	}
	if (BridgeOpen(aPath, aBuildRadius) != 0)
		return -1;
	md = gModel;

	//	the observer, as in BridgeCollect(), half way out to the outradius at most
	theReach = 0.5 * DirichletDomainOutradius(md->itsDirichletDomain);
	MatrixRotation(&theRotation, 6.0 * RandomFraction(&theState) - 3.0, 6.0 * RandomFraction(&theState) - 3.0, 6.0 * RandomFraction(&theState) - 3.0);
	MatrixTranslation(&theTranslation, md->itsSpaceType,
		theReach * (2.0 * RandomFraction(&theState) - 1.0), theReach * (2.0 * RandomFraction(&theState) - 1.0), theReach * (2.0 * RandomFraction(&theState) - 1.0));
	MatrixProduct(&theRotation, &theTranslation, &thePlacement);
	StayInDirichletDomain(md->itsDirichletDomain, &thePlacement);
	md->itsUserBodyPlacement = thePlacement;

	if (BuildTelescopeTiling(md, aConeDepth, aConeHalfAngle) != NULL)
		return -1;
	MatrixGeometricInverse(&md->itsUserBodyPlacement, &theView);

	theNum = md->itsHoneycomb->itsNumCells;
	if (theNum > (unsigned int) aMaxNumTiles)
		theNum = (unsigned int) aMaxNumTiles;
	for (i = 0; i < theNum; i++)
	{
		MatrixProduct(&md->itsHoneycomb->itsCells[i].itsMatrix, &theView, &theTileView);
		memcpy(someTileViews[i], theTileView.m, sizeof(someTileViews[i]));
	}

	return (int) theNum;
}

void BridgeTileViewToGPU(
	const double	aMatrix[4][4],
	int				aReversedDepthFlag,
	float			aGPUMatrix[16])
{
	simd_float4x4	theMatrix;

	theMatrix = ConvertTileViewMatrixToSIMD(aMatrix, aReversedDepthFlag != 0);
	memcpy(aGPUMatrix, &theMatrix, 16 * sizeof(float));
}

double BridgeReversedDepthFactor(void)
{
	return ReversedDepthFactor();
}

void BridgeDotFrameAndRadius(
	int				aKind,
	double			aScale,
	int				aSpaceType,
	const double	anOrientation[4][4],
	float			aDotFrame[9],
	float			*aDotRadius)
{
	static const CenterpieceType	theKinds[5] = {CenterpieceEarth, CenterpieceGalaxy, CenterpieceGyroscope,
													CenterpieceIrregularGalaxy, CenterpieceEllipticalGalaxy};

	DotFrameAndRadius(theKinds[aKind], aScale,
		(aSpaceType == 1 ? SpaceSpherical : aSpaceType == 2 ? SpaceFlat : SpaceHyperbolic),
		anOrientation, aDotFrame, aDotRadius);
}
