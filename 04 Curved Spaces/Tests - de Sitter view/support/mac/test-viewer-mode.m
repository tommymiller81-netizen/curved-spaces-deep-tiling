//	test-viewer-mode.m
//
//	Added December 2026 (version 6.2.2).  See "Tests on GitHub" in "Read Me - Tests.txt".
//
//	Tests, with the program's own code (CurvedSpacesDeepField.m), on a Mac, the Deep Field window's
//	viewer mode:
//
//	-	the limits of its scale, and a step of its continuous zoom, against values worked out by hand;
//	-	the image point that a zoom keeps in place;
//	-	the field view's zoom speed, its keys, its zoom about a point, the whole field, one image pixel to a
//		screen pixel, and the continuous zoom itself, run for a moment, which must stop at its limits;
//	-	the window:  in the viewer mode the field doesn't follow the main view's scale, Match Field of View
//		doesn't change the main view, a field newly shown fits the view, and out of it the field follows
//		the main view again at once;  the setting is kept, and the window may fill the screen;
//	-	since version 6.3.8, the window's card for a field that isn't on this Mac (DeepFieldMissingView):
//		over the whole field's view, its buttons and where they go, its layout (each part within the card,
//		none overlapping, no type under 14 points, in the middle of the view), where a click goes, that it
//		follows a change of the field's download, and in the smallest window that it scrolls, with the
//		steps' text below their buttons;  with --pictures <folder>, pictures of it for the run's log;
//	-	since version 6.3.9, that the window comes to the front when it's asked for:  the rule for a title
//		bar that can be reached on a screen, against cases worked out by hand;  that the Window menu's Deep
//		Field item (showOrCloseWindow) brings the window in front of another window that hides it wholly,
//		instead of closing it, and closes it when it's in sight;  that it brings the window back from the
//		Dock, and back onto a screen from off every screen;  and that the Downloads window comes to the
//		desktop shown now and back onto a screen;
//	-	since version 6.3.11, that the Deep Tiling panel steps aside for the Deep Field window
//		(DeepFieldPanelMinder):  the setting and the Window menu's submenu that sets it;  with stand-in
//		windows, that the panel hides, goes behind the Deep Field window or stays in front while that is the
//		key window, as chosen, and comes back as it was when the main window is;  that a panel the user hid
//		or showed (Command-D) is the user's;  that a change of the setting while the panel is aside puts it
//		back;  that the Downloads window no longer floats over the program's other windows;  and since version
//		6.3.18 that the panel also comes back when the Deep Field window closes or goes into the Dock while
//		another window is in front of it;
//	-	since version 6.3.13, the window's row for the main view's synthetic deep field:  its checkbox and
//		buttons with a main view that has such a field and with one that hasn't, what each asks of the main
//		window, that the two sliders set the main view's brightness and stretch while the field shows (and
//		only then), the two commands that the window passes on to the main window, the field that the window
//		opens on beside it (openOnFieldWithKey:), and that the controls above the field don't overlap, lie
//		above it, and have room for their titles;  with --pictures, a picture of the window;
//	-	since version 6.3.15, the window's on/off buttons, each pressed twice, which must bring the earlier
//		state back:  Match Field of View (the main view's width, also after a second field was matched or the
//		width was changed by hand, and the place in the field), Zoom Out and Zoom In, the viewer mode, Side by
//		Side and Settings, and the field that the window always opens on;  the memory of the width, against
//		cases worked out by hand;  the window put back as Side by Side found it (-restoreWindowState:);  and
//		that each button, menu and slider of the window has its hover explanation, which says why it's dimmed
//		while it is.
//
//	It needs no network and no field's image:  the field view is given a field's record (its size) without
//	the image, and the window, whose fields' folders are set to a temporary folder, shows a field that isn't
//	there.  Until its sixth part it makes a window but doesn't show it;  the sixth part shows the window,
//	another window over it and the Downloads window for a few seconds, as a program in the menu bar's
//	corner does (with no icon in the Dock), and notes, without failing, a check it couldn't make because
//	the Mac's window server didn't do what the check needs (a display that's off, no Dock).  It writes only
//	its own settings (the defaults of the name test-viewer-mode), and puts back those it changes, and with
//	--pictures, the pictures.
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
//			"Tests - de Sitter view/support/mac/test-viewer-mode.m" \
//			-o /tmp/test-viewer-mode
//		/tmp/test-viewer-mode [--pictures <folder>]
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed)

#import "CurvedSpacesDeepField.h"
#import "CurvedSpacesExplained.h"	//	since version 6.3.15
#import "CurvedSpacesRoundControls.h"	//	since version 6.3.18
#include <stdio.h>
#include <string.h>
#include <math.h>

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

static bool Near(double a, double b, double aTolerance)
{
	return fabs(a - b) <= aTolerance;
}

static NSEvent *KeyEvent(NSString *aCharacters)
{
	return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0.0
						windowNumber:0 context:nil characters:aCharacters charactersIgnoringModifiers:aCharacters
						   isARepeat:NO keyCode:0];
}

static void RunFor(double aSeconds)
{
	[[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:aSeconds]];
}

static bool IsOn(NSButton *aButton)	//	since version 6.3.15
{
	return [aButton state] == NSControlStateValueOn;
}

static bool Says(NSControl *aControl, NSString *aPart)	//	since version 6.3.15:  whether its hover explanation has aPart
{
	return [aControl explanation] != nil && [[aControl explanation] rangeOfString:aPart].location != NSNotFound;
}

#pragma mark the limits and the steps

static void TestLimitsAndSteps(void)
{
	double	theMin	= 0.0,
			theMax	= 0.0,
			s;
	bool	theLimit,
			theOK;
	unsigned int	i;

	printf("1.  The limits of the scale, and a step of the continuous zoom\n");

	theOK = DeepFieldZoomLimits(31000.0, 21000.0, 1000.0, 700.0, 2.0, &theMin, &theMax);
	Check(theOK && Near(theMin, 0.5 * 1000.0 / 31000.0, 1e-12) && Near(theMax, 8.0, 1e-12),
		[NSString stringWithFormat:@"Roman's field in a view of 1000 x 700 points at 2 pixels a point:  %.6f to %.6f points per pixel", theMin, theMax]);
	theOK = DeepFieldZoomLimits(100.0, 100.0, 1000.0, 700.0, 1.0, &theMin, &theMax);
	Check(theOK && Near(theMin, 3.5, 1e-12) && Near(theMax, 16.0, 1e-12),
		[NSString stringWithFormat:@"a small image:  half its fit (7) to 16 (%.4f to %.4f)", theMin, theMax]);
	theOK = DeepFieldZoomLimits(10.0, 10.0, 1000.0, 700.0, 1.0, &theMin, &theMax);
	Check(theOK && Near(theMax, 70.0, 1e-12), [NSString stringWithFormat:@"a tiny image may be fitted closer than 16 (%.4f)", theMax]);
	theOK = DeepFieldZoomLimits(100.0, 100.0, 1000.0, 700.0, 0.0, &theMin, &theMax);
	Check(theOK && Near(theMax, 16.0, 1e-12), @"a backing scale of 0 counts as 1");
	Check( ! DeepFieldZoomLimits(0.0, 100.0, 1000.0, 700.0, 1.0, &theMin, &theMax)
		&& ! DeepFieldZoomLimits(100.0, 100.0, 1000.0, 0.0, 1.0, &theMin, &theMax), @"no limits for an image or a view of no size");

	s = DeepFieldZoomStep(1.0, 1.0, 0.5, 0.1, 8.0, &theLimit);
	Check(Near(s, sqrt(2.0), 1e-12) && ! theLimit, [NSString stringWithFormat:@"a doubling a second for half a second:  1 to %.6f", s]);
	s = DeepFieldZoomStep(6.0, 1.0, 1.0, 0.1, 8.0, &theLimit);
	Check(s == 8.0 && theLimit, [NSString stringWithFormat:@"zooming in stops at the closest scale (%.4f)", s]);
	s = DeepFieldZoomStep(0.15, -1.0, 1.0, 0.1, 8.0, &theLimit);
	Check(s == 0.1 && theLimit, [NSString stringWithFormat:@"zooming out stops at the farthest (%.4f)", s]);
	s = DeepFieldZoomStep(10.0, 1.0, 1.0, 0.1, 8.0, &theLimit);
	Check(s == 10.0 && theLimit, [NSString stringWithFormat:@"a scale beyond the closest stays, and the zoom in stops (%.4f)", s]);
	s = DeepFieldZoomStep(0.05, -1.0, 1.0, 0.1, 8.0, &theLimit);
	Check(s == 0.05 && theLimit, [NSString stringWithFormat:@"so does one beyond the farthest, zooming out (%.4f)", s]);
	s = DeepFieldZoomStep(10.0, -1.0, 1.0, 0.1, 8.0, &theLimit);
	Check(Near(s, 5.0, 1e-12) && ! theLimit, [NSString stringWithFormat:@"but a scale beyond a limit may zoom back (%.4f)", s]);
	s = DeepFieldZoomStep(1.0, 1.0, -1.0, 0.1, 8.0, &theLimit);
	Check(s == 1.0 && ! theLimit, @"no step for a time below 0");
	s = DeepFieldZoomStep(1.0, 0.0, 5.0, 0.1, 8.0, &theLimit);
	Check(s == 1.0 && ! theLimit, @"no step at speed 0");
	s = 1.0;
	for (i = 0; i < 60; i++)
		s = DeepFieldZoomStep(s, 0.5, 1.0 / 60.0, 0.1, 8.0, &theLimit);
	Check(Near(s, sqrt(2.0), 1e-12), [NSString stringWithFormat:@"60 steps of a sixtieth of a second make one of a second (%.12f)", s]);
}

#pragma mark the point kept

static void TestPointKept(void)
{
	NSPoint	c	= DeepFieldCenterKeeping(NSMakePoint(100.0, 200.0), NSMakePoint(500.0, 300.0), NSMakePoint(400.0, 300.0), 2.0);

	printf("2.  The image point that a zoom keeps in place\n");
	Check(Near(c.x, 50.0, 1e-12) && Near(c.y, 200.0, 1e-12), [NSString stringWithFormat:@"worked out by hand (%.4f, %.4f)", c.x, c.y]);
	c = DeepFieldCenterKeeping(NSMakePoint(100.0, 200.0), NSMakePoint(400.0, 350.0), NSMakePoint(400.0, 300.0), 2.0);
	Check(Near(c.x, 100.0, 1e-12) && Near(c.y, 225.0, 1e-12), [NSString stringWithFormat:@"above the middle, the image's y grows down (%.4f, %.4f)", c.x, c.y]);
}

#pragma mark the field view

