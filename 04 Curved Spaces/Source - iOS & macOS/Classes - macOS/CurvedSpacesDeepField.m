//	CurvedSpacesDeepField.m
//
//	Added December 2026 (version 6.1, step 9):  the Deep Field window and its downloads
//	(see CurvedSpacesDeepField.h).
//
//	Copyright 2026 by Thomas Miller, as part of Curved Spaces Deep Tiling, a modification of
//	Jeff Weeks' Curved Spaces;  GNU General Public License, version 2 or later.

#import "CurvedSpacesDeepField.h"
#import "CurvedSpaces-Common.h"		//	MIN_FIELD_OF_VIEW and DEFAULT_FIELD_OF_VIEW
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>	//	the open panel of images opened from files
#import <CommonCrypto/CommonDigest.h>
#include <fcntl.h>					//	open()
#include <unistd.h>					//	pread() and close()


//	The fields, from deep_fields_v61.csv (version 6.1, step 5):  their sizes in pixels, their scales in
//	arcseconds per pixel, their credits and their terms of use.  The images' scales and orientations
//	come from the releases' own figures (see the Read Me).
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
		46200, 15400, 0, 0},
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
	{"COSMOS-Web_2025",
		"COSMOS-Web, a massive galaxy group (2025)",
		"COSMOS-Web field, most massive galaxy group (Picture of the Month)",
		"Webb", "NIRCam (with Hubble infrared data)", "April 29, 2025", "COSMOS-Web_2025.jpg",
		"",
		"https://esawebb.org/images/potm2504a/",
		"",
		"ESA/Webb, NASA & CSA, G. Gozaliasl, A. Koekemoer, M. Franco, and the COSMOS-Web team",
		"CC BY 4.0 (ESA/Webb); show the credit clearly and visibly.",
		12882, 12882, 0.0300, -20.0, 67.40, DeepFieldManual,
		12882, 12882, 0, 0},
	{"MIDIS_HUDF_2025",
		"MIDIS, in the Hubble Ultra Deep Field (2025)",
		"MIRI Deep Imaging Survey (MIDIS) region of the HUDF (Picture of the Month)",
		"Webb", "MIRI and NIRCam", "August 1, 2025", "MIDIS_HUDF_2025.tif",
		"",
		"https://esawebb.org/images/potm2507a/",
		"",
		"ESA/Webb, NASA & CSA, G. Östlin, P. G. Perez-Gonzalez, J. Melinder, the JADES Collaboration, the MIDIS collaboration, M. Zamani (ESA/Webb)",
		"CC BY 4.0 (ESA/Webb); show the credit clearly and visibly.",
		2104, 1781, 0.0601, 63.8, 21.50, DeepFieldManual,
		2104, 1781, 0, 0}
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
		return [NSString stringWithFormat:@"The image is %u \u00D7 %u pixels, but %s is %u \u00D7 %u.",
					theWidth, theHeight, aField->itsName, aField->itsFileWidthPx, aField->itsFileHeightPx];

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
	double						x;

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

