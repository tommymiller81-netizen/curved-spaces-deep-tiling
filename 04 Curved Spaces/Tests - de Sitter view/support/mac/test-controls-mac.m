//	test-controls-mac.m
//
//	Added December 2026 (version 6.3.3).  See "Tests on GitHub" in "Read Me - Tests.txt" (test 15).
//
//	Tests, with the program's own code (CurvedSpacesSettings.m, CurvedSpacesGamepad.m and
//	CurvedSpacesControls.c), on a Mac, what only a Mac can check of the keys, the game controller
//	and the cheat sheet (test 14 checks the rest, on Linux too):
//
//	1.	the program's menus have an item for every command that a key may give, and set their
//		keys from the settings (read from CurvedSpacesAppDelegate-Mac.m);
//	2.	AppKit's menus take each key for the item it is set for:  every default key, the hidden
//		Command-+, and keys of every kind (letters with and without Shift, digits, punctuation,
//		arrows, F keys, Return, Delete, Forward Delete, Home, End, Page Up and Page Down),
//		pressed as the system makes a key press from the key's code (since version 6.3.4);
//		and a key press, as AppKit reports it, gives the key as the settings keep it;  but the
//		menus leave the key of Hover Explanations alone (since version 6.3.15), which is "\", so
//		that it can be typed in a box (test 26 presses it);
//	3.	the settings kept in the preferences:  read back by a new copy of the program, a key
//		given to one command taken from another, keys that macOS keeps refused, the defaults
//		restored, and the text that Export… writes read back by Import…;
//	4.	a game controller's sticks, triggers and buttons, as GameController reports them;
//	5.	the cheat sheet as WebKit prints it, with the default settings and with every key and
//		button set, on letter and on A4 paper:  one page each, half-inch margins, and the type
//		printed at its own size;  from a dark window, in which the page is dark too, it prints black
//		on white all the same, and a new page shows once it has loaded (since version 6.3.18);
//	6.	the Preferences page (since version 6.3.15):  how the choices are on a Mac that has never
//		made one, each choice made with its box or list, what is then saved and under which
//		name, a choice that was made elsewhere, the line that names the key, and Back to the
//		Usual Settings, which leaves everything else as it is;
//	7.	a key set in the Settings window (since version 6.3.15):  Set Key…, which waits and stops, the
//		modifiers held, a free key, one that macOS keeps, one that another command has, Escape,
//		Delete, No Key and Default Key, while the command stays chosen in the list.
//
//	It needs no network and no game controller (GameController's snapshots stand in for one).
//	It makes windows and shows only one of them, for part 7.  It writes only its own settings (the
//	defaults of the name test-controls-mac), which it removes at the end, and PDF files in a
//	temporary folder.
//
//	To build and run it, in Terminal, from the folder "04 Curved Spaces":
//
//		bash "Tests - de Sitter view/support/mac/test-controls-mac.sh" /tmp/test-controls-mac
//
//	exit status:	0	every check passed
//					1	a check failed (each failure is printed)
//					2	wrong arguments

#import "CurvedSpacesSettings.h"
#import "CurvedSpacesGamepad.h"
#import "CurvedSpacesExplainer.h"
#import "CurvedSpacesPreferences.h"
#import "CurvedSpacesRoundControls.h"
#import <WebKit/WebKit.h>
#import <GameController/GameController.h>
#import <CoreText/CoreText.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/runtime.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

#define CMD		KEY_COMMAND
#define OPT		KEY_OPTION
#define SHIFT	KEY_SHIFT
#define CTRL	KEY_CONTROL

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

static KeyShortcut Key(uint16_t aKey, unsigned int aModifiers)
{
	KeyShortcut	theShortcut;

	theShortcut.itsKey			= aKey;
	theShortcut.itsModifiers	= (uint8_t) aModifiers;
	return theShortcut;
}

static NSString *Shown(KeyShortcut aShortcut)	//	"⌥⌘F", for messages
{
	NSString	*theText	= ShortcutDisplayString(aShortcut);

	return ([theText length] > 0 ? theText : @"no key");
}

static NSString *Title(Command aCommand)
{
	return @(gCommandInfo[aCommand].itsTitle);
}


#pragma mark -
#pragma mark key presses

//	A key on a US keyboard:  its character as AppKit's charactersIgnoringModifiers gives it,
//	the character that Shift makes of it (0 if Shift changes nothing), and its key code.
typedef struct
{
	uint16_t		itsCharacter,
					itsShifted;
	unsigned short	itsKeyCode;
} KeyCap;

static const KeyCap	gKeyCaps[] =
{
	{'a', 'A',  0}, {'s', 'S',  1}, {'d', 'D',  2}, {'f', 'F',  3}, {'h', 'H',  4}, {'g', 'G',  5},
	{'z', 'Z',  6}, {'x', 'X',  7}, {'c', 'C',  8}, {'v', 'V',  9}, {'b', 'B', 11}, {'q', 'Q', 12},
	{'w', 'W', 13}, {'e', 'E', 14}, {'r', 'R', 15}, {'y', 'Y', 16}, {'t', 'T', 17}, {'1', '!', 18},
	{'2', '@', 19}, {'3', '#', 20}, {'4', '$', 21}, {'6', '^', 22}, {'5', '%', 23}, {'=', '+', 24},
	{'9', '(', 25}, {'7', '&', 26}, {'-', '_', 27}, {'8', '*', 28}, {'0', ')', 29}, {']', '}', 30},
	{'o', 'O', 31}, {'u', 'U', 32}, {'[', '{', 33}, {'i', 'I', 34}, {'p', 'P', 35}, {'l', 'L', 37},
	{'j', 'J', 38}, {'\'', '"', 39}, {'k', 'K', 40}, {';', ':', 41}, {'\\', '|', 42}, {',', '<', 43},
	{'/', '?', 44}, {'n', 'N', 45}, {'m', 'M', 46}, {'.', '>', 47}, {'`', '~', 50},
	{KEY_RETURN,			0,	36},
	{KEY_TAB,				0,	48},
	{KEY_SPACE,				0,	49},
	{KEY_DELETE,			0,	51},
	{KEY_ESCAPE,			0,	53},
	{KEY_F1 +  4,			0,	96},	//	F5
	{KEY_F1 +  5,			0,	97},
	{KEY_F1 +  6,			0,	98},
	{KEY_F1 +  2,			0,	99},	//	F3
	{KEY_F1 +  7,			0, 100},
	{KEY_F1 +  8,			0, 101},
	{KEY_F1 + 10,			0, 103},	//	F11
	{KEY_F1 +  9,			0, 109},	//	F10
	{KEY_F1 + 11,			0, 111},	//	F12
	{KEY_HOME,				0, 115},
	{KEY_PAGE_UP,			0, 116},
	{KEY_FORWARD_DELETE,	0, 117},
	{KEY_F1 +  3,			0, 118},	//	F4
	{KEY_END,				0, 119},
	{KEY_F1 +  1,			0, 120},	//	F2
	{KEY_PAGE_DOWN,			0, 121},
	{KEY_F1,				0, 122},
	{KEY_LEFT_ARROW,		0, 123},
	{KEY_RIGHT_ARROW,		0, 124},
	{KEY_DOWN_ARROW,		0, 125},
	{KEY_UP_ARROW,			0, 126}
};

static NSEvent *KeyEvent(
	NSEventType				aType,
	unichar					aTyped,			//	0 for none (a dead key)
	unichar					anIgnoring,		//	0 for none
	NSEventModifierFlags	someFlags,
	unsigned short			aKeyCode)
{
	return [NSEvent keyEventWithType:aType location:NSZeroPoint modifierFlags:someFlags timestamp:0.0
						windowNumber:0 context:nil
						  characters:(aTyped != 0 ? [NSString stringWithCharacters:&aTyped length:1] : @"")
		 charactersIgnoringModifiers:(anIgnoring != 0 ? [NSString stringWithCharacters:&anIgnoring length:1] : @"")
						   isARepeat:NO keyCode:aKeyCode];
}

//	Version 6.3.4:  a key press as the system makes it from the key's code, with the keyboard
//	layout chosen (CGEventCreateKeyboardEvent()):  a Quartz key event, the kind that the window
//	server gives the program for a key pressed on the keyboard.
static NSEvent *SystemKeyEvent(unsigned short aKeyCode, NSEventModifierFlags someFlags)
{
	CGEventRef	theSystemEvent;
	NSEvent		*theEvent;

	theSystemEvent = CGEventCreateKeyboardEvent(NULL, (CGKeyCode) aKeyCode, true);
	if (theSystemEvent == NULL)
		return nil;
	CGEventSetFlags(theSystemEvent, (CGEventFlags) someFlags);	//	the same bits as AppKit's flags
	theEvent = [NSEvent eventWithCGEvent:theSystemEvent];
	CFRelease(theSystemEvent);

	return theEvent;
}

//	The key on a US keyboard that types aShortcut's key, and the flags that pressing it with
//	aShortcut's modifiers gives, or NULL if no key there types the character.
static const KeyCap *KeyCapForShortcut(
	KeyShortcut				aShortcut,
	NSEventModifierFlags	*someFlags)
{
	const KeyCap			*theCap			= NULL;
	bool					theShiftedFlag	= false;	//	the character needs Shift ("+", "{")
	NSEventModifierFlags	theFlags		= 0;
	unsigned int			i;

	for (i = 0; i < sizeof(gKeyCaps) / sizeof(gKeyCaps[0]); i++)
	{
		if (gKeyCaps[i].itsCharacter == aShortcut.itsKey)
		{
			theCap = &gKeyCaps[i];
			break;
		}
		if (gKeyCaps[i].itsShifted != 0 && gKeyCaps[i].itsShifted == aShortcut.itsKey)
		{
			theCap			= &gKeyCaps[i];
			theShiftedFlag	= true;
			break;
		}
	}
	if (theCap == NULL)
		return NULL;

	if ((aShortcut.itsModifiers & SHIFT) != 0 || theShiftedFlag)
		theFlags |= NSEventModifierFlagShift;
	if ((aShortcut.itsModifiers & CTRL) != 0)
		theFlags |= NSEventModifierFlagControl;
	if ((aShortcut.itsModifiers & OPT) != 0)
		theFlags |= NSEventModifierFlagOption;
	if ((aShortcut.itsModifiers & CMD) != 0)
		theFlags |= NSEventModifierFlagCommand;
	if (theCap->itsCharacter >= 0xF700)
		theFlags |= NSEventModifierFlagFunction;
	if (theCap->itsCharacter >= KEY_UP_ARROW && theCap->itsCharacter <= KEY_RIGHT_ARROW)
		theFlags |= NSEventModifierFlagNumericPad;

	*someFlags = theFlags;
	return theCap;
}

//	The key-down event that pressing aShortcut's key, with its modifiers, gives on a US keyboard,
//	made by the test from the characters that the key types, or nil if no key there types its
//	character.
static NSEvent *KeyEventForShortcut(
	KeyShortcut	aShortcut)
{
	const KeyCap			*theCap;
	NSEventModifierFlags	theFlags	= 0;
	unichar					theIgnoring,
							theTyped;

	theCap = KeyCapForShortcut(aShortcut, &theFlags);
	if (theCap == NULL)
		return nil;

	//	AppKit's charactersIgnoringModifiers leaves out every modifier but Shift;
	//	the characters typed are those of Control too, which makes a letter a control character.
	//	(What Option types doesn't matter here, and is left out.)
	theIgnoring	= ((theFlags & NSEventModifierFlagShift) != 0 && theCap->itsShifted != 0 ?
					theCap->itsShifted : theCap->itsCharacter);
	theTyped	= theIgnoring;
	if ((theFlags & NSEventModifierFlagControl) != 0
	 && ((theIgnoring >= 'a' && theIgnoring <= 'z') || (theIgnoring >= 'A' && theIgnoring <= 'Z')))
	{
		theTyped = theIgnoring & 0x1F;
	}

	return KeyEvent(NSEventTypeKeyDown, theTyped, theIgnoring, theFlags, theCap->itsKeyCode);
}

//	Version 6.3.4:  the same key press, made by the system from the key's code.  The menus take
//	some keys differently from the two (see ShowHowTheMenusTakeKeys()).
static NSEvent *SystemKeyEventForShortcut(
	KeyShortcut	aShortcut)
{
	const KeyCap			*theCap;
	NSEventModifierFlags	theFlags	= 0;

	theCap = KeyCapForShortcut(aShortcut, &theFlags);
	return (theCap != NULL ? SystemKeyEvent(theCap->itsKeyCode, theFlags) : nil);
}

//	The key as the settings keep it, from a key press made by the test or by the system.
static KeyShortcut PressedKey(
	KeyShortcut	aShortcut,
	bool		aSystemFlag)
{
	NSEvent	*theEvent;

	theEvent = (aSystemFlag ? SystemKeyEventForShortcut(aShortcut) : KeyEventForShortcut(aShortcut));
	return (theEvent != nil ? ShortcutFromEvent(theEvent) : NO_SHORTCUT);
}

//	"characters 0064, ignoring the modifiers 0044, flags 120000", for messages.
static NSString *KeyPressText(
	NSEvent	*anEvent)
{
	NSMutableString	*theText;
	NSString		*theStrings[2];
	NSUInteger		i,
					j;

	if (anEvent == nil)
		return @"no key press made";
	if ([anEvent type] != NSEventTypeKeyDown)
		return @"not a key press";

	theText			= [NSMutableString string];
	theStrings[0]	= [anEvent characters];
	theStrings[1]	= [anEvent charactersIgnoringModifiers];
	for (i = 0; i < 2; i++)
	{
		[theText appendString:(i == 0 ? @"characters " : @", ignoring the modifiers ")];
		for (j = 0; j < [theStrings[i] length]; j++)
			[theText appendFormat:@"%@%04X", j > 0 ? @" " : @"", (unsigned int) [theStrings[i] characterAtIndex:j]];
		if ([theStrings[i] length] == 0)
			[theText appendString:@"none"];
	}
	[theText appendFormat:@", flags %lX",
		(unsigned long) ([anEvent modifierFlags] & NSEventModifierFlagDeviceIndependentFlagsMask)];

	return theText;
}


#pragma mark -
#pragma mark a menu bar like the program's

//	The target of every item:  it records each action that a menu item sends it.
static NSSet<NSString *>	*gActionNames	= nil;
static SEL					gLastAction		= NULL;
static id					gLastSender		= nil;
static unsigned int			gNumActions		= 0;

static void RecordAction(id aReceiver, SEL anAction, id aSender)
{
	(void) aReceiver;
	gLastAction	= anAction;
	gLastSender	= aSender;
	gNumActions++;
}

@interface ActionRecorder : NSObject
@end

