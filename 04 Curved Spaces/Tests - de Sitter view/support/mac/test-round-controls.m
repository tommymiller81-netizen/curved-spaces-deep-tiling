//	test-round-controls.m
//
//	Added January 2027 (version 6.3.18).  See "Tests on GitHub" in "Read Me - Tests.txt" (test 33).
//
//	Tests, with the program's own code (CurvedSpacesRoundControls.m and CurvedSpacesLook.c), on a Mac, the
//	plain round look:  buttons, lists, boxes, sliders, boxes to type in and a bar of tabs that draw
//	themselves (test 32 checks on Linux too the colors' contrast and the sizes).  In dark and in light, and
//	in the three sizes that the Preferences page offers:
//
//	1.	what each control draws:  nothing of the Mac's own shows through, the colors are the look's, and no
//		name is cut short;
//	2.	what a click of the mouse does to it, also in the larger sizes:  each does what the Mac's own does;
//	3.	what the keys do:  Return, the space bar, Tab, and typing in a box;
//	4.	that the larger sizes are drawn sharp, in as many pixels as the screen has for them;
//	5.	a list in its panel, whose headings begin where the texts below them do, a link, a part with a title
//		of its own, and the bar that shows how far some work has come;
//	6.	that the check which the other tests make of every window (LayoutProblems()) notices a name without
//		room, a control over another one, and one that sticks out of its window;
//	7.	the windows:  they take the size that one chooses, or the largest for which the screen has room, keep
//		their place, and open again where they were, or the first time where the panels that float over them
//		cover as little of them as can be, and as near to the middle of the screen as that allows;
//	8.	that every control stands on whole pixels of the screen in each size, without losing the place that the
//		program gave it, also in what scrolls;
//	9.	that what is in a window follows its size exactly, over hundreds of steps as the user draws its corner,
//		on every page of its tabs, that no tab moves when another is chosen, and that a list on one of them has its
//		headings and rows on whole pixels too;
//	10.	that one column of a list takes what the others leave, whichever edge the user draws with the mouse, and
//		that a moment in which the list has too little room leaves no trace in its columns (test 32 tests the
//		arithmetic);
//	11.	how soon the Mac's layouts of a window come to rest, in sizes, tabs and scrolled places at random;  that a
//		list which the Mac asks for its place again and again stays there to the last digit;  and that the program
//		gives in if the Mac wants a part where it doesn't, before the Mac ends the program for that;
//	12.	that a page and a list follow two fingers on a trackpad, run on once they have lifted, give way a little at
//		the top and at the end and spring back, and stand on whole pixels all the while.
//
//	With --pictures <folder> it writes a picture of all the controls for each of the six.  Part 12 needs
//	--fingers <folder>, the folder where trackpad.m, beside this file, waits to be asked, and so does a drag of the
//	slider in part 2 on macOS 15.  The test changes no setting of the Mac or of the program:  the size that it
//	chooses is saved with this test's own name.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		bash "Tests - de Sitter view/support/mac/test-round-controls.sh" /tmp/test-round-controls [<folder for the pictures>]
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed), or the test hung
//					2	wrong arguments

#import "CurvedSpacesRoundControls.h"
#import "CurvedSpacesExplained.h"
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <limits.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define HANG_TIME		600.0	//	seconds
#define SHEET_WIDTH		500.0
#define SHEET_HEIGHT	400.0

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

#define CHECK(aCondition, ...)	Check((aCondition), [NSString stringWithFormat:__VA_ARGS__])

static double Now(void)
{
	return [[NSProcessInfo processInfo] systemUptime];
}

static void RunFor(double aTime)	//	runs the program's events and timers meanwhile
{
	NSDate	*theEnd	= [NSDate dateWithTimeIntervalSinceNow:aTime];
	NSEvent	*theEvent;

	do
	{
		theEvent = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:[NSDate dateWithTimeIntervalSinceNow:0.01] inMode:NSDefaultRunLoopMode dequeue:YES];
		if (theEvent != nil)
			[NSApp sendEvent:theEvent];
	} while ([theEnd timeIntervalSinceNow] > 0.0);
}


#pragma mark -
#pragma mark the sheet with a control of each kind

@interface Sheet : NSView
@property (strong) NSMutableArray<NSView *>				*all;
@property (strong) CurvedSpacesButton					*reset, *save, *onOff, *dimmed, *more, *wide, *boxOn, *boxOff, *boxSome, *boxDimmed, *flat, *curved;
@property (strong) CurvedSpacesPopUpButton				*list, *menuList, *dimmedList;
@property (strong) CurvedSpacesRoundSlider				*slider, *dimmedSlider;
@property (strong) CurvedSpacesTextField				*field, *emptyField, *dimmedField;
@property (strong) CurvedSpacesTabBar					*tabs;
@property (strong) NSTabView							*tabView;
@property unsigned int									numPresses;
@property (weak) id										lastSender;
@end

@implementation Sheet

- (void)drawRect:(NSRect)aDirtyRect
{
	[LookNSColor(LookPage) setFill];
	NSRectFill(aDirtyRect);
}

- (void)pressed:(id)aSender
{
	[self setNumPresses:[self numPresses] + 1];
	[self setLastSender:aSender];
}

- (void)switched:(id)aSender
{
	//	as the program's on/off buttons do
	const bool	theOnFlag	= ([self numPresses] % 2 == 0);

	[self pressed:aSender];
	SetOnOffButton(aSender, theOnFlag, (theOnFlag ? @"Back to One View" : @"Side by Side"), @"Shows two views beside each other. Press it again for one.");
}

- (id)add:(NSView *)aView x:(CGFloat)x y:(CGFloat)y width:(CGFloat)aWidth height:(CGFloat)aHeight
{
	[aView setFrame:NSMakeRect(x, y, aWidth, aHeight)];
	[self addSubview:aView];
	[[self all] addObject:aView];
	return aView;
}

- (void)addLabel:(NSString *)aText x:(CGFloat)x y:(CGFloat)y size:(CGFloat)aSize color:(LookColor)aColor
{
	NSTextField	*theLabel	= LookLabel(aText, aSize, aColor, false);

	[theLabel sizeToFit];
	[theLabel setFrameOrigin:NSMakePoint(x, y)];
	[self addSubview:theLabel];
	[[self all] addObject:theLabel];
}

- (instancetype)init
{
	self = [super initWithFrame:NSMakeRect(0.0, 0.0, SHEET_WIDTH, SHEET_HEIGHT)];
	if (self != nil)
	{
		NSTabView	*theTabView	= [[NSTabView alloc] initWithFrame:NSMakeRect(0.0, 0.0, SHEET_WIDTH, 10.0)];

		_all = [NSMutableArray array];

		for (NSString *theName in @[@"Space", @"View", @"Tiling", @"Objects", @"Light", @"Synthetic"])
		{
			NSTabViewItem	*theItem	= [[NSTabViewItem alloc] initWithIdentifier:theName];

			[theItem setLabel:theName];
			[theItem setView:[[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 10.0, 10.0)]];
			[theTabView addTabViewItem:theItem];
		}
		[theTabView setTabViewType:NSNoTabsNoBorder];
		[theTabView selectTabViewItemAtIndex:1];
		[self setTabView:theTabView];
		[self setTabs:[self add:[[CurvedSpacesTabBar alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 36.0) tabView:theTabView] x:16.0 y:350.0 width:468.0 height:36.0]];

		[self setReset:[self add:[CurvedSpacesButton buttonWithTitle:@"Reset" target:self action:@selector(pressed:)] x:16.0 y:304.0 width:76.0 height:36.0]];
		[self setSave:[self add:[CurvedSpacesButton buttonWithTitle:@"Save This View…" target:self action:@selector(pressed:)] x:100.0 y:304.0 width:150.0 height:36.0]];
		[[self save] setKeyEquivalent:@"\r"];
		[self setOnOff:[self add:[CurvedSpacesButton buttonWithTitle:@"Side by Side" target:self action:@selector(switched:)] x:258.0 y:304.0 width:150.0 height:36.0]];
		[self setMore:[self add:[CurvedSpacesButton buttonWithTitle:@"…" target:self action:@selector(pressed:)] x:416.0 y:304.0 width:36.0 height:36.0]];

		[self setList:[self add:[[CurvedSpacesPopUpButton alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 36.0) pullsDown:NO] x:16.0 y:260.0 width:170.0 height:36.0]];
		[[self list] addItemsWithTitles:@[@"One in each tile", @"Up to 12", @"Up to 1,024"]];
		[[self list] setTarget:self];
		[[self list] setAction:@selector(pressed:)];
		[self setMenuList:[self add:[[CurvedSpacesPopUpButton alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 36.0) pullsDown:YES] x:194.0 y:260.0 width:120.0 height:36.0]];
		[[self menuList] addItemsWithTitles:@[@"Restore", @"This Page", @"Everything"]];
		[self setDimmedList:[self add:[[CurvedSpacesPopUpButton alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 36.0) pullsDown:NO] x:322.0 y:260.0 width:162.0 height:36.0]];
		[[self dimmedList] addItemsWithTitles:@[@"Not now"]];
		[[self dimmedList] setEnabled:NO];

		[self setBoxOn:[self add:[CurvedSpacesButton checkboxWithTitle:@"Show yourself" target:self action:@selector(pressed:)] x:16.0 y:226.0 width:150.0 height:24.0]];
		[[self boxOn] setState:NSControlStateValueOn];
		[self setBoxOff:[self add:[CurvedSpacesButton checkboxWithTitle:@"Wireframe" target:self action:@selector(pressed:)] x:180.0 y:226.0 width:140.0 height:24.0]];
		[self setBoxSome:[self add:[CurvedSpacesButton checkboxWithTitle:@"Some" target:self action:@selector(pressed:)] x:330.0 y:226.0 width:70.0 height:24.0]];
		[[self boxSome] setAllowsMixedState:YES];
		[[self boxSome] setState:NSControlStateValueMixed];
		[self setBoxDimmed:[self add:[CurvedSpacesButton checkboxWithTitle:@"Not now" target:self action:@selector(pressed:)] x:404.0 y:226.0 width:90.0 height:24.0]];
		[[self boxDimmed] setState:NSControlStateValueOn];
		[[self boxDimmed] setEnabled:NO];

		[self setFlat:[self add:[CurvedSpacesButton radioButtonWithTitle:@"Flat" target:self action:@selector(pressed:)] x:16.0 y:196.0 width:80.0 height:24.0]];
		[self setCurved:[self add:[CurvedSpacesButton radioButtonWithTitle:@"Curved" target:self action:@selector(pressed:)] x:110.0 y:196.0 width:90.0 height:24.0]];
		[[self flat] setState:NSControlStateValueOn];
		[self setDimmed:[self add:[CurvedSpacesButton buttonWithTitle:@"Dimmed" target:self action:@selector(pressed:)] x:330.0 y:182.0 width:110.0 height:36.0]];
		[[self dimmed] setEnabled:NO];

		[self addLabel:@"Field of view:" x:16.0 y:160.0 size:LOOK_TEXT_SIZE color:LookText];
		[self setSlider:[self add:[CurvedSpacesRoundSlider sliderWithValue:0.3 minValue:0.0 maxValue:1.0 target:self action:@selector(pressed:)] x:120.0 y:156.0 width:200.0 height:24.0]];
		[self setDimmedSlider:[self add:[CurvedSpacesRoundSlider sliderWithValue:0.7 minValue:0.0 maxValue:1.0 target:self action:@selector(pressed:)] x:330.0 y:150.0 width:150.0 height:24.0]];
		[[self dimmedSlider] setEnabled:NO];

		[self setField:[self add:[CurvedSpacesTextField textFieldWithString:@"90"] x:16.0 y:114.0 width:90.0 height:30.0]];
		[self setEmptyField:[self add:[CurvedSpacesTextField textFieldWithString:@""] x:114.0 y:114.0 width:180.0 height:30.0]];
		[[self emptyField] setPlaceholderString:@"A name"];
		[self setDimmedField:[self add:[CurvedSpacesTextField textFieldWithString:@"Not now"] x:302.0 y:114.0 width:120.0 height:30.0]];
		[[self dimmedField] setEnabled:NO];

		[self add:[[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(0.0, 0.0, 10.0, 1.0)] x:16.0 y:104.0 width:468.0 height:1.0];
		[self setWide:[self add:[CurvedSpacesButton checkboxWithTitle:@"A long name for a box, which has to go on in a second line because the window isn't wide enough for it"
			target:self action:@selector(pressed:)] x:16.0 y:62.0 width:420.0 height:36.0]];
		[self addLabel:@"A note in the smaller type:  the sizes of things, AgjpqÅ." x:16.0 y:36.0 size:LOOK_NOTE_SIZE color:LookQuietText];
		[self addLabel:@"Ordinary text:  the quick brown fox." x:16.0 y:12.0 size:LOOK_TEXT_SIZE color:LookText];
	}
	return self;
}

@end


#pragma mark -
#pragma mark windows and pictures

static NSWindow *MakeWindow(Sheet *aSheet, CGFloat aFactor, bool aDarkFlag, bool aMagnifyFlag)
{
	const NSSize	theSize		= NSMakeSize(ceil(aFactor * SHEET_WIDTH), ceil(aFactor * SHEET_HEIGHT));
	const NSRect	theScreen	= [[NSScreen mainScreen] visibleFrame];
	NSWindow		*theWindow	= [[NSWindow alloc] initWithContentRect:NSMakeRect(NSMinX(theScreen) + 20.0, NSMaxY(theScreen) - 40.0 - theSize.height, theSize.width, theSize.height)
									styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable) backing:NSBackingStoreBuffered defer:NO];

	[theWindow setReleasedWhenClosed:NO];
	[theWindow setTitle:[NSString stringWithFormat:@"%g percent%@", 100.0*aFactor, (aMagnifyFlag ? @", magnified" : @"")]];
	[theWindow setAppearance:[NSAppearance appearanceNamed:(aDarkFlag ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua)]];
	if (aMagnifyFlag)
	{
		NSScrollView	*theScroller	= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, theSize.width, theSize.height)];

		[theScroller setDocumentView:aSheet];
		[theScroller setAllowsMagnification:YES];
		[theScroller setMinMagnification:1.0];
		[theScroller setMaxMagnification:2.0];
		[[theWindow contentView] addSubview:theScroller];
		[theScroller setMagnification:aFactor];
	}
	else if (aFactor == 1.0)
		[[theWindow contentView] addSubview:aSheet];
	else
		[[theWindow contentView] addSubview:[[CurvedSpacesScaledView alloc] initWithView:aSheet factor:aFactor]];
	[theWindow makeKeyAndOrderFront:nil];
	RunFor(0.3);

	return theWindow;
}

static NSBitmapImageRep *PictureOf(NSView *aView)
{
	NSBitmapImageRep	*thePicture	= [aView bitmapImageRepForCachingDisplayInRect:[aView bounds]];

	[aView cacheDisplayInRect:[aView bounds] toBitmapImageRep:thePicture];
	return thePicture;
}

static void WritePicture(NSString *aFolder, NSString *aName, NSView *aView)
{
	if (aFolder != nil)
		CHECK([[PictureOf(aView) representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[aFolder stringByAppendingPathComponent:aName] atomically:YES],
			@"the picture %@ is written", aName);
}

static void WriteScreenPicture(NSString *aFolder, NSString *aName, NSWindow *aWindow)
{
	//	What the screen itself shows, where the Mac puts the pictures of all the views together.  The Mac doesn't let
	//	this program take it, but on GitHub's computers the script that started it may:  it looks for a file with the
	//	place of the picture, in points from the screen's top left corner, and removes the file when that's done.
	const NSRect	theFrame	= NSInsetRect([aWindow frame], -8.0, -8.0);
	NSString		*theAsk		= [aFolder stringByAppendingPathComponent:[[aName stringByDeletingPathExtension] stringByAppendingPathExtension:@"take"]];
	NSDate			*theEnd		= [NSDate dateWithTimeIntervalSinceNow:5.0];

	if (aFolder == nil)
		return;
	[[NSString stringWithFormat:@"%.0f,%.0f,%.0f,%.0f\n", NSMinX(theFrame), NSMaxY([[[NSScreen screens] firstObject] frame]) - NSMaxY(theFrame), NSWidth(theFrame), NSHeight(theFrame)]
		writeToFile:theAsk atomically:YES encoding:NSUTF8StringEncoding error:NULL];
	while ([[NSFileManager defaultManager] fileExistsAtPath:theAsk] && [theEnd timeIntervalSinceNow] > 0.0)
		RunFor(0.1);
	[[NSFileManager defaultManager] removeItemAtPath:theAsk error:NULL];
}


#pragma mark -
#pragma mark the checks

static void PrintViews(NSView *aView, int aDepth)	//	how the Mac has built a control, for the log
{
	CALayer	*theLayer	= [aView layer];

	printf("    %*s%s%s  frame %s  layer %s scale %g  contents %s\n", 2*aDepth, "", [[aView className] UTF8String],
		([aView isKindOfClass:[NSControl class]] && [(NSControl *) aView cell] != nil ? [[NSString stringWithFormat:@" (%@)", [[(NSControl *) aView cell] className]] UTF8String] : ""),
		[NSStringFromRect([aView frame]) UTF8String], (theLayer != nil ? [[theLayer className] UTF8String] : "none"), (theLayer != nil ? [theLayer contentsScale] : 0.0),
		([theLayer contents] != nil ? [[[[theLayer contents] description] substringToIndex:MIN((NSUInteger) 90, [[[theLayer contents] description] length])] UTF8String] : "none"));
	for (CALayer *theInner in [theLayer sublayers])
		if ([theInner delegate] == nil || ! [(id) [theInner delegate] isKindOfClass:[NSView class]])
			printf("    %*s  a layer in it:  %s scale %g  contents %s\n", 2*aDepth, "", [[theInner className] UTF8String], [theInner contentsScale],
				([theInner contents] != nil ? "some" : "none"));
	if (aDepth < 3)
		for (NSView *theView in [aView subviews])
			PrintViews(theView, aDepth + 1);
}

static bool ReadColor(NSBitmapImageRep *aPicture, NSView *aRoot, NSView *aView, NSPoint aPoint, unsigned char aColor[4])	//	aPoint in aView's own coordinates
{
	//	One pixel of the picture, drawn into the color space that the look's numbers are in.  (-colorAtX:y: gives
	//	the picture's numbers with the name of another color space.)
	const NSPoint	thePoint	= [aView convertPoint:aPoint toView:aRoot];
	const NSRect	theBounds	= [aRoot bounds];
	const double	x			= floor((thePoint.x - NSMinX(theBounds)) / NSWidth(theBounds) * (double) [aPicture pixelsWide]),
					y			= floor(([aRoot isFlipped] ? thePoint.y - NSMinY(theBounds) : NSMaxY(theBounds) - thePoint.y) / NSHeight(theBounds) * (double) [aPicture pixelsHigh]);
	CGImageRef		thePixel	= CGImageCreateWithImageInRect([aPicture CGImage], CGRectMake(x, y, 1.0, 1.0));
	CGColorSpaceRef	theSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef	theContext;

	memset(aColor, 0, 4);
	if (thePixel != NULL)
	{
		theContext = CGBitmapContextCreate(aColor, 1, 1, 8, 4, theSpace, (CGBitmapInfo) kCGImageAlphaPremultipliedLast);
		CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, 1.0, 1.0), thePixel);
		CGContextRelease(theContext);
		CGImageRelease(thePixel);
	}
	CGColorSpaceRelease(theSpace);
	return (thePixel != NULL);
}

static void CheckColor(NSBitmapImageRep *aPicture, NSView *aRoot, NSView *aView, NSPoint aPoint, LookColor aColor, bool aDarkFlag, NSString *aWhat)
{
	const LookRGB	theWant		= LookColorRGB(aColor, aDarkFlag);
	unsigned char	theColor[4];
	const bool		theReadFlag	= ReadColor(aPicture, aRoot, aView, aPoint, theColor);

	CHECK(theReadFlag && abs(theColor[0] - theWant.r) <= 6 && abs(theColor[1] - theWant.g) <= 6 && abs(theColor[2] - theWant.b) <= 6 && theColor[3] == 255,
		@"%@ has the look's color %d, #%02x%02x%02x (it's #%02x%02x%02x, opacity %d)", aWhat, (int) aColor, theWant.r, theWant.g, theWant.b,
		theColor[0], theColor[1], theColor[2], theColor[3]);
}

static void CheckLine(NSBitmapImageRep *aPicture, NSView *aRoot, NSView *aView, NSPoint aPoint, bool aDarkFlag, NSString *aWhat)
{
	//	A thin line is moved onto whole pixels, so it may be up to one of them away from its place.
	const LookRGB	theWant		= LookColorRGB(LookThinLine, aDarkFlag);
	unsigned char	theColor[4];
	unsigned int	theNumFound	= 0;
	CGFloat			y;

	for (y = -1.5; y <= 1.5; y += 0.5)
		if (ReadColor(aPicture, aRoot, aView, NSMakePoint(aPoint.x, aPoint.y + y), theColor)
		 && abs(theColor[0] - theWant.r) <= 6 && abs(theColor[1] - theWant.g) <= 6 && abs(theColor[2] - theWant.b) <= 6)
			theNumFound++;
	CHECK(theNumFound > 0, @"%@ is there, in the look's color #%02x%02x%02x", aWhat, theWant.r, theWant.g, theWant.b);
}

