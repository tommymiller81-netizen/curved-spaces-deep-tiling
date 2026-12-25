//  CurvedSpacesGPUFunctions.metal
//
//	© 2022 by Jeff Weeks
//	See TermsOfUse.txt
//	Modified November 2026: deeper hyperbolic tiling, and in version 3 the depth cues
//	(brightness, fog and inverse-square dimming); see "Read Me - Deep Tiling.txt".
//	Modified December 2026 (version 6.2): the de Sitter view; see "The de Sitter view" below.
//	Modified December 2026 (version 6.3.1): the reversed depth; see "The reversed depth" below.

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
constant uint	gShapeOfSpaceFigure	[[ function_constant(2) ]];	//	32-bit unsigned integer

//	Added December 2026 (version 6.1, step 8):  the irregular galaxy, whose image is a slice of
//	a texture array, the object's variety entry's itsVariant (see gIrregularGalaxies in
//	CurvedSpacesOptions.c).  The constant is optional, so a pipeline made without it draws as before.
constant bool	gIrregularGalaxyValue	[[ function_constant(4) ]];
constant bool	gIrregularGalaxy		= is_function_constant_defined(gIrregularGalaxyValue) ? gIrregularGalaxyValue : false;
constant bool	gUsePlainTexture = ! gUseCubeMap && ! gIrregularGalaxy;	//	version 6.1:  and not the irregular galaxy
constant float	gIrregularLight[GPU_NUM_IRREGULAR_VARIANTS] = GPU_IRREGULAR_LIGHT_FACTORS;

//	Added December 2026 (version 6.2):  the de Sitter view clips its objects at the horizon
//	with a clip distance (see "The de Sitter view" below).  Set this to 0 to compile
//	the GPU functions without it;  an object that reaches past the horizon then shows
//	that part of itself too, where its mirror image in the horizon would be.
#define DE_SITTER_CLIPS_AT_HORIZON	1

//	Added November 2026 (version 4):  the elliptical galaxy (see EllipticalGalaxyVertex() below).
//	The constant is optional, so a pipeline made without it draws as before.
constant bool	gEllipticalGalaxyValue	[[ function_constant(3) ]];
constant bool	gEllipticalGalaxy		= is_function_constant_defined(gEllipticalGalaxyValue) ? gEllipticalGalaxyValue : false;
constant bool	gUsePlainTextureSample	= gUsePlainTexture && ! gEllipticalGalaxy;

//	Added December 2026 (version 6.3.9):  the steady dots' pipelines (see "The steady dots" below).
//	The constant is optional, so a pipeline made without it draws as before.
constant bool	gDotModeValue	[[ function_constant(5) ]];
constant bool	gDotMode		= is_function_constant_defined(gDotModeValue) ? gDotModeValue : false;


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
	half3	tint		[[ user(tint)		]];	//	added December 2026 (version 6.1):  the object's tint (see ObjectVarietyData)
	uint	slice		[[ user(slice), flat	]];	//	added December 2026 (version 6.1, step 8):  the irregular galaxy's image
	//	Added December 2026 (version 6.2):  where the vertex is, for the fragment function to work out
	//	each fragment's own distance from the observer when it needs one (see FragmentDistance()).
	//	viewPosition is the vertex in the observer's coordinates and modelPosition the same vertex
	//	in its tile's coordinates, as ViewDistance() takes them.  For an object that keeps its
	//	proper size in the de Sitter view of a hyperbolic space, viewPosition is the vertex's place
	//	in the proper geometry, as DeSitterDistance() takes it, and modelPosition is zero.
	float4	viewPosition	[[ user(viewposition)	]];
	float4	modelPosition	[[ user(modelposition)	]];
#if DE_SITTER_CLIPS_AT_HORIZON
	float	clipDistance	[[ clip_distance	]];	//	added December 2026 (version 6.2):  negative beyond the de Sitter view's horizon
#endif
	uint	lineFlag		[[ user(lineflag), flat	]];	//	added December 2026 (version 6.3.10):  1 for a wireframe's lines (see "Wireframes")
};
struct FragmentInput
{
	float3	texCoords	[[ user(texcoords)	]];	//	(u,v,-) for regular texture or (u,v,w) for cube map
	half4	color		[[ user(color)		]];
	half	depthCue	[[ user(depthcue)	]];	//	added November 2026 (version 3)
	half	redshift	[[ user(redshift)	]];	//	added November 2026 (version 3)
	half3	tint		[[ user(tint)		]];	//	added December 2026 (version 6.1)
	uint	slice		[[ user(slice), flat	]];	//	added December 2026 (version 6.1, step 8)
	float4	viewPosition	[[ user(viewposition)	]];	//	added December 2026 (version 6.2), see VertexOutput
	float4	modelPosition	[[ user(modelposition)	]];
	uint	lineFlag		[[ user(lineflag), flat	]];	//	added December 2026 (version 6.3.10), see VertexOutput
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
//	inverse-square dimming, depends on the distance law.  In version 3 the law
//	went with the geometry;  since version 6.1.1 it is chosen on the Light tab,
//	by default the one that goes with the geometry (see EffectiveDistanceLaw()):
//
//		de Sitter (hyperbolic spaces)		D_L = R tanh(h/R) = tanh d
//		Hubble law (flat spaces)			D_L = d
//		none (spherical spaces)				no dimming
//		de Sitter, elliptical (version 6.2:  spherical spaces
//			with the de Sitter view)		D_L = R sin(r/R) = sin d
//
//	(Version 6.2 also:  two laws to choose on the Light tab, never defaults, with the luminosity
//	distance that de Sitter's metric gives a source at rest, (z + 1)² times the one above:
//
//		de Sitter, the metric's D_L			D_L = sinh d cosh d
//		elliptical, the metric's D_L		D_L = sin d / cos² d
//
//	See DistanceLawUsesMetricBrightness() in CurvedSpacesOptions.c.)
//
//	Since version 6 the light-travel distance h is the program's distance d, and R = 1.
//	Images with D_L ≤ D₀ keep their full brightness.
//	All lengths are in the program's own units.
//	(Version 6.2:  in the de Sitter view an object that keeps its proper size gets no
//	inverse-square factor, because its image's size already carries it;  see "The de Sitter view".
//	With one of the metric's two laws its light falls by 1/(z + 1)⁴ instead, the square of
//	the ratio of the two luminosity distances.)
//	(Version 6.3.9:  so does every placement's object in every view (GPU_PLACEMENT_OBJECTS).
//	An image larger than a pixel dims as it shrinks, keeping its light per pixel, and the
//	inverse-square law shows only once it is smaller than a pixel.  The factor stays for
//	point sources and stars, and for the walls, the vertex figures and your own images.)

//	Added November 2026 (version 6.0.1):  a draw's luminosity, 1 unless the draw sets one.
static float DrawLuminosity(constant ObjectPlacementData &aPlacement)
{
	return (aPlacement.itsLuminosity > 0.0f ? aPlacement.itsLuminosity : 1.0f);
}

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
	constant CurvedSpacesUniformData	&uniforms,
	float								aLuminosity,	//	added November 2026 (version 6.0.1):  the object's, or 1
	bool								aDimmingFlag)	//	added December 2026 (version 6.2):  false for an object that keeps its
														//		proper size in the de Sitter view (see "The de Sitter view");
														//		version 6.3.9:  false for every placement's object in every view
{
	float	theFactor,
			theLuminosityDistance,
			theDistance,	//	added December 2026 (version 6.2) from here on
			theCosine,
			theOnePlusZ;

	//	brightness, times the object's luminosity (version 6.0.1)
	theFactor = uniforms.itsBrightness * aLuminosity;

	//	fog
	theFactor *= exp( - aDistance * uniforms.itsFogInverseLength );

	//	inverse-square dimming (version 6:  h = d and R = 1).
	//	Version 6.1.1:  the chosen distance law in every geometry
	//	(was the Hubble law in flat spaces, de Sitter in hyperbolic ones, none in spherical ones).
	if (uniforms.itsDimmingFlag != 0.0f && aDimmingFlag)
	{
		if (uniforms.itsDistanceLaw < 0.5f)			//	de Sitter:  D_L = tanh d
			theLuminosityDistance = tanh(aDistance);
		else if (uniforms.itsDistanceLaw < 1.5f)	//	Hubble law:  D_L = d
			theLuminosityDistance = aDistance;
		else if (uniforms.itsDistanceLaw < 2.5f)	//	none
			theLuminosityDistance = 0.0f;
		else if (uniforms.itsDistanceLaw < 3.5f)	//	version 6.2:  de Sitter's elliptical space, D_L = sin d
			theLuminosityDistance = sin(min(aDistance, 0.5f * M_PI_F));	//		out to the horizon at d = π/2
		else if (uniforms.itsDistanceLaw < 4.5f)	//	version 6.2:  de Sitter, the metric's D_L = sinh d cosh d
		{
			theDistance				= min(aDistance, 20.0f);	//	so that D_L² stays a number
			theLuminosityDistance	= sinh(theDistance) * cosh(theDistance);
		}
		else										//	version 6.2:  elliptical, the metric's D_L = sin d / cos² d
		{
			theDistance				= min(aDistance, 0.5f * M_PI_F);
			theCosine				= max(cos(theDistance), 1.0e-4f);	//	D_L is infinite at the horizon
			theLuminosityDistance	= sin(theDistance) / (theCosine * theCosine);
		}

		if (theLuminosityDistance > uniforms.itsDimmingReference)
		{
			theFactor *= (uniforms.itsDimmingReference * uniforms.itsDimmingReference)
					   / (theLuminosityDistance * theLuminosityDistance);
		}
	}

	//	Added December 2026 (version 6.2):  an object that keeps its proper size in the de Sitter
	//	view, with one of the metric's two laws.  Its image has the area that goes with tanh d
	//	(or sin d), and its light the distance (z + 1)² times that, so its surface brightness
	//	falls by 1/(z + 1)⁴.  (Version 6.3.9:  every placement's object, in every view.)
	if (uniforms.itsDimmingFlag != 0.0f && ! aDimmingFlag && uniforms.itsDistanceLaw > 3.5f)
	{
		if (uniforms.itsDistanceLaw < 4.5f)	//	z + 1 = cosh d
			theOnePlusZ = cosh(min(aDistance, 20.0f));
		else								//	z + 1 = 1/cos d
			theOnePlusZ = 1.0f / max(cos(min(aDistance, 0.5f * M_PI_F)), 1.0e-4f);
		theFactor /= (theOnePlusZ * theOnePlusZ) * (theOnePlusZ * theOnePlusZ);
	}

	return min(theFactor, 1024.0f);
}


//	Added November 2026 (version 3):  coloring by redshift.
//	Modified November 2026 (version 6):  h = d and R = 1, and colors evenly spread in ln(1+z).
//
//	The redshift z of an image at distance d is
//
//		hyperbolic	de Sitter		z + 1 = cosh d
//		flat		Hubble law		z = d
//		spherical	none
//
//	(Version 6.1.1:  the law is chosen on the Light tab, by default the one that goes
//	with the geometry.  Version 6.2:  in a spherical space with the de Sitter view that law
//	is de Sitter's for his elliptical space, z + 1 = 1/cos d, which is infinite at the
//	horizon d = π/2.)
//
//	The colors depend on t = ln(1+z) / ln(1+z_max), clamped to [0,1] by RedshiftColor();
//	itsRedshiftLogScale holds 1/ln(1+z_max).  RedshiftColorParameter() and RedshiftColorRGB()
//	in CurvedSpacesOptions.c draw the panel's color bar with the same rule and ramps.
//
//	Added December 2026 (version 6.2):  "Black beyond the range" (itsRedshiftBlack).
//	The color ramp then ends at t = GPU_REDSHIFT_BLACK_START instead of t = 1, and from there
//	the image's light fades in a straight line to nothing at t = 1, where z = z_max
//	(see RedshiftLightFactor()).  An image whose light has shifted beyond the range is
//	not seen, as light that has shifted from the visible into the infrared is not seen by eye.
//	The light factor multiplies the depth cue, so the image fades towards the background,
//	black or white.  With the setting on, the fragment function works out t at each fragment
//	from the fragment's own distance (see FragmentDistance()), not from the values at
//	the triangle's corners:  across a large triangle, such as a wall's, t is far from linear,
//	and the place where the image goes black has to be right.  With the setting off
//	nothing changes.

static float RedshiftParameter(
	float								aDistance,
	constant CurvedSpacesUniformData	&uniforms)
{
	float	theLogOnePlusZ,
			theCosine;	//	added December 2026 (version 6.2)

	if (uniforms.itsRedshiftColoring == 0.0f)
		return -1.0f;

	//	Version 6.1.1:  the chosen distance law in every geometry.
	//	(Version 6.2:  laws 4 and 5 have the redshifts of laws 0 and 3.)
	if (uniforms.itsDistanceLaw < 0.5f			//	de Sitter:  ln(1+z) = ln(cosh d), written to avoid overflow
	 || (uniforms.itsDistanceLaw > 3.5f && uniforms.itsDistanceLaw < 4.5f))
		theLogOnePlusZ = (aDistance < 1.0f ?
							log(cosh(aDistance)) :
							aDistance - M_LN2_F + log(1.0f + exp(-2.0f * aDistance)));
	else if (uniforms.itsDistanceLaw < 1.5f)	//	Hubble law:  ln(1+z) with z = d
		theLogOnePlusZ = log(1.0f + aDistance);
	else if (uniforms.itsDistanceLaw < 2.5f)	//	none
		return -1.0f;
	else										//	version 6.2:  de Sitter's elliptical space, ln(1+z) = -ln(cos d)
	{
		theCosine = cos(aDistance);
		if (aDistance >= 0.5f * M_PI_F || theCosine <= 0.0f)
			return 1.0f;						//	at the horizon and beyond
		theLogOnePlusZ = -log(theCosine);
	}

	return min(theLogOnePlusZ * uniforms.itsRedshiftLogScale, 1.0f);
}

