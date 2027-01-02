//	test-explainer.m
//
//	Added January 2027 (version 6.3.15).  See "Tests on GitHub" in "Read Me - Tests.txt" (test 26).
//
//	Tests, with the program's own code (CurvedSpacesExplainer.m and the C code), on a Mac, the hover
//	explanations as they show on the screen.  It puts the Mac's real pointer on controls of every
//	kind in a window of its own and looks at what shows, when and where (test 25 checks the rules
//	themselves, on Linux too, and test 27 rests the pointer on every control of the program itself):
//
//	1.	that no class of AppKit already has the two methods that the program adds to views and menu
//		items;  that the explanations start on;  and that the pointer goes where the test puts it;
//	2.	a button, a checkbox, a radio button, a pop-up, a pull-down, a slider, a box to type in, a
//		label, a dimmed button, a list and the tabs of a tab view:  each explains itself after half a
//		second and not before, beside itself and wholly on the screen, and no longer once the
//		pointer has left;
//	3.	a click does what it always did, and hides the explanation, which comes back when the pointer
//		moves on the button again;  so does a scroll, and so does any key;
//	4.	the key "\" turns the explanations off and on with a message that goes by itself, and types a
//		"\" in a box that is being typed in;
//	5.	the Tab key, which brings up the explanation of the control that it reaches:  boxes and lists,
//		or every control where the Mac is set so (System Settings > Keyboard > Keyboard navigation);
//	6.	a popover, a sheet, an alert, a message and an open menu, and what lies under them;
//	7.	the corners of the screen, with a long text in the largest type;
//	8.	the choices of the Preferences, kept in the program's preferences;  and an explanation in sight
//		turns light or dark when the program does (version 6.3.18);
//	9.	the Help menu's item, which shows its key only while the menu is open;
//	10.	an on/off button, which is colored and has another name while it's on;
//	11.	how long a look at the pointer takes;  and a program that is hidden explains nothing;
//	12.	a window about to open on a small screen:  it opens wholly on it, smaller if it must and may;
//	13.	contents that have to scroll there:  they keep their whole width wherever the room has it;
//	14.	two fingers on a trackpad:  what runs on by itself once they have lifted, a list or a picture,
//		holds up no explanation, and fingers that only rest hide none (version 6.3.18).
//
//	With --pictures <folder> it writes pictures of the explanations in light and dark colors.  With
//	--tab-key it makes only part 5's checks, for a second run with the Mac's Keyboard navigation on.
//	Part 14 needs --fingers <folder>, the folder where trackpad.m, beside this file, waits to be asked.
//
//	It needs no network.  For about a minute it moves the pointer and shows its windows in front
//	of the others, so on a Mac that somebody is using it gets in the way.  It writes only its own settings
//	(the defaults of org.example.test-explainer), which it removes at the end, and the pictures.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		bash "Tests - de Sitter view/support/mac/test-explainer.sh" /tmp/test-explainer [<folder for the pictures>]
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed), or the test hung
//					2	wrong arguments
//					4	the test program couldn't come to the front of the screen, and made no check

#import "CurvedSpacesExplainer.h"
#import "CurvedSpacesLook.h"
#import "CurvedSpacesSettings.h"
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <sys/resource.h>
#include <unistd.h>

#define HANG_TIME	240.0	//	seconds

static unsigned int	gChecks		= 0,
					gFailures	= 0;
static const char	*gStep		= "starting";	//	what the test was doing, if it hangs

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

static CurvedSpacesExplainer *Explainer(void)
{
	return [CurvedSpacesExplainer sharedExplainer];
}

static double Now(void)
{
	return [[NSProcessInfo processInfo] systemUptime];
}


#pragma mark -
#pragma mark events

//	Runs the program's events and timers for a while, as [NSApp run] does.
static void RunFor(double aSeconds)
{
	NSDate	*theEnd	= [NSDate dateWithTimeIntervalSinceNow:aSeconds];
	NSEvent	*theEvent;

	while ((theEvent = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:theEnd inMode:NSDefaultRunLoopMode dequeue:YES]) != nil)
		[NSApp sendEvent:theEvent];
}

static bool WaitFor(bool (^aCondition)(void), double aLimit)
{
	double	theStart	= Now();

	while ( ! aCondition() )
	{
		if (Now() - theStart > aLimit)
			return false;
		RunFor(0.01);
	}
	return true;
}

//	While a window waits for an answer, or a menu is open, the test goes on in timers.
static void Later(double aDelay, void (^aBlock)(void))
{
	[[NSRunLoop mainRunLoop] addTimer:[NSTimer timerWithTimeInterval:aDelay repeats:NO
			block:^(NSTimer *aTimer)
			{
				(void) aTimer;
				aBlock();
			}] forMode:NSRunLoopCommonModes];
}

//	The pointer, at a point of the screen with y upwards, as AppKit has it
static void PutPointer(NSPoint aPoint)
{
	CGFloat	theTop	= NSMaxY([[[NSScreen screens] objectAtIndex:0] frame]);

	(void) CGWarpMouseCursorPosition(CGPointMake(aPoint.x, theTop - aPoint.y));
}

static NSEvent *MouseEvent(NSEventType aType, NSWindow *aWindow, NSPoint aScreenPoint)
{
	return [NSEvent mouseEventWithType:aType location:[aWindow convertPointFromScreen:aScreenPoint] modifierFlags:0
							 timestamp:Now() windowNumber:[aWindow windowNumber] context:nil
						   eventNumber:0 clickCount:1 pressure:(aType == NSEventTypeLeftMouseDown ? 1.0 : 0.0)];
}

static void Click(NSWindow *aWindow, NSPoint aScreenPoint)
{
	//	Both events wait in the queue, so that the button finds the mouse-up after the mouse-down.
	[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseDown, aWindow, aScreenPoint) atStart:NO];
	[NSApp postEvent:MouseEvent(NSEventTypeLeftMouseUp,   aWindow, aScreenPoint) atStart:NO];
	RunFor(0.1);
}

static NSEvent *KeyEvent(unichar aCharacter, unsigned short aKeyCode, NSEventModifierFlags someFlags, bool aRepeatFlag)
{
	NSString	*theCharacters	= [NSString stringWithCharacters:&aCharacter length:1];

	return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:someFlags timestamp:Now()
						windowNumber:[[NSApp keyWindow] windowNumber] context:nil
						  characters:theCharacters charactersIgnoringModifiers:theCharacters
						   isARepeat:aRepeatFlag keyCode:aKeyCode];
}

static void PressKey(unichar aCharacter, unsigned short aKeyCode, NSEventModifierFlags someFlags)
{
	[NSApp postEvent:KeyEvent(aCharacter, aKeyCode, someFlags, false) atStart:NO];
	RunFor(0.1);
}

#define PRESS_BACKSLASH()	PressKey('\\', 42, 0)
#define PRESS_TAB()			PressKey('\t', 48, 0)


#pragma mark -
#pragma mark what shows

//	How long the explanation with this text takes to show, or -1 if it doesn't within aLimit seconds
static double TimeUntil(NSString *aText, double aLimit)
{
	double	theStart	= Now();

	while ( ! [[Explainer() shownExplanation] isEqualToString:aText] )
	{
		if (Now() - theStart > aLimit)
			return -1.0;
		RunFor(0.01);
	}
	return Now() - theStart;
}

static NSString *Shown(void)	//	for messages
{
	NSString	*theText	= [Explainer() shownExplanation];

	return (theText != nil ? [NSString stringWithFormat:@"“%@”", theText] : @"nothing");
}

static NSRect ScreenFrame(NSView *aView)
{
	return [[aView window] convertRectToScreen:[aView convertRect:[aView bounds] toView:nil]];
}

static NSPoint Middle(NSRect aRect)
{
	return NSMakePoint(round(NSMidX(aRect)), round(NSMidY(aRect)));
}

static NSPoint MiddleOf(NSView *aView)
{
	return Middle(ScreenFrame(aView));
}

static NSRect VisibleScreen(NSPoint aPoint)
{
	for (NSScreen *theScreen in [NSScreen screens])
		if (NSPointInRect(aPoint, [theScreen frame]))
			return [theScreen visibleFrame];
	return [[NSScreen mainScreen] visibleFrame];
}

//	The box that shows is wholly on the screen, and covers neither its control nor the pointer.
static void CheckPlace(NSString *aName, NSRect aControl, bool aListFlag)
{
	NSRect	theBox		= [Explainer() shownFrame];
	NSPoint	thePointer	= [NSEvent mouseLocation];

	CHECK(NSContainsRect(VisibleScreen(thePointer), theBox), @"%@:  the explanation is wholly on the screen (%@ on %@)",
		aName, NSStringFromRect(theBox), NSStringFromRect(VisibleScreen(thePointer)));
	CHECK( ! NSPointInRect(thePointer, theBox), @"%@:  the explanation isn't under the pointer", aName);
	if ( ! aListFlag )
		CHECK( ! NSIntersectsRect(NSInsetRect(theBox, 1.0, 1.0), aControl), @"%@:  the explanation doesn't cover the control (%@ and %@)",
			aName, NSStringFromRect(theBox), NSStringFromRect(aControl));
}

static void WritePicture(NSString *aFolder, NSString *aName)
{
	//	The test's windows at their places, each drawn by its own views, with a gray surround
	NSRect				theWhole	= NSZeroRect,
						thePlace;
	NSMutableArray		*theWindows	= [NSMutableArray array];
	NSBitmapImageRep	*theCanvas,
						*thePart;
	NSView				*theView;
	NSData				*theData;

	if (aFolder == nil)
		return;

	//	([NSApp orderedWindows] leaves out the panels:  an alert, and the explanations themselves.)
	for (NSNumber *theNumber in [[NSWindow windowNumbersWithOptions:0] reverseObjectEnumerator])	//	from back to front
	{
		NSWindow	*theWindow	= [NSApp windowWithWindowNumber:[theNumber integerValue]];

		if ([theWindow isVisible] && [theWindow alphaValue] > 0.0 && [theWindow contentView] != nil)
			[theWindows addObject:theWindow];
	}
	for (NSWindow *theWindow in theWindows)
		theWhole = NSUnionRect(theWhole, [theWindow frame]);
	theWhole = NSIntegralRect(NSInsetRect(theWhole, -16.0, -16.0));
	if (theWhole.size.width < 40.0 || theWhole.size.height < 40.0)
		return;

	theCanvas = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:(NSInteger)(2.0 * theWhole.size.width)
					pixelsHigh:(NSInteger)(2.0 * theWhole.size.height) bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES
					isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
	[theCanvas setSize:theWhole.size];
	[NSGraphicsContext saveGraphicsState];
	[NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithBitmapImageRep:theCanvas]];
	[[NSColor colorWithSRGBRed:0.45 green:0.50 blue:0.55 alpha:1.0] set];
	NSRectFill(NSMakeRect(0.0, 0.0, theWhole.size.width, theWhole.size.height));
	for (NSWindow *theWindow in theWindows)
	{
		theView		= ([[theWindow contentView] superview] != nil ? [[theWindow contentView] superview] : [theWindow contentView]);
		thePlace	= NSOffsetRect([theWindow frame], -theWhole.origin.x, -theWhole.origin.y);
		thePart		= [theView bitmapImageRepForCachingDisplayInRect:[theView bounds]];
		if (thePart == nil)
			continue;
		[theView cacheDisplayInRect:[theView bounds] toBitmapImageRep:thePart];
		[thePart drawInRect:thePlace fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0 respectFlipped:NO hints:nil];
	}
	[NSGraphicsContext restoreGraphicsState];

	theData = [theCanvas representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
	CHECK([theData writeToFile:[aFolder stringByAppendingPathComponent:aName] atomically:YES], @"the picture %@ is written", aName);
}


#pragma mark -
#pragma mark the window with a control of each kind

@interface TestTarget : NSObject
@end

@implementation TestTarget
{
	@public
	unsigned int	itsNumPresses;
	bool			itsOnFlag;
}
- (void)pressed:(id)aSender
{
	(void) aSender;
	itsNumPresses++;
}
- (void)switched:(id)aSender
{
	//	as the program's on/off buttons do:  the thing goes on or off, and then the button shows which
	itsOnFlag = ! itsOnFlag;
	itsNumPresses++;
	SetOnOffButton(aSender, itsOnFlag, (itsOnFlag ? @"Turn It Off" : @"Turn It On"),
		(itsOnFlag ? @"Turns the test's flag off again." : @"Turns the test's flag on. Press it again to turn it off."));
}
@end

@interface TestControl : NSObject
@property (strong) NSView	*itsView;
@property (strong) NSString	*itsName,
							*itsText;
@property bool				itsListFlag;
@end
@implementation TestControl
@end

static NSMutableArray<TestControl *>	*gControls	= nil;
static NSWindow							*gWindow	= nil;
static TestTarget						*gTarget	= nil;
static NSButton							*gButton	= nil,
										*gOtherButton	= nil,
										*gOnOffButton	= nil;
static NSPopUpButton					*gPopUp		= nil;
static NSTextField						*gField		= nil;
static NSTabView						*gTabs		= nil;
static NSTableView						*gTable		= nil;

#define ROW_TEXT	@"The first name in the list, which explains itself."
#define NUM_ROWS	6
static NSInteger						gNumRows	= NUM_ROWS;		//	(part 14 makes the list longer)

