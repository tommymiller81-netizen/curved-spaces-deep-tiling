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
//		the main view again at once;  the setting is kept, and the window may fill the screen.
//
//	It needs no network and no field's image:  the field view is given a field's record (its size) without
//	the image, and the window, whose fields' folders are set to a temporary folder, shows a field that isn't
//	there.  It makes a window but doesn't show it.  It writes only its own settings (the defaults of the
//	name test-viewer-mode), and puts back those it changes.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		S="Source - iOS & macOS"
//		clang -fobjc-arc -framework Cocoa -framework ImageIO -framework UniformTypeIdentifiers \
//			-I "Source - common" -I "Source - common/C code" -I "$S/Classes - iOS-macOS" -I "$S/Classes - macOS" \
//			-I ../Shared -I "../Shared/Geometry Games Classes - iOS-macOS" -I "../Shared/Geometry Games Classes - macOS" \
//			-I "../Shared/Geometry Games Utilities" \
//			"$S/Classes - macOS/CurvedSpacesDeepField.m" "Tests - de Sitter view/support/mac/test-viewer-mode.m" \
//			-o /tmp/test-viewer-mode
//		/tmp/test-viewer-mode
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed)

#import "CurvedSpacesDeepField.h"
#include <stdio.h>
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
	[v keyDown:KeyEvent(@"]")];
	Check(Near([v zoomSpeed], 0.75, 1e-12), [NSString stringWithFormat:@"] speeds up (%.4f)", [v zoomSpeed]]);
	[v keyDown:KeyEvent(@"[")];
	Check(Near([v zoomSpeed], 0.5, 1e-12), [NSString stringWithFormat:@"[ slows down (%.4f)", [v zoomSpeed]]);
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

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		(void) argc;
		(void) argv;
		[NSApplication sharedApplication];	//	for the window

		printf("The Deep Field window's viewer mode\n");
		TestLimitsAndSteps();
		TestPointKept();
		TestView();
		TestWindow();

		printf("viewer mode:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures == 0 ? 0 : 1;
	}
}