static void CheckDrawing(Sheet *aSheet, bool aDarkFlag, NSString *aWhen)
{
	NSBitmapImageRep	*thePicture	= PictureOf(aSheet);
	NSView				*theButton;
	CGFloat				w, h;

	//	every name has its room, and every control is in the sheet
	for (NSView *theView in [aSheet all])
	{
		CHECK(NSContainsRect([aSheet bounds], [theView frame]), @"%@:  %@ is in the sheet", aWhen, [theView className]);
		if ([theView isKindOfClass:[NSControl class]] && ! [theView isKindOfClass:[NSSlider class]])
		{
			const NSSize	theNeed	= [[(NSControl *) theView cell] cellSizeForBounds:[theView bounds]];

			CHECK(theNeed.width <= NSWidth([theView frame]) + 0.5 && theNeed.height <= NSHeight([theView frame]) + 0.5, @"%@:  %@ (%@) has room (%@ needed, %@ there)", aWhen,
				[theView className], ([theView respondsToSelector:@selector(title)] ? [(NSButton *) theView title] : [(NSControl *) theView stringValue]),
				NSStringFromSize(theNeed), NSStringFromSize([theView frame].size));
		}
	}

	//	colors, a little inside each control's left end, where no letter is
	theButton = [aSheet reset];
	h = NSHeight([theButton bounds]);
	CheckColor(thePicture, aSheet, theButton, NSMakePoint(8.0, 0.5*h), LookButton, aDarkFlag, [aWhen stringByAppendingString:@":  a button"]);
	CheckColor(thePicture, aSheet, theButton, NSMakePoint(0.5, 0.5), LookPage, aDarkFlag, [aWhen stringByAppendingString:@":  a button's corner, which is round,"]);
	CheckColor(thePicture, aSheet, [aSheet save], NSMakePoint(8.0, 0.5*h), LookMain, aDarkFlag, [aWhen stringByAppendingString:@":  the main button"]);
	CheckColor(thePicture, aSheet, [aSheet onOff], NSMakePoint(8.0, 0.5*h), ([[aSheet onOff] state] == NSControlStateValueOn ? LookChosen : LookButton), aDarkFlag,
		[aWhen stringByAppendingString:@":  the on/off button"]);
	CheckColor(thePicture, aSheet, [aSheet list], NSMakePoint(8.0, 0.5*h), LookButton, aDarkFlag, [aWhen stringByAppendingString:@":  a list"]);
	CheckColor(thePicture, aSheet, [[aSheet tabs] tabs][1], NSMakePoint(8.0, 0.5*NSHeight([[[aSheet tabs] tabs][1] bounds])), LookChosen, aDarkFlag, [aWhen stringByAppendingString:@":  the current tab"]);
	CheckColor(thePicture, aSheet, [[aSheet tabs] tabs][3], NSMakePoint(5.0, 0.5*NSHeight([[[aSheet tabs] tabs][3] bounds])), LookPanel, aDarkFlag, [aWhen stringByAppendingString:@":  another tab"]);
	h = NSHeight([[aSheet boxOn] bounds]);
	CheckColor(thePicture, aSheet, [aSheet boxOn], NSMakePoint(3.5, 0.5*h), LookMain, aDarkFlag, [aWhen stringByAppendingString:@":  a box that is on"]);
	CheckColor(thePicture, aSheet, [aSheet boxOff], NSMakePoint(10.0, 0.5*h), LookPage, aDarkFlag, [aWhen stringByAppendingString:@":  the middle of a box that is off"]);
	w = NSWidth([[aSheet slider] bounds]);
	CheckColor(thePicture, aSheet, [aSheet slider], NSMakePoint(0.1*w, 0.5*NSHeight([[aSheet slider] bounds])), LookMain, aDarkFlag, [aWhen stringByAppendingString:@":  a slider's filled part"]);
	CheckColor(thePicture, aSheet, [aSheet slider], NSMakePoint(0.9*w, 0.5*NSHeight([[aSheet slider] bounds])), LookThinLine, aDarkFlag, [aWhen stringByAppendingString:@":  a slider's other part"]);
	CheckColor(thePicture, aSheet, [aSheet field], NSMakePoint(8.0, 0.5*NSHeight([[aSheet field] bounds])), LookPanel, aDarkFlag, [aWhen stringByAppendingString:@":  a box to type in"]);
}

static void FindBlurred(CALayer *aLayer, CGFloat aWant, NSString *aName, NSMutableArray *someBlurred)
{
	//	A layer with something drawn in it, by itself or by the Mac in a part of it, in fewer pixels than the screen shows
	if ([aLayer contents] != nil && [aLayer contentsScale] < aWant - 0.01)
		[someBlurred addObject:[NSString stringWithFormat:@"%@ %@ %g", aName, [aLayer className], [aLayer contentsScale]]];
	for (CALayer *theLayer in [aLayer sublayers])
		FindBlurred(theLayer, aWant, aName, someBlurred);
}

static void CheckSharp(Sheet *aSheet, CGFloat aFactor, NSString *aWhen)
{
	const CGFloat	theWant	= aFactor * [[aSheet window] backingScaleFactor];
	NSMutableArray	*theBlurred	= [NSMutableArray array];

	for (NSView *theView in [aSheet all])
	{
		const CGFloat	theBacking	= [theView convertSizeToBacking:NSMakeSize(100.0, 100.0)].width / 100.0;

		CHECK(fabs(theBacking - theWant) < 0.01, @"%@:  %@ has %g pixels for a point (%g wanted)", aWhen, [theView className], theBacking, theWant);
		FindBlurred([theView layer], theWant, [theView className], theBlurred);
	}
	CHECK([theBlurred count] == 0, @"%@:  everything is drawn in the screen's pixels, %g for a point (%@)", aWhen, theWant, [theBlurred componentsJoinedByString:@", "]);
}

static NSEvent *MouseEvent(NSEventType aType, NSWindow *aWindow, NSPoint aPoint, NSInteger aClickCount)
{
	return [NSEvent mouseEventWithType:aType location:aPoint modifierFlags:0 timestamp:Now() windowNumber:[aWindow windowNumber] context:nil
				eventNumber:0 clickCount:aClickCount pressure:(aType == NSEventTypeLeftMouseUp ? 0.0 : 1.0)];
}

static void ClickAt(NSView *aView, CGFloat x, CGFloat y)	//	in the view's own coordinates
{
	const NSPoint	thePoint	= [aView convertPoint:NSMakePoint(x, y) toView:nil];

	[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseDown, [aView window], thePoint, 1) atStart:NO];
	[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseUp,   [aView window], thePoint, 1) atStart:NO];
	RunFor(0.15);
}

static void Drag(NSWindow *aWindow, NSPoint aStart, NSPoint anEnd)	//	with the mouse button held, in the window's coordinates
{
	const NSPoint	theMiddle	= NSMakePoint(0.5*(aStart.x + anEnd.x), 0.5*(aStart.y + anEnd.y));

	[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseDown,	 aWindow, aStart,	 1) atStart:NO];
	[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseDragged, aWindow, theMiddle, 1) atStart:NO];
	[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseDragged, aWindow, anEnd,	 1) atStart:NO];
	[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseUp,		 aWindow, anEnd,	 1) atStart:NO];
	RunFor(0.2);
}

static NSString	*gFingers	= nil;	//	the folder where the tool trackpad.m, beside this file, waits to be asked

static int AskTool(NSString *aFile, NSString *aText, NSString *anAnswer)
{
	//	The Mac doesn't let this program make events for the whole Mac, but on GitHub's computers the script that started it may,
	//	with the tool trackpad.m.  That waits in a folder for a file with what it's to do, and leaves another with a number:  0,
	//	or 3 where this Mac doesn't let it either.  This gives that number, or -1 without an answer.
	NSString		*theAnswer	= [gFingers stringByAppendingPathComponent:anAnswer],
					*theText	= nil;
	const double	theEnd		= Now() + 20.0;

	[[NSFileManager defaultManager] removeItemAtPath:theAnswer error:NULL];
	[aText writeToFile:[gFingers stringByAppendingPathComponent:aFile] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
	while (theText == nil && Now() < theEnd)
	{
		RunFor(0.02);
		theText = [NSString stringWithContentsOfFile:theAnswer encoding:NSUTF8StringEncoding error:NULL];
	}
	return (theText != nil ? [theText intValue] : -1);
}

static int DragPointer(NSWindow *aWindow, NSPoint aStart, NSPoint anEnd)	//	the Mac's own pointer, as Drag() above, and gives the tool's number
{
	const CGFloat	theTop		= NSMaxY([[[NSScreen screens] firstObject] frame]);
	const NSPoint	theStart	= [aWindow convertPointToScreen:aStart],
					theEnd		= [aWindow convertPointToScreen:anEnd];
	const int		theStatus	= AskTool(@"mouse.drag", [NSString stringWithFormat:@"%.2f %.2f %.2f %.2f\n", theStart.x, theTop - theStart.y, theEnd.x, theTop - theEnd.y],
									@"mouse.done");

	RunFor(0.2);
	return theStatus;
}

static void DrawEdge(NSTableView *aTable, NSInteger aColumn, CGFloat aChange)	//	the right edge of a column's heading
{
	NSTableHeaderView	*theHeader	= [aTable headerView];
	const NSRect		theHeading	= [theHeader headerRectOfColumn:aColumn];
	const CGFloat		x			= NSMaxX(theHeading) - 1.0,
						y			= NSMidY(theHeading);

	Drag([aTable window], [theHeader convertPoint:NSMakePoint(x, y) toView:nil], [theHeader convertPoint:NSMakePoint(x + aChange, y) toView:nil]);
}

static void TurnWheel(NSScrollView *aScroll, int32_t aNumPixels)	//	positive:  towards the end
{
	CGEventRef	theEvent	= CGEventCreateScrollWheelEvent(NULL, kCGScrollEventUnitPixel, 1, -aNumPixels);

	if (theEvent != NULL)
	{
		[aScroll scrollWheel:[NSEvent eventWithCGEvent:theEvent]];
		CFRelease(theEvent);
	}
	RunFor(0.4);
}

static void Click(NSView *aView)
{
	ClickAt(aView, NSMidX([aView bounds]), NSMidY([aView bounds]));
}

static void WaitFor(bool (^aCondition)(void))	//	up to two seconds, for a Mac that is busy with something else
{
	const double	theEnd	= Now() + 2.0;

	while ( ! aCondition() && Now() < theEnd)
		RunFor(0.05);
}

static void PressKey(unichar aCharacter, unsigned short aKeyCode)
{
	NSString	*theText	= [NSString stringWithCharacters:&aCharacter length:1];
	NSInteger	theWindow	= [[NSApp keyWindow] windowNumber];

	[NSApp postEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:Now() windowNumber:theWindow context:nil
		characters:theText charactersIgnoringModifiers:theText isARepeat:NO keyCode:aKeyCode] atStart:NO];
	[NSApp postEvent:[NSEvent keyEventWithType:NSEventTypeKeyUp location:NSZeroPoint modifierFlags:0 timestamp:Now() windowNumber:theWindow context:nil
		characters:theText charactersIgnoringModifiers:theText isARepeat:NO keyCode:aKeyCode] atStart:NO];
	RunFor(0.15);
}

static void CheckClicks(Sheet *aSheet, bool aDarkFlag, NSString *aWhen)
{
	unsigned int	theNumPresses;
	CGFloat			w;
	double			theValue;
	NSUInteger		i;
	__block int		theNumTabs	= 0;

	#define CLICKED(aView, aWhat)																										\
		theNumPresses = [aSheet numPresses];																							\
		Click(aView);																													\
		WaitFor(^bool(void) { return [aSheet numPresses] > theNumPresses; });															\
		CHECK([aSheet numPresses] == theNumPresses + 1 && [aSheet lastSender] == (aView), @"%@:  a click on %@ counts once (%u)",		\
			aWhen, aWhat, [aSheet numPresses] - theNumPresses)

	CLICKED([aSheet reset], @"a button");
	CLICKED([aSheet save], @"the main button");
	CLICKED([aSheet more], @"the small round button");
	CHECK( ! [[[aSheet reset] cell] isHighlighted] && ! [[[aSheet more] cell] isHighlighted], @"%@:  a button springs back", aWhen);
	{
		//	The Mac gives such a button a state, which each press turns over.  The button may not show it.
		NSBitmapImageRep	*thePicture	= PictureOf(aSheet);

		CheckColor(thePicture, aSheet, [aSheet reset], NSMakePoint(8.0, 18.0), LookButton, aDarkFlag, [aWhen stringByAppendingString:@":  a button pressed once"]);
		CheckColor(thePicture, aSheet, [aSheet more], NSMakePoint(5.0, 18.0), LookButton, aDarkFlag, [aWhen stringByAppendingString:@":  the small round one pressed once"]);
		CheckColor(thePicture, aSheet, [aSheet save], NSMakePoint(8.0, 18.0), LookMain, aDarkFlag, [aWhen stringByAppendingString:@":  the main button pressed once"]);
	}

	//	the on/off button, twice
	if ([aSheet numPresses] % 2 != 0)
		[aSheet setNumPresses:[aSheet numPresses] + 1];
	CLICKED([aSheet onOff], @"the on/off button");
	CHECK([[aSheet onOff] state] == NSControlStateValueOn && [[[aSheet onOff] title] isEqualToString:@"Back to One View"], @"%@:  it's on, and says so", aWhen);
	CheckColor(PictureOf(aSheet), aSheet, [aSheet onOff], NSMakePoint(8.0, 18.0), LookChosen, aDarkFlag, [aWhen stringByAppendingString:@":  the on/off button that is on"]);
	CLICKED([aSheet onOff], @"the on/off button once more");
	CHECK([[aSheet onOff] state] == NSControlStateValueOff && [[[aSheet onOff] title] isEqualToString:@"Side by Side"], @"%@:  it's off again", aWhen);
	CheckColor(PictureOf(aSheet), aSheet, [aSheet onOff], NSMakePoint(8.0, 18.0), LookButton, aDarkFlag, [aWhen stringByAppendingString:@":  the on/off button that is off again"]);

	//	dimmed ones do nothing
	theNumPresses = [aSheet numPresses];
	Click([aSheet dimmed]);
	Click([aSheet boxDimmed]);
	Click([aSheet dimmedSlider]);
	CHECK([aSheet numPresses] == theNumPresses && [[aSheet boxDimmed] state] == NSControlStateValueOn && [[aSheet dimmedSlider] doubleValue] == 0.7, @"%@:  the dimmed ones do nothing", aWhen);

	//	boxes:  on the mark, on the name, and beyond the name, where it does nothing
	theNumPresses = [aSheet numPresses];
	ClickAt([aSheet boxOff], 10.0, 12.0);
	CHECK([[aSheet boxOff] state] == NSControlStateValueOn && [aSheet numPresses] == theNumPresses + 1, @"%@:  a click on a box turns it on", aWhen);
	ClickAt([aSheet boxOff], 50.0, 12.0);
	CHECK([[aSheet boxOff] state] == NSControlStateValueOff && [aSheet numPresses] == theNumPresses + 2, @"%@:  and a click on its name off", aWhen);
	w = [[[aSheet boxOff] cell] cellSize].width;
	ClickAt([aSheet boxOff], w + 8.0, 12.0);
	CHECK([[aSheet boxOff] state] == NSControlStateValueOff && [aSheet numPresses] == theNumPresses + 2, @"%@:  beyond its name a click does nothing (%g of %g points)", aWhen,
		w + 8.0, NSWidth([[aSheet boxOff] bounds]));
	ClickAt([aSheet curved], 10.0, 12.0);
	CHECK([[aSheet curved] state] == NSControlStateValueOn && [[aSheet flat] state] == NSControlStateValueOff, @"%@:  of two choices the one clicked is on and the other off", aWhen);
	ClickAt([aSheet flat], 10.0, 12.0);
	CHECK([[aSheet curved] state] == NSControlStateValueOff && [[aSheet flat] state] == NSControlStateValueOn, @"%@:  and back", aWhen);

	//	the tabs
	[[aSheet tabs] setTabChosen:^{ theNumTabs++; }];
	for (i = 0; i < [[[aSheet tabs] tabs] count]; i++)
	{
		CurvedSpacesButton	*theTab	= [[aSheet tabs] tabs][i];

		Click(theTab);
		CHECK([[aSheet tabView] indexOfTabViewItem:[[aSheet tabView] selectedTabViewItem]] == (NSInteger) i && [theTab state] == NSControlStateValueOn && theNumTabs == (int) i + 1,
			@"%@:  a click on “%@” shows that tab (%ld)", aWhen, [theTab title], (long) [[aSheet tabView] indexOfTabViewItem:[[aSheet tabView] selectedTabViewItem]]);
	}
	Click([[aSheet tabs] tabs][1]);
	[[aSheet tabs] setTabChosen:nil];

	//	the slider:  a click on its bar takes the knob there, and a drag moves it
	w = NSWidth([[aSheet slider] bounds]);
	ClickAt([aSheet slider], 0.75*w, 12.0);
	theValue = [[aSheet slider] doubleValue];
	CHECK(fabs(theValue - 0.77) < 0.05, @"%@:  a click at three quarters of the slider sets %g", aWhen, theValue);
	{
		//	On macOS 15 no slider follows events that a program posts to itself, the Mac's own one neither, while from macOS 26
		//	on all do.  (An experiment showed that on January 2, 2027.)  The Mac's own pointer moves them on each.
		const NSPoint	theStart	= [[aSheet slider] convertPoint:NSMakePoint(9.0 + theValue*(w - 18.0), 12.0) toView:nil],
						theEnd		= [[aSheet slider] convertPoint:NSMakePoint(9.0 + 0.3*(w - 18.0), 12.0) toView:nil];
		const int		theStatus	= (gFingers != nil ? DragPointer([aSheet window], theStart, theEnd) : 3);
		bool			theDragFlag	= (theStatus == 0);

		CHECK(theStatus == 0 || theStatus == 3, @"%@:  the tool that drags the pointer answers (%d)", aWhen, theStatus);
		if ( ! theDragFlag)
		{
			if (@available(macOS 26.0, *))
			{
				Drag([aSheet window], theStart, theEnd);
				theDragFlag = true;
			}
			else
				printf("    note:  the slider wasn't dragged, since here it follows the Mac's own pointer only, which the test may not move\n");
		}
		if (theDragFlag)
			CHECK(fabs([[aSheet slider] doubleValue] - 0.3) < 0.03, @"%@:  dragged back to 0.3 it's at %g", aWhen, [[aSheet slider] doubleValue]);
	}
	[[aSheet slider] setDoubleValue:0.3];

	//	the list:  its menu opens, and the arrow key and Return choose
	{
		const NSPoint	thePoint	= [[aSheet list] convertPoint:NSMakePoint(NSMidX([[aSheet list] bounds]), 18.0) toView:nil];
		const unichar	theDown		= NSDownArrowFunctionKey;
		NSString		*theArrow	= [NSString stringWithCharacters:&theDown length:1];
		NSWindow		*theWindow	= [aSheet window];

		[[aSheet list] selectItemAtIndex:0];
		theNumPresses = [aSheet numPresses];
		for (i = 0; i < 3; i++)	//	(Esc closes the menu if it is still open, so that the test goes on)
		{
			NSString				*theKey		= (i == 0 ? theArrow : (i == 1 ? @"\r" : @"\x1B"));
			const unsigned short	theKeyCode	= (i == 0 ? 125 : (i == 1 ? 36 : 53));

			//	(The timers run while the menu is open.)
			[[NSRunLoop currentRunLoop] addTimer:[NSTimer timerWithTimeInterval:0.5 + 0.3*(double) i repeats:NO block:^(NSTimer *aTimer)
			{
				(void) aTimer;
				[NSApp postEvent:[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:Now() windowNumber:[theWindow windowNumber] context:nil
					characters:theKey charactersIgnoringModifiers:theKey isARepeat:NO keyCode:theKeyCode] atStart:NO];
			}] forMode:NSRunLoopCommonModes];
		}
		[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseDown, theWindow, thePoint, 1) atStart:NO];
		[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseUp,   theWindow, thePoint, 1) atStart:NO];
		RunFor(1.5);
		CHECK([[aSheet list] indexOfSelectedItem] == 1 && [aSheet numPresses] == theNumPresses + 1, @"%@:  the list's menu takes the arrow key and Return (item %ld, %u)", aWhen,
			(long) [[aSheet list] indexOfSelectedItem], [aSheet numPresses] - theNumPresses);
	}
	#undef CLICKED
}

static void CheckKeys(Sheet *aSheet, NSString *aWhen, NSString *aFolder)
{
	NSWindow		*theWindow		= [aSheet window];
	unsigned int	theNumPresses	= [aSheet numPresses];
	NSText			*theEditor;
	NSRect			theBox,
					theLine;

	WaitFor(^bool(void) { return [theWindow isKeyWindow]; });
	CHECK([theWindow isKeyWindow], @"%@:  the window has the keyboard", aWhen);
	[theWindow makeFirstResponder:nil];
	PressKey('\r', 36);
	WaitFor(^bool(void) { return [aSheet numPresses] > theNumPresses; });
	CHECK([aSheet numPresses] == theNumPresses + 1 && [aSheet lastSender] == [aSheet save], @"%@:  Return presses the main button (%u)", aWhen, [aSheet numPresses] - theNumPresses);
	CHECK([theWindow makeFirstResponder:[aSheet reset]], @"%@:  the keyboard can go to a button", aWhen);
	PressKey(' ', 49);
	WaitFor(^bool(void) { return [aSheet numPresses] > theNumPresses + 1; });
	CHECK([aSheet numPresses] == theNumPresses + 2 && [aSheet lastSender] == [aSheet reset], @"%@:  the space bar presses the button that the keyboard is on (%u)", aWhen,
		[aSheet numPresses] - theNumPresses);
	WritePicture(aFolder, [NSString stringWithFormat:@"round-keyboard-%@.png", [aWhen stringByReplacingOccurrencesOfString:@" " withString:@"-"]], [theWindow contentView]);

	//	typing:  the letters stand where the box's text stood
	CHECK([theWindow makeFirstResponder:[aSheet field]], @"%@:  the keyboard can go to a box", aWhen);
	theEditor = [[aSheet field] currentEditor];
	CHECK(theEditor != nil, @"%@:  and types there", aWhen);
	PressKey('4', 21);
	PressKey('5', 23);
	CHECK([[[aSheet field] stringValue] isEqualToString:@"45"], @"%@:  what one types takes the old text's place (“%@”)", aWhen, [[aSheet field] stringValue]);
	if (theEditor != nil)
	{
		theBox	= [[aSheet field] convertRect:[[aSheet field] bounds] toView:nil];
		theLine	= [theEditor convertRect:[theEditor bounds] toView:nil];
		printf("    %s:  the editor's frame is %s in %s\n", [aWhen UTF8String], [NSStringFromRect(theLine) UTF8String], [NSStringFromRect(theBox) UTF8String]);
		CHECK(NSContainsRect(NSInsetRect(theBox, -0.5, -0.5), theLine) && fabs(NSMidY(theBox) - NSMidY(theLine)) < 2.0, @"%@:  the editor is in the middle of the box (%@ in %@)", aWhen,
			NSStringFromRect(theLine), NSStringFromRect(theBox));
	}
	WritePicture(aFolder, [NSString stringWithFormat:@"round-typing-%@.png", [aWhen stringByReplacingOccurrencesOfString:@" " withString:@"-"]], [theWindow contentView]);
	PressKey('\t', 48);
	CHECK([theWindow firstResponder] != theEditor || [[aSheet field] currentEditor] == nil, @"%@:  Tab leaves the box", aWhen);
	[theWindow makeFirstResponder:nil];
	[[aSheet field] setStringValue:@"90"];
}


#pragma mark -
#pragma mark a list, a link, a part with a title, and a bar of progress