@interface TestRows : NSObject <NSTableViewDataSource, NSTableViewDelegate>
@end
@implementation TestRows
- (NSInteger)numberOfRowsInTableView:(NSTableView *)aTable
{
	(void) aTable;
	return gNumRows;
}
- (NSView *)tableView:(NSTableView *)aTable viewForTableColumn:(NSTableColumn *)aColumn row:(NSInteger)aRow
{
	NSTextField	*theLabel	= [NSTextField labelWithString:[NSString stringWithFormat:@"%@ %ld", [aColumn identifier], (long) aRow + 1]];

	(void) aTable;
	if (aRow == 0 && [[aColumn identifier] isEqualToString:@"Name"])
		[theLabel setExplanation:ROW_TEXT];
	return theLabel;
}
@end
static TestRows							*gRows		= nil;

static void AddControl(NSView *aParent, NSView *aView, NSRect aFrame, NSString *aName, NSString *aText)
{
	TestControl	*theControl	= [[TestControl alloc] init];

	[aView setFrame:aFrame];
	[aView setExplanation:aText];
	[aParent addSubview:aView];
	[theControl setItsView:aView];
	[theControl setItsName:aName];
	[theControl setItsText:aText];
	[theControl setItsListFlag:[aView isKindOfClass:[NSScrollView class]]];
	[gControls addObject:theControl];
}

static void MakeWindow(void)
{
	NSView			*theContent;
	NSRect			theScreen	= [[NSScreen mainScreen] visibleFrame];
	NSButton		*theButton;
	NSPopUpButton	*thePullDown;
	NSScrollView	*theScroller;
	NSTabViewItem	*theTab;
	NSUInteger		i;

	gControls	= [NSMutableArray array];
	gTarget		= [[TestTarget alloc] init];
	gWindow		= [[NSWindow alloc] initWithContentRect:NSMakeRect(0.0, 0.0, 640.0, 440.0)
						styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable)
						  backing:NSBackingStoreBuffered defer:NO];
	[gWindow setReleasedWhenClosed:NO];
	[gWindow setTitle:@"Test of the hover explanations"];
	theContent = [gWindow contentView];

	gButton = [NSButton buttonWithTitle:@"Count" target:gTarget action:@selector(pressed:)];
	AddControl(theContent, gButton, NSMakeRect(20.0, 392.0, 140.0, 30.0), @"a button",
		@"Counts how often it is pressed. Use it to see that a click still does what it always did.");
	theButton = [NSButton checkboxWithTitle:@"A checkbox" target:gTarget action:@selector(pressed:)];
	AddControl(theContent, theButton, NSMakeRect(190.0, 396.0, 160.0, 22.0), @"a checkbox",
		@"Turns nothing on or off. Use it to see where a checkbox's explanation stands.");
	theButton = [NSButton radioButtonWithTitle:@"A choice" target:gTarget action:@selector(pressed:)];
	AddControl(theContent, theButton, NSMakeRect(380.0, 396.0, 160.0, 22.0), @"a radio button",
		@"Chooses the only choice there is.");

	gPopUp = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0.0, 0.0, 160.0, 26.0) pullsDown:NO];
	[gPopUp addItemsWithTitles:@[@"First choice", @"Second choice", @"Third choice"]];
	[[gPopUp itemAtIndex:0] setExplanation:@"The first choice, the plainest of the three."];
	[[gPopUp itemAtIndex:1] setExplanation:@"The second choice, in the middle of the menu. Use it where the first is too plain."];
	[[gPopUp itemAtIndex:2] setExplanation:@"The third choice, for everything else."];
	AddControl(theContent, gPopUp, NSMakeRect(20.0, 350.0, 160.0, 26.0), @"a pop-up",
		@"Chooses one of three. Each item of its menu explains itself too.");
	thePullDown = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(0.0, 0.0, 160.0, 26.0) pullsDown:YES];
	[thePullDown addItemsWithTitles:@[@"Marks", @"One", @"Two"]];
	AddControl(theContent, thePullDown, NSMakeRect(200.0, 350.0, 160.0, 26.0), @"a pull-down",
		@"Opens a menu of things to do.");
	AddControl(theContent, [NSSlider sliderWithValue:0.5 minValue:0.0 maxValue:1.0 target:gTarget action:@selector(pressed:)],
		NSMakeRect(390.0, 350.0, 200.0, 26.0), @"a slider",
		@"Sets a number between nothing and one. Drag it to the right for more.");

	gField = [NSTextField textFieldWithString:@"typed"];
	AddControl(theContent, gField, NSMakeRect(20.0, 310.0, 160.0, 24.0), @"a box to type in",
		@"Takes what you type. The key that turns the explanations off types its own character here.");
	AddControl(theContent, [NSTextField labelWithString:@"A label:"], NSMakeRect(200.0, 312.0, 120.0, 20.0), @"a label",
		@"Names what stands beside it.");
	theButton = [NSButton buttonWithTitle:@"Dimmed" target:gTarget action:@selector(pressed:)];
	[theButton setEnabled:NO];
	AddControl(theContent, theButton, NSMakeRect(390.0, 308.0, 140.0, 30.0), @"a dimmed button",
		@"Does nothing now. Use it once something makes it possible.");

	gOtherButton = [NSButton buttonWithTitle:@"Another" target:gTarget action:@selector(pressed:)];
	AddControl(theContent, gOtherButton, NSMakeRect(20.0, 20.0, 140.0, 30.0), @"a button at the bottom",
		@"Counts too. Use it to see what the explanation does near the window's lower edge.");
	gOnOffButton = [NSButton buttonWithTitle:@"Turn It On" target:gTarget action:@selector(switched:)];
	AddControl(theContent, gOnOffButton, NSMakeRect(400.0, 20.0, 160.0, 30.0), @"an on/off button",
		@"Turns the test's flag on. Press it again to turn it off.");
	SetOnOffButton(gOnOffButton, false, @"Turn It On", nil);

	gRows	= [[TestRows alloc] init];
	gTable	= [[NSTableView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 260.0, 150.0)];
	for (i = 0; i < 2; i++)
	{
		NSTableColumn	*theColumn	= [[NSTableColumn alloc] initWithIdentifier:(i == 0 ? @"Name" : @"Value")];

		[[theColumn headerCell] setStringValue:[theColumn identifier]];
		[theColumn setWidth:110.0];
		[gTable addTableColumn:theColumn];
	}
	[gTable setDataSource:gRows];
	[gTable setDelegate:gRows];
	theScroller = [[NSScrollView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 260.0, 190.0)];
	[theScroller setDocumentView:gTable];
	[theScroller setHasVerticalScroller:YES];
	[theScroller setBorderType:NSBezelBorder];
	AddControl(theContent, theScroller, NSMakeRect(20.0, 90.0, 260.0, 190.0), @"a list",
		@"Lists six names and their values. Click one to choose it.");

	gTabs = [[NSTabView alloc] initWithFrame:NSMakeRect(310.0, 70.0, 310.0, 215.0)];
	for (NSString *theName in @[@"One", @"Two", @"Three"])
	{
		theTab = [[NSTabViewItem alloc] initWithIdentifier:theName];
		[theTab setLabel:theName];
		[gTabs addTabViewItem:theTab];
	}
	SetTabExplanations(gTabs, @{	@"One":		@"Shows the first page.",
									@"Two":		@"Shows the second page, which is empty.",
									@"Three":	@"Shows the third page, which is empty too."});
	[theContent addSubview:gTabs];
	[gWindow layoutIfNeeded];
	AddControl([[gTabs tabViewItemAtIndex:0] view], [NSButton buttonWithTitle:@"In a Tab" target:gTarget action:@selector(pressed:)],
		NSMakeRect(20.0, 20.0, 120.0, 30.0), @"a button in a tab",
		@"Counts, from within a page of the tab view.");

	[gTable reloadData];
	[gWindow setAutorecalculatesKeyViewLoop:YES];
	[gWindow recalculateKeyViewLoop];
	[gWindow setFrameOrigin:NSMakePoint(NSMinX(theScreen) + 40.0, NSMaxY(theScreen) - [gWindow frame].size.height - 20.0)];
	[gWindow makeKeyAndOrderFront:nil];
	RunFor(0.5);
	[gWindow makeFirstResponder:nil];	//	not the box to type in, where "\" and "x" would only be typed
}

//	A point of the window where there is nothing to explain
static NSPoint EmptyPoint(void)
{
	return [gWindow convertPointToScreen:NSMakePoint(250.0, 35.0)];
}


#pragma mark -
#pragma mark 1.  before anything else

static void TestNames(void)
{
	//	The program adds -explanation and -setExplanation: to NSView and NSMenuItem, and another
	//	-explanation to NSControl, which says why a dimmed control is dimmed.  If AppKit had private
	//	methods of these names, on those classes or on one of their subclasses, the program's would
	//	take their place, or theirs the program's.
	const SEL		theSelectors[2]	= {@selector(explanation), @selector(setExplanation:)};
	Class			*theClasses,
					theClass;
	Method			*theMethods;
	unsigned int	theNumClasses	= 0,
					theNumMethods,
					theNumSeen		= 0,
					theNumOwn		= 0,
					i,
					j,
					k;
	Dl_info			theInfo,
					theOwnInfo;
	NSMutableArray	*theOthers	= [NSMutableArray array];

	memset(&theOwnInfo, 0, sizeof(theOwnInfo));
	(void) dladdr((const void *) &TestNames, &theOwnInfo);
	theClasses = objc_copyClassList(&theNumClasses);
	for (i = 0; i < theNumClasses; i++)
	{
		for (theClass = theClasses[i]; theClass != Nil; theClass = class_getSuperclass(theClass))
			if (theClass == [NSView class] || theClass == [NSMenuItem class])
				break;
		if (theClass == Nil)
			continue;
		theNumSeen++;

		theMethods = class_copyMethodList(theClasses[i], &theNumMethods);
		for (j = 0; j < theNumMethods; j++)
			for (k = 0; k < 2; k++)
				if (method_getName(theMethods[j]) == theSelectors[k])
				{
					memset(&theInfo, 0, sizeof(theInfo));
					if (dladdr((const void *) method_getImplementation(theMethods[j]), &theInfo) != 0
					 && theInfo.dli_fbase == theOwnInfo.dli_fbase)
						theNumOwn++;
					else
						[theOthers addObject:[NSString stringWithFormat:@"%s %s (%s)", class_getName(theClasses[i]),
							sel_getName(theSelectors[k]), theInfo.dli_fname != NULL ? theInfo.dli_fname : "?"]];
				}
		free(theMethods);
	}
	free(theClasses);

	CHECK(theNumOwn == 5, @"the program's five methods are where it put them (%u found)", theNumOwn);
	CHECK([theOthers count] == 0, @"no class of AppKit has a method of the same name:  %@", [theOthers componentsJoinedByString:@", "]);
	printf("    %u classes of views and menu items looked at\n", theNumSeen);
}

static void TestStart(void)
{
	NSPoint		thePoints[3],
				thePointer;
	NSInteger	theNumber;
	unsigned int	i;

	printf("1.  Before anything else\n");
	TestNames();

	CHECK([Explainer() isOn], @"the explanations start on");
	CHECK([Explainer() delay] == 0.5, @"they appear after half a second (%g)", [Explainer() delay]);
	CHECK([Explainer() textSize] == 16.0, @"in type of 16 points (%g)", [Explainer() textSize]);

	thePoints[0] = EmptyPoint();
	thePoints[1] = MiddleOf(gButton);
	thePoints[2] = MiddleOf(gOtherButton);
	for (i = 0; i < 3; i++)
	{
		PutPointer(thePoints[i]);
		thePointer = [NSEvent mouseLocation];
		CHECK(hypot(thePointer.x - thePoints[i].x, thePointer.y - thePoints[i].y) <= 1.0,
			@"the pointer goes where the test puts it (%@ for %@)", NSStringFromPoint(thePointer), NSStringFromPoint(thePoints[i]));
		theNumber = [NSWindow windowNumberAtPoint:thePoints[i] belowWindowWithWindowNumber:0];
		CHECK(theNumber == [gWindow windowNumber], @"the test's window is in front there (window %ld, not %ld)", (long) theNumber, (long) [gWindow windowNumber]);
	}
	CHECK([gWindow isKeyWindow], @"the test's window has the keys");
}


#pragma mark -
#pragma mark 2.  a control of each kind

static double	gTimes[64];
static unsigned int	gNumTimes	= 0;

static void RestOn(NSString *aName, NSPoint aPoint, NSString *aText, NSRect aControl, bool aListFlag)
{
	double	theTime;

	PutPointer(EmptyPoint());
	RunFor(0.15);
	CHECK([Explainer() shownExplanation] == nil, @"before %@, nothing shows (%@)", aName, Shown());

	PutPointer(aPoint);
	theTime = TimeUntil(aText, 2.5);
	CHECK(theTime >= 0.0, @"%@ explains itself (%@ shows, and at the pointer there is “%@”)", aName, Shown(),
		[Explainer() explanationAtPoint:aPoint controlFrame:NULL]);
	if (theTime < 0.0)
		return;
	CHECK(theTime >= 0.47, @"%@:  not before half a second (%.3f)", aName, theTime);
	if (gNumTimes < 64)
		gTimes[gNumTimes++] = theTime;
	CheckPlace(aName, aControl, aListFlag);

	PutPointer(EmptyPoint());
	RunFor(0.15);
	CHECK([Explainer() shownExplanation] == nil, @"once the pointer has left %@, nothing shows (%@)", aName, Shown());
}

static int CompareDoubles(const void *a, const void *b)
{
	double	x	= *(const double *) a,
			y	= *(const double *) b;

	return (x < y ? -1 : x > y ? 1 : 0);
}

