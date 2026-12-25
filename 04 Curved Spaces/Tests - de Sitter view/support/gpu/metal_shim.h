//	metal_shim.h
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).  See "Read Me - Tests.txt".
//
//	A stand-in for the Metal shading language's types and functions, so that clang++ can compile
//	CurvedSpacesGPUFunctions.metal for the CPU and the tests can run the program's real GPU code.
//	It covers what that file uses and no more.  Vectors are clang's extended vectors, as Metal's are,
//	so the swizzles (.xyz, .rgb, ...) and the arithmetic work as they do there, in single precision.
//	"half" is float here:  the tests check geometry, not rounding to 16 bits.
#ifndef METAL_SHIM_H
#define METAL_SHIM_H

#include <cmath>
#include <cstdint>

typedef unsigned int	uint;
typedef unsigned short	ushort;
typedef float			half;

typedef float			float2 __attribute__((ext_vector_type(2)));
typedef float			float3 __attribute__((ext_vector_type(3)));
typedef float			float4 __attribute__((ext_vector_type(4)));
typedef float2			half2;
typedef float3			half3;
typedef float4			half4;
typedef unsigned int	uint2  __attribute__((ext_vector_type(2)));

#define constant	const
#define device
#ifndef M_PI_F
#define M_PI_F		3.14159265358979323846f
#endif
#ifndef M_LN2_F
#define M_LN2_F		0.693147180559945309417f
#endif

//	constructors (the converter turns float4(...) into mk_float4(...), and so on)
static inline float2 mk_float2(float a)								{ float2 r = {a, a};		return r; }
static inline float2 mk_float2(float a, float b)					{ float2 r = {a, b};		return r; }
static inline float2 mk_float2(float2 a)							{ return a; }
static inline float3 mk_float3(float a)								{ float3 r = {a, a, a};		return r; }
static inline float3 mk_float3(float a, float b, float c)			{ float3 r = {a, b, c};		return r; }
static inline float3 mk_float3(float3 a)							{ return a; }
static inline float4 mk_float4(float a)								{ float4 r = {a, a, a, a};	return r; }
static inline float4 mk_float4(float a, float b, float c, float d)	{ float4 r = {a, b, c, d};	return r; }
static inline float4 mk_float4(float3 a, float d)					{ float4 r = {a.x, a.y, a.z, d};	return r; }
static inline float4 mk_float4(float2 a, float c, float d)			{ float4 r = {a.x, a.y, c, d};		return r; }
static inline float4 mk_float4(float4 a)							{ return a; }

//	scalar functions, in single precision
using std::sqrt;	using std::exp;		using std::log;
using std::sinh;	using std::cosh;	using std::tanh;	using std::acosh;
using std::sin;		using std::cos;		using std::tan;		using std::atan2;	using std::atan;
using std::floor;	//	version 6.3.9
using std::asinh;	using std::asin;	//	version 6.3.10
static inline float	rsqrt(float x)							{ return 1.0f / std::sqrt(x); }
static inline float	min(float a, float b)					{ return (b < a ? b : a); }
static inline float	max(float a, float b)					{ return (a < b ? b : a); }
static inline uint	min(uint a, uint b)						{ return (b < a ? b : a); }
static inline uint	max(uint a, uint b)						{ return (a < b ? b : a); }
static inline float	clamp(float x, float lo, float hi)		{ return min(max(x, lo), hi); }
static inline float	smoothstep(float e0, float e1, float x)	{ float t = clamp((x - e0) / (e1 - e0), 0.0f, 1.0f);	return t * t * (3.0f - 2.0f * t); }	//	version 6.3.10, as Metal defines it

//	vector functions
static inline float		dot(float2 a, float2 b)				{ return a.x*b.x + a.y*b.y; }
static inline float		dot(float3 a, float3 b)				{ return a.x*b.x + a.y*b.y + a.z*b.z; }
static inline float		dot(float4 a, float4 b)				{ return a.x*b.x + a.y*b.y + a.z*b.z + a.w*b.w; }
static inline float		length(float2 a)					{ return std::sqrt(dot(a, a)); }	//	version 6.3.9
static inline float		length(float3 a)					{ return std::sqrt(dot(a, a)); }
static inline float		length(float4 a)					{ return std::sqrt(dot(a, a)); }
static inline float3	normalize(float3 a)					{ return a * (1.0f / std::sqrt(dot(a, a))); }
static inline float3	cross(float3 a, float3 b)			{ return mk_float3(a.y*b.z - a.z*b.y, a.z*b.x - a.x*b.z, a.x*b.y - a.y*b.x); }
static inline float3	abs(float3 a)						{ return mk_float3(std::fabs(a.x), std::fabs(a.y), std::fabs(a.z)); }
static inline float3	max(float3 a, float3 b)				{ return mk_float3(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z)); }
static inline float2	mix(float2 a, float2 b, float2 t)	{ return a + (b - a) * t; }

//	matrices, by columns, as in Metal
struct float3x3
{
	float3	columns[3];
	float3x3() {}
	float3x3(float3 a, float3 b, float3 c)	{ columns[0] = a; columns[1] = b; columns[2] = c; }
	float3			&operator[](int i)			{ return columns[i]; }
	const float3	&operator[](int i) const	{ return columns[i]; }
};
static inline float3 operator*(const float3x3 &m, float3 v)	{ return m.columns[0]*v.x + m.columns[1]*v.y + m.columns[2]*v.z; }

struct float4x4
{
	float4	columns[4];
	float4			&operator[](int i)			{ return columns[i]; }
	const float4	&operator[](int i) const	{ return columns[i]; }
};
static inline float4 operator*(const float4x4 &m, float4 v)	{ return m.columns[0]*v.x + m.columns[1]*v.y + m.columns[2]*v.z + m.columns[3]*v.w; }

//	textures and samplers:  the tests exercise the vertex functions, so these return white
struct sampler {};
template <typename T> struct texture2d			{ half4 sample(sampler, float2) const			{ return mk_float4(1.0f); } };
template <typename T> struct texturecube		{ half4 sample(sampler, float3) const			{ return mk_float4(1.0f); } };
template <typename T> struct texture2d_array	{ half4 sample(sampler, float2, uint) const	{ return mk_float4(1.0f); } };
static bool gFragmentDiscarded = false;
static inline void discard_fragment()	{ gFragmentDiscarded = true; }

#endif