@interface SecondSheet : NSView <NSTableViewDataSource, NSTableViewDelegate>
@property (strong) NSTableView						*table;
@property (strong) CurvedSpacesScrollCard			*card;
@property (strong) CurvedSpacesCard					*part;
@property (strong) CurvedSpacesButton				*link;
@property (strong) CurvedSpacesProgressBar			*halfBar, *fullBar, *unknownBar;
@property NSInteger									numRows;
@property unsigned int								numPresses;
@end

@implementation SecondSheet

- (void)drawRect:(NSRect)aDirtyRect
{
	[LookNSColor(LookPage) setFill];
	NSRectFill(aDirtyRect);
}

- (void)pressed:(id)aSender
{
	(void) aSender;
	[self setNumPresses:[self numPresses] + 1];
}

- (NSInteger)numberOfRowsInTableView:(NSTableView *)aTable
{
	(void) aTable;
	return [self numRows];
}

- (NSTableRowView *)tableView:(NSTableView *)aTable rowViewForRow:(NSInteger)aRow
{
	(void) aTable;
	(void) aRow;
	return [[CurvedSpacesRowView alloc] initWithFrame:NSZeroRect];
}

- (NSView *)tableView:(NSTableView *)aTable viewForTableColumn:(NSTableColumn *)aColumn row:(NSInteger)aRow
{
	(void) aTable;
	return [CurvedSpacesRowCell cellWithControl:LookRowLabel([[aColumn identifier] isEqualToString:@"name"] ?
				[NSString stringWithFormat:@"The view number %ld", (long) aRow + 1] : @"January 1", LookText)];
}

- (instancetype)init
{
	self = [super initWithFrame:NSMakeRect(0.0, 0.0, SHEET_WIDTH, SHEET_HEIGHT)];
	if (self != nil)
	{
		NSScrollView	*theScroll	= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 400.0, 150.0)];
		NSArray			*theNames	= @[@[@"name", @"Name", @220.0], @[@"date", @"Saved", @120.0]];

		[self setNumRows:3];
		[self setTable:[[NSTableView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 400.0, 150.0)]];
		for (NSArray *theName in theNames)
		{
			NSTableColumn	*theColumn	= [[NSTableColumn alloc] initWithIdentifier:theName[0]];

			[theColumn setTitle:theName[1]];
			[theColumn setWidth:[theName[2] doubleValue]];
			[theColumn setSortDescriptorPrototype:[NSSortDescriptor sortDescriptorWithKey:theName[0] ascending:YES]];
			[[self table] addTableColumn:theColumn];
		}
		[[self table] setRowHeight:28.0];
		[theScroll setDocumentView:[self table]];
		SetPlainList([self table]);
		[[self table] setDelegate:self];
		[[self table] setDataSource:self];
		[[self table] setSortDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"date" ascending:NO]]];
		[self setCard:[[CurvedSpacesScrollCard alloc] initWithFrame:NSMakeRect(16.0, 220.0, 468.0, 164.0) scrollView:theScroll corner:LOOK_CARD_CORNER]];
		[self addSubview:[self card]];

		[self setLink:[CurvedSpacesButton linkWithTitle:@"Show it in the web browser" target:self action:@selector(pressed:)]];
		[[self link] setFrame:NSMakeRect(16.0, 184.0, [[[self link] cell] cellSize].width, 24.0)];
		[self addSubview:[self link]];

		[self setHalfBar:[[CurvedSpacesProgressBar alloc] initWithFrame:NSMakeRect(16.0, 156.0, 200.0, 16.0)]];
		[[self halfBar] setDoubleValue:0.5];
		[self addSubview:[self halfBar]];
		[self setFullBar:[[CurvedSpacesProgressBar alloc] initWithFrame:NSMakeRect(232.0, 156.0, 120.0, 16.0)]];
		[[self fullBar] setDoubleValue:1.0];
		[self addSubview:[self fullBar]];
		[self setUnknownBar:[[CurvedSpacesProgressBar alloc] initWithFrame:NSMakeRect(364.0, 156.0, 120.0, 16.0)]];
		[self addSubview:[self unknownBar]];

		[self setPart:[[CurvedSpacesCard alloc] initWithFrame:NSMakeRect(16.0, 16.0, 468.0, 128.0) title:@"A part with a title"]];
		[self addSubview:[self part]];
	}
	return self;
}

@end

static CGFloat FirstMark(NSBitmapImageRep *aPicture, NSView *aRoot, NSView *aView, NSRect anArea, LookRGB aGround)	//	where its first letter begins, or -1.0
{
	unsigned char	theColor[4];
	CGFloat			x,
					y;

	for (x = NSMinX(anArea); x < NSMaxX(anArea); x += 0.25)
		for (y = NSMinY(anArea); y < NSMaxY(anArea); y += 0.5)
			if (ReadColor(aPicture, aRoot, aView, NSMakePoint(x, y), theColor)
			 && abs(theColor[0] - aGround.r) + abs(theColor[1] - aGround.g) + abs(theColor[2] - aGround.b) > 120)
				return x;
	return -1.0;
}

static void CheckClickOnLink(SecondSheet *aSheet, NSString *aWhen)
{
	Click([aSheet link]);
	CHECK([aSheet numPresses] == 1, @"%@:  a click on the link counts once (%u)", aWhen, [aSheet numPresses]);
}

static CGFloat PlaceOfWidth(NSTableView *aTable, CGFloat aWidth)	//	what a column takes of the list:  its width and the list's space beside it, in whole pixels
{
	const CGFloat	thePixel	= 1.0 / (ScaleOfView(aTable) * [[aTable window] backingScaleFactor]);

	return thePixel * floor((aWidth + [aTable intercellSpacing].width) / thePixel + 0.5 + 1.0e-6);
}

static void CheckRoundingOfColumns(NSTableView *aTable, NSString *aWhen)
{
	//	The Mac rounds the place of each column by itself to the nearest whole pixel, and a half one up.  FitColumnsInRoom()
	//	reckons with that, or a list would be up to half a pixel wider for each of its columns than there is room.
	NSTableColumn	*theColumn	= [[aTable tableColumns] objectAtIndex:1];
	const CGFloat	theOldWidth	= [theColumn width];
	CGFloat			theWidth,
					theWorst	= 0.0;
	NSMutableArray	*thePlaces	= [NSMutableArray array];

	for (theWidth = 100.0; theWidth < 112.0; theWidth += 1.0)
	{
		[theColumn setWidth:theWidth];
		theWorst = fmax(theWorst, fabs(NSWidth([aTable rectOfColumn:1]) - PlaceOfWidth(aTable, theWidth)));
		[thePlaces addObject:[NSString stringWithFormat:@"%g", NSWidth([aTable rectOfColumn:1])]];
	}
	[theColumn setWidth:theOldWidth];
	printf("    %s:  columns of 100 to 111 points, with %g beside them, take %s\n", [aWhen UTF8String], [aTable intercellSpacing].width, [[thePlaces componentsJoinedByString:@", "] UTF8String]);
	CHECK(theWorst < 1.0e-6, @"%@:  the Mac rounds the place of each column to the nearest whole pixel, and a half one up (%g points off)", aWhen, theWorst);
}

static void CheckColumnsFill(SecondSheet *aSheet, CGFloat aFirst, CGFloat aSecond, NSString *aWhen)	//	the columns' widths, or 0.0 for what the other leaves
{
	NSTableView		*theTable	= [aSheet table];
	NSTableColumn	*theFirst	= [[theTable tableColumns] objectAtIndex:0],
					*theSecond	= [[theTable tableColumns] objectAtIndex:1];
	CGFloat			theRoom;

	RunFor(0.1);	//	(the columns follow as soon as the program has nothing else to do)
	theRoom = NSWidth([[[theTable enclosingScrollView] contentView] bounds]) - NSMaxX([theTable rectOfColumn:1]);
	CHECK(theRoom > -1.0e-6 && theRoom < 1.0 + 1.0e-6, @"%@:  the columns fill the list's place, and no more (%g points are left)", aWhen, theRoom);
	CHECK(fabs(NSMaxX([theTable rectOfColumn:1]) - PlaceOfWidth(theTable, [theFirst width]) - PlaceOfWidth(theTable, [theSecond width])) < 1.0e-6,
		@"%@:  they stand one after the other, with the list's space for each (%g and %g, up to %g)", aWhen, [theFirst width], [theSecond width], NSMaxX([theTable rectOfColumn:1]));
	CHECK((aFirst <= 0.0 || fabs([theFirst width] - aFirst) < 1.01) && (aSecond <= 0.0 || fabs([theSecond width] - aSecond) < 1.01),	//	(the mouse moves by whole points of the window)
		@"%@:  they have the widths that they should (%g and %g, not %g and %g)", aWhen, [theFirst width], [theSecond width], aFirst, aSecond);
	CHECK([LayoutProblems(aSheet) count] == 0, @"%@:  nothing is wrong with it (%@)", aWhen, [LayoutProblems(aSheet) componentsJoinedByString:@";  "]);
}

static void CheckColumns(SecondSheet *aSheet, NSUInteger anOption, NSString *aWhen)
{
	//	One column takes what the others leave, also once the user has drawn the edge of one with the mouse.  None gets less
	//	than its least width.  And other widths that the list has meanwhile, far too narrow ones among them, leave no trace.
	//	(The Mac held the edges of a column that it may resize itself, anOption, where the list had no room for a wider one.)
	static const int	theDrawnOnes[]	= {1, 1, 0, 0, 0},
						theChanges[]	= {60, -84, -40, 24, -24};
	NSTableView		*theTable	= [aSheet table];
	NSTableColumn	*theFirst	= [[theTable tableColumns] objectAtIndex:0],
					*theSecond	= [[theTable tableColumns] objectAtIndex:1];
	const NSRect	theFrame	= OwnFrame([aSheet card]);
	NSRect			theOther;
	CGFloat			theFirstWidth,
					theSecondWidth,
					theRoom,
					theFirstWant,
					theSecondWant;
	int				i,
					theNumWrong	= 0;

	[theFirst setMinWidth:160.0];
	[theSecond setMinWidth:60.0];
	[theFirst setResizingMask:(NSTableColumnAutoresizingMask | NSTableColumnUserResizingMask)];
	[theSecond setResizingMask:(anOption | NSTableColumnUserResizingMask)];
	CheckRoundingOfColumns(theTable, aWhen);
	FitColumn(theTable, 0);
	CheckColumnsFill(aSheet, 0.0, 120.0, [aWhen stringByAppendingString:@", a column that is fitted"]);
	for (i = 0; i < 5; i++)	//	the edge between the two, and the list's right one:  what one gets the other gives
	{
		theFirstWidth	= [theFirst width]  + (theDrawnOnes[i] == 0 ? theChanges[i] : -theChanges[i]);
		theSecondWidth	= [theSecond width] - (theDrawnOnes[i] == 0 ? theChanges[i] : -theChanges[i]);
		DrawEdge(theTable, theDrawnOnes[i], theChanges[i]);
		CheckColumnsFill(aSheet, theFirstWidth, theSecondWidth, [aWhen stringByAppendingFormat:@", the %s one's edge drawn by %d points", (theDrawnOnes[i] == 0 ? "first" : "second"), theChanges[i]]);
	}

	theFirstWidth	= [theFirst width];
	theSecondWidth	= [theSecond width];
	for (i = 0; i < 40; i++)
	{
		theOther			= theFrame;
		theOther.size.width	= 60.0 + (CGFloat) ((197*i) % 409);	//	(in no order)
		[[aSheet card] setFrame:theOther];
		if (i % 5 == 4)
			RunFor(0.02);
		theRoom			= NSWidth([[[theTable enclosingScrollView] contentView] bounds]) + 1.0e-6;
		theFirstWant	= 160.0;
		theSecondWant	= theSecondWidth;	//	which gives way only where it must
		while (theSecondWant > 60.0 && PlaceOfWidth(theTable, theFirstWant) + PlaceOfWidth(theTable, theSecondWant) > theRoom)
			theSecondWant -= 1.0;
		while (PlaceOfWidth(theTable, theFirstWant + 1.0) + PlaceOfWidth(theTable, theSecondWant) <= theRoom)
			theFirstWant += 1.0;
		if (fabs([theFirst width] - theFirstWant) > 1.0e-6 || fabs([theSecond width] - theSecondWant) > 1.0e-6)
			if (theNumWrong++ == 0)
				printf("    %s:  the first wrong widths are %g and %g, not %g and %g, in %g points for both\n", [aWhen UTF8String], [theFirst width], [theSecond width],
					theFirstWant, theSecondWant, theRoom);
	}
	CHECK(theNumWrong == 0, @"%@:  in each of 40 other widths of the list the columns share it as they should (%d don't)", aWhen, theNumWrong);
	[[aSheet card] setFrame:theFrame];
	CHECK(fabs([theFirst width] - theFirstWidth) < 1.0e-6 && fabs([theSecond width] - theSecondWidth) < 1.0e-6,
		@"%@:  after that they are as wide as before (%g and %g, were %g and %g)", aWhen, [theFirst width], [theSecond width], theFirstWidth, theSecondWidth);
	CheckColumnsFill(aSheet, theFirstWidth, theSecondWidth, [aWhen stringByAppendingString:@", after other widths of the list"]);
	for (NSTableColumn *theColumn in @[theFirst, theSecond])
	{
		[theColumn setWidth:[theColumn width] + 30.0];
		RunFor(0.1);
		CHECK(fabs([theFirst width] - theFirstWidth) < 1.0e-6 && fabs([theSecond width] - theSecondWidth) < 1.0e-6,
			@"%@:  a width that the user hasn't drawn doesn't stay (%g and %g, were %g and %g)", aWhen, [theFirst width], [theSecond width], theFirstWidth, theSecondWidth);
	}
	DrawEdge(theTable, 1, 400.0);
	CheckColumnsFill(aSheet, 160.0, 0.0, [aWhen stringByAppendingString:@", the second one drawn wider than there is room"]);

	//	Where none can give way, each keeps its least width.  (For such a list see TestLists().)
	[theSecond setMinWidth:500.0];
	RunFor(0.1);
	printf("    %s:  when nothing can give way, the columns are %g and %g wide, at least %g and %g, in a place of %g\n", [aWhen UTF8String], [theFirst width], [theSecond width],
		[theFirst minWidth], [theSecond minWidth], NSWidth([[[theTable enclosingScrollView] contentView] bounds]));
}

static void CheckSecondSheet(CGFloat aFactor, bool aDarkFlag, NSString *aFolder)
{
	NSString					*theWhen	= [NSString stringWithFormat:@"%@ %g percent", (aDarkFlag ? @"dark" : @"light"), 100.0*aFactor];
	SecondSheet					*theSheet	= [[SecondSheet alloc] init];
	CurvedSpacesWindowView		*theView;
	NSWindow					*theWindow	= [[NSWindow alloc] initWithContentRect:NSMakeRect(40.0, 60.0, 300.0, 200.0) styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable)
												backing:NSBackingStoreBuffered defer:NO];
	NSBitmapImageRep			*thePicture;
	NSTableView					*theTable	= [theSheet table];
	NSRect						theRow;
	CGFloat						h;

	printf("a list, a link and the rest, %s\n", [theWhen UTF8String]);
	ChooseLookFactor(aFactor);
	[theWindow setReleasedWhenClosed:NO];
	[theWindow setTitle:@"A list"];
	[theWindow setAppearance:[NSAppearance appearanceNamed:(aDarkFlag ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua)]];
	theView = [CurvedSpacesWindowView putView:theSheet inWindow:theWindow smallestSize:[theSheet frame].size];
	[theWindow makeKeyAndOrderFront:nil];
	[theTable selectRowIndexes:[NSIndexSet indexSetWithIndex:1] byExtendingSelection:NO];
	RunFor(0.3);
	CHECK([theView factor] == aFactor, @"%@:  the window takes the size (%g)", theWhen, [theView factor]);
	CHECK([theTable numberOfRows] == 3 && [theTable selectedRow] == 1, @"%@:  the list has its rows", theWhen);
	CHECK([LayoutProblems(theSheet) count] == 0, @"%@:  everything has its room (%@)", theWhen, [LayoutProblems(theSheet) componentsJoinedByString:@";  "]);

	thePicture	= PictureOf(theSheet);
	theRow		= [theTable rectOfRow:1];
	CheckColor(thePicture, theSheet, theTable, NSMakePoint(NSMinX(theRow) + 3.0, NSMidY(theRow)), LookChosen, aDarkFlag, [theWhen stringByAppendingString:@":  the chosen row"]);
	theRow		= [theTable rectOfRow:0];
	CheckColor(thePicture, theSheet, theTable, NSMakePoint(NSMinX(theRow) + 3.0, NSMidY(theRow)), LookPanel, aDarkFlag, [theWhen stringByAppendingString:@":  another row"]);
	theRow		= [theTable rectOfRow:2];
	CheckColor(thePicture, theSheet, theTable, NSMakePoint(NSMinX(theRow) + 3.0, NSMidY(theRow)), LookPanel, aDarkFlag, [theWhen stringByAppendingString:@":  the row below, without a stripe,"]);
	h			= NSHeight([[theTable headerView] bounds]);
	CheckColor(thePicture, theSheet, [theTable headerView], NSMakePoint(200.0, 0.5*h), LookPanel, aDarkFlag, [theWhen stringByAppendingString:@":  the headings' ground"]);
	CheckLine(thePicture, theSheet, [theTable headerView], NSMakePoint(200.0, ([[theTable headerView] isFlipped] ? h - 0.5 : 0.5)), aDarkFlag,
		[theWhen stringByAppendingString:@":  the line under them"]);
	CheckColor(thePicture, theSheet, [theSheet card], NSMakePoint(3.0, 80.0), LookPanel, aDarkFlag, [theWhen stringByAppendingString:@":  the list's panel"]);
	CheckColor(thePicture, theSheet, [theSheet card], NSMakePoint(1.0, 1.0), LookPage, aDarkFlag, [theWhen stringByAppendingString:@":  its corner, which is round,"]);
	CheckLine(thePicture, theSheet, [theSheet part], NSMakePoint(234.0, 0.5), aDarkFlag, [theWhen stringByAppendingString:@":  the line around a part with a title"]);
	CheckColor(thePicture, theSheet, [theSheet halfBar], NSMakePoint(40.0, 8.0), LookMain, aDarkFlag, [theWhen stringByAppendingString:@":  what is done of some work"]);
	CheckColor(thePicture, theSheet, [theSheet halfBar], NSMakePoint(160.0, 8.0), LookThinLine, aDarkFlag, [theWhen stringByAppendingString:@":  what is left of it"]);
	CheckColor(thePicture, theSheet, [theSheet fullBar], NSMakePoint(110.0, 8.0), LookMain, aDarkFlag, [theWhen stringByAppendingString:@":  work that is done"]);

	//	Each heading begins where the texts below it do.  The sorted column has an arrow beside its name, and the other
	//	none:  there are letters' colors in that place.
	{
		unsigned int	theNumArrows[2]	= {0, 0};
		unsigned char	theColor[4];
		const LookRGB	theGround		= LookColorRGB(LookPanel, aDarkFlag);
		CGFloat			x,
						y;
		int				i;

		for (i = 0; i < 2; i++)
		{
			const NSRect	theHeading	= [[theTable headerView] headerRectOfColumn:i],
							theCell		= NSIntersectionRect([theTable rectOfColumn:i], [theTable rectOfRow:0]);
			const CGFloat	theStart	= FirstMark(thePicture, theSheet, [theTable headerView],
											NSMakeRect(NSMinX(theHeading), NSMinY(theHeading) + 4.0, 40.0, NSHeight(theHeading) - 8.0), theGround),
							theText		= FirstMark(thePicture, theSheet, theTable,
											NSMakeRect(NSMinX(theCell), NSMinY(theCell) + 4.0, 40.0, NSHeight(theCell) - 8.0), theGround),
							theEnd		= theStart + ceil([(i == 0 ? @"Name" : @"Saved") sizeWithAttributes:
											@{NSFontAttributeName: [NSFont systemFontOfSize:LOOK_NOTE_SIZE weight:NSFontWeightMedium]}].width) + 4.0;

			CHECK(theStart >= 0.0 && theText >= 0.0 && fabs(theStart - theText) < 1.6, @"%@:  a heading begins where the texts below it do (%g and %g points)", theWhen,
				theStart, theText);
			for (x = 0.0; x < 10.0; x += 0.5)
				for (y = -3.0; y <= 3.0; y += 0.5)
					if (ReadColor(thePicture, theSheet, [theTable headerView], NSMakePoint(theEnd + x, NSMidY(theHeading) + y), theColor)
					 && abs(theColor[0] - theGround.r) + abs(theColor[1] - theGround.g) + abs(theColor[2] - theGround.b) > 120)
						theNumArrows[i]++;
		}
		CHECK(theNumArrows[0] == 0 && theNumArrows[1] >= 5, @"%@:  the heading that the list is sorted by has an arrow, and the other none (%u and %u dark points)", theWhen,
			theNumArrows[1], theNumArrows[0]);
	}

	//	The bar of a piece of work whose length nobody knows:  a part of it goes to and fro.
	if ( ! [[NSWorkspace sharedWorkspace] accessibilityDisplayShouldReduceMotion])
	{
		unsigned char	theColor[4];
		const LookRGB	theFilled	= LookColorRGB(LookMain, aDarkFlag);
		double			theLeast	= 1000.0,
						theMost		= -1000.0;
		int				i;
		CGFloat			x;

		for (i = 0; i < 4; i++)		//	(four looks, since it may be turning around at two of them)
		{
			unsigned int	theCount	= 0;
			double			theSum		= 0.0;

			thePicture = PictureOf(theSheet);
			for (x = 1.0; x < 119.0; x += 1.0)
				if (ReadColor(thePicture, theSheet, [theSheet unknownBar], NSMakePoint(x, 8.0), theColor) && abs(theColor[0] - theFilled.r) + abs(theColor[1] - theFilled.g)
						+ abs(theColor[2] - theFilled.b) < 30)
				{
					theCount++;
					theSum += x;
				}
			CHECK(theCount >= 15 && theCount <= 45, @"%@:  a quarter of the bar is filled while nobody knows how far the work is (%u of 118 points)", theWhen, theCount);
			if (theCount > 0)
			{
				theLeast	= fmin(theLeast, theSum / (double) theCount);
				theMost		= fmax(theMost, theSum / (double) theCount);
			}
			RunFor(0.25);
		}
		CHECK(theMost - theLeast > 10.0, @"%@:  and it goes to and fro (from %g to %g)", theWhen, theLeast, theMost);
	}
	[[theSheet unknownBar] setDoubleValue:0.0];
	RunFor(0.05);

	//	the link
	CheckClickOnLink(theSheet, theWhen);
	WritePicture(aFolder, [NSString stringWithFormat:@"round-list-%@-%g.png", (aDarkFlag ? @"dark" : @"light"), 100.0*aFactor], [theWindow contentView]);
	WriteScreenPicture(aFolder, [NSString stringWithFormat:@"round-screen-list-%@-%g.png", (aDarkFlag ? @"dark" : @"light"), 100.0*aFactor], theWindow);

	//	A longer list, scrolled by the wheel and by the program:  its letters lie on the screen's pixels all the same.
	{
		NSScrollView	*theScroll	= [theTable enclosingScrollView];
		const CGFloat	thePixels	= aFactor * [theWindow backingScaleFactor];
		CGFloat			theOld,
						theDown;
		int				i;

		[theScroll setHasVerticalScroller:YES];
		[theSheet setNumRows:60];
		[theTable reloadData];
		RunFor(0.2);
		for (i = 0; i < 4; i++)
		{
			theOld = NSMinY([[theScroll contentView] bounds]);
			if (i < 2)
				TurnWheel(theScroll, 37 + 100*i);
			else
			if (i == 2)
			{
				[[theScroll contentView] scrollToPoint:NSMakePoint(0.0, theOld + 31.3)];
				[theScroll reflectScrolledClipView:[theScroll contentView]];
			}
			else
				[theTable scrollRowToVisible:59];
			RunFor(0.2);
			theDown = NSMinY([[theScroll contentView] bounds]);
			CHECK(theDown > theOld + 5.0 && fabs(thePixels*theDown - round(thePixels*theDown)) < 0.01, @"%@:  the list scrolls by whole pixels (from %g to %g points, %g pixels down)", theWhen,
				theOld, theDown, thePixels*theDown);
			CHECK([LayoutProblems(theSheet) count] == 0, @"%@:  scrolled, its rows are in order (%@)", theWhen, [LayoutProblems(theSheet) componentsJoinedByString:@";  "]);
		}
		WriteScreenPicture(aFolder, [NSString stringWithFormat:@"round-screen-list-scrolled-%@-%g.png", (aDarkFlag ? @"dark" : @"light"), 100.0*aFactor], theWindow);

		CheckColumns(theSheet, (aDarkFlag ? NSTableColumnAutoresizingMask : NSTableColumnNoResizing), theWhen);
	}
	[theWindow orderOut:nil];
}