static half3 RedshiftColor(
	half								t,
	constant CurvedSpacesUniformData	&uniforms)
{
	half	s;
	half3	theColorA,
			theColorB;

	t = clamp(t, 0.0h, 1.0h);

	//	Added December 2026 (version 6.2):  with "Black beyond the range" the ramp ends
	//	at t = GPU_REDSHIFT_BLACK_START, and its last color stays from there on.
	if (uniforms.itsRedshiftBlack != 0.0f)
		t = min(t * half(1.0f / GPU_REDSHIFT_BLACK_START), 1.0h);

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

//	Added December 2026 (version 6.2):  the share of its light that an image keeps,
//	1 unless "Black beyond the range" is on (see the note above RedshiftParameter()).
//	RedshiftLightFactor() in CurvedSpacesOptions.c does the same for the panel's color bar.
static half RedshiftLightFactor(
	half								t,			//	the redshift's color parameter, negative for none
	constant CurvedSpacesUniformData	&uniforms)
{
	if (uniforms.itsRedshiftBlack == 0.0f || t < 0.0h)
		return 1.0h;

	return clamp((1.0h - t) * half(1.0f / (1.0f - GPU_REDSHIFT_BLACK_START)), 0.0h, 1.0h);
}

//	Added November 2026 (version 4):  the elliptical galaxy.
//
//	The galaxy is a ball of light with the same look from every direction.
//	It is drawn as a disk through the galaxy's center, perpendicular to the line
//	of sight, so it always faces the observer, and the fragment function shades it
//	with the surface brightness of a King (1962) profile.  Each vertex of the disk
//	(a 16-gon around the unit circle) arrives with
//
//		pos		the galaxy's center, in the tile's own coordinates
//		tex.xy	the vertex's position (u,v) on the 16-gon
//		tex.z	the galaxy's radius ρ, in the program's units
//
//	The disk is the totally geodesic disk of radius ρ about the center c,
//	{c + tan_κ(ρ)(u e1 + v e2)} in projective coordinates, where tan_κ is tan, the identity
//	or tanh in spherical, flat and hyperbolic space, and e1, e2 are unit tangent vectors
//	at c orthogonal to each other and to the direction towards the observer.
//	The work is done in the tile's coordinates, where c is close to (0,0,0,1),
//	so the vectors keep their precision however far the tile is from the observer.

static float GalaxyDot(float4 a, float4 b, float aCurvature)
{
	//	The inner product for tangent vectors:  Euclidean in R⁴ (spherical, κ = +1),
	//	Euclidean in R³ (flat, κ = 0, tangent vectors have w = 0)
	//	or Minkowski (hyperbolic, κ = -1).
	return dot(a.xyz, b.xyz) + aCurvature * a.w * b.w;
}

static float4 GalaxyTangent(float4 aVector, float4 aCenter, float aCurvature)
{
	//	The part of aVector tangent to space at aCenter.  For κ = ±1,
	//	<aCenter, aCenter> = κ, so this subtracts κ <v, c> c.
	return aVector - aCurvature * GalaxyDot(aVector, aCenter, aCurvature) * aCenter;
}

static float4 GalaxyNormalize(float4 aVector, float4 aFallback, float aCurvature)
{
	float	theNormSquared = GalaxyDot(aVector, aVector, aCurvature);

	return (theNormSquared > 1.0e-20f ? aVector * rsqrt(theNormSquared) : aFallback);
}

//	Added December 2026 (version 6.3.9):  the galaxy's frame, which EllipticalGalaxyVertex() below
//	(and since version 6.3.9 the steady dots too) takes its disk from:  the center put on the sphere
//	or hyperboloid, the unit tangent vector there towards the observer, and two more across the line
//	of sight, e1 and e2, along which the disk has radius 1 and itsRatio (version 6.1:  a flattened galaxy).
//	Version 6.3.9 split it off from EllipticalGalaxyVertex(), doing the same work in the same order.
struct EllipticalGalaxyFrameData
{
	float4	itsCenter,
			itsToObserver,
			itsE1,
			itsE2;
	float	itsRatio;
};

static EllipticalGalaxyFrameData EllipticalGalaxyFrame(
	float4		aCenter,		//	the galaxy's center, in the tile's coordinates
	float4x4	aTileToView,	//	takes the tile's coordinates to the observer's
	float		aCurvature,		//	+1, 0 or -1
	float4		anAxis,			//	added December 2026 (version 6.1):  the galaxy's short axis, a tangent vector at aCenter
	float		aFlattening)	//		and its axis ratio, 1 for a round galaxy
{
	EllipticalGalaxyFrameData	theFrame;
	float4	theObserver,
			theToObserver,
			theAxes[3],
			e1,
			e2,
			theOldE2,		//	added December 2026 (version 6.1) from here on
			theAxis,
			theSky,
			theOld;
	float3	theWeights;
	float	theRatio,
			theCos,
			theSin2;

	//	Added November 2026 (version 5):  a center away from the tile's center, such as a
	//	cluster member's, may arrive as (x, y, z, 1);  put it on the sphere or hyperboloid,
	//	which leaves the point it represents unchanged.
	if (aCurvature > 0.5f)
		aCenter *= rsqrt(dot(aCenter, aCenter));
	else
	if (aCurvature < -0.5f)
		aCenter *= rsqrt(max(aCenter.w * aCenter.w - dot(aCenter.xyz, aCenter.xyz), 1.0e-12f));

	//	The observer's position in the tile's coordinates, M⁻¹(0,0,0,1).
	//	M is an isometry:  M⁻¹ = Mᵀ in spherical space and J Mᵀ J in hyperbolic space,
	//	with J = diag(1,1,1,-1), while a Euclidean motion [R t; 0 1] has M⁻¹(0,0,0,1) = (-Rᵀt, 1).
	//	(aTileToView[i] is the matrix's i-th column.)
	if (aCurvature > 0.5f)
		theObserver = float4( aTileToView[0].w,  aTileToView[1].w,  aTileToView[2].w, aTileToView[3].w);
	else
	if (aCurvature < -0.5f)
		theObserver = float4(-aTileToView[0].w, -aTileToView[1].w, -aTileToView[2].w, aTileToView[3].w);
	else
		theObserver = float4(	-dot(aTileToView[0].xyz, aTileToView[3].xyz),
								-dot(aTileToView[1].xyz, aTileToView[3].xyz),
								-dot(aTileToView[2].xyz, aTileToView[3].xyz),
								1.0f);

	//	The unit tangent vector at the center pointing towards the observer.
	if (aCurvature > 0.5f || aCurvature < -0.5f)
		theToObserver = GalaxyTangent(theObserver, aCenter, aCurvature);
	else
		theToObserver = float4(theObserver.xyz - aCenter.xyz, 0.0f);
	theToObserver = GalaxyNormalize(theToObserver, GalaxyTangent(float4(0.0f, 0.0f, 1.0f, 0.0f), aCenter, aCurvature), aCurvature);

	//	Two more unit tangent vectors, from the coordinate axes least aligned
	//	with the line of sight, by the Gram-Schmidt process.
	theAxes[0]	= float4(1.0f, 0.0f, 0.0f, 0.0f);
	theAxes[1]	= float4(0.0f, 1.0f, 0.0f, 0.0f);
	theAxes[2]	= float4(0.0f, 0.0f, 1.0f, 0.0f);
	theWeights	= abs(theToObserver.xyz);
	if (theWeights.x >= theWeights.y && theWeights.x >= theWeights.z)
	{
		e1 = theAxes[1];
		e2 = theAxes[2];
	}
	else
	if (theWeights.y >= theWeights.z)
	{
		e1 = theAxes[2];
		e2 = theAxes[0];
	}
	else
	{
		e1 = theAxes[0];
		e2 = theAxes[1];
	}
	e1 = GalaxyTangent(e1, aCenter, aCurvature);
	e1 = e1 - GalaxyDot(e1, theToObserver, aCurvature) * theToObserver;
	e1 = GalaxyNormalize(e1, theAxes[0], aCurvature);
	e2 = GalaxyTangent(e2, aCenter, aCurvature);
	e2 = e2 - GalaxyDot(e2, theToObserver, aCurvature) * theToObserver
			- GalaxyDot(e2, e1, aCurvature) * e1;
	e2 = GalaxyNormalize(e2, theAxes[1], aCurvature);

	//	Added December 2026 (version 6.1):  a flattened galaxy, an oblate spheroid of axis ratio q
	//	about anAxis, looks like an ellipse whose short axis lies along anAxis's direction on the sky,
	//	with axis ratio sqrt(cos² i + q² sin² i), i the angle between anAxis and the line of sight.
	//	The disk keeps its texture coordinates (u, v), so the King profile becomes elliptical too.
	//	Seen along its axis the galaxy is round, whichever way e1 and e2 then point.
	theRatio = 1.0f;
	if (aFlattening < 0.999f)
	{
		theOldE2	= e2;
		theAxis		= GalaxyNormalize(GalaxyTangent(anAxis, aCenter, aCurvature), theToObserver, aCurvature);
		theCos		= GalaxyDot(theAxis, theToObserver, aCurvature);
		theSky		= theAxis - theCos * theToObserver;
		theSin2		= GalaxyDot(theSky, theSky, aCurvature);
		if (theSin2 > 1.0e-6f)
		{
			e2			= theSky * rsqrt(theSin2);
			theOld		= (abs(GalaxyDot(e1, e2, aCurvature)) < 0.7f ? e1 : theOldE2);
			e1			= GalaxyNormalize(theOld - GalaxyDot(theOld, e2, aCurvature) * e2, e1, aCurvature);
			theRatio	= sqrt(clamp(1.0f - theSin2 + aFlattening * aFlattening * theSin2, 0.0f, 1.0f));
		}
	}

	theFrame.itsCenter		= aCenter;
	theFrame.itsToObserver	= theToObserver;
	theFrame.itsE1			= e1;
	theFrame.itsE2			= e2;
	theFrame.itsRatio		= theRatio;

	return theFrame;
}

//	Added December 2026 (version 6.3.9):  tan_κ, the projective coordinates' length of the geodesic
//	of length aLength from a point (tan, the identity or tanh in spherical, flat and hyperbolic space).
static float CurvedTangent(float aLength, float aCurvature)
{
	if (aCurvature > 0.5f)
		return tan(aLength);
	else
	if (aCurvature < -0.5f)
		return tanh(aLength);
	else
		return aLength;
}

static float4 EllipticalGalaxyVertex(
	float4		aCenter,		//	the galaxy's center, in the tile's coordinates
	float3		aCorner,		//	(u, v, radius)
	float4x4	aTileToView,	//	takes the tile's coordinates to the observer's
	float		aCurvature,		//	+1, 0 or -1
	float4		anAxis,			//	added December 2026 (version 6.1):  the galaxy's short axis, a tangent vector at aCenter
	float		aFlattening)	//		and its axis ratio, 1 for a round galaxy
{
	EllipticalGalaxyFrameData	theFrame;
	float						theTangent;

	theFrame = EllipticalGalaxyFrame(aCenter, aTileToView, aCurvature, anAxis, aFlattening);

	//	The vertex of the disk, in projective coordinates.
	theTangent = CurvedTangent(aCorner.z, aCurvature);

	return theFrame.itsCenter + theTangent * (aCorner.x * theFrame.itsE1 + theFrame.itsRatio * aCorner.y * theFrame.itsE2);
}

static half EllipticalGalaxyGlow(
	float	aRadiusSquared)	//	r², with r = 1 at the edge of the disk
{
	//	The surface brightness of a King (1962) model, normalized to 1 at the center
	//	and 0 at the tidal radius r = 1, with core radius r_c = 0.2:
	//
	//		I(r)  =  [ (1 + r²/r_c²)^(-1/2) - (1 + 1/r_c²)^(-1/2) ]²  /  [ 1 - (1 + 1/r_c²)^(-1/2) ]²
	//
	const float	theInverseCoreSquared	= 25.0f,					//	1/r_c²
				theEdge					= 0.19611614f,				//	(1 + 1/r_c²)^(-1/2) = 1/√26
				theScale				= 1.0f / (1.0f - 0.19611614f);
	float		a;

	a = (rsqrt(1.0f + aRadiusSquared * theInverseCoreSquared) - theEdge) * theScale;

	return half(a > 0.0f ? a * a : 0.0f);
}

//	Added December 2026 (version 6.1):  the entry of its row's variety that an object takes
//	(see ObjectPlacementData's itsVarietyMode, and VarietyEntryIndex() in CurvedSpacesOptions.c).
static uint VarietyEntry(
	uint				aMode,		//	itsVarietyMode
	uint				anObject,	//	the object's point (several per tile), or its number in its tile
	uint				anInstance,	//	the tile, or the object at a face center or vertex
	const device uint	*tileSeeds)
{
	uint	theSeed;

	switch (aMode & GPU_VARIETY_MODE_MASK)
	{
		case GPU_VARIETY_BY_OBJECT:
			return anObject & (GPU_SCATTER_POOL_SIZE - 1u);

		case GPU_VARIETY_BY_TILE:
			theSeed = tileSeeds[anInstance];
			return ((theSeed & 0xFFFFu) + anObject * (theSeed >> 16)) & (GPU_SCATTER_POOL_SIZE - 1u);

		case GPU_VARIETY_BY_INSTANCE:
			return tileSeeds[anInstance] & (GPU_SCATTER_POOL_SIZE - 1u);

		default:
			return 0u;
	}
}

//	Added December 2026 (version 6.1):  does the tile with fill word aFillWord show
//	object anIndex of its placement (see ObjectPlacementData)?
//	(Version 6.3.12:  with GPU_TILE_FILL_WIDE in the placement's itsFillFlags, aFillWord holds
//	the row's number in the tile in full, in x;  see GPU_TILE_FILL_WIDE.)
static bool TileShowsObject(
	uint2	aFillWord,		//	x the low 32 bits, y the high
	uint	aFillFlags,		//	version 6.3.12:  the placement's itsFillFlags
	uint	aFillRow,		//	1 + the placement (ObjectSlot), or 0 for every object
	uint	anIndex)		//	the object's index in the tile
{
	uint	theSlot,
			theRow;

	if ((aFillFlags & GPU_TILE_FILL_WIDE) != 0u)	//	version 6.3.12
		return anIndex < aFillWord.x;
	if ((aFillWord.x & GPU_TILE_FILL_EMPTY) != 0u)
		return false;
	if (aFillRow == 0u)
		return true;
	theSlot = aFillRow - 1u;
	if (theSlot < GPU_FIRST_SEVERAL_ROW)
		return (aFillWord.x & (1u << (GPU_TILE_FILL_ROW_EMPTY_BIT + theSlot))) == 0u;
	theRow = theSlot - GPU_FIRST_SEVERAL_ROW;
	return anIndex < (((theRow < 4u ? aFillWord.x : aFillWord.y) >> (GPU_TILE_FILL_COUNT_BITS * (theRow & 3u))) & GPU_TILE_FILL_COUNT_MASK);
}

//	Added December 2026 (version 6.2):  the de Sitter view.
//
//	The program's hyperbolic space is the optical geometry of de Sitter's static universe:
//	light travels along its straight lines, and an image at distance d has redshift
//	z + 1 = cosh d (with h = d and R = 1).  The universe's proper geometry, the one that
//	rulers at rest measure, is half of a 3-sphere of radius 1 about the observer:  the point
//	at optical distance d lies in the same direction at proper distance χ, with sin χ = tanh d,
//	and the horizon d = ∞ is the equator χ = π/2.  In coordinates, the point (x, y, z, w) of
//	the hyperboloid w² - x² - y² - z² = 1 is the point (x, y, z, 1)/w of the unit 3-sphere.
//	The map keeps angles, and shrinks lengths at distance d by the factor 1/cosh d.
//
//	Weeks' program gives an object the same shape in the optical geometry wherever it is,
//	so its image's size falls off as 1/sinh d.  In the de Sitter view an object keeps
//	its shape in the proper geometry instead, so its image's size falls off as 1/tanh d,
//	and never gets smaller than the object's own size in radians.
//
//	A draw of such objects in a hyperbolic space (GPU_DE_SITTER_PROPER_SIZE) has one instance
//	for each object, and the instance's matrix is the object's placement in the proper geometry,
//	a rotation of the 3-sphere (see DeSitterProperPlacement() in CurvedSpacesDirichlet.c).
//	A vertex at (x, y, z, w) in the object's own coordinates, where the object's center
//	is (0, 0, 0, 1), is the point (x, y, z, √(w² - x² - y² - z²)) of the 3-sphere, just as
//	for an object centered on the observer, and the placement takes that point to the vertex's
//	place U.  The vertex is then drawn where the optical geometry has the point U, at
//	(U.x, U.y, U.z, |U|), so that the usual projection puts the objects, the walls and
//	everything else into one picture with one depth.  The walls, the vertex figures and
//	the observer's images are drawn as before.  The part of an object beyond the horizon,
//	where U.w < 0, is clipped away.
//
//	Which objects to draw is the renderer's work:  CollectDeSitterObjects() chooses them
//	(since version 6.3.2 every object of the tiles drawn;  versions 6.2 to 6.3.1 kept
//	1/(z + 1)³ of them).
//
//	A spherical space is de Sitter's elliptical space, and its geometry is already
//	the proper one.  There the view draws the space out to the horizon at distance π/2,
//	where the renderer's projection matrix puts the far clipping plane, with
//	z + 1 = 1/cos d and D_L = sin d.
//
//	In both kinds of space an object that keeps its proper size gets no inverse-square factor.
//	With D_L = tanh d (or sin d) its light falls off exactly as the area of its image does,
//	so its surface brightness stays the same.  Point sources keep the inverse-square law.
//	(Since version 6.3.9 no placement's object gets the factor in any view:  see GPU_PLACEMENT_OBJECTS.)

static float4 DeSitterProperPoint(
	float4	aPoint)	//	in the object's own coordinates, where the object's center is (0, 0, 0, 1)
{
	return float4(aPoint.xyz, sqrt(max(aPoint.w * aPoint.w - dot(aPoint.xyz, aPoint.xyz), 0.0f)));
}

static float DeSitterDistance(
	float4	aProperPosition)	//	a point U of the 3-sphere, in the observer's coordinates
{
	float	theNorm;

	//	The optical distance d of the point U, for the depth cues:  cosh d = |U| / U.w.
	//	At the horizon and beyond it, a distance past every image that the program draws.
	theNorm = length(aProperPosition);

	return (aProperPosition.w > 1.0e-7f * theNorm ?
				acosh(max(theNorm / aProperPosition.w, 1.0f)) :
				17.0f);
}

//	Added December 2026 (version 6.2):  a fragment's own distance from the observer, from
//	the positions that the vertex function passes on (see VertexOutput).  The rasterizer
//	interpolates them along the straight lines of the four coordinates, and a point's distance
//	doesn't depend on the scale of its coordinates, so the functions that give a vertex's
//	distance give the fragment's too, exactly, wherever in its triangle the fragment lies.
static float FragmentDistance(
	float4	aViewPosition,
	float4	aModelPosition)
{
	if (dot(aModelPosition, aModelPosition) == 0.0f)	//	an object of the de Sitter view, in the proper geometry
		return DeSitterDistance(aViewPosition);

	return ViewDistance(aViewPosition, aModelPosition);
}

//	The elliptical galaxy in the de Sitter view (see EllipticalGalaxyVertex() above):
//	the disk of radius ρ about the galaxy's center, perpendicular to the line of sight,
//	in the proper geometry.  There the galaxy is a ball of radius asin(tanh ρ),
//	and the disk is {c + tan(asin(tanh ρ)) (u e1 + v e2)} = {c + sinh ρ (u e1 + v e2)}
//	in projective coordinates, for the unit vector c at the galaxy's center.  The line of sight
//	from the observer at (0, 0, 0, 1) is a great circle through c, so e1 and e2 have the form
//	(e, 0) with e a unit vector of 3-space perpendicular to the galaxy's direction.
static float4 DeSitterGalaxyVertex(
	float4	aCenter,		//	the galaxy's center in the proper geometry, in the observer's coordinates
	float4	anAxis,			//	the galaxy's short axis there
	float3	aCorner,		//	(u, v, radius)
	float	aFlattening)	//	the galaxy's axis ratio, 1 for a round galaxy
{
	float3	theDirection,
			theWeights,
			theSky,
			e1,
			e2;
	float	theNormSquared,
			theLengthSquared,
			theTangentSquared,
			theSin2,
			theRatio;

	//	The galaxy's direction on the sky.
	theNormSquared		= dot(aCenter, aCenter);
	theLengthSquared	= dot(aCenter.xyz, aCenter.xyz);
	theDirection		= (theLengthSquared > 1.0e-20f * theNormSquared ?
							aCenter.xyz * rsqrt(theLengthSquared) :
							float3(0.0f, 0.0f, 1.0f));

	//	Two unit vectors perpendicular to it and to each other,
	//	from the coordinate axis least aligned with it.
	theWeights = abs(theDirection);
	if (theWeights.x <= theWeights.y && theWeights.x <= theWeights.z)
		e1 = float3(1.0f, 0.0f, 0.0f);
	else
	if (theWeights.y <= theWeights.z)
		e1 = float3(0.0f, 1.0f, 0.0f);
	else
		e1 = float3(0.0f, 0.0f, 1.0f);
	e1 = normalize(e1 - dot(e1, theDirection) * theDirection);
	e2 = cross(theDirection, e1);

	//	A flattened galaxy looks like an ellipse whose short axis lies along anAxis's direction
	//	on the sky, with axis ratio sqrt(cos² i + q² sin² i), i the angle between anAxis and
	//	the line of sight (see EllipticalGalaxyVertex()).  The part of anAxis tangent to the
	//	3-sphere at the galaxy has length² <a, a> - <a, c>², and its part across the line of
	//	sight is the part of its first three coordinates perpendicular to the galaxy's direction.
	theRatio = 1.0f;
	if (aFlattening < 0.999f)
	{
		theSky				= anAxis.xyz - dot(anAxis.xyz, theDirection) * theDirection;
		theTangentSquared	= dot(anAxis, anAxis)
							- dot(anAxis, aCenter) * dot(anAxis, aCenter) / max(theNormSquared, 1.0e-20f);
		theSin2				= min(dot(theSky, theSky) / max(theTangentSquared, 1.0e-20f), 1.0f);
		if (theSin2 > 1.0e-6f)
		{
			e2			= normalize(theSky);
			e1			= cross(e2, theDirection);
			theRatio	= sqrt(clamp(1.0f - theSin2 + aFlattening * aFlattening * theSin2, 0.0f, 1.0f));
		}
	}

	//	The vertex of the disk, in projective coordinates.
	return float4(
		aCenter.xyz + sqrt(theNormSquared) * sinh(aCorner.z) * (aCorner.x * e1 + theRatio * aCorner.y * e2),
		aCenter.w);
}

//	Added December 2026 (version 6.3.1):  the reversed depth of a hyperbolic space.
//
//	The projection matrix (MakeProjectionMatrix() in CurvedSpacesProjection.c) gives a point
//	at (x, y, z, w) in the observer's coordinates the depth (b z - a w)/z = (n - w/z)/(n - f),
//	with n = 512 and f = 0.5 in a hyperbolic space.  Along a line of sight at angle θ from
//	the center of the view, w/z = coth(d)/cos θ comes within about 2 e^(-2d) of its limit,
//	so beyond a distance of about 5 the depths of everything farther round to the same few
//	32-bit numbers near 0.99902.  The depth test can then no longer tell which image is in front.
//	In a wide view that goes unseen, since distant images are too small, but in a narrow one
//	the far sides of distant objects, and the objects behind them, show through in triangular
//	shards that flicker as the view moves.
//
//	The reversed depth (w - z)/((n - 1) z) = (w/z - 1)/(n - 1) is 1 at the same near plane,
//	w = n z, and falls towards 0 along every line of sight, where 32-bit numbers are dense,
//	so it keeps about the same relative precision, near 10⁻⁷, at every distance.  It orders
//	the points of a line of sight the other way round, so the depth test keeps the greater
//	depth and the depth buffer starts at 0 (see -usesReversedDepthInSpace: in the renderer).
//	Like the usual depth it is a function of w/z alone, which is linear across a triangle
//	on the screen, so the rasterizer interpolates it exactly.
//
//	That precision needs w - z without the digits that are lost when two 32-bit numbers
//	of size cosh d are subtracted.  So the renderer gives every matrix of the tiling group
//	w - z in place of w, worked out in 64 bits from the whole matrix (see
//	ConvertTileViewMatrixToSIMD() in CurvedSpacesProjection.c), and the vertex functions
//	add z back for everything else that they do (UnshearedMatrix() below).  The images'
//	places on the screen, which depend on x, y and z alone, don't change at all.
//
//	uniforms.itsReversedDepth is 1/(n - 1) in a hyperbolic space and 0 in the others,
//	which keep the usual depth.  The de Sitter view's own instances (GPU_DE_SITTER_PROPER_SIZE)
//	come with plain matrices, and each of their points is drawn at (U.x, U.y, U.z, |U|),
//	U being its place in the proper geometry (see "The de Sitter view" above).  Near the
//	horizon, straight ahead, |U| and U.z agree in more digits than a float holds, so their
//	w - z is taken as (|U|² - U.z²) / (|U| + U.z) = (U.x² + U.y² + U.w²) / (|U| + U.z),
//	which loses none (see DeSitterReversedW()).
static float4x4 UnshearedMatrix(
	float4x4	aMatrix)	//	gives w - z in place of w
{
	aMatrix[0].w += aMatrix[0].z;
	aMatrix[1].w += aMatrix[1].z;
	aMatrix[2].w += aMatrix[2].z;
	aMatrix[3].w += aMatrix[3].z;

	return aMatrix;
}

static float DeSitterReversedW(
	float4	aProperPosition)	//	U, a point of the de Sitter view's proper geometry, drawn at (U.xyz, |U|)
{
	//	w - z of the point as it is drawn, |U| - U.z, without the loss of digits where U.z
	//	is nearly |U|.  Where U.z ≤ 0 (behind the observer, where nothing shows) no digits
	//	are lost either way, and |U| + U.z may be 0.
	float	theNorm = length(aProperPosition);

	return (aProperPosition.z > 0.0f ?
				(aProperPosition.x * aProperPosition.x
				 + aProperPosition.y * aProperPosition.y
				 + aProperPosition.w * aProperPosition.w) / (theNorm + aProperPosition.z) :
				theNorm - aProperPosition.z);
}

//	Added December 2026 (version 6.3.9):  the steady dots.
//
//	An image larger than a pixel keeps its light per pixel as it shrinks (see GPU_PLACEMENT_OBJECTS),
//	so its light falls as its area does.  Drawn as a mesh, an image smaller than a pixel shows only
//	where its triangles cover some of the pixel's four samples:  right on average, but in quarter steps
//	that come and go as it moves or turns, so distant images twinkle.  So a draw of a placement's objects
//	with a light model (itsDotLight, see GPU_DOT_LIGHT_NONE) shares the light of each image whose radius
//	on the screen r is less than GPU_DOT_START_RADIUS_PX between its mesh and a steady dot, a Gaussian
//	sprite with all of the image's light.  The dot's share w rises smoothly from 0 there to 1 at
//	GPU_DOT_FULL_RADIUS_PX (for a glow, whose radius is the edge of its King profile, from
//	GPU_DOT_GLOW_START_RADIUS_PX to GPU_DOT_GLOW_FULL_RADIUS_PX), and the mesh keeps the rest,
//	1 - w, through its depth cue;  it is left out once w = 1.  The renderer draws the dots after
//	the meshes, the same instances with the same data, with pipelines made with gDotMode, for which
//	this vertex function puts the vertices of a dot's mesh (the dot quad, or a glow's own 16-gon)
//	around the image's center, and CurvedSpacesDotFragmentFunction() shades them.
//
//	The image's size and light are worked out at its center, to first order:  the object's own axes,
//	which the placement, the variety and itsDotFrame take to tangent vectors at its center, and from
//	there to the screen along the two directions across the line of sight, in pixels per unit length
//	(DotScreenStep()).  That gives the 2 x 3 matrix G from the object's own units to pixels.  Its largest
//	stretch times the object's radius is r, and the cross product N of its rows points along the line
//	of sight, with length the area on the screen of a unit area of the object seen face-on.  The light
//	is then |N| times the light seen from that direction, in the object's own units without perspective,
//	which the light table holds (see GPU_DOT_LIGHT_NONE):  |N.z| L for a flat galaxy, a sum over the
//	faces for Earth's coarsest mesh, a grid of directions for its finer ones and the gyroscope.
//	In perspective an object's nearer parts look larger and its farther ones smaller, which in a hyperbolic
//	space doesn't go away with distance, so that light is then corrected by the image's depth slope b
//	(for a flat image) or by 1/D (for a solid one), as GPU_DOT_LIGHT_NONE describes.
//	A glow's light is its color times the King profile's light over its disk, times the area of the
//	disk's image.  The work is done in the tile's coordinates, as for the elliptical galaxy, so it keeps
//	its precision far out.
//
//	The dot has the depth cue, redshift color and tint that its image has at its center, and on a white
//	background fades towards white as the mesh does.  Its light, w times all that, is spread over the
//	pixels by a Gaussian of radius σ = r/√2, whose peak is the mean brightness of a disk of radius r
//	(for a glow σ = 0.176 r, whose peak is the King profile's center), but no less than
//	GPU_DOT_MIN_SIGMA_PX, so that its light hardly changes with its place in its pixel.
//	The dots add their light (alpha 0 on a black background) and hide nothing behind them, which is
//	right to first order for images smaller than a pixel.  A solid object's dot takes the depth of
//	the object's nearest point, so that its own fading mesh doesn't hide it.
//
//	A color buffer of 8 bits a channel keeps no light below about half a step, so a faint dot spread
//	over a few pixels would be lost there.  So when a dot's light at its center would be less than
//	the renderer's itsDotLeastPeak, a share p of such dots is drawn, p times brighter, so that their
//	light adds up on average;  each object's random number is fixed (see DotRandom()), so that
//	the dots that show stay steady.

//	A dot's image:  where it is and how large.
struct DotShapeData
{
	float	itsRadiusPx;	//	the image's radius on the screen, in pixels (0 if it isn't in front of the observer)
	float4	itsCenter,		//	the image's center, in the tile's coordinates, on the sphere or hyperboloid
			itsBase,		//		and its clip coordinates
			itsDepthPoint;	//	the point whose depth the dot takes, in the tile's coordinates
	float3	itsAxis;		//	a solid object:  N, towards the observer, in the object's own axes
	float	itsArea;		//	a glow:  the area on the screen of the image of its unit disk, in pixels²
	float3	itsRowX,		//	a solid object:  G's rows, the screen's pixels per unit along the object's own axes
			itsRowY,
			itsDepthSlope;	//		b, the clip w's change per unit along its own axes over the center's clip w
	float	itsInverseDistance;	//		and 1/D, D being the observer's distance in the projective model, in its own units
};

//	A dot's light, before its depth cue, redshift and tint.
struct DotLightData
{
	float4	itsLight;		//	red, green, blue (premultiplied, linear) and alpha, summed over the image, in pixels
	float	itsMax;			//	the sum of the largest of each fragment's red, green and blue
};

static bool DotsAvailable(
	constant ObjectPlacementData		&placement,
	constant CurvedSpacesUniformData	&uniforms)
{
	//	The full clipping box only (not a spherical space's front and back halves),
	//	and not the Shape of Space figures.
	return placement.itsDotLight != GPU_DOT_LIGHT_NONE
		&& uniforms.itsImageWidthPx > 0.0f
		&& uniforms.itsImageHeightPx > 0.0f
		&& gShapeOfSpaceFigure == 0
		&& (gFogAndClipBoxType == ShaderSphericalFogBoxFull
		 || gFogAndClipBoxType == ShaderEuclideanFogBoxFull
		 || gFogAndClipBoxType == ShaderHyperbolicFogBoxFull
		 || gFogAndClipBoxType == ShaderNoFogBoxFull);
}

static float4x4 DotProjection(
	constant CurvedSpacesUniformData	&uniforms)
{
	//	The dots are drawn in the full clipping box only (see DotsAvailable()).
	return uniforms.itsProjectionMatrixForBoxFull;
}

static float2 DotScreenStep(
	float4	aBase,			//	a point's clip coordinates, with w > 0
	float4	aStep,			//	their change for a unit step
	float2	aHalfImage)		//	half the image's width and height, in pixels
{
	//	The point's move on the screen, in pixels:  the derivative of (aBase + t aStep).xy / (aBase + t aStep).w at t = 0.
	return aHalfImage * (aStep.xy * aBase.w - aBase.xy * aStep.w) / (aBase.w * aBase.w);
}

static float DotLargestStretch(
	float	a,	//	the Gram matrix [a b; b c] of a matrix's two rows
	float	b,
	float	c)
{
	//	The matrix's largest singular value.
	float	h = 0.5f * (a - c);

	return sqrt(max(0.5f * (a + c) + sqrt(h * h + b * b), 0.0f));
}

static float DotWeight(
	float	aRadiusPx,	//	the image's radius on the screen
	float	aStart,		//	where the dot starts to take over
	float	aFull)		//	where it has all the light
{
	//	The dot's share of the image's light:  0 for r ≥ aStart, rising smoothly to 1 at r ≤ aFull.
	float	t;

	t = clamp((aStart - aRadiusPx) / (aStart - aFull), 0.0f, 1.0f);

	return t * t * (3.0f - 2.0f * t);
}

static DotShapeData DotSolidShape(
	float4		aCenter,		//	the object's center, in the tile's coordinates
	float4		anAxis0,		//	its own axes there:  tangent vectors at its center
	float4		anAxis1,
	float4		anAxis2,
	float		aRadius,		//	the radius of its image's light, in its own units
	float		aReach,			//	the distance from its center to its farthest point, in projective coordinates
	float4x4	aTileToView,	//	the plain matrix
	float4x4	aProjection,
	float2		aHalfImage,
	float		aCurvature)
{
	DotShapeData				theShape;
	EllipticalGalaxyFrameData	theFrame;
	float2						j1,
								j2;
	float3						q1,
								q2,
								gx,
								gy,
								n;
	float						theSign;
	float4						theView;

	//	The line of sight, and two unit vectors across it, at the object's center (see EllipticalGalaxyFrame()).
	theFrame = EllipticalGalaxyFrame(aCenter, aTileToView, aCurvature, float4(0.0f, 0.0f, 1.0f, 0.0f), 1.0f);

	theShape.itsCenter		= theFrame.itsCenter;
	theShape.itsBase		= aProjection * (aTileToView * theFrame.itsCenter);
	theShape.itsDepthPoint	= theFrame.itsCenter + aReach * theFrame.itsToObserver;
	theShape.itsRadiusPx	= 0.0f;
	theShape.itsAxis		= float3(0.0f, 0.0f, 1.0f);
	theShape.itsArea		= 0.0f;
	theShape.itsRowX		= float3(0.0f);
	theShape.itsRowY		= float3(0.0f);
	theShape.itsDepthSlope	= float3(0.0f);
	theShape.itsInverseDistance	= 0.0f;
	if ( ! (theShape.itsBase.w > 0.0f) )	//	not in front of the observer
		return theShape;

	//	The screen's pixels per unit length along e1 and e2, and the object's axes' parts along them.
	j1 = DotScreenStep(theShape.itsBase, aProjection * (aTileToView * theFrame.itsE1), aHalfImage);
	j2 = DotScreenStep(theShape.itsBase, aProjection * (aTileToView * theFrame.itsE2), aHalfImage);
	q1 = float3(GalaxyDot(anAxis0, theFrame.itsE1, aCurvature), GalaxyDot(anAxis1, theFrame.itsE1, aCurvature), GalaxyDot(anAxis2, theFrame.itsE1, aCurvature));
	q2 = float3(GalaxyDot(anAxis0, theFrame.itsE2, aCurvature), GalaxyDot(anAxis1, theFrame.itsE2, aCurvature), GalaxyDot(anAxis2, theFrame.itsE2, aCurvature));

	//	G's rows, the image's radius, and N, made to point towards the observer.
	gx = j1.x * q1 + j2.x * q2;
	gy = j1.y * q1 + j2.y * q2;
	theShape.itsRadiusPx = aRadius * DotLargestStretch(dot(gx, gx), dot(gx, gy), dot(gy, gy));
	n = cross(gx, gy);
	theSign = n.x * GalaxyDot(anAxis0, theFrame.itsToObserver, aCurvature)
			+ n.y * GalaxyDot(anAxis1, theFrame.itsToObserver, aCurvature)
			+ n.z * GalaxyDot(anAxis2, theFrame.itsToObserver, aCurvature);
	theShape.itsAxis = (theSign >= 0.0f ? n : -n);

	//	For the perspective factor (see GPU_DOT_FLAT_GRID_SIDE):  b, and 1/D.  The observer is at the projective
	//	distance |xyz|/|w| of the center's place in the observer's own coordinates (d, tanh d or tan d),
	//	which is D times the length of the object's own unit (its axes all have the same length).
	theShape.itsRowX		= gx;
	theShape.itsRowY		= gy;
	theShape.itsDepthSlope	= float3(	(aProjection * (aTileToView * anAxis0)).w,
										(aProjection * (aTileToView * anAxis1)).w,
										(aProjection * (aTileToView * anAxis2)).w) / theShape.itsBase.w;
	theView = aTileToView * theFrame.itsCenter;
	theShape.itsInverseDistance = sqrt(max(GalaxyDot(anAxis0, anAxis0, aCurvature), 0.0f))
								* abs(theView.w) / max(length(theView.xyz), 1.0e-30f);

	return theShape;
}

static DotShapeData DotGlowShape(
	float4		aCenter,		//	the glow's center, in the tile's coordinates
	float		aRadius,		//	its radius, the edge of its King profile
	float4		anAxis,			//	its short axis
	float		aFlattening,	//		and its axis ratio
	float4x4	aTileToView,	//	the plain matrix
	float4x4	aProjection,
	float2		aHalfImage,
	float		aCurvature)
{
	DotShapeData				theShape;
	EllipticalGalaxyFrameData	theFrame;
	float						theTangent;
	float2						j1,
								j2;

	//	The disk that EllipticalGalaxyVertex() draws.
	theFrame = EllipticalGalaxyFrame(aCenter, aTileToView, aCurvature, anAxis, aFlattening);

	theShape.itsCenter		= theFrame.itsCenter;
	theShape.itsBase		= aProjection * (aTileToView * theFrame.itsCenter);
	theShape.itsDepthPoint	= theFrame.itsCenter;
	theShape.itsRadiusPx	= 0.0f;
	theShape.itsAxis		= float3(0.0f, 0.0f, 1.0f);
	theShape.itsArea		= 0.0f;
	theShape.itsRowX		= float3(0.0f);	//	a glow's disk faces the observer, so it needs no perspective factor
	theShape.itsRowY		= float3(0.0f);
	theShape.itsDepthSlope	= float3(0.0f);
	theShape.itsInverseDistance	= 0.0f;
	if ( ! (theShape.itsBase.w > 0.0f) )	//	not in front of the observer
		return theShape;

	//	The image of the unit disk (u, v) is S (u, v), with S's columns j1 and j2.
	theTangent	= CurvedTangent(aRadius, aCurvature);
	j1			= theTangent * DotScreenStep(theShape.itsBase, aProjection * (aTileToView * theFrame.itsE1), aHalfImage);
	j2			= (theTangent * theFrame.itsRatio) * DotScreenStep(theShape.itsBase, aProjection * (aTileToView * theFrame.itsE2), aHalfImage);
	theShape.itsRadiusPx	= DotLargestStretch(j1.x * j1.x + j2.x * j2.x, j1.x * j1.y + j2.x * j2.y, j1.y * j1.y + j2.y * j2.y);
	theShape.itsArea		= abs(j1.x * j2.y - j1.y * j2.x);

	return theShape;
}

static float2 DotOctahedronPoint(
	float3	v)	//	a direction
{
	//	The point (u, w) of the square [-1, 1]² that the octahedron |x| + |y| + |z| = 1 unfolds to
	//	(as OctahedronPoint() in make-dot-light.py):  the upper half (z ≥ 0) to the diamond
	//	|u| + |w| ≤ 1, the lower half folded out to the corners.
	float3	p;

	p = v / max(abs(v.x) + abs(v.y) + abs(v.z), 1.0e-30f);
	if (p.z < 0.0f)
		return float2(	(1.0f - abs(p.y)) * (p.x >= 0.0f ? 1.0f : -1.0f),
						(1.0f - abs(p.x)) * (p.y >= 0.0f ? 1.0f : -1.0f));
	else
		return float2(p.x, p.y);
}

static DotLightData DotFacesLight(
	const device float4	*dotLight,
	uint				aFirst,		//	the first face's place in the table
	uint				aCount,		//	the number of faces
	float3				v,			//	the unit vector towards the observer, in the object's own axes
	float				aKappa)		//	1/D, D the observer's distance in the projective model, in its own units
{
	//	The faces' light seen in perspective, at the scale of the object's center (see GPU_DOT_LARGEST_KAPPA):
	//	each face's light times (n.v - aKappa h) t^-3 (1 + 6 aKappa² v.S.v / t²), t = 1 - aKappa v.c, while the
	//	observer is in front of its plane (as FacesPerspectiveLight() in make-dot-light.py).  With aKappa = 0,
	//	the sum of max(0, n.v) L.
	DotLightData	theLight;
	uint			theFace,
					theEntry;
	float4			theNormal,
					theCenter,
					theMoments,
					theMoreMoments;
	float			theFront,
					t,
					vSv,
					theFactor;

	theLight.itsLight	= float4(0.0f);
	theLight.itsMax		= 0.0f;
	for (theFace = 0u; theFace < aCount; theFace++)
	{
		theEntry	= aFirst + GPU_DOT_FACE_ENTRIES * theFace;
		theNormal	= dotLight[theEntry];
		theCenter	= dotLight[theEntry + 2u];
		theFront	= dot(theNormal.xyz, v) - aKappa * theCenter.w;
		if (theFront > 0.0f)
		{
			theMoments		= dotLight[theEntry + 3u];
			theMoreMoments	= dotLight[theEntry + 4u];
			t			= max(1.0f - aKappa * dot(theCenter.xyz, v), 0.1f);	//	at least 0.4 for kappa up to GPU_DOT_LARGEST_KAPPA
			vSv			= v.x * v.x * theMoments.x + v.y * v.y * theMoments.y + v.z * v.z * theMoments.z
						+ 2.0f * (v.x * v.y * theMoments.w + v.x * v.z * theMoreMoments.x + v.y * v.z * theMoreMoments.y);
			theFactor	= theFront / (t * t * t) * (1.0f + 6.0f * aKappa * aKappa * vSv / (t * t));
			theLight.itsLight	+= theFactor * dotLight[theEntry + 1u];
			theLight.itsMax		+= theFactor * theNormal.w;
		}
	}

	return theLight;
}

static DotLightData DotGridPointLight(
	const device float4	*dotLight,
	uint				anEntry,	//	the grid point's place in the table
	float				aKappa)
{
	//	L0 + aKappa L1 + aKappa² L2 at the grid point (see GPU_DOT_LIGHT_GRID).
	DotLightData	theLight;
	float4			theMax;

	theMax				= dotLight[anEntry + 3u];
	theLight.itsLight	= dotLight[anEntry] + aKappa * (dotLight[anEntry + 1u] + aKappa * dotLight[anEntry + 2u]);
	theLight.itsMax		= theMax.x + aKappa * (theMax.y + aKappa * theMax.z);

	return theLight;
}

static float DotFlatPerspective(
	const device float4	*dotLight,
	uint				aBlock,		//	the image's block in the table
	float2				b)			//	the clip w's change per unit along the square's own x and y over its center's
{
	//	The flat image's perspective factor F(b) (see GPU_DOT_FLAT_GRID_SIDE):  the bilinear interpolation
	//	of log F at the four grid points around b, b taken to the grid's edge beyond it (as FlatGridLight()
	//	in make-dot-light.py).
	float	h,
			x,
			y,
			fx,
			fy,
			L[4];
	uint	i,
			j,
			k,
			n;

	h	= 2.0f * GPU_DOT_FLAT_GRID_REACH / float(GPU_DOT_FLAT_GRID_SIDE - 1);
	x	= (clamp(b.x, -GPU_DOT_FLAT_GRID_REACH, GPU_DOT_FLAT_GRID_REACH) + GPU_DOT_FLAT_GRID_REACH) / h;
	y	= (clamp(b.y, -GPU_DOT_FLAT_GRID_REACH, GPU_DOT_FLAT_GRID_REACH) + GPU_DOT_FLAT_GRID_REACH) / h;
	i	= uint(clamp(floor(x), 0.0f, float(GPU_DOT_FLAT_GRID_SIDE - 2)));
	j	= uint(clamp(floor(y), 0.0f, float(GPU_DOT_FLAT_GRID_SIDE - 2)));
	fx	= x - float(i);
	fy	= y - float(j);
	for (k = 0u; k < 4u; k++)
	{
		n		= (j + (k >> 1)) * GPU_DOT_FLAT_GRID_SIDE + i + (k & 1u);	//	the grid point's number
		L[k]	= dotLight[aBlock + 3u + n / 4u][n % 4u];
	}

	return exp((1.0f - fy) * ((1.0f - fx) * L[0] + fx * L[1]) + fy * ((1.0f - fx) * L[2] + fx * L[3]));
}

static float DotRatio(
	float	aNear,
	float	aFar)
{
	//	the faces' light in perspective over their light without (1 where that is 0)
	return (aFar > 0.0f ? aNear / aFar : 1.0f);
}

static DotLightData DotTableLight(
	constant ObjectPlacementData	&placement,
	const device float4				*dotLight,
	DotShapeData					aShape,		//	the dot's shape (see DotSolidShape())
	uint							aSlice)		//	a flat galaxy's image
{
	DotLightData	theLight,
					a,
					b,
					c,
					e,
					theNear,
					theFar;
	float			theScale,
					theKappa,
					theRadius,
					theFactor,
					x,
					y,
					fx,
					fy;
	float3			v;
	float2			theOctahedronPoint;
	float4			theHeader;
	uint			theImage,
					theEntry,
					theGrid,
					theFaces,
					m,
					i,
					j;

	theLight.itsLight	= float4(0.0f);
	theLight.itsMax		= 0.0f;
	theScale			= length(aShape.itsAxis);
	if ( ! (theScale > 0.0f) )
		return theLight;
	v			= aShape.itsAxis / theScale;
	theKappa	= min(aShape.itsInverseDistance, GPU_DOT_LARGEST_KAPPA);

	switch (placement.itsDotLight)
	{
		case GPU_DOT_LIGHT_FLAT:
			//	A flat square in the object's xy-plane:  its light seen face-on, times |N.z|,
			//	times its perspective factor F.
			theImage			= (placement.itsDotCount > 1u ? min(aSlice, placement.itsDotCount - 1u) : 0u);
			theEntry			= placement.itsDotFirst + GPU_DOT_FLAT_ENTRIES * theImage;
			theFactor			= abs(aShape.itsAxis.z) * DotFlatPerspective(dotLight, theEntry, aShape.itsDepthSlope.xy);
			theLight.itsLight	= theFactor * dotLight[theEntry];
			theLight.itsMax		= theFactor * dotLight[theEntry + 1u].x;
			break;

		case GPU_DOT_LIGHT_FACES:
			//	A convex mesh:  each face's light, in perspective.
			theLight			= DotFacesLight(dotLight, placement.itsDotFirst, placement.itsDotCount, v, theKappa);
			theLight.itsLight	*= theScale;
			theLight.itsMax		*= theScale;
			break;

		case GPU_DOT_LIGHT_GRID:
			//	The bilinear interpolation of the light at the four grid points around the direction
			//	(as GridPerspectiveLight() in make-dot-light.py), times the faces' light in perspective
			//	over their light without, if the grid has faces.
			theHeader			= dotLight[placement.itsDotFirst];
			theGrid				= placement.itsDotFirst + 1u;
			m					= max(placement.itsDotCount, 1u);
			theOctahedronPoint	= DotOctahedronPoint(v);
			x					= (theOctahedronPoint.x + 1.0f) * 0.5f * float(m);
			y					= (theOctahedronPoint.y + 1.0f) * 0.5f * float(m);
			i					= uint(clamp(floor(x), 0.0f, float(m - 1u)));
			j					= uint(clamp(floor(y), 0.0f, float(m - 1u)));
			fx					= x - float(i);
			fy					= y - float(j);
			a = DotGridPointLight(dotLight, theGrid + GPU_DOT_GRID_ENTRIES * ( j        * (m + 1u) + i     ), theKappa);
			b = DotGridPointLight(dotLight, theGrid + GPU_DOT_GRID_ENTRIES * ( j        * (m + 1u) + i + 1u), theKappa);
			c = DotGridPointLight(dotLight, theGrid + GPU_DOT_GRID_ENTRIES * ((j + 1u) * (m + 1u) + i     ), theKappa);
			e = DotGridPointLight(dotLight, theGrid + GPU_DOT_GRID_ENTRIES * ((j + 1u) * (m + 1u) + i + 1u), theKappa);
			theRadius			= theKappa * theHeader.x;
			theFactor			= theScale / (1.0f - min(theRadius * theRadius, 0.36f));
			theLight.itsLight	= theFactor * ((1.0f - fy) * ((1.0f - fx) * a.itsLight + fx * b.itsLight)
										 +        fy  * ((1.0f - fx) * c.itsLight + fx * e.itsLight));
			theLight.itsMax		= theFactor * ((1.0f - fy) * ((1.0f - fx) * a.itsMax   + fx * b.itsMax  )
										 +        fy  * ((1.0f - fx) * c.itsMax   + fx * e.itsMax  ));
			theFaces			= uint(theHeader.y);
			if (theFaces > 0u)
			{
				theEntry	= theGrid + GPU_DOT_GRID_ENTRIES * (m + 1u) * (m + 1u);
				theNear		= DotFacesLight(dotLight, theEntry, theFaces, v, theKappa);
				theFar		= DotFacesLight(dotLight, theEntry, theFaces, v, 0.0f);
				theLight.itsLight	*= float4(	DotRatio(theNear.itsLight.x, theFar.itsLight.x),
												DotRatio(theNear.itsLight.y, theFar.itsLight.y),
												DotRatio(theNear.itsLight.z, theFar.itsLight.z),
												DotRatio(theNear.itsLight.w, theFar.itsLight.w));
				theLight.itsMax		*= DotRatio(theNear.itsMax, theFar.itsMax);
			}
			break;

		default:
			break;
	}

	return theLight;
}

static float4 DotColor(
	DotLightData						aLight,
	float								aDepthCue,	//	see DepthCueFactor()
	float								aRedshift,	//	the redshift's color parameter t, negative for none
	half3								aTint,
	constant CurvedSpacesUniformData	&uniforms)
{
	//	The dot's light, premultiplied, as CurvedSpacesFragmentFunction() would have made the image's
	//	fragments, summed:  colored by redshift (the largest of each fragment's red, green and blue
	//	times the redshift's color), tinted, and dimmed by the depth cue or faded towards a white background.
	float3	theColor;
	float	theLight,
			theCue;

	if (aRedshift >= 0.0f)
		theColor = aLight.itsMax * float3(RedshiftColor(half(aRedshift), uniforms));
	else
		theColor = aLight.itsLight.rgb;
	theColor *= float3(aTint);

	theLight = float(RedshiftLightFactor(half(aRedshift), uniforms));
	if (uniforms.itsLightBackground != 0.0f)
	{
		theCue = min(aDepthCue, 1.0f) * theLight;
		return float4(theCue * theColor + float3((1.0f - theCue) * aLight.itsLight.a), aLight.itsLight.a);
	}
	else
	{
		return float4((aDepthCue * theLight) * theColor, 0.0f);
	}
}

static uint DotMix(uint x)
{
	//	A 32-bit integer hash (Chris Wellons's "lowbias32").
	x ^= x >> 16;
	x *= 0x7FEB352Du;
	x ^= x >> 15;
	x *= 0x846CA68Bu;
	x ^= x >> 16;
	return x;
}

static float DotRandom(
	uint	a,
	uint	b,
	uint	c)
{
	//	A number in [0, 1) fixed by a, b and c:  the tile's seed (see TileScatterSeed()),
	//	the object in its tile, and its placement with the center of the dot's mesh in its object,
	//	which is the same for all the dot's corners and differs for the galaxy cluster's galaxies.
	//	The quasar's three glows share its center and so their number:  a faint quasar's glows show
	//	nested, each only with those more likely to be drawn, and the likeliest first.
	return float(DotMix(a ^ DotMix(b ^ DotMix(c))) >> 8) * (1.0f / 16777216.0f);
}

//	Added December 2026 (version 6.3.10):  objects you are inside.
//
//	A partly transparent object is drawn from both sides, so from inside it fills the whole view
//	with its light, and the view shows nothing else.  (The opaque kinds, Earth and the gyroscope,
//	are drawn from the outside only:  their back faces are culled, and from inside them nothing
//	of them shows.)  So with the uniforms' itsInsideFade on, each part of such an object fades
//	as the observer comes inside the part's outline, the sphere about the part's center that
//	holds it, and is gone within GPU_FADE_INNER of the outline's radius R:  its premultiplied
//	color and alpha are scaled by smoothstep(GPU_FADE_INNER R, R, d), d being the observer's
//	distance from the part's center, in the space's own geometry (in a spherical space, from the
//	center or its antipode, whichever is nearer:  see FadeObserverDistance()).  The factor is exactly 1
//	at the outline and beyond, so everything outside an object's outline is drawn as before.
//	The draw's itsFadeMode says what its parts are (see GPU_FADE_NONE):  a square, Weeks' galaxy
//	or the irregular galaxy, whose outline passes through its corners;  the quasar's glows,
//	which fade as one inside its host galaxy's outline;  and each of the elliptical galaxy's and
//	the galaxy cluster's glows and the cluster's spirals on its own, so that inside a cluster
//	its galaxies still show around you, each fading only as you enter it.
//
//	The vertex function works the factor out once for each vertex, from the part's center and
//	outline, which are the same for all of the part's vertices, and multiplies the vertex's color
//	by it;  the fragment function's work is linear in that color, so the fragment's color and
//	alpha come out multiplied by it too.  Distances are taken where they keep their precision:
//	a part's radius from points in the tile's own coordinates, which are small, and the observer's
//	distance in the hyperbolic case as asinh of the length of the center's first three coordinates
//	on the hyperboloid, which stays precise both near the observer and far from it.
//	In the de Sitter view of a hyperbolic space an object keeps its shape in the proper geometry
//	(see "The de Sitter view" above), and there the distances are proper distances on its 3-sphere:
//	the observer's from the part's center, and the part's radius, which for a glow of radius ρ
//	in the object's own coordinates is asin(tanh ρ).

static float4 FadeUnitPoint(
	float4	aPoint,		//	a point of the space, in projective coordinates
	float	aCurvature)	//	+1, 0 or -1
{
	//	The same point on the unit 3-sphere, on the hyperboloid w² - x² - y² - z² = 1, or at w = 1.
	if (aCurvature > 0.5f)
		return aPoint * rsqrt(max(dot(aPoint, aPoint), 1.0e-30f));
	if (aCurvature < -0.5f)
		return aPoint * rsqrt(max(aPoint.w * aPoint.w - dot(aPoint.xyz, aPoint.xyz), 1.0e-30f));
	return aPoint * (1.0f / aPoint.w);
}

static float FadeDistance(
	float4	a,			//	two points, as FadeUnitPoint() gives them
	float4	b,
	float	aCurvature)
{
	//	The distance between the points, from their chord, which keeps its precision when
	//	they are close:  on the sphere the chord is 2 sin(d/2) and the sum 2 cos(d/2) long,
	//	and on the hyperboloid the chord's Minkowski length is 2 sinh(d/2).
	float4	theChord = a - b;

	if (aCurvature > 0.5f)
		return 2.0f * atan2(length(theChord), length(a + b));
	if (aCurvature < -0.5f)
		return 2.0f * asinh(0.5f * sqrt(max(dot(theChord.xyz, theChord.xyz) - theChord.w * theChord.w, 0.0f)));
	return length(theChord.xyz);
}

static float FadeObserverDistance(
	float4	aViewPoint,		//	a point in the observer's coordinates, the observer at (0, 0, 0, 1)
	float4	aTilePoint,		//	the same point in its tile's coordinates (unused in the de Sitter view)
	bool	aProperFlag,	//	aViewPoint is a point of the de Sitter view's proper geometry, a 3-sphere
	float	aCurvature)
{
	//	The observer's distance from the point.  The tiling group's matrices are isometries, so on
	//	the hyperboloid the point's norm is the one that its small tile coordinates give exactly,
	//	and there its first three coordinates are sinh d long.
	//
	//	On the 3-sphere it is the distance from the point or from its antipode, whichever is the
	//	shorter.  Every geodesic from the observer passes through the observer's antipode, the point
	//	halfway around the 3-sphere, so a part whose center lies within its radius of the antipode is
	//	seen in every direction, as one the observer is inside is, and fills the view in the same way.
	//	This is what fades the other images of an object the observer is inside, which the light
	//	makes by going the long way around the 3-sphere and which fill the view too:  in a space whose
	//	group holds the antipodal map, the object's own copy at the observer's antipode, and in the
	//	others the image that the renderer draws in the back hemisphere's pass, with the antipodal map.
	//	(In the de Sitter view's proper geometry every object lies within a quarter-turn of the observer,
	//	where the shorter distance is the point's own.)
	if (aProperFlag || aCurvature > 0.5f)
		return min(atan2(length(aViewPoint.xyz),  aViewPoint.w),
				   atan2(length(aViewPoint.xyz), -aViewPoint.w));
	if (aCurvature < -0.5f)
		return asinh(length(aViewPoint.xyz)
				   * rsqrt(max(aTilePoint.w * aTilePoint.w - dot(aTilePoint.xyz, aTilePoint.xyz), 1.0e-30f)));
	return length(aViewPoint.xyz) / aViewPoint.w;
}

//	A spiral's four corners, for GPU_FADE_SQUARES.
struct FadeSquareData
{
	float4	itsCorners[4];
};

static float InsideFade(
	uint			aFadeMode,		//	GPU_FADE_...
	float4			aVertex,		//	the vertex (a glow's:  its glow's center), in its tile's coordinates,
									//		or in the de Sitter view in the object's own coordinates
	FadeSquareData	aSquare,		//	GPU_FADE_SQUARES:  the four corners of the vertex's square, in the same coordinates
	float4			anObjectCenter,	//	the object's center, in the same coordinates
	float			aGlowRadius,	//	the glows' modes:  the outline's radius, in the space's own distance
	float4x4		aTileToView,	//	takes the tile's coordinates to the observer's (in the de Sitter view:  the
									//		3-sphere of the object's own coordinates to the proper geometry's)
	bool			aProperFlag,	//	an object of the de Sitter view (see "The de Sitter view" above)
	float			aCurvature)
{
	//	The factor that a part of an object takes as the observer comes inside it (see above):
	//	1 at its outline and beyond, 0 within GPU_FADE_INNER of the outline's radius.
	float4	theCenter,		//	the part's center
			theOutline;		//	a point of its outline (a square's corner)
	float	theRadius,
			theDistance,
			theCurvature;
	uint	i;

	switch (aFadeMode)
	{
		case GPU_FADE_SQUARE:			theCenter = anObjectCenter;	theOutline = aVertex;	break;
		case GPU_FADE_SQUARES:			theCenter = aVertex;		theOutline = aVertex;	break;	//	the center:  see below
		case GPU_FADE_OBJECT_GLOWS:		theCenter = anObjectCenter;	theOutline = aVertex;	break;
		case GPU_FADE_GLOWS:			theCenter = aVertex;		theOutline = aVertex;	break;
		default:						return 1.0f;
	}

	//	In the de Sitter view the points go to the proper geometry, where the distances are the 3-sphere's.
	theCurvature = (aProperFlag ? 1.0f : aCurvature);

	if (aFadeMode == GPU_FADE_SQUARES)
	{
		//	A spiral's center is the mean of its four corners, on the sphere or the hyperboloid, and its
		//	outline's radius is the distance to the farthest corner, the same for all four of its vertices,
		//	so that the square fades as one, however the object-size slider has stretched it.
		for (i = 0u; i < 4u; i++)
		{
			if (aProperFlag)
				aSquare.itsCorners[i] = aTileToView * DeSitterProperPoint(aSquare.itsCorners[i]);
			aSquare.itsCorners[i] = FadeUnitPoint(aSquare.itsCorners[i], theCurvature);
		}
		theCenter = FadeUnitPoint(aSquare.itsCorners[0] + aSquare.itsCorners[1] + aSquare.itsCorners[2] + aSquare.itsCorners[3],
								  theCurvature);
		theRadius = 0.0f;
		for (i = 0u; i < 4u; i++)
			theRadius = max(theRadius, FadeDistance(theCenter, aSquare.itsCorners[i], theCurvature));
	}
	else
	{
		if (aProperFlag)
		{
			theCenter	= aTileToView * DeSitterProperPoint(theCenter);
			theOutline	= aTileToView * DeSitterProperPoint(theOutline);
		}

		//	The outline's radius.
		if (aFadeMode == GPU_FADE_SQUARE)
			theRadius = FadeDistance(FadeUnitPoint(theCenter, theCurvature), FadeUnitPoint(theOutline, theCurvature), theCurvature);
		else
			theRadius = (aProperFlag ? asin(min(tanh(aGlowRadius), 1.0f)) : aGlowRadius);
	}
	if ( ! (theRadius > 0.0f) )
		return 1.0f;

	//	The observer's distance from the center.
	theDistance = (aProperFlag ?
					FadeObserverDistance(theCenter, theCenter, true, 1.0f) :
					FadeObserverDistance(aTileToView * theCenter, theCenter, false, aCurvature));

	return smoothstep(GPU_FADE_INNER * theRadius, theRadius, theDistance);
}

//	Added December 2026 (version 6.3.10):  wireframes.
//
//	With the uniforms' itsWireframe on, the renderer draws the meshes of the placements' objects
//	with the triangle fill mode MTLTriangleFillModeLines, which draws each triangle's three edges,
//	one pixel wide, in place of the triangle.  The vertex function then gives those draws' vertices
//	the line flag and the color of the lines, which the fragment function takes in place of the
//	object's image:  on a black background the hue of the vertex's color at full brightness
//	(white where it has none), and on a white one black.  The depth cues, the redshift colors,
//	the object's tint and the fade of objects you are inside apply to the lines as they do to
//	the images.  The lines are opaque, on either background:  where a line is drawn, it covers what
//	lies behind it (it doesn't add its light, as the steady dots and the stars do on black), so that
//	where many lines meet, as at the center of an elliptical galaxy's fan of triangles, they don't
//	pile up into a bright spot.  The steady dots of images smaller than about two pixels stay dots,
//	and the walls, the vertex figures and your own images stay as they are.

static half4 WireframeColor(
	half4								aColor,		//	the vertex's color, premultiplied
	constant CurvedSpacesUniformData	&uniforms)
{
	half	theLargest;

	if (uniforms.itsLightBackground != 0.0f)
		return half4(0.0h, 0.0h, 0.0h, 1.0h);

	theLargest = max(aColor.r, max(aColor.g, aColor.b));
	if ( ! (theLargest > 0.0h) )
		return half4(1.0h);
	return half4(aColor.rgb / theLargest, 1.0h);
}

vertex VertexOutput CurvedSpacesVertexFunction(
	VertexInput							in				[[ stage_in							]],
	const device float4x4				*tilingGroup	[[ buffer(BufferIndexTilingGroup)	]],	//	includes view matrix (and antipodal map where appropriate)
	constant CurvedSpacesUniformData	&uniforms		[[ buffer(BufferIndexUniforms)		]],
	//	Added November 2026 (version 5):  several objects per tile (see ObjectPlacementData).
	const device float4x4				*placements		[[ buffer(BufferIndexPlacements)	]],
	const device uint					*tileSeeds		[[ buffer(BufferIndexTileSeeds)		]],
	constant ObjectPlacementData		&placement		[[ buffer(BufferIndexPlacementData)	]],
	const device uint2					*tileFills		[[ buffer(BufferIndexTileFills)		]],	//	version 6.1
	const device ObjectVarietyData		*variety		[[ buffer(BufferIndexVariety)		]],	//	version 6.1
	const device float4					*dotLight		[[ buffer(BufferIndexDotLight)		]],	//	version 6.3.9:  see "The steady dots"
	const device float4					*meshVertices	[[ buffer(BufferIndexMeshVertices)	]],	//	version 6.3.10:  see GPU_FADE_SQUARES
//	Modified November 2026:  uint instead of ushort, so a single draw call
//	can draw more than 65,535 tiles (needed for deep hyperbolic tilings).
	uint								iid				[[ instance_id						]],
	uint								vid				[[ vertex_id						]])	//	version 6.3.10
//	ushort								iid				[[ instance_id						]])
{
	VertexOutput	out;
	float4			theModelPosition,	//	added November 2026 (version 4)
					theTransformedPosition,
					theCenter,			//	added November 2026 (version 5)
					theLocalPosition,	//	added December 2026 (version 6.1) from here on
					theAxis,
					theProperPosition;	//	added December 2026 (version 6.2)
	float3			theCorner;
	float3x3		theTurn;
	float4x4		theTileToView;
	uint			theTile,
					theObject,
					theIndex,		//	added December 2026 (version 6.1):  the object's index in its tile
					theSeed,
					theEntry;		//	added December 2026 (version 6.1)
	half			theFogValue,
					theBrightness;	//	added November 2026 (version 5)
	half3			theTint;		//	added December 2026 (version 6.1)
	float			theDistance,	//	added November 2026 (version 3)
					theDepthCue,
					theRedshift,
					theLuminosity,	//	added December 2026 (version 6.1) from here on
					theFlattening;
	bool			theProperSizeFlag,	//	added December 2026 (version 6.2) from here on
					theDeSitterObject,
					theShearedFlag,		//	added December 2026 (version 6.3.1)
					thePlacementFlag,	//	added December 2026 (version 6.3.9) from here on
					theVarietyFlag,
					theDotFlag;
	DotShapeData	theDot;
	DotLightData	theDotLight;
	float4x4		theProjection;
	float4			theDotAxes[3],
					theDotColor,
					theDepthPosition;
	float3			theDotFrame[3];
	float2			theHalfImage,
					theOffset,
					theShift,
					theLightCenter;
	float			theDotWeight,
					theDotRadius,
					theReach,
					theSigma,
					thePeak,
					theShare,
					theDepth;
	uint			theDotSeed,
					i;
	FadeSquareData	theSquare;			//	added December 2026 (version 6.3.10) from here on
	float4			theObjectCenter;
	float			theFade,
					theGlowRadius;

	//	Added December 2026 (version 6.2):  does the draw's objects keep their proper size,
	//	and is this a hyperbolic space, where the vertex function has to put them in their places?
	//	(See "The de Sitter view" above.)
	theProperSizeFlag	= (placement.itsDeSitter & GPU_DE_SITTER_PROPER_SIZE) != 0u;
	theDeSitterObject	= theProperSizeFlag && uniforms.itsCurvature < -0.5f;
#if DE_SITTER_CLIPS_AT_HORIZON
	out.clipDistance	= 1.0f;
#endif
	out.lineFlag		= 0u;	//	version 6.3.10:  see "Wireframes" below

	//	Added December 2026 (version 6.3.9):  is this a draw of a placement's objects, which get
	//	no inverse-square factor in any view?  (See GPU_PLACEMENT_OBJECTS.)
	thePlacementFlag	= (placement.itsDeSitter & GPU_PLACEMENT_OBJECTS) != 0u;

	//	position
	
	//	Added November 2026 (version 5):  which tile, and where in it.
	if (placement.itsCount > 0)
	{
		theTile		= iid / placement.itsCount;
		theObject	= iid - theTile * placement.itsCount;
		theIndex	= theObject;
		if (placement.itsDifferentPerTile != 0)
		{
			theSeed		= tileSeeds[theTile];
			theObject	= ((theSeed & 0xFFFFu) + (placement.itsFirst + theObject) * (theSeed >> 16)) & (GPU_SCATTER_POOL_SIZE - 1);
		}
	}
	else
	{
		theTile		= iid;
		theObject	= 0;
		theIndex	= 0;
	}

	//	Added December 2026 (version 6.1):  an empty tile shows none of its objects,
	//	and a filled tile its own number of each kind several per tile.  An object left out
	//	goes outside the clipping box, so none of its triangles get drawn.
	if (placement.itsFillFlags != 0u
	 && ! TileShowsObject(tileFills[theTile], placement.itsFillFlags, placement.itsFillRow, theIndex))
	{
		out.position	= float4(4.0f, 4.0f, 2.0f, 1.0f);
		out.texCoords	= float3(0.0f);
		out.color		= half4(0.0h);
		out.depthCue	= 0.0h;
		out.redshift	= -1.0h;
		out.tint		= half3(1.0h);
		out.slice		= 0u;
		out.viewPosition	= float4(0.0f, 0.0f, 0.0f, 1.0f);	//	version 6.2
		out.modelPosition	= float4(0.0f, 0.0f, 0.0f, 1.0f);
		return out;
	}

	//	Added December 2026 (version 6.1):  the object's variety turns it and scales it
	//	about its center, and sets its luminosity, tint and (for an elliptical galaxy) flattening.
	theLocalPosition	= in.pos;
	theCorner			= in.tex;
	theAxis				= float4(0.0f, 0.0f, 1.0f, 0.0f);
	theLuminosity		= DrawLuminosity(placement);
	theTint				= half3(1.0h);
	theFlattening		= 1.0f;
	out.slice			= 0u;	//	version 6.1, step 8
	theVarietyFlag		= (placement.itsVarietyMode != GPU_VARIETY_NONE);	//	version 6.3.9
	if (placement.itsVarietyMode != GPU_VARIETY_NONE)
	{
		theEntry			= VarietyEntry(placement.itsVarietyMode, (placement.itsCount > 0 ? theObject : theIndex), theTile, tileSeeds);
		theTurn				= float3x3(	float3(variety[theEntry].itsMatrix[0], variety[theEntry].itsMatrix[1], variety[theEntry].itsMatrix[2]),
										float3(variety[theEntry].itsMatrix[3], variety[theEntry].itsMatrix[4], variety[theEntry].itsMatrix[5]),
										float3(variety[theEntry].itsMatrix[6], variety[theEntry].itsMatrix[7], variety[theEntry].itsMatrix[8]));
		theLocalPosition	= float4(theTurn * in.pos.xyz, in.pos.w);
		theAxis				= float4(theTurn[2] / max(variety[theEntry].itsSize, 1.0e-6f), 0.0f);
		theCorner.z			= in.tex.z * variety[theEntry].itsSize;	//	the elliptical galaxy's radius
		theLuminosity		*= variety[theEntry].itsLuminosity;
		theTint				= half3(variety[theEntry].itsTint[0], variety[theEntry].itsTint[1], variety[theEntry].itsTint[2]);
		if ((placement.itsVarietyMode & GPU_VARIETY_FLATTEN) != 0u)
			theFlattening = variety[theEntry].itsFlattening;
		out.slice			= min(variety[theEntry].itsVariant, (uint) (GPU_NUM_IRREGULAR_VARIANTS - 1));	//	version 6.1, step 8
	}

	if (placement.itsCount > 0)
	{
		theCenter	= placements[theObject] * theLocalPosition;
		theAxis		= placements[theObject] * theAxis;
	}
	else
		theCenter	= theLocalPosition;

	//	Added December 2026 (version 6.3.10):  for the fade of objects you are inside, the object's
	//	center, and in a mesh of squares the four corners of this vertex's square, which the vertex
	//	function reads from the mesh itself, turned and placed as this vertex is (see "Objects you are
	//	inside" above).  (The pipelines made with gDotMode draw a dot for each image and need neither.)
	theObjectCenter	= float4(0.0f, 0.0f, 0.0f, 1.0f);
	for (i = 0u; i < 4u; i++)
	{
		theSquare.itsCorners[i] = theCenter;
		if (placement.itsFadeMode == GPU_FADE_SQUARES && ! gDotMode)
		{
			theSquare.itsCorners[i] = meshVertices[GPU_MESH_VERTEX_WORDS * ((vid & ~3u) + i)];
			if (theVarietyFlag)
				theSquare.itsCorners[i] = float4(theTurn * theSquare.itsCorners[i].xyz, theSquare.itsCorners[i].w);
			if (placement.itsCount > 0)
				theSquare.itsCorners[i] = placements[theObject] * theSquare.itsCorners[i];
		}
	}
	if (placement.itsCount > 0)
		theObjectCenter = placements[theObject] * theObjectCenter;

	theTileToView = tilingGroup[theTile];

	//	Added December 2026 (version 6.3.1):  with the reversed depth the matrix gives w - z
	//	in place of w (see "The reversed depth" above), and all but the depth take the plain matrix.
	theShearedFlag = (uniforms.itsReversedDepth != 0.0f && ! theDeSitterObject);
	if (theShearedFlag)
		theTileToView = UnshearedMatrix(theTileToView);

	//	Added December 2026 (version 6.3.9):  the steady dots (see "The steady dots" above).
	//	How large is the image on the screen, and what share of its light goes to its dot?
	theDotFlag		= DotsAvailable(placement, uniforms) && ! theDeSitterObject;
	theDotWeight	= 0.0f;
	if (theDotFlag)
	{
		theProjection	= DotProjection(uniforms);
		theHalfImage	= 0.5f * float2(uniforms.itsImageWidthPx, uniforms.itsImageHeightPx);
		if (placement.itsDotLight == GPU_DOT_LIGHT_GLOWS)
		{
			//	Each glow of the mesh by itself, as the elliptical galaxy's disk is drawn.
			theDot			= DotGlowShape(theCenter, theCorner.z, theAxis, theFlattening,
								theTileToView, theProjection, theHalfImage, uniforms.itsCurvature);
			theDotWeight	= DotWeight(theDot.itsRadiusPx, GPU_DOT_GLOW_START_RADIUS_PX, GPU_DOT_GLOW_FULL_RADIUS_PX);
		}
		else
		{
			//	The object as a whole, about its center:  its own axes (itsDotFrame's columns) turned
			//	and scaled by its variety, and taken by its placement to its center in the tile.
			theReach = 0.0f;
			for (i = 0u; i < 3u; i++)
			{
				theDotFrame[i] = float3(placement.itsDotFrame[3u * i], placement.itsDotFrame[3u * i + 1u], placement.itsDotFrame[3u * i + 2u]);
				if (theVarietyFlag)
					theDotFrame[i] = theTurn * theDotFrame[i];
				theReach		= max(theReach, length(theDotFrame[i]));
				theDotAxes[i]	= float4(theDotFrame[i], 0.0f);
				if (placement.itsCount > 0)
					theDotAxes[i] = placements[theObject] * theDotAxes[i];
			}
			theDotRadius = placement.itsDotRadius;	//	a flat galaxy's light:  the radius within which nine tenths of it lie
			if (placement.itsDotLight == GPU_DOT_LIGHT_FLAT)
				theDotRadius = dotLight[placement.itsDotFirst
							 + GPU_DOT_FLAT_ENTRIES * (placement.itsDotCount > 1u ? min(out.slice, placement.itsDotCount - 1u) : 0u) + 1u].y;
			theDot			= DotSolidShape(
								(placement.itsCount > 0 ? placements[theObject] * float4(0.0f, 0.0f, 0.0f, 1.0f) : float4(0.0f, 0.0f, 0.0f, 1.0f)),
								theDotAxes[0], theDotAxes[1], theDotAxes[2], theDotRadius, 1.01f * placement.itsDotRadius * theReach,
								theTileToView, theProjection, theHalfImage, uniforms.itsCurvature);
			theDotWeight	= DotWeight(theDot.itsRadiusPx, GPU_DOT_START_RADIUS_PX, GPU_DOT_FULL_RADIUS_PX);
		}
		if ( ! (theDot.itsRadiusPx > 0.0f) )	//	not in front of the observer:  no dot
			theDotWeight = 0.0f;
	}

	//	The dot itself, in the pipelines made with gDotMode.
	if (gDotMode)
	{
		if ( ! theDotFlag || ! (theDotWeight > 0.0f) )
		{
			out.position	= float4(4.0f, 4.0f, 2.0f, 1.0f);	//	outside the clipping box:  no dot
			out.texCoords	= float3(0.0f, 0.0f, 1.0f);
			out.color		= half4(0.0h);
			out.depthCue	= 1.0h;
			out.redshift	= -1.0h;
			out.tint		= half3(1.0h);
			out.viewPosition	= float4(0.0f);
			out.modelPosition	= float4(0.0f);
			return out;
		}

		//	Its light, as the image's at its center.
		if (DepthCuesWanted())
		{
			theDistance	= ViewDistance(theTileToView * theDot.itsCenter, theDot.itsCenter);
			theDepthCue	= DepthCueFactor(theDistance, uniforms, theLuminosity, ! (theProperSizeFlag || thePlacementFlag));
			theRedshift	= RedshiftParameter(theDistance, uniforms);
		}
		else
		{
			theDepthCue	= 1.0f;
			theRedshift	= -1.0f;
		}
		if (placement.itsDotLight == GPU_DOT_LIGHT_GLOWS)
		{
			//	The glow's color (on a white background the elliptical galaxy's darker brown, as below),
			//	times the King profile's light over the unit disk, times the area of the disk's image.
			theBrightness				= max(in.col.r, max(in.col.g, in.col.b));
			theDotLight.itsLight		= (uniforms.itsLightBackground != 0.0f ?
											float4(float3(half3(0.40h, 0.25h, 0.10h) * theBrightness), float(theBrightness)) :
											float4(in.col));
			theDotLight.itsLight		*= GPU_DOT_KING_LIGHT * theDot.itsArea;
			theDotLight.itsMax			= max(theDotLight.itsLight.r, max(theDotLight.itsLight.g, theDotLight.itsLight.b));
			theSigma					= GPU_DOT_GLOW_SIGMA_PER_RADIUS * theDot.itsRadiusPx;
		}
		else
		{
			theDotLight	= DotTableLight(placement, dotLight, theDot, out.slice);
			theSigma	= GPU_DOT_SIGMA_PER_RADIUS * theDot.itsRadiusPx;
		}
		theSigma	= max(theSigma, GPU_DOT_MIN_SIGMA_PX);
		theDotColor	= theDotWeight * DotColor(theDotLight, theDepthCue, theRedshift, theTint, uniforms);

		//	A faint dot that the color buffer would lose:  drawn brighter, or left out, by its own fixed chance
		//	(which needs the tiles' own seeds, the same in every frame).
		if (uniforms.itsDotLeastPeak > 0.0f && placement.itsDotSeeds != 0u)
		{
			thePeak = (uniforms.itsLightBackground != 0.0f ?
						max(theDotColor.a - theDotColor.r, max(theDotColor.a - theDotColor.g, theDotColor.a - theDotColor.b)) :
						max(theDotColor.r, max(theDotColor.g, theDotColor.b)))
					/ (2.0f * M_PI_F * theSigma * theSigma);
			if (thePeak < uniforms.itsDotLeastPeak)
			{
				theShare	= thePeak / uniforms.itsDotLeastPeak;
				theDotSeed	= tileSeeds[theTile];
				if ( ! (DotRandom(theDotSeed,
								  theIndex + 0x10000u * theObject,
								  placement.itsFillRow + 0x100u * uint(int(floor(4096.0f * (in.pos.x + 3.0f * in.pos.y + 7.0f * in.pos.z))))
								 ) < theShare) )
				{
					out.position	= float4(4.0f, 4.0f, 2.0f, 1.0f);
					out.texCoords	= float3(0.0f, 0.0f, 1.0f);
					out.color		= half4(0.0h);
					out.depthCue	= 1.0h;
					out.redshift	= -1.0h;
					out.tint		= half3(1.0h);
					out.viewPosition	= float4(0.0f);
					out.modelPosition	= float4(0.0f);
					return out;
				}
				theDotColor /= theShare;
			}
		}

		//	Its vertex:  the dot quad's corner (±1, ±1), or a glow's 16-gon's, GPU_DOT_REACH σ from the center
		//	on the screen, at the depth of the object's nearest point (a glow's center).  A flat image's dot
		//	is centered on its light's center (u, v), which G takes to the screen.
		theOffset = in.tex.xy * (GPU_DOT_REACH * theSigma);
		theShift = float2(0.0f);
		if (placement.itsDotLight == GPU_DOT_LIGHT_FLAT)
		{
			theLightCenter	= dotLight[placement.itsDotFirst
							+ GPU_DOT_FLAT_ENTRIES * (placement.itsDotCount > 1u ? min(out.slice, placement.itsDotCount - 1u) : 0u) + 1u].zw;
			theShift		= float2(	dot(theDot.itsRowX.xy, theLightCenter),
										dot(theDot.itsRowY.xy, theLightCenter));
		}
		if ( ! ((theTileToView * theDot.itsDepthPoint).z > 0.0f) )	//	never for an image this small, but just in case
			theDot.itsDepthPoint = theDot.itsCenter;
		theDepthPosition = theTileToView * theDot.itsDepthPoint;
		if (uniforms.itsReversedDepth != 0.0f)	//	see "The reversed depth" above
			theDepth = uniforms.itsReversedDepth * (tilingGroup[theTile] * theDot.itsDepthPoint).w / theDepthPosition.z;
		else
			theDepth = (theProjection * theDepthPosition).z / (theProjection * theDepthPosition).w;
		out.position = float4(theDot.itsBase.xy + ((theOffset + theShift) / theHalfImage) * theDot.itsBase.w,
							  theDepth * theDot.itsBase.w,
							  theDot.itsBase.w);

		out.texCoords		= float3(theOffset.x, theOffset.y, theSigma);	//	the fragment's place relative to the center, in pixels, and σ
		out.color			= half4(0.0h);
		out.depthCue		= 1.0h;
		out.redshift		= -1.0h;
		out.tint			= half3(1.0h);
		out.viewPosition	= theDotColor;		//	the dot's light, for CurvedSpacesDotFragmentFunction()
		out.modelPosition	= float4(0.0f);
		return out;
	}

	//	The mesh is left out once its dot has all the light.
	if (theDotWeight >= 1.0f)
	{
		out.position	= float4(4.0f, 4.0f, 2.0f, 1.0f);
		out.texCoords	= float3(0.0f);
		out.color		= half4(0.0h);
		out.depthCue	= 0.0h;
		out.redshift	= -1.0h;
		out.tint		= half3(1.0h);
		out.viewPosition	= float4(0.0f, 0.0f, 0.0f, 1.0f);
		out.modelPosition	= float4(0.0f, 0.0f, 0.0f, 1.0f);
		return out;
	}

	//	Added November 2026 (version 4):  the elliptical galaxy's disk faces the observer.
	if (gEllipticalGalaxy && ! theDeSitterObject)	//	version 6.2:  see below for the de Sitter view
		theModelPosition = EllipticalGalaxyVertex(theCenter, theCorner, theTileToView, uniforms.itsCurvature, theAxis, theFlattening);
	else
		theModelPosition = theCenter;

	//	tilingGroup[...] holds the pre-computed product of the tiling matrix and the view matrix
	//	(and also the antipodal map, in the case of ShaderSphericalFogBoxBack).
	theTransformedPosition = theTileToView * theModelPosition;

	//	Added December 2026 (version 6.2):  an object that keeps its proper size in the de Sitter
	//	view of a hyperbolic space.  Here theTileToView is the object's placement in the proper
	//	geometry, and theCenter is the vertex (or the elliptical galaxy's center) in the object's
	//	own coordinates.  The vertex goes to its place in the proper geometry, and is drawn
	//	where the optical geometry has that place (see "The de Sitter view" above).
	theProperPosition = float4(0.0f, 0.0f, 0.0f, 1.0f);
	if (theDeSitterObject)
	{
		theProperPosition = theTileToView * DeSitterProperPoint(theCenter);
		if (gEllipticalGalaxy)
			theProperPosition = DeSitterGalaxyVertex(theProperPosition, theTileToView * float4(theAxis.xyz, 0.0f), theCorner, theFlattening);
		theTransformedPosition = float4(theProperPosition.xyz, length(theProperPosition));
#if DE_SITTER_CLIPS_AT_HORIZON
		out.clipDistance = theProperPosition.w;
#endif
	}

	//	Added December 2026 (version 6.2):  the positions that give each fragment its own distance
	//	(see VertexOutput and FragmentDistance()).
	out.viewPosition	= (theDeSitterObject ? theProperPosition : theTransformedPosition);
	out.modelPosition	= (theDeSitterObject ? float4(0.0f, 0.0f, 0.0f, 0.0f) : theModelPosition);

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

	//	Added December 2026 (version 6.3.1):  the reversed depth (see above).  Here out.position.w
	//	is the z of theTransformedPosition, and only the depth changes.
	if (uniforms.itsReversedDepth != 0.0f)
		out.position.z = uniforms.itsReversedDepth * (theShearedFlag ?
							(tilingGroup[theTile] * theModelPosition).w :
							DeSitterReversedW(theProperPosition));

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
		theDistance	= (theDeSitterObject ?
						DeSitterDistance(theProperPosition) :	//	version 6.2
						ViewDistance(theTransformedPosition, theModelPosition));
		theDepthCue	= DepthCueFactor(theDistance, uniforms, theLuminosity,
						! (theProperSizeFlag || thePlacementFlag));	//	version 6.0.1:  the luminosity (version 6.1:  the object's);  version 6.2:  the dimming (version 6.3.9:  none for any placement's objects)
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

		//	Added November 2026 (version 4):  on a white background the elliptical
		//	galaxy is drawn in a darker brown, so that it stands out.
		//	(Modified in version 5:  in proportion to the glow's brightness,
		//	the largest of its color components, for the galaxy cluster's glows.)
		if (gEllipticalGalaxy && uniforms.itsLightBackground != 0.0f)
		{
			theBrightness	= max(in.col.r, max(in.col.g, in.col.b));
			out.color		= half4(half3(0.40h, 0.25h, 0.10h) * theBrightness, theBrightness);
		}
	}

	//	Added November 2026 (version 3).  The Shape of Space figures above
	//	have already applied their fog, so they pass 1.
	out.depthCue = (gShapeOfSpaceFigure == 0 ? half(theDepthCue) : 1.0h);
	out.redshift = (gShapeOfSpaceFigure == 0 ? half(theRedshift) : -1.0h);
	out.tint	 = (gShapeOfSpaceFigure == 0 ? theTint : half3(1.0h));	//	version 6.1

	//	Added December 2026 (version 6.3.9):  while its dot takes over, the mesh keeps the rest
	//	of the light, 1 - w, fading towards the background color (see "The steady dots" above).
	//	(On a white background the fragment function takes the depth cue no higher than 1.)
	if (theDotWeight > 0.0f)
		out.depthCue = half((uniforms.itsLightBackground != 0.0f ? min(theDepthCue, 1.0f) : theDepthCue) * (1.0f - theDotWeight));

	//	Added December 2026 (version 6.3.10):  a wireframe's lines take the line color in place of
	//	the vertex's color (see "Wireframes" above).
	if (uniforms.itsWireframe != 0.0f && thePlacementFlag && gShapeOfSpaceFigure == 0)
	{
		out.lineFlag	= 1u;
		out.color		= WireframeColor(out.color, uniforms);
	}

	//	Added December 2026 (version 6.3.10):  a part of an object fades as the observer comes inside it
	//	(see "Objects you are inside" above).  The factor is exactly 1 outside the part's outline,
	//	where the color is left as it is.
	if (gShapeOfSpaceFigure == 0 && uniforms.itsInsideFade != 0.0f && placement.itsFadeMode != GPU_FADE_NONE)
	{
		theGlowRadius	= (placement.itsFadeMode == GPU_FADE_OBJECT_GLOWS ?
							placement.itsFadeRadius * (theVarietyFlag ? variety[theEntry].itsSize : 1.0f) :
							theCorner.z);
		theFade			= InsideFade(placement.itsFadeMode, theCenter, theSquare, theObjectCenter, theGlowRadius,
							theTileToView, theDeSitterObject, uniforms.itsCurvature);
		if (theFade < 1.0f)
			out.color *= half(theFade);
	}

	return out;
}

