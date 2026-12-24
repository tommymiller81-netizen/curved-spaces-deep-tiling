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

static float4 EllipticalGalaxyVertex(
	float4		aCenter,		//	the galaxy's center, in the tile's coordinates
	float3		aCorner,		//	(u, v, radius)
	float4x4	aTileToView,	//	takes the tile's coordinates to the observer's
	float		aCurvature,		//	+1, 0 or -1
	float4		anAxis,			//	added December 2026 (version 6.1):  the galaxy's short axis, a tangent vector at aCenter
	float		aFlattening)	//		and its axis ratio, 1 for a round galaxy
{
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
	float	theRadius,
			theTangent,
			theRatio,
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

	//	The vertex of the disk, in projective coordinates.
	theRadius = aCorner.z;
	if (aCurvature > 0.5f)
		theTangent = tan(theRadius);
	else
	if (aCurvature < -0.5f)
		theTangent = tanh(theRadius);
	else
		theTangent = theRadius;

	return aCenter + theTangent * (aCorner.x * e1 + theRatio * aCorner.y * e2);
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
static bool TileShowsObject(
	uint2	aFillWord,		//	x the low 32 bits, y the high
	uint	aFillRow,		//	1 + the placement (ObjectSlot), or 0 for every object
	uint	anIndex)		//	the object's index in the tile
{
	uint	theSlot,
			theRow;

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
//	Modified November 2026:  uint instead of ushort, so a single draw call
//	can draw more than 65,535 tiles (needed for deep hyperbolic tilings).
	uint								iid				[[ instance_id						]])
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
					thePlacementFlag;	//	added December 2026 (version 6.3.9)

	//	Added December 2026 (version 6.2):  does the draw's objects keep their proper size,
	//	and is this a hyperbolic space, where the vertex function has to put them in their places?
	//	(See "The de Sitter view" above.)
	theProperSizeFlag	= (placement.itsDeSitter & GPU_DE_SITTER_PROPER_SIZE) != 0u;
	theDeSitterObject	= theProperSizeFlag && uniforms.itsCurvature < -0.5f;
#if DE_SITTER_CLIPS_AT_HORIZON
	out.clipDistance	= 1.0f;
#endif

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
	 && ! TileShowsObject(tileFills[theTile], placement.itsFillRow, theIndex))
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

	theTileToView = tilingGroup[theTile];

	//	Added December 2026 (version 6.3.1):  with the reversed depth the matrix gives w - z
	//	in place of w (see "The reversed depth" above), and all but the depth take the plain matrix.
	theShearedFlag = (uniforms.itsReversedDepth != 0.0f && ! theDeSitterObject);
	if (theShearedFlag)
		theTileToView = UnshearedMatrix(theTileToView);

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
	 && ! TileShowsObject(tileFills[iid], placement.itsFillRow, vid))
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
