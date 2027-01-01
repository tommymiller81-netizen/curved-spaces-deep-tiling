//	test-program-icon.m
//
//	Added December 2026 (version 6.2.2).  See "Tests on GitHub" in "Read Me - Tests.txt".
//
//	Tests, with the program's own code (CurvedSpacesDeepField.m), on a Mac:
//
//	-	the field the Deep Field window opens on:  pinned, last, Webb's First Deep Field, or the first
//		field of the window's menu that this copy of the program has;
//	-	which fields the three icons that come with the program were made from, and the part of any
//		other field that an icon made at run time shows;
//	-	an icon made at run time:  its size, its round corners, its picture, its shadow below and the
//		light line inside its edge;
//	-	a part of a prepared image read from its tiles, across the tiles' edges and at a coarser level,
//		the right way up;
//	-	the Program Icon submenu's items, the setting they keep, and its two pictures' items dimmed in a
//		program without the folder Program Icons;
//	-	since version 6.3.15, when it's given the path of "Read Me - Deep Tiling.txt", that the Read Me has the
//		three pictures' credits, as the items' hover explanations say.
//
//	It opens no window and needs no network.  It writes a picture of 2600 x 1800 pixels and its prepared
//	tiles into a folder of its own in the temporary folder, and removes them.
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
//			"Tests - de Sitter view/support/mac/test-program-icon.m" \
//			-o /tmp/test-program-icon
//		/tmp/test-program-icon "Read Me - Deep Tiling.txt"
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed)

#import "CurvedSpacesDeepField.h"
#import "CurvedSpacesExplained.h"	//	since version 6.3.15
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

#pragma mark the opening field

static void TestOpeningField(void)
{
	bool	(^theAll)(const DeepFieldInfo *)		= ^bool(const DeepFieldInfo *f) { (void) f; return true; };
	bool	(^theNone)(const DeepFieldInfo *)		= ^bool(const DeepFieldInfo *f) { (void) f; return false; };
	bool	(^theNoSMACS)(const DeepFieldInfo *)	= ^bool(const DeepFieldInfo *f) { return strcmp(f->itsKey, "SMACS0723_2022") != 0; };
	bool	(^theOnlyGLIMPSE)(const DeepFieldInfo *)	= ^bool(const DeepFieldInfo *f) { return strcmp(f->itsKey, "AbellS1063_GLIMPSE_2026") == 0; };
	bool	(^theRomanAndCOSMOSWeb)(const DeepFieldInfo *)	= ^bool(const DeepFieldInfo *f)
		{ return strcmp(f->itsKey, "Abell3128_Roman_2026") == 0 || strcmp(f->itsKey, "COSMOS-Web_2025") == 0; };
	NSString	*k;

	printf("1.  The field the Deep Field window opens on\n");

	Check(DeepFieldWithKey(@DEEP_FIELD_FIRST_FIELD) != NULL, @"the first field is one of the program's fields");
	k = DeepFieldOpeningKey(nil, nil, theAll);
	Check([k isEqualToString:@"SMACS0723_2022"], [NSString stringWithFormat:@"the first time, Webb's First Deep Field (%@)", k]);
	k = DeepFieldOpeningKey(nil, nil, theNoSMACS);
	Check([k isEqualToString:@(gDeepFields[0].itsKey)] && strcmp(gDeepFields[0].itsTelescope, "Hubble") == 0,
		[NSString stringWithFormat:@"the first time, without that field's image, the menu's first field (%@)", k]);
	k = DeepFieldOpeningKey(nil, nil, theOnlyGLIMPSE);
	Check([k isEqualToString:@"AbellS1063_GLIMPSE_2026"], [NSString stringWithFormat:@"or the one field that is there (%@)", k]);
	k = DeepFieldOpeningKey(nil, nil, theRomanAndCOSMOSWeb);
	Check([k isEqualToString:@"COSMOS-Web_2025"],
		[NSString stringWithFormat:@"Webb's fields before Roman's, as in the menu, though the table lists Roman's first (%@)", k]);
	k = DeepFieldOpeningKey(nil, nil, theNone);
	Check([k isEqualToString:@"SMACS0723_2022"], [NSString stringWithFormat:@"with no field at all, Webb's First Deep Field, to download (%@)", k]);
	k = DeepFieldOpeningKey(nil, nil, nil);
	Check([k isEqualToString:@"SMACS0723_2022"], [NSString stringWithFormat:@"with nothing to ask, Webb's First Deep Field (%@)", k]);
	k = DeepFieldOpeningKey(nil, @"XDF_2012", theNone);
	Check([k isEqualToString:@"XDF_2012"], [NSString stringWithFormat:@"the field shown last, even when its image isn't there (%@)", k]);
	k = DeepFieldOpeningKey(@"HUDF_2014_UV", @"XDF_2012", theAll);
	Check([k isEqualToString:@"HUDF_2014_UV"], [NSString stringWithFormat:@"a pinned field before the field shown last (%@)", k]);
	k = DeepFieldOpeningKey(@"Opened-gone", @"XDF_2012", theAll);
	Check([k isEqualToString:@"XDF_2012"], [NSString stringWithFormat:@"a pinned field no longer known is passed over (%@)", k]);
	k = DeepFieldOpeningKey(@"Opened-gone", @"Opened-gone-too", theAll);
	Check([k isEqualToString:@"SMACS0723_2022"], [NSString stringWithFormat:@"and a last field no longer known too (%@)", k]);
}