fragment half4 CurvedSpacesFragmentFunction(
	FragmentInput		in				[[ stage_in															]],
	constant CurvedSpacesUniformData	&uniforms	[[ buffer(BufferIndexUniforms) ]],	//	added November 2026 (version 3)
	texture2d<half>		plainTexture	[[ texture(TextureIndexPrimary), function_constant(gUsePlainTexture)]],
	texturecube<half>	cubeMapTexture	[[ texture(TextureIndexPrimary), function_constant(gUseCubeMap)		]],
	texture2d_array<half>	irregularTexture	[[ texture(TextureIndexPrimary), function_constant(gIrregularGalaxy)	]],	//	version 6.1, step 8
	sampler				textureSampler	[[ sampler(SamplerIndexPrimary)										]])
{
	half4	tmpTexelColor,
			tmpFragmentColor;
	half	theCue,		//	added November 2026 (version 3)
			theValue,
			theRedshift,	//	added December 2026 (version 6.2)
			theLight;

	//	Added December 2026 (version 6.3.10):  a wireframe's line takes its color from the vertex function
	//	alone, without the object's image (see "Wireframes" above).
	tmpTexelColor = half4(1.0h);
	if (in.lineFlag == 0u)
	{
		if (gUsePlainTextureSample)	//	modified November 2026 (version 4), was gUsePlainTexture
		{
			tmpTexelColor = plainTexture.sample(textureSampler, in.texCoords.xy);
		}
		if (gUseCubeMap)
		{
			tmpTexelColor = cubeMapTexture.sample(textureSampler, in.texCoords.xyz);
		}
		if (gIrregularGalaxy)	//	added December 2026 (version 6.1, step 8)
		{
			//	The image's light factor gives every image the same total light (see GPU_IRREGULAR_LIGHT_FACTORS);
			//	the alpha, the image's coverage, stays as it is.
			tmpTexelColor		= irregularTexture.sample(textureSampler, in.texCoords.xy, in.slice);
			tmpTexelColor.rgb	*= half(gIrregularLight[min(in.slice, (uint) (GPU_NUM_IRREGULAR_VARIANTS - 1))]);
		}
		if (gEllipticalGalaxy)	//	added November 2026 (version 4)
		{
			//	A glowing ball:  premultiplied white, times the King profile.
			theValue = EllipticalGalaxyGlow(dot(in.texCoords.xy, in.texCoords.xy));
			if (theValue <= 0.0h)
				discard_fragment();
			tmpTexelColor = half4(theValue);
		}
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

		//	Added December 2026 (version 6.2):  with "Black beyond the range" the redshift is the fragment's
		//	own, worked out from its own distance, so that the place where an image goes black is right
		//	at every point of a large triangle (see the note above RedshiftParameter()).
		//	Otherwise it is the one interpolated from the triangle's corners, as before.
		theRedshift = in.redshift;
		if (uniforms.itsRedshiftBlack != 0.0f && in.redshift >= 0.0h)
			theRedshift = half(RedshiftParameter(FragmentDistance(in.viewPosition, in.modelPosition), uniforms));

		//	Added November 2026 (version 3):  coloring by redshift.
		//	The image keeps its shading (the largest of its color components)
		//	but takes its hue from the redshift.
		if (theRedshift >= 0.0h)
		{
			theValue = max(tmpFragmentColor.r, max(tmpFragmentColor.g, tmpFragmentColor.b));
			tmpFragmentColor.rgb = theValue * RedshiftColor(theRedshift, uniforms);
		}

		//	Added December 2026 (version 6.1):  the object's tint (see ObjectVarietyData),
		//	of luminance 1, applied to the redshift's color when the redshift colors the image.
		tmpFragmentColor.rgb *= in.tint;

		//	Added November 2026 (version 3):  brightness, fog and inverse-square dimming
		//	(see DepthCueFactor()), fading towards the background color,
		//	black or white.  The colors carry premultiplied alpha,
		//	so the white background enters with weight alpha.
		//	(Added December 2026, version 6.2:  with "Black beyond the range" the image's light
		//	also fades as its redshift nears z_max;  theLight is 1 otherwise.)
		theLight = RedshiftLightFactor(theRedshift, uniforms);
		if (uniforms.itsLightBackground != 0.0f)
		{
			theCue = min(in.depthCue, 1.0h) * theLight;
			tmpFragmentColor.rgb = theCue * tmpFragmentColor.rgb
								 + half3((1.0h - theCue) * tmpFragmentColor.a);
		}
		else
		{
			tmpFragmentColor.rgb = (in.depthCue * theLight) * tmpFragmentColor.rgb;
		}
	}

	return tmpFragmentColor;
}