static void TestKinds(NSString *aPictureFolder)
{
	NSRect			theFrame,
					theTabFrames[3];
	NSPoint			thePoint;
	NSString		*theText;
	NSArray			*theTabTexts	= @[@"Shows the first page.", @"Shows the second page, which is empty.", @"Shows the third page, which is empty too."];
	CGFloat			x,
					y;
	unsigned int	i;

	printf("2.  A control of each kind\n");
	for (TestControl *theControl in gControls)
	{
		gStep = [[theControl itsName] UTF8String];
		CHECK(WhatIsWrongWithExplanation([[theControl itsText] UTF8String]) == NULL, @"%@'s text is as the program's should be (%s)",
			[theControl itsName], WhatIsWrongWithExplanation([[theControl itsText] UTF8String]));
		theFrame = ScreenFrame([theControl itsView]);
		RestOn([theControl itsName], Middle(theFrame), [theControl itsText], theFrame, [theControl itsListFlag]);
	}

	//	The list's header and its scroll bar are parts of the list.
	gStep = "the list's header";
	theFrame = ScreenFrame([gTable headerView]);
	RestOn(@"the list's header", Middle(theFrame), [[gControls objectAtIndex:[gControls count] - 2] itsText], theFrame, true);

	//	The tabs, which AppKit draws as parts of one view
	gStep = "the tabs";
	theFrame = ScreenFrame(gTabs);
	for (i = 0; i < 3; i++)
		theTabFrames[i] = NSZeroRect;
	for (y = NSMaxY(theFrame) - 2.0; y > NSMaxY(theFrame) - 60.0; y -= 2.0)
		for (x = NSMinX(theFrame) + 1.0; x < NSMaxX(theFrame); x += 2.0)
		{
			NSRect	theTabFrame;

			theText = [Explainer() explanationAtPoint:NSMakePoint(x, y) controlFrame:&theTabFrame];
			for (i = 0; i < 3; i++)
				if ([theText isEqualToString:[theTabTexts objectAtIndex:i]])
				{
					if (NSIsEmptyRect(theTabFrames[i]))
						theTabFrames[i] = theTabFrame;
					CHECK(NSEqualRects(theTabFrames[i], theTabFrame), @"tab %u is one control wherever the pointer is on it (%@ and %@ at %@)",
						i + 1, NSStringFromRect(theTabFrames[i]), NSStringFromRect(theTabFrame), NSStringFromPoint(NSMakePoint(x, y)));
				}
		}
	for (i = 0; i < 3; i++)
	{
		printf("    tab %u:  %s in the tab view %s\n", i + 1, [NSStringFromRect(theTabFrames[i]) UTF8String], [NSStringFromRect(theFrame) UTF8String]);
		CHECK( ! NSIsEmptyRect(theTabFrames[i]), @"tab %u has an explanation somewhere", i + 1);
		if ( ! NSIsEmptyRect(theTabFrames[i]) )
			RestOn([NSString stringWithFormat:@"tab %u", i + 1], Middle(theTabFrames[i]), [theTabTexts objectAtIndex:i], theTabFrames[i], false);
	}
	thePoint = NSMakePoint(NSMidX(theFrame), NSMinY(theFrame) + 20.0);
	CHECK([Explainer() explanationAtPoint:thePoint controlFrame:NULL] == nil, @"a page of the tab view explains nothing by itself");

	//	How soon
	if (gNumTimes > 0)
	{
		qsort(gTimes, gNumTimes, sizeof(double), CompareDoubles);
		printf("    shown after %.3f to %.3f seconds, half of them within %.3f\n", gTimes[0], gTimes[gNumTimes - 1], gTimes[gNumTimes / 2]);
		CHECK(gTimes[gNumTimes / 2] < 0.75, @"most show soon after half a second (%.3f)", gTimes[gNumTimes / 2]);
	}

	//	The box lets clicks through to what it covers.
	gStep = "the box lets clicks through";
	PutPointer(MiddleOf(gButton));
	(void) TimeUntil([[gControls objectAtIndex:0] itsText], 2.5);
	thePoint = Middle([Explainer() shownFrame]);
	CHECK([NSWindow windowNumberAtPoint:thePoint belowWindowWithWindowNumber:0] == [gWindow windowNumber],
		@"a click on the explanation goes to the window under it");
	WritePicture(aPictureFolder, @"explanation-of-a-button.png");
	PutPointer(EmptyPoint());
	RunFor(0.15);
}


#pragma mark -
#pragma mark 3.  a click, a scroll and a key hide it, and the pointer's next move brings it back

static void TestComingBack(void)
{
	NSString		*theText	= [[gControls objectAtIndex:0] itsText];
	NSPoint			thePoint	= MiddleOf(gButton);
	unsigned int	i,
					theNumPresses;
	double			theTime;
	CGEventRef		theScroll;
	NSEvent			*theScrollEvent;

	printf("3.  A click, a scroll and a key hide it, and the pointer's next move brings it back\n");
	gStep = "a click";
	PutPointer(thePoint);
	CHECK(TimeUntil(theText, 2.5) >= 0.0, @"the button explains itself (%@)", Shown());
	for (i = 0; i < 3; i++)
	{
		theNumPresses = gTarget->itsNumPresses;
		Click(gWindow, thePoint);
		CHECK(gTarget->itsNumPresses == theNumPresses + 1, @"click %u presses the button once (%u)", i + 1, gTarget->itsNumPresses - theNumPresses);
		CHECK([Explainer() shownExplanation] == nil, @"click %u hides the explanation (%@)", i + 1, Shown());
		RunFor(0.9);
		CHECK([Explainer() shownExplanation] == nil, @"it stays away while the pointer rests (%@)", Shown());

		thePoint.x += (i % 2 == 0 ? 6.0 : -6.0);	//	still on the button
		PutPointer(thePoint);
		theTime = TimeUntil(theText, 2.5);
		CHECK(theTime >= 0.47, @"and comes back once the pointer moves on the button (%.3f seconds)", theTime);
	}

	gStep = "a key";
	PressKey('x', 7, 0);
	CHECK([Explainer() shownExplanation] == nil, @"a key hides it (%@)", Shown());
	RunFor(0.8);
	CHECK([Explainer() shownExplanation] == nil, @"and it stays away while the pointer rests (%@)", Shown());
	thePoint.x += 6.0;
	PutPointer(thePoint);
	CHECK(TimeUntil(theText, 2.5) >= 0.47, @"it comes back once the pointer moves (%@)", Shown());

	gStep = "a scroll";
	theScroll = CGEventCreateScrollWheelEvent(NULL, kCGScrollEventUnitLine, 1, -1);
	theScrollEvent = (theScroll != NULL ? [NSEvent eventWithCGEvent:theScroll] : nil);
	CHECK(theScrollEvent != nil, @"the system makes a scroll");
	if (theScrollEvent != nil)
	{
		[NSApp postEvent:theScrollEvent atStart:NO];
		RunFor(0.1);
		CHECK([Explainer() shownExplanation] == nil, @"a scroll hides it too (%@)", Shown());
	}
	if (theScroll != NULL)
		CFRelease(theScroll);

	PutPointer(EmptyPoint());
	RunFor(0.15);
}


#pragma mark -
#pragma mark 4.  the key

static void TestKey(void)
{
	NSString	*theText	= [[gControls objectAtIndex:0] itsText];
	NSPoint		thePoint	= MiddleOf(gButton);
	NSView		*theName;
	double		theStart,
				theTime;

	printf("4.  The key that turns them on and off\n");
	gStep = "the key";
	PutPointer(thePoint);
	CHECK(TimeUntil(theText, 2.5) >= 0.0, @"the button explains itself (%@)", Shown());

	PRESS_BACKSLASH();
	theStart = Now();
	CHECK( ! [Explainer() isOn], @"\\ turns them off");
	CHECK([Explainer() shownExplanation] == nil, @"and hides the one that shows (%@)", Shown());
	CHECK([[Explainer() shownMessage] hasPrefix:@"Hover explanations are off."], @"with a message (“%@”)", [Explainer() shownMessage]);
	CHECK(NSContainsRect(VisibleScreen(thePoint), [Explainer() shownMessageFrame]), @"that is wholly on the screen (%@)",
		NSStringFromRect([Explainer() shownMessageFrame]));
	CHECK( ! NSPointInRect([NSEvent mouseLocation], [Explainer() shownMessageFrame]), @"and not under the pointer");
	printf("    the messages:  “%s”", [[Explainer() shownMessage] UTF8String]);
	CHECK([[NSUserDefaults standardUserDefaults] objectForKey:@"HoverExplanations"] != nil
	   && ! [[NSUserDefaults standardUserDefaults] boolForKey:@"HoverExplanations"], @"the choice is kept");
	PutPointer(NSMakePoint(thePoint.x + 8.0, thePoint.y));
	RunFor(0.9);
	CHECK([Explainer() shownExplanation] == nil, @"off, nothing explains itself (%@)", Shown());
	CHECK(WaitFor(^bool{ return [Explainer() shownMessage] == nil; }, 5.0), @"the message goes by itself");
	theTime = Now() - theStart;
	CHECK(theTime > 2.0 && theTime < 4.0, @"after about two and a half seconds (%.2f)", theTime);

	PRESS_BACKSLASH();
	CHECK([Explainer() isOn], @"\\ again turns them on");
	CHECK([[Explainer() shownMessage] hasPrefix:@"Hover explanations are on."], @"with a message (“%@”)", [Explainer() shownMessage]);
	printf(" and “%s”\n", [[Explainer() shownMessage] UTF8String]);
	CHECK(TimeUntil(theText, 2.5) >= 0.0, @"and the button under the pointer explains itself, though the pointer hasn't moved (%@)", Shown());

	gStep = "the key held down, or with Command";
	[NSApp postEvent:KeyEvent('\\', 42, 0, true) atStart:NO];
	RunFor(0.1);
	CHECK([Explainer() isOn], @"held down, the key doesn't turn them off and on by turns");
	PressKey('\\', 42, NSEventModifierFlagCommand);
	CHECK([Explainer() isOn], @"Command-\\ is another key");

	gStep = "the key in a box that is being typed in";
	CHECK([gWindow makeFirstResponder:gField], @"the box takes the keys");
	[[gField currentEditor] setSelectedRange:NSMakeRange([[gField stringValue] length], 0)];
	PRESS_BACKSLASH();
	CHECK([[[gField currentEditor] string] isEqualToString:@"typed\\"], @"in a box that is being typed in, \\ types itself (“%@”)", [[gField currentEditor] string]);
	CHECK([Explainer() isOn], @"and leaves the explanations on");
	[gWindow makeFirstResponder:nil];

	gStep = "the key while Settings waits for a command's key";
	[Explainer() setWaitsForKey:true];
	PRESS_BACKSLASH();
	CHECK([Explainer() isOn], @"while Settings waits for a command's new key, \\ is that key");
	[Explainer() setWaitsForKey:false];

	gStep = "the key in a list";
	CHECK([gWindow makeFirstResponder:gTable], @"the list takes the keys");
	PRESS_BACKSLASH();
	CHECK( ! [Explainer() isOn], @"from a list, \\ turns them off");
	PRESS_BACKSLASH();
	CHECK([Explainer() isOn], @"and on");

	//	Right after a press of a key AppKit gives the list itself for a name in one of its rows.  The name's
	//	own explanation shows all the same.
	gStep = "a name in a list, after a press of a key";
	theName		= [gTable viewAtColumn:0 row:0 makeIfNecessary:YES];
	thePoint	= MiddleOf(theName);
	CHECK([[Explainer() explanationAtPoint:thePoint controlFrame:NULL] isEqualToString:ROW_TEXT], @"the name has its own explanation (“%@”)",
		[Explainer() explanationAtPoint:thePoint controlFrame:NULL]);
	PutPointer(thePoint);
	CHECK(TimeUntil(ROW_TEXT, 2.5) >= 0.0, @"and the pointer finds it (%@)", Shown());
	[gWindow makeFirstResponder:nil];
	PutPointer(EmptyPoint());
	RunFor(0.15);
}


#pragma mark -
#pragma mark 5.  the Tab key

static void TestTabKey(bool anEveryControlFlag)	//	has the Mac been told to let the Tab key reach every control?
{
	//	Which controls the Tab key reaches is the Mac's own setting (System Settings > Keyboard > Keyboard
	//	navigation), which a program can't make for itself:  as GitHub's Mac showed, AppleKeyboardUIMode in
	//	the program's own preferences changes nothing, whether it's made before the program starts or later.
	NSMutableSet		*theReached		= [NSMutableSet set];
	NSString			*theText,
						*theExpected;
	id					theResponder;
	unsigned int		i,
						theNumPresses;

	printf("5.  The Tab key\n");
	gStep = "the Tab key";

	printf("    the Tab key reaches %s\n", [NSApp isFullKeyboardAccessEnabled] ? "every control" : "boxes and lists");
	if (anEveryControlFlag && ! [NSApp isFullKeyboardAccessEnabled])
		printf("    note:  the Mac's setting for the Tab key didn't reach this program, so only boxes and lists are tested\n");

	//	Can a button have the keys all the same?
	CHECK([gWindow makeFirstResponder:gButton] && [gWindow firstResponder] == gButton, @"a button can be given the keys");
	theNumPresses = gTarget->itsNumPresses;
	PressKey(' ', 49, 0);
	RunFor(0.3);
	printf("    with the keys given to it, a button can %sbe reached with Tab (canBecomeKeyView), and the space bar presses it %u times\n",
		[gButton canBecomeKeyView] ? "" : "not ", gTarget->itsNumPresses - theNumPresses);

	PutPointer(EmptyPoint());
	RunFor(0.15);
	(void) [gWindow makeFirstResponder:gField];
	RunFor(0.8);
	CHECK([Explainer() shownExplanation] == nil, @"a control that got the keys without the Tab key doesn't explain itself (%@)", Shown());
	for (i = 0; i < 16; i++)
	{
		PRESS_TAB();
		theResponder = [gWindow firstResponder];
		if ([theResponder isKindOfClass:[NSText class]])
			theResponder = [(NSText *)theResponder delegate];
		theExpected = nil;
		for (NSView *theView = ([theResponder isKindOfClass:[NSView class]] ? theResponder : nil); theView != nil && theExpected == nil; theView = [theView superview])
			theExpected = [theView explanation];
		RunFor(0.75);
		theText = [Explainer() shownExplanation];
		printf("      the keys go to %s:  %s\n", [NSStringFromClass([theResponder class]) UTF8String], [Shown() UTF8String]);
		if (theExpected != nil)
		{
			CHECK([theText isEqualToString:theExpected], @"reached with the Tab key, a control explains itself (%@ for “%@”)", Shown(), theExpected);
			if (theText != nil)
			{
				[theReached addObject:theText];
				CHECK(NSContainsRect(VisibleScreen([NSEvent mouseLocation]), [Explainer() shownFrame]), @"wholly on the screen (%@)", NSStringFromRect([Explainer() shownFrame]));
			}
		}
	}
	CHECK([theReached count] >= ([NSApp isFullKeyboardAccessEnabled] ? 9 : 2), @"the Tab key reaches the window's controls one after another (%lu of them)", (unsigned long) [theReached count]);
	PressKey('x', 7, 0);
	CHECK([Explainer() shownExplanation] == nil, @"another key hides the explanation (%@)", Shown());

	[gWindow makeFirstResponder:nil];
	RunFor(0.2);
}