@implementation ActionRecorder
+ (BOOL)resolveInstanceMethod:(SEL)aSelector
{
	if ([gActionNames containsObject:NSStringFromSelector(aSelector)])
	{
		class_addMethod(self, aSelector, (IMP) RecordAction, "v@:@");
		return YES;
	}
	return [super resolveInstanceMethod:aSelector];
}
@end

static NSMenu *SubmenuNamed(NSMenu *aMenu, NSString *aTitle)
{
	NSMenuItem	*theItem;
	NSMenu		*theSubmenu;

	theItem = [aMenu itemWithTitle:aTitle];
	if (theItem != nil && [theItem hasSubmenu])
		return [theItem submenu];

	theSubmenu = [[NSMenu alloc] initWithTitle:aTitle];
	[theSubmenu setAutoenablesItems:NO];
	theItem = [[NSMenuItem alloc] initWithTitle:aTitle action:NULL keyEquivalent:@""];
	[theItem setSubmenu:theSubmenu];
	[aMenu addItem:theItem];
	return theSubmenu;
}

//	A menu bar with an item for every menu command, as the program's menus have them
//	(each item's action and tag from gCommandInfo), the hidden Command-+ item among them.
//	Its items are always enabled, and send their actions to aRecorder.
static NSMenu *MakeMenuBar(
	ActionRecorder	*aRecorder,
	NSMenuItem		* __strong *someItems,	//	NumCommands of them;  nil for the flying commands
	NSMenuItem		* __strong *aHiddenItem)
{
	NSMenu			*theMenuBar,
					*theMenu;
	NSMenuItem		*theItem;
	unsigned int	i;

	theMenuBar = [[NSMenu alloc] initWithTitle:@"menu bar"];
	[theMenuBar setAutoenablesItems:NO];
	*aHiddenItem = nil;

	for (i = 0; i < NumCommands; i++)
	{
		someItems[i] = nil;
		if ( ! CommandIsMenuItem((Command) i) )
			continue;

		theMenu = SubmenuNamed(theMenuBar, @(gMenuTitle[gCommandInfo[i].itsMenu]));
		if (gCommandInfo[i].itsSubmenu != NULL)
			theMenu = SubmenuNamed(theMenu, @(gCommandInfo[i].itsSubmenu));

		theItem = [[NSMenuItem alloc] initWithTitle:Title((Command) i)
					action:NSSelectorFromString(@(gCommandInfo[i].itsAction)) keyEquivalent:@""];
		if (gCommandInfo[i].itsTag != -1)
			[theItem setTag:gCommandInfo[i].itsTag];
		[theItem setTarget:aRecorder];
		[theMenu addItem:theItem];
		someItems[i] = theItem;

		if ((Command) i == CommandNarrowerFieldOfView)	//	as CurvedSpacesAppDelegate-Mac.m makes it
		{
			theItem = [[NSMenuItem alloc] initWithTitle:Title((Command) i)
						action:NSSelectorFromString(@(gCommandInfo[i].itsAction)) keyEquivalent:@""];
			[theItem setTag:NARROWER_ALTERNATE_TAG];
			[theItem setHidden:YES];
			[theItem setAllowsKeyEquivalentWhenHidden:YES];
			[theItem setTarget:aRecorder];
			[theMenu addItem:theItem];
			*aHiddenItem = theItem;
		}
	}

	return theMenuBar;
}

//	Presses aShortcut's key, as the system makes a key press (version 6.3.4;  version 6.3.3's
//	test made its own), and says which item, if any, the menu bar gave it to.
static NSMenuItem *PressKey(NSMenu *aMenuBar, KeyShortcut aShortcut, bool *aHandled)
{
	NSEvent	*theEvent;

	gLastAction	= NULL;
	gLastSender	= nil;
	gNumActions	= 0;

	theEvent	= SystemKeyEventForShortcut(aShortcut);
	*aHandled	= (theEvent != nil && [aMenuBar performKeyEquivalent:theEvent]);

	return (gNumActions == 1 && [gLastSender isKindOfClass:[NSMenuItem class]] ? (NSMenuItem *) gLastSender : nil);
}

//	Every menu command's key, as the menus show it and as AppKit takes it.
static void CheckMenuKeys(
	NSMenu				*aMenuBar,
	NSMenuItem			* __strong *someItems,
	const KeySettings	*aKeys,
	const char			*aWhat)
{
	unsigned int			i,
							theNumKeys	= 0;
	KeyShortcut				theKey;
	NSEventModifierFlags	theMask		= 0;
	NSString				*theEquivalent;
	NSMenuItem				*theItem;
	bool					theHandled;
	NSEvent					*theEvent,
							*theSystemEvent;

	for (i = FIRST_MENU_COMMAND; i < NumCommands; i++)
	{
		theKey			= aKeys->itsKeys[i];
		theEquivalent	= KeyEquivalentForShortcut(theKey, &theMask);
		if ((Command) i == CommandHoverExplanations)
		{
			//	Version 6.3.15:  CurvedSpacesExplainer.m looks for this key itself.  As an item's key
			//	equivalent, a key without Command would be taken from every box that is being typed in.
			CHECK([[someItems[i] keyEquivalent] length] == 0 && [someItems[i] keyEquivalentModifierMask] == 0,
				@"%s:  “%@” has no key equivalent (“%@”)", aWhat, Title((Command) i), [someItems[i] keyEquivalent]);
			if (theKey.itsKey != 0)
			{
				CHECK(ShortcutsAreEqual(ShortcutFromEvent(KeyEventForShortcut(theKey)), theKey)
					&& ShortcutsAreEqual(ShortcutFromEvent(SystemKeyEventForShortcut(theKey)), theKey),
					@"%s:  pressing %@ gives %@ and, when the system makes the key press, %@", aWhat, Shown(theKey),
					Shown(ShortcutFromEvent(KeyEventForShortcut(theKey))), Shown(ShortcutFromEvent(SystemKeyEventForShortcut(theKey))));
				theItem = PressKey(aMenuBar, theKey, &theHandled);
				CHECK( ! theHandled && theItem == nil, @"%s:  the menus leave %@ alone", aWhat, Shown(theKey));
			}
			continue;
		}
		CHECK([[someItems[i] keyEquivalent] isEqualToString:theEquivalent]
			&& [someItems[i] keyEquivalentModifierMask] == theMask,
			@"%s:  “%@” has the key equivalent “%@” (mask %lx), not %@",
			aWhat, Title((Command) i), [someItems[i] keyEquivalent],
			(unsigned long) [someItems[i] keyEquivalentModifierMask], Shown(theKey));

		if (theKey.itsKey == 0)
			continue;
		theNumKeys++;

		theEvent		= KeyEventForShortcut(theKey);
		theSystemEvent	= SystemKeyEventForShortcut(theKey);
		CHECK(theEvent != nil && theSystemEvent != nil, @"%s:  %@ is on a US keyboard", aWhat, Shown(theKey));
		if (theEvent == nil || theSystemEvent == nil)
			continue;

		//	A key press as AppKit reports it gives the key as the settings keep it, whether the
		//	test or the system made it.
		CHECK(ShortcutsAreEqual(ShortcutFromEvent(theEvent), theKey),
			@"%s:  pressing %@ gives %@", aWhat, Shown(theKey), Shown(ShortcutFromEvent(theEvent)));
		CHECK(ShortcutsAreEqual(ShortcutFromEvent(theSystemEvent), theKey),
			@"%s:  pressing %@ gives %@ when the system makes the key press (%@)",
			aWhat, Shown(theKey), Shown(ShortcutFromEvent(theSystemEvent)), KeyPressText(theSystemEvent));

		//	AppKit gives it to the item it is set for, and only to that one.
		theItem = PressKey(aMenuBar, theKey, &theHandled);
		CHECK(theHandled && theItem == someItems[i] && gLastAction == [someItems[i] action],
			@"%s:  %@ gives “%@” (the menus %s it%s%@;  %@)", aWhat, Shown(theKey), Title((Command) i),
			theHandled ? "took" : "didn't take",
			theItem != nil && theItem != someItems[i] ? ", for " : "",
			theItem != nil && theItem != someItems[i] ? [theItem title] : @"",
			KeyPressText(theSystemEvent));
	}

	printf("    %s:  %u keys\n", aWhat, theNumKeys);
}


#pragma mark -
#pragma mark 1.  the program's menus

static void TestProgramMenus(const char *aDelegatePath)
{
	NSString		*theSource;
	NSError			*theError	= nil;
	NSString		*theAction;
	NSMutableSet	*theActionsSeen;
	unsigned int	i;

	printf("1.  The program's menus have an item for every command that a key may give\n");

	theSource = [NSString stringWithContentsOfFile:@(aDelegatePath) encoding:NSUTF8StringEncoding error:&theError];
	CHECK(theSource != nil, @"reads %s (%@)", aDelegatePath, theError);
	if (theSource == nil)
		return;

	theActionsSeen = [NSMutableSet set];
	for (i = FIRST_MENU_COMMAND; i < NumCommands; i++)
	{
		theAction = @(gCommandInfo[i].itsAction);
		if ([theActionsSeen containsObject:theAction])
			continue;
		[theActionsSeen addObject:theAction];
		CHECK(([theSource containsString:[NSString stringWithFormat:@"@selector(%@)", theAction]]),
			@"the menus have an item with the action %@ (“%@”)", theAction, Title((Command) i));
	}

	CHECK([theSource containsString:@"ApplyKeysToMenu(theMenuBar,"],
		@"the menu bar gets its keys from the settings when it is made");
	CHECK([theSource containsString:@"ApplyKeysToMenu([NSApp mainMenu],"],
		@"the menu bar gets its keys again when the settings change");
	CHECK([theSource containsString:@"[theHiddenItem setTag:NARROWER_ALTERNATE_TAG];"]
		&& [theSource containsString:@"[theHiddenItem setAllowsKeyEquivalentWhenHidden:YES];"],
		@"the View menu has the hidden item for Command-+");

	printf("    %lu actions\n", (unsigned long) [theActionsSeen count]);
}


#pragma mark -
#pragma mark 2.  the menus' keys as AppKit takes them

//	Version 6.3.4:  how the menu bar takes two keys whose menu characters differ from what the
//	key presses give:  Shift-Command-D, as "D" with Command (the program's way since 6.3.4) and
//	as "d" with Shift and Command (6.3.3's), and Command-Delete, as the backspace character (the
//	program's way, and Interface Builder's) and as the delete character that the key types;  each
//	with a key press made by the test and with one that the system makes from the key's code.
//	Printed for the record, not checked.  On GitHub's Mac (macOS 26, 21 December 2026) the menus
//	took the system's key presses for "D" with Command and for "d" with Shift and Command alike,
//	and for the backspace character but not the delete character;  and took the test's own only
//	for "D" with Command and for the delete character.  So 6.3.3's Shift-Command-D was taken from
//	the keyboard too, and since version 6.3.4 the checks press the keys as the system does.

static const char *TakenBy(NSMenu *aMenuBar, NSMenuItem *anItem, NSEvent *anEvent)
{
	BOOL	theHandled;

	if (anEvent == nil)
		return "no key press made";

	gLastAction	= NULL;
	gLastSender	= nil;
	gNumActions	= 0;
	theHandled	= [aMenuBar performKeyEquivalent:anEvent];

	return (theHandled && gNumActions == 1 && gLastSender == anItem ? "taken" : theHandled ? "taken, not for the item" : "not taken");
}

static void ShowHowTheMenusTakeKeys(
	ActionRecorder	*aRecorder,
	NSMenu			*aMenuBar)	//	the menu bar to put back
{
	static const struct
	{
		const char				*itsKeyName,
								*itsItemName;
		unichar					itsEquivalent;
		NSEventModifierFlags	itsMask;
		KeyShortcut				itsKey;
		unsigned short			itsKeyCode;
		NSEventModifierFlags	itsFlags;
	} theCases[] =
	{
		{"⇧⌘D", "\"D\" with ⌘",			'D',					NSEventModifierFlagCommand,
			{'d', SHIFT | CMD},	 2, NSEventModifierFlagShift | NSEventModifierFlagCommand},
		{"⇧⌘D", "\"d\" with ⇧⌘",			'd',					NSEventModifierFlagShift | NSEventModifierFlagCommand,
			{'d', SHIFT | CMD},	 2, NSEventModifierFlagShift | NSEventModifierFlagCommand},
		{"⌘⌫",  "backspace with ⌘",		NSBackspaceCharacter,	NSEventModifierFlagCommand,
			{KEY_DELETE, CMD},	51, NSEventModifierFlagCommand},
		{"⌘⌫",  "delete with ⌘",		NSDeleteCharacter,		NSEventModifierFlagCommand,
			{KEY_DELETE, CMD},	51, NSEventModifierFlagCommand}
	};
	NSMenu			*theMenuBar,
					*theMenu;
	NSMenuItem		*theItem;
	NSEvent			*theMadeEvent,
					*theSystemEvent;
	unichar			theCharacter;
	unsigned int	i;

	printf("    how the menu bar takes two keys (for the record, not checked):\n");

	//	A menu bar with one item, which has each key in turn.
	theMenuBar = [[NSMenu alloc] initWithTitle:@"menu bar"];
	[theMenuBar setAutoenablesItems:NO];
	theMenu = SubmenuNamed(theMenuBar, @"Space");
	theItem = [[NSMenuItem alloc] initWithTitle:Title(CommandRestoreSpaceDefaults)
				action:NSSelectorFromString(@(gCommandInfo[CommandRestoreSpaceDefaults].itsAction)) keyEquivalent:@""];
	[theItem setTarget:aRecorder];
	[theMenu addItem:theItem];
	[NSApp setMainMenu:theMenuBar];

	for (i = 0; i < sizeof(theCases) / sizeof(theCases[0]); i++)
	{
		theCharacter = theCases[i].itsEquivalent;
		[theItem setKeyEquivalent:[NSString stringWithCharacters:&theCharacter length:1]];
		[theItem setKeyEquivalentModifierMask:theCases[i].itsMask];

		theMadeEvent	= KeyEventForShortcut(theCases[i].itsKey);
		theSystemEvent	= SystemKeyEvent(theCases[i].itsKeyCode, theCases[i].itsFlags);
		printf("      %s, the item's key %s:  a key press made by the test %s (%s);  one that the system makes %s (%s)\n",
			theCases[i].itsKeyName, theCases[i].itsItemName,
			TakenBy(theMenuBar, theItem, theMadeEvent), [KeyPressText(theMadeEvent) UTF8String],
			TakenBy(theMenuBar, theItem, theSystemEvent), [KeyPressText(theSystemEvent) UTF8String]);
	}

	[NSApp setMainMenu:aMenuBar];
}

