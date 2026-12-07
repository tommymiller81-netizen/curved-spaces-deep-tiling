//	A small stand-in for Apple's <simd/simd.h>, for compiling the C core with clang on Linux.
//	It defines only what the program's C code uses.
#ifndef STUB_SIMD_H
#define STUB_SIMD_H
typedef __attribute__((__ext_vector_type__(2))) float	simd_float2;
typedef __attribute__((__ext_vector_type__(3))) float	simd_float3;
typedef __attribute__((__ext_vector_type__(4))) float	simd_float4;
typedef struct { simd_float3 columns[3]; }	simd_float3x3;
typedef struct { simd_float4 columns[4]; }	simd_float4x4;
typedef simd_float2		vector_float2;
typedef simd_float3		vector_float3;
typedef simd_float4		vector_float4;
typedef simd_float3x3	matrix_float3x3;
typedef simd_float4x4	matrix_float4x4;
static const simd_float3x3	matrix_identity_float3x3 = {{ {1.0f, 0.0f, 0.0f}, {0.0f, 1.0f, 0.0f}, {0.0f, 0.0f, 1.0f} }};
static const simd_float4x4	matrix_identity_float4x4 = {{ {1.0f, 0.0f, 0.0f, 0.0f}, {0.0f, 1.0f, 0.0f, 0.0f}, {0.0f, 0.0f, 1.0f, 0.0f}, {0.0f, 0.0f, 0.0f, 1.0f} }};

#endif
