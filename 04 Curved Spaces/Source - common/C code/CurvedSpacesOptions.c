//	CurvedSpacesOptions.c
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling (see "Read Me - Deep Tiling.txt").

#include "CurvedSpaces-Common.h"
#include <math.h>	//	added November 2026 (version 3)


void SetCenterpiece(
	ModelData		*md,
	CenterpieceType	aCenterpieceChoice)
{
	md->itsCenterpieceType = aCenterpieceChoice;
	md->itsChangeCount++;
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
	md->itsObjectLocation = anObjectLocation;

	//	In an orbifold, decide which tile carries the object at each shared vertex.
	//	(For a manifold RefreshVertexOwnership() returns at once.)
	if (anObjectLocation == ObjectsAtVertices
	 && md->itsVertexOwnership == NULL)
	{
		RefreshVertexOwnership(md);
	}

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
	double	theDepth,
			theRatio,
			theTarget,
			theLow,
			theHigh,
			theMiddle;
	int		i;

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
		theRatio = ViewSolidAngle(1.0) / ViewSolidAngle(FieldOfViewZoomFactor(md->itsFieldOfView));

		switch (md->itsSpaceType)
		{
			case SpaceFlat:
				theDepth *= cbrt(theRatio);
				break;

			case SpaceHyperbolic:
				theTarget	= theRatio * HyperbolicBallVolume(theDepth);
				theLow		= theDepth;
				theHigh		= theDepth;
				for (i = 0; i < 64 && HyperbolicBallVolume(theHigh) < theTarget && theHigh < md->itsMaxHorizonRadius; i++)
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

		if (theDepth > md->itsMaxHorizonRadius)
			theDepth = md->itsMaxHorizonRadius;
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
