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

#ifdef __cplusplus
}
#endif
#endif
