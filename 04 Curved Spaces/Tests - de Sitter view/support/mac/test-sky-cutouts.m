//	test-sky-cutouts.m
//
//	Added after version 6.2.1 (step B of the image-viewer plan).  See "Tests on GitHub" in
//	"Read Me - Tests.txt".
//
//	Tests the Deep Field window's sky cutouts with the program's own code (CurvedSpacesDeepField.m),
//	on a Mac:
//
//	-	places typed as coordinates, in degrees or in hours and degrees, and the texts that are names
//		or mistakes;  a place written out in hours and degrees;
//	-	Sesame's and NED's answers, the sky maps' records, and the addresses asked;
//	-	the check of a returned picture (a JPEG of the size asked for, not black all over);
//	-	whole requests, with answers made up by the test instead of the network, also when Sesame can't be
//		reached and its mirror or NED has to help (version 6.3.18);
//	-	the list of sky cutouts in the settings, and a cutout's file moved to the Trash when it's removed.
//
//	With --live it also asks CDS's services themselves, a few small requests:  Sesame, its mirror and NED for M 51, the
//	records of the program's five sky maps, a small cutout of each, and three cutouts and a FITS file
//	that show how hips2fits orients and scales its pictures (on 13 December 2026:  north up, east to the
//	left, and the larger side spanning the fov as an angle).  Those checks say what CDS does today,
//	so a failure there is a finding to look at, not necessarily a mistake in the program.
//
//	It opens no window.  It writes only in a temporary folder, which it removes, and in its own
//	settings, whose keys it removes at the end;  one test picture of 96 x 64 pixels goes to the Trash,
//	as a removed cutout's file does.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		S="Source - iOS & macOS"
//		clang -fobjc-arc -framework Cocoa -framework ImageIO -framework UniformTypeIdentifiers \
//			-I "Source - common" -I "Source - common/C code" -I "$S/Classes - iOS-macOS" -I "$S/Classes - macOS" \
//			-I ../Shared -I "../Shared/Geometry Games Classes - iOS-macOS" -I "../Shared/Geometry Games Classes - macOS" \
//			-I "../Shared/Geometry Games Utilities" \
//			"$S/Classes - macOS/CurvedSpacesDeepField.m" "$S/Classes - macOS/CurvedSpacesExplained.m" \
//			"$S/Classes - macOS/CurvedSpacesRoundControls.m" "Source - common/C code/CurvedSpacesLook.c" \
//			"Tests - de Sitter view/support/mac/test-sky-cutouts.m" \
//			-o /tmp/test-sky-cutouts
//		/tmp/test-sky-cutouts [--live]
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed)
//					3	only with --live:  some of CDS's services were away, so not all of those checks were made

#import "CurvedSpacesDeepField.h"
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <stdio.h>
#include <unistd.h>		//	getpid()

static unsigned int	gChecks		= 0,
					gFailures	= 0;

static void Check(bool aPassed, NSString *aWhat)
{
	gChecks++;
	if ( ! aPassed )
	{
		gFailures++;
		printf("    FAILED:  %s\n", [aWhat UTF8String]);
	}
}

static void CheckNear(double aValue, double anExpected, double aTolerance, NSString *aWhat)
{
	Check(fabs(aValue - anExpected) <= aTolerance,
		[NSString stringWithFormat:@"%@:  %.8f, expected %.8f (to %g)", aWhat, aValue, anExpected, aTolerance]);
}

