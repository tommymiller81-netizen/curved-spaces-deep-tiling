//	CurvedSpacesExplainer.h
//
//	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).
//
//	The hover explanations on the screen.  Rest the pointer on a button, a list or a box for
//	half a second, or reach it with the Tab key, and a box beside it says in one or two plain
//	sentences what it does and when to use it.  The box is the program's own, not one of
//	macOS's small yellow tips:  its type is larger (16 points, or as the Preferences say), it
//	shows for dimmed controls and for the keyboard too, and one key, "\", turns the whole thing
//	on or off from anywhere.
//
//	Every control gets its text where it is made, with -setExplanation: (see CurvedSpacesExplained.h).
//	When an explanation shows, where it goes on the screen and what makes a good text are plain
//	C, in CurvedSpacesExplanations.c, which test 25 checks on Linux too.  Test 26 rests the
//	real pointer on every control of the program on a Mac (see "Tests - de Sitter view/
//	Read Me - Tests.txt").
//
//	It sees every key before the menus do, so since version 6.3.17 it also hands those that edit text,
//	such as Command-V, to the text that is being written (EditWithShortcut() in CurvedSpacesSettings.h).

#import <Cocoa/Cocoa.h>
#import "CurvedSpacesExplained.h"
#import "CurvedSpacesExplanations.h"


//	Posted on the main thread when the explanations are turned on or off, or when their delay
//	or their type size changes, so that the key, the menu and the Preferences always agree.
extern NSNotificationName const	CurvedSpacesExplanationsDidChangeNotification;


@interface CurvedSpacesExplainer : NSObject <NSMenuDelegate>

+ (CurvedSpacesExplainer *)sharedExplainer;
- (void)start;	//	once the program has finished launching

//	The user's choices, each saved at once and kept from one launch to the next.
- (bool)isOn;							//	on, until the user turns them off
- (void)setOn:(bool)anOnFlag;
- (double)delay;						//	one of gExplanationDelays[], in seconds
- (void)setDelay:(double)aDelay;
- (double)textSize;						//	one of gExplanationSizes[], in points
- (void)setTextSize:(double)aTextSize;

//	What the key and Help : Hover Explanations do:  on if they were off, off if they were on,
//	with a short message that says which.
- (void)switchOnOrOff;

//	Shows or hides what is due.  A timer does this 20 times a second.  A long computation, which keeps the
//	program's own loop waiting, does it each time that it lets its window take its events.
- (void)lookNow;

//	A short message in the explanations' style, over the window in front, for a few seconds.
- (void)showMessage:(NSString *)aMessage;

//	The Settings window says when it waits for a command's new key,
//	so that "\" may be that key and doesn't turn the explanations off.
- (void)setWaitsForKey:(bool)aWaitsForKeyFlag;

//	Help : Hover Explanations shows its key only while the Help menu is open.  (A menu item
//	whose key has no Command key with it would take that character from every box that the
//	user types in.)
- (void)setMenuItem:(NSMenuItem *)aMenuItem;

//	For the tests:  what shows now (nil for nothing), and where.
- (NSString *)shownExplanation;
- (NSRect)shownFrame;
- (NSRect)shownControlFrame;	//	what it explains, on the screen;  NSZeroRect when nothing shows, or for a menu's item
- (NSString *)shownMessage;
- (NSRect)shownMessageFrame;
//	and the explanation that a control has at a point of the screen, with the control's place there
- (NSString *)explanationAtPoint:(NSPoint)aPoint controlFrame:(NSRect *)aFrame;	//	aFrame may be NULL

@end
