//	trackpad.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18), for the tests 26 and 33 (test-explainer.sh and
//	test-round-controls.sh, beside this file).  See "Tests on GitHub" in "Read Me - Tests.txt".
//
//	Scrolls as two fingers on a trackpad do, or one on a Magic Mouse, wherever the pointer is, whenever a test asks for it.
//	It posts what the Mac makes of such fingers:  an event in each sixtieth of a second while they move, and more of them
//	once they have lifted, for a picture or a page that then runs on.  (A list runs on by itself:  the Mac sees to that.
//	And a mouse's wheel makes single events, without a beginning and an end.)  It also drags the Mac's own pointer with the
//	button held, since on macOS 15 a slider follows no other.  The Mac doesn't let every program do that.  GitHub's computers
//	let their scripts, and with them this tool, but not an application that such a script opens, as the tests are.
//
//	To build it, in Terminal, from the folder "04 Curved Spaces":
//
//		clang -fobjc-arc -framework Cocoa -o /tmp/trackpad "Tests - de Sitter view/support/mac/trackpad.m"
//
//	usage:	trackpad <folder>
//
//	It waits for a file "fingers.scroll" in the folder, with numbers and spaces between them.  Each number says how many
//	points the fingers move in one event, and after a / how far the contents run on in one.  Positive ones scroll towards
//	the end.  Without any the fingers only rest on the trackpad for a moment and lift again.  After a comma they go down once
//	more.  It removes that file and does what it says.  As soon as the fingers lift it writes another, "fingers.lifted", and
//	at the end "fingers.done", with a 0 in it, or with a 3 if this Mac doesn't let it (see System Settings > Privacy &
//	Security > Accessibility).
//
//	It waits for a file "mouse.drag" too, with four numbers:  where the button goes down and where it comes up, each to the
//	right from the screen's upper left corner and down from it, in points.  Then it puts the pointer back where it was and
//	writes "mouse.done", with a 0 or a 3 as above, or with a 2 if it couldn't read the numbers.
//
//	It goes on until it's stopped, or for an hour.

#import <Cocoa/Cocoa.h>
#include <stdio.h>
#include <unistd.h>

#define TIME_BETWEEN_EVENTS		16667	//	millionths of a second
#define TIME_BETWEEN_LOOKS		10000
#define TIME_OF_REST			200000
#define TIME_BETWEEN_GESTURES	100000
#define TIME_OF_PRESS			60000	//	before and after the button goes down and comes up
#define NUM_DRAG_STEPS			12
#define LONGEST_TIME			3600.0	//	seconds

static void PostScroll(int aNumPoints, int64_t aPhase, int64_t aMomentumPhase)
{
	CGEventRef	theEvent	= CGEventCreateScrollWheelEvent(NULL, kCGScrollEventUnitPixel, 1, -aNumPoints);

	if (theEvent == NULL)
		return;
	CGEventSetIntegerValueField(theEvent, kCGScrollWheelEventIsContinuous,	1);
	CGEventSetIntegerValueField(theEvent, kCGScrollWheelEventScrollPhase,	aPhase);
	CGEventSetIntegerValueField(theEvent, kCGScrollWheelEventMomentumPhase,	aMomentumPhase);
	CGEventPost(kCGHIDEventTap, theEvent);
	CFRelease(theEvent);
	usleep(TIME_BETWEEN_EVENTS);
}

