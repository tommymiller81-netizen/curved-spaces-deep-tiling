//  CurvedSpacesGPUFunctions.metal
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling, and in version 3 the depth cues
//	(brightness, fog and inverse-square dimming); see "Read Me - Deep Tiling.txt".

#include <metal_stdlib>
using namespace metal;
#include "CurvedSpacesGPUDefinitions.h"	//	Include this *after* "using namespace metal"
										//		if you might need to use uint32_t in "…GPUDefinitions.h"


//	Note on data types:  The talk WWDC 2016 session #606, whose transcript is available at
//
//		https://asciiwwdc.com/2016/sessions/606
//
//	says
//
//		the most important thing to remember when you're choosing data types
//		is that A8 and later GPUs have 16-bit register units, which means that
//		for example if you're using a 32-bit data type, that's twice the register space,
//		twice the bandwidth, potentially twice the power and so-forth,
//		it's just twice as much stuff.
//
//		So, accordingly you will save registers, you will get faster performance,
//		you'll get lower power by using smaller data types.
//
//		Use half and short for arithmetic wherever you can.
//
//		Energy wise, half is cheaper than float.
//
//		And float is cheaper than integer, but even among integers, smaller integers are cheaper than bigger ones.
//
//		And the most effective thing you can do to save registers is
//		to use half for texture reads and interpolates because most of the time
//		you really do not need float for these.
//		And note I do not mean your texture formats.
//		I mean the data types you're using to store the results of a texture sample or an interpolate.
//
//		And one aspect of A8 in later GPUs that is fairly convenient and
//		makes using smaller data types easier than on some other GPUs is
//		that data type conversions are typically free, even between float and half,
//		which means that you don't have to worry, oh am I introducing too many conversions
//		in this by trying to use half here?
//


//	Note:  In the Metal shading language, uint and a uint32_t are the same thing,
//	but for some reason a call like
//
//		[theGPUFunctionLibrary newFunctionWithName:@"Foo"
//								constantValues:theCompileTimeConstants error:&theError];
//
//	insists on uint, and fails if it finds a uint32_t here.
//
constant uint	gFogAndClipBoxType	[[ function_constant(0) ]];	//	32-bit unsigned integer
constant bool	gUseCubeMap			[[ function_constant(1) ]];	//	 8-bit boolean
constant bool	gUsePlainTexture = ! gUseCubeMap;
constant uint	gShapeOfSpaceFigure	[[ function_constant(2) ]];	//	32-bit unsigned integer


struct VertexInput
{
	float4	pos [[ attribute(VertexAttributePosition)	]];
	float3	tex [[ attribute(VertexAttributeTexCoords)	]];	//	(u,v,-) for regular texture or (u,v,w) for cube map
	half4	col [[ attribute(VertexAttributeColor)		]];
};

struct VertexOutput
{
	float4	position	[[ position			]];
	float3	texCoords	[[ user(texcoords)	]];	//	(u,v,-) for regular texture or (u,v,w) for cube map
	half4	color		[[ user(color)		]];
	half	depthCue	[[ user(depthcue)	]];	//	added November 2026 (version 3), see DepthCueFactor()
	half	redshift	[[ user(redshift)	]];	//	added November 2026 (version 3):  z/(1+z), or -1 for none
};
struct FragmentInput
{
	float3	texCoords	[[ user(texcoords)	]];	//	(u,v,-) for regular texture or (u,v,w) for cube map
	half4	color		[[ user(color)		]];
	half	depthCue	[[ user(depthcue)	]];	//	added November 2026 (version 3)
	half	redshift	[[ user(redshift)	]];	//	added November 2026 (version 3)
};


//	Added November 2026 (version 3):  depth cues.
//
//	Weeks' fog used a different formula in each geometry, scaled to the drawing depth.
//	Version 3 replaces it with one factor, the same in all three geometries.
//	An image at distance d from the observer has its color multiplied by
//
//		brightness  ×  e^(-d/λ)  ×  min(1, (D₀/D_L)²)
//
//	The exponential is extinction by a uniform fog with attenuation length λ
//	(1/λ = 0 when the fog is off).  The last factor, present only with
//	inverse-square dimming, depends on the geometry:
//
//		flat		Hubble law (q₀ = 1, D_L = cz/H₀ ∝ d)		D_L = d
//		hyperbolic	de Sitter, D_L = R tanh(h/R), with the light-travel
//					distance h proportional to d				D_L = R_dS tanh(d/R_dS)
//		spherical	none
//
//	The constant of proportionality between h and d is not known.
//	The program sets it through R_dS, the distance d at which h = R.
//	Images with D_L ≤ D₀ keep their full brightness.
//	All lengths are in the program's own units.