static void TestView(void)
{
	const DeepFieldInfo	*theRoman	= DeepFieldWithKey(@"Abell3128_Roman_2026");
	DeepFieldView		*v			= [[DeepFieldView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 800.0, 600.0)];
	DeepFieldPyramid	*p;
	NSPoint				theImagePoint,
						q;
	double				theMin,
						theMax,
						theFit,
						s;

	printf("3.  The field view in the viewer mode\n");
	if (theRoman == NULL)
	{
		Check(false, @"Roman's deep field is in the table");
		return;
	}
	p = [[DeepFieldPyramid alloc] initWithField:theRoman imagePath:@"/nonexistent/Abell3128_Roman_2026.jpg" cacheFolder:NSTemporaryDirectory()];
	[v setPyramid:p];
	theFit = fmin(800.0 / 31000.0, 600.0 / 21000.0);

	Check( ! [v viewerMode] && [v zoomSpeed] == 0.0 && [v lastZoomSpeed] == DEEP_FIELD_DEFAULT_ZOOM_SPEED,
		@"at first:  not in the viewer mode, still, with the default speed to go on at");
	[v setZoomSpeed:1.0];
	Check([v zoomSpeed] == 0.0, @"out of the viewer mode, no zoom");

	[v setViewerMode:true];
	[v setZoomSpeed:1.0];
	Check([v zoomSpeed] == 1.0 && [v lastZoomSpeed] == 1.0, @"in it, the speed set, kept as the speed to go on at");
	[v setZoomSpeed:5.0];
	Check([v zoomSpeed] == DEEP_FIELD_MAX_ZOOM_SPEED, [NSString stringWithFormat:@"at most two doublings a second (%.3f)", [v zoomSpeed]]);
	[v setZoomSpeed:0.01];
	Check([v zoomSpeed] == DEEP_FIELD_MIN_ZOOM_SPEED, [NSString stringWithFormat:@"at least a doubling in 20 seconds (%.3f)", [v zoomSpeed]]);
	[v setZoomSpeed:-0.01];
	Check([v zoomSpeed] == -DEEP_FIELD_MIN_ZOOM_SPEED, @"either way");
	[v setZoomSpeed:NAN];
	Check([v zoomSpeed] == 0.0 && [v lastZoomSpeed] == -DEEP_FIELD_MIN_ZOOM_SPEED, @"anything but a number stops, and keeps the last speed");
	[v changeZoomSpeedBy:DEEP_FIELD_ZOOM_SPEED_STEP];
	Check([v zoomSpeed] == 0.0 && Near([v lastZoomSpeed], -DEEP_FIELD_MIN_ZOOM_SPEED * DEEP_FIELD_ZOOM_SPEED_STEP, 1e-12),
		@"stopped, a faster speed is kept for later");
	[v setZoomSpeed:1.0];
	[v changeZoomSpeedBy:DEEP_FIELD_ZOOM_SPEED_STEP];
	[v changeZoomSpeedBy:DEEP_FIELD_ZOOM_SPEED_STEP];
	Check([v zoomSpeed] == DEEP_FIELD_MAX_ZOOM_SPEED, [NSString stringWithFormat:@"zooming, faster and faster, up to the most (%.3f)", [v zoomSpeed]]);
	[v setViewerMode:false];
	Check([v zoomSpeed] == 0.0, @"leaving the viewer mode stops the zoom");

	//	zooms about a point
	[v setViewerMode:true];
	[v setPointsPerPixel:0.1];
	[v setCenter:NSMakePoint(15500.0, 10500.0)];
	q = NSMakePoint(600.0, 150.0);
	theImagePoint = [v imagePointOfViewPoint:q];
	[v zoomBy:2.0 aboutViewPoint:q];
	s = [v pointsPerPixel];
	Check(Near(s, 0.2, 1e-12), [NSString stringWithFormat:@"a zoom by 2 (%.6f)", s]);
	q = [v viewPointOfImagePoint:theImagePoint];
	Check(Near(q.x, 600.0, 1e-6) && Near(q.y, 150.0, 1e-6),
		[NSString stringWithFormat:@"keeps the image point under the pointer in place (%.6f, %.6f)", q.x, q.y]);
	Check([v zoomLimitsMin:&theMin max:&theMax] && Near(theMin, 0.5 * theFit, 1e-12) && theMax == DEEP_FIELD_MAX_SCREEN_PIXELS,
		[NSString stringWithFormat:@"the view's limits, at 1 screen pixel a point here (%.6f to %.3f)", theMin, theMax]);
	[v zoomBy:1e6 aboutViewPoint:NSMakePoint(400.0, 300.0)];
	Check([v pointsPerPixel] == theMax, [NSString stringWithFormat:@"a zoom in is held to the closest scale (%.4f)", [v pointsPerPixel]]);
	[v zoomBy:1e-9 aboutViewPoint:NSMakePoint(400.0, 300.0)];
	Check([v pointsPerPixel] == theMin, [NSString stringWithFormat:@"and a zoom out to the farthest (%.6f)", [v pointsPerPixel]]);
	[v showWholeField];
	Check(Near([v pointsPerPixel], theFit, 1e-12) && NSEqualPoints([v center], NSMakePoint(15500.0, 10500.0)),
		[NSString stringWithFormat:@"the whole field:  it fits, centered (%.6f)", [v pointsPerPixel]]);
	[v showActualPixels];
	Check(Near([v pointsPerPixel], 1.0, 1e-12), [NSString stringWithFormat:@"one image pixel to a screen pixel (%.6f)", [v pointsPerPixel]]);

	//	the keys
	[v setZoomSpeed:0.0];
	[v setLastZoomSpeed:0.5];
	[v keyDown:KeyEvent(@" ")];
	Check([v zoomSpeed] == 0.5, @"Space goes on at the last speed");
	[v keyDown:KeyEvent(@"r")];
	Check([v zoomSpeed] == -0.5, @"R reverses");
	[v keyDown:KeyEvent(@" ")];
	Check([v zoomSpeed] == 0.0 && [v lastZoomSpeed] == -0.5, @"Space stops, and keeps the speed");
	[v keyDown:KeyEvent(@"R")];
	Check([v zoomSpeed] == 0.5, @"R, stopped, goes the other way");
	//	(Since version 6.3.15, > and <, with or without Shift, in place of ] and [, which sit beside the key
	//	that turns the hover explanations on and off.)
	[v keyDown:KeyEvent(@">")];
	Check(Near([v zoomSpeed], 0.75, 1e-12), [NSString stringWithFormat:@"> speeds up (%.4f)", [v zoomSpeed]]);
	[v keyDown:KeyEvent(@"<")];
	Check(Near([v zoomSpeed], 0.5, 1e-12), [NSString stringWithFormat:@"< slows down (%.4f)", [v zoomSpeed]]);
	[v keyDown:KeyEvent(@".")];
	Check(Near([v zoomSpeed], 0.75, 1e-12), [NSString stringWithFormat:@"without Shift, the same key speeds up too (%.4f)", [v zoomSpeed]]);
	[v keyDown:KeyEvent(@",")];
	Check(Near([v zoomSpeed], 0.5, 1e-12), [NSString stringWithFormat:@"and the other slows down (%.4f)", [v zoomSpeed]]);
	[v keyDown:KeyEvent(@"]")];
	[v keyDown:KeyEvent(@"[")];
	[v keyDown:KeyEvent(@"\\")];
	Check([v zoomSpeed] == 0.5, [NSString stringWithFormat:@"], [ and \\ do nothing (%.4f)", [v zoomSpeed]]);
	[v keyDown:KeyEvent(@" ")];
	[v setPointsPerPixel:1.0];
	[v keyDown:KeyEvent(@"+")];
	Check(Near([v pointsPerPixel], 1.25, 1e-12), [NSString stringWithFormat:@"+ zooms the field itself (%.4f)", [v pointsPerPixel]]);
	[v keyDown:KeyEvent(@"-")];
	Check(Near([v pointsPerPixel], 1.0, 1e-12), @"and - back");
	[v keyDown:KeyEvent(@"0")];
	Check(Near([v pointsPerPixel], theFit, 1e-12), @"0 shows the whole field");
	[v keyDown:KeyEvent(@"1")];
	Check(Near([v pointsPerPixel], 1.0, 1e-12), @"1 shows its pixels one to a screen pixel");
	[v setCenter:NSMakePoint(15500.0, 10500.0)];
	[v keyDown:KeyEvent([NSString stringWithFormat:@"%C", (unichar) NSRightArrowFunctionKey])];
	Check(Near([v center].x, 15500.0 + 0.25 * 800.0, 1e-9), [NSString stringWithFormat:@"the arrow keys still move the field (%.2f)", [v center].x]);

	//	the continuous zoom, run for a moment
	[v setPointsPerPixel:1.0];
	[v setZoomSpeed:1.0];
	RunFor(0.5);
	s = [v pointsPerPixel];
	[v setZoomSpeed:0.0];
	Check(s > pow(2.0, 0.3) && s < pow(2.0, 0.7), [NSString stringWithFormat:@"a doubling a second for half a second:  1 to %.4f", s]);
	[v setPointsPerPixel:10.0];
	[v setZoomSpeed:2.0];
	RunFor(0.8);
	Check([v pointsPerPixel] == theMax && [v zoomSpeed] == 0.0 && [v lastZoomSpeed] == 2.0,
		[NSString stringWithFormat:@"it stops at the closest scale (%.4f, speed %.2f), keeping its speed", [v pointsPerPixel], [v zoomSpeed]]);
	[v setPointsPerPixel:0.02];
	[v setZoomSpeed:-2.0];
	RunFor(0.8);
	Check([v pointsPerPixel] == theMin && [v zoomSpeed] == 0.0,
		[NSString stringWithFormat:@"and at the farthest (%.6f, speed %.2f)", [v pointsPerPixel], [v zoomSpeed]]);
	[v setZoomSpeed:1.0];
	[v setPyramid:nil];
	RunFor(0.1);
	Check([v zoomSpeed] == 0.0, @"with no image it stops");
}

#pragma mark the window

@interface TestHost : NSObject <DeepFieldHost>
@property (nonatomic)	double	fieldOfView;
@property (nonatomic)	NSSize	viewSize;
@end

@implementation TestHost
- (double)deepFieldMainFieldOfView					{ return _fieldOfView; }
- (NSSize)deepFieldMainViewSize						{ return _viewSize; }
- (void)deepFieldSetMainFieldOfView:(double)aFOV	{ _fieldOfView = aFOV; }
- (void)deepFieldPlaceWindow:(NSWindow *)aWindow	{ (void) aWindow; }
- (void)deepFieldScrollWheel:(NSEvent *)anEvent		{ (void) anEvent; }
@end

static void TestWindow(void)
{
	NSUserDefaults				*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSArray<NSString *>			*theKeys		= @[@"DeepField.Field", @"DeepField.OpeningField", @"DeepField.ViewerMode", @"DeepField.ZoomSpeed"];
	NSMutableDictionary			*theSaved		= [NSMutableDictionary dictionary];
	DeepFieldLibrary			*theLibrary		= [DeepFieldLibrary sharedLibrary];
	NSString					*theFolder		= [NSTemporaryDirectory() stringByAppendingPathComponent:
													[NSString stringWithFormat:@"test-viewer-mode-%d", [[NSProcessInfo processInfo] processIdentifier]]];
	TestHost					*h				= [[TestHost alloc] init];
	DeepFieldWindowController	*c;
	const DeepFieldInfo			*f;
	DeepFieldPyramid			*p;
	NSRect						theBounds;
	double						s;

	printf("4.  The window in the viewer mode\n");
	for (NSString *k in theKeys)
		if ([theDefaults objectForKey:k] != nil)
			theSaved[k] = [theDefaults objectForKey:k];
	for (NSString *k in theKeys)
		[theDefaults removeObjectForKey:k];

	//	No field is on this Mac for the test:  the window opens on Webb's First Deep Field, which it offers
	//	to get, and nothing is prepared.
	[theLibrary setBundleFolder:[theFolder stringByAppendingPathComponent:@"Bundle"]];
	[theLibrary setDownloadFolder:[theFolder stringByAppendingPathComponent:@"Downloads"]];
	[theLibrary setCacheFolder:[theFolder stringByAppendingPathComponent:@"Prepared"]];

	[h setFieldOfView:0.5];
	[h setViewSize:NSMakeSize(1000.0, 700.0)];
	c = [[DeepFieldWindowController alloc] initWithHost:h];
	f = [c field];
	Check(f != NULL && ! [c viewerMode] && [[c fieldView] pyramid] == nil, @"the window opens on a field that isn't here, not in the viewer mode");
	Check(([[c window] collectionBehavior] & NSWindowCollectionBehaviorFullScreenPrimary) != 0, @"it may fill the screen");
	if (f == NULL)
		return;
	[c followMainView];
	s = DeepFieldPointsPerImagePixel(f, 1000.0, 700.0, 0.5);
	Check(Near([[c fieldView] pointsPerPixel], s, 1e-12), [NSString stringWithFormat:@"it follows the main view's scale (%.6f)", s]);

	[c setViewerMode:true];
	Check([c viewerMode] && [[c fieldView] viewerMode] && [theDefaults boolForKey:@"DeepField.ViewerMode"], @"the viewer mode, kept in the settings");
	[h setFieldOfView:0.25];
	[c followMainView];
	Check(Near([[c fieldView] pointsPerPixel], s, 1e-12), @"in it, the field doesn't follow the main view");
	[c matchFieldOfView:nil];
	Check([h fieldOfView] == 0.25, @"and Match Field of View leaves the main view as it is");

	p = [[DeepFieldPyramid alloc] initWithField:DeepFieldWithKey(@"Abell3128_Roman_2026")
									  imagePath:@"/nonexistent/Abell3128_Roman_2026.jpg" cacheFolder:NSTemporaryDirectory()];
	[[c fieldView] setPyramid:p];
	[c followMainView];
	theBounds = [[c fieldView] bounds];
	Check(Near([[c fieldView] pointsPerPixel], fmin(NSWidth(theBounds) / 31000.0, NSHeight(theBounds) / 21000.0), 1e-12),
		[NSString stringWithFormat:@"a field newly shown fits the view (%.6f)", [[c fieldView] pointsPerPixel]]);
	[[c fieldView] zoomBy:4.0 aboutViewPoint:NSMakePoint(NSMidX(theBounds), NSMidY(theBounds))];
	s = [[c fieldView] pointsPerPixel];
	[c followMainView];
	Check([[c fieldView] pointsPerPixel] == s, @"and then keeps its zoom");
	[[c fieldView] setZoomSpeed:1.0];

	[c setViewerMode:false];
	Check( ! [c viewerMode] && [[c fieldView] zoomSpeed] == 0.0, @"out of the viewer mode the zoom stops");
	Check(Near([[c fieldView] pointsPerPixel], DeepFieldPointsPerImagePixel([c field], 1000.0, 700.0, 0.25), 1e-12),
		@"and the field follows the main view again at once");
	Check( ! [theDefaults boolForKey:@"DeepField.ViewerMode"], @"which the settings keep");

	[c closeWindow];
	for (NSString *k in theKeys)
	{
		if (theSaved[k] != nil)
			[theDefaults setObject:theSaved[k] forKey:k];
		else
			[theDefaults removeObjectForKey:k];
	}
	[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];	//	(if anything made it)
}

#pragma mark the card for a field that isn't on this Mac (since version 6.3.8)

static DeepFieldMissingView *CardViewOf(DeepFieldWindowController *c)
{
	for (NSView *theView in [[c fieldView] subviews])
		if ([theView isKindOfClass:[DeepFieldMissingView class]])
			return (DeepFieldMissingView *) theView;
	return nil;
}

static NSArray<NSButton *> *CardButtonsOf(DeepFieldMissingView *v)
{
	NSMutableArray<NSButton *>	*theButtons	= [NSMutableArray array];

	for (NSView *theView in [[v cardView] subviews])
		if ([theView isKindOfClass:[NSButton class]])
			[theButtons addObject:(NSButton *) theView];
	return theButtons;
}

static NSString *TitlesOf(NSArray<NSButton *> *aButtons)
{
	NSMutableArray<NSString *>	*theTitles	= [NSMutableArray array];

	for (NSButton *theButton in aButtons)
		[theTitles addObject:[NSString stringWithFormat:@"%@ (%ld)", [theButton title], (long) [theButton tag]]];
	return [theTitles componentsJoinedByString:@", "];
}

static double WeightOf(NSFont *aFont)	//	0 for regular letters, 0.3 for semibold ones
{
	return [[[[aFont fontDescriptor] objectForKey:NSFontTraitsAttribute] objectForKey:NSFontWeightTrait] doubleValue];
}

static void CheckCardLayout(DeepFieldMissingView *v, NSString *aWhat)
{
	//	Each part of the card within its rounded rectangle and the card's view, no two overlapping, each with
	//	room for its text, no letters smaller than a note's, and the title in the largest and in semibold;  the
	//	card within the view's width, and in the middle of the view's height, or from its top when it scrolls.
	//	Since version 6.3.18 the card shows in the size that the user chose for buttons and letters, or in the
	//	largest smaller one in which it needn't scroll, and all of these measures are its own.
	NSArray<NSView *>	*theParts		= [[v cardView] subviews];
	NSRect				theCard			= [v cardRect],
						theContent		= [[v cardView] bounds];
	const double		theViewWidth	= NSWidth([v bounds]) / [v factor],
						theViewHeight	= NSHeight([v bounds]) / [v factor];
	NSMutableArray		*theOutside		= [NSMutableArray array],
						*theSmall		= [NSMutableArray array];
	NSArray				*theProblems	= LayoutProblems(v);
	NSTextField			*theTitle;

	for (NSView *thePart in theParts)
	{
		if ( ! NSContainsRect(theCard, OwnFrame(thePart)) )	//	(it may stand up to a pixel beside it)
			[theOutside addObject:[NSString stringWithFormat:@"%@ %@", NSStringFromClass([thePart class]), NSStringFromRect(OwnFrame(thePart))]];
		if (([thePart isKindOfClass:[NSTextField class]] || [thePart isKindOfClass:[NSButton class]])
		 && [[(NSControl *) thePart font] pointSize] < DEEP_FIELD_CARD_NOTE_SIZE)
			[theSmall addObject:[NSString stringWithFormat:@"%@ in %.1f-point letters", NSStringFromClass([thePart class]), [[(NSControl *) thePart font] pointSize]]];
	}
	Check([theParts count] >= 3 && ! NSIsEmptyRect(theCard), [NSString stringWithFormat:@"%@:  a card of %lu parts", aWhat, (unsigned long) [theParts count]]);
	Check([theOutside count] == 0, [NSString stringWithFormat:@"%@:  every part within the card (%@)", aWhat, [theOutside componentsJoinedByString:@";  "]]);
	Check([theProblems count] == 0, [NSString stringWithFormat:@"%@:  each part has its room, and covers no other (%@)", aWhat, [theProblems componentsJoinedByString:@";  "]]);
	Check([theSmall count] == 0, [NSString stringWithFormat:@"%@:  no letters under %.0f points (%@)", aWhat, DEEP_FIELD_CARD_NOTE_SIZE, [theSmall componentsJoinedByString:@";  "]]);
	theTitle = ([theParts count] > 0 && [theParts[0] isKindOfClass:[NSTextField class]] ? (NSTextField *) theParts[0] : nil);
	Check(theTitle != nil && [[theTitle stringValue] isEqualToString:[[v card] title]] && [[theTitle font] pointSize] == DEEP_FIELD_CARD_TITLE_SIZE
	   && WeightOf([theTitle font]) >= 0.25,
		[NSString stringWithFormat:@"%@:  the title first, in semibold %.0f-point letters (weight %g)", aWhat, DEEP_FIELD_CARD_TITLE_SIZE, WeightOf([theTitle font])]);
	Check([v factor] <= ChosenLookFactor() && ([v factor] == 1.0 || ! [v scrolls]),
		[NSString stringWithFormat:@"%@:  in the size chosen, or in a smaller one before it scrolls (%g percent of %g%s)", aWhat, 100.0*[v factor],
			100.0*ChosenLookFactor(), [v scrolls] ? ", scrolling" : ""]);
	Check(NSMinX(theCard) >= 0.0 && NSMaxX(theCard) <= NSWidth(theContent) && NSWidth(theContent) <= theViewWidth + 0.01,
		[NSString stringWithFormat:@"%@:  the card (%@) within the view's width (%.0f)", aWhat, NSStringFromRect(theCard), theViewWidth]);
	if ([v scrolls])
		Check(NSMinY(theCard) == 16.0 && fabs(NSHeight(theContent) - NSMaxY(theCard) - 16.0) < 0.01 && NSHeight(theContent) > theViewHeight,
			[NSString stringWithFormat:@"%@:  a card taller than the view (%.0f) starts at its top and scrolls (%@ in %@)", aWhat,
				theViewHeight, NSStringFromRect(theCard), NSStringFromRect(theContent)]);
	else
		Check(fabs(NSMinY(theCard) - (theViewHeight - NSMaxY(theCard))) < 2.0 && fabs(NSHeight(theContent) - theViewHeight) < 0.01,
			[NSString stringWithFormat:@"%@:  the card in the middle of the view's height (%@ in %.0f)", aWhat, NSStringFromRect(theCard), theViewHeight]);
	printf("    %s:  the card %.0f x %.0f in a view of %.0f x %.0f, at %g percent%s, %lu parts\n", [aWhat UTF8String], NSWidth(theCard), NSHeight(theCard),
			NSWidth([v bounds]), NSHeight([v bounds]), 100.0*[v factor], [v scrolls] ? ", scrolling" : "", (unsigned long) [theParts count]);
}