#pragma mark -
#pragma mark what has no room, and the windows

static void CheckRoom(NSView *aControl, NSSize aWhole, NSString *aText, NSString *aWhat)	//	in its own size and in half of its width
{
	[aControl setFrameSize:aWhole];
	CHECK(TextCutOff(aControl) == nil, @"%@ shows all of its text in its own size (“%@” is cut off)", aWhat, TextCutOff(aControl));
	[aControl setFrameSize:NSMakeSize(0.5*aWhole.width, aWhole.height)];
	CHECK([TextCutOff(aControl) isEqualToString:aText], @"%@ has no room for “%@” in half of it (“%@”)", aWhat, aText, TextCutOff(aControl));
}

static void TestRoom(void)
{
	CurvedSpacesButton		*thePush	= [CurvedSpacesButton buttonWithTitle:@"Save This View…" target:nil action:NULL],
							*theBox		= [CurvedSpacesButton checkboxWithTitle:@"Show yourself" target:nil action:NULL],
							*theSmall	= [CurvedSpacesButton buttonWithTitle:@"…" target:nil action:NULL];
	CurvedSpacesPopUpButton	*theList	= [[CurvedSpacesPopUpButton alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, 36.0) pullsDown:NO];
	NSTextField				*theLabel	= LookLabel(@"Field of view:", LOOK_TEXT_SIZE, LookText, false),
							*theNote	= LookLabel(@"A note that needs more than one line when there is no more room for it than this.", LOOK_NOTE_SIZE, LookQuietText, true);
	NSView					*theSheet	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 400.0, 200.0)];
	CGFloat					theWidth;

	printf("what has no room\n");
	[theList addItemsWithTitles:@[@"Short", @"The longest of its items"]];
	theWidth = [[theList cell] cellSize].width;
	CheckRoom(thePush, NSMakeSize([[thePush cell] cellSize].width, LOOK_PILL_HEIGHT), @"Save This View…", @"a button");
	CheckRoom(theBox, NSMakeSize([[theBox cell] cellSize].width, LOOK_LINE_HEIGHT), @"Show yourself", @"a box");
	CheckRoom(theList, NSMakeSize(theWidth, LOOK_PILL_HEIGHT), @"The longest of its items", @"a list that shows another item");
	CheckRoom(theLabel, NSMakeSize(ceil([[theLabel cell] cellSize].width), 18.0), @"Field of view:", @"a label");
	[theSmall setFrameSize:NSMakeSize(LOOK_PILL_HEIGHT, LOOK_PILL_HEIGHT)];
	CHECK(TextCutOff(theSmall) == nil, @"the small round button has room for its mark");

	//	A command in a list, which never stands on it, may have a longer name.
	[theList addItemWithTitle:@"A command whose name is longer than any of the others"];
	[[theList lastItem] setTag:LIST_COMMAND_TAG];
	[theList setFrameSize:NSMakeSize(theWidth, LOOK_PILL_HEIGHT)];
	CHECK([[theList cell] cellSize].width == theWidth && TextCutOff(theList) == nil, @"a list is as wide as the items that it can show (%g, %g with a command)", theWidth, [[theList cell] cellSize].width);

	//	A note on two lines, and a text that is cut short on purpose, which has all of it in its explanation
	[theNote setFrameSize:NSMakeSize(260.0, HeightOfLabel(theNote, 260.0))];
	CHECK(TextCutOff(theNote) == nil && HeightOfLabel(theNote, 260.0) > 20.0, @"a note has room in the height that it needs (%g)", HeightOfLabel(theNote, 260.0));
	[theNote setFrameSize:NSMakeSize(260.0, 16.0)];
	CHECK(TextCutOff(theNote) != nil, @"but not on one line");
	[theLabel setFrameSize:NSMakeSize(30.0, 18.0)];
	ExplainTextCutShort(theLabel);
	CHECK(TextCutOff(theLabel) == nil, @"a label that is cut short on purpose, and explains itself, is no fault");

	//	the check of a whole window:  first all is well, then one fault after another
	[thePush setFrame:NSMakeRect(10.0, 150.0, [[thePush cell] cellSize].width, LOOK_PILL_HEIGHT)];
	[theBox setFrame:NSMakeRect(10.0, 110.0, [[theBox cell] cellSize].width, LOOK_LINE_HEIGHT)];
	[theList setFrame:NSMakeRect(10.0, 60.0, theWidth, LOOK_PILL_HEIGHT)];
	for (NSView *theView in @[thePush, theBox, theList])
		[theSheet addSubview:theView];
	CHECK([LayoutProblems(theSheet) count] == 0, @"a sheet on which all is well (%@)", [LayoutProblems(theSheet) componentsJoinedByString:@";  "]);
	[theBox setFrameOrigin:NSMakePoint(10.0, 140.0)];
	CHECK([LayoutProblems(theSheet) count] == 1 && [[LayoutProblems(theSheet) firstObject] containsString:@"cover each other"], @"a box under a button is noticed (%@)",
		[LayoutProblems(theSheet) componentsJoinedByString:@";  "]);
	[theBox setHidden:YES];
	CHECK([LayoutProblems(theSheet) count] == 0, @"but for a hidden one");
	[theBox setHidden:NO];
	[theBox setFrameOrigin:NSMakePoint(10.0, -4.0)];
	CHECK([LayoutProblems(theSheet) count] == 1 && [[LayoutProblems(theSheet) firstObject] containsString:@"sticks out"], @"a box over the edge is noticed (%@)",
		[LayoutProblems(theSheet) componentsJoinedByString:@";  "]);
	[theBox setFrame:NSMakeRect(10.0, 110.0, 40.0, LOOK_LINE_HEIGHT)];
	CHECK([LayoutProblems(theSheet) count] == 1 && [[LayoutProblems(theSheet) firstObject] containsString:@"no room"], @"a box without room for its name is noticed (%@)",
		[LayoutProblems(theSheet) componentsJoinedByString:@";  "]);
	[theBox setFrame:NSMakeRect(10.0, 110.0, [[theBox cell] cellSize].width, LOOK_LINE_HEIGHT)];

	//	words in a box for text, which are in the way once something is written there
	{
		NSScrollView			*theScroll	= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 180.0, 60.0)];
		NSTextView				*theText	= [[NSTextView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 180.0, 60.0)];
		CurvedSpacesScrollCard	*theCard;
		NSTextField				*theHint	= LookLabel(@"Write here.", LOOK_TEXT_SIZE, LookQuietText, false);

		[theScroll setDocumentView:theText];
		theCard = [[CurvedSpacesScrollCard alloc] initWithFrame:NSMakeRect(200.0, 20.0, 180.0, 80.0) scrollView:theScroll corner:LOOK_TEXT_CORNER];
		[theHint setFrame:NSMakeRect(215.0, 60.0, 100.0, 18.0)];
		[theSheet addSubview:theCard];
		[theSheet addSubview:theHint];
		CHECK([LayoutProblems(theSheet) count] == 0, @"a hint in an empty box for text is no fault (%@)", [LayoutProblems(theSheet) componentsJoinedByString:@";  "]);
		[theText setString:@"A note"];
		CHECK([LayoutProblems(theSheet) count] == 1 && [[LayoutProblems(theSheet) firstObject] containsString:@"cover each other"], @"but it is one over written words (%@)",
			[LayoutProblems(theSheet) componentsJoinedByString:@";  "]);
		[theCard removeFromSuperview];
		[theHint removeFromSuperview];
	}

	//	and the same inside of other views, in a window, in the largest size
	{
		NSWindow				*theWindow	= [[NSWindow alloc] initWithContentRect:NSMakeRect(60.0, 80.0, 600.0, 300.0) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
		NSTextField				*theMacsOwn	= [NSTextField labelWithString:@"The Mac's own label"];
		CurvedSpacesScaledView	*theScaled	= [[CurvedSpacesScaledView alloc] initWithView:theSheet factor:1.5];

		[theWindow setReleasedWhenClosed:NO];
		[theWindow setContentView:theScaled];
		[theWindow orderFront:nil];
		RunFor(0.2);
		CHECK([LayoutProblems([theWindow contentView]) count] == 0, @"all is well in the window too (%@)", [LayoutProblems([theWindow contentView]) componentsJoinedByString:@";  "]);
		[theBox setFrameOrigin:NSMakePoint(10.0, 140.0)];
		CHECK([LayoutProblems([theWindow contentView]) count] == 1, @"and a fault is noticed there");
		[theBox setFrameOrigin:NSMakePoint(10.0, 110.0)];
		[theMacsOwn setFrameOrigin:NSMakePoint(10.0, 20.0)];
		[theSheet addSubview:theMacsOwn];
		RunFor(0.2);
		CHECK([LayoutProblems([theWindow contentView]) count] == 0, @"nor is anything wrong with one of the Mac's own labels (%@)", [LayoutProblems([theWindow contentView]) componentsJoinedByString:@";  "]);
		[theWindow orderOut:nil];
	}

	//	A view that is larger by its bounds alone, as none of the program's may be:  its button has a picture of its
	//	own, between two pixels of the screen.  And a picture that has too few of them.
	{
		NSWindow			*theWindow	= [[NSWindow alloc] initWithContentRect:NSMakeRect(60.0, 80.0, 500.0, 300.0) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
		NSView				*theLarger	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 500.0, 300.0)],
							*theCoarse	= [[NSView alloc] initWithFrame:NSMakeRect(20.0, 20.0, 100.0, 50.0)];
		CurvedSpacesButton	*theButton	= [CurvedSpacesButton buttonWithTitle:@"Reset" target:nil action:NULL];
		CALayer				*theLayer	= [CALayer layer];
		NSArray<NSString *>	*theProblems;

		[theWindow setReleasedWhenClosed:NO];
		[theLarger setBoundsSize:NSMakeSize(400.0, 240.0)];
		[theButton setFrame:NSMakeRect(13.0, 100.0, 90.0, LOOK_PILL_HEIGHT)];
		[theLarger addSubview:theButton];
		[theWindow setContentView:[[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 500.0, 300.0)]];
		[[theWindow contentView] addSubview:theLarger];
		[theWindow orderFront:nil];
		RunFor(0.2);
		theProblems = LayoutProblems([theWindow contentView]);
		CHECK([theProblems count] == 1 && [[theProblems firstObject] containsString:@"between the screen's pixels"], @"a button between two pixels is noticed (%@)", [theProblems componentsJoinedByString:@";  "]);
		[theLarger removeFromSuperview];

		[theCoarse setLayer:theLayer];
		[theCoarse setWantsLayer:YES];
		[theLayer setContents:[[NSImage alloc] initWithSize:NSMakeSize(50.0, 25.0)]];
		[theLayer setContentsScale:0.5];
		[[theWindow contentView] addSubview:theCoarse];
		RunFor(0.2);
		[theLayer setContentsScale:0.5];
		theProblems = LayoutProblems([theWindow contentView]);
		CHECK([theProblems count] == 1 && [[theProblems firstObject] containsString:@"is drawn in"], @"and a picture with too few pixels (%@)", [theProblems componentsJoinedByString:@";  "]);
		[theWindow orderOut:nil];
	}
}

static bool SizesMatch(NSSize a, NSSize b)
{
	return (fabs(a.width - b.width) < 1.01 && fabs(a.height - b.height) < 1.01);	//	(a window's size is whole points)
}

static NSWindow *EmptyWindow(CGFloat aWidth, CGFloat aHeight)
{
	const NSRect	theRoom		= [[NSScreen mainScreen] visibleFrame];
	NSWindow		*theWindow	= [[NSWindow alloc] initWithContentRect:NSMakeRect(NSMinX(theRoom) + 30.0, NSMaxY(theRoom) - 60.0 - aHeight, aWidth, aHeight)
									styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable) backing:NSBackingStoreBuffered defer:NO];

	[theWindow setReleasedWhenClosed:NO];
	return theWindow;
}

static bool LiesOnPixels(NSView *aView)	//	each of its edges between two of the screen's pixels, and none within one
{
	const NSRect	thePlace	= [aView convertRect:[aView bounds] toView:nil];
	const CGFloat	thePixels	= [[aView window] backingScaleFactor],
					theEdges[4]	= {thePixels * NSMinX(thePlace), thePixels * NSMaxX(thePlace), thePixels * NSMinY(thePlace), thePixels * NSMaxY(thePlace)};
	unsigned int	i;

	for (i = 0; i < 4; i++)
		if (fabs(theEdges[i] - round(theEdges[i])) > 0.01)
			return false;
	return true;
}

static bool CornerLiesOnPixels(NSView *aView)	//	its top left corner
{
	const NSRect	thePlace	= [aView convertRect:[aView bounds] toView:nil];
	const CGFloat	thePixels	= [[aView window] backingScaleFactor];

	return (fabs(thePixels * NSMinX(thePlace) - round(thePixels * NSMinX(thePlace))) < 0.01 && fabs(thePixels * NSMaxY(thePlace) - round(thePixels * NSMaxY(thePlace))) < 0.01);
}

static bool FramesMatch(NSRect a, NSRect b)	//	but for the last digits, which the Mac may change
{
	return (fabs(NSMinX(a) - NSMinX(b)) < 1.0e-6 && fabs(NSMinY(a) - NSMinY(b)) < 1.0e-6 && fabs(NSWidth(a) - NSWidth(b)) < 1.0e-6 && fabs(NSHeight(a) - NSHeight(b)) < 1.0e-6);
}

@interface FlippedView : NSView		//	with a button in the middle of its size, as it is
@end
@implementation FlippedView
- (BOOL)isFlipped
{
	return YES;
}
@end

static void TestPlaces(void)
{
	//	Every control, and every view that draws, stands on whole pixels of the screen, in each size and wherever the
	//	window's contents are.  The program reads and sets the places in the contents' own measures as if nothing were
	//	changed, if it takes the views off the pixels first or asks OwnFrame().
	static const CGFloat		theFactors[]	= {1.25, 1.5, 0.91, 1.0, 1.25};
	NSWindow					*theWindow		= EmptyWindow(700.0, 460.0);
	NSView						*theContents	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 440.0, 290.0)],
								*theHolder		= [[NSView alloc] initWithFrame:NSMakeRect(203.3, 85.0, 150.0, 75.0)],		//	(draws nothing, so it stays where it is)
								*theDocument	= [[FlippedView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 170.0, 600.0)];
	CurvedSpacesButton			*theButton		= [CurvedSpacesButton buttonWithTitle:@"Reset" target:nil action:NULL],
								*theBox			= [CurvedSpacesButton checkboxWithTitle:@"Maps" target:nil action:NULL],
								*theInner		= [CurvedSpacesButton buttonWithTitle:@"Undo" target:nil action:NULL],
								*theFirst		= [CurvedSpacesButton buttonWithTitle:@"First" target:nil action:NULL],
								*theSecond		= [CurvedSpacesButton buttonWithTitle:@"Second" target:nil action:NULL],
								*theLow			= [CurvedSpacesButton buttonWithTitle:@"Low" target:nil action:NULL];
	NSTextField					*theLabel		= LookLabel(@"Field of view:", LOOK_TEXT_SIZE, LookText, false);
	CurvedSpacesThinLine		*theLine		= [[CurvedSpacesThinLine alloc] initWithFrame:NSMakeRect(0.0, 81.0, 440.0, 1.0)];
	CurvedSpacesCard			*theCard		= [[CurvedSpacesCard alloc] initWithFrame:NSMakeRect(17.0, 3.0, 181.0, 75.0) title:@"A part"];
	NSView						*theHeading		= [[theCard subviews] firstObject];		//	its title
	const NSRect				theHeadingFrame	= [theHeading frame];
	NSTabView					*theTabs		= [[NSTabView alloc] initWithFrame:NSMakeRect(13.0, 165.0, 170.0, 71.0)];
	CurvedSpacesTabBar			*theBar;
	NSScrollView				*theScroll		= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 170.0, 100.0)];
	CurvedSpacesScrollCard		*theScrollCard;
	CurvedSpacesScaledView		*theScaled;
	NSArray<NSView *>			*theViews;
	NSMutableArray<NSValue *>	*theOwnFrames	= [NSMutableArray array],
								*thePixelFrames	= [NSMutableArray array];
	NSUInteger					i,
								j;
	NSRect						thePixelPlace;
	NSString					*theWhen;
	void						(^CheckPlaces)(NSString *);

	printf("the places on the screen's pixels\n");
	[theButton setFrame:NSMakeRect(13.0, 101.0, 91.0, LOOK_PILL_HEIGHT)];
	[theLabel setFrame:NSMakeRect(109.0, 109.5, 88.0, 18.0)];
	[theBox setFrame:NSMakeRect(7.0, 9.0, 87.0, LOOK_LINE_HEIGHT)];
	[theHolder addSubview:theBox];
	[theInner setFrame:NSMakeRect(5.0, 3.0, 77.0, LOOK_PILL_HEIGHT)];
	[[theCard body] addSubview:theInner];
	for (NSButton *thePageButton in @[theFirst, theSecond])
	{
		NSTabViewItem	*theItem	= [[NSTabViewItem alloc] initWithIdentifier:[thePageButton title]];
		NSView			*thePage	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 170.0, 71.0)];

		[thePageButton setFrame:NSMakeRect(11.0, 7.0, 83.0, LOOK_PILL_HEIGHT)];
		[thePage addSubview:thePageButton];
		[theItem setLabel:[thePageButton title]];
		[theItem setView:thePage];
		[theTabs addTabViewItem:theItem];
	}
	[theTabs setTabViewType:NSNoTabsNoBorder];
	theBar = [[CurvedSpacesTabBar alloc] initWithFrame:NSMakeRect(13.0, 241.0, 170.0, LOOK_PILL_HEIGHT) tabView:theTabs];
	[theLow setFrame:NSMakeRect(9.0, 211.0, 75.0, LOOK_PILL_HEIGHT)];
	[theDocument addSubview:theLow];
	[theScroll setHasVerticalScroller:YES];
	[theScroll setDocumentView:theDocument];
	theScrollCard = [[CurvedSpacesScrollCard alloc] initWithFrame:NSMakeRect(229.0, 171.0, 187.0, 103.0) scrollView:theScroll corner:LOOK_CARD_CORNER];
	for (NSView *theView in @[theButton, theLabel, theHolder, theLine, theCard, theTabs, theBar, theScrollCard])
		[theContents addSubview:theView];
	theViews = @[theButton, theLabel, theBox, theLine, theCard, theInner, theFirst, theBar, theScrollCard, theLow];
	for (NSView *theView in theViews)
		[theOwnFrames addObject:[NSValue valueWithRect:[theView frame]]];

	theScaled = [[CurvedSpacesScaledView alloc] initWithView:theContents factor:1.25];
	[theWindow setContentView:[[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 700.0, 460.0)]];
	[theScaled setFrameOrigin:NSMakePoint(11.0, 7.0)];
	[[theWindow contentView] addSubview:theScaled];
	[theWindow orderFront:nil];
	RunFor(0.2);

	CheckPlaces = ^(NSString *aWhen)
	{
		NSUInteger	k;

		for (k = 0; k < [theViews count]; k++)
		{
			NSView			*theView	= theViews[k];
			const NSRect	theOwn		= [theOwnFrames[k] rectValue];

			CHECK(LiesOnPixels(theView), @"%@:  %@ lies on the screen's pixels (%@, at %@ of the window)", aWhen, [theView className], NSStringFromRect([theView frame]),
				NSStringFromRect([theView convertRect:[theView bounds] toView:nil]));
			CHECK(NSEqualRects(OwnFrame(theView), theOwn), @"%@:  and keeps its own place (%@ for %@)", aWhen, NSStringFromRect(OwnFrame(theView)), NSStringFromRect(theOwn));
			CHECK(fabs(NSMinX([theView frame]) - NSMinX(theOwn)) * [theScaled factor] < 0.51 && fabs(NSMinY([theView frame]) - NSMinY(theOwn)) * [theScaled factor] < 0.51
			   && NSWidth([theView frame]) * [theScaled factor] < NSWidth(theOwn) * [theScaled factor] + 1.01, @"%@:  which is less than a pixel away (%@ for %@)", aWhen,
				NSStringFromRect([theView frame]), NSStringFromRect(theOwn));
			if ([theView isKindOfClass:[NSControl class]])
				CHECK(NSWidth([theView frame]) > NSWidth(theOwn) - 0.01 && NSHeight([theView frame]) > NSHeight(theOwn) - 0.01, @"%@:  a control has all of its room (%@ for %@)", aWhen,
					NSStringFromRect([theView frame]), NSStringFromRect(theOwn));
		}
		CHECK([LayoutProblems([theWindow contentView]) count] == 0, @"%@:  nothing is wrong (%@)", aWhen, [LayoutProblems([theWindow contentView]) componentsJoinedByString:@";  "]);
	};

	//	each size, and the contents elsewhere in the window
	for (i = 0; i < sizeof(theFactors)/sizeof(theFactors[0]); i++)
	{
		theWhen = [NSString stringWithFormat:@"%g percent", 100.0*theFactors[i]];
		[theScaled setFactor:theFactors[i]];
		[theScaled setFrameSize:NSMakeSize(theFactors[i] * 440.0, theFactors[i] * 290.0)];
		RunFor(0.1);
		CheckPlaces(theWhen);
	}
	[theScaled setFrameOrigin:NSMakePoint(20.4, 13.7)];
	RunFor(0.1);
	CheckPlaces(@"elsewhere in the window");

	//	Layouts over and over move nothing.
	for (NSView *theView in theViews)
		[thePixelFrames addObject:[NSValue valueWithRect:[theView frame]]];
	for (i = 0; i < 20; i++)
	{
		[theScaled takeOffPixels];
		if (i == 0)
			for (j = 0; j < [theViews count]; j++)
				CHECK(FramesMatch([theViews[j] frame], [theOwnFrames[j] rectValue]), @"taken off the pixels, each has its own frame (%@ for %@)", NSStringFromRect([theViews[j] frame]),
					NSStringFromRect([theOwnFrames[j] rectValue]));
		[theScaled putOnPixels];
	}
	for (j = 0; j < [theViews count]; j++)
		CHECK(FramesMatch([theViews[j] frame], [thePixelFrames[j] rectValue]), @"after 20 layouts it stands where it stood (%@, was %@)", NSStringFromRect([theViews[j] frame]),
			NSStringFromRect([thePixelFrames[j] rectValue]));

	//	What the program changes, it finds changed, and on the pixels.
	[theButton setFrameOrigin:NSMakePoint(15.0, 103.0)];
	[theLabel setFrameSize:NSMakeSize(91.0, 18.0)];
	[theHolder setFrameOrigin:NSMakePoint(206.7, 87.0)];
	[theCard setFrame:NSMakeRect(19.0, 1.0, 177.0, 77.0)];
	[theOwnFrames replaceObjectAtIndex:0 withObject:[NSValue valueWithRect:NSMakeRect(15.0, 103.0, 91.0, LOOK_PILL_HEIGHT)]];
	[theOwnFrames replaceObjectAtIndex:1 withObject:[NSValue valueWithRect:NSMakeRect(109.0, 109.5, 91.0, 18.0)]];
	[theOwnFrames replaceObjectAtIndex:4 withObject:[NSValue valueWithRect:NSMakeRect(19.0, 1.0, 177.0, 77.0)]];
	RunFor(0.1);
	CheckPlaces(@"after the program has moved some");
	CHECK(FramesMatch([[theCard body] frame], NSMakeRect(0.0, 0.0, 177.0, 47.0)), @"what is in the part with a title has followed it (%@)", NSStringFromRect([[theCard body] frame]));
	CHECK(FramesMatch(OwnFrame(theHeading), NSOffsetRect(NSMakeRect(NSMinX(theHeadingFrame), NSMinY(theHeadingFrame), NSWidth(theHeadingFrame) - 4.0, NSHeight(theHeadingFrame)), 0.0, 2.0)),
		@"and so has its title (%@, was %@)", NSStringFromRect(OwnFrame(theHeading)), NSStringFromRect(theHeadingFrame));

	//	In a layout the program may give a view the very place that it has on the pixels already.  That is its own one from then on.
	thePixelPlace = [theButton frame];
	CHECK(fabs(NSMinX(thePixelPlace) - 15.0) > 0.01 && fabs(NSMinY(thePixelPlace) - 103.0) > 0.01, @"the button's place on the pixels is another than its own (%@)",
		NSStringFromRect(thePixelPlace));
	[theScaled takeOffPixels];
	[theButton setFrameOrigin:thePixelPlace.origin];
	[theScaled putOnPixels];
	CHECK(FramesMatch(OwnFrame(theButton), NSMakeRect(NSMinX(thePixelPlace), NSMinY(thePixelPlace), 91.0, LOOK_PILL_HEIGHT)) && LiesOnPixels(theButton),
		@"given the place that it has on the pixels, it has that as its own (%@, on the pixels %@)", NSStringFromRect(OwnFrame(theButton)), NSStringFromRect(thePixelPlace));
	[theScaled takeOffPixels];
	[theButton setFrameOrigin:NSMakePoint(15.0, 103.0)];
	[theScaled putOnPixels];
	CheckPlaces(@"and given its former one again");

	//	another page of the tabs, and what scrolls
	[theTabs selectTabViewItemAtIndex:1];
	[theBar refresh];
	RunFor(0.1);
	CHECK(LiesOnPixels(theSecond) && NSEqualRects(OwnFrame(theSecond), NSMakeRect(11.0, 7.0, 83.0, LOOK_PILL_HEIGHT)), @"another page's button lies on them too (%@)",
		NSStringFromRect([theSecond convertRect:[theSecond bounds] toView:nil]));
	for (i = 0; i < 3; i++)
	{
		const CGFloat	theOld	= NSMinY([[theScroll contentView] bounds]);

		if (i == 0)
			TurnWheel(theScroll, 43);
		else
		if (i == 1)
			(void) [theLow scrollRectToVisible:[theLow bounds]];
		else
			[theDocument scrollPoint:NSMakePoint(0.0, theOld + 17.77)];
		RunFor(0.1);
		CHECK(NSMinY([[theScroll contentView] bounds]) > theOld + 5.0 && LiesOnPixels(theLow), @"scrolled, what scrolls lies on them too (from %g to %g, the button at %@)", theOld,
			NSMinY([[theScroll contentView] bounds]), NSStringFromRect([theLow convertRect:[theLow bounds] toView:nil]));
	}
	[theWindow orderOut:nil];
}

