//	test-controls.c
//
//	Added December 2026 (Curved Spaces Deep Tiling, version 6.3.3).  See "Read Me - Tests.txt".
//
//	Tests of the keys, the game controller and the cheat sheet (CurvedSpacesControls.c),
//	which the Settings window lets the user change:
//	1.  the commands and their default keys:  every name, menu item and key once, every
//	    default key allowed, and Weeks' keys kept;
//	2.  a key press as AppKit reports it, the checks of a new key, and which key flies;
//	3.  a key as the menus show it, as the settings save it, and read back, for every key;
//	4.  the saved settings:  read back as written, defaults for what's missing, later
//	    versions' lines and broken lines left out, and no key giving two commands;
//	5.  the controller's sticks, triggers and buttons, step by step:  the dead zone and the
//	    curve, the rates, the hysteresis, the stop at zero speed, the zoom's speed-up;
//	6.  the controller and the new keys move the observer exactly as the mouse, the trackpad
//	    and the old keys do, in a flat, a spherical and a hyperbolic space, and the screen
//	    shows each motion the right way round (what a right turn does to what lies ahead);
//	7.  the cheat sheet:  the same page every time, every key and button that is set,
//	    its type smaller when many keys are set, and the copy of it in the repository.
//
//	usage:	test-controls <flat .gen> <spherical .gen> <hyperbolic .gen> <cheat sheet .html> <version>
//			test-controls cheat-sheet <out.html> <version> [all]
//				writes the cheat sheet with the default settings (or with every key and button set)
#include "CurvedSpaces-Common.h"
#include "CurvedSpacesControls.h"
#include "CurvedSpacesExplanations.h"
#include "CurvedSpacesLook.h"
#include "GeometryGamesUtilities-Common.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

extern ModelData *LoadSpace(const char *aPath, double aBuildRadius);

static unsigned int	gFailures	= 0,
					gChecks		= 0;
#define CHECK(cond, ...)	do { gChecks++; if (!(cond)) { gFailures++; printf("    FAIL: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

#define CMD		KEY_COMMAND
#define OPT		KEY_OPTION
#define SHIFT	KEY_SHIFT
#define CTRL	KEY_CONTROL

static KeyShortcut Key(uint16_t aKey, unsigned int aModifiers)
{
	KeyShortcut	theShortcut;

	theShortcut.itsKey			= aKey;
	theShortcut.itsModifiers	= (uint8_t) aModifiers;
	return theShortcut;
}

static const char *Saved(KeyShortcut aShortcut)	//	for messages;  two buffers in turn
{
	static char		theBuffers[2][64];
	static unsigned	theNext = 0;
	char			*theBuffer = theBuffers[theNext++ % 2];

	ShortcutSavedText(aShortcut, theBuffer, sizeof(theBuffers[0]));
	return theBuffer;
}


//	------------------------------------------------------------------
//	1.  The commands and their default keys
//	------------------------------------------------------------------

static bool NameIsPlain(const char *aName)
{
	const char	*c;

	if (aName == NULL || aName[0] == 0)
		return false;
	for (c = aName; *c != 0; c++)
		if ( ! ((*c >= 'a' && *c <= 'z') || (*c >= '0' && *c <= '9') || *c == '.' || *c == '-') )
			return false;
	return true;
}

static void TestCommands(void)
{
	unsigned int	i,
					j;
	KeySettings		theKeys;
	ShortcutCheck	theCheck;

	printf("1.  The commands and their default keys\n");

	CHECK(FIRST_MENU_COMMAND == CommandAbout, "the first menu command isn't About");

	for (i = 0; i < NumCommands; i++)
	{
		const CommandInfo	*c = &gCommandInfo[i];

		CHECK(NameIsPlain(c->itsName), "command %u's name \"%s\" isn't plain", i, c->itsName != NULL ? c->itsName : "(null)");
		CHECK(c->itsTitle != NULL && c->itsTitle[0] != 0, "command %u (%s) has no title", i, c->itsName);
		CHECK(CommandWithName(c->itsName, strlen(c->itsName)) == (Command) i, "the name %s doesn't give command %u", c->itsName, i);

		if (CommandIsMenuItem((Command) i))
		{
			CHECK(c->itsMenu > MenuNone && c->itsMenu < NumMenus, "%s:  no menu", c->itsName);
			CHECK(c->itsAction != NULL && strchr(c->itsAction, ':') == c->itsAction + strlen(c->itsAction) - 1,
				"%s:  the action isn't a selector's name", c->itsName);
			CHECK( ! CommandActsWhileHeld((Command) i), "%s acts while held", c->itsName);
		}
		else
		{
			CHECK(c->itsMenu == MenuNone && c->itsAction == NULL && c->itsSubmenu == NULL && c->itsTag == -1,
				"flying command %s has a menu item", c->itsName);
			CHECK(CommandActsWhileHeld((Command) i) == (i != CommandStopOrGo), "%s:  acts while held, or not, wrongly", c->itsName);
		}

		theCheck = CheckShortcut((Command) i, c->itsDefaultKey);
		CHECK(theCheck == ShortcutOK || theCheck == ShortcutEmpty, "%s:  its default key %s isn't allowed (%s)",
			c->itsName, Saved(c->itsDefaultKey), ShortcutCheckText(theCheck));

		for (j = i + 1; j < NumCommands; j++)
		{
			CHECK(strcmp(c->itsName, gCommandInfo[j].itsName) != 0, "two commands are named %s", c->itsName);
			CHECK( ! ShortcutsAreEqual(c->itsDefaultKey, gCommandInfo[j].itsDefaultKey),
				"%s and %s have the same default key %s", c->itsName, gCommandInfo[j].itsName, Saved(c->itsDefaultKey));
			//	The menus find a command's item by its action and tag, so no two commands may share both.
			if (c->itsAction != NULL && gCommandInfo[j].itsAction != NULL && strcmp(c->itsAction, gCommandInfo[j].itsAction) == 0)
				CHECK(c->itsTag != -1 && gCommandInfo[j].itsTag != -1 && c->itsTag != gCommandInfo[j].itsTag,
					"%s and %s have the same menu item (%s, tags %d and %d)", c->itsName, gCommandInfo[j].itsName,
					c->itsAction, c->itsTag, gCommandInfo[j].itsTag);
		}
	}

	CHECK(CommandWithName("view.fo", 7) == CommandNone, "a name's beginning gives a command");
	CHECK(CommandWithName("view.fogg", 9) == CommandNone, "a longer name gives a command");
	CHECK(CommandWithName("view.fog", 8) == CommandFog, "view.fog isn't Fog");
	CHECK(CommandWithName(NULL, 0) == CommandNone, "no name gives a command");
	CHECK( ! CommandIsMenuItem(CommandNone) && ! CommandActsWhileHeld(CommandNone), "CommandNone is a command");
	CHECK( ! CommandIsMenuItem(NumCommands), "NumCommands is a menu item");

	//	The keys of Weeks' menus and of his main view, which the defaults keep,
	//	and the keys of the menus of versions 6 to 6.3.2.
	SetDefaultKeys(&theKeys);
	{
		static const struct { Command itsCommand; KeyShortcut itsKey; } theKept[] =
		{
			{CommandHide,			{'h', CMD}			},
			{CommandHideOthers,		{'h', OPT | CMD}	},
			{CommandQuit,			{'q', CMD}			},
			{CommandChangeSpace,	{'o', CMD}			},
			{CommandFlatComparison,	{'f', CMD}			},
			{CommandDeepTilingPanel,{'d', CMD}			},
			{CommandCopyImage,		{'c', CMD}			},
			{CommandSaveImage,		{'s', CMD}			},
			{CommandRecordVideo,	{'r', CMD}			},
			{CommandMinimize,		{'m', CMD}			},
			{CommandFaster,			{KEY_UP_ARROW, 0}	},
			{CommandSlower,			{KEY_DOWN_ARROW, 0}	},
			{CommandStopOrGo,		{KEY_SPACE, 0}		},
			{CommandThickerWalls,	{KEY_LEFT_ARROW, 0}	},
			{CommandThinnerWalls,	{KEY_RIGHT_ARROW, 0}}
		};
		for (i = 0; i < BUFFER_LENGTH(theKept); i++)
			CHECK(ShortcutsAreEqual(theKeys.itsKeys[theKept[i].itsCommand], theKept[i].itsKey),
				"%s's default key is %s, not %s", gCommandInfo[theKept[i].itsCommand].itsName,
				Saved(theKeys.itsKeys[theKept[i].itsCommand]), Saved(theKept[i].itsKey));
	}
	CHECK(ShortcutsAreEqual(theKeys.itsKeys[CommandSettings], Key(',', CMD)), "Settings isn't Command-comma");
	CHECK(ShortcutsAreEqual(theKeys.itsKeys[CommandCheatSheet], Key('/', CMD)), "Cheat Sheet isn't Command-/");

	//	Version 6.3.7:  the saved views' keys, beside Save Image's Command-S, in the Space menu.
	CHECK(ShortcutsAreEqual(theKeys.itsKeys[CommandSaveView], Key('s', SHIFT | CMD)), "Save This View isn't Shift-Command-S");
	CHECK(ShortcutsAreEqual(theKeys.itsKeys[CommandSavedViews], Key('s', OPT | CMD)), "Saved Views isn't Option-Command-S");
	CHECK(gCommandInfo[CommandSaveView].itsMenu == MenuSpace && gCommandInfo[CommandSavedViews].itsMenu == MenuSpace
		&& strcmp(gCommandInfo[CommandSaveView].itsAction, "commandSaveView:") == 0
		&& strcmp(gCommandInfo[CommandSavedViews].itsAction, "commandSavedViews:") == 0,
		"Save This View and Saved Views aren't the Space menu's commandSaveView: and commandSavedViews:");
	CHECK(strcmp(gCommandInfo[CommandSaveView].itsName, "space.save-view") == 0
		&& strcmp(gCommandInfo[CommandSavedViews].itsName, "space.saved-views") == 0,
		"the saved views' commands aren't named space.save-view and space.saved-views");

	//	Version 6.3.17:  the notes' commands, in the Help menu.
	CHECK(ShortcutsAreEqual(theKeys.itsKeys[CommandWriteNote], Key('n', CMD)), "Write a Note isn't Command-N");
	CHECK(ShortcutsAreEqual(theKeys.itsKeys[CommandMyNotes], Key('n', OPT | CMD)), "My Notes isn't Option-Command-N");
	CHECK(gCommandInfo[CommandWriteNote].itsMenu == MenuHelp && gCommandInfo[CommandMyNotes].itsMenu == MenuHelp
		&& strcmp(gCommandInfo[CommandWriteNote].itsName, "help.write-note") == 0
		&& strcmp(gCommandInfo[CommandWriteNote].itsAction, "commandWriteNote:") == 0
		&& strcmp(gCommandInfo[CommandMyNotes].itsName, "help.my-notes") == 0
		&& strcmp(gCommandInfo[CommandMyNotes].itsAction, "commandMyNotes:") == 0,
		"the notes' commands aren't the Help menu's commandWriteNote: and commandMyNotes:");

	//	Version 6.3.15:  each command has an explanation of its own, for the menus, the Settings window and
	//	the buttons that do the same.
	for (i = 0; i < NumCommands; i++)
	{
		const char	*theFault	= WhatIsWrongWithExplanation(gCommandExplanation[i]);

		CHECK(theFault == NULL, "%s:  its explanation:  %s", gCommandInfo[i].itsName, theFault);
		for (j = i + 1; j < NumCommands; j++)
			CHECK(gCommandExplanation[i] == NULL || gCommandExplanation[j] == NULL || strcmp(gCommandExplanation[i], gCommandExplanation[j]) != 0,
				"%s and %s have the same explanation", gCommandInfo[i].itsName, gCommandInfo[j].itsName);
	}
}


//	------------------------------------------------------------------
//	2.  Key presses, the checks of a new key, and which key flies
//	------------------------------------------------------------------