#pragma mark -
#pragma mark 6.  a popover, a sheet, an alert and a menu

static NSArray<NSValue *> *OwnWindowsAt(int aLayer, bool aPrintFlag)
{
	NSArray<NSDictionary *>		*theWindows;
	NSMutableArray<NSValue *>	*theFrames	= [NSMutableArray array];
	CGFloat						theTop		= NSMaxY([[[NSScreen screens] objectAtIndex:0] frame]);
	CGRect						theBounds;
	int							theLayer;

	theWindows = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID));
	for (NSDictionary *theWindow in theWindows)
	{
		if ([[theWindow objectForKey:(__bridge NSString *)kCGWindowOwnerPID] intValue] != (int) getpid()
		 || ! CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)[theWindow objectForKey:(__bridge NSString *)kCGWindowBounds], &theBounds))
			continue;
		theLayer = [[theWindow objectForKey:(__bridge NSString *)kCGWindowLayer] intValue];
		if (aPrintFlag)
			printf("      a window of the test's at layer %d:  %.0f x %.0f at (%.0f, %.0f)\n", theLayer, theBounds.size.width, theBounds.size.height,
				theBounds.origin.x, theTop - theBounds.origin.y - theBounds.size.height);
		if (theLayer == aLayer)
			[theFrames addObject:[NSValue valueWithRect:NSMakeRect(theBounds.origin.x, theTop - theBounds.origin.y - theBounds.size.height,
				theBounds.size.width, theBounds.size.height)]];
	}
	return theFrames;
}

static void TestPopover(void)
{
	NSPopover			*thePopover	= [[NSPopover alloc] init];
	NSViewController	*theController	= [[NSViewController alloc] init];
	NSView				*theView	= [[NSView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 260.0, 90.0)];
	NSButton			*theButton	= [NSButton buttonWithTitle:@"In a Popover" target:gTarget action:@selector(pressed:)];
	NSString			*theText	= @"Counts, from within a popover.";
	double				theTime;

	gStep = "a popover";
	[theButton setFrame:NSMakeRect(60.0, 30.0, 140.0, 30.0)];
	[theButton setExplanation:theText];
	[theView addSubview:theButton];
	[theController setView:theView];
	[thePopover setContentViewController:theController];
	[thePopover setContentSize:NSMakeSize(260.0, 90.0)];
	[thePopover setBehavior:NSPopoverBehaviorTransient];
	[thePopover setAnimates:NO];
	[thePopover showRelativeToRect:[gButton bounds] ofView:gButton preferredEdge:NSRectEdgeMinY];
	RunFor(0.4);
	CHECK([thePopover isShown], @"a popover shows");
	PutPointer(MiddleOf(theButton));
	theTime = TimeUntil(theText, 2.5);
	CHECK(theTime >= 0.47, @"a button in a popover explains itself (%.3f, %@)", theTime, Shown());
	if (theTime >= 0.0)
		CheckPlace(@"a button in a popover", ScreenFrame(theButton), false);
	CHECK([thePopover isShown], @"and the popover stays open");
	[thePopover close];
	RunFor(0.4);
	CHECK([Explainer() shownExplanation] == nil || ! [[Explainer() shownExplanation] isEqualToString:theText],
		@"the explanation goes with the popover (%@)", Shown());
}

