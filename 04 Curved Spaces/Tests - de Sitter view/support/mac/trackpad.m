//	trackpad.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18), for the tests 26 and 33 (test-explainer.sh and
//	test-round-controls.sh, beside this file).  See "Tests on GitHub" in "Read Me - Tests.txt".
//
//	Scrolls as two fingers on a trackpad do, or one on a Magic Mouse, wherever the pointer is, whenever a test asks for it.
//	It posts what the Mac makes of such fingers:  an event in each sixtieth of a second while they move, and more of them
//	once they have lifted, for a picture or a page that then runs on.  (A list runs on by itself:  the Mac sees to that.
//	And a mouse's wheel makes single events, without a beginning and an end.)  The Mac doesn't let every program do that.
//	GitHub's computers let their scripts, and with them this tool, but not an application that such a script opens, as the
//	tests are.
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
//	Security > Accessibility).  It goes on until it's stopped, or for an hour.

#import <Cocoa/Cocoa.h>
#include <stdio.h>
#include <unistd.h>

#define TIME_BETWEEN_EVENTS		16667	//	millionths of a second
#define TIME_BETWEEN_LOOKS		10000
#define TIME_OF_REST			200000
#define TIME_BETWEEN_GESTURES	100000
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

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		NSDate		*theEnd	= [NSDate dateWithTimeIntervalSinceNow:LONGEST_TIME];
		NSString	*theAsk,
					*theLiftedFile,
					*theAnswer;

		if (argc != 2)
		{
			fprintf(stderr, "usage:  trackpad <folder>\n");
			return 2;
		}
		theAsk			= [@(argv[1]) stringByAppendingPathComponent:@"fingers.scroll"];
		theLiftedFile	= [@(argv[1]) stringByAppendingPathComponent:@"fingers.lifted"];
		theAnswer		= [@(argv[1]) stringByAppendingPathComponent:@"fingers.done"];
		while ([theEnd timeIntervalSinceNow] > 0.0)
			@autoreleasepool
			{
				NSString	*theSteps	= [NSString stringWithContentsOfFile:theAsk encoding:NSUTF8StringEncoding error:NULL];

				if (theSteps == nil)
					usleep(TIME_BETWEEN_LOOKS);
				else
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