#pragma mark the icons' fields and parts

static void TestIconFields(void)
{
	unsigned int	x,
					y,
					s;

	printf("2.  The fields of the three icons, and the part of any other field\n");

	Check([DeepFieldIconOfField("HUDF_2014_UV") isEqualToString:DeepFieldIconHubble], @"Hubble's icon comes from the Ultra Deep Field 2014");
	Check([DeepFieldIconOfField("AbellS1063_GLIMPSE_2026") isEqualToString:DeepFieldIconGLIMPSE], @"GLIMPSE's from Abell S1063");
	Check([DeepFieldIconOfField("Abell3128_Roman_2026") isEqualToString:DeepFieldIconRoman], @"Roman's from Abell 3128");
	Check(DeepFieldIconOfField("SMACS0723_2022") == nil && DeepFieldIconOfField("HUDF_2004") == nil && DeepFieldIconOfField(NULL) == nil,
		@"no other field has an icon that comes with the program");
	Check(DeepFieldWithKey(@"HUDF_2014_UV") != NULL && DeepFieldWithKey(@"AbellS1063_GLIMPSE_2026") != NULL
	   && DeepFieldWithKey(@"Abell3128_Roman_2026") != NULL, @"the three fields are in the table");
	Check([DEEP_FIELD_BUILT_IN_ICON isEqualToString:DeepFieldIconHubble], @"Hubble's icon is the one built in");

	DeepFieldIconPart(14000, 8000, &x, &y, &s);
	Check(s == 3200 && x == 5400 && y == 2400, [NSString stringWithFormat:@"a wide image:  the middle 0.4 of its height (%u, %u, %u)", x, y, s]);
	DeepFieldIconPart(5000, 5000, &x, &y, &s);
	Check(s == 2000 && x == 1500 && y == 1500, [NSString stringWithFormat:@"a square image (%u, %u, %u)", x, y, s]);
	DeepFieldIconPart(1000, 3000, &x, &y, &s);
	Check(s == 512 && x == 244 && y == 1244, [NSString stringWithFormat:@"a narrow image:  at least 512 pixels (%u, %u, %u)", x, y, s]);
	DeepFieldIconPart(600, 400, &x, &y, &s);
	Check(s == 400 && x == 100 && y == 0, [NSString stringWithFormat:@"a small image:  all of its smaller side (%u, %u, %u)", x, y, s]);
}

#pragma mark pixels

typedef struct
{
	unsigned int	w,
					h;
	uint8_t			*p;		//	RGBA, premultiplied, rows from the top
} Pixels;

static Pixels ReadPixels(CGImageRef anImage)
{
	Pixels			thePixels	= {0, 0, NULL};
	CGColorSpaceRef	theSpace;
	CGContextRef	c;

	if (anImage == NULL)
		return thePixels;
	thePixels.w	= (unsigned int) CGImageGetWidth (anImage);
	thePixels.h	= (unsigned int) CGImageGetHeight(anImage);
	thePixels.p	= calloc((size_t) thePixels.w * thePixels.h, 4);
	theSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	c			= CGBitmapContextCreate(thePixels.p, thePixels.w, thePixels.h, 8, 4 * thePixels.w, theSpace,
										(CGBitmapInfo) kCGImageAlphaPremultipliedLast);
	CGColorSpaceRelease(theSpace);
	if (c != NULL)
	{
		CGContextDrawImage(c, CGRectMake(0.0, 0.0, thePixels.w, thePixels.h), anImage);
		CGContextRelease(c);
	}
	return thePixels;
}

