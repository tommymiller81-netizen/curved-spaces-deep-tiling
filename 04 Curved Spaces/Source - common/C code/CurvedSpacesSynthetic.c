//	CurvedSpacesSynthetic.c
//
//	The synthetic deep field:  what a telescope would see in the space being viewed, if galaxies
//	like those around us filled it.
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.13).
//	See "Read Me - Deep Tiling.txt" and TermsOfUse.txt.
//
//
//	THE MODEL
//
//	Space is de Sitter's static universe, drawn as the rest of the program draws it:  in the
//	hyperbolic geometry in which light goes straight, with R = 1, tiled by copies of one tile.
//	An image at distance d has
//
//		redshift				z + 1 = cosh d
//		angular-size distance	R tanh d			(a length L across the line of sight spans L / (R tanh d))
//		luminosity distance		R tanh d			(the r₁ rule, the default)
//							or	R sinh d cosh d		(the metric's rule, when the Light tab says so)
//
//	Every tile holds the same galaxies, at places chosen at random.  Each has
//
//	-	a luminosity from the luminosity function of nearby galaxies in the Sloan survey
//		(Blanton et al. 2003, 10.1086/375776:  M* - 5 log h = -20.44, alpha = -1.05,
//		phi* = 0.0149 h³ per cubic megaparsec, in the r band shifted to z = 0.1),
//	-	a type, in the shares that Nakamura et al. 2003 (astro-ph/0212405, table 2) find at that luminosity,
//	-	a size from the sizes of nearby galaxies (Shen et al. 2003, 10.1046/j.1365-8711.2003.06740.x),
//		with their scatter,
//	-	a spectrum for its type, seen shifted to the red:  the colors of nearby galaxies from
//		Shimasaku et al. 2001 (astro-ph/0105401, table 1), and ultraviolet colors interpolated
//		between those in Gil de Paz et al. 2007 (astro-ph/0606440) and Quilley & de Lapparent 2022
//		(arXiv:2206.04707),
//	-	a direction in space, chosen at random.
//
//	Hubble's constant is 70 km/s per megaparsec (h = 0.7) in all of them.  Nothing evolves:
//	the galaxies at every redshift are today's.  Dust and gas between the galaxies are left out.
//
//	The measured numbers are per cubic megaparsec, so R, in megaparsecs, sets how many galaxies a
//	tile holds, how large they look and how bright.  Two rules place them:
//
//	-	Evenly through space:  as many galaxies in every cubic megaparsec of de Sitter's space.
//		At distance d his space holds 1/cosh³ d of the volume that the hyperbolic geometry shows,
//		so an image of a galaxy is drawn only if a random number of the galaxy's own, u in [0,1),
//		is less than 1/cosh³ d.
//	-	Evenly through the tiles:  every image is drawn.
//
//
//	HOW IT IS MADE
//
//	A tile may hold more than 10¹⁶ galaxies, so none is stored.  The galaxies come in layers, by
//	luminosity (one magnitude each) and by u (halving each time), and each layer has a grid of
//	cells in the tile's Klein coordinates, fine enough that a cell holds about one galaxy.
//	What a cell holds follows from random numbers that depend only on the cell, the layer and
//	the field's number, so it is the same in every tile and in every frame.  A frame opens only
//	the cells that the view can show (see CellMayShow()):  it halves the tile's bounding cube
//	again and again and drops each part that lies outside the view, outside the tile, or too far
//	for the layer's galaxies to be seen.  All of it is in double precision:  the view may be
//	0.01 degree wide.
//
//	Each galaxy is drawn as a sum of Gaussians (see gExponential and gDeVaucouleurs), which stay
//	Gaussians when the galaxy is tilted and when the telescope blurs it.  One whose center lies outside
//	the view, but that reaches into it, is drawn as the nearest direction in the view would have it
//	(see MakeGalaxy()).  The light of all galaxies adds up in floating point, in three colors.
//
//
//	THE PICTURE
//
//	The light becomes a picture as it did in the published picture of the Hubble Ultra Deep Field
//	(the Space Telescope Science Institute's, 2004), as far as that picture shows how it was made:
//	the same glow and grain of the sky, with black at the same place in them (see gSkyLevel), and
//	in each color a tone curve that bends toward white from the same value on (see SyntheticTone()).
//
//
//	THE STARTING VALUES
//
//	Two things keep the measured galaxies from looking like the real field.  No one R gives them both
//	the number in the Ultra Deep Field's catalog and the sizes that the picture shows, and
//	the real field's faint galaxies are bluer than today's.  So there are two sets of starting values
//	(see StartSyntheticSettings()), both with the R that matches the number:
//
//	-	The closest match to the picture makes every galaxy SYNTHETIC_CLOSEST_SIZE_FACTOR times as large as
//		those measured nearby, and gives the share SYNTHETIC_CLOSEST_YOUNG_SHARE of the light of spirals
//		and irregulars to young blue stars.  These two, and the weights of the three colors
//		(gBandWeights), are chosen to match the picture.  They are not measured.
//	-	The other keeps the measured sizes and colors.

#include "CurvedSpaces-Common.h"
#include "GeometryGamesUtilities-Common.h"
#include "GeometryGamesColorSpaces.h"
#include <math.h>
#include <float.h>
#include <stdlib.h>
#include <string.h>
#include <stdatomic.h>
#include <dispatch/dispatch.h>


#pragma mark -
#pragma mark Measured numbers

//	The field that "matched" matches (Beckwith et al. 2006, 10.1086/507302):  the Hubble Ultra Deep
//	Field's catalog of sources found in the 775 nm image, 10,040 in 11 square arcminutes.
//	Its depth for point sources is about 29th magnitude.
#define ULTRA_DEEP_FIELD_AREA		(11.0 * (PI/10800.0) * (PI/10800.0))	//	in steradians
												//	ULTRA_DEEP_FIELD_COUNT, 10040, is in CurvedSpaces-Common.h.
#define ULTRA_DEEP_FIELD_DEPTH		29.0

//	The full width at half maximum of stars in the Ultra Deep Field's images
//	is 0.084", 0.079" and 0.081" at 435, 606 and 775 nm (the same paper, section 3.3).
#define TELESCOPE_BLUR				0.081							//	arcseconds
#define ARCSECONDS_PER_RADIAN		(648000.0 / PI)
#define GAUSSIAN_WIDTH_PER_SIGMA	2.354820045030949				//	2 √(2 ln 2)

//	The luminosity function, for h = 0.7.
#define SCHECHTER_M_STAR			(-20.44 + 5.0 * -0.15490195998574317)	//	log₁₀ 0.7
#define SCHECHTER_ALPHA				(-1.05)
#define SCHECHTER_PHI_STAR			(0.0149 * 0.343)				//	per cubic megaparsec

//	The luminosity functions of the types.  Only their ratios are used, for the types' shares
//	at each luminosity;  the total number is the function's above.
static const struct
{
	double	itsPhiStar,		//	relative
			itsMStar,		//	for h = 0.7
			itsAlpha;
} gTypes[NUM_SYNTHETIC_CLASSES] =
{
	{0.47, -20.75 - 0.7745, -0.83},		//	E and S0
	{0.95, -20.30 - 0.7745, -1.15},		//	S0/a to Sb
	{0.43, -20.30 - 0.7745, -0.71},		//	Sbc to Sd
	{0.04, -20.00 - 0.7745, -1.90}		//	Im
};

//	The spectra:  AB magnitudes relative to 6230 Å at the wavelengths in gSpectrumLogs, with straight
//	lines in between on a scale of ln λ.  The points from 3540 Å on are the Sloan bands u, g, r, i, z.
//	No light comes from below 912 Å, where the galaxies' own hydrogen absorbs it.
#define NUM_SPECTRUM_POINTS			8
static const double	gSpectrumLogs[NUM_SPECTRUM_POINTS] =
{
	6.815639990074331,		//	ln  912, in ångströms
	7.333023014386481,		//	ln 1530
	7.727535110475448,		//	ln 2270
	8.171882006127820,		//	ln 3540
	8.470101583882387,		//	ln 4770
	8.737131611781498,		//	ln 6230
	8.939843124278502,		//	ln 7630
	9.119320973589014		//	ln 9130
};
static const double	gSpectra[NUM_SYNTHETIC_CLASSES][NUM_SPECTRUM_POINTS] =
{
	{7.20, 7.20, 5.90, 2.528, 0.795, 0.0, -0.397, -0.663},
	{4.54, 4.54, 3.80, 2.089, 0.648, 0.0, -0.364, -0.587},
	{3.31, 3.31, 2.80, 1.710, 0.453, 0.0, -0.258, -0.323},
	{1.80, 1.80, 1.60, 1.617, 0.461, 0.0, -0.206, -0.248}
};
#define REFERENCE_WAVELENGTH		5660.0							//	6230 Å / 1.1, where the absolute magnitudes are measured
static const double	gBandWavelengths[SYNTHETIC_NUM_BANDS] = { 7690.0, 5920.0, 4330.0 };	//	Hubble's F775W, F606W, F435W
#define BAND_OF_MAGNITUDE_LIMIT		0								//	775 nm
#define COLOR_SCATTER				0.3								//	of one galaxy's spectrum, one sigma, in magnitudes per octave;
																	//		it leaves the 775 nm band alone

//	How the picture turns the light in the three bands into colors:  how much each band adds to its color,
//	and the value at which its tone curve begins to bend (see SyntheticTone()).  Both were fitted, together
//	with the starting values (see StartSyntheticSettings()), to the Ultra Deep Field's published picture
//	("Tests - de Sitter view/support/synthetic/fit-picture.py"):  to its colors at each brightness, to how
//	much of it is brighter than each of several levels, and to how many patches that makes, of which sizes.
//
//	The blue weight makes up for blue light that the model lacks.  The light of all galaxies together, as
//	Madau & Pozzetti 2000 (astro-ph/9907315, table 1) add it up from deep counts, is as 1 to 0.600 to 0.323
//	per unit frequency at 7690, 5920 and 4330 Å (interpolated), and the picture's pixels between 50 and 160
//	of 255 above its sky hold red, green and blue as 1.26 to 1.02 to 0.72 (measure-picture.py).  So weights
//	of 1, 1.35 and 1.77 would give the real galaxies' light the picture's average color.  The model's
//	galaxies are redder than the real field's and need more.
static const double	gBandWeights[SYNTHETIC_NUM_BANDS]	= { 1.0, 1.4, 3.2 },
					gToneKnees[SYNTHETIC_NUM_BANDS]		= { 0.3, 0.2, 0.5 };

//	The sky of the Ultra Deep Field's published picture, as I measured it in ten dark parts of it
//	("Tests - de Sitter view/support/synthetic/measure-picture.py"), in the picture's own values,
//	1 being white:  the mean, and the scatter from pixel to pixel.  A pixel there spans 0.03 arcseconds.
//	What fell below black was cut off when the picture was made, and both numbers are from after that.
static const double	gSkyLevel[SYNTHETIC_NUM_BANDS] = { 0.0497, 0.0431, 0.0366 },
					gSkyGrain[SYNTHETIC_NUM_BANDS] = { 0.0578, 0.0395, 0.0691 };
#define SKY_PIXEL_SIZE				0.03							//	arcseconds
#define SKY_NEIGHBORS				0.9								//	Neighboring pixels there are a little alike, so the mean of n × n of them
																	//		has the variance of one, times (1 + 0.9 (1 - 1/n)) / n²;
																	//		measured at n = 2 and 4, within 0.02 and 0.03 of the scatter of one.

//	The sizes.  Shen et al. measured half-light radii in circles, which makes a tilted disk look
//	smaller than it is.  itsCircleFactor turns a measured radius into the galaxy's own, and
//	itsCircleScatter is the part of the measured scatter that comes from the tilts
//	("Tests - de Sitter view/support/synthetic/fit-profiles.py" works out both).
//	The bulges are my choice, for the look of the spirals.
typedef struct
{
	double	itsBulgeShare,		//	of the light, at the reference wavelength
			itsBulgeRadius,		//	in units of the galaxy's half-light radius
			itsDiskRadius,		//	in the same units, so that the whole galaxy's comes out 1
			itsCircleFactor,
			itsCircleScatter;	//	in ln(radius)
} GalaxyShape;
static const GalaxyShape	gShapes[NUM_SYNTHETIC_CLASSES] =
{
	{1.00, 1.00, 0.00000, 0.9011, 0.092},
	{0.25, 0.25, 1.28042, 0.7643, 0.162},
	{0.08, 0.20, 1.07132, 0.7592, 0.165},
	{0.00, 0.20, 1.00000, 0.7591, 0.164}
};
#define SPHEROID_MIN_THICKNESS		0.4		//	an elliptical's short axis is this to 1 of its long ones, evenly
#define BULGE_THICKNESS				0.6
#define DISK_THICKNESS				0.2
#define EARLY_TYPE_FAINTEST_SIZE	(-19.0)	//	fainter ellipticals keep the size they have here (Shen et al., section 3.2)
#define MAX_SCATTER_SIGMAS			3.0		//	the tails of the scatters in size and color are cut here

//	The profiles, as sums of round Gaussians:  { share of the light, variance in half-light radii squared }.
//	(From fit-profiles.py.  The second follows de Vaucouleurs' law out to about 8 half-light radii.
//	Beyond, it falls off faster.)
typedef struct
{
	double	itsShare,
			itsVariance;
} ProfileTerm;
#define NUM_EXPONENTIAL_TERMS		6
#define NUM_DE_VAUCOULEURS_TERMS	9
static const ProfileTerm	gExponential[NUM_EXPONENTIAL_TERMS] =
{
	{0.01579978, 1.99313599e-02},
	{0.10432673, 1.38979387e-01},
	{0.20728823, 3.66992444e-01},
	{0.48613717, 9.69089423e-01},
	{0.18154437, 2.55900176e+00},
	{0.00490371, 6.75736402e+00}
};
static const ProfileTerm	gDeVaucouleurs[NUM_DE_VAUCOULEURS_TERMS] =
{
	{0.00100969, 3.31564963e-05},
	{0.00356250, 1.70350710e-04},
	{0.01256648, 8.75224090e-04},
	{0.03664305, 4.49670688e-03},
	{0.09077476, 2.31030807e-02},
	{0.17317540, 1.18698495e-01},
	{0.25731672, 6.09846488e-01},
	{0.23833274, 3.13325573e+00},
	{0.18661866, 1.60979717e+01}
};


#pragma mark -
#pragma mark Limits of the method

//	The luminosity function's table, from MODEL_BRIGHT_END to MAX_SYNTHETIC_FAINT_END.
//	(Beyond the bright end lie fewer than one galaxy in 10¹³.)
#define MODEL_BRIGHT_END			(-25.0)
#define MODEL_STEPS_PER_MAGNITUDE	64
#define MODEL_MAX_BINS				13		//	one magnitude each
#define MODEL_NUM_STEPS				(MODEL_MAX_BINS * MODEL_STEPS_PER_MAGNITUDE)

//	The distances at which the counts are added up, evenly in ln d.
#define MODEL_NUM_DISTANCES			1280
#define MODEL_MIN_DISTANCE			1.0e-7

//	The table of counts, from magnitude 0 to MAX_SYNTHETIC_MAGNITUDE.
#define MODEL_COUNTS_PER_MAGNITUDE	16
#define MODEL_NUM_COUNTS			(32 * MODEL_COUNTS_PER_MAGNITUDE)

#define MAX_MARK_LAYERS				10		//	3 log₂(1 + MAX_SYNTHETIC_REDSHIFT) + 1
#define MAX_SYNTHETIC_LAYERS		(MODEL_MAX_BINS * MAX_MARK_LAYERS)
#define GALAXIES_PER_CELL			1.5		//	at most, on average
#define MAX_CELL_LEVEL				20		//	2²⁰ cells along each side of the bounding cube
#define MAX_SYNTHETIC_FACES			256
#define MAX_SYNTHETIC_TILES			200000
#define SYNTHETIC_BUDGET_SHARE		0.9		//	the share of the frame budget that the expected number may take

#define MIN_BLUR					0.6		//	in pixels, so that a point of light has no jagged edge
#define MAX_ANGULAR_SIZE			0.5		//	radians of half-light radius:  a nearer galaxy surrounds the observer, and isn't drawn

#define COLOR_DECODE_SIZE			4096	//	the encoded values 0 to 1
#define COLOR_ENCODE_SIZE			16384	//	the linear values 0 to 1

#define GRAIN_TABLE_SIZE			65536	//	random numbers for the sky's grain
#define GRAIN_RUN					4096	//	at most so many pixels in a row take theirs from the table one after another

struct SyntheticModel
{
	//	what the tables were made from
	SyntheticSettings	itsSettings;
	bool				itsMetricLaw;

	double	itsRadius,			//	R, in megaparsecs
			itsRadiusModulus;	//	5 log₁₀ R

	//	galaxies per cubic megaparsec more luminous than MODEL_BRIGHT_END + k/MODEL_STEPS_PER_MAGNITUDE,
	//	of each class and of all, down to the faint end that the settings ask for
	double	itsCumulative[NUM_SYNTHETIC_CLASSES + 1][MODEL_NUM_STEPS + 1];

	//	at each distance, for R = 1 megaparsec
	double	itsDistances[MODEL_NUM_DISTANCES],
			itsWeights[MODEL_NUM_DISTANCES],	//	the volume it stands for, per steradian, times the density rule's share
			itsFaintness[NUM_SYNTHETIC_CLASSES][MODEL_NUM_DISTANCES];	//	775 nm magnitude, less the absolute magnitude

	//	galaxies per steradian brighter than magnitude k/MODEL_COUNTS_PER_MAGNITUDE
	double	itsCounts[MODEL_NUM_COUNTS + 1];

	//	the most light, times tanh² d, that a galaxy of absolute magnitude 0 shows at any distance d,
	//	in the picture's three colors together, for R = 1 megaparsec
	double	itsMostLight[NUM_SYNTHETIC_CLASSES];

	double	itsUltraDeepFieldCount,	//	expected in the Hubble Ultra Deep Field
			itsMedianRedshift;		//	of the galaxies brighter than the magnitude limit

	//	the picture's colors for a Display P3 screen (see WriteRow()), made when first needed
	bool	itsColorTablesReady;
	float	itsDecodeTable[COLOR_DECODE_SIZE];
	uint8_t	itsEncodeTable[COLOR_ENCODE_SIZE];

	//	normally distributed random numbers, of mean 0 and variance 1, made when first needed
	bool	itsGrainTableReady;
	float	itsGrainTable[GRAIN_TABLE_SIZE];
};

typedef struct
{
	double			itsCumulativeLow,	//	the magnitude bin's ends in itsCumulative[NUM_SYNTHETIC_CLASSES]
					itsCumulativeHigh,
					itsMarkLow,			//	the range of the galaxies' own random numbers u
					itsMarkHigh,
					itsDensity,			//	galaxies per unit volume of the hyperbolic space (R = 1)
					itsMaxCosh,			//	of the greatest distance at which one might be seen
					itsMaxSinh,
					itsReach;			//	how far from its center a galaxy's image reaches, times tanh d, in radians at most
	unsigned int	itsBin,				//	the magnitude bin
					itsLevel;			//	the cells' level:  2^itsLevel along each side of the bounding cube
	uint64_t		itsSeed;
} SyntheticLayer;

typedef struct
{
	double			itsMatrix[4][4],	//	takes the central tile to this one, as the observer sees it
					itsNearestCosh;		//	of a distance that no point of the tile is nearer than
} SyntheticTile;

typedef struct
{
	uint32_t		itsPlace[3];		//	among the 2^itsLevel cells along each side
	unsigned int	itsLevel;
	uint64_t		itsFaces;			//	bit f:  does face f (f < 64) still need testing?
} SyntheticCell;

typedef struct
{
	unsigned int	itsTile,
					itsLayer;
	SyntheticCell	itsCell;
} SyntheticTask;

//	All that a frame needs to make its galaxies.
typedef struct
{
	const SyntheticModel	*itsModel;
	double					itsWidth,
							itsHeight,
							itsPixelsPerUnit,		//	along the image plane at distance 1
							itsBlur,				//	sigma, in pixels
							itsSizeFactor,
							itsMagnitudeCut,
							itsLightScale,			//	Brightness, over the brightness drawn white
							itsThreshold,			//	the least brightness worth drawing
							itsCornerStretch,		//	how many times larger, in area, the flat picture shows a small part
													//		of the sky at its corners than at its center
							itsPlanes[4][3],		//	inward normals of the view's four sides
							itsCubeSize;			//	half the side of the tile's bounding cube
	unsigned int			itsFieldNumber,
							itsNumFaces;
	double					itsFaces[MAX_SYNTHETIC_FACES][4],
							itsFaceSpans[MAX_SYNTHETIC_FACES];	//	|a| + |b| + |c|
	unsigned int			itsNumLayers;
	SyntheticLayer			itsLayers[MAX_SYNTHETIC_LAYERS];
	SyntheticTile			*itsTiles;
	RedshiftColoring		itsRedshiftColoring;
	double					itsRedshiftRange;
	bool					itsBlackBeyondRange;
} SyntheticFrame;

//	What CellMayShow() needs of one layer in one tile.
typedef struct
{
	double	itsPlanes[4][4],		//	in the tile's coordinates:  a point (k, 1) may show if its products are all ≥ 0
			itsPlaneSpans[4],
			itsObserver[3],			//	the observer, in the tile's Klein coordinates
			itsMaxSeparation;		//	greatest Klein distance from the observer at which a galaxy may show
} SyntheticSight;

typedef struct
{
	SyntheticGalaxy	*itsGalaxies;
	unsigned int	itsNumGalaxies,
					itsRoom;
	bool			itsMemoryFailed;
} SyntheticBin;