static void TestSheet(void)
{
	NSWindow	*theSheet	= [[NSWindow alloc] initWithContentRect:NSMakeRect(0.0, 0.0, 300.0, 120.0)
							styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
	NSButton	*theButton	= [NSButton buttonWithTitle:@"In a Sheet" target:gTarget action:@selector(pressed:)];
	NSString	*theText	= @"Counts, from within a sheet.";
	double		theTime;

	gStep = "a sheet";
	[theSheet setReleasedWhenClosed:NO];
	[theButton setFrame:NSMakeRect(80.0, 40.0, 140.0, 30.0)];
	[theButton setExplanation:theText];
	[[theSheet contentView] addSubview:theButton];
	PutPointer(EmptyPoint());
	[gWindow beginSheet:theSheet completionHandler:nil];
	RunFor(0.8);
	CHECK([theSheet isVisible] && [gWindow attachedSheet] == theSheet, @"a sheet shows");
	PutPointer(MiddleOf(theButton));
	theTime = TimeUntil(theText, 2.5);
	CHECK(theTime >= 0.47, @"a button in a sheet explains itself (%.3f, %@)", theTime, Shown());
	if (theTime >= 0.0)
		CheckPlace(@"a button in a sheet", ScreenFrame(theButton), false);
	PutPointer(MiddleOf(gOtherButton));
	RunFor(0.9);
	CHECK([Explainer() shownExplanation] == nil, @"a button of the window under the sheet doesn't:  it takes no clicks now (%@)", Shown());
	[gWindow endSheet:theSheet];
	[theSheet orderOut:nil];
	RunFor(0.8);
	PutPointer(EmptyPoint());
	RunFor(0.15);
}

static void TestAlert(NSString *aPictureFolder)
{
	NSAlert			*theAlert	= [[NSAlert alloc] init];
	NSArray			*theTexts	= @[@"Agrees, and closes the alert.", @"Closes the alert and changes nothing."];
	__block NSString	*theFirst	= nil,
					*theSecond	= nil,
					*theOther	= nil;
	__block NSRect	theBox		= NSZeroRect,
					theButtonFrame	= NSZeroRect;
	__block bool	theDoneFlag	= false;
	NSModalResponse	theAnswer;

	gStep = "an alert";
	[theAlert setMessageText:@"An alert"];
	[theAlert setInformativeText:@"It waits for an answer, and its two buttons explain themselves."];
	[[theAlert addButtonWithTitle:@"Agree"] setExplanation:[theTexts objectAtIndex:0]];
	[[theAlert addButtonWithTitle:@"Cancel"] setExplanation:[theTexts objectAtIndex:1]];
	PutPointer(EmptyPoint());

	Later(0.6, ^{ PutPointer(MiddleOf([[theAlert buttons] objectAtIndex:0])); });
	Later(1.9, ^{
		theFirst		= [Explainer() shownExplanation];
		theBox			= [Explainer() shownFrame];
		theButtonFrame	= ScreenFrame([[theAlert buttons] objectAtIndex:0]);
		WritePicture(aPictureFolder, @"explanation-in-an-alert.png");
		PutPointer(MiddleOf([[theAlert buttons] objectAtIndex:1]));
	});
	Later(3.2, ^{
		theSecond	= [Explainer() shownExplanation];
		PutPointer(MiddleOf(gOtherButton));
	});
	Later(4.3, ^{
		theOther	= [Explainer() shownExplanation];
		[[[theAlert buttons] objectAtIndex:0] performClick:nil];
	});
	Later(8.0, ^{
		if ( ! theDoneFlag )
		{
			printf("    note:  the alert's button didn't close it\n");
			[NSApp stopModalWithCode:NSAlertFirstButtonReturn];
		}
	});
	theAnswer	= [theAlert runModal];
	theDoneFlag	= true;

	CHECK(theAnswer == NSAlertFirstButtonReturn, @"the alert's first button answers it (%ld)", (long) theAnswer);
	CHECK([theFirst  isEqualToString:[theTexts objectAtIndex:0]], @"the alert's first button explains itself (“%@”)", theFirst);
	CHECK([theSecond isEqualToString:[theTexts objectAtIndex:1]], @"and so does its second (“%@”)", theSecond);
	CHECK(theOther == nil, @"a button of the window behind doesn't:  it takes no clicks now (“%@”)", theOther);
	CHECK(NSContainsRect(VisibleScreen(theBox.origin), theBox) && ! NSIntersectsRect(NSInsetRect(theBox, 1.0, 1.0), theButtonFrame),
		@"beside its button, on the screen (%@ beside %@)", NSStringFromRect(theBox), NSStringFromRect(theButtonFrame));
	PutPointer(EmptyPoint());
	RunFor(0.5);
}

static unsigned int CountButtons(NSView *aView)	//	in sight, in it and within its parts
{
	unsigned int	theCount	= ([aView isKindOfClass:[NSButton class]] ? 1 : 0);

	if ([aView isHidden])
		return 0;
	for (NSView *thePart in [aView subviews])
		theCount += CountButtons(thePart);
	return theCount;
}

static void TestMessages(void)
{
	//	Messages that ask nothing.  On macOS 26 a new alert has an OK button as soon as it's asked for its
	//	buttons, and an error may bring buttons of its own.  Each explains itself all the same.
	NSAlert				*theMessage		= [[NSAlert alloc] init],
						*theError		= [NSAlert alertWithError:[NSError errorWithDomain:@"test" code:1 userInfo:
							@{	NSLocalizedDescriptionKey:				@"An error",
								NSLocalizedRecoverySuggestionErrorKey:	@"It names two ways on.",
								NSLocalizedRecoveryOptionsErrorKey:		@[@"Try Again", @"Leave It"] }]];
	__block NSString	*theShown		= nil;
	__block unsigned int	theNumButtons	= 0;
	__block bool		theDoneFlag		= false;
	const char			*theFault;

	gStep = "a message";
	[theMessage setMessageText:@"A message"];
	[theMessage setInformativeText:@"There is nothing to answer, and its button explains itself."];
	printf("    note:  a new alert has %lu buttons, and an error's %lu\n", (unsigned long) [[theMessage buttons] count], (unsigned long) [[theError buttons] count]);
	AddAlertOKButton(theMessage);
	AddAlertOKButton(theError);
	CHECK([[theMessage buttons] count] == 1 && [[[[theMessage buttons] firstObject] title] isEqualToString:@"OK"], @"a message has the button OK, and only that (%lu)",
		(unsigned long) [[theMessage buttons] count]);
	CHECK([[theError buttons] count] == 2, @"an error keeps its own two (%lu)", (unsigned long) [[theError buttons] count]);
	for (NSButton *theButton in [[theMessage buttons] arrayByAddingObjectsFromArray:[theError buttons]])
	{
		theFault = WhatIsWrongWithExplanation([[theButton explanation] UTF8String]);
		CHECK([theButton explanation] != nil && theFault == NULL, @"“%@” has an explanation (%s:  “%@”)", [theButton title], theFault, [theButton explanation]);
	}

	PutPointer(EmptyPoint());
	Later(0.6, ^{ PutPointer(MiddleOf([[theMessage buttons] firstObject])); });
	Later(1.9, ^{
		theShown		= [Explainer() shownExplanation];
		theNumButtons	= CountButtons([[theMessage window] contentView]);
		[[[theMessage buttons] firstObject] performClick:nil];
		[NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0.0
								windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO];
	});
	Later(6.0, ^{
		if ( ! theDoneFlag )
		{
			printf("    note:  the message's button didn't close it\n");
			[NSApp stopModalWithCode:NSModalResponseStop];
		}
	});
	(void) [theMessage runModal];
	theDoneFlag = true;
	CHECK(theNumButtons == 1, @"the message shows one button (%u)", theNumButtons);
	CHECK(theShown != nil && [theShown isEqualToString:[[[theMessage buttons] firstObject] explanation]], @"which explains itself (“%@”)", theShown);
	PutPointer(EmptyPoint());
	RunFor(0.5);
}

static void TestMenu(NSString *aPictureFolder)
{
	NSMenu				*theMenu	= [gPopUp menu];
	__block NSMenuItem	*theItem	= nil,
						*theNextItem	= nil;
	__block NSString	*theText	= nil,
						*theNextText	= nil;
	__block NSRect		theBox		= NSZeroRect;
	__block NSArray		*theFrames	= nil;
	__block bool		theDoneFlag	= false;
	void				(^theSay)(const char *)	= ^(const char *aWhen)
							{
								printf("      %s, the highlighted item is %s, and %s shows\n", aWhen,
									[theMenu highlightedItem] != nil ? [[[theMenu highlightedItem] title] UTF8String] : "none", [Shown() UTF8String]);
							};
	NSRect				theMenuFrame;

	gStep = "a menu";
	printf("    the system %s this program make clicks and keys for others\n", CGPreflightPostEventAccess() ? "lets" : "doesn't let");
	[gPopUp selectItemAtIndex:0];
	PutPointer(EmptyPoint());
	RunFor(0.2);

	Later(0.5, ^{
		theFrames = OwnWindowsAt(CGWindowLevelForKey(kCGPopUpMenuWindowLevelKey), true);
		if ([theFrames count] > 0)
			PutPointer(Middle([[theFrames objectAtIndex:0] rectValue]));
	});
	Later(0.9, ^{
		theSay("with the pointer put on the menu's middle");
		if ([theMenu highlightedItem] == nil && [theFrames count] > 0)
		{
			//	The pointer, moved by the system this time
			NSPoint		thePoint	= Middle([[theFrames objectAtIndex:0] rectValue]);
			CGFloat		theTop		= NSMaxY([[[NSScreen screens] objectAtIndex:0] frame]);
			CGEventRef	theMove		= CGEventCreateMouseEvent(NULL, kCGEventMouseMoved, CGPointMake(thePoint.x + 2.0, theTop - thePoint.y), kCGMouseButtonLeft);

			CGEventPost(kCGHIDEventTap, theMove);
			CFRelease(theMove);
		}
	});
	Later(1.3, ^{
		theSay("after the system moved it");
		if ([theMenu highlightedItem] == nil)
			[NSApp postEvent:KeyEvent(NSDownArrowFunctionKey, 125, NSEventModifierFlagNumericPad | NSEventModifierFlagFunction, false) atStart:NO];
	});
	Later(2.4, ^{
		theSay("after the down arrow");
		theItem		= [theMenu highlightedItem];
		theText		= [Explainer() shownExplanation];
		theBox		= [Explainer() shownFrame];
		if (theItem != nil)
			printf("      AppKit gives the item's place as %s\n", [NSStringFromRect([theItem accessibilityFrame]) UTF8String]);
		WritePicture(aPictureFolder, @"explanation-of-a-menu-item.png");
		[NSApp postEvent:KeyEvent(NSDownArrowFunctionKey, 125, NSEventModifierFlagNumericPad | NSEventModifierFlagFunction, false) atStart:NO];
	});
	Later(3.5, ^{
		theSay("after another down arrow");
		theNextItem	= [theMenu highlightedItem];
		theNextText	= [Explainer() shownExplanation];
		[theMenu cancelTracking];
	});
	Later(6.0, ^{
		if ( ! theDoneFlag )
		{
			printf("    note:  the menu didn't close when told to\n");
			[theMenu cancelTrackingWithoutAnimation];
		}
	});
	[gPopUp performClick:nil];
	theDoneFlag = true;

	CHECK([theFrames count] == 1, @"the open menu is found in the list of windows (%lu found)", (unsigned long) [theFrames count]);
	CHECK(theItem != nil, @"the test highlights an item of the menu");
	if (theItem != nil)
	{
		CHECK([theText isEqualToString:[theItem explanation]], @"the highlighted item explains itself (“%@” for “%@”)",
			theText, [theItem title]);
		theMenuFrame = ([theFrames count] > 0 ? [[theFrames objectAtIndex:0] rectValue] : NSZeroRect);
		CHECK(NSContainsRect(VisibleScreen(theBox.origin), theBox) && ! NSIntersectsRect(NSInsetRect(theBox, 1.0, 1.0), theMenuFrame),
			@"beside the menu, on the screen (%@ beside %@)", NSStringFromRect(theBox), NSStringFromRect(theMenuFrame));
	}
	if (theNextItem != nil && theNextItem != theItem)
		CHECK([theNextText isEqualToString:[theNextItem explanation]], @"and so does the next (“%@” for “%@”)", theNextText, [theNextItem title]);
	RunFor(0.1);
	CHECK([Explainer() shownExplanation] == nil, @"with the menu closed, nothing shows (%@)", Shown());

	//	After a menu, the control under the pointer waits for the pointer to move.
	PutPointer(MiddleOf(gPopUp));
	CHECK(TimeUntil(@"Chooses one of three. Each item of its menu explains itself too.", 2.5) >= 0.47, @"then the list itself explains itself again (%@)", Shown());
	PutPointer(EmptyPoint());
	RunFor(0.15);
}


#pragma mark -
#pragma mark 7.  the corners of the screen

static void TestCorners(NSString *aPictureFolder)
{
	NSRect			theScreen	= [[NSScreen mainScreen] visibleFrame];
	NSWindow		*theWindow	= [[NSWindow alloc] initWithContentRect:NSMakeRect(0.0, 0.0, 120.0, 40.0)
								styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
	NSButton		*theButton	= [NSButton buttonWithTitle:@"Corner" target:gTarget action:@selector(pressed:)];
	NSString		*theText	= @"Stands in a corner of the screen, with an explanation about as long as the longest in the program, to see whether all of it "
								  @"finds room there. Use it in each of the four corners, in the largest type that there is.";
	unsigned int	i,
					j;

	printf("7.  The corners of the screen\n");
	gStep = "the corners of the screen";
	CHECK(WhatIsWrongWithExplanation([theText UTF8String]) == NULL && [theText length] > EXPLANATION_MAX_CHARACTERS - 30,
		@"the long text is about as long as the program's may be (%lu characters;  %s)", (unsigned long) [theText length], WhatIsWrongWithExplanation([theText UTF8String]));
	[theWindow setReleasedWhenClosed:NO];
	[theButton setFrame:NSMakeRect(0.0, 5.0, 120.0, 30.0)];
	[theButton setExplanation:theText];
	[[theWindow contentView] addSubview:theButton];
	for (j = 0; j < 2; j++)
	{
		[Explainer() setTextSize:(j == 0 ? 16.0 : 24.0)];
		for (i = 0; i < 4; i++)
		{
			[theWindow setFrameOrigin:NSMakePoint(	i % 2 == 0 ? NSMinX(theScreen) : NSMaxX(theScreen) - 120.0,
													i / 2 == 0 ? NSMinY(theScreen) : NSMaxY(theScreen) - 40.0)];
			[theWindow orderFront:nil];
			RunFor(0.2);	//	(a control that appears under a pointer at rest waits until the pointer moves)
			PutPointer(NSMakePoint(NSMidX([theWindow frame]), NSMidY([theWindow frame])));
			CHECK(TimeUntil(theText, 2.5) >= 0.0, @"the button in corner %u explains itself (%@)", i + 1, Shown());
			CheckPlace([NSString stringWithFormat:@"corner %u, type of %g points", i + 1, [Explainer() textSize]], ScreenFrame(theButton), false);
			if (i == 1)
				WritePicture(aPictureFolder, [NSString stringWithFormat:@"explanation-in-a-corner-%g-points.png", [Explainer() textSize]]);
			[theWindow orderOut:nil];
			PutPointer(EmptyPoint());
			RunFor(0.15);
		}
	}
	[Explainer() setTextSize:16.0];
}


#pragma mark -
#pragma mark 8.  the choices

static bool ColorAt(NSView *aView, CGFloat x, CGFloat y, unsigned char aColor[4])	//	one point of it, as it draws itself now, in the look's color space
{
	NSBitmapImageRep	*thePicture	= [aView bitmapImageRepForCachingDisplayInRect:[aView bounds]];
	CGImageRef			thePixel;
	CGColorSpaceRef		theSpace;
	CGContextRef		theContext;

	memset(aColor, 0, 4);
	[aView cacheDisplayInRect:[aView bounds] toBitmapImageRep:thePicture];
	thePixel = CGImageCreateWithImageInRect([thePicture CGImage], CGRectMake(floor(x / NSWidth([aView bounds]) * (double) [thePicture pixelsWide]),
					floor(y / NSHeight([aView bounds]) * (double) [thePicture pixelsHigh]), 1.0, 1.0));
	if (thePixel == NULL)
		return false;
	theSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	theContext	= CGBitmapContextCreate(aColor, 1, 1, 8, 4, theSpace, (CGBitmapInfo) kCGImageAlphaPremultipliedLast);
	CGContextDrawImage(theContext, CGRectMake(0.0, 0.0, 1.0, 1.0), thePixel);
	CGContextRelease(theContext);
	CGColorSpaceRelease(theSpace);
	CGImageRelease(thePixel);
	return true;
}

static void TestTurningColors(NSString *aText)	//	aText:  what the button's explanation says
{
	//	The program turns light, dark and light again while an explanation is in sight, as the Mac can by itself in the
	//	evening.  The explanation stays, and draws itself again in the new colors (version 6.3.18).
	const Class				theClass		= NSClassFromString(@"CurvedSpacesExplanationView");
	const Method			theMethod		= class_getInstanceMethod(theClass, @selector(drawRect:));
	const IMP				theOldDrawing	= method_getImplementation(theMethod);
	__block unsigned int	theNumDrawings	= 0;
	NSView					*theBox			= nil;
	unsigned int			i;

	gStep = "an explanation while the colors change";
	[NSApp setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
	PutPointer(EmptyPoint());
	RunFor(0.3);
	PutPointer(MiddleOf(gButton));
	CHECK(TimeUntil(aText, 2.5) >= 0.0, @"it shows before the colors change");
	for (NSWindow *theWindow in [NSApp windows])
		if ([[theWindow contentView] isKindOfClass:theClass] && [theWindow isVisible])
			theBox = [theWindow contentView];
	CHECK(theBox != nil, @"its window is found");
	if (theBox == nil)
		return;

	method_setImplementation(theMethod, imp_implementationWithBlock(^(NSView *aView, NSRect aRect)
	{
		theNumDrawings++;
		((void (*)(id, SEL, NSRect)) theOldDrawing)(aView, @selector(drawRect:), aRect);
	}));
	for (i = 0; i < 3; i++)
	{
		const bool		theDarkFlag	= (i == 1);
		const LookRGB	theWant		= LookColorRGB(LookPanel, theDarkFlag);
		unsigned char	theColor[4];
		bool			theReadFlag;

		theNumDrawings = 0;
		[NSApp setAppearance:[NSAppearance appearanceNamed:(theDarkFlag ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua)]];
		RunFor(0.3);
		CHECK([[Explainer() shownExplanation] isEqualToString:aText], @"it stays while the program turns %s (%@)", (theDarkFlag ? "dark" : "light"), Shown());
		CHECK(theNumDrawings >= 1, @"and draws itself again (%u times)", theNumDrawings);
		theReadFlag = ColorAt(theBox, 5.0, 0.5 * NSHeight([theBox bounds]), theColor);
		CHECK(theReadFlag && abs(theColor[0] - theWant.r) <= 6 && abs(theColor[1] - theWant.g) <= 6 && abs(theColor[2] - theWant.b) <= 6,
			@"with the ground #%02x%02x%02x (it's #%02x%02x%02x)", theWant.r, theWant.g, theWant.b, theColor[0], theColor[1], theColor[2]);
	}
	method_setImplementation(theMethod, theOldDrawing);
}

static void TestChoices(NSString *aPictureFolder)
{
	NSString				*theText	= [[gControls objectAtIndex:0] itsText];
	NSUserDefaults			*theDefaults	= [NSUserDefaults standardUserDefaults];
	__block unsigned int	theNumNotices	= 0;
	id						theObserver;
	double					theTime,
							theWidths[NUM_EXPLANATION_SIZES];
	unsigned int			i;

	printf("8.  The choices of the Preferences\n");
	gStep = "the choices";
	theObserver = [[NSNotificationCenter defaultCenter] addObserverForName:CurvedSpacesExplanationsDidChangeNotification object:nil queue:nil
						usingBlock:^(NSNotification *aNotification)
						{
							(void) aNotification;
							theNumNotices++;
						}];
	for (i = 0; i < NUM_EXPLANATION_DELAYS; i++)
	{
		[Explainer() setDelay:gExplanationDelays[i].itsValue];
		CHECK([theDefaults doubleForKey:@"HoverExplanations.Delay"] == gExplanationDelays[i].itsValue, @"the delay %g is kept", gExplanationDelays[i].itsValue);
		PutPointer(MiddleOf(gButton));
		theTime = TimeUntil(theText, 4.0);
		CHECK(theTime >= gExplanationDelays[i].itsValue - 0.03 && theTime <= gExplanationDelays[i].itsValue + 1.0,
			@"“%s”:  it shows after %.3f seconds", gExplanationDelays[i].itsTitle, theTime);
		PutPointer(EmptyPoint());
		RunFor(0.15);
	}
	[Explainer() setDelay:0.5];

	for (i = 0; i < NUM_EXPLANATION_SIZES; i++)
	{
		[Explainer() setTextSize:gExplanationSizes[i].itsValue];
		CHECK([theDefaults doubleForKey:@"HoverExplanations.TextSize"] == gExplanationSizes[i].itsValue, @"the type's size %g is kept", gExplanationSizes[i].itsValue);
		PutPointer(MiddleOf(gButton));
		CHECK(TimeUntil(theText, 2.5) >= 0.0, @"it shows in type of %g points", gExplanationSizes[i].itsValue);
		theWidths[i] = [Explainer() shownFrame].size.width;
		CHECK(i == 0 || theWidths[i] > theWidths[i - 1], @"in larger type the box is larger (%g after %g)", theWidths[i], i > 0 ? theWidths[i - 1] : 0.0);
		PutPointer(EmptyPoint());
		RunFor(0.15);
	}
	printf("    the box is %.0f, %.0f, %.0f and %.0f points wide in the four sizes\n", theWidths[0], theWidths[1], theWidths[2], theWidths[3]);
	[Explainer() setTextSize:16.0];
	CHECK(theNumNotices == NUM_EXPLANATION_DELAYS + NUM_EXPLANATION_SIZES + 2, @"each choice is announced (%u notices)", theNumNotices);

	//	The switch does what the key does.
	[Explainer() setOn:false];
	CHECK( ! [Explainer() isOn] && [Explainer() shownMessage] == nil, @"the switch turns them off, without a message");
	PutPointer(MiddleOf(gButton));
	RunFor(0.9);
	CHECK([Explainer() shownExplanation] == nil, @"and nothing explains itself (%@)", Shown());
	[Explainer() setOn:true];
	CHECK(TimeUntil(theText, 2.5) >= 0.0, @"the switch turns them on again (%@)", Shown());
	CHECK(theNumNotices == NUM_EXPLANATION_DELAYS + NUM_EXPLANATION_SIZES + 4, @"both announced (%u notices)", theNumNotices);
	[[NSNotificationCenter defaultCenter] removeObserver:theObserver];

	//	Light and dark
	gStep = "light and dark";
	for (NSAppearanceName theName in @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua])
	{
		[NSApp setAppearance:[NSAppearance appearanceNamed:theName]];
		PutPointer(EmptyPoint());
		RunFor(0.3);
		PutPointer(MiddleOf(gButton));
		CHECK(TimeUntil(theText, 2.5) >= 0.0, @"it shows in %@", theName);
		WritePicture(aPictureFolder, ([theName isEqualToString:NSAppearanceNameAqua] ? @"explanation-light.png" : @"explanation-dark.png"));
	}

	TestTurningColors(theText);
	[NSApp setAppearance:nil];
	PutPointer(EmptyPoint());
	RunFor(0.15);
}


#pragma mark -
#pragma mark 9.  the Help menu's item

static void TestHelpMenu(void)
{
	NSMenu		*theMenuBar	= [[NSMenu alloc] initWithTitle:@""],
				*theHelpMenu	= [[NSMenu alloc] initWithTitle:@"Help"];
	NSMenuItem	*theTitleItem,
				*theItem;
	unsigned int	theNumPresses	= gTarget->itsNumPresses;

	printf("9.  The Help menu's item\n");
	gStep = "the Help menu's item";
	[theMenuBar addItem:[[NSMenuItem alloc] initWithTitle:@"test-explainer" action:NULL keyEquivalent:@""]];
	[[theMenuBar itemAtIndex:0] setSubmenu:[[NSMenu alloc] initWithTitle:@"test-explainer"]];
	theTitleItem = [[NSMenuItem alloc] initWithTitle:@"Help" action:NULL keyEquivalent:@""];
	[theMenuBar addItem:theTitleItem];
	[theTitleItem setSubmenu:theHelpMenu];
	theItem = [theHelpMenu addItemWithTitle:@"Hover Explanations" action:@selector(pressed:) keyEquivalent:@""];
	[theItem setTarget:gTarget];
	[NSApp setMainMenu:theMenuBar];
	[Explainer() setMenuItem:theItem];
	RunFor(0.1);

	CHECK([[theItem keyEquivalent] length] == 0, @"at rest the item has no key, so that the menus leave \\ alone");
	CHECK( ! [theMenuBar performKeyEquivalent:KeyEvent('\\', 42, 0, false)], @"and the menus don't take it");
	CHECK([[theItem keyEquivalent] length] == 0 && gTarget->itsNumPresses == theNumPresses, @"nor does looking for its key give it one");
	CHECK([theHelpMenu delegate] == (id) Explainer(), @"the explanations hear when the Help menu opens");
	[[theHelpMenu delegate] menuWillOpen:theHelpMenu];
	CHECK([[theItem keyEquivalent] isEqualToString:@"\\"] && [theItem keyEquivalentModifierMask] == 0, @"while the menu is open, the item shows its key (“%@”)", [theItem keyEquivalent]);
	[[theHelpMenu delegate] menuDidClose:theHelpMenu];
	CHECK([[theItem keyEquivalent] length] == 0, @"and once it's closed, the item has none again");

	PRESS_BACKSLASH();
	CHECK( ! [Explainer() isOn] && gTarget->itsNumPresses == theNumPresses, @"with the menu bar in place, \\ still turns the explanations off");
	PRESS_BACKSLASH();
	CHECK([Explainer() isOn], @"and on");
}


#pragma mark -
#pragma mark 10.  an on/off button

static void MeanColor(NSView *aView, double aColor[3])	//	of its middle, where its color shows, from 0 to 255
{
	NSBitmapImageRep	*thePicture	= [aView bitmapImageRepForCachingDisplayInRect:[aView bounds]];
	NSInteger			x,
						y,
						theWidth,
						theHeight;
	unsigned int		theNumPixels	= 0;
	double				theSum[3]		= {0.0, 0.0, 0.0};

	[aView cacheDisplayInRect:[aView bounds] toBitmapImageRep:thePicture];
	theWidth	= [thePicture pixelsWide];
	theHeight	= [thePicture pixelsHigh];
	for (y = theHeight / 4; y < 3 * theHeight / 4; y++)
		for (x = theWidth / 8; x < theWidth / 5; x++)	//	left of the name
		{
			NSColor	*theColor	= [[thePicture colorAtX:x y:y] colorUsingColorSpace:[NSColorSpace sRGBColorSpace]];

			theSum[0] += 255.0 * [theColor redComponent]	* [theColor alphaComponent];
			theSum[1] += 255.0 * [theColor greenComponent]	* [theColor alphaComponent];
			theSum[2] += 255.0 * [theColor blueComponent]	* [theColor alphaComponent];
			theNumPixels++;
		}
	for (x = 0; x < 3; x++)
		aColor[x] = (theNumPixels > 0 ? theSum[x] / theNumPixels : 0.0);
}

static void TestOnOffButton(NSString *aPictureFolder)
{
	NSPoint			thePoint	= MiddleOf(gOnOffButton);
	double			theColors[5][3];
	unsigned int	i;
	NSUInteger		theAppearance;
	NSArray			*theNames	= @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua];

	printf("10.  An on/off button\n");
	gStep = "an on/off button";
	for (theAppearance = 0; theAppearance < 2; theAppearance++)
	{
		[NSApp setAppearance:[NSAppearance appearanceNamed:[theNames objectAtIndex:theAppearance]]];
		RunFor(0.3);
		PutPointer(thePoint);
		for (i = 0; i < 5; i++)	//	off, on, off, on, off
		{
			CHECK(gTarget->itsOnFlag == (i % 2 == 1), @"after %u presses it is %s", i, (i % 2 == 1 ? "on" : "off"));
			CHECK([gOnOffButton state] == (i % 2 == 1 ? NSControlStateValueOn : NSControlStateValueOff), @"and the button shows it");
			CHECK([[gOnOffButton title] isEqualToString:(i % 2 == 1 ? @"Turn It Off" : @"Turn It On")], @"and says what the next press does (“%@”)", [gOnOffButton title]);
			CHECK(TimeUntil((i % 2 == 1 ? @"Turns the test's flag off again." : @"Turns the test's flag on. Press it again to turn it off."), 2.5) >= 0.0,
				@"and explains it (%@)", Shown());
			MeanColor(gOnOffButton, theColors[i]);
			if (i == 1 || i == 2)
				WritePicture(aPictureFolder, [NSString stringWithFormat:@"on-off-button-%@-%@.png", (i == 1 ? @"on" : @"off"), (theAppearance == 0 ? @"light" : @"dark")]);
			if (i < 4)
			{
				Click(gWindow, thePoint);
				thePoint.x += (i % 2 == 0 ? 6.0 : -6.0);
				PutPointer(thePoint);
			}
		}
		printf("    its color in %s:  off (%.0f, %.0f, %.0f), on (%.0f, %.0f, %.0f)\n", (theAppearance == 0 ? "light" : "dark"),
			theColors[0][0], theColors[0][1], theColors[0][2], theColors[1][0], theColors[1][1], theColors[1][2]);
		CHECK(fabs(theColors[0][0] - theColors[1][0]) + fabs(theColors[0][1] - theColors[1][1]) + fabs(theColors[0][2] - theColors[1][2]) > 90.0,
			@"on, the button has another color than off");
		for (i = 2; i < 5; i++)
			CHECK(fabs(theColors[i][0] - theColors[i - 2][0]) + fabs(theColors[i][1] - theColors[i - 2][1]) + fabs(theColors[i][2] - theColors[i - 2][2]) < 15.0,
				@"and after another two presses the same as before");
	}
	[NSApp setAppearance:nil];
	PutPointer(EmptyPoint());
	RunFor(0.15);
}


#pragma mark -
#pragma mark 11.  the cost, and a program that is hidden

static double ProcessorTime(void)
{
	struct rusage	theUsage;

	getrusage(RUSAGE_SELF, &theUsage);
	return (double) theUsage.ru_utime.tv_sec + 1e-6 * (double) theUsage.ru_utime.tv_usec
		 + (double) theUsage.ru_stime.tv_sec + 1e-6 * (double) theUsage.ru_stime.tv_usec;
}

static void TestCost(void)
{
	double			theOn,
					theOff,
					theStart;
	unsigned int	i;

	printf("11.  The cost, and a program that is hidden\n");
	gStep = "the cost";
	PutPointer(MiddleOf(gTable));
	RunFor(1.0);
	theStart = Now();
	for (i = 0; i < 200; i++)
		(void) [Explainer() explanationAtPoint:MiddleOf(gTable) controlFrame:NULL];
	printf("    finding the control under the pointer takes %.3f ms\n", 1000.0 * (Now() - theStart) / 200.0);
	theStart	= ProcessorTime();
	RunFor(3.0);
	theOn		= (ProcessorTime() - theStart) / 3.0;
	[Explainer() setOn:false];
	RunFor(0.3);
	theStart	= ProcessorTime();
	RunFor(3.0);
	theOff		= (ProcessorTime() - theStart) / 3.0;
	[Explainer() setOn:true];
	printf("    with the explanations on the program takes %.1f%% of one processor core at rest, and off %.1f%%\n", 100.0 * theOn, 100.0 * theOff);
	CHECK(theOn - theOff < 0.05, @"the explanations take less than a twentieth of one processor core (%.1f%%)", 100.0 * (theOn - theOff));

	gStep = "a hidden program";
	PutPointer(MiddleOf(gButton));
	CHECK(TimeUntil([[gControls objectAtIndex:0] itsText], 2.5) >= 0.0, @"the button explains itself (%@)", Shown());
	[NSApp hide:nil];
	CHECK(WaitFor(^bool{ return [Explainer() shownExplanation] == nil; }, 2.0), @"a program that is hidden explains nothing (%@)", Shown());
}


#pragma mark -
#pragma mark 12.  a window on a small screen

static void TestWindowsOnScreen(void)
{
	//	FrameInRoom() with numbers, for a screen of 1024 × 768 points with a menu bar and a Dock, and for one that
	//	stands to the left of the first.  Then FitWindowOnScreen() with windows, on this Mac's own screen.
	const NSRect	theRoom		= NSMakeRect(0.0, 60.0, 1024.0, 677.0),
					theOther	= NSMakeRect(-1920.0, 0.0, 1920.0, 1055.0),
					theNone		= NSZeroRect;
	const struct
	{
		NSRect		itsRoom,
					itsFrame;
		NSSize		itsMinSize;
		NSRect		itsPlace;
		const char	*itsWhat;
	}				theCases[]	=
	{
		{theRoom,	{{100.0, 100.0},	{400.0, 300.0}},	{400.0, 300.0},		{{100.0, 100.0},	{400.0, 300.0}},	"one that fits stays"},
		{theRoom,	{{0.0, 60.0},		{1024.0, 677.0}},	{400.0, 300.0},		{{0.0, 60.0},		{1024.0, 677.0}},	"one as large as the room stays"},
		{theRoom,	{{-50.0, 100.0},	{400.0, 300.0}},	{400.0, 300.0},		{{0.0, 100.0},		{400.0, 300.0}},	"one over the left edge moves in"},
		{theRoom,	{{900.0, 100.0},	{400.0, 300.0}},	{400.0, 300.0},		{{624.0, 100.0},	{400.0, 300.0}},	"and over the right edge"},
		{theRoom,	{{100.0, 0.0},		{400.0, 300.0}},	{400.0, 300.0},		{{100.0, 60.0},		{400.0, 300.0}},	"and over the Dock"},
		{theRoom,	{{100.0, 600.0},	{400.0, 300.0}},	{400.0, 300.0},		{{100.0, 437.0},	{400.0, 300.0}},	"and over the menu bar"},
		{theRoom,	{{5000.0, 5000.0},	{400.0, 300.0}},	{400.0, 300.0},		{{624.0, 437.0},	{400.0, 300.0}},	"one far away comes back"},
		{theRoom,	{{100.0, 60.0},		{400.0, 900.0}},	{400.0, 480.0},		{{100.0, 60.0},		{400.0, 677.0}},	"one too high becomes as high as the room"},
		{theRoom,	{{100.0, 0.0},		{400.0, 700.0}},	{400.0, 480.0},		{{100.0, 60.0},		{400.0, 677.0}},	"and so does one that sticks out below"},
		{theRoom,	{{100.0, 60.0},		{400.0, 900.0}},	{400.0, 800.0},		{{100.0, -63.0},	{400.0, 800.0}},	"one that can't be so low shows its title bar"},
		{theRoom,	{{100.0, 100.0},	{1200.0, 300.0}},	{800.0, 300.0},		{{0.0, 100.0},		{1024.0, 300.0}},	"one too wide becomes as wide as the room"},
		{theRoom,	{{100.0, 100.0},	{1200.0, 300.0}},	{1100.0, 300.0},	{{0.0, 100.0},		{1100.0, 300.0}},	"one that can't be so narrow shows its left edge"},
		{theOther,	{{-2000.0, 900.0},	{400.0, 300.0}},	{400.0, 300.0},		{{-1920.0, 755.0},	{400.0, 300.0}},	"on a screen to the left it stays there"},
		{theNone,	{{-2000.0, 900.0},	{400.0, 300.0}},	{400.0, 300.0},		{{-2000.0, 900.0},	{400.0, 300.0}},	"without a screen it stays as it is"}
	};
	NSRect			theFrame,
					theScreen	= [[NSScreen mainScreen] visibleFrame];
	NSWindow		*theWindow;
	size_t			i;

	printf("12.  A window on a small screen\n");
	gStep = "a window on a small screen";
	for (i = 0; i < sizeof(theCases) / sizeof(theCases[0]); i++)
	{
		theFrame = FrameInRoom(theCases[i].itsFrame, theCases[i].itsMinSize, theCases[i].itsRoom);
		CHECK(NSEqualRects(theFrame, theCases[i].itsPlace), @"%s (%@ of %@)", theCases[i].itsWhat, NSStringFromRect(theFrame), NSStringFromRect(theCases[i].itsPlace));
		CHECK(NSEqualRects(FrameInRoom(theFrame, theCases[i].itsMinSize, theCases[i].itsRoom), theFrame), @"%s, and stays there", theCases[i].itsWhat);
	}

	//	A window that the user can resize, larger than the screen and then small, half below its edge
	theWindow = [[NSWindow alloc] initWithContentRect:NSMakeRect(0.0, 0.0, 300.0, 200.0)
						styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable) backing:NSBackingStoreBuffered defer:YES];
	[theWindow setReleasedWhenClosed:NO];
	[theWindow setContentMinSize:NSMakeSize(300.0, 200.0)];
	[theWindow setFrame:NSMakeRect(NSMinX(theScreen) - 40.0, NSMinY(theScreen) - 200.0, NSWidth(theScreen) + 300.0, NSHeight(theScreen) + 500.0) display:NO];
	FitWindowOnScreen(theWindow);
	CHECK(NSEqualRects([theWindow frame], theScreen), @"a window larger than the screen becomes as large as its room (%@ of %@)", NSStringFromRect([theWindow frame]), NSStringFromRect(theScreen));
	[theWindow setContentMinSize:NSMakeSize(300.0, NSHeight(theScreen) + 100.0)];
	FitWindowOnScreen(theWindow);
	CHECK(NSMaxY([theWindow frame]) == NSMaxY(theScreen) && NSHeight([[theWindow contentView] frame]) >= NSHeight(theScreen) + 99.0,
		@"but not smaller than it may be, with its title bar in sight (%@)", NSStringFromRect([theWindow frame]));
	[theWindow setContentMinSize:NSMakeSize(300.0, 200.0)];
	theFrame = NSMakeRect(NSMidX(theScreen), NSMinY(theScreen) - 120.0, 340.0, 260.0);
	[theWindow setFrame:theFrame display:NO];
	FitWindowOnScreen(theWindow);
	theFrame.origin.y = NSMinY(theScreen);
	CHECK(NSEqualRects([theWindow frame], theFrame), @"one that sticks out below moves up (%@ of %@)", NSStringFromRect([theWindow frame]), NSStringFromRect(theFrame));
	FitWindowOnScreen(theWindow);
	CHECK(NSEqualRects([theWindow frame], theFrame), @"and stays there (%@)", NSStringFromRect([theWindow frame]));

	//	One whose size the user can't change keeps it.
	theWindow = [[NSWindow alloc] initWithContentRect:NSMakeRect(0.0, 0.0, 320.0, NSHeight(theScreen) + 60.0)
						styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable) backing:NSBackingStoreBuffered defer:YES];
	[theWindow setReleasedWhenClosed:NO];
	theFrame = [theWindow frame];
	FitWindowOnScreen(theWindow);
	CHECK(NSEqualSizes([theWindow frame].size, theFrame.size) && NSMaxY([theWindow frame]) == NSMaxY(theScreen), @"one whose size is fixed keeps it, with its title bar in sight (%@)",
		NSStringFromRect([theWindow frame]));
}

