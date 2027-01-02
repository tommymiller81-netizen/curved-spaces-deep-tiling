//	larger-screen.m
//
//	Added January 2027 (version 6.3.18), for the tests on GitHub.  See "Tests on GitHub" in "Read Me - Tests.txt"
//	(test 27).
//
//	Gives a Mac a larger screen for a while.  The only screen of GitHub's Macs has 1024 by 768 points with one pixel
//	each, and the Macs that people use have 1470 to 3000 points across with four pixels each (Retina screens).  The
//	program's windows take larger sizes there, and their parts stand on finer pixels.
//
//	There is no public way to make a screen that nobody sees.  CoreGraphics has classes of its own for it, which programs
//	for a second screen use too.  They are looked up by name here, and nothing but this test depends on them:  where
//	one is missing or refuses, this tool takes the largest mode of the screen that there is, and where that is no
//	larger either, it says so.
//
//	To build it, in Terminal, from the folder "04 Curved Spaces":
//
//		clang -fobjc-arc -framework Cocoa -o /tmp/larger-screen "Tests - de Sitter view/support/mac/larger-screen.m"
//
//	usage:	larger-screen <points across> <points down> <seconds> <a file to write once the screen is there>
//				[<pictures a second> [<points across of the Mac's own screen> <points down>]]
//
//	It keeps the screen for so many seconds, or until it is stopped.  Then the Mac has its own screen again.  Don't
//	run it on a Mac that somebody uses:  the menu bar and the windows move to the new screen, which nobody sees.
//
//	The new screen shows 60 pictures a second unless another number is given.  Beside it the Mac may give its own
//	screen another size (GitHub's Macs take 1920 by 1080 points then).  With the last two numbers that one has the
//	size that they say, if it can, with one pixel for each point.
//
//	exit status:	0	the screen was there, and its time is over
//					2	wrong arguments
//					3	this Mac has no larger screen to offer

#import <Cocoa/Cocoa.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define PIXELS_PER_MILLIMETER	8.58	//	an iMac's
#define SMALLEST_WIDTH			1400	//	what counts as larger, in points
#define SMALLEST_HEIGHT			1000

//	What the tool asks of CoreGraphics' own classes, besides the values that it sets by their names
@protocol VirtualScreen
- (instancetype)initWithDescriptor:(id)aDescriptor;
- (BOOL)applySettings:(id)someSettings;
@end
@protocol VirtualScreenMode
- (instancetype)initWithWidth:(unsigned int)aWidth height:(unsigned int)aHeight refreshRate:(double)aRate;
@end