static double			SpectrumMagnitude(unsigned int aClass, double aYoungShare, double aLogWavelength);
static double			BandFaintness(unsigned int aClass, double aYoungShare, unsigned int aBand, double aDistance, bool aMetricLaw);
static double			CountPerSteradian(const SyntheticModel *aModel, double aRadiusModulus, double aMagnitude, double *aMedianDistance);
static SyntheticModel	*SyntheticModelFor(ModelData *md);
static void				MakeLayers(SyntheticFrame *aFrame);
static ErrorText		FindTilesInView(SyntheticFrame *aFrame, ModelData *md, const Matrix *aViewMatrix, double anOutradius, unsigned int *aNumTiles);
static void				MakeSight(const SyntheticFrame *aFrame, const SyntheticTile *aTile, const SyntheticLayer *aLayer, SyntheticSight *aSight);
static bool				CellMayShow(const SyntheticFrame *aFrame, const SyntheticSight *aSight, SyntheticCell *aCell);
static void				OpenCell(const SyntheticFrame *aFrame, const SyntheticTile *aTile, const SyntheticLayer *aLayer,
							const SyntheticSight *aSight, const SyntheticCell *aCell, SyntheticBin *aBin);
static double			ReachBound(unsigned int aClass, double aSize, double aLight, double aBlur, double aThreshold);
static double			GalaxyReach(unsigned int aClass, double aSize, double aLight, double aBlur, double aThreshold);
static bool				MakeGalaxy(const SyntheticFrame *aFrame, const SyntheticTile *aTile, const SyntheticLayer *aLayer,
							const double aKleinPoint[3], uint64_t *aState, SyntheticGalaxy *aGalaxy);
static float			MagnitudeOfRank(const SyntheticGalaxy *someGalaxies, unsigned int aNumGalaxies, unsigned int aRank);
static ErrorText		MakeGalaxies(ModelData *md, unsigned int aWidth, unsigned int aHeight, unsigned int aBudget,
							SyntheticGalaxy **someGalaxies, unsigned int *aNumGalaxies, SyntheticReport *aReport);


#pragma mark -
#pragma mark Random numbers

//	SplitMix64() and RandomFraction() in CurvedSpacesDirichlet.c, inline here for speed.
static inline uint64_t Scramble(uint64_t z)
{
	z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
	z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
	return z ^ (z >> 31);
}

static inline uint64_t NextRandom(uint64_t *aState)
{
	return Scramble(*aState += 0x9E3779B97F4A7C15ull);
}

static inline double NextFraction(uint64_t *aState)	//	uniform in [0, 1)
{
	return (double)(NextRandom(aState) >> 11) * (1.0 / 9007199254740992.0);
}

static double NextGaussian(uint64_t *aState)	//	of variance 1, its tails cut at MAX_SCATTER_SIGMAS
{
	double	r,
			phi,
			g;

	r	= sqrt(-2.0 * log(1.0 - NextFraction(aState)));
	phi	= 2.0 * PI * NextFraction(aState);
	g	= r * cos(phi);
	if (g >  MAX_SCATTER_SIGMAS)
		g =  MAX_SCATTER_SIGMAS;
	if (g < -MAX_SCATTER_SIGMAS)
		g = -MAX_SCATTER_SIGMAS;

	return g;
}

static unsigned int NextPoisson(uint64_t *aState, double aMean)
{
	//	The number of galaxies in a cell that holds aMean on average.
	unsigned int	n = 0,
					k;
	double			theMean,
					u,
					p,
					s;

	//	A cell of the finest level may hold many.  The sum of two Poisson numbers is one too,
	//	so split a large mean.
	do
	{
		theMean	 = (aMean > 10.0 ? 10.0 : aMean);
		aMean	-= theMean;
		u		 = NextFraction(aState);
		p		 = exp(-theMean);
		s		 = p;
		for (k = 0; u >= s && k < 100; )
		{
			k++;
			p *= theMean / k;
			s += p;
		}
		n += k;
	} while (aMean > 0.0);

	return n;
}


#pragma mark -
#pragma mark Settings

void SetUpSyntheticSettings(
	SyntheticSettings	*someSettings)
{
	memset(someSettings, 0, sizeof(*someSettings));	//	the padding too:  settings are compared byte by byte
	someSettings->itsFlag			= false;
	someSettings->itsFieldNumber	= DEFAULT_SYNTHETIC_FIELD_NUMBER;
	StartSyntheticSettings(someSettings, SyntheticStartClosest);
}

void StartSyntheticSettings(
	SyntheticSettings	*someSettings,
	SyntheticStart		aStart)
{
	//	Starting values.  The switch and the field's number stay as they are.
	bool	theClosestFlag = (aStart == SyntheticStartClosest);

	someSettings->itsRadiusChoice	= SyntheticRadiusMatched;
	someSettings->itsCustomRadius	= DEFAULT_SYNTHETIC_CUSTOM_RADIUS;
	someSettings->itsDensityRule	= SyntheticThroughSpace;
	someSettings->itsMagnitudeLimit	= DEFAULT_SYNTHETIC_MAGNITUDE;
	someSettings->itsRedshiftLimit	= DEFAULT_SYNTHETIC_REDSHIFT;
	someSettings->itsFaintEnd		= DEFAULT_SYNTHETIC_FAINT_END;
	someSettings->itsNumberFactor	= 1.0;
	someSettings->itsSizeFactor		= (theClosestFlag ? SYNTHETIC_CLOSEST_SIZE_FACTOR : 1.0);
	someSettings->itsYoungShare		= (theClosestFlag ? SYNTHETIC_CLOSEST_YOUNG_SHARE : 0.0);
	someSettings->itsExposure		= DEFAULT_SYNTHETIC_EXPOSURE;
	someSettings->itsStretch		= DEFAULT_SYNTHETIC_STRETCH;
	someSettings->itsBlurFlag		= true;
	someSettings->itsSkyFlag		= true;
}

static double FitTo(double aValue, double aMinimum, double aMaximum, double aDefault)
{
	if ( ! isfinite(aValue) )
		return aDefault;
	return (aValue < aMinimum ? aMinimum : (aValue > aMaximum ? aMaximum : aValue));
}

void FitSyntheticSettings(
	SyntheticSettings	*someSettings)
{
	//	Bring every setting into its range.  (Saved views and typed numbers may hold anything.)
	if ((unsigned int) someSettings->itsRadiusChoice >= NUM_SYNTHETIC_RADIUS_CHOICES)
		someSettings->itsRadiusChoice = SyntheticRadiusMatched;
	if ((unsigned int) someSettings->itsDensityRule >= NUM_SYNTHETIC_DENSITY_RULES)
		someSettings->itsDensityRule = SyntheticThroughSpace;
	someSettings->itsCustomRadius	= FitTo(someSettings->itsCustomRadius,		MIN_SYNTHETIC_RADIUS,		MAX_SYNTHETIC_RADIUS,		 DEFAULT_SYNTHETIC_CUSTOM_RADIUS);
	someSettings->itsMagnitudeLimit	= FitTo(someSettings->itsMagnitudeLimit,	MIN_SYNTHETIC_MAGNITUDE,	MAX_SYNTHETIC_MAGNITUDE,	 DEFAULT_SYNTHETIC_MAGNITUDE);
	someSettings->itsRedshiftLimit	= FitTo(someSettings->itsRedshiftLimit,		MIN_SYNTHETIC_REDSHIFT,		MAX_SYNTHETIC_REDSHIFT,		 DEFAULT_SYNTHETIC_REDSHIFT);
	someSettings->itsFaintEnd		= FitTo(someSettings->itsFaintEnd,			MIN_SYNTHETIC_FAINT_END,	MAX_SYNTHETIC_FAINT_END,	 DEFAULT_SYNTHETIC_FAINT_END);
	someSettings->itsNumberFactor	= FitTo(someSettings->itsNumberFactor,		MIN_SYNTHETIC_NUMBER_FACTOR,MAX_SYNTHETIC_NUMBER_FACTOR, 1.0);
	someSettings->itsSizeFactor		= FitTo(someSettings->itsSizeFactor,		MIN_SYNTHETIC_SIZE_FACTOR,	MAX_SYNTHETIC_SIZE_FACTOR,	 1.0);
	someSettings->itsYoungShare		= FitTo(someSettings->itsYoungShare,		0.0,						1.0,						 0.0);
	someSettings->itsExposure		= FitTo(someSettings->itsExposure,			MIN_SYNTHETIC_EXPOSURE,		MAX_SYNTHETIC_EXPOSURE,		 DEFAULT_SYNTHETIC_EXPOSURE);
	someSettings->itsStretch		= FitTo(someSettings->itsStretch,			0.0,						1.0,						 DEFAULT_SYNTHETIC_STRETCH);
	if (someSettings->itsFieldNumber < 1)
		someSettings->itsFieldNumber = 1;
	if (someSettings->itsFieldNumber > MAX_SYNTHETIC_FIELD_NUMBER)
		someSettings->itsFieldNumber = MAX_SYNTHETIC_FIELD_NUMBER;
}

void SetSyntheticSettings(
	ModelData				*md,
	const SyntheticSettings	*someSettings)
{
	md->itsSynthetic = *someSettings;
	FitSyntheticSettings(&md->itsSynthetic);
	md->itsChangeCount++;
}

int SyntheticStartOf(	//	a SyntheticStart, or -1
	const SyntheticSettings	*someSettings)
{
	//	Which starting values do the settings still have, if any?  The switch and the field's
	//	number don't matter, nor does a custom R, which no starting values use.
	SyntheticSettings	theStart;
	unsigned int		s,
						k;

	for (s = 0; s < NUM_SYNTHETIC_STARTS; s++)
	{
		theStart = *someSettings;
		StartSyntheticSettings(&theStart, (SyntheticStart) s);
		theStart.itsCustomRadius = someSettings->itsCustomRadius;
		for (k = 0; k < NUM_SYNTHETIC_SETTINGS; k++)
			if (GetSyntheticSetting(&theStart, (SyntheticSetting) k) != GetSyntheticSetting(someSettings, (SyntheticSetting) k))
				break;
		if (k == NUM_SYNTHETIC_SETTINGS)
			return (int) s;
	}

	return -1;
}

const char *SyntheticSettingKey(
	SyntheticSetting	aSetting)
{
	//	The setting's name in the program's preferences and in the files of saved views,
	//	which later versions will read too, so the names stay as they are.
	static const char * const	theKeys[NUM_SYNTHETIC_SETTINGS] =
	{
		[SyntheticSettingOn]			= "Synthetic.On",
		[SyntheticSettingRadius]		= "Synthetic.Radius",
		[SyntheticSettingCustomRadius]	= "Synthetic.CustomRadius",
		[SyntheticSettingDensity]		= "Synthetic.Density",
		[SyntheticSettingMagnitude]		= "Synthetic.Magnitude",
		[SyntheticSettingRedshift]		= "Synthetic.RedshiftLimit",
		[SyntheticSettingFaintEnd]		= "Synthetic.FaintEnd",
		[SyntheticSettingNumbers]		= "Synthetic.Numbers",
		[SyntheticSettingSizes]			= "Synthetic.Sizes",
		[SyntheticSettingYoungStars]	= "Synthetic.YoungStars",
		[SyntheticSettingExposure]		= "Synthetic.Exposure",
		[SyntheticSettingStretch]		= "Synthetic.Stretch",
		[SyntheticSettingBlur]			= "Synthetic.Blur",
		[SyntheticSettingSky]			= "Synthetic.Sky",
		[SyntheticSettingFieldNumber]	= "Synthetic.FieldNumber"
	};

	return theKeys[aSetting];
}

SyntheticSettingType SyntheticSettingTypeOf(
	SyntheticSetting	aSetting)
{
	switch (aSetting)
	{
		case SyntheticSettingOn:
		case SyntheticSettingBlur:
		case SyntheticSettingSky:
			return SyntheticSettingFlag;

		case SyntheticSettingRadius:
		case SyntheticSettingDensity:
		case SyntheticSettingFieldNumber:
			return SyntheticSettingWhole;

		default:
			return SyntheticSettingReal;
	}
}

double GetSyntheticSetting(
	const SyntheticSettings	*someSettings,
	SyntheticSetting		aSetting)
{
	switch (aSetting)
	{
		case SyntheticSettingOn:			return (someSettings->itsFlag ? 1.0 : 0.0);
		case SyntheticSettingRadius:		return (double) someSettings->itsRadiusChoice;
		case SyntheticSettingCustomRadius:	return someSettings->itsCustomRadius;
		case SyntheticSettingDensity:		return (double) someSettings->itsDensityRule;
		case SyntheticSettingMagnitude:		return someSettings->itsMagnitudeLimit;
		case SyntheticSettingRedshift:		return someSettings->itsRedshiftLimit;
		case SyntheticSettingFaintEnd:		return someSettings->itsFaintEnd;
		case SyntheticSettingNumbers:		return someSettings->itsNumberFactor;
		case SyntheticSettingSizes:			return someSettings->itsSizeFactor;
		case SyntheticSettingYoungStars:	return someSettings->itsYoungShare;
		case SyntheticSettingExposure:		return someSettings->itsExposure;
		case SyntheticSettingStretch:		return someSettings->itsStretch;
		case SyntheticSettingBlur:			return (someSettings->itsBlurFlag ? 1.0 : 0.0);
		case SyntheticSettingSky:			return (someSettings->itsSkyFlag ? 1.0 : 0.0);
		case SyntheticSettingFieldNumber:	return (double) someSettings->itsFieldNumber;
		default:							return 0.0;
	}
}

void PutSyntheticSetting(
	SyntheticSettings	*someSettings,
	SyntheticSetting	aSetting,
	double				aValue)
{
	//	One setting, brought into its range.  A choice that doesn't exist (from a later version's
	//	file, say) changes nothing.  A value that isn't a number counts as off, or as the setting's default.
	bool	theFlag = (aValue == aValue && aValue != 0.0);

	switch (aSetting)
	{
		case SyntheticSettingOn:			someSettings->itsFlag			= theFlag;	break;
		case SyntheticSettingRadius:
			if (aValue >= 0.0 && aValue < NUM_SYNTHETIC_RADIUS_CHOICES)
				someSettings->itsRadiusChoice = (SyntheticRadiusChoice) aValue;
			break;
		case SyntheticSettingCustomRadius:	someSettings->itsCustomRadius	= aValue;	break;
		case SyntheticSettingDensity:
			if (aValue >= 0.0 && aValue < NUM_SYNTHETIC_DENSITY_RULES)
				someSettings->itsDensityRule = (SyntheticDensityRule) aValue;
			break;
		case SyntheticSettingMagnitude:		someSettings->itsMagnitudeLimit	= aValue;	break;
		case SyntheticSettingRedshift:		someSettings->itsRedshiftLimit	= aValue;	break;
		case SyntheticSettingFaintEnd:		someSettings->itsFaintEnd		= aValue;	break;
		case SyntheticSettingNumbers:		someSettings->itsNumberFactor	= aValue;	break;
		case SyntheticSettingSizes:			someSettings->itsSizeFactor		= aValue;	break;
		case SyntheticSettingYoungStars:	someSettings->itsYoungShare		= aValue;	break;
		case SyntheticSettingExposure:		someSettings->itsExposure		= aValue;	break;
		case SyntheticSettingStretch:		someSettings->itsStretch		= aValue;	break;
		case SyntheticSettingBlur:			someSettings->itsBlurFlag		= theFlag;	break;
		case SyntheticSettingSky:			someSettings->itsSkyFlag		= theFlag;	break;
		case SyntheticSettingFieldNumber:	//	whole, and too large a number for its type is the largest
			someSettings->itsFieldNumber = (aValue >= 1.0 ? (unsigned int) fmin(aValue, MAX_SYNTHETIC_FIELD_NUMBER) : 1);
			break;
		default:
			break;
	}
	FitSyntheticSettings(someSettings);
}

double RoundSyntheticSetting(
	SyntheticSetting	aSetting,
	double				aValue)
{
	//	What a slider gives, as a number of few digits:  tenths of a magnitude, hundredths of a share,
	//	and two digits of the others, whose sliders are logarithmic.  The result is the very number that
	//	the digits stand for (a whole number times or divided by a power of ten that is exact itself),
	//	so SyntheticStartOf() recognizes a starting value that a slider has come back to.
	double	theUnit = 1.0;
	int		theExponent;

	switch (aSetting)
	{
		case SyntheticSettingMagnitude:
		case SyntheticSettingFaintEnd:
		case SyntheticSettingExposure:
			return round(10.0 * aValue) / 10.0;

		case SyntheticSettingYoungStars:
		case SyntheticSettingStretch:
			return round(100.0 * aValue) / 100.0;

		case SyntheticSettingCustomRadius:
		case SyntheticSettingRedshift:
		case SyntheticSettingNumbers:
		case SyntheticSettingSizes:
			if ( ! (aValue > 1.0e-15 && aValue < 1.0e15) )
				return aValue;
			theExponent = (int) floor(log10(aValue)) - 1;
			if (theExponent >= 0)
			{
				for ( ; theExponent > 0; theExponent--)
					theUnit *= 10.0;
				return round(aValue / theUnit) * theUnit;
			}
			for ( ; theExponent < 0; theExponent++)
				theUnit *= 10.0;
			return round(aValue * theUnit) / theUnit;

		default:
			return aValue;
	}
}

bool SyntheticFieldActive(
	ModelData	*md)
{
	//	Is the synthetic deep field on, and does it apply?  Its space is de Sitter's,
	//	which this program draws in hyperbolic tilings.
	return md->itsSynthetic.itsFlag
		&& md->itsSpaceType == SpaceHyperbolic
		&& md->itsDirichletDomain != NULL;
}


#pragma mark -
#pragma mark The model

static double SchechterNumber(	//	per magnitude, in the units of phi*
	double	aMagnitude,
	double	anMStar,
	double	anAlpha)
{
	double	x = pow(10.0, -0.4 * (aMagnitude - anMStar));	//	the luminosity, in units of L*

	return 0.4 * 2.302585092994046 * pow(x, anAlpha + 1.0) * exp(-x);
}

static double MedianHalfLightRadius(	//	in kiloparsecs, as measured in circles
	unsigned int	aClass,
	double			anAbsoluteMagnitude)
{
	if (aClass == SyntheticClassSpheroid)
	{
		if (anAbsoluteMagnitude > EARLY_TYPE_FAINTEST_SIZE)
			anAbsoluteMagnitude = EARLY_TYPE_FAINTEST_SIZE;
		return pow(10.0, -0.24 * anAbsoluteMagnitude - 4.63);
	}
	else
		return pow(10.0, -0.084 * anAbsoluteMagnitude + 0.32 * log10(1.0 + pow(10.0, -0.4 * (anAbsoluteMagnitude + 20.52))) - 1.31);
}

static double HalfLightRadiusScatter(	//	of ln(radius), the galaxies' own part
	unsigned int	aClass,
	double			anAbsoluteMagnitude)
{
	double	theMeasured = 0.25 + (0.48 - 0.25) / (1.0 + pow(10.0, -0.8 * (anAbsoluteMagnitude + 20.52)));

	return sqrt(theMeasured * theMeasured - gShapes[aClass].itsCircleScatter * gShapes[aClass].itsCircleScatter);
}

static double MeasuredSpectrumMagnitude(	//	relative to 6230 Å
	unsigned int	aClass,
	double			aLogWavelength)	//	ln(λ / Å), in the galaxy's own frame, from ln 912 on
{
	unsigned int	i;

	for (i = 0; i < NUM_SPECTRUM_POINTS - 2 && aLogWavelength > gSpectrumLogs[i + 1]; i++)
		;

	return gSpectra[aClass][i]
		 + (gSpectra[aClass][i + 1] - gSpectra[aClass][i]) * (aLogWavelength - gSpectrumLogs[i]) / (gSpectrumLogs[i + 1] - gSpectrumLogs[i]);
}

static double SpectrumMagnitude(	//	relative to the reference wavelength;  INFINITY = no light
	unsigned int	aClass,
	double			aYoungShare,	//	of the light of spirals and irregulars at the reference wavelength
	double			aLogWavelength)
{
	//	Young stars shine about equally per unit frequency from the ultraviolet to the red,
	//	so their light has the same AB magnitude at every wavelength.
	double	theMagnitude;

	if (aLogWavelength < gSpectrumLogs[0])
		return INFINITY;
	theMagnitude = MeasuredSpectrumMagnitude(aClass, aLogWavelength) - MeasuredSpectrumMagnitude(aClass, log(REFERENCE_WAVELENGTH));
	if (aClass == SyntheticClassSpheroid || aYoungShare == 0.0)
		return theMagnitude;

	return -2.5 * log10((1.0 - aYoungShare) * pow(10.0, -0.4 * theMagnitude) + aYoungShare);
}

static double BandFaintness(	//	apparent magnitude less absolute magnitude, for R = 1 megaparsec
	unsigned int	aClass,
	double			aYoungShare,
	unsigned int	aBand,
	double			aDistance,
	bool			aMetricLaw)
{
	//	The band's light left the galaxy at a wavelength cosh d times shorter.  The galaxy's
	//	light per unit frequency there is what the spectrum gives, and the band holds cosh d times
	//	as wide a range of the galaxy's own frequencies.
	double	theCosh					= cosh(aDistance),
			theLogCosh				= log(theCosh),
			theLuminosityDistance	= (aMetricLaw ? sinh(aDistance) * theCosh : tanh(aDistance));

	return SpectrumMagnitude(aClass, aYoungShare, log(gBandWavelengths[aBand]) - theLogCosh)
		 + 5.0 * log10(theLuminosityDistance)
		 + 25.0
		 - 2.5 * 0.4342944819032518 * theLogCosh;
}

static double CumulativeNumber(	//	of one class, per cubic megaparsec, more luminous than anAbsoluteMagnitude
	const double	aTable[MODEL_NUM_STEPS + 1],
	double			anAbsoluteMagnitude)
{
	double			t = (anAbsoluteMagnitude - MODEL_BRIGHT_END) * MODEL_STEPS_PER_MAGNITUDE;
	unsigned int	k;

	if ( ! (t > 0.0) )
		return 0.0;
	if (t >= MODEL_NUM_STEPS)
		return aTable[MODEL_NUM_STEPS];
	k = (unsigned int) t;

	return aTable[k] + (t - k) * (aTable[k + 1] - aTable[k]);
}