NSString *DeepFieldReadSkyCenter(
	NSString		*aPath,
	unsigned int	aWidth,		//	the image's size in pixels
	unsigned int	aHeight,
	double			*aRA,		//	output, the image's center, degrees (ICRS or J2000), NAN if not known
	double			*aDec)		//	output
{
	//	Where the image's center is on the sky, from its AVM tags:  Spatial.ReferenceValue at
	//	Spatial.ReferencePixel, and the CD matrix (see SpatialMatrix()).  Pixel coordinates are FITS's,
	//	from (1, 1) at the center of the bottom left pixel, in the tagged image;  the image's center is
	//	the tagged image's center also in a resized copy.
	NSDictionary		*theTags	= ImageTags(aPath);
	NSString			*theError;
	NSArray<NSNumber *>	*theValue,
						*thePixel,
						*theDimension;
	id					theFrame,
						theProjection;
	double				m[4],
						k,
						w,
						h,
						dx,
						dy;

	*aRA	= NAN;
	*aDec	= NAN;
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

	w	= (theDimension != nil ? [theDimension[0] doubleValue] : aWidth);
	h	= (theDimension != nil ? [theDimension[1] doubleValue] : aHeight);
	dx	= 0.5 * (w + 1.0) - [thePixel[0] doubleValue];
	dy	= 0.5 * (h + 1.0) - [thePixel[1] doubleValue];
	DeepFieldSkyFromPlane([theValue[0] doubleValue], [theValue[1] doubleValue],
		m[0] * dx + m[1] * dy, m[2] * dx + m[3] * dy, aRA, aDec);
	if ( ! (isfinite(*aRA) && isfinite(*aDec)) )
	{
		*aRA	= NAN;
		*aDec	= NAN;
		return @"The file's tags for its place on the sky couldn't be read.";
	}
	return nil;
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
//	hips2fits service, at the place typed as coordinates or found by name with its Sesame service.
//	The picture is a gnomonic (TAN) projection, like the main view, with north up.

//	The servers, which the tests may point to folders of their own (file URLs).
NSString	*gDeepFieldSkyMapServer	= @"https://alasky.cds.unistra.fr",
			*gDeepFieldNameServer	= @"https://cds.unistra.fr";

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

NSURL *DeepFieldSesameURL(
	NSString	*aName)
{
	//	Sesame's plain-text answer from all of its databases (A:  SIMBAD, NED and VizieR), whose line
	//	"%J ra dec = ..." gives the position in degrees, as astropy asks it (SkyCoord.from_name()).
	return [NSURL URLWithString:[NSString stringWithFormat:@"%@/cgi-bin/nph-sesame/A?%@", gDeepFieldNameServer, QueryText(aName)]];
}

bool DeepFieldReadSesameAnswer(
	NSString	*anAnswer,
	double		*aRA,	//	output, degrees
	double		*aDec)	//	output
{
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

- (void)load:(NSURL *)aURL then:(void (^)(NSData *aData, NSInteger aStatus, NSString *anError))aNext
{
	//	The answer at aURL, on the main queue:  its bytes and HTTP status, or why there's none.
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

	[_requested addObject:aURL];
	if (_loader != nil)
	{
		_loader(aURL, theDone);
		return;
	}
	if (itsSession == nil)
	{
		theConfiguration = [NSURLSessionConfiguration ephemeralSessionConfiguration];
		[theConfiguration setTimeoutIntervalForRequest:120.0];	//	a large cutout takes CDS a while
		itsSession = [NSURLSession sessionWithConfiguration:theConfiguration];
	}
	itsTask = [itsSession dataTaskWithURL:aURL completionHandler:^(NSData *aData, NSURLResponse *aResponse, NSError *anError)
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
	//	A name, found by Sesame, which asks SIMBAD, NED and VizieR.
	[self status:[NSString stringWithFormat:@"Finding “%@” with Sesame…", _place]];
	[self load:DeepFieldSesameURL(_place) then:^(NSData *aData, NSInteger aStatus, NSString *anError)
	{
		double	theRA,
				theDec;

		if (anError != nil || aStatus != 200)
			[self finish:[NSString stringWithFormat:@"Sesame, CDS's service that finds places by name, couldn't be reached (%@).  "
													@"Type the place's coordinates instead, or try again later.",
													anError != nil ? anError : [NSString stringWithFormat:@"HTTP status %ld", (long) aStatus]]];
		else
		if ( ! DeepFieldReadSesameAnswer([[NSString alloc] initWithData:aData encoding:NSUTF8StringEncoding], &theRA, &theDec) )
			[self finish:[NSString stringWithFormat:@"Sesame found no place called “%@”.  "
													@"Check its spelling (such as M 51, NGC 1365 or Abell 2744), or type its coordinates.", self->_place]];
		else
		{
			self->_ra	= theRA;
			self->_dec	= theDec;
			[self readRecord];
		}
	}];
}

- (void)readRecord
{
	//	The map's record, for its title and credit, and to know that the map exists.  A record that
	//	can't be had isn't an error:  hips2fits answers for itself.
	[self status:@"Reading the sky map's record at CDS…"];
	[self load:DeepFieldSkyMapRecordURL(_map) then:^(NSData *aData, NSInteger aStatus, NSString *anError)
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
	[self load:DeepFieldCutoutURL(_map, _ra, _dec, _fieldOfView, _width, _height) then:^(NSData *aData, NSInteger aStatus, NSString *anError)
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
	double					theRA,
							theDec;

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
		[itsTiles setTotalCostLimit:(NSUInteger) 768 << 20];	//	768 MB of decoded tiles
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

- (NSString *)tilePathForLevel:(unsigned int)aLevel column:(unsigned int)aColumn row:(unsigned int)aRow
{
	return [_folder stringByAppendingPathComponent:[NSString stringWithFormat:@"L%u/%u_%u.png", aLevel, aColumn, aRow]];
}

- (NSString *)prepareWithProgress:(void (^)(double aFraction))aProgress cancelled:(bool (^)(void))aCancelled
{
	NSString	*theError;

	//	One preparation at a time in the whole program:  a cancelled one cleans up before the next begins,
	//	even when the next is the same field's (in another pyramid, made after the library changed), and
	//	two large images are never decoded at once.  (Until step A of the image-viewer plan, December
	//	2026, the lock was each pyramid's own.)
	[PreparationLock() lock];
	if ( ! itsPreparedFlag )
		itsPreparedFlag = [self readRecord];	//	(prepared meanwhile by another pyramid)
	theError = [self prepareLockedWithProgress:aProgress cancelled:aCancelled];
	[PreparationLock() unlock];
	return theError;
}

- (NSString *)prepareLockedWithProgress:(void (^)(double aFraction))aProgress cancelled:(bool (^)(void))aCancelled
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
	NSDictionary		*theOptions,
						*theProperties;
	bool				theJPEGFlag;

	if (itsPreparedFlag)
		return nil;

	//	The memory that the preparation takes, which may be at most 60% of the Mac's:  6 bytes a pixel,
	//	twice that for a JPEG image (copied, below) and for one of 16 bits a channel.  An image is decoded
	//	at 4 bytes a pixel, but the peaks measured are higher:  5.3 to 7.7 bytes a pixel for the CEERS
	//	full mosaic (see the Read Me), and 1.4 times 4 bytes a pixel when macOS's own sips decoded
	//	Roman's TIFF image of Orion (December 2026, on a MacBook Pro with 64 GB).  Until step A of the
	//	image-viewer plan (December 2026) the estimate was 4 bytes a pixel.
	theSource = CGImageSourceCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:itsImagePath], NULL);
	if (theSource == NULL || CGImageSourceGetCount(theSource) < 1)
	{
		if (theSource != NULL)
			CFRelease(theSource);
		return @"The image couldn't be read.";
	}
	theJPEGFlag		= (CGImageSourceGetType(theSource) != NULL
					&& CFStringCompare(CGImageSourceGetType(theSource), CFSTR("public.jpeg"), 0) == kCFCompareEqualTo);
	theProperties	= CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(theSource, 0, NULL));
	CFRelease(theSource);
	theBytes = 6.0 * itsField->itsFileWidthPx * (double) itsField->itsFileHeightPx
			 * (theJPEGFlag ? 2.0 : 1.0)
			 * ([theProperties[(__bridge NSString *) kCGImagePropertyDepth] intValue] > 8 ? 2.0 : 1.0);
	if (theBytes > 0.6 * (double) [[NSProcessInfo processInfo] physicalMemory])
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
		dispatch_apply(theColumns * theRows, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^(size_t k)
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


#pragma mark - the view

static const double	gScaleBarLengths[] = {0.05, 0.1, 0.2, 0.5, 1.0, 2.0, 5.0, 10.0, 15.0, 20.0, 30.0, 60.0, 120.0, 300.0,
										  600.0, 900.0, 1200.0, 1800.0, 3600.0, 7200.0, 18000.0, 36000.0};	//	arcseconds

@implementation DeepFieldView
{
	dispatch_queue_t	itsLoadQueue;
	NSMutableSet		*itsPending;	//	tiles being loaded (touched only on the main thread)
	NSPoint				itsLastDragPoint;
}

- (instancetype)initWithFrame:(NSRect)aFrame
{
	self = [super initWithFrame:aFrame];
	if (self != nil)
	{
		_pointsPerPixel	= 1.0;
		itsLoadQueue	= dispatch_queue_create("Deep field tiles", DISPATCH_QUEUE_SERIAL);
		itsPending		= [NSMutableSet set];
	}
	return self;
}

- (BOOL)isOpaque					{ return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)anEvent	{ return YES; }

- (void)setPyramid:(DeepFieldPyramid *)aPyramid
{
	_pyramid = aPyramid;
	[itsPending removeAllObjects];
	if (aPyramid != nil)
		_center = NSMakePoint(0.5 * [aPyramid width], 0.5 * [aPyramid height]);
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
	CGImageRef		theTile;

	//	The image and its tiles reach beyond the view, which since macOS 14 doesn't clip by itself.
	CGContextClipToRect(theContext, NSRectToCGRect(NSIntersectionRect(aDirtyRect, theBounds)));
	CGContextSetRGBFillColor(theContext, 0.0, 0.0, 0.0, 1.0);
	CGContextFillRect(theContext, NSRectToCGRect(aDirtyRect));

	if (p == nil || ! [p isPrepared] || ! (s > 0.0))
	{
		[self drawMessage:(_message != nil ? _message : @"")];
		return;
	}

	//	the whole image at the coarsest level, under the finer tiles until they've loaded
	theTop = [p numLevels] - 1;
	theTile = [p copyTileAtLevel:theTop column:0 row:0 load:true];
	if (theTile != NULL)
	{
		CGContextSetInterpolationQuality(theContext, kCGInterpolationHigh);
		CGContextDrawImage(theContext, [self viewRectOfImageRectX0:0.0 y0:0.0 x1:[p width] y1:[p height]], theTile);
		CGImageRelease(theTile);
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
					CGContextDrawImage(theContext,
						[self viewRectOfImageRectX0:(c * DEEP_FIELD_TILE_SIZE) / sx
												 y0:(r * DEEP_FIELD_TILE_SIZE) / sy
												 x1:(c * DEEP_FIELD_TILE_SIZE + CGImageGetWidth (theTile)) / sx
												 y1:(r * DEEP_FIELD_TILE_SIZE + CGImageGetHeight(theTile)) / sy],
						theTile);
					CGImageRelease(theTile);
				}
			}
		}
	}

	[self drawScaleBar];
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
	NSDictionary	*theAttributes	= @{NSFontAttributeName: [NSFont systemFontOfSize:14.0],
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

- (void)mouseDown:(NSEvent *)anEvent
{
	itsLastDragPoint = [self convertPoint:[anEvent locationInWindow] fromView:nil];
	if ([anEvent clickCount] == 2 && _pyramid != nil)	//	double-click:  the field's center back in the middle
		[self setCenter:NSMakePoint(0.5 * [_pyramid width], 0.5 * [_pyramid height])];
}

- (void)mouseDragged:(NSEvent *)anEvent
{
	NSPoint	p	= [self convertPoint:[anEvent locationInWindow] fromView:nil];

	if (_pyramid != nil && _pointsPerPixel > 0.0)
		[self setCenter:NSMakePoint(fmin(fmax(_center.x - (p.x - itsLastDragPoint.x) / _pointsPerPixel, 0.0), [_pyramid width]),
									fmin(fmax(_center.y + (p.y - itsLastDragPoint.y) / _pointsPerPixel, 0.0), [_pyramid height]))];
	itsLastDragPoint = p;
}

- (void)scrollWheel:(NSEvent *)anEvent
{
	//	Zooming here zooms the main view, so that both keep the same scale.
	[_host deepFieldScrollWheel:anEvent];
}

@end


#pragma mark - the window

#define DEEP_FIELD_TOP_BAR		40.0
#define DEEP_FIELD_BOTTOM_BAR	46.0
#define kPrefDeepField			@"DeepField.Field"

//	The items of the menu of fields that aren't fields (step A of the image-viewer plan).
#define kItemOpenImage			@"#OpenImageFile"
#define kItemScaleAndNorth		@"#ScaleAndNorth"
#define kItemRemoveImage		@"#RemoveImage"
#define kItemSkyCutout			@"#SkyCutout"		//	step B

//	What was asked for the last sky cutout.
#define kPrefCutoutMap			@"DeepField.CutoutMap"		//	the map's identifier
#define kPrefCutoutPlace		@"DeepField.CutoutPlace"
#define kPrefCutoutDegrees		@"DeepField.CutoutDegrees"	//	across the larger side
#define kPrefCutoutPixels		@"DeepField.CutoutPixels"	//	along the larger side

@interface DeepFieldLibrary (OpenedImages)
- (void)removePreparedImagesOfField:(const DeepFieldInfo *)aField except:(NSString *)aFolder;
@end

//	The controls of the sky cutout's question and of the sheet shown while CDS makes it (step B).
@interface DeepFieldCutoutDialog : NSObject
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
- (void)mapChosen:(id)sender;
- (void)cancel:(id)sender;
@end

@implementation DeepFieldCutoutDialog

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

@end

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
}

- (instancetype)initWithHost:(id<DeepFieldHost>)aHost
{
	NSView		*theContent;
	NSRect		theFrame	= NSMakeRect(0.0, 0.0, 720.0, 560.0);
	NSString	*theKey;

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
		[_window setContentMinSize:NSMakeSize(420.0, 300.0)];
		theContent = [_window contentView];

		_fieldPopUp = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(10.0, NSHeight(theFrame) - 34.0, 330.0, 28.0) pullsDown:NO];
		[_fieldPopUp setTarget:self];
		[_fieldPopUp setAction:@selector(fieldChosen:)];
		[_fieldPopUp setAutoresizingMask:NSViewMinYMargin];
		[_fieldPopUp setToolTip:@"The deep field to show, at the same angular scale as the main view."];
		[theContent addSubview:_fieldPopUp];

		itsMatchButton = [NSButton buttonWithTitle:@"Match Field of View" target:self action:@selector(matchFieldOfView:)];
		[itsMatchButton setFrame:NSMakeRect(346.0, NSHeight(theFrame) - 34.0, 160.0, 28.0)];
		[itsMatchButton setAutoresizingMask:NSViewMinYMargin];
		[itsMatchButton setToolTip:@"Sets the main view's field of view to the field's width, so that the field fills both views alike."];
		[theContent addSubview:itsMatchButton];

		itsDownloadsButton = [NSButton buttonWithTitle:@"Downloads\u2026" target:self action:@selector(showDownloads:)];
		[itsDownloadsButton setFrame:NSMakeRect(512.0, NSHeight(theFrame) - 34.0, 120.0, 28.0)];
		[itsDownloadsButton setAutoresizingMask:NSViewMinYMargin];
		[itsDownloadsButton setToolTip:@"Fields that aren't in this copy of the program:  download them, or add them from files."];
		[theContent addSubview:itsDownloadsButton];

		_fieldView = [[DeepFieldView alloc] initWithFrame:NSMakeRect(0.0, DEEP_FIELD_BOTTOM_BAR, NSWidth(theFrame),
												NSHeight(theFrame) - DEEP_FIELD_TOP_BAR - DEEP_FIELD_BOTTOM_BAR)];
		[_fieldView setAutoresizingMask:(NSViewWidthSizable | NSViewHeightSizable)];
		[_fieldView setHost:aHost];
		[theContent addSubview:_fieldView];

		_infoText = [NSTextField wrappingLabelWithString:@""];
		[_infoText setFrame:NSMakeRect(12.0, 4.0, NSWidth(theFrame) - 24.0, DEEP_FIELD_BOTTOM_BAR - 8.0)];
		[_infoText setFont:[NSFont systemFontOfSize:[NSFont smallSystemFontSize]]];
		[_infoText setTextColor:[NSColor secondaryLabelColor]];
		[_infoText setAutoresizingMask:NSViewWidthSizable];
		[_infoText setSelectable:YES];
		[theContent addSubview:_infoText];

		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(libraryChanged:)
													 name:DeepFieldLibraryChangedNotification object:nil];
		[self rebuildPopUp];
		theKey = [[NSUserDefaults standardUserDefaults] stringForKey:kPrefDeepField];
		[self chooseFieldWithKey:(DeepFieldWithKey(theKey) != NULL ? theKey : @"HUDF_2004")];
	}
	return self;
}

