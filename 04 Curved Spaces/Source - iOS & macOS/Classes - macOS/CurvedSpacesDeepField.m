//	CurvedSpacesDeepField.m
//
//	Added December 2026 (version 6.1, step 9):  the Deep Field window and its downloads
//	(see CurvedSpacesDeepField.h).
//
//	Copyright 2026 by Thomas E. Miller, as part of Curved Spaces Deep Tiling, a modification of
//	Jeff Weeks' Curved Spaces;  GNU General Public License, version 2 or later.

#import "CurvedSpacesDeepField.h"
#import "CurvedSpacesExplained.h"	//	since version 6.3.15:  each control's hover explanation, and the on/off buttons
#import "CurvedSpacesRoundControls.h"	//	since version 6.3.18:  the plain round look
#import "CurvedSpaces-Common.h"		//	MIN_FIELD_OF_VIEW and DEFAULT_FIELD_OF_VIEW
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>	//	the open panel of images opened from files
#import <CommonCrypto/CommonDigest.h>
#include <fcntl.h>					//	open()
#include <unistd.h>					//	pread() and close()


//	The fields, from deep_fields_v61.csv (version 6.1, step 5):  their sizes in pixels, their scales in
//	arcseconds per pixel, their credits and their terms of use.  The images' scales and orientations
//	come from the releases' own figures (see the Read Me), and Roman's deep field's (December 2026)
//	from its file's AVM tags, as DeepFieldReadSpatialTags() reads them.  Since version 6.3.11 the program
//	downloads the two fields from ESA too (their files' addresses and checksums are those of the files
//	downloaded from ESA's site on 24 December 2026), and the four large fields may come from the program's
//	releases on GitHub first (itsOnGitHub).
const DeepFieldInfo	gDeepFields[NUM_DEEP_FIELDS] =
{
	{"HDF_1995",
		"Hubble Deep Field (1995)",
		"Hubble Deep Field (HDF-North), one WFPC2 Wide Field chip",
		"Hubble", "WFPC2/CCD", "January 15, 1996", "HDF_1995.tif",
		"https://assets.science.nasa.gov/content/dam/science/missions/hubble/releases/1996/01/STScI-01EVVFYA7X23ASYXFWH5EJGMT9.tif",
		"https://science.nasa.gov/asset/hubble/hubble-deep-field-image-unveils-myriad-galaxies-back-to-the-beginning-of-time/",
		"b129c783791178888045ce2fa33681f1e3f56f882586f04e14a6fb7a26a6b695",
		"Robert Williams and the Hubble Deep Field Team (STScI) and NASA",
		"Public domain (NASA/STScI release); show the credit as given.",
		1771, 1819, 0.0399, 23.5, 8.59, DeepFieldBundled,
		1771, 1819, 0, 0},
	{"HUDF_2004",
		"Hubble Ultra Deep Field (2004)",
		"Hubble Ultra Deep Field",
		"Hubble", "ACS/WFC", "March 9, 2004", "HUDF_2004.tif",
		"https://assets.science.nasa.gov/content/dam/science/missions/hubble/releases/2004/03/STScI-01EVT8RYF1G815FM3FPYS9N4M4.tif",
		"https://science.nasa.gov/asset/hubble/hubble-ultra-deep-field-image-reveals-galaxies-galore/",
		"3b98f43ac277d8bf65ce1a5c03518662431e1946323cfe805c56db7ae44562e1",
		"NASA, ESA, S. Beckwith (STScI) and the HUDF Team",
		"Public domain (NASA/STScI release); show the credit as given.",
		6200, 6200, 0.0300, 46.5, 115.33, DeepFieldBundled,
		6200, 6200, 0, 0},
	{"XDF_2012",
		"Hubble eXtreme Deep Field (2012)",
		"Hubble eXtreme Deep Field (XDF)",
		"Hubble", "ACS/WFC and WFC3/IR", "September 25, 2012", "XDF_2012.tif",
		"https://assets.science.nasa.gov/content/dam/science/missions/hubble/releases/2012/09/STScI-01EVVD1H0Z5HWP2PPK7N0TMQN3.tif",
		"https://science.nasa.gov/asset/hubble/hubble-extreme-deep-field-xdf/",
		"b2eabc83dd70975ce6f15767ba132967301f0e451d86e5ba3c9355f470e32934",
		"NASA, ESA, G. Illingworth, D. Magee, and P. Oesch (University of California, Santa Cruz), R. Bouwens (Leiden University), and the HUDF09 Team",
		"Public domain (NASA/STScI release); show the credit as given.",
		2382, 2078, 0.0600, 51.2, 13.14, DeepFieldBundled,
		2382, 2078, 0, 0},
	{"HUDF_2014_UV",
		"Hubble Ultra Deep Field, ultraviolet to infrared (2014)",
		"Hubble Ultra Deep Field 2014 (ultraviolet to near infrared, UVUDF)",
		"Hubble", "ACS/SBC, WFC3/UVIS, ACS/WFC, and WFC3/IR", "June 3, 2014", "HUDF_2014_UV.tif",
		"https://assets.science.nasa.gov/content/dam/science/missions/hubble/releases/2014/06/STScI-01EVVKN5DC9ND41ZH26D4S7G8Q.tif",
		"https://science.nasa.gov/asset/hubble/hubble-ultra-deep-field-2014/",
		"63018936861c587d5988c71cd300aac492f7cdbd53a9236343a75cf6f4ea1e83",
		"NASA, ESA, H. Teplitz and M. Rafelski (IPAC/Caltech), A. Koekemoer (STScI), R. Windhorst (Arizona State University), and Z. Levay (STScI)",
		"Public domain (NASA/STScI release); show the credit as given.",
		2300, 2100, 0.0600, 52.3, 13.29, DeepFieldBundled,
		2300, 2100, 0, 0},
	{"SMACS0723_2022",
		"Webb's First Deep Field, SMACS 0723 (2022)",
		"Webb's First Deep Field (galaxy cluster SMACS 0723)",
		"Webb", "NIRCam", "July 12, 2022", "SMACS0723_2022.png",
		"https://assets.science.nasa.gov/content/dam/science/missions/webb/science/2022/07/STScI-01G8H1K2BCNATEZSKVRN9Z69SR.png",
		"https://science.nasa.gov/asset/webb/webbs-first-deep-field-nircam-image/",
		"1baceca06536f36a140f6fd537a8fd0027c2942ffa9a30dd2cde6d50b90c07e4",
		"NASA, ESA, CSA, STScI",
		"Public domain (NASA/STScI release); show the credit as given.",
		4537, 4630, 0.0300, 35.0, 29.90, DeepFieldBundled,
		4537, 4630, 0, 0},
	{"Pandora_UNCOVER_2023",
		"Pandora's Cluster, Abell 2744 (2023)",
		"Pandora's Cluster, Abell 2744 (UNCOVER)",
		"Webb", "NIRCam", "February 15, 2023", "Pandora_UNCOVER_2023.png",
		"https://assets.science.nasa.gov/content/dam/science/missions/webb/science/2023/02/STScI-01GQQF9WVPFVMCVHRZY54N2TAR.png",
		"https://science.nasa.gov/asset/webb/pandoras-cluster-nircam-image/",
		"95c514761a6d33a70ec02c20cfd264e07d301d183b1d039e426907dd65bb5bce",
		"NASA, ESA, CSA, Ivo Labbe (Swinburne), Rachel Bezanson (University of Pittsburgh); Image Processing: Alyssa Pagan (STScI)",
		"Public domain (NASA/STScI release); show the credit as given.",
		17644, 13422, 0.0200, -42.4, 195.13, DeepFieldBundled,
		17644, 13422, 0, 0},
	{"JADES_GOODS-S_2023",
		"JADES, GOODS-South (2023)",
		"JADES, GOODS-South (contains the HUDF)",
		"Webb", "NIRCam", "June 5, 2023", "JADES_GOODS-S_2023.png",
		"https://assets.science.nasa.gov/content/dam/science/missions/webb/science/2023/06/STScI-01H1Q2DKR7FRQAMDGBGCDAMSPX.png",
		"https://science.nasa.gov/asset/webb/jwst-advanced-deep-extragalactic-survey-nircam-image/",
		"2d6e0da77a4bd9767952617fb99fbfd3c36f3ef1246019e0952159028f85c092",
		"NASA, ESA, CSA, Brant Robertson (UC Santa Cruz), Ben Johnson (CfA), Sandro Tacchella (Cambridge), Marcia Rieke (University of Arizona), Daniel Eisenstein (CfA); Image Processing: Alyssa Pagan (STScI)",
		"Public domain (NASA/STScI release); show the credit as given.",
		12097, 8482, 0.0300, 61.0, 139.23, DeepFieldBundled,
		12097, 8482, 0, 0},
	{"CEERS_2023_crop",
		"CEERS, Extended Groth Strip (2023)",
		"CEERS, Extended Groth Strip (crop released with the full mosaic)",
		"Webb", "NIRCam", "July 6, 2023", "CEERS_2023_crop.png",
		"https://assets.science.nasa.gov/content/dam/science/missions/webb/science/2023/07/STScI-01GYZA4EB3R5E1EZ4NJQPKHVRA.png/jcr:content/renditions/Crop%20(For%20Display).png",
		"https://science.nasa.gov/asset/webb/cosmic-evolution-early-release-science-ceers-survey-nircam-image/",
		"1eafd3072ce3d0225d6e7fab36fd17a8b73c838157673e7104a9f5a94296b960",
		"NASA, ESA, CSA, Steve Finkelstein (UT Austin), Micaela Bagley (UT Austin), Rebecca Larson (UT Austin); Image Processing: Alyssa Pagan (STScI)",
		"Public domain (NASA/STScI release); show the credit as given.",
		7859, 7718, 0.0300, 139.7, 88.13, DeepFieldBundled,
		7859, 7718, 0, 0},
	{"CEERS_2023_full",
		"CEERS, the full mosaic (2023)",
		"CEERS, Extended Groth Strip (full mosaic)",
		"Webb", "NIRCam", "July 6, 2023", "CEERS_2023_full.png",
		"https://assets.science.nasa.gov/content/dam/science/missions/webb/science/2023/07/STScI-01GYZA4EB3R5E1EZ4NJQPKHVRA.png",
		"https://science.nasa.gov/asset/webb/cosmic-evolution-early-release-science-ceers-survey-nircam-image/",
		"5a52590ace9524e0c893e629f6b932a100af32e9ff98b486f208171ba67b7fec",
		"NASA, ESA, CSA, Steve Finkelstein (UT Austin), Micaela Bagley (UT Austin), Rebecca Larson (UT Austin); Image Processing: Alyssa Pagan (STScI)",
		"Public domain (NASA/STScI release); show the credit as given.",
		46200, 15400, 0.0300, 49.7, 535.30, DeepFieldDownload,
		46200, 15400, 0, 0, true},
	{"JADES_GOODS-N_2026crop",
		"JADES, GOODS-North (2026)",
		"JADES, GOODS-North (contains the HDF)",
		"Webb", "NIRCam", "July 29, 2026", "JADES_GOODS-N_2026.png",
		"https://assets.science.nasa.gov/content/dam/science/missions/webb/science/2026/07/STScI-01KVTW3MA3BWZ66MW2C9HG0601.png",
		"https://science.nasa.gov/asset/webb/saguaro-in-goods-north-field-nircam/",
		"5e0a125a353e1ef1922306e63da67209de51cd41b123adf8af746001941d370f",
		"NASA, ESA, CSA, STScI, Pierluigi Rinaldi (Steward Observatory); Image Processing: Alyssa Pagan (STScI)",
		"Public domain (NASA/STScI release); show the credit as given.",
		12600, 7844, 0.0300, -61.3, 164.00, DeepFieldBundled,
		16191, 7844, 0, 0},	//	columns 0 to 12599 of the published image, without its annotation
	{"COSMOS_MoM-z14_2026",
		"COSMOS, around MoM-z14 (2026)",
		"COSMOS field (NIRCam, unannotated; MoM-z14 release)",
		"Webb", "NIRCam", "January 28, 2026", "COSMOS_MoM-z14_2026.jpg",
		"https://assets.science.nasa.gov/content/dam/science/missions/webb/science/2026/01/STScI-01K3HEQQQ86HVER8ZEE8QQMCGX.jpg/jcr:content/renditions/Unannotated%20-%20Full%20Res%20(For%20Display).jpg",
		"https://science.nasa.gov/asset/webb/cosmos-field-mom-z14-galaxy-nircam-image/",
		"d897fae9d6b962bf19c23a45c13839d344bd501172f13658bc798f17ed619880",
		"NASA, ESA, CSA, STScI, Rohan Naidu (MIT); Image Processing: Joseph DePasquale (STScI)",
		"Public domain (NASA/STScI release); show the credit as given.",
		24568, 10240, 0.0400, 90.0, 62.91, DeepFieldBundled,
		24568, 10240, 0, 0},
	{"AbellS1063_GLIMPSE_2026",
		"Abell S1063, GLIMPSE (2026)",
		"Abell S1063 (GLIMPSE, unannotated)",
		"Webb", "NIRCam", "June 10, 2026", "AbellS1063_GLIMPSE_2026.png",
		"https://assets.science.nasa.gov/content/dam/science/missions/webb/science/2026/06/STScI-01KTM4PHQTQEBK0TWEFSNGHHMC.png/jcr:content/renditions/Unannotated-Full-Res-For-Display.png",
		"https://science.nasa.gov/asset/webb/abell-s1063-with-pullout-of-glimpse-17775-nircam-image/",
		"a6fd321a3eeb625a0f1cd15b6f27fb10a2f61598127852cc6881209a453a94af",
		"NASA, ESA, CSA, Vasily Kokorev (UT Austin); Image Processing: Alyssa Pagan (STScI)",
		"Public domain (NASA/STScI release); show the credit as given.",
		4199, 4199, 0.0312, 62.9, 21.67, DeepFieldBundled,
		4199, 4199, 0, 0},
	{"Abell3128_Roman_2026",	//	(December 2026, with the download choices:  its scale and north from its file's AVM tags)
		"Abell 3128, Roman's deep field (2026)",
		"Abell 3128, a galaxy cluster (deep field, one of Roman's first images)",
		"Roman", "Wide Field Instrument", "December 7, 2026", "Abell3128_Roman_2026.jpg",
		"https://assets.science.nasa.gov/content/dam/science/missions/rst/releases/2026/12/STScI-01M8YEM6DKGDVYNZAXYC0F3DBX.jpg/jcr:content/renditions/100.jpg",
		"https://science.nasa.gov/asset/roman/abell-3128/",
		"8421cb559f60c7d34c75d0738d9c071416c1be184a39b6872adca4aced7468ff",
		"NASA, Caltech/IPAC, STScI; Image Processing: Robert Hurt (Caltech/IPAC), Alyssa Pagan (STScI), Joseph DePasquale (STScI), Dario Fadda (STScI), Vihang Mehta (Caltech/IPAC), Maxime Rizzo (NASA-GSFC)",
		"Public domain (NASA/STScI release); show the credit as given.",
		31000, 21000, 0.10875, 75.48, 645.33, DeepFieldDownload,
		31000, 21000, 0, 0, true},
	{"COSMOS-Web_2025",
		"COSMOS-Web, a massive galaxy group (2025)",
		"COSMOS-Web field, most massive galaxy group (Picture of the Month)",
		"Webb", "NIRCam (with Hubble infrared data)", "April 29, 2025", "COSMOS-Web_2025.jpg",
		"https://cdn.esawebb.org/archives/images/large/potm2504a.jpg",	//	(since version 6.3.11;  the page's "Large JPEG")
		"https://esawebb.org/images/potm2504a/",
		"8cc3c26cc7b9d089ea3e01e23ade54317175323e903e95b80321ac349cebbe91",	//	(70,647,837 bytes, 24 December 2026)
		"ESA/Webb, NASA & CSA, G. Gozaliasl, A. Koekemoer, M. Franco, and the COSMOS-Web team",
		"CC BY 4.0 (ESA/Webb); show the credit clearly and visibly.",
		12882, 12882, 0.0300, -20.0, 70.65, DeepFieldDownload,	//	(67.40 MB, by hand, up to version 6.3.10:  ESA's 67.4 "MB" are MiB)
		12882, 12882, 0, 0, true},
	{"MIDIS_HUDF_2025",
		"MIDIS, in the Hubble Ultra Deep Field (2025)",
		"MIRI Deep Imaging Survey (MIDIS) region of the HUDF (Picture of the Month)",
		"Webb", "MIRI and NIRCam", "August 1, 2025", "MIDIS_HUDF_2025.tif",
		"https://esawebb.org/media/archives/images/original/potm2507a.tif",	//	(since version 6.3.11;  the page's "Fullsize Original")
		"https://esawebb.org/images/potm2507a/",
		"8818efc4b1443fad00980e56435a285a16b63fc9743017c0e430c92f9ef443da",	//	(22,529,746 bytes, 24 December 2026)
		"ESA/Webb, NASA & CSA, G. Östlin, P. G. Perez-Gonzalez, J. Melinder, the JADES Collaboration, the MIDIS collaboration, M. Zamani (ESA/Webb)",
		"CC BY 4.0 (ESA/Webb); show the credit clearly and visibly.",
		2104, 1781, 0.0601, 63.8, 22.53, DeepFieldDownload,	//	(21.50 MB, by hand, up to version 6.3.10)
		2104, 1781, 0, 0, true}
};


const DeepFieldInfo *DeepFieldWithKey(
	NSString	*aKey)
{
	unsigned int	i;

	if (aKey == nil)
		return NULL;
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
		if (strcmp(gDeepFields[i].itsKey, [aKey UTF8String]) == 0)
			return &gDeepFields[i];
	return [[DeepFieldLibrary sharedLibrary] openedImageWithKey:aKey];	//	an image opened from a file, or NULL
}

double DeepFieldPointsPerDegree(
	double	aViewWidth,		//	points
	double	aViewHeight,	//	points
	double	aFieldOfView)	//	degrees, across the larger side
{
	//	The main view's perspective is a gnomonic projection whose larger side spans aFieldOfView
	//	(see MakeProjectionMatrix() in CurvedSpacesProjection.c):  at its center, a degree spans
	//	(L/2) / tan(FOV/2) * (pi/180) points, with L the larger side.  The fields' images are
	//	gnomonic too, so their scales agree all across them (to a part in a million for 0.1 degree).
	double	theLarger;

	theLarger = fmax(aViewWidth, aViewHeight);
	if ( ! (theLarger > 0.0 && aFieldOfView > 0.0 && aFieldOfView < 180.0) )
		return 0.0;

	return 0.5 * theLarger / tan(0.5 * aFieldOfView * M_PI / 180.0) * (M_PI / 180.0);
}

double DeepFieldPointsPerImagePixel(
	const DeepFieldInfo	*aField,
	double				aViewWidth,
	double				aViewHeight,
	double				aFieldOfView)
{
	if (aField == NULL)
		return 0.0;
	return DeepFieldPointsPerDegree(aViewWidth, aViewHeight, aFieldOfView) * aField->itsArcsecPerPx / 3600.0;
}

double DeepFieldMatchingFieldOfView(
	const DeepFieldInfo	*aField,
	double				aViewWidth,
	double				aViewHeight)
{
	//	The field of view whose larger side spans the field's side along it:  its width
	//	in a view wider than tall, its height otherwise.
	double	thePixels,
			theHalfAngle;

	if (aField == NULL)
		return DEFAULT_FIELD_OF_VIEW;
	thePixels		= (aViewWidth >= aViewHeight ? aField->itsWidthPx : aField->itsHeightPx);
	theHalfAngle	= atan(0.5 * thePixels * aField->itsArcsecPerPx * M_PI / (180.0 * 3600.0));

	return fmin(fmax(2.0 * theHalfAngle * 180.0 / M_PI, MIN_FIELD_OF_VIEW), DEFAULT_FIELD_OF_VIEW);
}

//	Since version 6.3.15 (see the header):  the width to go back to, and the one that the last match set.
DeepFieldWidthMemory	gDeepFieldWidthMemory	= {0.0, 0.0};

static bool WidthsAreEqual(
	double	aWidth,
	double	anotherWidth)
{
	return fabs(aWidth - anotherWidth) <= 1e-6 * fabs(anotherWidth);
}

double DeepFieldWidthToGoBackTo(void)
{
	return (gDeepFieldWidthMemory.itsWidthBefore > 0.0 ? gDeepFieldWidthMemory.itsWidthBefore : DEFAULT_FIELD_OF_VIEW);
}

bool DeepFieldWidthIsMatched(
	double	aWidth,
	double	aMatchingWidth)
{
	return WidthsAreEqual(aWidth, aMatchingWidth) && ! WidthsAreEqual(DeepFieldWidthToGoBackTo(), aWidth);
}

void DeepFieldRememberWidth(
	double	aWidth,
	double	aMatchingWidth)
{
	//	The width before the first of several matches is kept, as long as nothing else has changed the
	//	width meanwhile.
	if (WidthsAreEqual(aWidth, aMatchingWidth))
		return;
	if ( ! (gDeepFieldWidthMemory.itsWidthBefore > 0.0 && WidthsAreEqual(aWidth, gDeepFieldWidthMemory.itsMatchedWidth)) )
		gDeepFieldWidthMemory.itsWidthBefore = aWidth;
	gDeepFieldWidthMemory.itsMatchedWidth = aMatchingWidth;
}

NSString *DeepFieldBackToWidthTitle(void)
{
	//	"Back to 90° Wide":  the angle to three digits, which a button has room for
	double	theArcseconds	= 3600.0 * DeepFieldWidthToGoBackTo();

	return (theArcseconds >= 3600.0 ? [NSString stringWithFormat:@"Back to %.3g\u00B0 Wide", theArcseconds / 3600.0] :
			theArcseconds >= 60.0   ? [NSString stringWithFormat:@"Back to %.3g\u2032 Wide", theArcseconds / 60.0] :
									  [NSString stringWithFormat:@"Back to %.3g\u2033 Wide", theArcseconds]);
}

static NSString *DeepFieldText(
	const char	*aText)
{
	//	Added December 2026, after the try on a Mac:  a C string of the tables or of a field's record
	//	(UTF-8) as text.  A format's %s reads it in the system's encoding, Mac Roman, which turned
	//	a sky cutout's "10′" into "10‚Ä≤" in its window's title.
	NSString	*theText;

	if (aText == NULL)
		return @"";
	theText = [NSString stringWithUTF8String:aText];
	return theText != nil ? theText : [NSString stringWithCString:aText encoding:NSMacOSRomanStringEncoding];
}

NSString *DeepFieldAngleText(
	double	anArcseconds)
{
	if (anArcseconds >= 3600.0)
		return [NSString stringWithFormat:@"%g\u00B0", anArcseconds / 3600.0];
	if (anArcseconds >= 60.0)
		return [NSString stringWithFormat:@"%g\u2032", anArcseconds / 60.0];
	return [NSString stringWithFormat:@"%g\u2033", anArcseconds];
}

NSString *DeepFieldSizeText(
	const DeepFieldInfo	*aField)
{
	return [NSString stringWithFormat:@"%.2f\u2032 \u00D7 %.2f\u2032",
				aField->itsWidthPx  * aField->itsArcsecPerPx / 60.0,
				aField->itsHeightPx * aField->itsArcsecPerPx / 60.0];
}

NSString *DeepFieldSHA256OfFile(
	NSString	*aPath)
{
	NSFileHandle	*theFile;
	CC_SHA256_CTX	theContext;
	unsigned char	theDigest[CC_SHA256_DIGEST_LENGTH];
	NSMutableString	*theText;
	NSData			*theChunk;
	bool			theDone = false;
	unsigned int	i;

	theFile = [NSFileHandle fileHandleForReadingAtPath:aPath];
	if (theFile == nil)
		return nil;
	CC_SHA256_Init(&theContext);
	while ( ! theDone )
	{
		@autoreleasepool
		{
			theChunk = [theFile readDataUpToLength:(1 << 22) error:NULL];
			if ([theChunk length] == 0)
				theDone = true;
			else
				CC_SHA256_Update(&theContext, [theChunk bytes], (CC_LONG) [theChunk length]);
		}
	}
	[theFile closeFile];
	CC_SHA256_Final(theDigest, &theContext);

	theText = [NSMutableString stringWithCapacity:2 * CC_SHA256_DIGEST_LENGTH];
	for (i = 0; i < CC_SHA256_DIGEST_LENGTH; i++)
		[theText appendFormat:@"%02x", theDigest[i]];
	return theText;
}

NSString *DeepFieldCheckFile(
	const DeepFieldInfo	*aField,
	NSString			*aPath,
	NSString			**aSHA256)	//	output, may be NULL
{
	//	Whether the file at aPath is aField's image:  an image this Mac reads, of the field's size,
	//	and with its checksum when the checksum is known.  Returns nil if so, or the reason not.
	CGImageSourceRef	theSource;
	NSDictionary		*theProperties;
	unsigned int		theWidth,
						theHeight;
	NSString			*theSHA256;

	if (aSHA256 != NULL)
		*aSHA256 = nil;
	theSource = CGImageSourceCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:aPath], NULL);
	if (theSource == NULL || CGImageSourceGetCount(theSource) < 1)
	{
		if (theSource != NULL)
			CFRelease(theSource);
		return @"The file isn't an image that this Mac can read.";
	}
	theProperties	= CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(theSource, 0, NULL));
	CFRelease(theSource);
	theWidth		= [theProperties[(__bridge NSString *) kCGImagePropertyPixelWidth ] unsignedIntValue];
	theHeight		= [theProperties[(__bridge NSString *) kCGImagePropertyPixelHeight] unsignedIntValue];
	if (theWidth != aField->itsFileWidthPx || theHeight != aField->itsFileHeightPx)
		return [NSString stringWithFormat:@"The image is %u \u00D7 %u pixels, but %@ is %u \u00D7 %u.",
					theWidth, theHeight, DeepFieldText(aField->itsName), aField->itsFileWidthPx, aField->itsFileHeightPx];

	theSHA256 = DeepFieldSHA256OfFile(aPath);
	if (aSHA256 != NULL)
		*aSHA256 = theSHA256;
	if (aField->itsSHA256[0] != 0 && ! [theSHA256 isEqualToString:@(aField->itsSHA256)])
		return @"The file's checksum (SHA-256) differs from the one expected:  the file may be damaged, or a different version.";

	return nil;
}


#pragma mark - images opened from files

//	Added December 2026 (step A of the image-viewer plan):  any image file that this Mac reads, with its
//	scale and orientation from its own tags when it has them.

#define AVM_NAMESPACE	@"http://www.communicatingastronomy.org/avm/1.0/"

NSString *DeepFieldImageSize(
	NSString		*aPath,
	unsigned int	*aWidth,	//	output, 0 if the file isn't an image that this Mac reads
	unsigned int	*aHeight)	//	output
{
	CGImageSourceRef	theSource;
	NSDictionary		*theProperties	= nil;
	id					theWidth,
						theHeight;

	theSource = CGImageSourceCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:aPath], NULL);
	if (theSource != NULL)
	{
		if (CGImageSourceGetCount(theSource) >= 1)
			theProperties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(theSource, 0, NULL));
		CFRelease(theSource);
	}
	theWidth	= theProperties[(__bridge NSString *) kCGImagePropertyPixelWidth ];
	theHeight	= theProperties[(__bridge NSString *) kCGImagePropertyPixelHeight];
	*aWidth		= ([theWidth  isKindOfClass:[NSNumber class]] ? [theWidth  unsignedIntValue] : 0);
	*aHeight	= ([theHeight isKindOfClass:[NSNumber class]] ? [theHeight unsignedIntValue] : 0);
	if (*aWidth == 0 || *aHeight == 0)
		return @"The file isn't an image that this Mac can read.";
	return nil;
}

static uint64_t TIFFNumber(
	const unsigned char	*aBytes,
	unsigned int		aSize,		//	1 to 8 bytes
	bool				aBigEndianFlag)
{
	uint64_t		x	= 0;
	unsigned int	i;

	for (i = 0; i < aSize; i++)
		x |= (uint64_t) aBytes[aBigEndianFlag ? i : aSize - 1 - i] << (8 * (aSize - 1 - i));
	return x;
}

static NSData *TIFFXMPPacket(
	NSString	*aPath)
{
	//	The XMP packet of a TIFF or BigTIFF file, tag 700 of its first directory, read from the file
	//	itself, or nil.  ImageIO doesn't return the XMP of a BigTIFF file (test 6 on GitHub's Mac,
	//	December 2026), and Roman's four largest images are BigTIFF files.  A classic TIFF file has
	//	4-byte counts and offsets in 12-byte entries;  a BigTIFF file has 8-byte ones in 20-byte entries.
	int				fd;
	unsigned char	h[16],
					e[20];
	bool			theBigEndianFlag,
					theBigTIFFFlag;
	unsigned int	theNumberSize,		//	of a count or an offset
					theEntrySize;
	uint64_t		theMagic,
					theDirectory,
					theCount,
					i,
					theType,
					theSize,
					theOffset;
	NSMutableData	*theData	= nil;

	fd = open([aPath fileSystemRepresentation], O_RDONLY);
	if (fd < 0)
		return nil;
	if (pread(fd, h, sizeof(h), 0) == (ssize_t) sizeof(h)
	 && (memcmp(h, "II", 2) == 0 || memcmp(h, "MM", 2) == 0))
	{
		theBigEndianFlag	= (h[0] == 'M');
		theMagic			= TIFFNumber(h + 2, 2, theBigEndianFlag);
		theBigTIFFFlag		= (theMagic == 43);
		theNumberSize		= theBigTIFFFlag ? 8 : 4;
		theEntrySize		= theBigTIFFFlag ? 20 : 12;
		if (theMagic == 42
		 || (theBigTIFFFlag && TIFFNumber(h + 4, 2, theBigEndianFlag) == 8 && TIFFNumber(h + 6, 2, theBigEndianFlag) == 0))
		{
			theDirectory = TIFFNumber(h + (theBigTIFFFlag ? 8 : 4), theNumberSize, theBigEndianFlag);
			if (pread(fd, e, theBigTIFFFlag ? 8 : 2, (off_t) theDirectory) == (theBigTIFFFlag ? 8 : 2))
			{
				theCount = TIFFNumber(e, theBigTIFFFlag ? 8 : 2, theBigEndianFlag);
				for (i = 0; i < theCount && i < 4096; i++)
				{
					if (pread(fd, e, theEntrySize, (off_t) (theDirectory + (theBigTIFFFlag ? 8 : 2) + i * theEntrySize)) != (ssize_t) theEntrySize)
						break;
					if (TIFFNumber(e, 2, theBigEndianFlag) != 700)
						continue;
					theType	= TIFFNumber(e + 2, 2, theBigEndianFlag);		//	bytes, text or undefined:  one byte each
					theSize	= TIFFNumber(e + 4, theNumberSize, theBigEndianFlag);
					if ((theType == 1 || theType == 2 || theType == 7) && theSize > 0 && theSize <= 16000000)
					{
						theData = [NSMutableData dataWithLength:(NSUInteger) theSize];
						if (theSize <= theNumberSize)		//	in the entry itself
							memcpy([theData mutableBytes], e + 4 + theNumberSize, (size_t) theSize);
						else
						{
							theOffset = TIFFNumber(e + 4 + theNumberSize, theNumberSize, theBigEndianFlag);
							if (pread(fd, [theData mutableBytes], (size_t) theSize, (off_t) theOffset) != (ssize_t) theSize)
								theData = nil;
						}
					}
					break;
				}
			}
		}
	}
	close(fd);

	while ([theData length] > 0 && ((const unsigned char *) [theData bytes])[[theData length] - 1] == 0)	//	a final zero byte or two
		[theData setLength:[theData length] - 1];
	return [theData length] > 0 ? theData : nil;
}

#define XMP_RDF_NAMESPACE		@"http://www.w3.org/1999/02/22-rdf-syntax-ns#"
#define XMP_DC_NAMESPACE		@"http://purl.org/dc/elements/1.1/"
#define XMP_PHOTOSHOP_NAMESPACE	@"http://ns.adobe.com/photoshop/1.0/"
#define XMP_RIGHTS_NAMESPACE	@"http://ns.adobe.com/xap/1.0/rights/"

//	The properties of an XMP packet that the program reads from a file itself (see TIFFXMPPacket()).
//	ImageIO's own parser, CGImageMetadataCreateFromXMPData(), returned NULL for a packet in the form
//	of STScI's files (test 6 on GitHub's Mac, December 2026), so the packet is read with NSXMLParser.
//	A property's key is its namespace and name, with a space between;  its value is its text, the
//	items of an rdf:Seq or rdf:Bag as an array of texts, or the default item of an rdf:Alt.
//	A property written as an attribute of rdf:Description is read too.
@interface DeepFieldXMPReader : NSObject <NSXMLParserDelegate>
- (NSDictionary<NSString *, id> *)propertiesOfPacket:(NSData *)aPacket;
@end

@implementation DeepFieldXMPReader
{
	NSMutableDictionary<NSString *, id>			*itsProperties;
	NSMutableDictionary<NSString *, NSString *>	*itsPrefixes;		//	namespaces by prefix
	NSUInteger									itsDepth,
												itsDescriptionDepth;	//	0 outside an rdf:Description
	NSString									*itsProperty,			//	the property being read, or nil
												*itsItemLanguage;
	NSMutableString								*itsText,
												*itsItem;				//	nil outside an rdf:li
	NSMutableArray<NSString *>					*itsItems;
	NSString									*itsDefaultItem;
	bool										itsAltFlag;
}

- (NSDictionary<NSString *, id> *)propertiesOfPacket:(NSData *)aPacket
{
	NSXMLParser	*theParser	= [[NSXMLParser alloc] initWithData:aPacket];

	itsProperties		= [NSMutableDictionary dictionary];
	itsPrefixes			= [NSMutableDictionary dictionary];
	itsDepth			= 0;
	itsDescriptionDepth	= 0;
	itsProperty			= nil;
	itsItem				= nil;
	[theParser setDelegate:self];
	[theParser setShouldProcessNamespaces:YES];
	[theParser setShouldReportNamespacePrefixes:YES];
	[theParser setShouldResolveExternalEntities:NO];
	[theParser parse];	//	what was read before an error, if there is one, is kept
	return itsProperties;
}

- (void)parser:(NSXMLParser *)aParser didStartMappingPrefix:(NSString *)aPrefix toURI:(NSString *)aNamespace
{
	(void) aParser;
	if (aPrefix != nil && aNamespace != nil)
		itsPrefixes[aPrefix] = aNamespace;
}

- (void)parser:(NSXMLParser *)aParser didStartElement:(NSString *)anElement namespaceURI:(NSString *)aNamespace
	qualifiedName:(NSString *)aQualifiedName attributes:(NSDictionary<NSString *, NSString *> *)anAttributes
{
	NSRange		r;
	NSString	*theNamespace;

	(void) aParser;
	(void) aQualifiedName;
	itsDepth++;
	if (itsProperty == nil
	 && [aNamespace isEqualToString:XMP_RDF_NAMESPACE] && [anElement isEqualToString:@"Description"])
	{
		itsDescriptionDepth = itsDepth;
		for (NSString *theName in anAttributes)		//	properties written as attributes
		{
			r = [theName rangeOfString:@":"];
			if (r.location == NSNotFound)
				continue;
			theNamespace = itsPrefixes[[theName substringToIndex:r.location]];
			if (theNamespace != nil && ! [theNamespace isEqualToString:XMP_RDF_NAMESPACE])
				itsProperties[[NSString stringWithFormat:@"%@ %@", theNamespace, [theName substringFromIndex:r.location + 1]]]
					= anAttributes[theName];
		}
	}
	else
	if (itsProperty == nil && itsDescriptionDepth > 0 && itsDepth == itsDescriptionDepth + 1)
	{
		itsProperty		= [NSString stringWithFormat:@"%@ %@", aNamespace, anElement];
		itsText			= [NSMutableString string];
		itsItems		= [NSMutableArray array];
		itsDefaultItem	= nil;
		itsAltFlag		= false;
		itsItem			= nil;
	}
	else
	if (itsProperty != nil && [aNamespace isEqualToString:XMP_RDF_NAMESPACE])
	{
		if ([anElement isEqualToString:@"Alt"])
			itsAltFlag = true;
		else
		if ([anElement isEqualToString:@"li"])
		{
			itsItem			= [NSMutableString string];
			itsItemLanguage	= (anAttributes[@"xml:lang"] != nil ? anAttributes[@"xml:lang"] : anAttributes[@"lang"]);
		}
	}
}

- (void)parser:(NSXMLParser *)aParser foundCharacters:(NSString *)aText
{
	(void) aParser;
	if (itsItem != nil)
		[itsItem appendString:aText];
	else
	if (itsProperty != nil && itsDepth == itsDescriptionDepth + 1)
		[itsText appendString:aText];
}

- (void)parser:(NSXMLParser *)aParser didEndElement:(NSString *)anElement namespaceURI:(NSString *)aNamespace
	qualifiedName:(NSString *)aQualifiedName
{
	NSCharacterSet	*theSpaces	= [NSCharacterSet whitespaceAndNewlineCharacterSet];
	id				theValue;

	(void) aParser;
	(void) aQualifiedName;
	if (itsItem != nil && [aNamespace isEqualToString:XMP_RDF_NAMESPACE] && [anElement isEqualToString:@"li"])
	{
		[itsItems addObject:[itsItem stringByTrimmingCharactersInSet:theSpaces]];
		if ([itsItemLanguage isEqualToString:@"x-default"])
			itsDefaultItem = [itsItems lastObject];
		itsItem = nil;
	}
	else
	if (itsProperty != nil && itsDepth == itsDescriptionDepth + 1)
	{
		if (itsAltFlag)
			theValue = (itsDefaultItem != nil ? itsDefaultItem : [itsItems firstObject]);
		else
		if ([itsItems count] > 0)
			theValue = [itsItems copy];
		else
			theValue = [itsText stringByTrimmingCharactersInSet:theSpaces];
		if (theValue != nil && ! ([theValue isKindOfClass:[NSString class]] && [theValue length] == 0))
			itsProperties[itsProperty] = theValue;
		itsProperty = nil;
	}
	else
	if (itsProperty == nil && itsDepth == itsDescriptionDepth)
		itsDescriptionDepth = 0;
	if (itsDepth > 0)
		itsDepth--;
}

@end

static NSDictionary<NSString *, id> *ImageTags(
	NSString	*aPath)
{
	//	The AVM tags of the file's first image, by name ("Spatial.Scale" and so on), and its title,
	//	credit and terms (keys "dc:title", "photoshop:Credit" and "xmpRights:UsageTerms").  ImageIO finds
	//	them where each format keeps them, except in a BigTIFF file, whose packet the program reads itself.
	NSMutableDictionary<NSString *, id>	*theTags	= [NSMutableDictionary dictionary];
	__block bool						theAVMFlag	= false;
	CGImageSourceRef					theSource;
	CGImageMetadataRef					theMetadata	= NULL;
	NSData								*thePacket;
	NSDictionary<NSString *, id>		*theProperties;
	NSString							*theText,
										*theSpatial	= AVM_NAMESPACE @" Spatial.";
	NSArray<NSArray<NSString *> *>		*theTexts	=
	@[
		@[@"dc:title",				XMP_DC_NAMESPACE		@" title"		],
		@[@"photoshop:Credit",		XMP_PHOTOSHOP_NAMESPACE	@" Credit"		],
		@[@"xmpRights:UsageTerms",	XMP_RIGHTS_NAMESPACE	@" UsageTerms"	]
	];

	theSource = CGImageSourceCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:aPath], NULL);
	if (theSource != NULL)
	{
		if (CGImageSourceGetCount(theSource) >= 1)
			theMetadata = CGImageSourceCopyMetadataAtIndex(theSource, 0, NULL);
		CFRelease(theSource);
	}
	if (theMetadata != NULL)
	{
		CGImageMetadataEnumerateTagsUsingBlock(theMetadata, NULL, NULL,
			^bool(CFStringRef aTagPath, CGImageMetadataTagRef aTag)
			{
				(void) aTagPath;
				NSString	*theNamespace	= CFBridgingRelease(CGImageMetadataTagCopyNamespace(aTag)),
							*thePrefix		= CFBridgingRelease(CGImageMetadataTagCopyPrefix(aTag)),
							*theName		= CFBridgingRelease(CGImageMetadataTagCopyName(aTag));
				id			theValue;

				if (([theNamespace isEqualToString:AVM_NAMESPACE] || [thePrefix isEqualToString:@"avm"])
				 && [theName hasPrefix:@"Spatial."])
				{
					theValue = CFBridgingRelease(CGImageMetadataTagCopyValue(aTag));
					if (theValue != nil)
					{
						theTags[theName]	= theValue;
						theAVMFlag			= true;
					}
				}
				return true;
			});
		for (NSArray<NSString *> *thePair in theTexts)
		{
			theText = CFBridgingRelease(CGImageMetadataCopyStringValueWithPath(theMetadata, NULL, (__bridge CFStringRef) thePair[0]));
			theText = [theText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
			if ([theText length] > 0)
				theTags[thePair[0]] = theText;
		}
		CFRelease(theMetadata);
	}

	if ( ! theAVMFlag
	 && (thePacket = TIFFXMPPacket(aPath)) != nil)
	{
		theProperties = [[[DeepFieldXMPReader alloc] init] propertiesOfPacket:thePacket];
		for (NSString *theKey in theProperties)
			if ([theKey hasPrefix:theSpatial])
				theTags[[theKey substringFromIndex:[AVM_NAMESPACE length] + 1]] = theProperties[theKey];
		for (NSArray<NSString *> *thePair in theTexts)
			if (theTags[thePair[0]] == nil && [theProperties[thePair[1]] isKindOfClass:[NSString class]])
				theTags[thePair[0]] = theProperties[thePair[1]];
	}
	return theTags;
}

static NSArray<NSNumber *> *AVMNumbers(
	id			aValue,		//	a tag's value:  a string, or an ordered list (rdf:Seq) of strings or of tags
	NSUInteger	aCount)
{
	//	The value as aCount numbers, or nil.
	NSMutableArray<NSNumber *>	*theNumbers	= [NSMutableArray array];
	NSArray						*theItems;
	id							theText;
	double						x			= 0.0;

	if (aValue == nil)
		return nil;
	theItems = ([aValue isKindOfClass:[NSArray class]] ? aValue : @[aValue]);
	for (id theItem in theItems)
	{
		theText = theItem;
		if (CFGetTypeID((__bridge CFTypeRef) theItem) == CGImageMetadataTagGetTypeID())
			theText = CFBridgingRelease(CGImageMetadataTagCopyValue((__bridge CGImageMetadataTagRef) theItem));
		if ( ! [theText isKindOfClass:[NSString class]]
		 || ! [[NSScanner scannerWithString:theText] scanDouble:&x]
		 || ! isfinite(x) )
			return nil;
		[theNumbers addObject:@(x)];
	}
	return [theNumbers count] == aCount ? theNumbers : nil;
}

static NSString *SpatialMatrix(
	NSDictionary	*aTags,			//	from ImageTags()
	unsigned int	aWidth,			//	the image's size in pixels
	unsigned int	aHeight,
	double			aMatrix[4],		//	output, the CD matrix of the tagged image, in degrees a pixel of it:  0 1
									//															   2 3
	double			*aFactor)		//	output, this image's pixels per pixel of the tagged image
{
	//	The tags' CD matrix, or the reason they don't serve.  The tags are AVM's (Astronomy Visualization
	//	Metadata, version 1.2, https://www.virtualastronomy.org/avm_metadata.php):  Spatial.Scale, in
	//	degrees per pixel, and Spatial.Rotation, the FITS keyword CROTA2, or else the deprecated
	//	Spatial.CDMatrix, for an image of Spatial.ReferenceDimension pixels.  Pixel coordinates count from
	//	the bottom left, so up in them is up on the screen.  As in PyAVM's to_wcs(), the reference program,
	//	the scale's signs are taken as (-, +), the usual orientation of the sky, and the tags also serve a
	//	copy of their image resized by the same factor (to 1%) in width and height.  Tags that fit neither
	//	the image nor such a copy, as when the image was cropped after it was tagged, are not used, nor are
	//	tags whose Spatial.Quality says that only the position is known.
	NSArray<NSNumber *>	*theScale,
						*theRotation,
						*theMatrix,
						*theDimension;
	id					theQuality;
	unsigned int		theCount;
	double				theRho,
						kx,
						ky,
						theDeterminant;

	aMatrix[0] = aMatrix[1] = aMatrix[2] = aMatrix[3] = 0.0;
	*aFactor = 1.0;

	theScale		= AVMNumbers(aTags[@"Spatial.Scale"],				2);
	theRotation		= AVMNumbers(aTags[@"Spatial.Rotation"],			1);
	theMatrix		= AVMNumbers(aTags[@"Spatial.CDMatrix"],			4);
	theDimension	= AVMNumbers(aTags[@"Spatial.ReferenceDimension"],	2);
	theQuality		= aTags[@"Spatial.Quality"];

	theCount = 0;
	for (NSString *theKey in aTags)
		if ([theKey hasPrefix:@"Spatial."])
			theCount++;
	if (theCount == 0)
		return @"The file has no tags for its place on the sky.";
	if ([theQuality isKindOfClass:[NSString class]] && [theQuality caseInsensitiveCompare:@"Position"] == NSOrderedSame)
		return @"The file's tags give only the image's position on the sky, not its scale.";
	if (theScale != nil)
	{
		theRho		= (theRotation != nil ? [theRotation[0] doubleValue] : 0.0) * M_PI / 180.0;
		aMatrix[0]	= -fabs([theScale[0] doubleValue]) * cos(theRho);	//	CD1_1 =  CDELT1 cos(CROTA2)
		aMatrix[1]	= -fabs([theScale[1] doubleValue]) * sin(theRho);	//	CD1_2 = -CDELT2 sin(CROTA2)
		aMatrix[2]	= -fabs([theScale[0] doubleValue]) * sin(theRho);	//	CD2_1 =  CDELT1 sin(CROTA2)
		aMatrix[3]	=  fabs([theScale[1] doubleValue]) * cos(theRho);	//	CD2_2 =  CDELT2 cos(CROTA2)
	}
	else
	if (theMatrix != nil)
	{
		aMatrix[0] = [theMatrix[0] doubleValue];
		aMatrix[1] = [theMatrix[1] doubleValue];
		aMatrix[2] = [theMatrix[2] doubleValue];
		aMatrix[3] = [theMatrix[3] doubleValue];
	}
	else
		return @"The file's tags don't give its scale on the sky.";

	if (theDimension != nil)
	{
		if ( ! ([theDimension[0] doubleValue] > 0.0 && [theDimension[1] doubleValue] > 0.0 && aWidth > 0 && aHeight > 0) )
			return @"The file's tags for its scale couldn't be read.";
		kx = aWidth  / [theDimension[0] doubleValue];	//	this image's pixels per pixel of the tagged image
		ky = aHeight / [theDimension[1] doubleValue];
		if ( ! (fabs(kx - ky) < 0.005 * (kx + ky)) )
			return [NSString stringWithFormat:@"The file's tags were made for an image of %.0f × %.0f pixels, so they don't fit this one.",
						[theDimension[0] doubleValue], [theDimension[1] doubleValue]];
		*aFactor = kx;
	}

	theDeterminant = aMatrix[0] * aMatrix[3] - aMatrix[1] * aMatrix[2];
	if ( ! (isfinite(theDeterminant) && theDeterminant != 0.0) )
		return @"The file's tags for its scale couldn't be read.";
	return nil;
}

NSString *DeepFieldReadSpatialTags(
	NSString		*aPath,
	unsigned int	aWidth,			//	the image's size in pixels
	unsigned int	aHeight,
	double			*anArcsecPerPx,	//	output
	double			*aNorthDegCCW,	//	output, north counterclockwise from up, NAN if not known
	bool			*aMirroredFlag)	//	output, east clockwise from north
{
	//	The scale and orientation that the image's AVM tags give (see SpatialMatrix()).
	//
	//	The tags' north agrees with the orientations measured from the releases' own figures for the
	//	fields whose files have them (SMACS 0723, 35.0 and 34.97 degrees;  JADES GOODS-South, 61.0
	//	and 61.48;  JADES GOODS-North, -61.3 and -61.32), and the XDF's file, cropped after it was
	//	tagged, is refused.
	double		m[4],
				k,
				a,			//	the CD matrix of this image, in degrees on the sky per pixel:  a b
				b,			//																  c d
				c,
				d,
				theDeterminant,
				nx,
				ny;
	NSString	*theError;

	*anArcsecPerPx	= 0.0;
	*aNorthDegCCW	= NAN;
	*aMirroredFlag	= false;

	theError = SpatialMatrix(ImageTags(aPath), aWidth, aHeight, m, &k);
	if (theError != nil)
		return theError;
	a = m[0] / k;
	b = m[1] / k;
	c = m[2] / k;
	d = m[3] / k;
	theDeterminant = a * d - b * c;

	//	North, where the second sky coordinate grows, is the pixel direction CD^-1 (0, 1) = (-b, a) / det.
	nx = -b / theDeterminant;
	ny =  a / theDeterminant;
	*anArcsecPerPx	= sqrt(fabs(theDeterminant)) * 3600.0;
	*aNorthDegCCW	= atan2(-nx, ny) * 180.0 / M_PI;
	*aMirroredFlag	= (theDeterminant > 0.0);
	return nil;
}

void DeepFieldSkyFromPlane(
	double	aRA0,		//	the tangent point, in degrees
	double	aDec0,
	double	aXi,		//	gnomonic (TAN) plane coordinates, in degrees:  east,
	double	anEta,		//		and north
	double	*aRA,		//	output, degrees, 0 to 360
	double	*aDec)		//	output, degrees
{
	//	The inverse gnomonic projection (FITS WCS paper II, TAN with the usual native pole).
	double	x	= aXi	* M_PI / 180.0,
			y	= anEta	* M_PI / 180.0,
			d0	= aDec0	* M_PI / 180.0,
			q	= cos(d0) - y * sin(d0);

	*aRA	= fmod(aRA0 + atan2(x, q) * 180.0 / M_PI + 720.0, 360.0);
	*aDec	= atan2(sin(d0) + y * cos(d0), sqrt(x * x + q * q)) * 180.0 / M_PI;
}

NSString *DeepFieldReadSkyMapping(
	NSString			*aPath,
	unsigned int		aWidth,		//	the image's size in pixels
	unsigned int		aHeight,
	DeepFieldSkyMapping	*aMapping)	//	output
{
	//	Since step C of the image-viewer plan:  where the image's pixels are on the sky, from its AVM tags:
	//	Spatial.ReferenceValue, the projection's tangent point, at Spatial.ReferencePixel, and the CD matrix
	//	(see SpatialMatrix()).  The tags' pixel coordinates are FITS's, from (1, 1) at the center of the
	//	bottom left pixel of the tagged image.  In a resized copy, a length kx = width / ReferenceDimension
	//	times as many pixels across (and ky up) spans the same angle.
	NSDictionary		*theTags	= ImageTags(aPath);
	NSString			*theError;
	NSArray<NSNumber *>	*theValue,
						*thePixel,
						*theDimension;
	id					theFrame,
						theProjection;
	double				m[4],
						k,
						kx,
						ky;

	aMapping->itsRA0		= NAN;
	aMapping->itsDec0		= NAN;
	aMapping->itsX0			= 0.0;
	aMapping->itsY0			= 0.0;
	aMapping->itsMatrix[0]	= aMapping->itsMatrix[1] = aMapping->itsMatrix[2] = aMapping->itsMatrix[3] = 0.0;

	theError = SpatialMatrix(theTags, aWidth, aHeight, m, &k);
	if (theError != nil)
		return theError;
	theFrame		= theTags[@"Spatial.CoordinateFrame"];
	theProjection	= theTags[@"Spatial.CoordsystemProjection"];
	theValue		= AVMNumbers(theTags[@"Spatial.ReferenceValue"],		2);
	thePixel		= AVMNumbers(theTags[@"Spatial.ReferencePixel"],		2);
	theDimension	= AVMNumbers(theTags[@"Spatial.ReferenceDimension"],	2);
	if (theValue == nil || thePixel == nil)
		return @"The file's tags don't give the image's place on the sky.";
	if ([theFrame isKindOfClass:[NSString class]]
	 && [theFrame caseInsensitiveCompare:@"ICRS"] != NSOrderedSame && [theFrame caseInsensitiveCompare:@"FK5"] != NSOrderedSame)
		return [NSString stringWithFormat:@"The file's tags give the image's place in the %@ frame, which the program doesn't read.", theFrame];
	if ([theProjection isKindOfClass:[NSString class]] && [theProjection caseInsensitiveCompare:@"TAN"] != NSOrderedSame)
		return [NSString stringWithFormat:@"The file's tags give the %@ projection, which the program doesn't read.", theProjection];

	kx = (theDimension != nil ? aWidth  / [theDimension[0] doubleValue] : 1.0);	//	(SpatialMatrix() checked them)
	ky = (theDimension != nil ? aHeight / [theDimension[1] doubleValue] : 1.0);
	aMapping->itsRA0		= [theValue[0] doubleValue];
	aMapping->itsDec0		= [theValue[1] doubleValue];
	aMapping->itsX0			= kx * ([thePixel[0] doubleValue] - 0.5);
	aMapping->itsY0			= aHeight - ky * ([thePixel[1] doubleValue] - 0.5);
	aMapping->itsMatrix[0]	=  m[0] / kx;	//	(FITS's y counts up, the view's down)
	aMapping->itsMatrix[1]	= -m[1] / ky;
	aMapping->itsMatrix[2]	=  m[2] / kx;
	aMapping->itsMatrix[3]	= -m[3] / ky;
	if ( ! (isfinite(aMapping->itsRA0) && fabs(aMapping->itsDec0) <= 90.0 && isfinite(aMapping->itsX0) && isfinite(aMapping->itsY0)) )
	{
		aMapping->itsRA0	= NAN;
		aMapping->itsDec0	= NAN;
		return @"The file's tags for its place on the sky couldn't be read.";
	}
	return nil;
}

NSString *DeepFieldReadSkyCenter(
	NSString		*aPath,
	unsigned int	aWidth,		//	the image's size in pixels
	unsigned int	aHeight,
	double			*aRA,		//	output, the image's center, degrees (ICRS or J2000), NAN if not known
	double			*aDec)		//	output
{
	//	Where the image's center is on the sky, from its AVM tags (see DeepFieldReadSkyMapping()).
	DeepFieldSkyMapping	theMapping;
	NSString			*theError;

	*aRA	= NAN;
	*aDec	= NAN;
	theError = DeepFieldReadSkyMapping(aPath, aWidth, aHeight, &theMapping);
	if (theError != nil)
		return theError;
	DeepFieldSkyOfPixel(&theMapping, 0.5 * aWidth, 0.5 * aHeight, aRA, aDec);
	if ( ! (isfinite(*aRA) && isfinite(*aDec)) )
	{
		*aRA	= NAN;
		*aDec	= NAN;
		return @"The file's tags for its place on the sky couldn't be read.";
	}
	return nil;
}

void DeepFieldCutoutSkyMapping(
	double				aRA,			//	the place asked for, degrees
	double				aDec,
	double				anArcsecPerPx,	//	see DeepFieldCutoutArcsecPerPixel()
	unsigned int		aWidth,
	unsigned int		aHeight,
	DeepFieldSkyMapping	*aMapping)		//	output
{
	//	A sky cutout's (see DeepFieldCutoutURL()):  hips2fits puts the tangent point, the place asked for,
	//	at FITS's pixel (width/2, height/2), north up and east to the left (its header for 200 x 100 pixels
	//	gave CRPIX 100, 50 and CDELT -s, +s;  test 8 checks other sizes), and its JPEG picture is its FITS
	//	image with the top row first.
	double	s	= anArcsecPerPx / 3600.0;

	aMapping->itsRA0		= aRA;
	aMapping->itsDec0		= aDec;
	aMapping->itsX0			= 0.5 * aWidth - 0.5;
	aMapping->itsY0			= aHeight - (0.5 * aHeight - 0.5);
	aMapping->itsMatrix[0]	= -s;
	aMapping->itsMatrix[1]	= 0.0;
	aMapping->itsMatrix[2]	= 0.0;
	aMapping->itsMatrix[3]	= -s;
}

bool DeepFieldPlaneFromSky(
	double	aRA0,		//	the tangent point, degrees
	double	aDec0,
	double	aRA,		//	a place on the sky, degrees
	double	aDec,
	double	*aXi,		//	output, gnomonic (TAN) plane coordinates, in degrees:  east,
	double	*anEta)		//		and north;  NAN if the place is 89 degrees or more from the tangent point
{
	//	The gnomonic projection (FITS WCS paper II, TAN), the inverse of DeepFieldSkyFromPlane().
	double	a	= (aRA - aRA0) * M_PI / 180.0,
			d	= aDec  * M_PI / 180.0,
			d0	= aDec0 * M_PI / 180.0,
			c	= sin(d0) * sin(d) + cos(d0) * cos(d) * cos(a);	//	the cosine of the place's angle from the tangent point

	if ( ! (c > 0.0175) )
	{
		*aXi	= NAN;
		*anEta	= NAN;
		return false;
	}
	*aXi	= cos(d) * sin(a) / c * 180.0 / M_PI;
	*anEta	= (cos(d0) * sin(d) - sin(d0) * cos(d) * cos(a)) / c * 180.0 / M_PI;
	return true;
}

bool DeepFieldPixelOfSky(
	const DeepFieldSkyMapping	*aMapping,
	double						aRA,	//	degrees
	double						aDec,
	double						*anX,	//	output, in the image (see DeepFieldSkyMapping), NAN if not on its plane
	double						*aY)
{
	const double	*m	= aMapping->itsMatrix;
	double			theXi,
					theEta,
					theDeterminant	= m[0] * m[3] - m[1] * m[2];

	if ( ! DeepFieldPlaneFromSky(aMapping->itsRA0, aMapping->itsDec0, aRA, aDec, &theXi, &theEta)
	 || ! (theDeterminant != 0.0 && isfinite(theDeterminant)) )
	{
		*anX	= NAN;
		*aY		= NAN;
		return false;
	}
	*anX	= aMapping->itsX0 + ( m[3] * theXi - m[1] * theEta) / theDeterminant;
	*aY		= aMapping->itsY0 + (-m[2] * theXi + m[0] * theEta) / theDeterminant;
	return true;
}

void DeepFieldSkyOfPixel(
	const DeepFieldSkyMapping	*aMapping,
	double						anX,	//	in the image (see DeepFieldSkyMapping)
	double						aY,
	double						*aRA,	//	output, degrees
	double						*aDec)
{
	const double	*m	= aMapping->itsMatrix;
	double			dx	= anX - aMapping->itsX0,
					dy	= aY  - aMapping->itsY0;

	DeepFieldSkyFromPlane(aMapping->itsRA0, aMapping->itsDec0, m[0] * dx + m[1] * dy, m[2] * dx + m[3] * dy, aRA, aDec);
}

double DeepFieldAngleBetween(
	double	aRA1,	//	degrees
	double	aDec1,
	double	aRA2,
	double	aDec2)
{
	//	The angle between two places on the sky, in degrees (the haversine formula, good at small angles).
	double	d1	= aDec1 * M_PI / 180.0,
			d2	= aDec2 * M_PI / 180.0,
			sd	= sin(0.5 * (d2 - d1)),
			sa	= sin(0.5 * (aRA2 - aRA1) * M_PI / 180.0),
			h	= sd * sd + cos(d1) * cos(d2) * sa * sa;

	return 2.0 * asin(sqrt(fmin(fmax(h, 0.0), 1.0))) * 180.0 / M_PI;
}

bool DeepFieldTransformBetween(
	const DeepFieldSkyMapping	*aFrom,
	const DeepFieldSkyMapping	*aTo,
	double						aX,			//	a point of the first image, in its pixels
	double						aY,
	double						aStep,		//	pixels of the first image
	double						aToWidth,	//	the second image's size, for the misfit at its corners
	double						aToHeight,
	CGAffineTransform			*aTransform,	//	output:  (x, y) of aFrom to (a x + c y + tx, b x + d y + ty) of aTo
	double						*aMisfit)		//	output
{
	//	Added December 2026 (step F of the image-viewer plan), for blinking.  Two gnomonic projections with
	//	different tangent points aren't related by an affine transform exactly:  for a field a degree across
	//	whose tangent point is half a degree from its center, the difference at its corners is about a
	//	quarter of a second of arc (test 8).  *aMisfit measures it.
	double			ra,
					dec,
					x[3],
					y[3],
					u,
					v,
					p,
					q;
	unsigned int	i;

	*aTransform	= CGAffineTransformIdentity;
	*aMisfit	= INFINITY;
	for (i = 0; i < 3; i++)
	{
		DeepFieldSkyOfPixel(aFrom, aX + (i == 1 ? aStep : 0.0), aY + (i == 2 ? aStep : 0.0), &ra, &dec);
		if ( ! DeepFieldPixelOfSky(aTo, ra, dec, &x[i], &y[i]) )
			return false;
	}
	*aTransform = CGAffineTransformMake((x[1] - x[0]) / aStep, (y[1] - y[0]) / aStep,
										(x[2] - x[0]) / aStep, (y[2] - y[0]) / aStep, 0.0, 0.0);
	aTransform->tx = x[0] - (aTransform->a * aX + aTransform->c * aY);
	aTransform->ty = y[0] - (aTransform->b * aX + aTransform->d * aY);

	//	the misfit at the second image's corners
	*aMisfit = 0.0;
	for (i = 0; i < 4; i++)
	{
		p = (i & 1) ? aToWidth  : 0.0;
		q = (i & 2) ? aToHeight : 0.0;
		DeepFieldSkyOfPixel(aTo, p, q, &ra, &dec);
		if ( ! DeepFieldPixelOfSky(aFrom, ra, dec, &u, &v) )
			return false;
		*aMisfit = fmax(*aMisfit, hypot(aTransform->a * u + aTransform->c * v + aTransform->tx - p,
										aTransform->b * u + aTransform->d * v + aTransform->ty - q));
	}
	return true;
}

void DeepFieldReadCredit(
	NSString	*aPath,
	NSString	**aTitle,	//	output, nil if the file has none
	NSString	**aCredit,	//	output, nil if the file has none
	NSString	**aTerms)	//	output, nil if the file has none
{
	NSDictionary	*theTags	= ImageTags(aPath);

	*aTitle		= theTags[@"dc:title"];
	*aCredit	= theTags[@"photoshop:Credit"];
	*aTerms		= theTags[@"xmpRights:UsageTerms"];
}

NSString *DeepFieldNorthText(
	double	aNorthDegCCW,
	bool	aMirroredFlag)
{
	double		n;
	NSString	*theText;

	if ( ! isfinite(aNorthDegCCW) )
		return @"north not known";
	n = remainder(aNorthDegCCW, 360.0);	//	from -180 to 180
	if (fabs(n) < 0.05)
		theText = @"north up";
	else
		theText = [NSString stringWithFormat:@"north %.1f° %@ from up", fabs(n), n > 0.0 ? @"counterclockwise" : @"clockwise"];
	return aMirroredFlag ? [theText stringByAppendingString:@", mirrored (east clockwise from north)"] : theText;
}


#pragma mark - sky cutouts

//	Added after version 6.2.1 (step B of the image-viewer plan):  a picture of any place on the sky, cut
//	from one of the sky maps (HiPS) of the Centre de Données astronomiques de Strasbourg (CDS) by its
//	hips2fits service, at the place typed as coordinates or found by name with its Sesame service or NED.
//	The picture is a gnomonic (TAN) projection, like the main view, with north up.

//	The server of the sky maps, which the tests may point to a folder of their own (a file URL).
NSString	*gDeepFieldSkyMapServer	= @"https://alasky.cds.unistra.fr";

//	The services that find a place by its name, in the order in which they are asked until one of them does (version 6.3.18):
//	Sesame at CDS, its mirror at the Inter-University Institute for Data Intensive Astronomy in South Africa, and the name lookup
//	of NED, the NASA/IPAC Extragalactic Database.  Sesame asks SIMBAD first, and NED and VizieR only when SIMBAD doesn't know the
//	name (SNV).  NED's own lookup needs nothing of CDS's, but it knows little of the Milky Way, and for a name that two galaxies
//	share, such as M 51, it gives the place between them.
//
//	CDS tells on its pages (notice of 7 December 2026) of a cybersecurity incident.  On 1 January 2027 its own Sesame sent every
//	question on to its mirror at Harvard, which sent it on to itself without an end.  The mirror in South Africa answered after
//	2 to 10 seconds, and NED within one.
static const struct
{
	const char	*itsAddress,	//	which the name follows
				*itsName;
	bool		itsNEDFlag;		//	It answers as NED does, not as Sesame.
}					gNameServices[NUM_NAME_SERVICES]	=
{
	{"https://cds.unistra.fr/cgi-bin/nph-sesame/SNV?",			"Sesame",			false},
	{"https://vizier.idia.ac.za/viz-bin/nph-sesame/SNV?",		"Sesame's mirror",	false},	//	(the one in South Africa)
	{"https://ned.ipac.caltech.edu/srs/ObjectLookup?name=",		"NED",				true}
};
static unsigned int	gNameService	= 0;	//	the one of Sesame's that found a place last, which is asked first

#define NAME_TIME_LIMIT		20.0	//	seconds without an answer, before the next one is asked
#define CUTOUT_TIME_LIMIT	120.0	//	(a large cutout takes CDS a while)

//	The credits are the copyright and acknowledgment that the maps' records at CDS gave on 13 December
//	2026 (read by test 7 on GitHub's Mac), shortened as DeepFieldReadSkyMapRecord() shortens them;  the
//	record read when the cutout is made is used instead, when it gives either.
const DeepFieldSkyMap	gDeepFieldSkyMaps[NUM_DEEP_FIELD_SKY_MAPS] =
{
	{
		"Euclid, quick release Q1, color (three deep fields, 65 square degrees)",
		"Euclid Q1",
		"CDS/P/Euclid/Q1/color",
		"Data from ESA Euclid/Euclid Consortium/NASA/Q1-2025. Licences: CC BY-NC 3.0 IGO for Euclid Q1 data;  "
		"This work has made use of the Euclid Q1 data from the Euclid mission of the European Space Agency (ESA), 2025, "
		"https://doi.org/10.57780/esa-2853f3b"
	},
	{
		"Webb, COSMOS-Web DR1, NIRCam color (the COSMOS field)",
		"Webb COSMOS-Web",
		"CDS/P/COSMOS-Web/DR1/NIRCam/color",
		"Please cite COSMOS-Web overview paper (https://ui.adsabs.harvard.edu/abs/2023ApJ...954...31C/abstract) and "
		"NIRCam imaging paper (https://arxiv.org/abs/2506.03256). COSMOS-Web was supported by NASA grant JWST-GO-01727 "
		"awarded by the Space Telescope Science Institute"
	},
	{
		"Rubin, First Look, color (Virgo cluster, Trifid and Lagoon Nebulae)",
		"Rubin First Look",
		"CDS/P/Rubin/FirstLook",
		"RubinObs/NOIRLab/SLAC/NSF/DOE/AURA"
	},
	{
		"DESI Legacy Imaging Surveys DR10, color",
		"Legacy Surveys DR10",
		"CDS/P/DESI-Legacy-Surveys/DR10/color",
		"DESI Imaging Legacy Surveys;  https://www.legacysurvey.org/acknowledgment/"
	},
	{
		"Digitized Sky Survey 2, color (the whole sky)",
		"DSS2",
		"CDS/P/DSS2/color",
		"Digitized Sky Survey - STScI/NASA, Colored & Healpixed by CDS;  "
		"The Digitized Sky Surveys were produced at the Space Telescope Science Institute under U.S. Government grant NAG W-2166"
	}
};

static bool ReadWholeNumber(NSString *aText, double *aValue)
{
	NSScanner	*theScanner	= [NSScanner scannerWithString:aText];

	return [theScanner scanDouble:aValue] && [theScanner isAtEnd] && isfinite(*aValue);
}

bool DeepFieldParseSkyPosition(
	NSString	*aText,
	double		*aRA,		//	output, degrees, 0 to 360
	double		*aDec,		//	output, degrees
	NSString	**anError)	//	output, nil unless the text looks like coordinates that can't be read
{
	//	A place typed as coordinates (ICRS or J2000):  two numbers in degrees, "53.1623 -27.7914", or right
	//	ascension in hours, minutes and seconds and declination in degrees, minutes and seconds,
	//	"3 32 39.0 -27 47 29.1", "3h32m39s -27d47m29s", "03:32:39 -27:47:29" or with degree, minute and
	//	second signs.  A right ascension written with an h or with colons, or as three numbers, is in hours.
	//	Returns false with *anError nil when the text isn't coordinates (it's a name, which begins with a
	//	letter or has letters other than h, m, s and d in it).
	NSString				*theText,
							*theSigns	= @"0123456789.+-",
							*theAllowed	= @"0123456789.+-,:hmsdHMSD°′″'\" \t";
	NSMutableString			*theNumbers;
	NSArray<NSString *>		*theTokens;
	NSMutableArray<NSNumber *>	*theValues	= [NSMutableArray array];
	bool					theHoursFlag;
	NSUInteger				i;
	double					x,
							theRA,
							theDec,
							theSign;
	NSString				*theHelp	= @"Type the place as two numbers in degrees, such as 53.16 -27.79, or in hours and degrees, "
										  @"such as 3 32 39 -27 47 29, or type its name.";

	*aRA		= NAN;
	*aDec		= NAN;
	*anError	= nil;
	theText = [[[[aText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
				stringByReplacingOccurrencesOfString:@"−" withString:@"-"]
				stringByReplacingOccurrencesOfString:@"–" withString:@"-"]
				stringByReplacingOccurrencesOfString:@"—" withString:@"-"];
	if ([theText length] == 0)
	{
		*anError = theHelp;
		return false;
	}
	if ([theSigns rangeOfString:[theText substringToIndex:1]].location == NSNotFound)
		return false;	//	a name
	for (i = 0; i < [theText length]; i++)
		if ([theAllowed rangeOfString:[theText substringWithRange:NSMakeRange(i, 1)]].location == NSNotFound)
			return false;	//	a name, such as 3C 273

	theHoursFlag	= ([theText rangeOfString:@"h" options:NSCaseInsensitiveSearch].location != NSNotFound
					|| [theText rangeOfString:@":"].location != NSNotFound);
	theNumbers		= [NSMutableString stringWithString:theText];
	for (NSString *theMark in @[@",", @":", @"h", @"m", @"s", @"d", @"H", @"M", @"S", @"D", @"°", @"′", @"″", @"'", @"\"", @"\t"])
		[theNumbers replaceOccurrencesOfString:theMark withString:@" " options:0 range:NSMakeRange(0, [theNumbers length])];
	theTokens = [[theNumbers componentsSeparatedByString:@" "] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"length > 0"]];
	for (NSString *theToken in theTokens)
	{
		if ( ! ReadWholeNumber(theToken, &x) )
		{
			*anError = theHelp;
			return false;
		}
		[theValues addObject:@(x)];
	}

	if ([theValues count] == 2)
	{
		theRA	= [theValues[0] doubleValue] * (theHoursFlag ? 15.0 : 1.0);
		theDec	= [theValues[1] doubleValue];
	}
	else
	if ([theValues count] == 6)
	{
		for (i = 1; i < 6; i++)
			if (i != 3 && ! ([theValues[i] doubleValue] >= 0.0 && [theValues[i] doubleValue] < 60.0 && ! [theTokens[i] hasPrefix:@"-"] && ! [theTokens[i] hasPrefix:@"+"]))
			{
				*anError = @"Minutes and seconds must be from 0 to 60.";
				return false;
			}
		if ([theTokens[0] hasPrefix:@"-"] || ! ([theValues[0] doubleValue] < 24.0))
		{
			*anError = @"A right ascension in hours must be from 0 to 24.";
			return false;
		}
		theSign	= ([theTokens[3] hasPrefix:@"-"] ? -1.0 : 1.0);
		theRA	= 15.0 * ([theValues[0] doubleValue] + [theValues[1] doubleValue] / 60.0 + [theValues[2] doubleValue] / 3600.0);
		theDec	= theSign * (fabs([theValues[3] doubleValue]) + [theValues[4] doubleValue] / 60.0 + [theValues[5] doubleValue] / 3600.0);
	}
	else
	{
		*anError = theHelp;
		return false;
	}

	if ( ! (theRA >= 0.0 && theRA < 360.0) )
	{
		*anError = (theHoursFlag ? @"A right ascension in hours must be from 0 to 24." : @"A right ascension in degrees must be from 0 to 360.");
		return false;
	}
	if ( ! (theDec >= -90.0 && theDec <= 90.0) )
	{
		*anError = @"A declination must be from -90 to 90 degrees.";
		return false;
	}
	*aRA	= theRA;
	*aDec	= theDec;
	return true;
}

NSString *DeepFieldPositionText(
	double	aRA,	//	degrees
	double	aDec)
{
	//	"3h 32m 39.0s, -27° 47′ 29″", rounded to a tenth of a second of time and a second of arc.
	double	theTenths	= round(fmod(aRA + 360.0, 360.0) / 15.0 * 36000.0),
			theSeconds	= round(fabs(aDec) * 3600.0);
	long	h,
			m,
			d,
			n;

	if (theTenths >= 864000.0)
		theTenths -= 864000.0;
	h = (long) (theTenths / 36000.0);
	m = (long) ((theTenths - 36000.0 * h) / 600.0);
	d = (long) (theSeconds / 3600.0);
	n = (long) ((theSeconds - 3600.0 * d) / 60.0);
	return [NSString stringWithFormat:@"%ldh %02ldm %04.1fs, %@%ld° %02ld′ %02ld″",
				h, m, (theTenths - 36000.0 * h - 600.0 * m) / 10.0,
				aDec < 0.0 && theSeconds > 0.0 ? @"−" : @"+", d, n, (long) (theSeconds - 3600.0 * d - 60.0 * n)];
}

static NSString *QueryText(NSString *aText)
{
	//	The text, percent-encoded but for letters, digits and - . _ ~
	NSMutableCharacterSet	*theAllowed	= [NSMutableCharacterSet alphanumericCharacterSet];

	[theAllowed formIntersectionWithCharacterSet:[NSCharacterSet characterSetWithRange:NSMakeRange(0, 128)]];
	[theAllowed addCharactersInString:@"-._~"];
	return [aText stringByAddingPercentEncodingWithAllowedCharacters:theAllowed];
}

NSURL *DeepFieldNameURL(
	NSString		*aName,
	unsigned int	aService)	//	one of gNameServices[]
{
	return [NSURL URLWithString:[@(gNameServices[aService % NUM_NAME_SERVICES].itsAddress) stringByAppendingString:QueryText(aName)]];
}

bool DeepFieldReadSesameAnswer(
	NSString	*anAnswer,
	double		*aRA,	//	output, degrees
	double		*aDec)	//	output
{
	//	Sesame's plain-text answer, whose line "%J ra dec = ..." gives the position in degrees, as astropy reads it
	//	(SkyCoord.from_name()).
	NSScanner	*theScanner;
	double		theRA,
				theDec;

	*aRA	= NAN;
	*aDec	= NAN;
	for (NSString *theLine in [anAnswer componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]])
		if ([theLine hasPrefix:@"%J "])
		{
			theScanner = [NSScanner scannerWithString:[theLine substringFromIndex:3]];
			if ([theScanner scanDouble:&theRA] && [theScanner scanDouble:&theDec]
			 && theRA >= 0.0 && theRA <= 360.0 && theDec >= -90.0 && theDec <= 90.0)
			{
				*aRA	= fmod(theRA, 360.0);
				*aDec	= theDec;
				return true;
			}
		}
	return false;
}

static bool ReadNEDLookup(
	NSData	*anAnswer,
	double	*aRA,			//	output, degrees
	double	*aDec,			//	output
	bool	*anAnswerFlag)	//	output
{
	//	NED's answer as JSON, whose "Preferred" has the "Position" with "RA" and "Dec" in degrees when its "ResultCode" is 3.
	//	The codes 0 to 2 are for what isn't a name, a name of several objects, and a name that NED doesn't know
	//	(https://ned.ipac.caltech.edu/Documents/Guides/Interface/ObjectLookup, read 1 January 2027).
	id		theAnswer	= (anAnswer != nil ? [NSJSONSerialization JSONObjectWithData:anAnswer options:0 error:NULL] : nil),
			theObject,
			thePosition,
			theRA,
			theDec;

	if ( ! [theAnswer isKindOfClass:[NSDictionary class]] || ! [theAnswer[@"ResultCode"] isKindOfClass:[NSNumber class]])
		return false;
	*anAnswerFlag	= true;
	theObject		= theAnswer[@"Preferred"];
	thePosition		= ([theObject	isKindOfClass:[NSDictionary class]]	? theObject[@"Position"]	: nil);
	theRA			= ([thePosition	isKindOfClass:[NSDictionary class]]	? thePosition[@"RA"]		: nil);
	theDec			= ([thePosition	isKindOfClass:[NSDictionary class]]	? thePosition[@"Dec"]		: nil);
	if ( ! [theRA isKindOfClass:[NSNumber class]] || ! [theDec isKindOfClass:[NSNumber class]]
	 || ! ([theRA doubleValue] >= 0.0 && [theRA doubleValue] <= 360.0 && fabs([theDec doubleValue]) <= 90.0))
		return false;
	*aRA	= fmod([theRA doubleValue], 360.0);
	*aDec	= [theDec doubleValue];
	return true;
}

bool DeepFieldReadNameAnswer(
	NSData			*anAnswer,
	unsigned int	aService,		//	one of gNameServices[], which gave it
	double			*aRA,			//	output, degrees
	double			*aDec,			//	output
	bool			*anAnswerFlag)	//	output:  true for an answer of that service, if only that it knows no such place, and false
									//				for anything else, such as a page that says that it's away
{
	NSString	*theText;

	*aRA			= NAN;
	*aDec			= NAN;
	*anAnswerFlag	= false;
	if (gNameServices[aService % NUM_NAME_SERVICES].itsNEDFlag)
		return ReadNEDLookup(anAnswer, aRA, aDec, anAnswerFlag);
	theText = (anAnswer != nil ? [[NSString alloc] initWithData:anAnswer encoding:NSUTF8StringEncoding] : nil);
	theText = [theText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	*anAnswerFlag = ([theText hasPrefix:@"#"] || [theText hasPrefix:@"%"]);
	return DeepFieldReadSesameAnswer(theText, aRA, aDec);
}

NSURL *DeepFieldSkyMapRecordURL(
	NSString	*aMap)
{
	//	The map's record (its properties) from CDS's MocServer, as JSON.
	return [NSURL URLWithString:[NSString stringWithFormat:@"%@/MocServer/query?ID=%@&get=record&fmt=json",
								gDeepFieldSkyMapServer, QueryText(aMap)]];
}

static NSString *ShortText(NSString *aText)
{
	//	A record's text as one line, and when longer than 300 characters its first sentence (DSS2's
	//	acknowledgment runs to 1,500;  its first sentence is the one usually quoted), or else its first
	//	300 characters.  A sentence ends at a period after a word without periods of its own (not "U.S.").
	NSString	*theText	= [[[aText componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
								filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"length > 0"]] componentsJoinedByString:@" "];
	NSArray		*theWords;
	NSUInteger	i,
				n	= 0;

	if ([theText length] <= 300)
		return theText;
	theWords = [theText componentsSeparatedByString:@" "];
	for (i = 0; i < [theWords count]; i++)
	{
		NSString	*w	= [theWords objectAtIndex:i];

		n += [w length] + 1;
		if (n > 301)
			break;
		if ([w hasSuffix:@"."] && [w length] > 1
		 && [[w substringToIndex:[w length] - 1] rangeOfString:@"."].location == NSNotFound)
			return [[theWords subarrayWithRange:NSMakeRange(0, i + 1)] componentsJoinedByString:@" "];
	}
	return [[theText substringToIndex:299] stringByAppendingString:@"\u2026"];
}

static NSString *RecordText(id aValue)
{
	if ([aValue isKindOfClass:[NSArray class]])
		aValue = [(NSArray *) aValue componentsJoinedByString:@"  "];
	return [aValue isKindOfClass:[NSString class]] && [aValue length] > 0 ? aValue : nil;
}

NSString *DeepFieldReadSkyMapRecord(
	NSData		*aRecord,	//	the MocServer's answer
	NSString	*aMap,		//	the map's identifier
	NSString	**aTitle,	//	output, nil if not given
	NSString	**aCredit)	//	output, the copyright and acknowledgment, nil if not given
{
	//	Returns nil, or the reason the record can't be read:  the MocServer lists no map with that identifier.
	//	The answer is a list of records as JSON, or the properties as lines "key = value".
	id					theList;
	NSMutableDictionary	*theRecord	= nil;
	NSString			*theText,
						*theCopyright,
						*theAck;
	NSRange				r;

	*aTitle		= nil;
	*aCredit	= nil;
	theList = [NSJSONSerialization JSONObjectWithData:aRecord options:0 error:NULL];
	if ([theList isKindOfClass:[NSDictionary class]])
		theList = @[theList];
	if ([theList isKindOfClass:[NSArray class]])
	{
		for (id theItem in theList)
			if ([theItem isKindOfClass:[NSDictionary class]]
			 && ([RecordText(theItem[@"ID"]) isEqualToString:aMap] || ([theList count] == 1 && theItem[@"ID"] == nil)))
				theRecord = [theItem mutableCopy];
	}
	else
	{
		theText = [[NSString alloc] initWithData:aRecord encoding:NSUTF8StringEncoding];
		for (NSString *theLine in [theText componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]])
		{
			r = [theLine rangeOfString:@"="];
			if (r.location == NSNotFound || [theLine hasPrefix:@"#"])
				continue;
			if (theRecord == nil)
				theRecord = [NSMutableDictionary dictionary];
			theRecord[[[theLine substringToIndex:r.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]]
				= [[theLine substringFromIndex:r.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
		}
		if (theRecord != nil && RecordText(theRecord[@"ID"]) != nil && ! [RecordText(theRecord[@"ID"]) isEqualToString:aMap])
			theRecord = nil;
	}
	if (theRecord == nil)
		return [NSString stringWithFormat:@"CDS lists no sky map with the identifier %@.", aMap];

	*aTitle			= RecordText(theRecord[@"obs_title"]);
	theCopyright	= RecordText(theRecord[@"obs_copyright"]);
	theAck			= RecordText(theRecord[@"obs_ack"]);
	if (theCopyright != nil)
		theCopyright = ShortText(theCopyright);
	if (theAck != nil)
		theAck = ShortText(theAck);
	if (theCopyright != nil && theAck != nil && ! [theAck isEqualToString:theCopyright])
		*aCredit = [NSString stringWithFormat:@"%@;  %@", theCopyright, theAck];
	else
		*aCredit = (theCopyright != nil ? theCopyright : theAck);
	return nil;
}

NSURL *DeepFieldCutoutURL(
	NSString		*aMap,			//	the sky map's identifier, such as CDS/P/DSS2/color
	double			aRA,			//	the center, degrees
	double			aDec,
	double			aFieldOfView,	//	degrees across the larger side
	unsigned int	aWidth,			//	pixels
	unsigned int	aHeight)
{
	//	hips2fits's address for a JPEG picture (https://alasky.cds.unistra.fr/hips-image-services/hips2fits):
	//	a gnomonic projection with north up, whose larger side spans aFieldOfView.
	return [NSURL URLWithString:[NSString stringWithFormat:
		@"%@/hips-image-services/hips2fits?hips=%@&width=%u&height=%u&fov=%.10g&projection=TAN&coordsys=icrs&rotation_angle=0&ra=%.8f&dec=%.8f&format=jpg",
		gDeepFieldSkyMapServer, QueryText(aMap), aWidth, aHeight, aFieldOfView, aRA, aDec]];
}

NSString *DeepFieldCheckCutout(
	NSData			*aData,
	unsigned int	aWidth,
	unsigned int	aHeight)
{
	//	Returns nil, or why the answer isn't the picture asked for:  it isn't a JPEG image of that size, or
	//	it's black all over (the map has nothing there).
	const unsigned char	*b			= [aData bytes];
	CGImageSourceRef	theSource;
	CGImageRef			theImage	= NULL;
	NSDictionary		*theProperties	= nil;
	CGColorSpaceRef		theColorSpace;
	CGContextRef		theContext;
	unsigned char		*p;
	size_t				w,
						h,
						i,
						theBlack	= 0;

	if ([aData length] < 4 || b[0] != 0xFF || b[1] != 0xD8 || b[2] != 0xFF)
		return @"CDS's answer isn't a JPEG picture.";
	theSource = CGImageSourceCreateWithData((__bridge CFDataRef) aData, NULL);
	if (theSource != NULL)
	{
		theProperties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(theSource, 0, NULL));
		theImage = CGImageSourceCreateThumbnailAtIndex(theSource, 0, (__bridge CFDictionaryRef)
					@{(__bridge NSString *) kCGImageSourceCreateThumbnailFromImageAlways: @YES,
					  (__bridge NSString *) kCGImageSourceThumbnailMaxPixelSize: @512});
		CFRelease(theSource);
	}
	if ([theProperties[(__bridge NSString *) kCGImagePropertyPixelWidth ] unsignedIntValue] != aWidth
	 || [theProperties[(__bridge NSString *) kCGImagePropertyPixelHeight] unsignedIntValue] != aHeight
	 || theImage == NULL)
	{
		if (theImage != NULL)
			CGImageRelease(theImage);
		return [NSString stringWithFormat:@"CDS's picture isn't the size asked for, %u × %u pixels.", aWidth, aHeight];
	}

	//	Black all over:  the map has no picture there.  (A picture of the sky, however dark, has stars,
	//	galaxies or noise in more than half a percent of it.)
	w = CGImageGetWidth(theImage);
	h = CGImageGetHeight(theImage);
	theColorSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	theContext		= CGBitmapContextCreate(NULL, w, h, 8, 4 * w, theColorSpace, (CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	CGColorSpaceRelease(theColorSpace);
	if (theContext != NULL)
	{
		CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, w, h), theImage);
		p = CGBitmapContextGetData(theContext);
		for (i = 0; i < w * h; i++, p += 4)
			if (p[0] == 0 && p[1] == 0 && p[2] == 0)
				theBlack++;
		CGContextRelease(theContext);
	}
	CGImageRelease(theImage);
	if (theBlack > 0.995 * w * h)
		return @"The sky map has no picture at this place:  the cutout came back black.  "
			   @"Some maps cover only a few small parts of the sky.";
	return nil;
}

double DeepFieldCutoutArcsecPerPixel(
	double			aFieldOfView,	//	degrees across the larger side, as asked of hips2fits
	unsigned int	aWidth,			//	pixels
	unsigned int	aHeight)
{
	//	The scale at the picture's center.  hips2fits applies its fov to the larger side, as the angle
	//	that the side spans:  its FITS header's CDELT is 2 tan(fov/2) / pixels (test 7 checks this against
	//	a FITS cutout;  0.10102792 degree a pixel for 20 degrees over 200 pixels, on 13 December 2026).
	return 2.0 * tan(0.5 * aFieldOfView * M_PI / 180.0) / (aWidth >= aHeight ? aWidth : aHeight) * (180.0 / M_PI) * 3600.0;
}

static NSString *AnswerExcerpt(NSData *aData)
{
	//	The start of a server's answer, as one line of plain text, for an error message.
	NSString	*theText	= [[NSString alloc] initWithData:aData encoding:NSUTF8StringEncoding];
	NSRegularExpression	*theTags	= [NSRegularExpression regularExpressionWithPattern:@"<[^>]*>|\\s+" options:0 error:NULL];

	if (theText == nil)
		return @"";
	theText = [[theTags stringByReplacingMatchesInString:theText options:0 range:NSMakeRange(0, [theText length]) withTemplate:@" "]
				stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	return [theText length] > 300 ? [[theText substringToIndex:300] stringByAppendingString:@"…"] : theText;
}

@implementation DeepFieldCutoutRequest
{
	NSURLSession			*itsSession;
	NSURLSessionDataTask	*itsTask;
	bool					itsCancelledFlag;
	unsigned int			itsFirstNameService;	//	which it asks first (version 6.3.18)
	void					(^itsStatus)(NSString *aStatus);
	void					(^itsCompletion)(NSString *anError);
}

- (instancetype)initWithMap:(NSString *)aMap place:(NSString *)aPlace fieldOfView:(double)aFieldOfView
					  width:(unsigned int)aWidth height:(unsigned int)aHeight
{
	self = [super init];
	if (self != nil)
	{
		_map			= [aMap copy];
		_place			= [aPlace copy];
		_fieldOfView	= aFieldOfView;
		_width			= aWidth;
		_height			= aHeight;
		_ra				= NAN;
		_dec			= NAN;
	}
	return self;
}

- (void)load:(NSURL *)aURL within:(NSTimeInterval)aTimeLimit then:(void (^)(NSData *aData, NSInteger aStatus, NSString *anError))aNext
{
	//	The answer at aURL, on the main queue:  its bytes and HTTP status, or why there's none.  aTimeLimit is how long
	//	nothing may come, in seconds.
	__weak DeepFieldCutoutRequest	*theRequest	= self;
	void							(^theDone)(NSData *, NSInteger, NSString *) =
	^(NSData *aData, NSInteger aStatus, NSString *anError)
	{
		dispatch_async(dispatch_get_main_queue(),
		^{
			DeepFieldCutoutRequest	*r	= theRequest;

			if (r != nil && ! r->itsCancelledFlag)
				aNext(aData, aStatus, anError);
		});
	};
	NSURLSessionConfiguration	*theConfiguration;
	NSURLRequest				*theURLRequest;

	[_requested addObject:aURL];
	if (_loader != nil)
	{
		_loader(aURL, theDone);
		return;
	}
	if (itsSession == nil)
	{
		theConfiguration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
		[theConfiguration setTimeoutIntervalForRequest:CUTOUT_TIME_LIMIT];
		itsSession = [NSURLSession sessionWithConfiguration:theConfiguration];
	}
	theURLRequest = [NSURLRequest requestWithURL:aURL cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:aTimeLimit];
	itsTask = [itsSession dataTaskWithRequest:theURLRequest completionHandler:^(NSData *aData, NSURLResponse *aResponse, NSError *anError)
	{
		theDone(aData, [aResponse isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *) aResponse statusCode] : 200,
				anError != nil ? [anError localizedDescription] : nil);
	}];
	[itsTask resume];
}

- (void)startWithStatus:(void (^)(NSString *aStatus))aStatus completion:(void (^)(NSString *anError))aCompletion
{
	NSString	*theError;
	double		theRA,
				theDec;

	itsStatus		= [aStatus copy];
	itsCompletion	= [aCompletion copy];
	_requested		= [NSMutableArray array];
	if (DeepFieldParseSkyPosition(_place, &theRA, &theDec, &theError))
	{
		_ra		= theRA;
		_dec	= theDec;
		[self readRecord];
	}
	else
	if (theError != nil)
		[self finish:theError];
	else
		[self findPlace];
}

- (void)status:(NSString *)aStatus
{
	if (itsStatus != nil)
		itsStatus(aStatus);
}

- (void)finish:(NSString *)anError
{
	void	(^theCompletion)(NSString *)	= itsCompletion;

	itsCompletion	= nil;
	itsStatus		= nil;
	[itsSession finishTasksAndInvalidate];
	itsSession		= nil;
	if (theCompletion != nil)
		theCompletion(anError);
}

- (void)findPlace
{
	//	A name, which Sesame or NED finds.
	itsFirstNameService = gNameService;
	[self askNameService:0 answered:false error:nil];
}

- (void)askNameService:(unsigned int)aNumAsked answered:(bool)anAnsweredFlag error:(NSString *)anError
{
	//	When a service can't be reached, or doesn't know the name, the next one is asked (version 6.3.18).  aNumAsked of them
	//	have been asked so far, anAnsweredFlag says whether any has answered, and anError why the first that didn't has not.
	const unsigned int	theService	= (aNumAsked == 0 ? itsFirstNameService : aNumAsked <= itsFirstNameService ? aNumAsked - 1 : aNumAsked);

	if (aNumAsked >= NUM_NAME_SERVICES)
	{
		if (anAnsweredFlag)
			[self finish:[NSString stringWithFormat:@"Found no place called “%@”.  "
													@"Check its spelling (such as M 51, NGC 1365 or Abell 2744), or type its coordinates.", _place]];
		else
			[self finish:[NSString stringWithFormat:@"The services that find places by name couldn't be reached (%@).  "
													@"Type the place's coordinates instead, or try again later.", anError]];
		return;
	}
	[self status:[NSString stringWithFormat:@"Finding “%@” with %s…", _place, gNameServices[theService].itsName]];
	[self load:DeepFieldNameURL(_place, theService) within:NAME_TIME_LIMIT then:^(NSData *aData, NSInteger aStatus, NSString *aNewError)
	{
		double		theRA,
					theDec;
		bool		theAnswerFlag	= false;
		NSString	*theError;

		if (aNewError == nil && aStatus == 200 && DeepFieldReadNameAnswer(aData, theService, &theRA, &theDec, &theAnswerFlag))
		{
			if ( ! gNameServices[theService].itsNEDFlag)
				gNameService = theService;
			self->_ra	= theRA;
			self->_dec	= theDec;
			[self readRecord];
			return;
		}
		theError = (aNewError != nil ? aNewError : aStatus != 200 ? [NSString stringWithFormat:@"HTTP status %ld", (long) aStatus] : @"no proper answer came");
		[self askNameService:aNumAsked + 1 answered:(anAnsweredFlag || theAnswerFlag) error:(anError != nil ? anError : theError)];
	}];
}

- (void)readRecord
{
	//	The map's record, for its title and credit, and to know that the map exists.  A record that
	//	can't be had isn't an error:  hips2fits answers for itself.
	[self status:@"Reading the sky map's record at CDS…"];
	[self load:DeepFieldSkyMapRecordURL(_map) within:CUTOUT_TIME_LIMIT then:^(NSData *aData, NSInteger aStatus, NSString *anError)
	{
		NSString	*theError,
					*theTitle,
					*theCredit;

		if (anError == nil && aStatus == 200 && aData != nil)
		{
			theError = DeepFieldReadSkyMapRecord(aData, self->_map, &theTitle, &theCredit);
			if (theError != nil)
			{
				[self finish:theError];
				return;
			}
			self->_mapTitle	= theTitle;
			self->_credit	= theCredit;
		}
		[self cutOut];
	}];
}

- (void)cutOut
{
	[self status:[NSString stringWithFormat:@"Asking CDS for the picture, %u × %u pixels…", _width, _height]];
	[self load:DeepFieldCutoutURL(_map, _ra, _dec, _fieldOfView, _width, _height) within:CUTOUT_TIME_LIMIT then:^(NSData *aData, NSInteger aStatus, NSString *anError)
	{
		NSString	*theError;

		if (anError != nil)
			[self finish:[NSString stringWithFormat:@"CDS's hips2fits service couldn't be reached (%@).  Try again later.", anError]];
		else
		if (aStatus != 200)
			[self finish:[NSString stringWithFormat:@"CDS's hips2fits service couldn't make the picture (HTTP status %ld).  %@",
													(long) aStatus, AnswerExcerpt(aData)]];
		else
		if ((theError = DeepFieldCheckCutout(aData, self->_width, self->_height)) != nil)
			[self finish:theError];
		else
		{
			self->_picture = aData;
			[self finish:nil];
		}
	}];
}

- (void)cancel
{
	itsCancelledFlag	= true;
	itsCompletion		= nil;
	itsStatus			= nil;
	[itsTask cancel];
	[itsSession invalidateAndCancel];
	itsSession			= nil;
}

@end


#pragma mark - redshift marks

//	Added December 2026 (step C of the image-viewer plan):  marks on a field for the objects that NED, the
//	NASA/IPAC Extragalactic Database, gives a redshift, fetched on request from its table service (TAP,
//	https://ned.ipac.caltech.edu/Documents/Guides/Interface/TAP), whose table NEDTAP.objdir has every
//	object's position (ra, dec, degrees J2000), preferred redshift z, type (prefphytype) and the redshift's
//	flag (zflag):  the technique, the method and "?" for an uncertain value (NED's guide to its database,
//	read 13 December 2026;  the columns as its table service lists them, seen in test 8 on GitHub's Mac).

NSString	*gDeepFieldRedshiftServer	= @"https://ned.ipac.caltech.edu",
			*gDeepFieldRedshiftCredit	= @"This research has made use of the NASA/IPAC Extragalactic Database (NED), "
										  @"which is operated by the Jet Propulsion Laboratory, California Institute of Technology, "
										  @"under contract with the National Aeronautics and Space Administration.";

@implementation DeepFieldMark

- (instancetype)initWithRA:(double)aRA dec:(double)aDec redshift:(double)aRedshift
					  name:(NSString *)aName type:(NSString *)aType flag:(NSString *)aFlag
{
	self = [super init];
	if (self != nil)
	{
		_ra				= aRA;
		_dec			= aDec;
		_z				= aRedshift;
		_name			= (aName != nil ? [aName copy] : @"");
		_type			= (aType != nil ? [aType copy] : @"");
		_flag			= (aFlag != nil ? [aFlag copy] : @"");
		_spectroscopic	= DeepFieldRedshiftIsSpectroscopic(_flag);
		_x				= NAN;
		_y				= NAN;
	}
	return self;
}

@end

bool DeepFieldRedshiftIsSpectroscopic(
	NSString	*aFlag)
{
	//	NED's flag for a spectroscopic redshift that its authors don't call uncertain:  the technique S and
	//	a method, without "?".  (Of NED's older flags, SPEC was spectroscopic and SED a fit to the spectral
	//	energy distribution.)
	NSString	*f	= [[aFlag stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] uppercaseString];

	return [f isEqualToString:@"SPEC"] || ([f length] == 3 && [f hasPrefix:@"S"] && ! [f isEqualToString:@"SED"]);
}

NSString *DeepFieldRedshiftFlagText(
	NSString	*aFlag)
{
	//	NED's redshift flag in words (NED's guide to its database, read 13 December 2026):  the technique,
	//	the method where the guide names it, and "uncertain" for a value that its authors call uncertain.
	NSDictionary<NSString *, NSString *>	*theTechniques	= @{
		@"S":	@"spectroscopic",		@"P":	@"photometric",		@"M":	@"modeled",
		@"L":	@"several techniques",	@"I":	@"inferred",		@"U":	@"technique not stated"	},
											*theMethods		= @{
		@"1L":	@"one spectral line",	@"LS":	@"several spectral lines",
		@"SE":	@"spectral energy distribution",	@"ST":	@"statistical"	};
	NSString	*theFlag	= [aFlag stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]],
				*f			= [theFlag uppercaseString],
				*theTechnique,
				*theMethod;
	bool		theUncertainFlag	= [f hasSuffix:@"?"];

	if ([f length] == 0)
		return @"no flag";
	if (theUncertainFlag)
		f = [f substringToIndex:[f length] - 1];
	theTechnique	= ([f length] == 3 ? theTechniques[[f substringToIndex:1]] : nil);
	theMethod		= ([f length] == 3 ? theMethods[[f substringFromIndex:1]] : nil);
	if (theTechnique == nil)
		return [NSString stringWithFormat:@"NED's flag %@", theFlag];
	return [NSString stringWithFormat:@"NED's flag %@:  %@%@%@", theFlag, theTechnique,
				theMethod != nil ? [@", " stringByAppendingString:theMethod] : @"", theUncertainFlag ? @", uncertain" : @""];
}

NSArray<NSArray<NSString *> *> *DeepFieldReadCSV(
	NSString	*aText)
{
	//	The rows of comma-separated values (RFC 4180):  a field in double quotes may hold commas, line
	//	breaks and doubled quotes;  lines end in LF or CR LF;  blank lines are skipped.
	NSMutableArray<NSArray<NSString *> *>	*theRows	= [NSMutableArray array];
	NSMutableArray<NSString *>				*theRow		= [NSMutableArray array];
	NSMutableString							*theField;
	NSUInteger								n			= [aText length],
											i			= 0,
											theStart;
	unichar									*c;
	bool									theRowDone;

	if (n == 0)
		return theRows;
	c = malloc(n * sizeof(unichar));
	if (c == NULL)
		return theRows;
	[aText getCharacters:c range:NSMakeRange(0, n)];
	while (i < n)
	{
		if (c[i] == '"')
		{
			theField = [NSMutableString string];
			i++;
			for ( ; ; )
			{
				theStart = i;
				while (i < n && c[i] != '"')
					i++;
				[theField appendString:[NSString stringWithCharacters:c + theStart length:i - theStart]];
				if (i + 1 < n && c[i + 1] == '"')	//	a doubled quote
				{
					[theField appendString:@"\""];
					i += 2;
					continue;
				}
				if (i < n)	//	the closing quote
					i++;
				break;
			}
			theStart = i;	//	(anything between the closing quote and the comma is kept)
			while (i < n && c[i] != ',' && c[i] != '\n' && c[i] != '\r')
				i++;
			[theField appendString:[NSString stringWithCharacters:c + theStart length:i - theStart]];
			[theRow addObject:theField];
		}
		else
		{
			theStart = i;
			while (i < n && c[i] != ',' && c[i] != '\n' && c[i] != '\r')
				i++;
			[theRow addObject:[NSString stringWithCharacters:c + theStart length:i - theStart]];
		}

		theRowDone = true;
		if (i < n && c[i] == ',')
		{
			i++;
			theRowDone = (i == n);
			if (theRowDone)
				[theRow addObject:@""];
		}
		else
		if (i < n)
		{
			if (c[i] == '\r' && i + 1 < n && c[i + 1] == '\n')
				i++;
			i++;
		}
		if (theRowDone)
		{
			if ( ! ([theRow count] == 1 && [theRow[0] length] == 0) )
				[theRows addObject:theRow];
			theRow = [NSMutableArray array];
		}
	}
	free(c);
	return theRows;
}

NSURL *DeepFieldRedshiftQueryURL(
	double	aRA,		//	the circle's center, degrees
	double	aDec,
	double	aRadius,	//	degrees
	bool	anAllFlag)	//	every redshift, not only the spectroscopic ones
{
	//	The columns that the marks use, for the objects with a redshift in the circle, as comma-separated
	//	values, at most DEEP_FIELD_MAX_MARKS + 1 rows.  (The example in NED's guide has the same CONTAINS
	//	and CIRCLE.)  Without anAllFlag, only the redshifts whose flag gives the technique S:  in the Hubble
	//	Ultra Deep Field the photometric ones outnumber them about nine to one.
	NSString	*theQuery	= [NSString stringWithFormat:
		@"SELECT prefname, ra, dec, prefphytype, z, zflag FROM NEDTAP.objdir "
		@"WHERE CONTAINS(POINT('J2000', ra, dec), CIRCLE('J2000', %.8f, %.8f, %.8f)) = 1 AND z IS NOT NULL%@",
		aRA, aDec, aRadius, anAllFlag ? @"" : @" AND zflag LIKE 'S%'"];

	return [NSURL URLWithString:[NSString stringWithFormat:@"%@/tap/sync?REQUEST=doQuery&LANG=ADQL&FORMAT=CSV&MAXREC=%u&QUERY=%@",
									gDeepFieldRedshiftServer, DEEP_FIELD_MAX_MARKS + 1, QueryText(theQuery)]];
}

static NSString *TAPErrorText(NSString *anAnswer)
{
	//	A table service's error, as it gives it in a VOTable:  <INFO name="QUERY_STATUS" value="ERROR">...</INFO>.
	NSRegularExpression	*theInfo	= [NSRegularExpression regularExpressionWithPattern:
										@"<INFO[^>]*QUERY_STATUS[^>]*>([^<]*)</INFO>" options:NSRegularExpressionCaseInsensitive error:NULL];
	NSTextCheckingResult	*theMatch	= [theInfo firstMatchInString:anAnswer options:0 range:NSMakeRange(0, [anAnswer length])];
	NSString			*theText;

	if (theMatch == nil)
		return AnswerExcerpt([anAnswer dataUsingEncoding:NSUTF8StringEncoding]);
	theText = [[anAnswer substringWithRange:[theMatch rangeAtIndex:1]] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
	theText = [[[theText stringByReplacingOccurrencesOfString:@"&lt;" withString:@"<"]
						 stringByReplacingOccurrencesOfString:@"&gt;" withString:@">"]
						 stringByReplacingOccurrencesOfString:@"&amp;" withString:@"&"];
	return [theText length] > 300 ? [[theText substringToIndex:300] stringByAppendingString:@"…"] : theText;
}

static NSString *NEDErrorText(	//	what the user reads when NED answers with an error
	NSString	*anAnswer,
	NSInteger	aStatus)
{
	NSString	*theText	= TAPErrorText(anAnswer);

	//	Version 6.3.18:  while NED has much to do it may need longer for a question than the 60 seconds that it allows.
	//	Its own words advise the "asynchronous mode" then, which nobody can choose here.
	if ([theText rangeOfString:@"Time out" options:NSCaseInsensitiveSearch].location != NSNotFound)
		return @"NED is busy:  it stops a question after a minute, and this one took longer.  Try again later.";

	return (aStatus == 200 ?
		[NSString stringWithFormat:@"NED couldn't answer:  %@", theText] :
		[NSString stringWithFormat:@"NED couldn't answer (HTTP status %ld).  %@", (long) aStatus, theText]);
}

static bool ReadStrictNumber(NSString *aText, double *aNumber)
{
	NSScanner	*theScanner	= [NSScanner scannerWithString:aText];

	[theScanner setCharactersToBeSkipped:[NSCharacterSet whitespaceCharacterSet]];
	return [theScanner scanDouble:aNumber] && [theScanner isAtEnd] && isfinite(*aNumber);
}

NSArray<DeepFieldMark *> *DeepFieldReadRedshiftTable(
	NSData		*anAnswer,		//	NED's comma-separated answer
	NSUInteger	*aStarCount,	//	output, the stars left out
	NSString	**anError)		//	output, nil unless the answer couldn't be read
{
	//	The objects in NED's answer, without its stars (types with a "*") and the other objects in the Milky
	//	Way (types that start with "!", as NED writes them):  each with its position and redshift, and its
	//	name, type and redshift flag when the answer has those columns.  A row whose position or redshift
	//	isn't a number is skipped.
	NSString			*theText	= [[NSString alloc] initWithData:anAnswer encoding:NSUTF8StringEncoding];
	NSArray<NSArray<NSString *> *>	*theRows;
	NSMutableArray<NSString *>		*theHeader	= [NSMutableArray array];
	NSMutableArray<DeepFieldMark *>	*theMarks	= [NSMutableArray array];
	NSInteger			theRA, theDec, theZ, theName, theType, theFlag;
	NSInteger			(^Column)(NSArray<NSString *> *) =
	^NSInteger(NSArray<NSString *> *aNames)
	{
		for (NSString *theCandidate in aNames)
		{
			NSUInteger	k	= [theHeader indexOfObject:theCandidate];

			if (k != NSNotFound)
				return (NSInteger) k;
		}
		return -1;
	};
	NSString			*(^Field)(NSArray<NSString *> *, NSInteger) =
	^NSString *(NSArray<NSString *> *aRow, NSInteger k)
	{
		return (k >= 0 && (NSUInteger) k < [aRow count] ?
					[aRow[(NSUInteger) k] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] : @"");
	};
	double				ra	= 0.0,
						dec	= 0.0,
						z	= 0.0;
	NSString			*theTypeText;
	NSUInteger			i;

	*aStarCount	= 0;
	*anError	= nil;
	if (theText == nil)
		theText = [[NSString alloc] initWithData:anAnswer encoding:NSISOLatin1StringEncoding];
	if (theText == nil || [[theText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] length] == 0)
	{
		*anError = @"NED's answer was empty.";
		return nil;
	}
	if ([[theText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] hasPrefix:@"<"])
	{
		*anError = NEDErrorText(theText, 200);
		return nil;
	}

	theRows = DeepFieldReadCSV(theText);
	if ([theRows count] == 0)
	{
		*anError = @"NED's answer was empty.";
		return nil;
	}
	for (NSString *theColumn in theRows[0])
		[theHeader addObject:[[theColumn stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString]];
	theRA	= Column(@[@"ra"]);
	theDec	= Column(@[@"dec"]);
	theZ	= Column(@[@"z", @"redshift"]);
	theName	= Column(@[@"prefname", @"objname", @"name"]);
	theType	= Column(@[@"prefphytype", @"pretype", @"objtype", @"type"]);
	theFlag	= Column(@[@"zflag", @"z_flag", @"zqual", @"z_qual", @"zquality", @"z_quality", @"zqualifier", @"z_qualifier"]);
	if (theRA < 0 || theDec < 0 || theZ < 0)
	{
		*anError = [NSString stringWithFormat:@"NED's answer couldn't be read:  it has no column %@ (its columns:  %@).",
						theRA < 0 ? @"ra" : theDec < 0 ? @"dec" : @"z", [theHeader componentsJoinedByString:@", "]];
		return nil;
	}

	for (i = 1; i < [theRows count]; i++)
	{
		if ( ! ReadStrictNumber(Field(theRows[i], theRA), &ra)
		 || ! ReadStrictNumber(Field(theRows[i], theDec), &dec)
		 || ! ReadStrictNumber(Field(theRows[i], theZ), &z)
		 || ! (fabs(dec) <= 90.0) )
			continue;
		theTypeText = Field(theRows[i], theType);
		if ([theTypeText rangeOfString:@"*"].location != NSNotFound || [theTypeText hasPrefix:@"!"])
		{
			(*aStarCount)++;
			continue;
		}
		[theMarks addObject:[[DeepFieldMark alloc] initWithRA:fmod(fmod(ra, 360.0) + 360.0, 360.0) dec:dec redshift:z
						name:Field(theRows[i], theName) type:theTypeText flag:Field(theRows[i], theFlag)]];
	}
	return theMarks;
}

NSString *DeepFieldRedshiftText(
	double	aRedshift)
{
	//	A redshift as a mark's label:  three digits after the point below 1, two below 10, one above.
	double	a	= fabs(aRedshift);

	return [NSString stringWithFormat:(a < 1.0 ? @"%.3f" : a < 10.0 ? @"%.2f" : @"%.1f"), aRedshift];
}

NSArray<DeepFieldMark *> *DeepFieldFarthestMarks(
	NSArray<DeepFieldMark *>	*aMarks,
	NSUInteger					aCount)
{
	//	Added December 2026 (step F of the image-viewer plan):  places worth a look, the marks with the
	//	highest spectroscopic redshifts (see DeepFieldMark's spectroscopic), farthest first, at most aCount;
	//	equal redshifts by name.
	NSMutableArray<DeepFieldMark *>	*theMarks	= [NSMutableArray array];

	for (DeepFieldMark *m in aMarks)
		if ([m spectroscopic] && isfinite([m z]))
			[theMarks addObject:m];
	[theMarks sortUsingComparator:^NSComparisonResult(DeepFieldMark *a, DeepFieldMark *b)
	{
		if ([a z] != [b z])
			return [a z] > [b z] ? NSOrderedAscending : NSOrderedDescending;
		return [[a name] compare:[b name]];
	}];
	return [theMarks count] > aCount ? [theMarks subarrayWithRange:NSMakeRange(0, aCount)] : theMarks;
}

@implementation DeepFieldRedshiftRequest
{
	NSURLSession			*itsSession;
	NSURLSessionDataTask	*itsTask;
	bool					itsCancelledFlag;
	void					(^itsCompletion)(NSString *anError);
}

- (instancetype)initWithRA:(double)aRA dec:(double)aDec radius:(double)aRadius all:(bool)anAllFlag
{
	self = [super init];
	if (self != nil)
	{
		_ra			= aRA;
		_dec		= aDec;
		_radius		= aRadius;
		_all		= anAllFlag;
		_requested	= [NSMutableArray array];
	}
	return self;
}

- (void)startWithCompletion:(void (^)(NSString *anError))aCompletion
{
	NSURL						*theURL		= DeepFieldRedshiftQueryURL(_ra, _dec, _radius, _all);
	__weak DeepFieldRedshiftRequest	*theRequest	= self;
	void						(^theDone)(NSData *, NSInteger, NSString *) =
	^(NSData *aData, NSInteger aStatus, NSString *anError)
	{
		dispatch_async(dispatch_get_main_queue(),
		^{
			DeepFieldRedshiftRequest	*r	= theRequest;

			if (r != nil && ! r->itsCancelledFlag)
				[r answer:aData status:aStatus error:anError];
		});
	};
	NSURLSessionConfiguration	*theConfiguration;

	itsCompletion = [aCompletion copy];
	[_requested addObject:theURL];
	if (_loader != nil)
	{
		_loader(theURL, theDone);
		return;
	}
	theConfiguration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
	[theConfiguration setTimeoutIntervalForRequest:300.0];	//	NED stops a query after 300 seconds (in 2026;  after 60 in January 2027)
	itsSession	= [NSURLSession sessionWithConfiguration:theConfiguration];
	itsTask		= [itsSession dataTaskWithURL:theURL completionHandler:^(NSData *aData, NSURLResponse *aResponse, NSError *anError)
	{
		theDone(aData, [aResponse isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *) aResponse statusCode] : 200,
				anError != nil ? [anError localizedDescription] : nil);
	}];
	[itsTask resume];
}

- (void)answer:(NSData *)aData status:(NSInteger)aStatus error:(NSString *)anError
{
	NSString					*theError	= nil;
	NSArray<DeepFieldMark *>	*theMarks;
	NSUInteger					theStars;

	if (anError != nil)
		theError = [NSString stringWithFormat:@"NED, the NASA/IPAC Extragalactic Database, couldn't be reached (%@).  Try again later.", anError];
	else
	if (aStatus != 200)
		theError = NEDErrorText([[NSString alloc] initWithData:(aData != nil ? aData : [NSData data]) encoding:NSUTF8StringEncoding] ?: @"", aStatus);
	else
	{
		theMarks = DeepFieldReadRedshiftTable(aData, &theStars, &theError);
		if (theMarks != nil)
		{
			_limitReached	= ([theMarks count] + theStars > DEEP_FIELD_MAX_MARKS);
			_marks			= (_limitReached && [theMarks count] > DEEP_FIELD_MAX_MARKS ?
								[theMarks subarrayWithRange:NSMakeRange(0, DEEP_FIELD_MAX_MARKS)] : theMarks);
			_starCount		= theStars;
		}
	}
	[self finish:theError];
}

- (void)finish:(NSString *)anError
{
	void	(^theCompletion)(NSString *)	= itsCompletion;

	itsCompletion = nil;
	[itsSession finishTasksAndInvalidate];
	itsSession = nil;
	if (theCompletion != nil)
		theCompletion(anError);
}

- (void)cancel
{
	itsCancelledFlag	= true;
	itsCompletion		= nil;
	[itsTask cancel];
	[itsSession invalidateAndCancel];
	itsSession			= nil;
}

@end


//	An image opened from a file:  its record in the settings, and its DeepFieldInfo, whose texts are its
//	own copies.  Every one made is kept until the program quits (see itsAllOpened in the library), since
//	a prepared image or a window may still point to its DeepFieldInfo after it leaves the list.
@interface DeepFieldOpenedImage : NSObject
{
@public
	DeepFieldInfo	itsInfo;
}
- (instancetype)initWithKey:(NSString *)aKey;
@property (nonatomic, readonly)	NSString	*key;
@property (nonatomic, copy)		NSString	*path,
											*name,
											*credit,
											*terms;
@property (nonatomic, copy)		NSData		*bookmark;	//	finds the file if it's moved or renamed
@property (nonatomic)			bool		fromTags,
											mirrored;
@property (nonatomic)			double		centerRA,	//	degrees, NAN if not known (since step B)
											centerDec;
@property (nonatomic, copy)		NSString	*cutoutMap,		//	a sky cutout's map, nil for an image from a file
											*cutoutPlace;	//	and the place as typed
- (NSDictionary *)record;
@end

static const char *CopyOfText(NSString *aText)
{
	return strdup(aText != nil ? [aText UTF8String] : "");
}

@implementation DeepFieldOpenedImage

- (instancetype)initWithKey:(NSString *)aKey
{
	self = [super init];
	if (self != nil)
	{
		_key = [aKey copy];
		memset(&itsInfo, 0, sizeof(itsInfo));
		itsInfo.itsKey			= CopyOfText(_key);
		itsInfo.itsName			= CopyOfText(@"");
		itsInfo.itsLongName		= CopyOfText(@"");
		itsInfo.itsFile			= CopyOfText(@"");
		itsInfo.itsCredit		= CopyOfText(@"");
		itsInfo.itsTerms		= CopyOfText(@"");
		itsInfo.itsTelescope	= "";
		itsInfo.itsInstrument	= "";
		itsInfo.itsReleased		= "";
		itsInfo.itsURL			= "";
		itsInfo.itsPage			= "";
		itsInfo.itsSHA256		= "";
		itsInfo.itsNorthDegCCW	= NAN;
		itsInfo.itsSource		= DeepFieldOpened;
		_centerRA				= NAN;
		_centerDec				= NAN;
	}
	return self;
}

- (void)dealloc
{
	free((void *) itsInfo.itsKey);
	free((void *) itsInfo.itsName);
	free((void *) itsInfo.itsLongName);
	free((void *) itsInfo.itsFile);
	free((void *) itsInfo.itsCredit);
	free((void *) itsInfo.itsTerms);
}

//	The texts change only on the main thread, where the window reads them.  The key, which preparations
//	read on other threads, never changes.

- (void)setPath:(NSString *)aPath
{
	_path = [aPath copy];
	free((void *) itsInfo.itsFile);
	free((void *) itsInfo.itsLongName);
	itsInfo.itsFile		= CopyOfText(_path);
	itsInfo.itsLongName	= CopyOfText([_path lastPathComponent]);
}

- (void)setName:(NSString *)aName
{
	_name = [aName copy];
	free((void *) itsInfo.itsName);
	itsInfo.itsName = CopyOfText(_name);
}

- (void)setCredit:(NSString *)aCredit
{
	_credit = [aCredit copy];
	free((void *) itsInfo.itsCredit);
	itsInfo.itsCredit = CopyOfText(_credit);
}

- (void)setTerms:(NSString *)aTerms
{
	_terms = [aTerms copy];
	free((void *) itsInfo.itsTerms);
	itsInfo.itsTerms = CopyOfText(_terms);
}

- (NSDictionary *)record
{
	NSMutableDictionary	*theRecord;

	theRecord = [@{@"Key": _key, @"Path": (_path != nil ? _path : @""), @"Name": (_name != nil ? _name : @""),
				   @"Width": @(itsInfo.itsWidthPx), @"Height": @(itsInfo.itsHeightPx),
				   @"ArcsecPerPixel": @(itsInfo.itsArcsecPerPx), @"FromTags": @(_fromTags), @"Mirrored": @(_mirrored)} mutableCopy];
	if (isfinite(itsInfo.itsNorthDegCCW))
		theRecord[@"NorthDegCCW"] = @(itsInfo.itsNorthDegCCW);
	if ([_credit length] > 0)
		theRecord[@"Credit"] = _credit;
	if ([_terms length] > 0)
		theRecord[@"Terms"] = _terms;
	if (_bookmark != nil)
		theRecord[@"Bookmark"] = _bookmark;
	if (isfinite(_centerRA) && isfinite(_centerDec))
	{
		theRecord[@"CenterRA"]	= @(_centerRA);
		theRecord[@"CenterDec"]	= @(_centerDec);
	}
	if ([_cutoutMap length] > 0)
	{
		theRecord[@"CutoutMap"]		= _cutoutMap;
		theRecord[@"CutoutPlace"]	= (_cutoutPlace != nil ? _cutoutPlace : @"");
	}
	return theRecord;
}

@end


#pragma mark - the library

#define kPrefOpenedImages	@"DeepField.OpenedImages"

static bool FileIsThere(NSString *aPath)
{
	NSDictionary	*theAttributes;

	if ([aPath length] == 0)
		return false;
	theAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:[aPath stringByResolvingSymlinksInPath] error:NULL];
	return theAttributes != nil && [theAttributes fileSize] > 0;
}

static double NumberIn(NSDictionary *aRecord, NSString *aKey)
{
	id	theValue	= aRecord[aKey];

	return [theValue isKindOfClass:[NSNumber class]] ? [theValue doubleValue] : NAN;
}

static NSString *TextIn(NSDictionary *aRecord, NSString *aKey)
{
	id	theValue	= aRecord[aKey];

	return [theValue isKindOfClass:[NSString class]] ? theValue : nil;
}

@implementation DeepFieldLibrary
{
	NSMutableArray<DeepFieldOpenedImage *>	*itsOpened,		//	the images opened from files, in the order opened
											*itsAllOpened;	//	every one made since the program started
}

+ (DeepFieldLibrary *)sharedLibrary
{
	static DeepFieldLibrary	*theLibrary = nil;
	static dispatch_once_t	theOnce;

	dispatch_once(&theOnce, ^{ theLibrary = [[DeepFieldLibrary alloc] init]; });
	return theLibrary;
}

- (instancetype)init
{
	NSString	*theSupport,
				*theCaches,
				*theIdentifier;

	self = [super init];
	if (self != nil)
	{
		theSupport		= [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
		theCaches		= [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
		theIdentifier	= ([[NSBundle mainBundle] bundleIdentifier] != nil ? [[NSBundle mainBundle] bundleIdentifier] : @"Curved Spaces Deep Tiling");
		_bundleFolder	= [[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"Deep Fields"];
		_downloadFolder	= [[theSupport stringByAppendingPathComponent:@"Curved Spaces Deep Tiling"] stringByAppendingPathComponent:@"Deep Fields"];
		_cacheFolder	= [[theCaches stringByAppendingPathComponent:theIdentifier] stringByAppendingPathComponent:@"Deep Fields"];
	}
	return self;
}

- (NSString *)pathForField:(const DeepFieldInfo *)aField
{
	NSFileManager	*theManager	= [NSFileManager defaultManager];
	NSString		*thePath;
	NSDictionary	*theAttributes;

	if (aField == NULL)
		return nil;
	if (aField->itsSource == DeepFieldOpened)
		return [self pathOfOpenedImage:@(aField->itsKey)];
	for (NSString *theFolder in @[_bundleFolder != nil ? _bundleFolder : @"", _downloadFolder != nil ? _downloadFolder : @""])
	{
		if ([theFolder length] == 0)
			continue;
		thePath			= [theFolder stringByAppendingPathComponent:@(aField->itsFile)];
		theAttributes	= [theManager attributesOfItemAtPath:[thePath stringByResolvingSymlinksInPath] error:NULL];
		if (theAttributes != nil && [theAttributes fileSize] > 0)
			return thePath;
	}
	return nil;
}

- (bool)fieldIsDownloaded:(const DeepFieldInfo *)aField
{
	return aField != NULL && _downloadFolder != nil
		&& [[NSFileManager defaultManager] fileExistsAtPath:[_downloadFolder stringByAppendingPathComponent:@(aField->itsFile)]];
}

- (void)removePreparedImagesOfField:(const DeepFieldInfo *)aField
{
	[self removePreparedImagesOfField:aField except:nil];
}

- (void)removePreparedImagesOfField:(const DeepFieldInfo *)aField except:(NSString *)aFolder
{
	NSString	*thePrefix	= [NSString stringWithFormat:@"%s-", aField->itsKey],
				*thePath;

	for (NSString *theName in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:_cacheFolder error:NULL])
	{
		thePath = [_cacheFolder stringByAppendingPathComponent:theName];
		if ([theName hasPrefix:thePrefix] && ! [thePath isEqualToString:aFolder])
			[[NSFileManager defaultManager] removeItemAtPath:thePath error:NULL];
	}
}

- (NSString *)removeDownloadedField:(const DeepFieldInfo *)aField
{
	NSError	*theError	= nil;

	if ( ! [self fieldIsDownloaded:aField] )
		return nil;
	if ( ! [[NSFileManager defaultManager] removeItemAtPath:[_downloadFolder stringByAppendingPathComponent:@(aField->itsFile)] error:&theError] )
		return [theError localizedDescription];
	[self removePreparedImagesOfField:aField];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldLibraryChangedNotification object:self];
	return nil;
}

- (unsigned long long)preparedBytes
{
	NSDirectoryEnumerator	*theEnumerator;
	unsigned long long		theTotal	= 0;

	theEnumerator = [[NSFileManager defaultManager] enumeratorAtPath:_cacheFolder];
	while ([theEnumerator nextObject] != nil)
		theTotal += [[theEnumerator fileAttributes] fileSize];
	return theTotal;
}

- (void)clearPreparedImages
{
	[[NSFileManager defaultManager] removeItemAtPath:_cacheFolder error:NULL];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldLibraryChangedNotification object:self];
}

//	The images opened from files (December 2026, step A of the image-viewer plan), used on the main thread.

- (NSMutableArray<DeepFieldOpenedImage *> *)opened
{
	//	The list, read from the settings the first time.
	DeepFieldOpenedImage	*theImage;
	NSString				*theKey,
							*thePath;
	double					theWidth,
							theHeight,
							theScale;

	if (itsOpened == nil)
	{
		itsOpened		= [NSMutableArray array];
		itsAllOpened	= [NSMutableArray array];
		for (id theRecord in [[NSUserDefaults standardUserDefaults] arrayForKey:kPrefOpenedImages])
		{
			if ( ! [theRecord isKindOfClass:[NSDictionary class]] )
				continue;
			theKey		= TextIn(theRecord, @"Key");
			thePath		= TextIn(theRecord, @"Path");
			theWidth	= NumberIn(theRecord, @"Width");
			theHeight	= NumberIn(theRecord, @"Height");
			theScale	= NumberIn(theRecord, @"ArcsecPerPixel");
			if ( ! [theKey hasPrefix:@"Opened-"] || [thePath length] == 0 || [self imageWithKey:theKey] != nil
			 || ! (theWidth >= 1.0 && theWidth < 4294967296.0 && theHeight >= 1.0 && theHeight < 4294967296.0 && theScale > 0.0 && isfinite(theScale)) )
				continue;
			theImage = [[DeepFieldOpenedImage alloc] initWithKey:theKey];
			[theImage setPath:thePath];
			[theImage setName:([TextIn(theRecord, @"Name") length] > 0 ? TextIn(theRecord, @"Name") : [[thePath lastPathComponent] stringByDeletingPathExtension])];
			[theImage setCredit:TextIn(theRecord, @"Credit")];
			[theImage setTerms:TextIn(theRecord, @"Terms")];
			[theImage setBookmark:([theRecord[@"Bookmark"] isKindOfClass:[NSData class]] ? theRecord[@"Bookmark"] : nil)];
			[theImage setFromTags:[theRecord[@"FromTags"] isKindOfClass:[NSNumber class]] && [theRecord[@"FromTags"] boolValue]];
			[theImage setMirrored:[theRecord[@"Mirrored"] isKindOfClass:[NSNumber class]] && [theRecord[@"Mirrored"] boolValue]];
			theImage->itsInfo.itsWidthPx		= (unsigned int) theWidth;
			theImage->itsInfo.itsHeightPx		= (unsigned int) theHeight;
			theImage->itsInfo.itsFileWidthPx	= (unsigned int) theWidth;
			theImage->itsInfo.itsFileHeightPx	= (unsigned int) theHeight;
			theImage->itsInfo.itsArcsecPerPx	= theScale;
			theImage->itsInfo.itsNorthDegCCW	= NumberIn(theRecord, @"NorthDegCCW");
			if (NumberIn(theRecord, @"CenterRA") >= 0.0 && NumberIn(theRecord, @"CenterRA") <= 360.0
			 && fabs(NumberIn(theRecord, @"CenterDec")) <= 90.0)
			{
				[theImage setCenterRA:NumberIn(theRecord, @"CenterRA")];
				[theImage setCenterDec:NumberIn(theRecord, @"CenterDec")];
			}
			if ([TextIn(theRecord, @"CutoutMap") length] > 0)
			{
				[theImage setCutoutMap:TextIn(theRecord, @"CutoutMap")];
				[theImage setCutoutPlace:TextIn(theRecord, @"CutoutPlace")];
			}
			[itsOpened		addObject:theImage];
			[itsAllOpened	addObject:theImage];
		}
	}
	return itsOpened;
}

- (DeepFieldOpenedImage *)imageWithKey:(NSString *)aKey
{
	for (DeepFieldOpenedImage *theImage in itsOpened)	//	(not [self opened], which calls this)
		if ([[theImage key] isEqualToString:aKey])
			return theImage;
	return nil;
}

- (void)saveOpened
{
	NSMutableArray	*theRecords	= [NSMutableArray array];

	for (DeepFieldOpenedImage *theImage in [self opened])
		[theRecords addObject:[theImage record]];
	[[NSUserDefaults standardUserDefaults] setObject:theRecords forKey:kPrefOpenedImages];
}

- (NSArray<NSString *> *)openedImageKeys
{
	NSMutableArray	*theKeys	= [NSMutableArray array];

	for (DeepFieldOpenedImage *theImage in [self opened])
		[theKeys addObject:[theImage key]];
	return theKeys;
}

- (const DeepFieldInfo *)openedImageWithKey:(NSString *)aKey
{
	DeepFieldOpenedImage	*theImage;

	[self opened];
	theImage = [self imageWithKey:aKey];
	return theImage != nil ? &theImage->itsInfo : NULL;
}

- (NSString *)keyOfOpenedImageAtPath:(NSString *)aPath
{
	NSString	*thePath	= [[aPath stringByStandardizingPath] stringByResolvingSymlinksInPath];

	for (DeepFieldOpenedImage *theImage in [self opened])
		if ([[[[theImage path] stringByStandardizingPath] stringByResolvingSymlinksInPath] isEqualToString:thePath])
			return [theImage key];
	return nil;
}

- (NSString *)pathOfOpenedImage:(NSString *)aKey
{
	//	The file's path, or nil if it isn't there.  A file moved or renamed since it was opened is found
	//	by its bookmark, as long as it stays on the same disk.
	DeepFieldOpenedImage	*theImage;
	NSURL					*theURL;
	BOOL					theStaleFlag	= NO;

	[self opened];
	theImage = [self imageWithKey:aKey];
	if (theImage == nil)
		return nil;
	if (FileIsThere([theImage path]))
		return [theImage path];
	if ([theImage bookmark] != nil)
	{
		theURL = [NSURL URLByResolvingBookmarkData:[theImage bookmark]
										   options:(NSURLBookmarkResolutionWithoutUI | NSURLBookmarkResolutionWithoutMounting)
									 relativeToURL:nil bookmarkDataIsStale:&theStaleFlag error:NULL];
		if (theURL != nil && [theURL isFileURL] && FileIsThere([theURL path]))
		{
			[theImage setPath:[theURL path]];
			[theImage setBookmark:[theURL bookmarkDataWithOptions:0 includingResourceValuesForKeys:nil relativeToURL:nil error:NULL]];
			[self saveOpened];
			return [theImage path];
		}
	}
	return nil;
}

- (DeepFieldOpenedImage *)newImageAtPath:(NSString *)aPath name:(NSString *)aName
								  width:(unsigned int)aWidth height:(unsigned int)aHeight
							arcsecPerPx:(double)aScale northDegCCW:(double)aNorth
{
	NSString				*theKey;
	DeepFieldOpenedImage	*theImage;

	[self opened];
	do
	{
		theKey = [NSString stringWithFormat:@"Opened-%08x", arc4random()];
	} while ([self imageWithKey:theKey] != nil);

	theImage = [[DeepFieldOpenedImage alloc] initWithKey:theKey];
	[theImage setPath:aPath];
	[theImage setName:([aName length] > 0 ? aName : [[aPath lastPathComponent] stringByDeletingPathExtension])];
	[theImage setBookmark:[[NSURL fileURLWithPath:aPath] bookmarkDataWithOptions:0 includingResourceValuesForKeys:nil relativeToURL:nil error:NULL]];
	theImage->itsInfo.itsWidthPx		= aWidth;
	theImage->itsInfo.itsHeightPx		= aHeight;
	theImage->itsInfo.itsFileWidthPx	= aWidth;
	theImage->itsInfo.itsFileHeightPx	= aHeight;
	theImage->itsInfo.itsArcsecPerPx	= aScale;
	theImage->itsInfo.itsNorthDegCCW	= aNorth;
	theImage->itsInfo.itsMegabytes		= [[[NSFileManager defaultManager] attributesOfItemAtPath:aPath error:NULL] fileSize] / 1e6;
	return theImage;
}

- (NSString *)addImage:(DeepFieldOpenedImage *)anImage
{
	[itsOpened		addObject:anImage];
	[itsAllOpened	addObject:anImage];
	[self saveOpened];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldLibraryChangedNotification object:self];
	return [anImage key];
}

- (NSString *)addOpenedImageAtPath:(NSString *)aPath name:(NSString *)aName
							 width:(unsigned int)aWidth height:(unsigned int)aHeight
					   arcsecPerPx:(double)aScale northDegCCW:(double)aNorth
						  mirrored:(bool)aMirroredFlag fromTags:(bool)aTagsFlag
							credit:(NSString *)aCredit terms:(NSString *)aTerms
{
	DeepFieldOpenedImage	*theImage;
	double					theRA	= 0.0,
							theDec	= 0.0;

	theImage = [self newImageAtPath:aPath name:aName width:aWidth height:aHeight arcsecPerPx:aScale northDegCCW:aNorth];
	[theImage setCredit:aCredit];
	[theImage setTerms:aTerms];
	[theImage setFromTags:aTagsFlag];
	[theImage setMirrored:aMirroredFlag];
	if (aTagsFlag && DeepFieldReadSkyCenter(aPath, aWidth, aHeight, &theRA, &theDec) == nil)	//	(since step B)
	{
		[theImage setCenterRA:theRA];
		[theImage setCenterDec:theDec];
	}
	return [self addImage:theImage];
}

- (NSString *)skyCutoutFolder
{
	return [[_downloadFolder stringByDeletingLastPathComponent] stringByAppendingPathComponent:@"Sky Cutouts"];
}

- (NSString *)addSkyCutoutAtPath:(NSString *)aPath name:(NSString *)aName
						   width:(unsigned int)aWidth height:(unsigned int)aHeight
					 arcsecPerPx:(double)aScale centerRA:(double)aRA centerDec:(double)aDec
							 map:(NSString *)aMap place:(NSString *)aPlace
						  credit:(NSString *)aCredit terms:(NSString *)aTerms
{
	DeepFieldOpenedImage	*theImage;

	theImage = [self newImageAtPath:aPath name:aName width:aWidth height:aHeight arcsecPerPx:aScale northDegCCW:0.0];
	[theImage setCredit:aCredit];
	[theImage setTerms:aTerms];
	[theImage setCenterRA:aRA];
	[theImage setCenterDec:aDec];
	[theImage setCutoutMap:aMap];
	[theImage setCutoutPlace:aPlace];
	return [self addImage:theImage];
}

- (bool)openedImage:(NSString *)aKey centerRA:(double *)aRA centerDec:(double *)aDec
{
	DeepFieldOpenedImage	*theImage;

	[self opened];
	theImage	= [self imageWithKey:aKey];
	*aRA		= (theImage != nil ? [theImage centerRA]  : NAN);
	*aDec		= (theImage != nil ? [theImage centerDec] : NAN);
	return isfinite(*aRA) && isfinite(*aDec);
}

- (NSString *)cutoutMapOfOpenedImage:(NSString *)aKey
{
	[self opened];
	return [[self imageWithKey:aKey] cutoutMap];
}

- (NSString *)cutoutPlaceOfOpenedImage:(NSString *)aKey
{
	[self opened];
	return [[self imageWithKey:aKey] cutoutPlace];
}

- (void)changeOpenedImage:(NSString *)aKey name:(NSString *)aName arcsecPerPx:(double)aScale northDegCCW:(double)aNorth
{
	//	As typed:  a new scale or north replaces the tags'.
	DeepFieldOpenedImage	*theImage;
	bool					theSameNorth;

	[self opened];
	theImage = [self imageWithKey:aKey];
	if (theImage == nil)
		return;
	theSameNorth = (isfinite(aNorth) ? fabs(aNorth - theImage->itsInfo.itsNorthDegCCW) < 1e-9 : ! isfinite(theImage->itsInfo.itsNorthDegCCW));
	if ( ! (fabs(aScale - theImage->itsInfo.itsArcsecPerPx) <= 1e-12 * aScale && theSameNorth) )
	{
		[theImage setFromTags:false];
		[theImage setMirrored:false];
		if ([theImage cutoutMap] == nil)
		{
			[theImage setCenterRA:NAN];		//	(the center came from the tags too)
			[theImage setCenterDec:NAN];
		}
	}
	if ([aName length] > 0)
		[theImage setName:aName];
	theImage->itsInfo.itsArcsecPerPx	= aScale;
	theImage->itsInfo.itsNorthDegCCW	= aNorth;
	[self saveOpened];
}

- (bool)openedImageIsFromTags:(NSString *)aKey
{
	[self opened];
	return [[self imageWithKey:aKey] fromTags];
}

- (bool)openedImageIsMirrored:(NSString *)aKey
{
	[self opened];
	return [[self imageWithKey:aKey] mirrored];
}

- (void)forgetOpenedImage:(NSString *)aKey
{
	DeepFieldOpenedImage	*theImage;

	[self opened];
	theImage = [self imageWithKey:aKey];
	if (theImage == nil)
		return;
	[self removePreparedImagesOfField:&theImage->itsInfo];
	if ([theImage cutoutMap] != nil
	 && [[[[theImage path] stringByStandardizingPath] stringByDeletingLastPathComponent] isEqualToString:[[self skyCutoutFolder] stringByStandardizingPath]])
	{
		//	A sky cutout's file is the program's own:  it goes to the Trash, from which it can still be taken back.
		[[NSFileManager defaultManager] trashItemAtURL:[NSURL fileURLWithPath:[theImage path]] resultingItemURL:NULL error:NULL];
	}
	[itsOpened removeObject:theImage];	//	(still in itsAllOpened)
	[self saveOpened];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldLibraryChangedNotification object:self];
}

@end


#pragma mark - the prepared images

#define DEEP_FIELD_MAX_LEVELS		24
#define DEEP_FIELD_FORMAT_VERSION	2	//	(2:  levels averaged 2 x 2;  a field cut from its file)

static bool WritePNG(CGImageRef anImage, NSString *aPath)
{
	CGImageDestinationRef	theDestination;
	bool					theResult;

	theDestination = CGImageDestinationCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:aPath], CFSTR("public.png"), 1, NULL);
	if (theDestination == NULL)
		return false;
	CGImageDestinationAddImage(theDestination, anImage, NULL);
	theResult = CGImageDestinationFinalize(theDestination);
	CFRelease(theDestination);
	return theResult;
}

static CGImageRef CreateScaledImage(CGImageRef anImage, size_t aWidth, size_t aHeight, CGInterpolationQuality aQuality)
{
	//	anImage drawn at aWidth by aHeight, 8 bits per channel, in its own color space if RGB.
	CGColorSpaceRef	theColorSpace;
	CGImageAlphaInfo	theAlpha;
	CGContextRef		theContext;
	CGImageRef			theResult;

	theColorSpace	= CGImageGetColorSpace(anImage);
	if (theColorSpace != NULL && CGColorSpaceGetModel(theColorSpace) == kCGColorSpaceModelRGB)
		CGColorSpaceRetain(theColorSpace);
	else
		theColorSpace = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	theAlpha	= CGImageGetAlphaInfo(anImage);
	theAlpha	= (theAlpha == kCGImageAlphaNone || theAlpha == kCGImageAlphaNoneSkipFirst || theAlpha == kCGImageAlphaNoneSkipLast) ?
					kCGImageAlphaNoneSkipLast : kCGImageAlphaPremultipliedLast;
	theContext	= CGBitmapContextCreate(NULL, aWidth, aHeight, 8, 0, theColorSpace, (CGBitmapInfo) theAlpha);
	CGColorSpaceRelease(theColorSpace);
	if (theContext == NULL)
		return NULL;
	CGContextSetInterpolationQuality(theContext, aQuality);
	CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, aWidth, aHeight), anImage);
	theResult = CGBitmapContextCreateImage(theContext);
	CGContextRelease(theContext);
	return theResult;
}

static CGImageRef CreateHalfImage(CGImageRef anImage, size_t aWidth, size_t aHeight)
{
	//	anImage at half size (aWidth by aHeight).  Medium interpolation averages each 2 x 2 block
	//	(to within rounding, measured), so each level keeps the light of every region;  High sharpens,
	//	by as much as 75 of 255 in the Hubble Deep Field.
	return CreateScaledImage(anImage, aWidth, aHeight, kCGInterpolationMedium);
}

static NSLock *PreparationLock(void)
{
	static NSLock			*theLock	= nil;
	static dispatch_once_t	theOnce;

	dispatch_once(&theOnce, ^{ theLock = [[NSLock alloc] init]; });
	return theLock;
}

@implementation DeepFieldPyramid
{
	const DeepFieldInfo	*itsField;
	NSString			*itsImagePath;
	unsigned int		itsLevelWidths[DEEP_FIELD_MAX_LEVELS],
						itsLevelHeights[DEEP_FIELD_MAX_LEVELS];
	NSCache				*itsTiles;
	bool				itsPreparedFlag;
	NSObject			*itsProgressLock;	//	for the tiles' writers
}

+ (NSString *)folderForField:(const DeepFieldInfo *)aField imagePath:(NSString *)aPath cacheFolder:(NSString *)aCacheFolder
{
	//	The prepared images' folder, named for the field and its file's size and date, so that a file
	//	that changes gets new ones.
	NSDictionary	*theAttributes;

	theAttributes = [[NSFileManager defaultManager] attributesOfItemAtPath:[aPath stringByResolvingSymlinksInPath] error:NULL];
	return [aCacheFolder stringByAppendingPathComponent:[NSString stringWithFormat:@"%s-%llu-%.0f", aField->itsKey,
				[theAttributes fileSize], [[theAttributes fileModificationDate] timeIntervalSince1970]]];
}

- (instancetype)initWithField:(const DeepFieldInfo *)aField imagePath:(NSString *)aPath cacheFolder:(NSString *)aCacheFolder
{
	unsigned int	w,
					h;

	self = [super init];
	if (self != nil)
	{
		itsField		= aField;
		itsImagePath	= [aPath copy];
		_folder			= [DeepFieldPyramid folderForField:aField imagePath:aPath cacheFolder:aCacheFolder];
		_width			= aField->itsWidthPx;
		_height			= aField->itsHeightPx;

		//	the levels:  each half the one before, rounded up, until one tile holds the image
		w = _width;
		h = _height;
		_numLevels = 0;
		while (_numLevels < DEEP_FIELD_MAX_LEVELS)
		{
			itsLevelWidths [_numLevels] = w;
			itsLevelHeights[_numLevels] = h;
			_numLevels++;
			if (w <= DEEP_FIELD_TILE_SIZE && h <= DEEP_FIELD_TILE_SIZE)
				break;
			w = (w + 1) / 2;
			h = (h + 1) / 2;
		}

		itsProgressLock	= [[NSObject alloc] init];
		itsTiles = [[NSCache alloc] init];
		//	Since version 6.3.11 the decoded tiles kept in memory take a sixteenth of this Mac's memory,
		//	from 256 MB to 4 GB (768 MB before):  1 GB with 16 GB of memory, 4 GB with 64 GB.
		[itsTiles setTotalCostLimit:(NSUInteger) DeepFieldTileMemory((double) [[NSProcessInfo processInfo] physicalMemory])];
		itsPreparedFlag = [self readRecord];
	}
	return self;
}

- (unsigned int)widthOfLevel:(unsigned int)aLevel
{
	return aLevel < _numLevels ? itsLevelWidths[aLevel] : 0;
}

- (unsigned int)heightOfLevel:(unsigned int)aLevel
{
	return aLevel < _numLevels ? itsLevelHeights[aLevel] : 0;
}

- (NSString *)recordPath
{
	return [_folder stringByAppendingPathComponent:@"prepared.plist"];
}

- (bool)readRecord
{
	NSDictionary	*theRecord	= [NSDictionary dictionaryWithContentsOfFile:[self recordPath]];

	return [theRecord[@"Version"] intValue] == DEEP_FIELD_FORMAT_VERSION
		&& [theRecord[@"Width"]  unsignedIntValue] == _width
		&& [theRecord[@"Height"] unsignedIntValue] == _height
		&& [theRecord[@"Levels"] unsignedIntValue] == _numLevels
		&& [theRecord[@"TileSize"] unsignedIntValue] == DEEP_FIELD_TILE_SIZE;
}

- (bool)isPrepared
{
	return itsPreparedFlag;
}

- (bool)checkPrepared
{
	//	Since version 6.3.11:  another pyramid of the field, the preparer's, may have prepared it meanwhile.
	if ( ! itsPreparedFlag )
		itsPreparedFlag = [self readRecord];
	return itsPreparedFlag;
}

- (NSString *)tilePathForLevel:(unsigned int)aLevel column:(unsigned int)aColumn row:(unsigned int)aRow
{
	return [_folder stringByAppendingPathComponent:[NSString stringWithFormat:@"L%u/%u_%u.png", aLevel, aColumn, aRow]];
}

- (NSString *)prepareWithProgress:(void (^)(double aFraction))aProgress cancelled:(bool (^)(void))aCancelled
{
	return [self prepareWithProgress:aProgress cancelled:aCancelled qos:QOS_CLASS_USER_INITIATED];
}

- (NSString *)prepareWithProgress:(void (^)(double aFraction))aProgress cancelled:(bool (^)(void))aCancelled
							  qos:(dispatch_qos_class_t)aQualityOfService
{
	NSString	*theError;

	//	One preparation at a time in the whole program:  a cancelled one cleans up before the next begins,
	//	even when the next is the same field's (in another pyramid, made after the library changed), and
	//	two large images are never decoded at once.  (Until step A of the image-viewer plan, December
	//	2026, the lock was each pyramid's own.)
	[PreparationLock() lock];
	if ( ! itsPreparedFlag )
		itsPreparedFlag = [self readRecord];	//	(prepared meanwhile by another pyramid)
	theError = [self prepareLockedWithProgress:aProgress cancelled:aCancelled qos:aQualityOfService];
	[PreparationLock() unlock];
	return theError;
}

- (NSString *)prepareLockedWithProgress:(void (^)(double aFraction))aProgress cancelled:(bool (^)(void))aCancelled
								   qos:(dispatch_qos_class_t)aQualityOfService
{
	//	Decodes the image once, writes its tiles at every level, then the record that marks it prepared.
	NSFileManager		*theManager	= [NSFileManager defaultManager];
	CGImageSourceRef	theSource;
	CGImageRef			theImage,
						theHalf;
	unsigned int		theLevel,
						theColumns,
						theRows,
						theDone		= 0,
						theTotal	= 0;
	double				theBytes;
	NSString			*theError	= nil;
	NSDictionary		*theOptions;
	bool				theJPEGFlag;

	if (itsPreparedFlag)
		return nil;

	//	The memory that the preparation takes, which may be at most 60% of the Mac's (see
	//	DeepFieldPreparationMemory();  since version 6.3.11 a preparation ahead of time may take at
	//	most 40%, which DeepFieldPreparer sees to before it starts one).
	theBytes = DeepFieldPreparationMemory(itsField, itsImagePath);
	if ( ! isfinite(theBytes) )
		return @"The image couldn't be read.";
	if (theBytes > DEEP_FIELD_SHOWN_MEMORY_SHARE * (double) [[NSProcessInfo processInfo] physicalMemory])
		return [NSString stringWithFormat:@"This image needs about %.1f GB of memory to prepare, more than this Mac can spare.", theBytes / 1e9];

	[theManager removeItemAtPath:_folder error:NULL];
	for (theLevel = 0; theLevel < _numLevels; theLevel++)
	{
		if ( ! [theManager createDirectoryAtPath:[_folder stringByAppendingPathComponent:[NSString stringWithFormat:@"L%u", theLevel]]
					 withIntermediateDirectories:YES attributes:nil error:NULL] )
			return @"The prepared images' folder couldn't be made.";
		theTotal += ((itsLevelWidths[theLevel] + DEEP_FIELD_TILE_SIZE - 1) / DEEP_FIELD_TILE_SIZE)
				  * ((itsLevelHeights[theLevel] + DEEP_FIELD_TILE_SIZE - 1) / DEEP_FIELD_TILE_SIZE);
	}

	theSource = CGImageSourceCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:itsImagePath], NULL);
	if (theSource == NULL)
		return @"The image couldn't be read.";
	theOptions	= @{(__bridge NSString *) kCGImageSourceShouldCacheImmediately: @YES, (__bridge NSString *) kCGImageSourceShouldCache: @YES};
	theImage	= CGImageSourceCreateImageAtIndex(theSource, 0, (__bridge CFDictionaryRef) theOptions);
	theJPEGFlag	= (CGImageSourceGetType(theSource) != NULL
				&& CFStringCompare(CGImageSourceGetType(theSource), CFSTR("public.jpeg"), 0) == kCFCompareEqualTo);
	CFRelease(theSource);
	if (theImage == NULL)
		return @"The image couldn't be decoded.";
	if (theJPEGFlag)
	{
		//	A JPEG image drawn smaller is reduced by its decoder (in the frequency domain), not from its
		//	pixels;  a copy of the decoded pixels makes every level the 2 x 2 average of the one before.
		CGImageRef	theCopy;

		theCopy = CreateScaledImage(theImage, CGImageGetWidth(theImage), CGImageGetHeight(theImage), kCGInterpolationNone);
		CGImageRelease(theImage);
		if (theCopy == NULL)
			return @"The image couldn't be decoded.";
		theImage = theCopy;
	}
	if (CGImageGetWidth(theImage) != itsField->itsFileWidthPx || CGImageGetHeight(theImage) != itsField->itsFileHeightPx)
	{
		CGImageRelease(theImage);
		return @"The image isn't the size expected.";
	}
	if (itsField->itsFileWidthPx != _width || itsField->itsFileHeightPx != _height)
	{
		//	The field is a part of the published image (for example, the image without its annotation).
		CGImageRef	theField;

		theField = CGImageCreateWithImageInRect(theImage, CGRectMake(itsField->itsCropX, itsField->itsCropY, _width, _height));
		CGImageRelease(theImage);
		if (theField == NULL
		 || CGImageGetWidth(theField) != _width || CGImageGetHeight(theField) != _height)
		{
			CGImageRelease(theField);
			return @"The field couldn't be cut from the image.";
		}
		theImage = theField;
	}

	for (theLevel = 0; theLevel < _numLevels && theError == nil; theLevel++)
	{
		//	the level's tiles, on all the processor's cores
		__block NSString	*theLevelError	= nil;
		__block unsigned int	theCount		= theDone;
		CGImageRef			theLevelImage	= theImage;
		unsigned int		theLevelNow		= theLevel,
							theWidthNow		= itsLevelWidths [theLevel],
							theHeightNow	= itsLevelHeights[theLevel];

		theColumns	= (theWidthNow  + DEEP_FIELD_TILE_SIZE - 1) / DEEP_FIELD_TILE_SIZE;
		theRows		= (theHeightNow + DEEP_FIELD_TILE_SIZE - 1) / DEEP_FIELD_TILE_SIZE;
		dispatch_apply(theColumns * theRows, dispatch_get_global_queue(aQualityOfService, 0), ^(size_t k)
		{
			unsigned int	c = (unsigned int) (k % theColumns),
							r = (unsigned int) (k / theColumns);
			CGImageRef		theTile;
			bool			theWrittenFlag,
							theStopFlag;

			@synchronized (self->itsProgressLock)
			{
				theStopFlag = (theLevelError != nil);	//	cancelled, or failed:  the level's other tiles are skipped
			}
			if (theStopFlag)
				return;
			@autoreleasepool
			{
				theTile = CGImageCreateWithImageInRect(theLevelImage, CGRectMake(c * DEEP_FIELD_TILE_SIZE, r * DEEP_FIELD_TILE_SIZE,
									MIN(DEEP_FIELD_TILE_SIZE, theWidthNow  - c * DEEP_FIELD_TILE_SIZE),
									MIN(DEEP_FIELD_TILE_SIZE, theHeightNow - r * DEEP_FIELD_TILE_SIZE)));
				theWrittenFlag = (theTile != NULL && WritePNG(theTile, [self tilePathForLevel:theLevelNow column:c row:r]));
				CGImageRelease(theTile);
			}
			@synchronized (self->itsProgressLock)
			{
				if ( ! theWrittenFlag && theLevelError == nil )
					theLevelError = @"A tile couldn't be written (is the disk full?).";
				theCount++;
				if (aProgress != NULL)
					aProgress((double) theCount / theTotal);
				if (theLevelError == nil && aCancelled != NULL && aCancelled())
					theLevelError = @"Cancelled.";
			}
		});
		theDone		= theCount;
		theError	= theLevelError;
		if (theError == nil && theLevel + 1 < _numLevels)
		{
			theHalf = CreateHalfImage(theImage, itsLevelWidths[theLevel + 1], itsLevelHeights[theLevel + 1]);
			CGImageRelease(theImage);
			theImage = theHalf;
			if (theImage == NULL)
				theError = @"The image couldn't be reduced.";
		}
	}
	CGImageRelease(theImage);

	if (theError == nil
	 && ! [@{@"Version": @(DEEP_FIELD_FORMAT_VERSION), @"Width": @(_width), @"Height": @(_height),
			 @"Levels": @(_numLevels), @"TileSize": @(DEEP_FIELD_TILE_SIZE), @"Field": @(itsField->itsKey)}
			writeToFile:[self recordPath] atomically:NO] )	//	(written last;  an incomplete one doesn't read back)
		theError = @"The prepared images' record couldn't be written.";
	if (theError != nil)
	{
		[theManager removeItemAtPath:_folder error:NULL];
		return theError;
	}
	itsPreparedFlag = true;
	return nil;
}

- (CGImageRef)copyTileAtLevel:(unsigned int)aLevel column:(unsigned int)aColumn row:(unsigned int)aRow load:(bool)aLoadFlag
{
	//	The tile, retained (the caller releases it), or NULL if it isn't loaded and aLoadFlag is false.
	NSString			*theKey	= [NSString stringWithFormat:@"%u/%u/%u", aLevel, aColumn, aRow];
	id					theTile;
	CGImageSourceRef	theSource;
	CGImageRef			theImage;
	NSDictionary		*theOptions;

	theTile = [itsTiles objectForKey:theKey];
	if (theTile != nil)
		return CGImageRetain((__bridge CGImageRef) theTile);
	if ( ! aLoadFlag || ! itsPreparedFlag || aLevel >= _numLevels )
		return NULL;

	theSource = CGImageSourceCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:[self tilePathForLevel:aLevel column:aColumn row:aRow]], NULL);
	if (theSource == NULL)
		return NULL;
	theOptions	= @{(__bridge NSString *) kCGImageSourceShouldCacheImmediately: @YES};
	theImage	= CGImageSourceCreateImageAtIndex(theSource, 0, (__bridge CFDictionaryRef) theOptions);
	CFRelease(theSource);
	if (theImage == NULL)
		return NULL;
	[itsTiles setObject:(__bridge id) theImage forKey:theKey cost:CGImageGetBytesPerRow(theImage) * CGImageGetHeight(theImage)];
	return theImage;	//	retained by the Create call, as promised
}

- (void)forgetTiles
{
	[itsTiles removeAllObjects];
}

@end


#pragma mark - brightness and stretch

double DeepFieldHeldBrightness(
	double	aBrightness)
{
	//	The brightness within its limits;  none for a value that isn't a number.
	return isnan(aBrightness) ? 0.0 : fmin(fmax(aBrightness, DEEP_FIELD_MIN_BRIGHTNESS), DEEP_FIELD_MAX_BRIGHTNESS);
}

double DeepFieldHeldLogStretch(
	double	aLogStretch)
{
	return isnan(aLogStretch) ? 0.0 : fmin(fmax(aLogStretch, 0.0), 1.0);
}

void DeepFieldStretchTable(
	double	aBrightness,	//	log2 of the gain
	double	aLogStretch,	//	from 0 to 1
	uint8_t	aTable[256])	//	output
{
	//	Added December 2026 (step E of the image-viewer plan):  see CurvedSpacesDeepField.h.
	double			g	= exp2(DeepFieldHeldBrightness(aBrightness)),
					a	= pow(1000.0, DeepFieldHeldLogStretch(aLogStretch)) - 1.0,
					x,
					y;
	unsigned int	i;

	for (i = 0; i < 256; i++)
	{
		x = fmin(1.0, g * i / 255.0);
		y = (a > 1e-9 ? log1p(a * x) / log1p(a) : x);
		aTable[i] = (uint8_t) lround(255.0 * fmin(fmax(y, 0.0), 1.0));
	}
}

CGImageRef DeepFieldCreateStretchedImage(
	CGImageRef		anImage,
	const uint8_t	aTable[256])
{
	//	anImage with aTable applied to its red, green and blue, 8 bits a channel, in its own color space
	//	if RGB (over black, if it has transparent parts), or NULL if it couldn't be made.
	size_t			w	= CGImageGetWidth(anImage),
					h	= CGImageGetHeight(anImage),
					i;
	CGColorSpaceRef	theColorSpace	= CGImageGetColorSpace(anImage);
	CGContextRef	theContext;
	uint8_t			*p;
	CGImageRef		theResult;

	if (theColorSpace != NULL && CGColorSpaceGetModel(theColorSpace) == kCGColorSpaceModelRGB)
		CGColorSpaceRetain(theColorSpace);
	else
		theColorSpace = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	theContext = CGBitmapContextCreate(NULL, w, h, 8, 4 * w, theColorSpace, (CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	CGColorSpaceRelease(theColorSpace);
	if (theContext == NULL)
		return NULL;
	CGContextSetRGBFillColor(theContext, 0.0, 0.0, 0.0, 1.0);
	CGContextFillRect(theContext, CGRectMake(0.0, 0.0, w, h));
	CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, w, h), anImage);
	p = CGBitmapContextGetData(theContext);
	if (p != NULL)
		for (i = 0; i < w * h; i++, p += 4)
		{
			p[0] = aTable[p[0]];
			p[1] = aTable[p[1]];
			p[2] = aTable[p[2]];
		}
	theResult = CGBitmapContextCreateImage(theContext);
	CGContextRelease(theContext);
	return theResult;
}


#pragma mark - the view

static const double	gScaleBarLengths[] = {0.05, 0.1, 0.2, 0.5, 1.0, 2.0, 5.0, 10.0, 15.0, 20.0, 30.0, 60.0, 120.0, 300.0,
										  600.0, 900.0, 1200.0, 1800.0, 3600.0, 7200.0, 18000.0, 36000.0};	//	arcseconds

//	Since step C:  the redshift marks' rings, in points, and how near the pointer must come to one.
#define MARK_RADIUS			7.0
#define MARK_RADIUS_CROWDED	4.0		//	with more than MARKS_CROWDED marks in sight
#define MARKS_CROWDED		2000
#define MARK_REACH			10.0
#define MARK_NUMBERS_MAX	400		//	the most marks in sight that get their redshifts written

//	Since step F:  the box of the position under the pointer, above the scale bar, which alone is drawn
//	again as the pointer moves;  the navigator's larger side;  and what a key press does.
#define POINTER_TEXT_BOX	NSMakeRect(8.0, 50.0, 420.0, 26.0)
#define NAVIGATOR_SIZE		150.0	//	points
#define KEY_PAN_FRACTION	0.25	//	of the view, for each press of an arrow key
#define KEY_ZOOM_FACTOR		1.25

@implementation DeepFieldView
{
	dispatch_queue_t	itsLoadQueue;
	NSMutableSet		*itsPending;	//	tiles being loaded (touched only on the main thread)
	NSPoint				itsLastDragPoint;
	NSTrackingArea		*itsTrackingArea;	//	step C:  for the mark under the pointer
	uint8_t				itsStretchTable[256];	//	step E:  see DeepFieldStretchTable()
	NSCache				*itsStretchedTiles;	//	the tiles with it applied, by level, column and row
	bool				itsPointerFlag,		//	step F:  the pointer is over the view, at itsPointer
						itsNavigatorDragFlag;	//	a drag that began in the navigator
	NSPoint				itsPointer;
	CGImageRef			itsBlinkImage;		//	step F:  the picture to blink with, or NULL
	CGAffineTransform	itsBlinkTransform;	//	its pixels to the field's
	NSArray<NSString *>	*itsBlinkLabels;	//	the field's and its
	NSTimer				*itsZoomTimer;		//	since version 6.2.2:  the viewer mode's continuous zoom, while it runs
	NSTimeInterval		itsZoomTime;		//	and the time of its last step (the system's uptime)
}

- (instancetype)initWithFrame:(NSRect)aFrame
{
	self = [super initWithFrame:aFrame];
	if (self != nil)
	{
		_pointsPerPixel	= 1.0;
		itsLoadQueue	= dispatch_queue_create("Deep field tiles", DISPATCH_QUEUE_SERIAL);
		itsPending		= [NSMutableSet set];
		itsStretchedTiles = [[NSCache alloc] init];	//	step E
		[itsStretchedTiles setTotalCostLimit:256 << 20];
		DeepFieldStretchTable(0.0, 0.0, itsStretchTable);
		_lastZoomSpeed	= DEEP_FIELD_DEFAULT_ZOOM_SPEED;	//	since version 6.2.2
	}
	return self;
}

- (void)dealloc
{
	if (itsBlinkImage != NULL)	//	step F
		CGImageRelease(itsBlinkImage);
}

- (BOOL)isOpaque					{ return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)anEvent	{ return YES; }
- (BOOL)acceptsFirstResponder		{ return YES; }	//	step F:  the keyboard

- (void)setPyramid:(DeepFieldPyramid *)aPyramid
{
	_pyramid = aPyramid;
	[itsPending removeAllObjects];
	[itsStretchedTiles removeAllObjects];	//	step E
	if (aPyramid != nil)
	{
		_center = NSMakePoint(0.5 * [aPyramid width], 0.5 * [aPyramid height]);
		for (NSView *theSubview in [self subviews])	//	since version 6.3.8:  a field's image hides the card for a
			if ([theSubview isKindOfClass:[DeepFieldMissingView class]])	//	missing field, however it came
				[theSubview setHidden:YES];
	}
	[self setNeedsDisplay:YES];
}

- (void)setPointsPerPixel:(double)aPointsPerPixel
{
	if (aPointsPerPixel != _pointsPerPixel)
	{
		_pointsPerPixel = aPointsPerPixel;
		[self setNeedsDisplay:YES];
	}
}

- (void)setCenter:(NSPoint)aCenter
{
	_center = aCenter;
	[self setNeedsDisplay:YES];
}

- (void)setMessage:(NSString *)aMessage
{
	_message = [aMessage copy];
	[self setNeedsDisplay:YES];
}

- (void)setHasSkyMapping:(bool)aFlag
{
	_hasSkyMapping = aFlag;
	[self setNeedsDisplayInRect:POINTER_TEXT_BOX];
}

- (void)setBrightness:(double)aBrightness
{
	//	Step E.
	_brightness = DeepFieldHeldBrightness(aBrightness);
	[self stretchChanged];
}

- (void)setLogStretch:(double)aLogStretch
{
	_logStretch = DeepFieldHeldLogStretch(aLogStretch);
	[self stretchChanged];
}

- (void)stretchChanged
{
	unsigned int	i;

	DeepFieldStretchTable(_brightness, _logStretch, itsStretchTable);
	_adjusted = false;
	for (i = 0; i < 256; i++)
		if (itsStretchTable[i] != i)
			_adjusted = true;
	[itsStretchedTiles removeAllObjects];
	[self setNeedsDisplay:YES];
}

- (CGImageRef)copyShownTile:(CGImageRef)aTile key:(NSString *)aKey CF_RETURNS_RETAINED
{
	//	The tile as shown, retained:  with the brightness and the stretch applied when they aren't none (step E).
	id			theStretched;
	CGImageRef	theImage;

	if ( ! _adjusted )
		return CGImageRetain(aTile);
	theStretched = [itsStretchedTiles objectForKey:aKey];
	if (theStretched != nil)
		return CGImageRetain((__bridge CGImageRef) theStretched);
	theImage = DeepFieldCreateStretchedImage(aTile, itsStretchTable);
	if (theImage == NULL)
		return CGImageRetain(aTile);
	[itsStretchedTiles setObject:(__bridge id) theImage forKey:aKey cost:CGImageGetBytesPerRow(theImage) * CGImageGetHeight(theImage)];
	return theImage;
}

- (double)backingScale
{
	double	b	= ([self window] != nil ? [[self window] backingScaleFactor] : 1.0);

	return b > 0.0 ? b : 1.0;
}

- (double)scaleBarArcseconds
{
	//	The longest round length that spans at most 160 points (or the shortest one).
	double			theArcsecPerPoint;
	unsigned int	i;
	double			theLength	= gScaleBarLengths[0];

	if (_pyramid == nil || ! (_pointsPerPixel > 0.0))
		return 0.0;
	theArcsecPerPoint = [self arcsecPerPixel] / _pointsPerPixel;
	for (i = 0; i < sizeof(gScaleBarLengths) / sizeof(gScaleBarLengths[0]); i++)
		if (gScaleBarLengths[i] / theArcsecPerPoint <= 160.0)
			theLength = gScaleBarLengths[i];
	return theLength;
}

- (double)arcsecPerPixel
{
	return _arcsecPerPixel > 0.0 ? _arcsecPerPixel : 1.0;
}

static double SnapToPixels(double x, double b)
{
	return round(x * b) / b;
}

- (CGRect)viewRectOfImageRectX0:(double)x0 y0:(double)y0 x1:(double)x1 y1:(double)y1
{
	//	The rectangle in the view that the image pixels from (x0, y0) to (x1, y1) cover, with the image's
	//	y counted down from its top, its edges on the screen's pixels so that tiles meet without seams.
	NSRect	theBounds	= [self bounds];
	double	mx			= NSMidX(theBounds),
			my			= NSMidY(theBounds),
			s			= _pointsPerPixel,
			b			= [self backingScale],
			theLeft		= SnapToPixels(mx + (x0 - _center.x) * s, b),
			theRight	= SnapToPixels(mx + (x1 - _center.x) * s, b),
			theTop		= SnapToPixels(my - (y0 - _center.y) * s, b),
			theBottom	= SnapToPixels(my - (y1 - _center.y) * s, b);

	return CGRectMake(theLeft, theBottom, theRight - theLeft, theTop - theBottom);
}

- (void)drawRect:(NSRect)aDirtyRect
{
	CGContextRef	theContext	= [[NSGraphicsContext currentContext] CGContext];
	NSRect			theBounds	= [self bounds];
	DeepFieldPyramid	*p		= _pyramid;
	unsigned int	theTop,
					theLevel,
					c,
					r,
					c0,
					c1,
					r0,
					r1,
					theColumns,
					theRows;
	double			s			= _pointsPerPixel,
					b			= [self backingScale],
					thePixels,
					sx,
					sy,
					mx			= NSMidX(theBounds),
					my			= NSMidY(theBounds),
					x0,
					x1,
					y0,
					y1;
	CGImageRef		theTile,
					theShown;	//	step E:  the tile as shown

	//	The image and its tiles reach beyond the view, which since macOS 14 doesn't clip by itself.
	CGContextClipToRect(theContext, NSRectToCGRect(NSIntersectionRect(aDirtyRect, theBounds)));
	CGContextSetRGBFillColor(theContext, 0.0, 0.0, 0.0, 1.0);
	CGContextFillRect(theContext, NSRectToCGRect(aDirtyRect));

	if (p == nil || ! [p isPrepared] || ! (s > 0.0))
	{
		[self drawMessage:(_message != nil ? _message : @"")];
		return;
	}

	if (_blinkShown && itsBlinkImage != NULL)	//	step F:  the other picture, in place of the field
	{
		[self drawBlinkImage];
		[self drawOverlays];
		return;
	}

	//	the whole image at the coarsest level, under the finer tiles until they've loaded
	theTop = [p numLevels] - 1;
	theTile = [p copyTileAtLevel:theTop column:0 row:0 load:true];
	if (theTile != NULL)
	{
		theShown = [self copyShownTile:theTile key:[NSString stringWithFormat:@"%u/0/0", theTop]];	//	step E
		CGImageRelease(theTile);
		CGContextSetInterpolationQuality(theContext, kCGInterpolationHigh);
		CGContextDrawImage(theContext, [self viewRectOfImageRectX0:0.0 y0:0.0 x1:[p width] y1:[p height]], theShown);
		CGImageRelease(theShown);
	}

	//	the level whose pixels are just finer than the screen's
	thePixels	= s * b;	//	the screen's pixels per image pixel
	theLevel	= (thePixels >= 1.0 ? 0 : (unsigned int) fmin(floor(log2(1.0 / thePixels)), (double) theTop));
	_levelDrawn	= theLevel;
	if (theLevel < theTop)
	{
		sx			= (double) [p widthOfLevel:theLevel]  / [p width];		//	the level's pixels per image pixel
		sy			= (double) [p heightOfLevel:theLevel] / [p height];
		theColumns	= ([p widthOfLevel:theLevel]  + DEEP_FIELD_TILE_SIZE - 1) / DEEP_FIELD_TILE_SIZE;
		theRows		= ([p heightOfLevel:theLevel] + DEEP_FIELD_TILE_SIZE - 1) / DEEP_FIELD_TILE_SIZE;
		x0 = fmax(_center.x + (NSMinX(aDirtyRect) - mx) / s, 0.0);
		x1 = fmin(_center.x + (NSMaxX(aDirtyRect) - mx) / s, [p width]);
		y0 = fmax(_center.y - (NSMaxY(aDirtyRect) - my) / s, 0.0);
		y1 = fmin(_center.y - (NSMinY(aDirtyRect) - my) / s, [p height]);
		if (x0 < x1 && y0 < y1)
		{
			c0 = (unsigned int) fmin(floor(x0 * sx / DEEP_FIELD_TILE_SIZE), theColumns - 1);
			c1 = (unsigned int) fmin(floor(x1 * sx / DEEP_FIELD_TILE_SIZE), theColumns - 1);
			r0 = (unsigned int) fmin(floor(y0 * sy / DEEP_FIELD_TILE_SIZE), theRows - 1);
			r1 = (unsigned int) fmin(floor(y1 * sy / DEEP_FIELD_TILE_SIZE), theRows - 1);
			CGContextSetInterpolationQuality(theContext, thePixels / sx >= 1.5 ? kCGInterpolationNone : kCGInterpolationHigh);
			for (r = r0; r <= r1; r++)
			{
				for (c = c0; c <= c1; c++)
				{
					theTile = [p copyTileAtLevel:theLevel column:c row:r load:_synchronousLoading];
					if (theTile == NULL)
					{
						[self requestTileAtLevel:theLevel column:c row:r];
						continue;
					}
					theShown = [self copyShownTile:theTile key:[NSString stringWithFormat:@"%u/%u/%u", theLevel, c, r]];	//	step E
					CGContextDrawImage(theContext,
						[self viewRectOfImageRectX0:(c * DEEP_FIELD_TILE_SIZE) / sx
												 y0:(r * DEEP_FIELD_TILE_SIZE) / sy
												 x1:(c * DEEP_FIELD_TILE_SIZE + CGImageGetWidth (theTile)) / sx
												 y1:(r * DEEP_FIELD_TILE_SIZE + CGImageGetHeight(theTile)) / sy],
						theShown);
					CGImageRelease(theShown);
					CGImageRelease(theTile);
				}
			}
		}
	}

	[self drawOverlays];
}

- (void)drawOverlays
{
	//	What goes over the image:  the marks, the scale bar, the marks' key and status, the navigator, the
	//	position under the pointer and, while blinking, which picture is shown.
	if (_marks != nil)	//	step C
		[self drawMarks];
	[self drawScaleBar];
	if (_marks != nil)
		[self drawMarkKey];
	if (_markStatus != nil)
		[self drawMarkStatus];
	[self drawNavigator];		//	step F
	[self drawPointerText];
	if (itsBlinkImage != NULL)
		[self drawBlinkLabel];
}

- (void)requestTileAtLevel:(unsigned int)aLevel column:(unsigned int)aColumn row:(unsigned int)aRow
{
	NSString			*theKey		= [NSString stringWithFormat:@"%u/%u/%u", aLevel, aColumn, aRow];
	DeepFieldPyramid	*thePyramid	= _pyramid;
	__weak DeepFieldView	*theView	= self;

	if ([itsPending containsObject:theKey])
		return;
	[itsPending addObject:theKey];
	dispatch_async(itsLoadQueue,
	^{
		CGImageRef	theTile	= [thePyramid copyTileAtLevel:aLevel column:aColumn row:aRow load:true];

		if (theTile != NULL)
			CGImageRelease(theTile);	//	it stays in the pyramid's cache
		dispatch_async(dispatch_get_main_queue(),
		^{
			DeepFieldView	*v	= theView;

			if (v == nil || [v pyramid] != thePyramid)
				return;
			[v->itsPending removeObject:theKey];
			[v setNeedsDisplay:YES];
		});
	});
}

- (void)drawMessage:(NSString *)aMessage
{
	//	In 16-point type since version 6.3.8 (14 before).
	NSDictionary	*theAttributes	= @{NSFontAttributeName: [NSFont systemFontOfSize:16.0],
										NSForegroundColorAttributeName: [NSColor colorWithWhite:0.85 alpha:1.0]};
	NSRect			theBounds		= NSInsetRect([self bounds], 24.0, 24.0),
					theRect;

	theRect = [aMessage boundingRectWithSize:theBounds.size options:NSStringDrawingUsesLineFragmentOrigin attributes:theAttributes];
	theRect.origin.x = NSMidX(theBounds) - 0.5 * NSWidth(theRect);
	theRect.origin.y = NSMidY(theBounds) - 0.5 * NSHeight(theRect);
	[aMessage drawWithRect:theRect options:NSStringDrawingUsesLineFragmentOrigin attributes:theAttributes];
}

- (void)drawScaleBar
{
	double			theArcsec	= [self scaleBarArcseconds],
					theLength	= theArcsec * _pointsPerPixel / [self arcsecPerPixel],
					x			= 16.0,
					y			= 16.0;
	NSString		*theLabel	= DeepFieldAngleText(theArcsec);
	NSDictionary	*theAttributes	= @{NSFontAttributeName: [NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium],
											NSForegroundColorAttributeName: [NSColor whiteColor]};
	NSSize			theLabelSize	= [theLabel sizeWithAttributes:theAttributes];
	NSBezierPath	*thePath;

	if ( ! (theLength > 0.0) )
		return;
	[[NSColor colorWithWhite:0.0 alpha:0.55] setFill];
	[[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(x - 8.0, y - 8.0, fmax(theLength, theLabelSize.width) + 16.0, theLabelSize.height + 22.0)
									 xRadius:5.0 yRadius:5.0] fill];
	thePath = [NSBezierPath bezierPath];
	[thePath moveToPoint:NSMakePoint(x, y + 6.0)];				[thePath lineToPoint:NSMakePoint(x, y)];
	[thePath lineToPoint:NSMakePoint(x + theLength, y)];		[thePath lineToPoint:NSMakePoint(x + theLength, y + 6.0)];
	[thePath setLineWidth:2.0];
	[[NSColor whiteColor] setStroke];
	[thePath stroke];
	[theLabel drawAtPoint:NSMakePoint(x + 0.5 * (theLength - theLabelSize.width), y + 8.0) withAttributes:theAttributes];
}

#pragma mark redshift marks

- (void)setMarks:(NSArray<DeepFieldMark *> *)aMarks
{
	_marks				= [aMarks copy];
	_markUnderPointer	= nil;
	_chosenMark			= nil;
	[self setNeedsDisplay:YES];
}

- (void)setChosenMark:(DeepFieldMark *)aMark
{
	_chosenMark = aMark;
	[self setNeedsDisplay:YES];
}

- (void)setMarkColors:(NSArray<NSColor *> *)aColors
{
	_markColors = [aColors copy];
	[self setNeedsDisplay:YES];
}

- (void)setMarkRedshiftRange:(double)aRange
{
	_markRedshiftRange = aRange;
	[self setNeedsDisplay:YES];
}

- (void)setMarkNumbers:(bool)aFlag
{
	_markNumbers = aFlag;
	[self setNeedsDisplay:YES];
}

- (void)setMarkStatus:(NSString *)aStatus
{
	_markStatus = [aStatus copy];
	[self setNeedsDisplay:YES];
}

- (NSPoint)viewPointOfImagePoint:(NSPoint)anImagePoint
{
	//	Where an image point (x to the right, y down, in image pixels) is in the view.
	NSRect	theBounds	= [self bounds];

	return NSMakePoint(NSMidX(theBounds) + (anImagePoint.x - _center.x) * _pointsPerPixel,
					   NSMidY(theBounds) - (anImagePoint.y - _center.y) * _pointsPerPixel);
}

- (NSColor *)colorOfRedshift:(double)aRedshift
{
	//	The main view's color for z, from the colors spaced evenly in t = ln(1+z) / ln(1+z_max),
	//	as RedshiftColorParameter() places them.
	NSUInteger	n	= [_markColors count];
	double		t;

	if (n == 0)
		return [NSColor whiteColor];
	t = (aRedshift > 0.0 && _markRedshiftRange > 0.0 ? log1p(aRedshift) / log1p(_markRedshiftRange) : 0.0);
	return _markColors[(NSUInteger) lround(fmin(fmax(t, 0.0), 1.0) * (n - 1))];
}

- (DeepFieldMark *)markNearViewPoint:(NSPoint)aViewPoint
{
	DeepFieldMark	*theNearest	= nil;
	double			theBest		= MARK_REACH * MARK_REACH,
					d2;
	NSPoint			p;

	if (_pyramid == nil || ! [_pyramid isPrepared])
		return nil;
	for (DeepFieldMark *m in _marks)
	{
		p	= [self viewPointOfImagePoint:NSMakePoint([m x], [m y])];
		d2	= (p.x - aViewPoint.x) * (p.x - aViewPoint.x) + (p.y - aViewPoint.y) * (p.y - aViewPoint.y);
		if (d2 <= theBest)
		{
			theBest		= d2;
			theNearest	= m;
		}
	}
	return theNearest;
}

- (void)drawMarks
{
	//	A ring for each mark in sight, in the main view's color for its redshift:  solid for a
	//	spectroscopic redshift, dashed for the others.  Each ring has a dark edge, to show on bright parts.
	CGContextRef		theContext	= [[NSGraphicsContext currentContext] CGContext];
	NSRect				theSight	= NSInsetRect([self bounds], -2.0 * MARK_RADIUS, -2.0 * MARK_RADIUS);
	NSMutableArray<DeepFieldMark *>	*theVisible	= [NSMutableArray array];
	NSMutableArray<NSValue *>		*thePoints	= [NSMutableArray array];
	NSUInteger			n			= ([_markColors count] > 0 ? [_markColors count] : 1),
						i,
						k,
						theStyle;
	CGMutablePathRef	theEdges,
						*thePaths;
	double				r,
						t;
	NSPoint				p;
	static const CGFloat	theDashes[2]	= {3.0, 2.0};
	NSDictionary		*theAttributes;
	NSShadow			*theShadow;
	DeepFieldMark		*theShownMark;

	for (DeepFieldMark *m in _marks)
	{
		p = [self viewPointOfImagePoint:NSMakePoint([m x], [m y])];
		if (NSPointInRect(p, theSight))
		{
			[theVisible addObject:m];
			[thePoints addObject:[NSValue valueWithPoint:p]];
		}
	}
	if ([theVisible count] == 0)
		return;
	r = ([theVisible count] > MARKS_CROWDED ? MARK_RADIUS_CROWDED : MARK_RADIUS);

	thePaths = calloc(2 * n, sizeof(CGMutablePathRef));
	if (thePaths == NULL)
		return;
	theEdges = CGPathCreateMutable();
	for (i = 0; i < [theVisible count]; i++)
	{
		p	= [thePoints[i] pointValue];
		t	= ([theVisible[i] z] > 0.0 && _markRedshiftRange > 0.0 ? log1p([theVisible[i] z]) / log1p(_markRedshiftRange) : 0.0);
		k	= (NSUInteger) lround(fmin(fmax(t, 0.0), 1.0) * (n - 1));
		theStyle = ([theVisible[i] spectroscopic] ? 0 : 1);
		if (thePaths[theStyle * n + k] == NULL)
			thePaths[theStyle * n + k] = CGPathCreateMutable();
		CGPathAddEllipseInRect(thePaths[theStyle * n + k], NULL, CGRectMake(p.x - r, p.y - r, 2.0 * r, 2.0 * r));
		CGPathAddEllipseInRect(theEdges, NULL, CGRectMake(p.x - r, p.y - r, 2.0 * r, 2.0 * r));
	}
	CGContextSaveGState(theContext);
	CGContextSetRGBStrokeColor(theContext, 0.0, 0.0, 0.0, 0.6);
	CGContextSetLineWidth(theContext, r > MARK_RADIUS_CROWDED ? 3.5 : 2.5);
	CGContextAddPath(theContext, theEdges);
	CGContextStrokePath(theContext);
	CGPathRelease(theEdges);
	CGContextSetLineWidth(theContext, r > MARK_RADIUS_CROWDED ? 1.5 : 1.0);
	for (theStyle = 0; theStyle < 2; theStyle++)
	{
		CGContextSetLineDash(theContext, 0.0, theStyle == 0 ? NULL : theDashes, theStyle == 0 ? 0 : 2);
		for (k = 0; k < n; k++)
		{
			if (thePaths[theStyle * n + k] == NULL)
				continue;
			CGContextSetStrokeColorWithColor(theContext,
				[([_markColors count] > 0 ? _markColors[k] : [NSColor whiteColor]) CGColor]);
			CGContextAddPath(theContext, thePaths[theStyle * n + k]);
			CGContextStrokePath(theContext);
			CGPathRelease(thePaths[theStyle * n + k]);
		}
	}
	free(thePaths);
	CGContextRestoreGState(theContext);

	//	the redshifts beside the marks, when asked for and not too many
	if (_markNumbers && [theVisible count] <= MARK_NUMBERS_MAX)
	{
		theShadow = [[NSShadow alloc] init];
		[theShadow setShadowColor:[NSColor blackColor]];
		[theShadow setShadowBlurRadius:2.0];
		[theShadow setShadowOffset:NSMakeSize(0.0, 0.0)];
		for (i = 0; i < [theVisible count]; i++)
		{
			p = [thePoints[i] pointValue];
			theAttributes = @{	NSFontAttributeName:			[NSFont systemFontOfSize:10.0 weight:NSFontWeightMedium],
								NSForegroundColorAttributeName:	[self colorOfRedshift:[theVisible[i] z]],
								NSShadowAttributeName:			theShadow	};
			[DeepFieldRedshiftText([theVisible[i] z]) drawAtPoint:NSMakePoint(p.x + r + 2.0, p.y - 6.0) withAttributes:theAttributes];
		}
	}

	//	the mark under the pointer, or else the one chosen from the Marks menu (step F), and what NED says of it
	theShownMark = (_markUnderPointer != nil ? _markUnderPointer : _chosenMark);
	if (theShownMark != nil && [theVisible indexOfObjectIdenticalTo:theShownMark] != NSNotFound)
		[self drawMarkInformation:theShownMark radius:r];
}

static NSString *ObjectTypeText(NSString *aType)
{
	//	A few of NED's object types, in words;  the others as NED gives them.
	NSDictionary<NSString *, NSString *>	*theWords	= @{
		@"G":		@"galaxy",				@"QSO":		@"quasar",
		@"GPair":	@"pair of galaxies",	@"GTrpl":	@"triple galaxy",
		@"GGroup":	@"group of galaxies",	@"GClstr":	@"cluster of galaxies",
		@"Q_Lens":	@"lensed quasar",		@"G_Lens":	@"lensed galaxy",
		@"RadioS":	@"radio source",		@"IrS":		@"infrared source",
		@"UvS":		@"ultraviolet source",	@"XrayS":	@"X-ray source",
		@"VisS":	@"visible source",		@"EmLS":	@"emission-line source",
		@"AbLS":	@"absorption-line system",	@"SN":	@"supernova"	};
	NSString	*theWord	= theWords[aType];

	if ([aType length] == 0)
		return @"type not given";
	return theWord != nil ? [NSString stringWithFormat:@"%@ (%@)", theWord, aType] : aType;
}

- (void)drawMarkInformation:(DeepFieldMark *)aMark radius:(double)aRadius
{
	NSPoint			p			= [self viewPointOfImagePoint:NSMakePoint([aMark x], [aMark y])];
	NSString		*theText	= [NSString stringWithFormat:@"%@\nz = %.6g  (%@)\n%@\n%@",
									[[aMark name] length] > 0 ? [aMark name] : @"(no name)",
									[aMark z], DeepFieldRedshiftFlagText([aMark flag]), ObjectTypeText([aMark type]),
									DeepFieldPositionText([aMark ra], [aMark dec])];
	NSDictionary	*theAttributes	= @{NSFontAttributeName:			[NSFont systemFontOfSize:11.0],
										NSForegroundColorAttributeName:	[NSColor whiteColor]};
	NSRect			theBounds	= [self bounds],
					theBox;
	NSBezierPath	*theRing;

	theRing = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(p.x - aRadius - 3.0, p.y - aRadius - 3.0, 2.0 * aRadius + 6.0, 2.0 * aRadius + 6.0)];
	[theRing setLineWidth:2.0];
	[[NSColor whiteColor] setStroke];
	[theRing stroke];

	theBox			= [theText boundingRectWithSize:NSMakeSize(360.0, 200.0) options:NSStringDrawingUsesLineFragmentOrigin attributes:theAttributes];
	theBox.size		= NSMakeSize(ceil(NSWidth(theBox)) + 16.0, ceil(NSHeight(theBox)) + 10.0);
	theBox.origin	= NSMakePoint(p.x + aRadius + 8.0, p.y - aRadius - 8.0 - NSHeight(theBox));
	if (NSMaxX(theBox) > NSMaxX(theBounds) - 4.0)
		theBox.origin.x = p.x - aRadius - 8.0 - NSWidth(theBox);
	if (NSMinY(theBox) < NSMinY(theBounds) + 4.0)
		theBox.origin.y = p.y + aRadius + 8.0;
	theBox.origin.x = fmax(theBox.origin.x, NSMinX(theBounds) + 4.0);
	theBox.origin.y = fmin(theBox.origin.y, NSMaxY(theBounds) - 4.0 - NSHeight(theBox));
	[[NSColor colorWithWhite:0.0 alpha:0.78] setFill];
	[[NSBezierPath bezierPathWithRoundedRect:theBox xRadius:5.0 yRadius:5.0] fill];
	[theText drawWithRect:NSInsetRect(theBox, 8.0, 5.0) options:NSStringDrawingUsesLineFragmentOrigin attributes:theAttributes];
}

- (void)drawMarkKey
{
	//	At the bottom right:  the colors from z = 0 to z_max, as the main view's color bar has them,
	//	and what solid and dashed rings mean.
	NSRect			theBounds	= [self bounds],
					theBar,
					theBox;
	NSDictionary	*theAttributes	= @{NSFontAttributeName:			[NSFont systemFontOfSize:10.0],
										NSForegroundColorAttributeName:	[NSColor colorWithWhite:0.92 alpha:1.0]};
	double			theWidth	= 150.0,
					theRange	= (_markRedshiftRange > 0.0 ? _markRedshiftRange : 1.0),
					t,
					x,
					theLastRight;
	NSUInteger		i,
					n			= [_markColors count];
	bool			theDashedFlag	= false;
	NSString		*theLabel,
					*theKey;
	NSSize			theSize;
	NSBezierPath	*theRing;
	static const double	theRoundValues[] = {0.1, 0.3, 1.0, 3.0, 10.0, 30.0, 100.0};
	static const CGFloat	theDashes[2]	= {3.0, 2.0};

	for (DeepFieldMark *m in _marks)
		if ( ! [m spectroscopic] )
			theDashedFlag = true;
	theKey	= (theDashedFlag ? @"spectroscopic" : @"spectroscopic redshift z");
	theSize	= [theKey sizeWithAttributes:theAttributes];
	if (theDashedFlag)
		theSize.width += 24.0 + [@"other" sizeWithAttributes:theAttributes].width + 10.0;
	theBox	= NSMakeRect(NSMaxX(theBounds) - 16.0 - fmax(theWidth, theSize.width + 18.0) - 8.0, 8.0,
						 fmax(theWidth, theSize.width + 18.0) + 16.0, 8.0 + 14.0 + 13.0 + theSize.height + 8.0);
	[[NSColor colorWithWhite:0.0 alpha:0.55] setFill];
	[[NSBezierPath bezierPathWithRoundedRect:theBox xRadius:5.0 yRadius:5.0] fill];

	//	the bar
	theBar = NSMakeRect(NSMaxX(theBox) - 8.0 - theWidth, NSMaxY(theBox) - 8.0 - 8.0, theWidth, 8.0);
	for (i = 0; i < (NSUInteger) theWidth; i++)
	{
		t = (i + 0.5) / theWidth;
		[(n > 0 ? _markColors[(NSUInteger) lround(t * (n - 1))] : [NSColor whiteColor]) setFill];
		NSRectFill(NSMakeRect(NSMinX(theBar) + i, NSMinY(theBar), 1.0, NSHeight(theBar)));
	}

	//	its labels:  z = 0, round values that leave room, and z_max
	theLabel	= [NSString stringWithFormat:@"%g", theRange];
	theSize		= [theLabel sizeWithAttributes:theAttributes];
	[theLabel drawAtPoint:NSMakePoint(NSMaxX(theBar) - theSize.width, NSMinY(theBar) - 2.0 - theSize.height) withAttributes:theAttributes];
	x = NSMaxX(theBar) - theSize.width;
	[@"z = 0" drawAtPoint:NSMakePoint(NSMinX(theBar), NSMinY(theBar) - 2.0 - theSize.height) withAttributes:theAttributes];
	theLastRight = NSMinX(theBar) + [@"z = 0" sizeWithAttributes:theAttributes].width;
	for (i = 0; i < sizeof(theRoundValues) / sizeof(theRoundValues[0]); i++)
	{
		if ( ! (theRoundValues[i] < 0.8 * theRange) )
			break;
		theLabel	= [NSString stringWithFormat:@"%g", theRoundValues[i]];
		theSize		= [theLabel sizeWithAttributes:theAttributes];
		t			= log1p(theRoundValues[i]) / log1p(theRange);
		if (NSMinX(theBar) + t * theWidth - 0.5 * theSize.width < theLastRight + 5.0
		 || NSMinX(theBar) + t * theWidth + 0.5 * theSize.width > x - 5.0)
			continue;
		[theLabel drawAtPoint:NSMakePoint(NSMinX(theBar) + t * theWidth - 0.5 * theSize.width, NSMinY(theBar) - 2.0 - theSize.height)
			   withAttributes:theAttributes];
		theLastRight = NSMinX(theBar) + t * theWidth + 0.5 * theSize.width;
	}

	//	the rings' key:  a solid ring for a spectroscopic redshift, and a dashed one for the others when they're shown
	theSize = [theKey sizeWithAttributes:theAttributes];
	[[NSColor colorWithWhite:0.92 alpha:1.0] setStroke];
	theRing = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMinX(theBox) + 8.0, NSMinY(theBox) + 6.0 + 0.5 * theSize.height - 5.0, 10.0, 10.0)];
	[theRing setLineWidth:1.5];
	[theRing stroke];
	[theKey drawAtPoint:NSMakePoint(NSMinX(theBox) + 24.0, NSMinY(theBox) + 6.0) withAttributes:theAttributes];
	if (theDashedFlag)
	{
		x = NSMinX(theBox) + 24.0 + [theKey sizeWithAttributes:theAttributes].width + 10.0;
		theRing = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(x, NSMinY(theBox) + 6.0 + 0.5 * theSize.height - 5.0, 10.0, 10.0)];
		[theRing setLineWidth:1.5];
		[theRing setLineDash:theDashes count:2 phase:0.0];
		[theRing stroke];
		[@"other" drawAtPoint:NSMakePoint(x + 16.0, NSMinY(theBox) + 6.0) withAttributes:theAttributes];
	}
}

- (void)drawMarkStatus
{
	NSDictionary	*theAttributes	= @{NSFontAttributeName:			[NSFont systemFontOfSize:12.0],
										NSForegroundColorAttributeName:	[NSColor whiteColor]};
	NSSize			theSize			= [_markStatus sizeWithAttributes:theAttributes];
	NSRect			theBounds		= [self bounds],
					theBox			= NSMakeRect(NSMinX(theBounds) + 8.0, NSMaxY(theBounds) - 8.0 - theSize.height - 10.0,
												 theSize.width + 16.0, theSize.height + 10.0);

	[[NSColor colorWithWhite:0.0 alpha:0.65] setFill];
	[[NSBezierPath bezierPathWithRoundedRect:theBox xRadius:5.0 yRadius:5.0] fill];
	[_markStatus drawAtPoint:NSMakePoint(NSMinX(theBox) + 8.0, NSMinY(theBox) + 5.0) withAttributes:theAttributes];
}

- (void)updateTrackingAreas
{
	[super updateTrackingAreas];
	if (itsTrackingArea != nil)
		[self removeTrackingArea:itsTrackingArea];
	itsTrackingArea = [[NSTrackingArea alloc] initWithRect:NSZeroRect
						options:(NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect)
						owner:self userInfo:nil];
	[self addTrackingArea:itsTrackingArea];
}

- (void)mouseMoved:(NSEvent *)anEvent
{
	NSPoint			p	= [self convertPoint:[anEvent locationInWindow] fromView:nil];
	DeepFieldMark	*theMark;

	[self setPointer:p inView:true];	//	step F
	if (_marks == nil)
		return;
	theMark = (NSPointInRect(p, [self navigatorRect]) ? nil : [self markNearViewPoint:p]);
	if (theMark != _markUnderPointer)
	{
		_markUnderPointer = theMark;
		[self setNeedsDisplay:YES];
	}
}

- (void)mouseExited:(NSEvent *)anEvent
{
	[self setPointer:NSZeroPoint inView:false];	//	step F
	if (_markUnderPointer != nil)
	{
		_markUnderPointer = nil;
		[self setNeedsDisplay:YES];
	}
}

#pragma mark position, navigator and keyboard

//	Added December 2026 (step F of the image-viewer plan).

- (NSPoint)imagePointOfViewPoint:(NSPoint)aViewPoint
{
	NSRect	theBounds	= [self bounds];
	double	s			= (_pointsPerPixel > 0.0 ? _pointsPerPixel : 1.0);

	return NSMakePoint(_center.x + (aViewPoint.x - NSMidX(theBounds)) / s,
					   _center.y - (aViewPoint.y - NSMidY(theBounds)) / s);
}

- (NSString *)pointerTextAtViewPoint:(NSPoint)aViewPoint
{
	//	The position on the sky under the point when the window knows where the image is, or else the
	//	pixel, counted from 1 at the top left as image programs count them.
	NSPoint	p	= [self imagePointOfViewPoint:aViewPoint];
	double	ra,
			dec;

	if (_pyramid == nil || ! (p.x >= 0.0 && p.x < [_pyramid width] && p.y >= 0.0 && p.y < [_pyramid height]))
		return nil;
	if (_hasSkyMapping)
	{
		DeepFieldSkyOfPixel(&_skyMapping, p.x, p.y, &ra, &dec);
		if (isfinite(ra) && isfinite(dec))
			return DeepFieldPositionText(ra, dec);
	}
	return [NSString stringWithFormat:@"pixel %ld, %ld from the top left", (long) floor(p.x) + 1, (long) floor(p.y) + 1];
}

- (void)drawPointerText
{
	NSString		*theText	= (itsPointerFlag && ! NSPointInRect(itsPointer, [self navigatorRect]) ?
									[self pointerTextAtViewPoint:itsPointer] : nil);
	NSDictionary	*theAttributes	= @{NSFontAttributeName:			[NSFont monospacedDigitSystemFontOfSize:12.0 weight:NSFontWeightRegular],
										NSForegroundColorAttributeName:	[NSColor whiteColor]};
	NSSize			theSize;
	NSRect			theBox;

	if (theText == nil)
		return;
	theSize	= [theText sizeWithAttributes:theAttributes];
	theBox	= NSMakeRect(NSMinX(POINTER_TEXT_BOX), NSMinY(POINTER_TEXT_BOX), fmin(theSize.width + 16.0, NSWidth(POINTER_TEXT_BOX)), theSize.height + 8.0);
	[[NSColor colorWithWhite:0.0 alpha:0.55] setFill];
	[[NSBezierPath bezierPathWithRoundedRect:theBox xRadius:5.0 yRadius:5.0] fill];
	[theText drawAtPoint:NSMakePoint(NSMinX(theBox) + 8.0, NSMinY(theBox) + 4.0) withAttributes:theAttributes];
}

- (NSRect)navigatorRect
{
	NSRect	theBounds	= [self bounds];
	double	w,
			h,
			s			= _pointsPerPixel;

	if (_pyramid == nil || ! (s > 0.0) || [_pyramid width] == 0 || [_pyramid height] == 0
	 || ([_pyramid width] * s <= NSWidth(theBounds) && [_pyramid height] * s <= NSHeight(theBounds))
	 || NSWidth(theBounds) < 3.0 * NAVIGATOR_SIZE || NSHeight(theBounds) < 2.0 * NAVIGATOR_SIZE)
		return NSZeroRect;
	w = NAVIGATOR_SIZE * fmin(1.0, (double) [_pyramid width]  / [_pyramid height]);
	h = NAVIGATOR_SIZE * fmin(1.0, (double) [_pyramid height] / [_pyramid width]);
	return NSMakeRect(round(NSMaxX(theBounds) - 12.0 - w), round(NSMaxY(theBounds) - 12.0 - h), round(w), round(h));
}

- (void)drawNavigator
{
	//	The whole field, small, with the part in sight outlined.
	NSRect			n			= [self navigatorRect],
					theBounds	= [self bounds],
					v;
	DeepFieldPyramid	*p		= _pyramid;
	unsigned int	theTop;
	CGImageRef		theTile,
					theShown;
	CGContextRef	theContext	= [[NSGraphicsContext currentContext] CGContext];
	double			w,
					h,
					s			= _pointsPerPixel,
					x0,
					x1,
					y0,
					y1;
	NSBezierPath	*thePath;

	if (NSIsEmptyRect(n))
		return;
	w		= [p width];
	h		= [p height];
	theTop	= [p numLevels] - 1;
	[[NSColor colorWithWhite:0.0 alpha:0.7] setFill];
	[[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(n, -4.0, -4.0) xRadius:5.0 yRadius:5.0] fill];
	theTile = [p copyTileAtLevel:theTop column:0 row:0 load:false];
	if (theTile != NULL)
	{
		theShown = [self copyShownTile:theTile key:[NSString stringWithFormat:@"%u/0/0", theTop]];
		CGImageRelease(theTile);
		CGContextSaveGState(theContext);
		CGContextSetInterpolationQuality(theContext, kCGInterpolationHigh);
		CGContextDrawImage(theContext, NSRectToCGRect(n), theShown);
		CGContextRestoreGState(theContext);
		CGImageRelease(theShown);
	}
	[[NSColor colorWithWhite:1.0 alpha:0.6] setStroke];
	[NSBezierPath strokeRect:NSInsetRect(n, -0.5, -0.5)];

	//	the part in sight
	x0 = fmax(_center.x - 0.5 * NSWidth (theBounds) / s, 0.0);
	x1 = fmin(_center.x + 0.5 * NSWidth (theBounds) / s, w);
	y0 = fmax(_center.y - 0.5 * NSHeight(theBounds) / s, 0.0);
	y1 = fmin(_center.y + 0.5 * NSHeight(theBounds) / s, h);
	if ( ! (x0 < x1 && y0 < y1) )
		return;
	v = NSMakeRect(NSMinX(n) + NSWidth(n) * x0 / w, NSMaxY(n) - NSHeight(n) * y1 / h,
				   fmax(NSWidth(n) * (x1 - x0) / w, 2.0), fmax(NSHeight(n) * (y1 - y0) / h, 2.0));
	thePath = [NSBezierPath bezierPathWithRect:v];
	[thePath setLineWidth:1.5];
	[[NSColor systemYellowColor] setStroke];
	[thePath stroke];
}

- (void)moveToNavigatorPoint:(NSPoint)aViewPoint
{
	NSRect	n	= [self navigatorRect];

	if (NSIsEmptyRect(n))
		return;
	[self setCenter:NSMakePoint(fmin(fmax((aViewPoint.x - NSMinX(n)) / NSWidth (n), 0.0), 1.0) * [_pyramid width],
								fmin(fmax((NSMaxY(n) - aViewPoint.y) / NSHeight(n), 0.0), 1.0) * [_pyramid height])];
}

- (void)setPointer:(NSPoint)aViewPoint inView:(bool)anInViewFlag
{
	//	Only the box of the position is drawn again.
	itsPointerFlag	= anInViewFlag;
	itsPointer		= aViewPoint;
	[self setNeedsDisplayInRect:POINTER_TEXT_BOX];
}

- (void)setBlinkImage:(CGImageRef)anImage transform:(CGAffineTransform)aTransform labels:(NSArray<NSString *> *)aLabels
{
	if (anImage != NULL)
		CGImageRetain(anImage);
	if (itsBlinkImage != NULL)
		CGImageRelease(itsBlinkImage);
	itsBlinkImage		= anImage;
	itsBlinkTransform	= aTransform;
	itsBlinkLabels		= [aLabels copy];
	if (anImage == NULL)
		_blinkShown = false;
	[self setNeedsDisplay:YES];
}

- (bool)blinking
{
	return itsBlinkImage != NULL;
}

- (void)setBlinkShown:(bool)aFlag
{
	_blinkShown = aFlag;
	[self setNeedsDisplay:YES];
}

- (void)drawBlinkImage
{
	//	The picture's pixels (y down from its top) taken to the field's, and those to the view's.
	CGContextRef		theContext	= [[NSGraphicsContext currentContext] CGContext];
	NSRect				theBounds	= [self bounds];
	double				s			= _pointsPerPixel,
						w			= CGImageGetWidth (itsBlinkImage),
						h			= CGImageGetHeight(itsBlinkImage);
	CGAffineTransform	theFlip		= CGAffineTransformMake(1.0, 0.0, 0.0, -1.0, 0.0, h),
						theView		= CGAffineTransformMake(s, 0.0, 0.0, -s, NSMidX(theBounds) - _center.x * s, NSMidY(theBounds) + _center.y * s);

	CGContextSaveGState(theContext);
	CGContextConcatCTM(theContext, CGAffineTransformConcat(CGAffineTransformConcat(theFlip, itsBlinkTransform), theView));
	CGContextSetInterpolationQuality(theContext, kCGInterpolationHigh);
	CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, w, h), itsBlinkImage);
	CGContextRestoreGState(theContext);
}

- (void)drawBlinkLabel
{
	NSString		*theLabel	= ([itsBlinkLabels count] == 2 ? itsBlinkLabels[_blinkShown ? 1 : 0] : nil);
	NSDictionary	*theAttributes	= @{NSFontAttributeName:			[NSFont systemFontOfSize:12.0 weight:NSFontWeightMedium],
										NSForegroundColorAttributeName:	[NSColor whiteColor]};
	NSSize			theSize;
	NSRect			theBounds	= [self bounds],
					theBox;

	if (theLabel == nil)
		return;
	theSize	= [theLabel sizeWithAttributes:theAttributes];
	theBox	= NSMakeRect(round(NSMidX(theBounds) - 0.5 * theSize.width - 8.0), NSMaxY(theBounds) - 8.0 - theSize.height - 8.0,
						 theSize.width + 16.0, theSize.height + 8.0);
	[[NSColor colorWithWhite:0.0 alpha:0.65] setFill];
	[[NSBezierPath bezierPathWithRoundedRect:theBox xRadius:5.0 yRadius:5.0] fill];
	[theLabel drawAtPoint:NSMakePoint(NSMinX(theBox) + 8.0, NSMinY(theBox) + 4.0) withAttributes:theAttributes];
}

- (void)keyDown:(NSEvent *)anEvent
{
	//	The arrow keys move the field a quarter of the view;  + and - zoom the main view, and the field with
	//	it, as scrolling does;  0 brings the field's center back to the middle, as a double-click does.
	//	Since version 6.2.2, in the viewer mode, + and - zoom the field itself, 0 shows the whole field, 1 its
	//	pixels one to a screen pixel, and Space, R, > and < stop and start the continuous zoom, reverse it,
	//	and make it faster and slower.  (Until version 6.3.14, ] and [ did that.  The key beside ], "\", now
	//	turns the hover explanations on and off, and a key that steers may not sit beside that one.)
	NSString	*theKeys	= [anEvent charactersIgnoringModifiers];
	unichar		k			= ([theKeys length] > 0 ? [theKeys characterAtIndex:0] : 0);
	NSRect		theBounds	= [self bounds];
	NSPoint		theMiddle	= NSMakePoint(NSMidX(theBounds), NSMidY(theBounds));
	double		dx			= 0.0,
				dy			= 0.0,
				s			= _pointsPerPixel,
				theFieldOfView;

	if (_viewerMode)
	{
		switch (k)
		{
			case '+':
			case '=':	[self zoomBy:KEY_ZOOM_FACTOR aboutViewPoint:theMiddle];			return;
			case '-':
			case '_':	[self zoomBy:1.0 / KEY_ZOOM_FACTOR aboutViewPoint:theMiddle];	return;
			case '0':	[self showWholeField];											return;
			case '1':	[self showActualPixels];										return;
			case ' ':	[self setZoomSpeed:(_zoomSpeed != 0.0 ? 0.0 : _lastZoomSpeed)];	return;
			case 'r':
			case 'R':	[self setZoomSpeed:-(_zoomSpeed != 0.0 ? _zoomSpeed : _lastZoomSpeed)];	return;
			case '>':	//	with or without Shift
			case '.':	[self changeZoomSpeedBy:DEEP_FIELD_ZOOM_SPEED_STEP];				return;
			case '<':
			case ',':	[self changeZoomSpeedBy:1.0 / DEEP_FIELD_ZOOM_SPEED_STEP];			return;
			default:	break;	//	the arrow keys, as always
		}
	}

	switch (k)
	{
		case NSLeftArrowFunctionKey:	dx = -KEY_PAN_FRACTION * NSWidth (theBounds);	break;
		case NSRightArrowFunctionKey:	dx = +KEY_PAN_FRACTION * NSWidth (theBounds);	break;
		case NSUpArrowFunctionKey:		dy = -KEY_PAN_FRACTION * NSHeight(theBounds);	break;
		case NSDownArrowFunctionKey:	dy = +KEY_PAN_FRACTION * NSHeight(theBounds);	break;

		case '+':
		case '=':
		case '-':
		case '_':
			theFieldOfView = [_host deepFieldMainFieldOfView];
			if (theFieldOfView > 0.0)
				[_host deepFieldSetMainFieldOfView:(k == '+' || k == '=' ? theFieldOfView / KEY_ZOOM_FACTOR : theFieldOfView * KEY_ZOOM_FACTOR)];
			return;

		case '0':
			if (_pyramid != nil)
				[self setCenter:NSMakePoint(0.5 * [_pyramid width], 0.5 * [_pyramid height])];
			return;

		default:
			[super keyDown:anEvent];
			return;
	}
	if (_pyramid != nil && s > 0.0)
		[self setCenter:NSMakePoint(fmin(fmax(_center.x + dx / s, 0.0), [_pyramid width]),
									fmin(fmax(_center.y + dy / s, 0.0), [_pyramid height]))];
}

#pragma mark dragging

- (void)mouseDown:(NSEvent *)anEvent
{
	itsLastDragPoint = [self convertPoint:[anEvent locationInWindow] fromView:nil];
	[[self window] makeFirstResponder:self];	//	step F:  for the keyboard
	if (_chosenMark != nil)						//	step F:  and lets go of the mark chosen from the menu
		[self setChosenMark:nil];
	itsNavigatorDragFlag = NSPointInRect(itsLastDragPoint, [self navigatorRect]);
	if (itsNavigatorDragFlag)	//	step F:  a click in the navigator moves there
		[self moveToNavigatorPoint:itsLastDragPoint];
	else
	if ([anEvent clickCount] == 2 && _pyramid != nil)	//	double-click:  the field's center back in the middle
		[self setCenter:NSMakePoint(0.5 * [_pyramid width], 0.5 * [_pyramid height])];
}

- (void)mouseDragged:(NSEvent *)anEvent
{
	NSPoint	p	= [self convertPoint:[anEvent locationInWindow] fromView:nil];

	if (itsNavigatorDragFlag)
		[self moveToNavigatorPoint:p];
	else
	if (_pyramid != nil && _pointsPerPixel > 0.0)
		[self setCenter:NSMakePoint(fmin(fmax(_center.x - (p.x - itsLastDragPoint.x) / _pointsPerPixel, 0.0), [_pyramid width]),
									fmin(fmax(_center.y + (p.y - itsLastDragPoint.y) / _pointsPerPixel, 0.0), [_pyramid height]))];
	itsLastDragPoint = p;
	[self setPointer:p inView:NSPointInRect(p, [self bounds])];
}

- (void)mouseUp:(NSEvent *)anEvent
{
	itsNavigatorDragFlag = false;
}

- (void)scrollWheel:(NSEvent *)anEvent
{
	//	Zooming here zooms the main view, so that both keep the same scale.  Since version 6.2.2, in the
	//	viewer mode, it zooms the field itself, about the pointer, as much as the main view zooms for the
	//	same turn of the wheel (see CurvedSpacesGraphicsViewMac.m).
	double	theDelta;

	if ( ! _viewerMode )
	{
		[_host deepFieldScrollWheel:anEvent];
		return;
	}
	theDelta = [anEvent scrollingDeltaY];
	if (theDelta != 0.0)
		[self zoomBy:exp(([anEvent hasPreciseScrollingDeltas] ? 0.01 : 0.1) * theDelta)
		  aboutViewPoint:[self convertPoint:[anEvent locationInWindow] fromView:nil]];
}

- (void)magnifyWithEvent:(NSEvent *)anEvent
{
	//	Since version 6.2.2:  a pinch on the trackpad zooms the field about the pointer, in the viewer mode.
	if (_viewerMode)
		[self zoomBy:1.0 + [anEvent magnification] aboutViewPoint:[self convertPoint:[anEvent locationInWindow] fromView:nil]];
	else
		[super magnifyWithEvent:anEvent];
}

#pragma mark the viewer mode (since version 6.2.2)

- (void)setViewerMode:(bool)aFlag
{
	_viewerMode = aFlag;
	if ( ! aFlag )
		[self setZoomSpeed:0.0];
}

- (void)setZoomSpeed:(double)aSpeed
{
	//	Doublings of the scale per second, at least DEEP_FIELD_MIN_ZOOM_SPEED and at most
	//	DEEP_FIELD_MAX_ZOOM_SPEED either way;  0 (or anything but a number) stops.  Only in the viewer mode.
	double	v	= (_viewerMode && isfinite(aSpeed) ? fmax(fmin(aSpeed, DEEP_FIELD_MAX_ZOOM_SPEED), -DEEP_FIELD_MAX_ZOOM_SPEED) : 0.0);

	if (v != 0.0 && fabs(v) < DEEP_FIELD_MIN_ZOOM_SPEED)
		v = copysign(DEEP_FIELD_MIN_ZOOM_SPEED, v);
	_zoomSpeed = v;
	if (v != 0.0)
		_lastZoomSpeed = v;

	if (v != 0.0 && itsZoomTimer == nil)
	{
		itsZoomTime		= [[NSProcessInfo processInfo] systemUptime];
		itsZoomTimer	= [NSTimer timerWithTimeInterval:(1.0 / 60.0) target:self selector:@selector(zoomTimerFired:)
												userInfo:nil repeats:YES];
		[[NSRunLoop currentRunLoop] addTimer:itsZoomTimer forMode:NSRunLoopCommonModes];
	}
	if (v == 0.0 && itsZoomTimer != nil)
	{
		[itsZoomTimer invalidate];	//	(it keeps the view until then)
		itsZoomTimer = nil;
	}
}

- (void)setLastZoomSpeed:(double)aSpeed
{
	//	The speed the zoom goes on at, held as the zoom's speed is;  anything but a number leaves it.
	if (isfinite(aSpeed) && aSpeed != 0.0)
		_lastZoomSpeed = copysign(fmax(fmin(fabs(aSpeed), DEEP_FIELD_MAX_ZOOM_SPEED), DEEP_FIELD_MIN_ZOOM_SPEED), aSpeed);
}

- (void)changeZoomSpeedBy:(double)aFactor
{
	if ( ! (aFactor > 0.0) )
		return;
	if (_zoomSpeed != 0.0)
		[self setZoomSpeed:_zoomSpeed * aFactor];
	else
		[self setLastZoomSpeed:_lastZoomSpeed * aFactor];
}

- (void)zoomTimerFired:(NSTimer *)aTimer
{
	//	A step for the time since the last, but at most a tenth of a second, so that the field doesn't
	//	jump after a pause.  The zoom stops at the limit it reaches, and keeps its speed for Space and R.
	NSTimeInterval	theTime	= [[NSProcessInfo processInfo] systemUptime];
	double			theMin,
					theMax,
					s;
	bool			theLimitFlag;

	if ( ! [self zoomLimitsMin:&theMin max:&theMax] )
	{
		[self setZoomSpeed:0.0];	//	no field shown
		return;
	}
	if (_motionHeld)	//	since version 6.3.17:  a note is being written
	{
		itsZoomTime = theTime;
		return;
	}
	s = DeepFieldZoomStep(_pointsPerPixel, _zoomSpeed, fmin(theTime - itsZoomTime, 0.1), theMin, theMax, &theLimitFlag);
	itsZoomTime = theTime;
	@autoreleasepool	//	(version 6.3.18, as for the Deep Tiling panel's timer)
	{
		[self setPointsPerPixel:s];
	}
	if (theLimitFlag)
		[self setZoomSpeed:0.0];
}

- (bool)zoomLimitsMin:(double *)aMin max:(double *)aMax
{
	NSRect	theBounds	= [self bounds];

	return _pyramid != nil
		&& DeepFieldZoomLimits([_pyramid width], [_pyramid height], NSWidth(theBounds), NSHeight(theBounds), [self backingScale], aMin, aMax);
}

- (void)zoomBy:(double)aFactor aboutViewPoint:(NSPoint)aViewPoint
{
	//	The image point under aViewPoint stays there, unless the field's center would leave the image.
	//	The scale is held to the limits, but a scale already beyond one isn't pulled back.
	NSRect	theBounds	= [self bounds];
	NSPoint	theImagePoint,
			theCenter;
	double	theMin,
			theMax,
			s;

	if ( ! (aFactor > 0.0 && isfinite(aFactor)) || ! [self zoomLimitsMin:&theMin max:&theMax] || ! (_pointsPerPixel > 0.0) )
		return;
	s = _pointsPerPixel * aFactor;
	s = (aFactor >= 1.0 ? fmin(s, fmax(theMax, _pointsPerPixel)) : fmax(s, fmin(theMin, _pointsPerPixel)));
	theImagePoint	= [self imagePointOfViewPoint:aViewPoint];
	theCenter		= DeepFieldCenterKeeping(theImagePoint, aViewPoint, NSMakePoint(NSMidX(theBounds), NSMidY(theBounds)), s);
	_center			= NSMakePoint(fmin(fmax(theCenter.x, 0.0), [_pyramid width]),
								  fmin(fmax(theCenter.y, 0.0), [_pyramid height]));
	[self setPointsPerPixel:s];
	[self setNeedsDisplay:YES];
}

- (void)showWholeField
{
	NSRect	theBounds	= [self bounds];

	if (_pyramid == nil || ! (NSWidth(theBounds) > 0.0 && NSHeight(theBounds) > 0.0))
		return;
	_center = NSMakePoint(0.5 * [_pyramid width], 0.5 * [_pyramid height]);
	[self setPointsPerPixel:fmin(NSWidth(theBounds) / [_pyramid width], NSHeight(theBounds) / [_pyramid height])];
	[self setNeedsDisplay:YES];
}

- (void)showActualPixels
{
	//	one image pixel to a pixel of the screen, about the view's middle
	NSRect	theBounds	= [self bounds];

	if (_pointsPerPixel > 0.0)
		[self zoomBy:(1.0 / [self backingScale]) / _pointsPerPixel aboutViewPoint:NSMakePoint(NSMidX(theBounds), NSMidY(theBounds))];
}

@end


#pragma mark - the window

static bool DeepFieldIsPresent(const DeepFieldInfo *aField);	//	since version 6.2.2, below

//	The controls above the field stand in four rows:  the field, the main view's synthetic field (since version
//	6.3.13), the picture's brightness (step E) and the viewer mode (since version 6.2.2).  What has no room in its
//	row goes on in another line below it, in the same order, so that nothing is cut off at the window's edge (since
//	version 6.3.15).
//
//	Since version 6.3.18 they have the plain round look, and they and the information line show in the size that the
//	user chose on the Preferences page, or the largest smaller one with which the controls take at most BAR_SHARE of
//	the window's height and the list of fields has room.  In a window too small even for 100 percent the controls show
//	a little smaller, with letters as large as they had up to version 6.3.17.  The field keeps its own size.
#define BAR_MARGIN				 12.0	//	at the left and at the right,
#define BAR_EDGE				  6.0	//		and above the first line and below the last
#define BAR_GAP					  8.0	//	between two controls,
#define BAR_LABEL_GAP			  6.0	//		and between a label and its slider
#define BAR_SHARE				  0.45
#define BAR_SMALLEST_FACTOR		  0.85
#define BAR_WIDEST_LIST			540.0	//	the list of fields, at most
#define BAR_SLIDER_WIDTH		110.0
#define BAR_SPEED_WIDTH			 95.0
#define BAR_ZOOM_TEXT_WIDTH		156.0
#define INFO_HEIGHT				 46.0	//	the information line, at least
#define SMALLEST_WINDOW			NSMakeSize(480.0, 480.0)	//	its contents (420 wide up to version 6.3.17, and 300 high up to 6.3.12)
#define kPrefDeepField			@"DeepField.Field"
#define kPrefOpeningField		@"DeepField.OpeningField"	//	since version 6.2.2:  the field pinned, or none
#define kPrefOpeningFieldBefore	@"DeepField.OpeningFieldBefore"	//	since version 6.3.15:  the one pinned before it, or none

//	The items of the menu of fields that aren't fields (step A of the image-viewer plan).
#define kItemOpenImage			@"#OpenImageFile"
#define kItemScaleAndNorth		@"#ScaleAndNorth"
#define kItemRemoveImage		@"#RemoveImage"
#define kItemSkyCutout			@"#SkyCutout"		//	step B
#define kItemPinField			@"#PinField"		//	since version 6.2.2

//	What was asked for the last sky cutout.
#define kPrefCutoutMap			@"DeepField.CutoutMap"		//	the map's identifier
#define kPrefCutoutPlace		@"DeepField.CutoutPlace"
#define kPrefCutoutDegrees		@"DeepField.CutoutDegrees"	//	across the larger side
#define kPrefCutoutPixels		@"DeepField.CutoutPixels"	//	along the larger side

//	The redshift marks (step C):  the settings, and the items of the Marks menu.
#define kPrefMarks				@"DeepField.RedshiftMarks"			//	on or off
#define kPrefMarksAll			@"DeepField.RedshiftMarksAll"		//	the uncertain and photometric ones too
#define kPrefMarksNumbers		@"DeepField.RedshiftMarksNumbers"	//	each redshift written beside its mark
#define kItemMarksOnOff			@"#MarksOnOff"
#define kItemMarksAll			@"#MarksAll"
#define kItemMarksNumbers		@"#MarksNumbers"
#define kItemMarksAgain			@"#MarksAgain"

//	The brightness and the log stretch (step E).
#define kPrefBrightness			@"DeepField.Brightness"		//	log2 of the gain
#define kPrefLogStretch			@"DeepField.LogStretch"

//	The viewer mode (since version 6.2.2):  on or off, and the zoom's speed, in doublings per second.
#define kPrefViewerMode			@"DeepField.ViewerMode"
#define kPrefZoomSpeed			@"DeepField.ZoomSpeed"

@interface DeepFieldLibrary (OpenedImages)
- (void)removePreparedImagesOfField:(const DeepFieldInfo *)aField except:(NSString *)aFolder;
@end

//	The controls of the sky cutout's question and of the sheet shown while CDS makes it (step B).
@interface DeepFieldCutoutDialog : NSObject <NSTextFieldDelegate>
@property (nonatomic, strong)	NSPopUpButton	*mapPopUp,
												*unitsPopUp;
@property (nonatomic, strong)	NSTextField		*identifierField,
												*placeField,
												*angleField,
												*widthField,
												*heightField,
												*statusText;
@property (nonatomic, strong)	NSWindow		*sheet;
@property (nonatomic, copy)		void			(^cancelAction)(void);
@property (nonatomic)			double			aspect;		//	the shape offered, height over width
- (void)mapChosen:(id)sender;
- (void)cancel:(id)sender;
@end

@implementation DeepFieldCutoutDialog
{
	bool	itsWidthTyped,		//	since step F's try:  typed in by hand in this dialog
		itsHeightTyped;
}

- (void)mapChosen:(id)sender
{
	//	One of the listed maps shows its identifier;  the last item lets any map at CDS be typed.
	NSInteger	i	= [_mapPopUp indexOfSelectedItem];

	if (i >= 0 && i < NUM_DEEP_FIELD_SKY_MAPS)
	{
		[_identifierField setStringValue:@(gDeepFieldSkyMaps[i].itsID)];
		[_identifierField setEnabled:NO];
	}
	else
	{
		[_identifierField setEnabled:YES];
		[[_identifierField window] makeFirstResponder:_identifierField];
	}
}

- (void)cancel:(id)sender
{
	void	(^theAction)(void)	= _cancelAction;	//	(kept while it runs:  it lets this object go)

	if (theAction != nil)
		theAction();
}

- (void)controlTextDidChange:(NSNotification *)aNotification
{
	//	Added December 2026, after the try on a Mac:  the pixels one way follow those typed the other
	//	way, in the shape offered, until they are typed too;  then the two may make any shape.
	id		theField	= [aNotification object];
	double	theNumber	= [[theField stringValue] doubleValue];

	if (theField == _widthField)
	{
		itsWidthTyped = true;
		if ( ! itsHeightTyped && theNumber > 0.0 && _aspect > 0.0 )
			[_heightField setStringValue:[NSString stringWithFormat:@"%.0f", fmax(1.0, round(theNumber * _aspect))]];
	}
	if (theField == _heightField)
	{
		itsHeightTyped = true;
		if ( ! itsWidthTyped && theNumber > 0.0 && _aspect > 0.0 )
			[_widthField setStringValue:[NSString stringWithFormat:@"%.0f", fmax(1.0, round(theNumber / _aspect))]];
	}
}

@end

//	NED's answer for one field (step C), kept until the program quits or NED is asked again.
@interface DeepFieldRedshiftList : NSObject
@property (nonatomic, copy)		NSArray<DeepFieldMark *>	*marks;		//	nil if NED couldn't be asked
@property (nonatomic, copy)		NSString					*error;
@property (nonatomic)			bool						limitReached;
@end

@implementation DeepFieldRedshiftList
@end

//	Since version 6.3.9 (see the header).

bool DeepFieldFrameIsReachable(
	NSRect			aFrame,
	const NSRect	*someVisibleFrames,
	unsigned int	aNumScreens)
{
	NSRect			theBar	= NSMakeRect(NSMinX(aFrame), NSMaxY(aFrame) - DEEP_FIELD_TITLE_BAR,
									NSWidth(aFrame), DEEP_FIELD_TITLE_BAR),
					theOverlap;
	double			theWidth	= fmin(DEEP_FIELD_REACHABLE_WIDTH, NSWidth(aFrame));
	unsigned int	i;

	if (NSWidth(aFrame) <= 0.0 || NSHeight(aFrame) < DEEP_FIELD_TITLE_BAR)
		return false;
	for (i = 0; i < aNumScreens; i++)
	{
		theOverlap = NSIntersectionRect(theBar, someVisibleFrames[i]);
		if (NSWidth(theOverlap) >= theWidth - 0.5 && NSHeight(theOverlap) >= DEEP_FIELD_TITLE_BAR - 0.5)
			return true;
	}
	return false;
}

bool DeepFieldWindowIsReachable(
	NSWindow	*aWindow)
{
	NSArray<NSScreen *>	*theScreens	= [NSScreen screens];
	NSRect				theFrames[16];
	unsigned int		theCount	= 0;

	for (NSScreen *theScreen in theScreens)
		if (theCount < 16)
			theFrames[theCount++] = [theScreen visibleFrame];
	return DeepFieldFrameIsReachable([aWindow frame], theFrames, theCount);
}

static NSString *ShortFileName(
	const char	*aPath)
{
	//	Since version 6.3.15:  a file's name for an explanation, cut in its middle if it's long
	NSString	*theName	= [DeepFieldText(aPath) lastPathComponent];

	if ([theName length] <= 60)
		return theName;
	return [NSString stringWithFormat:@"%@\u2026%@",
				[theName substringToIndex:[theName rangeOfComposedCharacterSequenceAtIndex:30].location],
				[theName substringFromIndex:[theName rangeOfComposedCharacterSequenceAtIndex:[theName length] - 29].location]];
}

@implementation DeepFieldWindowController
{
	__weak id<DeepFieldHost>	itsHost;
	NSButton					*itsMatchButton,
								*itsDownloadsButton;
	NSTimer						*itsTimer;
	bool						itsPlacedFlag;
	NSUInteger					itsPreparation;		//	the latest preparation's number, so a stale one is ignored
	NSMutableDictionary			*itsPyramids;		//	the fields' prepared images, by key
	double						itsLastFieldOfView;
	NSSize						itsLastViewSize;
	DeepFieldCutoutRequest		*itsCutoutRequest;	//	the sky cutout being made (step B), or nil
	DeepFieldCutoutDialog		*itsCutoutDialog;
	NSMutableDictionary<NSString *, DeepFieldRedshiftList *>	*itsRedshiftLists;	//	step C:  NED's answers, by field
	DeepFieldRedshiftRequest	*itsRedshiftRequest;	//	the request under way, or nil
	NSString					*itsRedshiftRequestKey;	//	the field it's for (RedshiftListKey())
	NSArray<NSColor *>			*itsMarkColors;		//	the main view's redshift colors, as last asked
	double						itsMarkRange;
	NSSlider					*itsBrightnessSlider,	//	step E
								*itsStretchSlider;
	NSPopUpButton				*itsBlinkButton;		//	step F
	DeepFieldCutoutRequest		*itsBlinkRequest;
	NSTimer						*itsBlinkTimer;
	NSString					*itsBlinkNote;			//	for the information line
	NSButton					*itsViewerCheckbox,		//	since version 6.2.2:  the viewer mode's row
								*itsWholeFieldButton;
	NSArray<NSButton *>			*itsZoomButtons;		//	Zoom Out, Stop and Zoom In
	NSSlider					*itsSpeedSlider;
	NSTextField					*itsZoomText;
	DeepFieldPyramid			*itsViewerPyramid;		//	the image fitted to the view, or kept, in the viewer mode
	double						itsSavedZoomSpeed;
	DeepFieldMissingView		*itsMissingView;		//	since version 6.3.8:  the card for a field that isn't on this Mac
	DeepFieldPyramid			*itsPreparingPyramid;	//	since version 6.3.11:  the image this window is preparing, or nil,
	bool						itsOwnProgressFlag;		//		and whether its preparation has said how far it has come
	NSButton					*itsSyntheticCheckbox,	//	since version 6.3.13:  the row of the main view's synthetic field
								*itsSideBySideButton,
								*itsNewFieldButton,
								*itsSyntheticSettingsButton;
	NSString					*itsMatchKey,			//	since version 6.3.15:  the field that Match Field of View matched last,
								*itsKeyBeforeViewer;	//		the field shown when the viewer mode went on,
	NSPoint						itsCenterBeforeMatch,	//		and where this window looked in each of them before
								itsCenterBeforeViewer;
	unsigned int				itsBlinkMapNumber;		//	the sky map that the field blinks with, counted from 1, or 0
	CurvedSpacesScaledView		*itsBarFrame,			//	since version 6.3.18:  show the controls and the information line in
								*itsInfoFrame;			//		the size chosen for them
	NSArray<NSArray<NSArray<NSView *> *> *>	*itsControlRows;	//	since version 6.3.15:  the controls of each row from left to right,
														//		each with the label in front of it if it has one
	NSMapTable<NSView *, NSNumber *>		*itsControlWidths;	//	and how wide each is, for the longest of its names
}

- (instancetype)initWithHost:(id<DeepFieldHost>)aHost
{
	NSView		*theContent;
	NSRect		theFrame	= NSMakeRect(0.0, 0.0, 720.0, 560.0);

	self = [super init];
	if (self != nil)
	{
		itsHost		= aHost;
		itsPyramids	= [NSMutableDictionary dictionary];

		_window = [[NSWindow alloc] initWithContentRect:theFrame
							styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable)
							backing:NSBackingStoreBuffered defer:YES];
		[_window setTitle:@"Deep Field"];
		[_window setReleasedWhenClosed:NO];
		[_window setDelegate:self];
		[_window setContentMinSize:SMALLEST_WINDOW];
		SetPlainLook(_window);	//	since version 6.3.18
		theContent = [_window contentView];
		[theContent setAutoresizesSubviews:NO];	//	(see -layOutBars)
		_bar				= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, NSWidth(theFrame), 200.0)];
		itsControlWidths	= [NSMapTable strongToStrongObjectsMapTable];

		_fieldPopUp = [[CurvedSpacesPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
		[_fieldPopUp setTarget:self];
		[_fieldPopUp setAction:@selector(fieldChosen:)];
		[_fieldPopUp setExplanation:@"Chooses the deep field to show: one of Hubble's, Webb's or Roman's, an image of your own, or a picture "
									@"of any place on the sky. Use it to compare other galaxies with the main view."];

		itsMatchButton = [CurvedSpacesButton buttonWithTitle:@"Match Field of View" target:self action:@selector(matchButtonPressed:)];

		itsDownloadsButton = [CurvedSpacesButton buttonWithTitle:@"Downloads\u2026" target:self action:@selector(showDownloads:)];
		[self refreshDownloadsButton];

		itsRedshiftLists = [NSMutableDictionary dictionary];	//	step C
		_marksButton = [[CurvedSpacesPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:YES];
		[_marksButton setExplanation:@"Marks the objects in the field whose redshifts are known, in the main view's redshift colors. "
									 @"Use it to see which of the galaxies are far away, and how far."];
		[self rebuildMarksMenu];

		_fieldView = [[DeepFieldView alloc] initWithFrame:NSMakeRect(0.0, 0.0, NSWidth(theFrame), 300.0)];	//	(see -layOutBars)
		[_fieldView setHost:aHost];
		[theContent addSubview:_fieldView];

		itsMissingView = [[DeepFieldMissingView alloc] initWithFrame:[_fieldView bounds]];	//	since version 6.3.8
		[itsMissingView setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
		[itsMissingView setHidden:YES];
		[_fieldView addSubview:itsMissingView];

		itsControlRows = @[
			@[@[_fieldPopUp], @[itsMatchButton], @[itsDownloadsButton], @[_marksButton]],
			[self syntheticControls],	//	since version 6.3.13
			[self stretchControls],		//	step E (after the view, which it sets)
			[self viewerControls]];		//	since version 6.2.2
		[self addControls];
		itsBarFrame = [[CurvedSpacesScaledView alloc] initWithView:_bar factor:1.0];
		[theContent addSubview:itsBarFrame];
		[_window setInitialFirstResponder:_fieldView];	//	step F:  the keyboard
		[_window setCollectionBehavior:NSWindowCollectionBehaviorFullScreenPrimary];	//	since version 6.2.2:  it may fill the screen

		_infoText = LookLabel(@"", LOOK_NOTE_SIZE, LookQuietText, true);
		[_infoText setSelectable:YES];
		[_infoText setExplanation:@"Says what the picture shows, how large it is on the sky and who made it. Copy the credit from here when "
								  @"you use the picture elsewhere."];
		itsInfoFrame = [[CurvedSpacesScaledView alloc] initWithView:[[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, NSWidth(theFrame), INFO_HEIGHT)]
															 factor:1.0];
		[[itsInfoFrame scaledView] addSubview:_infoText];
		[theContent addSubview:itsInfoFrame];

		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(lookFactorChanged:)
													 name:LookFactorDidChangeNotification object:nil];	//	since version 6.3.18
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(libraryChanged:)
													 name:DeepFieldLibraryChangedNotification object:nil];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(downloadChanged:)
													 name:DeepFieldDownloadChangedNotification object:nil];	//	since version 6.3.8
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(preparerChanged:)
													 name:DeepFieldPreparerChangedNotification object:nil];	//	since version 6.3.11
		[self rebuildPopUp];
		[self setViewerMode:[[NSUserDefaults standardUserDefaults] boolForKey:kPrefViewerMode]];	//	(before the field, which then fits)
		[self chooseFieldWithKey:[self openingKey]];	//	(HUDF_2004 at first, up to version 6.2.1)
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
	[NSObject cancelPreviousPerformRequestsWithTarget:self];	//	since version 6.3.8 (-refreshMissingCardSoon)
	[itsTimer invalidate];
	[itsBlinkTimer invalidate];
	[itsBlinkRequest cancel];
}

- (void)rebuildPopUp
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSMenuItem			*theItem;
	unsigned int		i;
	const DeepFieldInfo	*f;
	NSString			*theHeading,
						*thePinned;
	bool				theCutoutFlag;

	[_fieldPopUp removeAllItems];
	[_fieldPopUp setAutoenablesItems:NO];
	for (NSString *theTelescope in @[@"Hubble", @"Webb", @"Roman"])
	{
		if ([[_fieldPopUp menu] numberOfItems] > 0)
			[[_fieldPopUp menu] addItem:[NSMenuItem separatorItem]];
		theItem = [[NSMenuItem alloc] initWithTitle:theTelescope action:NULL keyEquivalent:@""];
		[theItem setEnabled:NO];
		[[_fieldPopUp menu] addItem:theItem];
		for (i = 0; i < NUM_DEEP_FIELDS; i++)
		{
			if ( ! [theTelescope isEqualToString:@(gDeepFields[i].itsTelescope)] )
				continue;
			theItem = [[NSMenuItem alloc] initWithTitle:([theLibrary pathForField:&gDeepFields[i]] != nil ?
									@(gDeepFields[i].itsName) :
									[NSString stringWithFormat:@"%@ (not downloaded, %@)", DeepFieldText(gDeepFields[i].itsName),	//	(its size
										DeepFieldBytesText(1e6 * gDeepFields[i].itsMegabytes)])										//	since 6.3.8)
								 action:NULL keyEquivalent:@""];
			[theItem setRepresentedObject:@(gDeepFields[i].itsKey)];
			[theItem setIndentationLevel:1];
			[theItem setExplanation:([theLibrary pathForField:&gDeepFields[i]] != nil ?
				[NSString stringWithFormat:@"Shows %@. It covers %@ of the sky, with %.3f\u2033 per pixel.", DeepFieldText(gDeepFields[i].itsLongName),
									DeepFieldSizeText(&gDeepFields[i]), gDeepFields[i].itsArcsecPerPx] :
				[NSString stringWithFormat:@"Shows how to get %@, which isn't on this Mac yet. It covers %@ of the sky and takes %@.",
									DeepFieldText(gDeepFields[i].itsName), DeepFieldSizeText(&gDeepFields[i]),
									DeepFieldBytesText(1e6 * gDeepFields[i].itsMegabytes)])];
			[[_fieldPopUp menu] addItem:theItem];
		}
	}

	//	the images opened from files and the sky cutouts (step B), and the items to open, make, change or remove one
	for (NSNumber *theCutoutsFlag in @[@NO, @YES])
	{
		theHeading = nil;
		for (NSString *theKey in [theLibrary openedImageKeys])
		{
			if (([theLibrary cutoutMapOfOpenedImage:theKey] != nil) != [theCutoutsFlag boolValue])
				continue;
			if (theHeading == nil)
			{
				theHeading = ([theCutoutsFlag boolValue] ? @"Sky cutouts" : @"Opened from files");
				[[_fieldPopUp menu] addItem:[NSMenuItem separatorItem]];
				theItem = [[NSMenuItem alloc] initWithTitle:theHeading action:NULL keyEquivalent:@""];
				[theItem setEnabled:NO];
				[[_fieldPopUp menu] addItem:theItem];
			}
			f = [theLibrary openedImageWithKey:theKey];
			theItem = [[NSMenuItem alloc] initWithTitle:([theLibrary pathForField:f] != nil ?
									@(f->itsName) :
									[NSString stringWithFormat:@"%@ (file not found)", DeepFieldText(f->itsName)])
								 action:NULL keyEquivalent:@""];
			[theItem setRepresentedObject:theKey];
			[theItem setIndentationLevel:1];
			[theItem setExplanation:([theLibrary pathForField:f] != nil ?
				[NSString stringWithFormat:([theCutoutsFlag boolValue] ?
									@"Shows the cutout %@. It covers %@ of the sky, with %.4g\u2033 per pixel." :
									@"Shows your own image %@. It covers %@ of the sky, with %.4g\u2033 per pixel."),
									ShortFileName(f->itsFile), DeepFieldSizeText(f), f->itsArcsecPerPx] :
				[NSString stringWithFormat:@"Says where the file %@ was, which isn't there now. Use Open Image File to open it again.",
									ShortFileName(f->itsFile)])];
			[[_fieldPopUp menu] addItem:theItem];
		}
	}
	//	Since version 6.2.2:  the field the window opens on.  The item's words say what it does, since a
	//	pop-up menu's check mark is the field shown.
	[[_fieldPopUp menu] addItem:[NSMenuItem separatorItem]];
	thePinned = [[NSUserDefaults standardUserDefaults] stringForKey:kPrefOpeningField];
	if (thePinned != nil && DeepFieldWithKey(thePinned) == NULL)
		thePinned = nil;
	if (_field != NULL && thePinned != nil && [thePinned isEqualToString:@(_field->itsKey)])
	{
		theItem = [[NSMenuItem alloc] initWithTitle:@"Stop Always Opening on This Field" action:NULL keyEquivalent:@""];
		[theItem setExplanation:([self keyPinnedBefore] != nil ?
			[NSString stringWithFormat:@"Makes the window open on %@ each time again, as before. Use it when you no longer want to start here.",
										DeepFieldText(DeepFieldWithKey([self keyPinnedBefore])->itsName)] :
			@"Lets the window open on the field shown last again, instead of always on this one. Use it when you no longer want to start here.")];
	}
	else
	{
		theItem = [[NSMenuItem alloc] initWithTitle:(thePinned != nil ?
									[NSString stringWithFormat:@"Always Open on This Field (Not %@)", DeepFieldText(DeepFieldWithKey(thePinned)->itsName)] :
									@"Always Open on This Field")
							action:NULL keyEquivalent:@""];
		[theItem setExplanation:(thePinned != nil ?
			@"Makes the window open on the field shown now each time, instead of on the one named here. Choose it again to undo it." :
			@"Makes the window open on the field shown now each time, whichever field you looked at last. Choose it again to undo it.")];
	}
	[theItem setRepresentedObject:kItemPinField];
	[theItem setTag:LIST_COMMAND_TAG];	//	since version 6.3.18:  never the one chosen, so the list needs no room for its name
	[[_fieldPopUp menu] addItem:theItem];

	[[_fieldPopUp menu] addItem:[NSMenuItem separatorItem]];
	theItem = [[NSMenuItem alloc] initWithTitle:@"Open Image File\u2026" action:NULL keyEquivalent:@""];
	[theItem setRepresentedObject:kItemOpenImage];
	[theItem setTag:LIST_COMMAND_TAG];
	[theItem setExplanation:@"Shows an image of your own, such as a JPEG, TIFF or PNG file, at the main view's scale. Use it to compare a picture "
							@"that this list doesn't have."];
	[[_fieldPopUp menu] addItem:theItem];
	theItem = [[NSMenuItem alloc] initWithTitle:@"Sky Cutout\u2026" action:NULL keyEquivalent:@""];
	[theItem setRepresentedObject:kItemSkyCutout];
	[theItem setTag:LIST_COMMAND_TAG];
	[theItem setExplanation:@"Gets a picture of any place on the sky from one of the big sky surveys, at the main view's scale. Use it to look at a "
							@"galaxy or a place that this list doesn't have."];
	[[_fieldPopUp menu] addItem:theItem];
	if (_field != NULL && _field->itsSource == DeepFieldOpened)
	{
		theCutoutFlag = ([theLibrary cutoutMapOfOpenedImage:@(_field->itsKey)] != nil);
		if ( ! theCutoutFlag )	//	(a cutout's scale and north are those asked for)
		{
			theItem = [[NSMenuItem alloc] initWithTitle:@"Scale and North of This Image\u2026" action:NULL keyEquivalent:@""];
			[theItem setRepresentedObject:kItemScaleAndNorth];
			[theItem setTag:LIST_COMMAND_TAG];
			[theItem setExplanation:@"Changes the scale and the north that the program has for this image. Use it when the image is drawn too large, "
									@"too small or turned."];
			[[_fieldPopUp menu] addItem:theItem];
		}
		theItem = [[NSMenuItem alloc] initWithTitle:(theCutoutFlag ? @"Remove This Cutout from the Menu" : @"Remove This Image from the Menu")
							action:NULL keyEquivalent:@""];
		[theItem setRepresentedObject:kItemRemoveImage];
		[theItem setTag:LIST_COMMAND_TAG];
		[theItem setExplanation:(theCutoutFlag ?
			@"Takes this cutout out of the list and moves its file to the Trash. Use it when you no longer need the picture." :
			@"Takes this image out of the list; the file itself stays where it is. Use it when you no longer need the picture here.")];
		[[_fieldPopUp menu] addItem:theItem];
	}
	[self selectFieldItem];

	//	since version 6.3.18:  the list has the room for the longest of the fields' names
	[itsControlWidths setObject:@(fmin(ceil([[_fieldPopUp cell] cellSize].width) + 6.0, BAR_WIDEST_LIST)) forKey:_fieldPopUp];
	[self layOutBars];
}

- (void)selectFieldItem
{
	for (NSMenuItem *theItem in [_fieldPopUp itemArray])
		if (_field != NULL && [[theItem representedObject] isEqual:@(_field->itsKey)])
			[_fieldPopUp selectItem:theItem];
}

- (NSString *)openingKey
{
	//	Since version 6.2.2:  see DeepFieldOpeningKey().
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];

	return DeepFieldOpeningKey([theDefaults stringForKey:kPrefOpeningField], [theDefaults stringForKey:kPrefDeepField],
							   ^bool(const DeepFieldInfo *aField) { return DeepFieldIsPresent(aField); });
}

- (void)openOnFieldWithKey:(NSString *)aKey	//	since version 6.3.13
{
	if ( ! [_window isVisible] && ! [_window isMiniaturized]
	 && [[NSUserDefaults standardUserDefaults] stringForKey:kPrefOpeningField] == nil
	 && DeepFieldIsPresent(DeepFieldWithKey(aKey)) )
		[self chooseFieldWithKey:aKey];
}

- (void)pinField
{
	//	Since version 6.2.2:  "Always Open on This Field", or "Stop Always Opening on This Field".
	//	Since version 6.3.15 the second brings back the field pinned before this one, if another was.
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSString		*thePinned		= [theDefaults stringForKey:kPrefOpeningField],
					*theBefore;

	if (_field == NULL)
		return;
	if (thePinned != nil && [thePinned isEqualToString:@(_field->itsKey)])
		theBefore = [self keyPinnedBefore];
	else
		theBefore = nil;
	if (theBefore != nil)
		[theDefaults setObject:theBefore forKey:kPrefOpeningField];
	else
	if (thePinned != nil && [thePinned isEqualToString:@(_field->itsKey)])
		[theDefaults removeObjectForKey:kPrefOpeningField];
	else
		[theDefaults setObject:@(_field->itsKey) forKey:kPrefOpeningField];
	if (thePinned != nil && ! [thePinned isEqualToString:@(_field->itsKey)] && DeepFieldWithKey(thePinned) != NULL)
		[theDefaults setObject:thePinned forKey:kPrefOpeningFieldBefore];
	else
		[theDefaults removeObjectForKey:kPrefOpeningFieldBefore];
	[self rebuildPopUp];
}

- (NSString *)keyPinnedBefore
{
	//	Since version 6.3.15:  the field that was pinned when the one shown was, or nil
	NSString	*theBefore	= [[NSUserDefaults standardUserDefaults] stringForKey:kPrefOpeningFieldBefore];

	return (theBefore != nil && DeepFieldWithKey(theBefore) != NULL && _field != NULL && ! [theBefore isEqualToString:@(_field->itsKey)] ?
			theBefore : nil);
}

- (void)fieldChosen:(id)sender
{
	NSString	*theKey	= [[_fieldPopUp selectedItem] representedObject];

	if ([theKey hasPrefix:@"#"])	//	an item that isn't a field
	{
		[self selectFieldItem];
		if ([theKey isEqualToString:kItemOpenImage])
			[self openImageFile:sender];
		else
		if ([theKey isEqualToString:kItemScaleAndNorth])
			[self changeScaleAndNorth];
		else
		if ([theKey isEqualToString:kItemRemoveImage])
			[self removeOpenedImage];
		else
		if ([theKey isEqualToString:kItemSkyCutout])
			[self askForSkyCutout:sender];
		else
		if ([theKey isEqualToString:kItemPinField])
			[self pinField];
	}
	else
	if (theKey != nil)
		[self chooseFieldWithKey:theKey];
}

- (void)chooseFieldWithKey:(NSString *)aKey
{
	const DeepFieldInfo	*theField	= DeepFieldWithKey(aKey);
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSString			*thePath,
						*theFolder;
	DeepFieldPyramid	*thePyramid;
	unsigned int		theWidth,
						theHeight;

	if (theField == NULL)
		return;
	if (_field != NULL && _field != theField)
		[(DeepFieldPyramid *) itsPyramids[@(_field->itsKey)] forgetTiles];	//	the memory goes to the new field
	_field = theField;
	[[NSUserDefaults standardUserDefaults] setObject:aKey forKey:kPrefDeepField];
	[self rebuildPopUp];	//	(the items for an image opened from a file come and go with it)
	[_window setTitle:[NSString stringWithFormat:@"Deep Field:  %@", DeepFieldText(theField->itsName)]];
	[_fieldView setArcsecPerPixel:theField->itsArcsecPerPx];
	[self stopBlinking];		//	step F
	[self refreshSkyMapping];
	[self refreshMarks];	//	(and the information line)
	itsPreparation++;	//	any preparation under way is for another field
	itsPreparingPyramid = nil;		//	since version 6.3.11
	[itsMissingView setHidden:YES];	//	since version 6.3.8

	thePath = [theLibrary pathForField:theField];
	if (thePath == nil)
	{
		[_fieldView setPyramid:nil];
		if (theField->itsSource == DeepFieldOpened)
			[_fieldView setMessage:[NSString stringWithFormat:@"The file of %@ isn't where it was:\n%@\n\nChoose Open Image File\u2026 to open it again.",
									DeepFieldText(theField->itsName), DeepFieldText(theField->itsFile)]];
		else
		{
			//	Since version 6.3.8:  a card that says how to get it (up to version 6.3.7, a line that
			//	pointed to the Downloads window).
			[_fieldView setMessage:nil];
			[self showMissingCard];
		}
		[self followMainView];
		return;
	}

	thePyramid	= itsPyramids[aKey];
	theFolder	= [DeepFieldPyramid folderForField:theField imagePath:thePath cacheFolder:[theLibrary cacheFolder]];
	if (thePyramid == nil || ! [[thePyramid folder] isEqualToString:theFolder])	//	(a new file, or a new cache folder)
	{
		thePyramid = [[DeepFieldPyramid alloc] initWithField:theField imagePath:thePath cacheFolder:[theLibrary cacheFolder]];
		itsPyramids[aKey] = thePyramid;
	}
	if (theField->itsSource == DeepFieldOpened && ! [thePyramid isPrepared])
	{
		//	An image opened from a file may have changed since:  the prepared images of its earlier
		//	versions go, and an image of another size must be opened again, to give its scale.
		[theLibrary removePreparedImagesOfField:theField except:theFolder];
		if (DeepFieldImageSize(thePath, &theWidth, &theHeight) != nil
		 || theWidth != theField->itsWidthPx || theHeight != theField->itsHeightPx)
		{
			[_fieldView setPyramid:nil];
			[_fieldView setMessage:[NSString stringWithFormat:@"The file of %@ has changed since it was opened:\n%@\n\nChoose Open Image File\u2026 to open it again.",
									DeepFieldText(theField->itsName), DeepFieldText(theField->itsFile)]];
			[self followMainView];
			return;
		}
	}
	if ([thePyramid checkPrepared])	//	(since version 6.3.11 it may have been prepared ahead of time meanwhile)
	{
		[_fieldView setMessage:nil];
		[_fieldView setPyramid:thePyramid];
		[self preparedImagesShown:thePyramid];
	}
	else
	{
		[_fieldView setPyramid:nil];
		[_fieldView setMessage:@"Preparing the image for display\u2026"];
		[self prepare:thePyramid];
	}
	[self followMainView];
	[[DeepFieldProgramIcon sharedIcon] fieldShown:theField pyramid:thePyramid];	//	since version 6.2.2
}

- (void)preparedImagesShown:(DeepFieldPyramid *)aPyramid
{
	//	Since version 6.3.11:  the field's prepared images are marked as shown now, and with Save disk space
	//	on, only the prepared images of the fields shown last are kept.
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];

	[theLibrary notePreparedImagesShown:aPyramid];
	if (DeepFieldSaveDiskSpace())
		(void) [theLibrary trimPreparedImagesTo:DeepFieldLimitsForMac(DeepFieldFactsOfThisMac()).itsSavedPrepared
										keeping:[aPyramid folder]];
}

- (void)prepare:(DeepFieldPyramid *)aPyramid
{
	//	The first time a field is shown, its image is cut into tiles at each level
	//	(the larger images take some seconds), on a background thread.
	//	Since version 6.3.11 the preparations ahead of time give way to it (DeepFieldPreparer), and it
	//	shows the progress of one ahead of time of its own field, which it then waits for.
	NSUInteger						thePreparation	= itsPreparation;
	__weak DeepFieldWindowController	*theController	= self;
	void							(^theFinish)(NSString *) =
	^(NSString *anError)
	{
		DeepFieldWindowController	*c	= theController;

		[[DeepFieldPreparer sharedPreparer] shownPreparationEnded];	//	(however it ended)
		if (c == nil || c->itsPreparation != thePreparation)
			return;
		c->itsPreparingPyramid = nil;
		if (anError != nil)
			[c->_fieldView setMessage:[NSString stringWithFormat:@"The image couldn't be prepared:  %@", anError]];
		else
		{
			[c->_fieldView setMessage:nil];
			[c->_fieldView setPyramid:aPyramid];
			[c followMainView];
			[c preparedImagesShown:aPyramid];	//	since version 6.3.11
			if (c->_field != NULL)	//	since version 6.2.2:  an icon made from the field can now be made
				[[DeepFieldProgramIcon sharedIcon] fieldShown:c->_field pyramid:aPyramid];
		}
	};

	itsPreparingPyramid	= aPyramid;
	itsOwnProgressFlag	= false;
	[[DeepFieldPreparer sharedPreparer] giveWayToField:_field];
	if (_synchronousPreparation)
	{
		theFinish([aPyramid prepareWithProgress:NULL cancelled:NULL]);
		return;
	}
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0),
	^{
		__block int	thePercent	= -1;
		NSString	*theError;

		theError = [aPyramid prepareWithProgress:
			^(double aFraction)
			{
				int	p	= (int) floor(100.0 * aFraction);

				if (p == thePercent)
					return;
				thePercent = p;
				dispatch_async(dispatch_get_main_queue(),
				^{
					DeepFieldWindowController	*c	= theController;

					if (c != nil && c->itsPreparation == thePreparation)
					{
						c->itsOwnProgressFlag = true;
						//	(since version 6.3.11 with the way to have every field ready at once)
						[c->_fieldView setMessage:[NSString stringWithFormat:
							@"Preparing the image for display:  %d%%\n\n(only the first time it's shown.  Get Everything Ready, "
							@"in Window \u203A Deep Field Downloads\u2026, prepares every field ahead of time.)", p]];
					}
				});
			}
			cancelled:^bool{ DeepFieldWindowController *c = theController; return c == nil || c->itsPreparation != thePreparation; }];
		dispatch_async(dispatch_get_main_queue(), ^{ theFinish(theError); });
	});
}

- (void)refreshInfo
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSString			*theKey,
						*theCredit,
						*theMap,
						*theCenter;
	double				theRA,
						theDec;

	if (_field == NULL)
		return;
	theKey = @(_field->itsKey);
	theMap = (_field->itsSource == DeepFieldOpened ? [theLibrary cutoutMapOfOpenedImage:theKey] : nil);
	theCenter = (_field->itsSource == DeepFieldOpened && [theLibrary openedImage:theKey centerRA:&theRA centerDec:&theDec] ?
					DeepFieldPositionText(theRA, theDec) : nil);
	if (theMap != nil)
	{
		//	A sky cutout (step B):  its map and place, size and scale, and the credits that the map and CDS ask for.
		for (unsigned int i = 0; i < NUM_DEEP_FIELD_SKY_MAPS; i++)
			if ([theMap isEqualToString:@(gDeepFieldSkyMaps[i].itsID)])
				theMap = [NSString stringWithFormat:@"%@ (%@)", DeepFieldText(gDeepFieldSkyMaps[i].itsName), theMap];
		[_infoText setStringValue:[NSString stringWithFormat:@"%@:  cut from the sky map %@ at %@, %u \u00D7 %u pixels.  %.4g\u2033 per pixel, %@, north up.\nCredit:  %@.  %@",
			DeepFieldText(_field->itsName), theMap, theCenter != nil ? theCenter : @"(place not known)", _field->itsWidthPx, _field->itsHeightPx,
			_field->itsArcsecPerPx, DeepFieldSizeText(_field), DeepFieldText(_field->itsCredit), DeepFieldText(_field->itsTerms)]];
	}
	else
	if (_field->itsSource == DeepFieldOpened)
	{
		//	An image opened from a file:  the file, its size, scale and north (and center, when its tags give
		//	them), and its own credit and terms.
		theCredit	= (_field->itsCredit[0] != 0 ?
						[NSString stringWithFormat:@"\nCredit, as the file gives it:  %@.%@", DeepFieldText(_field->itsCredit),
							_field->itsTerms[0] != 0 ? [NSString stringWithFormat:@"  Terms:  %@", DeepFieldText(_field->itsTerms)] : @""] :
						@"\nThe file gives no credit;  credit the image as its source asks.");
		[_infoText setStringValue:[NSString stringWithFormat:@"%@:  %@, %u \u00D7 %u pixels.  %.4g\u2033 per pixel (%@), %@;  %@%@.%@",
			DeepFieldText(_field->itsName), [DeepFieldText(_field->itsFile) lastPathComponent], _field->itsWidthPx, _field->itsHeightPx,
			_field->itsArcsecPerPx, [theLibrary openedImageIsFromTags:theKey] ? @"from the file's tags" : @"as typed",
			DeepFieldSizeText(_field), DeepFieldNorthText(_field->itsNorthDegCCW, [theLibrary openedImageIsMirrored:theKey]),
			theCenter != nil ? [NSString stringWithFormat:@";  center %@", theCenter] : @"",
			theCredit]];
	}
	else
		[_infoText setStringValue:[NSString stringWithFormat:@"%@.  %@ %@, released %@.  %.3f\u2033 per pixel, %@.\nCredit:  %@.  %@",
			DeepFieldText(_field->itsLongName), DeepFieldText(_field->itsTelescope), DeepFieldText(_field->itsInstrument), DeepFieldText(_field->itsReleased),
			_field->itsArcsecPerPx, DeepFieldSizeText(_field), DeepFieldText(_field->itsCredit), DeepFieldText(_field->itsTerms)]];
	if ([_fieldView adjusted])	//	step E
		[_infoText setStringValue:[NSString stringWithFormat:@"%@\nShown with its values \u00D7%.2g and a log stretch of %.2f (the file is unchanged).",
			[_infoText stringValue], exp2([_fieldView brightness]), [_fieldView logStretch]]];
	if (_marksNote != nil)	//	step C
		[_infoText setStringValue:[NSString stringWithFormat:@"%@\n%@", [_infoText stringValue], _marksNote]];
	if (itsBlinkNote != nil)	//	step F
		[_infoText setStringValue:[NSString stringWithFormat:@"%@\n%@", [_infoText stringValue], itsBlinkNote]];
	[self layOutBars];
}

static CGFloat WidthForNames(
	NSArray<NSString *>	*someNames,
	bool				aMenuFlag)	//	a button with a menu, or else a button
{
	//	Added January 2027 (version 6.3.18):  how wide a button of the round look is for the longest of its names
	CurvedSpacesPopUpButton	*theMenuButton;
	CGFloat					theWidest	= 0.0;

	for (NSString *theName in someNames)
		if (aMenuFlag)
		{
			theMenuButton = [[CurvedSpacesPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:YES];
			[theMenuButton addItemWithTitle:theName];
			theWidest = fmax(theWidest, ceil([[theMenuButton cell] cellSize].width) + 6.0);
		}
		else
			theWidest = fmax(theWidest, ceil([[[CurvedSpacesButton buttonWithTitle:theName target:nil action:NULL] cell] cellSize].width));
	return theWidest;
}

- (void)addControls
{
	//	Added January 2027 (version 6.3.18):  puts the controls of all the rows into the bar, and notes how wide
	//	each is:  a button that changes its name has the room for the longest one, so that nothing moves when it does.
	for (NSArray<NSArray<NSView *> *> *theRow in itsControlRows)
		for (NSArray<NSView *> *thePiece in theRow)
			for (NSView *theView in thePiece)
			{
				if ([itsControlWidths objectForKey:theView] == nil)
					[itsControlWidths setObject:@(ceil([[(NSControl *) theView cell] cellSize].width)) forKey:theView];
				[_bar addSubview:theView];
			}
	[itsControlWidths setObject:@(WidthForNames(@[@"Match Field of View", @"Back to 88.8\u00B0 Wide", @"Back to 88.8\u2032 Wide",
												  @"Back to 88.8\u2033 Wide"], false)) forKey:itsMatchButton];
	[itsControlWidths setObject:@(WidthForNames(@[@"Marks", @"Marks \u2713"], true)) forKey:_marksButton];
	[itsControlWidths setObject:@(WidthForNames(@[@"Blink", @"Blinking"], true)) forKey:itsBlinkButton];
	[itsControlWidths setObject:@(WidthForNames(@[@"Side by Side", @"End Side by Side"], false)) forKey:itsSideBySideButton];
}

- (CGFloat)widthOfPiece:(NSArray<NSView *> *)aPiece inWidth:(CGFloat)aWidth
{
	CGFloat	theWidth	= BAR_LABEL_GAP * ([aPiece count] - 1);

	for (NSView *theView in aPiece)
		theWidth += [[itsControlWidths objectForKey:theView] doubleValue];
	return fmin(theWidth, aWidth - 2.0 * BAR_MARGIN);	//	(only the list of fields may be wider)
}

- (NSArray<NSArray<NSArray<NSView *> *> *> *)linesInWidth:(CGFloat)aWidth
{
	//	Since version 6.3.15:  which of the controls stand together on each line of a bar this wide (in its own measures)
	NSMutableArray<NSArray<NSArray<NSView *> *> *>	*theLines	= [NSMutableArray array];
	NSMutableArray<NSArray<NSView *> *>				*theLine;
	CGFloat											x,
													theWidth;

	for (NSArray<NSArray<NSView *> *> *theRow in itsControlRows)
	{
		theLine	= nil;
		x		= 0.0;
		for (NSArray<NSView *> *thePiece in theRow)
		{
			theWidth = [self widthOfPiece:thePiece inWidth:aWidth];
			if (theLine == nil || x + theWidth > aWidth - BAR_MARGIN)	//	on to another line
			{
				theLine	= [NSMutableArray array];
				[theLines addObject:theLine];
				x		= BAR_MARGIN;
			}
			[theLine addObject:thePiece];
			x += theWidth + BAR_GAP;
		}
	}
	return theLines;
}

- (CGFloat)barHeightInWidth:(CGFloat)aWidth factor:(CGFloat)aFactor
{
	//	The controls' height on the screen, in a window this wide
	return ceil(aFactor * ([[self linesInWidth:aWidth / aFactor] count] * LOOK_PILL_ROW + 2.0 * BAR_EDGE) - 1.0e-6);
}

- (CGFloat)factorInWidth:(CGFloat)aWidth height:(CGFloat)aHeight
{
	//	Since version 6.3.18:  how large the controls show in a window with contents of this size
	const CGFloat	theList		= [[itsControlWidths objectForKey:_fieldPopUp] doubleValue];
	unsigned int	i;

	for (i = NUM_LOOK_SIZES; i-- > 0; )
		if (gLookSizes[i].itsFactor <= ChosenLookFactor() + 1.0e-6
		 && theList + 2.0 * BAR_MARGIN <= aWidth / gLookSizes[i].itsFactor
		 && [self barHeightInWidth:aWidth factor:gLookSizes[i].itsFactor] <= BAR_SHARE * aHeight)
			return gLookSizes[i].itsFactor;
	return BAR_SMALLEST_FACTOR;
}

- (void)placeControls
{
	const NSSize	theSize	= [_bar bounds].size;
	CGFloat			x,
					y		= theSize.height - BAR_EDGE,
					theWidth;

	for (NSArray<NSArray<NSView *> *> *theLine in [self linesInWidth:theSize.width])
	{
		x	 = BAR_MARGIN;
		y	-= LOOK_PILL_ROW;
		for (NSArray<NSView *> *thePiece in theLine)
		{
			for (NSView *theView in thePiece)
			{
				theWidth = ([thePiece count] == 1 ? [self widthOfPiece:thePiece inWidth:theSize.width] :
							[[itsControlWidths objectForKey:theView] doubleValue]);
				if (theView == itsZoomText)
					[theView setFrame:NoteInRow(x, y, theWidth, LOOK_PILL_ROW)];
				else
				if ([theView isKindOfClass:[NSTextField class]])
					[theView setFrame:LabelInRow(x, y, theWidth, LOOK_PILL_ROW)];
				else
				if ([theView isKindOfClass:[NSSlider class]] || theView == itsSyntheticCheckbox || theView == itsViewerCheckbox)
					[theView setFrame:InRow(x, y, theWidth, LOOK_LINE_HEIGHT, LOOK_PILL_ROW)];
				else
					[theView setFrame:InPillRow(x, y, theWidth)];
				x += theWidth + BAR_LABEL_GAP;
			}
			x += BAR_GAP - BAR_LABEL_GAP;
		}
	}
}

- (void)layOutBars
{
	//	The information line below the field is as tall as its text needs at the window's width, so that the
	//	credit shows whole, as its terms ask.  Since version 6.3.15 the controls above the field take as many
	//	lines as they need, too, and since version 6.3.18 both show in the size that the user chose, if there's
	//	room.  The information line's letters are never smaller than their own size.
	const NSSize	theSize			= [[_window contentView] bounds].size;
	const CGFloat	theFactor		= [self factorInWidth:theSize.width height:theSize.height],
					theInfoFactor	= fmax(theFactor, 1.0),
					theBarHeight	= [self barHeightInWidth:theSize.width factor:theFactor],
					theTextWidth	= theSize.width / theInfoFactor - 2.0 * BAR_MARGIN,
					theTextHeight	= fmax(HeightOfLabel(_infoText, theTextWidth), INFO_HEIGHT - 10.0),
					theInfoHeight	= ceil(theInfoFactor * (theTextHeight + 10.0) - 1.0e-6);

	[itsBarFrame takeOffPixels];	//	so that each control gets its own place, also where that is the one on the screen's pixels already
	[itsInfoFrame takeOffPixels];
	[itsBarFrame setFactor:theFactor];
	[itsBarFrame setFrame:NSMakeRect(0.0, theSize.height - theBarHeight, theSize.width, theBarHeight)];
	[self placeControls];
	[itsInfoFrame setFactor:theInfoFactor];
	[itsInfoFrame setFrame:NSMakeRect(0.0, 0.0, theSize.width, theInfoHeight)];
	[_infoText setFrame:NSMakeRect(BAR_MARGIN, theInfoHeight / theInfoFactor - 5.0 - theTextHeight, theTextWidth, theTextHeight)];
	[itsBarFrame putOnPixels];
	[itsInfoFrame putOnPixels];
	[_fieldView setFrame:NSMakeRect(0.0, theInfoHeight, theSize.width, fmax(theSize.height - theBarHeight - theInfoHeight, 0.0))];
}

- (void)lookFactorChanged:(NSNotification *)aNotification	//	since version 6.3.18
{
	[self layOutBars];
}

- (void)windowDidResize:(NSNotification *)aNotification
{
	[self layOutBars];
}

- (void)followMainView
{
	//	The field at the main view's angular scale:  as many points per arcsecond as the main view has.
	double	theFieldOfView;
	NSSize	theSize;

	[self refreshMatchButton];	//	since version 6.3.15
	if (itsHost == nil || _field == NULL)
		return;
	if ([_fieldView viewerMode])
	{
		//	Since version 6.2.2:  in the viewer mode the field zooms on its own, and a field newly shown
		//	fits the view.
		if ([_fieldView pyramid] != nil && [_fieldView pyramid] != itsViewerPyramid)
		{
			itsViewerPyramid = [_fieldView pyramid];
			[_fieldView showWholeField];
		}
		return;
	}
	theFieldOfView	= [itsHost deepFieldMainFieldOfView];
	theSize			= [itsHost deepFieldMainViewSize];
	if (theFieldOfView == itsLastFieldOfView && NSEqualSizes(theSize, itsLastViewSize)
	 && [_fieldView pointsPerPixel] == DeepFieldPointsPerImagePixel(_field, theSize.width, theSize.height, theFieldOfView))
		return;
	itsLastFieldOfView	= theFieldOfView;
	itsLastViewSize		= theSize;
	[_fieldView setPointsPerPixel:DeepFieldPointsPerImagePixel(_field, theSize.width, theSize.height, theFieldOfView)];
}

- (void)matchFieldOfView:(id)sender
{
	NSSize	theSize;
	double	theMatchingWidth;

	if (itsHost == nil || _field == NULL || [_fieldView viewerMode])	//	(it sets the main view)
		return;
	theSize				= [itsHost deepFieldMainViewSize];
	theMatchingWidth	= DeepFieldMatchingFieldOfView(_field, theSize.width, theSize.height);
	if ( ! [self mainViewMatches] )	//	since version 6.3.15:  what Match Field of View brings back when it's pressed again
	{
		DeepFieldRememberWidth([itsHost deepFieldMainFieldOfView], theMatchingWidth);
		itsMatchKey				= @(_field->itsKey);
		itsCenterBeforeMatch	= [_fieldView center];
	}
	[itsHost deepFieldSetMainFieldOfView:theMatchingWidth];
	[_fieldView setCenter:NSMakePoint(0.5 * _field->itsWidthPx, 0.5 * _field->itsHeightPx)];
	[self followMainView];
}

//	Since version 6.3.15:  Match Field of View is an on/off button.  It's on while the main view shows as
//	much sky as this field, whichever way it came to, and there is another width to go back to.

- (bool)mainViewMatches
{
	NSSize	theSize;

	if (itsHost == nil || _field == NULL || [_fieldView viewerMode])
		return false;
	theSize = [itsHost deepFieldMainViewSize];
	return DeepFieldWidthIsMatched([itsHost deepFieldMainFieldOfView], DeepFieldMatchingFieldOfView(_field, theSize.width, theSize.height));
}

- (void)matchButtonPressed:(id)sender
{
	if ( ! [self mainViewMatches] )
		[self matchFieldOfView:sender];
	else
	{
		[itsHost deepFieldSetMainFieldOfView:DeepFieldWidthToGoBackTo()];
		gDeepFieldWidthMemory = (DeepFieldWidthMemory) {0.0, 0.0};
		if ([itsMatchKey isEqualToString:@(_field->itsKey)])
			[_fieldView setCenter:itsCenterBeforeMatch];
		itsMatchKey = nil;
		[self followMainView];
	}
	[self refreshMatchButton];
}

- (void)refreshMatchButton
{
	bool	theOnFlag	= [self mainViewMatches];

	SetOnOffButton(itsMatchButton, theOnFlag, (theOnFlag ? DeepFieldBackToWidthTitle() : @"Match Field of View"), nil);
	[itsMatchButton setExplanation:(theOnFlag ?
					@"Takes the main view back to how wide it was before it matched this field. Use it when you have finished comparing." :
					@"Zooms the main view until it shows as much sky as this field. Use it to compare the two at the same scale.")
					 dimmedBecause:([_fieldView viewerMode] ? @"the viewer mode zooms this field on its own" : nil)];
}

- (void)showDownloads:(id)sender
{
	//	Since version 6.3.15 the button, and Window > Deep Field Downloads, also close the window.
	[[DeepFieldDownloadsController sharedController] showOrCloseWindow];
	[self refreshDownloadsButton];
}

- (void)refreshDownloadsButton
{
	bool	theOnFlag	= [[DeepFieldDownloadsController sharedController] isInSight];

	SetOnOffButton(itsDownloadsButton, theOnFlag, @"Downloads\u2026", (theOnFlag ?
		@"Closes the Downloads window, which is open now. Downloads under way go on without it." :
		@"Opens the list of the fields that aren't on this Mac yet. Use it to download them, or to add files that you downloaded yourself."));
}

//	Since version 6.3.8:  the card for a field that isn't on this Mac (DeepFieldMissingCard()).

- (void)showMissingCard
{
	if (_field == NULL || [[DeepFieldLibrary sharedLibrary] pathForField:_field] != nil || _field->itsSource == DeepFieldOpened)
	{
		[itsMissingView setHidden:YES];
		return;
	}
	[itsMissingView setFrame:[_fieldView bounds]];
	[itsMissingView showCard:DeepFieldMissingCard(_field, [DeepFieldCardState stateOfField:_field])
					  target:self action:@selector(missingFieldAction:)];
	[itsMissingView setHidden:NO];
}

- (void)missingFieldAction:(id)sender
{
	DeepFieldDownloadsController	*theController	= [DeepFieldDownloadsController sharedController];

	if (_field == NULL)
		return;
	switch ((DeepFieldCardAction) [sender tag])
	{
		case DeepFieldCardDownload:
			(void) [theController downloadField:_field];	//	(a reason it didn't start is the field's message, on the card)
			break;
		case DeepFieldCardCancel:
			[theController cancelDownloadOfField:_field];
			break;
		case DeepFieldCardAddFile:
			[theController addFileOfField:_field forWindow:_window];
			break;
		case DeepFieldCardOpenPage:
			[[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@(_field->itsPage)]];
			break;
	}
	[self refreshMissingCardSoon];
}

- (void)downloadChanged:(NSNotification *)aNotification
{
	//	A download began, came 1% further or ended, or a file was added:  the card follows, if it's
	//	for that field.  (When the file is in place, -libraryChanged: shows the field.)
	if (_field != NULL && [[[aNotification userInfo] objectForKey:@"Key"] isEqual:@(_field->itsKey)])
		[self refreshMissingCardSoon];
}

- (void)refreshMissingCardSoon
{
	//	The card is made again once the action or notification under way is over:  never while one
	//	of its buttons is still sending its action.
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(refreshMissingCard) object:nil];
	[self performSelector:@selector(refreshMissingCard) withObject:nil afterDelay:0.0];
}

- (void)refreshMissingCard
{
	if ( ! [itsMissingView isHidden] )
		[self showMissingCard];
}

//	Added December 2026, after the try on a Mac:  the Window menu's Deep Field items go to the main
//	window's controller, which isn't among the responders while this window is in front, so they
//	were dimmed then.  This object, its window's delegate, answers them too.

- (void)commandDeepField:(id)sender
{
	[self showOrCloseWindow];	//	as the item does from the main window (since version 6.3.9;  was:  closed it)
}

- (void)commandDeepFieldDownloads:(id)sender
{
	[self showDownloads:sender];
}

- (void)commandOpenImageInDeepField:(id)sender
{
	[self openImageFile:sender];
}

- (void)commandSkyCutoutInDeepField:(id)sender
{
	[self askForSkyCutout:sender];
}

- (void)commandDeepTilingPanel:(id)sender
{
	//	Since version 6.3.11:  Command-D shows or hides the Deep Tiling panel while this window is in front too.
	id	theHost	= itsHost;

	if ([theHost respondsToSelector:@selector(commandDeepTilingPanel:)])
		[theHost commandDeepTilingPanel:sender];
}

- (void)commandSyntheticField:(id)sender
{
	//	Since version 6.3.13:  View > Synthetic Deep Field, and Window > Deep Fields Side by Side
	id	theHost	= itsHost;

	if ([theHost respondsToSelector:@selector(commandSyntheticField:)])
		[theHost commandSyntheticField:sender];
}

- (void)commandBesideRealField:(id)sender
{
	id	theHost	= itsHost;

	if ([theHost respondsToSelector:@selector(commandBesideRealField:)])
		[theHost commandBesideRealField:sender];
}

- (void)commandMaps:(id)sender
{
	//	Since version 6.3.14:  Window > Maps
	id	theHost	= itsHost;

	if ([theHost respondsToSelector:@selector(commandMaps:)])
		[theHost commandMaps:sender];
}

- (BOOL)validateMenuItem:(NSMenuItem *)aMenuItem
{
	//	Every item that comes here is enabled, as it was before this method was written;
	//	the Deep Field item is checked, since this window shows.
	id	theHost	= itsHost;

	if ([aMenuItem action] == @selector(commandDeepTilingPanel:)	//	since version 6.3.11:  as the main window says
	 || [aMenuItem action] == @selector(commandSyntheticField:)		//	since version 6.3.13
	 || [aMenuItem action] == @selector(commandBesideRealField:)
	 || [aMenuItem action] == @selector(commandMaps:))				//	since version 6.3.14
		return ([theHost respondsToSelector:@selector(validateMenuItem:)] ? [theHost validateMenuItem:aMenuItem] : NO);
	if ([aMenuItem action] == @selector(commandDeepField:))
		[aMenuItem setState:NSControlStateValueOn];
	if ([aMenuItem action] == @selector(commandDeepFieldDownloads:))	//	since version 6.3.15
		[aMenuItem setState:([[DeepFieldDownloadsController sharedController] isInSight] ? NSControlStateValueOn : NSControlStateValueOff)];
	return YES;
}


#pragma mark images opened from files

//	Added December 2026 (step A of the image-viewer plan):  any image file, shown at the main view's scale
//	like the fields, from its tags' scale or from one typed once.

- (void)openImageFile:(id)sender
{
	NSOpenPanel	*theOpen;

	if ([_window attachedSheet] != nil)	//	since version 6.3.9:  a question already on the window comes to the front, not a second one
	{
		[self showWindow];
		return;
	}
	theOpen = [NSOpenPanel openPanel];
	[theOpen setAllowedContentTypes:@[UTTypeImage]];
	[theOpen setAllowsMultipleSelection:NO];
	[theOpen setCanChooseDirectories:NO];
	[theOpen setMessage:@"Choose an image (JPEG, TIFF, PNG or another kind that this Mac reads) to show at the main view's scale."];
	[theOpen setPrompt:@"Open"];
	[theOpen beginSheetModalForWindow:_window completionHandler:^(NSModalResponse aResponse)
	{
		NSString	*thePath,
					*theError;
		NSAlert		*theAlert;

		if (aResponse != NSModalResponseOK || [[theOpen URLs] count] == 0)
			return;
		thePath		= [[[theOpen URLs] firstObject] path];
		theError	= [self openImageAtPath:thePath];
		if (theError != nil && [theError length] > 0)
		{
			theAlert = [[NSAlert alloc] init];
			[theAlert setMessageText:[NSString stringWithFormat:@"%@ can't be shown.", [thePath lastPathComponent]]];
			[theAlert setInformativeText:theError];
			AddAlertOKButton(theAlert);
			[theAlert beginSheetModalForWindow:self->_window completionHandler:nil];
		}
	}];
}

- (NSString *)openImageAtPath:(NSString *)aPath
{
	//	Shows the image, at the scale that its tags give, or that was typed for it before, or that is
	//	asked for now.  Returns nil when it's shown (or being prepared), "" when the question was
	//	cancelled, or the reason it can't be shown.
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSString			*theKey,
						*theError,
						*theTagsError,
						*theName,
						*theTitle,
						*theCredit,
						*theTerms;
	const DeepFieldInfo	*theField;
	unsigned int		theWidth,
						theHeight;
	double				theScale,
						theNorth;
	bool				theMirroredFlag;

	theError = DeepFieldImageSize(aPath, &theWidth, &theHeight);
	if (theError != nil)
		return theError;

	//	opened before, with the same size:  as it was
	theKey		= [theLibrary keyOfOpenedImageAtPath:aPath];
	theField	= (theKey != nil ? [theLibrary openedImageWithKey:theKey] : NULL);
	if (theField != NULL && theField->itsWidthPx == theWidth && theField->itsHeightPx == theHeight)
	{
		[self chooseFieldWithKey:theKey];
		return nil;
	}

	//	new, or changed:  the scale from the file's tags, or asked for
	theTagsError = DeepFieldReadSpatialTags(aPath, theWidth, theHeight, &theScale, &theNorth, &theMirroredFlag);
	DeepFieldReadCredit(aPath, &theTitle, &theCredit, &theTerms);
	theName = ([theTitle length] > 0 && [theTitle length] <= 80 ? theTitle : [[aPath lastPathComponent] stringByDeletingPathExtension]);
	if (theTagsError != nil)
	{
		theScale		= 0.0;
		theNorth		= NAN;
		theMirroredFlag	= false;
		if ( ! [self askForScaleOfImage:aPath width:theWidth reason:theTagsError name:&theName arcsecPerPx:&theScale northDegCCW:&theNorth] )
			return @"";
	}
	if (theKey != nil)
		[theLibrary forgetOpenedImage:theKey];	//	the file has changed since it was opened
	theKey = [theLibrary addOpenedImageAtPath:aPath name:theName width:theWidth height:theHeight
								 arcsecPerPx:theScale northDegCCW:theNorth mirrored:theMirroredFlag
									fromTags:(theTagsError == nil) credit:theCredit terms:theTerms];
	[self chooseFieldWithKey:theKey];
	return nil;
}

static bool ReadNumber(NSString *aText, double *aValue)
{
	//	A number typed with a decimal point or a decimal comma, and nothing after it.
	NSScanner	*theScanner;

	theScanner = [NSScanner scannerWithString:[[aText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]
								stringByReplacingOccurrencesOfString:@"," withString:@"."]];
	return [theScanner scanDouble:aValue] && [theScanner isAtEnd] && isfinite(*aValue);
}

- (bool)askForScaleOfImage:(NSString *)aPath
					 width:(unsigned int)aWidth		//	pixels
					reason:(NSString *)aReason		//	why the tags don't serve, or nil when changing what's there
					  name:(NSString **)aName		//	in and out
			   arcsecPerPx:(double *)aScale			//	in (0 when not known) and out
			   northDegCCW:(double *)aNorth			//	in (NAN when not known) and out
{
	//	Asks for the image's scale, and its north if known, until they are numbers or the question is cancelled.
	NSAlert			*theAlert	= [[NSAlert alloc] init];
	NSView			*theView	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 420.0, 100.0)];
	NSTextField		*theNameField,
					*theScaleField,
					*theNorthField,
					*theLabel;
	NSPopUpButton	*theUnits;
	NSString		*theText;
	double			theValue	= 0.0,
					theNorth,
					theAngle	= 0.0;
	unsigned int	i;

	theText = (aReason != nil ?
		[NSString stringWithFormat:@"%@  Type the image's scale, from its release page or from its scale bar (the bar's length "
								   @"in arcseconds divided by its length in pixels), or the angle that its width spans.  "
								   @"It's remembered for this file.", aReason] :
		@"A scale or north typed here replaces the one that the program has for this image.");
	[theAlert setMessageText:[NSString stringWithFormat:@"The scale of %@", [aPath lastPathComponent]]];
	[theAlert setInformativeText:theText];
	if (aReason != nil)
	{
		AddAlertButton(theAlert, @"Open", @"Shows the image at the scale typed here, and remembers the scale for this file.");
		AddAlertButton(theAlert, @"Cancel", @"Closes this question without opening the image.");
	}
	else
	{
		AddAlertButton(theAlert, @"OK", @"Uses the name, scale and north typed here for this image, and remembers them.");
		AddAlertButton(theAlert, @"Cancel", @"Closes this question and changes nothing.");
	}

	for (i = 0; i < 3; i++)
	{
		theLabel = [NSTextField labelWithString:@[@"Name:", @"Scale:", @"North:"][i]];
		[theLabel setAlignment:NSTextAlignmentRight];
		[theLabel setFrame:NSMakeRect(0.0, 72.0 - 34.0 * i, 56.0, 22.0)];
		[theView addSubview:theLabel];
	}
	theNameField = [NSTextField textFieldWithString:(*aName != nil ? *aName : @"")];
	[theNameField setFrame:NSMakeRect(62.0, 74.0, 350.0, 22.0)];
	[theNameField setExplanation:@"The name that the image gets in the list of fields. Type anything you will recognize."];
	[theView addSubview:theNameField];

	theScaleField = [NSTextField textFieldWithString:(*aScale > 0.0 ? [NSString stringWithFormat:@"%.6g", *aScale] : @"")];
	[theScaleField setFrame:NSMakeRect(62.0, 40.0, 110.0, 22.0)];
	[theScaleField setPlaceholderString:@"0.03"];
	[theScaleField setExplanation:@"How much of the sky the image shows, as a number in the unit chosen at the right. The image's release page or its "
								  @"scale bar gives it."];
	[theView addSubview:theScaleField];
	theUnits = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(178.0, 37.0, 236.0, 28.0) pullsDown:NO];
	[theUnits addItemsWithTitles:@[@"arcseconds a pixel", @"arcminutes across its width", @"degrees across its width"]];
	[theUnits setExplanation:@"Chooses what the number at the left means: the size of one pixel, or the angle that the whole width spans. Use "
							 @"whichever the image's source gives."];
	[theView addSubview:theUnits];

	theNorthField = [NSTextField textFieldWithString:(isfinite(*aNorth) ? [NSString stringWithFormat:@"%.2f", *aNorth] : @"")];
	[theNorthField setFrame:NSMakeRect(62.0, 6.0, 110.0, 22.0)];
	[theNorthField setPlaceholderString:@"not known"];
	[theNorthField setExplanation:@"How far north is turned from the top of the image, in degrees counterclockwise. Leave it empty if you don't know it."];
	[theView addSubview:theNorthField];
	theLabel = [NSTextField labelWithString:@"degrees counterclockwise from up"];
	[theLabel setFrame:NSMakeRect(180.0, 6.0, 236.0, 22.0)];
	[theView addSubview:theLabel];

	ExplainLabels(theView);	//	version 6.3.15:  a label explains the control beside it
	[theAlert setAccessoryView:theView];
	[[theAlert window] setInitialFirstResponder:theScaleField];

	while (true)
	{
		if ([theAlert runModal] != NSAlertFirstButtonReturn)
			return false;

		theNorth = NAN;
		if ( ! ReadNumber([theScaleField stringValue], &theValue) || ! (theValue > 0.0) )
			theText = @"The scale must be a number above zero.";
		else
		if ([[theNorthField stringValue] length] > 0 && ! ReadNumber([theNorthField stringValue], &theNorth))
			theText = @"North must be a number of degrees, or left empty.";
		else
		if ([theUnits indexOfSelectedItem] > 0
		 && ! ((theAngle = theValue * ([theUnits indexOfSelectedItem] == 1 ? 1.0 / 60.0 : 1.0)) < 180.0))
			theText = @"The image's width must span less than 180 degrees.";
		else
		{
			if ([theUnits indexOfSelectedItem] == 0)
				*aScale = theValue;
			else
			{
				//	The image is a gnomonic (perspective) projection, like the main view:  a width W pixels
				//	that spans the angle A has, at its center, 2 tan(A/2) / W radians a pixel.
				*aScale = 2.0 * tan(0.5 * theAngle * M_PI / 180.0) / aWidth * (180.0 / M_PI) * 3600.0;
			}
			*aNorth	= theNorth;
			*aName	= [[theNameField stringValue] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
			return true;
		}
		[theAlert setInformativeText:[NSString stringWithFormat:@"%@\n\n%@", theText,
										aReason != nil ? aReason : @"A scale or north typed here replaces the one that the program has for this image."]];
	}
}

- (void)changeScaleAndNorth
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSString			*theKey,
						*theName;
	double				theScale,
						theNorth;

	if (_field == NULL || _field->itsSource != DeepFieldOpened)
		return;
	theKey		= @(_field->itsKey);
	theName		= @(_field->itsName);
	theScale	= _field->itsArcsecPerPx;
	theNorth	= _field->itsNorthDegCCW;
	if ( ! [self askForScaleOfImage:@(_field->itsFile) width:_field->itsWidthPx reason:nil
							   name:&theName arcsecPerPx:&theScale northDegCCW:&theNorth] )
		return;
	[theLibrary changeOpenedImage:theKey name:theName arcsecPerPx:theScale northDegCCW:theNorth];
	[self chooseFieldWithKey:theKey];	//	the menu, the title, the scale and the information line
}

- (void)removeOpenedImage
{
	if (_field == NULL || _field->itsSource != DeepFieldOpened)
		return;
	[[DeepFieldLibrary sharedLibrary] forgetOpenedImage:@(_field->itsKey)];	//	(then libraryChanged: shows another field)
}


#pragma mark sky cutouts

//	Added after version 6.2.1 (step B of the image-viewer plan):  a picture of any place on the sky,
//	cut from one of CDS's sky maps, shown like an image opened from a file.

- (void)askForSkyCutout:(id)sender
{
	DeepFieldLibrary		*theLibrary		= [DeepFieldLibrary sharedLibrary];
	NSUserDefaults			*theSettings	= [NSUserDefaults standardUserDefaults];
	NSAlert					*theAlert		= [[NSAlert alloc] init];
	NSView					*theView		= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 470.0, 168.0)];
	DeepFieldCutoutDialog	*d				= [[DeepFieldCutoutDialog alloc] init];
	NSTextField				*theLabel;
	NSString				*theMap,
							*thePlace,
							*theText,
							*theError;
	double					theRA			= 0.0,
							theDec			= 0.0,
							theDegrees,
							theAngle,
							theAspect,
							theWidth,
							theHeight;
	unsigned int			i;
	NSInteger				theMapIndex		= NUM_DEEP_FIELD_SKY_MAPS - 1;	//	DSS2, which covers the whole sky

	if (itsCutoutRequest != nil)	//	one at a time
	{
		NSBeep();
		return;
	}
	//	What to offer:  the map, place and size asked for last;  the place and size of the image shown
	//	when they're known;  the image's shape.
	theMap = [theSettings stringForKey:kPrefCutoutMap];
	if ([theMap length] > 0)
	{
		theMapIndex = NUM_DEEP_FIELD_SKY_MAPS;	//	another map
		for (i = 0; i < NUM_DEEP_FIELD_SKY_MAPS; i++)
			if ([theMap isEqualToString:@(gDeepFieldSkyMaps[i].itsID)])
				theMapIndex = i;
	}
	thePlace	= [theSettings stringForKey:kPrefCutoutPlace];
	theDegrees	= [theSettings doubleForKey:kPrefCutoutDegrees];
	theWidth	= [theSettings doubleForKey:kPrefCutoutPixels];
	theAspect	= 1.0;
	if (_field != NULL)
	{
		if (_field->itsSource == DeepFieldOpened && [[theLibrary cutoutPlaceOfOpenedImage:@(_field->itsKey)] length] > 0)
			thePlace = [theLibrary cutoutPlaceOfOpenedImage:@(_field->itsKey)];
		else
		if (_field->itsSource == DeepFieldOpened
		 && [theLibrary openedImage:@(_field->itsKey) centerRA:&theRA centerDec:&theDec])
			thePlace = DeepFieldPositionText(theRA, theDec);
		//	the angle that the image's larger side spans, so that a cutout of as many pixels has its scale
		theDegrees	= 2.0 * atan(0.5 * fmax(_field->itsWidthPx, _field->itsHeightPx) * _field->itsArcsecPerPx * M_PI / (180.0 * 3600.0))
					* 180.0 / M_PI;
		theAspect	= (double) fmin(_field->itsWidthPx, _field->itsHeightPx) / fmax(_field->itsWidthPx, _field->itsHeightPx);
		if (_field->itsHeightPx > _field->itsWidthPx)
			theAspect = 1.0 / theAspect;	//	(height over width)
	}
	if ( ! (theDegrees > 0.0 && theDegrees < 180.0) )
		theDegrees = 10.0 / 60.0;
	if ( ! (theWidth >= 16.0 && theWidth <= 8192.0) )
		theWidth = 2048.0;
	theHeight = theWidth * theAspect;
	if (theHeight > theWidth)	//	the larger side has theWidth pixels
	{
		theHeight	= theWidth;
		theWidth	= theHeight / theAspect;
	}

	[theAlert setMessageText:@"A sky cutout"];
	[theAlert setInformativeText:@"A picture of any place on the sky, cut with north up from one of the sky maps of CDS (the "
		@"Strasbourg astronomical Data Center) by its hips2fits service.  The program needs the network for it.  "
		@"Euclid, Webb and Rubin's maps cover only some parts of the sky;  the Digitized Sky Survey covers all of it."];
	AddAlertButton(theAlert, @"Cut Out", @"Asks CDS for the picture and shows it here when it comes. It is kept in the list of fields.");
	AddAlertButton(theAlert, @"Cancel", @"Closes this question and asks for nothing.");

	for (i = 0; i < 5; i++)
	{
		theLabel = [NSTextField labelWithString:@[@"Sky map:", @"Identifier:", @"Place:", @"Width:", @"Pixels:"][i]];
		[theLabel setAlignment:NSTextAlignmentRight];
		[theLabel setFrame:NSMakeRect(0.0, 140.0 - 34.0 * i, 72.0, 22.0)];
		[theView addSubview:theLabel];
	}
	[d setMapPopUp:[[NSPopUpButton alloc] initWithFrame:NSMakeRect(76.0, 137.0, 394.0, 28.0) pullsDown:NO]];
	for (i = 0; i < NUM_DEEP_FIELD_SKY_MAPS; i++)
		[[d mapPopUp] addItemWithTitle:@(gDeepFieldSkyMaps[i].itsName)];
	[[d mapPopUp] addItemWithTitle:@"Another map at CDS, by its identifier"];
	[[d mapPopUp] selectItemAtIndex:theMapIndex];
	[[d mapPopUp] setTarget:d];
	[[d mapPopUp] setAction:@selector(mapChosen:)];
	[[d mapPopUp] setExplanation:@"Chooses the sky survey that the picture comes from. Euclid's, Webb's and Rubin's maps show fainter galaxies but cover "
								 @"only parts of the sky; the Digitized Sky Survey covers all of it."];
	[theView addSubview:[d mapPopUp]];

	[d setIdentifierField:[NSTextField textFieldWithString:(theMapIndex == NUM_DEEP_FIELD_SKY_MAPS ? theMap : @"")]];
	[[d identifierField] setFrame:NSMakeRect(78.0, 108.0, 390.0, 22.0)];
	[[d identifierField] setPlaceholderString:@"such as CDS/P/PanSTARRS/DR1/color-z-zg-g"];
	[[d identifierField] setExplanation:@"The name of any other sky map at CDS, the astronomical data center in Strasbourg. Use it with the list's last "
										@"choice; the maps are listed at aladin.cds.unistra.fr/hips/list."];
	[theView addSubview:[d identifierField]];
	[d mapChosen:nil];

	[d setPlaceField:[NSTextField textFieldWithString:(thePlace != nil ? thePlace : @"")]];
	[[d placeField] setFrame:NSMakeRect(78.0, 74.0, 390.0, 22.0)];
	[[d placeField] setPlaceholderString:@"a name, such as M 51, or coordinates, such as 202.47 +47.20 or 13 29 52.7 +47 11 43"];
	[[d placeField] setExplanation:@"The place to show: a name, such as M 51, or its right ascension and declination. Names are looked up in SIMBAD, "
								   @"NED and VizieR."];
	[theView addSubview:[d placeField]];

	[d setAngleField:[NSTextField textFieldWithString:[NSString stringWithFormat:@"%.4g", theDegrees >= 1.0 ? theDegrees : 60.0 * theDegrees]]];
	[[d angleField] setFrame:NSMakeRect(78.0, 40.0, 90.0, 22.0)];
	[[d angleField] setExplanation:@"How much sky the picture's larger side spans, in the unit chosen at the right. A smaller number shows a smaller "
								   @"place in more detail."];
	[theView addSubview:[d angleField]];
	[d setUnitsPopUp:[[NSPopUpButton alloc] initWithFrame:NSMakeRect(174.0, 37.0, 296.0, 28.0) pullsDown:NO]];
	[[d unitsPopUp] addItemsWithTitles:@[@"arcminutes across the larger side", @"degrees across the larger side"]];
	[[d unitsPopUp] selectItemAtIndex:(theDegrees >= 1.0 ? 1 : 0)];
	[[d unitsPopUp] setExplanation:@"Chooses whether the width is in arcminutes or in degrees. A degree has 60 arcminutes."];
	[theView addSubview:[d unitsPopUp]];

	//	(Since step F's try:  narrower fields, so that the note fits, and each follows the other in the
	//	shape offered until both are typed.)
	[d setAspect:theHeight / theWidth];
	[d setWidthField:[NSTextField textFieldWithString:[NSString stringWithFormat:@"%.0f", round(theWidth)]]];
	[[d widthField] setFrame:NSMakeRect(78.0, 6.0, 64.0, 22.0)];
	[[d widthField] setDelegate:d];
	[[d widthField] setExplanation:@"The picture's width in pixels. More pixels show more detail and take longer to come."];
	[theView addSubview:[d widthField]];
	theLabel = [NSTextField labelWithString:@"×"];
	[theLabel setFrame:NSMakeRect(146.0, 6.0, 14.0, 22.0)];
	[theView addSubview:theLabel];
	[d setHeightField:[NSTextField textFieldWithString:[NSString stringWithFormat:@"%.0f", round(theHeight)]]];
	[[d heightField] setFrame:NSMakeRect(162.0, 6.0, 64.0, 22.0)];
	[[d heightField] setDelegate:d];
	[[d heightField] setExplanation:@"The picture's height in pixels. It follows the width until you type it yourself."];
	[theView addSubview:[d heightField]];
	theLabel = [NSTextField labelWithString:@"wide by high, at most 50 million"];
	[theLabel setFrame:NSMakeRect(232.0, 6.0, 238.0, 22.0)];
	[theView addSubview:theLabel];

	ExplainLabels(theView);	//	version 6.3.15:  a label explains the control beside it
	[theAlert setAccessoryView:theView];
	[[theAlert window] setInitialFirstResponder:[d placeField]];

	while (true)
	{
		if ([theAlert runModal] != NSAlertFirstButtonReturn)
			return;

		theMap		= [[[d identifierField] stringValue] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
		thePlace	= [[[d placeField] stringValue] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
		theText		= nil;
		if ([theMap rangeOfString:@"/"].location == NSNotFound || [theMap rangeOfCharacterFromSet:[NSCharacterSet whitespaceCharacterSet]].location != NSNotFound)
			theText = @"A sky map's identifier at CDS has the form CDS/P/DSS2/color.";
		else
		if ( ! DeepFieldParseSkyPosition(thePlace, &theRA, &theDec, &theError) && theError != nil )
			theText = theError;
		else
		if ( ! ReadNumber([[d angleField] stringValue], &theAngle) || ! (theAngle > 0.0) )
			theText = @"The width must be a number above zero.";
		else
		if ( ! ((theAngle /= ([[d unitsPopUp] indexOfSelectedItem] == 0 ? 60.0 : 1.0)) < 180.0) )
			theText = @"The width must be less than 180 degrees.";
		else
		if ( ! ReadNumber([[d widthField] stringValue], &theWidth) || ! ReadNumber([[d heightField] stringValue], &theHeight)
		 || theWidth != floor(theWidth) || theHeight != floor(theHeight) || ! (theWidth >= 16.0 && theHeight >= 16.0)
		 || ! (theWidth <= 16384.0 && theHeight <= 16384.0 && theWidth * theHeight <= 50e6) )
			theText = @"The picture must be from 16 to 16384 pixels wide and high, and at most 50 million pixels in all, "
					  @"the most that CDS's hips2fits makes.";
		else
			break;
		[theAlert setInformativeText:theText];
	}

	[theSettings setObject:theMap forKey:kPrefCutoutMap];
	[theSettings setObject:thePlace forKey:kPrefCutoutPlace];
	[theSettings setDouble:theAngle forKey:kPrefCutoutDegrees];
	[theSettings setDouble:fmax(theWidth, theHeight) forKey:kPrefCutoutPixels];
	[self makeSkyCutout:theMap place:thePlace fieldOfView:theAngle width:(unsigned int) theWidth height:(unsigned int) theHeight];
}

- (void)makeSkyCutout:(NSString *)aMap place:(NSString *)aPlace fieldOfView:(double)aFieldOfView
				width:(unsigned int)aWidth height:(unsigned int)aHeight
{
	//	Asks CDS for the picture, with a sheet that shows how it goes and can cancel it.  Then saves it
	//	and shows it.
	DeepFieldCutoutRequest		*theRequest	= [[DeepFieldCutoutRequest alloc] initWithMap:aMap place:aPlace
													fieldOfView:aFieldOfView width:aWidth height:aHeight];
	DeepFieldCutoutDialog		*d			= [[DeepFieldCutoutDialog alloc] init];
	NSView						*theView	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 420.0, 126.0)];
	NSWindow					*theSheet	= [[NSWindow alloc] initWithContentRect:[theView frame]
													styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:YES];
	CurvedSpacesProgressBar		*theBar		= [[CurvedSpacesProgressBar alloc] initWithFrame:NSMakeRect(20.0, 92.0, 380.0, 14.0)];	//	(goes to and fro)
	CurvedSpacesButton			*theCancel	= [CurvedSpacesButton buttonWithTitle:@"Cancel" target:d action:@selector(cancel:)];
	__weak DeepFieldWindowController	*theController	= self;

	[theSheet setReleasedWhenClosed:NO];
	[d setSheet:theSheet];
	[theView addSubview:theBar];
	[d setStatusText:LookLabel(@"Asking CDS…", LOOK_TEXT_SIZE, LookText, false)];
	[[d statusText] setFrame:NSMakeRect(18.0, 62.0, 384.0, 18.0)];
	[[d statusText] setLineBreakMode:NSLineBreakByTruncatingMiddle];
	[theView addSubview:[d statusText]];
	[theCancel setFrame:NSMakeRect(304.0, 16.0, 96.0, LOOK_PILL_HEIGHT)];
	[theCancel setKeyEquivalent:@"\033"];	//	the escape key
	[theCancel setExplanation:@"Stops asking for the picture. Nothing is saved."];
	[theView addSubview:theCancel];
	(void) [CurvedSpacesWindowView putView:theView inWindow:theSheet smallestSize:[theView frame].size];	//	since version 6.3.18
	[d setCancelAction:^{ [theRequest cancel]; [theController endCutoutSheet]; }];
	itsCutoutRequest	= theRequest;	//	(kept, with the sheet's controls' target, until the sheet ends)
	itsCutoutDialog		= d;

	[_window beginSheet:theSheet completionHandler:nil];
	[theRequest startWithStatus:^(NSString *aStatus) { [[d statusText] setStringValue:aStatus]; }
		completion:^(NSString *anError)
		{
			DeepFieldWindowController	*c	= theController;

			[c endCutoutSheet];
			[c showSkyCutout:theRequest error:anError];
		}];
}

- (void)endCutoutSheet
{
	NSWindow	*theSheet	= [itsCutoutDialog sheet];

	if (theSheet != nil && [theSheet sheetParent] != nil)
		[_window endSheet:theSheet];
	itsCutoutRequest	= nil;
	itsCutoutDialog		= nil;
}

- (void)showSkyCutout:(DeepFieldCutoutRequest *)aRequest error:(NSString *)anError
{
	//	The picture saved in the cutouts' folder and listed with the images opened from files, or the reason not.
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSFileManager		*theManager	= [NSFileManager defaultManager];
	NSString			*theFolder	= [theLibrary skyCutoutFolder],
						*theShortName,
						*theName,
						*theFileName,
						*thePath,
						*theCredit;
	NSError				*theError	= nil;
	NSAlert				*theAlert;
	unsigned int		i;

	theShortName	= [aRequest map];
	theCredit		= [aRequest credit];
	for (i = 0; i < NUM_DEEP_FIELD_SKY_MAPS; i++)
		if ([[aRequest map] isEqualToString:@(gDeepFieldSkyMaps[i].itsID)])
		{
			theShortName = @(gDeepFieldSkyMaps[i].itsShortName);
			if ([theCredit length] == 0)
				theCredit = @(gDeepFieldSkyMaps[i].itsCredit);
		}
	if ([theCredit length] == 0)
		theCredit = [NSString stringWithFormat:@"the sky map %@ at CDS%@", [aRequest map],
						[aRequest mapTitle] != nil ? [NSString stringWithFormat:@" (%@)", [aRequest mapTitle]] : @""];
	while ([theCredit hasSuffix:@"."] || [theCredit hasSuffix:@" "])	//	(the information line adds the period)
		theCredit = [theCredit substringToIndex:[theCredit length] - 1];
	theName = [NSString stringWithFormat:@"%@ (%@, %@)", [aRequest place], theShortName, DeepFieldAngleText([aRequest fieldOfView] * 3600.0)];

	if (anError == nil)
	{
		//	a file name of its own, without the characters that the Finder or the disk doesn't take
		theFileName = [[[[theName componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"/:\\\\"]]
							componentsJoinedByString:@"-"] stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@". "]]
							stringByReplacingOccurrencesOfString:@"′" withString:@" arcmin"];
		theFileName = [[theFileName stringByReplacingOccurrencesOfString:@"″" withString:@" arcsec"]
							stringByReplacingOccurrencesOfString:@"°" withString:@" deg"];
		if ([theFileName length] == 0 || [theFileName length] > 200)
			theFileName = @"Sky cutout";
		thePath = [theFolder stringByAppendingPathComponent:[theFileName stringByAppendingPathExtension:@"jpg"]];
		for (i = 2; [theManager fileExistsAtPath:thePath]; i++)
			thePath = [theFolder stringByAppendingPathComponent:[[NSString stringWithFormat:@"%@ %u", theFileName, i] stringByAppendingPathExtension:@"jpg"]];
		if ( ! [theManager createDirectoryAtPath:theFolder withIntermediateDirectories:YES attributes:nil error:&theError]
		 || ! [[aRequest picture] writeToFile:thePath options:NSDataWritingAtomic error:&theError] )
			anError = [NSString stringWithFormat:@"The picture couldn't be saved in %@:  %@", theFolder, [theError localizedDescription]];
	}
	if (anError != nil)
	{
		theAlert = [[NSAlert alloc] init];
		[theAlert setMessageText:@"The sky cutout couldn't be made."];
		[theAlert setInformativeText:anError];
		AddAlertOKButton(theAlert);
		[theAlert beginSheetModalForWindow:_window completionHandler:nil];
		return;
	}
	[self chooseFieldWithKey:[theLibrary addSkyCutoutAtPath:thePath name:theName width:[aRequest width] height:[aRequest height]
		arcsecPerPx:DeepFieldCutoutArcsecPerPixel([aRequest fieldOfView], [aRequest width], [aRequest height])
		centerRA:[aRequest ra] centerDec:[aRequest dec] map:[aRequest map] place:[aRequest place]
		credit:theCredit terms:@"This research made use of hips2fits, a service provided by CDS."]];
}

#pragma mark brightness and stretch

//	Added December 2026 (step E of the image-viewer plan):  a row of two sliders under the top bar, for the
//	faint parts of the image shown (see DeepFieldStretchTable()).  They change only the display, and stay
//	from field to field and from launch to launch.

- (NSArray<NSArray<NSView *> *> *)stretchControls	//	(-addStretchControlsTo:top: up to version 6.3.17)
{
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSMutableArray	*theLabels		= [NSMutableArray array];
	NSTextField		*theLabel;
	NSButton		*theButton;
	NSSlider		*theSlider;
	NSString		*theExplanation;
	unsigned int	i;

	for (i = 0; i < 2; i++)
	{
		theExplanation = (i == 0 ?
			@"Makes the picture here brighter or darker, and a synthetic field in the main view with it. Use it to bring out faint galaxies; the file "
			@"itself doesn't change." :
			@"Lifts the faint parts of the picture without turning the bright ones white. Use it when Brightness alone washes the bright galaxies out.");
		theLabel = LookLabel((i == 0 ? @"Brightness:" : @"Faint parts:"), LOOK_TEXT_SIZE, LookText, false);	//	("Faint parts (log):" up to version 6.3.14)
		[theLabel setExplanation:theExplanation];
		[theLabels addObject:theLabel];

		theSlider = [CurvedSpacesRoundSlider sliderWithValue:0.0 minValue:(i == 0 ? DEEP_FIELD_MIN_BRIGHTNESS : 0.0)
									 maxValue:(i == 0 ? DEEP_FIELD_MAX_BRIGHTNESS : 1.0)
									   target:self action:@selector(stretchChanged:)];
		[theSlider setContinuous:YES];
		[theSlider setDoubleValue:[theDefaults doubleForKey:(i == 0 ? kPrefBrightness : kPrefLogStretch)]];
		[theSlider setExplanation:theExplanation];
		[itsControlWidths setObject:@(BAR_SLIDER_WIDTH) forKey:theSlider];
		if (i == 0)
			itsBrightnessSlider = theSlider;
		else
			itsStretchSlider = theSlider;
	}

	theButton = [CurvedSpacesButton buttonWithTitle:@"Original Look" target:self action:@selector(resetStretch:)];	//	("As in the File" up to version 6.3.14)
	[theButton setExplanation:@"Puts Brightness and Faint parts back to zero, so that the picture looks as its file has it. Use it when you have lost "
							  @"track of the two sliders."];

	[_fieldView setBrightness:[itsBrightnessSlider doubleValue]];
	[_fieldView setLogStretch:[itsStretchSlider doubleValue]];

	//	step F:  blinking with a sky map's picture of the same place
	itsBlinkButton = [[CurvedSpacesPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:YES];
	[itsBlinkButton setExplanation:@"Shows this field and a sky survey's picture of the same place by turns. Use it to see what this telescope shows "
								   @"that another one doesn't."];
	[self rebuildBlinkMenu];

	return @[@[theLabels[0], itsBrightnessSlider], @[theLabels[1], itsStretchSlider], @[theButton], @[itsBlinkButton]];
}

#pragma mark the main view's synthetic field (since version 6.3.13)

//	Added December 2026 (version 6.3.13):  a row under the field's menu for the synthetic deep field that the main
//	view can show, to be compared with the real one in this window.  Its settings are in the Deep Tiling panel
//	(see CurvedSpacesWindowController.m).

- (NSArray<NSArray<NSView *> *> *)syntheticControls	//	(-addSyntheticControlsTo:top: up to version 6.3.17)
{
	itsSyntheticCheckbox		= [CurvedSpacesButton checkboxWithTitle:@"Synthetic field in the main view" target:self action:@selector(syntheticFieldChanged:)];
	itsSideBySideButton			= [CurvedSpacesButton buttonWithTitle:@"Side by Side" target:self action:@selector(sideBySide:)];
	itsNewFieldButton			= [CurvedSpacesButton buttonWithTitle:@"New Field" target:self action:@selector(newSyntheticField:)];
	itsSyntheticSettingsButton	= [CurvedSpacesButton buttonWithTitle:@"Settings\u2026" target:self action:@selector(syntheticSettings:)];
	[self refreshSyntheticControls];
	return @[@[itsSyntheticCheckbox], @[itsSideBySideButton], @[itsNewFieldButton], @[itsSyntheticSettingsButton]];
}

- (void)refreshSyntheticControls
{
	//	Since version 6.3.15 Side by Side and Settings are on/off buttons.  (A host without a synthetic field is
	//	a test's.)
	id<DeepFieldHost>	theHost				= itsHost;
	bool				theHostFlag			= [theHost respondsToSelector:@selector(deepFieldSyntheticFieldShows)],
						theShowsFlag		= (theHostFlag && [theHost deepFieldSyntheticFieldShows]),
						theSideBySideFlag	= (theHostFlag && [theHost deepFieldSideBySideShows]),
						theSettingsFlag		= (theHostFlag && [theHost deepFieldSyntheticSettingsShow]);
	NSString			*theReason			= (theHostFlag ? nil : @"there is no main view");

	[itsSyntheticCheckbox setState:(theShowsFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[itsSyntheticCheckbox setExplanation:@"Fills the main view with galaxies made by the program, for comparison with the real ones here. Clear the box "
										 @"to bring back what the main view showed." dimmedBecause:theReason];

	SetOnOffButton(itsSideBySideButton, theSideBySideFlag, (theSideBySideFlag ? @"End Side by Side" : @"Side by Side"), nil);
	[itsSideBySideButton setExplanation:(theSideBySideFlag ?
		@"Puts the windows and the main view back as they were before Side by Side. Use it when you have finished comparing." :
		@"Puts a synthetic field on the left half of the screen and this one on the right, at the same scale. Use it to see how alike the two are.")
		dimmedBecause:theReason];

	[itsNewFieldButton setExplanation:@"Fills the synthetic field with other galaxies of the same kinds. Use it to see how much one such field differs "
									  @"from the next."
						dimmedBecause:(theReason != nil ? theReason : theShowsFlag ? nil : @"the main view shows no synthetic field")];

	SetOnOffButton(itsSyntheticSettingsButton, theSettingsFlag, @"Settings\u2026", nil);
	[itsSyntheticSettingsButton setExplanation:(theSettingsFlag ?
		@"Puts the Deep Tiling panel back as it was before it showed the synthetic field's settings." :
		@"Shows the synthetic field's settings in the Deep Tiling panel: how many galaxies, how large and how bright. Use it to bring the two fields "
		@"closer together.") dimmedBecause:theReason];
}

- (void)syntheticFieldChanged:(id)sender
{
	[itsHost deepFieldShowSyntheticField:([itsSyntheticCheckbox state] == NSControlStateValueOn)];
	[self matchSyntheticField];
	[self refreshSyntheticControls];	//	(the main window may not have been able to)
}

- (void)sideBySide:(id)sender
{
	[itsHost deepFieldShowSideBySide: ! [itsHost deepFieldSideBySideShows]];
	[self refreshSyntheticControls];
}

- (void)newSyntheticField:(id)sender
{
	[itsHost deepFieldNewSyntheticField];
}

- (void)syntheticSettings:(id)sender
{
	[itsHost deepFieldShowSyntheticSettings: ! [itsHost deepFieldSyntheticSettingsShow]];
	[self refreshSyntheticControls];
}

- (void)matchSyntheticField
{
	//	The synthetic field, if it shows, with this window's brightness and stretch
	id<DeepFieldHost>	theHost	= itsHost;

	if ([theHost respondsToSelector:@selector(deepFieldSetBrightness:logStretch:)] && [theHost deepFieldSyntheticFieldShows])
		[theHost deepFieldSetBrightness:[_fieldView brightness] logStretch:[_fieldView logStretch]];
}

#pragma mark the viewer mode (since version 6.2.2)

static double ZoomSliderValue(double aSpeed)
{
	//	The speed slider runs from 0 to 1, evenly in the logarithm of the speed's size.
	return log(fmax(fabs(aSpeed), DEEP_FIELD_MIN_ZOOM_SPEED) / DEEP_FIELD_MIN_ZOOM_SPEED)
		 / log(DEEP_FIELD_MAX_ZOOM_SPEED / DEEP_FIELD_MIN_ZOOM_SPEED);
}

static double ZoomSpeedOfSlider(double aValue)
{
	return DEEP_FIELD_MIN_ZOOM_SPEED * pow(DEEP_FIELD_MAX_ZOOM_SPEED / DEEP_FIELD_MIN_ZOOM_SPEED, fmin(fmax(aValue, 0.0), 1.0));
}

static NSString *ZoomPercentText(double aPercent)
{
	return [NSString stringWithFormat:(aPercent >= 10.0 ? @"%.0f%%" : aPercent >= 1.0 ? @"%.1f%%" : @"%.2g%%"), aPercent];
}

- (NSArray<NSArray<NSView *> *> *)viewerControls	//	(-addViewerControlsTo:top: up to version 6.3.17)
{
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSArray			*theTitles		= @[@"Zoom Out", @"Stop", @"Zoom In"];
	NSMutableArray	*theButtons		= [NSMutableArray arrayWithCapacity:3];
	NSTextField		*theLabel;
	NSButton		*theButton;
	unsigned int	i;
	double			theSpeed;

	itsViewerCheckbox = [CurvedSpacesButton checkboxWithTitle:@"Viewer mode" target:self action:@selector(viewerModeChanged:)];
	[itsViewerCheckbox setExplanation:@"Lets this field zoom on its own, apart from the main view: scroll or pinch to zoom, and drag to move it. Use it to "
									  @"look around the field itself; clear the box to follow the main view again."];

	for (i = 0; i < 3; i++)
	{
		theButton = [CurvedSpacesButton buttonWithTitle:theTitles[i] target:self action:@selector(zoomButtonPressed:)];
		[theButton setTag:i];	//	0 out, 1 stop, 2 in
		[theButtons addObject:theButton];
	}
	itsZoomButtons = theButtons;

	theLabel = LookLabel(@"Speed:", LOOK_TEXT_SIZE, LookText, false);
	[theLabel setExplanation:@"Sets how fast the zoom goes, from a doubling of the size every 20 seconds to two doublings a second. The keys > and "
							 @"< change it too."];

	theSpeed = ([theDefaults objectForKey:kPrefZoomSpeed] != nil ? [theDefaults doubleForKey:kPrefZoomSpeed] : DEEP_FIELD_DEFAULT_ZOOM_SPEED);
	[_fieldView setLastZoomSpeed:fabs(theSpeed)];
	itsSavedZoomSpeed = fabs([_fieldView lastZoomSpeed]);
	itsSpeedSlider = [CurvedSpacesRoundSlider sliderWithValue:ZoomSliderValue([_fieldView lastZoomSpeed]) minValue:0.0 maxValue:1.0
										target:self action:@selector(zoomSpeedChanged:)];
	[itsSpeedSlider setContinuous:YES];
	[itsControlWidths setObject:@(BAR_SPEED_WIDTH) forKey:itsSpeedSlider];

	itsWholeFieldButton = [CurvedSpacesButton buttonWithTitle:@"Whole Field" target:self action:@selector(showWholeField:)];

	itsZoomText = LookLabel(@"", LOOK_NOTE_SIZE, LookQuietText, false);
	[itsZoomText setExplanation:@"Shows how large the field is drawn: at 100%, one pixel of the image fills one pixel of the screen."];
	[itsControlWidths setObject:@(BAR_ZOOM_TEXT_WIDTH) forKey:itsZoomText];

	return @[@[itsViewerCheckbox], @[itsZoomButtons[0]], @[itsZoomButtons[1]], @[itsZoomButtons[2]], @[theLabel, itsSpeedSlider],
			 @[itsWholeFieldButton], @[itsZoomText]];
}

- (bool)viewerMode
{
	return [_fieldView viewerMode];
}

- (void)setViewerMode:(bool)aFlag
{
	//	Since version 6.3.15 the window looks again where it did before the viewer mode when that is turned
	//	off, if it still shows the same field.
	bool	theWasOnFlag	= [_fieldView viewerMode];

	if (aFlag && ! theWasOnFlag)
	{
		itsKeyBeforeViewer		= (_field != NULL && [_fieldView pyramid] != nil ? @(_field->itsKey) : nil);
		itsCenterBeforeViewer	= [_fieldView center];
	}
	[[NSUserDefaults standardUserDefaults] setBool:aFlag forKey:kPrefViewerMode];
	[_fieldView setViewerMode:aFlag];
	itsViewerPyramid	= [_fieldView pyramid];	//	the field shown keeps its scale and place
	itsLastFieldOfView	= -1.0;					//	and out of the viewer mode follows the main view again at once
	[self followMainView];
	if ( ! aFlag )
	{
		if (theWasOnFlag && _field != NULL && [itsKeyBeforeViewer isEqualToString:@(_field->itsKey)])
			[_fieldView setCenter:itsCenterBeforeViewer];
		itsKeyBeforeViewer = nil;
	}
	[self refreshViewerControls];
}

- (void)viewerModeChanged:(id)sender
{
	[self setViewerMode:([itsViewerCheckbox state] == NSControlStateValueOn)];
	[_window makeFirstResponder:_fieldView];	//	for the keys
}

- (void)zoomButtonPressed:(id)sender
{
	//	Since version 6.3.15, Zoom Out and Zoom In stop the zoom that they started when they're pressed again.
	double	theSize		= fabs([_fieldView lastZoomSpeed]),
			theSpeed	= [_fieldView zoomSpeed];

	switch ([sender tag])
	{
		case 0:		[_fieldView setZoomSpeed:(theSpeed < 0.0 ? 0.0 : -theSize)];	break;
		case 2:		[_fieldView setZoomSpeed:(theSpeed > 0.0 ? 0.0 : +theSize)];	break;
		default:	[_fieldView setZoomSpeed:0.0];									break;
	}
	[self refreshViewerControls];
	[_window makeFirstResponder:_fieldView];
}

- (void)zoomSpeedChanged:(id)sender
{
	double	theSize	= ZoomSpeedOfSlider([itsSpeedSlider doubleValue]);

	if ([_fieldView zoomSpeed] != 0.0)
		[_fieldView setZoomSpeed:copysign(theSize, [_fieldView zoomSpeed])];
	else
		[_fieldView setLastZoomSpeed:copysign(theSize, [_fieldView lastZoomSpeed])];
	[self refreshViewerControls];
}

- (void)showWholeField:(id)sender
{
	[_fieldView showWholeField];
	[self refreshViewerControls];
	[_window makeFirstResponder:_fieldView];
}

- (void)refreshViewerControls
{
	//	The controls' states, the scale shown, and the speed kept in the settings.  The slider follows
	//	the speed that the keys set, but not while it is being dragged.
	bool		theViewerFlag	= [_fieldView viewerMode];
	double		theSpeed		= [_fieldView zoomSpeed],
				theSize			= fabs([_fieldView lastZoomSpeed]),
				thePercent		= 100.0 * [_fieldView pointsPerPixel] * ([_window backingScaleFactor] > 0.0 ? [_window backingScaleFactor] : 1.0),
				theValue		= ZoomSliderValue(theSize);
	NSString	*theText,
				*theReason		= (theViewerFlag ? nil : @"Viewer mode is off");

	//	Since version 6.3.15 Zoom Out and Zoom In are on while they zoom, and Stop is dimmed while nothing does.
	[itsViewerCheckbox setState:(theViewerFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	SetOnOffButton(itsZoomButtons[0], theSpeed < 0.0, @"Zoom Out", nil);
	[itsZoomButtons[0] setExplanation:@"Zooms out steadily until the whole field is half as large as the window. Press it again to stop; R turns the "
									  @"zoom around." dimmedBecause:theReason];
	[itsZoomButtons[1] setExplanation:@"Stops the zoom where it is. Space does the same, and pressed again it goes on."
						dimmedBecause:(theReason != nil ? theReason : theSpeed == 0.0 ? @"nothing is zooming" : nil)];
	SetOnOffButton(itsZoomButtons[2], theSpeed > 0.0, @"Zoom In", nil);
	[itsZoomButtons[2] setExplanation:@"Zooms in steadily, until each pixel of the image covers 16 pixels of the screen. Press it again to stop; R turns "
									  @"the zoom around." dimmedBecause:theReason];
	[itsSpeedSlider setExplanation:@"Sets how fast the zoom goes, from a doubling of the size every 20 seconds to two doublings a second. The keys > and "
								   @"< change it too." dimmedBecause:theReason];
	[itsWholeFieldButton setExplanation:@"Fits the whole field into the window. Use it when you have lost your place; the 0 key does the same."
						  dimmedBecause:theReason];
	[self refreshMatchButton];
	if (fabs([itsSpeedSlider doubleValue] - theValue) > 1e-6 && ([NSEvent pressedMouseButtons] & 1) == 0)
		[itsSpeedSlider setDoubleValue:theValue];

	if ([_fieldView pyramid] == nil || ! (thePercent > 0.0))
		theText = @"";
	else
		theText = [NSString stringWithFormat:@"Zoom %@%@", ZoomPercentText(thePercent),
					(theSpeed > 0.0 ? @", zooming in" : theSpeed < 0.0 ? @", zooming out" : @"")];
	if ( ! [theText isEqualToString:[itsZoomText stringValue]] )
		[itsZoomText setStringValue:theText];

	if (theSize != itsSavedZoomSpeed)
	{
		[[NSUserDefaults standardUserDefaults] setDouble:theSize forKey:kPrefZoomSpeed];
		itsSavedZoomSpeed = theSize;
	}
}

- (void)stretchChanged:(id)sender
{
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];

	[theDefaults setDouble:[itsBrightnessSlider doubleValue] forKey:kPrefBrightness];
	[theDefaults setDouble:[itsStretchSlider doubleValue] forKey:kPrefLogStretch];
	[_fieldView setBrightness:[itsBrightnessSlider doubleValue]];
	[_fieldView setLogStretch:[itsStretchSlider doubleValue]];
	[self refreshInfo];
	[self matchSyntheticField];
}

- (void)refreshSkyMapping
{
	//	Step F:  where the field's pixels are on the sky, when the program knows it, for the position under
	//	the pointer.
	DeepFieldSkyMapping	theMapping		= {0};
	bool				theKnownFlag	= (_field != NULL && [self skyMapping:&theMapping ofField:_field] == nil);

	if (theKnownFlag)
		[_fieldView setSkyMapping:theMapping];
	[_fieldView setHasSkyMapping:theKnownFlag];
	[self rebuildBlinkMenu];
}

#define BLINK_INTERVAL		0.75	//	seconds that each picture is shown
#define BLINK_MAX_SIZE		2048.0	//	pixels on a side of the picture asked of CDS
#define BLINK_MAX_FIELD		10.0	//	degrees across, the largest picture asked

- (void)rebuildBlinkMenu
{
	//	Step F:  Blink with each sky map, and Stop Blinking.  Since version 6.3.15 the map that the field
	//	blinks with is checked, and choosing it again stops;  and the pull-down's name says that it blinks.
	NSMenu			*theMenu		= [[NSMenu alloc] initWithTitle:@"Blink"];
	NSMenuItem		*theItem;
	bool			theKnownFlag	= [_fieldView hasSkyMapping],
					theOnFlag		= ([_fieldView blinking] || itsBlinkRequest != nil);
	unsigned int	i;

	[theMenu setAutoenablesItems:NO];
	[theMenu addItemWithTitle:(theOnFlag ? @"Blinking" : @"Blink") action:NULL keyEquivalent:@""];	//	the pull-down's own title
	for (i = 0; i < NUM_DEEP_FIELD_SKY_MAPS; i++)
	{
		theItem = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:@"Blink with %@", DeepFieldText(gDeepFieldSkyMaps[i].itsName)]
											 action:@selector(blinkChosen:) keyEquivalent:@""];
		[theItem setTarget:self];
		[theItem setTag:(NSInteger) i];
		[theItem setEnabled:theKnownFlag];
		[theItem setState:(theOnFlag && itsBlinkMapNumber == i + 1 ? NSControlStateValueOn : NSControlStateValueOff)];
		[theItem setExplanation:[NSString stringWithFormat:@"Shows the field and %@'s picture of the same place by turns. Only the field's place on the "
									@"sky is sent; choose it again to stop.", DeepFieldText(gDeepFieldSkyMaps[i].itsShortName)]];
		[theMenu addItem:theItem];
	}
	if ( ! theKnownFlag )
	{
		theItem = [[NSMenuItem alloc] initWithTitle:@"(the program doesn't know where this field is on the sky)" action:NULL keyEquivalent:@""];
		[theItem setEnabled:NO];
		[theMenu addItem:theItem];
	}
	[theMenu addItem:[NSMenuItem separatorItem]];
	theItem = [[NSMenuItem alloc] initWithTitle:@"Stop Blinking" action:@selector(blinkChosen:) keyEquivalent:@""];
	[theItem setTarget:self];
	[theItem setTag:-1];
	[theItem setEnabled:theOnFlag];
	[theItem setExplanation:@"Shows the field alone again. Use it when you have finished comparing the two pictures."];
	[theMenu addItem:theItem];
	[itsBlinkButton setMenu:theMenu];
	[itsBlinkButton setAutoenablesItems:NO];
}

- (void)blinkChosen:(NSMenuItem *)sender
{
	if ([sender tag] >= 0 && [sender tag] < NUM_DEEP_FIELD_SKY_MAPS
	 && ! (([_fieldView blinking] || itsBlinkRequest != nil) && itsBlinkMapNumber == (unsigned int) [sender tag] + 1))
		[self startBlinkingWithMap:(unsigned int) [sender tag]];
	else
	{
		[self stopBlinking];
		[self refreshInfo];
	}
	[self rebuildBlinkMenu];
}

- (void)startBlinkingWithMap:(unsigned int)aMap
{
	//	Asks CDS for a square picture, north up, centered on the field and holding the whole of it however
	//	it's turned, at about the field's own scale (at most BLINK_MAX_SIZE pixels on a side).
	const DeepFieldInfo				*theField		= _field;
	DeepFieldSkyMapping				theMapping;
	NSString						*theError;
	double							w,
									h,
									theRA,
									theDec,
									ra,
									dec,
									theRadius		= 0.0,
									theFieldOfView;
	unsigned int					i,
									n;
	DeepFieldCutoutRequest			*theRequest;
	__weak DeepFieldWindowController	*theController	= self;

	[self stopBlinking];
	if (theField == NULL)
		return;
	theError = [self skyMapping:&theMapping ofField:theField];
	if (theError == nil && ! (theField->itsArcsecPerPx > 0.0))
		theError = @"its scale isn't known.";
	if (theError != nil)
	{
		itsBlinkNote = [NSString stringWithFormat:@"No blinking:  %@", theError];
		[self refreshInfo];
		return;
	}
	w = theField->itsWidthPx;
	h = theField->itsHeightPx;
	DeepFieldSkyOfPixel(&theMapping, 0.5 * w, 0.5 * h, &theRA, &theDec);
	for (i = 0; i < 4; i++)
	{
		DeepFieldSkyOfPixel(&theMapping, (i & 1) ? w : 0.0, (i & 2) ? h : 0.0, &ra, &dec);
		theRadius = fmax(theRadius, DeepFieldAngleBetween(theRA, theDec, ra, dec));
	}
	theFieldOfView = 2.0 * theRadius;
	if ( ! (theFieldOfView > 0.0 && theFieldOfView <= BLINK_MAX_FIELD) )
	{
		itsBlinkNote = [NSString stringWithFormat:@"No blinking:  the field is more than %g degrees across.", BLINK_MAX_FIELD];
		[self refreshInfo];
		return;
	}
	n = (unsigned int) fmin(fmax(ceil(3600.0 * theFieldOfView / theField->itsArcsecPerPx), 256.0), BLINK_MAX_SIZE);

	theRequest = [[DeepFieldCutoutRequest alloc] initWithMap:@(gDeepFieldSkyMaps[aMap].itsID)
													   place:[NSString stringWithFormat:@"%.8f %+.8f", theRA, theDec]
												 fieldOfView:theFieldOfView width:n height:n];
	itsBlinkRequest		= theRequest;
	itsBlinkMapNumber	= aMap + 1;	//	since version 6.3.15
	itsBlinkNote	= [NSString stringWithFormat:@"Blink:  asking CDS for %@'s picture of this place\u2026", DeepFieldText(gDeepFieldSkyMaps[aMap].itsShortName)];
	[self refreshInfo];
	[theRequest startWithStatus:^(NSString *aStatus){}
					 completion:^(NSString *anError)
	{
		DeepFieldWindowController	*c	= theController;

		if (c == nil || c->itsBlinkRequest != theRequest)
			return;
		c->itsBlinkRequest = nil;
		[c finishBlinkRequest:theRequest map:aMap field:theField mapping:theMapping error:anError];
	}];
}

- (void)finishBlinkRequest:(DeepFieldCutoutRequest *)aRequest map:(unsigned int)aMap field:(const DeepFieldInfo *)aField
				   mapping:(DeepFieldSkyMapping)aMapping error:(NSString *)anError
{
	CGImageSourceRef	theSource;
	CGImageRef			theImage	= NULL;
	DeepFieldSkyMapping	theCutout;
	CGAffineTransform	theTransform;
	double				theMisfit;
	unsigned int		w			= [aRequest width],
						h			= [aRequest height];

	if (anError == nil && [aRequest picture] != nil)
	{
		theSource = CGImageSourceCreateWithData((__bridge CFDataRef) [aRequest picture], NULL);
		if (theSource != NULL)
		{
			theImage = CGImageSourceCreateImageAtIndex(theSource, 0, NULL);
			CFRelease(theSource);
		}
	}
	DeepFieldCutoutSkyMapping([aRequest ra], [aRequest dec], DeepFieldCutoutArcsecPerPixel([aRequest fieldOfView], w, h), w, h, &theCutout);
	if (theImage == NULL
	 || ! DeepFieldTransformBetween(&theCutout, &aMapping, 0.5 * w, 0.5 * h, 0.25 * w, aField->itsWidthPx, aField->itsHeightPx,
									&theTransform, &theMisfit))
	{
		if (theImage != NULL)
			CGImageRelease(theImage);
		itsBlinkMapNumber = 0;
		itsBlinkNote = [NSString stringWithFormat:@"No blinking:  %@", anError != nil ? anError : @"CDS's picture couldn't be read or placed."];
		[self refreshInfo];
		[self rebuildBlinkMenu];
		return;
	}
	[_fieldView setBlinkImage:theImage transform:theTransform labels:@[@(aField->itsName), @(gDeepFieldSkyMaps[aMap].itsShortName)]];
	CGImageRelease(theImage);
	itsBlinkTimer = [NSTimer scheduledTimerWithTimeInterval:BLINK_INTERVAL target:self selector:@selector(blinkTimerFired:)
												   userInfo:nil repeats:YES];
	itsBlinkNote = [NSString stringWithFormat:@"Blinking with %@:  a picture of the same place, %u \u00D7 %u pixels, made by CDS's hips2fits "
											  @"and placed on the field to within %.2g of its pixels at its corners.  %@  "
											  @"This research made use of hips2fits, a service provided by CDS.",
					DeepFieldText(gDeepFieldSkyMaps[aMap].itsShortName), w, h, theMisfit,
					[aRequest credit] != nil ? [aRequest credit] : @(gDeepFieldSkyMaps[aMap].itsCredit)];
	[self refreshInfo];
	[self rebuildBlinkMenu];
}

- (void)blinkTimerFired:(NSTimer *)aTimer
{
	[_fieldView setBlinkShown: ! [_fieldView blinkShown]];
}

- (void)stopBlinking
{
	[itsBlinkTimer invalidate];
	itsBlinkTimer	= nil;
	[itsBlinkRequest cancel];
	itsBlinkRequest		= nil;
	itsBlinkMapNumber	= 0;
	itsBlinkNote		= nil;
	[_fieldView setBlinkImage:NULL transform:CGAffineTransformIdentity labels:nil];
}

- (void)resetStretch:(id)sender
{
	[itsBrightnessSlider setDoubleValue:0.0];
	[itsStretchSlider setDoubleValue:0.0];
	[self stretchChanged:sender];
}

#pragma mark redshift marks

static NSString *RedshiftListKey(NSString *aField, bool anAllFlag)
{
	//	NED's answer for a field is kept by this key:  the spectroscopic redshifts, or all of them.
	return [NSString stringWithFormat:@"%@%@", aField, anAllFlag ? @" (all)" : @""];
}

//	Added December 2026 (step C of the image-viewer plan):  marks on the field for the objects whose
//	redshifts NED gives, asked for once a field while the marks are on (see DeepFieldRedshiftRequest),
//	placed by the field's place on the sky (see -skyMapping:ofField:), in the main view's redshift colors.

- (void)rebuildMarksMenu
{
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];
	bool			theOnFlag		= [theDefaults boolForKey:kPrefMarks];
	NSMenu			*theMenu		= [[NSMenu alloc] initWithTitle:@"Marks"];
	NSMenuItem		*theItem;
	NSArray			*theItems		= @[
		@[@"Redshifts from NED",							kItemMarksOnOff,	@(theOnFlag),
		  @"Rings each object whose redshift NED, the NASA/IPAC Extragalactic Database, knows; choose it again to remove the rings. Only the field's place on the sky is sent."],
		@[@"Include Uncertain and Photometric Redshifts",	kItemMarksAll,		@([theDefaults boolForKey:kPrefMarksAll]),
		  @"Adds dashed rings for the redshifts that NED calls uncertain, photometric or estimated. Use it when you want every object that has any redshift at all."],
		@[@"Write Each Redshift beside Its Mark",			kItemMarksNumbers,	@([theDefaults boolForKey:kPrefMarksNumbers]),
		  @"Writes the redshift beside each ring, for up to 400 rings in sight. Without it, the pointer on a ring shows what NED says of it."],
		@[@"Ask NED Again",									kItemMarksAgain,	@NO,
		  @"Forgets NED's answer for this field and asks once more. Use it when NED could not be reached, or to get newer redshifts."]];

	[theMenu setAutoenablesItems:NO];
	[theMenu addItemWithTitle:(theOnFlag ? @"Marks \u2713" : @"Marks") action:NULL keyEquivalent:@""];	//	the pull-down's own title,
																									//		since version 6.3.15 checked while they're on
	for (NSArray *theEntry in theItems)
	{
		if ([theEntry[1] isEqualToString:kItemMarksAgain])
		{
			if (theOnFlag)
				[self addFarthestMarksTo:theMenu];	//	step F
			[theMenu addItem:[NSMenuItem separatorItem]];
		}
		theItem = [[NSMenuItem alloc] initWithTitle:theEntry[0] action:@selector(marksChosen:) keyEquivalent:@""];
		[theItem setTarget:self];
		[theItem setRepresentedObject:theEntry[1]];
		[theItem setState:([theEntry[2] boolValue] ? NSControlStateValueOn : NSControlStateValueOff)];
		[theItem setEnabled:([theEntry[1] isEqualToString:kItemMarksOnOff] ? YES :
							 [theEntry[1] isEqualToString:kItemMarksAgain] ? (theOnFlag && _field != NULL
								&& (itsRedshiftLists[RedshiftListKey(@(_field->itsKey), false)] != nil || itsRedshiftLists[RedshiftListKey(@(_field->itsKey), true)] != nil)) :
							 theOnFlag)];
		[theItem setExplanation:theEntry[3]];
		[theMenu addItem:theItem];
	}
	[_marksButton setMenu:theMenu];
	[_marksButton setAutoenablesItems:NO];
}

#define FARTHEST_MARKS	8	//	step F:  places worth a look, listed in the Marks menu

- (void)addFarthestMarksTo:(NSMenu *)aMenu
{
	//	Added December 2026 (step F of the image-viewer plan):  places worth a look, the marked objects with
	//	the highest spectroscopic redshifts.  Choosing one brings it to the middle of the view, at the same
	//	scale, and shows what NED says of it.
	NSArray<DeepFieldMark *>	*theMarks	= DeepFieldFarthestMarks([_fieldView marks], FARTHEST_MARKS);
	NSMenuItem					*theItem;

	if ([theMarks count] == 0)
		return;
	[aMenu addItem:[NSMenuItem separatorItem]];
	theItem = [[NSMenuItem alloc] initWithTitle:@"The farthest, by spectroscopic redshift:" action:NULL keyEquivalent:@""];
	[theItem setEnabled:NO];
	[aMenu addItem:theItem];
	for (DeepFieldMark *m in theMarks)
	{
		theItem = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:@"z = %@   %@", DeepFieldRedshiftText([m z]),
															[[m name] length] > 0 ? [m name] : @"(no name)"]
											 action:@selector(goToMark:) keyEquivalent:@""];
		[theItem setTarget:self];
		[theItem setRepresentedObject:m];
		[theItem setIndentationLevel:1];
		[theItem setExplanation:@"Brings this object to the middle of the window, at the same scale, and shows what NED says of it. Use it to look at the "
								@"most distant galaxies one by one."];
		[aMenu addItem:theItem];
	}
}

- (void)goToMark:(NSMenuItem *)sender
{
	DeepFieldMark	*m	= [sender representedObject];

	if ( ! [m isKindOfClass:[DeepFieldMark class]] || [[_fieldView marks] indexOfObjectIdenticalTo:m] == NSNotFound )
		return;
	[_fieldView setCenter:NSMakePoint([m x], [m y])];
	[_fieldView setChosenMark:m];
}

- (void)marksChosen:(NSMenuItem *)sender
{
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSString		*theItem		= [sender representedObject];

	if ([theItem isEqualToString:kItemMarksOnOff])
	{
		[self setRedshiftMarks: ! [theDefaults boolForKey:kPrefMarks]];
		return;
	}
	if ([theItem isEqualToString:kItemMarksAll])
		[theDefaults setBool: ! [theDefaults boolForKey:kPrefMarksAll] forKey:kPrefMarksAll];
	else
	if ([theItem isEqualToString:kItemMarksNumbers])
		[theDefaults setBool: ! [theDefaults boolForKey:kPrefMarksNumbers] forKey:kPrefMarksNumbers];
	else
	if ([theItem isEqualToString:kItemMarksAgain] && _field != NULL)
		[itsRedshiftLists removeObjectsForKeys:@[RedshiftListKey(@(_field->itsKey), false), RedshiftListKey(@(_field->itsKey), true)]];
	[self refreshMarks];
	[self rebuildMarksMenu];
}

- (void)setRedshiftMarks:(bool)anOnFlag
{
	[[NSUserDefaults standardUserDefaults] setBool:anOnFlag forKey:kPrefMarks];
	[self refreshMarks];
	[self rebuildMarksMenu];
}

- (NSString *)skyMapping:(DeepFieldSkyMapping *)aMapping ofField:(const DeepFieldInfo *)aField
{
	//	Where the field's pixels are on the sky:  a sky cutout's from its request, an image opened from a file
	//	from its tags (unless its scale was typed), and a field of the program's from its file's tags, which
	//	give the whole published image (the field may be a part of it).
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSString			*theKey		= @(aField->itsKey),
						*thePath	= [theLibrary pathForField:aField],
						*theError;
	double				theRA,
						theDec;

	aMapping->itsRA0 = aMapping->itsDec0 = NAN;
	if (thePath == nil)
		return @"the field's file isn't here.";
	if (aField->itsSource == DeepFieldOpened)
	{
		if ( ! [theLibrary openedImage:theKey centerRA:&theRA centerDec:&theDec] )
			return ([theLibrary openedImageIsFromTags:theKey] ?
						@"the file's tags don't give its place on the sky." :
						@"its scale was typed, so its place on the sky isn't known.");
		if ([theLibrary cutoutMapOfOpenedImage:theKey] != nil)
		{
			DeepFieldCutoutSkyMapping(theRA, theDec, aField->itsArcsecPerPx, aField->itsWidthPx, aField->itsHeightPx, aMapping);
			return nil;
		}
		theError = DeepFieldReadSkyMapping(thePath, aField->itsWidthPx, aField->itsHeightPx, aMapping);
	}
	else
	{
		theError = DeepFieldReadSkyMapping(thePath,
						aField->itsFileWidthPx  > 0 ? aField->itsFileWidthPx  : aField->itsWidthPx,
						aField->itsFileHeightPx > 0 ? aField->itsFileHeightPx : aField->itsHeightPx, aMapping);
		if (theError == nil)
		{
			aMapping->itsX0 -= aField->itsCropX;
			aMapping->itsY0 -= aField->itsCropY;
		}
	}
	if (theError != nil)	//	("The file's tags ..." in a sentence of its own)
		theError = [[[theError substringToIndex:1] lowercaseString] stringByAppendingString:[theError substringFromIndex:1]];
	return theError;
}

- (void)refreshMarks
{
	//	The marks, and the Marks menu, whose list of the farthest objects (step F) depends on them.
	[self refreshMarksAndNote];
	[self rebuildMarksMenu];
}

- (void)refreshMarksAndNote
{
	//	The marks for the field shown, and the information line:  NED asked if need be, and its answer
	//	placed on the field.
	NSUserDefaults				*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSString					*theKey,
								*theError;
	DeepFieldSkyMapping			theMapping;
	DeepFieldRedshiftList		*theList;
	NSMutableArray<DeepFieldMark *>	*theShown;
	double						w,
								h,
								theRA,
								theDec,
								theRadius,
								ra,
								dec,
								x,
								y;
	unsigned int				i;
	NSUInteger					theSpectroscopic	= 0,
								theOthers			= 0;
	bool						theAllFlag			= [theDefaults boolForKey:kPrefMarksAll];

	if (_field == NULL)
		return;
	theKey = @(_field->itsKey);
	if ( ! [theDefaults boolForKey:kPrefMarks] )
	{
		[self cancelRedshiftRequest];
		_marksNote = nil;
		[_fieldView setMarks:nil];
		[_fieldView setMarkStatus:nil];
		[self refreshInfo];
		return;
	}
	[self refreshMarkColors];
	[_fieldView setMarkNumbers:[theDefaults boolForKey:kPrefMarksNumbers]];
	[_fieldView setMarks:nil];
	[_fieldView setMarkStatus:nil];
	w = _field->itsWidthPx;
	h = _field->itsHeightPx;

	theError = [self skyMapping:&theMapping ofField:_field];
	if (theError != nil)
	{
		_marksNote = [NSString stringWithFormat:@"No redshift marks:  %@", theError];
		[self refreshInfo];
		return;
	}

	//	NED's answer for the field:  the spectroscopic redshifts, or all of them, which hold the
	//	spectroscopic ones too unless NED had more than DEEP_FIELD_MAX_MARKS.
	theList = itsRedshiftLists[RedshiftListKey(theKey, true)];
	if ( ! theAllFlag && ! ([theList marks] != nil && ! [theList limitReached]) )
		theList = itsRedshiftLists[RedshiftListKey(theKey, false)];
	if (theList == nil)
	{
		//	NED is asked for the circle around the field.
		DeepFieldSkyOfPixel(&theMapping, 0.5 * w, 0.5 * h, &theRA, &theDec);
		theRadius = 0.0;
		for (i = 0; i < 4; i++)
		{
			DeepFieldSkyOfPixel(&theMapping, (i & 1) ? w : 0.0, (i & 2) ? h : 0.0, &ra, &dec);
			theRadius = fmax(theRadius, DeepFieldAngleBetween(theRA, theDec, ra, dec));
		}
		theRadius = 1.01 * theRadius + 1.0 / 3600.0;
		if ( ! (theRadius <= DEEP_FIELD_MAX_MARKS_RADIUS) )
		{
			_marksNote = [NSString stringWithFormat:@"No redshift marks:  the field reaches more than %g degrees from its center, "
													@"more of the sky than NED is asked for at once.", DEEP_FIELD_MAX_MARKS_RADIUS];
			[self refreshInfo];
			return;
		}
		if ( ! [itsRedshiftRequestKey isEqualToString:RedshiftListKey(theKey, theAllFlag)] )
			[self askNEDForField:RedshiftListKey(theKey, theAllFlag) ra:theRA dec:theDec radius:theRadius all:theAllFlag];
		_marksNote = @"Redshift marks:  asking NED for the redshifts in this field…";
		[_fieldView setMarkStatus:@"Asking NED for the redshifts in this field…"];
		[self refreshInfo];
		return;
	}
	if ([theList marks] == nil)
	{
		_marksNote = [NSString stringWithFormat:@"No redshift marks:  %@  (Marks > Ask NED Again tries again.)", [theList error]];
		[self refreshInfo];
		return;
	}

	//	the marks in the field
	theShown = [NSMutableArray array];
	for (DeepFieldMark *m in [theList marks])
	{
		if ( ! DeepFieldPixelOfSky(&theMapping, [m ra], [m dec], &x, &y) || ! (x >= 0.0 && x <= w && y >= 0.0 && y <= h) )
			continue;
		if ([m spectroscopic])
			theSpectroscopic++;
		else
		{
			theOthers++;
			if ( ! theAllFlag )
				continue;
		}
		[m setX:x];
		[m setY:y];
		[theShown addObject:m];
	}
	[_fieldView setMarks:theShown];
	if (theSpectroscopic + (theAllFlag ? theOthers : 0) == 0)
		_marksNote = [NSString stringWithFormat:@"Redshift marks:  NED gives no %@redshifts in this field%@.  %@",
			theAllFlag ? @"" : @"spectroscopic ", theAllFlag ? @"" : @" (Marks > Include Uncertain and Photometric Redshifts asks for the others)",
			gDeepFieldRedshiftCredit];
	else
		_marksNote = [NSString stringWithFormat:@"Redshift marks:  %lu %@ with spectroscopic redshifts from NED%@%@.  %@",
			(unsigned long) theSpectroscopic, theSpectroscopic == 1 ? @"object" : @"objects",
			theAllFlag ? [NSString stringWithFormat:@" (solid rings), and %lu with uncertain, photometric or other ones (dashed)", (unsigned long) theOthers] :
						 @" (Marks > Include Uncertain and Photometric Redshifts adds the others)",
			[theList limitReached] ? [NSString stringWithFormat:@".  NED has more than %u in the circle around the field;  "
										@"only %u of them are marked", DEEP_FIELD_MAX_MARKS, DEEP_FIELD_MAX_MARKS] : @"",
			gDeepFieldRedshiftCredit];
	[self refreshInfo];
}

- (void)refreshMarkColors
{
	id<DeepFieldHost>	theHost		= itsHost;
	NSArray<NSColor *>	*theColors	= nil;
	double				theRange	= 0.0;

	if ([theHost respondsToSelector:@selector(deepFieldRedshiftColors:)])
		theColors = [theHost deepFieldRedshiftColors:&theRange];
	if ((theColors == itsMarkColors || [theColors isEqualToArray:itsMarkColors]) && theRange == itsMarkRange)
		return;
	itsMarkColors	= theColors;
	itsMarkRange	= theRange;
	[_fieldView setMarkColors:theColors];
	[_fieldView setMarkRedshiftRange:theRange];
}

- (void)askNEDForField:(NSString *)aKey ra:(double)aRA dec:(double)aDec radius:(double)aRadius all:(bool)anAllFlag
{
	__weak DeepFieldWindowController	*theController	= self;
	DeepFieldRedshiftRequest			*theRequest;

	[self cancelRedshiftRequest];	//	(one at a time:  it was for another field)
	theRequest = [[DeepFieldRedshiftRequest alloc] initWithRA:aRA dec:aDec radius:aRadius all:anAllFlag];
	itsRedshiftRequest		= theRequest;
	itsRedshiftRequestKey	= [aKey copy];
	[theRequest startWithCompletion:^(NSString *anError)
	{
		DeepFieldWindowController	*c			= theController;
		DeepFieldRedshiftList		*theList	= [[DeepFieldRedshiftList alloc] init];

		if (c == nil)
			return;
		[theList setMarks:(anError == nil ? [theRequest marks] : nil)];
		[theList setError:anError];
		[theList setLimitReached:[theRequest limitReached]];
		c->itsRedshiftLists[aKey] = theList;
		if (c->itsRedshiftRequest == theRequest)
		{
			c->itsRedshiftRequest		= nil;
			c->itsRedshiftRequestKey	= nil;
		}
		[c refreshMarks];
		[c rebuildMarksMenu];
	}];
}

- (void)cancelRedshiftRequest
{
	[itsRedshiftRequest cancel];
	itsRedshiftRequest		= nil;
	itsRedshiftRequestKey	= nil;
}

- (void)libraryChanged:(NSNotification *)aNotification
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	DeepFieldPyramid	*theKept	= nil,
						*theShown	= [_fieldView pyramid];
	NSString			*thePath	= (_field != NULL ? [theLibrary pathForField:_field] : nil);

	//	Since version 6.3.11 the image being prepared is kept while its file stays the same (a download of
	//	another field, or prepared images removed, began it again).
	if (_field != NULL && itsPreparingPyramid != nil && thePath != nil
	 && [[itsPreparingPyramid folder] isEqualToString:
			[DeepFieldPyramid folderForField:_field imagePath:thePath cacheFolder:[theLibrary cacheFolder]]])
		theKept = itsPreparingPyramid;
	[itsPyramids removeAllObjects];		//	a field's file may have come, gone or changed
	if (theKept != nil)
		itsPyramids[@(_field->itsKey)] = theKept;
	[self rebuildPopUp];
	if (_field != NULL && DeepFieldWithKey(@(_field->itsKey)) == NULL)
		[self chooseFieldWithKey:[self openingKey]];	//	an image opened from a file, removed from the menu
	else
	if (theKept != nil)
		;	//	its preparation goes on
	else
	if (_field != NULL && theShown == nil)
		[self chooseFieldWithKey:@(_field->itsKey)];	//	it may have arrived
	else
	if (_field != NULL && thePath == nil)
		[self chooseFieldWithKey:@(_field->itsKey)];	//	or gone
	else
	if (_field != NULL && ! [[NSFileManager defaultManager] fileExistsAtPath:[[theShown folder] stringByAppendingPathComponent:@"prepared.plist"]])
		[self chooseFieldWithKey:@(_field->itsKey)];	//	since version 6.3.11:  or its prepared images were removed
}

- (void)preparerChanged:(NSNotification *)aNotification
{
	//	Since version 6.3.11:  while this window waits for the preparation ahead of time of its own field,
	//	it shows how far that has come.
	NSDictionary	*theInfo	= [aNotification userInfo];

	if (_field == NULL || itsPreparingPyramid == nil || itsOwnProgressFlag || ! [theInfo[@"Key"] isEqual:@(_field->itsKey)])
		return;
	[_fieldView setMessage:[NSString stringWithFormat:@"Preparing the image for display:  %.0f%%\n\n(begun ahead of time;  "
							@"only the first time it's shown)", floor(100.0 * [theInfo[@"Fraction"] doubleValue])]];
}

- (void)showWindow
{
	NSSize	theViewSize,
			theScreenSize;
	CGFloat	theWidth,
			theHeight,
			theFactor,
			theFactorThere	= ChosenLookFactor();

	if ( ! itsPlacedFlag )
	{
		//	At first the field is as large as the main view, as far as the screen allows.  (Since version 6.3.18 the
		//	bars' height depends on the size that they show in, and that on the window's height.)
		theViewSize		= (itsHost != nil ? [itsHost deepFieldMainViewSize] : NSMakeSize(720.0, 480.0));
		theScreenSize	= ([[NSScreen mainScreen] visibleFrame]).size;
		theWidth		= fmin(fmax(theViewSize.width, [_window contentMinSize].width), 0.9 * theScreenSize.width);
		do
		{
			theFactor		= theFactorThere;
			theHeight		= fmin(fmax(theViewSize.height, 214.0) + [self barHeightInWidth:theWidth factor:theFactor]
								+ ceil(fmax(theFactor, 1.0) * INFO_HEIGHT), 0.9 * theScreenSize.height);
			theFactorThere	= [self factorInWidth:theWidth height:theHeight];
		} while (theFactorThere < theFactor - 1.0e-6);
		[_window setContentSize:NSMakeSize(theWidth, theHeight)];
		[self layOutBars];
		[itsHost deepFieldPlaceWindow:_window];
		itsPlacedFlag = true;
		if ([_fieldView viewerMode])	//	since version 6.2.2:  the field fits the view at its first size
			[_fieldView showWholeField];
	}
	//	Since version 6.3.9:  wherever the window was, it comes to the front where it can be seen:
	//	out of the Dock, onto the desktop shown now (ordered out first, it comes back there;  not
	//	when it fills the screen, which is a desktop of its own, or holds a question), and onto a screen.
	if ([_window isMiniaturized])
		[_window deminiaturize:nil];
	else
	if ([_window isVisible] && ! [_window isOnActiveSpace]
	 && ! ([_window styleMask] & NSWindowStyleMaskFullScreen) && [_window attachedSheet] == nil)
		[_window orderOut:nil];
	if ( ! ([_window styleMask] & NSWindowStyleMaskFullScreen) && ! DeepFieldWindowIsReachable(_window) )
	{
		[itsHost deepFieldPlaceWindow:_window];
		if ( ! DeepFieldWindowIsReachable(_window) )
			[_window center];
	}
	if ( ! [_window isVisible] )
		FitWindowOnScreen(_window);	//	since version 6.3.15
	[_window makeKeyAndOrderFront:nil];
	[self followMainView];
	[self refreshSyntheticControls];	//	since version 6.3.15:  what is on may have changed while the window was closed
	if ( ! [[NSUserDefaults standardUserDefaults] boolForKey:kPrefWindowUsed] )
	{
		//	Since version 6.3.11:  the window has been used on this Mac, so its fields are made ready ahead of time.
		[[NSUserDefaults standardUserDefaults] setBool:YES forKey:kPrefWindowUsed];
		[[DeepFieldPreparer sharedPreparer] startAfter:DEEP_FIELD_AHEAD_DELAY];
	}
	if (itsTimer == nil)
	{
		itsTimer = [NSTimer timerWithTimeInterval:0.1 target:self selector:@selector(timerFired:) userInfo:nil repeats:YES];
		[[NSRunLoop currentRunLoop] addTimer:itsTimer forMode:NSRunLoopCommonModes];
	}
}

- (void)timerFired:(NSTimer *)aTimer
{
	@autoreleasepool	//	(version 6.3.18, as for the Deep Tiling panel's timer)
	{
		[self followMainView];
		if ([_fieldView marks] != nil)	//	step C:  the main view's redshift colors may have changed
			[self refreshMarkColors];
		[self refreshViewerControls];	//	since version 6.2.2
		[self refreshSyntheticControls];	//	since version 6.3.13
		[self refreshDownloadsButton];	//	since version 6.3.15
	}
}

- (void)closeWindow
{
	[_window close];
}

- (bool)isVisible
{
	return [_window isVisible];
}

- (bool)isInSight	//	since version 6.3.9
{
	return WindowIsInSight(_window);
}

- (void)showOrCloseWindow	//	since version 6.3.9
{
	if ([self isInSight])
		[self closeWindow];
	else
		[self showWindow];
}

- (NSDictionary *)windowState	//	since version 6.3.15
{
	NSMutableDictionary	*theState	= [NSMutableDictionary dictionary];

	theState[@"open"]			= @([_window isVisible] || [_window isMiniaturized]);
	theState[@"docked"]			= @([_window isMiniaturized]);
	theState[@"placed"]			= @(itsPlacedFlag);
	theState[@"frame"]			= [NSValue valueWithRect:[_window frame]];
	theState[@"viewer"]			= @([_fieldView viewerMode]);
	theState[@"scale"]			= @([_fieldView pointsPerPixel]);
	theState[@"center"]			= [NSValue valueWithPoint:[_fieldView center]];
	if (_field != NULL)
		theState[@"field"]		= @(_field->itsKey);
	if (itsMatchKey != nil)		//	(else there's nothing to go back to)
	{
		theState[@"match field"]	= itsMatchKey;
		theState[@"match center"]	= [NSValue valueWithPoint:itsCenterBeforeMatch];
	}
	if (itsKeyBeforeViewer != nil)
	{
		theState[@"viewer field"]	= itsKeyBeforeViewer;
		theState[@"viewer center"]	= [NSValue valueWithPoint:itsCenterBeforeViewer];
	}
	return theState;
}

- (void)setMotionHeld:(bool)aFlag	//	since version 6.3.17
{
	[_fieldView setMotionHeld:aFlag];
}

- (NSString *)lineForNote	//	since version 6.3.17
{
	//	"Deep Field: Hubble Ultra Deep Field 2014; centered on ...; 0.06″ a point; 900 × 700 points; viewer mode"
	const NSRect				theBounds	= [_fieldView bounds];
	NSMutableArray<NSString *>	*theFacts	= [NSMutableArray array];
	NSString					*thePlace;

	if ( ! [_window isVisible] && ! [_window isMiniaturized])
		return nil;
	if (_field == NULL)
		return @"Deep Field: no field chosen";

	[theFacts addObject:DeepFieldText(_field->itsName)];
	if ([_fieldView pyramid] == nil)
		[theFacts addObject:@"its picture isn't here, or isn't ready yet"];
	else
	{
		thePlace = [_fieldView pointerTextAtViewPoint:NSMakePoint(NSMidX(theBounds), NSMidY(theBounds))];
		if (thePlace != nil)
			[theFacts addObject:[NSString stringWithFormat:@"centered on %@", thePlace]];
		if ([_fieldView pointsPerPixel] > 0.0)
			[theFacts addObject:[NSString stringWithFormat:@"%.3g\u2033 a point", [_fieldView arcsecPerPixel] / [_fieldView pointsPerPixel]]];
	}
	[theFacts addObject:[NSString stringWithFormat:@"%.0f \u00D7 %.0f points", NSWidth(theBounds), NSHeight(theBounds)]];
	if ([_fieldView viewerMode])
		[theFacts addObject:([_fieldView zoomSpeed] == 0.0 ? @"viewer mode" :
			[NSString stringWithFormat:@"viewer mode, zooming %@ at %.2g doublings a second",
				([_fieldView zoomSpeed] > 0.0 ? @"in" : @"out"), fabs([_fieldView zoomSpeed])])];
	if ([_fieldView adjusted])
		[theFacts addObject:[NSString stringWithFormat:@"brightness %.2g, faint parts %.2f", [_fieldView brightness], [_fieldView logStretch]]];
	if ([_fieldView marks] != nil)
		[theFacts addObject:[NSString stringWithFormat:@"%lu redshift marks", (unsigned long) [[_fieldView marks] count]]];
	if ([_fieldView blinking] && itsBlinkMapNumber >= 1 && itsBlinkMapNumber <= NUM_DEEP_FIELD_SKY_MAPS)
		[theFacts addObject:[NSString stringWithFormat:@"blinking with %@", DeepFieldText(gDeepFieldSkyMaps[itsBlinkMapNumber - 1].itsName)]];
	if ([_window isMiniaturized])
		[theFacts addObject:@"in the Dock"];

	return [NSString stringWithFormat:@"Deep Field: %@", [theFacts componentsJoinedByString:@"; "]];
}

- (void)restoreWindowState:(NSDictionary *)aState	//	since version 6.3.15
{
	//	The main view's width has gone back to what it was already, so that this window's scale, which
	//	follows it but in the viewer mode, goes back too.
	NSString	*theKey	= aState[@"field"];

	if (aState == nil)
		return;
	if (theKey != nil && DeepFieldWithKey(theKey) != NULL && (_field == NULL || ! [theKey isEqualToString:@(_field->itsKey)]))
		[self chooseFieldWithKey:theKey];
	if ([aState[@"viewer"] boolValue] != [_fieldView viewerMode])
		[self setViewerMode:[aState[@"viewer"] boolValue]];
	[self followMainView];
	if ([_fieldView pyramid] != nil && _field != NULL && [theKey isEqualToString:@(_field->itsKey)])
	{
		if ([_fieldView viewerMode])
			[_fieldView setPointsPerPixel:[aState[@"scale"] doubleValue]];
		[_fieldView setCenter:[aState[@"center"] pointValue]];
	}
	itsMatchKey				= aState[@"match field"];
	itsCenterBeforeMatch	= (itsMatchKey != nil ? [aState[@"match center"] pointValue] : NSZeroPoint);
	itsKeyBeforeViewer		= aState[@"viewer field"];
	itsCenterBeforeViewer	= (itsKeyBeforeViewer != nil ? [aState[@"viewer center"] pointValue] : NSZeroPoint);

	if ( ! [aState[@"open"] boolValue] )
		[self closeWindow];
	if ( ! ([_window styleMask] & NSWindowStyleMaskFullScreen) )
	{
		[_window setFrame:[aState[@"frame"] rectValue] display:[_window isVisible]];
		itsPlacedFlag = [aState[@"placed"] boolValue];
	}
	if ([aState[@"docked"] boolValue])
		[_window miniaturize:nil];
	[self refreshViewerControls];
}

- (void)windowWillClose:(NSNotification *)aNotification
{
	[itsTimer invalidate];
	itsTimer = nil;
	[self stopBlinking];		//	step F:  its timer and request end with the window
	[self rebuildBlinkMenu];
	[_fieldView setZoomSpeed:0.0];	//	since version 6.2.2:  and the viewer mode's zoom
}

@end


#pragma mark - downloads

NSString *DeepFieldAddFile(
	const DeepFieldInfo	*aField,
	NSString			*aPath,
	NSString			*aFolder)
{
	//	Checks the file at aPath and copies it into aFolder, as the field's file.
	NSString	*theError,
				*theDestination;
	NSError		*theFileError	= nil;

	theError = DeepFieldCheckFile(aField, aPath, NULL);
	if (theError != nil)
		return theError;
	if ( ! [[NSFileManager defaultManager] createDirectoryAtPath:aFolder withIntermediateDirectories:YES attributes:nil error:&theFileError] )
		return [theFileError localizedDescription];
	theDestination = [aFolder stringByAppendingPathComponent:@(aField->itsFile)];
	[[NSFileManager defaultManager] removeItemAtPath:theDestination error:NULL];
	if ( ! [[NSFileManager defaultManager] copyItemAtPath:aPath toPath:theDestination error:&theFileError] )
		return [theFileError localizedDescription];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldLibraryChangedNotification object:nil];
	return nil;
}

//	Since December 2026 (the download choices):  the sets of
//	fields that the Downloads window offers, each holding the one before.
const DeepFieldSet	gDeepFieldSets[NUM_DEEP_FIELD_SETS] =
{
	{"A few",	"two of Hubble's fields and two of Webb's",
		{"HDF_1995", "XDF_2012", "SMACS0723_2022", "AbellS1063_GLIMPSE_2026", NULL}},
	{"Some",	"Hubble's four fields and three of Webb's",
		{"HDF_1995", "HUDF_2004", "XDF_2012", "HUDF_2014_UV", "SMACS0723_2022", "COSMOS_MoM-z14_2026",
		 "AbellS1063_GLIMPSE_2026", NULL}},
	{"Most",	"the 11 fields of the program's full download",
		{"HDF_1995", "HUDF_2004", "XDF_2012", "HUDF_2014_UV", "SMACS0723_2022", "Pandora_UNCOVER_2023",
		 "JADES_GOODS-S_2023", "CEERS_2023_crop", "JADES_GOODS-N_2026crop", "COSMOS_MoM-z14_2026",
		 "AbellS1063_GLIMPSE_2026", NULL}},
	{"All",		"every field: the 11, the CEERS full mosaic and Roman's deep field from NASA, and the two from ESA",
		{"HDF_1995", "HUDF_2004", "XDF_2012", "HUDF_2014_UV", "SMACS0723_2022", "Pandora_UNCOVER_2023",
		 "JADES_GOODS-S_2023", "CEERS_2023_crop", "CEERS_2023_full", "JADES_GOODS-N_2026crop",
		 "COSMOS_MoM-z14_2026", "AbellS1063_GLIMPSE_2026", "Abell3128_Roman_2026", "COSMOS-Web_2025",
		 "MIDIS_HUDF_2025", NULL}}
};

NSArray<NSValue *> *DeepFieldSetFields(
	const DeepFieldSet	*aSet)
{
	NSMutableArray<NSValue *>	*theFields	= [NSMutableArray array];
	unsigned int				i,
								j;

	if (aSet == NULL)
		return theFields;
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
		for (j = 0; j < NUM_DEEP_FIELDS && aSet->itsKeys[j] != NULL; j++)
			if (strcmp(aSet->itsKeys[j], gDeepFields[i].itsKey) == 0)
			{
				[theFields addObject:[NSValue valueWithPointer:&gDeepFields[i]]];
				break;
			}
	return theFields;
}

double DeepFieldSetMegabytes(
	const DeepFieldSet	*aSet)
{
	double	theTotal	= 0.0;

	for (NSValue *theValue in DeepFieldSetFields(aSet))
		theTotal += ((const DeepFieldInfo *) [theValue pointerValue])->itsMegabytes;
	return theTotal;
}

NSString *DeepFieldBytesText(
	double	aBytes)
{
	//	In decimal units, as the Finder gives sizes:  "0.4 MB", "73 MB", "851 MB", "2.1 GB".
	if ( ! (aBytes >= 0.0 && isfinite(aBytes)) )
		return @"?";
	if (aBytes < 0.95e6)
		return [NSString stringWithFormat:@"%.1f MB", aBytes / 1e6];
	if (aBytes < 999.5e6)
		return [NSString stringWithFormat:@"%.0f MB", aBytes / 1e6];
	return [NSString stringWithFormat:@"%.1f GB", aBytes / 1e9];
}

NSString *DeepFieldDurationText(
	double	aSeconds)
{
	double	theMinutes;

	if ( ! (aSeconds >= 0.0 && isfinite(aSeconds)) )
		return @"a time not known";
	if (aSeconds < 45.0)
		return @"under a minute";
	theMinutes = floor(aSeconds / 60.0 + 0.5);
	if (theMinutes <= 1.0)
		return @"about a minute";
	if (theMinutes < 90.0)
		return [NSString stringWithFormat:@"about %.0f minutes", theMinutes];
	return [NSString stringWithFormat:@"about %.1f hours", aSeconds / 3600.0];
}

double DeepFieldFreeBytes(
	NSString	*aFolder)
{
	//	The space free for files on the disk of aFolder, or of the nearest folder above it that exists.
	NSString	*thePath	= aFolder;
	NSNumber	*theFree	= nil;
	NSURL		*theURL;

	while ([thePath length] > 1 && ! [[NSFileManager defaultManager] fileExistsAtPath:thePath])
		thePath = [thePath stringByDeletingLastPathComponent];
	if ([thePath length] == 0)
		return NAN;
	theURL = [NSURL fileURLWithPath:thePath];
	if ( ! [theURL getResourceValue:&theFree forKey:NSURLVolumeAvailableCapacityForImportantUsageKey error:NULL]
	 || theFree == nil || [theFree longLongValue] <= 0 )	//	(0 on some disks;  then the plain figure)
	{
		theFree = nil;
		if ( ! [theURL getResourceValue:&theFree forKey:NSURLVolumeAvailableCapacityKey error:NULL] )
			theFree = nil;
	}
	return (theFree != nil ? [theFree doubleValue] : NAN);
}

static NSString *PartPath(const DeepFieldInfo *aField, NSString *aFolder)
{
	return [aFolder stringByAppendingPathComponent:[NSString stringWithFormat:@"%s.part", aField->itsFile]];
}

static NSDictionary *PartRecord(const DeepFieldInfo *aField)
{
	//	What a broken download of the field noted:  its address ("URL"), the server's validator of the
	//	file ("Validator", its ETag or else its Last-Modified date, "" if it gave neither) and the
	//	file's length in bytes ("Length", -1 if not known).
	id	theRecord	= [[[NSUserDefaults standardUserDefaults] dictionaryForKey:kPrefPartialDownloads] objectForKey:@(aField->itsKey)];

	return ([theRecord isKindOfClass:[NSDictionary class]] ? theRecord : nil);
}

static void SetPartRecord(const DeepFieldInfo *aField, NSDictionary *aRecord)	//	nil removes it
{
	NSUserDefaults		*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSMutableDictionary	*theRecords;

	@synchronized ([DeepFieldDownloader class])
	{
		theRecords = [NSMutableDictionary dictionaryWithDictionary:([theDefaults dictionaryForKey:kPrefPartialDownloads] != nil ?
							[theDefaults dictionaryForKey:kPrefPartialDownloads] : @{})];
		if (aRecord != nil)
			theRecords[@(aField->itsKey)] = aRecord;
		else
			[theRecords removeObjectForKey:@(aField->itsKey)];
		if ([theRecords count] > 0)
			[theDefaults setObject:theRecords forKey:kPrefPartialDownloads];
		else
			[theDefaults removeObjectForKey:kPrefPartialDownloads];
	}
}

static bool ReadContentRange(NSString *aText, int64_t *aFirst, int64_t *aLength)
{
	//	An answer's Content-Range, "bytes <first>-<last>/<length>", with "*" for a length not known
	//	(RFC 9110, section 14.4).
	NSScanner	*theScanner;
	long long	theFirst	= -1,
				theLast		= -1,
				theLength	= -1;

	if (aText == nil)
		return false;
	theScanner = [NSScanner scannerWithString:aText];
	if ( ! ([theScanner scanString:@"bytes" intoString:NULL]
		 && [theScanner scanLongLong:&theFirst]
		 && [theScanner scanString:@"-" intoString:NULL]
		 && [theScanner scanLongLong:&theLast]
		 && [theScanner scanString:@"/" intoString:NULL]
		 && ([theScanner scanString:@"*" intoString:NULL] || [theScanner scanLongLong:&theLength])
		 && theFirst >= 0 && theLast >= theFirst) )
		return false;
	*aFirst		= theFirst;
	*aLength	= theLength;
	return true;
}

@implementation DeepFieldDownloader
{
	//	A data task writes the file straight into the downloads folder (as "<file>.part" until it has
	//	been checked), rather than in the system's temporary folder as a download task would.
	const DeepFieldInfo		*itsField;
	NSURL					*itsURL;
	NSString				*itsFolder,
							*itsPartPath,
							*itsWriteError,
							*itsRangeError;
	void					(^itsProgress)(double);
	void					(^itsCompletion)(NSString *);
	NSURLSession			*itsSession;
	NSURLSessionDataTask	*itsTask;
	NSFileHandle			*itsFile;
	int64_t					itsOffset,			//	where this download asked to go on from:  the part's size when it began
							itsReceived,		//	the part's size now
							itsExpected,		//	the whole file's, -1 if not known
							itsBytesThisTime;	//	received by this download
	NSDate					*itsFirstData;
	double					itsSpeed;			//	bytes a second, so far
	NSInteger				itsStatus;
	bool					itsCancelledFlag,
							itsFinishedFlag,
							itsWholePartFlag;	//	the server said there's nothing after the part (416)
}

- (instancetype)initWithField:(const DeepFieldInfo *)aField url:(NSURL *)aURL toFolder:(NSString *)aFolder
					 progress:(void (^)(double aFraction))aProgress completion:(void (^)(NSString *anError))aCompletion
{
	self = [super init];
	if (self != nil)
	{
		itsField		= aField;
		itsURL			= aURL;
		itsFolder		= [aFolder copy];
		itsPartPath		= PartPath(aField, aFolder);
		itsProgress		= [aProgress copy];
		itsCompletion	= [aCompletion copy];
		itsStatus		= 200;
		itsExpected		= -1;
	}
	return self;
}

+ (int64_t)partialBytesOfField:(const DeepFieldInfo *)aField url:(NSURL *)aURL inFolder:(NSString *)aFolder
{
	//	The size of the field's part, if a download can go on from it:  a download from the same address
	//	left it, and it isn't larger than the file.
	NSDictionary	*theRecord	= (aField != NULL ? PartRecord(aField) : nil);
	NSDictionary	*theAttributes;
	int64_t			theSize,
					theLength;

	if (theRecord == nil || aURL == nil || ! [theRecord[@"URL"] isEqual:[aURL absoluteString]])
		return 0;
	theAttributes	= [[NSFileManager defaultManager] attributesOfItemAtPath:PartPath(aField, aFolder) error:NULL];
	theSize			= (theAttributes != nil ? (int64_t) [theAttributes fileSize] : 0);
	theLength		= ([theRecord[@"Length"] isKindOfClass:[NSNumber class]] ? [theRecord[@"Length"] longLongValue] : -1);
	return (theSize > 0 && (theLength <= 0 || theSize <= theLength) ? theSize : 0);
}

+ (int64_t)keptPartOfField:(const DeepFieldInfo *)aField inFolder:(NSString *)aFolder sourceURL:(NSURL **)aURL
{
	//	Since version 6.3.11, when a field's file may come from more than one address:  the part, from
	//	the address it came from.
	id		theAddress	= (aField != NULL ? PartRecord(aField)[@"URL"] : nil);
	NSURL	*theURL		= ([theAddress isKindOfClass:[NSString class]] ? [NSURL URLWithString:theAddress] : nil);
	int64_t	theBytes	= (theURL != nil ? [DeepFieldDownloader partialBytesOfField:aField url:theURL inFolder:aFolder] : 0);

	if (aURL != NULL)
		*aURL = (theBytes > 0 ? theURL : nil);
	return theBytes;
}

+ (void)forgetPartOfField:(const DeepFieldInfo *)aField inFolder:(NSString *)aFolder
{
	if (aField == NULL)
		return;
	[[NSFileManager defaultManager] removeItemAtPath:PartPath(aField, aFolder) error:NULL];
	SetPartRecord(aField, nil);
}

+ (void)noteSpeed:(double)aBytesPerSecond
{
	if ( ! (aBytesPerSecond > 0.0 && isfinite(aBytesPerSecond)) )
		return;
	[[NSUserDefaults standardUserDefaults] setDouble:aBytesPerSecond forKey:kPrefDownloadSpeed];
	[[NSUserDefaults standardUserDefaults] setObject:[NSDate date] forKey:kPrefDownloadSpeedDate];
}

+ (double)measuredSpeed:(NSDate **)aDate
{
	double	theSpeed	= [[NSUserDefaults standardUserDefaults] doubleForKey:kPrefDownloadSpeed];
	id		theDate		= [[NSUserDefaults standardUserDefaults] objectForKey:kPrefDownloadSpeedDate];

	if (aDate != NULL)
		*aDate = ([theDate isKindOfClass:[NSDate class]] ? theDate : nil);
	return (theSpeed > 0.0 && isfinite(theSpeed) ? theSpeed : 0.0);
}

- (double)bytesPerSecond
{
	return itsSpeed;
}

- (void)start
{
	NSOperationQueue	*theQueue	= [[NSOperationQueue alloc] init];
	NSMutableURLRequest	*theRequest;
	id					theValidator;
	int					theDescriptor;

	[[NSFileManager defaultManager] createDirectoryAtPath:itsFolder withIntermediateDirectories:YES attributes:nil error:NULL];
	itsOffset = [DeepFieldDownloader partialBytesOfField:itsField url:itsURL inFolder:itsFolder];
	if (itsOffset == 0)
		[DeepFieldDownloader forgetPartOfField:itsField inFolder:itsFolder];
	theDescriptor = open([itsPartPath fileSystemRepresentation], O_WRONLY | O_CREAT | (itsOffset > 0 ? O_APPEND : O_TRUNC), 0644);	//	(not atomically, through a temporary folder)
	if (theDescriptor >= 0)
		itsFile = [[NSFileHandle alloc] initWithFileDescriptor:theDescriptor closeOnDealloc:YES];
	if (itsFile == nil)
	{
		dispatch_async(dispatch_get_main_queue(), ^{ [self finish:@"The downloads folder couldn't be written."]; });
		return;
	}
	itsReceived = itsOffset;

	theRequest = [NSMutableURLRequest requestWithURL:itsURL];
	[theRequest setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];		//	from the server, never from a cache
	[theRequest setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];	//	the file's own bytes, which ranges count
	if (itsOffset > 0)
	{
		//	the rest of the file, if the server's file is still the one whose beginning the part holds
		[theRequest setValue:[NSString stringWithFormat:@"bytes=%lld-", (long long) itsOffset] forHTTPHeaderField:@"Range"];
		theValidator = PartRecord(itsField)[@"Validator"];
		if ([theValidator isKindOfClass:[NSString class]] && [theValidator length] > 0)
			[theRequest setValue:theValidator forHTTPHeaderField:@"If-Range"];
	}
	[theQueue setMaxConcurrentOperationCount:1];	//	the delegate's calls one at a time, in order
	itsSession	= [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration defaultSessionConfiguration]
												delegate:self delegateQueue:theQueue];
	itsTask		= [itsSession dataTaskWithRequest:theRequest];
	[itsTask resume];
}

- (void)cancel
{
	itsCancelledFlag = true;
	[itsTask cancel];
	if (itsTask == nil)
		dispatch_async(dispatch_get_main_queue(), ^{ [self finish:@"Cancelled."]; });
}

- (void)finish:(NSString *)anError	//	on the main thread
{
	if (itsFinishedFlag)
		return;
	itsFinishedFlag = true;
	[itsSession finishTasksAndInvalidate];	//	the session lets go of its delegate
	if (itsCompletion != NULL)
		itsCompletion(anError);
}

- (void)URLSession:(NSURLSession *)aSession dataTask:(NSURLSessionDataTask *)aTask didReceiveResponse:(NSURLResponse *)aResponse
	completionHandler:(void (^)(NSURLSessionResponseDisposition))aHandler
{
	NSHTTPURLResponse	*theResponse	= ([aResponse isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *) aResponse : nil);
	NSString			*theValidator;
	int64_t				theFirst		= -1,
						theLength		= -1;
	NSError				*theError		= nil;
	bool				theGoOnFlag		= false;

	itsStatus = (theResponse != nil ? [theResponse statusCode] : 200);
	if (itsStatus == 206)
	{
		//	the rest of the file, after the part
		if (itsOffset > 0
		 && ReadContentRange([theResponse valueForHTTPHeaderField:@"Content-Range"], &theFirst, &theLength)
		 && theFirst == itsOffset)
		{
			itsExpected	= theLength;
			theGoOnFlag	= true;
		}
		else
			itsRangeError = @"The server sent another part of the file than the one asked for.";
	}
	else
	if (itsStatus == 200)
	{
		//	the whole file, from its beginning:  the server's file has changed since the part was
		//	downloaded, or it doesn't send parts of files
		if (itsOffset > 0)
		{
			if ( ! [itsFile truncateAtOffset:0 error:&theError] )
				itsWriteError = [theError localizedDescription];
			itsOffset = itsReceived = 0;
		}
		itsExpected	= [aResponse expectedContentLength];
		theGoOnFlag	= (itsWriteError == nil);
	}
	else
	if (itsStatus == 416 && itsOffset > 0)
		itsWholePartFlag = true;	//	nothing after the part:  it may be the whole file, which the check will tell

	if (theGoOnFlag)
	{
		theValidator = [theResponse valueForHTTPHeaderField:@"ETag"];
		if (theValidator == nil || [theValidator hasPrefix:@"W/"])	//	(a weak ETag can't be used in If-Range)
			theValidator = [theResponse valueForHTTPHeaderField:@"Last-Modified"];
		SetPartRecord(itsField, @{	@"URL"			: [itsURL absoluteString],
									@"Validator"	: (theValidator != nil ? theValidator : @""),
									@"Length"		: @(itsExpected)});
	}
	aHandler(theGoOnFlag ? NSURLSessionResponseAllow : NSURLSessionResponseCancel);
}

- (void)URLSession:(NSURLSession *)aSession dataTask:(NSURLSessionDataTask *)aTask didReceiveData:(NSData *)aData
{
	NSError	*theError	= nil;
	double	theExpected,
			theFraction,
			theSeconds;
	void	(^theProgress)(double)	= itsProgress;

	if (itsWriteError != nil)
		return;
	if ( ! [itsFile writeData:aData error:&theError] )
	{
		itsWriteError = [theError localizedDescription];
		[aTask cancel];
		return;
	}
	if (itsFirstData == nil)
		itsFirstData = [NSDate date];
	itsReceived			+= (int64_t) [aData length];
	itsBytesThisTime	+= (int64_t) [aData length];
	theSeconds = -[itsFirstData timeIntervalSinceNow];
	if (theSeconds >= 1.0)
		itsSpeed = (double) itsBytesThisTime / theSeconds;
	theExpected = (itsExpected > 0 ? (double) itsExpected : 1e6 * itsField->itsMegabytes);
	theFraction = fmin((double) itsReceived / theExpected, 1.0);
	if (theProgress != NULL)
		dispatch_async(dispatch_get_main_queue(), ^{ theProgress(theFraction); });
}

- (void)URLSession:(NSURLSession *)aSession task:(NSURLSessionTask *)aTask didCompleteWithError:(NSError *)anError
{
	NSString			*thePart	= itsPartPath,
						*theFinal	= [itsFolder stringByAppendingPathComponent:@(itsField->itsFile)],
						*theFolder	= itsFolder,
						*theProblem	= nil;
	const DeepFieldInfo	*theField	= itsField;
	double				theSeconds	= (itsFirstData != nil ? -[itsFirstData timeIntervalSinceNow] : 0.0);
	bool				theKeepFlag	= false;

	[itsFile closeFile];
	itsFile = nil;
	if (itsBytesThisTime >= 2000000 && theSeconds >= 0.5)	//	enough to measure the connection's speed
		[DeepFieldDownloader noteSpeed:(double) itsBytesThisTime / theSeconds];

	if (itsCancelledFlag)			theProblem = @"Cancelled.";
	else if (itsWriteError != nil)	theProblem = itsWriteError;
	else if (itsRangeError != nil)
	{
		theProblem	= itsRangeError;
		_refused	= true;		//	(since version 6.3.11)
	}
	else if (itsWholePartFlag)		theProblem = nil;		//	(the part is checked below)
	else if (itsStatus != 200 && itsStatus != 206)
	{
		theProblem	= [NSString stringWithFormat:@"The server answered %ld.", (long) itsStatus];
		theKeepFlag	= (itsStatus >= 500);	//	a trouble of the server's, which may pass
		_refused	= true;
	}
	else if (anError != nil)
	{
		//	broken by the network:  the part is kept, and the next download goes on from it
		theProblem	= [NSString stringWithFormat:@"%@  Stopped at %@ of %@;  the next download goes on from there.",
						[anError localizedDescription], DeepFieldBytesText((double) itsReceived),
						DeepFieldBytesText(itsExpected > 0 ? (double) itsExpected : 1e6 * itsField->itsMegabytes)];
		theKeepFlag	= (itsReceived > 0);
	}
	if (theProblem != nil)
	{
		if ( ! theKeepFlag )
			[DeepFieldDownloader forgetPartOfField:theField inFolder:theFolder];
		dispatch_async(dispatch_get_main_queue(), ^{ [self finish:theProblem]; });
		return;
	}
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0),
	^{
		NSString	*theError	= DeepFieldCheckFile(theField, thePart, NULL);

		dispatch_async(dispatch_get_main_queue(),
		^{
			NSString	*theResult	= theError;

			if (theResult == nil)
			{
				[[NSFileManager defaultManager] removeItemAtPath:theFinal error:NULL];
				if ( ! [[NSFileManager defaultManager] moveItemAtPath:thePart toPath:theFinal error:NULL] )
					theResult = @"The downloaded file couldn't be put in place.";
			}
			[DeepFieldDownloader forgetPartOfField:theField inFolder:theFolder];	//	the part, if it's still there, and its record
			if (theResult == nil)
				[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldLibraryChangedNotification object:nil];
			else
			if (theError != nil)
				self->_refused = true;	//	the file isn't the field's (since version 6.3.11)
			[self finish:theResult];
		});
	});
}

@end


//	Since version 6.3.11:  a field's download from the first of its sources that gives the file.

@implementation DeepFieldFetch
{
	const DeepFieldInfo		*itsField;
	NSString				*itsFolder;
	void					(^itsProgress)(double);
	void					(^itsCompletion)(NSString *);
	NSMutableArray<NSURL *>	*itsSources,		//	still to try, in order
							*itsTried;
	DeepFieldDownloader		*itsDownloader;		//	the source's download under way, or nil
	id<NSObject>			itsActivity;		//	since version 6.3.18:  the Mac doesn't fall asleep by itself meanwhile
	bool					itsStartedFlag,
							itsCancelledFlag,
							itsFinishedFlag;
}

- (instancetype)initWithField:(const DeepFieldInfo *)aField toFolder:(NSString *)aFolder
					 progress:(void (^)(double aFraction))aProgress completion:(void (^)(NSString *anError))aCompletion
{
	self = [super init];
	if (self != nil)
	{
		itsField		= aField;
		itsFolder		= [aFolder copy];
		itsProgress		= [aProgress copy];
		itsCompletion	= [aCompletion copy];
		itsSources		= [NSMutableArray array];
		itsTried		= [NSMutableArray array];
	}
	return self;
}

- (NSArray<NSURL *> *)tried
{
	return [itsTried copy];
}

- (double)bytesPerSecond
{
	return [itsDownloader bytesPerSecond];
}

- (void)addSource:(NSURL *)aURL
{
	NSString	*theScheme	= [[aURL scheme] lowercaseString];

	if (aURL == nil || ! ([theScheme isEqualToString:@"https"] || [theScheme isEqualToString:@"http"]))
		return;
	for (NSURL *theURL in itsSources)
		if ([[theURL absoluteString] isEqualToString:[aURL absoluteString]])
			return;
	[itsSources addObject:aURL];
}

- (void)start
{
	NSURL						*thePartSource	= nil;
	__weak DeepFieldFetch		*theFetch		= self;

	if (itsStartedFlag)
		return;
	itsStartedFlag = true;
	itsActivity = [[NSProcessInfo processInfo] beginActivityWithOptions:NSActivityUserInitiated reason:@"Downloading a deep field"];
	if (itsField == NULL)
	{
		dispatch_async(dispatch_get_main_queue(), ^{ [theFetch finish:@"There's no such field."]; });
		return;
	}
	//	a part kept from a broken download goes on from where it stopped, from where it came
	if ([DeepFieldDownloader keptPartOfField:itsField inFolder:itsFolder sourceURL:&thePartSource] > 0)
		[self addSource:thePartSource];
	//	(each download begins after the caller's action:  never within -start)
	if (itsField->itsOnGitHub)
		[[DeepFieldReleaseFinder sharedFinder] findField:itsField completion:^(NSURL *aURL)
		{
			DeepFieldFetch	*f	= theFetch;

			if (f == nil)
				return;
			[f addSource:aURL];
			[f addSource:[NSURL URLWithString:@(f->itsField->itsURL)]];
			dispatch_async(dispatch_get_main_queue(), ^{ [theFetch next:nil]; });
		}];
	else
	{
		[self addSource:[NSURL URLWithString:@(itsField->itsURL)]];
		dispatch_async(dispatch_get_main_queue(), ^{ [theFetch next:nil]; });
	}
}

- (void)next:(NSString *)aLastError
{
	//	The next source's download, or the end.
	__weak DeepFieldFetch	*theFetch	= self;
	NSURL					*theURL;

	if (itsFinishedFlag)
		return;
	if (itsCancelledFlag)
	{
		[self finish:@"Cancelled."];
		return;
	}
	if ([itsSources count] == 0)
	{
		_refused = ([itsTried count] > 0);
		[self finish:(aLastError != nil ? aLastError : @"The field has no address to download it from.")];
		return;
	}
	theURL = [itsSources firstObject];
	[itsSources removeObjectAtIndex:0];
	[itsTried addObject:theURL];
	_source = theURL;
	itsDownloader = [[DeepFieldDownloader alloc] initWithField:itsField url:theURL toFolder:itsFolder
		progress:^(double aFraction)
		{
			DeepFieldFetch	*f	= theFetch;

			if (f != nil && f->itsProgress != NULL && ! f->itsFinishedFlag)
				f->itsProgress(aFraction);
		}
		completion:^(NSString *anError)
		{
			DeepFieldFetch		*f	= theFetch;
			DeepFieldDownloader	*d;

			if (f == nil)
				return;
			d					= f->itsDownloader;
			f->itsDownloader	= nil;
			if (anError != nil && [d refused] && ! f->itsCancelledFlag)
				[f next:anError];		//	the next source
			else
				[f finish:anError];
		}];
	if (itsProgress != NULL)
		itsProgress(0.0);
	[itsDownloader start];
}

- (void)cancel
{
	itsCancelledFlag = true;
	if (itsDownloader != nil)
		[itsDownloader cancel];		//	(its completion ends the fetch)
	else
	if (itsStartedFlag)
		dispatch_async(dispatch_get_main_queue(), ^{ [self finish:@"Cancelled."]; });	//	(waiting for GitHub's answer)
}

- (void)finish:(NSString *)anError
{
	void	(^theCompletion)(NSString *)	= itsCompletion;

	if (itsFinishedFlag)
		return;
	itsFinishedFlag	= true;
	itsCompletion	= NULL;
	itsProgress		= NULL;
	if (itsActivity != nil)
	{
		[[NSProcessInfo processInfo] endActivity:itsActivity];
		itsActivity = nil;
	}
	if (theCompletion != NULL)
		theCompletion(anError);
}

@end


@implementation DeepFieldSpeedTest
{
	NSURL					*itsURL;
	int64_t					itsLimit,
							itsReceived;
	double					itsSeconds;
	void					(^itsCompletion)(double, NSString *);
	NSURLSession			*itsSession;
	NSURLSessionDataTask	*itsTask;
	NSDate					*itsFirstData;
	NSInteger				itsStatus;
	bool					itsCancelledFlag,
							itsEnoughFlag,
							itsFinishedFlag;
}

- (instancetype)initWithURL:(NSURL *)aURL bytes:(int64_t)aBytes seconds:(double)aSeconds
				 completion:(void (^)(double aBytesPerSecond, NSString *anError))aCompletion
{
	self = [super init];
	if (self != nil)
	{
		itsURL			= aURL;
		itsLimit		= aBytes;
		itsSeconds		= aSeconds;
		itsCompletion	= [aCompletion copy];
		itsStatus		= 200;
	}
	return self;
}

- (void)start
{
	NSOperationQueue	*theQueue	= [[NSOperationQueue alloc] init];
	NSMutableURLRequest	*theRequest	= [NSMutableURLRequest requestWithURL:itsURL];

	[theRequest setValue:[NSString stringWithFormat:@"bytes=0-%lld", (long long) itsLimit - 1] forHTTPHeaderField:@"Range"];
	[theRequest setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
	[theRequest setCachePolicy:NSURLRequestReloadIgnoringLocalCacheData];
	[theQueue setMaxConcurrentOperationCount:1];
	itsSession	= [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration ephemeralSessionConfiguration]
												delegate:self delegateQueue:theQueue];
	itsTask		= [itsSession dataTaskWithRequest:theRequest];
	[itsTask resume];
}

- (void)cancel
{
	itsCancelledFlag = true;
	[itsTask cancel];
}

- (void)URLSession:(NSURLSession *)aSession dataTask:(NSURLSessionDataTask *)aTask didReceiveResponse:(NSURLResponse *)aResponse
	completionHandler:(void (^)(NSURLSessionResponseDisposition))aHandler
{
	itsStatus = ([aResponse isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *) aResponse statusCode] : 200);
	aHandler(itsStatus == 200 || itsStatus == 206 ? NSURLSessionResponseAllow : NSURLSessionResponseCancel);
}

- (void)URLSession:(NSURLSession *)aSession dataTask:(NSURLSessionDataTask *)aTask didReceiveData:(NSData *)aData
{
	if (itsEnoughFlag)
		return;
	if (itsFirstData == nil)
		itsFirstData = [NSDate date];
	itsReceived += (int64_t) [aData length];
	if (itsReceived >= itsLimit || -[itsFirstData timeIntervalSinceNow] >= itsSeconds)
	{
		itsEnoughFlag = true;	//	(the time is taken when the task ends, just after)
		[aTask cancel];
	}
}

- (void)URLSession:(NSURLSession *)aSession task:(NSURLSessionTask *)aTask didCompleteWithError:(NSError *)anError
{
	double		theSeconds	= (itsFirstData != nil ? -[itsFirstData timeIntervalSinceNow] : 0.0),
				theSpeed	= 0.0;
	NSString	*theProblem	= nil;

	if (itsCancelledFlag)
		theProblem = @"Cancelled.";
	else if (itsStatus != 200 && itsStatus != 206)
		theProblem = [NSString stringWithFormat:@"The server answered %ld.", (long) itsStatus];
	else if (anError != nil && ! itsEnoughFlag)
		theProblem = [anError localizedDescription];
	else if (itsReceived < 500000 || ! (theSeconds > 0.0))
		theProblem = @"Too little came to measure the speed.";
	else
	{
		theSpeed = (double) itsReceived / theSeconds;
		[DeepFieldDownloader noteSpeed:theSpeed];
	}
	dispatch_async(dispatch_get_main_queue(),
	^{
		if (self->itsFinishedFlag)
			return;
		self->itsFinishedFlag = true;
		[self->itsSession finishTasksAndInvalidate];
		if (self->itsCompletion != NULL)
			self->itsCompletion(theSpeed, theProblem);
	});
}

@end


#pragma mark - the fields ready at once (since version 6.3.11)

static bool ReadImageKind(NSString *aPath, bool *aJPEGFlag, int *aDepth)
{
	//	From the image file's header:  whether it's a JPEG image, and its bits a channel.
	CGImageSourceRef	theSource;
	NSDictionary		*theProperties;

	*aJPEGFlag	= false;
	*aDepth		= 8;
	if ([aPath length] == 0)
		return false;
	theSource = CGImageSourceCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:aPath], NULL);
	if (theSource == NULL || CGImageSourceGetCount(theSource) < 1)
	{
		if (theSource != NULL)
			CFRelease(theSource);
		return false;
	}
	*aJPEGFlag		= (CGImageSourceGetType(theSource) != NULL
					&& CFStringCompare(CGImageSourceGetType(theSource), CFSTR("public.jpeg"), 0) == kCFCompareEqualTo);
	theProperties	= CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(theSource, 0, NULL));
	CFRelease(theSource);
	if ([theProperties[(__bridge NSString *) kCGImagePropertyDepth] intValue] > 0)
		*aDepth = [theProperties[(__bridge NSString *) kCGImagePropertyDepth] intValue];
	return true;
}

double DeepFieldPreparationMemory(
	const DeepFieldInfo	*aField,
	NSString			*aPath)
{
	//	6 bytes a pixel of the file, twice that for a JPEG image (which the preparation copies) and for
	//	one of 16 bits a channel.  An image is decoded at 4 bytes a pixel, but the peaks measured are
	//	higher:  5.3 to 7.7 bytes a pixel for the CEERS full mosaic (see the Read Me), and 1.4 times 4
	//	bytes a pixel when macOS's own sips decoded Roman's TIFF image of Orion (December 2026, on a
	//	MacBook Pro with 64 GB).  Until step A of the image-viewer plan (December 2026) the estimate was
	//	4 bytes a pixel.  (Up to version 6.3.10 the preparation worked it out itself.)
	bool	theJPEGFlag;
	int		theDepth;

	if (aField == NULL || ! ReadImageKind(aPath, &theJPEGFlag, &theDepth))
		return NAN;
	return 6.0 * aField->itsFileWidthPx * (double) aField->itsFileHeightPx
		 * (theJPEGFlag ? 2.0 : 1.0) * (theDepth > 8 ? 2.0 : 1.0);
}

double DeepFieldPreparedDiskBytes(
	const DeepFieldInfo	*aField,
	NSString			*aPath)
{
	//	Twice the file's size;  for a JPEG image, whose prepared tiles are much larger than its file,
	//	2 bytes a pixel of the field.  Measured (the Read Me's table, on an iMac):  at most 1.65 times
	//	the file for the PNG and TIFF images, and 1.92 bytes a pixel for COSMOS's JPEG image.
	bool			theJPEGFlag;
	int				theDepth;
	NSDictionary	*theAttributes;

	if (aField == NULL)
		return NAN;
	if (ReadImageKind(aPath, &theJPEGFlag, &theDepth) && theJPEGFlag)
		return 2.0 * aField->itsWidthPx * (double) aField->itsHeightPx;
	theAttributes = ([aPath length] > 0 ?
		[[NSFileManager defaultManager] attributesOfItemAtPath:[aPath stringByResolvingSymlinksInPath] error:NULL] : nil);
	return 2.0 * (theAttributes != nil && [theAttributes fileSize] > 0 ? (double) [theAttributes fileSize] : 1e6 * aField->itsMegabytes);
}

DeepFieldMacFacts DeepFieldFactsOfThisMac(void)
{
	DeepFieldMacFacts	theFacts;
	NSString			*thePath	= [[DeepFieldLibrary sharedLibrary] downloadFolder];
	NSNumber			*theTotal	= nil;

	theFacts.itsMemoryBytes	= (double) [[NSProcessInfo processInfo] physicalMemory];
	theFacts.itsFreeBytes	= DeepFieldFreeBytes(thePath);
	theFacts.itsDiskBytes	= NAN;
	while ([thePath length] > 1 && ! [[NSFileManager defaultManager] fileExistsAtPath:thePath])
		thePath = [thePath stringByDeletingLastPathComponent];
	if ([thePath length] > 0
	 && [[NSURL fileURLWithPath:thePath] getResourceValue:&theTotal forKey:NSURLVolumeTotalCapacityKey error:NULL]
	 && theTotal != nil && [theTotal doubleValue] > 0.0)
		theFacts.itsDiskBytes = [theTotal doubleValue];
	return theFacts;
}

double DeepFieldTileMemory(
	double	aMemoryBytes)
{
	//	A sixteenth of the Mac's memory, from 256 MB to 4 GB (768 MB if the memory isn't known).
	if ( ! (aMemoryBytes > 0.0 && isfinite(aMemoryBytes)) )
		return 768.0 * 1048576.0;
	return fmin(fmax(aMemoryBytes / 16.0, 256.0 * 1048576.0), 4096.0 * 1048576.0);
}

DeepFieldMacLimits DeepFieldLimitsForMac(
	DeepFieldMacFacts	aFacts)
{
	DeepFieldMacLimits	theLimits;
	bool				theDiskFlag	= (aFacts.itsDiskBytes > 0.0 && isfinite(aFacts.itsDiskBytes)),
						theFreeFlag	= (aFacts.itsFreeBytes >= 0.0 && isfinite(aFacts.itsFreeBytes));

	theLimits.itsAheadMemory	= DEEP_FIELD_AHEAD_MEMORY_SHARE * aFacts.itsMemoryBytes;
	theLimits.itsShownMemory	= DEEP_FIELD_SHOWN_MEMORY_SHARE * aFacts.itsMemoryBytes;
	theLimits.itsTileMemory		= DeepFieldTileMemory(aFacts.itsMemoryBytes);
	theLimits.itsKeepFree		= fmax(DEEP_FIELD_KEEP_FREE_BYTES, theDiskFlag ? DEEP_FIELD_KEEP_FREE_SHARE * aFacts.itsDiskBytes : 0.0);
	theLimits.itsSavedPrepared	= DEEP_FIELD_SAVED_PREPARED;
	theLimits.itsSaveDiskSpace	= ( ! theFreeFlag
								 || aFacts.itsFreeBytes < DEEP_FIELD_SAVE_DISK_BYTES
								 || (theDiskFlag && aFacts.itsFreeBytes < DEEP_FIELD_SAVE_DISK_SHARE * aFacts.itsDiskBytes));
	theLimits.itsSaveDownloads	= true;
	return theLimits;
}

static NSString *DiskSizeText(double aBytes)
{
	//	"705 GB", "1,000 GB", "49.8 GB", "8.5 GB":  decimal units, as the Finder gives the sizes of disks.
	//	Version 6.3.12:  to a tenth of a GB under 100 GB (it was under 10 GB), so that a Mac with 49.8 GB
	//	free, just under the line at which Save disk space starts on, isn't shown as having 50 GB free.
	long long	theGigabytes;

	if ( ! (aBytes >= 0.0 && isfinite(aBytes)) )
		return @"?";
	if (aBytes < 99.95e9)
		return [NSString stringWithFormat:@"%.1f GB", aBytes / 1e9];
	theGigabytes = llround(aBytes / 1e9);
	return (theGigabytes < 1000 ? [NSString stringWithFormat:@"%lld GB", theGigabytes] :
			[NSString stringWithFormat:@"%lld,%03lld GB", theGigabytes / 1000, theGigabytes % 1000]);
}

static NSString *MemorySizeText(double aBytes)
{
	//	"16 GB", "6.9 GB", "512 MB":  in binary units, as memory is counted.
	if ( ! (aBytes >= 0.0 && isfinite(aBytes)) )
		return @"?";
	if (aBytes < 1073741824.0)
		return [NSString stringWithFormat:@"%.0f MB", aBytes / 1048576.0];
	if (aBytes < 9.95 * 1073741824.0)
		return [NSString stringWithFormat:@"%.1f GB", aBytes / 1073741824.0];
	return [NSString stringWithFormat:@"%.0f GB", aBytes / 1073741824.0];
}

NSString *DeepFieldMacText(
	DeepFieldMacFacts	aFacts)
{
	NSString	*theMemory	= [NSString stringWithFormat:@"%.0f GB of memory", aFacts.itsMemoryBytes / 1073741824.0];

	if (aFacts.itsFreeBytes >= 0.0 && isfinite(aFacts.itsFreeBytes) && aFacts.itsDiskBytes > 0.0 && isfinite(aFacts.itsDiskBytes))
		return [NSString stringWithFormat:@"%@;  %@ free of %@ (%.0f%%)", theMemory, DiskSizeText(aFacts.itsFreeBytes),
					DiskSizeText(aFacts.itsDiskBytes), 100.0 * aFacts.itsFreeBytes / aFacts.itsDiskBytes];
	if (aFacts.itsFreeBytes >= 0.0 && isfinite(aFacts.itsFreeBytes))
		return [NSString stringWithFormat:@"%@;  %@ free on the disk", theMemory, DiskSizeText(aFacts.itsFreeBytes)];
	return theMemory;
}

bool DeepFieldSaveDiskSpace(void)
{
	id	theValue	= [[NSUserDefaults standardUserDefaults] objectForKey:kPrefSaveDiskSpace];

	return ([theValue isKindOfClass:[NSNumber class]] ? [theValue boolValue] :
			DeepFieldLimitsForMac(DeepFieldFactsOfThisMac()).itsSaveDiskSpace);
}

bool DeepFieldSaveDownloads(void)
{
	id	theValue	= [[NSUserDefaults standardUserDefaults] objectForKey:kPrefSaveDownloads];

	return ([theValue isKindOfClass:[NSNumber class]] ? [theValue boolValue] :
			DeepFieldLimitsForMac(DeepFieldFactsOfThisMac()).itsSaveDownloads);
}

bool DeepFieldSwitchIsChosenForMac(
	NSString	*aKey)
{
	return ! [[[NSUserDefaults standardUserDefaults] objectForKey:aKey] isKindOfClass:[NSNumber class]];
}


//	The preparations ahead of time

#define kPreparerOffText	@"Off:  with Save disk space on, a field's image is prepared when it's shown."

static bool DeepFieldWindowWasUsed(void)
{
	//	The Deep Field window has been shown on this Mac:  since version 6.3.11 it notes so, and before that
	//	it kept the field it showed last.
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];

	return [theDefaults boolForKey:kPrefWindowUsed] || [theDefaults stringForKey:kPrefDeepField] != nil;
}

@interface DeepFieldPreparerRun : NSObject	//	one preparation ahead of time, and why it stopped
@property (atomic)			bool		stopped,		//	for a field shown, by -stop, or for a shortage of memory
										forMemory,		//	for a shortage of memory
										diskFull;		//	the disk came down to the space that work ahead of time leaves free
@property (atomic, copy)	NSString	*stopStatus;	//	the preparer's status once it has stopped
@end
@implementation DeepFieldPreparerRun
@end

@interface DeepFieldPreparer ()
- (void)powerStateChanged:(NSNotification *)aNotification;
@end
@implementation DeepFieldPreparer
{
	NSTimer						*itsTimer;
	DeepFieldPreparerRun		*itsRun;			//	the preparation under way, or nil
	NSInteger					itsShown;			//	the Deep Field window's own preparations under way
	dispatch_source_t			itsMemorySource;
	bool						itsMemoryShortFlag;	//	macOS reports a shortage of memory
	NSCountedSet<NSString *>	*itsMemoryStops;	//	the fields whose preparation a shortage of memory stopped
	NSMutableDictionary<NSString *, NSString *>	*itsFailures;	//	the fields whose preparation failed, with why:
														//		not tried again ahead of time while the program runs
	bool						itsDownloadsAskedFlag;	//	with "Download only when I ask" off, the fields not on this Mac were asked for
}

+ (DeepFieldPreparer *)sharedPreparer
{
	static DeepFieldPreparer	*thePreparer	= nil;
	static dispatch_once_t		theOnce;

	dispatch_once(&theOnce, ^{ thePreparer = [[DeepFieldPreparer alloc] init]; });
	return thePreparer;
}

- (instancetype)init
{
	__weak DeepFieldPreparer	*thePreparer;

	self = [super init];
	if (self != nil)
	{
		thePreparer		= self;
		_status			= @"not started yet.";
		itsMemoryStops	= [NSCountedSet set];
		itsFailures		= [NSMutableDictionary dictionary];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(libraryChanged:)
													 name:DeepFieldLibraryChangedNotification object:nil];
		if (@available(macOS 12.0, *))
			[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(powerStateChanged:)
														 name:NSProcessInfoPowerStateDidChangeNotification object:nil];
		itsMemorySource = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
							DISPATCH_MEMORYPRESSURE_NORMAL | DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL,
							dispatch_get_main_queue());
		if (itsMemorySource != NULL)
		{
			dispatch_source_set_event_handler(itsMemorySource, ^{ [thePreparer memoryPressureChanged]; });
			dispatch_resume(itsMemorySource);
		}
	}
	return self;
}

- (void)setStatusText:(NSString *)aStatus
{
	_status = [aStatus copy];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldPreparerChangedNotification object:self
		userInfo:(_preparingKey != nil ? @{@"Key": _preparingKey, @"Fraction": @(_fraction)} : @{@"Fraction": @(_fraction)})];
}

- (void)startAfter:(double)aDelay
{
	if ( ! _enabled )
		return;
	[itsTimer invalidate];
	itsTimer = [NSTimer scheduledTimerWithTimeInterval:fmax(aDelay, 0.0) target:self selector:@selector(timerFired:)
											  userInfo:nil repeats:NO];
}

- (void)timerFired:(NSTimer *)aTimer
{
	itsTimer = nil;
	[self passNow];
}

- (void)libraryChanged:(NSNotification *)aNotification
{
	[self startAfter:5.0];		//	a field may have come:  it's prepared after the others
}

- (void)powerStateChanged:(NSNotification *)aNotification
{
	dispatch_async(dispatch_get_main_queue(), ^{ [self startAfter:DEEP_FIELD_AHEAD_DELAY]; });	//	(posted on any thread)
}

- (void)memoryPressureChanged
{
	unsigned long	theLevel	= dispatch_source_get_data(itsMemorySource);

	if ((theLevel & (DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL)) != 0)
	{
		itsMemoryShortFlag = true;
		if (itsRun != nil)
		{
			[itsRun setForMemory:true];
			[itsRun setStopStatus:@"Waiting:  macOS reports a shortage of memory."];
			[itsRun setStopped:true];
		}
		[itsTimer invalidate];
		itsTimer = nil;
		if (itsRun == nil)
			[self setStatusText:@"Waiting:  macOS reports a shortage of memory."];
	}
	else
	if ((theLevel & DISPATCH_MEMORYPRESSURE_NORMAL) != 0 && itsMemoryShortFlag)
	{
		itsMemoryShortFlag = false;
		[self startAfter:DEEP_FIELD_AHEAD_DELAY];
	}
}

+ (NSString *)nextOfFields:(NSArray<NSDictionary *> *)someFields limits:(DeepFieldMacLimits)aLimits
				 freeBytes:(double)aFreeBytes reason:(NSString **)aReason
{
	//	The field not yet prepared that needs the least memory, of those whose preparation fits the limits.
	NSArray<NSDictionary *>	*theOrder;
	const DeepFieldInfo		*f;
	double					theMemory,
							theDisk;

	if (aReason != NULL)
		*aReason = nil;
	theOrder = [someFields sortedArrayWithOptions:NSSortStable usingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b)
	{
		double	m	= [a[@"Memory"] doubleValue],
				n	= [b[@"Memory"] doubleValue];

		return (m < n ? NSOrderedAscending : m > n ? NSOrderedDescending : NSOrderedSame);
	}];
	for (NSDictionary *theItem in theOrder)
	{
		f			= DeepFieldWithKey(theItem[@"Key"]);
		theMemory	= [theItem[@"Memory"] doubleValue];
		theDisk		= [theItem[@"Disk"] doubleValue];
		if (f == NULL || [theItem[@"Prepared"] boolValue] || [theItem[@"Skip"] boolValue] || ! isfinite(theMemory))
			continue;
		if (theMemory > aLimits.itsAheadMemory)
		{
			if (aReason != NULL && *aReason == nil)
				*aReason = [NSString stringWithFormat:@"%@ needs about %@ of memory to prepare, more than this Mac gives a "
							@"preparation ahead of time (%@):  it's prepared when it's shown.", DeepFieldText(f->itsName),
							MemorySizeText(theMemory), MemorySizeText(aLimits.itsAheadMemory)];
			continue;
		}
		if ( ! (aFreeBytes >= 0.0 && isfinite(aFreeBytes)) )
		{
			if (aReason != NULL && *aReason == nil)
				*aReason = @"The disk's free space isn't known, so nothing is prepared ahead of time.";
			continue;
		}
		if ( ! isfinite(theDisk) || aFreeBytes - theDisk < aLimits.itsKeepFree )
		{
			if (aReason != NULL && *aReason == nil)
				*aReason = [NSString stringWithFormat:@"The disk has %@ free, and work ahead of time leaves %@ free:  "
							@"%@ is prepared when it's shown.", DiskSizeText(aFreeBytes), DiskSizeText(aLimits.itsKeepFree),
							DeepFieldText(f->itsName)];
			continue;
		}
		if (aReason != NULL)
			*aReason = nil;
		return theItem[@"Key"];
	}
	return nil;
}

- (void)passNow
{
	//	Looks for a field to prepare, and starts on it.
	DeepFieldLibrary				*theLibrary	= [DeepFieldLibrary sharedLibrary];
	DeepFieldMacFacts				theFacts;
	DeepFieldMacLimits				theLimits;
	NSMutableArray<NSDictionary *>	*theItems	= [NSMutableArray array];
	NSMutableDictionary				*thePyramids	= [NSMutableDictionary dictionary];
	NSString						*thePath,
									*theKey,
									*theReason	= nil;
	DeepFieldPyramid				*thePyramid;
	unsigned int					i,
									thePrepared	= 0;
	const DeepFieldInfo				*f;

	[itsTimer invalidate];
	itsTimer = nil;
	if ( ! DeepFieldWindowWasUsed() )
	{
		[self setStatusText:@"Not yet:  nothing is done ahead of time until the Deep Field window has been shown on this Mac."];
		return;
	}
	if ( ! DeepFieldSaveDownloads() && ! itsDownloadsAskedFlag )
	{
		//	the fields not on this Mac:  asked for once while the program runs (and again by Get Everything
		//	Ready and the switch), so that a download that ends badly isn't tried again and again
		itsDownloadsAskedFlag = true;
		[[DeepFieldDownloadsController sharedController]
			downloadMissingFieldsKeepingFree:DeepFieldLimitsForMac(DeepFieldFactsOfThisMac()).itsKeepFree];
	}
	if (itsRun != nil)
		return;		//	(the next pass comes when it ends)
	if (DeepFieldSaveDiskSpace())
	{
		[self setStatusText:kPreparerOffText];
		return;
	}
	if (itsShown > 0)
	{
		[self setStatusText:@"Waiting:  the Deep Field window is preparing a field."];
		return;
	}
	if (itsMemoryShortFlag)
	{
		[self setStatusText:@"Waiting:  macOS reports a shortage of memory."];
		return;
	}
	if (@available(macOS 12.0, *))
	{
		if ([[NSProcessInfo processInfo] isLowPowerModeEnabled])
		{
			[self setStatusText:@"Waiting:  Low Power Mode is on."];
			return;
		}
	}

	//	the program's fields on this Mac
	theFacts	= DeepFieldFactsOfThisMac();
	theLimits	= DeepFieldLimitsForMac(theFacts);
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		f		= &gDeepFields[i];
		thePath	= [theLibrary pathForField:f];
		if (thePath == nil)
			continue;
		theKey		= @(f->itsKey);
		thePyramid	= [[DeepFieldPyramid alloc] initWithField:f imagePath:thePath cacheFolder:[theLibrary cacheFolder]];
		thePyramids[theKey] = thePyramid;
		if ([thePyramid isPrepared])
			thePrepared++;
		[theItems addObject:@{	@"Key"		: theKey,
								@"Memory"	: @(DeepFieldPreparationMemory(f, thePath)),
								@"Disk"		: @(DeepFieldPreparedDiskBytes(f, thePath)),
								@"Prepared"	: @([thePyramid isPrepared]),
								@"Skip"		: @(itsFailures[theKey] != nil || [itsMemoryStops countForObject:theKey] >= 2)}];
	}
	theKey = [DeepFieldPreparer nextOfFields:theItems limits:theLimits freeBytes:theFacts.itsFreeBytes reason:&theReason];
	if (theKey == nil)
	{
		[self setStatusText:[self restingStatusOf:theItems prepared:thePrepared reason:theReason]];
		return;
	}
	[self prepareField:DeepFieldWithKey(theKey) pyramid:thePyramids[theKey] limits:theLimits];
}

- (NSString *)restingStatusOf:(NSArray<NSDictionary *> *)someItems prepared:(unsigned int)aPrepared reason:(NSString *)aReason
{
	NSMutableString	*theText;
	NSString		*theKey;

	if ([someItems count] == 0)
		return @"No field is on this Mac.";
	theText = [NSMutableString stringWithString:(aPrepared == [someItems count] ?
		[NSString stringWithFormat:@"All %lu fields on this Mac are prepared.", (unsigned long) [someItems count]] :
		[NSString stringWithFormat:@"%u of the %lu fields on this Mac are prepared.", aPrepared, (unsigned long) [someItems count]])];
	if (aReason != nil)
		[theText appendFormat:@"  %@", aReason];
	for (NSDictionary *theItem in someItems)
	{
		theKey = theItem[@"Key"];
		if ([theItem[@"Prepared"] boolValue])
			continue;
		if (itsFailures[theKey] != nil)
			[theText appendFormat:@"  %@ couldn't be prepared:  %@", DeepFieldText(DeepFieldWithKey(theKey)->itsName), itsFailures[theKey]];
		else
		if ([itsMemoryStops countForObject:theKey] >= 2)
			[theText appendFormat:@"  %@ is prepared when it's shown:  a shortage of memory stopped its preparation twice.",
							DeepFieldText(DeepFieldWithKey(theKey)->itsName)];
	}
	return theText;
}

- (void)prepareField:(const DeepFieldInfo *)aField pyramid:(DeepFieldPyramid *)aPyramid limits:(DeepFieldMacLimits)aLimits
{
	DeepFieldPreparerRun		*theRun			= [[DeepFieldPreparerRun alloc] init];
	NSString					*theCache		= [[DeepFieldLibrary sharedLibrary] cacheFolder];
	double						theKeepFree		= aLimits.itsKeepFree;
	__weak DeepFieldPreparer	*thePreparer	= self;

	itsRun			= theRun;
	_preparingKey	= @(aField->itsKey);
	_fraction		= 0.0;
	[self setStatusText:[NSString stringWithFormat:@"Preparing %@ ahead of time:  0%%", DeepFieldText(aField->itsName)]];
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0),
	^{
		__block int		thePercent		= 0;
		__block double	theLastCheck	= 0.0;
		NSString		*theError;

		theError = [aPyramid prepareWithProgress:
			^(double aFraction)
			{
				int	p	= (int) floor(100.0 * aFraction);

				if (p == thePercent)
					return;
				thePercent = p;
				dispatch_async(dispatch_get_main_queue(), ^{ [thePreparer run:theRun field:aField progressed:aFraction]; });
			}
			cancelled:
			^bool
			{
				double	theNow	= CFAbsoluteTimeGetCurrent(),
						theFree;

				if ([theRun stopped] || [theRun diskFull])
					return true;
				if (theNow - theLastCheck >= 2.0)	//	(the disk's free space, every 2 seconds)
				{
					theLastCheck	= theNow;
					theFree			= DeepFieldFreeBytes(theCache);
					if (isfinite(theFree) && theFree < theKeepFree)
					{
						[theRun setDiskFull:true];
						return true;
					}
				}
				return false;
			}
			qos:QOS_CLASS_UTILITY];
		dispatch_async(dispatch_get_main_queue(), ^{ [thePreparer run:theRun field:aField endedWithError:theError]; });
	});
}

- (void)run:(DeepFieldPreparerRun *)aRun field:(const DeepFieldInfo *)aField progressed:(double)aFraction
{
	if (aRun != itsRun || [aRun stopped])
		return;
	_fraction = fmin(fmax(aFraction, 0.0), 1.0);
	[self setStatusText:[NSString stringWithFormat:@"Preparing %@ ahead of time:  %.0f%%", DeepFieldText(aField->itsName),
							floor(100.0 * _fraction)]];
}

- (void)run:(DeepFieldPreparerRun *)aRun field:(const DeepFieldInfo *)aField endedWithError:(NSString *)anError
{
	NSString	*theKey	= @(aField->itsKey);

	if (aRun != itsRun)
		return;
	itsRun			= nil;
	_preparingKey	= nil;
	_fraction		= 0.0;
	if (anError == nil)
	{
		[self setStatusText:[NSString stringWithFormat:@"%@ is prepared.", DeepFieldText(aField->itsName)]];
		[self startAfter:1.0];	//	the next field
	}
	else
	if ([aRun diskFull])
		[self setStatusText:[NSString stringWithFormat:@"Stopped:  the disk came down to the %@ free that work ahead of time "
								@"leaves.  %@ is prepared when it's shown.",
								DiskSizeText(DeepFieldLimitsForMac(DeepFieldFactsOfThisMac()).itsKeepFree), DeepFieldText(aField->itsName)]];
	else
	if ([aRun stopped])
	{
		if ([aRun forMemory])
			[itsMemoryStops addObject:theKey];	//	(it starts again when the shortage ends)
		[self setStatusText:([aRun stopStatus] != nil ? [aRun stopStatus] : @"Stopped.")];
		if ( ! [aRun forMemory] && itsShown == 0 )
			[self startAfter:DEEP_FIELD_AHEAD_DELAY];	//	(after the window's own preparation, it starts again when that ends)
	}
	else
	{
		itsFailures[theKey] = anError;
		[self setStatusText:[NSString stringWithFormat:@"%@ couldn't be prepared:  %@", DeepFieldText(aField->itsName), anError]];
		[self startAfter:1.0];	//	the next field
	}
}

- (void)giveWayToField:(const DeepFieldInfo *)aField
{
	//	The Deep Field window prepares aField itself:  a preparation ahead of time of another field stops,
	//	and none starts until the window's ends.  (If it's aField's, it goes on, and the window waits for it.)
	itsShown++;
	[itsTimer invalidate];
	itsTimer = nil;
	if (itsRun != nil && (aField == NULL || ! [_preparingKey isEqualToString:@(aField->itsKey)]))
	{
		[itsRun setStopStatus:@"Waiting:  the Deep Field window is preparing a field."];
		[itsRun setStopped:true];
	}
}

- (void)shownPreparationEnded
{
	if (itsShown > 0)
		itsShown--;
	if (itsShown == 0)
		[self startAfter:5.0];
}

- (void)stop
{
	[itsTimer invalidate];
	itsTimer = nil;
	if ([itsRun stopStatus] == nil)
		[itsRun setStopStatus:(DeepFieldSaveDiskSpace() ? kPreparerOffText : @"Stopped.")];
	[itsRun setStopped:true];
}

- (void)passNowWithDownloads
{
	itsDownloadsAskedFlag = false;
	[self passNow];
}

@end


//	Save disk space's limit on the prepared images

static NSString	*gShownFolder	= nil;	//	the prepared images shown last (on the main thread)

@implementation DeepFieldLibrary (SavedDiskSpace)

- (void)notePreparedImagesShown:(DeepFieldPyramid *)aPyramid
{
	//	The date of the record is when its field was last shown.
	if (aPyramid == nil || ! [aPyramid isPrepared])
		return;
	[[NSFileManager defaultManager] setAttributes:@{NSFileModificationDate: [NSDate date]}
									 ofItemAtPath:[[aPyramid folder] stringByAppendingPathComponent:@"prepared.plist"] error:NULL];
	gShownFolder = [[aPyramid folder] copy];
}

- (unsigned long long)trimPreparedImagesTo:(double)aBytes keeping:(NSString *)aFolder
{
	NSFileManager			*theManager	= [NSFileManager defaultManager];
	NSString				*theCache	= [self cacheFolder],
							*thePath,
							*theRemoved;
	NSMutableArray<NSDictionary *>	*theFolders	= [NSMutableArray array];
	NSDictionary			*theAttributes;
	NSDirectoryEnumerator	*theEnumerator;
	unsigned long long		theSize,
							theTotal	= 0,
							theRemovedBytes	= 0;

	if ([theCache length] == 0)
		return 0;
	for (NSString *theName in [theManager contentsOfDirectoryAtPath:theCache error:NULL])
	{
		thePath = [theCache stringByAppendingPathComponent:theName];
		if ([theName hasPrefix:@"Removed-"])
		{
			//	left by an earlier trim that the program's quitting interrupted
			dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ [[NSFileManager defaultManager] removeItemAtPath:thePath error:NULL]; });
			continue;
		}
		theAttributes = [theManager attributesOfItemAtPath:[thePath stringByAppendingPathComponent:@"prepared.plist"] error:NULL];
		if (theAttributes == nil)
			continue;	//	not prepared, or being prepared:  left alone
		theSize			= 0;
		theEnumerator	= [theManager enumeratorAtPath:thePath];
		while ([theEnumerator nextObject] != nil)
			theSize += [[theEnumerator fileAttributes] fileSize];
		theTotal += theSize;
		if ( ! [thePath isEqualToString:aFolder] && ! [thePath isEqualToString:gShownFolder] )
			[theFolders addObject:@{@"Path": thePath, @"Bytes": @(theSize),
									@"Date": ([theAttributes fileModificationDate] != nil ? [theAttributes fileModificationDate] : [NSDate distantPast])}];
	}
	[theFolders sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"Date"] compare:b[@"Date"]]; }];
	for (NSDictionary *theFolder in theFolders)
	{
		if ((double) theTotal <= aBytes)
			break;
		//	renamed at once, so that no pyramid finds it prepared, and removed on another thread
		theRemoved = [theCache stringByAppendingPathComponent:[@"Removed-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];
		if ( ! [theManager moveItemAtPath:theFolder[@"Path"] toPath:theRemoved error:NULL] )
			continue;
		dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ [[NSFileManager defaultManager] removeItemAtPath:theRemoved error:NULL]; });
		theTotal		-= [theFolder[@"Bytes"] unsignedLongLongValue];
		theRemovedBytes	+= [theFolder[@"Bytes"] unsignedLongLongValue];
	}
	if (theRemovedBytes > 0)	//	(after the action under way:  the Deep Field window forgets the pyramids it made)
		dispatch_async(dispatch_get_main_queue(),
			^{ [[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldLibraryChangedNotification object:self]; });
	return theRemovedBytes;
}

@end


//	The program's releases on GitHub as a source of the four large fields

NSString	*gDeepFieldReleasesURL	= @"https://api.github.com/repos/tommymiller81-netizen/curved-spaces-deep-tiling/releases?per_page=100";

NSURL *DeepFieldReleaseAssetURL(
	NSData		*aReleases,
	const char	*aFileName)
{
	//	The address of the file named aFileName in the newest release that has it (by its date of
	//	publication), from GitHub's list of the releases (drafts passed over).
	id			theReleases	= (aReleases != nil ? [NSJSONSerialization JSONObjectWithData:aReleases options:0 error:NULL] : nil),
				theAssets;
	NSString	*theName	= (aFileName != NULL ? @(aFileName) : nil),
				*theDate,
				*theBestDate	= nil;
	NSURL		*theURL,
				*theBest		= nil;

	if ( ! [theReleases isKindOfClass:[NSArray class]] || [theName length] == 0 )
		return nil;
	for (id theRelease in theReleases)
	{
		if ( ! [theRelease isKindOfClass:[NSDictionary class]] || [theRelease[@"draft"] isEqual:@YES] )
			continue;
		theDate		= ([theRelease[@"published_at"] isKindOfClass:[NSString class]] ? theRelease[@"published_at"] : @"");
		theAssets	= theRelease[@"assets"];
		if ( ! [theAssets isKindOfClass:[NSArray class]] )
			continue;
		for (id theAsset in theAssets)
		{
			if ( ! [theAsset isKindOfClass:[NSDictionary class]] || ! [theAsset[@"name"] isEqual:theName]
			 || ([theAsset[@"state"] isKindOfClass:[NSString class]] && ! [theAsset[@"state"] isEqualToString:@"uploaded"])
			 || ! [theAsset[@"browser_download_url"] isKindOfClass:[NSString class]] )
				continue;
			theURL = [NSURL URLWithString:theAsset[@"browser_download_url"]];
			if ( ! ([[[theURL scheme] lowercaseString] isEqualToString:@"https"] || [[[theURL scheme] lowercaseString] isEqualToString:@"http"]) )
				continue;
			if (theBest == nil || [theDate compare:theBestDate] == NSOrderedDescending)
			{
				theBest		= theURL;
				theBestDate	= theDate;
			}
		}
	}
	return theBest;
}

@implementation DeepFieldReleaseFinder
{
	NSData								*itsReleases;	//	GitHub's answer, kept while the program runs once it came
	bool								itsAskingFlag;
	NSMutableArray<void (^)(NSData *)>	*itsWaiting;
}

+ (DeepFieldReleaseFinder *)sharedFinder
{
	static DeepFieldReleaseFinder	*theFinder	= nil;
	static dispatch_once_t			theOnce;

	dispatch_once(&theOnce, ^{ theFinder = [[DeepFieldReleaseFinder alloc] init]; });
	return theFinder;
}

- (instancetype)init
{
	self = [super init];
	if (self != nil)
		itsWaiting = [NSMutableArray array];
	return self;
}

- (void)findField:(const DeepFieldInfo *)aField completion:(void (^)(NSURL *aURL))aCompletion
{
	const char	*theFile;

	if (aCompletion == NULL)
		return;
	if (aField == NULL || ! aField->itsOnGitHub || [gDeepFieldReleasesURL length] == 0)
	{
		aCompletion(nil);
		return;
	}
	theFile = aField->itsFile;	//	(the table's, which lasts)
	if (itsReleases != nil)
	{
		aCompletion(DeepFieldReleaseAssetURL(itsReleases, theFile));
		return;
	}
	[itsWaiting addObject:[^(NSData *aReleases) { aCompletion(DeepFieldReleaseAssetURL(aReleases, theFile)); } copy]];
	if ( ! itsAskingFlag )
		[self ask];
}

- (void)ask
{
	NSURL				*theURL		= [NSURL URLWithString:gDeepFieldReleasesURL];
	NSMutableURLRequest	*theRequest;
	__weak DeepFieldReleaseFinder	*theFinder	= self;
	void				(^theDone)(NSData *, NSInteger, NSString *) =
	^(NSData *aData, NSInteger aStatus, NSString *anError)
	{
		dispatch_async(dispatch_get_main_queue(), ^{ [theFinder answered:(anError == nil && aStatus == 200 ? aData : nil)]; });
	};

	itsAskingFlag = true;
	if (theURL == nil)
	{
		theDone(nil, 0, @"No address.");
		return;
	}
	if (_loader != nil)
	{
		_loader(theURL, theDone);
		return;
	}
	theRequest = [NSMutableURLRequest requestWithURL:theURL cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:20.0];
	[theRequest setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
	[[[NSURLSession sharedSession] dataTaskWithRequest:theRequest
		completionHandler:^(NSData *aData, NSURLResponse *aResponse, NSError *anError)
		{
			theDone(aData, [aResponse isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *) aResponse statusCode] : 0,
					anError != nil ? [anError localizedDescription] : nil);
		}] resume];
}

- (void)answered:(NSData *)aReleases
{
	NSArray<void (^)(NSData *)>	*theWaiting	= [itsWaiting copy];

	itsAskingFlag = false;
	[itsWaiting removeAllObjects];
	if (aReleases != nil && [[NSJSONSerialization JSONObjectWithData:aReleases options:0 error:NULL] isKindOfClass:[NSArray class]])
		itsReleases = aReleases;	//	(an answer that didn't come isn't kept:  the next field asks again)
	for (void (^theBlock)(NSData *) in theWaiting)
		theBlock(itsReleases);
}

- (void)forget
{
	itsReleases = nil;
}

@end


//	The Deep Tiling panel while the Deep Field window is in front

DeepFieldPanelChoice DeepFieldPanelChoiceSetting(void)
{
	NSString	*theChoice	= [[NSUserDefaults standardUserDefaults] stringForKey:kPrefPanelWithField];

	return ([theChoice isEqualToString:@"behind"] ? DeepFieldPanelGoesBehind :
			[theChoice isEqualToString:@"stay"]   ? DeepFieldPanelStays : DeepFieldPanelHides);
}

void DeepFieldSetPanelChoice(
	DeepFieldPanelChoice	aChoice)
{
	[[NSUserDefaults standardUserDefaults] setObject:(aChoice == DeepFieldPanelGoesBehind ? @"behind" :
													  aChoice == DeepFieldPanelStays ? @"stay" : @"hide")
											  forKey:kPrefPanelWithField];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldPanelChoiceChangedNotification object:nil];
}

@implementation DeepFieldPanelMinder
{
	__weak NSPanel	*itsPanel;
	__weak NSWindow	*itsMainWindow;
	bool			itsWasFloatingFlag;		//	the panel floated before it went behind the Deep Field window
}

- (instancetype)initWithPanel:(NSPanel *)aPanel mainWindow:(NSWindow *)aMainWindow
{
	self = [super init];
	if (self != nil)
	{
		itsPanel		= aPanel;
		itsMainWindow	= aMainWindow;
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(windowBecameKey:)
													 name:NSWindowDidBecomeKeyNotification object:nil];
		for (NSNotificationName theName in @[NSWindowWillCloseNotification, NSWindowDidMiniaturizeNotification])
			[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(windowGoes:) name:theName object:nil];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(choiceChanged:)
													 name:DeepFieldPanelChoiceChangedNotification object:nil];
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)windowBecameKey:(NSNotification *)aNotification
{
	NSWindow	*theWindow	= [aNotification object];

	if (theWindow == nil)
		return;
	if (theWindow == _fieldWindow)
		[self fieldWindowBecameKey];
	else
	if (theWindow == itsMainWindow)
		[self mainWindowBecameKey];
}

- (void)windowGoes:(NSNotification *)aNotification
{
	//	Added January 2027 (version 6.3.18):  the Deep Field window closes, or has gone into the Dock.  If it was in front,
	//	the Mac brings the main window forward, past Saved Views or any other window of the program that waited behind it
	//	(those are panels, which an application can't have as its main window), and the panel comes back with that, as before.
	//	But if such a window was in front of it, that stays in front, and the panel stayed away until the main window was.
	NSWindow	*theField	= _fieldWindow;

	if (theField != nil && [aNotification object] == theField)
		[self performSelector:@selector(fieldWindowHasGone) withObject:nil afterDelay:0.0 inModes:@[NSRunLoopCommonModes]];
}

- (void)fieldWindowHasGone
{
	NSWindow	*theField	= _fieldWindow,
				*theMain	= itsMainWindow;

	if ([theField isVisible] && ! [theField isMiniaturized])	//	it's there again already
		return;
	if ([theMain isVisible] || [theMain isMiniaturized])	//	(not when the main window closes, and the panel with it)
		[self mainWindowBecameKey];
}

- (void)fieldWindowBecameKey
{
	NSPanel		*thePanel	= itsPanel;
	NSWindow	*theField	= _fieldWindow;

	if (thePanel == nil || _panelSteppedAside || ! [thePanel isVisible])
		return;
	switch (DeepFieldPanelChoiceSetting())
	{
		case DeepFieldPanelHides:
			[thePanel orderOut:nil];
			_panelSteppedAside = true;
			break;
		case DeepFieldPanelGoesBehind:
			itsWasFloatingFlag = [thePanel isFloatingPanel];
			[thePanel setFloatingPanel:NO];
			if (theField != nil)
				[thePanel orderWindow:NSWindowBelow relativeTo:[theField windowNumber]];
			_panelSteppedAside = true;
			break;
		case DeepFieldPanelStays:
			break;
	}
}

- (void)mainWindowBecameKey
{
	NSPanel	*thePanel	= itsPanel;

	if ( ! _panelSteppedAside )
		return;
	_panelSteppedAside = false;
	if (itsWasFloatingFlag)
	{
		[thePanel setFloatingPanel:YES];
		itsWasFloatingFlag = false;
	}
	[thePanel orderFront:nil];	//	(shown, not made key:  the keys stay with the main window)
}

- (void)panelToggledByUser
{
	//	The panel is the user's to show or hide now:  it doesn't come back by itself, and floats as before.
	if (itsWasFloatingFlag)
	{
		[itsPanel setFloatingPanel:YES];
		itsWasFloatingFlag = false;
	}
	_panelSteppedAside = false;
}

- (void)choiceChanged:(NSNotification *)aNotification
{
	NSWindow	*theField	= _fieldWindow;

	[self mainWindowBecameKey];		//	the panel back as it was, then aside as now chosen
	if (theField != nil && [theField isKeyWindow])
		[self fieldWindowBecameKey];
}

+ (void)addItemsToMenu:(NSMenu *)aMenu
{
	NSArray<NSArray *>	*theChoices	=
	@[
		@[@(DeepFieldPanelHides),		@"Hide the Deep Tiling Panel",
			@"Hides the panel and the maps while the Deep Field window is in front. They come back when you click the main window or close the Deep Field window."],
		@[@(DeepFieldPanelGoesBehind),	@"Put the Deep Tiling Panel Behind It",
			@"Puts the panel and the maps behind the Deep Field window while that is in front. They come to the front again when you click the main window or close the Deep Field window."],
		@[@(DeepFieldPanelStays),		@"Keep the Deep Tiling Panel in Front",
			@"Keeps the panel and the maps in front of every window of the program. Use it to change settings while you look at a field."]
	];
	NSMenuItem	*theItem;

	for (NSArray *theChoice in theChoices)
	{
		theItem = [[NSMenuItem alloc] initWithTitle:theChoice[1] action:@selector(choosePanelChoice:) keyEquivalent:@""];
		[theItem setTarget:(id)[DeepFieldPanelMinder class]];
		[theItem setTag:[theChoice[0] integerValue]];
		[theItem setExplanation:theChoice[2]];
		[aMenu addItem:theItem];
	}
}

+ (void)choosePanelChoice:(NSMenuItem *)sender
{
	DeepFieldSetPanelChoice((DeepFieldPanelChoice) [sender tag]);
}

+ (BOOL)validateMenuItem:(NSMenuItem *)anItem
{
	if ([anItem action] == @selector(choosePanelChoice:))
		[anItem setState:([anItem tag] == (NSInteger) DeepFieldPanelChoiceSetting() ? NSControlStateValueOn : NSControlStateValueOff)];
	return YES;
}

@end


#pragma mark - the Downloads window

//	Since version 6.3.11 a window like the program's others, in larger type, with Get Everything Ready and
//	the two switches at its top (up to version 6.3.10, a small utility panel that floated over the program's
//	other windows).  Since version 6.3.18 in the plain round look:  these are its own measures, which show in the
//	size that the user chose for buttons and letters, 125 percent at first.
#define DL_WIDTH			760.0	//	(820 up to version 6.3.17, in letters of 14 and 15 points)
#define DL_MARGIN			20.0
#define DL_GAP				12.0	//	between the window's parts
#define DL_TEXT_SIZE		LOOK_TEXT_SIZE		//	the window's text and buttons,
#define DL_HEADING_SIZE		LOOK_HEADING_SIZE	//		its headings and the fields' names
#define DL_BUTTON_WIDTH		108.0	//	a button, at least
#define DL_ROW_HEIGHT		72.0	//	a field's row
#define DL_BAR_WIDTH		132.0	//	how far a download has come
#define DL_SCREEN_MARGIN	40.0	//	left free on the screen, with the window's title
#define DL_MIN_ROWS			3		//	the fields' rows shown at once, at least, however small the screen;  the others scroll into view
#define DL_KEEP_FREE		1e9		//	bytes that a download that you ask for must leave free on the disk
#define DL_SPEED_BYTES		16000000	//	the speed test's download:  at most 16 MB,
#define DL_SPEED_SECONDS	10.0		//		for at most 10 seconds

@interface DeepFieldFlippedView : NSView	//	(laid out from the top)
@end
@implementation DeepFieldFlippedView
- (BOOL)isFlipped
{
	return YES;
}
@end

static NSTextField *DLText(NSString *aText, CGFloat aSize, bool aBoldFlag, bool aSecondaryFlag)
{
	NSTextField	*theLabel	= LookLabel((aText != nil ? aText : @""), aSize, (aSecondaryFlag ? LookQuietText : LookText), true);

	if (aBoldFlag)
		[theLabel setFont:[NSFont systemFontOfSize:aSize weight:NSFontWeightSemibold]];
	return theLabel;
}

static CGFloat DLPlace(NSView *aView, NSTextField *aLabel, CGFloat x, CGFloat y, CGFloat aWidth, NSUInteger aMaxLines)
{
	//	Puts the label at (x, y) from the top of aView, aWidth wide, its text wrapped on at most aMaxLines lines
	//	(0 for any number, else the last one cut short, and then its explanation is the whole text);  returns its height.
	CGFloat	h,
			theLine;

	[aLabel setPreferredMaxLayoutWidth:aWidth];
	h = ceil([[aLabel cell] cellSizeForBounds:NSMakeRect(0.0, 0.0, aWidth, 10000.0)].height);
	if (aMaxLines > 0)
	{
		theLine = ceil([[[NSLayoutManager alloc] init] defaultLineHeightForFont:[aLabel font]]);
		if (h > aMaxLines * theLine + 2.0)
		{
			[aLabel setMaximumNumberOfLines:(NSInteger) aMaxLines];
			[[aLabel cell] setTruncatesLastVisibleLine:YES];
			[aLabel setExplanation:[aLabel stringValue]];	//	version 6.3.15 (a tool tip, up to version 6.3.14)
			h = aMaxLines * theLine + 2.0;
		}
	}
	[aLabel setFrame:NSMakeRect(x, y, aWidth, h)];
	[aView addSubview:aLabel];
	return h;
}

static bool FieldComesByDownload(const DeepFieldInfo *aField)	//	from its address, by this program
{
	return aField->itsSource != DeepFieldManual && aField->itsSource != DeepFieldOpened && aField->itsURL[0] != 0;
}

static NSString *FieldButtonExplanation(NSString *aTitle)
{
	//	Since version 6.3.15:  what a field's button does, by its name, in this window's rows and on the card
	//	that the Deep Field window shows for a field that isn't on this Mac.
	NSDictionary<NSString *, NSString *>	*theTexts	=
	@{
		@"Download"			: @"Downloads this field's file, checks it and keeps it on this Mac. Use it to look at the field in the Deep Field window.",
		@"Resume"			: @"Goes on with this field's download from where it stopped. What has come so far isn't downloaded again.",
		@"Try Again"		: @"Tries this field's download once more. A website that refused the file now may give it later.",
		@"Cancel"			: @"Stops this field's download and removes what has come of it. You can start it again at any time.",
		@"Remove"			: @"Deletes this field's downloaded file from this Mac to free disk space. You can download it again at any time.",
		@"Add File\u2026"	: @"Adds this field from a file on this Mac, which is checked and copied. Use it when you have the file already, from a web browser or another Mac.",
		@"Open Page"		: @"Shows the field's page in your web browser. Download the file there, then add it here with Add File."
	};

	return theTexts[aTitle];
}

static unsigned int CountPreparedFields(unsigned int *aPresent)
{
	//	Of the program's fields on this Mac (*aPresent), how many have their images prepared.
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSString			*thePath;
	unsigned int		i,
						thePrepared	= 0;

	*aPresent = 0;
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
	{
		thePath = [theLibrary pathForField:&gDeepFields[i]];
		if (thePath == nil)
			continue;
		(*aPresent)++;
		if ([[[DeepFieldPyramid alloc] initWithField:&gDeepFields[i] imagePath:thePath cacheFolder:[theLibrary cacheFolder]] isPrepared])
			thePrepared++;
	}
	return thePrepared;
}

@implementation DeepFieldDownloadsController
{
	NSMutableDictionary<NSString *, DeepFieldFetch *>	*itsDownloaders;	//	by key (each a fetch since version 6.3.11)
	NSMutableDictionary<NSString *, NSNumber *>			*itsProgress;		//	by key, the fraction
	NSMutableDictionary<NSString *, NSString *>			*itsMessages;		//	by key, the last result
	NSMutableSet<NSString *>							*itsRefused;		//	since version 6.3.11:  every source refused the field's last download
	NSScrollView				*itsScroll;			//	the fields' rows (since December 2026), or the whole window on a small screen
	double						itsScrolledDown;	//	how far, in points, kept from one refresh to the next
	bool						itsWholeFlag;		//	since version 6.3.15:  the whole window scrolls
	NSSize						itsScreenRoom;		//	since version 6.3.18:  of the screen that it was laid out for
	NSMutableArray<NSString *>	*itsQueue;			//	the fields of a set still to download, by key, in order
	NSString					*itsSetName,		//	the set being downloaded, nil when none
								*itsSetKey,			//	its field being downloaded
								*itsSetMessage;		//	how the last set's download ended, or why it didn't start
	double						itsSetKeepFree;		//	since version 6.3.11:  what each of the set's downloads leaves free on the disk,
	bool						itsEverythingFlag;	//		and whether it's every field's, ahead of time:  a field that doesn't
	NSMutableArray<NSString *>	*itsPassedOver;		//		come is passed over (these), and the others come
	bool						itsOwnDownloadFlag;	//	since version 6.3.15:  the set waits for a field that its own row's Download brings,
													//		which goes on when the set is cancelled
	NSInteger					itsSetBefore;		//	since version 6.3.15:  the set that Get Everything Ready found being downloaded, -1 when
													//		none:  it goes on when Get Everything Ready is turned off
	DeepFieldSpeedTest			*itsSpeedTest;
	NSString					*itsSpeedMessage;
	double						itsPreparedBytes;	//	the prepared images' size, as last measured (since version 6.3.11),
	NSDate						*itsPreparedDate;	//		when (nil:  to be measured again)
	NSString					*itsPreparingKey;	//	the preparer's field as last seen
}

+ (DeepFieldDownloadsController *)sharedController
{
	static DeepFieldDownloadsController	*theController	= nil;
	static dispatch_once_t				theOnce;

	dispatch_once(&theOnce, ^{ theController = [[DeepFieldDownloadsController alloc] init]; });
	return theController;
}

- (instancetype)init
{
	self = [super init];
	if (self != nil)
	{
		itsDownloaders	= [NSMutableDictionary dictionary];
		itsProgress		= [NSMutableDictionary dictionary];
		itsMessages		= [NSMutableDictionary dictionary];
		itsRefused		= [NSMutableSet set];
		itsQueue		= [NSMutableArray array];
		itsPassedOver	= [NSMutableArray array];
		itsSetBefore	= -1;
		itsSetKeepFree	= DL_KEEP_FREE;
		//	Since version 6.3.11 a window like the program's others, which doesn't float over them (a panel
		//	still, for the tests, which ask for -panel).
		_panel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0.0, 0.0, DL_WIDTH, 400.0)
							styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable)
							backing:NSBackingStoreBuffered defer:YES];
		[_panel setFloatingPanel:NO];
		[_panel setBecomesKeyOnlyIfNeeded:NO];
		[_panel setTitle:@"Deep Field Downloads"];
		[_panel setReleasedWhenClosed:NO];
		[_panel setHidesOnDeactivate:NO];
		//	Since version 6.3.9:  it comes to the desktop (Space) shown now when it's asked for, and may
		//	show over a main window that fills the screen.
		[_panel setCollectionBehavior:(NSWindowCollectionBehaviorMoveToActiveSpace | NSWindowCollectionBehaviorFullScreenAuxiliary)];
		[_panel setDelegate:self];
		SetPlainLook(_panel);	//	since version 6.3.18
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(lookFactorChanged:)
													 name:LookFactorDidChangeNotification object:nil];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(screenChanged:)
													 name:NSApplicationDidChangeScreenParametersNotification object:nil];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(screenChanged:)
													 name:WindowCameToOtherScreenNotification object:_panel];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(libraryChanged:)
													 name:DeepFieldLibraryChangedNotification object:nil];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(preparerChanged:)
													 name:DeepFieldPreparerChangedNotification object:nil];
	}
	return self;
}

- (void)showWindow
{
	[self refresh];
	if ( ! [_panel isVisible] || ! DeepFieldWindowIsReachable(_panel) )	//	since version 6.3.9:  or off the screens
	{
		PutInTheClear(_panel);		//	since version 6.3.18 beside the panels, not under them
		FitWindowOnScreen(_panel);	//	since version 6.3.15
	}
	[_panel makeKeyAndOrderFront:nil];
}

- (bool)isInSight	//	since version 6.3.15
{
	return WindowIsInSight(_panel);
}

- (void)showOrCloseWindow	//	since version 6.3.15:  the command and the Deep Field window's button turn the window on and off
{
	if ([self isInSight])
		[_panel close];
	else
		[self showWindow];
}

- (void)libraryChanged:(NSNotification *)aNotification
{
	itsPreparedDate = nil;
	[self refreshSoon];
}

- (void)preparerChanged:(NSNotification *)aNotification
{
	NSString	*theKey	= [[DeepFieldPreparer sharedPreparer] preparingKey];

	if ( ! (theKey == itsPreparingKey || [theKey isEqualToString:itsPreparingKey]) )
	{
		itsPreparingKey	= theKey;
		itsPreparedDate	= nil;	//	a preparation began or ended
	}
	[self refreshSoon];
}

- (void)refreshSoon
{
	//	Since version 6.3.11:  the window is made again once the action or notification under way is over,
	//	and only while it shows.
	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(refreshIfShown) object:nil];
	[self performSelector:@selector(refreshIfShown) withObject:nil afterDelay:0.0];
}

- (void)refreshIfShown
{
	if ([_panel isVisible])
		[self refresh];
}

- (NSArray<NSValue *> *)fieldsListed
{
	//	The fields that come by download or from a file, and any bundled field this copy lacks.
	NSMutableArray<NSValue *>	*theFields	= [NSMutableArray array];
	NSString					*theBundle	= [[DeepFieldLibrary sharedLibrary] bundleFolder];
	unsigned int				i;

	for (i = 0; i < NUM_DEEP_FIELDS; i++)
		if (gDeepFields[i].itsSource != DeepFieldBundled
		 || ! [[NSFileManager defaultManager] fileExistsAtPath:[theBundle stringByAppendingPathComponent:@(gDeepFields[i].itsFile)]])
			[theFields addObject:[NSValue valueWithPointer:&gDeepFields[i]]];
	return theFields;
}

- (double)bytesLeftOfField:(const DeepFieldInfo *)aField
{
	//	What a download of the field would still bring:  its file, less a part it would go on from (since
	//	version 6.3.11, from whichever source it came).
	return fmax(1e6 * aField->itsMegabytes
			- (double) [DeepFieldDownloader keptPartOfField:aField inFolder:[[DeepFieldLibrary sharedLibrary] downloadFolder] sourceURL:NULL],
			0.0);
}

- (NSString *)timeText:(double)aBytes
{
	double	theSpeed	= [DeepFieldDownloader measuredSpeed:NULL];

	return (theSpeed > 0.0 ? DeepFieldDurationText(aBytes / theSpeed) : nil);
}

- (NSString *)textOfSet:(const DeepFieldSet *)aSet toDownload:(NSMutableArray<NSString *> *)aKeys bytes:(double *)aBytes
{
	//	What the set holds and what of it is here, and in aKeys and *aBytes the fields that the program
	//	can download and the bytes they would bring.
	DeepFieldLibrary	*theLibrary		= [DeepFieldLibrary sharedLibrary];
	NSArray<NSValue *>	*theFields		= DeepFieldSetFields(aSet);
	NSMutableString		*theText;
	NSString			*theTime;
	unsigned int		theByHand		= 0;
	double				theTotal		= 0.0,
						theHandBytes	= 0.0;
	const DeepFieldInfo	*f;

	*aBytes = 0.0;
	for (NSValue *theValue in theFields)
	{
		f = (const DeepFieldInfo *) [theValue pointerValue];
		theTotal += 1e6 * f->itsMegabytes;
		if ([theLibrary pathForField:f] != nil)
			continue;
		if (FieldComesByDownload(f))
		{
			[aKeys addObject:@(f->itsKey)];
			*aBytes += [self bytesLeftOfField:f];
		}
		else
		{
			theByHand++;
			theHandBytes += 1e6 * f->itsMegabytes;
		}
	}
	theText = [NSMutableString stringWithFormat:@"%lu fields, %@:  ", (unsigned long) [theFields count], DeepFieldBytesText(theTotal)];
	if ([aKeys count] == 0 && theByHand == 0)
		[theText appendString:@"all here."];
	else
	{
		if ([aKeys count] > 0)
		{
			theTime = [self timeText:*aBytes];
			[theText appendFormat:@"%lu to download, %@%@", (unsigned long) [aKeys count], DeepFieldBytesText(*aBytes),
								theTime != nil ? [@", " stringByAppendingString:theTime] : @""];
		}
		if (theByHand > 0)	//	(none since version 6.3.11, when the program downloads ESA's two fields too)
			[theText appendFormat:@"%@%u to add from a file (%@)", [aKeys count] > 0 ? @";  " : @"",
								theByHand, DeepFieldBytesText(theHandBytes)];
		[theText appendString:@"."];
	}
	return theText;
}

- (NSString *)spaceProblemForBytes:(double)aBytes keepingFree:(double)aKeepFree
{
	//	Why a download of aBytes shouldn't start, or nil.
	double	theFree	= DeepFieldFreeBytes([[DeepFieldLibrary sharedLibrary] downloadFolder]);

	if (isfinite(theFree) && aBytes + aKeepFree > theFree)
		return [NSString stringWithFormat:@"it needs %@, and the disk has %@ free, of which %@ is to be left free.",
					DeepFieldBytesText(aBytes), DeepFieldBytesText(theFree), DeepFieldBytesText(aKeepFree)];
	return nil;
}

- (void)lookFactorChanged:(NSNotification *)aNotification	//	since version 6.3.18
{
	[self refreshIfShown];
}

- (void)screenChanged:(NSNotification *)aNotification	//	since version 6.3.18:  another screen, or other room on the same one
{
	if ([_panel screen] != nil && ! NSEqualSizes([[_panel screen] visibleFrame].size, itsScreenRoom))
		[self refreshIfShown];
}

- (CurvedSpacesButton *)button:(NSString *)aTitle action:(SEL)anAction key:(NSString *)aKey
{
	CurvedSpacesButton	*theButton	= [CurvedSpacesButton buttonWithTitle:aTitle target:self action:anAction];

	[theButton setFrameSize:NSMakeSize(fmax(ceil([[theButton cell] cellSize].width), DL_BUTTON_WIDTH), LOOK_PILL_HEIGHT)];
	if (aKey != nil)
		[theButton setIdentifier:aKey];
	return theButton;
}

- (NSString *)everythingText:(bool *)aReadyFlag
{
	//	What Get Everything Ready would do, or what it does, or that everything is ready.
	NSMutableArray<NSString *>	*theKeys	= [NSMutableArray array];
	unsigned int				thePresent,
								thePrepared	= CountPreparedFields(&thePresent);
	double						theBytes;
	NSString					*theTime;

	(void) [self textOfSet:&gDeepFieldSets[NUM_DEEP_FIELD_SETS - 1] toDownload:theKeys bytes:&theBytes];
	*aReadyFlag = ([theKeys count] == 0 && thePresent == NUM_DEEP_FIELDS && thePrepared == thePresent
				&& ! DeepFieldSaveDownloads() && ! DeepFieldSaveDiskSpace());
	if (*aReadyFlag)
		return [NSString stringWithFormat:@"Everything is ready:  all %u fields are on this Mac, and their images are "
					@"prepared, so each field shows the moment you choose it.", NUM_DEEP_FIELDS];
	if (itsEverythingFlag)
		return @"Getting everything ready:  the fields not on this Mac are downloading, one after another (see \u201CAll\u201D "
				@"below), and each field's image is prepared once it's here.";
	if ([self everythingIsOn])	//	since version 6.3.15
		return ([[DeepFieldPreparer sharedPreparer] preparingKey] != nil ?
			[NSString stringWithFormat:@"Getting everything ready:  the fields' images are being prepared, one after another "
				@"(%u of the %u on this Mac are).", thePrepared, thePresent] :
			@"Get Everything Ready is on, and nothing is under way now.  The lines below say what isn't ready, and why.");
	theTime = ([theKeys count] > 0 ? [self timeText:theBytes] : nil);
	return [NSString stringWithFormat:@"%@prepares the image of every field ahead of time (%u of the %u on this Mac are "
				@"prepared), so that each field shows the moment you choose it.  It turns both switches below off.",
				([theKeys count] > 0 ?
					[NSString stringWithFormat:@"Downloads the %lu fields that aren't on this Mac (%@%@) and ",
						(unsigned long) [theKeys count], DeepFieldBytesText(theBytes), theTime != nil ? [@", " stringByAppendingString:theTime] : @""] :
					@"Every field is on this Mac.  It "),
				thePrepared, thePresent];
}

- (CGFloat)addSwitch:(NSString *)aTitle key:(NSString *)aKey on:(bool)anOnFlag text:(NSString *)aText
		 explanation:(NSString *)anExplanation tag:(NSInteger)aTag to:(NSView *)aView top:(CGFloat)y
{
	//	A switch with its title, "(chosen for this Mac)" until you set it, and what it does below;  returns its height.
	CurvedSpacesButton	*theBox		= [CurvedSpacesButton checkboxWithTitle:aTitle target:self action:@selector(switchChanged:)];
	NSTextField			*theNote;
	CGFloat				h;
	const CGFloat		theIndent	= 1.0 + LOOK_MARK_SIZE + LOOK_MARK_GAP - 2.0;	//	the text below begins where the box's name does

	[theBox setFont:[NSFont systemFontOfSize:DL_HEADING_SIZE weight:NSFontWeightSemibold]];
	[theBox setState:(anOnFlag ? NSControlStateValueOn : NSControlStateValueOff)];
	[theBox setTag:aTag];
	[theBox setExplanation:anExplanation];
	[theBox setFrame:NSMakeRect(DL_MARGIN, y, ceil([[theBox cell] cellSize].width), LOOK_LINE_HEIGHT)];
	[aView addSubview:theBox];
	if (DeepFieldSwitchIsChosenForMac(aKey))
	{
		theNote = DLText(@"(chosen for this Mac)", DL_TEXT_SIZE, false, true);
		[theNote setExplanation:@"The program chose this from the space free on this Mac's disk. Click the switch to choose for yourself."];
		(void) DLPlace(aView, theNote, NSMaxX([theBox frame]) + 8.0, y + 0.5 * (NSHeight([theBox frame]) - 18.0), 260.0, 1);
	}
	h = NSHeight([theBox frame]) + 2.0;
	h += DLPlace(aView, DLText(aText, DL_TEXT_SIZE, false, true), DL_MARGIN + theIndent, y + h, DL_WIDTH - 2.0 * DL_MARGIN - theIndent, 0);
	return h;
}

- (NSScrollView *)scrollViewWithFrame:(NSRect)aFrame document:(NSView *)aDocument scroller:(bool)aScrollerFlag
{
	//	Scrolls the fields' rows, or since version 6.3.15 the whole window, as far down as before the refresh.
	NSScrollView	*theScroll	= [[NSScrollView alloc] initWithFrame:aFrame];

	[theScroll setHasVerticalScroller:aScrollerFlag];
	[theScroll setHorizontalScrollElasticity:NSScrollElasticityNone];
	[theScroll setDrawsBackground:NO];
	[theScroll setBorderType:NSNoBorder];
	ScrollByWholePixels(theScroll);	//	version 6.3.18
	//	A scroll bar that always shows lies over the margin at the right, so nothing scrolls sideways.
	[aDocument setFrameSize:NSMakeSize(fmin(NSWidth([aDocument frame]), [theScroll contentSize].width), NSHeight([aDocument frame]))];
	[theScroll setDocumentView:aDocument];
	[[theScroll contentView] scrollToPoint:NSMakePoint(0.0, fmax(fmin(itsScrolledDown, NSHeight([aDocument frame]) - NSHeight(aFrame)), 0.0))];
	[theScroll reflectScrolledClipView:[theScroll contentView]];
	return theScroll;
}

- (void)refresh
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSArray<NSValue *>	*theFields	= [self fieldsListed];
	DeepFieldMacFacts	theFacts	= DeepFieldFactsOfThisMac();
	DeepFieldMacLimits	theLimits	= DeepFieldLimitsForMac(theFacts);
	DeepFieldFlippedView	*theContent,
						*theDocument,
						*theFooter;
	NSScrollView		*theScroll	= nil;
	NSTextField			*theLabel;
	NSButton			*theButton,
						*theSecond,
						*theThird;
	CurvedSpacesProgressBar	*theBar;
	NSString			*theStatus,
						*theKey,
						*theTime,
						*theText;
	NSDate				*theSpeedDate;
	NSMutableArray<NSString *>	*theKeys;
	NSMutableArray<NSButton *>	*theButtons;
	const DeepFieldInfo	*f;
	CGFloat				w			= DL_WIDTH - 2.0 * DL_MARGIN,
						y,
						h,
						x,
						theScreenHeight,
						theRowsHeight,
						theShownHeight,
						theFooterHeight,
						theFactor;
	double				theFree,
						theSpeed,
						theBytes;
	unsigned int		i;
	int64_t				thePart;
	bool				theHereFlag,
						theDownloadingFlag,
						theReadyFlag,
						theOnFlag,
						thePageFlag,
						theWholeFlag;
	NSSize				theSize;
	NSRect				theFrame,
						theNewFrame,
						theRoom;
	NSScreen			*theScreen	= ([_panel screen] != nil ? [_panel screen] : [NSScreen mainScreen]);

	[NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(refreshIfShown) object:nil];

	//	how far the fields' rows were scrolled down
	if (itsScroll != nil)
		itsScrolledDown = NSMinY([[itsScroll contentView] bounds]);
	theContent = [[DeepFieldFlippedView alloc] initWithFrame:NSMakeRect(0.0, 0.0, DL_WIDTH, 2000.0)];
	y = DL_MARGIN;

	//	Since version 6.3.11:  Get Everything Ready, since version 6.3.15 an on/off button, ...
	theStatus	= [self everythingText:&theReadyFlag];
	theOnFlag	= [self everythingIsOn];
	theText		= ( ! theOnFlag ? @"Get Everything Ready" : theReadyFlag ? @"Stop Keeping Everything Ready" : @"Stop Getting Everything Ready");
	theButton	= [self button:theText action:@selector(everythingPressed:) key:nil];
	if (theOnFlag)
		SetOnOffButton(theButton, true, theText,
			@"Stops these downloads and turns the two switches below back to how they were. Use it when this takes too long or too much room.");
	else
	{
		SetOnOffButton(theButton, false, theText, nil);
		[theButton setExplanation:@"Downloads every field that isn't on this Mac and prepares every picture ahead of time. Use it so that each field shows the moment you choose it."
				   dimmedBecause:(theReadyFlag ? @"everything is ready" : nil)];
	}
	[theButton setFrameOrigin:NSMakePoint(DL_MARGIN, y)];
	[theContent addSubview:theButton];
	x = NSMaxX([theButton frame]) + 14.0;
	h = DLPlace(theContent, DLText(theStatus, DL_TEXT_SIZE, false, false), x, y + 2.0, DL_MARGIN + w - x, 0);
	y += fmax(NSHeight([theButton frame]), h + 2.0) + DL_GAP;

	//	... the two switches, ...
	//	(up to version 6.3.14 the first was named "Save downloads")
	y += [self addSwitch:@"Download only when I ask" key:kPrefSaveDownloads on:DeepFieldSaveDownloads()
				text:[NSString stringWithFormat:@"On:  a field is downloaded only when you ask for it.  Off:  every field that "
						@"isn't on this Mac is downloaded ahead of time, as far as that leaves %@ free on the disk.",
						DiskSizeText(theLimits.itsKeepFree)]
		 explanation:@"On, a field is downloaded only when you ask for it. Turn it off to have every field downloaded ahead of time."
				 tag:0 to:theContent top:y] + DL_GAP;
	y += [self addSwitch:@"Save disk space" key:kPrefSaveDiskSpace on:DeepFieldSaveDiskSpace()
				text:[NSString stringWithFormat:@"On:  a field's image is prepared when it's first shown, which takes a moment, and only "
						@"the prepared images of the fields shown last are kept, up to %@.  Off:  every field's image is prepared "
						@"ahead of time and kept.", DiskSizeText(theLimits.itsSavedPrepared)]
		 explanation:@"On, a field's picture is prepared when you first show it, and only the latest few are kept. Turn it off to have every picture ready and kept."
				 tag:1 to:theContent top:y] + DL_GAP;

	//	... this Mac's memory and disk, and the limits they give, ...
	y += DLPlace(theContent, DLText([NSString stringWithFormat:@"This Mac:  %@.  Work ahead of time leaves %@ free on the disk, "
						@"and prepares a field ahead of time if it needs at most %@ of memory.", DeepFieldMacText(theFacts),
						DiskSizeText(theLimits.itsKeepFree), MemorySizeText(theLimits.itsAheadMemory)], DL_TEXT_SIZE, false, false),
				 DL_MARGIN, y, w, 0) + 6.0;

	//	... and what the preparations ahead of time are doing
	theStatus = [[DeepFieldPreparer sharedPreparer] status];
	y += DLPlace(theContent, DLText([@"Ahead of time:  " stringByAppendingString:([theStatus length] > 0 ? theStatus : @"nothing yet.")],
						DL_TEXT_SIZE, false, false), DL_MARGIN, y, w, 3) + DL_GAP;
	[theContent addSubview:[[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(DL_MARGIN, y, w, 1.0)]];
	y += 1.0 + DL_GAP;

	//	the sets of fields (since December 2026), each with what it holds, what of it is here and
	//	the time to download the rest
	h = DLPlace(theContent, DLText(@"Sets of fields", DL_HEADING_SIZE, true, false), DL_MARGIN, y, 300.0, 1);
	theFree = DeepFieldFreeBytes([theLibrary downloadFolder]);
	theLabel = DLText((isfinite(theFree) ? [NSString stringWithFormat:@"Free on this disk:  %@", DeepFieldBytesText(theFree)] : @""),
						DL_TEXT_SIZE, false, true);
	[theLabel setAlignment:NSTextAlignmentRight];
	(void) DLPlace(theContent, theLabel, DL_MARGIN + w - 300.0, y + 1.0, 300.0, 1);
	y += h + 8.0;
	for (i = 0; i < NUM_DEEP_FIELD_SETS; i++)
	{
		theKeys		= [NSMutableArray array];
		theStatus	= [self textOfSet:&gDeepFieldSets[i] toDownload:theKeys bytes:&theBytes];
		theText		= [NSString stringWithFormat:@"This set holds %@. Its Download button brings those that aren't on this Mac, one after another.",
							DeepFieldText(gDeepFieldSets[i].itsDescription)];
		if (itsSetName != nil && [itsSetName isEqualToString:@(gDeepFieldSets[i].itsName)])
		{
			theButton = [self button:@"Cancel" action:@selector(cancelSet:) key:nil];
			[theButton setExplanation:@"Stops this set's downloads. The fields that have come stay on this Mac."];
		}
		else
		{
			theButton = [self button:@"Download" action:@selector(downloadSet:) key:nil];
			[theButton setExplanation:[NSString stringWithFormat:@"Downloads, one after another, the fields of this set that aren't on this Mac. "
										@"The set holds %@.", DeepFieldText(gDeepFieldSets[i].itsDescription)]
					   dimmedBecause:([theKeys count] == 0 ? @"they are all here" : itsSetName != nil ? @"another set is being downloaded" : nil)];
		}
		[theButton setTag:(NSInteger) i];
		[theButton setFrameOrigin:NSMakePoint(DL_MARGIN + w - NSWidth([theButton frame]), y)];
		[theContent addSubview:theButton];
		h = NSHeight([theButton frame]);
		theLabel = DLText(@(gDeepFieldSets[i].itsName), DL_TEXT_SIZE, true, false);
		[theLabel setExplanation:theText];
		(void) DLPlace(theContent, theLabel, DL_MARGIN, y + 0.5 * h - 9.0, 64.0, 1);
		theLabel = DLText(theStatus, DL_TEXT_SIZE, false, false);
		[theLabel setExplanation:theText];
		(void) DLPlace(theContent, theLabel, DL_MARGIN + 70.0, y + 0.5 * h - 9.0, w - 70.0 - NSWidth([theButton frame]) - 10.0, 1);
		y += h + 4.0;
	}

	//	the speed of the connection, and how the last set's download ended
	y += 4.0;
	theSpeed = [DeepFieldDownloader measuredSpeed:&theSpeedDate];
	theStatus = (itsSpeedTest != nil ? @"Speed:  measuring, with the first 16 MB of a field\u2026" :
				 itsSpeedMessage != nil ? [NSString stringWithFormat:@"Speed:  %@", itsSpeedMessage] :
				 theSpeed > 0.0 ? [NSString stringWithFormat:@"Speed:  %@ a second, measured %@.  Times are estimated from it.",
										DeepFieldBytesText(theSpeed),
										theSpeedDate != nil ? [NSDateFormatter localizedStringFromDate:theSpeedDate
																dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle] : @"before"] :
				 @"Speed:  not measured yet, so no times are given.");
	theButton = [self button:(itsSpeedTest != nil ? @"Stop" : @"Measure Speed") action:@selector(measureSpeed:) key:nil];
	[theButton setExplanation:(itsSpeedTest != nil ?
		@"Stops measuring. A speed measured before stays as it was." :
		@"Times a download from NASA, at most 16 MB in 10 seconds, of which nothing is kept. Use it to see about how long each field would take.")];
	[theButton setFrameOrigin:NSMakePoint(DL_MARGIN + w - NSWidth([theButton frame]), y)];
	[theContent addSubview:theButton];
	h = DLPlace(theContent, DLText(theStatus, DL_TEXT_SIZE, false, false), DL_MARGIN, y + 2.0, w - NSWidth([theButton frame]) - 10.0, 2);
	y += fmax(NSHeight([theButton frame]), h + 2.0) + 4.0;
	if (itsSetMessage != nil)
		y += DLPlace(theContent, DLText(itsSetMessage, DL_TEXT_SIZE, false, false), DL_MARGIN, y, w, 3) + 4.0;
	y += DL_GAP - 4.0;
	[theContent addSubview:[[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(DL_MARGIN, y, w, 1.0)]];
	y += 1.0;

	//	below the fields' rows:  where the fields are kept, and the prepared images
	//	(made before the rows, since the rows get the room that this leaves them)
	theFooter = [[DeepFieldFlippedView alloc] initWithFrame:NSMakeRect(0.0, 0.0, DL_WIDTH, 200.0)];
	[theFooter addSubview:[[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(DL_MARGIN, 0.0, w, 1.0)]];
	if (itsPreparedDate == nil || [itsPreparedDate timeIntervalSinceNow] < -10.0)
	{
		itsPreparedBytes	= (double) [theLibrary preparedBytes];
		itsPreparedDate		= [NSDate date];
	}
	theButton = [self button:@"Clear Prepared Images" action:@selector(clearPrepared:) key:nil];
	[theButton setExplanation:@"Deletes the prepared pictures to free disk space; the fields themselves stay. A picture is made again when its field is next shown, or ahead of time unless Save disk space is on."];
	[theButton setFrameOrigin:NSMakePoint(DL_MARGIN + w - NSWidth([theButton frame]), 1.0 + DL_GAP)];
	[theFooter addSubview:theButton];
	h = DLPlace(theFooter, DLText([NSString stringWithFormat:@"Downloaded and added fields are kept in %@.  Prepared images, "
						@"for display, take %@ in the caches folder.", [[theLibrary downloadFolder] stringByAbbreviatingWithTildeInPath],
						DeepFieldBytesText(itsPreparedBytes)], DL_TEXT_SIZE, false, true),
				DL_MARGIN, 1.0 + DL_GAP, w - NSWidth([theButton frame]) - 12.0, 0);
	theFooterHeight = 1.0 + DL_GAP + fmax(h, NSHeight([theButton frame])) + DL_MARGIN;

	//	the fields, one to a row, in a view that scrolls when the screen can't show every row
	//	(Since version 6.3.18 the window shows in the size that the user chose for buttons and letters, or the largest
	//	smaller one with which all but DL_MIN_ROWS of the rows has room.  The heights here are in its own measures.)
	itsScreenRoom	= (theScreen != nil ? [theScreen visibleFrame].size : NSZeroSize);
	theScreenHeight	= (_roomHeight > 0.0 ? _roomHeight : theScreen != nil ? NSHeight([theScreen visibleFrame]) : 900.0) - DL_SCREEN_MARGIN;
	theFactor		= LookFactorInSteps(DL_WIDTH, y + DL_MIN_ROWS * DL_ROW_HEIGHT + theFooterHeight,
						(theScreen != nil ? NSWidth([theScreen visibleFrame]) : 1440.0), theScreenHeight, ChosenLookFactor());
	theScreenHeight	= floor(theScreenHeight / theFactor);
	theRowsHeight	= DL_ROW_HEIGHT * [theFields count];
	theShownHeight	= DL_ROW_HEIGHT * fmin((double) [theFields count],
						fmax(floor((theScreenHeight - y - theFooterHeight) / DL_ROW_HEIGHT), (double) DL_MIN_ROWS));
	//	Since version 6.3.15:  on a screen without room even for that, the whole window scrolls.  (Up to
	//	version 6.3.14 its lowest rows and its last button were below the screen's edge there.)
	theWholeFlag	= (y + theShownHeight + theFooterHeight > theScreenHeight);
	if (theWholeFlag)
		theShownHeight = theRowsHeight;
	if (theWholeFlag != itsWholeFlag)
		itsScrolledDown = 0.0;
	itsWholeFlag = theWholeFlag;
	theDocument = [[DeepFieldFlippedView alloc] initWithFrame:NSMakeRect(0.0, 0.0, DL_WIDTH, theRowsHeight)];
	h = 0.0;	//	(down from the top of the rows)
	for (NSValue *theValue in theFields)
	{
		f					= (const DeepFieldInfo *) [theValue pointerValue];
		theKey				= @(f->itsKey);
		theHereFlag			= ([theLibrary pathForField:f] != nil);
		theDownloadingFlag	= (itsDownloaders[theKey] != nil);
		thePart				= (theHereFlag || theDownloadingFlag || ! FieldComesByDownload(f) ? 0 :
								[DeepFieldDownloader keptPartOfField:f inFolder:[theLibrary downloadFolder] sourceURL:NULL]);
		thePageFlag			= ( ! theHereFlag && ! theDownloadingFlag && f->itsPage[0] != 0
								&& (f->itsSource == DeepFieldManual || [itsRefused containsObject:theKey]) );

		if (theDownloadingFlag)
		{
			theSpeed	= [itsDownloaders[theKey] bytesPerSecond];
			theTime		= (theSpeed > 0.0 ? DeepFieldDurationText((1.0 - [itsProgress[theKey] doubleValue]) * 1e6 * f->itsMegabytes / theSpeed) : nil);
			theStatus	= [NSString stringWithFormat:@"Downloading:  %.0f%% of %@%@", 100.0 * [itsProgress[theKey] doubleValue],
								DeepFieldBytesText(1e6 * f->itsMegabytes), theTime != nil ? [NSString stringWithFormat:@", %@ left", theTime] : @""];
		}
		else
		if (itsMessages[theKey] != nil)
			theStatus = itsMessages[theKey];
		else
		if (theHereFlag)
			theStatus = ([theLibrary fieldIsDownloaded:f] ? @"Downloaded." : @"In this copy of the program.");
		else
		if ( ! FieldComesByDownload(f) )
			theStatus = [NSString stringWithFormat:@"%@.  Download it from its page in a web browser, then add its file here.",
							DeepFieldBytesText(1e6 * f->itsMegabytes)];
		else
		{
			theTime		= [self timeText:[self bytesLeftOfField:f]];
			theStatus	= (thePart > 0 ? [NSString stringWithFormat:@"%@, %@ of it downloaded before it stopped%@.",
											DeepFieldBytesText(1e6 * f->itsMegabytes), DeepFieldBytesText((double) thePart),
											theTime != nil ? [NSString stringWithFormat:@";  the rest in %@", theTime] : @""] :
						   [NSString stringWithFormat:@"%@, not downloaded%@.", DeepFieldBytesText(1e6 * f->itsMegabytes),
											theTime != nil ? [NSString stringWithFormat:@":  %@", theTime] : @""]);
		}
		if (thePageFlag && FieldComesByDownload(f))
			theStatus = [theStatus stringByAppendingString:@"  You can download it from its page in a web browser, then add its file here."];

		//	the buttons, from the right:  the main one, then Add File... and Open Page when they apply
		theButtons	= [NSMutableArray array];
		theButton	= nil;
		theSecond	= nil;
		theThird	= nil;
		if (theDownloadingFlag)
			theButton = [self button:@"Cancel" action:@selector(cancelDownload:) key:theKey];
		else
		if (theHereFlag && [theLibrary fieldIsDownloaded:f])
			theButton = [self button:@"Remove" action:@selector(removeField:) key:theKey];
		else
		if ( ! theHereFlag )
		{
			if (FieldComesByDownload(f))
				theButton = [self button:([itsRefused containsObject:theKey] ? @"Try Again" : thePart > 0 ? @"Resume" : @"Download")
								  action:@selector(download:) key:theKey];
			theSecond = [self button:@"Add File\u2026" action:@selector(addFile:) key:theKey];
			if (thePageFlag)
				theThird = [self button:@"Open Page" action:@selector(openPage:) key:theKey];
		}
		for (NSButton *b in @[theButton != nil ? theButton : [NSNull null], theSecond != nil ? theSecond : [NSNull null],
							  theThird != nil ? theThird : [NSNull null]])
			if ([b isKindOfClass:[NSButton class]])
				[theButtons addObject:b];
		x = DL_MARGIN + w;
		for (NSButton *b in theButtons)
		{
			[b setExplanation:FieldButtonExplanation([b title])];
			x -= NSWidth([b frame]);
			[b setFrameOrigin:NSMakePoint(x, h + 0.5 * (DL_ROW_HEIGHT - NSHeight([b frame])))];
			[theDocument addSubview:b];
			x -= 8.0;
		}
		if (theDownloadingFlag)
		{
			theBar = [[CurvedSpacesProgressBar alloc] initWithFrame:NSMakeRect(x - DL_BAR_WIDTH, h + 0.5 * DL_ROW_HEIGHT - 8.0, DL_BAR_WIDTH, 16.0)];
			[theBar setDoubleValue:[itsProgress[theKey] doubleValue]];
			[theDocument addSubview:theBar];
			x -= DL_BAR_WIDTH + 8.0;
		}
		(void) DLPlace(theDocument, DLText(DeepFieldText(f->itsName), DL_HEADING_SIZE, true, false), DL_MARGIN, h + 8.0, x - 8.0 - DL_MARGIN, 1);
		(void) DLPlace(theDocument, DLText(theStatus, DL_TEXT_SIZE, false, true), DL_MARGIN, h + 32.0, x - 8.0 - DL_MARGIN, 2);
		h += DL_ROW_HEIGHT;
	}
	if (theWholeFlag)
	{
		[theDocument setFrameOrigin:NSMakePoint(0.0, y)];
		[theContent addSubview:theDocument];
	}
	else
	{
		theScroll = [self scrollViewWithFrame:NSMakeRect(0.0, y, DL_WIDTH, theShownHeight) document:theDocument
							scroller:(theRowsHeight > theShownHeight + 0.5)];
		[theContent addSubview:theScroll];
	}
	y += theShownHeight;
	[theFooter setFrame:NSMakeRect(0.0, y, DL_WIDTH, theFooterHeight)];
	[theContent addSubview:theFooter];
	y += theFooterHeight;

	[theContent setFrameSize:NSMakeSize(DL_WIDTH, y)];
	theSize = NSMakeSize(DL_WIDTH, y);
	if (theWholeFlag && y > theScreenHeight)
	{
		theSize.height = theScreenHeight;
		if ([NSScroller preferredScrollerStyle] == NSScrollerStyleLegacy)	//	a scroll bar that always shows gets a place of its own
			theSize.width += [NSScroller scrollerWidthForControlSize:NSControlSizeRegular scrollerStyle:NSScrollerStyleLegacy];
		theScroll = [self scrollViewWithFrame:NSMakeRect(0.0, 0.0, theSize.width, theSize.height) document:theContent scroller:true];
	}

	//	the window, its top left kept where it was, except that since version 6.3.15 one that would
	//	grow over the lower edge of the screen moves up
	theFrame	= [_panel frame];
	theNewFrame	= [_panel frameRectForContentRect:NSMakeRect(0.0, 0.0, ceil(theFactor * theSize.width - 1.0e-6), ceil(theFactor * theSize.height - 1.0e-6))];
	theNewFrame.origin = NSMakePoint(NSMinX(theFrame), NSMaxY(theFrame) - NSHeight(theNewFrame));
	theRoom		= ([_panel screen] != nil ? [[_panel screen] visibleFrame] : NSZeroRect);
	if ( ! NSIsEmptyRect(theRoom) && NSMinY(theFrame) >= NSMinY(theRoom) && NSMinY(theNewFrame) < NSMinY(theRoom) )
		theNewFrame.origin.y = fmin(NSMinY(theRoom), NSMaxY(theRoom) - NSHeight(theNewFrame));
	[_panel setFrame:theNewFrame display:NO];
	[_panel setContentView:[[CurvedSpacesScaledView alloc] initWithView:(theWholeFlag && theScroll != nil ? theScroll : theContent) factor:theFactor]];
	itsScroll = theScroll;
}

- (NSString *)startDownloadOfField:(const DeepFieldInfo *)f keepingFree:(double)aKeepFree
{
	//	Starts the field's download, or says why not.
	NSString			*theKey	= @(f->itsKey),
						*theProblem;
	DeepFieldFetch		*theFetch;
	__weak DeepFieldDownloadsController	*theController	= self;

	if ( ! FieldComesByDownload(f) )
		return @"The program doesn't download this field.";
	if (itsDownloaders[theKey] != nil)
		return nil;
	theProblem = [self spaceProblemForBytes:[self bytesLeftOfField:f] keepingFree:aKeepFree];
	if (theProblem != nil)
		return [@"Not downloaded:  " stringByAppendingString:theProblem];
	[itsMessages removeObjectForKey:theKey];
	[itsRefused removeObject:theKey];	//	since version 6.3.11
	theFetch = [[DeepFieldFetch alloc] initWithField:f toFolder:[[DeepFieldLibrary sharedLibrary] downloadFolder]
								progress:^(double aFraction)
								{
									DeepFieldDownloadsController	*c	= theController;
									int	theOld	= (int) floor(100.0 * [c->itsProgress[theKey] doubleValue]);

									c->itsProgress[theKey] = @(aFraction);
									if ((int) floor(100.0 * aFraction) != theOld)
									{
										[c refreshSoon];
										[c postChangeOfKey:theKey];	//	since version 6.3.8
									}
								}
								completion:^(NSString *anError)
								{
									DeepFieldDownloadsController	*c	= theController;
									DeepFieldFetch					*d	= c->itsDownloaders[theKey];

									[c->itsDownloaders removeObjectForKey:theKey];
									[c->itsProgress removeObjectForKey:theKey];
									if (anError != nil)
										c->itsMessages[theKey] = [NSString stringWithFormat:@"Not downloaded:  %@", anError];
									if (anError != nil && [d refused])
										[c->itsRefused addObject:theKey];
									[c fieldDownloadEnded:theKey error:anError];
									[c refreshSoon];
									[c postChangeOfKey:theKey];	//	since version 6.3.8
								}];
	itsDownloaders[theKey]	= theFetch;
	itsProgress[theKey]		= @0.0;
	[theFetch start];
	[self postChangeOfKey:theKey];	//	since version 6.3.8
	return nil;
}

- (void)postChangeOfKey:(NSString *)aKey	//	since version 6.3.8
{
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldDownloadChangedNotification object:self
													  userInfo:@{@"Key": aKey}];
}

- (NSString *)downloadField:(const DeepFieldInfo *)f
{
	//	Since version 6.3.8 for the Deep Field window's card too:  starts the field's download, or
	//	keeps why it can't start as the field's message.
	NSString	*theProblem;

	if (f == NULL)
		return @"There's no such field.";
	theProblem = [self startDownloadOfField:f keepingFree:DL_KEEP_FREE];
	if (theProblem != nil)
	{
		itsMessages[@(f->itsKey)] = theProblem;
		[self postChangeOfKey:@(f->itsKey)];
	}
	[self refreshSoon];
	return theProblem;
}

- (void)download:(id)sender
{
	(void) [self downloadField:DeepFieldWithKey([sender identifier])];
}

- (void)cancelDownloadOfField:(const DeepFieldInfo *)f	//	since version 6.3.8
{
	if (f != NULL)
		[itsDownloaders[@(f->itsKey)] cancel];
}

- (bool)isDownloadingField:(const DeepFieldInfo *)f fraction:(double *)aFraction bytesPerSecond:(double *)aSpeed	//	since version 6.3.8
{
	DeepFieldFetch	*theFetch	= (f != NULL ? itsDownloaders[@(f->itsKey)] : nil);

	if (aFraction != NULL)
		*aFraction	= (theFetch != nil ? [itsProgress[@(f->itsKey)] doubleValue] : 0.0);
	if (aSpeed != NULL)
		*aSpeed		= (theFetch != nil ? [theFetch bytesPerSecond] : 0.0);
	return (theFetch != nil);
}

- (NSString *)messageOfField:(const DeepFieldInfo *)f	//	since version 6.3.8
{
	return (f != NULL ? itsMessages[@(f->itsKey)] : nil);
}

- (bool)refusedField:(const DeepFieldInfo *)f	//	since version 6.3.11
{
	return (f != NULL && [itsRefused containsObject:@(f->itsKey)]);
}

- (void)cancelDownload:(id)sender
{
	[self cancelDownloadOfField:DeepFieldWithKey([sender identifier])];
}

- (void)downloadSet:(id)sender
{
	//	Downloads the set's fields that aren't here, one after another.
	NSInteger				theIndex	= [sender tag];
	NSMutableArray<NSString *>	*theKeys	= [NSMutableArray array];
	NSString				*theProblem;
	double					theBytes;

	if (theIndex < 0 || theIndex >= NUM_DEEP_FIELD_SETS || itsSetName != nil)
		return;
	(void) [self textOfSet:&gDeepFieldSets[theIndex] toDownload:theKeys bytes:&theBytes];
	theProblem = [self spaceProblemForBytes:theBytes keepingFree:DL_KEEP_FREE];
	if (theProblem != nil)
		itsSetMessage = [NSString stringWithFormat:@"\u201C%@\u201D wasn't downloaded:  %@", DeepFieldText(gDeepFieldSets[theIndex].itsName), theProblem];
	else
	if ([theKeys count] > 0)
	{
		itsSetMessage		= nil;
		itsSetName			= @(gDeepFieldSets[theIndex].itsName);
		itsSetKeepFree		= DL_KEEP_FREE;
		itsEverythingFlag	= false;
		itsSetBefore		= -1;
		[itsQueue setArray:theKeys];
		[self downloadNextOfSet];
	}
	[self refreshSoon];
}

- (NSInteger)setBeingDownloaded	//	since version 6.3.15:  its number, -1 when none is
{
	NSInteger	i;

	for (i = 0; i < NUM_DEEP_FIELD_SETS; i++)
		if (itsSetName != nil && [itsSetName isEqualToString:@(gDeepFieldSets[i].itsName)])
			return i;
	return -1;
}

- (void)downloadMissingFieldsKeepingFree:(double)aKeepFree	//	since version 6.3.11
{
	//	Every field that isn't on this Mac, one after another, as the set "All";  each comes if it leaves
	//	aKeepFree free on the disk, and one that doesn't come is passed over.  A set being downloaded becomes
	//	this download, its fields first.
	NSMutableArray<NSString *>	*theKeys	= [NSMutableArray array];
	double						theBytes;

	(void) [self textOfSet:&gDeepFieldSets[NUM_DEEP_FIELD_SETS - 1] toDownload:theKeys bytes:&theBytes];
	if ( ! itsEverythingFlag )
		itsSetBefore = [self setBeingDownloaded];	//	since version 6.3.15
	if (itsSetName == nil)
	{
		if ([theKeys count] == 0)
			return;
		[itsQueue removeAllObjects];
		[itsPassedOver removeAllObjects];
		itsSetKey = nil;
	}
	for (NSString *theKey in theKeys)
		if ( ! [itsQueue containsObject:theKey] && ! [theKey isEqualToString:itsSetKey] )
			[itsQueue addObject:theKey];
	itsSetName			= @(gDeepFieldSets[NUM_DEEP_FIELD_SETS - 1].itsName);
	itsSetKeepFree		= aKeepFree;
	itsEverythingFlag	= true;
	itsSetMessage		= nil;
	if (itsSetKey == nil)
		[self downloadNextOfSet];
	[self refreshSoon];
}

- (bool)isDownloadingEverything	//	since version 6.3.11
{
	return itsEverythingFlag;
}

- (void)downloadNextOfSet
{
	const DeepFieldInfo	*f;
	NSString			*theKey,
						*theProblem;

	while ([itsQueue count] > 0)
	{
		theKey = [itsQueue firstObject];
		[itsQueue removeObjectAtIndex:0];
		f = DeepFieldWithKey(theKey);
		if (f == NULL || [[DeepFieldLibrary sharedLibrary] pathForField:f] != nil)
			continue;	//	here by now
		if (itsDownloaders[theKey] != nil)
		{
			itsSetKey			= theKey;	//	being downloaded by its own row's Download:  the set waits for it
			itsOwnDownloadFlag	= true;
			return;
		}
		theProblem = [self startDownloadOfField:f keepingFree:itsSetKeepFree];
		if (theProblem != nil)
		{
			if (itsEverythingFlag)
			{
				//	since version 6.3.11:  ahead of time, a field that doesn't fit is passed over, and its row says why
				itsMessages[theKey] = theProblem;
				[itsPassedOver addObject:theKey];
				[self postChangeOfKey:theKey];
				continue;
			}
			itsSetMessage = [NSString stringWithFormat:@"\u201C%@\u201D stopped at %@.  %@", itsSetName, DeepFieldText(f->itsName), theProblem];
			[itsQueue removeAllObjects];
			itsSetName = nil;
			return;
		}
		itsSetKey			= theKey;
		itsOwnDownloadFlag	= false;
		return;
	}
	if (itsSetName != nil)
		itsSetMessage = (itsEverythingFlag ? [self everythingEndText] : [NSString stringWithFormat:@"\u201C%@\u201D is downloaded.", itsSetName]);
	itsSetName			= nil;
	itsSetKey			= nil;
	itsSetBefore		= -1;
	itsEverythingFlag	= false;
}

- (NSString *)everythingEndText	//	since version 6.3.11
{
	NSMutableArray<NSString *>	*theNames	= [NSMutableArray array];
	const DeepFieldInfo			*f;

	for (NSString *theKey in itsPassedOver)
		if ((f = DeepFieldWithKey(theKey)) != NULL && [[DeepFieldLibrary sharedLibrary] pathForField:f] == nil)
			[theNames addObject:DeepFieldText(f->itsName)];
	if ([theNames count] == 0)
		return @"Every field is downloaded.";
	return [NSString stringWithFormat:@"Every field that could come is downloaded.  Not downloaded:  %@ (its row says why).",
				[theNames componentsJoinedByString:@", "]];
}

- (void)fieldDownloadEnded:(NSString *)aKey error:(NSString *)anError
{
	const DeepFieldInfo	*f	= DeepFieldWithKey(aKey);

	if (itsSetName == nil || itsSetKey == nil || ! [aKey isEqualToString:itsSetKey])
		return;
	itsSetKey = nil;
	if (anError == nil)
		[self downloadNextOfSet];
	else
	if (itsEverythingFlag && ! [anError isEqualToString:@"Cancelled."])
	{
		[itsPassedOver addObject:aKey];	//	since version 6.3.11:  ahead of time, the others still come
		[self downloadNextOfSet];
	}
	else
	{
		itsSetMessage = [NSString stringWithFormat:@"\u201C%@\u201D stopped at %@:  %@  Download the set again to go on.",
							itsSetName, DeepFieldText(f != NULL ? f->itsName : "a field"), anError];
		[itsQueue removeAllObjects];
		itsSetName			= nil;
		itsSetBefore		= -1;
		itsEverythingFlag	= false;
	}
}

- (void)cancelSet:(id)sender
{
	NSString	*theKey	= (itsOwnDownloadFlag ? nil : itsSetKey);	//	(since version 6.3.15 a download that its own row began goes on)

	if (itsSetName == nil)
		return;
	itsSetMessage = [NSString stringWithFormat:@"\u201C%@\u201D:  cancelled.", itsSetName];
	[itsQueue removeAllObjects];
	itsSetName			= nil;
	itsSetKey			= nil;
	itsSetBefore		= -1;
	itsEverythingFlag	= false;
	if (theKey != nil)
		[itsDownloaders[theKey] cancel];
	[self refreshSoon];
}

- (void)stopDownloadingAhead	//	since version 6.3.11:  "Download only when I ask" was turned on
{
	//	Since version 6.3.15 a download under way that the program had begun by itself stops too, since the
	//	switch turns off what it had turned on.  (Before, that one was the last.)  What you asked for goes on.
	NSString	*theKey	= (itsOwnDownloadFlag ? nil : itsSetKey);

	if ( ! itsEverythingFlag )
		return;
	[self cancelDownloadsOfEverything];
	itsSetMessage = (theKey != nil && ! [itsSetKey isEqualToString:theKey] ?
		@"Fields are downloaded only when you ask now, so the download ahead of time has stopped." : nil);
}

- (void)cancelDownloadsOfEverything	//	since version 6.3.15:  Get Everything Ready was turned off
{
	//	The downloads stop at once.  A set that Get Everything Ready found being downloaded goes on, and so does
	//	a field that its own row's Download brings.
	NSMutableArray<NSString *>	*theKeys	= [NSMutableArray array];
	NSString					*theKey		= itsSetKey;
	double						theBytes;

	if ( ! itsEverythingFlag )
		return;
	[itsQueue removeAllObjects];
	itsSetName			= nil;
	itsEverythingFlag	= false;
	if (itsSetBefore >= 0)
	{
		(void) [self textOfSet:&gDeepFieldSets[itsSetBefore] toDownload:theKeys bytes:&theBytes];
		itsSetName		= @(gDeepFieldSets[itsSetBefore].itsName);
		itsSetKeepFree	= DL_KEEP_FREE;
		itsSetBefore	= -1;
		if (theKey != nil && [theKeys containsObject:theKey])
		{
			[theKeys removeObject:theKey];	//	the field being downloaded is the set's:  it goes on
			[itsQueue setArray:theKeys];
			return;
		}
		[itsQueue setArray:theKeys];
	}
	itsSetKey = nil;
	if (theKey != nil && ! itsOwnDownloadFlag)
		[itsDownloaders[theKey] cancel];
	if (itsSetName != nil)
		[self downloadNextOfSet];
}

- (bool)everythingIsOn	//	since version 6.3.15:  Get Everything Ready was turned on, and not off again
{
	return [[NSUserDefaults standardUserDefaults] dictionaryForKey:kPrefBeforeEverything] != nil;
}

- (void)everythingPressed:(id)sender	//	since version 6.3.15 an on/off button
{
	if ([self everythingIsOn])
		[self stopGettingEverythingReady];
	else
		[self getEverythingReady];
}

- (void)getEverythingReady
{
	//	Both switches off, and every field downloaded and prepared, as far as this Mac's limits allow.
	NSUserDefaults		*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSMutableDictionary	*theBefore		= [NSMutableDictionary dictionary];

	if ( ! [self everythingIsOn] )
	{
		//	since version 6.3.15:  the switches as they are, for when it's turned off (one that you haven't set isn't among them)
		for (NSString *theKey in @[kPrefSaveDownloads, kPrefSaveDiskSpace])
			if ( ! DeepFieldSwitchIsChosenForMac(theKey) )
				theBefore[theKey] = @([theDefaults boolForKey:theKey]);
		[theDefaults setObject:theBefore forKey:kPrefBeforeEverything];
	}
	[theDefaults setBool:NO  forKey:kPrefSaveDownloads];
	[theDefaults setBool:NO  forKey:kPrefSaveDiskSpace];
	[theDefaults setBool:YES forKey:kPrefWindowUsed];
	itsSetMessage = nil;
	[[DeepFieldPreparer sharedPreparer] passNowWithDownloads];
	[self refreshSoon];
}

- (void)stopGettingEverythingReady	//	since version 6.3.15
{
	//	The downloads stop, and the two switches are as they were.  Fields downloaded stay.  With Save disk space
	//	off again, as it was, images are still prepared ahead of time, and the message says so.
	NSUserDefaults	*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSDictionary	*theBefore		= [theDefaults dictionaryForKey:kPrefBeforeEverything];

	if (theBefore == nil)
		return;
	for (NSString *theKey in @[kPrefSaveDownloads, kPrefSaveDiskSpace])
		if ([theBefore[theKey] isKindOfClass:[NSNumber class]])
			[theDefaults setBool:[theBefore[theKey] boolValue] forKey:theKey];
		else
			[theDefaults removeObjectForKey:theKey];
	[theDefaults removeObjectForKey:kPrefBeforeEverything];
	[self cancelDownloadsOfEverything];
	if (DeepFieldSaveDiskSpace())
		[self savedDiskSpaceTurnedOn];
	[[DeepFieldPreparer sharedPreparer] passNow];
	itsSetMessage = (DeepFieldSaveDiskSpace() ? @"The two switches are as they were before Get Everything Ready." :
						@"The two switches are as they were before Get Everything Ready.  Images are still prepared ahead of time, because "
						@"Save disk space is off.");
	[self refreshSoon];
}

- (void)savedDiskSpaceTurnedOn
{
	//	Nothing more is prepared ahead of time, and only the prepared images of the fields shown last are kept.
	[[DeepFieldPreparer sharedPreparer] stop];
	(void) [[DeepFieldLibrary sharedLibrary] trimPreparedImagesTo:DeepFieldLimitsForMac(DeepFieldFactsOfThisMac()).itsSavedPrepared
														  keeping:nil];
	itsPreparedDate = nil;
}

- (void)switchChanged:(NSButton *)sender	//	since version 6.3.11
{
	NSUserDefaults		*theDefaults	= [NSUserDefaults standardUserDefaults];
	DeepFieldPreparer	*thePreparer	= [DeepFieldPreparer sharedPreparer];
	bool				theOnFlag		= ([sender state] == NSControlStateValueOn);

	//	Since version 6.3.15:  the switches are your own choice now, so Get Everything Ready is no longer on.
	[theDefaults removeObjectForKey:kPrefBeforeEverything];
	if ([sender tag] == 0)
	{
		[theDefaults setBool:theOnFlag forKey:kPrefSaveDownloads];
		if (theOnFlag)
			[self stopDownloadingAhead];
		else
			[thePreparer passNowWithDownloads];
	}
	else
	{
		[theDefaults setBool:theOnFlag forKey:kPrefSaveDiskSpace];
		if (theOnFlag)
			[self savedDiskSpaceTurnedOn];
		[thePreparer passNow];
	}
	[self refreshSoon];
}

- (void)measureSpeed:(id)sender
{
	//	Downloads the beginning of the largest field that the program downloads from NASA, and notes the speed.
	const DeepFieldInfo	*theSample	= NULL;
	unsigned int		i;
	__weak DeepFieldDownloadsController	*theController	= self;

	if (itsSpeedTest != nil)
	{
		[itsSpeedTest cancel];
		return;
	}
	for (i = 0; i < NUM_DEEP_FIELDS; i++)
		if (FieldComesByDownload(&gDeepFields[i]) && [[[NSURL URLWithString:@(gDeepFields[i].itsURL)] host] hasSuffix:@"nasa.gov"]
		 && (theSample == NULL || gDeepFields[i].itsMegabytes > theSample->itsMegabytes))
			theSample = &gDeepFields[i];
	if (theSample == NULL)
		return;
	itsSpeedMessage	= nil;
	itsSpeedTest	= [[DeepFieldSpeedTest alloc] initWithURL:[NSURL URLWithString:@(theSample->itsURL)]
								bytes:DL_SPEED_BYTES seconds:DL_SPEED_SECONDS
								completion:^(double aBytesPerSecond, NSString *anError)
								{
									DeepFieldDownloadsController	*c	= theController;

									c->itsSpeedTest		= nil;
									c->itsSpeedMessage	= (anError != nil && ! [anError isEqualToString:@"Cancelled."] ?	//	(stopped, since version
										[NSString stringWithFormat:@"not measured:  %@", anError] : nil);				//		6.3.15:  the speed measured before shows)
									[c refreshSoon];
								}];
	[itsSpeedTest start];
	[self refreshSoon];
}

- (void)removeField:(id)sender
{
	const DeepFieldInfo	*f			= DeepFieldWithKey([sender identifier]);
	NSString			*theError	= [[DeepFieldLibrary sharedLibrary] removeDownloadedField:f];

	if (theError != nil)
		itsMessages[[sender identifier]] = [NSString stringWithFormat:@"Not removed:  %@", theError];
	else
		[itsMessages removeObjectForKey:[sender identifier]];
	[self refreshSoon];
}

- (void)openPage:(id)sender
{
	const DeepFieldInfo	*f	= DeepFieldWithKey([sender identifier]);

	if (f != NULL && f->itsPage[0] != 0)
		[[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@(f->itsPage)]];
}

- (void)addFile:(id)sender
{
	[self addFileOfField:DeepFieldWithKey([sender identifier]) forWindow:_panel];
}

- (void)addFileOfField:(const DeepFieldInfo *)f forWindow:(NSWindow *)aWindow
{
	//	Since version 6.3.8 for the Deep Field window's card too, in a sheet on aWindow.  For the
	//	fields from ESA the panel opens in the Downloads folder, where a web browser usually puts
	//	what it downloads.
	NSString			*theKey;
	NSOpenPanel			*theOpen	= [NSOpenPanel openPanel];

	if (f == NULL || aWindow == nil)
		return;
	theKey = @(f->itsKey);
	[theOpen setMessage:[NSString stringWithFormat:@"Choose the file of %@ (%u × %u pixels), as downloaded from its page.",
							DeepFieldText(f->itsName), f->itsFileWidthPx, f->itsFileHeightPx]];
	[theOpen setPrompt:@"Add"];
	if (f->itsSource == DeepFieldManual || DeepFieldPageLink(f, NULL) != nil)
		[theOpen setDirectoryURL:[[[NSFileManager defaultManager] URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask] firstObject]];
	[theOpen beginSheetModalForWindow:aWindow completionHandler:^(NSModalResponse aResponse)
	{
		NSString	*theError;

		if (aResponse != NSModalResponseOK || [[theOpen URLs] count] == 0)
			return;
		theError = DeepFieldAddFile(f, [[[theOpen URLs] firstObject] path], [[DeepFieldLibrary sharedLibrary] downloadFolder]);
		if (theError != nil)
			self->itsMessages[theKey] = [NSString stringWithFormat:@"Not added:  %@", theError];
		else
		{
			[self->itsMessages removeObjectForKey:theKey];
			[self->itsRefused removeObject:theKey];
			[DeepFieldDownloader forgetPartOfField:f inFolder:[[DeepFieldLibrary sharedLibrary] downloadFolder]];
		}
		[self refreshSoon];
		[self postChangeOfKey:theKey];
	}];
}

- (void)clearPrepared:(id)sender
{
	[[DeepFieldLibrary sharedLibrary] clearPreparedImages];
	itsPreparedDate = nil;
	[[DeepFieldPreparer sharedPreparer] startAfter:DEEP_FIELD_AHEAD_DELAY];	//	(made again ahead of time, unless Save disk space is on)
	[self refreshSoon];
}

@end


#pragma mark - the card for a field that isn't on this Mac (since version 6.3.8)

//	(In the card's own measures:  since version 6.3.18 it shows in the size chosen for buttons and letters.)
#define CARD_MAX_WIDTH		520.0	//	points:  the card's text, at most (600 up to version 6.3.17)
#define CARD_PADDING		24.0	//	around the text, within the card
#define CARD_MARGIN			16.0	//	around the card, within the view
#define CARD_STEP_NUMBER	26.0	//	the width of a step's number
#define CARD_GAP			10.0	//	between the card's parts
#define CARD_STEP_SPACE		14.0	//	between a step's button and its text
#define CARD_STEP_MIN_WIDTH	220.0	//	a step's text, beside its button, at least (or else below it)
#define CARD_STEP_DROP		9.0		//	its first line level with the button's name
#define CARD_BUTTON_WIDTH	104.0	//	a button, at least
#define CARD_BAR_HEIGHT		14.0	//	how far a download has come

//	The links on ESA's pages to the files of the two fields from ESA, as the pages named them on
//	21 December 2026 (https://esawebb.org/images/potm2504a/ and .../potm2507a/), and the files' names
//	as the links give them.  COSMOS-Web's "Fullsize Original" is a TIFF of 949.6 MB;  the field is its
//	"Large JPEG", of the same size in pixels.
static const struct
{
	const char	*itsKey,
				*itsLink,
				*itsFile;
} gPageLinks[] =
{
	{"COSMOS-Web_2025",	"Large JPEG",			"potm2504a.jpg"},
	{"MIDIS_HUDF_2025",	"Fullsize Original",	"potm2507a.tif"}
};

NSString *DeepFieldPageLink(
	const DeepFieldInfo	*aField,
	NSString			**aFileName)
{
	unsigned int	i;

	if (aFileName != NULL)
		*aFileName = nil;
	if (aField == NULL)
		return nil;
	for (i = 0; i < sizeof(gPageLinks) / sizeof(gPageLinks[0]); i++)
		if (strcmp(aField->itsKey, gPageLinks[i].itsKey) == 0)
		{
			if (aFileName != NULL)
				*aFileName = @(gPageLinks[i].itsFile);
			return @(gPageLinks[i].itsLink);
		}
	return nil;
}

@implementation DeepFieldCardState

+ (DeepFieldCardState *)stateOfField:(const DeepFieldInfo *)aField
{
	DeepFieldDownloadsController	*theController	= [DeepFieldDownloadsController sharedController];
	DeepFieldCardState				*theState		= [[DeepFieldCardState alloc] init];
	NSString						*theFolder		= [[DeepFieldLibrary sharedLibrary] downloadFolder];
	double							theFraction		= 0.0,
									theSpeed		= 0.0;

	[theState setDownloading:[theController isDownloadingField:aField fraction:&theFraction bytesPerSecond:&theSpeed]];
	[theState setFraction:theFraction];
	[theState setBytesPerSecond:theSpeed];
	[theState setMeasuredSpeed:[DeepFieldDownloader measuredSpeed:NULL]];
	[theState setPartialBytes:(aField != NULL && FieldComesByDownload(aField) ?	//	(since version 6.3.11 from whichever source it came)
		(double) [DeepFieldDownloader keptPartOfField:aField inFolder:theFolder sourceURL:NULL] : 0.0)];
	[theState setFreeBytes:DeepFieldFreeBytes(theFolder)];
	[theState setMessage:[theController messageOfField:aField]];
	[theState setFolder:theFolder];
	[theState setRefused:[theController refusedField:aField]];	//	since version 6.3.11
	return theState;
}

@end

@implementation DeepFieldCard
@end

static NSString *GroupedCount(unsigned long aCount)
{
	//	"46,200":  thousands set apart by commas, as the Read Mes write them (since version 6.3.11).
	return (aCount < 1000 ? [NSString stringWithFormat:@"%lu", aCount] :
			[NSString stringWithFormat:@"%@,%03lu", GroupedCount(aCount / 1000), aCount % 1000]);
}

static NSString *SourceName(NSString *anAddress)
{
	//	"NASA's website", "ESA's website" (since version 6.3.11), or else the address's host.
	NSString	*theHost	= [[NSURL URLWithString:anAddress] host];

	if ([theHost isEqualToString:@"nasa.gov"] || [theHost hasSuffix:@".nasa.gov"])
		return @"NASA's website";
	if ([theHost isEqualToString:@"esawebb.org"] || [theHost hasSuffix:@".esawebb.org"])
		return @"ESA's website";
	return (theHost != nil ? theHost : @"its website");
}

DeepFieldCard *DeepFieldMissingCard(
	const DeepFieldInfo	*f,
	DeepFieldCardState	*s)
{
	DeepFieldCard				*theCard		= [[DeepFieldCard alloc] init];
	NSMutableArray<NSString *>	*theParagraphs	= [NSMutableArray array];
	NSString					*theName,
								*theSize,
								*theFolder,
								*theFree,
								*theHost,
								*theSource,
								*theLink,
								*theFile,
								*theTime;
	double						theBytesLeft;
	bool						thePartFlag;

	[theCard setProgress:-1.0];
	[theCard setSteps:@[]];
	[theCard setStepButtons:@[]];
	[theCard setStepActions:@[]];
	[theCard setButtons:@[]];
	[theCard setActions:@[]];
	if (f == NULL || s == nil)
	{
		[theCard setTitle:@""];
		[theCard setParagraphs:@[]];
		return theCard;
	}
	theName		= DeepFieldText(f->itsName);
	theSize		= DeepFieldBytesText(1e6 * f->itsMegabytes);
	theFolder	= ([[s folder] length] > 0 ? [[s folder] stringByAbbreviatingWithTildeInPath] : @"the program's folder in Application Support");
	theFree		= (isfinite([s freeBytes]) ? [NSString stringWithFormat:@"  This disk has %@ free.", DeepFieldBytesText([s freeBytes])] : @"");

	if (f->itsSource == DeepFieldManual || ( ! [s downloading] && [s refused] && f->itsPage[0] != 0 ))
	{
		//	Two steps of the user's, in a web browser and then here:  up to version 6.3.10 for ESA's two
		//	fields, and since then for a field whose page has its file when every source refused the
		//	program's download (with Try Again)
		[theCard setTitle:[NSString stringWithFormat:@"%@ isn't on this Mac yet.", theName]];
		if ([s message] != nil)
			[theParagraphs addObject:[s message]];
		if (f->itsSource == DeepFieldManual)
			[theParagraphs addObject:[NSString stringWithFormat:@"Its image is a file of %@ on %@, which doesn't let "
								@"programs download its files.  So it takes two steps of yours:", theSize, SourceName(@(f->itsPage))]];
		else
		{
			[theParagraphs addObject:[NSString stringWithFormat:@"Its image is a file of %@ on %@, which didn't let the "
								@"program download it.  So it takes two steps of yours, or Try Again later:", theSize, SourceName(@(f->itsPage))]];
			[theCard setButtons:@[@"Try Again"]];
			[theCard setActions:@[@(DeepFieldCardDownload)]];
		}
		theHost = [[NSURL URLWithString:@(f->itsPage)] host];
		theLink = DeepFieldPageLink(f, &theFile);
		[theCard setSteps:@[
			(theLink != nil ?
				[NSString stringWithFormat:@"Open Page shows the picture's page at %@ in your web browser.  There, under Image Formats, "
					@"Control-click \u201C%@\u201D and choose Download Linked File (in Safari) or Save Link As\u2026 "
					@"(in Chrome or Firefox).", theHost != nil ? theHost : @"ESA's website", theLink] :
				[NSString stringWithFormat:@"Open Page shows the picture's page at %@ in your web browser.  Download its "
					@"full-size image there (%@ \u00D7 %@ pixels, %@).", theHost != nil ? theHost : @"its website",
					GroupedCount(f->itsFileWidthPx), GroupedCount(f->itsFileHeightPx), theSize]),
			[NSString stringWithFormat:@"Add File\u2026 asks for the file you downloaded%@, which is usually in your Downloads "
				@"folder.  The program checks it, keeps a copy and shows the field here.",
				theFile != nil ? [NSString stringWithFormat:@", %@", theFile] : @""]]];
		[theCard setStepButtons:@[@"Open Page", @"Add File\u2026"]];
		[theCard setStepActions:@[@(DeepFieldCardOpenPage), @(DeepFieldCardAddFile)]];
		[theCard setNote:[NSString stringWithFormat:@"The program keeps its copy in %@.%@", theFolder, theFree]];
	}
	else
	if ([s downloading])
	{
		//	a download under way:  its progress, the time left once its speed is known, and Cancel
		[theCard setTitle:[NSString stringWithFormat:@"Downloading %@", theName]];
		[theCard setProgress:fmin(fmax([s fraction], 0.0), 1.0)];
		theTime = ([s bytesPerSecond] > 0.0 ?
					DeepFieldDurationText((1.0 - [theCard progress]) * 1e6 * f->itsMegabytes / [s bytesPerSecond]) : nil);
		[theParagraphs addObject:[NSString stringWithFormat:@"%.0f%% of %@%@.", 100.0 * [theCard progress], theSize,	//	(as the Downloads window gives it)
								theTime != nil ? [NSString stringWithFormat:@", %@ left", theTime] : @""]];
		[theParagraphs addObject:@"The field shows here once its file is in place.  You can go on using the program "
								@"meanwhile, or close this window:  the download goes on."];
		[theCard setButtons:@[@"Cancel"]];
		[theCard setActions:@[@(DeepFieldCardCancel)]];
		[theCard setNote:@"Cancel stops the download and removes what has come.  Window \u203A Deep Field Downloads\u2026 "
							@"lists every field to download."];
	}
	else
	{
		//	a field that the program downloads:  one click
		[theCard setTitle:[NSString stringWithFormat:(f->itsSource == DeepFieldBundled ?
							@"%@ isn't in this copy of the program." : @"%@ isn't on this Mac yet."), theName]];
		if ([s message] != nil)
			[theParagraphs addObject:[s message]];
		theSource	= SourceName(@(f->itsURL));
		if (f->itsOnGitHub)		//	since version 6.3.11
			theSource = [@"the program's releases on GitHub, or else from " stringByAppendingString:theSource];
		thePartFlag	= ([s partialBytes] > 0.0);
		theBytesLeft	= fmax(1e6 * f->itsMegabytes - [s partialBytes], 0.0);
		theTime		= ([s measuredSpeed] > 0.0 ? DeepFieldDurationText(theBytesLeft / [s measuredSpeed]) : nil);
		if (thePartFlag)
			[theParagraphs addObject:[NSString stringWithFormat:@"Its image is a file of %@ from %@.  %@ of it came in a "
								@"download that stopped%@.", theSize, theSource, DeepFieldBytesText([s partialBytes]),
								theTime != nil ? [NSString stringWithFormat:@";  at your connection's speed, as last measured "
									@"(%@ a second), the rest takes %@", DeepFieldBytesText([s measuredSpeed]), theTime] : @""]];
		else
			[theParagraphs addObject:[NSString stringWithFormat:@"Its image is a file of %@ from %@.  %@", theSize, theSource,
								theTime != nil ?
									[NSString stringWithFormat:@"At your connection's speed, as last measured (%@ a second), "
										@"its download takes %@.", DeepFieldBytesText([s measuredSpeed]), theTime] :
									@"How long its download takes depends on your connection:  once it starts, the time "
										@"left shows here."]];
		[theParagraphs addObject:[NSString stringWithFormat:@"Click %@, and the program does the rest:  it downloads the %@, "
								@"checks it, keeps it on this Mac and shows the field here.  Nothing else is needed from you.",
								thePartFlag ? @"Resume" : @"Download", thePartFlag ? @"rest of the file" : @"file"]];
		if (isfinite([s freeBytes]) && theBytesLeft + DL_KEEP_FREE > [s freeBytes])
			[theParagraphs addObject:[NSString stringWithFormat:@"But this Mac's disk has only %@ free, and a download must "
								@"leave %@ free:  make room on the disk first.", DeepFieldBytesText([s freeBytes]),
								DeepFieldBytesText(DL_KEEP_FREE)]];
		[theCard setButtons:@[thePartFlag ? @"Resume" : @"Download", @"Add File\u2026"]];
		[theCard setActions:@[@(DeepFieldCardDownload), @(DeepFieldCardAddFile)]];
		[theCard setNote:[NSString stringWithFormat:@"Downloaded fields are kept in %@.%@  Add File\u2026 adds the field's "
							@"file if it was downloaded before, in a web browser or on another Mac.  Get Everything Ready, in "
							@"Window \u203A Deep Field Downloads\u2026, downloads every field at once and prepares each one "
							@"ahead of time.", theFolder, theFree]];
	}
	[theCard setParagraphs:theParagraphs];
	return theCard;
}

//	The card's parts, from the top, on its rounded rectangle:  the document view of the card's scroll view.
@interface DeepFieldCardContent : NSView
@property (nonatomic)	NSRect	cardRect;	//	NSZeroRect when there's no card
- (void)setOwnSize:(NSSize)aSize factor:(CGFloat)aFactor;	//	since version 6.3.18:  in its own measures, which aFactor enlarges
@end

@implementation DeepFieldCardContent

- (BOOL)isFlipped
{
	return YES;	//	(laid out from the top)
}

- (void)drawRect:(NSRect)aDirtyRect
{
	if (NSIsEmptyRect(_cardRect))
		return;
	[LookNSColor(LookPanel) setFill];
	[[NSBezierPath bezierPathWithRoundedRect:RectOnPixels(_cardRect, self) xRadius:LOOK_CARD_CORNER yRadius:LOOK_CARD_CORNER] fill];
}

- (void)setOwnSize:(NSSize)aSize factor:(CGFloat)aFactor
{
	[self setFrame:NSMakeRect(0.0, 0.0, aFactor * aSize.width, aFactor * aSize.height)];
	[self setBoundsSize:aSize];
	[self setBoundsOrigin:NSZeroPoint];
}

@end

@implementation DeepFieldMissingView
{
	__weak id				itsTarget;
	SEL						itsAction;
	NSScrollView			*itsScroll;		//	fills the view;  scrolls when the card is taller than the view
	DeepFieldCardContent	*itsContent;	//	its document view
}

- (instancetype)initWithFrame:(NSRect)aFrame
{
	self = [super initWithFrame:aFrame];
	if (self != nil)
	{
		[self setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];	//	light text and dark buttons on the black field
		itsContent	= [[DeepFieldCardContent alloc] initWithFrame:[self bounds]];
		itsScroll	= [[NSScrollView alloc] initWithFrame:[self bounds]];
		[itsScroll setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
		[itsScroll setBorderType:NSNoBorder];
		[itsScroll setDrawsBackground:NO];		//	(nor does its clip view)
		[itsScroll setHasVerticalScroller:YES];
		[itsScroll setAutohidesScrollers:YES];	//	(shown only when the card scrolls)
		[itsScroll setHorizontalScrollElasticity:NSScrollElasticityNone];
		[itsScroll setVerticalScrollElasticity:NSScrollElasticityNone];
		ScrollByWholePixels(itsScroll);			//	version 6.3.18
		[itsScroll setDocumentView:itsContent];
		[self addSubview:itsScroll];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(lookFactorChanged:)
													 name:LookFactorDidChangeNotification object:nil];	//	since version 6.3.18
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)lookFactorChanged:(NSNotification *)aNotification
{
	[self layOutCard];
}

- (void)showCard:(DeepFieldCard *)aCard target:(id)aTarget action:(SEL)anAction
{
	bool	theNewFlag	= ! [[aCard title] isEqualToString:[_card title]];	//	(a new field, or a new state of it)

	_card		= aCard;
	itsTarget	= aTarget;
	itsAction	= anAction;
	[self layOutCard];
	if (theNewFlag)
		[itsContent scrollPoint:NSZeroPoint];	//	its top (a progress shown again keeps the place)
}

- (NSView *)cardView
{
	return itsContent;
}

- (NSRect)cardRect
{
	return [itsContent cardRect];
}

- (void)resizeSubviewsWithOldSize:(NSSize)anOldSize
{
	[super resizeSubviewsWithOldSize:anOldSize];	//	(the scroll view fills the view)
	[self layOutCard];								//	(the text wraps to the new width)
}

- (NSView *)hitTest:(NSPoint)aPoint
{
	NSView	*theView	= [super hitTest:aPoint];

	//	Outside the card's controls the field's view gets the clicks and the scroll wheel, unless the card is
	//	taller than the view, when the scroll wheel scrolls it.
	if (theView == self
	 || ( ! _scrolls && (theView == itsScroll || theView == [itsScroll contentView] || theView == itsContent)))
		return nil;
	return theView;
}

static NSTextField *CardLabel(NSString *aText, CGFloat aSize, bool aBoldFlag, bool aSecondaryFlag, CGFloat aWidth)
{
	NSTextField	*theLabel	= LookLabel(aText, aSize, (aSecondaryFlag ? LookQuietText : LookText), true);

	if (aBoldFlag)
		[theLabel setFont:[NSFont systemFontOfSize:aSize weight:NSFontWeightSemibold]];
	[theLabel setPreferredMaxLayoutWidth:aWidth];
	[theLabel setFrameSize:NSMakeSize(aWidth, HeightOfLabel(theLabel, aWidth))];
	return theLabel;
}

- (CurvedSpacesButton *)cardButton:(NSString *)aTitle action:(NSNumber *)anAction
{
	CurvedSpacesButton	*theButton	= [CurvedSpacesButton buttonWithTitle:aTitle target:itsTarget action:itsAction];

	[theButton setTag:[anAction integerValue]];
	[theButton setExplanation:FieldButtonExplanation(aTitle)];
	[theButton setFrameSize:NSMakeSize(fmax(ceil([[theButton cell] cellSize].width), CARD_BUTTON_WIDTH), LOOK_PILL_HEIGHT)];
	return theButton;
}

- (void)layOutCard
{
	//	Since version 6.3.18 in the size that the user chose for buttons and letters, or the largest smaller one in
	//	which the view shows all of the card.  If it has to scroll even at 100 percent, it does.
	const NSSize	theSize	= [itsScroll frame].size;
	unsigned int	i		= LookSizeIndex(ChosenLookFactor());

	while (true)
	{
		_factor		= gLookSizes[i].itsFactor;
		_scrolls	= ([self layOutCardInWidth:theSize.width / _factor height:theSize.height / _factor] > theSize.height / _factor + 1.0e-6);
		if ( ! _scrolls || i == 0)
			break;
		i--;
	}
	if (_scrolls && [itsScroll scrollerStyle] == NSScrollerStyleLegacy)	//	a scroll bar that takes room:  the card a little narrower
		(void) [self layOutCardInWidth:(theSize.width - [NSScroller scrollerWidthForControlSize:NSControlSizeRegular
																				scrollerStyle:NSScrollerStyleLegacy]) / _factor
								height:theSize.height / _factor];
	[itsScroll setVerticalScrollElasticity:(_scrolls ? NSScrollElasticityAutomatic : NSScrollElasticityNone)];
	if ( ! _scrolls )
		[itsContent scrollPoint:NSZeroPoint];	//	(after a larger window, nothing left scrolled)
	PutPartsOnPixels(itsScroll);				//	(each layout makes its parts anew)
}

- (void)viewDidMoveToWindow
{
	[super viewDidMoveToWindow];
	PutPartsOnPixels(itsScroll);	//	since version 6.3.18, as in every other window
}

- (void)viewDidChangeBackingProperties	//	a screen with other pixels
{
	[super viewDidChangeBackingProperties];
	PutPartsOnPixels(itsScroll);
}

- (CGFloat)layOutCardInWidth:(CGFloat)aWidth height:(CGFloat)aHeight
{
	//	Lays out the card's parts in a view of the given size, in the middle or from the top;  returns the
	//	height that they need, with the card's margins, which is more than aHeight when the card must scroll.
	//	(All in the card's own measures, since version 6.3.18.)
	NSMutableArray<NSView *>	*theViews	= [NSMutableArray array];	//	from the top, each with its place below
	CGFloat						w,			//	the text's width
								x0,			//	its left side
								y,			//	the next part's top, from the card's text's top
								theStepWidth,
								theRowHeight,
								theTop,
								theNeeded;
	NSTextField					*theLabel;
	CurvedSpacesButton			*theButton;
	CurvedSpacesProgressBar		*theBar;
	NSUInteger					i;
	NSView						*theView;

	for (theView in [[itsContent subviews] copy])
		[theView removeFromSuperview];
	[itsContent setCardRect:NSZeroRect];
	[itsContent setNeedsDisplay:YES];
	if (_card == nil || [[_card title] length] == 0)
	{
		[itsContent setOwnSize:NSMakeSize(aWidth, aHeight) factor:_factor];
		return 0.0;
	}

	w	= floor(fmax(fmin(aWidth - 2.0 * (CARD_MARGIN + CARD_PADDING), CARD_MAX_WIDTH), 240.0));
	x0	= floor(0.5 * (aWidth - w));
	y	= 0.0;

	theLabel = CardLabel([_card title], DEEP_FIELD_CARD_TITLE_SIZE, true, false, w);
	[theLabel setFrameOrigin:NSMakePoint(x0, y)];
	[theViews addObject:theLabel];
	y += NSHeight([theLabel frame]) + CARD_GAP + 2.0;

	if ([_card progress] >= 0.0)
	{
		theBar = [[CurvedSpacesProgressBar alloc] initWithFrame:NSMakeRect(x0, y, w, CARD_BAR_HEIGHT)];
		[theBar setDoubleValue:[_card progress]];
		[theViews addObject:theBar];
		y += CARD_BAR_HEIGHT + CARD_GAP;
	}

	for (NSString *theParagraph in [_card paragraphs])
	{
		theLabel = CardLabel(theParagraph, DEEP_FIELD_CARD_TEXT_SIZE, false, false, w);
		[theLabel setFrameOrigin:NSMakePoint(x0, y)];
		[theViews addObject:theLabel];
		y += NSHeight([theLabel frame]) + CARD_GAP;
	}

	for (i = 0; i < [[_card steps] count] && i < [[_card stepButtons] count] && i < [[_card stepActions] count]; i++)
	{
		//	the step's number, its button, and what it does:  beside the button, or below it on a narrow card
		y += 4.0;
		theButton	= [self cardButton:[[_card stepButtons] objectAtIndex:i] action:[[_card stepActions] objectAtIndex:i]];
		theLabel	= CardLabel([NSString stringWithFormat:@"%lu.", (unsigned long) i + 1], DEEP_FIELD_CARD_TEXT_SIZE, true, false, CARD_STEP_NUMBER);
		[theLabel setFrameOrigin:NSMakePoint(x0, y + CARD_STEP_DROP)];
		[theViews addObject:theLabel];
		[theButton setFrameOrigin:NSMakePoint(x0 + CARD_STEP_NUMBER, y)];
		[theViews addObject:theButton];
		theStepWidth = w - CARD_STEP_NUMBER - NSWidth([theButton frame]) - CARD_STEP_SPACE;
		if (theStepWidth >= CARD_STEP_MIN_WIDTH)
		{
			theLabel = CardLabel([[_card steps] objectAtIndex:i], DEEP_FIELD_CARD_TEXT_SIZE, false, false, theStepWidth);
			[theLabel setFrameOrigin:NSMakePoint(NSMaxX([theButton frame]) + CARD_STEP_SPACE, y + CARD_STEP_DROP)];
			theRowHeight = fmax(NSHeight([theButton frame]), NSHeight([theLabel frame]) + CARD_STEP_DROP);
		}
		else
		{
			theLabel = CardLabel([[_card steps] objectAtIndex:i], DEEP_FIELD_CARD_TEXT_SIZE, false, false, w - CARD_STEP_NUMBER);
			[theLabel setFrameOrigin:NSMakePoint(x0 + CARD_STEP_NUMBER, y + NSHeight([theButton frame]) + 6.0)];
			theRowHeight = NSHeight([theButton frame]) + 6.0 + NSHeight([theLabel frame]);
		}
		[theViews addObject:theLabel];
		y += theRowHeight + CARD_GAP + 2.0;
	}

	if ([[_card buttons] count] > 0)
	{
		CGFloat	x	= x0;

		y += 4.0;
		theRowHeight = 0.0;
		for (i = 0; i < [[_card buttons] count] && i < [[_card actions] count]; i++)
		{
			theButton = [self cardButton:[[_card buttons] objectAtIndex:i] action:[[_card actions] objectAtIndex:i]];
			if (i == 0 && [[_card buttons] count] > 1)
				[theButton setMainButton:YES];	//	the strong color, as a default button has (but Return doesn't press it)
			[theButton setFrameOrigin:NSMakePoint(x, y)];
			[theViews addObject:theButton];
			x += NSWidth([theButton frame]) + BAR_GAP;
			theRowHeight = fmax(theRowHeight, NSHeight([theButton frame]));
		}
		y += theRowHeight + CARD_GAP;
	}

	if ([[_card note] length] > 0)
	{
		y += 6.0;
		theLabel = CardLabel([_card note], DEEP_FIELD_CARD_NOTE_SIZE, false, true, w);
		[theLabel setFrameOrigin:NSMakePoint(x0, y)];
		[theViews addObject:theLabel];
		y += NSHeight([theLabel frame]) + CARD_GAP;
	}
	y -= CARD_GAP;	//	(no gap after the last part)

	//	The card in the middle of the view, or from its top when the view is too short for it.
	theTop		= floor(fmax(0.5 * (aHeight - y), CARD_MARGIN + CARD_PADDING));
	theNeeded	= theTop + y + CARD_PADDING + CARD_MARGIN;
	[itsContent setOwnSize:NSMakeSize(aWidth, fmax(theNeeded, aHeight)) factor:_factor];
	for (theView in theViews)
	{
		[theView setFrameOrigin:NSMakePoint(NSMinX([theView frame]), NSMinY([theView frame]) + theTop)];
		[itsContent addSubview:theView];
	}
	[itsContent setCardRect:NSMakeRect(x0 - CARD_PADDING, theTop - CARD_PADDING, w + 2.0 * CARD_PADDING, y + 2.0 * CARD_PADDING)];
	return theNeeded;
}

@end

#pragma mark - the opening field and the program's icon (since version 6.2.2)

NSString *DeepFieldOpeningKey(
	NSString	*aPinnedKey,
	NSString	*aLastKey,
	bool		(^anIsPresent)(const DeepFieldInfo *aField))
{
	//	Added December 2026 (version 6.2.2), when the first field changed from Hubble's 2004 field to Webb's
	//	First Deep Field and a field could be pinned.  A pinned or last field that is no longer known (an
	//	image opened from a file and removed from the menu) counts as none;  one that is known but not on
	//	the Mac is kept, and the window says how to get it.
	const DeepFieldInfo	*theFirst			= DeepFieldWithKey(@DEEP_FIELD_FIRST_FIELD);
	const char			*theTelescopes[3]	= {"Hubble", "Webb", "Roman"};	//	the order of the window's menu
	unsigned int		i,
						j;

	if (aPinnedKey != nil && DeepFieldWithKey(aPinnedKey) != NULL)
		return aPinnedKey;
	if (aLastKey != nil && DeepFieldWithKey(aLastKey) != NULL)
		return aLastKey;
	if (theFirst != NULL && (anIsPresent == nil || anIsPresent(theFirst)))
		return @DEEP_FIELD_FIRST_FIELD;
	if (anIsPresent != nil)	//	the menu's first field that is on the Mac
		for (j = 0; j < 3; j++)
			for (i = 0; i < NUM_DEEP_FIELDS; i++)
				if (strcmp(gDeepFields[i].itsTelescope, theTelescopes[j]) == 0 && anIsPresent(&gDeepFields[i]))
					return @(gDeepFields[i].itsKey);
	return @DEEP_FIELD_FIRST_FIELD;	//	(the window offers to download it)
}

NSString *const	DeepFieldIconHubble		= @"Hubble",
				*const DeepFieldIconGLIMPSE	= @"GLIMPSE",
				*const DeepFieldIconRoman	= @"Roman",
				*const DeepFieldIconMatch	= @"Match";

#define kPrefProgramIcon		@"ProgramIcon"
#define ICON_PART_FRACTION		0.4		//	of the image's smaller side
#define ICON_MIN_PART			512		//	pixels, the least part of an image that an icon shows
#define ICON_RADIUS				185.4	//	pixels, the corners' radius on the canvas of 1024
#define ICON_SHADOW_OFFSET		10.0	//	pixels downward
#define ICON_SHADOW_BLUR		10.0	//	Core Graphics' blur, about twice the Gaussian's sigma (5 pixels)
#define ICON_SHADOW_ALPHA		0.30
#define ICON_EDGE_WIDTH			2.0		//	pixels, the light line just inside the edge
#define ICON_EDGE_ALPHA			0.25

NSString *DeepFieldIconOfField(
	const char	*aFieldKey)
{
	//	The fields whose images the three icons that come with the program were made from (see "The
	//	program's icon" in "Read Me - Deep Tiling.txt").
	if (aFieldKey == NULL)
		return nil;
	if (strcmp(aFieldKey, "HUDF_2014_UV") == 0)
		return DeepFieldIconHubble;
	if (strcmp(aFieldKey, "AbellS1063_GLIMPSE_2026") == 0)
		return DeepFieldIconGLIMPSE;
	if (strcmp(aFieldKey, "Abell3128_Roman_2026") == 0)
		return DeepFieldIconRoman;
	return nil;
}

void DeepFieldIconPart(
	unsigned int	aWidth,
	unsigned int	aHeight,
	unsigned int	*aLeft,
	unsigned int	*aTop,
	unsigned int	*aSide)
{
	unsigned int	theSmaller	= MIN(aWidth, aHeight),
					theSide		= (unsigned int) floor(ICON_PART_FRACTION * theSmaller);

	if (theSide < ICON_MIN_PART)
		theSide = MIN(theSmaller, ICON_MIN_PART);
	*aSide	= theSide;
	*aLeft	= (aWidth  - theSide) / 2;
	*aTop	= (aHeight - theSide) / 2;
}

CGImageRef DeepFieldCreatePyramidPart(
	DeepFieldPyramid	*aPyramid,
	unsigned int		aLeft,
	unsigned int		aTop,
	unsigned int		aSide,
	unsigned int		aMinPixels)
{
	unsigned int	theLevel,
					n,
					c,
					r,
					c0,
					c1,
					r0,
					r1,
					theColumns,
					theRows;
	double			f,
					x0,
					y0,
					w,
					h;
	CGColorSpaceRef	theSpace;
	CGContextRef	theContext;
	CGImageRef		theTile,
					thePart;

	if (aPyramid == nil || ! [aPyramid isPrepared] || aSide == 0
	 || aLeft + aSide > [aPyramid width] || aTop + aSide > [aPyramid height])
		return NULL;

	//	the coarsest level at which the part still has aMinPixels pixels across
	theLevel = 0;
	while (theLevel + 1 < [aPyramid numLevels]
		&& aSide * ((double) [aPyramid widthOfLevel:theLevel + 1] / [aPyramid width]) >= aMinPixels)
		theLevel++;
	f	= (double) [aPyramid widthOfLevel:theLevel] / [aPyramid width];	//	the level's pixels per image pixel
	n	= (unsigned int) fmax(ceil(aSide * f), 1.0);
	x0	= aLeft * f;
	y0	= aTop  * f;

	theSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	theContext	= CGBitmapContextCreate(NULL, n, n, 8, 0, theSpace, (CGBitmapInfo) kCGImageAlphaPremultipliedLast);
	CGColorSpaceRelease(theSpace);
	if (theContext == NULL)
		return NULL;
	CGContextSetRGBFillColor(theContext, 0.0, 0.0, 0.0, 1.0);
	CGContextFillRect(theContext, CGRectMake(0.0, 0.0, n, n));

	theColumns	= ([aPyramid widthOfLevel:theLevel]  + DEEP_FIELD_TILE_SIZE - 1) / DEEP_FIELD_TILE_SIZE;
	theRows		= ([aPyramid heightOfLevel:theLevel] + DEEP_FIELD_TILE_SIZE - 1) / DEEP_FIELD_TILE_SIZE;
	c0 = (unsigned int) fmin(floor(x0 / DEEP_FIELD_TILE_SIZE), theColumns - 1);
	c1 = (unsigned int) fmin(floor((x0 + n - 1.0) / DEEP_FIELD_TILE_SIZE), theColumns - 1);
	r0 = (unsigned int) fmin(floor(y0 / DEEP_FIELD_TILE_SIZE), theRows - 1);
	r1 = (unsigned int) fmin(floor((y0 + n - 1.0) / DEEP_FIELD_TILE_SIZE), theRows - 1);
	for (r = r0; r <= r1; r++)
	{
		for (c = c0; c <= c1; c++)
		{
			theTile = [aPyramid copyTileAtLevel:theLevel column:c row:r load:true];
			if (theTile == NULL)
				continue;	//	(left black)
			w = CGImageGetWidth (theTile);
			h = CGImageGetHeight(theTile);
			//	the tile's top left corner, in the part's pixels counted down from its top, and the context's y up
			CGContextDrawImage(theContext,
				CGRectMake(c * (double) DEEP_FIELD_TILE_SIZE - x0, n - (r * (double) DEEP_FIELD_TILE_SIZE - y0) - h, w, h),
				theTile);
			CGImageRelease(theTile);
		}
	}
	thePart = CGBitmapContextCreateImage(theContext);
	CGContextRelease(theContext);
	return thePart;
}

static CGPoint IconCornerPoint(
	int		aCorner,	//	0 top right, 1 bottom right, 2 bottom left, 3 top left
	double	u,			//	in units of the radius:  the distance from the edge that follows the corner,
	double	v,			//		and from the edge that comes before it
	double	x0,
	double	y0,
	double	x1,
	double	y1,
	double	r)
{
	//	(y counted down, as in make_icon.py)
	switch (aCorner)
	{
		case 0:		return CGPointMake(x1 - u * r, y0 + v * r);
		case 1:		return CGPointMake(x1 - v * r, y1 - u * r);
		case 2:		return CGPointMake(x0 + u * r, y1 - v * r);
		default:	return CGPointMake(x0 + v * r, y0 + u * r);
	}
}

static CGMutablePathRef CreateIconShape(
	double	x0,
	double	y0,
	double	x1,
	double	y1,
	double	r)
{
	//	A rounded square with continuous corners, as macOS draws its icons since version 11:  each corner is
	//	the curves that make_icon.py samples (Apple's continuous corner, as published for UIBezierPath's
	//	rounded rectangle, made symmetric about the diagonal), here drawn as the curves themselves.
	static const double	a[4][2]	= {{1.52866483, 0.0}, {1.08849323, 0.0}, {0.86840689, 0.0}, {0.66993427, 0.06549600}},
						b[4][2]	= {{0.63149399, 0.07491100}, {0.37282392, 0.16905899}, {0.16905899, 0.37282392}, {0.07491100, 0.63149399}};
	CGMutablePathRef	thePath	= CGPathCreateMutable();
	CGPoint				p,
						q,
						s;
	int					k;

	for (k = 0; k < 4; k++)
	{
		p = IconCornerPoint(k, a[0][0], a[0][1], x0, y0, x1, y1, r);
		if (k == 0)
			CGPathMoveToPoint(thePath, NULL, p.x, p.y);
		else
			CGPathAddLineToPoint(thePath, NULL, p.x, p.y);
		p = IconCornerPoint(k, a[1][0], a[1][1], x0, y0, x1, y1, r);
		q = IconCornerPoint(k, a[2][0], a[2][1], x0, y0, x1, y1, r);
		s = IconCornerPoint(k, a[3][0], a[3][1], x0, y0, x1, y1, r);
		CGPathAddCurveToPoint(thePath, NULL, p.x, p.y, q.x, q.y, s.x, s.y);
		s = IconCornerPoint(k, b[0][0], b[0][1], x0, y0, x1, y1, r);
		CGPathAddLineToPoint(thePath, NULL, s.x, s.y);
		p = IconCornerPoint(k, b[1][0], b[1][1], x0, y0, x1, y1, r);
		q = IconCornerPoint(k, b[2][0], b[2][1], x0, y0, x1, y1, r);
		s = IconCornerPoint(k, b[3][0], b[3][1], x0, y0, x1, y1, r);
		CGPathAddCurveToPoint(thePath, NULL, p.x, p.y, q.x, q.y, s.x, s.y);
		//	the first curve again, mirrored about the diagonal and run backward
		s = IconCornerPoint(k, a[3][1], a[3][0], x0, y0, x1, y1, r);
		CGPathAddLineToPoint(thePath, NULL, s.x, s.y);
		p = IconCornerPoint(k, a[2][1], a[2][0], x0, y0, x1, y1, r);
		q = IconCornerPoint(k, a[1][1], a[1][0], x0, y0, x1, y1, r);
		s = IconCornerPoint(k, a[0][1], a[0][0], x0, y0, x1, y1, r);
		CGPathAddCurveToPoint(thePath, NULL, p.x, p.y, q.x, q.y, s.x, s.y);
	}
	CGPathCloseSubpath(thePath);
	return thePath;
}

CGImageRef DeepFieldCreateIconImage(
	CGImageRef	aPicture)
{
	double				n	= DEEP_FIELD_ICON_CANVAS,
						m	= 0.5 * (DEEP_FIELD_ICON_CANVAS - DEEP_FIELD_ICON_BODY);
	CGColorSpaceRef		theSpace;
	CGContextRef		c;
	CGMutablePathRef	theShape;
	CGColorRef			theShadowColor;
	CGImageRef			theIcon;

	if (aPicture == NULL)
		return NULL;
	theSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	c			= CGBitmapContextCreate(NULL, DEEP_FIELD_ICON_CANVAS, DEEP_FIELD_ICON_CANVAS, 8, 0, theSpace,
										(CGBitmapInfo) kCGImageAlphaPremultipliedLast);
	if (c == NULL)
	{
		CGColorSpaceRelease(theSpace);
		return NULL;
	}
	CGContextClearRect(c, CGRectMake(0.0, 0.0, n, n));
	CGContextTranslateCTM(c, 0.0, n);	//	y down, as in make_icon.py
	CGContextScaleCTM(c, 1.0, -1.0);
	theShape = CreateIconShape(m, m, n - m, n - m, ICON_RADIUS);

	//	the shadow:  the shape's, moved down and blurred, under the shape filled with black
	//	(a shadow's offset is in the context's own space, whose y goes up, whatever the transform)
	CGFloat	theShadowComponents[4]	= {0.0, 0.0, 0.0, ICON_SHADOW_ALPHA};
	theShadowColor = CGColorCreate(theSpace, theShadowComponents);
	CGContextSaveGState(c);
	CGContextSetShadowWithColor(c, CGSizeMake(0.0, -ICON_SHADOW_OFFSET), ICON_SHADOW_BLUR, theShadowColor);
	CGContextAddPath(c, theShape);
	CGContextSetRGBFillColor(c, 0.0, 0.0, 0.0, 1.0);
	CGContextFillPath(c);
	CGContextRestoreGState(c);
	CGColorRelease(theShadowColor);
	CGColorSpaceRelease(theSpace);

	//	the picture, in the shape (drawn upright:  the image's own y goes up)
	CGContextSaveGState(c);
	CGContextAddPath(c, theShape);
	CGContextClip(c);
	CGContextTranslateCTM(c, m, m + DEEP_FIELD_ICON_BODY);
	CGContextScaleCTM(c, 1.0, -1.0);
	CGContextSetInterpolationQuality(c, kCGInterpolationHigh);
	CGContextDrawImage(c, CGRectMake(0.0, 0.0, DEEP_FIELD_ICON_BODY, DEEP_FIELD_ICON_BODY), aPicture);
	CGContextRestoreGState(c);

	//	a thin light line just inside the edge, so that a dark icon keeps its shape on a dark background
	CGContextSaveGState(c);
	CGContextAddPath(c, theShape);
	CGContextClip(c);
	CGContextAddPath(c, theShape);
	CGContextSetRGBStrokeColor(c, 1.0, 1.0, 1.0, ICON_EDGE_ALPHA);
	CGContextSetLineWidth(c, 2.0 * ICON_EDGE_WIDTH);	//	(the half outside the shape is clipped away)
	CGContextStrokePath(c);
	CGContextRestoreGState(c);

	theIcon = CGBitmapContextCreateImage(c);
	CGContextRelease(c);
	CGPathRelease(theShape);
	return theIcon;
}

static bool DeepFieldIsPresent(const DeepFieldInfo *aField)
{
	return [[DeepFieldLibrary sharedLibrary] pathForField:aField] != nil;
}

@implementation DeepFieldProgramIcon
{
	NSString			*itsShownFieldKey;	//	the field that the Deep Field window shows (nil before it opens)
	DeepFieldPyramid	*itsShownPyramid;	//	and its prepared image, when the window has one
	NSUInteger			itsRequest;			//	the latest icon asked for, so that a stale one is dropped
	BOOL				itsFieldPictureShown;	//	the Dock shows a field's picture (Same as the Deep Field Window)
}

+ (DeepFieldProgramIcon *)sharedIcon
{
	static DeepFieldProgramIcon	*theIcon	= nil;
	static dispatch_once_t		theOnce;

	dispatch_once(&theOnce, ^{ theIcon = [[DeepFieldProgramIcon alloc] init]; });
	return theIcon;
}

- (NSString *)choice
{
	NSString	*theChoice	= [[NSUserDefaults standardUserDefaults] stringForKey:kPrefProgramIcon];

	return [@[DeepFieldIconHubble, DeepFieldIconGLIMPSE, DeepFieldIconRoman, DeepFieldIconMatch] containsObject:theChoice] ?
				theChoice : DEEP_FIELD_BUILT_IN_ICON;
}

- (void)addItemsToMenu:(NSMenu *)aMenu
{
	//	(The pictures' credits are in the Read Me, under The program's icon.  Up to version 6.3.14 they were in
	//	these items' tips too.)
	NSArray<NSArray<NSString *> *>	*theChoices	=
	@[
		@[DeepFieldIconHubble,	@"Hubble Ultra Deep Field",
			@"Shows a part of the Hubble Ultra Deep Field as the program's icon in the Dock. The Read Me gives the picture's credit."],
		@[DeepFieldIconGLIMPSE,	@"Webb\u2019s GLIMPSE Field",
			@"Shows the center of Webb's GLIMPSE field, the deepest of the program's fields, as its icon in the Dock. The Read Me gives the picture's credit."],
		@[DeepFieldIconRoman,	@"Roman\u2019s Deep Field",
			@"Shows a part of Roman's deep field of Abell 3128 as the program's icon in the Dock. The Read Me gives the picture's credit."],
	];
	NSMenuItem	*theItem;

	for (NSArray<NSString *> *theChoice in theChoices)
	{
		theItem = [[NSMenuItem alloc] initWithTitle:([theChoice[0] isEqualToString:DEEP_FIELD_BUILT_IN_ICON] ?
									[theChoice[1] stringByAppendingString:@" (Built In)"] : theChoice[1])
							action:@selector(chooseIcon:) keyEquivalent:@""];
		[theItem setTarget:self];
		[theItem setRepresentedObject:theChoice[0]];
		[theItem setExplanation:theChoice[2]];
		[aMenu addItem:theItem];
	}
	[aMenu addItem:[NSMenuItem separatorItem]];
	theItem = [[NSMenuItem alloc] initWithTitle:@"Same as the Deep Field Window" action:@selector(chooseIcon:) keyEquivalent:@""];
	[theItem setTarget:self];
	[theItem setRepresentedObject:DeepFieldIconMatch];
	[theItem setExplanation:@"Shows a part of the field that the Deep Field window shows as the program's icon in the Dock. It follows the window once a field's picture is prepared."];
	[aMenu addItem:theItem];
}

- (BOOL)validateMenuItem:(NSMenuItem *)anItem
{
	NSString	*theChoice;

	if ([anItem action] == @selector(chooseIcon:))
	{
		theChoice = [anItem representedObject];
		[anItem setState:([theChoice isEqual:[self choice]] ? NSControlStateValueOn : NSControlStateValueOff)];
		//	A program built with Xcode lacks the folder Program Icons (build-mac.sh copies it):  its pictures' items are dimmed.
		if ([theChoice isEqual:DeepFieldIconGLIMPSE] || [theChoice isEqual:DeepFieldIconRoman])
			return [[NSBundle mainBundle] pathForResource:theChoice ofType:@"png" inDirectory:@"Program Icons"] != nil;
	}
	return YES;
}

- (void)chooseIcon:(id)sender
{
	NSString	*theChoice	= ([sender respondsToSelector:@selector(representedObject)] ? [sender representedObject] : nil);

	if ( ! [theChoice isKindOfClass:[NSString class]] )
		return;
	[[NSUserDefaults standardUserDefaults] setObject:theChoice forKey:kPrefProgramIcon];
	[self applySavedChoice];
}

- (void)applySavedChoice
{
	NSString	*theChoice	= [self choice];

	itsRequest++;	//	a field's picture still being made is no longer wanted
	if ([theChoice isEqualToString:DeepFieldIconMatch])
		[self showFieldPicture];
	else
	{
		itsFieldPictureShown = NO;
		[self showIcon:theChoice];
	}
}

- (void)fieldShown:(const DeepFieldInfo *)aField pyramid:(DeepFieldPyramid *)aPyramid
{
	itsShownFieldKey	= (aField != NULL ? @(aField->itsKey) : nil);
	itsShownPyramid		= aPyramid;
	if ([[self choice] isEqualToString:DeepFieldIconMatch])
		[self applySavedChoice];
}

- (void)setIconImage:(NSImage *)anImage
{
	[NSApp setApplicationIconImage:anImage];	//	nil:  the icon built into the program
	_iconsShown++;
}

- (void)showIcon:(NSString *)aName
{
	NSString	*thePath;

	if ([aName isEqualToString:DEEP_FIELD_BUILT_IN_ICON])
	{
		[self setIconImage:nil];	//	the program's own AppIcon.icns, with all its sizes
		return;
	}
	thePath = [[NSBundle mainBundle] pathForResource:aName ofType:@"png" inDirectory:@"Program Icons"];
	[self setIconImage:(thePath != nil ? [[NSImage alloc] initWithContentsOfFile:thePath] : nil)];
}

- (void)showFieldPicture
{
	NSUserDefaults		*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSString			*theKey,
						*theIcon,
						*thePath;
	const DeepFieldInfo	*theField;
	DeepFieldPyramid	*thePyramid;
	NSUInteger			theRequest		= itsRequest;
	__weak DeepFieldProgramIcon	*theSelf	= self;

	//	the field shown, or, before the Deep Field window opens, the field it will open on
	theKey = itsShownFieldKey;
	if (theKey == nil)
		theKey = DeepFieldOpeningKey([theDefaults stringForKey:kPrefOpeningField],
									 [theDefaults stringForKey:kPrefDeepField],
									 ^bool(const DeepFieldInfo *aField) { return DeepFieldIsPresent(aField); });
	theField = DeepFieldWithKey(theKey);
	if (theField == NULL)
	{
		itsFieldPictureShown = NO;
		[self setIconImage:nil];
		return;
	}
	theIcon = DeepFieldIconOfField(theField->itsKey);
	if (theIcon != nil)
	{
		itsFieldPictureShown = YES;
		[self showIcon:theIcon];
		return;
	}

	if (itsShownPyramid != nil && [theKey isEqualToString:itsShownFieldKey])
		thePyramid = itsShownPyramid;
	else
	{
		thePath		= [[DeepFieldLibrary sharedLibrary] pathForField:theField];
		thePyramid	= (thePath != nil ? [[DeepFieldPyramid alloc] initWithField:theField imagePath:thePath
														cacheFolder:[[DeepFieldLibrary sharedLibrary] cacheFolder]] : nil);
	}
	if (thePyramid == nil || ! [thePyramid isPrepared])
	{
		//	Until the window has prepared the field's image, the Dock keeps the picture of the field shown
		//	before, or shows the built-in icon in place of an icon chosen from the menu.
		if ( ! itsFieldPictureShown )
			[self setIconImage:nil];
		return;
	}

	//	the picture from the prepared tiles, away from the main thread
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0),
	^{
		unsigned int	x,
						y,
						s;
		CGImageRef		thePart,
						theImage;
		NSImage			*theIconImage	= nil;

		DeepFieldIconPart([thePyramid width], [thePyramid height], &x, &y, &s);
		thePart = DeepFieldCreatePyramidPart(thePyramid, x, y, s, DEEP_FIELD_ICON_BODY);
		theImage = DeepFieldCreateIconImage(thePart);
		if (theImage != NULL)
			theIconImage = [[NSImage alloc] initWithCGImage:theImage size:NSMakeSize(DEEP_FIELD_ICON_CANVAS / 2, DEEP_FIELD_ICON_CANVAS / 2)];
		if (thePart != NULL)
			CGImageRelease(thePart);
		if (theImage != NULL)
			CGImageRelease(theImage);
		dispatch_async(dispatch_get_main_queue(),
		^{
			DeepFieldProgramIcon	*theIconObject	= theSelf;

			if (theIconObject == nil || theIconObject->itsRequest != theRequest || theIconImage == nil)
				return;
			theIconObject->itsFieldPictureShown = YES;
			[theIconObject setIconImage:theIconImage];
		});
	});
}

@end


#pragma mark - the viewer mode (since version 6.2.2)

bool DeepFieldZoomLimits(
	double	anImageWidth,		//	pixels
	double	anImageHeight,
	double	aViewWidth,			//	points
	double	aViewHeight,
	double	aBackingScale,		//	screen pixels per point
	double	*aMinPointsPerPixel,
	double	*aMaxPointsPerPixel)
{
	//	From half the scale at which the whole image fits the view, so that a zoom out can show it small,
	//	to DEEP_FIELD_MAX_SCREEN_PIXELS screen pixels per image pixel, or to the whole image's fit if that is
	//	closer still (a small image in a large view).
	double	b	= (aBackingScale > 0.0 && isfinite(aBackingScale) ? aBackingScale : 1.0),
			theFit;

	if ( ! (anImageWidth > 0.0 && anImageHeight > 0.0 && aViewWidth > 0.0 && aViewHeight > 0.0) )
		return false;
	theFit = fmin(aViewWidth / anImageWidth, aViewHeight / anImageHeight);
	*aMinPointsPerPixel	= 0.5 * theFit;
	*aMaxPointsPerPixel	= fmax(DEEP_FIELD_MAX_SCREEN_PIXELS / b, theFit);
	return true;
}

double DeepFieldZoomStep(
	double	aPointsPerPixel,
	double	aSpeed,				//	doublings per second:  above 0 in, below 0 out
	double	aSeconds,
	double	aMin,
	double	aMax,
	bool	*aLimitReached)		//	the step reached the limit it zooms toward, or began beyond it
{
	double	s	= aPointsPerPixel * exp2(aSpeed * fmax(aSeconds, 0.0));

	*aLimitReached = false;
	if (aSpeed > 0.0 && s >= aMax)
	{
		s = fmax(aMax, aPointsPerPixel);	//	(a scale already beyond the limit stays as it is)
		*aLimitReached = true;
	}
	else
	if (aSpeed < 0.0 && s <= aMin)
	{
		s = fmin(aMin, aPointsPerPixel);
		*aLimitReached = true;
	}
	return s;
}

NSPoint DeepFieldCenterKeeping(
	NSPoint	anImagePoint,		//	image pixels, x to the right and y down
	NSPoint	aViewPoint,			//	where it is to stay, in the view's points
	NSPoint	aViewMiddle,
	double	aPointsPerPixel)	//	the new scale
{
	//	The inverse of -viewPointOfImagePoint: for the center:  x_view = x_mid + (x - c_x) s and
	//	y_view = y_mid - (y - c_y) s.
	return NSMakePoint(anImagePoint.x - (aViewPoint.x - aViewMiddle.x) / aPointsPerPixel,
					   anImagePoint.y + (aViewPoint.y - aViewMiddle.y) / aPointsPerPixel);
}