static double CountPerSteradian(
	const SyntheticModel	*aModel,			//	its tables but for itsCounts
	double					aRadiusModulus,		//	5 log₁₀ R
	double					aMagnitude,
	double					*aMedianDistance)	//	output, may be NULL
{
	//	How many galaxies brighter than aMagnitude a steradian of the sky shows, on average.
	double			theSum			= 0.0,
					theHalf,
					theSoFar,
					theNumbers[MODEL_NUM_DISTANCES];
	unsigned int	c,
					k;

	for (k = 0; k < MODEL_NUM_DISTANCES; k++)
	{
		theNumbers[k] = 0.0;
		for (c = 0; c < NUM_SYNTHETIC_CLASSES; c++)
			theNumbers[k] += CumulativeNumber(aModel->itsCumulative[c], aMagnitude - aModel->itsFaintness[c][k] - aRadiusModulus);
		theNumbers[k] *= aModel->itsWeights[k];
		theSum += theNumbers[k];
	}

	if (aMedianDistance != NULL)
	{
		//	itsDistances[] are the middles of their steps, on a scale of ln d.
		*aMedianDistance = 0.0;
		theHalf		= 0.5 * theSum;
		theSoFar	= 0.0;
		for (k = 0; k < MODEL_NUM_DISTANCES && theSum > 0.0; k++)
		{
			if (theSoFar + theNumbers[k] >= theHalf)
			{
				*aMedianDistance = aModel->itsDistances[k]
								 * pow(aModel->itsDistances[1] / aModel->itsDistances[0], (theHalf - theSoFar) / theNumbers[k] - 0.5);
				break;
			}
			theSoFar += theNumbers[k];
		}
	}

	return pow(10.0, 0.6 * aRadiusModulus) * theSum;
}

static double MatchedRadius(
	const SyntheticModel	*aModel)
{
	//	The least R at which the model has as many galaxies in the Hubble Ultra Deep Field as its catalog.
	double			theLow	= MIN_SYNTHETIC_RADIUS,
					theHigh,
					theMiddle;
	unsigned int	i;

	for (theHigh = 1.5 * theLow; theHigh < MAX_SYNTHETIC_RADIUS; theHigh *= 1.5)
	{
		if (ULTRA_DEEP_FIELD_AREA * CountPerSteradian(aModel, 5.0 * log10(theHigh), ULTRA_DEEP_FIELD_DEPTH, NULL) >= ULTRA_DEEP_FIELD_COUNT)
			break;
		theLow = theHigh;
	}
	if (theHigh >= MAX_SYNTHETIC_RADIUS)
		return MAX_SYNTHETIC_RADIUS;	//	too few at any R
	for (i = 0; i < 40; i++)
	{
		theMiddle = sqrt(theLow * theHigh);
		if (ULTRA_DEEP_FIELD_AREA * CountPerSteradian(aModel, 5.0 * log10(theMiddle), ULTRA_DEEP_FIELD_DEPTH, NULL) >= ULTRA_DEEP_FIELD_COUNT)
			theHigh	= theMiddle;
		else
			theLow	= theMiddle;
	}

	return theHigh;
}

static SyntheticModel *SyntheticModelFor(
	ModelData	*md)
{
	//	The model's tables for the settings in use, made again only when a setting that they
	//	depend on has changed.  Returns NULL if memory fails.
	SyntheticModel		*theModel;
	SyntheticSettings	theSettings;
	bool				theMetricLaw;
	double				theShares[NUM_SYNTHETIC_CLASSES],
						theTotal,
						theNumber,
						theMagnitude,
						theLowEnd,
						theStep,
						d,
						theMedian,
						theLight;
	unsigned int		c,
						b,
						k;

	//	Leave the settings that change no table at their defaults.
	SetUpSyntheticSettings(&theSettings);
	theSettings.itsRadiusChoice		= md->itsSynthetic.itsRadiusChoice;
	if (theSettings.itsRadiusChoice == SyntheticRadiusCustom)
		theSettings.itsCustomRadius	= md->itsSynthetic.itsCustomRadius;
	theSettings.itsDensityRule		= md->itsSynthetic.itsDensityRule;
	theSettings.itsMagnitudeLimit	= md->itsSynthetic.itsMagnitudeLimit;
	theSettings.itsRedshiftLimit	= md->itsSynthetic.itsRedshiftLimit;
	theSettings.itsFaintEnd			= md->itsSynthetic.itsFaintEnd;
	theSettings.itsNumberFactor		= md->itsSynthetic.itsNumberFactor;
	theSettings.itsYoungShare		= md->itsSynthetic.itsYoungShare;
	theMetricLaw = (EffectiveDistanceLaw(md) == DistanceLawDeSitterMetric);

	theModel = md->itsSyntheticModel;
	if (theModel != NULL
	 && theModel->itsMetricLaw == theMetricLaw
	 && memcmp(&theModel->itsSettings, &theSettings, sizeof(theSettings)) == 0)
	{
		return theModel;
	}
	if (theModel == NULL)
	{
		theModel = (SyntheticModel *) GET_MEMORY(sizeof(SyntheticModel));
		if (theModel == NULL)
			return NULL;
		theModel->itsColorTablesReady	= false;
		theModel->itsGrainTableReady	= false;
		md->itsSyntheticModel			= theModel;
	}
	memcpy(&theModel->itsSettings, &theSettings, sizeof(theSettings));	//	the padding too
	theModel->itsMetricLaw = theMetricLaw;

	//	The luminosity function, by class.
	for (c = 0; c <= NUM_SYNTHETIC_CLASSES; c++)
		theModel->itsCumulative[c][0] = 0.0;
	for (k = 0; k < MODEL_NUM_STEPS; k++)
	{
		theLowEnd		= MODEL_BRIGHT_END + (double) k / MODEL_STEPS_PER_MAGNITUDE;
		theStep			= fmin(1.0 / MODEL_STEPS_PER_MAGNITUDE, fmax(0.0, theSettings.itsFaintEnd - theLowEnd));
		theMagnitude	= theLowEnd + 0.5 * theStep;
		theNumber		= theSettings.itsNumberFactor * SCHECHTER_PHI_STAR
							* SchechterNumber(theMagnitude, SCHECHTER_M_STAR, SCHECHTER_ALPHA) * theStep;
		theTotal		= 0.0;
		for (c = 0; c < NUM_SYNTHETIC_CLASSES; c++)
		{
			theShares[c] = gTypes[c].itsPhiStar * SchechterNumber(theMagnitude, gTypes[c].itsMStar, gTypes[c].itsAlpha);
			theTotal	+= theShares[c];
		}
		for (c = 0; c < NUM_SYNTHETIC_CLASSES; c++)
			theModel->itsCumulative[c][k + 1] = theModel->itsCumulative[c][k] + theNumber * theShares[c] / theTotal;
		theModel->itsCumulative[NUM_SYNTHETIC_CLASSES][k + 1] = theModel->itsCumulative[NUM_SYNTHETIC_CLASSES][k] + theNumber;
	}

	//	The volume, the faintness and the light at each distance.
	for (c = 0; c < NUM_SYNTHETIC_CLASSES; c++)
		theModel->itsMostLight[c] = 0.0;
	theStep = log(acosh(1.0 + theSettings.itsRedshiftLimit) / MODEL_MIN_DISTANCE) / MODEL_NUM_DISTANCES;
	for (k = 0; k < MODEL_NUM_DISTANCES; k++)
	{
		d = MODEL_MIN_DISTANCE * exp((k + 0.5) * theStep);
		theModel->itsDistances[k]	= d;
		theModel->itsWeights[k]		= d * 2.0 * sinh(0.5 * theStep)		//	the width of its share of the line of sight
									* sinh(d) * sinh(d)
									* (theSettings.itsDensityRule == SyntheticThroughSpace ? pow(cosh(d), -3.0) : 1.0);
		for (c = 0; c < NUM_SYNTHETIC_CLASSES; c++)
		{
			theModel->itsFaintness[c][k] = BandFaintness(c, theSettings.itsYoungShare, BAND_OF_MAGNITUDE_LIMIT, d, theMetricLaw);

			//	the light of a galaxy whose color strays as far toward the blue as any
			theLight = 0.0;
			for (b = 0; b < SYNTHETIC_NUM_BANDS; b++)
				theLight += gBandWeights[b] * pow(10.0, -0.4 * (  BandFaintness(c, theSettings.itsYoungShare, b, d, theMetricLaw)
																- COLOR_SCATTER * MAX_SCATTER_SIGMAS * log2(gBandWavelengths[0] / gBandWavelengths[b])));
			theModel->itsMostLight[c] = fmax(theModel->itsMostLight[c], theLight * tanh(d) * tanh(d));
		}
	}

	//	R
	switch (theSettings.itsRadiusChoice)
	{
		case SyntheticRadius253:		theModel->itsRadius = 253.0;						break;
		case SyntheticRadius4000:		theModel->itsRadius = 4000.0;						break;
		case SyntheticRadius1200000:	theModel->itsRadius = 1.2e6;						break;
		case SyntheticRadiusCustom:		theModel->itsRadius = theSettings.itsCustomRadius;	break;
		default:						theModel->itsRadius = MatchedRadius(theModel);		break;
	}
	theModel->itsRadiusModulus = 5.0 * log10(theModel->itsRadius);

	//	The counts
	for (k = 0; k <= MODEL_NUM_COUNTS; k++)
		theModel->itsCounts[k] = CountPerSteradian(theModel, theModel->itsRadiusModulus, (double) k / MODEL_COUNTS_PER_MAGNITUDE, NULL);
	theModel->itsUltraDeepFieldCount = ULTRA_DEEP_FIELD_AREA
										* CountPerSteradian(theModel, theModel->itsRadiusModulus, ULTRA_DEEP_FIELD_DEPTH, NULL);
	(void) CountPerSteradian(theModel, theModel->itsRadiusModulus, theSettings.itsMagnitudeLimit, &theMedian);
	theModel->itsMedianRedshift = cosh(theMedian) - 1.0;

	return theModel;
}

void FreeSyntheticModel(
	ModelData	*md)
{
	FREE_MEMORY_SAFELY(md->itsSyntheticModel);
}

double SyntheticRadius(	//	R, in megaparsecs;  0 if memory fails
	ModelData	*md)
{
	SyntheticModel	*theModel = SyntheticModelFor(md);

	return (theModel != NULL ? theModel->itsRadius : 0.0);
}

double SyntheticCountPerSteradian(	//	the galaxies brighter than aMagnitude, on average
	ModelData	*md,
	double		aMagnitude)
{
	SyntheticModel	*theModel = SyntheticModelFor(md);

	return (theModel != NULL ? CountPerSteradian(theModel, theModel->itsRadiusModulus, aMagnitude, NULL) : 0.0);
}

double SyntheticCountInUltraDeepField(	//	on average, brighter than 29th magnitude
	ModelData	*md)
{
	SyntheticModel	*theModel = SyntheticModelFor(md);

	return (theModel != NULL ? theModel->itsUltraDeepFieldCount : 0.0);
}

double SyntheticMedianRedshift(	//	of the galaxies brighter than the magnitude limit
	ModelData	*md)
{
	SyntheticModel	*theModel = SyntheticModelFor(md);

	return (theModel != NULL ? theModel->itsMedianRedshift : 0.0);
}

double SyntheticGalaxiesPerTile(	//	on average, down to the least luminous, near or far
	ModelData	*md)
{
	SyntheticModel	*theModel = SyntheticModelFor(md);

	return (theModel != NULL ?
		theModel->itsCumulative[NUM_SYNTHETIC_CLASSES][MODEL_NUM_STEPS] * pow(theModel->itsRadius, 3.0) * md->itsVolumeEstimate : 0.0);
}

double SyntheticMagnitude(	//	apparent, in one of the bands, for a galaxy whose color doesn't stray;  INFINITY = no light
	ModelData		*md,
	SyntheticClass	aClass,
	unsigned int	aBand,
	double			anAbsoluteMagnitude,
	double			aDistance)
{
	SyntheticModel	*theModel = SyntheticModelFor(md);

	if (theModel == NULL)
		return INFINITY;

	return anAbsoluteMagnitude + BandFaintness(aClass, theModel->itsSettings.itsYoungShare, aBand, aDistance, theModel->itsMetricLaw) + theModel->itsRadiusModulus;
}

static double MagnitudeCutFor(
	const SyntheticModel	*aModel,
	double					aSolidAngle,
	double					aNumGalaxies)
{
	//	The magnitude at which aSolidAngle shows aNumGalaxies on average, at most the magnitude limit.
	unsigned int	k;
	double			theNumber = aNumGalaxies / aSolidAngle,
					theCut;

	for (k = 0; k < MODEL_NUM_COUNTS && aModel->itsCounts[k + 1] <= theNumber; k++)
		;
	if (k == MODEL_NUM_COUNTS)
		return aModel->itsSettings.itsMagnitudeLimit;
	theCut = (k + (theNumber - aModel->itsCounts[k]) / (aModel->itsCounts[k + 1] - aModel->itsCounts[k])) / MODEL_COUNTS_PER_MAGNITUDE;

	return fmin(theCut, aModel->itsSettings.itsMagnitudeLimit);
}


#pragma mark -
#pragma mark How far a galaxy reaches

//	Clumps of young stars, in irregular galaxies and in late spirals (see PrepareGalaxy()).
#define NUM_CLUMPS					7
#define IRREGULAR_CLUMPS_SHARE		0.35	//	of the disk's light
#define SPIRAL_CLUMPS_SHARE			0.12
#define CLUMP_SIZE					0.22	//	sigma, in half-light radii
#define CLUMPS_REACH				3.0		//	how far from the galaxy's center a clump's may lie, in the same units

static double StretchConstant(	//	a in SyntheticTone(), 0 for no stretch
	double	aStretch)
{
	double	a = pow(1000.0, aStretch) - 1.0;

	return (a > 0.01 ? a : 0.0);
}

static double DrawingThreshold(	//	the least brightness worth drawing
	double	aStretch)
{
	//	A tenth of one of the picture's 255 steps, above black, where a stretch raises the light most.
	double	a = StretchConstant(aStretch);

	return (a > 0.0 ? expm1(0.1/255.0 * log1p(a)) / a : 0.1/255.0);
}

static double BlurInPixels(	//	sigma
	ModelData	*md,
	double		aPixelsPerUnit)
{
	double	theBlur = aPixelsPerUnit * TELESCOPE_BLUR / (GAUSSIAN_WIDTH_PER_SIGMA * ARCSECONDS_PER_RADIAN);

	return (md->itsSynthetic.itsBlurFlag && theBlur > MIN_BLUR ? theBlur : MIN_BLUR);
}

static double ReachBound(
	unsigned int	aClass,
	double			aSize,		//	the galaxy's half-light radius as it spans the direction asked about, at most
	double			aLight,		//	of all its parts, in its brightest color
	double			aBlur,		//	sigma
	double			aThreshold)
{
	//	The distance from a galaxy's center, along one direction, beyond which none of its terms
	//	gets drawn (see AddTerm()).  aSize and aBlur are in pixels and aLight in the brightness of
	//	square pixels, or in radians and steradians.
	//
	//	A term's variance along the direction is C = v·aSize² + aBlur² at most, v being the term's own.
	//	Its peak is its light over 2π√det, and √det is at least C/10:  a disk seen edge-on is a fifth as
	//	thick as it is wide, and the flat picture lengthens it by √3 at most, at the corners of a
	//	view of 90 degrees.  So the term is drawn out to
	//
	//		√(2 C ln(10·aLight / (2π C aThreshold)))
	//
	//	at most.  C·ln(k/C) grows with C up to C = k/e, and is less than C beyond.  So the widest term's C,
	//	and 1 where the logarithm is less, bound them all.
	const GalaxyShape	*theShape	= &gShapes[aClass];
	double				theWidest	= 0.0,
						theVariance,
						theReach,
						theClumpsReach;

	if (theShape->itsBulgeShare > 0.0)
		theWidest = fmax(theWidest, gDeVaucouleurs[NUM_DE_VAUCOULEURS_TERMS - 1].itsVariance * theShape->itsBulgeRadius * theShape->itsBulgeRadius);
	if (theShape->itsBulgeShare < 1.0)
		theWidest = fmax(theWidest, gExponential[NUM_EXPONENTIAL_TERMS - 1].itsVariance * theShape->itsDiskRadius * theShape->itsDiskRadius);

	theVariance	= theWidest * aSize * aSize + aBlur * aBlur;
	theReach	= sqrt(2.0 * theVariance * fmax(1.0, log(10.0 * aLight / (2.0 * PI * theVariance * aThreshold))));

	if (aClass == SyntheticClassLateSpiral || aClass == SyntheticClassIrregular)
	{
		theVariance		= CLUMP_SIZE * CLUMP_SIZE * aSize * aSize + aBlur * aBlur;
		theClumpsReach	= CLUMPS_REACH * aSize
						+ sqrt(2.0 * theVariance * fmax(1.0, log(10.0 * aLight / (2.0 * PI * theVariance * aThreshold))));
		theReach		= fmax(theReach, theClumpsReach);
	}

	return theReach;
}

static double GalaxyReach(	//	the same, and 0 for a galaxy too faint to draw
	unsigned int	aClass,
	double			aSize,
	double			aLight,
	double			aBlur,
	double			aThreshold)
{
	//	The blur alone brings the peak down to aLight / (2π aBlur²).
	if ( ! (aLight > 2.0 * PI * aBlur * aBlur * aThreshold) )
		return 0.0;

	return ReachBound(aClass, aSize, aLight, aBlur, aThreshold);
}


#pragma mark -
#pragma mark Finding the galaxies in view

static void MakeLayers(
	SyntheticFrame	*aFrame)
{
	//	The layers that this frame might show, each with the greatest distance to look for its galaxies.
	const SyntheticModel	*theModel = aFrame->itsModel;
	const double			*theCumulative = theModel->itsCumulative[NUM_SYNTHETIC_CLASSES];
	double					theCubicRadius	= pow(theModel->itsRadius, 3.0),
							theLimitCosh	= 1.0 + theModel->itsSettings.itsRedshiftLimit,
							theBrightEnd,
							theBinCosh,
							theSize,
							theLight,
							theReach,
							theGreatestDensity;
	unsigned int			theNumMarks,
							b,
							c,
							j,
							k;
	int						i;
	uint64_t				theState;
	SyntheticLayer			*theLayer;

	//	The density of the volume element in Klein coordinates, (1 - k²)⁻², is greatest at the corners of the tile.
	theGreatestDensity = pow(1.0 - aFrame->itsCubeSize * aFrame->itsCubeSize, -2.0);

	if (theModel->itsSettings.itsDensityRule == SyntheticThroughSpace)
	{
		//	the last layer holds all the marks u that an image at the redshift limit may show
		theNumMarks = 1 + (unsigned int) ceil(3.0 * log2(theLimitCosh) - 1.0e-9);
		if (theNumMarks > MAX_MARK_LAYERS)
			theNumMarks = MAX_MARK_LAYERS;
	}
	else
		theNumMarks = 1;

	aFrame->itsNumLayers = 0;
	for (b = 0; b < MODEL_MAX_BINS; b++)
	{
		if ( ! (theCumulative[(b + 1) * MODEL_STEPS_PER_MAGNITUDE] > theCumulative[b * MODEL_STEPS_PER_MAGNITUDE]) )
			continue;

		//	How far might the most luminous of them be seen, and how far from its center might one reach?
		theBrightEnd	= MODEL_BRIGHT_END + b;
		theBinCosh		= 0.0;
		theReach		= 0.0;
		for (c = 0; c < NUM_SYNTHETIC_CLASSES; c++)
		{
			//	from the far end, because a blue galaxy may grow brighter with distance over a part of the way
			for (i = MODEL_NUM_DISTANCES - 1; i >= 0; i--)
				if (theBrightEnd + theModel->itsFaintness[c][i] + theModel->itsRadiusModulus <= aFrame->itsMagnitudeCut)
					break;
			if (i >= 0)
				theBinCosh = fmax(theBinCosh, (i < MODEL_NUM_DISTANCES - 2 ? cosh(theModel->itsDistances[i + 2]) : theLimitCosh));

			//	At distance d one spans theSize / tanh d, and shows theLight / tanh² d, at most.  So its reach times
			//	tanh d is ReachBound() of theSize and theLight and of the blur times tanh d, and
			//	so no more than with the whole blur.
			theSize		= 0.001 * aFrame->itsSizeFactor / theModel->itsRadius	//	kiloparsecs to units of R
							* MedianHalfLightRadius(c, theBrightEnd) / gShapes[c].itsCircleFactor
							* exp(MAX_SCATTER_SIGMAS * HalfLightRadiusScatter(c, theBrightEnd + 1.0));
			theLight	= aFrame->itsLightScale * aFrame->itsCornerStretch * theModel->itsMostLight[c]
							* pow(10.0, -0.4 * (theBrightEnd + theModel->itsRadiusModulus));
			theReach	= fmax(theReach, ReachBound(c, theSize, theLight, aFrame->itsBlur / aFrame->itsPixelsPerUnit, aFrame->itsThreshold));
		}
		if (theBinCosh == 0.0)
			continue;

		for (j = 0; j < theNumMarks; j++)
		{
			theLayer = &aFrame->itsLayers[aFrame->itsNumLayers++];
			theLayer->itsBin			= b;
			theLayer->itsCumulativeLow	= theCumulative[      b * MODEL_STEPS_PER_MAGNITUDE];
			theLayer->itsCumulativeHigh	= theCumulative[(b + 1) * MODEL_STEPS_PER_MAGNITUDE];
			theLayer->itsMarkHigh		= ldexp(1.0, - (int) j);
			theLayer->itsMarkLow		= (j + 1 < theNumMarks ? ldexp(1.0, - (int) j - 1) : 0.0);
			theLayer->itsDensity		= (theLayer->itsCumulativeHigh - theLayer->itsCumulativeLow)
											* (theLayer->itsMarkHigh - theLayer->itsMarkLow) * theCubicRadius;
			theLayer->itsMaxCosh		= fmin(theBinCosh, theLimitCosh);
			if (theLayer->itsMarkLow > 0.0)
				theLayer->itsMaxCosh	= fmin(theLayer->itsMaxCosh, pow(theLayer->itsMarkLow, -1.0/3.0));
			theLayer->itsMaxSinh		= sqrt((theLayer->itsMaxCosh - 1.0) * (theLayer->itsMaxCosh + 1.0));
			theLayer->itsReach			= theReach;
			for (	k = 0;
					k < MAX_CELL_LEVEL && theLayer->itsDensity * pow(ldexp(2.0 * aFrame->itsCubeSize, - (int) k), 3.0) * theGreatestDensity > GALAXIES_PER_CELL;
					k++)
				;
			theLayer->itsLevel			= k;
			theState					= ((uint64_t) aFrame->itsFieldNumber << 32) | (b << 8) | j;
			theLayer->itsSeed			= NextRandom(&theState);
		}
	}
}