static const uint8_t *Pixel(Pixels aPixels, unsigned int x, unsigned int y)	//	y down from the top
{
	return aPixels.p + 4 * ((size_t) y * aPixels.w + x);
}

static CGImageRef CreateFilledImage(unsigned int w, unsigned int h, uint8_t r, uint8_t g, uint8_t b)
{
	CGColorSpaceRef	theSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef	c			= CGBitmapContextCreate(NULL, w, h, 8, 0, theSpace, (CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	CGImageRef		theImage;

	CGColorSpaceRelease(theSpace);
	CGContextSetRGBFillColor(c, r / 255.0, g / 255.0, b / 255.0, 1.0);
	CGContextFillRect(c, CGRectMake(0.0, 0.0, w, h));
	theImage = CGBitmapContextCreateImage(c);
	CGContextRelease(c);
	return theImage;
}

#pragma mark the icon made at run time

static void TestIconImage(void)
{
	CGImageRef		thePicture	= CreateFilledImage(300, 300, 200, 40, 10),
					theIcon		= DeepFieldCreateIconImage(thePicture);
	Pixels			p			= ReadPixels(theIcon);
	const uint8_t	*q;

	printf("3.  An icon made at run time\n");

	Check(DeepFieldCreateIconImage(NULL) == NULL, @"no picture, no icon");
	Check(theIcon != NULL && p.w == DEEP_FIELD_ICON_CANVAS && p.h == DEEP_FIELD_ICON_CANVAS,
		[NSString stringWithFormat:@"the icon is %u x %u pixels", p.w, p.h]);
	if (p.p != NULL && p.w == DEEP_FIELD_ICON_CANVAS && p.h == DEEP_FIELD_ICON_CANVAS)
	{
		q = Pixel(p, 512, 512);
		Check(q[3] == 255 && abs(q[0] - 200) <= 2 && abs(q[1] - 40) <= 2 && abs(q[2] - 10) <= 2,
			[NSString stringWithFormat:@"its middle is the picture:  %d %d %d %d", q[0], q[1], q[2], q[3]]);
		q = Pixel(p, 300, 300);
		Check(q[3] == 255, [NSString stringWithFormat:@"inside the shape it is opaque (alpha %d)", q[3]]);
		q = Pixel(p, 5, 5);
		Check(q[3] == 0, [NSString stringWithFormat:@"the canvas's corner is clear (alpha %d)", q[3]]);
		q = Pixel(p, 112, 112);
		Check(q[3] < 60, [NSString stringWithFormat:@"the square's corner is cut round (alpha %d)", q[3]]);
		q = Pixel(p, 512, 104);
		Check(q[3] == 255 && q[1] < 60, [NSString stringWithFormat:@"4 pixels inside the top edge, the picture (%d %d %d %d)", q[0], q[1], q[2], q[3]]);
		q = Pixel(p, 512, 101);
		Check(q[3] == 255 && q[1] >= 70, [NSString stringWithFormat:@"1 pixel inside it, the light line (%d %d %d %d)", q[0], q[1], q[2], q[3]]);
		Check(Pixel(p, 512, 930)[3] > Pixel(p, 512, 94)[3] + 20 && Pixel(p, 512, 930)[3] < 120
		   && Pixel(p, 512, 930)[0] == 0 && Pixel(p, 512, 930)[1] == 0,
			[NSString stringWithFormat:@"a soft black shadow below the shape (alpha %d), little above it (alpha %d)",
				Pixel(p, 512, 930)[3], Pixel(p, 512, 94)[3]]);
		Check(Pixel(p, 512, 1010)[3] < 5, [NSString stringWithFormat:@"and none far below it (alpha %d)", Pixel(p, 512, 1010)[3]]);
	}
	free(p.p);
	if (theIcon != NULL)
		CGImageRelease(theIcon);
	CGImageRelease(thePicture);
}

#pragma mark a part of a prepared image

#define TEST_W	2600
#define TEST_H	1800

static uint8_t TestRed  (double x)	{ return (uint8_t) lround(x * 255.0 / (TEST_W - 1)); }
static uint8_t TestGreen(double y)	{ return (uint8_t) lround(y * 255.0 / (TEST_H - 1)); }

static NSString *WriteTestImage(NSString *aFolder)
{
	//	red growing to the right, green growing downward, blue 128
	NSString				*thePath	= [aFolder stringByAppendingPathComponent:@"gradient.png"];
	CGColorSpaceRef			theSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	uint8_t					*b			= calloc((size_t) TEST_W * TEST_H, 4);
	CGContextRef			c;
	CGImageRef				theImage;
	CGImageDestinationRef	theDestination;
	unsigned int			x,
							y;
	bool					theWrittenFlag	= false;

	for (y = 0; y < TEST_H; y++)		//	rows from the top
		for (x = 0; x < TEST_W; x++)
		{
			b[4 * ((size_t) y * TEST_W + x) + 0] = TestRed(x);
			b[4 * ((size_t) y * TEST_W + x) + 1] = TestGreen(y);
			b[4 * ((size_t) y * TEST_W + x) + 2] = 128;
			b[4 * ((size_t) y * TEST_W + x) + 3] = 255;
		}
	c = CGBitmapContextCreate(b, TEST_W, TEST_H, 8, 4 * TEST_W, theSpace, (CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	CGColorSpaceRelease(theSpace);
	theImage = CGBitmapContextCreateImage(c);
	CGContextRelease(c);
	free(b);
	theDestination = CGImageDestinationCreateWithURL((__bridge CFURLRef) [NSURL fileURLWithPath:thePath],
						(__bridge CFStringRef) [UTTypePNG identifier], 1, NULL);
	if (theDestination != NULL)
	{
		CGImageDestinationAddImage(theDestination, theImage, NULL);
		theWrittenFlag = CGImageDestinationFinalize(theDestination);
		CFRelease(theDestination);
	}
	CGImageRelease(theImage);
	return theWrittenFlag ? thePath : nil;
}

static void TestPyramidPart(NSString *aFolder)
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSString			*thePath,
						*theKey,
						*theError;
	const DeepFieldInfo	*f;
	DeepFieldPyramid	*thePyramid;
	CGImageRef			thePart;
	Pixels				p;
	const uint8_t		*q;
	unsigned int		i,
						j,
						theBad;

	printf("4.  A part of a prepared image, from its tiles\n");

	[theLibrary setCacheFolder:[aFolder stringByAppendingPathComponent:@"Prepared"]];
	thePath = WriteTestImage(aFolder);
	Check(thePath != nil, @"the test picture is written");
	if (thePath == nil)
		return;
	theKey	= [theLibrary addOpenedImageAtPath:thePath name:@"Gradient test" width:TEST_W height:TEST_H
								  arcsecPerPx:0.1 northDegCCW:0.0 mirrored:false fromTags:false credit:nil terms:nil];
	f		= DeepFieldWithKey(theKey);
	Check(f != NULL, @"the test picture is a field");
	if (f == NULL)
		return;
	thePyramid	= [[DeepFieldPyramid alloc] initWithField:f imagePath:thePath cacheFolder:[theLibrary cacheFolder]];
	theError	= [thePyramid prepareWithProgress:NULL cancelled:NULL];
	Check(theError == nil && [thePyramid isPrepared] && [thePyramid numLevels] == 3,
		[NSString stringWithFormat:@"its image is prepared, in %u levels (%@)", [thePyramid numLevels], theError]);

	Check(DeepFieldCreatePyramidPart(nil, 0, 0, 100, 100) == NULL, @"no image, no part");
	Check(DeepFieldCreatePyramidPart(thePyramid, 2500, 0, 200, 100) == NULL, @"no part that leaves the image");

	//	at the finest level, across the tiles' edges (1024 pixels):  pixel for pixel
	thePart	= DeepFieldCreatePyramidPart(thePyramid, 900, 900, 300, 300);
	p		= ReadPixels(thePart);
	Check(p.w == 300 && p.h == 300, [NSString stringWithFormat:@"a part of 300 pixels at the finest level is %u x %u", p.w, p.h]);
	if (p.w == 300 && p.h == 300)
	{
		theBad = 0;
		for (j = 0; j < 300; j += 1)
			for (i = 0; i < 300; i += 1)
			{
				q = Pixel(p, i, j);
				if (abs(q[0] - TestRed(900 + i)) > 1 || abs(q[1] - TestGreen(900 + j)) > 1 || abs(q[2] - 128) > 1)
					theBad++;
			}
		Check(theBad == 0, [NSString stringWithFormat:@"each of its pixels is the image's, the right way up, across four tiles (%u differ)", theBad]);
		q = Pixel(p, 0, 0);
		Check(abs(q[1] - TestGreen(900)) <= 1, [NSString stringWithFormat:@"its top row is the image's row 900 (green %d)", q[1]]);
	}
	free(p.p);
	if (thePart != NULL)
		CGImageRelease(thePart);

	//	at a coarser level:  the average of each 4 x 4 block
	thePart	= DeepFieldCreatePyramidPart(thePyramid, 1000, 600, 1200, 300);
	p		= ReadPixels(thePart);
	Check(p.w == 300 && p.h == 300, [NSString stringWithFormat:@"a part of 1200 pixels asked at 300 comes from the level of a quarter (%u x %u)", p.w, p.h]);
	if (p.w == 300 && p.h == 300)
	{
		theBad = 0;
		for (j = 0; j < 300; j += 7)
			for (i = 0; i < 300; i += 7)
			{
				q = Pixel(p, i, j);
				if (abs(q[0] - TestRed(1000 + 4 * i + 1.5)) > 2 || abs(q[1] - TestGreen(600 + 4 * j + 1.5)) > 2)
					theBad++;
			}
		Check(theBad == 0, [NSString stringWithFormat:@"its pixels are the image's, averaged, the right way up (%u of 1849 differ)", theBad]);
	}
	free(p.p);
	if (thePart != NULL)
		CGImageRelease(thePart);

	[theLibrary forgetOpenedImage:theKey];
}

#pragma mark the menu and the setting

static void TestMenu(void)
{
	DeepFieldProgramIcon	*theIcon	= [DeepFieldProgramIcon sharedIcon];
	NSUserDefaults			*theDefaults	= [NSUserDefaults standardUserDefaults];
	id						theSaved	= [theDefaults objectForKey:@"ProgramIcon"];
	NSMenu					*theMenu	= [[NSMenu alloc] initWithTitle:@"Program Icon"];
	NSArray<NSMenuItem *>	*theItems;
	NSUInteger				theShown;
	unsigned int			theOn,
							i;

	printf("5.  The Program Icon submenu\n");

	[theDefaults removeObjectForKey:@"ProgramIcon"];
	Check([[theIcon choice] isEqualToString:DEEP_FIELD_BUILT_IN_ICON], @"with no setting, the icon built in");
	[theDefaults setObject:@"Something else" forKey:@"ProgramIcon"];
	Check([[theIcon choice] isEqualToString:DEEP_FIELD_BUILT_IN_ICON], @"with a setting not known, the icon built in");

	[theIcon addItemsToMenu:theMenu];
	theItems = [theMenu itemArray];
	Check([theItems count] == 5 && [theItems[3] isSeparatorItem], [NSString stringWithFormat:@"three pictures, a line and the field (%lu items)", (unsigned long) [theItems count]]);
	if ([theItems count] == 5)
	{
		Check([[theItems[0] title] isEqualToString:@"Hubble Ultra Deep Field (Built In)"] && [[theItems[0] representedObject] isEqual:DeepFieldIconHubble]
		   && [[theItems[1] representedObject] isEqual:DeepFieldIconGLIMPSE] && [[theItems[2] representedObject] isEqual:DeepFieldIconRoman]
		   && [[theItems[4] representedObject] isEqual:DeepFieldIconMatch], @"the items' titles and choices");
		Check([theItems[1] target] == theIcon && [theItems[1] action] == @selector(chooseIcon:), @"each item chooses");
		for (i = 0; i < 5; i++)	//	since version 6.3.15 (up to version 6.3.14 the credits were in the items' tips)
			if ( ! [theItems[i] isSeparatorItem] )
				Check([[theItems[i] explanation] length] > 0 && [theItems[i] toolTip] == nil
				   && (i == 4 || [[theItems[i] explanation] containsString:@"The Read Me gives the picture's credit."]),
					[NSString stringWithFormat:@"\"%@\" has its hover explanation, which says where a picture's credit is (%@)",
						[theItems[i] title], [theItems[i] explanation]]);

		theShown = [theIcon iconsShown];
		[theIcon chooseIcon:theItems[2]];
		Check([[theDefaults stringForKey:@"ProgramIcon"] isEqualToString:DeepFieldIconRoman] && [[theIcon choice] isEqualToString:DeepFieldIconRoman],
			@"choosing Roman's keeps it in the setting");
		Check([theIcon iconsShown] == theShown + 1, @"and shows it at once");
		theOn = 0;
		for (i = 0; i < 5; i++)
			if ( ! [theItems[i] isSeparatorItem] )
			{
				[theIcon validateMenuItem:theItems[i]];
				if ([theItems[i] state] == NSControlStateValueOn)
					theOn = (theOn == 0 ? i + 1 : 99);
			}
		Check(theOn == 3, @"only its item is checked");
		Check([theIcon validateMenuItem:theItems[0]] && ! [theIcon validateMenuItem:theItems[1]] && ! [theIcon validateMenuItem:theItems[2]]
		   && [theIcon validateMenuItem:theItems[4]],
			@"without the folder Program Icons (as in this test, or in a build made with Xcode), Webb\u2019s and Roman\u2019s items are dimmed");
		[theIcon chooseIcon:theItems[0]];
		Check([[theIcon choice] isEqualToString:DeepFieldIconHubble] && [theIcon iconsShown] == theShown + 2, @"and back to the one built in");
	}

	if (theSaved != nil)
		[theDefaults setObject:theSaved forKey:@"ProgramIcon"];
	else
		[theDefaults removeObjectForKey:@"ProgramIcon"];
}

static void TestCredits(NSString *aReadMe)
{
	//	Since version 6.3.15:  the three pictures' credits in the Read Me, whose lines are joined and whose
	//	spaces are made one for the search.
	NSString		*theText	= [NSString stringWithContentsOfFile:aReadMe encoding:NSUTF8StringEncoding error:NULL];
	NSMutableArray	*theWords	= [NSMutableArray array];

	printf("6.  The pictures' credits in the Read Me (since version 6.3.15)\n");
	Check(theText != nil, [NSString stringWithFormat:@"the Read Me is there (%@)", aReadMe]);
	for (NSString *theWord in [theText componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]])
		if ([theWord length] > 0)
			[theWords addObject:theWord];
	theText = [theWords componentsJoinedByString:@" "];
	for (NSString *theCredit in @[
			@"NASA, ESA, H. Teplitz and M. Rafelski (IPAC/Caltech), A. Koekemoer (STScI), R. Windhorst (Arizona State University), and Z. Levay (STScI)",
			@"NASA, ESA, CSA, Vasily Kokorev (UT Austin); Image Processing: Alyssa Pagan (STScI)",
			(@"NASA, Caltech/IPAC, STScI; Image Processing: Robert Hurt (Caltech/IPAC), Alyssa Pagan (STScI), Joseph DePasquale (STScI), "
			 @"Dario Fadda (STScI), Vihang Mehta (Caltech/IPAC), Maxime Rizzo (NASA-GSFC)")])
		Check([theText containsString:theCredit], [NSString stringWithFormat:@"the Read Me gives the credit:  %@", theCredit]);
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSString	*theFolder;

		theFolder = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"test-program-icon-%d", getpid()]];
		[[NSFileManager defaultManager] createDirectoryAtPath:theFolder withIntermediateDirectories:YES attributes:nil error:NULL];

		printf("The Deep Field window's opening field, and the program's icon\n");
		TestOpeningField();
		TestIconFields();
		TestIconImage();
		TestPyramidPart(theFolder);
		TestMenu();
		if (argc > 1)
			TestCredits(@(argv[1]));
		else
			printf("    note:  no path of the Read Me was given, so its credits weren't checked\n");

		[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];
		printf("program icon:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures == 0 ? 0 : 1;
	}
}