static NSData *TestJPEG(unsigned int aWidth, unsigned int aHeight, bool aBlackFlag)
{
	//	A JPEG of noise, or of black.
	CGColorSpaceRef			theColorSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef			theContext		= CGBitmapContextCreate(NULL, aWidth, aHeight, 8, 4 * aWidth, theColorSpace,
												(CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	unsigned char			*p				= CGBitmapContextGetData(theContext);
	CGImageRef				theImage;
	NSMutableData			*theData		= [NSMutableData data];
	CGImageDestinationRef	theDestination;
	size_t					i;

	srandom(7);
	for (i = 0; i < (size_t) aWidth * aHeight; i++, p += 4)
	{
		p[0] = (aBlackFlag ? 0 : (unsigned char) (random() & 0xFF));
		p[1] = (aBlackFlag ? 0 : (unsigned char) (random() & 0xFF));
		p[2] = (aBlackFlag ? 0 : (unsigned char) (random() & 0xFF));
		p[3] = 0xFF;
	}
	theImage		= CGBitmapContextCreateImage(theContext);
	theDestination	= CGImageDestinationCreateWithData((__bridge CFMutableDataRef) theData, (__bridge CFStringRef) [UTTypeJPEG identifier], 1, NULL);
	CGImageDestinationAddImage(theDestination, theImage, NULL);
	CGImageDestinationFinalize(theDestination);
	CFRelease(theDestination);
	CGImageRelease(theImage);
	CGContextRelease(theContext);
	CGColorSpaceRelease(theColorSpace);
	return theData;
}

static NSData *TestPNG(unsigned int aWidth, unsigned int aHeight)
{
	NSData					*theJPEG	= TestJPEG(aWidth, aHeight, false);
	CGImageSourceRef		theSource	= CGImageSourceCreateWithData((__bridge CFDataRef) theJPEG, NULL);
	CGImageRef				theImage	= CGImageSourceCreateImageAtIndex(theSource, 0, NULL);
	NSMutableData			*theData	= [NSMutableData data];
	CGImageDestinationRef	theDestination;

	theDestination = CGImageDestinationCreateWithData((__bridge CFMutableDataRef) theData, (__bridge CFStringRef) [UTTypePNG identifier], 1, NULL);
	CGImageDestinationAddImage(theDestination, theImage, NULL);
	CGImageDestinationFinalize(theDestination);
	CFRelease(theDestination);
	CGImageRelease(theImage);
	CFRelease(theSource);
	return theData;
}


#pragma mark - offline

typedef struct
{
	const char	*itsText;
	bool		itsCoordinates;		//	read as coordinates
	double		itsRA,
				itsDec;
	const char	*itsError;			//	a part of the expected error, or NULL for a name or good coordinates
} PositionCase;

//	RA 13h 29m 52.7s = 202.469583 degrees;  3h 32m 39s = 53.1625;  -27 47 29 = -27.791389;  +47 11 43 = 47.195278.
static const PositionCase	gPositions[] =
{
	{"202.4696 47.1952",				true,	202.4696,		 47.1952,		NULL},
	{"202.4696, +47.1952",				true,	202.4696,		 47.1952,		NULL},
	{"13 29 52.7 +47 11 43",			true,	202.46958333,	 47.19527778,	NULL},
	{"13h29m52.7s +47d11m43s",			true,	202.46958333,	 47.19527778,	NULL},
	{"13:29:52.7 +47:11:43",			true,	202.46958333,	 47.19527778,	NULL},
	{"13h 29m 52.7s, +47° 11′ 43″",	true,	202.46958333,	 47.19527778,	NULL},
	{"3h32m39s −27°47′29″",	true,	53.1625,		-27.79138889,	NULL},
	{"03 32 39 -27 47 29",				true,	53.1625,		-27.79138889,	NULL},
	{"0 0 0 -00 30 00",					true,	0.0,			 -0.5,			NULL},
	{"12h 30",							true,	180.0,			 30.0,			NULL},
	{"M 51",							false,	NAN,			 NAN,			NULL},
	{"M51",								false,	NAN,			 NAN,			NULL},
	{"NGC 1365",						false,	NAN,			 NAN,			NULL},
	{"3C 273",							false,	NAN,			 NAN,			NULL},
	{"Abell 2744",						false,	NAN,			 NAN,			NULL},
	{"400 10",							false,	NAN,			 NAN,			"from 0 to 360"},
	{"10 95",							false,	NAN,			 NAN,			"from -90 to 90"},
	{"25 0 0 10 0 0",					false,	NAN,			 NAN,			"from 0 to 24"},
	{"10 61 0 10 0 0",					false,	NAN,			 NAN,			"from 0 to 60"},
	{"1 2 3",							false,	NAN,			 NAN,			"Type the place"},
	{"",								false,	NAN,			 NAN,			"Type the place"},
	{"1.2.3 4",							false,	NAN,			 NAN,			"Type the place"}
};

static void TestPositions(void)
{
	unsigned int		i;
	const PositionCase	*c;
	double				theRA,
						theDec;
	NSString			*theError,
						*theText;
	bool				theCoordinatesFlag;

	printf("1.  Places typed as coordinates, and names\n");
	for (i = 0; i < sizeof(gPositions) / sizeof(gPositions[0]); i++)
	{
		c					= &gPositions[i];
		theCoordinatesFlag	= DeepFieldParseSkyPosition(@(c->itsText), &theRA, &theDec, &theError);
		Check(theCoordinatesFlag == c->itsCoordinates,
			[NSString stringWithFormat:@"\"%s\" is %@ coordinates", c->itsText, theCoordinatesFlag ? @"read as" : @"not"]);
		if (c->itsCoordinates)
		{
			CheckNear(theRA,  c->itsRA,  1e-7, [NSString stringWithFormat:@"\"%s\":  right ascension", c->itsText]);
			CheckNear(theDec, c->itsDec, 1e-7, [NSString stringWithFormat:@"\"%s\":  declination", c->itsText]);
			Check(theError == nil, [NSString stringWithFormat:@"\"%s\":  no error", c->itsText]);
		}
		else
		if (c->itsError != NULL)
			Check(theError != nil && [theError rangeOfString:@(c->itsError)].location != NSNotFound,
				[NSString stringWithFormat:@"\"%s\":  the error is \"%@\"", c->itsText, theError]);
		else
			Check(theError == nil && isnan(theRA) && isnan(theDec), [NSString stringWithFormat:@"\"%s\" is a name", c->itsText]);
	}

	printf("2.  A place written out\n");
	theText = DeepFieldPositionText(202.469575, 47.195258);
	Check([theText isEqualToString:@"13h 29m 52.7s, +47° 11′ 43″"], theText);
	theText = DeepFieldPositionText(53.1625, -27.79138889);
	Check([theText isEqualToString:@"3h 32m 39.0s, −27° 47′ 29″"], theText);
	theText = DeepFieldPositionText(359.99999, -0.0001);
	Check([theText isEqualToString:@"0h 00m 00.0s, +0° 00′ 00″"], theText);
	theText = DeepFieldPositionText(10.0, 89.99999);
	Check([theText isEqualToString:@"0h 40m 00.0s, +90° 00′ 00″"], theText);
	Check(DeepFieldParseSkyPosition(DeepFieldPositionText(202.469575, 47.195258), &theRA, &theDec, &theError)
		&& fabs(theRA - 202.469575) < 0.1 / 3600.0 * 15.0 && fabs(theDec - 47.195258) < 1.0 / 3600.0,
		@"a place written out reads back");
}

#define NAMES_NED	2	//	NED among the services that find a place by its name;  the others are Sesame's

//	What the mirror in South Africa and NED answered for M 51 and for a name that there isn't (on 2 January 2027, UTC).
static const char	gSesameM51[]	= "# M51\t#Q372314\n#=Si=Simbad, all IDs (via url):    1   308ms\n%@ 587337\n%I.0 M 51\n%C.0 Sy2\n"
										"%J 202.4695750 +47.1952583 = 13:29:52.69 +47:11:42.9\n%J.E [~ ~ ~] C 2006AJ....131.1163S\n"
										"%V c 523 0.001745 [0.000007] C 2022ApJS..261....6K\n\n#====Done (2027-Jan-02,00:59:34z)====\n",
					gSesameNothing[]	= "# Nowhere at all\t#Q372366\n#! *** NNNothing found *** \n\n#====Done (2027-Jan-02,01:04:41z)====\n",
					gNEDM51[]		= "{\"QueryTime\": \"Sat Jan  2 01:00:42 2027\", \"Version\": \"2.1\", \"Supplied\": \"M51\", \"NameResolver\": \"NED-NNS\", "
										"\"Interpreted\": {\"Name\": \"MESSIER 051\"}, \"Preferred\": {\"Name\": \"Messier 051\", \"Position\": {\"RA\": 202.4841667, "
										"\"Dec\": 47.23055556, \"UncSemiMajor\": 0.03666666667, \"RefCode\": \"2011NEDR....1H...1C\"}, \"ObjType\": {\"Value\": \"GPair\", "
										"\"RefCode\": null}, \"Redshift\": {\"Value\": 0.002, \"Uncertainty\": null}}, \"StatusCode\": 100, \"ResultCode\": 3}",
					gNEDNothing[]	= "{\"QueryTime\": \"Sat Jan  2 01:00:42 2027\", \"Version\": \"2.1\", \"Supplied\": \"Nowhere at all\", "
										"\"NameResolver\": \"NED-NNS\", \"StatusCode\": 100, \"ResultCode\": 0}",
					gOtherPage[]	= "<!DOCTYPE html>\n<html><body># A notice:  services away</body></html>";

static void TestNameAnswers(void)
{
	//	each service's answer, and what is none of its answers
	typedef struct
	{
		unsigned int	itsService;
		const char		*itsAnswer;		//	NULL for none
		bool			itsAnswerFlag;	//	expected:  it's an answer of that service
		double			itsRA,			//	expected, NAN for none
						itsDec;
	} NameCase;
	static const NameCase	theCases[] =
	{
		{0,			gSesameM51,				true,	202.469575,		47.1952583},
		{1,			gSesameM51,				true,	202.469575,		47.1952583},
		{NAMES_NED,	gNEDM51,				true,	202.4841667,	47.23055556},
		{0,			gSesameNothing,			true,	NAN,			NAN},
		{NAMES_NED,	gNEDNothing,			true,	NAN,			NAN},
		{NAMES_NED,	"{\"Interpreted\": {\"Aliases\": [\"ABELL 2744\", \"ABELL S2744\"]}, \"StatusCode\": 100, \"ResultCode\": 1}",	true,	NAN,	NAN},
		{NAMES_NED,	"{\"Preferred\": {\"Position\": {\"RA\": 360.0, \"Dec\": -90}}, \"ResultCode\": 3}",	true,	0.0,	-90.0},
		{NAMES_NED,	"{\"Preferred\": {\"Position\": {\"RA\": 361.0, \"Dec\": 0.0}}, \"ResultCode\": 3}",	true,	NAN,	NAN},
		{NAMES_NED,	"{\"Preferred\": {\"Position\": {\"RA\": \"202.5\", \"Dec\": \"47.2\"}}, \"ResultCode\": 3}",	true,	NAN,	NAN},
		{NAMES_NED,	"{\"Preferred\": {\"Position\": null}, \"ResultCode\": 3}",	true,	NAN,	NAN},
		{NAMES_NED,	"{\"Preferred\": \"M 51\", \"ResultCode\": 3}",	true,	NAN,	NAN},
		{0,			gNEDM51,				false,	NAN,			NAN},
		{NAMES_NED,	gSesameM51,				false,	NAN,			NAN},
		{0,			gOtherPage,				false,	NAN,			NAN},
		{NAMES_NED,	gOtherPage,				false,	NAN,			NAN},
		{NAMES_NED,	"[]",					false,	NAN,			NAN},
		{NAMES_NED,	"{\"StatusCode\": 400}",	false,	NAN,			NAN},
		{0,			"",						false,	NAN,			NAN},
		{NAMES_NED,	"",						false,	NAN,			NAN},
		{0,			NULL,					false,	NAN,			NAN},
		{NAMES_NED,	NULL,					false,	NAN,			NAN}
	};
	double			theRA,
					theDec;
	bool			theFoundFlag,
					theAnswerFlag;
	unsigned int	i;

	for (i = 0; i < sizeof(theCases) / sizeof(theCases[0]); i++)
	{
		const NameCase	*c	= &theCases[i];

		theFoundFlag = DeepFieldReadNameAnswer(c->itsAnswer != NULL ? [NSData dataWithBytes:c->itsAnswer length:strlen(c->itsAnswer)] : nil,
						c->itsService, &theRA, &theDec, &theAnswerFlag);
		Check(theFoundFlag == ! isnan(c->itsRA) && theAnswerFlag == c->itsAnswerFlag
			&& (theFoundFlag ? fabs(theRA - c->itsRA) < 1e-9 && fabs(theDec - c->itsDec) < 1e-9 : isnan(theRA) && isnan(theDec)),
			[NSString stringWithFormat:@"service %u, answer %u:  found %d, answered %d, %.7f %+.7f", c->itsService, i, theFoundFlag, theAnswerFlag, theRA, theDec]);
	}
}

static void TestAnswersAndAddresses(void)
{
	double		theRA,
				theDec;
	NSString	*theTitle,
				*theCredit,
				*theError,
				*theURL;

	printf("3.  Sesame's and NED's answers, the sky maps' records, and the addresses\n");
	Check(DeepFieldReadSesameAnswer(@"# M 51\t#Q1234\n#=S=Simbad (CDS, via url):    1\n%@ 503952\n%I.0 M 51\n%C.0 Sy2\n"
										@"%J.E [0.12 0.12 0] A 2006AJ....131.1163S\n%J 202.46963 +47.19519 = 13:29:52.71 +47:11:42.6\n#====Done (2026-Dec-13)====\n",
									&theRA, &theDec)
		&& fabs(theRA - 202.46963) < 1e-9 && fabs(theDec - 47.19519) < 1e-9,
		[NSString stringWithFormat:@"Sesame's answer for M 51:  %.5f %+.5f", theRA, theDec]);
	Check(DeepFieldReadSesameAnswer(@"#=N=NED:    1\n%J 53.16250 -27.79139 = 03 32 39.00 -27 47 29.0\n", &theRA, &theDec)
		&& fabs(theRA - 53.1625) < 1e-9 && fabs(theDec + 27.79139) < 1e-9, @"an answer south of the equator");
	Check( ! DeepFieldReadSesameAnswer(@"# Nowhere\t#\n#=S=Simbad:\n#! *** Nothing found *** \n", &theRA, &theDec)
		&& isnan(theRA) && isnan(theDec), @"an answer that found nothing");

	TestNameAnswers();
	theURL = [DeepFieldNameURL(@"M 51", 0) absoluteString];
	Check([theURL isEqualToString:@"https://cds.unistra.fr/cgi-bin/nph-sesame/SNV?M%2051"], theURL);
	theURL = [DeepFieldNameURL(@"M 51", 1) absoluteString];
	Check([theURL isEqualToString:@"https://vizier.idia.ac.za/viz-bin/nph-sesame/SNV?M%2051"], theURL);
	theURL = [DeepFieldNameURL(@"M 51", 2) absoluteString];
	Check([theURL isEqualToString:@"https://ned.ipac.caltech.edu/srs/ObjectLookup?name=M%2051"], theURL);
	theURL = [DeepFieldNameURL(@"NGC 1365+x&y", 0) absoluteString];
	Check([theURL isEqualToString:@"https://cds.unistra.fr/cgi-bin/nph-sesame/SNV?NGC%201365%2Bx%26y"], theURL);
	theURL = [DeepFieldSkyMapRecordURL(@"CDS/P/DSS2/color") absoluteString];
	Check([theURL isEqualToString:@"https://alasky.cds.unistra.fr/MocServer/query?ID=CDS%2FP%2FDSS2%2Fcolor&get=record&fmt=json"], theURL);
	theURL = [DeepFieldCutoutURL(@"CDS/P/DSS2/color", 202.469575, 47.195258, 0.25, 2048, 1536) absoluteString];
	Check([theURL isEqualToString:@"https://alasky.cds.unistra.fr/hips-image-services/hips2fits?hips=CDS%2FP%2FDSS2%2Fcolor"
									@"&width=2048&height=1536&fov=0.25&projection=TAN&coordsys=icrs&rotation_angle=0"
									@"&ra=202.46957500&dec=47.19525800&format=jpg"], theURL);
	//	hips2fits's scale (checked against its FITS header below, with --live):  the larger side spans the
	//	fov as an angle, so the pixels are 2 tan(fov/2) / pixels apart at the center.
	CheckNear(DeepFieldCutoutArcsecPerPixel(20.0, 200, 100), 0.10102792 * 3600.0, 0.00000001 * 3600.0, @"a cutout's scale, 20 degrees over 200 pixels");
	CheckNear(DeepFieldCutoutArcsecPerPixel(0.25, 1000, 2000), 2.0 * tan(0.125 * M_PI / 180.0) / 2000.0 * 206264.80624709636, 1e-9,
		@"a cutout's scale, higher than wide");

	theError = DeepFieldReadSkyMapRecord([@"[{\"ID\":\"CDS/P/DSS2/color\",\"obs_title\":\"DSS colored\",\"obs_copyright\":\"STScI\","
											@"\"obs_ack\":\"The DSS were produced at STScI\",\"hips_pixel_scale\":\"2.236e-4\"}]"
											dataUsingEncoding:NSUTF8StringEncoding], @"CDS/P/DSS2/color", &theTitle, &theCredit);
	Check(theError == nil && [theTitle isEqualToString:@"DSS colored"] && [theCredit isEqualToString:@"STScI;  The DSS were produced at STScI"],
		[NSString stringWithFormat:@"a record as JSON:  %@ / %@ / %@", theError, theTitle, theCredit]);
	theError = DeepFieldReadSkyMapRecord([@"[{\"ID\":\"CDS/P/X\",\"obs_title\":\"X\",\"obs_ack\":[\"one\",\"two\"]}]"
											dataUsingEncoding:NSUTF8StringEncoding], @"CDS/P/X", &theTitle, &theCredit);
	Check(theError == nil && [theCredit isEqualToString:@"one two"], [NSString stringWithFormat:@"a record's list of values:  %@", theCredit]);
	theError = DeepFieldReadSkyMapRecord([@"[{\"ID\":\"CDS/P/DSS2/color\",\"obs_copyright\":\"Digitized Sky Survey - STScI/NASA, Colored & Healpixed by CDS\","
											@"\"obs_ack\":\"The Digitized Sky Surveys were produced at the Space Telescope Science Institute under U.S. Government grant NAG W-2166. "
											@"The images of these surveys are based on photographic data obtained using the Oschin Schmidt Telescope on Palomar Mountain "
											@"and the UK Schmidt Telescope. The plates were processed into the present compressed digital form with the permission of "
											@"these institutions.\"}]" dataUsingEncoding:NSUTF8StringEncoding], @"CDS/P/DSS2/color", &theTitle, &theCredit);
	Check(theError == nil && [theCredit isEqualToString:@"Digitized Sky Survey - STScI/NASA, Colored & Healpixed by CDS;  "
										@"The Digitized Sky Surveys were produced at the Space Telescope Science Institute under U.S. Government grant NAG W-2166."],
		[NSString stringWithFormat:@"a long acknowledgment is cut after its first sentence, not after \"U.S.\":  %@", theCredit]);
	theError = DeepFieldReadSkyMapRecord([@"[]" dataUsingEncoding:NSUTF8StringEncoding], @"CDS/P/Nothing", &theTitle, &theCredit);
	Check(theError != nil && [theError rangeOfString:@"no sky map"].location != NSNotFound && theTitle == nil && theCredit == nil,
		[NSString stringWithFormat:@"no record:  %@", theError]);
	theError = DeepFieldReadSkyMapRecord([@"ID = CDS/P/Y\nobs_title = Y map\n# a comment = no\nobs_copyright = Somebody\n"
											dataUsingEncoding:NSUTF8StringEncoding], @"CDS/P/Y", &theTitle, &theCredit);
	Check(theError == nil && [theTitle isEqualToString:@"Y map"] && [theCredit isEqualToString:@"Somebody"],
		[NSString stringWithFormat:@"a record as lines of properties:  %@ / %@ / %@", theError, theTitle, theCredit]);
}

static void TestPictures(void)
{
	NSString	*theError;

	printf("4.  The check of a returned picture\n");
	theError = DeepFieldCheckCutout(TestJPEG(64, 48, false), 64, 48);
	Check(theError == nil, [NSString stringWithFormat:@"a JPEG of the size asked for is taken:  %@", theError]);
	theError = DeepFieldCheckCutout(TestJPEG(64, 48, false), 48, 64);
	Check(theError != nil && [theError rangeOfString:@"size"].location != NSNotFound, [NSString stringWithFormat:@"another size isn't:  %@", theError]);
	theError = DeepFieldCheckCutout(TestJPEG(64, 48, true), 64, 48);
	Check(theError != nil && [theError rangeOfString:@"black"].location != NSNotFound, [NSString stringWithFormat:@"black all over isn't:  %@", theError]);
	theError = DeepFieldCheckCutout(TestPNG(64, 48), 64, 48);
	Check(theError != nil && [theError rangeOfString:@"JPEG"].location != NSNotFound, [NSString stringWithFormat:@"a PNG isn't:  %@", theError]);
	theError = DeepFieldCheckCutout([@"<html>Error 500</html>" dataUsingEncoding:NSUTF8StringEncoding], 64, 48);
	Check(theError != nil, [NSString stringWithFormat:@"a web page isn't:  %@", theError]);
}

typedef struct
{
	NSInteger	itsStatus;	//	-1 for no answer at all
	const char	*itsBody;	//	NULL for the test's JPEG
} CannedAnswer;

static NSString *RunRequest(DeepFieldCutoutRequest *aRequest, NSDictionary<NSString *, NSValue *> *anAnswers, NSArray<NSString *> **aStatuses)
{
	//	The request run with the answers by the start of their addresses, on this thread's run loop.
	__block bool		theDoneFlag	= false;
	__block NSString	*theResult	= nil;
	NSMutableArray		*theStatuses	= [NSMutableArray array];
	NSDate				*theLimit	= [NSDate dateWithTimeIntervalSinceNow:20.0];

	[aRequest setLoader:^(NSURL *aURL, void (^aDone)(NSData *, NSInteger, NSString *))
	{
		CannedAnswer	a	= {404, "Not Found"};

		for (NSString *thePrefix in anAnswers)
			if ([[aURL absoluteString] hasPrefix:thePrefix])
				[anAnswers[thePrefix] getValue:&a];
		if (a.itsStatus < 0)
			aDone(nil, 0, @"The Internet connection appears to be offline.");
		else
			aDone(a.itsBody != NULL ? [@(a.itsBody) dataUsingEncoding:NSUTF8StringEncoding] : TestJPEG(96, 64, false), a.itsStatus, nil);
	}];
	[aRequest startWithStatus:^(NSString *aStatus) { [theStatuses addObject:aStatus]; }
		completion:^(NSString *anError) { theResult = anError; theDoneFlag = true; }];
	while ( ! theDoneFlag && [theLimit timeIntervalSinceNow] > 0.0 )
		[[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
	if (aStatuses != NULL)
		*aStatuses = theStatuses;
	return theDoneFlag ? (theResult != nil ? theResult : @"") : @"(no completion)";
}

static NSValue *Answer(NSInteger aStatus, const char *aBody)
{
	CannedAnswer	a	= {aStatus, aBody};

	return [NSValue valueWithBytes:&a objCType:@encode(CannedAnswer)];
}

static NSString *HostsOf(DeepFieldCutoutRequest *aRequest)	//	that it has asked, in order
{
	NSMutableArray	*theHosts	= [NSMutableArray array];

	for (NSURL *theURL in [aRequest requested])
		[theHosts addObject:[theURL host]];
	return [theHosts componentsJoinedByString:@" "];
}

static void TestNameServices(void)
{
	//	One service of the three finds the place, while the others can't be reached, or send something else, or find nothing.  They
	//	are asked one after another:  first the one of Sesame's that found the last place, and NED always last.
	static NSString * const		theMap			= @"CDS/P/DSS2/color",
								* const theServices[NUM_NAME_SERVICES]	=
								{
									@"https://cds.unistra.fr/cgi-bin/nph-sesame/SNV?",
									@"https://vizier.idia.ac.za/viz-bin/nph-sesame/SNV?",
									@"https://ned.ipac.caltech.edu/srs/ObjectLookup?name="
								},
								* const theHosts[NUM_NAME_SERVICES]		= {@"cds.unistra.fr", @"vizier.idia.ac.za", @"ned.ipac.caltech.edu"},
								* const theRest								= @" alasky.cds.unistra.fr alasky.cds.unistra.fr";
	static const unsigned int	theFinders[]	= {1, 0, 2, 2, 0, 1, 1, 2, 0};	//	each after each
	const unsigned int			theNumFinders	= sizeof(theFinders) / sizeof(theFinders[0]);
	NSValue						*theCutout		= Answer(200, NULL),
								*theBad[5][NUM_NAME_SERVICES],
								*theFound[NUM_NAME_SERVICES];
	NSMutableDictionary			*theAnswers;
	NSArray<NSString *>			*theStatuses;
	NSMutableString				*theExpected;
	NSString					*theResult,
								*theWhat;
	DeepFieldCutoutRequest		*r;
	unsigned int				theFirst		= 0,
								theOne,
								theNumAsked,
								i,
								j,
								k;

	for (j = 0; j < NUM_NAME_SERVICES; j++)
	{
		theFound[j]		= Answer(200, j == NAMES_NED ? gNEDM51 : gSesameM51);
		theBad[0][j]	= Answer(-1, NULL);			//	no answer at all
		theBad[1][j]	= Answer(503, "Service Unavailable");
		theBad[2][j]	= Answer(200, gOtherPage);	//	a page that says why
		theBad[3][j]	= Answer(200, j == NAMES_NED ? gNEDNothing : gSesameNothing);
		theBad[4][j]	= Answer(200, "");
	}

	for (k = 0; k < 5; k++)
		for (i = 0; i < theNumFinders; i++)
		{
			theOne		= theFinders[i];
			theWhat		= [NSString stringWithFormat:@"only %@ finds M 51 (%u, after %@)", theHosts[theOne], k, theHosts[theFirst]];
			theAnswers	= [NSMutableDictionary dictionaryWithObject:theCutout forKey:@"https://alasky.cds.unistra.fr/hips-image-services/"];
			for (j = 0; j < NUM_NAME_SERVICES; j++)
				theAnswers[theServices[j]] = (j == theOne ? theFound[j] : theBad[k][j]);
			theExpected	= [NSMutableString string];
			theNumAsked	= 0;
			for (NSNumber *theNext in (theFirst == 0 ? @[@0, @1, @2] : @[@1, @0, @2]))
			{
				[theExpected appendFormat:(theNumAsked++ > 0 ? @" %@" : @"%@"), theHosts[[theNext unsignedIntValue]]];
				if ([theNext unsignedIntValue] == theOne)
					break;
			}
			[theExpected appendString:theRest];

			r = [[DeepFieldCutoutRequest alloc] initWithMap:theMap place:@"M 51" fieldOfView:0.25 width:96 height:64];
			theResult = RunRequest(r, theAnswers, &theStatuses);
			Check([theResult isEqualToString:@""] && [[r picture] length] > 100
				&& fabs([r ra] - (theOne == NAMES_NED ? 202.4841667 : 202.469575)) < 1e-9 && fabs([r dec] - (theOne == NAMES_NED ? 47.23055556 : 47.1952583)) < 1e-9,
				[NSString stringWithFormat:@"%@:  the cutout is made, at %.7f %+.7f (%@)", theWhat, [r ra], [r dec], theResult]);
			Check([HostsOf(r) isEqualToString:theExpected], [NSString stringWithFormat:@"%@:  asked are %@, expected %@", theWhat, HostsOf(r), theExpected]);
			Check([theStatuses count] == theNumAsked + 2 && [[NSSet setWithArray:theStatuses] count] == theNumAsked + 2
				&& [theStatuses[theNumAsked - 1] rangeOfString:(theOne == NAMES_NED ? @"NED" : @"Sesame")].location != NSNotFound,
				[NSString stringWithFormat:@"%@:  the steps shown are %@", theWhat, theStatuses]);
			if (theOne != NAMES_NED)
				theFirst = theOne;
		}

	//	None of them finds it:  each has been asked once.  (CDS's own found the last place.)
	for (k = 0; k < 5; k++)
	{
		theAnswers = [NSMutableDictionary dictionary];
		for (j = 0; j < NUM_NAME_SERVICES; j++)
			theAnswers[theServices[j]] = theBad[k][j];
		r = [[DeepFieldCutoutRequest alloc] initWithMap:theMap place:@"Nowhere" fieldOfView:0.25 width:96 height:64];
		theResult = RunRequest(r, theAnswers, &theStatuses);
		Check([theResult rangeOfString:(k == 3 ? @"no place called “Nowhere”" : @"couldn't be reached (")].location != NSNotFound,
			[NSString stringWithFormat:@"none finds it (%u):  %@", k, theResult]);
		Check([HostsOf(r) isEqualToString:[[NSArray arrayWithObjects:theHosts count:NUM_NAME_SERVICES] componentsJoinedByString:@" "]] && [theStatuses count] == NUM_NAME_SERVICES,
			[NSString stringWithFormat:@"none finds it (%u):  asked are %@", k, HostsOf(r)]);
	}
	for (j = 0; j < NUM_NAME_SERVICES; j++)	//	only one answers, and finds nothing
	{
		theAnswers = [NSMutableDictionary dictionary];
		for (i = 0; i < NUM_NAME_SERVICES; i++)
			theAnswers[theServices[i]] = theBad[i == j ? 3 : i % 3][i];
		r = [[DeepFieldCutoutRequest alloc] initWithMap:theMap place:@"Nowhere" fieldOfView:0.25 width:96 height:64];
		theResult = RunRequest(r, theAnswers, NULL);
		Check([theResult rangeOfString:@"no place called “Nowhere”"].location != NSNotFound && [[r requested] count] == NUM_NAME_SERVICES,
			[NSString stringWithFormat:@"only %@ answers, and finds nothing:  %@", theHosts[j], theResult]);
	}
}

static void TestRequests(void)
{
	NSString				*theSesame	= @"https://cds.unistra.fr/cgi-bin/nph-sesame/",
							*theRecord	= @"https://alasky.cds.unistra.fr/MocServer/",
							*theCutout	= @"https://alasky.cds.unistra.fr/hips-image-services/hips2fits",
							*theResult;
	NSArray<NSString *>		*theStatuses;
	DeepFieldCutoutRequest	*r;

	printf("5.  Whole requests, with answers made up by the test\n");

	//	by name
	r = [[DeepFieldCutoutRequest alloc] initWithMap:@"CDS/P/DSS2/color" place:@"M 51" fieldOfView:0.25 width:96 height:64];
	theResult = RunRequest(r, @{theSesame: Answer(200, "%J 202.46963 +47.19519 = 13:29:52.71 +47:11:42.6\n"),
								theRecord: Answer(200, "[{\"ID\":\"CDS/P/DSS2/color\",\"obs_title\":\"DSS colored\",\"obs_copyright\":\"STScI\"}]"),
								theCutout: Answer(200, NULL)}, &theStatuses);
	Check([theResult isEqualToString:@""], [NSString stringWithFormat:@"a cutout of M 51:  %@", theResult]);
	Check([[r requested] count] == 3
		&& [[[r requested][0] absoluteString] hasPrefix:theSesame] && [[[r requested][1] absoluteString] hasPrefix:theRecord]
		&& [[[r requested][2] absoluteString] isEqualToString:[DeepFieldCutoutURL(@"CDS/P/DSS2/color", 202.46963, 47.19519, 0.25, 96, 64) absoluteString]],
		[NSString stringWithFormat:@"Sesame, the record, then the picture, at the place found:  %@", [r requested]]);
	Check(fabs([r ra] - 202.46963) < 1e-9 && fabs([r dec] - 47.19519) < 1e-9 && [[r mapTitle] isEqualToString:@"DSS colored"]
		&& [[r credit] isEqualToString:@"STScI"] && [[r picture] length] > 100, @"the place, the map's title and credit, and the picture");
	Check([theStatuses count] == 3 && [theStatuses[0] rangeOfString:@"Sesame"].location != NSNotFound,
		[NSString stringWithFormat:@"three steps shown:  %@", theStatuses]);

	//	by coordinates:  no Sesame;  and a record that can't be had doesn't matter
	r = [[DeepFieldCutoutRequest alloc] initWithMap:@"CDS/P/DSS2/color" place:@"53.1625 -27.79139" fieldOfView:0.1 width:96 height:64];
	theResult = RunRequest(r, @{theRecord: Answer(500, "Internal error"), theCutout: Answer(200, NULL)}, NULL);
	Check([theResult isEqualToString:@""] && [[r requested] count] == 2 && [r credit] == nil,
		[NSString stringWithFormat:@"coordinates ask no name, and the record may fail:  %@, %@", theResult, [r requested]]);

	//	the mistakes
	r = [[DeepFieldCutoutRequest alloc] initWithMap:@"CDS/P/DSS2/color" place:@"Nowhere" fieldOfView:0.1 width:96 height:64];
	theResult = RunRequest(r, @{theSesame: Answer(200, "#! *** Nothing found ***\n")}, NULL);
	Check([theResult rangeOfString:@"no place called"].location != NSNotFound && [[r requested] count] == NUM_NAME_SERVICES, theResult);
	r = [[DeepFieldCutoutRequest alloc] initWithMap:@"CDS/P/DSS2/color" place:@"M 51" fieldOfView:0.1 width:96 height:64];
	theResult = RunRequest(r, @{theSesame: Answer(-1, NULL)}, NULL);
	Check([theResult rangeOfString:@"couldn't be reached"].location != NSNotFound, theResult);
	r = [[DeepFieldCutoutRequest alloc] initWithMap:@"CDS/P/Nothing" place:@"10 20" fieldOfView:0.1 width:96 height:64];
	theResult = RunRequest(r, @{theRecord: Answer(200, "[]")}, NULL);
	Check([theResult rangeOfString:@"no sky map with the identifier CDS/P/Nothing"].location != NSNotFound && [[r requested] count] == 1, theResult);
	r = [[DeepFieldCutoutRequest alloc] initWithMap:@"CDS/P/DSS2/color" place:@"10 20" fieldOfView:0.1 width:96 height:64];
	theResult = RunRequest(r, @{theRecord: Answer(200, "[{\"ID\":\"CDS/P/DSS2/color\"}]"),
								theCutout: Answer(400, "<html><body><p>Error: the fov must be below 180</p></body></html>")}, NULL);
	Check([theResult rangeOfString:@"HTTP status 400"].location != NSNotFound && [theResult rangeOfString:@"the fov must be below 180"].location != NSNotFound
		&& [theResult rangeOfString:@"<p>"].location == NSNotFound, theResult);
	r = [[DeepFieldCutoutRequest alloc] initWithMap:@"CDS/P/DSS2/color" place:@"10 20" fieldOfView:0.1 width:64 height:96];
	theResult = RunRequest(r, @{theCutout: Answer(200, NULL)}, NULL);
	Check([theResult rangeOfString:@"size"].location != NSNotFound, [NSString stringWithFormat:@"a picture of another size:  %@", theResult]);
	r = [[DeepFieldCutoutRequest alloc] initWithMap:@"CDS/P/DSS2/color" place:@"95 95" fieldOfView:0.1 width:64 height:96];
	theResult = RunRequest(r, @{}, NULL);
	Check([theResult rangeOfString:@"declination"].location != NSNotFound && [[r requested] count] == 0, theResult);
}

static void TestLibrary(NSString *aFolder)
{
	DeepFieldLibrary	*theLibrary		= [DeepFieldLibrary sharedLibrary];
	NSUserDefaults		*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSFileManager		*theManager		= [NSFileManager defaultManager];
	NSString			*thePath,
						*theKey;
	const DeepFieldInfo	*f;
	NSDictionary		*theRecord;
	double				theRA,
						theDec;

	printf("6.  Sky cutouts in the list of opened images\n");
	[theDefaults removeObjectForKey:@"DeepField.OpenedImages"];
	[theLibrary setDownloadFolder:[[aFolder stringByAppendingPathComponent:@"Support"] stringByAppendingPathComponent:@"Deep Fields"]];
	[theLibrary setCacheFolder:[aFolder stringByAppendingPathComponent:@"Prepared"]];
	Check([[theLibrary skyCutoutFolder] isEqualToString:[[aFolder stringByAppendingPathComponent:@"Support"] stringByAppendingPathComponent:@"Sky Cutouts"]],
		[NSString stringWithFormat:@"the cutouts' folder is beside the downloads':  %@", [theLibrary skyCutoutFolder]]);
	[theManager createDirectoryAtPath:[theLibrary skyCutoutFolder] withIntermediateDirectories:YES attributes:nil error:NULL];
	thePath = [[theLibrary skyCutoutFolder] stringByAppendingPathComponent:@"M 51 (DSS2, 15 arcmin).jpg"];
	[TestJPEG(96, 64, false) writeToFile:thePath atomically:YES];

	theKey = [theLibrary addSkyCutoutAtPath:thePath name:@"M 51 (DSS2, 15′)" width:96 height:64
								arcsecPerPx:DeepFieldCutoutArcsecPerPixel(0.25, 96, 64) centerRA:202.46963 centerDec:47.19519
										map:@"CDS/P/DSS2/color" place:@"M 51" credit:@"STScI" terms:@"This research made use of hips2fits, a service provided by CDS."];
	f = DeepFieldWithKey(theKey);
	Check(f != NULL && f->itsSource == DeepFieldOpened && f->itsWidthPx == 96 && f->itsHeightPx == 64
		&& fabs(f->itsArcsecPerPx - DeepFieldCutoutArcsecPerPixel(0.25, 96, 64)) < 1e-12 && fabs(f->itsArcsecPerPx - 9.375) < 1e-4
		&& f->itsNorthDegCCW == 0.0 && strcmp(f->itsCredit, "STScI") == 0,
		@"the cutout's DeepFieldInfo:  96 x 64, 9.37501\"/px (2 tan 0.125\u00B0 / 96), north up, its credit");
	Check([[theLibrary cutoutMapOfOpenedImage:theKey] isEqualToString:@"CDS/P/DSS2/color"]
		&& [[theLibrary cutoutPlaceOfOpenedImage:theKey] isEqualToString:@"M 51"]
		&& [theLibrary openedImage:theKey centerRA:&theRA centerDec:&theDec] && theRA == 202.46963 && theDec == 47.19519,
		@"its map, place and center");
	theRecord = [[theDefaults arrayForKey:@"DeepField.OpenedImages"] lastObject];
	Check([theRecord[@"CutoutMap"] isEqualToString:@"CDS/P/DSS2/color"] && [theRecord[@"CutoutPlace"] isEqualToString:@"M 51"]
		&& [theRecord[@"CenterRA"] doubleValue] == 202.46963 && [theRecord[@"CenterDec"] doubleValue] == 47.19519
		&& [theRecord[@"Terms"] hasPrefix:@"This research made use of hips2fits"], [NSString stringWithFormat:@"the settings hold them:  %@", theRecord]);

	[theLibrary forgetOpenedImage:theKey];
	Check(DeepFieldWithKey(theKey) == NULL && ! [theManager fileExistsAtPath:thePath],
		@"a cutout removed from the menu leaves it, and its file goes to the Trash");
	[theDefaults removeObjectForKey:@"DeepField.OpenedImages"];
}


#pragma mark - live

static NSData *FetchOnce(NSURL *aURL, NSInteger *aStatus, NSString **anError)
{
	//	Waits for the answer (at most 2 minutes).
	__block NSData		*theData	= nil;
	__block NSInteger	theStatus	= 0;
	__block NSString	*theError	= nil;
	dispatch_semaphore_t	theDone	= dispatch_semaphore_create(0);

	[[[NSURLSession sharedSession] dataTaskWithURL:aURL completionHandler:^(NSData *aData, NSURLResponse *aResponse, NSError *anError)
	{
		theData		= aData;
		theStatus	= [aResponse isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *) aResponse statusCode] : 0;
		theError	= [anError localizedDescription];
		dispatch_semaphore_signal(theDone);
	}] resume];
	if (dispatch_semaphore_wait(theDone, dispatch_time(DISPATCH_TIME_NOW, 120 * NSEC_PER_SEC)) != 0)
		theError = @"no answer in 2 minutes";
	*aStatus	= theStatus;
	*anError	= theError;
	return theData;
}

#define MAX_TRIES		3	//	for one answer
#define MAX_MORE_TRIES	6	//	in the whole test

static NSData *Fetch(NSURL *aURL, NSInteger *aStatus, NSString **anError)
{
	//	A server's own fault (a status of 500 or more, or no answer) may pass in a moment.  So this asks up to three times,
	//	ten seconds apart.  (Version 6.3.18:  on January 2, 2027, hips2fits answered one of two like questions with the status 500.)
	static unsigned int	theNumMore	= 0;
	NSData				*theData	= FetchOnce(aURL, aStatus, anError);
	unsigned int		i;

	for (i = 1; i < MAX_TRIES && theNumMore < MAX_MORE_TRIES && (theData == nil || *aStatus == 0 || *aStatus >= 500); i++)
	{
		printf("    warning:  %s didn't answer as it should (status %ld, %s);  asking once more in 10 seconds\n", [[aURL host] UTF8String], (long) *aStatus,
			(*anError != nil ? [*anError UTF8String] : "no error"));
		[NSThread sleepForTimeInterval:10.0];
		theNumMore++;
		theData = FetchOnce(aURL, aStatus, anError);
	}
	return theData;
}

static bool ServersFault(NSData *aData, NSInteger aStatus, NSString *anError, NSString *aWhat)	//	which says nothing of the program
{
	if (aData != nil && aStatus != 0 && aStatus < 500)
		return false;
	printf("    warning:  %s wasn't checked, since the server didn't answer as it should (status %ld, %s)\n", [aWhat UTF8String], (long) aStatus,
		(anError != nil ? [anError UTF8String] : "no error"));
	return true;
}

typedef struct
{
	unsigned int	w,
					h;
	double			*v;		//	brightness, row 0 the file's first row (the top as shown)
	bool			itsColorFlag;
} Gray;

static bool ReadGray(NSData *aJPEG, Gray *aGray)
{
	//	The JPEG's pixels as the file has them, without color management:  row 0 is the file's first
	//	row, which every viewer shows at the top.
	CGImageSourceRef	theSource	= CGImageSourceCreateWithData((__bridge CFDataRef) aJPEG, NULL);
	CGImageRef			theImage	= (theSource != NULL ? CGImageSourceCreateImageAtIndex(theSource, 0, NULL) : NULL);
	CFDataRef			thePixels;
	const unsigned char	*p;
	size_t				x,
						y,
						k,
						n,
						theRowBytes,
						theBits;

	memset(aGray, 0, sizeof(*aGray));
	if (theSource != NULL)
		CFRelease(theSource);
	if (theImage == NULL)
		return false;
	aGray->w	= (unsigned int) CGImageGetWidth(theImage);
	aGray->h	= (unsigned int) CGImageGetHeight(theImage);
	n			= CGImageGetBitsPerPixel(theImage) / 8;
	theBits		= CGImageGetBitsPerComponent(theImage);
	theRowBytes	= CGImageGetBytesPerRow(theImage);
	thePixels	= CGDataProviderCopyData(CGImageGetDataProvider(theImage));
	CGImageRelease(theImage);
	if (thePixels == NULL || theBits != 8 || n == 0)
	{
		if (thePixels != NULL)
			CFRelease(thePixels);
		return false;
	}
	p = CFDataGetBytePtr(thePixels);
	aGray->v = calloc((size_t) aGray->w * aGray->h, sizeof(double));
	for (y = 0; y < aGray->h; y++)
		for (x = 0; x < aGray->w; x++)
		{
			for (k = 0; k < n && k < 3; k++)
				aGray->v[y * aGray->w + x] += p[y * theRowBytes + x * n + k];
			if (n >= 3 && (abs(p[y * theRowBytes + x * n] - p[y * theRowBytes + x * n + 1]) > 8
						|| abs(p[y * theRowBytes + x * n + 1] - p[y * theRowBytes + x * n + 2]) > 8))
				aGray->itsColorFlag = true;
		}
	CFRelease(thePixels);
	return true;
}

static void Shift(const Gray *a, const Gray *b, int *aDX, int *aDY, double *aCorrelation)
{
	//	Where the middle of a is in b:  the shift (dx, dy), in columns and rows, that best matches
	//	a(x, y) with b(x + dx, y + dy), by normalized cross-correlation over shifts of up to 48 pixels.
	int		dx,
			dy,
			x,
			y,
			x0	= (int) a->w / 4,
			y0	= (int) a->h / 4,
			x1	= 3 * (int) a->w / 4,
			y1	= 3 * (int) a->h / 4;
	double	sa,
			sb,
			saa,
			sbb,
			sab,
			n,
			r,
			theBest	= -2.0;

	*aDX = *aDY = 0;
	for (dy = -48; dy <= 48; dy++)
		for (dx = -48; dx <= 48; dx++)
		{
			if (y0 + dy < 0 || y1 + dy > (int) b->h || x0 + dx < 0 || x1 + dx > (int) b->w)
				continue;
			sa = sb = saa = sbb = sab = n = 0.0;
			for (y = y0; y < y1; y++)
				for (x = x0; x < x1; x++)
				{
					double	u	= a->v[y * a->w + x],
							v	= b->v[(y + dy) * b->w + (x + dx)];

					sa += u;  sb += v;  saa += u * u;  sbb += v * v;  sab += u * v;  n += 1.0;
				}
			r = (sab - sa * sb / n) / sqrt(fmax((saa - sa * sa / n) * (sbb - sb * sb / n), 1e-30));
			if (r > theBest)
			{
				theBest	= r;
				*aDX	= dx;
				*aDY	= dy;
			}
		}
	*aCorrelation = theBest;
}

static double HeaderNumber(NSString *aHeader, NSString *aKey)
{
	//	A FITS header card's value:  "KEY     = value / comment", in cards of 80 characters.
	NSUInteger	i;
	NSString	*theCard;
	NSScanner	*theScanner;
	double		x;

	for (i = 0; i + 80 <= [aHeader length]; i += 80)
	{
		theCard = [aHeader substringWithRange:NSMakeRange(i, 80)];
		if ([[[theCard substringToIndex:8] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] isEqualToString:aKey]
		 && [[theCard substringWithRange:NSMakeRange(8, 2)] isEqualToString:@"= "])
		{
			theScanner = [NSScanner scannerWithString:[[theCard substringFromIndex:10] stringByReplacingOccurrencesOfString:@"D" withString:@"E"]];
			if ([theScanner scanDouble:&x])
				return x;
		}
	}
	return NAN;
}

static NSString *RecordValue(NSDictionary *aRecord, NSString *aKey)
{
	id	v	= aRecord[aKey];

	if ([v isKindOfClass:[NSArray class]])
		v = [v componentsJoinedByString:@" | "];
	return [v isKindOfClass:[NSString class]] ? v : @"(none)";
}

static int TestLive(void)
{
	//	Returns 3 if some of CDS's services were away, else 0 (the checks count their own failures).
	NSData			*theData;
	NSInteger		theStatus;
	NSString		*theError,
					*theHeader,
					*theTitle,
					*theCredit,
					*theAnswer,		//	version 6.3.12
					*theHost;		//	version 6.3.18
	double			theRA,
					theDec,
					theFOV,
					theScale,
					theTangent,
					theAngular,
					theCorrelation;
	bool			theAnswerFlag;
	unsigned int	i,
					theTry,
					theNumFound		= 0,	//	version 6.3.18
					theNumAway		= 0;
	id				theList;
	NSDictionary	*theRecord;
	Gray			theBase,
					theNorth,
					theEast;
	int				dx,
					dy;
	NSURL			*theURL;

	printf("7.  CDS's services themselves\n");

	//	The services that find a place by its name, of which the program needs one (since version 6.3.18).  If none of them finds
	//	M 51, they are asked once more, as a person would.  (On 25 December 2026 CDS's own Sesame had answered without a position,
	//	between two runs in which it found M 51.)  The answers without a position are printed.
	for (theTry = 0; theTry < 2 && theNumFound == 0; theTry++)
	{
		if (theTry > 0)
		{
			printf("    warning:  no service found M 51;  asking once more in 10 seconds\n");
			[NSThread sleepForTimeInterval:10.0];
		}
		for (i = 0; i < NUM_NAME_SERVICES; i++)
		{
			theURL		= DeepFieldNameURL(@"M 51", i);
			theHost		= [theURL host];
			theData		= FetchOnce(theURL, &theStatus, &theError);
			theAnswer	= (theData != nil ? [[NSString alloc] initWithData:theData encoding:NSUTF8StringEncoding] : nil);
			if (theData == nil)
				printf("    a place by its name:  %s couldn't be reached (%s)\n", [theHost UTF8String], [theError UTF8String]);
			else
			if (theStatus == 200 && DeepFieldReadNameAnswer(theData, i, &theRA, &theDec, &theAnswerFlag))
			{
				theNumFound++;
				Check(DeepFieldAngleBetween(theRA, theDec, 202.4696, 47.1952) < (i == NAMES_NED ? 0.05 : 0.01),
					[NSString stringWithFormat:@"%@ finds M 51 near 202.4696 +47.1952:  %.5f %+.5f", theHost, theRA, theDec]);
				printf("    a place by its name:  M 51 at %.5f %+.5f (%s), says %s\n", theRA, theDec, [DeepFieldPositionText(theRA, theDec) UTF8String], [theHost UTF8String]);
			}
			else
			{
				Check(theStatus != 200 || theAnswer == nil || ([theAnswer rangeOfString:@"%J"].location == NSNotFound && [theAnswer rangeOfString:@"\"Position\""].location == NSNotFound),
					[NSString stringWithFormat:@"the program can read the position that %@ gives", theHost]);
				printf("    a place by its name:  %s answered without a position (status %ld);  its answer began:  %s\n", [theHost UTF8String], (long) theStatus,
					(theAnswer != nil ? [[[theAnswer substringToIndex:MIN((NSUInteger) 400, [theAnswer length])] stringByReplacingOccurrencesOfString:@"\n" withString:@" | "] UTF8String] : "(not text)"));
			}
		}
	}
	if (theNumFound == 0)
	{
		theNumAway++;
		printf("    warning:  no service found M 51.\n");
	}

	//	the five maps:  their records, and a small cutout of each at the place that the record suggests
	for (i = 0; i < NUM_DEEP_FIELD_SKY_MAPS; i++)
	{
		theData = Fetch(DeepFieldSkyMapRecordURL(@(gDeepFieldSkyMaps[i].itsID)), &theStatus, &theError);
		if (theData == nil || theStatus >= 500)	//	(version 6.3.18:  this is no fault of the program's)
		{
			theNumAway++;
			printf("    warning:  %s:  the MocServer gave no record (status %ld, %s)\n", gDeepFieldSkyMaps[i].itsID, (long) theStatus,
				theError != nil ? [theError UTF8String] : "no error");
			continue;
		}
		theList = (theData != nil ? [NSJSONSerialization JSONObjectWithData:theData options:0 error:NULL] : nil);
		theRecord = ([theList isKindOfClass:[NSArray class]] && [theList count] > 0 && [theList[0] isKindOfClass:[NSDictionary class]] ? theList[0] : nil);
		Check(theStatus == 200 && theRecord != nil
			&& DeepFieldReadSkyMapRecord(theData, @(gDeepFieldSkyMaps[i].itsID), &theTitle, &theCredit) == nil,
			[NSString stringWithFormat:@"%s:  the MocServer has its record (status %ld, %@)", gDeepFieldSkyMaps[i].itsID, (long) theStatus, theError]);
		if (theRecord == nil)
			continue;
		printf("    %s\n", gDeepFieldSkyMaps[i].itsID);
		for (NSString *theKey in @[@"obs_title", @"obs_copyright", @"obs_copyright_url", @"obs_ack", @"prov_progenitor",
									@"hips_order", @"hips_pixel_scale", @"hips_tile_format", @"moc_sky_fraction",
									@"hips_initial_ra", @"hips_initial_dec", @"hips_initial_fov", @"bib_reference", @"obs_regime"])
			printf("        %-18s %s\n", [theKey UTF8String], [RecordValue(theRecord, theKey) UTF8String]);

		theRA	= [RecordValue(theRecord, @"hips_initial_ra")	doubleValue];
		theDec	= [RecordValue(theRecord, @"hips_initial_dec")	doubleValue];
		theFOV	= fmin(fmax([RecordValue(theRecord, @"hips_initial_fov") doubleValue], 0.01), 0.2);
		if (theRecord[@"hips_initial_ra"] == nil || theRecord[@"hips_initial_dec"] == nil)
		{
			theRA	= 202.4696;	//	(M 51)
			theDec	= 47.1952;
		}
		theURL	= DeepFieldCutoutURL(@(gDeepFieldSkyMaps[i].itsID), theRA, theDec, theFOV, 192, 128);
		theData	= Fetch(theURL, &theStatus, &theError);
		if (theData == nil || theStatus >= 500)
		{
			theNumAway++;
			printf("    warning:  %s:  hips2fits gave no cutout (status %ld, %s)\n", gDeepFieldSkyMaps[i].itsID, (long) theStatus,
				theError != nil ? [theError UTF8String] : "no error");
			continue;
		}
		theError = (theData != nil && theStatus == 200 ? DeepFieldCheckCutout(theData, 192, 128) :
					[NSString stringWithFormat:@"status %ld, %@", (long) theStatus, theError]);
		Check(theError == nil, [NSString stringWithFormat:@"%s:  a cutout of 192 x 128 at %.5f %+.5f, %.3g degrees:  %@",
								gDeepFieldSkyMaps[i].itsID, theRA, theDec, theFOV, theError]);
		if (theError == nil && ReadGray(theData, &theBase))
		{
			printf("        cutout:  %u x %u, %s, %lu bytes\n", theBase.w, theBase.h, theBase.itsColorFlag ? "in color" : "gray", (unsigned long) [theData length]);
			Check(theBase.itsColorFlag, [NSString stringWithFormat:@"%s:  the cutout is in color", gDeepFieldSkyMaps[i].itsID]);
			free(theBase.v);
		}
	}

	//	How hips2fits turns its pictures:  three of the Digitized Sky Survey at M 51, the second centered
	//	an eighth of the width to the north, the third an eighth of it to the east.  With north up, the
	//	galaxy moves down in the second;  with east to the left, as on the sky, it moves right in the third.
	if (theNumAway > (theNumFound == 0 ? 1 : 0))
	{
		printf("    warning:  the other checks of hips2fits weren't made.\n");
		return 3;
	}
	printf("    How hips2fits turns its JPEG pictures (DSS2 color at M 51, 256 x 256, 0.5 degree)\n");
	theRA	= 202.4696;
	theDec	= 47.1952;
	theData	= Fetch(DeepFieldCutoutURL(@"CDS/P/DSS2/color", theRA, theDec, 0.5, 256, 256), &theStatus, &theError);
	if (ServersFault(theData, theStatus, theError, @"how hips2fits turns its pictures"))
		theNumAway++;
	else
	if ( ! (theStatus == 200 && ReadGray(theData, &theBase)) )
		Check(false, [NSString stringWithFormat:@"the first picture (status %ld, %@)", (long) theStatus, theError]);
	else
	{
		theData = Fetch(DeepFieldCutoutURL(@"CDS/P/DSS2/color", theRA, theDec + 0.0625, 0.5, 256, 256), &theStatus, &theError);
		if (ServersFault(theData, theStatus, theError, @"that north is up in hips2fits's pictures"))
			theNumAway++;
		else
		if (theStatus == 200 && ReadGray(theData, &theNorth))
		{
			Shift(&theBase, &theNorth, &dx, &dy, &theCorrelation);
			printf("        centered to the north:  the picture moved %d columns right, %d rows down (correlation %.3f)\n", dx, dy, theCorrelation);
			Check(abs(dx) <= 2 && abs(dy - 32) <= 2 && theCorrelation > 0.5,
				[NSString stringWithFormat:@"north is up:  expected 0 columns, 32 rows down;  measured %d, %d", dx, dy]);
			free(theNorth.v);
		}
		else
			Check(false, @"the second picture");
		theData = Fetch(DeepFieldCutoutURL(@"CDS/P/DSS2/color", theRA + 0.0625 / cos(theDec * M_PI / 180.0), theDec, 0.5, 256, 256), &theStatus, &theError);
		if (ServersFault(theData, theStatus, theError, @"that east is to the left in hips2fits's pictures"))
			theNumAway++;
		else
		if (theStatus == 200 && ReadGray(theData, &theEast))
		{
			Shift(&theBase, &theEast, &dx, &dy, &theCorrelation);
			printf("        centered to the east:  the picture moved %d columns right, %d rows down (correlation %.3f)\n", dx, dy, theCorrelation);
			Check(abs(dx - 32) <= 2 && abs(dy) <= 2 && theCorrelation > 0.5,
				[NSString stringWithFormat:@"east is to the left:  expected 32 columns right, 0 rows;  measured %d, %d", dx, dy]);
			free(theEast.v);
		}
		else
			Check(false, @"the third picture");
		free(theBase.v);
	}

	//	How hips2fits scales them:  a FITS file 200 x 100 pixels with a fov of 20 degrees.  Pixels
	//	fov / width apart in the tangent plane would give 0.1 degree;  a width that spans the fov as an
	//	angle gives 2 tan(fov/2) / width at the center, 0.10102792 degree, which is what hips2fits
	//	gave on 13 December 2026.
	theURL = [NSURL URLWithString:[[DeepFieldCutoutURL(@"CDS/P/DSS2/red", 180.0, 0.0, 20.0, 200, 100) absoluteString]
				stringByReplacingOccurrencesOfString:@"&format=jpg" withString:@"&format=fits"]];
	theData = Fetch(theURL, &theStatus, &theError);
	if (ServersFault(theData, theStatus, theError, @"how hips2fits scales its pictures"))
		return 3;
	theHeader = (theData != nil && [theData length] >= 2880 ?
				[[NSString alloc] initWithData:[theData subdataWithRange:NSMakeRange(0, MIN([theData length], (NSUInteger) 5 * 2880))] encoding:NSASCIIStringEncoding] : nil);
	Check(theStatus == 200 && [theHeader hasPrefix:@"SIMPLE  ="], [NSString stringWithFormat:@"a FITS file (status %ld, %@)", (long) theStatus, theError]);
	if ([theHeader hasPrefix:@"SIMPLE  ="])
	{
		theScale = HeaderNumber(theHeader, @"CDELT1");
		if (isnan(theScale))
			theScale = HeaderNumber(theHeader, @"CD1_1");	//	(north up:  CD2_1 is 0)
		theTangent = 20.0 / 200.0;
		theAngular = 2.0 * tan(10.0 * M_PI / 180.0) / 200.0 * 180.0 / M_PI;
		printf("        FITS header:  NAXIS1 %g, NAXIS2 %g, CTYPE TAN, CDELT1 %.8g, CDELT2 %.8g, CD1_1 %.8g, CD2_2 %.8g, CRPIX %g %g\n",
			HeaderNumber(theHeader, @"NAXIS1"), HeaderNumber(theHeader, @"NAXIS2"), HeaderNumber(theHeader, @"CDELT1"),
			HeaderNumber(theHeader, @"CDELT2"), HeaderNumber(theHeader, @"CD1_1"), HeaderNumber(theHeader, @"CD2_2"),
			HeaderNumber(theHeader, @"CRPIX1"), HeaderNumber(theHeader, @"CRPIX2"));
		printf("        the scale is %.8g degree a pixel:  fov / width would be %.8g, 2 tan(fov/2) / width %.8g\n",
			fabs(theScale), theTangent, theAngular);
		Check(fabs(fabs(theScale) - theAngular) < 1e-7 && fabs(fabs(theScale) - DeepFieldCutoutArcsecPerPixel(20.0, 200, 100) / 3600.0) < 1e-9,
			[NSString stringWithFormat:@"hips2fits's pixels are 2 tan(fov/2) / width apart, as the program takes them:  %.8g", fabs(theScale)]);
		Check(theScale < 0.0, @"east to the left in the FITS file too (CDELT1 below zero)");
	}
	return (theNumAway == 0 ? 0 : 3);
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSString	*theFolder;
		bool		theLiveFlag	= (argc > 1 && strcmp(argv[1], "--live") == 0);
		int			theLiveResult	= 0;

		theFolder = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"test-sky-cutouts-%d", getpid()]];
		[[NSFileManager defaultManager] createDirectoryAtPath:theFolder withIntermediateDirectories:YES attributes:nil error:NULL];

		printf("Deep Field window, sky cutouts\n");
		TestPositions();
		TestAnswersAndAddresses();
		TestPictures();
		TestRequests();
		TestNameServices();
		TestLibrary(theFolder);
		if (theLiveFlag)
			theLiveResult = TestLive();

		[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];
		printf("sky cutouts:  %u checks, %u failed%s\n", gChecks, gFailures,
			theLiveFlag ? (theLiveResult == 3 ? " (some of CDS's services were away)" : " (with CDS's services)") : "");
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures != 0 ? 1 : theLiveResult;
	}
}