static void GiveFieldView(DeepFieldWindowController *c, double aWidth, double aHeight)
{
	//	Makes the window so large that the field's view has this size.  (What the bars take of its height depends
	//	on its width and, since version 6.3.18, on its height too.)
	unsigned int	i;

	for (i = 0; i < 6 && ! NSEqualSizes([[c fieldView] bounds].size, NSMakeSize(aWidth, aHeight)); i++)
		[[c window] setContentSize:NSMakeSize(aWidth, NSHeight([[[c window] contentView] bounds]) + aHeight - NSHeight([[c fieldView] bounds]))];
}

static NSView *HitInField(DeepFieldWindowController *c, DeepFieldMissingView *v, NSPoint aPoint)
{
	//	The view that a click at aPoint of the card's view (cardView) goes to.
	NSView	*theField	= [c fieldView];

	return [theField hitTest:[[v cardView] convertPoint:aPoint toView:[theField superview]]];
}

static void WritePicture(DeepFieldWindowController *c, NSString *aFolder, NSString *aName)
{
	//	A PNG picture of the window's contents as drawn now, for the run's log (see support/ci/print-pictures.sh).
	//	(Since version 6.3.18 on the window's background, without which dark letters can't be read.)
	NSView				*theView	= [[c window] contentView];
	NSBitmapImageRep	*theBitmap,
						*thePicture;

	if (aFolder == nil)
		return;
	theBitmap	= [theView bitmapImageRepForCachingDisplayInRect:[theView bounds]];
	thePicture	= [theView bitmapImageRepForCachingDisplayInRect:[theView bounds]];
	[theView cacheDisplayInRect:[theView bounds] toBitmapImageRep:theBitmap];
	[[theView effectiveAppearance] performAsCurrentDrawingAppearance:^
	{
		const NSRect	theWhole	= (NSRect){NSZeroPoint, [thePicture size]};

		[NSGraphicsContext saveGraphicsState];
		[NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithBitmapImageRep:thePicture]];
		[[[c window] backgroundColor] setFill];
		NSRectFill(theWhole);
		[theBitmap drawInRect:theWhole fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1.0 respectFlipped:NO hints:nil];
		[NSGraphicsContext restoreGraphicsState];
	}];
	Check([[thePicture representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
				writeToFile:[aFolder stringByAppendingPathComponent:aName] atomically:YES],
		[NSString stringWithFormat:@"the picture %@ is written", aName]);
}

static double BarHeight(DeepFieldWindowController *c)	//	on the screen, of the controls above the field
{
	return NSHeight([[[c bar] superview] frame]);
}

static double BarFactor(DeepFieldWindowController *c)	//	how much larger they show than in their own measures
{
	return [(CurvedSpacesScaledView *) [[c bar] superview] factor];
}

static void CheckWindowLayout(DeepFieldWindowController *c, NSString *aWhat)	//	since version 6.3.18
{
	//	The controls, the field's view with what it shows, and the line below them
	NSArray<NSString *>	*theProblems	= LayoutProblems([[c window] contentView]);

	Check([theProblems count] == 0, [NSString stringWithFormat:@"%@:  everything in the window has its room, and covers nothing else (%@)", aWhat,
		[theProblems componentsJoinedByString:@";  "]]);
}

static void TestCard(NSString *aPictures)
{
	NSUserDefaults				*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSArray<NSString *>			*theKeys		= @[@"DeepField.Field", @"DeepField.OpeningField", @"DeepField.ViewerMode", @"DeepField.ZoomSpeed"];
	NSMutableDictionary			*theSaved		= [NSMutableDictionary dictionary];
	DeepFieldLibrary			*theLibrary		= [DeepFieldLibrary sharedLibrary];
	NSString					*theFolder		= [NSTemporaryDirectory() stringByAppendingPathComponent:
													[NSString stringWithFormat:@"test-viewer-mode-card-%d", [[NSProcessInfo processInfo] processIdentifier]]];
	TestHost					*h				= [[TestHost alloc] init];
	DeepFieldWindowController	*c;
	DeepFieldMissingView		*v;
	DeepFieldCard				*theCard;
	DeepFieldCardState			*s;
	NSArray<NSButton *>			*theButtons;
	NSView						*theHit;
	NSTextField					*theStep,
								*theTitle;
	NSButton					*theButton;
	SEL							theAction		= NSSelectorFromString(@"missingFieldAction:");
	const DeepFieldInfo			*theCEERS		= DeepFieldWithKey(@"CEERS_2023_full");
	const DeepFieldInfo			*theCOSMOSWeb	= DeepFieldWithKey(@"COSMOS-Web_2025");	//	since version 6.3.11
	bool						theTargets;
	static const double			theFactors[3]	= {1.0, 1.5, 1.25};
	unsigned int				i;

	printf("5.  The card for a field that isn't on this Mac (since version 6.3.8)\n");
	for (NSString *k in theKeys)
		if ([theDefaults objectForKey:k] != nil)
			theSaved[k] = [theDefaults objectForKey:k];
	for (NSString *k in theKeys)
		[theDefaults removeObjectForKey:k];
	[theLibrary setBundleFolder:[theFolder stringByAppendingPathComponent:@"Bundle"]];
	[theLibrary setDownloadFolder:[theFolder stringByAppendingPathComponent:@"Downloads"]];
	[theLibrary setCacheFolder:[theFolder stringByAppendingPathComponent:@"Prepared"]];
	[h setFieldOfView:0.5];
	[h setViewSize:NSMakeSize(1000.0, 600.0)];

	ChooseLookFactor(1.25);
	c = [[DeepFieldWindowController alloc] initWithHost:h];
	GiveFieldView(c, 1000.0, 600.0);
	v = CardViewOf(c);
	Check(v != nil && ! [v isHidden] && NSEqualRects([v frame], [[c fieldView] bounds]),
		@"the window opens on a field that isn't here, with its card over the whole field's view");
	if (v == nil || [c field] == NULL || theCEERS == NULL || theCOSMOSWeb == NULL)
		return;
	Check(NSEqualSizes([[c fieldView] bounds].size, NSMakeSize(1000.0, 600.0)),
		[NSString stringWithFormat:@"the field's view is 1000 x 600 points (%@)", NSStringFromSize([[c fieldView] bounds].size)]);
	Check([[[v card] title] isEqualToString:[NSString stringWithFormat:@"%@ isn't in this copy of the program.", @([c field]->itsName)]],
		[NSString stringWithFormat:@"the card of a field in the program:  \"%@\"", [[v card] title]]);
	Check([[c fieldView] message] == nil, @"the field's view shows no message of its own under the card");
	theButtons	= CardButtonsOf(v);
	theTargets	= ([theButtons count] > 0);
	for (theButton in theButtons)
		theTargets = theTargets && [theButton target] == c && [theButton action] == theAction && [theButton isEnabled];
	Check([theButtons count] == 2 && [[theButtons[0] title] isEqualToString:@"Download"] && [theButtons[0] tag] == DeepFieldCardDownload
	   && [[theButtons[1] title] isEqualToString:@"Add File\u2026"] && [theButtons[1] tag] == DeepFieldCardAddFile,
		[NSString stringWithFormat:@"its buttons:  Download and Add File\u2026 (%@)", TitlesOf(theButtons)]);
	Check(theTargets && [c respondsToSelector:theAction], @"each goes to the window's controller");
	Check([theButtons count] > 0 && [[theButtons[0] font] pointSize] == DEEP_FIELD_CARD_TEXT_SIZE && NSHeight(OwnFrame(theButtons[0])) == LOOK_PILL_HEIGHT
	   && [v factor] == ChosenLookFactor() && [v factor] * LOOK_PILL_HEIGHT >= 44.0,
		[NSString stringWithFormat:@"the buttons are %.0f points high, in %.1f-point letters", [v factor] * NSHeight([[theButtons firstObject] frame]),
			[v factor] * [[[theButtons firstObject] font] pointSize]]);
	CheckCardLayout(v, @"Webb's First Deep Field");
	WritePicture(c, aPictures, @"deep-field-card-1-in-the-program.png");

	//	what a click goes to
	if ([theButtons count] > 0)
	{
		theHit = HitInField(c, v, NSMakePoint(NSMidX([theButtons[0] frame]), NSMidY([theButtons[0] frame])));
		Check(theHit == theButtons[0] || [theHit isDescendantOf:theButtons[0]],
			[NSString stringWithFormat:@"a click on Download goes to it (%@)", NSStringFromClass([theHit class])]);
	}
	theHit = HitInField(c, v, NSMakePoint(NSMinX([v cardRect]) + 6.0, NSMinY([v cardRect]) + 6.0));
	Check(theHit != nil && ! [theHit isDescendantOf:v],
		[NSString stringWithFormat:@"a click on the card's edge goes to the field's view (%@)", NSStringFromClass([theHit class])]);

	//	the card follows a change of the field's download, once the change's notice is over
	theCard = [v card];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldDownloadChangedNotification object:nil
													  userInfo:@{@"Key": @([c field]->itsKey)}];
	Check([v card] == theCard, @"a change of the field's download:  the card isn't made again at once");
	RunFor(0.1);
	Check([v card] != theCard && [[[v card] title] isEqualToString:[theCard title]], @"but right after");
	theCard = [v card];
	[[NSNotificationCenter defaultCenter] postNotificationName:DeepFieldDownloadChangedNotification object:nil
													  userInfo:@{@"Key": @"CEERS_2023_full"}];
	RunFor(0.1);
	Check([v card] == theCard, @"a change of another field's download leaves the card as it is");

	//	a field that the program downloads
	[c chooseFieldWithKey:@"CEERS_2023_full"];
	Check( ! [v isHidden] && [[[v card] title] isEqualToString:[NSString stringWithFormat:@"%@ isn't on this Mac yet.", @(theCEERS->itsName)]],
		[NSString stringWithFormat:@"CEERS's full mosaic:  \"%@\"", [[v card] title]]);
	CheckCardLayout(v, @"CEERS's full mosaic");
	WritePicture(c, aPictures, @"deep-field-card-2-download.png");

	//	the same during a download, as the window would show it
	s = [[DeepFieldCardState alloc] init];
	[s setDownloading:true];
	[s setFraction:0.42];
	[s setBytesPerSecond:4e6];
	[s setFreeBytes:50e9];
	[s setFolder:[theLibrary downloadFolder]];
	[v showCard:DeepFieldMissingCard(theCEERS, s) target:c action:theAction];
	theButtons = CardButtonsOf(v);
	Check([theButtons count] == 1 && [[theButtons[0] title] isEqualToString:@"Cancel"] && [theButtons[0] tag] == DeepFieldCardCancel,
		[NSString stringWithFormat:@"during a download:  Cancel (%@)", TitlesOf(theButtons)]);
	CheckCardLayout(v, @"CEERS's full mosaic, downloading");
	WritePicture(c, aPictures, @"deep-field-card-3-downloading.png");

	//	ESA's fields:  since version 6.3.11 one click, as for NASA's, from the program's releases on GitHub or
	//	else from ESA's website (up to version 6.3.10 two steps of yours, Open Page and Add File...)
	[c chooseFieldWithKey:@"COSMOS-Web_2025"];
	theButtons = CardButtonsOf(v);
	Check([theButtons count] == 2 && [[theButtons[0] title] isEqualToString:@"Download"] && [theButtons[0] tag] == DeepFieldCardDownload
	   && [[theButtons[1] title] isEqualToString:@"Add File\u2026"] && [theButtons[1] tag] == DeepFieldCardAddFile,
		[NSString stringWithFormat:@"COSMOS-Web:  Download and Add File\u2026, since version 6.3.11 (%@)", TitlesOf(theButtons)]);
	Check([[[[v card] paragraphs] componentsJoinedByString:@"\n"] containsString:@"from the program's releases on GitHub, or else from ESA's website"],
		[NSString stringWithFormat:@"its file comes from the program's releases on GitHub, or else from ESA's website (%@)",
			[[[v card] paragraphs] componentsJoinedByString:@" / "]]);
	CheckCardLayout(v, @"COSMOS-Web");
	WritePicture(c, aPictures, @"deep-field-card-4-esa.png");

	//	A field whose download every source refused (since version 6.3.11):  two steps of yours, Open Page and
	//	Add File..., with Try Again.  The card shown here stays in the smaller windows below:  only a change of
	//	the field's download, or a field chosen, makes the window's card again.
	s = [[DeepFieldCardState alloc] init];
	[s setRefused:true];
	[s setFreeBytes:50e9];
	[s setFolder:[theLibrary downloadFolder]];
	[v showCard:DeepFieldMissingCard(theCOSMOSWeb, s) target:c action:theAction];
	theButtons = CardButtonsOf(v);
	Check([theButtons count] == 3 && [[theButtons[0] title] isEqualToString:@"Open Page"] && [theButtons[0] tag] == DeepFieldCardOpenPage
	   && [[theButtons[1] title] isEqualToString:@"Add File\u2026"] && [theButtons[1] tag] == DeepFieldCardAddFile
	   && [[theButtons[2] title] isEqualToString:@"Try Again"] && [theButtons[2] tag] == DeepFieldCardDownload,
		[NSString stringWithFormat:@"COSMOS-Web, every source refused:  Open Page, Add File\u2026 and Try Again (%@)", TitlesOf(theButtons)]);
	CheckCardLayout(v, @"COSMOS-Web, refused");
	WritePicture(c, aPictures, @"deep-field-card-4-refused.png");

	//	in the smallest window the card scrolls.  The field's view is then at most 140 points high:  the window's
	//	480 less the controls, which take eight lines there, and at least 46 points below.  The line below, with
	//	the field's credit, takes as many lines as the credit needs at the window's width (layOutBars), so the
	//	view is less high for a long credit such as COSMOS-Web's.
	Check(NSEqualSizes([[c window] contentMinSize], NSMakeSize(480.0, 480.0)),
		[NSString stringWithFormat:@"the smallest window is 480 by 480 points (%@)", NSStringFromSize([[c window] contentMinSize])]);
	[[c window] setContentSize:[[c window] contentMinSize]];
	Check(NSEqualRects([v frame], [[c fieldView] bounds]) && NSWidth([v bounds]) == 480.0
	   && NSHeight([v bounds]) >= 60.0 && NSHeight([v bounds]) <= 140.0,
		[NSString stringWithFormat:@"the smallest window:  the card's view still fills the field's view (%@, the field's view %@)",
			NSStringFromRect([v frame]), NSStringFromRect([[c fieldView] frame])]);
	Check(NSMaxY([[c fieldView] frame]) == 480.0 - BarHeight(c) && NSMinY([[c fieldView] frame]) >= 46.0,
		[NSString stringWithFormat:@"there the field's view lies between the bars (%@)", NSStringFromRect([[c fieldView] frame])]);
	Check([v scrolls], @"there the card scrolls");
	theTitle = ([[[v cardView] subviews] count] > 0 ? (NSTextField *) [[v cardView] subviews][0] : nil);
	Check(theTitle != nil && NSWidth(OwnFrame(theTitle)) >= 380.0 && NSWidth(OwnFrame(theTitle)) <= 400.0,
		[NSString stringWithFormat:@"the text is 400 points wide, or less a scroll bar (%.0f)", NSWidth(OwnFrame(theTitle))]);
	CheckCardLayout(v, @"COSMOS-Web, refused, in the smallest window");
	CheckWindowLayout(c, @"the smallest window");
	theHit = HitInField(c, v, NSMakePoint(NSMinX([v cardRect]) + 6.0, NSMinY([v cardRect]) + 6.0));
	Check([theHit isDescendantOf:v], [NSString stringWithFormat:@"there the card's edge takes the scroll wheel (%@)", NSStringFromClass([theHit class])]);
	WritePicture(c, aPictures, @"deep-field-card-5-smallest-window.png");

	//	in a narrow and tall one the steps' texts are below their buttons
	GiveFieldView(c, 480.0, 900.0);
	theStep		= nil;
	theButton	= nil;
	for (NSView *theView in [[v cardView] subviews])
	{
		if (theButton == nil && [theView isKindOfClass:[NSButton class]])
			theButton = (NSButton *) theView;
		else
		if (theButton != nil && theStep == nil && [theView isKindOfClass:[NSTextField class]])
			theStep = (NSTextField *) theView;
	}
	Check( ! [v scrolls] && [v factor] > 1.0 && theButton != nil && theStep != nil && NSMinY(OwnFrame(theStep)) >= NSMaxY(OwnFrame(theButton))
	   && NSMinX(OwnFrame(theStep)) == NSMinX(OwnFrame(theButton)),
		[NSString stringWithFormat:@"in a narrow and tall window the first step's text is below its button (at %g percent)", 100.0*[v factor]]);
	CheckCardLayout(v, @"COSMOS-Web, refused, in a narrow and tall window");

	//	back in the larger one, in each size of buttons and letters
	GiveFieldView(c, 1000.0, 600.0);
	Check( ! [v scrolls], @"back in the larger window it doesn't scroll");
	CheckCardLayout(v, @"COSMOS-Web, refused, again");
	for (i = 0; i < 3; i++)
	{
		ChooseLookFactor(theFactors[i]);
		CheckCardLayout(v, [NSString stringWithFormat:@"COSMOS-Web, refused, %g percent chosen", 100.0*theFactors[i]]);
		CheckWindowLayout(c, [NSString stringWithFormat:@"with %g percent chosen", 100.0*theFactors[i]]);
	}

	//	a field's image hides the card
	[[c fieldView] setPyramid:[[DeepFieldPyramid alloc] initWithField:theCEERS imagePath:@"/nonexistent/CEERS_2023_full.png"
														  cacheFolder:NSTemporaryDirectory()]];
	Check([v isHidden], @"an image in the field's view hides the card");

	[c closeWindow];
	for (NSString *k in theKeys)
	{
		if (theSaved[k] != nil)
			[theDefaults setObject:theSaved[k] forKey:k];
		else
			[theDefaults removeObjectForKey:k];
	}
	[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];	//	(if anything made it)
}