static ErrorText FindTilesInView(
	SyntheticFrame	*aFrame,		//	itsTiles gets allocated here
	ModelData		*md,
	const Matrix	*aViewMatrix,
	double			anOutradius,
	unsigned int	*aNumTiles)
{
	//	The tiles that meet the view, out to the farthest distance that a layer needs, found by
	//	walking from tile to tile through the faces, from the observer's own.  They fill the view
	//	without a gap, because the view is convex:  the line from the observer to any point of
	//	it stays inside.
	//
	//	The same tile may be reached in several ways.  Two tiles' centers lie at least twice the
	//	inradius apart, and a sphere of that radius about each fits in a tile, so a table of the
	//	centers' places tells a tile already found.
	ErrorText		theError		= NULL;
	Matrix			theFaces[MAX_SYNTHETIC_FACES],
					theTile,
					theNeighbor;
	double			theMaxCosh		= 1.0,
					theReach		= 0.0,
					theMargin,
					theDistance,
					theProduct,
					theNearest,
					*c;
	unsigned int	theNumFaces,
					theNumTiles		= 0,
					theRoom			= 256,
					theTableSize	= 1024,		//	a power of 2, at least 4 times the number of tiles
					*theTable		= NULL,		//	1 + the tile's index, or 0
					*theLargerTable,
					theNext,
					f,
					i,
					j,
					k;
	SyntheticTile	*theLargerList;
	uint64_t		theHash;
	int64_t			theLow[3],
					theHigh[3],
					theKey[3];
	bool			theFoundFlag;

	#define TILE_GRID		0.0625		//	well under twice the inradius of any space, well over the roundoff
	#define TILE_TOLERANCE	1.0e-5
	#define TILE_HASH(key)	(Scramble(Scramble(Scramble((uint64_t) (key)[0]) + (uint64_t) (key)[1]) + (uint64_t) (key)[2]))

	*aNumTiles = 0;
	theNumFaces = GetDirichletDomainFaces(md->itsDirichletDomain, MAX_SYNTHETIC_FACES, NULL, theFaces);

	for (i = 0; i < aFrame->itsNumLayers; i++)
	{
		theMaxCosh	= fmax(theMaxCosh, aFrame->itsLayers[i].itsMaxCosh);
		theReach	= fmax(theReach,   aFrame->itsLayers[i].itsReach);
	}
	theMargin = sinh(anOutradius + theReach * theMaxCosh);

	aFrame->itsTiles	= (SyntheticTile *) GET_MEMORY(theRoom * sizeof(SyntheticTile));
	theTable			= (unsigned int *) GET_MEMORY(theTableSize * sizeof(unsigned int));
	if (aFrame->itsTiles == NULL || theTable == NULL)
	{
		theError = u"Couldn't get memory for the tiles of the synthetic field.";
		goto CleanUpFindTilesInView;
	}
	memset(theTable, 0, theTableSize * sizeof(unsigned int));

	theTile = *aViewMatrix;
	for (theNext = 0; ; theNext++)
	{
		//	First the observer's own tile, then the neighbors of each tile found.
		if (theNext > 0)
		{
			if (theNext > theNumTiles)
				break;
			memcpy(theTile.m, aFrame->itsTiles[theNext - 1].itsMatrix, sizeof(theTile.m));
			theTile.itsParity = ImagePositive;	//	unused
		}

		for (f = 0; f < (theNext > 0 ? theNumFaces : 1); f++)
		{
			if (theNext > 0)
				MatrixProduct(&theFaces[f], &theTile, &theNeighbor);
			else
				theNeighbor = theTile;
			c = theNeighbor.m[3];	//	the tile's center

			//	Does the tile reach into the view?
			theDistance	= SafeAcosh(c[3]);
			theNearest	= fmax(0.0, theDistance - anOutradius);
			if (theNext > 0)
			{
				if (cosh(theNearest) > theMaxCosh)
					continue;
				for (i = 0; i < 4; i++)
				{
					theProduct = aFrame->itsPlanes[i][0] * c[0] + aFrame->itsPlanes[i][1] * c[1] + aFrame->itsPlanes[i][2] * c[2];
					if (theProduct < - theMargin)
						break;
				}
				if (i < 4)
					continue;
			}

			//	Is it new?  A center near the edge of a grid cell may have been filed in the next one.
			for (i = 0; i < 3; i++)
			{
				theLow[i]	= (int64_t) floor((c[i] - TILE_TOLERANCE) / TILE_GRID);
				theHigh[i]	= (int64_t) floor((c[i] + TILE_TOLERANCE) / TILE_GRID);
			}
			theFoundFlag = false;
			for (theKey[0] = theLow[0]; theKey[0] <= theHigh[0] && ! theFoundFlag; theKey[0]++)
				for (theKey[1] = theLow[1]; theKey[1] <= theHigh[1] && ! theFoundFlag; theKey[1]++)
					for (theKey[2] = theLow[2]; theKey[2] <= theHigh[2] && ! theFoundFlag; theKey[2]++)
					{
						theHash = TILE_HASH(theKey);
						for (k = (unsigned int) theHash & (theTableSize - 1); theTable[k] != 0; k = (k + 1) & (theTableSize - 1))
						{
							const double	*e = aFrame->itsTiles[theTable[k] - 1].itsMatrix[3];

							if (fabs(e[0] - c[0]) < TILE_TOLERANCE && fabs(e[1] - c[1]) < TILE_TOLERANCE && fabs(e[2] - c[2]) < TILE_TOLERANCE)
							{
								theFoundFlag = true;
								break;
							}
						}
					}
			if (theFoundFlag)
				continue;

			//	Keep it.
			if (theNumTiles == theRoom)
			{
				if (theNumTiles >= MAX_SYNTHETIC_TILES)
					goto CleanUpFindTilesInView;	//	the nearest ones will do
				theLargerList = (SyntheticTile *) GET_MEMORY(2 * theRoom * sizeof(SyntheticTile));
				if (theLargerList == NULL)
				{
					theError = u"Couldn't get memory for the tiles of the synthetic field.";
					goto CleanUpFindTilesInView;
				}
				memcpy(theLargerList, aFrame->itsTiles, theNumTiles * sizeof(SyntheticTile));
				FREE_MEMORY(aFrame->itsTiles);
				aFrame->itsTiles = theLargerList;
				theRoom *= 2;
			}
			memcpy(aFrame->itsTiles[theNumTiles].itsMatrix, theNeighbor.m, sizeof(theNeighbor.m));
			aFrame->itsTiles[theNumTiles].itsNearestCosh = cosh(theNearest);
			theNumTiles++;

			if (4 * theNumTiles > theTableSize)
			{
				//	a larger table, filled again
				theLargerTable = (unsigned int *) GET_MEMORY(4 * theTableSize * sizeof(unsigned int));
				if (theLargerTable == NULL)
				{
					theError = u"Couldn't get memory for the tiles of the synthetic field.";
					goto CleanUpFindTilesInView;
				}
				FREE_MEMORY(theTable);
				theTable		= theLargerTable;
				theTableSize   *= 4;
				memset(theTable, 0, theTableSize * sizeof(unsigned int));
				j = 0;
			}
			else
				j = theNumTiles - 1;
			for ( ; j < theNumTiles; j++)
			{
				for (i = 0; i < 3; i++)
					theKey[i] = (int64_t) floor(aFrame->itsTiles[j].itsMatrix[3][i] / TILE_GRID);
				theHash = TILE_HASH(theKey);
				for (k = (unsigned int) theHash & (theTableSize - 1); theTable[k] != 0; k = (k + 1) & (theTableSize - 1))
					;
				theTable[k] = j + 1;
			}
		}
	}

CleanUpFindTilesInView:

	FREE_MEMORY_SAFELY(theTable);
	*aNumTiles = theNumTiles;

	return theError;
}

static void MakeSight(
	const SyntheticFrame	*aFrame,
	const SyntheticTile		*aTile,
	const SyntheticLayer	*aLayer,
	SyntheticSight			*aSight)
{
	unsigned int	i,
					j;
	const double	(*m)[4] = aTile->itsMatrix;

	//	A point (k, 1)·w of the tile lies at q = (k, 1)·w·m, and the observer sees it within
	//	the view's side i if q·n ≥ 0, n being the side's inward normal.  Its image may still reach into the
	//	view from up to itsReach·q[3] outside (see itsReach), so take q·n + itsReach·q[3] ≥ 0.
	for (i = 0; i < 4; i++)
	{
		for (j = 0; j < 4; j++)
			aSight->itsPlanes[i][j] = m[j][0] * aFrame->itsPlanes[i][0]
									+ m[j][1] * aFrame->itsPlanes[i][1]
									+ m[j][2] * aFrame->itsPlanes[i][2]
									+ m[j][3] * aLayer->itsReach;
		aSight->itsPlaneSpans[i] = fabs(aSight->itsPlanes[i][0]) + fabs(aSight->itsPlanes[i][1]) + fabs(aSight->itsPlanes[i][2]);
	}

	//	The observer is where the tile's points go to (0, 0, 0, 1):  the last row of the inverse matrix.
	//	With o the observer, p a point and k the Klein coordinates of each,
	//
	//		sinh² d = o[3]² p[3]² (|kp - ko|² - |kp × ko|²)  ≥  o[3]² |kp - ko|² p[3]² (1 - |kp|²)  =  o[3]² |kp - ko|²,
	//
	//	because kp × ko = kp × (ko - kp).
	for (j = 0; j < 3; j++)
		aSight->itsObserver[j] = - m[j][3] / m[3][3];
	aSight->itsMaxSeparation = aLayer->itsMaxSinh / m[3][3];
}

static bool CellMayShow(
	const SyntheticFrame	*aFrame,
	const SyntheticSight	*aSight,
	SyntheticCell			*aCell)	//	drops the faces that the cell lies wholly inside of from itsFaces
{
	//	Might a galaxy in this cell show?  May say yes wrongly, never no.
	double			h = ldexp(aFrame->itsCubeSize, - (int) aCell->itsLevel),	//	half the cell's side
					k[3],	//	its center
					t,
					s;
	unsigned int	i,
					f;

	for (i = 0; i < 3; i++)
		k[i] = (2.0 * aCell->itsPlace[i] + 1.0) * h - aFrame->itsCubeSize;

	//	the view's sides
	for (i = 0; i < 4; i++)
		if (aSight->itsPlanes[i][0] * k[0] + aSight->itsPlanes[i][1] * k[1] + aSight->itsPlanes[i][2] * k[2] + aSight->itsPlanes[i][3]
				+ h * aSight->itsPlaneSpans[i] < 0.0)
			return false;

	//	the layer's greatest distance
	s = 0.0;
	for (i = 0; i < 3; i++)
	{
		t = fabs(k[i] - aSight->itsObserver[i]) - h;
		if (t > 0.0)
			s += t * t;
	}
	if (s > aSight->itsMaxSeparation * aSight->itsMaxSeparation)
		return false;

	//	the tile's faces
	for (f = 0; f < aFrame->itsNumFaces; f++)
	{
		if (f < 64 && ! (aCell->itsFaces & (1ull << f)) )
			continue;
		t = aFrame->itsFaces[f][0] * k[0] + aFrame->itsFaces[f][1] * k[1] + aFrame->itsFaces[f][2] * k[2] + aFrame->itsFaces[f][3];
		s = h * aFrame->itsFaceSpans[f];
		if (t - s > 0.0)
			return false;		//	wholly outside
		if (f < 64 && t + s <= 0.0)
			aCell->itsFaces &= ~(1ull << f);	//	wholly inside
	}

	return true;
}

static bool AddGalaxy(
	SyntheticBin			*aBin,
	const SyntheticGalaxy	*aGalaxy)
{
	SyntheticGalaxy	*theLargerList;
	unsigned int	theRoom;

	if (aBin->itsNumGalaxies == aBin->itsRoom)
	{
		theRoom			= (aBin->itsRoom > 0 ? 2 * aBin->itsRoom : 1024);
		theLargerList	= (SyntheticGalaxy *) GET_MEMORY(theRoom * sizeof(SyntheticGalaxy));
		if (theLargerList == NULL)
		{
			aBin->itsMemoryFailed = true;
			return false;
		}
		if (aBin->itsGalaxies != NULL)
		{
			memcpy(theLargerList, aBin->itsGalaxies, aBin->itsNumGalaxies * sizeof(SyntheticGalaxy));
			FREE_MEMORY(aBin->itsGalaxies);
		}
		aBin->itsGalaxies	= theLargerList;
		aBin->itsRoom		= theRoom;
	}
	aBin->itsGalaxies[aBin->itsNumGalaxies++] = *aGalaxy;

	return true;
}

static void OpenCell(
	const SyntheticFrame	*aFrame,
	const SyntheticTile		*aTile,
	const SyntheticLayer	*aLayer,
	const SyntheticSight	*aSight,
	const SyntheticCell		*aCell,		//	one that may show
	SyntheticBin			*aBin)
{
	//	Find the galaxies in view in a cell of any level.
	SyntheticCell	theStack[7 * MAX_CELL_LEVEL + 8],
					theCell,
					thePart;
	unsigned int	theDepth = 0,
					theNumGalaxies,
					i,
					n,
					f;
	double			h,
					theCorner[3],
					theLargest,
					theGreatestDensity,
					k[3],
					theSquare;
	uint64_t		theCellState,
					theState;
	SyntheticGalaxy	theGalaxy;

	theStack[theDepth++] = *aCell;
	while (theDepth > 0)
	{
		theCell = theStack[--theDepth];

		if (theCell.itsLevel < aLayer->itsLevel)
		{
			for (i = 0; i < 8; i++)
			{
				thePart.itsLevel	= theCell.itsLevel + 1;
				thePart.itsPlace[0]	= 2 * theCell.itsPlace[0] + (i & 1);
				thePart.itsPlace[1]	= 2 * theCell.itsPlace[1] + ((i >> 1) & 1);
				thePart.itsPlace[2]	= 2 * theCell.itsPlace[2] + (i >> 2);
				thePart.itsFaces	= theCell.itsFaces;
				if (CellMayShow(aFrame, aSight, &thePart))
					theStack[theDepth++] = thePart;
			}
			continue;
		}

		//	The cell's galaxies:  as many random points as its volume holds at the greatest density of
		//	the volume element in it, each kept with the probability that brings the density down to its own.
		h			= ldexp(aFrame->itsCubeSize, - (int) theCell.itsLevel);
		theLargest	= 0.0;
		for (i = 0; i < 3; i++)
		{
			theCorner[i]	= 2.0 * theCell.itsPlace[i] * h - aFrame->itsCubeSize;
			k[i]			= fmax(fabs(theCorner[i]), fabs(theCorner[i] + 2.0 * h));
			theLargest	   += k[i] * k[i];
		}
		theLargest			= fmin(theLargest, aFrame->itsCubeSize * aFrame->itsCubeSize);	//	no point of the tile is farther out
		theGreatestDensity	= 1.0 / ((1.0 - theLargest) * (1.0 - theLargest));

		theCellState = Scramble(aLayer->itsSeed ^ (  (uint64_t) theCell.itsPlace[0]
												  | ((uint64_t) theCell.itsPlace[1] << 21)
												  | ((uint64_t) theCell.itsPlace[2] << 42)));
		theNumGalaxies = NextPoisson(&theCellState, aLayer->itsDensity * 8.0 * h * h * h * theGreatestDensity);
		for (n = 0; n < theNumGalaxies; n++)
		{
			//	Each has its own random numbers, so that none depends on what became of the others.
			theState = NextRandom(&theCellState);

			theSquare = 0.0;
			for (i = 0; i < 3; i++)
			{
				k[i]		 = theCorner[i] + 2.0 * h * NextFraction(&theState);
				theSquare	+= k[i] * k[i];
			}
			if (NextFraction(&theState) * theGreatestDensity * (1.0 - theSquare) * (1.0 - theSquare) >= 1.0
			 || theSquare >= 1.0)
				continue;
			for (f = 0; f < aFrame->itsNumFaces; f++)
				if ((f >= 64 || (theCell.itsFaces & (1ull << f)))
				 && aFrame->itsFaces[f][0] * k[0] + aFrame->itsFaces[f][1] * k[1] + aFrame->itsFaces[f][2] * k[2] + aFrame->itsFaces[f][3] > 0.0)
					break;
			if (f < aFrame->itsNumFaces)
				continue;	//	outside the tile
			for (i = 0; i < 4; i++)
				if (aSight->itsPlanes[i][0] * k[0] + aSight->itsPlanes[i][1] * k[1] + aSight->itsPlanes[i][2] * k[2] + aSight->itsPlanes[i][3] < 0.0)
					break;
			if (i < 4)
				continue;	//	outside the view

			if (MakeGalaxy(aFrame, aTile, aLayer, k, &theState, &theGalaxy)
			 && ! AddGalaxy(aBin, &theGalaxy))
				return;
		}
	}
}