- (void)dealloc
{
	[[NSNotificationCenter defaultCenter] removeObserver:self];
	[itsTimer invalidate];
}

- (void)rebuildPopUp
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSMenuItem			*theItem;
	unsigned int		i;
	const DeepFieldInfo	*f;
	NSString			*theHeading;
	bool				theCutoutFlag;

	[_fieldPopUp removeAllItems];
	[_fieldPopUp setAutoenablesItems:NO];
	for (NSString *theTelescope in @[@"Hubble", @"Webb"])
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
									[NSString stringWithFormat:@"%s (not downloaded)", gDeepFields[i].itsName])
								 action:NULL keyEquivalent:@""];
			[theItem setRepresentedObject:@(gDeepFields[i].itsKey)];
			[theItem setIndentationLevel:1];
			[theItem setToolTip:[NSString stringWithFormat:@"%s.  %@, %.3f\u2033 per pixel.", gDeepFields[i].itsLongName,
									DeepFieldSizeText(&gDeepFields[i]), gDeepFields[i].itsArcsecPerPx]];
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
									[NSString stringWithFormat:@"%s (file not found)", f->itsName])
								 action:NULL keyEquivalent:@""];
			[theItem setRepresentedObject:theKey];
			[theItem setIndentationLevel:1];
			[theItem setToolTip:[NSString stringWithFormat:@"%s.  %@, %.4g\u2033 per pixel.", f->itsFile, DeepFieldSizeText(f), f->itsArcsecPerPx]];
			[[_fieldPopUp menu] addItem:theItem];
		}
	}
	[[_fieldPopUp menu] addItem:[NSMenuItem separatorItem]];
	theItem = [[NSMenuItem alloc] initWithTitle:@"Open Image File\u2026" action:NULL keyEquivalent:@""];
	[theItem setRepresentedObject:kItemOpenImage];
	[theItem setToolTip:@"Shows an image of your own (JPEG, TIFF, PNG or other) at the main view's scale."];
	[[_fieldPopUp menu] addItem:theItem];
	theItem = [[NSMenuItem alloc] initWithTitle:@"Sky Cutout\u2026" action:NULL keyEquivalent:@""];
	[theItem setRepresentedObject:kItemSkyCutout];
	[theItem setToolTip:@"A picture of any place on the sky, from a sky map at CDS (Euclid, Webb, Rubin, the Legacy Surveys or the Digitized Sky Survey), at the main view's scale."];
	[[_fieldPopUp menu] addItem:theItem];
	if (_field != NULL && _field->itsSource == DeepFieldOpened)
	{
		theCutoutFlag = ([theLibrary cutoutMapOfOpenedImage:@(_field->itsKey)] != nil);
		if ( ! theCutoutFlag )	//	(a cutout's scale and north are those asked for)
		{
			theItem = [[NSMenuItem alloc] initWithTitle:@"Scale and North of This Image\u2026" action:NULL keyEquivalent:@""];
			[theItem setRepresentedObject:kItemScaleAndNorth];
			[[_fieldPopUp menu] addItem:theItem];
		}
		theItem = [[NSMenuItem alloc] initWithTitle:(theCutoutFlag ? @"Remove This Cutout from the Menu" : @"Remove This Image from the Menu")
							action:NULL keyEquivalent:@""];
		[theItem setRepresentedObject:kItemRemoveImage];
		[theItem setToolTip:(theCutoutFlag ? @"Its file goes to the Trash." :
							 @"The file itself stays where it is;  only its prepared images are removed.")];
		[[_fieldPopUp menu] addItem:theItem];
	}
	[self selectFieldItem];
}

