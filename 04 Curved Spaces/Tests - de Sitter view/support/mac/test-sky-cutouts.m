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
//	-	Sesame's answers, the sky maps' records, and the addresses asked of CDS's services;
//	-	the check of a returned picture (a JPEG of the size asked for, not black all over);
//	-	whole requests, with answers made up by the test instead of the network;
//	-	the list of sky cutouts in the settings, and a cutout's file moved to the Trash when it's removed.
//
//	With --live it also asks CDS's services themselves, a few small requests:  Sesame for M 51, the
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
//					3	only with --live:  CDS's services couldn't be reached, so those checks weren't made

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

static void TestAnswersAndAddresses(void)
{
	double		theRA,
				theDec;
	NSString	*theTitle,
				*theCredit,
				*theError,
				*theURL;

	printf("3.  Sesame's answers, the sky maps' records, and the addresses\n");
	Check(DeepFieldReadSesameAnswer(@"# M 51\t#Q1234\n#=S=Simbad (CDS, via url):    1\n%@ 503952\n%I.0 M 51\n%C.0 Sy2\n"
										@"%J.E [0.12 0.12 0] A 2006AJ....131.1163S\n%J 202.46963 +47.19519 = 13:29:52.71 +47:11:42.6\n#====Done (2026-Dec-13)====\n",
									&theRA, &theDec)
		&& fabs(theRA - 202.46963) < 1e-9 && fabs(theDec - 47.19519) < 1e-9,
		[NSString stringWithFormat:@"Sesame's answer for M 51:  %.5f %+.5f", theRA, theDec]);
	Check(DeepFieldReadSesameAnswer(@"#=N=NED:    1\n%J 53.16250 -27.79139 = 03 32 39.00 -27 47 29.0\n", &theRA, &theDec)
		&& fabs(theRA - 53.1625) < 1e-9 && fabs(theDec + 27.79139) < 1e-9, @"an answer south of the equator");
	Check( ! DeepFieldReadSesameAnswer(@"# Nowhere\t#\n#=S=Simbad:\n#! *** Nothing found *** \n", &theRA, &theDec)
		&& isnan(theRA) && isnan(theDec), @"an answer that found nothing");

	theURL = [DeepFieldSesameURL(@"M 51") absoluteString];
	Check([theURL isEqualToString:@"https://cds.unistra.fr/cgi-bin/nph-sesame/A?M%2051"], theURL);
	theURL = [DeepFieldSesameURL(@"NGC 1365+x&y") absoluteString];
	Check([theURL isEqualToString:@"https://cds.unistra.fr/cgi-bin/nph-sesame/A?NGC%201365%2Bx%26y"], theURL);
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
	Check([theResult rangeOfString:@"no place called"].location != NSNotFound && [[r requested] count] == 1, theResult);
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

static NSData *Fetch(NSURL *aURL, NSInteger *aStatus, NSString **anError)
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
	//	Returns 3 if CDS's services couldn't be reached, else 0 (the checks count their own failures).
	NSData			*theData;
	NSInteger		theStatus;
	NSString		*theError,
					*theHeader,
					*theTitle,
					*theCredit,
					*theAnswer	= nil;	//	version 6.3.12
	double			theRA,
					theDec,
					theFOV,
					theScale,
					theTangent,
					theAngular,
					theCorrelation;
	unsigned int	i;
	bool			theFound	= false;	//	version 6.3.12
	id				theList;
	NSDictionary	*theRecord;
	Gray			theBase,
					theNorth,
					theEast;
	int				dx,
					dy;
	NSURL			*theURL;

	printf("7.  CDS's services themselves\n");
	theRA	= NAN;
	theDec	= NAN;

	//	Sesame.  (Version 6.3.12:  when Sesame answers without a position, as it did once on 25 December 2026
	//	between two runs in which it answered, it is asked once more 10 seconds later, and its answer is printed
	//	if the check still fails.  A person who meets such an answer in the program can simply ask again.)
	for (i = 0; i < 2; i++)
	{
		theData = Fetch(DeepFieldSesameURL(@"M 51"), &theStatus, &theError);
		if (theData == nil)
		{
			printf("    warning:  Sesame couldn't be reached (%s);  the live checks weren't made.\n", [theError UTF8String]);
			return 3;
		}
		theAnswer = [[NSString alloc] initWithData:theData encoding:NSUTF8StringEncoding];
		theRA		= NAN;
		theDec		= NAN;
		theFound	= (theStatus == 200 && DeepFieldReadSesameAnswer(theAnswer, &theRA, &theDec));
		if (theFound)
			break;
		if (i == 0)
		{
			printf("    warning:  Sesame answered without a position (status %ld);  asking once more in 10 seconds\n", (long) theStatus);
			[NSThread sleepForTimeInterval:10.0];
		}
	}
	Check(theFound
		&& fabs(theRA - 202.4696) < 0.01 && fabs(theDec - 47.1952) < 0.01,
		[NSString stringWithFormat:@"Sesame finds M 51 near 202.4696 +47.1952:  status %ld, %.5f %+.5f;  its answer began:  %@", (long) theStatus, theRA, theDec,
			(theAnswer != nil ? [theAnswer substringToIndex:MIN((NSUInteger) 400, [theAnswer length])] : @"(not text)")]);
	printf("    Sesame:  M 51 at %.5f %+.5f (%s)\n", theRA, theDec, [DeepFieldPositionText(theRA, theDec) UTF8String]);

	//	the five maps:  their records, and a small cutout of each at the place that the record suggests
	for (i = 0; i < NUM_DEEP_FIELD_SKY_MAPS; i++)
	{
		theData = Fetch(DeepFieldSkyMapRecordURL(@(gDeepFieldSkyMaps[i].itsID)), &theStatus, &theError);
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
	printf("    How hips2fits turns its JPEG pictures (DSS2 color at M 51, 256 x 256, 0.5 degree)\n");
	theRA	= 202.4696;
	theDec	= 47.1952;
	theData	= Fetch(DeepFieldCutoutURL(@"CDS/P/DSS2/color", theRA, theDec, 0.5, 256, 256), &theStatus, &theError);
	if ( ! (theData != nil && theStatus == 200 && ReadGray(theData, &theBase)) )
		Check(false, [NSString stringWithFormat:@"the first picture (status %ld, %@)", (long) theStatus, theError]);
	else
	{
		theData = Fetch(DeepFieldCutoutURL(@"CDS/P/DSS2/color", theRA, theDec + 0.0625, 0.5, 256, 256), &theStatus, &theError);
		if (theData != nil && theStatus == 200 && ReadGray(theData, &theNorth))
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
		if (theData != nil && theStatus == 200 && ReadGray(theData, &theEast))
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
	return 0;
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
		TestLibrary(theFolder);
		if (theLiveFlag)
			theLiveResult = TestLive();

		[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];
		printf("sky cutouts:  %u checks, %u failed%s\n", gChecks, gFailures,
			theLiveFlag ? (theLiveResult == 3 ? " (CDS not reached)" : " (with CDS's services)") : "");
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures != 0 ? 1 : theLiveResult;
	}
}