static bool MakeGalaxy(
	const SyntheticFrame	*aFrame,
	const SyntheticTile		*aTile,
	const SyntheticLayer	*aLayer,
	const double			aKleinPoint[3],
	uint64_t				*aState,
	SyntheticGalaxy			*aGalaxy)
{
	//	The rest of a galaxy at a given point of the tile.  Returns false if it doesn't show.
	const SyntheticModel	*theModel	= aFrame->itsModel;
	const double			(*m)[4]		= aTile->itsMatrix;
	double					p[4],				//	the point, in the tile
							q[4],				//	the same, as the observer sees it
							n[3],				//	the direction to it
							e[3],				//	the direction nearest to it in the view
							theOffset[3],		//	from e to n
							theCosine,			//	of the angle between them
							theSinh,
							theLogCosh,
							theDistance,
							theMark,
							t,
							theMagnitude,		//	absolute
							theMagnitudes[SYNTHETIC_NUM_BANDS],
							theLights[2][SYNTHETIC_NUM_BANDS],	//	of the spheroid and of the disk:  the brightness
												//		drawn, added up over the sky in steradians
							theMostLight,		//	of both, in the brightest color
							theSize,			//	the half-light radius, as an angle
							a[4],
							u[4],
							theAxis[3],
							v[4],
							theTransverse[3],
							theRadial,
							theScale,
							theReach[2],
							theLight,
							theBulgeLight,
							theTilt,
							theStretch,
							theRamp[3],
							theStrongest;
	unsigned int			theClass,
							theLow,
							theHigh,
							theMiddle,
							i,
							j;

	aGalaxy->itsIdentity = *aState;

	p[3] = 1.0 / sqrt(1.0 - aKleinPoint[0]*aKleinPoint[0] - aKleinPoint[1]*aKleinPoint[1] - aKleinPoint[2]*aKleinPoint[2]);
	for (i = 0; i < 3; i++)
		p[i] = aKleinPoint[i] * p[3];
	for (j = 0; j < 4; j++)
		q[j] = p[0] * m[0][j] + p[1] * m[1][j] + p[2] * m[2][j] + p[3] * m[3][j];
	if (q[3] > aLayer->itsMaxCosh)
		return false;

	//	Does this image show the galaxy?
	theMark = aLayer->itsMarkLow + (aLayer->itsMarkHigh - aLayer->itsMarkLow) * NextFraction(aState);
	if (theModel->itsSettings.itsDensityRule == SyntheticThroughSpace
	 && theMark * q[3] * q[3] * q[3] >= 1.0)
		return false;

	//	Its luminosity, from the layer's part of the luminosity function
	t		= aLayer->itsCumulativeLow + (aLayer->itsCumulativeHigh - aLayer->itsCumulativeLow) * NextFraction(aState);
	theLow	= aLayer->itsBin * MODEL_STEPS_PER_MAGNITUDE;
	theHigh	= theLow + MODEL_STEPS_PER_MAGNITUDE;
	while (theHigh - theLow > 1)
	{
		theMiddle = (theLow + theHigh) / 2;
		if (theModel->itsCumulative[NUM_SYNTHETIC_CLASSES][theMiddle] <= t)
			theLow	= theMiddle;
		else
			theHigh	= theMiddle;
	}
	{
		const double	*theTotal	= theModel->itsCumulative[NUM_SYNTHETIC_CLASSES];
		double			theNumber	= theTotal[theHigh] - theTotal[theLow];

		if ( ! (theNumber > 0.0) )
			return false;
		theMagnitude = MODEL_BRIGHT_END + (theLow + (t - theTotal[theLow]) / theNumber) / MODEL_STEPS_PER_MAGNITUDE;

		//	and its type, from the types' shares there
		t = theNumber * NextFraction(aState);
		for (theClass = 0; theClass < NUM_SYNTHETIC_CLASSES - 1; theClass++)
		{
			t -= theModel->itsCumulative[theClass][theHigh] - theModel->itsCumulative[theClass][theLow];
			if (t < 0.0)
				break;
		}
	}

	//	Is it bright enough?
	theSinh		= sqrt(q[0]*q[0] + q[1]*q[1] + q[2]*q[2]);	//	keeps its digits near the observer, where cosh d - 1 loses them
	theDistance	= asinh(theSinh);
	theMagnitudes[0] = theMagnitude + theModel->itsRadiusModulus + BandFaintness(theClass, theModel->itsSettings.itsYoungShare, 0, theDistance, theModel->itsMetricLaw);
	if ( ! (theMagnitudes[BAND_OF_MAGNITUDE_LIMIT] <= aFrame->itsMagnitudeCut) )
		return false;

	//	Its size
	theSize = 0.001 * aFrame->itsSizeFactor / theModel->itsRadius
				* MedianHalfLightRadius(theClass, theMagnitude) / gShapes[theClass].itsCircleFactor
				* exp(HalfLightRadiusScatter(theClass, theMagnitude) * NextGaussian(aState))
				* q[3] / theSinh;		//	a length spans itself / tanh d
	if (theSize > MAX_ANGULAR_SIZE)
		return false;

	//	Its light in the three bands
	theLogCosh	= log(q[3]);
	theTilt		= COLOR_SCATTER * NextGaussian(aState);
	for (i = 0; i < SYNTHETIC_NUM_BANDS; i++)
	{
		if (i > 0)
			theMagnitudes[i] = theMagnitudes[0]
							 + SpectrumMagnitude(theClass, theModel->itsSettings.itsYoungShare, log(gBandWavelengths[i]) - theLogCosh)
							 - SpectrumMagnitude(theClass, theModel->itsSettings.itsYoungShare, log(gBandWavelengths[0]) - theLogCosh)
							 + theTilt * log2(gBandWavelengths[0] / gBandWavelengths[i]);
		theLight = gBandWeights[i] * aFrame->itsLightScale * pow(10.0, -0.4 * theMagnitudes[i]);	//	0 where there is no light

		//	The bulge has an elliptical's spectrum.
		if (theClass == SyntheticClassSpheroid)
			theBulgeLight = theLight;
		else if (theLight > 0.0 && gShapes[theClass].itsBulgeShare > 0.0)
		{
			theBulgeLight = theLight * gShapes[theClass].itsBulgeShare
							* pow(10.0, -0.4 * (  SpectrumMagnitude(SyntheticClassSpheroid, 0.0, log(gBandWavelengths[i]) - theLogCosh)
												- SpectrumMagnitude(theClass, theModel->itsSettings.itsYoungShare, log(gBandWavelengths[i]) - theLogCosh)));
			theBulgeLight = fmin(theBulgeLight, theLight);
		}
		else
			theBulgeLight = 0.0;
		theLights[0][i] = theBulgeLight;
		theLights[1][i] = theLight - theBulgeLight;
	}

	//	With the redshift colors on, the color tells the redshift instead.  The strongest of its
	//	three parts gets the three bands' average light.
	aGalaxy->itsColorParameter = 0.0;
	if (aFrame->itsRedshiftColoring != RedshiftColoringNone)
	{
		t = RedshiftColorParameter(q[3] - 1.0, aFrame->itsRedshiftRange);
		aGalaxy->itsColorParameter = t;
		RedshiftColorRGB(aFrame->itsRedshiftColoring, RedshiftColorRamp(t, aFrame->itsBlackBeyondRange), theRamp);
		theStrongest = 0.0;
		for (i = 0; i < 3; i++)
		{
			theRamp[i]		= GammaEncode(theRamp[i]);	//	the light adds up as the picture's own values do (see SyntheticTone())
			theStrongest	= fmax(theStrongest, theRamp[i]);
		}
		for (j = 0; j < 2; j++)
		{
			theLight = (theLights[j][0] + theLights[j][1] + theLights[j][2]) / 3.0
						* RedshiftLightFactor(t, aFrame->itsBlackBeyondRange) / theStrongest;
			for (i = 0; i < 3; i++)
				theLights[j][i] = theLight * theRamp[i];
		}
	}

	theMostLight = 0.0;
	for (i = 0; i < SYNTHETIC_NUM_BANDS; i++)
		theMostLight = fmax(theMostLight, theLights[0][i] + theLights[1][i]);

	//	Does it reach into the view?
	for (i = 0; i < 3; i++)
		n[i] = q[i] / theSinh;
	t = GalaxyReach(theClass, theSize, theMostLight * aFrame->itsCornerStretch, aFrame->itsBlur / aFrame->itsPixelsPerUnit, aFrame->itsThreshold);
	t = (t < 0.5 * PI ? sin(t) : 1.0);
	for (i = 0; i < 4; i++)
		if (n[0] * aFrame->itsPlanes[i][0] + n[1] * aFrame->itsPlanes[i][1] + n[2] * aFrame->itsPlanes[i][2] < -t)
			return false;

	//	The flat picture stretches what lies far from its center, without limit toward 90° from it, and
	//	how it stretches a small part of the sky holds for that part alone.  So a galaxy whose center lies
	//	outside the view is drawn as the nearest direction in the view, e, would have it, set off
	//	by the angle between the two.  (Drop n onto each side of the view that it lies beyond;  the
	//	second time around is for the corners.)
	for (i = 0; i < 3; i++)
		e[i] = n[i];
	for (i = 0; i < 8; i++)
	{
		const double	*thePlane = aFrame->itsPlanes[i % 4];

		t = e[0] * thePlane[0] + e[1] * thePlane[1] + e[2] * thePlane[2];
		if (t < 0.0)
			for (j = 0; j < 3; j++)
				e[j] -= t * thePlane[j];
	}
	t = sqrt(e[0]*e[0] + e[1]*e[1] + e[2]*e[2]);
	if ( ! (e[2] > 0.0) )
		return false;	//	straight behind the observer, or nearly
	for (i = 0; i < 3; i++)
		e[i] /= t;
	theCosine = n[0]*e[0] + n[1]*e[1] + n[2]*e[2];
	for (i = 0; i < 3; i++)
		theOffset[i] = n[i] - theCosine * e[i];
	t = sqrt(theOffset[0]*theOffset[0] + theOffset[1]*theOffset[1] + theOffset[2]*theOffset[2]);	//	the sine of the angle
	t = (t > 1.0e-12 ? atan2(t, theCosine) / t : 0.0);
	for (i = 0; i < 3; i++)
		theOffset[i] *= t;

	//	How its three axes show.  A length along a unit vector at the galaxy spans the vector's part across
	//	the line of sight, over tanh d;  the part along the line of sight doesn't show.
	theScale = aFrame->itsPixelsPerUnit / e[2];
	{
		//	a rotation chosen at random (Shoemake's way), as a unit quaternion
		double	r	= NextFraction(aState),
				r1	= sqrt(1.0 - r),
				r2	= sqrt(r),
				t1	= 2.0 * PI * NextFraction(aState),
				t2	= 2.0 * PI * NextFraction(aState),
				x	= r1 * sin(t1),
				y	= r1 * cos(t1),
				z	= r2 * sin(t2),
				w	= r2 * cos(t2);
		double	theAxes[3][3] =
				{
					{1.0 - 2.0*(y*y + z*z),       2.0*(x*y + z*w),       2.0*(x*z - y*w)},
					{      2.0*(x*y - z*w), 1.0 - 2.0*(x*x + z*z),       2.0*(y*z + x*w)},
					{      2.0*(x*z + y*w),       2.0*(y*z - x*w), 1.0 - 2.0*(x*x + y*y)}
				};

		for (i = 0; i < 3; i++)
		{
			//	from the tile's center to the galaxy, along the straight line between them
			for (j = 0; j < 3; j++)
				theAxis[j] = theAxes[i][j];
			t = theAxis[0] * p[0] + theAxis[1] * p[1] + theAxis[2] * p[2];
			for (j = 0; j < 3; j++)
				v[j] = theAxis[j] + p[j] * t / (1.0 + p[3]);
			v[3] = t;

			//	and to the observer's coordinates
			for (j = 0; j < 4; j++)
				a[j] = v[0] * m[0][j] + v[1] * m[1][j] + v[2] * m[2][j] + v[3] * m[3][j];
			theRadial = a[3] / theSinh * q[3];
			for (j = 0; j < 3; j++)
				theTransverse[j] = a[j] - theRadial * n[j];

			//	turned by the rotation that takes n to e
			t = (theTransverse[0]*e[0] + theTransverse[1]*e[1] + theTransverse[2]*e[2]) / (1.0 + theCosine);
			for (j = 0; j < 3; j++)
				theTransverse[j] -= t * (n[j] + e[j]);

			aGalaxy->itsAxes[i][0] =  theSize * theScale * (theTransverse[0] - theTransverse[2] * e[0] / e[2]);
			aGalaxy->itsAxes[i][1] = -theSize * theScale * (theTransverse[1] - theTransverse[2] * e[1] / e[2]);
		}
	}

	//	Its place.  Does its image reach into the picture?  (A galaxy whose center lies in the picture counts, even
	//	one too faint to draw.)
	theStretch = aFrame->itsPixelsPerUnit * aFrame->itsPixelsPerUnit / (e[2] * e[2] * e[2]);
	u[0] = 0.5 * aFrame->itsWidth  + theScale * (e[0] + theOffset[0] - theOffset[2] * e[0] / e[2]);
	u[1] = 0.5 * aFrame->itsHeight - theScale * (e[1] + theOffset[1] - theOffset[2] * e[1] / e[2]);
	for (i = 0; i < 2; i++)
		theReach[i] = GalaxyReach(theClass, sqrt( aGalaxy->itsAxes[0][i] * aGalaxy->itsAxes[0][i]
												+ aGalaxy->itsAxes[1][i] * aGalaxy->itsAxes[1][i]
												+ aGalaxy->itsAxes[2][i] * aGalaxy->itsAxes[2][i]),
									theMostLight * theStretch, aFrame->itsBlur, aFrame->itsThreshold);
	if (u[0] + theReach[0] < 0.0 || u[0] - theReach[0] > aFrame->itsWidth
	 || u[1] + theReach[1] < 0.0 || u[1] - theReach[1] > aFrame->itsHeight)
		return false;

	//	A pixel away from the center of a flat picture covers less of the sky.
	for (j = 0; j < 2; j++)
		for (i = 0; i < SYNTHETIC_NUM_BANDS; i++)
			aGalaxy->itsLight[j][i] = theLights[j][i] * theStretch;

	aGalaxy->itsX					= u[0];
	aGalaxy->itsY					= u[1];
	aGalaxy->itsThickness			= SPHEROID_MIN_THICKNESS + (1.0 - SPHEROID_MIN_THICKNESS) * NextFraction(aState);
	aGalaxy->itsMagnitude			= theMagnitudes[BAND_OF_MAGNITUDE_LIMIT];
	aGalaxy->itsAbsoluteMagnitude	= theMagnitude;
	aGalaxy->itsSinhDistance		= theSinh;
	aGalaxy->itsClass				= theClass;

	return true;
}

static float MagnitudeOfRank(
	const SyntheticGalaxy	*someGalaxies,
	unsigned int			aNumGalaxies,
	unsigned int			aRank)			//	0 = the brightest;  less than aNumGalaxies
{
	//	Hoare's selection, on a copy of the magnitudes.  Returns INFINITY if memory fails.
	float			*theMagnitudes,
					thePivot,
					theSwap,
					theAnswer;
	unsigned int	theLow	= 0,
					theHigh	= aNumGalaxies - 1,
					i,
					j;

	theMagnitudes = (float *) GET_MEMORY(aNumGalaxies * sizeof(float));
	if (theMagnitudes == NULL)
		return INFINITY;
	for (i = 0; i < aNumGalaxies; i++)
		theMagnitudes[i] = someGalaxies[i].itsMagnitude;

	while (theLow < theHigh)
	{
		thePivot	= theMagnitudes[theLow + (theHigh - theLow) / 2];
		i			= theLow;
		j			= theHigh;
		for (;;)
		{
			while (theMagnitudes[i] < thePivot)
				i++;
			while (theMagnitudes[j] > thePivot)
				j--;
			if (i >= j)
				break;
			theSwap				= theMagnitudes[i];
			theMagnitudes[i]	= theMagnitudes[j];
			theMagnitudes[j]	= theSwap;
			i++;
			j--;
		}
		//	theLow to j are ≤ the pivot, j+1 to theHigh are ≥ it
		if (aRank <= j)
			theHigh	= j;
		else
			theLow	= j + 1;
	}
	theAnswer = theMagnitudes[aRank];
	FREE_MEMORY(theMagnitudes);

	return theAnswer;
}

#define NUM_SYNTHETIC_WORKERS		32
#define SYNTHETIC_TASKS_WANTED		2048
#define SYNTHETIC_TASKS_PER_CHUNK	8

ErrorText MakeSyntheticGalaxies(
	ModelData		*md,
	unsigned int	aWidth,				//	in pixels
	unsigned int	aHeight,
	SyntheticGalaxy	**someGalaxies,		//	output;  the caller frees them with FreeSyntheticGalaxies()
	unsigned int	*aNumGalaxies,		//	output
	SyntheticReport	*aReport)			//	output
{
	//	The galaxies that a view of aWidth × aHeight pixels shows from where the observer is now.
	return MakeGalaxies(md, aWidth, aHeight, md->itsDenseBudget, someGalaxies, aNumGalaxies, aReport);
}

static ErrorText MakeGalaxies(
	ModelData		*md,
	unsigned int	aWidth,				//	in pixels
	unsigned int	aHeight,
	unsigned int	aBudget,			//	at most so many galaxies, the brightest
	SyntheticGalaxy	**someGalaxies,		//	output
	unsigned int	*aNumGalaxies,		//	output
	SyntheticReport	*aReport)			//	output
{
	ErrorText		theError			= NULL;
	SyntheticFrame	*theFrame			= NULL;
	SyntheticTask	*theTasks			= NULL,
					*theMoreTasks;
	SyntheticBin	*theBins			= NULL;	//	each chunk of tasks fills one of its own
	SyntheticGalaxy	*theGalaxies		= NULL;
	Matrix			theViewMatrix;
	Vector			theHalfspaces[MAX_SYNTHETIC_FACES];
	SyntheticSight	theSight;
	SyntheticCell	theCell;
	double			theOutradius,
					theHalfWidth,
					theHalfHeight,
					theSolidAngle,
					theInverse;
	float			theFaintest;
	unsigned int	theNumTiles			= 0,
					theNumTasks			= 0,
					theRoom				= 0,
					theFirst,
					theLast,
					theBudget,
					theTotal,
					theNumChunks		= 0,
					i,
					j,
					k,
					t;

	*someGalaxies	= NULL;
	*aNumGalaxies	= 0;
	memset(aReport, 0, sizeof(*aReport));
	aReport->itsMagnitudeCut = md->itsSynthetic.itsMagnitudeLimit;

	if (md->itsSpaceType != SpaceHyperbolic || md->itsDirichletDomain == NULL || aWidth == 0 || aHeight == 0)
		return NULL;

	theFrame = (SyntheticFrame *) GET_MEMORY(sizeof(SyntheticFrame));
	if (theFrame == NULL)
		return u"Couldn't get memory for the synthetic field.";
	memset(theFrame, 0, sizeof(*theFrame));
	theFrame->itsModel = SyntheticModelFor(md);
	if (theFrame->itsModel == NULL)
	{
		theError = u"Couldn't get memory for the synthetic field's tables.";
		goto CleanUpMakeSyntheticGalaxies;
	}

	//	The view
	theFrame->itsWidth			= aWidth;
	theFrame->itsHeight			= aHeight;
	theFrame->itsPixelsPerUnit	= CharacteristicViewSize(aWidth, aHeight) * FieldOfViewZoomFactor(md->itsFieldOfView);
	theHalfWidth				= 0.5 * aWidth  / theFrame->itsPixelsPerUnit;
	theHalfHeight				= 0.5 * aHeight / theFrame->itsPixelsPerUnit;
	theSolidAngle				= 4.0 * asin(theHalfWidth * theHalfHeight
									/ sqrt((1.0 + theHalfWidth * theHalfWidth) * (1.0 + theHalfHeight * theHalfHeight)));
	for (i = 0; i < 2; i++)
	{
		theInverse = 1.0 / sqrt(1.0 + theHalfWidth * theHalfWidth);
		theFrame->itsPlanes[i][0]		= (i == 0 ? -theInverse : theInverse);
		theFrame->itsPlanes[i][2]		= theHalfWidth * theInverse;
		theInverse = 1.0 / sqrt(1.0 + theHalfHeight * theHalfHeight);
		theFrame->itsPlanes[2 + i][1]	= (i == 0 ? -theInverse : theInverse);
		theFrame->itsPlanes[2 + i][2]	= theHalfHeight * theInverse;
	}

	//	The picture
	theFrame->itsBlur				= BlurInPixels(md, theFrame->itsPixelsPerUnit);
	theFrame->itsThreshold			= DrawingThreshold(md->itsSynthetic.itsStretch);
	theFrame->itsCornerStretch		= pow(1.0 + theHalfWidth * theHalfWidth + theHalfHeight * theHalfHeight, 1.5);
	theFrame->itsLightScale			= md->itsBrightness * pow(10.0, 0.4 * md->itsSynthetic.itsExposure)
										/ (ARCSECONDS_PER_RADIAN * ARCSECONDS_PER_RADIAN);
	theFrame->itsSizeFactor			= md->itsSynthetic.itsSizeFactor;	//	not in the model's settings, for no table depends on these two
	theFrame->itsFieldNumber		= md->itsSynthetic.itsFieldNumber;
	theFrame->itsRedshiftColoring	= md->itsRedshiftColoring;
	theFrame->itsRedshiftRange		= md->itsRedshiftRange;
	theFrame->itsBlackBeyondRange	= md->itsBlackBeyondRange;

	//	The frame budget, spent on the brightest galaxies
	theBudget = aBudget;
	if (theBudget > MAX_SYNTHETIC_GALAXIES)
		theBudget = MAX_SYNTHETIC_GALAXIES;
	theFrame->itsMagnitudeCut	= MagnitudeCutFor(theFrame->itsModel, theSolidAngle, SYNTHETIC_BUDGET_SHARE * theBudget);
	aReport->itsMagnitudeCut	= theFrame->itsMagnitudeCut;
	aReport->itsBudgetCut		= (theFrame->itsMagnitudeCut < md->itsSynthetic.itsMagnitudeLimit);

	//	The tile
	theOutradius			= DirichletDomainOutradius(md->itsDirichletDomain);
	theFrame->itsCubeSize	= tanh(theOutradius);
	theFrame->itsNumFaces	= GetDirichletDomainFaces(md->itsDirichletDomain, MAX_SYNTHETIC_FACES, theHalfspaces, NULL);
	if (theFrame->itsNumFaces > MAX_SYNTHETIC_FACES)
	{
		theError = u"This space's tile has too many faces for the synthetic field.";
		goto CleanUpMakeSyntheticGalaxies;
	}
	for (i = 0; i < theFrame->itsNumFaces; i++)
	{
		for (j = 0; j < 4; j++)
			theFrame->itsFaces[i][j] = theHalfspaces[i].v[j];
		theFrame->itsFaceSpans[i] = fabs(theFrame->itsFaces[i][0]) + fabs(theFrame->itsFaces[i][1]) + fabs(theFrame->itsFaces[i][2]);
	}

	//	The layers, and the tiles in view
	MakeLayers(theFrame);
	MatrixGeometricInverse(&md->itsUserBodyPlacement, &theViewMatrix);
	theError = FindTilesInView(theFrame, md, &theViewMatrix, theOutradius, &theNumTiles);
	if (theError != NULL)
		goto CleanUpMakeSyntheticGalaxies;

	//	The tasks:  each layer in each tile at first, a cube whose parts get opened in turn
	//	until there are enough tasks to share out evenly.
	theRoom		= theNumTiles * theFrame->itsNumLayers + 8 * SYNTHETIC_TASKS_WANTED + 8;
	theTasks	= (SyntheticTask *) GET_MEMORY(theRoom * sizeof(SyntheticTask));
	if (theTasks == NULL)
	{
		theError = u"Couldn't get memory for the synthetic field.";
		goto CleanUpMakeSyntheticGalaxies;
	}
	for (i = 0; i < theNumTiles; i++)
	{
		for (j = 0; j < theFrame->itsNumLayers; j++)
		{
			if (theFrame->itsTiles[i].itsNearestCosh > theFrame->itsLayers[j].itsMaxCosh)
				continue;
			memset(&theCell, 0, sizeof(theCell));
			theCell.itsFaces = ~0ull;
			MakeSight(theFrame, &theFrame->itsTiles[i], &theFrame->itsLayers[j], &theSight);
			if (CellMayShow(theFrame, &theSight, &theCell))
			{
				theTasks[theNumTasks].itsTile	= i;
				theTasks[theNumTasks].itsLayer	= j;
				theTasks[theNumTasks].itsCell	= theCell;
				theNumTasks++;
			}
		}
	}
	theFirst = 0;
	while (theNumTasks > 0 && theNumTasks < SYNTHETIC_TASKS_WANTED)
	{
		//	Open every task's cell once.  (The list grows at most eightfold, and only from fewer than SYNTHETIC_TASKS_WANTED.)
		theMoreTasks = (SyntheticTask *) GET_MEMORY(theRoom * sizeof(SyntheticTask));
		if (theMoreTasks == NULL)
			break;
		theLast		= 0;
		theFirst	= 0;	//	did any open?
		for (i = 0; i < theNumTasks; i++)
		{
			const SyntheticLayer	*theLayer = &theFrame->itsLayers[theTasks[i].itsLayer];

			if (theTasks[i].itsCell.itsLevel >= theLayer->itsLevel)
			{
				theMoreTasks[theLast++] = theTasks[i];
				continue;
			}
			theFirst++;
			MakeSight(theFrame, &theFrame->itsTiles[theTasks[i].itsTile], theLayer, &theSight);
			for (k = 0; k < 8; k++)
			{
				theCell.itsLevel	= theTasks[i].itsCell.itsLevel + 1;
				theCell.itsPlace[0]	= 2 * theTasks[i].itsCell.itsPlace[0] + (k & 1);
				theCell.itsPlace[1]	= 2 * theTasks[i].itsCell.itsPlace[1] + ((k >> 1) & 1);
				theCell.itsPlace[2]	= 2 * theTasks[i].itsCell.itsPlace[2] + (k >> 2);
				theCell.itsFaces	= theTasks[i].itsCell.itsFaces;
				if (CellMayShow(theFrame, &theSight, &theCell))
				{
					theMoreTasks[theLast]			= theTasks[i];
					theMoreTasks[theLast].itsCell	= theCell;
					theLast++;
				}
			}
		}
		FREE_MEMORY(theTasks);
		theTasks	= theMoreTasks;
		theNumTasks	= theLast;
		if (theFirst == 0)
			break;	//	all are as small as they get
	}

	//	Do them.  Each worker takes the next chunk of tasks when it has finished one, and each chunk's
	//	galaxies go to a bin of their own, so their order doesn't depend on the workers.
	theNumChunks	= (theNumTasks + SYNTHETIC_TASKS_PER_CHUNK - 1) / SYNTHETIC_TASKS_PER_CHUNK;
	theBins			= (SyntheticBin *) GET_MEMORY((theNumChunks > 0 ? theNumChunks : 1) * sizeof(SyntheticBin));
	if (theBins == NULL)
	{
		theError = u"Couldn't get memory for the synthetic field.";
		goto CleanUpMakeSyntheticGalaxies;
	}
	memset(theBins, 0, (theNumChunks > 0 ? theNumChunks : 1) * sizeof(SyntheticBin));
	{
		__block atomic_uint		theNextChunk;
		const SyntheticFrame	*theFrameToRead		= theFrame;
		const SyntheticTask		*theTasksToRead		= theTasks;
		SyntheticBin			*theBinsToFill		= theBins;
		unsigned int			theChunkCount		= theNumChunks,
								theTaskCount		= theNumTasks;

		atomic_init(&theNextChunk, 0);
		dispatch_apply(NUM_SYNTHETIC_WORKERS, DISPATCH_APPLY_AUTO, ^(size_t aWorker)
		{
			unsigned int	theChunk,
							a,
							theStop;
			SyntheticSight	theTaskSight;

			(void) aWorker;
			while ((theChunk = atomic_fetch_add(&theNextChunk, 1)) < theChunkCount)
			{
				theStop = (theChunk + 1) * SYNTHETIC_TASKS_PER_CHUNK;
				if (theStop > theTaskCount)
					theStop = theTaskCount;
				for (a = theChunk * SYNTHETIC_TASKS_PER_CHUNK; a < theStop; a++)
				{
					const SyntheticTile		*theTile	= &theFrameToRead->itsTiles[theTasksToRead[a].itsTile];
					const SyntheticLayer	*theLayer	= &theFrameToRead->itsLayers[theTasksToRead[a].itsLayer];

					MakeSight(theFrameToRead, theTile, theLayer, &theTaskSight);
					OpenCell(theFrameToRead, theTile, theLayer, &theTaskSight, &theTasksToRead[a].itsCell, &theBinsToFill[theChunk]);
				}
			}
		});
	}

	//	Bring the bins together.
	theTotal = 0;
	for (i = 0; i < theNumChunks; i++)
	{
		if (theBins[i].itsMemoryFailed)
		{
			theError = u"Couldn't get memory for the synthetic field's galaxies.";
			goto CleanUpMakeSyntheticGalaxies;
		}
		theTotal += theBins[i].itsNumGalaxies;
	}
	theGalaxies = (SyntheticGalaxy *) GET_MEMORY((theTotal > 0 ? theTotal : 1) * sizeof(SyntheticGalaxy));
	if (theGalaxies == NULL)
	{
		theError = u"Couldn't get memory for the synthetic field's galaxies.";
		goto CleanUpMakeSyntheticGalaxies;
	}
	theTotal = 0;
	for (i = 0; i < theNumChunks; i++)
	{
		if (theBins[i].itsNumGalaxies > 0)
			memcpy(&theGalaxies[theTotal], theBins[i].itsGalaxies, theBins[i].itsNumGalaxies * sizeof(SyntheticGalaxy));
		theTotal += theBins[i].itsNumGalaxies;
		FREE_MEMORY_SAFELY(theBins[i].itsGalaxies);	//	so that the galaxies don't take twice their memory
	}

	//	The budget is a limit.  If chance brought more, the faintest go.
	if (theTotal > theBudget)
	{
		theFaintest	= MagnitudeOfRank(theGalaxies, theTotal, theBudget - 1);
		k			= 0;
		for (t = 0; t < theTotal && k < theBudget; t++)
			if (theGalaxies[t].itsMagnitude <= theFaintest)
				theGalaxies[k++] = theGalaxies[t];
		theTotal	= k;
		aReport->itsMagnitudeCut	= fmin(aReport->itsMagnitudeCut, theFaintest);
		aReport->itsBudgetCut		= true;
	}

	for (i = 0; i < theTotal; i++)
		if (theGalaxies[i].itsX >= 0.0f && theGalaxies[i].itsX < (float) aWidth
		 && theGalaxies[i].itsY >= 0.0f && theGalaxies[i].itsY < (float) aHeight)
			aReport->itsNumGalaxies++;
	*someGalaxies			= theGalaxies;
	*aNumGalaxies			= theTotal;

CleanUpMakeSyntheticGalaxies:

	if (theError != NULL)
		FREE_MEMORY_SAFELY(theGalaxies);
	if (theBins != NULL)
		for (i = 0; i < theNumChunks; i++)
			FREE_MEMORY_SAFELY(theBins[i].itsGalaxies);
	FREE_MEMORY_SAFELY(theBins);
	FREE_MEMORY_SAFELY(theTasks);
	if (theFrame != NULL)
		FREE_MEMORY_SAFELY(theFrame->itsTiles);
	FREE_MEMORY_SAFELY(theFrame);

	return theError;
}

