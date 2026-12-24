//	gpu_bridge.h
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
//
//	What the GPU tests (C++) need from the program's C core, in plain C types.
#ifndef GPU_BRIDGE_H
#define GPU_BRIDGE_H
#ifdef __cplusplus
extern "C" {
#endif

typedef struct
{
	double		optical[4][4];	//	the object's instance matrix as CollectDeSitterObjects() gives it (acts on row vectors)
	int			plain;			//	1 if the matrix keeps the orientation, 0 if it reverses it
	double		coshDistance;
	unsigned	entry;
	double		proper[4][4];	//	DeSitterProperPlacement() of it
	float		properGPU[16];	//	then ConvertMatrix44ToSIMD(), as the renderer writes the instance's matrix
	float		opticalGPU[16];	//	ConvertMatrix44ToSIMD() of the optical matrix
} BridgeObject;

//	Load a space and show every row of objects.  Returns 0 if all went well.
int		BridgeOpen(const char *aPath, double aBuildRadius);

//	Put the observer at a random place in the central tile (aReachFraction of the outradius
//	from the basepoint at most, before the program brings the observer back into the tile),
//	and collect a row's objects, in every direction.  aSlot is an ObjectSlot.
int		BridgeCollect(int aSlot, unsigned long long aSeed, double aReachFraction, int aMirror,
			BridgeObject *someObjects, int aMaxNumObjects);

//	DeSitterProperPlacement() and ConvertMatrix44ToSIMD() for a matrix of the test's own.
void	BridgeProperPlacement(const double anOptical[4][4], double aProper[4][4], float aProperGPU[16], float anOpticalGPU[16]);

//	MakeProjectionMatrix() for the full clipping box.  aSpaceType:  1 spherical, 2 flat, 3 hyperbolic.
void	BridgeProjection(double aWidth, double aHeight, double aZoomFactor, int aSpaceType,
			double aMatrix[4][4], float aGPUMatrix[16]);

//	The light's C functions (CurvedSpacesOptions.c), which the panel, its color bar and the legend
//	use and which say what the GPU functions should do.  aLaw is a DistanceLaw
//	(0 by geometry, 1 de Sitter, 2 Hubble law, 3 none, 4 elliptical,
//	5 de Sitter with the metric's luminosity distance, 6 elliptical with it),
//	aColoring a RedshiftColoring (1 red/blue, 2 spectrum).
double	BridgeRedshiftOfDistance(int aLaw, double aDistance);
double	BridgeLuminosityDistance(int aLaw, double aDistance);
int		BridgeUsesMetricBrightness(int aLaw);
double	BridgeRedshiftColorParameter(double aRedshift, double aRedshiftRange);
void	BridgeRedshiftColorRGB(int aColoring, double t, double anRGB[3]);
double	BridgeRedshiftColorRamp(double t, int aBlackBeyondRange);
double	BridgeRedshiftLightFactor(double t, int aBlackBeyondRange);

//	The legend's lines for the redshift range and the distance law, in the space that
//	BridgeOpen() loaded, with the given law and settings.  Returns the law in use
//	(EffectiveDistanceLaw()).  The model's own settings come back as they were.
int		BridgeLegend(int aLaw, int aBlackBeyondRange, double aRedshiftRange, int aDeSitterView,
			char *aBuffer, unsigned int aBufferSize);

//	Added December 2026 (version 6.3.1):  the reversed depth of a hyperbolic space
//	(test-gpu-reversed-depth.cpp).
//
//	Load the space again, put the observer at a random place in the central tile, looking in
//	a random direction, build a telescope tiling down the line of sight as the program does
//	(BuildTelescopeTiling()), and give each of its tiles' matrices times the view matrix,
//	in double precision, as the renderer computes them (acting on row vectors).
//	Returns the number of tiles, or -1 if the tiling wasn't built.
int		BridgeTelescopeTileViews(const char *aPath, double aBuildRadius, unsigned long long aSeed,
			double aConeDepth, double aConeHalfAngle, double (*someTileViews)[4][4], int aMaxNumTiles);

//	ConvertTileViewMatrixToSIMD() and ReversedDepthFactor() (CurvedSpacesProjection.c).
void	BridgeTileViewToGPU(const double aMatrix[4][4], int aReversedDepthFlag, float aGPUMatrix[16]);
double	BridgeReversedDepthFactor(void);

//	Added December 2026 (version 6.3.9):  DotFrameAndRadius() (CurvedSpacesOptions.c), an object's own axes
//	and radius for its steady dot (test-gpu-dots.cpp).  aKind:  0 Earth, 1 Weeks' galaxy, 2 the gyroscope,
//	3 the irregular galaxy, 4 the elliptical galaxy;  aSpaceType as for BridgeProjection().
void	BridgeDotFrameAndRadius(int aKind, double aScale, int aSpaceType, const double anOrientation[4][4],
			float aDotFrame[9], float *aDotRadius);

#ifdef __cplusplus
}
#endif
#endif