//	Added December 2026 (version 6.3.9):  a steady dot (see "The steady dots" above).
//	The pipelines made with gDotMode draw the dots with this fragment function, blending
//	premultiplied colors over what is there (on a black background, whose dots have alpha 0,
//	that adds their light), with the depth test but without writing the depth.
//	CurvedSpacesVertexFunction() passes the fragment's place relative to the dot's center,
//	in pixels, and σ in texCoords, and the dot's light in viewPosition (see VertexOutput).
struct DotFragmentInput
{
	float3	texCoords		[[ user(texcoords)		]];	//	(x, y, σ), in pixels
	float4	viewPosition	[[ user(viewposition)	]];	//	the dot's light, premultiplied, summed over its pixels
};

fragment half4 CurvedSpacesDotFragmentFunction(
	DotFragmentInput	in	[[ stage_in ]])
{
	float	theSigmaSquared;
	float4	theColor;

	//	The light that falls on this pixel:  a Gaussian of standard deviation σ about the dot's center,
	//	its integral 1.  (The share that lies more than GPU_DOT_REACH σ from the center, which the dot's
	//	mesh leaves out, is e^(-8) = 0.03% or less.)
	theSigmaSquared	= in.texCoords.z * in.texCoords.z;
	theColor		= in.viewPosition
					* (exp(-0.5f * dot(in.texCoords.xy, in.texCoords.xy) / theSigmaSquared) / (2.0f * M_PI_F * theSigmaSquared));

	//	A dot on a white background covers at most the whole pixel.
	if (theColor.a > 1.0f)
		theColor /= theColor.a;

	return half4(theColor);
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
	//	Added December 2026 (version 6.1, step 8):  a star's brightness and size, its sprite's size
	//	in pixels and its spikes (see StarIntensity() in CurvedSpacesGPUDefinitions.h).
	float	starBrightness	[[ user(starbrightness)	]];
	float	starSize		[[ user(starsize)		]];
	float	spritePx		[[ user(spritepx)		]];
	uint	spikes			[[ user(spikes), flat	]];
};