@interface RowSheet : NSObject <NSTableViewDataSource, NSTableViewDelegate>	//	a list with a name and a list to choose from in each row
@end

@implementation RowSheet

- (NSInteger)numberOfRowsInTableView:(NSTableView *)aTable
{
	(void) aTable;
	return 30;
}

- (NSTableRowView *)tableView:(NSTableView *)aTable rowViewForRow:(NSInteger)aRow
{
	(void) aTable;
	(void) aRow;
	return [[CurvedSpacesRowView alloc] initWithFrame:NSZeroRect];
}

- (NSView *)tableView:(NSTableView *)aTable viewForTableColumn:(NSTableColumn *)aColumn row:(NSInteger)aRow
{
	CurvedSpacesPopUpButton	*theList;

	(void) aTable;
	if (aColumn == nil)	//	a heading, across the list
		return [CurvedSpacesRowCell cellWithControl:LookRowLabel([NSString stringWithFormat:@"Heading %ld", (long) aRow/8 + 1], LookText)];
	if ([[aColumn identifier] isEqualToString:@"name"])
		return [CurvedSpacesRowCell cellWithControl:LookRowLabel([NSString stringWithFormat:@"Row %ld", (long) aRow + 1], LookText)];
	theList = [[CurvedSpacesPopUpButton alloc] initWithFrame:NSMakeRect(0.0, 0.0, 100.0, LOOK_PILL_HEIGHT) pullsDown:NO];
	[theList addItemsWithTitles:@[@"Fly forward", @"Stop"]];
	return [CurvedSpacesRowCell cellWithControl:theList];
}

@end

@interface GroupedRows : RowSheet	//	with headings, as tall as the Mac makes them
@end

@implementation GroupedRows

- (BOOL)tableView:(NSTableView *)aTable isGroupRow:(NSInteger)aRow
{
	(void) aTable;
	return (aRow % 8 == 0);
}

@end

@interface EvenRows : GroupedRows	//	with headings as tall as the other rows, as the program's list of keys has them
@end

@implementation EvenRows

- (CGFloat)tableView:(NSTableView *)aTable heightOfRow:(NSInteger)aRow
{
	(void) aRow;
	return [aTable rowHeight];
}

@end

static NSTableView *ListOfRows(RowSheet *someRows, NSScrollView *aScroll)	//	with a column for the names and one for the lists to choose from
{
	NSTableView	*theTable	= [[NSTableView alloc] initWithFrame:[aScroll bounds]];

	for (NSArray *theName in @[@[@"name", @"Name", @150.0, @90.0], @[@"does", @"What it does", @180.0, @120.0]])
	{
		NSTableColumn	*theColumn	= [[NSTableColumn alloc] initWithIdentifier:theName[0]];

		[theColumn setTitle:theName[1]];
		[theColumn setWidth:[theName[2] doubleValue]];
		[theColumn setMinWidth:[theName[3] doubleValue]];
		[theTable addTableColumn:theColumn];
	}
	[theTable setRowHeight:42.0];
	[aScroll setHasVerticalScroller:YES];
	[aScroll setDocumentView:theTable];
	SetPlainList(theTable);
	[theTable setDelegate:someRows];
	[theTable setDataSource:someRows];
	return theTable;
}

static void TestLists(void)
{
	//	What can be wrong with a list, and is noticed:  columns that take more than its place has, and rows that begin between
	//	two of the screen's pixels.  And one to choose from has words in sight, also where a line parts its items.
	CurvedSpacesPopUpButton	*theChoice		= [[CurvedSpacesPopUpButton alloc] initWithFrame:NSMakeRect(0.0, 0.0, 200.0, LOOK_PILL_HEIGHT) pullsDown:NO];
	NSWindow				*theWindow		= EmptyWindow(600.0, 300.0);
	NSView					*theContents	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 480.0, 240.0)];
	NSScrollView			*theScroll		= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 400.0, 200.0)];
	RowSheet				*theRows		= [[RowSheet alloc] init];
	NSTableView				*theTable;
	NSTableColumn			*theSecond;
	CurvedSpacesScrollCard	*theCard;
	NSString				*theProblems;

	printf("lists with a fault\n");
	theCard		= [[CurvedSpacesScrollCard alloc] initWithFrame:NSMakeRect(20.0, 20.0, 420.0, 200.0) scrollView:theScroll corner:LOOK_CARD_CORNER];
	theTable	= ListOfRows(theRows, theScroll);
	theSecond	= [[theTable tableColumns] objectAtIndex:1];
	[theTable setColumnAutoresizingStyle:NSTableViewNoColumnAutoresizing];
	[theContents addSubview:theCard];
	[theWindow setContentView:[[CurvedSpacesScaledView alloc] initWithView:theContents factor:1.25]];
	[theWindow orderFront:nil];
	RunFor(0.2);
	CHECK([LayoutProblems([theWindow contentView]) count] == 0, @"a list on which all is well (%@)", [LayoutProblems([theWindow contentView]) componentsJoinedByString:@";  "]);

	[theSecond setWidth:300.0];
	RunFor(0.1);
	theProblems = [LayoutProblems([theWindow contentView]) componentsJoinedByString:@";  "];
	CHECK([theProblems containsString:@"wider than its place"], @"a list wider than its place is noticed (%@;  its columns end at %g, and its place is %g wide)", theProblems,
		NSMaxX([theTable rectOfColumn:1]), NSWidth([[theScroll contentView] bounds]));
	[theSecond setWidth:180.0];
	RunFor(0.1);
	CHECK([LayoutProblems([theWindow contentView]) count] == 0, @"narrower again all is well (%@)", [LayoutProblems([theWindow contentView]) componentsJoinedByString:@";  "]);

	[theTable setRowHeight:41.0];
	RunFor(0.1);
	theProblems = [LayoutProblems([theWindow contentView]) componentsJoinedByString:@";  "];
	CHECK([theProblems containsString:@"begins between two of the screen's pixels"], @"rows that don't begin on a pixel are noticed (%@)", theProblems);
	[theWindow orderOut:nil];

	[theChoice addItemWithTitle:@"Nothing"];
	[[theChoice lastItem] setTag:-1];
	[[theChoice menu] addItem:[NSMenuItem separatorItem]];	//	(its tag is 0 too)
	[theChoice addItemWithTitle:@"Go faster"];
	[[theChoice lastItem] setTag:0];
	CHECK([theChoice selectItemWithTag:-1] && [[theChoice titleOfSelectedItem] isEqualToString:@"Nothing"], @"a list shows the item with a tag (%@)", [theChoice titleOfSelectedItem]);
	CHECK([theChoice selectItemWithTag:0] && [[theChoice titleOfSelectedItem] isEqualToString:@"Go faster"], @"and not the line above it, which has the same (%@)",
		[theChoice titleOfSelectedItem]);
	CHECK( ! [theChoice selectItemWithTag:7] && [[theChoice titleOfSelectedItem] isEqualToString:@"Go faster"], @"a tag that no item has changes nothing (%@)", [theChoice titleOfSelectedItem]);
	CHECK([LayoutProblems(theChoice) count] == 0, @"all is well with it (%@)", [LayoutProblems(theChoice) componentsJoinedByString:@";  "]);
	[theChoice selectItemAtIndex:1];
	theProblems = [LayoutProblems(theChoice) componentsJoinedByString:@";  "];
	CHECK([theProblems containsString:@"shows none of its items"], @"a list without words in sight is noticed (%@)", theProblems);
}

@interface Margins : NSObject	//	how far a view is from the edges of the one around it, as the program placed it
@property (strong) NSView	*view,
							*holder;
@property CGFloat			left,
							right,
							bottom,
							top,
							width,
							height;
@end

@implementation Margins

+ (instancetype)of:(NSView *)aView in:(NSView *)aHolder
{
	Margins			*theMargins	= [[Margins alloc] init];
	const NSRect	theFrame	= OwnFrame(aView);
	const NSSize	theRoom		= OwnFrame(aHolder).size;

	[theMargins setView:aView];
	[theMargins setHolder:aHolder];
	[theMargins setLeft:NSMinX(theFrame)];
	[theMargins setRight:theRoom.width - NSMaxX(theFrame)];
	[theMargins setBottom:NSMinY(theFrame)];
	[theMargins setTop:theRoom.height - NSMaxY(theFrame)];
	[theMargins setWidth:NSWidth(theFrame)];
	[theMargins setHeight:NSHeight(theFrame)];
	return theMargins;
}

- (CGFloat)change	//	the largest of those that may not change by the view's autoresizing mask, in points
{
	Margins							*theNew		= [Margins of:[self view] in:[self holder]];
	const NSAutoresizingMaskOptions	theMask		= [[self view] autoresizingMask];
	CGFloat							theChange	= 0.0;

	if ((theMask & NSViewMinXMargin) == 0)
		theChange = fmax(theChange, fabs([theNew left] - [self left]));
	if ((theMask & NSViewMaxXMargin) == 0 && theMask != NSViewNotSizable)
		theChange = fmax(theChange, fabs([theNew right] - [self right]));
	if ((theMask & NSViewWidthSizable) == 0)
		theChange = fmax(theChange, fabs([theNew width] - [self width]));
	if ((theMask & NSViewMinYMargin) == 0)
		theChange = fmax(theChange, fabs([theNew bottom] - [self bottom]));
	if ((theMask & NSViewMaxYMargin) == 0 && theMask != NSViewNotSizable)
		theChange = fmax(theChange, fabs([theNew top] - [self top]));
	if ((theMask & NSViewHeightSizable) == 0)
		theChange = fmax(theChange, fabs([theNew height] - [self height]));
	return theChange;
}

@end

static NSView *Put(NSView *aView, NSView *aHolder, CGFloat x, CGFloat y, CGFloat aWidth, CGFloat aHeight, NSAutoresizingMaskOptions aMask)
{
	[aView setFrame:NSMakeRect(x, y, aWidth, aHeight)];
	[aView setAutoresizingMask:aMask];
	[aHolder addSubview:aView];
	return aView;
}

static CurvedSpacesButton *NamedButton(NSString *aTitle)
{
	return [CurvedSpacesButton buttonWithTitle:aTitle target:nil action:NULL];
}

static void CheckWidthOfPage(NSScrollView *aPage, CGFloat aFactor, NSString *aWhen)
{
	//	As wide as the scroll view, or as it is beside a scroll bar, and not by a part of a point more or less.  The Mac puts
	//	the edge of the page's place on a pixel, so that may be up to a pixel away.
	const CGFloat	theWidth	= NSWidth([[aPage documentView] frame]),
					thePlace	= NSWidth([[aPage contentView] bounds]),
					theBeside	= NSWidth([aPage frame]) - theWidth,
					theBar		= [NSScroller scrollerWidthForControlSize:NSControlSizeRegular scrollerStyle:NSScrollerStyleLegacy];

	CHECK(fabs(theBeside) < 1.0e-6 || fabs(theBeside - theBar) < 1.0e-6, @"%@:  the page that scrolls is as wide as it should be (%g of %g, a scroll bar is %g)", aWhen, theWidth,
		NSWidth([aPage frame]), theBar);
	CHECK(fabs(theWidth - thePlace) < 1.0 / aFactor + 1.0e-6, @"%@:  and as its place, to a pixel (%g, %g)", aWhen, theWidth, thePlace);
	CHECK(fabs(NSMinX([[aPage contentView] bounds])) < 1.0 / aFactor + 1.0e-6, @"%@:  and it isn't scrolled sideways (%g)", aWhen, NSMinX([[aPage contentView] bounds]));
}