static void WaitFor(double aSeconds)	//	meanwhile the Mac's word of a change of the screens arrives
{
	NSDate	*theEnd	= [NSDate dateWithTimeIntervalSinceNow:aSeconds];

	while ([theEnd timeIntervalSinceNow] > 0.0)
	{
		(void) [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
		[NSThread sleepForTimeInterval:0.01];
	}
}

static void PrintScreens(const char *aWhen)
{
	CGDirectDisplayID	theDisplays[16];
	uint32_t			theNumDisplays	= 0,
						i;

	(void) CGGetOnlineDisplayList(16, theDisplays, &theNumDisplays);
	for (i = 0; i < theNumDisplays; i++)
	{
		const CGRect		thePlace	= CGDisplayBounds(theDisplays[i]);
		CGDisplayModeRef	theMode		= CGDisplayCopyDisplayMode(theDisplays[i]);

		printf("larger-screen:  %s, the screen %u%s:  %g by %g points at (%g, %g), %zu by %zu pixels, %g pictures a second\n", aWhen, theDisplays[i],
			(theDisplays[i] == CGMainDisplayID() ? " with the menu bar" : ""), thePlace.size.width, thePlace.size.height, thePlace.origin.x, thePlace.origin.y,
			(theMode != NULL ? CGDisplayModeGetPixelWidth(theMode) : 0), (theMode != NULL ? CGDisplayModeGetPixelHeight(theMode) : 0),
			(theMode != NULL ? CGDisplayModeGetRefreshRate(theMode) : 0.0));
		if (theMode != NULL)
			CGDisplayModeRelease(theMode);
	}
	fflush(stdout);
}

static CGDisplayModeRef CopyPlainMode(	//	the one with so many points, of one pixel each;  NULL if the screen has none
	CGDirectDisplayID	aDisplay,
	size_t				aWidth,
	size_t				aHeight)
{
	NSArray	*theModes	= CFBridgingRelease(CGDisplayCopyAllDisplayModes(aDisplay, NULL));

	for (id theItem in theModes)
	{
		CGDisplayModeRef	theMode	= (__bridge CGDisplayModeRef) theItem;

		if (CGDisplayModeGetWidth(theMode) == aWidth && CGDisplayModeGetHeight(theMode) == aHeight && CGDisplayModeGetPixelWidth(theMode) == aWidth)
			return CGDisplayModeRetain(theMode);
	}
	return NULL;
}

static bool ChooseMode(	//	the screen gets the menu bar, and its largest mode up to that size;  then the file is written
	CGDirectDisplayID	aDisplay,
	size_t				aWidth,		//	in points
	size_t				aHeight,
	size_t				anOldWidth,	//	of the screen that had the menu bar;  0 to leave its size to the Mac
	size_t				anOldHeight,
	CGConfigureOption	anOption,	//	how long it lasts
	const char			*aFile)
{
	const CGDirectDisplayID	theOldOne	= CGMainDisplayID();
	CGDisplayModeRef		theOldMode	= (theOldOne != aDisplay && anOldWidth > 0 ? CopyPlainMode(theOldOne, anOldWidth, anOldHeight) : NULL);
	NSDictionary			*theWish	= @{(__bridge NSString *) kCGDisplayShowDuplicateLowResolutionModes: @YES};
	NSArray					*theModes	= CFBridgingRelease(CGDisplayCopyAllDisplayModes(aDisplay, (__bridge CFDictionaryRef) theWish));
	CGDisplayModeRef		theBest		= NULL;
	double					theMost		= 0.0;
	CGDisplayConfigRef		theChange	= NULL;
	CGError					theError;

	for (id theItem in theModes)
	{
		CGDisplayModeRef	theMode		= (__bridge CGDisplayModeRef) theItem;
		const size_t		theWidth	= CGDisplayModeGetWidth(theMode),
							theHeight	= CGDisplayModeGetHeight(theMode),
							thePixels	= CGDisplayModeGetPixelWidth(theMode);
		const double		theWorth	= (double) theWidth * (double) theHeight + (thePixels > theWidth ? 0.5 : 0.0);	//	of two alike, the finer one

		printf("larger-screen:  the screen %u can have %zu by %zu points of %zu by %zu pixels\n", aDisplay, theWidth, theHeight, thePixels, CGDisplayModeGetPixelHeight(theMode));
		if (theWidth <= aWidth && theHeight <= aHeight && theWorth > theMost)
		{
			CGDisplayModeRelease(theBest);
			theBest	= CGDisplayModeRetain(theMode);	//	(the list may be gone before it is used)
			theMost	= theWorth;
		}
	}
	if (theBest == NULL || CGDisplayModeGetWidth(theBest) < SMALLEST_WIDTH || CGDisplayModeGetHeight(theBest) < SMALLEST_HEIGHT)
	{
		printf("larger-screen:  the screen %u has no larger mode\n", aDisplay);
		fflush(stdout);
		CGDisplayModeRelease(theBest);
		CGDisplayModeRelease(theOldMode);
		return false;
	}
	if (theOldOne != aDisplay && anOldWidth > 0 && theOldMode == NULL)
		printf("larger-screen:  the screen %u has no mode with %zu by %zu points\n", theOldOne, anOldWidth, anOldHeight);

	theError = CGBeginDisplayConfiguration(&theChange);
	if (theError == kCGErrorSuccess)
		theError = CGConfigureDisplayWithDisplayMode(theChange, aDisplay, theBest, NULL);
	if (theError == kCGErrorSuccess && theOldOne != aDisplay)	//	the menu bar is where the corner (0, 0) is
	{
		theError = CGConfigureDisplayOrigin(theChange, aDisplay, 0, 0);
		if (theError == kCGErrorSuccess)
			theError = CGConfigureDisplayOrigin(theChange, theOldOne, (int32_t) CGDisplayModeGetWidth(theBest), 0);
		if (theError == kCGErrorSuccess && theOldMode != NULL)
			theError = CGConfigureDisplayWithDisplayMode(theChange, theOldOne, theOldMode, NULL);
	}
	if (theError == kCGErrorSuccess)
		theError = CGCompleteDisplayConfiguration(theChange, anOption);
	else if (theChange != NULL)
		(void) CGCancelDisplayConfiguration(theChange);
	CGDisplayModeRelease(theBest);
	CGDisplayModeRelease(theOldMode);
	WaitFor(3.0);	//	(the windows move, and the menu bar)
	PrintScreens("now");
	if (theError != kCGErrorSuccess)
		printf("larger-screen:  the Mac refuses the mode (error %d)\n", (int) theError);
	fflush(stdout);
	if (theError != kCGErrorSuccess || CGMainDisplayID() != aDisplay || CGDisplayBounds(aDisplay).size.width < SMALLEST_WIDTH)
		return false;
	return [[NSString stringWithFormat:@"%.0f by %.0f points\n", CGDisplayBounds(aDisplay).size.width, CGDisplayBounds(aDisplay).size.height]
			writeToFile:@(aFile) atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

static void SetValue(NSObject *anObject, NSString *aName, id aValue)	//	(one that this macOS doesn't know is left out)
{
	@try
	{
		[anObject setValue:aValue forKey:aName];
	}
	@catch (NSException *anException)
	{
		printf("larger-screen:  no %s:  %s\n", [aName UTF8String], [[anException reason] UTF8String]);
	}
}

static id MakeScreen(	//	nil if this Mac can't
	unsigned int	aWidth,
	unsigned int	aHeight,
	double			aRate)	//	pictures a second
{
	Class			theDescriptorClass	= NSClassFromString(@"CGVirtualDisplayDescriptor"),
					theModeClass		= NSClassFromString(@"CGVirtualDisplayMode"),
					theSettingsClass	= NSClassFromString(@"CGVirtualDisplaySettings"),
					theScreenClass		= NSClassFromString(@"CGVirtualDisplay");
	NSObject		*theDescriptor,
					*theSettings;
	NSArray			*theModes;
	id				theScreen;
	CGRect			thePlace			= CGRectZero;
	int				i;

	if (theDescriptorClass == Nil || theModeClass == Nil || theSettingsClass == Nil || theScreenClass == Nil)
	{
		printf("larger-screen:  this version of macOS has no such classes\n");
		return nil;
	}
	@try
	{
		theDescriptor = [[theDescriptorClass alloc] init];
		SetValue(theDescriptor, @"name", @"A screen for a test");
		SetValue(theDescriptor, @"maxPixelsWide", @(2 * aWidth));
		SetValue(theDescriptor, @"maxPixelsHigh", @(2 * aHeight));
		SetValue(theDescriptor, @"sizeInMillimeters", [NSValue valueWithSize:NSMakeSize(2.0*aWidth/PIXELS_PER_MILLIMETER, 2.0*aHeight/PIXELS_PER_MILLIMETER)]);
		SetValue(theDescriptor, @"vendorID", @(0x0C5D));
		SetValue(theDescriptor, @"productID", @(0x0618));
		SetValue(theDescriptor, @"serialNum", @1);
		SetValue(theDescriptor, @"redPrimary", [NSValue valueWithPoint:NSMakePoint(0.6400, 0.3300)]);		//	those of sRGB
		SetValue(theDescriptor, @"greenPrimary", [NSValue valueWithPoint:NSMakePoint(0.3000, 0.6000)]);
		SetValue(theDescriptor, @"bluePrimary", [NSValue valueWithPoint:NSMakePoint(0.1500, 0.0600)]);
		SetValue(theDescriptor, @"whitePoint", [NSValue valueWithPoint:NSMakePoint(0.3127, 0.3290)]);
		SetValue(theDescriptor, @"queue", dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0));
		theScreen = [(id <VirtualScreen>) [theScreenClass alloc] initWithDescriptor:theDescriptor];

		theModes = @[
			[(id <VirtualScreenMode>) [theModeClass alloc] initWithWidth:2*aWidth	height:2*aHeight	refreshRate:aRate],
			[(id <VirtualScreenMode>) [theModeClass alloc] initWithWidth:aWidth		height:aHeight		refreshRate:aRate]];
		theSettings = [[theSettingsClass alloc] init];
		SetValue(theSettings, @"hiDPI", @1);		//	(modes with four pixels to a point as well)
		SetValue(theSettings, @"modes", theModes);
		if (theScreen == nil || ! [(id <VirtualScreen>) theScreen applySettings:theSettings])
		{
			printf("larger-screen:  the Mac refuses to make the screen (%s)\n", (theScreen == nil ? "none came" : "not with these settings"));
			return nil;
		}
		for (i = 0; i < 100 && CGRectIsEmpty(thePlace); i++)
		{
			WaitFor(0.1);
			thePlace = CGDisplayBounds((CGDirectDisplayID) [[(NSObject *) theScreen valueForKey:@"displayID"] unsignedIntValue]);
		}
		return (CGRectIsEmpty(thePlace) ? nil : theScreen);
	}
	@catch (NSException *anException)
	{
		printf("larger-screen:  the classes aren't as they were (%s)\n", [[anException reason] UTF8String]);
	}
	return nil;
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSObject		*theScreen;
		NSTask			*theHelper;
		unsigned int	theWidth,
						theHeight,
						theOldWidth,
						theOldHeight,
						theDisplay;
		double			theSeconds,
						theRate;
		bool			theDoneFlag	= false;

		//	The program that makes a screen may not see all of its modes, so a second copy of this tool chooses one.
		if (argc == 8 && strcmp(argv[1], "choose") == 0)
			return (ChooseMode((CGDirectDisplayID) strtoul(argv[2], NULL, 10), strtoul(argv[3], NULL, 10), strtoul(argv[4], NULL, 10), strtoul(argv[5], NULL, 10), strtoul(argv[6], NULL, 10),
						kCGConfigureForSession, argv[7]) ? 0 : 3);

		if (argc != 5 && argc != 6 && argc != 8)
			argc = 1;
		theWidth		= (argc >= 5 ? (unsigned int) strtoul(argv[1], NULL, 10) : 0);
		theHeight		= (argc >= 5 ? (unsigned int) strtoul(argv[2], NULL, 10) : 0);
		theSeconds		= (argc >= 5 ? strtod(argv[3], NULL) : 0.0);
		theRate			= (argc >= 6 ? strtod(argv[5], NULL) : 60.0);
		theOldWidth		= (argc == 8 ? (unsigned int) strtoul(argv[6], NULL, 10) : 0);
		theOldHeight	= (argc == 8 ? (unsigned int) strtoul(argv[7], NULL, 10) : 0);
		if (theWidth < SMALLEST_WIDTH || theHeight < SMALLEST_HEIGHT || theWidth > 8000 || theHeight > 8000 || theSeconds <= 0.0 || theRate < 1.0
		 || (argc == 8 && (theOldWidth == 0 || theOldHeight == 0)))
		{
			fprintf(stderr, "usage:  larger-screen <points across> <points down> <seconds> <a file to write once the screen is there>"
				" [<pictures a second> [<points across of the Mac's own screen> <points down>]]\n");
			return 2;
		}

		PrintScreens("before");
		theScreen = MakeScreen(theWidth, theHeight, theRate);
		if (theScreen != nil)
		{
			theDisplay	= [[theScreen valueForKey:@"displayID"] unsignedIntValue];
			theHelper	= [NSTask launchedTaskWithExecutableURL:[NSURL fileURLWithPath:[[NSBundle mainBundle] executablePath]]
							arguments:@[@"choose", [NSString stringWithFormat:@"%u", theDisplay], [NSString stringWithFormat:@"%u", theWidth], [NSString stringWithFormat:@"%u", theHeight],
								[NSString stringWithFormat:@"%u", theOldWidth], [NSString stringWithFormat:@"%u", theOldHeight], @(argv[4])]
							error:NULL terminationHandler:nil];
			[theHelper waitUntilExit];
			theDoneFlag = (theHelper != nil && [theHelper terminationStatus] == 0);
		}
		if ( ! theDoneFlag )	//	the Mac's own screen, as long as this tool runs
		{
			theScreen	= nil;
			theDoneFlag	= ChooseMode(CGMainDisplayID(), theWidth, theHeight, 0, 0, kCGConfigureForAppOnly, argv[4]);
		}
		if ( ! theDoneFlag )
		{
			printf("larger-screen:  this Mac has no larger screen to offer\n");
			return 3;
		}

		fflush(stdout);
		WaitFor(theSeconds);
		(void) [theScreen description];	//	(the screen lasts as long as this object)
	}
	return 0;
}