static void TestMenuKeys(void)
{
	ActionRecorder	*theRecorder;
	NSMenu			*theMenuBar;
	NSMenuItem		*theItems[NumCommands],
					*theHiddenItem,
					*theItem;
	KeySettings		theKeys;
	KeyShortcut		theShortcut;
	bool			theHandled;
	unsigned int	i,
					j,
					theNumLayoutKeys	= 0;
	NSMutableSet	*theNames;
	unichar			theCharacter;
	NSString		*theLayoutDifference	= nil;
	const char		*theMaker;

	//	Keys of every kind, each for a command that has none by default.
	static const struct
	{
		Command		itsCommand;
		KeyShortcut	itsKey;
	} theKindsOfKeys[] =
	{
		{CommandColorCoding,				{KEY_F1 + 5,			0			}},	//	F6 alone
		{CommandVertexFigures,				{KEY_F1 + 6,			SHIFT		}},	//	Shift-F7
		{CommandAbout,						{KEY_F1 + 11,			CTRL		}},	//	Control-F12
		{CommandSelf,						{KEY_LEFT_ARROW,		CMD			}},
		{CommandPanelLayoutAll,				{KEY_DOWN_ARROW,		OPT | CMD	}},
		{CommandRestoreSpaceDefaults,		{KEY_DELETE,			CMD			}},	//	the menus show ⌘⌫
		{CommandRestoreAllDefaults,			{KEY_FORWARD_DELETE,	OPT | CMD	}},
		{CommandDeepFieldDownloads,			{KEY_RETURN,			CMD			}},
		{CommandSkyCutout,					{KEY_HOME,				CMD			}},
		{CommandBringAllToFront,			{KEY_END,				CMD			}},
		{CommandZoomWindow,					{KEY_PAGE_UP,			CMD			}},
		{CommandShowAll,					{KEY_PAGE_DOWN,			CMD			}},
		{CommandContact,					{'7',					OPT | CMD	}},
		{CommandThankTranslators,			{'j',					CTRL		}},
		{CommandThankNSF,					{'k',					SHIFT | CMD	}},
		{CommandCenterpieceEarth,			{'{',					CMD			}},	//	Command-Shift-[
		{CommandCenterpieceGyroscope,		{'.',					CTRL | CMD	}},
		{CommandCenterpieceGalaxyCluster,	{'\'',					CMD			}}
	};

	printf("2.  The menus' keys, as AppKit takes them\n");

	//	Version 6.3.4:  the system makes its key presses with the keyboard layout chosen, which
	//	must be the U.S. one for its characters to be gKeyCaps'.  (The key of "`", which no check
	//	presses, is left out:  macOS may swap it with another on a keyboard of ISO shape.)
	for (i = 0; i < sizeof(gKeyCaps) / sizeof(gKeyCaps[0]); i++)
	{
		if (gKeyCaps[i].itsShifted == 0	//	not a key that types a character
		 || gKeyCaps[i].itsCharacter == '`')
		{
			continue;
		}
		theNumLayoutKeys++;
		theCharacter = gKeyCaps[i].itsCharacter;
		if (theLayoutDifference == nil
		 && ! [[SystemKeyEvent(gKeyCaps[i].itsKeyCode, 0) charactersIgnoringModifiers]
				isEqualToString:[NSString stringWithCharacters:&theCharacter length:1]])
		{
			theLayoutDifference = [NSString stringWithFormat:@"the key of code %u types “%@”, not “%C”",
				(unsigned int) gKeyCaps[i].itsKeyCode,
				[SystemKeyEvent(gKeyCaps[i].itsKeyCode, 0) charactersIgnoringModifiers], theCharacter];
		}
	}
	CHECK(theLayoutDifference == nil,
		@"the keyboard layout is the U.S. one, as the test's key presses are (%@)", theLayoutDifference);
	printf("    the keyboard layout:  %u keys checked\n", theNumLayoutKeys);

	theNames = [NSMutableSet set];
	for (i = FIRST_MENU_COMMAND; i < NumCommands; i++)
		[theNames addObject:@(gCommandInfo[i].itsAction)];
	gActionNames = theNames;

	theRecorder	= [[ActionRecorder alloc] init];
	theMenuBar	= MakeMenuBar(theRecorder, theItems, &theHiddenItem);
	[NSApp setMainMenu:theMenuBar];	//	as the program's is

	//	MenuItemForCommand() finds each command's item, and none for flying.
	for (i = 0; i < NumCommands; i++)
		CHECK(MenuItemForCommand(theMenuBar, (Command) i) == theItems[i],
			@"MenuItemForCommand() finds “%@”'s item", Title((Command) i));

	//	The default keys.
	SetDefaultKeys(&theKeys);
	ApplyKeysToMenu(theMenuBar, &theKeys);
	CheckMenuKeys(theMenuBar, theItems, &theKeys, "the default keys");

	//	Command-+ (Command-Shift-=) narrows the field of view too, with the hidden item.
	CHECK([[theHiddenItem keyEquivalent] isEqualToString:@"+"]
		&& [theHiddenItem keyEquivalentModifierMask] == NSEventModifierFlagCommand,
		@"the hidden item has Command-+");
	theItem = PressKey(theMenuBar, Key('+', CMD), &theHandled);
	CHECK(theHandled && theItem == theHiddenItem && gLastAction == @selector(commandNarrowerFieldOfView:),
		@"Command-+ (Command-Shift-=) narrows the field of view");
	CHECK(ShortcutsAreEqual(PressedKey(Key('+', CMD), false), Key('+', CMD))
		&& ShortcutsAreEqual(PressedKey(Key('+', CMD), true), Key('+', CMD)),
		@"Command-Shift-= is Command-+ to the settings");

	//	Keys of every kind.
	for (i = 0; i < sizeof(theKindsOfKeys) / sizeof(theKindsOfKeys[0]); i++)
	{
		theShortcut = theKindsOfKeys[i].itsKey;
		CHECK(CheckShortcut(theKindsOfKeys[i].itsCommand, theShortcut) == ShortcutOK,
			@"%@ may be set for “%@”", Shown(theShortcut), Title(theKindsOfKeys[i].itsCommand));
		for (j = 0; j < NumCommands; j++)
			CHECK( ! ShortcutsAreEqual(theKeys.itsKeys[j], theShortcut),
				@"%@ isn't “%@”'s already", Shown(theShortcut), Title((Command) j));
		theKeys.itsKeys[theKindsOfKeys[i].itsCommand] = theShortcut;
	}
	ApplyKeysToMenu(theMenuBar, &theKeys);
	CheckMenuKeys(theMenuBar, theItems, &theKeys, "keys of every kind");
	CHECK([[theItems[CommandRestoreSpaceDefaults] keyEquivalent] isEqualToString:@"\b"],
		@"the Delete key is the backspace character in the menus (shown as ⌫)");

	//	With another key for Narrower, Command-+ does nothing;  and with Command-+ itself,
	//	the hidden item has no key.
	theKeys.itsKeys[CommandNarrowerFieldOfView] = Key('y', CMD);	//	no command's (Command-N was none's before version 6.3.17)
	for (j = 0; j < NumCommands; j++)
		CHECK(j == CommandNarrowerFieldOfView || ! ShortcutsAreEqual(theKeys.itsKeys[j], Key('y', CMD)), @"Command-Y isn't “%@”'s already", Title((Command) j));
	ApplyKeysToMenu(theMenuBar, &theKeys);
	CHECK([[theHiddenItem keyEquivalent] length] == 0, @"with Command-Y for Narrower, the hidden item has no key");
	(void) PressKey(theMenuBar, Key('+', CMD), &theHandled);
	CHECK( ! theHandled && gNumActions == 0, @"with Command-Y for Narrower, Command-+ does nothing");
	theItem = PressKey(theMenuBar, Key('y', CMD), &theHandled);
	CHECK(theHandled && theItem == theItems[CommandNarrowerFieldOfView], @"Command-Y narrows the field of view");

	theKeys.itsKeys[CommandNarrowerFieldOfView] = Key('+', CMD);
	ApplyKeysToMenu(theMenuBar, &theKeys);
	CHECK([[theHiddenItem keyEquivalent] length] == 0, @"with Command-+ for Narrower, the hidden item has no key");
	theItem = PressKey(theMenuBar, Key('+', CMD), &theHandled);
	CHECK(theHandled && theItem == theItems[CommandNarrowerFieldOfView], @"Command-+ for Narrower is its own item's");

	//	No key:  the item has none, and the key does nothing.
	theKeys.itsKeys[CommandFog] = NO_SHORTCUT;
	ApplyKeysToMenu(theMenuBar, &theKeys);
	CHECK([[theItems[CommandFog] keyEquivalent] length] == 0 && [theItems[CommandFog] keyEquivalentModifierMask] == 0,
		@"Fog without a key has no key equivalent");
	(void) PressKey(theMenuBar, Key('f', OPT | CMD), &theHandled);
	CHECK( ! theHandled && gNumActions == 0, @"Option-Command-F does nothing when Fog has no key");

	//	Key presses as AppKit reports them, beyond the menus' keys.
	CHECK(ShortcutsAreEqual(ShortcutFromEvent(KeyEvent(NSEventTypeKeyDown, 'A', 'A', NSEventModifierFlagCapsLock, 0)),
			Key('a', 0)),
		@"a letter typed with Caps Lock is the letter alone");
	CHECK(ShortcutsAreEqual(ShortcutFromEvent(KeyEvent(NSEventTypeKeyDown, 'A', 'A', NSEventModifierFlagShift, 0)),
			Key('a', SHIFT)),
		@"Shift-A is Shift with the letter");
	CHECK(ShortcutsAreEqual(ShortcutFromEvent(KeyEvent(NSEventTypeKeyDown, KEY_BACK_TAB, KEY_BACK_TAB, NSEventModifierFlagShift, 48)),
			Key(KEY_TAB, SHIFT)),
		@"Shift-Tab is Shift with Tab");
	CHECK(ShortcutsAreEqual(ShortcutFromEvent(KeyEvent(NSEventTypeKeyDown, KEY_UP_ARROW, KEY_UP_ARROW,
				NSEventModifierFlagNumericPad | NSEventModifierFlagFunction, 126)),
			Key(KEY_UP_ARROW, 0)),
		@"the up arrow alone has no modifiers (AppKit's Fn and keypad flags aside)");
	CHECK(ShortcutsAreEqual(ShortcutFromEvent(KeyEvent(NSEventTypeKeyDown, ' ', ' ', NSEventModifierFlagShift, 49)),
			Key(KEY_SPACE, SHIFT)),
		@"Shift-Space keeps Shift (the main view's Space works with it too)");
	//	(Version 6.3.4:  a dead key as AppKit reports it, which gives the key's own character
	//	without the modifiers;  and no key checked with .itsKey, as ShortcutsAreEqual() calls
	//	no two keys equal when neither is set.)
	CHECK(ShortcutsAreEqual(ShortcutFromEvent(KeyEvent(NSEventTypeKeyDown, 0, 'e', NSEventModifierFlagOption, 14)),
			Key('e', OPT)),
		@"Option-E, a dead key that types nothing yet, is Option with E");
	CHECK(ShortcutFromEvent(KeyEvent(NSEventTypeKeyDown, 0, 0, NSEventModifierFlagOption, 14)).itsKey == 0,
		@"a key press that gives no character gives no key");
	CHECK(ShortcutFromEvent(KeyEvent(NSEventTypeFlagsChanged, 0, 0, NSEventModifierFlagCommand, 55)).itsKey == 0,
		@"pressing Command alone gives no key");

	//	The main view's flying keys, as the key presses give them, whether the test or the system
	//	made them.
	SetDefaultKeys(&theKeys);
	for (j = 0; j < 2; j++)
	{
		theMaker = (j == 0 ? "made by the test" : "made by the system");
		CHECK(FlyingCommandForKeyPress(&theKeys, PressedKey(Key(KEY_UP_ARROW, 0), j == 1)) == CommandFaster,
			@"the up arrow goes faster (a key press %s)", theMaker);
		CHECK(FlyingCommandForKeyPress(&theKeys, PressedKey(Key(KEY_UP_ARROW, SHIFT), j == 1)) == CommandFaster,
			@"Shift-up arrow goes faster too, as in Weeks' program (a key press %s)", theMaker);
		CHECK(FlyingCommandForKeyPress(&theKeys, PressedKey(Key(KEY_SPACE, SHIFT), j == 1)) == CommandStopOrGo,
			@"Shift-Space stops or goes on, as in Weeks' program (a key press %s)", theMaker);
		CHECK(FlyingCommandForKeyPress(&theKeys, PressedKey(Key(KEY_LEFT_ARROW, CMD), j == 1)) == CommandNone,
			@"Command-left arrow isn't a flying key (the menus have Command;  a key press %s)", theMaker);
	}

	ShowHowTheMenusTakeKeys(theRecorder, theMenuBar);
}


#pragma mark -
#pragma mark 3.  the settings in the preferences

static bool SameSettings(
	const KeySettings	*aKeysA,
	const PadSettings	*aPadA,
	const KeySettings	*aKeysB,
	const PadSettings	*aPadB)
{
	unsigned int	i;

	//	Each command's key, the same in both, or none in both (version 6.3.4:  not with
	//	ShortcutsAreEqual(), which calls no two keys equal when neither is set).
	for (i = 0; i < NumCommands; i++)
		if (aKeysA->itsKeys[i].itsKey		!= aKeysB->itsKeys[i].itsKey
		 || aKeysA->itsKeys[i].itsModifiers	!= aKeysB->itsKeys[i].itsModifiers)
			return false;
	for (i = 0; i < NumPadButtons; i++)
		if (aPadA->itsButtons[i] != aPadB->itsButtons[i])
			return false;

	return aPadA->itsLeftStick		== aPadB->itsLeftStick
		&& aPadA->itsRightStick		== aPadB->itsRightStick
		&& aPadA->itsInvertedLook	== aPadB->itsInvertedLook
		&& aPadA->itsTurnSpeed		== aPadB->itsTurnSpeed
		&& aPadA->itsMoveSpeed		== aPadB->itsMoveSpeed;
}