static bool DepthCuesWanted()
{
	//	The "fog" pipeline states compute the depth cues,
	//	the "no fog" ones leave the colors as they are.
	return gFogAndClipBoxType == ShaderSphericalFogBoxFull
		|| gFogAndClipBoxType == ShaderSphericalFogBoxFront
		|| gFogAndClipBoxType == ShaderSphericalFogBoxBack
		|| gFogAndClipBoxType == ShaderEuclideanFogBoxFull
		|| gFogAndClipBoxType == ShaderHyperbolicFogBoxFull;
}

static float ViewDistance(
	float4	aViewPosition,		//	the point in the observer's coordinates, observer at (0,0,0,1)
	float4	aModelPosition)		//	the same point in the tile's own coordinates
{
	float	theNormSquared;

	switch (gFogAndClipBoxType)
	{
		case ShaderSphericalFogBoxFull:
		case ShaderSphericalFogBoxFront:
			//	Along a ray in front of the observer, 0 ≤ d ≤ π.
			return atan2(length(aViewPosition.xyz), aViewPosition.w);

		case ShaderSphericalFogBoxBack:
			//	The antipodal map has already been applied, so this image's light
			//	went more than halfway around the 3-sphere:  π ≤ d ≤ 2π.
			return M_PI_F + atan2(length(aViewPosition.xyz), aViewPosition.w);

		case ShaderEuclideanFogBoxFull:
			return length(aViewPosition.xyz) / aViewPosition.w;

		case ShaderHyperbolicFogBoxFull:
			//	On the hyperboloid w = cosh(d).  The tiling and view matrices are
			//	isometries, so the model position, whose coordinates are small,
			//	gives the normalization without loss of precision.
			theNormSquared = aModelPosition.w * aModelPosition.w
						   - dot(aModelPosition.xyz, aModelPosition.xyz);
			return acosh(max(aViewPosition.w * rsqrt(max(theNormSquared, 1.0e-12f)), 1.0f));

		default:
			return 0.0f;
	}
}

static float DepthCueFactor(
	float								aDistance,
	constant CurvedSpacesUniformData	&uniforms)
{
	float	theFactor,
			theRadius,
			theLuminosityDistance;

	//	brightness
	theFactor = uniforms.itsBrightness;

	//	fog
	theFactor *= exp( - aDistance * uniforms.itsFogInverseLength );

	//	inverse-square dimming:  the Hubble law in flat spaces,
	//	de Sitter in hyperbolic spaces, none in spherical spaces
	if (uniforms.itsDimmingFlag != 0.0f)
	{
		switch (gFogAndClipBoxType)
		{
			case ShaderEuclideanFogBoxFull:		//	Hubble law
				theLuminosityDistance = aDistance;
				break;

			case ShaderHyperbolicFogBoxFull:	//	de Sitter
				theRadius = uniforms.itsDeSitterRadius;
				theLuminosityDistance = theRadius * tanh(aDistance / theRadius);
				break;

			default:							//	spherical:  none
				theLuminosityDistance = 0.0f;
				break;
		}

		if (theLuminosityDistance > uniforms.itsDimmingReference)
		{
			theFactor *= (uniforms.itsDimmingReference * uniforms.itsDimmingReference)
					   / (theLuminosityDistance * theLuminosityDistance);
		}
	}

	return min(theFactor, 1024.0f);
}


//	Added November 2026 (version 3):  coloring by redshift.
//
//	The redshift z of an image at distance d is
//
//		hyperbolic	de Sitter		z + 1 = cosh(d/R_dS)
//		flat		Hubble law		z = d/R_dS
//		spherical	none
//
//	(itsDeSitterRadius holds R_dS).  The colors depend on t = z/(1+z),
//	the fractional drop in frequency, so each color stands for the same z.
//	RedshiftColorRGB() in CurvedSpacesOptions.c draws the panel's color bar
//	with the same ramps.