- (void)selectFieldItem
{
	for (NSMenuItem *theItem in [_fieldPopUp itemArray])
		if (_field != NULL && [[theItem representedObject] isEqual:@(_field->itsKey)])
			[_fieldPopUp selectItem:theItem];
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
	[_window setTitle:[NSString stringWithFormat:@"Deep Field:  %s", theField->itsName]];
	[_fieldView setArcsecPerPixel:theField->itsArcsecPerPx];
	[self refreshInfo];
	itsPreparation++;	//	any preparation under way is for another field

	thePath = [theLibrary pathForField:theField];
	if (thePath == nil)
	{
		[_fieldView setPyramid:nil];
		if (theField->itsSource == DeepFieldOpened)
			[_fieldView setMessage:[NSString stringWithFormat:@"The file of %s isn't where it was:\n%s\n\nChoose Open Image File\u2026 to open it again.",
									theField->itsName, theField->itsFile]];
		else
			[_fieldView setMessage:[NSString stringWithFormat:@"%s isn't in this copy of the program.\n\nChoose Downloads\u2026 to %@ it.",
									theField->itsName, theField->itsSource == DeepFieldManual ? @"add" : @"download"]];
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
			[_fieldView setMessage:[NSString stringWithFormat:@"The file of %s has changed since it was opened:\n%s\n\nChoose Open Image File\u2026 to open it again.",
									theField->itsName, theField->itsFile]];
			[self followMainView];
			return;
		}
	}
	if ([thePyramid isPrepared])
	{
		[_fieldView setMessage:nil];
		[_fieldView setPyramid:thePyramid];
	}
	else
	{
		[_fieldView setPyramid:nil];
		[_fieldView setMessage:@"Preparing the image for display\u2026"];
		[self prepare:thePyramid];
	}
	[self followMainView];
}

- (void)prepare:(DeepFieldPyramid *)aPyramid
{
	//	The first time a field is shown, its image is cut into tiles at each level
	//	(the larger images take some seconds), on a background thread.
	NSUInteger						thePreparation	= itsPreparation;
	__weak DeepFieldWindowController	*theController	= self;
	void							(^theFinish)(NSString *) =
	^(NSString *anError)
	{
		DeepFieldWindowController	*c	= theController;

		if (c == nil || c->itsPreparation != thePreparation)
			return;
		if (anError != nil)
			[c->_fieldView setMessage:[NSString stringWithFormat:@"The image couldn't be prepared:  %@", anError]];
		else
		{
			[c->_fieldView setMessage:nil];
			[c->_fieldView setPyramid:aPyramid];
			[c followMainView];
		}
	};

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
						[c->_fieldView setMessage:[NSString stringWithFormat:
							@"Preparing the image for display:  %d%%\n\n(only the first time it's shown)", p]];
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
				theMap = [NSString stringWithFormat:@"%s (%@)", gDeepFieldSkyMaps[i].itsName, theMap];
		[_infoText setStringValue:[NSString stringWithFormat:@"%s:  cut from the sky map %@ at %@, %u \u00D7 %u pixels.  %.4g\u2033 per pixel, %@, north up.\nCredit:  %s.  %s",
			_field->itsName, theMap, theCenter != nil ? theCenter : @"(place not known)", _field->itsWidthPx, _field->itsHeightPx,
			_field->itsArcsecPerPx, DeepFieldSizeText(_field), _field->itsCredit, _field->itsTerms]];
	}
	else
	if (_field->itsSource == DeepFieldOpened)
	{
		//	An image opened from a file:  the file, its size, scale and north (and center, when its tags give
		//	them), and its own credit and terms.
		theCredit	= (_field->itsCredit[0] != 0 ?
						[NSString stringWithFormat:@"\nCredit, as the file gives it:  %s.%@", _field->itsCredit,
							_field->itsTerms[0] != 0 ? [NSString stringWithFormat:@"  Terms:  %s", _field->itsTerms] : @""] :
						@"\nThe file gives no credit;  credit the image as its source asks.");
		[_infoText setStringValue:[NSString stringWithFormat:@"%s:  %s, %u \u00D7 %u pixels.  %.4g\u2033 per pixel (%@), %@;  %@%@.%@",
			_field->itsName, _field->itsFile, _field->itsWidthPx, _field->itsHeightPx,
			_field->itsArcsecPerPx, [theLibrary openedImageIsFromTags:theKey] ? @"from the file's tags" : @"as typed",
			DeepFieldSizeText(_field), DeepFieldNorthText(_field->itsNorthDegCCW, [theLibrary openedImageIsMirrored:theKey]),
			theCenter != nil ? [NSString stringWithFormat:@";  center %@", theCenter] : @"",
			theCredit]];
	}
	else
		[_infoText setStringValue:[NSString stringWithFormat:@"%s.  %s %s, released %s.  %.3f\u2033 per pixel, %@.\nCredit:  %s.  %s",
			_field->itsLongName, _field->itsTelescope, _field->itsInstrument, _field->itsReleased,
			_field->itsArcsecPerPx, DeepFieldSizeText(_field), _field->itsCredit, _field->itsTerms]];
	[_infoText setToolTip:[_infoText stringValue]];
	[self layOutBars];
}