static void TestFollowing(void)
{
	//	A window with tabs, as the program's Settings:  a list with headings and a button, a page that scrolls, and a part with
	//	a title.  Drawn by its corner over hundreds of steps, in each size, it keeps every margin that has to stay, to a
	//	millionth of a point, also on the pages that don't show.  (The Mac's own way rounds each place down to a pixel.)
	enum { theNumSteps = 120 };
	static const CGFloat		theFactors[]	= {1.25, 1.0, 1.5, 1.25};
	const unsigned int			theWide			= NSViewWidthSizable,
								theTall			= NSViewHeightSizable,
								theAtRight		= NSViewMinXMargin,
								theAtLeft		= NSViewMaxXMargin,
								theAtTop		= NSViewMinYMargin,
								theAtBottom		= NSViewMaxYMargin;
	NSWindow					*theWindow		= EmptyWindow(100.0, 100.0);
	NSView						*theContents	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 480.0, 360.0)],
								*theListPage	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 480.0, 258.0)],
								*thePartPage	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 480.0, 258.0)],
								*theDocument	= [[FlippedView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 480.0, 262.0)],		//	(its scroll bar comes and goes)
								*theMacs		= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 480.0, 360.0)],
								*theMacsView;
	NSTabView					*theTabs		= [[NSTabView alloc] initWithFrame:NSMakeRect(0.0, 50.0, 480.0, 258.0)];
	NSScrollView				*thePage		= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 480.0, 258.0)],
								*theScroll		= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 448.0, 190.0)];
	NSTableView					*theTable;
	NSTableColumn				*theSecond;
	CurvedSpacesScrollCard		*theCard;
	CurvedSpacesCard			*thePart;
	CurvedSpacesTabBar			*theBar;
	RowSheet					*theRows		= [[RowSheet alloc] init];
	NSMutableArray<Margins *>	*theMargins;
	NSMutableArray<NSValue *>	*theTabPlaces	= [NSMutableArray array];
	Margins						*theMacsMargins;
	NSSize						theStart;
	NSString					*theWhen,
								*theMoved;
	NSArray<NSString *>			*theProblems;
	uint32_t					theRandom		= 20270101;
	unsigned int				theNumMacsOff	= 0;
	CGFloat						theChange,
								theRoom,
								theMacsWorst	= 0.0;
	size_t						f;
	int							i,
								theNumWrongPages,
								theNumWrongCells;

	printf("what follows a window's size\n");

	//	the page with the list
	theCard		= [[CurvedSpacesScrollCard alloc] initWithFrame:NSMakeRect(16.0, 60.0, 448.0, 190.0) scrollView:theScroll corner:LOOK_CARD_CORNER];
	theTable	= ListOfRows(theRows, theScroll);
	theSecond	= [[theTable tableColumns] objectAtIndex:1];
	(void) Put(theCard, theListPage, 16.0, 60.0, 448.0, 190.0, theWide | theTall);
	FitColumn(theTable, 0);
	(void) Put(NamedButton(@"Use This Key"), theListPage, 337.0, 11.0, 127.0, LOOK_PILL_HEIGHT, theAtRight | theAtBottom);

	//	the page that scrolls:  as wide as its scroll view
	[thePage setHasVerticalScroller:YES];
	[thePage setAutohidesScrollers:YES];
	[thePage setDrawsBackground:NO];
	ScrollByWholePixels(thePage);
	(void) Put(NamedButton(@"Usual Settings"), theDocument, 331.0, 211.0, 133.0, LOOK_PILL_HEIGHT, theAtRight | theAtBottom);
	(void) Put(LookLabel(@"A line of text as wide as the page", LOOK_TEXT_SIZE, LookText, false), theDocument, 16.0, 11.0, 448.0, 18.0, theWide | theAtBottom);
	[theDocument setAutoresizingMask:theWide];
	[thePage setDocumentView:theDocument];
	[thePage tile];
	SetFrameExactly(theDocument, NSMakeRect(0.0, 0.0, [thePage contentSize].width, 262.0));

	//	the page with the part that has a title
	thePart = [[CurvedSpacesCard alloc] initWithFrame:NSMakeRect(16.0, 11.0, 448.0, 231.0) title:@"A part with a title"];
	(void) Put(thePart, thePartPage, 16.0, 11.0, 448.0, 231.0, theWide | theTall);
	(void) Put(NamedButton(@"Import\u2026"), [thePart body], 347.0, 151.0, 91.0, LOOK_PILL_HEIGHT, theAtRight | theAtTop);

	[theTabs setTabViewType:NSNoTabsNoBorder];
	for (NSArray *theTab in @[@[@"List", theListPage], @[@"Page", thePage], @[@"Part", thePartPage]])
	{
		NSTabViewItem	*theItem	= [[NSTabViewItem alloc] initWithIdentifier:theTab[0]];

		[theItem setLabel:theTab[0]];
		[theItem setView:theTab[1]];
		[theTabs addTabViewItem:theItem];
	}
	(void) Put(theTabs, theContents, 0.0, 50.0, 480.0, 258.0, theWide | theTall);
	theBar = [[CurvedSpacesTabBar alloc] initWithFrame:NSMakeRect(16.0, 316.0, 448.0, LOOK_PILL_HEIGHT) tabView:theTabs];
	(void) Put(theBar, theContents, 16.0, 316.0, 448.0, LOOK_PILL_HEIGHT, theWide | theAtTop);
	(void) Put([[CurvedSpacesThinLine alloc] initWithFrame:NSZeroRect], theContents, 0.0, 49.0, 480.0, 1.0, theWide | theAtBottom);
	(void) Put(NamedButton(@"Export Keys\u2026"), theContents, 16.0, 7.0, 127.0, LOOK_PILL_HEIGHT, theAtLeft | theAtBottom);
	(void) Put(NamedButton(@"Show in Finder"), theContents, 331.0, 7.0, 133.0, LOOK_PILL_HEIGHT, theAtRight | theAtBottom);

	//	a part out of sight that would shrink to nothing, and not come back as it was, if the contents had less room only for a moment
	[Put([[NSView alloc] initWithFrame:NSZeroRect], theContents, 150.0, 60.0, 100.0, 90.0, theWide | theTall) setHidden:YES];

	ChooseLookFactor(1.25);
	(void) [CurvedSpacesWindowView putView:theContents inWindow:theWindow smallestSize:NSMakeSize(400.0, 260.0)];
	CHECK(FramesMatch([theTabs frame], NSMakeRect(0.0, 50.0, 480.0, 258.0)), @"put into the window, the tabs' pages have the room that they had (%@)", NSStringFromRect([theTabs frame]));
	[theWindow center];
	[theWindow makeKeyAndOrderFront:nil];	//	(the first press of the mouse in another window only makes it the key one)
	RunFor(0.2);
	theMargins = [NSMutableArray array];
	for (NSView *theHolder in @[theContents, theListPage, thePartPage, thePart, [thePart body], theDocument])
		for (NSView *theView in [theHolder subviews])
			[theMargins addObject:[Margins of:theView in:theHolder]];
	CHECK([theMargins count] == 14, @"14 views follow the window's size (%lu)", (unsigned long) [theMargins count]);
	for (CurvedSpacesButton *theTab in [theBar tabs])
		[theTabPlaces addObject:[NSValue valueWithRect:OwnFrame(theTab)]];

	for (f = 0; f < sizeof(theFactors)/sizeof(theFactors[0]); f++)
	{
		ChooseLookFactor(theFactors[f]);
		RunFor(0.05);
		theStart = [[theWindow contentView] frame].size;

		//	beside them a view that nobody sees and that the Mac moves in its own way, for comparison
		[theMacs setFrame:NSMakeRect(0.0, 0.0, 480.0, 360.0)];
		[[theWindow contentView] addSubview:theMacs];
		theMacsView		= Put([[NSView alloc] initWithFrame:NSZeroRect], theMacs, 331.0, 7.0, 133.0, LOOK_PILL_HEIGHT, theAtRight | theAtBottom);
		theMacsMargins	= [Margins of:theMacsView in:theMacs];

		for (i = 0; i <= theNumSteps; i++)
		{
			NSSize	theSize	= theStart;

			if (i < theNumSteps)
			{
				theRandom			= 1664525u * theRandom + 1013904223u;
				theSize.width		+= (CGFloat) ((theRandom >> 8) % 131u) - 70.0;
				theSize.height		+= (CGFloat) ((theRandom >> 18) % 101u) - 60.0;
			}
			[theWindow setContentSize:theSize];
			theSize = [[theWindow contentView] frame].size;
			theWhen = [NSString stringWithFormat:@"%g percent, step %d, %g by %g", 100.0*theFactors[f], i, theSize.width, theSize.height];

			theMoved	= nil;
			theChange	= 0.0;
			for (Margins *theOld in theMargins)
				if ([theOld change] > theChange)
				{
					theChange	= [theOld change];
					theMoved	= [NSString stringWithFormat:@"%@ %@", [[theOld view] className], NSStringFromRect(OwnFrame([theOld view]))];
				}
			CHECK(theChange < 1.0e-6, @"%@:  every margin that has to stay does (%g points for %@)", theWhen, theChange, theMoved);
			theNumWrongPages = 0;
			for (NSTabViewItem *theItem in [theTabs tabViewItems])
				if (fabs(NSWidth([[theItem view] frame]) - NSWidth([theTabs frame])) > 1.0e-6 || fabs(NSHeight([[theItem view] frame]) - NSHeight([theTabs frame])) > 1.0e-6)
					theNumWrongPages++;
			CHECK(theNumWrongPages == 0, @"%@:  the pages that don't show have the room of the one that does (%d haven't)", theWhen, theNumWrongPages);
			CheckWidthOfPage(thePage, theFactors[f], theWhen);
			CHECK(fabs(NSWidth([theContents frame]) * theFactors[f] - theSize.width) < 1.0e-6 && fabs(NSHeight([theContents frame]) * theFactors[f] - theSize.height) < 1.0e-6,
				@"%@:  the contents fill the window (%@)", theWhen, NSStringFromSize([theContents frame].size));

			theRoom = NSWidth([[theScroll contentView] bounds]) - NSMaxX([theTable rectOfColumn:1]);
			CHECK(theRoom > -1.0e-6 && theRoom < 1.001, @"%@:  the list's columns fill its width to within a point (%g are left)", theWhen, theRoom);

			[theMacs setFrameSize:[theContents frame].size];
			if ([theMacsMargins change] > 1.0e-3)
				theNumMacsOff++;
			theMacsWorst = fmax(theMacsWorst, [theMacsMargins change]);

			if (i % 8 == 7 || i == theNumSteps)
			{
				[theMacs removeFromSuperview];
				[theTabs selectTabViewItemAtIndex:(i / 8) % 3];
				[theBar refresh];
				if ((i / 8) % 3 == 0)
					TurnWheel(theScroll, (i / 8) % 2 == 0 ? 37 : -23);
				RunFor(0.03);
				CheckWidthOfPage(thePage, theFactors[f], [theWhen stringByAppendingFormat:@", %@", [[theTabs selectedTabViewItem] label]]);
				theProblems = LayoutProblems([theWindow contentView]);
				CHECK([theProblems count] == 0, @"%@, %@:  nothing is wrong (%@)", theWhen, [[theTabs selectedTabViewItem] label], [theProblems componentsJoinedByString:@";  "]);
				if ((i / 8) % 3 == 0)
				{
					theNumWrongCells = 0;
					for (NSInteger theRow = 0; theRow < [theTable numberOfRows]; theRow++)
						for (NSInteger theColumn = 0; theColumn < [theTable numberOfColumns]; theColumn++)
						{
							NSView	*theCell	= [theTable viewAtColumn:theColumn row:theRow makeIfNecessary:NO];

							if ([[theCell subviews] count] > 0 && [[Margins of:[theCell subviews][0] in:theCell] width] > 0.0)
							{
								Margins	*theInner	= [Margins of:[theCell subviews][0] in:theCell];

								if (fabs([theInner left]) + fabs([theInner right]) + fabs([theInner bottom]) + fabs([theInner top]) > 1.0e-6)
									theNumWrongCells++;
							}
						}
					CHECK(theNumWrongCells == 0, @"%@:  what is in a cell of the list fills it (%d don't)", theWhen, theNumWrongCells);
					CHECK(LiesOnPixels(theScroll) && CornerLiesOnPixels([theTable headerView]), @"%@:  the list and its headings lie on the screen's pixels (%@, %@)", theWhen,
						NSStringFromRect([theScroll convertRect:[theScroll bounds] toView:nil]), NSStringFromRect([[theTable headerView] convertRect:[[theTable headerView] bounds] toView:nil]));
				}
				[[theWindow contentView] addSubview:theMacs];
			}
			if (i == theNumSteps / 2)
			{
				//	The user draws the second column's edge.  From then on the first one takes what that leaves.
				const NSInteger	theTab		= [theTabs indexOfTabViewItem:[theTabs selectedTabViewItem]];
				const CGFloat	theWidth	= (f % 2 == 0 ? 210.0 : 180.0);

				[theMacs removeFromSuperview];
				[theTabs selectTabViewItemAtIndex:0];
				[theBar refresh];
				RunFor(0.05);
				DrawEdge(theTable, 1, theWidth - [theSecond width]);
				CHECK(fabs([theSecond width] - theWidth) < 1.01, @"%@:  the second column is as wide as the user has drawn it (%g, should be %g)", theWhen, [theSecond width], theWidth);
				[theTabs selectTabViewItemAtIndex:theTab];
				[theBar refresh];
				[[theWindow contentView] addSubview:theMacs];
			}
		}
		[theMacsView removeFromSuperview];
		[theMacs removeFromSuperview];

		//	The window has the size that it began with again.  The names of the tabs are where they were, whichever is chosen.
		for (i = 0; i < 3; i++)
		{
			[theTabs selectTabViewItemAtIndex:i];
			[theBar refresh];
			for (NSUInteger j = 0; j < [[theBar tabs] count]; j++)
				CHECK(FramesMatch(OwnFrame([theBar tabs][j]), [theTabPlaces[j] rectValue]), @"%g percent, tab %d chosen:  the tab %@ is where it was (%@, was %@)", 100.0*theFactors[f], i,
					[[theBar tabs][j] title], NSStringFromRect(OwnFrame([theBar tabs][j])), NSStringFromRect([theTabPlaces[j] rectValue]));
		}
	}
	printf("    (by the Mac's own way a button's margin would have been off in %u of %lu steps, by up to %.3f points)\n", theNumMacsOff,
		(unsigned long) (sizeof(theFactors)/sizeof(theFactors[0]) * (theNumSteps + 1)), theMacsWorst);
	[theWindow orderOut:nil];
}

@interface CurvedSpacesClipView (ForTheTest)
- (NSPoint)pointOnPixels:(NSPoint)aPoint;
@end

@interface CurvedSpacesScrollCard (ForTheTest)
- (void)placeWhatScrolls;
@end

@interface OldClipView : CurvedSpacesClipView	//	answers as the program's own did until the fourth run on GitHub's Mac
@end

@implementation OldClipView

- (NSPoint)pointOnPixels:(NSPoint)aPoint
{
	const CGFloat	thePixels	= [[self window] backingScaleFactor],
					theScale	= ScaleOfView(self);
	const NSPoint	theOld		= [self bounds].origin,
					theCorner	= [[self documentView] frame].origin;
	NSPoint			thePlace;

	if ([self window] == nil || [self documentView] == nil)
		return aPoint;
	thePlace = [self convertPoint:NSMakePoint(theCorner.x - aPoint.x + theOld.x, theCorner.y - aPoint.y + theOld.y) toView:nil];
	return NSMakePoint(	aPoint.x - (floor(thePixels * thePlace.x + 0.5 + 1.0e-6) / thePixels - thePlace.x) / theScale,
						aPoint.y + (floor(thePixels * thePlace.y + 0.5 + 1.0e-6) / thePixels - thePlace.y) / ([self isFlipped] ? theScale : -theScale));
}

- (void)putOnPixels
{
	const NSPoint	theOld	= [self bounds].origin,
					theNew	= [self pointOnPixels:theOld];

	if (fabs(theNew.x - theOld.x) >= 1.0e-6 || fabs(theNew.y - theOld.y) >= 1.0e-6)
	{
		[self scrollToPoint:theNew];
		[[self enclosingScrollView] reflectScrolledClipView:self];
	}
}

@end

@interface OldScrollCard : CurvedSpacesScrollCard	//	places the list again each time, even where it is already
@end

@implementation OldScrollCard

- (void)placeWhatScrolls
{
	const NSRect	theFrame	= RectOnPixels(NSInsetRect([self bounds], SCROLL_CARD_MARGIN, SCROLL_CARD_MARGIN), self);

	for (NSView *theView in [NSArray arrayWithArray:[self subviews]])
		if ([theView isKindOfClass:[NSScrollView class]])
		{
			[theView setFrameOrigin:theFrame.origin];
			[theView setFrameSize:theFrame.size];
		}
}

@end

static bool PointsMatch(NSPoint a, NSPoint b)	//	but for the last digits
{
	return (fabs(a.x - b.x) < 1.0e-6 && fabs(a.y - b.y) < 1.0e-6);
}

#define NUM_OTHER_VIEWS		500
#define MANY_LAYOUTS		100		//	in a row

static NSView *ManyViews(void)	//	which let the Mac lay out a window more often before it ends the program
{
	NSView	*theViews	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 1.0, 1.0)];
	int		i;

	for (i = 0; i < NUM_OTHER_VIEWS; i++)
		[theViews addSubview:[[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 1.0, 1.0)]];
	return theViews;
}

@interface CountingWindow : NSWindow
@property (weak) CurvedSpacesTabBar	*tabs;
@property unsigned int				numLayouts;		//	how often the Mac has laid it out since the test last set this to 0
@property bool						endless;		//	it didn't come to an end by itself
@property (weak) NSView				*wantedPart;	//	In each layout this goes to its wantedPlace, as if the Mac wanted
@property NSPoint					wantedPlace;	//		it there, and the window is laid out once more after that.
@end

@implementation CountingWindow

- (void)layoutIfNeeded
{
	[self setNumLayouts:[self numLayouts] + 1];
	if ([self numLayouts] > MANY_LAYOUTS && ! [self endless])
	{
		//	before the Mac ends the test for it
		[self setEndless:true];
		[self setContentView:ManyViews()];
	}
	[super layoutIfNeeded];
	if ([self wantedPart] != nil && ! PointsMatch([[self wantedPart] frame].origin, [self wantedPlace]))
	{
		[[self wantedPart] setFrameOrigin:[self wantedPlace]];
		[[self contentView] setNeedsLayout:YES];
	}
}

@end

typedef struct
{
	const char	*itsName;
	Class		itsClipClass,
				itsCardClass,
				itsRowsClass;
	bool		itsProgramsFlag;	//	the program does it so
} LayoutWay;

static CountingWindow *WindowWithTabs(const LayoutWay *aWay, GroupedRows *someRows, NSTabView **aTabView)
{
	//	As the Settings window:  a page that scrolls on one tab, and a list in its rounded panel on the other.
	CountingWindow			*theWindow		= [[CountingWindow alloc] initWithContentRect:NSMakeRect(40.0, 70.0, 560.0, 400.0)
												styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskResizable) backing:NSBackingStoreBuffered defer:NO];
	NSView					*theContents	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 560.0, 400.0)],
							*theDocument	= [[FlippedView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 560.0, 655.0)],
							*theListPage	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 560.0, 300.0)];
	NSTabView				*theTabs		= [[NSTabView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 560.0, 300.0)];
	NSTabViewItem			*theTab;
	NSScrollView			*thePage		= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 560.0, 300.0)],
							*theScroll		= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 516.0, 228.0)];
	CurvedSpacesScrollCard	*theCard;
	CurvedSpacesTabBar		*theBar;
	int						i;

	[theWindow setReleasedWhenClosed:NO];
	for (NSScrollView *theView in @[thePage, theScroll])
		[theView setContentView:[[aWay->itsClipClass alloc] initWithFrame:[[theView contentView] frame]]];
	[theTabs setTabViewType:NSNoTabsNoBorder];

	[thePage setHasVerticalScroller:YES];
	[thePage setAutohidesScrollers:YES];
	[thePage setDrawsBackground:NO];
	for (i = 0; i < 12; i++)
		(void) Put(NamedButton(@"Reset"), theDocument, 16.0, 11.0 + 52.5*(CGFloat) i, 90.0, LOOK_PILL_HEIGHT, NSViewMaxXMargin | NSViewMaxYMargin);
	[theDocument setAutoresizingMask:NSViewWidthSizable];
	[thePage setDocumentView:theDocument];
	[thePage tile];
	SetFrameExactly(theDocument, NSMakeRect(0.0, 0.0, [thePage contentSize].width, 655.0));
	theTab = [[NSTabViewItem alloc] initWithIdentifier:@"page"];
	[theTab setLabel:@"Page"];
	[theTab setView:thePage];
	[theTabs addTabViewItem:theTab];

	theCard = [[aWay->itsCardClass alloc] initWithFrame:NSMakeRect(16.0, 16.0, 528.0, 240.0) scrollView:theScroll corner:LOOK_CARD_CORNER];
	FitColumn(ListOfRows(someRows, theScroll), 0);
	(void) Put(theCard, theListPage, 16.0, 16.0, 528.0, 240.0, NSViewWidthSizable | NSViewHeightSizable);
	(void) Put(NamedButton(@"Reset"), theListPage, 16.0, 260.0, 90.0, LOOK_PILL_HEIGHT, NSViewMaxXMargin | NSViewMinYMargin);
	theTab = [[NSTabViewItem alloc] initWithIdentifier:@"list"];
	[theTab setLabel:@"List"];
	[theTab setView:theListPage];
	[theTabs addTabViewItem:theTab];

	(void) Put(theTabs, theContents, 0.0, 56.0, 560.0, 300.0, NSViewWidthSizable | NSViewHeightSizable);
	theBar = [[CurvedSpacesTabBar alloc] initWithFrame:NSMakeRect(16.0, 360.0, 528.0, LOOK_PILL_HEIGHT) tabView:theTabs];
	(void) Put(theBar, theContents, 16.0, 360.0, 528.0, LOOK_PILL_HEIGHT, NSViewWidthSizable | NSViewMinYMargin);
	[theWindow setTabs:theBar];
	(void) Put(NamedButton(@"Reset"), theContents, 16.0, 10.0, 90.0, LOOK_PILL_HEIGHT, NSViewMaxXMargin | NSViewMaxYMargin);
	[theContents addSubview:ManyViews()];
	(void) [CurvedSpacesWindowView putView:theContents inWindow:theWindow smallestSize:NSMakeSize(560.0, 400.0)];
	[theWindow orderFront:nil];
	RunFor(0.1);
	*aTabView = theTabs;
	return theWindow;
}

static uint32_t AtRandom(uint32_t aLimit)	//	less than aLimit, and the same numbers in each run
{
	static uint32_t	theNumber	= 20270101;

	theNumber = 1664525u * theNumber + 1013904223u;
	return (theNumber >> 8) % aLimit;
}

static NSScrollView *ScrollViewOn(NSTabView *aTabView)	//	of the tab that is chosen:  the page itself, or the list in its panel
{
	NSView	*thePage	= [[aTabView selectedTabViewItem] view];

	if ([thePage isKindOfClass:[NSScrollView class]])
		return (NSScrollView *) thePage;
	for (NSView *theView in [thePage subviews])
		for (NSView *thePart in [theView subviews])
			if ([thePart isKindOfClass:[NSScrollView class]])
				return (NSScrollView *) thePart;
	return nil;
}

static void TestRest(void)
{
	//	The Mac lays out a window again after each layout in which something has changed, and ends the program if that goes on
	//	for more layouts than the window has views.  So after a few of them nothing may change any more, whatever size the
	//	window has, and wherever a page and a list in it are scrolled to.  Beside it, for comparison, three other ways, the last
	//	of them the program's own until the fourth run on GitHub's Mac, in which the Mac ended the program once.
	enum { theNumSteps = 150 };
	const LayoutWay	theWays[]	=
	{
		{"as the program does it",						[CurvedSpacesClipView class],	[CurvedSpacesScrollCard class],	[EvenRows class],		true},
		{"with headings of another height than rows",	[CurvedSpacesClipView class],	[CurvedSpacesScrollCard class],	[GroupedRows class],	false},
		{"with the answers of before",					[OldClipView class],			[OldScrollCard class],			[EvenRows class],		false},
		{"as the program did it before",				[OldClipView class],			[OldScrollCard class],			[GroupedRows class],	false}
	};
	static const CGFloat	theFactors[]	= {1.25, 1.5, 1.0};
	size_t					w,
							f;
	int						i;

	printf("how soon a layout comes to rest\n");
	for (w = 0; w < sizeof(theWays)/sizeof(theWays[0]); w++)
	{
		unsigned int	theMost			= 0,
						theNumEndless	= 0;
		NSString		*theFirst		= @"";	//	of those without an end

		for (f = 0; f < sizeof(theFactors)/sizeof(theFactors[0]); f++)
		{
			GroupedRows		*theRows	= [[theWays[w].itsRowsClass alloc] init];
			NSTabView		*theTabs	= nil;
			CountingWindow	*theWindow;

			ChooseLookFactor(theFactors[f]);
			theWindow = WindowWithTabs(&theWays[w], theRows, &theTabs);
			for (i = 0; i < theNumSteps && theNumEndless < 10; i++)
			{
				const NSSize	theSize		= NSMakeSize(840.0 + (CGFloat) AtRandom(140), 600.0 + (CGFloat) AtRandom(45));
				const NSInteger	theTab		= (NSInteger) AtRandom(2);
				NSScrollView	*theScroll;
				NSClipView		*theClip;
				NSPoint			thePlace;

				[theWindow setNumLayouts:0];
				[theWindow setContentSize:theSize];
				[theTabs selectTabViewItemAtIndex:theTab];
				[[theWindow tabs] refresh];	//	(as the program does whenever a tab is chosen)
				theScroll	= ScrollViewOn(theTabs);
				theClip		= [theScroll contentView];
				//	(to the top, to the very end, which needn't be a whole pixel, or between them)
				thePlace	= NSMakePoint(0.0, (CGFloat[4]){0.0, 1.0, 0.001*(CGFloat) AtRandom(1001), 0.001*(CGFloat) AtRandom(1001)}[AtRandom(4)]
												* fmax(0.0, NSHeight([[theScroll documentView] frame]) - NSHeight([theClip bounds])));
				[theClip scrollToPoint:thePlace];
				[theScroll reflectScrolledClipView:theClip];
				RunFor(0.02);
				theMost = MAX(theMost, [theWindow numLayouts]);
				if ([theWindow endless])
				{
					if (theNumEndless++ == 0)
						theFirst = [NSString stringWithFormat:@", first at %g percent, %@, on the tab %ld, scrolled to %.15g", 100.0*theFactors[f], NSStringFromSize(theSize), (long) theTab, thePlace.y];
					[theWindow orderOut:nil];
					theWindow = WindowWithTabs(&theWays[w], theRows, &theTabs);
				}
				else if (theWays[w].itsProgramsFlag && i % 15 == 14)
					CHECK([LayoutProblems([theWindow contentView]) count] == 0, @"%g percent, %@, tab %ld:  nothing is wrong (%@)", 100.0*theFactors[f], NSStringFromSize(theSize), (long) theTab,
						[LayoutProblems([theWindow contentView]) componentsJoinedByString:@";  "]);
			}
			[theWindow orderOut:nil];
		}
		printf("    %s:  the Mac laid out the window %u times in a row at most, and %u times without an end%s\n", theWays[w].itsName, theMost, theNumEndless, [theFirst UTF8String]);
		if (theWays[w].itsProgramsFlag)
			CHECK(theMost >= 1 && theMost <= 20, @"the Mac lays out a window a few times in a row, and no more (%u)", theMost);
	}
	ChooseLookFactor(1.0);
}