#pragma mark the window comes to the front when it's asked for (since version 6.3.9)

static bool WaitFor(bool (^aCondition)(void), double aSeconds)
{
	//	Runs the run loop until aCondition holds, for at most aSeconds, and says whether it holds.
	NSDate	*theEnd	= [NSDate dateWithTimeIntervalSinceNow:aSeconds];

	while ( ! aCondition() && [theEnd timeIntervalSinceNow] > 0.0 )
		RunFor(0.05);
	return aCondition();
}

static bool IsInFrontOf(NSWindow *aWindow, NSWindow *anotherWindow)
{
	//	Whether both windows are among this program's windows on the screen, aWindow nearer the front.
	NSArray<NSNumber *>	*theNumbers	= [NSWindow windowNumbersWithOptions:0];	//	from the front
	NSUInteger			a			= [theNumbers indexOfObject:@([aWindow windowNumber])],
						b			= [theNumbers indexOfObject:@([anotherWindow windowNumber])];

	return a != NSNotFound && b != NSNotFound && a < b;
}

static void TestComingToFront(void)
{
	const NSRect				theScreens[2]	= {NSMakeRect(0.0, 0.0, 1440.0, 875.0), NSMakeRect(1440.0, 0.0, 1920.0, 1055.0)};
	NSUserDefaults				*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSArray<NSString *>			*theKeys		= @[@"DeepField.Field", @"DeepField.OpeningField", @"DeepField.ViewerMode", @"DeepField.ZoomSpeed"];
	NSMutableDictionary			*theSaved		= [NSMutableDictionary dictionary];
	DeepFieldLibrary			*theLibrary		= [DeepFieldLibrary sharedLibrary];
	NSString					*theFolder		= [NSTemporaryDirectory() stringByAppendingPathComponent:
													[NSString stringWithFormat:@"test-viewer-mode-front-%d", [[NSProcessInfo processInfo] processIdentifier]]];
	TestHost					*h				= [[TestHost alloc] init];
	DeepFieldWindowController	*c;
	DeepFieldDownloadsController	*d;
	NSWindow					*w,
								*theCover;
	NSWindowCollectionBehavior	b;

	printf("6.  The window comes to the front when it's asked for (since version 6.3.9)\n");

	//	The rule for a title bar that can be reached, on two screens side by side (their visible parts).
	Check(DeepFieldFrameIsReachable(NSMakeRect(100.0, 100.0, 600.0, 400.0), theScreens, 2), @"a window well within a screen can be reached");
	Check( ! DeepFieldFrameIsReachable(NSMakeRect(-30000.0, -30000.0, 600.0, 400.0), theScreens, 2), @"one far off every screen can't");
	Check( ! DeepFieldFrameIsReachable(NSMakeRect(100.0, 860.0, 600.0, 400.0), theScreens, 2), @"nor one whose title bar is above the screen's visible part");
	Check(DeepFieldFrameIsReachable(NSMakeRect(1340.0, 400.0, 600.0, 400.0), theScreens, 2), @"one across two screens can");
	Check(DeepFieldFrameIsReachable(NSMakeRect(1340.0, 400.0, 600.0, 400.0), theScreens, 1), @"and so can one with 100 points of its title bar on a screen");
	Check( ! DeepFieldFrameIsReachable(NSMakeRect(1360.0, 400.0, 600.0, 400.0), theScreens, 1), @"but not one with only 80 points there");
	Check(DeepFieldFrameIsReachable(NSMakeRect(1380.0, 400.0, 60.0, 400.0), theScreens, 1), @"a window 60 points wide, with its whole title bar on the screen, can");
	Check( ! DeepFieldFrameIsReachable(NSMakeRect(1390.0, 400.0, 60.0, 400.0), theScreens, 1), @"but not with 10 points of it off the screen");
	Check( ! DeepFieldFrameIsReachable(NSMakeRect(100.0, 100.0, 600.0, 400.0), theScreens, 0), @"and none can with no screen");

	if ([[NSScreen screens] count] == 0)
	{
		printf("    note:  this Mac has no screen, so the window wasn't shown and the checks that show it weren't made\n");
		return;
	}

	//	The window, shown.  Like a program in the menu bar's corner, this test may show windows.
	[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
	for (NSString *k in theKeys)
		if ([theDefaults objectForKey:k] != nil)
			theSaved[k] = [theDefaults objectForKey:k];
	for (NSString *k in theKeys)
		[theDefaults removeObjectForKey:k];
	[theLibrary setBundleFolder:[theFolder stringByAppendingPathComponent:@"Bundle"]];
	[theLibrary setDownloadFolder:[theFolder stringByAppendingPathComponent:@"Downloads"]];
	[theLibrary setCacheFolder:[theFolder stringByAppendingPathComponent:@"Prepared"]];
	[h setFieldOfView:0.5];
	[h setViewSize:NSMakeSize(480.0, 300.0)];
	c = [[DeepFieldWindowController alloc] initWithHost:h];
	w = [c window];
	Check( ! [c isInSight], @"the window isn't in sight before it's shown");
	[c showOrCloseWindow];
	Check([w isVisible] && ! [w isMiniaturized], @"asked for, it shows");
	Check(DeepFieldWindowIsReachable(w), [NSString stringWithFormat:@"with its title bar on a screen (%@)", NSStringFromRect([w frame])]);

	//	Wholly behind another window, it's brought to the front, not closed;  in sight, it's closed.
	if ( ! WaitFor(^bool{ return [c isInSight]; }, 5.0) )
		printf("    note:  this Mac's window server never said that the window was in sight (is its display off?), so the checks of a window behind another weren't made\n");
	else
	{
		theCover = [[NSWindow alloc] initWithContentRect:NSInsetRect([w frame], -60.0, -60.0) styleMask:NSWindowStyleMaskBorderless
												backing:NSBackingStoreBuffered defer:NO];
		[theCover setReleasedWhenClosed:NO];
		[theCover setBackgroundColor:[NSColor darkGrayColor]];
		[theCover orderFront:nil];
		Check(IsInFrontOf(theCover, w), @"another window in front of it");
		Check(WaitFor(^bool{ return ! [c isInSight]; }, 5.0), @"wholly behind that window, it isn't in sight");
		[c showOrCloseWindow];
		Check([w isVisible], @"then the Deep Field item doesn't close it");
		Check(IsInFrontOf(w, theCover), @"but brings it in front of the other window");
		Check(WaitFor(^bool{ return [c isInSight]; }, 5.0), @"where it's in sight");
		[c showOrCloseWindow];
		Check( ! [w isVisible], @"and in sight, the item closes it");
		[theCover orderOut:nil];
	}

	//	Minimized, it's brought back from the Dock.
	[c showWindow];
	[w miniaturize:nil];
	if ( ! WaitFor(^bool{ return [w isMiniaturized]; }, 5.0) )
		printf("    note:  this Mac didn't put the window in the Dock, so the checks of a minimized window weren't made\n");
	else
	{
		Check( ! [c isInSight], @"minimized, it isn't in sight");
		[c showOrCloseWindow];
		Check(WaitFor(^bool{ return ! [w isMiniaturized] && [w isVisible]; }, 5.0), @"and the Deep Field item brings it back from the Dock");
	}
	[c closeWindow];

	//	Off every screen, it's put back on one.
	[w setFrameOrigin:NSMakePoint(-30000.0, -30000.0)];
	Check( ! DeepFieldWindowIsReachable(w), @"moved off every screen while closed, its title bar can't be reached");
	[c showOrCloseWindow];
	Check([w isVisible] && DeepFieldWindowIsReachable(w),
		[NSString stringWithFormat:@"asked for again, it comes back onto a screen (%@)", NSStringFromRect([w frame])]);
	[c closeWindow];

	//	The Downloads window.
	d = [DeepFieldDownloadsController sharedController];
	b = [[d panel] collectionBehavior];
	Check((b & NSWindowCollectionBehaviorMoveToActiveSpace) != 0 && (b & NSWindowCollectionBehaviorFullScreenAuxiliary) != 0,
		@"the Downloads window comes to the desktop shown now, and may show over a main window that fills the screen");
	[d showWindow];
	Check([[d panel] isVisible] && DeepFieldWindowIsReachable([d panel]), @"asked for, it shows on a screen");
	[[d panel] setFrameOrigin:NSMakePoint(-30000.0, -30000.0)];
	[d showWindow];
	Check([[d panel] isVisible] && DeepFieldWindowIsReachable([d panel]),
		[NSString stringWithFormat:@"and asked for again when off every screen, it comes back onto one (%@)", NSStringFromRect([[d panel] frame])]);
	[[d panel] orderOut:nil];

	for (NSString *k in theKeys)
	{
		if (theSaved[k] != nil)
			[theDefaults setObject:theSaved[k] forKey:k];
		else
			[theDefaults removeObjectForKey:k];
	}
	[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];	//	(if anything made it)
}

#pragma mark the Deep Tiling panel steps aside for the Deep Field window (since version 6.3.11)

//	Stand-ins for the main window, the Deep Field window and the Deep Tiling panel, which never become the key
//	window by themselves:  the test says which window became key, as the window server would, by the notification
//	that the minder follows, so that a Mac where this program isn't the active one gives the same results.
@interface TestStandInWindow : NSWindow
@end
@implementation TestStandInWindow
- (BOOL)canBecomeKeyWindow	{ return NO; }
- (BOOL)canBecomeMainWindow	{ return NO; }
@end

@interface TestStandInPanel : NSPanel
@end
@implementation TestStandInPanel
- (BOOL)canBecomeKeyWindow	{ return NO; }
@end

static void BecameKey(NSWindow *aWindow)
{
	[[NSNotificationCenter defaultCenter] postNotificationName:NSWindowDidBecomeKeyNotification object:aWindow];
}

static NSString *ChoiceName(DeepFieldPanelChoice aChoice)
{
	return (aChoice == DeepFieldPanelHides ? @"hide" : aChoice == DeepFieldPanelGoesBehind ? @"behind" :
			aChoice == DeepFieldPanelStays ? @"stay" : @"?");
}

static void TestPanelStepsAside(void)
{
	NSUserDefaults			*theDefaults	= [NSUserDefaults standardUserDefaults];
	id						theSaved		= [theDefaults objectForKey:kPrefPanelWithField];
	NSWindowStyleMask		theStyle		= NSWindowStyleMaskTitled | NSWindowStyleMaskClosable;
	NSPanel					*thePanel,
							*theDownloads;
	NSWindow				*theMain,
							*theField;
	DeepFieldPanelMinder	*m;
	NSMenu					*theMenu;
	NSArray<NSMenuItem *>	*theItems;
	NSMenuItem				*theItem;
	unsigned int			i;

	printf("7.  The Deep Tiling panel steps aside for the Deep Field window (since version 6.3.11)\n");

	//	The setting, which the Window menu's submenu sets:  hide (at first), behind, or stay.
	[theDefaults removeObjectForKey:kPrefPanelWithField];
	Check(DeepFieldPanelChoiceSetting() == DeepFieldPanelHides, @"at first the panel hides while the Deep Field window is in front");
	for (DeepFieldPanelChoice c = DeepFieldPanelHides; c <= DeepFieldPanelStays; c++)
	{
		DeepFieldSetPanelChoice(c);
		Check(DeepFieldPanelChoiceSetting() == c, [NSString stringWithFormat:@"the setting %@ is kept", ChoiceName(c)]);
	}
	[theDefaults setObject:@"something else" forKey:kPrefPanelWithField];
	Check(DeepFieldPanelChoiceSetting() == DeepFieldPanelHides, @"a setting that isn't one of the three reads as hide");

	//	The submenu:  its three items, the chosen one checked, and a choice made from it.
	theMenu = [[NSMenu alloc] initWithTitle:@"When the Deep Field Window Is in Front"];
	[DeepFieldPanelMinder addItemsToMenu:theMenu];
	theItems = [theMenu itemArray];
	Check([theItems count] == 3, [NSString stringWithFormat:@"the submenu has three items:  %lu", (unsigned long) [theItems count]]);
	if ([theItems count] == 3)
	{
		Check([[theItems[0] title] isEqualToString:@"Hide the Deep Tiling Panel"]
		   && [[theItems[1] title] isEqualToString:@"Put the Deep Tiling Panel Behind It"]
		   && [[theItems[2] title] isEqualToString:@"Keep the Deep Tiling Panel in Front"],
			[NSString stringWithFormat:@"its items' titles:  %@", [[theItems valueForKey:@"title"] componentsJoinedByString:@" | "]]);
		for (i = 0; i < 3; i++)
		{
			theItem = theItems[i];
			Check([[theItem keyEquivalent] length] == 0 && [[theItem explanation] length] > 0 && [theItem toolTip] == nil
			   && [theItem tag] == (NSInteger) (DeepFieldPanelHides + i),
				[NSString stringWithFormat:@"the item \"%@\":  no key, a hover explanation (and no tooltip of macOS's), the tag of its choice", [theItem title]]);
		}
		DeepFieldSetPanelChoice(DeepFieldPanelGoesBehind);
		[theMenu update];
		Check([theItems[0] state] == NSControlStateValueOff && [theItems[1] state] == NSControlStateValueOn
		   && [theItems[2] state] == NSControlStateValueOff && [theItems[1] isEnabled],
			@"the chosen item is checked, and the others aren't");
		theItem = theItems[2];
		Check([NSApp sendAction:[theItem action] to:[theItem target] from:theItem] && DeepFieldPanelChoiceSetting() == DeepFieldPanelStays,
			@"choosing an item sets its choice");
		[theMenu update];
		Check([theItems[1] state] == NSControlStateValueOff && [theItems[2] state] == NSControlStateValueOn, @"and checks it instead");
	}

	//	The Downloads window doesn't float over the program's other windows any more.
	theDownloads = [[DeepFieldDownloadsController sharedController] panel];
	Check( ! [theDownloads isFloatingPanel] && ([theDownloads styleMask] & NSWindowStyleMaskUtilityWindow) == 0
	   && ! [theDownloads hidesOnDeactivate] && [theDownloads level] == NSNormalWindowLevel,
		@"the Downloads window is a window like the program's others:  it doesn't float or hide when the program isn't active");

	if ([[NSScreen screens] count] == 0)
	{
		printf("    note:  this Mac has no screen, so the panel wasn't shown and the checks that show it weren't made\n");
		[theDefaults removeObjectForKey:kPrefPanelWithField];
		if (theSaved != nil)
			[theDefaults setObject:theSaved forKey:kPrefPanelWithField];
		return;
	}

	//	The three windows, shown, the panel floating over the others as the Deep Tiling panel does.
	[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
	theMain		= [[TestStandInWindow alloc] initWithContentRect:NSMakeRect(100.0, 100.0, 640.0, 420.0) styleMask:theStyle
													backing:NSBackingStoreBuffered defer:NO];
	theField	= [[TestStandInWindow alloc] initWithContentRect:NSMakeRect(300.0, 160.0, 640.0, 420.0) styleMask:(theStyle | NSWindowStyleMaskMiniaturizable)
													backing:NSBackingStoreBuffered defer:NO];
	thePanel	= [[TestStandInPanel alloc] initWithContentRect:NSMakeRect(500.0, 220.0, 260.0, 360.0)
													styleMask:(theStyle | NSWindowStyleMaskUtilityWindow)
													backing:NSBackingStoreBuffered defer:NO];
	for (NSWindow *w in @[theMain, theField, thePanel])
	{
		[w setReleasedWhenClosed:NO];
		[w setHidesOnDeactivate:NO];
	}
	[thePanel setFloatingPanel:YES];
	[theMain orderFront:nil];
	[theField orderFront:nil];
	[thePanel orderFront:nil];
	m = [[DeepFieldPanelMinder alloc] initWithPanel:thePanel mainWindow:theMain];
	[m setFieldWindow:theField];
	Check([thePanel isVisible] && [thePanel isFloatingPanel] && IsInFrontOf(thePanel, theField), @"at first the panel floats over the Deep Field window");

	//	hide:  it hides while the Deep Field window is in front, and comes back when the main window is.
	DeepFieldSetPanelChoice(DeepFieldPanelHides);
	BecameKey(theField);
	Check( ! [thePanel isVisible] && [m panelSteppedAside], @"hide:  the Deep Field window in front, the panel hides");
	BecameKey(theField);
	Check( ! [thePanel isVisible] && [m panelSteppedAside], @"hide:  and stays hidden while it's in front");
	BecameKey(theMain);
	Check([thePanel isVisible] && ! [m panelSteppedAside] && [thePanel isFloatingPanel] && ! [thePanel isKeyWindow],
		@"hide:  the main window in front, the panel is back, floating, and doesn't take the keys");

	//	behind:  it goes behind the Deep Field window, and doesn't float meanwhile.
	DeepFieldSetPanelChoice(DeepFieldPanelGoesBehind);
	Check([thePanel isVisible] && ! [m panelSteppedAside], @"behind:  a change of the setting leaves the panel as it was");
	BecameKey(theField);
	Check([thePanel isVisible] && ! [thePanel isFloatingPanel] && [m panelSteppedAside], @"behind:  the Deep Field window in front, the panel stays shown but doesn't float");
	Check(IsInFrontOf(theField, thePanel), @"behind:  and it's behind the Deep Field window");
	BecameKey(theMain);
	Check([thePanel isVisible] && [thePanel isFloatingPanel] && ! [m panelSteppedAside] && IsInFrontOf(thePanel, theField),
		@"behind:  the main window in front, the panel floats in front again");

	//	stay:  as up to version 6.3.10.
	DeepFieldSetPanelChoice(DeepFieldPanelStays);
	BecameKey(theField);
	Check([thePanel isVisible] && [thePanel isFloatingPanel] && ! [m panelSteppedAside] && IsInFrontOf(thePanel, theField),
		@"stay:  the panel stays in front of the Deep Field window");
	BecameKey(theMain);
	Check([thePanel isVisible] && [thePanel isFloatingPanel], @"stay:  and in front of the main window");

	//	A panel that the user hid stays hidden:  it doesn't step aside, and doesn't come back by itself.
	DeepFieldSetPanelChoice(DeepFieldPanelHides);
	[thePanel orderOut:nil];
	[m panelToggledByUser];
	BecameKey(theField);
	Check( ! [m panelSteppedAside], @"a panel that the user hid doesn't step aside");
	BecameKey(theMain);
	Check( ! [thePanel isVisible], @"and doesn't come back when the main window is in front");

	//	Command-D while the panel is aside:  it's the user's again.
	[thePanel orderFront:nil];
	[m panelToggledByUser];
	BecameKey(theField);
	Check( ! [thePanel isVisible] && [m panelSteppedAside], @"shown again by the user, the panel hides for the Deep Field window");
	[thePanel orderFront:nil];			//	Command-D shows it...
	[m panelToggledByUser];
	Check( ! [m panelSteppedAside], @"Command-D while it's hidden for the Deep Field window makes it the user's again");
	[thePanel orderOut:nil];			//	...and hides it again
	[m panelToggledByUser];
	BecameKey(theMain);
	Check( ! [thePanel isVisible], @"then hidden by the user, it doesn't come back with the main window");
	DeepFieldSetPanelChoice(DeepFieldPanelGoesBehind);
	[thePanel orderFront:nil];
	[m panelToggledByUser];
	BecameKey(theField);
	Check( ! [thePanel isFloatingPanel] && [m panelSteppedAside], @"behind:  aside again");
	[m panelToggledByUser];
	Check([thePanel isFloatingPanel] && ! [m panelSteppedAside], @"behind:  Command-D while it's behind makes it float again, and the user's");

	//	A change of the setting while the panel is aside puts it back first.
	DeepFieldSetPanelChoice(DeepFieldPanelHides);
	BecameKey(theMain);
	BecameKey(theField);
	Check( ! [thePanel isVisible] && [m panelSteppedAside], @"hide:  aside");
	DeepFieldSetPanelChoice(DeepFieldPanelStays);
	Check([thePanel isVisible] && [thePanel isFloatingPanel] && ! [m panelSteppedAside], @"changed to stay while hidden, the panel comes back at once");
	DeepFieldSetPanelChoice(DeepFieldPanelGoesBehind);
	BecameKey(theField);
	Check(! [thePanel isFloatingPanel] && [m panelSteppedAside], @"behind:  aside");
	DeepFieldSetPanelChoice(DeepFieldPanelHides);
	Check([thePanel isVisible] && [thePanel isFloatingPanel] && ! [m panelSteppedAside], @"changed to hide while behind, the panel floats again at once");

	//	Other windows' turns in front change nothing.
	BecameKey(theDownloads);
	Check([thePanel isVisible] && ! [m panelSteppedAside], @"another window in front changes nothing");

	//	Since version 6.3.18:  the Deep Field window closes, or goes into the Dock, while another window is in front of it,
	//	which stays there.  The panel comes back all the same.
	for (DeepFieldPanelChoice c = DeepFieldPanelHides; c <= DeepFieldPanelGoesBehind; c++)
	{
		DeepFieldSetPanelChoice(c);
		[theField orderFront:nil];
		BecameKey(theField);
		BecameKey(theDownloads);
		Check([m panelSteppedAside], [NSString stringWithFormat:@"%@:  aside once more, also with another window in front of the Deep Field window", ChoiceName(c)]);
		[theField close];
		Check(WaitFor(^bool{ return ! [m panelSteppedAside]; }, 2.0) && [thePanel isVisible] && [thePanel isFloatingPanel] && ! [thePanel isKeyWindow],
			[NSString stringWithFormat:@"%@:  the Deep Field window closed behind that one, the panel is back, floating, and doesn't take the keys", ChoiceName(c)]);
	}
	DeepFieldSetPanelChoice(DeepFieldPanelHides);
	[theField orderFront:nil];
	BecameKey(theField);
	[theDownloads close];
	RunFor(0.2);
	Check( ! [thePanel isVisible] && [m panelSteppedAside], @"hide:  another window's closing doesn't bring it back");
	[theField close];
	[theField orderFront:nil];
	RunFor(0.2);
	Check( ! [thePanel isVisible] && [m panelSteppedAside], @"hide:  a Deep Field window that is there again at once keeps it aside");
	[theField miniaturize:nil];
	if ( ! WaitFor(^bool{ return [theField isMiniaturized]; }, 5.0) )
		printf("    note:  this Mac didn't put the window in the Dock, so the check of a minimized Deep Field window wasn't made\n");
	else
	{
		Check(WaitFor(^bool{ return ! [m panelSteppedAside]; }, 2.0) && [thePanel isVisible], @"hide:  the Deep Field window in the Dock, the panel is back");
		[theField deminiaturize:nil];
		(void) WaitFor(^bool{ return ! [theField isMiniaturized] && [theField isVisible]; }, 5.0);
	}
	[thePanel orderOut:nil];
	[m panelToggledByUser];
	BecameKey(theField);
	[theField close];
	RunFor(0.2);
	Check( ! [thePanel isVisible], @"a panel that the user hid doesn't come back when the Deep Field window closes");
	[theField orderFront:nil];
	[thePanel orderFront:nil];
	[m panelToggledByUser];
	BecameKey(theField);
	Check([m panelSteppedAside], @"hide:  aside, before the main window goes");
	[theMain orderOut:nil];
	[theField close];
	RunFor(0.2);
	Check( ! [thePanel isVisible], @"and without the main window it doesn't come back either");

	m = nil;
	for (NSWindow *w in @[thePanel, theField, theMain])
		[w orderOut:nil];
	[theDefaults removeObjectForKey:kPrefPanelWithField];
	if (theSaved != nil)
		[theDefaults setObject:theSaved forKey:kPrefPanelWithField];
}

#pragma mark the main view's synthetic field (since version 6.3.13)

//	A main window with the synthetic deep field's methods, which notes what the window asks of it.
@interface TestSyntheticHost : TestHost
@property (nonatomic)	bool			shows,			//	the main view shows a synthetic field
										refuses,		//	and won't, or won't stop (as when the user cancels)
										beside,			//	since version 6.3.15:  Side by Side is on,
										showedBefore,	//		whether the field showed before it was,
										settingsShow;	//		and the synthetic field's settings show
@property (nonatomic)	unsigned int	sideBySides,	//	how often each was asked for
										newFields,
										settings,
										matches,
										fieldCommands,
										besideCommands;
@property (nonatomic)	double			brightness,		//	as last set
										logStretch;
- (void)commandSyntheticField:(id)sender;
- (void)commandBesideRealField:(id)sender;
@end

@implementation TestSyntheticHost
- (bool)deepFieldSyntheticFieldShows			{ return _shows; }
- (void)deepFieldShowSyntheticField:(bool)aFlag	{ if ( ! _refuses ) _shows = aFlag; }
- (bool)deepFieldSideBySideShows				{ return _beside; }
- (void)deepFieldShowSideBySide:(bool)aFlag
{
	_sideBySides++;
	if (aFlag && ! _beside)
		_showedBefore = _shows;
	_shows	= (aFlag ? true : _showedBefore);
	_beside	= aFlag;
}
- (void)deepFieldNewSyntheticField				{ _newFields++; }
- (bool)deepFieldSyntheticSettingsShow					{ return _settingsShow; }
- (void)deepFieldShowSyntheticSettings:(bool)aFlag		{ _settings++;  _settingsShow = aFlag; }
- (void)deepFieldSetBrightness:(double)aBrightness logStretch:(double)aLogStretch
{
	_matches++;
	_brightness	= aBrightness;
	_logStretch	= aLogStretch;
}
- (void)commandSyntheticField:(id)sender		{ (void) sender;  _fieldCommands++; }
- (void)commandBesideRealField:(id)sender		{ (void) sender;  _besideCommands++; }
- (BOOL)validateMenuItem:(NSMenuItem *)anItem
{
	[anItem setState:(_shows ? NSControlStateValueOn : NSControlStateValueOff)];
	return [anItem action] == @selector(commandSyntheticField:);
}
@end

static NSButton *ButtonTitled(DeepFieldWindowController *c, NSString *aTitle)
{
	for (NSView *theView in [[c bar] subviews])
		if ([theView isKindOfClass:[NSButton class]] && [[(NSButton *) theView title] isEqualToString:aTitle])
			return (NSButton *) theView;
	return nil;
}

static NSSlider *StretchSlider(DeepFieldWindowController *c, double aLeast)
{
	//	The brightness slider, whose least value is DEEP_FIELD_MIN_BRIGHTNESS, or the stretch's, 0
	for (NSView *theView in [[c bar] subviews])
		if ([theView isKindOfClass:[NSSlider class]] && [(NSSlider *) theView action] == NSSelectorFromString(@"stretchChanged:")
		 && [(NSSlider *) theView minValue] == aLeast)
			return (NSSlider *) theView;
	return nil;
}

static void MoveSlider(NSSlider *aSlider, double aValue)
{
	[aSlider setDoubleValue:aValue];
	[aSlider sendAction:[aSlider action] to:[aSlider target]];
}

static NSMutableArray<NSView *> *TopBarViews(DeepFieldWindowController *c)	//	the controls and labels above the field
{
	NSMutableArray<NSView *>	*theViews	= [NSMutableArray array];

	for (NSView *theView in [[c bar] subviews])
		if ( ! [theView isHidden] )
			[theViews addObject:theView];
	return theViews;
}

static void CheckTopBar(DeepFieldWindowController *c)
{
	//	The controls above the field:  each has room for its name, none covers another, and the bar lies within
	//	the window and above the field's view.
	NSMutableArray<NSView *>	*theViews	= TopBarViews(c);

	Check([theViews count] >= 20, [NSString stringWithFormat:@"%lu controls and labels above the field", (unsigned long) [theViews count]]);
	CheckWindowLayout(c, [NSString stringWithFormat:@"a window of %@", NSStringFromSize([[[c window] contentView] bounds].size)]);
}

static void CheckNarrowWindows(DeepFieldWindowController *c, NSString *aPictures)
{
	//	Since version 6.3.15:  from the narrowest window to a wide one, each control is there and whole.  What
	//	has no room in its row goes on in another line, and the order in which they're read stays the same.  A
	//	label stays just left of its slider.  Since version 6.3.18 they show as large as the user chose, or smaller
	//	where they would take more than 45 percent of the window's height:  the wider the window, the larger, and
	//	at the same size the lines never get more.
	NSArray<NSString *>			*theWideOnes;
	NSMutableArray<NSView *>	*theViews;
	NSMutableArray<NSString *>	*theProblems	= [NSMutableArray array],
								*theOnes;
	NSMutableString				*theHeights		= [NSMutableString string];
	const NSSize				theOldSize		= [[[c window] contentView] bounds].size;
	double						theWidth,
								theBarHeight,
								theFactor,
								theLastHeight	= 0.0,
								theLastFactor	= 0.0;
	NSUInteger					theNumViews,
								i;
	bool						theLabelFlag	= true;
	NSArray<NSView *>			*(^InReadingOrder)(NSArray<NSView *> *)	= ^NSArray<NSView *> *(NSArray<NSView *> *someViews)
	{
		//	from the top down, and from left to right among those whose middles are less than 12 points apart
		return [someViews sortedArrayUsingComparator:^NSComparisonResult(NSView *a, NSView *b)
		{
			const double	theDrop	= NSMidY(OwnFrame(b)) - NSMidY(OwnFrame(a)),
							theStep	= NSMinX(OwnFrame(a)) - NSMinX(OwnFrame(b));

			if (fabs(theDrop) >= 12.0)
				return (theDrop < 0.0 ? NSOrderedAscending : NSOrderedDescending);
			return (theStep < 0.0 ? NSOrderedAscending : theStep > 0.0 ? NSOrderedDescending : NSOrderedSame);
		}];
	};
	NSArray<NSString *>			*(^NamesOf)(NSArray<NSView *> *)	= ^NSArray<NSString *> *(NSArray<NSView *> *someViews)
	{
		NSMutableArray<NSString *>	*theNames	= [NSMutableArray array];

		for (NSView *theView in someViews)
			[theNames addObject:[NSString stringWithFormat:@"%p", (void *) theView]];
		return theNames;
	};

	[[c window] setContentSize:NSMakeSize(1200.0, 700.0)];
	theViews	= TopBarViews(c);
	theNumViews	= [theViews count];
	theWideOnes	= NamesOf(InReadingOrder(theViews));
	for (theWidth = 480.0; theWidth <= 1200.0; theWidth += 5.0)
	{
		[[c window] setContentSize:NSMakeSize(theWidth, 700.0)];
		theViews		= TopBarViews(c);
		theBarHeight	= BarHeight(c);
		theFactor		= BarFactor(c);
		theOnes			= [LayoutProblems([[c window] contentView]) mutableCopy];
		if ([theViews count] != theNumViews)
			[theOnes addObject:[NSString stringWithFormat:@"%lu of %lu controls", (unsigned long) [theViews count], (unsigned long) theNumViews]];
		if ( ! [NamesOf(InReadingOrder(theViews)) isEqualToArray:theWideOnes])
			[theOnes addObject:@"another order"];
		if (theBarHeight != 700.0 - NSMaxY([[c fieldView] frame]))
			[theOnes addObject:[NSString stringWithFormat:@"the bar is %g points high, and the field's view begins at %g", theBarHeight, 700.0 - NSMaxY([[c fieldView] frame])]];
		if (theFactor < theLastFactor || (theFactor == theLastFactor && theBarHeight > theLastHeight) || theFactor > ChosenLookFactor()
		 || (theFactor >= 1.0 && theBarHeight > 0.45 * 700.0))
			[theOnes addObject:[NSString stringWithFormat:@"%g points high at %g percent, after %g at %g", theBarHeight, 100.0*theFactor, theLastHeight, 100.0*theLastFactor]];
		if (theBarHeight != theLastHeight || theFactor != theLastFactor)
			[theHeights appendFormat:@"%s%g at %g percent from %g on", ([theHeights length] > 0 ? ", " : ""), theBarHeight, 100.0*theFactor, theWidth];
		theLastHeight	= theBarHeight;
		theLastFactor	= theFactor;
		for (NSView *theView in theViews)
			if ([theView isKindOfClass:[NSTextField class]] && [[(NSTextField *) theView stringValue] hasSuffix:@":"])
			{
				theLabelFlag = false;
				for (NSView *theSlider in theViews)
					if ([theSlider isKindOfClass:[NSSlider class]] && fabs(NSMidY(OwnFrame(theSlider)) - NSMidY(OwnFrame(theView))) < 2.0
					 && NSMinX(OwnFrame(theSlider)) >= NSMaxX(OwnFrame(theView)) && NSMinX(OwnFrame(theSlider)) < NSMaxX(OwnFrame(theView)) + 8.0)
						theLabelFlag = true;
				if ( ! theLabelFlag )
					[theOnes addObject:[NSString stringWithFormat:@"\"%@\" without its slider", [(NSTextField *) theView stringValue]]];
			}
		for (i = 0; i < [theOnes count] && [theProblems count] < 8; i++)
			[theProblems addObject:[NSString stringWithFormat:@"%g wide:  %@", theWidth, theOnes[i]]];
	}
	Check([theProblems count] == 0, [NSString stringWithFormat:@"in windows 480 to 1200 points wide each control is whole, in the same order "
		@"and with its label (%@)", [theProblems componentsJoinedByString:@";  "]]);
	Check(theLastFactor == ChosenLookFactor(), [NSString stringWithFormat:@"and in the widest they show in the size chosen;  the controls are %@", theHeights]);
	printf("    in a window 700 points high the controls are %s\n", [theHeights UTF8String]);
	[[c window] setContentSize:NSMakeSize(512.0, 600.0)];	//	(half of a small screen)
	CheckTopBar(c);
	WritePicture(c, aPictures, @"deep-field-narrow.png");
	[[c window] setContentSize:theOldSize];
}

static void TestSyntheticRow(NSString *aPictures)
{
	NSUserDefaults				*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSArray<NSString *>			*theKeys		= @[@"DeepField.Field", @"DeepField.OpeningField", @"DeepField.ViewerMode", @"DeepField.ZoomSpeed",
													@"DeepField.Brightness", @"DeepField.LogStretch"];
	NSArray<NSString *>			*theTitles		= @[@"Synthetic field in the main view", @"Side by Side", @"New Field", @"Settings\u2026"];
	NSMutableDictionary			*theSaved		= [NSMutableDictionary dictionary];
	NSFileManager				*theManager		= [NSFileManager defaultManager];
	DeepFieldLibrary			*theLibrary		= [DeepFieldLibrary sharedLibrary];
	NSString					*theFolder		= [NSTemporaryDirectory() stringByAppendingPathComponent:
													[NSString stringWithFormat:@"test-viewer-mode-synthetic-%d", [[NSProcessInfo processInfo] processIdentifier]]],
								*theFirst;
	TestHost					*h				= [[TestHost alloc] init];
	TestSyntheticHost			*h2				= [[TestSyntheticHost alloc] init];
	DeepFieldWindowController	*c;
	NSButton					*theBox,
								*theBeside,
								*theNew,
								*theSettings,
								*theReset;
	NSSlider					*theBrightness,
								*theStretch;
	NSMenuItem					*theItem,
								*theBesideItem;
	const DeepFieldInfo			*theHUDF		= DeepFieldWithKey(@"HUDF_2004");
	unsigned int				theMatches;

	printf("8.  The row for the main view's synthetic deep field (since version 6.3.13)\n");
	for (NSString *k in theKeys)
	{
		if ([theDefaults objectForKey:k] != nil)
			theSaved[k] = [theDefaults objectForKey:k];
		[theDefaults removeObjectForKey:k];
	}
	[theLibrary setBundleFolder:[theFolder stringByAppendingPathComponent:@"Bundle"]];
	[theLibrary setDownloadFolder:[theFolder stringByAppendingPathComponent:@"Downloads"]];
	[theLibrary setCacheFolder:[theFolder stringByAppendingPathComponent:@"Prepared"]];
	theItem			= [[NSMenuItem alloc] initWithTitle:@"Synthetic Deep Field" action:@selector(commandSyntheticField:) keyEquivalent:@""];
	theBesideItem	= [[NSMenuItem alloc] initWithTitle:@"Deep Fields Side by Side" action:@selector(commandBesideRealField:) keyEquivalent:@""];

	//	With a main window that has no synthetic field, the row is there, dimmed.
	[h setFieldOfView:0.5];
	[h setViewSize:NSMakeSize(1000.0, 700.0)];
	c = [[DeepFieldWindowController alloc] initWithHost:h];
	for (NSString *theTitle in theTitles)
		Check(ButtonTitled(c, theTitle) != nil && ! [ButtonTitled(c, theTitle) isEnabled]
		   && Says(ButtonTitled(c, theTitle), @" Now dimmed, because there is no main view."),
			[NSString stringWithFormat:@"with a main window that has no synthetic field, \"%@\" is there, dimmed, and says why", theTitle]);
	Check([ButtonTitled(c, theTitles[0]) state] == NSControlStateValueOff, @"and its checkbox isn't checked");
	Check( ! [(id) c validateMenuItem:theItem] && ! [(id) c validateMenuItem:theBesideItem], @"and the two menu commands are dimmed");
	[NSApp sendAction:@selector(commandSyntheticField:) to:c from:theItem];		//	(does nothing)
	[NSApp sendAction:@selector(commandBesideRealField:) to:c from:theBesideItem];
	MoveSlider(StretchSlider(c, DEEP_FIELD_MIN_BRIGHTNESS), 1.0);
	Check([[c fieldView] brightness] == 1.0, @"there the sliders set this window's picture alone");
	MoveSlider(StretchSlider(c, DEEP_FIELD_MIN_BRIGHTNESS), 0.0);
	[c closeWindow];

	//	With one that has it.
	[h2 setFieldOfView:0.5];
	[h2 setViewSize:NSMakeSize(1000.0, 700.0)];
	c = [[DeepFieldWindowController alloc] initWithHost:h2];
	theBox			= ButtonTitled(c, theTitles[0]);
	theBeside		= ButtonTitled(c, theTitles[1]);
	theNew			= ButtonTitled(c, theTitles[2]);
	theSettings		= ButtonTitled(c, theTitles[3]);
	theReset		= ButtonTitled(c, @"Original Look");	//	(until version 6.3.14 "As in the File")
	theBrightness	= StretchSlider(c, DEEP_FIELD_MIN_BRIGHTNESS);
	theStretch		= StretchSlider(c, 0.0);
	Check(theBox != nil && theBeside != nil && theNew != nil && theSettings != nil && theReset != nil && theBrightness != nil && theStretch != nil,
		@"the row's four controls, the two sliders and Original Look are in the window");
	if (theBox == nil || theBeside == nil || theNew == nil || theSettings == nil || theReset == nil || theBrightness == nil || theStretch == nil)
		return;
	for (NSButton *b in @[theBox, theBeside, theNew, theSettings])
		Check([[b explanation] length] > 0 && [b toolTip] == nil && [[b font] pointSize] >= [NSFont systemFontSize],
			[NSString stringWithFormat:@"\"%@\" has a hover explanation, and type of the regular size (%.0f points)", [b title], [[b font] pointSize]]);
	CheckTopBar(c);
	WritePicture(c, aPictures, @"deep-field-synthetic-row-1.png");
	Check([theBox isEnabled] && [theBox state] == NSControlStateValueOff && [theBeside isEnabled] && [theSettings isEnabled] && ! [theNew isEnabled],
		@"while no synthetic field shows:  the checkbox is empty, and only New Field is dimmed");
	Check(Says(theNew, @" Now dimmed, because the main view shows no synthetic field."), @"which its explanation says");

	MoveSlider(theBrightness, 1.5);
	MoveSlider(theStretch, 0.25);
	Check([h2 matches] == 0 && [[c fieldView] brightness] == 1.5 && [[c fieldView] logStretch] == 0.25,
		@"then the sliders leave the main view as it is");
	[theBox performClick:nil];
	Check([h2 shows] && [theBox state] == NSControlStateValueOn && [theNew isEnabled], @"the checkbox shows a synthetic field, and New Field can be pressed");
	Check([h2 matches] >= 1 && [h2 brightness] == 1.5 && [h2 logStretch] == 0.25,
		[NSString stringWithFormat:@"with this window's brightness and stretch (%.3f, %.3f)", [h2 brightness], [h2 logStretch]]);
	theMatches = [h2 matches];
	MoveSlider(theBrightness, -0.75);
	Check([h2 matches] > theMatches && [h2 brightness] == -0.75 && [h2 logStretch] == 0.25, @"now the brightness slider sets the main view's too");
	theMatches = [h2 matches];
	MoveSlider(theStretch, 0.5);
	Check([h2 matches] > theMatches && [h2 brightness] == -0.75 && [h2 logStretch] == 0.5, @"and so does the stretch's");
	theMatches = [h2 matches];
	[theReset performClick:nil];
	Check([h2 matches] > theMatches && [h2 brightness] == 0.0 && [h2 logStretch] == 0.0 && [[c fieldView] brightness] == 0.0,
		@"and Original Look sets both back, in both");
	[theNew performClick:nil];
	Check([h2 newFields] == 1 && [h2 shows], @"New Field asks for another field");
	[theSettings performClick:nil];
	Check([h2 settings] == 1 && [h2 settingsShow] && IsOn(theSettings) && [[theSettings title] isEqualToString:theTitles[3]],
		@"Settings\u2026 asks for the settings, and is on while they show");
	CheckTopBar(c);
	WritePicture(c, aPictures, @"deep-field-synthetic-row-2.png");

	//	Changed in the main window, the row follows (at the window's timer, ten times a second).
	[h2 setShows:false];
	[NSApp sendAction:NSSelectorFromString(@"timerFired:") to:c from:nil];
	Check([theBox state] == NSControlStateValueOff && ! [theNew isEnabled], @"turned off in the main window, the checkbox empties");
	[h2 setRefuses:true];
	theMatches = [h2 matches];
	[theBox performClick:nil];
	Check( ! [h2 shows] && [theBox state] == NSControlStateValueOff && ! [theNew isEnabled] && [h2 matches] == theMatches,
		@"when the main window can't show it, the checkbox stays empty");
	[h2 setRefuses:false];
	[theBeside performClick:nil];
	Check([h2 sideBySides] == 1 && [theBox state] == NSControlStateValueOn && [theNew isEnabled], @"Side by Side asks for both, and the checkbox follows");

	//	Since version 6.3.15 Side by Side and Settings are on/off buttons.
	Check([h2 beside] && IsOn(theBeside) && [[theBeside title] isEqualToString:@"End Side by Side"] && Says(theBeside, @"as they were before"),
		@"it's on now, and its name and its explanation say that it ends the comparison");
	CheckTopBar(c);
	WritePicture(c, aPictures, @"deep-field-side-by-side-on.png");
	[theBeside performClick:nil];
	Check([h2 sideBySides] == 2 && ! [h2 beside] && ! [h2 shows] && ! IsOn(theBeside) && [[theBeside title] isEqualToString:theTitles[1]]
	   && [theBox state] == NSControlStateValueOff && ! [theNew isEnabled],
		@"pressed again, it asks for how everything was before, and is off");
	[theSettings performClick:nil];
	Check([h2 settings] == 2 && ! [h2 settingsShow] && ! IsOn(theSettings), @"Settings\u2026 pressed again puts them away, and is off");
	[h2 setSettingsShow:true];
	[h2 setBeside:true];
	[NSApp sendAction:NSSelectorFromString(@"timerFired:") to:c from:nil];
	Check(IsOn(theSettings) && IsOn(theBeside) && [[theBeside title] isEqualToString:@"End Side by Side"],
		@"turned on in the main window, both buttons are on here too");
	[h2 setSettingsShow:false];
	[h2 setBeside:false];
	[NSApp sendAction:NSSelectorFromString(@"timerFired:") to:c from:nil];
	Check( ! IsOn(theSettings) && ! IsOn(theBeside) && [[theBeside title] isEqualToString:theTitles[1]], @"and off");
	[theBox performClick:nil];
	Check([h2 shows] && [theBox state] == NSControlStateValueOn, @"the checkbox shows the field");
	[theBox performClick:nil];
	Check( ! [h2 shows] && [theBox state] == NSControlStateValueOff && ! [theNew isEnabled], @"and hides it again");

	//	The two commands go on to the main window, which says how their items look.
	[NSApp sendAction:@selector(commandSyntheticField:) to:c from:theItem];
	[NSApp sendAction:@selector(commandBesideRealField:) to:c from:theBesideItem];
	Check([h2 fieldCommands] == 1 && [h2 besideCommands] == 1, @"the two menu commands go on to the main window");
	Check([(id) c validateMenuItem:theItem] && [theItem state] == NSControlStateValueOff && ! [(id) c validateMenuItem:theBesideItem],
		@"which says whether they are dimmed");
	[h2 setShows:true];
	Check([(id) c validateMenuItem:theItem] && [theItem state] == NSControlStateValueOn, @"and checked");

	//	The field to open on beside the synthetic one:  not one that isn't on this Mac, nor over a pinned
	//	one, nor in a window that's open already.
	Check([c field] != NULL && theHUDF != NULL, @"the window has a field, and the Ultra Deep Field is in the table");
	if ([c field] == NULL || theHUDF == NULL)
		return;
	theFirst = @([c field]->itsKey);
	[c openOnFieldWithKey:@"HUDF_2004"];
	Check([theFirst isEqualToString:@([c field]->itsKey)] && ! [theFirst isEqualToString:@"HUDF_2004"],
		[NSString stringWithFormat:@"a field that isn't on this Mac isn't opened (%s)", [c field]->itsKey]);
	(void) [theManager createDirectoryAtPath:[theLibrary bundleFolder] withIntermediateDirectories:YES attributes:nil error:NULL];
	Check([[@"a stand-in, not an image" dataUsingEncoding:NSUTF8StringEncoding]
				writeToFile:[[theLibrary bundleFolder] stringByAppendingPathComponent:@(theHUDF->itsFile)] atomically:YES],
		@"a stand-in for the Ultra Deep Field's file");
	[theDefaults setObject:theFirst forKey:@"DeepField.OpeningField"];
	[c openOnFieldWithKey:@"HUDF_2004"];
	Check([theFirst isEqualToString:@([c field]->itsKey)], @"nor one in place of the field that the window always opens on");
	[theDefaults removeObjectForKey:@"DeepField.OpeningField"];
	[c openOnFieldWithKey:@"HUDF_2004"];
	Check([c field] == theHUDF, [NSString stringWithFormat:@"otherwise the window opens on it (%s)", [c field]->itsKey]);
	[c openOnFieldWithKey:@"no such field"];
	Check([c field] == theHUDF, @"a key that no field has changes nothing");
	if ([[NSScreen screens] count] > 0)
	{
		[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
		[c chooseFieldWithKey:theFirst];
		[c showWindow];
		[c openOnFieldWithKey:@"HUDF_2004"];
		Check([theFirst isEqualToString:@([c field]->itsKey)], @"and a window that's open keeps its field");
	}
	else
		printf("    note:  this Mac has no screen, so the check of a window that's open wasn't made\n");
	RunFor(0.3);	//	(the stand-in's preparation ends, with a message)

	[c closeWindow];
	for (NSString *k in theKeys)
	{
		if (theSaved[k] != nil)
			[theDefaults setObject:theSaved[k] forKey:k];
		else
			[theDefaults removeObjectForKey:k];
	}
	[theManager removeItemAtPath:theFolder error:NULL];
}

#pragma mark the on/off buttons (since version 6.3.15)

static void TestWidths(void)
{
	//	The memory behind Match Field of View and the Synthetic tab's Ultra Deep Field's Width, with widths
	//	in degrees.
	static const struct { double itsWidth;  const char *itsTitle; }	theTitles[] =
	{
		{90.0,				"Back to 90\u00B0 Wide"},
		{12.34,				"Back to 12.3\u00B0 Wide"},
		{1.0,				"Back to 1\u00B0 Wide"},
		{0.5,				"Back to 30\u2032 Wide"},
		{2.469 / 60.0,		"Back to 2.47\u2032 Wide"},
		{45.0 / 3600.0,		"Back to 45\u2033 Wide"}
	};
	unsigned int	i;

	gDeepFieldWidthMemory = (DeepFieldWidthMemory) {0.0, 0.0};
	Check(DeepFieldWidthToGoBackTo() == 90.0, @"with no width kept, the one to go back to is 90 degrees, where the program starts");
	Check( ! DeepFieldWidthIsMatched(90.0, 0.05), @"at 90 degrees no field is matched");
	Check(DeepFieldWidthIsMatched(0.05, 0.05) && DeepFieldWidthIsMatched(0.05 * (1.0 + 1e-9), 0.05),
		@"at the field's width it is, whichever way the view came to it, and also when rounding made a difference");
	Check( ! DeepFieldWidthIsMatched(0.05 * (1.0 + 1e-4), 0.05), @"at a width a ten-thousandth larger it isn't");
	DeepFieldRememberWidth(60.0, 0.05);
	Check(DeepFieldWidthToGoBackTo() == 60.0, [NSString stringWithFormat:@"a match from 60 degrees keeps those (%g)", DeepFieldWidthToGoBackTo()]);
	DeepFieldRememberWidth(0.05, 0.2);
	Check(DeepFieldWidthToGoBackTo() == 60.0, [NSString stringWithFormat:@"a second match, from the first one's width, still keeps the 60 (%g)", DeepFieldWidthToGoBackTo()]);
	DeepFieldRememberWidth(0.2, 0.2);
	Check(DeepFieldWidthToGoBackTo() == 60.0, @"so does a match at the width that it would set");
	DeepFieldRememberWidth(30.0, 0.2);
	Check(DeepFieldWidthToGoBackTo() == 30.0, [NSString stringWithFormat:@"a width set by hand in between is the one to go back to (%g)", DeepFieldWidthToGoBackTo()]);
	gDeepFieldWidthMemory = (DeepFieldWidthMemory) {0.0, 0.0};
	DeepFieldRememberWidth(0.05, 0.2);
	Check(DeepFieldWidthIsMatched(0.2, 0.2) && ! DeepFieldWidthIsMatched(0.05, 0.05),
		@"at the width to go back to itself nothing is matched, since a second press would change nothing");
	for (i = 0; i < sizeof(theTitles) / sizeof(theTitles[0]); i++)
	{
		gDeepFieldWidthMemory = (DeepFieldWidthMemory) {theTitles[i].itsWidth, 0.05};
		Check([DeepFieldBackToWidthTitle() isEqualToString:@(theTitles[i].itsTitle)],
			[NSString stringWithFormat:@"the button's name for %g degrees:  %@", theTitles[i].itsWidth, DeepFieldBackToWidthTitle()]);
	}
	gDeepFieldWidthMemory = (DeepFieldWidthMemory) {0.0, 0.0};
}

static NSMenuItem *PinItem(DeepFieldWindowController *c)
{
	for (NSMenuItem *theItem in [[c fieldPopUp] itemArray])
		if ([[theItem representedObject] isEqual:@"#PinField"])
			return theItem;
	return nil;
}

static void ChoosePinItem(DeepFieldWindowController *c)
{
	[[c fieldPopUp] selectItem:PinItem(c)];
	[[c fieldPopUp] sendAction:[[c fieldPopUp] action] to:[[c fieldPopUp] target]];
}

static NSString *StateDifferences(NSDictionary *aState, NSDictionary *anotherState)
{
	//	The parts of two states of the window (-windowState) that differ, numbers by more than rounding;
	//	"" when none do.
	NSMutableArray<NSString *>	*theNames	= [NSMutableArray array];
	NSMutableSet<NSString *>	*theKeys	= [NSMutableSet setWithArray:[aState allKeys]];
	id							a,
								b;

	[theKeys addObjectsFromArray:[anotherState allKeys]];
	for (NSString *theKey in theKeys)
	{
		a = aState[theKey];
		b = anotherState[theKey];
		if ([a isEqual:b]
		 || ([a isKindOfClass:[NSNumber class]] && [b isKindOfClass:[NSNumber class]]
		  && Near([a doubleValue], [b doubleValue], 1e-9 * fabs([a doubleValue]))))
			continue;
		[theNames addObject:[NSString stringWithFormat:@"%@:  %@ and %@", theKey, a, b]];
	}
	return [theNames componentsJoinedByString:@";  "];
}

static void TestOnOffButtons(NSString *aPictures)
{
	NSUserDefaults				*theDefaults	= [NSUserDefaults standardUserDefaults];
	NSArray<NSString *>			*theKeys		= @[@"DeepField.Field", @"DeepField.OpeningField", @"DeepField.OpeningFieldBefore",
													@"DeepField.ViewerMode", @"DeepField.ZoomSpeed"];
	NSMutableDictionary			*theSaved		= [NSMutableDictionary dictionary];
	NSMutableArray<NSString *>	*theSilent		= [NSMutableArray array];
	DeepFieldLibrary			*theLibrary		= [DeepFieldLibrary sharedLibrary];
	NSString					*theFolder		= [NSTemporaryDirectory() stringByAppendingPathComponent:
													[NSString stringWithFormat:@"test-viewer-mode-on-off-%d", [[NSProcessInfo processInfo] processIdentifier]]],
								*theMatchName	= @"Match Field of View",
								*theFirst,
								*theText;
	TestSyntheticHost			*h				= [[TestSyntheticHost alloc] init];
	DeepFieldWindowController	*c;
	DeepFieldPyramid			*p;
	DeepFieldView				*v;
	const DeepFieldInfo			*theHUDF		= DeepFieldWithKey(@"HUDF_2004"),
								*f;
	NSButton					*theMatch,
								*theViewer,
								*theOut,
								*theStop,
								*theIn;
	NSDictionary				*theState;
	NSPoint						thePlace		= NSMakePoint(300.0, 400.0),
								theMiddle;
	NSRect						theFrame;
	double						theWidth,
								s;

	printf("9.  The on/off buttons, each pressed twice, and the controls' explanations (since version 6.3.15)\n");
	TestWidths();

	for (NSString *k in theKeys)
	{
		if ([theDefaults objectForKey:k] != nil)
			theSaved[k] = [theDefaults objectForKey:k];
		[theDefaults removeObjectForKey:k];
	}
	[theLibrary setBundleFolder:[theFolder stringByAppendingPathComponent:@"Bundle"]];	//	(nothing is there)
	[theLibrary setDownloadFolder:[theFolder stringByAppendingPathComponent:@"Downloads"]];
	[theLibrary setCacheFolder:[theFolder stringByAppendingPathComponent:@"Prepared"]];
	[h setFieldOfView:90.0];
	[h setViewSize:NSMakeSize(1000.0, 700.0)];
	c			= [[DeepFieldWindowController alloc] initWithHost:h];
	v			= [c fieldView];
	f			= [c field];
	theMatch	= ButtonTitled(c, theMatchName);
	theViewer	= ButtonTitled(c, @"Viewer mode");
	theOut		= ButtonTitled(c, @"Zoom Out");
	theStop		= ButtonTitled(c, @"Stop");
	theIn		= ButtonTitled(c, @"Zoom In");
	Check(f != NULL && theHUDF != NULL && f != theHUDF && theMatch != nil && theViewer != nil && theOut != nil && theStop != nil && theIn != nil,
		@"the window shows a field other than the Ultra Deep Field, and has the buttons of these checks");
	if (f == NULL || theHUDF == NULL || theMatch == nil || theViewer == nil || theOut == nil || theStop == nil || theIn == nil)
		return;
	theFirst	= @(f->itsKey);

	//	Each button, menu and slider of the window explains itself.
	for (NSView *theView in [[c bar] subviews])
		if (([theView isKindOfClass:[NSButton class]] || [theView isKindOfClass:[NSSlider class]])
		 && ([[theView explanation] length] == 0 || [theView toolTip] != nil))
			[theSilent addObject:([theView isKindOfClass:[NSButton class]] ? [(NSButton *) theView title] : NSStringFromClass([theView class]))];
	Check([theSilent count] == 0, [NSString stringWithFormat:@"each has its hover explanation, and no tooltip of macOS's (%@)", [theSilent componentsJoinedByString:@", "]]);

	//	Match Field of View:  the first press takes the main view to the field's width, the second back.
	theWidth = DeepFieldMatchingFieldOfView(f, 1000.0, 700.0);
	Check( ! IsOn(theMatch) && ! [c mainViewMatches] && Says(theMatch, @"Zooms the main view"), @"at 90 degrees, Match Field of View is off");
	[theMatch performClick:nil];
	Check(Near([h fieldOfView], theWidth, 1e-9 * theWidth) && [c mainViewMatches],
		[NSString stringWithFormat:@"pressed, the main view is as wide as the field (%.6f of %.6f degrees)", [h fieldOfView], theWidth]);
	Check(IsOn(theMatch) && [[theMatch title] isEqualToString:@"Back to 90\u00B0 Wide"] && Says(theMatch, @"back to how wide it was"),
		[NSString stringWithFormat:@"the button is on, and its name and explanation say that it goes back (%@)", [theMatch title]]);
	CheckTopBar(c);
	WritePicture(c, aPictures, @"deep-field-matched.png");
	CheckNarrowWindows(c, aPictures);
	[theMatch performClick:nil];
	Check([h fieldOfView] == 90.0 && ! [c mainViewMatches] && ! IsOn(theMatch) && [[theMatch title] isEqualToString:theMatchName],
		[NSString stringWithFormat:@"pressed again, the main view is 90 degrees wide, and the button off (%g, %@)", [h fieldOfView], [theMatch title]]);

	//	...also when another field was matched in between,
	[h setFieldOfView:60.0];
	[theMatch performClick:nil];
	[c chooseFieldWithKey:@"HUDF_2004"];
	Check([c field] == theHUDF && ! IsOn(theMatch) && [[theMatch title] isEqualToString:theMatchName],
		@"from 60 degrees to one field's width, then another field chosen:  the button is off, since the main view doesn't match that one");
	[theMatch performClick:nil];
	theWidth = DeepFieldMatchingFieldOfView(theHUDF, 1000.0, 700.0);
	Check(Near([h fieldOfView], theWidth, 1e-9 * theWidth) && IsOn(theMatch) && [[theMatch title] isEqualToString:@"Back to 60\u00B0 Wide"],
		[NSString stringWithFormat:@"that one matched too, the way back is to the 60 degrees (%@)", [theMatch title]]);
	[theMatch performClick:nil];
	Check([h fieldOfView] == 60.0 && ! IsOn(theMatch), [NSString stringWithFormat:@"where the button takes it (%g)", [h fieldOfView]]);

	//	...with the field where it was in the window,
	p = [[DeepFieldPyramid alloc] initWithField:theHUDF imagePath:@"/nonexistent/HUDF_2004.jpg" cacheFolder:NSTemporaryDirectory()];
	[v setPyramid:p];
	[v setCenter:thePlace];
	theMiddle = NSMakePoint(0.5 * theHUDF->itsWidthPx, 0.5 * theHUDF->itsHeightPx);
	[theMatch performClick:nil];
	Check(NSEqualPoints([v center], theMiddle), @"a match puts the field's middle in the window's");
	[v setCenter:NSMakePoint(10.0, 20.0)];
	[theMatch performClick:nil];
	Check(NSEqualPoints([v center], thePlace) && [h fieldOfView] == 60.0,
		[NSString stringWithFormat:@"pressed again, the field is where it was before, though it was moved meanwhile (%@)", NSStringFromPoint([v center])]);

	//	...and when the main view's width was changed by hand meanwhile, back to that one.
	[theMatch performClick:nil];
	[h setFieldOfView:45.0];
	[NSApp sendAction:NSSelectorFromString(@"timerFired:") to:c from:nil];
	Check( ! IsOn(theMatch) && [[theMatch title] isEqualToString:theMatchName], @"the main view's width changed by hand:  the button is off");
	[theMatch performClick:nil];
	Check(IsOn(theMatch) && [[theMatch title] isEqualToString:@"Back to 45\u00B0 Wide"], [NSString stringWithFormat:@"and goes back to that one now (%@)", [theMatch title]]);
	[theMatch performClick:nil];
	Check([h fieldOfView] == 45.0 && ! IsOn(theMatch), [NSString stringWithFormat:@"which it does (%g)", [h fieldOfView]]);

	//	The viewer mode, and in it Zoom Out and Zoom In.
	for (NSButton *b in @[theOut, theStop, theIn])
		Check( ! [b isEnabled] && Says(b, @" Now dimmed, because Viewer mode is off."),
			[NSString stringWithFormat:@"without the viewer mode \"%@\" is dimmed, and says why", [b title]]);
	[v setCenter:thePlace];
	s = [v pointsPerPixel];
	[theViewer performClick:nil];
	Check([c viewerMode] && IsOn(theViewer) && [theOut isEnabled] && [theIn isEnabled] && ! IsOn(theOut) && ! IsOn(theIn)
	   && ! [theStop isEnabled] && Says(theStop, @" Now dimmed, because nothing is zooming."),
		@"in it, Zoom Out and Zoom In can be pressed, and Stop can't while nothing zooms");
	Check( ! [theMatch isEnabled] && Says(theMatch, @" Now dimmed, because the viewer mode zooms this field on its own."),
		@"and Match Field of View is dimmed, and says why");
	[v setPointsPerPixel:0.5];	//	(between the zoom's limits)
	[theIn performClick:nil];
	Check([v zoomSpeed] > 0.0 && IsOn(theIn) && ! IsOn(theOut) && [theStop isEnabled], @"Zoom In starts the zoom, and is on");
	CheckTopBar(c);
	WritePicture(c, aPictures, @"deep-field-zooming-in.png");
	[theIn performClick:nil];
	Check([v zoomSpeed] == 0.0 && ! IsOn(theIn) && ! [theStop isEnabled], @"pressed again, it stops it, and is off");
	[theOut performClick:nil];
	Check([v zoomSpeed] < 0.0 && IsOn(theOut) && ! IsOn(theIn), @"Zoom Out does the same the other way:  on");
	[theIn performClick:nil];
	Check([v zoomSpeed] > 0.0 && IsOn(theIn) && ! IsOn(theOut), @"Zoom In while it zooms out turns the zoom around");
	[theOut performClick:nil];
	Check([v zoomSpeed] < 0.0 && IsOn(theOut) && ! IsOn(theIn), @"and Zoom Out turns it around again");
	[theOut performClick:nil];
	Check([v zoomSpeed] == 0.0 && ! IsOn(theOut) && ! IsOn(theIn), @"pressed again, it stops it");
	[theIn performClick:nil];
	[theStop performClick:nil];
	Check([v zoomSpeed] == 0.0 && ! IsOn(theOut) && ! IsOn(theIn) && ! [theStop isEnabled], @"and so does Stop");
	[v setCenter:NSMakePoint(1234.0, 567.0)];
	[theViewer performClick:nil];
	Check( ! [c viewerMode] && ! IsOn(theViewer) && NSEqualPoints([v center], thePlace) && Near([v pointsPerPixel], s, 1e-12),
		[NSString stringWithFormat:@"the viewer mode turned off:  the field is where it was before it, at the main view's scale (%@, %g of %g)",
			NSStringFromPoint([v center]), [v pointsPerPixel], s]);
	[theViewer performClick:nil];
	[c chooseFieldWithKey:theFirst];
	[v setPyramid:[[DeepFieldPyramid alloc] initWithField:f imagePath:@"/nonexistent/first-field.jpg" cacheFolder:NSTemporaryDirectory()]];
	[v setCenter:NSMakePoint(77.0, 88.0)];
	[theViewer performClick:nil];
	Check( ! [c viewerMode] && NSEqualPoints([v center], NSMakePoint(77.0, 88.0)),
		@"but with another field chosen in it, that one stays where it is");

	//	The field that the window always opens on:  the menu's item pins it, and then lets it go.
	Check([[PinItem(c) title] isEqualToString:@"Always Open on This Field"] && [theDefaults stringForKey:@"DeepField.OpeningField"] == nil,
		[NSString stringWithFormat:@"no field is the one that the window always opens on (%@)", [PinItem(c) title]]);
	ChoosePinItem(c);
	Check([[theDefaults stringForKey:@"DeepField.OpeningField"] isEqualToString:theFirst]
	   && [[PinItem(c) title] isEqualToString:@"Stop Always Opening on This Field"] && [[PinItem(c) explanation] length] > 0,
		[NSString stringWithFormat:@"chosen, the field shown is, and the item's name says how to undo it (%@)", [PinItem(c) title]]);
	ChoosePinItem(c);
	Check([theDefaults stringForKey:@"DeepField.OpeningField"] == nil && [[PinItem(c) title] isEqualToString:@"Always Open on This Field"],
		@"chosen again, none is");
	[theDefaults setObject:@"HUDF_2004" forKey:@"DeepField.OpeningField"];
	[c chooseFieldWithKey:theFirst];
	theText = [NSString stringWithFormat:@"Always Open on This Field (Not %@)", @(theHUDF->itsName)];
	Check([[PinItem(c) title] isEqualToString:theText], [NSString stringWithFormat:@"with another field always opened, the item names it (%@)", [PinItem(c) title]]);
	ChoosePinItem(c);
	Check([[theDefaults stringForKey:@"DeepField.OpeningField"] isEqualToString:theFirst]
	   && [[PinItem(c) explanation] rangeOfString:@(theHUDF->itsName)].location != NSNotFound,
		@"chosen, the field shown takes its place, and the explanation says which one comes back");
	ChoosePinItem(c);
	Check([[theDefaults stringForKey:@"DeepField.OpeningField"] isEqualToString:@"HUDF_2004"] && [[PinItem(c) title] isEqualToString:theText],
		[NSString stringWithFormat:@"chosen again, the earlier one is back (%@)", [theDefaults stringForKey:@"DeepField.OpeningField"]]);
	ChoosePinItem(c);
	[theDefaults setObject:@"Opened-gone" forKey:@"DeepField.OpeningFieldBefore"];
	ChoosePinItem(c);
	Check([theDefaults stringForKey:@"DeepField.OpeningField"] == nil, @"an earlier one that is no longer known doesn't come back");

	//	The window put back as Side by Side found it.
	[c chooseFieldWithKey:@"HUDF_2004"];
	[v setPyramid:p];
	[v setCenter:thePlace];
	[[c window] setFrame:NSMakeRect(60.0, 80.0, 900.0, 640.0) display:NO];
	theState = [c windowState];
	theFrame = [[c window] frame];
	[c setViewerMode:true];
	[v setPointsPerPixel:0.25];
	[v setCenter:NSMakePoint(5.0, 6.0)];
	[[c window] setFrame:NSMakeRect(200.0, 120.0, 780.0, 560.0) display:NO];
	Check([StateDifferences(theState, [c windowState]) length] > 0, @"the window changed:  the viewer mode, scale, place and frame");
	[c restoreWindowState:theState];
	theText = StateDifferences(theState, [c windowState]);
	Check([theText length] == 0 && NSEqualRects([[c window] frame], theFrame) && NSEqualPoints([v center], thePlace) && ! IsOn(theViewer),
		[NSString stringWithFormat:@"put back, it's as it was (%@)", theText]);
	[c setViewerMode:true];
	[v setPointsPerPixel:0.25];
	[v setCenter:NSMakePoint(5.0, 6.0)];
	theState = [c windowState];
	[c setViewerMode:false];
	[c restoreWindowState:theState];
	theText = StateDifferences(theState, [c windowState]);
	Check([theText length] == 0 && [c viewerMode] && [v pointsPerPixel] == 0.25 && IsOn(theViewer),
		[NSString stringWithFormat:@"also from and to the viewer mode, with its own scale (%@)", theText]);
	[theViewer performClick:nil];
	Check(NSEqualPoints([v center], thePlace), @"which then still goes back to the place before it");
	theState = [c windowState];
	[c chooseFieldWithKey:theFirst];
	[c restoreWindowState:theState];
	Check([c field] == theHUDF, @"and with the field that it showed");
	if ([[NSScreen screens] count] > 0)
	{
		[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
		theState = [c windowState];
		[c showWindow];
		Check([c isVisible], @"opened after that,");
		[c restoreWindowState:theState];
		theText = StateDifferences(theState, [c windowState]);
		Check( ! [c isVisible] && [theText length] == 0, [NSString stringWithFormat:@"the window is closed again, where it was (%@)", theText]);
	}
	else
		printf("    note:  this Mac has no screen, so the window wasn't opened for the last check\n");

	[c closeWindow];
	gDeepFieldWidthMemory = (DeepFieldWidthMemory) {0.0, 0.0};
	for (NSString *k in theKeys)
	{
		if (theSaved[k] != nil)
			[theDefaults setObject:theSaved[k] forKey:k];
		else
			[theDefaults removeObjectForKey:k];
	}
	[[NSFileManager defaultManager] removeItemAtPath:theFolder error:NULL];	//	(if anything made it)
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSString	*thePictures	= nil;	//	since version 6.3.8:  --pictures <folder>, for pictures of the card
		int			i;

		for (i = 1; i < argc; i++)
			if (strcmp(argv[i], "--pictures") == 0 && i + 1 < argc)
				thePictures = @(argv[++i]);
		if (thePictures != nil)
			[[NSFileManager defaultManager] createDirectoryAtPath:thePictures withIntermediateDirectories:YES attributes:nil error:NULL];
		[NSApplication sharedApplication];	//	for the window

		printf("The Deep Field window's viewer mode, and its card for a field that isn't on this Mac\n");
		TestLimitsAndSteps();
		TestPointKept();
		TestView();
		TestWindow();
		TestCard(thePictures);
		TestComingToFront();	//	since version 6.3.9
		TestPanelStepsAside();	//	since version 6.3.11
		TestSyntheticRow(thePictures);	//	since version 6.3.13
		TestOnOffButtons(thePictures);	//	since version 6.3.15

		printf("viewer mode:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures == 0 ? 0 : 1;
	}
}