static float RedshiftParameter(
	float								aDistance,
	constant CurvedSpacesUniformData	&uniforms)
{
	float	x,
			e;

	if (uniforms.itsRedshiftColoring == 0.0f)
		return -1.0f;

	x = aDistance / uniforms.itsDeSitterRadius;
	switch (gFogAndClipBoxType)
	{
		case ShaderEuclideanFogBoxFull:		//	t = z/(1+z) with z = x
			return x / (1.0f + x);

		case ShaderHyperbolicFogBoxFull:	//	t = 1 - sech(x), written to avoid overflow
			e = exp(-x);
			return 1.0f - 2.0f * e / (1.0f + e * e);

		default:							//	spherical:  none
			return -1.0f;
	}
}

static half3 RedshiftColor(
	half								t,
	constant CurvedSpacesUniformData	&uniforms)
{
	half	s;
	half3	theColorA,
			theColorB;

	t = clamp(t, 0.0h, 1.0h);

	if (uniforms.itsRedshiftColoring < 1.5f)	//	red/blue
	{
		theColorA = half3(0.10h, 0.25h, 1.00h);
		theColorB = half3(1.00h, 0.10h, 0.05h);
		s = t;
	}
	else										//	spectrum
	{
		s = 4.0h * t;
		if (s < 1.0h)
		{
			theColorA = half3(0.15h, 0.20h, 1.00h);	//	blue
			theColorB = half3(0.00h, 0.80h, 1.00h);	//	cyan
		}
		else if (s < 2.0h)
		{
			theColorA = half3(0.00h, 0.80h, 1.00h);	//	cyan
			theColorB = half3(0.10h, 1.00h, 0.15h);	//	green
			s -= 1.0h;
		}
		else if (s < 3.0h)
		{
			theColorA = half3(0.10h, 1.00h, 0.15h);	//	green
			theColorB = half3(1.00h, 0.85h, 0.00h);	//	yellow
			s -= 2.0h;
		}
		else
		{
			theColorA = half3(1.00h, 0.85h, 0.00h);	//	yellow
			theColorB = half3(1.00h, 0.10h, 0.00h);	//	red
			s -= 3.0h;
		}
	}

	return theColorA + s * (theColorB - theColorA);
}

vertex VertexOutput CurvedSpacesVertexFunction(
	VertexInput							in				[[ stage_in							]],
	const device float4x4				*tilingGroup	[[ buffer(BufferIndexTilingGroup)	]],	//	includes view matrix (and antipodal map where appropriate)
	constant CurvedSpacesUniformData	&uniforms		[[ buffer(BufferIndexUniforms)		]],
//	Modified November 2026:  uint instead of ushort, so a single draw call
//	can draw more than 65,535 tiles (needed for deep hyperbolic tilings).
	uint								iid				[[ instance_id						]])
