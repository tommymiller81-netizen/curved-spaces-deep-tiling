//	CurvedSpacesExplanationsTest.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).
//
//	Test 27 in "Read Me - Tests.txt", which runs in the program itself, on GitHub's Mac.  It does nothing
//	unless the program is started with the argument
//
//		-ExplanationsTestFolder <a folder>
//
//	(see support/ci/explanations.sh there).  Then, as a user would, it
//
//		-	opens every window, tab, form, sheet, popover and question of the program's own, and rests the
//			Mac's real pointer on every button, list and box in it, until that one's explanation shows:
//			its own text, one or two plain sentences, wholly on the screen, and not over the control;
//		-	opens every menu and goes through its items with the arrow keys, which explain themselves too;
//		-	clicks every on/off button twice.  The first click turns it on (or off), and its color or its
//			name shows that;  the second brings every setting, every window and the view back to what they
//			were.  Each click hides the explanation, and a move of the pointer brings it back.  The Deep Field
//			window also comes and goes while another window than the main one is in front (version 6.3.18);
//		-	gives a command another key in the Settings window, step by step;
//		-	writes notes, while the view stands still, keeps one for later and copies another, and goes back
//			to the view of the first (version 6.3.17);
//		-	lays the Deep Tiling panel out for screens too low for it, where its contents scroll;
//		-	makes every choice on the Preferences page, and looks for it in the program;
//		-	gives every window each size of buttons and letters that this page offers, while it's open and
//			before it opens, and writes a picture of it in dark and in light (version 6.3.18).
//
//	In every window, tab, form and popover, as it comes and with each on/off button pressed once, it looks
//	for what sticks out of its place, covers something else, is cut off or blurred (LayoutProblems()).  And it
//	counts how often the Mac lays out each window in a row, which has to come to an end soon (WatchLayouts()).
//
//	Meanwhile every request that the program makes of the internet stays in the test, which never answers
//	it:  so a download, a question to NED or a sky map's picture starts, shows itself and can be stopped.
//	Only the question whether a newer version is out gets an answer (version 6.3.16).
//
//	With -ExplanationsTestStage 2, at the next launch, which a copy of the program with a later version makes, it
//	finds the user's work and the choices as they were left, and tries the page's Back to the Usual Settings.
//
//	With -ExplanationsTestStage 3, on a larger screen with finer pixels, it does the same as at the first launch, and
//	writes pictures of the whole screen and of each of the Deep Tiling panel's tabs as well (version 6.3.18).
//
//	With -ExplanationsTestStage 4, on such a screen and a smaller one with coarser pixels beside it, it takes every window
//	from the one to the other and back.  Then the first screen goes away, as if it were unplugged, with all the windows
//	open on it.  With -ExplanationsTestStage 5, at the next launch, it opens them all again, whose saved places are on a
//	screen that isn't there (version 6.3.18).
//
//	It knows the controls from the windows themselves, not from a list, so that it finds a button that was
//	added without an explanation.  At the end it looks for controls that the pointer never touched.

#import "CurvedSpacesWindowController.h"
#import "CurvedSpacesAbout.h"
#import "CurvedSpacesControls.h"
#import "CurvedSpacesDeepField.h"
#import "CurvedSpacesExplainer.h"
#import "CurvedSpacesMapsWindow.h"
#import "CurvedSpacesMovieRecorder.h"
#import "CurvedSpacesNotebook.h"
#import "CurvedSpacesPreferences.h"
#import "CurvedSpacesRoundControls.h"
#import "CurvedSpacesSavedViews.h"
#import "CurvedSpacesSettings.h"
#import "CurvedSpacesVersions.h"
#import "CurvedSpacesVersionWatcher.h"
#import "GeometryGamesAppDelegateMac.h"
#import "GeometryGamesModel.h"
#import "GeometryGamesUtilities-Mac-iOS.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <Metal/Metal.h>
#import <WebKit/WebKit.h>
#import <objc/runtime.h>
#import <stdatomic.h>
#import <unistd.h>


//	What the test needs of CurvedSpacesWindowController.m and CurvedSpacesDeepField.m
//	beside what their headers have
@interface CurvedSpacesWindowController (ExplanationsTestNeeds)
- (NSDictionary *)currentSettings;
- (void)saveCurrentSpaceState;
- (bool)syntheticFieldShows;
- (bool)sideBySideShows;
- (void)showFillPopoverForSlot:(unsigned int)aSlot relativeToView:(NSView *)aView;
- (void)showSavedViewProblem:(NSString *)aTitle text:(NSString *)aText;
- (double)deepFieldMainFieldOfView;
- (void)deepFieldSetMainFieldOfView:(double)aFieldOfView;
- (void)layOutDeepTilingPanel;
- (CGFloat)panelFactor;
- (void)openSpaceWithSavedState:(NSString *)aFilePath;
- (void)applySettingInPlace:(NSString *)aKey value:(id)aValue;
- (NSDictionary *)contentsForSavedView;
- (bool)openSavedView:(NSDictionary *)aContents named:(NSString *)aName;
- (bool)motionIsHeld;
@end
@interface GeometryGamesAppDelegate (ExplanationsTestNeeds)	//	the commands in CurvedSpacesAppDelegate-Mac.m
- (void)commandSettings:(id)sender;
- (void)commandCheatSheet:(id)sender;
- (void)commandHoverExplanations:(id)sender;
- (void)commandWriteNote:(id)sender;
- (void)commandMyNotes:(id)sender;
- (void)commandAboutDeepTiling:(id)sender;
- (void)commandNewerVersion:(id)sender;
@end
@interface DeepFieldDownloadsController (ExplanationsTestNeeds)	//	what two kinds of its buttons do
- (void)download:(id)sender;
- (void)downloadSet:(id)sender;
@end
@interface DeepFieldWindowController (ExplanationsTestNeeds)
- (void)changeScaleAndNorth;
- (void)removeOpenedImage;
- (void)makeSkyCutout:(NSString *)aMap place:(NSString *)aPlace fieldOfView:(double)aFieldOfView
				width:(unsigned int)aWidth height:(unsigned int)aHeight;
@end

#define HANG_LIMIT		150.0	//	seconds without a sign of life, before the test gives up
#define REST_LIMIT		2.5		//	seconds to wait for an explanation (which the test sets to come after a quarter of one)
#define ITEM_LIMIT		5.0		//		and for that of a menu's item
#define SURPRISE_LIMIT	4.0		//	seconds that a question may show which the test hasn't asked for
#define MAX_DIFFERENCES	12		//	how many a failure names
#define MAX_LAYOUTS		30		//	how often the Mac may lay out a window in a row
#define NUM_CHANGES		90		//	how many of the last changes of places are kept

static CurvedSpacesWindowController	*gController	= nil;
static NSString						*gFolder		= nil,
									*gWhere			= @"the start";	//	the window, tab, menu or question being tested
static unsigned int					gNumChecks		= 0,
									gNumFailures	= 0,
									gNumRests		= 0,	//	on how many controls the pointer has rested
									gNumDimmed		= 0,	//		of them dimmed
									gNumItems		= 0,	//	how many menu items have explained themselves
									gNumPressed		= 0,	//	how many on/off buttons were pressed twice
									gNumLayouts		= 0,	//	how often a window's layout was looked through
									gFewestViews	= 0,	//	that a window had whose layout was looked through
									gNumRandomSteps	= 0;	//	how many sizes, tabs and scrolled places of windows were tried at random
static NSHashTable<NSView *>		*gVisited		= nil;	//	the controls that the pointer has rested on
static NSMutableSet<NSString *>		*gVisitedKinds	= nil;	//		and what they were (see KindOf()), for a window that makes its controls anew
static NSHashTable<NSWindow *>		*gClosedSheets	= nil;	//	those of TestSheetsInFront(), if they're still there:  the pointer visits others like them
static double						gLongestItem	= 0.0;	//	the longest time until a menu's item explained itself
static volatile double				gLastSign		= 0.0;	//	when the test last showed a sign of life
static atomic_uint					gNumRequests;			//	how many requests the program has made of the internet
static bool							gQuestionExpected	= false,	//	the test is waiting for a question, or answering it
									gSheetExpected		= false;	//		and the same for a sheet


#pragma mark checks, time and events

static double Now(void)
{
	return [[NSProcessInfo processInfo] systemUptime];
}

static void CheckThat(bool aPassed, NSString *aWhat)
{
	gNumChecks++;
	gLastSign = Now();
	if ( ! aPassed )
	{
		gNumFailures++;
		fprintf(stderr, "explanations:  FAILED:  %s:  %s\n", [gWhere UTF8String], [aWhat UTF8String]);
	}
}
#define CHECK(aCondition, ...)	CheckThat((aCondition), [NSString stringWithFormat:__VA_ARGS__])

static CurvedSpacesExplainer *Explainer(void)
{
	return [CurvedSpacesExplainer sharedExplainer];
}

//	Lets the program work for a while, as [NSApp run] does.
static void RunFor(double aSeconds)
{
	NSDate	*theEnd	= [NSDate dateWithTimeIntervalSinceNow:aSeconds];
	NSEvent	*theEvent;

	gLastSign = Now();
	while ((theEvent = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:theEnd inMode:NSDefaultRunLoopMode dequeue:YES]) != nil)
		[NSApp sendEvent:theEvent];
}

static bool WaitUntil(double aLimit, bool (^aCondition)(void))
{
	double	theStart	= Now();

	while ( ! aCondition() )
	{
		if (Now() - theStart > aLimit)
			return false;
		RunFor(0.02);
	}
	return true;
}

static bool IsBusy(void)	//	a tiling is being built
{
	return [[gController valueForKey:@"itsBusyFlag"] boolValue];
}

static NSUInteger	gScreen	= 0;	//	the one on which the test works:  the first, which has the menu bar, or the second

static NSScreen *TestScreen(void)
{
	return [[NSScreen screens] objectAtIndex:(gScreen < [[NSScreen screens] count] ? gScreen : 0)];
}

static NSRect ScreenRoom(void)	//	that screen without its menu bar and the Dock
{
	return [TestScreen() visibleFrame];
}

static void PutPointer(NSPoint aPoint)	//	a point of the screen, with y upwards
{
	CGFloat	theTop	= NSMaxY([[[NSScreen screens] objectAtIndex:0] frame]);

	(void) CGWarpMouseCursorPosition(CGPointMake(aPoint.x, theTop - aPoint.y));
}

static void PutPointerAway(void)	//	to a corner of the screen, where no control is
{
	PutPointer(NSMakePoint(NSMinX(ScreenRoom()) + 1.0, NSMinY(ScreenRoom()) + 1.0));
	RunFor(0.12);
}

static void PostMouse(NSEventType aType, NSWindow *aWindow, NSPoint aScreenPoint, NSInteger aClickCount)
{
	[NSApp postEvent:[NSEvent mouseEventWithType:aType location:[aWindow convertPointFromScreen:aScreenPoint] modifierFlags:0
						timestamp:Now() windowNumber:[aWindow windowNumber] context:nil eventNumber:0 clickCount:aClickCount
						pressure:(aType == NSEventTypeLeftMouseUp ? 0.0 : 1.0)] atStart:NO];
}

static void PostClicks(NSWindow *aWindow, NSPoint aScreenPoint, NSInteger aNumClicks)	//	2:  a double click
{
	//	The events wait in the queue, so that the button finds the mouse-up after the mouse-down.
	NSInteger	theClick;

	for (theClick = 1; theClick <= aNumClicks; theClick++)
	{
		PostMouse(NSEventTypeLeftMouseDown, aWindow, aScreenPoint, theClick);
		PostMouse(NSEventTypeLeftMouseUp, aWindow, aScreenPoint, theClick);
	}
}

static void PostClick(NSWindow *aWindow, NSPoint aScreenPoint)
{
	PostClicks(aWindow, aScreenPoint, 1);
}

static NSEvent *KeyEvent(unichar aCharacter, unsigned short aKeyCode, NSEventModifierFlags someFlags)
{
	NSString	*theCharacters	= [NSString stringWithCharacters:&aCharacter length:1];

	return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:someFlags timestamp:Now()
				windowNumber:[[NSApp keyWindow] windowNumber] context:nil characters:theCharacters
				charactersIgnoringModifiers:theCharacters isARepeat:NO keyCode:aKeyCode];
}

static void PressBackslash(void)
{
	[NSApp postEvent:KeyEvent('\\', 42, 0) atStart:NO];
	RunFor(0.15);
}

#pragma mark -
#pragma mark the internet

//	Takes every request that the program makes, and never answers, but for the program's latest version.
@interface ExplanationsTestNoInternet : NSURLProtocol
@end

static NSString	*gLatestVersion	= nil;	//	what the test says that it is, or nil for no answer

@implementation ExplanationsTestNoInternet

+ (BOOL)canInitWithRequest:(NSURLRequest *)aRequest
{
	return [[[[aRequest URL] scheme] lowercaseString] hasPrefix:@"http"];
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)aRequest
{
	return aRequest;
}

- (void)startLoading
{
	NSString	*theVersion;

	atomic_fetch_add(&gNumRequests, 1u);
	@synchronized ([ExplanationsTestNoInternet class])
	{
		theVersion = gLatestVersion;
	}
	if (theVersion == nil || ! [[[[self request] URL] lastPathComponent] isEqualToString:@"version.json"])
		return;
	[[self client] URLProtocol:self didReceiveResponse:[[NSHTTPURLResponse alloc] initWithURL:[[self request] URL] statusCode:200
			HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type": @"application/json"}] cacheStoragePolicy:NSURLCacheStorageNotAllowed];
	[[self client] URLProtocol:self didLoadData:[[NSString stringWithFormat:@"{\"version\":\"%@\"}", theVersion] dataUsingEncoding:NSUTF8StringEncoding]];
	[[self client] URLProtocolDidFinishLoading:self];
}

- (void)stopLoading
{
}

@end

static void StayOffline(void)
{
	//	Every session that the program makes from now on is one whose requests go to the class above.
	SEL				theSelectors[2]	= {@selector(defaultSessionConfiguration), @selector(ephemeralSessionConfiguration)};
	unsigned int	i;

	for (i = 0; i < 2; i++)
	{
		SEL							theSelector	= theSelectors[i];
		Method						theMethod	= class_getClassMethod([NSURLSessionConfiguration class], theSelector);
		NSURLSessionConfiguration	*(*theOld)(id, SEL)
												= (NSURLSessionConfiguration *(*)(id, SEL)) method_getImplementation(theMethod);

		(void) method_setImplementation(theMethod, imp_implementationWithBlock(^NSURLSessionConfiguration *(id aClass)
		{
			NSURLSessionConfiguration	*theConfiguration	= (*theOld)(aClass, theSelector);

			[theConfiguration setProtocolClasses:@[[ExplanationsTestNoInternet class]]];
			return theConfiguration;
		}));
	}
	(void) [NSURLProtocol registerClass:[ExplanationsTestNoInternet class]];	//	(for the session that all programs' parts share)
}

static void SetLatestVersion(NSString *aVersion)
{
	@synchronized ([ExplanationsTestNoInternet class])
	{
		gLatestVersion = [aVersion copy];
	}
}


#pragma mark -
#pragma mark the windows and their controls

static NSView *FrameViewOf(NSWindow *aWindow)
{
	return ([[aWindow contentView] superview] != nil ? [[aWindow contentView] superview] : [aWindow contentView]);
}

static NSRect ScreenFrame(NSView *aView, NSRect aRect)	//	aRect in the view's own coordinates
{
	return [[aView window] convertRectToScreen:[aView convertRect:aRect toView:nil]];
}

static NSString *PlainAppearance(void)	//	of the program's windows
{
	return [[NSApp effectiveAppearance] bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
}

static bool MacIsDark(void)	//	as System Settings has it for all programs
{
	return [[[NSUserDefaults standardUserDefaults] stringForKey:@"AppleInterfaceStyle"] isEqualToString:@"Dark"];
}

static bool LooksAsTheMac(void)
{
	return [PlainAppearance() isEqualToString:(MacIsDark() ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua)];
}

static NSWindow *PanelNow(void)				{ return [gController valueForKey:@"itsDeepTilingPanel"]; }
static DeepFieldWindowController *Field(void)	{ return [gController valueForKey:@"itsDeepField"]; }
static CurvedSpacesMapsWindowController *Maps(void)	{ return [gController valueForKey:@"itsMaps"]; }
static NSWindow *MainWindow(void)			{ return [gController valueForKey:@"itsWindow"]; }
static CurvedSpacesNotebook *Notebook(void)	{ return [CurvedSpacesNotebook sharedNotebook]; }

static NSString *OwnExplanation(NSView *aView)	//	a box of several lines has its scroll view's
{
	return [([aView isKindOfClass:[NSTextView class]] ? [aView enclosingScrollView] : aView) explanation];
}

static bool IsControl(NSView *aView)
{
	//	A button, a list, a box, a slider or a field to type in;  a label that names one ("Field of view:");
	//	and whatever else has been given an explanation, as a box of several lines and a picture may be.
	NSString	*theText;

	if ([aView isKindOfClass:[NSScroller class]])
		return false;
	if ([aView isKindOfClass:[NSImageView class]] || [aView isKindOfClass:[NSTextView class]])
		return OwnExplanation(aView) != nil;
	if ([aView isKindOfClass:[NSTextField class]])
	{
		theText = [(NSTextField *) aView stringValue];
		return [(NSTextField *) aView isEditable] || ([theText hasSuffix:@":"] && [theText length] <= 40) || [aView explanation] != nil;
	}
	if ([aView isKindOfClass:[NSControl class]])
		return true;
	return [aView explanation] != nil && ! [aView isKindOfClass:[NSScrollView class]] && ! [aView isKindOfClass:[NSTabView class]];
}

static void AddControls(NSView *aView, bool aHiddenTooFlag, NSMutableArray<NSView *> *someControls)
{
	if (aView == nil || ([aView isHidden] && ! aHiddenTooFlag) || [aView isKindOfClass:[WKWebView class]])
		return;
	if ([aView isKindOfClass:[NSTabView class]])
	{
		//	(not the views that macOS makes for the tabs themselves)
		for (NSTabViewItem *theItem in [(NSTabView *) aView tabViewItems])
			if (aHiddenTooFlag || theItem == [(NSTabView *) aView selectedTabViewItem])
				AddControls([theItem view], aHiddenTooFlag, someControls);
		return;
	}
	if (IsControl(aView))
		[someControls addObject:aView];
	if ([aView isKindOfClass:[NSControl class]])
		return;		//	(its parts:  a list's rows, a button's picture)
	for (NSView *theSubview in [aView subviews])
		AddControls(theSubview, aHiddenTooFlag, someControls);
}

static NSMutableArray<NSView *> *ControlsIn(NSView *aView)
{
	NSMutableArray<NSView *>	*theControls	= [NSMutableArray array];

	AddControls(aView, false, theControls);
	return theControls;
}

static NSString *LabelBeside(NSView *aView)	//	"Field of view:", if it has one
{
	NSString	*theLabel		= nil;
	CGFloat		theNearest		= 1.0e6,
				theDistance;
	NSRect		theFrame		= [aView frame],
				theLabelFrame;

	for (NSView *theNeighbor in [[aView superview] subviews])
	{
		if ( ! [theNeighbor isKindOfClass:[NSTextField class]] || theNeighbor == aView || ! [[(NSTextField *) theNeighbor stringValue] hasSuffix:@":"] )
			continue;
		theLabelFrame	= [theNeighbor frame];
		theDistance		= NSMinX(theFrame) - NSMinX(theLabelFrame);
		if (theDistance > 0.0 && theDistance < theNearest && fabs(NSMidY(theFrame) - NSMidY(theLabelFrame)) < 12.0)
		{
			theNearest	= theDistance;
			theLabel	= [(NSTextField *) theNeighbor stringValue];
		}
	}
	return theLabel;
}

static NSString *NameOf(NSView *aView)	//	for messages
{
	NSString	*theLabel	= LabelBeside(aView),
				*theKind	= NSStringFromClass([aView class]),
				*theText	= @"";

	if ([aView isKindOfClass:[NSPopUpButton class]])
		theText = [(NSPopUpButton *) aView title];
	else
	if ([aView isKindOfClass:[NSButton class]])
		theText = [(NSButton *) aView title];
	else
	if ([aView isKindOfClass:[NSTextField class]])
		theText = [(NSTextField *) aView stringValue];
	else
	if ([aView isKindOfClass:[NSTextView class]] || [aView isKindOfClass:[NSImageView class]])
		theText = OwnExplanation(aView);
	if ([theText length] > 60)
		theText = [[theText substringToIndex:60] stringByAppendingString:@"…"];
	return [NSString stringWithFormat:@"%@%@“%@”%@", (theLabel != nil && ! [theText hasSuffix:@":"] ? theLabel : @""),
		(theLabel != nil ? @" " : @""), theText, [NSString stringWithFormat:@" (%@)", theKind]];
}

static NSButton *ButtonTitled(NSView *aView, NSString *aTitle)
{
	for (NSView *theControl in ControlsIn(aView))
		if ([theControl isKindOfClass:[NSButton class]] && ! [theControl isKindOfClass:[NSPopUpButton class]]
		 && [[(NSButton *) theControl title] isEqualToString:aTitle])
		{
			return (NSButton *) theControl;
		}
	return nil;
}

static NSPopUpButton *ListLabeled(NSView *aView, NSString *aLabel)
{
	for (NSView *theControl in ControlsIn(aView))
		if ([theControl isKindOfClass:[NSPopUpButton class]] && [LabelBeside(theControl) isEqualToString:aLabel])
			return (NSPopUpButton *) theControl;
	return nil;
}

static NSButton *PlainButtonAt(NSWindow *aWindow, NSUInteger anIndex)	//	that button of the window (a list doesn't count), or nil
{
	NSUInteger	theNumber	= 0;

	for (NSView *theControl in ControlsIn([aWindow contentView]))
		if ([theControl isKindOfClass:[NSButton class]] && ! [theControl isKindOfClass:[NSPopUpButton class]])
			if (theNumber++ == anIndex)
				return (NSButton *) theControl;
	return nil;
}

static NSUInteger IndexOfButton(NSButton *aButton)	//	among the buttons of its window, or NSNotFound
{
	NSUInteger	theNumber	= 0;

	for (NSView *theControl in ControlsIn([[aButton window] contentView]))
		if ([theControl isKindOfClass:[NSButton class]] && ! [theControl isKindOfClass:[NSPopUpButton class]])
		{
			if (theControl == aButton)
				return theNumber;
			theNumber++;
		}
	return NSNotFound;
}

static NSString *KindOf(NSView *aView)
{
	//	The same for a control that a window has made anew:  the window, the class, the name and the explanation,
	//	without what changes meanwhile (the field in the Deep Field window's title, and what the explanation says of now)
	NSString	*theWindow		= [[[[aView window] title] componentsSeparatedByString:@":"] firstObject],
				*theExplanation	= [[OwnExplanation(aView) componentsSeparatedByString:@" Now "] firstObject];

	return [NSString stringWithFormat:@"%@ | %@ | %@", theWindow, NameOf(aView), theExplanation];
}

static NSString *WhatLiesAt(NSView *aView)	//	for messages:  what the pointer finds at the control's middle
{
	NSRect		theFrame	= ScreenFrame(aView, [aView bounds]);
	NSPoint		thePoint	= NSMakePoint(round(NSMidX(theFrame)), round(NSMidY(theFrame)));
	NSInteger	theNumber	= [NSWindow windowNumberAtPoint:thePoint belowWindowWithWindowNumber:0];
	NSWindow	*theWindow	= [NSApp windowWithWindowNumber:theNumber];
	NSView		*theHit		= [FrameViewOf(theWindow) hitTest:[theWindow convertPointFromScreen:thePoint]];

	return [NSString stringWithFormat:@"it's at %@ on the screen%@, where the window %ld, “%@” (%@), has a view of the class %@", NSStringFromRect(theFrame),
				([aView window] == nil ? @", in no window" : [[aView window] isVisible] ? @"" : @", in a window that is out of sight"),
				(long) theNumber, [theWindow title], NSStringFromClass([theWindow class]), NSStringFromClass([theHit class])];
}

//	The Downloads window makes its contents anew whenever something changes.  So a view that fills a window
//	stands for whatever fills that window at the time.
static NSWindow *WindowFilledBy(NSView *aView)
{
	return ([[aView window] contentView] == aView ? [aView window] : nil);
}

static NSView *ViewNow(NSView *aView, NSWindow *aWindow)	//	aWindow as WindowFilledBy() gave it at first
{
	return (aWindow != nil ? [aWindow contentView] : aView);
}

static void ChooseInList(NSPopUpButton *aList, NSInteger anIndex)
{
	[aList selectItemAtIndex:anIndex];
	(void) [NSApp sendAction:[aList action] to:[aList target] from:aList];
	RunFor(0.25);
	(void) WaitUntil(90.0, ^bool(void) { return ! IsBusy(); });
}

static void Press(NSButton *aButton)	//	where a real click isn't what is tested
{
	[aButton performClick:nil];
	RunFor(0.3);
	(void) WaitUntil(90.0, ^bool(void) { return ! IsBusy(); });
}

static void FitOnScreen(NSWindow *aWindow)
{
	//	A window taller or wider than the screen's room becomes as large as that, if it may;
	//	one that sticks out moves in, with its title bar in sight.
	FitWindowOnScreen(aWindow);
}

static void CheckOnScreen(NSWindow *aWindow)	//	as it has just opened, before the test moves it
{
	CHECK(NSContainsRect(NSInsetRect(ScreenRoom(), -0.5, -0.5), [aWindow frame]), @"“%@” opens wholly on the screen (%@ of %@)", [aWindow title],
		NSStringFromRect([aWindow frame]), NSStringFromRect(ScreenRoom()));
}


#pragma mark -
#pragma mark the plain round look (version 6.3.18)

static NSString *FirstOf(NSArray<NSString *> *someDifferences);	//	see below

static CGFloat FactorIn(NSView *aView)	//	how much larger than their own measures the controls in it show, or 0.0 if it has none in the round look
{
	CGFloat	theFactor;

	if ([aView isKindOfClass:[CurvedSpacesScaledView class]])
		return [(CurvedSpacesScaledView *) aView factor];
	for (NSView *theSubview in [aView subviews])
	{
		theFactor = FactorIn(theSubview);
		if (theFactor > 0.0)
			return theFactor;
	}
	return 0.0;
}

static bool HasRoundLook(NSView *aView)	//	as against the Mac's own questions and save panels
{
	for (NSView *theView = [aView superview]; theView != nil; theView = [theView superview])
		if ([theView isKindOfClass:[CurvedSpacesScaledView class]])
			return true;
	return FactorIn(aView) > 0.0;
}

static unsigned int NumViews(NSView *aView)	//	it and all the views in it
{
	unsigned int	theNumber	= 1;

	for (NSView *theView in [aView subviews])
		theNumber += NumViews(theView);
	return theNumber;
}

static bool WaitsToBeDrawn(NSArray<NSString *> *someProblems)
{
	//	The Mac draws a window anew a moment after its contents have changed their size.  Until then it shows them in the
	//	pixels of before.  True if nothing else is wrong.
	for (NSString *theProblem in someProblems)
		if ( ! [theProblem containsString:@" is drawn in "])
			return false;
	return ([someProblems count] > 0);
}

static void CheckLayoutOf(NSView *aView, NSString *aWhen)	//	aWhen:  what has been done to it, or @""
{
	//	Nothing sticks out of its place, covers something else, is cut off or blurred.
	NSArray<NSString *>	*theProblems;
	unsigned int		theNumViews;

	if ( ! HasRoundLook(aView) )
		return;
	gNumLayouts++;
	theNumViews		= NumViews([[[aView window] contentView] superview]);
	gFewestViews	= (gFewestViews == 0 ? theNumViews : MIN(gFewestViews, theNumViews));
	theProblems = LayoutProblems(aView);
	if (WaitsToBeDrawn(theProblems))
	{
		//	(A busy Mac of GitHub's once took longer for that than the 0.3 seconds which the test had let pass.)
		(void) WaitUntil(3.0, ^bool(void) { return ! WaitsToBeDrawn(LayoutProblems(aView)); });
		theProblems = LayoutProblems(aView);
	}
	CHECK([theProblems count] == 0, @"%@%lu things are out of place:  %@", aWhen, (unsigned long) [theProblems count], FirstOf(theProblems));
}


#pragma mark -
#pragma mark pictures

static NSRect PlaceOfPicture(NSWindow *aWindow)	//	the part of the screen around a window, or all of it (nil)
{
	NSRect	thePlace	= ScreenRoom();

	if (aWindow != nil)
		thePlace = NSIntersectionRect(thePlace, NSInsetRect(NSUnionRect([aWindow frame], [Explainer() shownFrame]), -16.0, -16.0));
	return NSIntegralRect(thePlace);
}

static bool TakeScreenPicture(NSString *aName, NSRect aPlace)	//	false if nobody does
{
	//	What the screen itself shows, since version 6.3.18.  The Mac doesn't let this program take that picture, but on
	//	GitHub's computers the script that started it may:  it looks for a file "<name>.take" with the place, in points
	//	from the screen's top left corner, and removes the file once the picture is there.
	static bool		theNobodyFlag	= false;	//	no script answers
	NSString		*theFile	= [gFolder stringByAppendingPathComponent:aName],
					*theAsk		= [[theFile stringByDeletingPathExtension] stringByAppendingPathExtension:@"take"];

	if (theNobodyFlag || NSWidth(aPlace) < 40.0 || NSHeight(aPlace) < 40.0)
		return false;
	[[NSString stringWithFormat:@"%.0f,%.0f,%.0f,%.0f\n", NSMinX(aPlace), NSMaxY([[[NSScreen screens] objectAtIndex:0] frame]) - NSMaxY(aPlace), NSWidth(aPlace), NSHeight(aPlace)]
		writeToFile:theAsk atomically:YES encoding:NSUTF8StringEncoding error:NULL];
	theNobodyFlag = ! WaitUntil(10.0, ^bool(void) { return ! [[NSFileManager defaultManager] fileExistsAtPath:theAsk]; });
	[[NSFileManager defaultManager] removeItemAtPath:theAsk error:NULL];
	return [[NSFileManager defaultManager] fileExistsAtPath:theFile];
}

//	The program's windows at their places, as the screen shows them, or else each drawn by its own views, with a gray
//	surround.  (Then the views that the graphics processor draws stay empty, and so do the web pages.)
static void WritePicture(NSString *aName, NSWindow *aWindow)	//	the part of the screen around a window, or all of it (nil)
{
	//	(Two pixels to a point, as on a Mac with a Retina screen, whatever this one has.)
	const NSRect		theRoom		= PlaceOfPicture(aWindow);
	NSRect				thePlace;
	NSBitmapImageRep	*thePart,
						*thePicture	= nil;
	NSView				*theView;
	NSWindow			*theWindow;
	NSSize				theSize;
	CGColorSpaceRef		theSpace;
	CGContextRef		theContext;
	CGImageRef			theImage;

	if (NSWidth(theRoom) < 40.0 || NSHeight(theRoom) < 40.0 || TakeScreenPicture(aName, theRoom))
		return;
	theSpace	= CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	theContext	= CGBitmapContextCreate(NULL, (size_t) (2.0 * NSWidth(theRoom)), (size_t) (2.0 * NSHeight(theRoom)), 8, 0, theSpace,
										(CGBitmapInfo) kCGImageAlphaNoneSkipLast);
	CGColorSpaceRelease(theSpace);
	if (theContext != NULL)
	{
		CGContextScaleCTM(theContext, 2.0, 2.0);
		CGContextSetRGBFillColor(theContext, 0.45, 0.50, 0.55, 1.0);
		CGContextFillRect(theContext, CGRectMake(0.0, 0.0, NSWidth(theRoom), NSHeight(theRoom)));
		for (NSNumber *theNumber in [[NSWindow windowNumbersWithOptions:0] reverseObjectEnumerator])	//	from back to front
		{
			theWindow = [NSApp windowWithWindowNumber:[theNumber integerValue]];
			if ( ! [theWindow isVisible] || [theWindow alphaValue] <= 0.0 || [theWindow contentView] == nil
			 || ! NSIntersectsRect([theWindow frame], theRoom))
			{
				continue;
			}
			theView		= FrameViewOf(theWindow);
			theSize		= [theView bounds].size;
			thePlace	= NSOffsetRect([theWindow frame], -theRoom.origin.x, -theRoom.origin.y);
			thePart		= [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:(NSInteger) ceil(2.0 * theSize.width)
							pixelsHigh:(NSInteger) ceil(2.0 * theSize.height) bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES
							isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
			if (thePart == nil)
				continue;
			[thePart setSize:theSize];
			[theView cacheDisplayInRect:[theView bounds] toBitmapImageRep:thePart];
			CGContextDrawImage(theContext, CGRectMake(NSMinX(thePlace), NSMinY(thePlace), NSWidth(thePlace), NSHeight(thePlace)), [thePart CGImage]);
		}
		theImage = CGBitmapContextCreateImage(theContext);
		if (theImage != NULL)
			thePicture = [[NSBitmapImageRep alloc] initWithCGImage:theImage];
		CGImageRelease(theImage);
		CGContextRelease(theContext);
	}
	CHECK([[thePicture representationUsingType:NSBitmapImageFileTypeJPEG properties:@{NSImageCompressionFactor: @0.75}]
				writeToFile:[gFolder stringByAppendingPathComponent:aName] atomically:YES], @"the picture %@ is written", aName);
}


#pragma mark -
#pragma mark web pages

static WKWebView *PageIn(NSView *aView)	//	or nil
{
	WKWebView	*thePage	= ([aView isKindOfClass:[WKWebView class]] ? (WKWebView *) aView : nil);

	for (NSView *thePart in [aView subviews])
		if (thePage == nil)
			thePage = PageIn(thePart);
	return thePage;
}

#define PAGE_INK	0.01	//	the least share of a page's pixels that are text (How to Fly:  0.08)

static NSUInteger Brightness(NSBitmapImageRep *aPicture, NSInteger anX, NSInteger aY)	//	of a pixel, 0 to 255
{
	NSUInteger	theSamples[5]	= {0, 0, 0, 0, 0};

	[aPicture getPixel:theSamples atX:anX y:aY];
	return MAX(theSamples[0], MAX(theSamples[1], theSamples[2]));
}

static double InkIn(NSBitmapImageRep *aPicture, NSString *aName)	//	how much of a page's picture stands out from the page's ground
{
	//	The ground is the brightness that most of the picture has.  (A pixel in the page's corner doesn't tell it:  it may lie
	//	outside the window's round corner, where the screen shows what is behind.)
	unsigned int	theCounts[256]	= {0},
					theNumPixels	= 0,
					theNumOthers	= 0;
	int				i,
					theGround		= 0;
	NSInteger		x,
					y;

	CHECK([aPicture bitsPerSample] == 8 && [aPicture samplesPerPixel] >= 3, @"the picture %@ has three colors of 8 bits", aName);
	if ([aPicture bitsPerSample] != 8 || [aPicture samplesPerPixel] < 3)
		return 0.0;
	for (y = 0; y < [aPicture pixelsHigh]; y += 2)
		for (x = 0; x < [aPicture pixelsWide]; x += 2)
			theCounts[MIN(Brightness(aPicture, x, y), 255u)]++;
	for (i = 1; i < 256; i++)
		if (theCounts[i] > theCounts[theGround])
			theGround = i;
	for (i = 0; i < 256; i++)
	{
		theNumPixels += theCounts[i];
		if (abs(i - theGround) > 89)	//	35 percent
			theNumOthers += theCounts[i];
	}
	return (double) theNumOthers / MAX(theNumPixels, 1);
}

static void CheckInk(void)
{
	//	A page without its text must not pass, whatever lies in the corner of its picture, and one with some text must.
	NSBitmapImageRep	*thePicture	= [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:200 pixelsHigh:200 bitsPerSample:8 samplesPerPixel:3
										hasAlpha:NO isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:600 bitsPerPixel:24];
	unsigned char		*theBytes	= [thePicture bitmapData];
	double				theInk;
	int					thePage,
						i,
						j;

	CHECK(theBytes != NULL, @"there is a picture to check the count of a page's text with");
	if (theBytes == NULL)
		return;
	for (thePage = 0; thePage < 4; thePage++)	//	light and dark, without text and with some
	{
		for (i = 0; i < 200; i++)
			for (j = 0; j < 600; j++)
				theBytes[600*i + j] = ((i < 8 && j < 24) || (thePage >= 2 && i >= 40 && i < 50) ? (thePage % 2 == 0 ? 0 : 232) : (thePage % 2 == 0 ? 255 : 28));
		theInk = InkIn(thePicture, @"made to check the count");
		CHECK((theInk >= PAGE_INK) == (thePage >= 2), @"a %s page %s counts as %.1f percent of text", (thePage % 2 == 0 ? "light" : "dark"),
			(thePage >= 2 ? "with a line" : "without text"), 100.0*theInk);
	}
}

static double InkOnScreen(WKWebView *aPage, NSString *aName)	//	less than 0.0 if nobody takes the picture
{
	NSRect	thePlace	= ScreenFrame(aPage, [aPage visibleRect]);

	thePlace.size.width -= 24.0;	//	(there may be a scroll bar)
	thePlace = NSIntegralRect(NSInsetRect(NSIntersectionRect(thePlace, ScreenRoom()), 2.0, 2.0));
	if ( ! TakeScreenPicture(aName, thePlace) )
		return -1.0;
	return InkIn([NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:[gFolder stringByAppendingPathComponent:aName]]], aName);
}

static bool ScreenShowsPages(void)
{
	//	GitHub's Macs are virtual ones.  Since macOS 27 the screen of such a one shows the text of web pages only now and
	//	then, be they as plain as can be, while WebKit's own pictures of them have it.
	return ! [[MTLCreateSystemDefaultDevice() name] containsString:@"Paravirtual"]
		|| ! [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion){27, 0, 0}];
}

static void CheckPageOnScreen(WKWebView *aPage, NSString *aName)
{
	//	The page must be on the screen itself, and not only its ground.  (WebKit's own picture of a page doesn't tell.)
	NSWindow		*theWindow	= [aPage window];
	const NSInteger	theLevel	= [theWindow level];
	const double	theStart	= Now();
	double			theInk;

	[theWindow setLevel:NSStatusWindowLevel];	//	(in front of the panels, which float over the other windows)
	[theWindow orderFront:nil];
	do
	{
		RunFor(0.3);
		theInk = InkOnScreen(aPage, [NSString stringWithFormat:@"check-page-%@.jpg", aName]);
	}
	while (theInk >= 0.0 && theInk < PAGE_INK && Now() - theStart < 5.0);
	[theWindow setLevel:theLevel];
	if (theInk < 0.0)
		return;
	fprintf(stderr, "explanations:  note:  after %.1f seconds %.1f percent of the page %s is text on the screen\n", Now() - theStart, 100.0*theInk, [aName UTF8String]);
	if (theInk < PAGE_INK && ! ScreenShowsPages())
		fprintf(stderr, "explanations:  note:  (a virtual Mac with macOS 27 shows web pages there only now and then)\n");
	else
		CHECK(theInk >= PAGE_INK, @"the page %@ is on the screen, with its text (%.1f percent of it)", aName, 100.0*theInk);
}


#pragma mark -
#pragma mark the pointer rests on a control

static bool PointerTouches(NSView *aView, NSPoint aScreenPoint)	//	the view, or a part of it, and nothing in front of it
{
	NSWindow	*theWindow	= [aView window];
	NSView		*theHit;

	if (theWindow == nil || [NSWindow windowNumberAtPoint:aScreenPoint belowWindowWithWindowNumber:0] != [theWindow windowNumber])
		return false;
	theHit = [FrameViewOf(theWindow) hitTest:[theWindow convertPointFromScreen:aScreenPoint]];
	return theHit != nil && [theHit isDescendantOf:aView];
}

static bool MoveCoversAway(NSView *aView)	//	false if nothing covers it
{
	//	Another window of the program's may cover the control.  It moves beside the control, to where most of
	//	it stays on the screen.  If it's too large for that, the control's own window comes to the front.
	NSRect		theRoom		= ScreenRoom(),
				theControl	= ScreenFrame(aView, NSIntersectionRect([aView visibleRect], [aView bounds])),
				theFrame,
				thePart;
	NSWindow	*theWindow;
	NSPoint		thePlaces[4],
				theBest		= NSZeroPoint;
	double		theLargest;
	bool		theMovedFlag	= false,
				theFrontFlag	= false;
	int			i;

	for (NSNumber *theNumber in [NSWindow windowNumbersWithOptions:0])	//	from front to back
	{
		theWindow = [NSApp windowWithWindowNumber:[theNumber integerValue]];
		if (theWindow == [aView window])
			break;
		theFrame = [theWindow frame];
		if (theWindow == nil || [theWindow ignoresMouseEvents] || [theWindow sheetParent] != nil || ! NSIntersectsRect(theFrame, theControl))
			continue;
		thePlaces[0] = NSMakePoint(NSMinX(theFrame), NSMinY(theControl) - 8.0 - NSHeight(theFrame));	//	below it
		thePlaces[1] = NSMakePoint(NSMaxX(theControl) + 8.0, NSMinY(theFrame));						//	to its right
		thePlaces[2] = NSMakePoint(NSMinX(theControl) - 8.0 - NSWidth(theFrame), NSMinY(theFrame));	//	to its left
		thePlaces[3] = NSMakePoint(NSMinX(theFrame), NSMaxY(theControl) + 8.0);						//	above it
		theLargest = 0.0;
		for (i = 0; i < 4; i++)
		{
			thePart = NSIntersectionRect(theRoom, NSMakeRect(thePlaces[i].x, thePlaces[i].y, NSWidth(theFrame), NSHeight(theFrame)));
			if (NSWidth(thePart) * NSHeight(thePart) > theLargest)
			{
				theLargest	= NSWidth(thePart) * NSHeight(thePart);
				theBest		= thePlaces[i];
			}
		}
		if (theLargest >= 0.3 * NSWidth(theFrame) * NSHeight(theFrame))
		{
			[theWindow setFrameOrigin:theBest];
			theMovedFlag = true;
		}
		else
			theFrontFlag = true;
	}
	if (theFrontFlag)
		[[aView window] orderFrontRegardless];
	RunFor(0.1);
	return theMovedFlag || theFrontFlag;
}

static void ScrollRectIntoSight(NSView *aView, NSRect aRect)	//	in every scroll view around it (-scrollRectToVisible: scrolls only the closest one)
{
	NSScrollView	*theScroll;

	for (theScroll = [aView enclosingScrollView]; theScroll != nil; theScroll = [theScroll enclosingScrollView])
		(void) [[theScroll documentView] scrollRectToVisible:[aView convertRect:aRect toView:[theScroll documentView]]];
}

static void ScrollIntoSight(NSView *aView)
{
	ScrollRectIntoSight(aView, [aView bounds]);
}

static bool FindPointOn(NSView *aView, NSPoint *aPoint)	//	the middle of the part in sight, or else another point of it
{
	static const double	theParts[]	= {0.5, 0.25, 0.75, 0.1, 0.9};
	const NSRect		theVisible	= NSIntersectionRect([aView visibleRect], [aView bounds]),
						theRoom		= ScreenRoom();
	NSPoint				thePoint;
	unsigned int		i,
						j;

	for (i = 0; i < 5; i++)
		for (j = 0; j < 5; j++)
		{
			thePoint	= NSMakePoint(NSMinX(theVisible) + theParts[j] * NSWidth(theVisible), NSMinY(theVisible) + theParts[i] * NSHeight(theVisible));
			thePoint	= [[aView window] convertPointToScreen:[aView convertPoint:thePoint toView:nil]];
			thePoint	= NSMakePoint(round(thePoint.x), round(thePoint.y));
			if (NSPointInRect(thePoint, theRoom) && PointerTouches(aView, thePoint))
			{
				*aPoint = thePoint;
				return true;
			}
		}
	return false;
}

static bool FindPlaceOn(NSView *aView, NSPoint *aPoint)
{
	//	A point of the screen where the pointer touches the control.  A control that is scrolled out of sight scrolls in,
	//	a window that sticks out of the screen moves, and others that cover it move aside.  For a moment after that the
	//	Mac may still tell that a window is where it was (once it took more than 0.1 second).
	NSRect			theVisible,
					theFrame,
					theRoom		= ScreenRoom(),
					theWindowFrame;
	unsigned int	theTry;
	bool			theMovedFlag;

	for (theTry = 0; theTry < 3; theTry++)
	{
		theVisible = NSIntersectionRect([aView visibleRect], [aView bounds]);
		if (theTry > 0 || NSHeight(theVisible) < 0.5 * fmin(NSHeight([aView bounds]), 40.0))
		{
			ScrollIntoSight(aView);
			RunFor(0.05);
			theVisible = NSIntersectionRect([aView visibleRect], [aView bounds]);
		}
		if (NSIsEmptyRect(theVisible))
			continue;
		theMovedFlag	= (theTry == 2 && MoveCoversAway(aView));
		theFrame		= ScreenFrame(aView, theVisible);
		theWindowFrame	= [[aView window] frame];
		if (NSMidY(theFrame) < NSMinY(theRoom) + 4.0 || NSMidY(theFrame) > NSMaxY(theRoom) - 4.0)
		{
			theWindowFrame.origin.y += (NSMidY(theFrame) < NSMinY(theRoom) + 4.0 ? NSMinY(theRoom) + 20.0 - NSMinY(theFrame) : NSMaxY(theRoom) - 20.0 - NSMaxY(theFrame));
			[[aView window] setFrameOrigin:theWindowFrame.origin];
			theMovedFlag = true;
		}
		if (WaitUntil(theMovedFlag ? 2.0 : 0.0, ^bool(void) { return FindPointOn(aView, aPoint); }))
			return true;
	}
	return false;
}

static bool ExplanationShows(NSPoint aPoint)	//	that of the control at the point, now, or within the limit
{
	return WaitUntil(REST_LIMIT, ^bool(void)
	{
		NSRect		theControl	= NSZeroRect;
		NSString	*theText	= [Explainer() explanationAtPoint:aPoint controlFrame:&theControl];

		return theText != nil && [theText isEqualToString:[Explainer() shownExplanation]]
			&& NSContainsRect(NSInsetRect(theControl, -1.0, -1.0), [Explainer() shownControlFrame])
			&& NSContainsRect(NSInsetRect([Explainer() shownControlFrame], -1.0, -1.0), theControl);
	});
}

static bool IsListOrTextBox(NSView *aView)	//	which may be larger than its explanation, and than the window that shows it
{
	return [aView isKindOfClass:[NSTableView class]] || [aView isKindOfClass:[NSTextView class]];
}

static void CheckShownExplanation(NSString *aName, NSPoint aPoint, bool aListFlag, bool aWholeLabelFlag)
{
	//	It's one or two plain sentences (or a label's own words, where the label has no room for them), its
	//	box is wholly on the screen, and it covers neither the pointer nor the control.
	NSString	*theText		= [Explainer() shownExplanation];
	NSRect		theBox			= [Explainer() shownFrame],
				theControl		= NSZeroRect;
	const char	*theFault;

	(void) [Explainer() explanationAtPoint:aPoint controlFrame:&theControl];
	theFault = (aWholeLabelFlag ? NULL : WhatIsWrongWithExplanation([theText UTF8String]));
	CHECK(theFault == NULL, @"%@:  %s:  “%@”", aName, theFault, theText);
	CHECK(NSContainsRect(ScreenRoom(), theBox), @"%@:  its explanation isn't wholly on the screen (%@ of %@)", aName,
		NSStringFromRect(theBox), NSStringFromRect(ScreenRoom()));
	CHECK( ! NSPointInRect(aPoint, theBox), @"%@:  its explanation is under the pointer", aName);
	if ( ! aListFlag && NSHeight(theControl) < 60.0 )
		CHECK( ! NSIntersectsRect(NSInsetRect(theBox, 1.0, 1.0), theControl), @"%@:  its explanation covers it (%@ over %@)", aName,
			NSStringFromRect(theBox), NSStringFromRect(theControl));
}

static bool RestOn(NSView *aView)	//	false if the control has gone, because its window has made its contents anew
{
	NSString	*theName	= NameOf(aView),
				*theKind	= KindOf(aView),
				*theOwn;
	NSPoint		thePoint;
	bool		theFoundFlag,
				theLabelFlag;

	theFoundFlag = FindPlaceOn(aView, &thePoint);
	if ([aView window] == nil)
		return false;
	[gVisited addObject:aView];
	[gVisitedKinds addObject:theKind];
	gNumRests++;
	if ([aView isKindOfClass:[NSControl class]] && ! [(NSControl *) aView isEnabled])
		gNumDimmed++;
	if ( ! theFoundFlag )
	{
		CHECK(false, @"%@:  the pointer can't touch it (%@)", theName, WhatLiesAt(aView));
		return true;
	}
	if (hypot([NSEvent mouseLocation].x - thePoint.x, [NSEvent mouseLocation].y - thePoint.y) < 8.0)
		PutPointerAway();	//	(what comes under a pointer that rests, as by scrolling, is explained only once the pointer moves)
	PutPointer(thePoint);
	if ([Explainer() explanationAtPoint:thePoint controlFrame:NULL] == nil)
	{
		CHECK(false, @"%@:  it has no explanation", theName);
		return true;
	}
	if ( ! ExplanationShows(thePoint) )
	{
		CHECK(false, @"%@:  its explanation doesn't show (it's “%@”, and “%@” shows;  the pointer is at %@)", theName,
			[Explainer() explanationAtPoint:thePoint controlFrame:NULL], [Explainer() shownExplanation], NSStringFromPoint([NSEvent mouseLocation]));
		return true;
	}
	theOwn = OwnExplanation(aView);
	if (theOwn != nil && ! [aView isKindOfClass:[NSTableView class]])
		CHECK([[Explainer() shownExplanation] hasPrefix:theOwn], @"%@:  another text shows (“%@” for “%@”)", theName, [Explainer() shownExplanation], theOwn);
	theLabelFlag = [aView isKindOfClass:[NSTextField class]] && ! [(NSTextField *) aView isEditable] && [theOwn isEqualToString:[(NSTextField *) aView stringValue]];
	CheckShownExplanation(theName, thePoint, IsListOrTextBox(aView), theLabelFlag);
	return true;
}

static void ClickWithPointer(NSButton *aButton, NSString *aName, NSString *aWhich);	//	see below

static NSButton *TriangleIn(NSView *aView)	//	in a row of the list of spaces, the button that shows a folder's spaces and hides them
{
	NSButton	*theTriangle;

	if ([aView isKindOfClass:[NSButton class]] && [[aView identifier] isEqualToString:NSOutlineViewDisclosureButtonKey])
		return (NSButton *) aView;
	for (NSView *theSubview in [aView subviews])
	{
		theTriangle = TriangleIn(theSubview);
		if (theTriangle != nil)
			return theTriangle;
	}
	return nil;
}

static void RestOnTriangles(NSOutlineView *aList)
{
	//	The pointer rests on the first three, while the texts of all are checked.  The first one shows its folder's
	//	spaces, or hides them, and pressed again it takes that back.
	NSInteger		theRow,
					theNumRows,
					theNumRowsOnce;
	unsigned int	theNumTriangles	= 0;
	NSButton		*theTriangle;
	const char		*theFault;

	for (theRow = 0; theRow < [aList numberOfRows]; theRow++)
	{
		[aList scrollRowToVisible:theRow];
		theTriangle = TriangleIn([aList rowViewAtRow:theRow makeIfNecessary:YES]);
		if (theTriangle == nil || [theTriangle isHidden])
			continue;
		theNumTriangles++;
		theFault = WhatIsWrongWithExplanation([[theTriangle explanation] UTF8String]);
		CHECK(theFault == NULL, @"the triangle in row %ld:  %s:  “%@”", (long) theRow, theFault, [theTriangle explanation]);
		if (theNumTriangles <= 3)
			(void) RestOn(theTriangle);
		if (theNumTriangles == 1)
		{
			theNumRows = [aList numberOfRows];
			ClickWithPointer(theTriangle, @"the first folder's triangle", @"first");
			theNumRowsOnce = [aList numberOfRows];
			theTriangle = TriangleIn([aList rowViewAtRow:theRow makeIfNecessary:YES]);
			if (theTriangle != nil)
				ClickWithPointer(theTriangle, @"the first folder's triangle", @"second");
			CHECK(theNumRowsOnce != theNumRows && [aList numberOfRows] == theNumRows, @"the first folder's triangle %s its spaces, and pressed again it takes that back (%ld rows, %ld, %ld)",
				(theNumRowsOnce > theNumRows ? "shows" : "hides"), (long) theNumRows, (long) theNumRowsOnce, (long) [aList numberOfRows]);
		}
	}
	CHECK(theNumTriangles > 2, @"its folders have a triangle each (%u)", theNumTriangles);
}

static NSView *PartOfCell(NSView *aCell)	//	the label, the button or the list that fills a cell of a list;  otherwise the cell itself
{
	if ([aCell isKindOfClass:[NSTableCellView class]])
		for (NSView *thePart in [aCell subviews])
			if ([thePart isKindOfClass:[NSTextField class]] || [thePart isKindOfClass:[NSButton class]])
				return thePart;
	return aCell;
}

static void RestOnRowsOf(NSTableView *aTable)
{
	//	The lists and buttons in a table's rows;  and of the names in them, those of the first three rows, while
	//	the texts of all are checked.
	NSView		*theCell;
	NSInteger	theRow,
				theColumn;
	const char	*theFault;

	for (theRow = 0; theRow < [aTable numberOfRows]; theRow++)
		for (theColumn = 0; theColumn < [aTable numberOfColumns]; theColumn++)
		{
			[aTable scrollRowToVisible:theRow];
			theCell = PartOfCell([aTable viewAtColumn:theColumn row:theRow makeIfNecessary:YES]);
			if (theCell == nil || ([theCell explanation] == nil && ([theCell isKindOfClass:[NSTextField class]] || ! [theCell isKindOfClass:[NSControl class]])))
				continue;
			if ( ! [theCell isKindOfClass:[NSTextField class]] || theRow < 3)
				(void) RestOn(theCell);
			else
			{
				theFault = WhatIsWrongWithExplanation([[theCell explanation] UTF8String]);
				CHECK(theFault == NULL, @"%@:  %s:  “%@”", NameOf(theCell), theFault, [theCell explanation]);
			}
		}
	if ([aTable isKindOfClass:[NSOutlineView class]])
		RestOnTriangles((NSOutlineView *) aTable);
}

static void RestOnAllIn(NSView *aView, NSString *aWhere)	//	on those that the pointer hasn't rested on yet
{
	//	The window may make its controls anew meanwhile.  Then each new one is known by its kind and by how many
	//	of that kind come before it.
	NSWindow					*theWindow	= WindowFilledBy(aView);
	NSMutableSet<NSString *>	*theDone	= [NSMutableSet set];
	NSCountedSet<NSString *>	*theSeen;
	NSArray<NSView *>			*theControls;
	NSString					*theKind;
	unsigned int				theRound;
	bool						theAnewFlag	= true,		//	the controls have been made anew
								theRestFlag	= true;		//	the pointer has rested on one in this round

	gWhere = aWhere;
	PutPointerAway();
	CheckLayoutOf(aView, @"");
	for (theRound = 0; theRound < 100 && (theAnewFlag || theRestFlag); theRound++)
	{
		theAnewFlag	= false;
		theRestFlag	= false;
		theControls	= ControlsIn(ViewNow(aView, theWindow));
		theSeen		= [NSCountedSet set];
		if (theRound == 0)
			CHECK([theControls count] > 0, @"it has controls");
		for (NSView *theControl in theControls)
		{
			if ([theControl window] == nil)
			{
				theAnewFlag = true;
				break;
			}
			theKind = KindOf(theControl);
			[theSeen addObject:theKind];
			theKind = [NSString stringWithFormat:@"%@ | %lu", theKind, (unsigned long) [theSeen countForObject:theKind]];
			if ([gVisited containsObject:theControl] || [theDone containsObject:theKind])
				continue;
			if ( ! RestOn(theControl) )
			{
				theAnewFlag = true;
				break;
			}
			[theDone addObject:theKind];
			theRestFlag = true;
			if ([theControl isKindOfClass:[NSTableView class]])
				RestOnRowsOf((NSTableView *) theControl);
		}
	}
	CHECK(theRound < 100, @"the pointer comes to an end with it");
}

static void CheckAllInReach(NSView *aView)	//	the pointer can touch each control, which is whole, and explains itself there
{
	NSPoint	thePoint;
	NSRect	thePart;

	for (NSView *theControl in ControlsIn(aView))
	{
		ScrollIntoSight(theControl);
		if ( ! FindPlaceOn(theControl, &thePoint) )
		{
			CHECK(false, @"%@:  the pointer can't touch it (%@)", NameOf(theControl), WhatLiesAt(theControl));
			continue;
		}
		CHECK([Explainer() explanationAtPoint:thePoint controlFrame:NULL] != nil, @"%@:  it has no explanation there", NameOf(theControl));
		thePart = NSIntersectionRect([theControl visibleRect], [theControl bounds]);
		if ( ! IsListOrTextBox(theControl) )
			CHECK(NSWidth(thePart) >= NSWidth([theControl bounds]) - 1.0 && NSHeight(thePart) >= NSHeight([theControl bounds]) - 1.0,
				@"%@:  a part of it is cut off (%@ of %@ show)", NameOf(theControl), NSStringFromRect(thePart), NSStringFromRect([theControl bounds]));
	}
}

static bool IsMadeByTheMac(NSView *aView)	//	a web page, a button or the like, as against a plain view and the classes of this program
{
	NSString	*theClass	= [aView className];

	for (NSString *thePrefix in @[@"NS", @"_NS", @"WK", @"_WK", @"_Tt", @"MTK"])
		if ([theClass hasPrefix:thePrefix])
			return ! [theClass isEqualToString:@"NSView"];
	return false;
}

static void NotePlaces(NSView *aView, NSString *aPath, NSMutableDictionary<NSString *, NSValue *> *somePlaces)
{
	//	Where the program has put each part of a view, measured from the top of the one around it, also on the pages of its
	//	tabs that don't show.  (The parts that the Mac makes, and the rows of lists, are left out.)  The parts go by their
	//	names without the numbers in them, which may change meanwhile, as that of the free space on the disk does.
	NSArray<NSView *>	*theParts	= @[];
	const CGFloat		theHeight	= NSHeight(OwnFrame(aView));
	NSUInteger			i;

	if ([aView isKindOfClass:[NSTabView class]])
		theParts = [[(NSTabView *) aView tabViewItems] valueForKey:@"view"];
	else
	if ([aView isKindOfClass:[NSScrollView class]])
		theParts = ([(NSScrollView *) aView documentView] != nil ? @[[(NSScrollView *) aView documentView]] : @[]);
	else
	if ( ! [aView isKindOfClass:[NSControl class]] && ! IsMadeByTheMac(aView) )
		theParts = [NSArray arrayWithArray:[aView subviews]];
	for (i = 0; i < [theParts count]; i++)
	{
		NSView		*thePart	= [theParts objectAtIndex:i];
		NSRect		theFrame	= OwnFrame(thePart);
		NSString	*theName	= ([thePart isKindOfClass:[NSControl class]] ? NameOf(thePart) : [thePart className]),
					*thePath	= [NSString stringWithFormat:@"%@/%@ %lu", aPath,
									[theName stringByReplacingOccurrencesOfString:@"[0-9]+" withString:@"#" options:NSRegularExpressionSearch range:NSMakeRange(0, [theName length])], (unsigned long) i];

		if ([aView isKindOfClass:[NSScrollView class]])	//	(how far it's scrolled doesn't count)
			theFrame.origin = NSZeroPoint;
		else
		if ( ! [aView isFlipped] )
			theFrame.origin.y = theHeight - NSMaxY(theFrame);
		[somePlaces setObject:[NSValue valueWithRect:theFrame] forKey:thePath];
		NotePlaces(thePart, thePath, somePlaces);
	}
}

static void CheckPlaces(NSDictionary<NSString *, NSValue *> *aBefore, NSDictionary<NSString *, NSValue *> *anAfter, NSString *aWhen)
{
	//	They're the same, to a thousandth of a point.  What is in a list's rounded panel has no place but the one on the
	//	screen's pixels, which it gets when it shows, so that may be up to a pixel away.
	NSMutableArray<NSString *>	*theDifferences	= [NSMutableArray array];

	for (NSString *thePath in [[aBefore allKeys] sortedArrayUsingSelector:@selector(compare:)])
	{
		const NSRect	theOld		= [[aBefore objectForKey:thePath] rectValue],
						theNew		= ([anAfter objectForKey:thePath] != nil ? [[anAfter objectForKey:thePath] rectValue] : NSZeroRect);
		const CGFloat	theLimit	= ([thePath rangeOfString:@"CurvedSpacesScrollCard [0-9]+/" options:NSRegularExpressionSearch].length > 0 ? 1.01 : 1.0e-3);

		if (fabs(NSMinX(theNew) - NSMinX(theOld)) > theLimit || fabs(NSMinY(theNew) - NSMinY(theOld)) > theLimit
		 || fabs(NSWidth(theNew) - NSWidth(theOld)) > theLimit || fabs(NSHeight(theNew) - NSHeight(theOld)) > theLimit)
			[theDifferences addObject:[NSString stringWithFormat:@"%@ was at %@ and is at %@", thePath, NSStringFromRect(theOld), NSStringFromRect(theNew)]];
	}
	CHECK([aBefore count] > 0 && [anAfter count] == [aBefore count] && [theDifferences count] == 0, @"%@ %lu of %lu parts aren't where they were:  %@", aWhen,
		(unsigned long) [theDifferences count], (unsigned long) [aBefore count], FirstOf(theDifferences));
}

static void DrawCorner(NSWindow *aWindow, NSSize aSize)	//	as the user does, in small steps that aren't alike
{
	enum { theNumSteps = 24 };
	const NSSize	theOld	= [[aWindow contentView] frame].size;
	int				i;

	for (i = 1; i <= theNumSteps; i++)
	{
		const double	theShare	= pow((double) i / (double) theNumSteps, 1.3);

		[aWindow setContentSize:NSMakeSize(round(theOld.width + theShare*(aSize.width - theOld.width)), round(theOld.height + theShare*(aSize.height - theOld.height)))];
		RunFor(0.005);
	}
	[aWindow setContentSize:aSize];
}

static void CheckSmallest(NSWindow *aWindow, NSTabView *aTabView)	//	aTabView:  its tabs, or nil
{
	//	In the smallest window that the user can make, each control is still there and whole.  And once the window has its old
	//	size again, each is where it was.
	NSString										*theOldWhere	= gWhere;
	NSRect											theOldFrame		= [aWindow frame];
	const NSSize									theOldSize		= [[aWindow contentView] frame].size;
	NSMutableDictionary<NSString *, NSValue *>		*theOldPlaces	= [NSMutableDictionary dictionary],
													*theNewPlaces	= [NSMutableDictionary dictionary];
	NSInteger										theTab			= (aTabView != nil ? [aTabView indexOfTabViewItem:[aTabView selectedTabViewItem]] : 0),
													i;

	gWhere = [NSString stringWithFormat:@"“%@”, as small as it can be", [aWindow title]];
	NotePlaces([aWindow contentView], @"", theOldPlaces);
	DrawCorner(aWindow, [aWindow contentMinSize]);
	FitOnScreen(aWindow);
	RunFor(0.3);
	CheckOnScreen(aWindow);
	for (i = 0; i < (aTabView != nil ? [aTabView numberOfTabViewItems] : 1); i++)
	{
		if (aTabView != nil)
		{
			[aTabView selectTabViewItemAtIndex:i];
			RunFor(0.2);
		}
		CheckAllInReach([aWindow contentView]);
		CheckLayoutOf([aWindow contentView], @"");
	}
	if (aTabView != nil)
		[aTabView selectTabViewItemAtIndex:theTab];
	DrawCorner(aWindow, theOldSize);
	[aWindow setFrame:theOldFrame display:YES];
	RunFor(0.2);
	NotePlaces([aWindow contentView], @"", theNewPlaces);
	CheckPlaces(theOldPlaces, theNewPlaces, @"with its old size again");
	gWhere = theOldWhere;
}


#pragma mark -
#pragma mark everything that a button may change

static id PropertyOf(id anObject)	//	what can be compared
{
	return (anObject != nil ? anObject : [NSNull null]);
}

static NSString *WithoutTime(NSString *aTitle)
{
	//	The depths' lists say how long a tiling takes, which comes and goes as this Mac's speed is measured at
	//	each build:  "11  (2.9 million tiles, 991 MB, about 5 s)".
	return [aTitle stringByReplacingOccurrencesOfString:@", about [^)]*" withString:@"" options:NSRegularExpressionSearch range:NSMakeRange(0, [aTitle length])];
}

static NSDictionary *Snapshot(void)
{
	//	The space, all settings and the view;  the main view's other states;  the Deep Field window's state;
	//	every window in sight, with its place;  every button's and list's name and state and every slider's value
	//	in them;  and everything that the program has saved for its next launch.
	NSMutableDictionary	*theWhole		= [NSMutableDictionary dictionary],
						*theWindows		= [NSMutableDictionary dictionary],
						*theControls	= [NSMutableDictionary dictionary],
						*theSaved;
	NSMutableArray		*thePlacement	= [NSMutableArray array];
	GeometryGamesModel	*theModel		= [gController valueForKey:@"itsModel"];
	ModelData			*md				= NULL;
	Honeycomb			*theTiling;
	NSString			*theName,
						*theValue;
	unsigned int		i,
						j;

	[gController saveCurrentSpaceState];
	[theModel lockModelData:&md];
	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			[thePlacement addObject:@(md->itsUserBodyPlacement.m[i][j])];
	theTiling = (md->itsHornInstalled ? md->itsFullHoneycomb : md->itsHoneycomb);	//	(a narrow view's deep tiling comes and goes by itself)
	theWhole[@"view"] = @{@"placement": thePlacement, @"parity": @((int) md->itsUserBodyPlacement.itsParity), @"speed": @(md->itsUserSpeed),
							@"telescope": @(md->itsTelescopeFlag), @"telescope depth": @(md->itsTelescopeFlag ? md->itsTelescopeDepth : 0.0),
							@"tiles": @(theTiling != NULL ? theTiling->itsNumCells : 0)};
	[theModel unlockModelData:&md];
	theWhole[@"settings"]		= [gController currentSettings];
	theWhole[@"space"]			= PropertyOf([gController valueForKey:@"itsGeneratorFilePath"]);
	theWhole[@"comparison"]		= PropertyOf([gController valueForKey:@"itsHyperbolicFilePath"]);
	theWhole[@"side by side"]	= @([gController sideBySideShows]);
	theWhole[@"panel"]			= @([gController deepTilingPanelForm]);
	theWhole[@"explanations"]	= @([Explainer() isOn]);
	if (Field() != nil)
		theWhole[@"field"]		= [Field() windowState];

	for (NSWindow *theWindow in [NSApp windows])
	{
		if ( ! [theWindow isVisible] && ! [theWindow isMiniaturized] )
			continue;
		if ([theWindow ignoresMouseEvents] || [theWindow level] >= NSPopUpMenuWindowLevel)	//	the explanations themselves, and menus
			continue;
		theName = ([[theWindow title] length] > 0 ? [theWindow title] : NSStringFromClass([theWindow class]));
		//	(The Downloads window is as high as its list, whose rows say how their last download ended.)
		theWindows[theName] = ([theName isEqualToString:@"Deep Field Downloads"] ? [NSString stringWithFormat:@"%.0f wide", NSWidth([theWindow frame])] :
								NSStringFromRect([theWindow frame]));
		i = 0;
		for (NSView *theControl in ControlsIn([theWindow contentView]))
		{
			if ([theControl isKindOfClass:[NSPopUpButton class]])
				theValue = [NSString stringWithFormat:@"%@, %s", WithoutTime([(NSPopUpButton *) theControl title]), ([(NSControl *) theControl isEnabled] ? "ready" : "dimmed")];
			else
			if ([theControl isKindOfClass:[NSButton class]])
				theValue = [NSString stringWithFormat:@"%@, %s, %s", [(NSButton *) theControl title], ([(NSButton *) theControl state] == NSControlStateValueOn ? "on" : "off"),
								([(NSControl *) theControl isEnabled] ? "ready" : "dimmed")];
			else
			if ([theControl isKindOfClass:[NSSlider class]])
				theValue = [NSString stringWithFormat:@"%.6g, %s", [(NSSlider *) theControl doubleValue], ([(NSControl *) theControl isEnabled] ? "ready" : "dimmed")];
			else
				continue;
			theControls[[NSString stringWithFormat:@"%@, control %u", theName, i++]] = theValue;
		}
	}
	theWhole[@"windows"]	= theWindows;
	theWhole[@"controls"]	= theControls;

	theSaved = [NSMutableDictionary dictionaryWithDictionary:[[NSUserDefaults standardUserDefaults]
					persistentDomainForName:[[NSBundle mainBundle] bundleIdentifier]]];
	for (NSString *theKey in [theSaved allKeys])
		if ([theKey hasPrefix:@"NS"] || [theKey hasPrefix:@"Apple"])
			[theSaved removeObjectForKey:theKey];	//	(macOS's own:  where windows were, and the like)
	theSaved[kPrefControlSettings] = [[CurvedSpacesControlSettings sharedSettings] settingsText];	//	(saved from the first change on)
	theWhole[@"saved"] = theSaved;

	return theWhole;
}

static void AddDifferences(id aBefore, id anAfter, NSString *aPath, NSMutableArray<NSString *> *someDifferences)
{
	NSMutableSet	*theKeys;
	double			a,
					b;
	NSUInteger		i;
	NSString		*theBefore,
					*theAfter;

	if ([aPath hasSuffix:@"/Calibration"])	//	how fast this Mac builds tilings, measured at each build
		return;
	if (aBefore == anAfter || [aBefore isEqual:anAfter])
		return;
	if ((aBefore == nil && [anAfter isKindOfClass:[NSNumber class]] && [anAfter doubleValue] == 0.0)
	 || (anAfter == nil && [aBefore isKindOfClass:[NSNumber class]] && [aBefore doubleValue] == 0.0))
		return;		//	"off" noted where nothing was, which means the same
	if ([aBefore isKindOfClass:[NSDictionary class]] && [anAfter isKindOfClass:[NSDictionary class]])
	{
		theKeys = [NSMutableSet setWithArray:[aBefore allKeys]];
		[theKeys addObjectsFromArray:[anAfter allKeys]];
		for (id theKey in theKeys)
			AddDifferences([aBefore objectForKey:theKey], [anAfter objectForKey:theKey], [NSString stringWithFormat:@"%@/%@", aPath, theKey], someDifferences);
		return;
	}
	if ([aBefore isKindOfClass:[NSArray class]] && [anAfter isKindOfClass:[NSArray class]] && [(NSArray *) aBefore count] == [(NSArray *) anAfter count])
	{
		for (i = 0; i < [(NSArray *) aBefore count]; i++)
			AddDifferences([aBefore objectAtIndex:i], [anAfter objectAtIndex:i], [NSString stringWithFormat:@"%@/%lu", aPath, (unsigned long) i], someDifferences);
		return;
	}
	if ([aBefore isKindOfClass:[NSNumber class]] && [anAfter isKindOfClass:[NSNumber class]])
	{
		//	(Each frame squares your placement up again, which may change its last bits.)
		a = [aBefore doubleValue];
		b = [anAfter doubleValue];
		if (fabs(a - b) <= 1.0e-9 * fmax(1.0, fmax(fabs(a), fabs(b))))
			return;
	}
	theBefore	= (aBefore != nil ? [aBefore description] : @"nothing");
	theAfter	= (anAfter != nil ? [anAfter description] : @"nothing");
	if ([theBefore length] > 70)
		theBefore = [[theBefore substringToIndex:70] stringByAppendingString:@"…"];
	if ([theAfter length] > 70)
		theAfter = [[theAfter substringToIndex:70] stringByAppendingString:@"…"];
	[someDifferences addObject:[NSString stringWithFormat:@"%@ was %@ and is %@", aPath, theBefore, theAfter]];
}

static NSArray<NSString *> *Differences(NSDictionary *aBefore, NSDictionary *anAfter)
{
	NSMutableArray<NSString *>	*theDifferences	= [NSMutableArray array];

	AddDifferences(aBefore, anAfter, @"", theDifferences);
	return theDifferences;
}

static NSString *FirstOf(NSArray<NSString *> *someDifferences)	//	for messages
{
	NSUInteger	theCount	= [someDifferences count];

	if (theCount <= MAX_DIFFERENCES)
		return [someDifferences componentsJoinedByString:@";  "];
	return [NSString stringWithFormat:@"%@;  and %lu more", [[someDifferences subarrayWithRange:NSMakeRange(0, MAX_DIFFERENCES)] componentsJoinedByString:@";  "],
				(unsigned long) (theCount - MAX_DIFFERENCES)];
}


#pragma mark -
#pragma mark on/off buttons, pressed twice

static bool HasRoundKind(NSView *aView, RoundButtonKind aKind)
{
	return [aView isKindOfClass:[CurvedSpacesButton class]] && [(CurvedSpacesButton *) aView roundKind] == aKind;
}

static bool IsRadioButton(NSView *aView)	//	one of several choices, such as the spaces:  pressed again, it stays chosen
{
	return [aView isKindOfClass:[NSButton class]]
		&& (HasRoundKind(aView, RoundButtonRadio)
		 || [[[(NSButton *) aView cell] accessibilityRole] isEqualToString:NSAccessibilityRadioButtonRole]);
}

static bool IsOnOffButton(NSView *aView)
{
	//	A checkbox, or a button that is colored while it's on
	return [aView isKindOfClass:[NSButton class]] && ! [aView isKindOfClass:[NSPopUpButton class]] && ! IsRadioButton(aView)
		&& ! HasRoundKind(aView, RoundButtonTab)	//	(one of several too)
		&& [(NSButtonCell *) [(NSButton *) aView cell] showsStateBy] != NSNoCellMask;
}

static NSArray<NSString *> *NamesWhileOn(NSString *aTitle)	//	those that a button may have once it has been pressed
{
	return @[aTitle, [@"End " stringByAppendingString:aTitle], @"Cancel", @"Stop", @"Stop Getting Everything Ready", @"Stop Keeping Everything Ready"];
}

static NSButton *SameButton(NSButton *aButton, NSWindow *aWindow, NSUInteger anIndex, NSArray<NSString *> *someTitles)
{
	//	The button itself, if it's still in sight in its window.  Else, in a window that has made its controls
	//	anew, the one with the same number among its buttons, or the first with one of these names;  and if the
	//	window has gone, one with one of these names in another window.
	NSButton	*theButton;

	if ([aWindow isVisible])
	{
		if ([ControlsIn([aWindow contentView]) containsObject:aButton])
			return aButton;
		theButton = PlainButtonAt(aWindow, anIndex);
		if (theButton != nil && [someTitles containsObject:[theButton title]])
			return theButton;
	}
	for (NSWindow *theWindow in [@[aWindow] arrayByAddingObjectsFromArray:[NSApp windows]])
		if ([theWindow isVisible])
			for (NSView *theControl in ControlsIn([theWindow contentView]))
				if ([theControl isKindOfClass:[NSButton class]] && ! [theControl isKindOfClass:[NSPopUpButton class]]
				 && [someTitles containsObject:[(NSButton *) theControl title]])
				{
					return (NSButton *) theControl;
				}
	return nil;
}

static bool FindPlaceToClick(NSButton *aButton, NSPoint *aPoint)
{
	//	A checkbox takes clicks on its box and on its name, but not beyond the name's end, which may be
	//	anywhere in its frame.  So the box it is, and what covers the box moves aside.
	NSRect	theBox	= [(NSButtonCell *) [aButton cell] imageRectForBounds:[aButton bounds]],
			theFrame;
	double	theWait;
	int		i;

	if ( ! FindPlaceOn(aButton, aPoint) )
		return false;
	if ([aButton isKindOfClass:[CurvedSpacesButton class]] ? ! HasRoundKind(aButton, RoundButtonBox) && ! HasRoundKind(aButton, RoundButtonRadio)
														   : [aButton isBordered] || NSIsEmptyRect(theBox) || NSWidth(theBox) > 40.0)
		return true;
	for (i = 0; i < 2; i++)
	{
		theWait		= (i > 0 && MoveCoversAway(aButton) ? 2.0 : 0.0);
		theFrame	= ScreenFrame(aButton, theBox);
		*aPoint		= NSMakePoint(round(NSMidX(theFrame)), round(NSMidY(theFrame)));
		if (NSPointInRect(*aPoint, ScreenRoom()) && WaitUntil(theWait, ^bool(void) { return PointerTouches(aButton, *aPoint); }))
			return true;
	}
	return false;
}

static void ClickWithPointer(NSButton *aButton, NSString *aName, NSString *aWhich)
{
	//	A real pointer rests on the button until it explains itself.  The click hides that.  With the pointer at
	//	rest nothing more shows;  once it moves, whatever lies under it now explains itself, as a rule the same button.
	NSWindow	*theWindow	= [aButton window];
	NSPoint		thePoint,
				theNextPoint;
	bool		theOnFlag;

	if ( ! FindPlaceToClick(aButton, &thePoint) )
	{
		CHECK(false, @"%@:  the pointer can't touch it for the %@ click (%@)", aName, aWhich, WhatLiesAt(aButton));
		return;
	}
	if (hypot([NSEvent mouseLocation].x - thePoint.x, [NSEvent mouseLocation].y - thePoint.y) < 1.0)
		PutPointerAway();	//	(the pointer has to come to it:  a button that came to a resting pointer doesn't explain itself)
	PutPointer(thePoint);
	theOnFlag = [Explainer() isOn];
	if (theOnFlag)
	{
		if (ExplanationShows(thePoint))
			CheckShownExplanation(aName, thePoint, false, false);
		else
			CHECK(false, @"%@:  it doesn't explain itself before the %@ click (“%@” shows)", aName, aWhich, [Explainer() shownExplanation]);
	}
	PostClick(theWindow, thePoint);
	RunFor(0.12);
	if (theOnFlag && [Explainer() isOn])	//	(a busy Mac brings the click later)
		CHECK(WaitUntil(2.0, ^bool(void) { return [Explainer() shownExplanation] == nil || ! [Explainer() isOn]; }), @"%@:  the %@ click doesn't hide its explanation", aName, aWhich);
	CHECK(WaitUntil(90.0, ^bool(void) { return ! IsBusy(); }), @"%@:  what the %@ click began has ended", aName, aWhich);
	RunFor(0.5);
	if ( ! [Explainer() isOn] )
		return;
	if ( ! theOnFlag )
	{
		CHECK(ExplanationShows(thePoint), @"%@:  the %@ click turns the explanations on, and the one under the pointer shows at once", aName, aWhich);
		return;
	}
	CHECK([Explainer() shownExplanation] == nil, @"%@:  after the %@ click “%@” shows, though the pointer is at rest", aName, aWhich, [Explainer() shownExplanation]);
	theNextPoint = NSMakePoint(thePoint.x + 2.0 * EXPLANATION_REST_DRIFT, thePoint.y);	//	(less than that counts as rest)
	PutPointer(theNextPoint);
	if ([Explainer() explanationAtPoint:theNextPoint controlFrame:NULL] != nil)
		CHECK(ExplanationShows(theNextPoint), @"%@:  after the %@ click no explanation comes back when the pointer moves (“%@” shows, not “%@”)", aName, aWhich,
			[Explainer() shownExplanation], [Explainer() explanationAtPoint:theNextPoint controlFrame:NULL]);
	else
		CHECK( ! PointerTouches(aButton, theNextPoint), @"%@:  after the %@ click it has no explanation", aName, aWhich);
}

static void PressTwice(NSButton *aButton, bool aSameViewFlag)
{
	//	aSameViewFlag:  the second press brings everything back.  (Zoom In and Zoom Out only stop:  the new scale
	//	is what they're for.)
	NSString				*theName	= NameOf(aButton),
							*theTitle	= [aButton title];
	NSWindow				*theWindow	= [aButton window];
	NSControlStateValue		theState	= [aButton state];
	NSUInteger				theIndex;
	NSButton				*theButton;
	NSDictionary			*theBefore;
	NSArray<NSString *>		*theDifferences;
	NSPoint					thePoint;

	gNumPressed++;
	theIndex = IndexOfButton(aButton);
	if ( ! FindPlaceToClick(aButton, &thePoint) )	//	(what covers it moves aside before everything is noted)
	{
		CHECK(false, @"%@:  the pointer can't touch it (%@)", theName, WhatLiesAt(aButton));
		return;
	}
	if ([theWindow canBecomeKeyWindow] && ! ([theWindow isKindOfClass:[NSPanel class]] && [(NSPanel *) theWindow becomesKeyOnlyIfNeeded]))
		[theWindow makeKeyWindow];
	PutPointerAway();
	RunFor(0.2);
	aButton = SameButton(aButton, theWindow, theIndex, @[theTitle]);	//	(the window may have made it anew)
	CHECK(aButton != nil, @"%@:  it has gone", theName);
	if (aButton == nil)
		return;
	theIndex	= IndexOfButton(aButton);
	theBefore	= Snapshot();
	ClickWithPointer(aButton, theName, @"first");
	theButton		= SameButton(aButton, theWindow, theIndex, NamesWhileOn(theTitle));
	theDifferences	= Differences(theBefore, Snapshot());
	CHECK([theDifferences count] > 0, @"%@:  pressing it changes nothing", theName);
	CHECK(theButton != nil, @"%@:  after the first press there's no button to press again", theName);
	if (theButton == nil)
		return;
	CHECK([theButton state] != theState || ! [[theButton title] isEqualToString:theTitle], @"%@:  it doesn't show that it has been turned %s (“%@”)", theName,
		(theState == NSControlStateValueOn ? "off" : "on"), [theButton title]);
	CHECK([theButton isEnabled], @"%@:  it can't be pressed again", theName);
	if ([[theButton window] isVisible])	//	(its name may be longer now, and the window may show more)
		CheckLayoutOf([[theButton window] contentView], [NSString stringWithFormat:@"with %@ pressed once, ", theName]);

	ClickWithPointer(theButton, theName, @"second");
	PutPointerAway();
	RunFor(0.2);
	theButton = SameButton(aButton, theWindow, theIndex, @[theTitle]);
	CHECK(theButton != nil && [theButton state] == theState && [[theButton title] isEqualToString:theTitle],
		@"%@:  pressed twice, it's “%@”, %s", theName, [theButton title], ([theButton state] == NSControlStateValueOn ? "on" : "off"));
	if ( ! aSameViewFlag )
	{
		theBefore = Snapshot();
		RunFor(0.3);
	}
	theDifferences = Differences(theBefore, Snapshot());
	CHECK([theDifferences count] == 0, (aSameViewFlag ? @"%@:  pressed twice, it leaves %lu things changed:  %@" : @"%@:  pressed twice, it goes on (%lu things change):  %@"),
		theName, (unsigned long) [theDifferences count], FirstOf(theDifferences));
}

static NSArray<NSButton *> *OnOffButtonsIn(NSView *aView)
{
	NSMutableArray<NSButton *>	*theButtons	= [NSMutableArray array];

	for (NSView *theControl in ControlsIn(aView))
		if (IsOnOffButton(theControl))
			[theButtons addObject:(NSButton *) theControl];
	return theButtons;
}

static void PressAllTwice(NSView *aView, NSString *aWhere)
{
	//	Each on/off button that can be pressed, by its number (a window may make its controls anew meanwhile)
	NSWindow			*theWindow	= WindowFilledBy(aView);
	NSArray<NSButton *>	*theButtons;
	NSUInteger			theCount,
						i;

	gWhere		= aWhere;
	theCount	= [OnOffButtonsIn(aView) count];
	for (i = 0; i < theCount; i++)
	{
		theButtons = OnOffButtonsIn(ViewNow(aView, theWindow));
		CHECK([theButtons count] == theCount, @"it still has its %lu on/off buttons (%lu)", (unsigned long) theCount, (unsigned long) [theButtons count]);
		if (i < [theButtons count] && [theButtons[i] isEnabled])
			PressTwice(theButtons[i], true);
	}
}

static void TestSpaces(NSView *aView, NSString *aWhere)
{
	//	The spaces are one choice of several:  a click opens one and shows that it's the open one, and a click
	//	on the first brings it back as it was.
	NSMutableArray<NSButton *>	*theSpaces	= [NSMutableArray array];
	NSButton					*theFirst	= nil;
	NSDictionary				*theBefore;
	NSArray<NSString *>			*theDifferences;

	gWhere = aWhere;
	for (NSView *theControl in ControlsIn(aView))
		if (IsRadioButton(theControl))
		{
			[theSpaces addObject:(NSButton *) theControl];
			if ([(NSButton *) theControl state] == NSControlStateValueOn)
				theFirst = (NSButton *) theControl;
		}
	CHECK([theSpaces count] > 3 && theFirst != nil, @"it names the spaces (%lu), and shows which is open (“%@”)", (unsigned long) [theSpaces count], [theFirst title]);
	if (theFirst == nil)
		return;
	for (NSButton *theSpace in theSpaces)	//	each once, so that all have settings of their own
		Press(theSpace);
	Press(theFirst);
	PutPointerAway();
	theBefore = Snapshot();
	for (NSButton *theSpace in theSpaces)
		if (theSpace != theFirst)
		{
			ClickWithPointer(theSpace, NameOf(theSpace), @"only");
			CHECK([theSpace state] == NSControlStateValueOn && [theFirst state] == NSControlStateValueOff && [[MainWindow() title] isEqualToString:[theSpace title]],
				@"%@:  a click opens it, and shows that it's open (the window is “%@”)", NameOf(theSpace), [MainWindow() title]);
		}
	ClickWithPointer(theFirst, NameOf(theFirst), @"last");
	PutPointerAway();
	theDifferences = Differences(theBefore, Snapshot());
	CHECK([theDifferences count] == 0, @"%@, opened again, isn't as it was:  %@", NameOf(theFirst), FirstOf(theDifferences));
}

static void RestOnTabs(CurvedSpacesTabBar *aBar)
{
	//	The tabs themselves:  the pointer rests on each, a click on it shows its page, and it alone has the color of the
	//	current one.  In a window that is too low for all of its contents the bar may be scrolled out of sight, and comes back first.
	NSTabView		*theTabView	= [aBar tabView];
	NSTabViewItem	*theFirst	= [theTabView selectedTabViewItem],
					*theItem;
	NSString		*theName,
					*theText;
	unsigned int	theNumOn;

	CHECK([[aBar tabs] count] > 1 && (NSInteger) [[aBar tabs] count] == [theTabView numberOfTabViewItems], @"the bar has a tab for each page (%lu tabs, %ld pages)",
		(unsigned long) [[aBar tabs] count], (long) [theTabView numberOfTabViewItems]);
	for (CurvedSpacesButton *theTab in [aBar tabs])
	{
		theItem	= [theTabView tabViewItemAtIndex:[theTab tag]];
		theName	= [NSString stringWithFormat:@"the tab “%@”", [theTab title]];
		theText	= [TabExplanations(theTabView) objectForKey:(NSString *) [theItem identifier]];
		CHECK([[theTab title] isEqualToString:[theItem label]], @"%@ has its page's name (“%@”)", theName, [theItem label]);
		CHECK([theText length] > 0 && [[theTab explanation] isEqualToString:theText], @"%@ has its own explanation (“%@”)", theName, [theTab explanation]);
		(void) RestOn(theTab);
		ClickWithPointer(theTab, theName, @"only");
		theNumOn = 0;
		for (CurvedSpacesButton *theOther in [aBar tabs])
			if ([theOther state] == NSControlStateValueOn)
				theNumOn++;
		CHECK([theTabView selectedTabViewItem] == theItem, @"%@:  a click shows its page (not “%@”)", theName, [[theTabView selectedTabViewItem] label]);
		CHECK([theTab state] == NSControlStateValueOn && theNumOn == 1, @"%@:  it alone has the color of the current one (%u have it)", theName, theNumOn);
	}
	[theTabView selectTabViewItem:theFirst];
	[aBar refresh];
	PutPointerAway();
	RunFor(0.3);
}

static void PressPopoverTwice(NSButton *aButton, NSPopover *(^aPopover)(void))
{
	//	A button that opens a popover closes it too.
	NSString	*theName	= NameOf(aButton);
	NSPoint		thePoint;
	int			i;

	gNumPressed++;
	if (aButton == nil || ! FindPlaceOn(aButton, &thePoint))
	{
		CHECK(false, @"%@:  the pointer can't touch it (%@)", theName, WhatLiesAt(aButton));
		return;
	}
	PutPointer(thePoint);
	RunFor(0.1);
	for (i = 0; i < 2; i++)
	{
		PostClick([aButton window], thePoint);
		CHECK(WaitUntil(3.0, ^bool(void) { return [aPopover() isShown] == (i == 0); }), @"%@:  the %s click %s its popover", theName,
			(i == 0 ? "first" : "second"), (i == 0 ? "opens" : "closes"));
		RunFor(0.7);	//	(its animation)
		CHECK([aPopover() isShown] == (i == 0), @"%@:  after the %s click the popover stays %s", theName, (i == 0 ? "first" : "second"), (i == 0 ? "open" : "closed"));
	}
	if ([aPopover() isShown])
		[aPopover() close];
	RunFor(0.3);
}


#pragma mark -
#pragma mark questions, sheets and menus

static void PostNothing(void)
{
	//	A question looks whether it has been answered only after an event, and a timer isn't one.
	[NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0.0
								windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO];
}

static void AddTexts(NSView *aView, NSMutableArray<NSString *> *someTexts)	//	a question's own words
{
	if ([aView isKindOfClass:[NSTextField class]] && [[(NSTextField *) aView stringValue] length] > 0)
		[someTexts addObject:[(NSTextField *) aView stringValue]];
	for (NSView *theSubview in [aView subviews])
		AddTexts(theSubview, someTexts);
}

static NSButton *SafeButtonIn(NSView *aView)	//	Cancel, or else the last one
{
	NSButton	*theButton	= ButtonTitled(aView, @"Cancel");

	if (theButton == nil)
		for (NSView *theControl in ControlsIn(aView))
			if ([theControl isKindOfClass:[NSButton class]] && ! [theControl isKindOfClass:[NSPopUpButton class]])
				theButton = (NSButton *) theControl;
	return theButton;
}

static void WatchForQuestions(void)
{
	//	A question that the test hasn't asked for would stop it for good.  After some seconds it counts as a
	//	failure, and is closed.  So does a sheet, which would keep all clicks from its window.
	__block NSWindow	*theLast	= nil;
	__block double		theSince	= 0.0;

	[[NSRunLoop mainRunLoop] addTimer:[NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *aTimer)
	{
		NSWindow					*theSurprise	= (gQuestionExpected || IsBusy() ? nil : [NSApp modalWindow]),
									*theParent		= nil;
		NSMutableArray<NSString *>	*theTexts		= [NSMutableArray array];
		NSButton					*theButton;

		(void) aTimer;
		if (theSurprise == nil && ! gSheetExpected)
			for (NSWindow *theWindow in [NSApp windows])
				if ([theWindow attachedSheet] != nil)
				{
					theParent	= theWindow;
					theSurprise	= [theWindow attachedSheet];
				}
		if (theSurprise != theLast || theSurprise == nil)
		{
			theLast		= theSurprise;
			theSince	= Now();
			return;
		}
		if (Now() - theSince < SURPRISE_LIMIT)
			return;
		theLast = nil;
		AddTexts([theSurprise contentView], theTexts);
		theButton = SafeButtonIn([theSurprise contentView]);
		CHECK(false, @"a question that the test didn't ask for:  “%@”;  closed with “%@”", [theTexts componentsJoinedByString:@" / "], [theButton title]);
		if (theButton != nil)
			[theButton performClick:nil];
		if (theParent != nil)
		{
			if ([theParent attachedSheet] == theSurprise)
				[theParent endSheet:theSurprise];
		}
		else
		if (theButton == nil)
			[NSApp abortModal];
		PostNothing();
	}] forMode:NSRunLoopCommonModes];
}

static bool Answer(NSString *aTitle, NSString *aWhere, bool aRestFlag, void (^aPreparation)(NSView *), void (^aDeed)(void))
{
	//	A question stops the program until it's answered.  A timer of the test's goes on meanwhile:  it rests the
	//	pointer on the question's controls, does the preparation, if any (to type a number, say), and then presses
	//	the button with this title.
	__block bool	theAnsweredFlag	= false;
	NSString		*theOldWhere	= gWhere;
	NSTimer			*theTimer;

	gWhere				= aWhere;
	gQuestionExpected	= true;
	PutPointerAway();
	theTimer = [NSTimer timerWithTimeInterval:0.1 repeats:YES block:^(NSTimer *aTimer)
	{
		NSWindow	*theQuestion	= [NSApp modalWindow];
		NSButton	*theButton;

		(void) aTimer;
		if (theAnsweredFlag || theQuestion == nil || ! [theQuestion isVisible])
			return;
		theAnsweredFlag	= true;
		RunFor(0.3);
		CHECK([theQuestion level] > NSFloatingWindowLevel, @"it lies in front of the windows that float (%ld)", (long) [theQuestion level]);
		if (aRestFlag)
			RestOnAllIn([theQuestion contentView], aWhere);
		if (aPreparation != nil)
			aPreparation([theQuestion contentView]);
		theButton = ButtonTitled([theQuestion contentView], aTitle);
		CHECK(theButton != nil, @"it has a button “%@”", aTitle);
		if (theButton != nil)
			[theButton performClick:nil];
		else
			[NSApp abortModal];
		PostNothing();
		gQuestionExpected = false;	//	(another one would be a surprise)
	}];
	[[NSRunLoop mainRunLoop] addTimer:theTimer forMode:NSRunLoopCommonModes];
	aDeed();
	[theTimer invalidate];
	gQuestionExpected = false;
	RunFor(0.4);
	CHECK(theAnsweredFlag, @"it comes");
	gWhere = theOldWhere;
	return theAnsweredFlag;
}

static void WalkSheet(NSWindow *aWindow, NSString *aWhere, NSString *aTitle, void (^aDeed)(void))
{
	//	A sheet doesn't stop the program.  The pointer rests on its controls, and then one of them closes it.
	NSString	*theOldWhere	= gWhere;
	NSWindow	*theSheet;
	NSButton	*theButton;

	gWhere			= aWhere;
	gSheetExpected	= true;
	PutPointerAway();
	aDeed();
	CHECK(WaitUntil(5.0, ^bool(void) { return [aWindow attachedSheet] != nil; }), @"it comes");
	RunFor(0.8);
	theSheet = [aWindow attachedSheet];
	if (theSheet != nil)
	{
		FitOnScreen(aWindow);
		RestOnAllIn([theSheet contentView], aWhere);
		theButton = ButtonTitled([theSheet contentView], aTitle);
		CHECK(theButton != nil, @"it has a button “%@”", aTitle);
		if (theButton != nil)
			Press(theButton);
		CHECK(WaitUntil(5.0, ^bool(void) { return [aWindow attachedSheet] == nil; }), @"“%@” closes it", aTitle);
		if ([aWindow attachedSheet] != nil)
			[aWindow endSheet:[aWindow attachedSheet]];
		RunFor(0.3);
	}
	gSheetExpected	= false;
	gWhere			= theOldWhere;
}

static NSMenuItem *ItemWithAction(NSMenu *aMenu, SEL anAction, NSInteger aTag)	//	aTag < 0:  any
{
	NSMenuItem	*theFound;

	for (NSMenuItem *theItem in [aMenu itemArray])
	{
		if ([theItem action] == anAction && (aTag < 0 || [theItem tag] == aTag))
			return theItem;
		theFound = ([theItem submenu] != nil ? ItemWithAction([theItem submenu], anAction, aTag) : nil);
		if (theFound != nil)
			return theFound;
	}
	return nil;
}

static void ChooseItem(NSMenuItem *anItem)	//	as a click on it does
{
	[[anItem menu] update];
	CHECK([NSApp targetForAction:[anItem action] to:[anItem target] from:anItem] != nil, @"“%@”:  nothing carries it out now (the key window is “%@”)",
		[anItem title], [[NSApp keyWindow] title]);
	[[anItem menu] performActionForItemAtIndex:[[anItem menu] indexOfItem:anItem]];
	RunFor(0.4);
}

static void ChooseHowToFly(void)	//	the first of the Help menu's pages, whose names are in the Mac's language
{
	ChooseItem(ItemWithAction([NSApp mainMenu], @selector(commandHelp:), -1));
}

static void ChooseCommand(SEL anAction)
{
	NSMenuItem	*theItem	= ItemWithAction([NSApp mainMenu], anAction, -1);

	CHECK(theItem != nil, @"the menus have an item for %@", NSStringFromSelector(anAction));
	if (theItem != nil)
		ChooseItem(theItem);
}

static bool IsOurOwn(NSMenuItem *anItem)
{
	//	An item whose action a class of this program carries out, as against those that macOS puts
	//	into the menus or carries out itself (Hide, Minimize, Move & Resize ...)
	Class		theClass;
	Method		theMethod;

	if ([anItem action] == NULL)
		return false;
	theClass	= [[NSApp targetForAction:[anItem action] to:[anItem target] from:anItem] class];
	theMethod	= class_getInstanceMethod(theClass, [anItem action]);
	if (theMethod == NULL)
		return false;
	while (class_getSuperclass(theClass) != Nil && class_getInstanceMethod(class_getSuperclass(theClass), [anItem action]) == theMethod)
		theClass = class_getSuperclass(theClass);
	return [NSBundle bundleForClass:theClass] == [NSBundle mainBundle];
}

static void WalkMenu(NSMenu *aMenu, NSString *aName)
{
	//	Opens the menu, and goes through it with the arrow key.  Each highlighted item shows its explanation
	//	beside the menu.  Then the same for the menus within it.
	//
	//	The arrow key goes on once the item's explanation shows, or after ITEM_LIMIT seconds without it.  (At
	//	first it went on every 0.45 seconds.  On a Mac that stalls for a moment that is too early now and then.)
	NSMutableArray<NSMenuItem *>	*theItems	= [NSMutableArray array];
	NSMutableArray<NSString *>		*theTexts	= [NSMutableArray array];
	NSMutableArray<NSValue *>		*theBoxes	= [NSMutableArray array];
	__block NSMenuItem				*theLast	= nil;		//	the item that was highlighted at the last look
	__block double					theSince	= Now();	//	when it was first seen highlighted, or when the arrow key was pressed
	__block unsigned int			thePresses	= 0;		//	of the arrow key, while nothing was highlighted
	__block bool					theDoneFlag	= false;
	NSTimer							*theTimer;
	NSUInteger						i;
	const char						*theFault;

	gWhere = [NSString stringWithFormat:@"the menu %@", aName];
	PutPointerAway();
	theTimer = [NSTimer timerWithTimeInterval:0.05 repeats:YES block:^(NSTimer *aTimer)
	{
		NSMenuItem	*theItem	= [aMenu highlightedItem];
		NSString	*theText	= ([Explainer() shownExplanation] != nil ? [Explainer() shownExplanation] : @"");
		double		theTime;

		(void) aTimer;
		if (theDoneFlag)
			return;
		gLastSign = Now();
		if (theItem != theLast)
		{
			theLast		= theItem;
			theSince	= Now();
		}
		theTime = Now() - theSince;

		if (theItem == nil)	//	The menu has just opened.
		{
			if (theTime < 0.45)
				return;
			theDoneFlag = (++thePresses > 10);
		}
		else
		if ([theItems containsObject:theItem])
		{
			//	Either the press of the arrow key is still on its way, or the walk has come round to the first item,
			//	or there is no further one.
			if (theItem == [theItems lastObject] && theTime < 2.0)
				return;
			theDoneFlag = true;
		}
		else
		{
			if ([theItem explanation] != nil)
			{
				if ( ! [theText isEqualToString:[theItem explanation]] && theTime < ITEM_LIMIT)
					return;
				gLongestItem = MAX(gLongestItem, theTime);
			}
			else
			if (theTime < 0.45)	//	(one that shouldn't show would show by then)
				return;
			[theItems addObject:theItem];
			[theTexts addObject:theText];
			[theBoxes addObject:[NSValue valueWithRect:[Explainer() shownFrame]]];
		}

		if (theDoneFlag)
			[aMenu cancelTracking];
		else
		{
			theSince = Now();
			[NSApp postEvent:KeyEvent(NSDownArrowFunctionKey, 125, NSEventModifierFlagNumericPad | NSEventModifierFlagFunction) atStart:NO];
		}
	}];
	[[NSRunLoop mainRunLoop] addTimer:theTimer forMode:NSRunLoopCommonModes];
	(void) [aMenu popUpMenuPositioningItem:nil atLocation:NSMakePoint(NSMinX(ScreenRoom()) + 60.0, NSMaxY(ScreenRoom()) - 10.0) inView:nil];
	[theTimer invalidate];
	RunFor(0.3);

	CHECK([theItems count] > 0, @"the arrow key highlights its items");
	for (i = 0; i < [theItems count]; i++)
	{
		if ([theItems[i] explanation] == nil)
			CHECK([theTexts[i] length] == 0, @"“%@” has no explanation, but this one shows:  “%@”", [theItems[i] title], theTexts[i]);
		if ( ! IsOurOwn(theItems[i]) && [theItems[i] explanation] == nil && [theItems[i] submenu] == nil )
			continue;
		if ([theItems[i] submenu] != nil && [theItems[i] explanation] == nil)
			continue;	//	a menu's name;  its items explain themselves
		gNumItems++;
		CHECK([theItems[i] explanation] != nil, @"“%@” has no explanation", [theItems[i] title]);
		if ([theItems[i] explanation] == nil)
			continue;
		CHECK([theTexts[i] isEqualToString:[theItems[i] explanation]], @"“%@”:  its explanation doesn't show (“%@” shows)", [theItems[i] title], theTexts[i]);
		theFault = WhatIsWrongWithExplanation([[theItems[i] explanation] UTF8String]);
		CHECK(theFault == NULL, @"“%@”:  %s:  “%@”", [theItems[i] title], theFault, [theItems[i] explanation]);
		if ([theTexts[i] length] > 0)
			CHECK(NSContainsRect(ScreenRoom(), [theBoxes[i] rectValue]), @"“%@”:  its explanation isn't wholly on the screen (%@)", [theItems[i] title],
				NSStringFromRect([theBoxes[i] rectValue]));
	}
	for (NSMenuItem *theItem in [aMenu itemArray])	//	those that can't be chosen now, which the arrow key passes over
		if ( ! [theItems containsObject:theItem] && ! [theItem isHidden] && [theItem submenu] == nil && IsOurOwn(theItem) )
		{
			gNumItems++;
			CHECK([theItem explanation] != nil && WhatIsWrongWithExplanation([[theItem explanation] UTF8String]) == NULL,
				@"“%@”, dimmed, has no good explanation (“%@”)", [theItem title], [theItem explanation]);
			CHECK( ! [theItem isEnabled], @"“%@” isn't dimmed, but the arrow key doesn't come to it", [theItem title]);
		}
	for (NSMenuItem *theItem in [aMenu itemArray])
		if ([theItem submenu] != nil && [theItem submenu] != [NSApp servicesMenu] && [theItem isEnabled])
			for (NSMenuItem *theInnerItem in [[theItem submenu] itemArray])
				if (IsOurOwn(theInnerItem))	//	(not macOS's own, such as Move & Resize)
				{
					WalkMenu([theItem submenu], [NSString stringWithFormat:@"%@ > %@", aName, [theItem title]]);
					break;
				}
}

static void ChooseTwice(SEL anAction, NSInteger aTag, NSString *aName)
{
	//	A menu's item that turns something on, or shows something, and off again
	NSMenuItem			*theItem	= ItemWithAction([NSApp mainMenu], anAction, aTag);
	NSDictionary		*theBefore;
	NSControlStateValue	theState;
	NSString			*theTitle;
	NSArray<NSString *>	*theDifferences;

	gWhere = @"the menus' on/off items";
	CHECK(theItem != nil, @"the menus have “%@”", aName);
	if (theItem == nil)
		return;
	gNumPressed++;
	[[theItem menu] update];
	theState	= [theItem state];
	theTitle	= [theItem title];
	theBefore	= Snapshot();
	CHECK([theItem isEnabled], @"“%@” can be chosen", aName);
	ChooseItem(theItem);
	[[theItem menu] update];
	theDifferences = Differences(theBefore, Snapshot());
	CHECK([theDifferences count] > 0, @"“%@”:  choosing it changes nothing", aName);
	CHECK([theItem state] != theState || ! [[theItem title] isEqualToString:theTitle], @"“%@”:  it doesn't show that it's been chosen", aName);
	ChooseItem(theItem);
	[[theItem menu] update];
	CHECK([theItem state] == theState && [[theItem title] isEqualToString:theTitle], @"“%@”:  chosen twice, it's “%@”, %s", aName, [theItem title],
		([theItem state] == NSControlStateValueOn ? "on" : "off"));
	//	(A button of the panel's that is colored while its window is in sight looks twice a second whether it is.  And the Mac
	//	says only a moment after the Deep Field window has gone that a window which it covered can be seen again.)
	(void) WaitUntil(1.5, ^bool(void) { return [Differences(theBefore, Snapshot()) count] == 0; });
	theDifferences = Differences(theBefore, Snapshot());
	CHECK([theDifferences count] == 0, @"“%@”:  chosen twice, it leaves %lu things changed:  %@", aName, (unsigned long) [theDifferences count], FirstOf(theDifferences));
}

static void ChooseTwiceIn(NSPopUpButton *aList, NSString *anItem)
{
	//	The same for an item of a window's pull-down list, which makes its items anew whenever one is chosen.
	//	The item gets a check mark, and the list's own name changes too (but for an item that only adds something).
	NSMenuItem			*theItem	= [aList itemWithTitle:anItem];
	NSDictionary		*theBefore;
	NSArray<NSString *>	*theDifferences;

	CHECK(theItem != nil && [theItem isEnabled], @"the list has “%@”, which can be chosen", anItem);
	if (theItem == nil || ! [theItem isEnabled])
		return;
	gNumPressed++;
	theBefore = Snapshot();
	CHECK([theItem state] == NSControlStateValueOff, @"“%@” is off at first", anItem);
	ChooseItem(theItem);
	theDifferences	= Differences(theBefore, Snapshot());
	theItem			= [aList itemWithTitle:anItem];
	CHECK([theDifferences count] > 0 && [theItem state] == NSControlStateValueOn, @"“%@”:  chosen, it's on, and shows that", anItem);
	ChooseItem(theItem);
	theItem			= [aList itemWithTitle:anItem];
	theDifferences	= Differences(theBefore, Snapshot());
	CHECK([theItem state] == NSControlStateValueOff && [theDifferences count] == 0, @"“%@”:  chosen twice, it leaves %lu things changed:  %@", anItem,
		(unsigned long) [theDifferences count], FirstOf(theDifferences));
}


#pragma mark -
#pragma mark the windows, one after another

static void HidePanels(bool aFlag)	//	the Deep Tiling panel and the Maps float over the other windows
{
	static bool	thePanelFlag	= false,
				theMapsFlag		= false;

	if (aFlag)
	{
		thePanelFlag	= [PanelNow() isVisible];
		theMapsFlag		= (Maps() != nil && [[Maps() window] isVisible]);
		[PanelNow() orderOut:nil];
		if (theMapsFlag)
			[[Maps() window] orderOut:nil];
	}
	else
	{
		if (thePanelFlag)
			[PanelNow() orderFront:nil];
		if (theMapsFlag)
			[[Maps() window] orderFront:nil];
	}
	RunFor(0.1);
}

static void TestStart(void)
{
	NSWindow	*theHelp		= [(GeometryGamesAppDelegate *) [NSApp delegate] helpWindow];
	NSString	*theScrollBars	= [[NSUserDefaults standardUserDefaults] stringForKey:@"AppleShowScrollBars"];	//	as System Settings has them for all programs

	gWhere = @"the start";
	if ( ! [NSApp isActive] )
		[NSApp activateIgnoringOtherApps:YES];
	CHECK(WaitUntil(8.0, ^bool(void) { return [NSApp isActive]; }), @"the program is in front");
	CHECK([Explainer() isOn], @"the explanations are on, though nobody has turned them on");
	CHECK(fabs([Explainer() delay] - 0.5) < 1.0e-9 && fabs([Explainer() textSize] - 16.0) < 1.0e-9,
		@"they come after half a second, in letters of 16 points (%g, %g)", [Explainer() delay], [Explainer() textSize]);
	CHECK(ColorsChoiceSetting() == ColorsFollowMac && [NSApp appearance] == nil && LooksAsTheMac(), @"the windows are light or dark as the Mac has them (%@)", PlainAppearance());
	if ([theScrollBars isEqualToString:@"Always"] || [theScrollBars isEqualToString:@"WhenScrolling"])
		CHECK(([NSScroller preferredScrollerStyle] == NSScrollerStyleLegacy) == [theScrollBars isEqualToString:@"Always"], @"its scroll bars show as the Mac has them (%@)", theScrollBars);
	CHECK([theHelp isVisible], @"How to Fly shows at the start");
	CheckOnScreen(theHelp);
	PutPointerAway();
	CHECK(WaitUntil(20.0, ^bool(void) { return PageShows(PageIn([theHelp contentView])); }), @"and its page, once it has loaded");
	CheckInk();
	CheckPageOnScreen(PageIn([theHelp contentView]), @"at-the-start");
	CheckOnScreen(MainWindow());
	CheckOnScreen(PanelNow());

	//	The key, from the main window
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.3);
	PressBackslash();
	CHECK( ! [Explainer() isOn] && [[Explainer() shownMessage] length] > 0, @"the key turns them off, and says so (“%@”)", [Explainer() shownMessage]);
	PressBackslash();
	CHECK([Explainer() isOn] && [[Explainer() shownMessage] length] > 0, @"and on again (“%@”)", [Explainer() shownMessage]);

	[Explainer() setDelay:gExplanationDelays[0].itsValue];	//	(test 26 has measured the times)
	[theHelp close];
	RunFor(0.3);

	//	The test's own folders for saved views and notes, and a clipboard of its own;  and the Deep Field's two
	//	switches on, so that the program does nothing ahead of time, and the windows change only by the test's own
	//	clicks.
	[[CurvedSpacesSavedViews sharedViews] setFolder:[gFolder stringByAppendingPathComponent:@"Saved Views"]];
	[Notebook() setFolder:[gFolder stringByAppendingPathComponent:@"Notes"]];
	[Notebook() setPasteboard:[NSPasteboard pasteboardWithUniqueName]];
	[[NSUserDefaults standardUserDefaults] setBool:YES forKey:kPrefSaveDownloads];
	[[NSUserDefaults standardUserDefaults] setBool:YES forKey:kPrefSaveDiskSpace];
}

static bool WriteStandInPicture(NSString *aPath, NSInteger aWidth, NSInteger aHeight)
{
	//	Bright squares on a dark sky, as a TIFF file or, by the name's ending, a PNG file
	NSBitmapImageRep	*thePicture;
	NSData				*theData;
	unsigned char		*theRow;
	bool				theBrightFlag,
						theResult;
	NSInteger			x,
						y;

	@autoreleasepool
	{
		thePicture = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:aWidth pixelsHigh:aHeight
						bitsPerSample:8 samplesPerPixel:3 hasAlpha:NO isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace
						bytesPerRow:3 * aWidth bitsPerPixel:24];
		for (y = 0; y < aHeight; y++)
		{
			theRow = [thePicture bitmapData] + y * [thePicture bytesPerRow];
			for (x = 0; x < aWidth; x++)
			{
				theBrightFlag	= ((x / 64) % 7 == 0 && (y / 64) % 5 == 0);
				theRow[3*x + 0]	= (unsigned char) (theBrightFlag ? 220 : 12);
				theRow[3*x + 1]	= (unsigned char) (theBrightFlag ? 190 : 12);
				theRow[3*x + 2]	= (unsigned char) (theBrightFlag ? 150 : 16);
			}
		}
		theData = ([[aPath pathExtension] isEqualToString:@"png"] ? [thePicture representationUsingType:NSBitmapImageFileTypePNG properties:@{}] :
						[thePicture TIFFRepresentationUsingCompression:NSTIFFCompressionLZW factor:0.0]);
		theResult = [theData writeToFile:aPath atomically:YES];
	}
	return theResult;
}

static void MakeStandInField(void)
{
	//	The fields' pictures aren't in the program that GitHub builds.  A picture of the test's own, of the
	//	same size, stands in for the Ultra Deep Field's file, as if it had been downloaded to a folder of the test's own.
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	const DeepFieldInfo	*theField	= DeepFieldWithKey(@"HUDF_2004");

	gWhere = @"the stand-in for the Ultra Deep Field";
	[theLibrary setBundleFolder:	[gFolder stringByAppendingPathComponent:@"Deep Fields"]];
	[theLibrary setDownloadFolder:	[gFolder stringByAppendingPathComponent:@"Downloaded"]];
	[theLibrary setCacheFolder:		[gFolder stringByAppendingPathComponent:@"Prepared"]];
	for (NSString *thePath in @[[theLibrary bundleFolder], [theLibrary downloadFolder], [theLibrary cacheFolder]])
		(void) [[NSFileManager defaultManager] createDirectoryAtPath:thePath withIntermediateDirectories:YES attributes:nil error:NULL];
	CHECK(WriteStandInPicture([[theLibrary downloadFolder] stringByAppendingPathComponent:@(theField->itsFile)], theField->itsWidthPx, theField->itsHeightPx), @"it is made");
}

static void ShowField(NSString *aKey)
{
	[Field() chooseFieldWithKey:aKey];
	CHECK(WaitUntil(120.0, ^bool(void) { return [[Field() fieldView] pyramid] != nil; }), @"the picture of %@ is prepared", aKey);
	RunFor(0.5);
}

static bool OpensInTheClear(NSWindow *aWindow)
{
	//	As it opens for the first time, a window isn't covered by the Deep Tiling panel or another one that floats over it, if
	//	there is a place on the screen where none would cover it.  Returns whether there is.
	const NSRect				theFrame		= [aWindow frame];
	NSRect						thePlace		= theFrame;
	NSMutableArray<NSWindow *>	*thePanels		= [NSMutableArray array];
	bool						theRoomFlag		= false,
								theCoveredFlag	= false;

	for (NSWindow *theOther in [NSApp windows])
		if (theOther != aWindow && [theOther isVisible] && [theOther level] == NSFloatingWindowLevel && ! [theOther ignoresMouseEvents])
			[thePanels addObject:theOther];
	CHECK([thePanels containsObject:PanelNow()], @"the Deep Tiling panel floats over “%@”", [aWindow title]);
	for (thePlace.origin.x = NSMinX(ScreenRoom()); ! theRoomFlag && NSMaxX(thePlace) <= NSMaxX(ScreenRoom()); thePlace.origin.x += 1.0)
	{
		theRoomFlag = true;
		for (NSWindow *thePanel in thePanels)
			if (NSIntersectsRect(NSInsetRect([thePanel frame], -8.0, 0.0), thePlace))	//	with 8 points between them
				theRoomFlag = false;
	}
	for (NSWindow *thePanel in thePanels)
		if (NSIntersectsRect([thePanel frame], theFrame))
			theCoveredFlag = true;
	CHECK( ! (theRoomFlag && theCoveredFlag), @"“%@” opens beside the panel, where there is room for it (%@, the panel %@)", [aWindow title], NSStringFromRect(theFrame),
		NSStringFromRect([PanelNow() frame]));
	fprintf(stderr, "explanations:  note:  “%s” opens at %s, %s\n", [[aWindow title] UTF8String], [NSStringFromRect(theFrame) UTF8String],
		( ! theCoveredFlag ? "beside the panel" : "in part under the panel, since there's no room beside it"));
	return theRoomFlag;
}

static void OpenEachOnce(void)
{
	//	Each window is made when it first opens, and the program notes that for good.  All of them open once
	//	now and close again, so that the later comparisons show only what a button does.
	const SEL			theActions[]	= {@selector(commandDeepField:), @selector(commandDeepFieldDownloads:), @selector(commandSavedViews:),
											@selector(commandMaps:), @selector(commandSettings:), @selector(commandCheatSheet:), @selector(commandAboutDeepTiling:)};
	NSMutableSet		*theOpenOnes	= [NSMutableSet set];
	NSString			*theFirstField	= nil;
	unsigned int		theNumOpened	= 0,
						theNumClear		= 0;	//	for which there was room beside the panel
	size_t				i;

	gWhere = @"the windows, opened once";
	for (NSWindow *theWindow in [NSApp windows])
		if ([theWindow isVisible])
			[theOpenOnes addObject:theWindow];
	for (i = 0; i < sizeof(theActions) / sizeof(theActions[0]); i++)
	{
		[MainWindow() makeKeyAndOrderFront:nil];
		RunFor(0.2);
		if (theActions[i] == @selector(commandSettings:))
		{
			//	It takes its place beside what floats there when it's made, so that must wait until it opens.
			[[[[NSApp mainMenu] itemAtIndex:0] submenu] update];
			CHECK([[[NSApp windows] valueForKey:@"title"] indexOfObject:@"Settings"] == NSNotFound, @"the Settings window isn't made before it opens");
		}
		ChooseCommand(theActions[i]);
		if (theActions[i] == @selector(commandDeepField:) && Field() != nil)	//	the picture is prepared once, too
		{
			theFirstField = [[[Field() fieldPopUp] selectedItem] representedObject];
			ShowField(@"HUDF_2004");
			if ([theFirstField isKindOfClass:[NSString class]])
				[Field() chooseFieldWithKey:theFirstField];
			RunFor(0.5);
		}
		for (NSWindow *theWindow in [NSApp windows])
			if ([theWindow isVisible] && ! [theWindow ignoresMouseEvents] && ! [theOpenOnes containsObject:theWindow])
			{
				theNumOpened++;
				CheckOnScreen(theWindow);
				if ([theWindow level] < NSFloatingWindowLevel && theActions[i] != @selector(commandDeepField:))	//	(the panel steps aside for that one)
					theNumClear += (OpensInTheClear(theWindow) ? 1 : 0);
				FitOnScreen(theWindow);
				CHECK(HasRoundLook([theWindow contentView]), @"“%@” has the plain round look", [theWindow title]);
				CheckLayoutOf([theWindow contentView], [NSString stringWithFormat:@"“%@”:  ", [theWindow title]]);
				[theWindow close];
			}
		RunFor(0.3);
	}
	CHECK(theNumOpened == sizeof(theActions) / sizeof(theActions[0]), @"%u windows have opened", theNumOpened);
	CHECK(theNumClear > 0, @"there was room beside the panel for %u of them", theNumClear);
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
}

static NSButton *RowButton(NSView *aView)	//	the first row's "…" that can be pressed
{
	for (NSView *theControl in ControlsIn(aView))
		if ([theControl isKindOfClass:[NSButton class]] && [[(NSButton *) theControl title] isEqualToString:@"…"] && [(NSButton *) theControl isEnabled])
			return (NSButton *) theControl;
	return nil;
}

static void TestObjectRows(NSView *aTab)
{
	//	Add a kind, until the tab shows all eight rows of objects several per tile.  The pointer rests on those
	//	that have come, and their boxes are pressed twice.  Then the rows' own buttons remove them again.
	NSArray<NSButton *>	*theFirstBoxes	= OnOffButtonsIn(aTab);
	NSButton			*theAddButton	= ButtonTitled(aTab, @"Add a kind"),
						*theLast;
	unsigned int		theNumAdded		= 0,
						i;

	gWhere = @"the Objects tab with all of its rows";
	CHECK([theAddButton isEnabled], @"it has the button Add a kind");
	while ([theAddButton isEnabled] && theNumAdded < 2 * MAX_SEVERAL_KINDS)
	{
		Press(theAddButton);
		theNumAdded++;
	}
	CHECK(theNumAdded > 0 && theNumAdded < MAX_SEVERAL_KINDS, @"%u rows have come, and then the button is dimmed", theNumAdded);
	RestOnAllIn(aTab, gWhere);
	CheckLayoutOf([PanelNow() contentView], @"");
	for (NSButton *theBox in OnOffButtonsIn(aTab))
		if ( ! [theFirstBoxes containsObject:theBox] && [theBox isEnabled] )
			PressTwice(theBox, true);
	for (i = 0; i < theNumAdded; i++)
	{
		theLast = nil;
		for (NSView *theControl in ControlsIn(aTab))
			if ([theControl isKindOfClass:[NSButton class]] && [[(NSButton *) theControl title] isEqualToString:@"−"]
			 && (theLast == nil || [theControl tag] > [theLast tag]))
			{
				theLast = (NSButton *) theControl;
			}
		CHECK(theLast != nil, @"a row has the button that removes it");
		Press(theLast);
	}
	CHECK([OnOffButtonsIn(aTab) isEqualToArray:theFirstBoxes], @"the rows have gone again");
}

static void TestPanel(void)
{
	NSTabView		*theTabs;
	NSView			*theContent,
					*theTab;
	NSButton		*theButton;
	NSPopover		*(^theFillPopover)(void);
	NSPoint			thePoint;
	double			theWidth;
	unsigned int	theNumWithout	= 0,
					theNumChecked	= 0,
					s;
	NSInteger		i;
	NSString		*theText;
	bool			theMenuFlag		= false;

	//	The question before all defaults are restored, and then a well-known start
	gWhere = @"the panel";
	if ( ! [PanelNow() isVisible] )
		ChooseCommand(@selector(commandDeepTilingPanel:));
	[gController setDeepTilingPanelForm:1];	//	Tabs
	RunFor(0.5);
	FitOnScreen(PanelNow());
	(void) Answer(@"Cancel", @"the question of Restore All Defaults…", true, nil, ^{ Press(ButtonTitled([PanelNow() contentView], @"Restore All Defaults…")); });
	theTabs = [gController valueForKey:@"itsTabView"];
	[theTabs selectTabViewItemAtIndex:0];
	RunFor(0.2);
	theButton = ButtonTitled([[theTabs selectedTabViewItem] view], @"Hyperbolic First");
	CHECK(theButton != nil, @"the Space tab names Hyperbolic First");
	Press(theButton);
	ChooseCommand(@selector(commandRestoreSpaceDefaults:));
	RunFor(0.5);

	//	The tabs, each with its on/off buttons
	gWhere = @"the panel's tabs";
	PutPointerAway();
	RestOnTabs([gController valueForKey:@"itsTabBar"]);
	for (i = 0; i < [theTabs numberOfTabViewItems]; i++)
	{
		[theTabs selectTabViewItemAtIndex:i];
		RunFor(0.3);
		theTab	= [[theTabs selectedTabViewItem] view];
		theText	= [NSString stringWithFormat:@"the %@ tab", [[theTabs selectedTabViewItem] label]];
		RestOnAllIn(theTab, theText);
		CheckLayoutOf([PanelNow() contentView], @"");	//	(with the bar of tabs and what stands below them)
		if (i == 3)
			WritePicture(@"explanation-objects-tab.jpg", nil);
		for (NSView *theControl in ControlsIn(theTab))	//	the menu that a Control-click on a slider opens, once
			if ( ! theMenuFlag && [theControl isKindOfClass:[NSSlider class]] && [[theControl menu] numberOfItems] > 0 )
			{
				theMenuFlag = true;
				WalkMenu([theControl menu], @"that a Control-click on a slider opens");
			}
		PressAllTwice(theTab, theText);
		if (i == 0)
			TestSpaces(theTab, theText);
		if (i == 3)
			TestObjectRows(theTab);
	}
	CHECK(theMenuFlag, @"the sliders have a menu of their own");
	RestOnAllIn([gController valueForKey:@"itsBottomView"], @"the panel's bottom");

	//	The telescope's tiling needs a narrow view.
	gWhere		= @"the Tiling tab with a narrow view";
	theWidth	= [gController deepFieldMainFieldOfView];
	[gController deepFieldSetMainFieldOfView:1.0];
	[theTabs selectTabViewItemAtIndex:2];
	RunFor(0.5);
	theButton = ButtonTitled([[theTabs selectedTabViewItem] view], @"Build along this view");
	CHECK(theButton != nil && [theButton isEnabled], @"Build along this view can be pressed");
	if ([theButton isEnabled])
		PressTwice(theButton, true);
	[gController deepFieldSetMainFieldOfView:theWidth];
	RunFor(0.3);
	[theTabs selectTabViewItemAtIndex:[theTabs numberOfTabViewItems] - 1];
	RunFor(0.3);

	//	The Synthetic tab once more, with the field on:  more of it can be used
	gWhere		= @"the Synthetic tab";
	theTab		= [[theTabs selectedTabViewItem] view];
	theButton	= ButtonTitled(theTab, @"Show a synthetic deep field in place of the tiling");
	CHECK(theButton != nil, @"it has the box that shows the field");
	if (theButton != nil)
	{
		Press(theButton);
		CHECK([gController syntheticFieldShows], @"its box turns the field on");
		RunFor(0.5);
		PressAllTwice(theTab, @"the Synthetic tab with the field on");
		gWhere = @"the Synthetic tab";
		Press(theButton);
		CHECK( ! [gController syntheticFieldShows], @"and off again");
	}

	//	The Fill popover, which the same button opens and closes;  and its contents for every row of the Objects tab
	[theTabs selectTabViewItemAtIndex:3];
	RunFor(0.3);
	gWhere			= @"the Fill popover";
	theTab			= [[theTabs selectedTabViewItem] view];
	theFillPopover	= ^NSPopover *(void) { return [gController valueForKey:@"itsFillPopover"]; };
	theButton		= nil;
	for (NSView *theControl in ControlsIn(theTab))
		if ([theControl isKindOfClass:[NSButton class]] && [[(NSButton *) theControl title] hasPrefix:@"Fill…"])
			theButton = (NSButton *) theControl;
	CHECK(theButton != nil, @"the Objects tab has the button Fill…");
	PressPopoverTwice(theButton, theFillPopover);
	PressPopoverTwice(RowButton(theTab), theFillPopover);
	if (theButton != nil)
		ScrollIntoSight(theButton);
	for (s = 0; s < NUM_OBJECT_SLOTS + 1 && theButton != nil; s++)	//	(one past the rows:  all rows at once)
	{
		[gController showFillPopoverForSlot:s relativeToView:theButton];
		RunFor(0.5);
		if ( ! [theFillPopover() isShown] )
			continue;	//	(a row that isn't there)
		RestOnAllIn([[theFillPopover() contentViewController] view], [NSString stringWithFormat:@"the Fill popover of row %u", s]);
		if (s == 3)
			WritePicture(@"explanation-fill-popover.jpg", nil);
		[theFillPopover() close];
		RunFor(0.3);
	}

	//	The panel's other two forms
	[gController setDeepTilingPanelForm:0];
	RunFor(0.4);
	FitOnScreen(PanelNow());
	RestOnAllIn([PanelNow() contentView], @"the panel's Simple form");
	PressAllTwice([PanelNow() contentView], @"the panel's Simple form");
	TestSpaces([PanelNow() contentView], @"the panel's Simple form");
	[gController setDeepTilingPanelForm:2];
	RunFor(0.4);
	FitOnScreen(PanelNow());
	gWhere		= @"all tabs at once";
	theContent	= [PanelNow() contentView];
	CheckLayoutOf(theContent, @"");
	for (NSView *theControl in ControlsIn(theContent))	//	the tabs' own controls, which the pointer has been on
	{
		theNumChecked++;
		if ( ! FindPlaceOn(theControl, &thePoint) || [Explainer() explanationAtPoint:thePoint controlFrame:NULL] == nil )
		{
			theNumWithout++;
			CHECK(false, @"%@ has no explanation here", NameOf(theControl));
		}
	}
	CHECK(theNumChecked > 100 && theNumWithout == 0, @"all of its %u controls have an explanation (%u don't)", theNumChecked, theNumWithout);
	[gController setDeepTilingPanelForm:1];
	RunFor(0.3);
}

static bool PanelContentsFrom(CGFloat *aTop, CGFloat *aRest)	//	true if they scroll:  how far they're down now, and how far they can go
{
	NSScrollView	*theScroll	= ([[PanelNow() contentView] isKindOfClass:[NSScrollView class]] ? (NSScrollView *) [PanelNow() contentView] : nil);
	const NSRect	theShown	= [[theScroll contentView] bounds];
	const CGFloat	theHeight	= NSHeight([(NSView *) [gController valueForKey:@"panelContents"] frame]);

	*aTop	= (theScroll != nil ? theHeight - NSMaxY(theShown) : 0.0);
	*aRest	= (theScroll != nil ? theHeight - NSHeight(theShown) : 0.0);
	return theScroll != nil;
}

static void ScrollPanelTo(CGFloat aTop)
{
	NSScrollView	*theScroll	= (NSScrollView *) [PanelNow() contentView];
	const CGFloat	theHeight	= NSHeight([(NSView *) [gController valueForKey:@"panelContents"] frame]);

	[[theScroll contentView] scrollToPoint:NSMakePoint(0.0, theHeight - NSHeight([[theScroll contentView] bounds]) - aTop)];
	[theScroll reflectScrolledClipView:[theScroll contentView]];
}

static void CheckPanelPlace(NSString *aWhen)	//	wholly in its room, and scrolling if it must
{
	const NSRect	theRoom		= [[gController valueForKey:@"panelScreenRoom"] rectValue],
					thePanel	= [PanelNow() frame];
	const NSSize	theWhole	= [(NSView *) [gController valueForKey:@"panelContents"] frame].size;
	const CGFloat	theTitleBar	= NSHeight(thePanel) - NSHeight([[PanelNow() contentView] frame]);
	CGFloat			theTop,
					theRest;
	const bool		theScrollFlag	= PanelContentsFrom(&theTop, &theRest);

	CHECK(NSContainsRect(NSInsetRect(theRoom, -0.5, -0.5), thePanel), @"%@ the panel is wholly in the room that it has (%@ of %@)", aWhen,
		NSStringFromRect(thePanel), NSStringFromRect(theRoom));
	CHECK(theScrollFlag == (theWhole.height + theTitleBar + 4.0 > NSHeight(theRoom) || theWhole.width + 8.0 > NSWidth(theRoom)),
		@"%@ its contents %s (%@ in %@)", aWhen, (theScrollFlag ? "scroll only where they must" : "scroll where they must"), NSStringFromSize(theWhole), NSStringFromRect(theRoom));
	if (theRest > 0.5)
		CHECK(NSHeight(thePanel) > NSHeight(theRoom) - 5.0, @"%@ it's as high as the room allows (%g of %g)", aWhen, NSHeight(thePanel), NSHeight(theRoom));
}

static void TestPanelOnLowScreens(void)
{
	//	On a screen without the room for its contents the panel is as high as the screen allows, and they scroll:  its top
	//	shows first, every control comes whole into reach, and nothing slides sideways to make place for a scroll bar.
	static const CGFloat	theRooms[]	= {0.0, 560.0, 420.0};	//	how high the room is:  0.0 is this screen's own
	static const char		*theForms[]	= {"Simple", "Tabs", "All"};
	NSTabView				*theTabs	= [gController valueForKey:@"itsTabView"];
	NSView					*theWhole;
	NSRect					theShown;
	CGFloat					theTop		= 0.0,
							theRest		= 0.0,
							theOldTop;
	int						theForm,
							r;
	NSInteger				i;

	for (theForm = 0; theForm < 3; theForm++)
		for (r = 0; r < 3; r++)
		{
			gWhere = [NSString stringWithFormat:@"the panel's form %s, %@", theForms[theForm],
						(theRooms[r] > 0.0 ? [NSString stringWithFormat:@"with a room of %g points", theRooms[r]] : @"on this screen")];
			[gController setValue:@(theRooms[r]) forKey:@"itsPanelTestHeight"];
			[gController setDeepTilingPanelForm:(theForm + 1) % 3];
			[gController setDeepTilingPanelForm:theForm];
			RunFor(0.3);
			CheckPanelPlace(@"just chosen,");
			theWhole = [gController valueForKey:@"panelContents"];
			if (PanelContentsFrom(&theTop, &theRest))
			{
				CHECK(fabs(theTop) < 0.5, @"a form that has just been chosen shows its top (%g points down)", theTop);
				theShown = [[(NSScrollView *) [PanelNow() contentView] contentView] bounds];
				if (theForm < 2)
					CHECK(NSWidth(theShown) > NSWidth([theWhole frame]) - 0.5, @"nothing slides sideways (%g of %g points show)", NSWidth(theShown), NSWidth([theWhole frame]));

				//	Laid out again as it is, as when a row of objects is added, it stays where it was.
				theOldTop = fmin(60.0, floor(0.5 * theRest));
				ScrollPanelTo(theOldTop);
				[gController layOutDeepTilingPanel];
				RunFor(0.1);
				CHECK(PanelContentsFrom(&theTop, &theRest) && fabs(theTop - theOldTop) < 1.0, @"laid out again, it's still %g points down (%g)", theOldTop, theTop);
				CheckPanelPlace(@"laid out again,");
			}
			if (r == 2)
				for (i = 0; i < (theForm == 1 ? [theTabs numberOfTabViewItems] : 1); i++)
				{
					if (theForm == 1)
					{
						[theTabs selectTabViewItemAtIndex:i];
						RunFor(0.2);
					}
					CheckAllInReach([PanelNow() contentView]);
				}
		}

	//	Another screen, or the same one with other settings, while the panel is open
	gWhere = @"the panel when the screen changes";
	[gController setDeepTilingPanelForm:1];
	for (r = 2; r >= 0; r--)
	{
		[gController setValue:@(theRooms[r]) forKey:@"itsPanelTestHeight"];
		[[NSNotificationCenter defaultCenter] postNotificationName:(r == 1 ? NSPreferredScrollerStyleDidChangeNotification : NSApplicationDidChangeScreenParametersNotification)
															object:NSApp];
		RunFor(0.3);
		CheckPanelPlace([NSString stringWithFormat:@"with a room of %g points now,", theRooms[r]]);
	}
	[theTabs selectTabViewItemAtIndex:0];
	RunFor(0.2);
}

static void TryAtRandom(NSWindow *aWindow, NSTabView *aTabView, int aNumSteps);	//	see below

static void TestPanelSizes(void)
{
	//	The panel with each size of the buttons and letters that the Preferences page offers, on a screen as high as that of a
	//	24-inch iMac, of a 16-inch MacBook Pro, and of GitHub's Mac, each without its menu bar.  All tabs have one size, the one
	//	that was chosen if every tab but the tallest has room for it, and else the largest smaller one.
	static const struct { CGFloat itsRoom, itsFactors[NUM_LOOK_SIZES]; }	theScreens[]	=
	{
		{1230.0, {1.00, 1.25, 1.50}},
		{1080.0, {1.00, 1.25, 1.25}},
		{ 677.0, {1.00, 1.00, 1.00}}
	};
	static const char	*theForms[]	= {"Simple", "Tabs", "All"};
	NSTabView			*theTabs	= [gController valueForKey:@"itsTabView"];
	const CGFloat		theUsual	= ChosenLookFactor();
	CGFloat				theFactor;
	unsigned int		theScreen,
						theSize;
	int					theForm;
	NSInteger			i;

	for (theScreen = 0; theScreen < sizeof(theScreens) / sizeof(theScreens[0]); theScreen++)
		for (theSize = 0; theSize < NUM_LOOK_SIZES; theSize++)
		{
			[gController setValue:@(theScreens[theScreen].itsRoom) forKey:@"itsPanelTestHeight"];
			ChooseLookFactor(gLookSizes[theSize].itsFactor);
			for (theForm = 0; theForm < 3; theForm++)
			{
				gWhere = [NSString stringWithFormat:@"the panel's form %s, %s, with a room of %g points", theForms[theForm], gLookSizes[theSize].itsName, theScreens[theScreen].itsRoom];
				[gController setDeepTilingPanelForm:theForm];
				[gController layOutDeepTilingPanel];
				RunFor(0.2);
				theFactor = FactorIn([PanelNow() contentView]);
				CHECK(fabs(theFactor - [gController panelFactor]) < 1.0e-6 && theFactor <= gLookSizes[theSize].itsFactor + 1.0e-6,
					@"it shows at %g percent, where there is room for %g", 100.0 * theFactor, 100.0 * [gController panelFactor]);
				if (theForm == 1)
					CHECK(fabs(theFactor - theScreens[theScreen].itsFactors[theSize]) < 1.0e-6, @"it shows at %g percent, not at %g", 100.0 * theFactor,
						100.0 * theScreens[theScreen].itsFactors[theSize]);
				for (i = 0; i < (theForm == 1 ? [theTabs numberOfTabViewItems] : 1); i++)
				{
					if (theForm == 1)
					{
						[theTabs selectTabViewItemAtIndex:i];
						RunFor(0.2);
					}
					CheckPanelPlace(theForm == 1 ? [NSString stringWithFormat:@"with the tab %@", [[theTabs selectedTabViewItem] label]] : @"here");
					CheckLayoutOf([PanelNow() contentView], (theForm == 1 ? [NSString stringWithFormat:@"the tab %@:  ", [[theTabs selectedTabViewItem] label]] : @""));
				}
				TryAtRandom(PanelNow(), (theForm == 1 ? theTabs : nil), 16);
			}
		}
	[gController setValue:@0.0 forKey:@"itsPanelTestHeight"];
	ChooseLookFactor(theUsual);
	[gController setDeepTilingPanelForm:1];
	[theTabs selectTabViewItemAtIndex:0];
	RunFor(0.3);
}

static void NotePanel(NSTabView *aTabView, NSMutableDictionary<NSString *, NSValue *> *somePlaces)	//	with each of its tabs
{
	NSInteger	i;

	for (i = 0; i < [aTabView numberOfTabViewItems]; i++)
	{
		NSTabViewItem	*theItem	= [aTabView tabViewItemAtIndex:i];

		[aTabView selectTabViewItemAtIndex:i];
		RunFor(0.1);
		NotePlaces([theItem view], [theItem label], somePlaces);
		[somePlaces setObject:[NSValue valueWithRect:(NSRect){NSZeroPoint, OwnFrame(aTabView).size}] forKey:[[theItem label] stringByAppendingString:@", the room that it gets"]];
	}
}

static void TestPanelStaysPut(void)
{
	//	In the larger sizes a point is one and a quarter of the screen's pixels, or one and a half.  A place that was rounded to
	//	a pixel at each step would creep along.  So after many changes of the tab, the form and the size each control of the
	//	panel is where it was, and each tab as tall.
	static const int		theForms[]		= {2, 1, 0, 1, 2, 0, 1};	//	0:  Simple,  1:  Tabs,  2:  All
	static const CGFloat	theFactors[]	= {1.5, 1.0, 1.25};
	NSTabView				*theTabs		= [gController valueForKey:@"itsTabView"];
	const CGFloat			theUsual		= ChosenLookFactor();
	NSMutableDictionary<NSString *, NSValue *>	*theOldPlaces	= [NSMutableDictionary dictionary],
												*theNewPlaces;
	size_t					j;
	int						theRound;
	NSInteger				i;

	gWhere = @"the panel, after many changes";
	[gController setValue:@1230.0 forKey:@"itsPanelTestHeight"];
	ChooseLookFactor(1.25);
	[gController setDeepTilingPanelForm:1];
	[gController layOutDeepTilingPanel];
	RunFor(0.3);
	CHECK(fabs(FactorIn([PanelNow() contentView]) - 1.25) < 1.0e-6, @"it shows at 125 percent (%g)", 100.0*FactorIn([PanelNow() contentView]));
	NotePanel(theTabs, theOldPlaces);
	CHECK([theOldPlaces count] > 100, @"it has more than 100 parts (%lu)", (unsigned long) [theOldPlaces count]);

	for (theRound = 0; theRound < 5; theRound++)
		for (i = 0; i < [theTabs numberOfTabViewItems]; i++)
		{
			[theTabs selectTabViewItemAtIndex:(theRound % 2 == 0 ? i : [theTabs numberOfTabViewItems] - 1 - i)];
			RunFor(0.01);
		}
	theNewPlaces = [NSMutableDictionary dictionary];
	NotePanel(theTabs, theNewPlaces);
	CheckPlaces(theOldPlaces, theNewPlaces, @"after 30 changes of the tab");

	for (j = 0; j < sizeof(theForms)/sizeof(theForms[0]); j++)
	{
		[gController setDeepTilingPanelForm:theForms[j]];
		RunFor(0.1);
	}
	theNewPlaces = [NSMutableDictionary dictionary];
	NotePanel(theTabs, theNewPlaces);
	CheckPlaces(theOldPlaces, theNewPlaces, @"after seven changes of the form");

	for (j = 0; j < sizeof(theFactors)/sizeof(theFactors[0]); j++)
	{
		ChooseLookFactor(theFactors[j]);
		RunFor(0.1);
	}
	theNewPlaces = [NSMutableDictionary dictionary];
	NotePanel(theTabs, theNewPlaces);
	CheckPlaces(theOldPlaces, theNewPlaces, @"after three changes of the size");

	[gController setValue:@0.0 forKey:@"itsPanelTestHeight"];
	ChooseLookFactor(theUsual);
	[gController layOutDeepTilingPanel];
	[theTabs selectTabViewItemAtIndex:0];
	RunFor(0.3);
}

static void TypeBeside(NSView *aView, NSString *aLabel, NSString *aText)	//	in the box that the label names
{
	for (NSView *theControl in ControlsIn(aView))
		if ([theControl isKindOfClass:[NSTextField class]] && [(NSTextField *) theControl isEditable] && [LabelBeside(theControl) isEqualToString:aLabel])
		{
			[(NSTextField *) theControl setStringValue:aText];
			return;
		}
	CHECK(false, @"it has a box beside “%@”", aLabel);
}

static void SetRefused(NSString *aKey, bool aRefusedFlag)	//	as if every source had refused the field's download
{
	DeepFieldDownloadsController	*theController	= [DeepFieldDownloadsController sharedController];
	NSMutableSet<NSString *>		*theRefused		= [theController valueForKey:@"itsRefused"];

	if (aRefusedFlag)
		[theRefused addObject:aKey];
	else
		[theRefused removeObject:aKey];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldDownloadChangedNotification object:theController userInfo:@{@"Key": aKey}];
	RunFor(0.3);
}

static NSString *MissingField(bool aManualFlag)	//	one of the list's that isn't on this Mac:  one that a web browser must download, or one that the program does
{
	const DeepFieldInfo	*theField;

	for (NSMenuItem *theItem in [[Field() fieldPopUp] itemArray])
	{
		theField = ([[theItem representedObject] isKindOfClass:[NSString class]] ? DeepFieldWithKey([theItem representedObject]) : NULL);
		if (theField != NULL && [[DeepFieldLibrary sharedLibrary] pathForField:theField] == nil
		 && (aManualFlag ? theField->itsSource == DeepFieldManual : theField->itsSource != DeepFieldManual && theField->itsPage[0] != 0))
			return [theItem representedObject];
	}
	return nil;
}

static void TestMissingFields(NSWindow *aWindow)
{
	//	The card that offers a field that isn't on this Mac:  one that the program downloads, and one that a web browser must
	NSString		*theMissing	= MissingField(false),
					*theManual	= MissingField(true);
	NSButton		*theButton;
	unsigned int	theRequests;

	gWhere = @"the card of a missing field";
	CHECK(theMissing != nil, @"one of the list's fields isn't on this Mac");
	if (theMissing != nil)
	{
		[Field() chooseFieldWithKey:theMissing];
		RunFor(0.6);
		RestOnAllIn([aWindow contentView], @"the card of a missing field");
		theRequests	= atomic_load(&gNumRequests);
		theButton	= ButtonTitled([aWindow contentView], @"Download");
		CHECK(theButton != nil, @"it has the button Download");
		if (theButton != nil)
			PressTwice(theButton, true);
		CHECK(atomic_load(&gNumRequests) > theRequests, @"Download asks for the file, and the request stays in the test");
		SetRefused(theMissing, true);
		RestOnAllIn([aWindow contentView], @"the card of a field that every source has refused");
		SetRefused(theMissing, false);
	}
	if (theManual != nil)
	{
		[Field() chooseFieldWithKey:theManual];
		RunFor(0.6);
		RestOnAllIn([aWindow contentView], @"the card of a field that a web browser downloads");
	}
}

static void TestBarPlaces(NSWindow *aWindow)
{
	//	The Deep Field window's controls stand in rows, at whole points from the left and from the top of their bar, in their own
	//	measures, in which the bar shows larger or smaller as the window's size allows.  A control that kept its place of another
	//	size, because the new one happened to be where it stood on the screen's pixels already, would be a part of a point away.
	const NSSize				theSizes[]	= {{720.0, 560.0}, {640.0, 609.0}, {480.0, 480.0}, {900.0, 640.0}, {600.0, 640.0}, {1000.0, 500.0}, {640.0, 609.0}};
	const NSRect				theOldFrame	= [aWindow frame];
	NSView						*theBar		= [Field() bar];
	NSMutableArray<NSString *>	*theFaults;
	size_t						i,
								j;

	gWhere = @"the rows of the Deep Field window's controls";
	for (i = 0; i < sizeof(theSizes)/sizeof(theSizes[0]); i++)
	{
		[aWindow setContentSize:theSizes[i]];
		RunFor(0.05);
		theFaults = [NSMutableArray array];
		for (NSView *theControl in [theBar subviews])
		{
			const NSRect	theFrame		= OwnFrame(theControl);
			const CGFloat	theMeasures[4]	= {NSMinX(theFrame), NSHeight([theBar bounds]) - NSMaxY(theFrame), NSWidth(theFrame), NSHeight(theFrame)};

			for (j = 0; j < 4 && fabs(theMeasures[j] - round(theMeasures[j])) < 1.0e-3; j++)
				;
			if (j < 4)
				[theFaults addObject:[NSString stringWithFormat:@"%@ is %.3f from the left and %.3f from the top, %.3f × %.3f points", NameOf(theControl),
					theMeasures[0], theMeasures[1], theMeasures[2], theMeasures[3]]];
		}
		CHECK([[theBar subviews] count] > 10 && [theFaults count] == 0, @"with %.0f × %.0f points, %lu of %lu stand off their place:  %@", theSizes[i].width, theSizes[i].height,
			(unsigned long) [theFaults count], (unsigned long) [[theBar subviews] count], FirstOf(theFaults));
	}
	[aWindow setFrame:theOldFrame display:YES];
	RunFor(0.1);
}

static void TestDeepField(void)
{
	DeepFieldLibrary	*theLibrary	= [DeepFieldLibrary sharedLibrary];
	NSWindow			*theWindow;
	NSButton			*theButton,
						*theZoomButton;
	NSPopUpButton		*theBlinkList,
						*theMarksList;
	NSString			*thePath;
	__block NSString	*theProblem	= nil;

	gWhere = @"the Deep Field window";
	ChooseCommand(@selector(commandDeepField:));
	theWindow = [Field() window];
	CHECK([theWindow isVisible], @"it opens");
	if ( ! [theWindow isVisible] )
		return;
	CheckOnScreen(theWindow);
	FitOnScreen(theWindow);
	ShowField(@"HUDF_2004");
	RestOnAllIn([theWindow contentView], @"the Deep Field window");
	WritePicture(@"explanation-deep-field.jpg", nil);
	PressAllTwice([theWindow contentView], @"the Deep Field window");

	//	The viewer mode has buttons that are dimmed without it.  Zoom In and Zoom Out stop when they're pressed
	//	again, and the new scale is what they're for.
	gWhere		= @"the Deep Field window in its viewer mode";
	theButton	= ButtonTitled([theWindow contentView], @"Viewer mode");
	CHECK([theButton isEnabled] && [theButton state] == NSControlStateValueOff, @"it can be turned on");
	Press(theButton);
	CHECK([Field() viewerMode], @"and it's on");
	for (NSView *theControl in ControlsIn([theWindow contentView]))
		[gVisited removeObject:theControl];
	RestOnAllIn([theWindow contentView], gWhere);
	for (NSString *theTitle in @[@"Whole Field", @"Zoom In", @"Zoom Out", @"Whole Field"])
	{
		theZoomButton = ButtonTitled([theWindow contentView], theTitle);
		CHECK([theZoomButton isEnabled], @"%@ can be pressed", theTitle);
		if ( ! [theZoomButton isEnabled] )
			continue;
		if ([theTitle isEqualToString:@"Whole Field"])
			Press(theZoomButton);
		else
			PressTwice(theZoomButton, false);
	}
	Press(theButton);
	CHECK( ! [Field() viewerMode], @"and off again");
	WalkMenu([[Field() fieldPopUp] menu], @"of the fields");

	TestMissingFields(theWindow);

	//	A picture whose place on the sky is known can blink with a sky map, and have its redshifts marked.
	gWhere			= @"Blink and Marks";
	theBlinkList	= [Field() valueForKey:@"itsBlinkButton"];
	theMarksList	= [Field() marksButton];
	thePath			= [gFolder stringByAppendingPathComponent:@"Stand-in cutout.png"];
	CHECK(WriteStandInPicture(thePath, 900, 600), @"a stand-in for a sky cutout is made");
	ShowField([theLibrary addSkyCutoutAtPath:thePath name:@"Stand-in cutout" width:900 height:600 arcsecPerPx:0.5 centerRA:53.1625 centerDec:-27.7914
									map:@"CDS/P/DSS2/color" place:@"53.1625 -27.7914" credit:@"made by the test" terms:@""]);
	ChooseTwiceIn(theBlinkList, [[theBlinkList itemAtIndex:1] title]);
	CHECK([[theBlinkList title] isEqualToString:@"Blink"], @"the list is named “%@” again", [theBlinkList title]);
	ChooseTwiceIn(theMarksList, @"Redshifts from NED");
	ChooseItem([theMarksList itemWithTitle:@"Redshifts from NED"]);
	CHECK( ! [[theMarksList title] isEqualToString:@"Marks"], @"while the marks are on, the list's name shows it (“%@”)", [theMarksList title]);
	ChooseTwiceIn(theMarksList, @"Include Uncertain and Photometric Redshifts");
	ChooseTwiceIn(theMarksList, @"Write Each Redshift beside Its Mark");
	WalkMenu([theMarksList menu], @"Marks");
	WalkMenu([theBlinkList menu], @"Blink");
	gWhere = @"Blink and Marks";
	ChooseItem([theMarksList itemWithTitle:@"Redshifts from NED"]);
	[Field() removeOpenedImage];
	RunFor(0.3);

	//	A sky cutout's questions, and the sheet that shows while it comes
	(void) Answer(@"Cancel", @"the question for a sky cutout", true, nil, ^{ [Field() askForSkyCutout:nil]; });
	WalkSheet(theWindow, @"the sheet of a sky cutout under way", @"Cancel",
		^{ [Field() makeSkyCutout:@"CDS/P/DSS2/color" place:@"53.1625 -27.7914" fieldOfView:0.1 width:512 height:512]; });

	//	A picture of your own whose file doesn't give its scale
	gWhere	= @"a picture of your own";
	thePath	= [gFolder stringByAppendingPathComponent:@"Picture without a scale.png"];
	CHECK(WriteStandInPicture(thePath, 800, 500), @"it is made");
	(void) Answer(@"Cancel", @"the question for a picture's scale", true, nil, ^{ theProblem = [Field() openImageAtPath:thePath]; });
	CHECK([theProblem isEqualToString:@""], @"Cancel opens nothing (%@)", theProblem);
	(void) Answer(@"Open", @"the question for a picture's scale", false, ^(NSView *aView) { TypeBeside(aView, @"Scale:", @"0.05"); },
		^{ theProblem = [Field() openImageAtPath:thePath]; });
	CHECK(theProblem == nil, @"Open opens it (%@)", theProblem);
	CHECK(WaitUntil(60.0, ^bool(void) { return [[Field() fieldView] pyramid] != nil; }), @"and prepares it");
	(void) Answer(@"Cancel", @"the question for a new scale", true, nil, ^{ [Field() changeScaleAndNorth]; });
	[Field() removeOpenedImage];
	RunFor(0.3);
	ShowField(@"HUDF_2004");
	TestBarPlaces(theWindow);
	CheckSmallest(theWindow, nil);
}

static NSButton *DownloadButton(NSView *aView, bool aRowFlag)	//	a set's, or a field's in the list, that can be pressed
{
	for (NSView *theControl in ControlsIn(aView))
		if ([theControl isKindOfClass:[NSButton class]] && [[(NSButton *) theControl title] isEqualToString:@"Download"]
		 && [(NSButton *) theControl isEnabled] && [(NSButton *) theControl action] == (aRowFlag ? @selector(download:) : @selector(downloadSet:)))
		{
			return (NSButton *) theControl;
		}
	return nil;
}

static void TestDownloads(void)
{
	NSWindow		*theWindow;
	NSView			*theContent;
	NSButton		*theButton;
	unsigned int	theRequests,
					i;

	gWhere = @"the Downloads window";
	ChooseCommand(@selector(commandDeepFieldDownloads:));
	theWindow = [[DeepFieldDownloadsController sharedController] panel];
	CHECK([theWindow isVisible], @"it opens");
	if ( ! [theWindow isVisible] )
		return;
	CheckOnScreen(theWindow);
	FitOnScreen(theWindow);
	RestOnAllIn([theWindow contentView], @"the Downloads window");
	WritePicture(@"explanation-downloads.jpg", nil);
	PressAllTwice([theWindow contentView], @"the Downloads window");	//	the two switches and Get Everything Ready

	//	What downloads is stopped with the same button.
	gWhere = @"the downloads";
	for (i = 0; i < 3; i++)
	{
		theContent	= [theWindow contentView];
		theButton	= (i == 2 ? ButtonTitled(theContent, @"Measure Speed") : DownloadButton(theContent, i == 1));
		CHECK([theButton isEnabled], @"%s can be pressed", (i == 0 ? "a set's Download" : i == 1 ? "a field's Download" : "Measure Speed"));
		if ( ! [theButton isEnabled] )
			continue;
		theRequests = atomic_load(&gNumRequests);
		PressTwice(theButton, true);
		CHECK(atomic_load(&gNumRequests) > theRequests, @"%@ makes a request, which stays in the test", [theButton title]);
	}

	ChooseCommand(@selector(commandDeepFieldDownloads:));
	if ([theWindow isVisible])	//	(it had been behind another)
		[theWindow close];
	ChooseCommand(@selector(commandDeepField:));
	if ([[Field() window] isVisible])
		[[Field() window] close];
	RunFor(0.3);
}

static void DrawEdge(NSTableView *aTable, NSInteger aColumn, CGFloat aChange)
{
	//	The pointer goes to the right edge of the column's heading, and moves it with the mouse button held.
	NSTableHeaderView	*theHeader	= [aTable headerView];
	NSWindow			*theWindow	= [aTable window];
	const NSRect		theHeading	= [theHeader headerRectOfColumn:aColumn];
	NSPoint				thePoints[3];	//	of the screen
	int					i;

	for (i = 0; i < 3; i++)
		thePoints[i] = [theWindow convertPointToScreen:[theHeader convertPoint:NSMakePoint(NSMaxX(theHeading) - 1.0 + 0.5*(CGFloat) i*aChange, NSMidY(theHeading)) toView:nil]];
	PutPointer(thePoints[0]);
	RunFor(0.1);
	CHECK(PointerTouches(theHeader, thePoints[0]), @"the pointer can touch the edge of the heading %ld (%@)", (long) aColumn, WhatLiesAt(theHeader));
	PostMouse(NSEventTypeLeftMouseDown, theWindow, thePoints[0], 1);
	PostMouse(NSEventTypeLeftMouseDragged, theWindow, thePoints[1], 1);
	PostMouse(NSEventTypeLeftMouseDragged, theWindow, thePoints[2], 1);
	PostMouse(NSEventTypeLeftMouseUp, theWindow, thePoints[2], 1);
	RunFor(0.3);
	PutPointerAway();
}

static void ReadColumnWidths(NSTableView *aTable, CGFloat *someWidths)	//	with a place for each column
{
	for (NSTableColumn *theColumn in [aTable tableColumns])
		*someWidths++ = [theColumn width];
}

static void CheckColumnWidths(NSTableView *aTable, const CGFloat *someWidths, CGFloat aTolerance, NSString *aWhen)
{
	NSMutableArray<NSString *>	*theWidths	= [NSMutableArray array],
								*theWants	= [NSMutableArray array];
	bool						theFlag		= true;
	NSUInteger					i			= 0;

	for (NSTableColumn *theColumn in [aTable tableColumns])
	{
		theFlag = theFlag && fabs([theColumn width] - someWidths[i]) <= aTolerance;
		[theWidths addObject:[NSString stringWithFormat:@"%g", [theColumn width]]];
		[theWants addObject:[NSString stringWithFormat:@"%g", someWidths[i]]];
		i++;
	}
	CHECK(theFlag, @"%@:  the columns are %@ wide, and should be %@", aWhen, [theWidths componentsJoinedByString:@", "], [theWants componentsJoinedByString:@", "]);
	CheckLayoutOf([[aTable window] contentView], [aWhen stringByAppendingString:@":  "]);
}

static void TestEachEdge(NSTableView *aTable, NSUInteger aFittedOne)	//	which takes what the others leave, see FitColumn()
{
	//	The user draws the edge of each column to the right and back to the left.  What the column gets the fitted one gives,
	//	or the next one where the fitted one's own edge is drawn.
	static const CGFloat		theChanges[2]	= {20.0, -20.0};
	NSArray<NSTableColumn *>	*theColumns		= [aTable tableColumns];
	NSUInteger					theDrawnOne,
								theOther;
	CGFloat						theWidths[8];
	int							i;

	for (theDrawnOne = 0; theDrawnOne < [theColumns count] && [theColumns count] <= 8; theDrawnOne++)
	{
		theOther = (theDrawnOne == aFittedOne ? aFittedOne + 1 : aFittedOne);
		if (([[theColumns objectAtIndex:theDrawnOne] resizingMask] & NSTableColumnUserResizingMask) == 0 || theOther >= [theColumns count])
			continue;
		for (i = 0; i < 2; i++)
		{
			ReadColumnWidths(aTable, theWidths);
			theWidths[theDrawnOne]	+= theChanges[i];
			theWidths[theOther]		-= theChanges[i];
			DrawEdge(aTable, (NSInteger) theDrawnOne, theChanges[i]);
			CheckColumnWidths(aTable, theWidths, 1.01, [NSString stringWithFormat:@"the edge of the column “%@” drawn by %g points", [[theColumns objectAtIndex:theDrawnOne] title], theChanges[i]]);
		}
	}
}

static void TestColumnEdges(NSTableView *aTable)	//	of the saved views:  the picture, the name, the space and the date
{
	//	The user draws the edge between two headings with the mouse.  The names take what the others leave, and every column
	//	keeps its width, whatever sizes the window and its letters have meanwhile, also those without the room for all.
	NSWindow		*theWindow		= [aTable window];
	const NSRect	theFrame		= [theWindow frame];
	const CGFloat	theFactor		= ChosenLookFactor();
	NSString		*theOldWhere	= gWhere;
	CGFloat			theFirst[4],
					theWidths[4];
	unsigned int	s;
	int				i;

	gWhere = @"Saved Views, the edges of its columns";
	CHECK([aTable numberOfColumns] == 4, @"there are four (%ld)", (long) [aTable numberOfColumns]);
	if ([aTable numberOfColumns] != 4)
		return;
	HidePanels(true);	//	(on a small screen they cover the headings)
	TestEachEdge(aTable, 1);
	ReadColumnWidths(aTable, theFirst);
	DrawEdge(aTable, 2, 20.0);
	CheckColumnWidths(aTable, (CGFloat[4]) {theFirst[0], theFirst[1] - 20.0, theFirst[2] + 20.0, theFirst[3]}, 1.01, @"the space's edge drawn to the right");
	DrawEdge(aTable, 1, -20.0);
	CheckColumnWidths(aTable, (CGFloat[4]) {theFirst[0], theFirst[1] - 40.0, theFirst[2] + 40.0, theFirst[3]}, 2.01, @"and the name's to the left");

	ReadColumnWidths(aTable, theWidths);
	for (s = 0; s < NUM_LOOK_SIZES; s++)
	{
		ChooseLookFactor(gLookSizes[s].itsFactor);
		for (i = 0; i < 4; i++)
		{
			[theWindow setContentSize:NSMakeSize([theWindow contentMinSize].width * (1.0 + 0.1*(CGFloat) (i % 2)), [theWindow contentMinSize].height + 40.0*(CGFloat) i)];
			RunFor(0.02);
		}
	}
	ChooseLookFactor(theFactor);
	[theWindow setFrame:theFrame display:YES];
	RunFor(0.3);
	CheckColumnWidths(aTable, theWidths, 1.0e-6, @"after other sizes of the window and its letters");

	DrawEdge(aTable, 1, 20.0);
	CheckColumnWidths(aTable, (CGFloat[4]) {theFirst[0], theFirst[1] - 20.0, theFirst[2] + 20.0, theFirst[3]}, 3.01, @"the name's edge drawn back again");
	DrawEdge(aTable, 2, -20.0);
	CheckColumnWidths(aTable, theFirst, 4.01, @"and the space's");
	HidePanels(false);
	gWhere = theOldWhere;
}

static void TestSavedViews(void)
{
	CurvedSpacesSavedViews	*theViews	= [CurvedSpacesSavedViews sharedViews];
	NSWindow				*theWindow;
	NSTableView				*theTable	= nil;

	gWhere = @"Saved Views";
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	ChooseCommand(@selector(commandSavedViews:));
	theWindow = [theViews window];
	CHECK([theWindow isVisible], @"it opens");
	if ( ! [theWindow isVisible] )
		return;
	CheckOnScreen(theWindow);
	FitOnScreen(theWindow);
	RestOnAllIn([theWindow contentView], @"Saved Views, with none saved");
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	WalkSheet(MainWindow(), @"the question for a saved view's name", @"Save", ^{ ChooseCommand(@selector(commandSaveView:)); });
	WalkSheet(MainWindow(), @"a message of the program's", @"OK",
		^{ [gController showSavedViewProblem:@"The view “A Test” can't be opened." text:@"(This message is the test's.)"]; });
	[theWindow makeKeyAndOrderFront:nil];
	RunFor(0.3);
	for (NSView *theControl in ControlsIn([theWindow contentView]))
		if ([theControl isKindOfClass:[NSTableView class]])
			theTable = (NSTableView *) theControl;
	CHECK([theTable numberOfRows] == 1, @"the view is in the list (%ld rows)", (long) [theTable numberOfRows]);
	if ([theTable numberOfRows] > 0)
	{
		[theTable selectRowIndexes:[NSIndexSet indexSetWithIndex:0] byExtendingSelection:NO];
		RunFor(0.3);
		for (NSView *theControl in ControlsIn([theWindow contentView]))	//	now they can be used, and say so
			[gVisited removeObject:theControl];
		RestOnAllIn([theWindow contentView], @"Saved Views, with one chosen");
		WritePicture(@"explanation-saved-views.jpg", theWindow);
		TestColumnEdges(theTable);
		WalkSheet(theWindow, @"the question for a saved view's new name", @"Cancel", ^{ Press(ButtonTitled([theWindow contentView], @"Rename…")); });
	}
	CheckSmallest(theWindow, nil);
	[theWindow close];
	RunFor(0.3);
}

static void TestMaps(void)
{
	NSWindow	*theWindow;
	NSButton	*theButton;

	gWhere = @"the Maps window";
	ChooseCommand(@selector(commandMaps:));
	theWindow = [Maps() window];
	CHECK([theWindow isVisible], @"it opens");
	if ( ! [theWindow isVisible] )
		return;
	CheckOnScreen(theWindow);
	FitOnScreen(theWindow);
	[PanelNow() orderOut:nil];
	RestOnAllIn([theWindow contentView], @"the Maps window");
	PressAllTwice([theWindow contentView], @"the Maps window");
	theButton = ButtonTitled([theWindow contentView], @"?");
	CHECK(theButton != nil, @"it has a help button");
	PressPopoverTwice(theButton, ^NSPopover *(void) { return [Maps() help]; });
	CheckSmallest(theWindow, nil);
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	ChooseCommand(@selector(commandMaps:));
	CHECK( ! [theWindow isVisible], @"the menu's item closes it again");
	[PanelNow() orderFront:nil];
	RunFor(0.2);
}

static NSString *PathOfSpace(NSString *aFile)	//	within the program's Sample Spaces
{
	return [[[[NSBundle mainBundle] resourcePath] stringByAppendingPathComponent:@"Sample Spaces"] stringByAppendingPathComponent:aFile];
}

static bool OpenSpaceHere(NSString *aFile)
{
	[gController openSpaceWithSavedState:PathOfSpace(aFile)];
	return WaitUntil(60.0, ^bool(void) { return ! IsBusy() && [[gController valueForKey:@"itsGeneratorFilePath"] isEqual:PathOfSpace(aFile)]; });
}

static void SetSpeed(double aSpeed)	//	0 to rest
{
	GeometryGamesModel	*theModel	= [gController valueForKey:@"itsModel"];
	ModelData			*md			= NULL;

	[theModel lockModelData:&md];
	md->itsUserSpeed = aSpeed;
	md->itsChangeCount++;
	[theModel unlockModelData:&md];
}

static double Flight(double aSeconds)	//	how far the view gets meanwhile:  the largest change of a number of its placement
{
	GeometryGamesModel	*theModel	= [gController valueForKey:@"itsModel"];
	ModelData			*md			= NULL;
	Matrix				theOld,
						theNew;
	double				theFlight	= 0.0;
	unsigned int		i,
						j;

	[theModel lockModelData:&md];
	theOld = md->itsUserBodyPlacement;
	[theModel unlockModelData:&md];
	RunFor(aSeconds);
	[theModel lockModelData:&md];
	theNew = md->itsUserBodyPlacement;
	[theModel unlockModelData:&md];
	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			theFlight = fmax(theFlight, fabs(theNew.m[i][j] - theOld.m[i][j]));
	return theFlight;
}

static NSTextView *NoteWords(void)	//	the box in the window Write a Note
{
	return [Notebook() valueForKey:@"itsWords"];
}

static void WriteNote(NSString *aText)	//	in that window, which opens if need be, after what is there
{
	if ( ! [[Notebook() noteWindow] isVisible] )
		ChooseCommand(@selector(commandWriteNote:));
	[[Notebook() noteWindow] makeKeyAndOrderFront:nil];
	[[Notebook() noteWindow] makeFirstResponder:NoteWords()];
	[NoteWords() setSelectedRange:NSMakeRange([[NoteWords() string] length], 0)];
	[NoteWords() insertText:aText replacementRange:NSMakeRange(NSNotFound, 0)];
	RunFor(0.2);
}

static NSString *MomentOfNote(void)	//	what the program adds to the note in that window by itself
{
	return [(NSDictionary *) [Notebook() valueForKey:@"itsMoment"] objectForKey:kNoteMoment];
}

static NSString *LineThatBegins(NSString *aText, NSString *aBeginning)	//	or nil
{
	for (NSString *theLine in [aText componentsSeparatedByString:@"\n"])
		if ([theLine hasPrefix:aBeginning])
			return theLine;
	return nil;
}

static NSString *CopiedText(void)	//	from the test's own clipboard
{
	return [[Notebook() pasteboard] stringForType:NSPasteboardTypeString];
}

static void TestMotionOfNotes(void)
{
	//	Nothing moves while the keyboard writes to the note window, and the view flies on as soon as it doesn't.
	double	theFlight;

	gWhere = @"Write a Note, in flight";
	[MainWindow() makeKeyAndOrderFront:nil];
	SetSpeed(0.05);
	RunFor(0.2);
	theFlight = Flight(0.5);
	CHECK(theFlight > 1.0e-4 && ! [gController motionIsHeld], @"the view flies before (by %g in half a second)", theFlight);
	ChooseCommand(@selector(commandWriteNote:));
	theFlight = Flight(0.5);
	CHECK([[Notebook() noteWindow] isKeyWindow] && theFlight < 1.0e-9 && [gController motionIsHeld], @"it stands still once the window opens (%g)", theFlight);
	CHECK([LineThatBegins(MomentOfNote(), @"View: flying forward at speed 0.05") length] > 0, @"the note says how fast it flew (“%@”)", LineThatBegins(MomentOfNote(), @"View: "));
	[MainWindow() makeKeyWindow];
	theFlight = Flight(0.5);
	CHECK(theFlight > 1.0e-4, @"it flies on while the main window has the keyboard (by %g)", theFlight);
	[[Notebook() noteWindow] makeKeyWindow];
	theFlight = Flight(0.5);
	CHECK(theFlight < 1.0e-9, @"and stands still again back at the note (%g)", theFlight);
	ChooseCommand(@selector(commandWriteNote:));
	theFlight = Flight(0.5);
	CHECK( ! [[Notebook() noteWindow] isVisible] && theFlight > 1.0e-4 && ! [gController motionIsHeld], @"chosen again, the command closes the window, and the view flies on (by %g)", theFlight);
	SetSpeed(0.0);
	RunFor(0.2);
}

static NSDictionary *ViewNowShown(void)	//	the space's file, its settings, your place and direction
{
	NSDictionary	*theWhole	= Snapshot();

	return @{@"space": [[theWhole[@"space"] description] lastPathComponent], @"view": theWhole[@"view"], @"settings": theWhole[@"settings"]};
}

static void TestNotes(void)
{
	//	Write a Note and My Notes, with the program's own view behind them, where the test of the two windows alone
	//	(test 31) has only a stand-in.
	NSString			*theSpace	= [gController valueForKey:@"itsGeneratorFilePath"],
						*theMoment,
						*theLine;
	id					theUsualField	= [gController currentSettings][@"FieldOfView"];
	const bool			theClaudeFlag	= [Notebook() forClaude];
	NSWindow			*theList,
						*theWindow;
	NSTableView			*theTable;
	NSButton			*theButton;
	NSDictionary		*theBefore;
	NSArray<NSString *>	*theDifferences;

	gWhere = @"My Notes";
	[Notebook() setForClaude:false];	//	at first as in any other copy of the program
	HidePanels(true);
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	ChooseCommand(@selector(commandMyNotes:));
	theList = [Notebook() listWindow];
	CHECK([theList isVisible] && [theList isKeyWindow] && [[Notebook() noteList] count] == 0, @"it opens, with no note in it");
	CheckOnScreen(theList);
	FitOnScreen(theList);
	RestOnAllIn([theList contentView], @"My Notes, with none written");
	CheckSmallest(theList, nil);
	[theList close];
	RunFor(0.3);

	TestMotionOfNotes();

	//	The window, with nothing written, and what the program notes by itself
	gWhere = @"Write a Note";
	[gController applySettingInPlace:@"FieldOfView" value:@71.0];
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	ChooseCommand(@selector(commandWriteNote:));
	theWindow = [Notebook() noteWindow];
	CHECK([theWindow isVisible] && [theWindow isKeyWindow] && [theWindow firstResponder] == NoteWords(), @"it opens, ready to write in");
	CheckOnScreen(theWindow);
	theMoment = MomentOfNote();
	for (NSString *theBeginning in @[@"Written: ", @"Space: ", @"Windows: main view (in front)", @"View: at rest; ", @"Settings that aren't the usual ones for this space: ",
										@"Place and direction", @"Computer: macOS "])
		CHECK(LineThatBegins(theMoment, theBeginning) != nil, @"the program notes “%@…” (“%@”)", theBeginning, theMoment);
	theLine = LineThatBegins(theMoment, @"Space: ");
	CHECK([theLine hasSuffix:[theSpace lastPathComponent]] && [theLine rangeOfString:NSHomeDirectory()].location == NSNotFound, @"it names the space by its file within the sample spaces (“%@”)", theLine);
	theLine = LineThatBegins(theMoment, @"Settings ");
	CHECK([theLine rangeOfString:@"FieldOfView"].location != NSNotFound && [theLine rangeOfString:@"71"].location != NSNotFound, @"and the field of view that was changed (“%@”)", theLine);
	for (NSString *theName in @[NSUserName(), NSFullUserName(), NSHomeDirectory()])
		CHECK([theName length] < 5 || [theMoment rangeOfString:theName].location == NSNotFound, @"and neither the user nor a folder of the user's");
	CHECK([[Notebook() valueForKey:@"itsMoment"] objectForKey:kNotePicture] != nil && [[Notebook() valueForKey:@"itsMoment"] objectForKey:kNoteView] != nil,
		@"with a picture, and the view itself");
	FitOnScreen(theWindow);
	RestOnAllIn([theWindow contentView], @"Write a Note, with nothing written");
	PressAllTwice([theWindow contentView], @"Write a Note");	//	(My Notes…, which is colored while the list is in sight)

	//	With words in it, and a key that types there and does nothing else.  From here on as in a copy of the program
	//	whose notes go to Claude, whose two buttons for copying have another name and another explanation.
	[Notebook() setForClaude:true];
	WriteNote(@"The first note, which waits");
	PressBackslash();
	CHECK([[NoteWords() string] isEqualToString:@"The first note, which waits\\"] && [Explainer() isOn], @"\\ is typed there, and the explanations stay on (“%@”)", [NoteWords() string]);
	for (NSView *theControl in ControlsIn([theWindow contentView]))	//	now they can all be used, and say so
		[gVisited removeObject:theControl];
	RestOnAllIn([theWindow contentView], @"Write a Note, with some words");
	theButton = ButtonTitled([theWindow contentView], @"Copy for Claude");
	CHECK(theButton != nil && ButtonTitled([theWindow contentView], @"Copy Note") == nil && RestOn(theButton), @"the button says “Copy for Claude”");
	WritePicture(@"explanation-note.jpg", theWindow);
	CheckSmallest(theWindow, nil);

	//	Defer keeps the note and copies nothing.
	gWhere = @"Write a Note";
	theBefore	= ViewNowShown();
	theButton	= ButtonTitled([theWindow contentView], @"Defer");
	ClickWithPointer(theButton, NameOf(theButton), @"first");
	CHECK( ! [theWindow isVisible] && [[Notebook() noteList] count] == 1 && [Notebook() numberWaiting] == 1 && CopiedText() == nil,
		@"Defer keeps the note, which waits, and copies nothing (%lu, %u, “%@”)", (unsigned long) [[Notebook() noteList] count], [Notebook() numberWaiting], CopiedText());

	//	Another one, in another space, is copied at once.
	CHECK(OpenSpaceHere(@"Flat/Torus Hexagonal.gen"), @"another space opens");
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	WriteNote(@"The second note, which is copied");
	theButton = ButtonTitled([theWindow contentView], @"Copy for Claude");
	ClickWithPointer(theButton, NameOf(theButton), @"first");
	CHECK([CopiedText() rangeOfString:@"The second note, which is copied"].location != NSNotFound && [CopiedText() rangeOfString:@"Torus Hexagonal.gen"].location != NSNotFound
	   && [CopiedText() rangeOfString:@"The first note"].location == NSNotFound, @"one press copies the note with its moment, and no other (“%@”)", CopiedText());
	CHECK( ! [theWindow isVisible] && [[Notebook() noteList] count] == 2 && [Notebook() numberWaiting] == 1, @"and it's kept, as one that doesn't wait");

	//	The list, with the older note selected, the one that waits
	gWhere = @"My Notes";
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	ChooseCommand(@selector(commandMyNotes:));
	theTable = [Notebook() valueForKey:@"itsTable"];
	CHECK([theTable numberOfRows] == 2, @"both notes are in the list (%ld rows)", (long) [theTable numberOfRows]);
	[theTable selectRowIndexes:[NSIndexSet indexSetWithIndex:1] byExtendingSelection:NO];
	RunFor(0.3);
	for (NSView *theControl in ControlsIn([theList contentView]))
		[gVisited removeObject:theControl];
	RestOnAllIn([theList contentView], @"My Notes, with one selected");
	theButton = ButtonTitled([theList contentView], @"Show This View");
	CHECK(theButton != nil && ButtonTitled([theList contentView], @"Copy for Claude") != nil && RestOn(theButton), @"the list has both buttons");
	WritePicture(@"explanation-my-notes.jpg", theList);
	CheckSmallest(theList, nil);

	//	Its view comes back:  the other space, with the settings, the place and the direction.
	gWhere = @"My Notes";
	theButton = ButtonTitled([theList contentView], @"Show This View");
	ClickWithPointer(theButton, NameOf(theButton), @"first");
	CHECK(WaitUntil(60.0, ^bool(void) { return ! IsBusy(); }), @"the space of its view is built");
	RunFor(0.3);
	theDifferences = Differences(theBefore, ViewNowShown());
	CHECK([theDifferences count] == 0, @"Show This View brings back the space, the settings, the place and the direction (%@)", FirstOf(theDifferences));

	//	And it's copied later, from here.
	[theList makeKeyAndOrderFront:nil];
	RunFor(0.3);
	theButton = ButtonTitled([theList contentView], @"Copy All Waiting");
	ClickWithPointer(theButton, NameOf(theButton), @"first");
	CHECK([CopiedText() rangeOfString:@"The first note, which waits"].location != NSNotFound && [CopiedText() rangeOfString:@"The second note"].location == NSNotFound
	   && [Notebook() numberWaiting] == 0, @"Copy All Waiting copies the note that waits, and it alone (“%@”)", CopiedText());
	PutPointerAway();
	[theList close];
	RunFor(0.3);

	[gController applySettingInPlace:@"FieldOfView" value:theUsualField];
	[[Notebook() pasteboard] releaseGlobally];
	[Notebook() setPasteboard:nil];	//	(the rest of the test copies no note)
	[Notebook() setForClaude:theClaudeFlag];
	[MainWindow() makeKeyAndOrderFront:nil];
	HidePanels(false);
}

//	What a table is told of its chosen row and of its rows, and who changes the choice:  for the messages when a
//	check fails.  (In this test's first runs on GitHub's Mac no command stayed chosen:  the list had no rows.)
static __weak NSTableView			*gWatchedTable	= nil;
static NSMutableArray<NSString *>	*gTableStory	= nil;

static void NoteCallsOf(SEL aSelector)
{
	//	The methods take up to two arguments, each an object, a number or a flag, and pass on here unread.
	Method	theMethod	= class_getInstanceMethod([NSTableView class], aSelector);
	void	(*theOld)(id, SEL, NSInteger, NSInteger);

	CHECK(theMethod != NULL, @"a table has the method %@", NSStringFromSelector(aSelector));
	if (theMethod == NULL)
		return;
	theOld = (void (*)(id, SEL, NSInteger, NSInteger)) method_getImplementation(theMethod);
	(void) method_setImplementation(theMethod, imp_implementationWithBlock(^void(NSTableView *aTable, NSInteger aFirst, NSInteger aSecond)
	{
		const bool		theNoteFlag	= (aTable == gWatchedTable);
		const NSInteger	theRow		= (theNoteFlag ? [aTable selectedRow] : -1);

		(*theOld)(aTable, aSelector, aFirst, aSecond);
		if (theNoteFlag)
			[gTableStory addObject:[NSString stringWithFormat:@"%@:  row %ld before, row %ld after", NSStringFromSelector(aSelector), (long) theRow, (long) [aTable selectedRow]]];
	}));
}

static NSString *CallsNow(void)	//	the functions that led here, from the latest to the first
{
	NSMutableArray<NSString *>	*theNames	= [NSMutableArray array];
	NSRange						thePlace;
	NSString					*theName;

	for (NSString *theLine in [NSThread callStackSymbols])
	{
		thePlace = [theLine rangeOfString:@" 0x"];
		if (thePlace.location == NSNotFound || [theNames count] >= 24)
			continue;
		theName		= [theLine substringFromIndex:thePlace.location + 1];	//	the address, and then the name
		thePlace	= [theName rangeOfString:@" "];
		[theNames addObject:(thePlace.location != NSNotFound ? [theName substringFromIndex:NSMaxRange(thePlace)] : theName)];
	}
	return [theNames componentsJoinedByString:@" < "];
}

static void WatchTable(NSTableView *aTable)
{
	gTableStory		= [NSMutableArray array];
	gWatchedTable	= aTable;
	NoteCallsOf(@selector(selectRowIndexes:byExtendingSelection:));
	NoteCallsOf(@selector(deselectRow:));
	NoteCallsOf(@selector(deselectAll:));
	NoteCallsOf(@selector(reloadData));
	NoteCallsOf(@selector(reloadDataForRowIndexes:columnIndexes:));
	NoteCallsOf(@selector(noteNumberOfRowsChanged));
	(void) [[NSNotificationCenter defaultCenter] addObserverForName:NSTableViewSelectionDidChangeNotification object:aTable queue:nil
		usingBlock:^(NSNotification *aNotification)
	{
		[gTableStory addObject:[NSString stringWithFormat:@"row %ld is chosen now, by %@", (long) [(NSTableView *) [aNotification object] selectedRow], CallsNow()]];
	}];
}

static bool FindPlaceInRow(NSTableView *aTable, NSView *aPart, NSPoint *aPoint)
{
	//	The middle of a name or a key in one of the list's rows.  After a press of a key AppKit gives the list itself
	//	there, until the next click;  a click goes to the list either way.
	NSRect	theFrame	= ScreenFrame(aPart, NSIntersectionRect([aPart visibleRect], [aPart bounds]));

	*aPoint = NSMakePoint(round(NSMidX(theFrame)), round(NSMidY(theFrame)));
	return ! NSIsEmptyRect(theFrame) && PointerTouches(aTable, *aPoint);
}

static void ClickOnRow(NSTableView *aTable, NSUInteger aRow, NSInteger aNumClicks)	//	the real pointer on the row's name
{
	NSView	*theName;
	NSPoint	thePoint;

	[aTable scrollRowToVisible:(NSInteger) aRow];
	RunFor(0.1);
	theName = PartOfCell([aTable viewAtColumn:0 row:(NSInteger) aRow makeIfNecessary:YES]);
	if (theName == nil || ( ! FindPlaceOn(theName, &thePoint) && ! FindPlaceInRow(aTable, theName, &thePoint) ))
	{
		CHECK(false, @"the pointer can't touch the name in row %lu (%@)", (unsigned long) aRow, WhatLiesAt(theName));
		return;
	}
	PutPointer(thePoint);
	RunFor(0.1);
	PostClicks([aTable window], thePoint, aNumClicks);
	RunFor(0.4);
}

static NSString *HowItWaitsForAKey(NSWindow *aWindow)	//	for messages
{
	CurvedSpacesSettingsWindowController	*theSettings	= [CurvedSpacesSettingsWindowController sharedController];

	return [NSString stringWithFormat:@"the command that waits is %@ and the chosen row %ld;  the button is “%@”, and it says “%@”;  the window %s the keys, "
				@"the key window is “%@” (%@), and the program is %s", [theSettings valueForKey:@"itsRecordingCommand"],
				(long) [(NSTableView *) [theSettings valueForKey:@"itsKeyTable"] selectedRow], [(NSButton *) [theSettings valueForKey:@"itsSetKeyButton"] title],
				[(NSTextField *) [theSettings valueForKey:@"itsKeyMessage"] stringValue], ([aWindow isKeyWindow] ? "has" : "doesn't have"),
				[[NSApp keyWindow] title], NSStringFromClass([[NSApp keyWindow] class]), ([NSApp isActive] ? "in front" : "not in front")];
}

static void CheckChosenCommand(NSWindow *aWindow, NSUInteger aRow, Command aWaitingCommand, NSString *aWhen)
{
	//	The command is chosen, so that the buttons below the list work on it, and it waits for a key, or none does.
	CurvedSpacesSettingsWindowController	*theSettings	= [CurvedSpacesSettingsWindowController sharedController];
	NSButton								*theButton		= [theSettings valueForKey:@"itsSetKeyButton"];

	CHECK([(NSTableView *) [theSettings valueForKey:@"itsKeyTable"] selectedRow] == (NSInteger) aRow, @"%@ the command is chosen (row %lu):  %@", aWhen, (unsigned long) aRow,
		HowItWaitsForAKey(aWindow));
	CHECK([[theSettings valueForKey:@"itsRecordingCommand"] integerValue] == (NSInteger) aWaitingCommand, @"%@ %s:  %@", aWhen,
		(aWaitingCommand != CommandNone ? "it waits for a key" : "none waits for a key"), HowItWaitsForAKey(aWindow));
	CHECK([theButton isEnabled] && [[theButton title] isEqualToString:(aWaitingCommand != CommandNone ? @"Stop" : @"Set Key…")],
		@"%@ the button can be pressed and says what it does (“%@”, %s)", aWhen, [theButton title], ([theButton isEnabled] ? "not dimmed" : "dimmed"));
}

static bool FlatComparisonShows(void)
{
	return [gController valueForKey:@"itsHyperbolicFilePath"] != nil;
}

static void TestKeyOfAnotherCommand(NSWindow *aWindow, NSTableView *aTable, NSUInteger aRow)	//	the row of Wireframes
{
	//	The window has the keys before Set Key… is pressed, as when the user presses it:  it stops waiting when
	//	another window takes them.
	CurvedSpacesSettingsWindowController	*theSettings	= [CurvedSpacesSettingsWindowController sharedController];
	NSString								*theOldWhere	= gWhere;

	gWhere = @"a key that another command has";
	CHECK( ! FlatComparisonShows(), @"the flat comparison doesn't show before");
	[aWindow makeKeyAndOrderFront:nil];
	ClickOnRow(aTable, aRow, 1);
	CheckChosenCommand(aWindow, aRow, CommandNone, @"before Set Key… is pressed,");
	WalkSheet(aWindow, @"the question before a key goes to another command", @"Cancel",
	^{
		Press([theSettings valueForKey:@"itsSetKeyButton"]);
		CheckChosenCommand(aWindow, aRow, CommandWireframes, @"once Set Key… has been pressed,");
		[NSApp postEvent:KeyEvent('f', 3, NSEventModifierFlagCommand) atStart:NO];
		RunFor(0.3);
		CHECK([aWindow attachedSheet] != nil, @"Command-F comes to it:  %@", HowItWaitsForAKey(aWindow));
	});
	CheckChosenCommand(aWindow, aRow, CommandNone, @"after Cancel,");
	CHECK([[CurvedSpacesControlSettings sharedSettings] keys]->itsKeys[CommandWireframes].itsKey == 0
	   && [[CurvedSpacesControlSettings sharedSettings] keys]->itsKeys[CommandFlatComparison].itsKey == 'f', @"and both commands have the keys that they had");
	CHECK( ! FlatComparisonShows(), @"and the key did nothing else");
	if (FlatComparisonShows())
		ChooseCommand(@selector(commandFlatComparison:));
	gWhere = theOldWhere;
}

static void TestKeysTab(NSWindow *aWindow, NSView *aTab, NSString *aWhere)
{
	//	The buttons below the list work on the chosen command, here one of the menus' that has no key.  It's chosen by a
	//	click, as a user does it, and stays chosen whatever the buttons do.
	CurvedSpacesSettingsWindowController	*theSettings	= [CurvedSpacesSettingsWindowController sharedController];
	NSTableView								*theTable		= [theSettings valueForKey:@"itsKeyTable"];
	const NSUInteger						theRow			= [(NSArray *) [theSettings valueForKey:@"itsKeyRows"] indexOfObject:@((NSInteger) CommandWireframes)];
	const unsigned int						theOldFailures	= gNumFailures;
	NSView									*theKey;
	NSPoint									thePoint		= NSZeroPoint;

	gWhere = aWhere;
	CHECK([ControlsIn(aTab) containsObject:theTable] && theRow != NSNotFound, @"its list has the command Wireframes");
	CHECK([theTable numberOfRows] == (NSInteger) NumCommands + (NSInteger) NumMenus, @"the list shows every command and the menus' names as soon as it's opened (%ld rows, not %d)",
		(long) [theTable numberOfRows], (int) NumCommands + (int) NumMenus);
	if (theRow == NSNotFound || (NSInteger) theRow >= [theTable numberOfRows])
		return;
	WatchTable(theTable);
	ClickOnRow(theTable, theRow, 1);
	CheckChosenCommand(aWindow, theRow, CommandNone, @"clicked once,");
	[theTable deselectAll:nil];
	RunFor(0.2);
	CHECK([theTable selectedRow] < 0 && ! [(NSButton *) [theSettings valueForKey:@"itsSetKeyButton"] isEnabled], @"with no command chosen Set Key… can't be pressed (row %ld)",
		(long) [theTable selectedRow]);
	[theTable selectRowIndexes:[NSIndexSet indexSetWithIndex:theRow] byExtendingSelection:NO];
	CheckChosenCommand(aWindow, theRow, CommandNone, @"chosen without a click,");
	RunFor(0.5);
	CheckChosenCommand(aWindow, theRow, CommandNone, @"half a second later");

	RestOnAllIn(aTab, aWhere);
	CheckChosenCommand(aWindow, theRow, CommandNone, @"after the pointer has been on every control,");
	ClickOnRow(theTable, theRow, 1);
	PressAllTwice(aTab, aWhere);
	CheckChosenCommand(aWindow, theRow, CommandNone, @"after Set Key… has been pressed twice,");

	ClickOnRow(theTable, theRow, 2);
	CheckChosenCommand(aWindow, theRow, CommandWireframes, @"clicked twice,");
	[NSApp postEvent:KeyEvent(KEY_ESCAPE, 53, 0) atStart:NO];
	RunFor(0.3);
	CheckChosenCommand(aWindow, theRow, CommandNone, @"after Escape,");
	CHECK([aWindow isVisible], @"and Escape closes nothing");
	//	After a press of a key too, each key in the list has its own explanation, not the list's.
	theKey = PartOfCell([theTable viewAtColumn:1 row:(NSInteger) theRow makeIfNecessary:YES]);
	CHECK([theKey explanation] != nil && FindPlaceInRow(theTable, theKey, &thePoint)
	   && [[Explainer() explanationAtPoint:thePoint controlFrame:NULL] isEqualToString:[theKey explanation]], @"after Escape the key in the row has its own explanation (“%@”, not “%@”)",
		[theKey explanation], [Explainer() explanationAtPoint:thePoint controlFrame:NULL]);
	TestKeyOfAnotherCommand(aWindow, theTable, theRow);

	if (gNumFailures > theOldFailures)
		for (NSString *theLine in gTableStory)
			fprintf(stderr, "explanations:  the list of keys:  %s\n", [theLine UTF8String]);
	gWatchedTable = nil;
}

static void TestSettings(void)
{
	NSWindow	*theWindow	= nil;
	NSTabView	*theTabs;
	NSInteger	i;
	NSString	*theText;

	gWhere = @"the Settings window";
	HidePanels(true);
	ChooseCommand(@selector(commandSettings:));
	theWindow	= [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsPanel"];
	theTabs		= [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsTabView"];
	CHECK([theWindow isVisible], @"it opens");
	if ( ! [theWindow isVisible] )
		return;
	CheckOnScreen(theWindow);
	FitOnScreen(theWindow);
	PutPointerAway();
	RestOnTabs([[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsTabBar"]);
	for (i = 0; i < [theTabs numberOfTabViewItems]; i++)
	{
		[theTabs selectTabViewItemAtIndex:i];
		RunFor(0.3);
		theText = [NSString stringWithFormat:@"the Settings window's %@ tab", [[theTabs selectedTabViewItem] label]];
		if (i == 1)
		{
			TestKeysTab(theWindow, [[theTabs selectedTabViewItem] view], theText);
			TestEachEdge([[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsKeyTable"], 0);
		}
		if ([[[theTabs selectedTabViewItem] identifier] isEqual:@"pad"])
		{
			CHECK([(NSTableView *) [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsPadTable"] numberOfRows] == NumPadButtons,
				@"%@ shows every button of the controller as soon as it's opened (%ld)", theText,
				(long) [(NSTableView *) [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsPadTable"] numberOfRows]);
			TestEachEdge([[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsPadTable"], 1);
		}
		RestOnAllIn([[theTabs selectedTabViewItem] view], theText);
		if (i == 0)
		{
			WritePicture(@"explanation-preferences.jpg", theWindow);
			//	(For a box that was never used nothing is saved, which means the usual choice.  From now on it's saved.)
			for (NSButton *theBox in OnOffButtonsIn([[theTabs selectedTabViewItem] view]))
			{
				Press(theBox);
				Press(theBox);
			}
		}
		if (i != 1)	//	(the Keys tab's were)
			PressAllTwice([[theTabs selectedTabViewItem] view], theText);
		for (NSView *theControl in ControlsIn([[theTabs selectedTabViewItem] view]))
			if ([theControl isKindOfClass:[NSButton class]] && [[(NSButton *) theControl title] hasPrefix:@"Restore Defaults"])
			{
				WalkSheet(theWindow, [NSString stringWithFormat:@"the question of Restore Defaults… in %@", theText], @"Cancel", ^{ Press((NSButton *) theControl); });
				break;
			}
	}
	RestOnAllIn([theWindow contentView], @"the Settings window's own buttons");
	CheckSmallest(theWindow, theTabs);
	[theTabs selectTabViewItemAtIndex:0];
	ChooseCommand(@selector(commandSettings:));
	CHECK( ! [theWindow isVisible], @"Command-comma once more closes it");

	gWhere = @"the cheat sheet";
	ChooseCommand(@selector(commandCheatSheet:));
	theWindow = [[CurvedSpacesCheatSheetController sharedController] valueForKey:@"itsPanel"];
	CHECK([theWindow isVisible], @"it opens");
	CheckOnScreen(theWindow);
	FitOnScreen(theWindow);
	RunFor(0.5);
	RestOnAllIn([theWindow contentView], @"the cheat sheet");
	CheckSmallest(theWindow, nil);
	ChooseCommand(@selector(commandCheatSheet:));
	CHECK( ! [theWindow isVisible], @"the menu's item closes it again");
	HidePanels(false);
}

static NSButton *ProgressButton(void)	//	in the window of a long computation, if it's there
{
	NSButton	*theButton;

	for (NSWindow *theWindow in [NSApp windows])
		if ([theWindow isVisible])
		{
			theButton = ButtonTitled([theWindow contentView], @"Cancel (Esc)");
			if (theButton != nil)
				return theButton;
		}
	return nil;
}

static void TestProgressWindow(NSPopUpButton *aList)
{
	//	While the program computes, it looks at its events only now and then, twenty times a second.  The pointer
	//	rests on the button, whose explanation must come all the same, and then the button is pressed.  The test
	//	does all this whenever the computation has told its window how far it is, without holding it up.
	__block NSButton		*theButton	= nil;
	__block NSPoint			thePoint	= NSZeroPoint;
	__block double			theStart	= 0.0,	//	when the pointer came to the button
							theDelay	= -1.0,	//	until its explanation showed
							theLast		= 0.0;
	__block unsigned int	theReports	= 0,
							theTicks	= 0;
	__block bool			theDoneFlag	= false;
	const SEL				theSelector	= NSSelectorFromString(@"report:");
	Method					theMethod	= class_getInstanceMethod(NSClassFromString(@"CurvedSpacesProgressWindow"), theSelector);
	bool					(*theOld)(id, SEL, const void *);
	IMP						theNew;
	NSInteger				theDeepest	= -1,
							i;
	NSTimer					*theTimer;
	NSDictionary			*theBefore;
	NSArray					*theDifferences;

	gWhere = @"the progress window";
	CHECK( ! FlatComparisonShows() && [aList isEnabled], @"a tiling can be built now (“%@”:  %@)", [MainWindow() title], [aList explanation]);
	CHECK(theMethod != NULL, @"the computation tells its window how far it is");
	for (i = 0; i < [aList numberOfItems]; i++)	//	the deepest tiling that can be built here, if it isn't the one shown
		if ([[aList itemAtIndex:i] isEnabled] && i != [aList indexOfSelectedItem] && [[aList itemAtIndex:i] tag] > 0
		 && (theDeepest < 0 || [[aList itemAtIndex:i] tag] > [[aList itemAtIndex:theDeepest] tag]))
		{
			theDeepest = i;
		}
	CHECK(theDeepest >= 0, @"the list offers another depth");
	if (theDeepest < 0 || theMethod == NULL)
		return;
	HidePanels(true);	//	(the Deep Tiling panel lies over other windows)
	theBefore			= Snapshot();
	gQuestionExpected	= true;
	PutPointerAway();
	theTimer = [NSTimer timerWithTimeInterval:0.05 repeats:YES block:^(NSTimer *aTimer)	//	(only to know whether timers go on meanwhile)
	{
		(void) aTimer;
		theTicks++;
	}];
	[[NSRunLoop mainRunLoop] addTimer:theTimer forMode:NSRunLoopCommonModes];
	theOld = (bool (*)(id, SEL, const void *)) method_getImplementation(theMethod);
	theNew = imp_implementationWithBlock(^bool(id aWindow, const void *aReport)
	{
		bool	theGoOnFlag	= (*theOld)(aWindow, theSelector, aReport);

		if (theDoneFlag || Now() - theLast < 0.05)
			return theGoOnFlag;
		theLast		= Now();
		gLastSign	= theLast;
		theReports++;
		if (theButton == nil)
		{
			theButton = ProgressButton();
			if (theButton == nil)
				return theGoOnFlag;
			theStart = Now();
			if (FindPlaceOn(theButton, &thePoint))
				PutPointer(thePoint);
			else
				CHECK(false, @"the pointer can't touch its button (%@)", WhatLiesAt(theButton));
			return theGoOnFlag;
		}
		if ([[Explainer() shownExplanation] isEqualToString:[theButton explanation]])
		{
			theDelay = Now() - theStart;
			CheckShownExplanation(NameOf(theButton), thePoint, false, false);
			CHECK(HasRoundLook([[theButton window] contentView]), @"it has the plain round look");
			CHECK([[theButton window] level] > NSFloatingWindowLevel, @"it lies in front of the windows that float (%ld)", (long) [[theButton window] level]);
			CheckLayoutOf([[theButton window] contentView], @"");
		}
		else
		if (Now() - theStart < 2.0 * REST_LIMIT)
			return theGoOnFlag;
		theDoneFlag = true;
		[theButton performClick:nil];
		return theGoOnFlag;
	});
	(void) method_setImplementation(theMethod, theNew);
	ChooseInList(aList, theDeepest);
	(void) method_setImplementation(theMethod, (IMP) theOld);
	(void) imp_removeBlock(theNew);
	[theTimer invalidate];
	gQuestionExpected = false;
	fprintf(stderr, "explanations:  note:  a tiling to “%s”:  its window came after %u looks, and the button's explanation after %.2f seconds;  the test's timer went off %u times\n",
		[[[aList itemAtIndex:theDeepest] title] UTF8String], theReports, theDelay, theTicks);
	CHECK(theButton != nil, @"it comes");
	CHECK(theDelay >= 0.0, @"while the program computes, its button explains itself");
	if (theButton != nil)
	{
		gNumRests++;
		[gVisited addObject:theButton];
		[gVisitedKinds addObject:KindOf(theButton)];
	}
	theDifferences = Differences(theBefore, Snapshot());
	CHECK([theDifferences count] == 0, @"its button leaves everything as it was (%@)", FirstOf(theDifferences));
	HidePanels(false);
}

static void TestSheets(void)
{
	NSPopUpButton	*theList;
	NSTabView		*theTabs	= [gController valueForKey:@"itsTabView"];

	HidePanels(true);
	FitOnScreen(MainWindow());
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	WalkSheet(MainWindow(), @"the list of spaces", GetLocalizedTextAsNSString(u"Cancel"), ^{ ChooseCommand(@selector(commandChooseSpace:)); });
	HidePanels(false);

	//	The window of a long computation
	gWhere = @"the progress window";
	[theTabs selectTabViewItemAtIndex:2];
	RunFor(0.3);
	theList = ListLabeled([[theTabs selectedTabViewItem] view], @"Build tiling to:");
	CHECK(theList != nil, @"the Tiling tab has the list “Build tiling to:”");
	if (theList != nil)
		TestProgressWindow(theList);
}

static NSArray<NSWindow *> *FloatingWindows(void)	//	from the front to the back
{
	NSMutableArray<NSWindow *>	*theWindows	= [NSMutableArray array];
	NSWindow					*theWindow;

	for (NSNumber *theNumber in [NSWindow windowNumbersWithOptions:0])
	{
		theWindow = [NSApp windowWithWindowNumber:[theNumber integerValue]];
		if (theWindow != nil && [theWindow level] == NSFloatingWindowLevel && ! [theWindow ignoresMouseEvents])
			[theWindows addObject:theWindow];
	}
	return theWindows;
}

static NSString *OrderOfWindows(void)	//	for messages, from the front to the back
{
	NSMutableArray<NSString *>	*theNames	= [NSMutableArray array];
	NSWindow					*theWindow;

	for (NSNumber *theNumber in [NSWindow windowNumbersWithOptions:0])
	{
		theWindow = [NSApp windowWithWindowNumber:[theNumber integerValue]];
		if (theWindow != nil)
			[theNames addObject:[NSString stringWithFormat:@"%@“%@” (%ld)", ([theWindow isSheet] ? @"the sheet " : @""), [theWindow title], (long) [theWindow level]]];
	}
	return [theNames componentsJoinedByString:@", "];
}

static bool LieInThisOrder(NSArray<NSWindow *> *someWindows)	//	from the front to the back, and all of them in sight
{
	NSArray<NSNumber *>	*theOrder	= [NSWindow windowNumbersWithOptions:0];
	NSUInteger			theLast		= 0,
						thePlace;

	for (NSWindow *theWindow in someWindows)
	{
		thePlace = [theOrder indexOfObject:@([theWindow windowNumber])];
		if (thePlace == NSNotFound || thePlace < theLast)
			return false;
		theLast = thePlace;
	}
	return true;
}

static void TestSheetsInFront(void)
{
	//	The Deep Tiling panel, the maps and How to Fly float over the main window, but not over a sheet that hangs from it and
	//	is in use, though they lie in the same place here.  They keep their own places and their order.
	const SEL					theActions[3]	= {@selector(commandSaveView:), @selector(commandChooseSpace:), @selector(commandSaveImageRGB:)};
	NSWindow					*theMain		= MainWindow(),
								*theHelp		= [(GeometryGamesAppDelegate *) [NSApp delegate] helpWindow],
								*theMaps		= [Maps() window],
								*thePanel		= PanelNow(),
								*theSettings,
								*theSheet;
	NSMutableArray<NSValue *>	*theOldFrames	= [NSMutableArray array];
	NSArray<NSWindow *>			*theThree,
								*theFloatingOnes,
								*theInFront,	//	the sheet, what floats, the main window
								*theBehind;		//	what floats, the sheet, the main window
	__block NSPoint				thePoint;
	bool						theOldFlags[3];
	NSUInteger					i;

	gWhere = @"a sheet, and the windows that float";
	CHECK(theMain != nil && theHelp != nil && theMaps != nil && thePanel != nil, @"all of them are there");
	if (theMain == nil || theHelp == nil || theMaps == nil || thePanel == nil)
		return;
	FitOnScreen(theMain);
	[theMain makeKeyAndOrderFront:nil];
	theThree = @[theMaps, theHelp, thePanel];
	for (i = 0; i < 3; i++)
	{
		theOldFlags[i] = [theThree[i] isVisible];
		[theThree[i] orderFront:nil];
	}
	RunFor(0.3);
	theFloatingOnes = FloatingWindows();
	CHECK([theFloatingOnes isEqual:[[theThree reverseObjectEnumerator] allObjects]], @"the three float (%@)", OrderOfWindows());
	for (NSWindow *theWindow in theFloatingOnes)
	{
		[theOldFrames addObject:[NSValue valueWithRect:[theWindow frame]]];
		[theWindow setFrameOrigin:NSMakePoint(round(NSMidX([theMain frame]) - 0.5 * NSWidth([theWindow frame])),
											  round(NSMidY([theMain frame]) - 0.5 * NSHeight([theWindow frame])))];
	}

	gSheetExpected = true;
	for (i = 0; i < 3; i++)
	{
		gWhere = [NSString stringWithFormat:@"the sheet of %@, and the windows that float", NSStringFromSelector(theActions[i])];
		PutPointerAway();
		ChooseCommand(theActions[i]);
		CHECK(WaitUntil(15.0, ^bool(void) { return [[theMain attachedSheet] isVisible]; }), @"it comes");
		theSheet = [theMain attachedSheet];
		if (theSheet == nil)
			continue;
		if (theActions[i] != @selector(commandChooseSpace:))	//	(that one is made once and kept)
		{
			[gClosedSheets addObject:theSheet];
			if ([theSheet isKindOfClass:[NSSavePanel class]] && [[(NSSavePanel *) theSheet accessoryView] window] != nil)
				[gClosedSheets addObject:[[(NSSavePanel *) theSheet accessoryView] window]];
		}
		RunFor(1.0);
		theInFront	= [[@[theSheet] arrayByAddingObjectsFromArray:theFloatingOnes] arrayByAddingObject:theMain];
		theBehind	= [[theFloatingOnes arrayByAddingObject:theSheet] arrayByAddingObject:theMain];
		for (NSWindow *theWindow in theFloatingOnes)
			CHECK(NSIntersectsRect([theWindow frame], [theSheet frame]), @"“%@” lies in the same place (%@ and %@)", [theWindow title],
				NSStringFromRect([theWindow frame]), NSStringFromRect([theSheet frame]));
		CHECK(WaitUntil(2.0, ^bool(void) { return LieInThisOrder(theInFront); }), @"it lies in front of them, and they of the main window (%@)", OrderOfWindows());
		if ( ! [theSheet isKindOfClass:[NSSavePanel class]] )	//	(the Mac's own gets its controls from another program)
			for (NSView *theControl in ControlsIn([theSheet contentView]))
				if ( ! NSIsEmptyRect([theControl visibleRect]) )
					CHECK(WaitUntil(2.0, ^bool(void) { return FindPointOn(theControl, &thePoint); }), @"%@:  the pointer can touch it (%@)", NameOf(theControl), WhatLiesAt(theControl));
		if (i == 0)
		{
			WritePicture(@"explanation-sheet.jpg", nil);

			//	With another window in front, the sheet stays with its own window behind that one, and with one of the three
			//	in use these lie in front of the sheet.
			ChooseCommand(@selector(commandSettings:));
			RunFor(0.5);
			theSettings = [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsPanel"];
			CHECK([theSettings isKeyWindow] && theSettings != theMain && theSettings != theSheet, @"the Settings window comes to the front (%@)", OrderOfWindows());
			CHECK(WaitUntil(2.0, ^bool(void) { return LieInThisOrder(@[theSettings, theSheet, theMain]) && LieInThisOrder(theBehind); }),
				@"the sheet lies behind it, and in front of the main window (%@)", OrderOfWindows());
			[theSettings performClose:nil];
			[theSheet makeKeyAndOrderFront:nil];
			CHECK(WaitUntil(2.0, ^bool(void) { return LieInThisOrder(theInFront); }), @"once it's closed, the sheet is in front again (%@)", OrderOfWindows());
			[thePanel makeKeyWindow];
			CHECK(WaitUntil(2.0, ^bool(void) { return LieInThisOrder(theBehind); }), @"with the Deep Tiling panel in use, the sheet lies behind it (%@)", OrderOfWindows());
			[theMain makeKeyAndOrderFront:nil];
			CHECK(WaitUntil(2.0, ^bool(void) { return LieInThisOrder(theInFront); }), @"and with its window in use, in front again (%@)", OrderOfWindows());
		}
		if ([theSheet isKindOfClass:[NSSavePanel class]])
			[(NSSavePanel *) theSheet cancel:nil];
		else
			Press(ButtonTitled([theSheet contentView], (theActions[i] == @selector(commandChooseSpace:) ? GetLocalizedTextAsNSString(u"Cancel") : @"Cancel")));
		CHECK(WaitUntil(15.0, ^bool(void) { return [theMain attachedSheet] == nil; }), @"Cancel closes it");
		CHECK([FloatingWindows() isEqual:theFloatingOnes], @"the three float as before (%@)", OrderOfWindows());
	}
	gSheetExpected = false;

	gWhere = @"a sheet, and the windows that float";
	for (i = 0; i < [theFloatingOnes count]; i++)
		[theFloatingOnes[i] setFrameOrigin:[theOldFrames[i] rectValue].origin];
	for (i = 0; i < 3; i++)
		if ( ! theOldFlags[i] )
			[theThree[i] orderOut:nil];
	[theMain makeKeyAndOrderFront:nil];
	RunFor(0.3);
}

static void TestAbout(void)
{
	//	The About window, and what tells of a newer version:  the window itself, a button in the main window's
	//	title bar and an item of the program's menu.  No page opens in the web browser.
	CurvedSpacesVersionWatcher	*theWatcher		= [CurvedSpacesVersionWatcher sharedWatcher];
	CurvedSpacesVersionNotice	*theNotice		= [gController valueForKey:@"itsVersionNotice"];
	NSMenuItem					*theItem		= ItemWithAction([NSApp mainMenu], @selector(commandNewerVersion:), -1);
	NSMutableArray<NSString *>	*theAddresses	= [NSMutableArray array];
	NSWindow					*theWindow;
	NSButton					*theButton;
	NSPoint						thePoint;
	__block bool				theAnswerFlag	= false;

	gWhere = @"the About window";
	HidePanels(true);
	[theWatcher setAddressOpener:^(NSURL *anAddress) { [theAddresses addObject:[anAddress absoluteString]]; }];
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	ChooseCommand(@selector(commandAboutDeepTiling:));
	theWindow = [[CurvedSpacesAboutWindowController sharedController] panel];
	CHECK([theWindow isVisible] && [theWindow isKeyWindow], @"it comes to the front");
	CheckOnScreen(theWindow);
	CHECK( ! [theNotice isShown] && [[theNotice button] window] == nil && [theItem isHidden] && ButtonTitled([theWindow contentView], @"Get It") == nil,
		@"nothing tells of a newer version yet");
	RestOnAllIn([theWindow contentView], gWhere);
	theButton = ButtonTitled([theWindow contentView], @"Check for a Newer Version");
	CHECK(theButton != nil, @"it has the button Check for a Newer Version");
	if (theButton == nil)
		return;

	gWhere = @"the About window, with a newer version";
	SetLatestVersion(@"9.9");
	ClickWithPointer(theButton, NameOf(theButton), @"first");
	CHECK(WaitUntil(40.0, ^bool(void) { return ! [theWatcher isLooking]; }), @"the answer comes");
	theButton = ButtonTitled([theWindow contentView], @"Get It");
	CHECK(theButton != nil, @"then it has the button Get It");
	RestOnAllIn([theWindow contentView], gWhere);
	WritePicture(@"explanation-about.jpg", theWindow);
	if (theButton != nil)
		ClickWithPointer(theButton, NameOf(theButton), @"first");
	CHECK([theAddresses count] == 1 && [[theAddresses lastObject] hasSuffix:@"/curved-spaces-deep-tiling/releases/latest"], @"Get It opens the release's page (%@)", theAddresses);
	PutPointerAway();
	[theWindow makeKeyAndOrderFront:nil];
	[NSApp postEvent:KeyEvent(0x001B, 53, 0) atStart:NO];
	RunFor(0.3);
	CHECK( ! [theWindow isVisible], @"Esc closes it");

	gWhere = @"the title bar, with a newer version";
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.3);
	CHECK([theNotice isShown] && [[theNotice button] window] == MainWindow() && ! [theItem isHidden], @"it has the button, and the program's menu the item");
	RestOnAllIn([[theNotice button] superview], gWhere);
	if (FindPlaceOn([theNotice button], &thePoint))
	{
		PutPointer(thePoint);
		(void) ExplanationShows(thePoint);
		WritePicture(@"explanation-newer-version.jpg", MainWindow());
	}
	ClickWithPointer([theNotice button], @"the title bar's button", @"first");
	CHECK([theAddresses count] == 2 && [[theAddresses lastObject] isEqualToString:[theAddresses firstObject]], @"the button opens the same page (%@)", theAddresses);
	WalkMenu([[[NSApp mainMenu] itemAtIndex:0] submenu], @"of the program, with a newer version");
	ChooseItem(theItem);
	CHECK([theAddresses count] == 3 && [[theAddresses lastObject] isEqualToString:[theAddresses firstObject]], @"the menu's item opens the same page (%@)", theAddresses);

	//	The user's no takes both away.
	gWhere = @"the title bar";
	[theWatcher setLooksByItself:false];
	RunFor(0.2);
	CHECK( ! [theNotice isShown] && [[theNotice button] window] == nil && [theItem isHidden], @"turned off in the Preferences, the notice goes");
	[theWatcher setLooksByItself:true];

	//	The same version, and no answer
	SetLatestVersion([[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"]);
	[theWatcher lookNow:^(NSString *anAnswer, NSString *aNewerVersion)
	{
		CHECK([anAnswer hasPrefix:@"You have the newest version"] && aNewerVersion == nil, @"with the same version on the web it says “%@”", anAnswer);
		theAnswerFlag = true;
	}];
	CHECK(WaitUntil(40.0, ^bool(void) { return theAnswerFlag; }), @"that answer comes too");
	CHECK( ! [theNotice isShown] && [[theNotice button] window] == nil && [theItem isHidden], @"and nothing tells of a newer version");
	SetLatestVersion(nil);
	HidePanels(false);
}

static NSWindow *WindowOpenedBy(NSMenuItem *anItem)	//	nil if none came
{
	NSMutableSet<NSWindow *>	*theOpenOnes	= [NSMutableSet set];

	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	for (NSWindow *theWindow in [NSApp windows])
		if ([theWindow isVisible])
			[theOpenOnes addObject:theWindow];
	ChooseItem(anItem);
	for (NSWindow *theWindow in [NSApp windows])
		if ([theWindow isVisible] && ! [theWindow ignoresMouseEvents] && ! [theOpenOnes containsObject:theWindow])
			return theWindow;
	return nil;
}

static void CheckFactorOf(NSWindow *aWindow)
{
	//	Its controls have the size that the user chose, or the largest smaller one with which the window, made as small as
	//	it can be, still fits the screen.  (The Deep Field window's depends on the window's own size too, and can be smaller
	//	than any on the Preferences page.)
	const CGFloat	theFactor		= FactorIn([aWindow contentView]);
	const NSSize	theRoom			= ScreenRoom().size,
					theBorder		= [aWindow frameRectForContentRect:NSZeroRect].size,
					theSmallest		= [aWindow contentMinSize];
	bool			theKnownFlag	= (aWindow == [Field() window] && theFactor >= 0.85);
	CGFloat			theRatio;
	unsigned int	i;

	for (i = 0; i < NUM_LOOK_SIZES; i++)
	{
		if (fabs(theFactor - gLookSizes[i].itsFactor) < 1.0e-6)
			theKnownFlag = true;
		if ( ! [[aWindow contentView] isKindOfClass:[CurvedSpacesWindowView class]]
		 || gLookSizes[i].itsFactor < theFactor + 1.0e-6 || gLookSizes[i].itsFactor > ChosenLookFactor() + 1.0e-6)
			continue;
		theRatio = gLookSizes[i].itsFactor / theFactor;
		CHECK(theRatio * theSmallest.width + theBorder.width > theRoom.width - 2.0 || theRatio * theSmallest.height + theBorder.height > theRoom.height - 2.0,
			@"it shows at %g percent, and there would be room for %g", 100.0 * theFactor, 100.0 * gLookSizes[i].itsFactor);
	}
	CHECK(theKnownFlag && theFactor <= ChosenLookFactor() + 1.0e-6, @"it shows at one of the sizes up to the chosen one (%g of %g percent)", 100.0 * theFactor, 100.0 * ChosenLookFactor());
	if ([aWindow sheetParent] == nil)
		CHECK(NSContainsRect(NSInsetRect(ScreenRoom(), -0.5, -0.5), [aWindow frame]), @"it's wholly on the screen (%@ of %@)", NSStringFromRect([aWindow frame]),
			NSStringFromRect(ScreenRoom()));
}

static const unsigned int	gOrderOfSizes[NUM_LOOK_SIZES]	= {2, 0, 1};	//	the usual one last

static double AtRandom(void)	//	from 0 to 1, the same numbers in each run
{
	static uint32_t	theNumber	= 20270101;

	theNumber = 1664525u * theNumber + 1013904223u;
	return (double) (theNumber >> 8) / 16777216.0;
}

static CGFloat ScrolledAtRandom(NSScrollView *aView)	//	a quarter of the time to the top, and a quarter to the very end, which needn't be a whole pixel
{
	const CGFloat	theEnd		= fmax(0.0, NSHeight([[aView documentView] frame]) - NSHeight([[aView contentView] bounds]));
	const double	theNumber	= AtRandom();

	return (theNumber < 0.25 ? 0.0 : theNumber < 0.5 ? theEnd : 2.0 * (theNumber - 0.5) * theEnd);
}

static void FindWhatScrolls(NSView *aView, NSMutableArray<NSScrollView *> *someViews)	//	in sight, but for a web page
{
	if ([aView isHidden] || [aView isKindOfClass:[WKWebView class]])
		return;
	if ([aView isKindOfClass:[NSScrollView class]])
		[someViews addObject:(NSScrollView *) aView];
	for (NSView *thePart in [NSArray arrayWithArray:[aView subviews]])
		FindWhatScrolls(thePart, someViews);
}

static void TryAtRandom(NSWindow *aWindow, NSTabView *aTabView, int aNumSteps)	//	aTabView:  its tabs, or nil
{
	//	In whichever size the user draws the window, on whichever of its tabs, and wherever its page or its list is scrolled to,
	//	everything is whole, and the Mac's layout comes to rest (see CountLayout()).
	const bool								theSizeFlag		= (([aWindow styleMask] & NSWindowStyleMaskResizable) != 0 && ! [aWindow isSheet]);
	const NSRect							theOldFrame		= [aWindow frame];
	const NSSize							theLeast		= [aWindow contentMinSize],
											theMost			= [aWindow contentRectForFrameRect:ScreenRoom()].size;
	const NSInteger							theTab			= (aTabView != nil ? [aTabView indexOfTabViewItem:[aTabView selectedTabViewItem]] : 0);
	NSString								*theOldWhere	= gWhere;
	NSMapTable<NSScrollView *, NSValue *>	*theOldPlaces	= [NSMapTable strongToStrongObjectsMapTable];
	NSMutableArray<NSScrollView *>			*theViews;
	NSRect									theFrame;
	int										i;

	gWhere = [theOldWhere stringByAppendingString:@", at random"];
	PutPointerAway();
	for (i = 0; i < aNumSteps; i++)
	{
		if (theSizeFlag)
		{
			theFrame		= [aWindow frameRectForContentRect:NSMakeRect(0.0, 0.0,
								round(theLeast.width  + AtRandom() * fmax(0.0, theMost.width  - theLeast.width)),
								round(theLeast.height + AtRandom() * fmax(0.0, theMost.height - theLeast.height)))];
			theFrame.origin	= NSMakePoint(NSMinX(ScreenRoom()), NSMaxY(ScreenRoom()) - NSHeight(theFrame));
			[aWindow setFrame:theFrame display:YES];
		}
		if (aTabView != nil)
			[aTabView selectTabViewItemAtIndex:(NSInteger) (0.999 * AtRandom() * (double) [aTabView numberOfTabViewItems])];
		theViews = [NSMutableArray array];
		FindWhatScrolls([aWindow contentView], theViews);
		for (NSScrollView *theView in theViews)
		{
			NSClipView	*theClip	= [theView contentView];

			if ([theOldPlaces objectForKey:theView] == nil)
				[theOldPlaces setObject:[NSValue valueWithPoint:[theClip bounds].origin] forKey:theView];
			[theClip scrollToPoint:NSMakePoint(NSMinX([theClip bounds]), ScrolledAtRandom(theView))];
			[theView reflectScrolledClipView:theClip];
		}
		RunFor(0.02);
		gNumRandomSteps++;
		if (i % 8 == 7)
			CheckLayoutOf([aWindow contentView], [NSString stringWithFormat:@"%@:  ", NSStringFromSize([[aWindow contentView] frame].size)]);
	}

	if (theSizeFlag)
		[aWindow setFrame:theOldFrame display:YES];
	if (aTabView != nil)
		[aTabView selectTabViewItemAtIndex:theTab];
	for (NSScrollView *theView in theOldPlaces)
	{
		[[theView contentView] scrollToPoint:[[theOldPlaces objectForKey:theView] pointValue]];
		[theView reflectScrolledClipView:[theView contentView]];
	}
	RunFor(0.1);
	CheckLayoutOf([aWindow contentView], @"as it was before:  ");
	gWhere = theOldWhere;
}

static void CheckSizesOf(NSWindow *aWindow, NSString *aName, NSTabView *aTabView)	//	aTabView:  its tabs, or nil
{
	//	The window takes each size while it's open.  Its contents are in order in each, and the pointer finds a button.
	const NSInteger	theTab		= (aTabView != nil ? [aTabView indexOfTabViewItem:[aTabView selectedTabViewItem]] : 0);
	const NSSize	theOldSize	= [aWindow frame].size;
	const CGFloat	theFactor	= ChosenLookFactor();
	NSButton		*theButton;
	unsigned int	s;
	NSInteger		i;

	for (s = 0; s < NUM_LOOK_SIZES; s++)
	{
		gWhere = [NSString stringWithFormat:@"%@, %s", aName, gLookSizes[gOrderOfSizes[s]].itsName];
		ChooseLookFactor(gLookSizes[gOrderOfSizes[s]].itsFactor);
		RunFor(0.3);
		CheckFactorOf(aWindow);
		for (i = 0; i < (aTabView != nil ? [aTabView numberOfTabViewItems] : 1); i++)
		{
			if (aTabView != nil)
			{
				[aTabView selectTabViewItemAtIndex:i];
				RunFor(0.2);
			}
			CheckLayoutOf([aWindow contentView], @"");
		}
		TryAtRandom(aWindow, aTabView, 32);
		PutPointerAway();
		theButton = PlainButtonAt(aWindow, 0);
		if (theButton != nil)
			(void) RestOn(theButton);
	}
	if (aTabView != nil)
		[aTabView selectTabViewItemAtIndex:theTab];
	RunFor(0.1);
	if (fabs(ChosenLookFactor() - theFactor) < 1.0e-6)
		CHECK(fabs([aWindow frame].size.width - theOldSize.width) < 1.01 && fabs([aWindow frame].size.height - theOldSize.height) < 1.01,
			@"with the letters in their size of before, it's as large as it was (%@, was %@)", NSStringFromSize([aWindow frame].size), NSStringFromSize(theOldSize));
	PutPointerAway();
}

static bool	gPlainPicturesFlag	= false;	//	of the windows alone, without an explanation

static void WriteLooks(NSWindow *aWindow, NSString *aName)	//	in dark and in light, with the explanation of its last button
{
	const ColorsChoice	theOldChoice	= ColorsChoiceSetting();
	NSButton			*theButton		= nil;
	NSPoint				thePoint;
	int					i;

	for (NSView *theControl in ControlsIn([aWindow contentView]))
		if ([theControl isKindOfClass:[NSButton class]] && ! [theControl isKindOfClass:[NSPopUpButton class]])
			theButton = (NSButton *) theControl;
	for (i = 0; i < 2; i++)
	{
		SetColorsChoice(i == 0 ? ColorsDark : ColorsLight);
		PutPointerAway();
		if ( ! gPlainPicturesFlag && theButton != nil && FindPlaceOn(theButton, &thePoint))
		{
			PutPointer(thePoint);
			(void) ExplanationShows(thePoint);
		}
		RunFor(0.3);
		WritePicture([NSString stringWithFormat:@"look-%@-%s.jpg", aName, (i == 0 ? "dark" : "light")], aWindow);
	}
	SetColorsChoice(theOldChoice);
	PutPointerAway();
}

static void TestLargerScreen(void)
{
	//	The program as it comes up on a screen like those that most people have:  two pictures of it are for a person to look
	//	at.  Then the main window gets small, since GitHub's Macs take long to draw a large view.
	const ColorsChoice	theOldChoice	= ColorsChoiceSetting();
	int					i;

	gWhere = @"the larger screen";
	CHECK(NSWidth(ScreenRoom()) > 1400.0 && NSHeight(ScreenRoom()) > 900.0, @"it's a larger one (%@)", NSStringFromRect(ScreenRoom()));
	CHECK([[[NSScreen screens] objectAtIndex:0] backingScaleFactor] > 1.5, @"its pixels are finer");
	for (NSWindow *theWindow in [NSApp windows])	//	(How to Fly comes up with the program, and its page takes a moment to load)
		if ([theWindow isVisible] && PageIn([theWindow contentView]) != nil)
			CHECK(WaitUntil(20.0, ^bool(void) { return PageShows(PageIn([theWindow contentView])); }), @"the page of the window \u201C%@\u201D shows", [theWindow title]);
	for (i = 0; i < 2; i++)
	{
		SetColorsChoice(i == 0 ? ColorsDark : ColorsLight);
		PutPointerAway();
		RunFor(1.0);
		WritePicture((i == 0 ? @"look-whole-screen-dark.jpg" : @"look-whole-screen-light.jpg"), nil);
	}
	SetColorsChoice(theOldChoice);
	[MainWindow() setFrame:(NSRect){{NSMinX(ScreenRoom()) + 40.0, NSMaxY(ScreenRoom()) - 740.0}, {1000.0, 700.0}} display:YES];
	RunFor(1.0);
}

#pragma mark -
#pragma mark two screens (version 6.3.18)

static bool IsOnTestScreen(NSWindow *aWindow)	//	most of it, and it's drawn in that screen's pixels
{
	return [aWindow screen] != nil && NSEqualRects([[aWindow screen] frame], [TestScreen() frame])
		&& fabs([aWindow backingScaleFactor] - [TestScreen() backingScaleFactor]) < 1.0e-6;
}

static void PutOnScreen(NSWindow *aWindow, NSUInteger aScreen)	//	in its upper left corner.  From then on the test works there
{
	gScreen = aScreen;
	[aWindow setFrameTopLeftPoint:NSMakePoint(NSMinX(ScreenRoom()), NSMaxY(ScreenRoom()))];
	CHECK(WaitUntil(3.0, ^bool(void) { return IsOnTestScreen(aWindow); }), @"it's on the %s screen, in that one's pixels (%@ at %g to a point)", (aScreen == 0 ? "first" : "second"),
		NSStringFromRect([aWindow frame]), [aWindow backingScaleFactor]);
	RunFor(0.6);	//	(every tenth of a second the program looks whether the user has let go of the window)
}

static uint64_t NumPictures(void)	//	that the main view has drawn while it flies:  each step of the flight is one
{
	GeometryGamesModel	*theModel	= [gController valueForKey:@"itsModel"];
	ModelData			*md			= NULL;
	uint64_t			theNumber;

	[theModel lockModelData:&md];
	theNumber = md->itsChangeCount;
	[theModel unlockModelData:&md];
	return theNumber;
}

static void CheckMainView(void)
{
	//	The main view has as many pixels as its screen gives it, and the flight goes on, in time with that screen:
	//	pictures that come quicker than the screen shows them would only cost time.
	NSView			*theView	= [gController valueForKey:@"itsCurvedSpacesView"];
	const NSSize	thePixels	= [theView convertSizeToBacking:[theView bounds].size];
	double			theFlight,
					theStart,
					theRate,
					theScreensRate	= 0.0;
	uint64_t		theNumber;

	if (@available(macOS 12.0, *))
		theScreensRate = (double) [TestScreen() maximumFramesPerSecond];
	SetSpeed(0.05);
	RunFor(0.2);
	theStart	= Now();
	theNumber	= NumPictures();
	theFlight	= Flight(2.0);
	theRate		= (double) (NumPictures() - theNumber) / (Now() - theStart);
	CHECK(theFlight > 1.0e-4, @"the view flies (by %g in two seconds)", theFlight);
	CHECK(theScreensRate <= 0.0 || theRate < 1.1 * theScreensRate + 2.0, @"it's drawn %.1f times a second, and the screen shows %g pictures", theRate, theScreensRate);
	fprintf(stderr, "explanations:  note:  %s:  the view is drawn %.1f times a second, and its screen shows %g pictures\n", [gWhere UTF8String], theRate, theScreensRate);
	SetSpeed(0.0);
	RunFor(0.2);
	CHECK(NSEqualSizes([[[theView layer] valueForKey:@"drawableSize"] sizeValue], thePixels), @"it's drawn with %@ pixels, and has %@ on its screen",
		NSStringFromSize([[[theView layer] valueForKey:@"drawableSize"] sizeValue]), NSStringFromSize(thePixels));
}

static void CheckWaits(void)
{
	//	While the view flies, the main thread mustn't wait long for the model, which it needs at each step of the mouse.
	//	The view's own thread keeps the model while it draws.  If that one keeps time with a quicker screen than the one that
	//	shows the window, it waits for the slower one in there.  (So it was before version 6.3.18:  on a screen with 60
	//	pictures a second beside one with 120, this thread waited 10 milliseconds nearly each time, and longer than 4
	//	milliseconds in 169 to 188 of 200 times.  Since then it does so in none at best, and in up to 100 while one of
	//	GitHub's Macs, which are virtual ones, is slow in giving the view its next picture.)
	GeometryGamesModel	*theModel	= [gController valueForKey:@"itsModel"];
	ModelData			*md			= NULL;
	double				theWait,
						theSum		= 0.0;
	unsigned int		i,
						theNumLong	= 0;

	SetSpeed(0.05);
	RunFor(0.3);
	for (i = 0; i < 200; i++)
	{
		RunFor(0.005);
		theWait = Now();
		[theModel lockModelData:&md];
		[theModel unlockModelData:&md];
		theWait = Now() - theWait;
		theSum += theWait;
		if (theWait > 0.004)
			theNumLong++;
	}
	SetSpeed(0.0);
	RunFor(0.2);
	CHECK(theNumLong < 140, @"the main thread waited for the model longer than 4 milliseconds in %u of 200 times", theNumLong);
	fprintf(stderr, "explanations:  note:  %s:  the main thread waits %.2f ms for the model, longer than 4 ms in %u of 200 times\n", [gWhere UTF8String], 1000.0 * theSum / 200.0, theNumLong);
}

static void TestOnBothScreens(NSWindow *aWindow, NSTabView *aTabView, NSString *aName, NSString *aPicture)	//	aTabView:  its tabs, or nil
{
	//	To the second screen and back.  On each its controls have the largest size that has room there, up to the chosen one.
	const NSRect								theOldFrame		= [aWindow frame];
	const CGFloat								theOldFactor	= FactorIn([aWindow contentView]);
	const NSInteger								theTab			= (aTabView != nil ? [aTabView indexOfTabViewItem:[aTabView selectedTabViewItem]] : 0);
	NSMutableDictionary<NSString *, NSValue *>	*theOldPlaces	= [NSMutableDictionary dictionary],
												*theNewPlaces	= [NSMutableDictionary dictionary];
	NSSize										theSize,
												theRoom			= NSZeroSize;	//	on the second screen
	NSButton									*theButton;
	NSUInteger									s;
	NSInteger									i;

	NotePlaces([aWindow contentView], @"", theOldPlaces);
	for (s = 1; s <= 2; s++)
	{
		gWhere = [NSString stringWithFormat:@"%@, %s", aName, (s == 1 ? "on the second screen" : "back on the first screen")];
		PutOnScreen(aWindow, 2 - s);
		theSize = [aWindow frame].size;
		if (s == 1)
		{
			FitOnScreen(aWindow);	//	(as its user would.  The program leaves a window as large as the user made it)
			theRoom = ScreenRoom().size;
		}
		else
		{
			//	(A window that was larger than the second screen was cut to its room there, and stays so.)
			CHECK((fabs(theSize.width - NSWidth(theOldFrame)) < 1.01	|| (NSWidth(theOldFrame) > theRoom.width	&& theSize.width <= NSWidth(theOldFrame)))
			   && (fabs(theSize.height - NSHeight(theOldFrame)) < 1.01	|| (NSHeight(theOldFrame) > theRoom.height	&& theSize.height <= NSHeight(theOldFrame))),
				@"it's as large as before (%@, was %@)", NSStringFromSize(theSize), NSStringFromSize(theOldFrame.size));
			[aWindow setFrame:theOldFrame display:YES];
			RunFor(0.1);
			CHECK(fabs(FactorIn([aWindow contentView]) - theOldFactor) < 1.0e-6, @"its controls have the size of before (%g percent, was %g)", 100.0*FactorIn([aWindow contentView]), 100.0*theOldFactor);
		}
		RunFor(0.2);
		if (HasRoundLook([aWindow contentView]))
			CheckFactorOf(aWindow);
		else
			CheckOnScreen(aWindow);
		for (i = 0; i < (aTabView != nil ? [aTabView numberOfTabViewItems] : 1); i++)
		{
			if (aTabView != nil)
			{
				[aTabView selectTabViewItemAtIndex:i];
				RunFor(0.2);
			}
			CheckLayoutOf([aWindow contentView], @"");
		}
		if (aTabView != nil)
		{
			[aTabView selectTabViewItemAtIndex:theTab];
			RunFor(0.2);
		}
		PutPointerAway();
		theButton = PlainButtonAt(aWindow, 0);
		if (theButton != nil)
			(void) RestOn(theButton);
		if (s == 1)
			WritePicture([NSString stringWithFormat:@"look-second-screen-%@.jpg", aPicture], aWindow);
		fprintf(stderr, "explanations:  note:  %s:  %g percent, %s\n", [gWhere UTF8String], 100.0 * FactorIn([aWindow contentView]), [NSStringFromRect([aWindow frame]) UTF8String]);
	}
	NotePlaces([aWindow contentView], @"", theNewPlaces);
	CheckPlaces(theOldPlaces, theNewPlaces, @"back on the first screen");
}

static void TestPanelOnBothScreens(void)
{
	//	Each form and tab of the Deep Tiling panel, which scrolls where a screen hasn't the room for it
	NSTabView		*theTabs	= [gController valueForKey:@"itsTabView"];
	NSString		*theName,
					*theLabel;
	NSRect			theOldFrame;
	CGFloat			theOldFactor;
	NSButton		*theButton;
	NSInteger		theForm,
					i;
	NSUInteger		s;

	for (theForm = 0; theForm < 3; theForm++)
	{
		[gController setDeepTilingPanelForm:theForm];
		for (i = 0; i < (theForm == 1 ? [theTabs numberOfTabViewItems] : 1); i++)
		{
			if (theForm == 1)
				[theTabs selectTabViewItemAtIndex:i];
			RunFor(0.3);
			theLabel		= (theForm == 0 ? @"simple" : theForm == 2 ? @"all-tabs" : [[[theTabs selectedTabViewItem] label] lowercaseString]);
			theName			= [@"the panel, " stringByAppendingString:theLabel];
			theOldFrame		= [PanelNow() frame];
			theOldFactor	= FactorIn([PanelNow() contentView]);
			for (s = 1; s <= 2; s++)
			{
				gWhere = [NSString stringWithFormat:@"%@, %s", theName, (s == 1 ? "on the second screen" : "back on the first screen")];
				PutOnScreen(PanelNow(), 2 - s);
				CheckPanelPlace(@"there");
				CHECK(fabs(FactorIn([PanelNow() contentView]) - [gController panelFactor]) < 1.0e-6, @"it shows at %g percent, and %g would have room", 100.0*FactorIn([PanelNow() contentView]),
					100.0*[gController panelFactor]);
				CheckLayoutOf([PanelNow() contentView], @"");
				PutPointerAway();
				theButton = PlainButtonAt(PanelNow(), 0);
				if (theButton != nil)
					(void) RestOn(theButton);
				if (s == 1)
					WritePicture([NSString stringWithFormat:@"look-second-screen-panel-%@.jpg", theLabel], PanelNow());
				fprintf(stderr, "explanations:  note:  %s:  %g percent, %s\n", [gWhere UTF8String], 100.0 * FactorIn([PanelNow() contentView]), [NSStringFromRect([PanelNow() frame]) UTF8String]);
			}
			CHECK(fabs(FactorIn([PanelNow() contentView]) - theOldFactor) < 1.0e-6 && NSEqualSizes([PanelNow() frame].size, theOldFrame.size),
				@"it's as it was before (%@ at %g percent, was %@ at %g)", NSStringFromSize([PanelNow() frame].size), 100.0*FactorIn([PanelNow() contentView]),
				NSStringFromSize(theOldFrame.size), 100.0*theOldFactor);
			[PanelNow() setFrameOrigin:theOldFrame.origin];
			RunFor(0.1);
		}
	}
	[gController setDeepTilingPanelForm:1];
	[theTabs selectTabViewItemAtIndex:0];
	RunFor(0.3);
}

static void TestDragToOtherScreen(void)
{
	//	The Mac's own pointer drags the panel there by its title bar.  The panel keeps its size as long as the button is down.
	//	(The Mac doesn't let this program drag the pointer.  On GitHub's computers the tool trackpad.m may, which the script
	//	has started.  It waits for a file with four numbers, and answers with another.)
	NSString		*theFolder	= [gFolder stringByAppendingPathComponent:@"fingers"],
					*theAnswer	= [theFolder stringByAppendingPathComponent:@"mouse.done"];
	const CGFloat	theTop		= NSMaxY([[[NSScreen screens] objectAtIndex:0] frame]);
	const NSRect	theOldFrame	= [PanelNow() frame];
	const NSPoint	theStart	= NSMakePoint(NSMidX(theOldFrame), NSMaxY(theOldFrame) - 10.0);
	NSPoint			theEnd;
	__block bool	theDownFlag		= false,
					theOtherFlag	= false,
					theChangedFlag	= false;
	int				theStatus		= -1;

	gWhere	= @"the panel, dragged to the second screen";
	gScreen	= 1;
	theEnd	= NSMakePoint(NSMinX(ScreenRoom()) + NSWidth(theOldFrame)/2.0 + 200.0, NSMaxY(ScreenRoom()) - 30.0);
					//	(On macOS 27 a window stays behind by the first of the pointer's twelve steps, here some 140 points.
					//	The Mac leaves a window where the user lets go of it, be it across the edge of two screens.)
	[[NSFileManager defaultManager] removeItemAtPath:theAnswer error:NULL];
	[[NSString stringWithFormat:@"%.2f %.2f %.2f %.2f\n", theStart.x, theTop - theStart.y, theEnd.x, theTop - theEnd.y]
		writeToFile:[theFolder stringByAppendingPathComponent:@"mouse.drag"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
	if (WaitUntil(20.0, ^bool(void)
		{
			if ([NSEvent pressedMouseButtons] != 0)
			{
				theDownFlag		= true;
				theOtherFlag	= theOtherFlag || IsOnTestScreen(PanelNow());
				theChangedFlag	= theChangedFlag || ! NSEqualSizes([PanelNow() frame].size, theOldFrame.size);
			}
			return [[NSFileManager defaultManager] fileExistsAtPath:theAnswer];
		}))
	{
		theStatus = [[NSString stringWithContentsOfFile:theAnswer encoding:NSUTF8StringEncoding error:NULL] intValue];
	}
	CHECK(theStatus == 0 || theStatus == 3, @"the tool that drags the pointer answers (%d)", theStatus);
	fprintf(stderr, "explanations:  note:  the panel dragged with the pointer:  status %d, the button was seen down:  %s, the panel on the other screen meanwhile:  %s, then at %s\n", theStatus,
		(theDownFlag ? "yes" : "no"), (theOtherFlag ? "yes" : "no"), [NSStringFromRect([PanelNow() frame]) UTF8String]);
	if (theStatus == 0)
	{
		CHECK( ! theChangedFlag, @"it keeps its size in the user's hand");
		CHECK(WaitUntil(3.0, ^bool(void) { return IsOnTestScreen(PanelNow()); }), @"it's on the second screen");
		RunFor(0.6);
		CHECK(fabs(FactorIn([PanelNow() contentView]) - [gController panelFactor]) < 1.0e-6, @"it shows at %g percent, and %g would have room", 100.0*FactorIn([PanelNow() contentView]),
			100.0*[gController panelFactor]);
		CheckPanelPlace(@"there");
		CheckLayoutOf([PanelNow() contentView], @"");
	}
	PutOnScreen(PanelNow(), 0);
	[PanelNow() setFrameOrigin:theOldFrame.origin];
	RunFor(0.1);
}

static const struct { const char *itsAction, *itsName, *itsPicture; }	gWindowsToMove[]	=
{
	{"commandDeepField:",			"the Deep Field window",	"deep-field"},
	{"commandDeepFieldDownloads:",	"the Downloads window",		"downloads"},
	{"commandSavedViews:",			"Saved Views",				"saved-views"},
	{"commandMaps:",				"the Maps window",			"maps"},
	{"commandSettings:",			"the Settings window",		"settings"},
	{"commandCheatSheet:",			"the cheat sheet",			"cheat-sheet"},
	{"commandHelp:",				"How to Fly",				"how-to-fly"},
	{"commandAboutDeepTiling:",		"the About window",			"about"},
	{"commandWriteNote:",			"Write a Note",				"note"},
	{"commandMyNotes:",				"My Notes",					"my-notes"}
};
enum { NUM_WINDOWS_TO_MOVE = sizeof(gWindowsToMove) / sizeof(gWindowsToMove[0]) };

static NSWindow *OpenWindowToMove(size_t aWindow)	//	with its command in the menu, or nil
{
	return WindowOpenedBy(ItemWithAction([NSApp mainMenu], sel_registerName(gWindowsToMove[aWindow].itsAction), -1));
}

static void TestTwoScreens(void)
{
	//	The first screen is large and has fine pixels.  The second has neither, like an older display beside a new Mac.
	const NSRect	theOldFrame	= [MainWindow() frame];
	NSWindow		*theWindow;
	NSUInteger		s;
	size_t			w;

	gWhere = @"two screens";
	CHECK([[NSScreen screens] count] == 2, @"there are %lu screens", (unsigned long) [[NSScreen screens] count]);
	if ([[NSScreen screens] count] != 2)
		return;
	gScreen = 1;
	fprintf(stderr, "explanations:  note:  the second screen has %g pixels to a point and room for %s\n", [TestScreen() backingScaleFactor], [NSStringFromRect(ScreenRoom()) UTF8String]);
	CHECK([TestScreen() backingScaleFactor] < 1.5 && NSHeight(ScreenRoom()) < 800.0, @"the second one is smaller, with coarser pixels");

	//	the main window, whose view draws in the new screen's pixels and goes on
	HidePanels(true);
	for (s = 1; s <= 2; s++)
	{
		gWhere = (s == 1 ? @"the main window, on the second screen" : @"the main window, back on the first screen");
		PutOnScreen(MainWindow(), 2 - s);
		CheckMainView();
		CheckWaits();
		if (s == 1)
			WritePicture(@"look-second-screen-main-window.jpg", MainWindow());
	}
	[MainWindow() setFrame:theOldFrame display:YES];
	HidePanels(false);

	TestPanelOnBothScreens();
	TestDragToOtherScreen();

	HidePanels(true);
	for (w = 0; w < NUM_WINDOWS_TO_MOVE; w++)
	{
		gWhere		= @(gWindowsToMove[w].itsName);
		theWindow	= OpenWindowToMove(w);
		CHECK(theWindow != nil, @"it opens");
		if (theWindow == nil)
			continue;
		if (strcmp(gWindowsToMove[w].itsPicture, "deep-field") == 0)
			ShowField(@"HUDF_2004");
		if (strcmp(gWindowsToMove[w].itsPicture, "how-to-fly") == 0)
			RunFor(1.0);	//	(its page loads)
		FitOnScreen(theWindow);
		TestOnBothScreens(theWindow, (strcmp(gWindowsToMove[w].itsPicture, "settings") == 0 ? [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsTabView"] : nil),
			gWhere, @(gWindowsToMove[w].itsPicture));
		[theWindow close];
		RunFor(0.3);
	}
	HidePanels(false);
	gScreen = 0;
}

static void TestScreenGoes(void)
{
	//	All the windows are open on the first screen, which has the menu bar, as it's unplugged.  The script takes it away
	//	once a file asks for that.  Then the Mac moves the windows to the one that's left.
	NSWindow		*theWindow;
	NSButton		*theButton;
	unsigned int	theNumWindows	= 0;
	size_t			w;
	NSRect			theBar;

	gWhere	= @"a screen goes away";
	gScreen	= 0;
	if ([[NSScreen screens] count] != 2)
		return;
	for (w = 0; w < NUM_WINDOWS_TO_MOVE; w++)
		CHECK(OpenWindowToMove(w) != nil, @"%s opens", gWindowsToMove[w].itsName);
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.5);
	WritePicture(@"look-before-the-screen-goes.jpg", nil);
	[@"" writeToFile:[gFolder stringByAppendingPathComponent:@"screen.away"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
	CHECK(WaitUntil(30.0, ^bool(void) { return [[NSScreen screens] count] == 1; }), @"it's gone");
	RunFor(3.0);	//	(the Mac moves the windows)
	CHECK([[NSScreen screens] count] == 1 && [TestScreen() backingScaleFactor] < 1.5, @"the smaller one is left");
	WritePicture(@"look-after-the-screen-went.jpg", nil);

	gWhere = @"the main window, once its screen is gone";
	CHECK(IsOnTestScreen(MainWindow()), @"it's on the other one (%@)", NSStringFromRect([MainWindow() frame]));
	CheckMainView();
	for (NSWindow *theOther in [NSArray arrayWithArray:[NSApp windows]])
	{
		if ( ! [theOther isVisible] || [theOther ignoresMouseEvents] || [theOther level] >= NSMainMenuWindowLevel )
			continue;
		theNumWindows++;
		gWhere	= [NSString stringWithFormat:@"“%@”, once its screen is gone", [theOther title]];
		theBar	= [theOther frame];
		theBar	= NSMakeRect(NSMinX(theBar), NSMaxY(theBar) - 20.0, NSWidth(theBar), 20.0);
		fprintf(stderr, "explanations:  note:  %s:  %g percent, %s\n", [gWhere UTF8String], 100.0 * FactorIn([theOther contentView]), [NSStringFromRect([theOther frame]) UTF8String]);
		CHECK(NSWidth(NSIntersectionRect(theBar, ScreenRoom())) > 100.0 && NSHeight(NSIntersectionRect(theBar, ScreenRoom())) > 19.0, @"its title bar is in reach (%@ of %@)",
			NSStringFromRect([theOther frame]), NSStringFromRect(ScreenRoom()));
		if (theOther == PanelNow())
		{
			CheckPanelPlace(@"there");
			CheckLayoutOf([theOther contentView], @"");
			CHECK(fabs(FactorIn([theOther contentView]) - [gController panelFactor]) < 1.0e-6, @"it shows at %g percent, and %g would have room", 100.0*FactorIn([theOther contentView]),
				100.0*[gController panelFactor]);
		}
		else
		if (HasRoundLook([theOther contentView]))
		{
			CheckFactorOf(theOther);
			CheckLayoutOf([theOther contentView], @"");
		}
	}
	CHECK(theNumWindows >= NUM_WINDOWS_TO_MOVE, @"%u windows are in sight", theNumWindows);

	//	They still do what they did.
	gWhere = @"the panel, once its screen is gone";
	for (NSWindow *theOther in [NSArray arrayWithArray:[NSApp windows]])
		if ([theOther isVisible] && theOther != MainWindow() && theOther != PanelNow() && ! [theOther ignoresMouseEvents] && [theOther level] < NSMainMenuWindowLevel)
			[theOther close];
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.3);
	theButton = PlainButtonAt(PanelNow(), 0);
	if (theButton != nil)
		(void) RestOn(theButton);
	for (w = 0; w < NUM_WINDOWS_TO_MOVE; w++)
	{
		gWhere		= [NSString stringWithFormat:@"%s, opened again after that", gWindowsToMove[w].itsName];
		theWindow	= OpenWindowToMove(w);
		CHECK(theWindow != nil, @"it opens");
		if (theWindow == nil)
			continue;
		CheckOnScreen(theWindow);
		if (HasRoundLook([theWindow contentView]))
		{
			CheckFactorOf(theWindow);
			CheckLayoutOf([theWindow contentView], @"");
		}
		[theWindow close];
		RunFor(0.3);
	}
}


static void TestLeavePlaces(void)
{
	//	The windows' places are saved as if all of them were on a screen to the right of this one.  At the next launch it's gone.
	NSUserDefaults		*theDefaults	= [NSUserDefaults standardUserDefaults];
	const CGFloat		theRight		= NSMaxX([TestScreen() frame]);
	NSArray<NSString *>	*theNumbers;
	unsigned int		theNumPlaces	= 0;

	gWhere = @"the saved places";
	for (NSString *theKey in [[theDefaults persistentDomainForName:[[NSBundle mainBundle] bundleIdentifier]] allKeys])
	{
		if ( ! [theKey hasPrefix:@"NSWindow Frame "] )
			continue;
		theNumbers = [[theDefaults stringForKey:theKey] componentsSeparatedByString:@" "];	//	the window's place and its screen's
		if ([theNumbers count] < 8)
			continue;
		fprintf(stderr, "explanations:  note:  %s was saved as %s\n", [theKey UTF8String], [[theDefaults stringForKey:theKey] UTF8String]);
		[theDefaults setObject:[NSString stringWithFormat:@"%g 250 %@ %@ %g 0 1920 1055 ", theRight + 700.0, [theNumbers objectAtIndex:2], [theNumbers objectAtIndex:3], theRight] forKey:theKey];
		theNumPlaces++;
	}
	CHECK(theNumPlaces >= 7, @"%u windows have a saved place", theNumPlaces);
}

static void TestPlacesOfGoneScreen(void)
{
	NSWindow	*theWindow;
	size_t		w;

	gWhere = @"the next start, without that screen";
	if ( ! [NSApp isActive] )
		[NSApp activateIgnoringOtherApps:YES];
	CHECK(WaitUntil(8.0, ^bool(void) { return [NSApp isActive]; }), @"the program is in front");
	RunFor(1.0);
	WritePicture(@"look-next-start.jpg", nil);
	for (NSWindow *theOther in [NSArray arrayWithArray:[NSApp windows]])
	{
		if ( ! [theOther isVisible] || [theOther ignoresMouseEvents] || [theOther level] >= NSMainMenuWindowLevel )
			continue;
		fprintf(stderr, "explanations:  note:  “%s” comes up at %s\n", [[theOther title] UTF8String], [NSStringFromRect([theOther frame]) UTF8String]);
		CheckOnScreen(theOther);
		if (theOther != MainWindow() && theOther != PanelNow())
			[theOther close];
	}
	CHECK([MainWindow() isVisible] && [PanelNow() isVisible], @"the main window and the panel show");
	for (w = 0; w < NUM_WINDOWS_TO_MOVE; w++)
	{
		gWhere		= [NSString stringWithFormat:@"%s, at the next start without that screen", gWindowsToMove[w].itsName];
		theWindow	= OpenWindowToMove(w);
		CHECK(theWindow != nil, @"it opens");
		if (theWindow == nil)
			continue;
		fprintf(stderr, "explanations:  note:  %s opens at %s\n", gWindowsToMove[w].itsName, [NSStringFromRect([theWindow frame]) UTF8String]);
		CheckOnScreen(theWindow);
		if (HasRoundLook([theWindow contentView]))
		{
			CheckFactorOf(theWindow);
			CheckLayoutOf([theWindow contentView], @"");
		}
		[theWindow close];
		RunFor(0.3);
	}
}


#pragma mark -
#pragma mark the sizes and the looks (version 6.3.18)

static void TestPanelLooks(void)
{
	//	On a larger screen each form and tab of the panel has room in the size that the program starts with.  A picture of each,
	//	in dark and in light, is for a person to look at.
	NSTabView	*theTabs	= [gController valueForKey:@"itsTabView"];
	NSInteger	i;
	NSString	*theLabel;

	gWhere = @"the panel's looks";
	[gController setDeepTilingPanelForm:0];
	RunFor(0.3);
	CHECK(fabs(FactorIn([PanelNow() contentView]) - ChosenLookFactor()) < 1.0e-6, @"the Simple form shows at %g percent, not at %g", 100.0*FactorIn([PanelNow() contentView]), 100.0*ChosenLookFactor());
	CheckPanelPlace(@"in the Simple form");
	WriteLooks(PanelNow(), @"panel-simple");
	[gController setDeepTilingPanelForm:1];
	for (i = 0; i < [theTabs numberOfTabViewItems]; i++)
	{
		[theTabs selectTabViewItemAtIndex:i];
		RunFor(0.3);
		theLabel = [[theTabs selectedTabViewItem] label];
		CHECK(fabs(FactorIn([PanelNow() contentView]) - ChosenLookFactor()) < 1.0e-6, @"the tab %@ shows at %g percent, not at %g", theLabel, 100.0*FactorIn([PanelNow() contentView]), 100.0*ChosenLookFactor());
		CheckPanelPlace([@"with the tab " stringByAppendingString:theLabel]);
		WriteLooks(PanelNow(), [@"panel-" stringByAppendingString:[theLabel lowercaseString]]);
	}
	[gController setDeepTilingPanelForm:2];
	RunFor(0.3);
	CheckPanelPlace(@"with all tabs at once");
	WriteLooks(PanelNow(), @"panel-all-tabs");
	[gController setDeepTilingPanelForm:1];
	[theTabs selectTabViewItemAtIndex:0];
	RunFor(0.3);
}

static NSBitmapImageRep *OwnPictureOf(WKWebView *aPage)	//	as WebKit draws it for us, whatever the screen shows, or nil
{
	WKSnapshotConfiguration	*theWish		= [[WKSnapshotConfiguration alloc] init];
	__block NSImage			*thePicture		= nil;
	__block bool			theDoneFlag		= false;

	[theWish setSnapshotWidth:@(2.0 * NSWidth([aPage bounds]))];
	[aPage takeSnapshotWithConfiguration:theWish completionHandler:^(NSImage *anImage, NSError *anError)
	{
		(void) anError;
		thePicture	= anImage;
		theDoneFlag	= true;
	}];
	(void) WaitUntil(15.0, ^bool(void) { return theDoneFlag; });
	return (thePicture != nil ? [NSBitmapImageRep imageRepWithData:[thePicture TIFFRepresentation]] : nil);
}

static void WritePageLooks(WKWebView *aPage, NSString *aName)	//	a page, which WritePicture() leaves empty
{
	const ColorsChoice		theOldChoice	= ColorsChoiceSetting();
	NSBitmapImageRep		*thePixels;
	NSString				*theFile;
	double					theInk;
	CGFloat					theBrightness;
	int						i;

	CHECK(WaitUntil(10.0, ^bool(void) { return PageShows(aPage); }), @"the page %@ shows once it has loaded", aName);
	for (i = 0; i < 2; i++)
	{
		SetColorsChoice(i == 0 ? ColorsDark : ColorsLight);
		RunFor(0.5);
		CheckPageOnScreen(aPage, [NSString stringWithFormat:@"%@-%s", aName, (i == 0 ? "dark" : "light")]);
		thePixels	= OwnPictureOf(aPage);
		CHECK(thePixels != nil, @"a picture of the page %@ is made", aName);
		theFile		= [NSString stringWithFormat:@"look-%@-%s.jpg", aName, (i == 0 ? "dark" : "light")];
		CHECK([[thePixels representationUsingType:NSBitmapImageFileTypeJPEG properties:@{NSImageCompressionFactor: @0.75}]
					writeToFile:[gFolder stringByAppendingPathComponent:theFile] atomically:YES], @"and written");
		theInk = InkIn([NSBitmapImageRep imageRepWithData:[NSData dataWithContentsOfFile:[gFolder stringByAppendingPathComponent:theFile]]], theFile);
		CHECK(theInk >= PAGE_INK, @"the page %@ has its text in %s colors (%.1f percent of its own picture)", aName, (i == 0 ? "dark" : "light"), 100.0*theInk);
		theBrightness = [[[thePixels colorAtX:3 y:3] colorUsingColorSpace:[NSColorSpace sRGBColorSpace]] brightnessComponent];
		CHECK(i == 0 ? theBrightness > 0.0 && theBrightness < 0.25 : theBrightness > 0.93, @"its ground is %s, as its window is (%g)", (i == 0 ? "dark" : "light"), theBrightness);
	}
	SetColorsChoice(theOldChoice);
}

static void TestHelpSizes(void)
{
	//	The help window's page shows in the size that was chosen, and the window is as wide as that makes it.
	NSMenuItem		*theItem	= ItemWithAction([NSApp mainMenu], @selector(commandHelp:), -1);
	NSWindow		*theWindow;
	WKWebView		*thePage;
	CGFloat			theZoom,
					theWidth	= 0.0;
	unsigned int	s,
					i;
	bool			theKnownFlag;

	gWhere		= @"How to Fly";
	theWindow	= WindowOpenedBy(theItem);
	CHECK(theWindow != nil, @"it opens");
	thePage = PageIn([theWindow contentView]);
	CHECK(thePage != nil, @"it has a page");
	if (thePage == nil)
		return;
	CheckOnScreen(theWindow);
	RunFor(1.0);	//	(the page loads)
	for (s = 0; s < NUM_LOOK_SIZES; s++)
	{
		gWhere = [NSString stringWithFormat:@"How to Fly, %s", gLookSizes[gOrderOfSizes[s]].itsName];
		ChooseLookFactor(gLookSizes[gOrderOfSizes[s]].itsFactor);
		RunFor(0.3);
		theZoom			= [thePage pageZoom];
		theKnownFlag	= false;
		for (i = 0; i < NUM_LOOK_SIZES; i++)
			if (fabs(theZoom - gLookSizes[i].itsFactor) < 1.0e-6)
				theKnownFlag = true;
		CHECK(theKnownFlag && theZoom <= ChosenLookFactor() + 1.0e-6, @"its page shows at one of the sizes up to the chosen one (%g of %g percent)", 100.0 * theZoom, 100.0 * ChosenLookFactor());
		if (s == 0)
			theWidth = NSWidth([thePage bounds]) / theZoom;
		CHECK(fabs(NSWidth([thePage bounds]) / theZoom - theWidth) < 1.0, @"its lines break at the same words in every size (%g and %g points)", NSWidth([thePage bounds]) / theZoom, theWidth);
		CHECK(NSContainsRect(NSInsetRect(ScreenRoom(), -0.5, -0.5), [theWindow frame]), @"it's wholly on the screen (%@ of %@)", NSStringFromRect([theWindow frame]),
			NSStringFromRect(ScreenRoom()));
	}
	WritePageLooks(thePage, @"how-to-fly");
	[theWindow close];
	RunFor(0.3);
}

static void TestPopoverSizes(void)
{
	//	The Fill popover beside the panel, which is made anew each time
	NSTabView		*theTabs		= [gController valueForKey:@"itsTabView"];
	NSButton		*theButton		= nil;
	NSPopover		*thePopover;
	unsigned int	s;

	gWhere = @"the Fill popover";
	[gController setDeepTilingPanelForm:1];
	[theTabs selectTabViewItemAtIndex:3];
	RunFor(0.3);
	for (NSView *theControl in ControlsIn([[theTabs selectedTabViewItem] view]))
		if ([theControl isKindOfClass:[NSButton class]] && [[(NSButton *) theControl title] hasPrefix:@"Fill…"])
			theButton = (NSButton *) theControl;
	CHECK(theButton != nil, @"the Objects tab has the button Fill…");
	for (s = 0; s < NUM_LOOK_SIZES && theButton != nil; s++)
	{
		gWhere = [NSString stringWithFormat:@"the Fill popover, %s", gLookSizes[gOrderOfSizes[s]].itsName];
		ChooseLookFactor(gLookSizes[gOrderOfSizes[s]].itsFactor);
		RunFor(0.3);
		ScrollIntoSight(theButton);
		[gController showFillPopoverForSlot:ObjectSlotSeveral relativeToView:theButton];	//	(the row with the most to set)
		RunFor(0.7);	//	(its animation)
		thePopover = [gController valueForKey:@"itsFillPopover"];
		CHECK([thePopover isShown], @"it opens");
		if ( ! [thePopover isShown] )
			continue;
		CHECK(HasRoundLook([[thePopover contentViewController] view]), @"it has the plain round look");
		CheckLayoutOf([[thePopover contentViewController] view], @"");
		if (s == NUM_LOOK_SIZES - 1)
			WriteLooks([[[thePopover contentViewController] view] window], @"fill-popover");
		[thePopover close];
		RunFor(0.3);
	}
	[theTabs selectTabViewItemAtIndex:0];
	RunFor(0.2);
}

static void TestSizes(void)
{
	//	Every window takes each size of the buttons and letters that the Preferences page offers, while it's open, and opens
	//	in the largest.  A picture of each in the usual size, in dark and in light, is for a person to look at.
	const struct { SEL itsAction; const char *itsName, *itsPicture; }	theWindows[]	=
	{
		{@selector(commandDeepField:),			"the Deep Field window",	"deep-field"},
		{@selector(commandDeepFieldDownloads:),	"the Downloads window",		"downloads"},
		{@selector(commandSavedViews:),			"Saved Views",				"saved-views"},
		{@selector(commandMaps:),				"the Maps window",			"maps"},
		{@selector(commandSettings:),			"the Settings window",		"settings"},
		{@selector(commandCheatSheet:),			"the cheat sheet",			"cheat-sheet"},
		{@selector(commandAboutDeepTiling:),	"the About window",			"about"},
		{@selector(commandWriteNote:),			"Write a Note",				"note"},
		{@selector(commandMyNotes:),			"My Notes",					"my-notes"}
	};
	const CGFloat	theUsual	= ChosenLookFactor();
	NSMenuItem		*theItem;
	NSWindow		*theWindow;
	NSTabView		*theTabs;
	NSString		*theName,
					*thePicture,
					*theMissing;
	NSButton		*theButton;
	size_t			w;
	NSInteger		i;

	HidePanels(true);
	for (w = 0; w < sizeof(theWindows) / sizeof(theWindows[0]); w++)
	{
		theName		= @(theWindows[w].itsName);
		thePicture	= @(theWindows[w].itsPicture);
		gWhere		= theName;
		theItem		= ItemWithAction([NSApp mainMenu], theWindows[w].itsAction, -1);
		theWindow	= WindowOpenedBy(theItem);
		CHECK(theWindow != nil, @"it opens");
		if (theWindow == nil)
			continue;
		theTabs = (theWindows[w].itsAction == @selector(commandSettings:) ? [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsTabView"] : nil);
		if (theWindows[w].itsAction == @selector(commandDeepField:))
			ShowField(@"HUDF_2004");
		if (theWindows[w].itsAction == @selector(commandWriteNote:))
			WriteNote(@"Some words, so that every button can be pressed");
		FitOnScreen(theWindow);
		CheckSizesOf(theWindow, theName, theTabs);
		for (i = 0; i < [theTabs numberOfTabViewItems]; i++)
		{
			[theTabs selectTabViewItemAtIndex:i];
			RunFor(0.2);
			WriteLooks(theWindow, [NSString stringWithFormat:@"%@-%@", thePicture, [[theTabs selectedTabViewItem] identifier]]);
		}
		if (theTabs == nil)
			WriteLooks(theWindow, thePicture);
		else
			[theTabs selectTabViewItemAtIndex:0];
		if (PageIn([theWindow contentView]) != nil)
			WritePageLooks(PageIn([theWindow contentView]), [thePicture stringByAppendingString:@"-page"]);
		if (theWindows[w].itsAction == @selector(commandDeepField:))
		{
			theMissing = MissingField(false);
			if (theMissing != nil)
			{
				[Field() chooseFieldWithKey:theMissing];
				RunFor(0.6);
				CheckSizesOf(theWindow, @"the card of a missing field", nil);
				WriteLooks(theWindow, @"deep-field-card");
			}
			ShowField(@"HUDF_2004");
		}
		if (theWindows[w].itsAction == @selector(commandWriteNote:))	//	(no words are kept for the next note)
		{
			[NoteWords() insertText:@"" replacementRange:NSMakeRange(0, [[NoteWords() string] length])];
			RunFor(0.2);
			CHECK([[NoteWords() string] length] == 0, @"its words are taken out again");
		}
		[theWindow close];
		RunFor(0.3);

		gWhere = [NSString stringWithFormat:@"%@, opened again in the size %s", theName, gLookSizes[gOrderOfSizes[0]].itsName];
		ChooseLookFactor(gLookSizes[gOrderOfSizes[0]].itsFactor);
		RunFor(0.2);
		theWindow = WindowOpenedBy(theItem);
		CHECK(theWindow != nil, @"it opens");
		if (theWindow != nil)
		{
			CheckFactorOf(theWindow);
			CheckLayoutOf([theWindow contentView], @"");
			[theWindow close];
		}
		ChooseLookFactor(theUsual);
		RunFor(0.3);
	}

	//	The list of spaces is a sheet of the main window.
	gWhere			= @"the list of spaces";
	gSheetExpected	= true;
	FitOnScreen(MainWindow());
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	ChooseCommand(@selector(commandChooseSpace:));
	CHECK(WaitUntil(5.0, ^bool(void) { return [MainWindow() attachedSheet] != nil; }), @"it comes");
	RunFor(0.8);
	theWindow = [MainWindow() attachedSheet];
	if (theWindow != nil)
	{
		CHECK(HasRoundLook([theWindow contentView]), @"it has the plain round look");
		CheckSizesOf(theWindow, @"the list of spaces", nil);
		WriteLooks(theWindow, @"spaces");
		theButton = ButtonTitled([theWindow contentView], GetLocalizedTextAsNSString(u"Cancel"));
		CHECK(theButton != nil, @"it has the button Cancel");
		if (theButton != nil)
			Press(theButton);
		CHECK(WaitUntil(5.0, ^bool(void) { return [MainWindow() attachedSheet] == nil; }), @"Cancel closes it");
	}
	gSheetExpected = false;

	TestHelpSizes();
	HidePanels(false);
	TestPopoverSizes();
	ChooseLookFactor(theUsual);
	RunFor(0.3);
}

static void TestSyntheticField(void)
{
	//	From a flat space:  the question, both of its answers, and then back.  The same for Side by Side.
	NSTabView		*theTabs	= [gController valueForKey:@"itsTabView"];
	NSButton		*theBox,
					*theButton;
	NSDictionary	*theBefore;
	NSArray			*theDifferences;
	unsigned int	i;

	gWhere = @"the synthetic field, from a flat space";
	[theTabs selectTabViewItemAtIndex:0];
	RunFor(0.2);
	Press(ButtonTitled([[theTabs selectedTabViewItem] view], @"3-Torus"));
	CHECK([[MainWindow() title] isEqualToString:@"3-Torus"], @"3-Torus opens (%@)", [MainWindow() title]);
	[theTabs selectTabViewItemAtIndex:[theTabs numberOfTabViewItems] - 1];
	RunFor(0.3);
	theBox = ButtonTitled([[theTabs selectedTabViewItem] view], @"Show a synthetic deep field in place of the tiling");
	CHECK(theBox != nil, @"the Synthetic tab has the box that shows the field");
	theBefore = Snapshot();
	(void) Answer(@"Cancel", @"the synthetic field's question", true, nil, ^{ Press(theBox); });
	theDifferences = Differences(theBefore, Snapshot());
	CHECK([theDifferences count] == 0, @"Cancel leaves everything as it was (%@)", FirstOf(theDifferences));
	(void) Answer(@"Open Hyperbolic First", @"the synthetic field's question", false, nil, ^{ Press(theBox); });
	CHECK([gController syntheticFieldShows] && [[MainWindow() title] isEqualToString:@"Hyperbolic First"], @"the field shows in Hyperbolic First (%@)", [MainWindow() title]);
	CHECK([theBox state] == NSControlStateValueOn, @"its box is on");
	Press(theBox);
	theDifferences = Differences(theBefore, Snapshot());
	CHECK( ! [gController syntheticFieldShows] && [theDifferences count] == 0, @"turned off, it brings 3-Torus back as it was (%@)", FirstOf(theDifferences));

	gWhere = @"Side by Side, from a flat space";
	for (i = 0; i < 2; i++)
	{
		theButton = ButtonTitled([[theTabs selectedTabViewItem] view], @"Side by Side");
		CHECK(theButton != nil, @"the tab has the button");
		if (theButton == nil)
			break;
		(void) Answer(@"Open Hyperbolic First", @"the synthetic field's question", false, nil, ^{ Press(theButton); });
		CHECK([gController sideBySideShows] && [[Field() window] isVisible] && ! [PanelNow() isVisible], @"it shows both fields, and the panel hides");
		RunFor(0.5);
		if (i == 0)
		{
			WritePicture(@"explanation-side-by-side.jpg", nil);
			CheckAllInReach([[Field() window] contentView]);	//	(on a small screen it's narrower than its rows of controls)
		}
		theButton = ButtonTitled([[Field() window] contentView], @"End Side by Side");
		CHECK(theButton != nil && [theButton state] == NSControlStateValueOn, @"the Deep Field window's button ends it, and is colored");
		if (theButton != nil && i == 0)
			Press(theButton);
		else
			ChooseCommand(@selector(commandBesideRealField:));
		RunFor(0.5);
		theDifferences = Differences(theBefore, Snapshot());
		CHECK( ! [gController sideBySideShows] && [theDifferences count] == 0, @"ended %s, it brings 3-Torus and every window back (%@)",
			(i == 0 ? "with that button" : "in the Window menu"), FirstOf(theDifferences));
		if ( ! [PanelNow() isVisible] )
			ChooseCommand(@selector(commandDeepTilingPanel:));
	}
	gWhere = @"the synthetic field, from a flat space";
	[theTabs selectTabViewItemAtIndex:0];
	RunFor(0.2);
	Press(ButtonTitled([[theTabs selectedTabViewItem] view], @"Hyperbolic First"));
	RunFor(0.5);
}

static void TestOtherInFront(NSWindow *aWindow)
{
	//	The Deep Tiling panel and the maps step aside for the Deep Field window, and are back once it has gone:  when another of
	//	the program's windows was in front before it came (the Mac brings the main window forward then), and when one is in front
	//	of it as it closes with its red button (that one stays in front, and keeps the keyboard;  mended in version 6.3.18).
	gWhere = @"the menus' on/off items";
	CHECK([aWindow isVisible], @"a window is there to be in front");
	[aWindow makeKeyAndOrderFront:nil];
	RunFor(0.2);
	CHECK([aWindow isKeyWindow] && [PanelNow() isVisible] && [[Maps() window] isVisible], @"“%@” is in front, and the panel and the maps show", [aWindow title]);
	ChooseTwice(@selector(commandDeepField:), -1, [NSString stringWithFormat:@"commandDeepField:, with “%@” in front before", [aWindow title]]);
	fprintf(stderr, "explanations:  note:  once the Deep Field window has closed, “%s” is in front, where “%s” was before\n", [[[NSApp keyWindow] title] UTF8String],
		[[aWindow title] UTF8String]);

	gWhere = [NSString stringWithFormat:@"the Deep Field window behind “%@”", [aWindow title]];
	ChooseCommand(@selector(commandDeepField:));
	CHECK([[Field() window] isKeyWindow] && ! [PanelNow() isVisible] && ! [[Maps() window] isVisible], @"the panel and the maps step aside for it");
	[aWindow makeKeyAndOrderFront:nil];
	RunFor(0.2);
	CHECK([aWindow isKeyWindow] && ! [PanelNow() isVisible] && ! [[Maps() window] isVisible], @"and stay so while another window is in front of it");
	[[Field() window] performClose:nil];
	WaitUntil(1.0, ^{ return (bool) ([PanelNow() isVisible] && [[Maps() window] isVisible]); });
	CHECK( ! [[Field() window] isVisible] && [PanelNow() isVisible] && [[Maps() window] isVisible], @"closed with its red button, it's gone (%s), and the panel (%s) and the maps (%s) are back",
		([[Field() window] isVisible] ? "no" : "yes"), ([PanelNow() isVisible] ? "yes" : "no"), ([[Maps() window] isVisible] ? "yes" : "no"));
	CHECK([aWindow isKeyWindow], @"and the keyboard stays with the window in front (“%@”)", [[NSApp keyWindow] title]);
}

static void TestMenus(void)
{
	const SEL			theActions[]	=
	{
		@selector(commandObserver:), @selector(commandColorCoding:), @selector(commandVertexFigures:), @selector(commandFog:), @selector(commandLegend:),
		@selector(commandWireframes:), @selector(commandDimming:), @selector(commandLightBackground:), @selector(commandFlatComparison:),
		@selector(commandSyntheticField:), @selector(commandBesideRealField:), @selector(commandMaps:), @selector(commandSavedViews:),
		@selector(commandDeepField:), @selector(commandDeepFieldDownloads:), @selector(commandCheatSheet:), @selector(commandSettings:),
		@selector(commandDeepTilingPanel:), @selector(commandHoverExplanations:), @selector(commandWriteNote:), @selector(commandMyNotes:)
	};
	NSMenu				*theMenu;
	NSMutableArray		*theHelpTags	= [NSMutableArray array];
	bool				thePanelFlag;
	size_t				i;

	for (NSMenuItem *theItem in [[NSApp mainMenu] itemArray])
		if ([theItem submenu] != nil)
			WalkMenu([theItem submenu], ([[theItem title] length] > 0 ? [theItem title] : @"of the program"));

	for (i = 0; i < sizeof(theActions) / sizeof(theActions[0]); i++)
	{
		[MainWindow() makeKeyAndOrderFront:nil];
		RunFor(0.2);
		ChooseTwice(theActions[i], -1, NSStringFromSelector(theActions[i]));
	}

	//	The Help menu's pages
	theMenu = [[[NSApp mainMenu] itemAtIndex:[[NSApp mainMenu] numberOfItems] - 1] submenu];
	for (NSMenuItem *theItem in [theMenu itemArray])
		if ([theItem action] == @selector(commandHelp:))
			[theHelpTags addObject:@([theItem tag])];

	//	The Deep Field window again, with Saved Views and with How to Fly in front
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.2);
	thePanelFlag = [PanelNow() isVisible];
	if ( ! thePanelFlag )
		ChooseCommand(@selector(commandDeepTilingPanel:));
	ChooseCommand(@selector(commandMaps:));
	ChooseCommand(@selector(commandSavedViews:));
	TestOtherInFront([[CurvedSpacesSavedViews sharedViews] window]);
	ChooseCommand(@selector(commandSavedViews:));
	ChooseHowToFly();
	TestOtherInFront([(GeometryGamesAppDelegate *) [NSApp delegate] helpWindow]);
	ChooseHowToFly();
	ChooseCommand(@selector(commandMaps:));
	if ( ! thePanelFlag )
		ChooseCommand(@selector(commandDeepTilingPanel:));

	gWhere = @"the Help menu";
	CHECK([theHelpTags count] > 0, @"it has pages");
	for (NSNumber *theTag in theHelpTags)
	{
		[MainWindow() makeKeyAndOrderFront:nil];
		RunFor(0.2);
		ChooseTwice(@selector(commandHelp:), [theTag integerValue], [NSString stringWithFormat:@"the Help menu's page %@", theTag]);
	}
}

static bool IsOfThisProgram(NSView *aView)	//	as against the controls in macOS's own windows
{
	id	theTarget;

	if (OwnExplanation(aView) != nil)
		return true;
	theTarget = ([aView isKindOfClass:[NSControl class]] ? [(NSControl *) aView target] : nil);
	return theTarget != nil && [NSBundle bundleForClass:[theTarget class]] == [NSBundle mainBundle];
}

static void TestNothingLeftOut(void)
{
	//	Every control in every window that the program has made and kept, in sight or not
	NSMutableArray<NSView *>	*theControls;
	unsigned int				theNumControls	= 0,
								theNumLeft		= 0;

	gWhere = @"the whole program";
	for (NSWindow *theWindow in [NSApp windows])
	{
		if ([theWindow ignoresMouseEvents] || [gClosedSheets containsObject:theWindow])
			continue;
		theControls = [NSMutableArray array];
		AddControls([theWindow contentView], true, theControls);
		if ([theWindow styleMask] & NSWindowStyleMaskTitled)	//	(any other window throws an exception when asked)
			for (NSTitlebarAccessoryViewController *theAccessory in [theWindow titlebarAccessoryViewControllers])
				AddControls([theAccessory view], true, theControls);
		for (NSView *theControl in theControls)
		{
			if ( ! IsOfThisProgram(theControl) )
				continue;
			theNumControls++;
			if ([gVisited containsObject:theControl] || [gVisitedKinds containsObject:KindOf(theControl)])
				continue;
			theNumLeft++;
			fprintf(stderr, "explanations:  note:  the pointer wasn't on %s of “%s”%s\n", [NameOf(theControl) UTF8String], [[theWindow title] UTF8String],
				([theControl isHiddenOrHasHiddenAncestor] ? ", which is hidden" : ""));
		}
	}
	CHECK(theNumControls > 150 && theNumLeft == 0, @"the pointer has been on all of its %u controls (not on %u)", theNumControls, theNumLeft);
}


#pragma mark -
#pragma mark the Preferences page

static void OpenPreferences(void)
{
	NSWindow	*theWindow	= [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsPanel"];

	if ( ! [theWindow isVisible] )
		ChooseCommand(@selector(commandSettings:));
	theWindow = [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsPanel"];
	[(NSTabView *) [[CurvedSpacesSettingsWindowController sharedController] valueForKey:@"itsTabView"] selectTabViewItemAtIndex:0];
	[theWindow makeKeyAndOrderFront:nil];
	RunFor(0.3);
}

static void MakeChoice(CurvedSpacesPreference *aPreference, NSInteger aValue)	//	with its control, as a user does
{
	if ([[aPreference control] isKindOfClass:[NSPopUpButton class]])
		ChooseInList((NSPopUpButton *) [aPreference control], aValue);
	else
	if ([aPreference value] != aValue)
		Press((NSButton *) [aPreference control]);
}

static NSInteger ControlShows(CurvedSpacesPreference *aPreference)
{
	return ([[aPreference control] isKindOfClass:[NSPopUpButton class]] ? [(NSPopUpButton *) [aPreference control] indexOfSelectedItem] :
			([(NSButton *) [aPreference control] state] == NSControlStateValueOn ? 1 : 0));
}

static CurvedSpacesPreference *PreferenceTitled(NSString *aTitle)
{
	for (CurvedSpacesPreference *thePreference in [[CurvedSpacesPreferencesPage sharedPage] preferences])
		if ([[thePreference title] hasPrefix:aTitle])
			return thePreference;
	CHECK(false, @"the page has “%@”", aTitle);
	return nil;
}

static NSArray<NSNumber *> *OtherChoices(void)	//	for each preference, one that isn't the usual one
{
	NSMutableArray<NSNumber *>	*theChoices	= [NSMutableArray array];
	NSInteger					theValue;
	NSPopUpButton				*theList;

	for (CurvedSpacesPreference *thePreference in [[CurvedSpacesPreferencesPage sharedPage] preferences])
	{
		if ( ! [[thePreference control] isKindOfClass:[NSPopUpButton class]] )
			theValue = ([thePreference usualValue] != 0 ? 0 : 1);
		else
		{
			theList		= (NSPopUpButton *) [thePreference control];
			theValue	= [thePreference usualValue];
			for (NSInteger i = [theList numberOfItems] - 1; i >= 0 && theValue == [thePreference usualValue]; i--)
				if (i != [thePreference usualValue] && [[theList itemAtIndex:i] isEnabled] && ! [[theList itemAtIndex:i] isSeparatorItem])
					theValue = i;
			if (thePreference == PreferenceTitled(@"Light or dark windows"))
				theValue = (MacIsDark() ? ColorsLight : ColorsDark);	//	the one that the Mac itself doesn't have
		}
		[theChoices addObject:@(theValue)];
	}
	return theChoices;
}

static void TestPreferences(void)
{
	NSArray<CurvedSpacesPreference *>	*thePreferences;
	CurvedSpacesPreference				*theSwitch,
										*theDelay,
										*theSize,
										*theColors,
										*theButtons,
										*theForm;
	NSPopUpButton						*theList;
	NSArray<NSNumber *>					*theChoices;
	NSPoint								thePoint;
	double								theStart,
										theTime;
	NSInteger							theFirst,
										i;
	NSUInteger							p;
	NSString							*theCutOff;

	gWhere = @"the Preferences page";
	HidePanels(true);
	OpenPreferences();
	thePreferences = [[CurvedSpacesPreferencesPage sharedPage] preferences];
	CHECK([thePreferences count] == 10, @"it has ten choices (%lu)", (unsigned long) [thePreferences count]);

	//	Every choice that can be made is made, shows, and is saved.
	for (CurvedSpacesPreference *thePreference in thePreferences)
	{
		theFirst = [thePreference value];
		CHECK(ControlShows(thePreference) == theFirst, @"“%@” shows what is set (%ld, %ld)", [thePreference title], (long) ControlShows(thePreference), (long) theFirst);
		theList = ([[thePreference control] isKindOfClass:[NSPopUpButton class]] ? (NSPopUpButton *) [thePreference control] : nil);
		for (i = 0; i < (theList != nil ? [theList numberOfItems] : 2); i++)
		{
			if (theList != nil && ([[theList itemAtIndex:i] isSeparatorItem] || ! [[theList itemAtIndex:i] isEnabled]))
				continue;
			MakeChoice(thePreference, i);
			CHECK([thePreference value] == i && ControlShows(thePreference) == i, @"“%@”:  choice %ld is set and shows (%ld, %ld)", [thePreference title], (long) i,
				(long) [thePreference value], (long) ControlShows(thePreference));
			if (theList != nil)
			{
				theCutOff = TextCutOff(theList);
				CHECK(theCutOff == nil, @"“%@”:  there's no room for “%@”", [thePreference title], theCutOff);
			}
			if (theList != nil)
				for (NSInteger j = 0; j < [theList numberOfItems]; j++)
					CHECK(([[theList itemAtIndex:j] state] == NSControlStateValueOn) == (j == i), @"“%@”:  only the chosen item has the check mark (%ld, with %ld chosen)",
						[thePreference title], (long) j, (long) i);
		}
		MakeChoice(thePreference, theFirst);
	}

	//	What they do:  the switch and the key, which always agree
	theSwitch	= PreferenceTitled(@"Show explanations");
	theDelay	= PreferenceTitled(@"How soon");
	theSize		= PreferenceTitled(@"Size of their letters");
	theColors	= PreferenceTitled(@"Light or dark windows");
	theButtons	= PreferenceTitled(@"Size of buttons and letters");
	theForm		= PreferenceTitled(@"How much it shows");
	PutPointerAway();
	MakeChoice(theSwitch, 0);
	CHECK( ! [Explainer() isOn], @"the box turns the explanations off");
	if (FindPlaceOn([theDelay control], &thePoint))
	{
		PutPointer(thePoint);
		RunFor(0.8);
		CHECK([Explainer() shownExplanation] == nil, @"then none shows (“%@”)", [Explainer() shownExplanation]);
		PressBackslash();
		RunFor(0.3);
		CHECK([Explainer() isOn] && ControlShows(theSwitch) == 1, @"the key turns them on, and the box shows that");
		CHECK(ExplanationShows(thePoint), @"and the one under the pointer shows at once");
		PressBackslash();
		RunFor(0.3);
		CHECK( ! [Explainer() isOn] && ControlShows(theSwitch) == 0, @"and off, and the box shows that too");
		PressBackslash();
		RunFor(0.3);
	}
	CHECK([[theSwitch note]() rangeOfString:@"\\"].location != NSNotFound, @"the page names the key (“%@”)", [theSwitch note]());

	//	how soon
	for (i = 0; i < NUM_EXPLANATION_DELAYS; i++)
	{
		MakeChoice(theDelay, i);
		PutPointerAway();
		if ( ! FindPlaceOn([theSize control], &thePoint) )
			break;
		theStart = Now();
		PutPointer(thePoint);
		CHECK(WaitUntil(4.0, ^bool(void) { return [Explainer() shownExplanation] != nil; }), @"with the delay %g one shows", gExplanationDelays[i].itsValue);
		theTime = Now() - theStart;
		CHECK(theTime >= gExplanationDelays[i].itsValue - 0.03 && theTime <= gExplanationDelays[i].itsValue + 0.4, @"after %.3f seconds, where %g is chosen",
			theTime, gExplanationDelays[i].itsValue);
	}
	MakeChoice(theDelay, 0);

	//	light and dark
	MakeChoice(theColors, ColorsLight);
	CHECK([PlainAppearance() isEqualToString:NSAppearanceNameAqua], @"Light makes the windows light (%@)", PlainAppearance());
	if (FindPlaceOn([theColors control], &thePoint))
	{
		PutPointer(thePoint);
		(void) ExplanationShows(thePoint);
		WritePicture(@"explanation-preferences-light.jpg", [[theColors control] window]);
	}
	PutPointerAway();
	MakeChoice(theColors, ColorsDark);
	CHECK([PlainAppearance() isEqualToString:NSAppearanceNameDarkAqua], @"Dark makes them dark (%@)", PlainAppearance());
	if (FindPlaceOn([theColors control], &thePoint))
	{
		PutPointer(thePoint);
		(void) ExplanationShows(thePoint);
		WritePicture(@"explanation-preferences-dark.jpg", [[theColors control] window]);
	}
	PutPointerAway();
	MakeChoice(theColors, ColorsFollowMac);
	CHECK([NSApp appearance] == nil && LooksAsTheMac(), @"Follow This Mac leaves the choice to the Mac (%@)", PlainAppearance());

	//	the size of the buttons and letters, which the page itself takes at once
	for (i = 0; i < NUM_LOOK_SIZES; i++)
	{
		MakeChoice(theButtons, i);
		CHECK(fabs(ChosenLookFactor() - gLookSizes[i].itsFactor) < 1.0e-6, @"%s is %g percent (not %g)", gLookSizes[i].itsName, 100.0 * gLookSizes[i].itsFactor, 100.0 * ChosenLookFactor());
		CheckFactorOf([[theButtons control] window]);
		CheckLayoutOf([[[theButtons control] window] contentView], [NSString stringWithFormat:@"%s:  ", gLookSizes[i].itsName]);
	}
	MakeChoice(theButtons, [theButtons usualValue]);

	//	the panel's form, here and in the panel's own list
	for (i = 0; i < 3; i++)
	{
		MakeChoice(theForm, i);
		CHECK([gController deepTilingPanelForm] == i && ! [PanelNow() isVisible], @"the panel has the form %ld, and a hidden one stays hidden", (long) i);
	}
	[gController setDeepTilingPanelForm:0];
	RunFor(0.3);
	CHECK(ControlShows(theForm) == 0, @"a form chosen elsewhere shows here");

	//	Now every choice is another than the usual one, for the program's next launch.
	theChoices = OtherChoices();
	for (p = [thePreferences count]; p-- > 0; )	//	(the switch last)
		MakeChoice(thePreferences[p], [theChoices[p] integerValue]);
	for (p = 0; p < [thePreferences count]; p++)
		CHECK([thePreferences[p] value] == [theChoices[p] integerValue] && [theChoices[p] integerValue] != [thePreferences[p] usualValue],
			@"“%@” is set to %@ for the next launch", [thePreferences[p] title], theChoices[p]);
	CHECK([theChoices writeToFile:[gFolder stringByAppendingPathComponent:@"choices.plist"] atomically:YES], @"the choices are noted");
	[[[theSwitch control] window] close];
	HidePanels(false);
}

static void TestSavePanels(void)
{
	//	The program's own lists and boxes in two of macOS's save panels.  At the end the explanations are as before.
	const SEL	theActions[2]	= {@selector(commandSaveImageRGB:), @selector(commandRecordVideo:)};
	bool		theOnFlag		= [Explainer() isOn];
	double		theDelay		= [Explainer() delay];
	NSSavePanel	*thePanel;
	int			i;

	[Explainer() setOn:true];
	[Explainer() setDelay:gExplanationDelays[0].itsValue];
	HidePanels(true);
	gSheetExpected = true;
	for (i = 0; i < 2; i++)
	{
		gWhere = [NSString stringWithFormat:@"the save panel of %@", NSStringFromSelector(theActions[i])];
		PutPointerAway();
		[MainWindow() makeKeyAndOrderFront:nil];
		RunFor(0.3);
		ChooseCommand(theActions[i]);
		CHECK(WaitUntil(15.0, ^bool(void) { return [[MainWindow() attachedSheet] isKindOfClass:[NSSavePanel class]]; }), @"it comes");
		thePanel = ([[MainWindow() attachedSheet] isKindOfClass:[NSSavePanel class]] ? (NSSavePanel *) [MainWindow() attachedSheet] : nil);
		if (thePanel == nil)
			continue;
		RunFor(2.0);
		CHECK([ControlsIn([thePanel accessoryView]) count] > 1, @"it has the program's own controls");
		CHECK([[thePanel message] sizeWithAttributes:@{NSFontAttributeName: [NSFont systemFontOfSize:11.0]}].width < 390.0,
			@"its message is whole on the one line that macOS 15 has for it (“%@”)", [thePanel message]);
		RestOnAllIn([thePanel accessoryView], gWhere);
		[thePanel cancel:nil];
		CHECK(WaitUntil(15.0, ^bool(void) { return [MainWindow() attachedSheet] == nil; }), @"Cancel closes it");
		RunFor(0.5);
	}
	gSheetExpected = false;
	HidePanels(false);
	[Explainer() setOn:theOnFlag];
	[Explainer() setDelay:theDelay];
}

static void AskScript(NSString *aRequest)	//	explanations.sh looks for it five times a second
{
	[@"" writeToFile:[gFolder stringByAppendingPathComponent:aRequest] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

#pragma mark -
#pragma mark a movie of the view

//	Export > Record Video… records a movie, and the same item, which reads Stop Recording meanwhile, ends it.  The save
//	panel is the Mac's own, which TestSavePanels() only closes.  Here it gets a press of the Return key for once, the view
//	flies, and the finished movie is read back.  (Test 35 tries the movies themselves, of both sizes and on a full disk.)
//	In the middle the Finder is in front for a while:  the view stands still then, and the movie must leave that time out.
//
//	That panel belongs to another program of the Mac's.  It takes no key from this one, and once it shows, no other folder
//	or name either.  So it gets its folder beforehand, as the one used last, and explanations.sh presses the key.

#define MOVIE_LENGTH		4.0		//	seconds
#define MOVIE_WAITS			5.0
#define MAC_LAST_FOLDER		@"NSNavLastRootDirectory"

static bool MacStaysAwake(void)	//	for the sake of a movie, as the Mac's own list of reasons tells
{
	NSTask	*theTask	= [[NSTask alloc] init];
	NSPipe	*thePipe	= [NSPipe pipe];
	NSData	*theList;

	[theTask setExecutableURL:[NSURL fileURLWithPath:@"/usr/bin/pmset"]];
	[theTask setArguments:@[@"-g", @"assertions"]];
	[theTask setStandardOutput:thePipe];
	if ( ! [theTask launchAndReturnError:NULL] )
		return false;
	theList = [[thePipe fileHandleForReading] readDataToEndOfFile];
	[theTask waitUntilExit];
	for (NSString *theLine in [[[NSString alloc] initWithData:theList encoding:NSUTF8StringEncoding] componentsSeparatedByString:@"\n"])
		if ([theLine containsString:@"PreventUserIdleDisplaySleep"] && [theLine containsString:@"Recording a movie"])
			return true;
	return false;
}

static NSData *SomePixels(CVPixelBufferRef aFrame)	//	how green 400 of them are, in rows of 20
{
	NSMutableData		*theData	= [NSMutableData dataWithLength:400];
	unsigned char		*theGreens	= (unsigned char *) [theData mutableBytes];
	const unsigned char	*thePixels;
	size_t				x,
						y,
						i;

	CVPixelBufferLockBaseAddress(aFrame, kCVPixelBufferLock_ReadOnly);
	thePixels = (const unsigned char *) CVPixelBufferGetBaseAddress(aFrame);
	for (i = 0; i < 400; i++)
	{
		x = (2 * (i % 20) + 1) * CVPixelBufferGetWidth(aFrame)  / 40;
		y = (2 * (i / 20) + 1) * CVPixelBufferGetHeight(aFrame) / 40;
		theGreens[i] = thePixels[y * CVPixelBufferGetBytesPerRow(aFrame) + 4 * x + 1];
	}
	CVPixelBufferUnlockBaseAddress(aFrame, kCVPixelBufferLock_ReadOnly);
	return theData;
}

static void CheckRecordedMovie(NSURL *aFile, double aLength)
{
	AVURLAsset					*theMovie	= [AVURLAsset URLAssetWithURL:aFile options:@{AVURLAssetPreferPreciseDurationAndTimingKey: @YES}];
	AVAssetTrack				*theTrack;
	AVAssetReader				*theReader;
	AVAssetReaderTrackOutput	*theOutput;
	CMSampleBufferRef			theSample;
	const NSSize				theSize		= [CurvedSpacesMovieRecorder movieSizeForViewSize:[(NSView *) [gController valueForKey:@"itsCurvedSpacesView"] bounds].size across:1920];
	__block bool				theDoneFlag	= false;
	NSData						*theFirst	= nil,
								*theLast	= nil;
	unsigned int				theCount	= 0,
								theChange	= 0,
								i;
	double						theLength;

	[theMovie loadValuesAsynchronouslyForKeys:@[@"tracks", @"duration"] completionHandler:^{ dispatch_async(dispatch_get_main_queue(), ^{ theDoneFlag = true; }); }];
	CHECK(WaitUntil(20.0, ^bool(void) { return theDoneFlag; }) && [[theMovie tracksWithMediaType:AVMediaTypeVideo] count] == 1, @"the movie can be opened");
	theTrack = [[theMovie tracksWithMediaType:AVMediaTypeVideo] firstObject];
	if (theTrack == nil)
		return;
	theLength = CMTimeGetSeconds([theMovie duration]);
	CHECK(fabs([theTrack naturalSize].width - theSize.width) < 0.5 && fabs([theTrack naturalSize].height - theSize.height) < 0.5,
		@"it is as large as the view's shape wants it (%g x %g, and not %g x %g)", [theTrack naturalSize].width, [theTrack naturalSize].height, theSize.width, theSize.height);
	CHECK(fabs(theLength - aLength) < 0.5 * MOVIE_WAITS, @"it lasts as long as it was recorded, without the time in which it waited (%.2f seconds, by the clock %.2f)", theLength, aLength);

	theReader	= [AVAssetReader assetReaderWithAsset:theMovie error:NULL];
	theOutput	= [AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:theTrack outputSettings:@{(id) kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA)}];
	[theReader addOutput:theOutput];
	CHECK([theReader startReading], @"it can be read (%@)", [[theReader error] localizedDescription]);
	while ((theSample = [theOutput copyNextSampleBuffer]) != NULL)
	{
		if (CMSampleBufferGetImageBuffer(theSample) != NULL)
		{
			theLast = SomePixels(CMSampleBufferGetImageBuffer(theSample));
			if (theCount++ == 0)
				theFirst = theLast;
		}
		CFRelease(theSample);
		gLastSign = Now();
	}
	for (i = 0; i < [theLast length]; i++)
		theChange += (unsigned int) abs((int) ((const unsigned char *) [theFirst bytes])[i] - (int) ((const unsigned char *) [theLast bytes])[i]);
	CHECK([theReader status] == AVAssetReaderStatusCompleted && theCount >= (unsigned int) (5.0 * MOVIE_LENGTH), @"it has %u frames", theCount);
	CHECK(theChange > 1000, @"its last frame shows another place than its first one (%u)", theChange);
	fprintf(stderr, "explanations:  note:  the movie has %u frames in %.2f seconds, %g x %g pixels;  from the first to the last one 400 pixels change by %.1f of 255 in the mean\n",
		theCount, theLength, [theTrack naturalSize].width, [theTrack naturalSize].height, theChange / 400.0);
}

static void TestRecording(void)
{
	NSUserDefaults				*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSMenuItem					*theItem		= ItemWithAction([NSApp mainMenu], @selector(commandRecordVideo:), -1);
	NSString					*theOldTitle	= [MainWindow() title],
								*theOldFolder	= [theDefaults stringForKey:MAC_LAST_FOLDER],
								*theOldName;
	NSURL						*theFile;
	NSSavePanel					*thePanel;
	CurvedSpacesMovieRecorder	*theRecorder;
	double						theStart,
								theWait,
								theLength;

	gWhere = @"a movie of the view";
	HidePanels(true);
	PutPointerAway();
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.3);
	[[theItem menu] update];
	theOldName = [theItem title];
	CHECK( ! MacStaysAwake(), @"at first no movie keeps the Mac's screen on");

	gSheetExpected = true;
	[theDefaults setObject:gFolder forKey:MAC_LAST_FOLDER];
	ChooseCommand(@selector(commandRecordVideo:));
	CHECK(WaitUntil(15.0, ^bool(void) { return [[MainWindow() attachedSheet] isKindOfClass:[NSSavePanel class]]; }), @"it asks where to save the movie");
	thePanel = ([[MainWindow() attachedSheet] isKindOfClass:[NSSavePanel class]] ? (NSSavePanel *) [MainWindow() attachedSheet] : nil);
	RunFor(2.0);	//	(it comes empty, and is filled then)
	AskScript(@"return.key");
	CHECK(WaitUntil(20.0, ^bool(void) { return [gController valueForKey:@"itsMovieRecorder"] != nil && [MainWindow() attachedSheet] == nil; }),
		@"the key Return presses its button, and the recording begins");
	theStart	= Now();
	theRecorder	= [gController valueForKey:@"itsMovieRecorder"];
	if (theRecorder == nil && thePanel != nil && [MainWindow() attachedSheet] == thePanel)	//	(so that it isn't in the way of what follows)
	{
		[thePanel cancel:nil];
		(void) WaitUntil(15.0, ^bool(void) { return [MainWindow() attachedSheet] == nil; });
	}
	gSheetExpected = false;
	if (theOldFolder != nil)
		[theDefaults setObject:theOldFolder forKey:MAC_LAST_FOLDER];
	else
		[theDefaults removeObjectForKey:MAC_LAST_FOLDER];
	if (theRecorder != nil)
	{
		theFile = [theRecorder fileURL];
		CHECK([[[[theFile URLByDeletingLastPathComponent] URLByResolvingSymlinksInPath] path] isEqualToString:[[[NSURL fileURLWithPath:gFolder] URLByResolvingSymlinksInPath] path]]
		   && [[theFile lastPathComponent] isEqualToString:[theOldTitle stringByAppendingString:@".mov"]], @"into a file with the space's name (%@)", [theFile path]);
		SetSpeed(0.1);
		RunFor(0.5 * MOVIE_LENGTH);
		[[theItem menu] update];
		CHECK([[theItem title] isEqualToString:@"Stop Recording"], @"the menu's item has another name meanwhile (“%@”)", [theItem title]);
		CHECK([[MainWindow() title] containsString:@"● Recording 0:"], @"the window's title shows the time (“%@”)", [MainWindow() title]);
		CHECK(MacStaysAwake(), @"the Mac keeps its screen on meanwhile");
		WritePicture(@"look-recording.jpg", MainWindow());

		AskScript(@"finder.front");
		CHECK(WaitUntil(20.0, ^bool(void) { return ! [NSApp isActive]; }), @"another program comes to the front");
		theWait = Now();
		RunFor(MOVIE_WAITS);
		CHECK([theRecorder paused] && [[MainWindow() title] containsString:@"Recording paused at 0:"], @"the recording waits, and the title says so (“%@”)", [MainWindow() title]);
		CHECK( ! MacStaysAwake(), @"the Mac may turn its screen off then");
		AskScript(@"program.front");
		CHECK(WaitUntil(20.0, ^bool(void) { return [NSApp isActive]; }), @"this one comes back");
		theWait = Now() - theWait;
		RunFor(0.5 * MOVIE_LENGTH);
		CHECK( ! [theRecorder paused] && [[MainWindow() title] containsString:@"● Recording 0:"], @"and the recording goes on (“%@”)", [MainWindow() title]);
		CHECK(MacStaysAwake(), @"with the Mac's screen on again");

		theLength = Now() - theStart - theWait;
		ChooseCommand(@selector(commandRecordVideo:));
		SetSpeed(0.0);
		gNumPressed++;
		[[theItem menu] update];
		CHECK([gController valueForKey:@"itsMovieRecorder"] == nil && [[theItem title] isEqualToString:theOldName] && ! [theOldName isEqualToString:@"Stop Recording"],
			@"chosen again, it stops (“%@”)", [theItem title]);
		CHECK([[MainWindow() title] isEqualToString:theOldTitle], @"the window has its title again (“%@”, before “%@”)", [MainWindow() title], theOldTitle);
		CHECK( ! MacStaysAwake(), @"and the Mac may turn its screen off again");
		CHECK(WaitUntil(20.0, ^bool(void) { return [[[theRecorder valueForKey:@"itsWriter"] valueForKey:@"status"] integerValue] == AVAssetWriterStatusCompleted; }), @"the movie is complete");
		CHECK([MainWindow() attachedSheet] == nil, @"without a complaint");
		CheckRecordedMovie(theFile, theLength);
		[[NSFileManager defaultManager] removeItemAtURL:theFile error:NULL];
	}
	HidePanels(false);
}


#pragma mark -
#pragma mark the next launch

static void TestSecondLaunch(void)
{
	NSArray<NSNumber *>					*theChoices		= [NSArray arrayWithContentsOfFile:[gFolder stringByAppendingPathComponent:@"choices.plist"]];
	NSArray<CurvedSpacesPreference *>	*thePreferences	= [[CurvedSpacesPreferencesPage sharedPage] preferences];
	NSDictionary						*theBefore,
										*theAfter;
	NSArray<NSString *>					*theDifferences;
	NSMutableArray<NSString *>			*theOthers		= [NSMutableArray array];
	NSButton							*theButton;
	NSUInteger							p;

	gWhere = @"the next launch";
	if ( ! [NSApp isActive] )
		[NSApp activateIgnoringOtherApps:YES];
	CHECK(WaitUntil(8.0, ^bool(void) { return [NSApp isActive]; }), @"the program is in front");
	CHECK([theChoices count] == [thePreferences count] && [theChoices count] > 0, @"the choices of the first launch are known");
	if ([theChoices count] != [thePreferences count])
		return;
	for (p = 0; p < [thePreferences count]; p++)
		CHECK([thePreferences[p] value] == [theChoices[p] integerValue], @"“%@” is still %@ (%ld)", [thePreferences[p] title], theChoices[p], (long) [thePreferences[p] value]);
	CHECK( ! [Explainer() isOn], @"the explanations are still off");
	CHECK( ! [[(GeometryGamesAppDelegate *) [NSApp delegate] helpWindow] isVisible], @"How to Fly doesn't show at the start now");
	CHECK(ColorsChoiceSetting() == ColorsFollowMac ? LooksAsTheMac() : [PlainAppearance() isEqualToString:(ColorsChoiceSetting() == ColorsDark ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua)],
		@"the windows have the chosen colors (%@)", PlainAppearance());
	CHECK(fabs(ChosenLookFactor() - gLookSizes[DEFAULT_LOOK_SIZE].itsFactor) > 0.1, @"and the buttons and letters the chosen size (%g percent)", 100.0 * ChosenLookFactor());

	HidePanels(true);
	OpenPreferences();
	CheckFactorOf([[thePreferences[0] control] window]);
	CheckLayoutOf([[[thePreferences[0] control] window] contentView], @"");
	for (p = 0; p < [thePreferences count]; p++)
		CHECK(ControlShows(thePreferences[p]) == [theChoices[p] integerValue], @"“%@” shows it", [thePreferences[p] title]);
	theBefore	= Snapshot();
	theButton	= ButtonTitled([[[thePreferences[0] control] window] contentView], @"Back to the Usual Settings");
	CHECK(theButton != nil, @"the page has the button Back to the Usual Settings");
	Press(theButton);
	RunFor(0.3);
	for (p = 0; p < [thePreferences count]; p++)
		CHECK([thePreferences[p] value] == [thePreferences[p] usualValue] && ControlShows(thePreferences[p]) == [thePreferences[p] usualValue],
			@"“%@” is back to usual (%ld, %ld)", [thePreferences[p] title], (long) [thePreferences[p] value], (long) ControlShows(thePreferences[p]));
	CHECK([Explainer() isOn] && [NSApp appearance] == nil, @"the explanations are on, and the colors the Mac's");
	CHECK(fabs(ChosenLookFactor() - gLookSizes[DEFAULT_LOOK_SIZE].itsFactor) < 1.0e-6, @"and the buttons and letters have the usual size (%g percent)", 100.0 * ChosenLookFactor());
	CheckFactorOf([[thePreferences[0] control] window]);
	CheckLayoutOf([[[thePreferences[0] control] window] contentView], @"");
	theAfter		= Snapshot();
	theDifferences	= Differences(theBefore, theAfter);
	for (NSString *theDifference in theDifferences)	//	the page's own choices aside:  the keys, the spaces and the views stay
		if ([theDifference hasPrefix:@"/settings"] || [theDifference hasPrefix:@"/view"] || [theDifference hasPrefix:@"/space"]
		 || [theDifference hasPrefix:@"/saved/DeepTilingSpaceStates"] || [theDifference hasPrefix:@"/saved/Key"] || [theDifference hasPrefix:@"/saved/Pad"])
		{
			[theOthers addObject:theDifference];
		}
	CHECK([theOthers count] == 0, @"it changes nothing but this page's choices (%@)", FirstOf(theOthers));
	[[[thePreferences[0] control] window] close];
	HidePanels(false);
}


#pragma mark -
#pragma mark the view that fills the screen

static bool FillScreen(NSWindow *aWindow, bool aFlag)	//	false:  back to its own size.  It waits until the Mac is done with it.
{
	__block bool	theDoneFlag	= false;
	id				theObserver;

	theObserver = [[NSNotificationCenter defaultCenter]
		addObserverForName:(aFlag ? NSWindowDidEnterFullScreenNotification : NSWindowDidExitFullScreenNotification) object:aWindow queue:nil
		usingBlock:^(NSNotification *aNotification) { (void) aNotification;  theDoneFlag = true; }];
	[aWindow toggleFullScreen:nil];
	(void) WaitUntil(30.0, ^bool(void) { return theDoneFlag; });
	[[NSNotificationCenter defaultCenter] removeObserver:theObserver];
	RunFor(1.0);
	return theDoneFlag && (([aWindow styleMask] & NSWindowStyleMaskFullScreen) != 0) == aFlag;
}

static void TestOutOfSight(void)
{
	//	When another window comes to cover the view completely while it flies, the Mac keeps the view waiting for its next
	//	picture for a whole second (macOS 15, 26 and 27 alike).  Before version 6.3.18 the view waited with the model locked,
	//	so the whole program stood still for that second.  Now the view puts the picture off instead.
	//	Here the Deep Field window comes to fill the screen while the view flies.  The program must answer as ever, and the
	//	flight go on.  A change must be drawn behind the other window too, and the view must fly on when that window closes.
	NSWindow							*theMain		= MainWindow(),
										*theWindow;
	GeometryGamesModel					*theModel		= [gController valueForKey:@"itsModel"];
	ModelData							*md				= NULL;
	const Class							theClass		= [[[gController valueForKey:@"itsCurvedSpacesView"] valueForKey:@"itsRenderer"] class];
	const SEL							theSelector		= NSSelectorFromString(@"encodeCommandsToCommandBuffer:withRenderPassDescriptor:inflightDataBuffers:modelData:");
	const Method						theMethod		= class_getInstanceMethod(theClass, theSelector);
	void								(*theOld)(id, SEL, id, id, id, ModelData *);
	IMP									theNew;
	static _Atomic(unsigned int)		theNumDrawn;	//	pictures that the view draws for the screen
	unsigned int						theOldNumber;
	uint64_t							theOldSteps;
	const NSRect						theRoom			= ScreenRoom(),
										theMainFrame	= [theMain frame];
	const NSSize						theSize			= NSMakeSize(fmin(NSWidth(theMainFrame), NSWidth(theRoom) - 120.0), fmin(NSHeight(theMainFrame), NSHeight(theRoom) - 120.0));
	NSRect								theOldFrame;
	double								theStart,
										theTurn,
										theLongest		= 0.0,	//	of the main thread's turns since the other window has come
										theRates[3],	//	pictures a second:  in sight, covered, in sight again
										theSteps;		//	of the flight, a second, covered

	gWhere = @"the view out of sight";
	CHECK(theMethod != NULL, @"its pictures can be counted");
	if (theMethod == NULL)
		return;
	theOld = (void (*)(id, SEL, id, id, id, ModelData *)) method_getImplementation(theMethod);
	theNew = imp_implementationWithBlock(^(id aRenderer, id aCommandBuffer, id aDescriptor, id someBuffers, ModelData *aModelData)
	{
		theNumDrawn++;
		(*theOld)(aRenderer, theSelector, aCommandBuffer, aDescriptor, someBuffers, aModelData);
	});
	method_setImplementation(theMethod, theNew);

	HidePanels(true);
	[theMain setFrame:NSMakeRect(round(NSMidX(theRoom) - 0.5 * theSize.width), round(NSMidY(theRoom) - 0.5 * theSize.height), theSize.width, theSize.height)
		display:YES];	//	(in a corner of the screen, a little of it would show beside the other window's round corner)
	SetSpeed(0.05);
	RunFor(0.5);
	theOldNumber	= theNumDrawn;
	theStart		= Now();
	RunFor(1.0);
	theRates[0]		= (double) (theNumDrawn - theOldNumber) / (Now() - theStart);
	CHECK(theRates[0] > 10.0, @"in sight it's drawn %.1f times a second", theRates[0]);

	ChooseCommand(@selector(commandDeepField:));
	theWindow		= [Field() window];
	theOldFrame		= [theWindow frame];
	[theWindow setFrameOrigin:NSMakePoint(round(NSMidX(theRoom)), NSMinY(theRoom))];
	CHECK(WaitUntil(10.0, ^bool(void) { return ([theMain occlusionState] & NSWindowOcclusionStateVisible) != 0; }), @"the view shows beside the Deep Field window");
	RunFor(1.5);	//	(if the Deep Field window has covered it until now, until the view flies as before)
	theOldNumber	= theNumDrawn;
	theOldSteps		= NumPictures();
	theStart		= Now();
	[theWindow setFrame:theRoom display:YES];
	while (Now() - theStart < 3.0)
	{
		theTurn = Now();
		RunFor(0.01);
		[theModel lockModelData:&md];
		[theModel unlockModelData:&md];
		theTurn = Now() - theTurn;
		if (theTurn > theLongest)
			theLongest = theTurn;
	}
	theRates[1]	= (double) (theNumDrawn - theOldNumber) / (Now() - theStart);
	theSteps	= (double) (NumPictures() - theOldSteps) / (Now() - theStart);
	CHECK([theWindow isVisible] && ([theMain occlusionState] & NSWindowOcclusionStateVisible) == 0,
		@"the Deep Field window covers it (%@, and the view's window %@)", NSStringFromRect([theWindow frame]), NSStringFromRect([theMain frame]));
	CHECK(theLongest < 0.5, @"the program stands still for %.0f milliseconds at most", 1000.0 * theLongest);
	CHECK(theSteps > 10.0, @"the flight goes on with %.1f steps a second", theSteps);

	SetSpeed(0.0);
	RunFor(0.3);
	theOldNumber = theNumDrawn;
	[theModel lockModelData:&md];
	md->itsChangeCount++;	//	(as any change does)
	[theModel unlockModelData:&md];
	CHECK(WaitUntil(3.0, ^bool(void) { return theNumDrawn > theOldNumber; }), @"a change is drawn, though the view rests");

	ChooseCommand(@selector(commandDeepField:));
	CHECK( ! [theWindow isVisible] && WaitUntil(10.0, ^bool(void) { return ([theMain occlusionState] & NSWindowOcclusionStateVisible) != 0; }), @"it's in sight again");
	SetSpeed(0.05);
	RunFor(0.3);
	theOldNumber	= theNumDrawn;
	theStart		= Now();
	RunFor(1.0);
	theRates[2]		= (double) (theNumDrawn - theOldNumber) / (Now() - theStart);
	CHECK(theRates[2] > 10.0, @"in sight again it's drawn %.1f times a second", theRates[2]);
	fprintf(stderr, "explanations:  note:  %s:  drawn %.1f times a second in sight, %.1f covered (%.1f steps of the flight, and the program still for %.0f ms at most), %.1f in sight again\n",
		[gWhere UTF8String], theRates[0], theRates[1], theSteps, 1000.0 * theLongest, theRates[2]);

	SetSpeed(0.0);
	RunFor(0.2);
	[theWindow setFrame:theOldFrame display:NO];
	[theMain setFrame:theMainFrame display:YES];
	HidePanels(false);
	method_setImplementation(theMethod, (IMP) theOld);
	RunFor(0.2);	//	(the view's thread may still be in the block)
	imp_removeBlock(theNew);
}

static void TestFullScreen(void)
{
	//	The main window fills the screen, with the Deep Tiling panel, the maps and How to Fly in front of it.  Another program
	//	comes to the front, and then this one again, as when you open its icon:  with its view, and the keyboard where it was.
	//	Then the same after a click in How to Fly, when the Mac doesn't bring the view by itself;  and with a sheet, which must
	//	lie in front of them all.
	NSWindow				*theMain		= MainWindow(),
							*theHelp,
							*theSheet		= nil,
							*theKeyWindow;
	const NSRect			theOldFrame		= [theMain frame];
	NSArray<NSWindow *>		*theFloatingOnes;
	unsigned int			i;

	gWhere = @"the view that fills the screen";
	ChooseHowToFly();
	if (Maps() == nil || ! [[Maps() window] isVisible])
		ChooseCommand(@selector(commandMaps:));
	[PanelNow() orderFront:nil];
	[theMain makeKeyAndOrderFront:nil];
	RunFor(0.5);
	CHECK(FillScreen(theMain, true), @"it does (%@)", NSStringFromRect([theMain frame]));
	CHECK([theMain isKeyWindow], @"it has the keyboard (“%@”)", [[NSApp keyWindow] title]);
	theFloatingOnes = FloatingWindows();
	CHECK([theFloatingOnes count] == 3 && LieInThisOrder([theFloatingOnes arrayByAddingObject:theMain]), @"the three float in front of it (%@)", OrderOfWindows());

	theHelp = [(GeometryGamesAppDelegate *) [NSApp delegate] helpWindow];
	for (i = 0; i < 3; i++)
	{
		gWhere = (i == 0 ? @"the view that fills the screen" : i == 1 ? @"the view that fills the screen, with How to Fly in use"
					: @"the view that fills the screen, with a sheet");
		if (i == 1)
		{
			const NSRect	thePage	= [theHelp contentRectForFrameRect:[theHelp frame]];

			PostClick(theHelp, NSMakePoint(NSMidX(thePage), NSMidY(thePage)));
			CHECK(WaitUntil(5.0, ^bool(void) { return [theHelp isKeyWindow]; }), @"a click in its page gives it the keyboard (“%@”)", [[NSApp keyWindow] title]);
		}
		if (i == 2)
		{
			[theMain makeKeyAndOrderFront:nil];
			gSheetExpected = true;
			ChooseCommand(@selector(commandSaveView:));
			CHECK(WaitUntil(15.0, ^bool(void) { return [[theMain attachedSheet] isVisible]; }), @"it comes");
			theSheet = [theMain attachedSheet];
			if (theSheet == nil)
				break;
			RunFor(1.0);
		}
		theKeyWindow = [NSApp keyWindow];
		AskScript(@"finder.front");
		CHECK(WaitUntil(20.0, ^bool(void) { return ! [NSApp isActive]; }), @"another program comes to the front");
		RunFor(2.0);
		AskScript(@"program.front");
		CHECK(WaitUntil(20.0, ^bool(void) { return [NSApp isActive]; }), @"this one comes back");
		CHECK(WaitUntil(10.0, ^bool(void) { return [theMain isOnActiveSpace] && (i == 1 || [NSApp keyWindow] == theKeyWindow); }),
			@"with its view%@ (“%@”, %@)", (i == 1 ? @"" : @", and the keyboard is where it was"), [[NSApp keyWindow] title],
			([theMain isOnActiveSpace] ? @"with the view" : @"without the view"));
		RunFor(1.0);
		theFloatingOnes = FloatingWindows();
		CHECK([theFloatingOnes count] == 3, @"the three float (%@)", OrderOfWindows());
		CHECK(LieInThisOrder([(theSheet != nil ? [@[theSheet] arrayByAddingObjectsFromArray:theFloatingOnes] : theFloatingOnes) arrayByAddingObject:theMain]),
			@"in front of the view, and behind the sheet if there is one (%@)", OrderOfWindows());
		if (i == 2)
			WritePicture(@"explanation-full-screen.jpg", nil);
	}
	if (theSheet != nil)
	{
		Press(ButtonTitled([theSheet contentView], @"Cancel"));
		CHECK(WaitUntil(15.0, ^bool(void) { return [theMain attachedSheet] == nil; }), @"Cancel closes it");
	}
	gSheetExpected = false;

	gWhere = @"the view that fills the screen";
	CHECK(FillScreen(theMain, false) && NSEqualRects([theMain frame], theOldFrame), @"the window goes back to its place (%@, before %@)",
		NSStringFromRect([theMain frame]), NSStringFromRect(theOldFrame));
}


#pragma mark -
#pragma mark the user's work, kept through an update

//	A later version takes the place of the program's file, and what the user has made is kept apart from that file.  The
//	first launch ends with some work:  a place in a space, with settings of its own, a saved view, a key of one's own, a
//	note that waits, and since the program quits while the next one is being written, words that aren't finished, beside
//	the choices on the Preferences page.  A copy of the program with a later version makes the next launch (see
//	explanations.sh), and must find all of it.

#define WORK_VIEW_NAME	@"Before the update"
#define WORK_NOTE		@"A note from before the update"
#define WORK_NEXT_NOTE	@"Words that weren't finished before the update"

static NSString *OwnVersion(void)
{
	return [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
}

static NSDictionary *WorkNow(void)	//	as a property list, which the next launch can read
{
	NSDictionary		*theWhole	= Snapshot();
	NSMutableDictionary	*theViews	= [NSMutableDictionary dictionary],
						*theNotes	= [NSMutableDictionary dictionary];

	for (NSDictionary *theView in [[CurvedSpacesSavedViews sharedViews] savedViewList])
		theViews[theView[kSavedViewEntryName]] = [NSString stringWithFormat:@"%@, %@", theView[kSavedViewEntrySpaceName], theView[kSavedViewEntryDate]];
	for (NSDictionary *theNote in [Notebook() noteList])
		theNotes[[theNote[kNotePath] lastPathComponent]] = [NSString stringWithFormat:@"%@ | %@ | %@ | %@", theNote[kNoteWords], theNote[kNoteMoment], theNote[kNoteWritten],
																(theNote[kNoteCopied] != nil ? @"copied" : @"waits")];
	return @{@"space":	[[theWhole[@"space"] description] lastPathComponent],	@"place":	theWhole[@"view"],	@"settings":	theWhole[@"settings"],
			@"panel":	theWhole[@"panel"],		@"choices and keys":	theWhole[@"saved"],		@"saved views":	theViews,		@"notes":	theNotes};
}

static void TestLeaveWork(void)
{
	GeometryGamesModel	*theModel	= [gController valueForKey:@"itsModel"];
	ModelData			*md			= NULL;
	const KeyShortcut	theKey		= {'y', KEY_COMMAND | KEY_OPTION};
	Matrix				theTurn;
	NSDictionary		*theBefore,
						*theSettings,
						*theContents,
						*theWork;
	NSError				*theError	= nil;

	gWhere = @"the user's work, before an update";
	CHECK(OpenSpaceHere(@"Flat/Torus Hexagonal.gen"), @"another space opens");
	theBefore = [gController currentSettings];
	theSettings = @{@"FieldOfView": @71.0, @"ShowWalls": @( ! [theBefore[@"ShowWalls"] boolValue]), @"ShowSelf": @( ! [theBefore[@"ShowSelf"] boolValue])};
	for (NSString *theName in theSettings)
	{
		[gController applySettingInPlace:theName value:theSettings[theName]];
		RunFor(0.1);
		CHECK(fabs([[gController currentSettings][theName] doubleValue] - [theSettings[theName] doubleValue]) < 1.0e-6
		   && fabs([theBefore[theName] doubleValue] - [theSettings[theName] doubleValue]) > 0.5, @"%@ has another value than the space came with (%@, and %@ now)",
			theName, theBefore[theName], [gController currentSettings][theName]);
	}
	MatrixRotation(&theTurn, 0.3, 1.1, -0.2);	//	look elsewhere
	[theModel lockModelData:&md];
	MatrixProduct(&theTurn, &md->itsUserBodyPlacement, &md->itsUserBodyPlacement);
	md->itsUserSpeed = 0.0;
	md->itsChangeCount++;
	[theModel unlockModelData:&md];
	RunFor(0.3);

	theContents = [gController contentsForSavedView];
	CHECK(theContents != nil && [[CurvedSpacesSavedViews sharedViews] saveContents:theContents named:WORK_VIEW_NAME error:&theError] != nil, @"a view is saved (%@)", theError);
	CHECK([[CurvedSpacesControlSettings sharedSettings] keys]->itsKeys[CommandWireframes].itsKey == 0
	   && CommandWithShortcut([[CurvedSpacesControlSettings sharedSettings] keys], theKey, CommandNone) == CommandNone, @"Wireframes has no key yet, and no command has Option-Command-Y");
	[[CurvedSpacesControlSettings sharedSettings] setShortcut:theKey forCommand:CommandWireframes];
	RunFor(0.3);

	WriteNote(WORK_NOTE);
	Press(ButtonTitled([[Notebook() noteWindow] contentView], @"Defer"));
	CHECK([Notebook() numberWaiting] == 1, @"a note waits (%u)", [Notebook() numberWaiting]);
	WriteNote(WORK_NEXT_NOTE);	//	(and the program quits while its window is open)
	CHECK([[NoteWords() string] isEqualToString:WORK_NEXT_NOTE] && MomentOfNote() != nil, @"the next one is being written");

	theWork = @{@"version": OwnVersion(), @"program": [[NSBundle mainBundle] bundlePath], @"work": WorkNow(), @"moment": MomentOfNote()};
	CHECK([theWork writeToFile:[gFolder stringByAppendingPathComponent:@"work.plist"] atomically:YES], @"the work is noted for the next launch");
}

static void TestWorkIsThere(void)
{
	NSDictionary			*theNote	= [NSDictionary dictionaryWithContentsOfFile:[gFolder stringByAppendingPathComponent:@"work.plist"]],
							*theWork	= theNote[@"work"],
							*theContents,
							*theNow;
	NSArray<NSString *>		*theDifferences;
	NSString				*thePath	= nil,
							*theReason	= nil;
	__block bool			theAnswerFlag	= false;
	bool					theOldFlag,
							theNewFlag;
	int						i;

	gWhere = @"the user's work, after an update";
	CHECK(theWork != nil, @"the first launch's work is known");
	if (theWork == nil)
		return;
	CHECK(IsVersion([OwnVersion() UTF8String]) && IsVersion([theNote[@"version"] UTF8String]) && CompareVersions([OwnVersion() UTF8String], [theNote[@"version"] UTF8String]) > 0,
		@"this is a later version (%@, after %@)", OwnVersion(), theNote[@"version"]);
	CHECK( ! [[[NSBundle mainBundle] bundlePath] isEqualToString:theNote[@"program"]], @"in a file of its own");
	if ( ! [NSApp isActive] )
		[NSApp activateIgnoringOtherApps:YES];
	CHECK(WaitUntil(8.0, ^bool(void) { return [NSApp isActive]; }), @"the program is in front");
	[[CurvedSpacesSavedViews sharedViews] setFolder:[gFolder stringByAppendingPathComponent:@"Saved Views"]];
	[Notebook() setFolder:[gFolder stringByAppendingPathComponent:@"Notes"]];
	CHECK(WaitUntil(60.0, ^bool(void) { return ! IsBusy() && [gController valueForKey:@"itsGeneratorFilePath"] != nil; }), @"a space opens");
	theDifferences = Differences(theWork, WorkNow());
	CHECK([theDifferences count] == 0, @"the space, the place in it, its settings, the panel, the keys, the choices, the saved views and the notes are as they were left (%@)",
		FirstOf(theDifferences));
	CHECK([(NSDictionary *) theWork[@"notes"] count] == 3 && [Notebook() numberWaiting] == 1, @"three notes, one of which waits (%lu, %u)",
		(unsigned long) [(NSDictionary *) theWork[@"notes"] count], [Notebook() numberWaiting]);

	//	The words that weren't finished are in their window again, with the moment at which they were begun.
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.3);
	ChooseCommand(@selector(commandWriteNote:));
	CHECK([[NoteWords() string] isEqualToString:WORK_NEXT_NOTE], @"the words that weren't finished are there (“%@”)", [NoteWords() string]);
	CHECK([MomentOfNote() isEqual:theNote[@"moment"]], @"with their moment (“%@”)", MomentOfNote());
	ChooseCommand(@selector(commandWriteNote:));
	CHECK( ! [[Notebook() noteWindow] isVisible], @"the window closes again");

	//	The key of one's own works, and works again.
	[MainWindow() makeKeyAndOrderFront:nil];
	RunFor(0.3);
	theOldFlag = [[gController currentSettings][@"Wireframe"] boolValue];
	for (i = 0; i < 2; i++)
	{
		[NSApp postEvent:KeyEvent('y', 16, NSEventModifierFlagOption | NSEventModifierFlagCommand) atStart:NO];
		RunFor(0.3);
		theNewFlag = [[gController currentSettings][@"Wireframe"] boolValue];
		CHECK((theNewFlag == theOldFlag) == (i == 1), @"Option-Command-Y turns the wireframes %s", (theNewFlag ? "on" : "off"));
	}

	//	The saved view opens, from another space.
	CHECK(OpenSpaceHere(@"Deep Tiling/3-Torus.gen"), @"another space opens");
	for (NSDictionary *theView in [[CurvedSpacesSavedViews sharedViews] savedViewList])
		if ([theView[kSavedViewEntryName] isEqual:WORK_VIEW_NAME])
			thePath = theView[kSavedViewEntryPath];
	theContents = (thePath != nil ? [[CurvedSpacesSavedViews sharedViews] contentsOfFile:thePath reason:&theReason] : nil);
	CHECK(theContents != nil && [gController openSavedView:theContents named:WORK_VIEW_NAME], @"the saved view opens (%@)", theReason);
	CHECK(WaitUntil(60.0, ^bool(void) { return ! IsBusy(); }), @"and its space is built");
	RunFor(0.3);
	theNow = WorkNow();
	for (NSString *thePart in @[@"space", @"place", @"settings"])
	{
		theDifferences = Differences(@{thePart: theWork[thePart]}, @{thePart: theNow[thePart]});
		CHECK([theDifferences count] == 0, @"as it was saved (%@)", FirstOf(theDifferences));
	}

	//	And where the web's latest release is the one that the first launch was, nothing tells of a newer version.
	SetLatestVersion(theNote[@"version"]);
	[[CurvedSpacesVersionWatcher sharedWatcher] lookNow:^(NSString *anAnswer, NSString *aNewerVersion)
	{
		CHECK([anAnswer hasPrefix:@"You have the newest version"] && aNewerVersion == nil, @"it says “%@”", anAnswer);
		theAnswerFlag = true;
	}];
	CHECK(WaitUntil(40.0, ^bool(void) { return theAnswerFlag; }), @"an answer comes");
	CHECK( ! [(CurvedSpacesVersionNotice *) [gController valueForKey:@"itsVersionNotice"] isShown]
	   && [[(CurvedSpacesVersionNotice *) [gController valueForKey:@"itsVersionNotice"] button] window] == nil, @"and the title bar has no button");
	SetLatestVersion(nil);
}


#pragma mark -
#pragma mark the test

static void WatchForHang(void)
{
	//	If the program stands still, the test says where, and gives up.
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0),
	^{
		while (true)
		{
			[NSThread sleepForTimeInterval:2.0];
			if (Now() - gLastSign > HANG_LIMIT)
			{
				fprintf(stderr, "explanations:  FAILED:  nothing has happened for %.0f seconds at %s\n", HANG_LIMIT, [gWhere UTF8String]);
				[[NSTask launchedTaskWithExecutableURL:[NSURL fileURLWithPath:@"/bin/sh"]	//	where it stands
					arguments:@[@"-c", [NSString stringWithFormat:@"/usr/bin/sample %d 1 -mayDie 2> /dev/null | grep -A 50 'Call graph' | cut -c 1-180 1>&2", getpid()]]
					error:NULL terminationHandler:nil] waitUntilExit];
				fprintf(stderr, "explanations:  %u checks, %u failed\n", gNumChecks + 1, gNumFailures + 1);
				_exit(3);
			}
		}
	});
}

//	The Mac lays out a window again after each layout in which something has changed, and ends the program if that goes on
//	for more layouts than the window has views, as once in the fourth run on GitHub's Mac.  So the test counts them, and
//	keeps the last changes of places, which tell then what goes to and fro.
static struct
{
	Class			itsClass;
	const void		*itsView;
	unsigned long	itsTurn;
	NSRect			itsFrame;
	NSPoint			itsCorner;	//	of its bounds
}										gChanges[NUM_CHANGES];
static unsigned long					gNumChanges			= 0,
										gTurn				= 0;	//	of the program's run loop
static NSMutableDictionary<NSValue *, NSNumber *>	*gLayouts	= nil;	//	of each window in this turn
static unsigned int						gMostLayouts		= 0;
static NSString							*gMostLayoutsWhere	= @"";
static void								(*gMacsLayout)(id, SEL)	= NULL;

static void WriteLastChanges(void)
{
	unsigned long	i;

	fprintf(stderr, "explanations:      the last changes of places, at %s, in turn %lu:\n", [gWhere UTF8String], gTurn);
	for (i = (gNumChanges > NUM_CHANGES ? gNumChanges - NUM_CHANGES : 0); i < gNumChanges; i++)
	{
		const NSRect	r	= gChanges[i % NUM_CHANGES].itsFrame;
		const NSPoint	c	= gChanges[i % NUM_CHANGES].itsCorner;

		fprintf(stderr, "explanations:      %lu  %s %p  {{%.17g, %.17g}, {%.17g, %.17g}}, corner {%.17g, %.17g}\n", gChanges[i % NUM_CHANGES].itsTurn,
			class_getName(gChanges[i % NUM_CHANGES].itsClass), gChanges[i % NUM_CHANGES].itsView, r.origin.x, r.origin.y, r.size.width, r.size.height, c.x, c.y);
	}
}

static void ProgramEnds(NSException *anException)
{
	fprintf(stderr, "explanations:  FAILED:  %s:  the program ends with an exception:  %s\n", [gWhere UTF8String], [[anException reason] UTF8String]);
	WriteLastChanges();
}

static void CountLayout(NSWindow *self, SEL aSelector)	//	in the place of a window's own -layoutIfNeeded
{
	NSValue				*theKey		= [NSValue valueWithNonretainedObject:self];
	const unsigned int	theNumber	= [[gLayouts objectForKey:theKey] unsignedIntValue] + 1;

	[gLayouts setObject:@(theNumber) forKey:theKey];
	if (theNumber > gMostLayouts)
	{
		gMostLayouts		= theNumber;
		gMostLayoutsWhere	= [NSString stringWithFormat:@"“%@” at %@", [self title], gWhere];
	}
	if (theNumber == MAX_LAYOUTS + 1)
	{
		CHECK(false, @"the Mac has laid out the window “%@” %d times in a row, and hasn't come to an end", [self title], MAX_LAYOUTS);
		WriteLastChanges();
	}
	(*gMacsLayout)(self, aSelector);
}

static void WatchLayouts(void)
{
	Method					theMethod	= class_getInstanceMethod([NSWindow class], @selector(layoutIfNeeded));
	CFRunLoopObserverRef	theObserver;

	gLayouts = [NSMutableDictionary dictionary];
	for (NSNotificationName theName in @[NSViewFrameDidChangeNotification, NSViewBoundsDidChangeNotification])
		[[NSNotificationCenter defaultCenter] addObserverForName:theName object:nil queue:nil usingBlock:^(NSNotification *aNotification)
		{
			NSView	*theView	= [aNotification object];

			if ( ! [NSThread isMainThread] )
				return;
			gChanges[gNumChanges % NUM_CHANGES].itsClass	= [theView class];
			gChanges[gNumChanges % NUM_CHANGES].itsView		= (__bridge const void *) theView;
			gChanges[gNumChanges % NUM_CHANGES].itsTurn		= gTurn;
			gChanges[gNumChanges % NUM_CHANGES].itsFrame	= [theView frame];
			gChanges[gNumChanges % NUM_CHANGES].itsCorner	= [theView bounds].origin;
			gNumChanges++;
		}];
	theObserver = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopBeforeTimers, true, 0, ^(CFRunLoopObserverRef anObserver, CFRunLoopActivity anActivity)
	{
		(void) anObserver;
		(void) anActivity;
		gTurn++;
		[gLayouts removeAllObjects];
	});
	CFRunLoopAddObserver(CFRunLoopGetMain(), theObserver, kCFRunLoopCommonModes);
	CFRelease(theObserver);
	NSSetUncaughtExceptionHandler(&ProgramEnds);
	gMacsLayout = (void (*)(id, SEL)) method_getImplementation(theMethod);
	method_setImplementation(theMethod, (IMP) &CountLayout);
}

@implementation CurvedSpacesWindowController (ExplanationsTest)

- (void)runExplanationsTest
{
	enum { theFirst = 1, theNext = 2, theLarger = 4, theTwo = 8, theOne = 16, theLong = theFirst + theLarger, theStarts = theLong + theTwo };
		//	launches:  the third is on a larger screen, the fourth on two screens, and the fifth on the one that is left
	const struct { int itsLaunches; const char *itsName; void (*itsPart)(void); }	theParts[]	=
	{
		{theLarger + theTwo,	"the larger screen",		TestLargerScreen},
		{theStarts,				"the start",				TestStart},
		{theStarts,				"the stand-in field",		MakeStandInField},
		{theStarts,				"the windows, once",		OpenEachOnce},
		{theTwo,				"two screens",				TestTwoScreens},
		{theTwo,				"a screen that goes away",	TestScreenGoes},
		{theTwo,				"the saved places",			TestLeavePlaces},	//	(the last one)
		{theOne,				"the next start",			TestPlacesOfGoneScreen},
		{theLarger,				"the panel's looks",		TestPanelLooks},
		{theLong,				"the panel",				TestPanel},
		{theLong,				"the panel on low screens",	TestPanelOnLowScreens},
		{theLong,				"the panel's sizes",		TestPanelSizes},
		{theLong,				"the panel stays put",		TestPanelStaysPut},
		{theLong,				"the Deep Field window",	TestDeepField},
		{theLong,				"the downloads",			TestDownloads},
		{theLong,				"the saved views",			TestSavedViews},
		{theLong,				"the maps",					TestMaps},
		{theLong,				"the notes",				TestNotes},
		{theLong,				"the settings",				TestSettings},
		{theLong,				"the sheets",				TestSheets},
		{theLong,				"what lies behind a sheet",	TestSheetsInFront},
		{theLong,				"the About window",			TestAbout},
		{theLong,				"the sizes and the looks",	TestSizes},
		{theLong,				"the synthetic field",		TestSyntheticField},
		{theLong,				"the menus",				TestMenus},
		{theLong,				"what was left out",		TestNothingLeftOut},
		{theLong,				"the Preferences page",		TestPreferences},
		{theLong,				"the save panels",			TestSavePanels},
		{theLong,				"a movie of the view",		TestRecording},
		{theLong,				"the view out of sight",	TestOutOfSight},
		{theFirst,				"the user's work",			TestLeaveWork},		//	(the last one, so that nothing changes after it)
		{theNext,				"the user's work",			TestWorkIsThere},	//	(the first one)
		{theNext,				"the next launch",			TestSecondLaunch},
		{theNext,				"the full screen",			TestFullScreen}
	};
	NSDictionary	*theArguments	= [[NSUserDefaults standardUserDefaults] volatileDomainForName:NSArgumentDomain];
	id				theFolder		= [theArguments objectForKey:@"ExplanationsTestFolder"];
	NSInteger		theStage		= [[theArguments objectForKey:@"ExplanationsTestStage"] integerValue];
	double			theStart		= Now(),
					thePartStart;
	ModelData		*md				= NULL;
	const int		theLaunch		= (theStage >= 2 && theStage <= 5 ? (int) theStage : 1);
	size_t			i;

	if ( ! [theFolder isKindOfClass:[NSString class]] )
		return;
	if ([[self valueForKey:@"itsBusyFlag"] boolValue])	//	the first space is still being built
	{
		[self performSelector:@selector(runExplanationsTest) withObject:nil afterDelay:1.0];
		return;
	}

	gController	= self;
	gFolder		= [(NSString *) theFolder stringByStandardizingPath];
	gVisited		= [NSHashTable weakObjectsHashTable];
	gVisitedKinds	= [NSMutableSet set];
	gClosedSheets	= [NSHashTable weakObjectsHashTable];
	gLastSign		= theStart;
	WatchForHang();
	WatchLayouts();
	WatchForQuestions();
	StayOffline();
	[(GeometryGamesModel *) [self valueForKey:@"itsModel"] lockModelData:&md];
	md->itsUserSpeed = 0.0;	//	the test's views stand still
	[(GeometryGamesModel *) [self valueForKey:@"itsModel"] unlockModelData:&md];
	gPlainPicturesFlag = (theLaunch >= 3);
	fprintf(stderr, "explanations:  launch %d, on a screen with room for %.0f × %.0f points, %g pixels to a point;  the Mac is %s, and its scroll bars show %s\n", theLaunch,
		NSWidth(ScreenRoom()), NSHeight(ScreenRoom()), [[[NSScreen screens] objectAtIndex:0] backingScaleFactor], (MacIsDark() ? "dark" : "light"),
		([NSScroller preferredScrollerStyle] == NSScrollerStyleLegacy ? "always" : "only while one scrolls"));

	for (i = 0; i < sizeof(theParts) / sizeof(theParts[0]); i++)
	{
		if ((theParts[i].itsLaunches & (1 << (theLaunch - 1))) == 0)
			continue;
		thePartStart = Now();
		@autoreleasepool	//	(so that what a part has closed goes away with it)
		{
			@try	//	(a part that fails doesn't keep the others from being tested)
			{
				(*theParts[i].itsPart)();
			}
			@catch (NSException *anException)
			{
				CHECK(false, @"an exception:  %@:  %@", [anException name], [anException reason]);
			}
		}
		gQuestionExpected	= false;
		gSheetExpected		= false;
		fprintf(stderr, "explanations:  %s:  %.0f seconds;  so far %u checks, %u failed\n", theParts[i].itsName, Now() - thePartStart, gNumChecks, gNumFailures);
	}

	gWhere = @"the whole launch";
	CHECK(NumTimesGivenIn() == 0, @"the Mac and the program have never moved a part of a window to and fro (%u times)", NumTimesGivenIn());
	CHECK(gFewestViews == 0 || gFewestViews > MAX_MOVES_IN_A_ROW + 6, @"each window has enough views for the program to give in before the Mac ends it (the smallest has %u)", gFewestViews);
	fprintf(stderr, "explanations:  the pointer rested on %u controls, %u of them dimmed;  %u menu items;  %u on/off buttons and items used twice;  "
		"%u layouts of windows, and %u more at random;  %u requests of the internet, none of them sent;  %.0f seconds\n", gNumRests, gNumDimmed, gNumItems, gNumPressed,
		gNumLayouts, gNumRandomSteps, atomic_load(&gNumRequests), Now() - theStart);
	fprintf(stderr, "explanations:  note:  the Mac laid out a window %u times in a row at most, %s, and moved one part of a window in %u layouts in a row at most;  the smallest window had %u views;  "
		"a menu's item explained itself after %.2f seconds at most\n",
		gMostLayouts, [gMostLayoutsWhere UTF8String], MostMovesInARow(), gFewestViews, gLongestItem);
	fprintf(stderr, "explanations:  %u checks, %u failed\n", gNumChecks, gNumFailures);
	[NSApp terminate:nil];
}

@end