- (void)layOutBars
{
	//	The information line below the field as tall as its text needs at the window's width,
	//	so that the credit shows whole, as its terms ask.
	NSRect	theContent	= [[_window contentView] bounds];
	double	theWidth	= NSWidth(theContent) - 24.0,
			theHeight;

	theHeight = ceil([[_infoText stringValue] boundingRectWithSize:NSMakeSize(theWidth, 1000.0)
							options:NSStringDrawingUsesLineFragmentOrigin attributes:@{NSFontAttributeName: [_infoText font]}].size.height);
	theHeight = fmax(theHeight + 10.0, DEEP_FIELD_BOTTOM_BAR);
	[_infoText setFrame:NSMakeRect(12.0, 4.0, theWidth, theHeight - 8.0)];
	[_fieldView setFrame:NSMakeRect(0.0, theHeight, NSWidth(theContent), fmax(NSHeight(theContent) - DEEP_FIELD_TOP_BAR - theHeight, 0.0))];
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

	if (itsHost == nil || _field == NULL)
		return;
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

	if (itsHost == nil || _field == NULL)
		return;
	theSize = [itsHost deepFieldMainViewSize];
	[itsHost deepFieldSetMainFieldOfView:DeepFieldMatchingFieldOfView(_field, theSize.width, theSize.height)];
	[_fieldView setCenter:NSMakePoint(0.5 * _field->itsWidthPx, 0.5 * _field->itsHeightPx)];
	[self followMainView];
}

- (void)showDownloads:(id)sender
{
	[[DeepFieldDownloadsController sharedController] showWindow];
}


#pragma mark images opened from files

//	Added December 2026 (step A of the image-viewer plan):  any image file, shown at the main view's scale
//	like the fields, from its tags' scale or from one typed once.