struct PointFragmentInput
{
	half4	color		[[ user(color)	]];
};

vertex PointVertexOutput CurvedSpacesPointVertexFunction(
	const device float4					*pointPositions	[[ buffer(BufferIndexVertexAttributes)	]],	//	in the tile's own coordinates
	const device float4x4				*tilingGroup	[[ buffer(BufferIndexTilingGroup)		]],	//	includes view matrix
	constant CurvedSpacesUniformData	&uniforms		[[ buffer(BufferIndexUniforms)			]],
	//	Added November 2026 (version 5):  each tile its own points (see ObjectPlacementData).
	const device uint					*tileSeeds		[[ buffer(BufferIndexTileSeeds)			]],
	constant ObjectPlacementData		&placement		[[ buffer(BufferIndexPlacementData)		]],
	const device uint2					*tileFills		[[ buffer(BufferIndexTileFills)			]],	//	version 6.1
	const device ObjectVarietyData		*variety		[[ buffer(BufferIndexVariety)			]],	//	version 6.1
	uint								vid				[[ vertex_id							]],
	uint								iid				[[ instance_id							]])
{
	PointVertexOutput	out;
	float4				theTransformedPosition,
						theProperPosition;	//	added December 2026 (version 6.2)
	float4x4			theTileToView;		//	added December 2026 (version 6.3.1)
	bool				theDeSitterObject,	//	added December 2026 (version 6.2)
						theShearedFlag;		//	added December 2026 (version 6.3.1)
	uint				thePoint,		//	added November 2026 (version 5)
						theSeed,
						theEntry;		//	added December 2026 (version 6.1)
	float				theDistance,
						theDepthCue,
						theRedshift,
						theLuminosity,	//	added December 2026 (version 6.1)
						theStarSize;	//	added December 2026 (version 6.1, step 8)
	half				theCue;
	half3				theColor,
						theTint;		//	added December 2026 (version 6.1)

	//	Added December 2026 (version 6.1):  an empty tile shows no points, and a filled tile
	//	its own number of each kind several per tile (see CurvedSpacesVertexFunction).
	if (placement.itsFillFlags != 0u
	 && ! TileShowsObject(tileFills[iid], placement.itsFillFlags, placement.itsFillRow, vid))
	{
		out.position		= float4(4.0f, 4.0f, 2.0f, 1.0f);
		out.pointSize		= 1.0f;
		out.color			= half4(0.0h);
		out.starBrightness	= 0.0f;	//	version 6.1, step 8
		out.starSize		= 1.0f;
		out.spritePx		= 1.0f;
		out.spikes			= GPU_SPIKES_NONE;
		return out;
	}

	//	Added November 2026 (version 5):  with itsDifferentPerTile, vertex vid is
	//	the tile's vid-th point of the pool in pointPositions.
	thePoint = vid;
	if (placement.itsDifferentPerTile != 0)
	{
		theSeed		= tileSeeds[iid];
		thePoint	= ((theSeed & 0xFFFFu) + (placement.itsFirst + vid) * (theSeed >> 16)) & (GPU_SCATTER_POOL_SIZE - 1);
	}

	//	Added December 2026 (version 6.1):  the object's variety sets its luminosity and tint,
	//	from the same entry as its glows' (see CurvedSpacesVertexFunction).
	theLuminosity	= DrawLuminosity(placement);
	theTint			= half3(1.0h);
	theStarSize		= 1.0f;
	if (placement.itsVarietyMode != GPU_VARIETY_NONE)
	{
		theEntry		= VarietyEntry(placement.itsVarietyMode, thePoint, iid, tileSeeds);
		theLuminosity	*= variety[theEntry].itsLuminosity;
		theTint			= half3(variety[theEntry].itsTint[0], variety[theEntry].itsTint[1], variety[theEntry].itsTint[2]);
		theStarSize		= variety[theEntry].itsSize;	//	version 6.1, step 8:  a star's size
	}

	//	Added December 2026 (version 6.2):  the point of an object in the de Sitter view of
	//	a hyperbolic space, where the instance's matrix is the object's placement in the proper
	//	geometry (see CurvedSpacesVertexFunction, and "The de Sitter view" above).
	theDeSitterObject	= (placement.itsDeSitter & GPU_DE_SITTER_PROPER_SIZE) != 0u
						&& uniforms.itsCurvature < -0.5f;

	//	Added December 2026 (version 6.3.1):  with the reversed depth the matrix gives w - z
	//	in place of w (see CurvedSpacesVertexFunction, and "The reversed depth" above).
	theTileToView	= tilingGroup[iid];
	theShearedFlag	= (uniforms.itsReversedDepth != 0.0f && ! theDeSitterObject);
	if (theShearedFlag)
		theTileToView = UnshearedMatrix(theTileToView);

	theTransformedPosition	= theTileToView * pointPositions[thePoint];

	theProperPosition	= float4(0.0f, 0.0f, 0.0f, 1.0f);
	if (theDeSitterObject)
	{
		theProperPosition		= theTileToView * DeSitterProperPoint(pointPositions[thePoint]);
		theTransformedPosition	= float4(theProperPosition.xyz, length(theProperPosition));
	}

	out.position			= uniforms.itsProjectionMatrixForBoxFull * theTransformedPosition;
	if (uniforms.itsReversedDepth != 0.0f)	//	version 6.3.1:  the reversed depth
		out.position.z = uniforms.itsReversedDepth * (theShearedFlag ?
							(tilingGroup[iid] * pointPositions[thePoint]).w :
							DeSitterReversedW(theProperPosition));
	out.pointSize			= (placement.itsPointSizePx > 0.0f ? placement.itsPointSizePx : uniforms.itsPointSizePx);	//	version 6.0.1:  each placement's

	//	Modified November 2026 (version 3):  brightness, fog and inverse-square dimming,
	//	as in CurvedSpacesVertexFunction.  For a point source, the dimming factor
	//	is the inverse-square law for its flux.
	if (DepthCuesWanted())
	{
		theDistance	= (theDeSitterObject ?
						DeSitterDistance(theProperPosition) :	//	version 6.2
						ViewDistance(theTransformedPosition, pointPositions[thePoint]));
		theDepthCue	= DepthCueFactor(theDistance, uniforms, theLuminosity, true);	//	version 6.0.1:  the luminosity (version 6.1:  the object's);  version 6.2:  a point source keeps the inverse-square law
		theRedshift	= RedshiftParameter(theDistance, uniforms);

		//	Added December 2026 (version 6.2):  with "Black beyond the range" the point's light,
		//	and a star's, fades as its redshift nears z_max (see RedshiftLightFactor()).
		if (uniforms.itsRedshiftBlack != 0.0f)
			theDepthCue *= float(RedshiftLightFactor(half(theRedshift), uniforms));
	}
	else
	{
		theDepthCue	= 1.0f;
		theRedshift	= -1.0f;
	}

	//	Added November 2026 (version 3):  the point's own color, white or by redshift.
	//	(Version 6.0.1:  or the placement's color, such as a quasar nucleus's blue-white.)
	if (theRedshift >= 0.0f)
		theColor = RedshiftColor(half(theRedshift), uniforms);
	else
	if (placement.itsPointColor[0] > 0.0f || placement.itsPointColor[1] > 0.0f || placement.itsPointColor[2] > 0.0f)
		theColor = half3(placement.itsPointColor[0], placement.itsPointColor[1], placement.itsPointColor[2]);
	else
		theColor = half3(1.0h);
	theColor *= theTint;	//	version 6.1:  the object's tint, if any

	//	Added December 2026 (version 6.1, step 8):  a star with diffraction spikes.  Its brightness,
	//	the depth cue, is not clipped at 1:  it sets the star's light and the reach of its spikes,
	//	and with them the size of its point sprite (see StarIntensity()).  The star's color goes
	//	to the fragment function as it is, its alpha saying which background the star is drawn on.
	out.starBrightness	= 0.0f;
	out.starSize		= 1.0f;
	out.spritePx		= out.pointSize;
	out.spikes			= GPU_SPIKES_NONE;
	if (placement.itsSpikes != GPU_SPIKES_NONE)
	{
		out.starBrightness	= max(theDepthCue, 0.0f);
		out.starSize		= max(placement.itsPointSizePx, 0.05f) * theStarSize;	//	a star's itsPointSizePx is its size factor
		out.spikes			= placement.itsSpikes;
		out.pointSize		= 2.0f * StarHalfSizePx(out.starBrightness, out.starSize);
		out.spritePx		= out.pointSize;
		if (uniforms.itsLightBackground != 0.0f && theRedshift < 0.0f)
			theColor = half3(0.0h);	//	black on white, as for the points
		out.color = half4(theColor, uniforms.itsLightBackground != 0.0f ? 1.0h : 0.0h);
		return out;
	}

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


//	Added December 2026 (version 6.1, step 8):  the star with diffraction spikes, a point sprite
//	whose pixels take the star's profile (see StarIntensity() in CurvedSpacesGPUDefinitions.h,
//	the code the test harness also runs).  The pipeline blends premultiplied colors:  on black
//	the star's light adds (alpha 0), on white the star darkens what lies behind it (alpha the
//	star's intensity, clipped at 1).

struct StarFragmentInput
{
	half4	color			[[ user(color)				]];
	float	starBrightness	[[ user(starbrightness)	]];
	float	starSize		[[ user(starsize)		]];
	float	spritePx		[[ user(spritepx)		]];
	uint	spikes			[[ user(spikes), flat	]];
};

fragment half4 CurvedSpacesStarFragmentFunction(
	StarFragmentInput	in			[[ stage_in		]],
	float2				pointCoord	[[ point_coord	]])
{
	float	x,
			y,
			theIntensity;
	half	theAlpha;

	x				= (pointCoord.x - 0.5f) * in.spritePx;	//	pixels to the right of the star's center
	y				= (0.5f - pointCoord.y) * in.spritePx;	//	pixels above it (point_coord runs down)
	theIntensity	= StarIntensity(x, y, in.starBrightness, in.starSize, in.spikes);
	if (theIntensity < 1.0f / 2048.0f)
		discard_fragment();

	if (in.color.a > 0.5h)	//	on white
	{
		theAlpha = half(min(theIntensity, 1.0f));
		return half4(in.color.rgb * theAlpha, theAlpha);
	}
	else					//	on black
	{
		return half4(in.color.rgb * half(min(theIntensity, 64.0f)), 0.0h);
	}
}


//	Added November 2026 (version 6.0.1):  the legend, a texture drawn in a rectangle
//	in the frame's bottom-left corner, after everything else (see -encodeLegendWithEncoder:…).

struct LegendVertexOutput
{
	float4	position	[[ position ]];
	float2	texCoords;
};

vertex LegendVertexOutput CurvedSpacesLegendVertexFunction(
	uint				vid		[[ vertex_id ]],
	constant float4		&aRect	[[ buffer(BufferIndexVertexAttributes) ]])	//	(x0, y0, x1, y1) in clip coordinates
{
	LegendVertexOutput	out;
	float2				theCorner;

	//	A triangle strip:  (0,0), (1,0), (0,1), (1,1).  The texture's first row is at its top.
	theCorner		= float2((vid & 1u) != 0u ? 1.0 : 0.0, (vid & 2u) != 0u ? 1.0 : 0.0);
	out.position	= float4(mix(aRect.xy, aRect.zw, theCorner), 0.0, 1.0);
	out.texCoords	= float2(theCorner.x, 1.0 - theCorner.y);

	return out;
}

fragment half4 CurvedSpacesLegendFragmentFunction(
	LegendVertexOutput	in			[[ stage_in ]],
	texture2d<half>		aTexture	[[ texture(TextureIndexPrimary) ]],
	sampler				aSampler	[[ sampler(SamplerIndexPrimary) ]])
{
	return aTexture.sample(aSampler, in.texCoords);	//	premultiplied alpha
}
