//	A stand-in for Apple's <simd/simd.h> for the GPU tests:  in the Metal shading language
//	the simd matrix type is float4x4 itself.
#ifndef GPU_TEST_SIMD_H
#define GPU_TEST_SIMD_H
#include "metal_shim.h"
typedef float4x4	simd_float4x4;
typedef float4		simd_float4;
#endif