void FreeSyntheticGalaxies(
	SyntheticGalaxy	**someGalaxies)
{
	FREE_MEMORY_SAFELY(*someGalaxies);
}


#pragma mark -
#pragma mark Drawing

//	The picture is drawn in bands of rows, each by itself, so that the processor's cores can share the work.
#define ROWS_PER_BAND				64

//	Terms of a galaxy's profile that the blur makes alike are drawn as one (see AddProfile()).
#define TERM_MERGE_TOLERANCE		0.35

//	Parts of a galaxy with colors of their own.
#define PART_SPHEROID				0
#define PART_DISK					1
#define PART_CLUMPS					2
#define NUM_GALAXY_PARTS			3

//	The details that show in a galaxy large enough, my choice for the look of it.  None changes the light
//	of a galaxy, in any color:  the arms take from between them what they add, and the clumps' light
//	comes from the disk.
#define ARMS_FROM					8.0		//	the half-light radius, in pixels, at which spiral arms begin to show,
#define ARMS_FULL					20.0	//		and at which they show in full
#define ARMS_NUM_OCTAVES			14		//	of r², from ARMS_MIN_SQUARE
#define ARMS_STEPS_PER_OCTAVE		128
#define ARMS_TABLE_SIZE				(ARMS_NUM_OCTAVES * ARMS_STEPS_PER_OCTAVE)
#define ARMS_MIN_SQUARE				0.015625f	//	2⁻⁶
#define ARMS_SHARPNESS				0.35
#define ARMS_PATCHINESS				0.5		//	how unevenly the arms shine along their length
#define ARMS_WOBBLE					0.5		//	radians, of the arms' turn
#define CLUMPS_FROM					3.0
#define CLUMPS_FULL					6.0

#define MAX_DRAWN_TERMS				(NUM_DE_VAUCOULEURS_TERMS + NUM_EXPONENTIAL_TERMS + NUM_CLUMPS)

//	One tilted Gaussian, ready to draw:  its value at (x, y) from its center is
//
//		itsPeak · exp(-y² itsRowFalloff) · exp(-(x - itsSlope·y)² itsFalloff)
typedef struct
{
	unsigned int	itsPart;
	float			itsX,
					itsY,
					itsPeak,
					itsSlope,
					itsFalloff,
					itsRowFalloff,
					itsDepth,		//	draw where the exponents add up to less than this
					itsHalfHeight;	//	the rows that this takes
} DrawnTerm;

typedef struct
{
	unsigned int	itsNumTerms;
	DrawnTerm		itsTerms[MAX_DRAWN_TERMS];
	float			itsLight[NUM_GALAXY_PARTS][SYNTHETIC_NUM_BANDS],
					itsLargestLight[NUM_GALAXY_PARTS];
	bool			itsArmsFlag;
	unsigned int	itsNumArms;
	float			itsArmStrength[SYNTHETIC_NUM_BANDS],
					itsInverseAxes[2][2];	//	from pixels to the disk's plane, in half-light radii
} DrawnGalaxy;

typedef struct
{
	float	itsCosine[ARMS_TABLE_SIZE],		//	of the arms' turn at each radius, over r^itsNumArms
			itsSine[ARMS_TABLE_SIZE],
			itsPatchCosine[ARMS_TABLE_SIZE],	//	of the direction in which they shine most, times ARMS_PATCHINESS/r
			itsPatchSine[ARMS_TABLE_SIZE],
			itsStrength[ARMS_TABLE_SIZE];
} ArmsTable;

//	The sky's glow and grain in one picture.
#define SKY_TABLE_SIZE				128		//	steps of the galaxies' light in front of it
#define SKY_TABLE_REACH				5.0		//	So many times its scatter above black, the sky's light is never cut off.
typedef struct
{
	bool			itsFlag,
					itsGrayFlag;					//	the same grain in all three colors?
	uint64_t		itsSeed;

	//	By the light of the galaxies in a pixel:  what the sky adds to it on average, and how much it
	//	scatters, both before what falls below black is cut off.
	float			itsStepsPerLight[SYNTHETIC_NUM_BANDS],
					itsLevel[SYNTHETIC_NUM_BANDS][SKY_TABLE_SIZE + 2],
					itsGrain[SYNTHETIC_NUM_BANDS][SKY_TABLE_SIZE + 2];
} SyntheticSky;


double SyntheticTone(
	double			aStretch,		//	0 to 1
	unsigned int	aBand,			//	0 red, 1 green, 2 blue
	double			aBrightness)
{
	//	The picture's own value in one color, from 0 for black to 1 for white, for a given brightness.
	//	It is what the picture stores for the screen (sRGB), as in the pictures that the telescopes'
	//	teams publish, not an amount of light.
	//
	//	First comes the tone curve of the Ultra Deep Field's published picture.  It is straight up to a
	//	knee k, and from there on it bends toward white, without a corner:
	//
	//		g(x) = x										up to x = k,
	//		g(x) = 1 - (1 - k) exp(-(x - k) / (1 - k))		beyond.
	//
	//	Each color has a knee of its own (see gToneKnees), and bends by itself, so a galaxy's bright
	//	center turns white, as it does there.  That picture's grain shows the same bend:  it gets finer
	//	where the picture is brighter, in green first and in blue last.
	//
	//	Then comes the stretch, with the Deep Field window's own function, so that equal stretches of the
	//	real picture there and of the synthetic one here change the two alike:
	//
	//		f(g) = ln(1 + a g) / ln(1 + a),		a = 1000^aStretch - 1.
	double	a = StretchConstant(aStretch),
			k = gToneKnees[aBand],
			g;

	if ( ! (aBrightness > 0.0) )
		return 0.0;
	g = (aBrightness <= k ? aBrightness : 1.0 - (1.0 - k) * exp((k - aBrightness) / (1.0 - k)));

	return (a > 0.0 ? log1p(a * g) / log1p(a) : g);
}

static inline float FastExp(float t)	//	e^t, for t from -80 to 0, within 3 parts in 10⁶
{
	//	2^(n + f), with n a whole number and |f| ≤ 1/2.  Adding 1.5·2²³ rounds to a whole number,
	//	which is then in the low bits.  (Written without branches or calls, so that the compiler
	//	does several pixels at once.)
	float	y = t * 1.44269504f,
			r = y + 12582912.0f,
			f = y - (r - 12582912.0f),
			p = 1.0f + f*(0.693147181f + f*(0.240226507f + f*(0.0555041087f + f*(0.00961812911f + f*0.00133335581f))));
	int32_t	n,
			b;

	memcpy(&n, &r, sizeof(n));
	memcpy(&b, &p, sizeof(b));
	b += (int32_t)((uint32_t) n << 23);
	memcpy(&p, &b, sizeof(p));

	return p;
}

static inline float FastLog(float x)	//	ln x, for x ≥ 1, within 2 parts in 10⁶ of ln 2
{
	int32_t	b,
			e;
	float	m,
			t,
			s;

	memcpy(&b, &x, sizeof(b));
	e = (b >> 23) - 127;
	b = (b & 0x007FFFFF) | 0x3F800000;
	memcpy(&m, &b, sizeof(m));
	t = (m - 1.0f) / (m + 1.0f);
	s = t * t;

	return (float) e * 0.693147181f
		 + 2.0f * t * (1.0f + s*(0.333333333f + s*(0.2f + s*(0.142857143f + s*0.111111111f))));
}

static inline float Tone(	//	SyntheticTone(), for a brightness of 0 or more
	float	aBrightness,
	float	aKnee,
	float	a,				//	0 for no stretch
	float	aScale)			//	1/ln(1 + a)
{
	float	t = (aKnee - aBrightness) / (1.0f - aKnee),
			g;

	t = (t < 0.0f ? t : 0.0f);
	t = (t > -80.0f ? t : -80.0f);
	t = 1.0f - (1.0f - aKnee) * FastExp(t);
	g = (aBrightness > aKnee ? t : aBrightness);

	return (a > 0.0f ? aScale * FastLog(1.0f + a * g) : g);
}

static double SmoothStep(double x, double aStart, double anEnd)	//	0 before aStart, 1 from anEnd on
{
	double	t = (x - aStart) / (anEnd - aStart);

	if ( ! (t > 0.0) )
		return 0.0;
	if (t >= 1.0)
		return 1.0;
	return t * t * (3.0 - 2.0 * t);
}

static void AddTerm(
	DrawnGalaxy		*aDrawnGalaxy,
	unsigned int	aPart,
	double			x,
	double			y,
	double			aShare,			//	of the part's light
	const double	aCovariance[3],	//	xx, xy, yy, in square pixels
	double			aThreshold)		//	the least brightness worth drawing
{
	DrawnTerm	*theTerm = &aDrawnGalaxy->itsTerms[aDrawnGalaxy->itsNumTerms];
	double		theDeterminant	= aCovariance[0] * aCovariance[2] - aCovariance[1] * aCovariance[1],
				thePeak			= aShare / (2.0 * PI * sqrt(theDeterminant)),
				theDepth		= log(thePeak * aDrawnGalaxy->itsLargestLight[aPart] / aThreshold);

	if ( ! (theDepth > 0.0) )
		return;
	theTerm->itsPart		= aPart;
	theTerm->itsX			= x;
	theTerm->itsY			= y;
	theTerm->itsPeak		= thePeak;
	theTerm->itsSlope		= aCovariance[1] / aCovariance[2];
	theTerm->itsFalloff		= 0.5 * aCovariance[2] / theDeterminant;
	theTerm->itsRowFalloff	= 0.5 / aCovariance[2];
	theTerm->itsDepth		= theDepth;
	theTerm->itsHalfHeight	= sqrt(2.0 * theDepth * aCovariance[2]);
	aDrawnGalaxy->itsNumTerms++;
}

static void AddProfile(
	DrawnGalaxy			*aDrawnGalaxy,
	unsigned int		aPart,
	double				x,
	double				y,
	const ProfileTerm	*someTerms,		//	from the smallest to the largest
	unsigned int		aNumTerms,
	const double		aShape[3],		//	the covariance of a term of variance 1:  xx, xy, yy
	double				aBlur,			//	sigma, in pixels
	double				aThreshold)
{
	double			theSpan,			//	the largest eigenvalue of aShape
					theShare,
					theVariance,
					theFirstVariance,
					theCovariance[3];
	unsigned int	i,
					j;

	theSpan = 0.5 * (aShape[0] + aShape[2]) + sqrt(0.25 * (aShape[0] - aShape[2]) * (aShape[0] - aShape[2]) + aShape[1] * aShape[1]);

	for (i = 0; i < aNumTerms; i = j)
	{
		//	Take this term together with the next ones whose blurred images are nearly as wide.
		theFirstVariance	= someTerms[i].itsVariance;
		theShare			= 0.0;
		theVariance			= 0.0;
		for (	j = i;
				j < aNumTerms
			 && (someTerms[j].itsVariance - theFirstVariance) * theSpan <= TERM_MERGE_TOLERANCE * (theFirstVariance * theSpan + aBlur * aBlur);
				j++)
		{
			theShare	+= someTerms[j].itsShare;
			theVariance	+= someTerms[j].itsShare * someTerms[j].itsVariance;
		}
		theVariance /= theShare;

		theCovariance[0] = theVariance * aShape[0] + aBlur * aBlur;
		theCovariance[1] = theVariance * aShape[1];
		theCovariance[2] = theVariance * aShape[2] + aBlur * aBlur;
		AddTerm(aDrawnGalaxy, aPart, x, y, theShare, theCovariance, aThreshold);
	}
}

static void ShapeOnScreen(
	const SyntheticGalaxy	*aGalaxy,
	double					aRadius,		//	in the galaxy's half-light radii
	double					aThickness,
	double					aShape[3])
{
	const float	(*g)[2] = aGalaxy->itsAxes;
	double		s = aRadius * aRadius,
				t = aThickness * aThickness;

	aShape[0] = s * ((double) g[0][0] * g[0][0] + (double) g[1][0] * g[1][0] + t * g[2][0] * g[2][0]);
	aShape[1] = s * ((double) g[0][0] * g[0][1] + (double) g[1][0] * g[1][1] + t * g[2][0] * g[2][1]);
	aShape[2] = s * ((double) g[0][1] * g[0][1] + (double) g[1][1] * g[1][1] + t * g[2][1] * g[2][1]);
}

static void PrepareGalaxy(
	const SyntheticGalaxy	*aGalaxy,
	double					aBlur,
	double					aThreshold,
	DrawnGalaxy				*aDrawnGalaxy,
	ArmsTable				*anArmsTable)	//	filled if the galaxy shows its arms
{
	const GalaxyShape	*theShape	= &gShapes[aGalaxy->itsClass];
	const float			(*g)[2]		= aGalaxy->itsAxes;
	double				theCovariance[3],
						theInPlane[3],
						theSize,		//	the half-light radius along the disk's longest line on the screen, in pixels
						theTilt,		//	the disk's shortest over its longest
						theShare,
						theDeterminant,
						t,
						s;
	unsigned int		i,
						j,
						k;
	uint64_t			theState;

	aDrawnGalaxy->itsNumTerms	= 0;
	aDrawnGalaxy->itsArmsFlag	= false;
	memset(aDrawnGalaxy->itsLight, 0, sizeof(aDrawnGalaxy->itsLight));
	for (i = 0; i < SYNTHETIC_NUM_BANDS; i++)
	{
		aDrawnGalaxy->itsLight[PART_SPHEROID][i]	= aGalaxy->itsLight[0][i];
		aDrawnGalaxy->itsLight[PART_DISK][i]		= aGalaxy->itsLight[1][i];
	}

	//	How large is it, and how far tilted?
	ShapeOnScreen(aGalaxy, 1.0, 0.0, theInPlane);
	t		= 0.5 * (theInPlane[0] + theInPlane[2]);
	s		= sqrt(0.25 * (theInPlane[0] - theInPlane[2]) * (theInPlane[0] - theInPlane[2]) + theInPlane[1] * theInPlane[1]);
	theSize	= sqrt(t + s);
	theTilt	= (theSize > 0.0 ? sqrt(fmax(0.0, t - s)) / theSize : 0.0);

	//	Clumps of young stars, a little bluer than the disk, in irregular galaxies and in late spirals
	theState = Scramble(aGalaxy->itsIdentity ^ 0x5D1CE5A11B0B5E55ull);
	theShare = 0.0;
	if (aGalaxy->itsClass == SyntheticClassIrregular || aGalaxy->itsClass == SyntheticClassLateSpiral)
	{
		static const double	theClumpColor[SYNTHETIC_NUM_BANDS] = { 0.85, 1.0, 1.2 };

		theShare = (aGalaxy->itsClass == SyntheticClassIrregular ? IRREGULAR_CLUMPS_SHARE : SPIRAL_CLUMPS_SHARE) * SmoothStep(theSize, CLUMPS_FROM, CLUMPS_FULL);
		for (i = 0; i < SYNTHETIC_NUM_BANDS; i++)
		{
			aDrawnGalaxy->itsLight[PART_CLUMPS][i]	 = theShare * theClumpColor[i] * aGalaxy->itsLight[1][i];
			aDrawnGalaxy->itsLight[PART_DISK][i]	-= aDrawnGalaxy->itsLight[PART_CLUMPS][i];
		}
	}

	for (i = 0; i < NUM_GALAXY_PARTS; i++)
		aDrawnGalaxy->itsLargestLight[i] = fmaxf(aDrawnGalaxy->itsLight[i][0], fmaxf(aDrawnGalaxy->itsLight[i][1], aDrawnGalaxy->itsLight[i][2]));

	//	The spheroid, or the bulge
	if (theShape->itsBulgeShare > 0.0)
	{
		ShapeOnScreen(aGalaxy, theShape->itsBulgeRadius,
						(aGalaxy->itsClass == SyntheticClassSpheroid ? aGalaxy->itsThickness : BULGE_THICKNESS), theCovariance);
		AddProfile(aDrawnGalaxy, PART_SPHEROID, aGalaxy->itsX, aGalaxy->itsY, gDeVaucouleurs, NUM_DE_VAUCOULEURS_TERMS, theCovariance, aBlur, aThreshold);
	}

	//	The disk
	if (theShape->itsBulgeShare < 1.0)
	{
		ShapeOnScreen(aGalaxy, theShape->itsDiskRadius, DISK_THICKNESS, theCovariance);
		AddProfile(aDrawnGalaxy, PART_DISK, aGalaxy->itsX, aGalaxy->itsY, gExponential, NUM_EXPONENTIAL_TERMS, theCovariance, aBlur, aThreshold);
	}

	//	The clumps lie in the disk at random, as its light does:  within r of the center
	//	lies the share 1 - (1 + b r) exp(-b r).
	if (theShare > 0.0)
	{
		ShapeOnScreen(aGalaxy, CLUMP_SIZE, DISK_THICKNESS, theCovariance);
		theCovariance[0] += aBlur * aBlur;
		theCovariance[2] += aBlur * aBlur;
		for (k = 0; k < NUM_CLUMPS; k++)
		{
			double	r	= - log((1.0 - NextFraction(&theState)) * (1.0 - NextFraction(&theState))) / 1.6783469900166605,
					phi	= 2.0 * PI * NextFraction(&theState),
					u	= fmin(r, CLUMPS_REACH) * cos(phi),
					v	= fmin(r, CLUMPS_REACH) * sin(phi);

			AddTerm(aDrawnGalaxy, PART_CLUMPS, aGalaxy->itsX + u * g[0][0] + v * g[1][0], aGalaxy->itsY + u * g[0][1] + v * g[1][1],
					1.0 / NUM_CLUMPS, theCovariance, aThreshold);
		}
	}

	//	A spiral's arms
	if (aGalaxy->itsClass == SyntheticClassEarlySpiral || aGalaxy->itsClass == SyntheticClassLateSpiral)
	{
		double	theStrength	= SmoothStep(theSize, ARMS_FROM, ARMS_FULL) * SmoothStep(theTilt, 0.15, 0.4),
				thePitch,
				theTurn,
				thePhase,
				theWobble,
				theWobblePhase,
				thePatchTurn,
				thePatchPhase;
		static const double	theArmColor[SYNTHETIC_NUM_BANDS] = { 0.7, 0.85, 1.0 };	//	the young stars in the arms are blue

		theDeterminant = (double) g[0][0] * g[1][1] - (double) g[0][1] * g[1][0];
		if (theStrength > 0.0 && theDeterminant != 0.0)
		{
			t = NextFraction(&theState);
			aDrawnGalaxy->itsNumArms = (t < 0.7 ? 2 : (t < 0.85 ? 3 : 4));
			if (aGalaxy->itsClass == SyntheticClassEarlySpiral)
			{
				thePitch	 = (11.0 + 10.0 * NextFraction(&theState)) * PI / 180.0;
				theStrength	*= 0.35;
			}
			else
			{
				thePitch	 = (16.0 + 16.0 * NextFraction(&theState)) * PI / 180.0;
				theStrength	*= 0.75;
			}
			thePhase	= 2.0 * PI * NextFraction(&theState);
			theTurn		= aDrawnGalaxy->itsNumArms / tan(thePitch);
			theWobble		= 2.0 + 3.0 * NextFraction(&theState);
			theWobblePhase	= 2.0 * PI * NextFraction(&theState);
			thePatchTurn	= 1.0 + 3.0 * NextFraction(&theState);
			thePatchPhase	= 2.0 * PI * NextFraction(&theState);
			if (NextFraction(&theState) < 0.5)
				theTurn = -theTurn;
			else
				thePatchTurn = -thePatchTurn;	//	against the arms' turn, so that each arm fades in and out
			for (i = 0; i < SYNTHETIC_NUM_BANDS; i++)
				aDrawnGalaxy->itsArmStrength[i] = theStrength * theArmColor[i];
			//	(x, y) = u·axis₀ + v·axis₁
			aDrawnGalaxy->itsInverseAxes[0][0] =  g[1][1] / theDeterminant;
			aDrawnGalaxy->itsInverseAxes[0][1] = -g[1][0] / theDeterminant;
			aDrawnGalaxy->itsInverseAxes[1][0] = -g[0][1] / theDeterminant;
			aDrawnGalaxy->itsInverseAxes[1][1] =  g[0][0] / theDeterminant;
			aDrawnGalaxy->itsArmsFlag = true;

			for (j = 0; j < ARMS_TABLE_SIZE; j++)
			{
				//	the middle of the step, in the way that DrawBand() finds the step from the bits of r²
				s = ARMS_MIN_SQUARE * ldexp(1.0 + ((j % ARMS_STEPS_PER_OCTAVE) + 0.5) / ARMS_STEPS_PER_OCTAVE, (int)(j / ARMS_STEPS_PER_OCTAVE));
				double	theLog		= 0.5 * log(s),		//	ln r
						theInverse	= 1.0 / sqrt(s),
						theScale	= pow(theInverse, aDrawnGalaxy->itsNumArms);

				t = thePhase + theTurn * theLog + ARMS_WOBBLE * sin(theWobble * theLog + theWobblePhase);
				anArmsTable->itsCosine[j]	= cos(t) * theScale;
				anArmsTable->itsSine[j]		= sin(t) * theScale;
				t = thePatchPhase + thePatchTurn * theLog;
				anArmsTable->itsPatchCosine[j]	= ARMS_PATCHINESS * cos(t) * theInverse;
				anArmsTable->itsPatchSine[j]	= ARMS_PATCHINESS * sin(t) * theInverse;
				anArmsTable->itsStrength[j]	= SmoothStep(sqrt(s), 0.2, 0.9) * (1.0 - SmoothStep(sqrt(s), 3.0, 5.0));
			}
		}
	}
}