static void TestSavedSettings(void)
{
	NSString					*theSuiteName	= @"test-controls-mac";
	NSUserDefaults				*theDefaults;
	CurvedSpacesControlSettings	*theSettings,
								*theCopy;
	KeySettings					theDefaultKeys;
	PadSettings					theDefaultPad;
	__block unsigned int		theNumNotices	= 0;
	id							theObserver;
	unsigned int				theNumRead,
								theNumSkipped,
								theNotices;
	NSString					*theText,
								*theSaved;

	printf("3.  The settings kept in the preferences\n");

	theDefaults = [[NSUserDefaults alloc] initWithSuiteName:theSuiteName];
	[theDefaults removePersistentDomainForName:theSuiteName];
	SetDefaultKeys(&theDefaultKeys);
	SetDefaultPad(&theDefaultPad);

	//	At first, the defaults, and nothing written.
	theSettings = [[CurvedSpacesControlSettings alloc] initWithUserDefaults:theDefaults];
	CHECK(SameSettings([theSettings keys], [theSettings pad], &theDefaultKeys, &theDefaultPad),
		@"with nothing saved, the settings are the defaults");
	CHECK([theDefaults stringForKey:kPrefControlSettings] == nil, @"nothing is written until something changes");

	theObserver = [[NSNotificationCenter defaultCenter] addObserverForName:CurvedSpacesControlsDidChangeNotification
					object:theSettings queue:nil usingBlock:^(NSNotification *aNotification)
					{
						(void) aNotification;
						theNumNotices++;
					}];

	//	A change is saved at once, and a new copy of the program reads it.
	[theSettings setShortcut:Key('k', CMD) forCommand:CommandColorCoding];
	CHECK(ShortcutsAreEqual([theSettings keys]->itsKeys[CommandColorCoding], Key('k', CMD)), @"Color Coding gets Command-K");
	CHECK(theNumNotices == 1, @"a change is announced (%u notices)", theNumNotices);
	theSaved = [theDefaults stringForKey:kPrefControlSettings];
	CHECK(theSaved != nil && [theSaved isEqualToString:[theSettings settingsText]], @"the change is saved at once");
	CHECK([theSaved hasPrefix:@SETTINGS_FIRST_LINE], @"the saved text begins with its first line");

	[theSettings setCommand:CommandFog forButton:PadA];
	[theSettings setCommand:CommandNone forButton:PadB];
	[theSettings setStickMode:StickTurn forLeftStick:YES];
	[theSettings setStickMode:StickOff forLeftStick:NO];
	[theSettings setInvertedLook:YES];
	[theSettings setTurnSpeed:1.234];
	[theSettings setMoveSpeed:10.0];
	CHECK([theSettings pad]->itsTurnSpeed == 1.23, @"the turning speed is kept to a hundredth (%g)", [theSettings pad]->itsTurnSpeed);
	CHECK([theSettings pad]->itsMoveSpeed == PAD_MAX_SPEED, @"the moving speed goes no higher than %g", PAD_MAX_SPEED);
	[theSettings setMoveSpeed:0.1];
	CHECK([theSettings pad]->itsMoveSpeed == PAD_MIN_SPEED, @"the moving speed goes no lower than %g", PAD_MIN_SPEED);
	[theSettings setMoveSpeed:NAN];
	CHECK([theSettings pad]->itsMoveSpeed == PAD_MIN_SPEED, @"a speed that isn't a number is the lowest");
	[theSettings setMoveSpeed:2.5];
	CHECK(theNumNotices == 11, @"every change is announced (%u notices of 11)", theNumNotices);

	theCopy = [[CurvedSpacesControlSettings alloc] initWithUserDefaults:theDefaults];
	CHECK(SameSettings([theCopy keys], [theCopy pad], [theSettings keys], [theSettings pad]),
		@"a new copy of the program reads every setting back");
	CHECK([theCopy pad]->itsButtons[PadA] == CommandFog && [theCopy pad]->itsButtons[PadB] == CommandNone
		&& [theCopy pad]->itsLeftStick == StickTurn && [theCopy pad]->itsRightStick == StickOff
		&& [theCopy pad]->itsInvertedLook && [theCopy pad]->itsTurnSpeed == 1.23 && [theCopy pad]->itsMoveSpeed == 2.5,
		@"the controller's settings as set");

	//	A key given to one command is taken from the command that had it.
	[theSettings setShortcut:Key('f', CMD) forCommand:CommandColorCoding];
	CHECK(ShortcutsAreEqual([theSettings keys]->itsKeys[CommandColorCoding], Key('f', CMD))
		&& [theSettings keys]->itsKeys[CommandFlatComparison].itsKey == 0,
		@"Command-F given to Color Coding is taken from Flat Comparison");

	//	Keys that the program or macOS keeps are refused, and nothing changes.
	theNotices = theNumNotices;
	[theSettings setShortcut:Key(KEY_SPACE, CMD) forCommand:CommandFog];
	[theSettings setShortcut:Key(KEY_TAB, CMD) forCommand:CommandFog];
	[theSettings setShortcut:Key('x', 0) forCommand:CommandFog];
	[theSettings setShortcut:Key(KEY_UP_ARROW, CMD) forCommand:CommandFaster];
	CHECK(ShortcutsAreEqual([theSettings keys]->itsKeys[CommandFog], theDefaultKeys.itsKeys[CommandFog])
		&& ShortcutsAreEqual([theSettings keys]->itsKeys[CommandFaster], theDefaultKeys.itsKeys[CommandFaster])
		&& theNumNotices == theNotices,
		@"Command-Space, Command-Tab, X alone for a menu item and Command-up arrow for flying are refused");

	//	Export… and Import…:  the text, read back after the defaults are restored.
	theText = [theSettings settingsText];
	[theSettings restoreDefaultKeys];
	CHECK(SameSettings([theSettings keys], [theSettings pad], &theDefaultKeys, [theCopy pad]),
		@"Restore Defaults in the Keys tab leaves the controller's settings alone");
	[theSettings restoreDefaultController];
	CHECK(SameSettings([theSettings keys], [theSettings pad], &theDefaultKeys, &theDefaultPad),
		@"and Restore Defaults in the Xbox Controller tab restores the rest");
	theNumRead = [theSettings readSettingsText:theText skippedLines:&theNumSkipped];
	CHECK(theNumRead > 0 && theNumSkipped == 0, @"Import… reads the text that Export… wrote (%u read, %u skipped)",
		theNumRead, theNumSkipped);
	CHECK(ShortcutsAreEqual([theSettings keys]->itsKeys[CommandColorCoding], Key('f', CMD))
		&& [theSettings keys]->itsKeys[CommandFlatComparison].itsKey == 0
		&& SameSettings(&theDefaultKeys, [theSettings pad], &theDefaultKeys, [theCopy pad]),
		@"and every setting is back");
	theCopy = [[CurvedSpacesControlSettings alloc] initWithUserDefaults:theDefaults];
	CHECK(SameSettings([theCopy keys], [theCopy pad], [theSettings keys], [theSettings pad]),
		@"and saved");

	//	A file that holds no settings changes nothing;  a later version's lines are left out.
	theNotices = theNumNotices;
	CHECK([theSettings readSettingsText:@"Dear Tom,\nhere is the file.\n" skippedLines:&theNumSkipped] == 0
		&& theNumNotices == theNotices
		&& SameSettings([theCopy keys], [theCopy pad], [theSettings keys], [theSettings pad]),
		@"a file without settings changes nothing");
	theNumRead = [theSettings readSettingsText:[theText stringByAppendingString:@"key view.time-travel cmd+t\nwarp-speed 9\n"]
					skippedLines:&theNumSkipped];
	CHECK(theNumSkipped == 2 && SameSettings([theCopy keys], [theCopy pad], [theSettings keys], [theSettings pad]),
		@"a later version's lines are left out (%u skipped)", theNumSkipped);

	[[NSNotificationCenter defaultCenter] removeObserver:theObserver];
	[theDefaults removePersistentDomainForName:theSuiteName];
}


#pragma mark -
#pragma mark 4.  the game controller

static void TestGamepad(void)
{
	GCController		*theController;
	GCExtendedGamepad	*theGamepad;
	PadState			theState;
	unsigned int		i;
	bool				theOthersAtRest;

	printf("4.  A game controller's sticks, triggers and buttons\n");

	PadStateFromGamepad(nil, &theState);
	theOthersAtRest = true;
	for (i = 0; i < NumPadButtons; i++)
		theOthersAtRest = theOthersAtRest && theState.itsButtons[i] == 0.0;
	CHECK(theOthersAtRest && theState.itsLeftStick[0] == 0.0 && theState.itsRightStick[1] == 0.0,
		@"no controller holds nothing");

	theController	= [GCController controllerWithExtendedGamepad];
	theGamepad		= [theController extendedGamepad];
	CHECK(theGamepad != nil, @"GameController makes a stand-in controller");
	if (theGamepad == nil)
		return;

	[[theGamepad leftThumbstick]	setValueForXAxis: 0.5	yAxis:-0.25];
	[[theGamepad rightThumbstick]	setValueForXAxis:-1.0	yAxis: 0.75];
	[[theGamepad dpad]				setValueForXAxis: 0.0	yAxis: 1.0];	//	up
	[[theGamepad buttonA]			setValue:1.0];
	[[theGamepad leftShoulder]		setValue:1.0];
	[[theGamepad rightTrigger]		setValue:0.625];
	PadStateFromGamepad(theGamepad, &theState);

	CHECK(theState.itsLeftStick[0] == 0.5 && theState.itsLeftStick[1] == -0.25,
		@"the left stick, x to the right and y upwards (%g, %g)", theState.itsLeftStick[0], theState.itsLeftStick[1]);
	CHECK(theState.itsRightStick[0] == -1.0 && theState.itsRightStick[1] == 0.75,
		@"the right stick (%g, %g)", theState.itsRightStick[0], theState.itsRightStick[1]);
	CHECK(theState.itsButtons[PadA] == 1.0, @"A");
	CHECK(theState.itsButtons[PadLeftBumper] == 1.0, @"LB");
	CHECK(theState.itsButtons[PadRightTrigger] == 0.625, @"RT pressed part way (%g)", theState.itsButtons[PadRightTrigger]);
	CHECK(theState.itsButtons[PadUp] == 1.0 && theState.itsButtons[PadDown] == 0.0
		&& theState.itsButtons[PadLeft] == 0.0 && theState.itsButtons[PadRight] == 0.0,
		@"the direction pad's up");
	theOthersAtRest = true;
	for (i = 0; i < NumPadButtons; i++)
		if (i != PadA && i != PadLeftBumper && i != PadRightTrigger && i != PadUp)
			theOthersAtRest = theOthersAtRest && theState.itsButtons[i] == 0.0;
	CHECK(theOthersAtRest, @"the other buttons at rest");

	//	The buttons that not every controller has.
	[[theGamepad buttonA] setValue:0.0];
	[[theGamepad buttonB] setValue:1.0];
	[[theGamepad buttonX] setValue:1.0];
	[[theGamepad buttonY] setValue:1.0];
	[[theGamepad rightShoulder] setValue:1.0];
	[[theGamepad leftTrigger] setValue:0.25];
	[[theGamepad dpad] setValueForXAxis:-1.0 yAxis:0.0];	//	left
	[[theGamepad buttonMenu] setValue:1.0];
	if ([theGamepad buttonOptions] != nil)
		[[theGamepad buttonOptions] setValue:1.0];
	if ([theGamepad leftThumbstickButton] != nil)
		[[theGamepad leftThumbstickButton] setValue:1.0];
	if ([theGamepad rightThumbstickButton] != nil)
		[[theGamepad rightThumbstickButton] setValue:1.0];
	PadStateFromGamepad(theGamepad, &theState);

	CHECK(theState.itsButtons[PadA] == 0.0 && theState.itsButtons[PadB] == 1.0
		&& theState.itsButtons[PadX] == 1.0 && theState.itsButtons[PadY] == 1.0,
		@"A let go, and B, X and Y");
	CHECK(theState.itsButtons[PadRightBumper] == 1.0 && theState.itsButtons[PadLeftTrigger] == 0.25,
		@"RB, and LT pressed a quarter of the way");
	CHECK(theState.itsButtons[PadLeft] == 1.0 && theState.itsButtons[PadUp] == 0.0, @"the direction pad's left");
	CHECK(theState.itsButtons[PadMenu] == 1.0, @"the Menu button");
	CHECK(theState.itsButtons[PadView] == ([theGamepad buttonOptions] != nil ? 1.0 : 0.0), @"the View button");
	CHECK(theState.itsButtons[PadLeftStickPress] == ([theGamepad leftThumbstickButton] != nil ? 1.0 : 0.0)
		&& theState.itsButtons[PadRightStickPress] == ([theGamepad rightThumbstickButton] != nil ? 1.0 : 0.0),
		@"the sticks pressed in");
	CHECK(theState.itsButtons[PadShare] == 0.0 && theState.itsButtons[PadPaddle1] == 0.0,
		@"no Share button or paddles on a controller that isn't an Xbox controller");

	printf("    the stand-in controller has %s, %s and %s\n",
		[theGamepad buttonOptions] != nil ? "a View button" : "no View button",
		[theGamepad leftThumbstickButton] != nil ? "sticks that press in" : "sticks that don't press in",
		[theGamepad buttonHome] != nil ? "a Home button" : "no Home button");
}


#pragma mark -
#pragma mark 5.  the printed cheat sheet

@interface PageWaiter : NSObject <WKNavigationDelegate>
@property (nonatomic) bool	loaded,
							failed,
							printed,
							printSucceeded;
@end

@implementation PageWaiter
- (void)webView:(WKWebView *)aWebView didFinishNavigation:(WKNavigation *)aNavigation
{
	(void) aWebView; (void) aNavigation;
	[self setLoaded:true];
}
- (void)webView:(WKWebView *)aWebView didFailNavigation:(WKNavigation *)aNavigation withError:(NSError *)anError
{
	(void) aWebView; (void) aNavigation;
	printf("    the page didn't load:  %s\n", [[anError description] UTF8String]);
	[self setFailed:true];
}
- (void)webView:(WKWebView *)aWebView didFailProvisionalNavigation:(WKNavigation *)aNavigation withError:(NSError *)anError
{
	(void) aWebView; (void) aNavigation;
	printf("    the page didn't load:  %s\n", [[anError description] UTF8String]);
	[self setFailed:true];
}
- (void)printOperationDidRun:(NSPrintOperation *)anOperation success:(BOOL)aSuccess contextInfo:(void *)aContext
{
	(void) anOperation; (void) aContext;
	[self setPrintSucceeded:aSuccess];
	[self setPrinted:true];
}
@end