static void TestScrollingContents(void)
{
	//	ScrollingSize() with numbers, for a scroll bar that always shows and for one that lies over the contents.
	//	Then a scroll view of that size shows the whole width wherever the room has it, and the whole height.
	const CGFloat	theBar	= [NSScroller scrollerWidthForControlSize:NSControlSizeRegular scrollerStyle:NSScrollerStyleLegacy];
	const NSSize	theRoom	= {1016.0, 649.0};
	const struct
	{
		NSSize		itsWhole,
					itsSize,		//	with a bar that always shows
					itsOtherSize;	//	with one that comes and goes
		const char	*itsWhat;
	}				theCases[]	=
	{
		{{512.0, 548.0},			{512.0, 548.0},				{512.0, 548.0},		"contents that fit keep their size"},
		{{1016.0, 649.0},			{1016.0, 649.0},			{1016.0, 649.0},	"and so do those as large as the room"},
		{{512.0, 705.0},			{512.0 + theBar, 649.0},	{512.0, 649.0},		"those too high are as high as the room, with a bar beside them"},
		{{1016.0 - theBar, 705.0},	{1016.0, 649.0},			{1016.0 - theBar, 649.0},	"also where the bar just has the room"},
		{{1010.0, 705.0},			{1016.0, 649.0},			{1010.0, 649.0},	"where it hasn't, they scroll both ways"},
		{{1472.0, 500.0},			{1016.0, 500.0 + theBar},	{1016.0, 500.0},	"those too wide are as wide as the room, with a bar below them"},
		{{1472.0, 640.0},			{1016.0, 649.0},			{1016.0, 640.0},	"where it hasn't the room, they scroll both ways too"},
		{{1472.0, 992.0},			{1016.0, 649.0},			{1016.0, 649.0},	"those too large are as large as the room"}
	};
	NSScrollView	*theScroll;
	NSView			*theDocument;
	NSSize			theSize,
					theClip;
	size_t			i;
	int				j;

	printf("13.  Contents that scroll on a small screen\n");
	gStep = "contents that scroll";
	CHECK(theBar > 4.0 && theBar < 40.0, @"a bar that always shows is %g points wide", theBar);
	CHECK(ScrollBarWidth() == ([NSScroller preferredScrollerStyle] == NSScrollerStyleLegacy ? theBar : 0.0), @"on this Mac it takes %g", ScrollBarWidth());
	for (i = 0; i < sizeof(theCases) / sizeof(theCases[0]); i++)
		for (j = 0; j < 2; j++)
		{
			theSize = ScrollingSize(theCases[i].itsWhole, theRoom, (j == 0 ? theBar : 0.0));
			CHECK(NSEqualSizes(theSize, (j == 0 ? theCases[i].itsSize : theCases[i].itsOtherSize)), @"%s (%@)", theCases[i].itsWhat, NSStringFromSize(theSize));
			CHECK(theSize.width <= theRoom.width && theSize.height <= theRoom.height, @"%s, within the room", theCases[i].itsWhat);

			theScroll	= [[NSScrollView alloc] initWithFrame:(NSRect){NSZeroPoint, theSize}];
			theDocument	= [[NSView alloc] initWithFrame:(NSRect){NSZeroPoint, theCases[i].itsWhole}];
			[theScroll setScrollerStyle:(j == 0 ? NSScrollerStyleLegacy : NSScrollerStyleOverlay)];
			[theScroll setHasVerticalScroller:YES];
			[theScroll setHasHorizontalScroller:YES];
			[theScroll setAutohidesScrollers:YES];
			[theScroll setBorderType:NSNoBorder];
			[theScroll setDocumentView:theDocument];
			[theScroll tile];
			theClip		= [[theScroll contentView] bounds].size;
			if (theCases[i].itsWhole.width + (j == 0 && theCases[i].itsWhole.height > theRoom.height ? theBar : 0.0) <= theRoom.width)
				CHECK(theClip.width >= theCases[i].itsWhole.width, @"%s:  nothing scrolls sideways (%g of %g points show)", theCases[i].itsWhat,
					theClip.width, theCases[i].itsWhole.width);
			if (theCases[i].itsWhole.height + (j == 0 && theCases[i].itsWhole.width > theRoom.width ? theBar : 0.0) <= theRoom.height)
				CHECK(theClip.height >= theCases[i].itsWhole.height, @"%s:  nothing scrolls down (%g of %g points show)", theCases[i].itsWhat,
					theClip.height, theCases[i].itsWhole.height);
		}
}