static void TestKeyPresses(void)
{
	KeySettings		theKeys;
	KeyShortcut		k;
	unsigned int	i,
					m;

	printf("2.  Key presses, the checks of a new key, and which key flies\n");

	//	As AppKit reports them:  charactersIgnoringModifiers keeps Shift's effect on the character.
	k = ShortcutFromKeyPress('A', true, SHIFT | CMD);
	CHECK(ShortcutsAreEqual(k, Key('a', SHIFT | CMD)), "Shift-Command-A gives %s", Saved(k));
	k = ShortcutFromKeyPress('A', false, CMD);	//	Caps Lock:  a capital without Shift
	CHECK(ShortcutsAreEqual(k, Key('a', CMD)), "Command-A with Caps Lock gives %s", Saved(k));
	k = ShortcutFromKeyPress('a', true, 0);
	CHECK(ShortcutsAreEqual(k, Key('a', 0)), "A gives %s", Saved(k));
	k = ShortcutFromKeyPress('?', false, SHIFT | CMD);
	CHECK(ShortcutsAreEqual(k, Key('?', CMD)), "Shift-Command-/ gives %s", Saved(k));
	k = ShortcutFromKeyPress('+', false, SHIFT | CMD);
	CHECK(ShortcutsAreEqual(k, Key('+', CMD)), "Shift-Command-= gives %s", Saved(k));
	k = ShortcutFromKeyPress('=', false, CMD);
	CHECK(ShortcutsAreEqual(k, Key('=', CMD)), "Command-= gives %s", Saved(k));
	k = ShortcutFromKeyPress(KEY_BACK_TAB, false, SHIFT);
	CHECK(ShortcutsAreEqual(k, Key(KEY_TAB, SHIFT)), "Shift-Tab gives %s", Saved(k));
	k = ShortcutFromKeyPress(KEY_UP_ARROW, false, SHIFT);
	CHECK(ShortcutsAreEqual(k, Key(KEY_UP_ARROW, SHIFT)), "Shift-up arrow gives %s", Saved(k));
	k = ShortcutFromKeyPress(KEY_F1 + 4, false, SHIFT | CTRL);
	CHECK(ShortcutsAreEqual(k, Key(KEY_F1 + 4, SHIFT | CTRL)), "Shift-Control-F5 gives %s", Saved(k));
	k = ShortcutFromKeyPress(KEY_SPACE, false, SHIFT);
	CHECK(ShortcutsAreEqual(k, Key(KEY_SPACE, SHIFT)), "Shift-Space gives %s", Saved(k));
	k = ShortcutFromKeyPress('1', false, 0xF0 | CMD);	//	other bits, Caps Lock's say, are left out
	CHECK(ShortcutsAreEqual(k, Key('1', CMD)), "Command-1 with other bits gives %s", Saved(k));
	k = ShortcutFromKeyPress(0, false, CMD);
	CHECK(k.itsKey == 0 && k.itsModifiers == 0, "no character gives a key");
	CHECK( ! ShortcutsAreEqual(NO_SHORTCUT, NO_SHORTCUT), "no key equals no key");

	//	The checks of a new key
	CHECK(CheckShortcut(CommandFog, NO_SHORTCUT) == ShortcutEmpty, "no key isn't empty");
	CHECK(CheckShortcut(CommandFog, Key(KEY_ESCAPE, CMD)) == ShortcutKeptByProgram, "Command-Escape is allowed");
	CHECK(CheckShortcut(CommandFaster, Key(KEY_TAB, 0)) == ShortcutKeptByProgram, "Tab is allowed");
	CHECK(CheckShortcut(CommandFaster, Key(KEY_TAB, SHIFT)) == ShortcutKeptByProgram, "Shift-Tab is allowed");
	CHECK(CheckShortcut(CommandFog, Key(KEY_SPACE, CMD)) == ShortcutKeptByMacOS, "Command-Space is allowed");
	CHECK(CheckShortcut(CommandFog, Key('?', CMD)) == ShortcutKeptByMacOS, "Shift-Command-/ is allowed");
	CHECK(CheckShortcut(CommandFog, Key('f', CTRL | CMD)) == ShortcutKeptByMacOS, "Control-Command-F is allowed");
	CHECK(CheckShortcut(CommandFog, Key('q', SHIFT | CMD)) == ShortcutKeptByMacOS, "Shift-Command-Q is allowed");
	CHECK(CheckShortcut(CommandFog, Key(KEY_F1 + 10, 0)) == ShortcutKeptByMacOS, "F11 is allowed");
	CHECK(CheckShortcut(CommandFog, Key(KEY_F1 + 4, CMD)) == ShortcutKeptByMacOS, "Command-F5 is allowed");
	CHECK(CheckShortcut(CommandFaster, Key(KEY_LEFT_ARROW, CTRL)) == ShortcutKeptByMacOS, "Control-left arrow is allowed");
	CHECK(CheckShortcut(CommandFog, Key('f', 0)) == ShortcutNeedsCommand, "F alone is allowed for a menu");
	CHECK(CheckShortcut(CommandFog, Key('f', SHIFT | OPT)) == ShortcutNeedsCommand, "Shift-Option-F is allowed for a menu");
	CHECK(CheckShortcut(CommandFog, Key('f', CTRL)) == ShortcutOK, "Control-F isn't allowed for a menu");
	CHECK(CheckShortcut(CommandFog, Key(KEY_F1 + 5, 0)) == ShortcutOK, "F6 isn't allowed for a menu");
	CHECK(CheckShortcut(CommandFog, Key(KEY_F1 + 34, 0)) == ShortcutOK, "F35 isn't allowed for a menu");
	CHECK(CheckShortcut(CommandFaster, Key('w', CMD)) == ShortcutNoCommandInView, "Command-W is allowed for flying");
	CHECK(CheckShortcut(CommandFaster, Key('w', 0)) == ShortcutOK, "W isn't allowed for flying");
	CHECK(CheckShortcut(CommandFaster, Key('w', SHIFT | OPT | CTRL)) == ShortcutOK, "Shift-Option-Control-W isn't allowed for flying");
	for (i = ShortcutOK; i <= ShortcutKeptByMacOS; i++)
		CHECK((ShortcutCheckText((ShortcutCheck) i)[0] != 0) == (i != ShortcutOK), "check %u's sentence", i);

	//	Every command, with every key that macOS keeps (whatever the modifiers, these are kept).
	{
		static const KeyShortcut	theMacOSKeys[] =
		{
			{KEY_SPACE, CMD}, {KEY_SPACE, CTRL}, {KEY_SPACE, CTRL | OPT}, {KEY_SPACE, CTRL | CMD}, {KEY_SPACE, OPT | CMD},
			{'`', CMD}, {'~', CMD}, {'#', CMD}, {'$', CMD}, {'%', CMD}, {'#', CTRL | CMD}, {'$', CTRL | CMD},
			{'?', CMD}, {'f', CTRL | CMD}, {'q', CTRL | CMD}, {'q', SHIFT | CMD}, {'q', OPT | SHIFT | CMD}, {'d', OPT | CMD},
			{KEY_UP_ARROW, CTRL}, {KEY_DOWN_ARROW, CTRL}, {KEY_LEFT_ARROW, CTRL}, {KEY_RIGHT_ARROW, CTRL},
			{KEY_F1 + 4, CMD}, {KEY_F1 + 4, OPT | CMD}, {KEY_F1 + 10, 0},
			{KEY_F1 + 0, CTRL}, {KEY_F1 + 1, CTRL}, {KEY_F1 + 2, CTRL}, {KEY_F1 + 3, CTRL}, {KEY_F1 + 3, CTRL | SHIFT},
			{KEY_F1 + 4, CTRL}, {KEY_F1 + 5, CTRL}, {KEY_F1 + 5, CTRL | SHIFT}, {KEY_F1 + 6, CTRL}
		};
		for (i = 0; i < NumCommands; i++)
			for (m = 0; m < BUFFER_LENGTH(theMacOSKeys); m++)
				CHECK(CheckShortcut((Command) i, theMacOSKeys[m]) == ShortcutKeptByMacOS,
					"%s may have %s, which macOS keeps", gCommandInfo[i].itsName, Saved(theMacOSKeys[m]));
	}

	//	Which key flies
	SetDefaultKeys(&theKeys);
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_UP_ARROW, 0)) == CommandFaster, "up arrow doesn't go faster");
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_DOWN_ARROW, 0)) == CommandSlower, "down arrow doesn't go slower");
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_SPACE, 0)) == CommandStopOrGo, "Space doesn't stop");
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_LEFT_ARROW, 0)) == CommandThickerWalls, "left arrow doesn't thicken the walls");
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_RIGHT_ARROW, 0)) == CommandThinnerWalls, "right arrow doesn't thin the walls");
	//	As in Weeks' code, which went by the key alone, Shift, Option and Control don't matter
	//	to a key set without them...
	for (m = 0; m <= (SHIFT | OPT | CTRL); m++)
		if ((m & CMD) == 0)
			CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_UP_ARROW, m)) == CommandFaster, "up arrow with modifiers %u doesn't go faster", m);
	//	...but Command does, and keys set for nothing fly nowhere.
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_UP_ARROW, CMD)) == CommandNone, "Command-up arrow flies");
	CHECK(FlyingCommandForKeyPress(&theKeys, Key('x', 0)) == CommandNone, "X flies");
	CHECK(FlyingCommandForKeyPress(&theKeys, NO_SHORTCUT) == CommandNone, "no key flies");
	//	A key set with a modifier wins over the same key set without.
	theKeys.itsKeys[CommandRollLeft] = Key(KEY_LEFT_ARROW, SHIFT);
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_LEFT_ARROW, SHIFT)) == CommandRollLeft, "Shift-left arrow doesn't roll left");
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_LEFT_ARROW, 0)) == CommandThickerWalls, "left arrow rolls");
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_LEFT_ARROW, OPT)) == CommandThickerWalls, "Option-left arrow rolls");
	//	A key set with a modifier needs it.
	theKeys.itsKeys[CommandZoomIn] = Key('z', OPT);
	CHECK(FlyingCommandForKeyPress(&theKeys, Key('z', OPT)) == CommandZoomIn, "Option-Z doesn't zoom in");
	CHECK(FlyingCommandForKeyPress(&theKeys, Key('z', 0)) == CommandNone, "Z zooms in");
	//	A menu command's key never flies.
	theKeys.itsKeys[CommandLegend] = Key(KEY_F1 + 6, 0);
	CHECK(FlyingCommandForKeyPress(&theKeys, Key(KEY_F1 + 6, 0)) == CommandNone, "F7, set for a menu item, flies");

	//	Which command has a key
	SetDefaultKeys(&theKeys);
	CHECK(CommandWithShortcut(&theKeys, Key('f', OPT | CMD), CommandNone) == CommandFog, "Option-Command-F isn't Fog's");
	CHECK(CommandWithShortcut(&theKeys, Key('f', OPT | CMD), CommandFog) == CommandNone, "Option-Command-F is another's than Fog's");
	CHECK(CommandWithShortcut(&theKeys, Key('f', CMD), CommandFog) == CommandFlatComparison, "Command-F isn't Flat Comparison's");
	CHECK(CommandWithShortcut(&theKeys, NO_SHORTCUT, CommandNone) == CommandNone, "no key is a command's");
}


//	------------------------------------------------------------------
//	3.  Keys as text
//	------------------------------------------------------------------

static void CheckDisplay(KeyShortcut aShortcut, const char *anExpected)
{
	char	theText[64];

	ShortcutDisplayText(aShortcut, theText, sizeof(theText));
	CHECK(strcmp(theText, anExpected) == 0, "%s shows as \"%s\", not \"%s\"", Saved(aShortcut), theText, anExpected);
}

static void CheckSaved(KeyShortcut aShortcut, const char *anExpected)
{
	char	theText[64];

	ShortcutSavedText(aShortcut, theText, sizeof(theText));
	CHECK(strcmp(theText, anExpected) == 0, "a key saves as \"%s\", not \"%s\"", theText, anExpected);
}

static void CheckParse(const char *aText, bool anOK, KeyShortcut anExpected)
{
	KeyShortcut	theShortcut	= Key(0x1234, 0x0F);
	bool		theOK;

	theOK = ShortcutFromSavedText(aText, strlen(aText), &theShortcut);
	CHECK(theOK == anOK, "\"%s\" %s", aText, anOK ? "isn't read" : "is read");
	if (theOK && anOK)
		CHECK(theShortcut.itsKey == anExpected.itsKey && theShortcut.itsModifiers == anExpected.itsModifiers,
			"\"%s\" reads as %s", aText, Saved(theShortcut));
}