static void ShapeArms(
	const DrawnGalaxy	*aDrawnGalaxy,
	const ArmsTable		*anArmsTable,
	float				dx,			//	of the first pixel, from the galaxy's center
	float				dy,
	unsigned int		aNumPixels,
	float				*someFactors)	//	output:  the arms' relative strength, 0 on average around each circle in the disk
{
	const float		(*m)[2] = aDrawnGalaxy->itsInverseAxes;
	unsigned int	i,
					k,
					a;
	float			u,
					v,
					s,
					re,
					im,
					t,
					c;
	int32_t			b;
	static const int32_t	theFirst = 0x3C800000 >> 16;	//	the bits of ARMS_MIN_SQUARE, to 7 places after the point

	for (i = 0; i < aNumPixels; i++)
	{
		u = m[0][0] * (dx + i) + m[0][1] * dy;
		v = m[1][0] * (dx + i) + m[1][1] * dy;
		s = u * u + v * v;
		memcpy(&b, &s, sizeof(b));
		b = (b >> 16) - theFirst;
		if (b < 0 || b >= ARMS_TABLE_SIZE)
		{
			someFactors[i] = 0.0f;
			continue;
		}
		k	= (unsigned int) b;
		re	= u;
		im	= v;
		for (a = 1; a < aDrawnGalaxy->itsNumArms; a++)
		{
			t	= re * u - im * v;
			im	= re * v + im * u;
			re	= t;
		}
		c = anArmsTable->itsCosine[k] * re + anArmsTable->itsSine[k] * im;	//	the cosine of the angle from an arm's crest
		t = anArmsTable->itsPatchCosine[k] * u + anArmsTable->itsPatchSine[k] * v;	//	once around the circle, so that the product's average is still 0
		someFactors[i] = anArmsTable->itsStrength[k] * (c + (float) ARMS_SHARPNESS * (2.0f * c * c - 1.0f)) * (1.0f + t);
	}
}

static void DrawBand(
	const SyntheticGalaxy	*someGalaxies,
	const unsigned int		*someIndices,	//	the galaxies that may reach into the band, in order
	unsigned int			aNumIndices,
	unsigned int			aWidth,
	unsigned int			aFirstRow,
	unsigned int			aNumRows,
	double					aBlur,
	double					aThreshold,
	float					*aLight[SYNTHETIC_NUM_BANDS],	//	output, aWidth × aNumRows each, 0 at first
	float					*someRows[NUM_GALAXY_PARTS + 1],	//	workspace, aWidth each
	ArmsTable				*anArmsTable)					//	workspace
{
	DrawnGalaxy		theGalaxy;
	unsigned int	i,
					k,
					p,
					b;
	int				y,
					x,
					theFirstRow,
					theLastRow,
					theStart[MAX_DRAWN_TERMS],
					theStop[MAX_DRAWN_TERMS],
					theLeft,
					theRight;
	float			theTop,
					theBottom,
					dy,
					t,
					theHalfWidth,
					theCenter,
					thePeak,
					theFalloff;
	bool			thePartFlags[NUM_GALAXY_PARTS];

	for (i = 0; i < aNumIndices; i++)
	{
		PrepareGalaxy(&someGalaxies[someIndices[i]], aBlur, aThreshold, &theGalaxy, anArmsTable);
		if (theGalaxy.itsNumTerms == 0)
			continue;

		theTop		=  INFINITY;
		theBottom	= -INFINITY;
		for (k = 0; k < theGalaxy.itsNumTerms; k++)
		{
			theTop		= fminf(theTop,		theGalaxy.itsTerms[k].itsY - theGalaxy.itsTerms[k].itsHalfHeight);
			theBottom	= fmaxf(theBottom,	theGalaxy.itsTerms[k].itsY + theGalaxy.itsTerms[k].itsHalfHeight);
		}
		theFirstRow	= (int) fmaxf(ceilf(theTop - 0.5f), (float) aFirstRow);
		theLastRow	= (int) fminf(floorf(theBottom - 0.5f), (float)(aFirstRow + aNumRows - 1));

		for (y = theFirstRow; y <= theLastRow; y++)
		{
			//	Which pixels does each term reach in this row?
			theLeft		= (int) aWidth;
			theRight	= 0;
			thePartFlags[0] = thePartFlags[1] = thePartFlags[2] = false;
			for (k = 0; k < theGalaxy.itsNumTerms; k++)
			{
				const DrawnTerm	*theTerm = &theGalaxy.itsTerms[k];

				dy	= (y + 0.5f) - theTerm->itsY;
				t	= theTerm->itsDepth - dy * dy * theTerm->itsRowFalloff;
				theStart[k]	= 0;
				theStop[k]	= 0;
				if (t > 0.0f)
				{
					theHalfWidth	= sqrtf(t / theTerm->itsFalloff);
					theCenter		= theTerm->itsX + theTerm->itsSlope * dy - 0.5f;
					theStart[k]		= (int) fmaxf(0.0f, fminf(ceilf (theCenter - theHalfWidth), (float) aWidth));
					theStop[k]		= (int) fmaxf(0.0f, fminf(floorf(theCenter + theHalfWidth) + 1.0f, (float) aWidth));
					if (theStop[k] > theStart[k])
					{
						thePartFlags[theTerm->itsPart] = true;
						if (theLeft  > theStart[k])
							theLeft  = theStart[k];
						if (theRight < theStop[k])
							theRight = theStop[k];
					}
				}
			}
			if (theRight <= theLeft)
				continue;

			//	Add up the terms of each part.
			for (p = 0; p < NUM_GALAXY_PARTS; p++)
				if (thePartFlags[p])
					memset(&someRows[p][theLeft], 0, (theRight - theLeft) * sizeof(float));
			for (k = 0; k < theGalaxy.itsNumTerms; k++)
			{
				const DrawnTerm	*theTerm = &theGalaxy.itsTerms[k];
				float			*theRow;

				if (theStop[k] <= theStart[k])
					continue;
				dy			= (y + 0.5f) - theTerm->itsY;
				theCenter	= theTerm->itsX + theTerm->itsSlope * dy - 0.5f;
				thePeak		= theTerm->itsPeak * FastExp(- dy * dy * theTerm->itsRowFalloff);
				theFalloff	= theTerm->itsFalloff;
				theRow		= someRows[theTerm->itsPart];
				for (x = theStart[k]; x < theStop[k]; x++)
				{
					float	dx = (float) x - theCenter;

					theRow[x] += thePeak * FastExp(- dx * dx * theFalloff);
				}
			}

			//	Give each part its color.
			for (p = 0; p < NUM_GALAXY_PARTS; p++)
			{
				if ( ! thePartFlags[p] )
					continue;
				if (p == PART_DISK && theGalaxy.itsArmsFlag)
					ShapeArms(&theGalaxy, anArmsTable, (theLeft + 0.5f) - someGalaxies[someIndices[i]].itsX, (y + 0.5f) - someGalaxies[someIndices[i]].itsY,
								(unsigned int)(theRight - theLeft), &someRows[NUM_GALAXY_PARTS][theLeft]);
				for (b = 0; b < SYNTHETIC_NUM_BANDS; b++)
				{
					float			*theLightRow	= &aLight[b][(size_t)(y - (int) aFirstRow) * aWidth];
					const float		*theRow			= someRows[p],
									*theArms		= someRows[NUM_GALAXY_PARTS];
					float			theColor		= theGalaxy.itsLight[p][b],
									theStrength		= theGalaxy.itsArmStrength[b];

					if (p == PART_DISK && theGalaxy.itsArmsFlag)
						for (x = theLeft; x < theRight; x++)
							theLightRow[x] += theColor * theRow[x] * (1.0f + theStrength * theArms[x]);
					else
						for (x = theLeft; x < theRight; x++)
							theLightRow[x] += theColor * theRow[x];
				}
			}
		}
	}
}

//	A pixel of the sky whose brightness is normally distributed, with the mean t and the scatter 1, but for what
//	falls below black, which is cut off.  With P the normal distribution and p its density, it
//	has the mean t P(t) + p(t) and the mean square (t² + 1) P(t) + t p(t).
static double CutMean(double t)
{
	return t * 0.5 * erfc(-t / sqrt(2.0)) + exp(-0.5 * t * t) / sqrt(2.0 * PI);
}

static double CutScatter(double t)
{
	double	P = 0.5 * erfc(-t / sqrt(2.0)),
			p = exp(-0.5 * t * t) / sqrt(2.0 * PI),
			m = t * P + p;

	return sqrt(fmax(0.0, (t * t + 1.0) * P + t * p - m * m));
}

static double UncutMean(	//	the t for which CutScatter(t) / CutMean(t) = aRatio
	double	aRatio)
{
	double			theLow	= -3.0,
					theHigh	= 8.0,
					t;
	unsigned int	i;

	if (aRatio * theHigh <= 1.0)	//	black is too far below to matter
		return 1.0 / aRatio;
	for (i = 0; i < 40; i++)
	{
		t = 0.5 * (theLow + theHigh);
		if (CutScatter(t) > aRatio * CutMean(t))
			theLow	= t;	//	the scatter is too large next to the mean
		else
			theHigh	= t;
	}

	return 0.5 * (theLow + theHigh);
}

static void PrepareSky(
	ModelData		*md,
	double			aPixelSize,		//	in arcseconds
	SyntheticSky	*aSky)
{
	//	The sky of the published picture, as pixels of another size see it, with another exposure and
	//	another Brightness, both of which make the sky's light brighter just as they do the galaxies'.
	//
	//	There a pixel that holds the light L of galaxies shows max(L + l + s n, 0), where n is normally distributed.
	//	l and s follow from the measured mean and scatter where there are no galaxies.  (In blue l is less
	//	than 0:  black was set above the middle of the blue sky.)  A larger pixel shows the average of
	//	several of those, so its mean is the same and it scatters less.  Cut off at black by itself, it needs
	//	another l and s for that, and they depend on L.  A smaller pixel shows no more grain than
	//	the picture's own.
	double			thePixels		= fmax(1.0, aPixelSize / SKY_PIXEL_SIZE),	//	along a side of one of ours
					theAveraging	= sqrt(1.0 + SKY_NEIGHBORS * (1.0 - 1.0 / thePixels)) / thePixels,
					theExposure		= md->itsBrightness * pow(10.0, 0.4 * (md->itsSynthetic.itsExposure - DEFAULT_SYNTHETIC_EXPOSURE)),
					theMean,
					theScatter,
					theStart,		//	l/s
					theStep,		//	of L/s
					s,
					t,
					u;
	unsigned int	b,
					c,
					i;
	uint64_t		theBits;

	aSky->itsFlag		= md->itsSynthetic.itsSkyFlag;
	aSky->itsGrayFlag	= (md->itsRedshiftColoring != RedshiftColoringNone);	//	there the colors have another meaning
	for (b = 0; b < SYNTHETIC_NUM_BANDS; b++)
	{
		theMean		= gSkyLevel[b];
		theScatter	= gSkyGrain[b];
		if (aSky->itsGrayFlag)
		{
			theMean = theScatter = 0.0;
			for (c = 0; c < SYNTHETIC_NUM_BANDS; c++)
			{
				theMean		+= gSkyLevel[c] / SYNTHETIC_NUM_BANDS;
				theScatter	+= gSkyGrain[c] / SYNTHETIC_NUM_BANDS;
			}
		}
		theStart	= UncutMean(theScatter / theMean);
		s			= theExposure * theMean / CutMean(theStart);
		theStep		= fmax(1.0, SKY_TABLE_REACH - theStart) / SKY_TABLE_SIZE;
		aSky->itsStepsPerLight[b] = 1.0 / (s * theStep);
		for (i = 0; i <= SKY_TABLE_SIZE; i++)
		{
			t = theStart + i * theStep;
			u = (theAveraging < 1.0 ? UncutMean(theAveraging * CutScatter(t) / CutMean(t)) : t);
			aSky->itsGrain[b][i] = s * CutMean(t) / CutMean(u);
			aSky->itsLevel[b][i] = u * aSky->itsGrain[b][i] - s * i * theStep;
		}
		aSky->itsGrain[b][SKY_TABLE_SIZE + 1] = aSky->itsGrain[b][SKY_TABLE_SIZE];	//	beyond the table nothing changes
		aSky->itsLevel[b][SKY_TABLE_SIZE + 1] = aSky->itsLevel[b][SKY_TABLE_SIZE];
	}

	//	The same view has the same grain, and another view another.
	aSky->itsSeed = Scramble(md->itsSynthetic.itsFieldNumber);
	for (b = 0; b < 4; b++)
		for (c = 0; c < 4; c++)
		{
			memcpy(&theBits, &md->itsUserBodyPlacement.m[b][c], sizeof(theBits));
			aSky->itsSeed = Scramble(aSky->itsSeed ^ theBits);
		}
	memcpy(&theBits, &md->itsFieldOfView, sizeof(theBits));
	aSky->itsSeed = Scramble(aSky->itsSeed ^ theBits);
}

static void AddSky(
	const SyntheticSky		*aSky,
	const SyntheticModel	*aModel,
	unsigned int			aRow,
	unsigned int			aBand,
	unsigned int			aWidth,
	float					*someLight)	//	input and output
{
	const float		*theLevels	= aSky->itsLevel[aBand],
					*theGrains	= aSky->itsGrain[aBand],
					*theNumbers;
	float			theSteps	= aSky->itsStepsPerLight[aBand],
					s,
					t;
	unsigned int	theFirst,
					theNumber,
					x,
					k;
	uint64_t		thePlace;

	for (theFirst = 0; theFirst < aWidth; theFirst += GRAIN_RUN)
	{
		theNumber	= (aWidth - theFirst < GRAIN_RUN ? aWidth - theFirst : GRAIN_RUN);
		thePlace	= ((uint64_t) aRow << 32) | ((uint64_t)(theFirst / GRAIN_RUN) << 2) | (aSky->itsGrayFlag ? 0 : aBand);
		theNumbers	= &aModel->itsGrainTable[Scramble(aSky->itsSeed ^ Scramble(thePlace)) % (GRAIN_TABLE_SIZE - GRAIN_RUN)];
		for (x = 0; x < theNumber; x++)
		{
			t = someLight[theFirst + x];
			s = t * theSteps;
			s = (s < (float) SKY_TABLE_SIZE ? s : (float) SKY_TABLE_SIZE);
			k = (unsigned int) s;
			s -= (float) k;
			t += theLevels[k] + s * (theLevels[k + 1] - theLevels[k])
			   + (theGrains[k] + s * (theGrains[k + 1] - theGrains[k])) * theNumbers[x];
			someLight[theFirst + x] = (t > 0.0f ? t : 0.0f);
		}
	}
}

static void WriteRow(
	const SyntheticModel	*aModel,
	const float				*aRed,
	const float				*aGreen,
	const float				*aBlue,
	unsigned int			aWidth,
	double					aStretch,
	bool					aLightBackground,
	bool					aRedshiftFlag,		//	do the colors tell the redshift?
	bool					aDisplayP3Flag,
	float					*aWorkspace,		//	3 × aWidth
	uint8_t					*someRGBA)			//	output, 4 × aWidth
{
	//	The tone curve (see SyntheticTone()), and the picture's bytes.
	float			a			= (float) StretchConstant(aStretch),
					theScale	= (a > 0.0f ? (float)(1.0 / log1p(a)) : 1.0f),
					*r			= aWorkspace,
					*g			= aWorkspace + aWidth,
					*b			= aWorkspace + 2 * (size_t) aWidth;
	unsigned int	x;

	if ( ! aRedshiftFlag )
	{
		for (x = 0; x < aWidth; x++)
		{
			r[x] = Tone(aRed[x],   (float) gToneKnees[0], a, theScale);
			g[x] = Tone(aGreen[x], (float) gToneKnees[1], a, theScale);
			b[x] = Tone(aBlue[x],  (float) gToneKnees[2], a, theScale);
		}
		if (aLightBackground)
			for (x = 0; x < aWidth; x++)
				r[x] = g[x] = b[x] = 1.0f - (r[x] + g[x] + b[x]) * (1.0f/3.0f);	//	a gray negative
	}
	else
	{
		//	The curve is taken of the strongest color, and the other two keep their proportion to it, so that
		//	the hue still tells the redshift.  The negative has the colors on white.
		float	thePaper = (aLightBackground ? 1.0f : 0.0f);

		for (x = 0; x < aWidth; x++)
		{
			float	theStrongest	= (aRed[x] > aGreen[x] ? aRed[x] : aGreen[x]),
					theTone,
					theFactor,
					theWhite;

			theStrongest	= (theStrongest > aBlue[x] ? theStrongest : aBlue[x]);
			theTone			= Tone(theStrongest, (float) gToneKnees[0], a, theScale);
			theFactor		= theTone / (theStrongest + 1.0e-20f);
			theWhite		= thePaper * (1.0f - theTone);
			r[x] = theWhite + aRed[x]   * theFactor;
			g[x] = theWhite + aGreen[x] * theFactor;
			b[x] = theWhite + aBlue[x]  * theFactor;
		}
	}

	if (aDisplayP3Flag)
	{
		//	The same colors, in the numbers of a Display P3 screen.  (The two color spaces share
		//	their white, so grays stay as they are.)
		const float	*theDecode = aModel->itsDecodeTable;

		for (x = 0; x < aWidth; x++)
		{
			float	lr = theDecode[(unsigned int)(r[x] * (COLOR_DECODE_SIZE - 1) + 0.5f)],
					lg = theDecode[(unsigned int)(g[x] * (COLOR_DECODE_SIZE - 1) + 0.5f)],
					lb = theDecode[(unsigned int)(b[x] * (COLOR_DECODE_SIZE - 1) + 0.5f)];

			someRGBA[4*x + 0] = aModel->itsEncodeTable[(unsigned int)((0.8224619687f * lr + 0.1775380313f * lg                     ) * (COLOR_ENCODE_SIZE - 1) + 0.5f)];
			someRGBA[4*x + 1] = aModel->itsEncodeTable[(unsigned int)((0.0331941989f * lr + 0.9668058011f * lg                     ) * (COLOR_ENCODE_SIZE - 1) + 0.5f)];
			someRGBA[4*x + 2] = aModel->itsEncodeTable[(unsigned int)((0.0170826307f * lr + 0.0723974407f * lg + 0.9105199286f * lb) * (COLOR_ENCODE_SIZE - 1) + 0.5f)];
			someRGBA[4*x + 3] = 255;
		}
	}
	else
	{
		for (x = 0; x < aWidth; x++)
		{
			someRGBA[4*x + 0] = (uint8_t)(r[x] * 255.0f + 0.5f);
			someRGBA[4*x + 1] = (uint8_t)(g[x] * 255.0f + 0.5f);
			someRGBA[4*x + 2] = (uint8_t)(b[x] * 255.0f + 0.5f);
			someRGBA[4*x + 3] = 255;
		}
	}
}