#pragma mark -
#pragma mark 14.  two fingers on a trackpad

//	Takes the wheel itself, as the program's main view, its maps and the Deep Field's picture do.  So each step of the fingers
//	comes to it, and each of those by which the Mac goes on once they have lifted.  (Of the steps on a list the program sees
//	only the first.  The Mac does the rest by itself.)
@interface WheelView : NSView
{
	@public
	double			itsPlace;			//	how far the steps have moved it, in points
	unsigned int	itsNumOwnSteps;		//	how many of them the Mac made by itself
}
@end
@implementation WheelView
- (void)scrollWheel:(NSEvent *)anEvent
{
	itsPlace -= [anEvent scrollingDeltaY];
	if ([anEvent momentumPhase] != NSEventPhaseNone)
		itsNumOwnSteps++;
}
- (void)drawRect:(NSRect)aRect
{
	(void) aRect;
	[[NSColor systemTealColor] setFill];
	NSRectFill([self bounds]);
}
@end

typedef struct
{
	double	itsTime,
			itsPlace;		//	how far the contents have moved, in points
	bool	itsFirstFlag,	//	does what lies under the fingers explain itself?
			itsSecondFlag,	//	does what the pointer goes to?
			itsModeFlag;	//	is the run loop in the mode in which it follows the mouse over a button or a menu?
} FingerMoment;

static NSString		*gFingers		= nil;	//	the folder where trackpad.m waits to be asked
static FingerMoment	gMoments[6000];
static unsigned int	gNumMoments		= 0;
static double		gPointerTime	= -1.0,	//	when the pointer went to its second place
					gLastMove		= -1.0;	//	when the contents moved last

static bool FingersHaveLifted(void)
{
	return [[NSFileManager defaultManager] fileExistsAtPath:[gFingers stringByAppendingPathComponent:@"fingers.lifted"]];
}