//	ushort								iid				[[ instance_id						]])
{
	VertexOutput	out;
	float4			theTransformedPosition;
	half			theFogValue;
	float			theDistance,	//	added November 2026 (version 3)
					theDepthCue,
					theRedshift;

	//	position
	
	//	tilingGroup[iid] holds the pre-computed product of the tiling matrix and the view matrix
	//	(and also the antipodal map, in the case of ShaderSphericalFogBoxBack).
	theTransformedPosition = tilingGroup[iid] * in.pos;

	//	Typically we render to the full clipping box.
	//	The only exceptions are spherical spaces that lack antipodal symmetry
	//	(odd-order lens spaces and the 3-sphere itself), for which we render
	//	the  back hemisphere to the  back half of the clipping box and
	//	the front hemisphere to the front half of the clipping box.
	switch (gFogAndClipBoxType)
	{
		case ShaderSphericalFogBoxFull:
		case ShaderEuclideanFogBoxFull:
		case ShaderHyperbolicFogBoxFull:
		case ShaderNoFogBoxFull:
			out.position = uniforms.itsProjectionMatrixForBoxFull  * theTransformedPosition;
			break;

		case ShaderSphericalFogBoxFront:
		case ShaderNoFogBoxFront:
			out.position = uniforms.itsProjectionMatrixForBoxFront * theTransformedPosition;
			break;
		
		case ShaderSphericalFogBoxBack:
		case ShaderNoFogBoxBack:
			out.position = uniforms.itsProjectionMatrixForBoxBack  * theTransformedPosition;
			break;
	}

	//	texture coordinates
	out.texCoords = in.tex;

	//	color
	//
	//	Modified November 2026 (version 3):  Weeks' three fog formulas are replaced
	//	by DepthCueFactor() above.  theFogValue keeps its old meaning
	//	(0 = clear, 1 = fully fogged) for the Shape of Space figures,
	//	which use the fog alone.
	if (DepthCuesWanted())
	{
		theDistance	= ViewDistance(theTransformedPosition, in.pos);
		theDepthCue	= DepthCueFactor(theDistance, uniforms);
		theFogValue	= half(1.0f - exp( - theDistance * uniforms.itsFogInverseLength ));
		theRedshift	= RedshiftParameter(theDistance, uniforms);	//	added November 2026 (version 3)
	}
	else
	{
		theDepthCue	= 1.0f;
		theFogValue	= 0.0h;
		theRedshift	= -1.0f;
	}

	if (gShapeOfSpaceFigure == 70)	//	various figures in Chapter 7
	{
		half	s,
				t;
		half3	thePaleBlueColor	= half3(0.875h, 1.000h, 1.000h);

		//	Fog towards the pale blue background color.
		//	The interpolated value of out.color will get passed
		//	to the fragment function, where it will multiply
		//	a pure white dummy texture.
		t = theFogValue;
		s = 1.0h - t;
		out.color	= half4(
						s * in.col.rgb + t * thePaleBlueColor,
						in.col.a);
	}
	else
	if (gShapeOfSpaceFigure == 154)	//	figure 15.4
	{
		//	Fogging is disabled for the hyperbolic tiling
		//	in Figure 15.4, to show more repeating images more clearly.
		//	So this code should never get called.  Nevertheless
		//	let's provide a fallback value in case it's ever needed.
		//
		out.color = in.col;
	}
	else
	if (gShapeOfSpaceFigure == 163)	//	figure 16.3
	{
		//	Fogging is disabled for the hyperbolic tiling
		//	in Figure 16.3, to show more repeating images more clearly.
		//	So this code should never get called.  Nevertheless
		//	let's provide a fallback value in case it's ever needed.
		//
		out.color = in.col;
	}
	else
	if (gShapeOfSpaceFigure == 166)	//	figure 16.6
	{
		//	Pass in.col.rgb unmodified, but let the alpha channel
		//	tell the fragment function how to blend its computed color
		//	with the background color.
		//
		out.color = half4(in.col.rgb, theFogValue);
	}
	else
	{
		//	Modified November 2026 (version 3):  the fragment function applies
		//	the depth cue after texturing, fading towards the background color.
		out.color = in.col;
	}

	//	Added November 2026 (version 3).  The Shape of Space figures above
	//	have already applied their fog, so they pass 1.
	out.depthCue = (gShapeOfSpaceFigure == 0 ? half(theDepthCue) : 1.0h);
	out.redshift = (gShapeOfSpaceFigure == 0 ? half(theRedshift) : -1.0h);

	return out;
}

fragment half4 CurvedSpacesFragmentFunction(
	FragmentInput		in				[[ stage_in															]],
	constant CurvedSpacesUniformData	&uniforms	[[ buffer(BufferIndexUniforms) ]],	//	added November 2026 (version 3)
	texture2d<half>		plainTexture	[[ texture(TextureIndexPrimary), function_constant(gUsePlainTexture)]],
	texturecube<half>	cubeMapTexture	[[ texture(TextureIndexPrimary), function_constant(gUseCubeMap)		]],
	sampler				textureSampler	[[ sampler(SamplerIndexPrimary)										]])
{
	half4	tmpTexelColor,
			tmpFragmentColor;
	half	theCue,		//	added November 2026 (version 3)
			theValue;

	if (gUsePlainTexture)
	{
		tmpTexelColor = plainTexture.sample(textureSampler, in.texCoords.xy);
	}
	if (gUseCubeMap)
	{
		tmpTexelColor = cubeMapTexture.sample(textureSampler, in.texCoords.xyz);
	}

	if (gShapeOfSpaceFigure == 166)	//	figure 16.6
	{
		tmpFragmentColor = half4(
							max(in.color.rgb * tmpTexelColor.rgb,
								half3(	in.color.a * tmpTexelColor.a,	//	premultiplied alpha
										in.color.a * tmpTexelColor.a,
										in.color.a * tmpTexelColor.a)),
							tmpTexelColor.a);
	}
	else
	{
		tmpFragmentColor = in.color * tmpTexelColor;

		//	Added November 2026 (version 3):  coloring by redshift.
		//	The image keeps its shading (the largest of its color components)
		//	but takes its hue from the redshift.
		if (in.redshift >= 0.0h)
		{
			theValue = max(tmpFragmentColor.r, max(tmpFragmentColor.g, tmpFragmentColor.b));
			tmpFragmentColor.rgb = theValue * RedshiftColor(in.redshift, uniforms);
		}

		//	Added November 2026 (version 3):  brightness, fog and inverse-square dimming
		//	(see DepthCueFactor()), fading towards the background color,
		//	black or white.  The colors carry premultiplied alpha,
		//	so the white background enters with weight alpha.
		if (uniforms.itsLightBackground != 0.0f)
		{
			theCue = min(in.depthCue, 1.0h);
			tmpFragmentColor.rgb = theCue * tmpFragmentColor.rgb
								 + half3((1.0h - theCue) * tmpFragmentColor.a);
		}
		else
		{
			tmpFragmentColor.rgb = in.depthCue * tmpFragmentColor.rgb;
		}
	}

	return tmpFragmentColor;
}