static void TestEditingKeys(void)
{
	//	Added January 2027 (version 6.3.17):  six keys edit text, each with its own modifiers and no others,
	//	and none that a command needs without them.
	unsigned int	i,
					m,
					theNum	= 0;
	EditingKey		theMeaning,
					theRule;

	for (i = 1; i <= 0xFFFF; i++)
		for (m = 0; m < 16; m++)
		{
			theMeaning	= EditingKeyForShortcut(Key((uint16_t) i, m));
			theRule		= (m == CMD ? (	i == 'x' ? EditCut : i == 'c' ? EditCopy : i == 'v' ? EditPaste
									  : i == 'a' ? EditSelectAll : i == 'z' ? EditUndo : EditNothing)
						 : m == (SHIFT | CMD) && i == 'z' ? EditRedo : EditNothing);
			if (theMeaning != theRule)
				CHECK(false, "key %04X with the modifiers %X edits as %d, not %d", i, m, (int) theMeaning, (int) theRule);
			theNum += (theMeaning != EditNothing ? 1 : 0);
		}
	CHECK(theNum == 6, "%u keys edit text, not 6", theNum);
	CHECK(EditingKeyForShortcut(NO_SHORTCUT) == EditNothing, "no key edits text");
	CHECK(EditingKeyForShortcut(ShortcutFromKeyPress('C', true, CMD)) == EditCopy, "Command-C with Caps Lock doesn't copy");
	CHECK(EditingKeyForShortcut(ShortcutFromKeyPress('Z', true, SHIFT | CMD)) == EditRedo, "Shift-Command-Z doesn't bring back");
}

static void TestShortcutText(void)
{
	static const uint16_t	theNamedKeys[] =
	{
		KEY_UP_ARROW, KEY_DOWN_ARROW, KEY_LEFT_ARROW, KEY_RIGHT_ARROW, KEY_SPACE, KEY_RETURN, KEY_ENTER, KEY_TAB,
		KEY_DELETE, KEY_FORWARD_DELETE, KEY_ESCAPE, KEY_HOME, KEY_END, KEY_PAGE_UP, KEY_PAGE_DOWN, KEY_HELP, KEY_INSERT,
		0x00E9, 0x00DF, 0x0444, 0x20AC, 0x3042, 0xF730, 0x0001, 0x007E
	};
	uint16_t		theKeys[256];
	unsigned int	theNumKeys	= 0,
					i,
					m,
					theNumRoundTrips	= 0;
	char			theText[64],
					theSmall[4];
	KeyShortcut		k;

	printf("3.  Keys as the menus show them, as the settings save them, and read back\n");

	CheckDisplay(Key('f', OPT | CMD),					"\u2325\u2318F");
	CheckDisplay(Key('a', CTRL | OPT | SHIFT | CMD),	"\u2303\u2325\u21E7\u2318A");
	CheckDisplay(Key(KEY_UP_ARROW, 0),					"\u2191");
	CheckDisplay(Key(KEY_F1 + 4, CTRL | SHIFT),			"\u2303\u21E7F5");
	CheckDisplay(Key(KEY_F1 + 34, 0),					"F35");
	CheckDisplay(Key(',', CMD),							"\u2318,");
	CheckDisplay(Key('?', CMD),							"\u2318?");
	CheckDisplay(Key('+', CMD),							"\u2318+");
	CheckDisplay(Key(KEY_SPACE, 0),						"Space");
	CheckDisplay(Key(0x00E9, CMD),						"\u2318\u00E9");
	CheckDisplay(NO_SHORTCUT,							"");

	CheckSaved(Key('f', OPT | CMD),						"opt+cmd+f");
	CheckSaved(Key('a', CTRL | OPT | SHIFT | CMD),		"ctrl+opt+shift+cmd+a");
	CheckSaved(Key(KEY_UP_ARROW, 0),					"up");
	CheckSaved(Key(KEY_F1 + 4, CTRL | SHIFT),			"ctrl+shift+f5");
	CheckSaved(Key(',', CMD),							"cmd+,");
	CheckSaved(Key('+', CMD),							"cmd+plus");
	CheckSaved(Key(0x00E9, CMD),						"cmd+u+00e9");
	CheckSaved(NO_SHORTCUT,								"none");

	CheckParse("opt+cmd+f",		true,	Key('f', OPT | CMD));
	CheckParse("cmd+opt+f",		true,	Key('f', OPT | CMD));	//	in any order
	CheckParse("cmd+F",			true,	Key('f', CMD));			//	a capital is the letter
	CheckParse("cmd+plus",		true,	Key('+', CMD));
	CheckParse("cmd+,",			true,	Key(',', CMD));
	CheckParse("f12",			true,	Key(KEY_F1 + 11, 0));
	CheckParse("f1",			true,	Key(KEY_F1, 0));
	CheckParse("f35",			true,	Key(KEY_F35, 0));
	CheckParse("u+00E9",		true,	Key(0x00E9, 0));
	CheckParse("none",			true,	NO_SHORTCUT);
	CheckParse("",				false,	NO_SHORTCUT);
	CheckParse("cmd+",			false,	NO_SHORTCUT);
	CheckParse("+a",			false,	NO_SHORTCUT);
	CheckParse("cmd++",			false,	NO_SHORTCUT);
	CheckParse("cmd++a",		false,	NO_SHORTCUT);
	CheckParse("+",				false,	NO_SHORTCUT);
	CheckParse("CMD+a",			false,	NO_SHORTCUT);
	CheckParse("alt+a",			false,	NO_SHORTCUT);
	CheckParse("f0",			false,	NO_SHORTCUT);
	CheckParse("f01",			false,	NO_SHORTCUT);
	CheckParse("f36",			false,	NO_SHORTCUT);
	CheckParse("f1x",			false,	NO_SHORTCUT);
	CheckParse("u+0000",		false,	NO_SHORTCUT);
	CheckParse("u+d800",		false,	NO_SHORTCUT);
	CheckParse("u+12",			false,	NO_SHORTCUT);
	CheckParse("u+12345",		false,	NO_SHORTCUT);
	CheckParse("u+00g0",		false,	NO_SHORTCUT);
	CheckParse("ab",			false,	NO_SHORTCUT);
	CheckParse("cmd+ab",		false,	NO_SHORTCUT);
	CheckParse("cmd+\x7f",		false,	NO_SHORTCUT);
	CheckParse("noneX",			false,	NO_SHORTCUT);

	//	Every printable ASCII character, every F key, the named keys and a few others,
	//	with every combination of modifiers, saved and read back, and shown.
	for (i = 0x21; i < 0x7F; i++)
		if ( ! (i >= 'A' && i <= 'Z') )
			theKeys[theNumKeys++] = (uint16_t) i;
	for (i = KEY_F1; i <= KEY_F35; i++)
		theKeys[theNumKeys++] = (uint16_t) i;
	for (i = 0; i < BUFFER_LENGTH(theNamedKeys); i++)
		theKeys[theNumKeys++] = theNamedKeys[i];
	for (i = 0; i < theNumKeys; i++)
		for (m = 0; m <= KEY_MODIFIERS; m++)
		{
			KeyShortcut	theOriginal	= Key(theKeys[i], m);

			ShortcutSavedText(theOriginal, theText, sizeof(theText));
			CHECK(strpbrk(theText, " \t\r\n") == NULL,
				"key %04x, modifiers %u:  \"%s\" won't read back from a line of the settings", theKeys[i], m, theText);
			if (ShortcutFromSavedText(theText, strlen(theText), &k))
				CHECK(k.itsKey == theOriginal.itsKey && k.itsModifiers == theOriginal.itsModifiers,
					"key %04x, modifiers %u:  \"%s\" reads back as %04x, %u", theKeys[i], m, theText, k.itsKey, k.itsModifiers);
			else
				CHECK(false, "key %04x, modifiers %u:  \"%s\" doesn't read back", theKeys[i], m, theText);
			ShortcutDisplayText(theOriginal, theText, sizeof(theText));
			CHECK(theText[0] != 0, "key %04x, modifiers %u, shows as nothing", theKeys[i], m);
			theNumRoundTrips++;
		}
	printf("    %u keys with all 16 combinations of modifiers:  %u read back\n", theNumKeys, theNumRoundTrips);

	//	A short buffer gets as much as fits, and nothing past its end.
	memset(theSmall, 'x', sizeof(theSmall));
	ShortcutSavedText(Key('f', OPT | CMD), theSmall, 3);
	CHECK(theSmall[2] == 0 && theSmall[3] == 'x' && memcmp(theSmall, "op", 2) == 0, "a short buffer isn't cut right");
	memset(theSmall, 'x', sizeof(theSmall));
	ShortcutDisplayText(Key('f', OPT | CMD), theSmall, 1);
	CHECK(theSmall[0] == 0 && theSmall[1] == 'x', "a one-byte buffer isn't cut right");
	ShortcutDisplayText(Key('f', OPT | CMD), NULL, 0);	//	mustn't crash
}


//	------------------------------------------------------------------
//	4.  The saved settings
//	------------------------------------------------------------------

static bool KeysAreSame(const KeySettings *a, const KeySettings *b)
{
	unsigned int	i;

	for (i = 0; i < NumCommands; i++)
		if (a->itsKeys[i].itsKey != b->itsKeys[i].itsKey
		 || (a->itsKeys[i].itsKey != 0 && a->itsKeys[i].itsModifiers != b->itsKeys[i].itsModifiers))
			return false;
	return true;
}

static bool PadsAreSame(const PadSettings *a, const PadSettings *b)
{
	unsigned int	i;

	for (i = 0; i < NumPadButtons; i++)
		if (a->itsButtons[i] != b->itsButtons[i])
			return false;
	return a->itsLeftStick == b->itsLeftStick
		&& a->itsRightStick == b->itsRightStick
		&& a->itsInvertedLook == b->itsInvertedLook
		&& a->itsTurnSpeed == b->itsTurnSpeed
		&& a->itsMoveSpeed == b->itsMoveSpeed;
}

static unsigned int gRandom = 20261221u;
static unsigned int Random(unsigned int n)
{
	gRandom = gRandom * 1664525u + 1013904223u;
	return (gRandom >> 8) % n;
}