void DrawSyntheticGalaxies(
	ModelData				*md,
	unsigned int			aWidth,
	unsigned int			aHeight,
	const SyntheticGalaxy	*someGalaxies,
	unsigned int			aNumGalaxies,
	bool					aDisplayP3Flag,		//	colors for a Display P3 screen, rather than sRGB
	uint8_t					*someRGBA,			//	output, may be NULL:  the picture, its top row first
	size_t					aBytesPerRow,
	float					*someLight)			//	output, may be NULL:  the light before the tone curve, 3 × aWidth × aHeight
{
	//	If memory fails, the rows it was for stay empty.
	SyntheticModel	*theModel;
	double			thePixelsPerUnit,
					theBlur,
					theThreshold,
					theLight,
					theReach;
	unsigned int	theNumBands,
					*theCounts		= NULL,		//	one more than the bands:  where each band's list begins
					*theIndices		= NULL,
					*theRanges		= NULL,		//	of each galaxy:  the first band that it may reach, and one past the last
					i,
					k,
					theSum,
					theNumber;
	bool			theRedshiftFlag;
	SyntheticSky	theSky;

	theModel	= SyntheticModelFor(md);
	theNumBands	= (aHeight + ROWS_PER_BAND - 1) / ROWS_PER_BAND;
	theCounts	= (unsigned int *) GET_MEMORY((theNumBands + 1) * sizeof(unsigned int));
	if (theModel == NULL || theCounts == NULL)
	{
		if (someRGBA != NULL)
			for (i = 0; i < aHeight; i++)
				memset(someRGBA + i * aBytesPerRow, 0, 4 * (size_t) aWidth);
		if (someLight != NULL)
			memset(someLight, 0, 3 * (size_t) aWidth * aHeight * sizeof(float));
		FREE_MEMORY_SAFELY(theCounts);
		return;
	}

	if (md->itsSynthetic.itsSkyFlag && ! theModel->itsGrainTableReady)
	{
		uint64_t	theState = Scramble(0x5B1C0DE5ull);

		for (i = 0; i < GRAIN_TABLE_SIZE; i++)
			theModel->itsGrainTable[i] = (float) NextGaussian(&theState);
		theModel->itsGrainTableReady = true;
	}

	if (aDisplayP3Flag && ! theModel->itsColorTablesReady)
	{
		for (i = 0; i < COLOR_DECODE_SIZE; i++)
			theModel->itsDecodeTable[i] = GammaDecode((double) i / (COLOR_DECODE_SIZE - 1));
		for (i = 0; i < COLOR_ENCODE_SIZE; i++)
			theModel->itsEncodeTable[i] = (uint8_t)(255.0 * GammaEncode((double) i / (COLOR_ENCODE_SIZE - 1)) + 0.5);
		theModel->itsColorTablesReady = true;
	}

	thePixelsPerUnit	= CharacteristicViewSize(aWidth, aHeight) * FieldOfViewZoomFactor(md->itsFieldOfView);
	theBlur				= BlurInPixels(md, thePixelsPerUnit);
	theThreshold		= DrawingThreshold(md->itsSynthetic.itsStretch);
	PrepareSky(md, ARCSECONDS_PER_RADIAN / thePixelsPerUnit, &theSky);

	//	Which galaxies reach into which bands?
	memset(theCounts, 0, (theNumBands + 1) * sizeof(unsigned int));
	theRanges = (unsigned int *) GET_MEMORY((aNumGalaxies > 0 ? aNumGalaxies : 1) * 2 * sizeof(unsigned int));
	if (theRanges == NULL)
		aNumGalaxies = 0;
	for (i = 0; i < aNumGalaxies; i++)
	{
		const SyntheticGalaxy	*g = &someGalaxies[i];

		theLight = 0.0;
		for (k = 0; k < SYNTHETIC_NUM_BANDS; k++)
			theLight = fmax(theLight, (double) g->itsLight[0][k] + g->itsLight[1][k]);
		theReach = GalaxyReach(g->itsClass, sqrt( (double) g->itsAxes[0][1] * g->itsAxes[0][1]
												+ (double) g->itsAxes[1][1] * g->itsAxes[1][1]
												+ (double) g->itsAxes[2][1] * g->itsAxes[2][1]), theLight, theBlur, theThreshold);
		theRanges[2*i + 0] = (unsigned int) fmin(fmax(0.0, (g->itsY - theReach) / ROWS_PER_BAND), theNumBands);
		theRanges[2*i + 1] = (unsigned int) fmin(fmax(0.0, (g->itsY + theReach) / ROWS_PER_BAND + 1.0), theNumBands);
		if (theReach == 0.0)
			theRanges[2*i + 1] = theRanges[2*i + 0];	//	too faint to draw
		for (k = theRanges[2*i + 0]; k < theRanges[2*i + 1]; k++)
			theCounts[k]++;
	}
	theSum = 0;
	for (k = 0; k <= theNumBands; k++)
	{
		theNumber		= theCounts[k];
		theCounts[k]	= theSum;
		theSum		   += theNumber;
	}
	theIndices = (unsigned int *) GET_MEMORY((theSum > 0 ? theSum : 1) * sizeof(unsigned int));
	if (theIndices != NULL)
	{
		for (i = 0; i < aNumGalaxies; i++)
			for (k = theRanges[2*i + 0]; k < theRanges[2*i + 1]; k++)
				theIndices[theCounts[k]++] = i;
		//	each entry has moved on to where the next band's list begins
		for (k = theNumBands; k > 0; k--)
			theCounts[k] = theCounts[k - 1];
		theCounts[0] = 0;
	}
	else
		memset(theCounts, 0, (theNumBands + 1) * sizeof(unsigned int));

	//	Draw the bands.
	theRedshiftFlag = (md->itsRedshiftColoring != RedshiftColoringNone);
	{
		const unsigned int	*theListStarts	= theCounts,
							*theLists		= theIndices;
		bool				theLightBackground	= md->itsLightBackgroundFlag;
		double				theStretch			= md->itsSynthetic.itsStretch;
		const SyntheticModel	*theModelToRead	= theModel;

		dispatch_apply(theNumBands, DISPATCH_APPLY_AUTO, ^(size_t aBand)
		{
			unsigned int	theFirstRow	= (unsigned int) aBand * ROWS_PER_BAND,
							theNumRows	= (theFirstRow + ROWS_PER_BAND <= aHeight ? ROWS_PER_BAND : aHeight - theFirstRow),
							y,
							c;
			size_t			thePlaneSize	= (size_t) aWidth * theNumRows;
			float			*theMemory,
							*theLight[SYNTHETIC_NUM_BANDS],
							*theRows[NUM_GALAXY_PARTS + 1];

			//	three planes of light, four rows for the parts of a galaxy (three do for WriteRow()), and a table
			theMemory = (float *) GET_MEMORY((SYNTHETIC_NUM_BANDS * thePlaneSize + (NUM_GALAXY_PARTS + 1) * (size_t) aWidth) * sizeof(float) + sizeof(ArmsTable));
			if (theMemory == NULL)
			{
				if (someRGBA != NULL)
					for (y = 0; y < theNumRows; y++)
						memset(someRGBA + (theFirstRow + y) * aBytesPerRow, 0, 4 * (size_t) aWidth);
				if (someLight != NULL)
					memset(someLight + 3 * (size_t) aWidth * theFirstRow, 0, 3 * thePlaneSize * sizeof(float));
				return;
			}
			memset(theMemory, 0, SYNTHETIC_NUM_BANDS * thePlaneSize * sizeof(float));
			for (c = 0; c < SYNTHETIC_NUM_BANDS; c++)
				theLight[c] = theMemory + c * thePlaneSize;
			for (c = 0; c < NUM_GALAXY_PARTS + 1; c++)
				theRows[c] = theMemory + SYNTHETIC_NUM_BANDS * thePlaneSize + c * (size_t) aWidth;

			DrawBand(someGalaxies, theLists + theListStarts[aBand], theListStarts[aBand + 1] - theListStarts[aBand],
						aWidth, theFirstRow, theNumRows, theBlur, theThreshold, theLight, theRows,
						(ArmsTable *)(theMemory + SYNTHETIC_NUM_BANDS * thePlaneSize + (NUM_GALAXY_PARTS + 1) * (size_t) aWidth));

			for (y = 0; y < theNumRows; y++)
			{
				float	*theRed		= theLight[0] + (size_t) y * aWidth,
						*theGreen	= theLight[1] + (size_t) y * aWidth,
						*theBlue	= theLight[2] + (size_t) y * aWidth;

				if (someLight != NULL)
				{
					float			*theOutput = someLight + 3 * (size_t) aWidth * (theFirstRow + y);
					unsigned int	x;

					for (x = 0; x < aWidth; x++)
					{
						theOutput[3*x + 0] = theRed[x];
						theOutput[3*x + 1] = theGreen[x];
						theOutput[3*x + 2] = theBlue[x];
					}
				}
				if (someRGBA != NULL && theSky.itsFlag)
					for (c = 0; c < SYNTHETIC_NUM_BANDS; c++)
						AddSky(&theSky, theModelToRead, theFirstRow + y, c, aWidth, theLight[c] + (size_t) y * aWidth);
				if (someRGBA != NULL)
					WriteRow(theModelToRead, theRed, theGreen, theBlue, aWidth, theStretch, theLightBackground, theRedshiftFlag, aDisplayP3Flag,
								theRows[0], someRGBA + (theFirstRow + y) * aBytesPerRow);
			}
			FREE_MEMORY(theMemory);
		});
	}

	FREE_MEMORY_SAFELY(theRanges);
	FREE_MEMORY_SAFELY(theIndices);
	FREE_MEMORY_SAFELY(theCounts);
}


#pragma mark -
#pragma mark Keeping up with a view that changes

//	The sizes of the pictures (see SyntheticPacer).  The last column is about how long each takes
//	to make, next to the whole picture:  as measured in views from 90° down to 0.05° on one core of a
//	Linux computer, at 2880 × 1800 pixels and a frame budget of 100,000.  It only sets where the pacer begins.
static const struct
{
	unsigned int	itsPixelDivisor,	//	so many of the view's pixels make one of the picture's, along each side
					itsBudgetDivisor;	//	the frame budget's share
	double			itsTimeShare;
} gSyntheticLevels[NUM_SYNTHETIC_LEVELS] =
{
	{1,  1, 1.00},
	{2,  2, 0.45},
	{2,  4, 0.30},
	{2,  8, 0.22},
	{4, 16, 0.12},
	{4, 64, 0.08}
};
#define MIN_LEVEL_BUDGET			2000		//	but every level may show so many, if the frame budget allows them
#define NUM_QUICK_PICTURES			30			//	in a row, before the pictures of a moving view become larger

void SyntheticPictureSize(
	unsigned int	aWidth,			//	the view's, in pixels
	unsigned int	aHeight,
	unsigned int	aLevel,
	unsigned int	*aPictureWidth,	//	output
	unsigned int	*aPictureHeight)
{
	unsigned int	theDivisor = gSyntheticLevels[aLevel < NUM_SYNTHETIC_LEVELS ? aLevel : 0].itsPixelDivisor;

	*aPictureWidth	= (aWidth  + theDivisor - 1) / theDivisor;
	*aPictureHeight	= (aHeight + theDivisor - 1) / theDivisor;
}

ErrorText MakeSyntheticPicture(
	ModelData		*md,
	unsigned int	aWidth,			//	the view's, in pixels
	unsigned int	aHeight,
	unsigned int	aLevel,			//	0 for the whole picture, or a smaller one of the same view (see SyntheticPictureSize())
	bool			aDisplayP3Flag,
	uint8_t			*someRGBA,		//	output, 4 bytes a pixel, the top row first
	size_t			aBytesPerRow)
{
	//	The picture that a view of aWidth × aHeight pixels shows, and what the legend and the panel say of it.
	ErrorText		theError;
	SyntheticGalaxy	*theGalaxies	= NULL;
	unsigned int	theNumGalaxies	= 0,
					theBudget		= md->itsDenseBudget,
					theWidth,
					theHeight;

	if (aLevel >= NUM_SYNTHETIC_LEVELS)
		aLevel = 0;
	if (theBudget > MAX_SYNTHETIC_GALAXIES)
		theBudget = MAX_SYNTHETIC_GALAXIES;	//	the whole picture's own limit (see MakeGalaxies())
	if (theBudget > MIN_LEVEL_BUDGET)
	{
		theBudget /= gSyntheticLevels[aLevel].itsBudgetDivisor;
		if (theBudget < MIN_LEVEL_BUDGET)
			theBudget = MIN_LEVEL_BUDGET;
	}
	SyntheticPictureSize(aWidth, aHeight, aLevel, &theWidth, &theHeight);

	theError = MakeGalaxies(md, theWidth, theHeight, theBudget, &theGalaxies, &theNumGalaxies, &md->itsSyntheticReport);
	DrawSyntheticGalaxies(md, theWidth, theHeight, theGalaxies, theNumGalaxies, aDisplayP3Flag, someRGBA, aBytesPerRow, NULL);
	FreeSyntheticGalaxies(&theGalaxies);

	return theError;
}

void GetSyntheticPictureKey(
	ModelData			*md,
	unsigned int		aWidth,			//	of the view, in pixels
	unsigned int		aHeight,
	bool				aDisplayP3Flag,
	SyntheticPictureKey	*aKey)			//	output
{
	//	Everything in the model that MakeSyntheticPicture() reads.
	//	Whatever it comes to read in the future must be added here.
	Vector			theHalfspaces[MAX_SYNTHETIC_FACES];
	unsigned int	theNumFaces,
					i,
					j;
	uint64_t		theBits;

	memset(aKey, 0, sizeof(*aKey));
	memcpy(&aKey->itsSettings, &md->itsSynthetic, sizeof(aKey->itsSettings));
	if (aKey->itsSettings.itsRadiusChoice != SyntheticRadiusCustom)
		aKey->itsSettings.itsCustomRadius = DEFAULT_SYNTHETIC_CUSTOM_RADIUS;	//	not in use
	aKey->itsPlacement			= md->itsUserBodyPlacement;
	aKey->itsFieldOfView		= md->itsFieldOfView;
	aKey->itsBrightness			= md->itsBrightness;
	aKey->itsRedshiftColoring	= md->itsRedshiftColoring;
	if (md->itsRedshiftColoring != RedshiftColoringNone)
	{
		aKey->itsRedshiftRange		= md->itsRedshiftRange;
		aKey->itsBlackBeyondRange	= md->itsBlackBeyondRange;
	}
	aKey->itsWidth				= aWidth;
	aKey->itsHeight				= aHeight;
	aKey->itsBudget				= md->itsDenseBudget;
	aKey->itsMetricLaw			= (EffectiveDistanceLaw(md) == DistanceLawDeSitterMetric);
	aKey->itsLightBackground	= md->itsLightBackgroundFlag;
	aKey->itsDisplayP3			= aDisplayP3Flag;

	//	The tile.  (Its address wouldn't do:  another space's tile may get the same one.)
	theNumFaces			= GetDirichletDomainFaces(md->itsDirichletDomain, MAX_SYNTHETIC_FACES, theHalfspaces, NULL);
	aKey->itsTileNumber	= Scramble(theNumFaces);
	for (i = 0; i < theNumFaces && i < MAX_SYNTHETIC_FACES; i++)
		for (j = 0; j < 4; j++)
		{
			memcpy(&theBits, &theHalfspaces[i].v[j], sizeof(theBits));
			aKey->itsTileNumber = Scramble(aKey->itsTileNumber ^ theBits);
		}
}

static bool SamePlacement(
	const Matrix	*aPlacement,
	const Matrix	*anotherPlacement)
{
	//	FastGramSchmidt() may change the last bits of a placement that stays where it is, and the sky's
	//	grain would then flicker (see PrepareSky()).  Even in the narrowest view, 0.01° wide, a difference
	//	as small as this is less than a thousandth of a pixel.
	unsigned int	i,
					j;

	if (aPlacement->itsParity != anotherPlacement->itsParity)
		return false;
	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			if ( ! (fabs(aPlacement->m[i][j] - anotherPlacement->m[i][j]) <= 1.0e-11 * (1.0 + fabs(anotherPlacement->m[i][j]))) )
				return false;

	return true;
}

static bool OnlyViewDiffers(
	const SyntheticPictureKey	*aKey,
	const SyntheticPictureKey	*anotherKey)
{
	//	Is everything the same but where the observer is and looks, and how wide and large the view is?
	return memcmp(&aKey->itsSettings, &anotherKey->itsSettings, sizeof(aKey->itsSettings)) == 0
		&& aKey->itsTileNumber			== anotherKey->itsTileNumber
		&& aKey->itsBrightness			== anotherKey->itsBrightness
		&& aKey->itsRedshiftRange		== anotherKey->itsRedshiftRange
		&& aKey->itsRedshiftColoring	== anotherKey->itsRedshiftColoring
		&& aKey->itsBudget				== anotherKey->itsBudget
		&& aKey->itsMetricLaw			== anotherKey->itsMetricLaw
		&& aKey->itsBlackBeyondRange	== anotherKey->itsBlackBeyondRange
		&& aKey->itsLightBackground		== anotherKey->itsLightBackground
		&& aKey->itsDisplayP3			== anotherKey->itsDisplayP3;
}

bool SameSyntheticPicture(
	const SyntheticPictureKey	*aKey,
	const SyntheticPictureKey	*anotherKey)
{
	return OnlyViewDiffers(aKey, anotherKey)
		&& SamePlacement(&aKey->itsPlacement, &anotherKey->itsPlacement)
		&& aKey->itsFieldOfView	== anotherKey->itsFieldOfView
		&& aKey->itsWidth		== anotherKey->itsWidth
		&& aKey->itsHeight		== anotherKey->itsHeight;
}

void ResetSyntheticPacer(
	SyntheticPacer	*aPacer)
{
	//	There is no picture yet.
	memset(aPacer, 0, sizeof(*aPacer));
	aPacer->itsMotionLevel		= 1;
	aPacer->itsNumQuickNeeded	= NUM_QUICK_PICTURES;
}

unsigned int NextSyntheticLevel(
	SyntheticPacer				*aPacer,
	const SyntheticPictureKey	*aKey,			//	of the picture that the view should show now
	double						aTime,			//	in seconds
	bool						*anAgainFlag)	//	output:  Does the view need another picture soon, even if nothing changes?
{
	//	The level of the picture to make now, or SYNTHETIC_KEEP_PICTURE if the latest one will do.
	//	The caller makes it and then calls NoteSyntheticPicture().
	bool	theRestFlag = ! (aTime - aPacer->itsTime < SYNTHETIC_REST_TIME && aTime >= aPacer->itsTime);	//	(a clock may be set back)

	*anAgainFlag = false;

	if (aPacer->itsKeyFlag && SameSyntheticPicture(&aPacer->itsKey, aKey))
	{
		if (aPacer->itsLevel == 0)
			return SYNTHETIC_KEEP_PICTURE;
		if ( ! theRestFlag )
		{
			*anAgainFlag = true;
			return SYNTHETIC_KEEP_PICTURE;
		}
		aPacer->itsMotionFlag = false;
		return 0;
	}

	//	A single new setting gets the whole picture at once.  A slider that keeps moving
	//	brings the next one before the rest time is over.
	aPacer->itsMotionFlag	= aPacer->itsKeyFlag && ! (theRestFlag && ! OnlyViewDiffers(&aPacer->itsKey, aKey));
	aPacer->itsKey			= *aKey;
	aPacer->itsKeyFlag		= true;
	if ( ! aPacer->itsMotionFlag )
		return 0;
	*anAgainFlag = (aPacer->itsMotionLevel > 0);
	return aPacer->itsMotionLevel;
}

void NoteSyntheticPicture(
	SyntheticPacer	*aPacer,
	unsigned int	aLevel,			//	of the picture just made
	double			aStartTime,		//	in seconds
	double			anEndTime)
{
	double			theDuration = anEndTime - aStartTime;
	unsigned int	theLevel;

	aPacer->itsLevel	= aLevel;
	aPacer->itsTime		= anEndTime;

	if (aLevel == 0)
	{
		//	A whole picture tells which level would keep up from here on.
		for (theLevel = 0; theLevel < NUM_SYNTHETIC_LEVELS - 1; theLevel++)
			if (theDuration * gSyntheticLevels[theLevel].itsTimeShare <= SYNTHETIC_GOAL_TIME)
				break;
		aPacer->itsMotionLevel	= theLevel;
		aPacer->itsNumQuick		= 0;
		if ( ! aPacer->itsMotionFlag )
			aPacer->itsNumQuickNeeded = NUM_QUICK_PICTURES;
	}
	else if (theDuration > SYNTHETIC_LIMIT_TIME)
	{
		if (aLevel + 1 < NUM_SYNTHETIC_LEVELS)
			aPacer->itsMotionLevel = aLevel + 1;
		aPacer->itsNumQuick = 0;
	}
	else if (theDuration >= SYNTHETIC_QUICK_TIME)
		aPacer->itsNumQuick = 0;
	else if (++aPacer->itsNumQuick >= aPacer->itsNumQuickNeeded)
	{
		//	Try a larger size.  If that turns out too slow, the next try waits twice as long,
		//	so that the picture doesn't keep changing its look.
		aPacer->itsMotionLevel	= aLevel - 1;
		aPacer->itsNumQuick		= 0;
		if (aPacer->itsNumQuickNeeded < 64 * NUM_QUICK_PICTURES)
			aPacer->itsNumQuickNeeded *= 2;
	}
}
