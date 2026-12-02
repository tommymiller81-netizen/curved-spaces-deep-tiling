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
#import <CommonCrypto/CommonDigest.h>
#include <fcntl.h>					//	open()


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
	return NULL;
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


#pragma mark - the library

@implementation DeepFieldLibrary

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
	NSString	*thePrefix	= [NSString stringWithFormat:@"%s-", aField->itsKey];

	for (NSString *theName in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:_cacheFolder error:NULL])
		if ([theName hasPrefix:thePrefix])
			[[NSFileManager defaultManager] removeItemAtPath:[_cacheFolder stringByAppendingPathComponent:theName] error:NULL];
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

@implementation DeepFieldPyramid
{
	const DeepFieldInfo	*itsField;
	NSString			*itsImagePath;
	unsigned int		itsLevelWidths[DEEP_FIELD_MAX_LEVELS],
						itsLevelHeights[DEEP_FIELD_MAX_LEVELS];
	NSCache				*itsTiles;
	bool				itsPreparedFlag;
	NSLock				*itsPrepareLock;	//	one preparation at a time:  a cancelled one cleans up before the next begins
	NSObject			*itsProgressLock;	//	for the tiles' writers
}

- (instancetype)initWithField:(const DeepFieldInfo *)aField imagePath:(NSString *)aPath cacheFolder:(NSString *)aCacheFolder
{
	NSDictionary	*theAttributes;
	unsigned int	w,
					h;

	self = [super init];
	if (self != nil)
	{
		itsField		= aField;
		itsImagePath	= [aPath copy];
		theAttributes	= [[NSFileManager defaultManager] attributesOfItemAtPath:[aPath stringByResolvingSymlinksInPath] error:NULL];
		_folder			= [aCacheFolder stringByAppendingPathComponent:[NSString stringWithFormat:@"%s-%llu-%.0f", aField->itsKey,
								[theAttributes fileSize], [[theAttributes fileModificationDate] timeIntervalSince1970]]];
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

		itsPrepareLock	= [[NSLock alloc] init];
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

	[itsPrepareLock lock];
	theError = [self prepareLockedWithProgress:aProgress cancelled:aCancelled];
	[itsPrepareLock unlock];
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
	NSDictionary		*theOptions;
	bool				theJPEGFlag;

	if (itsPreparedFlag)
		return nil;

	theBytes = 4.0 * itsField->itsFileWidthPx * (double) itsField->itsFileHeightPx
			 * ([[[itsImagePath pathExtension] lowercaseString] hasPrefix:@"jp"] ? 2.0 : 1.0);	//	(a JPEG image is copied, below)
	if (theBytes > 0.6 * (double) [[NSProcessInfo processInfo] physicalMemory])
		return [NSString stringWithFormat:@"This image needs %.1f GB of memory to prepare, more than this Mac can spare.", theBytes / 1e9];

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
			bool			theWrittenFlag;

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

	if (theKey != nil)
		[self chooseFieldWithKey:theKey];
}

- (void)chooseFieldWithKey:(NSString *)aKey
{
	const DeepFieldInfo	*theField	= DeepFieldWithKey(aKey);
	NSString			*thePath;
	DeepFieldPyramid	*thePyramid;

	if (theField == NULL)
		return;
	if (_field != NULL && _field != theField)
		[(DeepFieldPyramid *) itsPyramids[@(_field->itsKey)] forgetTiles];	//	the memory goes to the new field
	_field = theField;
	[[NSUserDefaults standardUserDefaults] setObject:aKey forKey:kPrefDeepField];
	[self selectFieldItem];
	[_window setTitle:[NSString stringWithFormat:@"Deep Field:  %s", theField->itsName]];
	[_fieldView setArcsecPerPixel:theField->itsArcsecPerPx];
	[self refreshInfo];
	itsPreparation++;	//	any preparation under way is for another field

	thePath = [[DeepFieldLibrary sharedLibrary] pathForField:theField];
	if (thePath == nil)
	{
		[_fieldView setPyramid:nil];
		[_fieldView setMessage:[NSString stringWithFormat:@"%s isn't in this copy of the program.\n\nChoose Downloads\u2026 to %@ it.",
								theField->itsName, theField->itsSource == DeepFieldManual ? @"add" : @"download"]];
		[self followMainView];
		return;
	}

	thePyramid = itsPyramids[aKey];
	if (thePyramid == nil || ! [[thePyramid folder] hasPrefix:[[DeepFieldLibrary sharedLibrary] cacheFolder]])
	{
		thePyramid = [[DeepFieldPyramid alloc] initWithField:theField imagePath:thePath cacheFolder:[[DeepFieldLibrary sharedLibrary] cacheFolder]];
		itsPyramids[aKey] = thePyramid;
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
	if (_field == NULL)
		return;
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

- (void)libraryChanged:(NSNotification *)aNotification
{
	[itsPyramids removeAllObjects];		//	a field's file may have come, gone or changed
	[self rebuildPopUp];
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
