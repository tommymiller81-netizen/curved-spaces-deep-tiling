//	trackpad.m
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.18), for test 33 (test-round-controls.sh, beside this
//	file).  See "Tests on GitHub" in "Read Me - Tests.txt".
//
//	Scrolls as two fingers on a trackpad do, or one on a Magic Mouse.  It puts the pointer at a place of the screen and posts
//	there what the Mac makes of such fingers:  an event in each sixtieth of a second while they move, and more of them while
//	what has been scrolled runs on by itself once they have lifted.
//
//	To build it, in Terminal, from the folder "04 Curved Spaces":
//
//		clang -fobjc-arc -framework Cocoa -o /tmp/trackpad "Tests - de Sitter view/support/mac/trackpad.m"
//
//	usage:	trackpad <x> <y> <points> ... [/ <points> ...]
//
//	x and y are the place in points from the screen's top left corner.  Each further number says how many points the fingers
//	move in one of the events, and after the / how far what was scrolled runs on in one.  Positive ones scroll towards the end.
//
//	exit status:	0	the events were posted
//					2	wrong arguments
//					3	this Mac doesn't let the tool post events (System Settings > Privacy & Security > Accessibility)

#import <Cocoa/Cocoa.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define TIME_BETWEEN_EVENTS		16667	//	millionths of a second

static void PostScroll(CGPoint aPlace, int aNumPoints, int64_t aPhase, int64_t aMomentumPhase)
{
	CGEventRef	theEvent	= CGEventCreateScrollWheelEvent(NULL, kCGScrollEventUnitPixel, 1, -aNumPoints);

	if (theEvent == NULL)
		return;
	CGEventSetLocation(theEvent, aPlace);
	CGEventSetIntegerValueField(theEvent, kCGScrollWheelEventIsContinuous,	1);
	CGEventSetIntegerValueField(theEvent, kCGScrollWheelEventScrollPhase,	aPhase);
	CGEventSetIntegerValueField(theEvent, kCGScrollWheelEventMomentumPhase,	aMomentumPhase);
	CGEventPost(kCGHIDEventTap, theEvent);
	CFRelease(theEvent);
	usleep(TIME_BETWEEN_EVENTS);
}

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		CGPoint		thePlace;
		int64_t		thePhase	= kCGScrollPhaseBegan,
					theMomentum	= 0;
		int			i;

		if (argc < 4)
		{
			fprintf(stderr, "usage:  trackpad <x> <y> <points> ... [/ <points> ...]\n");
			return 2;
		}
		if ( ! CGPreflightPostEventAccess() )
		{
			fprintf(stderr, "trackpad:  this Mac doesn't let the tool post events\n");
			return 3;
		}
		thePlace = CGPointMake(atof(argv[1]), atof(argv[2]));
		CGWarpMouseCursorPosition(thePlace);
		usleep(100000);

		PostScroll(thePlace, 0, kCGScrollPhaseMayBegin, 0);		//	the fingers go down
		for (i = 3; i < argc && strcmp(argv[i], "/") != 0; i++)
		{
			PostScroll(thePlace, atoi(argv[i]), thePhase, 0);
			thePhase = kCGScrollPhaseChanged;
		}
		PostScroll(thePlace, 0, kCGScrollPhaseEnded, 0);		//	and lift
		for (i++; i < argc; i++)
		{
			theMomentum = (theMomentum == 0 ? kCGMomentumScrollPhaseBegin : kCGMomentumScrollPhaseContinue);
			PostScroll(thePlace, atoi(argv[i]), 0, theMomentum);
		}
		if (theMomentum != 0)
			PostScroll(thePlace, 0, 0, kCGMomentumScrollPhaseEnd);
	}
	return 0;
}