- (void)openImageFile:(id)sender
{
	NSOpenPanel	*theOpen	= [NSOpenPanel openPanel];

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
	[theAlert addButtonWithTitle:(aReason != nil ? @"Open" : @"OK")];
	[theAlert addButtonWithTitle:@"Cancel"];

	for (i = 0; i < 3; i++)
	{
		theLabel = [NSTextField labelWithString:@[@"Name:", @"Scale:", @"North:"][i]];
		[theLabel setAlignment:NSTextAlignmentRight];
		[theLabel setFrame:NSMakeRect(0.0, 72.0 - 34.0 * i, 56.0, 22.0)];
		[theView addSubview:theLabel];
	}
	theNameField = [NSTextField textFieldWithString:(*aName != nil ? *aName : @"")];
	[theNameField setFrame:NSMakeRect(62.0, 74.0, 350.0, 22.0)];
	[theView addSubview:theNameField];

	theScaleField = [NSTextField textFieldWithString:(*aScale > 0.0 ? [NSString stringWithFormat:@"%.6g", *aScale] : @"")];
	[theScaleField setFrame:NSMakeRect(62.0, 40.0, 110.0, 22.0)];
	[theScaleField setPlaceholderString:@"0.03"];
	[theView addSubview:theScaleField];
	theUnits = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(178.0, 37.0, 236.0, 28.0) pullsDown:NO];
	[theUnits addItemsWithTitles:@[@"arcseconds a pixel", @"arcminutes across its width", @"degrees across its width"]];
	[theView addSubview:theUnits];

	theNorthField = [NSTextField textFieldWithString:(isfinite(*aNorth) ? [NSString stringWithFormat:@"%.2f", *aNorth] : @"")];
	[theNorthField setFrame:NSMakeRect(62.0, 6.0, 110.0, 22.0)];
	[theNorthField setPlaceholderString:@"not known"];
	[theView addSubview:theNorthField];
	theLabel = [NSTextField labelWithString:@"degrees counterclockwise from up"];
	[theLabel setFrame:NSMakeRect(180.0, 6.0, 236.0, 22.0)];
	[theView addSubview:theLabel];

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
	double					theRA,
							theDec,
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
	[theAlert addButtonWithTitle:@"Cut Out"];
	[theAlert addButtonWithTitle:@"Cancel"];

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
	[theView addSubview:[d mapPopUp]];

	[d setIdentifierField:[NSTextField textFieldWithString:(theMapIndex == NUM_DEEP_FIELD_SKY_MAPS ? theMap : @"")]];
	[[d identifierField] setFrame:NSMakeRect(78.0, 108.0, 390.0, 22.0)];
	[[d identifierField] setPlaceholderString:@"such as CDS/P/PanSTARRS/DR1/color-z-zg-g"];
	[[d identifierField] setToolTip:@"The identifier of any sky map (HiPS) at CDS;  the list of them is at https://aladin.cds.unistra.fr/hips/list"];
	[theView addSubview:[d identifierField]];
	[d mapChosen:nil];

	[d setPlaceField:[NSTextField textFieldWithString:(thePlace != nil ? thePlace : @"")]];
	[[d placeField] setFrame:NSMakeRect(78.0, 74.0, 390.0, 22.0)];
	[[d placeField] setPlaceholderString:@"a name, such as M 51, or coordinates, such as 202.47 +47.20 or 13 29 52.7 +47 11 43"];
	[[d placeField] setToolTip:@"A name that SIMBAD, NED or VizieR knows (found by CDS's Sesame), or right ascension and declination (ICRS):  "
							   @"two numbers in degrees, or hours, minutes and seconds and degrees, minutes and seconds."];
	[theView addSubview:[d placeField]];

	[d setAngleField:[NSTextField textFieldWithString:[NSString stringWithFormat:@"%.4g", theDegrees >= 1.0 ? theDegrees : 60.0 * theDegrees]]];
	[[d angleField] setFrame:NSMakeRect(78.0, 40.0, 90.0, 22.0)];
	[theView addSubview:[d angleField]];
	[d setUnitsPopUp:[[NSPopUpButton alloc] initWithFrame:NSMakeRect(174.0, 37.0, 296.0, 28.0) pullsDown:NO]];
	[[d unitsPopUp] addItemsWithTitles:@[@"arcminutes across the larger side", @"degrees across the larger side"]];
	[[d unitsPopUp] selectItemAtIndex:(theDegrees >= 1.0 ? 1 : 0)];
	[theView addSubview:[d unitsPopUp]];

	[d setWidthField:[NSTextField textFieldWithString:[NSString stringWithFormat:@"%.0f", round(theWidth)]]];
	[[d widthField] setFrame:NSMakeRect(78.0, 6.0, 90.0, 22.0)];
	[theView addSubview:[d widthField]];
	theLabel = [NSTextField labelWithString:@"×"];
	[theLabel setFrame:NSMakeRect(172.0, 6.0, 14.0, 22.0)];
	[theView addSubview:theLabel];
	[d setHeightField:[NSTextField textFieldWithString:[NSString stringWithFormat:@"%.0f", round(theHeight)]]];
	[[d heightField] setFrame:NSMakeRect(188.0, 6.0, 90.0, 22.0)];
	[theView addSubview:[d heightField]];
	theLabel = [NSTextField labelWithString:@"wide by high, at most 50 million"];
	[theLabel setFrame:NSMakeRect(284.0, 6.0, 186.0, 22.0)];
	[theView addSubview:theLabel];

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
	NSWindow					*theSheet	= [[NSWindow alloc] initWithContentRect:NSMakeRect(0.0, 0.0, 420.0, 116.0)
													styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:YES];
	NSProgressIndicator			*theSpinner	= [[NSProgressIndicator alloc] initWithFrame:NSMakeRect(20.0, 70.0, 380.0, 20.0)];
	NSButton					*theCancel	= [NSButton buttonWithTitle:@"Cancel" target:d action:@selector(cancel:)];
	__weak DeepFieldWindowController	*theController	= self;

	[theSheet setReleasedWhenClosed:NO];
	[d setSheet:theSheet];
	[d setStatusText:[NSTextField labelWithString:@"Asking CDS…"]];
	[[d statusText] setFrame:NSMakeRect(20.0, 44.0, 380.0, 20.0)];
	[[d statusText] setLineBreakMode:NSLineBreakByTruncatingMiddle];
	[[theSheet contentView] addSubview:[d statusText]];
	[theSpinner setIndeterminate:YES];
	[theSpinner setStyle:NSProgressIndicatorStyleBar];
	[[theSheet contentView] addSubview:theSpinner];
	[theSpinner startAnimation:nil];
	[theCancel setFrame:NSMakeRect(310.0, 8.0, 96.0, 32.0)];
	[theCancel setKeyEquivalent:@"\033"];	//	the escape key
	[[theSheet contentView] addSubview:theCancel];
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
		[theAlert beginSheetModalForWindow:_window completionHandler:nil];
		return;
	}
	[self chooseFieldWithKey:[theLibrary addSkyCutoutAtPath:thePath name:theName width:[aRequest width] height:[aRequest height]
		arcsecPerPx:DeepFieldCutoutArcsecPerPixel([aRequest fieldOfView], [aRequest width], [aRequest height])
		centerRA:[aRequest ra] centerDec:[aRequest dec] map:[aRequest map] place:[aRequest place]
		credit:theCredit terms:@"This research made use of hips2fits, a service provided by CDS."]];
}

- (void)libraryChanged:(NSNotification *)aNotification
{
	[itsPyramids removeAllObjects];		//	a field's file may have come, gone or changed
	[self rebuildPopUp];
	if (_field != NULL && DeepFieldWithKey(@(_field->itsKey)) == NULL)
		[self chooseFieldWithKey:@"HUDF_2004"];			//	an image opened from a file, removed from the menu
	else
	if (_field != NULL && [_fieldView pyramid] == nil)
		[self chooseFieldWithKey:@(_field->itsKey)];	//	it may have arrived
	else
	if (_field != NULL && [[DeepFieldLibrary sharedLibrary] pathForField:_field] == nil)
		[self chooseFieldWithKey:@(_field->itsKey)];	//	or gone
}

- (void)showWindow
{
	NSSize	theViewSize,
			theScreenSize;

	if ( ! itsPlacedFlag )
	{
		//	At first the same size as the main view, as far as the screen allows.
		theViewSize		= (itsHost != nil ? [itsHost deepFieldMainViewSize] : NSMakeSize(720.0, 480.0));
		theScreenSize	= ([[NSScreen mainScreen] visibleFrame]).size;
		theViewSize.width	= fmin(fmax(theViewSize.width,  420.0), 0.9 * theScreenSize.width);
		theViewSize.height	= fmin(fmax(theViewSize.height, 214.0), 0.9 * theScreenSize.height - DEEP_FIELD_TOP_BAR - DEEP_FIELD_BOTTOM_BAR);
		[_window setContentSize:NSMakeSize(theViewSize.width, theViewSize.height + DEEP_FIELD_TOP_BAR + DEEP_FIELD_BOTTOM_BAR)];
		[self layOutBars];
		[itsHost deepFieldPlaceWindow:_window];
		itsPlacedFlag = true;
	}
	[_window makeKeyAndOrderFront:nil];
	[self followMainView];
	if (itsTimer == nil)
	{
		itsTimer = [NSTimer timerWithTimeInterval:0.1 target:self selector:@selector(timerFired:) userInfo:nil repeats:YES];
		[[NSRunLoop currentRunLoop] addTimer:itsTimer forMode:NSRunLoopCommonModes];
	}
}

- (void)timerFired:(NSTimer *)aTimer
{
	[self followMainView];
}

- (void)closeWindow
{
	[_window close];
}

- (bool)isVisible
{
	return [_window isVisible];
}

- (void)windowWillClose:(NSNotification *)aNotification
{
	[itsTimer invalidate];
	itsTimer = nil;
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

@implementation DeepFieldDownloader
{
	//	A data task writes the file straight into the downloads folder (as "<file>.part" until it has
	//	been checked), rather than in the system's temporary folder as a download task would.
	const DeepFieldInfo		*itsField;
	NSURL					*itsURL;
	NSString				*itsFolder,
							*itsPartPath,
							*itsWriteError;
	void					(^itsProgress)(double);
	void					(^itsCompletion)(NSString *);
	NSURLSession			*itsSession;
	NSURLSessionDataTask	*itsTask;
	NSFileHandle			*itsFile;
	int64_t					itsReceived,
							itsExpected;
	NSInteger				itsStatus;
	bool					itsCancelledFlag,
							itsFinishedFlag;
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
		itsPartPath		= [aFolder stringByAppendingPathComponent:[NSString stringWithFormat:@"%s.part", aField->itsFile]];
		itsProgress		= [aProgress copy];
		itsCompletion	= [aCompletion copy];
		itsStatus		= 200;
	}
	return self;
}