//	Added November 2026:  point sources.
//
//	Each tile draws one point per object, at the center of the Dirichlet domain
//	or at the centers of its faces.  Each point is a round dot of fixed size
//	on the screen, so distant images stay visible however small the object
//	would look at that distance.  The depth cues are computed as in CurvedSpacesVertexFunction.

struct PointVertexOutput
{
	float4	position	[[ position		]];
	float	pointSize	[[ point_size	]];
	half4	color		[[ user(color)	]];
};

struct PointFragmentInput
{
	half4	color		[[ user(color)	]];
};

vertex PointVertexOutput CurvedSpacesPointVertexFunction(
	const device float4					*pointPositions	[[ buffer(BufferIndexVertexAttributes)	]],	//	in the tile's own coordinates
	const device float4x4				*tilingGroup	[[ buffer(BufferIndexTilingGroup)		]],	//	includes view matrix
	constant CurvedSpacesUniformData	&uniforms		[[ buffer(BufferIndexUniforms)			]],
	uint								vid				[[ vertex_id							]],
	uint								iid				[[ instance_id							]])
{
	PointVertexOutput	out;
	float4				theTransformedPosition;
	float				theDistance,
						theDepthCue,
						theRedshift;
	half				theCue;
	half3				theColor;

	theTransformedPosition	= tilingGroup[iid] * pointPositions[vid];
	out.position			= uniforms.itsProjectionMatrixForBoxFull * theTransformedPosition;
	out.pointSize			= uniforms.itsPointSizePx;

	//	Modified November 2026 (version 3):  brightness, fog and inverse-square dimming,
	//	as in CurvedSpacesVertexFunction.  For a point source, the dimming factor
	//	is the inverse-square law for its flux.
	if (DepthCuesWanted())
	{
		theDistance	= ViewDistance(theTransformedPosition, pointPositions[vid]);
		theDepthCue	= DepthCueFactor(theDistance, uniforms);
		theRedshift	= RedshiftParameter(theDistance, uniforms);
	}
	else
	{
		theDepthCue	= 1.0f;
		theRedshift	= -1.0f;
	}

	//	Added November 2026 (version 3):  the point's own color, white or by redshift.
	theColor = (theRedshift >= 0.0f ? RedshiftColor(half(theRedshift), uniforms) : half3(1.0h));

	//	White (or redshift-colored) points dimmed towards black,
	//	or on a white background black (or colored) points faded towards white.
	theCue = half(min(theDepthCue, 1.0f));
	if (uniforms.itsLightBackground != 0.0f)
	{
		//	On white, uncolored points are black.  Each point fades towards white.
		if (theRedshift < 0.0f)
			theColor = half3(0.0h);
		out.color = half4(half3(1.0h) - theCue * (half3(1.0h) - theColor), 1.0h);
	}
	else
	{
		out.color = half4(theCue * theColor, 1.0h);
	}

	return out;
}

fragment half4 CurvedSpacesPointFragmentFunction(
	PointFragmentInput	in			[[ stage_in		]],
	float2				pointCoord	[[ point_coord	]])
{
	float2	theOffset = pointCoord - float2(0.5, 0.5);

	//	Make the point round.
	if (dot(theOffset, theOffset) > 0.25)
		discard_fragment();

	return in.color;
}