static void TestSettingsText(void)
{
	KeySettings		theKeys,
					theDefaultKeys,
					theReadKeys;
	PadSettings		thePad,
					theDefaultPad,
					theReadPad;
	char			theText[16384],
					theSmall[64];
	size_t			theLength;
	unsigned int	theNumRead,
					theNumSkipped,
					theTrial,
					i;

	printf("4.  The saved settings\n");

	SetDefaultKeys(&theDefaultKeys);
	SetDefaultPad(&theDefaultPad);

	//	The defaults, written and read back
	theLength = WriteSettingsText(&theDefaultKeys, &theDefaultPad, theText, sizeof(theText));
	CHECK(theLength == strlen(theText) && theLength + 1 < sizeof(theText), "the settings' length is %zu, not %zu", theLength, strlen(theText));
	CHECK(strncmp(theText, SETTINGS_FIRST_LINE "\n", strlen(SETTINGS_FIRST_LINE) + 1) == 0, "the first line isn't the title");
	theNumRead = ReadSettingsText(theText, &theReadKeys, &theReadPad, &theNumSkipped);
	CHECK(theNumRead == NumCommands + NumPadButtons + 5 && theNumSkipped == 0,
		"the defaults:  %u settings read and %u lines left out, not %u and 0", theNumRead, theNumSkipped, NumCommands + NumPadButtons + 5);
	CHECK(KeysAreSame(&theReadKeys, &theDefaultKeys) && PadsAreSame(&theReadPad, &theDefaultPad), "the defaults don't read back");
	CHECK(WriteSettingsText(&theDefaultKeys, &theDefaultPad, NULL, 0) == theLength, "the length without a buffer differs");
	memset(theSmall, 'x', sizeof(theSmall));
	CHECK(WriteSettingsText(&theDefaultKeys, &theDefaultPad, theSmall, 20) == theLength
		&& theSmall[19] == 0 && theSmall[20] == 'x' && strlen(theSmall) == 19, "a short buffer isn't cut right");

	//	Nothing, or nothing known, gives the defaults.
	theNumRead = ReadSettingsText(NULL, &theReadKeys, &theReadPad, &theNumSkipped);
	CHECK(theNumRead == 0 && theNumSkipped == 0 && KeysAreSame(&theReadKeys, &theDefaultKeys) && PadsAreSame(&theReadPad, &theDefaultPad),
		"no text doesn't give the defaults");
	theNumRead = ReadSettingsText("", &theReadKeys, &theReadPad, NULL);
	CHECK(theNumRead == 0 && KeysAreSame(&theReadKeys, &theDefaultKeys), "empty text doesn't give the defaults");

	//	Random settings, written and read back
	for (theTrial = 0; theTrial < 300; theTrial++)
	{
		theKeys = theDefaultKeys;
		thePad	= theDefaultPad;
		for (i = 0; i < NumCommands; i++)
		{
			KeyShortcut	k;
			unsigned int	theTries;

			if (Random(3) == 0)
				continue;
			for (theTries = 0; theTries < 50; theTries++)
			{
				k = Key((uint16_t) (Random(4) == 0 ? KEY_F1 + Random(35) : 0x21 + Random(0x7F - 0x21)), Random(16));
				k = ShortcutFromKeyPress(k.itsKey, false, k.itsModifiers);	//	as a key press gives it
				if (Random(10) == 0)
					k = NO_SHORTCUT;
				if (k.itsKey == 0
				 || (CheckShortcut((Command) i, k) == ShortcutOK && CommandWithShortcut(&theKeys, k, (Command) i) == CommandNone))
				{
					theKeys.itsKeys[i] = k;
					break;
				}
			}
		}
		for (i = 0; i < NumPadButtons; i++)
			thePad.itsButtons[i] = (Random(4) == 0 ? CommandNone : (Command) Random(NumCommands));
		thePad.itsLeftStick		= (StickMode) Random(NumStickModes);
		thePad.itsRightStick	= (StickMode) Random(NumStickModes);
		thePad.itsInvertedLook	= (Random(2) == 0);
		thePad.itsTurnSpeed		= 0.001 * (250 + Random(3751));	//	thousandths from 0.25 to 4
		thePad.itsMoveSpeed		= 0.001 * (250 + Random(3751));

		theLength = WriteSettingsText(&theKeys, &thePad, theText, sizeof(theText));
		theNumRead = ReadSettingsText(theText, &theReadKeys, &theReadPad, &theNumSkipped);
		CHECK(theLength < sizeof(theText) && theNumSkipped == 0 && theNumRead == NumCommands + NumPadButtons + 5,
			"trial %u:  %u read, %u left out", theTrial, theNumRead, theNumSkipped);
		CHECK(KeysAreSame(&theReadKeys, &theKeys), "trial %u:  the keys don't read back", theTrial);
		for (i = 0; i < NumPadButtons; i++)
			CHECK(theReadPad.itsButtons[i] == thePad.itsButtons[i], "trial %u:  button %s doesn't read back", theTrial, gPadButtonInfo[i].itsName);
		CHECK(theReadPad.itsLeftStick == thePad.itsLeftStick && theReadPad.itsRightStick == thePad.itsRightStick
			&& theReadPad.itsInvertedLook == thePad.itsInvertedLook, "trial %u:  the sticks don't read back", theTrial);
		CHECK(fabs(theReadPad.itsTurnSpeed - thePad.itsTurnSpeed) < 1.0e-9 && fabs(theReadPad.itsMoveSpeed - thePad.itsMoveSpeed) < 1.0e-9,
			"trial %u:  the speeds %g and %g read back as %g and %g", theTrial,
			thePad.itsTurnSpeed, thePad.itsMoveSpeed, theReadPad.itsTurnSpeed, theReadPad.itsMoveSpeed);
	}
	printf("    300 random settings written and read back\n");

	//	A later version's lines, broken lines, comments, blank lines and Windows' line ends
	theNumRead = ReadSettingsText(
		"# a comment\r\n"
		"\r\n"
		"   \t\n"
		"key view.fog ctrl+f\r\n"			//	read
		"key fly.warp cmd+w\n"				//	a later version's command
		"key view.legend cmd+space\n"		//	macOS keeps it
		"key fly.faster cmd+up\n"			//	no Command for flying
		"key view.dimming f\n"				//	no Command for a menu
		"key view.dimming\n"				//	no key
		"key view.dimming cmd+i extra\n"	//	too much
		"pad a view.legend\n"				//	read
		"pad x9 fly.stop\n"					//	a later version's button
		"pad b fly.warp\n"					//	a later version's command
		"pad y none\n"						//	read
		"stick left slide\n"				//	read
		"stick middle move\n"				//	no such stick
		"stick right spin\n"				//	no such use
		"inverted-look maybe\n"
		"inverted-look yes\n"				//	read
		"turn-speed fast\n"
		"turn-speed -1\n"
		"turn-speed 1e3\n"
		"turn-speed 1.5.2\n"
		"turn-speed 2.5\n"					//	read
		"move-speed 9\n"					//	read, as 4
		"colour red\n"						//	a later version's setting
		"key   view.panel\t  cmd+e   \n",	//	read, with spaces and tabs
		&theReadKeys, &theReadPad, &theNumSkipped);
	CHECK(theNumRead == 8 && theNumSkipped == 16, "%u lines read and %u left out, not 8 and 16", theNumRead, theNumSkipped);
	CHECK(ShortcutsAreEqual(theReadKeys.itsKeys[CommandFog], Key('f', CTRL)), "Fog's key wasn't read");
	CHECK(ShortcutsAreEqual(theReadKeys.itsKeys[CommandLegend], Key('l', CMD)), "Legend's key isn't the default");
	CHECK(ShortcutsAreEqual(theReadKeys.itsKeys[CommandFaster], Key(KEY_UP_ARROW, 0)), "Go faster's key isn't the default");
	CHECK(ShortcutsAreEqual(theReadKeys.itsKeys[CommandDimming], Key('i', CMD)), "Dimming's key isn't the default");
	CHECK(ShortcutsAreEqual(theReadKeys.itsKeys[CommandDeepTilingPanel], Key('e', CMD)), "the panel's key wasn't read");
	CHECK(theReadPad.itsButtons[PadA] == CommandLegend && theReadPad.itsButtons[PadY] == CommandNone
		&& theReadPad.itsButtons[PadB] == theDefaultPad.itsButtons[PadB], "the buttons weren't read");
	CHECK(theReadPad.itsLeftStick == StickSlide && theReadPad.itsRightStick == StickTurn && theReadPad.itsInvertedLook,
		"the sticks weren't read");
	CHECK(theReadPad.itsTurnSpeed == 2.5 && theReadPad.itsMoveSpeed == PAD_MAX_SPEED, "the speeds are %g and %g, not 2.5 and 4",
		theReadPad.itsTurnSpeed, theReadPad.itsMoveSpeed);
	//	A key that looks like a comment, or like the separator, after the start of a line
	theNumRead = ReadSettingsText("key fly.zoom-in #\nkey fly.zoom-out plus\nkey view.fog ctrl+u+00e9\n", &theReadKeys, &theReadPad, &theNumSkipped);
	CHECK(theNumRead == 3 && theNumSkipped == 0 && ShortcutsAreEqual(theReadKeys.itsKeys[CommandZoomIn], Key('#', 0))
		&& ShortcutsAreEqual(theReadKeys.itsKeys[CommandZoomOut], Key('+', 0))
		&& ShortcutsAreEqual(theReadKeys.itsKeys[CommandFog], Key(0x00E9, CTRL)), "#, plus and u+00e9 aren't read as keys");
	ReadSettingsText("turn-speed 0.1\nmove-speed 0\n", &theReadKeys, &theReadPad, NULL);
	CHECK(theReadPad.itsTurnSpeed == PAD_MIN_SPEED && theReadPad.itsMoveSpeed == PAD_MIN_SPEED, "slow speeds aren't raised to 0.25");

	//	No key gives two commands.  A key that was read takes a default's place...
	theNumRead = ReadSettingsText("key view.legend cmd+f\n", &theReadKeys, &theReadPad, NULL);
	CHECK(theNumRead == 1 && ShortcutsAreEqual(theReadKeys.itsKeys[CommandLegend], Key('f', CMD))
		&& theReadKeys.itsKeys[CommandFlatComparison].itsKey == 0,
		"a read key doesn't take the default's place (Legend %s, Flat Comparison %s)",
		Saved(theReadKeys.itsKeys[CommandLegend]), Saved(theReadKeys.itsKeys[CommandFlatComparison]));
	//	...and of two keys read, the command that comes first in the list keeps it.
	theNumRead = ReadSettingsText("key view.legend cmd+e\nkey view.fog cmd+e\n", &theReadKeys, &theReadPad, NULL);
	CHECK(theNumRead == 2 && ShortcutsAreEqual(theReadKeys.itsKeys[CommandFog], Key('e', CMD))
		&& theReadKeys.itsKeys[CommandLegend].itsKey == 0, "of two read keys, the wrong one kept it");
	//	The same holds of the flying keys, which a menu key never shares (Command).
	theNumRead = ReadSettingsText("key fly.roll-left up\n", &theReadKeys, &theReadPad, NULL);
	CHECK(theNumRead == 1 && ShortcutsAreEqual(theReadKeys.itsKeys[CommandRollLeft], Key(KEY_UP_ARROW, 0))
		&& theReadKeys.itsKeys[CommandFaster].itsKey == 0, "the up arrow, read for rolling, still goes faster");
	for (theTrial = 0; theTrial < 2; theTrial++)
	{
		unsigned int	j;
		bool			theSharedFlag	= false;

		for (i = 0; i < NumCommands; i++)
			for (j = i + 1; j < NumCommands; j++)
				if (ShortcutsAreEqual(theReadKeys.itsKeys[i], theReadKeys.itsKeys[j]))
					theSharedFlag = true;
		CHECK( ! theSharedFlag, "two commands share a key");
		ReadSettingsText("key view.fog cmd+f\nkey space.flat-comparison cmd+f\nkey view.legend cmd+f\n", &theReadKeys, &theReadPad, NULL);
	}
}


//	------------------------------------------------------------------
//	5.  The controller, step by step
//	------------------------------------------------------------------

static void Step(const PadSettings *aSettings, PadMemory *aMemory, const PadState *aState,
	double aFieldOfView, double aSpeed, double aTimeStep, PadOutput *anOutput)
{
	StepPad(aSettings, aMemory, aState, aFieldOfView, aSpeed, aTimeStep, anOutput);
}

static bool OutputIsQuiet(const PadOutput *o)
{
	return o->itsTurnRight == 0.0 && o->itsTurnUp == 0.0 && o->itsRollRight == 0.0
		&& o->itsMoveRight == 0.0 && o->itsMoveUp == 0.0 && o->itsMoveForward == 0.0
		&& o->itsSpeedChange == 0.0 && o->itsFieldOfViewFactor == 1.0 && o->itsApertureChange == 0.0
		&& o->itsNumStopOrGo == 0 && o->itsNumCommands == 0;
}

static bool Near(double a, double b, double aTolerance)
{
	return fabs(a - b) <= aTolerance * fmax(1.0, fmax(fabs(a), fabs(b)));
}