- (void)start
{
	NSOperationQueue	*theQueue	= [[NSOperationQueue alloc] init];
	int					theDescriptor;

	[[NSFileManager defaultManager] createDirectoryAtPath:itsFolder withIntermediateDirectories:YES attributes:nil error:NULL];
	[[NSFileManager defaultManager] removeItemAtPath:itsPartPath error:NULL];
	theDescriptor = open([itsPartPath fileSystemRepresentation], O_WRONLY | O_CREAT | O_TRUNC, 0644);	//	(not atomically, through a temporary folder)
	if (theDescriptor >= 0)
		itsFile = [[NSFileHandle alloc] initWithFileDescriptor:theDescriptor closeOnDealloc:YES];
	if (itsFile == nil)
	{
		dispatch_async(dispatch_get_main_queue(), ^{ [self finish:@"The downloads folder couldn't be written."]; });
		return;
	}
	[theQueue setMaxConcurrentOperationCount:1];	//	the delegate's calls one at a time, in order
	itsSession	= [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration defaultSessionConfiguration]
												delegate:self delegateQueue:theQueue];
	itsTask		= [itsSession dataTaskWithURL:itsURL];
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
	itsStatus	= ([aResponse isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *) aResponse statusCode] : 200);
	itsExpected	= [aResponse expectedContentLength];
	aHandler(itsStatus == 200 ? NSURLSessionResponseAllow : NSURLSessionResponseCancel);
}

- (void)URLSession:(NSURLSession *)aSession dataTask:(NSURLSessionDataTask *)aTask didReceiveData:(NSData *)aData
{
	NSError	*theError	= nil;
	double	theExpected,
			theFraction;
	void	(^theProgress)(double)	= itsProgress;

	if (itsWriteError != nil)
		return;
	if ( ! [itsFile writeData:aData error:&theError] )
	{
		itsWriteError = [theError localizedDescription];
		[aTask cancel];
		return;
	}
	itsReceived += (int64_t) [aData length];
	theExpected = (itsExpected > 0 ? (double) itsExpected : 1e6 * itsField->itsMegabytes);
	theFraction = fmin((double) itsReceived / theExpected, 1.0);
	if (theProgress != NULL)
		dispatch_async(dispatch_get_main_queue(), ^{ theProgress(theFraction); });
}

- (void)URLSession:(NSURLSession *)aSession task:(NSURLSessionTask *)aTask didCompleteWithError:(NSError *)anError
{
	NSString			*thePart	= itsPartPath,
						*theFinal	= [itsFolder stringByAppendingPathComponent:@(itsField->itsFile)],
						*theProblem	= nil;
	const DeepFieldInfo	*theField	= itsField;

	[itsFile closeFile];
	itsFile = nil;
	if (itsCancelledFlag)			theProblem = @"Cancelled.";
	else if (itsWriteError != nil)	theProblem = itsWriteError;
	else if (itsStatus != 200)		theProblem = [NSString stringWithFormat:@"The server answered %ld.", (long) itsStatus];
	else if (anError != nil)		theProblem = [anError localizedDescription];
	if (theProblem != nil)
	{
		[[NSFileManager defaultManager] removeItemAtPath:thePart error:NULL];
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
			if (theResult != nil)
				[[NSFileManager defaultManager] removeItemAtPath:thePart error:NULL];
			else
				[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldLibraryChangedNotification object:nil];
			[self finish:theResult];
		});
	});
}

@end


#pragma mark - the Downloads window

#define DL_ROW_HEIGHT	58.0
#define DL_WIDTH		660.0

@implementation DeepFieldDownloadsController
{
	NSMutableDictionary	*itsDownloaders,	//	by key
						*itsProgress,		//	by key, NSNumber fraction
						*itsMessages;		//	by key, the last result
	NSView				*itsRows;
	NSTextField			*itsFooter;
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
		_panel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0.0, 0.0, DL_WIDTH, 300.0)
							styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskUtilityWindow)
							backing:NSBackingStoreBuffered defer:YES];
		[_panel setTitle:@"Deep Field Downloads"];
		[_panel setReleasedWhenClosed:NO];
		[_panel setHidesOnDeactivate:NO];
		[_panel setDelegate:self];
		[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(libraryChanged:)
													 name:DeepFieldLibraryChangedNotification object:nil];
	}
	return self;
}

- (void)showWindow
{
	[self refresh];
	if ( ! [_panel isVisible] )
		[_panel center];
	[_panel makeKeyAndOrderFront:nil];
}

- (void)libraryChanged:(NSNotification *)aNotification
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

static NSTextField *Label(NSString *aText, NSRect aFrame, CGFloat aSize, bool aBoldFlag)
{
	NSTextField	*theLabel	= [NSTextField labelWithString:aText];

	[theLabel setFrame:aFrame];
	[theLabel setFont:(aBoldFlag ? [NSFont boldSystemFontOfSize:aSize] : [NSFont systemFontOfSize:aSize])];
	[theLabel setLineBreakMode:NSLineBreakByTruncatingTail];
	return theLabel;
}

