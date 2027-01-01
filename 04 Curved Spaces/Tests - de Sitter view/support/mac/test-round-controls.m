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
//	4.	that the larger sizes are drawn sharp, in as many pixels as the screen has for them.
//
//	With --pictures <folder> it writes a picture of all the controls for each of the six.  It changes no
//	setting of the Mac or of the program.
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
#include <math.h>
#include <stdio.h>
#include <string.h>

#define HANG_TIME		150.0	//	seconds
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

static void WriteScreenPicture(NSString *aFolder, NSString *aName, NSWindow *aWindow)	//	what the screen itself shows, if the Mac allows it
{
	NSTask	*theTask;

	if (aFolder == nil)
		return;
	theTask = [[NSTask alloc] init];
	[theTask setLaunchPath:@"/usr/sbin/screencapture"];
	[theTask setArguments:@[@"-x", @"-o", @"-l", [NSString stringWithFormat:@"%ld", (long) [aWindow windowNumber]], [aFolder stringByAppendingPathComponent:aName]]];
	@try
	{
		[theTask launch];
		while ([theTask isRunning])
			RunFor(0.05);
		printf("    the screen's own picture %s:  status %d\n", [aName UTF8String], [theTask terminationStatus]);
	}
	@catch (NSException *theException)
	{
		printf("    no picture of the screen:  %s\n", [[theException reason] UTF8String]);
	}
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

static void Click(NSView *aView)
{
	ClickAt(aView, NSMidX([aView bounds]), NSMidY([aView bounds]));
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
		NSWindow		*theWindow	= [aSheet window];
		const NSPoint	theFrom		= [[aSheet slider] convertPoint:NSMakePoint(9.0 + theValue*(w - 18.0), 12.0) toView:nil],
						theTo		= [[aSheet slider] convertPoint:NSMakePoint(9.0 + 0.3*(w - 18.0), 12.0) toView:nil];

		[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseDown, theWindow, theFrom, 1) atStart:NO];
		[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseDragged, theWindow, NSMakePoint(0.5*(theFrom.x + theTo.x), theTo.y), 1) atStart:NO];
		[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseDragged, theWindow, theTo, 1) atStart:NO];
		[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseUp, theWindow, theTo, 1) atStart:NO];
		RunFor(0.2);
	}
	CHECK(fabs([[aSheet slider] doubleValue] - 0.3) < 0.03, @"%@:  dragged back to 0.3 it's at %g", aWhen, [[aSheet slider] doubleValue]);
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

	[theWindow makeFirstResponder:nil];
	PressKey('\r', 36);
	CHECK([aSheet numPresses] == theNumPresses + 1 && [aSheet lastSender] == [aSheet save], @"%@:  Return presses the main button (%u)", aWhen, [aSheet numPresses] - theNumPresses);
	CHECK([theWindow makeFirstResponder:[aSheet reset]], @"%@:  the keyboard can go to a button", aWhen);
	PressKey(' ', 49);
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
			{
				printf("usage:  test-round-controls [--pictures <folder>]\n");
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
		printf("the round controls on a Mac:  a screen of %s points, %g pixels for a point;  the program is %s\n",
			[NSStringFromSize([[NSScreen mainScreen] frame].size) UTF8String], [[NSScreen mainScreen] backingScaleFactor], ([NSApp isActive] ? "in front" : "not in front"));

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

		printf("the round controls on a Mac:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return (gFailures == 0 ? 0 : 1);
	}
}