static void TestSamePlace(void)
{
	//	In each layout the Mac scrolls a list once more to the place where it is, and then lays out the window again if that has
	//	changed, be it in the last digit.  So it must stay there to the last digit.  Until the fourth run on GitHub's Mac it went
	//	to and fro by less than a trillionth of a point, for which the Mac laid out the Settings window without an end.  The
	//	answers of before show that this test would notice it.
	enum { theNumSizes = 12, theNumPlaces = 80, theNumTimes = 4 };
	const LayoutWay	theWays[]	=
	{
		{"as the program does it",		[CurvedSpacesClipView class],	[CurvedSpacesScrollCard class],	[EvenRows class],	true},
		{"with the answers of before",	[OldClipView class],			[OldScrollCard class],			[EvenRows class],	false}
	};
	static const CGFloat	theFactors[]	= {1.25, 1.5, 1.0};
	size_t					w,
							f;
	int						i,
							j,
							k;

	printf("whether a list stays where it is to the last digit\n");
	for (w = 0; w < sizeof(theWays)/sizeof(theWays[0]); w++)
	{
		unsigned int	theNumPlacesTried	= 0,
						theNumMoved			= 0;
		CGFloat			theFarthest			= 0.0;

		for (f = 0; f < sizeof(theFactors)/sizeof(theFactors[0]); f++)
		{
			GroupedRows		*theRows	= [[theWays[w].itsRowsClass alloc] init];
			NSTabView		*theTabs	= nil;
			CountingWindow	*theWindow;
			NSClipView		*theClip;

			ChooseLookFactor(theFactors[f]);
			theWindow = WindowWithTabs(&theWays[w], theRows, &theTabs);
			[theTabs selectTabViewItemAtIndex:1];
			[[theWindow tabs] refresh];
			theClip = [ScrollViewOn(theTabs) contentView];
			for (i = 0; i < theNumSizes; i++)
			{
				[theWindow setContentSize:NSMakeSize(840.0 + (CGFloat) AtRandom(140), 600.0 + (CGFloat) AtRandom(45))];
				RunFor(0.02);
				for (j = 0; j < theNumPlaces; j++)
				{
					const CGFloat	theLength	= fmax(0.0, NSHeight([[theClip documentView] frame]) - NSHeight([theClip bounds]));
					NSPoint			thePlace;
					bool			theMovedFlag	= false;

					[theClip scrollToPoint:NSMakePoint(0.0, 0.001*(CGFloat) AtRandom(1001) * theLength)];
					thePlace = [theClip bounds].origin;
					for (k = 0; k < theNumTimes; k++)
					{
						[theClip scrollToPoint:[theClip constrainBoundsRect:[theClip bounds]].origin];
						if ( ! NSEqualPoints([theClip bounds].origin, thePlace))
							theMovedFlag = true;
						theFarthest = fmax(theFarthest, fabs([theClip bounds].origin.y - thePlace.y));
					}
					theNumPlacesTried++;
					theNumMoved += (theMovedFlag ? 1 : 0);
				}
			}
			[theWindow orderOut:nil];
		}
		printf("    %s:  from %u of %u places the list moved, by %g points at most\n", theWays[w].itsName, theNumMoved, theNumPlacesTried, (double) theFarthest);
		if (theWays[w].itsProgramsFlag)
			CHECK(theNumMoved == 0, @"the list stays where it is, to the last digit (it moved from %u of %u places, by %g points at most)", theNumMoved, theNumPlacesTried, theFarthest);
		else
			CHECK(theNumMoved > 0, @"with the answers of before it doesn't, which this test notices");
	}
	ChooseLookFactor(1.0);
}

static void TestGivingIn(void)
{
	//	If the Mac should ever want a part of a window where the program doesn't, the two would move it to and fro.  The program
	//	then has to give in before the Mac ends it.  It tries again when the run loop has gone round and then after longer and
	//	longer pauses, the first of a second, so it puts the part right when the Mac lets it.  But it may not give in for what
	//	it does itself, however often before the Mac's next layout, nor because a window takes many sizes at once.
	const LayoutWay		theWay			= {"as the program does it", [CurvedSpacesClipView class], [CurvedSpacesScrollCard class], [EvenRows class], true};
	GroupedRows			*theRows		= [[EvenRows alloc] init];
	NSTabView			*theTabs		= nil;
	CountingWindow		*theWindow;
	NSView				*thePart		= nil;
	id					theObserver;
	unsigned int		theOldNumber	= NumTimesGivenIn(),
						theNumOff		= 0;
	double				theStart;
	int					i;

	printf("when the Mac and the program want a part of a window in two places\n");
	printf("    so far the Mac has moved one part in %u layouts in a row at most, and the program has given in %u times\n", MostMovesInARow(), theOldNumber);
	ChooseLookFactor(1.25);
	theWindow = WindowWithTabs(&theWay, theRows, &theTabs);
	for (NSView *theView in [[theTabs superview] subviews])
		if ([theView isKindOfClass:[CurvedSpacesButton class]])
			thePart = theView;
	CHECK(thePart != nil && LiesOnPixels(thePart), @"at first the button below the tabs stands on whole pixels");
	if (thePart == nil)
		return;

	//	the program itself, many times before the Mac's next layout
	for (i = 0; i < 50; i++)
	{
		[thePart setFrameOrigin:NSMakePoint(16.0 + 0.3*(CGFloat) (i % 3), 10.0 + 0.3*(CGFloat) (i % 2))];
		if ( ! LiesOnPixels(thePart))
			theNumOff++;
	}
	CHECK(theNumOff == 0, @"wherever the program puts the button, 50 times in a row, it stands on whole pixels (%u times it didn't)", theNumOff);

	//	many sizes of the window, and the Mac's layouts of each, before the run loop goes round
	for (theNumOff = 0, i = 0; i < 50; i++)
	{
		[theWindow setNumLayouts:0];
		[theTabs selectTabViewItemAtIndex:(i / 10) % 2];
		[[theWindow tabs] refresh];
		[theWindow setContentSize:NSMakeSize(560.0 + (CGFloat) ((37*i) % 101), 400.0 + (CGFloat) ((23*i) % 53))];
		[theWindow layoutIfNeeded];
		if ([LayoutProblems([theWindow contentView]) count] > 0)
			theNumOff++;
	}
	CHECK(theNumOff == 0, @"in each of 50 sizes of the window in a row everything is in its place (in %u of them it isn't)", theNumOff);
	CHECK(NumTimesGivenIn() == theOldNumber, @"and for that the program doesn't give in (%u times)", NumTimesGivenIn() - theOldNumber);
	RunFor(0.1);
	theOldNumber = NumTimesGivenIn();

	theObserver = [[NSNotificationCenter defaultCenter] addObserverForName:NSViewFrameDidChangeNotification object:thePart queue:nil usingBlock:^(NSNotification *aNotification)
	{
		[[[(NSView *) [aNotification object] window] contentView] setNeedsLayout:YES];
	}];
	[theWindow setNumLayouts:0];
	[theWindow setWantedPlace:NSMakePoint(NSMinX([thePart frame]) + 0.3, NSMinY([thePart frame]))];
	[theWindow setWantedPart:thePart];
	[[theWindow contentView] setNeedsLayout:YES];
	theStart = Now();
	RunFor(0.5);
	printf("    the Mac laid out the window %u times, and the program gave in %u times\n", [theWindow numLayouts], NumTimesGivenIn() - theOldNumber);
	CHECK( ! [theWindow endless] && [theWindow numLayouts] > 2*MAX_MOVES_IN_A_ROW && [theWindow numLayouts] < 50, @"the layouts come to an end, after some time (%u)", [theWindow numLayouts]);
	CHECK(NumTimesGivenIn() == theOldNumber + 2 || (NumTimesGivenIn() == theOldNumber + 3 && Now() > theStart + 0.95),
		@"the program gives in, and once more after another try (%u times)", NumTimesGivenIn() - theOldNumber);
	CHECK(PointsMatch([thePart frame].origin, [theWindow wantedPlace]), @"the button stays where the Mac wants it");

	[theWindow setWantedPart:nil];
	[[NSNotificationCenter defaultCenter] removeObserver:theObserver];
	theOldNumber	= NumTimesGivenIn();
	theStart		= Now();
	while ( ! LiesOnPixels(thePart) && Now() < theStart + 3.5)
		RunFor(0.1);
	printf("    %.1f seconds after the Mac has let it go the button is in its place\n", Now() - theStart);
	CHECK(LiesOnPixels(thePart), @"once the Mac lets it, it stands on whole pixels again, and the window needs no other size for that");
	RunFor(0.3);
	CHECK(NumTimesGivenIn() == theOldNumber, @"and the program has nothing to give in to (%u times)", NumTimesGivenIn() - theOldNumber);
	[theWindow orderOut:nil];
	ChooseLookFactor(1.0);
}

static void TestWindows(void)
{
	static NSString * const	kName		= @"Test 33";
	static const CGFloat	theFactors[]	= {1.5, 1.0, 1.25, 1.5, 1.25};
	const NSRect			theRoom		= [[NSScreen mainScreen] visibleFrame];
	NSWindow				*theWindow,
							*theNext;
	NSView					*theContents	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 400.0, 280.0)],
							*thePage		= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 10.0, 10.0)],
							*theBar			= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 480.0, 56.0)],
							*theView;
	CurvedSpacesWindowView	*theWindowView;
	NSScrollView			*theScrolling	= [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 10.0, 10.0)];
	CurvedSpacesScrollCard	*theCard		= [[CurvedSpacesScrollCard alloc] initWithFrame:NSMakeRect(23.0, 31.0, 187.0, 113.0) scrollView:theScrolling corner:16.0];
	NSRect					theFrame;
	NSSize					theSize;
	CGFloat					theTitle,
							theHeight;
	unsigned int			i;

	printf("the windows, on a screen with room for %s\n", [NSStringFromRect(theRoom) UTF8String]);
	[NSWindow removeFrameUsingName:[kName stringByAppendingString:@" in the round look"]];

	//	The contents keep their own measures, and the window is as much larger as the size chosen.  What scrolls lies
	//	on the screen's own pixels in each size, as the Mac draws it in a picture of its own.
	[theContents addSubview:theCard];
	ChooseLookFactor(1.25);
	theWindow		= EmptyWindow(100.0, 100.0);
	theWindowView	= [CurvedSpacesWindowView putView:theContents inWindow:theWindow smallestSize:NSMakeSize(360.0, 200.0)];
	PutWhereItWas(theWindow, kName);
	[theWindow orderFront:nil];
	RunFor(0.1);
	theTitle = NSHeight([theWindow frame]) - NSHeight([[theWindow contentView] frame]);
	CHECK([theWindow contentView] == theWindowView && SizesMatch([theWindowView frame].size, NSMakeSize(500.0, 350.0)) && SizesMatch([theContents frame].size, NSMakeSize(400.0, 280.0)),
		@"at 125 percent the window is 500 by 350 (%@, its contents %@)", NSStringFromSize([theWindowView frame].size), NSStringFromSize([theContents frame].size));
	CHECK(SizesMatch([theWindow contentMinSize], NSMakeSize(450.0, 250.0)), @"and can be made no smaller than 450 by 250 (%@)", NSStringFromSize([theWindow contentMinSize]));
	CHECK(fabs(NSMidX([theWindow frame]) - NSMidX(theRoom)) < 2.0, @"the first time it opens in the middle of the screen (%@)", NSStringFromRect([theWindow frame]));
	for (i = 0; i < sizeof(theFactors)/sizeof(theFactors[0]); i++)
	{
		theFrame = [theWindow frame];
		ChooseLookFactor(theFactors[i]);
		CHECK([theWindowView factor] == theFactors[i] && SizesMatch([theWindowView frame].size, NSMakeSize(400.0*theFactors[i], 280.0*theFactors[i]))
		   && SizesMatch([theContents frame].size, NSMakeSize(400.0, 280.0)) && SizesMatch([theWindow contentMinSize], NSMakeSize(360.0*theFactors[i], 200.0*theFactors[i])),
			@"with %g percent chosen it's %@, its contents %@, at least %@", 100.0*theFactors[i], NSStringFromSize([theWindowView frame].size), NSStringFromSize([theContents frame].size),
			NSStringFromSize([theWindow contentMinSize]));
		CHECK(NSMinX([theWindow frame]) == NSMinX(theFrame) && fabs(NSMaxY([theWindow frame]) - NSMaxY(theFrame)) < 1.01 && NSContainsRect(theRoom, [theWindow frame]),
			@"its top left corner stays, on the screen (%@, was %@)", NSStringFromRect([theWindow frame]), NSStringFromRect(theFrame));
		CHECK(LiesOnPixels(theScrolling) && NSContainsRect([theCard bounds], [theScrolling frame]) && NSWidth([theScrolling frame]) > NSWidth([theCard bounds]) - 20.0
		   && LiesOnPixels(theCard) && NSEqualRects(OwnFrame(theCard), NSMakeRect(23.0, 31.0, 187.0, 113.0)),
			@"and what scrolls in it lies on the screen's pixels (%@, at %@ of the window)", NSStringFromRect([theScrolling frame]),
			NSStringFromRect([theScrolling convertRect:[theScrolling bounds] toView:nil]));
	}

	//	Made larger by hand, it shows more, and keeps showing as much in another size.
	[theWindow setContentSize:NSMakeSize(600.0, 400.0)];
	CHECK(SizesMatch([theContents frame].size, NSMakeSize(480.0, 320.0)), @"made larger, it has room for more (%@)", NSStringFromSize([theContents frame].size));
	ChooseLookFactor(1.0);
	CHECK(SizesMatch([theWindowView frame].size, NSMakeSize(480.0, 320.0)) && SizesMatch([theContents frame].size, NSMakeSize(480.0, 320.0)), @"at 100 percent it shows as much (%@)",
		NSStringFromSize([theWindowView frame].size));

	//	Closed, and opened again:  where it was, as large as it was.
	[theWindow setFrameOrigin:NSMakePoint(NSMinX(theRoom) + 77.0, NSMinY(theRoom) + 33.0)];
	theFrame = [theWindow frame];
	[theWindow saveFrameUsingName:[theWindow frameAutosaveName]];
	[theWindow close];
	[theWindow setFrameAutosaveName:@""];
	theNext	= EmptyWindow(100.0, 100.0);
	theView	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 400.0, 280.0)];
	(void) [CurvedSpacesWindowView putView:theView inWindow:theNext smallestSize:NSMakeSize(360.0, 200.0)];
	PutWhereItWas(theNext, kName);
	CHECK(NSEqualRects([theNext frame], theFrame), @"it opens again where it was (%@, was %@)", NSStringFromRect([theNext frame]), NSStringFromRect(theFrame));
	[theNext close];
	[theNext setFrameAutosaveName:@""];

	//	Opened again with a larger size chosen meanwhile, and with contents that need more room than it had
	ChooseLookFactor(1.25);
	theNext	= EmptyWindow(100.0, 100.0);
	theView	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 440.0, 340.0)];
	(void) [CurvedSpacesWindowView putView:theView inWindow:theNext smallestSize:NSMakeSize(440.0, 340.0)];
	PutWhereItWas(theNext, kName);
	CHECK(NSWidth([theNext frame]) >= 549.0 && NSHeight([theNext frame]) >= 424.0 + theTitle && NSContainsRect(theRoom, [theNext frame]) && SizesMatch([theView frame].size, NSMakeSize(440.0, 340.0)),
		@"it has the room that it needs now (%@, its contents %@)", NSStringFromRect([theNext frame]), NSStringFromSize([theView frame].size));
	[theNext close];
	[theNext setFrameAutosaveName:@""];
	[NSWindow removeFrameUsingName:[kName stringByAppendingString:@" in the round look"]];

	//	On a screen too low for the size chosen, the largest below it that fits
	theHeight = floor((NSHeight(theRoom) - theTitle) / 1.3);
	for (i = 0; i < 3; i++)
	{
		const CGFloat	theWant	= (i == 2 ? 1.25 : gLookSizes[i].itsFactor);

		ChooseLookFactor(gLookSizes[i].itsFactor);
		theNext			= EmptyWindow(100.0, 100.0);
		theWindowView	= [CurvedSpacesWindowView putView:[[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 300.0, theHeight)] inWindow:theNext smallestSize:NSMakeSize(300.0, theHeight)];
		CHECK([theWindowView factor] == theWant, @"a window %g points tall shows at %g percent where %g are chosen (%g)", theHeight, 100.0*theWant, 100.0*gLookSizes[i].itsFactor,
			100.0*[theWindowView factor]);
		[theNext close];
	}

	//	With less room than it needs in the largest size, it shows less there, and as much as before in a smaller one, unless the
	//	user has changed its size meanwhile.
	ChooseLookFactor(1.25);
	theNext			= EmptyWindow(100.0, 100.0);
	theWindowView	= [CurvedSpacesWindowView putView:[[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 300.0, theHeight)] inWindow:theNext smallestSize:NSMakeSize(300.0, 150.0)];
	theSize			= [theNext frame].size;
	for (i = 0; i < 3; i++)
	{
		ChooseLookFactor(1.5);
		CHECK([theWindowView factor] == 1.5 && NSHeight([theWindowView bounds]) < theHeight - 10.0 && NSHeight([theNext frame]) <= NSHeight(theRoom),
			@"on a screen too low for its %g points at 150 percent, it shows %g of them", theHeight, NSHeight([theWindowView bounds]));
		if (i == 2)
			[theNext setContentSize:NSMakeSize(540.0, 300.0)];
		ChooseLookFactor(1.25);
		CHECK(SizesMatch([theNext frame].size, (i == 2 ? NSMakeSize(450.0, 250.0 + theTitle) : theSize)), @"at 125 percent it's %@ again (%@)", (i == 2 ? @"as the user left it" : @"as it was"),
			NSStringFromSize([theNext frame].size));
	}
	[theNext close];

	//	A page in its own size, with a bar of controls below it in the size chosen
	ChooseLookFactor(1.0);
	theNext = EmptyWindow(700.0, 420.0);
	(void) [CurvedSpacesBarView putView:thePage withBar:theBar inWindow:theNext smallestViewSize:NSMakeSize(500.0, 240.0) smallestBarWidth:480.0];
	[theNext orderFront:nil];
	for (i = 0; i < 3; i++)
	{
		ChooseLookFactor(gLookSizes[i].itsFactor);
		theSize = [[theNext contentView] frame].size;
		CHECK(fabs(NSHeight([thePage frame]) + gLookSizes[i].itsFactor * 56.0 - theSize.height) < 1.01 && NSWidth([thePage frame]) == theSize.width && NSMinY([thePage frame]) > 0.0
		   && NSMaxY([thePage frame]) == theSize.height, @"at %g percent the page has the room above its bar (%@ in %@)", 100.0*gLookSizes[i].itsFactor, NSStringFromRect([thePage frame]), NSStringFromSize(theSize));
		CHECK(fabs(NSHeight([theBar frame]) - 56.0) < 1.01 && fabs(NSWidth([theBar frame]) * gLookSizes[i].itsFactor - theSize.width) < 1.01 && fabs(ScaleOfView(theBar) - gLookSizes[i].itsFactor) < 0.01,
			@"and the bar its own measures (%@, %g times as large)", NSStringFromRect([theBar frame]), ScaleOfView(theBar));
		CHECK(SizesMatch([theNext contentMinSize], NSMakeSize(fmax(500.0, 480.0*gLookSizes[i].itsFactor), 240.0 + 56.0*gLookSizes[i].itsFactor)), @"the window can't be made smaller than they need (%@)",
			NSStringFromSize([theNext contentMinSize]));
	}
	ChooseLookFactor(1.0);
	CHECK(SizesMatch([[theNext contentView] frame].size, NSMakeSize(700.0, 420.0)), @"at 100 percent the window has its own size again, which the larger bar had changed (%@)",
		NSStringFromSize([[theNext contentView] frame].size));
	[theNext close];

	//	What is shown in a popover:  larger where the screen has the room, and scrolling where it has none
	ChooseLookFactor(1.5);
	theView = ViewInLookSize([[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 400.0, 300.0)], NSMakeSize(1000.0, 800.0));
	CHECK(SizesMatch([theView frame].size, NSMakeSize(600.0, 450.0)) && [theView isKindOfClass:[CurvedSpacesScaledView class]], @"with room for it, a popover shows in the size chosen (%@)",
		NSStringFromSize([theView frame].size));
	theView = ViewInLookSize([[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 400.0, 300.0)], NSMakeSize(1000.0, 400.0));
	CHECK(SizesMatch([theView frame].size, NSMakeSize(500.0, 375.0)), @"with less room, in the next smaller one (%@)", NSStringFromSize([theView frame].size));
	theView = ViewInLookSize([[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 400.0, 300.0)], NSMakeSize(1000.0, 200.0));
	CHECK([theView isKindOfClass:[NSScrollView class]] && NSHeight([theView frame]) <= 200.0 && NSWidth([theView frame]) >= 400.0
	   && SizesMatch([[(NSScrollView *) theView documentView] frame].size, NSMakeSize(400.0, 300.0)), @"and with none it scrolls (%@)", NSStringFromSize([theView frame].size));
	CHECK([theView isKindOfClass:[NSScrollView class]] && fabs(NSMaxY([[(NSScrollView *) theView contentView] bounds]) - 300.0) < 1.0, @"its top first");
	ChooseLookFactor(1.25);
}