- (void)refresh
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSArray<NSValue *>	*theFields	= [self fieldsListed];
	NSView				*theContent;
	double				theHeight,
						y;
	NSButton			*theButton;
	NSProgressIndicator	*theBar;
	NSString			*theStatus,
						*theKey;
	const DeepFieldInfo	*f;
	bool				theHereFlag,
						theDownloadingFlag;

	theHeight	= 20.0 + DL_ROW_HEIGHT * [theFields count] + 78.0;
	[_panel setContentSize:NSMakeSize(DL_WIDTH, theHeight)];
	theContent	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, DL_WIDTH, theHeight)];
	y = theHeight - 12.0;

	for (NSValue *theValue in theFields)
	{
		f					= (const DeepFieldInfo *) [theValue pointerValue];
		theKey				= @(f->itsKey);
		theHereFlag			= ([theLibrary pathForField:f] != nil);
		theDownloadingFlag	= (itsDownloaders[theKey] != nil);
		y -= DL_ROW_HEIGHT;

		[theContent addSubview:Label([NSString stringWithFormat:@"%s", f->itsName], NSMakeRect(16.0, y + 30.0, 380.0, 18.0), 13.0, true)];
		theStatus = (theDownloadingFlag ? [NSString stringWithFormat:@"Downloading:  %.0f%% of %.0f MB", 100.0 * [itsProgress[theKey] doubleValue], f->itsMegabytes] :
					 itsMessages[theKey] != nil ? itsMessages[theKey] :
					 theHereFlag ? ([theLibrary fieldIsDownloaded:f] ? @"Downloaded." : @"In this copy of the program.") :
					 f->itsSource == DeepFieldManual ? [NSString stringWithFormat:@"%.0f MB.  Download it from its page in a web browser, then add its file here.", f->itsMegabytes] :
					 [NSString stringWithFormat:@"%.0f MB, not downloaded.", f->itsMegabytes]);
		[theContent addSubview:Label(theStatus, NSMakeRect(16.0, y + 10.0, 400.0, 16.0), 11.0, false)];

		if (theDownloadingFlag)
		{
			theBar = [[NSProgressIndicator alloc] initWithFrame:NSMakeRect(420.0, y + 14.0, 120.0, 16.0)];
			[theBar setStyle:NSProgressIndicatorStyleBar];
			[theBar setIndeterminate:NO];
			[theBar setMinValue:0.0];
			[theBar setMaxValue:1.0];
			[theBar setDoubleValue:[itsProgress[theKey] doubleValue]];
			[theContent addSubview:theBar];
			theButton = [NSButton buttonWithTitle:@"Cancel" target:self action:@selector(cancelDownload:)];
		}
		else
		if (theHereFlag && [theLibrary fieldIsDownloaded:f])
			theButton = [NSButton buttonWithTitle:@"Remove" target:self action:@selector(removeField:)];
		else
		if (theHereFlag)
			theButton = nil;
		else
		if (f->itsSource == DeepFieldManual)
			theButton = [NSButton buttonWithTitle:@"Add File\u2026" target:self action:@selector(addFile:)];
		else
			theButton = [NSButton buttonWithTitle:@"Download" target:self action:@selector(download:)];
		if (theButton != nil)
		{
			[theButton setFrame:NSMakeRect(548.0, y + 14.0, 100.0, 28.0)];
			[theButton setIdentifier:theKey];
			[theContent addSubview:theButton];
		}
		if (f->itsSource == DeepFieldManual && ! theHereFlag)
		{
			theButton = [NSButton buttonWithTitle:@"Open Page" target:self action:@selector(openPage:)];
			[theButton setFrame:NSMakeRect(440.0, y + 14.0, 100.0, 28.0)];
			[theButton setIdentifier:theKey];
			[theContent addSubview:theButton];
		}
	}

	itsFooter = [NSTextField wrappingLabelWithString:[NSString stringWithFormat:
		@"Downloaded and added fields are kept in %@.  Prepared images, for display, take %.0f MB in the caches folder.",
		[[theLibrary downloadFolder] stringByAbbreviatingWithTildeInPath], [theLibrary preparedBytes] / 1e6]];
	[itsFooter setFrame:NSMakeRect(16.0, 14.0, DL_WIDTH - 200.0, 52.0)];
	[itsFooter setFont:[NSFont systemFontOfSize:[NSFont smallSystemFontSize]]];
	[itsFooter setTextColor:[NSColor secondaryLabelColor]];
	[theContent addSubview:itsFooter];
	theButton = [NSButton buttonWithTitle:@"Clear Prepared Images" target:self action:@selector(clearPrepared:)];
	[theButton setFrame:NSMakeRect(DL_WIDTH - 180.0, 24.0, 166.0, 28.0)];
	[theButton setToolTip:@"Frees the disk space of the prepared images;  each field is prepared again when it's next shown."];
	[theContent addSubview:theButton];

	[_panel setContentView:theContent];
	itsRows = theContent;
}

- (void)download:(id)sender
{
	const DeepFieldInfo	*f		= DeepFieldWithKey([sender identifier]);
	NSString			*theKey	= [sender identifier];
	DeepFieldDownloader	*theDownloader;
	__weak DeepFieldDownloadsController	*theController	= self;

	if (f == NULL || f->itsURL[0] == 0 || itsDownloaders[theKey] != nil)
		return;
	[itsMessages removeObjectForKey:theKey];
	theDownloader = [[DeepFieldDownloader alloc] initWithField:f url:[NSURL URLWithString:@(f->itsURL)]
								toFolder:[[DeepFieldLibrary sharedLibrary] downloadFolder]
								progress:^(double aFraction)
								{
									DeepFieldDownloadsController	*c	= theController;
									int	theOld	= (int) floor(100.0 * [c->itsProgress[theKey] doubleValue]);

									c->itsProgress[theKey] = @(aFraction);
									if ((int) floor(100.0 * aFraction) != theOld)
										[c refresh];
								}
								completion:^(NSString *anError)
								{
									DeepFieldDownloadsController	*c	= theController;

									[c->itsDownloaders removeObjectForKey:theKey];
									[c->itsProgress removeObjectForKey:theKey];
									if (anError != nil)
										c->itsMessages[theKey] = [NSString stringWithFormat:@"Not downloaded:  %@", anError];
									[c refresh];
								}];
	itsDownloaders[theKey]	= theDownloader;
	itsProgress[theKey]		= @0.0;
	[theDownloader start];
	[self refresh];
}

- (void)cancelDownload:(id)sender
{
	[(DeepFieldDownloader *) itsDownloaders[[sender identifier]] cancel];
}

- (void)removeField:(id)sender
{
	const DeepFieldInfo	*f			= DeepFieldWithKey([sender identifier]);
	NSString			*theError	= [[DeepFieldLibrary sharedLibrary] removeDownloadedField:f];

	if (theError != nil)
		itsMessages[[sender identifier]] = [NSString stringWithFormat:@"Not removed:  %@", theError];
	else
		[itsMessages removeObjectForKey:[sender identifier]];
	[self refresh];
}

- (void)openPage:(id)sender
{
	const DeepFieldInfo	*f	= DeepFieldWithKey([sender identifier]);

	if (f != NULL)
		[[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@(f->itsPage)]];
}

- (void)addFile:(id)sender
{
	const DeepFieldInfo	*f			= DeepFieldWithKey([sender identifier]);
	NSString			*theKey		= [sender identifier];
	NSOpenPanel			*theOpen	= [NSOpenPanel openPanel];

	if (f == NULL)
		return;
	[theOpen setMessage:[NSString stringWithFormat:@"Choose the file of %s (%u \u00D7 %u pixels), as downloaded from its page.",
							f->itsName, f->itsFileWidthPx, f->itsFileHeightPx]];
	[theOpen setPrompt:@"Add"];
	[theOpen beginSheetModalForWindow:_panel completionHandler:^(NSModalResponse aResponse)
	{
		NSString	*theError;

		if (aResponse != NSModalResponseOK || [[theOpen URLs] count] == 0)
			return;
		theError = DeepFieldAddFile(f, [[[theOpen URLs] firstObject] path], [[DeepFieldLibrary sharedLibrary] downloadFolder]);
		if (theError != nil)
			self->itsMessages[theKey] = [NSString stringWithFormat:@"Not added:  %@", theError];
		else
			[self->itsMessages removeObjectForKey:theKey];
		[self refresh];
	}];
}

- (void)clearPrepared:(id)sender
{
	[[DeepFieldLibrary sharedLibrary] clearPreparedImages];
	[self refresh];
}

@end