static bool WaitFor(bool (^aCondition)(void), double aTimeLimit)
{
	NSDate	*theDeadline	= [NSDate dateWithTimeIntervalSinceNow:aTimeLimit];

	while ( ! aCondition() && [theDeadline timeIntervalSinceNow] > 0.0)
		[[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];

	return aCondition();
}

//	The page's title, between <h1> and </h1>.
static NSString *PageTitle(NSString *aPage)
{
	NSRange	theStart	= [aPage rangeOfString:@"<h1>"],
			theEnd		= [aPage rangeOfString:@"</h1>"];

	if (theStart.location == NSNotFound || theEnd.location == NSNotFound || theEnd.location < NSMaxRange(theStart))
		return nil;
	return [aPage substringWithRange:NSMakeRange(NSMaxRange(theStart), theEnd.location - NSMaxRange(theStart))];
}

#define PIXELS_PER_POINT	4

//	Version 6.3.4:  a line of type as CoreText draws it, black on white, PIXELS_PER_POINT pixels
//	to the point, and the height and width of its ink, in pixels, measured as PrintAndMeasure()
//	measures the printed page's.
static bool InkOfLine(
	CTLineRef	aLine,
	long		*anInkHeight,
	long		*anInkWidth)
{
	CGRect				theBounds;
	size_t				theWidth,
						theHeight,
						theRowBytes,
						x,
						y;
	CGColorSpaceRef		theColorSpace;
	CGContextRef		theContext;
	const unsigned char	*thePixels,
						*p;
	long				theLeft		= -1,
						theRight	= -1,
						theTop		= -1,
						theBottom	= -1;

	//	The glyphs' outlines with 4 points of white around them.
	theBounds		= CTLineGetBoundsWithOptions(aLine, kCTLineBoundsUseGlyphPathBounds);
	theWidth		= (size_t) ceil((theBounds.size.width  + 8.0) * PIXELS_PER_POINT);
	theHeight		= (size_t) ceil((theBounds.size.height + 8.0) * PIXELS_PER_POINT);
	theColorSpace	= CGColorSpaceCreateDeviceRGB();
	theContext		= CGBitmapContextCreate(NULL, theWidth, theHeight, 8, 0, theColorSpace,
						(CGBitmapInfo) kCGImageAlphaPremultipliedLast);
	CGColorSpaceRelease(theColorSpace);
	if (theContext == NULL)
		return false;
	CGContextSetRGBFillColor(theContext, 1.0, 1.0, 1.0, 1.0);
	CGContextFillRect(theContext, CGRectMake(0.0, 0.0, theWidth, theHeight));
	CGContextScaleCTM(theContext, PIXELS_PER_POINT, PIXELS_PER_POINT);
	CGContextSetTextPosition(theContext, 4.0 - theBounds.origin.x, 4.0 - theBounds.origin.y);
	CTLineDraw(aLine, theContext);	//	in black, the line's text having no color of its own

	thePixels	= (const unsigned char *) CGBitmapContextGetData(theContext);
	theRowBytes	= CGBitmapContextGetBytesPerRow(theContext);
	for (y = 0; y < theHeight; y++)
	{
		for (x = 0; x < theWidth; x++)
		{
			p = thePixels + y * theRowBytes + 4 * x;
			if (p[0] < 128 || p[1] < 128 || p[2] < 128)
			{
				if (theTop < 0)
					theTop = (long) y;
				theBottom = (long) y;
				if (theLeft < 0 || (long) x < theLeft)
					theLeft = (long) x;
				if ((long) x > theRight)
					theRight = (long) x;
			}
		}
	}
	CGContextRelease(theContext);

	if (theTop < 0)
		return false;
	*anInkHeight	= theBottom - theTop + 1;
	*anInkWidth		= theRight - theLeft + 1;
	return true;
}

//	What lies over a page until it has loaded (since version 6.3.18):  in front of all that WebKit has there, as large as the
//	page in any size of its window, and in the window's own color, dark or light.
static void CheckCover(
	WKWebView	*aWebView,
	const char	*aWhat)
{
	NSView				*theCover	= [[aWebView subviews] lastObject];
	const NSRect		theFrame	= [aWebView frame];
	NSBitmapImageRep	*thePicture;
	double				theBrightness;
	int					i;

	CHECK([theCover isKindOfClass:NSClassFromString(@"CurvedSpacesPageCover")], @"%s:  a cover lies in front of all that is in the page (%@)", aWhat, [theCover className]);
	if ( ! [theCover isKindOfClass:NSClassFromString(@"CurvedSpacesPageCover")] )
		return;
	[aWebView setFrameSize:NSMakeSize(NSWidth(theFrame) - 120.0, NSHeight(theFrame) - 80.0)];
	CHECK(NSEqualRects([theCover frame], [aWebView bounds]), @"%s:  the cover is as large as a page that gets smaller", aWhat);
	[aWebView setFrame:theFrame];
	CHECK(NSEqualRects([theCover frame], [aWebView bounds]), @"%s:  the cover is as large as the page", aWhat);
	CHECK([theCover hitTest:NSMakePoint(20.0, 20.0)] == nil, @"%s:  the cover takes no clicks", aWhat);
	for (i = 0; i < 2; i++)
	{
		[[aWebView window] setAppearance:[NSAppearance appearanceNamed:(i == 0 ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua)]];
		thePicture		= [theCover bitmapImageRepForCachingDisplayInRect:[theCover bounds]];
		[theCover cacheDisplayInRect:[theCover bounds] toBitmapImageRep:thePicture];
		theBrightness	= [[[thePicture colorAtX:20 y:20] colorUsingColorSpace:[NSColorSpace sRGBColorSpace]] brightnessComponent];
		CHECK(i == 0 ? theBrightness > 0.05 && theBrightness < 0.2 : theBrightness > 0.95, @"%s:  the cover is %s in a window that is (%g)", aWhat, (i == 0 ? "dark" : "light"), theBrightness);
	}
	[[aWebView window] setAppearance:nil];
}

//	Prints the page to a PDF file on paper of the given size, as the Cheat Sheet window's Print… does
//	(CheatSheetPrintInfo() and CheatSheetPrintOperation()), and measures what it printed.
static void PrintAndMeasure(
	NSString	*aPage,
	double		aTitleSize,		//	in points, as the page sets it
	NSSize		aPaperSize,
	NSURL		*aFile,
	const char	*aWhat)
{
	NSWindow			*theWindow;
	WKWebView			*theWebView;
	PageWaiter			*theWaiter;
	NSPrintInfo			*theBaseInfo,
						*thePrintInfo;
	NSPrintOperation	*theOperation;
	CGPDFDocumentRef	theDocument;
	CGPDFPageRef		thePage;
	CGRect				theBox;
	size_t				theNumPages,
						theWidth,
						theHeight,
						theRowBytes,
						x,
						y;
	CGColorSpaceRef		theColorSpace;
	CGContextRef		theContext;
	const unsigned char	*thePixels,
						*p;
	long				theLeft		= -1,
						theRight	= -1,
						theTop		= -1,
						theBottom	= -1,
						theBandEnd	= -1,
						theBandLeft	= -1,
						theBandRight= -1;
	size_t				theNumWhite	= 0;
	bool				theRowHasInk;
	NSString			*theTitle;
	NSFont				*theTitleFont;
	NSAttributedString	*theTitleText;
	CTLineRef			theTitleLine;
	long				theTitleInkHeight	= 0,
						theTitleInkWidth	= 0;
	double				theHeightScale		= 0.0,
						theWidthScale		= 0.0;

	[[NSFileManager defaultManager] removeItemAtURL:aFile error:NULL];

	//	The page in a web view, in a window that isn't shown.
	theWindow	= [[NSWindow alloc] initWithContentRect:NSMakeRect(0.0, 0.0, 900.0, 808.0)
					styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
	[theWindow setReleasedWhenClosed:NO];
	theWebView	= [[WKWebView alloc] initWithFrame:NSMakeRect(0.0, 0.0, 900.0, 808.0)
					configuration:[[WKWebViewConfiguration alloc] init]];
	theWaiter	= [[PageWaiter alloc] init];
	[theWebView setNavigationDelegate:theWaiter];
	[[theWindow contentView] addSubview:theWebView];
	[theWebView loadHTMLString:aPage baseURL:nil];
	ShowPageOnceLoaded(theWebView);
	CHECK( ! PageShows(theWebView), @"%s:  the page doesn't show before it has loaded", aWhat);
	CheckCover(theWebView, aWhat);
	CHECK(WaitFor(^bool{ return [theWaiter loaded] || [theWaiter failed]; }, 60.0) && [theWaiter loaded],
		@"%s:  WebKit loads the page", aWhat);
	if ( ! [theWaiter loaded] )
		return;
	CHECK(WaitFor(^bool{ return PageShows(theWebView); }, 10.0), @"%s:  then the page shows", aWhat);

	//	The print settings as the Cheat Sheet window makes them, on this paper, saved to a file.
	theBaseInfo = [[NSPrintInfo sharedPrintInfo] copy];
	[theBaseInfo setPaperSize:aPaperSize];
	thePrintInfo = CheatSheetPrintInfo(theBaseInfo);
	[thePrintInfo setJobDisposition:NSPrintSaveJob];
	[[thePrintInfo dictionary] setObject:aFile forKey:NSPrintJobSavingURL];
	CHECK(fabs([thePrintInfo paperSize].width - aPaperSize.width) < 0.5
		&& fabs([thePrintInfo paperSize].height - aPaperSize.height) < 0.5,
		@"%s:  the paper is %g by %g points", aWhat, aPaperSize.width, aPaperSize.height);
	CHECK([thePrintInfo leftMargin] == 36.0 && [thePrintInfo rightMargin] == 36.0
		&& [thePrintInfo topMargin] == 36.0 && [thePrintInfo bottomMargin] == 36.0,
		@"%s:  the print settings have half-inch margins", aWhat);

	theOperation = CheatSheetPrintOperation(theWebView, thePrintInfo);
	CHECK(theOperation != nil, @"%s:  WebKit makes a print operation", aWhat);
	if (theOperation == nil)
		return;
	[theOperation setShowsPrintPanel:NO];
	[theOperation setShowsProgressPanel:NO];
	[theOperation runOperationModalForWindow:theWindow delegate:theWaiter
		didRunSelector:@selector(printOperationDidRun:success:contextInfo:) contextInfo:NULL];
	CHECK(WaitFor(^bool{ return [theWaiter printed]; }, 120.0) && [theWaiter printSucceeded],
		@"%s:  the page prints", aWhat);
	[theWindow close];
	if ( ! [theWaiter printed] )
		return;

	//	One page, the size of the paper.
	theDocument = CGPDFDocumentCreateWithURL((__bridge CFURLRef) aFile);
	CHECK(theDocument != NULL, @"%s:  the PDF file is there", aWhat);
	if (theDocument == NULL)
		return;
	theNumPages = CGPDFDocumentGetNumberOfPages(theDocument);
	CHECK(theNumPages == 1, @"%s:  the cheat sheet is one page (%zu pages)", aWhat, theNumPages);
	thePage = CGPDFDocumentGetPage(theDocument, 1);
	if (thePage == NULL)
	{
		CGPDFDocumentRelease(theDocument);
		return;
	}
	theBox = CGPDFPageGetBoxRect(thePage, kCGPDFMediaBox);
	CHECK(fabs(theBox.size.width - aPaperSize.width) < 1.0 && fabs(theBox.size.height - aPaperSize.height) < 1.0,
		@"%s:  the page is the paper's size (%g by %g points)", aWhat, theBox.size.width, theBox.size.height);

	//	Where the ink is, on the first page drawn PIXELS_PER_POINT pixels to the point.
	theWidth		= (size_t) ceil(theBox.size.width  * PIXELS_PER_POINT);
	theHeight		= (size_t) ceil(theBox.size.height * PIXELS_PER_POINT);
	theColorSpace	= CGColorSpaceCreateDeviceRGB();
	theContext		= CGBitmapContextCreate(NULL, theWidth, theHeight, 8, 0, theColorSpace,
						(CGBitmapInfo) kCGImageAlphaPremultipliedLast);	//	red, green, blue and alpha, a byte each
	CGColorSpaceRelease(theColorSpace);
	CHECK(theContext != NULL, @"%s:  a bitmap to draw the page in", aWhat);
	if (theContext == NULL)
	{
		CGPDFDocumentRelease(theDocument);
		return;
	}
	CGContextSetRGBFillColor(theContext, 1.0, 1.0, 1.0, 1.0);
	CGContextFillRect(theContext, CGRectMake(0.0, 0.0, theWidth, theHeight));
	CGContextScaleCTM(theContext, PIXELS_PER_POINT, PIXELS_PER_POINT);
	CGContextTranslateCTM(theContext, -theBox.origin.x, -theBox.origin.y);
	CGContextDrawPDFPage(theContext, thePage);

	thePixels	= (const unsigned char *) CGBitmapContextGetData(theContext);
	theRowBytes	= CGBitmapContextGetBytesPerRow(theContext);
	for (y = 0; y < theHeight; y++)	//	the first row is the top of the page
	{
		theRowHasInk = false;
		for (x = 0; x < theWidth; x++)
		{
			p = thePixels + y * theRowBytes + 4 * x;
			if (p[0] > 250 && p[1] > 250 && p[2] > 250)
				theNumWhite++;
			if (p[0] < 128 || p[1] < 128 || p[2] < 128)
			{
				theRowHasInk = true;
				if (theLeft < 0 || (long) x < theLeft)
					theLeft = (long) x;
				if ((long) x > theRight)
					theRight = (long) x;
				if (theBandEnd < 0)	//	still in the first band of ink, the title
				{
					if (theBandLeft < 0 || (long) x < theBandLeft)
						theBandLeft = (long) x;
					if ((long) x > theBandRight)
						theBandRight = (long) x;
				}
			}
		}
		if (theRowHasInk)
		{
			if (theTop < 0)
				theTop = (long) y;
			theBottom = (long) y;
		}
		else if (theTop >= 0 && theBandEnd < 0)
			theBandEnd = (long) y;	//	the first row without ink below the title
	}
	CGContextRelease(theContext);
	CGPDFDocumentRelease(theDocument);

	CHECK(theNumWhite > 0.8 * (double) (theWidth * theHeight), @"%s:  the paper stays white (%.0f percent of it)", aWhat,
		100.0 * (double) theNumWhite / (double) (theWidth * theHeight));
	CHECK(theTop >= 0, @"%s:  the page isn't blank", aWhat);
	if (theTop < 0)
		return;

	//	The type as printed against the type as it is:  the title's ink, against the ink of the
	//	title as CoreText draws it in the system font, bold, at the page's size, measured the same
	//	way (version 6.3.4;  6.3.3 took the height of the glyphs' outlines, and found about the
	//	same).
	theTitle		= PageTitle(aPage);
	theTitleFont	= [NSFont systemFontOfSize:aTitleSize weight:NSFontWeightBold];
	if (theTitle != nil && theTitleFont != nil && theBandEnd > theTop)
	{
		theTitleText	= [[NSAttributedString alloc] initWithString:theTitle
							attributes:@{(__bridge NSString *) kCTFontAttributeName : theTitleFont}];
		theTitleLine	= CTLineCreateWithAttributedString((__bridge CFAttributedStringRef) theTitleText);
		if (InkOfLine(theTitleLine, &theTitleInkHeight, &theTitleInkWidth))
		{
			theHeightScale	= (double) (theBandEnd - theTop) / (double) theTitleInkHeight;
			theWidthScale	= (double) (theBandRight - theBandLeft + 1) / (double) theTitleInkWidth;
		}
		CFRelease(theTitleLine);
	}

	printf("    %s:  %zu page;  margins %.1f left, %.1f right, %.1f top, %.1f bottom (points);  "
			"type printed at %.2f of its size (%.2f by the title's width)\n",
		aWhat, theNumPages,
		(double) theLeft / PIXELS_PER_POINT,
		(double) (theWidth - 1 - theRight) / PIXELS_PER_POINT,
		(double) theTop / PIXELS_PER_POINT,
		(double) (theHeight - 1 - theBottom) / PIXELS_PER_POINT,
		theHeightScale, theWidthScale);

	//	Half-inch margins, with the type's own spacing:  the title's capital C starts a point
	//	or so inside the left margin, and its line's leading puts its tallest letter 1 to 4 points
	//	below the top margin.  Nothing in the right or bottom margins.
	CHECK(theLeft >= 35 * PIXELS_PER_POINT && theLeft <= 39 * PIXELS_PER_POINT,
		@"%s:  the left margin is half an inch (%.1f points)", aWhat, (double) theLeft / PIXELS_PER_POINT);
	CHECK(theTop >= 36 * PIXELS_PER_POINT && theTop <= 44 * PIXELS_PER_POINT,
		@"%s:  the top margin is half an inch (%.1f points)", aWhat, (double) theTop / PIXELS_PER_POINT);
	CHECK((long) theWidth - 1 - theRight >= 35 * PIXELS_PER_POINT,
		@"%s:  nothing in the right margin (%.1f points)", aWhat, (double) (theWidth - 1 - theRight) / PIXELS_PER_POINT);
	CHECK((long) theHeight - 1 - theBottom >= 35 * PIXELS_PER_POINT,
		@"%s:  nothing in the bottom margin (%.1f points)", aWhat, (double) (theHeight - 1 - theBottom) / PIXELS_PER_POINT);
	//	Version 6.3.4:  on GitHub's Mac (macOS 26, December 2026) the printed title is 3% wider than
	//	CoreText draws it, and 5% (at 15.2 points) to 8% (at 9.9 points) taller.  Why isn't known:
	//	WebKit may draw the system font a little differently (its optical sizes, say) or scale the
	//	page a little to fit the paper.  The type is no smaller than set, and a page shrunk to fit,
	//	as WebKit can shrink one (to 0.8 of its size), or points taken for pixels (0.75 or 1.33)
	//	would fall well outside these bounds.
	CHECK(theHeightScale > 0.95 && theHeightScale < 1.12,
		@"%s:  the type is printed at its own size (%.2f of it, by the title's height)", aWhat, theHeightScale);
	CHECK(theWidthScale > 0.97 && theWidthScale < 1.06,
		@"%s:  the type is printed at its own size (%.2f of it, by the title's width)", aWhat, theWidthScale);
}

static void SetEverything(KeySettings *aKeys, PadSettings *aPad)	//	as test 14 does
{
	unsigned int	i,
					n	= 0;
	KeyShortcut		k;

	SetDefaultKeys(aKeys);
	SetDefaultPad(aPad);
	for (i = 0; i < FIRST_MENU_COMMAND; i++)
		aKeys->itsKeys[i] = Key((uint16_t) ('a' + i), 0);
	for (i = FIRST_MENU_COMMAND; i < NumCommands; i++)
	{
		do
		{
			k = (n < 26 ? Key((uint16_t) ('a' + n), CTRL | OPT | CMD)
			  : n < 36 ? Key((uint16_t) ('0' + n - 26), CTRL | OPT | CMD)
			  : Key((uint16_t) (KEY_F1 + n - 36), SHIFT | CTRL));
			n++;
		} while (CheckShortcut((Command) i, k) != ShortcutOK);
		aKeys->itsKeys[i] = k;
	}
	for (i = 0; i < NumPadButtons; i++)
		aPad->itsButtons[i] = (Command) (FIRST_MENU_COMMAND + 3 * i % (NumCommands - FIRST_MENU_COMMAND));
	aPad->itsInvertedLook = true;
}

static void TestPrintedCheatSheet(const char *aVersion)
{
	NSString					*theSuiteName	= @"test-controls-mac";
	NSUserDefaults				*theDefaults;
	CurvedSpacesControlSettings	*theSettings;
	KeySettings					theKeys;
	PadSettings					thePad;
	size_t						theLength;
	char						*theText;
	NSString					*thePage,
								*theAllPage;
	NSURL						*theFolder;
	double						theTitleSize,
								theAllTitleSize;
	const NSSize				theLetter	= {612.0, 792.0},
								theA4		= {595.2756, 841.8898};	//	210 by 297 millimeters

	printf("5.  The cheat sheet as WebKit prints it\n");

	theFolder = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"test-controls-mac"]
					isDirectory:YES];
	[[NSFileManager defaultManager] createDirectoryAtURL:theFolder withIntermediateDirectories:YES attributes:nil error:NULL];

	theDefaults = [[NSUserDefaults alloc] initWithSuiteName:theSuiteName];
	[theDefaults removePersistentDomainForName:theSuiteName];

	//	The default settings.
	theSettings		= [[CurvedSpacesControlSettings alloc] initWithUserDefaults:theDefaults];
	thePage			= [theSettings cheatSheetHTMLForVersion:@(aVersion)];
	theTitleSize	= 1.6 * 9.5 * CheatSheetScale([theSettings keys], [theSettings pad]);
	CHECK([thePage containsString:@"@page { margin: 0.5in; }"] && ! [thePage containsString:@"size: letter"],
		@"the page takes the paper from the print settings, with half-inch margins");
	CHECK([thePage containsString:@"@media screen { body { font-size: 14pt;"],
		@"on the screen the type is larger");
	CHECK(CheatSheetScale([theSettings keys], [theSettings pad]) == 1.0, @"with the defaults, the type is 9.5 points");

	//	Every key and button set.
	SetEverything(&theKeys, &thePad);
	theLength	= WriteSettingsText(&theKeys, &thePad, NULL, 0);
	theText		= malloc(theLength + 1);
	WriteSettingsText(&theKeys, &thePad, theText, theLength + 1);
	CHECK([theSettings readSettingsText:@(theText) skippedLines:NULL] > 0
		&& SameSettings([theSettings keys], [theSettings pad], &theKeys, &thePad),
		@"the settings take every key and button set");
	free(theText);
	theAllPage		= [theSettings cheatSheetHTMLForVersion:@(aVersion)];
	theAllTitleSize	= 1.6 * 9.5 * CheatSheetScale([theSettings keys], [theSettings pad]);
	printf("    with every key and button set, the type is %.2f points\n", 9.5 * CheatSheetScale([theSettings keys], [theSettings pad]));

	PrintAndMeasure(thePage,	theTitleSize,		theLetter,	[theFolder URLByAppendingPathComponent:@"letter.pdf"],
		"letter paper, the default settings");
	PrintAndMeasure(thePage,	theTitleSize,		theA4,		[theFolder URLByAppendingPathComponent:@"A4.pdf"],
		"A4 paper, the default settings");
	PrintAndMeasure(theAllPage,	theAllTitleSize,	theLetter,	[theFolder URLByAppendingPathComponent:@"letter-all.pdf"],
		"letter paper, every key and button set");
	PrintAndMeasure(theAllPage,	theAllTitleSize,	theA4,		[theFolder URLByAppendingPathComponent:@"A4-all.pdf"],
		"A4 paper, every key and button set");

	//	Since version 6.3.18 the page is dark in a dark window.  Its print is what it was.
	[NSApp setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
	PrintAndMeasure(thePage,	theTitleSize,		theLetter,	[theFolder URLByAppendingPathComponent:@"letter-dark.pdf"],
		"letter paper, from a dark window");
	[NSApp setAppearance:nil];

	printf("    the PDF files are in %s\n", [[theFolder path] UTF8String]);
	[theDefaults removePersistentDomainForName:theSuiteName];
}


#pragma mark -
#pragma mark 6.  the Preferences page

//	The names under which the choices are saved.  A later version must keep them, or it would lose
//	the choices of everyone who has this one.
static NSString	* const kSavedOn		= @"HoverExplanations",
				* const kSavedDelay		= @"HoverExplanations.Delay",
				* const kSavedSize		= @"HoverExplanations.TextSize",
				* const kSavedColors	= @"WindowColors",
				* const kSavedButtons	= @"ButtonSize",	//	version 6.3.18
				* const kSavedHowToFly	= @"HowToFlyAtLaunch",
				* const kSavedOther		= @"SomethingElseOfTheProgram";

static NSNumber *SavedNumber(NSString *aName)	//	as the next launch finds it, or nil
{
	//	A program without a bundle, as this test is, saves under its own name.  The usual choices, which the
	//	program only registers, aren't among what is saved.
	id	theValue	= [[[NSUserDefaults standardUserDefaults] persistentDomainForName:[[NSProcessInfo processInfo] processName]] objectForKey:aName];

	return [theValue isKindOfClass:[NSNumber class]] ? theValue : nil;
}

static NSInteger ShownBy(CurvedSpacesPreference *aPreference)	//	by its box or its list
{
	if ([[aPreference control] isKindOfClass:[NSPopUpButton class]])
		return [(NSPopUpButton *) [aPreference control] indexOfSelectedItem];
	return ([(NSButton *) [aPreference control] state] == NSControlStateValueOn ? 1 : 0);
}

static void Choose(CurvedSpacesPreference *aPreference, NSInteger aValue)	//	with its box or its list, as a click does
{
	NSControl	*theControl	= [aPreference control];

	if ([theControl isKindOfClass:[NSPopUpButton class]])
		[(NSPopUpButton *) theControl selectItemAtIndex:aValue];
	else
		[(NSButton *) theControl setState:(aValue != 0 ? NSControlStateValueOn : NSControlStateValueOff)];
	(void) [NSApp sendAction:[theControl action] to:[theControl target] from:theControl];
}

static void CheckChoices(NSArray<CurvedSpacesPreference *> *somePreferences, const NSInteger *someValues, NSString *aWhen)
{
	//	the values themselves, and what the page shows
	for (NSUInteger i = 0; i < [somePreferences count]; i++)
		CHECK([somePreferences[i] value] == someValues[i] && ShownBy(somePreferences[i]) == someValues[i], @"%@:  “%@” is %ld (it is %ld, and the page shows %ld)", aWhen,
			[somePreferences[i] title], (long) someValues[i], (long) [somePreferences[i] value], (long) ShownBy(somePreferences[i]));
}

static void TestPreferencesPage(void)
{
	NSUserDefaults						*theDefaults	= [NSUserDefaults standardUserDefaults];
	CurvedSpacesControlSettings			*theSettings	= [CurvedSpacesControlSettings sharedSettings];
	CurvedSpacesExplainer				*theExplainer	= [CurvedSpacesExplainer sharedExplainer];
	CurvedSpacesPreferencesPage			*thePage		= [CurvedSpacesPreferencesPage sharedPage];
	NSArray<NSString *>					*theNames		= @[kSavedOn, kSavedDelay, kSavedSize, kSavedColors, kSavedButtons, kSavedHowToFly, kSavedOther];
	NSArray<CurvedSpacesPreference *>	*thePreferences;
	CurvedSpacesPreference				*theOwn;
	NSMenu								*theMenu;
	NSMenuItem							*theItem;
	NSView								*theView;
	NSButton							*theButton		= nil;
	__block NSInteger					theOwnValue		= 2;
	NSInteger							theValues[6]	= {1, 1, 1, ColorsFollowMac, DEFAULT_LOOK_SIZE, 2},
										theNumMarks,
										i,
										j;
	NSUInteger							p;
	unsigned int						theNumBoxes		= 0,
										theNumLists		= 0,
										theNumLabels	= 0;
	KeyShortcut							theOldKey;
	const char							*theFault;

	printf("6.  The Preferences page\n");

	//	A Mac that has never made a choice
	for (NSString *theName in theNames)
		[theDefaults removeObjectForKey:theName];
	[theSettings restoreDefaultKeys];
	CHECK([theExplainer isOn], @"the explanations start on");
	CHECK([theExplainer delay] == DEFAULT_EXPLANATION_DELAY && DEFAULT_EXPLANATION_DELAY == 0.5, @"they come after half a second (%g)", [theExplainer delay]);
	CHECK([theExplainer textSize] == DEFAULT_EXPLANATION_SIZE && DEFAULT_EXPLANATION_SIZE == 16.0, @"in letters of 16 points (%g)", [theExplainer textSize]);
	CHECK(ColorsChoiceSetting() == ColorsFollowMac, @"the colors follow the Mac");
	ApplyColorsChoice();
	CHECK([NSApp appearance] == nil, @"and so the program has none of its own");
	CHECK(ChosenLookFactor() == 1.25 && gLookSizes[DEFAULT_LOOK_SIZE].itsFactor == 1.25, @"buttons and letters are a quarter larger than the Mac's (%g)", ChosenLookFactor());
	CHECK(HowToFlyOpensAtLaunch(), @"How to Fly opens with the program");
	for (NSString *theName in theNames)
		CHECK(SavedNumber(theName) == nil, @"reading the choices saves nothing (%@)", theName);

	//	One more choice, as another part of the program adds it, with a line between the items, one that
	//	can't be chosen, and a check mark and an action left from the menu that they come from
	theMenu = MenuWithExplanations(@[@"First", @"Second", @"Third", @"Fourth"], @[@"Is the first.", @"Is the second.", @"Is the third.", @"Is the fourth."]);
	[theMenu insertItem:[NSMenuItem separatorItem] atIndex:3];
	[[theMenu itemAtIndex:1] setEnabled:NO];
	[[theMenu itemAtIndex:0] setState:NSControlStateValueOn];
	[[theMenu itemAtIndex:0] setAction:@selector(terminate:)];
	theOwn = [CurvedSpacesPreference listWithTitle:@"The test's own:" explanation:@"Chooses one of four, for the test." menu:theMenu usualValue:2
				getter:^NSInteger { return theOwnValue; } setter:^(NSInteger aValue) { theOwnValue = aValue; }];
	[theOwn setNote:^NSString * { return [NSString stringWithFormat:@"Number %ld.", (long) theOwnValue]; }];
	[thePage addSection:@"The test" preferences:@[theOwn]];
	thePreferences = [thePage preferences];
	CHECK([thePreferences count] == 6 && [thePreferences lastObject] == theOwn, @"the page has the five choices made here, and the added one (%lu)",
		(unsigned long) [thePreferences count]);
	if ([thePreferences count] != 6)
		return;

	//	The page
	theView = [thePage viewWithSize:NSMakeSize(640.0, 560.0)];
	CHECK([thePage viewWithSize:NSMakeSize(640.0, 560.0)] == theView, @"it's made once");
	for (NSView *theSubview in [theView subviews])
	{
		CHECK(NSContainsRect([theView bounds], OwnFrame(theSubview)), @"%@ is within the page", [theSubview explanation] != nil ? [theSubview explanation] : [theSubview className]);
		for (NSView *theOther in [theView subviews])
			if (theOther != theSubview)
				CHECK( ! NSIntersectsRect(NSInsetRect(OwnFrame(theSubview), 2.0, 2.0), NSInsetRect(OwnFrame(theOther), 2.0, 2.0)), @"nothing on the page covers another (%@ and %@)",
					NSStringFromRect(OwnFrame(theSubview)), NSStringFromRect(OwnFrame(theOther)));
		if ([theSubview isKindOfClass:[NSTextField class]])
		{
			if ( ! [[(NSTextField *) theSubview stringValue] hasSuffix:@":"] )
				continue;
			theNumLabels++;
		}
		else
		if ([theSubview isKindOfClass:[NSPopUpButton class]])
			theNumLists++;
		else
		{
			if ([[(NSButton *) theSubview title] isEqualToString:@"Back to the Usual Settings"])
				theButton = (NSButton *) theSubview;
			else
				theNumBoxes++;
		}
		theFault = WhatIsWrongWithExplanation([[theSubview explanation] UTF8String]);
		CHECK(theSubview == [theOwn control] || theFault == NULL || [[theSubview explanation] isEqualToString:[[theOwn control] explanation]],
			@"%@ explains itself (%s:  “%@”)", [theSubview className], theFault, [theSubview explanation]);
	}
	CHECK(theNumBoxes == 1 && theNumLists == 5 && theNumLabels == 5 && theButton != nil, @"it has a box, five lists with their names, and the button (%u, %u, %u)",
		theNumBoxes, theNumLists, theNumLabels);
	CheckChoices(thePreferences, theValues, @"at first");
	for (p = 0; p < 5; p++)
		CHECK([thePreferences[p] usualValue] == theValues[p], @"“%@” is as the program comes", [thePreferences[p] title]);

	//	Each choice, made with its box or its list.  The chosen item, and no other, has the check mark.
	for (p = 0; p < 6; p++)
		for (i = 0; i < (p == 0 ? 2 : [(NSPopUpButton *) [thePreferences[p] control] numberOfItems]); i++)
		{
			if (p == 5 && (i == 1 || i == 3))	//	the one that can't be chosen, and the line
				continue;
			Choose(thePreferences[p], i);
			theValues[p] = i;
			CheckChoices(thePreferences, theValues, [NSString stringWithFormat:@"“%@”, choice %ld", [thePreferences[p] title], (long) i]);
			theNumMarks = 0;
			if (p > 0)
				for (j = 0; j < [(NSPopUpButton *) [thePreferences[p] control] numberOfItems]; j++)
					if ([[(NSPopUpButton *) [thePreferences[p] control] itemAtIndex:j] state] == NSControlStateValueOn)
						theNumMarks += (j == i ? 1 : 100);
			CHECK(p == 0 || theNumMarks == 1, @"“%@”:  only the chosen item has the check mark", [thePreferences[p] title]);
			if (p == 0)
				CHECK([theExplainer isOn] == (i != 0) && [SavedNumber(kSavedOn) integerValue] == i, @"on or off is saved (%@)", SavedNumber(kSavedOn));
			if (p == 1)
				CHECK([theExplainer delay] == gExplanationDelays[i].itsValue && [SavedNumber(kSavedDelay) doubleValue] == gExplanationDelays[i].itsValue,
					@"how soon is saved (%@)", SavedNumber(kSavedDelay));
			if (p == 2)
				CHECK([theExplainer textSize] == gExplanationSizes[i].itsValue && [SavedNumber(kSavedSize) doubleValue] == gExplanationSizes[i].itsValue,
					@"the letters' size is saved (%@)", SavedNumber(kSavedSize));
			if (p == 3)
				CHECK([SavedNumber(kSavedColors) integerValue] == i && (i == ColorsFollowMac ? [NSApp appearance] == nil :
						[[[NSApp appearance] name] isEqualToString:(i == ColorsLight ? NSAppearanceNameAqua : NSAppearanceNameDarkAqua)]),
					@"the colors are saved (%@), and the windows have them (%@)", SavedNumber(kSavedColors), [[NSApp appearance] name]);
			if (p == 4)
				CHECK(ChosenLookFactor() == gLookSizes[i].itsFactor && [SavedNumber(kSavedButtons) doubleValue] == gLookSizes[i].itsFactor,
					@"the size of buttons and letters is saved (%@)", SavedNumber(kSavedButtons));
		}
	CHECK(theOwnValue == 4, @"the added choice is made where it belongs (%ld)", (long) theOwnValue);

	//	A choice made elsewhere, as the key does, shows on the page.
	[theExplainer setOn:false];
	[theExplainer setDelay:gExplanationDelays[2].itsValue];
	SetColorsChoice(ColorsLight);
	[thePage refresh];
	theValues[0] = 0;
	theValues[1] = 2;
	theValues[3] = ColorsLight;
	CheckChoices(thePreferences, theValues, @"chosen elsewhere");

	//	What an older or a later version, or a careless hand, may have saved
	[theDefaults setDouble:0.7 forKey:kSavedDelay];
	[theDefaults setDouble:100.0 forKey:kSavedSize];
	[theDefaults setInteger:9 forKey:kSavedColors];
	[theDefaults setDouble:1.4 forKey:kSavedButtons];
	ApplyColorsChoice();	//	as the program does when it opens
	CHECK([NSApp appearance] == nil, @"colors that make no sense follow the Mac (%@)", [[NSApp appearance] name]);
	[thePage refresh];
	theValues[1] = 1;
	theValues[2] = NUM_EXPLANATION_SIZES - 1;
	theValues[3] = ColorsFollowMac;
	theValues[4] = NUM_LOOK_SIZES - 1;
	CheckChoices(thePreferences, theValues, @"saved by another version");

	//	The line under the box names the key as it's set.
	CHECK([[thePreferences[0] note]() containsString:@"  \\  "] && [[thePreferences[0] note]() containsString:@"above Return"], @"the page names the key (“%@”)",
		[thePreferences[0] note]());
	theOldKey = [theSettings keys]->itsKeys[CommandHoverExplanations];
	[theSettings setShortcut:Key('j', CMD | SHIFT) forCommand:CommandHoverExplanations];
	CHECK([[thePreferences[0] note]() containsString:@"⇧⌘J"] && ! [[thePreferences[0] note]() containsString:@"above Return"], @"and a new one (“%@”)",
		[thePreferences[0] note]());
	[theSettings setShortcut:Key(0, 0) forCommand:CommandHoverExplanations];
	CHECK([[thePreferences[0] note]() containsString:@"No key"], @"and says when it has none (“%@”)", [thePreferences[0] note]());

	//	Back to the Usual Settings:  the choices on the page, and nothing else
	[theDefaults setInteger:7 forKey:kSavedOther];
	SetHowToFlyOpensAtLaunch(false);	//	(not on this page here:  the program's other parts add it)
	(void) [NSApp sendAction:[theButton action] to:[theButton target] from:theButton];
	for (p = 0; p < 6; p++)
		theValues[p] = [thePreferences[p] usualValue];
	CheckChoices(thePreferences, theValues, @"back to usual");
	CHECK([theExplainer isOn] && [theExplainer delay] == 0.5 && [theExplainer textSize] == 16.0 && ColorsChoiceSetting() == ColorsFollowMac && [NSApp appearance] == nil
		&& ChosenLookFactor() == 1.25 && theOwnValue == 2, @"everything on the page is as the program comes");
	CHECK([theSettings keys]->itsKeys[CommandHoverExplanations].itsKey == 0, @"the keys stay as they are");
	CHECK([SavedNumber(kSavedOther) integerValue] == 7, @"and so does what other parts have saved");
	CHECK( ! HowToFlyOpensAtLaunch() && SavedNumber(kSavedHowToFly) != nil && [SavedNumber(kSavedHowToFly) integerValue] == 0, @"How to Fly stays away once it's turned off");
	SetHowToFlyOpensAtLaunch(true);
	CHECK(HowToFlyOpensAtLaunch(), @"and comes back");

	[theSettings setShortcut:theOldKey forCommand:CommandHoverExplanations];
	CHECK([[thePreferences[0] note]() containsString:@"  \\  "], @"the usual key is back (“%@”)", [thePreferences[0] note]());
	theItem = [theMenu itemAtIndex:0];
	CHECK([theItem action] != @selector(terminate:), @"an item of the page's lists does nothing by itself");
	[theSettings restoreDefaultKeys];
	for (NSString *theName in theNames)
		[theDefaults removeObjectForKey:theName];
}

static void TestPreferencesScroll(void)
{
	//	In a window too low for the page, it scrolls down to its button at the end, and never sideways.  In a
	//	high one it stands at the top.
	CurvedSpacesPreferencesPage	*thePage		= [[CurvedSpacesPreferencesPage alloc] init];
	NSScrollView				*theScroll		= [thePage scrollViewWithSize:NSMakeSize(640.0, 160.0)];
	NSView						*theDocument	= [theScroll documentView],
								*theView		= [[theDocument subviews] firstObject];
	NSRect						thePart;
	NSPoint						theTop;
	CGFloat						theHighest		= 0.0,
								theLowest		= 1.0e9;
	bool						theButtonFlag	= false;

	printf("    the page needs %g points\n", [thePage heightNeeded]);
	CHECK([thePage heightNeeded] > 200.0 && NSHeight([theDocument frame]) == [thePage heightNeeded] && [[theDocument subviews] count] == 1
		&& NSEqualSizes([theView frame].size, [theDocument frame].size), @"the whole page is there to scroll (%@, %@)", NSStringFromRect([theDocument frame]), NSStringFromRect([theView frame]));
	CHECK([theDocument isFlipped] && NSMinY([[theScroll contentView] bounds]) == 0.0, @"its top is in sight at first (%@)", NSStringFromRect([[theScroll contentView] bounds]));
	CHECK(NSWidth([theDocument frame]) <= NSWidth([[theScroll contentView] bounds]) + 0.5, @"nothing scrolls sideways (%g of %g)",
		NSWidth([theDocument frame]), NSWidth([[theScroll contentView] bounds]));
	for (NSView *theSubview in [theView subviews])
	{
		theHighest	= fmax(theHighest, NSMaxY(OwnFrame(theSubview)));
		theLowest	= fmin(theLowest, NSMinY(OwnFrame(theSubview)));
		CHECK(NSContainsRect([theView bounds], OwnFrame(theSubview)), @"%@ is within the page", [theSubview explanation] != nil ? [theSubview explanation] : [theSubview className]);
		for (NSView *theOther in [theView subviews])
			if (theOther != theSubview)
				CHECK( ! NSIntersectsRect(NSInsetRect(OwnFrame(theSubview), 2.0, 2.0), NSInsetRect(OwnFrame(theOther), 2.0, 2.0)), @"nothing on the page covers another (%@ and %@)",
					NSStringFromRect(OwnFrame(theSubview)), NSStringFromRect(OwnFrame(theOther)));
		(void) [theSubview scrollRectToVisible:[theSubview bounds]];
		thePart = NSIntersectionRect([theSubview visibleRect], [theSubview bounds]);
		CHECK(NSWidth(thePart) >= NSWidth([theSubview bounds]) - 0.5 && NSHeight(thePart) >= NSHeight([theSubview bounds]) - 0.5, @"it scrolls into sight (%@ of %@)",
			NSStringFromRect(thePart), NSStringFromRect([theSubview bounds]));
		if ([theSubview isKindOfClass:[NSButton class]] && [[(NSButton *) theSubview title] isEqualToString:@"Back to the Usual Settings"])
			theButtonFlag = true;
	}
	CHECK(theButtonFlag, @"with the button Back to the Usual Settings");
	CHECK(theHighest > [thePage heightNeeded] - 16.0 && theLowest < 16.0, @"the page is as high as its choices, and no higher (%g to %g of %g)", theLowest, theHighest, [thePage heightNeeded]);

	[[theScroll contentView] scrollToPoint:NSZeroPoint];
	[theScroll setFrameSize:NSMakeSize(700.0, 900.0)];
	[theScroll tile];
	theTop = [theDocument convertPoint:NSZeroPoint toView:theScroll];
	CHECK(fabs(theTop.y - ([theScroll isFlipped] ? 0.0 : 900.0)) < 1.0 && fabs(NSWidth([theDocument frame]) - NSWidth([[theScroll contentView] bounds])) < 1.0
		&& NSHeight([theDocument frame]) == [thePage heightNeeded] && NSWidth([theView frame]) == NSWidth([theDocument frame]),
		@"in a larger window it stands at the top, as wide as the window (%@, %@)", NSStringFromPoint(theTop), NSStringFromRect([theDocument frame]));
}


#pragma mark -
#pragma mark 7.  a key set in the Settings window

//	What the test needs of CurvedSpacesSettings.m beside what its header has
@interface CurvedSpacesSettingsWindowController (TestNeeds)
- (NSEvent *)recordEvent:(NSEvent *)anEvent;
@end

static CurvedSpacesSettingsWindowController	*gKeysWindow	= nil;
static NSPanel								*gKeysPanel		= nil;
static NSTableView							*gKeyTable		= nil;
static NSButton								*gSetKeyButton	= nil,
											*gNoKeyButton	= nil,
											*gDefaultButton	= nil;

static NSInteger RowOf(Command aCommand)	//	-1 if the list doesn't have it
{
	const NSUInteger	theRow	= [(NSArray *) [gKeysWindow valueForKey:@"itsKeyRows"] indexOfObject:@((NSInteger) aCommand)];

	return (theRow != NSNotFound ? (NSInteger) theRow : -1);
}

static NSString *KeyShownFor(Command aCommand)	//	in its row
{
	NSTableCellView	*theCell	= [gKeyTable viewAtColumn:1 row:RowOf(aCommand) makeIfNecessary:YES];

	return ([theCell isKindOfClass:[CurvedSpacesRowCell class]] && [theCell textField] != nil ? [[theCell textField] stringValue] : @"no text");
}

static void CheckKeysWindow(Command aChosen, bool aWaitsFlag, NSString *aKeyText, NSString *aMessagePart, NSString *aWhen)
{
	//	The chosen command, whether it waits for a key, and what its row, the button and the line below the list say
	NSString	*theMessage	= [(NSTextField *) [gKeysWindow valueForKey:@"itsKeyMessage"] stringValue];
	NSInteger	theWaiting	= [[gKeysWindow valueForKey:@"itsRecordingCommand"] integerValue];

	CHECK([gKeyTable selectedRow] == RowOf(aChosen), @"%@:  “%@” is chosen (row %ld of %ld)", aWhen, Title(aChosen), (long) [gKeyTable selectedRow], (long) RowOf(aChosen));
	CHECK(theWaiting == (NSInteger)(aWaitsFlag ? aChosen : CommandNone), @"%@:  it %s for a key (%ld)", aWhen, (aWaitsFlag ? "waits" : "doesn't wait"), (long) theWaiting);
	CHECK([gSetKeyButton isEnabled] && [[gSetKeyButton title] isEqualToString:(aWaitsFlag ? @"Stop" : @"Set Key…")], @"%@:  the button says what it does (“%@”, %s)", aWhen,
		[gSetKeyButton title], ([gSetKeyButton isEnabled] ? "not dimmed" : "dimmed"));
	CHECK([KeyShownFor(aChosen) isEqualToString:aKeyText], @"%@:  its row shows “%@” (“%@”)", aWhen, aKeyText, KeyShownFor(aChosen));
	CHECK(aMessagePart == nil ? [theMessage length] == 0 : [theMessage containsString:aMessagePart], @"%@:  the line below says %@ (“%@”)", aWhen,
		(aMessagePart != nil ? aMessagePart : @"nothing"), theMessage);
}

static bool PressKeyThere(NSEvent *aKeyPress)	//	true if the Settings window keeps the key press for itself
{
	//	The window takes keys only while the keyboard is its own, which it never is in a program that isn't in front.
	//	So for the moment of the key press it's told that it has the keyboard.
	Method		theMethod	= class_getInstanceMethod(object_getClass(gKeysPanel), @selector(isKeyWindow));
	IMP			theOld		= method_setImplementation(theMethod, imp_implementationWithBlock(^BOOL(NSWindow *aWindow) { return aWindow == gKeysPanel; }));
	const bool	theKept		= ([gKeysWindow recordEvent:aKeyPress] == nil);

	(void) method_setImplementation(theMethod, theOld);
	return theKept;
}

static NSButton *ButtonNamed(NSView *aView, NSString *aTitle)
{
	NSButton	*theButton;

	if ([aView isKindOfClass:[NSButton class]] && [[(NSButton *) aView title] isEqualToString:aTitle])
		return (NSButton *) aView;
	for (NSView *theSubview in [aView subviews])
		if ((theButton = ButtonNamed(theSubview, aTitle)) != nil)
			return theButton;
	return nil;
}

static void AnswerKeyQuestion(NSString *aTitle)	//	that comes before a key goes from one command to another
{
	NSButton	*theButton;

	CHECK(WaitFor(^bool(void) { return [gKeysPanel attachedSheet] != nil; }, 5.0), @"the question comes");
	theButton = ButtonNamed([[gKeysPanel attachedSheet] contentView], aTitle);
	CHECK(theButton != nil, @"it has the button “%@”", aTitle);
	if (theButton != nil)
		[theButton performClick:nil];
	else
	if ([gKeysPanel attachedSheet] != nil)
		[gKeysPanel endSheet:[gKeysPanel attachedSheet]];
	CHECK(WaitFor(^bool(void) { return [gKeysPanel attachedSheet] == nil; }, 5.0), @"which closes it");
}

static void ChooseInBar(CurvedSpacesTabBar *aBar, NSTabView *aTabView, NSString *aTab)	//	as a click on its name does
{
	NSMutableArray<NSString *>	*theChosen	= [NSMutableArray array];

	for (CurvedSpacesButton *theTab in [aBar tabs])
		if ([[theTab identifier] isEqualToString:aTab])
			[theTab performClick:nil];
	for (CurvedSpacesButton *theTab in [aBar tabs])
		if ([theTab state] == NSControlStateValueOn)
			[theChosen addObject:[theTab identifier]];
	CHECK([theChosen count] == 1 && [theChosen[0] isEqualToString:aTab] && [[[aTabView selectedTabViewItem] identifier] isEqual:aTab],
		@"the tab “%@” is in sight, and the bar shows it alone in its color (%@)", aTab, [theChosen componentsJoinedByString:@", "]);
}

static void TestKeysWindow(void)
{
	CurvedSpacesControlSettings	*theSettings	= [CurvedSpacesControlSettings sharedSettings];
	CurvedSpacesTabBar			*theBar;		//	since version 6.3.18 the tabs' names are in a bar of their own
	NSTabView					*theTabs;
	NSTableView					*thePadTable;
	const Command				theCommand		= CommandWireframes,		//	has no key as the program comes
								theOther		= CommandFlatComparison;	//	has Command-F
	const KeyShortcut			theFreeKey		= Key('y', CMD | OPT);
	const NSInteger				theNone			= CommandNone;
	NSInteger					theRowNow,
								theRowLater;
	NSString					*theWaitText;
	int							i;

	printf("7.  A key set in the Settings window\n");
	[theSettings restoreDefaultKeys];
	gKeysWindow		= [CurvedSpacesSettingsWindowController sharedController];
	gKeysPanel		= [gKeysWindow valueForKey:@"itsPanel"];
	gKeyTable		= [gKeysWindow valueForKey:@"itsKeyTable"];
	gSetKeyButton	= [gKeysWindow valueForKey:@"itsSetKeyButton"];
	gNoKeyButton	= [gKeysWindow valueForKey:@"itsNoKeyButton"];
	gDefaultButton	= [gKeysWindow valueForKey:@"itsDefaultKeyButton"];
	theTabs			= [gKeysWindow valueForKey:@"itsTabView"];
	theBar			= [gKeysWindow valueForKey:@"itsTabBar"];
	thePadTable		= [gKeysWindow valueForKey:@"itsPadTable"];
	CHECK([gKeyTable numberOfRows] == NumCommands + NumMenus && [thePadTable numberOfRows] == NumPadButtons,
		@"the two lists have their rows before the window shows (%ld and %ld rows)", (long) [gKeyTable numberOfRows], (long) [thePadTable numberOfRows]);
	[gKeysWindow showSettings];
	CHECK([[theBar tabs] count] == 3 && [theTabs numberOfTabViewItems] == 3, @"the bar has the three tabs (%lu)", (unsigned long) [[theBar tabs] count]);
	ChooseInBar(theBar, theTabs, @"pad");
	ChooseInBar(theBar, theTabs, @"pad");	//	(a second click changes nothing)
	ChooseInBar(theBar, theTabs, @"preferences");
	[theTabs selectTabViewItemWithIdentifier:@"keys"];
	CHECK([[[theBar tabs] objectAtIndex:1] state] == NSControlStateValueOn && [[[theBar tabs] objectAtIndex:0] state] == NSControlStateValueOff,
		@"and follows a tab that the program chooses");
	(void) WaitFor(^bool(void) { return false; }, 0.3);
	CHECK([gKeyTable numberOfRows] == NumCommands + NumMenus && RowOf(theCommand) >= 0 && RowOf(theOther) >= 0, @"the list has every command and the menus' names (%ld rows)",
		(long) [gKeyTable numberOfRows]);
	if (RowOf(theCommand) < 0 || RowOf(theCommand) >= [gKeyTable numberOfRows])
		return;	//	(a row that isn't there can't be asked for its text)
	CHECK([theSettings keys]->itsKeys[theCommand].itsKey == 0 && CommandWithShortcut([theSettings keys], Key('f', CMD), CommandNone) == theOther
	   && CommandWithShortcut([theSettings keys], theFreeKey, CommandNone) == theNone, @"the keys are as the test needs them");
	CHECK([gKeyTable selectedRow] < 0 && ! [gSetKeyButton isEnabled] && ! [gNoKeyButton isEnabled] && ! [gDefaultButton isEnabled],
		@"while no command is chosen the buttons are dimmed (row %ld)", (long) [gKeyTable selectedRow]);

	//	A chosen command, and what macOS makes of the choice when a table reads its rows anew, as the Settings window
	//	did up to version 6.3.14.  (Said here, not checked:  the window no longer depends on it.)
	[gKeyTable selectRowIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger) RowOf(theCommand)] byExtendingSelection:NO];
	[gKeyTable scrollRowToVisible:RowOf(theCommand)];
	CheckKeysWindow(theCommand, false, @"—", nil, @"chosen");
	(void) WaitFor(^bool(void) { return false; }, 0.3);
	CheckKeysWindow(theCommand, false, @"—", nil, @"chosen a moment ago");
	CHECK( ! [gNoKeyButton isEnabled] && ! [gDefaultButton isEnabled], @"a command without a key that came without one has none to lose or to get back");
	for (i = 0; i < 2; i++)
	{
		if (i == 0)
			[gKeyTable reloadDataForRowIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger) RowOf(theCommand)] columnIndexes:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(0, 2)]];
		else
			[gKeyTable reloadData];
		theRowNow = [gKeyTable selectedRow];
		(void) WaitFor(^bool(void) { return false; }, 0.3);
		theRowLater = [gKeyTable selectedRow];
		printf("    when a table reads %s anew, the chosen row %s (row %ld before, %ld after, %ld a moment later)\n", (i == 0 ? "the chosen row" : "all its rows"),
			(theRowLater == RowOf(theCommand) ? "stays chosen" : "is no longer chosen"), (long) RowOf(theCommand), (long) theRowNow, (long) theRowLater);
		[gKeyTable selectRowIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger) RowOf(theCommand)] byExtendingSelection:NO];
	}
	CheckKeysWindow(theCommand, false, @"—", nil, @"chosen again");

	//	Set Key… waits, and pressed again it stops.
	theWaitText = [NSString stringWithFormat:@"Press the new key for “%@”.", Title(theCommand)];
	[gSetKeyButton performClick:nil];
	CheckKeysWindow(theCommand, true, @"Type a key…", theWaitText, @"Set Key… pressed");
	(void) WaitFor(^bool(void) { return false; }, 0.3);
	CheckKeysWindow(theCommand, true, @"Type a key…", theWaitText, @"Set Key… pressed a moment ago");
	[gSetKeyButton performClick:nil];
	CheckKeysWindow(theCommand, false, @"—", nil, @"pressed again");

	//	The modifiers held, a key that macOS keeps, and a free one
	[gSetKeyButton performClick:nil];
	CHECK( ! PressKeyThere(KeyEvent(NSEventTypeFlagsChanged, 0, 0, NSEventModifierFlagCommand | NSEventModifierFlagOption, 55)), @"the modifiers go on to the program");
	CheckKeysWindow(theCommand, true, @"⌥⌘…", theWaitText, @"with Option and Command held");
	CHECK(PressKeyThere(KeyEventForShortcut(Key(KEY_TAB, CMD))), @"the window keeps Command-Tab");
	CheckKeysWindow(theCommand, true, @"⌥⌘…", @"Press another key, or Escape to stop.", @"after Command-Tab");
	CHECK(PressKeyThere(KeyEventForShortcut(theFreeKey)), @"the window keeps the new key");
	CheckKeysWindow(theCommand, false, @"⌥⌘Y", nil, @"with a new key");
	CHECK(ShortcutsAreEqual([theSettings keys]->itsKeys[theCommand], theFreeKey), @"the command has it");
	CHECK([gNoKeyButton isEnabled] && [gDefaultButton isEnabled], @"which can be taken away again");

	//	Escape leaves the key, Delete takes it away.
	[gSetKeyButton performClick:nil];
	CHECK(PressKeyThere(KeyEventForShortcut(Key(KEY_ESCAPE, 0))), @"the window keeps Escape");
	CheckKeysWindow(theCommand, false, @"⌥⌘Y", nil, @"after Escape");
	[gSetKeyButton performClick:nil];
	CHECK(PressKeyThere(KeyEventForShortcut(Key(KEY_DELETE, 0))), @"the window keeps Delete");
	CheckKeysWindow(theCommand, false, @"—", nil, @"after Delete");
	CHECK([theSettings keys]->itsKeys[theCommand].itsKey == 0, @"the command has no key");

	//	A key that another command has:  Cancel leaves it there, Give It moves it.
	for (i = 0; i < 2; i++)
	{
		[gSetKeyButton performClick:nil];
		CHECK(PressKeyThere(KeyEventForShortcut(Key('f', CMD))), @"the window keeps Command-F");
		AnswerKeyQuestion(i == 0 ? @"Cancel" : @"Give It");
		(void) WaitFor(^bool(void) { return false; }, 0.2);
		CheckKeysWindow(theCommand, false, (i == 0 ? @"—" : @"⌘F"), nil, (i == 0 ? @"after Cancel" : @"after Give It"));
		CHECK([KeyShownFor(theOther) isEqualToString:(i == 0 ? @"⌘F" : @"—")] && ([theSettings keys]->itsKeys[theOther].itsKey == 0) == (i == 1), @"“%@” %s it (“%@”)", Title(theOther),
			(i == 0 ? "keeps" : "no longer has"), KeyShownFor(theOther));
	}

	//	No Key and Default Key, for the command that came with one
	[gSetKeyButton performClick:nil];
	[gKeyTable selectRowIndexes:[NSIndexSet indexSetWithIndex:(NSUInteger) RowOf(theOther)] byExtendingSelection:NO];
	CheckKeysWindow(theOther, false, @"—", nil, @"with another command chosen meanwhile");
	CHECK([gDefaultButton isEnabled] && ! [gNoKeyButton isEnabled], @"it can have its own key back");
	[gDefaultButton performClick:nil];
	AnswerKeyQuestion(@"Give It");	//	(the first command has that key now)
	(void) WaitFor(^bool(void) { return false; }, 0.2);
	CheckKeysWindow(theOther, false, @"⌘F", nil, @"after Default Key");
	CHECK([KeyShownFor(theCommand) isEqualToString:@"—"] && [theSettings keys]->itsKeys[theCommand].itsKey == 0, @"and the first has none (“%@”)", KeyShownFor(theCommand));
	CHECK([gNoKeyButton isEnabled] && ! [gDefaultButton isEnabled], @"now it has its own key");
	[gNoKeyButton performClick:nil];
	CheckKeysWindow(theOther, false, @"—", nil, @"after No Key");

	//	Another tab, or a closed window, stops the waiting.
	[gSetKeyButton performClick:nil];
	ChooseInBar(theBar, theTabs, @"pad");
	ChooseInBar(theBar, theTabs, @"keys");
	(void) WaitFor(^bool(void) { return false; }, 0.2);
	CheckKeysWindow(theOther, false, @"—", nil, @"after a look at another tab");
	[gSetKeyButton performClick:nil];
	[gKeysPanel close];
	CHECK([[gKeysWindow valueForKey:@"itsRecordingCommand"] integerValue] == theNone, @"a closed window waits for no key");
	[theSettings restoreDefaultKeys];
}


#pragma mark -

int main(int argc, const char *argv[])
{
	@autoreleasepool
	{
		if (argc != 3)
		{
			printf("usage:  test-controls-mac <CurvedSpacesAppDelegate-Mac.m> <version>\n");
			return 2;
		}

		[NSApplication sharedApplication];	//	for the menus, the windows and WebKit
		[NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];

		printf("The keys, the game controller and the cheat sheet on a Mac\n");
		TestProgramMenus(argv[1]);
		TestMenuKeys();
		TestSavedSettings();
		TestGamepad();
		TestPrintedCheatSheet(argv[2]);
		TestPreferencesPage();
		TestPreferencesScroll();
		TestKeysWindow();

		printf("keys and controller on a Mac:  %u checks, %u failed\n", gChecks, gFailures);
		if (gFailures == 0)
			printf("ALL OF THE CHECKS PASSED.\n");
		return gFailures == 0 ? 0 : 1;
	}
}