static void TestPadSteps(void)
{
	PadSettings		s;
	PadMemory		mem;
	PadState		st;
	PadOutput		o;
	double			dt	= 0.01,
					theFull,
					theFactor,
					theFieldOfView,
					theTime,
					theSpeed;
	unsigned int	i,
					theSteps;

	printf("5.  The controller, step by step\n");

	SetDefaultPad(&s);
	memset(&st, 0, sizeof(st));
	ResetPadMemory(&mem, &st);

	//	Nothing pressed, nothing done
	Step(&s, &mem, &st, 90.0, 0.1, dt, &o);
	CHECK(OutputIsQuiet(&o) && o.itsNumPressedButtons == 0, "a still controller does something");

	//	The dead zone, round, and the quadratic response beyond it
	theFull = PAD_TURN_RATE * dt;	//	at 90°, whose zoom factor is 1
	st.itsRightStick[0] = 0.149;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(OutputIsQuiet(&o), "a stick inside the dead zone turns");
	st.itsRightStick[0] = 0.10;  st.itsRightStick[1] = 0.10;	//	0.141 from the middle
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(OutputIsQuiet(&o), "a stick inside the round dead zone, diagonally, turns");
	st.itsRightStick[0] = 1.0;  st.itsRightStick[1] = 0.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsTurnRight, theFull, 1.0e-12) && o.itsTurnUp == 0.0, "full tilt right turns %g, not %g", o.itsTurnRight, theFull);
	CHECK(Near(o.itsTurnRight, 0.5 * PI * 0.01, 1.0e-12), "full tilt doesn't turn 90 degrees a second");
	st.itsRightStick[0] = PAD_DEAD_ZONE + 0.5 * (1.0 - PAD_DEAD_ZONE);	//	halfway beyond the dead zone
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsTurnRight, 0.25 * theFull, 1.0e-12), "halfway beyond the dead zone turns %g, not a quarter of %g", o.itsTurnRight, theFull);
	st.itsRightStick[0] = 1.0;  st.itsRightStick[1] = 1.0;	//	a corner, beyond the circle:  full tilt
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(hypot(o.itsTurnRight, o.itsTurnUp), theFull, 1.0e-12) && Near(o.itsTurnRight, o.itsTurnUp, 1.0e-12),
		"a corner turns %g right and %g up", o.itsTurnRight, o.itsTurnUp);
	st.itsRightStick[0] = 0.0;  st.itsRightStick[1] = -1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(o.itsTurnRight == 0.0 && Near(o.itsTurnUp, -theFull, 1.0e-12), "the stick pulled back doesn't turn down");
	s.itsInvertedLook = true;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsTurnUp, +theFull, 1.0e-12), "with inverted look, pulled back doesn't turn up");
	st.itsRightStick[0] = 1.0;  st.itsRightStick[1] = 0.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsTurnRight, theFull, 1.0e-12), "inverted look changes turning right");
	s.itsInvertedLook = false;

	//	Narrower views turn proportionally slower, as the mouse does.
	Step(&s, &mem, &st, 9.0, 0.0, dt, &o);
	CHECK(Near(o.itsTurnRight, theFull / FieldOfViewZoomFactor(9.0), 1.0e-12) && Near(o.itsTurnRight, theFull * tan(4.5 * PI / 180.0), 1.0e-12),
		"at 9 degrees, full tilt turns %g, not %g", o.itsTurnRight, theFull * tan(4.5 * PI / 180.0));
	s.itsTurnSpeed = 2.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsTurnRight, 2.0 * theFull, 1.0e-12), "the turn speed 2 doesn't double the turn");
	s.itsTurnSpeed = 1.0;
	st.itsRightStick[0] = 0.0;

	//	The left stick moves:  forward when pushed, right to the right.
	st.itsLeftStick[0] = 0.0;  st.itsLeftStick[1] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsMoveForward, MAX_USER_SPEED * dt, 1.0e-12) && o.itsMoveRight == 0.0 && o.itsMoveUp == 0.0,
		"the left stick pushed forward moves %g forward, not %g", o.itsMoveForward, MAX_USER_SPEED * dt);
	Step(&s, &mem, &st, 0.5, 0.0, dt, &o);
	CHECK(Near(o.itsMoveForward, MAX_USER_SPEED * dt, 1.0e-12), "a narrow view changes moving");
	st.itsLeftStick[0] = -1.0;  st.itsLeftStick[1] = 0.0;
	s.itsMoveSpeed = 2.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsMoveRight, -2.0 * MAX_USER_SPEED * dt, 1.0e-12) && o.itsMoveForward == 0.0, "the left stick to the left moves %g right", o.itsMoveRight);
	s.itsMoveSpeed = 1.0;
	s.itsLeftStick = StickSlide;
	st.itsLeftStick[0] = 0.0;  st.itsLeftStick[1] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsMoveUp, MAX_USER_SPEED * dt, 1.0e-12) && o.itsMoveForward == 0.0, "sliding, the stick pushed up moves %g up", o.itsMoveUp);
	s.itsLeftStick = StickOff;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(OutputIsQuiet(&o), "a stick that does nothing does something");
	s.itsLeftStick = StickTurn;	//	both sticks turning:  they add
	st.itsRightStick[1] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsTurnUp, 2.0 * theFull, 1.0e-12), "two sticks turning don't add");
	SetDefaultPad(&s);
	memset(&st, 0, sizeof(st));

	//	The time step:  at most PAD_MAX_TIME_STEP, and never less than zero.
	st.itsLeftStick[1] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, 5.0, &o);
	CHECK(Near(o.itsMoveForward, MAX_USER_SPEED * PAD_MAX_TIME_STEP, 1.0e-12), "a long step isn't cut to 0.1 s");
	Step(&s, &mem, &st, 90.0, 0.0, -1.0, &o);
	CHECK(OutputIsQuiet(&o), "a negative step does something");
	Step(&s, &mem, &st, 90.0, 0.0, NAN, &o);
	CHECK(OutputIsQuiet(&o), "a step of no number does something");
	st.itsLeftStick[0] = NAN;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(OutputIsQuiet(&o), "a stick at no number does something");
	memset(&st, 0, sizeof(st));

	//	A button gives its command once a press, in the order of the buttons.
	ResetPadMemory(&mem, &st);
	st.itsButtons[PadA] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.1, dt, &o);
	CHECK(o.itsNumStopOrGo == 1 && o.itsNumCommands == 0 && o.itsNumPressedButtons == 1 && o.itsPressedButtons[0] == PadA,
		"A doesn't stop once");
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(o.itsNumStopOrGo == 0 && o.itsNumPressedButtons == 0, "A held stops again");
	st.itsButtons[PadA] = 0.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	st.itsButtons[PadA] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(o.itsNumStopOrGo == 1, "A pressed again doesn't go on");
	st.itsButtons[PadA] = 0.0;
	st.itsButtons[PadY] = 1.0;
	st.itsButtons[PadX] = 1.0;
	st.itsButtons[PadShare] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(o.itsNumCommands == 3 && o.itsCommands[0] == CommandFog && o.itsCommands[1] == CommandLegend
		&& o.itsCommands[2] == CommandCopyImage, "X, Y and Share together don't give Fog, Legend and Copy Image");
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	//	A button with nothing to do is pressed, and does nothing.
	st.itsButtons[PadPaddle1] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(o.itsNumPressedButtons == 1 && o.itsPressedButtons[0] == PadPaddle1 && OutputIsQuiet(&o), "P1 does something");
	memset(&st, 0, sizeof(st));
	//	A button down when the controller connects counts only when pressed again.
	st.itsButtons[PadB] = 1.0;
	ResetPadMemory(&mem, &st);
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(o.itsNumCommands == 0 && o.itsNumPressedButtons == 0, "B, down at the start, gives its command");
	st.itsButtons[PadB] = 0.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	st.itsButtons[PadB] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(o.itsNumCommands == 1 && o.itsCommands[0] == CommandNormalFieldOfView, "B doesn't go back to 90 degrees");
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);

	//	A trigger:  pressed from 0.5, let go below 0.25, and as strong as it's pressed.
	theSpeed = 0.1;
	st.itsButtons[PadRightTrigger] = 0.49;
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	CHECK(o.itsSpeedChange == 0.0 && o.itsNumPressedButtons == 0, "RT at 0.49 goes faster");
	st.itsButtons[PadRightTrigger] = 0.5;
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	CHECK(Near(o.itsSpeedChange, 0.5 * PAD_SPEED_RATE * dt, 1.0e-12) && o.itsNumPressedButtons == 1,
		"RT at 0.5 changes the speed by %g, not %g", o.itsSpeedChange, 0.5 * PAD_SPEED_RATE * dt);
	st.itsButtons[PadRightTrigger] = 0.3;
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	CHECK(Near(o.itsSpeedChange, 0.3 * PAD_SPEED_RATE * dt, 1.0e-12), "RT held at 0.3 changes the speed by %g", o.itsSpeedChange);
	st.itsButtons[PadRightTrigger] = 0.24;
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	CHECK(o.itsSpeedChange == 0.0, "RT let go to 0.24 goes faster");
	st.itsButtons[PadRightTrigger] = 0.3;
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	CHECK(o.itsSpeedChange == 0.0, "RT at 0.3, not pressed again, goes faster");
	st.itsButtons[PadRightTrigger] = 1.0;
	s.itsMoveSpeed = 2.0;
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	CHECK(Near(o.itsSpeedChange, 2.0 * PAD_SPEED_RATE * dt, 1.0e-12), "the move speed 2 doesn't double RT's speed change");
	s.itsMoveSpeed = 1.0;
	st.itsButtons[PadRightTrigger] = 7.0;	//	more than 1 counts as 1
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	CHECK(Near(o.itsSpeedChange, PAD_SPEED_RATE * dt, 1.0e-12), "RT beyond 1 changes the speed by %g", o.itsSpeedChange);
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);

	//	Slowing through zero stops there, until the trigger is let go.
	theSpeed = 0.0005;
	st.itsButtons[PadLeftTrigger] = 1.0;
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	CHECK(o.itsSpeedChange == -theSpeed, "slowing from 0.0005 by 0.001 changes the speed by %g, not to zero", o.itsSpeedChange);
	theSpeed += o.itsSpeedChange;
	CHECK(theSpeed == 0.0, "the speed is %g, not zero", theSpeed);
	for (i = 0; i < 50; i++)
	{
		Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
		theSpeed += o.itsSpeedChange;
	}
	CHECK(theSpeed == 0.0, "held, LT goes on past zero to %g", theSpeed);
	st.itsButtons[PadLeftTrigger] = 0.0;
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	st.itsButtons[PadLeftTrigger] = 1.0;
	Step(&s, &mem, &st, 90.0, theSpeed, dt, &o);
	CHECK(Near(o.itsSpeedChange, -PAD_SPEED_RATE * dt, 1.0e-12), "pressed again, LT doesn't go backwards");
	//	Likewise going faster from backwards.
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, -0.0003, dt, &o);
	st.itsButtons[PadRightTrigger] = 1.0;
	Step(&s, &mem, &st, 90.0, -0.0003, dt, &o);
	CHECK(o.itsSpeedChange == 0.0003, "going faster from -0.0003 changes the speed by %g, not to zero", o.itsSpeedChange);
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(o.itsSpeedChange == 0.0, "held, RT goes on past zero");
	//	No faster than MAX_USER_SPEED either way, and never slower because of it.
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	st.itsButtons[PadRightTrigger] = 1.0;
	Step(&s, &mem, &st, 90.0, MAX_USER_SPEED - 0.0004, dt, &o);
	CHECK(Near(o.itsSpeedChange, 0.0004, 1.0e-12), "near the top speed, RT changes it by %g, not 0.0004", o.itsSpeedChange);
	Step(&s, &mem, &st, 90.0, MAX_USER_SPEED, dt, &o);
	CHECK(o.itsSpeedChange == 0.0, "at the top speed, RT changes it by %g", o.itsSpeedChange);
	Step(&s, &mem, &st, 90.0, 0.4, dt, &o);
	CHECK(o.itsSpeedChange == 0.0, "above the top speed (the arrow keys know no limit), RT changes it by %g", o.itsSpeedChange);
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	st.itsButtons[PadLeftTrigger] = 1.0;
	Step(&s, &mem, &st, 90.0, -MAX_USER_SPEED + 0.0004, dt, &o);
	CHECK(Near(o.itsSpeedChange, -0.0004, 1.0e-12), "near the top speed backwards, LT changes it by %g", o.itsSpeedChange);
	Step(&s, &mem, &st, 90.0, -0.4, dt, &o);
	CHECK(o.itsSpeedChange == 0.0, "beyond the top speed backwards, LT changes it by %g", o.itsSpeedChange);
	//	Both triggers at once cancel, the first by the speed it leaves.
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, 0.1, dt, &o);
	st.itsButtons[PadLeftTrigger] = 1.0;
	st.itsButtons[PadRightTrigger] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.1, dt, &o);
	CHECK(fabs(o.itsSpeedChange) < 1.0e-15, "both triggers change the speed by %g", o.itsSpeedChange);
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, 0.1, dt, &o);

	//	The walls and rolling, while held
	st.itsButtons[PadLeft] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsApertureChange, -PAD_APERTURE_RATE * dt, 1.0e-12), "D-pad left changes the aperture by %g", o.itsApertureChange);
	st.itsButtons[PadLeft] = 0.0;
	st.itsButtons[PadRight] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsApertureChange, +PAD_APERTURE_RATE * dt, 1.0e-12), "D-pad right changes the aperture by %g", o.itsApertureChange);
	st.itsButtons[PadRight] = 0.0;
	st.itsButtons[PadLeftBumper] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsRollRight, -PAD_ROLL_RATE * dt, 1.0e-12) && Near(o.itsRollRight, -(PI / 3.0) * 0.01, 1.0e-12),
		"LB rolls %g, not left at 60 degrees a second", o.itsRollRight);
	st.itsButtons[PadLeftBumper] = 0.0;
	st.itsButtons[PadRightBumper] = 1.0;
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
	CHECK(Near(o.itsRollRight, +PAD_ROLL_RATE * dt, 1.0e-12), "RB rolls %g, not right", o.itsRollRight);
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);

	//	The zoom's rate:  ln 2 a second for a second, then rising evenly to 4 ln 2 at three seconds.
	{
		static const double	theHeld[]	= {0.0, 0.5, 0.99, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 60.0},
							theRates[]	= {1.0, 1.0, 1.0,  1.0, 1.75, 2.5, 3.25, 4.0, 4.0, 4.0};

		for (i = 0; i < BUFFER_LENGTH(theHeld); i++)
		{
			ResetPadMemory(&mem, NULL);
			mem.itsDown[PadUp]		= true;
			mem.itsHeldTime[PadUp]	= theHeld[i];
			st.itsButtons[PadUp]	= 1.0;
			Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
			CHECK(Near(-log(o.itsFieldOfViewFactor) / dt, theRates[i] * PAD_ZOOM_RATE, 1.0e-9),
				"held %g s, the zoom's rate is %g, not %g ln 2", theHeld[i], -log(o.itsFieldOfViewFactor) / dt, theRates[i]);
			CHECK(Near(mem.itsHeldTime[PadUp], theHeld[i] + dt, 1.0e-12), "the time held doesn't go up by the step");
		}
		st.itsButtons[PadUp] = 0.0;
		Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
		CHECK(mem.itsHeldTime[PadUp] == 0.0 && ! mem.itsDown[PadUp], "let go, the time held isn't forgotten");
	}
	//	Held for one second, the zoom halves the field of view;  the other way, it doubles it.
	for (i = 0; i < 2; i++)
	{
		PadButton	theButton	= (i == 0 ? PadUp : PadDown);

		memset(&st, 0, sizeof(st));
		ResetPadMemory(&mem, &st);
		st.itsButtons[theButton] = 1.0;
		theFactor = 1.0;
		for (theSteps = 0; theSteps < 100; theSteps++)
		{
			Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
			theFactor *= o.itsFieldOfViewFactor;
		}
		CHECK(Near(theFactor, i == 0 ? 0.5 : 2.0, 1.0e-12), "%s held for a second zooms by %g", gPadButtonInfo[theButton].itsName, theFactor);
	}
	//	Held from 90°, 120 steps a second, the zoom reaches the narrowest view in under five seconds.
	memset(&st, 0, sizeof(st));
	ResetPadMemory(&mem, &st);
	st.itsButtons[PadUp] = 1.0;
	theFieldOfView = DEFAULT_FIELD_OF_VIEW;
	for (theTime = 0.0, theSteps = 0; theFieldOfView > MIN_FIELD_OF_VIEW && theSteps < 10000; theSteps++, theTime += 1.0 / 120.0)
	{
		Step(&s, &mem, &st, theFieldOfView, 0.0, 1.0 / 120.0, &o);
		theFieldOfView = fmax(theFieldOfView * o.itsFieldOfViewFactor, MIN_FIELD_OF_VIEW);
	}
	CHECK(theTime > 4.0 && theTime < 5.0, "the zoom takes %.2f s from 90 degrees to the narrowest view", theTime);
	printf("    held, the zoom goes from 90 degrees to %g degrees in %.2f s\n", MIN_FIELD_OF_VIEW, theTime);
	memset(&st, 0, sizeof(st));
	Step(&s, &mem, &st, 90.0, 0.0, dt, &o);
}