//	Has the fingers do what trackpad.m reads in someSteps, and notes in each hundredth of a second how far that has moved the
//	contents, and what explains itself.  If aPoint isn't (0, 0), the pointer goes there as soon as aRunOnFlag says that the
//	contents run on by themselves.  A timer does all this, since the Mac may come back to the test only when they have come
//	to rest.  Gives the tool's answer:  0, 3 where the Mac doesn't let it scroll, or -1 if none came.
static int MoveFingers(NSString *someSteps, double (^aPlace)(void), NSString *aText, bool (^aRunOnFlag)(void), NSPoint aPoint, NSString *aSecondText)
{
	NSFileManager	*theFiles	= [NSFileManager defaultManager];
	NSString		*theAnswer	= [gFingers stringByAppendingPathComponent:@"fingers.done"],
					*theText;
	NSTimer			*theTimer;
	double			theAnswerTime;

	gNumMoments		= 0;
	gPointerTime	= -1.0;
	gLastMove		= -1.0;
	[theFiles removeItemAtPath:theAnswer error:NULL];
	[theFiles removeItemAtPath:[gFingers stringByAppendingPathComponent:@"fingers.lifted"] error:NULL];
	theTimer = [NSTimer timerWithTimeInterval:0.01 repeats:YES block:^(NSTimer *aTimer)
	{
		FingerMoment	theMoment;

		(void) aTimer;
		theMoment.itsTime		= Now();
		theMoment.itsPlace		= aPlace();
		theMoment.itsFirstFlag	= [[Explainer() shownExplanation] isEqualToString:aText];
		theMoment.itsSecondFlag	= (aSecondText != nil && [[Explainer() shownExplanation] isEqualToString:aSecondText]);
		theMoment.itsModeFlag	= [[[NSRunLoop currentRunLoop] currentMode] isEqualToString:NSEventTrackingRunLoopMode];
		if (gNumMoments > 0 && theMoment.itsPlace != gMoments[gNumMoments - 1].itsPlace)
			gLastMove = theMoment.itsTime;
		if (gNumMoments < sizeof(gMoments) / sizeof(gMoments[0]))
			gMoments[gNumMoments++] = theMoment;

		if (gPointerTime < 0.0 && ! NSEqualPoints(aPoint, NSZeroPoint) && aRunOnFlag())
		{
			PutPointer(aPoint);
			gPointerTime = Now();
		}
	}];
	[[NSRunLoop mainRunLoop] addTimer:theTimer forMode:NSRunLoopCommonModes];
	[someSteps writeToFile:[gFingers stringByAppendingPathComponent:@"fingers.scroll"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
	(void) WaitFor(^bool{ return [theFiles fileExistsAtPath:theAnswer]; }, 30.0);
	theAnswerTime = Now();
	(void) WaitFor(^bool{ return Now() >= fmax(theAnswerTime, fmax(gLastMove, gPointerTime)) + 1.0; }, 10.0);	//	until the contents have come to rest
	[theTimer invalidate];

	theText = [NSString stringWithContentsOfFile:theAnswer encoding:NSUTF8StringEncoding error:NULL];
	return (theText != nil ? [theText intValue] : -1);
}

static unsigned int NumLooks(bool aSecondFlag, double aFirstTime, double aLastTime, unsigned int *aNumAll)	//	at which it explained itself
{
	unsigned int	i,
					theNumShown	= 0;

	*aNumAll = 0;
	for (i = 0; i < gNumMoments; i++)
		if (gMoments[i].itsTime >= aFirstTime && gMoments[i].itsTime <= aLastTime)
		{
			(*aNumAll)++;
			if (aSecondFlag ? gMoments[i].itsSecondFlag : gMoments[i].itsFirstFlag)
				theNumShown++;
		}
	return theNumShown;
}

//	The pointer went to another place while the contents ran on by themselves.  Did what lies there explain itself as soon as it
//	always does, and did it stay so to the end?
static void CheckMeanwhile(const char *aWhere, double aTimeToRunOn)
{
	unsigned int	i,
					theNumAll,
					theNumShown,
					theNumInMode	= 0;
	double			theTime			= -1.0;

	CHECK(gPointerTime >= 0.0, @"%s:  the contents run on once the fingers have lifted", aWhere);
	if (gPointerTime < 0.0)
		return;
	for (i = 0; i < gNumMoments; i++)
	{
		if (gMoments[i].itsModeFlag)
			theNumInMode++;
		if (theTime < 0.0 && gMoments[i].itsTime > gPointerTime && gMoments[i].itsSecondFlag)
			theTime = gMoments[i].itsTime - gPointerTime;
	}
	printf("    %s:  they ran on for another %.2f s, and the explanation came after %.3f s (%u looks, %u of them in the mode that follows the mouse)\n",
		aWhere, gLastMove - gPointerTime, theTime, gNumMoments, theNumInMode);
	CHECK(gLastMove - gPointerTime >= aTimeToRunOn, @"%s:  they still run on for a while (%.2f s)", aWhere, gLastMove - gPointerTime);
	CHECK(theTime >= 0.47 && theTime <= 1.0, @"%s:  the explanation comes after half a second all the same (%.3f)", aWhere, theTime);
	if (theTime >= 0.0)
	{
		theNumShown = NumLooks(true, gPointerTime + theTime, Now(), &theNumAll);
		CHECK(theNumShown == theNumAll, @"%s:  and it stays (at %u of %u looks)", aWhere, theNumShown, theNumAll);
	}
}

extern bool	gOldWheel,
			gOldHeld;

static void TestSpeeds(void)	//	(the experiment)
{
	NSScrollView	*theScroll	= [gTable enclosingScrollView];
	NSClipView		*theClip	= [theScroll contentView];
	static const char * const	theFlicks[]	= {"20 30 30 30 30 30", "40 60 60 60 60 60", "100 150 150 150 150 150", "200 400 400 400 400 400"};
	size_t			i;

	for (i = 0; i < 4; i++)
	{
		__block double	theLifted		= -1.0,
						thePlaceThen	= 0.0;
		const double	theStart		= Now(),
						theFirstPlace	= [theClip bounds].origin.y;
		unsigned int	j;
		NSMutableString	*theSeries	= [NSMutableString string];
		int				theStatus;

		PutPointer(MiddleOf(theScroll));
		theStatus = MoveFingers(@(theFlicks[i]), ^double
		{
			if (theLifted < 0.0 && Now() > theStart + 0.03 && FingersHaveLifted())
			{
				theLifted		= Now();
				thePlaceThen	= [theClip bounds].origin.y;
			}
			return [theClip bounds].origin.y;
		}, @"", nil, NSZeroPoint, nil);
		for (j = 1; j < gNumMoments; j++)
			if (gMoments[j].itsPlace != gMoments[j - 1].itsPlace)
				[theSeries appendFormat:@" %.0f:%.0f", 1000.0*(gMoments[j].itsTime - theStart), gMoments[j].itsPlace - theFirstPlace];
		printf("    speed %s:  %d, lifted after %.3f s at %.0f points, and ran on for %.2f s and %.0f points\n      %s\n", theFlicks[i], theStatus,
			theLifted - theStart, thePlaceThen - theFirstPlace, gLastMove - theLifted, [theClip bounds].origin.y - thePlaceThen, [theSeries UTF8String]);
	}
}

static void TestFingers(void)
{
	NSScrollView	*theScroll		= [gTable enclosingScrollView];
	NSClipView		*theClip		= [theScroll contentView];
	WheelView		*theWheel		= [[WheelView alloc] initWithFrame:NSMakeRect(168.0, 12.0, 64.0, 46.0)];
	NSString		*theListText	= [theScroll explanation],
					*theButtonText	= [gButton explanation],
					*theWheelText	= @"Takes the wheel itself, as the program's pictures do.";
	double			(^theListPlace)(void)	= ^double{ return [theClip bounds].origin.y; },
					(^theWheelPlace)(void)	= ^double{ return theWheel->itsPlace; };
	bool			(^theListFlag)(void)	= ^bool{ return FingersHaveLifted(); },
					(^theWheelFlag)(void)	= ^bool{ return theWheel->itsNumOwnSteps >= 2; };
	NSString * const	theFlick	= @"40 100 200 300 300 300";	//	for a list, which runs on by itself
	NSMutableString	*theOtherFlick	= [NSMutableString stringWithString:@"10 10 10 10 10 10 10 10 /"];
	NSPoint			thePoint		= MiddleOf(theScroll),
					theOtherPoint	= NSMakePoint(thePoint.x + 30.0, thePoint.y - 20.0);
	double			theTime;
	unsigned int	i,
					theNumAll,
					theNumShown;
	int				theStatus;

	printf("14.  Two fingers on a trackpad\n");
	printf("    (the scroll bars show %s)\n", ([NSScroller preferredScrollerStyle] == NSScrollerStyleLegacy ? "always" : "only while one scrolls"));
	gStep = "two fingers on a trackpad";
	if (gFingers == nil)
	{
		printf("    note:  without --fingers <folder> this part makes no checks\n");
		return;
	}
	for (i = 0; i < 90; i++)	//	a second and a half at least, slower and slower
		[theOtherFlick appendFormat:@" %u", 10 - i / 10];

	//	The part on the cost has hidden the program.
	[NSApp unhide:nil];
	[NSApp activateIgnoringOtherApps:YES];
	[gWindow makeKeyAndOrderFront:nil];
	CHECK(WaitFor(^bool{ return [NSApp isActive] && ! [NSApp isHidden] && [gWindow isKeyWindow]; }, 5.0), @"the program is in front again");
	gNumRows = 4000;
	[gTable reloadData];
	[gTable scrollRowToVisible:0];
	[theWheel setExplanation:theWheelText];
	[[gWindow contentView] addSubview:theWheel];

	//	Fingers that only rest there, and lift again
	PutPointer(EmptyPoint());
	RunFor(0.3);
	PutPointer(thePoint);
	CHECK(TimeUntil(theListText, 2.5) >= 0.47, @"the list explains itself (%@)", Shown());
	theStatus = MoveFingers(@" ", theListPlace, theListText, nil, NSZeroPoint, nil);
	if (theStatus == 3)
		printf("    note:  this Mac doesn't let a tool scroll as fingers on a trackpad do\n");
	else
	{
		CHECK(theStatus == 0, @"the tool that moves the fingers answers (%d)", theStatus);
		theNumShown = NumLooks(false, 0.0, Now(), &theNumAll);
		CHECK(theNumShown == theNumAll && theNumAll > 50, @"fingers that only rest on the trackpad hide nothing (it shows at %u of %u looks)", theNumShown, theNumAll);

		//	A flick, while the pointer rests on the list
		gStep = "a flick on a trackpad";
		theStatus = MoveFingers(theFlick, theListPlace, theListText, nil, NSZeroPoint, nil);
		CHECK(theStatus == 0, @"the tool answers after a flick too (%d)", theStatus);
		CHECK(gMoments[gNumMoments - 1].itsPlace - gMoments[0].itsPlace >= 1000.0, @"the flick scrolls the list (from %g to %g points)",
			gMoments[0].itsPlace, gMoments[gNumMoments - 1].itsPlace);
		for (i = theNumShown = 0; i < gNumMoments; i++)
			if (gMoments[i].itsPlace - gMoments[0].itsPlace >= 500.0 && gMoments[i].itsFirstFlag)
				theNumShown++;
		CHECK(theNumShown == 0, @"a scroll hides the list's explanation, and it stays away while the pointer rests (it shows at %u of %u looks)", theNumShown, gNumMoments);
		thePoint.x += 6.0;
		PutPointer(thePoint);
		theTime = TimeUntil(theListText, 2.5);
		CHECK(theTime >= 0.47, @"it comes back once the pointer moves (%.3f seconds, %@)", theTime, Shown());

		//	A flick, and then the pointer goes to a button while the list still runs on
		gStep = "a button while a list runs on";
		theStatus = MoveFingers(theFlick, theListPlace, theListText, theListFlag, MiddleOf(gButton), theButtonText);
		CHECK(theStatus == 0, @"the tool answers after the second flick (%d)", theStatus);
		CheckMeanwhile("a button while a list runs on", 0.2);

		//	A flick, and then the pointer moves on the list itself
		gStep = "a list that runs on";
		PutPointer(thePoint);
		CHECK(TimeUntil(theListText, 2.5) >= 0.47, @"the list explains itself again (%@)", Shown());
		theStatus = MoveFingers(theFlick, theListPlace, theListText, theListFlag, theOtherPoint, theListText);
		CHECK(theStatus == 0, @"the tool answers after the third flick (%d)", theStatus);
		CheckMeanwhile("a list that runs on", 0.2);

		//	The same where each step comes to the program
		gStep = "a button while a picture runs on";
		PutPointer(MiddleOf(theWheel));
		CHECK(TimeUntil(theWheelText, 2.5) >= 0.47, @"what takes the wheel itself explains itself too (%@)", Shown());
		theStatus = MoveFingers(theOtherFlick, theWheelPlace, theWheelText, theWheelFlag, MiddleOf(gButton), theButtonText);
		CHECK(theStatus == 0, @"the tool answers after the fourth flick (%d)", theStatus);
		CHECK(theWheel->itsPlace >= 400.0, @"each step comes to it (%u of them by themselves, %g points in all)", theWheel->itsNumOwnSteps, theWheel->itsPlace);
		CheckMeanwhile("a button while a picture runs on", 1.1);
		if ( ! gOldWheel && ! gOldHeld)
			TestSpeeds();
	}

	printf("    (then the scroll bars show %s)\n", ([NSScroller preferredScrollerStyle] == NSScrollerStyleLegacy ? "always" : "only while one scrolls"));
	[theWheel removeFromSuperview];
	gNumRows = NUM_ROWS;
	[gTable reloadData];
	[gTable scrollRowToVisible:0];
	PutPointer(EmptyPoint());
	RunFor(0.15);
}


#pragma mark -

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSString	*thePictures	= nil,
					*theDomain		= [[NSBundle mainBundle] bundleIdentifier];
		bool		theTabKeyFlag	= false,
					theOnlyFlag		= false;
		int			i;

		for (i = 1; i < argc; i++)
		{
			if (strcmp(argv[i], "--pictures") == 0 && i + 1 < argc)
				thePictures = @(argv[++i]);
			else
			if (strcmp(argv[i], "--fingers") == 0 && i + 1 < argc)
				gFingers = @(argv[++i]);
			else
			if (strcmp(argv[i], "--only-fingers") == 0)
				theOnlyFlag = true;
			else
			if (strcmp(argv[i], "--old-wheel") == 0)
				gOldWheel = true;
			else
			if (strcmp(argv[i], "--old-held") == 0)
				gOldHeld = true;
			else
			if (strcmp(argv[i], "--tab-key") == 0)
				theTabKeyFlag = true;
			else
			{
				printf("usage:  test-explainer [--pictures <folder>] [--fingers <folder>] [--tab-key]\n");
				return 2;
			}
		}
		if (theDomain == nil)
			theDomain = [[NSProcessInfo processInfo] processName];
		setvbuf(stdout, NULL, _IOLBF, 0);

		[[NSUserDefaults standardUserDefaults] removePersistentDomainForName:theDomain];
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
		[NSApp finishLaunching];

		printf("The hover explanations on a Mac\n");
		for (NSScreen *theScreen in [NSScreen screens])
			printf("    a screen %s, of which windows may take %s, %g pixels to a point\n", [NSStringFromRect([theScreen frame]) UTF8String],
				[NSStringFromRect([theScreen visibleFrame]) UTF8String], [theScreen backingScaleFactor]);
		if ([[NSScreen screens] count] == 0)
		{
			printf("    this Mac has no screen\n");
			return 4;
		}

		[NSApp activateIgnoringOtherApps:YES];
		if ( ! WaitFor(^bool{ return [NSApp isActive]; }, 3.0) )
		{
			[[NSRunningApplication currentApplication] activateWithOptions:NSApplicationActivateAllWindows];
			if ( ! WaitFor(^bool{ return [NSApp isActive]; }, 3.0) )
			{
				printf("    the test program didn't come to the front (in front is %s)\n",
					[[[[NSWorkspace sharedWorkspace] frontmostApplication] localizedName] UTF8String]);
				return 4;
			}
		}

		//	A test that hangs says where.
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(HANG_TIME * NSEC_PER_SEC)), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
			printf("    FAILED:  the test hangs at:  %s\n", gStep);
			fflush(stdout);
			_exit(1);
		});

		if (thePictures != nil)
			[[NSFileManager defaultManager] createDirectoryAtPath:thePictures withIntermediateDirectories:YES attributes:nil error:NULL];
		MakeWindow();
		[Explainer() start];

		if (theOnlyFlag)
		{
			printf("ONLY THE FINGERS, with the old way for the wheel:  %d, and for what is held:  %d\n", gOldWheel, gOldHeld);
			TestFingers();
		}
		else
		if (theTabKeyFlag)
			TestTabKey(true);
		else
		{
			TestStart();
			TestKinds(thePictures);
			TestComingBack();
			TestKey();
			TestTabKey(false);
			printf("6.  A popover, a sheet, an alert and a menu\n");
			TestPopover();
			TestSheet();
			TestAlert(thePictures);
			TestMessages();
			TestMenu(thePictures);
			TestCorners(thePictures);
			TestChoices(thePictures);
			TestHelpMenu();
			TestOnOffButton(thePictures);
			TestCost();
			TestWindowsOnScreen();
			TestScrollingContents();
			TestFingers();
		}

		[[NSUserDefaults standardUserDefaults] removePersistentDomainForName:theDomain];
		printf("hover explanations on a Mac:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures == 0 ? 0 : 1;
	}
}