static void CheckClearPlace(NSWindow *aWindow, NSArray<NSPanel *> *somePanels, NSString *aWhere)
{
	//	The program looks only at the places where an edge meets an edge.  Here the window goes across the screen a point at a
	//	time, and the columns of points are counted that lie under a panel, or less than 8 points beside one.
	const NSRect	theRoom		= [[NSScreen mainScreen] visibleFrame],
					theFrame	= [aWindow frame];
	const int		theRoomSize	= (int) NSWidth(theRoom),
					theSize		= (int) NSWidth(theFrame),
					thePlace	= (int) (NSMinX(theFrame) - NSMinX(theRoom));
	unsigned int	*theSums	= calloc((size_t) theRoomSize + 1, sizeof(unsigned int)),
					theNumber,
					theLeast	= UINT_MAX;
	CGFloat			theDistance,
					theNearest	= INFINITY;
	int				i;

	for (i = 0; i < theRoomSize; i++)
	{
		theSums[i + 1] = theSums[i];
		for (NSPanel *thePanel in somePanels)
		{
			const NSRect	thePart	= [thePanel frame];

			if (NSMinX(theRoom) + i + 1.0 > NSMinX(thePart) - 8.0 && NSMinX(theRoom) + i < NSMaxX(thePart) + 8.0
			 && NSMaxY(theFrame) > NSMinY(thePart) && NSMinY(theFrame) < NSMaxY(thePart))
			{
				theSums[i + 1]++;
				break;
			}
		}
	}
	for (i = 0; i + theSize <= theRoomSize; i++)
	{
		theNumber	= theSums[i + theSize] - theSums[i];
		theDistance	= fabs(i + 0.5 * theSize - 0.5 * theRoomSize);
		if (theNumber < theLeast || (theNumber == theLeast && theDistance < theNearest))
		{
			theLeast	= theNumber;
			theNearest	= theDistance;
		}
	}
	CHECK(thePlace >= 0 && thePlace + theSize <= theRoomSize, @"%@:  the window opens on the screen (%@)", aWhere, NSStringFromRect(theFrame));
	if (thePlace >= 0 && thePlace + theSize <= theRoomSize)
	{
		theNumber	= theSums[thePlace + theSize] - theSums[thePlace];
		theDistance	= fabs(thePlace + 0.5 * theSize - 0.5 * theRoomSize);
		CHECK(theNumber == theLeast, @"%@:  the panels cover as little of it as can be (%u points, and %u at least;  %@)", aWhere, theNumber, theLeast, NSStringFromRect(theFrame));
		CHECK(theDistance < theNearest + 1.01, @"%@:  and it's as near to the middle as it can be then (%g points from it, not %g)", aWhere, theDistance, theNearest);
	}
	free(theSums);
}

static void TestFirstPlaces(void)
{
	//	The Deep Tiling panel, the maps and the Help window float over the program's other windows.  Where one of those opens
	//	for the first time, they cover as little of it as can be.
	static NSString * const		kName		= @"Test 33, beside a panel";
	const NSRect				theRoom		= [[NSScreen mainScreen] visibleFrame];
	NSMutableArray<NSPanel *>	*thePanels	= [NSMutableArray array];
	NSPanel						*thePanel;
	NSWindow					*theWindow	= EmptyWindow(300.0, 200.0),
								*theNext;
	NSRect						theFrame;
	unsigned int				theNumPanels,
								theNumMoved	= 0,
								i;

	for (theNumPanels = 0; theNumPanels <= 3; theNumPanels++)
	{
		if (theNumPanels > 0)
		{
			thePanel = [[NSPanel alloc] initWithContentRect:NSMakeRect(NSMinX(theRoom), NSMinY(theRoom), 100.0, 100.0)
							styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskUtilityWindow) backing:NSBackingStoreBuffered defer:NO];
			[thePanel setFloatingPanel:YES];
			[thePanel setHidesOnDeactivate:NO];
			[thePanel setReleasedWhenClosed:NO];
			[thePanel orderFront:nil];
			[thePanels addObject:thePanel];
			RunFor(0.1);
		}
		for (i = 0; i < 25; i++)
		{
			for (NSPanel *theOne in thePanels)
			{
				const CGFloat	theWidth	= 60.0 + AtRandom(440),
								theHeight	= 60.0 + AtRandom(440);

				[theOne setFrame:NSMakeRect(NSMinX(theRoom) + AtRandom((uint32_t) (NSWidth(theRoom) - theWidth)), NSMinY(theRoom) + AtRandom((uint32_t) (NSHeight(theRoom) - theHeight)),
					theWidth, theHeight) display:NO];
			}
			[theWindow setContentSize:NSMakeSize(150.0 + AtRandom(700), 80.0 + AtRandom(300))];
			PutInTheClear(theWindow);
			CheckClearPlace(theWindow, thePanels, [NSString stringWithFormat:@"with %u panels, case %u", theNumPanels, i]);
			if (fabs(NSMidX([theWindow frame]) - NSMidX(theRoom)) > 1.01)
				theNumMoved++;
		}
		CHECK(theNumPanels > 0 || theNumMoved == 0, @"without a panel each window opens in the middle (%u don't)", theNumMoved);
	}
	printf("the first places of windows, on a screen %g points wide:  in %u of %u cases beside the middle\n", NSWidth(theRoom), theNumMoved, 4*25);
	CHECK(theNumMoved >= 25, @"%u windows have made way for a panel", theNumMoved);

	//	One panel at the right edge, as the Deep Tiling panel stands:  a window for which there is room opens beside it, 8 points
	//	from it.  One that floats itself stays in the middle, and a panel that doesn't show takes no room.
	thePanel = [thePanels firstObject];
	for (NSPanel *theOne in thePanels)
		if (theOne != thePanel)
			[theOne orderOut:nil];
	[thePanel setFrame:NSMakeRect(NSMaxX(theRoom) - floor(0.3 * NSWidth(theRoom)), NSMinY(theRoom), floor(0.3 * NSWidth(theRoom)), NSHeight(theRoom) - 20.0) display:NO];
	RunFor(0.1);
	[theWindow setContentSize:NSMakeSize(floor(0.6 * NSWidth(theRoom)), 300.0)];
	PutInTheClear(theWindow);
	CHECK(fabs(NSMaxX([theWindow frame]) - NSMinX([thePanel frame]) + 8.0) < 0.01, @"a window that has room beside the panel opens 8 points from it (%@, the panel %@)",
		NSStringFromRect([theWindow frame]), NSStringFromRect([thePanel frame]));
	[theWindow setLevel:NSFloatingWindowLevel];
	PutInTheClear(theWindow);
	CHECK(fabs(NSMidX([theWindow frame]) - NSMidX(theRoom)) < 1.01, @"one that floats itself opens in the middle (%@)", NSStringFromRect([theWindow frame]));
	[theWindow setLevel:NSNormalWindowLevel];
	[thePanel orderOut:nil];
	PutInTheClear(theWindow);
	CHECK(fabs(NSMidX([theWindow frame]) - NSMidX(theRoom)) < 1.01, @"without a panel that shows, in the middle (%@)", NSStringFromRect([theWindow frame]));

	//	That holds only for the first time.  Afterwards it opens where it was, under the panel too.
	[thePanel orderFront:nil];
	RunFor(0.1);
	[NSWindow removeFrameUsingName:[kName stringByAppendingString:@" in the round look"]];
	PutWhereItWas(theWindow, kName);
	CHECK(fabs(NSMaxX([theWindow frame]) - NSMinX([thePanel frame]) + 8.0) < 0.01, @"a window opens there for the first time (%@)", NSStringFromRect([theWindow frame]));
	[theWindow setFrameOrigin:NSMakePoint(NSMaxX(theRoom) - NSWidth([theWindow frame]) - 11.0, NSMinY(theRoom) + 44.0)];
	theFrame = [theWindow frame];
	[theWindow saveFrameUsingName:[theWindow frameAutosaveName]];
	[theWindow setFrameAutosaveName:@""];
	theNext = EmptyWindow(300.0, 200.0);
	PutWhereItWas(theNext, kName);
	CHECK(NSEqualRects([theNext frame], theFrame), @"and the next time where it was, also if the panel covers it there (%@, was %@)", NSStringFromRect([theNext frame]), NSStringFromRect(theFrame));
	[theNext setFrameAutosaveName:@""];
	[NSWindow removeFrameUsingName:[kName stringByAppendingString:@" in the round look"]];
	[theNext close];
	[theWindow close];
	for (NSPanel *theOne in thePanels)
		[theOne close];
}


#pragma mark -
#pragma mark two fingers on a trackpad

typedef struct
{
	const char	*itsName,
				*itsSteps;		//	for the tool trackpad.m, beside this file
	double		itsSum;			//	how far the fingers move in all, in points of the screen
	bool		itsEndFlag,		//	does it start at the end, and not at the top?
				itsEdgeFlag,	//	does it go beyond that?
				itsFlickFlag;	//	do the contents run on, once the fingers have lifted?
} Gesture;

typedef struct	//	how the contents have moved, in their own points
{
	double			itsStart,
					itsLeast,
					itsMost,
					itsLast;
	unsigned int	itsNumMoves,
					itsNumTurns,		//	moves back, against the one before, but for those from beyond an end, from where they spring back
					itsNumBetween;		//	places that lie between two pixels
} Ride;

static Ride		gRide;
static double	gLastMove		= 0.0,	//	when they moved last
				gLastChange		= 0.0;	//	and how far
static CGFloat	gPixelsOfPoint	= 1.0;

static int MoveFingers(NSView *aView, const char *someSteps)	//	in the middle of aView, and gives the tool's number
{
	const NSPoint	theMiddle	= [[aView window] convertPointToScreen:[aView convertPoint:NSMakePoint(NSMidX([aView bounds]), NSMidY([aView bounds])) toView:nil]];

	(void) CGWarpMouseCursorPosition(CGPointMake(round(theMiddle.x), round(NSMaxY([[[NSScreen screens] firstObject] frame]) - theMiddle.y)));
	RunFor(0.1);
	return AskTool(@"fingers.scroll", @(someSteps), @"fingers.done");
}

static double EdgeOf(NSClipView *aClip, bool anEndFlag)	//	where the contents rest at the top or at the end, as the Mac asks for it
{
	NSRect	theBounds	= [aClip bounds];

	theBounds.origin.y = (anEndFlag ? 1.0e6 : -1.0e6);
	return [aClip constrainBoundsRect:theBounds].origin.y;
}

//	Has the fingers make a gesture on what a scroll view scrolls, and waits until that has come to rest, for six seconds at most.
static int MakeGesture(NSScrollView *aScroll, const Gesture *aGesture, Ride *aRide)
{
	NSClipView		*theClip	= [aScroll contentView];
	CountingWindow	*theWindow	= (CountingWindow *) [aScroll window];
	const double	theTop		= EdgeOf(theClip, false),
					theEnd		= EdgeOf(theClip, true);
	double			theLimit;
	NSTimer			*theTimer;
	id				theObserver;
	int				theStatus;

	gPixelsOfPoint = [[theClip window] backingScaleFactor] * NSHeight([theClip convertRect:NSMakeRect(0.0, 0.0, 1.0, 1.0) toView:nil]);
	[theClip scrollToPoint:NSMakePoint(0.0, EdgeOf(theClip, aGesture->itsEndFlag))];
	[aScroll reflectScrolledClipView:theClip];
	RunFor(0.1);
	gRide			= (Ride) {0};
	gRide.itsStart	= gRide.itsLeast = gRide.itsMost = gRide.itsLast = [theClip bounds].origin.y;
	gLastChange		= 0.0;
	gLastMove		= Now();
	[theClip setPostsBoundsChangedNotifications:YES];
	theObserver = [[NSNotificationCenter defaultCenter] addObserverForName:NSViewBoundsDidChangeNotification object:theClip queue:nil usingBlock:^(NSNotification *aNotification)
	{
		const double	thePlace	= [(NSView *) [aNotification object] bounds].origin.y,
						theChange	= thePlace - gRide.itsLast,
						thePixels	= gPixelsOfPoint * thePlace;

		if (fabs(thePixels - round(thePixels)) > 0.001)
			gRide.itsNumBetween++;
		if (theChange * gLastChange < 0.0 && gRide.itsLast > theTop - 0.001 && gRide.itsLast < theEnd + 0.001)
			gRide.itsNumTurns++;
		if (theChange != 0.0)
		{
			gLastChange	= theChange;
			gLastMove	= Now();
			gRide.itsNumMoves++;
		}
		gRide.itsLast	= thePlace;
		gRide.itsLeast	= fmin(gRide.itsLeast, thePlace);
		gRide.itsMost	= fmax(gRide.itsMost, thePlace);
	}];
	//	The window takes a hundred layouts in a row for an endless row, and a gesture can need that many in all.  So the count
	//	begins anew in each pass of the run loop.
	theTimer = [NSTimer timerWithTimeInterval:0.01 repeats:YES block:^(NSTimer *aTimer)
	{
		(void) aTimer;
		[theWindow setNumLayouts:0];
	}];
	[[NSRunLoop mainRunLoop] addTimer:theTimer forMode:NSRunLoopCommonModes];
	theStatus	= MoveFingers(aScroll, aGesture->itsSteps);
	gLastMove	= fmax(gLastMove, Now());
	theLimit	= Now() + 6.0;
	do
		RunFor(0.05);
	while (Now() < theLimit && Now() < gLastMove + 0.5);
	[theTimer invalidate];
	[[NSNotificationCenter defaultCenter] removeObserver:theObserver];
	*aRide = gRide;
	return theStatus;
}

static void TestFingers(void)
{
	//	With two fingers on a trackpad, or one on a Magic Mouse, the contents follow the fingers, run on once they have lifted,
	//	and give way a little at the top and at the end, from where they spring back.  Meanwhile the Mac asks the clip view again
	//	and again how far it may scroll.  The program's answers are on whole pixels, which the Mac could take for an edge.  (An
	//	experiment compared them on January 1, 2027, with what happens in the Mac's own clip view:  it's the same there, but
	//	that the contents stand between the pixels in the larger sizes.)
	static const Gesture	theGestures[]	=
	{
		{"slowly towards the end",			"3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3",	60.0,	false,	false,	false},
		{"a flick towards the end",			"4 10 20 30 30 30",	124.0,	false,	false,	true},
		{"three short ones at once",		"8 16 16, 8 16 16, 8 16 16",	120.0,	false,	false,	false},
		{"beyond the top",					"-3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3 -3",	-60.0,	false,	true,	false},
		{"a flick back from the end",		"-4 -10 -20 -30 -30 -30",	-124.0,	true,	false,	true},
		{"beyond the end",					"3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3 3",	60.0,	true,	true,	false}
	};
	static const CGFloat	theFactors[]	= {1.25, 1.0};
	const LayoutWay			theWay			= {"as the program does it", [CurvedSpacesClipView class], [CurvedSpacesScrollCard class], [EvenRows class], true};
	const unsigned int		theOldNumber	= NumTimesGivenIn();
	size_t					f,
							g;
	NSInteger				t;

	printf("two fingers on a trackpad\n");
	if (gFingers == nil)
	{
		printf("    note:  without --fingers <folder> this part makes no checks\n");
		return;
	}
	for (f = 0; f < sizeof(theFactors)/sizeof(theFactors[0]); f++)
	for (t = 0; t < 2; t++)
	{
		EvenRows		*theRows	= [[EvenRows alloc] init];
		NSTabView		*theTabs	= nil;
		CountingWindow	*theWindow;
		NSScrollView	*theScroll;

		ChooseLookFactor(theFactors[f]);
		theWindow = WindowWithTabs(&theWay, theRows, &theTabs);
		[theTabs selectTabViewItemAtIndex:t];
		[[theWindow tabs] refresh];
		theScroll = ScrollViewOn(theTabs);
		RunFor(0.3);
		for (g = 0; g < sizeof(theGestures)/sizeof(theGestures[0]); g++)
		{
			const Gesture	*theGesture	= &theGestures[g];
			NSString		*theWhere	= [NSString stringWithFormat:@"%g percent, %s, %s", 100.0*theFactors[f], (t == 0 ? "a page" : "a list"), theGesture->itsName];
			const double	theTop		= EdgeOf([theScroll contentView], false),
							theEnd		= EdgeOf([theScroll contentView], true),
							theSum		= theGesture->itsSum / theFactors[f];	//	in the contents' own points
			double			theStretch;
			NSArray			*theProblems;
			Ride			theRide;
			int				theStatus	= MakeGesture(theScroll, theGesture, &theRide);

			if (theStatus == 3)
			{
				printf("    note:  this Mac doesn't let a tool scroll as fingers on a trackpad do\n");
				[theWindow orderOut:nil];
				ChooseLookFactor(1.0);
				return;
			}
			CHECK(theStatus == 0, @"%@:  the tool that moves the fingers answers (%d)", theWhere, theStatus);
			CHECK(theRide.itsNumMoves > 0, @"%@:  the contents move", theWhere);
			CHECK( ! [theWindow endless], @"%@:  the Mac comes to an end with laying out the window", theWhere);
			if (theRide.itsNumMoves == 0 || [theWindow endless])	//	(that window has lost its contents)
				break;
			theStretch	= fmax(theTop - theRide.itsLeast, theRide.itsMost - theEnd);
			theProblems	= LayoutProblems([theWindow contentView]);
			printf("    %s:  from %.2f to %.2f, between %.2f and %.2f, in %u moves\n", [theWhere UTF8String], theRide.itsStart, theRide.itsLast, theRide.itsLeast, theRide.itsMost,
				theRide.itsNumMoves);
			if (theGesture->itsEdgeFlag)
			{
				CHECK(theStretch >= 0.99/gPixelsOfPoint && theStretch <= 40.0, @"%@:  they give way a little (by %.3f points)", theWhere, theStretch);
				CHECK(fabs(theRide.itsLast - theRide.itsStart) < 0.001, @"%@:  and spring back to where they were (to %.4f, not %.4f)", theWhere, theRide.itsLast, theRide.itsStart);
			}
			else
			{
				CHECK((theRide.itsLast - theRide.itsStart) / theSum >= (theGesture->itsFlickFlag ? 1.1 : 0.98), @"%@:  they follow the fingers%s (by %.2f points for %.2f)", theWhere,
					(theGesture->itsFlickFlag ? ", and run on once those have lifted" : ""), theRide.itsLast - theRide.itsStart, theSum);
				//	(A flick runs on farther on a Mac that stalls for a moment, and may come to the end of the page.  There it springs back.)
				CHECK(theRide.itsNumTurns == 0, @"%@:  they never jump back (%u times)", theWhere, theRide.itsNumTurns);
				CHECK(theRide.itsLast > theTop - 0.001 && theRide.itsLast < theEnd + 0.001, @"%@:  nor do they stay beyond an end (at %.2f, between %.2f and %.2f)", theWhere, theRide.itsLast, theTop, theEnd);
			}
			CHECK(theRide.itsNumBetween == 0, @"%@:  they always stand on whole pixels (%u times not)", theWhere, theRide.itsNumBetween);
			CHECK([theProblems count] == 0, @"%@:  nothing is wrong then (%@)", theWhere, [theProblems componentsJoinedByString:@";  "]);
		}
		[theWindow orderOut:nil];
	}
	CHECK(NumTimesGivenIn() == theOldNumber, @"the program never gives in for two fingers on a trackpad (%u times)", NumTimesGivenIn() - theOldNumber);
	ChooseLookFactor(1.0);
}


#pragma mark -

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		static const CGFloat	theFactors[3]	= {1.0, 1.25, 1.5};
		NSString				*thePictures	= nil;
		Sheet					*theSheet;
		NSWindow				*theWindow;
		NSString				*theWhen;
		int						i,
								theDark;

		for (i = 1; i < argc; i++)
		{
			if (strcmp(argv[i], "--pictures") == 0 && i + 1 < argc)
				thePictures = @(argv[++i]);
			else
			if (strcmp(argv[i], "--fingers") == 0 && i + 1 < argc)
				gFingers = @(argv[++i]);
			else
			{
				printf("usage:  test-round-controls [--pictures <folder>] [--fingers <folder>]\n");
				return 2;
			}
		}

		setvbuf(stdout, NULL, _IOLBF, 0);
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
		[NSApp finishLaunching];
		[NSApp activateIgnoringOtherApps:YES];
		RunFor(0.5);
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t) (HANG_TIME * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0),
		^{
			printf("FAILED:  the test didn't come to its end.\n");
			exit(1);
		});
		printf("the round controls on a Mac:  a screen of %s points, %g pixels for a point;  the program is %s;  scroll bars show %s\n",
			[NSStringFromSize([[NSScreen mainScreen] frame].size) UTF8String], [[NSScreen mainScreen] backingScaleFactor], ([NSApp isActive] ? "in front" : "not in front"),
			([NSScroller preferredScrollerStyle] == NSScrollerStyleLegacy ? "always" : "only while one scrolls"));
		for (theDark = 0; theDark < 2; theDark++)
			for (i = 0; i < 3; i++)
			{
				theWhen		= [NSString stringWithFormat:@"%@ %g percent", (theDark ? @"dark" : @"light"), 100.0*theFactors[i]];
				theSheet	= [[Sheet alloc] init];
				theWindow	= MakeWindow(theSheet, theFactors[i], theDark, false);
				printf("%s\n", [theWhen UTF8String]);
				if (i == 1 && theDark == 0)
				{
					NSTextField	*theMacsOwn	= [NSTextField labelWithString:@"The Mac's own"];

					for (NSView *theView in @[[theSheet reset], [theSheet boxOn], [theSheet list], [theSheet slider], [theSheet field], [theSheet tabs], [[theSheet all] lastObject]])
						PrintViews(theView, 0);
					[theMacsOwn setFrameOrigin:NSMakePoint(300.0, 12.0)];
					[theSheet addSubview:theMacsOwn];
					RunFor(0.1);
					PrintViews(theMacsOwn, 0);
					[theMacsOwn removeFromSuperview];
				}
				[[theSheet more] highlight:YES];
				WritePicture(thePictures, [NSString stringWithFormat:@"round-%@-%g.png", (theDark ? @"dark" : @"light"), 100.0*theFactors[i]], [theWindow contentView]);
				[[theSheet more] highlight:NO];
				CheckDrawing(theSheet, theDark, theWhen);
				CheckSharp(theSheet, theFactors[i], theWhen);
				if (theDark == (i == 1))	//	light in the first and the last size, dark in the one between
				{
					CheckClicks(theSheet, theDark, theWhen);
					CheckKeys(theSheet, theWhen, thePictures);
				}
				if (theDark == 1 && i == 1)
					WriteScreenPicture(thePictures, @"round-screen-dark-125.png", theWindow);
				[theWindow orderOut:nil];
			}

		//	the same by a scroll view's magnification, which the panel has anyway
		theSheet	= [[Sheet alloc] init];
		theWindow	= MakeWindow(theSheet, 1.25, true, true);
		printf("dark 125 percent, magnified\n");
		PrintViews([theSheet reset], 0);
		CheckSharp(theSheet, 1.25, @"dark 125 percent, magnified");
		WriteScreenPicture(thePictures, @"round-screen-dark-125-magnified.png", theWindow);
		[theWindow orderOut:nil];

		CheckSecondSheet(1.0, true, thePictures);
		CheckSecondSheet(1.25, false, thePictures);
		TestRoom();
		TestLists();
		TestPlaces();
		TestFollowing();
		CHECK(NumTimesGivenIn() == 0, @"so far the program has never given in (%u times)", NumTimesGivenIn());	//	(the next ones let it)
		TestRest();
		TestSamePlace();
		TestGivingIn();
		TestWindows();
		TestFirstPlaces();
		TestFingers();	//	the last, since the Mac may show its scroll bars otherwise afterwards

		printf("the round controls on a Mac:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return (gFailures == 0 ? 0 : 1);
	}
}