//	------------------------------------------------------------------
//	6.  The observer's motions, against the mouse's, the trackpad's and the old keys'
//	------------------------------------------------------------------

#define VIEW_WIDTH	800.0
#define VIEW_HEIGHT	600.0

static double MatrixDistance(const Matrix *a, const Matrix *b)
{
	unsigned int	i,
					j;
	double			theWorst	= 0.0;

	for (i = 0; i < 4; i++)
		for (j = 0; j < 4; j++)
			theWorst = fmax(theWorst, fabs(a->m[i][j] - b->m[i][j]));
	return theWorst;
}

static void Drag(ModelData *md, double dx, double dy, bool aSlideFlag, bool aZAxisFlag)
{
	DisplayPointInC			theLocation	= {0.5 * VIEW_WIDTH, 0.5 * VIEW_HEIGHT, VIEW_WIDTH, VIEW_HEIGHT};
	DisplayPointMotionInC	theMotion	= {dx, dy, VIEW_WIDTH, VIEW_HEIGHT};

	MouseMoved(md, theLocation, theMotion, aSlideFlag, aZAxisFlag, false);
}

static PadOutput NoOutput(void)
{
	PadOutput	o;

	memset(&o, 0, sizeof(o));
	o.itsFieldOfViewFactor = 1.0;
	return o;
}

//	Where a point appears in the view:  its clip coordinates x/w and y/w, from the observer's
//	placement, as the renderer computes them (the inverse placement, then the projection).
static void Appearance(ModelData *md, const double aPoint[4], double *x, double *y)
{
	Matrix	theInverse;
	double	theBody[4],
			theProjection[4][4],
			theClip[4];
	unsigned int	i,
					j;

	MatrixGeometricInverse(&md->itsUserBodyPlacement, &theInverse);
	for (j = 0; j < 4; j++)
	{
		theBody[j] = 0.0;
		for (i = 0; i < 4; i++)
			theBody[j] += aPoint[i] * theInverse.m[i][j];
	}
	MakeProjectionMatrix(VIEW_WIDTH, VIEW_HEIGHT, FieldOfViewZoomFactor(md->itsFieldOfView), md->itsSpaceType, BoxFull, theProjection);
	for (j = 0; j < 4; j++)
	{
		theClip[j] = 0.0;
		for (i = 0; i < 4; i++)
			theClip[j] += theBody[i] * theProjection[i][j];
	}
	*x = theClip[0] / theClip[3];
	*y = theClip[1] / theClip[3];
}

//	A point at distance d in the direction (a, b, c) from the observer's starting place,
//	the origin (0, 0, 0, 1), in the space's own coordinates.
static void PointAt(SpaceType aSpaceType, double a, double b, double c, double d, double aPoint[4])
{
	double	n	= sqrt(a*a + b*b + c*c),
			s,
			w;

	switch (aSpaceType)
	{
		case SpaceSpherical:	s = sin(d);		w = cos(d);		break;
		case SpaceHyperbolic:	s = sinh(d);	w = cosh(d);	break;
		default:				s = d;			w = 1.0;		break;
	}
	aPoint[0] = s * a / n;
	aPoint[1] = s * b / n;
	aPoint[2] = s * c / n;
	aPoint[3] = w;
}