static void LiftFingers(int64_t aPhase, NSString *aLiftedFile)
{
	PostScroll(0, aPhase, 0);
	[@"0\n" writeToFile:aLiftedFile atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

static void MoveFingers(NSArray<NSString *> *someSteps, NSString *aLiftedFile)	//	in one gesture
{
	bool	theMovedFlag	= false,
			theLiftedFlag	= false,
			theRanOnFlag	= false;

	PostScroll(0, kCGScrollPhaseMayBegin, 0);	//	the fingers go down
	for (NSString *theStep in someSteps)
	{
		if ([theStep length] == 0)	//	(two spaces)
			continue;
		if ([theStep isEqualToString:@"/"])
		{
			LiftFingers(kCGScrollPhaseEnded, aLiftedFile);
			theLiftedFlag = true;
		}
		else
		if ( ! theLiftedFlag)
		{
			PostScroll([theStep intValue], (theMovedFlag ? kCGScrollPhaseChanged : kCGScrollPhaseBegan), 0);
			theMovedFlag = true;
		}
		else
		{
			PostScroll([theStep intValue], 0, (theRanOnFlag ? kCGMomentumScrollPhaseContinue : kCGMomentumScrollPhaseBegin));
			theRanOnFlag = true;
		}
	}
	if ( ! theMovedFlag)
		usleep(TIME_OF_REST);
	if ( ! theLiftedFlag)
		LiftFingers((theMovedFlag ? kCGScrollPhaseEnded : kCGScrollPhaseCancelled), aLiftedFile);
	if (theRanOnFlag)
		PostScroll(0, 0, kCGMomentumScrollPhaseEnd);
}

static void PostMouse(CGEventType aType, double x, double y, useconds_t aTime)	//	and waits aTime
{
	CGEventRef	theEvent	= CGEventCreateMouseEvent(NULL, aType, CGPointMake(x, y), kCGMouseButtonLeft);

	if (theEvent == NULL)
		return;
	CGEventPost(kCGHIDEventTap, theEvent);
	CFRelease(theEvent);
	usleep(aTime);
}

static void DragPointer(double x1, double y1, double x2, double y2)
{
	CGEventRef		theNow		= CGEventCreate(NULL);
	const CGPoint	theOldPlace	= (theNow != NULL ? CGEventGetLocation(theNow) : CGPointMake(x2, y2));
	int				i;

	if (theNow != NULL)
		CFRelease(theNow);
	PostMouse(kCGEventMouseMoved, x1 - 2.0, y1, TIME_OF_PRESS);
	PostMouse(kCGEventMouseMoved, x1, y1, TIME_OF_PRESS);
	PostMouse(kCGEventLeftMouseDown, x1, y1, TIME_OF_PRESS);
	for (i = 1; i <= NUM_DRAG_STEPS; i++)
		PostMouse(kCGEventLeftMouseDragged, x1 + i*(x2 - x1)/NUM_DRAG_STEPS, y1 + i*(y2 - y1)/NUM_DRAG_STEPS, TIME_BETWEEN_EVENTS);
	PostMouse(kCGEventLeftMouseUp, x2, y2, TIME_OF_PRESS);
	PostMouse(kCGEventMouseMoved, theOldPlace.x, theOldPlace.y, TIME_OF_PRESS);
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSDate		*theEnd	= [NSDate dateWithTimeIntervalSinceNow:LONGEST_TIME];
		NSString	*theAsk,
					*theLiftedFile,
					*theAnswer,
					*theDragAsk,
					*theDragAnswer;

		if (argc != 2)
		{
			fprintf(stderr, "usage:  trackpad <folder>\n");
			return 2;
		}
		theAsk			= [@(argv[1]) stringByAppendingPathComponent:@"fingers.scroll"];
		theLiftedFile	= [@(argv[1]) stringByAppendingPathComponent:@"fingers.lifted"];
		theAnswer		= [@(argv[1]) stringByAppendingPathComponent:@"fingers.done"];
		theDragAsk		= [@(argv[1]) stringByAppendingPathComponent:@"mouse.drag"];
		theDragAnswer	= [@(argv[1]) stringByAppendingPathComponent:@"mouse.done"];
		while ([theEnd timeIntervalSinceNow] > 0.0)
			@autoreleasepool
			{
				NSString	*theSteps	= [NSString stringWithContentsOfFile:theAsk		encoding:NSUTF8StringEncoding error:NULL],
							*theDrag	= [NSString stringWithContentsOfFile:theDragAsk	encoding:NSUTF8StringEncoding error:NULL];

				if (theSteps == nil && theDrag == nil)
					usleep(TIME_BETWEEN_LOOKS);
				if (theDrag != nil)
				{
					int		theNumber	= 3;
					double	x1,
							y1,
							x2,
							y2;

					[[NSFileManager defaultManager] removeItemAtPath:theDragAsk error:NULL];
					if (CGPreflightPostEventAccess())
					{
						theNumber = (sscanf([theDrag UTF8String], "%lf %lf %lf %lf", &x1, &y1, &x2, &y2) == 4 ? 0 : 2);
						if (theNumber == 0)
							DragPointer(x1, y1, x2, y2);
					}
					[[NSString stringWithFormat:@"%d\n", theNumber] writeToFile:theDragAnswer atomically:YES encoding:NSUTF8StringEncoding error:NULL];
				}
				if (theSteps != nil)
				{
					const bool	theMayFlag	= CGPreflightPostEventAccess();
					bool		theNextFlag	= false;

					[[NSFileManager defaultManager] removeItemAtPath:theAsk error:NULL];
					for (NSString *theGesture in [theSteps componentsSeparatedByString:@","])
						if (theMayFlag)
						{
							if (theNextFlag)
								usleep(TIME_BETWEEN_GESTURES);
							MoveFingers([theGesture componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]], theLiftedFile);
							theNextFlag = true;
						}
					[(theMayFlag ? @"0\n" : @"3\n") writeToFile:theAnswer atomically:YES encoding:NSUTF8StringEncoding error:NULL];
				}
			}
	}
	return 0;
}