static void TestMotions(const char *aPath)
{
	ModelData		*md;
	Matrix			theStart,
					theMouse,
					thePad,
					theRotation,
					theTranslation;
	PadOutput		o;
	double			c,
					theFactor,
					theAngle,
					theOldAngle,
					theSpeed,
					thePoint[4],
					x0,
					y0,
					x,
					y,
					theWorst	= 0.0;
	uint64_t		theChangeCount;
	const char		*theName;
	unsigned int	i,
					k;
	static const double	theFieldsOfView[] = {90.0, 9.0, 0.05};

	theName = (strrchr(aPath, '/') != NULL ? strrchr(aPath, '/') + 1 : aPath);
	md = LoadSpace(aPath, 1.0);
	if (md == NULL)
	{
		CHECK(false, "can't load %s", aPath);
		return;
	}
	printf("6.  The observer's motions in %s (%s)\n", theName,
		md->itsSpaceType == SpaceFlat ? "flat" : md->itsSpaceType == SpaceSpherical ? "spherical" : "hyperbolic");
	CHECK( ! md->itsTelescopeFlag && ! md->itsHornInstalled, "%s:  a telescope or deep tiling is in use", theName);

	//	A start away from the origin and turned, well inside the fundamental domain.
	MatrixRotation(&theRotation, 0.3, -0.2, 0.1);
	MatrixTranslation(&theTranslation, md->itsSpaceType, 0.02, -0.015, 0.01);
	MatrixProduct(&theRotation, &theTranslation, &theStart);
	FastGramSchmidt(&theStart, md->itsSpaceType);

	for (k = 0; k < BUFFER_LENGTH(theFieldsOfView); k++)
	{
		SetFieldOfView(md, theFieldsOfView[k]);
		c			= CharacteristicViewSize(VIEW_WIDTH, VIEW_HEIGHT) * FieldOfViewZoomFactor(md->itsFieldOfView);
		theFactor	= 1.0 / c;

		//	Turning:  a drag moves the scenery with the mouse, so the observer turns the other way.
		for (i = 0; i < 3; i++)
		{
			double	dx	= (i == 1 ? 0.0 : 7.0),
					dy	= (i == 0 ? 0.0 : -4.0);

			md->itsUserBodyPlacement = theStart;
			Drag(md, dx, dy, false, false);
			theMouse = md->itsUserBodyPlacement;

			md->itsUserBodyPlacement = theStart;
			o = NoOutput();
			o.itsTurnRight	= -(atan(theFactor * dx) - atan(0.0));
			o.itsTurnUp		= -(atan(theFactor * dy) - atan(0.0));
			ApplyPadOutput(md, &o);
			thePad = md->itsUserBodyPlacement;
			theWorst = fmax(theWorst, MatrixDistance(&theMouse, &thePad));
			CHECK(MatrixDistance(&theMouse, &thePad) < 1.0e-14, "%s at %g degrees:  turning differs from the mouse's by %g",
				theName, md->itsFieldOfView, MatrixDistance(&theMouse, &thePad));
		}

		//	Sliding:  Shift-drag sideways and up, Shift-Control-drag forward and back.
		for (i = 0; i < 2; i++)
		{
			md->itsUserBodyPlacement = theStart;
			Drag(md, 6.0, -3.0, true, i == 1);
			theMouse = md->itsUserBodyPlacement;

			md->itsUserBodyPlacement = theStart;
			o = NoOutput();
			c = CharacteristicViewSize(VIEW_WIDTH, VIEW_HEIGHT);	//	a slide keeps Weeks' scale at every field of view
			if (i == 0)
			{
				o.itsMoveRight	= -1.0 * (6.0 / c);
				o.itsMoveUp		= -1.0 * (-3.0 / c);
			}
			else
				o.itsMoveForward = -1.0 * (-3.0 / c);
			ApplyPadOutput(md, &o);
			thePad = md->itsUserBodyPlacement;
			theWorst = fmax(theWorst, MatrixDistance(&theMouse, &thePad));
			CHECK(MatrixDistance(&theMouse, &thePad) < 1.0e-14, "%s:  sliding differs from the mouse's by %g",
				theName, MatrixDistance(&theMouse, &thePad));
		}
	}
	SetFieldOfView(md, DEFAULT_FIELD_OF_VIEW);

	//	Rolling:  the trackpad's rotation, counterclockwise for a positive angle, turns the
	//	scenery counterclockwise and so the observer clockwise:  a roll to the right.
	for (theAngle = -0.3; theAngle <= 0.3; theAngle += 0.15)
	{
		md->itsUserBodyPlacement = theStart;
		GestureRotate(md, theAngle);
		theMouse = md->itsUserBodyPlacement;
		md->itsUserBodyPlacement = theStart;
		o = NoOutput();
		o.itsRollRight = theAngle;
		ApplyPadOutput(md, &o);
		thePad = md->itsUserBodyPlacement;
		theWorst = fmax(theWorst, MatrixDistance(&theMouse, &thePad));
		CHECK(MatrixDistance(&theMouse, &thePad) < 1.0e-13, "%s:  rolling %g differs from the trackpad's by %g",
			theName, theAngle, MatrixDistance(&theMouse, &thePad));
	}

	//	Moving forward:  as the observer's own speed moves it.
	for (theSpeed = -0.2; theSpeed <= 0.2; theSpeed += 0.1)
	{
		md->itsUserBodyPlacement	= theStart;
		md->itsUserSpeed			= theSpeed;
		SimulationUpdate(md, 0.05);
		theMouse = md->itsUserBodyPlacement;
		md->itsUserSpeed			= 0.0;
		md->itsUserBodyPlacement	= theStart;
		o = NoOutput();
		o.itsMoveForward = theSpeed * 0.05;
		ApplyPadOutput(md, &o);
		thePad = md->itsUserBodyPlacement;
		theWorst = fmax(theWorst, MatrixDistance(&theMouse, &thePad));
		CHECK(MatrixDistance(&theMouse, &thePad) < 1.0e-13, "%s:  moving forward %g differs from flying by %g",
			theName, theSpeed * 0.05, MatrixDistance(&theMouse, &thePad));
	}
	printf("    turning, sliding, rolling and moving forward:  the same as the mouse, the trackpad and flying, to %.1e\n", theWorst);

	//	While a note is being written (version 6.3.17) the flight and the centerpiece's turning rest,
	//	also when the view is drawn again because its window's size has changed.  Afterwards both go on,
	//	as if there had been no note.
	md->itsUserBodyPlacement	= theStart;
	md->itsUserSpeed			= 0.1;
	md->itsPrePauseUserSpeed	= 0.07;
	theOldAngle					= md->itsRotationAngle;
	theChangeCount				= md->itsChangeCount;
	CHECK(SimulationWantsUpdates(md), "%s:  in flight, the view asks for no new frames", theName);
	md->itsMotionHeldFlag = true;
	CHECK( ! SimulationWantsUpdates(md), "%s:  while a note is being written, the view asks for frame after frame", theName);
	SimulationUpdate(md, 0.05);
	CHECK(MatrixDistance(&md->itsUserBodyPlacement, &theStart) < 1.0e-13, "%s:  while a note is being written, the observer moves by %g",
		theName, MatrixDistance(&md->itsUserBodyPlacement, &theStart));
	CHECK(md->itsRotationAngle == theOldAngle, "%s:  while a note is being written, the centerpiece turns", theName);
	CHECK(md->itsChangeCount != theChangeCount, "%s:  while a note is being written, a window of another size isn't drawn again", theName);
	CHECK(md->itsUserSpeed == 0.1 && md->itsPrePauseUserSpeed == 0.07, "%s:  a note changes the speeds, to %g and %g",
		theName, md->itsUserSpeed, md->itsPrePauseUserSpeed);
	md->itsMotionHeldFlag = false;
	CHECK(SimulationWantsUpdates(md), "%s:  after a note, the view asks for no new frames", theName);
	SimulationUpdate(md, 0.05);
	theMouse = md->itsUserBodyPlacement;
	CHECK(md->itsRotationAngle != theOldAngle, "%s:  after a note, the centerpiece doesn't turn", theName);
	md->itsUserBodyPlacement	= theStart;
	md->itsUserSpeed			= 0.0;
	md->itsPrePauseUserSpeed	= 0.0;
	o = NoOutput();
	o.itsMoveForward = 0.1 * 0.05;
	ApplyPadOutput(md, &o);
	thePad = md->itsUserBodyPlacement;
	CHECK(MatrixDistance(&theMouse, &thePad) < 1.0e-13, "%s:  after a note, the flight doesn't go on as before:  it differs by %g",
		theName, MatrixDistance(&theMouse, &thePad));

	//	What the view shows:  from the origin, looking along +z.
	MatrixIdentity(&theStart);
	PointAt(md->itsSpaceType, 0.0, 0.0, 1.0, 0.5, thePoint);	//	straight ahead
	md->itsUserBodyPlacement = theStart;
	Appearance(md, thePoint, &x0, &y0);
	CHECK(fabs(x0) < 1.0e-12 && fabs(y0) < 1.0e-12, "%s:  the point straight ahead shows at (%g, %g)", theName, x0, y0);
	//	The mouse dragged right and up moves the scenery right and up.
	Drag(md, 20.0, 15.0, false, false);
	Appearance(md, thePoint, &x, &y);
	CHECK(x > 0.01 && y > 0.01, "%s:  dragged right and up, the scenery moves to (%g, %g)", theName, x, y);
	//	Turning right and up moves what was ahead to the left and down.
	md->itsUserBodyPlacement = theStart;
	o = NoOutput();
	o.itsTurnRight	= 0.1;
	o.itsTurnUp		= 0.05;
	ApplyPadOutput(md, &o);
	Appearance(md, thePoint, &x, &y);
	CHECK(x < -0.01 && y < -0.01 && x < y, "%s:  turned right and up, what was ahead shows at (%g, %g)", theName, x, y);
	//	Rolling right by 0.2 turns the scenery 0.2 counterclockwise about the view's middle:
	//	what was above moves left.  (In the view's own units:  clip coordinates run
	//	from -1 to +1 across the width and across the height.)
	PointAt(md->itsSpaceType, 0.0, 0.3, 1.0, 0.5, thePoint);
	md->itsUserBodyPlacement = theStart;
	Appearance(md, thePoint, &x0, &y0);
	o = NoOutput();
	o.itsRollRight = 0.2;
	ApplyPadOutput(md, &o);
	Appearance(md, thePoint, &x, &y);
	x0 *= 0.5 * VIEW_WIDTH;		y0 *= 0.5 * VIEW_HEIGHT;
	x  *= 0.5 * VIEW_WIDTH;		y  *= 0.5 * VIEW_HEIGHT;
	CHECK(fabs(x0) < 1.0e-9 && y0 > 0.0 && x < -1.0 && Near(hypot(x, y), y0, 1.0e-9)
		&& Near(atan2(y, x) - atan2(y0, x0), 0.2, 1.0e-9),
		"%s:  rolled right, a point above the middle moves from (%g, %g) to (%g, %g)", theName, x0, y0, x, y);
	//	Moving forward, a point ahead and to the right moves outward;  moving right, it moves left;
	//	moving up, it moves down.
	PointAt(md->itsSpaceType, 0.2, 0.1, 1.0, 0.5, thePoint);
	md->itsUserBodyPlacement = theStart;
	Appearance(md, thePoint, &x0, &y0);
	for (i = 0; i < 3; i++)
	{
		md->itsUserBodyPlacement = theStart;
		o = NoOutput();
		if (i == 0)	o.itsMoveForward	= 0.05;
		if (i == 1)	o.itsMoveRight		= 0.05;
		if (i == 2)	o.itsMoveUp			= 0.05;
		ApplyPadOutput(md, &o);
		Appearance(md, thePoint, &x, &y);
		if (i == 0)
			CHECK(x > x0 && y > y0 && Near(x / y, x0 / y0, 1.0e-9), "%s:  moving forward, a point ahead moves from (%g, %g) to (%g, %g)",
				theName, x0, y0, x, y);
		if (i == 1)
			CHECK(x < x0 - 0.01 && fabs(y - y0) < 0.2 * fabs(x - x0), "%s:  moving right, a point ahead moves from (%g, %g) to (%g, %g)",
				theName, x0, y0, x, y);
		if (i == 2)
			CHECK(y < y0 - 0.01 && fabs(x - x0) < 0.2 * fabs(y - y0), "%s:  moving up, a point ahead moves from (%g, %g) to (%g, %g)",
				theName, x0, y0, x, y);
	}

	//	With the telescope build in use, the observer turns but doesn't move.
	md->itsUserBodyPlacement	= theStart;
	md->itsTelescopeFlag		= true;
	o = NoOutput();
	o.itsMoveForward	= 0.05;
	o.itsMoveRight		= 0.01;
	ApplyPadOutput(md, &o);
	CHECK(MatrixDistance(&md->itsUserBodyPlacement, &theStart) == 0.0, "%s:  the observer moves during a telescope build", theName);
	o = NoOutput();
	o.itsTurnRight = 0.05;
	ApplyPadOutput(md, &o);
	CHECK(MatrixDistance(&md->itsUserBodyPlacement, &theStart) > 0.01, "%s:  the observer doesn't turn during a telescope build", theName);
	md->itsTelescopeFlag = false;

	//	Far moves keep the observer in the fundamental domain, as flying does.
	md->itsUserBodyPlacement = theStart;
	for (i = 0; i < 400; i++)
	{
		o = NoOutput();
		o.itsMoveForward	= 0.02;
		o.itsMoveRight		= 0.007;
		o.itsTurnUp			= 0.003;
		ApplyPadOutput(md, &o);
	}
	if (md->itsDirichletDomain != NULL)
	{
		Matrix	theKept	= md->itsUserBodyPlacement;

		StayInDirichletDomain(md->itsDirichletDomain, &theKept);
		CHECK(MatrixDistance(&theKept, &md->itsUserBodyPlacement) == 0.0, "%s:  after a long move, the observer is outside the domain", theName);
		CHECK(fabs(md->itsUserBodyPlacement.m[3][3]) < 1.0e3, "%s:  after a long move, the observer is far away", theName);
	}

	//	The speed, stopping, the walls and the field of view
	md->itsUserSpeed = 0.1;
	md->itsPrePauseUserSpeed = 0.0;
	o = NoOutput();
	o.itsSpeedChange = 0.01;
	ApplyPadOutput(md, &o);
	CHECK(Near(md->itsUserSpeed, 0.11, 1.0e-15), "%s:  the speed is %g, not 0.11", theName, md->itsUserSpeed);
	o = NoOutput();
	o.itsNumStopOrGo = 1;
	ApplyPadOutput(md, &o);
	CHECK(md->itsUserSpeed == 0.0 && Near(md->itsPrePauseUserSpeed, 0.11, 1.0e-15), "%s:  A doesn't stop", theName);
	ApplyPadOutput(md, &o);
	CHECK(Near(md->itsUserSpeed, 0.11, 1.0e-15), "%s:  A doesn't go on", theName);
	o.itsNumStopOrGo = 2;
	ApplyPadOutput(md, &o);
	CHECK(Near(md->itsUserSpeed, 0.11, 1.0e-15), "%s:  A twice in a step doesn't go on", theName);
	md->itsAperture = 0.5;
	md->itsDirichletWallsMeshNeedsRefresh = false;
	o = NoOutput();
	o.itsApertureChange = 2.0;
	ApplyPadOutput(md, &o);
	CHECK(md->itsAperture == 1.0 && md->itsDirichletWallsMeshNeedsRefresh, "%s:  the aperture is %g, not 1", theName, md->itsAperture);
	o.itsApertureChange = -5.0;
	ApplyPadOutput(md, &o);
	CHECK(md->itsAperture == 0.0, "%s:  the aperture is %g, not 0", theName, md->itsAperture);
	o = NoOutput();
	o.itsFieldOfViewFactor = 1.0e-9;
	ApplyPadOutput(md, &o);
	CHECK(md->itsFieldOfView == MIN_FIELD_OF_VIEW, "%s:  the field of view is %g, not the least", theName, md->itsFieldOfView);
	o.itsFieldOfViewFactor = 1.0e9;
	ApplyPadOutput(md, &o);
	CHECK(md->itsFieldOfView == DEFAULT_FIELD_OF_VIEW, "%s:  the field of view is %g, not 90", theName, md->itsFieldOfView);

	//	The keys:  the old ones as Weeks' keyDown and version 6's speed rule did, the new ones
	//	as the trackpad and the scroll wheel do.
	{
		static const double	theSpeeds[]		= {0.0, 0.01, 0.02, -0.02, 0.005, 0.25, -0.3},
							theApertures[]	= {0.0, 0.1, 0.5, 0.95, 1.0};
		unsigned int		s,
							a;
		Command				theCommand;
		double				theOldSpeed,
							theOldAperture;

		for (s = 0; s < BUFFER_LENGTH(theSpeeds); s++)
			for (a = 0; a < BUFFER_LENGTH(theApertures); a++)
				for (theCommand = 0; theCommand < FIRST_MENU_COMMAND; theCommand++)
				{
					//	The old way
					md->itsUserBodyPlacement	= theStart;
					md->itsUserSpeed			= theSpeeds[s];
					md->itsPrePauseUserSpeed	= 0.07;
					md->itsAperture				= theApertures[a];
					SetFieldOfView(md, 30.0);
					switch (theCommand)
					{
						case CommandThickerWalls:	GesturePinch(md, 1.0 - 0.125);	break;
						case CommandThinnerWalls:	GesturePinch(md, 1.0 + 0.125);	break;
						case CommandSlower:
							md->itsUserSpeed -= 0.02;
							if (fabs(md->itsUserSpeed) < 0.5 * 0.02)
								md->itsUserSpeed = 0.0;
							break;
						case CommandFaster:
							md->itsUserSpeed += 0.02;
							if (fabs(md->itsUserSpeed) < 0.5 * 0.02)
								md->itsUserSpeed = 0.0;
							break;
						case CommandStopOrGo:		GestureTap(md);								break;
						case CommandRollLeft:		GestureRotate(md, -2.0 * PI / 180.0);		break;
						case CommandRollRight:		GestureRotate(md, +2.0 * PI / 180.0);		break;
						case CommandZoomIn:			SetFieldOfView(md, 30.0 / 1.1);				break;
						case CommandZoomOut:		SetFieldOfView(md, 30.0 * 1.1);				break;
						default:					break;
					}
					theMouse		= md->itsUserBodyPlacement;
					theOldSpeed		= md->itsUserSpeed;
					theOldAperture	= md->itsAperture;
					x0				= md->itsPrePauseUserSpeed;
					y0				= md->itsFieldOfView;

					//	The new way
					md->itsUserBodyPlacement	= theStart;
					md->itsUserSpeed			= theSpeeds[s];
					md->itsPrePauseUserSpeed	= 0.07;
					md->itsAperture				= theApertures[a];
					SetFieldOfView(md, 30.0);
					CHECK(FlyWithKey(md, theCommand), "%s doesn't fly", gCommandInfo[theCommand].itsName);
					CHECK(MatrixDistance(&md->itsUserBodyPlacement, &theMouse) == 0.0
						&& md->itsUserSpeed == theOldSpeed && md->itsAperture == theOldAperture
						&& md->itsPrePauseUserSpeed == x0 && Near(md->itsFieldOfView, y0, 1.0e-15),
						"%s:  %s from speed %g and aperture %g doesn't do as before", theName,
						gCommandInfo[theCommand].itsName, theSpeeds[s], theApertures[a]);
				}
		for (theCommand = FIRST_MENU_COMMAND; theCommand < NumCommands; theCommand++)
			CHECK( ! FlyWithKey(md, theCommand), "%s flies", gCommandInfo[theCommand].itsName);
		CHECK( ! FlyWithKey(md, CommandNone), "no command flies");
	}

	free(md);	//	as the other tests do;  the tiling's own memory goes with the process
}


//	------------------------------------------------------------------
//	7.  The cheat sheet
//	------------------------------------------------------------------

static char *CheatSheet(const KeySettings *aKeys, const PadSettings *aPad, const char *aVersion)
{
	size_t	theLength;
	char	*theText;

	theLength	= WriteCheatSheet(aKeys, aPad, aVersion, NULL, 0);
	theText		= (char *) malloc(theLength + 1);
	if (theText != NULL)
		CHECK(WriteCheatSheet(aKeys, aPad, aVersion, theText, theLength + 1) == theLength && strlen(theText) == theLength,
			"the cheat sheet's length differs between calls");
	return theText;
}

static unsigned int Count(const char *aText, const char *aWord)
{
	unsigned int	n	= 0;
	const char		*c;

	for (c = strstr(aText, aWord); c != NULL; c = strstr(c + 1, aWord))
		n++;
	return n;
}

//	Every key set, every button used and both sticks on:  the most that a cheat sheet holds.
static void SetEverything(KeySettings *aKeys, PadSettings *aPad)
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

static void CheckSheetColors(const char *aSheet)
{
	//	Version 6.3.18:  on a screen the page has the colors of the program's windows, light or dark.  On paper it
	//	stays black on white:  nothing of them comes before the first rules for a screen.
	static const struct
	{
		const char	*itsName;
		LookColor	itsColor;
	}				theColors[]	= {{"page", LookPage}, {"text", LookText}, {"quiet", LookQuietText}, {"line", LookThinLine}};
	const char		*thePaper	= strstr(aSheet, "color: #111; background: #fff;"),
					*theLight	= strstr(aSheet, "@media screen {"),
					*theDark	= strstr(aSheet, "@media screen and (prefers-color-scheme: dark) {"),
					*theEnd		= strstr(aSheet, "</style>"),
					*theFirst	= strstr(aSheet, "--"),
					*theFound;
	LookRGB			theWant;
	char			theText[64];
	unsigned int	theNumUses	= 0,
					d,
					i;

	CHECK(thePaper != NULL && theLight != NULL && theDark != NULL && theEnd != NULL && thePaper < theLight && theLight < theDark && theDark < theEnd,
		"the cheat sheet's colors aren't there in order:  for paper, for a light screen and for a dark one");
	if (thePaper == NULL || theLight == NULL || theDark == NULL || theEnd == NULL)
		return;
	CHECK(theFirst != NULL && theFirst > theLight, "the cheat sheet's rules for paper use the colors for a screen");
	for (d = 0; d < 2; d++)
		for (i = 0; i < sizeof(theColors) / sizeof(theColors[0]); i++)
		{
			theWant = LookColorRGB(theColors[i].itsColor, d == 1);
			snprintf(theText, sizeof(theText), " --%s: #%02x%02x%02x;", theColors[i].itsName, theWant.r, theWant.g, theWant.b);
			theFound = strstr(d == 0 ? theLight : theDark, theText);
			CHECK(theFound != NULL && theFound < (d == 0 ? theDark : theEnd), "on a %s screen the cheat sheet lacks%s", d == 0 ? "light" : "dark", theText);
		}
	for (i = 0; i < sizeof(theColors) / sizeof(theColors[0]); i++)
	{
		snprintf(theText, sizeof(theText), "var(--%s)", theColors[i].itsName);
		CHECK(Count(aSheet, theText) >= 1, "the cheat sheet never uses %s", theText);
		theNumUses += Count(aSheet, theText);
	}
	CHECK(theNumUses == Count(aSheet, "var("), "the cheat sheet uses a color that it doesn't define");
}

static void TestCheatSheet(const char *aCommittedCopy, const char *aVersion)
{
	KeySettings		theKeys,
					theAllKeys;
	PadSettings		thePad,
					theAllPad;
	char			*theSheet,
					*theAgain,
					theKey[64],
					theEscaped[160],
					theSmall[32];
	unsigned int	i,
					j;
	const char		*w,
					*m;
	FILE			*f;
	long			n;
	char			*theCommitted;
	double			theScale,
					theLastScale;

	printf("7.  The cheat sheet\n");

	SetDefaultKeys(&theKeys);
	SetDefaultPad(&thePad);
	theSheet = CheatSheet(&theKeys, &thePad, aVersion);
	theAgain = CheatSheet(&theKeys, &thePad, aVersion);
	if (theSheet == NULL || theAgain == NULL)
	{
		CHECK(false, "no memory for the cheat sheet");
		return;
	}
	CHECK(strcmp(theSheet, theAgain) == 0, "the cheat sheet isn't the same twice");
	CHECK(CheatSheetScale(&theKeys, &thePad) == 1.0 && strstr(theSheet, "font-size: 9.5pt;") != NULL,
		"with the defaults, the cheat sheet's type isn't 9.5 points");

	CheckSheetColors(theSheet);

	//	The tags close, and the page names Weeks first.
	CHECK(Count(theSheet, "<table>") == Count(theSheet, "</table>") && Count(theSheet, "<tr>") == Count(theSheet, "</tr>")
		&& Count(theSheet, "<p") - Count(theSheet, "<pre") == Count(theSheet, "</p>")
		&& Count(theSheet, "<h2") == Count(theSheet, "</h2>") && Count(theSheet, "<h3>") == Count(theSheet, "</h3>")
		&& Count(theSheet, "<div") == Count(theSheet, "</div>") && Count(theSheet, "<td") == 2 * Count(theSheet, "<tr>"),
		"the cheat sheet's tags don't close");
	w = strstr(theSheet, "Jeff Weeks");
	m = strstr(theSheet, "Thomas E. Miller");
	CHECK(w != NULL && m != NULL && w < m, "the cheat sheet doesn't name Weeks first");
	CHECK(strstr(theSheet, "<h1>Curved Spaces Deep Tiling ") != NULL && strstr(theSheet, aVersion) != NULL, "no version in the title");

	//	Every key that is set, with what it does, and every button.
	for (i = 0; i < NumCommands; i++)
		if (theKeys.itsKeys[i].itsKey != 0)
		{
			char	theRow[400];

			ShortcutDisplayText(theKeys.itsKeys[i], theKey, sizeof(theKey));
			snprintf(theRow, sizeof(theRow), "<tr><td class=\"k\">%s</td><td>%s%s%s</td></tr>", theKey,
				gCommandInfo[i].itsSubmenu != NULL ? gCommandInfo[i].itsSubmenu : "",
				gCommandInfo[i].itsSubmenu != NULL ? ": " : "", gCommandInfo[i].itsTitle);
			CHECK(strstr(theSheet, theRow) != NULL, "the cheat sheet lacks %s", theRow);
		}
	CHECK(strstr(theSheet, "How to Fly (") == NULL, "How to Fly has a key on the cheat sheet");
	CHECK(strstr(theSheet, "Settings\u2026 (\u2318,)") != NULL, "Settings' key isn't in the text");
	for (i = 0; i < NumPadButtons; i++)
		if (thePad.itsButtons[i] != CommandNone)
		{
			snprintf(theEscaped, sizeof(theEscaped), "<tr><td class=\"k\">%s</td>", gPadButtonInfo[i].itsShortTitle);
			CHECK(strstr(theSheet, theEscaped) != NULL, "the cheat sheet lacks button %s", gPadButtonInfo[i].itsName);
		}
	CHECK(strstr(theSheet, "<tr><td class=\"k\">Left stick</td><td>Move forward, back and sideways</td></tr>") != NULL
		&& strstr(theSheet, "<tr><td class=\"k\">Right stick</td><td>Turn (look around)</td></tr>") != NULL, "the sticks aren't on the cheat sheet");
	CHECK(strstr(theSheet, "<td class=\"k\">P1</td>") == NULL, "a paddle that does nothing is on the cheat sheet");
	free(theAgain);

	//	Text is escaped.
	theAgain = CheatSheet(&theKeys, &thePad, "<6.3.3 & \"beta\">");
	CHECK(theAgain != NULL && strstr(theAgain, "&lt;6.3.3 &amp; &quot;beta&quot;&gt;") != NULL, "the version isn't escaped");
	free(theAgain);
	theKeys.itsKeys[CommandLegend] = Key('<', CMD);
	theKeys.itsKeys[CommandFog] = Key('&', CMD);
	theAgain = CheatSheet(&theKeys, &thePad, aVersion);
	CHECK(theAgain != NULL && strstr(theAgain, ">\u2318&lt;</td><td>Legend<") != NULL && strstr(theAgain, ">\u2318&amp;</td><td>Fog<") != NULL,
		"keys aren't escaped");
	free(theAgain);
	SetDefaultKeys(&theKeys);

	//	A short buffer gets as much as fits, and nothing past its end.
	memset(theSmall, 'x', sizeof(theSmall));
	CHECK(WriteCheatSheet(&theKeys, &thePad, aVersion, theSmall, 16) == strlen(theSheet) && theSmall[15] == 0 && theSmall[16] == 'x'
		&& strncmp(theSmall, theSheet, 15) == 0, "a short buffer isn't cut right");

	//	With every key and button set, the type gets smaller, but no smaller than 0.6 of 9.5 points;
	//	with each key more, never larger.
	SetEverything(&theAllKeys, &theAllPad);
	theScale = CheatSheetScale(&theAllKeys, &theAllPad);
	CHECK(theScale < 1.0 && theScale >= 0.6, "with every key set, the type is scaled by %g", theScale);
	printf("    with every key and button set, the type is %g points\n", 9.5 * theScale);
	theLastScale = 1.0;
	SetDefaultKeys(&theKeys);
	SetDefaultPad(&thePad);
	for (j = 0; j < NumCommands; j++)
	{
		theKeys.itsKeys[j] = theAllKeys.itsKeys[j];
		theScale = CheatSheetScale(&theKeys, &thePad);
		CHECK(theScale <= theLastScale, "with one key more (%s), the type gets larger", gCommandInfo[j].itsName);
		theLastScale = theScale;
	}

	//	The copy in the repository is the page that the program prints with the default settings.
	f = fopen(aCommittedCopy, "rb");
	if (f == NULL)
		CHECK(false, "can't open %s", aCommittedCopy);
	else
	{
		fseek(f, 0, SEEK_END);
		n = ftell(f);
		fseek(f, 0, SEEK_SET);
		theCommitted = (char *) malloc((size_t) n + 1);
		if (theCommitted != NULL && fread(theCommitted, 1, (size_t) n, f) == (size_t) n)
		{
			theCommitted[n] = 0;
			CHECK(strcmp(theCommitted, theSheet) == 0,
				"%s isn't the cheat sheet that version %s writes:  write it again (see \"Read Me - Tests.txt\", test 14) and remake the PDF",
				aCommittedCopy, aVersion);
		}
		else
			CHECK(false, "can't read %s", aCommittedCopy);
		free(theCommitted);
		fclose(f);
	}
	if (gFailures == 0)
		printf("    the copy in the repository is the page that version %s writes\n", aVersion);

	free(theSheet);
}

static int WriteCheatSheetFile(const char *aPath, const char *aVersion, bool anEverythingFlag)
{
	KeySettings	theKeys;
	PadSettings	thePad;
	char		*theSheet;
	FILE		*f;

	if (anEverythingFlag)
		SetEverything(&theKeys, &thePad);
	else
	{
		SetDefaultKeys(&theKeys);
		SetDefaultPad(&thePad);
	}
	theSheet = CheatSheet(&theKeys, &thePad, aVersion);
	f = fopen(aPath, "wb");
	if (theSheet == NULL || f == NULL || fwrite(theSheet, 1, strlen(theSheet), f) != strlen(theSheet))
	{
		fprintf(stderr, "can't write %s\n", aPath);
		return 1;
	}
	fclose(f);
	free(theSheet);
	printf("wrote %s (type scaled by %g)\n", aPath, CheatSheetScale(&theKeys, &thePad));
	return 0;
}


int main(int argc, char **argv)
{
	int	i;

	if (argc >= 4 && strcmp(argv[1], "cheat-sheet") == 0)
		return WriteCheatSheetFile(argv[2], argv[3], argc >= 5 && strcmp(argv[4], "all") == 0);

	if (argc != 6)
	{
		fprintf(stderr, "usage:  test-controls <flat .gen> <spherical .gen> <hyperbolic .gen> <cheat sheet .html> <version>\n"
						"        test-controls cheat-sheet <out.html> <version> [all]\n");
		return 2;
	}

	TestCommands();
	TestKeyPresses();
	TestEditingKeys();	//	version 6.3.17
	TestShortcutText();
	TestSettingsText();
	TestPadSteps();
	for (i = 1; i <= 3; i++)
		TestMotions(argv[i]);
	TestCheatSheet(argv[4], argv[5]);

	printf("%s (%u checks, %u failures)\n", gFailures == 0 ? "ALL PASSED" : "FAILED", gChecks, gFailures);
	return (gFailures == 0 ? 0 : 1);
}
